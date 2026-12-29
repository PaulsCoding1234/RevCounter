// Renders the instrument to a PNG on the Mac, to compare with the reference photo.
import SwiftUI
import AppKit
@MainActor func go() {
    let a = CommandLine.arguments, side = Double(a[2])!, icon = a.contains("icon"), ghibli = a.contains("ghibli")
    let v = ZStack { Color(red: 0.07, green: 0.055, blue: 0.045); Group { if ghibli { GhibliDialView(rpm: Double(a[3])!, beltLamp: true, lampCheck: false) } else { RevCounterView(rpm: Double(a[3])!) } }.padding(icon ? side * 0.045 : 0) }.frame(width: side, height: side)
    let r = ImageRenderer(content: v); r.scale = 1; r.isOpaque = true
    let rep = NSBitmapImageRep(cgImage: r.cgImage!)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[1]))
}
MainActor.assumeIsolated { go() }
