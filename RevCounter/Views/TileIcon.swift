import SwiftUI

/// The grey pictures on the navigation tiles.
struct TileIcon: View {
    enum Picture { case address, home, poi, found, favourites, junction, trip, browse, coordinates, flag, data, clock, calculator, converter, gears, road, language, map, traffic }
    let picture: Picture
    static let grey = Gradient(colors: [Color(218, 220, 222), Color(142, 146, 150)])
    static let hole = Color(24, 26, 29)

    var body: some View {
        Canvas { ctx, size in
            ctx.scaleBy(x: size.width / 120, y: size.height / 100)
            let paint = GraphicsContext.Shading.linearGradient(Self.grey, startPoint: CGPoint(x: 0, y: 8), endPoint: CGPoint(x: 0, y: 94)), hole = GraphicsContext.Shading.color(Self.hole)
            func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat = 0) -> Path { Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r) }
            func poly(_ p: [(CGFloat, CGFloat)]) -> Path { var q = Path(); q.addLines(p.map { CGPoint(x: $0.0, y: $0.1) }); q.closeSubpath(); return q }
            func line(_ p: [(CGFloat, CGFloat)]) -> Path { var q = Path(); q.addLines(p.map { CGPoint(x: $0.0, y: $0.1) }); return q }
            func pen(_ w: CGFloat) -> StrokeStyle { StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round) }
            func symbol(_ s: String, _ x: CGFloat, _ y: CGFloat, _ pt: CGFloat, dark: Bool = false) {
                ctx.draw(Text(Image(systemName: s)).font(.system(size: pt, weight: .bold)).foregroundStyle(dark ? AnyShapeStyle(Self.hole) : AnyShapeStyle(LinearGradient(gradient: Self.grey, startPoint: .top, endPoint: .bottom))), at: CGPoint(x: x, y: y))
            }
            func folder(_ x: CGFloat) { ctx.fill(poly([(x, 20), (x + 4, 14), (x + 34, 14), (x + 40, 22), (x + 86, 22), (x + 90, 26), (x + 90, 84), (x + 86, 88), (x + 4, 88), (x, 84)]), with: paint) }
            /// Lens in front of another picture, set off by a dark rim.
            func lens(_ x: CGFloat, _ y: CGFloat) {
                ctx.stroke(line([(x + 14, y + 14), (x + 27, y + 27)]), with: hole, style: pen(15)); ctx.stroke(line([(x + 14, y + 14), (x + 27, y + 27)]), with: paint, style: pen(9))
                ctx.fill(circle(CGPoint(x: x, y: y), 23), with: hole); ctx.fill(circle(CGPoint(x: x, y: y), 19.5), with: paint); ctx.fill(circle(CGPoint(x: x, y: y), 14), with: hole)
            }
            /// Sign on a little point.
            func sign(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path { box(x, y, w, h, 4).union(poly([(x + w / 2 - 11, y + h - 1), (x + w / 2 + 11, y + h - 1), (x + w / 2, y + h + 12)])) }
            func pin(_ x: CGFloat, _ y: CGFloat, _ k: CGFloat) {
                ctx.fill(box(x - 15 * k, y, 30 * k, 8 * k, 3 * k), with: paint)
                ctx.fill(poly([(x - 9 * k, y + 8 * k), (x + 9 * k, y + 8 * k), (x + 11 * k, y + 28 * k), (x + 19 * k, y + 40 * k), (x - 19 * k, y + 40 * k), (x - 11 * k, y + 28 * k)]), with: paint)
                ctx.fill(poly([(x - 2.6 * k, y + 40 * k), (x + 2.6 * k, y + 40 * k), (x, y + 64 * k)]), with: paint)
            }
            /// Framed picture with land on the right.
            func frame() {
                ctx.fill(box(10, 16, 100, 74, 4), with: paint); ctx.fill(box(17, 23, 86, 60, 1), with: hole)
                ctx.fill(poly([(103, 23), (86, 23), (84, 36), (76, 44), (78, 56), (70, 64), (71, 83), (103, 83)]), with: paint)
            }
            switch picture {
            case .address:
                ctx.fill(box(16, 14, 92, 62, 3), with: paint)
                ctx.fill(box(88, 21, 12, 14), with: hole)
                for i in 0..<3 { ctx.fill(box(52, 40 + CGFloat(i) * 8, 32, 3.4), with: hole) }
                lens(34, 62)
            case .home:
                ctx.stroke(line([(16, 54), (60, 14), (104, 54)]), with: paint, style: StrokeStyle(lineWidth: 8, lineCap: .butt, lineJoin: .miter))
                ctx.fill(box(80, 16, 10, 20), with: paint)
                ctx.fill(poly([(28, 56), (60, 28), (92, 56), (92, 92), (70, 92), (70, 64), (50, 64), (50, 92), (28, 92)]), with: paint)
            case .poi:
                for i in 0..<4 { let p = sign(48 - CGFloat(i) * 7, 6 + CGFloat(i) * 6, 50, 52); ctx.stroke(p, with: hole, style: pen(5)); ctx.fill(p, with: paint) }
                symbol("fork.knife", 52, 50, 32, dark: true)
            case .found:
                folder(20)
                ctx.fill(circle(CGPoint(x: 32, y: 70), 26), with: hole); ctx.fill(circle(CGPoint(x: 32, y: 70), 22.5), with: paint); ctx.fill(circle(CGPoint(x: 32, y: 70), 17), with: hole)
                ctx.stroke(line([(32, 58), (32, 71), (41, 78)]), with: paint, style: pen(4.4))
            case .favourites:
                ctx.fill(sign(30, 10, 60, 66), with: paint)
                symbol("heart.fill", 60, 44, 42, dark: true)
            case .junction:
                ctx.fill(box(46, 8, 28, 84), with: paint); ctx.fill(box(18, 36, 84, 28), with: paint)
                for d: CGFloat in [13, 25, 69, 81] { ctx.fill(box(57.5, d, 5, 7), with: hole); ctx.fill(box(d + 10, 47.5, 7, 5), with: hole) }
            case .trip:
                pin(38, 14, 1.12); pin(94, 12, 0.72)
                ctx.stroke(line([(46, 88), (92, 60)]), with: paint, style: StrokeStyle(lineWidth: 3.4, dash: [7, 5]))
            case .browse:
                frame(); symbol("hand.point.up.left.fill", 50, 58, 38)
            case .coordinates: symbol("globe.europe.africa.fill", 60, 50, 82)
            case .flag:
                ctx.fill(box(26, 8, 6, 86), with: paint); ctx.fill(poly([(34, 12), (104, 42), (34, 70)]), with: paint)
                ctx.draw(Text("?").font(.custom("Verdana-Bold", fixedSize: 38)).foregroundStyle(Self.hole), at: CGPoint(x: 52, y: 41))
            case .data: folder(15); symbol("person.fill", 60, 57, 46, dark: true)
            case .clock:
                ctx.fill(circle(CGPoint(x: 60, y: 50), 43), with: paint); ctx.fill(circle(CGPoint(x: 60, y: 50), 37), with: hole); ctx.fill(circle(CGPoint(x: 60, y: 50), 33), with: paint)
                ctx.stroke(line([(60, 27), (60, 51), (73, 65)]), with: hole, style: pen(6))
            case .calculator:
                ctx.fill(box(27, 6, 66, 88, 3), with: paint); ctx.fill(box(33, 13, 54, 16), with: hole)
                for r in 0..<4 { for c in 0..<4 where !(r == 3 && c == 3) { ctx.fill(box(33.5 + CGFloat(c) * 14.2, 37 + CGFloat(r) * 13.4, r == 3 && c == 2 ? 24.6 : 10.4, 8.4, 2), with: hole) } }
            case .converter:
                ctx.fill(poly([(16, 20), (74, 20), (74, 8), (106, 31), (74, 47), (74, 42), (16, 42)]), with: paint)
                ctx.fill(poly([(104, 58), (46, 58), (46, 53), (14, 69), (46, 92), (46, 80), (104, 80)]), with: paint)
            case .gears: symbol("gearshape.2.fill", 60, 50, 80)
            case .road:
                ctx.fill(box(10, 12, 100, 78, 4), with: paint); ctx.fill(box(17, 19, 86, 64, 1), with: hole)
                ctx.fill(poly([(17, 58), (52, 40), (86, 34), (103, 36), (103, 83), (17, 83)]), with: paint)
                var r = Path(); r.move(to: CGPoint(x: 24, y: 26)); r.addLine(to: CGPoint(x: 40, y: 28)); r.addCurve(to: CGPoint(x: 88, y: 83), control1: CGPoint(x: 62, y: 34), control2: CGPoint(x: 84, y: 52)); r.addLine(to: CGPoint(x: 48, y: 83)); r.addCurve(to: CGPoint(x: 24, y: 26), control1: CGPoint(x: 60, y: 60), control2: CGPoint(x: 46, y: 38)); r.closeSubpath()
                ctx.fill(r, with: hole)
                var m = Path(); m.move(to: CGPoint(x: 40, y: 31)); m.addCurve(to: CGPoint(x: 69, y: 82), control1: CGPoint(x: 58, y: 40), control2: CGPoint(x: 72, y: 58)); ctx.stroke(m, with: paint, style: StrokeStyle(lineWidth: 3.4, dash: [8, 6]))
            case .language: symbol("person.fill", 45, 56, 74); symbol("bubble.right.fill", 92, 28, 38)
            case .map:
                frame()
                ctx.fill(circle(CGPoint(x: 45, y: 53), 17), with: paint); ctx.fill(circle(CGPoint(x: 45, y: 53), 11), with: hole)
                ctx.stroke(line([(45, 29), (45, 77)]), with: paint, style: pen(4)); ctx.stroke(line([(21, 53), (69, 53)]), with: paint, style: pen(4))
                ctx.fill(circle(CGPoint(x: 45, y: 53), 5), with: hole)
            case .traffic: frame(); symbol("car.fill", 46, 46, 38)
            }
        }
    }
}

