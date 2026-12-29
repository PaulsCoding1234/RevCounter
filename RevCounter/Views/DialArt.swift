import SwiftUI
import CoreText

/// Geometry of the instrument, measured in the pixel grid of the reference photo
/// (1836 wide). Everything is drawn in these units and scaled to fit.
enum Dial {
    static let centre = CGPoint(x: 911, y: 932)
    static let extent: CGFloat = 1826                 // side of the square the gauge fills
    static let hub = CGPoint(x: 916, y: 771)
    static let hubRadius: CGFloat = 126
    static let clockCentre = CGPoint(x: 900, y: 1384)

    /// Rev/min → needle angle in degrees (counter-clockwise from 3 o'clock). The scale is
    /// squeezed below 500, exactly as printed on the original.
    static let scale: [(Double, Double)] = [
        (0, 210.6), (500, 201.4), (1000, 183.4), (1500, 165.2), (2000, 146.8), (2500, 130.3),
        (3000, 114.0), (3500, 95.7), (4000, 77.9), (4500, 59.9), (5000, 41.4), (5500, 22.9),
        (6000, 4.3), (6500, -13.8), (7000, -32.8), (7300, -40)
    ]
    static func angle(rpm: Double) -> Double { Engine.interpolate(rpm, scale) }

    struct Tick { let from: CGPoint, to: CGPoint, width: CGFloat }
    private static func t(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat, _ w: CGFloat) -> Tick {
        Tick(from: .init(x: a, y: b), to: .init(x: c, y: d), width: w)
    }
    static let ticks: [Tick] = [
        t(219, 1193, 373, 1105, 33), t(172, 1063, 308, 1016, 21), t(150, 816, 313, 812, 34),
        t(203, 583, 322, 617, 21), t(317, 380, 441, 463, 34), t(467, 241, 531, 325, 21),
        t(638, 147, 684, 274, 35), t(849, 95, 855, 200, 21), t(1061, 100, 1030, 243, 34),
        t(1262, 175, 1208, 273, 21), t(1441, 309, 1331, 408, 34), t(1580, 491, 1465, 543, 21)
    ]
    static let redTicks: [Tick] = [
        t(1660, 717, 1492, 732, 33), t(1666, 958, 1524, 931, 20), t(1592, 1203, 1437, 1107, 36)
    ]
    static let numerals: [(String, CGRect)] = [
        ("5", box(352, 935, 422, 1060)), ("10", box(328, 720, 450, 851)), ("20", box(424, 485, 582, 621)),
        ("30", box(635, 305, 796, 441)), ("40", box(922, 268, 1098, 406)), ("50", box(1181, 429, 1342, 566)),
        ("60", box(1314, 692, 1475, 828)), ("70", box(1277, 974, 1438, 1106)),
        ("12", box(866, 1118, 941, 1198)), ("9", box(625, 1347, 670, 1423)),
        ("3", box(1121, 1347, 1167, 1423)), ("6", box(875, 1583, 918, 1661))
    ]
    static let captions: [(String, CGRect)] = [("x 100", box(827, 508, 993, 557)), ("1/min", box(814, 574, 998, 631))]
    static func box(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) -> CGRect {
        CGRect(x: a, y: b, width: c - a, height: d - b)
    }
}

extension Color {
    init(_ r: Double, _ g: Double, _ b: Double) { self.init(red: r / 255, green: g / 255, blue: b / 255) }
    static let print = Color(212, 202, 188)           // aged off-white dial printing
    static let needleBright = Color(253, 208, 40)
    static let needleDeep = Color(205, 142, 8)
    static let handOrange = Color(236, 152, 8)
    static let redZone = Color(211, 66, 40)
}

/// Outlines of a string in a DIN face, for fitting printed lettering to exact boxes.
func dinPath(_ text: String, font name: String = "DINCondensed-Bold") -> Path {
    dinPath(text, font: CTFontCreateWithName(name as CFString, 200, nil))
}

func dinPath(_ text: String, font: CTFont) -> Path {
    let line = CTLineCreateWithAttributedString(NSAttributedString(
        string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font]))
    let path = CGMutablePath()
    for run in CTLineGetGlyphRuns(line) as! [CTRun] {
        for i in 0..<CTRunGetGlyphCount(run) {
            var glyph = CGGlyph(), at = CGPoint.zero
            CTRunGetGlyphs(run, CFRange(location: i, length: 1), &glyph)
            CTRunGetPositions(run, CFRange(location: i, length: 1), &at)
            if let outline = CTFontCreatePathForGlyph(font, glyph, nil) {
                path.addPath(outline, transform: CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: at.x, ty: 0))
            }
        }
    }
    return Path(path)
}

func dinPath(_ text: String, fitting box: CGRect, font: String = "DINCondensed-Bold") -> Path {
    let raw = dinPath(text, font: font), b = raw.boundingRect
    guard b.width > 0, b.height > 0 else { return raw }
    return raw.applying(CGAffineTransform(translationX: -b.minX, y: -b.minY)
        .concatenating(CGAffineTransform(scaleX: box.width / b.width, y: box.height / b.height))
        .concatenating(CGAffineTransform(translationX: box.minX, y: box.minY)))
}

/// Lettering with its strokes thinned by `amount`, still filling the same box.
func slimPath(_ text: String, fitting box: CGRect, by amount: CGFloat) -> Path {
    let fat = dinPath(text, fitting: box.insetBy(dx: -amount, dy: -amount))
    return fat.subtracting(fat.strokedPath(StrokeStyle(lineWidth: amount * 2, lineJoin: .round)))
}

func circle(_ c: CGPoint, _ r: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
}

/// Tapered pointer along +x from the origin.
func pointerPath(from start: CGFloat, to end: CGFloat, base: CGFloat, tip: CGFloat) -> Path {
    var p = Path()
    p.move(to: CGPoint(x: start, y: -base))
    p.addLine(to: CGPoint(x: end - tip * 2.4, y: -tip))
    p.addQuadCurve(to: CGPoint(x: end - tip * 2.4, y: tip), control: CGPoint(x: end + tip * 2.4, y: 0))
    p.addLine(to: CGPoint(x: start, y: base))
    p.closeSubpath()
    return p
}
