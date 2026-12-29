import SwiftUI

/// The picture on the unit's screen, 800 × 600 points, redrawn after the owner's booklet of the 2014 Ghibli.
struct TouchScreen: View {
    let unit: HeadUnit

    var body: some View {
        ZStack {
            Color.black
            switch unit.power {
            case .off, .dark: EmptyView()
            case .booting: Welcome(unit: unit, ready: false)
            case .disclaimer: Welcome(unit: unit, ready: true)
            case .on: main
            }
        }
        .frame(width: Touch.size.width, height: Touch.size.height)
        .overlay { Color.black.opacity(1 - unit.brightness).allowsHitTesting(false) }
        .overlay { if unit.power == .dark { Color.black.contentShape(Rectangle()).onTapGesture { unit.wake() }.accessibilityLabel("Screen off, tap to turn on").accessibilityAddTraits(.isButton) } }
        .clipped()
        .foregroundStyle(.white)
    }

    private var main: some View {
        ZStack {
            Pinstripes(from: 440).equatable()
            page
            if unit.popup != nil && unit.popup != .controls { Color.black.opacity(0.62).frame(width: 800, height: 430).position(x: 400, y: 265).contentShape(Rectangle()).onTapGesture {} }
            StatusBar(unit: unit)
            MenuRow(unit: unit)
            Popups(unit: unit)
        }
    }

    @ViewBuilder private var page: some View {
        switch unit.page {
        case .radio: RadioPage(unit: unit)
        case .browse: BrowsePage(unit: unit)
        case .audio: AudioPage(unit: unit)
        case .player: PlayerPage(unit: unit)
        case .library: LibraryPage(unit: unit)
        case .info: PlayerPage(unit: unit)
        case .climate: ClimatePage(unit: unit)
        case .rearClimate: RearClimatePage(unit: unit)
        case .nav: NavPages(unit: unit, nav: unit.navigation)
        case .phone: PhonePage(unit: unit)
        case .recents, .phonebook, .messages: PhoneLists(unit: unit)
        case .devices: DevicesPage(unit: unit)
        case .settings(let m): SettingsPage(unit: unit, menu: m)
        }
    }
}

/// Fine blue lines fanning out towards the lower edge.
struct Pinstripes: View, Equatable {
    var from: CGFloat = 330
    var body: some View {
        Canvas { ctx, size in
            let h = size.height - from
            ctx.fill(Path(CGRect(x: 0, y: from, width: 800, height: h)), with: .linearGradient(
                Gradient(stops: [.init(color: .clear, location: 0), .init(color: Color(9, 17, 48), location: 0.4), .init(color: Color(18, 38, 118), location: 1)]),
                startPoint: CGPoint(x: 0, y: from), endPoint: CGPoint(x: 0, y: size.height)))
            var p = Path()
            for i in -78...78 {
                let x = 400 + CGFloat(i) * 6.4, s: CGFloat = i < 0 ? -1 : 1
                p.move(to: CGPoint(x: x, y: from))
                p.addQuadCurve(to: CGPoint(x: x + s * pow(abs(CGFloat(i)), 1.7) * 0.30, y: size.height), control: CGPoint(x: x, y: from + h * 0.62))
            }
            ctx.stroke(p, with: .linearGradient(Gradient(colors: [Color(40, 80, 200).opacity(0), Color(62, 112, 232).opacity(0.62)]), startPoint: CGPoint(x: 0, y: from), endPoint: CGPoint(x: 0, y: size.height)), lineWidth: 1.5)
        }
        .allowsHitTesting(false)
    }
}

/// Logo, notice and seat keys after switching on.
struct Welcome: View {
    let unit: HeadUnit
    let ready: Bool
    var body: some View {
        ZStack {
            Pinstripes().equatable()
            Diamond().equatable()
            TridentShape().fill(.white).stroke(.white, style: StrokeStyle(lineWidth: 2.4, lineJoin: .round)).frame(width: 48, height: 68).position(x: 278, y: 309)
            Text("MASERATI").font(.custom("TimesNewRomanPS-BoldMT", fixedSize: 37)).tracking(1.5).fixedSize().scaleEffect(x: 0.98).position(x: 416, y: 306)
            Text("TOUCH CONTROL").font(.system(size: 19, weight: .heavy).width(.expanded)).fixedSize().frame(width: 210).scaleEffect(x: 0.96, y: 0.9).position(x: 416, y: 333)
            if ready { notice }
        }
        .accessibilityElement(children: .contain)
    }

