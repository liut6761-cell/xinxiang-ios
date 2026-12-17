import SwiftUI

@main
struct XinXiangApp: App {

    @StateObject private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.light)
        }
    }
}

struct RootView: View {

    @EnvironmentObject var store: AppStore

    var body: some View {
        Group {
            if !store.loggedIn {
                LoginView()
            } else if !store.gateDone {
                PermissionGateView()
            } else {
                MainTabView()
            }
        }
        .onAppear {
            Attribution.captureFromPasteboard()
        }
    }
}
