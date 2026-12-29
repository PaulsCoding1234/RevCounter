// Scripted checks of the full-screen Ghibli's electronics, gear lever and drive modes.
import Foundation

var failures = 0
func check(_ ok: Bool, _ what: String) { print(ok ? "  PASS" : "  FAIL", what); if !ok { failures += 1 } }

final class Rig {
    var d: Drivetrain
    let c: Cluster
    var pedal = 0.0, foot = 0.0, minR = 1e9, maxR = 0.0
    init(warm: Bool = true, day: Bool = true) {
        var m = ClusterMemory(); m.outside = day ? .day : .night
        c = Cluster(memory: m); d = c.makeCar(); if warm { d.engine.setTemperature(88) }
    }
    func run(_ s: Double, thr: Double = 0, brk: Double = 0) {
        minR = 1e9; maxR = 0
        for _ in 0..<Int((s * 60).rounded()) {
            for _ in 0..<34 {
                pedal += (thr - pedal).clamped(-7.0 / 2040, 9.0 / 2040); foot += (brk - foot).clamped(-9.0 / 2040, 8.0 / 2040)
                d.step(dt: 1.0 / 2040, throttle: c.throttle(pedal, d), brake: c.brake(foot))
            }
            c.step(1.0 / 60, &d, pedal: pedal, foot: foot); minR = min(minR, d.rpm); maxR = max(maxR, d.rpm)
        }
    }
    var kmh: Double { d.speed * 3.6 }
    func start() { run(0.3, brk: 0.5); c.pressStart(&d); run(3, brk: 0.5) }
    func drive() { start(); c.select(.drive, &d); run(1.5, brk: 0.5) }
}

print("== ignition")
var r = Rig(); r.run(0.2); r.c.pressStart(&r.d); r.run(0.7)
check(r.c.power && r.d.engine.state == .off && r.c.popup?.title == "Press brake pedal", "without brake: ignition only, with a hint")
check(r.c.bulbCheck && r.c.speedNeedle > 200 && r.c.tach(0) > 6000, "lamp check and needle sweep")
r.run(3); check(!r.c.bulbCheck && r.c.speedNeedle < 2, "sweep ends")
r.start(); check(r.d.engine.isRunning, "brake and button start the engine")
r.c.pressStart(&r.d); r.run(1); check(r.c.display == .goodbye, "farewell screen"); r.run(5); check(r.c.display == .off && r.d.rpm < 5, "all off")

print("== gear lever")
r = Rig(); r.start(); r.run(1); r.c.select(.drive, &r.d); check(r.d.transmission.selector == .park, "locked in P without brake")
r.run(0.5, brk: 0.5); r.c.select(.reverse, &r.d); r.run(1.4, brk: 0.5); r.run(5, thr: 0.15); print("  reverse:", r.kmh, r.c.readings.gear, r.c.readings.speed)
check(r.kmh < -6 && r.kmh > -45 && r.c.readings.speed > 5, "reverses, speedometer reads forwards")
r.c.select(.drive, &r.d); check(r.d.transmission.selector == .reverse, "no D while rolling backwards fast")
r.run(4, brk: 0.5); check(abs(r.kmh) < 0.05 && r.d.engine.isRunning, "stops in reverse"); r.c.select(.park, &r.d); r.run(0.5); r.run(6, thr: 0.1)
check(abs(r.kmh) < 0.1 && r.c.parkingBrake, "P holds the car")
r = Rig(); r.drive(); check(r.c.parkingBrake, "parking brake still on"); r.run(4, thr: 0.3); check(!r.c.parkingBrake && r.kmh > 15, "releases by itself (\(Int(r.kmh)) km/h)")
r.c.select(.park, &r.d); check(r.d.transmission.selector == .drive, "no P while driving")

print("== modes")
var at: [DriveMode: (gear: Int, rpm: Double, v: Double)] = [:]
for m in [DriveMode.comfort, .sport, .ice] {
    r = Rig(); r.drive(); if m != .comfort { r.c.press(m, &r.d) }
    r.run(14, thr: 0.35); at[m] = (r.d.transmission.gear, r.d.rpm, r.kmh); print("  ", m, at[m]!)
    var t = Rig(); t.drive(); if m != .comfort { t.c.press(m, &t.d) }; t.run(9, thr: 1); print("    0-100", t.c.time100, "peak g", t.c.readings.peakG); check(t.c.time100 > 4 && t.c.time100 < 5.6, "\(m) launch timed"); t = r
}
check(at[.sport]!.v > at[.comfort]!.v && at[.comfort]!.v > at[.ice]!.v, "sport is keenest, I.C.E. gentlest")
r = Rig(); r.drive(); r.c.press(.sport, &r.d); r.c.press(.sport, &r.d); check(r.c.mode == .comfort, "second press returns to Comfort")