    private var notice: some View {
        ZStack {
            VStack(spacing: 0) {
                Text(unit.t("Important:", "WICHTIG")).face(27, true)
                ForEach(unit.memory.german
                    ? ["Bitte achten Sie beim Betreiben des Fahrzeugs auf eine sichere Fahrweise und beachten", "Sie alle Verkehrsregeln und anderen gesetzlichen Regelungen.",
                       "Sie übernehmen die volle Verantwortung und tragen alle Risiken, die sich aus der", "Verwendung der Funktionen und Anwendungen in diesem Fahrzeug ergeben.",
                       "Verwenden Sie sie nur, wenn die entsprechende Sicherheit gewährleistet ist."]
                    : ["Always obey traffic laws and pay attention to the road.", "Some features are limited while the vehicle is in motion.", "Please read the owner's manual for complete details."], id: \.self) {
                    Text($0).face(unit.memory.german ? 17.3 : 19, true).lineLimit(1).minimumScaleFactor(0.7).frame(height: 22.5)
                }
            }
            .frame(width: 720).position(x: 400, y: unit.memory.german ? 78 : 62)
            Button(action: unit.accept) {
                Text(unit.t("Accept", "Akzeptieren")).face(26, true).frame(width: 152, height: 36)
                    .background { RoundedRectangle(cornerRadius: 9).fill(LinearGradient(colors: [Color(30, 58, 112), Color(66, 108, 178)], startPoint: .top, endPoint: .bottom)).strokeBorder(Color(190, 214, 236), lineWidth: 2.5) }
                    .frame(width: 210, height: 62)
            }
            .buttonStyle(TouchStyle()).position(x: 388, y: 169)
            seat(.driver, false, 51); seat(.driver, true, 192); seat(.passenger, true, 477); seat(.passenger, false, 621)
            Text(unit.t("driver", "Fahrer")).face(23, true).position(x: 107, y: 573)
            Text(unit.t("passenger", "Beifahrer")).face(23, true).position(x: 678, y: 573)
        }
    }

    private func seat(_ who: HeadUnit.Seat, _ vented: Bool, _ x: CGFloat) -> some View {
        let level = (vented ? unit.vent : unit.heat)[who] ?? 0
        return Button { vented ? unit.toggleVent(who) : unit.toggleHeat(who) } label: {
            SeatIcon(vented: vented, mirrored: who == .passenger).frame(width: 56, height: 52).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    RoundedRectangle(cornerRadius: 9)
                        .fill(LinearGradient(colors: level > 0 ? [Color(70, 160, 235), Color(120, 205, 255)] : [Color(40, 92, 168), Color(56, 120, 200)], startPoint: .top, endPoint: .bottom)).strokeBorder(Color(176, 218, 238), lineWidth: 3)
                }
                .overlay(alignment: .bottom) { HStack(spacing: 5) { ForEach(0..<level, id: \.self) { _ in Capsule().frame(width: 20, height: 5) } }.padding(.bottom, 7) }
        }
        .buttonStyle(TouchStyle()).at(x, 460, 114, 89)
        .accessibilityLabel((vented ? unit.t("Vented seat", "Sitz belüftet") : unit.t("Heated seat", "Sitz beheizt")) + ", " + (who == .driver ? unit.t("driver", "Fahrer") : unit.t("passenger", "Beifahrer")))
        .accessibilityValue(["off", "low", "high"][level])
    }
}

struct TridentShape: Shape {
    func path(in r: CGRect) -> Path { trident(centre: CGPoint(x: r.midX, y: r.midY), height: r.height) }
}

