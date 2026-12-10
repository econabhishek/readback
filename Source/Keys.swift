import Foundation
import Security

enum Provider: String, CaseIterable, Identifiable {
    case kenpath = "Kenpath"
    case gemini = "Google Gemini"
    var id: Self { self }
    var url: URL {
        switch self {
        case .kenpath: return URL(string:"https://platform.kenpathlabs.com/dashboard/keys")!
        case .gemini: return URL(string:"https://aistudio.google.com/api-keys")!
        }
    }
    var purpose: String { self == .kenpath ? "Generates the reading voice." : "Cleans up the text before it is read." }
}
struct KeyStore {
    let service: String
    // Supplying a keychain is useful for testing without touching the user's login keychain.
    var keychain: SecKeychain? = nil
    private func query(_ provider: Provider) -> [String:Any] {
        var q: [String:Any] = [kSecClass as String:kSecClassGenericPassword,
                             kSecAttrService as String:service,kSecAttrAccount as String:provider.rawValue]
        if let keychain = keychain { q[kSecMatchSearchList as String] = [keychain] }
        return q
    }
    private func check(_ result: OSStatus) throws {
        guard result == errSecSuccess else {
            throw Issue("Couldn’t access your Mac Keychain. " + ((SecCopyErrorMessageString(result,nil) as String?) ?? "Keychain error (\(result))."))
        }
    }
    func contains(_ provider: Provider) throws -> Bool {
        var q = query(provider); q[kSecMatchLimit as String] = kSecMatchLimitOne
        let result = SecItemCopyMatching(q as CFDictionary,nil)
        if result == errSecItemNotFound { return false }
        try check(result); return true
    }
    func read(_ provider: Provider) throws -> String? {
        var q = query(provider); q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary,&result)
        if status == errSecItemNotFound { return nil }
        try check(status)
        guard let data = result as? Data, let value = String(data:data,encoding:.utf8), !value.isEmpty else {
            throw Issue("Save a new " + provider.rawValue + " key in API Keys.")
        }
        return value
    }
    func save(_ raw: String, for provider: Provider) throws {
        let value = raw.trimmingCharacters(in:.whitespacesAndNewlines)
        guard value.count >= 12, !value.contains(where:{ $0.isWhitespace }) else {
            throw Issue("Paste the complete key from " + provider.rawValue + ".")
        }
        if (provider == .kenpath) != value.hasPrefix("sk_live_") {
            throw Issue("Check the provider. Kenpath keys begin with sk_live_.")
        }
        let secret = Data(value.utf8)
        var item = query(provider)
        item.removeValue(forKey:kSecMatchSearchList as String)
        if let keychain = keychain { item[kSecUseKeychain as String] = keychain }
        item[kSecValueData as String] = secret
        item[kSecAttrLabel as String] = "Readback – " + provider.rawValue
        let status = SecItemAdd(item as CFDictionary,nil)
        if status == errSecDuplicateItem {
            try check(SecItemUpdate(query(provider) as CFDictionary,[kSecValueData as String:secret] as CFDictionary))
        } else { try check(status) }
    }
}
enum Keys {
    static let store = KeyStore(service:"personal.readback.reader.provider-keys")
    static func load(gemini: Bool) throws -> String {
        let provider: Provider = gemini ? .gemini : .kenpath
        guard let key = try store.read(provider) else {
            throw Issue("Open API Keys in Readback and add your " + provider.rawValue + " key.")
        }
        return key
    }
}
