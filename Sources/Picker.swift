//
//  Picker.swift
//  从系统相册选图（首次会弹出「允许访问相册」授权框）
//

import SwiftUI
import Photos
import PhotosUI
import UIKit

struct PhotoPickerView: View {
    @EnvironmentObject private var photoLibrary: PhotoLibraryService
    @Environment(\.dismiss) private var dismiss

    var onSend: ([Data]) -> Void

    @State private var selected: Set<String> = []
    @State private var sending = false

    private let columns = [GridItem(.flexible(), spacing: 2),
                           GridItem(.flexible(), spacing: 2),
                           GridItem(.flexible(), spacing: 2),
                           GridItem(.flexible(), spacing: 2)]

    var body: some View {
        NavigationStack {
            Group {
                switch photoLibrary.status {
                case .authorized:
                    photoGrid
                case .limited:
                    VStack(spacing: 0) {
                        HStack(spacing: 8) {
                            Image(systemName: "info.circle")
                                .foregroundStyle(.orange)
                            Text("你只允许访问部分照片")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("管理") {
                                presentLimitedOptions()
                            }
                            .font(.system(size: 12, weight: .medium))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.orange.opacity(0.12))
                        photoGrid
                    }
                case .denied, .restricted:
                    permissionDenied
                default:
                    permissionRequest
                }
            }
            .navigationTitle("照片")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        sendSelected()
                    } label: {
                        if sending {
                            ProgressView()
                        } else {
                            Text(selected.isEmpty ? "发送" : "发送(\(selected.count))")
                                .fontWeight(.medium)
                        }
                    }
                    .disabled(selected.isEmpty || sending)
                }
            }
        }
        .onAppear {
            photoLibrary.refreshStatus()
        }
    }

    private var photoGrid: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(photoLibrary.items) { item in
                    Color(uiColor: .secondarySystemBackground)
                        .overlay(
                            Image(uiImage: item.image)
                                .resizable()
                                .scaledToFill()
                        )
                        .aspectRatio(1, contentMode: .fit)
                        .clipped()
                        .overlay {
                            if selected.contains(item.id) {
                                Color.black.opacity(0.22)
                            }
                        }
                        .overlay(alignment: .bottomTrailing) {
                            if selected.contains(item.id) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 19))
                                    .foregroundStyle(Color.weChatGreen, .white)
                                    .padding(6)
                            }
                        }
                        .overlay(alignment: .topLeading) {
                            if selected.contains(item.id) {
                                Text("\(pickerIndex(for: item))")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 18, height: 18)
                                    .background(Circle().fill(Color.weChatGreen))
                                    .padding(5)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            toggle(item)
                        }
                }
            }

            if photoLibrary.isLoading {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("正在读取相册…")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 20)
            }

            if !photoLibrary.isLoading && photoLibrary.items.isEmpty {
                Text("相册里还没有照片")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 40)
            }
        }
    }

    private var permissionRequest: some View {
        VStack(spacing: 16) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 54))
                .foregroundStyle(.tertiary)
            Text("需要访问你的相册，用于选择照片发送到聊天")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            Button {
                Task {
                    await photoLibrary.requestAccess()
                }
            } label: {
                Text("允许访问相册")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 26)
                    .padding(.vertical, 11)
                    .background(Capsule().fill(Color.weChatGreen))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var permissionDenied: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.fill")
                .font(.system(size: 50))
                .foregroundStyle(.tertiary)
            Text("相册权限已关闭")
                .font(.system(size: 17, weight: .medium))
            Text("请在系统设置里允许「星结」访问照片，然后再回来选择。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: {
                Text("去设置")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 26)
                    .padding(.vertical, 11)
                    .background(Capsule().fill(Color.weChatGreen))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func toggle(_ item: PhotoItem) {
        if selected.contains(item.id) {
            selected.remove(item.id)
        } else {
            guard selected.count < 9 else { return }
            selected.insert(item.id)
        }
    }

    private func pickerIndex(for item: PhotoItem) -> Int {
        let ordered = photoLibrary.items.filter { selected.contains($0.id) }
        return (ordered.firstIndex(where: { $0.id == item.id }) ?? 0) + 1
    }

    private func sendSelected() {
        guard !selected.isEmpty else { return }
        sending = true
        let chosen = photoLibrary.items.filter { selected.contains($0.id) }

        Task {
            // 直接把相册原图的字节交出去，不再解码后二次压成 JPEG（发糊的根源就在这）
            var payloads: [Data] = []
            for item in chosen {
                if let data = await photoLibrary.fullImageData(from: item.asset) {
                    payloads.append(data)
                } else if let image = await photoLibrary.fullImage(from: item.asset),
                          let data = image.jpegData(compressionQuality: 0.92) {
                    payloads.append(data)
                }
            }
            await MainActor.run {
                sending = false
                if !payloads.isEmpty {
                    onSend(payloads)
                }
            }
        }
    }

    private func presentLimitedOptions() {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else { return }
        PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: root)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            photoLibrary.load()
        }
    }
}
