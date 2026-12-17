import SwiftUI

struct ContractView: View {

    let appId: String
    var onChanged: () -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var app: J = [:]
    @State private var contractId = ""
    @State private var contractNo = ""
    @State private var html = ""
    @State private var signed = false
    @State private var loaded = false
    @State private var showSign = false
    @State private var busy = false
    @State private var error = ""
    @State private var info = ""

    var body: some View {
        NavigationView {
            ZStack {
                Theme.bg.ignoresSafeArea()

                VStack(spacing: 0) {
                    if html.isEmpty {
                        if loaded {
                            EmptyHint(text: "合約尚無法產生，請確認申請已核准")
                        } else {
                            ProgressView().padding(.top, 80)
                        }
                        Spacer()
                    } else {
                        HtmlView(html: html)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }

                    VStack(spacing: 8) {
                        if !error.isEmpty {
                            Text(error)
                                .font(.system(size: 12.5))
                                .foregroundColor(Theme.danger)
                        }
                        if !info.isEmpty {
                            Text(info)
                                .font(.system(size: 12.5))
                                .foregroundColor(Theme.ok)
                        }

                        if signed {
                            Text("本合約已完成電子簽署（編號 \(contractNo)）")
                                .font(.system(size: 12.5))
                                .foregroundColor(Theme.ok)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Theme.ok.opacity(0.10))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        } else {
                            PrimaryButton(title: "手寫簽名", loading: busy) {
                                showSign = true
                            }
                        }
                    }
                    .padding(16)
                    .background(Color.white)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("借款合約")
                        .font(.system(size: 15, weight: .semibold))
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("關閉") { dismiss() }
                        .foregroundColor(Theme.blueDark)
                }
            }
        }
        .sheet(isPresented: $showSign) {
            SignatureSheet { image in
                Task { await submitSign(image) }
            }
        }
        .task { await load() }
    }

    // MARK: - 載入

    private func load() async {
        guard !appId.isEmpty else { loaded = true; return }

        if let a = try? await Api.get("/collections/applications/records/\(appId)") {
            app = a
        }

        if let cs = try? await Api.list("/collections/contracts/records", [
            "filter": "application='\(appId)'",
            "perPage": "1",
            "sort": "-created"
        ]), let c = cs.first {
            contractId = str(c, "id")
            contractNo = str(c, "contractNo")
            html = str(c, "content")
            signed = !str(c, "signedAt").isEmpty
        }

        if html.isEmpty {
            buildHtml()
        }
        loaded = true
    }

    // MARK: - 產生合約 HTML

    private func buildHtml() {
        let amount = num(app, "approvedAmount") > 0 ? num(app, "approvedAmount") : num(app, "amount")
        let term = int(app, "termDays")
        let due = num(app, "dueTotal")
        let name = str(app, "applicantName").isEmpty ? Session.name : str(app, "applicantName")
        let phone = maskPhone(str(app, "applicantPhone").isEmpty ? Session.phone : str(app, "applicantPhone"))

        if contractNo.isEmpty { contractNo = makeNo() }

        let r = FeeCalc.compute(amount, term)
        var feeRows = ""
        for row in r.rows {
            feeRows += "<tr><td>\(row.name)</td><td class='r'>\(row.amount)</td></tr>"
        }

        let today = DateUtil.day(DateUtil.nowIso())

        html = """
        <html><head><meta charset='utf-8'>
        <meta name='viewport' content='width=device-width, initial-scale=1'>
        <style>
        body{font-family:-apple-system,sans-serif;padding:18px;color:#1A2233;font-size:13px;line-height:1.9;margin:0}
        h2{font-size:17px;text-align:center;margin:6px 0 4px}
        h3{font-size:13.5px;margin:16px 0 6px;color:#0D47A1}
        .sub{text-align:center;color:#6B7688;font-size:11.5px;margin-bottom:14px}
        table{width:100%;border-collapse:collapse;font-size:12.5px}
        td{border-bottom:1px solid #E3E8F0;padding:6px 2px}
        .r{text-align:right}
        .box{background:#F5F7FB;padding:10px;border-radius:8px;margin:10px 0}
        p{margin:6px 0}
        </style></head><body>
        <h2>消費借貸契約書</h2>
        <div class='sub'>契約編號 \(contractNo)</div>
        <div class='box'><table>
        <tr><td>借款人</td><td class='r'>\(esc(name))</td></tr>
        <tr><td>聯絡電話</td><td class='r'>\(phone)</td></tr>
        <tr><td>核貸金額</td><td class='r'>\(FeeCalc.money(amount))</td></tr>
        <tr><td>借款期數</td><td class='r'>\(term) 天</td></tr>
        <tr><td>到期應還總額</td><td class='r'>\(FeeCalc.money(due))</td></tr>
        </table></div>
        <h3>一、費用明細</h3><table>\(feeRows)
        <tr><td><b>合計應還</b></td><td class='r'><b>\(FeeCalc.money(due))</b></td></tr></table>
        <h3>二、還款方式</h3>
        <p>借款人應於到期日前，透過 APP 內「訂單」頁提交還款並上傳轉帳憑證，或以現金匯款方式清償。</p>
        <h3>三、展期與逾期</h3>
        <p>到期日前可申請展期，每次展期須支付展期費。逾期未還，自逾期日起按日加收違約金，並可能影響信用評價。</p>
        <h3>四、提前清償</h3>
        <p>借款人可隨時提前結清，結清時須支付提前結清費，結清後本契約即行終止。</p>
        <h3>五、個人資料</h3>
        <p>借款人同意平台於業務範圍內蒐集、處理及利用其個人資料，包含聯絡與任職資訊，用於審核、撥款、還款通知及風險管理。</p>
        <h3>六、其他</h3>
        <p>本契約以電子方式簽署，經借款人於 APP 內手寫簽名後生效，與書面簽名具同等效力。</p>
        <div class='box'><p>借款人簽名：<b>\(signed ? "（已簽署）" : "＿＿＿＿＿＿")</b></p>
        <p>簽署日期：\(today)</p></div>
        </body></html>
        """
    }

    private func makeNo() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyyMMddHHmm"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "Asia/Taipei")
        return "XX" + f.string(from: Date())
    }

    private func esc(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }

    private func maskPhone(_ p: String) -> String {
        if p.count < 7 { return p }
        let a = p.prefix(4)
        let b = p.suffix(3)
        return "\(a)***\(b)"
    }

    // MARK: - 簽名送出

    private func submitSign(_ image: UIImage) async {
        guard let png = image.pngData() else {
            error = "簽名產生失敗"
            return
        }

        busy = true
        error = ""
        info = ""
        defer { busy = false }

        let now = DateUtil.nowIso()
        var fields: J = [
            "user": Session.uid,
            "application": appId,
            "contractNo": contractNo,
            "content": html,
            "signedAt": now
        ]
        if contractId.isEmpty { fields.removeValue(forKey: "id") }

        do {
            let saved: J
            if contractId.isEmpty {
                saved = try await Api.upload("/collections/contracts/records",
                                             method: "POST",
                                             field: "signature",
                                             filename: "signature.png",
                                             data: png,
                                             mime: "image/png",
                                             fields: fields)
            } else {
                saved = try await Api.upload("/collections/contracts/records/\(contractId)",
                                             method: "PATCH",
                                             field: "signature",
                                             filename: "signature.png",
                                             data: png,
                                             mime: "image/png",
                                             fields: fields)
            }
            if let id = saved["id"] as? String, !id.isEmpty { contractId = id }

            _ = try? await Api.patch("/collections/applications/records/\(appId)", [
                "status": "contract_review",
                "reviewNote": "借款人已簽署合約，待覆核"
            ])

            signed = true
            info = "簽署完成，合約審核中"
            buildHtml()
            onChanged()
        } catch {
            self.error = (error as? ApiError)?.message ?? "簽署失敗，請稍後再試"
        }
    }
}

