//
//  Browser.swift
//  「搜索」栏目：内置网页浏览器（搜关键词 / 输网址 / 浏览网页）
//

import SwiftUI
import UIKit
import WebKit

// MARK: - 浏览器状态

final class BrowserModel: ObservableObject {
    @Published var address: String = ""
    @Published var canGoBack: Bool = false
    @Published var canGoForward: Bool = false
    @Published var isLoading: Bool = false
    @Published var pageTitle: String = ""
    @Published var errorMessage: String?

    var pendingURL: URL?
    weak var webView: WKWebView?

    func open(_ url: URL) {
        pendingURL = url
        address = url.absoluteString
        pageTitle = ""
    }

    func goBack() { webView?.goBack() }
    func goForward() { webView?.goForward() }
    func reload() { webView?.reload() }
    func stop() { webView?.stopLoading() }
}

// MARK: - WKWebView 容器

struct BrowserWebView: UIViewRepresentable {
    let model: BrowserModel

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.keyboardDismissMode = .onDrag
        model.webView = webView

        if let url = model.pendingURL {
            webView.load(URLRequest(url: url))
            model.pendingURL = nil
        }
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if let url = model.pendingURL {
            webView.load(URLRequest(url: url))
            model.pendingURL = nil
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

    final class Coordinator: NSObject, WKNavigationDelegate {
        private let model: BrowserModel

        init(model: BrowserModel) {
            self.model = model
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            model.isLoading = true
            model.canGoBack = webView.canGoBack
            model.canGoForward = webView.canGoForward
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            model.isLoading = false
            if let url = webView.url, !url.absoluteString.isEmpty {
                model.address = url.absoluteString
            }
            model.pageTitle = webView.title ?? ""
            model.canGoBack = webView.canGoBack
            model.canGoForward = webView.canGoForward
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            model.isLoading = false
            model.errorMessage = "加载失败：\(error.localizedDescription)"
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            model.isLoading = false
            let nsError = error as NSError
            if nsError.code == NSURLErrorAppTransportSecurityRequiresSecureConnection {
                model.errorMessage = "这个地址是 http，系统不让在 App 内打开。点下面「用 Safari 打开」就行。"
            } else if nsError.code != NSURLErrorCancelled {
                model.errorMessage = "打不开：\(error.localizedDescription)"
            }
        }
    }
}

// MARK: - 搜索页

struct SearchBrowserView: View {
    @StateObject private var model = BrowserModel()
    @State private var query = ""
    @State private var showShare = false
    @FocusState private var searchFocused: Bool

    private let shortcuts: [(name: String, icon: String, color: Color, url: String)] = [
        ("百度", "magnifyingglass", .blue, "https://www.baidu.com"),
        ("必应", "globe", .teal, "https://cn.bing.com"),
        ("B 站", "play.rectangle.fill", .pink, "https://www.bilibili.com"),
        ("知乎", "questionmark.bubble.fill", .indigo, "https://www.zhihu.com"),
        ("微博", "text.bubble.fill", .orange, "https://m.weibo.cn"),
        ("GitHub", "chevron.left.forwardslash.chevron.right", .gray, "https://github.com"),
        ("淘宝", "cart.fill", .red, "https://www.taobao.com"),
        ("AstrBot", "sparkles", .green, "http://192.168.1.38:6185")
    ]

    var body: some View {
        VStack(spacing: 0) {
            searchBar

            if model.address.isEmpty {
                home
            } else {
                BrowserWebView(model: model)
                    .overlay(alignment: .top) {
                        if model.isLoading {
                            ProgressView()
                                .tint(Color.weChatGreen)
                                .scaleEffect(0.8)
                                .padding(.top, 4)
                        }
                    }
                bottomBar
            }
        }
        .background(Color.weChatBackground)
        .navigationTitle("搜索")
        .navigationBarTitleDisplayMode(.inline)
        .alert("网页打不开", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("用 Safari 打开") {
                if let url = URL(string: model.address) {
                    UIApplication.shared.open(url)
                }
            }
            Button("知道了", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
        .sheet(isPresented: $showShare) {
            if let url = URL(string: model.address) {
                ShareSheet(items: [url])
            }
        }
    }

    // MARK: 搜索栏

    private var searchBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                TextField(model.address.isEmpty ? "搜索或输入网址" : "输入新的网址", text: $query)
                    .focused($searchFocused)
                    .font(.system(size: 14))
                    .keyboardType(.webSearch)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit { submit() }
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(.tertiary)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.weChatInputField))

            Button {
                submit()
            } label: {
                Text("打开")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.weChatGreen))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.weChatBar)
        .overlay(alignment: .bottom) { Divider() }
    }

    // MARK: 首页

    private var home: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("星结 · 搜索")
                        .font(.system(size: 26, weight: .bold))
                    Text("输关键词直接搜，输网址（如 github.com）直接打开网页。")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 14)

                VStack(alignment: .leading, spacing: 10) {
                    Text("常用站点")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()),
                                            GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(shortcuts, id: \.name) { item in
                            Button {
                                if let url = URL(string: item.url) {
                                    model.open(url)
                                }
                            } label: {
                                VStack(spacing: 7) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(item.color.opacity(0.14))
                                        Image(systemName: item.icon)
                                            .font(.system(size: 18, weight: .medium))
                                            .foregroundStyle(item.color)
                                    }
                                    .frame(height: 48)
                                    Text(item.name)
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.weChatCard))

                VStack(alignment: .leading, spacing: 8) {
                    Text("说明")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text("这是 App 内置的网页浏览器，不跳出星结。https 站点都能正常打开；http 站点被系统限制时，会给你「用 Safari 打开」的按钮。")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 20)
            }
            .padding(.horizontal, 14)
        }
    }

    // MARK: 底部工具栏

    private var bottomBar: some View {
        HStack(spacing: 0) {
            toolButton("chevron.left", enabled: model.canGoBack) { model.goBack() }
            toolButton("chevron.right", enabled: model.canGoForward) { model.goForward() }
            toolButton(model.isLoading ? "xmark" : "arrow.clockwise", enabled: true) {
                if model.isLoading { model.stop() } else { model.reload() }
            }
            toolButton("safari", enabled: !model.address.isEmpty) {
                if let url = URL(string: model.address) {
                    UIApplication.shared.open(url)
                }
            }
            toolButton("square.and.arrow.up", enabled: !model.address.isEmpty) { showShare = true }
            toolButton("house", enabled: true) {
                model.address = ""
                query = ""
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color.weChatBar)
        .overlay(alignment: .top) { Divider() }
    }

    private func toolButton(_ icon: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundStyle(enabled ? Color.primary : Color.secondary.opacity(0.35))
                .frame(maxWidth: .infinity, minHeight: 34)
        }
        .disabled(!enabled)
    }

    // MARK: 输入处理

    private func submit() {
        guard let url = makeURL(query) else { return }
        searchFocused = false
        model.open(url)
        query = ""
    }

    private func makeURL(_ raw: String) -> URL? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        let lower = text.lowercased()
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") {
            return URL(string: text)
        }

        if text.contains(" ") || text.range(of: "[\u{4e00}-\u{9fa5}]", options: .regularExpression) != nil {
            return searchURL(text)
        }

        if text.contains(".") {
            return URL(string: "https://" + text)
        }

        return searchURL(text)
    }

    private func searchURL(_ text: String) -> URL? {
        let encoded = text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? text
        return URL(string: "https://cn.bing.com/search?q=\(encoded)")
    }
}

// MARK: - 说明
