import Foundation

/// What a click on a link in an agent's message may do. Agent text is untrusted (Grok Bot's
/// results come from the internet), so only web and mail links open, and files only when
/// they are ShadowCode's own copies of viewable documents inside its data folder; a link can
/// never launch an app, run a script or reach other folders.
public enum LinkPolicy {
    public enum Decision: Equatable, Sendable {
        case open
        case refuse(String)
    }

    public static let viewableExtensions: Set<String> = ["pdf", "png", "jpg", "jpeg", "md", "txt", "csv"]

    public static func decide(_ url: URL, dataRoot: URL?) -> Decision {
        switch url.scheme?.lowercased() {
        case "http", "https", "mailto":
            return .open
        case "file":
            guard let dataRoot else { return .refuse("ShadowCode opens only files it saved itself.") }
            if let host = url.host, !host.isEmpty, host.lowercased() != "localhost" {
                return .refuse("ShadowCode opens only files it saved itself.")
            }
            let target = url.standardizedFileURL.resolvingSymlinksInPath().path
            let root = dataRoot.standardizedFileURL.resolvingSymlinksInPath().path
            guard target.hasPrefix(root.hasSuffix("/") ? root : root + "/") else {
                return .refuse("ShadowCode opens only files it saved itself.")
            }
            guard viewableExtensions.contains(URL(fileURLWithPath: target).pathExtension.lowercased()) else {
                return .refuse("ShadowCode doesn't open this kind of file from a message.")
            }
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: target, isDirectory: &isDirectory), !isDirectory.boolValue else {
                return .refuse("That file isn't there any more.")
            }
            return .open
        default:
            return .refuse("ShadowCode doesn't open this kind of link from a message.")
        }
    }
}
