import Foundation

struct ApiError: Error {
    let message: String
}

/// PocketBase REST 封裝（與安卓、網頁同一套後端）
enum Api {

    // MARK: - 路徑

    private static func makeURL(_ path: String, _ query: [String: String] = [:]) -> URL? {
        var comp = URLComponents(string: AppConfig.base + path)
        if !query.isEmpty {
            comp?.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        return comp?.url
    }

    // MARK: - 請求

    static func request(_ method: String,
                        _ path: String,
                        body: J? = nil,
                        auth: Bool = true,
                        query: [String: String] = [:]) async throws -> Any {
        guard let u = makeURL(path, query) else { throw ApiError(message: "網址錯誤") }
        var req = URLRequest(url: u)
        req.httpMethod = method
        req.timeoutInterval = 30
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if auth && !Session.token.isEmpty {
            req.setValue(Session.token, forHTTPHeaderField: "Authorization")
        }
        if let body = body {
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }

        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        var obj: Any? = nil
        if !data.isEmpty {
            obj = try? JSONSerialization.jsonObject(with: data)
        }

        if code >= 400 {
            var m = ""
            if let o = obj as? J {
                m = str(o, "message")
                if m.isEmpty, let d = o["data"] as? J, let f = d.values.first as? J {
                    m = str(f, "message")
                }
            }
            throw ApiError(message: m.isEmpty ? "請求失敗（\(code)）" : m)
        }
        return obj ?? NSNull()
    }

    // MARK: - 常用封裝

    static func list(_ path: String, _ query: [String: String] = [:]) async throws -> [J] {
        let r = try await request("GET", path, query: query)
        if let o = r as? J, let items = o["items"] as? [J] { return items }
        return []
    }

    @discardableResult
    static func post(_ path: String, _ body: J) async throws -> J {
        let r = try await request("POST", path, body: body)
        return (r as? J) ?? [:]
    }

    @discardableResult
    static func patch(_ path: String, _ body: J) async throws -> J {
        let r = try await request("PATCH", path, body: body)
        return (r as? J) ?? [:]
    }

    static func get(_ path: String) async throws -> J {
        let r = try await request("GET", path)
        return (r as? J) ?? [:]
    }

    // MARK: - multipart 上傳（照片 / 簽名）

    @discardableResult
    static func upload(_ path: String,
                       method: String = "PATCH",
                       field: String,
                       filename: String,
                       data: Data,
                       mime: String = "image/jpeg",
                       fields: J = [:]) async throws -> J {
        guard let u = makeURL(path) else { throw ApiError(message: "網址錯誤") }
        let boundary = "----XinXiang\(Int(Date().timeIntervalSince1970 * 1000))"
        var body = Data()

        func add(_ s: String) {
            if let d = s.data(using: .utf8) { body.append(d) }
        }

        for (k, v) in fields {
            add("--\(boundary)\r\n")
            add("Content-Disposition: form-data; name=\"\(k)\"\r\n\r\n")
            add("\(v)\r\n")
        }
        add("--\(boundary)\r\n")
        add("Content-Disposition: form-data; name=\"\(field)\"; filename=\"\(filename)\"\r\n")
        add("Content-Type: \(mime)\r\n\r\n")
        body.append(data)
        add("\r\n--\(boundary)--\r\n")

        var req = URLRequest(url: u)
        req.httpMethod = method
        req.timeoutInterval = 60
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        if !Session.token.isEmpty {
            req.setValue(Session.token, forHTTPHeaderField: "Authorization")
        }
        req.httpBody = body

        let (res, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        var obj: Any? = nil
        if !res.isEmpty {
            obj = try? JSONSerialization.jsonObject(with: res)
        }
        if code >= 400 {
            var m = ""
            if let o = obj as? J {
                m = str(o, "message")
                if m.isEmpty, let d = o["data"] as? J, let f = d.values.first as? J {
                    m = str(f, "message")
                }
            }
            throw ApiError(message: m.isEmpty ? "上傳失敗（\(code)）" : m)
        }
        return (obj as? J) ?? [:]
    }
}
