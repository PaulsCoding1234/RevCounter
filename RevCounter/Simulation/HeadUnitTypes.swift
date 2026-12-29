import Foundation

enum Band: String, Codable, CaseIterable {
    case fm, mw, lw, sw, dab
    var isAM: Bool { self != .fm && self != .dab }
    /// Lowest, highest and grid in kHz; services by number on DAB.
    var range: (Int, Int, Int) {
        switch self {
        case .fm: (87_500, 108_000, 100)
        case .mw: (531, 1611, 9)
        case .lw: (153, 279, 9)
        case .sw: (5_900, 15_800, 5)
        case .dab: (1, 7, 1)
        }
    }
}

struct Station {
    let name: String
    let news: Bool
    let tune: Int                              // which piece of music it plays
    let text: String
    static let fm: [Int: Station] = [
        87_500: .init(name: "", news: false, tune: 6, text: ""), 88_100: .init(name: "", news: false, tune: 3, text: ""),
        88_600: .init(name: "RADIO 24", news: true, tune: 0, text: "RADIO 24 - VIA MONTE ROSA 91 - MILANO"),
        93_100: .init(name: "105 FM", news: false, tune: 1, text: "105 FM"), 96_400: .init(name: "DEEJAY", news: false, tune: 2, text: "DEEJAY"),
        98_100: .init(name: "", news: false, tune: 7, text: ""), 101_700: .init(name: "CAPITAL", news: false, tune: 4, text: "CAPITAL"),
        104_300: .init(name: "R ITALIA", news: false, tune: 5, text: "R ITALIA"),
        105_100: .init(name: "", news: false, tune: 8, text: ""), 107_900: .init(name: "", news: false, tune: 9, text: ""),
    ]
    static let am: [Int: Station] = [531: .init(name: "", news: true, tune: 0, text: ""), 603: .init(name: "", news: false, tune: 5, text: ""),
                                     999: .init(name: "", news: false, tune: 8, text: ""), 1602: .init(name: "", news: false, tune: 4, text: ""),
                                     1611: .init(name: "", news: false, tune: 6, text: ""), 189: .init(name: "", news: false, tune: 9, text: "")]
    static let dab: [Int: Station] = [1: fm[88_600]!, 2: fm[93_100]!, 3: fm[96_400]!, 4: fm[101_700]!, 5: fm[104_300]!,
                                      6: .init(name: "RTL Group", news: false, tune: 7, text: "RTL Group")]
    static func on(_ b: Band, _ f: Int) -> Station? { b == .fm ? fm[f] : b == .dab ? dab[f] : am[f] }
}

struct Track: Hashable {
    let title: String, artist: String, album: String, genre: String, length: Double, tune: Int
}

enum Source: String, Codable, CaseIterable {
    case disc, usb, sd, aux, bluetooth
    var tracks: [Track] {
        func album(_ name: String, _ artist: String, _ genre: String, _ t: [(String, Double, Int)]) -> [Track] {
            t.map { Track(title: $0.0, artist: artist, album: name, genre: genre, length: $0.1, tune: $0.2) }
        }
        switch self {
        case .usb: return album("Strada Statale", "Officina 322", "Electronic", [("Notte a Modena", 214, 2), ("Via Emilia", 187, 1), ("Tangenziale", 243, 7)])
                + album("Sera d'Estate", "Quartetto Panaro", "Jazz", [("Tramonto", 268, 4), ("Piazza Grande", 231, 5), ("Portici", 199, 9)])
                + album("Sei Cilindri", "Biturbo", "Rock", [("Quattro Ruote", 205, 3), ("Giri Alti", 178, 8)])
        case .disc: return album("Gran Turismo", "Orchestra del Viale", "Classical", [("Track 1", 252, 6), ("Track 2", 224, 9), ("Track 3", 301, 4), ("Track 4", 197, 5), ("Track 5", 276, 0)])
        case .sd: return album("Garage", "Biturbo", "Rock", [("Folgore", 190, 8), ("Seconda Marcia", 212, 3), ("Ghibli", 236, 2)])
        case .bluetooth: return album("On the Phone", "Officina 322", "Electronic", [("Vento Caldo", 221, 7), ("Lungomare", 208, 1), ("Ultima Curva", 239, 2)])
        case .aux: return []
        }
    }
}

struct Contact: Codable, Equatable, Hashable {
    var name: String
    var number: String
    /// Numbers from the range Germany keeps free for films.
    static let book = [Contact(name: "Autohaus", number: "030 23125 014"), Contact(name: "Erika Mustermann", number: "030 23125 022"), Contact(name: "John Doe", number: "030 23125 037"),
                       Contact(name: "Kelly Smith", number: "030 23125 041"), Contact(name: "Max Mustermann", number: "030 23125 055"), Contact(name: "Trattoria del Viale", number: "030 23125 068")]
}

struct CallRecord: Codable, Equatable {
    enum Way: Int, Codable { case incoming, outgoing, missed }
    var contact: Contact
    var way: Way
    var time: Date
}

struct ClimateMemory: Codable, Equatable {
    var on = true, auto = true, ac = true, maxAC = false, recirculate = false, sync = false
    var frontDefrost = false, rearDefrost = false
    var left = 22, right = 22, fan = 3
    var air = 1                                // 0 face, 1 face and feet, 2 feet, 3 feet and windscreen
    var rearOn = true, rearAuto = true, rearLock = false, rearAC = true, rearSync = false
    var rearLeft = 22, rearRight = 22, rearFan = 3, rearAir = 1
    static let low = 15, high = 29             // the ends read LO and HI
}

/// What the unit remembers without power.
struct HeadUnitMemory: Codable {
    var german: Bool
    var settings: [String: Int] = [:]
    var clockShift = 0.0
    var band = Band.fm
    var amBand = Band.mw
    var tuned: [String: Int] = ["fm": 88_600, "mw": 531, "lw": 189, "sw": 6_155, "dab": 1]
    var presets: [String: [Int]] = ["fm": [88_600, 93_100, 96_400, 0, 101_700, 104_300, 87_500, 88_100, 98_100, 0, 105_100, 107_900],
                                    "am": [531, 603, 999, 0, 1602, 1611, 0, 0, 0, 0, 0, 0], "dab": [1, 2, 3, 0, 4, 5, 6, 0, 0, 0, 0, 0]]
    var onPlayer = false
    var source = Source.usb
    var volume = 14
    var balance = 0, fade = 0
    var tone = [0, 0, 0]
    var climate = ClimateMemory()
    var devices: [String] = []
    var connected: String?
    var favourites: [Contact?] = Array(repeating: nil, count: 5)
    var calls: [CallRecord] = []
    var home: Int?
    var found: [MapPlace] = []
    var saved: [MapPlace] = []
    var node = 2                               // the factory gate
    var odometer = 0.0
}
