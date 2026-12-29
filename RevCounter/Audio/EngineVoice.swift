/// What gives an engine its own sound: firing pattern, plumbing and resonances.
struct EngineVoice {
    /// Exhaust bank (0 or 1) for each firing, over two crank turns.
    var banks: [Int]
    var headerDelay: [Float]                   // seconds from valve to collector
    var cylinderGain: [Float]                  // no two cylinders are quite alike
    var pulseRise: Float                       // seconds
    var pulseFall: Float, pulseFallPeriod: Float
    var pipes: (Float, Float)                  // round-trip times per bank, seconds
    var pipeReflection: (Float, Float)
    var tails: (Float, Float)
    var secondBank: Float                      // level of the far bank at the listener
    var boom: (Float, Float), chest: (Float, Float), bark: (Float, Float)   // Hz, Q
    var barkBase: Float, barkSpan: Float
    var muffler: (Float, Float)                // closed cut-off and how far it opens, Hz
    var shelf: (Float, Float, Float)           // Hz, gain, extra gain with load
    var mechanical: Float
    var popOdds: Float                         // crackle on the limiter and overrun; 0 for none
    var smoothCut: Bool                        // limiter and fuel cut fade the note instead of chopping it
    var roughness: Float                       // variation from one combustion to the next
    var gasNoise: (Float, Float)               // rush of gas in each pulse, extra with load
    var flow: Float
    var drive: Float                           // overdrive
    var level: Float
    var turbo: TurboVoice?

    struct TurboVoice {
        var whine: Float
        var whoosh: Float
        var dump: Float
        var rasp: (Float, Float, Float)        // Hz, Q, level: metallic edge with the flaps open
        var flapRPM: Float
    }

    static func voice(_ m: CarSpec.Model) -> EngineVoice { m == .classicV8 ? classicV8 : ghibliSQ4 }

    /// Cross-plane V8, firing order 1-5-4-8-6-3-7-2: the banks fire R L R L L R L R, and that
    /// unevenness, heard through two slightly different pipes, is the V8 burble.
    static let classicV8 = EngineVoice(
        banks: [0, 1, 0, 1, 1, 0, 1, 0],
        headerDelay: [0.0009, 0.0004, 0.0016, 0.0011, 0.0021, 0.0006, 0.0014, 0.0019],
        cylinderGain: [1.0, 0.93, 1.06, 0.97, 1.08, 0.91, 1.02, 0.95],
        pulseRise: 0.00022, pulseFall: 0.0009, pulseFallPeriod: 0.115,
        pipes: (0.0104, 0.0117), pipeReflection: (-0.62, -0.60), tails: (0.0043, 0.0049), secondBank: 0.62,
        boom: (92, 1.6), chest: (215, 1.5), bark: (640, 1.1), barkBase: 0.25, barkSpan: 0.75,
        muffler: (900, 4600), shelf: (520, 1.7, 1.1), mechanical: 1, popOdds: 0.10, smoothCut: false,
        roughness: 1, gasNoise: (0.22, 0.38), flow: 1, drive: 1.5, level: 1, turbo: nil)

    /// 60° twin-turbo V6. Firings alternate evenly between the banks, so each bank is a
    /// steady three-cylinder drone and the two together a smooth, hard-edged snarl. The
    /// turbines round off the pulses and the silencers take out the raw gas noise, so it is
    /// loud but clean. Flaps in the silencers decide how much gets out.
    static let ghibliSQ4 = EngineVoice(
        banks: [0, 1, 0, 1, 0, 1],
        headerDelay: [0.0005, 0.0009, 0.0011, 0.0006, 0.0008, 0.0013],
        cylinderGain: [1.0, 0.95, 1.05, 0.98, 0.94, 1.04],
        pulseRise: 0.00028, pulseFall: 0.0008, pulseFallPeriod: 0.066,
        pipes: (0.0131, 0.0140), pipeReflection: (-0.52, -0.50), tails: (0.0031, 0.0035), secondBank: 0.70,
        boom: (78, 1.5), chest: (186, 1.4), bark: (820, 1.2), barkBase: 0.25, barkSpan: 0.55,
        muffler: (700, 2500), shelf: (560, 1.7, 0.3), mechanical: 0.9, popOdds: 0, smoothCut: true,
        roughness: 0.45, gasNoise: (0.05, 0.07), flow: 0.35, drive: 0.6, level: 0.56,
        turbo: TurboVoice(whine: 0.010, whoosh: 0.035, dump: 0.07, rasp: (1650, 1.8, 0.25), flapRPM: 3000))
}