print("== manual")
r = Rig(); r.drive(); r.c.toggleManual(&r.d); r.run(3.5, thr: 1); check(r.d.transmission.gear == 1 && r.maxR > 6300, "holds first to the limiter")
r.c.paddle(1, &r.d); r.run(0.8, thr: 0.6); check(r.d.transmission.gear == 2 && r.c.readings.gear == "M2", "paddle shifts up")
r.c.paddle(1, &r.d); r.run(1, thr: 0.2); while r.kmh > 80 { r.run(0.1, brk: 0.3) }; r.run(0.3); check(r.d.transmission.gear == 3, "third"); r.c.paddle(-1, &r.d); r.run(1); check(r.d.transmission.gear == 2, "and down")
r.c.paddle(-1, &r.d); r.run(0.5); check(r.d.transmission.gear == 2, "refuses to over-rev (\(Int(r.kmh)) km/h)")
r.run(10, brk: 0.3); check(r.d.transmission.gear == 1 && r.d.engine.isRunning, "never stalls in manual")

print("== cruise")
r = Rig(); r.drive(); r.run(9, thr: 0.5); let v0 = r.kmh; r.c.toggleCruise(&r.d); r.run(25); print("  set", v0, "now", r.kmh); check(abs(r.kmh - v0) < 2.5, "holds the speed")
r.run(0.4, brk: 0.3); check(r.c.cruise == nil, "brake cancels")

print("== stop/start")
r = Rig(); r.drive(); r.c.toggleStopStart(); r.run(5, thr: 0.4); r.run(8, brk: 0.4); check(r.c.autoStopped && r.d.rpm < 5, "engine rests at a stop")
r.run(2.5); check(r.d.engine.isRunning && !r.c.autoStopped, "restarts off the brake"); r.run(4); check(r.kmh > 3, "and creeps away")

print("== warnings")
r = Rig(); r.start(); r.run(3); var q = r.c.cues; r.c.tap(.engine, &r.d)
check(r.c.faults.contains(.engine) && r.c.popup?.title == "Check engine" && r.c.cues.info == q.info + 1, "check engine: light, chime, message")
r.run(2); r.c.toggle(.oil); check(r.c.popup?.tone == .red && r.c.cues.warn == q.warn + 1, "red warning interrupts"); r.run(7.2); check(r.c.popup?.title == "Check engine", "earlier one returns"); r.run(6); check(r.c.popup == nil, "then the screen clears")
check(r.c.isLit(.engine, engineRunning: true, beltLamp: false), "light stays on"); r.c.tap(.engine, &r.d); check(r.c.faults == [.oil], "tap again repairs")
r.c.toggle(.coolant); r.run(30); check(r.c.readings.coolant > 115, "overheats"); r.c.toggle(.tyre); r.run(15); check(r.c.readings.tyres[2] < 1.4, "tyre deflates")

print("== signals and lights")
r = Rig(day: false); r.start(); q = r.c.cues; r.c.signal(.left); r.run(6.8); print("  ticks", r.c.cues.tick - q.tick, "tocks", r.c.cues.tock - q.tock)
check((10...11).contains(r.c.cues.tick - q.tick), "about 88 flashes a minute"); r.c.toggleHazard(); r.run(0.1); check(r.c.isLit(.left, engineRunning: true, beltLamp: false) && r.c.isLit(.right, engineRunning: true, beltLamp: false), "hazards flash both")
check(r.c.lowBeam && r.c.illuminated, "auto lights at night"); r.c.turnLights(to: .off); check(!r.c.illuminated, "switch off"); r.c.turnLights(to: .low); r.c.toggleHighBeam(); check(r.c.highBeam, "high beam")

print("== trip computer")
r = Rig(); r.drive(); r.run(20, thr: 0.3); r.c.toggleCruise(&r.d); r.run(60); print("  \(Int(r.kmh)) km/h:", r.c.readings.instant, "l/100km, range", r.c.readings.range, "trip", r.c.memory.tripA)
check(r.c.readings.instant > 5 && r.c.readings.instant < 20, "plausible consumption"); check(abs(r.c.memory.tripA.metres - (r.c.memory.odometer - 11_714_000)) < 0.1, "trip matches odometer")
r = Rig(); r.start(); r.run(8); print("  idle", r.c.readings.instant, "l/h"); check(r.c.readings.instant > 0.6 && r.c.readings.instant < 3.5, "plausible idle consumption")
for _ in 0..<40 { r.c.press(.right); r.c.press(.down); r.c.press(.ok); r.run(0.05) }; check(r.d.engine.isRunning, "every page and setting can be stepped through")
print(failures == 0 ? "ALL PASS" : "\(failures) FAILED"); exit(failures == 0 ? 0 : 1)
