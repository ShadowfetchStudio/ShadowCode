import AppKit
import ShadowCodeKit
import SwiftUI

/// Native rendering of agent Markdown: paragraphs and inline styles through
/// `AttributedString(markdown:)`, headings, lists, quotes, and fenced code blocks with
/// light syntax colouring. Text is selectable and wraps naturally.
struct MarkdownView: View {
    let text: String
    /// More text is on its way. A code block without its end is then shown plain: colouring and
    /// laying out all of it again for every few words takes too long.
    var growing = false
    @State private var linkNotice: String?

    var body: some View {
        let blocks = MarkdownBlock.parse(text)
        let size = 32
        VStack(alignment: .leading, spacing: 8) {
            // Skip whole unchanged groups during streaming. Group positions
            // stay stable when the next paragraph starts.
            ForEach(Array(stride(from: 0, to: blocks.count, by: size)), id: \.self) { start in
                MarkdownGroup(blocks: blocks[start...].prefix(size).map {
                    MarkdownBlockView(block: $0, growing: growing, longCodeIsPlain: !ConversationView.isCurrentSystem)
                }, linkNotice: $linkNotice).equatable()
            }
            if let linkNotice {
                Text(verbatim: linkNotice).font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .onChange(of: text) { if !growing { self.linkNotice = nil } }
            }
        }
        .textSelection(.enabled)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The policy supplies fixed reasons. Never repeat a link or its path in feedback.
    static func refusal(for url: URL, dataRoot: URL?) -> String? {
        switch LinkPolicy.decide(url, dataRoot: dataRoot) {
        case .open: return nil
        case .refuse(let reason):
            Log("links").info("link_refused", reason)
            return reason + (url.isFileURL ? " Ask for a new copy as a PDF or text file." : " Ask for an HTTPS link.")
        }
    }
}

/// Own just this group. A retained slice can keep a whole older reply
/// alive. Compare the rendered states, including code style.
struct MarkdownGroup: View, Equatable {
    let blocks: [MarkdownBlockView]
    @Binding var linkNotice: String?
    @Environment(AppModel.self) private var model

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool { lhs.blocks == rhs.blocks }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(blocks.indices, id: \.self) { index in
                blocks[index].equatable()
            }
        }
        // Keep the URL action inside the equatable group. Replacing it on
        // the whole reply invalidates every paragraph on each streamed word.
        // All groups share the same reply-level refusal notice.
        .environment(\.openURL, OpenURLAction { url in
            let notice = MarkdownView.refusal(for: url, dataRoot: CustomAvatars.root)
            linkNotice = notice
            model.announcer.announceLatest(notice, key: "markdown-link")
            return notice == nil ? .systemAction : .discarded
        })
    }
}

struct MarkdownBlockView: View, Equatable {
    let block: MarkdownBlock
    var growing = false
    /// macOS 15 needs seconds to lay out the many colours of a long block, and the window waits for it.
    var longCodeIsPlain = false
    nonisolated static let longCode = 8 * 1024

    nonisolated static func == (a: Self, b: Self) -> Bool { a.block == b.block && a.isArriving == b.isArriving && a.isPlain == b.isPlain }

    /// Only a code block that is still arriving.
    private nonisolated var isArriving: Bool {
        if case .code(_, _, closed: false) = block { growing } else { false }
    }
    private nonisolated var isPlain: Bool {
        if case .code(_, let code, _) = block { isArriving || longCodeIsPlain && code.utf8.count > Self.longCode } else { false }
    }

    var body: some View {
        switch block {
        case .heading(let level, let content):
            rendered(content).font(level == 1 ? .title2.bold() : level == 2 ? .title3.bold() : .headline)
        case .paragraph(let content):
            rendered(content)
        case .bullet(let content):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("•").foregroundStyle(.secondary)
                rendered(content)
            }
        case .numbered(let number, let content):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(number).").monospacedDigit().foregroundStyle(.secondary)
                rendered(content)
            }
        case .quote(let content):
            rendered(content)
                .foregroundStyle(.hintInk)
                .padding(.leading, 10)
                .overlay(alignment: .leading) { Rectangle().fill(.quaternary).frame(width: 3) }
        case .code(let language, let code, _):
            CodeBlockView(language: language, code: code, coloured: !isPlain, inPieces: isArriving)
        }
    }

    // A link that fills a block can use a native Link. A selectable Text
    // exposes a separate accessibility rotor element with no reliable press.
    // Clear the nested link attribute so there is only one activation target.
    @ViewBuilder private func rendered(_ source: String) -> some View {
        let value = inline(source)
        if let destination = value.link {
            Link(destination: destination) {
                Text(value.settingAttributesForLinkLabel())
            }
            .textSelection(.disabled)
            .foregroundStyle(.linkInk)
        } else {
            Text(value)
        }
    }

    func inline(_ source: String) -> AttributedString {
        inlineMarkdown(source)
    }
}

