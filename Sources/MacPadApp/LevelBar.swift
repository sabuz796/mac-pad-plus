import Foundation
import MacPadCore
import SwiftUI

/// Apple green. Darker in light mode so text and buttons keep 4.5:1 contrast.
let appleGreen: Color = Color(nsColor: NSColor(name: nil) { appearance in
    appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        ? NSColor(srgbRed: 0.20, green: 0.78, blue: 0.35, alpha: 1)
        : NSColor(srgbRed: 0.10, green: 0.52, blue: 0.24, alpha: 1)
})

/// Warning orange. Darker in light mode so caption text keeps 4.5:1 contrast.
let warningOrange: Color = Color(nsColor: NSColor(name: nil) { appearance in
    appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        ? NSColor(srgbRed: 1.0, green: 0.62, blue: 0.04, alpha: 1)
        : NSColor(srgbRed: 0.48, green: 0.25, blue: 0.0, alpha: 1)
})

/// A quiet hover tint. It makes borderless controls read as clickable
/// without changing the pointer.
struct HoverHighlight: ViewModifier {
    var radius: CGFloat = 6
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Color.primary.opacity(hovering ? 0.06 : 0))
                    .padding(.horizontal, -5)
                    .padding(.vertical, -3)
            )
            .onHover { hovering = $0 }
            .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

extension View {
    func hoverHighlight(radius: CGFloat = 6) -> some View {
        modifier(HoverHighlight(radius: radius))
    }
}

/// A small info mark. Hover shows a tooltip; click shows the same text.
/// The button gives the mark a real hit target for the tooltip.
struct InfoBadge: View {
    let text: String
    @State private var showing = false

    var body: some View {
        Button {
            showing.toggle()
        } label: {
            Image(systemName: "info.circle")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .hoverHighlight(radius: 4)
        .help(text)
        .popover(isPresented: $showing, arrowEdge: .bottom) {
            Text(text)
                .font(.callout)
                .fixedSize()
                .padding(8)
        }
        .accessibilityLabel(text)
    }
}

/// A switch drawn fully in SwiftUI. The AppKit-backed Toggle inside an
/// NSPopover painted its first frame without tint; this control has no
/// AppKit backing, so every frame carries the set color.
struct MenuSwitch: View {
    let isOn: Bool
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(isOn ? appleGreen : Color.primary.opacity(0.20))
                    .frame(width: 38, height: 24)
                Circle()
                    .fill(Color.white)
                    .shadow(color: .black.opacity(0.18), radius: 1.5, y: 0.5)
                    .frame(width: 20, height: 20)
                    .padding(2)
                    .offset(x: isOn ? 16 : 0)
            }
        }
        .buttonStyle(.plain)
        .animation(Motion.knob, value: isOn)
        // No accessibilityElement(children: .ignore): it replaces the Button's
        // element and can drop its action. The label has no text to merge.
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityAddTraits(.isButton)
    }
}

/// The app mark: two vertical rails, yellow and primary.
/// Primary, not white, so the second rail shows on a light menu bar panel.
struct RailMark: View {
    var body: some View {
        HStack(spacing: 3) {
            Capsule().fill(Color(nsColor: .systemYellow)).frame(width: 4, height: 16)
            Capsule().fill(Color.primary).frame(width: 4, height: 16)
        }
    }
}
