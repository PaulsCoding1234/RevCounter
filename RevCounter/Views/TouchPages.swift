import SwiftUI

// MARK: - Player

struct PlayerPage: View {
    let unit: HeadUnit
    var body: some View {
        let song = unit.current, s = unit.memory.source, info = unit.page == .info
        ZStack {
            Strip {
                Segment(name: "Source") { unit.show(.source) } label: { Text(unit.t("source", "Quelle")).face(26) }.frame(width: 217)
                progress(song).frame(width: 348).overlay(alignment: .trailing) { Rectangle().fill(Touch.edge.opacity(0.8)).frame(width: 1.4) }
                Segment(name: "Repeat", on: unit.again, enabled: song != nil, action: unit.toggleRepeat) { Text(unit.t("repeat", "wiederh")).face(25) }
                Segment(name: "Shuffle", on: unit.shuffle, enabled: song != nil, last: true, action: unit.toggleShuffle) { Text(unit.t("shuffle", "Random")).face(25) }
            }
            .at(8, 56, 787, 58)
            HStack(spacing: 10) {
                SourceIcon(name: s.rawValue).frame(width: 26, height: 30)
                Text(sourceName(unit, s)).face(27)
            }
            .foregroundStyle(Touch.sky).padding(.horizontal, 20)
            .frame(width: 217, height: 42).background { UnevenRoundedRectangle(bottomLeadingRadius: 6, bottomTrailingRadius: 6).fill(LinearGradient(colors: [Color(20, 30, 42), Color(44, 60, 78)], startPoint: .top, endPoint: .bottom)) }
            .position(x: 116, y: 135)
            if let song, info {
                VStack(alignment: .leading, spacing: 13) {
                    ForEach([(unit.t("Title", "Titel"), song.title), (unit.t("Artist", "Künstler"), song.artist), ("Album", song.album), ("Genre", song.genre)], id: \.0) { a, b in
                        HStack(spacing: 0) { Text(a).foregroundStyle(Touch.sky).frame(width: 170, alignment: .leading); Text(b).lineLimit(1) }.face(29)
                    }
                }
                .frame(width: 640, alignment: .leading).position(x: 345, y: 285)
            } else if unit.playerMap {
                VStack(alignment: .leading, spacing: 8) {
                    Text(song?.title ?? message.0).face(26).lineLimit(2)
                    Text(song?.artist ?? message.1).face(21).lineLimit(2)
                    if let song { Text(song.album).face(19).foregroundStyle(Color(180, 194, 208)).lineLimit(2) }
                }
                .minimumScaleFactor(0.7).frame(width: 206, alignment: .leading).position(x: 120, y: 280)
                MapCanvas(unit: unit, nav: unit.navigation, preview: true).clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(Color(180, 200, 220), lineWidth: 1.6) }.at(236, 126, 468, 274)
            } else {
                cover.at(14, 190, 156, 210)
                VStack(alignment: .leading, spacing: 6) {
                    Text(song?.title ?? message.0).face(40).lineLimit(1).minimumScaleFactor(0.6)
                    Text(song?.artist ?? message.1).face(30).lineLimit(1).minimumScaleFactor(0.6)
                    if let song { Text(song.album).face(26).foregroundStyle(Color(180, 194, 208)).lineLimit(1) }
                }
                .frame(width: 515, alignment: .leading).position(x: 448, y: 290)
            }
            Key(name: "Map preview", on: unit.playerMap && !info, radius: 7, action: unit.togglePlayerMap) { MapKeyLabel(text: unit.t("map", "Karte")) }.at(722, 150, 58, 56)
            Key(name: "Info", on: info, enabled: song != nil, radius: 7, action: unit.toggleInfo) { VStack(spacing: 0) { Image(systemName: "info.circle").font(.system(size: 22, weight: .bold)); Text("info").face(16) } }.at(722, 238, 58, 56)
            Key(name: "Tracks", enabled: song != nil, radius: 7) { unit.show(.tracks) } label: { VStack(spacing: 2) { Image(systemName: "list.bullet").font(.system(size: 21, weight: .bold)); Text("trks").face(16) } }.at(722, 326, 58, 56)
            Strip {
                Segment(name: "Browse", enabled: song != nil || s == .bluetooth, action: { if s == .bluetooth && song == nil { unit.openDevices(true) } else { unit.openLibrary() } }) {
                    Text(s == .bluetooth && song == nil ? "Bluetooth" : unit.t("browse", "durchsu")).face(26)
                }
                Segment(name: "Previous track", enabled: song != nil) { unit.skip(-1) } label: { Image(systemName: "backward.end.alt.fill").font(.system(size: 26)) }
                Segment(name: unit.playing ? "Pause" : "Play", enabled: song != nil, action: unit.playPause) { Image(systemName: unit.playing && song != nil ? "pause.fill" : "play.fill").font(.system(size: 27)) }
                Segment(name: "Next track", enabled: song != nil) { unit.skip(1) } label: { Image(systemName: "forward.end.alt.fill").font(.system(size: 26)) }
                Segment(name: "Audio", last: true, action: unit.openAudio) { Text(unit.t("audio", "Audio")).face(26) }
            }
            .at(8, 409, 787, 58)
        }
    }

    private var message: (String, String) {
        switch unit.memory.source {
        case .disc: (unit.t("No Disc", "Keine Disk"), "")
        case .bluetooth: (unit.t("No Bluetooth", "Kein Blutooth"), unit.t("Audio Device", "Audiogerät"))
        default: (unit.t("No Files", "Keine Dateien"), "")
        }
    }
    private func progress(_ song: Track?) -> some View {
        let done = song.map { unit.position / $0.length } ?? 0
        func clock(_ s: Double) -> String { String(format: "%d:%02d", Int(s) / 60, Int(s) % 60) }
        return VStack(spacing: 3) {
            if let song { HStack { Text(clock(unit.position)); Spacer(); Text(clock(song.length)) }.face(19).monospacedDigit() }
            GeometryReader { g in
                Rectangle().fill(Color(70, 58, 50)).frame(height: 5)
                Rectangle().fill(Color(236, 138, 50)).frame(width: g.size.width * done, height: 5)
            }
            .frame(height: 5)
        }
        .padding(.horizontal, 18).frame(maxHeight: .infinity)
    }
    /// Music note on brushed silver, mirrored on the floor.
    private var cover: some View {
        let art = Rectangle().fill(LinearGradient(colors: [Color(238, 240, 242), Color(150, 156, 162)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay { Image(systemName: "music.note").resizable().scaledToFit().foregroundStyle(LinearGradient(colors: [Color(70, 74, 80), .black], startPoint: .top, endPoint: .bottom)).padding(26) }
            .frame(width: 156, height: 156)
        return VStack(spacing: 2) { art; art.scaleEffect(y: -1).frame(height: 52, alignment: .top).clipped().opacity(0.22).mask(LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .bottom)) }
    }
}

func sourceName(_ u: HeadUnit, _ s: Source) -> String {
    switch s {
    case .disc: u.t("Disc", "Disk")
    case .usb: "USB"
    case .sd: u.t("SD Card", "SD-Karte")
    case .aux: "Aux"
    case .bluetooth: "Bluetooth"
    }
}

struct LibraryPage: View {
    let unit: HeadUnit
    var body: some View {
        let names = [unit.t("Folders", "Ordner"), unit.t("Artists", "Künstler"), unit.t("Playlists", "Playlisten"), unit.t("Albums", "Alben"), unit.t("Songs", "Lieder"), "Genre"]
        ZStack {
            Crumbs(unit: unit, path: [sourceName(unit, unit.memory.source), names[unit.libraryTab]])
            Key(name: "ABC Jump", radius: 5) { unit.show(.jump) } label: { Text("ABC").face(18) }.at(556, 61, 62, 42)
            Key(name: "Search", radius: 5) { unit.show(.search) } label: { Image(systemName: "magnifyingglass").font(.system(size: 20, weight: .bold)) }.at(624, 61, 58, 42)
            ForEach(0..<6) { i in SideTab(text: names[i], on: unit.libraryTab == i) { unit.openLibrary(i) }.at(8, 118 + CGFloat(i) * 56.4, 108, 55) }
            ListPanel(unit: unit).at(116, 118, 679, 338)
            Text(unit.countText).face(16).frame(width: 300, alignment: .leading).position(x: 270, y: 470)
        }
    }
}

// MARK: - Climate

/// Temperature ladder: the value slides up as it gets warmer.
private struct Ladder: View {
    let unit: HeadUnit
    let value: Int
    let name: String
    let change: (Int) -> Void
    var body: some View {
        let k = CGFloat(value - ClimateMemory.low) / CGFloat(ClimateMemory.high - ClimateMemory.low)
        ZStack {
            Rectangle().fill(Color(78, 88, 98)).frame(width: 9, height: 200).position(x: 53, y: 128)
            Text(unit.degrees(value)).face(33).frame(width: 105, height: 46).background { Plate(radius: 7) }.position(x: 53, y: 177 - k * 98)
            arrow("arrowtriangle.up.fill", Touch.red, "\(name) warmer", 1).position(x: 53, y: 28)
            arrow("arrowtriangle.down.fill", Color(58, 112, 226), "\(name) cooler", -1).position(x: 53, y: 228)
        }
        .frame(width: 106, height: 256)
        .accessibilityElement(children: .contain).accessibilityValue(unit.degrees(value))
    }
    private func arrow(_ icon: String, _ c: Color, _ n: String, _ way: Int) -> some View {
        Key(name: n, radius: 7) { unit.beep(); change(way) } label: { Image(systemName: icon).font(.system(size: 27)).foregroundStyle(c) }.buttonRepeatBehavior(.enabled).frame(width: 105, height: 56)
    }
}

private struct FanStrip: View {
    let unit: HeadUnit
    let off: String, auto: Bool, speed: Int, sync: Bool
    let turnOff: () -> Void, set: (Int) -> Void, toggleSync: () -> Void
    var body: some View {
        Strip {
            Segment(name: "Climate off", action: turnOff) { Text(off).face(off.contains("\n") ? 21 : 26).multilineTextAlignment(.center) }.frame(width: 112)
            Segment(name: "Fan slower") { set(speed - 1) } label: { FanIcon().frame(width: 27, height: 27) }.frame(width: 112)
            ZStack {
                Rectangle().fill(LinearGradient(colors: [Color(4, 8, 14), Color(24, 32, 42)], startPoint: .top, endPoint: .bottom))
                if auto { Text("AUTO").face(27) } else {
                    HStack(alignment: .bottom, spacing: 7) {
                        ForEach(1..<8) { i in Rectangle().fill(i <= speed ? Color(120, 180, 244) : Color(44, 56, 70)).frame(width: 35, height: 9 + CGFloat(i) * 4) }
                    }
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 4).onChanged { v in set(Int(v.location.x / 48) + 1) })
            .overlay(alignment: .trailing) { Rectangle().fill(Touch.edge.opacity(0.8)).frame(width: 1.4) }
            .accessibilityElement().accessibilityLabel("Fan speed").accessibilityValue(auto ? "automatic" : "\(speed)")
            Segment(name: "Fan faster") { set(speed + 1) } label: { FanIcon().frame(width: 42, height: 42) }.frame(width: 112)
            Segment(name: "Sync", on: sync, last: true, action: toggleSync) { VStack(spacing: 0) { SyncIcon().frame(width: 72, height: 28); Text("SYNC").face(20) } }.frame(width: 112)
        }
    }
}

struct ClimatePage: View {
    let unit: HeadUnit
    var body: some View {
        let c = unit.memory.climate
        if c.on { running(c) } else { off(c) }
    }

    private func off(_ c: ClimateMemory) -> some View {
        ZStack {
            Strip {
                Spacer(minLength: 0)
                Rectangle().fill(Touch.edge.opacity(0.8)).frame(width: 1.4)
                Segment(name: "Rear defrost", on: c.rearDefrost, last: true) { unit.pressClimate { $0.rearDefrost.toggle() } } label: { rear }.frame(width: 112)
            }
            .at(8, 56, 787, 58)
            Text(unit.t("Climate Off", "Klimaanlage aus")).face(46).position(x: 400, y: 232)
            seats.at(290, 312, 220, 46)
            Strip {
                Segment(name: "Climate on") { unit.pressClimate { $0.on = true } } label: { Text(unit.t("ON", "AN")).face(26) }.frame(width: 112)
                Spacer(minLength: 0)
            }
            .at(8, 406, 787, 58)
        }
    }

    private func running(_ c: ClimateMemory) -> some View {
        ZStack {
            Strip {
                Segment(name: "Max A/C", on: c.maxAC) { unit.beep(); unit.pressMaxAC() } label: { Text("MAX\nA/C").face(22).multilineTextAlignment(.center).lineSpacing(-3) }
                Segment(name: "A/C", on: c.ac && !c.auto) { unit.pressClimate { $0.ac.toggle(); $0.maxAC = false } } label: { Text(unit.t("A/C", "Klima")).face(25) }
                Segment(name: "Recirculation", on: c.recirculate) { unit.pressClimate { $0.recirculate.toggle() } } label: { Image(systemName: "car.side.air.circulate").font(.system(size: 34)) }
                Segment(name: "Auto", on: c.auto) { unit.beep(); unit.pressAuto() } label: { Text("AUTO").face(26) }
                Segment(name: "Front defrost", on: c.frontDefrost) { unit.beep(); unit.pressFrontDefrost() } label: {
                    VStack(spacing: 0) { Image(systemName: "windshield.front.and.heat.waves").font(.system(size: 25)); Text(unit.t("FRONT", "VORN")).face(17) }
                }
                Segment(name: "Rear defrost", on: c.rearDefrost) { unit.pressClimate { $0.rearDefrost.toggle() } } label: { rear }
                Segment(name: "Rear climate", last: true) { unit.beep(); unit.go(.rearClimate) } label: { Text(unit.t("REAR\nCLIMATE", "KLIMA L\nHI")).face(20).multilineTextAlignment(.center).lineSpacing(-3).minimumScaleFactor(0.7) }
            }
            .at(8, 56, 787, 58)
            Ladder(unit: unit, value: c.left, name: "Driver") { unit.temperature(.driver, $0) }.at(16, 131, 106, 256)
            Ladder(unit: unit, value: c.right, name: "Passenger") { unit.temperature(.passenger, $0) }.at(680, 131, 106, 256)
            ForEach(0..<4) { i in
                Key(name: ["Face", "Face and feet", "Feet", "Feet and windscreen"][i], on: !c.auto && !c.frontDefrost && c.air == i) { unit.beep(); unit.setAir(i) } label: { AirIcon(way: i).frame(width: 54, height: 50) }
                    .at(164 + CGFloat(i) * 128.5, 222, 87, 86)
            }
            seats.at(292, 342, 216, 44)
            FanStrip(unit: unit, off: unit.t("OFF", "AUS"), auto: c.auto, speed: unit.fanSpeed, sync: c.sync,
                     turnOff: { unit.pressClimate { $0.on = false } }, set: { unit.beep(); unit.setFan($0) }, toggleSync: { unit.pressClimate { $0.sync.toggle() } })
                .at(8, 405, 787, 58)
        }
    }

    private var rear: some View { VStack(spacing: 0) { Image(systemName: "windshield.rear.and.heat.waves").font(.system(size: 25)); Text(unit.t("REAR", "HINTEN")).face(17) } }
    /// Opens the seat keys.
    private var seats: some View {
        Key(name: "Seat settings", on: unit.heat.values.contains { $0 > 0 } || unit.vent.values.contains { $0 > 0 } || unit.wheelHeat, radius: 7) { unit.show(.controls) } label: {
            HStack(spacing: 26) {
                SeatIcon(vented: false).frame(width: 34, height: 31)
                Image(systemName: "steeringwheel.and.heat.waves").font(.system(size: 26))
                SeatIcon(vented: true).frame(width: 34, height: 31)
            }
        }
    }
}

struct RearClimatePage: View {
    let unit: HeadUnit
    var body: some View {
        let c = unit.memory.climate
        ZStack {
            Strip {
                Segment(name: "Rear A/C", on: c.rearAC) { unit.pressClimate { $0.rearAC.toggle() } } label: { Text(unit.t("A/C", "Klima")).face(25) }.frame(width: 156)
                Segment(name: "Rear auto", on: c.rearAuto && c.rearOn) { unit.pressClimate { $0.rearAuto = true; $0.rearOn = true } } label: { Text(unit.t("REAR\nAUTO", "AUTO\nHI")).face(21).multilineTextAlignment(.center).lineSpacing(-3) }.frame(width: 170)
                Segment(name: "Rear lock", on: c.rearLock) { unit.pressClimate { $0.rearLock.toggle() } } label: { HStack(spacing: 5) { Text(unit.t("REAR", "HINTEN")).face(25); Image(systemName: "lock.fill").font(.system(size: 22)) } }
                Segment(name: "Front climate", last: true) { unit.beep(); unit.go(.climate) } label: { Text(unit.t("FRONT CLIMATE", "KLIMA VORN")).face(24).lineLimit(1).minimumScaleFactor(0.7) }.frame(width: 226)
            }
            .at(8, 56, 787, 58)
            Text(unit.t("Rear Climate", "Klimaanl hi")).face(27).foregroundStyle(Touch.sky).position(x: 400, y: 146)
            Ladder(unit: unit, value: c.rearLeft, name: "Rear left") { n in unit.climate { $0.rearOn = true; $0.rearLeft = ($0.rearLeft + n).clamped(ClimateMemory.low, ClimateMemory.high) } }.at(16, 131, 106, 256)
            Ladder(unit: unit, value: c.rearRight, name: "Rear right") { n in unit.climate { $0.rearOn = true; $0.rearSync = false; $0.rearRight = ($0.rearRight + n).clamped(ClimateMemory.low, ClimateMemory.high) } }.at(680, 131, 106, 256)
            ForEach(0..<3) { i in
                Key(name: ["Rear face", "Rear face and feet", "Rear feet"][i], on: c.rearOn && !c.rearAuto && c.rearAir == i) { unit.pressClimate { $0.rearOn = true; $0.rearAuto = false; $0.rearAir = i } } label: { AirIcon(way: i).frame(width: 54, height: 50) }
                    .at(228 + CGFloat(i) * 128.5, 222, 87, 86)
            }
            FanStrip(unit: unit, off: unit.t("REAR\nOFF", "HINTEN\nAUS"), auto: c.rearOn && c.rearAuto, speed: c.rearOn ? c.rearFan : 0, sync: c.rearSync,
                     turnOff: { unit.pressClimate { $0.rearOn.toggle() } }, set: { v in unit.pressClimate { $0.rearOn = true; $0.rearAuto = false; $0.rearFan = v.clamped(1, 7) } }, toggleSync: { unit.pressClimate { $0.rearSync.toggle() } })
                .at(8, 405, 787, 58)
        }
    }
}

// MARK: - Phone

struct PhonePage: View {
    let unit: HeadUnit
    var body: some View {
        let ready = unit.phoneReady, call = unit.call, active = call != nil && call?.state != .ringing
        ZStack {
            Strip {
                ForEach(0..<5) { i in
                    let f = unit.memory.favourites[i]
                    Segment(name: f?.name ?? "Empty favourite", enabled: ready && f != nil, last: i == 4) { unit.beep(); if let f { unit.dial(f) } } label: { Text(f?.name ?? unit.t("Empty", "Leer")).face(21).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 5) }
                }
            }
            .at(8, 56, 787, 56)
            Key(name: "Redial", enabled: ready && !active && unit.memory.calls.contains { $0.way == .outgoing }, action: unit.redial) { tall("phone.fill", unit.t("Redial", "Neu wählen")) }.at(22, 142, 156, 112)
            Key(name: "End call", enabled: active, action: unit.hangUp) { tall("phone.down.fill", unit.t("End", "Ende")) }.at(22, 274, 156, 112)
            Key(name: "Mute", on: unit.muted && active, enabled: active, action: unit.toggleMute) { side(unit.t("Mute", "Stumm"), "mic.slash.fill") }.at(622, 142, 156, 68)
            Key(name: "Transfer", on: unit.onHandset && active, enabled: active, action: unit.toggleHandset) { side(unit.t("Transfer", "Weitltn"), "arrow.right.to.line") }.at(622, 230, 156, 68)
            Key(name: "Join calls", enabled: false) {} label: { side(unit.t("Join Calls", "TKG"), "person.3.fill") }.at(622, 318, 156, 68)
            VStack(spacing: 5) {
                if let call, active {
                    Text(call.contact.name).face(29, true).lineLimit(1).minimumScaleFactor(0.6)
                    if call.contact.name != call.contact.number { Text(call.contact.number).face(22) }
                    Text(call.state == .dialling ? unit.t("Dialing", "Wählt") : call.held ? unit.t("On Hold", "Gehalten") : String(format: "%d:%02d", Int(call.time) / 60, Int(call.time) % 60)).face(24).monospacedDigit()
                } else if ready {
                    Text(unit.memory.connected ?? "").face(27)
                    HStack(spacing: 14) { Image(systemName: "cellularbars"); Text(unit.t("Connected", "Verbunden")); Image(systemName: "battery.75percent") }.face(22)
                } else {
                    Text(unit.t("Go to settings to pair a phone.", "Z. Pairing eines Tele. Einst. wählen.")).face(20).lineLimit(1).minimumScaleFactor(0.7)
                    Text(unit.t("Not Connected", "Nicht verbunden")).face(27)
                }
            }
            .foregroundStyle(Color(20, 24, 30)).padding(.horizontal, 10)
            .frame(width: 408, height: 150)
            .background { RoundedRectangle(cornerRadius: 8).fill(LinearGradient(colors: [Color(124, 132, 142), Color(232, 236, 240)], startPoint: .top, endPoint: .bottom)).strokeBorder(Color(206, 214, 222), lineWidth: 2) }
            .at(196, 143, 408, 150)
            if active {
                Key(name: "Hold", on: call?.held == true, enabled: call?.state == .active, action: unit.toggleHold) { Text(unit.t("Hold", "Halten")).face(24) }.at(310, 318, 180, 68)
            }
            Strip {
                Segment(name: "Phonebook", enabled: ready, action: unit.openPhonebook) { small(unit.t("phonebook", "telefonbuch")) }
                Segment(name: "Recent calls", enabled: ready, action: unit.openRecents) { small(unit.t("recent calls", "Letzte Anrufe")) }
                Segment(name: "Dial", enabled: ready) { unit.show(.dial) } label: { HStack(spacing: 7) { Image(systemName: "circle.grid.3x3.fill").font(.system(size: 26)); small(unit.t("dial", "wln")) } }
                Segment(name: "Messaging", enabled: ready, action: unit.openMessages) { small(unit.t("messaging", "Datenaust.")) }
                Segment(name: "Phone settings", last: true) { unit.openDevices(false) } label: { small(unit.t("settings", "Einstellungen")) }
            }
            .at(8, 415, 787, 57)
        }
    }
    private func small(_ s: String) -> some View { Text(s).face(23).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 3) }
    private func tall(_ icon: String, _ s: String) -> some View { VStack(spacing: 10) { Image(systemName: icon).font(.system(size: 28)); Text(s).face(24).lineLimit(1).minimumScaleFactor(0.7) }.padding(4) }
    private func side(_ s: String, _ icon: String) -> some View { HStack(spacing: 6) { Text(s).face(24).lineLimit(1).minimumScaleFactor(0.6); Image(systemName: icon).font(.system(size: 19, weight: .bold)) }.padding(6) }
}

