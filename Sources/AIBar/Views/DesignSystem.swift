import SwiftUI
import AIBarCore

extension AccountColor {
    var swiftUIColor: Color {
        Color(red: rgb.r, green: rgb.g, blue: rgb.b)
    }
}

extension QuotaSeverity {
    func color(fallback: AccountColor) -> Color {
        switch self {
        case .normal: fallback.swiftUIColor
        case .warning: .orange
        case .critical: .red
        }
    }
}

struct ProviderBadgeView: View {
    let provider: AIProvider
    let accent: AccountColor
    var size: CGFloat = 20

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(accent.swiftUIColor)
            Text(provider.shortCode)
                .font(.system(size: size * 0.56, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
    }
}

struct UsageProgressBar: View {
    let percent: Double
    let tint: Color
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.10))
                Capsule()
                    .fill(tint)
                    .frame(width: max(percent > 0 ? height : 0, geo.size.width * min(max(percent, 0), 100) / 100.0))
            }
        }
        .frame(height: height)
    }
}

struct UsageSparklineView: View {
    let points: [UsageHistoryPoint]
    let tint: Color

    var body: some View {
        Canvas { ctx, size in
            guard points.count >= 2 else { return }
            let values = points.map(\.primaryUsedPercent)
            let maxVal = max(100.0, values.max() ?? 100.0)
            let stepX = size.width / CGFloat(values.count - 1)

            var line = Path()
            var fill = Path()

            for (idx, val) in values.enumerated() {
                let x = CGFloat(idx) * stepX
                let y = size.height - (CGFloat(val / maxVal) * (size.height - 4)) - 2
                if idx == 0 {
                    line.move(to: CGPoint(x: x, y: y))
                    fill.move(to: CGPoint(x: x, y: size.height))
                    fill.addLine(to: CGPoint(x: x, y: y))
                } else {
                    line.addLine(to: CGPoint(x: x, y: y))
                    fill.addLine(to: CGPoint(x: x, y: y))
                }
            }
            fill.addLine(to: CGPoint(x: size.width, y: size.height))
            fill.closeSubpath()

            ctx.fill(fill, with: .color(tint.opacity(0.16)))
            ctx.stroke(line, with: .color(tint), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
        .frame(height: 28)
    }
}
