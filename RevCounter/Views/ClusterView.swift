import SwiftUI

/// The Ghibli's whole instrument cluster in the pixel grid of its reference photo
/// (1279 × 780). The two dials mirror each other about x = 648.
enum ClusterArt {
    static let frame = CGRect(x: -20, y: 178, width: 1336, height: 484)
    static let axis: CGFloat = 1296                    // x of a point plus x of its mirror image
    static let speedHub = CGPoint(x: 301.7, y: 436.8)
    static let tachHub = CGPoint(x: 994.3, y: 437)
    static let screen = CGRect(x: 440, y: 268, width: 416, height: 294)

    static let speedScale: Curve = [(0, 225), (20, 202.5), (40, 180), (60, 157.5), (80, 135), (100, 112.5), (130, 90),
                                    (160, 67.5), (190, 45), (220, 22.5), (250, 0), (280, -22.5), (310, -45), (316, -49.5)]
    static func angle(kmh: Double) -> Double { Engine.interpolate(kmh, speedScale) }
    static func angle(rpm: Double) -> Double { 225 - rpm * 0.03375 }
    static func point(_ hub: CGPoint, _ degrees: Double, _ r: CGFloat) -> CGPoint {
        CGPoint(x: hub.x + cos(degrees * .pi / 180) * r, y: hub.y - sin(degrees * .pi / 180) * r)
    }
    static func enter(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let k = size.width / frame.width
        ctx.scaleBy(x: k, y: k)
        ctx.translateBy(x: -frame.minX, y: -frame.minY)
    }

    /// Centre line of the left surround: a circle drawn out to a soft corner on the outside.
    static let surround: Path = closedCurve([
        (690, 45), (880, 78), (1050, 155), (1190, 268), (1290, 420), (1342, 600), (1350, 765), (1312, 935), (1232, 1085),
        (1100, 1204), (930, 1280), (740, 1310), (540, 1288), (350, 1222), (190, 1112), (90, 950), (24, 760), (-14, 560),
        (-22, 440), (6, 338), (82, 254), (300, 141), (500, 72)
    ].map { ($0.0 / 2.917, $0.1 / 2.917 + 190) })
    static let mirror = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: axis, ty: 0)

    static let lamps: [(lamp: Lamp, x: CGFloat, y: CGFloat, size: CGFloat, symbol: String, lit: Color)] = [
        (.engine, 258.8, 394.7, 27, "engine.combustion.fill", amber), (.escOff, 345.6, 394, 27, "car.rear.and.tire.marks.off", amber),
        (.left, 240, 437.5, 25, "arrowshape.left.fill", green), (.esc, 349, 437.5, 26, "car.rear.and.tire.marks", amber),
        (.abs, 341, 482, 28, "abs.brakesignal", amber), (.security, 297.6, 501, 11, "circle.fill", red),
        (.highBeam, 255.4, 484, 27, "headlight.high.beam.fill", Color(70, 140, 255)),
        (.stopStart, 946.4, 395.7, 26, "autostartstop", green), (.belt, 1033.8, 395.7, 29, "figure.seated.seatbelt", red),
        (.position, 943, 437.5, 27, "parkinglight.fill", green), (.right, 1052, 437.5, 25, "arrowshape.right.fill", green),
        (.lowBeam, 948, 483, 27, "headlight.low.beam.fill", green), (.brakes, 992.7, 501, 28, "exclamationmark.brakesignal", red),
        (.airbag, 1035, 483, 28, "figure.seated.side.airbag.on", red)
    ]
    static let green = Color(70, 232, 120), amber = Color(255, 176, 40), red = Color(255, 58, 72)
}

/// Dials, centre screen and warning lamps. `act` runs a command on the car.
struct ClusterView: View {
    typealias Command = (Cluster, inout Drivetrain) -> Void
    let cluster: Cluster
    let tach: () -> Double
    let beltLamp: () -> Bool
    let engineRunning: Bool
    let act: (@escaping Command) -> Void
    let tapLamp: (Lamp) -> Void

