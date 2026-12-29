import SwiftUI
import WebKit
import AIBarCore

public enum WebLoginTarget: Sendable, Equatable {
    case claudeWeb
    case claudeConsole
    case codexChatGPT
    case geminiWeb

    public static func forAccount(provider: AIProvider, planOverride: PlanTier?) -> WebLoginTarget {
        switch provider {
        case .claude:
            return planOverride == .claudeAPI ? .claudeConsole : .claudeWeb
        case .codex:
            return .codexChatGPT
        case .gemini:
            return .geminiWeb
        }
    }

    public var startURL: URL {
        switch self {
        case .claudeWeb: URL(string: "https://claude.ai/login")!
        case .claudeConsole: URL(string: "https://platform.claude.com/login")!
        case .codexChatGPT: URL(string: "https://chatgpt.com/")!
        case .geminiWeb: URL(string: "https://gemini.google.com/usage")!
        }
    }

    public var title: String {
        switch self {
        case .claudeWeb: "Claude (claude.ai)"
        case .claudeConsole: "Claude Console (platform.claude.com)"
        case .codexChatGPT: "ChatGPT / Codex (chatgpt.com)"
        case .geminiWeb: "Gemini (gemini.google.com)"
        }
    }

    func matchingCookies(from all: [HTTPCookie]) -> [HTTPCookie] {
        switch self {
        case .claudeWeb:
            return all.filter { $0.domain.contains("claude.ai") }
        case .claudeConsole:
            return all.filter { $0.domain.contains("claude.com") || $0.domain.contains("anthropic.com") }
        case .codexChatGPT:
            return all.filter { $0.domain.contains("chatgpt.com") || $0.domain.contains("openai.com") }
        case .geminiWeb:
            return all.filter { $0.domain.contains("google.com") }
        }
    }

    func isSessionAuthenticated(cookies: [HTTPCookie], currentURL: URL?) -> Bool {
        let names = Set(cookies.map(\.name))
        let host = currentURL?.host?.lowercased() ?? ""
        let path = currentURL?.path.lowercased() ?? ""

        switch self {
        case .claudeWeb:
            return names.contains("sessionKey") && host.contains("claude.ai") && !path.contains("/login")
        case .claudeConsole:
            return names.contains("sessionKey") && host.contains("claude.com") && !path.contains("/login")
        case .codexChatGPT:
            let hasSession = names.contains("__Secure-next-auth.session-token")
                || names.contains("__Secure-next-auth.session-token.0")
            return hasSession && host.contains("chatgpt.com")
        case .geminiWeb:
            let hasGoogleAuth = (names.contains("__Secure-1PSID") || names.contains("__Secure-3PSID") || names.contains("SID"))
                && (names.contains("SAPISID") || names.contains("__Secure-1PAPISID"))
            return hasGoogleAuth && host.contains("gemini.google.com")
        }
    }
}

struct WebLoginSheet: View {
    let target: WebLoginTarget
    let language: AppLanguage
    let onCaptured: (String) -> Void
    let onCancel: () -> Void

    @State private var currentURLString: String
    @State private var isLoading = true
    @State private var captureTrigger = 0
    @State private var navAction: WebNavAction?
    @State private var statusNote: String?

    init(
        target: WebLoginTarget,
        language: AppLanguage,
        onCaptured: @escaping (String) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.target = target
        self.language = language
        self.onCaptured = onCaptured
        self.onCancel = onCancel
        self.currentURLString = target.startURL.absoluteString
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top bar
            HStack(spacing: 8) {
                Button {
                    navAction = .back(UUID())
                } label: {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(.borderless)

                Button {
                    navAction = .reload(UUID())
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)

                VStack(alignment: .leading, spacing: 1) {
                    Text("\(L10n.t(.browserLoginTitle, lang: language)) · \(target.title)")
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(currentURLString)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer()

                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                }

                Button(L10n.t(.browserLoginCaptureNow, lang: language)) {
                    captureTrigger += 1
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button(L10n.t(.cancel, lang: language), action: onCancel)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)

            // Info hint strip
            HStack(spacing: 6) {
                Image(systemName: "lock.shield")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.accentColor)
                Text(statusNote ?? L10n.t(.browserLoginHint, lang: language))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.primary.opacity(0.04))

            Divider()

            IsolatedWebLoginView(
                target: target,
                captureTrigger: captureTrigger,
                navAction: navAction,
                onURLChange: { urlStr in currentURLString = urlStr },
                onLoadingChange: { loading in isLoading = loading },
                onCaptured: onCaptured,
                onEmptyCapture: {
                    statusNote = language.resolvedIsKorean
                        ? "아직 로그인 세션 쿠키가 감지되지 않았습니다. 로그인 완료 후 다시 눌러주세요."
                        : "No authenticated session cookie detected yet. Complete sign-in first."
                }
            )
        }
        .frame(width: 720, height: 640)
    }
}

