import AVFoundation

/// Plays the engine synth through the device's audio output.
@MainActor
final class SoundEngine {
    let parameters = SoundParameters()
    private let engine = AVAudioEngine()
    private var source: AVAudioSourceNode?
    private var wanted = false
    private var voice = EngineVoice.classicV8
    private var latency = 0.0

    init() {
        let centre = NotificationCenter.default
        // Headphones plugged in, phone call ended, media services restarted…
        for name in [AVAudioSession.interruptionNotification, .AVAudioEngineConfigurationChange,
                     AVAudioSession.mediaServicesWereResetNotification] {
            centre.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let began = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt)
                    == AVAudioSession.InterruptionType.began.rawValue
                MainActor.assumeIsolated { if let self, self.wanted, !began { self.start() } }
            }
        }
    }

    /// Swaps in another engine; it stays silent until that engine turns.
    func use(_ v: EngineVoice) {
        voice = v
        guard let source else { return }
        engine.stop()
        engine.detach(source)
        self.source = nil
        if wanted { start() }
    }

    func start() {
        wanted = true
        guard !engine.isRunning else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            // .playback: still audible with the ring/silent switch on silent.
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
            connect(sampleRate: session.sampleRate > 0 ? session.sampleRate : 48_000)
            engine.prepare()
            try engine.start()
            latency = session.outputLatency        // noticeable over Bluetooth
        } catch {
            print("Sound unavailable: \(error)")
        }
    }

    /// Seconds since the chime stroke now being heard, or nil when no sound is playing.
    var chimeTime: Double? {
        guard engine.isRunning else { return nil }
        let period = Double(Chime.period)
        let t = Double(SoundParameters.get(parameters.chimeTime)) - latency
        return t - (t / period).rounded(.down) * period
    }

    func pause() {
        wanted = false
        engine.pause()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func connect(sampleRate: Double) {
        if let source {
            guard source.outputFormat(forBus: 0).sampleRate != sampleRate else { return }
            engine.detach(source)
        }
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
        let node = Self.makeSource(format: format, synth: EngineSynth(sampleRate: sampleRate, parameters: parameters, voice: voice),
                                   chime: Chime(sampleRate: sampleRate, parameters: parameters),
                                   sounds: ClusterSounds(sampleRate: sampleRate, parameters: parameters))
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        source = node
    }

    /// Built outside the main actor, because the render block runs on the audio thread.
    nonisolated private static func makeSource(format: AVAudioFormat, synth: EngineSynth, chime: Chime, sounds: ClusterSounds) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { _, _, frames, buffers in
            let list = UnsafeMutableAudioBufferListPointer(buffers)
            guard list.count == 2,
                  let l = list[0].mData?.assumingMemoryBound(to: Float.self),
                  let r = list[1].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            synth.render(frames: Int(frames), left: l, right: r)
            chime.render(frames: Int(frames), left: l, right: r)
            sounds.render(frames: Int(frames), left: l, right: r)
            return noErr
        }
    }
}
