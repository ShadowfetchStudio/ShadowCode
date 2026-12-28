import Darwin
import Foundation
import Testing
@testable import ShadowCodeKit

/// A third-party editor that ignores advisory locks saves the same file while ShadowCode
/// resolves a conflict or applies Undo. Each case acts at a fixed point around the exchange
/// and then audits where every version ended up.
@Suite struct UnlockedWriterTests {
    private struct Folder {
        let root: URL
        let file: URL
        var extras: [String] {
            ((try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? []).filter { $0 != file.lastPathComponent }
        }
    }

    private func folder(_ body: (Folder) throws -> Void) throws {
        let root = kitTestScratch.appendingPathComponent("sc-unlocked-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("scene.txt")
        try Data("first".utf8).write(to: file)
        try body(Folder(root: root, file: file))
    }

    /// Writes in place through a descriptor, the way an editor that never renames saves.
    private func overwrite(_ fd: Int32, _ text: String) {
        let bytes = Array(text.utf8)
        precondition(ftruncate(fd, 0) == 0)
        precondition(pwrite(fd, bytes, bytes.count, 0) == bytes.count)
    }

    /// Saves the usual way: a new file renamed over the old one.
    private func renameSave(_ url: URL, _ text: String) {
        let temp = url.deletingLastPathComponent().appendingPathComponent("editor-\(UUID().uuidString)")
        precondition((try? Data(text.utf8).write(to: temp)) != nil)
        precondition(rename(temp.path, url.path) == 0)
    }

    private func linkCount(_ fd: Int32) -> nlink_t {
        var info = stat()
        return fstat(fd, &info) == 0 ? info.st_nlink : 0
    }

    @Test func writeDuringDescriptorHandoffRestoresTheEditorsBytes() throws {
        try folder { dir in
            let editor = open(dir.file.path, O_WRONLY | O_CLOEXEC)
            try #require(editor >= 0)
            defer { close(editor) }
            var wrote = false
            let saved = try GuardedFileReplace.replace(dir.file, expected: Data("first".utf8), with: Data("second".utf8)) { phase, _ in
                if phase == .released && !wrote {
                    overwrite(editor, "other")
                    wrote = true
                }
            }
            #expect(wrote && !saved)
            #expect(try Data(contentsOf: dir.file) == Data("other".utf8))
            #expect(dir.extras.isEmpty)
        }
    }

    @Test func renameDuringHandoffDoesNotClaimTheSave() throws {
        try folder { dir in
            let saved = try GuardedFileReplace.replace(dir.file, expected: Data("first".utf8), with: Data("second".utf8)) { phase, _ in
                if phase == .released { renameSave(dir.file, "other") }
            }
            #expect(!saved)
            #expect(try Data(contentsOf: dir.file) == Data("other".utf8))
            #expect(dir.extras.isEmpty)
        }
    }

    @Test func finalInspectionReadsBytesEvenWhenFileTimesMatch() throws {
        try folder { dir in
            let fd = open(dir.file.path, O_RDWR | O_CLOEXEC)
            try #require(fd >= 0)
            defer { close(fd) }
            overwrite(fd, "other")
            // Model a filesystem reporting the same timestamp for both writes.
            var stamp = stat()
            try #require(fstat(fd, &stamp) == 0)
            let watch = try #require(RetiredFile(fd, stamp: stamp, baseline: Data("first".utf8),
                                                 original: dir.file, roomID: "review"))
            #expect(try watch.rescue(periodic: true) == nil)
            let copy = try #require(try watch.rescue())
            #expect(try Data(contentsOf: copy) == Data("other".utf8))
            #expect(try watch.rescue() == nil)
            #expect(dir.extras == [copy.lastPathComponent])
        }
    }

