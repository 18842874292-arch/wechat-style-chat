//
//  Archive.swift
//  聊天记录跨设备备份：导出单个 .xingjie 文件（JSON + 媒体内嵌 base64），换设备也能导回来
//

import Foundation
import UIKit

// MARK: - 备份文件结构

struct ArchiveSettings: Codable {
    var defaultThemeID: String = "classic"
    var defaultBackgroundHex: String = "#EDEDED"
    var defaultBackgroundImage: String? = nil
    var customThemes: [BubbleTheme] = []
    var showAvatar: Bool = true
    var showTail: Bool = true
}

struct XingJieArchive: Codable {
    var format: String = "xingjie-archive"
    var version: Int = 2
    var app: String = "星结"
    var exportedAt: Date = Date()
    var snapshot: ChatSnapshot
    var settings: ArchiveSettings
    /// 文件名 -> base64 内容（图片 jpg/png、语音 m4a）
    var media: [String: String] = [:]
}

struct ArchivePayload {
    var snapshot: ChatSnapshot
    var settings: ArchiveSettings
    var media: [String: Data]
}

// MARK: - 导出 / 导入

enum ArchiveService {
    enum ArchiveError: LocalizedError {
        case badFile
        case empty

        var errorDescription: String? {
            switch self {
            case .badFile: return "这个文件不是星结的聊天备份（.xingjie）"
            case .empty: return "备份文件是空的"
            }
        }
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.withoutEscapingSlashes]
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    @MainActor
    static func export(snapshot: ChatSnapshot, settings: ChatSettings) throws -> URL {
        var used: Set<String> = []
        for conversation in snapshot.conversations {
            for message in conversation.messages where !message.media.isEmpty { used.insert(message.media) }
            if let image = conversation.avatarImage { used.insert(image) }
            if let background = conversation.backgroundImage { used.insert(background) }
        }
        for friend in snapshot.friends { if let image = friend.avatarImage { used.insert(image) } }
        for request in snapshot.requests { if let image = request.avatarImage { used.insert(image) } }
        for moment in snapshot.moments {
            if !moment.media.isEmpty { used.insert(moment.media) }
            if let image = moment.avatarImage { used.insert(image) }
        }
        if let background = settings.defaultBackgroundImage { used.insert(background) }

        var media: [String: String] = [:]
        for name in used {
            let url = MediaStore.url(for: name)
            guard let data = try? Data(contentsOf: url), !data.isEmpty else { continue }
            media[name] = packedData(data, name: name).base64EncodedString()
        }

        let archive = XingJieArchive(snapshot: snapshot,
                                    settings: settings.archiveSettings,
                                    media: media)

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmm"
        let fileName = "星结聊天记录-\(formatter.string(from: Date())).xingjie"
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("星结导出", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(fileName)
        let data = try encoder.encode(archive)
        try data.write(to: url, options: .atomic)
        return url
    }

    static func decode(from url: URL) throws -> ArchivePayload {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }

        guard let data = try? Data(contentsOf: url), !data.isEmpty else { throw ArchiveError.empty }
        guard let archive = try? decoder.decode(XingJieArchive.self, from: data) else {
            throw ArchiveError.badFile
        }

        var media: [String: Data] = [:]
        for (name, base64) in archive.media {
            if let blob = Data(base64Encoded: base64) {
                media[name] = blob
            }
        }
        return ArchivePayload(snapshot: archive.snapshot, settings: archive.settings, media: media)
    }

    static func restoreMedia(_ media: [String: Data]) {
        for (name, data) in media {
            let url = MediaStore.mediaDir.appendingPathComponent(name)
            try? data.write(to: url, options: .atomic)
        }
    }

    /// 图片统一压到最长边 1600、JPEG 0.72，避免备份文件过大；其它文件原样打包
    private static func packedData(_ data: Data, name: String) -> Data {
        let lower = name.lowercased()
        let isImage = lower.hasSuffix(".jpg") || lower.hasSuffix(".jpeg")
            || lower.hasSuffix(".png") || lower.hasSuffix(".heic")
        guard isImage, let image = UIImage(data: data) else { return data }

        let maxSide: CGFloat = 1600
        let size = image.size
        let scale = min(1, maxSide / max(size.width, size.height))
        if scale >= 1, data.count < 900_000 { return data }

        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: target)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return resized.jpegData(compressionQuality: 0.72) ?? data
    }
}

extension ChatSettings {
    var archiveSettings: ArchiveSettings {
        ArchiveSettings(defaultThemeID: defaultThemeID,
                        defaultBackgroundHex: defaultBackgroundHex,
                        defaultBackgroundImage: defaultBackgroundImage,
                        customThemes: customThemes,
                        showAvatar: showAvatar,
                        showTail: showTail)
    }

    func apply(_ settings: ArchiveSettings) {
        defaultThemeID = settings.defaultThemeID
        defaultBackgroundHex = settings.defaultBackgroundHex
        defaultBackgroundImage = settings.defaultBackgroundImage
        showAvatar = settings.showAvatar
        showTail = settings.showTail

        // 内置主题不重新加入，只合并用户自定义的，避免重复
        var merged = customThemes
        for theme in settings.customThemes where !BubbleTheme.builtins.contains(where: { $0.id == theme.id }) {
            if !merged.contains(where: { $0.id == theme.id }) {
                merged.append(theme)
            }
        }
        customThemes = merged
    }
}
