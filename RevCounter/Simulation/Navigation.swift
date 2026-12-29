import Foundation
import Observation

/// Garmin-style navigation inside the head unit. Following a route moves the car by itself.
@Observable
final class Navigation {
    enum Screen: Hashable {
        case menu, whereTo(Int), addresses, junctions, poi, kind(MapPlace.Kind), found, saved, homeSetup, place, map, browseMap, turns, trip, tools, whereAmI, clocks, calculator, converter, myData
        case settings, system, map_, routing, language, traffic
    }
    enum View: Int { case trackUp, northUp, perspective }

    private(set) var stack: [Screen] = [.menu]
    var screen: Screen { stack.last! }
    private(set) var target: MapPlace?
    private(set) var goal: MapPlace?
    private(set) var route: Route?
    private(set) var travelled = 0.0
    private(set) var spot: Spot
    private(set) var heading = 0.0
    private(set) var speed = 0.0
    private(set) var arrived = false
    private(set) var scale = 260.0             // metres from the bottom to the middle of the map
    private(set) var view = View.perspective
    private(set) var theme = 2                 // day, night, automatic
    private(set) var shortest = false
    private(set) var avoidRing = false
    private(set) var detail = 1
    private(set) var pan = Spot(0, 0)
    private(set) var trip = (distance: 0.0, moving: 0.0, stopped: 0.0, top: 0.0)
    var home: Int?
    var found: [MapPlace]
    var saved: [MapPlace]
    var talking = 0.0

    // Calculator and unit converter
    private(set) var display = "0"
    private(set) var unit = 0
    @ObservationIgnored private var stored = 0.0
    @ObservationIgnored private var pending: String?
    @ObservationIgnored private var fresh = true

    @ObservationIgnored let streets = StreetMap.modena
    @ObservationIgnored private var ends: (Int, Int)
    @ObservationIgnored private var wait = 0.0
    @ObservationIgnored private var called: Set<Int> = []

    init(node: Int, home: Int?, found: [MapPlace], saved: [MapPlace]) {
        let n = StreetMap.modena.nodes.indices.contains(node) ? node : 0
        spot = StreetMap.modena.nodes[n]
        ends = (n, n)
        (self.home, self.found, self.saved) = (home, found, saved)
        heading = Spot(1, 0.7).bearing
    }

    var isMap: Bool { screen == .map || screen == .place || screen == .browseMap }
    var nearestNode: Int { streets.nearest(spot).node }
    var road: String { route.map { $0.names[$0.segment(at: travelled)] } ?? streets.nearest(spot).road }
    var left: Double { max(0, (route?.length ?? 0) - travelled) }
    var eta: Double { left / 11.5 }
    var next: (index: Int, turn: Route.Turn)? { route?.turns.enumerated().first { $0.element.at > travelled }.map { ($0.offset, $0.element) } }

    func compass(german: Bool) -> String {
        let i = (Int((heading / (.pi / 4)).rounded()) % 8 + 8) % 8
        return (german ? ["N", "NO", "O", "SO", "S", "SW", "W", "NW"] : ["N", "NE", "E", "SE", "S", "SW", "W", "NW"])[i]
    }

    // MARK: Moving around

    func open(_ s: Screen) {
        if s == .menu { stack = [.menu] } else { stack.append(s) }
        if s == .browseMap || s == .place { pan = target.map { streets.nodes[$0.node] } ?? spot }
        if s == .browseMap { pan = spot }
    }
    func back() { if stack.count > 1 { stack.removeLast() } }
    func zoom(_ n: Int) { scale = (scale * pow(1.35, Double(n))).clamped(90, 2600) }
    func drag(_ d: Spot) { pan += d }
    func pick(_ s: Spot) { let n = streets.nearest(s); target = MapPlace(name: n.road, node: n.node); pan = streets.nodes[n.node]; open(.place) }
    func cycleView() { view = View(rawValue: (view.rawValue + 1) % 3)! }

    func choose(_ p: MapPlace) { target = p; open(.place) }
    func save() { if let t = target, !saved.contains(t) { saved.append(t) } }
    var isSaved: Bool { target.map(saved.contains) ?? false }

    func start(_ unit: HeadUnit) {
        guard let p = target else { return }
        found.removeAll { $0.name == p.name }
        found.insert(p, at: 0)
        found = Array(found.prefix(50))
        follow(p, unit)
        stack = [.menu, .map]
    }
    private func follow(_ p: MapPlace, _ unit: HeadUnit) {
        goal = p
        called = []
        (travelled, wait, arrived) = (0, 2.5, false)
        route = streets.route(from: spot, between: ends, to: p.node, shortest: shortest, avoiding: avoidRing)
        if route == nil { arrive(unit) } else if let r = route { unit.say(unit.t("Continue to \(r.names[0])", "Weiter Richtung \(r.names[0])")) }
    }
    func stop() { route = nil; goal = nil }
    /// Leaves the planned way out: the slower alternative from here.
    func detour(_ unit: HeadUnit) { guard let g = goal, route != nil else { return }; shortest.toggle(); follow(g, unit); shortest.toggle(); stack = [.menu, .map] }
    private func arrive(_ unit: HeadUnit) {
        arrived = true
        unit.say(unit.t("Arriving at \(goal?.name ?? "")", "Ankunft: \(goal?.name ?? "")"))
        stop()
    }

