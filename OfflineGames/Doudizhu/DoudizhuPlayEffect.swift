import SwiftUI

struct DoudizhuPlayEffect: View {
    let event: DoudizhuPlayEvent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var started = Date()

    var body: some View {
        TimelineView(.animation) { timeline in
            let progress = preview ? 0.4 : min(1, timeline.date.timeIntervalSince(started) / 1.05)
            GeometryReader { geometry in
                ZStack {
                    if !reduceMotion {
                        switch event.pattern.kind {
                        case .bomb: explosion(progress, size: geometry.size)
                        case .tripleStraight, .airplaneSingles, .airplanePairs: airplane(progress, size: geometry.size)
                        case .rocket: rocket(progress, size: geometry.size)
                        default: cards(progress, size: geometry.size)
                        }
                    }
                    VStack(spacing: 4) {
                        Text(event.pattern.announcement).font(.system(size: event.pattern.kind == .bomb || event.pattern.kind == .rocket ? 38 : 28, weight: .heavy, design: .rounded))
                        Text(DoudizhuGame.names[event.player]).font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24).padding(.vertical, 10)
                    .background(.black.opacity(0.65), in: Capsule())
                    .scaleEffect(reduceMotion ? 1 : 0.88 + min(progress * 2, 0.18))
                    .position(x: geometry.size.width / 2, y: geometry.size.height * 0.72)
                    .accessibilityElement(children: .combine).accessibilityIdentifier("doudizhu.effect.\(event.pattern.kind.rawValue)")
                }
            }
        }.allowsHitTesting(false)
    }
    private var preview: Bool {
        #if DEBUG
        ProcessInfo.processInfo.environment["OFFLINE_GAMES_UI_TEST_EFFECT_PREVIEW"] == "1"
        #else
        false
        #endif
    }
    private func explosion(_ progress: Double, size: CGSize) -> some View {
        Canvas { context, _ in
            let center = CGPoint(x: size.width / 2, y: size.height * 0.44)
            let radius = CGFloat(18 + progress * 125)
            context.opacity = max(0, 1 - progress)
            for i in 0..<18 {
                let angle = Double(i) * .pi / 9
                let distance = radius * CGFloat(i % 2 == 0 ? 1 : 0.7)
                let point = CGPoint(x: center.x + CGFloat(cos(angle)) * distance, y: center.y + CGFloat(sin(angle)) * distance)
                let width = CGFloat(10 + (1 - progress) * Double(i % 4 + 1) * 6)
                context.fill(Path(ellipseIn: CGRect(x: point.x - width / 2, y: point.y - width / 2, width: width, height: width)), with: .color(i % 3 == 0 ? .orange : .yellow))
            }
            context.stroke(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)), with: .color(.orange), lineWidth: 6 * (1 - progress))
        }
        .overlay {
            Image(systemName: "burst.fill").font(.system(size: 100)).foregroundStyle(.orange)
                .scaleEffect(0.5 + progress * 1.5).opacity(1 - progress)
                .position(x: size.width / 2, y: size.height * 0.44)
        }
    }
    private func airplane(_ progress: Double, size: CGSize) -> some View {
        let x = CGFloat(progress) * (size.width + 160) - 80
        return ZStack {
            ForEach(0..<3) { index in
                Image(systemName: "airplane").font(.system(size: index == 0 ? 68 : 36, weight: .bold))
                    .foregroundStyle(index == 0 ? .white : Color(red: 0.63, green: 0.88, blue: 1))
                    .rotationEffect(.degrees(4 * sin(progress * .pi * 2)))
                    .shadow(color: .cyan.opacity(0.7), radius: 8)
                    .position(x: x - CGFloat(index) * 35, y: size.height * 0.38 + CGFloat(index) * 30)
            }
            ForEach(0..<8) { index in
                Capsule().fill(.white.opacity(max(0, 0.5 - Double(index) * 0.055))).frame(width: 35, height: 3)
                    .position(x: x - 55 - CGFloat(index) * 25, y: size.height * 0.38)
            }
        }
    }
    private func rocket(_ progress: Double, size: CGSize) -> some View {
        let y = size.height + 80 - CGFloat(progress) * (size.height + 190)
        return ZStack {
            Capsule().fill(.orange.opacity(0.7)).frame(width: 14, height: 80 + 35 * sin(progress * 30))
                .position(x: size.width / 2, y: y + 66)
            Image(systemName: "flame.fill").font(.system(size: 42)).foregroundStyle(.yellow).position(x: size.width / 2, y: y + 43)
            Capsule().fill(.white).frame(width: 26, height: 64).position(x: size.width / 2, y: y)
            Circle().fill(.cyan).frame(width: 13, height: 13).position(x: size.width / 2, y: y - 8)
            ForEach(0..<10) { index in
                Image(systemName: "sparkle").font(.system(size: 12 + Double(index % 3) * 4)).foregroundStyle(.yellow)
                    .position(x: size.width / 2 + CGFloat(sin(Double(index) * 2.4)) * 95, y: y + CGFloat(index) * 25)
                    .opacity(1 - progress)
            }
        }
    }
    private func cards(_ progress: Double, size: CGSize) -> some View {
        let count = min(event.cards.count, 8)
        let targetY = size.height * 0.43
        let origin = event.player == 0 ? CGPoint(x: size.width / 2, y: size.height + 20) : CGPoint(x: event.player == 1 ? 20 : size.width - 20, y: 30)
        return ZStack {
            ForEach(0..<count, id: \.self) { index in
                let amount = min(1, max(0, (progress - Double(index) * 0.025) * 2.6))
                let targetX = size.width / 2 + CGFloat(Double(index) - Double(count - 1) / 2) * 27
                DoudizhuCardFace(card: event.cards[index], cornerWidth: 19)
                    .frame(width: 48, height: 72)
                    .rotationEffect(.degrees((1 - amount) * (event.player == 1 ? -25 : 25)))
                    .position(x: origin.x + (targetX - origin.x) * amount, y: origin.y + (targetY - origin.y) * amount)
                    .opacity(progress > 0.75 ? max(0, (1 - progress) * 4) : 1)
            }
        }
    }
}