struct PhoneLists: View {
    let unit: HeadUnit
    var body: some View {
        let phone = unit.t("Phone", "Telefon")
        ZStack {
            switch unit.page {
            case .recents:
                Crumbs(unit: unit, path: [phone, unit.t("Recent Calls", "Letzte Anrufe")])
                ForEach(0..<4) { i in
                    let k = [3, 0, 1, 2][i]
                    SideTab(text: [unit.t("Incoming", "Eingeh."), unit.t("Outgoing", "Abgeh."), unit.t("Missed", "Verpasst"), unit.t("All", "Alle")][k], on: unit.recentTab == k) { unit.openRecents(k) }.at(8, 118 + CGFloat(i) * 84.5, 108, 82)
                }
                ListPanel(unit: unit).at(116, 118, 679, 338)
            case .messages:
                Crumbs(unit: unit, path: [phone, unit.t("Messaging", "Datenaustausch"), unit.recipient?.name ?? ""])
                ListPanel(unit: unit).at(8, 118, 787, 338)
            default:
                Crumbs(unit: unit, path: [phone, unit.pickingRecipient ? unit.t("New Message", "Neue Nachricht") : unit.t("Phonebook", "Telefonbuch")])
                ListPanel(unit: unit, icon: { n in AnyView(Image(systemName: unit.isFavourite(n) ? "star.fill" : "person.fill").font(.system(size: 22)).foregroundStyle(unit.isFavourite(n) ? Color(240, 190, 70) : .white).frame(width: 30)) })
                    .at(8, 118, 787, 338)
            }
            Text(unit.countText).face(16).frame(width: 300, alignment: .leading).position(x: 164, y: 470)
        }
    }
}