    var body: some View {
        GeometryReader { g in
            let k = g.size.width / ClusterArt.frame.width
            let lit = cluster.illuminated, night = cluster.night, power = cluster.power
            let shade = night ? Color(white: 0.34) : .white
            ZStack(alignment: .topLeading) {
                CentreScreen(cluster: cluster, k: k)
                    .frame(width: ClusterArt.screen.width * k, height: ClusterArt.screen.height * k)
                    .offset(x: (ClusterArt.screen.minX - ClusterArt.frame.minX) * k, y: (ClusterArt.screen.minY - ClusterArt.frame.minY) * k)
                Group {
                    Surfaces().equatable().colorMultiply(shade)
                    Glow().equatable().opacity(lit ? cluster.brightness * (night ? 0.72 : 0.75) : 0)
                    Printing(halo: false).equatable()
                        .opacity(lit ? 0.55 + 0.45 * cluster.brightness : power ? (night ? 0.34 : 1) : (night ? 0.16 : 0.5))
                    Printing(halo: true).equatable().opacity(lit ? cluster.brightness : power && !night ? 0.35 : 0)
                }
                .animation(.easeInOut(duration: 0.5), value: lit)
                .animation(.easeInOut(duration: 0.8), value: night)
                .animation(.easeInOut(duration: 0.4), value: power)
                .animation(.easeInOut(duration: 0.2), value: cluster.brightness)
                .allowsHitTesting(false)
                LampLayer(cluster: cluster, beltLamp: beltLamp, engineRunning: engineRunning, k: k, tapLamp: tapLamp)
                NeedleLayer(hub: ClusterArt.speedHub, angle: { ClusterArt.angle(kmh: cluster.speedNeedle) }, dim: night && !lit)
                NeedleLayer(hub: ClusterArt.tachHub, angle: { ClusterArt.angle(rpm: tach()) }, dim: night && !lit)
                Glass().equatable().opacity(night ? 0.12 : 1).allowsHitTesting(false)
            }
        }
        .aspectRatio(ClusterArt.frame.width / ClusterArt.frame.height, contentMode: .fit)
    }
}

// MARK: - Solid parts

/// Surrounds, funnels and dial faces.
private struct Surfaces: View, Equatable {
    var body: some View {
        Canvas { ctx, size in
            ClusterArt.enter(&ctx, size)
            for right in [false, true] {
                var c = ctx
                if right { c.concatenate(ClusterArt.mirror) }
                surround(&c)
                face(&ctx, right ? ClusterArt.tachHub : ClusterArt.speedHub, light: right ? 180 : 0)
            }
        }
    }

    private func surround(_ c: inout GraphicsContext) {
        let ring = ClusterArt.surround
        c.fill(ring, with: .linearGradient(Gradient(colors: [Color(26, 30, 28), Color(12, 14, 14), Color(3, 4, 5)]),
                                           startPoint: CGPoint(x: 20, y: 560), endPoint: CGPoint(x: 330, y: 300)))
        c.stroke(ring, with: .color(Color(10, 12, 13)), lineWidth: 29)
        c.stroke(ring, with: .conicGradient(Gradient(stops: [
            .init(color: Color(212, 222, 216), location: 0), .init(color: Color(226, 240, 244), location: 0.10),
            .init(color: Color(240, 250, 253), location: 0.24), .init(color: Color(214, 232, 240), location: 0.40),
            .init(color: Color(176, 196, 204), location: 0.52), .init(color: Color(120, 134, 136), location: 0.62),
            .init(color: Color(132, 140, 134), location: 0.74), .init(color: Color(150, 164, 156), location: 0.86),
            .init(color: Color(212, 222, 216), location: 1)
        ]), center: CGPoint(x: 240, y: 425), angle: .zero), lineWidth: 23)
        c.drawLayer { l in
            l.clip(to: ring.strokedPath(StrokeStyle(lineWidth: 24)))
            l.addFilter(.blur(radius: 3))
            l.stroke(ring.strokedPath(StrokeStyle(lineWidth: 25)), with: .color(Color(24, 34, 38).opacity(0.75)), lineWidth: 7)
            l.stroke(ring, with: .color(.white.opacity(0.30)), lineWidth: 5)
        }
    }

