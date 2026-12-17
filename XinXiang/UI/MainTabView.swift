import SwiftUI

/// 主介面：底部導覽由後台配置驅動，預設為原版四頁籤
struct MainTabView: View {

    @EnvironmentObject var store: AppStore

    @State private var tab = 0
    @State private var showLogout = false

    private func index(of key: String) -> Int {
        store.menu.firstIndex(where: { $0.id == key }) ?? 0
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                switch currentKey {
                case "home":
                    HomeView(goTab: { key in tab = index(of: key) })
                case "plan":
                    PlanView()
                case "order":
                    OrderView()
                case "me":
                    ProfileView()
                default:
                    HomeView(goTab: { key in tab = index(of: key) })
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            navBar
        }
        .background(Theme.bg)
        .onAppear {
            Task {
                await FeeCalc.load()
                await store.refreshBadge()
                await store.loadMenu()
                if tab >= store.menu.count { tab = 0 }
            }
        }
        .alert("確定要登出？", isPresented: $showLogout) {
            Button("登出", role: .destructive) { store.logout() }
            Button("取消", role: .cancel) {}
        }
    }

    private var currentKey: String {
        let idx = min(max(tab, 0), max(store.menu.count - 1, 0))
        return store.menu.isEmpty ? "home" : store.menu[idx].id
    }

    // MARK: - 底部導覽（漸層 + 選中淡黃，還原原版配色）

    private var navBar: some View {
        HStack(spacing: 0) {
            ForEach(Array(store.menu.enumerated()), id: \.element.id) { i, item in
                Button {
                    tab = i
                    Task { await store.refreshBadge() }
                } label: {
                    VStack(spacing: 3) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: item.icon)
                                .font(.system(size: 19, weight: .medium))
                                .frame(width: 26, height: 24)
                            if item.badge && store.badge > 0 {
                                Text("\(store.badge)")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 1)
                                    .background(Theme.danger)
                                    .clipShape(Capsule())
                                    .offset(x: 10, y: -6)
                            }
                        }
                        Text(item.label)
                            .font(.system(size: 10.5, weight: i == tab ? .semibold : .regular))
                    }
                    .foregroundColor(i == tab ? Theme.accent : .white)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    .padding(.bottom, 4)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.bottom, 18)
        .background(
            Theme.navGradient
                .clipShape(RoundedCorner(radius: 14, corners: [.topLeft, .topRight]))
                .ignoresSafeArea(edges: .bottom)
        )
    }
}

// MARK: - 圓角（只切上面兩角）

struct RoundedCorner: Shape {
    var radius: CGFloat = 14
    var corners: UIRectCorner = .allCorners

    func path(in rect: CGRect) -> Path {
        let p = UIBezierPath(roundedRect: rect,
                             byRoundingCorners: corners,
                             cornerRadii: CGSize(width: radius, height: radius))
        return Path(p.cgPath)
    }
}
