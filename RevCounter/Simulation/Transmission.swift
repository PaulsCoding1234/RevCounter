import Foundation

/// Control unit for an 8-speed torque-converter automatic: decides when to shift and
/// how hard each clutch is squeezed. The clutches themselves are solved in `Drivetrain`.
struct Transmission {
    enum Selector { case neutral, drive }

    static let ratios = [4.714, 3.143, 2.106, 1.667, 1.285, 1.000, 0.839, 0.667]
    static let finalDrive = 2.65
    static let fullCapacity = 1150.0           // N·m at the input shaft

    private(set) var selector: Selector = .neutral
    private(set) var gear = 1                  // gear engaged, or being engaged
    private(set) var previousGear = 1          // gear being released during a shift
    private(set) var isShifting = false
    private(set) var oncoming = 0.0            // clutch torque capacities, N·m
    private(set) var offgoing = 0.0
    private(set) var lockup = 0.0
    private(set) var torqueReduction = 0.0
    private(set) var blip = 0.0
    private(set) var shiftCount = 0            // lets the UI trigger a haptic per shift

    private var engageTime = 0.0
    private var shiftTime = 0.0
    private var sinceShift = 10.0
    private var smoothPedal = 0.0
    private var holdGear = 0.0                 // "fast-off": no upshift after lifting abruptly
    private var inputTorque = 0.0
    private var synced = false
    private var shiftSpan = 0.0                // rad/s the input shaft has to change by
    private var rawPedal = 0.0

    static func overall(_ gear: Int) -> Double { ratios[gear - 1] * finalDrive }

    mutating func select(_ s: Selector) {
        guard s != selector else { return }
        selector = s
        engageTime = 0
        isShifting = false
        torqueReduction = 0
        blip = 0
        offgoing = 0
        if s == .neutral { lockup = 0 }
    }

    // MARK: Shift map (input-shaft rpm against pedal)

    func upshiftRPM(_ pedal: Double, limit: Double) -> Double {
        let map = Engine.interpolate(pedal, [(0, 1650), (0.15, 1850), (0.35, 2500), (0.6, 3700), (0.85, 5200), (1, 5750)])
        return min(map, limit - 260)
    }

    func downshiftRPM(_ pedal: Double, limit: Double) -> Double {
        let map = Engine.interpolate(pedal, [(0, 960), (0.15, 1050), (0.35, 1300), (0.6, 1900), (0.85, 3000), (1, 3700)])
        return min(map, limit * 0.5)
    }

    mutating func step(dt: Double, engineOmega: Double, turbineOmega: Double, wheelOmega: Double,
                       engineTorque: Double, pedal: Double, brake: Double, engineRunning: Bool,
                       rpmLimit: Double, coolantTemp: Double) {
        let rpm = { (w: Double) in w * 60 / (2 * .pi) }
        inputTorque += (engineTorque - inputTorque) * min(1, dt / 0.05)
        // Kick-down reacts quickly, lifting is remembered for a moment.
        if smoothPedal - pedal > 0.25 { holdGear = 1.6 }
        holdGear = max(0, holdGear - dt)
        smoothPedal += (pedal - smoothPedal) * min(1, dt / (pedal > smoothPedal ? 0.10 : 0.45))
        sinceShift += dt
        rawPedal = pedal

        // Ignition off or stalled: no control pressure, so every clutch lets go.
        guard selector == .drive, engineRunning else {
            let release = exp(-dt / 0.05)
            oncoming *= release
            offgoing = 0
            lockup *= release
            engageTime = 0
            isShifting = false
            torqueReduction = 0
            blip = 0
            gear = bestGear(wheelRPM: rpm(wheelOmega), limit: rpmLimit)
            return
        }

        if engageTime < 1.1 {
            // N → D: the clutch fills, touches, then takes up the drive.
            engageTime += dt
            let t = ((engageTime - 0.30) / 0.75).clamped(0, 1)
            oncoming = Self.fullCapacity * t * t * t
            lockup = 0
            return
        }

        if isShifting {
            runShift(dt: dt, turbineOmega: turbineOmega, wheelOmega: wheelOmega, pedal: pedal)
        } else {
            oncoming = Self.fullCapacity
            offgoing = 0
            torqueReduction = max(0, torqueReduction - dt / 0.12)
            decide(wheelRPM: rpm(wheelOmega), brake: brake, limit: rpmLimit)
        }
        updateLockup(dt: dt, turbineRPM: rpm(turbineOmega), pedal: pedal, coolantTemp: coolantTemp)
    }

    private func bestGear(wheelRPM: Double, limit: Double) -> Int {
        for g in stride(from: 8, through: 2, by: -1) where wheelRPM * Self.overall(g) > 1250 { return g }
        return 1
    }

