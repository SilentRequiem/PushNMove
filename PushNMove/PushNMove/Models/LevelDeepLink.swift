import Foundation

/// Routes original Push N' Move level data through an iOS app URL.
enum LevelDeepLink {
    static let scheme = "pushnmove"
    static let host = "import"

    /// A Camera-readable link. The level is still verified before importing.
    static func makeURL(for code: String) -> URL? {
        guard (try? LevelShareCodec.decode(code)) != nil else {
            return nil
        }

        var parts = URLComponents()
        parts.scheme = scheme
        parts.host = host
        parts.queryItems = [
            URLQueryItem(name: "code", value: code)
        ]
        return parts.url
    }

    /// Accepts both previous PNM1 payloads and new Camera-compatible links.
    static func code(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.hasPrefix(LevelShareCodec.prefix) {
            return trimmed
        }

        guard let parts = URLComponents(string: trimmed),
              parts.scheme?.lowercased() == scheme,
              parts.host?.lowercased() == host,
              parts.path.isEmpty || parts.path == "/",
              parts.fragment == nil,
              parts.user == nil,
              parts.password == nil,
              parts.port == nil,
              let items = parts.queryItems,
              items.count == 1,
              items[0].name == "code",
              let code = items[0].value,
              code.hasPrefix(LevelShareCodec.prefix) else {
            return nil
        }

        return code
    }
}
