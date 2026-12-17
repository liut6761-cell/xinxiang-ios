import SwiftUI

struct FieldSpec: Identifiable {
    let id: String
    let label: String
    let keyboard: UIKeyboardType
    let options: [String]

    init(_ key: String, _ label: String, _ keyboard: UIKeyboardType = .default, _ options: [String] = []) {
        self.id = key
        self.label = label
        self.keyboard = keyboard
        self.options = options
    }
}

struct UploadSpec: Identifiable {
    let id: String
    let title: String
    let hint: String
}

struct ProfileView: View {

    @EnvironmentObject var store: AppStore

    private let specs: [FieldSpec] = [
        FieldSpec("realName", "姓名"),
        FieldSpec("idCard", "身份證字號"),
        FieldSpec("homePhone", "住家電話", .phonePad),
        FieldSpec("address", "戶籍地址"),
        FieldSpec("liveAddress", "目前居住地址"),
        FieldSpec("lineId", "LINE ID"),
        FieldSpec("companyName", "公司名稱"),
        FieldSpec("companyPhone", "公司電話", .phonePad),
        FieldSpec("companyAddress", "公司地址"),
        FieldSpec("seniority", "年資", .numbersAndPunctuation),
        FieldSpec("jobTitle", "職位名稱"),
        FieldSpec("education", "教育程度", .default, ["國中", "高中職", "專科", "大學", "研究所"]),
        FieldSpec("marriage", "婚姻狀況", .default, ["未婚", "已婚", "其他"]),
        FieldSpec("loanAmount", "期望貸款金額", .numberPad),
        FieldSpec("bankAccount", "收款帳戶", .numberPad),
        FieldSpec("bankCode", "銀行代碼", .numberPad),
        FieldSpec("bankBranch", "開戶行"),
        FieldSpec("contactName", "緊急聯絡人姓名"),
        FieldSpec("contactPhone", "緊急聯絡人電話", .phonePad)
    ]

    private let uploads: [UploadSpec] = [
        UploadSpec(id: "idFront", title: "身份證正面", hint: "拍攝清晰、四角完整"),
        UploadSpec(id: "idBack", title: "身份證反面", hint: "拍攝清晰、四角完整"),
        UploadSpec(id: "facePhoto", title: "身份辨識", hint: "本人自拍，不遮擋五官"),
        UploadSpec(id: "workProof", title: "工作證明", hint: "識別證或在職證明"),
        UploadSpec(id: "salaryProof", title: "薪資證明", hint: "無法提供可上傳工作相關照片"),
        UploadSpec(id: "assetProof", title: "財力證明照", hint: "無法提供可上傳工作相關照片")
    ]

    @State private var values: [String: String] = [:]
    @State private var profile: J = [:]
    @State private var profileId = ""
    @State private var loaded = false
    @State private var saving = false
    @State private var tip = ""
    @State private var tipKind = 0
    @State private var pickingField = ""
    @State private var showSource = false
    @State private var showPicker = false
    @State private var pickerSource: UIImagePickerController.SourceType = .photoLibrary
    @State private var showLogout = false

    // MARK: - 完成度

    private var completeCount: Int {
        var n = 0
        for s in specs where !(values[s.id] ?? "").isEmpty { n += 1 }
        return n
    }

    private var percent: Int {
        let total = specs.count + uploads.count
        let up = uploads.filter { !str(profile, $0.id).isEmpty }.count
        return Int(Double(completeCount + up) / Double(max(total, 1)) * 100)
    }

