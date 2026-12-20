import SwiftUI

struct SearchOmnibarView: View {
    @Environment(NoteStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @State private var results: [Note] = []
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search notes, tags, or dates…", text: $query)
                    .textFieldStyle(.plain)
                    .focused($focused)
                    .onSubmit { openFirst() }
                if !query.isEmpty {
                    Button {
                        query = ""
                        results = []
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)

            Divider()

            if results.isEmpty {
                ContentUnavailableView(
                    query.isEmpty ? "Search everything" : "No matches",
                    systemImage: query.isEmpty ? "sparkle.magnifyingglass" : "magnifyingglass",
                    description: Text(query.isEmpty ? "Jump to a daily note or standalone idea." : "Try another phrase.")
                )
                .frame(maxHeight: .infinity)
            } else {
                List(results, id: \.id) { note in
                    Button {
                        open(note)
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: note.kind == .daily ? "calendar" : "note.text")
                                .foregroundStyle(settings.accent.color)
                                .frame(width: 20)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(note.kind == .daily ? (note.dayKey ?? note.title) : (note.title.isEmpty ? "Untitled" : note.title))
                                    .font(.headline)
                                Text(snippet(for: note))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                            Spacer()
                            Text(note.kind == .daily ? "Daily" : "Note")
                                .font(.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(.quaternary, in: Capsule())
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(width: 560, height: 420)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 30, y: 12)
        .onAppear {
            focused = true
        }
        .onChange(of: query) { _, newValue in
            withAnimation(DailyMotion.gentle) {
                results = store.search(query: newValue)
            }
        }
        .onExitCommand {
            dismissSearch()
        }
    }

    private func snippet(for note: Note) -> String {
        let flat = note.body.replacingOccurrences(of: "\n", with: " ")
        return flat.isEmpty ? "Empty note" : flat
    }

    private func openFirst() {
        guard let first = results.first else { return }
        open(first)
    }

    private func open(_ note: Note) {
        withAnimation(DailyMotion.snappy) {
            if note.kind == .daily, let key = note.dayKey, let date = Note.date(fromDayKey: key) {
                store.selectedDay = date
                store.navigation = .today
            } else {
                store.selectedStandaloneID = note.id
                store.navigation = .library
            }
            dismissSearch()
        }
    }

    private func dismissSearch() {
        store.showSearch = false
        dismiss()
    }
}
