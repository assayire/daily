import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(NoteStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Environment(\.colorScheme) private var colorScheme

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
        .background(DailyTheme.paper(colorScheme, theme: settings.theme).ignoresSafeArea())
        .tint(settings.accent.color)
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

    private var masthead: some View {
        Text("Daily")
            .font(.system(size: 20, design: .serif).weight(.semibold))
            .foregroundStyle(.primary)
            .overlay(alignment: .bottomLeading) {
                Capsule()
                    .fill(settings.accent.color)
                    .frame(width: 18, height: 2)
                    .offset(y: 3)
            }
            .padding(.bottom, 3)
            .fixedSize()
            .padding(.trailing, 8)
            .accessibilityAddTraits(.isHeader)
    }

    @ToolbarContentBuilder
    private var mastheadItem: some ToolbarContent {
        if #available(macOS 26.0, *) {
            ToolbarItem(placement: .navigation) { masthead }
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .navigation) { masthead }
        }
    }

    @ToolbarContentBuilder
    private func toolbarContent() -> some ToolbarContent {
        mastheadItem

        ToolbarItem(placement: .navigation) {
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