private extension AttributedString {
    func settingAttributesForLinkLabel() -> AttributedString {
        var label = self
        label.link = nil
        return label
    }
}

/// Inline Markdown (`code`, *emphasis*, links), with links in the link ink.
func inlineMarkdown(_ text: String) -> AttributedString {
    guard var result = try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) else {
        return AttributedString(text)
    }
    for (link, range) in result.runs[\.link] where link != nil { result[range].foregroundColor = .linkInk }
    return result
}

enum MarkdownBlock: Equatable, Sendable {
    case heading(Int, String)
    case paragraph(String)
    case bullet(String)
    case numbered(Int, String)
    case quote(String)
    /// Language, text, and whether the closing fence has arrived.
    case code(String, String, closed: Bool)

    // LF cannot occur inside a multibyte scalar. Leave CR handling and
    // noncontiguous storage to the original Foundation separator rules.
    static func lines(_ text: String) -> [String] {
        if let lines = text.utf8.withContiguousStorageIfAvailable({ bytes -> [String]? in
            guard let base = bytes.baseAddress,
                  memchr(base, 13, bytes.count) == nil else { return nil }
            var result: [String] = []
            var start = 0
            while start < bytes.count, let next = memchr(base + start, 10, bytes.count - start) {
                let end = UnsafeRawPointer(base).distance(to: UnsafeRawPointer(next))
                result.append(String(decoding: bytes[start..<end], as: UTF8.self))
                start = end + 1
            }
            result.append(String(decoding: bytes[start...], as: UTF8.self))
            return result
        }), let lines {
            return lines
        }
        return text.components(separatedBy: "\n")
    }

    static func parse(_ text: String) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        var paragraph: [String] = []
        var code: [String]?
        var language = ""
        func flush() {
            guard let first = paragraph.first else { return }
            blocks.append(.paragraph(paragraph.count == 1 ? first : paragraph.joined(separator: "\n")))
            paragraph.removeAll(keepingCapacity: true)
        }
        for line in lines(text) {
            // Plain prose cannot start a block marker. Keep the line intact for
            // inline Markdown and avoid rescanning it for list punctuation.
            if code == nil {
                guard let first = line.utf8.first else { flush(); continue }
                if (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains(first) ||
                    (UInt8(ascii: "a")...UInt8(ascii: "z")).contains(first) {
                    paragraph.append(line)
                    continue
                }
            }
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") {
                if let lines = code {
                    blocks.append(.code(language, lines.joined(separator: "\n"), closed: true))
                    code = nil
                } else {
                    flush()
                    language = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                    code = []
                }
                continue
            }
            if code != nil { code?.append(line); continue }
            if trimmed.isEmpty { flush(); continue }
            if let hashes = trimmed.firstIndex(where: { $0 != "#" }), trimmed.hasPrefix("#"),
               trimmed[hashes] == " ", trimmed.distance(from: trimmed.startIndex, to: hashes) <= 6 {
                flush()
                blocks.append(.heading(trimmed.distance(from: trimmed.startIndex, to: hashes), String(trimmed[hashes...]).trimmingCharacters(in: .whitespaces)))
            } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("+ ") {
                flush()
                blocks.append(.bullet(String(trimmed.dropFirst(2))))
            } else if let dot = trimmed.firstIndex(of: "."), let number = Int(trimmed[..<dot]),
                      trimmed[trimmed.index(after: dot)...].hasPrefix(" ") {
                flush()
                blocks.append(.numbered(number, String(trimmed[trimmed.index(dot, offsetBy: 2)...])))
            } else if trimmed.hasPrefix("> ") {
                flush()
                blocks.append(.quote(String(trimmed.dropFirst(2))))
            } else {
                paragraph.append(line)
            }
        }
        if let lines = code { blocks.append(.code(language, lines.joined(separator: "\n"), closed: false)) }
        flush()
        return blocks
    }
}

struct CodeBlockView: View {
    let language: String
    let code: String
    var coloured = true
    /// Only the last piece of a block that is still arriving is laid out again. A finished block is
    /// one text, so that all of it can be selected.
    var inPieces = false

