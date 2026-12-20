import AppKit
import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct LibraryView: View {
    @Environment(NoteStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Query(sort: \Note.updatedAt, order: .reverse) private var allNotes: [Note]

    @State private var draftTitle = ""
    @State private var draftBody = ""
    @State private var draftTags = ""
    @State private var selectedID: UUID?

    private var notes: [Note] {
        allNotes
            .filter { $0.kind == .standalone }
            .sorted { lhs, rhs in
                if lhs.isPinned != rhs.isPinned { return lhs.isPinned && !rhs.isPinned }
                return lhs.updatedAt > rhs.updatedAt
            }
    }

    var body: some View {
        HSplitView {
            noteList
                .frame(minWidth: 220, idealWidth: 260, maxWidth: 320)
            editorPane
        }
        .onAppear(perform: handleAppear)
        .onChange(of: selectedID) { _, _ in
            store.selectedStandaloneID = selectedID
            syncDraft()
        }
        .onChange(of: store.selectedStandaloneID) { _, newValue in
            if newValue != selectedID {
                selectedID = newValue
            }
        }
    }

    private func handleAppear() {
        if selectedID == nil {
            selectedID = store.selectedStandaloneID ?? notes.first?.id
        }
        syncDraft()
    }

    private var noteList: some View {
        VStack(spacing: 0) {
            noteListHeader
            List(selection: $selectedID) {
                ForEach(Array(notes.enumerated()), id: \.element.id) { index, note in
                    noteRow(note, index: index)
                }
            }
            .listStyle(.sidebar)
        }
        .background(.ultraThinMaterial)
    }

    private var noteListHeader: some View {
        HStack {
            Text("Notes")
                .font(.system(.title3, design: .serif).weight(.semibold))
            Spacer()
            Button {
                let note = store.createStandalone()
                withAnimation(DailyMotion.snappy) {
                    selectedID = note.id
                }
            } label: {
                Image(systemName: "square.and.pencil")
            }
            .buttonStyle(.borderless)
            .help("New note")
        }
        .padding(16)
    }

    @ViewBuilder
    private func noteRow(_ note: Note, index: Int) -> some View {
        NoteRow(note: note)
            .tag(note.id)
            .staggeredAppear(index: min(index, 12))
            .contextMenu {
                Button(note.isPinned ? "Unpin" : "Pin") {
                    note.isPinned.toggle()
                    store.touch(note)
                }
                Button("Export Markdown…") { export(note) }
                Divider()
                Button("Delete", role: .destructive) {
                    store.deleteNote(note)
                    if selectedID == note.id {
                        selectedID = notes.first(where: { $0.id != note.id })?.id
                    }
                }
            }
    }

    private var editorPane: some View {
        Group {
            if let note = notes.first(where: { $0.id == selectedID }) {
                VStack(spacing: 0) {
                    if !settings.focusMode {
                        VStack(alignment: .leading, spacing: 10) {
                            TextField("Title", text: $draftTitle)
                                .textFieldStyle(.plain)
                                .font(.system(.title2, design: .serif).weight(.semibold))
                                .onChange(of: draftTitle) { _, value in
                                    note.title = value
                                    store.touch(note)
                                }

                            TextField("Tags (comma separated)", text: $draftTags)
                                .textFieldStyle(.roundedBorder)
                                .onChange(of: draftTags) { _, value in
                                    note.tags = value
                                        .split(separator: ",")
                                        .map { $0.trimmingCharacters(in: .whitespaces) }
                                        .filter { !$0.isEmpty }
                                    store.touch(note)
                                }
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 14)
                        .background(.ultraThinMaterial)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    NoteEditorView(text: $draftBody) {
                        note.body = draftBody
                        store.touch(note)
                    }
                    .id(note.id)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .animation(DailyMotion.gentle, value: settings.focusMode)
            } else {
                ContentUnavailableView(
                    "No standalone note",
                    systemImage: "note.text",
                    description: Text("Create a note to capture ideas outside the daily stream.")
                )
            }
        }
        .background(
            LinearGradient(
                colors: [
                    Color(nsColor: .windowBackgroundColor),
                    Color.orange.opacity(0.05)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    private func syncDraft() {
        guard let note = notes.first(where: { $0.id == selectedID }) else {
            draftTitle = ""
            draftBody = ""
            draftTags = ""
            return
        }
        draftTitle = note.title
        draftBody = note.body
        draftTags = note.tags.joined(separator: ", ")
    }

    private func export(_ note: Note) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText, UTType(filenameExtension: "md")].compactMap { $0 }
        panel.nameFieldStringValue = "\(note.title.isEmpty ? "note" : note.title).md"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            try? store.exportMarkdown(note).write(to: url, atomically: true, encoding: .utf8)
        }
    }
}

private struct NoteRow: View {
    let note: Note

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                if note.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
                Text(note.title.isEmpty ? "Untitled" : note.title)
                    .font(.headline)
                    .lineLimit(1)
            }
            Text(note.body.replacingOccurrences(of: "\n", with: " "))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            if !note.tags.isEmpty {
                Text(note.tags.map { "#\($0)" }.joined(separator: " "))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 4)
    }
}
