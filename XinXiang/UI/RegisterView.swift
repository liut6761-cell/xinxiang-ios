import SwiftUI

struct RegisterView: View {

    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var phone = ""
    @State private var pwd = ""
    @State private var pwd2 = ""
    @State private var agree = false
    @State private var loading = false
    @State private var error = ""

    var body: some View {
        NavigationView {
            ZStack {
                Theme.bg.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 14) {
                        Text("建立帳號")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(Theme.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 4)

                        Text("註冊後即可填寫資料並提出借款申請")
                            .font(.system(size: 12.5))
                            .foregroundColor(Theme.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        input("真實姓名", text: $name)
                        input("手機號碼", text: $phone, keyboard: .phonePad)
                        secure("密碼（至少 6 位）", text: $pwd)
                        secure("確認密碼", text: $pwd2)

                        Button {
                            agree.toggle()
                        } label: {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: agree ? "checkmark.square.fill" : "square")
                                    .font(.system(size: 16))
                                    .foregroundColor(agree ? Theme.blueDark : Theme.muted)
                                Text("我已閱讀並同意服務條款與隱私權政策，並授權平台於業務範圍內蒐集、處理及利用個人資料。")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(Theme.muted)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                        }

                        if !error.isEmpty {
                            Text(error)
                                .font(.system(size: 12.5))
                                .foregroundColor(Theme.danger)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        PrimaryButton(title: "完成註冊", loading: loading) {
                            Task { await doRegister() }
                        }
                        .padding(.top, 4)

                        Spacer(minLength: 20)
                    }
                    .padding(20)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("關閉") { dismiss() }
                        .foregroundColor(Theme.blueDark)
                }
            }
        }
    }

    private func input(_ ph: String, text: Binding<String>, keyboard: UIKeyboardType = .default) -> some View {
        TextField(ph, text: text)
            .keyboardType(keyboard)
            .font(.system(size: 15))
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Theme.line, lineWidth: 1)
            )
    }

    private func secure(_ ph: String, text: Binding<String>) -> some View {
        SecureField(ph, text: text)
            .font(.system(size: 15))
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Theme.line, lineWidth: 1)
            )
    }

    // MARK: - 註冊

    private func doRegister() async {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let p = phone.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !n.isEmpty else { error = "請輸入姓名"; return }
        guard p.count >= 8 else { error = "請輸入手機號碼"; return }
        guard pwd.count >= 6 else { error = "密碼至少 6 位"; return }
        guard pwd == pwd2 else { error = "兩次密碼不一致"; return }
        guard agree else { error = "請先同意服務條款"; return }

        loading = true
        error = ""
        defer { loading = false }

        do {
            let r = try await Api.request("POST", "/collections/users/records", body: [
                "username": p,
                "email": Session.identity(p),
                "password": pwd,
                "passwordConfirm": pwd,
                "name": n,
                "emailVisibility": false
            ], auth: false)

            guard let rec = r as? J else { throw ApiError(message: "註冊失敗") }
            let uid = str(rec, "id")

            // 建檔案（失敗不阻斷）
            _ = try? await Api.post("/collections/profiles/records", [
                "user": uid,
                "role": "borrower",
                "realName": n,
                "phone": p,
                "kycStatus": "none"
            ])

            // 自動登入
            let auth = try await Api.request("POST", "/collections/users/auth-with-password",
                                             body: ["identity": Session.identity(p),
                                                    "password": pwd],
                                             auth: false)
            guard let ao = auth as? J, let token = ao["token"] as? String else {
                error = "註冊成功，請直接登入"
                return
            }
            Session.save(token: token, uid: uid, phone: p, name: n, role: "borrower")

            // 歸因落地（號牌 + 渠道）
            await submitLead(phone: p, name: n)

            store.didLogin()
            dismiss()
            await store.refreshBadge()
            await store.loadMenu()
        } catch {
            let msg = (error as? ApiError)?.message ?? "註冊失敗"
            if msg.lowercased().contains("unique") {
                self.error = "此手機號碼已註冊"
            } else {
                self.error = msg
            }
        }
    }

    private func submitLead(phone: String, name: String) async {
        var body: J = [
            "phone": phone,
            "name": name,
            "status": "registered",
            "click_id": Attribution.clickId,
            "visitor": Attribution.visitor,
            "source": "ios"
        ]
        if !Attribution.subid.isEmpty { body["subid"] = Attribution.subid }
        if !Attribution.affiliate.isEmpty { body["affiliate"] = Attribution.affiliate }
        _ = try? await Api.post("/collections/leads/records", body)

        // 號牌標記為已綁定
        if !Attribution.clickId.isEmpty {
            if let rows = try? await Api.list("/collections/clicks/records", [
                "filter": "click_id='\(Attribution.clickId)'",
                "perPage": "1"
            ]), let c = rows.first {
                _ = try? await Api.patch("/collections/clicks/records/\(str(c, "id"))", [
                    "status": "bound",
                    "user": Session.uid
                ])
            }
        }
    }
}
