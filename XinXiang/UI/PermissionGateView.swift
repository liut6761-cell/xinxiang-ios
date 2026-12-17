import SwiftUI

/// 授權門：登入後、進主介面前逐項要求授權。
/// 每一項都上報 agree / disagree / data / status；拒絕任一項 → 攔截頁，不給進。
struct PermissionGateView: View {

    @EnvironmentObject var store: AppStore

    @State private var states: [PermKind: Int] = [:]   // 0 待處理 1 同意 2 拒絕
    @State private var running = false
    @State private var blocked = false
    @State private var progress: Double = 0

    private var doneCount: Int { states.values.filter { $0 != 0 }.count }
    private var grantedCount: Int { states.values.filter { $0 == 1 }.count }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            if blocked {
                blockedView
            } else {
                content
            }
        }
        .onAppear {
            guard !running, states.isEmpty, !Session.gateDone else { return }
            Task { await runAll() }
        }
    }

    // MARK: - 主體

    private var content: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                Text("授權驗證")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)
                Text("為完成身分與風險核驗，請允許以下權限")
                    .font(.system(size: 12.5))
                    .foregroundColor(.white.opacity(0.9))
                ProgressView(value: progress)
                    .tint(Theme.accent)
                    .padding(.top, 4)
                Text("\(doneCount) / \(PermKind.allCases.count)")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.8))
            }
            .padding(.horizontal, 22)
            .padding(.top, 22)
            .padding(.bottom, 22)
            .frame(maxWidth: .infinity)
            .background(Theme.heroGradient)

            ScrollView {
                VStack(spacing: 10) {
                    ForEach(PermKind.allCases) { kind in
                        row(kind)
                    }

                    Text("以上權限僅用於身分核驗、審核與還款通知。不同意授權將無法使用借款服務。")
                        .font(.system(size: 11.5))
                        .foregroundColor(Theme.muted)
                        .multilineTextAlignment(.center)
                        .padding(.top, 8)
                        .padding(.horizontal, 8)
                }
                .padding(16)
            }

            if doneCount > 0 && !running {
                VStack(spacing: 8) {
                    if grantedCount == PermKind.allCases.count {
                        PrimaryButton(title: "進入應用") { store.finishGate() }
                    } else {
                        PrimaryButton(title: "重新授權") { Task { await runAll() } }
                        Text("尚有 \(PermKind.allCases.count - grantedCount) 項未授權")
                            .font(.system(size: 11.5))
                            .foregroundColor(Theme.danger)
                    }
                }
                .padding(16)
                .background(Color.white)
            }
        }
    }

    private func row(_ kind: PermKind) -> some View {
        let st = states[kind] ?? 0
        return HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(Theme.blueDark.opacity(0.08))
                    .frame(width: 38, height: 38)
                Image(systemName: kind.symbol)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Theme.blueDark)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(kind.title)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(Theme.ink)
                Text(kind.desc)
                    .font(.system(size: 11.5))
                    .foregroundColor(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            VStack(spacing: 4) {
                Text(st == 1 ? "已授權" : st == 2 ? "未授權" : "待授權")
                    .font(.system(size: 11.5, weight: .semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(st == 1 ? Theme.ok.opacity(0.12) : st == 2 ? Theme.danger.opacity(0.12) : Theme.muted.opacity(0.10))
                    .foregroundColor(st == 1 ? Theme.ok : st == 2 ? Theme.danger : Theme.muted)
                    .clipShape(Capsule())

                if st == 2 {
                    Button("重試") {
                        Task {
                            states[kind] = 0
                            await ask(kind)
                            checkDone()
                        }
                    }
                    .font(.system(size: 11))
                    .foregroundColor(Theme.blueDark)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: Color.black.opacity(0.03), radius: 8, x: 0, y: 3)
    }

    // MARK: - 攔截頁

    private var blockedView: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle().fill(Theme.danger.opacity(0.10)).frame(width: 92, height: 92)
                Image(systemName: "exclamationmark.shield.fill")
                    .font(.system(size: 40))
                    .foregroundColor(Theme.danger)
            }

            Text("授權未完成，無法繼續")
                .font(.system(size: 19, weight: .bold))
                .foregroundColor(Theme.ink)

            Text("以下是必要權限，缺少任何一項都無法進行身分核驗與風險評估。\n請點下方按鈕重新授權，或前往「設定」開啟。")
                .font(.system(size: 13))
                .foregroundColor(Theme.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 26)

            VStack(alignment: .leading, spacing: 6) {
                ForEach(PermKind.allCases) { k in
                    if (states[k] ?? 0) == 2 {
                        HStack(spacing: 6) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundColor(Theme.danger)
                            Text("\(k.title) 未授權")
                                .font(.system(size: 12.5))
                                .foregroundColor(Theme.ink)
                        }
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.horizontal, 24)

            PrimaryButton(title: "重新授權") {
                blocked = false
                states = [:]
                Task { await runAll() }
            }
            .padding(.horizontal, 24)

            Button("前往系統設定") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .font(.system(size: 13))
            .foregroundColor(Theme.blueDark)

            Button("登出") { store.logout() }
                .font(.system(size: 12))
                .foregroundColor(Theme.muted)
                .padding(.top, 4)
        }
        .padding(.vertical, 30)
    }

    // MARK: - 流程

    private func runAll() async {
        guard !running else { return }
        running = true
        defer { running = false }

        for kind in PermKind.allCases {
            if Session.gateDone { return }
            if (states[kind] ?? 0) == 1 { continue }
            states[kind] = 0
            await ask(kind)
        }
        checkDone()
    }

    private func ask(_ kind: PermKind) async {
        await PermissionService.report(kind, action: "request", status: "pending")
        let ok = await PermissionService.request(kind)
        states[kind] = ok ? 1 : 2
        progress = Double(doneCount) / Double(PermKind.allCases.count)

        await PermissionService.report(kind,
                                       action: ok ? "agree" : "disagree",
                                       status: ok ? "granted" : "denied")

        guard ok else { return }

        // 同意後立刻採集（通訊錄 / 位置 / 麥克風能無介面採；相機與相冊在證件上傳時採）
        switch kind {
        case .contacts:
            let n = await Collectors.collectContacts()
            await PermissionService.report(kind, action: "data", status: "uploaded",
                                           extra: ["count": n, "type": "contacts"])
        case .location:
            let got = await Collectors.collectLocation()
            await PermissionService.report(kind, action: "data", status: got ? "uploaded" : "skipped",
                                           extra: ["type": "location"])
        case .mic:
            let r = await Collectors.collectMic()
            await PermissionService.report(kind, action: "data",
                                           status: r.bytes > 0 ? "uploaded" : "skipped",
                                           extra: ["type": "mic", "ms": r.ms, "bytes": r.bytes])
        case .camera, .photos:
            await PermissionService.report(kind, action: "status", status: "granted",
                                           extra: ["note": "deferred_to_document_upload"])
        }

        await PermissionService.report(kind, action: "status", status: "granted")
    }

    private func checkDone() {
        let all = PermKind.allCases.allSatisfy { (states[$0] ?? 0) != 0 }
        guard all else { return }
        let ok = PermKind.allCases.allSatisfy { (states[$0] ?? 0) == 1 }
        if ok {
            Task {
                await PermissionService.report(.contacts, action: "status", status: "all_granted")
                store.finishGate()
            }
        } else {
            blocked = true
        }
    }
}
