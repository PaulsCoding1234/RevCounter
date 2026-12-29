// Renders a scripted drive to a WAV and a spectrogram: Tools/render-sound.sh out.wav out.png [ghibliSQ4 [chime] [comfort|sport|ice] [cues]]
import AppKit

let sr = 48_000.0
let model = CommandLine.arguments.count > 3 ? CarSpec.Model(rawValue: CommandLine.arguments[3])! : .classicV8
let exhaust: UInt32 = CommandLine.arguments.contains("comfort") ? 1 : CommandLine.arguments.contains("sport") ? 2 : CommandLine.arguments.contains("ice") ? 3 : 0
let chimes = CommandLine.arguments.contains("chime")
var car = Drivetrain(spec: .spec(model))
let params = SoundParameters()
params.exhaust.store(exhaust, ordering: .relaxed)
let sounds = ClusterSounds(sampleRate: sr, parameters: params)
let chime = Chime(sampleRate: sr, parameters: params)
let synth = EngineSynth(sampleRate: sr, parameters: params, voice: .voice(model))
var out = [Float]()
var marks: [(String, Int)] = []
var L = [Float](repeating: 0, count: 256), R = L
var cpu = 0.0
func run(_ name: String, _ seconds: Double, thr: (Double) -> Double = { _ in 0 }, brk: Double = 0, record: Bool = true) {
    if record { marks.append((name, out.count)) }
    let blocks = Int(seconds * sr / 256)
    for b in 0..<blocks {
        let t = Double(b) * 256 / sr
        for _ in 0..<11 { car.step(dt: 256 / sr / 11, throttle: thr(t), brake: brk) }
        params.update(from: car)
        params.chiming.store(chimes && record && car.engine.isRunning && out.count < Int(10 * sr), ordering: .relaxed)
        if record {
            let s = Date(); synth.render(frames: 256, left: &L, right: &R); chime.render(frames: 256, left: &L, right: &R); sounds.render(frames: 256, left: &L, right: &R); cpu += Date().timeIntervalSince(s)
            for i in 0..<256 { out.append((L[i] + R[i]) / 2) }
        }
    }
}
car.engine.start(); run("cold start", 6); 
run("", 260, record: false)
run("warm idle", 4)
run("blips", 4, thr: { $0 < 0.3 || ($0 > 1.6 && $0 < 1.95) ? 0.6 : 0 })
run("steady 2400", 3, thr: { _ in 0.15 })
run("steady 4400", 3, thr: { _ in 0.25 })
run("limiter", 2, thr: { _ in 1 }); run("overrun", 4)
car.transmission.select(.drive); run("creep", 3, brk: 0.5); run("launch", 14, thr: { _ in 1 }); run("lift", 4); 
car.engine.stop(); run("stop", 2)
if CommandLine.arguments.contains("cues") {     // signal relay, buttons, warnings, horn on their own
    run("settle", 4, record: false); marks.append(("relay", out.count))
    for _ in 0..<5 { params.tick.add(1, ordering: .relaxed); run("", 0.34); marks.removeLast(); params.tock.add(1, ordering: .relaxed); run("", 0.34); marks.removeLast() }
    params.click.add(1, ordering: .relaxed); run("button", 0.5); params.info.add(1, ordering: .relaxed); run("info", 1.8)
    params.warn.add(1, ordering: .relaxed); run("warning", 2.6); params.horn.store(true, ordering: .relaxed); run("horn", 0.7); params.horn.store(false, ordering: .relaxed); run("end", 0.4)
}
print(String(format: "rendered %.1f s, synth CPU %.2f%% of real time", Double(out.count) / sr, cpu / (Double(out.count) / sr) * 100))

func spectrum(_ s: ArraySlice<Float>, _ n: Int) -> [Float] {   // small radix-2 FFT, Hann window
    var re = [Float](repeating: 0, count: n), im = re
    for i in 0..<min(n, s.count) { re[i] = s[s.startIndex + i] * (0.5 - 0.5 * cos(2 * .pi * Float(i) / Float(n))) }
    var j = 0
    for i in 1..<n { var b = n >> 1; while j & b != 0 { j ^= b; b >>= 1 }; j ^= b; if i < j { re.swapAt(i, j) } }
    var len = 2
    while len <= n {
        for k in 0..<len / 2 { let a = -2 * Float.pi * Float(k) / Float(len), c = cos(a), d = sin(a)
            for i in stride(from: k, to: n, by: len) { let q = i + len / 2
                let x = re[q] * c - im[q] * d, y = re[q] * d + im[q] * c
                re[q] = re[i] - x; im[q] = im[i] - y; re[i] += x; im[i] += y } }
        len <<= 1
    }
    return (0..<n / 2).map { (re[$0] * re[$0] + im[$0] * im[$0]).squareRoot() / Float(n) * 4 }
}
for (i, m) in marks.enumerated() {
    let end = i + 1 < marks.count ? marks[i + 1].1 : out.count
    let s = out[m.1..<end]
    let rms = (s.reduce(0) { $0 + $1 * $1 } / Float(s.count)).squareRoot(), peak = s.map(abs).max()!
    let sp = spectrum(out[(m.1 + (end - m.1) / 2)..<end], 32768), hz = Float(sr) / 32768
    let e = sp.map { $0 * $0 }, tot = e.reduce(0, +)
    let band = { (a: Float, b: Float) in Int(100 * e[Int(a / hz)..<Int(b / hz)].reduce(0, +) / tot) }
    let top = (2..<4000).filter { sp[$0] > sp[$0 - 1] && sp[$0] > sp[$0 + 1] }.sorted { sp[$0] > sp[$1] }.prefix(7).map { Int(Float($0) * hz) }
    print(m.0.padding(toLength: 12, withPad: " ", startingAt: 0), String(format: "rms %.3f peak %.2f", rms, peak),
          "energy% <120:\(band(20, 120)) 120-300:\(band(120, 300)) 300-1k:\(band(300, 1000)) 1-4k:\(band(1000, 4000)) >4k:\(band(4000, 20000))", "peaks Hz", top)
}
// WAV
var d = Data(); func u32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }; func u16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
d.append(contentsOf: "RIFF".utf8); u32(UInt32(36 + out.count * 2)); d.append(contentsOf: "WAVEfmt ".utf8); u32(16); u16(1); u16(1); u32(48000); u32(96000); u16(2); u16(16)
d.append(contentsOf: "data".utf8); u32(UInt32(out.count * 2)); for s in out { u16(UInt16(bitPattern: Int16(max(-1, min(1, s)) * 32767))) }
try! d.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
// Spectrogram, 0-2 kHz
let W = 1500, H = 420, n = 8192
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: W, pixelsHigh: H, bitsPerSample: 8, samplesPerPixel: 3, hasAlpha: false, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: W * 3, bitsPerPixel: 24)!
for x in 0..<W {
    let at = x * (out.count - n) / W, sp = spectrum(out[at..<at + n], n)
    for y in 0..<H { let f = Float(H - 1 - y) / Float(H) * 2000 / (Float(sr) / Float(n)); let v = max(0, min(1, (20 * log10(sp[Int(f)] + 1e-7) + 75) / 65))
        let o = y * W * 3 + x * 3; rep.bitmapData![o] = UInt8(255 * min(1, v * 1.6)); rep.bitmapData![o + 1] = UInt8(255 * v * v); rep.bitmapData![o + 2] = UInt8(120 * (1 - v) * v * 4) }
}
for m in marks { let x = m.1 * W / out.count; for y in 0..<H { for c in 0..<3 { rep.bitmapData![y * W * 3 + x * 3 + c] = 110 } } }
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
