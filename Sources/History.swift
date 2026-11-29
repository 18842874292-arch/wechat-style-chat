//
//  History.swift
//  聊天记录：真内容、能筛选、能打开图片，不是空壳
//

import SwiftUI
import UIKit

enum HistoryFilter: String, CaseIterable, Identifiable {
    case all = "全部"
    case image = "图片"
    case voice = "语音"
    case link = "链接"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .all: return "list.bullet"
        case .image: return "photo"
        case .voice: return "waveform"
        case .link: return "link"
        }
    }
}

struct ChatHistoryView: View {
    let conversationID: UUID

    @EnvironmentObject private var store: ChatStore

    @State private var query = ""
    @State private var filter: HistoryFilter = .all
    @State private var viewerImage: UIImage?
    @State private var showViewer = false

    private var conversation: Conversation? {
        store.conversation(id: conversationID)
    }

    private var messages: [Message] {
        (conversation?.messages ?? []).reversed()
    }

    private var filtered: [Message] {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return messages.filter { message in
            guard message.sender != .system else { return filter == .all && keyword.isEmpty }

            switch filter {
            case .image where message.kind != .image: return false
            case .voice where message.kind != .voice: return false
            case .link where !message.text.contains("http"): return false
            default: break
            }

            if keyword.isEmpty { return true }
            if message.kind == .text { return message.text.localizedCaseInsensitiveContains(keyword) }
            if message.kind == .image { return filter == .image || "图片".contains(keyword) }
            if message.kind == .voice { return filter == .voice || "语音".contains(keyword) }
            return false
        }
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    stat(title: "消息", value: allMessages.count)
                    stat(title: "图片", value: imageCount)
                    stat(title: "语音", value: voiceCount)
                    stat(title: "链接", value: linkCount)
                }
                .listRowBackground(Color.weChatCard)

                Picker("筛选", selection: $filter) {
                    ForEach(HistoryFilter.allCases) { item in
                        Label(item.rawValue, systemImage: item.icon).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.weChatCard)
            } header: {
                Text("按类型筛选")
            }

            if filtered.isEmpty {
                Text("这一类还没有记录")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 30)
                    .listRowBackground(Color.weChatCard)
            } else {
                Section {
                    ForEach(filtered) { message in
                        historyRow(message)
                            .listRowBackground(Color.weChatCard)
                    }
                } header: {
                    Text("\(filter.rawValue) · \(filtered.count) 条")
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "搜聊天记录里的文字")
        .navigationTitle("聊天记录")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showViewer) {
            ImageViewer(image: viewerImage)
        }
    }

    private var allMessages: [Message] {
        (conversation?.messages ?? []).filter { $0.sender != .system }
    }
    private var imageCount: Int { allMessages.filter { $0.kind == .image }.count }
    private var voiceCount: Int { allMessages.filter { $0.kind == .voice }.count }
    private var linkCount: Int { allMessages.filter { $0.kind == .text && $0.text.contains("http") }.count }

    private func stat(title: String, value: Int) -> some View {
        VStack(spacing: 3) {
            Text("\(value)")
                .font(.system(size: 17, weight: .semibold))
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func historyRow(_ message: Message) -> some View {
        HStack(alignment: .top, spacing: 10) {
            if message.kind == .image, let image = MediaStore.image(named: message.media) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 54, height: 54)
                    .clipped()
                    .cornerRadius(5)
                    .onTapGesture {
                        viewerImage = image
                        showViewer = true
                    }
            } else {
                Image(systemName: icon(for: message))
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(Color.weChatBackground))
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(summary(for: message))
                    .font(.system(size: 14))
                    .lineLimit(message.kind == .text ? 3 : 1)
                HStack(spacing: 6) {
                    Text(message.isMine ? "我" : (conversation?.title ?? "对方"))
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                    Text(TimeFormat.full(message.time))
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer()
        }
        .padding(.vertical, 2)
    }

    private func icon(for message: Message) -> String {
        switch message.kind {
        case .image: return "photo"
        case .voice: return "waveform"
        default: return message.text.contains("http") ? "link" : "text.bubble"
        }
    }

    private func summary(for message: Message) -> String {
        switch message.kind {
        case .image: return "[图片]"
        case .voice: return "[语音] \(Int(message.duration.rounded()))″"
        default: return message.text.isEmpty ? "[空消息]" : message.text
        }
    }
}
