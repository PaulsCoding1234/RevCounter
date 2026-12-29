import SwiftUI

/// Building blocks of the touchscreen, laid out on its 800 × 600 picture.
enum Touch {
    static let size = CGSize(width: 800, height: 600)
    static let edge = Color(84, 103, 122), pale = Color(228, 236, 243), dim = Color(98, 112, 124), sky = Color(134, 178, 224)
    static let plate = LinearGradient(colors: [Color(36, 48, 60), Color(16, 24, 33)], startPoint: .top, endPoint: .bottom)
    static let lit = LinearGradient(stops: [.init(color: Color(40, 72, 124), location: 0), .init(color: Color(58, 102, 172), location: 0.45), .init(color: Color(104, 158, 232), location: 1)], startPoint: .top, endPoint: .bottom)
    static let steel = LinearGradient(colors: [Color(66, 88, 114), Color(48, 66, 88)], startPoint: .top, endPoint: .bottom)
    static let red = Color(226, 40, 40), green = Color(74, 196, 84)
}

extension View {
    /// Places a view by its top-left corner on the 800 × 600 picture.
    func at(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> some View { frame(width: w, height: h).position(x: x + w / 2, y: y + h / 2) }
    func face(_ size: CGFloat, _ bold: Bool = false) -> some View { font(.custom(bold ? "HelveticaNeue-Bold" : "HelveticaNeue-Medium", fixedSize: size)) }
    /// The navigation pages use another typeface.
    func navFace(_ size: CGFloat, _ bold: Bool = false) -> some View { font(.custom(bold ? "Verdana-Bold" : "Verdana", fixedSize: size)) }
}

/// Answers at once and shows no fading, like the real thing.
struct TouchStyle: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.contentShape(Rectangle()).brightness(c.isPressed ? 0.18 : 0)
    }
}

/// Dark glassy key with a thin steel edge.
struct Plate: View {
    var on = false
    var radius: CGFloat = 9
    var body: some View {
        RoundedRectangle(cornerRadius: radius).fill(on ? Touch.lit : Touch.plate).strokeBorder(on ? Color(140, 184, 236) : Touch.edge, lineWidth: 1.6)
    }
}

struct Key<Label: View>: View {
    let name: String
    var on = false
    var enabled = true
    var radius: CGFloat = 9
    let action: () -> Void
    @ViewBuilder let label: Label
    var body: some View {
        Button(action: action) {
            label.foregroundStyle(enabled ? Color.white : Touch.dim).frame(maxWidth: .infinity, maxHeight: .infinity).background { Plate(on: on, radius: radius) }
        }
        .buttonStyle(TouchStyle()).disabled(!enabled)
        .accessibilityLabel(name).accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A long bar divided into keys.
struct Strip<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        HStack(spacing: 0) { content }
            .background(Touch.plate)
            .clipShape(RoundedRectangle(cornerRadius: 9))
            .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(Touch.edge, lineWidth: 1.6).allowsHitTesting(false) }
    }
}

struct Segment<Label: View>: View {
    let name: String
    var on = false
    var enabled = true
    var last = false
    let action: () -> Void
    @ViewBuilder let label: Label
    var body: some View {
        Button(action: action) {
            label.foregroundStyle(enabled ? Color.white : Touch.dim).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background { if on { Rectangle().fill(Touch.lit) } }
                .overlay(alignment: .trailing) { if !last { Rectangle().fill(Touch.edge.opacity(0.8)).frame(width: 1.4) } }
        }
        .buttonStyle(TouchStyle()).disabled(!enabled)
        .accessibilityLabel(name).accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Steel-blue window over the dimmed page.
struct Window<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        ZStack { content }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { RoundedRectangle(cornerRadius: 10).fill(Touch.steel).strokeBorder(Color(150, 184, 220), lineWidth: 3) }
    }
}

struct RedCross: View {
    let action: () -> Void
    var body: some View {
        Key(name: "Close", action: action) { Image(systemName: "xmark").font(.system(size: 30, weight: .black)).foregroundStyle(Touch.red) }
    }
}

