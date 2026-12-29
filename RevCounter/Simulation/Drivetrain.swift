import Foundation

/// Engine → torque converter → gearbox → rear wheels → car.
///
/// Four bodies (crank, turbine shaft, driven wheels, car) are joined by friction
/// elements with limited torque. Those are solved together each step as impulse
/// constraints, so clutches genuinely slip, grab and stick.
struct Drivetrain {
    static let mass = 1680.0                   // kg
    static let wheelRadius = 0.325             // m
    static let turbineInertia = 0.07
    static let wheelInertia = 3.2
    static let dragArea = 0.70                 // Cd·A
    static let gravity = 9.81
    static let maxFrontBrake = 11_000.0        // N at full pedal
    static let maxRearBrake = 1_750.0          // N·m

    var engine = Engine()
    var transmission = Transmission()

    private(set) var engineOmega = 0.0
    private(set) var turbineOmega = 0.0
    private(set) var wheelOmega = 0.0
    private(set) var speed = 0.0               // m/s
    private(set) var acceleration = 0.0
    private(set) var tractionCut = 0.0
    private(set) var odometer = 0.0            // m

    var rpm: Double { engineOmega * 60 / (2 * .pi) }
    /// What the speedometer reads: gearbox output, so wheelspin shows up too.
    var indicatedSpeed: Double { max(0, wheelOmega * Self.wheelRadius) }
    var wheelSlip: Double { wheelOmega * Self.wheelRadius - speed }

    // Accumulated impulses, reused as the starting guess for the next step.
    private var iLock = 0.0, iOff = 0.0, iOn = 0.0, iTyre = 0.0

