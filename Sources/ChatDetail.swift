//
//  ChatDetail.swift
//  聊天详情页：文字、图片（相册/拍照）、语音、更多操作
//

import SwiftUI
import UIKit

struct ChatDetailView: View {
    let conversationID: UUID

    @EnvironmentObject private var store: ChatStore
    @EnvironmentObject private var photoLibrary: PhotoLibraryService
    @EnvironmentObject private var audio: AudioService
    @EnvironmentObject private var ai: AstrBotService
    @EnvironmentObject private var chat: ChatSettings
    @Environment(\.dismiss) private var dismiss

    @State private var draft = ""
    @State private var showAttachment = false
    @State private var showPhotoPicker = false
    @State private var showCamera = false
    @State private var showInfo = false
    @State private var showVoiceDenied = false
    @State private var recordedDuration: Double = 0
    @State private var viewerImage: UIImage?
    @State private var showViewer = false
    @State private var selectedMessage: Message?
    @State private var showMessageActions = false
    @State private var voiceTouchActive = false
    @State private var showAIOnlyHint = false

    @FocusState private var inputFocused: Bool

    private var conversation: Conversation? {
        store.conversation(id: conversationID)
    }

    var body: some View {
        Group {
            if let conversation {
                content(conversation)
            } else {
                Text("会话不存在")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.weChatBackground)
            }
        }
    }

    @ViewBuilder
    private func content(_ conversation: Conversation) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(conversation.messages) { message in
                        VStack(spacing: 12) {
                            if shouldShowTime(for: message, in: conversation) {
                                Text(TimeFormat.separator(message.time))
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                                    .padding(.vertical, 2)
                            }

                            MessageRow(message: message,
                                       peerName: conversation.title,
                                       peerIndex: conversation.avatarIndex,
                                       isPlaying: audio.playingID == message.id,
                                       theme: chat.theme(for: conversation),
                                       peerImage: conversation.avatarImage,
                                       myImage: store.me.avatarImage,
                                       myAvatarIndex: store.me.avatarIndex,
                                       showsAvatar: chat.showAvatar,
                                       onTapImage: { name in
                                           viewerImage = MediaStore.image(named: name)
                                           showViewer = true
                                       },
                                       onTapVoice: { item in
                                           audio.play(message: item)
                                       },
                                       onLongPress: { item in
                                           selectedMessage = item
                                           showMessageActions = true
                                       })
                                .id(message.id)
                        }
                    }

                    if store.typingIDs.contains(conversation.id) {
                        TypingIndicator(peerName: conversation.title,
                                        peerIndex: conversation.avatarIndex,
                                        theme: chat.theme(for: conversation),
                                        imageName: conversation.avatarImage)
                            .id("typing")
                    }

                    Color.clear
                        .frame(height: 1)
                        .id("bottom")
                }
                .padding(.horizontal, 12)
                .padding(.top, 14)
                .padding(.bottom, 10)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(
                ChatBackgroundView(imageName: conversation.backgroundImage ?? chat.defaultBackgroundImage,
                                   hex: conversation.backgroundHex ?? chat.defaultBackgroundHex)
            )
            .onTapGesture { inputFocused = false }
            .onChange(of: conversation.messages.count) { _ in
                withAnimation(.easeOut(duration: 0.22)) {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
            .onChange(of: store.typingIDs.contains(conversation.id)) { typing in
                if typing {
                    withAnimation(.easeOut(duration: 0.22)) {
                        proxy.scrollTo("typing", anchor: .bottom)
                    }
                }
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
        }
        .background(
            ChatBackgroundView(imageName: conversation.backgroundImage ?? chat.defaultBackgroundImage,
                               hex: conversation.backgroundHex ?? chat.defaultBackgroundHex)
        )
        .navigationTitle(conversation.title)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            inputBar(conversation)
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showInfo = true
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .onAppear {
            store.activeConversationID = conversation.id
            store.markRead(conversation.id)
            photoLibrary.refreshStatus()
        }
        .onDisappear {
            if store.activeConversationID == conversation.id {
                store.activeConversationID = nil
            }
            if audio.isRecording {
                audio.cancelRecording()
            }
            audio.stop()
        }
        .sheet(isPresented: $showPhotoPicker) {
            PhotoPickerView { payloads in
                for data in payloads {
                    store.sendImageData(data, to: conversationID)
                }
                showPhotoPicker = false
            }
        }
        .sheet(isPresented: $showCamera) {
            CameraPicker { image in
                store.sendImage(image, to: conversationID)
            }
        }
        .sheet(isPresented: $showInfo) {
            ChatInfoView(conversationID: conversationID)
        }
        .fullScreenCover(isPresented: $showViewer) {
            ImageViewer(image: viewerImage)
        }
        .alert("需要麦克风权限", isPresented: $showVoiceDenied) {
            Button("去设置") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("发送语音需要用到麦克风，请在系统设置里允许「星结」访问麦克风。")
        }
        .alert("这是 AI 会话", isPresented: $showAIOnlyHint) {
            Button("好", role: .cancel) {}
        } message: {
            Text("小鱼只能收文字：图片和语音还要做转写才能喂给模型，这一版先只支持打字。")
        }
        .confirmationDialog("消息操作", isPresented: $showMessageActions, titleVisibility: .visible) {
            Button("复制文字") {
                if let message = selectedMessage {
                    UIPasteboard.general.string = message.kind == .text ? message.text : conversation.previewText
                }
            }
            Button("删除这条消息", role: .destructive) {
                if let message = selectedMessage {
                    store.deleteMessage(message.id, in: conversationID)
                }
            }
            Button("取消", role: .cancel) {}
        }
    }

    // MARK: 输入栏

    @ViewBuilder
    private func inputBar(_ conversation: Conversation) -> some View {
        VStack(spacing: 0) {
            if audio.isRecording {
                HStack {
                    Image(systemName: "waveform")
                        .foregroundStyle(Color.weChatGreen)
                    Text("正在录音 \(String(format: "%.1f", audio.recordingTime))″  松开发送，上滑取消")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
            }

            HStack(spacing: 10) {
                Button {
                    inputFocused = false
                    if store.isAIConversation(conversation.id) {
                        showAIOnlyHint = true
                    } else {
                        showAttachment = true
                    }
                } label: {
                    Image(systemName: "plus.circle")
                        .font(.system(size: 23))
                        .foregroundStyle(.secondary)
                }

                if audio.isRecording {
                    Text("松开发送")
                        .font(.system(size: 15))
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.weChatInputField))
                        .foregroundStyle(.secondary)
                } else {
                    TextField("", text: $draft, axis: .vertical)
                        .focused($inputFocused)
                        .lineLimit(1...4)
                        .font(.system(size: 15))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.weChatInputField)
                        )
                }

                if draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Image(systemName: audio.isRecording ? "waveform.circle.fill" : "mic.circle")
                        .font(.system(size: 24))
                        .foregroundStyle(audio.isRecording ? Color.weChatGreen : Color.secondary)
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { _ in
                                    if store.isAIConversation(conversation.id) {
                                        showAIOnlyHint = true
                                        return
                                    }
                                    voiceTouchActive = true
                                    if !audio.isRecording {
                                        beginRecording()
                                    }
                                }
                                .onEnded { _ in
                                    voiceTouchActive = false
                                    finishRecording(conversation)
                                }
                        )
                } else {
                    Button {
                        if store.isAIConversation(conversation.id) {
                            store.sendAIText(draft, to: conversation.id, service: ai)
                        } else {
                            store.sendText(draft, to: conversation.id)
                        }
                        draft = ""
                    } label: {
                        Text("发送")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Color.weChatGreen))
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.weChatBar)

            Divider()
        }
        .background(Color.weChatBar)
        .confirmationDialog("", isPresented: $showAttachment) {
            Button("照片 / 从相册选择") {
                photoLibrary.refreshStatus()
                showPhotoPicker = true
            }
            Button("拍照") {
                showCamera = true
            }
            Button("取消", role: .cancel) {}
        }
    }

    // MARK: 录音

    private func beginRecording() {
        Task {
            let granted = await audio.requestPermission()
            if granted {
                // 权限弹窗期间手指可能已经松开，此时不要再开始录音
                if voiceTouchActive {
                    audio.startRecording()
                }
            } else {
                showVoiceDenied = true
            }
        }
    }

    private func finishRecording(_ conversation: Conversation) {
        guard audio.isRecording else { return }
        let result = audio.stopRecording()
        guard let result else { return }
        if result.duration < 0.6 {
            audio.cancelRecording()
            return
        }
        store.sendVoice(url: result.url, duration: result.duration, to: conversation.id)
    }

    // MARK: 时间分隔

    private func shouldShowTime(for message: Message, in conversation: Conversation) -> Bool {
        guard let index = conversation.messages.firstIndex(where: { $0.id == message.id }) else { return false }
        if index == 0 { return true }
        let previous = conversation.messages[index - 1]
        return message.time.timeIntervalSince(previous.time) > 300
    }
}

