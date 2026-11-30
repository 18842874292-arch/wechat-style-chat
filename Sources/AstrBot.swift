//
//  AstrBot.swift
//  连接你自己部署的 AstrBot（手机/电脑局域网），走 /api/v1/openapi/chat 的 SSE 流
//

import Foundation
import Combine

struct AIConfig: Codable, Equatable {
    var baseURL: String = "http://192.168.1.38:6185"
    var apiKey: String = ""
    var username: String = "2778308229"
    var sessionID: String = "ios-xiaoyu"
    var enabled: Bool = true
}

enum AIStreamEvent {
    /// 流式增量：当前这一段话新蹦出来的字
    case delta(String)
    /// 一段话完结：服务器把这一段的完整文本发来了（下一段会重新开始）
    case segment(String)
    /// 小鱼发来一张图（表情包/图片回复）：这是服务器上的文件名，要再去下载
    case image(String)
}

enum AIClientError: LocalizedError {
    case badAddress
    case unauthorized
    case http(Int, String)
    case notConfigured

    var errorDescription: String? {
        switch self {
        case .badAddress:
            return "服务器地址填错了，要像 http://192.168.1.38:6185 这样"
        case .unauthorized:
            return "API Key 不对或权限不够（聊天要 chat，收图要 file）"
        case let .http(code, body):
            return "服务器返回 \(code)：\(body)"
        case .notConfigured:
            return "还没配置 AI 伴侣（我 → AI 伴侣）"
        }
    }
}

@MainActor
final class AstrBotService: ObservableObject {
    @Published var config: AIConfig {
        didSet { persist() }
    }

