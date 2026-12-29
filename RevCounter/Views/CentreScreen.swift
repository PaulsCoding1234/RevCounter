import SwiftUI

/// The 7-inch display between the dials. Laid out in photo pixels, `k` points each.
struct CentreScreen: View {
    let cluster: Cluster
    let k: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black
            if cluster.display != .off {
                Backdrop(tone: cluster.popup?.tone ?? .info, colour: cluster.memory.colour).equatable()
                    .animation(.easeInOut(duration: 0.25), value: cluster.popup?.tone)
                if cluster.display == .goodbye { Goodbye(cluster: cluster, k: k) } else { live }
            }
        }
        .foregroundStyle(.white)
        .opacity(cluster.illuminated && cluster.night ? 0.45 + 0.55 * cluster.brightness : 1)
        .clipped()
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 12).onEnded { v in
            let dx = v.translation.width, dy = v.translation.height
            if abs(dx) > abs(dy) { cluster.press(dx < 0 ? .right : .left) } else { cluster.press(dy < 0 ? .down : .up) }
        })
        .animation(.easeInOut(duration: 0.3), value: cluster.display)
    }

    private var live: some View {
        ZStack(alignment: .topLeading) {
            SideGauge(level: cluster.readings.fuel, top: "F", bottom: "E", symbol: "fuelpump.fill", redLow: true,
                      warn: cluster.faults.contains(.fuel), mirrored: false).equatable()
            SideGauge(level: ((cluster.readings.coolant - 50) / 80).clamped(0, 1), top: "H", bottom: "C", symbol: "thermometer.and.liquid.waves",
                      redLow: false, warn: cluster.readings.coolant > 118, mirrored: true).equatable()
            CornerItem(cluster: cluster, item: cluster.memory.upperLeft, k: k)
                .contentShape(Rectangle()).onTapGesture { cluster.cycleCorner(left: true) }
                .accessibilityLabel("Upper left, \(cluster.memory.upperLeft.name)").accessibilityAddTraits(.isButton)
                .modifier(Place(515, 304, k))
            CornerItem(cluster: cluster, item: cluster.memory.upperRight, k: k)
                .contentShape(Rectangle()).onTapGesture { cluster.cycleCorner(left: false) }
                .accessibilityLabel("Upper right, \(cluster.memory.upperRight.name)").accessibilityAddTraits(.isButton)
                .modifier(Place(783, 292, k))
            if let popup = cluster.popup {
                HStack(alignment: .firstTextBaseline, spacing: 4 * k) {
                    Text(verbatim: "\(cluster.readings.speed)").figure(26, k)
                    Text(cluster.unit).small(11, k)
                }
                .modifier(Place(647, 294, k))
                PopupView(popup: popup, k: k).modifier(Place(648, 385, k))
                    .contentShape(Rectangle()).onTapGesture { cluster.dismissPopup() }
            } else {
                PageView(cluster: cluster, k: k)
            }
            Footer(cluster: cluster, k: k)
            if let v = cluster.cruise {
                HStack(spacing: 3 * k) {
                    Image(systemName: "gauge.open.with.lines.needle.33percent.and.arrowtriangle")
                    Text("\(Int((v * 3.6 * (cluster.memory.miles ? 0.621371 : 1)).rounded()))").monospacedDigit()
                }
                .font(.system(size: 15 * k, weight: .semibold)).foregroundStyle(ClusterArt.green)
                .modifier(Place(778, 318, k))
            }
        }
    }
}

/// Puts a view's centre at a photo coordinate.
struct Place: ViewModifier {
    let x: CGFloat, y: CGFloat, k: CGFloat
    init(_ x: CGFloat, _ y: CGFloat, _ k: CGFloat) { (self.x, self.y, self.k) = (x, y, k) }
    func body(content: Content) -> some View {
        content.position(x: (x - ClusterArt.screen.minX) * k, y: (y - ClusterArt.screen.minY) * k)
    }
}

