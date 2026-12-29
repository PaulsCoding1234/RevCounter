// Checks the touchscreen's behaviour with scripted and random key presses.
import Foundation
setvbuf(stdout, nil, _IOLBF, 0)

var failures = 0
func check(_ ok: Bool, _ what: String) { print(ok ? "ok   " : "FAIL ", what); if !ok { failures += 1 } }
func fresh(_ german: Bool = false) -> HeadUnit { let u = HeadUnit(memory: HeadUnitMemory(german: german)); u.boot(); run(u, 3); u.accept(); return u }
func run(_ u: HeadUnit, _ s: Double) { for _ in 0..<Int(s * 60) { u.step(1.0 / 60) } }
func pair(_ u: HeadUnit) { u.startPairing(); run(u, 4.2); u.finishPairing(favourite: true) }

// Power and the notice
var u = HeadUnit(memory: HeadUnitMemory(german: true)); u.boot()
check(u.power == .booting, "starts with the welcome picture"); run(u, 3)
check(u.power == .disclaimer, "then waits for the notice to be accepted"); run(u, 1)
u.accept(); check(u.power == .on, "accepting opens the unit")
u.pushLeft(); check(u.power == .off && u.program == .silence, "left knob switches off")
u.pushLeft(); run(u, 3); check(u.power != .off, "and on again")

// Volume
u = fresh(); let v = u.memory.volume; u.turnLeft(3); check(u.memory.volume == v + 3 && u.volumeShown, "volume knob"); u.turnLeft(-99); check(u.memory.volume == 0 && u.loudness == 0, "volume ends at 0"); u.turnLeft(99); check(u.memory.volume == 38, "and at 38")

// Radio
u = fresh()
for b in [Band.fm, .mw, .lw, .sw, .dab] {
    u.select(b)
    for n in [1, -1, 7, -9, 200, -400] { u.step(n) }
    check((b.range.0...b.range.1).contains(u.frequency), "\(b) stays inside its band when tuned")
    var seen = Set<Int>(); for _ in 0..<12 { u.seek(1); run(u, 2.5); seen.insert(u.frequency) }
    if b != .sw { check(u.station != nil && seen.count > (b == .lw ? 0 : 1), "\(b) seek finds stations (\(seen.count))") }
}
u.select(Band.fm); u.seek(1); run(u, 2); let f = u.frequency; u.storePreset(3); u.seek(1); run(u, 2); u.tapPreset(3); check(u.frequency == f, "holding a preset stores the station")
u.show(.tune); check(!u.canType(5), "impossible digits are greyed"); for d in [1, 0, 0, 5] { u.type(d) }; u.enterTyped(); check(u.frequency == 100_500, "direct tune 100.5 (\(u.frequency))")

// Player
u = fresh(); u.select(.player); let t0 = u.track; run(u, 5); check(u.position > 4 && u.playing, "music runs")
u.playPause(); let p = u.position; run(u, 2); check(u.position == p, "pause holds"); u.playPause(); u.skip(1); check(u.track != t0 && u.position < 0.1, "next track")
u.skip(-1); check(u.track == t0, "previous track"); run(u, 400); check(u.track != t0, "goes on to the next track by itself")
u.choose(.disc); check(u.current == nil, "no disc at first"); u.useDiscSlot(); check(u.disc && u.current != nil, "disc goes in"); u.eject(); check(!u.disc, "and out")
u.useCardSlot(); check(u.available(.sd), "SD card"); u.choose(.usb); u.openLibrary(); for t in [0, 1, 3, 4, 5] { u.openLibrary(t); check(!u.rows.isEmpty, "library tab \(t) has entries") }
u.openLibrary(4); let n = u.rows.count; u.search("ta"); check(u.rows.count < n && u.rows.count > 0, "search narrows the list")

u = fresh(); u.select(.player); u.toggleShuffle(); u.skip(1); u.useDiscSlot(); u.choose(.usb); u.choose(.bluetooth); pair(u); for _ in 0..<20 { u.skip(1) }; check(u.current != nil, "shuffle survives a change of source")

