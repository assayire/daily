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

    /// Flips only the task marker at the start of the line. Later `- [ ]` text is left alone.
    static func toggleCheckbox(in line: String) -> String? {
        if let match = line.prefixMatch(of: #/^(\s*)- \[ \](.*)/#) {
            return line.replacingCharacters(in: match.range, with: String(match.1) + "- [x]" + String(match.2))
        }
        if let match = line.prefixMatch(of: #/^(\s*)- \[[xX]\](.*)/#) {
            return line.replacingCharacters(in: match.range, with: String(match.1) + "- [ ]" + String(match.2))
        }
        return nil
    }
}
