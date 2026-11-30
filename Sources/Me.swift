//
//  Me.swift
//  我、个人资料、设置、权限中心、AI 伴侣设置
//

import SwiftUI
import UIKit
import Photos
import AVFoundation

struct MeView: View {
    @EnvironmentObject private var store: ChatStore
    @EnvironmentObject private var ai: AstrBotService

    @State private var comingSoon = ""
    @State private var showComingSoon = false

    var body: some View {
        List {
            Section {
                NavigationLink {
                    ProfileEditView()
                } label: {
                    HStack(spacing: 16) {
                        AvatarView(name: store.me.name,
                                   index: store.me.avatarIndex,
                                   size: 64,
                                   imageName: store.me.avatarImage)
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
                NavigationLink {
                    CustomizeView()
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(color: .purple, icon: "slider.horizontal.3")
                        VStack(alignment: .leading, spacing: 3) {
                            Text("自定义")
                            Text("头像、对方资料、聊天背景、气泡皮肤")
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

                NavigationLink {
                    MomentsView()
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(color: .orange, icon: "camera.fill")
                        VStack(alignment: .leading, spacing: 3) {
                            Text("朋友圈")
                            Text("发现页先隐藏了，这里留着入口")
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
                Text("个性化")
            }

            Section {
                Button {
                    comingSoon = "收藏功能测试未开放，等以后再补"
                    showComingSoon = true
                } label: {
                    simpleRow(color: .green, icon: "square.grid.2x2.fill", title: "收藏")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
                .listRowBackground(Color.weChatCard)

                Button {
                    comingSoon = "表情商店测试未开放，先在聊天里用系统 emoji"
                    showComingSoon = true
                } label: {
                    simpleRow(color: .red, icon: "face.smiling.fill", title: "表情")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
                .listRowBackground(Color.weChatCard)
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
        .alert(comingSoon, isPresented: $showComingSoon) {
            Button("好", role: .cancel) {}
        }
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
        .contentShape(Rectangle())
    }
}

// MARK: - 个人资料

struct ProfileEditView: View {
    @EnvironmentObject private var store: ChatStore

    @State private var name = ""
    @State private var signature = ""
    @State private var pickedAvatar: UIImage?
    @State private var showPicker = false
    @State private var loaded = false

    var body: some View {
        List {
            Section {
                VStack(spacing: 10) {
                    ZStack {
                        if let pickedAvatar {
                            Image(uiImage: pickedAvatar)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 76, height: 76)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        } else {
                            AvatarView(name: name.isEmpty ? store.me.name : name,
                                       index: store.me.avatarIndex,
                                       size: 76,
                                       imageName: store.me.avatarImage)
                        }
                    }
                    .frame(width: 76, height: 76)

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

                VStack(alignment: .leading, spacing: 6) {
                    Text("个性签名")
                    TextField("写点什么", text: $signature, axis: .vertical)
                        .font(.system(size: 14))
                }
                .padding(.vertical, 4)
                .listRowBackground(Color.weChatCard)

                HStack {
                    Text("地区")
                    Spacer()
                    Text(store.me.region)
                        .foregroundStyle(.secondary)
                }
                .listRowBackground(Color.weChatCard)
            } footer: {
                Text("改完返回就自动保存；头像会真正存进 App 的 Media 目录，换设备时能一起备份走。")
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
        .onDisappear { save() }
        .sheet(isPresented: $showPicker) {
            PhotoPickerView { images in
                pickedAvatar = images.first
                showPicker = false
            }
        }
    }

    private func save() {
        if let pickedAvatar {
            let avatarName = MediaStore.save(pickedAvatar)
            store.updateProfile(name: name.isEmpty ? store.me.name : name,
                                signature: signature,
                                avatarImage: avatarName,
                                useNewAvatar: true)
            self.pickedAvatar = nil
        } else {
            store.updateProfile(name: name.isEmpty ? store.me.name : name,
                                signature: signature,
                                avatarImage: nil,
                                useNewAvatar: false)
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
        .confirmationDialog("会清空所有聊天、好友和朋友圈，恢复到刚安装时的样子",
                            isPresented: $showResetConfirm, titleVisibility: .visible) {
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
    @State private var scanning = false
    @State private var scanResult = ""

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
                服务器地址：手机上网址，形如 http://192.168.1.38:6185（结尾不要带 /api/v1）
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

                Button {
                    runScan()
                } label: {
                    HStack {
                        Text(scanning ? "正在逐个敲门找小鱼…" : "自动搜索局域网内的小鱼")
                        Spacer()
                        if scanning { ProgressView() }
                    }
                }
                .disabled(scanning || testing)

                if !scanResult.isEmpty {
                    Text(scanResult)
                        .font(.system(size: 13))
                        .foregroundStyle(scanResult.hasPrefix("找到") ? Color.weChatGreen : .red)
                }
            } footer: {
                Text("测试只是请求会话列表，不会真的让小鱼说话，不花 token。换了 WiFi 或改连热点后地址会变，点「自动搜索」会扫一遍同网段 6185 端口，把找到的地址填进服务器地址栏。")
            }

            Section {
                NavigationLink {
                    ChatDetailView(conversationID: store.ensureAIConversation())
                } label: {
                    HStack(spacing: 12) {
                        AvatarView(name: "小鱼", index: 6, size: 34,
                                   imageName: store.aiConversation?.avatarImage)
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
                VStack(alignment: .leading, spacing: 8) {
                    Text("报错对照").font(.system(size: 13, weight: .medium))
                    Text("• 404：地址拼错或端点不对。1.6 已修；确认地址只到端口，不带 /api/v1。")
                    Text("• 401 / 403：API Key 没填、抄错，或者建 Key 时没勾 chat 权限；如果 username 是管理员号，还要 chat:admin。")
                    Text("• 连不上 / 超时：手机和 iPhone 不在同一个 WiFi，或手机端 AstrBot 没启动。")
                    Text("• 能连上但小鱼不回：会话里点发送看红字提示，多半是 AstrBot 那边的 provider 没配好。")
                }
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .padding(.vertical, 4)
            } header: {
                Text("连不上怎么办")
            } footer: {
                Text("手机端启动：Linux 终端 cd /root/AstrBot && .venv/bin/python main.py；出门在外要连就得内网穿透，局域网最简单。")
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

    private func runScan() {
        scanning = true
        scanResult = ""
        Task {
            if let found = await ai.discoverServer() {
                ai.config.baseURL = found
                scanResult = "找到小鱼：\(found)，已填进服务器地址，再点「测试连接」确认一下"
            } else {
                scanResult = "没找到：确认 iPhone 和安卓手机连的同一个 WiFi（或 iPhone 连手机热点），且 AstrBot 正在跑"
            }
            scanning = false
        }
    }
}

// MARK: - 设置

struct SettingsView: View {
    @EnvironmentObject private var store: ChatStore

    @State private var showClearConfirm = false
    @State private var showResetConfirm = false
    @State private var comingSoon = ""
    @State private var showComingSoon = false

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
                    CustomizeView()
                } label: {
                    Text("自定义")
                }
                .listRowBackground(Color.weChatCard)

                NavigationLink {
                    ChatBackgroundSettingsView(conversationID: nil)
                } label: {
                    Text("默认聊天背景")
                }
                .listRowBackground(Color.weChatCard)

                NavigationLink {
                    BubbleThemeListView()
                } label: {
                    Text("聊天气泡")
                }
                .listRowBackground(Color.weChatCard)

                NavigationLink {
                    BackupView()
                } label: {
                    Text("聊天记录备份与恢复")
                }
                .listRowBackground(Color.weChatCard)
            } header: {
                Text("自定义")
            }

            Section {
                NavigationLink {
                    PermissionCenterView()
                } label: {
                    Text("权限管理")
                }
                .listRowBackground(Color.weChatCard)

                Button {
                    comingSoon = "系统通知还没接（要写 Notification Service），测试未开放"
                    showComingSoon = true
                } label: {
                    HStack {
                        Text("新消息通知")
                            .foregroundStyle(.primary)
                        Spacer()
                        Text("未接入")
                            .foregroundStyle(.secondary)
                    }
                }
                .listRowBackground(Color.weChatCard)

                HStack {
                    Text("聊天")
                    Spacer()
                    Text("\(store.conversations.count) 个会话")
                        .foregroundStyle(.secondary)
                }
                .listRowBackground(Color.weChatCard)
            } header: {
                Text("通用")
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
                NavigationLink {
                    ChangelogView()
                } label: {
                    HStack {
                        Text("更新日志")
                        Spacer()
                        Text("v1.6")
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .listRowBackground(Color.weChatCard)

                HStack {
                    Text("关于")
                    Spacer()
                    Text("星结 1.6")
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
        .alert(comingSoon, isPresented: $showComingSoon) {
            Button("好", role: .cancel) {}
        }
    }
}