    @Test func inPlaceWriteRightAfterTheExchangeIsPutBack() throws {
        try folder { dir in
            let editor = open(dir.file.path, O_WRONLY | O_CLOEXEC)
            try #require(editor >= 0)
            defer { close(editor) }
            let saved = try GuardedFileReplace.replace(dir.file, expected: Data("first".utf8), with: Data("second".utf8)) { phase, _ in
                if phase == .exchanged { overwrite(editor, "theirs") }
            }
            #expect(!saved)
            #expect(try Data(contentsOf: dir.file) == Data("theirs".utf8))
            // The editor's descriptor still points at the live file.
            #expect(linkCount(editor) == 1)
            #expect(dir.extras.isEmpty)
        }
    }

    @Test func renameSaveRightAfterTheExchangeIsNotReportedAsSaved() throws {
        try folder { dir in
            let saved = try GuardedFileReplace.replace(dir.file, expected: Data("first".utf8), with: Data("second".utf8)) { phase, _ in
                if phase == .exchanged { renameSave(dir.file, "theirs") }
            }
            #expect(!saved, "ShadowCode's version is no longer on disk, so the save must not be reported")
            #expect(try Data(contentsOf: dir.file) == Data("theirs".utf8))
            #expect(dir.extras.isEmpty)
        }
    }

    @Test func equalLengthRewriteOfProposalWithRestoredModifiedTimeIsNotReportedAsSaved() throws {
        try folder { dir in
            let saved = try GuardedFileReplace.replace(dir.file, expected: Data("first".utf8), with: Data("second".utf8)) { phase, _ in
                guard phase == .displacedVerified else { return }
                let writer = open(dir.file.path, O_RDWR | O_CLOEXEC)
                defer { close(writer) }
                var info = stat()
                precondition(writer >= 0 && fstat(writer, &info) == 0)
                overwrite(writer, "theirs")
                precondition(futimens(writer, [info.st_atimespec, info.st_mtimespec]) == 0)
            }
            #expect(!saved)
            #expect(try Data(contentsOf: dir.file) == Data("theirs".utf8))
            #expect(dir.extras.isEmpty)
        }
    }

    @Test func writeToOldDescriptorDuringProposalVerificationSurvives() throws {
        try folder { dir in
            let fd = open(dir.file.path, O_RDWR | O_CLOEXEC)
            try #require(fd >= 0)
            defer { close(fd) }
            let saved = try GuardedFileReplace.replace(dir.file, expected: Data("first".utf8),
                                                       with: Data("proposal".utf8)) { phase, _ in
                guard phase == .proposalVerified else { return }
                var info = stat()
                precondition(fstat(fd, &info) == 0)
                let bytes = Array("other".utf8)
                precondition(pwrite(fd, bytes, bytes.count, 0) == bytes.count)
                precondition(futimens(fd, [info.st_atimespec, info.st_mtimespec]) == 0)
            }
            #expect(!saved)
            #expect(try Data(contentsOf: dir.file) == Data("other".utf8))
            #expect(dir.extras.isEmpty)
        }
    }

    @Test func inPlaceWriteAfterTheDisplacedCheckIsPutBack() throws {
        try folder { dir in
            let editor = open(dir.file.path, O_WRONLY | O_CLOEXEC)
            try #require(editor >= 0)
            defer { close(editor) }
            let saved = try GuardedFileReplace.replace(dir.file, expected: Data("first".utf8), with: Data("second".utf8)) { phase, _ in
                if phase == .displacedVerified { overwrite(editor, "theirs") }
            }
            #expect(!saved, "the other program's save must not be discarded with the displaced file")
            #expect(try Data(contentsOf: dir.file) == Data("theirs".utf8))
            #expect(dir.extras.isEmpty)
        }
    }