struct DevicesPage: View {
    let unit: HeadUnit
    var body: some View {
        let audio = unit.deviceTab == 1
        ZStack {
            Crumbs(unit: unit, path: [unit.t("Settings", "Einst."), unit.t("Phone/Bluetooth", "Telefon/Bluetooth"), audio ? unit.t("Paired Audio", "Gepairtes Audio") : unit.t("Paired Phones", "Gepairte Telefone")])
            SideTab(text: unit.t("Paired\nPhones", "Verbundene\nTelefone"), on: !audio) { unit.openDevices(false) }.at(8, 118, 108, 64)
            SideTab(text: unit.t("Paired Audio\nSources", "Verbundene\nAudioquellen"), on: audio) { unit.openDevices(true) }.at(8, 184, 108, 64)
            Rectangle().fill(Color(38, 52, 68)).at(116, 118, 679, 54)
            Button(action: unit.startPairing) {
                Text(unit.t("Add\nDevice", "Gerät\nzufg")).face(20).multilineTextAlignment(.center).lineSpacing(-3).frame(maxWidth: .infinity, maxHeight: .infinity).background { Plate(radius: 4) }
            }
            .buttonStyle(TouchStyle()).at(118, 119, 118, 52)
            Button(action: unit.changePin) {
                Text(unit.t("Change\nPIN", "PIN\nändern")).face(20).multilineTextAlignment(.center).lineSpacing(-3).frame(maxWidth: .infinity, maxHeight: .infinity).background { Plate(radius: 4) }
            }
            .buttonStyle(TouchStyle()).at(240, 119, 118, 52)
            Text("PIN \(unit.pin)").face(20).foregroundStyle(Touch.sky).position(x: 424, y: 145)
            ListPanel(unit: unit, lines: 5, icon: { n in AnyView(Image(systemName: unit.rows.indices.contains(n) && unit.rows[n].marked ? "checkmark" : "candybarphone").font(.system(size: 22, weight: .bold)).frame(width: 30)) }).at(116, 174, 679, 282)
            Text(unit.countText).face(16).frame(width: 300, alignment: .leading).position(x: 164, y: 470)
        }
    }
}

