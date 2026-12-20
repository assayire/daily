import SwiftUI

enum DailyMotion {
    static let softSpring = Animation.spring(response: 0.45, dampingFraction: 0.82)
    static let snappy = Animation.spring(response: 0.32, dampingFraction: 0.78)
    static let gentle = Animation.easeInOut(duration: 0.28)
}

struct StaggeredAppear: ViewModifier {
    let index: Int
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 8)
            .onAppear {
                withAnimation(DailyMotion.softSpring.delay(Double(index) * 0.04)) {
                    shown = true
                }
            }
    }
}

extension View {
    func staggeredAppear(index: Int) -> some View {
        modifier(StaggeredAppear(index: index))
    }
}
