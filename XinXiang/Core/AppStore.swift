import Foundation
import SwiftUI

@MainActor
final class AppStore: ObservableObject {

    @Published var loggedIn: Bool
    @Published var gateDone: Bool
    @Published var badge: Int = 0
    @Published var menu: [MenuEntry] = MenuEntry.defaults
    @Published var profileId: String = ""

    init() {
        loggedIn = Session.isLoggedIn
        gateDone = Session.gateDone
    }

    // MARK: - 登入 / 登出

    func didLogin() {
        loggedIn = !Session.token.isEmpty
        gateDone = Session.gateDone
        Task { await refreshBadge() }
    }

    func logout() {
        Session.clear()
        loggedIn = false
        gateDone = false
        badge = 0
        menu = MenuEntry.defaults
        profileId = ""
    }

    func finishGate() {
        Session.gateDone = true
        gateDone = true
        Task {
            await refreshBadge()
            await loadMenu()
        }
    }

    // MARK: - 待還筆數（訂單角標）

    func refreshBadge() async {
        guard Session.isLoggedIn else { badge = 0; return }
        do {
            let items = try await Api.list("/collections/loans/records", [
                "filter": "user='\(Session.uid)'",
                "perPage": "50",
                "sort": "-created"
            ])
            let n = items.filter {
                let st = str($0, "status")
                return st == "active" || st == "overdue" || st == "extended"
            }.count
            badge = n
        } catch {
            // 靜默失敗，不打擾使用者
        }
    }

    // MARK: - 選單（後台「菜單管理」下發，取不到就用原版預設）

    func loadMenu() async {
        do {
            let items = try await Api.list("/collections/perm_events/records", [
                "filter": "(ptype='app_menu')",
                "sort": "-updated",
                "perPage": "1"
            ])
            guard let first = items.first else { return }
            let extra = str(first, "extra")
            guard let data = extra.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? J,
                  let rows = obj["items"] as? [J] else { return }

            let parsed: [MenuEntry] = rows.compactMap { r in
                let key = str(r, "key")
                if key.isEmpty { return nil }
                if !flag(r, "visible", true) { return nil }
                let label = str(r, "label")
                return MenuEntry(id: key,
                                 label: label.isEmpty ? key : label,
                                 icon: symbol(key),
                                 badge: r["badge"] != nil && str(r, "badge") == "orders")
            }
            if !parsed.isEmpty { menu = parsed }
        } catch {
            // 保留預設
        }
    }

    private func symbol(_ key: String) -> String {
        switch key {
        case "home": return "house.fill"
        case "plan": return "list.bullet.rectangle.portrait.fill"
        case "order": return "doc.text.fill"
        case "me": return "person.crop.circle.fill"
        default: return "square.grid.2x2.fill"
        }
    }
}
