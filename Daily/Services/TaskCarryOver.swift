import Foundation

enum TaskCarryOver {
    private static let openTaskPattern = #/(?m)^(\s*- \[ \] .*)$/#

    static func openTasks(in body: String) -> [String] {
        body.matches(of: openTaskPattern).map { String($0.1) }
    }

    static func prependTasks(_ tasks: [String], to body: String) -> String {
        guard !tasks.isEmpty else { return body }
        let block = """
        ## Carried over
        \(tasks.joined(separator: "\n"))

        """
        if body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return block
        }
        // Insert after first heading if present
        if let firstNewline = body.firstIndex(of: "\n") {
            let head = String(body[..<firstNewline])
            let rest = String(body[body.index(after: firstNewline)...])
            if head.hasPrefix("#") {
                return head + "\n\n" + block + rest.trimmingCharacters(in: .newlines) + "\n"
            }
        }
        return block + body
    }

    static func toggleCheckbox(in line: String) -> String? {
        if line.contains("- [ ]") {
            return line.replacingOccurrences(of: "- [ ]", with: "- [x]")
        }
        if line.contains("- [x]") {
            return line.replacingOccurrences(of: "- [x]", with: "- [ ]")
        }
        if line.contains("- [X]") {
            return line.replacingOccurrences(of: "- [X]", with: "- [ ]")
        }
        return nil
    }
}