// MARK: - Settings

struct SettingsPage: View {
    let unit: HeadUnit
    let menu: HeadUnit.Menu
    var body: some View {
        let s = unit.t("Settings", "Einstellungen")
        let path: [String] = switch menu {
        case .main: [s]
        case .display: [s, unit.t("Display", "Anzeige")]
        case .language: [s, unit.t("Display", "Anzeige"), unit.t("Language", "Sprache")]
        case .clock: [s, unit.t("Clock & Date", "Uhr & Datum")]
        case .safety: [s, unit.t("Safety & Driving Assistance", "Sicherheit & Fahrassistenz")]
        case .lights: [s, unit.t("Lights", "Scheinwerfer")]
        case .doors: [s, unit.t("Doors & Locks", "Türen & Schlösser")]
        case .comfort: [s, unit.t("Auto-On Comfort & Remote Start", "Auto-ein-Komfort & Fernstart")]
        case .engineOff: [s, unit.t("Engine Off Options", "Motor-aus-Optionen")]
        case .radio: [s, "Radio Setup"]
        }
        ZStack {
            Crumbs(unit: unit, path: path)
            ListPanel(unit: unit).at(8, 118, 787, 338)
            Text(unit.countText).face(16).frame(width: 300, alignment: .leading).position(x: 164, y: 470)
        }
    }
}

