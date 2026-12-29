import SwiftUI

/// The navigation pages, which look different from the rest of the unit: grey pictures on black tiles.
struct NavPages: View {
    let unit: HeadUnit
    let nav: Navigation

    var body: some View {
        ZStack {
            Color.black.at(0, 51, 800, 429)
            content
        }
    }

    @ViewBuilder private var content: some View {
        switch nav.screen {
        case .menu: menu
        case .map: map
        case .browseMap, .place: pick
        case .trip: trip
        case .whereTo(let p): whereTo(p)
        case .tools:
            grid([(unit.t("Where Am I?", "Wo bin ich?"), .flag, { nav.open(.whereAmI) }), (unit.t("My Data", "Eigene Daten"), .data, { nav.open(.myData) }), (unit.t("Trip Planner", "Routenplanung"), .trip, nil),
                  (unit.t("World Clock", "Weltzeituhr"), .clock, { nav.open(.clocks) }), (unit.t("Calculator", "Rechner"), .calculator, { nav.clear(); nav.open(.calculator) }), (unit.t("Unit Converter", "Einheitenrechner"), .converter, { nav.clear(); nav.open(.converter) })])
        case .settings:
            grid([("System", .gears, { nav.open(.system) }), ("Navigation", .road, { nav.open(.routing) }), (unit.t("Language", "Sprache"), .language, { nav.open(.language) }),
                  (unit.t("Map", "Karte"), .map, { nav.open(.map_) }), ("Traffic", .traffic, { nav.open(.traffic) })])
        case .whereAmI: whereAmI
        case .clocks: clocks
        case .calculator: calculator(convert: false)
        case .converter: calculator(convert: true)
        default: list
        }
    }

    private func tap(_ f: @escaping () -> Void) -> () -> Void { { unit.beep(); f() } }

    // MARK: Main menu

    private var menu: some View {
        ZStack {
            Rectangle().fill(RadialGradient(colors: [Color(28, 44, 124), Color(10, 16, 52), .black], center: .init(x: 0.5, y: 0.1), startRadius: 20, endRadius: 520)).at(0, 51, 800, 429)
            Pinstripes(from: 51).equatable().frame(height: 380).clipped().opacity(0.35)
            Ellipse().fill(LinearGradient(colors: [Color(44, 46, 50), Color(8, 9, 11)], startPoint: .top, endPoint: .bottom)).strokeBorder(Color(90, 96, 104), lineWidth: 1.5).frame(width: 1500, height: 420).position(x: 400, y: 552).mask { Color.white.at(0, 51, 800, 429) }
            HStack(alignment: .bottom, spacing: 4) { ForEach(0..<5) { i in Rectangle().fill(Color(150, 160, 170)).frame(width: 11, height: 9 + CGFloat(i) * 6) } }.position(x: 54, y: 84)
            big(unit.t("Where To?", "Zieleingabe"), 232, { nav.open(.whereTo(0)) }) { WhereToIcon().frame(width: 150, height: 110) }
            big(unit.t("View Map", "Karte"), 564, { nav.open(.map) }) { FoldedMapIcon().frame(width: 150, height: 110) }
            small(unit.t("Stop", "Stopp"), 157, nav.route != nil, nav.stop) { Image(systemName: "xmark.octagon.fill").font(.system(size: 48)) }
            small(unit.t("Detour", "Umleitung"), 318, nav.route != nil, { nav.detour(unit) }) { Image(systemName: "arrow.left.and.right.square.fill").font(.system(size: 48)) }
            small(unit.t("Tools", "Extras"), 479, true, { nav.open(.tools) }) { Image(systemName: "briefcase.fill").font(.system(size: 43)) }
            small(unit.t("Settings", "Einstellun..."), 640, true, { nav.open(.settings) }) { Image(systemName: "gearshape.fill").font(.system(size: 48)) }
        }
    }
    private func big<I: View>(_ text: String, _ x: CGFloat, _ f: @escaping () -> Void, @ViewBuilder icon: () -> I) -> some View {
        Button(action: tap(f)) { VStack(spacing: 6) { icon(); Text(text).navFace(30) }.frame(width: 270, height: 180) }.buttonStyle(TouchStyle()).position(x: x, y: 214).accessibilityLabel(text)
    }
    private func small<I: View>(_ text: String, _ x: CGFloat, _ on: Bool, _ f: @escaping () -> Void, @ViewBuilder icon: () -> I) -> some View {
        Button(action: tap(f)) { VStack(spacing: 5) { icon().foregroundStyle(Self.silver).frame(height: 54); Text(text).navFace(19).foregroundStyle(Color(220, 226, 232)).fixedSize() }.frame(width: 150, height: 110) }
            .buttonStyle(TouchStyle()).disabled(!on).opacity(on ? 1 : 0.55).position(x: x, y: 404).accessibilityLabel(text)
    }
    static let silver = LinearGradient(colors: [Color(248, 250, 252), Color(150, 156, 162)], startPoint: .top, endPoint: .bottom)

