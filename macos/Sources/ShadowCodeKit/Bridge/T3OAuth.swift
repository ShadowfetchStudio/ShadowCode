import CryptoKit
import Foundation
import Network

/// T3 Code's OAuth for outside MCP clients, exactly as T3 Code documents it
/// (docs/user/outside-agents.md): metadata discovery, dynamic client registration (no
/// client secret), PKCE S256, and the owner approving on T3 Code's own sign-in page in
/// their browser. ShadowCode receives the code on a one-shot loopback redirect
/// (RFC 8252 §7.3) and never sees the owner's T3 password or pairing code.
public enum T3OAuth {
    public struct AuthorizationServer: Sendable, Equatable, Codable {
        public var issuer: String
        public var authorizationEndpoint: URL
        public var tokenEndpoint: URL
        public var registrationEndpoint: URL
        public var revocationEndpoint: URL?
        /// The protected resource (the MCP URL) tokens are issued for.
        public var resource: String
        public var scopesSupported: [String]
    }

    public struct Token: Sendable, Equatable {
        public var accessToken: String
        public var expiresAt: Date
        public var scope: String
    }

    /// The pieces of one sign-in, kept between opening the browser and the redirect.
    public struct PendingSignIn: Sendable {
        public var server: AuthorizationServer
        public var clientID: String
        public var redirectURI: String
        public var state: String
        public var verifier: String
        public var authorizeURL: URL
    }

    /// Accepts what the user pastes from T3 Code (Settings → Sharing & access → MCP URL),
    /// or the environment address without `/mcp`. OAuth needs https, or http on this Mac
    /// only (T3 Code's own rule); a plain http address on the network is refused because
    /// the sign-in would travel unencrypted.
    public static func normalize(_ text: String) throws -> URL {
        var trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.contains("://") { trimmed = "http://" + trimmed }
        guard var components = URLComponents(string: trimmed), let scheme = components.scheme?.lowercased(),
              let host = components.host?.lowercased(), !host.isEmpty else {
            throw ShadowError.invalidInput("That doesn't look like an address. Copy the MCP URL from T3 Code › Settings › Sharing & access.")
        }
        guard components.user == nil, components.password == nil else {
            throw ShadowError.invalidInput("The address must not contain a user name or password.")
        }
        let loopback = ["localhost", "127.0.0.1", "::1", "[::1]"].contains(host)
        guard scheme == "https" || (scheme == "http" && loopback) else {
            throw ShadowError.invalidInput("T3 Code signs in only over https, or http on this Mac (localhost). Turn on T3 Connect in T3 Code to get an https address.")
        }
        components.scheme = scheme
        components.query = nil
        components.fragment = nil
        var path = components.path
        while path.hasSuffix("/") { path.removeLast() }
        if !path.hasSuffix("/mcp") { path += "/mcp" }
        components.path = path
        guard let url = components.url else { throw ShadowError.invalidInput("That address couldn't be read.") }
        return url
    }

