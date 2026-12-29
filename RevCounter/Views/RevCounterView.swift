import SwiftUI

/// The instrument: printed dial, working clock, needle and glass.
struct RevCounterView: View {
    let rpm: Double

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let k = side / Dial.extent
            ZStack {
                DialFace().equatable()
                ClockHands()
                RevNeedle(rpm: rpm, k: k)
                HubCap().equatable()
                Glass().equatable()
            }
            .frame(width: side, height: side)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel("Rev counter")
        .accessibilityValue("\(Int((rpm / 50).rounded()) * 50) revolutions per minute")
    }
}

/// Maps drawing in photo coordinates onto the view.
private func inDialSpace(_ ctx: inout GraphicsContext, _ size: CGSize) {
    let k = size.width / Dial.extent
    ctx.scaleBy(x: k, y: k)
    ctx.translateBy(x: Dial.extent / 2 - Dial.centre.x, y: Dial.extent / 2 - Dial.centre.y)
}

// MARK: - Printed face

private struct DialFace: View, Equatable {
    var body: some View {
        Canvas { ctx, size in
            inDialSpace(&ctx, size)
            housing(&ctx)
            clockRecess(&ctx)
            printing(&ctx)
        }
    }

    private func housing(_ ctx: inout GraphicsContext) {
        let c = Dial.centre
        // Chrome trim ring, lit from the upper left and from below.
        ctx.fill(circle(c, 911), with: .color(Color(8, 6, 5)))
        ctx.stroke(circle(c, 894), with: .conicGradient(Gradient(colors: [
            Color(226, 224, 216), Color(240, 238, 230), Color(252, 251, 242), Color(236, 226, 208),
            Color(214, 192, 164), Color(226, 200, 170), Color(248, 220, 188), Color(214, 190, 166), Color(226, 224, 216)
        ]), center: c, angle: .zero), lineWidth: 21)
        ctx.stroke(circle(c, 904), with: .color(.black.opacity(0.55)), lineWidth: 5)
        ctx.stroke(circle(c, 883), with: .color(Color(70, 58, 48)), lineWidth: 4)

        // Deep black surround, stepped down to the face.
        ctx.fill(circle(c, 881), with: .linearGradient(
            Gradient(colors: [Color(5, 4, 4), Color(13, 11, 10), Color(36, 32, 30)]),
            startPoint: CGPoint(x: 700, y: 60), endPoint: CGPoint(x: 1250, y: 1800)))
        let face = circle(CGPoint(x: 903, y: 946), 851)
        ctx.fill(face, with: .linearGradient(Gradient(stops: [
            .init(color: Color(63, 49, 42), location: 0), .init(color: Color(46, 37, 33), location: 0.28),
            .init(color: Color(29, 25, 24), location: 0.55), .init(color: Color(26, 27, 30), location: 1)
        ]), startPoint: CGPoint(x: 230, y: 420), endPoint: CGPoint(x: 1450, y: 1500)))
        ctx.stroke(face, with: .color(.black.opacity(0.5)), lineWidth: 5)
        // Shadow the rim casts onto the top of the face.
        ctx.drawLayer { l in
            l.clip(to: face)
            l.addFilter(.blur(radius: 26))
            l.stroke(circle(CGPoint(x: 903, y: 966), 880), with: .color(.black.opacity(0.75)), lineWidth: 52)
        }
    }

    private func clockRecess(_ ctx: inout GraphicsContext) {
        let c = Dial.clockCentre
        ctx.fill(circle(c, 412), with: .linearGradient(
            Gradient(colors: [Color(34, 29, 27), Color(24, 24, 26)]),
            startPoint: CGPoint(x: 700, y: 1000), endPoint: CGPoint(x: 1100, y: 1780)))
        ctx.drawLayer { l in
            l.addFilter(.blur(radius: 5))
            l.stroke(circle(c, 410), with: .linearGradient(Gradient(stops: [
                .init(color: Color(8, 7, 6), location: 0), .init(color: Color(14, 12, 12), location: 0.55),
                .init(color: Color(74, 65, 63), location: 0.84), .init(color: Color(118, 101, 97), location: 1)
            ]), startPoint: CGPoint(x: 640, y: 1070), endPoint: CGPoint(x: 1200, y: 1690)), lineWidth: 17)
        }
    }

