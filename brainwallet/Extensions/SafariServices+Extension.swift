import Foundation
import SafariServices
import SwiftUI
import UIKit
import WebKit
import FirebaseAnalytics
import BrainwalletiOSPrivateGeneralPurpose

struct WebView: UIViewRepresentable {

    let url: URL

    @Binding
    var scrollToSignup: Bool

    @State
    private
    var didStartEditing: Bool = false

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let contentController = WKUserContentController()
        contentController.add(context.coordinator,
                              name: BitrefillHandler.messageName)

        let config = WKWebViewConfiguration()
        config.userContentController = contentController
        // MoonPay's widget needs inline media for its camera steps
        config.allowsInlineMediaPlayback = true

        let webview = EmbeddedWebView(frame: CGRect.zero,
                                      configuration: config,
                                      didStartEditing: $didStartEditing)
        webview.navigationDelegate = context.coordinator
        webview.uiDelegate = context.coordinator
        var request = URLRequest(url: url)

        #if targetEnvironment(simulator)
        request.assumesHTTP3Capable = false
        #endif

        webview.load(request)
        return webview
    }

    func updateUIView(_ webview: WKWebView, context _: Context) {

        webview.endEditing(true)
        if scrollToSignup {
            let point = CGPoint(x: 0,
                                y: webview.scrollView.contentSize.height - webview.frame.size.height / 2)

            webview.scrollView.setContentOffset(point, animated: true)
            DispatchQueue.main.async {
                self.scrollToSignup = false
            }
        }
    }


    // MARK: - Coordinator
    class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler, WKUIDelegate {

        // MARK: - WKUIDelegate
        // Brainwallet never uses the microphone, so no page gets it: refuse microphone requests
        // (alone or with the camera) here, before iOS is asked. A camera-only request goes ahead
        // as normal, for MoonPay's document and selfie steps.
        func webView(_ webView: WKWebView,
                     requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                     initiatedByFrame frame: WKFrameInfo,
                     type: WKMediaCaptureType,
                     decisionHandler: @escaping (WKPermissionDecision) -> Void) {
            decisionHandler(type == .camera ? .prompt : .deny)
        }


        // MARK: - WKNavigationDelegate
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            let messageScript = """
            (function() {
                if (window.__bwBitrefillBridge) { return; }
                window.__bwBitrefillBridge = true;
                window.addEventListener('message', function(event) {
                    try {
                        var host = new URL(event.origin).hostname;
                        if (host !== 'bitrefill.com' && !host.endsWith('.bitrefill.com')) { return; }
                        var data = typeof event.data === 'string' ? JSON.parse(event.data) : event.data;
                        window.webkit.messageHandlers.\(BitrefillHandler.messageName).postMessage(
                            JSON.stringify({ origin: event.origin, data: data }));
                    } catch (e) {
                        console.log('Bitrefill bridge: unreadable message', e);
                    }
                });
            })();
            """
            webView.evaluateJavaScript(messageScript, completionHandler: nil)
        }
        // MARK: - WKScriptMessageHandler
        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            guard message.name == BitrefillHandler.messageName,
                let bodyString = message.body as? String,
                let payload = bodyString.data(using: .utf8) else { return }
                let securityOrigin = message.frameInfo.securityOrigin
                let frameOrigin = "\(securityOrigin.protocol)://\(securityOrigin.host)"
                let event = BitrefillHandler.shared.shopData(payload, frameOrigin: frameOrigin)
                if event == .invoiceCreated {
                    Analytics.logEvent("user_shop_invoice_created", parameters: nil)
                }
        }
    }
}

class EmbeddedWebView: WKWebView, WKNavigationDelegate {
    @Binding var didStartEditing: Bool
    let activityIndicator = UIActivityIndicatorView(style: .large)

    init(frame: CGRect, configuration: WKWebViewConfiguration, didStartEditing: Binding<Bool>) {
        _didStartEditing = didStartEditing
        super.init(frame: frame, configuration: configuration)
        navigationDelegate = self
        activityIndicator.translatesAutoresizingMaskIntoConstraints = false
        activityIndicator.startAnimating()
        self.addSubview(activityIndicator)
        NSLayoutConstraint.activate([
            activityIndicator.centerXAnchor.constraint(equalTo: self.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: self.centerYAnchor)
        ])
        delay(2.5) {
            self.activityIndicator.stopAnimating()
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    override var intrinsicContentSize: CGSize { scrollView.contentSize }

}
