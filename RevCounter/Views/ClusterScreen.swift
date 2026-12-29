import SwiftUI

/// Full-screen Ghibli: the cluster on top, everything a driver can reach below it.
struct ClusterScreen: View {
    let car: CarModel
    let cluster: Cluster

    var body: some View {
        GeometryReader { outer in
            let inset = max(outer.safeAreaInsets.leading, outer.safeAreaInsets.trailing)
            GeometryReader { g in
                let side = max(12, inset - 18), w = g.size.width, h = g.size.height
                let strip = min((w - 2 * side) / ControlStrip.size.width, h * 0.30 / ControlStrip.size.height)
                let stripHeight = ControlStrip.size.height * strip
                let ratio = ClusterArt.frame.width / ClusterArt.frame.height
                let clusterWidth = min(w - 2 * max(8, inset - 12), (h - stripHeight - 14) * ratio)
                ZStack(alignment: .top) {
                    Hood(night: false).equatable()
                    Hood(night: true).equatable().opacity(cluster.night ? 1 : 0).animation(.easeInOut(duration: 0.8), value: cluster.night)
                    ClusterView(cluster: cluster, tach: { car.needleRPM }, beltLamp: { car.beltLamp },
                                engineRunning: car.engineState == .running, act: { f in car.command(f) }, tapLamp: car.tapLamp)
                        .frame(width: clusterWidth, height: clusterWidth / ratio)
                        .padding(.top, 5)
                    CarPicker(car: car).frame(width: 190, height: 34).offset(y: clusterWidth / ratio * 0.06)
                    ControlStrip(car: car, cluster: cluster)
                        .frame(width: ControlStrip.size.width, height: ControlStrip.size.height)
                        .scaleEffect(strip)
                        .frame(width: ControlStrip.size.width * strip, height: stripHeight)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 7)
                }
                .frame(width: w, height: h)
            }
            .ignoresSafeArea()
        }
        .background(.black)
        .environment(\.theme, .ghibliSQ4)
        .dynamicTypeSize(.large)
    }
}

