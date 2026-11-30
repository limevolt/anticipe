import SwiftUI
import SwiftData
import AnticipeEngine

/// "Upcoming" (mockup v4: V4Avenir): the next two weeks, day by day. Each day shows who does
/// what (with its cause), its events and their tasks. An empty day says so.
struct UpcomingView: View {
    let model: AppModel
    @Query private var completed: [CompletedTask]
    @State private var openEvent: CalendarEvent?
    @State private var deciding: LegDecision?
    @State private var sorting = false

    private var done: Set<String> { Set(completed.map(\.taskID)) }

    private var openTaskCount: Int {
        (model.forecast?.days.flatMap(\.tasks) ?? []).filter { !done.contains($0.id) }.count
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Spacing.xxl, pinnedViews: []) {
                    Text(headline)
                        .font(.screenTitle)
                        .foregroundStyle(Palette.text)
                    if let unsorted = model.forecast?.unsorted, !unsorted.isEmpty {
                        Button { sorting = true } label: {
                            ListRow(
                                title: String(localized: "\(unsorted.count) to sort"),
                                detail: unsorted.prefix(2).map(\.title).joined(separator: ", "),
                                systemImage: "questionmark.circle"
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    ForEach(model.forecast?.days.dropFirst() ?? [], id: \.plan.date) { day in
                        dayBlock(day)
                    }
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.vertical, Spacing.xxl)
            }
            .background(Palette.background)
            .modifier(DayLineActions(model: model, openEvent: $openEvent, deciding: $deciding))
            .sheet(item: $openEvent) { event in
                EventDetailView(model: model, event: event)
            }
            .sheet(isPresented: $sorting) {
                SortView(model: model)
            }
        }
    }

    private var headline: String {
        switch openTaskCount {
        case 0: String(localized: "Nothing to prepare these two weeks.")
        case 1: String(localized: "1 thing to prepare these two weeks.")
        default: String(localized: "\(openTaskCount) things to prepare these two weeks.")
        }
    }

    @ViewBuilder
    private func dayBlock(_ day: DayAgenda) -> some View {
        let lines = model.lines(on: day.plan.date, agenda: day)
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(DateText.compact(day.plan.date))
                .font(.button)
                .foregroundStyle(Palette.text)
            if lines.isEmpty {
                Text(String(localized: "Nothing planned"))
                    .font(.detail)
                    .foregroundStyle(Palette.textSecondary)
            }
            ForEach(lines) { line in
                Button {
                    if let decision = line.decision {
                        deciding = decision
                    } else if let id = line.eventID {
                        openEvent = model.event(id: id)
                    }
                } label: {
                    DayLineRow(line: line, done: line.taskID.map(done.contains) ?? false)
                }
                .buttonStyle(.plain)
                .allowsHitTesting(line.isActionable)
            }
        }
    }
}
