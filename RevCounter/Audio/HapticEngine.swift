import CoreHaptics

/// Engine vibration through the phone: lumpy at idle, finer with revs, a nudge per shift.
@MainActor
final class HapticEngine {
    private var engine: CHHapticEngine?
    private var rumble: CHHapticAdvancedPatternPlayer?
    private var clock = 0.0
    private var active = false

    init() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        engine = try? CHHapticEngine()
        engine?.playsHapticsOnly = true
        engine?.resetHandler = { [weak self] in Task { @MainActor in self?.restart() } }
    }

    func start() {
        guard let engine, !active else { return }
        do {
            try engine.start()
            let event = CHHapticEvent(eventType: .hapticContinuous, parameters: [
                .init(parameterID: .hapticIntensity, value: 1), .init(parameterID: .hapticSharpness, value: 0.1)
            ], relativeTime: 0, duration: 30)
            rumble = try engine.makeAdvancedPlayer(with: CHHapticPattern(events: [event], parameters: []))
            rumble?.loopEnabled = true
            try rumble?.start(atTime: CHHapticTimeImmediate)
            active = true
        } catch { active = false }
    }

    func stop() {
        try? rumble?.stop(atTime: CHHapticTimeImmediate)
        engine?.stop()
        active = false
    }

    private func restart() { active = false; start() }

    func update(rpm: Double, load: Double, strength: Double, running: Bool, dt: Double) {
        guard active else { return }
        clock += dt
        guard clock > 0.05 else { return }
        clock = 0
        let shake = rpm < 60 ? 0 : 0.14 + 0.16 * exp(-pow((rpm - 550) / 350, 2)) + 0.38 * max(0, load - 0.35)
        try? rumble?.sendParameters([
            .init(parameterID: .hapticIntensityControl, value: Float(min(0.7, shake * strength)), relativeTime: 0),
            .init(parameterID: .hapticSharpnessControl, value: Float(min(0.6, rpm / 9000)), relativeTime: 0)
        ], atTime: CHHapticTimeImmediate)
    }

    func shift(strength: Double) { tap(intensity: Float(strength), sharpness: 0.25) }
    func click() { if !active { try? engine?.start() }; tap(intensity: 0.7, sharpness: 0.8) }

    private func tap(intensity: Float, sharpness: Float) {
        guard let engine else { return }
        let event = CHHapticEvent(eventType: .hapticTransient, parameters: [
            .init(parameterID: .hapticIntensity, value: intensity), .init(parameterID: .hapticSharpness, value: sharpness)
        ], relativeTime: 0)
        if let pattern = try? CHHapticPattern(events: [event], parameters: []) {
            try? engine.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
        }
    }
}