    mutating func step(dt: Double, throttle: Double, brake: Double) {
        let inDrive = transmission.selector == .drive
        // MARK: engine
        let reduction = max(transmission.torqueReduction, tractionCut)
        let e = engine.step(dt: dt, omega: engineOmega, pedal: throttle, inDrive: inDrive,
                            torqueReduction: reduction, blip: transmission.blip, roadSpeed: speed)
        transmission.step(dt: dt, engineOmega: engineOmega, turbineOmega: turbineOmega, wheelOmega: wheelOmega,
                          engineTorque: e.drive - e.friction, pedal: throttle, brake: brake,
                          engineRunning: engine.isRunning, rpmLimit: engine.revLimit,
                          coolantTemp: engine.coolantTemp)

        // MARK: hydrodynamic converter
        let (pump, turbine) = Self.converter(engineOmega, turbineOmega)

        // MARK: free motion
        let Je = Engine.inertia, Jt = Self.turbineInertia, Jw = Self.wheelInertia, m = Self.mass
        var we = engineOmega + (e.drive - pump) / Je * dt
        var wt = turbineOmega + (turbine - 0.012 * turbineOmega) / Jt * dt
        var ww = wheelOmega
        let v0 = speed
        var v = speed - 0.5 * 1.2 * Self.dragArea * speed * abs(speed) / m * dt

        // MARK: friction elements
        let g1 = Transmission.overall(transmission.previousGear)
        let g2 = Transmission.overall(transmission.gear)
        let R = Self.wheelRadius
        let capLock = transmission.lockup * dt
        let capOff = transmission.offgoing * dt
        let capOn = transmission.oncoming * dt
        let capFriction = e.friction * dt
        // Rear axle load rises as the car squats; a spinning tyre grips a bit less.
        let rearLoad = m * Self.gravity * 0.50 + m * acceleration.clamped(-9, 9) * 0.20
        let slip = abs(wheelSlip)
        let mu = 1.0 - 0.18 * smoothstep(0.4, 3.0, slip)
        let capTyre = max(0, rearLoad) * mu * dt
        let abs1 = brake * brake * 0.35 + brake * 0.65
        // At rest the pads bite harder (static friction), enough to hold against the converter.
        let hold = 1 + 1.3 * (1 - smoothstep(0.3, 1.5, speed))
        let capRear = abs1 * Self.maxRearBrake * hold * dt + 6 * dt
        let capBody = (min(abs1 * Self.maxFrontBrake, m * Self.gravity * 0.68) + 0.012 * m * Self.gravity) * dt

        let kLock = 1 / (1 / Je + 1 / Jt)
        let kOff = 1 / (1 / Jt + g1 * g1 / Jw)
        let kOn = 1 / (1 / Jt + g2 * g2 / Jw)
        let kTyre = 1 / (R * R / Jw + 1 / m)
        var iFriction = 0.0, iRear = 0.0, iBody = 0.0

        iLock = iLock.clamped(-capLock, capLock)
        iOff = iOff.clamped(-capOff, capOff)
        iOn = iOn.clamped(-capOn, capOn)
        iTyre = iTyre.clamped(-capTyre, capTyre)
        we -= iLock / Je
        wt += (iLock - iOff - iOn) / Jt
        ww += (iOff * g1 + iOn * g2 - iTyre * R) / Jw
        v += iTyre / m

        for _ in 0..<10 {
            var n = (iFriction + we * Je).clamped(-capFriction, capFriction)
            we -= (n - iFriction) / Je
            iFriction = n

            if capLock > 0 {
                n = (iLock + (we - wt) * kLock).clamped(-capLock, capLock)
                we -= (n - iLock) / Je
                wt += (n - iLock) / Jt
                iLock = n
            }
            if capOff > 0 {
                n = (iOff + (wt - g1 * ww) * kOff).clamped(-capOff, capOff)
                wt -= (n - iOff) / Jt
                ww += (n - iOff) * g1 / Jw
                iOff = n
            }
            if capOn > 0 {
                n = (iOn + (wt - g2 * ww) * kOn).clamped(-capOn, capOn)
                wt -= (n - iOn) / Jt
                ww += (n - iOn) * g2 / Jw
                iOn = n
            }
            n = (iRear + ww * Jw).clamped(-capRear, capRear)
            ww -= (n - iRear) / Jw
            iRear = n

            n = (iTyre + (ww * R - v) * kTyre).clamped(-capTyre, capTyre)
            ww -= (n - iTyre) * R / Jw
            v += (n - iTyre) / m
            iTyre = n

            n = (iBody + v * m).clamped(-capBody, capBody)
            v -= (n - iBody) / m
            iBody = n
        }

        engineOmega = max(0, we)
        turbineOmega = wt
        wheelOmega = ww
        speed = abs(v) < 1e-5 ? 0 : v
        acceleration += ((v - v0) / dt - acceleration) * min(1, dt / 0.08)
        odometer += speed * dt

        // Traction control: allows a chirp, then trims torque.
        let excess = wheelSlip - max(1.0, 0.10 * speed)
        if excess > 0 { tractionCut = min(0.9, tractionCut + min(excess, 2.5) * 3 * dt) }
        else { tractionCut = max(0, tractionCut - 1.2 * dt) }
    }

    /// Torque on the pump (loads the engine) and on the turbine (drives the gearbox).
    static func converter(_ we: Double, _ wt: Double) -> (pump: Double, turbine: Double) {
        let capacity = 0.0074                  // N·m·s², roughly a 2200 rpm stall
        if we >= wt {
            guard we > 1 else { return (0, 0) }
            let sr = max(0, wt / we)
            let shape = Engine.interpolate(sr, [(0, 1.0), (0.5, 0.98), (0.75, 0.88), (0.88, 0.62), (0.96, 0.26), (1, 0)])
            let ratio = max(1, 1.95 - 0.95 * sr / 0.87)
            let pump = capacity * we * we * shape
            return (pump, pump * ratio)
        }
        // Overrun: the wheels drive the engine through the fluid.
        let sr = max(0, we / wt)
        let shape = Engine.interpolate(sr, [(0, 0.55), (0.7, 0.5), (0.9, 0.3), (1, 0)])
        let t = capacity * wt * wt * shape
        return (-t, -t)
    }
}
