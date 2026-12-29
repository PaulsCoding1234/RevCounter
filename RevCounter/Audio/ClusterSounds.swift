import Foundation
import Synchronization

/// Small sounds of the full-screen cluster: signal relay, buttons, warning tones and horn.
/// Watches the counters in `SoundParameters`; silent, and free, until one of them moves.
final class ClusterSounds {
    private let sr: Float
    private let p: SoundParameters
    private var seen: (tick: UInt32, tock: UInt32, click: UInt32, info: UInt32, warn: UInt32)
    private var seed: UInt32 = 0x9E37_79B9

    private struct Knock { var time: Float = 1; var pitch: Float = 0; var body: Float = 0; var level: Float = 0 }
    private var relay = Knock(), button = Knock()
    private var toneTime: Float = 9            // since the current stroke of a warning tone
    private var tonePhase: (Float, Float) = (0, 0)
    private var strokes = 0
    private var strokeGap: Float = 0.42
    private var hornLevel: Float = 0
    private var hornPhase: (Float, Float) = (0, 0)
    private var hornLow: Float = 0

    init(sampleRate: Double, parameters: SoundParameters) {
        sr = Float(sampleRate)
        p = parameters
        func now(_ a: borrowing Atomic<UInt32>) -> UInt32 { a.load(ordering: .relaxed) }
        seen = (now(p.tick), now(p.tock), now(p.click), now(p.info), now(p.warn))
    }

    private func random() -> Float {
        seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5
        return Float(Int32(bitPattern: seed)) * 4.656_613e-10
    }

    func render(frames: Int, left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>) {
        let tick = p.tick.load(ordering: .relaxed), tock = p.tock.load(ordering: .relaxed), click = p.click.load(ordering: .relaxed)
        let info = p.info.load(ordering: .relaxed), warn = p.warn.load(ordering: .relaxed), horn = p.horn.load(ordering: .relaxed)
        if tick != seen.tick { relay = Knock(time: 0, pitch: 2350, body: 620, level: 0.13) }
        if tock != seen.tock { relay = Knock(time: 0, pitch: 1780, body: 470, level: 0.11) }
        if click != seen.click { button = Knock(time: 0, pitch: 3100, body: 310, level: 0.06) }
        if info != seen.info { strokes = 1; toneTime = 0; tonePhase = (0, 0) }
        if warn != seen.warn { strokes = 3; toneTime = 0; tonePhase = (0, 0) }
        seen = (tick, tock, click, info, warn)
        guard relay.time < 0.08 || button.time < 0.08 || strokes > 0 || horn || hornLevel > 0.0005 else { return }

        let smooth = 1 - exp(-1 / (0.012 * sr))
        for i in 0..<frames {
            var s = knock(&relay) + knock(&button)
            if strokes > 0 {
                // Same family of bell as the seatbelt chime, a third higher and shorter.
                let last = strokes == 1
                let envelope = min(1, toneTime / 0.004) * exp(-(last ? 4.2 : 6.5) * toneTime)
                s += envelope * (0.12 * sin(2 * .pi * tonePhase.0) + 0.05 * sin(2 * .pi * tonePhase.1))
                tonePhase.0 = (tonePhase.0 + 1469 / sr).truncatingRemainder(dividingBy: 1)
                tonePhase.1 = (tonePhase.1 + 2938 / sr).truncatingRemainder(dividingBy: 1)
                toneTime += 1 / sr
                if toneTime > (last ? 1.6 : strokeGap) { strokes -= 1; toneTime = 0; tonePhase = (0, 0) }
            }
            hornLevel += ((horn ? 1 : 0) - hornLevel) * smooth
            if hornLevel > 0.0005 {
                hornPhase.0 = (hornPhase.0 + 415 / sr).truncatingRemainder(dividingBy: 1)
                hornPhase.1 = (hornPhase.1 + 499 / sr).truncatingRemainder(dividingBy: 1)
                let raw = tanh(3 * sin(2 * .pi * hornPhase.0)) + tanh(3 * sin(2 * .pi * hornPhase.1))
                hornLow += (raw - hornLow) * 0.35
                s += hornLow * hornLevel * 0.17
            }
            left[i] += s
            right[i] += s
        }
    }

    /// A dry click: a snap of noise and two short resonances.
    private func knock(_ k: inout Knock) -> Float {
        guard k.time < 0.08 else { return 0 }
        let t = k.time
        k.time += 1 / sr
        return k.level * (random() * 0.8 * exp(-t / 0.0008) + sin(2 * .pi * k.pitch * t) * exp(-t / 0.0035)
            + 0.8 * sin(2 * .pi * k.body * t) * exp(-t / 0.011))
    }
}