    static func get(_ url: URL, session: URLSession) async throws -> JSONValue {
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await fetch(request, session: session)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw MCPError.http((response as? HTTPURLResponse)?.statusCode ?? 0) }
        return try JSONValue.decode(data)
    }

    static func fetch(_ request: URLRequest, session: URLSession) async throws -> (Data, URLResponse) {
        do { return try await session.data(for: request) } catch { throw MCPClient.network(error) }
    }

    /// RFC 9728 protected-resource metadata, then RFC 8414 authorization-server metadata.
    public static func discover(mcpURL: URL, session: URLSession) async throws -> AuthorizationServer {
        guard var base = URLComponents(url: mcpURL, resolvingAgainstBaseURL: false) else { throw MCPError.malformed("address") }
        let resourcePath = base.path
        base.path = "/.well-known/oauth-protected-resource" + resourcePath
        let resourceMeta: JSONValue
        do { resourceMeta = try await get(base.url!, session: session) } catch MCPError.http(404) {
            throw ShadowError.unavailable(reason: "There's no T3 Code MCP endpoint at that address.",
                                          nextStep: "In T3 Code, open Settings › Sharing & access and copy the MCP URL.")
        }
        guard let issuerText = resourceMeta["authorization_servers"][0].string, let issuer = URL(string: issuerText) else {
            throw MCPError.malformed("no authorization server")
        }
        guard issuer.scheme == mcpURL.scheme, issuer.host == mcpURL.host, issuer.port == mcpURL.port else {
            // A different sign-in host would be handed our redirect; refuse rather than follow.
            throw ShadowError.denied("T3 Code named a sign-in server on another host (\(issuer.host ?? "?")). ShadowCode only signs in with the environment itself.")
        }
        var metaURL = URLComponents(url: issuer, resolvingAgainstBaseURL: false)!
        let issuerPath = metaURL.path == "/" ? "" : metaURL.path
        metaURL.path = "/.well-known/oauth-authorization-server" + issuerPath
        let meta = try await get(metaURL.url!, session: session)
        guard let auth = meta["authorization_endpoint"].string.flatMap(URL.init(string:)),
              let token = meta["token_endpoint"].string.flatMap(URL.init(string:)),
              let registration = meta["registration_endpoint"].string.flatMap(URL.init(string:)) else {
            throw MCPError.malformed("authorization server metadata")
        }
        let revocation: URL?
        if let rawRevocation = meta["revocation_endpoint"].string, !rawRevocation.isEmpty {
            guard let parsed = URL(string: rawRevocation) else {
                throw ShadowError.denied("T3 Code's sign-in metadata has an invalid revocation address.")
            }
            revocation = parsed
        } else {
            revocation = nil
        }
        guard (meta["code_challenge_methods_supported"].array ?? []).contains("S256") else {
            throw ShadowError.denied("This server doesn't offer PKCE (S256), so ShadowCode won't sign in to it.")
        }
        let endpoints = [auth, token, registration] + (revocation.map { [$0] } ?? [])
        for endpoint in endpoints where endpoint.scheme != mcpURL.scheme || endpoint.host != mcpURL.host || endpoint.port != mcpURL.port {
            throw ShadowError.denied("T3 Code's sign-in metadata points at another host or scheme (\(endpoint.absoluteString)).")
        }
        return AuthorizationServer(issuer: meta["issuer"].string ?? issuerText, authorizationEndpoint: auth, tokenEndpoint: token,
                                   registrationEndpoint: registration,
                                   revocationEndpoint: revocation,
                                   resource: resourceMeta["resource"].string ?? mcpURL.absoluteString,
                                   scopesSupported: meta["scopes_supported"].array?.compactMap(\.string) ?? [])
    }

    /// RFC 7591 dynamic registration (a public client: no secret).
    public static func register(_ server: AuthorizationServer, redirectURI: String, session: URLSession) async throws -> String {
        var request = URLRequest(url: server.registrationEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONValue.object([
            "client_name": "ShadowCode", "redirect_uris": .array([.string(redirectURI)]),
            "token_endpoint_auth_method": "none",
        ]).encoded()
        let (data, response) = try await fetch(request, session: session)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let json = try? JSONValue.decode(data)
        guard status == 200 || status == 201, let id = json?["client_id"].string else {
            throw ShadowError.unavailable(reason: "T3 Code didn't register ShadowCode: \(json?["error_description"].string ?? "HTTP \(status)").",
                                          nextStep: "Check that T3 Code is up to date, then try again.")
        }
        return id
    }

    public static func pkce() -> (verifier: String, challenge: String) {
        let verifier = Tokens.random()
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return (verifier, base64url(Data(digest)))
    }

    static func base64url(_ data: Data) -> String {
        data.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    public static func authorizeURL(_ server: AuthorizationServer, clientID: String, redirectURI: String, challenge: String,
                                    state: String) -> URL {
        var components = URLComponents(url: server.authorizationEndpoint, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "response_type", value: "code"), URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI), URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"), URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "resource", value: server.resource),
        ]
        return components.url!
    }

    static func form(_ fields: [(String, String)]) -> Data {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return Data(fields.map { "\($0.0)=\($0.1.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")" }
            .joined(separator: "&").utf8)
    }

    public static func exchange(_ pending: PendingSignIn, code: String, session: URLSession) async throws -> Token {
        var request = URLRequest(url: pending.server.tokenEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = form([("grant_type", "authorization_code"), ("code", code), ("redirect_uri", pending.redirectURI),
                                 ("client_id", pending.clientID), ("code_verifier", pending.verifier),
                                 ("resource", pending.server.resource)])
        let (data, response) = try await fetch(request, session: session)
        let json = try? JSONValue.decode(data)
        guard (response as? HTTPURLResponse)?.statusCode == 200, let access = json?["access_token"].string, !access.isEmpty else {
            throw ShadowError.denied("T3 Code didn't accept the sign-in: \(json?["error_description"].string ?? "no token"). Start again.")
        }
        let seconds = json?["expires_in"].number ?? 0
        return Token(accessToken: access, expiresAt: Date(timeIntervalSinceNow: seconds), scope: json?["scope"].string ?? "")
    }

    public enum Revocation: String, Codable, Sendable {
        case acknowledged, unavailable, unconfirmed, noBoundToken

        public var message: String {
            if self == .acknowledged { return "T3 Code acknowledged the request to revoke this token." }
            let reason = switch self {
            case .unavailable: "T3 Code provided no revocation address."
            case .noBoundToken: "ShadowCode couldn't read a token for this connection."
            default: "T3 Code didn't confirm revocation."
            }
            return reason + " Check this connection in T3 Code and revoke its access there."
        }
    }

    private final class NoRedirect: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest) async -> URLRequest? { nil }
    }

    /// RFC 7009 also returns 200 for an already invalid token. No other session is implied.
    @discardableResult
    public static func revoke(_ server: AuthorizationServer, token: String, session: URLSession) async -> Revocation {
        guard let endpoint = server.revocationEndpoint else { return .unavailable }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = form([("token", token), ("token_type_hint", "access_token")])
        guard let (_, response) = try? await session.data(for: request, delegate: NoRedirect()),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return .unconfirmed }
        return .acknowledged
    }

    /// Validates the redirect: the state we sent (compared in constant time), the issuer
    /// T3 Code names (RFC 9207, against mix-up), and either a code or an error.
    public static func code(fromCallbackQuery query: String, state: String, issuer: String) throws -> String {
        let items = URLComponents(string: "?" + query)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        guard let returned = value("state"), Tokens.constantTimeEqual(returned, state) else {
            throw ShadowError.denied("The sign-in reply didn't match this request, so it was ignored. Start again.")
        }
        if let iss = value("iss"), iss != issuer {
            throw ShadowError.denied("The sign-in reply came from a different server (\(iss)). Start again.")
        }
        if let error = value("error") {
            if error == "access_denied" { throw ShadowError.denied("Access was declined in T3 Code.") }
            throw ShadowError.denied("T3 Code ended the sign-in: \(value("error_description") ?? error).")
        }
        guard let code = value("code"), !code.isEmpty else { throw ShadowError.denied("The sign-in reply had no code.") }
        return code
    }
}

