import Foundation
import Synchronization

/// Values handed from the simulation (main thread) to the audio thread without locks.
final class SoundParameters: Sendable {
    let rpm = Atomic<UInt32>(0)
    let load = Atomic<UInt32>(0)
    let throttle = Atomic<UInt32>(0)
    let sparkCut = Atomic<UInt32>(0)
    let warmth = Atomic<UInt32>(0)
    let speed = Atomic<UInt32>(0)
    let burning = Atomic<Bool>(false)
    let cranking = Atomic<Bool>(false)

    static func set(_ a: borrowing Atomic<UInt32>, _ v: Double) { a.store(Float(v).bitPattern, ordering: .relaxed) }
    static func get(_ a: borrowing Atomic<UInt32>) -> Float { Float(bitPattern: a.load(ordering: .relaxed)) }

    func update(from d: Drivetrain) {
        Self.set(rpm, d.rpm)
        Self.set(load, d.engine.manifoldPressure / Engine.ambientPressure)
        Self.set(throttle, d.engine.throttlePlate)
        Self.set(sparkCut, d.engine.sparkCut)
        Self.set(warmth, d.engine.warmth)
        Self.set(speed, d.speed)
        burning.store(d.engine.isRunning && !d.engine.fuelCut, ordering: .relaxed)
        cranking.store(d.engine.state == .cranking, ordering: .relaxed)
    }
}

/// Real-time synthesis of a classic cross-plane V8.
///
/// Every combustion is its own exhaust pulse. The firing order 1-5-4-8-6-3-7-2 sends
/// pulses to the two exhaust banks at uneven intervals (R L R L L R L R), and that
/// unevenness, heard through two slightly different pipes, is the V8 burble.
final class V8Synth {
    private let sr: Float
    private let p: SoundParameters

    // Bank for each firing position: cylinders 1-4 right (0), 5-8 left (1).
    private let bankOfEvent: [Int] = [0, 1, 0, 1, 1, 0, 1, 0]
    // Header length differences, seconds.
    private let headerDelay: [Float] = [0.0009, 0.0004, 0.0016, 0.0011, 0.0021, 0.0006, 0.0014, 0.0019]
    // Fixed cylinder-to-cylinder differences: no two are quite alike.
    private let cylinderGain: [Float] = [1.0, 0.93, 1.06, 0.97, 1.08, 0.91, 1.02, 0.95]

    private struct Pulse { var age: Float = 1; var gain: Float = 0; var noise: Float = 0; var fall: Float = 0.003 }
    private var pulses = [Pulse](repeating: Pulse(), count: 8)

    private var phase: Float = 0               // 0…8 firing events per two crank turns
    private var nextEvent = 0
    private var rpm: Float = 0, load: Float = 0, throttle: Float = 0, volume: Float = 0
    private var seed: UInt32 = 0x1234_5678

    private var pipeR: Waveguide, pipeL: Waveguide, tailR: Waveguide, tailL: Waveguide
    private var mufflerR = OnePole(), mufflerL = OnePole(), mufflerR2 = OnePole(), mufflerL2 = OnePole()
    private var hiss = OnePole(), hiss2 = OnePole()
    private var boom: Resonator, chest: Resonator, bark: Resonator
    private var induction: Resonator, airbox: Resonator
    private var intakePulse: Float = 0
    private var tick: Float = 0, tickLow = OnePole(), tickHigh = OnePole()
    private var dcR: Float = 0, dcL: Float = 0
    private var starterPhase: Float = 0, starterLevel: Float = 0, starterLow = OnePole()
    private var windLow = OnePole(), windLow2 = OnePole()
    private var popLevel: Float = 0
    private var heat: Float = 0                // unburnt mixture collecting in the exhaust
    private var room: Waveguide
    private var shelf = OnePole()

    init(sampleRate: Double, parameters: SoundParameters) {
        sr = Float(sampleRate)
        p = parameters
        pipeR = Waveguide(seconds: 0.0104, reflection: -0.62, damping: 0.42, sr: sr)
        pipeL = Waveguide(seconds: 0.0117, reflection: -0.60, damping: 0.45, sr: sr)
        tailR = Waveguide(seconds: 0.0043, reflection: -0.42, damping: 0.35, sr: sr)
        tailL = Waveguide(seconds: 0.0049, reflection: -0.42, damping: 0.35, sr: sr)
        room = Waveguide(seconds: 0.0231, reflection: 0.22, damping: 0.6, sr: sr)
        boom = Resonator(frequency: 92, q: 1.6, sr: sr)
        chest = Resonator(frequency: 215, q: 1.5, sr: sr)
        bark = Resonator(frequency: 640, q: 1.1, sr: sr)
        induction = Resonator(frequency: 165, q: 2.2, sr: sr)
        airbox = Resonator(frequency: 410, q: 1.8, sr: sr)
    }

