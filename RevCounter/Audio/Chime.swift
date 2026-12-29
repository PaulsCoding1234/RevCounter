import Foundation
import Synchronization

/// The seatbelt chime: two pure tones struck together that fade like a bell. Pitch, rhythm
/// and decay were measured from a recording of the car; the sound itself is synthesized.
final class Chime {
    static let period: Float = 1.20            // seconds from one stroke to the next
    static let lit: Float = 0.66               // the warning light goes out as the tone dies away
    private static let length: Float = 0.90
    private static let tones: [(hz: Float, level: Float)] = [(1166.4, 0.115), (2347.7, 0.051)]

    private let sr: Float
    private let p: SoundParameters
    private var time: Float = 0
    private var phase: (Float, Float) = (0, 0)
    private var level: Float = 0

    init(sampleRate: Double, parameters: SoundParameters) {
        sr = Float(sampleRate)
        p = parameters
    }

    /// Adds the chime to what is already in the buffers.
    func render(frames: Int, left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>) {
        let on = p.chiming.load(ordering: .relaxed)
        guard on || level > 0.0001 else {
            time = 0
            return
        }
        SoundParameters.set(p.chimeTime, Double(time))
        let target: Float = on ? 1 : 0, smooth = 1 - exp(-1 / (0.012 * sr))   // no click when silenced
        for i in 0..<frames {
            level += (target - level) * smooth
            if time < Self.length + 0.01 {
                // Full at once, then an ever faster fade, cut short just before the next stroke.
                let attack = min(1, time / 0.006), cut = min(1, max(0, (Self.length + 0.01 - time) / 0.01))
                let envelope = attack * cut * exp(-3.7 * pow(time, 1.9)) * level
                let s = envelope * (Self.tones[0].level * sin(2 * .pi * phase.0) + Self.tones[1].level * sin(2 * .pi * phase.1))
                left[i] += s
                right[i] += s
                phase.0 += Self.tones[0].hz / sr
                phase.1 += Self.tones[1].hz / sr
                if phase.0 >= 1 { phase.0 -= 1 }
                if phase.1 >= 1 { phase.1 -= 1 }
            }
            time += 1 / sr
            if time >= Self.period { time -= Self.period; phase = (0, 0) }
        }
        if !on && level <= 0.0001 { level = 0; phase = (0, 0) }
    }
}
