/// Everything that shapes how touches become edge events.
public struct EdgeConfig: Sendable, Equatable {
    public enum MediaEdge: Sendable {
        case off
        /// One swipe skips one track.
        case skip
        /// Drag to move through the track; tap for previous, play or pause, next.
        case seek
    }

    /// How far in from the rim an edge reaches, in millimetres.
    public var edgeWidth = 9.0
    /// At 1× a slide along the full height of the pad covers all sixteen steps; at 2×, half of it does.
    public var sensitivity = 2.0
    /// Share of the side edges, measured up from the bottom, where a slide may start.
    public var activeArea = 1.0
    public var swapSides = false
    /// Media on the top edge and the keyboard light on the bottom one.
    public var swapTopAndBottom = false
    public var usesVolumeEdge = true
    public var usesBrightnessEdge = true
    public var usesKeyLightEdge = true
    public var mediaEdge = MediaEdge.seek
    public var reversesMedia = false
    /// The middle of the media edge plays or pauses on a double-tap instead of a single one.
    public var doubleTapToPlay = false
    /// Corners that have an action.
    public var corners: Set<Corner> = [.topRight]
    /// Slides take two fingers instead of one. Taps still take one.
    public var slidesWithTwoFingers = false
    /// Edges only respond while Fn or Option is held.
    public var requiresModifier = false
    /// Shift and Option together split each step into four.
    public var fineControl = true
    /// Every step is a quarter step.
    public var alwaysFine = false

    public init() {}

    func control(for edge: Edge) -> EdgeControl {
        switch edge {
        case .left: swapSides ? .volume : .brightness
        case .right: swapSides ? .brightness : .volume
        case .top: swapTopAndBottom ? .media : .keyLight
        case .bottom: swapTopAndBottom ? .keyLight : .media
        }
    }

    func isUsed(_ edge: Edge) -> Bool {
        switch control(for: edge) {
        case .volume: usesVolumeEdge
        case .brightness: usesBrightnessEdge
        case .keyLight: usesKeyLightEdge
        case .media: mediaEdge != .off
        }
    }
}
