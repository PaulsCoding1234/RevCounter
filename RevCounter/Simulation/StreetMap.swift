import Foundation

/// Metres east (x) and north (y) of the factory gate.
typealias Spot = SIMD2<Double>

extension SIMD2 where Scalar == Double {
    var length: Double { (x * x + y * y).squareRoot() }
    /// Compass bearing in radians, clockwise from north.
    var bearing: Double { atan2(x, y) }
}

struct Road {
    let name: String
    let rank: Int                              // 0 ring road, 1 main road, 2 street
    let nodes: [Int]
}

struct MapPlace: Codable, Equatable, Hashable {
    enum Kind: String, Codable, CaseIterable { case fuel, food, hotel, parking, hospital, sights, station, address }
    var name: String
    var node: Int
    var kind = Kind.address
}

/// A small, simplified road network around the factory in Modena. Street names are real, their course is only sketched.
struct StreetMap {
    let nodes: [Spot]
    let roads: [Road]
    let lanes: [(Spot, Spot)]                  // nameless side streets, only drawn
    let greens: [[Spot]]
    let water: [[Spot]]
    let places: [MapPlace]
    private let links: [[(to: Int, road: Int, length: Double)]]

    static let modena = StreetMap()

    private init() {
        let plan: [(String, Int, [(Double, Double)])] = [
            ("Viale Ciro Menotti", 2, [(-600, -420), (-300, -210), (0, 0), (300, 210), (620, 430), (900, 640)]),
            ("Via Emilia Est", 1, [(-1500, 260), (-1000, -90), (-600, -420), (-150, -720), (350, -1060), (900, -1420)]),
            ("Viale Trento Trieste", 2, [(-1000, -90), (-1180, -420), (-1300, -800), (-1250, -1200)]),
            ("Viale Caduti in Guerra", 2, [(-1000, -90), (-840, 230), (-700, 520)]),
            ("Viale Monte Kosica", 2, [(-700, 520), (-1100, 760), (-1500, 860)]),
            ("Viale Crispi", 2, [(-700, 520), (-420, 760)]),
            ("Piazza Dante", 2, [(-420, 760), (-180, 860)]),
            ("Via Paolo Ferrari", 2, [(-180, 860), (80, 560), (300, 210)]),
            ("Via Nonantolana", 1, [(-420, 760), (-380, 1150), (-100, 1500), (300, 1850)]),
            ("Viale delle Nazioni", 2, [(900, 640), (1250, 820), (1700, 950)]),
            ("Via Germania", 2, [(1250, 820), (1150, 1250), (1000, 1600)]),
            ("Tangenziale Nord", 0, [(-380, 1150), (300, 1850), (1000, 1600), (1500, 1400), (1700, 950)]),
            ("Tangenziale Sud", 0, [(1700, 950), (1750, 300), (1600, -400), (1300, -1000), (900, -1420)]),
            ("Via Divisione Acqui", 2, [(0, 0), (200, -330), (420, -640), (350, -1060)]),
            ("Via Vignolese", 1, [(-150, -720), (-60, -1150), (100, -1600)]),
            ("Via Araldi", 2, [(200, -330), (560, -140), (900, 60), (1250, 150), (1750, 300)]),
            ("Via Francia", 2, [(900, 640), (960, 350), (900, 60), (820, -420), (420, -640)]),
            ("Piazza Villanova", 2, [(1250, 150), (1230, 480), (1250, 820)]),
            ("Via San Giovanni Bosco", 2, [(-600, -420), (-420, 20), (-150, 300), (80, 560)]),
            ("Viale Medaglie d'Oro", 2, [(-1250, -1200), (-700, -1050), (-150, -720)]),
        ]
        var nodes: [Spot] = [], roads: [Road] = []
        for (name, rank, points) in plan {
            roads.append(Road(name: name, rank: rank, nodes: points.map { p in
                let s = Spot(p.0, p.1)
                if let i = nodes.firstIndex(of: s) { return i }
                nodes.append(s)
                return nodes.count - 1
            }))
        }
        var links = Array(repeating: [(to: Int, road: Int, length: Double)](), count: nodes.count)
        for (r, road) in roads.enumerated() {
            for (a, b) in zip(road.nodes, road.nodes.dropFirst()) {
                let d = (nodes[a] - nodes[b]).length
                links[a].append((b, r, d))
                links[b].append((a, r, d))
            }
        }
        // Blocks of side streets, each a tilted grid.
        var lanes: [(Spot, Spot)] = []
        for (cx, cy, w, h, tilt, step) in [(-560.0, 160.0, 260.0, 260.0, 0.62, 95.0), (-230, -480, 300, 170, 0.6, 85), (480, 60, 260, 130, 0.5, 80),
                                           (560, -930, 300, 180, -0.55, 90), (1250, -300, 260, 420, 0.25, 110), (-980, 420, 200, 180, 0.5, 85),
                                           (-800, -780, 300, 190, 0.25, 95), (700, 1150, 340, 260, 0.3, 120), (-60, 1080, 230, 190, 0.78, 90), (640, -300, 160, 120, 0.4, 75)] {
            let u = Spot(cos(tilt), sin(tilt)), v = Spot(-sin(tilt), cos(tilt)), c = Spot(cx, cy)
            for x in stride(from: -w, through: w, by: step) { lanes.append((c + u * x - v * h, c + u * x + v * h)) }
            for y in stride(from: -h, through: h, by: step) { lanes.append((c - u * w + v * y, c + u * w + v * y)) }
        }
        self.lanes = lanes
        greens = [[(960, 200), (1230, 260), (1215, 780), (960, 640)], [(-1480, 900), (-1110, 800), (-440, 1160), (-160, 1520), (240, 1880), (-300, 2300), (-1700, 2100)],
                  [(1770, 1000), (2600, 900), (2600, -900), (1660, -430), (1810, 300)], [(1050, 1640), (1540, 1440), (1760, 1000), (2500, 1300), (1700, 2300), (400, 2300)],
                  [(-1330, -260), (-1210, -430), (-1330, -800), (-1290, -1240), (-2200, -1300), (-2200, 300), (-1560, 240)],
                  [(150, -1620), (900, -1470), (1330, -1030), (2300, -1000), (2000, -2200), (0, -2200)], [(-130, 60), (60, 130), (160, 330), (-30, 420), (-180, 240)]].map { $0.map { Spot($0.0, $0.1) } }
        water = [[(-2200, 1300), (-1500, 1240), (-700, 1500), (-300, 1950), (-200, 2300), (-240, 2300), (-350, 1980), (-720, 1550), (-1500, 1290), (-2200, 1350)].map { Spot($0.0, $0.1) }]
        func node(_ x: Double, _ y: Double) -> Int { nodes.firstIndex(of: Spot(x, y))! }
        places = [
            MapPlace(name: "Maserati, Viale Ciro Menotti", node: node(0, 0), kind: .sights), MapPlace(name: "Museo Enzo Ferrari", node: node(80, 560), kind: .sights),
            MapPlace(name: "Duomo di Modena", node: node(-1500, 260), kind: .sights), MapPlace(name: "Stazione di Modena", node: node(-180, 860), kind: .station),
            MapPlace(name: "Distributore Nonantolana", node: node(-100, 1500), kind: .fuel), MapPlace(name: "Distributore Emilia Est", node: node(350, -1060), kind: .fuel),
            MapPlace(name: "Distributore Tangenziale", node: node(1600, -400), kind: .fuel),
            MapPlace(name: "Trattoria del Viale", node: node(620, 430), kind: .food), MapPlace(name: "Osteria Araldi", node: node(560, -140), kind: .food),
            MapPlace(name: "Caffè Kosica", node: node(-1100, 760), kind: .food), MapPlace(name: "Pizzeria Villanova", node: node(1230, 480), kind: .food),
            MapPlace(name: "Hotel Germania", node: node(1150, 1250), kind: .hotel), MapPlace(name: "Hotel Medaglie d'Oro", node: node(-700, -1050), kind: .hotel),
            MapPlace(name: "Parcheggio Trieste", node: node(-1300, -800), kind: .parking), MapPlace(name: "Parcheggio Crispi", node: node(-700, 520), kind: .parking),
            MapPlace(name: "Policlinico", node: node(420, -640), kind: .hospital),
        ]
        (self.nodes, self.roads, self.links) = (nodes, roads, links)
    }