private extension Text {
    func small(_ size: CGFloat, _ k: CGFloat, _ weight: Font.Weight = .medium) -> Text { font(.system(size: size * k, weight: weight)) }
    func figure(_ size: CGFloat, _ k: CGFloat) -> Text {
        font(.system(size: size * k, weight: .bold).width(.expanded)).italic().monospacedDigit()
    }
}

// MARK: - Fixed parts

/// Two pools of light with fine rays, black in between. Turns amber or red with a warning.
private struct Backdrop: View, Equatable {
    let tone: Tone, colour: ScreenColour
    var body: some View {
        let c: (Color, Color) = switch tone {
        case .amber: (Color(236, 158, 18), Color(120, 70, 0))
        case .red: (Color(226, 26, 34), Color(96, 2, 10))
        case .info:
            switch colour {
            case .blue: (Color(52, 104, 246), Color(16, 34, 150))
            case .red: (Color(186, 22, 36), Color(70, 4, 14))
            case .carbon: (Color(104, 116, 132), Color(32, 38, 46))
            }
        }
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(2, 3, 10)))
            for up in [true, false] {
                var l = ctx
                // Flattened circle: easier to shade and to draw rays in.
                l.translateBy(x: size.width / 2, y: up ? -size.height * 0.12 : size.height * 1.20)
                l.scaleBy(x: size.width * 0.86, y: size.height * (up ? 0.66 : 0.56))
                l.fill(circle(.zero, 1), with: .radialGradient(Gradient(stops: [
                    .init(color: c.0, location: 0), .init(color: c.0, location: 0.38), .init(color: c.1, location: 0.74), .init(color: c.1.opacity(0), location: 1)
                ]), center: .zero, startRadius: 0, endRadius: 1))
                var rays = Path()
                for i in 0..<220 {
                    let a = Double(i) / 220 * 2 * .pi
                    rays.move(to: CGPoint(x: cos(a) * 0.1, y: sin(a) * 0.1))
                    rays.addLine(to: CGPoint(x: cos(a), y: sin(a)))
                }
                l.stroke(rays, with: .radialGradient(Gradient(colors: [.white.opacity(0.20), .white.opacity(0.11), .clear]),
                                                     center: .zero, startRadius: 0.1, endRadius: 0.95), lineWidth: 0.004)
            }
        }
    }
}

/// Fuel on the left, coolant on the right: four blocks behind a silver arc.
private struct SideGauge: View, Equatable {
    let level: Double, top: String, bottom: String, symbol: String, redLow: Bool, warn: Bool, mirrored: Bool

