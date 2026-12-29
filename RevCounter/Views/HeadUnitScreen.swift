import SwiftUI

/// Measures of the dashboard: x from its middle, y downwards, in the pixels it was measured in.
enum Dash {
    static let scale: CGFloat = 0.92           // points per unit in the close view
    static let left: CGFloat = -1320, top: CGFloat = 60, width: CGFloat = 2640, height: CGFloat = 1420
    static let screen = CGRect(x: -243, y: 473, width: 486, height: 364.5)
    static func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: (x - left) * scale, y: (y - top) * scale) }
}

private extension View {
    /// Puts something on the dashboard by its centre.
    func on(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> some View { frame(width: w * Dash.scale, height: h * Dash.scale).position(Dash.point(x, y)) }
}

/// Ghibli dashboard around its touchscreen, with a camera that looks at all of it, at the screen or at the climate panel.
struct HeadUnitScreen: View {
    let car: CarModel
    let unit: HeadUnit
    enum Look: Int, CaseIterable {
        case all, screen, climate
        var middle: CGFloat { [712, 680, 1192][rawValue] }
        var zoom: CGFloat { [0.40, 1, 1][rawValue] }
        var icon: String { ["arrow.up.left.and.arrow.down.right", "rectangle.inset.filled", "fan"][rawValue] }
        var name: String { ["Whole dashboard", "Screen", "Climate panel"][rawValue] }
    }
    @State private var look = Look.all

    var body: some View {
        GeometryReader { outer in
            let inset = max(outer.safeAreaInsets.leading, outer.safeAreaInsets.trailing)
            GeometryReader { g in
                // Drawn for a 402-point high phone; others see the same part of the dashboard.
                let k = look.zoom * g.size.height / 402, m = Dash.point(0, look.middle), w = Dash.width * Dash.scale, h = Dash.height * Dash.scale
                ZStack(alignment: .topLeading) {
                    Color.black.overlay(alignment: .topLeading) {      // far larger than the display, must not stretch it
                        dashboard
                            .frame(width: w, height: h)
                            .scaleEffect(k, anchor: .topLeading)
                            .offset(x: g.size.width / 2 - m.x * k, y: g.size.height / 2 - m.y * k)
                    }
                    CarPicker(car: car).frame(width: 150, height: 30).background { Capsule().fill(.black.opacity(0.55)) }.padding(.leading, max(12, inset - 6)).padding(.top, 8)
                    views.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing).padding(.trailing, max(8, inset - 14))
                }
                .frame(width: g.size.width, height: g.size.height, alignment: .topLeading)
                .clipped()
            }
            .ignoresSafeArea()
        }
        .background(.black)
        .environment(\.theme, .ghibliSQ4)
        .dynamicTypeSize(.large)
        .task {                                // take in the whole dashboard, then lean towards the screen
            try? await Task.sleep(for: .seconds(2))
            if look == .all { withAnimation(.easeInOut(duration: 1.1)) { look = .screen } }
        }
    }

    private var views: some View {
        VStack(spacing: 2) {
            ForEach(Look.allCases, id: \.self) { l in
                Button { car.feel(); move(l) } label: {
                    Image(systemName: l.icon).font(.system(size: 15, weight: .semibold)).foregroundStyle(l == look ? Color(120, 178, 255) : .white.opacity(0.75)).frame(width: 40, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel(l.name).accessibilityAddTraits(l == look ? .isSelected : [])
            }
        }
        .background { Capsule().fill(.black.opacity(0.55)) }
    }
    private func move(_ l: Look) { withAnimation(.spring(duration: 0.6, bounce: 0.08)) { look = l } }

    private var dashboard: some View {
        let night = unit.night
        return ZStack {
            Cabin().equatable().scaleEffect(2, anchor: .center).frame(width: Dash.width * Dash.scale / 2, height: Dash.height * Dash.scale / 2).position(x: Dash.width * Dash.scale / 2, y: Dash.height * Dash.scale / 2)
            Console().equatable().on(0, 770, 1140, 1420)
            Color.black.opacity(night ? 0.45 : 0).animation(.easeInOut(duration: 0.8), value: night)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 24).onEnded { v in
                    guard abs(v.translation.height) > abs(v.translation.width) else { return }
                    move(v.translation.height < 0 ? (look == .all ? .screen : .climate) : (look == .climate ? .screen : .all))
                })
                .onTapGesture { if look == .all { move(.screen) } }
            OvalClock(date: unit.time).on(0, 265, 102, 134).brightness(night ? -0.05 : 0)
            knobs.brightness(night ? -0.16 : 0)
            ClimatePanel(car: car, unit: unit)
            TouchScreen(unit: unit)
                .scaleEffect(Dash.screen.width * Dash.scale / Touch.size.width)
                .frame(width: Dash.screen.width * Dash.scale, height: Dash.screen.height * Dash.scale)
                .overlay { LinearGradient(stops: [.init(color: .white.opacity(night ? 0.015 : 0.05), location: 0), .init(color: .white.opacity(night ? 0.005 : 0.018), location: 0.42), .init(color: .clear, location: 0.43)], startPoint: .topLeading, endPoint: .bottomTrailing).allowsHitTesting(false) }
                .position(Dash.point(Dash.screen.midX, Dash.screen.midY))
        }
    }

    private var knobs: some View {
        ZStack {
            RotaryKnob(symbol: "power", name: "Volume and power", value: "\(unit.memory.volume)", turn: { n in car.feel(); unit.turnLeft(n) }, push: { car.feel(); unit.pushLeft() }).on(-308, 626, 84, 84)
            RotaryKnob(symbol: "circle", name: "Tune, scroll, enter and browse", value: "", turn: { n in car.feel(); unit.turnRight(n) }, push: { car.feel(); unit.pushRight() }).on(308, 626, 84, 84)
        }
    }
}


// MARK: - Knob

/// Chrome knob without end stops. Drag around it, or up and down on it; tap to push.
private struct RotaryKnob: View {
    let symbol: String, name: String, value: String
    let turn: (Int) -> Void, push: () -> Void
    @State private var angle = 0.0
    @State private var rest = 0.0              // turned, but not yet a full click
    @State private var last: CGPoint?
    @State private var round = false
    @State private var travelled: CGFloat = 0
    private static let click = 15.0