// MARK: - Windows

struct Popups: View {
    let unit: HeadUnit
    var body: some View {
        switch unit.popup {
        case .tune: tune
        case .source: source
        case .tracks: tracks
        case .controls: controls
        case .search: Keyboard(unit: unit)
        case .jump: jump
        case .dial: dial
        case .askPair: ask(unit.t("No phone connected.\nWould you like to pair a phone?", "Kein Telefon angeschlossen.\nMöchten Sie ein Telefon pairen?"), yes: unit.startPairing, no: unit.dismiss)
        case .pairing:
            Window {
                VStack(spacing: 18) {
                    Text(unit.t("Pairing in process", "Wird durchgeführt")).face(30)
                    Text(unit.t("Select this device on your phone", "Wählen Sie dieses Gerät am Telefon")).face(23)
                    Text("Maserati   PIN \(unit.pin)").face(30, true)
                    ProgressView().tint(.white).scaleEffect(1.8).padding(.top, 14)
                }
            }
            .at(100, 80, 600, 372)
        case .askFavourite: ask(unit.t("Pairing complete.\nMake this phone your favorite?", "Kopplung abgeschlossen.\nIst dies Ihr bevorzugtes Telefon?"), yes: { unit.finishPairing(favourite: true) }, no: { unit.finishPairing(favourite: false) })
        case .incoming:
            Window {
                VStack(spacing: 14) {
                    Text(unit.t("Incoming Call", "Eingehender Anruf")).face(26)
                    Text(unit.call?.contact.name ?? "").face(40)
                    Text(unit.call?.contact.number ?? "").face(26)
                    HStack(spacing: 60) {
                        Key(name: "Answer", action: unit.answer) { Text(unit.t("Answer", "Annehmen")).face(28).foregroundStyle(Touch.green) }.frame(width: 190, height: 72)
                        Key(name: "Ignore", action: unit.ignore) { Text(unit.t("Ignore", "Ignorieren")).face(28).foregroundStyle(Touch.red) }.frame(width: 190, height: 72)
                    }
                    .padding(.top, 18)
                }
            }
            .at(100, 90, 600, 340)
        case .sent: Window { Text(unit.t("Message Sent", "Nachricht gesendet")).face(34) }.at(180, 170, 440, 150)
        case nil: EmptyView()
        }
    }