/// Leather hood with its red seam, the world outside showing past its corners.
private struct Hood: View, Equatable {
    let night: Bool
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: night ? [Color(10, 14, 30), Color(4, 5, 12)] : [Color(168, 190, 206), Color(92, 108, 120)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.3)))
            func edge(_ inset: CGFloat) -> Path {
                var p = Path()
                for i in 0...80 {
                    let x = CGFloat(i) / 80, y = inset + h * 0.25 * pow(abs(x - 0.5) * 2, 5)
                    let q = CGPoint(x: x * w, y: y)
                    if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
                }
                return p
            }
            var leather = edge(1)
            leather.addLine(to: CGPoint(x: w, y: h))
            leather.addLine(to: CGPoint(x: 0, y: h))
            leather.closeSubpath()
            ctx.fill(leather, with: .linearGradient(Gradient(stops: night
                ? [.init(color: Color(14, 15, 18), location: 0), .init(color: Color(3, 3, 4), location: 0.35), .init(color: Color(9, 10, 12), location: 1)]
                : [.init(color: Color(50, 56, 62), location: 0), .init(color: Color(9, 10, 12), location: 0.35), .init(color: Color(34, 39, 44), location: 1)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            ctx.stroke(edge(4.5), with: .color(.black.opacity(0.5)), lineWidth: 3)
            ctx.stroke(edge(4), with: .color(night ? Color(92, 16, 18) : Color(214, 44, 40)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, dash: [5, 3.2]))
            var rng = SplitMix(seed: 11), grain = Path()
            for _ in 0..<Int(w * h / 60) { grain.addEllipse(in: CGRect(x: rng.uniform() * w, y: rng.uniform() * h, width: 1, height: 1)) }
            ctx.clip(to: leather)
            ctx.fill(grain, with: .color(.white.opacity(night ? 0.02 : 0.045)))
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

// MARK: - Controls

/// Laid out at a fixed size and scaled to the phone.
private struct ControlStrip: View {
    static let size = CGSize(width: 776, height: 110)
    let car: CarModel
    let cluster: Cluster

    var body: some View {
        HStack(spacing: 9) {
            PedalView(kind: .brake, car: car).frame(width: 100)
            LightKnob(cluster: cluster, turn: { s in car.command { c, _ in c.turnLights(to: s) } }).frame(width: 82)
            signals.frame(width: 120)
            gearsAndModes.frame(width: 186)
            startAndPaddles.frame(width: 66)
            KeyPad(press: { key in car.command { c, _ in c.press(key) } }).frame(width: 90)
            PedalView(kind: .throttle, car: car).frame(width: 78)
        }
        .frame(height: Self.size.height)
    }

    private var signals: some View {
        VStack(spacing: 6) {
            HStack(spacing: 5) {
                DashButton("Turn signal left", icon: "arrowshape.left.fill", lamp: cluster.flash && (cluster.hazard || cluster.signal == .left) ? ClusterArt.green : nil) {
                    car.command { c, _ in c.signal(.left) }
                }
                DashButton("Hazard lights", icon: "exclamationmark.triangle", tint: Color(255, 70, 62), lamp: cluster.hazard && cluster.flash ? ClusterArt.red : nil) {
                    car.command { c, _ in c.toggleHazard() }
                }
                DashButton("Turn signal right", icon: "arrowshape.right.fill", lamp: cluster.flash && (cluster.hazard || cluster.signal == .right) ? ClusterArt.green : nil) {
                    car.command { c, _ in c.signal(.right) }
                }
            }
            HStack(spacing: 5) {
                DashButton("High beam", icon: "headlight.high.beam.fill", lamp: cluster.highBeam ? Color(70, 140, 255) : nil) {
                    car.command { c, _ in c.toggleHighBeam() }
                }
                DashButton("Fog lights", icon: "headlight.fog.fill", lamp: cluster.fog ? ClusterArt.green : nil) {
                    car.command { c, _ in c.toggleFog() }
                }
                HornButton { on in
                    if on { car.command { c, _ in c.horn(true) } } else { cluster.horn(false) }
                }
            }
        }
    }

    private var gearsAndModes: some View {
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                gear("P", "Park", .park)
                gear("R", "Reverse", .reverse)
                gear("N", "Neutral", .neutral)
                gear("D", "Drive", .drive)
                letter("M", "Manual", active: cluster.manual) { car.command { $0.toggleManual(&$1) } }
            }
            .background {
                RoundedRectangle(cornerRadius: 9).fill(LinearGradient(colors: [.black, Color(26, 29, 32)], startPoint: .top, endPoint: .bottom))
                    .strokeBorder(Color(78, 86, 92), lineWidth: 1)
            }
            HStack(spacing: 5) {
                DashButton("Sport mode", text: "SPORT", lamp: cluster.power && cluster.mode == .sport ? .white : nil) { car.command { $0.press(.sport, &$1) } }
                DashButton("I.C.E. mode", text: "I.C.E.", lamp: cluster.power && cluster.mode == .ice ? .white : nil) { car.command { $0.press(.ice, &$1) } }
                DashButton("Cruise control", icon: "gauge.open.with.lines.needle.33percent", lamp: cluster.cruise != nil ? ClusterArt.green : nil) { car.command { $0.toggleCruise(&$1) } }
                DashButton("Parking brake", icon: "parkingsign.brakesignal", lamp: cluster.power && cluster.parkingBrake ? ClusterArt.red : nil) { car.command { $0.toggleParkingBrake(&$1) } }
            }
        }
    }

    private func gear(_ s: String, _ name: String, _ g: Transmission.Selector) -> some View {
        letter(s, name, active: cluster.readings.gear.hasPrefix(s)) { car.command { $0.select(g, &$1) } }
    }

    private func letter(_ s: String, _ name: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(s).font(.system(size: 21, weight: .bold)).foregroundStyle(active && cluster.power ? Color(255, 74, 66) : Color(196, 206, 214).opacity(0.75))
                .shadow(color: active && cluster.power ? Color(255, 74, 66).opacity(0.7) : .clear, radius: 5)
                .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(name).accessibilityAddTraits(active ? .isSelected : [])
    }

    private var startAndPaddles: some View {
        VStack(spacing: 5) {
            IgnitionButton(state: car.engineState, on: cluster.power, press: { car.command { $0.pressStart(&$1) } }, hold: { car.command { $0.holdStart(&$1) } })
                .frame(width: 62, height: 62)
            HStack(spacing: 5) {
                DashButton("Paddle down", icon: "minus", metal: true) { car.command { $0.paddle(-1, &$1) } }
                DashButton("Paddle up", icon: "plus", metal: true) { car.command { $0.paddle(1, &$1) } }
            }
        }
    }
}

/// Satin black switch with a small lamp.
private struct DashButton: View {
    let name: String, icon: String?, text: String?, tint: Color, lamp: Color?, metal: Bool, action: () -> Void
    init(_ name: String, icon: String? = nil, text: String? = nil, tint: Color = Color(222, 230, 236), lamp: Color? = nil,
         metal: Bool = false, action: @escaping () -> Void) {
        (self.name, self.icon, self.text, self.tint, self.lamp, self.metal, self.action) = (name, icon, text, tint, lamp, metal, action)
    }
    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                if let icon { Image(systemName: icon).font(.system(size: 16, weight: .semibold)) }
                if let text { Text(text).font(.system(size: 10.5, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7) }
                if !metal {
                    Capsule().fill(lamp ?? Color(58, 64, 68)).frame(width: 14, height: 3).shadow(color: lamp ?? .clear, radius: 4)
                }
            }
            .foregroundStyle(metal ? Color(24, 28, 30) : lamp != nil && icon != nil ? lamp! : tint)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(Press(metal: metal))
        .accessibilityLabel(name).accessibilityValue(lamp == nil ? "off" : "on")
    }

    struct Press: ButtonStyle {
        let metal: Bool
        func makeBody(configuration c: Configuration) -> some View {
            let colours = metal ? [Color(196, 204, 208), Color(118, 126, 130)] : [Color(48, 53, 58), Color(22, 25, 28)]
            c.label
                .background {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(LinearGradient(colors: c.isPressed ? colours.reversed() : colours, startPoint: .top, endPoint: .bottom))
                        .strokeBorder(LinearGradient(colors: [.white.opacity(0.28), .black.opacity(0.5)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
                        .shadow(color: .black.opacity(0.6), radius: 2, y: 2)
                }
                .scaleEffect(c.isPressed ? 0.95 : 1)
                .contentShape(Rectangle())
        }
    }
}

private struct HornButton: View {
    let sound: (Bool) -> Void
    @State private var down = false
    var body: some View {
        DashButton("Horn", icon: "horn.fill", lamp: down ? .white : nil) {}
            .allowsHitTesting(false)
            .contentShape(Rectangle())
            .overlay {
                Color.clear.contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { _ in if !down { down = true; sound(true) } }
                        .onEnded { _ in down = false; sound(false) })
            }
            .onDisappear { sound(false) }
    }
}

/// Round engine button. Held down, it stops the engine on the move.
private struct IgnitionButton: View {
    let state: Engine.State, on: Bool
    let press: () -> Void, hold: () -> Void
    @State private var held = false
    var body: some View {
        let lamp = state == .running ? Color(255, 74, 66) : on ? ClusterArt.amber : Color(70, 78, 84)
        Button { if held { held = false } else { press() } } label: {
            ZStack {
                Circle().fill(AngularGradient(colors: [Color(140, 146, 150), Color(236, 240, 242), Color(110, 116, 120), Color(222, 226, 228), Color(140, 146, 150)], center: .center))
                Circle().inset(by: 3.5).fill(.black)
                Circle().inset(by: 4.5).fill(LinearGradient(colors: [Color(56, 61, 66), Color(18, 20, 23)], startPoint: .top, endPoint: .bottom))
                VStack(spacing: 1.5) {
                    Capsule().fill(lamp).frame(width: 16, height: 3).shadow(color: on ? lamp : .clear, radius: 4)
                    Text("ENGINE").font(.system(size: 7.5, weight: .semibold))
                    Text("START").font(.system(size: 11, weight: .bold))
                    Text("STOP").font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(Color(224, 232, 238))
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.9).onEnded { _ in if state == .running { held = true; hold() } })
        .accessibilityLabel(state == .off ? "Start engine" : "Stop engine")
    }
}

/// Rotary light switch: off, automatic, position lights, low beam.
private struct LightKnob: View {
    let cluster: Cluster
    let turn: (LightSwitch) -> Void
    private static let angles: [LightSwitch: Double] = [.off: -66, .auto: -22, .parking: 22, .low: 66]

    var body: some View {
        let now = cluster.memory.lights
        GeometryReader { g in
            let c = CGPoint(x: g.size.width / 2, y: g.size.height * 0.64), radius: CGFloat = 44
            ZStack {
                ForEach(LightSwitch.allCases, id: \.self) { s in
                    let a = Self.angles[s]! * .pi / 180
                    symbol(s).foregroundStyle(s == now ? ClusterArt.green : Color(196, 206, 214).opacity(0.65))
                        .shadow(color: s == now ? ClusterArt.green.opacity(0.7) : .clear, radius: 4)
                        .position(x: c.x + sin(a) * radius * (s == .off || s == .low ? 0.86 : 1), y: c.y - cos(a) * radius)
                }
                ZStack {
                    Circle().fill(LinearGradient(colors: [Color(66, 72, 78), Color(18, 20, 23)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .strokeBorder(LinearGradient(colors: [Color(210, 218, 222), Color(80, 88, 92)], startPoint: .top, endPoint: .bottom), lineWidth: 2.5)
                        .shadow(color: .black.opacity(0.7), radius: 4, y: 3)
                    Capsule().fill(Color(232, 238, 242)).frame(width: 3.5, height: 15).offset(y: -15)
                        .rotationEffect(.degrees(Self.angles[now]!))
                        .animation(.spring(duration: 0.25, bounce: 0.2), value: now)
                }
                .frame(width: 58, height: 58).position(c)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                let d = CGSize(width: v.location.x - c.x, height: v.location.y - c.y)
                guard hypot(d.width, d.height) > 24, d.height < 22 else { return }
                let a = atan2(d.width, -d.height) * 180 / .pi
                let nearest = Self.angles.min { abs($0.value - a) < abs($1.value - a) }!.key
                if nearest != cluster.memory.lights { turn(nearest) }
            }.onEnded { v in                    // a tap on the knob itself clicks one position on
                guard hypot(v.translation.width, v.translation.height) < 6, hypot(v.location.x - c.x, v.location.y - c.y) <= 24 else { return }
                turn(LightSwitch(rawValue: (cluster.memory.lights.rawValue + 1) % 4)!)
            })
        }
        .accessibilityElement()
        .accessibilityLabel("Light switch")
        .accessibilityValue(["off", "automatic", "position lights", "low beam"][now.rawValue])
        .accessibilityAdjustableAction { d in
            let n = now.rawValue + (d == .increment ? 1 : -1)
            if let s = LightSwitch(rawValue: n) { turn(s) }
        }
    }

    @ViewBuilder private func symbol(_ s: LightSwitch) -> some View {
        switch s {
        case .off: Text("0").font(.system(size: 13, weight: .bold))
        case .auto: Text("AUTO").font(.system(size: 9, weight: .bold))
        case .parking: Image(systemName: "parkinglight.fill").font(.system(size: 12))
        case .low: Image(systemName: "headlight.low.beam.fill").font(.system(size: 13))
        }
    }
}

/// Steering-wheel buttons for the centre display.
private struct KeyPad: View {
    let press: (Cluster.Key) -> Void
    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [Color(48, 53, 58), Color(20, 22, 25)], startPoint: .top, endPoint: .bottom))
                .strokeBorder(LinearGradient(colors: [Color(170, 178, 184), Color(60, 66, 70)], startPoint: .top, endPoint: .bottom), lineWidth: 1.5)
                .frame(width: 90, height: 90)
                .shadow(color: .black.opacity(0.6), radius: 3, y: 2)
            key("chevron.up", "Display up", .up, 0, -31)
            key("chevron.down", "Display down", .down, 0, 31)
            key("chevron.left", "Display left", .left, -31, 0)
            key("chevron.right", "Display right", .right, 31, 0)
            Button { press(.ok) } label: {
                Text("OK").font(.system(size: 12, weight: .bold)).frame(width: 32, height: 32)
                    .background(Circle().fill(Color(66, 72, 78)).strokeBorder(.black.opacity(0.5), lineWidth: 1)).contentShape(Circle())
            }
            .accessibilityLabel("Display OK")
        }
        .buttonStyle(.plain).foregroundStyle(Color(226, 234, 240))
    }
    private func key(_ icon: String, _ name: String, _ k: Cluster.Key, _ x: CGFloat, _ y: CGFloat) -> some View {
        Button { press(k) } label: {
            Image(systemName: icon).font(.system(size: 14, weight: .bold)).frame(width: 34, height: 34).contentShape(Rectangle())
        }
        .accessibilityLabel(name).offset(x: x, y: y)
    }
}
