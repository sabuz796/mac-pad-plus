import AppKit
import MacPadCore
import QuartzCore

final class HUDView: NSView {
    private let background = NSVisualEffectView()
    private let iconView = NSImageView()
    private let segmentsView = NSView()
    private let labelView = NSTextField(labelWithString: "")
    private let valueView = NSTextField(labelWithString: "")
    private var segmentLayers: [CALayer] = []
    // One fill per segment. The segment at the level fills part-way, so the
    // bar glides with the finger instead of jumping a whole segment.
    private var fillLayers: [CALayer] = []
    private var fraction: [CGFloat] = []
    private let segmentCount = 16
    /// A tall HUD for the side edges: icon on top, level bottom to top.
    var vertical = false {
        didSet { needsLayout = true }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true

        background.material = .hudWindow
        background.blendingMode = .behindWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 22
        background.layer?.masksToBounds = true
        background.autoresizingMask = [.width, .height]
        addSubview(background)

        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.contentTintColor = .white
        addSubview(iconView)

        segmentsView.wantsLayer = true
        addSubview(segmentsView)

        labelView.font = .systemFont(ofSize: 15, weight: .semibold)
        labelView.textColor = .white
        // Next to the icon: the HUD width follows the text, so centring
        // left a wide gap after the icon.
        labelView.alignment = .left
        labelView.backgroundColor = .clear
        labelView.isBordered = false
        labelView.isEditable = false
        labelView.isSelectable = false
        labelView.lineBreakMode = .byTruncatingTail
        labelView.isHidden = true
        addSubview(labelView)

        valueView.font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        valueView.alignment = .right
        valueView.textColor = .white
        valueView.backgroundColor = .clear
        valueView.isBordered = false
        valueView.isEditable = false
        valueView.isSelectable = false
        addSubview(valueView)

        for _ in 0..<segmentCount {
            let layer = CALayer()
            layer.cornerRadius = 2
            layer.masksToBounds = true
            layer.backgroundColor = NSColor.white.withAlphaComponent(0.18).cgColor
            let fill = CALayer()
            layer.addSublayer(fill)
            segmentsView.layer?.addSublayer(layer)
            segmentLayers.append(layer)
            fillLayers.append(fill)
        }
        fraction = Array(repeating: 0, count: segmentCount)

        update(level: 0, symbol: "sun.max.fill")
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func layout() {
        super.layout()
        background.frame = bounds
        segmentsView.frame = bounds
        if vertical {
            layoutVertical()
            return
        }
        valueView.alignment = .right

        let iconSize: CGFloat = 20
        iconView.frame = NSRect(
            x: 22,
            y: (bounds.height - iconSize) / 2,
            width: iconSize,
            height: iconSize
        )

        let left: CGFloat = 58
        let valueWidth: CGFloat = 44
        let right: CGFloat = 22 + valueWidth
        let available = bounds.width - left - right
        let gap: CGFloat = 3
        let segmentWidth = (available - gap * CGFloat(segmentCount - 1)) / CGFloat(segmentCount)
        let height: CGFloat = 12
        let y = (bounds.height - height) / 2

        // A message has no value column, so it takes the width up to the inset.
        labelView.frame = NSRect(
            x: left,
            y: (bounds.height - 20) / 2,
            width: bounds.width - left - 22,
            height: 20
        )

        valueView.frame = NSRect(
            x: bounds.width - 22 - valueWidth,
            y: (bounds.height - 18) / 2,
            width: valueWidth,
            height: 18
        )

        for (index, layer) in segmentLayers.enumerated() {
            layer.frame = CGRect(
                x: left + CGFloat(index) * (segmentWidth + gap),
                y: y,
                width: segmentWidth,
                height: height
            )
        }
        layoutFills()
    }

    private func layoutVertical() {
        let iconSize: CGFloat = 20
        iconView.frame = NSRect(
            x: (bounds.width - iconSize) / 2,
            y: bounds.height - 22 - iconSize,
            width: iconSize,
            height: iconSize
        )

        valueView.alignment = .center
        valueView.frame = NSRect(x: 0, y: 18, width: bounds.width, height: 18)

        let bottom: CGFloat = 48
        let top = bounds.height - 56
        let gap: CGFloat = 3
        let segmentHeight = (top - bottom - gap * CGFloat(segmentCount - 1)) / CGFloat(segmentCount)
        let width: CGFloat = 26
        for (index, layer) in segmentLayers.enumerated() {
            layer.frame = CGRect(
                x: (bounds.width - width) / 2,
                y: bottom + CGFloat(index) * (segmentHeight + gap),
                width: width,
                height: segmentHeight
            )
        }
        layoutFills()
    }

    private func layoutFills() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (index, fill) in fillLayers.enumerated() {
            let size = segmentLayers[index].bounds.size
            fill.frame = vertical
                ? CGRect(x: 0, y: 0, width: size.width, height: size.height * fraction[index])
                : CGRect(x: 0, y: 0, width: size.width * fraction[index], height: size.height)
        }
        CATransaction.commit()
    }