    @inline(__always) private func random() -> Float {        // -1…1
        seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5
        return Float(Int32(bitPattern: seed)) * 4.656_613e-10
    }

    func render(frames: Int, left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>) {
        let tRPM = SoundParameters.get(p.rpm), tLoad = SoundParameters.get(p.load)
        let tThrottle = SoundParameters.get(p.throttle)
        let cut = SoundParameters.get(p.sparkCut), warmth = SoundParameters.get(p.warmth)
        let speed = SoundParameters.get(p.speed)
        let burning = p.burning.load(ordering: .relaxed), cranking = p.cranking.load(ordering: .relaxed)
        let cold = 1 - warmth
        let smooth = 1 - exp(-1 / (0.012 * sr))

        // Slower-moving coefficients, once per block.
        let revs = min(1, max(0, rpm / 6000))
        let open = min(1, 0.15 + 0.60 * load * load + 0.45 * revs)
        let cutoff = 900 + 4600 * open
        let m = 1 - exp(-2 * Float.pi * cutoff / sr)
        let tickLP = 1 - exp(-2 * Float.pi * 5200 / sr), tickHP = 1 - exp(-2 * Float.pi * 1900 / sr)
        let hissLP = 1 - exp(-2 * Float.pi * (900 + 2600 * revs) / sr)
        let windLP = 1 - exp(-2 * Float.pi * (180 + 9 * speed) / sr)
        let starterLP = 1 - exp(-2 * Float.pi * 2400 / sr)
        let shelfLP = 1 - exp(-2 * Float.pi * 520 / sr)
        let shelfGain = 1.7 + 1.1 * load
        let windGain = min(0.16, speed * speed * 0.000045)

        for i in 0..<frames {
            rpm += (tRPM - rpm) * smooth
            load += (tLoad - load) * smooth
            throttle += (tThrottle - throttle) * smooth

            // Crank speed ripples with every compression, hugely so at cranking speed.
            let ripple = min(0.30, 13_000 / max(1, rpm * rpm)) * sin(2 * .pi * phase)
            phase += rpm / 15 / sr * (1 + ripple)

            // MARK: firing events
            if phase >= Float(nextEvent + 1) || (nextEvent == 7 && phase >= 8) {
                nextEvent = (nextEvent + 1) & 7
                if phase >= 8 { phase -= 8 }
                let k = nextEvent
                let period = 15 / max(120, rpm)                       // seconds between firings
                var pulse = Pulse()
                pulse.age = -headerDelay[k]
                pulse.fall = 0.0009 + 0.115 * min(period, 0.022)
                let fires = burning && (random() * 0.5 + 0.5) >= cut
                if fires {
                    let spread = 0.05 + 0.10 * cold * (1 - revs) + 0.05 * (1 - load)
                    pulse.gain = (0.20 + 0.95 * load) * cylinderGain[k] * (1 + spread * random())
                    pulse.noise = 0.22 + 0.38 * load
                    if burning { heat = max(0, heat - 0.05) }
                } else {
                    pulse.gain = rpm > 20 ? 0.05 + 0.05 * load : 0    // just pumping air
                    pulse.noise = 0.25
                    heat = min(1, heat + (cut > 0.05 ? 0.22 : 0.045))
                    // Overrun crackle and limiter pops from mixture lighting in the pipe.
                    let odds: Float = cut > 0.05 ? 0.30 : 0.10
                    if rpm > 1700 && heat > 0.25 && random() * 0.5 + 0.5 < odds * revs * 1.6 {
                        pulse.gain = 0.45 + 0.55 * abs(random())
                        pulse.noise = 0.9
                        pulse.fall = 0.0016
                        heat *= 0.55
                    }
                }
                pulses[k] = pulse
                intakePulse = (0.06 + 0.94 * throttle.squareRoot()) * load
                tick = 0.7 + 0.3 * abs(random())
            }

            // MARK: exhaust pulses into their bank
            var bankR: Float = 0, bankL: Float = 0
            for k in 0..<8 where pulses[k].gain > 0 {
                pulses[k].age += 1 / sr
                let t = pulses[k].age
                if t < 0 { continue }
                let fall = pulses[k].fall
                if t > fall * 9 { pulses[k].gain = 0; continue }
                let env = (1 - exp(-t / 0.00022)) * exp(-t / fall)
                // Valve opens with a sharp report, followed by a slower push of gas.
                let push = t / fall * exp(-t / fall) * 0.35
                let s = pulses[k].gain * (env + push + env * pulses[k].noise * random())
                if bankOfEvent[k] == 0 { bankR += s } else { bankL += s }
            }

            // MARK: pipes and mufflers
            dcR += (bankR - dcR) * 0.0016
            dcL += (bankL - dcL) * 0.0016
            let r0 = pipeR.process(bankR - dcR), l0 = pipeL.process(bankL - dcL)
            // Crossover pipe lets the banks bleed into each other.
            let r1 = mufflerR2.low(mufflerR.low(r0 + 0.22 * l0, m), m)
            let l1 = mufflerL2.low(mufflerL.low(l0 + 0.22 * r0, m), m)
            let r2 = tailR.process(r1), l2 = tailL.process(l1)
            // Slightly lopsided mix keeps the uneven beat even on a mono speaker.
            let gas = r2 + 0.62 * l2
            // An open pipe end radiates treble better than bass.
            let exhaust = gas + shelfGain * (gas - shelf.low(gas, shelfLP))

            // MARK: body resonances, induction, valvetrain
            var tone = exhaust * 0.75 + boom.process(exhaust) * 0.55 + chest.process(exhaust) * 0.60
            tone += bark.process(exhaust) * (0.25 + 0.75 * load * revs)
            intakePulse *= 1 - 700 / sr
            let breath = intakePulse * (1 + 0.5 * random())
            let intake = induction.process(breath) * 0.55 + airbox.process(breath) * 0.45 * (0.3 + throttle)
            let n = random()
            let flow = hiss2.low(hiss.low(n, hissLP), hissLP) * load * revs * (0.10 + 0.30 * throttle)
            tick *= 1 - 900 / sr
            let clatter = tickLow.low(n * tick, tickLP)
            let mech = (clatter - tickHigh.low(clatter, tickHP)) * (0.030 + 0.030 * cold) * min(1, rpm / 500)

            // MARK: starter motor
            starterLevel += ((cranking ? 1 : 0) - starterLevel) * (cranking ? 0.0012 : 0.0006)
            var starter: Float = 0
            if starterLevel > 0.001 {
                starterPhase += (90 + rpm * 2.05 * (1 + ripple * 0.8)) / sr
                if starterPhase >= 1 { starterPhase -= 1 }
                let saw = 2 * starterPhase - 1
                let gear = sin(2 * .pi * starterPhase * 3) * 0.35
                starter = starterLow.low((saw * 0.6 + gear + n * 0.35) * (1 - ripple * 1.4), starterLP) * starterLevel * 0.20
            }

            // MARK: wind and tyres
            let wind = windLow2.low(windLow.low(random(), windLP), windLP) * windGain * 6

            volume += ((rpm > 15 || cranking || speed > 1 ? 1 : 0) - volume) * 0.0008
            // Gentle overdrive: adds the harmonics a phone speaker needs to suggest bass.
            let level = 0.62 + 0.25 * load
            let dry = (tone * level + intake * 0.8 + flow) * 0.80
            let driven = dry * 1.5 / (1 + abs(dry * 1.5) * 0.75)
            let ambience = room.process(driven) - driven
            let centre = driven + mech + starter + wind
            let side = (r2 - l2) * 0.10 + ambience * 0.5
            left[i] = limit((centre + side) * volume)
            right[i] = limit((centre - side) * volume)
        }
    }