    var body: some View {
        GeometryReader { g in
            let c = CGPoint(x: g.size.width / 2, y: g.size.height / 2), r = g.size.width * 0.36
            ZStack {
                Circle().fill(.black.opacity(0.75)).frame(width: r * 2.28).offset(x: -1.5, y: -4).blur(radius: 2)
                Circle().fill(AngularGradient(colors: [Color(230, 234, 238), Color(70, 74, 80), Color(250, 252, 253), Color(52, 56, 62), Color(180, 186, 192), Color(40, 44, 50), Color(236, 240, 243), Color(96, 100, 106), Color(230, 234, 238)], center: .center)).frame(width: r * 2)
                Knurl(count: 44).stroke(.black.opacity(0.45), lineWidth: 0.8).frame(width: r * 2, height: r * 2).rotationEffect(.degrees(angle))
                Circle().fill(LinearGradient(colors: [Color(22, 24, 27), Color(66, 70, 75)], startPoint: .top, endPoint: .bottom)).frame(width: r * 1.5)
                Circle().fill(LinearGradient(colors: [Color(66, 69, 74), Color(34, 36, 40)], startPoint: .top, endPoint: .bottom)).frame(width: r * 1.4)
                // Growing bars around the face, as on the volume knob.
                ForEach(0..<9) { i in
                    Capsule().fill(Color(224, 230, 236)).frame(width: 1.3, height: 1.4 + CGFloat(i) * 0.34).offset(y: -r * 0.56).rotationEffect(.degrees(-130 + Double(i) * 32.5))
                }
                .rotationEffect(.degrees(angle))
                Image(systemName: symbol).font(.system(size: r * 0.42, weight: .bold)).foregroundStyle(Color(230, 236, 242))
            }
            .frame(width: g.size.width, height: g.size.height)
            .contentShape(Circle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                guard let l = last else {
                    last = v.startLocation
                    round = hypot(v.startLocation.x - c.x, v.startLocation.y - c.y) > r * 0.62
                    travelled = 0
                    return
                }
                let dx = v.location.x - l.x, dy = v.location.y - l.y
                last = v.location
                travelled = max(travelled, hypot(v.translation.width, v.translation.height))
                let x = v.location.x - c.x, y = v.location.y - c.y, far = max(r * 0.6, hypot(x, y))
                // Around the rim it follows the finger's angle; from the middle, right and up mean more.
                let d = round ? Double((x * dy - y * dx) / (far * far)) * 180 / .pi : Double(dx - dy) * 1.7
                angle += d
                rest += d
                let n = Int(rest / Self.click)
                if n != 0 && travelled > 5 { rest -= Double(n) * Self.click; turn(n) }
            }.onEnded { _ in
                if travelled < 5 { push() }
                (last, rest) = (nil, 0)
            })
        }
        .accessibilityElement().accessibilityLabel(name).accessibilityValue(value).accessibilityAddTraits(.isButton)
        .accessibilityAction { push() }
        .accessibilityAdjustableAction { turn($0 == .increment ? 1 : -1) }
    }
}

private struct Knurl: Shape {
    let count: Int
    func path(in r: CGRect) -> Path {
        var p = Path()
        for i in 0..<count {
            let a = Double(i) / Double(count) * 2 * .pi
            p.move(to: CGPoint(x: r.midX + cos(a) * r.width * 0.42, y: r.midY + sin(a) * r.width * 0.42))
            p.addLine(to: CGPoint(x: r.midX + cos(a) * r.width * 0.49, y: r.midY + sin(a) * r.width * 0.49))
        }
        return p
    }
}

// MARK: - Clock

/// Oval blue clock on top of the dashboard; runs with the unit's time.
private struct OvalClock: View {
    let date: Date
    var body: some View {
        let t = Calendar.current.dateComponents([.hour, .minute], from: date)
        Face(hour: t.hour!, minute: t.minute!).equatable()
            .accessibilityElement().accessibilityLabel("Clock").accessibilityValue(String(format: "%d:%02d", t.hour!, t.minute!))
    }
    private struct Face: View, Equatable {
        let hour: Int, minute: Int
        var body: some View {
            Canvas { ctx, s in
                let k = s.width / 102
                ctx.scaleBy(x: k, y: k)
                let c = CGPoint(x: 51, y: 67)
                // Pointed oval: wide in the middle, narrow at both ends.
                func oval(_ w: CGFloat, _ h: CGFloat) -> Path {
                    var p = Path()
                    p.move(to: CGPoint(x: c.x, y: c.y - h))
                    p.addCurve(to: CGPoint(x: c.x + w, y: c.y), control1: CGPoint(x: c.x + w * 0.62, y: c.y - h * 0.98), control2: CGPoint(x: c.x + w, y: c.y - h * 0.44))
                    p.addCurve(to: CGPoint(x: c.x, y: c.y + h), control1: CGPoint(x: c.x + w, y: c.y + h * 0.48), control2: CGPoint(x: c.x + w * 0.52, y: c.y + h * 0.98))
                    p.addCurve(to: CGPoint(x: c.x - w, y: c.y), control1: CGPoint(x: c.x - w * 0.52, y: c.y + h * 0.98), control2: CGPoint(x: c.x - w, y: c.y + h * 0.48))
                    p.addCurve(to: CGPoint(x: c.x, y: c.y - h), control1: CGPoint(x: c.x - w, y: c.y - h * 0.44), control2: CGPoint(x: c.x - w * 0.62, y: c.y - h * 0.98))
                    return p
                }
                ctx.fill(oval(50, 66), with: .linearGradient(Gradient(colors: [Color(236, 239, 241), Color(150, 156, 160), Color(214, 218, 220), Color(112, 117, 121)]), startPoint: CGPoint(x: 10, y: 0), endPoint: CGPoint(x: 92, y: 134)))
                ctx.fill(oval(41.5, 56), with: .color(Color(14, 16, 22)))
                ctx.fill(oval(40, 54.5), with: .linearGradient(Gradient(stops: [.init(color: Color(38, 42, 132), location: 0), .init(color: Color(28, 30, 104), location: 0.62), .init(color: Color(8, 9, 22), location: 0.64), .init(color: Color(5, 6, 14), location: 1)]), startPoint: CGPoint(x: 0, y: 12), endPoint: CGPoint(x: 0, y: 122)))
                func rim(_ a: Double, _ f: CGFloat) -> CGPoint { CGPoint(x: c.x + sin(a) * 38 * f, y: c.y - cos(a) * 51 * f) }
                for h in 0..<12 {
                    let a = Double(h) * .pi / 6
                    for d in h == 0 ? [-0.085, 0.085] : [0.0] {
                        let p = rim(a + d, 0.93), q = rim(a + d * 0.7, h % 3 == 0 ? 0.70 : 0.75), nx = cos(a) * 2.5, ny = sin(a) * 2.5
                        var m = Path(); m.addLines([CGPoint(x: p.x - nx, y: p.y - ny), CGPoint(x: p.x + nx, y: p.y + ny), CGPoint(x: q.x + nx * 0.3, y: q.y + ny * 0.3), CGPoint(x: q.x - nx * 0.3, y: q.y - ny * 0.3)]); m.closeSubpath()
                        ctx.fill(m, with: .color(Color(236, 240, 246)))
                    }
                }
                ctx.fill(trident(centre: CGPoint(x: 51, y: 96), height: 15), with: .color(Color(206, 212, 222)))
                let m = Double(minute) / 30 * .pi, h = (Double(hour % 12) + Double(minute) / 60) / 6 * .pi
                for (a, f, w) in [(h, 0.52, 3.0), (m, 0.80, 2.2)] {
                    var p = Path(); p.move(to: rim(a + .pi, 0.12)); p.addLine(to: rim(a, f))
                    ctx.stroke(p, with: .color(.white), style: StrokeStyle(lineWidth: w, lineCap: .round))
                }
                ctx.fill(circle(c, 3.4), with: .color(Color(222, 226, 232)))
                var shine = Path(); shine.addEllipse(in: CGRect(x: 14, y: 6, width: 70, height: 50))
                ctx.clip(to: oval(40, 54.5))
                ctx.fill(shine, with: .color(.white.opacity(0.07)))
            }
        }
    }
}

