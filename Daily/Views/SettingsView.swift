import SwiftUI

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Text("Settings")
                    .font(.system(.largeTitle, design: .serif).weight(.semibold))

                appearanceSection
                typographySection
                densitySection
            }
            .padding(32)
            .frame(maxWidth: 720, alignment: .leading)
        }
        .background(
            LinearGradient(
                colors: [
                    Color(nsColor: .windowBackgroundColor),
                    Color.teal.opacity(0.05)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    private var appearanceSection: some View {
        GroupBox {
            Picker("Appearance", selection: Binding(
                get: { settings.appearance },
                set: { settings.appearance = $0 }
            )) {
                ForEach(AppSettings.Appearance.allCases) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .padding(8)

            Toggle("Focus mode", isOn: Binding(
                get: { settings.focusMode },
                set: { newValue in
                    withAnimation(DailyMotion.softSpring) {
                        settings.focusMode = newValue
                    }
                }
            ))
            .padding(.horizontal, 8)
            .padding(.bottom, 8)
        } label: {
            Label("Appearance", systemImage: "circle.lefthalf.filled")
        }
    }

    private var typographySection: some View {
        GroupBox {
            VStack(spacing: 20) {
                SystemFontPicker(
                    title: "Note text",
                    fontName: Binding(
                        get: { settings.bodyFontName },
                        set: { settings.bodyFontName = $0 }
                    ),
                    fontSize: Binding(
                        get: { settings.bodyFontSize },
                        set: { settings.bodyFontSize = $0 }
                    ),
                    sample: "Capture the day with clarity."
                )

                Divider()

                SystemFontPicker(
                    title: "Code blocks",
                    fontName: Binding(
                        get: { settings.codeFontName },
                        set: { settings.codeFontName = $0 }
                    ),
                    fontSize: Binding(
                        get: { settings.codeFontSize },
                        set: { settings.codeFontSize = $0 }
                    ),
                    sample: "let today = Note.dayKey(for: .now)"
                )
            }
            .padding(12)
        } label: {
            Label("Typography", systemImage: "textformat")
        }
    }

    private var densitySection: some View {
        GroupBox {
            Picker("Density", selection: Binding(
                get: { settings.density },
                set: { settings.density = $0 }
            )) {
                ForEach(AppSettings.Density.allCases) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .padding(8)
        } label: {
            Label("Layout density", systemImage: "arrow.up.and.down.text.horizontal")
        }
    }
}
