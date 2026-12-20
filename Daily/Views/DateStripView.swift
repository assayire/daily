import SwiftUI

struct DateStripView: View {
    @Environment(NoteStore.self) private var store

    private let calendar = Calendar.current
    /// Fixed number of day chips visible at once (no scrolling).
    private let visibleCount = 9

    @State private var windowStart: Date = Calendar.current.startOfDay(for: .now)

    var body: some View {
        let _ = store.notesRevision
        return HStack(spacing: 8) {
            Button {
                shiftWindow(by: -visibleCount)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .frame(width: 28, height: 64)
            }
            .buttonStyle(.borderless)
            .focusable(false)
            .help("Earlier dates")

            HStack(spacing: 8) {
                ForEach(visibleDays, id: \.self) { day in
                    dayChip(day)
                }
            }
            .frame(maxWidth: .infinity)

            Button {
                shiftWindow(by: visibleCount)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.body.weight(.semibold))
                    .frame(width: 28, height: 64)
            }
            .buttonStyle(.borderless)
            .focusable(false)
            .help("Later dates")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
        .onAppear {
            centerWindow(on: store.selectedDay)
        }
        .onChange(of: store.selectedDay) { _, newDay in
            if !visibleDays.contains(where: { calendar.isDate($0, inSameDayAs: newDay) }) {
                centerWindow(on: newDay)
            }
        }
    }

    private var visibleDays: [Date] {
        (0..<visibleCount).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: windowStart)
        }
    }

    private func dayChip(_ day: Date) -> some View {
        let selected = calendar.isDate(day, inSameDayAs: store.selectedDay)
        let isToday = calendar.isDateInToday(day)
        let hasNote = store.daysWithNotes().contains(Note.dayKey(for: day))

        return Button {
            withAnimation(DailyMotion.snappy) {
                store.selectedDay = calendar.startOfDay(for: day)
                store.navigation = .today
            }
        } label: {
            VStack(spacing: 4) {
                Text(weekdayLabel(day))
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(selected ? Color.white.opacity(0.85) : .secondary)
                Text("\(calendar.component(.day, from: day))")
                    .font(.system(.title3, design: .rounded).weight(isToday || selected ? .bold : .semibold))
                    .foregroundStyle(selected ? .white : .primary)
                Circle()
                    .fill(hasNote ? (selected ? Color.white.opacity(0.9) : Color.accentColor) : Color.clear)
                    .frame(width: 4, height: 4)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 64)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(selected ? Color.accentColor : Color.primary.opacity(isToday ? 0.08 : 0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isToday && !selected ? Color.accentColor.opacity(0.45) : Color.clear, lineWidth: 1.5)
            )
            .scaleEffect(selected ? 1.03 : 1.0)
            .animation(DailyMotion.snappy, value: selected)
        }
        .buttonStyle(.plain)
        .focusable(false)
        .accessibilityLabel(fullAccessibilityLabel(day))
    }

    private func weekdayLabel(_ day: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter.string(from: day).uppercased()
    }

    private func fullAccessibilityLabel(_ day: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .full
        return formatter.string(from: day)
    }

    private func centerWindow(on date: Date) {
        let mid = visibleCount / 2
        windowStart = calendar.date(
            byAdding: .day,
            value: -mid,
            to: calendar.startOfDay(for: date)
        ) ?? calendar.startOfDay(for: date)
    }

    private func shiftWindow(by days: Int) {
        withAnimation(DailyMotion.snappy) {
            windowStart = calendar.date(byAdding: .day, value: days, to: windowStart) ?? windowStart
        }
    }
}
