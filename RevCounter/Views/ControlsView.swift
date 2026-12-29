import SwiftUI

// MARK: - Temperature gauge

/// Coolant gauge in the same style as the main instrument.
struct TempGauge: View {
    let car: CarModel
    @Environment(\.theme) private var theme

    var body: some View {
        let t = car.needleTemp
        ZStack {
            Face(model: car.model).equatable()
            Canvas { ctx, size in
                ctx.scaleBy(x: size.width / 200, y: size.height / 200)
                ctx.translateBy(x: 100, y: 108)
                let p = pointerPath(from: 6, to: 70, base: 4.2, tip: 1.7)
                var shadow = ctx
                shadow.translateBy(x: 3, y: 5)
                shadow.rotate(by: .degrees(-Self.angle(t)))
                shadow.addFilter(.blur(radius: 2.5))
                shadow.fill(p, with: .color(.black.opacity(0.6)))
                var n = ctx
                n.rotate(by: .degrees(-Self.angle(t)))
                n.fill(p, with: .linearGradient(Gradient(colors: theme.needle),
                                                startPoint: CGPoint(x: 0, y: -4), endPoint: CGPoint(x: 0, y: 4)))
                ctx.fill(circle(.zero, 17), with: .linearGradient(Gradient(colors: [Color(52, 47, 45), Color(22, 20, 20)]),
                         startPoint: CGPoint(x: -10, y: -14), endPoint: CGPoint(x: 10, y: 14)))
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Engine temperature")
        .accessibilityValue("\(Int(t)) degrees Celsius")
    }

    /// °C → angle; below 40 the needle rests just under the first mark.
    static func angle(_ t: Double) -> Double {
        Engine.interpolate(t, [(15, 214), (40, 196), (80, 90), (120, -16), (128, -24)])
    }

    private struct Face: View, Equatable {
        let model: CarSpec.Model
        var body: some View {
            let theme = Theme.theme(model)
            Canvas { ctx, size in
                ctx.scaleBy(x: size.width / 200, y: size.height / 200)
                let c = CGPoint(x: 100, y: 100), pivot = CGPoint(x: 100, y: 108)
                ctx.fill(circle(c, 99), with: .color(Color(8, 6, 5)))
                ctx.stroke(circle(c, 96), with: .conicGradient(Gradient(colors: theme.gaugeRim), center: c, angle: .zero), lineWidth: 3.6)
                ctx.fill(circle(c, 93), with: .linearGradient(Gradient(colors: theme.gaugeFace),
                                                             startPoint: CGPoint(x: 30, y: 30), endPoint: CGPoint(x: 160, y: 180)))
                ctx.drawLayer { l in
                    l.clip(to: circle(c, 93))
                    l.addFilter(.blur(radius: 5))
                    l.stroke(circle(CGPoint(x: 100, y: 104), 97), with: .color(.black.opacity(0.8)), lineWidth: 12)
                }
                func at(_ t: Double, _ r: CGFloat) -> CGPoint {
                    let a = TempGauge.angle(t) * .pi / 180
                    return CGPoint(x: pivot.x + cos(a) * r, y: pivot.y - sin(a) * r)
                }
                var red = Path()
                red.addArc(center: pivot, radius: 77, startAngle: .degrees(-TempGauge.angle(108)),
                           endAngle: .degrees(-TempGauge.angle(120)), clockwise: false)
                ctx.stroke(red, with: .color(.redZone), lineWidth: 10)
                for t in stride(from: 40.0, through: 120, by: 20) {
                    let major = Int(t) % 40 == 0
                    var l = Path(); l.move(to: at(t, major ? 68 : 73)); l.addLine(to: at(t, 82))
                    ctx.stroke(l, with: .color(theme.print), lineWidth: major ? 5 : 3)
                }
                ctx.fill(slimPath("40", fitting: Dial.box(38, 100, 58, 118), by: 0.4), with: .color(theme.print))
                ctx.fill(slimPath("80", fitting: Dial.box(90, 44, 110, 62), by: 0.4), with: .color(theme.print))
                ctx.fill(slimPath("120", fitting: Dial.box(133, 100, 161, 118), by: 0.4), with: .color(theme.print))
                ctx.fill(dinPath("°C", fitting: Dial.box(92, 142, 109, 155), font: "DINAlternate-Bold"), with: .color(theme.print))
            }
        }
    }
}

// MARK: - Start / stop

struct StartStopButton: View {
    let car: CarModel

    var body: some View {
        Button(action: car.pressStartStop) { EmptyView() }
            .buttonStyle(Style(state: car.engineState, tint: car.model == .classicV8 ? 1 : 0.12))
            .accessibilityLabel(car.engineState == .off ? "Start engine" : "Stop engine")
    }

    private struct Style: ButtonStyle {
        let state: Engine.State
        let tint: Double                       // warmth of the metal and plastic
        func makeBody(configuration: Configuration) -> some View {
            let lamp = state == .running ? Color(255, 92, 50) : state == .cranking ? Color.needleBright : Color(96, 84, 74)
            GeometryReader { g in
                let d = g.size.width
                ZStack {
                    Circle().fill(AngularGradient(colors: [Color(150, 145, 134), Color(228, 222, 206), Color(120, 114, 104),
                                                           Color(214, 206, 190), Color(134, 128, 118), Color(150, 145, 134)], center: .center))
                        .saturation(tint)
                        .shadow(color: .black.opacity(0.7), radius: 6, y: 4)
                    Circle().inset(by: d * 0.045).fill(.black)
                    Circle().inset(by: d * 0.065)
                        .fill(LinearGradient(colors: configuration.isPressed ? [Color(22, 19, 18), Color(40, 35, 32)]
                                                                             : [Color(58, 50, 46), Color(24, 21, 20)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .saturation(tint)
                    VStack(spacing: d * 0.035) {
                        Capsule().fill(lamp).frame(width: d * 0.24, height: d * 0.045)
                            .shadow(color: state == .off ? .clear : lamp, radius: 5)
                        Text("START").font(.custom("DINAlternate-Bold", size: d * 0.17))
                        Text("STOP").font(.custom("DINAlternate-Bold", size: d * 0.17))
                    }
                    .foregroundStyle(Color.print)
                    .scaleEffect(configuration.isPressed ? 0.96 : 1)
                }
            }
            .contentShape(Circle())
        }
    }
}

// MARK: - N / D selector

struct GearSelector: View {
    let car: CarModel
    @Environment(\.theme) private var theme

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            HStack(spacing: w * 0.12) {
                VStack(spacing: 0) {
                    letter("N", active: !car.inDrive, size: h * 0.22) { car.select(.neutral) }
                    letter("D", active: car.inDrive, size: h * 0.22) { car.select(.drive) }
                }
                ZStack {
                    Capsule().fill(LinearGradient(colors: [.black, Color(28, 24, 22)], startPoint: .top, endPoint: .bottom))
                        .strokeBorder(Color(78, 68, 60), lineWidth: 1.2)
                        .frame(width: w * 0.20)
                    // Turned metal lever knob
                    Circle()
                        .fill(AngularGradient(colors: [Color(140, 134, 122), Color(236, 228, 208), Color(120, 114, 104),
                                                       Color(222, 214, 196), Color(140, 134, 122)], center: .center))
                        .overlay(Circle().strokeBorder(.black.opacity(0.35), lineWidth: 1))
                        .frame(width: w * 0.46)
                        .saturation(theme.metalPedals ? 0.12 : 1)
                        .shadow(color: .black.opacity(0.8), radius: 4, x: 2, y: 4)
                        .offset(y: car.inDrive ? h * 0.27 : -h * 0.27)
                        .animation(.spring(duration: 0.22, bounce: 0.18), value: car.inDrive)
                }
                .frame(width: w * 0.46)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                    if v.location.y > h * 0.58 { car.select(.drive) } else if v.location.y < h * 0.42 { car.select(.neutral) }
                })
            }
            .frame(width: w, height: h)
        }
    }

    private func letter(_ s: String, active: Bool, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(s)
                .font(.custom("DINAlternate-Bold", size: size))
                .foregroundStyle(active ? theme.accent : theme.print.opacity(0.45))
                .shadow(color: active ? theme.accent.opacity(0.5) : .clear, radius: 5)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(s == "N" ? "Neutral" : "Drive")
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

// MARK: - Pedals

/// Fully analog pedal: the higher the finger, the further it is pressed.
struct PedalView: View {
    enum Kind { case brake, throttle }
    let kind: Kind
    let car: CarModel
    @Environment(\.theme) private var theme

    var body: some View {
        let value = kind == .throttle ? car.throttle : car.brake
        let tint = kind == .throttle ? (theme.metalPedals ? Color(120, 172, 255) : .needleBright) : Color(226, 78, 48)
        HStack(spacing: 9) {
            if kind == .throttle { travel(value, tint) }
            ZStack {
                RoundedRectangle(cornerRadius: 16).fill(.black.opacity(0.55)).blur(radius: 8).offset(y: 6)
                PedalPlate(ribs: kind == .throttle ? 11 : 8, metal: theme.metalPedals).equatable()
                    .overlay(RoundedRectangle(cornerRadius: 16).fill(.black.opacity(0.38 * value)))
                    .rotation3DEffect(.degrees(26 * value), axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.6)
            }
            .overlay(alignment: .bottom) {
                Text(kind == .throttle ? "THROTTLE" : "BRAKE")
                    .font(.custom("DINAlternate-Bold", size: 12))
                    .foregroundStyle(theme.metalPedals ? Color.black.opacity(0.65) : Color.print.opacity(0.75))
                    .padding(.bottom, 9)
                    .accessibilityHidden(true)
            }
            if kind == .brake { travel(value, tint) }
        }
        .overlay {
            PedalTouch(label: kind == .throttle ? "Throttle" : "Brake") { v in
                if kind == .throttle { car.throttleInput = v } else { car.brakeInput = v }
            }
        }
        .frame(maxHeight: kind == .brake ? 190 : .infinity)
    }

    /// Slim scale showing exactly how far the pedal is down.
    private func travel(_ v: Double, _ tint: Color) -> some View {
        GeometryReader { g in
            ZStack(alignment: .bottom) {
                Capsule().fill(Color.black.opacity(0.7)).strokeBorder(Color(70, 61, 54), lineWidth: 1)
                Capsule().fill(tint).padding(1.5).frame(height: max(6, g.size.height * v)).opacity(v > 0.004 ? 1 : 0)
            }
        }
        .frame(width: 7)
    }
}

private struct PedalPlate: View, Equatable {
    let ribs: Int
    let metal: Bool
    var body: some View {
        Canvas { ctx, size in
            let plate = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 16)
            ctx.fill(plate, with: .linearGradient(Gradient(colors: metal
                ? [Color(176, 184, 188), Color(120, 128, 132), Color(148, 156, 160), Color(92, 99, 103)]
                : [Color(58, 52, 48), Color(34, 30, 28), Color(26, 23, 22)]),
                                                  startPoint: .zero, endPoint: CGPoint(x: size.width * 0.3, y: size.height)))
            ctx.stroke(Path(roundedRect: CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1), cornerRadius: 15),
                       with: .linearGradient(Gradient(colors: metal ? [Color(236, 242, 244), Color(96, 104, 108)] : [Color(176, 164, 146), Color(70, 62, 56)]),
                                             startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)), lineWidth: 2)
            // Moulded rubber ribs
            let top: CGFloat = 16, usable = size.height - top - 32, pitch = usable / CGFloat(ribs)
            for i in 0..<ribs {
                let r = CGRect(x: 15, y: top + CGFloat(i) * pitch, width: size.width - 30, height: pitch * 0.52)
                ctx.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: 2.5), cornerRadius: r.height / 2), with: .color(metal ? .white.opacity(0.35) : .black.opacity(0.65)))
                ctx.fill(Path(roundedRect: r, cornerRadius: r.height / 2), with: .linearGradient(
                    Gradient(colors: metal ? [Color(22, 24, 26), Color(48, 52, 55)] : [Color(78, 70, 65), Color(36, 32, 30)]),
                    startPoint: CGPoint(x: 0, y: r.minY), endPoint: CGPoint(x: 0, y: r.maxY)))
            }
        }
    }
}

