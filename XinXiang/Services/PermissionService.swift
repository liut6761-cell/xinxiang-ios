import Foundation
import Contacts
import Photos
import AVFoundation
import CoreLocation

/// 授權項（iOS 原版只有這五項：通訊錄拿得到，短信 / 通話紀錄系統不給）
enum PermKind: String, CaseIterable, Identifiable {
    case contacts
    case location
    case photos
    case camera
    case mic

    var id: String { rawValue }

    var title: String {
        switch self {
        case .contacts: return "通訊錄"
        case .location: return "位置"
        case .photos: return "照片"
        case .camera: return "相機"
        case .mic: return "麥克風"
        }
    }

    var desc: String {
        switch self {
        case .contacts: return "用於緊急聯絡人核驗與關係網絡風險評估"
        case .location: return "用於居住地核驗與風險評估（使用期間）"
        case .photos: return "用於上傳身分證件與財力證明"
        case .camera: return "用於身分證件拍攝與人臉辨識"
        case .mic: return "用於人臉辨識錄影"
        }
    }

    var symbol: String {
        switch self {
        case .contacts: return "person.2.fill"
        case .location: return "location.fill"
        case .photos: return "photo.fill"
        case .camera: return "camera.fill"
        case .mic: return "mic.fill"
        }
    }
}

enum PermissionService {

    // MARK: - 請求

    static func request(_ kind: PermKind) async -> Bool {
        switch kind {
        case .contacts:
            return await withCheckedContinuation { c in
                CNContactStore().requestAccess(for: .contacts) { granted, _ in
                    c.resume(returning: granted)
                }
            }

        case .location:
            let st = await LocationOnce.shared.authorization()
            return st == .authorizedWhenInUse || st == .authorizedAlways

        case .photos:
            let st = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
            return st == .authorized || st == .limited

        case .camera:
            return await withCheckedContinuation { c in
                AVCaptureDevice.requestAccess(for: .video) { granted in
                    c.resume(returning: granted)
                }
            }

        case .mic:
            return await withCheckedContinuation { c in
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    c.resume(returning: granted)
                }
            }
        }
    }

    /// 目前狀態（不彈窗）
    static func current(_ kind: PermKind) -> Bool {
        switch kind {
        case .contacts:
            let st = CNContactStore.authorizationStatus(for: .contacts)
            return st == .authorized || st == .limited
        case .location:
            let st = CLLocationManager().authorizationStatus
            return st == .authorizedWhenInUse || st == .authorizedAlways
        case .photos:
            let st = PHPhotoLibrary.authorizationStatus(for: .readWrite)
            return st == .authorized || st == .limited
        case .camera:
            return AVCaptureDevice.authorizationStatus(for: .video) == .authorized
        case .mic:
            return AVAudioSession.sharedInstance().recordPermission == .granted
        }
    }

    // MARK: - 上報（agree / disagree / data / status 四種動作都留痕）

    static func report(_ kind: PermKind,
                       action: String,
                       status: String,
                       extra: J = [:]) async {
        var extraObj = extra
        extraObj["platform"] = "ios"
        extraObj["item"] = kind.rawValue
        var extraText = "{}"
        if let data = try? JSONSerialization.data(withJSONObject: extraObj),
           let s = String(data: data, encoding: .utf8) {
            extraText = s
        }
        var body: J = [
            "ptype": "ios_\(kind.rawValue)",
            "action": action,
            "status": status,
            "device": DeviceInfo.text,
            "extra": extraText
        ]
        if !Session.uid.isEmpty { body["user"] = Session.uid }
        _ = try? await Api.post("/collections/perm_events/records", body)
    }
}
