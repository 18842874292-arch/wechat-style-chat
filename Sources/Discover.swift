//
//  Discover.swift
//  发现页：朋友圈、视频号入口
//

import SwiftUI
import UIKit

struct DiscoverView: View {
    @State private var showTip = false
    @State private var tip = ""

    var body: some View {
        List {
            Section {
                NavigationLink {
                    MomentsView()
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(color: .orange, icon: "camera.fill")
                        Text("朋友圈")
                    }
                }
                .listRowBackground(Color.weChatCard)
            }

            Section {
                row(color: .red, icon: "play.rectangle.fill", title: "视频号") {
                    tip = "视频号在演示版中暂未实现"
                    showTip = true
                }
                row(color: .blue, icon: "eye.fill", title: "看一看") {
                    tip = "看一看在演示版中暂未实现"
                    showTip = true
                }
                row(color: .purple, icon: "magnifyingglass", title: "搜一搜") {
                    tip = "搜一搜在演示版中暂未实现"
                    showTip = true
                }
            }

            Section {
                row(color: .gray, icon: "person.2.fill", title: "附近的人") {
                    tip = "附近的人需要定位权限，演示版暂未开放"
                    showTip = true
                }
                row(color: .green, icon: "gamecontroller.fill", title: "游戏") {
                    tip = "游戏中心在演示版中暂未实现"
                    showTip = true
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .navigationTitle("发现")
        .alert(tip, isPresented: $showTip) {
            Button("好", role: .cancel) {}
        }
    }

    private func row(color: Color, icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                SettingsIcon(color: color, icon: icon)
                Text(title)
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

// MARK: - 朋友圈

struct MomentsView: View {
    @EnvironmentObject private var store: ChatStore

    @State private var showCompose = false
    @State private var viewerImage: UIImage?
    @State private var showViewer = false

    var body: some View {
        List {
            Section {
                VStack(spacing: 0) {
                    ZStack(alignment: .bottomTrailing) {
                        cover
                            .frame(height: 190)
                            .allowsHitTesting(false)

                        HStack(alignment: .bottom, spacing: 10) {
                            VStack(alignment: .trailing, spacing: 6) {
                                Text(store.me.name)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .allowsHitTesting(false)
                                Button {
                                    showCompose = true
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: "camera.fill")
                                        Text("发表")
                                    }
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(Color.black.opacity(0.35)))
                                    .contentShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                            AvatarView(name: store.me.name,
                                       index: store.me.avatarIndex,
                                       size: 52,
                                       imageName: store.me.avatarImage)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8.3)
                                        .stroke(Color.white.opacity(0.85), lineWidth: 1.5)
                                )
                                .allowsHitTesting(false)
                        }
                        .padding(.horizontal, 14)
                        .padding(.bottom, 4)
                    }
                    .frame(height: 190)

                    Color.clear.frame(height: 34)
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.weChatCard)
                .listRowSeparator(.hidden)
            }

            ForEach(store.moments) { moment in
                MomentCard(moment: moment) {
                    viewerImage = MediaStore.image(named: moment.media)
                    showViewer = true
                }
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                .listRowBackground(Color.weChatCard)
                .listRowSeparator(.visible)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color.weChatCard)
        .navigationTitle("朋友圈")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showCompose) {
            PostMomentView()
        }
        .fullScreenCover(isPresented: $showViewer) {
            ImageViewer(image: viewerImage)
        }
    }

    private var cover: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.22, green: 0.32, blue: 0.55),
                                    Color(red: 0.36, green: 0.58, blue: 0.73)],
                           startPoint: .topLeading,
                           endPoint: .bottomTrailing)
            Image(systemName: "mountain.2.fill")
                .font(.system(size: 54))
                .foregroundStyle(.white.opacity(0.22))
                .offset(x: -90, y: 34)
            Circle()
                .fill(Color.white.opacity(0.14))
                .frame(width: 90, height: 90)
                .offset(x: 70, y: -40)
        }
    }
}

struct MomentCard: View {
    let moment: Moment
    var onTapImage: () -> Void

    @EnvironmentObject private var store: ChatStore

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AvatarView(name: moment.author, index: moment.avatarIndex, size: 42, imageName: moment.avatarImage)

            VStack(alignment: .leading, spacing: 8) {
                Text(moment.author)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color(red: 0.32, green: 0.42, blue: 0.62))

                if !moment.text.isEmpty {
                    Text(moment.text)
                        .font(.system(size: 15))
                        .fixedSize(horizontal: false, vertical: true)
                }

                if !moment.media.isEmpty, let image = MediaStore.image(named: moment.media) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 132, height: 132)
                        .clipped()
                        .cornerRadius(4)
                        .onTapGesture { onTapImage() }
                }

                HStack(spacing: 6) {
                    Text(TimeFormat.list(moment.time))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        store.toggleLike(moment)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: moment.likedByMe ? "heart.fill" : "heart")
                                .foregroundStyle(moment.likedByMe ? Color.red : Color.secondary)
                            if moment.likes > 0 {
                                Text("\(moment.likes)")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)

                    Image(systemName: "message")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
    }
}

// MARK: - 发表朋友圈

struct PostMomentView: View {
    @EnvironmentObject private var store: ChatStore
    @EnvironmentObject private var photoLibrary: PhotoLibraryService
    @Environment(\.dismiss) private var dismiss

    @State private var text = ""
    @State private var image: UIImage?
    @State private var showPhotoPicker = false
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                TextEditor(text: $text)
                    .focused($focused)
                    .frame(minHeight: 130)
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.weChatInputField))
                    .overlay(alignment: .topLeading) {
                        if text.isEmpty {
                            Text("这一刻的想法…")
                                .font(.system(size: 15))
                                .foregroundStyle(.tertiary)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 16)
                                .allowsHitTesting(false)
                        }
                    }

                if let image {
                    ZStack(alignment: .topTrailing) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 96, height: 96)
                            .clipped()
                            .cornerRadius(6)
                        Button {
                            self.image = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 18))
                                .foregroundStyle(.white, Color.black.opacity(0.5))
                        }
                        .offset(x: 6, y: -6)
                    }
                } else {
                    Button {
                        showPhotoPicker = true
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: "plus")
                                .font(.system(size: 22))
                            Text("照片")
                                .font(.system(size: 12))
                        }
                        .foregroundStyle(.secondary)
                        .frame(width: 96, height: 96)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.weChatInputField))
                    }
                }

                Spacer()
            }
            .padding(16)
            .background(Color.weChatBackground)
            .navigationTitle("发表")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("发表") {
                        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty || image != nil else { return }
                        store.postMoment(text: trimmed, image: image)
                        dismiss()
                    }
                    .fontWeight(.medium)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && image == nil)
                }
            }
            .sheet(isPresented: $showPhotoPicker) {
                PhotoPickerView { payloads in
                    image = payloads.first.flatMap { UIImage(data: $0) }
                    showPhotoPicker = false
                }
            }
        }
    }
}