// MARK: - Climate panel

/// Everything one can press below the screen.
private struct ClimatePanel: View {
    let car: CarModel
    let unit: HeadUnit

    var body: some View {
        let c = unit.memory.climate
        ZStack {
            rocker("Driver", -268) { unit.temperature(.driver, $0) }
            rocker("Passenger", 268) { unit.temperature(.passenger, $0) }
            Button { car.feel(); unit.toggleHazard() } label: {
                ZStack {
                    HazardPlate().fill(LinearGradient(colors: [Color(240, 243, 245), Color(96, 102, 110), Color(220, 226, 230), Color(70, 76, 84)], startPoint: .top, endPoint: .bottom))
                    HazardPlate().inset(by: 4).fill(LinearGradient(colors: [Color(86, 89, 94), Color(48, 50, 54)], startPoint: .top, endPoint: .bottom))
                    let lamp = unit.hazardLit ? Color(255, 84, 66) : Color(206, 62, 56)
                    ZStack {
                        Triangle().stroke(lamp, style: StrokeStyle(lineWidth: 1.7, lineJoin: .round)).frame(width: 19, height: 16)
                        Triangle().stroke(lamp, style: StrokeStyle(lineWidth: 1.4, lineJoin: .round)).frame(width: 8.5, height: 7).offset(y: 1.7)
                    }
                    .shadow(color: unit.hazardLit ? Color(255, 60, 40) : .clear, radius: 6)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).on(0, 1075, 172, 42).accessibilityLabel("Hazard lights").accessibilityValue(unit.hazard ? "on" : "off")

            key(0, "Climate power", c.on, "power") { unit.pressClimatePower() }
            key(1, "A/C", c.on && c.ac, nil, "A/C") { unit.climate { $0.on = true; $0.ac.toggle(); $0.maxAC = false } }
            key(2, "Recirculation", c.on && c.recirculate, "car.side.air.circulate") { unit.climate { $0.on = true; $0.recirculate.toggle() } }
            key(3, "Fan slower", false, "minus") { unit.setFan(unit.fanSpeed - 1) }
            key(4, "Fan faster", false, "plus") { unit.setFan(unit.fanSpeed + 1) }
            key(5, "Auto", c.on && c.auto, nil, "AUTO") { unit.pressAuto() }
            key(6, "Front defrost", c.on && c.frontDefrost, "windshield.front.and.heat.waves") { unit.pressFrontDefrost() }
            key(7, "Rear defrost", c.rearDefrost, "windshield.rear.and.heat.waves") { unit.climate { $0.rearDefrost.toggle() } }
            FanIcon().foregroundStyle(Color(232, 238, 243)).on(0, 1113, 24, 24).allowsHitTesting(false)

            Button { car.feel(); unit.useCardSlot() } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 3).fill(LinearGradient(colors: [Color(30, 32, 36), Color(9, 10, 12)], startPoint: .top, endPoint: .bottom)).strokeBorder(Color(66, 70, 76), lineWidth: 1)
                    if unit.card { Rectangle().fill(Color(40, 98, 196)).frame(width: 46, height: 5).offset(y: 8) }
                    Text("SD").font(.system(size: 11, weight: .semibold)).foregroundStyle(Color(224, 230, 236))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).on(0, 1180, 284, 32).accessibilityLabel(unit.card ? "Remove SD card" : "Insert SD card")

            Button { car.feel(); unit.eject() } label: {
                ZStack {
                    Circle().fill(Color(22, 24, 28)); Circle().inset(by: 2.5).fill(LinearGradient(colors: [Color(244, 246, 247), Color(150, 156, 161)], startPoint: .top, endPoint: .bottom))
                    Image(systemName: "arrowtriangle.up.fill").font(.system(size: 8)).foregroundStyle(Color(30, 34, 40))
                }
                .padding(8).contentShape(Rectangle())
            }
            .buttonStyle(.plain).on(-232, 1221, 44, 44).accessibilityLabel("Eject disc")
            Button { car.feel(); unit.useDiscSlot() } label: {
                ZStack {
                    Capsule().fill(.black).frame(height: 9).overlay { Capsule().strokeBorder(Color(150, 154, 158).opacity(0.5), lineWidth: 0.7) }
                    if unit.disc { Capsule().fill(LinearGradient(colors: [Color(150, 190, 176), Color(224, 214, 236), Color(150, 176, 206)], startPoint: .leading, endPoint: .trailing)).frame(width: 150, height: 2.4) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
            }
            .buttonStyle(.plain).on(-16, 1221, 356, 40).accessibilityLabel(unit.disc ? "Eject disc from slot" : "Insert disc")
        }
    }

    private func key(_ i: Int, _ name: String, _ on: Bool, _ icon: String?, _ text: String? = nil, _ f: @escaping () -> Void) -> some View {
        Button { car.feel(); f() } label: {
            VStack(spacing: 0) {
                Group {
                    if let icon { Image(systemName: icon).font(.system(size: i == 3 || i == 4 ? 11 : 16, weight: .semibold)) }
                    if let text { Text(text).font(.system(size: 13, weight: .semibold)) }
                }
                .foregroundStyle(Color(232, 238, 243)).frame(maxHeight: .infinity)
                Rectangle().fill(LinearGradient(colors: [Color(98, 101, 106), Color(58, 60, 65)], startPoint: .top, endPoint: .bottom))
                    .overlay { Capsule().fill(on ? Color(255, 196, 96) : Color(222, 226, 230)).frame(width: 15, height: 2.6).shadow(color: on ? Color(255, 160, 40) : .clear, radius: 4) }
                    .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.28)).frame(height: 0.8) }
                    .frame(height: 28 * Dash.scale).padding(.horizontal, 0.7)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PanelKey()).on(-185.5 + CGFloat(i) * 53, 1130, 53, 62)
        .accessibilityLabel(name).accessibilityValue(on ? "on" : "off")
    }
    private struct PanelKey: ButtonStyle {
        func makeBody(configuration c: Configuration) -> some View { c.label.brightness(c.isPressed ? -0.12 : 0) }
    }

    /// Round chrome-rimmed key: upper half warmer, lower half cooler.
    private func rocker(_ name: String, _ x: CGFloat, _ change: @escaping (Int) -> Void) -> some View {
        ZStack {
            Circle().fill(.black.opacity(0.6)).offset(y: 3).blur(radius: 3)
            Circle().fill(AngularGradient(colors: [Color(240, 243, 245), Color(80, 84, 90), Color(252, 253, 254), Color(60, 64, 70), Color(196, 202, 208), Color(50, 54, 60), Color(240, 243, 245)], center: .center))
            Circle().inset(by: 5).fill(.black)
            VStack(spacing: 1.6) {
                ForEach([1, -1], id: \.self) { n in
                    Button { car.feel(); change(n) } label: {
                        Rectangle().fill(LinearGradient(colors: n > 0 ? [Color(104, 107, 112), Color(74, 77, 82)] : [Color(70, 73, 78), Color(52, 54, 59)], startPoint: .top, endPoint: .bottom))
                            .overlay { Image(systemName: n > 0 ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill").font(.system(size: 9)).foregroundStyle(Color(232, 238, 243)) }
                    }
                    .buttonStyle(PanelKey()).buttonRepeatBehavior(.enabled).accessibilityLabel("\(name) \(n > 0 ? "warmer" : "cooler")")
                }
            }
            .clipShape(Circle().inset(by: 6.5))
            Capsule().fill(LinearGradient(colors: [Color(240, 243, 245), Color(110, 116, 122)], startPoint: .top, endPoint: .bottom)).frame(width: 38, height: 7).allowsHitTesting(false)
        }
        .on(x, 1112, 108, 108)
    }
}

private struct Triangle: Shape {
    func path(in r: CGRect) -> Path { var p = Path(); p.addLines([CGPoint(x: r.midX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)]); p.closeSubpath(); return p }
}
private struct HazardPlate: InsettableShape {
    var inset: CGFloat = 0
    func inset(by a: CGFloat) -> HazardPlate { HazardPlate(inset: inset + a) }
    func path(in r: CGRect) -> Path {
        let r = r.insetBy(dx: inset * 2.2, dy: inset), k = r.height * 0.62
        var p = Path()
        p.addLines([CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX - k, y: r.maxY), CGPoint(x: r.minX + k, y: r.maxY)])
        p.closeSubpath()
        return p
    }
}

