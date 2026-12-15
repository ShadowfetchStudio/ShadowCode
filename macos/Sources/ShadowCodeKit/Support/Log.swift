import Foundation
import os

/// Structured, sanitized logging through the unified log. Every dynamic value is redacted
/// first and logged as private, so neither credentials nor conversation text appear in
/// `log show` output on another account or in a sysdiagnose.
public struct Log: Sendable {
    private let logger: Logger
    public init(_ category: String) {
        logger = Logger(subsystem: Log.subsystem, category: category)
    }

    public static let subsystem = Bundle.main.bundleIdentifier ?? "com.shadowfetch.shadowcode"

    public func info(_ event: StaticString, _ detail: String = "") {
        let clean = Redactor.redact(detail)
        logger.info("\(event, privacy: .public) \(clean, privacy: .private)")
    }

    public func error(_ event: StaticString, _ detail: String = "") {
        let clean = Redactor.redact(detail)
        logger.error("\(event, privacy: .public) \(clean, privacy: .private)")
    }

    /// Values that are safe and useful in public logs: counts, durations, state names.
    public func metric(_ event: StaticString, _ value: String) {
        logger.notice("\(event, privacy: .public) \(value, privacy: .public)")
    }
}
