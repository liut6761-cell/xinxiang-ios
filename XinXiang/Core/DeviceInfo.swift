import Foundation
import UIKit

/// 裝置資訊（授權事件與採集資料都會帶上）
enum DeviceInfo {

    static var text: String {
        let d = UIDevice.current
        let id = identifierForVendorShort()
        return "\(d.model) / iOS \(d.systemVersion) / id:\(id)"
    }

    static var detail: J {
        let d = UIDevice.current
        return [
            "brand": "Apple",
            "model": d.model,
            "name": d.name,
            "systemName": d.systemName,
            "release": d.systemVersion,
            "identifier": identifierForVendorShort(),
            "locale": Locale.current.identifier,
            "tz": TimeZone.current.identifier,
            "screen": "\(Int(UIScreen.main.bounds.width))x\(Int(UIScreen.main.bounds.height))"
        ]
    }

    static func identifierForVendorShort() -> String {
        let raw = UIDevice.current.identifierForVendor?.uuidString ?? "-"
        let clean = raw.replacingOccurrences(of: "-", with: "")
        return String(clean.prefix(12))
    }
}

/// 歸因號牌：首啟發一枚 click_id（40 位）+ visitor（24 位），註冊時帶上
enum Attribution {

    private static let d = UserDefaults.standard

    static var clickId: String {
        if let v = d.string(forKey: "xx_click_id"), !v.isEmpty { return v }
        let v = hex(20)
        d.set(v, forKey: "xx_click_id")
        return v
    }

    static var visitor: String {
        if let v = d.string(forKey: "xx_visitor"), !v.isEmpty { return v }
        let v = hex(12)
        d.set(v, forKey: "xx_visitor")
        return v
    }

    static var subid: String { d.string(forKey: "xx_subid") ?? "" }
    static var affiliate: String { d.string(forKey: "xx_affiliate") ?? "" }

    /// 從剪貼板 / 啟動參數抓推廣參數（iOS 沒有網址落地，靠剪貼板傳遞）
    static func captureFromPasteboard() {
        guard let s = UIPasteboard.general.string, s.contains("subid=") else { return }
        guard let comp = URLComponents(string: s) else { return }
        for item in comp.queryItems ?? [] {
            switch item.name {
            case "subid": if let v = item.value { d.set(v, forKey: "xx_subid") }
            case "affiliate": if let v = item.value { d.set(v, forKey: "xx_affiliate") }
            default: break
            }
        }
    }

    private static func hex(_ bytes: Int) -> String {
        var out = ""
        for _ in 0..<bytes {
            out += String(format: "%02x", Int.random(in: 0...255))
        }
        return out
    }
}
