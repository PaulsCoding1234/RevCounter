import SwiftUI

/// Draws the streets: seen from behind the car, from above, or panned by hand.
struct MapCanvas: View {
    let unit: HeadUnit
    let nav: Navigation
    var preview = false
    var pan = false

    private struct Look {
        let ground: Color, green: Color, water: Color, lane: Color, casing: Color, street: Color, main: Color, ring: Color, sky: [Color], text: Color, halo: Color
        static let day = Look(ground: Color(214, 210, 200), green: Color(150, 204, 92), water: Color(140, 184, 226), lane: Color(170, 168, 162), casing: Color(120, 118, 114), street: Color(252, 252, 250), main: Color(250, 214, 96), ring: Color(244, 158, 44),
                              sky: [Color(120, 170, 216), Color(214, 230, 240)], text: Color(30, 30, 34), halo: Color(250, 250, 248))
        static let night = Look(ground: Color(30, 34, 46), green: Color(24, 52, 40), water: Color(22, 44, 82), lane: Color(56, 62, 78), casing: Color(12, 14, 20), street: Color(112, 122, 144), main: Color(156, 128, 62), ring: Color(176, 108, 34),
                                sky: [Color(6, 8, 20), Color(26, 34, 64)], text: Color(226, 230, 240), halo: Color(14, 18, 28))
    }