    // MARK: Side column, tiles and lists

    private func side(up: (() -> Void)?, down: (() -> Void)?) -> some View {
        ZStack {
            Rectangle().fill(Color(14, 16, 20)).at(0, 51, 70, 429)
            sideKey("line.3.horizontal", "Navigation menu", 100, true) { nav.open(.menu) }
            sideKey("arrow.up", "Up", 208, up != nil) { up?() }
            sideKey("arrow.down", "Down", 316, down != nil) { down?() }
            sideKey("arrow.uturn.backward", "Back", 424, true) { nav.back() }
        }
    }
    private func sideKey(_ icon: String, _ name: String, _ y: CGFloat, _ on: Bool, _ f: @escaping () -> Void) -> some View {
        Button(action: tap(f)) { Image(systemName: icon).font(.system(size: 34, weight: .black)).foregroundStyle(on ? .white : Color(70, 76, 84)).frame(width: 70, height: 104) }
            .buttonStyle(TouchStyle()).disabled(!on).position(x: 35, y: y).accessibilityLabel(name)
    }

    private func whereTo(_ page: Int) -> some View {
        let all: [(String, TileIcon.Picture, (() -> Void)?)] = [
            (unit.t("Address", "Adresse"), .address, { nav.open(.addresses) }), (unit.t("Go Home", "Nach Hause"), .home, { nav.goHome(german: unit.memory.german) }), ("Points of Interest", .poi, { nav.open(.poi) }),
            (unit.t("Recently Found", "Kürzlich gefunden"), .found, { nav.open(.found) }), (unit.t("Favourites", "Favoriten"), .favourites, { nav.open(.saved) }), (unit.t("Junction", "Kreuzung"), .junction, { nav.open(.junctions) }),
            (unit.t("Trip Planner", "Routenplanung"), .trip, nil), (unit.t("Browse Map", "Karte durchsuchen"), .browse, { nav.open(.browseMap) }), (unit.t("Coordinates", "Koordinaten"), .coordinates, { nav.open(.whereAmI) })]
        return grid(Array(all[(page * 6)..<min(all.count, page * 6 + 6)]), up: page > 0 ? { nav.back() } : nil, down: page == 0 ? { nav.open(.whereTo(1)) } : nil)
    }

