import Foundation

/// Writes the unit's music: ten short original pieces, generated note by note and looping without a seam.
struct Composer {
    enum Style { case bulletin, electro, swing, rock, piano, slow }
    struct Piece { let style: Style, tempo: Double, key: Int, chords: [[Int]], seed: UInt64 }

    // Chords as semitones above the key.
    private static let minor = [[0, 3, 7, 10], [8, 12, 15, 19], [3, 7, 10, 14], [10, 14, 17, 20]]
    private static let major = [[0, 4, 7, 11], [9, 12, 16, 19], [5, 9, 12, 16], [7, 11, 14, 17]]
    private static let turnaround = [[2, 5, 9, 12], [7, 11, 14, 17], [0, 4, 7, 11], [9, 13, 16, 19]]
    static let pieces: [Piece] = [
        Piece(style: .bulletin, tempo: 118, key: 50, chords: minor, seed: 5), Piece(style: .electro, tempo: 112, key: 53, chords: major, seed: 11),
        Piece(style: .electro, tempo: 122, key: 45, chords: minor, seed: 23), Piece(style: .rock, tempo: 126, key: 52, chords: minor, seed: 31),
        Piece(style: .swing, tempo: 96, key: 48, chords: turnaround, seed: 44), Piece(style: .swing, tempo: 124, key: 53, chords: turnaround, seed: 57),
        Piece(style: .piano, tempo: 72, key: 50, chords: major, seed: 61), Piece(style: .electro, tempo: 100, key: 50, chords: minor, seed: 73),
        Piece(style: .rock, tempo: 138, key: 45, chords: major, seed: 88), Piece(style: .slow, tempo: 66, key: 55, chords: major, seed: 97),
    ]

    private var rng: SplitMix
    private let rate: Double
    private let count: Int
    private var left: [Float], right: [Float]

    /// Sixteen bars, stereo, at the given sample rate.
    static func render(_ index: Int, rate: Double) -> (left: [Float], right: [Float]) {
        let p = pieces[index % pieces.count]
        var c = Composer(rate: rate, count: Int(64 * 60 / p.tempo * rate), seed: p.seed)
        c.write(p)
        c.finish()
        return (c.left, c.right)
    }

    private init(rate: Double, count: Int, seed: UInt64) {
        (self.rate, self.count, rng) = (rate, count, SplitMix(seed: seed))
        left = Array(repeating: 0, count: count)
        right = left
    }

    // MARK: Score

