import CoreGraphics
import CoreText
import Foundation

/// Makes a PDF from Markdown for an agent's `create_document` (D31): headings, paragraphs,
/// bullet and numbered lists, quotes, code blocks and rules; bold, italic, code and links
/// inside lines. Letter or A4 by region, a title and date at the top of each page, page
/// numbers at the bottom, the title and "ShadowCode" in the PDF's metadata. A Markdown copy
/// is saved beside it.
public struct DocumentMaker: Sendable {
    public static let maxTitle = 200
    public static let maxMarkdown = 200_000

    public enum PaperSize: Sendable, Equatable {
        case letter, a4
        var size: CGSize { self == .letter ? CGSize(width: 612, height: 792) : CGSize(width: 595.28, height: 841.89) }

        /// Letter where it is the usual paper, A4 elsewhere.
        public static func forRegion(_ region: String?) -> PaperSize {
            ["US", "CA", "MX", "PH", "CL", "CO", "VE", "GT", "CR", "PR", "DO", "SV", "NI", "PA"].contains(region ?? "") ? .letter : .a4
        }
    }

    public struct Saved: Sendable, Equatable {
        public var pdf: URL
        public var markdown: URL
        public var pages: Int
    }

    public var paper: PaperSize
    public var date: Date

    public init(paper: PaperSize = .forRegion(Locale.current.region?.identifier), date: Date = .now) {
        self.paper = paper; self.date = date
    }

