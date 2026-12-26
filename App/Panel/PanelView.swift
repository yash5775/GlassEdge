import SwiftUI

/// Everything inside the panel.
struct PanelView: View {
    static let width: CGFloat = 320
    static let margin: CGFloat = 12

    let model: AppModel
    @ObservedObject var navigation: PanelNavigation

    var body: some View {
        ZStack(alignment: .top) {
            if navigation.showsSettings {
                SettingsView(model: model) { navigation.showsSettings = false }
                    .frame(height: min(navigation.maxHeight, 620))
            } else {
                MainView(model: model, navigation: navigation)
            }
        }
        .frame(width: Self.width)
        .animation(.easeOut(duration: 0.15), value: navigation.showsSettings)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { navigation.onHeightChange?($0) }
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

/// What the panel shows besides the main view.
final class PanelNavigation: ObservableObject {
    @Published var showsSettings = false
    @Published var editsCorners = false
    /// The room there is on the screen.
    @Published var maxHeight: CGFloat = 620
    var onHeightChange: ((CGFloat) -> Void)?
}
