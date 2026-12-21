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
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        LivePreviewRepresentable(
            text: $text,
            bodyFont: settings.nsBodyFont,
            codeFont: settings.nsCodeFont,
            lineSpacing: settings.density.lineSpacing,
            accent: settings.accent.nsColor,
            pageColor: pageNSColor(settings.theme, colorScheme),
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
    var accent: NSColor
    var pageColor: NSColor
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
        container.lineFragmentPadding = 0
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)

        let textView = ModeTextView(frame: NSRect(x: 0, y: 0, width: 600, height: 80), textContainer: container)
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
        textView.textContainerInset = NSSize(width: 20, height: 20)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.minSize = NSSize(width: 0, height: 0)

        let scroll = FittingScrollView()
        scroll.hasVerticalScroller = false
        scroll.autohidesScrollers = true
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
        (textView as? ModeTextView)?.pageColor = pageColor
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
                lineSpacing: parent.lineSpacing,
                accent: parent.accent
            )
            hidden = styled.hidden
            markers = styled.markers

            let full = NSRange(location: 0, length: storage.length)
            textView.layoutManager?.invalidateGlyphs(forCharacterRange: full, changeInLength: 0, actualCharacterRange: nil)
            textView.layoutManager?.invalidateLayout(forCharacterRange: full, actualCharacterRange: nil)
            textView.window?.invalidateCursorRects(for: textView)
            (textView as? ModeTextView)?.invalidateCodeBlocks()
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

private func pageNSColor(_ theme: AppSettings.Theme, _ scheme: ColorScheme) -> NSColor {
    switch theme {
    case .plain:
        return .windowBackgroundColor
    case .paper:
        return scheme == .dark
            ? NSColor(srgbRed: 0.118, green: 0.112, blue: 0.102, alpha: 1)
            : NSColor(srgbRed: 0.969, green: 0.953, blue: 0.925, alpha: 1)
    }
}

private extension NSAttributedString.Key {
    static let liveCodeBlock = NSAttributedString.Key("liveCodeBlock")
    static let liveTask = NSAttributedString.Key("liveTask")
    static let liveQuote = NSAttributedString.Key("liveQuote")
}

private final class FittingScrollView: NSScrollView {
    private var isAdjusting = false

    override func layout() {
        super.layout()
        guard !isAdjusting,
              let textView = documentView as? NSTextView,
              let container = textView.textContainer,
              let layoutManager = textView.layoutManager else { return }

        let width = contentSize.width
        layoutManager.ensureLayout(for: container)
        let used = layoutManager.usedRect(for: container)
        let needed = ceil(used.height + textView.textContainerInset.height * 2)
        let visible = contentSize.height
        let height = max(needed, visible)
        let showScroller = needed > visible + 1

        isAdjusting = true
        if hasVerticalScroller != showScroller {
            hasVerticalScroller = showScroller
        }
        if abs(textView.frame.width - width) > 0.5 || abs(textView.frame.height - height) > 0.5 {
            textView.setFrameSize(NSSize(width: width, height: height))
        }
        isAdjusting = false
    }
}

private final class ModeTextView: NSTextView {
    var pageColor: NSColor = .windowBackgroundColor
    /// Card plus shadow from the last draw. The block moves down once the
    /// lines above it are styled, and this is what erases the edge it left behind.
    var drawnCodeBlockBounds: [NSRect] = []
    private var pendingLink: URL?

    func invalidateCodeBlocks() {
        guard let layout = layoutManager, let container = textContainer else { return }
        layout.ensureLayout(for: container)
        for old in drawnCodeBlockBounds {
            setNeedsDisplay(old)
        }
        for card in Self.codeBlockCards(in: self) {
            let shadow = card.offsetBy(dx: 8, dy: 6)
            setNeedsDisplay(card.union(shadow))
        }
    }

