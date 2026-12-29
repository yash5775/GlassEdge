import SwiftUI

/// Everything about how the lyrics look. Each choice is shown, as a name alone would say little.
struct LyricsLookPicker: View {
    @Binding var size: IslandLook.Size
    @Binding var colors: IslandLook.Colors
    @State private var cover: Cover?

    var body: some View {
        PreviewPicker(title: "Size", detail: "How much of the song is in the notch", height: 47, selection: $size) {
            IslandPreview(size: $0, colors: colors, cover: cover, zoom: 0.39)
        }
        .task { cover = await Cover.sample() }
        PreviewPicker(title: "Colors", detail: "The cover’s colors behind the line that is sung", height: 42, selection: $colors) {
            IslandPreview(size: .twoLines, colors: $0, cover: cover, zoom: 0.45)
        }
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

/// Choices with a picture of each. The chosen one has a ring, like the appearances in System Settings.
private struct PreviewPicker<Value: Choice, Preview: View>: View {
    let title: String
    let detail: String
    /// Of the pictures.
    let height: CGFloat
    @Binding var selection: Value
    @ViewBuilder let preview: (Value) -> Preview

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail).font(.subheadline).foregroundStyle(Color.detail)
            }
            ForEach(Array(Value.allCases), id: \.self) { value in
                Button { selection = value } label: { row(value, isSelected: value == selection) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(title): \(value.title)")
                    .accessibilityAddTraits(value == selection ? .isSelected : [])
            }
        }
        .animation(.easeOut(duration: 0.15), value: selection)
    }

    private func row(_ value: Value, isSelected: Bool) -> some View {
        HStack(spacing: 10) {
            preview(value)
                .frame(width: 172, height: height)
                .background(Color.primary.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .padding(3)
                .overlay {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(Color.accentColor, lineWidth: 2)
                        .opacity(isSelected ? 1 : 0)
                }
            Text(value.title).fontWeight(isSelected ? .semibold : .regular).lineLimit(1)
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }
}
