import SwiftUI

struct DateStripView: View {
    @Environment(NoteStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Environment(\.colorScheme) private var colorScheme

    private let calendar = Calendar.current
    /// Fixed number of day chips visible at once (no scrolling).
    private let visibleCount = 9

    @State private var windowStart: Date = Calendar.current.startOfDay(for: .now)
    @State private var hoveredKey: String?

    var body: some View {
        let _ = store.notesRevision
        return HStack(alignment: .bottom, spacing: 8) {
            Button {
                shiftWindow(by: -visibleCount)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 64)
            }
            .buttonStyle(.borderless)
            .focusable(false)
            .help("Earlier dates")

            HStack(alignment: .bottom, spacing: 6) {
                ForEach(visibleDays, id: \.self) { day in
                    dayChip(day)
                }
            }
            .frame(maxWidth: .infinity)

            Button {
                shiftWindow(by: visibleCount)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.body.weight(.medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 64)
            }
            .buttonStyle(.borderless)
            .focusable(false)
            .help("Later dates")
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(DailyTheme.paper(colorScheme, theme: settings.theme))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(height: 1)
        }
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
        let role = dayRole(day)
        let key = Note.dayKey(for: day)
        let hasNote = store.daysWithNotes().contains(key)
        let hovered = hoveredKey == key

        return Button {
            withAnimation(DailyMotion.gentle) {
                store.selectedDay = calendar.startOfDay(for: day)
                store.navigation = .today
            }
        } label: {
            VStack(spacing: selected ? 3 : 2) {
                Text(topLabel(day, role: role))
                    .font(.caption2.weight(selected || role == .today ? .semibold : .medium))
                    .foregroundStyle(topColor(role: role, selected: selected))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("\(calendar.component(.day, from: day))")
                    .font(.system(selected ? .title : .title3, design: .rounded).weight(selected ? .bold : (role == .today ? .semibold : .medium)))
                    .foregroundStyle(numeralColor(role: role, selected: selected))
                Circle()
                    .fill(noteDot(hasNote: hasNote, selected: selected))
                    .frame(width: selected ? 5 : 4, height: selected ? 5 : 4)
            }
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity)
            .frame(height: selected ? 88 : 64)
            .background(
                RoundedRectangle(cornerRadius: selected ? 16 : 12, style: .continuous)
                    .fill(chipFill(role: role, selected: selected, hovered: hovered))
            )
            .overlay(
                RoundedRectangle(cornerRadius: selected ? 16 : 12, style: .continuous)
                    .strokeBorder(chipStroke(role: role, selected: selected), lineWidth: selected ? 0 : 1.5)
            )
        }
        .buttonStyle(.plain)
        .focusable(false)
        .onHover { hovering in
            hoveredKey = hovering ? key : (hoveredKey == key ? nil : hoveredKey)
        }
        .accessibilityLabel(fullAccessibilityLabel(day))
        .animation(DailyMotion.gentle, value: selected)
        .animation(DailyMotion.gentle, value: hovered)
    }

    private enum DayRole {
        case today, yesterday, tomorrow, other
    }

    private func dayRole(_ day: Date) -> DayRole {
        if calendar.isDateInToday(day) { return .today }
        if calendar.isDateInYesterday(day) { return .yesterday }
        if calendar.isDateInTomorrow(day) { return .tomorrow }
        return .other
    }

    private func topLabel(_ day: Date, role: DayRole) -> String {
        switch role {
        case .today:
            return "Today"
        case .yesterday:
            return "Yesterday"
        case .tomorrow:
            return "Tomorrow"
        case .other:
            let formatter = DateFormatter()
            formatter.dateFormat = "EEE"
            return formatter.string(from: day).uppercased()
        }
    }

    private func topColor(role: DayRole, selected: Bool) -> Color {
        if selected { return settings.accent.ink.opacity(0.92) }
        if role == .today { return settings.accent.color }
        return Color.secondary.opacity(0.75)
    }

    private func numeralColor(role: DayRole, selected: Bool) -> Color {
        if selected { return settings.accent.ink }
        if role == .today { return .primary }
        return .secondary
    }

    private func noteDot(hasNote: Bool, selected: Bool) -> Color {
        guard hasNote else { return .clear }
        return selected ? settings.accent.ink.opacity(0.95) : settings.accent.color
    }

    private func chipFill(role: DayRole, selected: Bool, hovered: Bool) -> Color {
        if selected { return settings.accent.color }
        if role == .today { return settings.accent.color.opacity(hovered ? 0.16 : 0.12) }
        return Color.primary.opacity(hovered ? 0.05 : 0)
    }

    private func chipStroke(role: DayRole, selected: Bool) -> Color {
        if selected { return .clear }
        if role == .today { return settings.accent.color.opacity(0.55) }
        return .clear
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
        withAnimation(DailyMotion.gentle) {
            windowStart = calendar.date(byAdding: .day, value: days, to: windowStart) ?? windowStart
        }
    }
}
