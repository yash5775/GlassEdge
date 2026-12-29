import SwiftUI

/// The first thing the panel shows: the trackpad and what its edges and corners do.
struct MainView: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var levels: Levels
    @ObservedObject private var navigation: PanelNavigation
    @State private var adjustsWidth = false

    init(model: AppModel, navigation: PanelNavigation) {
        self.model = model
        levels = model.levels
        self.navigation = navigation
    }

    var body: some View {
        VStack(spacing: 10) {
            header
            if !model.hasAccess || !model.isSetUp {
                SetupGuide(model: model)
            }
            // Nothing of this works before. The panel also stays open over System Settings then, so it's kept small.
            if model.hasAccess {
                trackpad
                tiles
                sliders
            }
            footer
        }
        .padding(PanelView.margin)
    }

    private var header: some View {
        HStack {
            Text("GlassEdge").font(.headline)
            Spacer()
            StatusLabel(status: model.status)
        }
        .padding(.horizontal, 4)
    }

    private var trackpad: some View {
        ZStack {
            if navigation.editsCorners {
                CornerEditor(corners: $model.settings.corners) { navigation.editsCorners = false }
            } else {
                TrackpadView(
                    settings: model.settings, isOn: model.status == .ready, showsEdgeWidth: adjustsWidth,
                    levels: levels, map: model.touchMap
                )
            }
        }
        .frame(height: 184)
        .surface()
        .clipShape(groupShape)
        .animation(.easeOut(duration: 0.15), value: navigation.editsCorners)
    }

    // MARK: - Tiles

    private var tiles: some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            GridRow {
                Tile(
                    title: "Brightness",
                    detail: model.settings.usesBrightnessEdge ? sideName(isLeft: !model.settings.swapSides) : "Off",
                    symbol: "sun.max.fill", isOn: model.settings.usesBrightnessEdge
                ) { model.settings.usesBrightnessEdge.toggle() }
                Tile(
                    title: "Volume",
                    detail: model.settings.usesVolumeEdge ? sideName(isLeft: model.settings.swapSides) : "Off",
                    symbol: "speaker.wave.2.fill", isOn: model.settings.usesVolumeEdge
                ) { model.settings.usesVolumeEdge.toggle() }
            }
            GridRow {
                Tile(
                    title: "Media", detail: mediaPlace,
                    symbol: "play.fill", isOn: model.settings.isMediaOn
                ) { model.settings.toggleMedia() }
                if levels.keyLight != nil {
                    Tile(
                        title: "Key light",
                        detail: model.settings.usesKeyLightEdge ? edgeName(isTop: !model.settings.swapTopAndBottom) : "Off",
                        symbol: "light.max", isOn: model.settings.usesKeyLightEdge
                    ) { model.settings.usesKeyLightEdge.toggle() }
                }
            }
            GridRow {
                Tile(
                    title: "Haptics", detail: model.settings.haptics.title, symbol: "waveform",
                    isOn: model.settings.haptics != .off, action: model.changeHaptics
                )
                Tile(
                    title: "Corners", detail: cornerSummary, symbol: "viewfinder",
                    isOn: !model.settings.corners.isEmpty
                ) { navigation.editsCorners.toggle() }
            }
        }
    }

    private func sideName(isLeft: Bool) -> String { isLeft ? "Left edge" : "Right edge" }
    private func edgeName(isTop: Bool) -> String { isTop ? "Top edge" : "Bottom edge" }

    private var mediaPlace: String {
        let config = model.settings.edgeConfig
        let slide = config.mediaSlide == .off ? nil : config.mediaEdge
        return switch (slide, config.buttonsEdge) {
        case (nil, nil): "Off"
        case (let slide?, let buttons?) where slide != buttons: "Top and bottom"
        case (let edge?, _), (nil, let edge?): edgeName(isTop: edge == .top)
        }
    }

    private var cornerSummary: String {
        let actions = model.settings.corners.values
        return if navigation.editsCorners { "Choose actions" }
            else if actions.isEmpty { "Off" }
            else if actions.count == 1 { actions.first!.title }
            else { "\(actions.count) corners" }
    }

    // MARK: - Sliders

    private var sliders: some View {
        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 6) {
            GridRow {
                Text("Sensitivity")
                Slider(value: $model.settings.sensitivity, in: 0.5...3, step: 0.25) { Text("Sensitivity") }
                    .labelsHidden()
                Text("\(model.settings.sensitivity.formatted())×").gridColumnAlignment(.trailing)
            }
            GridRow {
                Text("Edge width")
                Slider(value: $model.settings.edgeWidth, in: 3...15, step: 1) { Text("Edge width") }
                    onEditingChanged: { adjustsWidth = $0 }
                    .labelsHidden()
                Text("\(model.settings.edgeWidth.formatted()) mm")
            }
        }
        .monospacedDigit()
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .surface()
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 8) {
            Button { navigation.showsSettings = true } label: { FooterLabel(title: "Settings", symbol: "gearshape") }
                .keyboardShortcut(",")
                .help("Settings")
            UpdateButton(updater: model.updater)
            Spacer()
            Menu {
                Button(model.settings.isPaused ? "Resume GlassEdge" : "Pause GlassEdge") {
                    model.settings.isPaused.toggle()
                }
                Button("About GlassEdge", action: NSApp.showAbout)
            } label: { FooterLabel(title: "More", symbol: "ellipsis") }
                .menuStyle(.button)
                .menuIndicator(.hidden)
                .help("More")
            Button { NSApp.terminate(nil) } label: { FooterLabel(title: "Quit GlassEdge", symbol: "power") }
                .keyboardShortcut("q")
                .help("Quit GlassEdge")
        }
        .buttonStyle(SurfaceButtonStyle(shape: Circle()))
    }
}

