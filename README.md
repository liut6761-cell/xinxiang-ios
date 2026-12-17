# 薪享用 iOS 原生版（SwiftUI）

原生 iOS 工程，账号与安卓 APK、网页版、后臺共用同一套後端，資料互通。

## 目錄結構

```
XinXiang.xcodeproj/           Xcode 工程
XinXiang/
  XinXiangApp.swift           入口（依序：未登入 → 登入頁；已登入未授權 → 授權門；已授權 → 主介面）
  Info.plist                  權限說明（通訊錄、位置、相簿、相機、麥克風）
  Core/
    AppConfig.swift           後端位址、日期工具
    Api.swift                 PocketBase REST 封裝（含 multipart 上傳）
    Session.swift             登入狀態
    Models.swift              狀態 7 態、方案、選單
    FeeCalc.swift             14 項費用引擎（與安卓、網頁同一套）
    DeviceInfo.swift          裝置資訊、歸因號牌
    AppStore.swift            全域狀態（登入、角標、選單）
  UI/
    LoginView.swift           登入
    RegisterView.swift        註冊（寫入 leads + 號牌綁定）
    PermissionGateView.swift  授權門 + 攔截頁
    MainTabView.swift         底部四頁籤（後臺可配）
    HomeView.swift            首頁
    PlanView.swift            方案試算 + 提交申請
    OrderView.swift           訂單、還款、展期、結清
    ContractView.swift        合約 + 手寫簽名
    ProfileView.swift         個人資料 19 欄位 + 6 張證件
    Theme.swift / Components.swift
  Services/
    PermissionService.swift   五項權限請求與上報
    Collectors.swift          通訊錄、位置、麥克風採集
.github/workflows/ios.yml    雲端自動打包（GitHub Actions）
```

## 一、雲端打包（不用 Mac）

1. 建一個 GitHub 倉庫（public 免費不限時長，private 每月有免費額度）。
2. 把這個資料夾裡的所有東西（`XinXiang.xcodeproj`、`XinXiang`、`.github`、`README.md`）推到倉庫根目錄。
3. push 之後進倉庫的 **Actions** 頁，等工作流跑完（約 3–5 分鐘）。
4. 點開這次執行，在下方 **Artifacts** 下載 `XinXiang-unsigned-ipa`，解壓得到 `XinXiang-unsigned.ipa`。

這一步出的是**未簽名**的 ipa，接下來要簽名才能裝到 iPhone。

## 二、簽名與安裝（三條路）

### 1. 免費 Apple ID 自簽（不用花錢，7 天有效）
- 電腦裝 **Sideloadly**（Windows / Mac 都有）。
- 把手機用 USB 連電腦，把 `XinXiang-unsigned.ipa` 拖進 Sideloadly，填你的 Apple ID。
- 依提示在手機「設定 → 通用 → VPN 與裝置管理」信任開發者。
- 7 天後失效，接電腦重新簽一次即可。

### 2. 付費開發者帳號（$99/年，穩定）
- **真機直接跑**：Mac 上裝 Xcode，打開 `XinXiang.xcodeproj`，在 Signing & Capabilities 選你的 Team，連手機按 Run。
- **出簽名 ipa**：Xcode → Product → Archive → Distribute App → Ad Hoc（要先收 UDID，一年有效，最多 100 台）。
- 已經有 `.p12` 證書和描述檔：用自己常用的重簽工具對 `XinXiang-unsigned.ipa` 簽名再發。

### 3. 企業簽名（不登記 UDID，但證書可能隨時被吊銷）
讓簽名方用他們的企業證書對 `XinXiang-unsigned.ipa` 重簽，輸出 new ipa，掛到自己網站用 `itms-services://` 安裝。建議保留上面的 PWA 版做備援，掉簽時還能從 Safari 進網頁版。

## 三、首次打開

1. 用已有賬號登入，或註冊新賬號（手機號 + 密碼，與安卓同一組賬號）。
2. 登入後**先過授權門**：通訊錄 → 位置 → 照片 → 相機 → 麥克風，逐項彈窗。
   - 每一項都上報：請求、同意/拒絕、採集資料、最終狀態。
   - **任何一項拒絕 → 進「授權未完成，無法繼續」攔截頁**，只能重新授權或去系統設定打開。
3. 五項都同意才進主介面。

### 關於權限，如實說明

| 項目 | iOS | 說明 |
|---|---|---|
| 通訊錄 | ✅ 原生可讀 | Contacts framework 分批上傳，每批 150 條 |
| 位置 | ✅ | 取一次經緯度與精度 |
| 麥克風 | ✅ | 錄 3 秒，記錄時長與大小 |
| 相機 / 相簿 | ✅ | 用於證件與憑證上傳 |
| 簡訊 / 通話紀錄 | ❌ 系統不開放 | 蘋果不給任何第三方 App，原生 App 也拿不到 |

## 四、已實現的業務

- 登入 / 註冊（寫入後端 users + profiles + leads，號牌 click_id / visitor 綁定）
- 授權門 5 項 + 攔截頁
- 首頁：可借額度、已借總額、待還金額、最近申請狀態
- 方案頁：從後臺「借款方案」讀額度範圍與期數檔位，拖動即時試算（14 項費用逐條）
- 申請送出前檢查：進行中借款、審核中申請、合約審核中、冷卻期
- 訂單：申請 7 種狀態展示；借款可還款 / 展期 / 結清，均需上傳付款憑證；收款資訊從後臺讀
- 合約：全文 + 手寫簽名，簽完狀態改「合約審核中」等待後臺覆核
- 個人資料：19 欄位 + 6 張證件上傳，完整度條

## 五、本地（Mac）編譯

```bash
open XinXiang.xcodeproj
# 設定 Signing Team 後，選真機或模擬器 Run（最低 iOS 15.0）
```

命令列出未簽名包：

```bash
xcodebuild -project XinXiang.xcodeproj -target XinXiang -configuration Release \
  -sdk iphoneos -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
```

## 六、說明

- 後端位址固定在 `Core/AppConfig.swift`，換環境只改那一行。
- 打包前若要改顯示名稱、Bundle ID、版本號，分別在 `Info.plist` 和 Xcode 工程的 General 頁。
- 這是原生工程，通訊錄能真拿到；網頁版（PWA）拿不到通訊錄，這是蘋果對瀏覽器的限制。