    private var tune: some View {
        Window {
            Text(unit.t("Direct Tune", "Direktabst")).face(24).foregroundStyle(Color(176, 200, 226)).frame(width: 170, alignment: .leading).position(x: 100, y: 34)
            Key(name: "Down") { unit.beep(); unit.step(-1) } label: { Image(systemName: "arrowtriangle.left.fill").font(.system(size: 28)) }.buttonRepeatBehavior(.enabled).at(174, 14, 64, 66)
            Text(unit.typedText).face(44).foregroundStyle(Color(24, 30, 38)).lineLimit(1).minimumScaleFactor(0.6).frame(width: 186, height: 66)
                .background { RoundedRectangle(cornerRadius: 7).fill(LinearGradient(colors: [Color(150, 158, 166), Color(226, 230, 234)], startPoint: .top, endPoint: .bottom)) }.at(246, 14, 186, 66)
            Key(name: "Up") { unit.beep(); unit.step(1) } label: { Image(systemName: "arrowtriangle.right.fill").font(.system(size: 28)) }.buttonRepeatBehavior(.enabled).at(440, 14, 64, 66)
            RedCross(action: unit.dismiss).at(594, 14, 66, 66)
            pad(x: 174, y: 98, w: 100, h: 67, gapX: 115, gapY: 79, size: 32, allowed: { unit.canType($0) }, press: { unit.type($0) },
                left: ("delete.left", { unit.untype() }), right: (unit.t("GO", "START"), { unit.enterTyped() }))
        }
        .at(56, 60, 676, 416)
    }
    private func pad(x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, gapX: CGFloat, gapY: CGFloat, size: CGFloat, allowed: @escaping (Int) -> Bool, press: @escaping (Int) -> Void,
                     left: (String, () -> Void), right: (String, () -> Void)) -> some View {
        ZStack {
            ForEach(0..<10) { d in
                let col = d == 0 ? 1 : (d - 1) % 3, row = d == 0 ? 3 : (d - 1) / 3
                Key(name: "\(d)", enabled: allowed(d)) { press(d) } label: { Text("\(d)").face(size) }.at(x + CGFloat(col) * gapX, y + CGFloat(row) * gapY, w, h)
            }
            Key(name: "Delete", action: left.1) { Image(systemName: left.0).font(.system(size: size * 0.9)) }.at(x, y + 3 * gapY, w, h)
            Key(name: right.0, action: right.1) { Text(right.0).face(size * 0.82).foregroundStyle(Touch.green) }.at(x + 2 * gapX, y + 3 * gapY, w, h)
        }
    }