    private func face(_ ctx: inout GraphicsContext, _ hub: CGPoint, light: Double) {
        ctx.fill(circle(CGPoint(x: hub.x, y: hub.y + 3), 178), with: .color(Color(6, 7, 8)))
        // Thin ring that catches the light on the outer side.
        ctx.stroke(circle(hub, 162), with: .conicGradient(Gradient(stops: [
            .init(color: Color(30, 36, 38), location: 0), .init(color: Color(54, 62, 62), location: 0.20),
            .init(color: Color(150, 160, 146), location: 0.42), .init(color: Color(196, 200, 168), location: 0.50),
            .init(color: Color(120, 128, 116), location: 0.58), .init(color: Color(36, 42, 44), location: 0.76),
            .init(color: Color(30, 36, 38), location: 1)
        ]), center: hub, angle: .degrees(light)), lineWidth: 11)
        let disc = circle(hub, 157)
        ctx.fill(disc, with: .linearGradient(Gradient(stops: [
            .init(color: Color(17, 27, 52), location: 0), .init(color: Color(28, 48, 92), location: 0.35),
            .init(color: Color(38, 66, 122), location: 0.68), .init(color: Color(52, 90, 156), location: 1)
        ]), startPoint: CGPoint(x: hub.x, y: hub.y - 157), endPoint: CGPoint(x: hub.x, y: hub.y + 157)))
        ctx.drawLayer { l in
            l.clip(to: disc)
            l.addFilter(.blur(radius: 9))
            l.stroke(circle(CGPoint(x: hub.x, y: hub.y + 5), 162), with: .color(.black.opacity(0.7)), lineWidth: 19)
        }
        ctx.fill(circle(hub, 29), with: .radialGradient(Gradient(colors: [Color(3, 4, 7), Color(6, 9, 18), Color(14, 23, 46)]),
                                                        center: hub, startRadius: 0, endRadius: 30))
    }
}

/// Blue-white light spilling over the faces when the lights are on.
private struct Glow: View, Equatable {
    var body: some View {
        Canvas { ctx, size in
            ClusterArt.enter(&ctx, size)
            for hub in [ClusterArt.speedHub, ClusterArt.tachHub] {
                let disc = circle(hub, 157)
                ctx.fill(disc, with: .radialGradient(Gradient(stops: [
                    .init(color: Color(20, 46, 130).opacity(0.75), location: 0.15), .init(color: Color(30, 78, 210).opacity(0.75), location: 0.7),
                    .init(color: Color(66, 130, 255).opacity(0.95), location: 1)
                ]), center: hub, startRadius: 0, endRadius: 157))
                ctx.drawLayer { l in
                    l.addFilter(.blur(radius: 5))
                    l.stroke(circle(hub, 161), with: .color(Color(120, 176, 255)), lineWidth: 5)
                }
                ctx.fill(circle(hub, 29), with: .color(Color(3, 5, 12)))
                ctx.drawLayer { l in          // light on the inside of the surround
                    l.addFilter(.blur(radius: 14))
                    l.stroke(circle(hub, 184), with: .color(Color(60, 110, 255).opacity(0.35)), lineWidth: 14)
                }
            }
        }
    }
}

// MARK: - Printing

