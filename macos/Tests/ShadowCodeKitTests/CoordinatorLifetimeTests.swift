import Foundation
import Testing
@testable import ShadowCodeKit

@Suite(.serialized) struct CoordinatorLifetimeTests {
    enum Path: CaseIterable, Sendable { case initialized, started, observed }

    @Test(.timeLimit(.minutes(1)))
    func quittingDrainsABindingGatewayBeforeReleasingTheLibrary() async throws {
        let root = temporaryDirectory()
        let paths = AppPaths(root: root.appending(path: "library"))
        let c = try Coordinator(paths: paths, secrets: MemorySecretStore(), home: root, llamaServer: nil,
                                adapters: [:], locksLibrary: true)
        let (entered, signal) = AsyncStream<Void>.makeStream()
        let (release, finish) = AsyncStream<Void>.makeStream()
        let startup = Task {
            defer { signal.finish() }
            return try await c.bootstrap { gateway in
                signal.yield()
                for await _ in release {}
                _ = try await gateway.start()
            }
        }
        var arrivals = entered.makeAsyncIterator()
        let arrived = await arrivals.next() != nil
        defer { finish.finish() }
        try #require(arrived)
        let quit = Task { await c.shutdown() }
        let draining = try await eventually { await c.isDrainingStartup }
        #expect(draining)
        #expect(throws: ShadowError.self) {
            _ = try Coordinator(paths: paths, secrets: MemorySecretStore(), home: root, llamaServer: nil,
                                adapters: [:], locksLibrary: true)
        }
        finish.finish()
        await #expect(throws: ShadowError.cancelled) { _ = try await startup.value }
        await quit.value
        #expect(await c.gateway.baseURL == nil)
        await #expect(throws: ShadowError.cancelled) { _ = try await c.bootstrap() }
        let next = try Coordinator(paths: paths, secrets: MemorySecretStore(), home: root, llamaServer: nil,
                                   adapters: [:], locksLibrary: true)
        let report = try await next.bootstrap()
        #expect(!report.uncleanExit)
        await next.shutdown()
    }

    @Test(.timeLimit(.minutes(1)))
    func quittingCancelsAListenerThatNeverFinishesBinding() async throws {
        let root = temporaryDirectory()
        let c = try Coordinator(paths: AppPaths(root: root.appending(path: "library")),
                                secrets: MemorySecretStore(), home: root, llamaServer: nil, adapters: [:])
        let (arrivals, signal) = AsyncStream<Void>.makeStream()
        let startup = Task {
            defer { signal.finish() }
            return try await c.bootstrap { gateway in
                _ = try await gateway.start(timeout: .seconds(40)) { _, _ in signal.yield() }
            }
        }
        var iterator = arrivals.makeAsyncIterator()
        let arrived = await iterator.next() != nil
        try #require(arrived)
        let before = ContinuousClock.now
        await c.shutdown()
        #expect(before.duration(to: .now) < .seconds(10))
        await #expect(throws: ShadowError.cancelled) { _ = try await startup.value }
        #expect(await c.gateway.baseURL == nil)
    }

    /// No strong references to the services being checked.
    private final class Probe {
        weak var store: Store?
        weak var coordinator: Coordinator?
        weak var gateway: InferenceGateway?
        weak var bridge: ShadowBridge?

        init(_ c: Coordinator, gateway: InferenceGateway) {
            coordinator = c
            store = c.store
            bridge = c.bridge
            self.gateway = gateway
        }
        var released: Bool { store == nil && coordinator == nil && gateway == nil && bridge == nil }
    }

    private func open(_ index: Int, in root: URL, path: Path) async throws -> Probe {
        let paths = AppPaths(root: root.appending(path: "session-\(index)"))
        let c = try Coordinator(paths: paths, secrets: MemorySecretStore(), home: root, llamaServer: nil, adapters: [:])
        let probe = Probe(c, gateway: await c.gateway)
        guard path != .initialized else { return probe }
        try await c.bootstrap()
        if path == .observed {
            let stream = await c.events()
            let listener = Task { for await _ in stream {} }
            await c.shutdown()
            await listener.value
            // A late subscriber must not wait forever after shutdown either.
            for await _ in await c.events() { Issue.record("Unexpected event after shutdown") }
        } else {
            await c.shutdown()
        }
        return probe
    }

    @Test(.timeLimit(.minutes(1)), arguments: Path.allCases)
    func closedCoordinatorsReleaseTheirStores(path: Path) async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let initial = EnduranceTests.openFiles
        var probes: [Probe] = []
        for index in 0..<16 { probes.append(try await open(index, in: root, path: path)) }
        let released = try await eventually(.seconds(3)) { probes.allSatisfy(\.released) }
        print("RETAIN path=\(path) openStores=\(probes.filter { $0.store != nil }.count) fd=\(initial)->\(EnduranceTests.openFiles)")
        #expect(released)
    }
}
