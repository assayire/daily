import AppKit
import SwiftUI

struct SystemFontPicker: View {
    let title: String
    @Binding var fontName: String
    @Binding var fontSize: Double
    var sample: String = "The quick brown fox"

    @State private var availableFonts: [String] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)

            HStack(spacing: 12) {
                Picker("Font", selection: $fontName) {
                    ForEach(availableFonts, id: \.self) { name in
                        Text(name)
                            .font(.custom(name, size: 13))
                            .tag(name)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: .infinity)

                Stepper(value: $fontSize, in: 10...28, step: 1) {
                    Text("\(Int(fontSize)) pt")
                        .monospacedDigit()
                        .frame(width: 48, alignment: .trailing)
                }
            }

            Text(sample)
                .font(.custom(fontName, size: fontSize))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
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