    private var dial: some View {
        Window {
            Text(unit.digits).face(40).foregroundStyle(Color(24, 30, 38)).lineLimit(1).minimumScaleFactor(0.5).frame(width: 440, height: 60)
                .background { RoundedRectangle(cornerRadius: 7).fill(LinearGradient(colors: [Color(150, 158, 166), Color(226, 230, 234)], startPoint: .top, endPoint: .bottom)) }.at(20, 16, 440, 60)
            Key(name: "Delete", action: unit.deleteKey) { Image(systemName: "delete.left").font(.system(size: 28)) }.buttonRepeatBehavior(.enabled).at(472, 16, 84, 60)
            RedCross(action: unit.dismiss).at(594, 14, 66, 66)
            ForEach(Array("123456789*0#".enumerated()), id: \.offset) { i, c in
                Key(name: String(c)) { unit.pressKey(String(c)) } label: { Text(String(c)).face(34) }.at(60 + CGFloat(i % 3) * 122, 94 + CGFloat(i / 3) * 79, 108, 68)
            }
            Key(name: "Call", enabled: !unit.digits.isEmpty, action: unit.dialDigits) { VStack(spacing: 8) { Image(systemName: "phone.fill").font(.system(size: 34)); Text(unit.t("Call", "Anrufen")).face(26) }.foregroundStyle(Touch.green) }.at(450, 173, 180, 147)
        }
        .at(56, 60, 676, 416)
    }

    private var source: some View {
        Window {
            Text(unit.t("Source", "Quelle")).face(25).frame(width: 150, alignment: .leading).position(x: 94, y: 30)
            RedCross(action: unit.dismiss).at(602, 14, 66, 66)
            ForEach(Array(Source.allCases.enumerated()), id: \.offset) { i, s in
                Key(name: sourceName(unit, s), on: s == unit.memory.source, enabled: unit.available(s)) { unit.choose(s) } label: {
                    HStack(spacing: 14) { SourceIcon(name: s.rawValue).frame(width: 26, height: 30); Text(sourceName(unit, s)).face(27); Spacer(minLength: 0) }.padding(.leading, 18)
                }
                .at(i < 3 ? 90 : 374, 114 + CGFloat(i < 3 ? i : i - 3) * 79, 222, 60)
            }
        }
        .at(68, 62, 682, 432)
    }

    private var tracks: some View {
        Window {
            Text(unit.t("Tracks", "Tracks")).face(26).frame(width: 200, alignment: .leading).position(x: 122, y: 32)
            RedCross(action: unit.dismiss).at(602, 5, 66, 56)
            ListPanel(unit: unit, icon: { n in AnyView(Text("\(n + 1)").face(23).foregroundStyle(Touch.sky).frame(width: 34)) }).at(6, 66, 670, 338)
        }
        .at(58, 60, 682, 412)
    }

    private var jump: some View {
        Window {
            Text("ABC Jump").face(26).frame(width: 200, alignment: .leading).position(x: 122, y: 32)
            RedCross(action: unit.dismiss).at(602, 5, 66, 56)
            ForEach(Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ".enumerated()), id: \.offset) { i, c in
                let on = unit.rows.contains { $0.text.uppercased().hasPrefix(String(c)) }
                Key(name: String(c), enabled: on) { unit.jump(to: String(c)) } label: { Text(String(c)).face(30) }.at(16 + CGFloat(i % 7) * 94, 76 + CGFloat(i / 7) * 80, 86, 70)
            }
        }
        .at(58, 60, 682, 412)
    }

    private func ask(_ text: String, yes: @escaping () -> Void, no: @escaping () -> Void) -> some View {
        Window {
            RedCross(action: unit.dismiss).at(592, 12, 66, 66)
            Text(text).face(30).multilineTextAlignment(.center).frame(width: 600).position(x: 337, y: 184)
            Key(name: "Yes", action: yes) { Text(unit.t("Yes", "Ja")).face(27).foregroundStyle(Touch.green) }.at(158, 318, 156, 72)
            Key(name: "No", action: no) { Text(unit.t("No", "Nein")).face(27).foregroundStyle(Touch.red) }.at(368, 318, 156, 72)
        }
        .at(66, 62, 674, 424)
    }

    // MARK: Seats, blind and screen