    var body: some View {
        Canvas { ctx, size in
            let k = size.width / ClusterArt.screen.width
            ctx.scaleBy(x: k, y: k)
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {        // from the enlarged crop of the photo
                let sx = x / 3.333 + 435 - ClusterArt.screen.minX, sy = y / 3.333 + 262 - ClusterArt.screen.minY
                return CGPoint(x: mirrored ? ClusterArt.screen.width - sx : sx, y: sy)
            }
            var body = Path()
            body.move(to: p(303, 370))
            for q in [p(252, 408), p(262, 480), p(270, 560), p(266, 640), p(256, 690), p(264, 706), p(318, 744)] { body.addLine(to: q) }
            body.addQuadCurve(to: p(303, 370), control: p(348, 556))
            body.closeSubpath()
            ctx.fill(body, with: .color(Color(92, 126, 226)))
            var full = ctx
            full.clip(to: body)
            let y0 = p(0, 744).y, y1 = p(0, 370).y
            full.fill(Path(CGRect(x: 0, y: y0 + (y1 - y0) * level, width: ClusterArt.screen.width, height: 400)), with: .color(warn ? Color(255, 120, 110) : .white))
            // Outline, red at the end that matters.
            var edge = Path()
            edge.addLines([p(303, 370), p(252, 408), p(262, 480), p(270, 560), p(266, 640), p(256, 690), p(264, 706), p(318, 744)])
            ctx.stroke(edge, with: .color(Color(40, 78, 190)), lineWidth: 2.6)
            var danger = Path()
            danger.addLines(redLow ? [p(266, 640), p(256, 690), p(264, 706), p(318, 744)] : [p(303, 370), p(252, 408), p(262, 480)])
            ctx.stroke(danger, with: .color(Color(232, 52, 44)), lineWidth: 3)
            for (i, y) in [430.0, 470, 513, 552, 597, 638, 682].enumerated() {
                var t = Path()
                t.move(to: p(i % 2 == 1 ? 304 : 312, y))
                t.addLine(to: p(330, y))
                ctx.stroke(t, with: .color(Color(8, 12, 40)), lineWidth: i % 2 == 1 ? 2.4 : 1)
            }
            var arc = Path()
            arc.move(to: p(290, 306))
            arc.addQuadCurve(to: p(308, 790), control: p(392, 552))
            ctx.stroke(arc, with: .linearGradient(Gradient(colors: [.white.opacity(0), .white, Color(220, 230, 255), .white.opacity(0)]),
                                                  startPoint: p(300, 306), endPoint: p(300, 790)), lineWidth: 3)
            let font = Font.system(size: 13, weight: .bold)
            ctx.draw(Text(top).font(font).foregroundStyle(.white), at: p(267, 342))
            ctx.draw(Text(bottom).font(font).foregroundStyle(.white), at: p(279, 762))
            var icon = ctx.resolve(Image(systemName: symbol))
            icon.shading = .color(warn ? ClusterArt.amber : .white)
            let c = p(255, 830), h: CGFloat = 17, w = h * icon.size.width / icon.size.height
            ctx.draw(icon, in: CGRect(x: c.x - w / 2, y: c.y - h / 2, width: w, height: h))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .overlay {
            GeometryReader { g in
                Color.clear.frame(width: g.size.width * 0.1, height: g.size.height * 0.42)
                    .accessibilityElement()
                    .accessibilityLabel(redLow ? "Fuel" : "Coolant")
                    .accessibilityValue("\(Int(level * 100)) percent")
                    .position(x: g.size.width * (mirrored ? 0.80 : 0.20), y: g.size.height * 0.55)
            }
            .allowsHitTesting(false)
        }
    }
}

private struct CornerItem: View {
    let cluster: Cluster, item: Corner, k: CGFloat
    var body: some View {
        Group {
            switch item {
            case .lane:
                let active = cluster.readings.speed > 60 && !cluster.faults.contains(.esc)
                Canvas { ctx, size in
                    for s: CGFloat in [-1, 1] {
                        var p = Path()
                        p.move(to: CGPoint(x: size.width / 2 + s * size.width * 0.21, y: size.height * 0.16))
                        p.addLine(to: CGPoint(x: size.width / 2 + s * size.width * 0.37, y: size.height * 0.84))
                        ctx.stroke(p, with: .color(active ? ClusterArt.green : .white.opacity(0.9)), lineWidth: 2.2 * k)
                    }
                }
            case .outside:
                Text(cluster.memory.miles ? "\(Int(24 * 1.8 + 32))°F" : "24°C").small(19, k)
            case .clock:
                TimelineView(.everyMinute) { t in Text(t.date, format: .dateTime.hour().minute()).small(19, k).monospacedDigit() }
            case .range:
                VStack(spacing: 0) {
                    Text(verbatim: "\(Int(cluster.distance(Double(cluster.readings.range) * 1000))) \(cluster.distanceUnit)").small(16, k).monospacedDigit()
                    Text("RANGE").small(8, k)
                }
            case .trip:
                VStack(spacing: 0) {
                    Text(String(format: "%.1f %@", cluster.distance((cluster.memory.tripA.metres / 100).rounded() * 100), cluster.distanceUnit)).small(16, k).monospacedDigit()
                    Text("TRIP A").small(8, k)
                }
            case .none:
                Color.clear
            }
        }
        .lineLimit(1).fixedSize(horizontal: item != .lane && item != .none, vertical: false)
        .frame(width: 84 * k, height: 40 * k)
    }
}

/// Drive mode, gear, odometer and the row of telltales.
private struct Footer: View {
    let cluster: Cluster, k: CGFloat
    var body: some View {
        ZStack(alignment: .topLeading) {
            Text(cluster.mode == .ice ? "I.C.E." : cluster.mode.rawValue.uppercased()).small(11, k).modifier(Place(642, 501.5, k))
            Text(cluster.readings.gear).small(27, k, .bold).modifier(Place(642, 521, k))
                .accessibilityLabel("Gear \(cluster.readings.gear)")
            Text(verbatim: "\(cluster.readings.odometer) \(cluster.distanceUnit)").small(17.5, k).monospacedDigit().modifier(Place(643, 545, k))
            let list = telltales
            ForEach(Array(list.enumerated()), id: \.offset) { i, t in
                Image(systemName: t.0).resizable().scaledToFit().foregroundStyle(t.1)
                    .frame(width: 25 * k, height: 23 * k)
                    .modifier(Place([508.5, 542, 575, 714, 747, 780][i], 539, k))
            }
        }
        .allowsHitTesting(false)
    }

