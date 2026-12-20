import AppKit
import SwiftUI

struct NoteEditorView: View {
    @Binding var text: String
    var focusOnAppear: Bool = false
    var onChange: (() -> Void)? = nil

    @Environment(NoteStore.self) private var store

    var body: some View {
        LiveMarkdownEditor(
            text: $text,
            onChange: onChange,
            focusOnAppear: focusOnAppear && store.isEditing,
            isEditing: store.isEditing
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
