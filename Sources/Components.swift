//
//  Components.swift
//  通用组件：配色、头像、气泡、时间、消息行
//

import SwiftUI
import UIKit

// MARK: - 配色

extension Color {
    static let weChatGreen = Color(red: 0.03, green: 0.76, blue: 0.38)

    static let weChatBackground = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.09, green: 0.09, blue: 0.09, alpha: 1)
            : UIColor(red: 0.93, green: 0.93, blue: 0.93, alpha: 1)
    })

    static let weChatCard = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1)
            : UIColor.white
    })

    static let weChatBar = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1)
            : UIColor(red: 0.97, green: 0.97, blue: 0.97, alpha: 1)
    })

    static let weChatInputField = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.17, green: 0.17, blue: 0.18, alpha: 1)
            : UIColor.white
    })

    static let bubbleMine = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.25, green: 0.47, blue: 0.32, alpha: 1)
            : UIColor(red: 0.58, green: 0.93, blue: 0.41, alpha: 1)
    })

    static let bubbleOther = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.17, green: 0.17, blue: 0.18, alpha: 1)
            : UIColor.white
    })

    static let weChatRowPinned = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.14, green: 0.14, blue: 0.14, alpha: 1)
            : UIColor(red: 0.89, green: 0.89, blue: 0.89, alpha: 1)
    })
}

// MARK: - 头像

enum AvatarPalette {
    static let pairs: [[UIColor]] = [
        [UIColor(red: 0.33, green: 0.72, blue: 0.55, alpha: 1),
         UIColor(red: 0.16, green: 0.55, blue: 0.42, alpha: 1)],
        [UIColor(red: 0.42, green: 0.62, blue: 0.90, alpha: 1),
         UIColor(red: 0.26, green: 0.44, blue: 0.75, alpha: 1)],
        [UIColor(red: 0.94, green: 0.62, blue: 0.40, alpha: 1),
         UIColor(red: 0.85, green: 0.45, blue: 0.28, alpha: 1)],
        [UIColor(red: 0.72, green: 0.55, blue: 0.86, alpha: 1),
         UIColor(red: 0.55, green: 0.36, blue: 0.72, alpha: 1)],
        [UIColor(red: 0.45, green: 0.78, blue: 0.82, alpha: 1),
         UIColor(red: 0.25, green: 0.60, blue: 0.68, alpha: 1)],
        [UIColor(red: 0.94, green: 0.52, blue: 0.58, alpha: 1),
         UIColor(red: 0.82, green: 0.33, blue: 0.44, alpha: 1)],
        [UIColor(red: 0.62, green: 0.62, blue: 0.66, alpha: 1),
         UIColor(red: 0.43, green: 0.43, blue: 0.47, alpha: 1)]
    ]

    static func gradient(for index: Int) -> LinearGradient {
        let pair = pairs[abs(index) % pairs.count]
        return LinearGradient(colors: [Color(uiColor: pair[0]), Color(uiColor: pair[1])],
                              startPoint: .topLeading,
                              endPoint: .bottomTrailing)
    }
}

struct AvatarView: View {
    let name: String
    let index: Int
    var size: CGFloat = 46
    var imageName: String? = nil