    /// The panel width a message needs to show in full.
    func width(for message: String) -> CGFloat {
        // The label's own cell, so its padding is counted too.
        guard let cell = labelView.cell?.copy() as? NSCell else { return 420 }
        cell.stringValue = message
        return ceil(cell.cellSize.width) + 58 + 22 + 8
    }

    func update(level: Float, symbol: String) {
        labelView.isHidden = true
        segmentsView.isHidden = false
        iconView.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        iconView.contentTintColor = symbol == "sun.max.fill" ? NSColor.systemYellow : .white

        let filledColor = symbol == "sun.max.fill" ? NSColor.systemYellow : NSColor.white
        let exact = CGFloat(min(max(level, 0), 1)) * CGFloat(segmentCount)

        valueView.stringValue = "\(Int((level * 100).rounded()))%"
        valueView.textColor = filledColor
        // Every level slide shows its number, the keyboard light included.
        valueView.isHidden = false

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (index, fill) in fillLayers.enumerated() {
            fraction[index] = min(max(exact - CGFloat(index), 0), 1)
            fill.backgroundColor = filledColor.withAlphaComponent(0.95).cgColor
        }
        layoutFills()
        CATransaction.commit()
    }

    func update(messageSymbol: String, text: String) {
        labelView.stringValue = text
        labelView.isHidden = false
        segmentsView.isHidden = true
        valueView.isHidden = true
        iconView.image = NSImage(systemSymbolName: messageSymbol, accessibilityDescription: nil)
        iconView.contentTintColor = .white
        needsLayout = true
    }

    func setOpaque(_ opaque: Bool) {
        background.isHidden = opaque
        layer?.backgroundColor = opaque
            ? NSColor(calibratedWhite: 0.12, alpha: 0.96).cgColor
            : NSColor.clear.cgColor
        layer?.cornerRadius = 22
        layer?.masksToBounds = true
    }
}

final class HUDPanel: NSPanel {
    private let hudView = HUDView(frame: NSRect(x: 0, y: 0, width: 260, height: 86))
    private var hideWorkItem: DispatchWorkItem?
    private var token = 0
    /// Goes up each time the HUD shows something; `token` also does when it hides.
    private(set) var showCount = 0
    private var hudVisible = false

    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 260, height: 86),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        // HUD text is white, so the material must stay dark in both appearances.
        appearance = NSAppearance(named: .darkAqua)
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        isMovable = false
        isMovableByWindowBackground = false
        animationBehavior = .none
        contentView = hudView
        hudView.setOpaque(NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency)
    }

    /// `placement` is the screen side: `HUDPosition.placement(for:)` picks it.
    func show(level: Float, symbol: String, duration: TimeInterval, placement: MacPadCore.Edge) {
        let vertical = placement == .left || placement == .right
        setVertical(vertical)
        resize(vertical ? NSSize(width: 72, height: 260) : NSSize(width: 260, height: 86))
        hudView.update(level: level, symbol: symbol)
        present(duration: duration, placement: placement)
    }

    func showMessage(symbol: String, text: String, duration: TimeInterval) {
        setVertical(false)
        // As wide as the text, so "Could not open Mission Control" is not cut;
        // a very long app name truncates at the end.
        resize(NSSize(width: min(max(150, hudView.width(for: text)), 420), height: 86))
        hudView.update(messageSymbol: symbol, text: text)
        present(duration: duration, placement: .bottom)
    }

    private func setVertical(_ vertical: Bool) {
        guard hudView.vertical != vertical else { return }
        hudView.vertical = vertical
    }

    private func resize(_ size: NSSize) {
        guard frame.size != size else { return }
        setContentSize(size)
    }

    private func present(duration: TimeInterval, placement: MacPadCore.Edge) {
        showCount += 1
        position(placement)

        hideWorkItem?.cancel()
        token += 1

        if !hudVisible {
            alphaValue = 0
            orderFrontRegardless()
            hudVisible = true
            let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            NSAnimationContext.runAnimationGroup { context in
                context.duration = reduceMotion ? 0 : 0.12
                animator().alphaValue = 1
            }
        } else {
            alphaValue = 1
        }

        let work = DispatchWorkItem { [weak self] in
            self?.hide()
        }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
    }

    func hide() {
        hideWorkItem?.cancel()
        hideWorkItem = nil
        guard hudVisible else { return }

        token += 1
        let currentToken = token
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = reduceMotion ? 0 : 0.2
            animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            guard let self, self.token == currentToken else { return }
            self.orderOut(nil)
            self.hudVisible = false
        })
    }

    private func position(_ placement: MacPadCore.Edge) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main
        guard let screen else { return }
        let visible = screen.visibleFrame
        let inset: CGFloat = 24
        let origin: NSPoint
        switch placement {
        case .bottom:
            origin = NSPoint(x: visible.midX - frame.width / 2, y: visible.minY + 72)
        case .top:
            origin = NSPoint(x: visible.midX - frame.width / 2, y: visible.maxY - inset - frame.height)
        case .left:
            origin = NSPoint(x: visible.minX + inset, y: visible.midY - frame.height / 2)
        case .right:
            origin = NSPoint(x: visible.maxX - inset - frame.width, y: visible.midY - frame.height / 2)
        }
        setFrameOrigin(origin)
    }
}
