import SwiftUI

/// The four tabs of mockup v4: Today, Upcoming, Rules, Settings.
struct RootView: View {
    let model: AppModel

    var body: some View {
        TabView {
            Tab(String(localized: "Today"), systemImage: "sun.max") {
                TodayView(model: model)
            }
            Tab(String(localized: "Upcoming"), systemImage: "calendar") {
                UpcomingView(model: model)
            }
            .badge(model.forecast?.unsorted.count ?? 0)
            Tab(String(localized: "Rules"), systemImage: "checklist") {
                RulesView(model: model)
            }
            Tab(String(localized: "Settings"), systemImage: "gearshape") {
                SettingsView(model: model)
            }
        }
        .tint(Palette.me)
        // A tap on a notification opens the event it is about.
        .sheet(item: Binding(get: { model.openedEvent }, set: { model.openedEvent = $0 })) { event in
            EventDetailView(model: model, event: event)
        }
        // A tap on "who drops off?" asks right away.
        .modifier(DayLineActions(
            model: model,
            openEvent: Binding(get: { model.openedEvent }, set: { model.openedEvent = $0 }),
            deciding: Binding(get: { model.pendingDecision }, set: { model.pendingDecision = $0 })
        ))
    }
}