    var body: some View {
        ZStack {
            if let imageName, let image = MediaStore.image(named: imageName) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.16, style: .continuous))
            } else {
                RoundedRectangle(cornerRadius: size * 0.16, style: .continuous)
                    .fill(AvatarPalette.gradient(for: index))
                Text(String(name.prefix(1)))
                    .font(.system(size: size * 0.4, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - 气泡形状

struct BubbleShape: Shape {
    let isMine: Bool
    var corner: CGFloat = 15
    var showTail: Bool = true

    private let tailWidth: CGFloat = 8

    func path(in rect: CGRect) -> Path {
        guard showTail else {
            return Path(roundedRect: rect, cornerRadius: corner, style: .continuous)
        }

        let bodyRect: CGRect
        if isMine {
            bodyRect = CGRect(x: rect.minX, y: rect.minY,
                              width: max(rect.width - tailWidth, 1), height: rect.height)
        } else {
            bodyRect = CGRect(x: rect.minX + tailWidth, y: rect.minY,
                              width: max(rect.width - tailWidth, 1), height: rect.height)
        }

        let r = min(corner, min(bodyRect.width, bodyRect.height) / 2)

        // 小尖的竖直活动范围限制在左右两条边的直线段内，矮气泡自动缩小/收起小尖
        let bandTop = bodyRect.minY + r
        let bandBottom = bodyRect.maxY - r
        let tailH = min(CGFloat(11), max(0, bandBottom - bandTop))
        guard tailH > 4 else {
            return Path(roundedRect: rect, cornerRadius: corner, style: .continuous)
        }
        let tailTop = min(max(bodyRect.maxY - 24, bandTop), bandBottom - tailH)
        let k = tailH / 11

        // 1.8：小尖不再是一条独立贴上去的小路径，而是和圆角矩形共用一条连续轮廓，
        // 一笔画完，填充时天然一体，不会再出现小尖和气泡之间脱开的细缝/黑杠。
        var path = Path()
        path.move(to: CGPoint(x: bodyRect.minX + r, y: bodyRect.minY))
        path.addLine(to: CGPoint(x: bodyRect.maxX - r, y: bodyRect.minY))
        path.addQuadCurve(to: CGPoint(x: bodyRect.maxX, y: bodyRect.minY + r),
                          control: CGPoint(x: bodyRect.maxX, y: bodyRect.minY))

        if isMine {
            // 右边往下走，中途伸出小尖
            path.addLine(to: CGPoint(x: bodyRect.maxX, y: tailTop))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: tailTop + 5.5 * k),
                              control: CGPoint(x: bodyRect.maxX + 4, y: tailTop + 1.5 * k))
            path.addQuadCurve(to: CGPoint(x: bodyRect.maxX, y: tailTop + tailH),
                              control: CGPoint(x: bodyRect.maxX + 2.5, y: tailTop + 8 * k))
            path.addLine(to: CGPoint(x: bodyRect.maxX, y: bodyRect.maxY - r))
        } else {
            path.addLine(to: CGPoint(x: bodyRect.maxX, y: bodyRect.maxY - r))
        }

        path.addQuadCurve(to: CGPoint(x: bodyRect.maxX - r, y: bodyRect.maxY),
                          control: CGPoint(x: bodyRect.maxX, y: bodyRect.maxY))
        path.addLine(to: CGPoint(x: bodyRect.minX + r, y: bodyRect.maxY))
        path.addQuadCurve(to: CGPoint(x: bodyRect.minX, y: bodyRect.maxY - r),
                          control: CGPoint(x: bodyRect.minX, y: bodyRect.maxY))

        if isMine {
            path.addLine(to: CGPoint(x: bodyRect.minX, y: bodyRect.minY + r))
        } else {
            // 左边往上走，中途伸出小尖
            path.addLine(to: CGPoint(x: bodyRect.minX, y: tailTop + tailH))
            path.addQuadCurve(to: CGPoint(x: rect.minX, y: tailTop + 5.5 * k),
                              control: CGPoint(x: bodyRect.minX - 2.5, y: tailTop + 8 * k))
            path.addQuadCurve(to: CGPoint(x: bodyRect.minX, y: tailTop),
                              control: CGPoint(x: bodyRect.minX - 4, y: tailTop + 1.5 * k))
            path.addLine(to: CGPoint(x: bodyRect.minX, y: bodyRect.minY + r))
        }

        path.addQuadCurve(to: CGPoint(x: bodyRect.minX + r, y: bodyRect.minY),
                          control: CGPoint(x: bodyRect.minX, y: bodyRect.minY))
        path.closeSubpath()
        return path
    }
}

// MARK: - 时间显示

enum TimeFormat {
    private static let calendar = Calendar.current

    static func list(_ date: Date) -> String {
        if calendar.isDateInToday(date) { return hourMinute(date) }
        if calendar.isDateInYesterday(date) { return "昨天" }
        if daysBetween(date, Date()) < 7 { return weekday(date) }
        return shortDate(date)
    }

    static func separator(_ date: Date) -> String {
        if calendar.isDateInToday(date) { return hourMinute(date) }
        if calendar.isDateInYesterday(date) { return "昨天 " + hourMinute(date) }
        if daysBetween(date, Date()) < 7 { return weekday(date) + " " + hourMinute(date) }
        return "\(calendar.component(.month, from: date))月\(calendar.component(.day, from: date))日 " + hourMinute(date)
    }

    static func full(_ date: Date) -> String {
        separator(date)
    }

    private static func daysBetween(_ date: Date, _ other: Date) -> Int {
        let start = calendar.startOfDay(for: date)
        let end = calendar.startOfDay(for: other)
        return abs(calendar.dateComponents([.day], from: start, to: end).day ?? 0)
    }

    private static func hourMinute(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private static func weekday(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "EEEE"
        return formatter.string(from: date)
    }

    private static func shortDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM/dd"
        return formatter.string(from: date)
    }
}

// MARK: - 未读红点

struct UnreadBadge: View {
    let count: Int

    var body: some View {
        if count > 0 {
            Text(count > 99 ? "99+" : "\(count)")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(Capsule().fill(Color.red))
        }
    }
}

// MARK: - 消息行

struct MessageRow: View {
    let message: Message
    let peerName: String
    let peerIndex: Int
    let isPlaying: Bool
    var theme: BubbleTheme = BubbleTheme.builtins[0]
    var peerImage: String? = nil
    var myImage: String? = nil
    var myAvatarIndex: Int = 6
    var showsAvatar: Bool = true
    var onTapImage: (String) -> Void
    var onTapVoice: (Message) -> Void
    var onLongPress: (Message) -> Void

    var body: some View {
        if message.sender == .system {
            Text(message.text)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 30)
                .padding(.vertical, 8)
        } else {
            HStack(alignment: .top, spacing: 8) {
                if message.isMine {
                    Spacer(minLength: showsAvatar ? 54 : 30)
                } else {
                    if showsAvatar {
                        AvatarView(name: peerName, index: peerIndex, size: 38, imageName: peerImage)
                            .padding(.top, 2)
                    } else {
                        Spacer().frame(width: 4)
                    }
                }

                bubble

                if message.isMine {
                    if showsAvatar {
                        AvatarView(name: "我", index: myAvatarIndex, size: 38, imageName: myImage)
                            .padding(.top, 2)
                    } else {
                        Spacer().frame(width: 4)
                    }
                } else {
                    Spacer(minLength: showsAvatar ? 54 : 30)
                }
            }
        }
    }

    @ViewBuilder
    private var bubble: some View {
        switch message.kind {
        case .image:
            imageBubble
        case .voice:
            voiceBubble
        default:
            textBubble
        }
    }

    private var textBubble: some View {
        Text(message.text)
            .font(.system(size: 16))
            .foregroundStyle(message.isMine ? theme.mineTextColor : theme.otherTextColor)
            .padding(.leading, message.isMine ? 13 : 21)
            .padding(.trailing, message.isMine ? 21 : 13)
            .padding(.vertical, 9)
            .background(
                BubbleShape(isMine: message.isMine,
                            corner: CGFloat(theme.corner),
                            showTail: theme.showTail)
                    .fill(message.isMine ? theme.mineColor : theme.otherColor)
            )
            .onLongPressGesture { onLongPress(message) }
    }

    private var imageBubble: some View {
        Group {
            if let uiImage = MediaStore.image(named: message.media) {
                // 小图（表情包）按原始清晰度显示，不硬拉到 158 放大发糊
                let pixels = min(uiImage.size.width * uiImage.scale,
                                 uiImage.size.height * uiImage.scale)
                let side = min(158, max(72, pixels / UIScreen.main.scale))
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: side, height: side)
                    .clipped()
            } else {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.gray.opacity(0.2))
                    .frame(width: 158, height: 158)
                    .overlay(
                        Image(systemName: "photo")
                            .font(.system(size: 26))
                            .foregroundStyle(.secondary)
                    )
            }
        }
        .cornerRadius(8)
        .onTapGesture { onTapImage(message.media) }
        .onLongPressGesture { onLongPress(message) }
    }

    private var voiceBubble: some View {
        HStack(spacing: 8) {
            Image(systemName: isPlaying ? "waveform" : "play.circle.fill")
                .font(.system(size: 18))
                .foregroundStyle(isPlaying ? Color.weChatGreen : (message.isMine ? theme.mineTextColor.opacity(0.75) : theme.otherTextColor.opacity(0.6)))

            HStack(spacing: 2) {
                ForEach(0..<6, id: \.self) { index in
                    Capsule()
                        .fill((message.isMine ? theme.mineTextColor : theme.otherTextColor).opacity(0.35))
                        .frame(width: 2, height: CGFloat([8, 15, 10, 17, 9, 13][index]))
                }
            }

            Text("\(Int(message.duration.rounded()))″")
                .font(.system(size: 13))
                .foregroundStyle(message.isMine ? theme.mineTextColor.opacity(0.75) : theme.otherTextColor.opacity(0.7))
                .frame(minWidth: 20, alignment: .trailing)
        }
        .padding(.leading, message.isMine ? 13 : 20)
        .padding(.trailing, message.isMine ? 20 : 13)
        .padding(.vertical, 10)
        .background(
            BubbleShape(isMine: message.isMine,
                        corner: CGFloat(theme.corner),
                        showTail: theme.showTail)
                .fill(message.isMine ? theme.mineColor : theme.otherColor)
        )
        .onTapGesture { onTapVoice(message) }
        .onLongPressGesture { onLongPress(message) }
    }
}

// MARK: - 设置类行的图标与行

struct SettingsIcon: View {
    let color: Color
    let icon: String

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(color)
            Image(systemName: icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white)
        }
        .frame(width: 30, height: 30)
    }
}
