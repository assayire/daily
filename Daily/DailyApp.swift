import SwiftUI
import SwiftData

@main
struct DailyApp: App {
    @State private var settings = AppSettings.shared
    private let container: ModelContainer

    init() {
        _ = UpdateController.shared
        do {
            container = try ModelContainer(for: Note.self)
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView(container: container)
                .environment(settings)
                .frame(minWidth: 808)
        }
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1100, height: 740)
        .commands {
            CommandGroup(after: .appInfo) {
                CheckForUpdatesButton()
            }

            CommandGroup(replacing: .newItem) {
                Button("New Standalone Note") {
                    NotificationCenter.default.post(name: .dailyNewStandalone, object: nil)
                }
                .keyboardShortcut("n", modifiers: [.command])
            }

            CommandGroup(after: .importExport) {
                Button("Export…") {
                    NotificationCenter.default.post(name: .dailyExport, object: nil)
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
            }

            CommandMenu("Go") {
                Button("Journal") {
                    NotificationCenter.default.post(name: .dailyGoToday, object: nil)
                }
                .keyboardShortcut("1", modifiers: [.command])

                Button("Library") {
                    NotificationCenter.default.post(name: .dailyGoLibrary, object: nil)
                }
                .keyboardShortcut("2", modifiers: [.command])

                Button("Settings") {
                    NotificationCenter.default.post(name: .dailyGoSettings, object: nil)
                }
                .keyboardShortcut(",", modifiers: [.command])

                Button("Search…") {
                    NotificationCenter.default.post(name: .dailySearch, object: nil)
                }
                .keyboardShortcut("k", modifiers: [.command])
            }

            CommandMenu("View") {
                Button("Toggle Note List") {
                    NotificationCenter.default.post(name: .dailyToggleLibrarySidebar, object: nil)
                }
                .keyboardShortcut("s", modifiers: [.command, .control])

                Button("Toggle Edit/View") {
                    NotificationCenter.default.post(name: .dailyToggleEditing, object: nil)
                }
                .keyboardShortcut("e", modifiers: .command)

                Button("Toggle Focus Mode") {
                    NotificationCenter.default.post(name: .dailyToggleFocus, object: nil)
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])
            }
        }

        Settings {
            SettingsView()
                .environment(settings)
                .frame(width: 520, height: 640)
        }
    }
}

struct RootView: View {
    let container: ModelContainer
    @State private var store: NoteStore
    @Environment(AppSettings.self) private var settings

    init(container: ModelContainer) {
        self.container = container
        _store = State(initialValue: NoteStore(modelContext: container.mainContext))
    }

    var body: some View {
        ContentView()
            .environment(store)
            .modelContainer(container)
            .onReceive(NotificationCenter.default.publisher(for: .dailyNewStandalone)) { _ in
                _ = store.createStandalone()
            }
            .onReceive(NotificationCenter.default.publisher(for: .dailyGoToday)) { _ in
                withAnimation(DailyMotion.snappy) {
                    store.navigation = .today
                    store.selectedDay = Calendar.current.startOfDay(for: .now)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .dailyGoLibrary)) { _ in
                withAnimation(DailyMotion.snappy) {
                    store.navigation = .library
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .dailyGoSettings)) { _ in
                withAnimation(DailyMotion.snappy) {
                    store.navigation = .settings
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .dailySearch)) { _ in
                withAnimation(DailyMotion.softSpring) {
                    store.showSearch = true
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .dailyToggleFocus)) { _ in
                withAnimation(DailyMotion.softSpring) {
                    settings.focusMode.toggle()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .dailyToggleEditing)) { _ in
                store.isEditing.toggle()
            }
            .onReceive(NotificationCenter.default.publisher(for: .dailyToggleLibrarySidebar)) { _ in
                withAnimation(.spring(response: 0.38, dampingFraction: 0.9)) {
                    store.librarySidebarHidden.toggle()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .dailyExport)) { _ in
                store.promptExportArchive()
            }
    }
}

extension Notification.Name {
    static let dailyNewStandalone = Notification.Name("daily.newStandalone")
    static let dailyGoToday = Notification.Name("daily.goToday")
    static let dailyGoLibrary = Notification.Name("daily.goLibrary")
    static let dailyGoSettings = Notification.Name("daily.goSettings")
    static let dailySearch = Notification.Name("daily.search")
    static let dailyToggleFocus = Notification.Name("daily.toggleFocus")
    static let dailyToggleEditing = Notification.Name("daily.toggleEditing")
    static let dailyToggleLibrarySidebar = Notification.Name("daily.toggleLibrarySidebar")
    static let dailyExport = Notification.Name("daily.export")
}
