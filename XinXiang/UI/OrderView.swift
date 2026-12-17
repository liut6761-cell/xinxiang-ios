import SwiftUI

struct PayRequest: Identifiable {
    let id = UUID()
    let loan: J
    let type: String      // repay / extend / settle
}

enum OrderSheet: Identifiable {
    case pay(PayRequest)
    case contract(String)

    var id: String {
        switch self {
        case .pay(let r): return "pay-" + r.id.uuidString
        case .contract(let a): return "contract-" + a
        }
    }
}

struct OrderView: View {

    @EnvironmentObject var store: AppStore

    @State private var apps: [J] = []
    @State private var loans: [J] = []
    @State private var seg = 0
    @State private var loaded = false
    @State private var payInfo: J = [:]
    @State private var sheet: OrderSheet?
    @State private var tip = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                header
                picker
                if seg != 2 { appList }
                if seg != 1 { loanList }
                if seg == 0 && apps.isEmpty && loans.isEmpty {
                    EmptyHint(text: "目前沒有任何申請或借款")
                }
                if !tip.isEmpty {
                    TipBar(text: tip, kind: 1)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 54)
            .padding(.bottom, 24)
        }
        .background(Theme.bg.ignoresSafeArea())
        .task { await load() }
        .sheet(item: $sheet) { item in
            sheetContent(item)
        }
    }

    @ViewBuilder
    private func sheetContent(_ item: OrderSheet) -> some View {
        switch item {
        case .pay(let req):
            PaymentSheet(loan: req.loan, type: req.type, payInfo: payInfo) {
                Task { await load() }
            }
        case .contract(let appId):
            ContractView(appId: appId) {
                Task { await load() }
            }
        }
    }

    // MARK: - 標頭

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(Color.white.opacity(0.20)).frame(width: 44, height: 44)
                Image(systemName: "doc.text.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.white)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("我的訂單")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                Text("申請進度 · 合約簽署 · 還款紀錄")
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

    private var picker: some View {
        HStack(spacing: 8) {
            segButton("全部", 0)
            segButton("申請", 1)
            segButton("借款", 2)
        }
    }

    private func segButton(_ title: String, _ v: Int) -> some View {
        Button {
            seg = v
        } label: {
            Text(title)
                .font(.system(size: 13, weight: seg == v ? .semibold : .regular))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(seg == v ? Theme.blueDark : Color.white)
                .foregroundColor(seg == v ? .white : Theme.ink)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 申請

    @ViewBuilder
    private var appList: some View {
        ForEach(Array(apps.enumerated()), id: \.offset) { _, a in
            appCard(a)
        }
    }

    private func appCard(_ a: J) -> some View {
        let st = str(a, "status")
        let amount = num(a, "amount")
        let approved = num(a, "approvedAmount")
        let cd = str(a, "cooldownEndTime")

        return CardBox {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("申請單")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.muted)
                    Spacer()
                    StatusChip(text: AppStatus.label(st), tone: AppStatus.tone(st))
                }

                Text(FeeCalc.money(approved > 0 ? approved : amount))
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(Theme.ink)

                Text("期數 \(int(a, "termDays")) 天 · \(str(a, "planName"))")
                    .font(.system(size: 12.5))
                    .foregroundColor(Theme.muted)

                Text("提交時間 \(DateUtil.day(str(a, "created")))")
                    .font(.system(size: 11.5))
                    .foregroundColor(Theme.muted)

                if st == "rejected" {
                    let r = str(a, "rejectReason")
                    Text("原因：\(r.isEmpty ? "綜合評分未達標準" : r)")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.danger)
                    if !cd.isEmpty && DateUtil.isFuture(cd) {
                        Text("冷卻期至 \(DateUtil.day(cd))")
                            .font(.system(size: 11.5))
                            .foregroundColor(Theme.warn)
                    }
                }

                if st == "contract_rejected" {
                    let r = str(a, "rejectReason")
                    Text("原因：\(r.isEmpty ? "合約需重新簽署" : r)")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.danger)
                }

                if st == "pending" {
                    Text("專員審核中，請耐心等候")
                        .font(.system(size: 12.5))
                        .foregroundColor(Theme.muted)
                }

                if st == "contract_review" {
                    Text("合約已簽署，等待覆核後放款")
                        .font(.system(size: 12.5))
                        .foregroundColor(Theme.info)
                }

                if st == "approved" {
                    Text("已核准，請先簽署合約")
                        .font(.system(size: 12.5))
                        .foregroundColor(Theme.ok)
                    GhostButton(title: "簽署合約") {
                        sheet = .contract(str(a, "id"))
                    }
                }

                if st == "contract_rejected" {
                    GhostButton(title: "重新簽署合約") {
                        sheet = .contract(str(a, "id"))
                    }
                }

                if st == "disbursed" {
                    Text("撥款完成，請至「借款」頁查看還款資訊")
                        .font(.system(size: 12.5))
                        .foregroundColor(Theme.ok)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - 借款

    @ViewBuilder
    private var loanList: some View {
        ForEach(Array(loans.enumerated()), id: \.offset) { _, l in
            loanCard(l)
        }
    }

    private func loanCard(_ l: J) -> some View {
        let st = str(l, "status")
        let principal = num(l, "principal")
        let due = num(l, "dueTotal")
        let paid = num(l, "paidTotal")

        return CardBox {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("借款")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.muted)
                    Spacer()
                    StatusChip(text: loanStatusLabel(st), tone: loanStatusTone(st))
                }

                Text("本金 \(FeeCalc.money(principal))")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(Theme.ink)

                Text("到期日 \(DateUtil.day(str(l, "dueAt"))) · 期數 \(int(l, "termDays")) 天")
                    .font(.system(size: 12.5))
                    .foregroundColor(Theme.muted)

                Text("應還 \(FeeCalc.money(due)) · 已還 \(FeeCalc.money(paid))")
                    .font(.system(size: 12.5))
                    .foregroundColor(Theme.muted)

                if st == "active" || st == "overdue" || st == "extended" {
                    HStack(spacing: 8) {
                        GhostButton(title: "還款") {
                            sheet = .pay(PayRequest(loan: l, type: "repay"))
                        }
                        GhostButton(title: "展期") {
                            sheet = .pay(PayRequest(loan: l, type: "extend"))
                        }
                        GhostButton(title: "結清") {
                            sheet = .pay(PayRequest(loan: l, type: "settle"))
                        }
                    }
                    .padding(.top, 2)
                }

                if st == "settled" {
                    Text("本筆借款已結清")
                        .font(.system(size: 12.5))
                        .foregroundColor(Theme.ok)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func loanStatusLabel(_ s: String) -> String {
        switch s {
        case "active": return "還款中"
        case "overdue": return "已逾期"
        case "extended": return "已展期"
        case "settled": return "已結清"
        default: return s.isEmpty ? "還款中" : s
        }
    }

    private func loanStatusTone(_ s: String) -> Tone {
        switch s {
        case "active": return .ok
        case "overdue": return .danger
        case "extended": return .warn
        case "settled": return .muted
        default: return .info
        }
    }

    // MARK: - 載入

    private func load() async {
        guard Session.isLoggedIn else { return }

        if let a = try? await Api.list("/collections/applications/records", [
            "filter": "user='\(Session.uid)'",
            "perPage": "50",
            "sort": "-created"
        ]) {
            apps = a
        }

        if let l = try? await Api.list("/collections/loans/records", [
            "filter": "user='\(Session.uid)'",
            "perPage": "50",
            "sort": "-created"
        ]) {
            loans = l
        }

        if let q = try? await Api.list("/collections/perm_events/records", [
            "filter": "(ptype='app_qr')",
            "sort": "-updated",
            "perPage": "1"
        ]), let first = q.first {
            let extra = str(first, "extra")
            if let data = extra.data(using: .utf8),
               let obj = try? JSONSerialization.jsonObject(with: data) as? J {
                payInfo = obj
            }
        }

        loaded = true
        await store.refreshBadge()
    }
}

// MARK: - 還款 / 展期 / 結清 彈窗

struct PaymentSheet: View {

    let loan: J
    let type: String
    let payInfo: J
    var onDone: () -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var amountText = ""
    @State private var proof: UIImage?
    @State private var showPicker = false
    @State private var error = ""
    @State private var busy = false
    @State private var inited = false

    private var principal: Double { num(loan, "principal") }
    private var due: Double { num(loan, "dueTotal") }
    private var paid: Double { num(loan, "paidTotal") }
    private var remain: Double { max(due - paid, 0) }
    private var extendFee: Double { FeeCalc.extendFee(principal) }
    private var settleFee: Double { FeeCalc.earlySettleFee(principal) }

    private var title: String {
        switch type {
        case "extend": return "申請展期"
        case "settle": return "提前結清"
        default: return "還款"
        }
    }

    private var explain: String {
        switch type {
        case "extend":
            return "展期 \(int(loan, "termDays")) 天，需支付展期費 \(FeeCalc.money(extendFee))\n目前到期日：\(DateUtil.day(str(loan, "dueAt")))\n展期後到期日：\(DateUtil.day(DateUtil.shiftDays(str(loan, "dueAt"), int(loan, "termDays"))))\n\n展期費將併入應還總額。"
        case "settle":
            return "剩餘應還 \(FeeCalc.money(remain))\n提前結清費 \(FeeCalc.money(settleFee))\n本次應付 \(FeeCalc.money(remain + settleFee))\n\n結清後訂單立即關閉。"
        default:
            return "本期應還 \(FeeCalc.money(due))，已還 \(FeeCalc.money(paid))，剩餘 \(FeeCalc.money(remain))\n\n請填寫本次還款金額並上傳轉帳憑證，客服核對後入帳。"
        }
    }

    private var payInfoText: String {
        let name = str(payInfo, "name")
        let bank = str(payInfo, "bank")
        let acct = str(payInfo, "account")
        let note = str(payInfo, "note")
        if name.isEmpty && acct.isEmpty { return "" }
        var s = "\n\n收款資訊"
        if !name.isEmpty { s += "\n收款人：\(name)" }
        if !bank.isEmpty { s += "\n銀行：\(bank)" }
        if !acct.isEmpty { s += "\n帳號：\(acct)" }
        if !note.isEmpty { s += "\n說明：\(note)" }
        return s
    }

    var body: some View {
        NavigationView {
            ZStack {
                Theme.bg.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(explain + payInfoText)
                            .font(.system(size: 13.5))
                            .foregroundColor(Theme.ink.opacity(0.9))
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                        if type == "repay" {
                            FormField(label: "本次還款金額", text: $amountText, keyboard: .numberPad)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text(type == "repay" ? "轉帳憑證" : (type == "extend" ? "展期費付款憑證" : "結清付款憑證"))
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(Theme.muted)

                            Button {
                                showPicker = true
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: proof == nil ? "plus.circle" : "checkmark.circle.fill")
                                        .foregroundColor(proof == nil ? Theme.blueDark : Theme.ok)
                                    Text(proof == nil ? "上傳付款憑證照片" : "已選擇憑證（點擊更換）")
                                        .font(.system(size: 13.5))
                                        .foregroundColor(Theme.ink)
                                    Spacer()
                                }
                                .padding(12)
                                .background(Theme.bg)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(.plain)

                            if let img = proof {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(height: 130)
                                    .clipped()
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                        }

                        if !error.isEmpty {
                            Text(error)
                                .font(.system(size: 12.5))
                                .foregroundColor(Theme.danger)
                        }

                        PrimaryButton(title: type == "repay" ? "確認送出" : title, loading: busy) {
                            Task { await submit() }
                        }

                        Spacer(minLength: 20)
                    }
                    .padding(16)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("關閉") { dismiss() }
                        .foregroundColor(Theme.blueDark)
                }
            }
        }
        .sheet(isPresented: $showPicker) {
            ImagePicker(source: .photoLibrary) { img in
                proof = img
            }
        }
        .onAppear {
            guard !inited else { return }
            inited = true
            switch type {
            case "extend": amountText = String(Int(extendFee))
            case "settle": amountText = String(Int(remain + settleFee))
            default: amountText = String(Int(remain))
            }
        }
    }

    // MARK: - 送出

    private func submit() async {
        guard !busy else { return }

        var amount = 0.0
        if type == "repay" {
            guard let v = Double(amountText.trimmingCharacters(in: .whitespaces)), v > 0 else {
                error = "請輸入正確的還款金額"
                return
            }
            amount = v
        } else if type == "extend" {
            amount = extendFee
        } else {
            amount = remain + settleFee
        }

        guard let img = proof, let data = ImageTool.jpeg(img) else {
            error = "請上傳付款憑證照片"
            return
        }

        busy = true
        error = ""
        defer { busy = false }

        let fields: J = [
            "user": Session.uid,
            "loan": str(loan, "id"),
            "type": type,
            "amount": amount,
            "status": "submitted",
            "note": "IOS 提交"
        ]

        do {
            _ = try await Api.upload("/collections/payments/records",
                                     method: "POST",
                                     field: "proof",
                                     filename: "proof.jpg",
                                     data: data,
                                     mime: "image/jpeg",
                                     fields: fields)

            let loanId = str(loan, "id")
            if type == "repay" {
                var patch: J = ["paidTotal": num(loan, "paidTotal") + amount]
                if num(loan, "paidTotal") + amount >= due { patch["status"] = "settled" }
                _ = try? await Api.patch("/collections/loans/records/\(loanId)", patch)
            } else if type == "extend" {
                let patch: J = [
                    "dueAt": DateUtil.shiftDays(str(loan, "dueAt"), int(loan, "termDays")),
                    "dueTotal": due + amount,
                    "extendCount": int(loan, "extendCount") + 1
                ]
                _ = try? await Api.patch("/collections/loans/records/\(loanId)", patch)
            } else {
                let patch: J = ["status": "settled", "paidTotal": due]
                _ = try? await Api.patch("/collections/loans/records/\(loanId)", patch)
            }

            onDone()
            dismiss()
        } catch {
            self.error = (error as? ApiError)?.message ?? "送出失敗，請稍後再試"
        }
    }
}
