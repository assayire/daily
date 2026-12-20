import AppKit
import SwiftUI

/// One continuous Markdown document. The line containing the caret shows raw
/// Markdown; every other line is rendered. Selection, arrows, and Select All
/// work across the whole note.
struct LiveMarkdownEditor: View {
    @Binding var text: String
    var onChange: (() -> Void)? = nil
    var focusOnAppear: Bool = false
    var isEditing: Bool = true

    @Environment(AppSettings.self) private var settings

    var body: some View {
        LivePreviewRepresentable(
            text: $text,
            bodyFont: settings.nsBodyFont,
            codeFont: settings.nsCodeFont,
            lineSpacing: settings.density.lineSpacing,
            focusOnAppear: focusOnAppear,
            isEditing: isEditing,
            onChange: onChange
        )
    }
}

private struct LivePreviewRepresentable: NSViewRepresentable {
    @Binding var text: String
    var bodyFont: NSFont
    var codeFont: NSFont
    var lineSpacing: CGFloat
    var focusOnAppear: Bool
    var isEditing: Bool
    var onChange: (() -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let storage = NSTextStorage(string: text)
        let layout = LiveLayoutManager()
        let container = NSTextContainer(size: NSSize(width: 600, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        container.heightTracksTextView = false
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)

        let textView = ModeTextView(frame: NSRect(x: 0, y: 0, width: 600, height: 400), textContainer: container)
        textView.delegate = context.coordinator
        layout.delegate = context.coordinator
        textView.isRichText = true
        textView.isEditable = isEditing
        textView.isSelectable = true
        textView.allowsUndo = true
        textView.usesFindBar = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.drawsBackground = false
        textView.backgroundColor = NSColor.clear
        textView.textColor = NSColor.labelColor
        textView.insertionPointColor = NSColor.labelColor
        textView.textContainerInset = NSSize(width: 28, height: 20)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.minSize = NSSize(width: 0, height: 0)

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.documentView = textView
        context.coordinator.textView = textView
        context.coordinator.wasEditing = isEditing
        context.coordinator.applyStyles()
        context.coordinator.focusIfNeeded()
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = context.coordinator.textView else { return }
        textView.isEditable = isEditing
        if context.coordinator.wasEditing != isEditing {
            context.coordinator.wasEditing = isEditing
            if isEditing {
                context.coordinator.beginEditing()
            } else {
                textView.window?.makeFirstResponder(nil)
            }
        }
        if textView.string != text {
            let selection = textView.selectedRange()
            context.coordinator.isStyling = true
            textView.string = text
            let length = (text as NSString).length
            let location = min(selection.location, length)
            let span = min(selection.length, length - location)
            textView.setSelectedRange(NSRange(location: location, length: span))
            context.coordinator.isStyling = false
        }
        context.coordinator.applyStyles()
        context.coordinator.focusIfNeeded()
    }

    final class Coordinator: NSObject, NSTextViewDelegate, NSLayoutManagerDelegate {
        var parent: LivePreviewRepresentable
        weak var textView: NSTextView?
        var isStyling = false
        var didFocus = false
        var wasEditing = true
        var hidden = IndexSet()
        var markers: [Int: UniChar] = [:]

        init(_ parent: LivePreviewRepresentable) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard !isStyling, let textView else { return }
            parent.text = textView.string
            parent.onChange?()
            applyStyles()
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard !isStyling else { return }
            applyStyles()
        }

        func textView(_ view: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSText.paste(_:)) {
                view.pasteAsPlainText(nil)
                return true
            }
            return false
        }

        func beginEditing() {
            guard let textView, let window = textView.window else { return }
            window.makeFirstResponder(textView)
            applyStyles()
        }

        func focusIfNeeded() {
            guard parent.focusOnAppear, !didFocus, let textView else { return }
            didFocus = true
            DispatchQueue.main.async { [weak self, weak textView] in
                guard let textView, let window = textView.window else { return }
                window.makeFirstResponder(textView)
                let end = (textView.string as NSString).length
                textView.setSelectedRange(NSRange(location: end, length: 0))
                self?.applyStyles()
            }
        }

