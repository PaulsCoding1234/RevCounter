import AVFoundation

/// Loudspeakers of the touchscreen mode. Separate from the engine sound, which stays as it is.
@MainActor
final class HeadUnitAudio {
    private let engine = AVAudioEngine()
    private let music = AVAudioPlayerNode(), hiss = AVAudioPlayerNode(), blower = AVAudioPlayerNode(), effects = AVAudioPlayerNode(), line = AVAudioPlayerNode()
    private let tone = AVAudioUnitEQ(numberOfBands: 5)
    private let room = AVAudioUnitReverb()
    private let speech = AVSpeechSynthesizer()
    private let rate = 44_100.0
    private lazy var format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2)!
    private var pieces: [Int: AVAudioPCMBuffer] = [:]
    private var rendering: Set<Int> = []
    private var program = HeadUnit.Program.silence
    private var lineTone = HeadUnit.Tone.none
    private var counts = (beeps: 0, confirms: 0, ticks: 0, seeks: 0)
    private var burst = 0.0                    // hiss between two stations
    private var levels = (music: Float(0), hiss: Float(0), blower: Float(0))
    private var built = false, wanted = false
    private lazy var beep = sound(0.045) { t in sin(2 * .pi * 1850 * t) * min(1, t * 900) * min(1, (0.045 - t) * 200) * 0.16 }
    private lazy var confirm = sound(0.16) { t in sin(2 * .pi * 1250 * t) * min(1, t * 700) * min(1, (0.16 - t) * 60) * 0.2 }
    private lazy var tick = sound(0.03) { t in (sin(2 * .pi * 2100 * t) + 0.7 * sin(2 * .pi * 940 * t)) * exp(-t * 260) * 0.35 }

    init() {
        for name in [AVAudioSession.interruptionNotification, .AVAudioEngineConfigurationChange, AVAudioSession.mediaServicesWereResetNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let began = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.began.rawValue
                MainActor.assumeIsolated { if let self, self.wanted, !began { self.start() } }
            }
        }
    }

    func start() {
        wanted = true
        guard !engine.isRunning else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
            build()
            engine.prepare()
            try engine.start()
            (program, lineTone) = (.silence, .none)
            [music, hiss, blower, effects, line].forEach { $0.stop() }
            hiss.scheduleBuffer(noise(2.7, softness: 0.55), at: nil, options: [.loops, .interrupts])
            blower.scheduleBuffer(noise(3.1, softness: 0.03), at: nil, options: [.loops, .interrupts])
            for n in [music, hiss, blower, effects, line] { n.play() }
        } catch {
            print("Sound unavailable: \(error)")
        }
    }

    func stop() {
        wanted = false
        speech.stopSpeaking(at: .immediate)
        engine.stop()
        (levels, burst, counts) = ((0, 0, 0), 0, (0, 0, 0, 0))
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func build() {
        guard !built else { return }
        built = true
        for n in [music, hiss, blower, effects, line, tone, room] { engine.attach(n) }
        engine.connect(music, to: tone, format: format)
        engine.connect(tone, to: room, format: format)
        for n in [room, hiss, blower, effects, line] as [AVAudioNode] { engine.connect(n, to: engine.mainMixerNode, format: format) }
        for (b, (type, hertz)) in zip(tone.bands, [(AVAudioUnitEQFilterType.lowShelf, 110), (.parametric, 900), (.highShelf, 5500), (.highPass, 220), (.lowPass, 3400)] as [(AVAudioUnitEQFilterType, Float)]) {
            (b.filterType, b.frequency, b.bandwidth, b.bypass) = (type, hertz, 1.6, false)
        }
        room.loadFactoryPreset(.mediumRoom)
        (music.volume, hiss.volume, blower.volume) = (0, 0, 0)
    }

    /// Follows the unit; called for every picture.
    func update(_ u: HeadUnit, _ dt: Double) {
        guard engine.isRunning else { return }
        if counts.beeps != u.beeps { counts.beeps = u.beeps; play(beep) }
        if counts.confirms != u.confirms { counts.confirms = u.confirms; play(confirm) }
        if counts.ticks != u.ticks { counts.ticks = u.ticks; play(tick) }
        if counts.seeks != u.seeks { counts.seeks = u.seeks; if !u.memory.onPlayer && u.memory.band != .dab { burst = 0.28 }; program = .silence }
        burst = max(0, burst - dt)

        if u.program != program {
            program = u.program
            if case .music(let i, let thin) = program { music.stop(); load(i, from: u.memory.onPlayer ? u.position : u.date.timeIntervalSinceReferenceDate); tone.bands[3].bypass = !thin; tone.bands[4].bypass = !thin }
        }
        for (i, gain) in u.memory.tone.enumerated() where tone.bands[i].gain != Float(gain) { tone.bands[i].gain = Float(gain) }
        let wet: Float = [0, 14, 28][u.setting("surround")]
        if room.wetDryMix != wet { room.wetDryMix = wet }
        let pan = Float(u.memory.balance) / 10
        if music.pan != pan { (music.pan, hiss.pan) = (pan, pan) }

        let volume = Float(u.loudness * u.duck)
        var tuned: Float = 0
        if case .music = program { tuned = burst > 0 ? 0 : 1 }
        let quiet = u.power == .off || u.power == .booting
        glide(&levels.music, volume * tuned, dt, 9)
        glide(&levels.hiss, quiet ? 0 : volume * (program == .hiss ? 0.16 : burst > 0 ? 0.13 : u.memory.band.isAM && !u.memory.onPlayer && tuned > 0 ? 0.012 : 0), dt, 25)
        glide(&levels.blower, [0, 0.03, 0.06, 0.1, 0.15, 0.22, 0.31, 0.42][u.fanSpeed], dt, 1.6)
        (music.volume, hiss.volume, blower.volume) = (levels.music, levels.hiss, levels.blower)

        if u.tone != lineTone {
            lineTone = u.tone
            line.stop()
            if lineTone != .none { line.scheduleBuffer(lineTone == .ringback ? ringback : ringtone, at: nil, options: .loops); line.play() }
        }
        for text in u.takeSpeech() { say(text, german: u.memory.german, volume: Float(min(1, 0.35 + u.loudness))) }
    }

    private func glide(_ v: inout Float, _ to: Float, _ dt: Double, _ speed: Double) {
        v += (to - v) * Float(min(1, dt * speed))
        if abs(to - v) < 0.0005 { v = to }
    }

    private func play(_ b: AVAudioPCMBuffer) { effects.scheduleBuffer(b, at: nil, options: []); if !effects.isPlaying { effects.play() } }

    private func say(_ text: String, german: Bool, volume: Float) {
        speech.stopSpeaking(at: .immediate)
        guard !text.isEmpty else { return }
        let s = AVSpeechUtterance(string: text)
        s.voice = AVSpeechSynthesisVoice(language: german ? "de-DE" : "en-GB")
        s.volume = volume
        speech.speak(s)
    }

    // MARK: Buffers

    /// Plays a piece from a moment on, composing it first if nobody has heard it yet.
    private func load(_ i: Int, from moment: Double) {
        if let b = pieces[i] {
            let n = Int(b.frameLength), start = Int((moment * rate).truncatingRemainder(dividingBy: Double(n)))
            if n - start > 2000, start > 0, let rest = tail(b, start) { music.scheduleBuffer(rest, at: nil, options: []) }
            music.scheduleBuffer(b, at: nil, options: .loops)
            music.play()
            return
        }
        guard rendering.insert(i).inserted else { return }
        let rate = rate
        Task.detached(priority: .userInitiated) {
            let (l, r) = Composer.render(i, rate: rate)
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.rendering.remove(i)
                self.pieces[i] = self.buffer(l, r)
                if case .music(let now, _) = self.program, now == i, self.engine.isRunning { self.load(i, from: moment) }
            }
        }
    }
    private func tail(_ b: AVAudioPCMBuffer, _ start: Int) -> AVAudioPCMBuffer? {
        let n = Int(b.frameLength) - start
        guard let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(n)) else { return nil }
        out.frameLength = AVAudioFrameCount(n)
        for c in 0..<2 { out.floatChannelData![c].update(from: b.floatChannelData![c] + start, count: n) }
        return out
    }
    private func buffer(_ l: [Float], _ r: [Float]) -> AVAudioPCMBuffer {
        let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(l.count))!
        b.frameLength = AVAudioFrameCount(l.count)
        b.floatChannelData![0].update(from: l, count: l.count)
        b.floatChannelData![1].update(from: r, count: r.count)
        return b
    }
    private func sound(_ length: Double, _ f: (Double) -> Double) -> AVAudioPCMBuffer {
        let v = (0..<Int(length * rate)).map { Float(f(Double($0) / rate)) }
        return buffer(v, v)
    }
    private func noise(_ length: Double, softness: Double) -> AVAudioPCMBuffer {
        func side(_ seed: UInt64) -> [Float] {
            var rng = SplitMix(seed: seed), low = 0.0
            let n = Int(length * rate), fade = 4000
            var v = (0..<n + fade).map { _ in low += (rng.uniform() * 2 - 1 - low) * softness; return Float(low / softness.squareRoot()) }
            for i in 0..<fade { let k = Float(i) / Float(fade); v[i] = v[i] * k.squareRoot() + v[n + i] * (1 - k).squareRoot() }
            return Array(v.prefix(n))
        }
        return buffer(side(1), side(2))
    }
    /// European ringing tone: 425 Hz, one second on, four off.
    private var ringback: AVAudioPCMBuffer { sound(5) { t in t < 1 ? sin(2 * .pi * 425 * t) * min(1, t * 200) * min(1, (1 - t) * 200) * 0.12 : 0 } }
    private var ringtone: AVAudioPCMBuffer {
        sound(2.4) { t in
            guard t < 1.2 else { return 0 }
            let k = t.truncatingRemainder(dividingBy: 0.15), n = [0, 4, 7, 12, 7, 4, 7, 12][Int(t / 0.15)]
            return sin(2 * .pi * 660 * pow(2, Double(n) / 12) * k) * min(1, k * 300) * exp(-k * 12) * 0.22
        }
    }
}