// MARK: - Parts

private struct StatusLabel: View {
    let status: AppModel.Status

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(title).font(.callout).foregroundStyle(Color.detail)
        }
        .accessibilityElement(children: .combine)
    }

    private var title: String {
        switch status {
        case .needsAccess: "Needs access"
        case .paused: "Paused"
        case .ready: "Ready"
        }
    }

    private var color: Color {
        switch status {
        case .needsAccess: .orange
        case .paused: .secondary
        case .ready: .green
        }
    }
}

/// A switch in the style of Control Center.
private struct Tile: View {
    let title: String
    let detail: String
    let symbol: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isOn ? .white : .primary)
                    .frame(width: 28, height: 28)
                    .background(isOn ? Color.accentColor : Color.primary.opacity(0.12), in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).fontWeight(.medium)
                    Text(detail).font(.subheadline).foregroundStyle(Color.detail)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(8)
        }
        .buttonStyle(SurfaceButtonStyle(shape: groupShape))
        .accessibilityElement()
        .accessibilityLabel(title)
        .accessibilityValue(detail)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, action)
    }
}

/// Only there while there is a newer version.
private struct UpdateButton: View {
    @ObservedObject var updater: Updater

    var body: some View {
        Group {
            switch updater.state {
            case .none:
                EmptyView()
            case .available(let version):
                Button("Update", action: updater.install)
                    .buttonStyle(.borderedProminent)
                    .help("Update to GlassEdge \(version)")
            case .installing:
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text("Updating…").foregroundStyle(Color.detail)
                }
                .accessibilityElement(children: .combine)
            case .failed:
                Button("Download…", action: updater.openWebsite)
                    .buttonStyle(.bordered)
                    .help("GlassEdge couldn’t update itself. Get the new version from the website.")
            }
        }
        .controlSize(.large)
        .animation(.easeOut(duration: 0.15), value: updater.state)
    }
}

private struct FooterLabel: View {
    let title: String
    let symbol: String

    var body: some View {
        Label(title, systemImage: symbol)
            .labelStyle(.iconOnly)
            .font(.system(size: 13, weight: .medium))
            .frame(width: 28, height: 28)
    }
}

extension Haptics.Strength {
    var title: String {
        switch self {
        case .off: "Off"
        case .light: "Light"
        case .medium: "Medium"
        case .strong: "Strong"
        }
    }
}
