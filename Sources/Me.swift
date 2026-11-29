//
//  Me.swift
//  我、个人资料、设置、权限中心
//

import SwiftUI
import UIKit
import Photos
import AVFoundation

struct MeView: View {
    @EnvironmentObject private var store: ChatStore
    @EnvironmentObject private var ai: AstrBotService

    var body: some View {
        List {
            Section {
                NavigationLink {
                    ProfileEditView()
                } label: {
                    HStack(spacing: 16) {
                        AvatarView(name: store.me.name, index: store.me.avatarIndex, size: 64)
                        VStack(alignment: .leading, spacing: 7) {
                            Text(store.me.name)
                                .font(.system(size: 19, weight: .semibold))
                            Text("星结号：\(store.me.wechatID)")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                            Text(store.me.signature)
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "qrcode")
                            .font(.system(size: 15))
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 12)
                }
                .listRowBackground(Color.weChatCard)
            }

            Section {
                NavigationLink {
                    AIBuddySettingsView()
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(color: Color.weChatGreen, icon: "sparkles")
                        VStack(alignment: .leading, spacing: 3) {
                            Text("AI 伴侣（小鱼）")
                            Text(aiSummary)
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .listRowBackground(Color.weChatCard)
            } header: {
                Text("AI")
            } footer: {
                Text("把聊天接到你自己部署的 AstrBot，回复来自「小鱼」人格。")
            }

            Section {
                HStack(spacing: 12) {
                    SettingsIcon(color: .orange, icon: "star.fill")
                    Text("服务")
                }
                .listRowBackground(Color.weChatCard)
            }

            Section {
                simpleRow(color: .green, icon: "square.grid.2x2.fill", title: "收藏")
                simpleRow(color: .blue, icon: "photo.on.rectangle", title: "朋友圈")
                simpleRow(color: .yellow, icon: "creditcard.fill", title: "卡包")
                simpleRow(color: .red, icon: "face.smiling.fill", title: "表情")
            }

            Section {
                NavigationLink {
                    PermissionCenterView()
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(color: .teal, icon: "hand.raised.fill")
                        Text("权限管理")
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .listRowBackground(Color.weChatCard)

                NavigationLink {
                    SettingsView()
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(color: .indigo, icon: "gearshape.fill")
                        Text("设置")
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .listRowBackground(Color.weChatCard)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .navigationTitle("我")
    }

    private var aiSummary: String {
        if !ai.config.enabled { return "已关闭" }
        if ai.config.apiKey.isEmpty { return "还没填 API Key，点这里配置" }
        return ai.config.baseURL
    }

    private func simpleRow(color: Color, icon: String, title: String) -> some View {
        HStack(spacing: 12) {
            SettingsIcon(color: color, icon: icon)
            Text(title)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.tertiary)
        }
        .listRowBackground(Color.weChatCard)
    }
}

// MARK: - 个人资料

struct ProfileEditView: View {
    @EnvironmentObject private var store: ChatStore
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var signature = ""
    @State private var loaded = false

    var body: some View {
        List {
            Section {
                HStack {
                    Spacer()
                    AvatarView(name: name.isEmpty ? store.me.name : name, index: store.me.avatarIndex, size: 70)
                    Spacer()
                }
                .padding(.vertical, 12)
                .listRowBackground(Color.weChatBackground)

                HStack {
                    Text("名字")
                    Spacer()
                    TextField("名字", text: $name)
                        .multilineTextAlignment(.trailing)
                }
                .listRowBackground(Color.weChatCard)

                HStack {
                    Text("星结号")
                    Spacer()
                    Text(store.me.wechatID)
                        .foregroundStyle(.secondary)
                }
                .listRowBackground(Color.weChatCard)

                HStack {
                    Text("个性签名")
                    Spacer()
                    TextField("写点什么", text: $signature)
                        .multilineTextAlignment(.trailing)
                }
                .listRowBackground(Color.weChatCard)

                HStack {
                    Text("地区")
                    Spacer()
                    Text(store.me.region)
                        .foregroundStyle(.secondary)
                }
                .listRowBackground(Color.weChatCard)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .navigationTitle("个人信息")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if !loaded {
                name = store.me.name
                signature = store.me.signature
                loaded = true
            }
        }
        .onDisappear {
            store.updateProfile(name: name.isEmpty ? store.me.name : name, signature: signature)
        }
    }
}

// MARK: - 权限中心

struct PermissionCenterView: View {
    @EnvironmentObject private var store: ChatStore
    @EnvironmentObject private var photoLibrary: PhotoLibraryService
    @Environment(\.scenePhase) private var scenePhase

    @State private var micStatus: AVAudioSession.RecordPermission = .undetermined
    @State private var showResetConfirm = false

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    SettingsIcon(color: .blue, icon: "photo.on.rectangle")
                    VStack(alignment: .leading, spacing: 3) {
                        Text("照片与相册")
                        Text(photoText)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    statusDot(photoGranted)
                }
                .listRowBackground(Color.weChatCard)

                if photoLibrary.status == .notDetermined {
                    Button("申请相册权限") {
                        Task { await photoLibrary.requestAccess() }
                    }
                    .listRowBackground(Color.weChatCard)
                } else {
                    Button("去系统设置修改") {
                        openSettings()
                    }
                    .listRowBackground(Color.weChatCard)
                }

                if photoLibrary.isAuthorized {
                    HStack {
                        Text("已读取的相片")
                        Spacer()
                        Text("\(photoLibrary.items.count) 张")
                            .foregroundStyle(.secondary)
                    }
                    .listRowBackground(Color.weChatCard)

                    Button("刷新照片列表") {
                        photoLibrary.refreshStatus()
                    }
                    .listRowBackground(Color.weChatCard)
                }
            } header: {
                Text("相册")
            } footer: {
                Text("在聊天里点「+ → 照片」会先弹系统授权框；只给「部分照片」时也能发送你选中的那部分。")
            }

            Section {
                HStack(spacing: 12) {
                    SettingsIcon(color: .orange, icon: "mic.fill")
                    VStack(alignment: .leading, spacing: 3) {
                        Text("麦克风")
                        Text(micText)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    statusDot(micStatus == .granted)
                }
                .listRowBackground(Color.weChatCard)

                Button("去系统设置修改") {
                    openSettings()
                }
                .listRowBackground(Color.weChatCard)
            } header: {
                Text("麦克风")
            } footer: {
                Text("录音需要麦克风权限：长按聊天输入栏右侧的麦克风图标开始录音，松开发送。")
            }

            Section {
                HStack(spacing: 12) {
                    SettingsIcon(color: .green, icon: "camera.fill")
                    VStack(alignment: .leading, spacing: 3) {
                        Text("相机")
                        Text("拍照时由系统首次询问，模拟器没有相机时会自动打开相册")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .listRowBackground(Color.weChatCard)
            } header: {
                Text("相机")
            }

            Section {
                HStack(spacing: 12) {
                    SettingsIcon(color: .red, icon: "arrow.counterclockwise")
                    Button("重置演示数据") {
                        showResetConfirm = true
                    }
                    .foregroundStyle(.red)
                }
                .listRowBackground(Color.weChatCard)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .navigationTitle("权限管理")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            photoLibrary.refreshStatus()
            refreshMic()
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                photoLibrary.refreshStatus()
                refreshMic()
            }
        }
        .confirmationDialog("会清空所有聊天、好友和朋友圈，恢复到刚安装时的样子", isPresented: $showResetConfirm, titleVisibility: .visible) {
            Button("重置演示数据", role: .destructive) {
                photoLibrary.refreshStatus()
                store.resetDemoData()
            }
            Button("取消", role: .cancel) {}
        }
    }

    private var photoGranted: Bool {
        photoLibrary.status == .authorized || photoLibrary.status == .limited
    }

    private var photoText: String {
        switch photoLibrary.status {
        case .authorized: return "已允许访问全部照片"
        case .limited: return "仅允许访问部分照片"
        case .denied: return "已拒绝，需去设置里打开"
        case .restricted: return "系统限制，无法修改"
        default: return "尚未申请（首次选图时会弹窗）"
        }
    }

    private var micText: String {
        switch micStatus {
        case .granted: return "已允许录音"
        case .denied: return "已拒绝，需去设置里打开"
        default: return "尚未申请（首次录音时会弹窗）"
        }
    }

    private func statusDot(_ ok: Bool) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(ok ? Color.weChatGreen : Color.orange)
                .frame(width: 7, height: 7)
            Text(ok ? "已开启" : "未开启")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        }
    }

    private func refreshMic() {
        micStatus = AVAudioSession.sharedInstance().recordPermission
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - AI 伴侣设置

struct AIBuddySettingsView: View {
    @EnvironmentObject private var store: ChatStore
    @EnvironmentObject private var ai: AstrBotService

    @State private var testing = false
    @State private var testResult = ""

    var body: some View {
        List {
            Section {
                Toggle("启用 AI 伴侣", isOn: $ai.config.enabled)

                TextField("服务器地址", text: $ai.config.baseURL)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                SecureField("API Key", text: $ai.config.apiKey)

                TextField("身份 username", text: $ai.config.username)
                    .keyboardType(.numbersAndPunctuation)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                TextField("session_id", text: $ai.config.sessionID)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } header: {
                Text("连接")
            } footer: {
                Text("""
                服务器地址：手机上网址，形如 http://192.168.1.38:6185
                API Key：在 AstrBot 面板「API Key」里新建，勾选 chat 权限
                username：填阿羊的 QQ 号 2778308229，「小鱼」才认你是恋人
                session_id：固定不变的任意串，换了就换新会话记忆
                """)
            }

            Section {
                Button {
                    runTest()
                } label: {
                    HStack {
                        Text(testing ? "正在测试…" : "测试连接")
                        Spacer()
                        if testing { ProgressView() }
                    }
                }
                .disabled(testing || ai.config.baseURL.isEmpty)

                if !testResult.isEmpty {
                    Text(testResult)
                        .font(.system(size: 13))
                        .foregroundStyle(testResult.contains("成功") ? Color.weChatGreen : .red)
                }
            } footer: {
                Text("测试只是请求会话列表，不会真的让小鱼说话，不花 token。")
            }

            Section {
                NavigationLink {
                    ChatDetailView(conversationID: store.ensureAIConversation())
                } label: {
                    HStack(spacing: 12) {
                        AvatarView(name: "小鱼", index: 6, size: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("小鱼")
                            Text("进入会话开始聊")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Section {
                Text("手机端要先把 AstrBot 跑起来：Linux 终端里 cd /root/AstrBot && .venv/bin/python main.py；出门在外要连就得内网穿透，局域网里用最简单。")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .navigationTitle("AI 伴侣")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: ai.config.baseURL) { _ in testResult = "" }
        .onChange(of: ai.config.apiKey) { _ in testResult = "" }
    }

    private func runTest() {
        testing = true
        testResult = ""
        Task {
            testResult = await ai.testConnection()
            testing = false
        }
    }
}

// MARK: - 设置

struct SettingsView: View {
    @EnvironmentObject private var store: ChatStore
    @Environment(\.dismiss) private var dismiss

    @State private var showClearConfirm = false
    @State private var showResetConfirm = false

    var body: some View {
        List {
            Section {
                HStack {
                    Text("账号")
                    Spacer()
                    Text(store.me.wechatID)
                        .foregroundStyle(.secondary)
                }
                .listRowBackground(Color.weChatCard)
            }

            Section {
                NavigationLink {
                    PermissionCenterView()
                } label: {
                    Text("权限管理")
                }
                .listRowBackground(Color.weChatCard)

                HStack {
                    Text("新消息通知")
                    Spacer()
                    Text("已开启")
                        .foregroundStyle(.secondary)
                }
                .listRowBackground(Color.weChatCard)

                HStack {
                    Text("聊天")
                    Spacer()
                    Text("\(store.conversations.count) 个会话")
                        .foregroundStyle(.secondary)
                }
                .listRowBackground(Color.weChatCard)
            }

            Section {
                Button("清空所有聊天记录", role: .destructive) {
                    showClearConfirm = true
                }
                Button("重置演示数据", role: .destructive) {
                    showResetConfirm = true
                }
            }
            .listRowBackground(Color.weChatCard)

            Section {
                HStack {
                    Text("关于")
                    Spacer()
                    Text("星结 1.4")
                        .foregroundStyle(.secondary)
                }
                .listRowBackground(Color.weChatCard)
            } footer: {
                Text("自己做给自己用的聊天 App，界面照着微信的习惯来，数据只存在本机；「小鱼」由你自己的 AstrBot 驱动。")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("清空后本地记录无法恢复", isPresented: $showClearConfirm, titleVisibility: .visible) {
            Button("清空", role: .destructive) {
                store.clearAllChats()
            }
            Button("取消", role: .cancel) {}
        }
        .confirmationDialog("会清空所有聊天、好友和朋友圈", isPresented: $showResetConfirm, titleVisibility: .visible) {
            Button("重置演示数据", role: .destructive) {
                store.resetDemoData()
            }
            Button("取消", role: .cancel) {}
        }
    }
}