    func goHome(german: Bool) { if let h = home { target = MapPlace(name: german ? "Zuhause" : "Home", node: h); open(.place) } else { open(.homeSetup) } }

    // MARK: Lists

    static func kindName(_ k: MapPlace.Kind, _ u: HeadUnit) -> String {
        switch k {
        case .fuel: u.t("Fuel", "Tanken")
        case .food: u.t("Food", "Restaurants")
        case .hotel: u.t("Lodging", "Hotels")
        case .parking: u.t("Parking", "Parken")
        case .hospital: u.t("Hospitals", "Kliniken")
        case .sights: u.t("Attractions", "Sehenswürdigkeiten")
        case .station: u.t("Transit", "Bahnhof")
        case .address: u.t("Address", "Adresse")
        }
    }
    func distance(_ m: Double, _ u: HeadUnit) -> String {
        if u.metric { return m < 950 ? "\(Int((m / 10).rounded()) * 10) m" : String(format: "%.1f km", m / 1000) }
        return m < 300 ? "\(Int((m * 3.281 / 50).rounded()) * 50) ft" : String(format: "%.1f mi", m / 1609)
    }

    func rows(_ u: HeadUnit) -> [Row] {
        func list(_ p: [MapPlace]) -> [Row] {
            p.map { q in Row(text: q.name, detail: distance((streets.nodes[q.node] - spot).length, u), extra: .chevron(""), action: { [self] in choose(q) }) }
        }
        func option(_ text: String, _ value: String, _ f: @escaping () -> Void) -> Row { Row(text: text, detail: value, action: f) }
        let near = { [self] (p: [MapPlace]) in p.sorted { (streets.nodes[$0.node] - spot).length < (streets.nodes[$1.node] - spot).length } }
        let onOff = { (b: Bool) in b ? u.t("Enabled", "Aktiviert") : u.t("Disabled", "Deaktiviert") }
        switch screen {
        case .addresses: return list(streets.addresses)
        case .junctions: return list(streets.junctions)
        case .poi: return MapPlace.Kind.allCases.filter { $0 != .address }.map { k in Row(text: Self.kindName(k, u), extra: .chevron(""), action: { [self] in open(.kind(k)) }) }
        case .kind(let k): return list(near(streets.places.filter { $0.kind == k }))
        case .found: return list(found)
        case .saved: return list(saved)
        case .homeSetup:
            return [option(u.t("Use Current Location", "Aktuelle Position"), "") { [self] in home = nearestNode; back() }]
                + found.prefix(4).map { p in option(p.name, u.t("Recently Found", "Kürzlich gefunden")) { [self] in home = p.node; back() } }
        case .turns:
            guard let r = route else { return [] }
            return r.turns.filter { $0.at > travelled }.map { Row(text: Self.instruction($0, u), detail: distance($0.at - travelled, u)) }
                + [Row(text: u.t("Arriving at \(goal?.name ?? "")", "Ankunft: \(goal?.name ?? "")"), detail: distance(left, u))]
        case .myData:
            return [option(u.t("Set Home Location", "Zu Hause eingeben"), "") { [self] in home = nil; open(.homeSetup) },
                    Row(text: u.t("Delete Favourite(s)", "Favorit(en) löschen"), detail: "\(saved.count)", enabled: !saved.isEmpty, action: { [self] in saved = [] }),
                    Row(text: u.t("Clear Recently Found", "Kürzlich gefunden löschen"), detail: "\(found.count)", enabled: !found.isEmpty, action: { [self] in found = [] }),
                    option(u.t("Reset Trip Data", "Reisekilometer zurücksetzen"), "") { [self] in trip = (0, 0, 0, 0) }]
        case .system:
            return [option(u.t("GPS Simulator", "GPS-Simulation"), u.t("On", "An")) {}, option(u.t("Units", "Maßeinheiten"), u.metric ? "km" : "mi") { u.set("units", u.metric ? 0 : 1) }]
        case .map_:
            return [option(u.t("Map Detail", "Detailgrad"), [u.t("Less", "Weniger"), u.t("Normal", "Normal"), u.t("More", "Mehr")][detail]) { [self] in detail = (detail + 1) % 3 },
                    option(u.t("Map View", "Kartenansicht"), [u.t("Track Up", "In Fahrtrichtung"), u.t("North Up", "Norden oben"), "3-D"][view.rawValue]) { [self] in cycleView() },
                    option(u.t("Map Theme", "Kartendesign"), [u.t("Day", "Tag"), u.t("Night", "Nacht"), "Auto"][theme]) { [self] in theme = (theme + 1) % 3 }]
        case .routing:
            return [option(u.t("Route Preference", "Routenpräferenz"), shortest ? u.t("Shorter Distance", "Kürzere Strecke") : u.t("Faster Time", "Kürzere Zeit")) { [self] in shortest.toggle() },
                    option(u.t("Avoid Highways", "Autobahnen umgehen"), onOff(avoidRing)) { [self] in avoidRing.toggle() }]
        case .language:
            return [option(u.t("Text Language", "Textsprache"), u.t("English", "Deutsch")) { u.memory.german.toggle() }]
        case .traffic: return [Row(text: "Traffic", detail: u.t("No traffic nearby", "Kein Verkehr in der Nähe"))]
        default: return []
        }
    }