    /// One rectangle per fenced block, hugging the glyphs. Line-fragment rects
    /// include the paragraph gap above the opening fence; painting that gap
    /// left a hollow bar over the block.
    static func codeBlockCards(in textView: NSTextView) -> [NSRect] {
        guard let layout = textView.layoutManager,
              let storage = textView.textStorage,
              storage.length > 0,
              let container = textView.textContainer else { return [] }
        layout.ensureLayout(for: container)
        let inset = textView.textContainerInset
        var cards: [NSRect] = []
        storage.enumerateAttribute(.liveCodeBlock, in: NSRange(location: 0, length: storage.length)) { value, range, _ in
            guard value as? Bool == true else { return }
            let glyphs = layout.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            guard glyphs.length > 0 else { return }
            var glyph = glyphs.location
            let glyphEnd = NSMaxRange(glyphs)
            var union: NSRect?
            while glyph < glyphEnd {
                var lineGlyphs = NSRange()
                let used = layout.lineFragmentUsedRect(
                    forGlyphAt: glyph,
                    effectiveRange: &lineGlyphs,
                    withoutAdditionalLayout: true
                )
                let fragment = layout.lineFragmentRect(
                    forGlyphAt: glyph,
                    effectiveRange: nil,
                    withoutAdditionalLayout: true
                )
                // Used rect drops the paragraph gap above the fence. The fragment
                // supplies the full line width, so a short first line still fills the card.
                if used.height > 0.5, fragment.width > 0.5 {
                    let band = NSRect(
                        x: fragment.minX,
                        y: used.minY,
                        width: fragment.width,
                        height: used.height
                    )
                    let shifted = band.offsetBy(dx: inset.width, dy: inset.height)
                    union = union.map { $0.union(shifted) } ?? shifted
                }
                let next = NSMaxRange(lineGlyphs)
                if next <= glyph { break }
                glyph = next
            }
            if let union {
                cards.append(union.insetBy(dx: -10, dy: -6))
            }
        }
        return cards
    }

    override func keyDown(with event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags == .command, event.charactersIgnoringModifiers?.lowercased() == "e" {
            NotificationCenter.default.post(name: .dailyToggleEditing, object: nil)
            return
        }
        super.keyDown(with: event)
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if let index = (layoutManager as? LiveLayoutManager)?.taskIndex(at: point, in: self) {
            pendingLink = nil
            toggleTask(at: index)
            return
        }
        if let url = (layoutManager as? LiveLayoutManager)?.linkURL(at: point, in: self) {
            pendingLink = url
            return
        }
        pendingLink = nil
        super.mouseDown(with: event)
    }

    override func mouseUp(with event: NSEvent) {
        if let url = pendingLink {
            pendingLink = nil
            let point = convert(event.locationInWindow, from: nil)
            if (layoutManager as? LiveLayoutManager)?.linkURL(at: point, in: self) == url {
                openLink(url)
            }
            return
        }
        super.mouseUp(with: event)
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        guard let layout = layoutManager as? LiveLayoutManager else { return }
        for rect in layout.taskHitRects(in: self) {
            addCursorRect(rect, cursor: .pointingHand)
        }
        for rect in layout.linkHitRects(in: self) {
            addCursorRect(rect, cursor: .pointingHand)
        }
    }

    private func openLink(_ url: URL) {
        guard let scheme = url.scheme?.lowercased(), ["http", "https", "mailto"].contains(scheme) else { return }
        NSWorkspace.shared.open(url)
    }

    /// Rewrites the markdown marker. View mode is not editable, so the text view
    /// is opened for this one change and then closed again.
    private func toggleTask(at charIndex: Int) {
        guard let storage = textStorage else { return }
        let ns = storage.string as NSString
        guard charIndex >= 0, charIndex < ns.length else { return }
        let lineRange = ns.lineRange(for: NSRange(location: charIndex, length: 0))
        let line = ns.substring(with: lineRange)
        guard let toggled = TaskCarryOver.toggleCheckbox(in: line), toggled != line else { return }
        let wasEditable = isEditable
        isEditable = true
        defer { isEditable = wasEditable }
        guard shouldChangeText(in: lineRange, replacementString: toggled) else { return }
        storage.replaceCharacters(in: lineRange, with: toggled)
        didChangeText()
    }
}

