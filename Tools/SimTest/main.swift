// Scripted test drives. Run with Tools/run-sim-tests.sh
import Foundation

let dt = 0.0005
struct Car {
    var d = Drivetrain(); var t = 0.0
    var minR = 1e9, maxR = 0.0
    mutating func run(_ s: Double, thr: Double = 0, brk: Double = 0, every: Double = 0, _ tag: String = "") {
        minR = 1e9; maxR = 0
        var next = 0.0; var e = 0.0
        while e < s {
            if every > 0 && e >= next { show(tag, thr, brk); next += every }
            d.step(dt: dt, throttle: thr, brake: brk); e += dt; t += dt
            minR = min(minR, d.rpm); maxR = max(maxR, d.rpm)
        }
    }
    func show(_ tag: String, _ thr: Double = 0, _ brk: Double = 0) {
        print(String(format: "%-11@ t%6.1f thr%.2f rpm%5.0f map%.2f cool%5.1f lim%5.0f g%d%@ v%6.1f a%5.2f turb%5.0f lock%4.0f slip%5.2f cut%.2f", tag as NSString, t, thr, d.rpm, d.engine.manifoldPressure/101325, d.engine.coolantTemp, d.engine.revLimit, d.transmission.gear, d.transmission.isShifting ? "*" : " ", d.speed*3.6, d.acceleration, d.turbineOmega*9.549, d.transmission.lockup, d.wheelSlip, d.engine.sparkCut))
    }
}
var failures = 0
func check(_ ok: Bool, _ what: String) { print(ok ? "  PASS" : "  FAIL", what); if !ok { failures += 1 } }

print("== cold start and warm-up")
var c = Car(); c.d.engine.start(); c.run(2.5, every: 0.1, "start"); c.run(17, every: 2, "idle")
check(c.d.rpm > 1050 && c.d.rpm < 1500, "fast idle when cold")
var warmAt = 0.0
while c.t < 600 && c.d.engine.coolantTemp < 80 { c.run(5); if Int(c.t) % 20 < 5 { c.show("warming") } }
warmAt = c.t; print("  warm after", Int(warmAt), "s")
check(warmAt > 90 && warmAt < 300, "idle warm-up takes a few minutes")
c.run(60); c.run(10); c.show("warm idle"); print("  idle range", Int(c.minR), Int(c.maxR), "oil", c.d.engine.oilTemp)
check(c.minR > 590 && c.maxR < 720, "stable warm idle near 650")
let warm = c

print("== blip in neutral"); c = warm; c.run(0.25, thr: 0.5, every: 0.05, "blip"); c.run(3, every: 0.2, "fall")
check(c.d.rpm > 580, "does not stall after blip")
print("== wot neutral"); c = warm; c.run(1.5, thr: 1, every: 0.1, "wot"); c.run(0.5, thr: 1, every: 0.02, "limiter")
check(c.maxR < 6250 && c.minR > 5600, "bounces on 6000 limiter"); c.run(4, every: 0.25, "fall")
check(c.d.rpm > 580 && c.d.rpm < 760, "back at idle")
print("== steady throttle, neutral")
for p in [0.05, 0.1, 0.15, 0.2, 0.25, 0.3, 0.35, 0.4] { c = warm; c.run(6, thr: p); print("  pedal", p, "->", Int(c.d.rpm)) }
print("== cold limiter")
c = Car(); c.d.engine.start(); c.run(5); c.run(3, thr: 1); c.show("cold wot")
check(abs(c.d.rpm - c.d.engine.revLimit) < 150 && c.d.rpm < 3500, "held at the soft limiter when cold")
print("== creep"); c = warm; c.d.transmission.select(.drive); c.run(12, every: 0.5, "creep")
check(c.d.speed*3.6 > 4 && c.d.speed*3.6 < 10, "creeps at walking pace")
c.run(3, brk: 0.4, every: 0.5, "brake"); check(c.d.speed == 0 || c.d.speed < 0.01, "brake holds against creep")
check(c.d.rpm > 520 && c.d.rpm < 720, "idles in drive")
let stopped = c
print("== full throttle"); c = stopped; var t100 = 0.0; let t0 = c.t
for _ in 0..<150 { c.run(0.2, thr: 1); if c.t-t0 < 14 || Int((c.t-t0)*5)%10==0 { c.show("wot") }; if t100 == 0 && c.d.speed*3.6 > 100 { t100 = c.t-t0 } }
print("  0-100:", t100); check(t100 > 5.5 && t100 < 9, "0-100 like a 240 hp V8 saloon")
c.run(60, thr: 1); c.show("vmax"); check(c.d.speed*3.6 > 210 && c.d.speed*3.6 < 265, "plausible top speed")
print("== coast down"); c.run(60, every: 4, "coast"); c.run(20, brk: 0.25, every: 1, "brake")
print("== gentle drive"); c = stopped; c.run(40, thr: 0.2, every: 1, "gentle")
print("== kick-down"); c.run(4, thr: 1, every: 0.1, "kick")
print("== tip shifts smoothness"); c.run(5, thr: 0.0, every: 0.25, "lift")
let lifted = c
print("== brake-torquing"); c = stopped; c.run(1.5, thr: 1, brk: 1, every: 0.25, "stall"); c.run(2, thr: 1, brk: 1, every: 0.25, "stall")
check(c.minR > 1500 && c.maxR < 2500 && c.d.speed < 0.3, "holds near stall speed against the brake")
c = lifted
print("== emergency stop"); let v = c.d.speed; let ts = c.t; while c.d.speed > 0.05 && c.t-ts < 20 { c.run(0.1, brk: 1) }; print("  from", v*3.6, "in", c.t-ts, "s, mean g", v/(c.t-ts)/9.81)
c.run(1, brk: 1); check(c.d.rpm > 480, "engine survives an emergency stop")
print("== engine off while driving"); c = stopped; c.run(10, thr: 0.5); c.d.engine.stop(); c.run(4, every: 0.4, "off"); check(c.d.rpm < 5, "engine stops"); 
print("== neutral drop"); c = warm; c.run(2, thr: 0.35); c.d.transmission.select(.drive); c.run(2.5, thr: 0.35, every: 0.2, "drop")
print("== cold drive"); c = Car(); c.d.engine.start(); c.run(6); c.d.transmission.select(.drive); c.run(2); c.run(20, thr: 1, every: 1, "cold wot")
check(c.d.transmission.gear > 2, "still shifts below the cold limiter")
print(failures == 0 ? "ALL PASS" : "\(failures) FAILED"); exit(failures == 0 ? 0 : 1)
