import AppKit
import SwiftUI

struct SystemFontPicker: View {
    let title: String
    @Binding var fontName: String
    @Binding var fontSize: Double
    var sample: String = "The quick brown fox"

    @Environment(AppSettings.self) private var settings
    @Environment(\.colorScheme) private var colorScheme
    @State private var availableFonts: [String] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.subheadline.weight(.semibold))

            HStack(spacing: 10) {
                Picker(title, selection: $fontName) {
                    ForEach(availableFonts, id: \.self) { name in
                        Text(name)
                            .font(.custom(name, size: 13))
                            .tag(name)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize(horizontal: true, vertical: false)

                Spacer(minLength: 8)

                HStack(spacing: 6) {
                    Text("\(Int(fontSize)) pt")
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 44, alignment: .trailing)
                    Stepper("", value: $fontSize, in: 10...28, step: 1)
                        .labelsHidden()
                }
            }

            Text(sample)
                .font(.custom(fontName, size: fontSize))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .lineLimit(2)
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
                .background(
                    DailyTheme.paper(colorScheme, theme: settings.theme),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
        }
        .onAppear { refreshFonts() }
    }

    private func refreshFonts() {
        let families = NSFontManager.shared.availableFontFamilies.sorted {
            $0.localizedCaseInsensitiveCompare($1) == .orderedAscending
        }
        availableFonts = families
        if !availableFonts.contains(fontName), let first = availableFonts.first {
            fontName = first
        }
    }
}