// Climate
u = fresh(); u.select(.climate); u.temperature(.driver, 2); check(u.memory.climate.left == u.memory.climate.right || !u.memory.climate.sync, "sync follows the driver")
u.temperature(.passenger, -3); check(!u.memory.climate.sync && u.memory.climate.right < u.memory.climate.left, "passenger breaks sync")
u.temperature(.driver, 99); check(u.memory.climate.left == ClimateMemory.high, "hottest is HI"); u.setFan(3); check(!u.memory.climate.auto && u.fanSpeed == 3, "fan by hand leaves AUTO"); u.pressAuto(); check(u.memory.climate.auto, "AUTO again")
u.pressFrontDefrost(); check(u.memory.climate.frontDefrost && u.fanSpeed > 3, "front defrost blows hard"); u.pressClimatePower(); check(u.fanSpeed == 0, "climate off stops the fan")
u.select(.controls); u.toggleHeat(.driver); check(u.heat[.driver] == 2, "seat heating starts high"); u.toggleHeat(.driver); u.toggleHeat(.driver); check(u.heat[.driver] == 0, "then low, then off")
u.toggleHeat(.driver); u.toggleVent(.driver); check(u.heat[.driver] == 0 && u.vent[.driver] == 2, "ventilation replaces heating"); run(u, 6); check(u.popup == nil, "controls window closes by itself")
u.screenOff(); check(u.power == .dark, "screen off"); u.wake(); check(u.power == .on, "a touch wakes it")

// Phone
u = fresh(); u.select(.phone); check(u.popup == .askPair, "asks to pair a phone"); pair(u); check(u.phoneReady, "pairs")
u.dial(Contact.book[0]); check(u.tone == .ringback && u.duck == 0, "dialling mutes the music"); run(u, 15); check(u.call?.state == .active, "is answered"); u.toggleHold(); check(u.call?.held == true, "hold"); u.hangUp(); run(u, 2); check(u.call == nil && u.memory.calls.count == 1, "hang up, and it is in the list")
u.ring(Contact.book[1]); check(u.popup == .incoming && u.tone != .none, "rings"); u.ignore(); check(u.call == nil && u.memory.calls.first?.way == .missed, "ignored calls are missed calls")

// Navigation: every place from every node, in both languages
let map = StreetMap.modena
var bad: [String] = []
for from in map.nodes.indices {
    let street = map.roads.first { $0.nodes.contains(from) }!.nodes, at = street.firstIndex(of: from)!, edge = (from, street[at > 0 ? at - 1 : 1])
    for place in map.places + map.junctions + map.addresses where place.node != from {
    guard let r = map.route(from: map.nodes[from], between: edge, to: place.node, shortest: from % 2 == 0, avoiding: false) else { bad.append("\(from) to \(place.name)"); continue }
    if (r.points.last! - map.nodes[place.node]).length > 1 || !r.length.isFinite { bad.append("\(from) to \(place.name) ends elsewhere") }
} }
check(bad.isEmpty, "a route from every corner to every place \(bad.prefix(3))")
for german in [false, true] {
    u = fresh(german); u.select(.nav); let nav = u.navigation
    let goal = map.places.first { $0.kind == .hotel }!
    nav.choose(goal); nav.start(u); check(nav.route != nil && nav.screen == .map, "guidance starts")
    var said: [String] = [], jump = 0.0, last = nav.spot, clock = 0.0
    while !nav.arrived && clock < 1200 { u.step(1.0 / 60); clock += 1.0 / 60; said += u.takeSpeech(); jump = max(jump, (nav.spot - last).length); last = nav.spot }
    check(nav.arrived && (nav.spot - map.nodes[goal.node]).length < 5, "arrives after \(Int(clock)) s"); check(jump < 1, String(format: "drives without jumps (%.2f m)", jump)); check(nav.speed < 0.5, "and stands still")
    print("      ", said.joined(separator: " | "))
}
// Memory
u = fresh(); pair(u); u.turnLeft(5); u.temperature(.driver, 2); let saved = u.remember(), back = try! JSONDecoder().decode(HeadUnitMemory.self, from: JSONEncoder().encode(saved))
check(back.volume == saved.volume && back.climate.left == saved.climate.left && back.connected == saved.connected, "remembers everything")

