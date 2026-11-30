import SwiftUI
import SwiftData
import AnticipeEngine

@main
struct AnticipeApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var model = AppModel()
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
        .modelContainer(for: CompletedTask.self)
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
        } else if let forecast = model.forecast {
            TodayView(forecast: forecast, today: model.today, model: model)
        } else {
            Palette.background
                .ignoresSafeArea()
                .onAppear { model.refresh() }
        }
    }
}
