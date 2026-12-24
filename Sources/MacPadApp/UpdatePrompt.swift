import AppKit
import Sparkle
import SwiftUI

/// Tells the user about a new version. Sparkle's own window opens behind
/// other apps when a menu bar app checks by itself.
@MainActor
final class UpdatePrompt: NSObject, SPUUpdaterDelegate, @preconcurrency SPUStandardUserDriverDelegate {
    private struct Offer {
        var title: String
        var detail: String
        var button: String
        var action: () -> Void
    }

    /// Opens Sparkle's window for an update that is not downloaded yet.
    var showSparkleWindow: () -> Void = {}

    private var offer: Offer?
    private var panel: NSPanel?
    private var reminder: DispatchWorkItem?

    /// Shows the waiting update again. False when there is none.
    @discardableResult
    func show() -> Bool {
        guard let offer else { return false }
        close()

        // Floats in front but never takes the keyboard by itself, so typing
        // cannot press a button, and it does not block the rest of the app.
        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = offer.title
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.level = .floating
        // On every desktop, but not over a full-screen video or presentation.
        panel.collectionBehavior = [.canJoinAllSpaces]
        let view = NSHostingView(rootView: UpdatePromptView(
            title: offer.title,
            detail: offer.detail,
            button: offer.button,
            onLater: { [weak self] in self?.later() },
            onAction: { [weak self] in
                self?.close()
                offer.action()
            }
        ))
        // Measured before it is in the window, which would add the height of
        // the hidden title bar.
        let size = view.fittingSize
        view.sizingOptions = []
        panel.contentView = view
        panel.setContentSize(size)
        panel.center()
        panel.orderFrontRegardless()
        self.panel = panel
        // The window takes no focus, so VoiceOver would not mention it.
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [
            .announcement: offer.title,
            .priority: NSAccessibilityPriorityLevel.high.rawValue
        ])
        return true
    }

    private func close() {
        reminder?.cancel()
        reminder = nil
        panel?.close()
        panel = nil
    }

    private func later() {
        close()
        let work = DispatchWorkItem { [weak self] in self?.show() }
        reminder = work
        // Wall time, so the hours the Mac sleeps count too.
        DispatchQueue.main.asyncAfter(wallDeadline: .now() + 86_400, execute: work)
    }

    // MARK: Install updates automatically is on

    /// The update is downloaded and checked. Sparkle also installs it when
    /// the app quits, whatever the user picks here.
    func updater(
        _ updater: SPUUpdater,
        willInstallUpdateOnQuit item: SUAppcastItem,
        immediateInstallationBlock immediateInstallHandler: @escaping () -> Void
    ) -> Bool {
        offer = Offer(
            title: "MacPad+ \(item.displayVersionString) is ready",
            detail: "MacPad+ installs the update and opens again. It takes a few seconds.",
            button: "Install and Relaunch",
            action: immediateInstallHandler
        )
        show()
        return true
    }

    // MARK: Install updates automatically is off

    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverShouldHandleShowingScheduledUpdate(
        _ update: SUAppcastItem,
        andInImmediateFocus immediateFocus: Bool
    ) -> Bool {
        false
    }

    func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool,
        forUpdate update: SUAppcastItem,
        state: SPUUserUpdateState
    ) {
        guard !handleShowingUpdate else { return }
        offer = Offer(
            title: "MacPad+ \(update.displayVersionString) is available",
            detail: "You have \(AppInfo.version). MacPad+ relaunches to finish the update.",
            button: "Update…",
            action: { [weak self] in self?.showSparkleWindow() }
        )
        show()
    }

    func standardUserDriverWillFinishUpdateSession() {
        offer = nil
        close()
    }
}

private struct UpdatePromptView: View {
    let title: String
    let detail: String
    let button: String
    let onLater: () -> Void
    let onAction: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 56, height: 56)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack {
                    Spacer()
                    Button("Later", action: onLater)
                        .controlSize(.large)
                        .keyboardShortcut(.cancelAction)
                    // Stays blue without focus; Return does not press it.
                    OnboardingPrimaryButton(title: button, isDefault: false, action: onAction)
                }
                .padding(.top, 10)
            }
        }
        .padding(20)
        .frame(width: 400)
        // No empty strip where the hidden title bar is.
        .ignoresSafeArea()
    }
}
