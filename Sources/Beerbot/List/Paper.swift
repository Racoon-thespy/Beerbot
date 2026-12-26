import SwiftUI

/// The bill: its colours, type and shapes. Paper stays paper in dark mode.
enum Paper {
    static let sheet = Color(red: 1, green: 0.98, blue: 0.94)
    static let ink = Color(red: 0.165, green: 0.102, blue: 0.047)
    static let red = Color(red: 0.64, green: 0.13, blue: 0.075)
    static let beer = Color(red: 1, green: 0.76, blue: 0.25)
    static let darkBeer = Color(red: 0.85, green: 0.54, blue: 0.07)
    static let foam = Color(red: 1, green: 0.97, blue: 0.88)
    static let quiet = ink.opacity(0.72)

    static func type(_ size: CGFloat, bold: Bool = false) -> Font {
        .custom(bold ? "AmericanTypewriter-Bold" : "AmericanTypewriter", size: size)
    }
}

/// A sheet torn off along the bottom.
struct TornPaper: Shape {
    func path(in rect: CGRect) -> Path {
        let depth = 8.0, count = (rect.width / 14).rounded(), width = rect.width / count
        return Path { path in
            path.move(to: rect.origin)
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - depth))
            for tooth in 0..<Int(count) {
                let right = rect.maxX - Double(tooth) * width
                path.addLine(to: CGPoint(x: right - width / 2, y: rect.maxY))
                path.addLine(to: CGPoint(x: right - width, y: rect.maxY - depth))
            }
            path.closeSubpath()
        }
    }
}

struct Perforation: View {
    var opacity = 0.2
    var body: some View {
        Line().stroke(Paper.ink.opacity(opacity), style: StrokeStyle(lineWidth: 1, dash: [4, 3])).frame(height: 1)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path {
                $0.move(to: CGPoint(x: rect.minX, y: rect.midY))
                $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            }
        }
    }
}

/// The bar he and the barrel stand on.
struct Shelf: View {
    static let height = 20.0

    var body: some View {
        RoundedRectangle(cornerRadius: 7)
            .fill(LinearGradient(
                colors: [Color(red: 0.75, green: 0.46, blue: 0.24), Color(red: 0.52, green: 0.27, blue: 0.11)],
                startPoint: .top, endPoint: .bottom))
            .overlay(alignment: .top) { Capsule().fill(.white.opacity(0.35)).frame(height: 1.5).padding(.horizontal, 5).padding(.top, 1) }
            .frame(height: Self.height)
            .shadow(color: .black.opacity(0.3), radius: 5, y: 4)
    }
}

/// A stamp-like button for the things to decide.
struct BillButton: ButtonStyle {
    var isMain = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Paper.type(12.5))
            .padding(.horizontal, 11)
            .padding(.vertical, 4)
            .foregroundStyle(isMain ? Paper.sheet : Paper.red)
            .background(isMain ? Paper.red : .clear, in: Capsule(style: .circular))
            .overlay(Capsule(style: .circular).strokeBorder(Paper.red, lineWidth: 1.3))
            .contentShape(.capsule)
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}