    private mutating func decide(wheelRPM: Double, brake: Double, limit: Double) {
        guard sinceShift > 0.35 else { return }
        let up = upshiftRPM(smoothPedal, limit: limit)
        let down = downshiftRPM(smoothPedal, limit: limit)
        let current = wheelRPM * Self.overall(gear)

        if gear < 8, current > up {
            let coasting = holdGear > 0 || brake > 0.05
            let mustShift = current > min(5700, limit - 260)
            let next = wheelRPM * Self.overall(gear + 1)
            if (!coasting && next > max(850, down * 1.04)) || mustShift {
                begin(gear + 1, wheelRPM: wheelRPM)
                return
            }
        }
        if gear > 1 {
            // First is only used from (near) standstill, so the car rolls out in second.
            let threshold = gear == 2 && smoothPedal < 0.3 ? 620 : (brake > 0.35 ? down * 1.25 : down)
            guard current < threshold else { return }
            // Let a kick-down finish registering, then drop straight to the right gear.
            if rawPedal - smoothPedal > 0.08 { return }
            var target = gear - 1
            // Kick-down may skip several gears at once.
            while target > 1, smoothPedal > 0.3,
                  wheelRPM * Self.overall(target) < down * 1.1,
                  wheelRPM * Self.overall(target - 1) < up * 0.88 { target -= 1 }
            if wheelRPM * Self.overall(target) < up * 0.97 || smoothPedal < 0.1 { begin(target, wheelRPM: wheelRPM) }
        }
    }

    private mutating func begin(_ target: Int, wheelRPM: Double) {
        shiftSpan = abs(Self.overall(target) - Self.overall(gear)) * wheelRPM * 2 * .pi / 60
        previousGear = gear
        gear = target
        isShifting = true
        synced = false
        shiftTime = 0
        sinceShift = 0
        shiftCount += 1
    }

    /// Clutch-to-clutch shift: torque hand-over, then the input shaft is pulled (up-shift)
    /// or allowed to rise (down-shift) to its new speed, then the clutch clamps fully.
    private mutating func runShift(dt: Double, turbineOmega: Double, wheelOmega: Double, pedal: Double) {
        shiftTime += dt
        let target = wheelOmega * Self.overall(gear)
        let gap = target - turbineOmega                      // > 0: shaft must speed up
        let load = max(25, abs(inputTorque))
        let firmness = 0.32 - 0.16 * smoothPedal             // seconds for the speed change
        if abs(gap) < 6 && shiftTime > 0.06 { synced = true }

        if synced {
            torqueReduction = max(0, torqueReduction - dt / 0.10)
            blip = 0
            offgoing = 0
            oncoming = min(Self.fullCapacity, oncoming + Self.fullCapacity * dt / 0.09)
            if oncoming >= Self.fullCapacity { isShifting = false; sinceShift = 0 }
        } else if gear > previousGear {
            let handover = (shiftTime / 0.11).clamped(0, 1)
            offgoing = load * 2 * (1 - handover)
            let inertia = (Engine.inertia + Drivetrain.turbineInertia) * shiftSpan / firmness
            let cut = 0.55 * smoothstep(0.15, 0.6, smoothPedal)
            torqueReduction = cut * handover
            oncoming = (load + inertia) * handover
        } else {
            offgoing = load * 0.45 * max(0, 1 - shiftTime / 0.15)
            if pedal > 0.08 && inputTorque > 20 {
                // Under power the engine flares to the new speed by itself.
                oncoming = 15
                torqueReduction = gap < 25 ? 0.4 : 0
            } else {
                // Coasting: rev-match with a small throttle blip.
                blip = gap > 12 ? (0.10 + gap * 0.0007).clamped(0, 0.32) : 0
                oncoming = 20 + 160 * (shiftTime / 0.5).clamped(0, 1)
            }
        }
        if shiftTime > 1.1 { synced = true }
    }

    private mutating func updateLockup(dt: Double, turbineRPM: Double, pedal: Double, coolantTemp: Double) {
        var goal = 0.0
        let minimum = gear == 1 ? 1900.0 : (lockup > 0 ? 1080.0 : 1280.0)
        // Left open while stone cold so the converter helps warm everything up.
        if turbineRPM > minimum && coolantTemp > 30 {
            goal = isShifting ? max(60, abs(inputTorque) * 1.05) : Self.fullCapacity * 0.6
        }
        // Stab the throttle at low revs and it opens for torque multiplication.
        if pedal > 0.75 && turbineRPM < 2100 { goal = 0 }
        let rate = Self.fullCapacity * dt / (goal > lockup ? 0.9 : 0.12)
        lockup += (goal - lockup).clamped(-rate, rate)
    }
}
