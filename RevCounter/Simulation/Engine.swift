import Foundation

/// A petrol engine as a mean-value model: air flows past the throttle plate into the
/// intake manifold, the cylinders pump it out again, and torque follows from the
/// trapped air. Turbochargers, where fitted, raise the pressure ahead of the throttle. The non-linear rev behaviour (quick snap up,
/// curved fall back to idle, engine braking) comes out of that rather than a script.
struct Engine {
    enum State { case off, cranking, running }

    // MARK: Constants
    static let ambientPressure = 101_325.0     // Pa
    static let gasConstant = 287.0
    static let intakeTemp = 305.0              // K
    static let fuelEnergy = 43.0e6             // J/kg
    static let ambientTemp = 18.0              // °C
    /// Warm-up runs faster than a real car (which needs 15+ minutes at idle).
    static let thermalTimeScale = 5.0

    static let coldLimit = 3000.0
    static let warmTemp = 80.0

    let spec: EngineSpec

    // MARK: State
    private(set) var state: State = .off
    private(set) var manifoldPressure = Engine.ambientPressure
    private(set) var coolantTemp = Engine.ambientTemp
    private(set) var oilTemp = Engine.ambientTemp
    private(set) var turboSpeed = 0.0          // 0…1 of full turbocharger speed
    private(set) var chargePressure = Engine.ambientPressure   // ahead of the throttle
    private(set) var idleIntegral = 0.0
    private(set) var dashpot = 0.0
    private(set) var throttlePlate = 0.0
    private(set) var sparkCut = 0.0            // 0…1 share of ignition events suppressed
    private(set) var fuelCut = false
    private(set) var timeRunning = 0.0
    private(set) var indicatedTorque = 0.0
    private(set) var frictionTorque = 0.0
    private var hardLimiterActive = false
    private var crankTime = 0.0
    private var roughness = 0.0
    private var settle = 0.0                    // 1 right after revs fall back, eases to 0
    private var fanOn = false
    private var airFlow = 0.0
    private var rng = SplitMix(seed: 0x5EED)

    init(spec: EngineSpec) { self.spec = spec }

    var isRunning: Bool { state == .running }
    /// kg/s
    var fuelRate: Double { isRunning && !fuelCut ? airFlow / spec.airFuelRatio * (1 - sparkCut) : 0 }

    /// 0 = stone cold, 1 = fully up to temperature.
    var warmth: Double { ((coolantTemp - 20) / (Self.warmTemp - 20)).clamped(0, 1) }

    /// Soft limiter while cold: 3000 rpm climbing to the engine's real redline.
    var revLimit: Double { Self.coldLimit + (spec.redline - Self.coldLimit) * warmth }

    mutating func start() {
        guard state == .off else { return }
        state = .cranking
        crankTime = 0
        timeRunning = 0
        idleIntegral = 0
    }

    mutating func stop() { state = .off }

    mutating func setTemperature(_ celsius: Double) {
        coolantTemp = celsius
        oilTemp = celsius
    }

    /// Target idle speed: fast idle when cold, plus a flare right after start.
    func idleTarget(inDrive: Bool) -> Double {
        let cold = Self.interpolate(coolantTemp, spec.idleByTemperature)
        let afterStart = (120 + 230 * (1 - warmth)) * exp(-timeRunning / 9)
        return cold + afterStart - (inDrive ? 40 + 200 * (1 - warmth) : 0)
    }

