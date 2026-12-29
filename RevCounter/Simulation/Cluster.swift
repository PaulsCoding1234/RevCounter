import Foundation
import Observation

// MARK: - Vocabulary

enum DriveMode: String, Codable { case comfort, sport, ice }
enum LightSwitch: Int, Codable, CaseIterable { case off, auto, parking, low }
enum TurnSignal { case none, left, right }
enum Tone { case info, amber, red }

/// Everything that can go wrong. Each one can be triggered by the player.
enum Fault: String, CaseIterable, Codable {
    case engine, oil, coolant, battery, brakes, abs, esc, airbag, tyre, fuel, bulb, trunk, washer

    var tone: Tone {
        switch self {
        case .oil, .coolant, .battery, .brakes, .airbag, .trunk: .red
        default: .amber
        }
    }
    var symbol: String {
        switch self {
        case .engine: "engine.combustion.fill"
        case .oil: "oilcan.fill"
        case .coolant: "thermometer.and.liquid.waves"
        case .battery: "minus.plus.batteryblock.fill"
        case .brakes: "exclamationmark.brakesignal"
        case .abs: "abs.brakesignal"
        case .esc: "car.rear.and.tire.marks"
        case .airbag: "figure.seated.side.airbag.on"
        case .tyre: "exclamationmark.tirepressure"
        case .fuel: "fuelpump.fill"
        case .bulb: "lightbulb.fill"
        case .trunk: "car.side.rear.open.fill"
        case .washer: "windshield.front.and.fluid.and.spray"
        }
    }
    var title: String {
        switch self {
        case .engine: "Check engine"
        case .oil: "Low oil pressure"
        case .coolant: "Engine too hot"
        case .battery: "Battery not charging"
        case .brakes: "Brake system failure"
        case .abs: "ABS unavailable"
        case .esc: "ESC unavailable"
        case .airbag: "Airbag failure"
        case .tyre: "Tyre pressure low"
        case .fuel: "Fuel level low"
        case .bulb: "Check turn signal bulb"
        case .trunk: "Trunk open"
        case .washer: "Washer fluid low"
        }
    }
    var advice: String {
        switch self {
        case .engine: "Power reduced. Have engine serviced"
        case .oil: "Stop safely and switch engine off"
        case .coolant: "Stop safely and let engine idle"
        case .battery: "Have charging system serviced"
        case .brakes: "Stop safely. Contact dealer"
        case .abs: "Brake with care. Contact dealer"
        case .esc: "Drive with care. Contact dealer"
        case .airbag: "Have system serviced now"
        case .tyre: "Check rear left tyre"
        case .fuel: "Refuel soon"
        case .bulb: "Signal flashes at double speed"
        case .trunk: "Close trunk before driving"
        case .washer: "Refill washer reservoir"
        }
    }
    var name: String {
        switch self {
        case .engine: "Engine"
        case .oil: "Oil pressure"
        case .coolant: "Cooling"
        case .battery: "Charging"
        case .brakes: "Brakes"
        case .abs: "ABS"
        case .esc: "ESC"
        case .airbag: "Airbags"
        case .tyre: "Tyres"
        case .fuel: "Fuel level"
        case .bulb: "Signal bulbs"
        case .trunk: "Trunk"
        case .washer: "Washer fluid"
        }
    }
}

/// Lights printed into the two dials.
enum Lamp: String, CaseIterable {
    case engine, escOff, left, esc, abs, highBeam, security              // speedometer
    case stopStart, belt, position, right, lowBeam, brakes, airbag       // rev counter
}

struct Popup: Equatable {
    var symbol: String, title: String, detail: String, tone: Tone
    var seconds = 5.0
}

struct Trip: Codable, Equatable {
    var metres = 0.0, seconds = 0.0, litres = 0.0
    var averageSpeed: Double { seconds > 5 ? metres / seconds : 0 }      // m/s
    var consumption: Double { metres > 100 ? litres / metres * 100_000 : 0 }   // l/100 km
}

// MARK: - Centre display

enum Page: Int, CaseIterable {
    case speed, performance, vehicle, trip, economy, messages, settings
    var title: String {
        switch self {
        case .speed: "Speedometer"
        case .performance: "Performance"
        case .vehicle: "Vehicle info"
        case .trip: "Trip"
        case .economy: "Fuel economy"
        case .messages: "Messages"
        case .settings: "Screen setup"
        }
    }
    var views: Int {
        switch self {
        case .performance, .vehicle: 3
        case .trip: 2
        default: 1
        }
    }
}

