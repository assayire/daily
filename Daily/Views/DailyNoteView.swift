import AppKit
import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct DailyNoteView: View {
    @Environment(NoteStore.self) private var store
    @Environment(AppSettings.self) private var settings

    @State private var noteBody: String = ""
    @State private var showCarryOverConfirm = false

    var body: some View {
        VStack(spacing: 0) {
            if !settings.focusMode {
                dayMetaBar
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            editor
        }
        .animation(DailyMotion.gentle, value: settings.focusMode)
        .onAppear { loadNote() }
        .onChange(of: store.selectedDay) { _, _ in loadNote() }
        .background(
            LinearGradient(
                colors: [
                    Color(nsColor: .windowBackgroundColor),
                    Color.accentColor.opacity(0.04)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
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
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(headerTitle)
                    .font(.system(.title2, design: .serif).weight(.semibold))
                    .contentTransition(.opacity)
                if let note = store.dailyNote(for: store.selectedDay) {
                    Text(openTasksLabel(note.openTaskCount))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
            }

            Spacer()

            if !Calendar.current.isDateInToday(store.selectedDay) {
                Button("Jump to Today") {
                    withAnimation(DailyMotion.snappy) {
                        store.selectedDay = Calendar.current.startOfDay(for: .now)
                    }
                }
                .buttonStyle(.bordered)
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
            }
            .menuStyle(.borderlessButton)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    private var editor: some View {
        NoteEditorView(text: $noteBody, focusOnAppear: true) {
            persistBody()
        }
        .id(Note.dayKey(for: store.selectedDay))
        .transition(.opacity)
        .animation(DailyMotion.softSpring, value: store.selectedDay)
    }

    private var headerTitle: String {
        if Calendar.current.isDateInToday(store.selectedDay) {
            return "Today"
        }
        if Calendar.current.isDateInYesterday(store.selectedDay) {
            return "Yesterday"
        }
        if Calendar.current.isDateInTomorrow(store.selectedDay) {
            return "Tomorrow"
        }
        return NoteStore.dailyTitle(for: store.selectedDay)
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
