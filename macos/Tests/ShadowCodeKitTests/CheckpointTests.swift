import Foundation
import Testing
@testable import ShadowCodeKit

/// The write-ahead log is copied into the database when writes pause, not inside the commit
/// that crosses 1,000 pages. Sends in a burst no longer wait for a checkpoint (R16).
@Suite(.serialized) struct CheckpointTests {
    static let page = 4_096

    private func walBytes(_ store: Store) -> Int {
        let wal = store.url.path + "-wal"
        return ((try? FileManager.default.attributesOfItem(atPath: wal))?[.size] as? Int) ?? 0
    }

    /// About 2.3 log pages a commit.
    private func burst(_ store: Store, commits: Int, tag: String) async throws {
        let value = String(repeating: "x", count: 12_000)
        for i in 0..<commits { try await store.setSetting("burst.\(tag).\(i % 50)", value + "\(i)") }
    }

    /// Fails on build 924: the automatic checkpoint restarted the log at 1,000 pages in the burst.
    @Test func aBurstOfCommitsIsNotCheckpointedMidway() async throws {
        let store = try Store(url: temporaryDirectory().appendingPathComponent("shadowcode.sqlite"))
        try await burst(store, commits: 1_000, tag: "a")
        #expect(walBytes(store) > 1_500 * Self.page, "log was restarted during the burst: \(walBytes(store)) bytes")
    }

    @Test func thePausedLogIsCheckpointedAndTruncatedOnTheNextWrite() async throws {
        let store = try Store(url: temporaryDirectory().appendingPathComponent("shadowcode.sqlite"))
        try await burst(store, commits: 500, tag: "b")
        #expect(await store.walState().checkpoints == 0)
        #expect(try await eventually(.seconds(10)) { await store.walState().pages == 0 })
        #expect(await store.walState().checkpoints == 1)
        // The next writer restarts the log and trims the file to journal_size_limit.
        try await store.setSetting("after", "1")
        #expect(walBytes(store) <= 4 * 1_048_576 + 64 * 1_024)
        // Nothing was lost: a second connection reads every value.
        let reader = try Store(url: store.url)
        #expect(try await reader.setting("burst.b.49")?.hasSuffix("499") == true)
        #expect(try await reader.setting("after") == "1")
    }

    @Test func writesThatNeverPauseStillBoundTheLog() async throws {
        let store = try Store(url: temporaryDirectory().appendingPathComponent("shadowcode.sqlite"))
        // Well past the hard limit with no pause long enough for the idle checkpoint.
        try await burst(store, commits: 9_000, tag: "c")
        let state = await store.walState()
        #expect(state.checkpoints >= 1, "pages \(state.pages), log \(walBytes(store)) bytes")
        #expect(walBytes(store) <= Int(SQLiteConnection.walHardLimit + 200) * Self.page)
    }

    /// Once a reader pins a snapshot, retrying at the same read mark on every
    /// commit wastes work. Keep the hard-limit path live during continuous writes.
    @Test func aPinnedHardLimitDoesNotCheckpointEveryWrite() throws {
        let path = temporaryDirectory().appendingPathComponent("shadowcode.sqlite").path
        let writer = try SQLiteConnection(path: path)
        try writer.execute("CREATE TABLE entries(id INTEGER PRIMARY KEY, body BLOB)")
        try writer.execute("INSERT INTO entries VALUES (1, zeroblob(32))")
        let reader = try SQLiteConnection(path: path)
        try reader.execute("BEGIN")
        _ = try reader.query("SELECT body FROM entries WHERE id = 1")

        for _ in 0..<80 {
            if writer.walPages >= SQLiteConnection.walHardLimit { break }
            try writer.run("INSERT INTO entries(body) VALUES (zeroblob(500000))")
        }
        try #require(writer.walPages >= SQLiteConnection.walHardLimit)
        let first = writer.checkpoints
        try #require(first > 0)
        for i in 1...384 {
            try writer.run("UPDATE entries SET body = ? WHERE id = 1", [i])
        }
        let attempts = writer.checkpoints - first
        #expect(attempts > 0)
        #expect(attempts <= 4)
        try reader.execute("COMMIT")
        for i in 1...128 {
            try writer.run("UPDATE entries SET body = ? WHERE id = 1", [i])
            if writer.walPages == 0 { break }
        }
        #expect(writer.walPages == 0)
        #expect(try reader.query("PRAGMA integrity_check").first?.string("integrity_check") == "ok")
    }

    @Test func aClosedStoreIsNotKeptAliveByAPendingCheckpoint() async throws {
        let url = temporaryDirectory().appendingPathComponent("shadowcode.sqlite")
        weak var released: Store?
        do {
            let store = try Store(url: url)
            released = store
            try await burst(store, commits: 400, tag: "d")
        }
        #expect(released == nil)
    }

    /// Fails on build 926: when a concurrent reader pins a WAL snapshot during the idle
    /// checkpoint, `checkpointIfIdle()` returned `true` anyway and exited the checkpointer,
    /// leaving the WAL uncheckpointed even after the reader closed.
    @Test func aBlockedIdleCheckpointRetriesAfterTheReaderFinishes() async throws {
        let url = temporaryDirectory().appendingPathComponent("shadowcode.sqlite")
        let store = try Store(url: url)
        try await store.setSetting("seed", "1")

        // Pin a WAL read mark on a second connection before the burst so a passive checkpoint
        // cannot copy the burst's pages into the main database yet.
        var reader: SQLiteConnection? = try SQLiteConnection(path: url.path)
        try reader?.execute("BEGIN")
        _ = try reader?.query("SELECT value FROM settings WHERE key = ?", ["seed"])

        try await burst(store, commits: 500, tag: "blocked")
        #expect(try await eventually(.seconds(5)) { await store.walState().checkpoints >= 1 })
        #expect(await store.walState().pages > 0, "reader should have blocked a full checkpoint")

        // Release the reader; with no further writes, the idle checkpointer must retry and drain the WAL.
        try reader?.execute("COMMIT")
        reader = nil

        let drained = try await eventually(.seconds(5)) { await store.walState().pages == 0 }
        let remaining = await store.walState().pages
        #expect(drained, "WAL remained uncheckpointed after reader closed: \(remaining) pages")

        try await store.setSetting("after", "1")
        #expect(walBytes(store) <= 4 * 1_048_576 + 64 * 1_024)
    }
}

extension Store {
    func walState() -> (pages: Int32, checkpoints: Int) { (db.walPages, db.checkpoints) }
}
