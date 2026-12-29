import QuartzCore

/// How a layer gets from where it is to where it should be.
enum Motion {
    case none
    /// Apple's springs: `response` is how quickly it moves, and a `damping` of 1 has no bounce.
    case spring(response: Double, damping: Double, delay: Double = 0)
    case ease(_ duration: Double, delay: Double = 0)

    fileprivate var delay: Double {
        switch self {
        case .none: 0
        case .spring(_, _, let delay), .ease(_, let delay): delay
        }
    }

    fileprivate var animation: CABasicAnimation? {
        switch self {
        case .none: return nil
        case .spring(let response, let damping, _):
            let spring = CASpringAnimation()
            let speed = 2 * Double.pi / response
            spring.mass = 1
            spring.stiffness = speed * speed
            spring.damping = 2 * damping * speed
            spring.duration = spring.settlingDuration
            return spring
        case .ease(let duration, _):
            let ease = CABasicAnimation()
            ease.duration = duration
            ease.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            return ease
        }
    }
}

extension CALayer {
    /// Changes something, starting from what is on screen at that moment.
    func set(_ keyPath: String, to value: Any, _ motion: Motion = .none) {
        if let current = self.value(forKeyPath: keyPath) as? NSObject, current.isEqual(value) { return }
        let start = (presentation() ?? self).value(forKeyPath: keyPath)
        CATransaction.withoutActions { setValue(value, forKeyPath: keyPath) }
        removeAnimation(forKey: keyPath)
        guard let animation = motion.animation else { return }
        animation.keyPath = keyPath
        animation.fromValue = start
        if motion.delay > 0 {
            animation.beginTime = convertTime(CACurrentMediaTime(), from: nil) + motion.delay
            animation.fillMode = .backwards
        }
        add(animation, forKey: keyPath)
    }
}

extension CAFrameRateRange {
    /// For small movements that go on for a whole song. Drawing them half as often looks the same, and lets the
    /// Mac rest in between.
    static let easygoing = CAFrameRateRange(minimum: 15, maximum: 60, preferred: 30)
}

extension CATransaction {
    /// Layers fade between values by themselves otherwise.
    static func withoutActions(_ changes: () -> Void) {
        begin()
        setDisableActions(true)
        changes()
        commit()
    }
}
