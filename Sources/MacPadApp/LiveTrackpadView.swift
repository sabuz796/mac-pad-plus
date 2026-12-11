import MacPadCore
import SwiftUI

/// A part of the trackpad map that Settings can select.
enum PadPart: Hashable {
    case edge(MacPadCore.Edge)
    case corner(Corner)
}

/// The trackpad as the app's signature object. The side rails fill with the
/// live levels, the corners show their actions, and the edge just slid
/// lights up. With a selection binding, every edge and corner is a button.
struct LiveTrackpadView: View {
    @ObservedObject var model: AppModel
    let settings: AppSettings
    var selection: Binding<PadPart?>?
    /// Settings for a corner, shown in a popover from its dot.
    var cornerEditor: ((Corner) -> AnyView)?
    /// With a binding, a handle on each side rail drags the active area.
    var activeHeight: Binding<Float>?

    @State private var openCorner: Corner?
    @State private var liveEdge: MacPadCore.Edge?
    @State private var flashCount = 0
    @State private var dragging = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let yellow = Color(nsColor: .systemYellow)

    private var isEditing: Bool { selection != nil }
    private var keyboardOn: Bool { model.keyboardAvailable && settings.keyboardEdgeEnabled }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.surface)
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)

                HStack(spacing: 0) {
                    readout(isBrightness: !settings.swapSides)
                    readout(isBrightness: settings.swapSides)
                }
                .padding(.horizontal, size.width * 0.08)

                sideRail(.left, size: size)
                sideRail(.right, size: size)
                if activeHeight != nil {
                    areaHandle(.left, size: size)
                    areaHandle(.right, size: size)
                }

                // A bar shows while off too, dimmed, so the gesture is never
                // hidden. A Mac with no keyboard light has no top bar.
                if model.keyboardAvailable {
                    edgeBar(.top, on: keyboardOn, size: size)
                }
                edgeBar(.bottom, on: settings.mediaStripEnabled, size: size)

                // Corners only in Settings: on the panel a Mute glyph read as
                // "sound is muted" next to the volume readout.
                if isEditing {
                    ForEach(Corner.allCases, id: \.self) { corner in
                        cornerDot(corner, size: size)
                    }
                }
            }
        }
        .coordinateSpace(name: "pad")
        .aspectRatio(1.62, contentMode: .fit)
        .accessibilityElement(children: isEditing ? .contain : .ignore)
        .accessibilityLabel("Trackpad map")
        .accessibilityValue(isEditing ? "" : summary)
        // Every slide sets the edge again, so the same edge can flash twice.
        .onReceive(model.$lastGestureEdge.dropFirst()) { edge in
            if let edge { flash(edge) }
        }
    }

    // MARK: Parts

    private func sideRail(_ edge: MacPadCore.Edge, size: CGSize) -> some View {
        let isBrightness = (edge == .left) != settings.swapSides
        let value = isBrightness ? model.brightness : (model.volumeMuted ? 0 : model.volume)
        let tint = isBrightness ? Self.yellow : Color.primary
        let live = liveEdge == edge
        let width: CGFloat = 9
        let height = size.height - 80
        let x = edge == .left ? 9 + width / 2 : size.width - 9 - width / 2

        return pick(.edge(edge), label: "\(edge == .left ? "Left" : "Right") edge, \(isBrightness ? "brightness" : "volume")") {
            ZStack(alignment: .bottom) {
                // The part above the active area is drawn faint and dashed:
                // a finger that lands there moves the pointer, not the level.
                Capsule().fill(Color.primary.opacity(0.12))
                    .frame(height: height * activeShare)
                Capsule().fill(tint)
                    .frame(height: value <= 0 ? 0 : max(9, height * CGFloat(min(value, 1))))
            }
            .frame(width: width, height: height)
            .overlay(alignment: .top) {
                Capsule()
                    .strokeBorder(Color.primary.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                    .frame(height: height * (1 - activeShare))
                    .opacity(activeShare < 0.995 ? 1 : 0)
            }
            .animation(reduceMotion ? nil : Motion.glide, value: value)
            .animation(reduceMotion || dragging ? nil : Motion.glide, value: activeShare)
            // Both rails share one inspector, so both show as selected.
            .overlay(ring(on: isSelected(.edge(.left)) || isSelected(.edge(.right)), radius: width / 2 + 3))
            .shadow(color: Color.accentColor.opacity(live ? 0.9 : 0), radius: 6)
            .scaleEffect(x: live ? 1.25 : 1, y: 1)
            .frame(width: max(26, width + 10), height: height + 12)
        }
        .position(x: x, y: size.height - 40 - height / 2)
    }

    /// The top and bottom bars are zones, not levels, so they stay neutral:
    /// yellow stays brightness and blue stays selection.
    private func edgeBar(_ edge: MacPadCore.Edge, on: Bool, size: CGSize) -> some View {
        let live = liveEdge == edge
        let label = edge == .top ? "Top edge, keyboard backlight" : "Bottom edge, media strip"
        // The media strip is a zone, not a level, so it is short and quiet.
        let width = size.width * (edge == .top ? 0.56 : 0.36)
        return ZStack {
            pick(.edge(edge), label: label + (on ? "" : ", off")) {
                Capsule()
                    .fill(on ? Color.secondary : Color.primary.opacity(0.12))
                    .frame(width: width, height: 4)
                    .overlay(ring(on: isSelected(.edge(edge)), radius: 5))
                    .shadow(color: Color.accentColor.opacity(live ? 0.9 : 0), radius: 6)
                    .frame(width: width, height: 22)
            }
            .position(x: size.width / 2, y: edge == .top ? 10.5 : size.height - 10.5)

            // The bar alone did not say what it does.
            Label(
                (edge == .top ? "Keyboard" : "Media") + (on ? "" : " · Off"),
                systemImage: edge == .top ? "keyboard" : "playpause.fill"
            )
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(.secondary)
            .opacity(on ? 1 : 0.6)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
            .position(x: size.width / 2, y: edge == .top ? 27 : size.height - 27)
        }
    }

    private func cornerDot(_ corner: Corner, size: CGSize) -> some View {
        let action = settings.cornerActions[corner.rawValue]
        let x: CGFloat = corner == .topLeft || corner == .bottomLeft ? 27 : size.width - 27
        let y: CGFloat = corner == .topLeft || corner == .topRight ? 23 : size.height - 23
        let symbol = action?.symbolName ?? (isEditing ? "plus" : nil)

        return pick(.corner(corner), label: "\(corner.displayName) corner, \(action?.displayName ?? "no action")") {
            ZStack {
                Circle().fill(action == nil ? Color.clear : Color.primary.opacity(0.10))
                Circle().strokeBorder(Color.primary.opacity(action == nil ? 0.18 : 0), lineWidth: 1)
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 22, height: 22)
            .overlay(ring(on: isSelected(.corner(corner)), radius: 14))
            .frame(width: 30, height: 30)
        }
        .popover(
            isPresented: Binding(
                get: { openCorner == corner },
                // A late dismiss of this popover must not close one just opened on another corner.
                set: { if !$0, openCorner == corner { openCorner = nil } }
            ),
            arrowEdge: corner == .topLeft || corner == .topRight ? .top : .bottom
        ) {
            cornerEditor?(corner)
        }
        .position(x: x, y: y)
    }

    private var activeShare: CGFloat {
        CGFloat(activeHeight?.wrappedValue ?? settings.activeHeight)
    }

    /// The top of the active area, dragged up and down the rail. It snaps to
    /// the presets, and the arrow keys move it in 5% steps.
    private func areaHandle(_ edge: MacPadCore.Edge, size: CGSize) -> some View {
        let height = size.height - 80
        let railTop: CGFloat = 40
        let x = edge == .left ? 13.5 : size.width - 13.5
        let y = railTop + height * (1 - activeShare)
        let percent = Int((activeShare * 100).rounded())

        return Capsule()
            .fill(Color.accentColor)
            .frame(width: 20, height: 7)
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.9), lineWidth: 1))
            .scaleEffect(dragging ? 1.2 : 1)
            .frame(width: 34, height: 22)
            .contentShape(Rectangle())
            .position(x: x, y: y)
            .animation(reduceMotion || dragging ? nil : Motion.glide, value: activeShare)
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("pad"))
                    .onChanged { drag in
                        if !dragging {
                            withAnimation(reduceMotion ? nil : Motion.knob) { dragging = true }
                        }
                        let share = 1 - (drag.location.y - railTop) / height
                        activeHeight?.wrappedValue = ActiveArea.snap(Float(share))
                    }
                    .onEnded { _ in
                        withAnimation(reduceMotion ? nil : Motion.knob) { dragging = false }
                    }
            )
            .onHover { inside in
                // set, not push: a view that leaves while hovered never pops.
                (inside ? NSCursor.resizeUpDown : NSCursor.arrow).set()
            }
            .help("Drag to set where a side slide can start")
            .accessibilityElement()
            .accessibilityLabel("Active area, \(edge == .left ? "left" : "right") edge")
            .accessibilityValue(percent >= 100 ? "Full edge" : "Lower \(percent) percent")
            .accessibilityAdjustableAction { direction in
                let step: Float = direction == .increment ? 0.05 : -0.05
                if let binding = activeHeight {
                    binding.wrappedValue = ActiveArea.snap(binding.wrappedValue + step)
                }
            }
    }

    private func readout(isBrightness: Bool) -> some View {
        let percent = Int(((isBrightness ? model.brightness : model.volume) * 100).rounded())
        let muted = !isBrightness && model.volumeMuted
        return VStack(spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(muted ? "—" : "\(percent)")
                    .font(Theme.valueFont)
                    .monospacedDigit()
                if !muted {
                    Text("%")
                        .font(Theme.unitFont)
                        .foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 4) {
                Image(systemName: isBrightness ? "sun.max.fill" : muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(isBrightness ? Self.yellow : Color.primary)
                Text(isBrightness ? "Brightness" : muted ? "Muted" : "Volume")
                    .font(Theme.labelFont)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        // The number of the slid edge lifts with its rail, so eye and finger agree.
        .scaleEffect(isLive(brightness: isBrightness) ? 1.08 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isBrightness ? "Brightness" : "Volume")
        .accessibilityValue(muted ? "Muted" : "\(percent) percent")
    }

    // MARK: Helpers

    /// A plain part on the panel, or a button that selects it in Settings.
    @ViewBuilder
    private func pick(_ part: PadPart, label: String, @ViewBuilder content: () -> some View) -> some View {
        if let selection {
            Button {
                withAnimation(reduceMotion ? nil : Motion.snap) { selection.wrappedValue = part }
                // Set here, not from the selection, so a second click on the same corner opens it again.
                if case .corner(let corner) = part, cornerEditor != nil { openCorner = corner }
            } label: {
                content().contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            .accessibilityAddTraits(isSelected(part) ? .isSelected : [])
        } else {
            content()
        }
    }

    private func ring(on: Bool, radius: CGFloat) -> some View {
        // Circular, not continuous: a continuous corner at half the width clips flat.
        RoundedRectangle(cornerRadius: radius, style: .circular)
            .strokeBorder(Color.accentColor, lineWidth: 2)
            .padding(-3)
            .opacity(on ? 1 : 0)
    }

    /// Whether the side edge that drives this level was just slid.
    private func isLive(brightness: Bool) -> Bool {
        guard let liveEdge, liveEdge == .left || liveEdge == .right else { return false }
        return ((liveEdge == .left) != settings.swapSides) == brightness
    }

    private func isSelected(_ part: PadPart) -> Bool {
        selection?.wrappedValue == part
    }

    private func flash(_ edge: MacPadCore.Edge) {
        flashCount += 1
        let count = flashCount
        withAnimation(reduceMotion ? nil : Motion.snap) { liveEdge = edge }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            guard count == flashCount else { return }
            withAnimation(reduceMotion ? nil : Motion.snap) { liveEdge = nil }
        }
    }

    private var summary: String {
        let brightness = Int((model.brightness * 100).rounded())
        let volume = Int((model.volume * 100).rounded())
        var parts = [
            "\(settings.swapSides ? "Right" : "Left") edge brightness, \(brightness) percent",
            "\(settings.swapSides ? "Left" : "Right") edge volume, \(model.volumeMuted ? "muted" : "\(volume) percent")"
        ]
        if model.keyboardAvailable {
            parts.append("Top edge keyboard light, \(keyboardOn ? "on" : "off")")
        }
        parts.append("Bottom edge media, \(settings.mediaStripEnabled ? "on" : "off")")
        for corner in Corner.allCases {
            if let action = settings.cornerActions[corner.rawValue] {
                parts.append("\(corner.displayName) corner \(action.displayName)")
            }
        }
        return parts.joined(separator: ". ")
    }
}
