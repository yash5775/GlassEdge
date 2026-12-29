/// Everything that shapes how touches become edge events.
public struct EdgeConfig: Sendable, Equatable {
    /// What a slide along the media edge does.
    public enum MediaSlide: String, Codable, Sendable {
        case off
        /// One swipe skips one track.
        case skip
        /// Drag to move through the track.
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
    public var mediaSlide = MediaSlide.seek
    /// Taps for media: previous on the left, play or pause in the middle, next on the right.
    public var usesMediaButtons = true
    /// The buttons are on the keyboard light's edge instead of the media edge. Taps and slides don't get in each
    /// other's way, so both work there.
    public var splitsMedia = false
    /// The middle button plays or pauses on a double-tap instead of a single one.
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

    /// The edge where a slide is for media.
    public var mediaEdge: Edge { swapTopAndBottom ? .top : .bottom }

    /// The edge where taps are for media, unless they're off.
    public var buttonsEdge: Edge? {
        usesMediaButtons ? (swapTopAndBottom != splitsMedia ? .top : .bottom) : nil
    }

    func control(for edge: Edge) -> EdgeControl {
        switch edge {
        case .left: swapSides ? .volume : .brightness
        case .right: swapSides ? .brightness : .volume
        case .top: swapTopAndBottom ? .media : .keyLight
        case .bottom: swapTopAndBottom ? .keyLight : .media
        }
    }

    /// Whether an edge does anything. It can have a slide, the media buttons, or both.
    func isUsed(_ edge: Edge) -> Bool {
        slides(edge) || edge == buttonsEdge
    }

    func slides(_ edge: Edge) -> Bool {
        switch control(for: edge) {
        case .volume: usesVolumeEdge
        case .brightness: usesBrightnessEdge
        case .keyLight: usesKeyLightEdge
        case .media: mediaSlide != .off
        }
    }
}