enum Corner: String, Codable, CaseIterable {
    case lane, outside, clock, range, trip, none
    var name: String {
        switch self {
        case .lane: "Lane assist"
        case .outside: "Outside temp"
        case .clock: "Time"
        case .range: "Range"
        case .trip: "Trip A"
        case .none: "Empty"
        }
    }
}
enum ScreenColour: String, Codable, CaseIterable { case blue, red, carbon }
enum Outside: String, Codable, CaseIterable { case clock, day, night }

enum Setting: Int, CaseIterable {
    case units, upperLeft, upperRight, colour, brightness, outside, speedAlert, sweep, refuel, reset
    var name: String {
        switch self {
        case .units: "Units"
        case .upperLeft: "Upper left"
        case .upperRight: "Upper right"
        case .colour: "Screen colour"
        case .brightness: "Brightness"
        case .outside: "Outside"
        case .speedAlert: "Speed alert"
        case .sweep: "Needle sweep"
        case .refuel: "Refuel"
        case .reset: "Factory reset"
        }
    }
}

/// What survives between drives.
struct ClusterMemory: Codable {
    var odometer = 11_714_000.0                // m
    var fuel = 52.0                            // l
    var tripA = Trip(), tripB = Trip()
    var miles = false
    var upperLeft = Corner.lane, upperRight = Corner.outside
    var colour = ScreenColour.blue
    var brightness = 5                         // 1…5
    var outside = Outside.clock
    var speedAlert = 0                         // km/h, 0 = off
    var sweep = true
    var stopStart = false
    var lights = LightSwitch.auto
    var best100 = 0.0, best200 = 0.0
}

/// Counters the sound engine watches; every increase plays one sound.
struct Cues: Equatable {
    var tick: UInt32 = 0, tock: UInt32 = 0, click: UInt32 = 0, info: UInt32 = 0, warn: UInt32 = 0
    var horn = false
}

/// Figures shown on the centre display, refreshed about 12 times a second.
struct Readings: Equatable {
    var speed = 0                              // in the chosen unit
    var gear = "P"
    var fuel = 0.0                             // 0…1
    var coolant = 0.0                          // °C
    var oilTemp = 0, gearboxTemp = 0
    var oilPressure = 0.0, volts = 0.0
    var tyres = [2.3, 2.3, 2.4, 2.4]
    var boost = 0.0, power = 0, torque = 0
    var g = 0.0
    var peakG = 0.0
    var instant = 0.0, instantPerHour = true
    var range = 0
    var odometer = 0
}

// MARK: - Body computer

/// The electronics of the full-screen Ghibli: ignition, lights, signals, warnings, trip
/// computer, cruise control and the centre display. It sits between the driver and the
/// simulated drivetrain. No UI code, so the scripted tests can drive it too.
@Observable
final class Cluster {
    enum Display { case off, on, goodbye }

    static let tank = 80.0
    static let blink = 0.68                    // s per flash, about 88 a minute

    private(set) var memory: ClusterMemory
    private(set) var display = Display.off
    private(set) var popup: Popup?
    private(set) var faults: Set<Fault> = []
    private(set) var readings = Readings()
    private(set) var speedNeedle = 0.0         // km/h
    private(set) var signal = TurnSignal.none
    private(set) var hazard = false
    private(set) var flash = false             // signal lamps lit at this moment
    private(set) var highBeam = false
    private(set) var fog = false
    private(set) var mode = DriveMode.comfort
    private(set) var manual = false
    private(set) var escOff = false
    private(set) var parkingBrake = true
    private(set) var cruise: Double?           // m/s
    private(set) var bulbCheck = false
    private(set) var autoStopped = false       // engine resting at a stop, see `stopStart`
    private(set) var night = false
    private(set) var securityBlink = false
    private(set) var page = Page.speed
    private(set) var view = 0
    private(set) var row = 0
    private(set) var drive = Trip()            // since the engine was started
    private(set) var time100 = 0.0   // acceleration timer
    private(set) var time200 = 0.0
    private(set) var running = 0.0
    private(set) var timing = false

    /// Set while the driver's own start is under way, so only that brings the belt reminder.
    @ObservationIgnored var beltDue = false
    @ObservationIgnored private(set) var cues = Cues()

