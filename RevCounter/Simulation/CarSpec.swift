import Foundation

/// Everything that makes one car different from another, as plain data.
struct CarSpec: Identifiable {
    enum Model: String, CaseIterable { case classicV8, ghibliSQ4 }

    let id: Model
    let name: String
    let engine: EngineSpec
    let gearbox: GearboxSpec
    let chassis: ChassisSpec

    static func spec(_ m: Model) -> CarSpec { m == .classicV8 ? classicV8 : ghibliSQ4 }
}

typealias Curve = [(Double, Double)]

struct EngineSpec {
    var displacement: Double                   // m³
    var inertia: Double                        // kg·m², crank + flexplate + converter pump
    var manifoldVolume: Double                 // m³
    var throttleAreaMax: Double                // m²
    var throttleExponent: Double               // pedal progression
    var airFuelRatio: Double
    var efficiency: Double                     // indicated, at full load
    var redline: Double
    var volumetricEfficiency: Curve
    var warmIdle: Double
    var idleByTemperature: Curve               // °C → rpm
    var idleScale: Double                      // idle air relative to the 5.0 V8
    var frictionScale: Double
    var heatCapacity: Double                   // J/K
    var cooling: Double                        // radiator size relative to the V8's
    var vibration: Double                      // how much of it reaches the driver
    var turbo: TurboSpec?
}

struct TurboSpec {
    var maxPressureRatio: Double               // what the compressors can deliver
    var fullBoostFlow: Double                  // kg/s of air that spins them up fully
    var torqueLimit: Curve                     // rpm → N·m the wastegates are controlled to
}

struct GearboxSpec {
    var ratios: [Double]
    var finalDrive: Double
    var capacity: Double                       // clutch capacity at the input shaft, N·m
    var converterCapacity: Double              // N·m·s²
    var shiftTimeScale: Double
    var upshift: Curve                         // pedal → input rpm
    var downshift: Curve
}

struct ChassisSpec {
    var mass: Double                           // kg with driver
    var wheelRadius: Double                    // m
    var wheelInertia: Double
    var dragArea: Double                       // Cd·A
    var maxFrontBrake: Double                  // N
    var maxRearBrake: Double                   // N·m
    var rearWeight: Double                     // static share on the driven rear axle
    var allWheelDrive: Bool
    var drivelineLoss: Double                  // share of gearbox torque lost to friction
}

extension CarSpec {
    /// 5.0 litre cross-plane V8 saloon of the late seventies, rear-wheel drive.
    static let classicV8 = CarSpec(
        id: .classicV8, name: "Classic V8",
        engine: EngineSpec(
            displacement: 0.005, inertia: 0.38, manifoldVolume: 0.0055, throttleAreaMax: 0.0034,
            throttleExponent: 2.6, airFuelRatio: 14.2, efficiency: 0.365, redline: 6000,
            volumetricEfficiency: [(0, 0.55), (600, 0.62), (1000, 0.72), (2000, 0.83), (3000, 0.89), (3800, 0.90),
                                   (4600, 0.87), (5400, 0.80), (6000, 0.73), (7000, 0.55)],
            warmIdle: 650,
            idleByTemperature: [(-10, 1400), (18, 1250), (35, 1080), (50, 900), (65, 740), (80, 650)],
            idleScale: 1, frictionScale: 1, heatCapacity: 135_000, cooling: 1, vibration: 1, turbo: nil),
        gearbox: GearboxSpec(
            ratios: [4.714, 3.143, 2.106, 1.667, 1.285, 1.000, 0.839, 0.667], finalDrive: 2.65,
            capacity: 1150, converterCapacity: 0.0074, shiftTimeScale: 1,
            upshift: [(0, 1650), (0.15, 1850), (0.35, 2500), (0.6, 3700), (0.85, 5200), (1, 5750)],
            downshift: [(0, 960), (0.15, 1050), (0.35, 1300), (0.6, 1900), (0.85, 3000), (1, 3700)]),
        chassis: ChassisSpec(
            mass: 1680, wheelRadius: 0.325, wheelInertia: 3.2, dragArea: 0.70,
            maxFrontBrake: 11_000, maxRearBrake: 1_750, rearWeight: 0.50, allWheelDrive: false, drivelineLoss: 0))

    /// 2014 Maserati Ghibli S Q4: 2979 cc twin-turbo V6, 410 PS at 5500 rpm, 550 N·m from
    /// 1750 to 5000 rpm, ZF 8-speed, on-demand all-wheel drive, 0-100 km/h in 4.8 s, 284 km/h.
    /// Ratios, final drive and weight with driver are estimates; the rest is checked by the tests.
    static let ghibliSQ4 = CarSpec(
        id: .ghibliSQ4, name: "Ghibli S Q4",
        engine: EngineSpec(
            displacement: 0.002979, inertia: 0.24, manifoldVolume: 0.0045, throttleAreaMax: 0.0034,
            throttleExponent: 3.0, airFuelRatio: 13.2, efficiency: 0.345, redline: 6500,
            volumetricEfficiency: [(0, 0.55), (600, 0.66), (1000, 0.80), (1750, 0.93), (3000, 0.98), (4500, 1.0),
                                   (5500, 0.97), (6500, 0.88), (7500, 0.70)],
            warmIdle: 700,
            idleByTemperature: [(-10, 1450), (18, 1250), (35, 1100), (50, 930), (65, 780), (80, 700)],
            idleScale: 0.66, frictionScale: 1.0, heatCapacity: 115_000, cooling: 1.9, vibration: 0.8,
            turbo: TurboSpec(
                maxPressureRatio: 2.35, fullBoostFlow: 0.084,
                torqueLimit: [(0, 556), (5000, 556), (5500, 532), (6000, 482), (6500, 425), (7500, 300)])),
        gearbox: GearboxSpec(
            ratios: [4.714, 3.143, 2.106, 1.667, 1.285, 1.000, 0.839, 0.667], finalDrive: 2.80,
            capacity: 1500, converterCapacity: 0.0078, shiftTimeScale: 0.7,
            upshift: [(0, 1600), (0.15, 1800), (0.35, 2400), (0.6, 3700), (0.85, 5500), (1, 6250)],
            downshift: [(0, 1000), (0.15, 1080), (0.35, 1350), (0.6, 2000), (0.85, 3200), (1, 4000)]),
        chassis: ChassisSpec(
            mass: 1950, wheelRadius: 0.342, wheelInertia: 4.6, dragArea: 0.75,
            maxFrontBrake: 13_500, maxRearBrake: 2_100, rearWeight: 0.50, allWheelDrive: true, drivelineLoss: 0.14))
}