    private func printing(_ ctx: inout GraphicsContext) {
        // Red band, following the two slightly different arcs of the original.
        let oc = CGPoint(x: 852.3, y: 849.1), ic = CGPoint(x: 787.6, y: 814.5)
        func angle(_ c: CGPoint, _ x: CGFloat, _ y: CGFloat) -> Angle { .radians(Double(atan2(y - c.y, x - c.x))) }
        var red = Path()
        red.addArc(center: oc, radius: 819.7, startAngle: angle(oc, 1655, 683), endAngle: angle(oc, 1601, 1182), clockwise: false)
        red.addArc(center: ic, radius: 746.3, startAngle: angle(ic, 1473, 1108), endAngle: angle(ic, 1523, 694), clockwise: true)
        red.closeSubpath()
        ctx.fill(red, with: .linearGradient(Gradient(colors: [Color(218, 74, 46), .redZone, Color(198, 62, 40)]),
                                            startPoint: CGPoint(x: 1600, y: 680), endPoint: CGPoint(x: 1560, y: 1190)))

        var ink = Path()
        func bar(_ a: CGPoint, _ b: CGPoint, _ w: CGFloat) {
            var l = Path(); l.move(to: a); l.addLine(to: b)
            ink.addPath(l.strokedPath(StrokeStyle(lineWidth: w)))
        }
        for t in Dial.ticks + Dial.redTicks { bar(t.from, t.to, t.width) }
        for hour in 0..<12 {
            let a = Double(hour) * .pi / 6, major = hour % 3 == 0
            let d = CGVector(dx: sin(a), dy: -cos(a)), c = Dial.clockCentre
            let r0: CGFloat = major ? 284 : 312, r1: CGFloat = major ? 391 : 384
            bar(CGPoint(x: c.x + d.dx * r0, y: c.y + d.dy * r0), CGPoint(x: c.x + d.dx * r1, y: c.y + d.dy * r1), major ? 25 : 15)
        }
        for (s, b) in Dial.numerals { ink.addPath(slimPath(s, fitting: b, by: b.height > 100 ? 2.6 : 1.2)) }
        for (s, b) in Dial.captions { ink.addPath(dinPath(s, fitting: b, font: "DINAlternate-Bold")) }
        // Slight relief, as if the paint stands proud of the dial.
        ctx.fill(ink.applying(.init(translationX: 4, y: 6)), with: .color(.black.opacity(0.55)))
        ctx.fill(ink, with: .linearGradient(Gradient(colors: [Color(206, 190, 172), .print, Color(220, 217, 210)]),
                                            startPoint: CGPoint(x: 300, y: 200), endPoint: CGPoint(x: 1300, y: 1700)))
    }
}

// MARK: - Moving parts

private struct RevNeedle: View {
    let rpm: Double
    let k: CGFloat

    var body: some View {
        let angle = -Dial.angle(rpm: rpm)
        let pivot = UnitPoint(x: 0.5 + (Dial.hub.x - Dial.centre.x) / Dial.extent,
                              y: 0.5 + (Dial.hub.y - Dial.centre.y) / Dial.extent)
        ZStack {
            NeedleShape().fill(.black.opacity(0.55)).blur(radius: 14 * k)
                .rotationEffect(.degrees(angle), anchor: pivot)
                .offset(x: 26 * k, y: 40 * k)
            NeedleBody().equatable()
                .rotationEffect(.degrees(angle), anchor: pivot)
        }
    }

    struct NeedleShape: Shape {
        func path(in r: CGRect) -> Path {
            let k = r.width / Dial.extent
            return pointerPath(from: 60, to: 632, base: 22, tip: 8.5)
                .applying(CGAffineTransform(translationX: Dial.hub.x - Dial.centre.x + Dial.extent / 2,
                                            y: Dial.hub.y - Dial.centre.y + Dial.extent / 2)
                    .concatenating(CGAffineTransform(scaleX: k, y: k)))
        }
    }

    /// Two facets: a bright one and a shaded one, meeting on a ridge.
    struct NeedleBody: View, Equatable {
        var body: some View {
            Canvas { ctx, size in
                inDialSpace(&ctx, size)
                ctx.translateBy(x: Dial.hub.x, y: Dial.hub.y)
                let p = pointerPath(from: 60, to: 632, base: 22, tip: 8.5)
                ctx.fill(p, with: .linearGradient(Gradient(stops: [
                    .init(color: .needleDeep, location: 0), .init(color: Color(226, 164, 14), location: 0.34),
                    .init(color: .needleBright, location: 0.42), .init(color: Color(255, 222, 74), location: 0.8),
                    .init(color: Color(240, 186, 30), location: 1)
                ]), startPoint: CGPoint(x: 300, y: -20), endPoint: CGPoint(x: 300, y: 20)))
            }
        }
    }
}