    private mutating func write(_ p: Piece) {
        let beat = 60 / p.tempo, swing = p.style == .swing ? 0.66 : 0.5
        let scale = p.chords[0].contains(3) ? [0, 3, 5, 7, 10, 12, 15, 17] : [0, 2, 4, 7, 9, 12, 14, 16]
        // A two-bar phrase, repeated with small changes, is what makes it sound like a tune.
        var phrase: [(Double, Int, Double)] = [], step = 2 + Int(rng.uniform() * 3), t = 0.0
        while t < 7.5 {
            let d = [0.5, 0.5, 1, 1, 1.5, 2][Int(rng.uniform() * 6)]
            if rng.uniform() < 0.78 { phrase.append((t, step, d)) }
            step = max(0, min(scale.count - 1, step + [-2, -1, -1, 1, 1, 2][Int(rng.uniform() * 6)]))
            t += d
        }
        for bar in 0..<16 {
            let at = Double(bar) * 4 * beat, chord = p.chords[bar % 4], root = p.key + chord[0] - (chord[0] > 5 ? 12 : 0)
            func when(_ b: Double) -> Double { let whole = b.rounded(.down); return at + (whole + (b - whole == 0.5 ? swing : b - whole)) * beat }
            switch p.style {
            case .bulletin:
                for e in 0..<16 { pluck(p.key + 12 + chord[[0, 2, 1, 2][e % 4]] % 12, when(Double(e) * 0.25), 0.2, 0.05, pan: e % 2 == 0 ? -0.4 : 0.4) }
                pad(chord.map { p.key + $0 }, at, 4 * beat, 0.035)
                for b in 0..<4 { hat(when(Double(b) + 0.5), 0.03); if b % 2 == 0 { kick(when(Double(b)), 0.22) } }
                bass(root - 12, when(0), 3.6 * beat, 0.16, bite: 0.2)
            case .electro:
                for b in 0..<4 { if bar > 1 { kick(when(Double(b)), 0.5) }; hat(when(Double(b) + 0.5), 0.07); if b % 2 == 1 && bar > 3 { snare(when(Double(b)), 0.2) } }
                for e in 0..<8 where e % 2 == 1 || e == 0 { bass(root - 12, when(Double(e) * 0.5), 0.4 * beat, 0.2, bite: 0.6) }
                pad(chord.map { p.key + 12 + $0 }, at, 4 * beat, 0.04)
                for e in 0..<8 { pluck(p.key + 12 + chord[[0, 1, 2, 3, 2, 1, 3, 2][e]], when(Double(e) * 0.5), 0.3, 0.05, pan: sin(Double(e))) }
            case .swing:
                for b in 0..<4 { bass([root, root + 7, root + 12, root + (bar % 2 == 0 ? 10 : 5)][b] - 12, when(Double(b)), 0.85 * beat, 0.24, bite: 0.08) }
                for b in 0..<4 { hat(when(Double(b)), 0.045); if b % 2 == 1 { hat(when(Double(b) + 0.5), 0.035); brush(when(Double(b)), 0.05) } }
                for b in [0.5, 2.5] where rng.uniform() < 0.85 { keys(chord.map { p.key + $0 }, when(b), 0.7 * beat, 0.055) }
            case .rock:
                for e in 0..<8 { hat(when(Double(e) * 0.5), 0.055); bass(root - 12, when(Double(e) * 0.5), 0.45 * beat, 0.19, bite: 0.5) }
                kick(when(0), 0.5); kick(when(2), 0.45); kick(when(2.5), 0.4); snare(when(1), 0.3); snare(when(3), 0.3)
                guitar([root, root + 7, root + 12], at, 3.9 * beat, 0.05)
            case .piano, .slow:
                let n = p.style == .piano ? 8 : 4
                for e in 0..<n { keys([p.key + chord[[0, 2, 1, 3, 2, 3, 1, 2][e]]], when(Double(e) * 4 / Double(n)), 1.6 * beat, 0.09) }
                keys([root - 12], at, 3.5 * beat, 0.11)
                if p.style == .slow { pad(chord.map { p.key + $0 }, at, 4 * beat, 0.05) }
            }
            // The tune enters after an introduction and rests before the loop comes round.
            if bar % 2 == 0, bar >= 4, bar < 14, p.style != .bulletin {
                for (b, s, d) in phrase {
                    let s2 = bar % 4 == 2 && b > 5 ? max(0, s - 1) : s, note = p.key + 12 + scale[s2], start = at + b * beat
                    switch p.style {
                    case .electro: lead(note, start, d * beat * 0.9, 0.055)
                    case .rock: lead(note, start, d * beat * 0.95, 0.06)
                    default: keys([note], start, d * beat, 0.12)
                    }
                }
            }
        }
    }

    // MARK: Instruments

    private func hertz(_ note: Int) -> Double { 440 * pow(2, Double(note - 69) / 12) }