    private func grid(_ tiles: [(String, TileIcon.Picture, (() -> Void)?)], up: (() -> Void)? = nil, down: (() -> Void)? = nil) -> some View {
        ZStack {
            side(up: up, down: down)
            ForEach(0..<6) { i in
                let x = 71 + CGFloat(i % 3) * 243, y = 52 + CGFloat(i / 3) * 214.5
                if i < tiles.count {
                    let t = tiles[i]
                    Button(action: tap { t.2?() }) {
                        VStack(spacing: 14) {
TileIcon(picture: t.1).frame(width: 120, height: 100)
                            Text(t.0).navFace(21).foregroundStyle(Color(228, 232, 236)).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 6)
                        }
                        .opacity(t.2 == nil ? 0.35 : 1)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(LinearGradient(colors: [Color(18, 20, 24), Color(38, 41, 46)], startPoint: .top, endPoint: .bottom))
                    }
                    .buttonStyle(TouchStyle()).disabled(t.2 == nil).at(x, y, 241, 212.5).accessibilityLabel(t.0)
                } else { Rectangle().fill(Color(16, 18, 21)).at(x, y, 241, 212.5) }
            }
        }
    }

    private var list: some View {
        let rows = unit.rows, first = min(unit.top, max(0, rows.count - 5))
        return ZStack {
            side(up: first > 0 ? { unit.scroll(-4) } : nil, down: first + 5 < rows.count ? { unit.scroll(4) } : nil)
            if rows.isEmpty { Text(unit.t("None Found", "Keine Einträge")).navFace(28).position(x: 435, y: 265) }
            ForEach(0..<5) { i in
                if first + i < rows.count {
                    let r = rows[first + i], chosen = first + i == unit.cursor
                    Button { unit.tapRow(first + i) } label: {
                        HStack {
                            Text(r.text).navFace(25).lineLimit(2).minimumScaleFactor(0.6).multilineTextAlignment(.leading)
                            Spacer(minLength: 10)
                            Text(r.detail).navFace(21).foregroundStyle(Color(150, 176, 206)).lineLimit(1)
                            if case .chevron = r.extra { Image(systemName: "chevron.right").font(.system(size: 20, weight: .bold)).foregroundStyle(Color(130, 138, 146)) }
                        }
                        .opacity(r.enabled ? 1 : 0.4).padding(.horizontal, 20).frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(LinearGradient(colors: chosen ? [Color(30, 48, 84), Color(48, 72, 118)] : [Color(20, 22, 26), Color(38, 41, 46)], startPoint: .top, endPoint: .bottom))
                    }
                    .buttonStyle(TouchStyle()).disabled(!r.enabled).at(72, 53 + CGFloat(i) * 85.6, 727, 83.5)
                }
            }
        }
        .contentShape(Rectangle())
        .simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { v in if abs(v.translation.height) > 40 { unit.scroll(v.translation.height < 0 ? 3 : -3) } })
    }

    // MARK: Map

    private var map: some View {
        ZStack {
            MapCanvas(unit: unit, nav: nav).clipped().at(0, 112, 800, 368)
            Button(action: tap { if nav.route != nil { nav.open(.turns); unit.scroll(-99) } }) {
                HStack(spacing: 16) {
                    if let n = nav.next, n.turn.at - nav.travelled < 350 { TurnArrow(angle: n.turn.angle).frame(width: 42, height: 42) }
                    Text(nav.banner(unit)).navFace(27).lineLimit(1).minimumScaleFactor(0.55)
                }
                .padding(.horizontal, 14).frame(width: 800, height: 61).background(LinearGradient(colors: [Color(34, 37, 42), .black], startPoint: .top, endPoint: .bottom))
            }
            .buttonStyle(TouchStyle()).position(x: 400, y: 82)
            zoomKeys
            Button(action: tap { nav.open(.traffic) }) { Circle().fill(RadialGradient(colors: [Color(80, 190, 110), Color(18, 112, 52)], center: .center, startRadius: 4, endRadius: 40)).strokeBorder(Color(190, 230, 200), lineWidth: 2).overlay { Image(systemName: "car.2.fill").font(.system(size: 27)).foregroundStyle(.white) }.frame(width: 72) }
                .buttonStyle(TouchStyle()).position(x: 48, y: 368).accessibilityLabel("Traffic")
            if let n = nav.next { corner(unit.t("Turn In", "Abbiegen in"), nav.distance(n.turn.at - nav.travelled, unit), 0, 122, 170) }
            UnevenRoundedRectangle(topTrailingRadius: 26).fill(LinearGradient(colors: [Color(40, 43, 48), .black], startPoint: .top, endPoint: .bottom)).at(0, 414, 242, 66)
            UnevenRoundedRectangle(topLeadingRadius: 26).fill(LinearGradient(colors: [Color(40, 43, 48), .black], startPoint: .top, endPoint: .bottom)).at(608, 414, 192, 66)
            Button(action: tap(nav.back)) { Image(systemName: "arrow.uturn.backward").font(.system(size: 30, weight: .black)).frame(width: 80, height: 66) }.buttonStyle(TouchStyle()).position(x: 42, y: 447).accessibilityLabel("Back")
            VStack(spacing: 0) {
                Text(unit.t("Arrival", "Ankunft um")).navFace(15)
                Text(nav.route == nil ? "--:--" : arrival).navFace(25, true)
            }
            .position(x: 158, y: 447)
            Button(action: tap { nav.open(.trip) }) {
                VStack(spacing: 0) {
                    Text(unit.t("Speed", "Tempo")).navFace(15)
                    HStack(alignment: .firstTextBaseline, spacing: 3) { Text("\(speed)").navFace(27, true); Text(unit.metric ? "km/h" : "mph").navFace(13, true) }
                }
                .frame(width: 180, height: 66)
            }
            .buttonStyle(TouchStyle()).position(x: 708, y: 447).accessibilityLabel("Speed \(speed)")
        }
    }
    private var speed: Int { Int((nav.speed * (unit.metric ? 3.6 : 2.237)).rounded()) }
    private var arrival: String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: unit.time.addingTimeInterval(nav.eta))
        return unit.setting("format") == 1 ? String(format: "%d:%02d", c.hour!, c.minute!) : String(format: "%d:%02d", (c.hour! + 11) % 12 + 1, c.minute!)
    }
    private func corner(_ a: String, _ b: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat) -> some View {
        VStack(spacing: 1) { Text(a).navFace(14); Text(b).navFace(23, true) }.frame(width: w, height: 58)
            .background { UnevenRoundedRectangle(bottomTrailingRadius: 14, topTrailingRadius: 14).fill(.black.opacity(0.8)) }.at(x, y, w, 58)
    }
    private var zoomKeys: some View {
        ForEach([-1, 1], id: \.self) { n in
            Button(action: tap { nav.zoom(n) }) {
                Circle().fill(LinearGradient(colors: [Color(66, 70, 76).opacity(0.85), Color(20, 22, 26).opacity(0.85)], startPoint: .top, endPoint: .bottom)).strokeBorder(Color(190, 198, 206), lineWidth: 2)
                    .overlay { Image(systemName: n < 0 ? "plus" : "minus").font(.system(size: 32, weight: .black)) }.frame(width: 72)
            }
            .buttonStyle(TouchStyle()).buttonRepeatBehavior(.enabled).position(x: 752, y: n < 0 ? 168 : 256).accessibilityLabel(n < 0 ? "Zoom in" : "Zoom out")
        }
    }

    /// Looking around, or a chosen place with its Go key.
    private var pick: some View {
        let place = nav.screen == .place
        return ZStack {
            MapCanvas(unit: unit, nav: nav, pan: true).clipped().at(0, 51, 800, 429)
            PanArea(nav: nav).at(0, 51, 800, 429)
            if place, let t = nav.target {
                HStack { Text(t.name).navFace(24).lineLimit(1).minimumScaleFactor(0.6); Spacer(); Text(nav.distance((nav.streets.nodes[t.node] - nav.spot).length, unit)).navFace(19).foregroundStyle(Color(170, 196, 226)) }
                    .padding(.horizontal, 16).background { RoundedRectangle(cornerRadius: 8).fill(.black.opacity(0.82)).padding(.vertical, -16) }.frame(width: 560).position(x: 370, y: 92)
                navKey(unit.t("Go!", "Los!"), 600, 408, 188, Touch.green) { nav.start(unit) }
                navKey(nav.isSaved ? unit.t("Saved", "Gespeichert") : unit.t("Save", "Speichern"), 390, 408, 200, .white) { nav.save() }
            } else {
                Text(unit.t("Tap the map to choose a place", "Karte antippen, um einen Ort zu wählen")).navFace(20).padding(.horizontal, 16).padding(.vertical, 9).background { RoundedRectangle(cornerRadius: 8).fill(.black.opacity(0.8)) }.position(x: 370, y: 88)
            }
            navKey(unit.t("Back", "Zurück"), 12, 408, 160, .white) { nav.back() }
            zoomKeys
        }
    }
    private func navKey(_ s: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ c: Color, _ f: @escaping () -> Void) -> some View {
        Button(action: tap(f)) {
            Text(s).navFace(24, true).foregroundStyle(c).lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background { RoundedRectangle(cornerRadius: 9).fill(LinearGradient(colors: [Color(58, 62, 68), Color(18, 20, 24)], startPoint: .top, endPoint: .bottom)).strokeBorder(Color(150, 158, 166), lineWidth: 1.5) }
        }
        .buttonStyle(TouchStyle()).at(x, y, w, 62)
    }

    // MARK: Trip data and tools

    private var trip: some View {
        let next = nav.next, h = Int(nav.eta) / 3600, m = Int(nav.eta) / 60 % 60
        return ZStack {
            Rectangle().fill(RadialGradient(colors: [Color(24, 40, 110), .black], center: .init(x: 0.1, y: 0), startRadius: 10, endRadius: 420)).at(70, 51, 368, 429)
            side(up: nil, down: nil)
            Circle().fill(AngularGradient(colors: [Color(240, 244, 246), Color(110, 116, 122), Color(224, 228, 232), Color(90, 96, 102), Color(240, 244, 246)], center: .center)).frame(width: 324).position(x: 254, y: 264)
            Circle().fill(.black).frame(width: 278).position(x: 254, y: 264)
            HStack(alignment: .center, spacing: 5) {
                Text("\(speed)").navFace(56, true)
                VStack(spacing: -4) { Text(unit.metric ? "km" : "mi").navFace(20, true); Text("h").navFace(20, true) }
            }
            .position(x: 254, y: 264)
            Rectangle().fill(Color(14, 16, 19)).at(440, 51, 360, 429)
            cell(unit.t("Mileage", "Strecke"), nav.distance(nav.trip.distance, unit), 620, 118)
            cell(unit.t("Arrive In", "Ankunft in"), String(format: "%d:%02d", h, m), 530, 264)
            cell(unit.t("Arrive In", "Ankunft in"), nav.distance(nav.left, unit), 708, 264)
            cell(unit.t("Turn In", "Abbiegen in"), next.map { String(format: "%d:%02d", Int(($0.turn.at - nav.travelled) / 11.5) / 60, Int(($0.turn.at - nav.travelled) / 11.5) % 60) } ?? "0:00", 530, 410)
            cell(unit.t("Turn In", "Abbiegen in"), next.map { nav.distance($0.turn.at - nav.travelled, unit) } ?? "0 m", 708, 410)
        }
    }
    private func cell(_ a: String, _ b: String, _ x: CGFloat, _ y: CGFloat) -> some View {
        VStack(spacing: 4) { Text(a).navFace(19).foregroundStyle(Color(170, 176, 182)); Text(b).navFace(28, true) }.frame(width: 176).position(x: x, y: y)
    }

    private var whereAmI: some View {
        let s = nav.spot, lat = 44.6489 + s.y / 111_320, lon = 10.9420 + s.x / (111_320 * cos(44.65 * .pi / 180)), near = nav.streets.nearest(s)
        let crossing = nav.streets.junctions.min { (nav.streets.nodes[$0.node] - s).length < (nav.streets.nodes[$1.node] - s).length }
        return ZStack {
            side(up: nil, down: nil)
            VStack(alignment: .leading, spacing: 18) {
                fact(unit.t("Current Location", "Aktuelle Position"), String(format: "N %.5f°   E %.5f°", lat, lon))
                fact(unit.t("Nearest Address", "Nächste Adresse"), near.road + ", Modena")
                fact(unit.t("Nearest Junction", "Nächste Kreuzung"), crossing?.name ?? "")
                HStack(spacing: 14) { ForEach([MapPlace.Kind.hospital, .fuel, .parking], id: \.self) { k in Button(action: tap { nav.open(.kind(k)) }) { Text(Navigation.kindName(k, unit)).navFace(21).frame(width: 206, height: 66).background { RoundedRectangle(cornerRadius: 8).fill(Color(40, 44, 50)).strokeBorder(Color(120, 128, 136), lineWidth: 1.4) } }.buttonStyle(TouchStyle()) } }
            }
            .frame(width: 680, alignment: .leading).position(x: 436, y: 266)
        }
    }
    private func fact(_ a: String, _ b: String) -> some View { VStack(alignment: .leading, spacing: 3) { Text(a).navFace(18).foregroundStyle(Color(150, 176, 206)); Text(b).navFace(25).lineLimit(1).minimumScaleFactor(0.6) } }

    private var clocks: some View {
        let cities = [("Tokyo", "Asia/Tokyo"), ("London", "Europe/London"), ("New York", "America/New_York")]
        return ZStack {
            Rectangle().fill(Color(14, 16, 20)).at(0, 51, 70, 429)
            Image(systemName: "globe.europe.africa.fill").font(.system(size: 34)).position(x: 35, y: 100)
            sideKey("arrow.uturn.backward", "Back", 424, true) { nav.back() }
            Rectangle().fill(LinearGradient(colors: [Color(14, 52, 100), Color(6, 26, 56)], startPoint: .top, endPoint: .bottom)).at(362, 51, 438, 429)
            WorldMap().frame(width: 620, height: 330).frame(width: 438, height: 429).clipped().at(362, 51, 438, 429)
            ForEach(0..<3) { i in
                Rectangle().fill(LinearGradient(colors: [Color(18, 20, 24), Color(38, 41, 46)], startPoint: .top, endPoint: .bottom)).at(72, 53 + CGFloat(i) * 143, 288, 140)
                ClockFace(date: unit.time, zone: TimeZone(identifier: cities[i].1)!).frame(width: 84, height: 84).position(x: 122, y: 122 + CGFloat(i) * 143)
                VStack(alignment: .leading, spacing: 4) { Text(cities[i].0).navFace(20); Text(time(cities[i].1)).navFace(20); Text(day(cities[i].1)).navFace(16) }.frame(width: 185, alignment: .leading).position(x: 264, y: 122 + CGFloat(i) * 143)
            }
            ClockFace(date: unit.time, zone: TimeZone(identifier: "Europe/Rome")!).frame(width: 216, height: 216).position(x: 581, y: 206)
            VStack(spacing: 5) { Text("Modena, MO").navFace(20); Text(time("Europe/Rome")).navFace(20); Text(day("Europe/Rome")).navFace(16) }.position(x: 581, y: 382)
        }
    }
    private func time(_ zone: String) -> String { let f = DateFormatter(); f.timeZone = TimeZone(identifier: zone); f.dateFormat = unit.setting("format") == 1 ? "H:mm" : "h:mm"; return f.string(from: unit.time) }
    private func day(_ zone: String) -> String { let f = DateFormatter(); f.locale = Locale(identifier: "en_GB"); f.timeZone = TimeZone(identifier: zone); f.dateFormat = "EEE d MMM yyyy"; return f.string(from: unit.time) }

    private func calculator(convert: Bool) -> some View {
        let u = Navigation.units[nav.unit]
        let keys = convert ? ["7", "8", "9", "4", "5", "6", "1", "2", "3", ".", "0", "⌫"] : ["7", "8", "9", "÷", "4", "5", "6", "×", "1", "2", "3", "-", "0", ".", "=", "+"]
        let columns = convert ? 3 : 4, w: CGFloat = convert ? 130 : 132
        return ZStack {
            side(up: nil, down: nil)
            if convert {
                ForEach(0..<2) { i in
                    Button(action: tap(nav.nextUnit)) {
                        HStack { Text(i == 0 ? nav.display : nav.converted).navFace(30, true).lineLimit(1).minimumScaleFactor(0.5); Spacer(); Text(i == 0 ? u.0 : u.1).navFace(24).foregroundStyle(Color(150, 176, 206)) }
                            .padding(.horizontal, 16).frame(width: 278, height: 92).background { RoundedRectangle(cornerRadius: 8).fill(Color(34, 38, 44)).strokeBorder(Color(120, 128, 136), lineWidth: 1.4) }
                    }
                    .buttonStyle(TouchStyle()).position(x: 226, y: 160 + CGFloat(i) * 150)
                }
                Image(systemName: "equal").font(.system(size: 34, weight: .bold)).position(x: 226, y: 235)
            } else {
                Text(nav.display).navFace(38, true).lineLimit(1).minimumScaleFactor(0.5).frame(width: 520, height: 68, alignment: .trailing).padding(.horizontal, 14)
                    .background { RoundedRectangle(cornerRadius: 8).fill(LinearGradient(colors: [Color(24, 28, 34), Color(48, 54, 62)], startPoint: .top, endPoint: .bottom)) }.position(x: 370, y: 96)
                calcKey("C", 660, 62, 128, 68)
            }
            ForEach(Array(keys.enumerated()), id: \.offset) { i, k in
                calcKey(k, (convert ? 388 : 88) + CGFloat(i % columns) * (w + (convert ? 5 : 45)), (convert ? 64 : 144) + CGFloat(i / columns) * (convert ? 103 : 83), convert ? w : w + 37, convert ? 96 : 76)
            }
        }
    }
    private func calcKey(_ k: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> some View {
        Button(action: tap { nav.key(k) }) { Text(k).navFace(32, true).frame(maxWidth: .infinity, maxHeight: .infinity).background { RoundedRectangle(cornerRadius: 8).fill(LinearGradient(colors: [Color(66, 71, 78), Color(28, 31, 36)], startPoint: .top, endPoint: .bottom)).strokeBorder(Color(110, 118, 126), lineWidth: 1.2) } }
            .buttonStyle(TouchStyle()).at(x, y, w, h)
    }
}

