import SwiftUI

struct DashboardView: View {
    let car: CarModel

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let gauge = min(w - 16, h * 0.475, 520)
            let row = min(116, h * 0.145)
            VStack(spacing: 0) {
                SpeedReadout(car: car)
                    .overlay(alignment: .leading) {
                        CarPicker(car: car).frame(width: max(80, (min(w, 520) - 190) / 2)).offset(x: -max(80, (min(w, 520) - 190) / 2) - 2)
                    }
                    .frame(height: min(62, h * 0.08))
                    .padding(.top, 6)
                Spacer(minLength: 6)
                Gauge(car: car).frame(width: gauge, height: gauge)
                Spacer(minLength: 6)
                HStack(spacing: 0) {
                    TempGauge(car: car).frame(width: row, height: row).frame(maxWidth: .infinity)
                    StartStopButton(car: car).frame(width: row * 0.88, height: row * 0.88)
                    GearSelector(car: car).frame(width: row * 0.62, height: row).frame(maxWidth: .infinity)
                }
                .frame(maxWidth: 520)
                StatusLine(car: car).frame(height: 30)
                HStack(alignment: .bottom, spacing: 22) {
                    PedalView(kind: .brake, car: car)
                    PedalView(kind: .throttle, car: car).frame(width: min(w, 520) * 0.36)
                }
                .frame(maxWidth: 480)
                .frame(height: max(140, min(230, h - gauge - row - 62 - 30 - 40)))
                .padding(.horizontal, 22)
            }
            .frame(width: w, height: h)
        }
        .background { DashBackground(model: car.model).equatable().ignoresSafeArea() }
        .environment(\.theme, .theme(car.model))
        .dynamicTypeSize(.large)
    }
}

/// Isolates needle updates so the rest of the screen is not redrawn every frame.
private struct Gauge: View {
    let car: CarModel
    var body: some View {
        switch car.model {
        case .classicV8:
            RevCounterView(rpm: car.needleRPM)
        case .ghibliSQ4:
            GhibliDialView(rpm: car.needleRPM, beltLamp: car.beltLamp, lampCheck: car.engineState == .cranking)
                .overlay { BeltLampButton(car: car) }
        }
    }
}

/// Invisible, finger-sized button over the seatbelt light. Tapping it ends the reminder.
private struct BeltLampButton: View {
    let car: CarModel
    var body: some View {
        if car.beltReminder {
            GeometryReader { g in
                let k = g.size.width / GhibliDial.extent, lamp = GhibliDial.beltLamp
                Button(action: car.dismissBeltReminder) { Color.clear.contentShape(Circle()) }
                    .buttonStyle(.plain)
                    .frame(width: 64, height: 64)
                    .position(x: g.size.width / 2 + (lamp.x - GhibliDial.view.x) * k,
                              y: g.size.height / 2 + (lamp.y - GhibliDial.view.y) * k)
                    .accessibilityLabel("Silence seatbelt warning")
            }
        }
    }
}

/// Chooses the car; the current one is switched off and parked.
struct CarPicker: View {
    let car: CarModel
    @Environment(\.theme) private var theme
    var body: some View {
        Menu {
            Picker("Car", selection: Binding(get: { car.mode }, set: { car.choose($0) })) {
                ForEach(GameMode.allCases, id: \.self) { Text($0.name).tag($0) }
            }
        } label: {
            HStack(spacing: 4) {
                Text(car.mode.name).lineLimit(1).minimumScaleFactor(0.7)
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
            }
            .font(.custom("DINAlternate-Bold", size: 14))
            .foregroundStyle(theme.print.opacity(0.85))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Car, \(car.mode.name)")
    }
}

/// Dark grained dashboard plastic.
private struct DashBackground: View, Equatable {
    let model: CarSpec.Model
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: Theme.theme(model).background),
                startPoint: .zero, endPoint: CGPoint(x: size.width * 0.6, y: size.height)))
            var rng = SplitMix(seed: 7)
            var light = Path(), dark = Path()
            for _ in 0..<Int(size.width * size.height / 26) {
                let r = CGRect(x: rng.uniform() * size.width, y: rng.uniform() * size.height,
                               width: 0.6 + rng.uniform() * 1.3, height: 0.6 + rng.uniform() * 1.3)
                if rng.uniform() < 0.5 { light.addEllipse(in: r) } else { dark.addEllipse(in: r) }
            }
            ctx.fill(light, with: .color(.white.opacity(0.035)))
            ctx.fill(dark, with: .color(.black.opacity(0.28)))
        }
    }
}

