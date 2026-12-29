import SwiftUI
import CoreText

/// The Ghibli's instrument, laid out in the pixel grid of its reference photo enlarged
/// four times: 270° sweep, 0-8000 rpm, red from 6500.
enum GhibliDial {
    static let view = CGPoint(x: 972, y: 923)          // what the view is centred on
    static let extent: CGFloat = 1800
    static let hub = CGPoint(x: 845, y: 988)
    static let beltLamp = CGPoint(x: 1006, y: 822)

    static func angle(rpm: Double) -> Double { 225 - rpm * 0.03375 }
    static func point(_ rpm: Double, _ r: CGFloat) -> CGPoint {
        let a = angle(rpm: rpm) * .pi / 180
        return CGPoint(x: hub.x + cos(a) * r, y: hub.y - sin(a) * r)
    }
    static func inDialSpace(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let k = size.width / extent
        ctx.scaleBy(x: k, y: k)
        ctx.translateBy(x: extent / 2 - view.x, y: extent / 2 - view.y)
    }
}

struct GhibliDialView: View {
    let rpm: Double
    /// Seatbelt light; during cranking every lamp comes on as a check.
    let beltLamp: Bool
    let lampCheck: Bool

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let k = side / GhibliDial.extent
            let pivot = UnitPoint(x: 0.5 + (GhibliDial.hub.x - GhibliDial.view.x) / GhibliDial.extent,
                                  y: 0.5 + (GhibliDial.hub.y - GhibliDial.view.y) / GhibliDial.extent)
            let turn = Angle.degrees(-GhibliDial.angle(rpm: rpm))
            ZStack {
                Face().equatable()
                Lamps(belt: beltLamp, check: lampCheck).equatable()
                Needle(shadow: true).equatable().rotationEffect(turn, anchor: pivot)
                    .blur(radius: 12 * k).offset(x: 14 * k, y: 30 * k).opacity(0.6)
                Needle(shadow: false).equatable().rotationEffect(turn, anchor: pivot)
                Reflections().equatable()
            }
            .frame(width: side, height: side)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel("Rev counter")
        .accessibilityValue("\(Int((rpm / 50).rounded()) * 50) revolutions per minute")
    }

    // MARK: Face

    private struct Face: View, Equatable {
        var body: some View {
            Canvas { ctx, size in
                GhibliDial.inDialSpace(&ctx, size)
                cowl(&ctx)
                disc(&ctx)
                scale(&ctx)
            }
        }

        /// Satin metal surround: round on the left, drawn out to a soft corner on the right.
        private func cowl(_ ctx: inout GraphicsContext) {
            let ring = closedCurve(stride(from: 0.0, to: 360, by: 15).map { a in
                let off = (a > 180 ? a - 360 : a) + 38          // the corner points up and right
                let r = 826 + 82 * exp(-pow(off / 40, 2)) + 14 * exp(-pow((a - 90) / 40, 2))
                return (950 + r * cos(a * .pi / 180), 926 + r * sin(a * .pi / 180))
            })
            ctx.fill(ring, with: .linearGradient(Gradient(colors: [Color(7, 9, 11), Color(3, 4, 5), Color(26, 34, 37)]),
                                                 startPoint: CGPoint(x: 700, y: 60), endPoint: CGPoint(x: 1650, y: 1500)))
            ctx.stroke(ring, with: .color(Color(18, 22, 24)), lineWidth: 104)
            ctx.stroke(ring, with: .conicGradient(Gradient(stops: [
                .init(color: Color(150, 172, 177), location: 0), .init(color: Color(226, 238, 242), location: 0.10),
                .init(color: Color(247, 252, 255), location: 0.24), .init(color: Color(206, 224, 232), location: 0.38),
                .init(color: Color(240, 250, 252), location: 0.47), .init(color: Color(214, 226, 220), location: 0.56),
                .init(color: Color(146, 160, 157), location: 0.66), .init(color: Color(112, 128, 128), location: 0.76),
                .init(color: Color(126, 146, 149), location: 0.88), .init(color: Color(150, 172, 177), location: 1)
            ]), center: CGPoint(x: 960, y: 920), angle: .zero), lineWidth: 88)
            // Rounded profile: darker towards both edges, a soft highlight along the crown.
            ctx.drawLayer { l in
                l.clip(to: ring.strokedPath(StrokeStyle(lineWidth: 90)))
                l.addFilter(.blur(radius: 12))
                l.stroke(ring.strokedPath(StrokeStyle(lineWidth: 92)), with: .color(Color(30, 42, 46).opacity(0.75)), lineWidth: 26)
                l.stroke(ring, with: .color(.white.opacity(0.28)), lineWidth: 20)
            }
        }

        private func disc(_ ctx: inout GraphicsContext) {
            let c = GhibliDial.hub
            ctx.fill(circle(c, 690), with: .color(Color(9, 11, 13)))
            // Thin inner ring that catches the light on the right.
            ctx.stroke(circle(c, 652), with: .conicGradient(Gradient(stops: [
                .init(color: Color(168, 186, 182), location: 0), .init(color: Color(120, 136, 134), location: 0.10),
                .init(color: Color(66, 78, 80), location: 0.20), .init(color: Color(38, 46, 50), location: 0.45),
                .init(color: Color(24, 30, 34), location: 0.70), .init(color: Color(70, 82, 82), location: 0.85),
                .init(color: Color(168, 186, 182), location: 1)
            ]), center: c, angle: .zero), lineWidth: 34)
            let face = circle(c, 637)
            ctx.fill(face, with: .linearGradient(Gradient(stops: [
                .init(color: Color(15, 21, 38), location: 0), .init(color: Color(20, 32, 68), location: 0.35),
                .init(color: Color(26, 46, 100), location: 0.65), .init(color: Color(41, 74, 142), location: 1)
            ]), startPoint: CGPoint(x: 560, y: 380), endPoint: CGPoint(x: 960, y: 1620)))
            ctx.drawLayer { l in
                l.clip(to: face)
                l.addFilter(.blur(radius: 40))
                l.stroke(circle(CGPoint(x: c.x, y: c.y + 22), 660), with: .color(.black.opacity(0.75)), lineWidth: 80)
            }
            ctx.fill(circle(c, 112), with: .radialGradient(Gradient(colors: [Color(4, 6, 10), Color(6, 9, 18), Color(15, 24, 52)]),
                                                           center: c, startRadius: 0, endRadius: 114))
        }

        private func scale(_ ctx: inout GraphicsContext) {
            func bar(_ rpm: Double, _ r0: CGFloat, _ r1: CGFloat, _ w: CGFloat) -> Path {
                var p = Path()
                p.move(to: GhibliDial.point(rpm, r0))
                p.addLine(to: GhibliDial.point(rpm, r1))
                return p.strokedPath(StrokeStyle(lineWidth: w))
            }
            func arc(_ from: Double, _ to: Double) -> Path {
                var p = Path()
                p.addArc(center: GhibliDial.hub, radius: 604, startAngle: .degrees(-GhibliDial.angle(rpm: from)),
                         endAngle: .degrees(-GhibliDial.angle(rpm: to)), clockwise: false)
                return p.strokedPath(StrokeStyle(lineWidth: 36))
            }
            var red = Path()
            for (a, b) in [(6500.0, 6665.0), (6745, 6895), (7120, 7270), (7350, 7930)] { red.addPath(arc(a, b)) }
            ctx.fill(red, with: .color(Color(217, 45, 34)))

            var white = Path()
            for i in 0..<24 where i % 3 != 0 && i < 20 { white.addPath(bar(Double(i) * 1000 / 3, 594, 622, 13)) }
            // The raised blocks look longer towards the right, as on the original.
            let inner: [CGFloat] = [598, 598, 592, 576, 572, 566, 562, 560, 562]
            let outer: [CGFloat] = [640, 640, 642, 650, 652, 658, 664, 666, 662]
            var blocks = Path()
            for i in 0...8 { blocks.addPath(bar(Double(i) * 1000, inner[i], outer[i], 42)) }
            ctx.fill(blocks.applying(.init(translationX: 5, y: 9)), with: .color(.black.opacity(0.55)))
            ctx.drawLayer { l in
                l.addFilter(.blur(radius: 13))
                l.fill(blocks, with: .color(Color(190, 200, 255).opacity(0.55)))
            }
            ctx.fill(white, with: .color(Color(232, 238, 250)))
            ctx.fill(blocks, with: .color(Color(247, 248, 255)))

            let radius: [CGFloat] = [476, 474, 474, 472, 462, 456, 456, 466, 476]
            for i in 0...8 {
                let at = GhibliDial.point(Double(i) * 1000, radius[i])
                ctx.fill(sportNumeral("\(i)", centre: at, height: 80), with: .color(Color(226, 235, 250)))
            }
            let ink = GraphicsContext.Shading.color(Color(214, 224, 240))
            ctx.fill(sportNumeral("rpm", centre: CGPoint(x: 446, y: 1188), height: 34, slant: 0), with: ink)
            ctx.fill(sportNumeral("x1000", centre: CGPoint(x: 440, y: 1236), height: 32, slant: 0), with: ink)
            ctx.fill(trident(centre: CGPoint(x: 828, y: 750), height: 128), with: .color(Color(222, 232, 248)))
        }
    }

    // MARK: Warning lamps

    private struct Lamps: View, Equatable {
        let belt: Bool, check: Bool
        private static let items: [(String, CGFloat, CGFloat, CGFloat, Color)] = [
            ("figure.seated.seatbelt", GhibliDial.beltLamp.x, GhibliDial.beltLamp.y, 112, Color(255, 62, 84)),
            ("autostartstop", 655, 826, 84, Color(80, 220, 120)),
            ("parkinglight.fill", 652, 992, 84, Color(80, 220, 120)),
            ("headlight.low.beam.fill", 662, 1172, 88, Color(80, 220, 120)),
            ("exclamationmark.brakesignal", 842, 1246, 92, Color(255, 62, 60)),
            ("engine.combustion.fill", 1016, 1172, 92, Color(255, 176, 40))
        ]
        var body: some View {
            Canvas { ctx, size in
                GhibliDial.inDialSpace(&ctx, size)
                for (i, lamp) in Self.items.enumerated() {
                    let on = check || (i == 0 && belt)
                    var icon = ctx.resolve(Image(systemName: lamp.0))
                    icon.shading = .color(on ? lamp.4 : Color(6, 9, 20).opacity(0.55))
                    let k = lamp.3 / max(icon.size.width, icon.size.height)
                    let r = CGRect(x: lamp.1 - icon.size.width * k / 2, y: lamp.2 - icon.size.height * k / 2,
                                   width: icon.size.width * k, height: icon.size.height * k)
                    if on {
                        var glow = ctx
                        glow.addFilter(.blur(radius: 16))
                        glow.opacity = 0.6
                        glow.draw(icon, in: r)
                    }
                    ctx.draw(icon, in: r)
                }
            }
        }
    }

    // MARK: Needle

    private struct Needle: View, Equatable {
        let shadow: Bool
        var body: some View {
            Canvas { ctx, size in
                GhibliDial.inDialSpace(&ctx, size)
                ctx.translateBy(x: GhibliDial.hub.x, y: GhibliDial.hub.y)
                var blade = Path()
                blade.addLines([CGPoint(x: -276, y: 2), CGPoint(x: -110, y: -21), CGPoint(x: 90, y: -25), CGPoint(x: 596, y: -15),
                                CGPoint(x: 606, y: 0), CGPoint(x: 596, y: 15), CGPoint(x: 90, y: 25), CGPoint(x: -110, y: 21)])
                blade.closeSubpath()
                if shadow { return ctx.fill(blade, with: .color(.black)) }
                ctx.fill(blade, with: .linearGradient(Gradient(stops: [
                    .init(color: Color(172, 188, 190), location: 0), .init(color: Color(92, 106, 110), location: 0.22),
                    .init(color: Color(38, 46, 50), location: 0.50), .init(color: Color(74, 88, 92), location: 0.74),
                    .init(color: Color(150, 166, 168), location: 1)
                ]), startPoint: CGPoint(x: 0, y: -24), endPoint: CGPoint(x: 0, y: 24)))
                // Light guide down the middle, then the red tip.
                var slot = Path()
                slot.addLines([CGPoint(x: 118, y: -9), CGPoint(x: 440, y: -5), CGPoint(x: 440, y: 5), CGPoint(x: 118, y: 9)])
                slot.closeSubpath()
                ctx.fill(slot, with: .color(Color(16, 20, 24)))
                ctx.stroke(slot, with: .color(Color(226, 236, 238).opacity(0.85)), lineWidth: 3.5)
                let tip = Path(roundedRect: CGRect(x: 456, y: -11, width: 128, height: 22), cornerRadius: 10)
                var glow = ctx
                glow.addFilter(.blur(radius: 12))
                glow.fill(tip, with: .color(Color(255, 40, 40).opacity(0.5)))
                ctx.fill(tip, with: .linearGradient(Gradient(colors: [Color(238, 92, 84), Color(206, 34, 34)]),
                                                    startPoint: CGPoint(x: 0, y: -11), endPoint: CGPoint(x: 0, y: 11)))
            }
        }
    }

    // MARK: Glass

    private struct Reflections: View, Equatable {
        var body: some View {
            Canvas { ctx, size in
                GhibliDial.inDialSpace(&ctx, size)
                ctx.clip(to: circle(GhibliDial.hub, 637))
                ctx.addFilter(.blur(radius: 16))
                var a = Path()                          // band falling from the upper left
                a.move(to: CGPoint(x: 340, y: 470))
                a.addQuadCurve(to: CGPoint(x: 1050, y: 1130), control: CGPoint(x: 900, y: 700))
                a.addQuadCurve(to: CGPoint(x: 300, y: 600), control: CGPoint(x: 800, y: 790))
                a.closeSubpath()
                ctx.fill(a, with: .color(Color(150, 180, 220).opacity(0.17)))
                var b = Path()                          // tall band on the right
                b.move(to: CGPoint(x: 960, y: 380))
                b.addQuadCurve(to: CGPoint(x: 1080, y: 1640), control: CGPoint(x: 1110, y: 1000))
                b.addLine(to: CGPoint(x: 1270, y: 1600))
                b.addQuadCurve(to: CGPoint(x: 1110, y: 400), control: CGPoint(x: 1250, y: 960))
                b.closeSubpath()
                ctx.fill(b, with: .linearGradient(Gradient(colors: [Color(150, 180, 220).opacity(0.10), Color(190, 208, 214).opacity(0.24)]),
                                                  startPoint: CGPoint(x: 1050, y: 400), endPoint: CGPoint(x: 1150, y: 1600)))
            }
            .allowsHitTesting(false)
        }
    }
}

