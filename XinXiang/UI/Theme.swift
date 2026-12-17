import SwiftUI

/// 配色（取自原版安裝包：導覽列漸層 #66B3FF → #1463B0，選中 #FFF999）
enum Theme {
    static let blueLight = Color(hex: 0x66B3FF)
    static let blueMid = Color(hex: 0x3D8BD7)
    static let blueDark = Color(hex: 0x1463B0)
    static let accent = Color(hex: 0xFFF999)

    static let ink = Color(hex: 0x1A2233)
    static let muted = Color(hex: 0x6B7688)
    static let line = Color(hex: 0xE3E8F0)
    static let bg = Color(hex: 0xF5F7FB)
    static let card = Color.white

    static let ok = Color(hex: 0x10B981)
    static let warn = Color(hex: 0xF59E0B)
    static let danger = Color(hex: 0xEF4444)
    static let info = Color(hex: 0x3B82F6)

    static let heroGradient = LinearGradient(
        colors: [blueLight, blueMid, blueDark],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let navGradient = LinearGradient(
        colors: [blueLight, blueMid, blueDark],
        startPoint: .leading,
        endPoint: .trailing
    )

    static func tone(_ t: Tone) -> Color {
        switch t {
        case .ok: return ok
        case .warn: return warn
        case .danger: return danger
        case .info: return info
        case .muted: return muted
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1.0
        )
    }
}

// MARK: - 共用元件

struct CardBox<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: Color.black.opacity(0.04), radius: 10, x: 0, y: 4)
    }
}

struct PrimaryButton: View {
    var title: String
    var enabled: Bool = true
    var loading: Bool = false
    var action: () -> Void

    var body: some View {
        Button(action: { if enabled && !loading { action() } }) {
            HStack(spacing: 8) {
                if loading { ProgressView().progressViewStyle(.circular).tint(.white) }
                Text(loading ? "處理中…" : title)
                    .font(.system(size: 16, weight: .semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(enabled ? Theme.blueDark : Color(hex: 0xB8C4D6))
            .foregroundColor(.white)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .disabled(!enabled || loading)
    }
}

struct GhostButton: View {
    var title: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Theme.blueDark.opacity(0.08))
                .foregroundColor(Theme.blueDark)
                .clipShape(Capsule())
        }
    }
}

struct InfoRow: View {
    var label: String
    var value: String
    var bold: Bool = false

    var body: some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.system(size: 13))
                .foregroundColor(Theme.muted)
            Spacer(minLength: 12)
            Text(value)
                .font(.system(size: 13, weight: bold ? .semibold : .regular))
                .foregroundColor(bold ? Theme.ink : Theme.ink.opacity(0.88))
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 6)
    }
}

struct StatusChip: View {
    var text: String
    var tone: Tone

    var body: some View {
        Text(text)
            .font(.system(size: 11.5, weight: .semibold))
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Theme.tone(tone).opacity(0.12))
            .foregroundColor(Theme.tone(tone))
            .clipShape(Capsule())
    }
}

struct EmptyHint: View {
    var text: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray")
                .font(.system(size: 30))
                .foregroundColor(Theme.muted.opacity(0.5))
            Text(text)
                .font(.system(size: 13))
                .foregroundColor(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
    }
}