    /// Advances the air path and combustion. Returns the torque pushing the crank
    /// (combustion + starter − pumping); friction is returned separately because it is
    /// applied as a dry-friction constraint, so the engine can come to a clean stop.
    mutating func step(dt: Double, omega: Double, pedal: Double, inDrive: Bool,
                       torqueReduction: Double, blip: Double, roadSpeed: Double) -> (drive: Double, friction: Double) {
        let rpm = omega * 60 / (2 * .pi)
        let revsPerSecond = max(0, rpm / 60)

        // Throttle plate follows the pedal with a little linkage lag.
        throttlePlate += (max(pedal, blip) - throttlePlate) * min(1, dt / 0.035)

        // MARK: start-up
        if state == .cranking {
            crankTime += dt
            let needed = 0.55 + 0.75 * (1 - warmth)
            if crankTime > needed && rpm > 120 { state = .running }
        } else if state == .running {
            timeRunning += dt
            if rpm < 180 { state = .off }      // stalled
        }

        // MARK: idle air control
        let baseTarget = idleTarget(inDrive: inDrive)
        if rpm > baseTarget + 700 { settle = 1 } else { settle *= exp(-dt / 0.75) }
        // Follow-down: revs are caught a little high, then ease onto the idle speed.
        let target = baseTarget + 260 * settle
        let error = target - rpm
        let pedalClosed = throttlePlate < 0.015
        // While the rolling car holds the revs up there is nothing for the idle valve to learn.
        let carried = inDrive && roadSpeed > 2.4 && error < 0
        if state == .running && pedalClosed && !carried && rpm < target + 350 && timeRunning > 0.6 {
            idleIntegral = (idleIntegral + error * 3.2e-8 * dt * 2.2).clamped(-4e-5, 1.1e-4)
        }
        let coldAir = 5.2e-5 * (1 - warmth)
        let startFlare = 2.0e-5 * exp(-timeRunning / 1.2)
        var idleArea = 2.7e-5 + coldAir + startFlare + idleIntegral
        if inDrive { idleArea += 1.1e-5 }      // converter drag
        if pedalClosed { idleArea += (error * 6.0e-8).clamped(-1.5e-5, 5e-5) }
        // Dashpot: the plate is eased shut, so revs hang briefly before falling.
        dashpot = max(dashpot * exp(-dt / 0.38), min(throttlePlate * 2.4e-4, 6e-5))
        let area = spec.throttleAreaMax * pow(throttlePlate, spec.throttleExponent) + max(4e-6, idleArea + dashpot) * spec.idleScale

        // MARK: manifold filling
        updateTurbo(dt: dt, rpm: rpm)
        let pr = manifoldPressure / chargePressure
        let inflow = min(area, spec.throttleAreaMax * 1.02) * 342.5 * (chargePressure / Self.ambientPressure) * Self.flowFunction(pr)
        let ve = Self.interpolate(rpm, spec.volumetricEfficiency)
        let outflow = ve * manifoldPressure / (Self.gasConstant * Self.intakeTemp) * spec.displacement * revsPerSecond / 2
        manifoldPressure += Self.gasConstant * Self.intakeTemp / spec.manifoldVolume * (inflow - outflow) * dt
        manifoldPressure = manifoldPressure.clamped(12_000, chargePressure)
        airFlow = outflow

        // MARK: limiters
        updateLimiter(rpm: rpm)
        if state == .running && throttlePlate < 0.01 && blip == 0 && timeRunning > 3 {
            if rpm > baseTarget + 1000 { fuelCut = true }
            if rpm < baseTarget + 620 { fuelCut = false }
        } else {
            fuelCut = false
        }

        // MARK: combustion
        let load = manifoldPressure / Self.ambientPressure
        let burning = state == .running && !fuelCut
        // Rough, slowly wandering combustion, most noticeable at a cold idle.
        let wander = 0.030 + 0.035 * (1 - warmth)
        roughness += -roughness * dt / 0.12 + wander * sqrt(2 * dt / 0.12) * rng.gaussian()
        if burning {
            let airPerCycle = ve * manifoldPressure / (Self.gasConstant * Self.intakeTemp) * spec.displacement
            let partLoad = 0.60 + 0.40 * smoothstep(0.18, 0.62, load)
            let work = airPerCycle / spec.airFuelRatio * Self.fuelEnergy * spec.efficiency * partLoad
            let idleSpark = pedalClosed ? (1 + error * 0.0011).clamped(0.80, 1.16) : 1
            let roughTerm = 1 + roughness * (1.4 - load).clamped(0.4, 1.2)
            indicatedTorque = work / (4 * .pi) * idleSpark * roughTerm * (1 - sparkCut) * (1 - torqueReduction)
        } else {
            indicatedTorque = 0
        }

        // MARK: losses
        let toTorque = spec.displacement / (4 * .pi)
        let k = rpm / 1000
        let coldOil = 1 + 1.15 * pow(((80 - oilTemp) / 62).clamped(0, 1.3), 1.4)
        let fmep = (0.62 + 0.07 * k + 0.021 * k * k) * 1e5 * coldOil * spec.frictionScale
        frictionTorque = fmep * toTorque + 5
        let pumping = max(0, 1.04 * Self.ambientPressure - manifoldPressure) * toTorque * smoothstep(0, 350, rpm)

        // MARK: starter, working against compression
        var starter = 0.0
        if state == .cranking || (state == .running && timeRunning < 0.15 && rpm < 400) {
            starter = max(0, 330 * (1 - omega / 29))
        }

        updateTemperatures(dt: dt, outflow: outflow, burning: burning, omega: omega, roadSpeed: roadSpeed)
        return (indicatedTorque + starter - pumping, frictionTorque)
    }

    // MARK: - Helpers