// MARK: - 簽名板彈窗

struct SignatureSheet: View {

    var onDone: (UIImage) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var strokes: [[CGPoint]] = []
    @State private var drawing = false
    @State private var error = ""

    var body: some View {
        NavigationView {
            ZStack {
                Theme.bg.ignoresSafeArea()

                VStack(spacing: 14) {
                    Text("請在下方框內用手指簽名")
                        .font(.system(size: 13))
                        .foregroundColor(Theme.muted)
                        .padding(.top, 12)

                    SignaturePad(strokes: $strokes, drawing: $drawing)
                        .frame(height: 240)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Theme.line, lineWidth: 1)
                        )
                        .padding(.horizontal, 16)

                    if !error.isEmpty {
                        Text(error)
                            .font(.system(size: 12.5))
                            .foregroundColor(Theme.danger)
                    }

                    HStack(spacing: 10) {
                        Button {
                            strokes = []
                            error = ""
                        } label: {
                            Text("清除重寫")
                                .font(.system(size: 14, weight: .medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(Theme.blueDark.opacity(0.08))
                                .foregroundColor(Theme.blueDark)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button {
                            guard let img = SignTool.render(strokes) else {
                                error = "請先簽名"
                                return
                            }
                            onDone(img)
                            dismiss()
                        } label: {
                            Text("確認簽署")
                                .font(.system(size: 14, weight: .semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(Theme.blueDark)
                                .foregroundColor(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)

                    Spacer()
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("手寫簽名")
                        .font(.system(size: 15, weight: .semibold))
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                        .foregroundColor(Theme.blueDark)
                }
            }
        }
    }
}

// MARK: - 簽名畫布

struct SignaturePad: View {

    @Binding var strokes: [[CGPoint]]
    @Binding var drawing: Bool

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.white

                Canvas { ctx, _ in
                    for s in strokes where s.count > 1 {
                        var path = Path()
                        path.move(to: s[0])
                        for p in s.dropFirst() {
                            path.addLine(to: p)
                        }
                        ctx.stroke(path,
                                   with: .color(.black),
                                   style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
                    }
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        if !drawing {
                            strokes.append([])
                            drawing = true
                        }
                        if strokes.isEmpty { strokes.append([]) }
                        strokes[strokes.count - 1].append(v.location)
                    }
                    .onEnded { _ in
                        drawing = false
                    }
            )
        }
    }
}

// MARK: - 簽名轉圖

enum SignTool {

    static func render(_ strokes: [[CGPoint]]) -> UIImage? {
        let all = strokes.flatMap { $0 }
        guard all.count > 1 else { return nil }

        var minX = CGFloat.greatestFiniteMagnitude
        var minY = CGFloat.greatestFiniteMagnitude
        var maxX: CGFloat = 0
        var maxY: CGFloat = 0
        for p in all {
            minX = min(minX, p.x)
            minY = min(minY, p.y)
            maxX = max(maxX, p.x)
            maxY = max(maxY, p.y)
        }

        let boxW = max(maxX - minX, 1)
        let boxH = max(maxY - minY, 1)
        let out = CGSize(width: 600, height: 240)
        let pad: CGFloat = 24
        let scale = min((out.width - pad * 2) / boxW, (out.height - pad * 2) / boxH)
        let offX = (out.width - boxW * scale) / 2 - minX * scale
        let offY = (out.height - boxH * scale) / 2 - minY * scale

        UIGraphicsBeginImageContextWithOptions(out, false, 1)
        defer { UIGraphicsEndImageContext() }

        guard let ctx = UIGraphicsGetCurrentContext() else { return nil }
        UIColor.white.setFill()
        ctx.fill(CGRect(origin: .zero, size: out))

        ctx.setStrokeColor(UIColor.black.cgColor)
        ctx.setLineWidth(3)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        for s in strokes where s.count > 1 {
            ctx.beginPath()
            let p0 = CGPoint(x: s[0].x * scale + offX, y: s[0].y * scale + offY)
            ctx.move(to: p0)
            for p in s.dropFirst() {
                ctx.addLine(to: CGPoint(x: p.x * scale + offX, y: p.y * scale + offY))
            }
            ctx.strokePath()
        }

        return UIGraphicsGetImageFromCurrentImageContext()
    }
}
