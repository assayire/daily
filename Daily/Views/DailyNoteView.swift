import AppKit
import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct DailyNoteView: View {
    @Environment(NoteStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Environment(\.colorScheme) private var colorScheme

    @State private var noteBody: String = ""
    @State private var showCarryOverConfirm = false

    var body: some View {
        VStack(spacing: 0) {
            if !settings.focusMode {
                dayMetaBar
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            page
        }
        .animation(DailyMotion.gentle, value: settings.focusMode)
        .onAppear { loadNote() }
        .onChange(of: store.selectedDay) { _, _ in loadNote() }
        .background(DailyTheme.paper(colorScheme, theme: settings.theme))
        .confirmationDialog(
            "Carry incomplete tasks to tomorrow?",
            isPresented: $showCarryOverConfirm,
            titleVisibility: .visible
        ) {
            Button("Carry over") { performCarryOver() }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var dayMetaBar: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: presence == .other ? 2 : 4) {
                if let eyebrow {
                    Text(eyebrow)
                        .font(.caption.weight(.semibold))
                        .tracking(1.1)
                        .foregroundStyle(presence == .today ? settings.accent.color : Color.secondary)
                        .contentTransition(.opacity)
                }
                Text(weekdayName)
                    .font(.system(presence == .today ? .largeTitle : (presence == .neighbor ? .title : .title2), design: .serif).weight(.semibold))
                    .contentTransition(.opacity)
                Text(calendarDate)
                    .font(presence == .today ? .title3 : .body)
                    .foregroundStyle(.secondary)
                    .contentTransition(.opacity)
                if let note = store.dailyNote(for: store.selectedDay), note.openTaskCount > 0 {
                    Text(openTasksLabel(note.openTaskCount))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
            }

            Spacer()

            if presence != .today {
                Button("Jump to Today") {
                    withAnimation(DailyMotion.gentle) {
                        store.selectedDay = Calendar.current.startOfDay(for: .now)
                    }
                }
                .buttonStyle(.plain)
                .font(.callout.weight(.medium))
                .foregroundStyle(settings.accent.color)
            }

            Menu {
                Button("Carry open tasks to tomorrow…") {
                    showCarryOverConfirm = true
                }
                Button("Export This Day…") {
                    exportCurrent()
                }
                Button("Export All…") {
                    store.promptExportArchive()
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .foregroundStyle(.secondary)
            }
            .menuStyle(.borderlessButton)
        }
        .padding(.horizontal, 20)
        .padding(.top, presence == .today ? 18 : 14)
        .padding(.bottom, 6)
        .frame(maxWidth: DailyTheme.columnWidth + 24, alignment: .leading)
        .frame(maxWidth: .infinity)
    }

    private var page: some View {
        ZStack(alignment: .topLeading) {
            editor
            if noteBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text("Nothing written yet")
                    .font(settings.bodyFont)
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 20)
                    .padding(.top, 22)
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: DailyTheme.columnWidth + 24, maxHeight: .infinity)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var editor: some View {
        NoteEditorView(text: $noteBody, focusOnAppear: true) {
            persistBody()
        }
        .id(Note.dayKey(for: store.selectedDay))
        .transition(.opacity)
        .animation(DailyMotion.softSpring, value: store.selectedDay)
    }

    private enum DayPresence {
        case today, neighbor, other
    }

    private var presence: DayPresence {
        if Calendar.current.isDateInToday(store.selectedDay) { return .today }
        if Calendar.current.isDateInYesterday(store.selectedDay) || Calendar.current.isDateInTomorrow(store.selectedDay) {
            return .neighbor
        }
        return .other
    }

    private var eyebrow: String? {
        switch presence {
        case .today: "Today"
        case .neighbor: Calendar.current.isDateInYesterday(store.selectedDay) ? "Yesterday" : "Tomorrow"
        case .other: nil
        }
    }

    private var weekdayName: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE"
        return formatter.string(from: store.selectedDay)
    }

    private var calendarDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM d"
        return formatter.string(from: store.selectedDay)
    }

    private func openTasksLabel(_ count: Int) -> String {
        count == 1 ? "1 open task" : "\(count) open tasks"
    }

    private func loadNote() {
        noteBody = store.dailyNote(for: store.selectedDay)?.body ?? ""
    }

    private func persistBody() {
        store.saveDailyBody(noteBody, for: store.selectedDay)
    }

    private func performCarryOver() {
        guard let source = store.dailyNote(for: store.selectedDay),
              !TaskCarryOver.openTasks(in: source.body).isEmpty else { return }
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: store.selectedDay) ?? store.selectedDay
        let destination = store.ensureDailyNote(for: tomorrow)
        store.carryOverOpenTasks(from: source, to: destination)
        withAnimation(DailyMotion.softSpring) {
            store.selectedDay = Calendar.current.startOfDay(for: tomorrow)
        }
    }

    private func exportCurrent() {
        guard let note = store.dailyNote(for: store.selectedDay) else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText, UTType(filenameExtension: "md")].compactMap { $0 }
        panel.nameFieldStringValue = "\(note.dayKey ?? "note").md"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            try? store.exportMarkdown(note).write(to: url, atomically: true, encoding: .utf8)
        }
    }
}