    /// Exhaust flow spins the turbochargers up against their own inertia (that is the lag);
    /// the wastegates then hold just enough boost for the engine's rated torque.
    private mutating func updateTurbo(dt: Double, rpm: Double) {
        guard let turbo = spec.turbo else { return }
        let burning = state == .running && !fuelCut
        let goal = burning ? min(1, pow(airFlow / turbo.fullBoostFlow, 1.6)) : 0
        let lag = goal > turboSpeed ? 0.10 + 0.026 / (airFlow + 0.02) : 0.75
        turboSpeed += (goal - turboSpeed) * min(1, dt / lag)

        let airPerCycle = Self.interpolate(rpm, spec.volumetricEfficiency) * Self.ambientPressure
            / (Self.gasConstant * Self.intakeTemp) * spec.displacement
        let torquePerAtmosphere = airPerCycle / spec.airFuelRatio * Self.fuelEnergy * spec.efficiency / (4 * .pi)
        let needed = (Self.interpolate(rpm, turbo.torqueLimit) + frictionTorque) / torquePerAtmosphere
        let ratio = 1 + min(turboSpeed * (turbo.maxPressureRatio - 1), max(0.05, needed - 1))
        chargePressure += (ratio * Self.ambientPressure - chargePressure) * min(1, dt / 0.05)
    }

    private mutating func updateLimiter(rpm: Double) {
        guard state == .running else { sparkCut = 0; hardLimiterActive = false; return }
        let limit = revLimit
        // Soft: fades ignition out around the current limit instead of slamming shut.
        let coldness = 1 - smoothstep(0.90, 1.0, warmth)
        let soft = smoothstep(limit - 140, limit + 90, rpm) * coldness
        // Hard: classic bouncing cut at the redline.
        if rpm > spec.redline + 30 { hardLimiterActive = true }
        if rpm < spec.redline - 170 { hardLimiterActive = false }
        sparkCut = hardLimiterActive ? 1 : soft
    }

    private mutating func updateTemperatures(dt: Double, outflow: Double, burning: Bool, omega: Double, roadSpeed: Double) {
        let fuelPower = burning ? outflow / spec.airFuelRatio * Self.fuelEnergy * (1 - sparkCut) : 0
        let heat = 0.30 * fuelPower + 0.6 * frictionTorque * max(0, omega)
        let thermostat = smoothstep(82, 96, coolantTemp)
        if coolantTemp > 97 { fanOn = true } else if coolantTemp < 91 { fanOn = false }
        let radiator = 110 + spec.cooling * ( 2600 * min(1, abs(roadSpeed) / 32) + (fanOn && state == .running ? 1300 : 0))
        let loss = (22 + 0.8 * abs(roadSpeed) + thermostat * radiator) * (coolantTemp - Self.ambientTemp)
        let step = dt * Self.thermalTimeScale
        coolantTemp += (heat - loss) / spec.heatCapacity * step
        let load = manifoldPressure / Self.ambientPressure
        let oilGoal = state == .running ? coolantTemp + 14 * load * min(1, omega / 400) : coolantTemp
        oilTemp += (oilGoal - oilTemp) / 160 * step
    }

    /// Compressible flow through the throttle: choked below ~0.53 pressure ratio.
    static func flowFunction(_ pr: Double) -> Double {
        if pr <= 0.528 { return 1 }
        // Straight line for the last few percent, where the true curve has infinite slope.
        func psi(_ p: Double) -> Double { sqrt(max(0, 7 * (pow(p, 1.4286) - pow(p, 1.7143)))) / 0.6847 }
        if pr > 0.96 { return psi(0.96) * max(0, 1 - pr) / 0.04 }
        return psi(pr)
    }

    static func interpolate(_ x: Double, _ t: Curve) -> Double {
        if x <= t[0].0 { return t[0].1 }
        for i in 1..<t.count where x < t[i].0 {
            let f = (x - t[i - 1].0) / (t[i].0 - t[i - 1].0)
            return t[i - 1].1 + f * (t[i].1 - t[i - 1].1)
        }
        return t[t.count - 1].1
    }
}

// MARK: - Small maths helpers

func smoothstep(_ a: Double, _ b: Double, _ x: Double) -> Double {
    let t = ((x - a) / (b - a)).clamped(0, 1)
    return t * t * (3 - 2 * t)
}

extension Comparable {
    func clamped(_ lo: Self, _ hi: Self) -> Self { min(max(self, lo), hi) }
}

struct SplitMix {
    private var s: UInt64
    init(seed: UInt64) { s = seed }
    mutating func next() -> UInt64 {
        s &+= 0x9E3779B97F4A7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    /// 0..<1
    mutating func uniform() -> Double { Double(next() >> 11) * 0x1p-53 }
    /// Cheap approximately normal value (sum of uniforms).
    mutating func gaussian() -> Double {
        (uniform() + uniform() + uniform() + uniform() - 2) * 1.7320508
    }
}
