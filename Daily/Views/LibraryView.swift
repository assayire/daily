import AppKit
import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct LibraryView: View {
    @Environment(NoteStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \Note.updatedAt, order: .reverse) private var allNotes: [Note]

    @State private var draftTitle = ""
    @State private var draftBody = ""
    @State private var tagDraft = ""
    @State private var selectedID: UUID?

    private var notes: [Note] {
        allNotes
            .filter { $0.kind == .standalone }
            .sorted { lhs, rhs in
                if lhs.isPinned != rhs.isPinned { return lhs.isPinned && !rhs.isPinned }
                switch settings.libraryOrder {
                case .recent:
                    return lhs.updatedAt > rhs.updatedAt
                case .created:
                    return lhs.createdAt > rhs.createdAt
                case .alphabetical:
                    let order = Self.sortTitle(lhs).localizedStandardCompare(Self.sortTitle(rhs))
                    if order == .orderedSame { return lhs.createdAt > rhs.createdAt }
                    return order == .orderedAscending
                }
            }
    }

    private static func sortTitle(_ note: Note) -> String {
        let title = note.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? "Untitled" : title
    }

    private let listWidth: CGFloat = 236

    private var sidebarSpring: Animation {
        .spring(response: 0.38, dampingFraction: 0.9)
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebarRail
            noteList
                .frame(width: listWidth, alignment: .leading)
                .offset(x: store.librarySidebarHidden ? -listWidth : 0)
                .frame(width: store.librarySidebarHidden ? 0 : listWidth, alignment: .leading)
                .clipped()
                .allowsHitTesting(!store.librarySidebarHidden)
                .accessibilityHidden(store.librarySidebarHidden)
            editorPane
        }
        .animation(sidebarSpring, value: store.librarySidebarHidden)
        .background(DailyTheme.paper(colorScheme, theme: settings.theme))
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

    private var sidebarRail: some View {
        VStack(spacing: 0) {
            Button {
                store.librarySidebarHidden.toggle()
            } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.body.weight(.medium))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .help(store.librarySidebarHidden ? "Show note list" : "Hide note list")
            .padding(.top, 12)
            Spacer()
        }
        .frame(width: 44)
        .background(DailyTheme.paper(colorScheme, theme: settings.theme))
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(width: 1)
        }
    }

    private var noteList: some View {
        VStack(alignment: .leading, spacing: 0) {
            noteListHeader
            if notes.isEmpty {
                Text("Notes you keep outside the journal show up here.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(16)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(Array(notes.enumerated()), id: \.element.id) { index, note in
                            noteRow(note, index: index)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 12)
                }
            }
        }
        .background(DailyTheme.paper(colorScheme, theme: settings.theme))
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(width: 1)
        }
    }

    private var noteListHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Notes")
                .font(.system(.title3, design: .serif).weight(.semibold))
            Text("\(notes.count)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.tertiary)
            Spacer(minLength: 4)
            Menu {
                ForEach(AppSettings.LibraryOrder.allCases) { order in
                    Toggle(order.label, isOn: Binding(
                        get: { settings.libraryOrder == order },
                        set: { _ in settings.libraryOrder = order }
                    ))
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.body.weight(.medium))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .foregroundStyle(.secondary)
            .help(settings.libraryOrder.label)
            Button {
                let note = store.createStandalone()
                withAnimation(DailyMotion.snappy) {
                    selectedID = note.id
                }
            } label: {
                Image(systemName: "square.and.pencil")
                    .font(.body.weight(.medium))
            }
            .buttonStyle(.borderless)
            .foregroundStyle(settings.accent.color)
            .help("New note")
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 10)
    }

    @ViewBuilder
    private func noteRow(_ note: Note, index: Int) -> some View {
        let selected = selectedID == note.id
        Button {
            withAnimation(DailyMotion.gentle) {
                selectedID = note.id
            }
        } label: {
            NoteRow(note: note, selected: selected, accent: settings.accent.color, order: settings.libraryOrder)
        }
        .buttonStyle(.plain)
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
        .staggeredAppear(index: min(index, 12))
    }

    private var editorPane: some View {
        Group {
            if let note = notes.first(where: { $0.id == selectedID }) {
                VStack(spacing: 0) {
                    if !settings.focusMode {
                        editorHeader(note)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    NoteEditorView(text: $draftBody) {
                        note.body = draftBody
                        store.touch(note)
                    }
                    .id(note.id)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
                .padding(.horizontal, 24)
                .animation(DailyMotion.gentle, value: settings.focusMode)
            } else {
                ContentUnavailableView(
                    "No standalone note",
                    systemImage: "note.text",
                    description: Text("Create a note to capture ideas outside the daily stream.")
                )
            }
        }
        .background(DailyTheme.paper(colorScheme, theme: settings.theme))
    }

    private func editorHeader(_ note: Note) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Untitled", text: $draftTitle)
                .textFieldStyle(.plain)
                .font(.system(.largeTitle, design: .serif).weight(.semibold))
                .onChange(of: draftTitle) { _, value in
                    note.title = value
                    store.touch(note)
                }

            TagWrap(spacing: 6) {
                ForEach(note.tags, id: \.self) { tag in
                    HStack(spacing: 4) {
                        Text(tag)
                        Button {
                            note.tags.removeAll { $0 == tag }
                            store.touch(note)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption2.weight(.bold))
                        }
                        .buttonStyle(.plain)
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(settings.accent.color)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(settings.accent.color.opacity(0.12), in: Capsule())
                }

                TextField("Add a tag", text: $tagDraft)
                    .textFieldStyle(.plain)
                    .font(.callout)
                    .frame(minWidth: 80)
                    .onSubmit { commitTags(to: note) }
                    .onChange(of: tagDraft) { _, value in
                        guard value.contains(",") else { return }
                        commitTags(to: note)
                    }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func commitTags(to note: Note) {
        let incoming = tagDraft
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !incoming.isEmpty else {
            tagDraft = ""
            return
        }
        var tags = note.tags
        for tag in incoming where !tags.contains(tag) {
            tags.append(tag)
        }
        note.tags = tags
        store.touch(note)
        tagDraft = ""
    }

    private func syncDraft() {
        tagDraft = ""
        guard let note = notes.first(where: { $0.id == selectedID }) else {
            draftTitle = ""
            draftBody = ""
            return
        }
        draftTitle = note.title
        draftBody = note.body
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
    let selected: Bool
    let accent: Color
    let order: AppSettings.LibraryOrder

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if note.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.caption2)
                        .foregroundStyle(accent)
                }
                Text(note.title.isEmpty ? "Untitled" : note.title)
                    .font(.system(.body, design: .serif).weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(order == .created ? note.createdAt : note.updatedAt, format: .dateTime.month(.abbreviated).day())
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            Text(Self.snippet(note.body))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            if !note.tags.isEmpty {
                Text(note.tags.joined(separator: "  ·  "))
                    .font(.caption2)
                    .foregroundStyle(accent.opacity(0.9))
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(selected ? accent.opacity(0.14) : Color.clear)
        )
    }

    private static func snippet(_ body: String) -> String {
        let lines = body.split(whereSeparator: \.isNewline).compactMap { raw -> String? in
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { return nil }
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") { return nil }
            var text = String(trimmed)
            if let heading = text.wholeMatch(of: #/^#{1,6}[ \t]+(.+)$/#) {
                text = String(heading.1)
            }
            if let task = text.wholeMatch(of: #/^[-*+][ \t]+\[[ xX]\][ \t]+(.+)$/#) {
                text = String(task.1)
            } else if let bullet = text.wholeMatch(of: #/^[-*+][ \t]+(.+)$/#) {
                text = String(bullet.1)
            }
            text = text.replacingOccurrences(of: "`", with: "")
            let cleaned = text.trimmingCharacters(in: .whitespaces)
            return cleaned.isEmpty ? nil : cleaned
        }
        let joined = lines.joined(separator: " ")
        return joined.isEmpty ? "Empty note" : joined
    }
}

private struct TagWrap: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 480
        let rows = rows(for: subviews, maxWidth: width)
        let height = rows.reduce(CGFloat(0)) { $0 + $1.height } + spacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = rows(for: subviews, maxWidth: bounds.width)
        var y = bounds.minY
        var index = 0
        for row in rows {
            var x = bounds.minX
            for size in row.sizes {
                subviews[index].place(
                    at: CGPoint(x: x, y: y),
                    proposal: ProposedViewSize(width: size.width, height: size.height)
                )
                x += size.width + spacing
                index += 1
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var sizes: [CGSize]
        var height: CGFloat
    }

    private func rows(for subviews: Subviews, maxWidth: CGFloat) -> [Row] {
        var rows: [Row] = []
        var current: [CGSize] = []
        var rowWidth: CGFloat = 0
        var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            let next = rowWidth == 0 ? size.width : rowWidth + spacing + size.width
            if next > maxWidth, !current.isEmpty {
                rows.append(Row(sizes: current, height: rowHeight))
                current = [size]
                rowWidth = size.width
                rowHeight = size.height
            } else {
                current.append(size)
                rowWidth = next
                rowHeight = max(rowHeight, size.height)
            }
        }
        if !current.isEmpty {
            rows.append(Row(sizes: current, height: rowHeight))
        }
        return rows
    }
}
