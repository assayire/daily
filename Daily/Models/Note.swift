import Foundation
import SwiftData

enum NoteKind: String, Codable, CaseIterable {
    case daily
    case standalone
}

@Model
final class Note {
    var id: UUID
    var kindRaw: String
    var title: String
    var body: String
    var dayKey: String?
    var tagsCSV: String
    var isPinned: Bool
    var createdAt: Date
    var updatedAt: Date

    init(
        kind: NoteKind,
        title: String = "",
        body: String = "",
        dayKey: String? = nil,
        tags: [String] = [],
        isPinned: Bool = false,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = UUID()
        self.kindRaw = kind.rawValue
        self.title = title
        self.body = body
        self.dayKey = dayKey
        self.tagsCSV = tags.joined(separator: ",")
        self.isPinned = isPinned
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var kind: NoteKind {
        get { NoteKind(rawValue: kindRaw) ?? .standalone }
        set { kindRaw = newValue.rawValue }
    }

    var tags: [String] {
        get {
            tagsCSV
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }
        set {
            tagsCSV = newValue
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .joined(separator: ",")
        }
    }

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
    }

    static func date(fromDayKey key: String, calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    static func defaultDailyTemplate(for date: Date) -> String {
        ""
    }

    var openTaskCount: Int {
        body.matches(of: #/- \[ \]/#).count
    }
}
