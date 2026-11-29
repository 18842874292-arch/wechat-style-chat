//
//  App.swift
//  入口 + 底部四个 Tab
//

import SwiftUI

@main
struct WeChatStyleApp: App {
    @StateObject private var store = ChatStore()
    @StateObject private var photoLibrary = PhotoLibraryService()
    @StateObject private var audio = AudioService()
    @StateObject private var ai = AstrBotService()
    @StateObject private var chat = ChatSettings()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(store)
                .environmentObject(photoLibrary)
                .environmentObject(audio)
                .environmentObject(ai)
                .environmentObject(chat)
        }
    }
}

struct RootTabView: View {
    @EnvironmentObject private var store: ChatStore

    var body: some View {
        TabView {
            NavigationStack {
                ChatListView()
            }
            .tabItem { Label("消息", systemImage: "message.fill") }
            .badge(store.totalUnread)

            NavigationStack {
                ContactsView()
            }
            .tabItem { Label("通讯录", systemImage: "person.2.fill") }

            // 原来的「发现」位置改成「搜索」，内置网页浏览器
            NavigationStack {
                SearchBrowserView()
            }
            .tabItem { Label("搜索", systemImage: "magnifyingglass") }

            // 「发现」整块先隐藏（朋友圈入口暂时留在代码里，以后单独做）
            NavigationStack {
                MeView()
            }
            .tabItem { Label("我", systemImage: "person.crop.circle.fill") }
        }
        .tint(Color.weChatGreen)
    }
}

struct PlaceholderView: View {
    let title: String
    let icon: String
    let desc: String

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 52))
                .foregroundStyle(.tertiary)
            Text(desc)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            Text("测试未开放")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.weChatBackground)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