/// Faint continents behind the clocks, roughly outlined by longitude and latitude.
struct WorldMap: View {
    private static let lands: [[(CGFloat, CGFloat)]] = [
        [(-168, 66), (-140, 70), (-95, 72), (-80, 64), (-64, 58), (-56, 50), (-70, 43), (-81, 30), (-84, 30), (-97, 26), (-94, 17), (-84, 10), (-79, 8), (-92, 14), (-105, 20), (-114, 30), (-124, 42), (-132, 56), (-152, 59), (-165, 60)],
        [(-79, 8), (-62, 10), (-50, 0), (-35, -7), (-40, -22), (-54, -34), (-65, -42), (-68, -54), (-74, -50), (-71, -30), (-70, -18), (-81, -5)],
        [(-46, 60), (-22, 70), (-20, 80), (-50, 82), (-68, 77), (-54, 69)],
        [(-9, 37), (-9, 43), (-1, 44), (2, 51), (9, 55), (6, 60), (14, 68), (28, 71), (44, 67), (70, 72), (105, 77), (140, 73), (178, 69), (170, 61), (158, 53), (156, 60), (141, 54), (130, 42), (126, 35), (121, 38), (121, 29), (108, 20), (107, 10), (100, 13), (103, 2), (98, 9), (94, 17), (87, 21), (79, 8), (73, 19), (66, 25), (57, 26), (52, 24), (58, 20), (44, 12), (35, 28), (36, 36), (27, 38), (23, 38), (18, 42), (15, 38), (8, 44), (0, 39)],
        [(-16, 14), (-9, 32), (10, 37), (32, 31), (43, 11), (51, 11), (40, -4), (40, -16), (32, -28), (20, -35), (12, -18), (9, 1), (4, 6), (-8, 5)],
        [(114, -22), (131, -12), (142, -11), (153, -27), (146, -39), (130, -32), (116, -35)], [(130, 31), (140, 36), (145, 44), (138, 38)], [(-5, 50), (1, 52), (-3, 58), (-6, 56)], [(96, 5), (106, -6), (118, -8), (106, -1)], [(110, 1), (118, 6), (116, -4)], [(131, -1), (148, -8), (141, -9)], [(44, -24), (50, -15), (47, -25)]]
    var body: some View {
        Canvas { ctx, s in
            var p = Path()
            for l in Self.lands { p.addLines(l.map { CGPoint(x: ($0.0 + 180) / 360 * s.width, y: (84 - $0.1) / 142 * s.height) }); p.closeSubpath() }
            ctx.fill(p, with: .color(Color(44, 84, 130).opacity(0.75)))
        }
    }
}

/// Key with one side drawn out to a point.
struct ArrowKey: Shape {
    let way: Int                               // 0 up, 1 right, 2 down, 3 left
    func path(in r: CGRect) -> Path {
        let c = CGPoint(x: r.midX, y: r.midY), flat = way % 2 == 0, w = flat ? r.width : r.height, h = flat ? r.height : r.width, d: CGFloat = 13
        var p = Path()
        p.addLines([CGPoint(x: -w / 2, y: h / 2), CGPoint(x: -w / 2, y: -h / 2 + d), CGPoint(x: 0, y: -h / 2), CGPoint(x: w / 2, y: -h / 2 + d), CGPoint(x: w / 2, y: h / 2)])
        p.closeSubpath()
        return p.applying(CGAffineTransform(rotationAngle: CGFloat(way) * .pi / 2).concatenating(CGAffineTransform(translationX: c.x, y: c.y)))
    }
}