// MARK: - Painted parts

private let leatherLight = Color(66, 68, 72), leatherDark = Color(28, 29, 32)

/// Windscreen, dashboard leather and what lies around the console. Painted at half size.
private struct Cabin: View, Equatable {
    var body: some View {
        Canvas { ctx, s in
            ctx.scaleBy(x: s.width / Dash.width, y: s.height / Dash.height)
            ctx.translateBy(x: -Dash.left, y: -Dash.top)
            let all = CGRect(x: Dash.left, y: Dash.top, width: Dash.width, height: Dash.height)
            ctx.fill(Path(all), with: .linearGradient(Gradient(colors: [Color(150, 170, 186), Color(196, 206, 212)]), startPoint: CGPoint(x: 0, y: 60), endPoint: CGPoint(x: 0, y: 200)))
            var top = Path()
            top.move(to: CGPoint(x: -1320, y: 262)); top.addQuadCurve(to: CGPoint(x: 0, y: 188), control: CGPoint(x: -640, y: 186)); top.addQuadCurve(to: CGPoint(x: 1320, y: 262), control: CGPoint(x: 640, y: 186))
            top.addLine(to: CGPoint(x: 1320, y: 1480)); top.addLine(to: CGPoint(x: -1320, y: 1480)); top.closeSubpath()
            ctx.fill(top, with: .linearGradient(Gradient(stops: [.init(color: Color(84, 87, 91), location: 0), .init(color: Color(50, 52, 55), location: 0.12), .init(color: Color(30, 31, 34), location: 0.26), .init(color: Color(20, 21, 23), location: 1)]), startPoint: CGPoint(x: 0, y: 190), endPoint: CGPoint(x: 0, y: 1300)))
            for side: CGFloat in [-1, 1] {
                var c = ctx
                c.scaleBy(x: side, y: 1)
                // Padded leather to either side, coming forward.
                var pad = Path()
                pad.move(to: CGPoint(x: 330, y: 410))
                pad.addCurve(to: CGPoint(x: 560, y: 222), control1: CGPoint(x: 350, y: 300), control2: CGPoint(x: 420, y: 232))
                pad.addQuadCurve(to: CGPoint(x: 1320, y: 300), control: CGPoint(x: 960, y: 214))
                pad.addLine(to: CGPoint(x: 1320, y: 690))
                pad.addCurve(to: CGPoint(x: 640, y: 800), control1: CGPoint(x: 1040, y: 640), control2: CGPoint(x: 780, y: 680))
                pad.addCurve(to: CGPoint(x: 330, y: 1010), control1: CGPoint(x: 560, y: 880), control2: CGPoint(x: 460, y: 960))
                pad.closeSubpath()
                c.fill(pad, with: .linearGradient(Gradient(stops: [.init(color: Color(88, 91, 95), location: 0), .init(color: leatherLight, location: 0.18), .init(color: Color(42, 44, 47), location: 0.55), .init(color: leatherDark, location: 1)]), startPoint: CGPoint(x: 620, y: 215), endPoint: CGPoint(x: 700, y: 900)))
                var low = Path()
                low.move(to: CGPoint(x: 336, y: 1010)); low.addCurve(to: CGPoint(x: 640, y: 804), control1: CGPoint(x: 460, y: 960), control2: CGPoint(x: 560, y: 884))
                low.addCurve(to: CGPoint(x: 1320, y: 694), control1: CGPoint(x: 780, y: 684), control2: CGPoint(x: 1040, y: 644))
                low.addLine(to: CGPoint(x: 1320, y: 960)); low.addCurve(to: CGPoint(x: 520, y: 1000), control1: CGPoint(x: 1060, y: 960), control2: CGPoint(x: 700, y: 930)); low.addCurve(to: CGPoint(x: 336, y: 1300), control1: CGPoint(x: 400, y: 1050), control2: CGPoint(x: 400, y: 1230)); low.closeSubpath()
                c.fill(low, with: .linearGradient(Gradient(colors: [Color(58, 60, 64), Color(26, 27, 30)]), startPoint: CGPoint(x: 600, y: 760), endPoint: CGPoint(x: 660, y: 1040)))
                var crease = Path()
                crease.move(to: CGPoint(x: 1320, y: 692)); crease.addCurve(to: CGPoint(x: 640, y: 802), control1: CGPoint(x: 1040, y: 642), control2: CGPoint(x: 780, y: 682)); crease.addCurve(to: CGPoint(x: 336, y: 1010), control1: CGPoint(x: 560, y: 882), control2: CGPoint(x: 460, y: 960))
                c.stroke(crease, with: .color(.black.opacity(0.7)), lineWidth: 4)
                // Footwell
                var foot = Path()
                foot.move(to: CGPoint(x: 1320, y: 962)); foot.addCurve(to: CGPoint(x: 520, y: 1002), control1: CGPoint(x: 1060, y: 962), control2: CGPoint(x: 700, y: 932)); foot.addCurve(to: CGPoint(x: 336, y: 1302), control1: CGPoint(x: 400, y: 1052), control2: CGPoint(x: 400, y: 1232)); foot.addLine(to: CGPoint(x: 336, y: 1480)); foot.addLine(to: CGPoint(x: 1320, y: 1480)); foot.closeSubpath()
                c.fill(foot, with: .color(Color(7, 7, 9)))
                // Two rows of light stitching beside a piped seam.
                for d: CGFloat in [-6, 6] {
                    var seam = Path()
                    seam.move(to: CGPoint(x: 352 + d, y: 402)); seam.addCurve(to: CGPoint(x: 600, y: 238 + d), control1: CGPoint(x: 372 + d, y: 312), control2: CGPoint(x: 440, y: 250 + d)); seam.addQuadCurve(to: CGPoint(x: 1320, y: 316 + d), control: CGPoint(x: 960, y: 230 + d))
                    c.stroke(seam, with: .color(Color(196, 200, 204).opacity(0.85)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, dash: [8, 5]))
                }
            }
            var rng = SplitMix(seed: 21), light = Path(), dark = Path()
            for i in 0..<26_000 { let r = CGRect(x: Dash.left + rng.uniform() * Dash.width, y: 190 + rng.uniform() * 1290, width: 2.4, height: 1.8); if i % 2 == 0 { light.addEllipse(in: r) } else { dark.addEllipse(in: r) } }
            ctx.clip(to: top)
            ctx.fill(light, with: .color(.white.opacity(0.05)))
            ctx.fill(dark, with: .color(.black.opacity(0.22)))
            // Both ends sink into shadow.
            ctx.fill(Path(all), with: .linearGradient(Gradient(stops: [.init(color: .black.opacity(0.8), location: 0), .init(color: .clear, location: 0.3), .init(color: .clear, location: 0.7), .init(color: .black.opacity(0.8), location: 1)]), startPoint: CGPoint(x: Dash.left, y: 0), endPoint: CGPoint(x: -Dash.left, y: 0)))
        }
    }
}

