import SwiftUI
import AnticipeEngine

@main
struct AnticipeApp: App {
    private let today = LocalDate.today()

    var body: some Scene {
        WindowGroup {
            TodayView(forecast: DemoWeek.forecast(today: today), today: today)
                .preferredColorScheme(.dark)
        }
    }
}

extension LocalDate {
    /// Aujourd'hui, dans le fuseau de l'iPhone.
    static func today(calendar: Calendar = .current) -> LocalDate {
        let c = calendar.dateComponents([.year, .month, .day], from: Date())
        return LocalDate(c.year ?? 2000, c.month ?? 1, c.day ?? 1)
    }
}

/// Semaine de démonstration, entièrement fictive, utilisée tant que l'app ne lit pas encore le Calendrier.
enum DemoWeek {
    static func forecast(today: LocalDate) -> Forecast {
        let settings = ScheduleSettings(partnerCalendar: "Elle", remotePrefixes: ["LOIN"])
        let d = { (offset: Int) in today.adding(days: offset) }
        let events = [
            CalendarEvent(id: "demo-1", title: "LOIN 18-8", start: d(0), end: d(1), startTime: TimeOfDay(18), calendar: "Elle"),
            CalendarEvent(id: "demo-2", title: "Récup", start: d(1), calendar: "Elle"),
            CalendarEvent(id: "demo-3", title: "10-18", start: d(2), calendar: "Elle"),
            CalendarEvent(id: "demo-4", title: "Congé", start: d(3), calendar: "Elle"),
            CalendarEvent(id: "demo-5", title: "Saint-Nicolas chez les parents", start: d(4), calendar: "Famille"),
            CalendarEvent(id: "demo-6", title: "Brocante", start: d(5), calendar: "Famille"),
        ]
        return Planner(schedule: settings, rules: DefaultRules.all)
            .forecast(today: today, days: 7, events: events)
    }
}
