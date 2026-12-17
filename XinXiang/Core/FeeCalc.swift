import Foundation

/// 費用引擎：14 項費用由後台調整，前端即時試算（與安卓、網頁同一套規則）
enum FeeCalc {

    struct Fee {
        var code: String
        var name: String
        var basis: String      // percent / fixed
        var value: Double
    }

    struct Result {
        var principal: Double = 0
        var disbursed: Double = 0
        var interest: Double = 0
        var dueTotal: Double = 0
        var rows: [FeeRow] = []
    }

    static var fees: [Fee] = defaults
    static var loaded = false

    static let defaults: [Fee] = [
        Fee(code: "openFee", name: "開辦費", basis: "percent", value: 3.0),
        Fee(code: "serviceFee", name: "服務費", basis: "percent", value: 1.0),
        Fee(code: "interestDaily", name: "利息（日）", basis: "percent", value: 0.1),
        Fee(code: "accountFee", name: "帳戶管理費", basis: "fixed", value: 100),
        Fee(code: "extendFee", name: "展期費", basis: "percent", value: 8.0),
        Fee(code: "overdueDaily", name: "逾期違約金（日）", basis: "percent", value: 0.3),
        Fee(code: "earlySettleFee", name: "提前結清費", basis: "percent", value: 2.0),
        Fee(code: "creditCheckFee", name: "徵信查詢費", basis: "fixed", value: 50),
        Fee(code: "transferFee", name: "撥款處理費", basis: "fixed", value: 30),
        Fee(code: "contractFee", name: "合約作業費", basis: "fixed", value: 60),
        Fee(code: "collectFee", name: "代收手續費", basis: "fixed", value: 25),
        Fee(code: "riskFee", name: "風險管理費", basis: "percent", value: 1.5),
        Fee(code: "docFee", name: "文件處理費", basis: "fixed", value: 40),
        Fee(code: "platformFee", name: "平台使用費", basis: "fixed", value: 20)
    ]

    /// 從後端載入（失敗就用預設值）
    static func load() async {
        do {
            let items = try await Api.list("/collections/fees/records",
                                          ["perPage": "50", "sort": "sort"])
            let list = items.filter { flag($0, "enabled", true) }
                .map { Fee(code: str($0, "code"),
                           name: str($0, "nameZh"),
                           basis: str($0, "basis"),
                           value: num($0, "value")) }
                .filter { !$0.code.isEmpty }
            if !list.isEmpty {
                fees = list
                loaded = true
            }
        } catch {
            // 保留預設
        }
    }

    private static func value(_ code: String, _ def: Double) -> Double {
        for f in fees where f.code == code { return f.value }
        return def
    }

    private static func amount(_ f: Fee, _ principal: Double, _ days: Int) -> Double {
        if f.basis == "percent" {
            if f.code == "interestDaily" || f.code == "overdueDaily" {
                return principal * f.value / 100.0 * Double(days)
            }
            return principal * f.value / 100.0
        }
        return f.value
    }

    /// 依本金 / 天數試算
    static func compute(_ principal: Double, _ days: Int) -> Result {
        var r = Result()
        r.principal = principal
        var deduct = 0.0
        var add = 0.0

        for f in fees {
            if f.code == "extendFee" || f.code == "overdueDaily" || f.code == "earlySettleFee" { continue }
            let a = amount(f, principal, days)
            if a <= 0 { continue }
            r.rows.append(FeeRow(name: f.name, amount: money(a)))
            if f.code == "interestDaily" {
                r.interest = a
                add += a
                continue
            }
            if f.code == "openFee" || f.code == "transferFee" || f.code == "platformFee" {
                deduct += a
            }
            add += a
        }
        r.disbursed = principal - deduct
        r.dueTotal = principal + add
        return r
    }

    static func extendFee(_ principal: Double) -> Double {
        principal * value("extendFee", 8.0) / 100.0
    }

    static func overduePenalty(_ principal: Double, _ days: Int) -> Double {
        principal * value("overdueDaily", 0.3) / 100.0 * Double(max(days, 0))
    }

    static func earlySettleFee(_ principal: Double) -> Double {
        principal * value("earlySettleFee", 2.0) / 100.0
    }

    // MARK: - 金額格式

    private static let fmt: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        f.locale = Locale(identifier: "zh_TW")
        return f
    }()

    static func money(_ v: Double) -> String {
        "NT$" + (fmt.string(from: NSNumber(value: v)) ?? "0")
    }

    static func plain(_ v: Double) -> String {
        fmt.string(from: NSNumber(value: v)) ?? "0"
    }
}