    /// The file name a title becomes (letters, digits, spaces and a few marks; never empty).
    public static func fileName(_ title: String) -> String {
        let allowed = title.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) || " -_.,()".unicodeScalars.contains($0) ? Character($0) : " " }
        let collapsed = String(allowed).split(separator: " ").joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " ."))
        return collapsed.isEmpty ? "Document" : String(collapsed.prefix(80))
    }

    /// Writes `<folder>/<title>.pdf` and `.md`, adding " 2", " 3"… rather than replacing a file.
    public func save(title: String, markdown: String, in folder: URL) throws -> Saved {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title.count <= Self.maxTitle else { throw ShadowError.invalidInput("A document needs a title of 1 to \(Self.maxTitle) characters.") }
        guard !markdown.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, markdown.count <= Self.maxMarkdown else {
            throw ShadowError.invalidInput("A document needs 1 to \(Self.maxMarkdown.formatted()) characters of Markdown.")
        }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let base = Self.fileName(title)
        var name = base
        var number = 1
        while FileManager.default.fileExists(atPath: folder.appendingPathComponent(name + ".pdf").path)
                || FileManager.default.fileExists(atPath: folder.appendingPathComponent(name + ".md").path) {
            number += 1
            name = "\(base) \(number)"
        }
        let pdf = folder.appendingPathComponent(name + ".pdf")
        let md = folder.appendingPathComponent(name + ".md")
        let data = try render(title: title, markdown: markdown)
        try data.pdf.write(to: pdf, options: .withoutOverwriting)
        try Data(markdown.utf8).write(to: md, options: .withoutOverwriting)
        return Saved(pdf: pdf, markdown: md, pages: data.pages)
    }

    // MARK: Rendering

    public func render(title: String, markdown: String) throws -> (pdf: Data, pages: Int) {
        let body = Self.attributed(Self.blocks(markdown))
        let page = CGRect(origin: .zero, size: paper.size)
        let margin: CGFloat = 54
        let frameRect = CGRect(x: margin, y: margin + 18, width: page.width - 2 * margin, height: page.height - 2 * margin - 40)
        let framesetter = CTFramesetterCreateWithAttributedString(body as CFAttributedString)
        // First pass: where each page starts, so the footer can say "Page n of N".
        var ranges: [CFRange] = []
        var location = 0
        let length = CFAttributedStringGetLength(body as CFAttributedString)
        while location < length {
            let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: location, length: 0), CGPath(rect: frameRect, transform: nil), nil)
            let visible = CTFrameGetVisibleStringRange(frame)
            guard visible.length > 0 else { break }
            ranges.append(visible)
            location += visible.length
        }
        if ranges.isEmpty { ranges = [CFRange(location: 0, length: 0)] }

        let output = NSMutableData()
        guard let consumer = CGDataConsumer(data: output as CFMutableData) else { throw ShadowError.processFailed("The PDF couldn't be started.") }
        var box = page
        let info: [CFString: Any] = [kCGPDFContextTitle: title, kCGPDFContextCreator: "ShadowCode"]
        guard let context = CGContext(consumer: consumer, mediaBox: &box, info as CFDictionary) else {
            throw ShadowError.processFailed("The PDF couldn't be started.")
        }
        let dateText = date.formatted(date: .long, time: .omitted)
        for (index, range) in ranges.enumerated() {
            context.beginPDFPage(nil)
            let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: range.location, length: 0), CGPath(rect: frameRect, transform: nil), nil)
            CTFrameDraw(frame, context)
            Self.drawLine(title, font: Self.font(9, bold: true), color: Self.gray, at: CGPoint(x: margin, y: page.height - margin + 8),
                          maxWidth: page.width - 2 * margin - 140, in: context)
            Self.drawLine(dateText, font: Self.font(9), color: Self.gray, alignRightAt: page.width - margin, y: page.height - margin + 8, in: context)
            Self.drawLine("Page \(index + 1) of \(ranges.count)", font: Self.font(9), color: Self.gray,
                          centerAt: page.width / 2, y: margin - 20, in: context)
            context.endPDFPage()
        }
        context.closePDF()
        return (output as Data, ranges.count)
    }

    // MARK: Markdown blocks

    enum Block: Equatable {
        case heading(Int, String)
        case paragraph(String)
        case bullet(String, level: Int)
        case numbered(String, number: Int, level: Int)
        case quote(String)
        case code(String)
        case rule
    }

    static func blocks(_ markdown: String) -> [Block] {
        var blocks: [Block] = []
        var paragraph: [String] = []
        var code: [String]?
        func flush() {
            if !paragraph.isEmpty { blocks.append(.paragraph(paragraph.joined(separator: " "))); paragraph.removeAll() }
        }
        for raw in markdown.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: false) {
            let line = String(raw)
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if var open = code {
                if trimmed.hasPrefix("```") { blocks.append(.code(open.joined(separator: "\n"))); code = nil }
                else { open.append(line); code = open }
                continue
            }
            if trimmed.hasPrefix("```") { flush(); code = []; continue }
            if trimmed.isEmpty { flush(); continue }
            let indent = line.prefix { $0 == " " || $0 == "\t" }.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
            if let (level, text) = heading(trimmed) {
                flush(); blocks.append(.heading(level, text)); continue
            }
            if trimmed.wholeMatch(of: /([-*_])(\s*\1){2,}/) != nil { flush(); blocks.append(.rule); continue }
            if let match = trimmed.wholeMatch(of: /[-*+]\s+(.*)/) {
                flush(); blocks.append(.bullet(String(match.1), level: min(indent / 2, 4))); continue
            }
            if let match = trimmed.wholeMatch(of: /(\d{1,9})[.)]\s+(.*)/) {
                flush(); blocks.append(.numbered(String(match.2), number: Int(match.1) ?? 1, level: min(indent / 2, 4))); continue
            }
            if trimmed.hasPrefix(">") {
                flush(); blocks.append(.quote(String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces))); continue
            }
            paragraph.append(trimmed)
        }
        if let open = code { blocks.append(.code(open.joined(separator: "\n"))) }
        flush()
        return blocks
    }

    /// An ATX heading: 1-6 `#`, whitespace, the text, then optional closing `#`s (after
    /// whitespace, as CommonMark has it, so "# Learn C#" keeps its "#"). Read by hand: the
    /// regular expression it replaces (`(#{1,6})\s+(.*?)\s*#*`) backtracked over long runs of
    /// spaces, and a 200,000-character line from an agent took minutes (Crucible C5).
    static func heading(_ line: String) -> (level: Int, text: String)? {
        let level = line.prefix { $0 == "#" }.count
        guard (1...6).contains(level) else { return nil }
        let afterHashes = line.dropFirst(level)
        guard let first = afterHashes.first, first.isWhitespace else { return nil }
        var text = afterHashes.drop { $0.isWhitespace }
        var withoutClosing = text
        while withoutClosing.last == "#" { withoutClosing = withoutClosing.dropLast() }
        if withoutClosing.last?.isWhitespace ?? true { text = withoutClosing }
        while let last = text.last, last.isWhitespace { text = text.dropLast() }
        return (level, String(text))
    }

    // MARK: Attributed text

    static let gray = CGColor(gray: 0.45, alpha: 1)
    static let ink = CGColor(gray: 0.08, alpha: 1)
    static let linkColor = CGColor(srgbRed: 0.0, green: 0.36, blue: 0.75, alpha: 1)
    static let fontKey = NSAttributedString.Key(kCTFontAttributeName as String)
    static let colorKey = NSAttributedString.Key(kCTForegroundColorAttributeName as String)
    static let paragraphKey = NSAttributedString.Key(kCTParagraphStyleAttributeName as String)
    static let underlineKey = NSAttributedString.Key(kCTUnderlineStyleAttributeName as String)

    static func font(_ size: CGFloat, bold: Bool = false, italic: Bool = false, mono: Bool = false) -> CTFont {
        let base = mono ? CTFontCreateWithName("Menlo-Regular" as CFString, size - 1, nil)
            : CTFontCreateUIFontForLanguage(.system, size, nil) ?? CTFontCreateWithName("Helvetica" as CFString, size, nil)
        var traits: CTFontSymbolicTraits = []
        if bold { traits.insert(.traitBold) }
        if italic { traits.insert(.traitItalic) }
        guard !traits.isEmpty else { return base }
        return CTFontCreateCopyWithSymbolicTraits(base, size, nil, traits, traits) ?? base
    }

    static func paragraphStyle(before: CGFloat, after: CGFloat, indent: CGFloat = 0, firstIndent: CGFloat? = nil, lineSpacing: CGFloat = 2) -> CTParagraphStyle {
        var before = before, after = after, head = indent, first = firstIndent ?? indent, spacing = lineSpacing
        return withUnsafeBytes(of: &before) { b in withUnsafeBytes(of: &after) { a in withUnsafeBytes(of: &head) { h in
            withUnsafeBytes(of: &first) { f in withUnsafeBytes(of: &spacing) { s in
                let settings = [
                    CTParagraphStyleSetting(spec: .paragraphSpacingBefore, valueSize: MemoryLayout<CGFloat>.size, value: b.baseAddress!),
                    CTParagraphStyleSetting(spec: .paragraphSpacing, valueSize: MemoryLayout<CGFloat>.size, value: a.baseAddress!),
                    CTParagraphStyleSetting(spec: .headIndent, valueSize: MemoryLayout<CGFloat>.size, value: h.baseAddress!),
                    CTParagraphStyleSetting(spec: .firstLineHeadIndent, valueSize: MemoryLayout<CGFloat>.size, value: f.baseAddress!),
                    CTParagraphStyleSetting(spec: .lineSpacingAdjustment, valueSize: MemoryLayout<CGFloat>.size, value: s.baseAddress!),
                ]
                return CTParagraphStyleCreate(settings, settings.count)
            } }
        } } }
    }

    /// One line of Markdown with its inline styling (bold, italic, code, links).
    static func inline(_ text: String, size: CGFloat, bold: Bool = false, italic: Bool = false, color: CGColor = ink) -> NSMutableAttributedString {
        let result = NSMutableAttributedString()
        let parsed = (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
        for run in parsed.runs {
            let piece = String(parsed[run.range].characters)
            let intent = run.inlinePresentationIntent ?? []
            let isCode = intent.contains(.code)
            var attributes: [NSAttributedString.Key: Any] = [
                fontKey: font(size, bold: bold || intent.contains(.stronglyEmphasized), italic: italic || intent.contains(.emphasized), mono: isCode),
                colorKey: color,
            ]
            if run.link != nil {
                attributes[colorKey] = linkColor
                attributes[underlineKey] = CTUnderlineStyle.single.rawValue
            }
            result.append(NSAttributedString(string: piece, attributes: attributes))
            if let link = run.link, let scheme = link.scheme, ["http", "https", "mailto"].contains(scheme), piece != link.absoluteString {
                result.append(NSAttributedString(string: " (\(link.absoluteString))", attributes: [fontKey: font(size - 2), colorKey: gray]))
            }
        }
        return result
    }

    static func attributed(_ blocks: [Block]) -> NSAttributedString {
        let out = NSMutableAttributedString()
        func add(_ text: NSMutableAttributedString, _ style: CTParagraphStyle) {
            text.append(NSAttributedString(string: "\n"))
            text.addAttribute(paragraphKey, value: style, range: NSRange(location: 0, length: text.length))
            out.append(text)
        }
        for block in blocks {
            switch block {
            case .heading(let level, let text):
                let size: CGFloat = [22, 17, 14, 12.5, 11.5, 11][min(level, 6) - 1]
                add(inline(text, size: size, bold: true), paragraphStyle(before: level == 1 ? 6 : 12, after: 6))
            case .paragraph(let text):
                add(inline(text, size: 11), paragraphStyle(before: 0, after: 8))
            case .bullet(let text, let level):
                let indent = CGFloat(18 + level * 16)
                let line = NSMutableAttributedString(string: "•\t", attributes: [fontKey: font(11), colorKey: ink])
                line.append(inline(text, size: 11))
                add(line, listStyle(indent: indent))
            case .numbered(let text, let number, let level):
                let indent = CGFloat(22 + level * 16)
                let line = NSMutableAttributedString(string: "\(number).\t", attributes: [fontKey: font(11), colorKey: ink])
                line.append(inline(text, size: 11))
                add(line, listStyle(indent: indent))
            case .quote(let text):
                add(inline(text, size: 11, italic: true, color: gray), paragraphStyle(before: 2, after: 8, indent: 18))
            case .code(let text):
                let code = NSMutableAttributedString(string: text, attributes: [fontKey: font(10, mono: true), colorKey: ink])
                add(code, paragraphStyle(before: 2, after: 10, indent: 12, lineSpacing: 1))
            case .rule:
                add(NSMutableAttributedString(string: String(repeating: "─", count: 40), attributes: [fontKey: font(8), colorKey: gray]),
                    paragraphStyle(before: 4, after: 8))
            }
        }
        return out
    }

    static func listStyle(indent: CGFloat) -> CTParagraphStyle {
        var head = indent, first = indent - 14, after: CGFloat = 4, before: CGFloat = 0, spacing: CGFloat = 2
        let tab = CTTextTabCreate(.left, Double(indent), nil)
        let tabs = [tab] as CFArray
        var tabsRef: CFArray = tabs
        return withUnsafeBytes(of: &head) { h in withUnsafeBytes(of: &first) { f in withUnsafeBytes(of: &after) { a in
            withUnsafeBytes(of: &before) { b in withUnsafeBytes(of: &spacing) { s in withUnsafeBytes(of: &tabsRef) { t in
                let settings = [
                    CTParagraphStyleSetting(spec: .headIndent, valueSize: MemoryLayout<CGFloat>.size, value: h.baseAddress!),
                    CTParagraphStyleSetting(spec: .firstLineHeadIndent, valueSize: MemoryLayout<CGFloat>.size, value: f.baseAddress!),
                    CTParagraphStyleSetting(spec: .paragraphSpacing, valueSize: MemoryLayout<CGFloat>.size, value: a.baseAddress!),
                    CTParagraphStyleSetting(spec: .paragraphSpacingBefore, valueSize: MemoryLayout<CGFloat>.size, value: b.baseAddress!),
                    CTParagraphStyleSetting(spec: .lineSpacingAdjustment, valueSize: MemoryLayout<CGFloat>.size, value: s.baseAddress!),
                    CTParagraphStyleSetting(spec: .tabStops, valueSize: MemoryLayout<CFArray>.size, value: t.baseAddress!),
                ]
                return CTParagraphStyleCreate(settings, settings.count)
            } } }
        } } }
    }

    static func drawLine(_ text: String, font: CTFont, color: CGColor, at point: CGPoint, maxWidth: CGFloat, in context: CGContext) {
        var line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [fontKey: font, colorKey: color]) as CFAttributedString)
        if CTLineGetTypographicBounds(line, nil, nil, nil) > maxWidth {
            let ellipsis = CTLineCreateWithAttributedString(NSAttributedString(string: "…", attributes: [fontKey: font, colorKey: color]) as CFAttributedString)
            line = CTLineCreateTruncatedLine(line, maxWidth, .end, ellipsis) ?? line
        }
        context.textPosition = point
        CTLineDraw(line, context)
    }

    static func drawLine(_ text: String, font: CTFont, color: CGColor, alignRightAt right: CGFloat, y: CGFloat, in context: CGContext) {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [fontKey: font, colorKey: color]) as CFAttributedString)
        context.textPosition = CGPoint(x: right - CTLineGetTypographicBounds(line, nil, nil, nil), y: y)
        CTLineDraw(line, context)
    }

    static func drawLine(_ text: String, font: CTFont, color: CGColor, centerAt center: CGFloat, y: CGFloat, in context: CGContext) {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [fontKey: font, colorKey: color]) as CFAttributedString)
        context.textPosition = CGPoint(x: center - CTLineGetTypographicBounds(line, nil, nil, nil) / 2, y: y)
        CTLineDraw(line, context)
    }
}