/// Frame, vents, bezel, badge, gloss panel, slots and tunnel.
private struct Console: View, Equatable {
    private static let silver = Gradient(colors: [Color(214, 216, 216), Color(166, 168, 168), Color(226, 228, 228), Color(140, 142, 143)])

    var body: some View {
        Canvas { ctx, s in
            ctx.scaleBy(x: s.width / 1140, y: s.height / 1420)
            ctx.translateBy(x: 570, y: -60)
            var below = ctx; tunnel(&below)
            hood(ctx)
            frame(ctx)
            for side: CGFloat in [-1, 1] { var c = ctx; c.scaleBy(x: side, y: 1); vent(c) }
            bezel(ctx)
            badge(ctx)
            panel(ctx)
        }
    }

    private func poly(_ p: [(CGFloat, CGFloat)], close: Bool = true) -> Path { var q = Path(); q.addLines(p.map { CGPoint(x: $0.0, y: $0.1) }); if close { q.closeSubpath() }; return q }

    /// Leather visor over the clock.
    private func hood(_ ctx: GraphicsContext) {
        var shade = ctx; shade.addFilter(.blur(radius: 7))
        shade.fill(Path(ellipseIn: CGRect(x: -86, y: 262, width: 172, height: 84)), with: .color(.black.opacity(0.75)))
        var cup = Path(); cup.move(to: CGPoint(x: -66, y: 236)); cup.addQuadCurve(to: CGPoint(x: 0, y: 344), control: CGPoint(x: -64, y: 330)); cup.addQuadCurve(to: CGPoint(x: 66, y: 236), control: CGPoint(x: 64, y: 330)); cup.closeSubpath()
        ctx.fill(cup, with: .color(Color(14, 15, 17)))
        var arch = Path(); arch.move(to: CGPoint(x: -68, y: 254)); arch.addCurve(to: CGPoint(x: 68, y: 254), control1: CGPoint(x: -62, y: 158), control2: CGPoint(x: 62, y: 158))
        ctx.stroke(arch, with: .color(Color(20, 21, 23)), style: StrokeStyle(lineWidth: 35, lineCap: .round))
        ctx.stroke(arch, with: .linearGradient(Gradient(colors: [Color(98, 101, 106), Color(40, 42, 45)]), startPoint: CGPoint(x: 0, y: 165), endPoint: CGPoint(x: 0, y: 262)), style: StrokeStyle(lineWidth: 30, lineCap: .round))
        var gloss = ctx; gloss.addFilter(.blur(radius: 4))
        gloss.stroke(arch, with: .linearGradient(Gradient(colors: [.white.opacity(0.3), .clear]), startPoint: CGPoint(x: 0, y: 170), endPoint: CGPoint(x: 0, y: 235)), style: StrokeStyle(lineWidth: 8, lineCap: .round))
        var seam = Path(); seam.move(to: CGPoint(x: -80, y: 244)); seam.addCurve(to: CGPoint(x: 80, y: 244), control1: CGPoint(x: -72, y: 144), control2: CGPoint(x: 72, y: 144))
        ctx.stroke(seam, with: .color(Color(188, 192, 196).opacity(0.8)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, dash: [5, 4]))
    }

