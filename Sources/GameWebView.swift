import SwiftUI
import WebKit
import Foundation

struct GameWebView: UIViewRepresentable {
    let url: URL
    @ObservedObject var console: ConsoleModel
    var onProgress: ((Double) -> Void)?
    var onLoadSuccess: (() -> Void)?
    var onLoadFailed: ((String) -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true

        let userContentController = configuration.userContentController
        userContentController.addUserScript(
            WKUserScript(
                source: ConsoleScript.js,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )
        userContentController.add(context.coordinator, name: "console")

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        context.coordinator.webView = webView
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.allowsBackForwardNavigationGestures = false
        webView.allowsLinkPreview = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        if #available(iOS 16.4, *) {
            webView.isInspectable = true
        }
        webView.addObserver(
            context.coordinator,
            forKeyPath: #keyPath(WKWebView.estimatedProgress),
            options: .new,
            context: nil
        )

        webView.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.removeObserver(coordinator, forKeyPath: #keyPath(WKWebView.estimatedProgress))
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "console")
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        private var parent: GameWebView
        weak var webView: WKWebView?
        private var netObserver: NSObjectProtocol?

        init(_ parent: GameWebView) {
            self.parent = parent
            super.init()
            // 网络状态变化时，把事件推给 Cocos 游戏
            netObserver = NotificationCenter.default.addObserver(
                forName: NetworkMonitor.didChange,
                object: nil,
                queue: .main
            ) { [weak self] note in
                guard let self,
                      let json = note.userInfo?["json"] as? String else { return }
                self.injectNetwork(json)
            }
        }

        deinit {
            if let observer = netObserver {
                NotificationCenter.default.removeObserver(observer)
            }
        }

        /// 注入网络快照：设置 window.__cocosPlayerNetwork 并派发 cocosplayer:network 事件
        private func injectNetwork(_ json: String) {
            guard let webView else { return }
            let js = """
            (function () {
                try {
                    var detail = \(json);
                    window.__cocosPlayerNetwork = detail;
                    window.dispatchEvent(new CustomEvent('cocosplayer:network', { detail: detail }));
                } catch (e) {}
            })();
            """
            webView.evaluateJavaScript(js, completionHandler: nil)
        }

        private func currentNetworkJSON() -> String? {
            guard let data = try? JSONSerialization.data(withJSONObject: NetworkMonitor.shared.payload()) else {
                return nil
            }
            return String(data: data, encoding: .utf8)
        }

        override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
            guard keyPath == #keyPath(WKWebView.estimatedProgress),
                  let webView = object as? WKWebView else { return }
            DispatchQueue.main.async {
                self.parent.onProgress?(webView.estimatedProgress)
            }
        }

        // MARK: - WKScriptMessageHandler

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "console",
                  let body = message.body as? [String: Any],
                  let text = body["text"] as? String else { return }
            let level = body["level"] as? String ?? "log"
            DispatchQueue.main.async {
                self.parent.console.append(level: level, text: text)
            }
        }

        // MARK: - WKNavigationDelegate

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            // 页面加载完成后先同步一次网络快照
            if let json = currentNetworkJSON() {
                injectNetwork(json)
            }
            DispatchQueue.main.async {
                self.parent.onLoadSuccess?()
            }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            report(error)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            report(error)
        }

        private func report(_ error: Error) {
            let nsError = error as NSError
            guard nsError.code != NSURLErrorCancelled else { return }
            DispatchQueue.main.async {
                self.parent.onLoadFailed?(error.localizedDescription)
            }
        }

        // MARK: - WKUIDelegate

        func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler() })
            topViewController()?.present(alert, animated: true)
        }

        func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(false) })
            alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler(true) })
            topViewController()?.present(alert, animated: true)
        }

        private func topViewController() -> UIViewController? {
            var top = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap { $0.windows }
                .first { $0.isKeyWindow }?
                .rootViewController
            while let presented = top?.presentedViewController {
                top = presented
            }
            return top
        }
    }
}
