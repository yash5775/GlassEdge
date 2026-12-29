import EdgeKit
import SwiftUI

/// The trackpad from above: the levels along its edges, what its corners do, and the fingers on it.
struct TrackpadView: View {
    let settings: Settings
    let isOn: Bool
    /// Whether to show how far in the edges reach.
    let showsEdgeWidth: Bool
    @ObservedObject var levels: Levels
    @ObservedObject var map: TouchMap

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                corner(.topLeft)
                bar(.top)
                corner(.topRight)
            }
            HStack(spacing: 6) {
                if settings.swapSides { volumeBar } else { brightnessBar }
                Spacer()
                if settings.swapSides { brightnessBar } else { volumeBar }
            }
            HStack(spacing: 6) {
                corner(.bottomLeft)
                bar(.bottom)
                corner(.bottomRight)
            }
        }
        .opacity(isOn ? 1 : 0.5)
        .overlay {
            Readout(settings: settings, isOn: isOn, gesture: map.gesture, levels: levels)
                .padding(LevelBar.thickness + 6)
        }
        .padding(8)
        .overlay { if showsEdgeWidth { EdgeBand(width: settings.edgeWidth) } }
        .overlay { Fingers(fingers: map.fingers) }
    }

    private var volumeBar: some View {
        bar(.volume, axis: .vertical, isUsed: settings.usesVolumeEdge)
    }

    private var brightnessBar: some View {
        bar(.brightness, axis: .vertical, isUsed: settings.usesBrightnessEdge)
    }

    /// The top or bottom edge. A tap and a slide can do different things there.
    @ViewBuilder private func bar(_ edge: EdgeKit.Edge) -> some View {
        let config = settings.edgeConfig
        let hasButtons = edge == config.buttonsEdge
        if edge == config.mediaEdge {
            MediaBar(slide: config.mediaSlide, hasButtons: hasButtons, isActive: map.activeControl == .media)
        } else if hasButtons, !settings.usesKeyLightEdge || levels.keyLight == nil {
            MediaBar(slide: .off, hasButtons: true, isActive: false)
        } else {
            bar(.keyLight, axis: .horizontal, isUsed: settings.usesKeyLightEdge, hasButtons: hasButtons)
        }
    }

    private func corner(_ corner: Corner) -> some View {
        let count: Int = if case .cornerTap(corner, let count) = map.gesture { count } else { 0 }
        return CornerMark(corner: corner, action: settings.corners[corner], tapCount: count)
    }

    @ViewBuilder private func bar(
        _ control: EdgeControl, axis: Axis, isUsed: Bool, hasButtons: Bool = false
    ) -> some View {
        let isMuted = control == .volume && levels.isMuted
        if isUsed, let level = levels[control] {
            LevelBar(
                symbol: isMuted ? "speaker.slash.fill" : control.symbol, level: isMuted ? 0 : level, axis: axis,
                isActive: map.activeControl == control, buttons: hasButtons ? MediaBar.buttons : []
            )
            .frame(width: axis == .vertical ? LevelBar.thickness : nil,
                   height: axis == .horizontal ? LevelBar.thickness : nil)
            .help("\(axis == .vertical ? "Slide up or down" : "Slide left or right") for \(control.title.lowercased())"
                + (hasButtons ? ". \(MediaBar.buttonsHelp)" : ""))
            .accessibilityElement()
            .accessibilityLabel(control.title)
            .accessibilityValue(isMuted ? "Muted" : level.formatted(.percent.precision(.fractionLength(0))))
        } else {
            Capsule()
                .strokeBorder(Color.primary.opacity(0.1))
                .frame(width: axis == .vertical ? LevelBar.thickness : nil,
                       height: axis == .horizontal ? LevelBar.thickness : nil)
                .accessibilityHidden(true)
        }
    }
}

// MARK: - Edges

/// One level, filled from the bottom or from the left.
private struct LevelBar: View {
    static let thickness: CGFloat = 28

