import SwiftUI

/// How a tick looks part of the way through filling up.
struct BeerFill {
    static let duration = 0.85

    /// 0 is empty and 1 is full.
    let level: Double
    /// Height of the waves on the surface.
    let wave: Double
    let phase: Double
    let scale: Double
    /// How much of the check mark is drawn.
    let mark: Double
    /// Foam flying off as it fills to the top.
    let burst: Double

    init(progress t: Double) {
        func part(_ from: Double, _ to: Double) -> Double { min(max((t - from) / (to - from), 0), 1) }
        let rise = part(0, 0.68)
        level = rise * rise * (3 - 2 * rise)
        wave = 0.1 * sin(.pi * part(0, 0.9))
        phase = t * 4 * .pi
        scale = t >= 1 ? 1 : 1 + 0.2 * sin(.pi * part(0.58, 0.95)) - 0.08 * sin(.pi * part(0, 0.3))
        mark = part(0.62, 0.88)
        burst = part(0.6, 1)
    }
}

/// A bottle cap that fills with beer when a task is done.
struct BeerTick: View {
    let isOn: Bool
    @State private var progress: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(isOn: Bool) {
        self.isOn = isOn
        _progress = State(initialValue: isOn ? 1 : 0)
    }

    var body: some View {
        Drawing(progress: progress)
            .onChange(of: isOn) { _, on in
                let animation: Animation = on ? .linear(duration: BeerFill.duration) : .easeOut(duration: 0.3)
                withAnimation(reduceMotion ? nil : animation) { progress = on ? 1 : 0 }
            }
    }

    private struct Drawing: View, @MainActor Animatable {
        var progress: Double
        var animatableData: Double {
            get { progress }
            set { progress = newValue }
        }

        var body: some View {
            let fill = BeerFill(progress: progress)
            ZStack {
                Circle().inset(by: 1).stroke(Paper.ink.opacity(0.45 * (1 - fill.level)), style: StrokeStyle(lineWidth: 1.6, dash: [3.4, 2.6]))
                Beer(level: fill.level, wave: fill.wave, phase: fill.phase + 1.6)
                    .fill(Paper.foam)
                    .offset(y: -3 * (1 - fill.mark))
                    .clipShape(CapShape())
                Beer(level: fill.level, wave: fill.wave, phase: fill.phase)
                    .fill(LinearGradient(colors: [Paper.beer, Paper.darkBeer], startPoint: .top, endPoint: .bottom))
                    .clipShape(CapShape())
                CapShape().stroke(Paper.darkBeer.opacity(fill.level), lineWidth: 1)
                CheckShape().trim(to: fill.mark)
                    .stroke(Paper.ink, style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
                ForEach(0..<7, id: \.self) { index in
                    let angle = Double(index) / 7 * 2 * .pi - .pi / 2
                    Circle().fill(index.isMultiple(of: 2) ? Paper.beer : Paper.foam)
                        .overlay(Circle().stroke(Paper.darkBeer.opacity(0.5), lineWidth: 0.5))
                        .frame(width: 4, height: 4)
                        .scaleEffect(1 - fill.burst)
                        .offset(x: cos(angle) * (12 + 10 * fill.burst), y: sin(angle) * (12 + 10 * fill.burst))
                        .opacity(fill.burst > 0 && fill.burst < 1 ? 1 : 0)
                }
            }
            .frame(width: 28, height: 28)
            .scaleEffect(fill.scale)
        }
    }

    /// A round cap with a crinkled edge.
    private struct CapShape: Shape {
        func path(in rect: CGRect) -> Path {
            let teeth = 18, middle = CGPoint(x: rect.midX, y: rect.midY), radius = rect.width / 2
            return Path { path in
                for step in 0...teeth * 8 {
                    let angle = Double(step) / Double(teeth * 8) * 2 * .pi
                    let r = radius * (0.945 + 0.055 * cos(angle * Double(teeth)))
                    let point = CGPoint(x: middle.x + r * cos(angle), y: middle.y + r * sin(angle))
                    if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
                path.closeSubpath()
            }
        }
    }

    /// Everything under a wavy surface.
    private struct Beer: Shape {
        let level: Double, wave: Double, phase: Double

        func path(in rect: CGRect) -> Path {
            guard level > 0 else { return Path() }
            // Starts below the cap and ends above it, so the waves never show at rest.
            let height = rect.height
            let surface = rect.maxY + height * 0.12 - height * 1.24 * level
            return Path { path in
                path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
                for step in 0...24 {
                    let along = Double(step) / 24
                    path.addLine(to: CGPoint(
                        x: rect.minX + rect.width * along, y: surface + height * wave * sin(along * 2 * .pi + phase)))
                }
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                path.closeSubpath()
            }
        }
    }

    private struct CheckShape: Shape {
        func path(in rect: CGRect) -> Path {
            Path {
                $0.move(to: CGPoint(x: rect.width * 0.3, y: rect.height * 0.52))
                $0.addLine(to: CGPoint(x: rect.width * 0.44, y: rect.height * 0.66))
                $0.addLine(to: CGPoint(x: rect.width * 0.71, y: rect.height * 0.36))
            }
        }
    }
}
