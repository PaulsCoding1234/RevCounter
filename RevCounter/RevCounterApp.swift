import SwiftUI
import UIKit

@main
struct RevCounterApp: App {
    @UIApplicationDelegateAdaptor(Orientation.Delegate.self) private var delegate
    @State private var car = CarModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            Group {
                if let unit = car.headUnit { HeadUnitScreen(car: car, unit: unit) } else if let cluster = car.cluster { ClusterScreen(car: car, cluster: cluster) } else { DashboardView(car: car) }
            }
                .preferredColorScheme(.dark)
                .statusBarHidden()
                .persistentSystemOverlays(.hidden)
                .defersSystemGestures(on: .all)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { car.resume(); Orientation.apply(car.mode) } else if phase == .background { car.pause() }
        }
    }
}

/// The single gauges are upright, the full cluster and the touchscreen are wide.
@MainActor
enum Orientation {
    private static var mask = UIInterfaceOrientationMask.portrait

    static func apply(_ mode: GameMode) {
        mask = mode.isWide ? .landscape : .portrait
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            scene.windows.forEach { $0.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations() }
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask))
        }
    }

    final class Delegate: NSObject, UIApplicationDelegate {
        func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask { mask }
    }
}
