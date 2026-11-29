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
    /// Today, in the iPhone's time zone.
    static func today(calendar: Calendar = .current) -> LocalDate {
        let c = calendar.dateComponents([.year, .month, .day], from: Date())
        return LocalDate(c.year ?? 2000, c.month ?? 1, c.day ?? 1)
    }
}

/// Fully fictional demo week, used until the app reads the Calendar.
enum DemoWeek {
    static func forecast(today: LocalDate) -> Forecast {
        let settings = ScheduleSettings(partnerCalendar: "Partner", remotePrefixes: ["FAR"])
        let d = { (offset: Int) in today.adding(days: offset) }
        let events = [
            CalendarEvent(id: "demo-1", title: "FAR 18-8", start: d(0), end: d(1), startTime: TimeOfDay(18), calendar: "Partner"),
            CalendarEvent(id: "demo-2", title: "10-18", start: d(2), calendar: "Partner"),
            CalendarEvent(id: "demo-3", title: "Off", start: d(3), calendar: "Partner"),
            CalendarEvent(id: "demo-4", title: "Saint-Nicolas", start: d(4), calendar: "Family"),
            CalendarEvent(id: "demo-5", title: "Flea market", start: d(5), calendar: "Family"),
        ]
        return Planner(schedule: settings, rules: settings.vocabulary.defaultRules)
            .forecast(today: today, days: 7, events: events)
    }
}