    /// Every street, alphabetically, with a node in its middle.
    var addresses: [MapPlace] { roads.map { MapPlace(name: $0.name, node: $0.nodes[$0.nodes.count / 2]) }.sorted { $0.name < $1.name } }

    /// Every place where two named streets meet.
    var junctions: [MapPlace] {
        nodes.indices.compactMap { n in
            let names = NSOrderedSet(array: links[n].map { roads[$0.road].name }).array as! [String]
            return names.count > 1 ? MapPlace(name: names.prefix(2).joined(separator: " / "), node: n) : nil
        }.sorted { $0.name < $1.name }
    }

    /// The street nearest to a spot, and the nearest node.
    func nearest(_ s: Spot) -> (road: String, node: Int) {
        var best = (Double.infinity, "")
        for r in roads {
            for (a, b) in zip(r.nodes, r.nodes.dropFirst()) {
                let p = nodes[a], d = nodes[b] - p
                let k = (((s - p) * d).sum() / (d * d).sum()).clamped(0, 1)
                let gap = (p + d * k - s).length
                if gap < best.0 { best = (gap, r.name) }
            }
        }
        return (best.1, nodes.indices.min { (nodes[$0] - s).length < (nodes[$1] - s).length }!)
    }

    static func limit(_ rank: Int) -> Double { [90, 50, 45][rank] / 3.6 }

