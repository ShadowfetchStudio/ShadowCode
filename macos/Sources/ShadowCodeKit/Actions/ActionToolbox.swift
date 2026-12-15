import Foundation

/// ShadowCode's own tools for agents (D31): search Wikipedia, read a public web page, and
/// make a PDF document. Every call is an approval card first; nothing runs unasked.
public struct ActionToolbox: Sendable {
    /// What a call will do once approved, already checked.
    public enum Plan: Sendable, Equatable {
        case search(query: String, language: String, limit: Int)
        case fetch(URL)
        case document(title: String, markdown: String)
    }

    /// Where a session's results go.
    public struct Context: Sendable {
        public var roomID: String
        /// `<data>/Documents/<room>`.
        public var documents: URL
        public init(roomID: String, documents: URL) { self.roomID = roomID; self.documents = documents }
    }

    public struct Outcome: Sendable, Equatable {
        public var text: String
        public var isError: Bool
        /// One line for the room's tool list and Activity.
        public var summary: String
    }

    /// The most text handed back to the model from one page (a small local model's context
    /// fills quickly).
    public static let maxReturnedCharacters = 20_000

    public var fetcher: WebFetcher
    public var documents: DocumentMaker
    /// Wikipedia's address, `https://<language>.wikipedia.org` unless a test sets one.
    public var wikipediaBase: (@Sendable (String) -> URL)

    public init(fetcher: WebFetcher = WebFetcher(), documents: DocumentMaker = DocumentMaker(),
                wikipediaBase: @escaping @Sendable (String) -> URL = { URL(string: "https://\($0).wikipedia.org")! }) {
        self.fetcher = fetcher; self.documents = documents; self.wikipediaBase = wikipediaBase
    }

    // MARK: Tool definitions (MCP tools/list)

    public static let tools: [JSONValue] = [
        ["name": "web_search",
         "description": "Search Wikipedia for pages about a topic. Returns titles, links and short snippets. ShadowCode asks the person before each search.",
         "inputSchema": ["type": "object", "properties": [
            "query": ["type": "string", "description": "What to look for."],
            "language": ["type": "string", "description": "Wikipedia language code, such as en or de. Default en."],
            "limit": ["type": "integer", "description": "How many results, 1 to 10. Default 5."],
         ], "required": ["query"]]],
        ["name": "web_fetch",
         "description": "Read a public web page (http or https) and return its text. ShadowCode asks the person before each page.",
         "inputSchema": ["type": "object", "properties": [
            "url": ["type": "string", "description": "The full address, starting with https:// or http://."],
         ], "required": ["url"]]],
        ["name": "create_document",
         "description": "Make a PDF document from Markdown (headings, lists, bold, italic, code, links) and save it, with a Markdown copy, in ShadowCode's Documents folder for this room. ShadowCode asks the person first.",
         "inputSchema": ["type": "object", "properties": [
            "title": ["type": "string", "description": "The document's title, also its file name."],
            "markdown": ["type": "string", "description": "The whole document in Markdown."],
         ], "required": ["title", "markdown"]]],
    ]

    // MARK: Checking a call

    /// The plan for a call, or why it was refused (no card is shown for a refusal).
    public static func plan(tool: String, arguments: JSONValue) -> Result<Plan, ActionRefusal> {
        let args = arguments.object ?? [:]
        switch tool {
        case "web_search":
            guard let query = args["query"]?.string?.trimmingCharacters(in: .whitespacesAndNewlines), !query.isEmpty, query.count <= 300 else {
                return .failure(ActionRefusal("web_search needs a query of 1 to 300 characters."))
            }
            let language = args["language"]?.string?.lowercased() ?? "en"
            guard language.wholeMatch(of: /[a-z]{2,3}(-[a-z]{2,8})?/) != nil else {
                return .failure(ActionRefusal("language must be a Wikipedia language code such as en or de."))
            }
            let limit = min(max(args["limit"]?.int ?? 5, 1), 10)
            return .success(.search(query: query, language: language, limit: limit))
        case "web_fetch":
            guard let text = args["url"]?.string?.trimmingCharacters(in: .whitespacesAndNewlines), text.count <= 2_000,
                  let url = URL(string: text) else {
                return .failure(ActionRefusal("web_fetch needs a full web address (https://…)."))
            }
            if let reason = WebFetcher.refusal(for: url) { return .failure(ActionRefusal(reason)) }
            return .success(.fetch(url))
        case "create_document":
            let title = args["title"]?.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let markdown = args["markdown"]?.string ?? ""
            guard !title.isEmpty, title.count <= DocumentMaker.maxTitle else {
                return .failure(ActionRefusal("create_document needs a title of 1 to \(DocumentMaker.maxTitle) characters."))
            }
            guard !markdown.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, markdown.count <= DocumentMaker.maxMarkdown else {
                return .failure(ActionRefusal("create_document needs 1 to \(DocumentMaker.maxMarkdown.formatted()) characters of Markdown."))
            }
            return .success(.document(title: title, markdown: markdown))
        default:
            return .failure(ActionRefusal("ShadowCode has no tool called \(tool)."))
        }
    }