/// Follows the finger over the map; a tap picks a spot.
private struct PanArea: View {
    let nav: Navigation
    @State private var last = CGSize.zero
    var body: some View {
        GeometryReader { g in
            Color.clear.contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 8).onChanged { v in
                    let k = nav.scale / 215
                    nav.drag(Spot(-(v.translation.width - last.width) * k, (v.translation.height - last.height) * k))
                    last = v.translation
                }.onEnded { _ in last = .zero })
                .onTapGesture { p in
                    let k = nav.scale / 215
                    nav.pick(nav.pan + Spot((p.x - g.size.width / 2) * k, -(p.y - g.size.height / 2) * k))
                }
        }
    }
}

// MARK: - Pictures

private struct WhereToIcon: View {
    var body: some View {
        Canvas { ctx, s in
            ctx.scaleBy(x: s.width / 150, y: s.height / 110)
            var cross = Path()                 // a second road under the arrow
            cross.move(to: CGPoint(x: 78, y: 82)); cross.addLine(to: CGPoint(x: 146, y: 58)); cross.move(to: CGPoint(x: 92, y: 52)); cross.addLine(to: CGPoint(x: 134, y: 92))
            ctx.stroke(cross, with: .color(Color(20, 24, 34)), lineWidth: 15)
            var p = Path()
            p.move(to: CGPoint(x: 22, y: 104)); p.addCurve(to: CGPoint(x: 102, y: 28), control1: CGPoint(x: 22, y: 40), control2: CGPoint(x: 60, y: 20))
            p.addLine(to: CGPoint(x: 100, y: 12)); p.addLine(to: CGPoint(x: 132, y: 52)); p.addLine(to: CGPoint(x: 86, y: 66)); p.addLine(to: CGPoint(x: 92, y: 50))
            p.addCurve(to: CGPoint(x: 58, y: 104), control1: CGPoint(x: 70, y: 48), control2: CGPoint(x: 58, y: 70)); p.closeSubpath()
            ctx.fill(p, with: .linearGradient(Gradient(colors: [Color(244, 247, 250), Color(120, 126, 134)]), startPoint: CGPoint(x: 90, y: 10), endPoint: CGPoint(x: 30, y: 104)))
        }
    }
}