/// UIKit touch handling, so both pedals work together and a pedal is always released
/// even when the system cancels the touch.
private struct PedalTouch: UIViewRepresentable {
    let label: String
    let changed: (Double) -> Void

    func makeUIView(context: Context) -> Pad {
        let v = Pad()
        v.isMultipleTouchEnabled = false
        v.backgroundColor = .clear
        v.isAccessibilityElement = true
        v.accessibilityLabel = label
        v.accessibilityTraits = [.adjustable, .allowsDirectInteraction]
        v.changed = changed
        return v
    }
    func updateUIView(_ v: Pad, context: Context) { v.changed = changed }

    final class Pad: UIView {
        var changed: ((Double) -> Void)?
        private var value = 0.0 { didSet { accessibilityValue = "\(Int(value * 100)) percent"; changed?(value) } }

        private func follow(_ touches: Set<UITouch>) {
            guard let t = touches.first, bounds.height > 0 else { return }
            let y = 1 - t.preciseLocation(in: self).y / bounds.height
            value = min(1, max(0, (y - 0.08) / 0.84))
        }
        override func touchesBegan(_ t: Set<UITouch>, with e: UIEvent?) { follow(t) }
        override func touchesMoved(_ t: Set<UITouch>, with e: UIEvent?) { follow(t) }
        override func touchesEnded(_ t: Set<UITouch>, with e: UIEvent?) { value = 0 }
        override func touchesCancelled(_ t: Set<UITouch>, with e: UIEvent?) { value = 0 }
        override func accessibilityIncrement() { value = min(1, value + 0.1) }
        override func accessibilityDecrement() { value = max(0, value - 0.1) }
    }
}