// MARK: - Shapes

/// Smooth closed curve through the given points (Catmull-Rom).
func closedCurve(_ pts: [(CGFloat, CGFloat)]) -> Path {
    let p = pts.map { CGPoint(x: $0.0, y: $0.1) }, n = p.count
    var path = Path()
    path.move(to: p[0])
    for i in 0..<n {
        let a = p[(i + n - 1) % n], b = p[i], c = p[(i + 1) % n], d = p[(i + 2) % n]
        path.addCurve(to: c, control1: CGPoint(x: b.x + (c.x - a.x) / 6, y: b.y + (c.y - a.y) / 6),
                      control2: CGPoint(x: c.x - (d.x - b.x) / 6, y: c.y - (d.y - b.y) / 6))
    }
    path.closeSubpath()
    return path
}

/// Wide, slanted sans lettering.
func sportNumeral(_ text: String, centre: CGPoint, height: CGFloat, slant: CGFloat = 0.21) -> Path {
    #if canImport(UIKit)
    let font = UIFont.systemFont(ofSize: 200, weight: .bold, width: .init(0.14)) as CTFont
    #else
    let font = NSFont.systemFont(ofSize: 200, weight: .bold, width: .init(0.14)) as CTFont
    #endif
    let raw = dinPath(text, font: font), k = height / (CTFontGetCapHeight(font))
    let b = raw.boundingRect
    // Centre horizontally on the ink, vertically on the capital height.
    return raw.applying(CGAffineTransform(translationX: -b.midX, y: CTFontGetCapHeight(font) / 2)
        .concatenating(CGAffineTransform(a: k, b: 0, c: -slant * k, d: k, tx: centre.x, ty: centre.y)))
}

/// A simple three-pronged spear.
func trident(centre: CGPoint, height h: CGFloat) -> Path {
    var p = Path()
    func add(_ pts: [(CGFloat, CGFloat)]) { p.addLines(pts.map { CGPoint(x: $0.0, y: $0.1) }); p.closeSubpath() }
    add([(0, -0.5), (0.055, -0.36), (0.022, -0.36), (0.022, 0.16), (-0.022, 0.16), (-0.022, -0.36), (-0.055, -0.36)])
    for s: CGFloat in [-1, 1] {
        add([(s * 0.38, -0.36), (s * 0.24, -0.30), (s * 0.285, -0.275), (s * 0.25, 0.05), (s * 0.02, 0.10), (s * 0.02, 0.17),
             (s * 0.31, 0.12), (s * 0.335, -0.27), (s * 0.375, -0.255)])
    }
    add([(-0.12, 0.19), (0.12, 0.19), (0.12, 0.235), (-0.12, 0.235)])
    add([(-0.045, 0.255), (0.045, 0.255), (0.06, 0.5), (-0.06, 0.5)])
    return p.applying(CGAffineTransform(a: h, b: 0, c: 0, d: h, tx: centre.x, ty: centre.y))
}
