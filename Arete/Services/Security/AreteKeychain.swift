import Foundation
import Security

enum AreteKeychain {
    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: Bundle.main.bundleIdentifier ?? "Arete", kSecAttrAccount as String: "Ari.provider"]
    }
    static func set(_ secret: String?) throws {
        let key = query as CFDictionary
        guard let secret else {
            let result = SecItemDelete(key)
            guard result == errSecSuccess || result == errSecItemNotFound else { throw AreteError.invalid("无法删除密钥。") }
            return
        }
        let attrs: [String: Any] = [kSecValueData as String: Data(secret.utf8), kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let result = SecItemUpdate(key, attrs as CFDictionary)
        if result == errSecItemNotFound {
            guard SecItemAdd(query.merging(attrs) { _, new in new } as CFDictionary, nil) == errSecSuccess else { throw AreteError.invalid("密钥保存失败。") }
        } else if result != errSecSuccess { throw AreteError.invalid("密钥更新失败。") }
    }
    static func read() throws -> String? {
        var q = query; q[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw AreteError.invalid("无法读取密钥。") }
        return String(data: data, encoding: .utf8)
    }
}
