import SwiftUI

/// The week. A plain drawing until the real barrel pictures arrive.
struct BarrelView: View {
    var level: Double

    var body: some View {
        GeometryReader { area in
            ZStack(alignment: .bottom) {
                Color.brown.opacity(0.25)
                Color.orange.opacity(0.8).frame(height: area.size.height * level)
            }
            .clipShape(.rect(cornerRadius: 30))
            .overlay(RoundedRectangle(cornerRadius: 30).stroke(.brown, lineWidth: 5))
        }
        .frame(width: 110)
        .animation(.easeOut(duration: 0.5), value: level)
        .accessibilityHidden(true)
    }
}
