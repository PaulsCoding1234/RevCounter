import Observation
import QuartzCore
import UIKit

/// What the player can choose from the menu.
enum GameMode: String, CaseIterable {
    case classicV8, ghibliSQ4, ghibliFullScreen, ghibliTouchscreen
    var name: String {
        switch self {
        case .classicV8: CarSpec.classicV8.name
        case .ghibliSQ4: CarSpec.ghibliSQ4.name
        case .ghibliFullScreen: "Ghibli Full Screen"
        case .ghibliTouchscreen: "Ghibli Touchscreen"
        }
    }
    /// Played with the phone on its side.
    var isWide: Bool { self == .ghibliFullScreen || self == .ghibliTouchscreen }
    var car: CarSpec.Model { self == .classicV8 ? .classicV8 : .ghibliSQ4 }
}

/// Runs the simulation in step with the display and publishes what the instruments show.
@Observable @MainActor
final class CarModel {
    private(set) var mode: GameMode
    var model: CarSpec.Model { mode.car }
    /// Electronics of the full-screen Ghibli; nil in the other modes.
    private(set) var cluster: Cluster?
    /// The touchscreen in the dashboard; nil in the other modes.
    private(set) var headUnit: HeadUnit?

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
    /// Seatbelt reminder: chimes and blinks from engine start until its light is tapped.
    private(set) var beltReminder = false
    private(set) var beltLamp = false

    // Finger positions
    @ObservationIgnored var throttleInput = 0.0
    @ObservationIgnored var brakeInput = 0.0

    @ObservationIgnored private var sim: Drivetrain
    @ObservationIgnored private var parkedTemp: [GameMode: Double] = [:]
    @ObservationIgnored private let sound = SoundEngine()
    @ObservationIgnored private let haptics = HapticEngine()
    @ObservationIgnored private lazy var speakers = HeadUnitAudio()
    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var lastTime: CFTimeInterval = 0
    @ObservationIgnored private var needleVelocity = 0.0
    @ObservationIgnored private var needle = 0.0
    @ObservationIgnored private var speedClock = 0.0
    @ObservationIgnored private var hintClock = 0.0
    @ObservationIgnored private var beltClock = 0.0
    @ObservationIgnored private var beltAge = 0.0
    @ObservationIgnored private var saveClock = 0.0
    @ObservationIgnored private var lastShiftCount = 0
    private static let dt = 0.0005

    init() {
        let saved = UserDefaults.standard.string(forKey: "car").flatMap(GameMode.init) ?? .classicV8
        mode = saved
        sim = Drivetrain(spec: .spec(saved.car))
        if saved == .ghibliFullScreen { boardCluster() }
        if saved == .ghibliTouchscreen { boardHeadUnit() }
        sound.use(.voice(saved.car))
        #if DEBUG
        // Lets test runs begin with a warm engine: launch with `-warm`.
        if CommandLine.arguments.contains("-warm") { sim.engine.setTemperature(88) }
        #endif
    }

    // MARK: Controls

    /// Parks the current car with the engine off and gets into another one.
    func choose(_ m: GameMode) {
        guard m != mode else { return }
        haptics.click()
        saveCluster()
        leaveHeadUnit()
        parkedTemp[mode] = sim.engine.coolantTemp
        mode = m
        UserDefaults.standard.set(m.rawValue, forKey: "car")
        sim = Drivetrain(spec: .spec(m.car))
        cluster = nil
        sound.parameters.exhaust.store(0, ordering: .relaxed)
        sound.parameters.horn.store(false, ordering: .relaxed)
        if m == .ghibliFullScreen { boardCluster() }
        if m == .ghibliTouchscreen { sound.pause(); haptics.stop(); boardHeadUnit(); speakers.start() }
        if let t = parkedTemp[m] { sim.engine.setTemperature(t) }
        setBeltReminder(false)
        sound.use(.voice(m.car))
        (needle, needleVelocity, needleRPM, speedKmh, lastShiftCount) = (0, 0, 0, 0, 0)
        (gear, inDrive, engineState, hint) = (1, false, .off, nil)
        needleTemp = sim.engine.coolantTemp
        UIApplication.shared.isIdleTimerDisabled = m == .ghibliTouchscreen
        Orientation.apply(m)
    }

    // MARK: Touchscreen in the dashboard

    private func boardHeadUnit() {
        let saved = UserDefaults.standard.data(forKey: "headUnit").flatMap { try? JSONDecoder().decode(HeadUnitMemory.self, from: $0) }
        // Speaks German to Germans, English to everybody else, until told otherwise.
        let unit = HeadUnit(memory: saved ?? HeadUnitMemory(german: Locale.preferredLanguages.first?.hasPrefix("de") == true))
        unit.boot()
        headUnit = unit
    }
    private func saveHeadUnit() {
        guard let headUnit, let data = try? JSONEncoder().encode(headUnit.remember()) else { return }
        UserDefaults.standard.set(data, forKey: "headUnit")
    }
    private func leaveHeadUnit() {
        guard headUnit != nil else { return }
        saveHeadUnit()
        speakers.stop()
        headUnit = nil
    }
    /// The click of a real key or knob beside the screen.
    func feel() { haptics.click() }

    // MARK: Full-screen Ghibli

    private func boardCluster() {
        let saved = UserDefaults.standard.data(forKey: "cluster").flatMap { try? JSONDecoder().decode(ClusterMemory.self, from: $0) }
        let c = Cluster(memory: saved ?? ClusterMemory())
        sim = c.makeCar()
        cluster = c
    }