        func applyStyles() {
            guard let textView, let storage = textView.textStorage, !isStyling else { return }
            isStyling = true
            defer { isStyling = false }

            textView.undoManager?.disableUndoRegistration()
            defer { textView.undoManager?.enableUndoRegistration() }

            let styled = LivePreviewStyler.style(
                storage: storage,
                selection: textView.selectedRange(),
                isEditing: parent.isEditing,
                bodyFont: parent.bodyFont,
                codeFont: parent.codeFont,
                lineSpacing: parent.lineSpacing
            )
            hidden = styled.hidden
            markers = styled.markers

            let full = NSRange(location: 0, length: storage.length)
            textView.layoutManager?.invalidateGlyphs(forCharacterRange: full, changeInLength: 0, actualCharacterRange: nil)
            textView.layoutManager?.invalidateLayout(forCharacterRange: full, actualCharacterRange: nil)
            textView.typingAttributes = [
                .font: parent.bodyFont,
                .foregroundColor: NSColor.labelColor,
                .paragraphStyle: LivePreviewStyler.bodyParagraph(lineSpacing: parent.lineSpacing)
            ]
        }

        func layoutManager(
            _ layoutManager: NSLayoutManager,
            shouldGenerateGlyphs glyphs: UnsafePointer<CGGlyph>,
            properties props: UnsafePointer<NSLayoutManager.GlyphProperty>,
            characterIndexes charIndexes: UnsafePointer<Int>,
            font aFont: NSFont,
            forGlyphRange glyphRange: NSRange
        ) -> Int {
            let count = glyphRange.length
            guard count > 0, !hidden.isEmpty || !markers.isEmpty else { return 0 }

            let glyphBuffer = UnsafeMutablePointer<CGGlyph>.allocate(capacity: count)
            let propBuffer = UnsafeMutablePointer<NSLayoutManager.GlyphProperty>.allocate(capacity: count)
            defer {
                glyphBuffer.deallocate()
                propBuffer.deallocate()
            }
            var changed = false
            for index in 0..<count {
                glyphBuffer[index] = glyphs[index]
                propBuffer[index] = props[index]
                let charIndex = charIndexes[index]
                if hidden.contains(charIndex) {
                    propBuffer[index] = .null
                    changed = true
                } else if let marker = markers[charIndex] {
                    var character = marker
                    var glyph = CGGlyph(0)
                    if CTFontGetGlyphsForCharacters(aFont, &character, &glyph, 1), glyph != 0 {
                        glyphBuffer[index] = glyph
                        changed = true
                    }
                }
            }
            guard changed else { return 0 }
            layoutManager.setGlyphs(
                glyphBuffer,
                properties: propBuffer,
                characterIndexes: charIndexes,
                font: aFont,
                forGlyphRange: glyphRange
            )
            return count
        }
    }
}

private extension NSAttributedString.Key {
    static let liveCodeBlock = NSAttributedString.Key("liveCodeBlock")
}

private final class ModeTextView: NSTextView {
    override func keyDown(with event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags == .command, event.charactersIgnoringModifiers?.lowercased() == "e" {
            NotificationCenter.default.post(name: .dailyToggleEditing, object: nil)
            return
        }
        super.keyDown(with: event)
    }
}

private final class LiveLayoutManager: NSLayoutManager {
    override func drawBackground(forGlyphRange glyphsToShow: NSRange, at origin: NSPoint) {
        guard let storage = textStorage, let container = textContainers.first else {
            super.drawBackground(forGlyphRange: glyphsToShow, at: origin)
            return
        }
        let charRange = characterRange(forGlyphRange: glyphsToShow, actualGlyphRange: nil)
        if charRange.length > 0 {
            storage.enumerateAttribute(.liveCodeBlock, in: charRange) { value, range, _ in
                guard value as? Bool == true else { return }
                let glyphRange = self.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
                guard glyphRange.length > 0 else { return }
                var union: NSRect?
                self.enumerateEnclosingRects(
                    forGlyphRange: glyphRange,
                    withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0),
                    in: container
                ) { rect, _ in
                    let shifted = rect.offsetBy(dx: origin.x, dy: origin.y)
                    union = union.map { $0.union(shifted) } ?? shifted
                }
                if let union {
                    let padded = union.insetBy(dx: -10, dy: -6)
                    NSColor.labelColor.withAlphaComponent(0.06).setFill()
                    NSBezierPath(roundedRect: padded, xRadius: 8, yRadius: 8).fill()
                }
            }
        }
        super.drawBackground(forGlyphRange: glyphsToShow, at: origin)
    }
}

