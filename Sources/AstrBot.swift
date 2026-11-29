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
    case delta(String)
    case replace(String)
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
            return "API Key 不对或没有 chat 权限"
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
                            case "plain", "complete":
                                if let text = object["data"] as? String, !text.isEmpty {
                                    if type == "complete" {
                                        continuation.yield(.replace(text))
                                    } else {
                                        continuation.yield(.delta(text))
                                    }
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
}