/// Path of the page: back arrow, where you are, and the way out.
struct Crumbs: View {
    let unit: HeadUnit
    let path: [String]
    var body: some View {
        Strip {
            Segment(name: "Back", enabled: unit.canGoBack, action: unit.back) { Image(systemName: "arrow.left").font(.system(size: 30, weight: .black)).opacity(unit.canGoBack ? 1 : 0.45) }.frame(width: 104)
            HStack(spacing: 7) {
                ForEach(Array(path.enumerated()), id: \.offset) { i, s in
                    if i > 0 { Text(">").foregroundStyle(.white) }
                    Text(s).foregroundStyle(i == path.count - 1 && i > 0 ? Touch.sky : .white)
                }
                Spacer(minLength: 0)
            }
            .face(26).lineLimit(1).minimumScaleFactor(0.6).padding(.leading, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .trailing) { Rectangle().fill(Touch.edge.opacity(0.8)).frame(width: 1.4) }
            Segment(name: "Close", last: true, action: unit.close) { Image(systemName: "xmark").font(.system(size: 28, weight: .bold)) }.frame(width: 104)
        }
        .at(8, 54, 784, 56)
    }
}

/// Six lines, the chosen one between two bright rules, with a scroll bar on the right.
struct ListPanel: View {
    let unit: HeadUnit
    var lines = 6
    var height: CGFloat = 56
    var icon: ((Int) -> AnyView?)? = nil
    @State private var dragged: CGFloat = 0

