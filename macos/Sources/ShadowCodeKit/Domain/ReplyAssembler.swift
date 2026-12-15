import Foundation

/// Builds an agent's reply from streamed ACP message chunks.
///
/// ACP clients group `agent_message_chunk`s into one message by their `messageId`. Hermes
/// Agent 1.0.1 sometimes ends a turn with a chunk that restates the whole message it already
/// streamed under the same `messageId` (its exactly-once check compares the streamed text,
/// which kept the model's leading blank lines, with the trimmed final reply; when they differ
/// it sends "\n\n" + the full final text). Appending that chunk showed every such reply twice.
///
/// Rule: within one `messageId`, a chunk whose text (leading whitespace ignored) begins with
/// everything that message has shown so far replaces that message instead of extending it,
/// when that message is at least `minimumRestated` characters (token-sized chunks may repeat
/// a short word legitimately: "Yes" then " Yes, that works.").
/// Chunks without a `messageId` are only ever appended, so agents that don't group messages
/// are unaffected. Nothing is dropped: the restatement's extra text (for example Hermes's
/// file-mutation verifier note) is kept.
public struct ReplyAssembler: Sendable, Equatable {
    private struct Segment: Sendable, Equatable {
        var messageID: String?
        var text: String
    }

    private var segments: [Segment] = []
    public private(set) var restatementsReplaced = 0
    public static let minimumRestated = 16

    public init() {}

    public mutating func append(_ chunk: String, messageID: String?) {
        guard !chunk.isEmpty else { return }
        if let messageID, let last = segments.last, last.messageID == messageID {
            let shown = last.text.trimmingCharacters(in: .whitespacesAndNewlines)
            let incoming = chunk.drop(while: { $0.isWhitespace })
            if shown.count >= Self.minimumRestated, incoming.count >= shown.count, incoming.hasPrefix(shown) {
                segments[segments.count - 1].text = String(incoming)
                restatementsReplaced += 1
            } else {
                segments[segments.count - 1].text += chunk
            }
            return
        }
        if messageID == nil, let last = segments.last, last.messageID == nil {
            segments[segments.count - 1].text += chunk
            return
        }
        segments.append(Segment(messageID: messageID, text: chunk))
    }

    /// The reply as shown: messages in order, separated by a blank line when the agent didn't
    /// put one between them, without leading or trailing blank lines.
    public var text: String {
        var result = ""
        for segment in segments {
            if !result.isEmpty, segment.messageID != nil,
               !(result.last?.isNewline ?? true), !(segment.text.first?.isWhitespace ?? true) {
                result += "\n\n"
            }
            result += segment.text
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
