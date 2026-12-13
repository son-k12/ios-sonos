import SwiftUI
import WebKit

struct BrowserRootView: View {
    @EnvironmentObject var store: BrowserStore
    @EnvironmentObject var vpnManager: SonOsVPNManager

    @State private var addressText: String = ""
    @State private var showTabSwitcher: Bool = false
    @State private var showAaMenu: Bool = false
    @State private var showSettings: Bool = false
    @State private var canGoBack: Bool = false
    @State private var canGoForward: Bool = false
    @State private var reloadToken: UUID = UUID()
    @State private var pageError: (BrowserLoadErrorType, String)?

    var body: some View {
        VStack(spacing: 0) {
            if store.settings.toolbarPosition == .top {
                addressToolbar
            }

            ZStack {
                if let tab = store.activeTab, !tab.urlString.isEmpty, let url = URL(string: tab.urlString) {
                    SonOsWebView(
                        url: url,
                        tab: tab,
                        settings: store.settings,
                        reloadToken: reloadToken,
                        canGoBack: $canGoBack,
                        canGoForward: $canGoForward,
                        onTitleChange: { newTitle in
                            if let idx = store.tabs.firstIndex(where: { $0.id == tab.id }) {
                                store.tabs[idx].title = newTitle
                            }
                        },
                        onRedirectBlocked: { blockedURL in
                            store.pendingRedirectURL = blockedURL
                        },
                        onSmartAppLink: { targetURL, rule in
                            store.pendingSmartLink = (targetURL, rule)
                        },
                        onError: { errType, msg in
                            pageError = (errType, msg)
                        }
                    )
                } else {
                    StartPageView(onSelectURL: { urlStr in
                        addressText = urlStr
                        store.navigateActiveTab(input: urlStr)
                    })
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if store.settings.toolbarPosition == .bottom {
                addressToolbar
            }
        }
        .sheet(isPresented: $showAaMenu) {
            AaPageMenuSheet()
        }
        .sheet(isPresented: $showTabSwitcher) {
            TabSwitcherSheet()
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .alert("Ngăn tự động chuyển hướng", isPresented: Binding(
            get: { store.pendingRedirectURL != nil },
            set: { if !$0 { store.pendingRedirectURL = nil } }
        )) {
            Button("Chặn", role: .cancel) { store.pendingRedirectURL = nil }
            Button("Tin cậy & Mở") {
                if let url = store.pendingRedirectURL {
                    if let host = url.host {
                        store.settings.trustedRedirectDomains.append(host)
                    }
                    store.navigateActiveTab(input: url.absoluteString)
                }
                store.pendingRedirectURL = nil
            }
        } message: {
            Text("Website đang cố chuyển hướng tới \(store.pendingRedirectURL?.absoluteString ?? "").")
        }
        .confirmationDialog("Mở liên kết bằng ứng dụng?", isPresented: Binding(
            get: { store.pendingSmartLink != nil },
            set: { if !$0 { store.pendingSmartLink = nil } }
        )) {
            if let (url, rule) = store.pendingSmartLink {
                Button("Luôn mở bằng \(rule.appName)") {
                    store.updateSmartAppPreference(ruleID: rule.id, preference: .alwaysApp)
                    if let ext = SmartAppLinkRouter.shared.buildExternalURL(from: url, rule: rule) {
                        UIApplication.shared.open(ext)
                    }
                    store.pendingSmartLink = nil
                }
                Button("Luôn mở bằng SonOs") {
                    store.updateSmartAppPreference(ruleID: rule.id, preference: .alwaysSonOs)
                    store.pendingSmartLink = nil
                }
                Button("Hủy", role: .cancel) {
                    store.pendingSmartLink = nil
                }
            }
        }
    }

    private var addressToolbar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Button { showAaMenu = true } label: {
                    Text("Aa")
                        .font(.system(size: 15, weight: .semibold))
                }
                TextField("Tìm kiếm Google hoặc nhập URL", text: $addressText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .keyboardType(.URL)
                    .submitLabel(.go)
                    .onSubmit {
                        pageError = nil
                        store.navigateActiveTab(input: addressText)
                    }
                Button { reloadToken = UUID() } label: {
                    Image(systemName: "arrow.clockwise")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            HStack {
                Button { } label: { Image(systemName: "chevron.left") }.disabled(!canGoBack)
                Spacer()
                Button { } label: { Image(systemName: "chevron.right") }.disabled(!canGoForward)
                Spacer()
                Button { showSettings = true } label: { Image(systemName: "slider.horizontal.3") }
                Spacer()
                Button { showTabSwitcher = true } label: {
                    Label("\(store.tabs.count)", systemImage: "square.on.square")
                }
            }
            .padding(.horizontal, 20)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.bar)
    }
}

struct StartPageView: View {
    @EnvironmentObject var store: BrowserStore
    let onSelectURL: (String) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("SonOs")
                    .font(.system(size: 34, weight: .bold))
                Text("Yêu thích")
                    .font(.headline)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: 16) {
                    ForEach(store.bookmarks) { item in
                        Button {
                            onSelectURL(item.urlString)
                        } label: {
                            VStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(Color.secondary.opacity(0.12))
                                    .frame(width: 56, height: 56)
                                    .overlay(Text(String(item.title.prefix(1))).font(.title2.bold()))
                                Text(item.title)
                                    .font(.caption)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                if !store.history.isEmpty {
                    Text("Lịch sử gần đây")
                        .font(.headline)
                    ForEach(store.history.prefix(6)) { entry in
                        Button {
                            onSelectURL(entry.urlString)
                        } label: {
                            VStack(alignment: .leading) {
                                Text(entry.title).font(.subheadline)
                                Text(entry.urlString).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
    }
}

struct AaPageMenuSheet: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let idx = store.tabs.firstIndex(where: { $0.id == store.activeTabID }) {
                    Section("Hiển thị trang") {
                        Stepper("Cỡ chữ: \(Int(store.tabs[idx].fontScale * 100))%", value: $store.tabs[idx].fontScale, in: 0.75...1.6, step: 0.1)
                        Toggle("Chế độ đọc (Reader Mode)", isOn: $store.tabs[idx].isReaderMode)
                        Toggle("Ẩn thành phần gây mất tập trung", isOn: $store.tabs[idx].hideDistractions)
                        Toggle("Chế độ Máy tính / Máy tính bảng", isOn: $store.tabs[idx].desktopMode)
                    }
                    Section("Bảo mật & Quyền") {
                        LabeledContent("HTTPS-First", value: store.settings.httpsFirst ? "Đang bật" : "Tắt")
                        LabeledContent("AdBlock Pro", value: store.settings.adBlockEnabled ? "Hoạt động" : "Tắt")
                    }
                }
            }
            .navigationTitle("Tùy chọn trang (Aa)")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Xong") {
                        store.saveAll()
                        dismiss()
                    }
                }
            }
        }
    }
}

struct TabSwitcherSheet: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.tabs) { tab in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(tab.title).font(.headline)
                            Text(tab.urlString.isEmpty ? "Trang bắt đầu" : tab.urlString)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if tab.isPrivate {
                            Text("Ẩn danh").font(.caption).foregroundStyle(.blue)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        store.activeTabID = tab.id
                        dismiss()
                    }
                }
                .onDelete { indexSet in
                    indexSet.forEach { store.closeTab(store.tabs[$0].id) }
                }
            }
            .navigationTitle("Quản lý Tab (\(store.tabs.count))")
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button("Tab mới") {
                        store.openNewTab(isPrivate: false)
                        dismiss()
                    }
                    Button("Ẩn danh") {
                        store.openNewTab(isPrivate: true)
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }
}

