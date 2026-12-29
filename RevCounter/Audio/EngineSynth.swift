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
    let turbo = Atomic<UInt32>(0)
    let shiftCut = Atomic<UInt32>(0)
    let burning = Atomic<Bool>(false)
    let cranking = Atomic<Bool>(false)
    let exhaust = Atomic<UInt32>(0)            // 0 automatic, 1 comfort, 2 sport, 3 I.C.E.
    // Cluster sounds: each increase plays one.
    let tick = Atomic<UInt32>(0)
    let tock = Atomic<UInt32>(0)
    let click = Atomic<UInt32>(0)
    let info = Atomic<UInt32>(0)
    let warn = Atomic<UInt32>(0)
    let horn = Atomic<Bool>(false)
    let chiming = Atomic<Bool>(false)          // seatbelt reminder wanted
    let chimeTime = Atomic<UInt32>(0)          // seconds since the last stroke, written by the audio thread

    static func set(_ a: borrowing Atomic<UInt32>, _ v: Double) { a.store(Float(v).bitPattern, ordering: .relaxed) }
    static func get(_ a: borrowing Atomic<UInt32>) -> Float { Float(bitPattern: a.load(ordering: .relaxed)) }

    func update(from d: Drivetrain) {
        Self.set(rpm, d.rpm)
        Self.set(load, d.engine.manifoldPressure / Engine.ambientPressure)
        Self.set(throttle, d.engine.throttlePlate)
        Self.set(sparkCut, d.engine.sparkCut)
        Self.set(warmth, d.engine.warmth)
        Self.set(speed, d.speed)
        Self.set(turbo, d.engine.turboSpeed)
        Self.set(shiftCut, d.transmission.torqueReduction)
        burning.store(d.engine.isRunning && !d.engine.fuelCut, ordering: .relaxed)
        cranking.store(d.engine.state == .cranking, ordering: .relaxed)
    }
}

/// Real-time engine sound. Every combustion is its own exhaust pulse, sent through
/// the pipes, silencers and resonances described by an `EngineVoice`.
final class EngineSynth {
    private let sr: Float
    private let p: SoundParameters
    private let v: EngineVoice
    private let count: Int                     // firings per two crank turns
    private let divisor: Float                 // seconds between firings = divisor / rpm

    private struct Pulse { var age: Float = 1; var gain: Float = 0; var noise: Float = 0; var fall: Float = 0.003 }
    private var pulses = [Pulse](repeating: Pulse(), count: 8)     // up to 8 cylinders

    private var phase: Float = 0               // counts firings, wraps every two crank turns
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

    // Turbocharged engines only
    private var flap: Float = 1, flapsOpen = true, sinceStart: Float = 0
    private var rasp: Resonator
    private var shaft: Float = 0, whinePhase: Float = 0, dump: Float = 0, dumpPhase: Float = 0
    private var throttleSlow: Float = 0
    private var gain: Float = 1                // drive mode
    private var fire: Float = 0                // how much of the combustion note is let through
    private var whooshLow = OnePole(), whooshHigh = OnePole(), dumpLow = OnePole(), dumpHigh = OnePole()

    init(sampleRate: Double, parameters: SoundParameters, voice: EngineVoice) {
        sr = Float(sampleRate)
        p = parameters
        v = voice
        count = v.banks.count
        divisor = 120 / Float(count)
        pipeR = Waveguide(seconds: v.pipes.0, reflection: v.pipeReflection.0, damping: 0.42, sr: sr)
        pipeL = Waveguide(seconds: v.pipes.1, reflection: v.pipeReflection.1, damping: 0.45, sr: sr)
        tailR = Waveguide(seconds: v.tails.0, reflection: -0.42, damping: 0.35, sr: sr)
        tailL = Waveguide(seconds: v.tails.1, reflection: -0.42, damping: 0.35, sr: sr)
        room = Waveguide(seconds: 0.0231, reflection: 0.22, damping: 0.6, sr: sr)
        boom = Resonator(frequency: v.boom.0, q: v.boom.1, sr: sr)
        chest = Resonator(frequency: v.chest.0, q: v.chest.1, sr: sr)
        bark = Resonator(frequency: v.bark.0, q: v.bark.1, sr: sr)
        induction = Resonator(frequency: 165, q: 2.2, sr: sr)
        airbox = Resonator(frequency: 410, q: 1.8, sr: sr)
        rasp = Resonator(frequency: v.turbo?.rasp.0 ?? 1000, q: v.turbo?.rasp.1 ?? 1, sr: sr)
    }

    @inline(__always) private func random() -> Float {        // -1…1
        seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5
        return Float(Int32(bitPattern: seed)) * 4.656_613e-10
    }