    @Test func inPlaceWriteIntoTheProposedFileDuringRecoveryIsKept() throws {
        try folder { dir in
            let editor = open(dir.file.path, O_WRONLY | O_CLOEXEC)
            try #require(editor >= 0)
            defer { close(editor) }
            var late: Int32 = -1
            defer { if late >= 0 { close(late) } }
            var failure: Error?
            do {
                _ = try GuardedFileReplace.replace(dir.file, expected: Data("first".utf8), with: Data("second".utf8)) { phase, _ in
                    switch phase {
                    case .exchanged:
                        overwrite(editor, "theirs")
                        late = open(dir.file.path, O_WRONLY | O_CLOEXEC) // ShadowCode's proposed file
                    case .swappedBackVerified:
                        overwrite(late, "late")
                    default: break
                    }
                }
            } catch { failure = error }
            #expect(try Data(contentsOf: dir.file) == Data("theirs".utf8))
            let kept = dir.extras.map { dir.root.appendingPathComponent($0) }
            #expect(kept.count == 1)
            #expect(kept.compactMap { try? Data(contentsOf: $0) } == [Data("late".utf8)])
            let message = failure.map { "\($0)" } ?? ""
            #expect(kept.allSatisfy { message.contains($0.path) }, "the kept copy must be reported: \(message)")
        }
    }

    @Test func aclsAndExtendedAttributesSurviveTheReplace() throws {
        try folder { dir in
            let path = dir.file.path
            let value = Array("kept".utf8)
            try #require(setxattr(path, "com.shadowcode.test", value, value.count, 0, 0) == 0)
            let chmod = Process()
            chmod.executableURL = URL(fileURLWithPath: "/bin/chmod")
            chmod.arguments = ["+a", "group:staff allow read,readattr", path]
            try chmod.run()
            chmod.waitUntilExit()
            try #require(chmod.terminationStatus == 0)
            let aclBefore = try #require(aclText(path))
            #expect(try GuardedFileReplace.replace(dir.file, expected: Data("first".utf8), with: Data("second".utf8)))
            #expect(try Data(contentsOf: dir.file) == Data("second".utf8))
            var buffer = [UInt8](repeating: 0, count: 16)
            let size = getxattr(path, "com.shadowcode.test", &buffer, buffer.count, 0, 0)
            #expect(size == value.count && Array(buffer.prefix(max(size, 0))) == value)
            #expect(aclText(path) == aclBefore)
            #expect(dir.extras.isEmpty)
        }
    }

    private func aclText(_ path: String) -> String? {
        guard let acl = acl_get_file(path, ACL_TYPE_EXTENDED) else { return nil }
        defer { acl_free(UnsafeMutableRawPointer(acl)) }
        guard let text = acl_to_text(acl, nil) else { return nil }
        defer { acl_free(text) }
        return String(cString: text)
    }