private final class LiveLayoutManager: NSLayoutManager {
    override func drawBackground(forGlyphRange glyphsToShow: NSRange, at origin: NSPoint) {
        guard let view = firstTextView as? ModeTextView,
              let ctx = NSGraphicsContext.current?.cgContext else {
            super.drawBackground(forGlyphRange: glyphsToShow, at: origin)
            return
        }
        ctx.saveGState()
        ctx.resetClip()
        let cards = ModeTextView.codeBlockCards(in: view)
        let dark = view.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let silver = dark
            ? NSColor(srgbRed: 0.22, green: 0.22, blue: 0.24, alpha: 1)
            : NSColor(srgbRed: 0.753, green: 0.753, blue: 0.753, alpha: 1)
        let wash = view.pageColor.blended(withFraction: 0.06, of: .labelColor) ?? view.pageColor
        view.pageColor.setFill()
        for old in view.drawnCodeBlockBounds {
            NSBezierPath(rect: old).fill()
        }
        var drawn: [NSRect] = []
        for card in cards {
            let shadow = card.offsetBy(dx: 8, dy: 6)
            silver.setFill()
            NSBezierPath(roundedRect: shadow, xRadius: 8, yRadius: 8).fill()
            wash.setFill()
            NSBezierPath(roundedRect: card, xRadius: 8, yRadius: 8).fill()
            drawn.append(card.union(shadow).insetBy(dx: -2, dy: -2))
        }
        view.drawnCodeBlockBounds = drawn
        ctx.restoreGState()
        super.drawBackground(forGlyphRange: glyphsToShow, at: origin)
    }

    override func drawGlyphs(forGlyphRange glyphsToShow: NSRange, at origin: NSPoint) {
        super.drawGlyphs(forGlyphRange: glyphsToShow, at: origin)
        guard let storage = textStorage, storage.length > 0, textContainers.first != nil else { return }
        let shown = characterRange(forGlyphRange: glyphsToShow, actualGlyphRange: nil)
        storage.enumerateAttribute(.liveQuote, in: NSRange(location: 0, length: storage.length)) { value, _, _ in
            guard let mark = value as? LiveQuoteMark else { return }
            let bars = quoteBars(for: mark)
            for bar in bars {
                QuoteDrawing.draw(in: bar.offsetBy(dx: origin.x, dy: origin.y))
            }
        }
        storage.enumerateAttribute(.liveTask, in: NSRange(location: 0, length: storage.length)) { value, range, _ in
            guard let mark = value as? LiveTaskMark else { return }
            guard NSIntersectionRange(shown, range).length > 0 || shown.location == NSMaxRange(range) else { return }
            guard let box = checkboxFrame(for: mark) else { return }
            CheckboxDrawing.draw(in: box.offsetBy(dx: origin.x, dy: origin.y), checked: mark.checked)
        }
    }

    func taskHitRects(in textView: NSTextView) -> [NSRect] {
        taskSlots(in: textView).map(\.rect)
    }

    func taskIndex(at point: NSPoint, in textView: NSTextView) -> Int? {
        taskSlots(in: textView).first { $0.rect.contains(point) }?.charIndex
    }