    /// Fastest or shortest way. `between` is the pair of nodes the car stands between.
    func route(from start: Spot, between ends: (Int, Int), to goal: Int, shortest: Bool, avoiding ring: Bool = false) -> Route? {
        func cost(_ d: Double, _ rank: Int) -> Double { (shortest ? d : d / Self.limit(rank)) + (ring && rank == 0 ? 1e5 : 0) }
        var best = Array(repeating: Double.infinity, count: nodes.count), from = Array(repeating: -1, count: nodes.count), open = Set(nodes.indices)
        for e in Set([ends.0, ends.1]) { best[e] = cost((nodes[e] - start).length, 2) }
        while let n = open.min(by: { best[$0] < best[$1] }), best[n] < .infinity {
            open.remove(n)
            if n == goal { break }
            for l in links[n] where open.contains(l.to) {
                let c = best[n] + cost(l.length, roads[l.road].rank)
                if c < best[l.to] { best[l.to] = c; from[l.to] = n }
            }
        }
        guard best[goal] < .infinity else { return nil }
        var path = [goal]
        while from[path[0]] >= 0 { path.insert(from[path[0]], at: 0) }
        var points = path.map { nodes[$0] }
        var names = zip(path, path.dropFirst()).map { a, b in links[a].first { $0.to == b }!.road }
        if (points[0] - start).length > 1 {
            let first = links[ends.0].first { $0.to == ends.1 }?.road ?? names.first ?? 0
            points.insert(start, at: 0)
            names.insert(first, at: 0)
            path.insert(path[0] == ends.0 ? ends.1 : ends.0, at: 0)
        }
        return points.count > 1 ? Route(points: points, roads: names, path: path, map: self) : nil
    }
}

struct Route {
    struct Turn { let at: Double, angle: Double, onto: String }
    let points: [Spot]
    let path: [Int]
    let ranks: [Int]
    let names: [String]
    let marks: [Double]                        // distance from the start at each point
    let turns: [Turn]
    var length: Double { marks.last! }

    init(points: [Spot], roads: [Int], path: [Int], map: StreetMap) {
        (self.points, self.path) = (points, path)
        ranks = roads.map { map.roads[$0].rank }
        names = roads.map { map.roads[$0].name }
        var m = [0.0]
        for (a, b) in zip(points, points.dropFirst()) { m.append(m.last! + (b - a).length) }
        marks = m
        var t: [Turn] = []
        for i in 1..<max(1, roads.count) where names[i] != names[i - 1] {
            var a = (points[i + 1] - points[i]).bearing - (points[i] - points[i - 1]).bearing
            a = atan2(sin(a), cos(a))
            t.append(Turn(at: m[i], angle: a, onto: names[i]))
        }
        turns = t
    }

    func segment(at d: Double) -> Int { max(0, min(points.count - 2, (marks.firstIndex { $0 > d } ?? points.count - 1) - 1)) }
    func spot(at d: Double) -> (Spot, bearing: Double, segment: Int) {
        let i = segment(at: d), v = points[i + 1] - points[i]
        return (points[i] + v * ((d - marks[i]) / max(1, v.length)).clamped(0, 1), v.bearing, i)
    }
    /// Speed that still allows braking for the next bend and for the end.
    func pace(at d: Double) -> Double {
        var v = StreetMap.limit(ranks[segment(at: d)])
        for i in 1..<points.count where marks[i] > d - 3 {
            let gap = max(0, marks[i] - d)
            if gap > 200 { break }
            var corner = 0.0
            if i < points.count - 1 {
                let a = (points[i + 1] - points[i]).bearing - (points[i] - points[i - 1]).bearing
                corner = 5 + 9 * max(0, cos(a)) + 14 * max(0, cos(a) - 0.7) / 0.3
            }
            v = min(v, (corner * corner + 2 * 2.2 * gap).squareRoot())
        }
        return v
    }
}
