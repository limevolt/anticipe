import SwiftUI
import SwiftData
import AnticipeEngine

@main
struct AnticipeApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @State private var model = AppModel.shared
    @AppStorage(PreferenceKey.onboardingDone) private var onboardingDone = false

    var body: some Scene {
        WindowGroup {
            root
                .preferredColorScheme(.dark)
                // A new day (midnight, time zone change) refreshes the plan without a restart.
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                    model.refresh()
                }
        }
        .modelContainer(Store.container)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.refresh() }
        }
    }

    @ViewBuilder
    private var root: some View {
        if !onboardingDone || model.access != .granted {
            OnboardingView(model: model) {
                onboardingDone = true
                model.refresh()
            }
        } else if model.forecast != nil {
            RootView(model: model)
        } else {
            Palette.background
                .ignoresSafeArea()
                .onAppear { model.refresh() }
        }
    }
}

/// Set up before the first screen: a tap on a notification can launch the app.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        Notifications.setUp()
        BackgroundRefresh.register()
        return true
    }
}
