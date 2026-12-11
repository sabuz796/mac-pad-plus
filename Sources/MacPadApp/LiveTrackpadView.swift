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
    /// With a binding, the edge bands show and their inner border drags Edge width.
    var edgeWidth: Binding<Float>?

    @State private var openCorner: Corner?
    @State private var liveEdge: MacPadCore.Edge?
    @State private var flashCount = 0
    @State private var dragging = false
    @State private var draggingWidth = false
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private static let yellow = Color(nsColor: .systemYellow)

    // Onboarding passes only a corner editor: corners to pick, no edge editor.
    private var isEditing: Bool { selection != nil || cornerEditor != nil }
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

                if edgeWidth != nil {
                    zones(size: size)
                }

                inactivePart(.left, size: size)
                inactivePart(.right, size: size)
                sideRail(.left, size: size)
                sideRail(.right, size: size)
                if edgeWidth != nil {
                    widthHandle(.left, size: size)
                    widthHandle(.right, size: size)
                }
                if activeHeight != nil {
                    areaHandle(.left, size: size)
                    areaHandle(.right, size: size)
                }
                if let activeHeight, let edgeWidth {
                    let area = Int((activeHeight.wrappedValue * 100).rounded())
                    // One line in the free space under the top bar: labels by
                    // the handles ran into the readouts and corner buttons.
                    handleLabel(
                        "Area \(area >= 100 ? "Full" : "\(area)%") · Width \(Int((edgeWidth.wrappedValue * 100).rounded()))%",
                        x: size.width / 2,
                        y: size.height * 0.24
                    )
                }

                // A bar shows while off too, dimmed, so the gesture is never
                // hidden. A Mac with no keyboard light has no top bar.
                if model.keyboardAvailable {
                    edgeBar(settings.keyboardEdge, on: keyboardOn, size: size)
                }
                edgeBar(settings.mediaEdge, on: settings.mediaStripEnabled, size: size)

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
        .onHover { inside in
            guard edgeWidth != nil || activeHeight != nil else { return }
            withAnimation(reduceMotion ? nil : Motion.snap) { hovering = inside }
        }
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

    /// The rail is drawn to scale: it covers the active part of the edge,
    /// so the spot of a finger on the trackpad is the spot on the rail.
    private func sideRail(_ edge: MacPadCore.Edge, size: CGSize) -> some View {
        let isBrightness = (edge == .left) != settings.swapSides
        let value = isBrightness ? model.brightness : (model.volumeMuted ? 0 : model.volume)
        let tint = isBrightness ? Self.yellow : Color.primary
        let live = liveEdge == edge
        let width: CGFloat = 9
        let height = max(size.height * (band.upperBound - band.lowerBound), 20)
        let x = railX(edge, size: size)

        return pick(.edge(edge), label: "\(edge == .left ? "Left" : "Right") edge, \(isBrightness ? "brightness" : "volume")") {
            ZStack(alignment: .bottom) {
                Capsule().fill(Color.primary.opacity(0.12))
                Capsule().fill(tint)
                    // Yellow on a light grey track shows by hue only, so in
                    // light mode its edge gets a line.
                    .overlay(Capsule().strokeBorder(
                        Color.primary.opacity(isBrightness && colorScheme == .light ? 0.35 : 0),
                        lineWidth: 1
                    ))
                    .frame(height: value <= 0 ? 0 : max(9, height * CGFloat(min(value, 1))))
            }
            .frame(width: width, height: height)
            .animation(reduceMotion ? nil : Motion.glide, value: value)
            .shadow(color: Color.accentColor.opacity(live ? 0.9 : 0), radius: 6)
            .scaleEffect(x: live ? 1.25 : 1, y: 1)
            .frame(width: max(26, width + 10), height: height + 4)
        }
        .position(x: x, y: viewY(band.lowerBound, size) - height / 2)
        .animation(reduceMotion || dragging ? nil : Motion.glide, value: activeShare)
    }

    /// The part of the edge above the active area, faint and dashed: a
    /// finger that lands there moves the pointer, not the level.
    private func inactivePart(_ edge: MacPadCore.Edge, size: CGSize) -> some View {
        let top = viewY(Self.bandTop, size)
        let gap = viewY(band.upperBound, size) - top - 6
        return Capsule()
            .strokeBorder(Color.primary.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
            .frame(width: 9, height: max(gap, 0))
            .position(x: railX(edge, size: size), y: top + max(gap, 0) / 2)
            .opacity(gap > 4 ? 1 : 0)
            .animation(reduceMotion || dragging ? nil : Motion.glide, value: activeShare)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }

    /// The touch zones to scale, in Settings only and while the pointer is
    /// over the map: thin outlines as wide as Edge width, the side ones as
    /// tall as the active area. At rest the map shows only rails and numbers.
    private func zones(size: CGSize) -> some View {
        let side = size.width * widthShare
        let strip = size.height * widthShare
        // The whole side edge up to the active height: a slide can start at
        // its ends too, by moving clearly up or down (GestureEngine).
        let sideHeight = size.height * min(activeShare, 1)
        let sideMid = viewY(min(activeShare, 1) / 2, size)
        let corner = size.width * 0.08
        // A strip that reaches into a side band stops at it: there the
        // engine starts the side slide.
        let bottomInset = widthShare > band.lowerBound ? max(corner, side) : corner
        let topInset = 1 - widthShare < band.upperBound ? max(corner, side) : corner
        let line = Color.accentColor
        let outline = { (width: CGFloat, height: CGFloat) in
            // Near-square like the engine's zones; a radius above half the
            // inset shape would draw stray ticks.
            RoundedRectangle(cornerRadius: min(6, max(min(width, height) - 4, 0) / 2), style: .continuous)
                .strokeBorder(line, lineWidth: 1)
                .frame(width: max(width - 4, 0), height: max(height - 4, 0))
        }
        // Outlines show only while the pointer is on the map (owner: no blue
        // once it leaves). The selected edge at full strength, the others faint.
        let shown = { (edge: MacPadCore.Edge, hover: Double) in
            reveal ? (isSelected(.edge(edge)) ? 1 : hover * 0.35) : 0
        }
        return ZStack {
            outline(side, sideHeight).position(x: side / 2, y: sideMid)
                .opacity(shown(.left, 1))
            outline(side, sideHeight).position(x: size.width - side / 2, y: sideMid)
                .opacity(shown(.right, 1))
            // Centered: the top and bottom active areas leave the ends free.
            outline(min(size.width - 2 * topInset, size.width * CGFloat(settings.topActiveWidth)), strip)
                .position(x: size.width / 2, y: strip / 2)
                .opacity(shown(.top, 0.75))
            outline(min(size.width - 2 * bottomInset, size.width * CGFloat(settings.bottomActiveWidth)), strip)
                .position(x: size.width / 2, y: size.height - strip / 2)
                .opacity(shown(.bottom, 0.75))
        }
        .animation(reduceMotion || dragging || draggingWidth ? nil : Motion.glide, value: widthShare)
        .animation(reduceMotion || dragging ? nil : Motion.glide, value: activeShare)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    /// The value beside a handle while the zones show.
    private func handleLabel(_ text: String, x: CGFloat, y: CGFloat) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .medium).monospacedDigit())
            .foregroundStyle(.secondary)
            .position(x: x, y: y)
            .opacity(reveal ? 1 : 0)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }

    /// The inner border of a side band, dragged sideways to set Edge width.
    private func widthHandle(_ edge: MacPadCore.Edge, size: CGSize) -> some View {
        let side = size.width * widthShare
        let x = edge == .left ? side : size.width - side
        let y = viewY((band.lowerBound + band.upperBound) / 2, size)
        let percent = Int((widthShare * 100).rounded())

        return Circle()
            .fill(Color.accentColor)
            .overlay(Circle().strokeBorder(Color.white.opacity(0.9), lineWidth: 1.5))
            .frame(width: 9, height: 9)
            .scaleEffect(draggingWidth ? 1.3 : 1)
            .frame(width: 24, height: 24)
            .contentShape(Rectangle())
            .opacity(reveal ? 1 : 0)
            .allowsHitTesting(reveal)
            .animation(reduceMotion || draggingWidth ? nil : Motion.glide, value: widthShare)
            // The handle covers the rail, so a click on it selects the edge;
            // only a real drag (3 pt) changes the width.
            .onTapGesture { selectEdge(edge) }
            .gesture(
                DragGesture(minimumDistance: 3, coordinateSpace: .named("pad"))
                    .onChanged { drag in
                        if !draggingWidth {
                            withAnimation(reduceMotion ? nil : Motion.knob) { draggingWidth = true }
                        }
                        let raw = edge == .left ? drag.location.x : size.width - drag.location.x
                        edgeWidth?.wrappedValue = Self.clampWidth(Float(raw / size.width))
                    }
                    .onEnded { _ in
                        withAnimation(reduceMotion ? nil : Motion.knob) { draggingWidth = false }
                    }
            )
            .onHover { inside in
                (inside ? NSCursor.resizeLeftRight : NSCursor.arrow).set()
            }
            .help("Drag to set how wide the edges are")
            .accessibilityElement()
            .accessibilityLabel("Edge width")
            .accessibilityValue("\(percent) percent")
            .accessibilityAdjustableAction { direction in
                let step: Float = direction == .increment ? 0.01 : -0.01
                if let binding = edgeWidth {
                    binding.wrappedValue = Self.clampWidth(binding.wrappedValue + step)
                }
            }
            // Last: after it, every modifier covers the whole map, and the
            // top handle took clicks meant for the rails and the other handles.
            .position(x: x, y: y)
    }

    /// The same range and rounding as the Edge width slider.
    static func clampWidth(_ value: Float) -> Float {
        (min(max(value, AppSettings.edgeWidthRange.lowerBound), AppSettings.edgeWidthRange.upperBound) * 100).rounded() / 100
    }

    /// Where a side slide can start, the same band the gesture engine uses.
    private var band: ClosedRange<CGFloat> {
        let range = EdgeZone(width: Float(widthShare), activeHeight: Float(activeShare)).sideBand
        return CGFloat(range.lowerBound)...CGFloat(range.upperBound)
    }

    /// The top of the band with the full edge active.
    private static let bandTop = CGFloat(EdgeZone(activeHeight: 1).sideBand.upperBound)

    /// The map's spot for a height on the pad, 0 at the bottom: to scale,
    /// so the rails and the corner dots sit where they work on the pad.
    private func viewY(_ y: CGFloat, _ size: CGSize) -> CGFloat {
        size.height * (1 - y)
    }

    private func railX(_ edge: MacPadCore.Edge, size: CGSize) -> CGFloat {
        edge == .left ? 12 : size.width - 12
    }

    /// Zones, handles and their values show while the pointer is over the
    /// map, and stay through a drag that leaves it.
    private var reveal: Bool { hovering || dragging || draggingWidth }

    private var widthShare: CGFloat {
        CGFloat(edgeWidth?.wrappedValue ?? settings.edgeWidth)
    }

    /// The top and bottom bars are zones, not levels, so they stay neutral:
    /// yellow stays brightness and blue stays selection.
    private func edgeBar(_ edge: MacPadCore.Edge, on: Bool, size: CGSize) -> some View {
        let live = liveEdge == edge
        // Swap top and bottom moves the keyboard light and media between edges.
        let isKeyboard = edge == settings.keyboardEdge
        let label = (edge == .top ? "Top edge, " : "Bottom edge, ") + (isKeyboard ? "keyboard backlight" : "media strip")
        // The media strip is a zone, not a level, so it is short and quiet.
        // A narrower active area draws a shorter bar.
        let share = CGFloat(edge == .top ? settings.topActiveWidth : settings.bottomActiveWidth)
        let width = size.width * (isKeyboard ? 0.56 : 0.36) * share
        let bar = Capsule()
            .fill(on ? Color.secondary : Color.primary.opacity(0.12))
            .frame(width: width, height: 4)
            .shadow(color: Color.accentColor.opacity(live ? 0.9 : 0), radius: 6)
            .frame(width: width, height: 22)
        // The bar alone did not say what it does.
        let name = Label(
            (isKeyboard ? "Keyboard" : "Media") + (on ? "" : " · Off"),
            systemImage: isKeyboard ? "keyboard" : "playpause.fill"
        )
        .font(.system(size: 10, weight: .medium))
        .foregroundStyle(.secondary)
        .opacity(on ? 1 : 0.6)
        .frame(height: 12)
        .accessibilityHidden(true)
        // One target for the bar and its name: a click on the name selects
        // the edge too, so its settings are easy to find.
        return pick(.edge(edge), label: label + (on ? "" : ", off")) {
            VStack(spacing: 0) {
                if edge == .top {
                    bar
                    name
                } else {
                    name
                    bar
                }
            }
        }
        .position(x: size.width / 2, y: edge == .top ? 17 : size.height - 17)
    }

    private func cornerDot(_ corner: Corner, size: CGSize) -> some View {
        let action = settings.cornerActions[corner.rawValue]
        // In the corner square itself (8% of the pad each way), clear of
        // the rails, which start a gap past it.
        let inset = CGFloat(EdgeZone().cornerSize) / 2
        let x = corner == .topLeft || corner == .bottomLeft ? max(size.width * inset, 15) : size.width - max(size.width * inset, 15)
        let y = corner == .topLeft || corner == .topRight ? max(size.height * inset, 13) : size.height - max(size.height * inset, 13)
        let symbol = action?.symbolName ?? (isEditing ? "plus" : nil)

        return pick(.corner(corner), label: "\(corner.displayName) corner, \(action?.displayName ?? "no action")") {
            ZStack {
                Circle().fill(action == nil ? Color.clear : Color.primary.opacity(0.10))
                Circle().strokeBorder(Color.primary.opacity(action == nil ? 0.18 : 0), lineWidth: 1)
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 20, height: 20)
            .overlay(ring(on: isSelected(.corner(corner)), radius: 13))
            .frame(width: 26, height: 26)
        }
        // The glyph alone does not say which action it is.
        .help("Double-tap: \(action?.displayName ?? "no action")")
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
        let x = railX(edge, size: size)
        let y = viewY(band.upperBound, size)
        let percent = Int((activeShare * 100).rounded())

        return Circle()
            .fill(Color.accentColor)
            .overlay(Circle().strokeBorder(Color.white.opacity(0.9), lineWidth: 1.5))
            .frame(width: 11, height: 11)
            .scaleEffect(dragging ? 1.3 : 1)
            .frame(width: 26, height: 26)
            .contentShape(Rectangle())
            .opacity(reveal ? 1 : 0)
            .allowsHitTesting(reveal)
            .animation(reduceMotion || dragging ? nil : Motion.glide, value: activeShare)
            .onTapGesture { selectEdge(edge) }
            .gesture(
                DragGesture(minimumDistance: 3, coordinateSpace: .named("pad"))
                    .onChanged { drag in
                        if !dragging {
                            withAnimation(reduceMotion ? nil : Motion.knob) { dragging = true }
                        }
                        // The band stops below the top corner, so the top of
                        // the drag is the full edge.
                        let share = 1 - drag.location.y / size.height
                        activeHeight?.wrappedValue = share >= Self.bandTop ? 1 : ActiveArea.snap(Float(share))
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
            // Last: after it, every modifier covers the whole map, and the
            // top handle took clicks meant for the rails and the other handles.
            .position(x: x, y: y)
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

    /// A plain part on the panel, or a button in Settings: an edge selects
    /// itself for the editor under the map, a corner opens its popover.
    @ViewBuilder
    private func pick(_ part: PadPart, label: String, @ViewBuilder content: () -> some View) -> some View {
        let corner: Corner? = if case .corner(let corner) = part { corner } else { nil }
        if corner == nil ? selection != nil : cornerEditor != nil {
            Button {
                if let corner {
                    // A corner never takes the selection, so the editor under the map stays put.
                    openCorner = corner
                } else {
                    withAnimation(reduceMotion ? nil : Motion.snap) { selection?.wrappedValue = part }
                }
            } label: {
                content().contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            .accessibilityAddTraits(isSelected(part) ? .isSelected : [])
        } else {
            content()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label)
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

    private func selectEdge(_ edge: MacPadCore.Edge) {
        withAnimation(reduceMotion ? nil : Motion.snap) { selection?.wrappedValue = .edge(edge) }
    }

    private func isSelected(_ part: PadPart) -> Bool {
        if case .corner(let corner) = part { return openCorner == corner }
        return selection?.wrappedValue == part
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
            parts.append("\(settings.swapTopBottom ? "Bottom" : "Top") edge keyboard light, \(keyboardOn ? "on" : "off")")
        }
        parts.append("\(settings.swapTopBottom ? "Top" : "Bottom") edge media, \(settings.mediaStripEnabled ? "on" : "off")")
        for corner in Corner.allCases {
            if let action = settings.cornerActions[corner.rawValue] {
                parts.append("\(corner.displayName) corner \(action.displayName)")
            }
        }
        return parts.joined(separator: ". ")
    }
}
