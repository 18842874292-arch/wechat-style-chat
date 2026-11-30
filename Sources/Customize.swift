//
//  Customize.swift
//  自定义中心：我的资料、对方资料、聊天背景、气泡皮肤、聊天记录备份
//

import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - 自定义入口

struct CustomizeView: View {
    @EnvironmentObject private var store: ChatStore
    @EnvironmentObject private var chat: ChatSettings

    var body: some View {
        List {
            Section {
                NavigationLink {
                    ProfileEditView()
                } label: {
                    HStack(spacing: 12) {
                        AvatarView(name: store.me.name, index: store.me.avatarIndex, size: 40, imageName: store.me.avatarImage)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("我的资料")
                            Text("头像、名字、个性签名")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .listRowBackground(Color.weChatCard)

                NavigationLink {
                    PeerProfilePickerView()
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(color: .pink, icon: "person.crop.circle.badge.pencil")
                        VStack(alignment: .leading, spacing: 3) {
                            Text("对方资料")
                            Text("给小鱼或好友换头像、改昵称和签名")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .listRowBackground(Color.weChatCard)
            } header: {
                Text("资料")
            } footer: {
                Text("这个 App 只有你一个人在用，所以「对方」的头像和签名也由你来定，改完聊天列表和通讯录会一起变。")
            }

            Section {
                NavigationLink {
                    ChatBackgroundSettingsView(conversationID: nil)
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(color: .blue, icon: "photo.fill")
                        VStack(alignment: .leading, spacing: 3) {
                            Text("默认聊天背景")
                            Text("所有会话默认用这张底色/图片")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .listRowBackground(Color.weChatCard)

                NavigationLink {
                    BubbleThemeListView()
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(color: .purple, icon: "bubble.left.and.bubble.right.fill")
                        VStack(alignment: .leading, spacing: 3) {
                            Text("聊天气泡皮肤")
                            Text("\(chat.allThemes.count) 套可用，支持导入主题文件")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .listRowBackground(Color.weChatCard)

                HStack(spacing: 12) {
                    SettingsIcon(color: .gray, icon: "person.crop.square")
                    Toggle("显示头像", isOn: $chat.showAvatar)
                }
                .listRowBackground(Color.weChatCard)

                HStack(spacing: 12) {
                    SettingsIcon(color: .teal, icon: "tail")
                    Toggle("气泡小尖角", isOn: $chat.showTail)
                }
                .listRowBackground(Color.weChatCard)
            } header: {
                Text("聊天外观")
            }

            Section {
                NavigationLink {
                    BackupView()
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(color: .orange, icon: "externaldrive.fill")
                        VStack(alignment: .leading, spacing: 3) {
                            Text("聊天记录备份与恢复")
                            Text("导出 .xingjie，换设备也能导回来")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .listRowBackground(Color.weChatCard)
            } header: {
                Text("数据")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .navigationTitle("自定义")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 对方资料

struct PeerProfilePickerView: View {
    @EnvironmentObject private var store: ChatStore

    private var editable: [Conversation] {
        store.sortedConversations.filter { !$0.isGroup }
    }

    var body: some View {
        List {
            Section {
                ForEach(editable) { conversation in
                    NavigationLink {
                        PeerProfileEditView(conversationID: conversation.id)
                    } label: {
                        HStack(spacing: 12) {
                            AvatarView(name: conversation.title,
                                       index: conversation.avatarIndex,
                                       size: 42,
                                       imageName: conversation.avatarImage)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(conversation.title)
                                if let signature = conversation.signature, !signature.isEmpty {
                                    Text(signature)
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                } else {
                                    Text(conversation.friendWeChatID == ChatStore.aiWeChatID ? "由 AstrBot 驱动" : "还没写签名")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .listRowBackground(Color.weChatCard)
                }
            } header: {
                Text("选择要修改的聊天对象")
            } footer: {
                Text("包含「小鱼」和所有单聊好友。群聊不支持单独改某个人。")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .navigationTitle("对方资料")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PeerProfileEditView: View {
    let conversationID: UUID

    @EnvironmentObject private var store: ChatStore
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var signature = ""
    @State private var pickedImage: UIImage?
    @State private var showPicker = false
    @State private var loaded = false

    private var conversation: Conversation? {
        store.conversation(id: conversationID)
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: 10) {
                    AvatarView(name: title.isEmpty ? "对" : title,
                               index: conversation?.avatarIndex ?? 0,
                               size: 76,
                               imageName: pickedImage == nil ? conversation?.avatarImage : nil)
                        .overlay {
                            if let pickedImage {
                                Image(uiImage: pickedImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 76, height: 76)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    Button("从相册换头像") { showPicker = true }
                        .font(.system(size: 13))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .listRowBackground(Color.weChatBackground)
                .listRowSeparator(.hidden)
            }

            Section {
                HStack {
                    Text("昵称")
                    Spacer()
                    TextField("昵称", text: $title)
                        .multilineTextAlignment(.trailing)
                }
                .listRowBackground(Color.weChatCard)

                HStack {
                    Text("星结号")
                    Spacer()
                    Text(conversation?.friendWeChatID.isEmpty == false
                         ? (conversation?.friendWeChatID ?? "")
                         : "未分配")
                        .foregroundStyle(.secondary)
                        .font(.system(size: 13))
                }
                .listRowBackground(Color.weChatCard)

                VStack(alignment: .leading, spacing: 6) {
                    Text("个人签名")
                    TextField("写一句这个人的签名", text: $signature, axis: .vertical)
                        .font(.system(size: 14))
                }
                .padding(.vertical, 4)
                .listRowBackground(Color.weChatCard)
            } header: {
                Text("资料")
            } footer: {
                Text("这是「你替对方」设置的信息，只影响你这台设备上的显示；小鱼的回复内容仍然来自 AstrBot。")
            }

            Section {
                Button("保存") { save() }
                    .fontWeight(.medium)
                Button("恢复默认头像") {
                    pickedImage = nil
                    store.updatePeer(id: conversationID,
                                     title: title,
                                     signature: signature,
                                     avatarImage: nil,
                                     useNewAvatar: true)
                }
                .foregroundStyle(.secondary)
            }
            .listRowBackground(Color.weChatCard)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .navigationTitle("对方资料")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !loaded, let conversation else { return }
            title = conversation.title
            signature = conversation.signature ?? ""
            loaded = true
        }
        .sheet(isPresented: $showPicker) {
            PhotoPickerView { payloads in
                pickedImage = payloads.first.flatMap { UIImage(data: $0) }
                showPicker = false
            }
        }
    }

    private func save() {
        var avatarName: String? = nil
        var useNew = false
        if let pickedImage {
            avatarName = MediaStore.save(pickedImage)
            useNew = true
        }
        store.updatePeer(id: conversationID,
                         title: title,
                         signature: signature,
                         avatarImage: avatarName,
                         useNewAvatar: useNew)
        dismiss()
    }
}

// MARK: - 聊天背景

struct ChatBackgroundSettingsView: View {
    /// nil 表示全局默认背景，非 nil 表示只改这个会话
    let conversationID: UUID?

    @EnvironmentObject private var store: ChatStore
    @EnvironmentObject private var chat: ChatSettings

    @State private var showPicker = false

    private var conversation: Conversation? {
        guard let conversationID else { return nil }
        return store.conversation(id: conversationID)
    }

    private var currentImage: String? {
        if let conversation { return conversation.backgroundImage }
        return chat.defaultBackgroundImage
    }

    private var currentHex: String? {
        if let conversation { return conversation.backgroundHex }
        return chat.defaultBackgroundHex
    }

    private let columns = [GridItem(.adaptive(minimum: 92), spacing: 10)]

    var body: some View {
        List {
            Section {
                ZStack {
                    if let currentImage, let image = MediaStore.image(named: currentImage) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                    } else if let hex = currentHex, let ui = HexColor.uiColor(hex) {
                        Color(uiColor: ui)
                    } else {
                        Color.weChatBackground
                    }
                }
                .frame(height: 180)
                .clipped()
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            } header: {
                Text("预览")
            }

            Section {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(BackgroundPreset.presets) { preset in
                        Button {
                            apply(hex: preset.hex, image: nil)
                        } label: {
                            VStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(HexColor.color(preset.hex))
                                    .frame(height: 56)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .stroke(currentHex == preset.hex && currentImage == nil
                                                    ? Color.weChatGreen : Color.black.opacity(0.08),
                                                    lineWidth: currentHex == preset.hex && currentImage == nil ? 2 : 1)
                                    )
                                Text(preset.name)
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
                .listRowBackground(Color.weChatCard)
            } header: {
                Text("纯色背景")
            }

            Section {
                Button {
                    showPicker = true
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(color: .blue, icon: "photo")
                        Text("从相册选一张图")
                    }
                }
                .listRowBackground(Color.weChatCard)

                if currentImage != nil {
                    Button("去掉这张图，回到纯色") {
                        apply(hex: chat.defaultBackgroundHex, image: nil)
                    }
                    .foregroundStyle(.secondary)
                    .listRowBackground(Color.weChatCard)
                }
            } header: {
                Text("图片背景")
            } footer: {
                Text(conversationID == nil
                     ? "这里设的是所有会话的默认背景；想只改某个会话，去聊天页右上角「…」→ 聊天背景。"
                     : "只改当前这个会话的背景，其他会话不受影响。")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .navigationTitle(conversationID == nil ? "默认聊天背景" : "聊天背景")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPicker) {
            PhotoPickerView { payloads in
                guard let data = payloads.first else { showPicker = false; return }
                let name = MediaStore.saveData(data)
                apply(hex: nil, image: name)
                showPicker = false
            }
        }
    }

    private func apply(hex: String?, image: String?) {
        if let conversationID {
            store.setBackground(id: conversationID, hex: hex, image: image)
        } else {
            chat.defaultBackgroundHex = hex ?? "#EDEDED"
            chat.defaultBackgroundImage = image
        }
    }
}

// MARK: - 气泡皮肤

struct BubbleThemeListView: View {
    @EnvironmentObject private var chat: ChatSettings

    @State private var showImporter = false
    @State private var shareURL: URL?
    @State private var showShare = false
    @State private var message = ""
    @State private var showAlert = false

    var body: some View {
        List {
            Section {
                ForEach(chat.allThemes) { theme in
                    Button {
                        chat.defaultThemeID = theme.id
                    } label: {
                        HStack(spacing: 12) {
                            themePreview(theme)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(theme.name)
                                    .foregroundStyle(.primary)
                                Text(theme.builtin ? "内置" : "导入的主题")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if chat.defaultThemeID == theme.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(Color.weChatGreen)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Color.weChatCard)
                    .swipeActions(edge: .trailing) {
                        if !theme.builtin {
                            Button(role: .destructive) {
                                chat.remove(theme)
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                        Button {
                            shareURL = chat.export(theme)
                            showShare = true
                        } label: {
                            Label("导出", systemImage: "square.and.arrow.up")
                        }
                        .tint(.blue)
                    }
                }
            } header: {
                Text("选择气泡")
            } footer: {
                Text("点一下就是全局默认皮肤；如果只想某个会话用别的皮肤，去聊天页「…」→ 聊天气泡。")
            }

            Section {
                Button {
                    showImporter = true
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(color: .green, icon: "square.and.arrow.down")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("导入主题文件（.json）")
                            Text("改颜色值和圆角就能做自己的皮肤")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .foregroundStyle(.primary)
                .listRowBackground(Color.weChatCard)

                Button {
                    shareURL = chat.exportTemplate()
                    showShare = true
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(color: .blue, icon: "doc.text")
                        Text("导出一份主题模板")
                    }
                }
                .foregroundStyle(.primary)
                .listRowBackground(Color.weChatCard)
            } header: {
                Text("主题文件")
            } footer: {
                Text("""
                文件长这样（用记事本就能改）：
                {"name":"我的气泡","mineBubble":"#95EC69","otherBubble":"#FFFFFF","cornerRadius":15,"showTail":true,"background":"#EDEDED"}
                mineBubble 是自己这边气泡的颜色，otherBubble 是对方气泡颜色，都支持 #RRGGBB 或 #RGB。
                """)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .navigationTitle("聊天气泡")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $showImporter,
                      allowedContentTypes: [.json, .data],
                      allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                do {
                    let theme = try chat.importTheme(from: url)
                    chat.defaultThemeID = theme.id
                    message = "已导入「\(theme.name)」并应用"
                } catch {
                    message = "导入失败：\(error.localizedDescription)"
                }
                showAlert = true
            case .failure(let error):
                message = "没选到文件：\(error.localizedDescription)"
                showAlert = true
            }
        }
        .alert(message, isPresented: $showAlert) {
            Button("好", role: .cancel) {}
        }
        .sheet(isPresented: $showShare) {
            if let shareURL {
                ShareSheet(items: [shareURL])
            }
        }
    }

    private func themePreview(_ theme: BubbleTheme) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("在吗")
                .font(.system(size: 10))
                .foregroundStyle(theme.otherTextColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    BubbleShape(isMine: false, corner: CGFloat(theme.corner), showTail: theme.showTail)
                        .fill(theme.otherColor)
                )
            Text("在的")
                .font(.system(size: 10))
                .foregroundStyle(theme.mineTextColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    BubbleShape(isMine: true, corner: CGFloat(theme.corner), showTail: theme.showTail)
                        .fill(theme.mineColor)
                )
        }
        .frame(width: 78)
    }
}

// MARK: - 聊天记录备份

struct BackupView: View {
    @EnvironmentObject private var store: ChatStore
    @EnvironmentObject private var chat: ChatSettings

    @State private var showImporter = false
    @State private var showShare = false
    @State private var shareURL: URL?
    @State private var pending: ArchivePayload?
    @State private var showRestoreConfirm = false
    @State private var message = ""
    @State private var showAlert = false
    @State private var working = false

    private var messageCount: Int {
        store.conversations.reduce(0) { $0 + $1.messages.count }
    }
    private var imageCount: Int {
        store.conversations.reduce(0) { total, conversation in
            total + conversation.messages.filter { $0.kind == .image }.count
        }
    }
    private var voiceCount: Int {
        store.conversations.reduce(0) { total, conversation in
            total + conversation.messages.filter { $0.kind == .voice }.count
        }
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    stat("会话", "\(store.conversations.count)")
                    stat("消息", "\(messageCount)")
                    stat("图片", "\(imageCount)")
                    stat("语音", "\(voiceCount)")
                }
                .listRowBackground(Color.weChatCard)

                HStack {
                    Text("媒体占用")
                    Spacer()
                    Text(MediaStore.sizeText())
                        .foregroundStyle(.secondary)
                }
                .listRowBackground(Color.weChatCard)
            } header: {
                Text("当前数据")
            }

            Section {
                Button {
                    exportArchive()
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(color: .orange, icon: "square.and.arrow.up")
                        VStack(alignment: .leading, spacing: 2) {
                            Text(working ? "正在打包…" : "导出备份文件")
                            Text("生成一个 .xingjie，图片和语音都装在里面")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .foregroundStyle(.primary)
                .disabled(working)
                .listRowBackground(Color.weChatCard)

                Button {
                    showImporter = true
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(color: .green, icon: "square.and.arrow.down")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("从备份文件恢复")
                            Text("换手机后选回那个 .xingjie 就能接着聊")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .foregroundStyle(.primary)
                .listRowBackground(Color.weChatCard)
            } header: {
                Text("跨设备搬家")
            } footer: {
                Text("导出后可以存到「文件」、发给自己的另一台设备，或者隔空投送。恢复会覆盖这台设备现有的聊天数据，所以先导出一次备份更稳妥。")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .navigationTitle("聊天记录备份")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $showImporter,
                      allowedContentTypes: [.json, .data],
                      allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                do {
                    pending = try ArchiveService.decode(from: url)
                    showRestoreConfirm = true
                } catch {
                    message = "打不开这个备份：\(error.localizedDescription)"
                    showAlert = true
                }
            case .failure(let error):
                message = "没选到文件：\(error.localizedDescription)"
                showAlert = true
            }
        }
        .confirmationDialog("恢复会覆盖这台设备现在的聊天记录、好友和朋友圈，确定吗？",
                            isPresented: $showRestoreConfirm, titleVisibility: .visible) {
            Button("覆盖恢复", role: .destructive) { restore() }
            Button("取消", role: .cancel) { pending = nil }
        }
        .sheet(isPresented: $showShare) {
            if let shareURL {
                ShareSheet(items: [shareURL])
            }
        }
        .alert(message, isPresented: $showAlert) {
            Button("好", role: .cancel) {}
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 3) {
            Text(value).font(.system(size: 17, weight: .semibold))
            Text(title).font(.system(size: 11)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func exportArchive() {
        working = true
        Task {
            do {
                let url = try ArchiveService.export(snapshot: store.exportSnapshot(), settings: chat)
                shareURL = url
                showShare = true
            } catch {
                message = "导出失败：\(error.localizedDescription)"
                showAlert = true
            }
            working = false
        }
    }

    private func restore() {
        guard let payload = pending else { return }
        ArchiveService.restoreMedia(payload.media)
        chat.apply(payload.settings)
        store.applySnapshot(payload.snapshot)
        pending = nil
        message = "已恢复：\(payload.snapshot.conversations.count) 个会话、\(payload.snapshot.conversations.reduce(0) { $0 + $1.messages.count }) 条消息"
        showAlert = true
    }
}

// MARK: - 系统分享面板

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - 单个会话的气泡皮肤

struct ConversationBubbleThemeView: View {
    let conversationID: UUID

    @EnvironmentObject private var store: ChatStore
    @EnvironmentObject private var chat: ChatSettings

    private var conversation: Conversation? {
        store.conversation(id: conversationID)
    }

    var body: some View {
        List {
            Section {
                Button {
                    store.setBubbleTheme(id: conversationID, themeID: nil)
                } label: {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(Color.weChatGreen)
                            .frame(width: 10, height: 10)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("跟随全局")
                                .foregroundStyle(.primary)
                            Text("现在全局是「\(chat.theme(id: chat.defaultThemeID).name)」")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if conversation?.bubbleThemeID == nil {
                            Image(systemName: "checkmark")
                                .foregroundStyle(Color.weChatGreen)
                        }
                    }
                }
                .listRowBackground(Color.weChatCard)

                ForEach(chat.allThemes) { theme in
                    Button {
                        store.setBubbleTheme(id: conversationID, themeID: theme.id)
                    } label: {
                        HStack(spacing: 10) {
                            Circle()
                                .fill(theme.mineColor)
                                .frame(width: 14, height: 14)
                                .overlay(Circle().stroke(Color.black.opacity(0.12), lineWidth: 1))
                            Text(theme.name)
                                .foregroundStyle(.primary)
                            Spacer()
                            if conversation?.bubbleThemeID == theme.id {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.weChatGreen)
                            }
                        }
                    }
                    .listRowBackground(Color.weChatCard)
                }
            } header: {
                Text("只在这个会话里生效")
            } footer: {
                Text("想让所有会话统一用某套皮肤，去「自定义 → 聊天气泡皮肤」里点选。")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .navigationTitle("聊天气泡")
        .navigationBarTitleDisplayMode(.inline)
    }
}
