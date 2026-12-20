import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(NoteStore.self) private var store
    @Environment(AppSettings.self) private var settings

    var body: some View {
        ZStack {
            NavigationStack {
                VStack(spacing: 0) {
                    if store.navigation == .today, !settings.focusMode {
                        DateStripView()
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    detail
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .animation(DailyMotion.softSpring, value: settings.focusMode)
                .animation(DailyMotion.softSpring, value: store.navigation)
                .navigationTitle("")
                .toolbarTitleDisplayMode(.inline)
                .toolbar { toolbarContent() }
            }

            if store.showSearch {
                Color.black.opacity(0.25)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(DailyMotion.gentle) {
                            store.showSearch = false
                        }
                    }
                    .transition(.opacity)

                SearchOmnibarView()
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
            }
        }
        .animation(DailyMotion.softSpring, value: store.showSearch)
        .preferredColorScheme(settings.appearance.colorScheme)
        .onAppear {
            store.discardEmptyDailyNotes()
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch store.navigation {
        case .today:
            DailyNoteView()
        case .library:
            LibraryView()
        case .settings:
            SettingsView()
        }
    }

    @ToolbarContentBuilder
    private func toolbarContent() -> some ToolbarContent {
        ToolbarItemGroup(placement: .navigation) {
            Text("Daily")
                .font(.system(.headline, design: .serif).weight(.semibold))

            Picker("Section", selection: Binding(
                get: { store.navigation },
                set: { newValue in
                    withAnimation(DailyMotion.snappy) {
                        store.navigation = newValue
                    }
                }
            )) {
                Text("Journal").tag(NoteStore.AppNavigation.today)
                Text("Library").tag(NoteStore.AppNavigation.library)
            }
            .pickerStyle(.segmented)
            .frame(width: 180)
        }

        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                store.isEditing.toggle()
            } label: {
                Label(store.isEditing ? "Edit" : "View", systemImage: store.isEditing ? "pencil" : "eye")
            }
            .help(store.isEditing ? "Switch to view (⌘E)" : "Switch to edit (⌘E)")

            Button {
                withAnimation(DailyMotion.softSpring) {
                    settings.focusMode.toggle()
                }
            } label: {
                Image(systemName: settings.focusMode ? "rectangle.expand.vertical" : "rectangle.compress.vertical")
            }
            .help("Focus writing (hide chrome)")

            Button {
                withAnimation(DailyMotion.softSpring) {
                    store.showSearch = true
                }
            } label: {
                Image(systemName: "magnifyingglass")
            }
            .help("Search")
            .keyboardShortcut("k", modifiers: .command)

            Button {
                withAnimation(DailyMotion.snappy) {
                    store.navigation = .settings
                }
            } label: {
                Image(systemName: "gearshape")
            }
            .help("Settings")
        }
    }
}
