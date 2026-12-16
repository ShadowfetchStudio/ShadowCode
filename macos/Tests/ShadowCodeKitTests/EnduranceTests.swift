import Foundation
import Testing
@testable import ShadowCodeKit

/// Endurance: the gateway storm (several agents sharing the one model slot with plain,
/// streamed, abandoned, lingering and cancelled requests) round after round on one
/// long-lived gateway, with helper programs started and stopped between rounds. Runs only
/// with SHADOWCODE_ENDURANCE_MINUTES set; `scripts/endurance.sh` runs it at low priority and
/// samples the process from outside. Each round prints one ENDURANCE line (footprint, open
/// files, connections, queue). Fails on a wrong reply, a connection or queue slot left
/// behind, or open files that keep growing; memory growth is reported for the reader to judge.
@Suite(.serialized) struct EnduranceTests {
    static let minutes = ProcessInfo.processInfo.environment["SHADOWCODE_ENDURANCE_MINUTES"].flatMap(Double.init)

    static var openFiles: Int { (try? FileManager.default.contentsOfDirectory(atPath: "/dev/fd").count) ?? -1 }

    @Test(.enabled(if: minutes != nil), .timeLimit(.minutes(24 * 60))) func gatewayStormRoundAfterRound() async throws {
        let duration = (Self.minutes ?? 1) * 60
        let base = GatewayTests()
        let harness = try await base.makeHarness(maxWaiting: 12)
        defer { Task { await harness.gateway.stop() } }
        var tokens: [String] = []
        for index in 0..<8 { tokens.append(try await harness.gateway.token(for: "stress-\(index)")) }
        let started = Date()
        var round = 0, served = 0, wrong: [String] = [], leftOpen: [Int] = []
        var samples: [(minutes: Double, footprintMB: Double, files: Int)] = []
        while Date().timeIntervalSince(started) < duration {
            round += 1
            let outcome = await StressGatewayTests.storm(base: base, harness: harness, tokens: tokens, perAgent: 20)
            served += outcome.ok
            wrong += outcome.wrong
            var open = await harness.gateway.openConnections
            let deadline = Date().addingTimeInterval(20)
            while open > 0 && Date() < deadline { try await Task.sleep(for: .milliseconds(100)); open = await harness.gateway.openConnections }
            if open > 0 { leftOpen.append(round) }
            let stats = await harness.gateway.stats
            #expect(stats.active == 0 && stats.waiting == 0, "round \(round): queue left \(stats)")
            // Helper churn: start, talk to and stop a few programs, as rooms opening and closing do.
            for _ in 0..<4 {
                let helper = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: "/bin/cat"), arguments: [], grace: 1))
                try helper.write(Data("ping\n".utf8))
                var echoed = false
                for await line in helper.lines { echoed = String(decoding: line, as: UTF8.self) == "ping"; break }
                #expect(echoed, "round \(round): a helper didn't answer")
                await helper.stop()
            }
            let minutes = Date().timeIntervalSince(started) / 60
            let footprint = Double(SystemMemory.ownFootprint) / 1_048_576
            let files = Self.openFiles
            samples.append((minutes, footprint, files))
            print(String(format: "ENDURANCE round=%d t=%.2fmin footprintMB=%.1f files=%d open=%d ok=%d busy=%d other=%d wrong=%d served=%d",
                         round, minutes, footprint, files, open, outcome.ok, outcome.busy, outcome.other.count, outcome.wrong.count, served))
        }
        // Growth after warm-up (the first quarter of the rounds), as a least-squares slope.
        let settled = Array(samples.dropFirst(max(1, samples.count / 4)))
        let slope = Self.slope(settled.map { ($0.minutes, $0.footprintMB) }) * 60
        let filesSlope = Self.slope(settled.map { ($0.minutes, Double($0.files)) }) * 60
        print(String(format: "ENDURANCE done rounds=%d served=%d footprintMB first=%.1f last=%.1f slopeMBperHour=%.2f filesFirst=%d filesLast=%d filesPerHour=%.2f",
                     round, served, samples.first?.footprintMB ?? 0, samples.last?.footprintMB ?? 0, slope,
                     samples.first?.files ?? 0, samples.last?.files ?? 0, filesSlope))
        #expect(wrong.isEmpty, "wrong replies: \(wrong.prefix(5))")
        #expect(leftOpen.isEmpty, "connections left open after rounds \(leftOpen.prefix(10))")
        #expect(served > 0)
        if let first = settled.first, let last = settled.last { #expect(last.files <= first.files + 8, "open files grew from \(first.files) to \(last.files)") }
    }

    static func slope(_ points: [(Double, Double)]) -> Double {
        guard points.count > 1 else { return 0 }
        let n = Double(points.count)
        let meanX = points.map(\.0).reduce(0, +) / n, meanY = points.map(\.1).reduce(0, +) / n
        let numerator = points.reduce(0) { $0 + ($1.0 - meanX) * ($1.1 - meanY) }
        let denominator = points.reduce(0) { $0 + ($1.0 - meanX) * ($1.0 - meanX) }
        return denominator == 0 ? 0 : numerator / denominator
    }
}