    func linkHitRects(in textView: NSTextView) -> [NSRect] {
        guard let storage = textStorage, storage.length > 0, let container = textContainers.first else { return [] }
        ensureLayout(for: container)
        let inset = textView.textContainerInset
        var rects: [NSRect] = []
        storage.enumerateAttribute(.link, in: NSRange(location: 0, length: storage.length)) { value, range, _ in
            guard value != nil, range.length > 0 else { return }
            let glyphs = glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            guard glyphs.length > 0 else { return }
            enumerateEnclosingRects(
                forGlyphRange: glyphs,
                withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0),
                in: container
            ) { rect, _ in
                rects.append(rect.offsetBy(dx: inset.width, dy: inset.height))
            }
        }
        return rects
    }

    func linkURL(at point: NSPoint, in textView: NSTextView) -> URL? {
        guard let storage = textStorage, storage.length > 0, let container = textContainers.first else { return nil }
        ensureLayout(for: container)
        let local = NSPoint(
            x: point.x - textView.textContainerInset.width,
            y: point.y - textView.textContainerInset.height
        )
        let glyph = glyphIndex(for: local, in: container, fractionOfDistanceThroughGlyph: nil)
        guard glyph < numberOfGlyphs else { return nil }
        let charIndex = characterIndexForGlyph(at: glyph)
        guard charIndex < storage.length else { return nil }
        var linkRange = NSRange()
        guard let value = storage.attribute(.link, at: charIndex, effectiveRange: &linkRange) else { return nil }
        let glyphs = glyphRange(forCharacterRange: linkRange, actualCharacterRange: nil)
        guard glyphs.length > 0 else { return nil }
        var hit = false
        enumerateEnclosingRects(
            forGlyphRange: glyphs,
            withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0),
            in: container
        ) { rect, stop in
            if rect.insetBy(dx: -1, dy: -2).contains(local) {
                hit = true
                stop.pointee = true
            }
        }
        guard hit else { return nil }
        if let url = value as? URL { return url }
        if let string = value as? String { return URL(string: string) }
        return nil
    }

    private func taskSlots(in textView: NSTextView) -> [(rect: NSRect, charIndex: Int)] {
        guard let storage = textStorage, storage.length > 0, let container = textContainers.first else { return [] }
        ensureLayout(for: container)
        let inset = textView.textContainerInset
        var slots: [(NSRect, Int)] = []
        var seen = IndexSet()
        storage.enumerateAttribute(.liveTask, in: NSRange(location: 0, length: storage.length)) { value, range, _ in
            guard let mark = value as? LiveTaskMark, !seen.contains(mark.anchor) else { return }
            seen.insert(mark.anchor)
            guard let fragment = lineFragment(covering: mark.anchor) else { return }
            let hit = NSRect(
                x: fragment.minX + mark.lead,
                y: fragment.minY,
                width: max(mark.slot - mark.lead, mark.box),
                height: fragment.height
            ).offsetBy(dx: inset.width, dy: inset.height)
            slots.append((hit, range.location))
        }
        return slots
    }

    private func quoteBars(for mark: LiveQuoteMark) -> [NSRect] {
        guard let storage = textStorage, mark.anchor >= 0, mark.anchor < storage.length else { return [] }
        let glyph = glyphIndexForCharacter(at: mark.anchor)
        guard glyph < numberOfGlyphs else { return [] }
        let fragment = lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil, withoutAdditionalLayout: true)
        let used = lineFragmentUsedRect(forGlyphAt: glyph, effectiveRange: nil, withoutAdditionalLayout: true)
        guard fragment.height > 0, used.height > 0 else { return [] }
        let height = max(used.height - 2, 4)
        let y = used.minY + (used.height - height) / 2
        return (0..<mark.depth).map { level in
            NSRect(
                x: fragment.minX + mark.lead + CGFloat(level) * mark.step,
                y: y,
                width: 2,
                height: height
            )
        }
    }

    /// Centers the box on the text, not on the line fragment. The fragment also
    /// holds the gap under the line, which was pulling the box downward.
    private func checkboxFrame(for mark: LiveTaskMark) -> NSRect? {
        guard let storage = textStorage, mark.anchor >= 0, mark.anchor < storage.length else { return nil }
        let glyph = glyphIndexForCharacter(at: mark.anchor)
        guard glyph < numberOfGlyphs else { return nil }
        let fragment = lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil, withoutAdditionalLayout: true)
        guard fragment.height > 0 else { return nil }
        let font = (storage.attribute(.font, at: mark.anchor, effectiveRange: nil) as? NSFont)
            ?? NSFont.systemFont(ofSize: NSFont.systemFontSize)
        let baseline = fragment.minY + location(forGlyphAt: glyph).y
        let center = baseline - (font.ascender + font.descender) / 2
        return NSRect(
            x: fragment.minX + mark.lead,
            y: center - mark.box / 2,
            width: mark.box,
            height: mark.box
        )
    }

    /// The task marker is a zero-width glyph, so it can land on the previous line.
    /// `charIndex` is a real character on the task's own line.
    private func lineFragment(covering charIndex: Int) -> NSRect? {
        guard charIndex >= 0, charIndex < (textStorage?.length ?? 0) else { return nil }
        let glyph = glyphIndexForCharacter(at: charIndex)
        guard glyph < numberOfGlyphs else { return nil }
        let rect = lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil, withoutAdditionalLayout: true)
        guard rect.height > 0, rect.width > 0 else { return nil }
        return rect
    }
}

/// Layout facts for one rendered task. The markdown token stays in the string;
/// this only describes the slot reserved for the drawn checkbox.
final class LiveTaskMark: NSObject {
    let checked: Bool
    let lead: CGFloat
    let slot: CGFloat
    let box: CGFloat
    let anchor: Int

    init(checked: Bool, lead: CGFloat, slot: CGFloat, box: CGFloat, anchor: Int) {
        self.checked = checked
        self.lead = lead
        self.slot = slot
        self.box = box
        self.anchor = anchor
    }
}

/// Where to draw the rules for one quoted line. The `>` markers stay in the string.
final class LiveQuoteMark: NSObject {
    let depth: Int
    let lead: CGFloat
    let step: CGFloat
    let anchor: Int

