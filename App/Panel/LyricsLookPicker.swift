import SwiftUI

/// Everything about how the lyrics look. Each choice is shown, as a name alone would say little.
struct LyricsLookPicker: View {
    @Binding var size: IslandLook.Size
    @Binding var colors: IslandLook.Colors
    @State private var cover: Cover?

    var body: some View {
        PreviewPicker(title: "Size", selection: $size) { IslandPreview(size: $0, colors: colors, cover: cover) }
            .task { cover = await Cover.sample() }
        PreviewPicker(title: "Colors", selection: $colors) { IslandColorsPreview(colors: $0, cover: cover) }
    }
}

private protocol Choice: CaseIterable, Hashable {
    var title: String { get }
}

extension IslandLook.Size: Choice {
    var title: String {
        switch self {
        case .small: "Small"
        case .oneLine: "One line"
        case .twoLines: "Two lines"
        case .large: "Large"
        }
    }
}

extension IslandLook.Colors: Choice {
    var title: String {
        switch self {
        case .dark: "Dark"
        case .soft: "Soft"
        case .bright: "Bright"
        }
    }
}

/// Choices side by side, with a picture of each. The chosen one has a ring, like the appearances in System Settings.
private struct PreviewPicker<Value: Choice, Preview: View>: View {
    let title: String
    @Binding var selection: Value
    @ViewBuilder let preview: (Value) -> Preview

    /// The room for the ring around a picture.
    private static var ring: CGFloat { 3 }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
            HStack(spacing: 2) {
                ForEach(Array(Value.allCases), id: \.self) { value in
                    Button { selection = value } label: { tile(value, isSelected: value == selection) }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(title): \(value.title)")
                        .accessibilityAddTraits(value == selection ? .isSelected : [])
                }
            }
            // The pictures line up with the title, not their rings.
            .padding(.horizontal, -Self.ring)
        }
        .animation(.easeOut(duration: 0.15), value: selection)
    }

    private func tile(_ value: Value, isSelected: Bool) -> some View {
        VStack(spacing: 2) {
            preview(value)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .padding(Self.ring)
                .overlay {
                    RoundedRectangle(cornerRadius: 6 + Self.ring, style: .continuous)
                        .strokeBorder(Color.accentColor, lineWidth: 2)
                        .opacity(isSelected ? 1 : 0)
                }
            Text(value.title)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? Color.primary : Color.detail)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}