    let symbol: String
    let level: Double
    let axis: Axis
    let isActive: Bool
    /// What taps do on the left, in the middle and on the right, if anything.
    var buttons: [String] = []
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            Color.primary.opacity(0.1)
            label.foregroundStyle(.primary)
            // The label again, in a color that stands out on the filled part.
            ZStack {
                fill
                label.foregroundStyle(isActive || colorScheme == .light ? .white : .black)
            }
            .mask { GeometryReader { filledPart(of: $0.size) } }
        }
        .clipShape(Capsule())
        .animation(.easeOut(duration: 0.12), value: level)
        .animation(.easeOut(duration: 0.12), value: isActive)
    }

    private var fill: Color {
        isActive ? .accentColor : colorScheme == .light ? Color(white: 0.4) : .white
    }

    private func filledPart(of size: CGSize) -> some View {
        let length = (axis == .vertical ? size.height : size.width) * level
        return Rectangle()
            .frame(width: axis == .horizontal ? length : nil, height: axis == .vertical ? length : nil)
            .frame(width: size.width, height: size.height, alignment: .bottomLeading)
    }

    @ViewBuilder private var label: some View {
        let number = Text((level * 100).formatted(.number.precision(.fractionLength(0))))
            .font(.system(size: 11, weight: .semibold))
            .monospacedDigit()
        let icon = Image(systemName: symbol).font(.system(size: 13, weight: .medium)).frame(width: 20)
        switch axis {
        case .vertical:
            VStack(spacing: 0) { number; Spacer(minLength: 0); icon }.padding(.vertical, 8)
        case .horizontal:
            HStack(spacing: 0) {
                icon
                Spacer(minLength: 0)
                ForEach(buttons, id: \.self) {
                    Image(systemName: $0).font(.system(size: 12, weight: .medium))
                    Spacer(minLength: 0)
                }
                number
            }
            .padding(.horizontal, 8)
        }
    }
}

/// The media edge, with what a tap on each part of it does, or a slide if it has no buttons.
private struct MediaBar: View {
    static let buttons = ["backward.fill", "playpause.fill", "forward.fill"]
    static let buttonsHelp = "Tap for previous, play and next"

    let slide: EdgeConfig.MediaSlide
    let hasButtons: Bool
    let isActive: Bool

    var body: some View {
        HStack(spacing: 0) {
            ForEach(symbols, id: \.self) {
                Image(systemName: $0).frame(maxWidth: .infinity)
            }
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(isActive ? .white : .detail)
        .frame(maxWidth: .infinity)
        .frame(height: LevelBar.thickness)
        .background(isActive ? Color.accentColor : Color.primary.opacity(0.1), in: Capsule())
        .opacity(isUsed ? 1 : 0)
        .overlay {
            if !isUsed { Capsule().strokeBorder(Color.primary.opacity(0.1)) }
        }
        .help(help)
        .accessibilityElement()
        .accessibilityLabel("Media")
        .accessibilityValue(help)
    }

    private var isUsed: Bool { slide != .off || hasButtons }

    private var symbols: [String] {
        if hasButtons { Self.buttons }
            else if slide == .skip { ["backward.fill", "forward.fill"] }
            else { ["arrow.left.and.right"] }
    }

    private var help: String {
        guard isUsed else { return "Off" }
        let slide: String? = switch slide {
        case .seek: "Slide to move through what is playing"
        case .skip: "Swipe to change the track"
        case .off: nil
        }
        return [slide, hasButtons ? Self.buttonsHelp : nil].compactMap(\.self).joined(separator: ". ")
    }
}

/// The part of the trackpad that counts as an edge, to scale.
private struct EdgeBand: View {
    /// In millimetres.
    let width: Double