private struct Printing: View, Equatable {
    let halo: Bool
    var body: some View {
        Canvas { ctx, size in
            ClusterArt.enter(&ctx, size)
            if halo { ctx.addFilter(.blur(radius: 4.5)) }
            let ink = GraphicsContext.Shading.color(halo ? Color(176, 196, 255) : Color(240, 244, 255))
            var blocks = Path(), marks = Path(), text = Path(), red = Path()
            func bar(_ hub: CGPoint, _ a: Double, _ r0: CGFloat, _ r1: CGFloat, _ w: CGFloat) -> Path {
                var p = Path()
                p.move(to: ClusterArt.point(hub, a, r0))
                p.addLine(to: ClusterArt.point(hub, a, r1))
                return p.strokedPath(StrokeStyle(lineWidth: w))
            }

            // Speedometer
            let s = ClusterArt.speedHub
            let speeds = [0, 20, 40, 60, 80, 100, 130, 160, 190, 220, 250, 280, 310]
            let sIn: [CGFloat] = [146, 145, 145, 145, 145, 145, 144, 145, 146, 148, 148, 148, 146]
            let sOut: [CGFloat] = [167, 168, 168, 168, 168, 167, 165, 163, 161, 159, 159, 159, 161]
            for (i, v) in speeds.enumerated() {
                let a = ClusterArt.angle(kmh: Double(v))
                blocks.addPath(bar(s, a, sIn[i], sOut[i], 10.5))
                let r: CGFloat = i == 0 ? 120 : i == 6 ? 126 : i > 9 ? 113 : 116
                text.addPath(sportNumeral("\(v)", centre: ClusterArt.point(s, a, r), height: 15.5))
                guard i + 1 < speeds.count else { continue }
                for n in 1..<(v < 100 ? 2 : 3) {
                    let part = Double(n) / (v < 100 ? 2 : 3)
                    marks.addPath(bar(s, a - 22.5 * part, 144, 151, 3.2))
                }
            }
            text.addPath(sportNumeral("km/h", centre: CGPoint(x: 206, y: 506), height: 8.5))

            // Rev counter
            let t = ClusterArt.tachHub
            let tIn: [CGFloat] = [146, 148, 148, 146, 144, 145, 145, 145, 146]
            let tOut: [CGFloat] = [160, 159, 159, 161, 165, 167, 168, 168, 167]
            let tR: [CGFloat] = [120, 121, 120, 119, 116, 113, 113, 116, 118]
            for i in 0...8 {
                let a = ClusterArt.angle(rpm: Double(i) * 1000)
                blocks.addPath(bar(t, a, tIn[i], tOut[i], 10.5))
                text.addPath(sportNumeral("\(i)", centre: ClusterArt.point(t, a, tR[i]), height: 20.5))
            }
            for i in 1..<20 where i % 3 != 0 { marks.addPath(bar(t, ClusterArt.angle(rpm: Double(i) * 1000 / 3), 144, 151, 3.2)) }
            text.addPath(sportNumeral("rpm", centre: CGPoint(x: 889, y: 486), height: 8.5, slant: 0))
            text.addPath(sportNumeral("x1000", centre: CGPoint(x: 891, y: 498.5), height: 8, slant: 0))
            for (from, to) in [(6500.0, 6665.0), (6745, 6895), (7120, 7270), (7350, 7930)] {
                var p = Path()
                p.addArc(center: t, radius: 148, startAngle: .degrees(-ClusterArt.angle(rpm: from)), endAngle: .degrees(-ClusterArt.angle(rpm: to)), clockwise: false)
                red.addPath(p.strokedPath(StrokeStyle(lineWidth: 9)))
            }

            for hub in [s, t] { text.addPath(trident(centre: CGPoint(x: hub.x - 2, y: 377.5), height: 32)) }
            if !halo { ctx.fill(blocks.applying(.init(translationX: 1.2, y: 2)), with: .color(.black.opacity(0.5))) }
            ctx.fill(red, with: .color(halo ? Color(255, 40, 30) : Color(222, 46, 36)))
            ctx.fill(marks, with: ink)
            ctx.fill(blocks, with: ink)
            ctx.fill(text, with: ink)
        }
    }
}