private enum LivePreviewStyler {
    static func bodyParagraph(lineSpacing: CGFloat) -> NSParagraphStyle {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = lineSpacing
        paragraph.paragraphSpacing = 4
        return paragraph
    }

    struct StyleResult {
        var hidden = IndexSet()
        var markers: [Int: UniChar] = [:]
    }

    static func style(
        storage: NSTextStorage,
        selection: NSRange,
        isEditing: Bool,
        bodyFont: NSFont,
        codeFont: NSFont,
        lineSpacing: CGFloat
    ) -> StyleResult {
        let string = storage.string as NSString
        var hidden = IndexSet()
        var markers: [Int: UniChar] = [:]
        storage.beginEditing()

        let baseParagraph = bodyParagraph(lineSpacing: lineSpacing)
        let full = NSRange(location: 0, length: string.length)
        if full.length > 0 {
            storage.setAttributes([
                .font: bodyFont,
                .foregroundColor: NSColor.labelColor,
                .paragraphStyle: baseParagraph
            ], range: full)
        }

        let lines = lineSpans(in: string)
        let blocks = codeBlocks(in: lines, string: string)
        var commentCarry = false
        var carryBlock = -1

        for line in lines {
            if let block = blocks.first(where: { line.content.location >= $0.full.location && line.content.location < NSMaxRange($0.full) }) {
                if carryBlock != block.full.location {
                    carryBlock = block.full.location
                    commentCarry = false
                }
                styleCodeLine(
                    line,
                    block: block,
                    string: string,
                    storage: storage,
                    codeFont: codeFont,
                    selection: selection,
                    isEditing: isEditing,
                    inBlockComment: &commentCarry,
                    hidden: &hidden
                )
                continue
            }

            let active = isEditing && lineIsActive(line.content, selection: selection)
            let raw = string.substring(with: line.content)
            if active { continue }

            if let heading = headingPrefix(in: raw) {
                let prefix = NSRange(location: line.content.location, length: heading.prefixLength)
                hidden.insert(integersIn: prefix.location..<NSMaxRange(prefix))
                let level = heading.level
                let size = bodyFont.pointSize + CGFloat(max(0, 5 - level) * 3 + 2)
                let font = NSFont(name: bodyFont.fontName, size: size) ?? NSFont.systemFont(ofSize: size, weight: level <= 2 ? .semibold : .medium)
                let textRange = NSRange(location: NSMaxRange(prefix), length: line.content.length - prefix.length)
                if textRange.length > 0 {
                    storage.addAttribute(.font, value: font, range: textRange)
                }
                let paragraph = NSMutableParagraphStyle()
                paragraph.lineSpacing = lineSpacing
                paragraph.paragraphSpacingBefore = level == 1 ? 14 : 8
                paragraph.paragraphSpacing = 4
                storage.addAttribute(.paragraphStyle, value: paragraph, range: line.full)
                continue
            }

            if let task = taskPrefix(in: raw) {
                let markerIndex = line.content.location + task.markerOffset
                // U+2610 is missing from the system font, so an empty box never drew.
                markers[markerIndex] = task.checked ? 0x2611 : 0x25A1
                let markerFont = NSFont.systemFont(ofSize: bodyFont.pointSize)
                let markerRange = NSRange(location: markerIndex, length: 1)
                storage.addAttribute(.font, value: markerFont, range: markerRange)
                storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: markerRange)
                storage.addAttribute(.kern, value: 8, range: markerRange)
                let hideStart = markerIndex + 1
                let hideEnd = line.content.location + task.prefixLength - task.trailingSpace
                if hideEnd > hideStart {
                    hidden.insert(integersIn: hideStart..<hideEnd)
                }
                let rest = NSRange(location: hideEnd, length: max(0, NSMaxRange(line.content) - hideEnd))
                if task.checked, rest.length > 0 {
                    storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: rest)
                    storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: rest)
                }
                applyInline(in: rest, storage: storage, string: string, bodyFont: bodyFont, codeFont: codeFont, hidden: &hidden)
                continue
            }

            if let bullet = bulletPrefix(in: raw) {
                let markerIndex = line.content.location + bullet.markerOffset
                markers[markerIndex] = 0x2022
                let markerFont = NSFont.systemFont(ofSize: bodyFont.pointSize)
                storage.addAttribute(.font, value: markerFont, range: NSRange(location: markerIndex, length: 1))
                storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: NSRange(location: markerIndex, length: 1))
                let rest = NSRange(
                    location: line.content.location + bullet.prefixLength,
                    length: max(0, line.content.length - bullet.prefixLength)
                )
                applyInline(in: rest, storage: storage, string: string, bodyFont: bodyFont, codeFont: codeFont, hidden: &hidden)
                continue
            }

            applyInline(in: line.content, storage: storage, string: string, bodyFont: bodyFont, codeFont: codeFont, hidden: &hidden)
        }

        for block in blocks {
            guard block.full.length > 0 else { continue }
            storage.addAttribute(.liveCodeBlock, value: true, range: block.full)
        }

        storage.endEditing()
        return StyleResult(hidden: hidden, markers: markers)
    }

    private struct CodeBlock {
        var full: NSRange
        var openingContent: NSRange
        var closingContent: NSRange?
        var language: String
    }

    private struct FenceMark {
        var tickLocation: Int
        var tickLength: Int
    }

    private static func codeBlocks(in lines: [LineSpan], string: NSString) -> [CodeBlock] {
        var blocks: [CodeBlock] = []
        var index = 0
        while index < lines.count {
            let opening = string.substring(with: lines[index].content)
            guard fenceMark(in: opening) != nil else {
                index += 1
                continue
            }
            var closeIndex: Int?
            var look = index + 1
            while look < lines.count {
                let candidate = string.substring(with: lines[look].content)
                if fenceMark(in: candidate) != nil {
                    closeIndex = look
                    break
                }
                look += 1
            }
            let end = closeIndex.map { NSMaxRange(lines[$0].full) } ?? (lines.last.map { NSMaxRange($0.full) } ?? NSMaxRange(lines[index].full))
            let start = lines[index].full.location
            blocks.append(CodeBlock(
                full: NSRange(location: start, length: end - start),
                openingContent: lines[index].content,
                closingContent: closeIndex.map { lines[$0].content },
                language: fenceLanguage(in: opening)
            ))
            index = (closeIndex ?? lines.count - 1) + 1
        }
        return blocks
    }

    private static func fenceMark(in line: String) -> FenceMark? {
        guard let match = line.wholeMatch(of: #/^(\s*)(`{3,}|~{3,})[ \t]*([^`~]*)$/#) else { return nil }
        return FenceMark(tickLocation: match.1.count, tickLength: match.2.count)
    }

    private static func fenceLanguage(in line: String) -> String {
        guard let match = line.wholeMatch(of: #/^\s*(?:`{3,}|~{3,})[ \t]*([^`~\s]*)/#) else { return "" }
        return String(match.1).lowercased()
    }

    private static func styleCodeLine(
        _ line: LineSpan,
        block: CodeBlock,
        string: NSString,
        storage: NSTextStorage,
        codeFont: NSFont,
        selection: NSRange,
        isEditing: Bool,
        inBlockComment: inout Bool,
        hidden: inout IndexSet
    ) {
        let blockEnd = NSMaxRange(block.full)
        let editing = isEditing && (NSIntersectionRange(block.full, selection).length > 0
            || (selection.length == 0
                && selection.location >= block.full.location
                && (selection.location < blockEnd || selection.location == string.length)))
        let raw = string.substring(with: line.content)
        let isOpening = line.content.location == block.openingContent.location
        let isClosing = block.closingContent.map { line.content.location == $0.location } ?? false
        let isFirst = line.full.location == block.full.location
        let isLast = NSMaxRange(line.full) == NSMaxRange(block.full) || (block.closingContent == nil && NSMaxRange(line.full) >= NSMaxRange(block.full))

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 2
        paragraph.headIndent = 16
        paragraph.firstLineHeadIndent = 16
        paragraph.paragraphSpacingBefore = isFirst ? 14 : 0
        paragraph.paragraphSpacing = isLast ? 14 : 1
        paragraph.minimumLineHeight = codeFont.pointSize + 4
        storage.addAttribute(.paragraphStyle, value: paragraph, range: line.full)
        storage.addAttribute(.font, value: codeFont, range: line.full)
        storage.addAttribute(.foregroundColor, value: NSColor.labelColor, range: line.content)

        if !isOpening && !isClosing && line.content.length > 0 {
            CodeHighlighter.color(
                line: string.substring(with: line.content) as NSString,
                origin: line.content.location,
                language: block.language,
                inBlockComment: &inBlockComment,
                storage: storage
            )
        }

        if editing { return }
        if (isOpening || isClosing), let mark = fenceMark(in: raw) {
            let ticks = NSRange(location: line.content.location + mark.tickLocation, length: mark.tickLength)
            hidden.insert(integersIn: ticks.location..<NSMaxRange(ticks))
            if isOpening {
                let languageStart = NSMaxRange(ticks)
                let languageLength = NSMaxRange(line.content) - languageStart
                if languageLength > 0 {
                    let caption = NSFont.systemFont(ofSize: max(11, codeFont.pointSize - 2), weight: .medium)
                    storage.addAttribute(.font, value: caption, range: NSRange(location: languageStart, length: languageLength))
                    storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: NSRange(location: languageStart, length: languageLength))
                }
            }
        }
    }

    private struct LineSpan {
        var content: NSRange
        var full: NSRange
    }

    private static func lineSpans(in string: NSString) -> [LineSpan] {
        let length = string.length
        if length == 0 {
            return [LineSpan(content: NSRange(location: 0, length: 0), full: NSRange(location: 0, length: 0))]
        }
        var spans: [LineSpan] = []
        var index = 0
        while index < length {
            let rest = NSRange(location: index, length: length - index)
            let newline = string.rangeOfCharacter(from: .newlines, options: [], range: rest)
            if newline.location == NSNotFound {
                spans.append(LineSpan(content: rest, full: rest))
                break
            }
            let content = NSRange(location: index, length: newline.location - index)
            let full = NSRange(location: index, length: NSMaxRange(newline) - index)
            spans.append(LineSpan(content: content, full: full))
            index = NSMaxRange(newline)
        }
        return spans
    }

    private static func lineIsActive(_ content: NSRange, selection: NSRange) -> Bool {
        if selection.length == 0 {
            return selection.location >= content.location && selection.location <= NSMaxRange(content)
        }
        return NSIntersectionRange(content, selection).length > 0
            || (selection.location >= content.location && selection.location < NSMaxRange(content))
    }

    private static func headingPrefix(in line: String) -> (level: Int, prefixLength: Int)? {
        guard let match = line.wholeMatch(of: #/^(#{1,6})([ \t]+)(.*)$/#) else { return nil }
        return (match.1.count, match.1.count + match.2.count)
    }

    private static func taskPrefix(in line: String) -> (markerOffset: Int, prefixLength: Int, trailingSpace: Int, checked: Bool)? {
        guard let match = line.prefixMatch(of: #/^(\s*)- \[([ xX])\]([ \t]+)/#) else { return nil }
        let token = String(match.2)
        return (match.1.count, match.0.count, match.3.count, token == "x" || token == "X")
    }

    private static func bulletPrefix(in line: String) -> (markerOffset: Int, prefixLength: Int)? {
        guard let match = line.prefixMatch(of: #/^(\s*)([-*+])[ \t]+/#) else { return nil }
        return (match.1.count, match.0.count)
    }

    private static func applyInline(
        in range: NSRange,
        storage: NSTextStorage,
        string: NSString,
        bodyFont: NSFont,
        codeFont: NSFont,
        hidden: inout IndexSet
    ) {
        guard range.length > 0 else { return }
        let source = string.substring(with: range) as NSString

        func hide(_ local: NSRange) {
            guard local.location != NSNotFound, local.length > 0 else { return }
            let absolute = NSRange(location: range.location + local.location, length: local.length)
            hidden.insert(integersIn: absolute.location..<NSMaxRange(absolute))
        }

        if let code = try? NSRegularExpression(pattern: "`([^`]+)`") {
            code.enumerateMatches(in: source as String, range: NSRange(location: 0, length: source.length)) { match, _, _ in
                guard let match else { return }
                hide(NSRange(location: match.range.location, length: 1))
                hide(NSRange(location: NSMaxRange(match.range) - 1, length: 1))
                let inner = match.range(at: 1)
                if inner.length > 0 {
                    let innerRange = NSRange(location: range.location + inner.location, length: inner.length)
                    storage.addAttribute(.font, value: codeFont, range: innerRange)
                    storage.addAttribute(.foregroundColor, value: NSColor.controlAccentColor, range: innerRange)
                }
            }
        }

        if let bold = try? NSRegularExpression(pattern: "\\*\\*([^*]+)\\*\\*") {
            bold.enumerateMatches(in: source as String, range: NSRange(location: 0, length: source.length)) { match, _, _ in
                guard let match else { return }
                hide(NSRange(location: match.range.location, length: 2))
                hide(NSRange(location: NSMaxRange(match.range) - 2, length: 2))
                let inner = match.range(at: 1)
                if inner.length > 0 {
                    let font = NSFontManager.shared.convert(bodyFont, toHaveTrait: .boldFontMask)
                    storage.addAttribute(.font, value: font, range: NSRange(location: range.location + inner.location, length: inner.length))
                }
            }
        }

        if let italic = try? NSRegularExpression(pattern: "(?<!\\*)\\*([^*]+)\\*(?!\\*)") {
            italic.enumerateMatches(in: source as String, range: NSRange(location: 0, length: source.length)) { match, _, _ in
                guard let match else { return }
                hide(NSRange(location: match.range.location, length: 1))
                hide(NSRange(location: NSMaxRange(match.range) - 1, length: 1))
                let inner = match.range(at: 1)
                if inner.length > 0 {
                    let font = NSFontManager.shared.convert(bodyFont, toHaveTrait: .italicFontMask)
                    storage.addAttribute(.font, value: font, range: NSRange(location: range.location + inner.location, length: inner.length))
                }
            }
        }

        if let link = try? NSRegularExpression(pattern: "\\[([^\\]]+)\\]\\(([^)]+)\\)") {
            link.enumerateMatches(in: source as String, range: NSRange(location: 0, length: source.length)) { match, _, _ in
                guard let match else { return }
                hide(NSRange(location: match.range.location, length: 1))
                let label = match.range(at: 1)
                let urlStart = NSMaxRange(label)
                let tail = NSMaxRange(match.range) - urlStart
                if tail > 0 {
                    hide(NSRange(location: urlStart, length: tail))
                }
                if label.length > 0 {
                    storage.addAttribute(.foregroundColor, value: NSColor.linkColor, range: NSRange(location: range.location + label.location, length: label.length))
                    storage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: NSRange(location: range.location + label.location, length: label.length))
                }
            }
        }
    }
}

private enum CodeHighlighter {
    private static let keywords: Set<String> = [
        "if", "else", "for", "while", "return", "func", "function", "class", "struct", "enum",
        "var", "let", "val", "def", "import", "package", "public", "private", "protected",
        "static", "void", "int", "bool", "boolean", "true", "false", "nil", "null", "switch",
        "case", "break", "continue", "new", "try", "catch", "throw", "throws", "async", "await",
        "override", "final", "extends", "implements", "interface", "fun", "object", "trait",
        "sealed", "match", "yield", "this", "super", "self", "in", "of", "const", "export",
        "default", "from", "type", "typealias", "protocol", "extension", "guard", "where",
        "as", "is", "do", "defer", "init", "deinit", "internal", "open", "fileprivate",
        "mutating", "some", "any", "select", "from", "where", "and", "or", "not", "join",
        "insert", "update", "delete", "create", "table", "into", "values", "with", "when",
        "elif", "except", "finally", "lambda", "pass", "raise", "nonlocal", "global",
        "fn", "mut", "impl", "pub", "use", "mod", "crate", "move", "dyn", "ref", "loop",
        "package", "go", "defer", "chan", "map", "range", "type", "interface"
    ]

    static func color(
        line: NSString,
        origin: Int,
        language: String,
        inBlockComment: inout Bool,
        storage: NSTextStorage
    ) {
        let length = line.length
        var index = 0
        let hashComments = ["py", "python", "sh", "bash", "zsh", "shell", "rb", "ruby", "yaml", "yml"].contains(language)
        let dashComments = language == "sql"
        let slashComments = !hashComments

        func paint(_ range: NSRange, _ color: NSColor, italic: Bool = false) {
            guard range.length > 0 else { return }
            let absolute = NSRange(location: origin + range.location, length: range.length)
            storage.addAttribute(.foregroundColor, value: color, range: absolute)
            if italic {
                storage.addAttribute(.obliqueness, value: 0.12, range: absolute)
            }
        }

        if inBlockComment {
            let close = line.range(of: "*/")
            if close.location == NSNotFound {
                paint(NSRange(location: 0, length: length), .secondaryLabelColor, italic: true)
                return
            }
            paint(NSRange(location: 0, length: NSMaxRange(close)), .secondaryLabelColor, italic: true)
            inBlockComment = false
            index = NSMaxRange(close)
        }

        while index < length {
            let character = line.character(at: index)

            if slashComments, index + 1 < length, character == 47, line.character(at: index + 1) == 47 {
                paint(NSRange(location: index, length: length - index), .secondaryLabelColor, italic: true)
                return
            }
            if hashComments, character == 35 {
                paint(NSRange(location: index, length: length - index), .secondaryLabelColor, italic: true)
                return
            }
            if dashComments, index + 1 < length, character == 45, line.character(at: index + 1) == 45 {
                paint(NSRange(location: index, length: length - index), .secondaryLabelColor, italic: true)
                return
            }
            if index + 1 < length, character == 47, line.character(at: index + 1) == 42 {
                let rest = NSRange(location: index + 2, length: length - (index + 2))
                let close = rest.length > 0 ? line.range(of: "*/", options: [], range: rest) : NSRange(location: NSNotFound, length: 0)
                if close.location == NSNotFound {
                    paint(NSRange(location: index, length: length - index), .secondaryLabelColor, italic: true)
                    inBlockComment = true
                    return
                }
                paint(NSRange(location: index, length: NSMaxRange(close) - index), .secondaryLabelColor, italic: true)
                index = NSMaxRange(close)
                continue
            }
            if character == 34 || character == 39 {
                let quote = character
                var cursor = index + 1
                while cursor < length {
                    if line.character(at: cursor) == 92, cursor + 1 < length {
                        cursor += 2
                        continue
                    }
                    if line.character(at: cursor) == quote {
                        cursor += 1
                        break
                    }
                    cursor += 1
                }
                paint(NSRange(location: index, length: cursor - index), .systemRed)
                index = cursor
                continue
            }
            if character >= 48 && character <= 57 {
                var cursor = index + 1
                while cursor < length {
                    let next = line.character(at: cursor)
                    let isDigit = (next >= 48 && next <= 57) || next == 46 || next == 95 || (next >= 65 && next <= 70) || (next >= 97 && next <= 102) || next == 120 || next == 88
                    if !isDigit { break }
                    cursor += 1
                }
                paint(NSRange(location: index, length: cursor - index), .systemTeal)
                index = cursor
                continue
            }
            let isIdentStart = character == 95 || (character >= 65 && character <= 90) || (character >= 97 && character <= 122)
            if isIdentStart {
                var cursor = index + 1
                while cursor < length {
                    let next = line.character(at: cursor)
                    let isIdent = next == 95 || (next >= 65 && next <= 90) || (next >= 97 && next <= 122) || (next >= 48 && next <= 57)
                    if !isIdent { break }
                    cursor += 1
                }
                let word = line.substring(with: NSRange(location: index, length: cursor - index))
                if keywords.contains(word) {
                    paint(NSRange(location: index, length: cursor - index), .systemPurple)
                } else if let first = word.first, first.isUppercase {
                    paint(NSRange(location: index, length: cursor - index), .systemBlue)
                } else if cursor < length, line.character(at: cursor) == 40 {
                    paint(NSRange(location: index, length: cursor - index), .systemGreen)
                }
                index = cursor
                continue
            }
            index += 1
        }
    }
}