    // MARK: - 畫面

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                profileHeader
                basicCard
                uploadCard
                saveArea
                logoutArea
            }
            .padding(.horizontal, 16)
            .padding(.top, 54)
            .padding(.bottom, 30)
        }
        .background(Theme.bg.ignoresSafeArea())
        .task { await load() }
        .confirmationDialog("選擇照片來源", isPresented: $showSource, titleVisibility: .visible) {
            Button("拍照") {
                pickerSource = .camera
                showPicker = true
            }
            Button("從相簿選擇") {
                pickerSource = .photoLibrary
                showPicker = true
            }
            Button("取消", role: .cancel) {}
        }
        .sheet(isPresented: $showPicker) {
            ImagePicker(source: pickerSource) { img in
                Task { await uploadImage(img) }
            }
        }
        .alert("確定要登出？", isPresented: $showLogout) {
            Button("登出", role: .destructive) { store.logout() }
            Button("取消", role: .cancel) {}
        }
    }

    // MARK: - 標頭

    private var profileHeader: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(Color.white.opacity(0.20)).frame(width: 52, height: 52)
                    Text(String((Session.name.isEmpty ? "會" : Session.name).prefix(1)))
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(.white)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(Session.name.isEmpty ? "會員" : Session.name)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.white)
                    Text(maskPhone(Session.phone))
                        .font(.system(size: 12.5))
                        .foregroundColor(.white.opacity(0.88))
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("資料完整度")
                        .font(.system(size: 11.5))
                        .foregroundColor(.white.opacity(0.9))
                    Spacer()
                    Text("\(percent)%")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                }
                ProgressView(value: Double(percent), total: 100)
                    .tint(Theme.accent)
            }
        }
        .padding(16)
        .background(Theme.heroGradient)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.top, -40)
    }

    private func maskPhone(_ p: String) -> String {
        if p.count < 7 { return p }
        return "\(p.prefix(4))***\(p.suffix(3))"
    }

    // MARK: - 基本資料

    private var basicCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 12) {
                Text("基本資料")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Theme.ink)

                ForEach(specs) { spec in
                    fieldView(spec)
                }
            }
        }
    }

    @ViewBuilder
    private func fieldView(_ spec: FieldSpec) -> some View {
        if spec.options.isEmpty {
            FormField(label: spec.label, text: binding(spec.id), keyboard: spec.keyboard)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text(spec.label)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(Theme.muted)

                Menu {
                    ForEach(spec.options, id: \.self) { opt in
                        Button(opt) { values[spec.id] = opt }
                    }
                } label: {
                    HStack {
                        Text((values[spec.id] ?? "").isEmpty ? "請選擇" : (values[spec.id] ?? ""))
                            .font(.system(size: 15))
                            .foregroundColor((values[spec.id] ?? "").isEmpty ? Theme.muted : Theme.ink)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.muted)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 12)
                    .background(Theme.bg)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Theme.line, lineWidth: 1)
                    )
                }
            }
        }
    }

    private func binding(_ key: String) -> Binding<String> {
        Binding(get: { values[key] ?? "" }, set: { values[key] = $0 })
    }

    // MARK: - 證件上傳

    private var uploadCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 12) {
                Text("證件上傳")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Theme.ink)

                ForEach(uploads) { u in
                    uploadRow(u)
                }

                Text("薪資證明與財力證明如無法提供，可上傳工作相關照片。")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.danger.opacity(0.85))
            }
        }
    }

    private func uploadRow(_ u: UploadSpec) -> some View {
        let done = !str(profile, u.id).isEmpty
        return HStack(alignment: .center, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Theme.bg)
                    .frame(width: 42, height: 42)
                Image(systemName: done ? "checkmark.circle.fill" : "camera.fill")
                    .font(.system(size: 16))
                    .foregroundColor(done ? Theme.ok : Theme.blueDark)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(u.title)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundColor(Theme.ink)
                Text(u.hint)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
            }

            Spacer(minLength: 8)

            Button {
                pickingField = u.id
                showSource = true
            } label: {
                Text(done ? "重新上傳" : "上傳")
                    .font(.system(size: 12.5, weight: .medium))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Theme.blueDark.opacity(0.08))
                    .foregroundColor(Theme.blueDark)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 儲存 / 登出

    private var saveArea: some View {
        VStack(spacing: 10) {
            if !tip.isEmpty {
                TipBar(text: tip, kind: tipKind)
            }
            PrimaryButton(title: "儲存資料", loading: saving) {
                Task { await save(showTip: true) }
            }
        }
    }

    private var logoutArea: some View {
        Button {
            showLogout = true
        } label: {
            Text("登出")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(Theme.danger)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 載入

    private func load() async {
        guard Session.isLoggedIn else { return }

        if let ps = try? await Api.list("/collections/profiles/records", [
            "filter": "user='\(Session.uid)'",
            "perPage": "1"
        ]), let first = ps.first {
            profile = first
            profileId = str(first, "id")
            for s in specs {
                values[s.id] = str(first, s.id)
            }
        } else {
            values["realName"] = Session.name
        }
        loaded = true
    }

    // MARK: - 儲存

    private func collect() -> J {
        var body: J = [:]
        for s in specs {
            body[s.id] = values[s.id] ?? ""
        }
        return body
    }

    @discardableResult
    private func save(showTip: Bool) async -> Bool {
        guard !saving else { return false }
        saving = true
        defer { saving = false }

        var body = collect()
        if profileId.isEmpty {
            body["user"] = Session.uid
            body["role"] = "borrower"
            body["phone"] = Session.phone
            if str(profile, "kycStatus").isEmpty { body["kycStatus"] = "none" }
            do {
                let created = try await Api.post("/collections/profiles/records", body)
                profileId = str(created, "id")
                profile = created
                store.profileId = profileId
                if showTip {
                    tip = "資料已儲存"
                    tipKind = 1
                }
                return true
            } catch {
                tip = (error as? ApiError)?.message ?? "儲存失敗"
                tipKind = 2
                return false
            }
        } else {
            do {
                let updated = try await Api.patch("/collections/profiles/records/\(profileId)", body)
                profile = updated
                if showTip {
                    tip = "資料已儲存"
                    tipKind = 1
                }
                return true
            } catch {
                tip = (error as? ApiError)?.message ?? "儲存失敗"
                tipKind = 2
                return false
            }
        }
    }

    // MARK: - 上傳

    private func uploadImage(_ img: UIImage) async {
        let field = pickingField
        guard !field.isEmpty else { return }
        guard let data = ImageTool.jpeg(img) else {
            tip = "圖片處理失敗"
            tipKind = 2
            return
        }

        // 還沒有 profile 記錄就先存一次
        if profileId.isEmpty {
            let ok = await save(showTip: false)
            if !ok || profileId.isEmpty {
                tip = tip.isEmpty ? "請先儲存基本資料" : tip
                if tip.isEmpty { tipKind = 2 }
                return
            }
        }

        do {
            let updated = try await Api.upload("/collections/profiles/records/\(profileId)",
                                               method: "PATCH",
                                               field: field,
                                               filename: "\(field).jpg",
                                               data: data,
                                               mime: "image/jpeg")
            profile = updated
            tip = "照片已上傳"
            tipKind = 1
            if field == "facePhoto" || field == "idFront" || field == "idBack" {
                await Collectors.reportMedia(kind: "photo", bytes: data.count, extra: ["field": field])
            }
        } catch {
            tip = (error as? ApiError)?.message ?? "上傳失敗"
            tipKind = 2
        }
    }
}
