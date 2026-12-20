import AppKit
import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

@MainActor
@Observable
final class NoteStore {
    private var modelContext: ModelContext

    var selectedDay: Date = Calendar.current.startOfDay(for: .now)
    var selectedStandaloneID: UUID? {
        didSet {
            guard selectedStandaloneID != oldValue, navigation == .library else { return }
            isEditing = false
        }
    }
    var navigation: AppNavigation = .today {
        didSet {
            guard navigation != oldValue else { return }
            switch navigation {
            case .library:
                isEditing = false
            case .today where oldValue == .library:
                isEditing = true
            default:
                break
            }
        }
    }
    var showSearch = false
    /// Edit shows the live Markdown caret. View renders the whole note.
    var isEditing = true
    var librarySidebarHidden = false
    /// Bumped when daily notes are created or removed so the date strip redraws.
    private(set) var notesRevision = 0

    enum AppNavigation: Hashable {
        case today
        case library
        case settings
    }

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    func ensureDailyNote(for date: Date = .now) -> Note {
        let key = Note.dayKey(for: date)
        let descriptor = FetchDescriptor<Note>(
            predicate: #Predicate { $0.kindRaw == "daily" && $0.dayKey == key }
        )
        if let existing = try? modelContext.fetch(descriptor).first {
            return existing
        }
        let note = Note(
            kind: .daily,
            title: Self.dailyTitle(for: date),
            body: Note.defaultDailyTemplate(for: date),
            dayKey: key
        )
        modelContext.insert(note)
        try? modelContext.save()
        return note
    }

    func dailyNote(for date: Date) -> Note? {
        let key = Note.dayKey(for: date)
        let descriptor = FetchDescriptor<Note>(
            predicate: #Predicate { $0.kindRaw == "daily" && $0.dayKey == key }
        )
        return try? modelContext.fetch(descriptor).first
    }

    func daysWithNotes() -> Set<String> {
        let descriptor = FetchDescriptor<Note>(
            predicate: #Predicate { $0.kindRaw == "daily" }
        )
        let notes = (try? modelContext.fetch(descriptor)) ?? []
        return Set(notes.compactMap { note in
            guard Self.hasText(note.body), let key = note.dayKey else { return nil }
            return key
        })
    }

    /// Creates or updates the day's note once it has text. A blank body removes the note.
    func saveDailyBody(_ body: String, for date: Date) {
        if let existing = dailyNote(for: date) {
            if !Self.hasText(body) {
                modelContext.delete(existing)
                try? modelContext.save()
                notesRevision += 1
            } else if existing.body != body {
                existing.body = body
                touch(existing)
            }
            return
        }
        guard Self.hasText(body) else { return }
        let note = Note(
            kind: .daily,
            title: Self.dailyTitle(for: date),
            body: body,
            dayKey: Note.dayKey(for: date)
        )
        modelContext.insert(note)
        try? modelContext.save()
        notesRevision += 1
    }

    /// Drops daily notes that were created before any text was written.
    func discardEmptyDailyNotes() {
        let descriptor = FetchDescriptor<Note>(
            predicate: #Predicate { $0.kindRaw == "daily" }
        )
        let notes = (try? modelContext.fetch(descriptor)) ?? []
        var removed = false
        for note in notes where !Self.hasText(note.body) {
            modelContext.delete(note)
            removed = true
        }
        if removed {
            try? modelContext.save()
            notesRevision += 1
        }
    }

    private static func hasText(_ body: String) -> Bool {
        !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func createStandalone(title: String = "Untitled", body: String = "") -> Note {
        let note = Note(kind: .standalone, title: title, body: body)
        modelContext.insert(note)
        try? modelContext.save()
        selectedStandaloneID = note.id
        navigation = .library
        return note
    }

    func deleteNote(_ note: Note) {
        if selectedStandaloneID == note.id {
            selectedStandaloneID = nil
        }
        modelContext.delete(note)
        try? modelContext.save()
        notesRevision += 1
    }

    func touch(_ note: Note) {
        note.updatedAt = .now
        try? modelContext.save()
    }

    func carryOverOpenTasks(from source: Note, to destination: Note) {
        let openTasks = TaskCarryOver.openTasks(in: source.body)
        guard !openTasks.isEmpty else { return }
        destination.body = TaskCarryOver.prependTasks(openTasks, to: destination.body)
        touch(destination)
    }

    func search(query: String) -> [Note] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        let descriptor = FetchDescriptor<Note>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        let notes = (try? modelContext.fetch(descriptor)) ?? []
        return notes.filter { note in
            note.title.lowercased().contains(q)
                || note.body.lowercased().contains(q)
                || note.tags.contains { $0.lowercased().contains(q) }
                || (note.dayKey?.contains(q) ?? false)
        }
    }

    func exportMarkdown(_ note: Note) -> String {
        if note.kind == .daily {
            return note.body
        }
        var lines: [String] = []
        if !note.title.isEmpty {
            lines.append("# \(note.title)")
            lines.append("")
        }
        if !note.tags.isEmpty {
            lines.append(note.tags.map { "#\($0)" }.joined(separator: " "))
            lines.append("")
        }
        lines.append(note.body)
        return lines.joined(separator: "\n")
    }

    func exportArchiveData() throws -> Data {
        let descriptor = FetchDescriptor<Note>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        let notes = try modelContext.fetch(descriptor)
        var entries: [ZipWriter.Entry] = [
            ZipWriter.Entry(path: "journal/", data: Data()),
            ZipWriter.Entry(path: "library/", data: Data())
        ]
        var libraryNames = Set<String>()

        for note in notes where note.kind == .daily {
            guard let dayKey = note.dayKey, !dayKey.isEmpty, Self.hasText(note.body) else { continue }
            let markdown = Data(exportMarkdown(note).utf8)
            entries.append(ZipWriter.Entry(path: "journal/\(dayKey).md", data: markdown, modified: note.updatedAt))
        }

        for note in notes where note.kind == .standalone {
            let filename = uniqueLibraryFilename(for: note, used: &libraryNames)
            let markdown = Data(exportMarkdown(note).utf8)
            entries.append(ZipWriter.Entry(path: "library/\(filename)", data: markdown, modified: note.updatedAt))
        }

        return ZipWriter.archive(entries)
    }

    func promptExportArchive() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.zip]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = "Daily.zip"
        panel.title = "Export Notes"
        panel.prompt = "Export"
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url, let self else { return }
            do {
                let data = try self.exportArchiveData()
                try data.write(to: url, options: .atomic)
            } catch {
                let alert = NSAlert()
                alert.messageText = "Couldn’t export notes"
                alert.informativeText = error.localizedDescription
                alert.runModal()
            }
        }
    }

    private func uniqueLibraryFilename(for note: Note, used: inout Set<String>) -> String {
        let base = sanitizedFilename(note.title.isEmpty ? "Untitled" : note.title)
        var name = base
        var suffix = 2
        while used.contains(name.lowercased()) {
            name = "\(base)-\(suffix)"
            suffix += 1
        }
        used.insert(name.lowercased())
        return "\(name).md"
    }

    private func sanitizedFilename(_ name: String) -> String {
        let forbidden = CharacterSet(charactersIn: "/:\\?%*|\"<>\n\r")
        let cleaned = name
            .components(separatedBy: forbidden)
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "Untitled" : cleaned
    }

    static func dailyTitle(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMM d"
        return formatter.string(from: date)
    }
}
