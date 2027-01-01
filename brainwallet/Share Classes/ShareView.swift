//
//  ShareView.swift
//  brainwallet
//
//  Copyright © 2026 Grunt Software, LTD. All rights reserved.
//

import FirebaseAnalytics
import MessageUI
import SwiftUI

/// Modal for inviting someone to Brainwallet. The message comes from the Remote Config key
/// `share_message_content` and can be edited before it is copied or sent.
struct ShareView: View {

    @State
    private var message: String = ShareInvite.message

    @State
    private var isExpanded: Bool = false

    @State
    private var didCopyMessage: Bool = false

    @State
    private var shouldShowMessageComposer: Bool = false

    @State
    private var shouldShowNoMessagingApp: Bool = false

    @State
    private var isWhatsAppInstalled: Bool = false

    @FocusState
    private var keyboardFocused: Bool

    private let buttonCorner: CGFloat = 26.0
    private let buttonHeight: CGFloat = 52.0

    private var noMessagingAppTitle: String {
        String(localized: "No messaging app found. Use Copy instead.")
    }

    private var messageIsBlank: Bool {
        message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {

        /// Fills the sheet's card edge to edge, so the card's own rounded mask is the only corner.
        VStack(spacing: 16.0) {

            /// Header Group
            Text(String(localized: "Share").uppercased())
                .font(.ibmPlexSansSemiBold(size: 16.0))
                .foregroundColor(BrainwalletColor.content)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 24.0)
                .padding(.bottom, 8.0)

            /// Editable invite message
            TextEditor(text: $message)
                .font(.ibmPlexSansRegular(size: 17.0))
                .foregroundColor(BrainwalletColor.content)
                .scrollContentBackground(.hidden)
                .focused($keyboardFocused)
                .padding(12.0)
                .frame(minHeight: 140.0, maxHeight: 200.0)
                .overlay(
                    RoundedRectangle(cornerRadius: 16.0)
                        .stroke(BrainwalletColor.content.opacity(keyboardFocused ? 1.0 : 0.5), lineWidth: 1.0)
                )
                .accessibilityIdentifier("shareMessage")

            /// Copy
            Button(action: copyMessage) {
                HStack {
                    Image(systemName: "doc.on.doc")
                    Text(String(localized: "Copy"))
                        .font(.ibmPlexSansSemiBold(size: 17.0))
                }
                .foregroundColor(BrainwalletColor.content)
                .frame(maxWidth: .infinity, minHeight: buttonHeight)
                .overlay(
                    RoundedRectangle(cornerRadius: buttonCorner)
                        .stroke(BrainwalletColor.content, lineWidth: 1.0)
                )
            }
            .disabled(messageIsBlank)
            .opacity(messageIsBlank ? 0.4 : 1.0)
            .accessibilityIdentifier("buttonCopy")

            /// Messages / WhatsApp
            HStack(spacing: 16.0) {
                shareAppButton(title: "Messages", identifier: "buttonMessages", action: openMessages)

                if isWhatsAppInstalled {
                    shareAppButton(
                        title: "WhatsApp",
                        identifier: "buttonWhatsApp",
                        imageName: "whatsapp-inline",
                        action: openWhatsApp
                    )
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20.0)
        .opacity(isExpanded ? 1.0 : 0.0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(BrainwalletColor.surface)
        .contentShape(Rectangle())
        .onTapGesture { keyboardFocused = false }
        .onAppear {
            isWhatsAppInstalled = ShareInvite.isWhatsAppInstalled(canOpenURL: UIApplication.shared.canOpenURL)
            withAnimation(.easeInOut(duration: 0.2)) {
                isExpanded = true
            }
        }
        .alert(String(localized: "Copied to clipboard."), isPresented: $didCopyMessage) {
            Button(String(localized: "Ok"), role: .cancel) {}
        }
        .alert(noMessagingAppTitle, isPresented: $shouldShowNoMessagingApp) {
            Button(String(localized: "Ok"), role: .cancel) {}
        }
        .sheet(isPresented: $shouldShowMessageComposer) {
            MessageComposeView(body: message) {
                shouldShowMessageComposer = false
            }
            .ignoresSafeArea()
        }
    }

    /// App names, so they are not translated.
    private func shareAppButton(
        title: String,
        identifier: String,
        imageName: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Group {
                if let imageName {
                    Image(decorative: imageName)
                        .resizable()
                        .scaledToFit()
                        .frame(height: 26.0)
                } else {
                    Text(verbatim: title)
                        .font(.ibmPlexSansSemiBold(size: 17.0))
                        .foregroundColor(BrainwalletColor.surface)
                }
            }
            .frame(maxWidth: .infinity, minHeight: buttonHeight)
            .background(BrainwalletColor.content)
            .cornerRadius(buttonCorner)
        }
        .disabled(messageIsBlank)
        .opacity(messageIsBlank ? 0.4 : 1.0)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityIdentifier(identifier)
    }

    private func copyMessage() {
        keyboardFocused = false
        UIPasteboard.general.string = message
        didCopyMessage = true
        Analytics.logEvent("shared_tapped_message_copy", parameters: nil)
    }

    private func openMessages() {
        keyboardFocused = false
        Analytics.logEvent("shared_messages", parameters: nil)
        if MFMessageComposeViewController.canSendText() {
            shouldShowMessageComposer = true
        } else {
            shouldShowNoMessagingApp = true
        }
    }

    private func openWhatsApp() {
        keyboardFocused = false
        Analytics.logEvent("shared_whatsapp", parameters: nil)
        guard let url = ShareInvite.whatsAppURL(text: message) else {
            shouldShowNoMessagingApp = true
            return
        }
        UIApplication.shared.open(url) { opened in
            if !opened { shouldShowNoMessagingApp = true }
        }
    }
}

/// The system Messages composer, with the invite text filled in.
private struct MessageComposeView: UIViewControllerRepresentable {

    let body: String

    let onFinish: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onFinish: onFinish)
    }

    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let composer = MFMessageComposeViewController()
        composer.body = body
        composer.messageComposeDelegate = context.coordinator
        return composer
    }

    func updateUIViewController(_: MFMessageComposeViewController, context _: Context) {}

    final class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {

        let onFinish: () -> Void

        init(onFinish: @escaping () -> Void) {
            self.onFinish = onFinish
        }

        func messageComposeViewController(
            _: MFMessageComposeViewController,
            didFinishWith _: MessageComposeResult
        ) {
            onFinish()
        }
    }
}

#Preview {
    ShareView()
}