private struct FoldedMapIcon: View {
    var body: some View {
        Canvas { ctx, s in
            ctx.scaleBy(x: s.width / 150, y: s.height / 110)
            let top = [CGPoint(x: 38, y: 26), CGPoint(x: 66, y: 14), CGPoint(x: 90, y: 30), CGPoint(x: 126, y: 16)], low = [CGPoint(x: 20, y: 84), CGPoint(x: 56, y: 72), CGPoint(x: 88, y: 98), CGPoint(x: 134, y: 78)]
            for i in 0..<3 {
                var p = Path(); p.addLines([top[i], top[i + 1], low[i + 1], low[i]]); p.closeSubpath()
                ctx.fill(p, with: .linearGradient(Gradient(colors: i == 1 ? [Color(190, 196, 202), Color(120, 126, 132)] : [Color(246, 248, 250), Color(176, 182, 188)]), startPoint: top[i], endPoint: low[i]))
            }
            var land = Path(); land.addLines([CGPoint(x: 36, y: 48), CGPoint(x: 52, y: 36), CGPoint(x: 60, y: 50), CGPoint(x: 76, y: 44), CGPoint(x: 84, y: 62), CGPoint(x: 70, y: 74), CGPoint(x: 52, y: 62), CGPoint(x: 34, y: 70)]); land.closeSubpath()
            land.addLines([CGPoint(x: 100, y: 36), CGPoint(x: 120, y: 32), CGPoint(x: 126, y: 52), CGPoint(x: 112, y: 70), CGPoint(x: 100, y: 58)]); land.closeSubpath()
            ctx.fill(land, with: .color(Color(70, 78, 88).opacity(0.65)))
        }
    }
}