private struct StatusLine: View {
    let car: CarModel
    @Environment(\.theme) private var theme
    var body: some View {
        ZStack {
            Color.clear
            if let hint = car.hint {
                Text(hint).foregroundStyle(theme.accent)
            } else if car.isCold && car.engineState == .running {
                Text("Engine cold, max \(car.revLimit) rpm").foregroundStyle(theme.caption)
            }
        }
        .font(.custom("DINAlternate-Bold", size: 14))
        .monospacedDigit()
        .padding(.top, 4)
    }
}

// MARK: - Speed

private struct SpeedReadout: View {
    let car: CarModel
    @Environment(\.theme) private var theme

    var body: some View {
        let lit = theme.digits
        // Lit whenever the car is in gear or still rolling; otherwise the display sleeps.
        let on = car.inDrive || car.speedKmh > 0
        HStack(alignment: .center, spacing: 12) {
            Text(car.inDrive ? "D\(car.gear)" : "N")
                .font(.custom("DINAlternate-Bold", size: 19))
                .foregroundStyle(on ? lit.opacity(0.85) : lit.opacity(0.35))
                .frame(width: 34, alignment: .leading)
            Group {
                if car.model == .classicV8 {
                    HStack(spacing: 5) {
                        let digits = Self.digits(car.speedKmh)
                        ForEach(0..<3, id: \.self) { i in SevenSegment(digit: on ? digits[i] : nil, lit: lit) }
                    }
                } else {                       // colour display, like the one between the Ghibli's dials
                    Text("\(car.speedKmh)")
                        .font(.system(size: 38, weight: .semibold).width(.expanded)).italic().monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .foregroundStyle(lit.opacity(on ? 1 : 0.25))
                }
            }
            .frame(width: 84, height: 40)
            Text("km/h")
                .font(.custom("DINAlternate-Bold", size: 14))
                .foregroundStyle(on ? lit.opacity(0.85) : lit.opacity(0.22))
                .frame(width: 34, alignment: .trailing)
        }
        .padding(.horizontal, 14)
        .frame(maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 9)
                .fill(LinearGradient(colors: theme.readout, startPoint: .top, endPoint: .bottom))
                .strokeBorder(LinearGradient(colors: [.black, Color(70, 60, 52)], startPoint: .top, endPoint: .bottom), lineWidth: 1.5)
        }
        .accessibilityElement()
        .accessibilityLabel("Speed")
        .accessibilityValue("\(car.speedKmh) kilometres per hour, \(car.inDrive ? "drive, gear \(car.gear)" : "neutral")")
    }

    static func digits(_ v: Int) -> [Int?] {
        [v >= 100 ? v / 100 % 10 : nil, v >= 10 ? v / 10 % 10 : nil, v % 10]
    }
}

private struct SevenSegment: View {
    let digit: Int?
    let lit: Color
    private static let map: [Int] = [0b1110111, 0b0100100, 0b1011101, 0b1101101, 0b0101110,
                                     0b1101011, 0b1111011, 0b0100101, 0b1111111, 0b1101111]

    var body: some View {
        Canvas { ctx, size in
            let w = size.width - 4, h = size.height, t = h * 0.115
            let bits = digit.map { Self.map[$0] } ?? 0
            ctx.transform = CGAffineTransform(a: 1, b: 0, c: -0.1, d: 1, tx: 4, ty: 0)
            // top, upper left, upper right, middle, lower left, lower right, bottom
            let bars: [(CGFloat, CGFloat, Bool)] = [
                (w / 2, t / 2, true), (t / 2, h / 4 + t / 4, false), (w - t / 2, h / 4 + t / 4, false), (w / 2, h / 2, true),
                (t / 2, h * 0.75 - t / 4, false), (w - t / 2, h * 0.75 - t / 4, false), (w / 2, h - t / 2, true)
            ]
            for (i, b) in bars.enumerated() {
                let long = (b.2 ? w - t : h / 2 - t / 2) - 2, a = long / 2, c = t / 2
                var p = Path()
                p.addLines([CGPoint(x: -a, y: 0), CGPoint(x: -a + c, y: -c), CGPoint(x: a - c, y: -c),
                            CGPoint(x: a, y: 0), CGPoint(x: a - c, y: c), CGPoint(x: -a + c, y: c)])
                p.closeSubpath()
                var at = CGAffineTransform(translationX: b.0, y: b.1)
                if !b.2 { at = at.rotated(by: .pi / 2) }
                let on = bits >> i & 1 == 1
                if on {
                    var glow = ctx
                    glow.addFilter(.blur(radius: 4))
                    glow.fill(p.applying(at), with: .color(lit.opacity(0.5)))
                }
                ctx.fill(p.applying(at), with: .color(on ? lit : lit.opacity(0.06)))
            }
        }
    }
}