    var body: some View {
        let car = nav.spot, heading = nav.heading, scale = preview ? min(nav.scale, 320) : nav.scale, night = nav.theme == 1 || (nav.theme == 2 && unit.night)
        let mode: Navigation.View = pan ? .northUp : preview ? .perspective : nav.view, middle = pan ? nav.pan : car, detail = nav.detail
        let route = nav.route, done = nav.travelled, target = pan && nav.screen == .place ? nav.target : nav.goal
        Canvas { ctx, size in
            let look = night ? Look.night : .day, map = nav.streets
            let flat = mode != .perspective, turn = mode == .northUp ? 0 : heading, cs = cos(turn), sn = sin(turn)
            let horizon = flat ? 0 : size.height * 0.16, carY = flat ? (pan ? size.height / 2 : size.height * 0.68) : size.height * 0.80
            let ppm = 215 / scale              // points per metre in the flat views
            let depth = scale * 0.62, focal = (carY - horizon) // the car sits `depth` metres ahead of the eye
            let spread = focal * 1.25

            /// Metres right of and ahead of the eye.
            func local(_ s: Spot) -> CGPoint {
                let d = s - middle
                return CGPoint(x: d.x * cs - d.y * sn, y: d.x * sn + d.y * cs)
            }
            func project(_ p: CGPoint) -> CGPoint {
                if flat { return CGPoint(x: size.width / 2 + p.x * ppm, y: carY - p.y * ppm) }
                let z = p.y + depth
                return CGPoint(x: size.width / 2 + p.x / z * spread, y: horizon + focal * depth / z)
            }
            /// Cuts away what lies behind the eye, then projects.
            func shape(_ pts: [CGPoint]) -> Path {
                var out: [CGPoint] = []
                let near = flat ? -CGFloat.infinity : -depth * 0.86
                for i in pts.indices {
                    let a = pts[i], b = pts[(i + 1) % pts.count]
                    if a.y >= near { out.append(a) }
                    if (a.y >= near) != (b.y >= near) { let k = (near - a.y) / (b.y - a.y); out.append(CGPoint(x: a.x + (b.x - a.x) * k, y: near)) }
                }
                var p = Path()
                if out.count > 2 { p.addLines(out.map(project)); p.closeSubpath() }
                return p
            }
            func band(_ a: Spot, _ b: Spot, _ width: Double) -> Path {
                let p = local(a), q = local(b), l = max(0.01, hypot(q.x - p.x, q.y - p.y)), ux = (q.x - p.x) / l * width / 2, uy = (q.y - p.y) / l * width / 2
                var path = shape([CGPoint(x: p.x - uy, y: p.y + ux), CGPoint(x: q.x - uy, y: q.y + ux), CGPoint(x: q.x + uy, y: q.y - ux), CGPoint(x: p.x + uy, y: p.y - ux)])
                // Round joint, so bends stay closed.
                path.addPath(shape((0..<8).map { i in let t = -Double(i) / 4 * .pi; return CGPoint(x: q.x + cos(t) * width / 2, y: q.y + sin(t) * width / 2) }))
                path.addPath(shape((0..<8).map { i in let t = -Double(i) / 4 * .pi; return CGPoint(x: p.x + cos(t) * width / 2, y: p.y + sin(t) * width / 2) }))
                return path
            }
            let all = Path(CGRect(origin: .zero, size: size))
            ctx.fill(all, with: .color(look.ground))
            var land = ctx
            if !flat { land.clip(to: Path(CGRect(x: 0, y: horizon, width: size.width, height: size.height - horizon))) }
            for g in map.greens { land.fill(shape(g.map(local)), with: .color(look.green)) }
            for w in map.water { land.fill(shape(w.map(local)), with: .color(look.water)) }

            let fat = max(1, scale / 420)      // roads never shrink to hairlines
            if scale < [500.0, 1000, 2000][detail] {
                var p = Path()
                for (a, b) in map.lanes { p.addPath(band(a, b, 5 * fat)) }
                land.fill(p, with: .color(look.lane))
            }
            let widths = [21.0, 16, 11]
            for pass in 0..<2 {
                for rank in [2, 1, 0] {
                    var p = Path()
                    for r in map.roads where r.rank == rank { for (a, b) in zip(r.nodes, r.nodes.dropFirst()) { p.addPath(band(map.nodes[a], map.nodes[b], (widths[rank] + (pass == 0 ? 5 : 0)) * fat)) } }
                    land.fill(p, with: .color(pass == 0 ? look.casing : [look.ring, look.main, look.street][rank]))
                }
            }
            if let route {
                var p = Path(), from = middle
                let start = route.segment(at: done)
                if pan { from = car }
                for i in start..<(route.points.count - 1) { p.addPath(band(i == start ? from : route.points[i], route.points[i + 1], 13 * fat)) }
                land.fill(p, with: .color(Color(188, 54, 190)))
            }

            // Street names along the streets.
            var used: [CGRect] = []
            let limit = flat ? scale * 2.6 : scale * 3
            for r in map.roads where scale < 1300 || r.rank < 2 {
                for (a, b) in zip(r.nodes, r.nodes.dropFirst()) {
                    var p = local(map.nodes[a]), q = local(map.nodes[b])
                    let m = CGPoint(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2)
                    if !flat { guard m.y > -depth * 0.3, m.y < limit, p.y > -depth * 0.8, q.y > -depth * 0.8 else { continue } }
                    (p, q) = (project(p), project(q))
                    if p.x > q.x { swap(&p, &q) }
                    let c = CGPoint(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2)
                    guard all.contains(c) else { continue }
                    let fs: CGFloat = preview ? 15 : 18
                    let text = ctx.resolve(Text(r.name).font(.custom("Verdana", fixedSize: fs)).foregroundStyle(look.text)), t = text.measure(in: CGSize(width: 400, height: 40))
                    guard hypot(q.x - p.x, q.y - p.y) > t.width * 0.9 else { continue }
                    let box = CGRect(x: c.x - t.width * 0.45, y: c.y - 22, width: t.width * 0.9, height: 44)
                    guard !used.contains(where: { $0.intersects(box) }) else { continue }
                    used.append(box)
                    var l = ctx
                    l.translateBy(x: c.x, y: c.y)
                    l.rotate(by: .radians(atan2(q.y - p.y, q.x - p.x)))
                    let halo = ctx.resolve(Text(r.name).font(.custom("Verdana", fixedSize: fs)).foregroundStyle(look.halo))
                    for (dx, dy) in [(-1.6, 0.0), (1.6, 0), (0, -1.6), (0, 1.6), (1.1, 1.1), (-1.1, -1.1), (1.1, -1.1), (-1.1, 1.1)] { l.draw(halo, at: CGPoint(x: dx, y: dy)) }
                    l.draw(text, at: .zero)
                    break
                }
            }
            if !flat {
                ctx.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: horizon)), with: .linearGradient(Gradient(colors: look.sky), startPoint: .zero, endPoint: CGPoint(x: 0, y: horizon)))
                ctx.fill(Path(CGRect(x: 0, y: horizon, width: size.width, height: 26)), with: .linearGradient(Gradient(colors: [look.sky[1], look.sky[1].opacity(0)]), startPoint: CGPoint(x: 0, y: horizon), endPoint: CGPoint(x: 0, y: horizon + 26)))
            }

            // Chequered flag at the destination.
            if let target {
                let l = local(map.nodes[target.node])
                if flat || l.y > -depth * 0.5 {
                    let p = project(l), k: CGFloat = flat ? 1 : max(0.35, min(1.2, depth / (l.y + depth) * 1.3))
                    var f = ctx
                    f.translateBy(x: p.x, y: p.y); f.scaleBy(x: k, y: k)
                    f.stroke(Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: 0, y: -50)) }, with: .color(Color(40, 40, 44)), lineWidth: 4)
                    for i in 0..<4 { for j in 0..<3 { f.fill(Path(CGRect(x: 2 + CGFloat(i) * 9, y: -50 + CGFloat(j) * 9 + sin(CGFloat(i)) * 2, width: 9, height: 9)), with: .color((i + j) % 2 == 0 ? .black : .white)) } }
                    if pan && nav.screen == .place { f.fill(circle(.zero, 7), with: .color(Touch.red)) }
                }
            }

            // The car: a blue pointer.
            let here = project(local(car))
            var c = ctx
            c.translateBy(x: here.x, y: here.y)
            if mode == .northUp { c.rotate(by: .radians(heading)) }
            if !flat { c.scaleBy(x: 1, y: 0.72) }
            let k: CGFloat = preview ? 0.8 : 1
            for s: CGFloat in [-1, 1] {
                var p = Path(); p.addLines([CGPoint(x: 0, y: -27 * k), CGPoint(x: 21 * s * k, y: 21 * k), CGPoint(x: 0, y: 10 * k)]); p.closeSubpath()
                c.fill(p, with: .color(s < 0 ? Color(96, 146, 236) : Color(34, 74, 176)))
                c.stroke(p, with: .color(.white.opacity(0.8)), lineWidth: 1.2)
            }

            if preview || pan || flat {
                let metres = [50.0, 80, 120, 200, 300, 500, 800, 1200, 2000, 3000].last { $0 * ppm < 130 } ?? 50, w = metres * ppm
                let label = metres >= 1000 ? String(format: "%.1f km", metres / 1000) : "\(Int(metres)) m", x = preview ? size.width - w - 16 : pan ? 16 : 100, y = size.height - (pan ? 84 : preview ? 14 : 82)
                ctx.stroke(Path { $0.addLines([CGPoint(x: x, y: y - 7), CGPoint(x: x, y: y), CGPoint(x: x + w, y: y), CGPoint(x: x + w, y: y - 7)]) }, with: .color(look.text), lineWidth: 2.4)
                ctx.draw(Text(label).font(.custom("Verdana", fixedSize: 16)).foregroundStyle(look.text), at: CGPoint(x: x + w / 2, y: y - 12))
            }
        }
        .accessibilityElement().accessibilityLabel("Map, \(nav.road)")
    }
}