    @ObservationIgnored private var queue: [Popup] = []
    @ObservationIgnored private var popupClock = 0.0
    @ObservationIgnored private var powerClock = 0.0
    @ObservationIgnored private var goodbyeClock = 0.0
    @ObservationIgnored private var sweepClock = 10.0
    @ObservationIgnored private var flashClock = 0.0
    @ObservationIgnored private var flashOver = false
    @ObservationIgnored private var beamFlash = 0.0
    @ObservationIgnored private var slowClock = 1.0
    @ObservationIgnored private var securityClock = 0.0
    @ObservationIgnored private var signalMetres = 0.0
    @ObservationIgnored private var needleVelocity = 0.0
    @ObservationIgnored private var cruiseSum = 0.0
    @ObservationIgnored private var cruiseThrottle = 0.0
    @ObservationIgnored private var stoppedFor = 0.0
    @ObservationIgnored private var movedSinceStop = false
    @ObservationIgnored private var heat = 0.0          // slow effects of faults
    @ObservationIgnored private var leak = 0.0
    @ObservationIgnored private var gearboxTemp = Engine.ambientTemp
    @ObservationIgnored private var tyreHeat = 0.0
    @ObservationIgnored private var averageUse = 13.0               // l/100 km, for the range
    @ObservationIgnored private var smoothBoost = 0.0
    @ObservationIgnored private var smoothTorque = 0.0
    @ObservationIgnored private var smoothUse = 0.0
    @ObservationIgnored private var peakG = 0.0
    @ObservationIgnored private var alerted = false
    @ObservationIgnored private var trunkWarned = false
    @ObservationIgnored private var fuelWarned = false
    @ObservationIgnored private var timerArmed = false
    @ObservationIgnored private var foot = 0.0

    init(memory: ClusterMemory = ClusterMemory()) {
        self.memory = memory
        night = isNight
    }

    /// A car this cluster belongs to, parked in P.
    func makeCar() -> Drivetrain {
        var d = Drivetrain(spec: .ghibliSQ4)
        d.transmission.select(.park)
        return d
    }

    // MARK: Derived state

    var power: Bool { display == .on }
    var lowBeam: Bool { power && (memory.lights == .low || (memory.lights == .auto && night)) }
    var positionLights: Bool { memory.lights == .parking || memory.lights == .low || (power && memory.lights == .auto && night) }
    /// Dial lighting comes on with the outside lights.
    var illuminated: Bool { positionLights }
    var brightness: Double { 0.35 + 0.65 * Double(memory.brightness - 1) / 4 }
    var unit: String { memory.miles ? "mph" : "km/h" }
    func distance(_ metres: Double) -> Double { memory.miles ? metres / 1609.344 : metres / 1000 }
    var distanceUnit: String { memory.miles ? "mi" : "km" }

    private var isNight: Bool {
        switch memory.outside {
        case .day: return false
        case .night: return true
        case .clock:
            let hour = Calendar.current.component(.hour, from: Date())
            return hour >= 20 || hour < 7
        }
    }

    func isLit(_ lamp: Lamp, engineRunning: Bool, beltLamp: Bool) -> Bool {
        switch lamp {
        case .left: return flash && (hazard || signal == .left)
        case .right: return flash && (hazard || signal == .right)
        case .position: return positionLights || (power && bulbCheck)
        case .security: return power ? bulbCheck : securityBlink
        default: break
        }
        guard power else { return false }
        if bulbCheck { return true }
        switch lamp {
        case .engine: return faults.contains(.engine) || !engineRunning && !autoStopped
        case .escOff: return escOff
        case .esc: return faults.contains(.esc)
        case .abs: return faults.contains(.abs)
        case .highBeam: return highBeam || beamFlash > 0
        case .stopStart: return autoStopped
        case .belt: return beltLamp
        case .lowBeam: return lowBeam
        case .brakes: return faults.contains(.brakes) || parkingBrake
        case .airbag: return faults.contains(.airbag)
        default: return false
        }
    }

    // MARK: Ignition

    func pressStart(_ d: inout Drivetrain) {
        cues.click += 1
        if !power {
            powerOn()
            if foot > 0.12 { crank(&d) } else {
                show(Popup(symbol: "engine.combustion", title: "Press brake pedal", detail: "and push button to start engine", tone: .info))
            }
        } else if autoStopped || d.engine.state != .off {
            if abs(d.speed) > 1.5 {
                show(Popup(symbol: "power", title: "Vehicle moving", detail: "Hold button to stop engine", tone: .amber))
                cues.info += 1
            } else {
                switchOff(&d)
            }
        } else if foot > 0.12 {
            crank(&d)
        } else {
            switchOff(&d)
        }
    }

    /// Holding the button stops the engine even on the move.
    func holdStart(_ d: inout Drivetrain) {
        guard d.engine.state != .off, abs(d.speed) > 1.5 else { return }
        d.engine.stop()
        cancelCruise()
        show(Popup(symbol: "power", title: "Engine stopped", detail: "Steering and brakes need more force", tone: .red))
        cues.warn += 1
    }

    private func powerOn() {
        display = .on
        powerClock = 0
        bulbCheck = true
        if memory.sweep { sweepClock = 0 }
        popup = nil
        queue = []
    }