    var body: some View {
        let rows = unit.rows, first = min(unit.top, max(0, rows.count - 1))
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                ForEach(0..<lines, id: \.self) { i in
                    let n = first + i
                    if n < rows.count { line(rows[n], n) } else { Color.clear.frame(height: height).overlay(alignment: .bottom) { rule } }
                }
            }
            .contentShape(Rectangle())
            .simultaneousGesture(DragGesture(minimumDistance: 14).onChanged { v in
                let n = Int(((dragged - v.translation.height) / height).rounded(.towardZero))
                if n != 0 { unit.scroll(n); dragged = v.translation.height }
            }.onEnded { _ in dragged = 0 })
            scrollBar(rows.count, first).frame(width: 94)
        }
        .background(LinearGradient(colors: [Color(50, 66, 84), Color(60, 78, 98)], startPoint: .top, endPoint: .bottom))
    }
    private var rule: some View { Rectangle().fill(Color(92, 112, 134).opacity(0.75)).frame(height: 1.3) }

    private func line(_ r: Row, _ n: Int) -> some View {
        let chosen = n == unit.cursor
        return HStack(spacing: 0) {
            Button { unit.tapRow(n) } label: {
                HStack(spacing: 10) {
                    if let v = icon?(n) { v }
                    Text(r.text).face(26).lineLimit(2).minimumScaleFactor(0.62).multilineTextAlignment(.leading)
                    Spacer(minLength: 4)
                    if !r.detail.isEmpty { Text(r.detail).face(24).foregroundStyle(r.enabled ? Color(200, 212, 224) : Touch.dim).lineLimit(1).minimumScaleFactor(0.6) }
                }
                .padding(.leading, 13).padding(.trailing, 8).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .buttonStyle(TouchStyle())
            extra(r)
        }
        .foregroundStyle(r.enabled ? Color.white : Color(132, 146, 160))
        .disabled(!r.enabled)
        .frame(height: height)
        .background { if chosen || r.marked { Rectangle().fill(LinearGradient(colors: [Color(8, 14, 24), Color(20, 32, 48)], startPoint: .top, endPoint: .bottom)) } }
        .overlay(alignment: .bottom) { if chosen { Rectangle().fill(Color(132, 182, 226)).frame(height: 3) } else { rule } }
        .overlay(alignment: .top) { if chosen { Rectangle().fill(Color(132, 182, 226)).frame(height: 3) } }
    }

    @ViewBuilder private func extra(_ r: Row) -> some View {
        switch r.extra {
        case .none: EmptyView()
        case .chevron(let s):
            HStack(spacing: 3) { Text(s).face(24); Image(systemName: "chevron.right").font(.system(size: 22, weight: .black)) }.padding(.trailing, 10).allowsHitTesting(false)
        case .checks(let list):
            HStack(spacing: 0) {
                ForEach(Array(list.enumerated()), id: \.offset) { _, c in
                    Button { unit.beep(); c.set() } label: {
                        HStack(spacing: 6) {
                            Text(c.label).face(c.label.contains("\n") ? 18 : 21).multilineTextAlignment(.center).lineLimit(2).lineSpacing(-3).fixedSize()
                            ZStack {
                                Rectangle().fill(Color(66, 88, 116).opacity(0.85))
                                if c.on { Image(systemName: "checkmark").font(.system(size: 28, weight: .heavy)) }
                            }
                            .frame(width: 44)
                        }
                        .padding(.leading, 9).frame(maxHeight: .infinity)
                    }
                    .buttonStyle(TouchStyle())
                    .accessibilityLabel("\(r.text) \(c.label)").accessibilityValue(c.on ? "on" : "off")
                }
            }
        case .step(let value, let less, let more):
            HStack(spacing: 0) {
                stepKey("minus", "\(r.text) less", less)
                Text(value).face(24).frame(minWidth: 46).padding(.horizontal, 4)
                stepKey("plus", "\(r.text) more", more)
            }
        case .trash(let f): square("trash.fill", "Delete \(r.text)", f)
        case .plus(let f): square("plus", "More for \(r.text)", f)
        }
    }
    private func stepKey(_ icon: String, _ name: String, _ f: @escaping () -> Void) -> some View {
        Button { unit.beep(); f() } label: { Image(systemName: icon).font(.system(size: 28, weight: .black)).frame(width: 50).frame(maxHeight: .infinity).background(Color(66, 88, 116).opacity(0.7)) }
            .buttonStyle(TouchStyle()).buttonRepeatBehavior(.enabled).accessibilityLabel(name)
    }
    private func square(_ icon: String, _ name: String, _ f: @escaping () -> Void) -> some View {
        Button { unit.beep(); f() } label: { Image(systemName: icon).font(.system(size: 22, weight: .bold)).frame(width: 66).frame(maxHeight: .infinity).background { Plate(radius: 5).padding(4) } }
            .buttonStyle(TouchStyle()).accessibilityLabel(name)
    }

    private func scrollBar(_ count: Int, _ first: Int) -> some View {
        let more = count > lines
        return VStack(spacing: 4) {
            arrow("arrowtriangle.up.fill", "Scroll up", more && first > 0, -1)
            GeometryReader { g in
                let k = more ? CGFloat(first) / CGFloat(count - lines) : 0
                Rectangle().fill(Color(24, 34, 48)).frame(width: 5).frame(maxWidth: .infinity)
                RoundedRectangle(cornerRadius: 4).fill(LinearGradient(colors: [Color(98, 116, 136), Color(50, 64, 80)], startPoint: .top, endPoint: .bottom)).frame(width: 48, height: 30)
                    .position(x: g.size.width / 2, y: 15 + (g.size.height - 30) * k)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                let span = CGFloat(lines) * height - 160
                unit.scroll(Int((v.location.y / span * CGFloat(count - lines)).rounded()) - unit.top)
            })
            arrow("arrowtriangle.down.fill", "Scroll down", more && first < count - lines, 1)
        }
        .padding(.vertical, 6).opacity(more ? 1 : 0).allowsHitTesting(more)
    }
    private func arrow(_ icon: String, _ name: String, _ on: Bool, _ way: Int) -> some View {
        Button { unit.beep(); unit.scroll(way * 5) } label: {
            Image(systemName: icon).font(.system(size: 24)).foregroundStyle(on ? .white : Touch.dim).frame(width: 52, height: 52).background { Plate(radius: 6) }
        }
        .buttonStyle(TouchStyle()).accessibilityLabel(name)
    }
}

// MARK: - Pictograms

