import Foundation

/// 全域設定
enum AppConfig {
    /// 後端（PocketBase REST）
    static let base = "https://xinxiang-r4t9.web.zaka.live/api"

    /// LINE 客服
    static let lineId = "@996hqtim"
    static let serviceHours = "09:00 - 21:00"

    /// 帳號 identity 後綴（與安卓、網頁同一套帳號體系）
    static let identitySuffix = "@xinxiang.local"

    static let appVersion = "1.0.0"
}

enum DateUtil {
    private static let iso: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        return f
    }()

    private static let day: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy/MM/dd"
        f.locale = Locale(identifier: "zh_TW")
        f.timeZone = TimeZone(identifier: "Asia/Taipei")
        return f
    }()

    private static let isoOut: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS'Z'"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        return f
    }()

    static func parse(_ s: String) -> Date? {
        if s.isEmpty { return nil }
        var t = s.replacingOccurrences(of: "T", with: " ")
        if t.hasSuffix("Z") { t = String(t.dropLast()) }
        if let dot = t.firstIndex(of: ".") { t = String(t[t.startIndex..<dot]) }
        return iso.date(from: t)
    }

    static func day(_ s: String) -> String {
        guard let d = parse(s) else {
            return s.count >= 10 ? String(s.prefix(10)) : "—"
        }
        return day.string(from: d)
    }

    static func shiftDays(_ s: String, _ days: Int) -> String {
        let base = parse(s) ?? Date()
        let d = Calendar(identifier: .gregorian).date(byAdding: .day, value: days, to: base) ?? base
        return isoOut.string(from: d)
    }

    static func nowIso() -> String { isoOut.string(from: Date()) }

    static func isFuture(_ s: String) -> Bool {
        guard let d = parse(s) else { return false }
        return d.timeIntervalSinceNow > 0
    }
}
