import Foundation

typealias J = [String: Any]

// MARK: - 取值輔助（後端欄位型別不穩，統一在這裏兜）

func str(_ d: J, _ k: String) -> String {
    if let s = d[k] as? String { return s }
    if let n = d[k] as? NSNumber { return n.stringValue }
    return ""
}

func num(_ d: J, _ k: String) -> Double {
    if let n = d[k] as? NSNumber { return n.doubleValue }
    if let s = d[k] as? String, let n = Double(s) { return n }
    return 0
}

func int(_ d: J, _ k: String) -> Int { Int(num(d, k)) }

func flag(_ d: J, _ k: String, _ def: Bool = true) -> Bool {
    if let b = d[k] as? Bool { return b }
    if let n = d[k] as? NSNumber { return n.boolValue }
    return def
}

// MARK: - 申請狀態（原版 7 態）

enum AppStatus {
    static func label(_ raw: String) -> String {
        switch raw {
        case "pending": return "等待審核"
        case "contract_review": return "合約審核中"
        case "contract_rejected": return "合約審核拒絕"
        case "approved": return "審核通過 · 待撥款"
        case "disbursing": return "撥款中"
        case "disbursed": return "已撥款"
        case "rejected": return "已拒絕"
        case "cancelled": return "已取消"
        default: return raw.isEmpty ? "等待審核" : raw
        }
    }

    static func tone(_ raw: String) -> Tone {
        switch raw {
        case "pending": return .warn
        case "contract_review": return .info
        case "contract_rejected", "rejected": return .danger
        case "approved": return .ok
        case "disbursing", "disbursed": return .info
        default: return .muted
        }
    }
}

enum Tone {
    case ok, warn, danger, info, muted
}

// MARK: - 方案（後台下發的額度 / 天數檔位）

struct LoanProduct {
    var id = ""
    var code = ""
    var name = "彈性方案"
    var mode = "flexible"          // fixed / flexible
    var amountMin: Double = 5000
    var amountMax: Double = 30000
    var amountStep: Double = 1000
    var termMode = "range"         // fixed / range
    var termDays = 14
    var termMin = 7
    var termMax = 30
    var termStep = 7
    var content = ""

    static func from(_ d: J) -> LoanProduct {
        var p = LoanProduct()
        p.id = str(d, "id")
        p.code = str(d, "code")
        let n = str(d, "name")
        if !n.isEmpty { p.name = n }
        let m = str(d, "mode")
        if !m.isEmpty { p.mode = m }
        p.amountMin = num(d, "amountMin")
        p.amountMax = num(d, "amountMax")
        p.amountStep = num(d, "amountStep")
        p.termMode = str(d, "termMode")
        p.termDays = int(d, "termDays")
        p.termMin = int(d, "termMin")
        p.termMax = int(d, "termMax")
        p.termStep = int(d, "termStep")
        p.content = str(d, "content")

        if p.amountMin <= 0 { p.amountMin = 5000 }
        if p.amountMax <= 0 { p.amountMax = 30000 }
        if p.amountStep <= 0 { p.amountStep = 1000 }
        if p.amountMax < p.amountMin { p.amountMax = p.amountMin }
        if p.termMode.isEmpty { p.termMode = "range" }
        if p.termDays <= 0 { p.termDays = 14 }
        if p.termMin <= 0 { p.termMin = 7 }
        if p.termMax <= 0 { p.termMax = 30 }
        if p.termStep <= 0 { p.termStep = 7 }
        if p.termMax < p.termMin { p.termMax = p.termMin }
        return p
    }

    var amountFixed: Bool { amountMax <= amountMin }

    var termChoices: [Int] {
        if termMode == "fixed" { return [termDays] }
        var out: [Int] = []
        var t = termMin
        while t <= termMax && out.count < 40 {
            out.append(t)
            t += termStep
        }
        if out.isEmpty { out = [termDays] }
        return out
    }
}

// MARK: - 費用明細一列

struct FeeRow: Identifiable {
    let id = UUID()
    let name: String
    let amount: String
}

// MARK: - 選單項目（後台可配，預設取原版配置）

struct MenuEntry: Identifiable {
    let id: String
    var label: String
    var icon: String
    var badge: Bool

    static let defaults: [MenuEntry] = [
        MenuEntry(id: "home", label: "首頁", icon: "house.fill", badge: false),
        MenuEntry(id: "plan", label: "方案", icon: "list.bullet.rectangle.portrait.fill", badge: false),
        MenuEntry(id: "order", label: "訂單", icon: "doc.text.fill", badge: true),
        MenuEntry(id: "me", label: "個人資料", icon: "person.crop.circle.fill", badge: false)
    ]
}
