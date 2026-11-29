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
        let calendars = model.reader.calendars
        return StepScreen(
            step: (1, 3),
            systemImage: "person",
            title: String(localized: "Her calendar"),
            message: String(localized: "Where does she write down her shifts?")
        ) {
            VStack(spacing: 0) {
                ForEach(calendars) { calendar in
                    let count = model.shiftCount(in: calendar.id)
                    SelectionRow(
                        title: calendar.title,
                        detail: count > 0 ? String(localized: "\(count) shifts found") : nil,
                        dotColor: calendar.color.map { Color(cgColor: $0) },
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
            .onAppear(perform: preselectBusiestCalendar)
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

    /// Pre-selects the calendar holding the most shifts, so one tap is usually enough.
    private func preselectBusiestCalendar() {
        guard partnerCalendarID.isEmpty else { return }
        let best = model.reader.calendars
            .map { ($0.id, model.shiftCount(in: $0.id)) }
            .filter { $0.1 > 0 }
            .max { $0.1 < $1.1 }
        if let best { partnerCalendarID = best.0 }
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
