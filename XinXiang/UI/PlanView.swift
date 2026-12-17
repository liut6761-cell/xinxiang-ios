import SwiftUI

enum PlanDialog: Identifiable {
    case confirm
    case message(String)

    var id: String {
        switch self {
        case .confirm: return "confirm"
        case .message(let m): return "msg-" + m
        }
    }
}

struct PlanView: View {

    @EnvironmentObject var store: AppStore

    @State private var amount: Double = 10000
    @State private var term: Int = 14
    @State private var lo: Double = 5000
    @State private var hi: Double = 30000
    @State private var step: Double = 1000
    @State private var days: [Int] = [7, 14, 21, 30]

    @State private var flexible = true
    @State private var feesOpen = false
    @State private var loaded = false
    @State private var submitting = false

    @State private var dialog: PlanDialog?

    // MARK: - 試算

    private var preview: FeeCalc.Result {
        FeeCalc.compute(amount, term)
    }

    private var amountFixed: Bool { hi <= lo }

    // MARK: - 畫面

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                topCard
                amountCard
                termCard
                resultCard
                feeCard
                PrimaryButton(title: "申請借款", loading: submitting) {
                    Task { await checkAndApply() }
                }
                .padding(.top, 2)

                Text("實際核貸金額與期數以審核結果及合約為準。")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
            }
            .padding(.horizontal, 16)
            .padding(.top, 54)
            .padding(.bottom, 24)
        }
        .background(Theme.bg.ignoresSafeArea())
        .task { await load() }
        .onChange(of: term) { _ in
            if term <= 0 { term = 14 }
        }
        .alert(item: $dialog) { d in
            switch d {
            case .confirm:
                return Alert(
                    title: Text("確認申請"),
                    message: Text("借款金額：\(FeeCalc.money(preview.principal))\n借款期數：\(term) 天（\(flexible ? "靈活方案" : "固定方案")）\n實撥金額：\(FeeCalc.money(preview.disbursed))\n到期應還：\(FeeCalc.money(preview.dueTotal))\n\n送出後將由專員審核，核貸條件以合約為準。"),
                    primaryButton: .default(Text("確認送出")) {
                        Task { await submit() }
                    },
                    secondaryButton: .cancel(Text("取消"))
                )
            case .message(let text):
                return Alert(title: Text("提示"),
                             message: Text(text),
                             dismissButton: .default(Text("知道了")))
            }
        }
    }

    // MARK: - 頂部

    private var topCard: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(Color.white.opacity(0.20)).frame(width: 44, height: 44)
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.white)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("借款方案")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                Text("拖動金額與期數，即時試算")
                    .font(.system(size: 11.5))
                    .foregroundColor(.white.opacity(0.88))
            }
            Spacer()
        }
        .padding(16)
        .background(Theme.heroGradient)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.top, -40)
    }

    // MARK: - 金額

    private var amountCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 12) {
                Text("借款金額")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(Theme.muted)

                Text("NT$ \(FeeCalc.plain(amount))")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(Theme.ink)

                if amountFixed {
                    Text("此方案為固定金額")
                        .font(.system(size: 11.5))
                        .foregroundColor(Theme.muted)
                } else {
                    Slider(value: Binding(get: { amount }, set: { v in
                        let snapped = lo + ((v - lo) / step).rounded() * step
                        amount = min(max(snapped, lo), hi)
                    }), in: lo...hi, step: step)
                    .tint(Theme.blueDark)

                    HStack {
                        Text("NT$ \(FeeCalc.plain(lo))")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                        Spacer()
                        Text("NT$ \(FeeCalc.plain(hi))")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                    }
                }
            }
        }
    }

    // MARK: - 期數

    private var termCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 12) {
                Text("借款期數")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(Theme.muted)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 74), spacing: 8)], spacing: 8) {
                    ForEach(days, id: \.self) { d in
                        Button {
                            term = d
                        } label: {
                            Text("\(d) 天")
                                .font(.system(size: 13, weight: term == d ? .semibold : .regular))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(term == d ? Theme.blueDark : Theme.bg)
                                .foregroundColor(term == d ? .white : Theme.ink)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - 試算結果

    private var resultCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("實撥金額")
                        .font(.system(size: 13))
                        .foregroundColor(Theme.muted)
                    Spacer()
                    Text(FeeCalc.money(preview.disbursed))
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(Theme.blueDark)
                }
                Divider()
                HStack {
                    Text("到期應還總額")
                        .font(.system(size: 13))
                        .foregroundColor(Theme.muted)
                    Spacer()
                    Text(FeeCalc.money(preview.dueTotal))
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(Theme.ink)
                }
            }
        }
    }

    // MARK: - 費用明細

    private var feeCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) { feesOpen.toggle() }
                } label: {
                    HStack {
                        Text("費用明細（\(preview.rows.count) 項）")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.ink)
                        Spacer()
                        Image(systemName: feesOpen ? "chevron.up" : "chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.muted)
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)

                if feesOpen {
                    Divider().padding(.vertical, 6)
                    InfoRow(label: "核貸金額", value: FeeCalc.money(preview.principal))
                    InfoRow(label: "借款期數", value: "\(term) 天")
                    ForEach(preview.rows) { r in
                        InfoRow(label: r.name, value: r.amount)
                    }
                    Divider().padding(.vertical, 6)
                    InfoRow(label: "到期應還總額", value: FeeCalc.money(preview.dueTotal), bold: true)
                }
            }
        }
    }

    // MARK: - 載入方案

    private func load() async {
        if !FeeCalc.loaded { await FeeCalc.load() }

        if let items = try? await Api.list("/collections/products/records", [
            "perPage": "50",
            "sort": "sort",
            "filter": "enabled=true"
        ]), !items.isEmpty {

            var minV = Double.greatestFiniteMagnitude
            var maxV = 0.0
            var stp = 0.0
            var daySet = Set<Int>()
            var anyRange = false

            for o in items {
                let fixed = str(o, "mode") == "fixed"
                let mn = num(o, "amountMin")
                let mx = fixed ? mn : num(o, "amountMax")
                if mn > 0 { minV = min(minV, mn) }
                if mx > 0 { maxV = max(maxV, mx) }
                let s = num(o, "amountStep")
                if s > 0 { stp = stp == 0 ? s : min(stp, s) }

                if str(o, "termMode") == "range" {
                    let tmin = int(o, "termMin")
                    let tmax = int(o, "termMax")
                    let ts = max(int(o, "termStep"), 1)
                    var d = tmin
                    while d > 0 && d <= tmax && daySet.count < 40 {
                        daySet.insert(d)
                        d += ts
                        anyRange = true
                    }
                } else {
                    let td = int(o, "termDays")
                    if td > 0 { daySet.insert(td) }
                }
            }

            if stp <= 0 { stp = 1000 }
            if minV != Double.greatestFiniteMagnitude && maxV > 0 {
                lo = minV
                hi = max(maxV, minV)
                step = stp
                amount = min(max(amount, lo), hi)
                if hi > lo {
                    amount = lo + ((amount - lo) / step).rounded() * step
                }
                flexible = anyRange || hi > lo
            }
            if !daySet.isEmpty {
                days = daySet.sorted()
                if !days.contains(term) {
                    term = days[min(1, days.count - 1)]
                }
            }
        }
        loaded = true
    }

    // MARK: - 送出前檢查

    private func checkAndApply() async {
        guard Session.isLoggedIn else { return }

        let ls = (try? await Api.list("/collections/loans/records", [
            "filter": "user='\(Session.uid)'",
            "perPage": "50"
        ])) ?? []
        if ls.contains(where: { str($0, "status") == "active" }) {
            dialog = .message("您有進行中的借款，請先還清後再申請")
            return
        }

        let as_ = (try? await Api.list("/collections/applications/records", [
            "filter": "user='\(Session.uid)'",
            "perPage": "20",
            "sort": "-created"
        ])) ?? []

        for a in as_ {
            let st = str(a, "status")
            if st == "pending" || st == "approved" || st == "disbursing" {
                dialog = .message("您已有審核中的申請，請等待審核結果")
                return
            }
            if st == "contract_review" {
                dialog = .message("合約審核中，請等待覆核結果")
                return
            }
        }

        for a in as_ {
            let cd = str(a, "cooldownEndTime")
            if !cd.isEmpty && DateUtil.isFuture(cd) {
                dialog = .message("冷卻期至 \(DateUtil.day(cd))，期間不可再次申請")
                return
            }
        }

        dialog = .confirm
    }

    private func submit() async {
        guard !submitting else { return }
        submitting = true
        defer { submitting = false }

        let body: J = [
            "user": Session.uid,
            "applicantName": Session.name.isEmpty ? "會員" : Session.name,
            "applicantPhone": Session.phone,
            "amount": amount,
            "termDays": term,
            "planType": flexible ? "flexible" : "fixed",
            "planName": (flexible ? "靈活方案 " : "固定方案 ") + "\(term)天",
            "status": "pending",
            "approvedAmount": 0,
            "dueTotal": preview.dueTotal
        ]

        do {
            _ = try await Api.post("/collections/applications/records", body)
            dialog = .message("申請已送出，請等待審核。可至「訂單」查看進度。")
            await store.refreshBadge()
        } catch {
            dialog = .message((error as? ApiError)?.message ?? "送出失敗，請稍後再試")
        }
    }
}
