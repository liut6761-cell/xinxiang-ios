import SwiftUI

struct LoginView: View {

    @EnvironmentObject var store: AppStore

    @State private var phone = ""
    @State private var pwd = ""
    @State private var loading = false
    @State private var error = ""
    @State private var showRegister = false
    @State private var showForgot = false
    @State private var showLine = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {
                    header

                    VStack(spacing: 14) {
                        fieldBox(icon: "iphone") {
                            TextField("手機號碼", text: $phone)
                                .keyboardType(.phonePad)
                                .textContentType(.telephoneNumber)
                                .font(.system(size: 15))
                        }

                        fieldBox(icon: "lock.fill") {
                            SecureField("密碼", text: $pwd)
                                .textContentType(.password)
                                .font(.system(size: 15))
                        }

                        if !error.isEmpty {
                            Text(error)
                                .font(.system(size: 12.5))
                                .foregroundColor(Theme.danger)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        PrimaryButton(title: "登入", loading: loading) {
                            Task { await doLogin() }
                        }
                        .padding(.top, 4)

                        HStack {
                            Button("立即註冊") { showRegister = true }
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(Theme.blueDark)
                            Spacer()
                            Button("忘記密碼") { showForgot = true }
                                .font(.system(size: 13))
                                .foregroundColor(Theme.muted)
                        }
                        .padding(.top, 2)

                        Divider().padding(.vertical, 6)

                        Button {
                            showLine = true
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "message.fill")
                                    .font(.system(size: 13))
                                Text("LINE 線上客服")
                                    .font(.system(size: 13.5, weight: .medium))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color(hex: 0x06C755).opacity(0.10))
                            .foregroundColor(Color(hex: 0x06C755))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }

                        Text("登入即表示同意服務條款與隱私權政策")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                            .padding(.top, 6)
                    }
                    .padding(20)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .shadow(color: Color.black.opacity(0.05), radius: 14, x: 0, y: 6)
                    .padding(.horizontal, 18)
                    .offset(y: -34)

                    Spacer(minLength: 30)
                }
            }
        }
        .sheet(isPresented: $showRegister) {
            RegisterView()
                .environmentObject(store)
        }
        .alert("忘記密碼", isPresented: $showForgot) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text("請聯繫 LINE 客服 \(AppConfig.lineId)，提供手機號碼與姓名，客服協助重設密碼。")
        }
        .alert("LINE 線上客服", isPresented: $showLine) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text("LINE ID：\(AppConfig.lineId)\n服務時間：\(AppConfig.serviceHours)")
        }
    }

    private var header: some View {
        VStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.white.opacity(0.20))
                    .frame(width: 76, height: 76)
                Image(systemName: "banknote.fill")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundColor(.white)
            }

            Text("薪享用")
                .font(.system(size: 26, weight: .bold))
                .foregroundColor(.white)

            Text("快速審核 · 當日撥款")
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.92))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
        .padding(.bottom, 60)
        .background(Theme.heroGradient)
        .ignoresSafeArea(edges: .top)
    }

    private func fieldBox<Content: View>(icon: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(Theme.muted)
                .frame(width: 20)
            content()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .background(Theme.bg)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Theme.line, lineWidth: 1)
        )
    }

    // MARK: - 登入

    private func doLogin() async {
        let p = phone.trimmingCharacters(in: .whitespacesAndNewlines)
        guard p.count >= 8 else { error = "請輸入手機號碼"; return }
        guard !pwd.isEmpty else { error = "請輸入密碼"; return }

        loading = true
        error = ""
        defer { loading = false }

        do {
            let r = try await Api.request("POST", "/collections/users/auth-with-password",
                                          body: ["identity": Session.identity(p),
                                                 "password": pwd],
                                          auth: false)
            guard let o = r as? J,
                  let token = o["token"] as? String,
                  let rec = o["record"] as? J else {
                error = "登入失敗，請確認帳號密碼"
                return
            }
            let uid = str(rec, "id")
            var name = str(rec, "name")
            var role = "borrower"

            Session.save(token: token, uid: uid, phone: p, name: name, role: role)

            // 補齊 profile 的姓名與角色
            if let profiles = try? await Api.list("/collections/profiles/records", [
                "filter": "user='\(uid)'",
                "perPage": "1"
            ]), let first = profiles.first {
                let n = str(first, "realName")
                if !n.isEmpty { name = n }
                let rl = str(first, "role")
                if !rl.isEmpty { role = rl }
                Session.save(token: token, uid: uid, phone: p, name: name, role: role)
            }

            store.didLogin()
            await store.refreshBadge()
            await store.loadMenu()
        } catch {
            self.error = (error as? ApiError)?.message ?? "登入失敗"
        }
    }
}
