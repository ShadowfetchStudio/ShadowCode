import Foundation

/// Disk use of ShadowCode's data folder, measured (allocated sizes), by category.
public struct StorageReport: Sendable, Equatable {
    public struct Item: Sendable, Equatable, Identifiable {
        public var id: String { name }
        public var name: String
        public var bytes: Int64
        public var detail: String
    }
    public var root: String
    public var items: [Item]
    /// Model files used where they are (linked, not stored in ShadowCode's folder).
    public var linkedModelBytes: Int64
    public var measuredAt: Date
    public var total: Int64 { items.reduce(0) { $0 + $1.bytes } }

    /// Walks the data folder without following links. Linked model files are counted
    /// separately: they belong to the user and deleting ShadowCode's data doesn't remove them.
    public static func measure(_ paths: AppPaths) -> StorageReport {
        func size(_ url: URL) -> Int64 {
            let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .isRegularFileKey, .isSymbolicLinkKey]
            guard let walker = FileManager.default.enumerator(at: url, includingPropertiesForKeys: Array(keys)) else { return 0 }
            var total: Int64 = 0
            for case let file as URL in walker {
                guard let values = try? file.resourceValues(forKeys: keys), values.isSymbolicLink != true,
                      values.isRegularFile == true else { continue }
                total += Int64(values.totalFileAllocatedSize ?? 0)
            }
            return total
        }
        func fileSize(_ url: URL) -> Int64 {
            Int64((try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey]).totalFileAllocatedSize) ?? 0)
        }
        let database = ["", "-wal", "-shm"].reduce(Int64(0)) { $0 + fileSize(URL(fileURLWithPath: paths.database.path + $1)) }
        var linked: Int64 = 0
        for file in (try? FileManager.default.contentsOfDirectory(at: paths.models, includingPropertiesForKeys: nil)) ?? [] {
            if let target = try? FileManager.default.destinationOfSymbolicLink(atPath: file.path) {
                linked += Int64((try? FileManager.default.attributesOfItem(atPath: target)[.size] as? NSNumber)?.int64Value ?? 0)
            }
        }
        let avatars = paths.root.appendingPathComponent("Avatars")
        let items = [
            Item(name: "Conversations and settings", bytes: database, detail: "Rooms, messages, tasks, approvals and memory (one database)."),
            Item(name: "Downloaded models", bytes: size(paths.models), detail: "Model files ShadowCode downloaded into its own folder."),
            Item(name: "Agent working folders", bytes: size(paths.agents), detail: "Each connected agent's private home and settings."),
            Item(name: "Agent pictures", bytes: size(avatars), detail: "Private copies of pictures you chose."),
            Item(name: "Logs", bytes: size(paths.logs), detail: "Diagnostic logs (credentials are removed before writing)."),
        ]
        return StorageReport(root: paths.root.path, items: items, linkedModelBytes: linked, measuredAt: .now)
    }
}

/// A diagnostics file the user can look at before saving: versions, hardware, recent
/// activity and log tails, with credentials removed and the home folder shortened to ~.
public enum DiagnosticsExport {
    public static func text(paths: AppPaths, activity: [ActivityEvent], schema: Int, appVersion: String, home: String = NSHomeDirectory(),
                            logTailBytes: Int = 256 << 10) -> String {
        var out = "ShadowCode diagnostics\n"
        out += "Created: \(ISO8601DateFormatter().string(from: .now))\n"
        out += "Version: \(appVersion)\nDatabase schema: \(schema)\nHardware: \(HardwareInfo.summary)\n\n"
        out += "## Recent activity (newest first)\n"
        let iso = ISO8601DateFormatter()
        for event in activity.prefix(500) { out += "\(iso.string(from: event.at)) [\(event.kind)] \(event.text)\n" }
        let logs = ((try? FileManager.default.contentsOfDirectory(at: paths.logs, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "log" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        for log in logs {
            guard let handle = try? FileHandle(forReadingFrom: log) else { continue }
            defer { try? handle.close() }
            let end = (try? handle.seekToEnd()) ?? 0
            try? handle.seek(toOffset: end > UInt64(logTailBytes) ? end - UInt64(logTailBytes) : 0)
            let data = (try? handle.readToEnd()) ?? Data()
            out += "\n## \(log.lastPathComponent) (last \(ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file)))\n"
            out += String(decoding: data, as: UTF8.self)
        }
        return sanitize(out, home: home)
    }

    /// Credentials removed (Redactor), and the user's home folder shown as ~.
    public static func sanitize(_ text: String, home: String) -> String {
        var clean = Redactor.redact(text)
        if home.count > 1 { clean = clean.replacingOccurrences(of: home, with: "~") }
        return clean
    }
}