    static func instruction(_ t: Route.Turn, _ u: HeadUnit) -> String {
        let a = t.angle * 180 / .pi
        if abs(a) < 25 { return u.t("Continue to \(t.onto)", "Weiter Richtung \(t.onto)") }
        let side = a > 0 ? u.t("right", "rechts") : u.t("left", "links")
        return abs(a) < 50 ? u.t("Keep \(side) onto \(t.onto)", "\(side.capitalized) halten auf \(t.onto)") : u.t("Turn \(side) onto \(t.onto)", "\(side.capitalized) abbiegen auf \(t.onto)")
    }
    func banner(_ u: HeadUnit) -> String {
        guard route != nil else { return arrived ? u.t("Arrived", "Ziel erreicht") : road }
        guard let n = next else { return u.t("Arriving at \(goal?.name ?? "")", "Ankunft: \(goal?.name ?? "")") }
        return n.turn.at - travelled > 350 ? u.t("Continue to \(n.turn.onto)", "Weiter Richtung \(n.turn.onto)") : Self.instruction(n.turn, u)
    }

    // MARK: Tools

    static let units: [(String, String, Double)] = [("km", "mi", 0.621371), ("m", "ft", 3.28084), ("km/h", "mph", 0.621371), ("l", "gal", 0.264172), ("kg", "lb", 2.20462), ("bar", "psi", 14.5038)]
    func nextUnit() { unit = (unit + 1) % Self.units.count }
    func clear() { (display, stored, pending, fresh) = ("0", 0, nil, true) }
    var converted: String { Self.format((Double(display) ?? 0) * Self.units[unit].2) }
    static func format(_ v: Double) -> String { v.isFinite ? String(format: "%.8g", v) : "Error" }
    func key(_ k: String) {
        switch k {
        case "C": clear()
        case "⌫": display = display.count > 1 && !fresh ? String(display.dropLast()) : "0"
        case "+", "-", "×", "÷", "=":
            let v = Double(display) ?? 0
            switch pending {
            case "+": stored += v
            case "-": stored -= v
            case "×": stored *= v
            case "÷": stored /= v
            default: stored = v
            }
            display = Self.format(stored)
            pending = k == "=" ? nil : k
            fresh = true
        case ".": if fresh { display = "0."; fresh = false } else if !display.contains(".") { display += "." }
        default:
            if display.filter(\.isNumber).count >= 9 && !fresh { return }
            display = fresh || display == "0" ? k : display + k
            fresh = false
        }
    }

    // MARK: Driving

    func step(_ dt: Double, _ u: HeadUnit) {
        if talking > 0 { talking -= dt }
        guard let r = route else {
            if speed > 0 { speed = max(0, speed - 4 * dt) }
            if trip.distance > 0 { trip.stopped += dt }
            return
        }
        wait -= dt
        guard wait <= 0 else { return }
        let want = r.pace(at: travelled)
        speed = max(speed + (want - speed).clamped(-4 * dt, 1.9 * dt), 0.6)
        travelled += speed * dt
        trip = (trip.distance + speed * dt, trip.moving + dt, trip.stopped, max(trip.top, speed))
        let now = r.spot(at: travelled)
        spot = now.0
        ends = (r.path[now.segment], r.path[now.segment + 1])
        var turn = now.bearing - heading
        turn = atan2(sin(turn), cos(turn))
        heading += turn * min(1, dt * 2.6)
        if let n = next {
            let gap = n.turn.at - travelled, detailed = u.setting("voice") == 1
            for (k, d) in [(0, 300.0), (1, 45.0)] where gap < d && gap > d * 0.4 && !called.contains(n.index * 2 + k) {
                called.insert(n.index * 2 + k)
                if k == 0 && !detailed { continue }
                let text = Self.instruction(n.turn, u), low = text.prefix(1).lowercased() + text.dropFirst()
                u.say(k == 0 ? u.t("In \(u.metric ? "300 metres" : "900 feet"), \(low)", "In 300 Metern \(low)") : text)
            }
        }
        if travelled >= r.length - 0.7 { ends = (r.path.last!, r.path.last!); spot = r.points.last!; speed = 0; arrive(u) }
    }
}