    private func crank(_ d: inout Drivetrain) {
        guard d.transmission.selector == .park || d.transmission.selector == .neutral else {
            return refuse("Shift to P or N", "to start engine")
        }
        guard memory.fuel > 0.05 else { return refuse("Fuel tank empty", "Refuel in Screen setup") }
        autoStopped = false
        beltDue = true
        drive = Trip()
        peakG = 0
        d.engine.start()
    }

    private func switchOff(_ d: inout Drivetrain) {
        d.engine.stop()
        d.transmission.select(.park)
        manual = false
        d.transmission.manual = false
        parkingBrake = true
        autoStopped = false
        cancelCruise()
        popup = nil
        queue = []
        highBeam = false
        signal = .none
        display = .goodbye
        goodbyeClock = 4.5
        if memory.lights == .low || memory.lights == .parking { cues.warn += 1 }
    }

    // MARK: Gear lever

    func select(_ s: Transmission.Selector, _ d: inout Drivetrain) {
        cues.click += 1
        guard power else { return }
        let old = d.transmission.selector
        if s == .drive && old == .drive { return setManual(false, &d) }
        guard s != old else { return }
        if s == .park && abs(d.speed) > 1 { return refuse("Vehicle speed too high", "Stop to engage P") }
        if s == .reverse && d.speed > 2 { return refuse("Vehicle speed too high", "Stop to engage R") }
        if s == .drive && d.speed < -2 { return refuse("Vehicle speed too high", "Stop to engage D") }
        if old == .park && foot < 0.05 { return refuse("Press brake pedal", "to shift out of P") }
        d.transmission.select(s)
        setManual(false, &d)
        if s == .park { parkingBrake = true }
        if s != .drive { cancelCruise() }
    }

    func toggleManual(_ d: inout Drivetrain) {
        cues.click += 1
        guard power, d.transmission.selector == .drive else { return }
        setManual(!manual, &d)
    }

    private func setManual(_ on: Bool, _ d: inout Drivetrain) {
        if manual != on { manual = on }
        d.transmission.manual = on
    }

    func paddle(_ direction: Int, _ d: inout Drivetrain) {
        cues.click += 1
        guard power else { return }
        d.transmission.paddle(direction)
    }

    // MARK: Drive modes and assistance

    /// Pressing the active mode's button returns to Comfort, as in the car.
    func press(_ m: DriveMode, _ d: inout Drivetrain) {
        cues.click += 1
        guard power else { return }
        mode = mode == m ? .comfort : m
        d.transmission.program = mode == .sport ? .sport : mode == .ice ? .economy : .standard
        switch mode {
        case .comfort: show(Popup(symbol: "car.side", title: "Comfort", detail: "Quiet exhaust, soft shifts", tone: .info, seconds: 2.5))
        case .sport: show(Popup(symbol: "flag.checkered", title: "Sport", detail: "Exhaust valves open, fast shifts", tone: .info, seconds: 2.5))
        case .ice: show(Popup(symbol: "snowflake", title: "I.C.E.", detail: "Increased Control and Efficiency", tone: .info, seconds: 2.5))
        }
    }

    func toggleESC(_ d: inout Drivetrain) {
        cues.click += 1
        guard power else { return }
        escOff.toggle()
        d.tractionControl = !escOff
        show(Popup(symbol: "car.rear.and.tire.marks", title: escOff ? "ESC off" : "ESC on",
                   detail: escOff ? "Wheels can spin freely" : "Stability control active", tone: escOff ? .amber : .info, seconds: 3))
        if escOff { cues.info += 1 }
    }

    func toggleStopStart() {
        cues.click += 1
        guard power else { return }
        memory.stopStart.toggle()
        show(Popup(symbol: "autostartstop", title: memory.stopStart ? "Stop/Start on" : "Stop/Start off",
                   detail: memory.stopStart ? "Engine rests at a standstill" : "Engine keeps running", tone: .info, seconds: 3))
    }

    func toggleParkingBrake(_ d: inout Drivetrain) {
        cues.click += 1
        guard power else { return }
        if parkingBrake && foot < 0.05 { return refuse("Press brake pedal", "to release parking brake") }
        if !parkingBrake && abs(d.speed) > 1.5 { return refuse("Vehicle speed too high", "Use the brake pedal") }
        parkingBrake.toggle()
    }

    func toggleCruise(_ d: inout Drivetrain) {
        cues.click += 1
        guard power else { return }
        if cruise != nil { return cancelCruise() }
        guard d.engine.isRunning, d.transmission.selector == .drive, d.speed > 30 / 3.6 else {
            return refuse("Cruise control", "Available in D above 30 km/h")
        }
        cruise = d.speed
        cruiseSum = max(0.2, d.engine.throttlePlate)
        cruiseThrottle = cruiseSum
    }

    private func cancelCruise() {
        if cruise != nil { cruise = nil }
        cruiseThrottle = 0
    }

