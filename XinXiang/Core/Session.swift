import Foundation

/// 登入狀態（與安卓共用同一組帳號：手機號 + @xinxiang.local）
enum Session {
    private static let d = UserDefaults.standard

    static var token: String { d.string(forKey: "xx_token") ?? "" }
    static var uid: String { d.string(forKey: "xx_uid") ?? "" }
    static var phone: String { d.string(forKey: "xx_phone") ?? "" }
    static var name: String { d.string(forKey: "xx_name") ?? "" }
    static var role: String { d.string(forKey: "xx_role") ?? "borrower" }

    static var isLoggedIn: Bool { !token.isEmpty }
    static var isAdmin: Bool { role == "admin" }

    static var gateDone: Bool {
        get { d.bool(forKey: "xx_gate_\(uid)") }
        set { d.set(newValue, forKey: "xx_gate_\(uid)") }
    }

    static func save(token: String, uid: String, phone: String, name: String, role: String) {
        d.set(token, forKey: "xx_token")
        d.set(uid, forKey: "xx_uid")
        d.set(phone, forKey: "xx_phone")
        d.set(name, forKey: "xx_name")
        d.set(role.isEmpty ? "borrower" : role, forKey: "xx_role")
    }

    static func clear() {
        for k in ["xx_token", "xx_uid", "xx_phone", "xx_name", "xx_role"] {
            d.removeObject(forKey: k)
        }
    }

    static func identity(_ phone: String) -> String {
        phone.trimmingCharacters(in: .whitespacesAndNewlines) + AppConfig.identitySuffix
    }
}