// Anybody pressing anything in any order must never break it.
struct Dice: RandomNumberGenerator { var s: UInt64; mutating func next() -> UInt64 { s = s &* 6364136223846793005 &+ 1442695040888963407; var x = s; x ^= x >> 33; x = x &* 0xff51afd7ed558ccd; x ^= x >> 33; return x } }
var dice = Dice(s: 7), presses = 0
for game in 0..<40 {
    u = fresh(game % 2 == 0)
    for _ in 0..<4000 {
        presses += 1
        let i = Int.random(in: -3...14, using: &dice), nav = u.navigation, seat: HeadUnit.Seat = i % 2 == 0 ? .driver : .passenger
        switch Int.random(in: 0..<60, using: &dice) {
        case 0: u.pushLeft(); if u.power == .booting { run(u, 3); u.accept() }
        case 1: u.turnLeft(i); case 2...4: u.turnRight(i); case 5...7: u.pushRight()
        case 8...12: u.select([.radio, .player, .controls, .climate, .nav, .phone, .settings][abs(i) % 7])
        case 13: u.back(); case 14: u.close(); case 15...20: u.tapRow(i); case 21: u.scroll(i)
        case 22: u.tapPreset(abs(i) % 12); case 23: u.storePreset(abs(i) % 12); case 24: u.seek(i < 5 ? -1 : 1)
        case 25: u.select([Band.fm, .mw, .lw, .sw, .dab][abs(i) % 5]); case 26: u.show(.tune); case 27: if (0...9).contains(i) { u.type(i) }; case 28: u.enterTyped()
        case 29: u.choose(Source.allCases[abs(i) % 5]); case 30: u.skip(i < 5 ? -1 : 1); case 31: u.openLibrary(abs(i) % 6); case 32: u.search(["", "a", "zz", "Notte"][abs(i) % 4]); case 33: u.jump(to: "M")
        case 34: u.toggleShuffle(); case 35: u.useDiscSlot(); case 36: u.useCardSlot(); case 37: u.eject()
        case 38: u.temperature(seat, i); case 39: u.setFan(i); case 40: u.toggleHeat(seat); case 41: u.pressMaxAC(); case 42: u.screenOff()
        case 43: u.startPairing(); run(u, 4.2); case 44: u.finishPairing(favourite: i > 3); case 45: if u.phoneReady { u.dial(Contact.book[abs(i) % Contact.book.count]) }; case 46: u.ring(Contact.book[abs(i) % Contact.book.count])
        case 47: u.answer(); case 48: u.ignore(); case 49: u.hangUp(); case 50: u.openMessages(); case 51: u.openRecents(abs(i) % 4)
        case 52: nav.choose(map.places[abs(i) % map.places.count]); case 53: nav.start(u); case 54: nav.detour(u); case 55: nav.open([.whereTo(0), .turns, .converter, .poi, .saved, .trip, .homeSetup][abs(i) % 7]); case 56: nav.key(["7", "÷", "0", "=", ".", "⌫", "C"][abs(i) % 7]); case 57: nav.back(); case 58: nav.goHome(german: true)
        default: u.wake(); if u.power == .disclaimer { u.accept() }
        }
        run(u, 0.1)
        _ = u.visible; _ = u.sourceText; _ = u.countText; _ = nav.banner(u); _ = u.label(u.frequency)
        let rows = u.rows
        if u.power == .off { continue }              // nothing on a dark screen can be pressed
        if u.cursor < 0 || u.top < 0 || !nav.spot.x.isFinite || !u.position.isFinite || (!rows.isEmpty && u.cursor >= rows.count) { check(false, "game \(game): lost its place on \(u.page), line \(u.cursor) of \(rows.count), \(u.power) \(nav.screen) popup \(String(describing: u.popup))"); break }
    }
}
check(true, "\(presses) random presses")
print(failures == 0 ? "\nAll checks passed" : "\n\(failures) checks FAILED"); exit(failures == 0 ? 0 : 1)
