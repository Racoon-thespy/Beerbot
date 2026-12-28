import SwiftUI

/// Tap a tab, or press and glide along the bar. The ink follows the cursor.
struct TabGlider: View {
    @Binding var tab: ListState.Tab
    @State private var glide: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let tabs = ListState.Tab.allCases

    var body: some View {
        GeometryReader { area in
            let width = area.size.width / Double(tabs.count)
            let middle = glide ?? (Double(tab.index) + 0.5) * width
            let ink = Capsule(style: .circular)
                .frame(width: glide == nil ? width : width * 1.08, height: glide == nil ? 28 : 31)
                .position(x: min(max(middle, width / 2), area.size.width - width / 2), y: area.size.height / 2)
            ZStack {
                labels.foregroundStyle(Paper.ink)
                ink.foregroundStyle(Paper.ink)
                // The same words again, showing only where the ink is.
                labels.foregroundStyle(Paper.sheet).mask { ink }
            }
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        withAnimation(motion) {
                            // A plain tap goes straight to its tab.
                            if glide != nil || abs(drag.translation.width) > 3 { glide = drag.location.x }
                            tab = .at(drag.location.x, width: area.size.width)
                        }
                    }
                    .onEnded { _ in withAnimation(motion) { glide = nil } })
        }
        .frame(height: 32)
        .accessibilityRepresentation {
            Picker("", selection: $tab) {
                ForEach(tabs, id: \.self) { Text(Self.name($0)).tag($0) }
            }
        }
    }

    private var motion: Animation? { reduceMotion ? nil : .spring(duration: 0.38, bounce: 0.28) }

    private var labels: some View {
        HStack(spacing: 0) {
            ForEach(tabs, id: \.self) { Text(Self.name($0)).font(Paper.type(14)).frame(maxWidth: .infinity) }
        }
        .frame(maxHeight: .infinity)
    }

    private static func name(_ tab: ListState.Tab) -> String {
        switch tab {
        case .today: Copy.today
        case .week: Copy.week
        case .month: Copy.month
        }
    }
}