/// A one-shot HTTP listener on 127.0.0.1 for the OAuth redirect. It accepts only this
/// Mac's loopback, answers one `/callback`, then stops.
public final class LoopbackReceiver: @unchecked Sendable {
    private let lock = NSLock()
    private var listener: NWListener?
    private var waiter: CheckedContinuation<String, Error>?
    private var delivered: Result<String, Error>?
    private let queue = DispatchQueue(label: "shadowcode.oauth-loopback")
    public private(set) var port: UInt16 = 0

    public init() {}

    public var redirectURI: String { "http://127.0.0.1:\(port)/callback" }

    public func start() async throws {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        parameters.acceptLocalOnly = true
        let listener = try NWListener(using: parameters)
        let bound: UInt16 = try await withCheckedThrowingContinuation { continuation in
            let once = OnceFlag()
            listener.stateUpdateHandler = { state in
                switch state {
                case .ready: if once.take() { continuation.resume(returning: listener.port?.rawValue ?? 0) }
                case .failed(let error): if once.take() { continuation.resume(throwing: error) }
                case .cancelled: if once.take() { continuation.resume(throwing: CancellationError()) }
                default: break
                }
            }
            listener.newConnectionHandler = { [weak self] connection in
                guard let self else { connection.cancel(); return }
                let http = HTTPConnection(connection: connection, queue: self.queue)
                Task { await self.handle(http) }
            }
            listener.start(queue: queue)
        }
        lock.withLock {
            self.listener = listener
            port = bound
        }
    }