    private var telltales: [(String, Color)] {
        var list: [(String, Color)] = Fault.allCases.filter { cluster.faults.contains($0) && ![.engine, .abs, .esc, .airbag, .fuel].contains($0) }
            .map { ($0.symbol, $0.tone == .red ? ClusterArt.red : ClusterArt.amber) }
        if !cluster.memory.stopStart { list.append(("autostartstop.slash", ClusterArt.amber)) }
        if cluster.parkingBrake { list.append(("parkingsign.brakesignal", ClusterArt.red)) }
        if cluster.fog { list.append(("headlight.fog.fill", ClusterArt.green)) }
        return Array(list.prefix(6))
    }
}

private struct PopupView: View {
    let popup: Popup, k: CGFloat
    var body: some View {
        VStack(spacing: 5 * k) {
            Image(systemName: popup.symbol).resizable().scaledToFit().frame(width: 58 * k, height: 48 * k)
            Text(popup.title).small(20, k, .bold).lineLimit(1).minimumScaleFactor(0.7)
            Text(popup.detail).small(13.5, k).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
        }
        .frame(width: 208 * k, height: 128 * k)
        .accessibilityElement(children: .combine)
    }
}

private struct Goodbye: View {
    let cluster: Cluster, k: CGFloat
    var body: some View {
        let t = cluster.drive
        VStack(spacing: 7 * k) {
            Text("Arrivederci").font(.system(size: 26 * k, weight: .light)).italic()
            Text(String(format: "%.1f %@   %d min", cluster.distance(t.metres), cluster.distanceUnit, Int(t.seconds / 60))).small(16, k)
            if t.metres > 100 { Text(PageView.use(t.consumption, cluster)).small(16, k) }
            if cluster.memory.lights == .low || cluster.memory.lights == .parking {
                Label("Lights on", systemImage: "headlight.low.beam.fill").font(.system(size: 14 * k, weight: .semibold)).foregroundStyle(ClusterArt.amber)
            }
        }
        .modifier(Place(648, 410, k))
    }
}

/// The big slanted figures in the middle.
private struct SpeedDigits: Shape {
    let text: String, height: CGFloat
    func path(in rect: CGRect) -> Path {
        #if canImport(UIKit)
        let font = UIFont.systemFont(ofSize: 200, weight: .semibold, width: .init(0.02)) as CTFont
        #else
        let font = NSFont.systemFont(ofSize: 200, weight: .semibold, width: .init(0.02)) as CTFont
        #endif
        let raw = dinPath(text, font: font), b = raw.boundingRect, cap = CTFontGetCapHeight(font), k = height / cap
        return raw.applying(CGAffineTransform(translationX: -b.midX, y: cap / 2)
            .concatenating(CGAffineTransform(a: k, b: 0, c: -0.2 * k, d: k, tx: rect.midX, ty: rect.midY)))
    }
}

// MARK: - Pages

private struct PageView: View {
    let cluster: Cluster, k: CGFloat

    static func use(_ litres: Double, _ c: Cluster) -> String {
        c.memory.miles ? String(format: "%.1f mpg", litres > 0.1 ? 282.48 / litres : 0) : String(format: "%.1f l/100 km", litres)
    }