    func render(frames: Int, left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>) {
        let tRPM = SoundParameters.get(p.rpm)
        var tLoad = SoundParameters.get(p.load)
        // Boost makes an engine louder, but far less than in proportion to the pressure.
        if v.turbo != nil { tLoad = tLoad < 1 ? tLoad * 0.8 : 0.8 + (tLoad - 1) * 0.3 }
        let tThrottle = SoundParameters.get(p.throttle)
        // Turbo cars drop ignition briefly on a hard up-shift: that is the dip between gears.
        let shiftCut = v.turbo == nil ? 0 : SoundParameters.get(p.shiftCut) * 0.75
        let cut = max(SoundParameters.get(p.sparkCut), shiftCut), warmth = SoundParameters.get(p.warmth)
        let speed = SoundParameters.get(p.speed)
        let burning = p.burning.load(ordering: .relaxed), cranking = p.cranking.load(ordering: .relaxed)
        let cold = 1 - warmth
        let smooth = 1 - exp(-1 / (0.012 * sr)), fade = 1 - exp(-1 / (0.045 * sr))
        let tFire: Float = burning ? 1 - 0.8 * min(1, cut) : 0

        let exhaust = p.exhaust.load(ordering: .relaxed)
        let tGain: Float = exhaust == 1 ? 0.66 : exhaust == 2 ? 1.22 : exhaust == 3 ? 0.58 : 1
        gain += (tGain - gain) * min(1, Float(frames) / sr / 0.25)

        // Exhaust flaps: shut for a quiet cruise, open with revs, a heavy foot or at start-up.
        if let turbo = v.turbo {
            sinceStart = burning || rpm > 400 ? sinceStart + Float(frames) / sr : 0
            switch exhaust {
            case 2: flapsOpen = true
            case 1, 3:                         // stay shut unless the driver really asks for it
                let limit: Float = exhaust == 1 ? 3600 : 5000
                if rpm > limit && tThrottle > 0.35 { flapsOpen = true }
                else if rpm < limit * 0.88 || tThrottle < 0.15 { flapsOpen = false }
            default:
                if rpm > turbo.flapRPM || tThrottle > 0.5 || sinceStart < 4 { flapsOpen = true }
                else if rpm < turbo.flapRPM * 0.88 && tThrottle < 0.35 { flapsOpen = false }
            }
            flap += ((flapsOpen ? 1 : 0) - flap) * min(1, Float(frames) / sr / 0.14)
        }

        // Slower-moving coefficients, once per block.
        let revs = min(1, max(0, rpm / 6000))
        let open = min(1, 0.15 + 0.60 * load * load + 0.45 * revs)
        let cutoff = (v.muffler.0 + v.muffler.1 * open) * (0.62 + 0.38 * flap) * (exhaust == 1 || exhaust == 3 ? 0.82 : 1)
        let m = 1 - exp(-2 * Float.pi * cutoff / sr)
        let tickLP = 1 - exp(-2 * Float.pi * 5200 / sr), tickHP = 1 - exp(-2 * Float.pi * 1900 / sr)
        let hissLP = 1 - exp(-2 * Float.pi * (900 + 2600 * revs) / sr)
        let windLP = 1 - exp(-2 * Float.pi * (180 + 9 * speed) / sr)
        let starterLP = 1 - exp(-2 * Float.pi * 2400 / sr)
        let shelfLP = 1 - exp(-2 * Float.pi * v.shelf.0 / sr)
        let shelfGain = v.shelf.1 + v.shelf.2 * load
        let tTurbo = SoundParameters.get(p.turbo)
        let whooshLP = 1 - exp(-2 * Float.pi * 4200 / sr), whooshHP = 1 - exp(-2 * Float.pi * 1300 / sr)
        let windGain = min(0.16, speed * speed * 0.000045)

        for i in 0..<frames {
            rpm += (tRPM - rpm) * smooth
            load += (tLoad - load) * smooth
            throttle += (tThrottle - throttle) * smooth
            fire += (tFire - fire) * fade

            // Crank speed ripples with every compression, hugely so at cranking speed.
            let ripple = min(0.30, 13_000 / max(1, rpm * rpm)) * sin(2 * .pi * phase)
            phase += rpm / divisor / sr * (1 + ripple)

            // MARK: firing events
            if phase >= Float(nextEvent + 1) || (nextEvent == count - 1 && phase >= Float(count)) {
                nextEvent = (nextEvent + 1) % count
                if phase >= Float(count) { phase -= Float(count) }
                let k = nextEvent
                let period = divisor / max(120, rpm)                       // seconds between firings
                var pulse = Pulse()
                pulse.age = -v.headerDelay[k]
                pulse.fall = v.pulseFall + v.pulseFallPeriod * min(period, 0.022)
                let spread = (0.05 + 0.10 * cold * (1 - revs) + 0.05 * (1 - load)) * v.roughness
                if v.smoothCut {
                    let fired = (0.20 + 0.95 * load) * v.cylinderGain[k], pumped = rpm > 20 ? 0.13 + 0.10 * load : 0
                    pulse.gain = (pumped + (fired - pumped) * fire) * (1 + spread * random())
                    pulse.noise = v.gasNoise.0 + v.gasNoise.1 * load
                } else if burning && (random() * 0.5 + 0.5) >= cut {
                    pulse.gain = (0.20 + 0.95 * load) * v.cylinderGain[k] * (1 + spread * random())
                    pulse.noise = v.gasNoise.0 + v.gasNoise.1 * load
                    if burning { heat = max(0, heat - 0.05) }
                } else {
                    pulse.gain = rpm > 20 ? 0.05 + 0.05 * load : 0    // just pumping air
                    pulse.noise = 0.25
                    heat = min(1, heat + (cut > 0.05 ? 0.22 : 0.045))
                    // Overrun crackle and limiter pops from mixture lighting in the pipe.
                    let odds: Float = cut > 0.05 ? 0.30 : v.popOdds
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
            for k in 0..<count where pulses[k].gain > 0 {
                pulses[k].age += 1 / sr
                let t = pulses[k].age
                if t < 0 { continue }
                let fall = pulses[k].fall
                if t > fall * 9 { pulses[k].gain = 0; continue }
                let env = (1 - exp(-t / v.pulseRise)) * exp(-t / fall)
                // Valve opens with a sharp report, followed by a slower push of gas.
                let push = t / fall * exp(-t / fall) * 0.35
                let s = pulses[k].gain * (env + push + env * pulses[k].noise * random())
                if v.banks[k] == 0 { bankR += s } else { bankL += s }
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
            let gas = r2 + v.secondBank * l2
            // An open pipe end radiates treble better than bass.
            let exhaust = gas + shelfGain * (gas - shelf.low(gas, shelfLP))

            // MARK: body resonances, induction, valvetrain
            var tone = exhaust * 0.75 + boom.process(exhaust) * 0.55 + chest.process(exhaust) * 0.60
            tone += bark.process(exhaust) * (v.barkBase + v.barkSpan * load * revs)
            if let turbo = v.turbo {
                tone += rasp.process(exhaust) * turbo.rasp.2 * flap * (0.15 + load * revs)
                tone *= 1.02 - 0.12 * flap
            }
            intakePulse *= 1 - 700 / sr
            let breath = intakePulse * (1 + 0.5 * random())
            let intake = induction.process(breath) * 0.55 + airbox.process(breath) * 0.45 * (0.3 + throttle)
            let n = random()
            let flow = hiss2.low(hiss.low(n, hissLP), hissLP) * load * revs * (0.10 + 0.30 * throttle) * v.flow
            tick *= 1 - 900 / sr
            let clatter = tickLow.low(n * tick, tickLP)
            let mech = (clatter - tickHigh.low(clatter, tickHP)) * (0.030 + 0.030 * cold) * v.mechanical * min(1, rpm / 500)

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

            // MARK: turbochargers
            var spool: Float = 0
            if let turbo = v.turbo {
                shaft += (0.10 + 0.90 * tTurbo.squareRoot() - shaft) * smooth
                whinePhase += (700 + 6200 * shaft) / sr
                if whinePhase >= 1 { whinePhase -= 1 }
                let whine = sin(2 * .pi * whinePhase) + 0.35 * sin(4 * .pi * whinePhase + 0.7)
                let air = whooshLow.low(n, whooshLP)
                spool = whine * turbo.whine * shaft * shaft * (0.4 + 0.6 * throttle)
                    + (air - whooshHigh.low(air, whooshHP)) * turbo.whoosh * tTurbo * (0.25 + 0.75 * throttle)
                // Lift off under boost and the recirculation valves let the charge go: "tsh-sh-sh".
                throttleSlow += (throttle - throttleSlow) * (5 / sr)
                if throttleSlow - throttle > 0.22 && tTurbo > 0.30 && dump < 0.02 && throttle < 0.12 {
                    dump = tTurbo
                    dumpPhase = 0
                    throttleSlow = throttle
                }
                if dump > 0.0005 {
                    dump *= 1 - 7.5 / sr
                    dumpPhase += 24 / sr
                    let gust = dumpLow.low(random(), whooshLP)
                    spool += (gust - dumpHigh.low(gust, whooshHP)) * dump * turbo.dump * (0.72 + 0.28 * cos(2 * .pi * dumpPhase))
                }
            }

            // MARK: wind and tyres
            let wind = windLow2.low(windLow.low(random(), windLP), windLP) * windGain * 6

            volume += ((rpm > 15 || cranking || speed > 1 ? 1 : 0) - volume) * 0.0008
            // Gentle overdrive: adds the harmonics a phone speaker needs to suggest bass.
            let level = 0.62 + 0.25 * load
            let dry = (tone * level + intake * 0.8 + flow) * 0.80
            let driven = dry * 1.5 / (1 + abs(dry * v.drive) * 0.75) * v.level * gain
            let ambience = room.process(driven) - driven
            let centre = driven + mech + starter + wind + spool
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