    private func handle(_ http: HTTPConnection) async {
        guard let request = try? await http.readRequest(bodyLimit: 0), request.method == "GET" else {
            await http.send(status: 400, contentType: "text/plain", body: Data("Bad request".utf8))
            await http.finish()
            return
        }
        guard request.path == "/callback" else {
            await http.send(status: 404, contentType: "text/plain", body: Data("Not found".utf8))
            await http.finish()
            return
        }
        let page = """
        <!doctype html><html><head><meta charset="utf-8"><title>ShadowCode</title>
        <style>body{font:15px -apple-system,system-ui;margin:4em auto;max-width:28em;color:#222}@media(prefers-color-scheme:dark){body{background:#1e1e1e;color:#eee}}</style>
        </head><body><h1>Back to ShadowCode</h1><p>T3 Code answered. You can close this tab; ShadowCode shows the result.</p></body></html>
        """
        await http.send(status: 200, contentType: "text/html; charset=utf-8", body: Data(page.utf8),
                        extraHeaders: ["Cache-Control": "no-store", "Referrer-Policy": "no-referrer"])
        await http.finish()
        deliver(.success(request.query))
    }

    private func deliver(_ result: Result<String, Error>) {
        let waiter = lock.withLock { () -> CheckedContinuation<String, Error>? in
            guard delivered == nil else { return nil }
            delivered = result
            defer { self.waiter = nil }
            return self.waiter
        }
        waiter?.resume(with: result)
        stop()
    }

    /// The redirect's query string, once the browser comes back (or a timeout/cancel).
    public func waitForCallback(timeout: Duration = .seconds(600)) async throws -> String {
        let timer = Task { [weak self] in
            try? await Task.sleep(for: timeout)
            if !Task.isCancelled {
                self?.deliver(.failure(ShadowError.timeout("No answer from T3 Code's sign-in page after \(Int(timeout.seconds / 60)) minutes. Start again when you're ready.")))
            }
        }
        defer { timer.cancel() }
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let ready = lock.withLock { () -> Result<String, Error>? in
                    if let delivered { return delivered }
                    waiter = continuation
                    return nil
                }
                if let ready { continuation.resume(with: ready) }
            }
        } onCancel: { [weak self] in
            self?.deliver(.failure(CancellationError()))
        }
    }

    public func stop() {
        let (listener, waiter) = lock.withLock { () -> (NWListener?, CheckedContinuation<String, Error>?) in
            let listener = self.listener
            self.listener = nil
            let waiter: CheckedContinuation<String, Error>?
            if delivered == nil {
                delivered = .failure(CancellationError())
                waiter = self.waiter
                self.waiter = nil
            } else {
                waiter = nil
            }
            return (listener, waiter)
        }
        listener?.cancel()
        waiter?.resume(throwing: CancellationError())
    }
}