struct SonOsWebView: UIViewRepresentable {
    let url: URL
    let tab: BrowserTab
    let settings: SonOsSettings
    let reloadToken: UUID
    @Binding var canGoBack: Bool
    @Binding var canGoForward: Bool
    let onTitleChange: (String) -> Void
    let onRedirectBlocked: (URL) -> Void
    let onSmartAppLink: (URL, SmartAppRule) -> Void
    let onError: (BrowserLoadErrorType, String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = tab.isPrivate ? .nonPersistent() : .default()
        config.allowsInlineMediaPlayback = true

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator

        if settings.adBlockEnabled {
            AdBlockProEngine.shared.compileRules(exceptions: settings.adBlockExceptions) { ruleList in
                if let ruleList {
                    webView.configuration.userContentController.add(ruleList)
                }
            }
        }
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if tab.desktopMode {
            webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_5) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Safari/605.1.15"
        } else {
            webView.customUserAgent = nil
        }

        if webView.url != url {
            webView.load(URLRequest(url: url))
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        let parent: SonOsWebView
        init(_ parent: SonOsWebView) { self.parent = parent }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let targetURL = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            if parent.settings.phishingProtection && SecurityCore.shared.isPotentialPhishingOrMalware(targetURL) {
                parent.onError(.phishingBlocked, "Website có dấu hiệu lừa đảo.")
                decisionHandler(.cancel)
                return
            }

            if parent.settings.blockAutoRedirects &&
                SecurityCore.shared.isSuspiciousRedirect(from: webView.url?.host, to: targetURL, trustedDomains: parent.settings.trustedRedirectDomains) {
                parent.onRedirectBlocked(targetURL)
                decisionHandler(.cancel)
                return
            }

            let decision = SmartAppLinkRouter.shared.evaluate(url: targetURL, rules: parent.settings.smartAppRules, enabled: parent.settings.smartAppLinkEnabled)
            switch decision {
            case .openInExternalApp(let appURL, _):
                UIApplication.shared.open(appURL)
                decisionHandler(.cancel)
                return
            case .promptUser(let rawURL, let rule):
                parent.onSmartAppLink(rawURL, rule)
            case .openInSonOs:
                break
            }

            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            parent.canGoBack = webView.canGoBack
            parent.canGoForward = webView.canGoForward
            parent.onTitleChange(webView.title ?? webView.url?.host ?? "Trang web")
            let scale = Int(parent.tab.fontScale * 100)
            webView.evaluateJavaScript("document.body.style.webkitTextSizeAdjust = '\(scale)%';")
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            let (errType, message) = SecurityCore.shared.classifyError(error as NSError)
            parent.onError(errType, message)
        }
    }
}
