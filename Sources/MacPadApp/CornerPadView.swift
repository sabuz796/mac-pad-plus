import MacPadCore
import SwiftUI

/// The Corners page's pad: each corner shows its action and opens a menu to
/// change it. The pickers below it stay for keyboard and VoiceOver users.
struct CornerPadView: View {
    @Binding var actions: [String: CornerAction]

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                )

            ForEach(Corner.allCases, id: \.self) { corner in
                chip(for: corner)
                    .padding(10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment(of: corner))
            }
        }
    }

    private func chip(for corner: Corner) -> some View {
        let action = actions[corner.rawValue]
        return Menu {
            Picker(corner.displayName, selection: Binding(
                get: { actions[corner.rawValue] },
                set: { actions[corner.rawValue] = $0 }
            )) {
                Label("None", systemImage: "minus.circle")
                    .tag(CornerAction?.none)
                ForEach(CornerAction.allCases, id: \.self) { action in
                    Label(action.displayName, systemImage: action.symbolName)
                        .tag(action as CornerAction?)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            Label(action?.displayName ?? "Add", systemImage: action?.symbolName ?? "plus")
                .font(.callout)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .foregroundStyle(action == nil ? .secondary : .primary)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(Color.primary.opacity(action == nil ? 0.04 : 0.08)))
        .accessibilityLabel("\(corner.displayName) corner")
        .accessibilityValue(action?.displayName ?? "None")
    }

    private func alignment(of corner: Corner) -> Alignment {
        switch corner {
        case .topLeft: return .topLeading
        case .topRight: return .topTrailing
        case .bottomLeft: return .bottomLeading
        case .bottomRight: return .bottomTrailing
        }
    }
}
