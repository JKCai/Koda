import SwiftUI
import SwiftData

/// Activity calendar — shows daily study history.
/// Phase 1: Basic heatmap. Full implementation in Phase 7.
struct CalendarView: View {
    @Query(sort: \DailySession.date, order: .reverse) private var sessions: [DailySession]
    @State private var selectedMonth = Date()

    private var calendar: Calendar { .current }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    monthNavigator
                    calendarGrid
                    statsSection
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Activity")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    // MARK: - Month navigator

    private var monthNavigator: some View {
        HStack {
            Button {
                selectedMonth = calendar.date(byAdding: .month, value: -1, to: selectedMonth) ?? selectedMonth
            } label: {
                Image(systemName: "chevron.left")
            }

            Spacer()

            Text(selectedMonth, format: .dateTime.year().month(.wide))
                .font(.headline)

            Spacer()

            Button {
                let next = calendar.date(byAdding: .month, value: 1, to: selectedMonth) ?? selectedMonth
                if next <= Date() { selectedMonth = next }
            } label: {
                Image(systemName: "chevron.right")
            }
        }
    }

    // MARK: - Calendar grid

    private var calendarGrid: some View {
        let days = daysInMonth(selectedMonth)
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 8) {
            // Weekday headers
            let headers = ["S", "M", "T", "W", "T", "F", "S"]
            ForEach(headers.indices, id: \.self) { i in
                Text(headers[i])
                    .font(.caption2.bold())
                    .foregroundStyle(.secondary)
            }

            // Offset padding for first day
            ForEach(0..<firstWeekdayOffset(selectedMonth), id: \.self) { _ in
                Color.clear.frame(height: 46)
            }

            // Day cells
            ForEach(days, id: \.self) { date in
                DayCell(date: date, session: session(for: date))
            }
        }
        .padding(.horizontal, 4)
    }

    // MARK: - Stats section

    private var statsSection: some View {
        let monthSessions = sessions.filter {
            calendar.isDate($0.date, equalTo: selectedMonth, toGranularity: .month)
        }
        let activeDays   = monthSessions.filter { $0.hasActivity }.count
        let totalWords   = monthSessions.reduce(0) { $0 + $1.wordsLearned }
        let totalReviews = monthSessions.reduce(0) { $0 + $1.wordsReviewed }

        return HStack(spacing: 0) {
            StatBox(label: "Active days", value: "\(activeDays)")
            Divider().frame(height: 40)
            StatBox(label: "Words learned", value: "\(totalWords)")
            Divider().frame(height: 40)
            StatBox(label: "Reviews", value: "\(totalReviews)")
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Helpers

    private func daysInMonth(_ date: Date) -> [Date] {
        guard
            let range = calendar.range(of: .day, in: .month, for: date),
            let first = calendar.date(from: calendar.dateComponents([.year, .month], from: date))
        else { return [] }
        return range.compactMap { day in
            calendar.date(byAdding: .day, value: day - 1, to: first)
        }
    }

    private func firstWeekdayOffset(_ date: Date) -> Int {
        guard let first = calendar.date(from: calendar.dateComponents([.year, .month], from: date)) else { return 0 }
        return (calendar.component(.weekday, from: first) - 1 + 7) % 7
    }

    private func session(for date: Date) -> DailySession? {
        sessions.first { calendar.isDate($0.date, inSameDayAs: date) }
    }
}

// MARK: - Day cell

private struct DayCell: View {
    let date: Date
    let session: DailySession?

    private var cal: Calendar { .current }
    private var isToday: Bool { cal.isDateInToday(date) }
    private var isFuture: Bool { date > Date() && !isToday }
    private var isActive: Bool { session?.hasActivity == true }

    /// "Perfect" day: learned words but needed no reviews (no errors)
    private var isPerfect: Bool {
        guard let s = session, s.hasActivity else { return false }
        return s.wordsLearned > 0 && s.wordsReviewed == 0
    }

    /// Intensity for green fill based on words learned
    private var intensity: Double {
        guard let s = session, s.hasActivity else { return 0 }
        return min(1.0, Double(s.wordsLearned) / 20.0)
    }

    var body: some View {
        VStack(spacing: 2) {
            ZStack {
                if isToday {
                    // Today: orange ring
                    Circle()
                        .stroke(Color.orange, lineWidth: 2.5)
                        .frame(width: 34, height: 34)
                }

                if isActive {
                    // Active day: green filled circle
                    Circle()
                        .fill(Color.green.opacity(0.25 + intensity * 0.55))
                        .frame(width: 30, height: 30)
                }

                Text(cal.component(.day, from: date), format: .number)
                    .font(.caption2.weight(isToday ? .bold : .regular))
                    .foregroundStyle(
                        isFuture ? .quaternary :
                        isActive ? .primary :
                        .secondary
                    )
            }
            .frame(width: 36, height: 36)

            // Perfect day indicator: tiny gold star
            if isPerfect {
                Image(systemName: "star.fill")
                    .font(.system(size: 7))
                    .foregroundStyle(.yellow)
            } else if isActive {
                // Active but had reviews: small green dot
                Circle()
                    .fill(.green)
                    .frame(width: 5, height: 5)
            } else {
                // Spacer to keep alignment
                Color.clear.frame(width: 5, height: 5)
            }
        }
        .frame(height: 46)
    }
}

// MARK: - Stat box

private struct StatBox: View {
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2.bold())
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
