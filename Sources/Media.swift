//
//  Media.swift
//  媒体存储、相册权限与读取、录音播放、拍照、图片预览
//

import SwiftUI
import UIKit
import Photos
import AVFoundation

// MARK: - 本地文件存储

enum MediaStore {
    static var docs: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static var mediaDir: URL {
        let dir = docs.appendingPathComponent("Media", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    @discardableResult
    static func save(_ image: UIImage) -> String {
        let name = UUID().uuidString + ".jpg"
        if let data = image.jpegData(compressionQuality: 0.92) {
            try? data.write(to: mediaDir.appendingPathComponent(name), options: .atomic)
        }
        return name
    }

    /// 原样保存字节，不做二次压缩（相册原图 / 服务器下载的表情包走这里，画质无损）
    @discardableResult
    static func saveData(_ data: Data) -> String {
        let ext: String
        if data.starts(with: [0x89, 0x50, 0x4E, 0x47]) {
            ext = "png"
        } else if data.count > 12, String(data: data.prefix(12).suffix(8), encoding: .ascii)?.contains("ftyp") == true {
            ext = "heic"
        } else if data.starts(with: [0x47, 0x49, 0x46]) {
            ext = "gif"
        } else {
            ext = "jpg"
        }
        let name = UUID().uuidString + "." + ext
        try? data.write(to: mediaDir.appendingPathComponent(name), options: .atomic)
        return name
    }

    static func image(named name: String) -> UIImage? {
        guard !name.isEmpty else { return nil }
        return UIImage(contentsOfFile: mediaDir.appendingPathComponent(name).path)
    }

    @discardableResult
    static func saveAudio(from url: URL) -> String {
        let name = UUID().uuidString + ".m4a"
        try? FileManager.default.copyItem(at: url, to: mediaDir.appendingPathComponent(name))
        return name
    }

    static func url(for name: String) -> URL {
        mediaDir.appendingPathComponent(name)
    }

    static func remove(named name: String) {
        guard !name.isEmpty else { return }
        try? FileManager.default.removeItem(at: mediaDir.appendingPathComponent(name))
    }

    /// 媒体目录占用大小，用于备份页展示
    static func sizeText() -> String {
        let files = (try? FileManager.default.contentsOfDirectory(at: mediaDir,
                                                                  includingPropertiesForKeys: [.fileSizeKey])) ?? []
        let total = files.reduce(Int64(0)) { partial, url in
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            return partial + Int64(size)
        }
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: total)
    }

    /// 生成一张演示用图片（首次启动时写入），让聊天里能看到图片消息的样子
    static func makeDemoImage() -> String {
        let size = CGSize(width: 900, height: 1200)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { ctx in
            let colors = [
                UIColor(red: 0.31, green: 0.64, blue: 0.94, alpha: 1).cgColor,
                UIColor(red: 0.55, green: 0.40, blue: 0.88, alpha: 1).cgColor
            ]
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                         colors: colors as CFArray,
                                         locations: [0, 1]) {
                ctx.cgContext.drawLinearGradient(gradient,
                                                 start: .zero,
                                                 end: CGPoint(x: size.width, y: size.height),
                                                 options: [])
            }
            let text = "示例照片"
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 72, weight: .semibold),
                .foregroundColor: UIColor.white.withAlphaComponent(0.92)
            ]
            let string = NSAttributedString(string: text, attributes: attributes)
            let textSize = string.size()
            string.draw(at: CGPoint(x: (size.width - textSize.width) / 2,
                                    y: (size.height - textSize.height) / 2))
        }
        return save(image)
    }
}

// MARK: - 相册

struct PhotoItem: Identifiable, Equatable {
    let id: String
    let asset: PHAsset
    let image: UIImage

    static func == (lhs: PhotoItem, rhs: PhotoItem) -> Bool { lhs.id == rhs.id }
}

@MainActor
final class PhotoLibraryService: ObservableObject {
    @Published var status: PHAuthorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    @Published var items: [PhotoItem] = []
    @Published var isLoading = false

    var isAuthorized: Bool { status == .authorized || status == .limited }

    func refreshStatus() {
        status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        if isAuthorized {
            load()
        }
    }

    func requestAccess() async {
        let newStatus = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        status = newStatus
        if newStatus == .authorized || newStatus == .limited {
            load()
        }
    }

    func load(limit: Int = 400) {
        guard isAuthorized, !isLoading else { return }
        isLoading = true

        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.fetchLimit = limit
        let assets = PHAsset.fetchAssets(with: .image, options: options)
        let total = min(assets.count, limit)

        Task.detached(priority: .userInitiated) { [weak self] in
            let manager = PHImageManager.default()
            let requestOptions = PHImageRequestOptions()
            requestOptions.isSynchronous = true
            requestOptions.deliveryMode = .fastFormat
            requestOptions.resizeMode = .fast
            requestOptions.isNetworkAccessAllowed = true

            var result: [PhotoItem] = []
            result.reserveCapacity(total)

            for index in 0..<total {
                let asset = assets.object(at: index)
                var thumb: UIImage?
                manager.requestImage(for: asset,
                                     targetSize: CGSize(width: 280, height: 280),
                                     contentMode: .aspectFill,
                                     options: requestOptions) { image, _ in
                    thumb = image
                }
                if let thumb {
                    result.append(PhotoItem(id: asset.localIdentifier, asset: asset, image: thumb))
                }
            }

            await MainActor.run {
                self?.items = result
                self?.isLoading = false
            }
        }
    }

