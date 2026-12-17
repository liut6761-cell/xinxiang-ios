import SwiftUI
import UIKit
import WebKit

// MARK: - 選圖（相簿 / 相機）

struct ImagePicker: UIViewControllerRepresentable {

    var source: UIImagePickerController.SourceType = .photoLibrary
    var onPicked: (UIImage) -> Void

    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coord { Coord(self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.delegate = context.coordinator
        p.sourceType = UIImagePickerController.isSourceTypeAvailable(source) ? source : .photoLibrary
        p.allowsEditing = false
        return p
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coord: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {

        let parent: ImagePicker

        init(_ parent: ImagePicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage {
                parent.onPicked(img)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

// MARK: - 合約 HTML 顯示

struct HtmlView: UIViewRepresentable {

    let html: String

    func makeCoordinator() -> Coord { Coord() }

    func makeUIView(context: Context) -> WKWebView {
        let w = WKWebView()
        w.isOpaque = false
        w.backgroundColor = .white
        w.scrollView.showsVerticalScrollIndicator = false
        return w
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        if context.coordinator.last != html {
            context.coordinator.last = html
            web.loadHTMLString(html, baseURL: nil)
        }
    }

    final class Coord {
        var last = ""
    }
}

// MARK: - 共用輸入框

struct FormField: View {

    var label: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var secure: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(Theme.muted)

            Group {
                if secure {
                    SecureField(label, text: $text)
                } else {
                    TextField(label, text: $text)
                        .keyboardType(keyboard)
                }
            }
            .font(.system(size: 15))
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(Theme.bg)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Theme.line, lineWidth: 1)
            )
        }
    }
}

// MARK: - 提示條

struct TipBar: View {

    var text: String
    var kind: Int = 0   // 0 一般 1 成功 2 失敗

    private var color: Color {
        switch kind {
        case 1: return Theme.ok
        case 2: return Theme.danger
        default: return Theme.info
        }
    }

    var body: some View {
        Text(text)
            .font(.system(size: 12.5))
            .foregroundColor(color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(color.opacity(0.10))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

// MARK: - 圖片壓縮

enum ImageTool {

    static func jpeg(_ img: UIImage, maxSide: CGFloat = 1280, quality: CGFloat = 0.75) -> Data? {
        let size = img.size
        let maxLen = max(size.width, size.height)
        var target = img
        if maxLen > maxSide {
            let scale = maxSide / maxLen
            let newSize = CGSize(width: size.width * scale, height: size.height * scale)
            UIGraphicsBeginImageContextWithOptions(newSize, false, 1)
            img.draw(in: CGRect(origin: .zero, size: newSize))
            target = UIGraphicsGetImageFromCurrentImageContext() ?? img
            UIGraphicsEndImageContext()
        }
        return target.jpegData(compressionQuality: quality)
    }
}