// MARK: - 正在输入

struct TypingIndicator: View {
    let peerName: String
    let peerIndex: Int
    var theme: BubbleTheme = BubbleTheme.builtins[0]
    var imageName: String? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            AvatarView(name: peerName, index: peerIndex, size: 38, imageName: imageName)
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { _ in
                    Circle()
                        .fill(theme.otherTextColor.opacity(0.45))
                        .frame(width: 6, height: 6)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                BubbleShape(isMine: false,
                            corner: CGFloat(theme.corner),
                            showTail: theme.showTail)
                    .fill(theme.otherColor)
            )
            Spacer(minLength: 54)
        }
    }
}

// MARK: - 会话设置

struct ChatInfoView: View {
    let conversationID: UUID

    @EnvironmentObject private var store: ChatStore
    @EnvironmentObject private var ai: AstrBotService
    @Environment(\.dismiss) private var dismiss

    @State private var showClearConfirm = false

    var body: some View {
        NavigationStack {
            Group {
                if let conversation = store.conversation(id: conversationID) {
                    List {
                        Section {
                            HStack {
                                Spacer()
                                VStack(spacing: 10) {
                                    AvatarView(name: conversation.title,
                                               index: conversation.avatarIndex,
                                               size: 62,
                                               imageName: conversation.avatarImage)
                                    Text(conversation.title)
                                        .font(.system(size: 17, weight: .medium))
                                    if conversation.friendWeChatID == ChatStore.aiWeChatID {
                                        Text("由 AstrBot 驱动")
                                            .font(.system(size: 12))
                                            .foregroundStyle(.secondary)
                                    } else if !conversation.friendWeChatID.isEmpty {
                                        Text("星结号：\(conversation.friendWeChatID)")
                                            .font(.system(size: 12))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                            }
                            .padding(.vertical, 12)
                            .listRowBackground(Color.weChatBackground)
                            .listRowSeparator(.hidden)
                        }

                        if conversation.friendWeChatID == ChatStore.aiWeChatID {
                            Section {
                                HStack {
                                    Text("服务器")
                                    Spacer()
                                    Text(ai.config.baseURL)
                                        .font(.system(size: 13))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                HStack {
                                    Text("API Key")
                                    Spacer()
                                    Text(ai.config.apiKey.isEmpty ? "未配置" : "已配置")
                                        .font(.system(size: 13))
                                        .foregroundStyle(ai.config.apiKey.isEmpty ? Color.orange : Color.secondary)
                                }
                                HStack {
                                    Text("状态")
                                    Spacer()
                                    Text(ai.isReady ? "可以对话" : "还没配好")
                                        .font(.system(size: 13))
                                        .foregroundStyle(ai.isReady ? Color.weChatGreen : .orange)
                                }
                                NavigationLink("去配置 AI 伴侣") {
                                    AIBuddySettingsView()
                                }
                            } header: {
                                Text("AI 连接")
                            }
                            .listRowBackground(Color.weChatCard)
                        }

                        Section {
                            Toggle("消息免打扰", isOn: Binding(
                                get: { conversation.isMuted },
                                set: { _ in store.toggleMute(conversation.id) }
                            ))
                            Toggle("置顶聊天", isOn: Binding(
                                get: { conversation.isPinned },
                                set: { _ in store.togglePin(conversation.id) }
                            ))

                            NavigationLink {
                                ChatHistoryView(conversationID: conversationID)
                            } label: {
                                Label("聊天记录", systemImage: "clock.arrow.circlepath")
                            }

                            NavigationLink {
                                ChatBackgroundSettingsView(conversationID: conversationID)
                            } label: {
                                Label("聊天背景", systemImage: "photo")
                            }

                            NavigationLink {
                                ConversationBubbleThemeView(conversationID: conversationID)
                            } label: {
                                Label("聊天气泡", systemImage: "bubble.left.and.bubble.right")
                            }

                            NavigationLink {
                                PeerProfileEditView(conversationID: conversationID)
                            } label: {
                                Label("编辑对方资料", systemImage: "person.crop.circle")
                            }
                        }
                        .listRowBackground(Color.weChatCard)

                        Section {
                            Button("清空聊天记录", role: .destructive) {
                                showClearConfirm = true
                            }
                            Button("删除该聊天", role: .destructive) {
                                store.deleteConversation(conversation.id)
                                dismiss()
                            }
                        }
                        .listRowBackground(Color.weChatCard)
                    }
                    .scrollContentBackground(.hidden)
                    .background(Color.weChatBackground)
                } else {
                    Text("会话不存在").foregroundStyle(.secondary)
                }
            }
            .navigationTitle("聊天信息")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .confirmationDialog("清空后本地记录无法恢复", isPresented: $showClearConfirm, titleVisibility: .visible) {
                Button("清空聊天记录", role: .destructive) {
                    store.clearMessages(conversationID)
                }
                Button("取消", role: .cancel) {}
            }
        }
    }
}
