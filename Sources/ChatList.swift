//
//  ChatList.swift
//  会话列表页
//

import SwiftUI

struct ChatListView: View {
    @EnvironmentObject private var store: ChatStore

    @State private var query = ""
    @State private var showAddFriend = false
    @State private var showTip = false
    @State private var tipText = ""

    private var filtered: [Conversation] {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else { return store.sortedConversations }
        return store.sortedConversations.filter { conversation in
            conversation.title.localizedCaseInsensitiveContains(keyword)
                || conversation.messages.contains { $0.text.localizedCaseInsensitiveContains(keyword) }
        }
    }

    var body: some View {
        List {
            ForEach(filtered) { conversation in
                NavigationLink {
                    ChatDetailView(conversationID: conversation.id)
                } label: {
                    ConversationRow(conversation: conversation)
                }
                .listRowInsets(EdgeInsets(top: 0, leading: 14, bottom: 0, trailing: 14))
                .listRowSeparator(.hidden)
                .listRowBackground(conversation.isPinned ? Color.weChatRowPinned : Color.weChatBackground)
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        store.deleteConversation(conversation.id)
                    } label: {
                        Label("删除", systemImage: "trash")
                    }
                }
                .swipeActions(edge: .leading, allowsFullSwipe: false) {
                    Button {
                        store.togglePin(conversation.id)
                    } label: {
                        Label(conversation.isPinned ? "取消置顶" : "置顶",
                              systemImage: conversation.isPinned ? "pin.slash" : "pin")
                    }
                    .tint(.orange)
                }
            }

            if filtered.isEmpty {
                Text("没有找到相关聊天")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                    .listRowBackground(Color.weChatBackground)
                    .listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "搜索")
        .navigationTitle("消息")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button {
                        showAddFriend = true
                    } label: {
                        Label("添加朋友", systemImage: "person.badge.plus")
                    }
                    Button {
                        tipText = "发起群聊测试未开放，等以后再做"
                        showTip = true
                    } label: {
                        Label("发起群聊", systemImage: "person.3")
                    }
                    Button {
                        tipText = "扫一扫测试未开放，暂时用「添加朋友」搜索星结号"
                        showTip = true
                    } label: {
                        Label("扫一扫", systemImage: "qrcode.viewfinder")
                    }
                } label: {
                    Image(systemName: "plus.circle")
                        .font(.system(size: 18))
                }
            }
        }
        .sheet(isPresented: $showAddFriend) {
            AddFriendView()
        }
        .alert(tipText, isPresented: $showTip) {
            Button("好", role: .cancel) {}
        }
    }
}

struct ConversationRow: View {
    let conversation: Conversation

    var body: some View {
        HStack(spacing: 12) {
            ZStack(alignment: .topTrailing) {
                AvatarView(name: conversation.title,
                           index: conversation.avatarIndex,
                           size: 48,
                           imageName: conversation.avatarImage)
                if conversation.unread > 0 && !conversation.isMuted {
                    UnreadBadge(count: conversation.unread)
                        .offset(x: 8, y: -8)
                }
                if conversation.unread > 0 && conversation.isMuted {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 8, height: 8)
                        .offset(x: 2, y: 2)
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(conversation.title)
                        .font(.system(size: 16, weight: .medium))
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Text(TimeFormat.list(conversation.lastTime))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 5) {
                    if conversation.isMuted {
                        Image(systemName: "bell.slash.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Text(conversation.previewText)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }
}
