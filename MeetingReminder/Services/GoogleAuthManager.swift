import Foundation
import CryptoKit
import AppKit

@MainActor
class GoogleAuthManager: ObservableObject {
    static let shared = GoogleAuthManager()

    @Published var isSignedIn = false

    private let authURL    = "https://accounts.google.com/o/oauth2/v2/auth"
    private let tokenURL   = "https://oauth2.googleapis.com/token"
    private let scope      = "https://www.googleapis.com/auth/calendar.readonly"

    // Non-sensitive credentials stored in UserDefaults
    var clientID: String {
        get { UserDefaults.standard.string(forKey: "gClientID") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "gClientID") }
    }
    var clientSecret: String {
        get { UserDefaults.standard.string(forKey: "gClientSecret") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "gClientSecret") }
    }

    // Sensitive tokens stored in Keychain
    private var accessToken: String? {
        get { KeychainHelper.load(forKey: "accessToken") }
        set {
            if let v = newValue { KeychainHelper.save(v, forKey: "accessToken") }
            else { KeychainHelper.delete(forKey: "accessToken") }
        }
    }
    private var refreshToken: String? {
        get { KeychainHelper.load(forKey: "refreshToken") }
        set {
            if let v = newValue { KeychainHelper.save(v, forKey: "refreshToken") }
            else { KeychainHelper.delete(forKey: "refreshToken") }
        }
    }
    private var tokenExpiry: Date? {
        get {
            guard let s = KeychainHelper.load(forKey: "tokenExpiry"), let ts = Double(s) else { return nil }
            return Date(timeIntervalSince1970: ts)
        }
        set {
            if let d = newValue { KeychainHelper.save(String(d.timeIntervalSince1970), forKey: "tokenExpiry") }
            else { KeychainHelper.delete(forKey: "tokenExpiry") }
        }
    }

    private var callbackServer: OAuthCallbackServer?
    private var codeVerifier = ""

    init() {
        isSignedIn = refreshToken != nil
    }

    // MARK: - Sign In

    func signIn() async throws {
        guard !clientID.isEmpty, !clientSecret.isEmpty else {
            throw AuthError.missingCredentials
        }

        codeVerifier = generateCodeVerifier()
        let challenge = codeChallenge(for: codeVerifier)

        let server = OAuthCallbackServer()
        callbackServer = server
        try await server.start()

        let redirectURI = "http://localhost:\(server.port)/callback"

        var comps = URLComponents(string: authURL)!
        comps.queryItems = [
            URLQueryItem(name: "client_id",             value: clientID),
            URLQueryItem(name: "redirect_uri",          value: redirectURI),
            URLQueryItem(name: "response_type",         value: "code"),
            URLQueryItem(name: "scope",                 value: scope),
            URLQueryItem(name: "code_challenge",        value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "access_type",           value: "offline"),
            URLQueryItem(name: "prompt",                value: "consent"),
        ]
        NSWorkspace.shared.open(comps.url!)

        let code = try await waitForCode(from: server)
        try await exchangeCode(code, redirectURI: redirectURI)
        isSignedIn = true
    }

    private func waitForCode(from server: OAuthCallbackServer) async throws -> String {
        try await withCheckedThrowingContinuation { cont in
            var done = false
            server.onCode = { code in
                guard !done else { return }
                done = true
                cont.resume(returning: code)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 300) {
                guard !done else { return }
                done = true
                cont.resume(throwing: AuthError.timeout)
            }
        }
    }

    private func exchangeCode(_ code: String, redirectURI: String) async throws {
        var req = URLRequest(url: URL(string: tokenURL)!)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = formEncode([
            "code": code, "client_id": clientID, "client_secret": clientSecret,
            "redirect_uri": redirectURI, "grant_type": "authorization_code",
            "code_verifier": codeVerifier
        ])
        let (data, _) = try await URLSession.shared.data(for: req)
        try saveTokens(from: data)
    }

    // MARK: - Refresh

    func getValidAccessToken() async throws -> String {
        if let tok = accessToken, let exp = tokenExpiry, exp > Date().addingTimeInterval(60) {
            return tok
        }
        try await refreshAccessToken()
        guard let tok = accessToken else { throw AuthError.notSignedIn }
        return tok
    }

    func refreshAccessToken() async throws {
        guard let refresh = refreshToken else { throw AuthError.notSignedIn }
        var req = URLRequest(url: URL(string: tokenURL)!)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = formEncode([
            "refresh_token": refresh, "client_id": clientID,
            "client_secret": clientSecret, "grant_type": "refresh_token"
        ])
        let (data, _) = try await URLSession.shared.data(for: req)
        try saveTokens(from: data)
    }

    private func saveTokens(from data: Data) throws {
        struct Resp: Decodable {
            let access_token: String
            let refresh_token: String?
            let expires_in: Int?
        }
        let resp = try JSONDecoder().decode(Resp.self, from: data)
        accessToken = resp.access_token
        if let r = resp.refresh_token { refreshToken = r }
        tokenExpiry = Date().addingTimeInterval(TimeInterval(resp.expires_in ?? 3600))
    }

    // MARK: - Sign Out

    func signOut() {
        KeychainHelper.delete(forKey: "accessToken")
        KeychainHelper.delete(forKey: "refreshToken")
        KeychainHelper.delete(forKey: "tokenExpiry")
        isSignedIn = false
    }

    // MARK: - PKCE

    private func generateCodeVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 64)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64URLEncoded()
    }

    private func codeChallenge(for verifier: String) -> String {
        let hash = SHA256.hash(data: Data(verifier.utf8))
        return Data(hash).base64URLEncoded()
    }

    // MARK: - Helpers

    private func formEncode(_ params: [String: String]) -> Data {
        params.map { k, v in
            "\(k)=\(v.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? v)"
        }.joined(separator: "&").data(using: .utf8)!
    }

    // MARK: - Errors

    enum AuthError: LocalizedError {
        case missingCredentials, timeout, notSignedIn
        var errorDescription: String? {
            switch self {
            case .missingCredentials: return "Enter your Google Client ID and Secret first."
            case .timeout:            return "Authorization timed out. Please try again."
            case .notSignedIn:        return "Not signed in to Google."
            }
        }
    }
}

private extension Data {
    func base64URLEncoded() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
