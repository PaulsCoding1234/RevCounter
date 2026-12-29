import Foundation
import Observation

/// One line of any list on the touchscreen.
struct Row {
    struct Check { let label: String, on: Bool, set: () -> Void }
    enum Extra {
        case none, chevron(String), checks([Check]), step(String, less: () -> Void, more: () -> Void), trash(() -> Void), plus(() -> Void)
    }
    var text: String
    var detail = ""
    var enabled = true
    var marked = false                         // what is playing now
    var extra = Extra.none
    var action: () -> Void = {}
}

/// The Maserati Touch Control unit of a 2014 Ghibli: radio, player, climate, navigation, phone and settings.
@Observable
final class HeadUnit {
    enum Power { case off, booting, disclaimer, on, dark }
    enum Tab: Int, CaseIterable { case radio, player, controls, climate, nav, phone, settings }
    enum Menu: Hashable { case main, display, language, clock, safety, lights, doors, comfort, engineOff, radio }
    enum Page: Hashable { case radio, browse, audio, player, library, info, climate, rearClimate, nav, phone, recents, phonebook, messages, devices, settings(Menu) }
    enum Popup: Equatable { case tune, source, tracks, controls, search, jump, dial, askPair, pairing, askFavourite, incoming, sent }
    enum Seat { case driver, passenger }

    // MARK: State

    var memory: HeadUnitMemory
    private(set) var power = Power.off
    private(set) var page = Page.radio
    private(set) var popup: Popup?
    private(set) var tab = Tab.radio
    private(set) var cursor = 0                // line picked out by the right knob
    private(set) var top = 0                   // first visible line
    private(set) var volumeShown = false
    private(set) var date = Date()

    // Seats and body
    private(set) var heat: [Seat: Int] = [:]
    private(set) var vent: [Seat: Int] = [:]
    private(set) var wheelHeat = false
    private(set) var sunshade = false
    private(set) var hazard = false
    private(set) var hazardLit = false
    private(set) var disc = false
    private(set) var card = false

    // Radio
    private(set) var presetPage = 0
    private(set) var typed = ""
    private(set) var showAll = false
    private(set) var mapPreview = true
    private(set) var playerMap = false
    var audioSection = 0
    private(set) var stored: Int?              // preset just saved

    // Player
    private(set) var track = 0
    private(set) var position = 0.0
    private(set) var playing = true
    private(set) var again = false
    private(set) var shuffle = false
    private(set) var libraryTab = 4
    private(set) var filter: ((Track) -> Bool)?
    private(set) var query = ""

    // Phone
    struct Call: Equatable {
        enum State { case dialling, active, ringing }
        var contact: Contact
        var state: State
        var held = false
        var time = 0.0
    }
    private(set) var call: Call?
    private(set) var muted = false
    private(set) var onHandset = false
    private(set) var digits = ""
    private(set) var recentTab = 3
    private(set) var recipient: Contact?
    private(set) var deviceTab = 0
    private(set) var pin: String

    let navigation: Navigation
    @ObservationIgnored private var navScreen = Navigation.Screen.menu

    // For the speaker
    @ObservationIgnored private(set) var beeps = 0
    @ObservationIgnored private(set) var confirms = 0
    @ObservationIgnored private(set) var ticks = 0
    @ObservationIgnored private(set) var seeks = 0
    @ObservationIgnored private(set) var speech: [String] = []
    @ObservationIgnored private var bootClock = 0.0
    @ObservationIgnored private var popupClock = 0.0
    @ObservationIgnored private var volumeClock = 0.0
    @ObservationIgnored private var storedClock = 0.0
    @ObservationIgnored private var hazardClock = 0.0
    @ObservationIgnored private var second = 0.0
    @ObservationIgnored private var callBack: (Contact, Double)?
    @ObservationIgnored private var order: [Int] = []

    init(memory: HeadUnitMemory) {
        self.memory = memory
        navigation = Navigation(node: memory.node, home: memory.home, found: memory.found, saved: memory.saved)
        pin = Self.newPin()
        if memory.source == .disc || memory.source == .sd || (memory.source == .bluetooth && memory.connected == nil) { self.memory.source = .usb }
    }