    private func saveCluster() {
        guard let cluster, let data = try? JSONEncoder().encode(cluster.memory) else { return }
        UserDefaults.standard.set(data, forKey: "cluster")
    }

    /// Any switch, button or lever of the full-screen cluster.
    func command(_ f: (Cluster, inout Drivetrain) -> Void) {
        guard let cluster else { return }
        sound.start()
        haptics.start()
        haptics.click()
        f(cluster, &sim)
    }

    func tapLamp(_ lamp: Lamp) {
        if lamp == .belt {
            if beltReminder { dismissBeltReminder() } else if cluster?.power == true { command { _, _ in }; setBeltReminder(true) }
        } else { command { $0.tap(lamp, &$1) } }
    }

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

    func dismissBeltReminder() {
        guard beltReminder else { return }
        haptics.click()
        setBeltReminder(false)
    }

    private func setBeltReminder(_ on: Bool) {
        beltReminder = on
        beltLamp = on
        (beltClock, beltAge) = (0, 0)
        sound.parameters.chiming.store(on, ordering: .relaxed)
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
        if headUnit != nil { speakers.start(); UIApplication.shared.isIdleTimerDisabled = true; return }
        if sim.engine.state != .off || sim.speed > 0.1 || cluster?.power == true || cluster?.hazard == true { sound.start(); haptics.start() }
    }

    func pause() {
        link?.invalidate()
        link = nil
        saveCluster()
        saveHeadUnit()
        if headUnit != nil { speakers.stop() }
        cluster?.horn(false)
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
        if let headUnit {                      // no engine to run here
            headUnit.step(frame)
            speakers.update(headUnit, frame)
            saveClock += frame
            if saveClock > 20 { saveClock = 0; saveHeadUnit() }
            return
        }
        let steps = max(1, Int((frame / Self.dt).rounded()))
        let dt = frame / Double(steps)

        var pedal = throttle, foot = brake
        for _ in 0..<steps {
            // A foot cannot teleport a pedal; the return spring is quick but not instant.
            pedal += (throttleInput - pedal).clamped(-7 * dt, 9 * dt)
            foot += (brakeInput - foot).clamped(-9 * dt, 8 * dt)
            if let cluster {
                let gas = cluster.throttle(pedal, sim), pads = cluster.brake(foot)
                sim.step(dt: dt, throttle: gas, brake: pads)
            } else {
                sim.step(dt: dt, throttle: pedal, brake: foot)
            }
            // Needle: a small mass on a damped spring, chasing the tach signal.
            needleVelocity += (((cluster?.tach(sim.rpm) ?? sim.rpm) - needle) * 900 - needleVelocity * 46) * dt
            needle += needleVelocity * dt
        }
        if pedal != throttle { throttle = pedal }
        if foot != brake { brake = foot }
        let shown = needle.clamped(0, cluster == nil ? sim.spec.engine.redline + 1250 : 8050)
        if abs(shown - needleRPM) > 0.5 { needleRPM = shown }

        if let cluster { runCluster(cluster, frame) }
        let e = sim.engine
        needleTemp += (e.coolantTemp - needleTemp) * min(1, frame / 0.6)
        if engineState != e.state {
            engineState = e.state
            // Only the Ghibli has one. Every engine start brings it back.
            if cluster == nil && e.state != .cranking { setBeltReminder(e.state == .running && mode == .ghibliSQ4) }
            UIApplication.shared.isIdleTimerDisabled = e.state != .off || cluster?.power == true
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
        if beltReminder {                      // the light follows the chime, or its own clock without sound
            let period = Double(Chime.period)
            beltClock = sound.chimeTime ?? (beltClock + frame).truncatingRemainder(dividingBy: period)
            beltAge += frame
            // Lit from the first moment, before the first stroke has reached the speaker.
            let lit = beltClock < Double(Chime.lit) || beltAge < 0.3
            if lit != beltLamp { beltLamp = lit }
        }
        if hintClock > 0 { hintClock -= frame; if hintClock <= 0 { hint = nil } }

        sound.parameters.update(from: sim)
        if let cluster { sendCues(cluster) }
        haptics.update(rpm: sim.rpm, load: min(1.3, e.manifoldPressure / Engine.ambientPressure), strength: sim.spec.engine.vibration, running: e.state != .off, dt: frame)
        if sim.transmission.shiftCount != lastShiftCount {
            lastShiftCount = sim.transmission.shiftCount
            haptics.shift(strength: 0.25 + 0.6 * throttle)
        }
    }

    private func runCluster(_ c: Cluster, _ frame: Double) {
        let wasOn = c.display
        c.step(frame, &sim, pedal: throttle, foot: brake)
        // The reminder starts with the driver's own start, not when Stop/Start wakes the engine.
        if c.beltDue && sim.engine.isRunning { c.beltDue = false; setBeltReminder(true) }
        if beltReminder && !c.power { setBeltReminder(false) }
        saveClock += frame
        if saveClock > 20 || (wasOn != c.display && c.display == .goodbye) { saveClock = 0; saveCluster() }
    }

    private func sendCues(_ c: Cluster) {
        let p = sound.parameters, q = c.cues
        p.exhaust.store(c.mode == .comfort ? 1 : c.mode == .sport ? 2 : 3, ordering: .relaxed)
        p.tick.store(q.tick, ordering: .relaxed)
        p.tock.store(q.tock, ordering: .relaxed)
        p.click.store(q.click, ordering: .relaxed)
        p.info.store(q.info, ordering: .relaxed)
        p.warn.store(q.warn, ordering: .relaxed)
        p.horn.store(q.horn, ordering: .relaxed)
    }
}