private struct TurnArrow: View {
    let angle: Double
    var body: some View {
        Canvas { ctx, s in
            let c = CGPoint(x: s.width / 2, y: s.height * 0.55), l = s.width * 0.42, tip = CGPoint(x: c.x + sin(angle) * l, y: c.y - cos(angle) * l)
            var p = Path(); p.move(to: CGPoint(x: c.x, y: s.height)); p.addLine(to: c); p.addLine(to: tip)
            ctx.stroke(p, with: .color(.white), style: StrokeStyle(lineWidth: 8, lineJoin: .round))
            var h = Path()
            for (a, d) in [(0.0, 13.0), (2.2, 13.0), (-2.2, 13.0)] { let q = CGPoint(x: tip.x + sin(angle + a) * d, y: tip.y - cos(angle + a) * d); if a == 0 { h.move(to: q) } else { h.addLine(to: q) } }
            h.closeSubpath()
            ctx.fill(h, with: .color(.white))
        }
    }
}

/// Black dial in a silver ring.
struct ClockFace: View {
    let date: Date, zone: TimeZone
    var body: some View {
        Canvas { ctx, s in
            var cal = Calendar(identifier: .gregorian); cal.timeZone = zone
            let d = cal.dateComponents([.hour, .minute, .second], from: date), r = min(s.width, s.height) / 2, c = CGPoint(x: s.width / 2, y: s.height / 2)
            ctx.fill(circle(c, r), with: .linearGradient(Gradient(colors: [Color(250, 252, 254), Color(120, 126, 132)]), startPoint: .zero, endPoint: CGPoint(x: s.width, y: s.height)))
            ctx.fill(circle(c, r * 0.88), with: .color(.black))
            func ray(_ a: Double, _ from: CGFloat, _ to: CGFloat, _ w: CGFloat, _ col: Color) {
                var p = Path(); p.move(to: CGPoint(x: c.x + sin(a) * r * from, y: c.y - cos(a) * r * from)); p.addLine(to: CGPoint(x: c.x + sin(a) * r * to, y: c.y - cos(a) * r * to))
                ctx.stroke(p, with: .color(col), style: StrokeStyle(lineWidth: w * r / 100, lineCap: .round))
            }
            for i in 0..<60 where i % 5 == 0 || r > 60 { ray(Double(i) / 30 * .pi, i % 5 == 0 ? 0.70 : 0.78, 0.82, i % 5 == 0 ? 4.5 : 1.6, .white) }
            let m = Double(d.minute!) + Double(d.second!) / 60, h = Double(d.hour! % 12) + m / 60
            ray(h / 6 * .pi, 0, 0.45, 7, .white); ray(m / 30 * .pi, 0, 0.68, 5, .white); ray(Double(d.second!) / 30 * .pi, -0.12, 0.74, 2, Touch.red)
        }
        .accessibilityLabel("Clock")
    }
}
