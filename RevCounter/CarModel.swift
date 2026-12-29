import Observation
import QuartzCore
import UIKit

/// Runs the simulation in step with the display and publishes what the instruments show.
@Observable @MainActor
final class CarModel {
    // Instrument readings
    private(set) var needleRPM = 0.0
    private(set) var needleTemp = Engine.ambientTemp
    private(set) var speedKmh = 0
    private(set) var gear = 1
    private(set) var engineState = Engine.State.off
    private(set) var inDrive = false
    private(set) var throttle = 0.0            // pedal positions after foot inertia, 0…1
    private(set) var brake = 0.0
    private(set) var revLimit = Int(Engine.coldLimit)
    private(set) var isCold = true
    private(set) var hint: String?

    // Finger positions
    @ObservationIgnored var throttleInput = 0.0
    @ObservationIgnored var brakeInput = 0.0

    @ObservationIgnored private var sim = Drivetrain()
    @ObservationIgnored private let sound = SoundEngine()
    @ObservationIgnored private let haptics = HapticEngine()
    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var lastTime: CFTimeInterval = 0
    @ObservationIgnored private var needleVelocity = 0.0
    @ObservationIgnored private var needle = 0.0
    @ObservationIgnored private var speedClock = 0.0
    @ObservationIgnored private var hintClock = 0.0
    @ObservationIgnored private var lastShiftCount = 0
    private static let dt = 0.0005

    init() {
        #if DEBUG
        // Lets test runs begin with a warm engine: launch with `-warm`.
        if CommandLine.arguments.contains("-warm") { sim.engine.setTemperature(88) }
        #endif
    }

    // MARK: Controls

    func pressStartStop() {
        haptics.click()
        if sim.engine.state == .off {
            // Like any automatic, the starter is locked out unless it is in neutral.
            guard sim.transmission.selector == .neutral else { return show("Select N to start") }
            sound.start()
            haptics.start()
            sim.engine.start()
        } else {
            sim.engine.stop()
        }
    }

    func select(_ s: Transmission.Selector) {
        guard s != sim.transmission.selector else { return }
        haptics.click()
        sim.transmission.select(s)
        inDrive = s == .drive
    }

    private func show(_ text: String) { hint = text; hintClock = 2.5 }

    // MARK: Lifecycle

    func resume() {
        guard link == nil else { return }
        lastTime = 0
        let l = CADisplayLink(target: self, selector: #selector(tick))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        link = l
        if sim.engine.state != .off || sim.speed > 0.1 { sound.start(); haptics.start() }
    }

    func pause() {
        link?.invalidate()
        link = nil
        throttleInput = 0
        brakeInput = 0
        sound.pause()
        haptics.stop()
        UIApplication.shared.isIdleTimerDisabled = false
    }

    @objc private func tick(_ l: CADisplayLink) {
        defer { lastTime = l.timestamp }
        guard lastTime > 0 else { return }
        let frame = min(l.timestamp - lastTime, 0.05)
        let steps = max(1, Int((frame / Self.dt).rounded()))
        let dt = frame / Double(steps)

        var pedal = throttle, foot = brake
        for _ in 0..<steps {
            // A foot cannot teleport a pedal; the return spring is quick but not instant.
            pedal += (throttleInput - pedal).clamped(-7 * dt, 9 * dt)
            foot += (brakeInput - foot).clamped(-9 * dt, 8 * dt)
            sim.step(dt: dt, throttle: pedal, brake: foot)
            // Needle: a small mass on a damped spring, chasing the tach signal.
            needleVelocity += ((sim.rpm - needle) * 900 - needleVelocity * 46) * dt
            needle += needleVelocity * dt
        }
        if pedal != throttle { throttle = pedal }
        if foot != brake { brake = foot }
        let shown = needle.clamped(0, 7250)
        if abs(shown - needleRPM) > 0.5 { needleRPM = shown }

        let e = sim.engine
        needleTemp += (e.coolantTemp - needleTemp) * min(1, frame / 0.6)
        if engineState != e.state {
            engineState = e.state
            UIApplication.shared.isIdleTimerDisabled = e.state != .off
        }
        if gear != sim.transmission.gear { gear = sim.transmission.gear }
        let limit = Int((e.revLimit / 100).rounded(.down)) * 100
        if limit != revLimit { revLimit = limit }
        if isCold != (e.warmth < 0.995) { isCold.toggle() }

        speedClock += frame
        if speedClock > 0.12 {                 // digital readouts refresh a few times a second
            speedClock = 0
            let v = Int((sim.indicatedSpeed * 3.6).rounded())
            if v != speedKmh { speedKmh = v }
        }
        if hintClock > 0 { hintClock -= frame; if hintClock <= 0 { hint = nil } }

        sound.parameters.update(from: sim)
        haptics.update(rpm: sim.rpm, load: e.manifoldPressure / Engine.ambientPressure, running: e.state != .off, dt: frame)
        if sim.transmission.shiftCount != lastShiftCount {
            lastShiftCount = sim.transmission.shiftCount
            haptics.shift(strength: 0.25 + 0.6 * throttle)
        }
    }
}