    var body: some View {
        let r = cluster.readings
        ZStack(alignment: .topLeading) {
            if cluster.page == .speed {
                SpeedDigits(text: String(r.speed), height: 46 * k).fill(.white).modifier(Place(647, 362, k))
                    .accessibilityLabel("Speed \(r.speed) \(cluster.unit)")
                Text(cluster.unit).small(14, k).modifier(Place(642, 398, k))
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 4 * k) {
                    Text(verbatim: "\(r.speed)").figure(26, k)
                    Text(cluster.unit).small(11, k)
                }
                .modifier(Place(647, 294, k))
                Text(title).small(12.5, k, .semibold).foregroundStyle(.white.opacity(0.85)).modifier(Place(648, 321, k))
                content(r).frame(width: 200 * k, height: 140 * k).modifier(Place(648, 402, k))
            }
            HStack(spacing: 5 * k) {
                ForEach(Page.allCases, id: \.self) { p in
                    Circle().fill(.white.opacity(p == cluster.page ? 1 : 0.28)).frame(width: 4.5 * k, height: 4.5 * k)
                }
            }
            .modifier(Place(648, 482, k)).accessibilityHidden(true)
        }
    }

    private var title: String {
        switch cluster.page {
        case .performance: ["Engine", "Acceleration", "G-force"][cluster.view]
        case .vehicle: ["Temperatures", "Tyre pressure", "Systems: tap to test"][cluster.view]
        case .trip: cluster.view == 0 ? "Trip A" : "Trip B"
        default: cluster.page.title
        }
    }

    @ViewBuilder private func content(_ r: Readings) -> some View {
        switch cluster.page {
        case .speed: EmptyView()
        case .performance: performance(r).contentShape(Rectangle()).onTapGesture { cluster.nextView() }
        case .vehicle: vehicle(r)
        case .trip: trip.contentShape(Rectangle()).onTapGesture { cluster.nextView() }
        case .economy: economy(r)
        case .messages: messages
        case .settings: settings
        }
    }

    private func line(_ name: String, _ value: String, alert: Bool = false) -> some View {
        HStack {
            Text(name).small(14, k).foregroundStyle(.white.opacity(0.78))
            Spacer(minLength: 4 * k)
            Text(value).small(16, k, .semibold).monospacedDigit().foregroundStyle(alert ? ClusterArt.red : .white)
        }
        .lineLimit(1).minimumScaleFactor(0.7)
        .frame(height: 24 * k)
    }