    // MARK: Lights, signals, horn

    func turnLights(to s: LightSwitch) {
        guard s != memory.lights else { return }
        cues.click += 1
        memory.lights = s
        if !lowBeam { highBeam = false; fog = false }
    }

    func toggleHighBeam() {
        cues.click += 1
        guard power else { return }
        if lowBeam { highBeam.toggle() } else { beamFlash = 0.5 }     // headlamp flasher
    }

    func toggleFog() {
        cues.click += 1
        guard power, positionLights else { return }
        fog.toggle()
    }

    func signal(_ s: TurnSignal) {
        guard power else { cues.click += 1; return }
        signal = signal == s ? .none : s
        signalMetres = 0
        restartFlash()
    }

    /// Works with the ignition off too.
    func toggleHazard() {
        cues.click += 1
        hazard.toggle()
        restartFlash()
    }

    private func restartFlash() {
        flashClock = 0
        let on = hazard || signal != .none
        if on { cues.tick += 1 }
        flash = on
    }

    func horn(_ on: Bool) { cues.horn = on }

    // MARK: Warnings

    /// Tapping a light on a dial works the thing behind it, or breaks and repairs it.
    func tap(_ lamp: Lamp, _ d: inout Drivetrain) {
        switch lamp {
        case .engine: toggle(.engine)
        case .escOff: toggleESC(&d)
        case .left: signal(.left)
        case .right: signal(.right)
        case .esc: toggle(.esc)
        case .abs: toggle(.abs)
        case .highBeam: toggleHighBeam()
        case .stopStart: toggleStopStart()
        case .position: turnLights(to: memory.lights == .parking ? .off : .parking)
        case .lowBeam: turnLights(to: memory.lights == .low ? .off : .low)
        case .brakes: toggle(.brakes)
        case .airbag: toggle(.airbag)
        case .security:
            cues.click += 1
            show(Popup(symbol: "key.fill", title: "Key recognised", detail: "Immobiliser off", tone: .info, seconds: 3))
        case .belt: break                      // handled together with its chime
        }
    }

    func toggle(_ f: Fault) {
        if !power { powerOn() }
        if faults.contains(f) {
            faults.remove(f)
            cues.click += 1
            if f == .fuel { memory.fuel = Self.tank }
            show(Popup(symbol: "checkmark.circle", title: f.name + " OK", detail: "Message cleared", tone: .info, seconds: 2.5))
        } else {
            if f == .fuel { memory.fuel = 8 }
            raise(f)
        }
    }

    private func raise(_ f: Fault) {
        faults.insert(f)
        warn(f)
    }

    private func warn(_ f: Fault) {
        show(Popup(symbol: f.symbol, title: f.title, detail: f.advice, tone: f.tone, seconds: f.tone == .red ? 7 : 5))
        if f.tone == .red { cues.warn += 1 } else { cues.info += 1 }
    }

    private func refuse(_ title: String, _ detail: String) {
        show(Popup(symbol: "exclamationmark.circle", title: title, detail: detail, tone: .amber, seconds: 3.5))
        cues.info += 1
    }

    /// Newest first; an interrupted warning comes back afterwards, small notes do not.
    private func show(_ p: Popup) {
        if let old = popup, old.tone != .info, p.tone != .info, old != p, popupClock > 1, queue.count < 4 { queue.append(old) }
        popup = p
        popupClock = p.seconds
    }

    func dismissPopup() {
        popup = queue.isEmpty ? nil : queue.removeFirst()
        popupClock = popup?.seconds ?? 0
    }

    // MARK: Display controls

    enum Key { case left, right, up, down, ok }

    func press(_ key: Key) {
        cues.click += 1
        guard power else { return }
        if popup != nil { return dismissPopup() }
        switch key {
        case .left, .right:
            let n = Page.allCases.count
            open(Page(rawValue: (page.rawValue + (key == .right ? 1 : n - 1)) % n)!)
        case .up, .down:
            let step = key == .down ? 1 : -1, rows = rowCount
            if rows > 0 { row = (row + step + rows) % rows } else { view = (view + step + page.views) % page.views }
        case .ok:
            switch page {
            case .settings: change(Setting.allCases[row])
            case .trip: if view == 0 { memory.tripA = Trip() } else { memory.tripB = Trip() }
            case .performance: (time100, time200, running, peakG) = (0, 0, 0, 0)
            default: break
            }
        }
    }

    /// Rows that can be stepped through on the current page.
    var rowCount: Int { page == .settings ? Setting.allCases.count : 0 }

    func open(_ p: Page) {
        page = p
        view = 0
        row = 0
    }

    func nextView() { cues.click += 1; view = (view + 1) % page.views }