    private var controls: some View {
        ZStack {
            Path { p in p.addLines([CGPoint(x: 236, y: 486), CGPoint(x: 332, y: 486), CGPoint(x: 284, y: 510)]); p.closeSubpath() }.fill(Color(150, 184, 220))
            Window {
                HStack(spacing: 0) { Color(120, 138, 156).opacity(0.55).frame(width: 226); Color.clear; Color(120, 138, 156).opacity(0.55).frame(width: 226) }.padding(.top, 66).padding(3)
                Strip {
                    Text(unit.t("Controls", "Steuerungen")).face(26).padding(.leading, 16)
                    Spacer(minLength: 0)
                    Rectangle().fill(Touch.edge.opacity(0.8)).frame(width: 1.4)
                    Segment(name: "Close", last: true, action: unit.close) { Image(systemName: "xmark").font(.system(size: 28, weight: .bold)) }.frame(width: 112)
                }
                .at(3, 3, 766, 63)
                Text(unit.t("Driver", "Fahrer")).face(24).position(x: 120, y: 88)
                Text(unit.t("Passenger", "Beifahrer")).face(24).position(x: 652, y: 88)
                seat(.driver, false, 22, 108); seat(.driver, true, 22, 212); seat(.passenger, false, 554, 108); seat(.passenger, true, 554, 212)
                Key(name: "Heated steering wheel", on: unit.wheelHeat, action: unit.toggleWheel) {
                    HStack(spacing: 14) { Image(systemName: "steeringwheel.and.heat.waves").font(.system(size: 36)); Text(unit.t("Heated\nWheel", "Lenkrad\nbeheizt")).face(21).multilineTextAlignment(.center).lineSpacing(-2) }
                }
                .at(22, 316, 198, 90)
                Key(name: "Rear sunshade", on: unit.sunshade, action: unit.toggleSunshade) {
                    HStack(spacing: 10) { Image(systemName: "arrow.up.and.down.square").font(.system(size: 34)); Text(unit.t("Rear\nSunshade", "Sonnen-\nblende hinten")).face(20).multilineTextAlignment(.center).lineSpacing(-2).minimumScaleFactor(0.7) }.padding(.horizontal, 4)
                }
                .at(288, 108, 198, 66)
                Key(name: "Screen off", action: unit.screenOff) { HStack(spacing: 22) { Image(systemName: "square.lefthalf.filled").font(.system(size: 32)); Text(unit.t("Screen\nOFF", "Bild\nAUS")).face(20).multilineTextAlignment(.center).lineSpacing(-2) } }.at(288, 334, 198, 66)
            }
            .at(14, 64, 772, 424)
        }
    }
    private func seat(_ who: HeadUnit.Seat, _ vented: Bool, _ x: CGFloat, _ y: CGFloat) -> some View {
        let level = (vented ? unit.vent : unit.heat)[who] ?? 0, right = who == .passenger
        let marks = VStack(spacing: 5) {
            Text(unit.t("HI", "H")).foregroundStyle(level == 2 ? Color(255, 172, 64) : Color(170, 182, 194))
            Text(unit.t("LO", "N")).foregroundStyle(level == 1 ? Color(255, 172, 64) : Color(170, 182, 194))
        }.face(21, true).frame(width: 34)
        let icon = SeatIcon(vented: vented, mirrored: right).frame(width: 48, height: 45)
        let text = Text(vented ? unit.t("Vented\nSeat", "Sitz\nbelüftet") : unit.t("Heated\nSeat", "Sitz\nbeheizt")).face(20).multilineTextAlignment(.center).lineSpacing(-2).lineLimit(2).minimumScaleFactor(0.7)
        return Key(name: (right ? "Passenger " : "Driver ") + (vented ? "vented seat" : "heated seat"), on: level > 0, action: { vented ? unit.toggleVent(who) : unit.toggleHeat(who) }) {
            HStack(spacing: 7) { if right { text; icon; marks } else { marks; icon; text } }.padding(.horizontal, 5)
        }
        .at(x, y, 198, 90).accessibilityValue(["off", "low", "high"][level])
    }
}

private struct Keyboard: View {
    let unit: HeadUnit
    @State private var text = ""
    @State private var capitals = true
    @State private var page = 0                // letters, accents, digits
    @State private var alphabetical = false
    var body: some View {
        let sets = [alphabetical ? ["ABCDEFGHIJ", "KLMNOPQRS", "TUVWXYZ"] : ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"], ["ÀÁÂÃÄÅÆÇÈÉ", "ÊËÌÍÎÏÑÒÓ", "ÔÖØÙÚÛÜ"], ["1234567890", "!&#@-_/:;", "().,'+*"]]
        ZStack {
            Window {
                Text(unit.t("Search", "Suche")).face(16).foregroundStyle(Color(60, 70, 80)).frame(width: 90, alignment: .leading).position(x: 58, y: 18).zIndex(1)
                Text(text).face(34).foregroundStyle(Color(20, 24, 30)).frame(width: 530, height: 66, alignment: .leading).padding(.leading, 14)
                    .background { RoundedRectangle(cornerRadius: 5).fill(LinearGradient(colors: [Color(120, 128, 138), Color(226, 230, 234)], startPoint: .top, endPoint: .bottom)) }.at(7, 8, 544, 66)
                Key(name: "Delete") { unit.beep(); text = String(text.dropLast()) } label: { Image(systemName: "delete.left").font(.system(size: 30)) }.buttonRepeatBehavior(.enabled).at(562, 8, 80, 66)
                RedCross(action: unit.dismiss).at(706, 8, 70, 66)
                ForEach(0..<3) { r in
                    ForEach(Array(sets[page][r].enumerated()), id: \.offset) { i, c in
                        let s = capitals ? String(c) : String(c).lowercased()
                        Key(name: s) { unit.beep(); if text.count < 20 { text += s } } label: { Text(s).face(32) }.at(7 + CGFloat(i + (r == 2 ? 1 : 0)) * 77, 84 + CGFloat(r) * 83, 72, 74)
                    }
                }
                Key(name: "Shift", on: false) { unit.beep(); capitals.toggle() } label: { gold(capitals) { Image(systemName: capitals ? "shift.fill" : "shift").font(.system(size: 28)) } }.at(7, 250, 72, 74)
                Key(name: "Keyboard order") { unit.beep(); alphabetical.toggle(); page = 0 } label: { Text(alphabetical ? "ABC\nQWE" : "QWE\nABC").face(18, true).foregroundStyle(Color(236, 178, 60)) }.at(7, 334, 72, 74)
                Key(name: "Space") { unit.beep(); if !text.isEmpty { text += " " } } label: { Text(unit.t("space", "Leertaste")).face(25) }.at(84, 334, 300, 74)
                ForEach(0..<3) { i in Key(name: ["ABC", "ÅØÜ", "1234"][i]) { unit.beep(); page = i } label: { gold(page == i) { Text(["ABC", "ÅØÜ", "1234\n!&#@"][i]).face(i == 2 ? 17 : 24, true) } }.at(392 + CGFloat(i) * 77, 334, 72, 74) }
                Key(name: "OK", enabled: !text.isEmpty) { unit.beep(); unit.search(text) } label: { Text("OK").face(26) }.at(624, 334, 152, 74)
            }
            .at(8, 52, 784, 418)
        }
    }
    private func gold<V: View>(_ on: Bool, @ViewBuilder _ v: () -> V) -> some View {
        v().foregroundStyle(on ? .white : Color(236, 178, 60)).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { if on { RoundedRectangle(cornerRadius: 8).fill(LinearGradient(colors: [Color(120, 84, 22), Color(206, 156, 56)], startPoint: .top, endPoint: .bottom)).padding(2) } }
    }
}
