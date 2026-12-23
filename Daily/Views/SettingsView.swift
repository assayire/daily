import SwiftUI

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Text("Settings")
                    .font(.system(.largeTitle, design: .serif).weight(.semibold))

                appearanceSection
                typographySection
                densitySection
                aboutSection
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 24)
            .frame(maxWidth: DailyTheme.columnWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(DailyTheme.paper(colorScheme, theme: settings.theme))
    }

    private var appearanceSection: some View {
        section(title: "Appearance") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Theme")
                    .font(.subheadline.weight(.medium))
                Picker("Theme", selection: themeBinding) {
                    ForEach(AppSettings.Theme.allCases) { theme in
                        Text(theme.label).tag(theme)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Color")
                    .font(.subheadline.weight(.medium))
                HStack(spacing: 10) {
                    ForEach(AppSettings.Accent.allCases) { accent in
                        accentSwatch(accent)
                    }
                }
            }

            Picker("Appearance", selection: appearanceBinding) {
                ForEach(AppSettings.Appearance.allCases) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            Toggle(isOn: focusBinding) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Focus writing")
                    Text("Hide the date strip and page header.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)
        }
    }

    private var typographySection: some View {
        section(title: "Typography") {
            SystemFontPicker(
                title: "Note text",
                fontName: Binding(get: { settings.bodyFontName }, set: { settings.bodyFontName = $0 }),
                fontSize: Binding(get: { settings.bodyFontSize }, set: { settings.bodyFontSize = $0 }),
                sample: "Capture the day with clarity."
            )

            SystemFontPicker(
                title: "Code blocks",
                fontName: Binding(get: { settings.codeFontName }, set: { settings.codeFontName = $0 }),
                fontSize: Binding(get: { settings.codeFontSize }, set: { settings.codeFontSize = $0 }),
                sample: "let today = Note.dayKey(for: .now)"
            )
        }
    }

    private var densitySection: some View {
        section(title: "Layout density") {
            Picker("Density", selection: densityBinding) {
                ForEach(AppSettings.Density.allCases) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            Text(settings.density == .comfortable
                 ? "More air between lines while you write."
                 : "Tighter lines, more note on the page.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var aboutSection: some View {
        section(title: "About") {
            VStack(alignment: .leading, spacing: 2) {
                Text("Daily")
                    .font(.system(.title3, design: .serif).weight(.semibold))
                Text("A private journal and notebook on this Mac.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            aboutRow("Version", aboutVersion)
            aboutRow("Notes", "Stored on this Mac")
            CheckForUpdatesButton()
                .buttonStyle(.bordered)
        }
    }

    private var aboutVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "0.3.1"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    private func aboutRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer(minLength: 16)
            Text(value)
        }
        .font(.callout)
    }

    private func section<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.caption.weight(.semibold))
                .tracking(1.1)
                .foregroundStyle(.secondary)
                .textCase(.uppercase)

            VStack(alignment: .leading, spacing: 16) {
                content()
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DailyTheme.sheet(colorScheme, theme: settings.theme), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func accentSwatch(_ accent: AppSettings.Accent) -> some View {
        let selected = settings.accent == accent
        return Button {
            settings.accent = accent
        } label: {
            ZStack {
                if accent == .system {
                    Circle()
                        .fill(
                            AngularGradient(
                                colors: [.red, .yellow, .green, .cyan, .blue, .purple, .red],
                                center: .center
                            )
                        )
                } else {
                    Circle()
                        .fill(accent.color)
                }
            }
            .frame(width: 22, height: 22)
            .padding(4)
            .overlay {
                Circle()
                    .strokeBorder(selected ? accent.color : Color.clear, lineWidth: 2)
            }
            .frame(width: 32, height: 32)
        }
        .buttonStyle(.plain)
        .help(accent.label)
        .accessibilityLabel(accent.label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var themeBinding: Binding<AppSettings.Theme> {
        Binding(get: { settings.theme }, set: { settings.theme = $0 })
    }

    private var appearanceBinding: Binding<AppSettings.Appearance> {
        Binding(get: { settings.appearance }, set: { settings.appearance = $0 })
    }

    private var focusBinding: Binding<Bool> {
        Binding(
            get: { settings.focusMode },
            set: { newValue in
                withAnimation(DailyMotion.softSpring) {
                    settings.focusMode = newValue
                }
            }
        )
    }

    private var densityBinding: Binding<AppSettings.Density> {
        Binding(get: { settings.density }, set: { settings.density = $0 })
    }
}