    func pick(_ s: Setting) {
        cues.click += 1
        row = s.rawValue
        change(s)
    }

    func cycleCorner(left: Bool) {
        cues.click += 1
        change(left ? .upperLeft : .upperRight)
    }

    private func change(_ s: Setting) {
        func next<T: CaseIterable & Equatable>(_ v: T) -> T {
            let all = Array(T.allCases)
            return all[(all.firstIndex(of: v)! + 1) % all.count]
        }
        switch s {
        case .units: memory.miles.toggle()
        case .upperLeft: memory.upperLeft = next(memory.upperLeft)
        case .upperRight: memory.upperRight = next(memory.upperRight)
        case .colour: memory.colour = next(memory.colour)
        case .brightness: memory.brightness = memory.brightness % 5 + 1
        case .outside: memory.outside = next(memory.outside); night = isNight
        case .speedAlert:
            let steps = [0, 50, 80, 100, 120, 130]
            memory.speedAlert = steps[((steps.firstIndex(of: memory.speedAlert) ?? 0) + 1) % steps.count]
        case .sweep: memory.sweep.toggle(); if memory.sweep { sweepClock = 0 }
        case .refuel:
            memory.fuel = Self.tank
            fuelWarned = false
            faults.remove(.fuel)
            show(Popup(symbol: "fuelpump.fill", title: "Tank full", detail: "80 litres", tone: .info, seconds: 2.5))
        case .reset:
            let keep = memory
            memory = ClusterMemory()
            memory.odometer = keep.odometer
            memory.fuel = keep.fuel
            night = isNight
            show(Popup(symbol: "arrow.counterclockwise", title: "Settings restored", detail: "Trips cleared", tone: .info, seconds: 2.5))
        }
    }

    func value(_ s: Setting) -> String {
        switch s {
        case .units: unit
        case .upperLeft: memory.upperLeft.name
        case .upperRight: memory.upperRight.name
        case .colour: memory.colour.rawValue.capitalized
        case .brightness: "\(memory.brightness) of 5"
        case .outside: memory.outside == .clock ? "By time of day" : memory.outside.rawValue.capitalized
        case .speedAlert: memory.speedAlert == 0 ? "Off" : "\(memory.speedAlert) km/h"
        case .sweep: memory.sweep ? "On" : "Off"
        case .refuel: "\(Int(memory.fuel)) of 80 l"
        case .reset: "Press OK"
        }
    }

    // MARK: Between pedals and powertrain

    /// Throttle the engine is given for a pedal position in the current mode.
    func throttle(_ pedal: Double, _ d: Drivetrain) -> Double {
        var t: Double
        switch mode {
        case .comfort: t = pow(pedal, 1.15)
        case .sport: t = pow(pedal, 0.80)
        case .ice: t = pedal > 0.97 ? 1 : 0.85 * pow(pedal, 1.3)
        }
        t = max(t, cruiseThrottle)
        let geared = d.transmission.selector == .drive || d.transmission.selector == .reverse
        if d.transmission.selector == .reverse { t *= 0.6 }
        if faults.contains(.engine) { t = min(t, geared ? 0.42 : 0.2) }
        return t
    }

    func brake(_ pedal: Double) -> Double { parkingBrake ? max(pedal, 0.8) : pedal }

    /// What the rev counter should point at: the engine, or the greeting sweep.
    func tach(_ rpm: Double) -> Double {
        sweepClock < 1.7 && rpm < 400 ? 8000 * sweepShape : rpm
    }
    private var sweepShape: Double { smoothstep(0.05, 0.75, sweepClock) * (1 - smoothstep(0.85, 1.6, sweepClock)) }

    // MARK: Every frame

    func step(_ dt: Double, _ d: inout Drivetrain, pedal: Double, foot newFoot: Double) {
        foot = newFoot
        let engineOn = d.engine.isRunning, speed = abs(d.speed)
        sweepClock += dt
        beamFlash = max(0, beamFlash - dt)

        switch display {
        case .on:
            powerClock += dt
            if bulbCheck && powerClock > 2.4 && d.engine.state != .cranking { bulbCheck = false }
        case .goodbye:
            goodbyeClock -= dt
            if goodbyeClock <= 0 { display = .off }
        case .off:
            securityClock += dt
            let on = securityClock.truncatingRemainder(dividingBy: 2) < 0.12
            if on != securityBlink { securityBlink = on }
        }
        if popup != nil, display == .on {
            popupClock -= dt
            if popupClock <= 0 { dismissPopup() }
        }

        stepSignals(dt, metres: speed * dt)
        stepNeedle(dt, d)
        stepHelpers(dt, &d, pedal: pedal, speed: speed)
        stepTrip(dt, d, engineOn: engineOn, speed: speed)
        stepTimer(dt, d)

        slowClock += dt
        if slowClock > 0.08 { publish(d, dt: slowClock); slowClock = 0 }
        checkLimits(&d, speed: speed)
    }