// MARK: - Warning lamps

private struct LampLayer: View {
    let cluster: Cluster
    let beltLamp: () -> Bool
    let engineRunning: Bool
    let k: CGFloat
    let tapLamp: (Lamp) -> Void

    var body: some View {
        let belt = beltLamp()
        ZStack(alignment: .topLeading) {
            ForEach(ClusterArt.lamps, id: \.lamp) { l in
                let on = cluster.isLit(l.lamp, engineRunning: engineRunning, beltLamp: belt)
                LampIcon(symbol: l.symbol, colour: l.lit, on: on, size: l.size * k).equatable()
                    .position(x: (l.x - ClusterArt.frame.minX) * k, y: (l.y - ClusterArt.frame.minY) * k)
                    .accessibilityElement()
                    .accessibilityLabel(Self.name(l.lamp))
                    .accessibilityValue(on ? "on" : "off")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { tapLamp(l.lamp) }
            }
        }
        .contentShape(Rectangle().path(in: hitArea(ClusterArt.speedHub)).union(Rectangle().path(in: hitArea(ClusterArt.tachHub))))
        // The lamps are small, so a tap goes to the nearest one.
        .gesture(SpatialTapGesture().onEnded { t in
            let p = CGPoint(x: t.location.x / k + ClusterArt.frame.minX, y: t.location.y / k + ClusterArt.frame.minY)
            let near = ClusterArt.lamps.map { ($0.lamp, hypot($0.x - p.x, $0.y - p.y)) }.min { $0.1 < $1.1 }!
            if near.1 < 38 { tapLamp(near.0) }
        })
    }

    private func hitArea(_ hub: CGPoint) -> CGRect {
        CGRect(x: (hub.x - 92 - ClusterArt.frame.minX) * k, y: (hub.y - 75 - ClusterArt.frame.minY) * k, width: 184 * k, height: 165 * k)
    }

    static func name(_ l: Lamp) -> String {
        switch l {
        case .engine: "Check engine light"
        case .escOff: "ESC off light"
        case .left: "Left signal light"
        case .esc: "ESC warning light"
        case .abs: "ABS warning light"
        case .highBeam: "High beam light"
        case .security: "Security light"
        case .stopStart: "Stop Start light"
        case .belt: "Seatbelt light"
        case .position: "Position lights light"
        case .right: "Right signal light"
        case .lowBeam: "Low beam light"
        case .brakes: "Brake warning light"
        case .airbag: "Airbag warning light"
        }
    }
}

private struct LampIcon: View, Equatable {
    let symbol: String, colour: Color, on: Bool, size: CGFloat
    var body: some View {
        Image(systemName: symbol)
            .resizable().scaledToFit()
            .foregroundStyle(on ? colour : Color(6, 10, 22).opacity(0.5))
            .frame(width: size, height: size)
            .shadow(color: on ? colour.opacity(0.75) : .clear, radius: size * 0.22)
    }
}

// MARK: - Needles

