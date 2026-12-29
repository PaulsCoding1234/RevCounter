import SwiftUI

/// Colours that follow the selected car.
struct Theme {
    let accent: Color                          // active gear letter, throttle bar
    let digits: Color
    let caption: Color
    let print: Color
    let readout: [Color]
    let background: [Color]
    let gaugeFace: [Color]
    let gaugeRim: [Color]
    let needle: [Color]
    let metalPedals: Bool

    static func theme(_ m: CarSpec.Model) -> Theme { m == .classicV8 ? classicV8 : ghibliSQ4 }

    static let classicV8 = Theme(
        accent: .needleBright, digits: Color(255, 178, 64), caption: Color(196, 150, 84), print: .print,
        readout: [Color(9, 7, 6), Color(19, 15, 12)],
        background: [Color(30, 25, 21), Color(17, 14, 12), Color(20, 20, 21)],
        gaugeFace: [Color(56, 44, 38), Color(28, 25, 25)],
        gaugeRim: [Color(226, 224, 216), Color(252, 251, 242), Color(214, 192, 164), Color(248, 220, 188), Color(226, 224, 216)],
        needle: [.needleDeep, .needleBright, .needleBright], metalPedals: false)

    static let ghibliSQ4 = Theme(
        accent: Color(255, 74, 66), digits: Color(236, 243, 255), caption: Color(150, 178, 224), print: Color(228, 235, 248),
        readout: [Color(12, 22, 58), Color(26, 52, 128)],
        background: [Color(17, 20, 23), Color(9, 10, 12), Color(21, 26, 29)],
        gaugeFace: [Color(18, 27, 56), Color(38, 68, 134)],
        gaugeRim: [Color(150, 172, 177), Color(247, 252, 255), Color(236, 246, 250), Color(120, 138, 140), Color(150, 172, 177)],
        needle: [Color(206, 34, 34), Color(240, 80, 72), Color(206, 34, 34)], metalPedals: true)
}

extension EnvironmentValues {
    @Entry var theme = Theme.classicV8
}