    var body: some View {
        GeometryReader { geometry in
            let pad = TouchInput.shared.pad
            let x = geometry.size.width * width / pad.width
            let y = geometry.size.height * width / pad.height
            Path { path in
                path.addRect(CGRect(origin: .zero, size: geometry.size))
                path.addRect(CGRect(origin: .zero, size: geometry.size).insetBy(dx: x, dy: y))
            }
            .fill(Color.accentColor.opacity(0.4), style: FillStyle(eoFill: true))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Corners and fingers

private struct CornerMark: View {
    let corner: Corner
    let action: CornerAction?
    let tapCount: Int

    var body: some View {
        ZStack {
            if let action {
                Circle().fill(tapCount == 2 ? Color.accentColor : Color.primary.opacity(0.1))
                Image(systemName: action.symbol)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(tapCount == 2 ? .white : .primary)
            } else {
                Circle().strokeBorder(Color.primary.opacity(0.1))
            }
            if tapCount == 1 { Circle().strokeBorder(Color.accentColor, lineWidth: 2) }
        }
        .frame(width: LevelBar.thickness, height: LevelBar.thickness)
        .help(action.map { "Double-tap for \($0.title)" } ?? "This corner does nothing yet")
        .accessibilityElement()
        .accessibilityLabel("\(corner.title) corner")
        .accessibilityValue(action?.title ?? "Nothing")
    }
}

private struct Fingers: View {
    @ObservedObject var fingers: TouchMap.Fingers

    var body: some View {
        Canvas { context, size in
            for touch in fingers.touches {
                let center = CGPoint(x: touch.x * size.width, y: (1 - touch.y) * size.height)
                let dot = Path(ellipseIn: CGRect(x: center.x - 10, y: center.y - 10, width: 20, height: 20))
                context.fill(dot, with: .color(.accentColor.opacity(0.35)))
                context.stroke(dot, with: .color(.accentColor), lineWidth: 1.5)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - The middle

/// Says what was just done, or what to do.
private struct Readout: View {
    let settings: Settings
    let isOn: Bool
    let gesture: TouchMap.Gesture?
    @ObservedObject var levels: Levels

    var body: some View {
        VStack(spacing: 0) {
            if case .slide(let control) = gesture, let level = levels[control] {
                Text(control == .volume && levels.isMuted
                    ? "Muted" : level.formatted(.percent.precision(.fractionLength(0))))
                    .font(.title.weight(.semibold))
                    .monospacedDigit()
            }
            Text(caption)
                .font(.callout)
                .foregroundStyle(Color.detail)
                .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
    }

    private var caption: String {
        guard isOn else { return "Edges are off" }
        return switch gesture {
        case .slide(.media): settings.mediaSlide == .seek ? "Moving through the track" : "Swipe to change the track"
        case .slide(let control): control.title
        case .command(.previous): "Previous track"
        case .command(.playPause): "Play or pause"
        case .command(.next): "Next track"
        case .cornerTap(let corner, let count):
            if let action = settings.corners[corner]?.title { count == 2 ? action : "Tap again for\n\(action)" }
                else { "Nothing" }
        case nil:
            (settings.requiresModifier ? "Hold Fn or ⌥ and slide an edge" : "Slide an edge")
                + (settings.slidesWithTwoFingers ? "\nwith two fingers" : "")
        }
    }
}

// MARK: - Names

extension EdgeControl {
    var title: String {
        switch self {
        case .volume: "Volume"
        case .brightness: "Brightness"
        case .keyLight: "Keyboard light"
        case .media: "Media"
        }
    }

    var symbol: String {
        switch self {
        case .volume: "speaker.wave.2.fill"
        case .brightness: "sun.max.fill"
        case .keyLight: "light.max"
        case .media: "playpause.fill"
        }
    }
}

extension Corner {
    var title: String {
        switch self {
        case .topLeft: "Top left"
        case .topRight: "Top right"
        case .bottomLeft: "Bottom left"
        case .bottomRight: "Bottom right"
        }
    }
}