private struct ClockHands: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 5)) { time in
            let parts = Calendar.current.dateComponents([.hour, .minute, .second], from: time.date)
            let minute = Double(parts.minute ?? 0) + Double(parts.second ?? 0) / 60
            let hour = Double((parts.hour ?? 0) % 12) + minute / 60
            Canvas { ctx, size in
                inDialSpace(&ctx, size)
                ctx.translateBy(x: Dial.clockCentre.x, y: Dial.clockCentre.y)
                hand(ctx, degrees: hour * 30 - 90, length: 236, base: 24, tip: 9, dim: true)
                hand(ctx, degrees: minute * 6 - 90, length: 344, base: 17, tip: 7, dim: false)
                ctx.drawLayer { l in
                    l.addFilter(.blur(radius: 18))
                    l.fill(circle(CGPoint(x: 34, y: 36), 88), with: .color(.black.opacity(0.7)))
                }
                ctx.fill(circle(.zero, 87), with: .linearGradient(
                    Gradient(colors: [Color(47, 42, 41), Color(25, 23, 24)]),
                    startPoint: CGPoint(x: -50, y: -80), endPoint: CGPoint(x: 50, y: 80)))
                ctx.stroke(circle(.zero, 86), with: .linearGradient(
                    Gradient(colors: [Color(84, 76, 72).opacity(0.8), .black.opacity(0.6)]),
                    startPoint: CGPoint(x: -50, y: -80), endPoint: CGPoint(x: 50, y: 80)), lineWidth: 3)
            }
        }
    }

    private func hand(_ ctx: GraphicsContext, degrees: Double, length: CGFloat, base: CGFloat, tip: CGFloat, dim: Bool) {
        let p = pointerPath(from: 40, to: length, base: base, tip: tip)
        var shadow = ctx
        shadow.translateBy(x: 12, y: 16)
        shadow.rotate(by: .degrees(degrees))
        shadow.addFilter(.blur(radius: 9))
        shadow.fill(p, with: .color(.black.opacity(0.6)))
        var c = ctx
        c.rotate(by: .degrees(degrees))
        c.fill(p, with: .linearGradient(
            Gradient(colors: dim ? [Color(196, 112, 6), .handOrange] : [Color(222, 146, 6), Color(250, 178, 22)]),
            startPoint: CGPoint(x: 0, y: -base), endPoint: CGPoint(x: 0, y: base)))
    }
}

/// Turned aluminium cap over the needle pivot.
private struct HubCap: View, Equatable {
    var body: some View {
        Canvas { ctx, size in
            inDialSpace(&ctx, size)
            let c = Dial.hub, r = Dial.hubRadius
            ctx.drawLayer { l in
                l.addFilter(.blur(radius: 30))
                l.fill(Path(ellipseIn: CGRect(x: c.x - 70, y: c.y - 60, width: 320, height: 285)), with: .color(.black.opacity(0.62)))
            }
            let stops: [(Double, Double)] = [            // screen degrees → brightness
                (0, 138), (22, 150), (31, 246), (40, 150), (62, 122), (84, 168), (91, 236), (98, 170), (125, 138),
                (165, 172), (196, 178), (212, 206), (221, 255), (231, 200), (262, 150), (300, 124), (335, 118), (360, 138)
            ]
            ctx.fill(circle(c, r), with: .conicGradient(Gradient(stops: stops.map {
                .init(color: Color($0.1, $0.1 * 0.965, $0.1 * 0.885), location: $0.0 / 360)
            }), center: c, angle: .zero))
            var ring: CGFloat = 5
            var n = 0
            while ring < r - 3 {
                ctx.stroke(circle(c, ring), with: .color(n % 2 == 0 ? .black.opacity(0.07) : .white.opacity(0.07)), lineWidth: 2)
                ring += 3.5
                n += 1
            }
            ctx.stroke(circle(c, r - 2), with: .linearGradient(
                Gradient(colors: [.white.opacity(0.55), .black.opacity(0.45)]),
                startPoint: CGPoint(x: c.x - 80, y: c.y - 90), endPoint: CGPoint(x: c.x + 80, y: c.y + 90)), lineWidth: 4)
        }
        .allowsHitTesting(false)
    }
}

private struct Glass: View, Equatable {
    var body: some View {
        Canvas { ctx, size in
            inDialSpace(&ctx, size)
            ctx.clip(to: circle(Dial.centre, 881))
            // Broad, barely-there reflection with the curved lower edge seen in the photo.
            var sheen = Path()
            sheen.move(to: CGPoint(x: 20, y: 1060))
            sheen.addQuadCurve(to: CGPoint(x: 1810, y: 960), control: CGPoint(x: 940, y: 1560))
            sheen.addLine(to: CGPoint(x: 1810, y: 0))
            sheen.addLine(to: CGPoint(x: 20, y: 0))
            sheen.closeSubpath()
            ctx.fill(sheen, with: .linearGradient(
                Gradient(stops: [.init(color: Color(255, 214, 170).opacity(0.055), location: 0),
                                 .init(color: .white.opacity(0.0), location: 0.5),
                                 .init(color: Color(214, 206, 150).opacity(0.05), location: 1)]),
                startPoint: CGPoint(x: 200, y: 300), endPoint: CGPoint(x: 1350, y: 1250)))
            ctx.drawLayer { l in
                l.addFilter(.blur(radius: 34))
                l.fill(Path(ellipseIn: CGRect(x: 1010, y: 545, width: 190, height: 80)), with: .color(Color(150, 165, 180).opacity(0.13)))
            }
        }
        .allowsHitTesting(false)
    }
}