    private func frame(_ ctx: GraphicsContext) {
        var glow = ctx; glow.addFilter(.blur(radius: 12))
        let outer = poly([(-536, 474), (-368, 404), (0, 392), (368, 404), (536, 474), (538, 590), (500, 742), (352, 926), (262, 966), (0, 976), (-262, 966), (-352, 926), (-500, 742), (-538, 590)])
        glow.fill(outer, with: .color(.black.opacity(0.7)))
        ctx.fill(outer, with: .color(Color(13, 14, 16)))
        // Upper bar, thick in the middle.
        var bar = Path()
        bar.move(to: CGPoint(x: -524, y: 470)); bar.addQuadCurve(to: CGPoint(x: -350, y: 402), control: CGPoint(x: -440, y: 426)); bar.addQuadCurve(to: CGPoint(x: 350, y: 402), control: CGPoint(x: 0, y: 386)); bar.addQuadCurve(to: CGPoint(x: 524, y: 470), control: CGPoint(x: 440, y: 426))
        bar.addLine(to: CGPoint(x: 516, y: 482)); bar.addQuadCurve(to: CGPoint(x: 344, y: 424), control: CGPoint(x: 432, y: 444)); bar.addQuadCurve(to: CGPoint(x: -344, y: 424), control: CGPoint(x: 0, y: 410)); bar.addQuadCurve(to: CGPoint(x: -516, y: 482), control: CGPoint(x: -432, y: 444)); bar.closeSubpath()
        ctx.fill(bar, with: .linearGradient(Self.silver, startPoint: CGPoint(x: 0, y: 392), endPoint: CGPoint(x: 0, y: 480)))
        ctx.stroke(bar, with: .color(.white.opacity(0.35)), lineWidth: 1.2)
        // Sides and lower rim in one sweep.
        var rim = Path()
        rim.move(to: CGPoint(x: -528, y: 492)); rim.addCurve(to: CGPoint(x: -486, y: 744), control1: CGPoint(x: -530, y: 600), control2: CGPoint(x: -520, y: 690)); rim.addLine(to: CGPoint(x: -350, y: 912))
        rim.addQuadCurve(to: CGPoint(x: -258, y: 952), control: CGPoint(x: -322, y: 946)); rim.addQuadCurve(to: CGPoint(x: 258, y: 952), control: CGPoint(x: 0, y: 968)); rim.addQuadCurve(to: CGPoint(x: 350, y: 912), control: CGPoint(x: 322, y: 946))
        rim.addLine(to: CGPoint(x: 486, y: 744)); rim.addCurve(to: CGPoint(x: 528, y: 492), control1: CGPoint(x: 520, y: 690), control2: CGPoint(x: 530, y: 600))
        ctx.stroke(rim, with: .color(.black.opacity(0.6)), style: StrokeStyle(lineWidth: 21, lineCap: .round, lineJoin: .round))
        ctx.stroke(rim, with: .linearGradient(Self.silver, startPoint: CGPoint(x: -500, y: 480), endPoint: CGPoint(x: 420, y: 990)), style: StrokeStyle(lineWidth: 17, lineCap: .round, lineJoin: .round))
        ctx.stroke(rim, with: .color(.white.opacity(0.28)), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
    }

    private func vent(_ ctx: GraphicsContext) {
        let hole = poly([(362, 452), (492, 486), (500, 560), (478, 690), (362, 806)])
        ctx.fill(hole, with: .color(Color(6, 6, 8)))
        var c = ctx; c.clip(to: hole)
        for i in 0..<6 {
            let y = 486 + CGFloat(i) * 56
            c.fill(Path(CGRect(x: 360, y: y, width: 150, height: 5)), with: .linearGradient(Gradient(colors: [Color(196, 200, 204), Color(70, 74, 78)]), startPoint: CGPoint(x: 360, y: 0), endPoint: CGPoint(x: 505, y: 0)))
            c.fill(Path(CGRect(x: 360, y: y + 5, width: 150, height: 9)), with: .color(Color(28, 30, 33)))
        }
        for (x, top, low) in [(386.0, 452.0, 800.0), (432, 460, 750), (478, 474, 700)] as [(CGFloat, CGFloat, CGFloat)] {
            let r = CGRect(x: x - 5, y: top, width: 10, height: low - top)
            c.fill(Path(roundedRect: r, cornerRadius: 4), with: .linearGradient(Gradient(colors: [Color(92, 95, 99), Color(34, 36, 39), Color(18, 19, 21)]), startPoint: CGPoint(x: r.minX, y: 0), endPoint: CGPoint(x: r.maxX, y: 0)))
        }
        // Metal slider on the middle vane.
        let tab = Path(roundedRect: CGRect(x: 423, y: 552, width: 20, height: 86), cornerRadius: 3)
        ctx.fill(tab, with: .linearGradient(Gradient(colors: [Color(232, 232, 228), Color(150, 150, 146), Color(96, 97, 96)]), startPoint: CGPoint(x: 423, y: 0), endPoint: CGPoint(x: 443, y: 0)))
        ctx.stroke(tab, with: .color(.black.opacity(0.6)), lineWidth: 1.2)
        // Thumbwheel in the lower corner.
        var w = ctx; w.translateBy(x: 419, y: 789); w.rotate(by: .degrees(-49))
        w.fill(Path(roundedRect: CGRect(x: -40, y: -12, width: 80, height: 24), cornerRadius: 8), with: .color(.black))
        w.fill(Path(roundedRect: CGRect(x: -36, y: -8, width: 72, height: 16), cornerRadius: 5), with: .linearGradient(Gradient(colors: [Color(40, 42, 46), Color(98, 102, 107), Color(36, 38, 42)]), startPoint: CGPoint(x: -36, y: 0), endPoint: CGPoint(x: 36, y: 0)))
        for i in 0..<5 { w.fill(Path(CGRect(x: -30 + CGFloat(i) * 14, y: -6, width: 4 + CGFloat(i), height: 12)), with: .color(Color(214, 218, 222).opacity(0.75))) }
    }

    private func bezel(_ ctx: GraphicsContext) {
        var plate = Path()
        plate.move(to: CGPoint(x: -344, y: 432)); plate.addLine(to: CGPoint(x: 344, y: 432)); plate.addQuadCurve(to: CGPoint(x: 351, y: 440), control: CGPoint(x: 351, y: 432)); plate.addLine(to: CGPoint(x: 354, y: 812))
        plate.addQuadCurve(to: CGPoint(x: 340, y: 846), control: CGPoint(x: 354, y: 832)); plate.addLine(to: CGPoint(x: 290, y: 894)); plate.addQuadCurve(to: CGPoint(x: 256, y: 908), control: CGPoint(x: 276, y: 908)); plate.addQuadCurve(to: CGPoint(x: -256, y: 908), control: CGPoint(x: 0, y: 920))
        plate.addQuadCurve(to: CGPoint(x: -290, y: 894), control: CGPoint(x: -276, y: 908)); plate.addLine(to: CGPoint(x: -340, y: 846)); plate.addQuadCurve(to: CGPoint(x: -354, y: 812), control: CGPoint(x: -354, y: 832)); plate.addLine(to: CGPoint(x: -351, y: 440)); plate.addQuadCurve(to: CGPoint(x: -344, y: 432), control: CGPoint(x: -351, y: 432)); plate.closeSubpath()
        var shade = ctx; shade.addFilter(.blur(radius: 8)); shade.fill(plate, with: .color(.black.opacity(0.9)))
        ctx.fill(plate, with: .linearGradient(Gradient(stops: [.init(color: Color(54, 56, 59), location: 0), .init(color: Color(72, 74, 78), location: 0.3), .init(color: Color(66, 68, 72), location: 0.7), .init(color: Color(90, 93, 98), location: 1)]), startPoint: CGPoint(x: 0, y: 432), endPoint: CGPoint(x: 0, y: 912)))
        ctx.stroke(plate, with: .linearGradient(Gradient(colors: [Color(30, 31, 33), Color(150, 153, 158)]), startPoint: CGPoint(x: 0, y: 432), endPoint: CGPoint(x: 0, y: 912)), lineWidth: 1.6)
        // Satin paint is slightly speckled.
        var rng = SplitMix(seed: 5), light = Path(), dark = Path(), c = ctx
        c.clip(to: plate)
        for i in 0..<16_000 { let r = CGRect(x: -354 + rng.uniform() * 708, y: 432 + rng.uniform() * 482, width: 1.3, height: 1.3); if i % 2 == 0 { light.addRect(r) } else { dark.addRect(r) } }
        c.fill(light, with: .color(.white.opacity(0.07))); c.fill(dark, with: .color(.black.opacity(0.12)))
        // Recess with a bright chamfer on top.
        let r = Dash.screen.insetBy(dx: -9, dy: -12)
        ctx.fill(Path(roundedRect: r, cornerRadius: 3), with: .color(Color(12, 13, 15)))
        ctx.fill(poly([(r.minX, r.minY), (r.maxX, r.minY), (r.maxX - 9, r.minY + 9), (r.minX + 5, r.minY + 9)]), with: .linearGradient(Gradient(colors: [Color(190, 193, 197), Color(98, 101, 106)]), startPoint: CGPoint(x: 0, y: r.minY), endPoint: CGPoint(x: 0, y: r.minY + 9)))
        ctx.stroke(Path(roundedRect: r, cornerRadius: 3), with: .color(Color(44, 46, 50)), lineWidth: 1.4)
        ctx.stroke(poly([(r.minX, r.maxY), (r.maxX, r.maxY), (r.maxX, r.minY)], close: false), with: .color(Color(132, 135, 140).opacity(0.8)), lineWidth: 1.6)
    }

    /// The model name in joined, slanted chrome letters.
    private func badge(_ ctx: GraphicsContext) {
        var p = Path()
        func line(_ q: [(CGFloat, CGFloat)]) { p.addPath(poly(q, close: false)) }
        line([(368, 114), (206, 114), (168, 134), (126, 226), (136, 238), (292, 238), (324, 172), (258, 172)])      // G
        line([(292, 238), (388, 238), (446, 116)]); line([(420, 172), (488, 172), (458, 238), (536, 238)])          // h
        line([(536, 238), (572, 160)]); line([(536, 238), (628, 238)])                                               // i
        line([(690, 110), (628, 238), (712, 238), (742, 168), (664, 168)])                                           // b
        line([(712, 238), (786, 238), (846, 106)]); line([(786, 238), (872, 238), (904, 160)]); line([(872, 238), (900, 238)])
        var dots = Path(); dots.addPath(poly([(584, 134), (590, 120)], close: false)); dots.addPath(poly([(914, 134), (920, 120)], close: false))
        p.addPath(dots)
        let t = CGAffineTransform(a: 0.2, b: 0, c: 0, d: 0.2, tx: -104, ty: 842), q = p.applying(t)
        let pen = StrokeStyle(lineWidth: 6.6, lineCap: .round, lineJoin: .round)
        ctx.stroke(q.applying(CGAffineTransform(translationX: 0.5, y: -1.7)), with: .color(Color(8, 9, 12)), style: pen)
        ctx.stroke(q.applying(CGAffineTransform(translationX: 0.6, y: 1)), with: .color(Color(236, 239, 243)), style: pen)
        ctx.stroke(q, with: .linearGradient(Gradient(stops: [.init(color: Color(54, 58, 84), location: 0), .init(color: Color(96, 104, 156), location: 0.4), .init(color: Color(196, 206, 236), location: 0.75), .init(color: Color(118, 126, 176), location: 1)]), startPoint: CGPoint(x: 0, y: 862), endPoint: CGPoint(x: 0, y: 892)), style: StrokeStyle(lineWidth: 4.8, lineCap: .round, lineJoin: .round))
    }

    private func panel(_ ctx: GraphicsContext) {
        // Satin strip, gloss black panel, then brushed metal with the disc slot.
        let strip = poly([(-346, 976), (346, 976), (338, 1010), (-338, 1010)])
        ctx.fill(strip, with: .linearGradient(Gradient(colors: [Color(30, 32, 35), Color(76, 79, 84)]), startPoint: CGPoint(x: 0, y: 976), endPoint: CGPoint(x: 0, y: 1010)))
        let gloss = CGRect(x: -336, y: 1010, width: 672, height: 190)
        ctx.fill(Path(gloss), with: .linearGradient(Gradient(stops: [.init(color: Color(64, 67, 72), location: 0), .init(color: Color(28, 30, 33), location: 0.1), .init(color: Color(12, 13, 15), location: 0.5), .init(color: Color(6, 7, 8), location: 1)]), startPoint: CGPoint(x: 0, y: 1010), endPoint: CGPoint(x: 0, y: 1200)))
        var shine = ctx; shine.clip(to: Path(gloss)); shine.addFilter(.blur(radius: 9))
        shine.fill(poly([(-336, 1010), (-150, 1010), (-250, 1060), (-336, 1070)]), with: .color(.white.opacity(0.14)))
        shine.fill(poly([(150, 1010), (336, 1010), (336, 1052), (240, 1036)]), with: .color(.white.opacity(0.10)))
        ctx.fill(Path(CGRect(x: -336, y: 1008.5, width: 672, height: 2)), with: .color(Color(150, 154, 158).opacity(0.7)))
        let metal = poly([(-336, 1200), (336, 1200), (330, 1278), (318, 1288), (-318, 1288), (-330, 1278)])
        ctx.fill(metal, with: .linearGradient(Gradient(colors: [Color(74, 77, 81), Color(128, 131, 134), Color(98, 101, 104)]), startPoint: CGPoint(x: 0, y: 1200), endPoint: CGPoint(x: 0, y: 1288)))
        ctx.fill(Path(CGRect(x: -336, y: 1199, width: 672, height: 1.6)), with: .color(Color(190, 194, 198).opacity(0.6)))
    }

    /// Carbon fibre with the gear lever, seen from above.
    private func tunnel(_ ctx: inout GraphicsContext) {
        ctx.fill(poly([(-345, 976), (345, 976), (338, 1290), (380, 1480), (-380, 1480), (-338, 1290)]), with: .color(Color(24, 25, 27)))
        let carbon = poly([(-322, 1292), (322, 1292), (352, 1480), (-352, 1480)])
        ctx.fill(carbon, with: .color(Color(20, 21, 23)))
        var c = ctx; c.clip(to: carbon)
        // Fine twill: short strands, every row shifted by one.
        var bright = Path(), dull = Path()
        for r in 0..<56 {
            let y = 1290 + CGFloat(r) * 3.4
            for k in 0..<96 {
                let x = -364 + CGFloat(k) * 7.6 + CGFloat(r % 4) * 1.9
                bright.addRect(CGRect(x: x, y: y, width: 3.5, height: 3.1)); dull.addRect(CGRect(x: x + 3.8, y: y, width: 3.5, height: 3.1))
            }
        }
        c.fill(dull, with: .color(Color(27, 28, 31)))
        c.fill(bright, with: .linearGradient(Gradient(stops: [.init(color: Color(52, 54, 59), location: 0), .init(color: Color(84, 87, 93), location: 0.35), .init(color: Color(44, 46, 50), location: 1)]), startPoint: CGPoint(x: -260, y: 1290), endPoint: CGPoint(x: 280, y: 1480)))
        ctx.stroke(poly([(-322, 1292), (322, 1292)], close: false), with: .color(Color(170, 174, 178)), lineWidth: 4)
        ctx.translateBy(x: -72, y: 0)          // the lever stands closer to the driver
        var shade = ctx; shade.addFilter(.blur(radius: 12))
        let lever = Path(roundedRect: CGRect(x: -88, y: 1302, width: 176, height: 230), cornerRadius: 74)
        shade.fill(lever, with: .color(.black.opacity(0.9)))
        ctx.fill(lever, with: .linearGradient(Gradient(colors: [Color(92, 95, 100), Color(30, 31, 34)]), startPoint: CGPoint(x: 0, y: 1302), endPoint: CGPoint(x: 0, y: 1420)))
        let face = Path(roundedRect: CGRect(x: -62, y: 1330, width: 124, height: 220), cornerRadius: 50)
        ctx.fill(face, with: .color(Color(8, 9, 11)))
        ctx.stroke(face, with: .linearGradient(Self.silver, startPoint: CGPoint(x: -60, y: 1330), endPoint: CGPoint(x: 60, y: 1480)), lineWidth: 5)
        for (i, s) in ["P", "R", "N", "D"].enumerated() {
            ctx.draw(Text(s).font(.system(size: 24, weight: .bold)).foregroundStyle(i == 0 ? Color.white : Color(96, 102, 110)), at: CGPoint(x: 16, y: 1364 + CGFloat(i) * 28))
        }
        ctx.draw(Text("M").font(.system(size: 21, weight: .bold)).foregroundStyle(Color(96, 102, 110)), at: CGPoint(x: -22, y: 1448))
    }
}