    /// Two uncooperative writers (one in place, one renaming) race a stream of guarded
    /// replaces. Every file ShadowCode removes after reporting a save must have held only
    /// bytes it expected, or bytes written after it finished; anything else is kept and named.
    @Test func racingUnlockedWritersNeverLoseBytesSilently() throws {
        try folder { dir in
            let shared = RaceLog()
            // Keep the original 1.5 s race. On a busy volume, keep both
            // writers contending until the workload is covered or time runs out.
            let start = ContinuousClock.now
            let sample = start + .milliseconds(1_500)
            let deadline = start + .seconds(15)
            let writers = DispatchGroup()
            for mode in 0..<2 {
                DispatchQueue.global().async(group: writers) {
                    var count = 0
                    while ContinuousClock.now < deadline && count < 4_000 && !shared.finished {
                        // Do not exhaust a writer's budget during a single slow flush.
                        if count >= 100 * (shared.attempts + 1) {
                            usleep(1_000)
                            continue
                        }
                        count += 1
                        let token = "w\(mode)-\(count)"
                        if mode == 0 {
                            let fd = open(dir.file.path, O_WRONLY | O_CLOEXEC)
                            guard fd >= 0 else { continue }
                            let bytes = Array(token.utf8)
                            _ = ftruncate(fd, 0)
                            if pwrite(fd, bytes, bytes.count, 0) == bytes.count { shared.didWrite(mode) }
                            shared.wrote(token, at: ContinuousClock.now)
                            close(fd)
                        } else {
                            let temp = dir.root.appendingPathComponent("editor-\(count)")
                            guard (try? Data(token.utf8).write(to: temp)) != nil else { continue }
                            shared.wrote(token, at: ContinuousClock.now)
                            if rename(temp.path, dir.file.path) == 0 { shared.didWrite(mode) }
                        }
                    }
                }
            }
            var calls = 0
            var initialCalls = 0
            var saved = 0
            var messages: [String] = []
            var displaced: [(fd: Int32, expected: Data, released: ContinuousClock.Instant)] = []
            defer { for item in displaced { close(item.fd) } }
            while ContinuousClock.now < deadline {
                guard let current = try? Data(contentsOf: dir.file) else { continue }
                calls += 1
                let proposal = Data("s\(calls)".utf8)
                shared.wrote("s\(calls)", at: ContinuousClock.now)
                var held: Int32 = -1
                var released = ContinuousClock.now
                do {
                    let ok = try GuardedFileReplace.replace(dir.file, expected: current, with: proposal) { phase, staging in
                        switch phase {
                        case .exchanged: held = open(staging.path, O_RDONLY | O_CLOEXEC)
                        case .released: released = ContinuousClock.now
                        default: break
                        }
                    }
                    if ok {
                        saved += 1
                        if held >= 0 { displaced.append((held, current, released)); held = -1 }
                    }
                } catch {
                    messages.append("\(error)")
                }
                if held >= 0 { close(held) }
                if ContinuousClock.now <= sample { initialCalls = calls }
                shared.progress(calls)
                if displaced.count > 120 { break }
                if ContinuousClock.now >= sample && calls >= 64 && !displaced.isEmpty && shared.bothWrote { break }
            }
            shared.finish()
            writers.wait()
            let elapsed = start.duration(to: .now)
            #expect(shared.bothWrote, "Both editors must change the file.")
            #expect(!displaced.isEmpty, "A successful save must be audited.")
            print("race elapsed \(elapsed), attempts at 1.5 seconds or earlier: \(initialCalls)")
            let kept = Set(dir.extras.filter { !$0.hasPrefix("editor-") }.compactMap {
                try? Data(contentsOf: dir.root.appendingPathComponent($0))
            })
            for name in dir.extras where !name.hasPrefix("editor-") {
                #expect(messages.contains { $0.contains(name) }, "unreported file \(name)")
            }
            var lost: [String] = []
            var late = 0
            for item in displaced {
                var info = stat()
                guard fstat(item.fd, &info) == 0, info.st_nlink == 0 else { continue }
                var buffer = [UInt8](repeating: 0, count: Int(info.st_size))
                let count = pread(item.fd, &buffer, buffer.count, 0)
                let bytes = Data(buffer.prefix(max(count, 0)))
                if bytes == item.expected || kept.contains(bytes) { continue }
                let token = String(decoding: bytes, as: UTF8.self)
                if let written = shared.time(token), written > item.released { late += 1; continue }
                lost.append(token)
            }
            #expect(lost.isEmpty, "bytes removed without being kept or reported: \(lost)")
            #expect(calls > 20)
            print("unlocked race: \(calls) replaces, \(saved) saved, \(messages.count) reported, \(kept.count) kept, \(late) late writes into removed files")
        }
    }
}

private final class RaceLog: @unchecked Sendable {
    private let lock = NSLock()
    private var times: [String: ContinuousClock.Instant] = [:]
    private var completed = 0
    private var stopped = false
    private var modes: Set<Int> = []
    var attempts: Int { lock.withLock { completed } }
    var finished: Bool { lock.withLock { stopped } }
    var bothWrote: Bool { lock.withLock { modes.count == 2 } }
    func progress(_ count: Int) { lock.withLock { completed = count } }
    func finish() { lock.withLock { stopped = true } }
    func didWrite(_ mode: Int) { _ = lock.withLock { modes.insert(mode) } }
    func wrote(_ token: String, at time: ContinuousClock.Instant) { lock.withLock { times[token] = time } }
    func time(_ token: String) -> ContinuousClock.Instant? { lock.withLock { times[token] } }
}
