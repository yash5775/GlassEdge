import EdgeKit
import SwiftUI

/// Takes the place of the trackpad while its corners are set up. Each menu sits in the corner it is for.
struct CornerEditor: View {
    @Binding var corners: [Corner: CornerAction]
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                menu(for: .topLeft)
                menu(for: .topRight)
            }
            Spacer(minLength: 0)
            Text("Double-tap a corner to use it.\nTaps on it no longer click.")
                .font(.subheadline)
                .foregroundStyle(Color.detail)
                .multilineTextAlignment(.center)
            Button("Done", action: close)
                .keyboardShortcut(.defaultAction)
                .padding(.top, 6)
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                menu(for: .bottomLeft)
                menu(for: .bottomRight)
            }
        }
        .padding(10)
    }

    private func menu(for corner: Corner) -> some View {
        let isTop = corner == .topLeft || corner == .topRight
        let picker = Picker("\(corner.title) corner", selection: action(of: corner)) {
            Text("Nothing").tag(CornerAction?.none)
            ForEach(CornerAction.groups, id: \.self) { group in
                Divider()
                ForEach(group) { Text($0.title).tag(CornerAction?.some($0)) }
            }
        }
        .labelsHidden()
        .controlSize(.small)
        let name = Text(corner.title).font(.subheadline).foregroundStyle(Color.detail).accessibilityHidden(true)

        return VStack(alignment: .leading, spacing: 3) {
            if isTop { name }
            picker
            if !isTop { name }
        }
        .frame(maxWidth: .infinity)
    }

    private func action(of corner: Corner) -> Binding<CornerAction?> {
        Binding { corners[corner] } set: { corners[corner] = $0 }
    }
}
