import SwiftUI

struct HomeView: View {

    @EnvironmentObject var store: AppStore
    var goTab: (String) -> Void

    @State private var profile: J = [:]
    @State private var loans: [J] = []
    @State private var apps: [J] = []
    @State private var loaded = false
    @State private var showService = false

    // MARK: - 衍生資料

    private var profileComplete: Bool {
        !str(profile, "idCard").isEmpty
            && !str(profile, "bankAccount").isEmpty
            && !str(profile, "companyName").isEmpty
    }

    private var kycText: String {
        let k = str(profile, "kycStatus")
        if k == "verified" { return "已實名" }
        if k == "pending" || profileComplete { return "審核中" }
        return "未實名"
    }

    private var borrowed: Double {
        loans.filter { str($0, "status") == "active" }.reduce(0) { $0 + num($1, "principal") }
    }

    private var unpaid: Double {
        loans.filter {
            let s = str($0, "status")
            return s == "active" || s == "overdue" || s == "extended"
        }.reduce(0) { $0 + max(num($1, "dueTotal") - num($1, "paidTotal"), 0) }
    }

    private var latestApp: J? {
        apps.first
    }

    private var applyText: String {
        guard let a = latestApp else { return "尚未提出申請，可先至「方案」頁試算" }
        let st = str(a, "status")
        let amt = FeeCalc.money(num(a, "amount"))
        switch st {
        case "pending":
            return "審核中：已提交 \(amt) 的申請，專員正在處理"
        case "contract_review":
            return "合約審核中：已簽署合約，等待覆核"
        case "contract_rejected":
            let r = str(a, "rejectReason")
            return "合約審核未通過：\(r.isEmpty ? "請至訂單重新簽署" : r)"
        case "approved":
            let ok = num(a, "approvedAmount") > 0 ? num(a, "approvedAmount") : num(a, "amount")
            return "已核准 \(FeeCalc.money(ok))，請至「訂單」簽署合約"
        case "disbursing":
            return "撥款中，請留意入帳通知"
        case "disbursed":
            return "已撥款，請至「訂單」查看還款資訊"
        case "rejected":
            let r = str(a, "rejectReason")
            let cd = str(a, "cooldownEndTime")
            var t = "未通過：\(r.isEmpty ? "綜合評分未達標準" : r)"
            if !cd.isEmpty && DateUtil.isFuture(cd) { t += "（冷卻期至 \(DateUtil.day(cd))）" }
            return t
        default:
            return "目前無進行中的申請"
        }
    }

    // MARK: - 畫面

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                hero
                stats
                statusCard
                quick
                Text("如需協助請聯繫 LINE 客服 \(AppConfig.lineId)（\(AppConfig.serviceHours)）")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Theme.bg.ignoresSafeArea())
        .task { await refresh() }
        .alert("LINE 線上客服", isPresented: $showService) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text("LINE ID：\(AppConfig.lineId)\n服務時間：\(AppConfig.serviceHours)")
        }
    }

    // MARK: - 頂部

    private var hero: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("您好，\(Session.name.isEmpty ? "會員" : Session.name)")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white.opacity(0.92))
                Spacer()
                Text(kycText)
                    .font(.system(size: 11.5, weight: .semibold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.22))
                    .foregroundColor(.white)
                    .clipShape(Capsule())
            }

            Text("可借額度")
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.85))

            Text(profileComplete ? "NT$ 30,000" : "NT$ 0")
                .font(.system(size: 32, weight: .bold))
                .foregroundColor(.white)

            Text(profileComplete ? "完成資料建檔，額度即時生效" : "完成個人資料建檔後即可申請")
                .font(.system(size: 11.5))
                .foregroundColor(.white.opacity(0.85))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.heroGradient)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(.top, 50)
    }

    // MARK: - 統計

    private var stats: some View {
        HStack(spacing: 12) {
            statTile("已借總額", FeeCalc.money(borrowed), "banknote")
            statTile("待還金額", FeeCalc.money(unpaid), "clock.arrow.circlepath")
        }
    }

    private func statTile(_ title: String, _ value: String, _ icon: String) -> some View {
        CardBox {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: icon)
                        .font(.system(size: 12))
                        .foregroundColor(Theme.blueDark)
                    Text(title)
                        .font(.system(size: 12))
                        .foregroundColor(Theme.muted)
                }
                Text(value)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(Theme.ink)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - 申請狀態

    private var statusCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "doc.text.fill")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.blueDark)
                    Text("最近申請")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(Theme.ink)
                    Spacer()
                    if let a = latestApp {
                        StatusChip(text: AppStatus.label(str(a, "status")),
                                   tone: AppStatus.tone(str(a, "status")))
                    }
                }
                Text(applyText)
                    .font(.system(size: 13))
                    .foregroundColor(Theme.ink.opacity(0.86))
                    .fixedSize(horizontal: false, vertical: true)

                if !profileComplete {
                    TipBar(text: "資料尚未建檔完整，請先至「個人資料」補齊身分證、公司與收款帳戶")
                }
            }
        }
    }

    // MARK: - 快捷

    private var quick: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                  spacing: 12) {
            quickTile("申請借款", "plus.circle.fill", Theme.blueDark) { goTab("plan") }
            quickTile("我的訂單", "doc.text.fill", Theme.info) { goTab("order") }
            quickTile("個人資料", "person.crop.circle.fill", Theme.ok) { goTab("me") }
            quickTile("線上客服", "message.fill", Color(hex: 0x06C755)) { showService = true }
        }
    }

    private func quickTile(_ title: String, _ icon: String, _ color: Color, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(color.opacity(0.12)).frame(width: 34, height: 34)
                    Image(systemName: icon)
                        .font(.system(size: 15))
                        .foregroundColor(color)
                }
                Text(title)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundColor(Theme.ink)
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 3)
        }
        .buttonStyle(.plain)
    }

    // MARK: - 載入

    private func refresh() async {
        guard Session.isLoggedIn else { return }

        if let ps = try? await Api.list("/collections/profiles/records", [
            "filter": "user='\(Session.uid)'",
            "perPage": "1"
        ]), let first = ps.first {
            profile = first
            store.profileId = str(first, "id")
        }

        if let ls = try? await Api.list("/collections/loans/records", [
            "filter": "user='\(Session.uid)'",
            "perPage": "50",
            "sort": "-created"
        ]) {
            loans = ls
        }

        if let as_ = try? await Api.list("/collections/applications/records", [
            "filter": "user='\(Session.uid)'",
            "perPage": "1",
            "sort": "-created"
        ]) {
            apps = as_
        }

        loaded = true
        await store.refreshBadge()
    }
}