    private func stepSignals(_ dt: Double, metres: Double) {
        guard hazard || signal != .none else {
            if flash { flash = false }
            return
        }
        // A dead bulb makes the relay race.
        let period = faults.contains(.bulb) && !hazard ? Self.blink / 2 : Self.blink
        flashClock += dt
        if flashClock >= period { flashClock -= period }
        let on = flashClock < period / 2
        if on != flash {
            flash = on
            if on { cues.tick += 1 } else { cues.tock += 1 }
        }
        if signal != .none && !hazard {
            signalMetres += metres
            if signalMetres > 1600 {
                signalMetres = 0
                show(Popup(symbol: "arrow.left.arrow.right", title: "Turn signal on", detail: "Switch off if not needed", tone: .amber))
                cues.info += 1
            }
        }
    }

    private func stepNeedle(_ dt: Double, _ d: Drivetrain) {
        let target = sweepClock < 1.7 && d.indicatedSpeed < 0.5 ? 310 * sweepShape : power ? d.indicatedSpeed * 3.6 : 0
        // Fixed small steps keep the spring stable at any frame rate.
        for _ in 0..<4 {
            needleVelocity += ((target - speedNeedle) * 420 - needleVelocity * 34) * dt / 4
            let next = speedNeedle + needleVelocity * dt / 4
            if abs(next - speedNeedle) > 1e-4 { speedNeedle = next.clamped(0, 316) }
        }
    }

    private func stepHelpers(_ dt: Double, _ d: inout Drivetrain, pedal: Double, speed: Double) {
        let geared = d.transmission.selector == .drive || d.transmission.selector == .reverse
        // The parking brake lets go by itself when you drive off.
        if parkingBrake && geared && d.engine.isRunning && pedal > 0.04 { parkingBrake = false }

        if let goal = cruise {
            if foot > 0.05 || !d.engine.isRunning || d.transmission.selector != .drive { cancelCruise() } else {
                let error = (goal - d.speed).clamped(-4, 4)
                cruiseSum = (cruiseSum + error * 0.05 * dt).clamped(0, 0.8)
                cruiseThrottle = (cruiseSum + error * 0.10).clamped(0, 0.85)
            }
        }

        // Stop/Start
        if speed > 10 / 3.6 { movedSinceStop = true }
        let resting = memory.stopStart && mode != .sport && movedSinceStop && speed < 0.05 && foot > 0.1
            && d.transmission.selector == .drive && d.engine.isRunning && d.engine.coolantTemp > 60
        stoppedFor = resting ? stoppedFor + dt : 0
        if stoppedFor > 0.9 {
            d.engine.stop()
            autoStopped = true
            movedSinceStop = false
        }
        if autoStopped && d.engine.state == .off && (foot < 0.04 || pedal > 0.02 || !memory.stopStart || mode == .sport)
            && d.transmission.selector != .park { d.engine.start() }
        if autoStopped && d.engine.isRunning { autoStopped = false }
    }

    private func stepTrip(_ dt: Double, _ d: Drivetrain, engineOn: Bool, speed: Double) {
        let metres = speed * dt, litres = d.engine.fuelRate / 0.745 * dt
        if metres > 0.0001 || litres > 0 {
            memory.odometer += metres
            memory.fuel = max(0, memory.fuel - litres)
            for path in [\ClusterMemory.tripA, \ClusterMemory.tripB] {
                memory[keyPath: path].metres += metres
                memory[keyPath: path].litres += litres
                if engineOn { memory[keyPath: path].seconds += dt }
            }
            drive.metres += metres
            drive.litres += litres
            if engineOn { drive.seconds += dt }
        }
        if speed > 3 {
            let now = (d.engine.fuelRate / 0.745 / speed * 100_000).clamped(3, 60)
            averageUse += (now - averageUse) * min(1, metres / 8000)
        }
    }

    private func stepTimer(_ dt: Double, _ d: Drivetrain) {
        if abs(d.speed) < 0.05 {
            timerArmed = d.transmission.selector == .drive
            if timing { timing = false }
        } else if timerArmed && d.speed > 0.3 && d.engine.throttlePlate > 0.3 {
            timerArmed = false
            timing = true
            (running, time100, time200) = (0, 0, 0)
        } else if d.speed > 0.6 { timerArmed = false }
        guard timing else { return }
        running += dt
        if time100 == 0 && d.speed >= 100 / 3.6 {
            time100 = running
            if memory.best100 == 0 || running < memory.best100 { memory.best100 = running }
        }
        if d.speed >= 200 / 3.6 {
            time200 = running
            if memory.best200 == 0 || running < memory.best200 { memory.best200 = running }
            timing = false
        }
        if d.engine.throttlePlate < 0.15 || running > 90 { timing = false }
    }

