import SwiftUI

/// The corner shared by the groups in the panel. It follows the panel's own corner around it.
let groupShape = RoundedRectangle(cornerRadius: PanelController.cornerRadius - PanelView.margin, style: .continuous)

extension Color {
    /// For text that explains. The system's secondary color is too faint on glass at this size.
    static let detail = Color.primary.opacity(0.7)
}

extension View {
    /// A quiet surface that keeps things together. The panel is glass already, so this is only a tint.
    func surface<S: Shape>(_ shape: S = groupShape, isHighlighted: Bool = false) -> some View {
        modifier(Surface(shape: shape, isHighlighted: isHighlighted))
    }
}

private struct Surface<S: Shape>: ViewModifier {
    let shape: S
    let isHighlighted: Bool
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content
            .background(Color.primary.opacity(isHighlighted ? 0.12 : 0.07), in: shape)
            .overlay {
                if contrast == .increased { shape.stroke(Color.primary.opacity(0.5)) }
            }
    }
}

/// A button that is a surface of its own.
struct SurfaceButtonStyle<S: Shape>: ButtonStyle {
    let shape: S

    func makeBody(configuration: Configuration) -> some View {
        SurfaceButton(label: configuration.label, isPressed: configuration.isPressed, shape: shape)
    }
}

private struct SurfaceButton<Label: View, S: Shape>: View {
    let label: Label
    let isPressed: Bool
    let shape: S
    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        label
            .surface(shape, isHighlighted: isHovered || isPressed)
            .contentShape([.interaction, .focusEffect], shape)
            .scaleEffect(isPressed && !reducesMotion ? 0.97 : 1)
            .animation(.easeOut(duration: 0.1), value: isPressed)
            .onHover { isHovered = $0 }
    }
}