    init(depth: Int, lead: CGFloat, step: CGFloat, anchor: Int) {
        self.depth = depth
        self.lead = lead
        self.step = step
        self.anchor = anchor
    }
}

private enum QuoteDrawing {
    static func draw(in rect: NSRect) {
        let path = NSBezierPath(roundedRect: rect, xRadius: 1, yRadius: 1)
        NSColor.secondaryLabelColor.setFill()
        path.fill()
    }
}

private enum CheckboxDrawing {
    static func draw(in rect: NSRect, checked: Bool) {
        let box = rect.insetBy(dx: 0.6, dy: 0.6)
        let path = NSBezierPath(roundedRect: box, xRadius: 3, yRadius: 3)
        path.lineWidth = 1.35
        if checked {
            NSColor.labelColor.withAlphaComponent(0.88).setFill()
            path.fill()
            let check = NSBezierPath()
            check.move(to: NSPoint(x: box.minX + box.width * 0.24, y: box.minY + box.height * 0.52))
            check.line(to: NSPoint(x: box.minX + box.width * 0.42, y: box.minY + box.height * 0.74))
            check.line(to: NSPoint(x: box.maxX - box.width * 0.20, y: box.minY + box.height * 0.28))
            check.lineWidth = 1.6
            check.lineCapStyle = .round
            check.lineJoinStyle = .round
            NSColor.textBackgroundColor.setStroke()
            check.stroke()
        } else {
            NSColor.labelColor.withAlphaComponent(0.55).setStroke()
            path.stroke()
        }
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
        lineSpacing: CGFloat,
        accent: NSColor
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

            if let quote = quotePrefix(in: raw) {
                styleQuoteLine(
                    line,
                    raw: raw,
                    quote: quote,
                    string: string,
                    storage: storage,
                    bodyFont: bodyFont,
                    codeFont: codeFont,
                    lineSpacing: lineSpacing,
                    accent: accent,
                    hidden: &hidden,
                    markers: &markers
                )
                continue
            }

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
                let prefix = NSRange(location: line.content.location, length: task.prefixLength)
                if prefix.length > 0 {
                    hidden.insert(integersIn: prefix.location..<NSMaxRange(prefix))
                }
                let leadText = (raw as NSString).substring(with: NSRange(location: 0, length: task.markerOffset))
                let box = min(15, max(12, (bodyFont.pointSize * 0.78).rounded()))
                let gap: CGFloat = 8
                let lead = measuredWidth(leadText, font: bodyFont)
                let slot = lead + box + gap
                let paragraph = NSMutableParagraphStyle()
                paragraph.lineSpacing = lineSpacing
                paragraph.paragraphSpacing = 4
                paragraph.firstLineHeadIndent = slot
                paragraph.headIndent = slot
                paragraph.minimumLineHeight = ceil(bodyFont.ascender - bodyFont.descender)
                storage.addAttribute(.paragraphStyle, value: paragraph, range: line.full)
                let rest = NSRange(location: NSMaxRange(prefix), length: max(0, NSMaxRange(line.content) - NSMaxRange(prefix)))
                if task.checked, rest.length > 0 {
                    storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: rest)
                    storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: rest)
                }
                applyInline(in: rest, storage: storage, string: string, bodyFont: bodyFont, codeFont: codeFont, accent: accent, hidden: &hidden)
                let anchor = taskAnchor(line: line, hidden: hidden)
                storage.addAttribute(
                    .liveTask,
                    value: LiveTaskMark(checked: task.checked, lead: lead, slot: slot, box: box, anchor: anchor),
                    range: line.content.length > 0 ? line.content : prefix
                )
                continue
            }

            if let bullet = bulletPrefix(in: raw) {
                let markerIndex = line.content.location + bullet.markerOffset
                markers[markerIndex] = 0x25CF
                let markerSize = max(11, bodyFont.pointSize * 0.62)
                let markerFont = NSFont.systemFont(ofSize: markerSize, weight: .bold)
                let markerRange = NSRange(location: markerIndex, length: 1)
                storage.addAttribute(.font, value: markerFont, range: markerRange)
                storage.addAttribute(.foregroundColor, value: NSColor.labelColor, range: markerRange)
                storage.addAttribute(.baselineOffset, value: 1, range: markerRange)
                let rest = NSRange(
                    location: line.content.location + bullet.prefixLength,
                    length: max(0, line.content.length - bullet.prefixLength)
                )
                applyInline(in: rest, storage: storage, string: string, bodyFont: bodyFont, codeFont: codeFont, accent: accent, hidden: &hidden)
                continue
            }

            applyInline(in: line.content, storage: storage, string: string, bodyFont: bodyFont, codeFont: codeFont, accent: accent, hidden: &hidden)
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

    private static func quotePrefix(in line: String) -> (depth: Int, prefixLength: Int, leadText: String)? {
        guard let match = line.prefixMatch(of: #/^(\s*)((?:>[ \t]?)+)/#) else { return nil }
        let depth = match.2.filter { $0 == ">" }.count
        guard depth > 0 else { return nil }
        return (depth, match.0.count, String(match.1))
    }

    /// Hides the `>` markers, indents the line, and styles whatever was quoted.
    private static func styleQuoteLine(
        _ line: LineSpan,
        raw: String,
        quote: (depth: Int, prefixLength: Int, leadText: String),
        string: NSString,
        storage: NSTextStorage,
        bodyFont: NSFont,
        codeFont: NSFont,
        lineSpacing: CGFloat,
        accent: NSColor,
        hidden: inout IndexSet,
        markers: inout [Int: UniChar]
    ) {
        let prefix = NSRange(location: line.content.location, length: quote.prefixLength)
        if prefix.length > 0 {
            hidden.insert(integersIn: prefix.location..<NSMaxRange(prefix))
        }
        let step: CGFloat = 16
        let lead = measuredWidth(quote.leadText, font: bodyFont)
        let quoteSlot = lead + CGFloat(quote.depth) * step
        let restRaw = String(raw.dropFirst(quote.prefixLength))
        let rest = NSRange(
            location: line.content.location + quote.prefixLength,
            length: max(0, line.content.length - quote.prefixLength)
        )

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = lineSpacing
        paragraph.paragraphSpacing = 2
        paragraph.minimumLineHeight = ceil(bodyFont.ascender - bodyFont.descender)
        var indent = quoteSlot

        if let heading = headingPrefix(in: restRaw) {
            let marks = NSRange(location: rest.location, length: heading.prefixLength)
            hidden.insert(integersIn: marks.location..<NSMaxRange(marks))
            let level = heading.level
            let size = bodyFont.pointSize + CGFloat(max(0, 5 - level) * 3 + 2)
            let font = NSFont(name: bodyFont.fontName, size: size) ?? NSFont.systemFont(ofSize: size, weight: level <= 2 ? .semibold : .medium)
            let textRange = NSRange(location: NSMaxRange(marks), length: max(0, rest.length - marks.length))
            if textRange.length > 0 {
                storage.addAttribute(.font, value: font, range: textRange)
            }
            paragraph.paragraphSpacingBefore = level == 1 ? 14 : 8
            paragraph.paragraphSpacing = 4
        } else if let task = taskPrefix(in: restRaw) {
            let marks = NSRange(location: rest.location, length: task.prefixLength)
            if marks.length > 0 {
                hidden.insert(integersIn: marks.location..<NSMaxRange(marks))
            }
            let leadText = (restRaw as NSString).substring(with: NSRange(location: 0, length: task.markerOffset))
            let box = min(15, max(12, (bodyFont.pointSize * 0.78).rounded()))
            let gap: CGFloat = 8
            let taskLead = measuredWidth(leadText, font: bodyFont)
            indent = quoteSlot + taskLead + box + gap
            let body = NSRange(location: NSMaxRange(marks), length: max(0, NSMaxRange(rest) - NSMaxRange(marks)))
            if task.checked, body.length > 0 {
                storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: body)
                storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: body)
            }
            applyInline(in: body, storage: storage, string: string, bodyFont: bodyFont, codeFont: codeFont, accent: accent, hidden: &hidden)
            let anchor = taskAnchor(line: line, hidden: hidden)
            storage.addAttribute(
                .liveTask,
                value: LiveTaskMark(checked: task.checked, lead: quoteSlot + taskLead, slot: indent, box: box, anchor: anchor),
                range: line.content.length > 0 ? line.content : prefix
            )
        } else if let bullet = bulletPrefix(in: restRaw) {
            let markerIndex = rest.location + bullet.markerOffset
            markers[markerIndex] = 0x25CF
            let markerSize = max(11, bodyFont.pointSize * 0.62)
            let markerFont = NSFont.systemFont(ofSize: markerSize, weight: .bold)
            let markerRange = NSRange(location: markerIndex, length: 1)
            storage.addAttribute(.font, value: markerFont, range: markerRange)
            storage.addAttribute(.foregroundColor, value: NSColor.labelColor, range: markerRange)
            storage.addAttribute(.baselineOffset, value: 1, range: markerRange)
            let body = NSRange(location: rest.location + bullet.prefixLength, length: max(0, rest.length - bullet.prefixLength))
            applyInline(in: body, storage: storage, string: string, bodyFont: bodyFont, codeFont: codeFont, accent: accent, hidden: &hidden)
        } else {
            applyInline(in: rest, storage: storage, string: string, bodyFont: bodyFont, codeFont: codeFont, accent: accent, hidden: &hidden)
        }

        paragraph.firstLineHeadIndent = indent
        paragraph.headIndent = indent
        storage.addAttribute(.paragraphStyle, value: paragraph, range: line.full)
        let anchor = taskAnchor(line: line, hidden: hidden)
        storage.addAttribute(
            .liveQuote,
            value: LiveQuoteMark(depth: quote.depth, lead: lead, step: step, anchor: anchor),
            range: line.content.length > 0 ? line.content : prefix
        )
    }

    private static func headingPrefix(in line: String) -> (level: Int, prefixLength: Int)? {
        guard let match = line.wholeMatch(of: #/^(#{1,6})([ \t]+)(.*)$/#) else { return nil }
        return (match.1.count, match.1.count + match.2.count)
    }

    private static func measuredWidth(_ text: String, font: NSFont) -> CGFloat {
        guard !text.isEmpty else { return 0 }
        let rect = (text as NSString).boundingRect(
            with: NSSize(width: CGFloat.greatestFiniteMagnitude, height: font.pointSize * 2),
            options: [.usesFontLeading],
            attributes: [.font: font]
        )
        return ceil(rect.width)
    }

    /// A character that still has a glyph on this line. The hidden `- [ ]` does not.
    private static func taskAnchor(line: LineSpan, hidden: IndexSet) -> Int {
        var index = line.content.location
        let end = NSMaxRange(line.content)
        while index < end {
            if !hidden.contains(index) { return index }
            index += 1
        }
        if NSMaxRange(line.full) > end { return end }
        return line.content.location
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
        accent: NSColor,
        hidden: inout IndexSet
    ) {
        guard range.length > 0 else { return }
        let source = string.substring(with: range) as NSString

        func hide(_ local: NSRange) {
            guard local.location != NSNotFound, local.length > 0 else { return }
            let absolute = NSRange(location: range.location + local.location, length: local.length)
            hidden.insert(integersIn: absolute.location..<NSMaxRange(absolute))
        }

        var codeSpans = IndexSet()
        if let code = try? NSRegularExpression(pattern: "`([^`]+)`") {
            code.enumerateMatches(in: source as String, range: NSRange(location: 0, length: source.length)) { match, _, _ in
                guard let match else { return }
                codeSpans.insert(integersIn: match.range.location..<NSMaxRange(match.range))
                hide(NSRange(location: match.range.location, length: 1))
                hide(NSRange(location: NSMaxRange(match.range) - 1, length: 1))
                let inner = match.range(at: 1)
                if inner.length > 0 {
                    let innerRange = NSRange(location: range.location + inner.location, length: inner.length)
                    storage.addAttribute(.font, value: codeFont, range: innerRange)
                    storage.addAttribute(.foregroundColor, value: accent, range: innerRange)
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
                guard !codeSpans.intersects(integersIn: match.range.location..<NSMaxRange(match.range)) else { return }
                hide(NSRange(location: match.range.location, length: 1))
                let label = match.range(at: 1)
                let urlStart = NSMaxRange(label)
                let tail = NSMaxRange(match.range) - urlStart
                if tail > 0 {
                    hide(NSRange(location: urlStart, length: tail))
                }
                guard label.length > 0 else { return }
                let labelRange = NSRange(location: range.location + label.location, length: label.length)
                storage.addAttribute(.foregroundColor, value: NSColor.linkColor, range: labelRange)
                storage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: labelRange)
                let rawURL = source.substring(with: match.range(at: 2)).trimmingCharacters(in: .whitespacesAndNewlines)
                if let url = URL(string: rawURL),
                   let scheme = url.scheme?.lowercased(),
                   ["http", "https", "mailto"].contains(scheme) {
                    storage.addAttribute(.link, value: url, range: labelRange)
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
