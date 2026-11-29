//
//  Theme.swift
//  气泡主题、聊天背景、自定义设置（气泡皮肤 / 背景 / 配色）
//

import SwiftUI
import UIKit

// MARK: - 颜色与十六进制互转

enum HexColor {
    static func uiColor(_ hex: String) -> UIColor? {
        var text = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        text = text.replacingOccurrences(of: "#", with: "")
        if text.count == 3 {
            text = text.map { String($0) + String($0) }.joined()
        }
        guard text.count == 6, let value = UInt64(text, radix: 16) else { return nil }
        return UIColor(red: CGFloat((value >> 16) & 0xFF) / 255.0,
                       green: CGFloat((value >> 8) & 0xFF) / 255.0,
                       blue: CGFloat(value & 0xFF) / 255.0,
                       alpha: 1)
    }

    static func color(_ hex: String, fallback: Color = .white) -> Color {
        guard let ui = uiColor(hex) else { return fallback }
        return Color(uiColor: ui)
    }
}

// MARK: - 气泡主题

struct BubbleTheme: Codable, Identifiable, Equatable, Hashable {
    var id: String = UUID().uuidString
    var name: String = "自定义"
    var mine: String = "#95EC69"
    var other: String = "#FFFFFF"
    var mineText: String = "#1A1A1A"
    var otherText: String = "#1A1A1A"
    var corner: Double = 15
    var showTail: Bool = true
    var background: String? = nil
    var builtin: Bool = false

    var mineColor: Color { HexColor.color(mine) }
    var otherColor: Color { HexColor.color(other) }
    var mineTextColor: Color { HexColor.color(mineText) }
    var otherTextColor: Color { HexColor.color(otherText) }

    static let builtins: [BubbleTheme] = [
        BubbleTheme(id: "classic", name: "经典绿", mine: "#95EC69", other: "#FFFFFF",
                    mineText: "#141414", otherText: "#141414", corner: 15, showTail: true, builtin: true),
        BubbleTheme(id: "qqblue", name: "QQ 蓝", mine: "#0099FF", other: "#FFFFFF",
                    mineText: "#FFFFFF", otherText: "#262626", corner: 14, showTail: true, builtin: true),
        BubbleTheme(id: "ink", name: "墨夜", mine: "#3A3A3C", other: "#2C2C2E",
                    mineText: "#F7F7F7", otherText: "#EDEDED", corner: 16, showTail: true, builtin: true),
        BubbleTheme(id: "peach", name: "蜜桃", mine: "#FFC2D1", other: "#FFF1F4",
                    mineText: "#3E2229", otherText: "#3E2229", corner: 18, showTail: true, builtin: true),
        BubbleTheme(id: "mint", name: "青柠", mine: "#CFF3D8", other: "#FBFBFB",
                    mineText: "#153B23", otherText: "#1F1F1F", corner: 12, showTail: true, builtin: true),
        BubbleTheme(id: "mono", name: "极简方块", mine: "#EDEDED", other: "#F6F6F6",
                    mineText: "#111111", otherText: "#111111", corner: 4, showTail: false, builtin: true),
        BubbleTheme(id: "paper", name: "信纸", mine: "#E8E2D3", other: "#FFFDF6",
                    mineText: "#3B3427", otherText: "#3B3427", corner: 6, showTail: false,
                    background: "#F4F0E4", builtin: true)
    ]

    func copied(newID: Bool = true, fileName: String? = nil) -> BubbleTheme {
        var theme = self
        if newID { theme.id = UUID().uuidString }
        theme.builtin = false
        return theme
    }
}

// MARK: - 主题导入文件格式（.json / .xingjieTheme）

struct ThemeFile: Codable {
    var name: String?
    var mine: String?
    var other: String?
    var mineBubble: String?
    var otherBubble: String?
    var mineText: String?
    var otherText: String?
    var corner: Double?
    var cornerRadius: Double?
    var showTail: Bool?
    var background: String?

    func toTheme() -> BubbleTheme {
        BubbleTheme(name: (name?.isEmpty == false ? name! : "导入的主题"),
                    mine: mineBubble ?? mine ?? "#95EC69",
                    other: otherBubble ?? other ?? "#FFFFFF",
                    mineText: mineText ?? "#141414",
                    otherText: otherText ?? "#141414",
                    corner: cornerRadius ?? corner ?? 15,
                    showTail: showTail ?? true,
                    background: background,
                    builtin: false)
    }
}

// MARK: - 聊天显示设置

@MainActor
final class ChatSettings: ObservableObject {
    @Published var defaultThemeID: String = "classic" { didSet { persist() } }
    @Published var defaultBackgroundHex: String = "#EDEDED" { didSet { persist() } }
    @Published var defaultBackgroundImage: String? = nil { didSet { persist() } }
    @Published var customThemes: [BubbleTheme] = [] { didSet { persist() } }
    @Published var showAvatar: Bool = true { didSet { persist() } }
    @Published var showTail: Bool = true { didSet { persist() } }

    private static let key = "chat.settings.v2"