    @inline(__always) private func limit(_ x: Float) -> Float {
        let y = x * 0.80
        return y / (1 + abs(y) * abs(y) * abs(y)).squareRoot().squareRoot() * 0.92
    }
}

// MARK: - Building blocks

private struct OnePole {
    var z: Float = 0
    @inline(__always) mutating func low(_ x: Float, _ a: Float) -> Float { z += (x - z) * a; return z }
}

/// A pipe: sound runs to the open end and comes back inverted, losing some treble.
private struct Waveguide {
    private var buffer: [Float]
    private var i = 0
    private var z: Float = 0
    private let reflection: Float, damping: Float
    init(seconds: Float, reflection: Float, damping: Float, sr: Float) {
        buffer = [Float](repeating: 0, count: max(1, Int(seconds * sr)))
        self.reflection = reflection
        self.damping = damping
    }
    @inline(__always) mutating func process(_ x: Float) -> Float {
        z += (buffer[i] - z) * (1 - damping)
        let y = x + reflection * z
        buffer[i] = y
        i += 1
        if i == buffer.count { i = 0 }
        return y
    }
}

/// Band-pass biquad, unity gain at its centre.
private struct Resonator {
    private let b0: Float, a1: Float, a2: Float
    private var x1: Float = 0, x2: Float = 0, y1: Float = 0, y2: Float = 0
    init(frequency: Float, q: Float, sr: Float) {
        let w = 2 * Float.pi * frequency / sr, alpha = sin(w) / (2 * q), a0 = 1 + alpha
        b0 = alpha / a0
        a1 = -2 * cos(w) / a0
        a2 = (1 - alpha) / a0
    }
    @inline(__always) mutating func process(_ x: Float) -> Float {
        let y = b0 * (x - x2) - a1 * y1 - a2 * y2
        x2 = x1; x1 = x; y2 = y1; y1 = y
        return y
    }
}
