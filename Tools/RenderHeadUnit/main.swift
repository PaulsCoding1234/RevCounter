// Renders pages of the touchscreen on the Mac: render-head-unit.sh out.png columns [en|de] [night] page page …
import SwiftUI
import AppKit
@MainActor func go() {
    let a = CommandLine.arguments, columns = Int(a[2])!, names = a.dropFirst(3).filter { !["en", "de", "night"].contains($0) }
    var pictures: [CGImage] = []
    for name in names {
        var m = HeadUnitMemory(german: a.contains("de"))
        m.settings["mode"] = a.contains("night") ? 1 : 0
        let u = HeadUnit(memory: m), n = u.navigation
        func wait(_ s: Double) { for _ in 0..<Int(s * 60) { u.step(1.0 / 60) } }
        func pair() { u.startPairing(); wait(4.1); u.finishPairing(favourite: true) }
        u.boot()
        if name != "boot" { wait(2.7) }
        if name != "boot" && name != "welcome" { u.accept() }
        switch name {
        case "boot", "welcome", "radio": break
        case "radiobig": u.toggleMap()
        case "am": u.toggleMap(); u.selectAM()
        case "dab": u.select(Band.dab)
        case "tune": u.show(.tune); u.type(1); u.type(0)
        case "presets": u.openBrowse()
        case "all": u.browseAll(true)
        case "balance", "equalizer", "speed", "cleanup", "surround": u.openAudio(); u.audioSection = ["balance", "equalizer", "speed", "cleanup", "surround"].firstIndex(of: name)!
        case "player": u.select(.player); wait(42)
        case "playermap": u.select(.player); u.togglePlayerMap()
        case "nobluetooth": u.choose(.bluetooth)
        case "source": u.select(.player); u.show(.source)
        case "tracks": u.select(.player); u.show(.tracks)
        case "library": u.select(.player); u.openLibrary()
        case "info": u.select(.player); u.toggleInfo()
        case "keyboard": u.select(.player); u.openLibrary(); u.show(.search)
        case "jump": u.select(.player); u.openLibrary(); u.show(.jump)
        case "controls": u.select(.controls); u.toggleHeat(.driver)
        case "climate": u.select(.climate); u.temperature(.passenger, 1)
        case "climatemanual": u.select(.climate); u.setFan(4); u.setAir(2); u.temperature(.driver, 9)
        case "climateoff": u.select(.climate); u.pressClimatePower()
        case "rear": u.select(.climate); u.go(.rearClimate)
        case "nav": u.select(.nav)
        case "whereto": u.select(.nav); n.open(.whereTo(0))
        case "whereto2": u.select(.nav); n.open(.whereTo(1))
        case "navlist": u.select(.nav); n.open(.kind(.food))
        case "place": u.select(.nav); n.choose(n.streets.places[11])
        case "map", "map2d", "mapfar", "turns", "trip", "turning": u.select(.nav); n.choose(n.streets.places[11]); n.start(u); wait(name == "turning" ? 78 : 40)
            if name == "map2d" { n.cycleView() }; if name == "mapfar" { n.zoom(3) }; if name == "turns" { n.open(.turns) }; if name == "trip" { n.open(.trip) }
        case "tools": u.select(.nav); n.open(.tools)
        case "clocks": u.select(.nav); n.open(.clocks)
        case "calculator": u.select(.nav); n.open(.calculator)
        case "converter": u.select(.nav); n.open(.converter); n.key("4"); n.key("2")
        case "whereami": u.select(.nav); n.open(.whereAmI)
        case "navsettings": u.select(.nav); n.open(.settings)
        case "askpair": u.select(.phone)
        case "phone": u.select(.phone); u.dismiss()
        case "paired": u.select(.phone); pair()
        case "pairing": u.select(.phone); u.startPairing()
        case "call": u.select(.phone); pair(); u.dial(Contact.book[4]); wait(20)
        case "incoming": u.select(.phone); pair(); u.ring(Contact.book[1])
        case "phonebook": u.select(.phone); pair(); u.openPhonebook()
        case "messages": u.select(.phone); pair(); u.openMessages(); u.tapRow(4)
        case "dial": u.select(.phone); pair(); u.show(.dial); u.pressKey("0"); u.pressKey("3")
        case "devices": u.select(.phone); pair(); u.openDevices(false)
        case "settings": u.select(.settings)
        case "display": u.select(.settings); u.go(.settings(.display))
        case "language": u.select(.settings); u.go(.settings(.language))
        case "clock": u.select(.settings); u.go(.settings(.clock))
        case "safety": u.select(.settings); u.go(.settings(.safety))
        case "lights": u.select(.settings); u.go(.settings(.lights))
        case "doors": u.select(.settings); u.go(.settings(.doors))
        default: print("unknown page \(name)")
        }
        let r = ImageRenderer(content: TouchScreen(unit: u)); r.scale = 1; r.isOpaque = true
        pictures.append(r.cgImage!)
    }
    let rows = (pictures.count + columns - 1) / columns
    let c = CGContext(data: nil, width: columns * 810, height: rows * 610, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.setFillColor(CGColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: c.width, height: c.height))
    for (i, p) in pictures.enumerated() { c.draw(p, in: CGRect(x: i % columns * 810 + 5, y: c.height - (i / columns + 1) * 610 + 5, width: 800, height: 600)) }
    try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[1]))
}
MainActor.assumeIsolated { go() }