    private static let storageKey = "astrbot.config.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode(AIConfig.self, from: data) {
            config = saved
        } else {
            config = AIConfig()
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    var isReady: Bool {
        config.enabled
            && !config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !config.baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func url(for path: String) -> URL? {
        let root = config.baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !root.isEmpty else { return nil }
        let joined = root.hasSuffix("/") ? root + path : root + "/" + path
        return URL(string: joined)
    }

    private func authorizedRequest(path: String) -> URLRequest? {
        guard let url = url(for: path) else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 125
        request.setValue(config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines),
                         forHTTPHeaderField: "X-API-Key")
        return request
    }

    // MARK: 测试连接

    func testConnection() async -> String {
        // AstrBot 4.x 的开放接口真实路径是 /api/v1/chat，没有 openapi 这一段；
        // 老一点的版本/反代会用 /api/v1/openapi/chat，这里两个都试，避免再吃 404。
        let paths = ["api/v1/chat/sessions", "api/v1/openapi/chat/sessions"]
        var lastMessage = ""

        for path in paths {
            guard var request = authorizedRequest(path: path) else {
                return "地址格式不对，要像 http://192.168.1.38:6185 这样"
            }
            request.httpMethod = "GET"

            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse else { return "没有收到响应" }

                switch http.statusCode {
                case 200:
                    return "连接成功（\(path)），AstrBot 活着"
                case 401, 403:
                    return "API Key 被拒绝（\(http.statusCode)），检查 Key 有没有填对、建 Key 时勾没勾 chat 权限"
                case 404:
                    lastMessage = "服务器返回 404：这个地址上没有 \(path)。请确认地址只写到端口（如 http://192.168.1.38:6185），别带 /api/v1。"
                    continue
                default:
                    let text = String(data: data.prefix(220), encoding: .utf8) ?? ""
                    return "服务器返回 \(http.statusCode)：\(text)"
                }
            } catch {
                return "连不上：\(error.localizedDescription)\n请求的是 \(config.baseURL)/\(path)\n检查手机和 iPhone 是否同一个 WiFi、AstrBot 是否在跑"
            }
        }

        return lastMessage.isEmpty ? "两个接口路径都没连上，看看服务器地址" : lastMessage
    }

    // MARK: 流式对话

    func send(text: String) -> AsyncThrowingStream<AIStreamEvent, Error> {
        guard isReady else {
            return AsyncThrowingStream { $0.finish(throwing: AIClientError.notConfigured) }
        }

        let cfg = config
        let body: [String: Any] = [
            "message": text,
            "session_id": cfg.sessionID,
            "username": cfg.username,
            "platform_id": "webchat",
            "enable_streaming": true
        ]
        guard let payload = try? JSONSerialization.data(withJSONObject: body) else {
            return AsyncThrowingStream { $0.finish(throwing: AIClientError.badAddress) }
        }

        var requests: [URLRequest] = []
        for path in ["api/v1/chat", "api/v1/openapi/chat"] {
            guard var request = authorizedRequest(path: path) else { continue }
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
            request.httpBody = payload
            requests.append(request)
        }
        guard !requests.isEmpty else {
            return AsyncThrowingStream { $0.finish(throwing: AIClientError.badAddress) }
        }

        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var finished = false

                    for (index, request) in requests.enumerated() {
                        if Task.isCancelled { return }

                        let (bytes, response) = try await URLSession.shared.bytes(for: request)
                        guard let http = response as? HTTPURLResponse else {
                            throw AIClientError.badAddress
                        }

                        if http.statusCode == 401 || http.statusCode == 403 {
                            throw AIClientError.unauthorized
                        }

                        // 第一条路径 404 时，悄悄换老路径再试一次
                        if http.statusCode == 404, index == 0 {
                            continue
                        }

                        guard http.statusCode == 200 else {
                            var detail = ""
                            for try await line in bytes.lines {
                                detail += line + "\n"
                                if detail.count > 300 { break }
                            }
                            throw AIClientError.http(http.statusCode, detail)
                        }

                        var chainBuffer = ""
                        var skippingThinking = false

                        for try await line in bytes.lines {
                            guard line.hasPrefix("data:") else { continue }
                            let raw = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                            guard !raw.isEmpty,
                                  let jsonData = raw.data(using: .utf8),
                                  let object = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
                                continue
                            }
                            guard let type = object["type"] as? String else { continue }

                            switch type {
                            case "plain":
                                let text = object["data"] as? String ?? ""
                                guard !text.isEmpty else { continue }
                                let isStreaming = (object["streaming"] as? Bool) ?? false
                                if isStreaming {
                                    chainBuffer += text
                                    if !skippingThinking,
                                       chainBuffer.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("🤔 思考:") {
                                        skippingThinking = true
                                    }
                                    if !skippingThinking {
                                        continuation.yield(.delta(text))
                                    }
                                } else {
                                    // 非流式整段 plain：本身就是一段话
                                    if !text.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("🤔 思考:") {
                                        continuation.yield(.segment(text))
                                    }
                                    chainBuffer = ""
                                    skippingThinking = false
                                }
                            case "complete":
                                // 一段话完结。服务器开「分段回复」时每条各有一个 complete，
                                // 原样往上抛，Store 会把每段变成独立气泡。
                                let text = object["data"] as? String ?? ""
                                let whole = text.isEmpty ? chainBuffer : text
                                let head = whole.trimmingCharacters(in: .whitespacesAndNewlines)
                                if !skippingThinking, !head.isEmpty, !head.hasPrefix("🤔 思考:") {
                                    continuation.yield(.segment(whole))
                                }
                                chainBuffer = ""
                                skippingThinking = false
                            case "image":
                                // 表情包/图片：data 形如 "[IMAGE]xxx.png"，可能带路径或网址，只留文件名
                                let raw = object["data"] as? String ?? ""
                                let stripped = raw.replacingOccurrences(of: "[IMAGE]", with: "")
                                let name = stripped.split(separator: "/").last.map(String.init) ?? stripped
                                if !name.isEmpty {
                                    continuation.yield(.image(name))
                                }
                            case "error":
                                let message = (object["data"] as? String) ?? "AI 那边出错了"
                                throw AIClientError.http(500, message)
                            case "end":
                                finished = true
                                continuation.finish()
                                return
                            default:
                                continue
                            }
                        }

                        if Task.isCancelled { return }
                        finished = true
                        continuation.finish()
                        return
                    }

                    if !finished {
                        continuation.finish(throwing: AIClientError.http(404,
                            "两个接口路径都返回 404，确认服务器地址是不是 AstrBot 的 6185 面板"))
                    }
                } catch {
                    continuation.finish(throwing: error)
                }
            }

            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // MARK: - 下载图片 / 表情包（1.8）

    /// 按文件名从服务器把图片字节拿回来（Key 需要有 file 权限）
    func fetchFile(named filename: String) async throws -> Data {
        let encoded = filename.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? filename
        let paths = ["api/v1/files/content?filename=\(encoded)",
                     "api/v1/openapi/files/content?filename=\(encoded)"]
        var lastError: Error = AIClientError.badAddress

        for path in paths {
            guard var request = authorizedRequest(path: path) else {
                throw AIClientError.badAddress
            }
            request.httpMethod = "GET"

            let (data, response) = try await URLSession.shared.data(for: request)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            if code == 200 { return data }
            if code == 404 {
                lastError = AIClientError.http(404, "服务器上没有这个取图接口：\(path)")
                continue
            }
            if code == 401 || code == 403 {
                throw AIClientError.unauthorized
            }
            throw AIClientError.http(code, String(data: data.prefix(200), encoding: .utf8) ?? "")
        }
        throw lastError
    }

    // MARK: - 局域网自动发现（1.8）

    /// 换了 WiFi / 换了热点不用手动改 IP：扫一遍本机同网段，
    /// 谁在 6185 上应答 AstrBot 的会话接口，就把谁的地址填进去。
    func discoverServer() async -> String? {
        guard let own = Self.localIPv4(),
              let ownLast = Int(own.split(separator: ".").last ?? "") else { return nil }
        let prefix = own.split(separator: ".").dropLast().joined(separator: ".")
        let key = config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)

        let sessionConfig = URLSessionConfiguration.ephemeral
        sessionConfig.timeoutIntervalForRequest = 0.6
        sessionConfig.timeoutIntervalForResource = 8
        sessionConfig.waitsForConnectivity = false
        let session = URLSession(configuration: sessionConfig)
        defer { session.invalidateAndCancel() }

        var confirmed: String?
        var suspected: String?
        var remaining = Array((1...254).filter { $0 != ownLast })

        while !remaining.isEmpty, confirmed == nil {
            let batch = Array(remaining.prefix(64))
            remaining.removeFirst(batch.count)

            await withTaskGroup(of: (Int, Int?).self) { group in
                for last in batch {
                    group.addTask {
                        guard let url = URL(string: "http://\(prefix).\(last):6185/api/v1/chat/sessions") else {
                            return (last, nil)
                        }
                        var request = URLRequest(url: url)
                        request.httpMethod = "GET"
                        request.timeoutInterval = 0.6
                        if !key.isEmpty {
                            request.setValue(key, forHTTPHeaderField: "X-API-Key")
                        }
                        do {
                            let (_, response) = try await session.data(for: request)
                            return (last, (response as? HTTPURLResponse)?.statusCode ?? 0)
                        } catch {
                            return (last, nil)
                        }
                    }
                }
                for await (last, code) in group {
                    guard let code else { continue }
                    let found = "http://\(prefix).\(last):6185"
                    if code == 200 {
                        if confirmed == nil { confirmed = found }
                    } else if (code == 401 || code == 403) && suspected == nil {
                        suspected = found
                    }
                }
            }
        }

        return confirmed ?? suspected
    }

    /// 取本机局域网 IPv4（WiFi 优先，热点/蜂窝兜底）
    static func localIPv4() -> String? {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }

        var fallback: String?
        for ptr in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let flags = Int32(ptr.pointee.ifa_flags)
            guard flags & IFF_UP != 0, flags & IFF_LOOPBACK == 0,
                  let sa = ptr.pointee.ifa_addr,
                  sa.pointee.sa_family == UInt8(AF_INET) else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(sa, socklen_t(sa.pointee.sa_len),
                              &host, socklen_t(NI_MAXHOST), nil, socklen_t(0),
                              NI_NUMERICHOST) == 0 else { continue }
            let ip = String(cString: host)
            let name = String(cString: ptr.pointee.ifa_name)
            if name == "en0" || name == "en1" { return ip }
            if fallback == nil { fallback = ip }
        }
        return fallback
    }
}