/// Seat with rising warmth or a fan, drawn after the real keys. Faces right; mirrored for the passenger.
struct SeatIcon: View {
    let vented: Bool
    var mirrored = false
    var body: some View {
        Canvas { ctx, size in
            let k = min(size.width / 60, size.height / 56)
            ctx.translateBy(x: size.width / 2, y: size.height / 2)
            ctx.scaleBy(x: mirrored ? -k : k, y: k)
            ctx.translateBy(x: -30, y: -28)
            let line = StrokeStyle(lineWidth: 3.6, lineCap: .round, lineJoin: .round)
            // Cushion and backrest in one outline.
            var seat = Path()
            seat.move(to: CGPoint(x: 13, y: 33))
            seat.addLine(to: CGPoint(x: 36, y: 33))
            seat.addLine(to: CGPoint(x: 45, y: 5))
            seat.addQuadCurve(to: CGPoint(x: 54, y: 8), control: CGPoint(x: 52, y: 2))
            seat.addLine(to: CGPoint(x: 47, y: 38))
            seat.addQuadCurve(to: CGPoint(x: 41, y: 44), control: CGPoint(x: 46, y: 44))
            seat.addLine(to: CGPoint(x: 18, y: 44))
            seat.addQuadCurve(to: CGPoint(x: 13, y: 33), control: CGPoint(x: 11, y: 42))
            ctx.stroke(seat, with: .foreground, style: line)
            if vented {
                for i in 0..<4 {
                    var c = ctx
                    c.translateBy(x: 21, y: 13)
                    c.rotate(by: .degrees(Double(i) * 90 + 20))
                    var blade = Path()
                    blade.move(to: .zero)
                    blade.addCurve(to: CGPoint(x: 2, y: -13), control1: CGPoint(x: -9, y: -4), control2: CGPoint(x: -7, y: -13))
                    blade.addCurve(to: .zero, control1: CGPoint(x: 8, y: -11), control2: CGPoint(x: 4, y: -5))
                    c.fill(blade, with: .foreground)
                }
            } else {
                for x in [15.0, 24, 33] {
                    var wave = Path()
                    wave.move(to: CGPoint(x: x + 4, y: 55))
                    wave.addCurve(to: CGPoint(x: x, y: 22), control1: CGPoint(x: x - 8, y: 46), control2: CGPoint(x: x + 9, y: 34))
                    ctx.stroke(wave, with: .foreground, style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
                }
            }
        }
    }
}

/// Four soft blades.
struct FanIcon: View {
    var body: some View {
        Canvas { ctx, size in
            let k = min(size.width, size.height) / 28
            ctx.translateBy(x: size.width / 2, y: size.height / 2)
            ctx.scaleBy(x: k, y: k)
            for i in 0..<4 {
                var c = ctx
                c.rotate(by: .degrees(Double(i) * 90 + 20))
                var blade = Path()
                blade.move(to: .zero)
                blade.addCurve(to: CGPoint(x: 2, y: -13.5), control1: CGPoint(x: -9, y: -4), control2: CGPoint(x: -7.5, y: -13.5))
                blade.addCurve(to: .zero, control1: CGPoint(x: 8.5, y: -12), control2: CGPoint(x: 4, y: -5))
                c.fill(blade, with: .foreground)
            }
        }
    }
}

/// The two linked figures on the SYNC key.
struct SyncIcon: View {
    var body: some View {
        Canvas { ctx, size in
            for s: CGFloat in [-1, 1] {
                var c = ctx
                c.translateBy(x: size.width / 2, y: size.height / 2)
                c.scaleBy(x: s * size.height / 30, y: size.height / 30)
                let paint = GraphicsContext.Shading.linearGradient(Gradient(colors: [Color(224, 74, 70), Color(150, 92, 190)]), startPoint: CGPoint(x: 0, y: -14), endPoint: CGPoint(x: 0, y: 12))
                c.fill(circle(CGPoint(x: 9, y: -10.5), 4), with: paint)
                var body = Path()
                body.move(to: CGPoint(x: 9, y: -4)); body.addLine(to: CGPoint(x: 13, y: 7)); body.addLine(to: CGPoint(x: 22, y: 5)); body.addLine(to: CGPoint(x: 29, y: 12))
                c.stroke(body, with: paint, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
        }
    }
}

/// The seven pictures of the menu row.
struct MenuIcon: View {
    let tab: HeadUnit.Tab
    let on: Bool
    var text = ""                              // compass point or climate state
    var air: Int? = nil
    private static let metal = LinearGradient(colors: [Color(246, 249, 252), Color(168, 178, 188), Color(96, 106, 118)], startPoint: .top, endPoint: .bottom)

    var body: some View {
        ZStack {
            if on {
                Ellipse().fill(RadialGradient(colors: [Color(58, 132, 255).opacity(0.95), Color(30, 84, 230).opacity(0.5), .clear], center: .center, startRadius: 2, endRadius: 46)).frame(width: 104, height: 78)
            }
            picture.foregroundStyle(Self.metal).shadow(color: on ? Color(80, 160, 255) : .black.opacity(0.7), radius: on ? 5 : 2, y: on ? 0 : 2)
        }
    }

    @ViewBuilder private var picture: some View {
        switch tab {
        case .radio: antenna
        case .player:
            ZStack {
                ZStack {
                    Circle().fill(AngularGradient(colors: [Color(210, 224, 214), Color(130, 150, 150), Color(228, 230, 220), Color(120, 134, 150), Color(200, 220, 206), Color(210, 224, 214)], center: .center))
                    Circle().fill(Color(20, 26, 36)).frame(width: 11)
                }
                .frame(width: 37).offset(x: -13, y: -7)
                RoundedRectangle(cornerRadius: 4).fill(Self.metal).frame(width: 27, height: 42)
                    .overlay(alignment: .top) { Rectangle().fill(Color(18, 26, 38)).frame(width: 19, height: 17).padding(.top, 4) }
                    .overlay(alignment: .bottom) { Circle().strokeBorder(Color(60, 70, 82), lineWidth: 2.5).frame(width: 14).padding(.bottom, 3) }
                    .rotationEffect(.degrees(7)).offset(x: 13, y: 5)
            }
        case .controls:
            ZStack {
                ForEach(0..<3) { i in
                    RoundedRectangle(cornerRadius: 5).fill(LinearGradient(colors: [Color(122, 134, 148), Color(34, 42, 54)], startPoint: .top, endPoint: .bottom)).strokeBorder(Color(150, 162, 176), lineWidth: 1.2)
                        .frame(width: 47, height: 34).offset(x: 14 - CGFloat(i) * 11, y: -8 + CGFloat(i) * 6)
                }
                SeatIcon(vented: false).foregroundStyle(.white).frame(width: 26, height: 24).offset(x: -8, y: 5)
            }
        case .climate:
            ZStack {
                Circle().trim(from: 0.12, to: 0.88).stroke(Self.metal, style: StrokeStyle(lineWidth: 7, dash: [9, 2.5])).rotationEffect(.degrees(90)).frame(width: 45)
                Circle().fill(LinearGradient(colors: [Color(74, 84, 96), Color(20, 26, 34)], startPoint: .top, endPoint: .bottom)).frame(width: 37)
                if let air { AirIcon(way: air).foregroundStyle(.white).frame(width: 30, height: 26) } else { Text(text).face(text.count > 1 ? 18 : 24, true).foregroundStyle(.white).fixedSize() }
            }
        case .nav:
            ZStack {
                Circle().fill(Self.metal).frame(width: 50)
                Circle().fill(RadialGradient(colors: [Color(70, 80, 92), Color(14, 18, 24)], center: .center, startRadius: 2, endRadius: 22)).frame(width: 40)
                Image(systemName: "arrowtriangle.up.fill").font(.system(size: 12)).foregroundStyle(Touch.red).offset(y: -15)
                Text(text).face(text.count > 1 ? 18 : 23, true).foregroundStyle(.white).offset(y: 3)
            }
        case .phone:
            ZStack {
                RoundedRectangle(cornerRadius: 5).fill(Self.metal).frame(width: 25, height: 46)
                Rectangle().fill(Self.metal).frame(width: 5, height: 12).offset(x: -10, y: -26)
                RoundedRectangle(cornerRadius: 2).fill(LinearGradient(colors: [Color(80, 100, 124), Color(16, 24, 36)], startPoint: .top, endPoint: .bottom)).frame(width: 18, height: 15).offset(y: -10)
                VStack(spacing: 2.6) { ForEach(0..<4) { _ in HStack(spacing: 2.6) { ForEach(0..<3) { _ in Rectangle().fill(Color(40, 50, 62)).frame(width: 4, height: 2.8) } } } }.offset(y: 11)
            }
            .rotationEffect(.degrees(4))
        case .settings: WrenchShape().frame(width: 62, height: 50)
        }
    }
    private var antenna: some View {
        ZStack {
            ForEach(1..<4) { i in
                ForEach([0.0, 180], id: \.self) { a in
                    Circle().trim(from: 0.40, to: 0.60).stroke(style: StrokeStyle(lineWidth: 3.6, lineCap: .round)).frame(width: CGFloat(i) * 17 + 5).rotationEffect(.degrees(a)).opacity(1.08 - Double(i) * 0.24)
                }
            }
            .offset(y: -7)
            Circle().frame(width: 12).offset(y: -7)
            Rectangle().frame(width: 4.5, height: 28).offset(y: 12)
        }
    }
}

/// Where the air goes: 0 face, 1 face and feet, 2 feet, 3 feet and windscreen.
struct AirIcon: View {
    let way: Int
    var body: some View {
        Canvas { ctx, size in
            let k = min(size.width / 56, size.height / 50)
            ctx.translateBy(x: size.width / 2 - 28 * k, y: size.height / 2 - 25 * k)
            ctx.scaleBy(x: k, y: k)
            // Somebody leaning back, legs to the left.
            ctx.fill(circle(CGPoint(x: 46, y: 9), 5.2), with: .foreground)
            var body = Path()
            body.move(to: CGPoint(x: 46, y: 19)); body.addLine(to: CGPoint(x: 40, y: 35)); body.addLine(to: CGPoint(x: 26, y: 32)); body.addLine(to: CGPoint(x: 16, y: 44))
            ctx.stroke(body, with: .foreground, style: StrokeStyle(lineWidth: 6.5, lineCap: .round, lineJoin: .round))
            func arrow(_ from: CGPoint, _ to: CGPoint) {
                let a = atan2(to.y - from.y, to.x - from.x)
                var p = Path()
                p.move(to: from); p.addLine(to: CGPoint(x: to.x - cos(a) * 5, y: to.y - sin(a) * 5))
                ctx.stroke(p, with: .foreground, style: StrokeStyle(lineWidth: 3.4))
                var h = Path()
                h.addLines([to, CGPoint(x: to.x - cos(a - 0.6) * 9, y: to.y - sin(a - 0.6) * 9), CGPoint(x: to.x - cos(a + 0.6) * 9, y: to.y - sin(a + 0.6) * 9)])
                h.closeSubpath()
                ctx.fill(h, with: .foreground)
            }
            if way < 2 { arrow(CGPoint(x: 18, y: 17), CGPoint(x: 36, y: 17)) }
            if way > 0 { arrow(CGPoint(x: 6, y: 25), CGPoint(x: 6, y: 43)) }
            if way == 3 {
                var glass = Path()
                glass.move(to: CGPoint(x: 5, y: 17)); glass.addLine(to: CGPoint(x: 10, y: 3)); glass.addQuadCurve(to: CGPoint(x: 32, y: 3), control: CGPoint(x: 21, y: 0)); glass.addLine(to: CGPoint(x: 37, y: 17))
                glass.addQuadCurve(to: CGPoint(x: 5, y: 17), control: CGPoint(x: 21, y: 13))
                ctx.stroke(glass, with: .foreground, style: StrokeStyle(lineWidth: 2.8, lineJoin: .round))
                for x in [15.0, 21, 27] {
                    var w = Path()
                    w.move(to: CGPoint(x: x, y: 21)); w.addCurve(to: CGPoint(x: x, y: 5), control1: CGPoint(x: x - 5, y: 15), control2: CGPoint(x: x + 5, y: 11))
                    ctx.stroke(w, with: .foreground, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                }
            }
        }
    }
}

/// Double-ended spanner lying from top left to bottom right.
struct WrenchShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path(roundedRect: CGRect(x: -20, y: -4.6, width: 40, height: 9.2), cornerRadius: 2)
        for s: CGFloat in [-1, 1] {
            let head = Path(ellipseIn: CGRect(x: s * 25 - 10.5, y: -10.5, width: 21, height: 21))
            var gap = Path(); gap.addRect(CGRect(x: s > 0 ? 24 : -41, y: -4.6, width: 17, height: 9.2))
            p = p.union(head.subtracting(gap.applying(CGAffineTransform(translationX: -s * 25, y: 0).concatenating(CGAffineTransform(rotationAngle: 0.35)).concatenating(CGAffineTransform(translationX: s * 25, y: 0)))))
        }
        return p.applying(CGAffineTransform(rotationAngle: 0.68).concatenating(CGAffineTransform(translationX: r.midX, y: r.midY)))
    }
}