    private func bar(_ share: Double, _ colour: Color = .white) -> some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.16))
                Capsule().fill(colour).frame(width: max(g.size.height, g.size.width * share.clamped(0, 1)))
            }
        }
        .frame(height: 6 * k)
    }

    // MARK: performance

    @ViewBuilder private func performance(_ r: Readings) -> some View {
        switch cluster.view {
        case 0:
            VStack(spacing: 4 * k) {
                line("Boost", String(format: "%.2f bar", r.boost)); bar(r.boost / 1.2, Color(120, 180, 255))
                line("Power", "\(r.power) PS"); bar(Double(r.power) / 410, ClusterArt.red)
                line("Torque", "\(r.torque) Nm"); bar(Double(r.torque) / 550)
            }
        case 1:
            VStack(spacing: 2 * k) {
                Text(String(format: "%.1f s", cluster.running)).figure(30, k)
                line("0-100 km/h", seconds(cluster.time100)); line("0-200 km/h", seconds(cluster.time200))
                line("Best", seconds(cluster.memory.best100) + " / " + seconds(cluster.memory.best200))
            }
        default:
            HStack(spacing: 14 * k) {
                Canvas { ctx, size in
                    let c = CGPoint(x: size.width / 2, y: size.height / 2), R = size.width / 2 - 2
                    for f in [1.0, 0.5] { ctx.stroke(circle(c, R * f), with: .color(.white.opacity(0.5)), lineWidth: 1) }
                    var cross = Path()
                    cross.move(to: CGPoint(x: c.x - R, y: c.y)); cross.addLine(to: CGPoint(x: c.x + R, y: c.y))
                    cross.move(to: CGPoint(x: c.x, y: c.y - R)); cross.addLine(to: CGPoint(x: c.x, y: c.y + R))
                    ctx.stroke(cross, with: .color(.white.opacity(0.3)), lineWidth: 0.7)
                    // The driver is pressed back when accelerating.
                    ctx.fill(circle(CGPoint(x: c.x, y: c.y + r.g.clamped(-1.1, 1.1) / 1.1 * R), 5 * k), with: .color(ClusterArt.red))
                }
                .frame(width: 112 * k, height: 112 * k)
                VStack(alignment: .leading, spacing: 1 * k) {
                    Text(String(format: "%.2f g", abs(r.g))).small(19, k, .bold).monospacedDigit()
                    Text(r.g < -0.03 ? "braking" : r.g > 0.03 ? "accelerating" : "steady").small(11, k).opacity(0.75)
                    Text(String(format: "peak %.2f", r.peakG)).small(13, k).monospacedDigit().padding(.top, 6 * k)
                }
            }
        }
    }

    private func seconds(_ t: Double) -> String { t > 0 ? String(format: "%.1f s", t) : "-.- s" }

    // MARK: vehicle

    @ViewBuilder private func vehicle(_ r: Readings) -> some View {
        switch cluster.view {
        case 0:
            VStack(spacing: 1 * k) {
                line("Coolant", "\(Int(r.coolant)) °C", alert: r.coolant > 118)
                line("Engine oil", "\(r.oilTemp) °C", alert: r.oilTemp > 135)
                line("Gearbox oil", "\(r.gearboxTemp) °C")
                line("Oil pressure", String(format: "%.1f bar", r.oilPressure), alert: cluster.faults.contains(.oil))
                line("Battery", String(format: "%.1f V", r.volts), alert: cluster.faults.contains(.battery))
            }
            .contentShape(Rectangle()).onTapGesture { cluster.nextView() }
        case 1:
            HStack(spacing: 10 * k) {
                VStack(spacing: 44 * k) { tyre(r.tyres[0]); tyre(r.tyres[2]) }
                Image(systemName: "car.top.radiowaves.rear.left.and.rear.right").resizable().scaledToFit().hidden().frame(width: 1)
                CarPlan().frame(width: 56 * k, height: 124 * k)
                VStack(spacing: 44 * k) { tyre(r.tyres[1]); tyre(r.tyres[3]) }
            }
            .contentShape(Rectangle()).onTapGesture { cluster.toggle(.tyre) }
            .accessibilityLabel("Tyres, tap for a puncture").accessibilityAddTraits(.isButton)
        default:
            // Every monitored system. Tap one to break or repair it.
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 5), spacing: 0) {
                ForEach(Fault.allCases, id: \.self) { f in
                    let bad = cluster.faults.contains(f)
                    Image(systemName: f.symbol).resizable().scaledToFit().frame(width: 27 * k, height: 25 * k)
                        .foregroundStyle(bad ? (f.tone == .red ? ClusterArt.red : ClusterArt.amber) : .white.opacity(0.85))
                        .frame(maxWidth: .infinity).frame(height: 46 * k)
                        .contentShape(Rectangle()).onTapGesture { cluster.toggle(f) }
                        .accessibilityElement().accessibilityLabel(f.name).accessibilityValue(bad ? "warning" : "OK").accessibilityAddTraits(.isButton)
                }
            }
        }
    }

    private func tyre(_ bar: Double) -> some View {
        Text(String(format: "%.1f bar", bar)).small(15, k, .semibold).monospacedDigit()
            .foregroundStyle(bar < 2 ? ClusterArt.amber : .white).fixedSize().frame(width: 58 * k)
    }

    // MARK: trip, economy, messages

    private var trip: some View {
        let t = cluster.view == 0 ? cluster.memory.tripA : cluster.memory.tripB, s = Int(t.seconds)
        return VStack(spacing: 1 * k) {
            line("Distance", String(format: "%.1f %@", cluster.distance(t.metres), cluster.distanceUnit))
            line("Time", String(format: "%d:%02d h", s / 3600, s / 60 % 60))
            line("Average speed", "\(Int(t.averageSpeed * 3.6 * (cluster.memory.miles ? 0.621371 : 1))) \(cluster.unit)")
            line("Consumption", Self.use(t.consumption, cluster))
            Text("OK resets").small(10.5, k).opacity(0.6).padding(.top, 4 * k)
        }
    }

    private func economy(_ r: Readings) -> some View {
        VStack(spacing: 3 * k) {
            line("Now", r.instantPerHour ? String(format: "%.1f l/h", r.instant) : Self.use(r.instant, cluster))
            bar(r.instant / 30, r.instant < 10 ? ClusterArt.green : r.instant < 18 ? ClusterArt.amber : ClusterArt.red)
            line("Average", Self.use(cluster.drive.consumption, cluster))
            line("Range", "\(Int(cluster.distance(Double(r.range) * 1000))) \(cluster.distanceUnit)")
            line("Fuel", "\(Int(cluster.memory.fuel)) l")
        }
    }

    @ViewBuilder private var messages: some View {
        let list = Fault.allCases.filter { cluster.faults.contains($0) }
        if list.isEmpty {
            VStack(spacing: 6 * k) {
                Image(systemName: "checkmark.circle").font(.system(size: 34 * k, weight: .light))
                Text("No messages").small(16, k)
            }
        } else {
            VStack(alignment: .leading, spacing: 2 * k) {
                ForEach(list.prefix(5), id: \.self) { f in
                    HStack(spacing: 7 * k) {
                        Image(systemName: f.symbol).resizable().scaledToFit().frame(width: 20 * k, height: 18 * k)
                            .foregroundStyle(f.tone == .red ? ClusterArt.red : ClusterArt.amber)
                        Text(f.title).small(14.5, k).lineLimit(1).minimumScaleFactor(0.7)
                        Spacer(minLength: 0)
                    }
                    .frame(height: 25 * k)
                }
            }
        }
    }

    // MARK: settings

    private var settings: some View {
        let all = Setting.allCases, first = min(max(0, cluster.row - 2), all.count - 5)
        return VStack(spacing: 0) {
            ForEach(all[first..<first + 5], id: \.self) { s in
                HStack {
                    Text(s.name)
                    Spacer(minLength: 4 * k)
                    Text(cluster.value(s)).fontWeight(.semibold).monospacedDigit()
                }
                .font(.system(size: 14 * k, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 7 * k).frame(height: 28 * k)
                .background(RoundedRectangle(cornerRadius: 5 * k).fill(.white.opacity(s.rawValue == cluster.row ? 0.22 : 0)))
                .contentShape(Rectangle()).onTapGesture { cluster.pick(s) }
                .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
            }
        }
    }
}

