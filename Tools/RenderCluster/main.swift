// Renders the full-screen cluster on the Mac: render-cluster.sh out.png width [night] [lights] [page n] [view n] [fault name]
import SwiftUI
import AppKit
@MainActor func go() {
    let a = CommandLine.arguments, width = Double(a[2])!
    func number(_ key: String) -> Int { a.firstIndex(of: key).map { Int(a[$0 + 1])! } ?? 0 }
    var m = ClusterMemory(); m.sweep = false; m.outside = a.contains("night") ? .night : .day; m.lights = a.contains("lights") ? .low : .off
    let c = Cluster(memory: m); var d = c.makeCar(); d.engine.setTemperature(88)
    func run(_ s: Double, _ thr: Double, _ brk: Double) { for _ in 0..<Int(s * 60) { for _ in 0..<34 { d.step(dt: 1.0 / 2040, throttle: c.throttle(thr, d), brake: c.brake(brk)) }; c.step(1.0 / 60, &d, pedal: thr, foot: brk) } }
    run(0.1, 0, 0.5); c.pressStart(&d); run(4, 0, 0.5)
    if a.contains("sport") { c.press(.sport, &d); run(3, 0, 0.5) }
    if a.contains("drive") { c.select(.drive, &d); run(1.5, 0, 0.5); run(9, 0.8, 0) }
    c.open(Page(rawValue: number("page"))!); for _ in 0..<number("view") { c.press(.down) }; run(0.2, a.contains("drive") ? 0.8 : 0, 0)
    if let i = a.firstIndex(of: "fault") { c.toggle(Fault(rawValue: a[i + 1])!); run(0.2, 0, 0) }
    let rpm = d.rpm
    let v = ZStack { Color(red: 0.05, green: 0.055, blue: 0.06); ClusterView(cluster: c, tach: { rpm }, beltLamp: { true }, engineRunning: true, act: { _ in }, tapLamp: { _ in }) }
        .frame(width: width, height: width * ClusterArt.frame.height / ClusterArt.frame.width)
    let r = ImageRenderer(content: v); r.scale = 1; r.isOpaque = true
    try! NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[1]))
}
MainActor.assumeIsolated { go() }