    private struct Snapshot: Codable {
        var defaultThemeID: String
        var defaultBackgroundHex: String
        var defaultBackgroundImage: String?
        var customThemes: [BubbleTheme]
        var showAvatar: Bool
        var showTail: Bool
    }

    init() {
        guard let data = UserDefaults.standard.data(forKey: Self.key),
              let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        defaultThemeID = snap.defaultThemeID
        defaultBackgroundHex = snap.defaultBackgroundHex
        defaultBackgroundImage = snap.defaultBackgroundImage
        customThemes = snap.customThemes
        showAvatar = snap.showAvatar
        showTail = snap.showTail
    }

    private func persist() {
        let snap = Snapshot(defaultThemeID: defaultThemeID,
                           defaultBackgroundHex: defaultBackgroundHex,
                           defaultBackgroundImage: defaultBackgroundImage,
                           customThemes: customThemes,
                           showAvatar: showAvatar,
                           showTail: showTail)
        if let data = try? JSONEncoder().encode(snap) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }

    var allThemes: [BubbleTheme] { BubbleTheme.builtins + customThemes }

    func theme(id: String?) -> BubbleTheme {
        let target = id ?? defaultThemeID
        return allThemes.first { $0.id == target } ?? BubbleTheme.builtins[0]
    }

    func theme(for conversation: Conversation) -> BubbleTheme {
        var theme = theme(id: conversation.bubbleThemeID)
        if !showTail { theme.showTail = false }
        return theme
    }

    func add(_ theme: BubbleTheme) {
        var item = theme
        if item.id.isEmpty { item.id = UUID().uuidString }
        item.builtin = false
        customThemes.append(item)
        persist()
    }

    func remove(_ theme: BubbleTheme) {
        guard !theme.builtin else { return }
        customThemes.removeAll { $0.id == theme.id }
        if defaultThemeID == theme.id { defaultThemeID = "classic" }
    }

    // MARK: 导入 / 导出

    enum ThemeError: LocalizedError {
        case badJSON

        var errorDescription: String? {
            switch self {
            case .badJSON: return "这个文件不是有效的星结气泡主题文件"
            }
        }
    }

    func importTheme(data: Data) throws -> BubbleTheme {
        // 允许用户手写成 { "name": ..., "mineBubble": ... } 或数组
        if let single = try? JSONDecoder().decode(ThemeFile.self, from: data) {
            let theme = single.toTheme()
            add(theme)
            return theme
        }
        if let array = try? JSONDecoder().decode([ThemeFile].self, from: data), let first = array.first {
            let theme = first.toTheme()
            add(theme)
            return theme
        }
        throw ThemeError.badJSON
    }

    func importTheme(from url: URL) throws -> BubbleTheme {
        let data = try Data(contentsOf: url)
        return try importTheme(data: data)
    }

    /// 生成一个能被星结识别的主题模板（可直接拿记事本改颜色）
    func exportTemplate() -> URL {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMdd-HHmm"
        let name = "星结气泡主题模板-\(formatter.string(from: Date())).json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        let json = """
        {
          "name": "我的气泡",
          "mineBubble": "#95EC69",
          "otherBubble": "#FFFFFF",
          "mineText": "#141414",
          "otherText": "#141414",
          "cornerRadius": 15,
          "showTail": true,
          "background": "#EDEDED"
        }
        """
        try? json.data(using: .utf8)?.write(to: url, options: .atomic)
        return url
    }

    func export(_ theme: BubbleTheme) -> URL {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMdd-HHmm"
        let safeName = theme.name.replacingOccurrences(of: "/", with: "_")
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("星结主题-\(safeName)-\(formatter.string(from: Date())).json")
        let body = ThemeFile(name: theme.name,
                             mine: theme.mine,
                             other: theme.other,
                             mineText: theme.mineText,
                             otherText: theme.otherText,
                             corner: theme.corner,
                             showTail: theme.showTail,
                             background: theme.background)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        if let data = try? encoder.encode(body) {
            try? data.write(to: url, options: .atomic)
        }
        return url
    }
}

// MARK: - 聊天背景

struct ChatBackgroundView: View {
    let imageName: String?
    let hex: String?

    var body: some View {
        ZStack {
            if let imageName, let image = MediaStore.image(named: imageName) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .clipped()
            } else if let hex, let ui = HexColor.uiColor(hex) {
                Color(uiColor: ui)
            } else {
                Color.weChatBackground
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - 背景预设

struct BackgroundPreset: Identifiable, Hashable {
    var id: String { hex }
    let name: String
    let hex: String

    static let presets: [BackgroundPreset] = [
        BackgroundPreset(name: "浅灰（默认）", hex: "#EDEDED"),
        BackgroundPreset(name: "米白", hex: "#F7F3EA"),
        BackgroundPreset(name: "雾蓝", hex: "#DCE7F2"),
        BackgroundPreset(name: "浅绿", hex: "#E3F1E5"),
        BackgroundPreset(name: "粉雾", hex: "#F6E4E9"),
        BackgroundPreset(name: "暖夜", hex: "#2B2B2E"),
        BackgroundPreset(name: "深墨", hex: "#151517"),
        BackgroundPreset(name: "海盐", hex: "#DDEFF3")
    ]
}