    /// Adds a sound at a moment; what runs past the end is heard at the start of the loop.
    private mutating func add(_ at: Double, _ length: Double, pan: Double = 0, _ f: (Double) -> Double) {
        let start = Int(at * rate), n = Int(length * rate), l = Float(min(1, 1 - pan)), r = Float(min(1, 1 + pan)), dt = 1 / rate, total = count
        left.withUnsafeMutableBufferPointer { lb in
            right.withUnsafeMutableBufferPointer { rb in
                for i in 0..<n {
                    let v = Float(f(Double(i) * dt)), k = (start + i) % total
                    lb[k] += v * l
                    rb[k] += v * r
                }
            }
        }
    }
    private mutating func kick(_ at: Double, _ g: Double) {
        add(at, 0.28) { t in sin(2 * .pi * (48 * t + 5.2 * (1 - exp(-t * 34)))) * exp(-t * 13) * g }
    }
    private mutating func snare(_ at: Double, _ g: Double) {
        var n = SplitMix(seed: UInt64(at * 1000) &+ 3), low = 0.0
        add(at, 0.2, pan: 0.08) { t in let x = n.uniform() * 2 - 1; low += (x - low) * 0.5; return ((x - low * 0.5) * exp(-t * 22) + sin(2 * .pi * 185 * t) * exp(-t * 26) * 0.7) * g }
    }
    private mutating func brush(_ at: Double, _ g: Double) {
        var n = SplitMix(seed: UInt64(at * 1000) &+ 9), low = 0.0
        add(at, 0.25, pan: 0.15) { t in low += (n.uniform() * 2 - 1 - low) * 0.35; return low * min(1, t * 40) * exp(-t * 14) * g * 2 }
    }
    private mutating func hat(_ at: Double, _ g: Double) {
        var n = SplitMix(seed: UInt64(at * 1000) &+ 7), low = 0.0
        add(at, 0.06, pan: -0.25) { t in let x = n.uniform() * 2 - 1; low += (x - low) * 0.6; return (x - low) * exp(-t * 70) * g }
    }
    private mutating func bass(_ note: Int, _ at: Double, _ d: Double, _ g: Double, bite: Double) {
        let w = 2 * Double.pi * hertz(note)
        add(at, d + 0.05) { t in
            let e = min(1, t * 200) * exp(-t * 1.6) * min(1, max(0, (d + 0.05 - t) * 20)), b = bite * exp(-t * 6)
            return (sin(w * t) + 0.35 * sin(2 * w * t) + b * (sin(3 * w * t) * 0.5 + sin(4 * w * t) * 0.35 + sin(5 * w * t) * 0.25)) * e * g
        }
    }
    private mutating func keys(_ notes: [Int], _ at: Double, _ d: Double, _ g: Double) {
        for (i, n) in notes.enumerated() {
            let w = 2 * Double.pi * hertz(n)
            // Electric piano: a sine bent by another that fades faster.
            add(at + Double(i) * 0.006, d + 0.6, pan: Double(n - 62) * 0.02) { t in
                sin(w * t + (1.3 * exp(-t * 5) + 0.15) * sin(w * t) + 0.25 * exp(-t * 30) * sin(14 * w * t)) * min(1, t * 400) * exp(-t * 2.2) * (t < d ? 1 : exp(-(t - d) * 9)) * g
            }
        }
    }
    private mutating func pluck(_ note: Int, _ at: Double, _ d: Double, _ g: Double, pan: Double) {
        let w = 2 * Double.pi * hertz(note)
        add(at, d + 0.15, pan: pan * 0.5) { t in (sin(w * t) + 0.5 * sin(2 * w * t) * exp(-t * 14) + 0.3 * sin(3 * w * t) * exp(-t * 22)) * min(1, t * 500) * exp(-t * 11) * g }
    }
    private mutating func lead(_ note: Int, _ at: Double, _ d: Double, _ g: Double) {
        let w = 2 * Double.pi * hertz(note)
        add(at, d + 0.12, pan: 0.1) { t in
            let x = w * t + 0.006 * w / 6 * min(1, t * 3) * sin(2 * .pi * 5.2 * t)
            return (sin(x) + 0.45 * sin(2 * x) + 0.28 * sin(3 * x) + 0.14 * sin(4 * x)) * min(1, t * 60) * (t < d ? 1 : exp(-(t - d) * 40)) * (0.7 + 0.3 * exp(-t * 4)) * g
        }
    }
    private mutating func pad(_ notes: [Int], _ at: Double, _ d: Double, _ g: Double) {
        for (i, n) in notes.enumerated() {
            let w = 2 * Double.pi * hertz(n)
            add(at, d + 0.5, pan: Double(i % 3) * 0.4 - 0.4) { t in
                let e = min(1, t * 3) * min(1, max(0, (d + 0.5 - t) * 2))
                return (sin(w * 0.997 * t) + sin(w * 1.003 * t) + 0.3 * sin(2.004 * w * t) + 0.12 * sin(3 * w * t)) * e * g * 0.6
            }
        }
    }
    private mutating func guitar(_ notes: [Int], _ at: Double, _ d: Double, _ g: Double) {
        let w = notes.map { 2 * Double.pi * hertz($0) }
        for side in [-0.7, 0.7] {
            add(at, d + 0.1, pan: side) { t in
                var x = 0.0
                for k in w { let p = k * (1 + side * 0.002) * t; x += sin(p) + 0.5 * sin(2 * p) + 0.33 * sin(3 * p) }
                return tanh(x * 1.4) * min(1, t * 150) * exp(-t * 0.7) * min(1, max(0, (d + 0.1 - t) * 12)) * g
            }
        }
    }

    /// A little room, then an even level.
    private mutating func finish() {
        let echo = Int(0.187 * rate), echo2 = Int(0.271 * rate)
        for _ in 0..<2 {
            let l = left, r = right
            for i in 0..<count {
                left[i] += 0.13 * r[(i + count - echo) % count]
                right[i] += 0.13 * l[(i + count - echo2) % count]
            }
        }
        var sum: Float = 0
        for i in stride(from: 0, to: count, by: 4) { sum += left[i] * left[i] + right[i] * right[i] }
        let gain = 0.13 / max(0.001, (sum / Float(count / 2)).squareRoot())
        for i in 0..<count { left[i] = tanhf(left[i] * gain); right[i] = tanhf(right[i] * gain) }
    }
}