    /// The code in pieces of so many lines. The line break between two pieces is left out.
    static func pieces(_ code: String, lines: Int = 100) -> [Substring] {
        var pieces: [Substring] = []
        var start = code.startIndex, count = 0
        for index in code.utf8.indices where code.utf8[index] == 0x0A {
            count += 1
            if count == lines {
                pieces.append(code[start..<index])
                start = code.utf8.index(after: index)
                count = 0
            }
        }
        return pieces + [code[start...]]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(language.isEmpty ? "Code" : language).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(code, forType: .string)
                } label: { Label("Copy", systemImage: "doc.on.doc") }
                    .labelStyle(.iconOnly).buttonStyle(.borderless).controlSize(.small)
                    .help("Copy code")
            }
            .padding(.horizontal, 10).padding(.top, 6)
            ScrollView(.horizontal) {
                Group {
                    if inPieces {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(Self.pieces(code).enumerated()), id: \.offset) { _, piece in
                                Text(verbatim: piece.isEmpty ? " " : String(piece))
                            }
                        }
                    } else {
                        Text(coloured ? SyntaxHighlighter.highlight(code, language: language) : AttributedString(code))
                    }
                }
                .font(.system(.callout, design: .monospaced))
                .padding(10)
                .fixedSize(horizontal: true, vertical: false)
            }
        }
        .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

/// Small, dependency-free colouring: comments, strings, numbers and common keywords. The colours
/// are inks, so every word reads on the code block's fill.
enum SyntaxHighlighter {
    static let keywords: Set<String> = [
        "func", "let", "var", "if", "else", "for", "while", "return", "import", "struct", "class", "enum", "case", "switch",
        "guard", "try", "await", "async", "throw", "throws", "public", "private", "static", "def", "fn", "pub", "use", "mut",
        "impl", "match", "const", "function", "export", "from", "in", "of", "new", "true", "false", "nil", "null", "None",
        "self", "Self", "type", "interface", "extends", "package", "go", "defer", "with", "as", "elif", "lambda", "yield",
    ]

    static func highlight(_ code: String, language: String) -> AttributedString {
        var result = AttributedString()
        var plain = ""
        plain.reserveCapacity(128)
        func flushPlain() {
            guard !plain.isEmpty else { return }
            result.append(AttributedString(plain))
            plain.removeAll(keepingCapacity: true)
        }
        let hashComments = ["python", "py", "sh", "bash", "zsh", "ruby", "rb", "yaml", "yml", "toml"].contains(language.lowercased())
        for (index, line) in code.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            if index > 0 { plain.append("\n") }
            var rest = line
            while !rest.isEmpty {
                if rest.hasPrefix("//") || (hashComments && rest.hasPrefix("#")) {
                    flushPlain()
                    var piece = AttributedString(rest); piece.foregroundColor = InkColors.codeComment; result.append(piece); break
                }
                let first = rest.first!
                if first == "\"" || first == "'" {
                    flushPlain()
                    var end = rest.index(after: rest.startIndex)
                    while end < rest.endIndex {
                        if rest[end] == "\\" {
                            end = rest.index(after: end)
                            if end < rest.endIndex { end = rest.index(after: end) }
                            continue
                        }
                        if rest[end] == first {
                            end = rest.index(after: end)
                            break
                        }
                        end = rest.index(after: end)
                    }
                    var piece = AttributedString(rest[..<end]); piece.foregroundColor = InkColors.codeString; result.append(piece)
                    rest = rest[end...]
                } else if first.isLetter || first == "_" {
                    let end = rest.firstIndex { !($0.isLetter || $0.isNumber || $0 == "_") } ?? rest.endIndex
                    let word = String(rest[..<end])
                    if keywords.contains(word) {
                        flushPlain()
                        var piece = AttributedString(word)
                        piece.foregroundColor = InkColors.codeKeyword
                        result.append(piece)
                    } else {
                        plain.append(contentsOf: rest[..<end])
                    }
                    rest = rest[end...]
                } else if first.isNumber {
                    flushPlain()
                    let end = rest.firstIndex { !($0.isNumber || $0 == ".") } ?? rest.endIndex
                    var piece = AttributedString(rest[..<end]); piece.foregroundColor = InkColors.codeNumber; result.append(piece)
                    rest = rest[end...]
                } else {
                    let end = rest.firstIndex { ch in
                        ch == "\"" || ch == "'" || ch == "/" || (hashComments && ch == "#") || ch.isLetter || ch == "_" || ch.isNumber
                    } ?? rest.endIndex
                    if end == rest.startIndex {
                        plain.append(first)
                        rest = rest.dropFirst()
                    } else {
                        plain.append(contentsOf: rest[..<end])
                        rest = rest[end...]
                    }
                }
            }
        }
        flushPlain()
        return result
    }
}