private enum WebNavAction: Equatable {
    case back(UUID)
    case reload(UUID)
}

private struct IsolatedWebLoginView: NSViewRepresentable {
    let target: WebLoginTarget
    let captureTrigger: Int
    let navAction: WebNavAction?
    let onURLChange: (String) -> Void
    let onLoadingChange: (Bool) -> Void
    let onCaptured: (String) -> Void
    let onEmptyCapture: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            target: target,
            onURLChange: onURLChange,
            onLoadingChange: onLoadingChange,
            onCaptured: onCaptured,
            onEmptyCapture: onEmptyCapture
        )
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        // Fresh isolated session per login so users can sign into multiple accounts for the same provider!
        config.websiteDataStore = .nonPersistent()
        config.preferences.javaScriptCanOpenWindowsAutomatically = true

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.2 Safari/605.1.15"
        webView.load(URLRequest(url: target.startURL))

        context.coordinator.attach(webView: webView)
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        if context.coordinator.lastCaptureTrigger != captureTrigger {
            context.coordinator.lastCaptureTrigger = captureTrigger
            context.coordinator.captureCookies(force: true)
        }
        if context.coordinator.lastNavAction != navAction, let navAction {
            context.coordinator.lastNavAction = navAction
            switch navAction {
            case .back:
                if webView.canGoBack { webView.goBack() }
            case .reload:
                webView.reload()
            }
        }
    }

    static func dismantleNSView(_ nsView: WKWebView, coordinator: Coordinator) {
        coordinator.stopPolling()
        nsView.stopLoading()
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        let target: WebLoginTarget
        let onURLChange: (String) -> Void
        let onLoadingChange: (Bool) -> Void
        let onCaptured: (String) -> Void
        let onEmptyCapture: () -> Void

        weak var webView: WKWebView?
        var lastCaptureTrigger = 0
        var lastNavAction: WebNavAction?
        private var didCompleteCapture = false
        private var pollTask: Task<Void, Never>?

        init(
            target: WebLoginTarget,
            onURLChange: @escaping (String) -> Void,
            onLoadingChange: @escaping (Bool) -> Void,
            onCaptured: @escaping (String) -> Void,
            onEmptyCapture: @escaping () -> Void
        ) {
            self.target = target
            self.onURLChange = onURLChange
            self.onLoadingChange = onLoadingChange
            self.onCaptured = onCaptured
            self.onEmptyCapture = onEmptyCapture
        }

        func attach(webView: WKWebView) {
            self.webView = webView
            startPolling()
        }

        func stopPolling() {
            pollTask?.cancel()
            pollTask = nil
        }

        private func startPolling() {
            pollTask?.cancel()
            pollTask = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(1200))
                    guard !Task.isCancelled else { break }
                    self?.captureCookies(force: false)
                }
            }
        }

        func captureCookies(force: Bool) {
            guard !didCompleteCapture, let webView else { return }
            let currentURL = webView.url
            let store = webView.configuration.websiteDataStore.httpCookieStore

            store.getAllCookies { [weak self] allCookies in
                Task { @MainActor in
                    guard let self, !self.didCompleteCapture else { return }
                    let relevant = self.target.matchingCookies(from: allCookies)
                    let authenticated = self.target.isSessionAuthenticated(cookies: relevant, currentURL: currentURL)

                    if authenticated || (force && !relevant.isEmpty) {
                        // Deduplicate by cookie name keeping the most specific/latest value
                        var byName: [String: String] = [:]
                        for c in relevant {
                            byName[c.name] = c.value
                        }
                        let header = byName
                            .sorted(by: { $0.key < $1.key })
                            .map { "\($0.key)=\($0.value)" }
                            .joined(separator: "; ")
                        if !header.isEmpty {
                            self.didCompleteCapture = true
                            self.stopPolling()
                            self.onCaptured(header)
                            return
                        }
                    }

                    if force {
                        self.onEmptyCapture()
                    }
                }
            }
        }

        // MARK: - WKNavigationDelegate

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            onLoadingChange(true)
            if let url = webView.url?.absoluteString {
                onURLChange(url)
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            onLoadingChange(false)
            if let url = webView.url?.absoluteString {
                onURLChange(url)
            }
            captureCookies(force: false)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            onLoadingChange(false)
        }

        // Handle OAuth / SSO popups inside the same sheet seamlessly
        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
                webView.load(URLRequest(url: url))
            }
            return nil
        }
    }
}