    func t(_ english: String, _ deutsch: String) -> String { memory.german ? deutsch : english }
    var metric: Bool { setting("units") == 1 }
    var time: Date { setting("sync") == 0 ? date.addingTimeInterval(memory.clockShift) : date }
    var clock: String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: time), h = c.hour!, m = c.minute!
        return setting("format") == 1 ? String(format: "%d:%02d", h, m) : String(format: "%d:%02d", (h + 11) % 12 + 1, m)
    }
    /// Night colours: chosen by hand or by the time of day.
    var night: Bool {
        switch setting("mode") {
        case 0: false
        case 1: true
        default: { !(7..<19).contains(Calendar.current.component(.hour, from: time)) }()
        }
    }
    var brightness: Double {
        let level = setting("mode") == 2 ? (night ? 5 : 10) : setting(night ? "dim" : "bright")
        return night ? 0.45 + 0.055 * Double(level) : 0.35 + 0.065 * Double(level)
    }
    var showsClimateTemperatures: Bool { memory.climate.on }
    func degrees(_ v: Int) -> String {
        if v <= ClimateMemory.low { return t("LO", "N") }
        if v >= ClimateMemory.high { return t("HI", "H") }
        return metric ? "\(v)°" : "\(Int((Double(v) * 1.8 + 32).rounded()))°"
    }
    var outside: String { (metric ? "22°" : "72°") + " " + t("out.", "aus.") }

    // MARK: Settings

    static let defaults = ["mode": 2, "dim": 5, "bright": 10, "units": 1, "voice": 1, "beep": 1, "timeout": 1, "turns": 1, "sync": 1, "format": 1,
                           "park": 2, "mirrors": 1, "camera": 1, "wipers": 1, "lightsOff": 30, "approach": 30, "wiperLights": 1, "autoDim": 1, "daylight": 1,
                           "steerLights": 1, "dip": 0, "flash": 1, "autoLock": 1, "autoUnlock": 1, "key": 1, "passive": 1, "fob": 0, "comfort": 0,
                           "easyExit": 1, "powerOff": 45, "traffic": 1, "alternative": 1, "regional": 0, "speedVolume": 1, "cleanup": 1, "surround": 0]
    func setting(_ key: String) -> Int { memory.settings[key] ?? Self.defaults[key] ?? 0 }
    func set(_ key: String, _ value: Int) {
        if key == "sync" && value == 0 && setting("sync") != 0 { memory.clockShift = 0 }
        memory.settings[key] = value
    }

    private func choice(_ text: String, _ key: String, _ options: [String], enabled: Bool = true) -> Row {
        Row(text: text, enabled: enabled, extra: .checks(options.enumerated().map { i, o in Row.Check(label: o, on: setting(key) == i) { [self] in set(key, i) } }),
            action: { [self] in set(key, (setting(key) + 1) % options.count) })
    }
    private func toggle(_ text: String, _ key: String) -> Row {
        Row(text: text, extra: .checks([.init(label: "", on: setting(key) == 1) { [self] in set(key, 1 - setting(key)) }]), action: { [self] in set(key, 1 - setting(key)) })
    }
    private func steps(_ text: String, _ key: String, _ values: [Int], unit: String = "", enabled: Bool = true) -> Row {
        let i = values.firstIndex(of: setting(key)) ?? 0
        return Row(text: text, enabled: enabled, extra: .step("\(values[i])\(unit)", less: { [self] in set(key, values[max(0, i - 1)]) }, more: { [self] in set(key, values[min(values.count - 1, i + 1)]) }))
    }
    private func link(_ text: String, _ to: Page, _ value: String = "") -> Row {
        Row(text: text, extra: .chevron(value), action: { [self] in go(to) })
    }

    private func settingsRows(_ m: Menu) -> [Row] {
        switch m {
        case .main:
            return [link(t("Display", "Anzeige"), .settings(.display)), link(t("Clock & Date", "Uhr & Datum"), .settings(.clock)),
                    link(t("Safety & Driving Assistance", "Sicherheit & Fahrassistenz"), .settings(.safety)), link(t("Lights", "Scheinwerfer"), .settings(.lights)),
                    link(t("Doors & Locks", "Türen & Schlösser"), .settings(.doors)), link(t("Auto-On Comfort & Remote Start", "Auto-ein-Komfort & Fernstart"), .settings(.comfort)),
                    link(t("Engine Off Options", "Motor-aus-Optionen"), .settings(.engineOff)), link("Audio", .audio), link(t("Phone/Bluetooth", "Telefon/Bluetooth"), .devices),
                    link("Radio Setup", .settings(.radio))]
        case .display:
            let manual = setting("mode") != 2
            return [choice(t("Display Mode", "Anzeigemodus"), "mode", [t("Day", "Tag"), t("Night", "Nacht"), "Auto"]),
                    steps(t("Display Brightness with Headlights On", "Helligkeit Display/Scheinwerfer an"), "dim", Array(1...10), enabled: manual),
                    steps(t("Display Brightness with Headlights Off", "Helligkeit Display/Scheinwerfer aus"), "bright", Array(1...10), enabled: manual),
                    link(t("Set Language", "Sprache einstellen"), .settings(.language), t("(English)", "(Deutsch)")),
                    choice(t("Units", "Einheiten"), "units", ["US", t("Metric", "Metrisch")]),
                    choice(t("Voice Response Length", "Sprachausgabenlänge"), "voice", [t("Brief", "Kurz"), t("Detailed", "Details")]),
                    toggle(t("Touchscreen Beep", "Touchscreen-Ton"), "beep"), toggle(t("Control Screen Time-Out", "Bedienungsbildschirm-Auszeit"), "timeout"),
                    toggle(t("Navigation Turn-by-Turn Displayed in Cluster", "Turn-by-Turn-Navigation angezeigt"), "turns")]
        case .language:
            return ["English", "Français", "Español", "Deutsch", "Italiano", "Nederlands"].map { name in
                let works = name == "English" || name == "Deutsch"
                let pick = { [self] in memory.german = name == "Deutsch" }
                return Row(text: name, enabled: works, extra: .checks([.init(label: "", on: works && memory.german == (name == "Deutsch"), set: pick)]), action: pick)
            }
        case .clock:
            let c = Calendar.current.dateComponents([.hour, .minute], from: time), free = setting("sync") == 0
            func shift(_ s: Double) -> () -> Void { { [self] in memory.clockShift = (memory.clockShift + s).truncatingRemainder(dividingBy: 86_400) } }
            return [choice(t("Sync Time", "Zeit sync."), "sync", [t("Off", "Aus"), "GPS", "RADIO"]),
                    Row(text: t("Set Time Hours", "Zeit einstellen Stunden"), enabled: free, extra: .step("\(c.hour!)", less: shift(-3600), more: shift(3600))),
                    Row(text: t("Set Time Minutes", "Zeit einstellen Minuten"), enabled: free, extra: .step(String(format: "%02d", c.minute!), less: shift(-60), more: shift(60))),
                    choice(t("Time Format", "Zeitformat"), "format", [t("12\nhrs", "12\nStd."), t("24\nhrs", "24\nStd.")]),
                    Row(text: t("Set Date in Cluster (DD/MM/YY)", "Datum im Kombiinstrument einst. (TT/MM/JJ)"), enabled: false, extra: .chevron(""))]
        case .safety:
            return [choice(t("Park Assist", "Parkassistent"), "park", [t("Off", "Aus"), t("Sound", "Ton"), t("Sound & Display", "Ton & Anzeige")]),
                    toggle(t("Tilt Side Mirrors in Reverse", "Seitenspiegel im Rückwärtsgang schrägstellen"), "mirrors"),
                    toggle(t("ParkView Backup Camera", "ParkView-Rückfahrkamera"), "camera"), toggle(t("Rain Sensing Auto Wipers", "Regensensor Scheibenwischer"), "wipers")]
        case .lights:
            return [steps(t("Headlight Off Delay", "Verzögerung Scheinwerfer aus"), "lightsOff", [0, 30, 60, 90], unit: " s"),
                    steps(t("Headlight Illumination on Approach", "Scheinwerfer ein bei Annäherung"), "approach", [0, 30, 60, 90], unit: " s"),
                    toggle(t("Headlights with Wipers", "Scheinwerfer mit Scheibenwischern"), "wiperLights"), toggle(t("Auto Dim High Beams", "Auto Dim Fernlicht"), "autoDim"),
                    toggle(t("Daytime Running Lights", "Tagfahrlichter"), "daylight"), toggle(t("Steering Directed Headlights", "Lenkungsgerichtete Scheinwerfer"), "steerLights"),
                    toggle(t("Headlight Dip (Traffic Changeover)", "Abblendlicht (bei Gegenverkehr)"), "dip"), toggle(t("Flash Lamps with Lock", "Blinkersignal mit Verriegelung"), "flash")]
        case .doors:
            return [toggle(t("Auto Door Locks", "Automatische Türverriegelung"), "autoLock"), toggle(t("Auto Unlock on Exit", "Automatisches Entsperren beim Aussteigen"), "autoUnlock"),
                    choice(t("1st Press of Key Fob Unlocks", "Autoschlüssel 1 x drücken entriegelt"), "key", [t("Driver", "Fahrer Tür"), t("All Doors", "Alle Türen")]),
                    toggle(t("Passive Entry", "Passiver Einstieg"), "passive"), toggle(t("Personal Settings Linked to Fob", "Persönliche Einstellungen für Autoschlüssel"), "fob")]
        case .comfort:
            return [toggle(t("Auto-On Driver Heated/Vented Seat & Wheel with Vehicle Start", "Auto-ein beheizter/belüfteter Fahrersitz & Lenkrad bei Fahrzeugstart"), "comfort")]
        case .engineOff:
            return [toggle(t("Easy Exit Seat", "Sitz mit Ausstieghilfe"), "easyExit"), steps(t("Engine Off Power Delay", "Verzögerung Motor aus"), "powerOff", [0, 45, 300, 600], unit: " s"),
                    steps(t("Headlight Off Delay", "Verzögerung Scheinwerfer aus"), "lightsOff", [0, 30, 60, 90], unit: " s")]
        case .radio:
            return [toggle(t("Traffic Announcement", "Verkehrsansagen"), "traffic"), toggle(t("Alternative Frequency", "Alternative Frequenz"), "alternative"), toggle("Regional", "regional")]
        }
    }

    // MARK: Lists

    var rows: [Row] {
        if popup == .tracks { return trackRows(Array(memory.source.tracks.indices)) }
        switch page {
        case .settings(let m): return settingsRows(m)
        case .browse: return stationRows
        case .library: return libraryRows
        case .phonebook:
            return Contact.book.map { c in
                Row(text: c.name, detail: c.number, extra: .plus { [self] in favour(c) }, action: { [self] in
                    if recipientWanted { recipient = c; recipientWanted = false; go(.messages) } else { dial(c) }
                })
            }
        case .recents:
            let f = DateFormatter()
            f.locale = Locale(identifier: memory.german ? "de" : "en"); f.dateFormat = "HH:mm"
            return memory.calls.filter { recentTab == 3 || $0.way.rawValue == recentTab }.map { r in
                Row(text: r.contact.name, detail: [t("Incoming", "Eingehend"), t("Outgoing", "Abgehend"), t("Missed", "Verpasst")][r.way.rawValue] + "  " + f.string(from: r.time), action: { [self] in dial(r.contact) })
            }
        case .messages:
            guard let who = recipient else { return [] }
            return Self.texts.map { m in Row(text: t(m.0, m.1), action: { [self] in send(t(m.0, m.1), to: who) }) }
        case .devices:
            return memory.devices.enumerated().map { i, d in
                Row(text: "\(i + 1)) \(d)", marked: memory.connected == d, extra: .trash { [self] in forget(d) }, action: { [self] in connect(memory.connected == d ? nil : d) })
            }
        case .nav: return navigation.rows(self)
        default: return []
        }
    }
    /// How many lines fit.
    var visible: Int {
        if popup == .tracks { return 6 }
        switch page {
        case .browse, .library, .phonebook, .recents, .messages: return 6
        case .devices: return 5
        case .nav: return 5
        default: return 6
        }
    }
    /// Lines of the station list, the trash and so on share the look of the settings.
    var countText: String { let n = rows.count; return t("\(n) items in list", "\(n) Eintrge Lste") }

    private var stationRows: [Row] {
        if showAll {
            let all = (memory.band.isAM ? Station.am : memory.band == .dab ? Station.dab : Station.fm).sorted { $0.key < $1.key }
            return all.filter { memory.band.isAM ? (memory.band.range.0...memory.band.range.1).contains($0.key) : true }.map { f, s in
                Row(text: s.name.isEmpty ? frequencyText(f) : s.name, detail: s.name.isEmpty ? "" : frequencyText(f), marked: f == frequency, action: { [self] in tune(to: f); go(.radio) })
            }
        }
        return presets.enumerated().map { i, f in
            guard f > 0 else { return Row(text: "\(i + 1)   " + t("Hold to set", "Zum Einstellen gedrückt halten"), enabled: false) }
            let s = Station.on(memory.band, f)
            return Row(text: "\(i + 1)   \(label(f))", detail: (s?.news ?? false) ? "News" : t("Varied", "Versch."), marked: f == frequency,
                       extra: .trash { [self] in presets[i] = 0 }, action: { [self] in tune(to: f); go(.radio) })
        }
    }

    private func trackRows(_ list: [Int]) -> [Row] {
        list.map { i in Row(text: memory.source.tracks[i].title, detail: "", marked: i == track, action: { [self] in play(i); popup = nil; if page == .library { go(.player) } }) }
    }
    private var libraryRows: [Row] {
        let all = memory.source.tracks
        let match = all.indices.filter { (filter?(all[$0]) ?? true) && (query.isEmpty || all[$0].title.localizedCaseInsensitiveContains(query) || all[$0].artist.localizedCaseInsensitiveContains(query)) }
        if filter != nil || !query.isEmpty || libraryTab == 4 { return trackRows(match) }
        let key: (Track) -> String = [{ $0.album }, { $0.artist }, { _ in "" }, { $0.album }, { $0.title }, { $0.genre }][libraryTab]
        if libraryTab == 2 { return [] }
        return Array(Set(all.map(key))).sorted().map { k in Row(text: k, extra: .chevron(""), action: { [self] in filter = { key($0) == k }; home() }) }
    }

    private func home() { (cursor, top) = (0, 0) }
    func scroll(_ n: Int) { top = max(0, min(top + n, rows.count - visible)); cursor = max(top, min(cursor, top + visible - 1)) }
    func tapRow(_ i: Int) { guard rows.indices.contains(i), rows[i].enabled else { return }; beep(); cursor = i; rows[i].action() }

    // MARK: Moving around

    func beep() { if setting("beep") == 1 { beeps += 1 } }

    func go(_ p: Page) {
        popup = nil
        query = ""
        page = p
        if p != .library { filter = nil }
        home()
        if p == .browse && !showAll { cursor = presets.firstIndex(of: frequency) ?? 0; top = cursor > 5 ? 6 : 0 }
        if case .settings(.language) = p { cursor = memory.german ? 3 : 0 }
    }

    func select(_ t: Tab) {
        beep()
        switch t {
        case .controls: popup = popup == .controls ? nil : .controls; popupClock = 5; return
        case .radio: memory.onPlayer = false; go(.radio)
        case .player: memory.onPlayer = true; go(.player)
        case .climate: go(.climate)
        case .nav: if tab == .nav && page == .nav { navigation.open(.menu) }; go(.nav)
        case .phone: go(.phone); if memory.connected == nil { popup = .askPair }
        case .settings: go(.settings(.main))
        }
        tab = t
    }

    /// The X in the corner.
    func close() {
        beep()
        if popup != nil { popup = nil; return }
        switch tab {
        case .radio: go(.radio)
        case .player: go(.player)
        case .phone: go(.phone)
        default: tab = memory.onPlayer ? .player : .radio; go(memory.onPlayer ? .player : .radio)
        }
    }
    func back() {
        beep()
        switch page {
        case .settings(.language): go(.settings(.display))
        case .settings(.main): break
        case .settings, .devices, .audio: if tab == .settings { go(.settings(.main)) }
        case .library: if filter != nil || !query.isEmpty { filter = nil; query = ""; home() }
        case .messages: recipient = nil; go(.phone)
        default: break
        }
    }
    var canGoBack: Bool {
        switch page {
        case .settings(.main): false
        case .settings: true
        case .devices, .audio: tab == .settings
        case .library: filter != nil || !query.isEmpty
        case .messages: true
        default: false
        }
    }
    func openClockSettings() { guard power == .on else { return }; select(.settings); go(.settings(.clock)) }
    func show(_ p: Popup) { beep(); popup = p; typed = ""; if p == .controls { popupClock = 5 }; if p == .tracks { home(); cursor = track; top = max(0, min(track - 2, rows.count - 6)) } }
    func dismiss() { beep(); popup = nil }

    // MARK: Power and knobs

    func boot() {
        guard power == .off else { return }
        power = .booting
        bootClock = 2.6
    }
    func accept() {
        guard power == .disclaimer else { return }
        beep()
        power = .on
        tab = memory.onPlayer ? .player : .radio
        go(memory.onPlayer ? .player : .radio)
    }
    func pushLeft() {
        switch power {
        case .off: boot()
        case .booting: break
        default: power = .off; popup = nil; endCall(); navigation.stop()
        }
    }
    func turnLeft(_ n: Int) {
        guard power != .off, power != .booting else { return }
        memory.volume = max(0, min(38, memory.volume + n))
        volumeShown = true
        volumeClock = 1.8
    }
    func wake() { if power == .dark { power = .on } }

    func turnRight(_ n: Int) {
        guard power == .on else { return }
        if popup == .tune || (popup == nil && page == .radio) { step(n); return }
        if popup != nil && popup != .tracks { return }
        if page == .player && popup == nil { skip(n > 0 ? 1 : -1); return }
        if page == .nav && navigation.isMap { navigation.zoom(-n); return }
        let r = rows
        guard !r.isEmpty else { return }
        cursor = max(0, min(r.count - 1, cursor + n))
        if cursor < top { top = cursor } else if cursor >= top + visible { top = cursor - visible + 1 }
    }
    func pushRight() {
        guard power == .on else { if power == .disclaimer { accept() } else { wake() }; return }
        if popup == .tune { popup = nil; return }
        if popup == nil && page == .radio { openBrowse(); return }
        if popup == nil && page == .player { openLibrary(); return }
        if popup == nil || popup == .tracks { tapRow(cursor) }
    }

    // MARK: Radio

    var frequency: Int { memory.tuned[memory.band.rawValue]! }
    var station: Station? { Station.on(memory.band, frequency) }
    private var presetKey: String { memory.band.isAM ? "am" : memory.band.rawValue }
    var presets: [Int] {
        get { memory.presets[presetKey] ?? Array(repeating: 0, count: 12) }
        set { memory.presets[presetKey] = newValue }
    }
    func frequencyText(_ f: Int) -> String {
        switch memory.band {
        case .fm: String(format: "%.1f", Double(f) / 1000)
        case .dab: ""
        default: "\(f)"
        }
    }
    func label(_ f: Int) -> String {
        if let s = Station.on(memory.band, f), !s.name.isEmpty { return s.name }
        return memory.band == .dab ? t("Unavailable", "Nicht erreichbar") : frequencyText(f)
    }
    /// What the status bar says about the source.
    var sourceText: (icon: String, text: String) {
        if memory.onPlayer {
            if memory.source == .bluetooth && memory.connected == nil { return ("bluetooth", t("No Bluetooth", "Kein Blutooth")) }
            return (memory.source.rawValue, current?.title ?? (memory.source == .disc ? t("No Disc", "Keine Disk") : t("No Files", "Keine Dateien")))
        }
        return ("radio", (memory.band.isAM ? "AM" : memory.band.rawValue.uppercased()) + " " + label(frequency))
    }
    func select(_ b: Band) { beep(); if b.isAM { memory.amBand = b }; memory.band = b; presetPage = 0 }
    func selectAM() { select(memory.amBand) }
    func tune(to f: Int) { memory.tuned[memory.band.rawValue] = f; memory.onPlayer = false; seeks += 1 }
    func step(_ n: Int) {
        let (lo, hi, grid) = memory.band.range
        var f = frequency + n * grid
        if f > hi { f = lo } else if f < lo { f = hi }
        tune(to: f)
    }
    func seek(_ way: Int) {
        beep()
        let list = (memory.band.isAM ? Station.am : memory.band == .dab ? Station.dab : Station.fm).keys.filter { (memory.band.range.0...memory.band.range.1).contains($0) }.sorted()
        guard !list.isEmpty else { return }
        tune(to: way > 0 ? list.first { $0 > frequency } ?? list[0] : list.last { $0 < frequency } ?? list.last!)
    }
    func tapPreset(_ i: Int) { guard presets[i] > 0 else { return }; beep(); tune(to: presets[i]) }
    func storePreset(_ i: Int) { presets[i] = frequency; stored = i; storedClock = 0.6; confirms += 1 }
    func turnPresets() { beep(); presetPage = 1 - presetPage }
    func toggleMap() { beep(); mapPreview.toggle() }
    func togglePlayerMap() { beep(); playerMap.toggle(); if page == .info { go(.player) } }
    func openBrowse() { beep(); showAll = false; go(.browse) }
    func browseAll(_ all: Bool) { beep(); showAll = all; go(.browse) }
    func openAudio() { beep(); go(.audio) }

    /// Digits that can still lead to a frequency of this band.
    func canType(_ d: Int) -> Bool { !matches(typed + "\(d)").isEmpty }
    private func matches(_ s: String) -> [Int] {
        let (lo, hi, grid) = memory.band.range
        return stride(from: lo, through: hi, by: grid).filter { "\(memory.band == .fm ? $0 / 100 : $0)".hasPrefix(s) }
    }
    func type(_ d: Int) {
        guard canType(d) else { return }
        beep()
        typed += "\(d)"
        let m = matches(typed)
        if m.count == 1, "\(memory.band == .fm ? m[0] / 100 : m[0])" == typed { tune(to: m[0]); popup = nil }
    }
    func untype() { beep(); typed = String(typed.dropLast()) }
    var typedText: String { typed.isEmpty ? (memory.band == .dab ? "\(frequency)" : frequencyText(frequency)) : typed }
    func enterTyped() {
        beep()
        let v = (Int(typed) ?? 0) * (memory.band == .fm ? 100 : 1), (lo, hi, _) = memory.band.range
        if (lo...hi).contains(v) { tune(to: v) }
        popup = nil
    }

    // MARK: Player

    func available(_ s: Source) -> Bool {
        switch s {
        case .usb, .bluetooth: true
        case .disc: true
        case .sd: card
        case .aux: false
        }
    }
    var current: Track? {
        if memory.source == .disc && !disc || memory.source == .bluetooth && memory.connected == nil { return nil }
        let t = memory.source.tracks
        return t.indices.contains(track) ? t[track] : nil
    }
    func choose(_ s: Source) {
        guard available(s) else { return }
        beep()
        popup = nil
        if s != memory.source { load(s) }
        memory.onPlayer = true
        tab = .player
        go(.player)
    }
    /// A new source starts with its first song; the shuffled order of the old one no longer holds.
    private func load(_ s: Source) { memory.source = s; order = []; play(0) }
    func play(_ i: Int) { track = i; position = 0; playing = true; seeks += 1; memory.onPlayer = true }
    func playPause() { guard current != nil else { return }; beep(); playing.toggle() }
    func skip(_ n: Int) {
        let count = memory.source.tracks.count
        guard current != nil else { return }
        beep()
        if n < 0 && position > 3 { position = 0; seeks += 1; return }
        advance(n, count)
    }
    private func advance(_ n: Int, _ count: Int) {
        if shuffle {
            if order.isEmpty { order = (0..<count).filter { $0 != track }.shuffled() }
            play(order.isEmpty ? 0 : order.removeLast())
        } else { play((track + n + count) % count) }
    }
    func toggleRepeat() { beep(); again.toggle() }
    func toggleShuffle() { beep(); shuffle.toggle(); order = [] }
    func openLibrary() { guard current != nil else { return }; beep(); libraryTab = 4; go(.library) }
    func openLibrary(_ t: Int) { beep(); libraryTab = t; filter = nil; query = ""; home() }
    func search(_ s: String) { query = s; popup = nil; home() }
    func jump(to letter: String) {
        beep()
        popup = nil
        if let i = rows.firstIndex(where: { $0.text.uppercased() >= letter }) { cursor = i; top = max(0, min(i, rows.count - visible)) }
    }
    func toggleInfo() { beep(); go(page == .info ? .player : .info) }

    func useDiscSlot() {
        if disc { eject(); return }
        disc = true
        guard power == .on else { return }
        load(.disc)
        tab = .player
        go(.player)
    }
    func eject() {
        guard disc else { return }
        disc = false
        if memory.source == .disc { leaveSource() }
    }
    func useCardSlot() {
        card.toggle()
        if card {
            guard power == .on else { return }
            load(.sd)
            tab = .player
            go(.player)
        } else if memory.source == .sd { leaveSource() }
    }
    private func leaveSource() {
        let listening = memory.onPlayer
        load(.usb)
        memory.onPlayer = false
        if listening, tab == .player { tab = .radio; go(.radio) }
    }

    // MARK: Climate, seats, switches

    /// Any deliberate change of fan or air direction leaves automatic mode.
    func climate(_ f: (inout ClimateMemory) -> Void) {
        var c = memory.climate
        f(&c)
        if c.sync { c.right = c.left }
        if c.rearSync { c.rearRight = c.rearLeft }
        memory.climate = c
    }
    func pressClimate(_ f: (inout ClimateMemory) -> Void) { beep(); climate(f) }
    func temperature(_ seat: Seat, _ n: Int) {
        climate { c in
            c.on = true
            let r = { (v: Int) in max(ClimateMemory.low, min(ClimateMemory.high, v + n)) }
            if seat == .driver { c.left = r(c.left) } else { c.right = r(c.right); c.sync = false }
            c.maxAC = false
        }
    }
    func setFan(_ v: Int) { climate { $0.on = true; $0.auto = false; $0.maxAC = false; $0.fan = max(1, min(7, v)) } }
    func setAir(_ v: Int) { climate { $0.on = true; $0.auto = false; $0.frontDefrost = false; $0.air = v } }
    func pressAuto() { climate { $0.on = true; $0.auto = true; $0.ac = true; $0.maxAC = false; $0.frontDefrost = false } }
    func pressMaxAC() { climate { c in c.maxAC.toggle(); c.on = true; if c.maxAC { c.ac = true; c.recirculate = true; c.auto = false; c.frontDefrost = false; c.air = 0; c.fan = 7 } else { c.auto = true; c.recirculate = false } } }
    func pressFrontDefrost() { climate { c in c.frontDefrost.toggle(); c.on = true; if c.frontDefrost { c.ac = true; c.recirculate = false; c.auto = false; c.maxAC = false; c.fan = 6 } else { c.auto = true } } }
    func pressClimatePower() { climate { $0.on.toggle() } }
    /// Fan speed now, 0…7. Automatic works harder the further the set temperature is from the cabin's.
    var fanSpeed: Int {
        let c = memory.climate
        guard c.on else { return 0 }
        return c.maxAC ? 7 : c.auto ? max(2, min(6, 2 + abs((c.left + c.right) / 2 - 22) / 2)) : c.fan
    }
    func toggleHeat(_ s: Seat) { beep(); heat[s] = ((heat[s] ?? 0) + 2) % 3; vent[s] = 0; popupClock = 5 }
    func toggleVent(_ s: Seat) { beep(); vent[s] = ((vent[s] ?? 0) + 2) % 3; heat[s] = 0; popupClock = 5 }
    func toggleWheel() { beep(); wheelHeat.toggle(); popupClock = 5 }
    func toggleSunshade() { beep(); sunshade.toggle(); popupClock = 5 }
    func screenOff() { beep(); popup = nil; power = .dark }
    func toggleHazard() { hazard.toggle(); hazardClock = 0; hazardLit = hazard; if hazard { ticks += 1 } }

    // MARK: Phone

    static let texts: [(String, String)] = [
        ("Yes", "Ja"), ("No", "Nein"), ("Okay", "Okay"), ("I can't talk right now", "Ich kann jetzt nicht sprechen"), ("Call me", "Rufen Sie mich an"),
        ("I'll call you later", "Ich werde Sie später anrufen"), ("I'm on my way", "Ich bin schon unterwegs"), ("Thanks", "Vielen Dank"), ("I'll be late", "Ich werde mich verspäten"),
        ("I will be 10 minutes late", "Ich werde mich 10 Minuten verspäten"), ("See you in 10 minutes", "Wir sehen uns in 10 Minuten"), ("Stuck in traffic", "Ich stehe in einem Stau"),
        ("Start without me", "Fangen Sie ohne mich an"), ("Where are you?", "Wo sind Sie?"), ("Are you there yet?", "Sind Sie schon da?"), ("I need directions", "Ich brauche eine Wegbeschreibung"),
        ("I'm lost", "Ich habe mich verfahren"), ("See you later", "Bis später")]
    @ObservationIgnored private var recipientWanted = false

    var phoneReady: Bool { memory.connected != nil }
    func changePin() { beep(); pin = Self.newPin() }
    private static func newPin() -> String { String(format: "%04d", Int.random(in: 0...9999)) }
    func startPairing() { beep(); popup = .pairing; popupClock = 4 }
    func finishPairing(favourite: Bool) {
        beep()
        let name = "iPhone" + (memory.devices.isEmpty ? "" : " \(memory.devices.count + 1)")
        memory.devices.insert(name, at: favourite ? 0 : memory.devices.count)
        connect(name)
        popup = nil
    }
    private func connect(_ d: String?) {
        memory.connected = d
        if d == nil { call = nil; if memory.source == .bluetooth { seeks += 1 } }
    }
    private func forget(_ d: String) { memory.devices.removeAll { $0 == d }; if memory.connected == d { connect(nil) }; home() }
    func openDevices(_ audio: Bool) { beep(); deviceTab = audio ? 1 : 0; go(.devices) }
    func dial(_ c: Contact) {
        guard phoneReady, call == nil else { return }
        call = Call(contact: c, state: .dialling)
        (muted, onHandset) = (false, false)
        log(c, .outgoing)
        tab = .phone
        go(.phone)
    }
    func pressKey(_ k: String) { beep(); if digits.count < 18 { digits += k } }
    func deleteKey() { beep(); digits = String(digits.dropLast()) }
    func dialDigits() {
        guard !digits.isEmpty else { return }
        let n = digits
        digits = ""
        popup = nil
        dial(Contact.book.first { $0.number.filter(\.isNumber) == n.filter(\.isNumber) } ?? Contact(name: n, number: n))
    }
    func redial() { guard let last = memory.calls.first(where: { $0.way == .outgoing }) else { return }; beep(); dial(last.contact) }
    func ring(_ c: Contact) { guard phoneReady, call == nil, power == .on || power == .dark else { return }; power = .on; call = Call(contact: c, state: .ringing); popup = .incoming }
    func answer() { beep(); popup = nil; guard let c = call else { return }; call?.state = .active; call?.time = 0; (muted, onHandset) = (false, false); log(c.contact, .incoming); tab = .phone; go(.phone) }
    func ignore() { beep(); popup = nil; if let c = call { log(c.contact, .missed) }; call = nil }
    func hangUp() { beep(); endCall() }
    private func endCall() { if popup == .incoming { popup = nil }; call = nil; speech.append("") }
    func toggleMute() { beep(); muted.toggle() }
    func toggleHandset() { beep(); onHandset.toggle() }
    func toggleHold() { guard call?.state == .active else { return }; beep(); call?.held.toggle() }
    func openPhonebook() { beep(); recipientWanted = false; go(.phonebook) }
    func openRecents() { beep(); recentTab = 3; go(.recents) }
    func openRecents(_ t: Int) { beep(); recentTab = t; home() }
    func openMessages() { beep(); recipient = nil; go(.phonebook); recipientWanted = true }
    var pickingRecipient: Bool { recipientWanted && page == .phonebook }
    private func send(_ text: String, to c: Contact) {
        popup = .sent
        popupClock = 1.6
        confirms += 1
        if text == t("Call me", "Rufen Sie mich an") { callBack = (c, 7) }
    }
    private func favour(_ c: Contact) {
        beep()
        if let i = memory.favourites.firstIndex(of: c) { memory.favourites[i] = nil } else if let i = memory.favourites.firstIndex(where: { $0 == nil }) { memory.favourites[i] = c; confirms += 1 }
    }
    func isFavourite(_ i: Int) -> Bool { Contact.book.indices.contains(i) && memory.favourites.contains(Contact.book[i]) }
    private func log(_ c: Contact, _ w: CallRecord.Way) { memory.calls.insert(CallRecord(contact: c, way: w, time: time), at: 0); memory.calls = Array(memory.calls.prefix(34)) }

    // MARK: Sound

    enum Program: Equatable { case silence, hiss, music(Int, thin: Bool) }
    enum Tone { case none, ringback, ringtone }
    var program: Program {
        guard power == .on || power == .dark || power == .disclaimer else { return .silence }
        if memory.onPlayer { return playing ? current.map { .music($0.tune, thin: false) } ?? .silence : .silence }
        if let s = station { return .music(s.tune, thin: memory.band.isAM) }
        return memory.band == .dab ? .silence : .hiss
    }
    var tone: Tone { guard let call, !onHandset else { return .none }; return call.state == .dialling ? .ringback : call.state == .ringing ? .ringtone : .none }
    /// Phone and guidance push the music aside.
    var duck: Double { call != nil ? 0 : navigation.talking > 0 ? 0.25 : 1 }
    var loudness: Double {
        let speed = [0, 0.004, 0.008, 0.013][setting("speedVolume")] * navigation.speed * 3.6 / 10
        return pow(min(1, Double(memory.volume) / 38 + (memory.volume > 0 ? speed : 0)), 1.6)
    }
    func takeSpeech() -> [String] { defer { speech = [] }; return speech }
    func say(_ s: String) { speech.append(s); if !s.isEmpty { navigation.talking = 2.8 } }

    // MARK: Clockwork

    func step(_ dt: Double) {
        second += dt
        if second > 0.5 { second = 0; date = Date() }
        if hazard {
            hazardClock += dt
            if hazardClock >= 0.36 { hazardClock -= 0.36; hazardLit.toggle(); ticks += 1 }
        } else if hazardLit { hazardLit = false }
        if volumeShown { volumeClock -= dt; if volumeClock <= 0 { volumeShown = false } }
        if stored != nil { storedClock -= dt; if storedClock <= 0 { stored = nil } }
        if power == .booting { bootClock -= dt; if bootClock <= 0 { power = .disclaimer } }
        guard power != .off, power != .booting else { return }

        if memory.onPlayer, playing, let song = current, call == nil {
            position += dt
            if position >= song.length { if again { position = 0; seeks += 1 } else { advance(1, memory.source.tracks.count) } }
        }
        if let p = popup {
            popupClock -= dt
            if popupClock <= 0 {
                if p == .controls && setting("timeout") == 1 { popup = nil }
                if p == .pairing { popup = .askFavourite }
                if p == .sent { popup = nil; go(.phone) }
            }
        }
        if let (c, wait) = callBack { callBack = wait > dt ? (c, wait - dt) : nil; if wait <= dt { ring(c) } }
        if var c = call {
            c.time += c.held ? 0 : dt
            if c.state == .dialling && c.time > 9 {
                c.state = .active
                c.time = 0
                say(t("Hello, you have reached the voicemail of \(c.contact.name). Please leave a message after the tone.", "Guten Tag, hier ist die Mailbox von \(c.contact.name). Bitte sprechen Sie nach dem Ton."))
            }
            if c.state == .ringing && c.time > 25 { log(c.contact, .missed); call = nil; popup = nil } else { call = c }
        }
        navigation.step(dt, self)
        if page == .nav {
            // Every list opens at its first line; the list of turns gets shorter on the way.
            if navigation.screen != navScreen { navScreen = navigation.screen; home() }
            if !navigation.isMap { let last = max(0, rows.count - 1); if cursor > last { cursor = last }; if top > last { top = last } }
        }
    }

    /// Everything to write to disk, with the car's place on the map.
    func remember() -> HeadUnitMemory {
        memory.node = navigation.nearestNode
        (memory.home, memory.found, memory.saved) = (navigation.home, navigation.found, navigation.saved)
        return memory
    }
}
