import Foundation
import Synchronization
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

    /// Hold only the maintenance gate. The writer must accept a new change
    /// without waiting for the background checkpoint to reach the disk.
    @Test func idleCheckpointYieldsToANewWrite() async throws {
        let store = try Store(url: temporaryDirectory().appendingPathComponent("shadowcode.sqlite"))
        let gate = await store.controlIdleCheckpoint()
        try await burst(store, commits: 500, tag: "idle")
        try await Task.sleep(for: Store.checkpointDelay)
        let entered = Mutex(false)
        let expired = Mutex(false)
        let release = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .utility).async {
            gate.withLock {
                entered.withLock { $0 = true }
                if release.wait(timeout: .now() + 8) == .timedOut {
                    expired.withLock { $0 = true }
                }
            }
        }
        defer { release.signal() }
        try #require(try await eventually(.seconds(3)) { entered.withLock { $0 } })
        let copy = Task { await store.checkpointIfIdle() }
        try #require(try await eventually(.seconds(4)) { await store.checkpointRunning })
        #expect(await store.checkpointIfIdle() == .busyWriting)
        try await store.setSetting("arrived", "while copying")
        #expect(try await store.setting("arrived") == "while copying")
        #expect(!expired.withLock { $0 })
        release.signal()
        // Even a successful copy may cover an earlier generation. The writer
        // must recheck the new log before declaring the work finished.
        #expect(await copy.value == .busyWriting)
        #expect(await store.walState().checkpoints == 0)
        // A queued copy should be cancelled if the next burst started before it.
        // Otherwise the next commit would restart the WAL in the middle of it.
        let before = await store.walState().pages
        try await store.setSetting("continued", "same burst")
        #expect(before >= SQLiteConnection.walSoftLimit)
        #expect(await store.walState().pages > before)
        try #require(try await eventually(.seconds(8)) { await store.checkpointIfIdle() == .done })
        #expect(await store.walState().pages == 0)
        let newConnection = try Store(url: store.url)
        #expect(try await newConnection.setting("continued") == "same burst")
        #expect(try await newConnection.setting("arrived") == "while copying")
        #expect(try await newConnection.setting("burst.idle.49")?.hasSuffix("499") == true)
    }

    @Test func idleWorkerWillNotCreateAMissingLibrary() async throws {
        let file = temporaryDirectory().appendingPathComponent("missing.sqlite")
        let result = await SQLiteConnection.checkpointIdleLog(path: file.path, gate: NSLock(), request: .init())
        #expect(result == nil)
        for suffix in ["", "-wal", "-shm", "-journal"] {
            #expect(!FileManager.default.fileExists(atPath: file.path + suffix))
        }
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

    @Test func partialCopyRestartsOnlyAfterThePinnedSnapshotEnds() async throws {
        let store = try Store(url: temporaryDirectory().appendingPathComponent("snapshot.sqlite"))
        _ = await store.controlIdleCheckpoint()
        try await store.setSetting("seed", "1")
        let reader = try SQLiteConnection(path: store.url.path, readOnly: true)
        try reader.execute("BEGIN")
        let seed = try reader.query("SELECT value FROM settings WHERE key = 'seed'")
        try #require(seed.first?.string("value") == "1")
        try await burst(store, commits: 500, tag: "snapshot")
        try await Task.sleep(for: Store.checkpointDelay)
        let first = ContinuousClock.now
        let pinned = await store.checkpointIfIdle()
        let partial = await store.walState()
        let release = ContinuousClock.now
        try reader.execute("COMMIT")
        let resumed = await store.checkpointIfIdle()
        let final = await store.walState()
        print("WAL-RETRY pinned=\(first.duration(to: release)) released=\(release.duration(to: .now)) pages=\(partial.pages)->\(final.pages)")
        #expect(pinned == .blocked)
        #expect(partial.checkpoints == 1)
        #expect(partial.pages >= SQLiteConnection.walSoftLimit)
        #expect(resumed == .done)
        #expect(final.pages == 0)
        #expect(final.checkpoints == partial.checkpoints + 1)
        try await store.setSetting("after", "1")
        #expect(walBytes(store) <= 4 * 1_048_576 + 64 * 1_024)
        let fresh = try SQLiteConnection(path: store.url.path, readOnly: true)
        let last = try fresh.query("SELECT value FROM settings WHERE key = 'burst.snapshot.49'")
        #expect(last.first?.string("value")?.hasSuffix("499") == true)
    }

    @Test func checkpointRetriesCountWorkerTimeAndKeepAnIdleGap() {
        #expect(IdleCheckpointer.retryDelay(.milliseconds(500), spent: .zero) == .milliseconds(500))
        #expect(IdleCheckpointer.retryDelay(.seconds(2), spent: .milliseconds(800)) == .milliseconds(1200))
        #expect(IdleCheckpointer.retryDelay(.seconds(4), spent: .seconds(7)) == .milliseconds(500))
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
    fileprivate func controlIdleCheckpoint() -> NSLock {
        // Drive the very same call by hand, without a second scheduled poll.
        db.onWalGrowth = nil
        return db.checkpointLock
    }

    func walState() -> (pages: Int32, checkpoints: Int) { (db.walPages, db.checkpoints) }
}