/// The car from above, for the tyre page.
private struct CarPlan: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            for x in [0.02, 0.82] { for y in [0.15, 0.68] {
                ctx.fill(Path(roundedRect: CGRect(x: w * x, y: h * y, width: w * 0.16, height: h * 0.17), cornerRadius: w * 0.04), with: .color(.white.opacity(0.9)))
            } }
            let shell = closedCurve([(0.5, 0.01), (0.78, 0.05), (0.87, 0.2), (0.86, 0.5), (0.88, 0.75), (0.8, 0.95), (0.5, 0.99),
                                     (0.2, 0.95), (0.12, 0.75), (0.14, 0.5), (0.13, 0.2), (0.22, 0.05)].map { ($0.0 * w, $0.1 * h) })
            ctx.fill(shell, with: .color(Color(30, 44, 92)))
            ctx.stroke(shell, with: .color(.white.opacity(0.9)), lineWidth: 1.2)
            let glass = closedCurve([(0.5, 0.30), (0.74, 0.36), (0.72, 0.55), (0.72, 0.72), (0.5, 0.77), (0.28, 0.72), (0.28, 0.55), (0.26, 0.36)].map { ($0.0 * w, $0.1 * h) })
            ctx.stroke(glass, with: .color(.white.opacity(0.6)), lineWidth: 1)
        }
    }
}
