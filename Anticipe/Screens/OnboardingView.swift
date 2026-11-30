import SwiftUI
import UserNotifications
import AnticipeEngine

/// First launch (mockup: three onboarding steps and the access-denied screen):
/// calendar access, the other parent's calendar, then reminders.
struct OnboardingView: View {
    let model: AppModel
    let onFinish: @MainActor () -> Void

    private enum Step { case calendar, partnerCalendar, reminders }

    @State private var step: Step = .calendar
    @State private var calendars: [CalendarReader.CalendarInfo] = []
    @State private var shiftCounts: [String: Int] = [:]
    @AppStorage(PreferenceKey.partnerCalendarID) private var partnerCalendarID = ""
    @Environment(\.openURL) private var openURL

    var body: some View {
        if step == .calendar && model.access == .denied {
            accessDenied
        } else if step == .calendar {
            calendarStep
        } else if step == .partnerCalendar {
            partnerCalendarStep
        } else {
            remindersStep
        }
    }

    // MARK: - Steps

    private var calendarStep: some View {
        StepScreen(
            step: (0, 3),
            systemImage: "calendar",
            title: String(localized: "Your calendar"),
            message: String(localized: "Anticipe reads the calendar you share with her, and tells you what to do ahead of time.")
        ) {
            VStack(spacing: Spacing.m) {
                AssuranceLine(systemImage: "lock", text: String(localized: "Nothing leaves this phone"))
                AssuranceLine(systemImage: "iphone", text: String(localized: "No account, no server, open source"))
            }
        } actions: {
            PrimaryButton(title: String(localized: "Allow calendar access")) {
                Task {
                    await model.requestAccess()
                    if model.access == .granted { step = .partnerCalendar }
                }
            }
        }
    }

    private var partnerCalendarStep: some View {
        StepScreen(
            step: (1, 3),
            systemImage: "person",
            title: String(localized: "Her calendar"),
            message: String(localized: "Where does she write down her shifts?")
        ) {
            Group {
                if calendars.isEmpty {
                    VStack(spacing: Spacing.m) {
                        Text(String(localized: "No calendar found on this iPhone. Add the shared calendar in the Calendar app, then try again."))
                            .font(.detail)
                            .foregroundStyle(Palette.textSecondary)
                            .multilineTextAlignment(.center)
                        SecondaryButton(title: String(localized: "Try again"), expands: true, height: Metrics.compactButtonHeight) {
                            loadCalendars()
                        }
                    }
                } else {
                    VStack(spacing: 0) {
                        ForEach(calendars) { calendar in
                            let count = shiftCounts[calendar.id, default: 0]
                            SelectionRow(
                                title: calendar.title,
                                detail: count > 0 ? String(localized: "\(count) shifts found") : nil,
                                isSelected: partnerCalendarID == calendar.id
                            ) {
                                partnerCalendarID = calendar.id
                            }
                            if calendar != calendars.last {
                                Divider().overlay(Palette.separator)
                            }
                        }
                    }
                    .padding(.horizontal, Spacing.l)
                    .background(RoundedRectangle(cornerRadius: Radius.card).fill(Palette.surface))
                }
            }
            .onAppear(perform: loadCalendars)
        } actions: {
            PrimaryButton(title: String(localized: "Continue")) {
                step = .reminders
            }
            .disabled(partnerCalendarID.isEmpty)
            .opacity(partnerCalendarID.isEmpty ? 0.5 : 1)
        }
    }

    private var remindersStep: some View {
        StepScreen(
            step: (2, 3),
            systemImage: "bell.badge",
            title: String(localized: "Insistent reminders"),
            message: String(localized: "Three levels, so you never forget again.")
        ) {
            VStack(spacing: 0) {
                ForEach([AlertLevel.normal, .urgent, .alarm], id: \.self) { level in
                    ListRow(title: level.label, detail: level.explanation, systemImage: level.systemImage)
                }
            }
        } actions: {
            PrimaryButton(title: String(localized: "Allow reminders")) {
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in
                    Task { @MainActor in onFinish() }
                }
            }
            SecondaryButton(title: String(localized: "Later"), expands: true, height: Metrics.compactButtonHeight) {
                onFinish()
            }
        }
    }

    private var accessDenied: some View {
        StepScreen(
            systemImage: "calendar",
            title: String(localized: "Access denied"),
            message: String(localized: "Without a calendar, there is nothing to remind you of. Allow it in Settings, and Anticipe will pick up from here.")
        ) {
            AssuranceLine(systemImage: "slider.horizontal.3", text: String(localized: "Settings › Anticipe › Calendars"))
        } actions: {
            PrimaryButton(title: String(localized: "Open Settings")) {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        }
    }

    // MARK: - Helpers

    /// Reads the calendars and their shift counts once, and pre-selects the calendar holding
    /// the most shifts, so one tap is usually enough.
    private func loadCalendars() {
        calendars = model.reader.calendars
        shiftCounts = model.shiftCounts()
        guard partnerCalendarID.isEmpty || !calendars.contains(where: { $0.id == partnerCalendarID }) else { return }
        if let best = shiftCounts.filter({ $0.value > 0 }).max(by: { $0.value < $1.value }) {
            partnerCalendarID = best.key
        }
    }
}

private extension AlertLevel {
    var explanation: String {
        switch self {
        case .normal: String(localized: "Reminds you to prepare")
        case .urgent: String(localized: "Comes back every 10 minutes")
        case .alarm: String(localized: "Rings even in silent mode")
        }
    }
}