    /// The approval card for a plan.
    public static func card(_ plan: Plan, requestID: String) -> PermissionAsk {
        let options = [ApprovalOption(id: "allow_once", kind: "allow_once", name: "Allow once"),
                       ApprovalOption(id: "reject_once", kind: "reject_once", name: "Deny")]
        switch plan {
        case .search(let query, let language, _):
            return PermissionAsk(requestID: requestID, kind: .fetch, title: "Search Wikipedia for “\(query)”",
                                 detail: "Sends the search to \(language).wikipedia.org.", diffs: [], options: options)
        case .fetch(let url):
            return PermissionAsk(requestID: requestID, kind: .fetch, title: "Read \(url.host(percentEncoded: false) ?? "a web page")",
                                 detail: "Loads \(url.absoluteString) (no cookies or sign-ins; public addresses only).", diffs: [], options: options)
        case .document(let title, let markdown):
            let preview = markdown.count > 1_500 ? String(markdown.prefix(1_500)) + "\n…" : markdown
            return PermissionAsk(requestID: requestID, kind: .document, title: "Make the document “\(title)”",
                                 detail: "Saves \(DocumentMaker.fileName(title)).pdf and a Markdown copy in ShadowCode's Documents folder.\n\n\(preview)",
                                 diffs: [], options: options)
        }
    }

    // MARK: Running an approved plan

    public func perform(_ plan: Plan, context: Context) async -> Outcome {
        do {
            switch plan {
            case .search(let query, let language, let limit):
                return try await search(query, language: language, limit: limit)
            case .fetch(let url):
                let page = try await fetcher.fetch(url)
                var text = page.text
                var cut = page.truncated
                if text.count > Self.maxReturnedCharacters { text = String(text.prefix(Self.maxReturnedCharacters)); cut = true }
                var header = "URL: \(page.url.absoluteString)\nStatus: \(page.status)"
                if let title = page.title { header = "Title: \(title)\n" + header }
                if cut { text += "\n\n[The page was longer; ShadowCode returned the first part.]" }
                return Outcome(text: header + "\n\n" + text, isError: page.status >= 400,
                               summary: "Read \(page.url.host(percentEncoded: false) ?? "the page") (\(page.status))")
            case .document(let title, let markdown):
                let saved = try documents.save(title: title, markdown: markdown, in: context.documents)
                return Outcome(text: "Saved “\(title)” as a PDF (\(saved.pages) page\(saved.pages == 1 ? "" : "s")) in ShadowCode's Documents folder. "
                                   + "Give the person this link: [\(saved.pdf.lastPathComponent)](\(saved.pdf.absoluteString)). Markdown copy: \(saved.markdown.path)",
                               isError: false, summary: "Saved \(saved.pdf.lastPathComponent)")
            }
        } catch {
            let message = (error as? ShadowError)?.errorDescription ?? error.localizedDescription
            return Outcome(text: message, isError: true, summary: message)
        }
    }

    func search(_ query: String, language: String, limit: Int) async throws -> Outcome {
        var components = URLComponents(url: wikipediaBase(language).appendingPathComponent("w/api.php"), resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "action", value: "query"), URLQueryItem(name: "list", value: "search"),
                                 URLQueryItem(name: "srsearch", value: query), URLQueryItem(name: "srlimit", value: String(limit)),
                                 URLQueryItem(name: "format", value: "json"), URLQueryItem(name: "utf8", value: "1")]
        guard let url = components.url else { throw ShadowError.invalidInput("The search couldn't be made into an address.") }
        let page = try await fetcher.fetch(url)
        guard page.status == 200, let json = try? JSONValue.decode(Data(page.text.utf8)), let hits = json["query"]["search"].array else {
            throw ShadowError.unavailable(reason: "Wikipedia didn't return search results (status \(page.status)).", nextStep: nil)
        }
        guard !hits.isEmpty else { return Outcome(text: "No Wikipedia pages matched “\(query)”.", isError: false, summary: "No results") }
        let lines = hits.prefix(limit).enumerated().compactMap { index, hit -> String? in
            guard let title = hit["title"].string else { return nil }
            let path = title.replacingOccurrences(of: " ", with: "_").addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? title
            let link = wikipediaBase(language).appendingPathComponent("wiki").absoluteString + "/" + path
            let snippet = HTMLText.extract(hit["snippet"].string ?? "").text.replacingOccurrences(of: "\n", with: " ")
            return "\(index + 1). \(title) — \(link)\n   \(snippet)"
        }
        return Outcome(text: lines.joined(separator: "\n"), isError: false, summary: "\(lines.count) Wikipedia result\(lines.count == 1 ? "" : "s")")
    }
}

public struct ActionRefusal: Error, Sendable, Equatable {
    public var message: String
    public init(_ message: String) { self.message = message }
}