/// Glowing diamond of tilted dots.
private struct Diamond: View, Equatable {
    var body: some View {
        Canvas { ctx, _ in
            let c = CGPoint(x: 413, y: 322)
            var glow = ctx
            glow.addFilter(.blur(radius: 26))
            var shape = Path()
            shape.addLines([CGPoint(x: c.x - 14, y: c.y - 138), CGPoint(x: c.x + 92, y: c.y - 40), CGPoint(x: c.x + 10, y: c.y + 138), CGPoint(x: c.x - 92, y: c.y + 20)])
            shape.closeSubpath()
            glow.fill(shape, with: .color(Color(20, 40, 255).opacity(0.95)))
            for row in -11...11 {
                for column in -6...6 {
                    // Slanted rows, every other one shifted by half a step; large in the middle, vanishing at the rim.
                    let shift: CGFloat = row % 2 == 0 ? 0 : 7.6
                    let x = CGFloat(column) * 15.2 + shift - CGFloat(row) * -0.9, y = CGFloat(row) * 11.4 + x * 0.36
                    let d = pow(abs(x) / 82, 1.25) + pow(abs(CGFloat(row) * 11.4) / 134, 1.25)
                    guard d < 1 else { continue }
                    let size = 8.6 * pow(1 - d, 0.4)
                    var dot = ctx
                    dot.translateBy(x: c.x + x, y: c.y + y)
                    dot.rotate(by: .degrees(-20))
                    dot.fill(Path(ellipseIn: CGRect(x: -size * 0.62, y: -size, width: size * 1.24, height: size * 2)), with: .color(Color(10 + 14 * (1 - d), 128 + 104 * (1 - d), 236 + 14 * d)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

private struct StatusBar: View {
    let unit: HeadUnit
    var body: some View {
        ZStack {
            Rectangle().fill(LinearGradient(colors: [Color(12, 16, 22), Color(28, 35, 43)], startPoint: .top, endPoint: .bottom)).at(0, 0, 800, 51)
            if unit.showsClimateTemperatures {
                Text(unit.degrees(unit.memory.climate.left)).face(30).position(x: 38, y: 27)
                Text(unit.degrees(unit.memory.climate.right)).face(30).position(x: 765, y: 27)
            }
            let hidden = (unit.page == .radio && !unit.memory.onPlayer) || ((unit.page == .player || unit.page == .info) && unit.memory.onPlayer)
            if unit.volumeShown {
                Text(unit.t("Volume ", "Lautstärke ") + "\(unit.memory.volume)").face(26).position(x: 220, y: 28)
            } else if !hidden {
                HStack(spacing: 7) {
                    SourceIcon(name: unit.sourceText.icon).frame(width: 22, height: 24)
                    Text(unit.sourceText.text).face(26).lineLimit(1)
                }
                .frame(width: 240).position(x: 210, y: 28)
            }
            Button(action: unit.openClockSettings) { Text(unit.clock).face(36).monospacedDigit().frame(width: 130, height: 50) }.buttonStyle(TouchStyle()).position(x: 400, y: 26)
            HStack(alignment: .firstTextBaseline, spacing: 9) {
                let p = unit.outside.split(separator: " ")
                Text(p[0]).face(28)
                Text(p[1]).face(19)
            }
            .position(x: 572, y: 27)
        }
        .foregroundStyle(Color(232, 238, 243))
    }
}

struct SourceIcon: View {
    let name: String
    var body: some View {
        switch name {
        case "radio": Image(systemName: "antenna.radiowaves.left.and.right").resizable().scaledToFit()
        case "usb": USBShape().stroke(style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round)).overlay { USBShape(dots: true).fill() }
        case "bluetooth": BluetoothShape().stroke(style: StrokeStyle(lineWidth: 2.8, lineJoin: .miter)).padding(.vertical, 1)
        case "disc": Image(systemName: "opticaldisc").resizable().scaledToFit()
        case "sd": Image(systemName: "sdcard.fill").resizable().scaledToFit()
        default: Image(systemName: "cable.connector").resizable().scaledToFit()
        }
    }
}
/// Generic plug symbol: a stem with two branches.
struct USBShape: Shape {
    var dots = false
    func path(in r: CGRect) -> Path {
        let x = r.midX, h = r.height, y = r.minY
        var p = Path()
        if dots {
            p.addLines([CGPoint(x: x, y: y), CGPoint(x: x + h * 0.13, y: y + h * 0.2), CGPoint(x: x - h * 0.13, y: y + h * 0.2)]); p.closeSubpath()
            p.addEllipse(in: CGRect(x: x - h * 0.12, y: y + h * 0.78, width: h * 0.24, height: h * 0.24)); p.addEllipse(in: CGRect(x: x - h * 0.35, y: y + h * 0.34, width: h * 0.16, height: h * 0.16))
            p.addRect(CGRect(x: x + h * 0.2, y: y + h * 0.26, width: h * 0.15, height: h * 0.15))
        } else {
            p.move(to: CGPoint(x: x, y: y + h * 0.15)); p.addLine(to: CGPoint(x: x, y: y + h * 0.9))
            p.move(to: CGPoint(x: x, y: y + h * 0.75)); p.addLine(to: CGPoint(x: x - h * 0.27, y: y + h * 0.6)); p.addLine(to: CGPoint(x: x - h * 0.27, y: y + h * 0.42))
            p.move(to: CGPoint(x: x, y: y + h * 0.65)); p.addLine(to: CGPoint(x: x + h * 0.27, y: y + h * 0.5)); p.addLine(to: CGPoint(x: x + h * 0.27, y: y + h * 0.36))
        }
        return p
    }
}
struct BluetoothShape: Shape {
    func path(in r: CGRect) -> Path {
        let x = r.midX, h = r.height, w = h * 0.26, y = r.minY
        var p = Path()
        p.addLines([CGPoint(x: x - w, y: y + h * 0.27), CGPoint(x: x + w, y: y + h * 0.73), CGPoint(x: x, y: y + h), CGPoint(x: x, y: y), CGPoint(x: x + w, y: y + h * 0.27), CGPoint(x: x - w, y: y + h * 0.73)])
        return p
    }
}

private struct MenuRow: View {
    let unit: HeadUnit
    var body: some View {
        let c = unit.memory.climate
        ForEach(HeadUnit.Tab.allCases, id: \.self) { tab in
            let name = [unit.t("Radio", "Radio"), unit.t("Player", "Spieler"), unit.t("Controls", "Strgn"), unit.t("Climate", "Klima"), unit.t("Nav", "Navigation"), unit.t("Phone", "Telefon"), unit.t("Settings", "Einstellng")][tab.rawValue]
            let on = tab == unit.tab || (tab == .controls && unit.popup == .controls)
            Button { unit.select(tab) } label: {
                ZStack {
                    MenuIcon(tab: tab, on: on, text: tab == .nav ? unit.navigation.compass(german: unit.memory.german) : !c.on ? unit.t("OFF", "AUS") : "A",
                             air: tab == .climate && c.on && !c.auto ? (c.frontDefrost ? 3 : c.air) : nil)
                        .frame(width: 112, height: 78).offset(y: -14)
                    Text(name).face(21).foregroundStyle(Color(238, 243, 248)).shadow(color: .black, radius: 1.5, y: 1).fixedSize().offset(y: 34)
                }
                .frame(width: 113, height: 116)
            }
            .buttonStyle(TouchStyle())
            .position(x: [55, 170, 285, 400, 515, 630, 742][tab.rawValue], y: 541)
            .accessibilityLabel(["Radio", "Player", "Controls", "Climate", "Navigation", "Phone", "Settings"][tab.rawValue]).accessibilityAddTraits(on ? .isSelected : [])
        }
    }
}

// MARK: - Radio

private struct RadioPage: View {
    let unit: HeadUnit
    var body: some View {
        let band = unit.memory.band
        ZStack {
            presets
            Key(name: "FM", on: band == .fm) { unit.select(Band.fm) } label: { Text("FM").face(28) }.at(band == .fm ? 14 : 21, band == .fm ? 139 : 145, band == .fm ? 70 : 57, band == .fm ? 70 : 57)
            Key(name: "AM", on: band.isAM, action: unit.selectAM) { Text("AM").face(25) }.at(band.isAM ? 14 : 21, band.isAM ? 227 : 234, band.isAM ? 70 : 57, band.isAM ? 70 : 57)
            Key(name: "DAB", on: band == .dab) { unit.select(Band.dab) } label: { Text("DAB").face(24) }.at(band == .dab ? 14 : 21, band == .dab ? 313 : 319, band == .dab ? 70 : 57, band == .dab ? 70 : 57)
            if unit.mapPreview { small } else { large }
            Key(name: "Map preview", on: unit.mapPreview, radius: 7, action: unit.toggleMap) { MapKeyLabel(text: unit.t("map", "Karte")) }.at(722, 150, 58, 56)
            if unit.mapPreview {
                Image(systemName: "arrowtriangle.right.fill").font(.system(size: 26)).foregroundStyle(Color(58, 76, 98)).position(x: 709, y: 178)
                MapCanvas(unit: unit, nav: unit.navigation, preview: true).at(230, 126, 470, 276).clipShape(Path(roundedRect: CGRect(x: 230, y: 126, width: 470, height: 276), cornerRadius: 7))
                RoundedRectangle(cornerRadius: 7).strokeBorder(Color(196, 208, 220), lineWidth: 1.6).at(230, 126, 470, 276)
            }
            bottom
        }
    }

    private var presets: some View {
        Strip {
            ForEach(0..<6, id: \.self) { n in
                let i = unit.presetPage * 6 + n, f = unit.presets[i], on = f > 0 && f == unit.frequency
                PresetKey(number: i + 1, text: f > 0 ? unit.label(f) : nil, hint: unit.t("HOLD to Set", "Einstll\ngdrck haltn"), on: on || unit.stored == i,
                          tap: { unit.tapPreset(i) }, hold: { unit.storePreset(i) })
            }
            Segment(name: "More presets", last: true, action: unit.turnPresets) { Image(systemName: unit.presetPage == 0 ? "chevron.right" : "chevron.left").font(.system(size: 28, weight: .heavy)) }
        }
        .at(8, 56, 787, 60)
    }

    private var small: some View {
        ZStack {
            Text(unit.station?.news == true ? "News" : "").face(20).frame(width: 130, alignment: .leading).position(x: 161, y: 238)
            Text(name).face(20).lineLimit(1).minimumScaleFactor(0.7).frame(width: 128, alignment: .leading).position(x: 160, y: 268)
            Text(flag).face(21).position(x: 153, y: 350)
        }
    }
    private var large: some View {
        ZStack {
            Text(unit.station?.news == true ? "News" : "").face(27).position(x: 400, y: 155)
            Text(name).face(62).lineLimit(1).minimumScaleFactor(0.5).frame(width: 520).position(x: 400, y: 212)
            Text(flag).face(20).position(x: 688, y: 200).opacity(unit.station == nil ? 0 : 1)
            if unit.memory.band.isAM {
                HStack(spacing: 24) {
                    ForEach([(Band.sw, "SW", "KW"), (.mw, "MW", "MW"), (.lw, "LW", "LW")], id: \.0) { b, en, de in
                        Key(name: en, on: unit.memory.band == b) { unit.select(b) } label: { Text(unit.t(en, de)).face(23) }.frame(width: 58, height: 56)
                    }
                }
                .position(x: 400, y: 312)
            } else {
                Text(unit.station?.text ?? "").face(27).multilineTextAlignment(.center).frame(width: 560).position(x: 400, y: 310)
            }
        }
    }
    private var name: String { unit.label(unit.frequency) }
    private var flag: String { guard let s = unit.station, unit.memory.band == .fm else { return "" }; return s.name.isEmpty ? "ST" : s.news ? "TP" : "ST" }

    private var bottom: some View {
        Strip {
            Segment(name: "Browse", action: unit.openBrowse) { Text(unit.t("browse", "durchsu")).face(26) }
            Segment(name: "Seek down") { unit.seek(-1) } label: { Image(systemName: "backward.end.alt.fill").font(.system(size: 26)) }
            Segment(name: "Tune") { unit.show(.tune) } label: { HStack(spacing: 5) { Image(systemName: "circle.grid.3x3.fill").font(.system(size: 27)); Text(unit.t("tune", "abstmn")).face(26) } }
            Segment(name: "Seek up") { unit.seek(1) } label: { Image(systemName: "forward.end.alt.fill").font(.system(size: 26)) }
            Segment(name: "Audio", last: true, action: unit.openAudio) { Text(unit.t("audio", "Audio")).face(26) }
        }
        .at(8, 409, 787, 58)
    }
}

struct MapKeyLabel: View {
    let text: String
    var body: some View {
        VStack(spacing: 1) {
            Canvas { ctx, s in                 // a road running to the horizon
                var hill = Path(); hill.addLines([CGPoint(x: 0, y: s.height), CGPoint(x: s.width * 0.32, y: 0), CGPoint(x: s.width * 0.68, y: 0), CGPoint(x: s.width, y: s.height)])
                ctx.fill(hill, with: .foreground)
                var road = Path(); road.addLines([CGPoint(x: s.width * 0.38, y: s.height), CGPoint(x: s.width * 0.48, y: 0), CGPoint(x: s.width * 0.52, y: 0), CGPoint(x: s.width * 0.62, y: s.height)])
                ctx.fill(road, with: .color(Color(40, 70, 120)))
            }
            .frame(width: 34, height: 17)
            Text(text).face(16)
        }
    }
}

private struct PresetKey: View {
    let number: Int, text: String?, hint: String, on: Bool
    let tap: () -> Void, hold: () -> Void
    @State private var held = false
    var body: some View {
        ZStack {
            if on { Rectangle().fill(Touch.lit) }
            Text("\(number)").face(16, true).position(x: 12, y: 12)
            if let text { Text(text).face(20.5).lineLimit(1).minimumScaleFactor(0.55).padding(.horizontal, 6).offset(y: 11) }
            else { Text(hint).face(15.5).foregroundStyle(Touch.dim).multilineTextAlignment(.center).lineSpacing(-2).lineLimit(2).minimumScaleFactor(0.7).padding(.leading, 18).padding(.trailing, 5).offset(y: hint.contains("\n") ? 6 : 11) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .trailing) { Rectangle().fill(Touch.edge.opacity(0.8)).frame(width: 1.4) }
        .contentShape(Rectangle())
        .onTapGesture(perform: tap)
        .onLongPressGesture(minimumDuration: 1.6) { hold() }
        .accessibilityElement().accessibilityLabel("Preset \(number), \(text ?? "empty")").accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { tap() }.accessibilityAction(named: "Store station") { hold() }
    }
}

private struct BrowsePage: View {
    let unit: HeadUnit
    var body: some View {
        let band = unit.memory.band.isAM ? "AM" : unit.memory.band.rawValue.uppercased()
        ZStack {
            Crumbs(unit: unit, path: [band, unit.showAll ? unit.t("All", "Alle") : unit.t("Presets", "Voreinstellungen")])
            SideTab(text: unit.t("All", "Alle"), icon: "list.bullet", on: unit.showAll) { unit.browseAll(true) }.at(8, 118, 92, 64)
            SideTab(text: "Presets", icon: "rectangle.split.3x1.fill", on: !unit.showAll) { unit.browseAll(false) }.at(8, 184, 92, 64)
            ListPanel(unit: unit).at(100, 118, 695, 338)
            Text(unit.countText).face(16).frame(width: 300, alignment: .leading).position(x: 255, y: 470)
        }
    }
}

struct SideTab: View {
    let text: String
    var icon: String? = nil
    let on: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                if let icon { Image(systemName: icon).font(.system(size: 19, weight: .bold)) }
                Text(text).face(17).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6)
            }
            .padding(.horizontal, 3).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { if on { Rectangle().fill(Touch.lit) } else { Rectangle().fill(Color(20, 28, 38)) } }
            .overlay { Rectangle().strokeBorder(Touch.edge.opacity(0.5), lineWidth: 1) }
        }
        .buttonStyle(TouchStyle()).accessibilityLabel(text.replacingOccurrences(of: "\n", with: " ")).accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: - Audio

private struct AudioPage: View {
    let unit: HeadUnit
    var body: some View {
        let names = [unit.t("Balance/Fade", "Balance/Fading"), "Equalizer", unit.t("Speed Adjusted Vol.", "Lautst abh v Geschw"), unit.t("Music Info Cleanup", "Musikinfo-Cleanup"), unit.t("Surround Sound", "Surround-Klang")]
        ZStack {
            Crumbs(unit: unit, path: [unit.t("Settings", "Einstellungen"), "Audio"])
            RoundedRectangle(cornerRadius: 6).fill(Color(16, 23, 33)).at(8, 118, 787, 352)
            ForEach(0..<5) { i in
                Key(name: names[i], on: unit.audioSection == i) { unit.beep(); unit.audioSection = i } label: { Text(names[i]).face(25).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 6) }
                    .at(14, 128 + CGFloat(i) * 69, 290, 56)
            }
            switch unit.audioSection {
            case 0: balance
            case 1: equalizer
            case 2: speed
            case 3: cleanup
            default: surround
            }
        }
    }

    private var balance: some View {
        let c = CGPoint(x: 553, y: 296), size = CGSize(width: 224, height: 222)
        return ZStack {
            Rectangle().fill(LinearGradient(colors: [Color(150, 160, 168), Color(92, 102, 112)], startPoint: .top, endPoint: .bottom)).frame(width: size.width, height: size.height).position(c)
            ForEach(0..<4) { i in CarSeatTop().frame(width: 76, height: 88).position(x: c.x + (i % 2 == 0 ? -52 : 52), y: c.y + (i < 2 ? -52 : 54)) }
            Path { p in p.move(to: CGPoint(x: c.x, y: c.y - 111)); p.addLine(to: CGPoint(x: c.x, y: c.y + 111)); p.move(to: CGPoint(x: c.x - 112, y: c.y)); p.addLine(to: CGPoint(x: c.x + 112, y: c.y)) }.stroke(Color(40, 50, 60), lineWidth: 3)
            Circle().fill(Color(94, 156, 226)).strokeBorder(Color(210, 230, 248), lineWidth: 2).frame(width: 44).overlay { Image(systemName: "speaker.fill").font(.system(size: 22)).foregroundStyle(Color(20, 40, 70)) }
                .position(x: c.x + CGFloat(unit.memory.balance) * 9, y: c.y - CGFloat(unit.memory.fade) * 9)
                .accessibilityLabel("Balance \(unit.memory.balance), fade \(unit.memory.fade)")
            Color.clear.contentShape(Rectangle()).frame(width: size.width, height: size.height).position(c)
                .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .local).onChanged { v in
                    unit.memory.balance = Int(((v.location.x - c.x) / 9).rounded()).clamped(-10, 10)
                    unit.memory.fade = -Int(((v.location.y - c.y) / 9).rounded()).clamped(-10, 10)
                })
            side(unit.t("Front", "Vorn"), 0, c.x - 44, 130, 88, 50) { unit.memory.fade = min(10, unit.memory.fade + 1) }
            side(unit.t("Rear", "Hinten"), 2, c.x - 44, 412, 88, 50) { unit.memory.fade = max(-10, unit.memory.fade - 1) }
            side(unit.t("Left", "Links"), 3, 336, 270, 92, 54) { unit.memory.balance = max(-10, unit.memory.balance - 1) }
            side(unit.t("Right", "Rechts"), 1, 678, 270, 92, 54) { unit.memory.balance = min(10, unit.memory.balance + 1) }
            if unit.memory.balance != 0 || unit.memory.fade != 0 {
                Key(name: "Centre") { unit.beep(); unit.memory.balance = 0; unit.memory.fade = 0 } label: { Text("C").face(24) }.at(712, 412, 54, 50)
            }
        }
    }
    private func side(_ text: String, _ way: Int, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ f: @escaping () -> Void) -> some View {
        Button { unit.beep(); f() } label: {
            Text(text).face(21).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 8).offset(y: way == 0 ? 3 : way == 2 ? -3 : 0).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background { ArrowKey(way: way).fill(Touch.plate).stroke(Touch.edge, lineWidth: 1.6) }
        }
        .buttonStyle(TouchStyle()).buttonRepeatBehavior(.enabled).at(x, y, w, h)
    }

    private var equalizer: some View {
        ForEach(0..<3) { i in
            let x = 352 + CGFloat(i) * 157, v = unit.memory.tone[i]
            ZStack {
                Key(name: "More") { unit.beep(); unit.memory.tone[i] = min(9, v + 1) } label: { Image(systemName: "plus").font(.system(size: 26, weight: .bold)) }.buttonRepeatBehavior(.enabled).at(x, 130, 92, 58)
                Key(name: "Less") { unit.beep(); unit.memory.tone[i] = max(-9, v - 1) } label: { Image(systemName: "minus").font(.system(size: 26, weight: .bold)) }.buttonRepeatBehavior(.enabled).at(x, 388, 92, 50)
                VStack(spacing: 4) { ForEach(0..<19, id: \.self) { _ in Rectangle().fill(Color(52, 64, 78)).frame(height: 5.7) } }.at(x + 6, 196, 80, 184)
                Rectangle().fill(.white).frame(width: 92, height: 6).position(x: x + 46, y: 288 - CGFloat(v) * 9.6)
                Color.clear.contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 0).onChanged { g in unit.memory.tone[i] = Int((9.5 - g.location.y / 9.6).rounded(.down)).clamped(-9, 9) }).at(x, 196, 92, 184)
                Text([unit.t("Bass", "Bass"), unit.t("Mid", "Mitte"), unit.t("Treb", "Treb")][i] + "  \(v)").face(20).position(x: x + 46, y: 453)
            }
        }
    }

    private var speed: some View {
        ZStack {
            // Four steps growing like the wedge on the real page.
            ForEach(0..<4) { i in
                let on = unit.setting("speedVolume") == i, x = 372 + CGFloat(i) * 92, a = 42 + CGFloat(i) * 10, b = a + 10
                let shape = Path { p in p.addLines([CGPoint(x: x, y: 268 - a), CGPoint(x: x + 92, y: 268 - b), CGPoint(x: x + 92, y: 268 + b * 0.72), CGPoint(x: x, y: 268 + a * 0.82)]); p.closeSubpath() }
                shape.fill(on ? Touch.lit : Touch.plate).overlay { shape.stroke(Touch.edge, lineWidth: 1.6) }.contentShape(shape)
                    .onTapGesture { unit.beep(); unit.set("speedVolume", i) }
                    .accessibilityElement().accessibilityLabel(i == 0 ? "Off" : "\(i)").accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                Text(i == 0 ? unit.t("Off", "Aus") : "\(i)").face(38).position(x: x + 46, y: 264).allowsHitTesting(false)
            }
            Text(unit.t("Increases volume level relative to a\nincrease in vehicle speed.", "Erhöht die Lautstärke im Vergleich zu\nErhöhung Wagengeschwindigkeit")).face(21).multilineTextAlignment(.center).position(x: 555, y: 402)
        }
    }
    private var cleanup: some View {
        ZStack {
            Text(unit.t("Organize your music files for\noptimized music navigation", "Organisieren Sie Ihre Musikdateien für\noptimierte Musiknvgtn")).face(23).multilineTextAlignment(.center).position(x: 552, y: 155)
            Key(name: "On", on: unit.setting("cleanup") == 1) { unit.beep(); unit.set("cleanup", 1) } label: { Text(unit.t("On", "Ein")).face(25) }.at(444, 218, 96, 58)
            Key(name: "Off", on: unit.setting("cleanup") == 0) { unit.beep(); unit.set("cleanup", 0) } label: { Text(unit.t("Off", "Aus")).face(25) }.at(570, 218, 96, 58)
            Text(unit.t("powered by", "unterst von")).face(20).position(x: 440, y: 412)
            Text("gracenote").font(.system(size: 34, weight: .medium, design: .rounded)).foregroundStyle(Color(236, 52, 44)).position(x: 610, y: 410)
        }
    }
    private var surround: some View {
        ZStack {
            Text("QUANTUMLOGIC").font(.system(size: 21, weight: .medium).width(.expanded)).position(x: 602, y: 150)
            ForEach(0..<3) { i in
                let text = [unit.t("Stereo", "Stereo"), unit.t("Audience", "Zuhörer"), unit.t("On Stage", "Auf d. Bühne")][i]
                Key(name: text, on: unit.setting("surround") == i) { unit.beep(); unit.set("surround", i) } label: { Text(text).face(24) }.at(332, 190 + CGFloat(i) * 80, 194, 58)
            }
            ZStack {
                Rectangle().fill(LinearGradient(colors: [Color(196, 202, 206), Color(120, 128, 134)], startPoint: .top, endPoint: .bottom))
                ForEach(0..<4) { i in CarSeatTop().frame(width: 74, height: 84).offset(x: i % 2 == 0 ? -54 : 54, y: i < 2 ? -54 : 56) }
                ForEach(1..<4) { i in Circle().strokeBorder(.white.opacity(0.75 - Double(i) * 0.16), lineWidth: 5).frame(width: CGFloat(i) * (unit.setting("surround") == 0 ? 30 : unit.setting("surround") == 1 ? 48 : 62)) }
            }
            .at(545, 188, 228, 224).clipped()
            Text(unit.t("Surround Sound not available in all modes.", "Surround-Klang nicht in allen Modi vrfgbar")).face(18).position(x: 552, y: 448)
        }
    }
}

/// Car seat seen from above.
struct CarSeatTop: View {
    var body: some View {
        Canvas { ctx, s in
            let w = s.width, h = s.height
            func block(_ x: CGFloat, _ y: CGFloat, _ bw: CGFloat, _ bh: CGFloat, _ c: Color) {
                let r = CGRect(x: x * w, y: y * h, width: bw * w, height: bh * h), p = Path(roundedRect: r, cornerRadius: w * 0.12)
                ctx.fill(p, with: .linearGradient(Gradient(colors: [c, Color(12, 14, 18)]), startPoint: r.origin, endPoint: CGPoint(x: r.maxX, y: r.maxY)))
                ctx.stroke(p, with: .color(.black.opacity(0.7)), lineWidth: 1.5)
            }
            block(0.10, 0.04, 0.8, 0.62, Color(84, 92, 100)); block(0.24, 0.08, 0.52, 0.5, Color(62, 70, 78))
            block(0.04, 0.60, 0.92, 0.30, Color(96, 104, 112)); block(0.30, 0.82, 0.4, 0.17, Color(74, 82, 90))
        }
        .allowsHitTesting(false)
    }
}
