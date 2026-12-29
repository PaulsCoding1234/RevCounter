import SwiftUI

@main
struct RevCounterApp: App {
    @State private var car = CarModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            DashboardView(car: car)
                .preferredColorScheme(.dark)
                .statusBarHidden()
                .persistentSystemOverlays(.hidden)
                .defersSystemGestures(on: .all)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { car.resume() } else if phase == .background { car.pause() }
        }
    }
}