    /// 取相册原图的原始字节（不转码，保住画质）
    func fullImageData(from asset: PHAsset) async -> Data? {
        await withCheckedContinuation { continuation in
            let options = PHImageRequestOptions()
            options.isNetworkAccessAllowed = true
            options.deliveryMode = .highQualityFormat
            options.resizeMode = .none
            PHImageManager.default().requestImageDataAndOrientation(for: asset, options: options) { data, _, _, _ in
                continuation.resume(returning: data)
            }
        }
    }

    func fullImage(from asset: PHAsset) async -> UIImage? {
        guard let data = await fullImageData(from: asset) else { return nil }
        return UIImage(data: data)
    }
}

// MARK: - 录音 / 播放

@MainActor
final class AudioService: NSObject, ObservableObject {
    @Published var isRecording = false
    @Published var recordingTime: Double = 0
    @Published var playingID: UUID?

    private var recorder: AVAudioRecorder?
    private var player: AVAudioPlayer?
    private var timer: Timer?
    private var currentFile: URL?
    private var stopTask: Task<Void, Never>?

    func requestPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    func startRecording() {
        guard !isRecording else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
        try? session.setActive(true)

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("record_\(UUID().uuidString).m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44_100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
        ]
        guard let newRecorder = try? AVAudioRecorder(url: url, settings: settings) else { return }
        newRecorder.record()

        recorder = newRecorder
        currentFile = url
        isRecording = true
        recordingTime = 0
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.recordingTime = self.recorder?.currentTime ?? 0
            }
        }
    }

    func stopRecording() -> (url: URL, duration: Double)? {
        guard let recorder, recorder.isRecording else {
            reset()
            return nil
        }
        let duration = recorder.currentTime
        recorder.stop()
        let url = recorder.url
        reset()
        return (url, duration)
    }

    func cancelRecording() {
        recorder?.stop()
        if let file = currentFile {
            try? FileManager.default.removeItem(at: file)
        }
        reset()
    }

    private func reset() {
        timer?.invalidate()
        timer = nil
        recorder = nil
        currentFile = nil
        isRecording = false
        recordingTime = 0
    }

    func play(message: Message) {
        if playingID == message.id {
            stop()
            return
        }
        guard !message.media.isEmpty else { return }
        let url = MediaStore.url(for: message.media)
        guard FileManager.default.fileExists(atPath: url.path) else { return }

        player?.stop()
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default)
        try? session.setActive(true)

        guard let newPlayer = try? AVAudioPlayer(contentsOf: url) else { return }
        newPlayer.play()
        player = newPlayer
        playingID = message.id

        stopTask?.cancel()
        let seconds = max(newPlayer.duration, 0.3)
        stopTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000) + 100_000_000)
            guard let self, !Task.isCancelled else { return }
            if self.playingID == message.id {
                self.stop()
            }
        }
    }

    func stop() {
        player?.stop()
        player = nil
        playingID = nil
        stopTask?.cancel()
    }
}

// MARK: - 相机（也可从相册选，模拟器没有相机）

struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let parent: CameraPicker

        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImage(image)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

// MARK: - 图片查看

struct ImageViewer: View {
    let image: UIImage?

    @Environment(\.dismiss) private var dismiss
    @State private var saved = false
    @State private var showAlert = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let image {
                // 小图不放大：表情包本来就只有几百像素，硬拉到全屏会糊成一团
                let screenScale = UIScreen.main.scale
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: image.size.width * image.scale / screenScale,
                           maxHeight: image.size.height * image.scale / screenScale)
                    .padding(.horizontal, 6)
            } else {
                Text("图片不存在")
                    .foregroundStyle(.white.opacity(0.7))
            }

            VStack {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(Circle().fill(Color.white.opacity(0.16)))
                    }
                    .padding(.trailing, 18)
                    .padding(.top, 12)
                }
                Spacer()
                if image != nil {
                    Button {
                        saveToAlbum()
                    } label: {
                        Label(saved ? "已保存到相册" : "保存到相册", systemImage: "square.and.arrow.down")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 11)
                            .background(Capsule().fill(Color.white.opacity(0.18)))
                    }
                    .padding(.bottom, 34)
                }
            }
        }
        .statusBarHidden(true)
        .alert("已保存到相册", isPresented: $showAlert) {
            Button("好", role: .cancel) {}
        }
    }

    private func saveToAlbum() {
        guard let image else { return }
        Task {
            let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            guard status == .authorized || status == .limited else { return }
            do {
                try await PHPhotoLibrary.shared().performChanges {
                    PHAssetChangeRequest.creationRequestForAsset(from: image)
                }
                saved = true
                showAlert = true
            } catch {
                saved = false
            }
        }
    }
}