    private func checkLimits(_ d: inout Drivetrain, speed: Double) {
        guard power else { return }
        if memory.fuel < 10 && !fuelWarned { fuelWarned = true; if !faults.contains(.fuel) { raise(.fuel) } }
        if memory.fuel >= 10 { fuelWarned = false; if faults.contains(.fuel) { faults.remove(.fuel) } }
        if memory.fuel <= 0 && d.engine.isRunning {
            d.engine.stop()
            refuse("Fuel tank empty", "Refuel in Screen setup")
        }
        if memory.speedAlert > 0 {
            let kmh = speed * 3.6
            if kmh > Double(memory.speedAlert) + 1 && !alerted {
                alerted = true
                refuse("Speed alert", "Above \(memory.speedAlert) km/h")
            } else if kmh < Double(memory.speedAlert) - 4 { alerted = false }
        }
        if faults.contains(.trunk) && speed > 2.5 && !trunkWarned { trunkWarned = true; warn(.trunk) }
        if speed < 0.5 { trunkWarned = false }
        let dark = isNight
        if dark != night { night = dark }
    }

    /// Temperatures, pressures and everything else the display shows.
    private func publish(_ d: Drivetrain, dt: Double) {
        let e = d.engine, on = e.isRunning, rpm = d.rpm, speed = abs(d.speed)
        heat += ((faults.contains(.coolant) ? 36 : 0) - heat) * min(1, dt / 9)
        leak += ((faults.contains(.tyre) ? 1.35 : 0) - leak) * min(1, dt / 6)
        let load = abs(e.indicatedTorque) / 550
        let gearboxGoal = on ? min(e.coolantTemp, 82) + 14 * load : Engine.ambientTemp
        gearboxTemp += (gearboxGoal - gearboxTemp) * min(1, dt / (on ? 60 : 2000))
        tyreHeat += ((speed / 40).clamped(0, 1) - tyreHeat) * min(1, dt / 90)
        smoothBoost += (max(0, e.manifoldPressure / Engine.ambientPressure - 1) - smoothBoost) * min(1, dt / 0.10)
        smoothTorque += ((on ? max(0, e.indicatedTorque - e.frictionTorque) : 0) - smoothTorque) * min(1, dt / 0.10)
        smoothUse += (e.fuelRate / 0.745 - smoothUse) * min(1, dt / 0.6)       // l/s
        let g = d.acceleration / 9.81
        if speed > 1 { peakG = max(peakG, abs(g)) }

        var r = Readings()
        let shown = d.indicatedSpeed * 3.6 * (memory.miles ? 0.621371 : 1)
        r.speed = Int(shown.rounded())
        switch d.transmission.selector {
        case .park: r.gear = "P"
        case .reverse: r.gear = "R"
        case .neutral: r.gear = "N"
        case .drive: r.gear = (manual ? "M" : "D") + "\(d.transmission.gear)"
        }
        r.fuel = (memory.fuel / Self.tank * 200).rounded() / 200
        r.coolant = (e.coolantTemp + heat).rounded()
        r.oilTemp = Int(e.oilTemp + heat * 0.8)
        r.gearboxTemp = Int(gearboxTemp)
        let thick = 1 + 0.9 * (1 - e.warmth)
        let pressure = on ? min(6.2, (1.1 + 3.6 * min(1, rpm / 5000)) * thick) : 0
        r.oilPressure = ((faults.contains(.oil) ? pressure * 0.12 : pressure) * 10).rounded() / 10
        r.volts = faults.contains(.battery) ? 11.7 : on ? 14.2 : 12.5
        r.tyres = [2.3, 2.3, 2.4, 2.4].enumerated().map { i, p in
            ((p + 0.28 * tyreHeat - (i == 2 ? leak : 0)) * 10).rounded() / 10
        }
        r.boost = (smoothBoost * 50).rounded() / 50
        r.torque = Int(smoothTorque / 5) * 5
        r.power = Int(smoothTorque * rpm * .pi / 30 / 735.5)
        r.g = (g * 50).rounded() / 50
        r.peakG = (peakG * 100).rounded() / 100
        r.instantPerHour = speed < 2
        r.instant = ((r.instantPerHour ? smoothUse * 3600 : min(60, smoothUse / speed * 100_000)) * 10).rounded() / 10
        r.range = Int(memory.fuel / max(5, averageUse) * 100 / 10) * 10
        r.odometer = Int(distance(memory.odometer))
        if r != readings { readings = r }
    }
}