private struct NeedleLayer: View {
    let hub: CGPoint
    let angle: () -> Double
    let dim: Bool
    var body: some View {
        GeometryReader { g in
            let f = ClusterArt.frame, k = g.size.width / f.width
            // Each needle lives in its own small square, so moving it repaints little.
            let turn = Angle.degrees(-angle()), side = 330 * k
            ZStack {
                Blade(shadow: true).equatable().rotationEffect(turn).blur(radius: 3 * k).offset(x: 3 * k, y: 7 * k).opacity(0.6)
                Blade(shadow: false).equatable().rotationEffect(turn).colorMultiply(dim ? Color(white: 0.4) : .white)
            }
            .frame(width: side, height: side)
            .position(x: (hub.x - f.minX) * k, y: (hub.y - f.minY) * k)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private struct Blade: View, Equatable {
        let shadow: Bool
        var body: some View {
            Canvas { ctx, size in
                let k = size.width / 330
                ctx.scaleBy(x: k, y: k)
                ctx.translateBy(x: 165, y: 165)
                var blade = Path()
                blade.addLines([CGPoint(x: -66, y: 0.5), CGPoint(x: -26, y: -5.4), CGPoint(x: 22, y: -6.2), CGPoint(x: 149, y: -3.8),
                                CGPoint(x: 152, y: 0), CGPoint(x: 149, y: 3.8), CGPoint(x: 22, y: 6.2), CGPoint(x: -26, y: 5.4)])
                blade.closeSubpath()
                if shadow { return ctx.fill(blade, with: .color(.black)) }
                ctx.fill(blade, with: .linearGradient(Gradient(stops: [
                    .init(color: Color(214, 228, 230), location: 0), .init(color: Color(120, 136, 140), location: 0.24),
                    .init(color: Color(52, 62, 66), location: 0.50), .init(color: Color(110, 126, 130), location: 0.76),
                    .init(color: Color(196, 212, 214), location: 1)
                ]), startPoint: CGPoint(x: 0, y: -6), endPoint: CGPoint(x: 0, y: 6)))
                var slot = Path()
                slot.addLines([CGPoint(x: 29, y: -2.6), CGPoint(x: 112, y: -1.6), CGPoint(x: 112, y: 1.6), CGPoint(x: 29, y: 2.6)])
                slot.closeSubpath()
                ctx.fill(slot, with: .color(Color(18, 24, 30)))
                ctx.stroke(slot, with: .color(Color(232, 244, 248)), lineWidth: 1.2)
                let tip = Path(roundedRect: CGRect(x: 114, y: -2.8, width: 32, height: 5.6), cornerRadius: 2.5)
                var glow = ctx
                glow.addFilter(.blur(radius: 3))
                glow.fill(tip, with: .color(Color(255, 40, 40).opacity(0.7)))
                ctx.fill(tip, with: .linearGradient(Gradient(colors: [Color(246, 96, 90), Color(214, 34, 38)]),
                                                    startPoint: CGPoint(x: 0, y: -3), endPoint: CGPoint(x: 0, y: 3)))
            }
        }
    }
}

/// Daylight on the glass of the rev counter, as in the photo, and a hint of it on the left.
private struct Glass: View, Equatable {
    var body: some View {
        Canvas { ctx, size in
            ClusterArt.enter(&ctx, size)
            let h = ClusterArt.tachHub
            ctx.drawLayer { l in
                l.clip(to: circle(h, 157))
                l.addFilter(.blur(radius: 5))
                var a = Path()
                a.move(to: CGPoint(x: h.x - 124, y: h.y - 128))
                a.addQuadCurve(to: CGPoint(x: h.x + 50, y: h.y + 35), control: CGPoint(x: h.x + 14, y: h.y - 70))
                a.addQuadCurve(to: CGPoint(x: h.x - 134, y: h.y - 96), control: CGPoint(x: h.x - 11, y: h.y - 48))
                a.closeSubpath()
                l.fill(a, with: .color(Color(160, 190, 226).opacity(0.20)))
                var b = Path()
                b.move(to: CGPoint(x: h.x + 36, y: h.y - 150))
                b.addQuadCurve(to: CGPoint(x: h.x + 48, y: h.y + 160), control: CGPoint(x: h.x + 66, y: h.y + 3))
                b.addLine(to: CGPoint(x: h.x + 104, y: h.y + 150))
                b.addQuadCurve(to: CGPoint(x: h.x + 66, y: h.y - 145), control: CGPoint(x: h.x + 104, y: h.y - 7))
                b.closeSubpath()
                l.fill(b, with: .linearGradient(Gradient(colors: [Color(150, 180, 220).opacity(0.10), Color(206, 220, 220).opacity(0.26)]),
                                                startPoint: CGPoint(x: h.x, y: h.y - 150), endPoint: CGPoint(x: h.x, y: h.y + 160)))
            }
        }
    }
}
