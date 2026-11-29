//
//  Contacts.swift
//  通讯录、新的朋友、添加朋友、联系人资料
//

import SwiftUI
import UIKit
import CoreImage
import CoreFoundation

struct ContactsView: View {
    @EnvironmentObject private var store: ChatStore

    @State private var query = ""
    @State private var showTip = false

    private var grouped: [(letter: String, friends: [Friend])] {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let list = keyword.isEmpty
            ? store.friends
            : store.friends.filter {
                $0.name.localizedCaseInsensitiveContains(keyword)
                    || $0.wechatID.localizedCaseInsensitiveContains(keyword)
            }

        let dict = Dictionary(grouping: list) { friend -> String in
            guard let first = friend.name.first else { return "#" }
            if first.isASCII, first.isLetter {
                return String(first).uppercased()
            }
            if let pinyin = pinyinInitial(friend.name) { return pinyin }
            return "#"
        }
        return dict.keys.sorted().map { ($0, dict[$0]!.sorted { $0.name < $1.name }) }
    }

    var body: some View {
        List {
            Section {
                NavigationLink {
                    NewFriendsView()
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(color: .orange, icon: "person.badge.plus")
                        Text("新的朋友")
                        Spacer()
                        if store.pendingRequestCount > 0 {
                            UnreadBadge(count: store.pendingRequestCount)
                        }
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .listRowBackground(Color.weChatCard)

                NavigationLink {
                    GroupListView()
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(color: .weChatGreen, icon: "person.3.fill")
                        Text("群聊")
                        Spacer()
                        Text("\(store.groupConversations.count) 个")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .listRowBackground(Color.weChatCard)

                Button {
                    showTip = true
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(color: .blue, icon: "tag")
                        Text("标签")
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .foregroundStyle(.primary)
                .listRowBackground(Color.weChatCard)
            }

            ForEach(grouped, id: \.letter) { group in
                Section(header: Text(group.letter).font(.system(size: 13))) {
                    ForEach(group.friends) { friend in
                        NavigationLink {
                            FriendProfileView(friend: friend)
                        } label: {
                            HStack(spacing: 12) {
                                AvatarView(name: friend.name, index: friend.avatarIndex, size: 42, imageName: friend.avatarImage)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(friend.name)
                                        .font(.system(size: 16))
                                    Text("星结号：\(friend.wechatID)")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 3)
                        }
                        .listRowBackground(Color.weChatCard)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "搜索联系人")
        .navigationTitle("通讯录")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                NavigationLink {
                    AddFriendView()
                } label: {
                    Image(systemName: "person.badge.plus")
                }
            }
        }
        .alert("标签测试未开放", isPresented: $showTip) {
            Button("好", role: .cancel) {}
        }
    }

    private func pinyinInitial(_ name: String) -> String? {
        let mutable = NSMutableString(string: name) as CFMutableString
        guard CFStringTransform(mutable, nil, kCFStringTransformToLatin, false) else { return nil }
        let latin = mutable as String
        guard let first = latin.uppercased().first, first.isLetter else { return nil }
        return String(first)
    }
}

// MARK: - 新的朋友

struct NewFriendsView: View {
    @EnvironmentObject private var store: ChatStore

    var body: some View {
        List {
            Section {
                Text("别人添加你时，会出现在这里")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .listRowBackground(Color.weChatBackground)
                    .listRowSeparator(.hidden)
            }

            if store.requests.isEmpty {
                Text("暂无好友申请")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 30)
                    .listRowBackground(Color.weChatBackground)
                    .listRowSeparator(.hidden)
            }

            ForEach(store.requests) { request in
                HStack(spacing: 12) {
                    AvatarView(name: request.name, index: request.avatarIndex, size: 44, imageName: request.avatarImage)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(request.name)
                            .font(.system(size: 15, weight: .medium))
                        Text(request.status == .pending
                             ? request.message
                             : (request.status == .accepted ? "已添加" : "已拒绝"))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer()

                    switch request.status {
                    case .pending:
                        Button {
                            store.accept(request)
                        } label: {
                            Text("接受")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 6).fill(Color.weChatGreen))
                        }
                        .buttonStyle(.plain)

                        Button {
                            store.reject(request)
                        } label: {
                            Text("拒绝")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                    case .accepted:
                        Text("已添加")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    case .rejected:
                        Text("已拒绝")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
                .listRowBackground(Color.weChatCard)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .navigationTitle("新的朋友")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 添加朋友

struct AddFriendView: View {
    @EnvironmentObject private var store: ChatStore
    @Environment(\.dismiss) private var dismiss

    @State private var keyword = ""
    @State private var feedback = ""
    @State private var showFeedback = false

    private var candidates: [FriendCandidate] {
        store.searchCandidates(keyword)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("星结号 / 手机号 / 昵称", text: $keyword)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                    }
                    .listRowBackground(Color.weChatCard)
                } header: {
                    Text("搜索")
                }

                if keyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Section {
                        Text("输入演示账号试试：zhangwei_88、lilei_1999、hanmeimei_00、anna_hello")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .listRowBackground(Color.weChatBackground)
                    }
                } else if candidates.isEmpty {
                    Section {
                        Text("没有找到该用户，换个关键词试试")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 16)
                            .listRowBackground(Color.weChatCard)
                    }
                } else {
                    Section {
                        ForEach(candidates) { candidate in
                            HStack(spacing: 12) {
                                AvatarView(name: candidate.name, index: candidate.avatarIndex, size: 44)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(candidate.name)
                                        .font(.system(size: 15, weight: .medium))
                                    Text("星结号：\(candidate.wechatID)")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                    Text("手机号：\(candidate.phone)")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button {
                                    store.requestFriend(candidate)
                                    feedback = "已向「\(candidate.name)」发送好友申请"
                                    showFeedback = true
                                } label: {
                                    Text(store.requests.contains(where: { $0.wechatID == candidate.wechatID && $0.status == .pending }) ? "已申请" : "添加")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 13)
                                        .padding(.vertical, 7)
                                        .background(RoundedRectangle(cornerRadius: 7).fill(Color.weChatGreen))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.vertical, 4)
                            .listRowBackground(Color.weChatCard)
                        }
                    } header: {
                        Text("搜索结果")
                    }
                }

                Section {
                    Button {
                        feedback = "扫一扫测试未开放，先用上面的搜索加人"
                        showFeedback = true
                    } label: {
                        HStack(spacing: 12) {
                            SettingsIcon(color: .weChatGreen, icon: "qrcode.viewfinder")
                            Text("扫一扫")
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .foregroundStyle(.primary)
                    .listRowBackground(Color.weChatCard)

                    Button {
                        feedback = "手机联系人测试未开放"
                        showFeedback = true
                    } label: {
                        HStack(spacing: 12) {
                            SettingsIcon(color: .orange, icon: "person.crop.circle.badge.plus")
                            Text("手机联系人")
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .foregroundStyle(.primary)
                    .listRowBackground(Color.weChatCard)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.weChatBackground)
            .navigationTitle("添加朋友")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
            .alert(feedback, isPresented: $showFeedback) {
                Button("好", role: .cancel) {}
            }
        }
    }
}

// MARK: - 联系人资料

struct FriendProfileView: View {
    let friend: Friend

    @EnvironmentObject private var store: ChatStore
    @Environment(\.dismiss) private var dismiss

    @State private var showDeleteConfirm = false
    @State private var comingSoon = ""
    @State private var showComingSoon = false

    var body: some View {
        List {
            Section {
                HStack(spacing: 16) {
                    AvatarView(name: friend.name, index: friend.avatarIndex, size: 62, imageName: friend.avatarImage)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(friend.name)
                            .font(.system(size: 18, weight: .semibold))
                        Text("星结号：\(friend.wechatID)")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Text(friend.region)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        if let signature = friend.signature, !signature.isEmpty {
                            Text(signature)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                    Spacer()
                }
                .padding(.vertical, 8)
                .listRowBackground(Color.weChatCard)
            }

            Section {
                NavigationLink {
                    ChatDetailView(conversationID: store.conversationID(for: friend))
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(color: .weChatGreen, icon: "message.fill")
                        Text("发消息")
                    }
                }
                .listRowBackground(Color.weChatCard)

                HStack(spacing: 12) {
                    SettingsIcon(color: .blue, icon: "phone.fill")
                    Text("电话号码")
                    Spacer()
                    Text(friend.phone.isEmpty ? "未填写" : friend.phone)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .listRowBackground(Color.weChatCard)
            }

            Section {
                Button {
                    comingSoon = "投诉功能测试未开放"
                    showComingSoon = true
                } label: {
                    Text("投诉")
                        .foregroundStyle(.primary)
                }
                Button("删除联系人", role: .destructive) {
                    showDeleteConfirm = true
                }
            }
            .listRowBackground(Color.weChatCard)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .navigationTitle("详细资料")
        .navigationBarTitleDisplayMode(.inline)
        .alert(comingSoon, isPresented: $showComingSoon) {
            Button("好", role: .cancel) {}
        }
        .confirmationDialog("删除后聊天记录也会一起清空", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("删除联系人", role: .destructive) {
                store.deleteFriend(friend)
                dismiss()
            }
            Button("取消", role: .cancel) {}
        }
    }
}

// MARK: - 我的二维码

struct MyQRCodeView: View {
    @EnvironmentObject private var store: ChatStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 22) {
                AvatarView(name: store.me.name, index: store.me.avatarIndex, size: 66)

                VStack(spacing: 6) {
                    Text(store.me.name)
                        .font(.system(size: 17, weight: .semibold))
                    Text("星结号：\(store.me.wechatID)")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                QRCodeView(text: "weixin://addfriend/\(store.me.wechatID)")
                    .frame(width: 200, height: 200)
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.weChatCard))

                Text("扫一扫上面的二维码，加我为朋友")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)

                Spacer()
            }
            .padding(.top, 30)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.weChatBackground)
            .navigationTitle("我的二维码")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}

struct QRCodeView: View {
    let text: String

    var body: some View {
        Group {
            if let image = QRCodeView.make(text) {
                Image(uiImage: image)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: "qrcode")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(.secondary)
            }
        }
    }

    static func make(_ text: String) -> UIImage? {
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(Data(text.utf8), forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        let context = CIContext()
        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

// MARK: - 群聊列表

struct GroupListView: View {
    @EnvironmentObject private var store: ChatStore

    var body: some View {
        List {
            if store.groupConversations.isEmpty {
                Text("还没有群聊")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 30)
                    .listRowBackground(Color.weChatBackground)
                    .listRowSeparator(.hidden)
            }

            ForEach(store.groupConversations) { conversation in
                NavigationLink {
                    ChatDetailView(conversationID: conversation.id)
                } label: {
                    ConversationRow(conversation: conversation)
                }
                .listRowBackground(Color.weChatCard)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .navigationTitle("群聊")
        .navigationBarTitleDisplayMode(.inline)
    }
}

