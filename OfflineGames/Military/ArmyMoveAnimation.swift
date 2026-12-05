import SwiftUI

extension ArmyTurnOutcome {
    var color: Color {
        switch self { case .moved: QQArmyStyle.gold; case .attackerWins: .green; case .defenderWins: .red; case .bothDie: .orange }
    }
    var symbol: String {
        switch self { case .moved: "arrow.right"; case .attackerWins: "checkmark.circle.fill"; case .defenderWins: "xmark.circle.fill"; case .bothDie: "burst.fill" }
    }
}

enum ArmyAnimationGeometry {
    static func center(_ p: ArmyPosition, unit: CGFloat) -> CGPoint { .init(x: (CGFloat(p.x) + 0.5) * unit, y: (CGFloat(p.y) + 0.5) * unit) }
    static func point(on route: [ArmyPosition], progress: Double, unit: CGFloat, board: MilitaryBoard) -> CGPoint {
        guard let first = route.first else { return .zero }
        guard route.count > 1 else { return center(first, unit: unit) }
        let distances = zip(route, route.dropFirst()).map { a, b in hypot(Double(b.x - a.x), Double(b.y - a.y)) }
        let progress = min(1, max(0, progress))
        var remaining = progress * distances.reduce(0, +)
        for index in distances.indices {
            let length = distances[index]
            if remaining <= length || index == distances.count - 1 {
                let t = min(1, remaining / max(0.001, length))
                let a = center(route[index], unit: unit), b = center(route[index + 1], unit: unit)
                if let curve = board.curveDirections(from: route[index], to: route[index + 1]) {
                    let c1 = CGPoint(x: a.x + CGFloat(curve.incoming.x) * unit * 0.25, y: a.y + CGFloat(curve.incoming.y) * unit * 0.25)
                    let c2 = CGPoint(x: b.x - CGFloat(curve.outgoing.x) * unit * 0.25, y: b.y - CGFloat(curve.outgoing.y) * unit * 0.25)
                    let v = CGFloat(t), u = 1 - v
                    let w0 = u * u * u, w1 = 3 * u * u * v, w2 = 3 * u * v * v, w3 = v * v * v
                    let x = a.x * w0 + c1.x * w1 + c2.x * w2 + b.x * w3
                    let y = a.y * w0 + c1.y * w1 + c2.y * w2 + b.y * w3
                    return .init(x: x, y: y)
                }
                return .init(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
            }
            remaining -= length
        }
        return center(route.last!, unit: unit)
    }
    static func routePath(_ route: [ArmyPosition], unit: CGFloat, board: MilitaryBoard) -> Path {
        var path = Path()
        guard let first = route.first else { return path }
        path.move(to: center(first, unit: unit))
        for (a, b) in zip(route, route.dropFirst()) {
            let start = center(a, unit: unit), end = center(b, unit: unit)
            if let curve = board.curveDirections(from: a, to: b) {
                path.addCurve(to: end, control1: .init(x: start.x + CGFloat(curve.incoming.x) * unit * 0.25, y: start.y + CGFloat(curve.incoming.y) * unit * 0.25), control2: .init(x: end.x - CGFloat(curve.outgoing.x) * unit * 0.25, y: end.y - CGFloat(curve.outgoing.y) * unit * 0.25))
            } else { path.addLine(to: end) }
        }
        return path
    }
}

struct ArmyMovingPiece: View {
    let presentation: ArmyTurnPresentation
    let elapsed: Double
    let unit: CGFloat
    let board: MilitaryBoard
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        let progress = min(1, max(0, elapsed / presentation.duration))
        let smooth = reduceMotion ? 1 : progress * progress * (3 - 2 * progress)
        let position = ArmyAnimationGeometry.point(on: presentation.record.route, progress: smooth, unit: unit, board: board)
        let loses = presentation.record.outcome == .defenderWins || presentation.record.outcome == .bothDie
        let fade = loses && elapsed >= presentation.duration ? max(0, 1 - (elapsed - presentation.duration) / 0.32) : 1
        let startRotation = sideways(presentation.record.move.from) ? 90.0 : 0
        let endRotation = sideways(presentation.record.move.to) ? 90.0 : 0
        ZStack {
            ArmyPieceFace(owner: presentation.attacker.owner, kind: presentation.attacker.owner == 0 || presentation.attacker.revealed ? presentation.attacker.kind : nil)
                .frame(width: unit * 0.94, height: unit * 0.69)
                .rotationEffect(.degrees(startRotation + (endRotation - startRotation) * smooth))
                .scaleEffect(loses ? 0.65 + fade * 0.35 : 1).opacity(fade)
            if elapsed >= presentation.duration && presentation.record.outcome != .moved {
                Image(systemName: presentation.record.outcome.symbol)
                    .font(.system(size: unit * 0.9, weight: .bold)).foregroundStyle(presentation.record.outcome.color)
                    .shadow(color: .black, radius: 1).opacity(max(0, 1 - (elapsed - presentation.duration) / 0.65))
            }
        }.position(position).allowsHitTesting(false).accessibilityHidden(true)
    }
    private func sideways(_ p: ArmyPosition) -> Bool { board.lookup[p]?.owner == 1 || board.lookup[p]?.owner == 3 }
}

struct ArmyMoveMarkers: View {
    let turn: ArmyTurnRecord
    let unit: CGFloat
    let board: MilitaryBoard
    var body: some View {
        ZStack {
            ArmyAnimationGeometry.routePath(turn.route, unit: unit, board: board)
                .stroke(turn.outcome.color.opacity(0.85), style: StrokeStyle(lineWidth: max(1.5, unit * 0.065), dash: [4, 3]))
            marker("起", position: turn.move.from)
            marker("落", position: turn.move.to)
        }.allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("上一手从 \(turn.move.from.x),\(turn.move.from.y) 到 \(turn.move.to.x),\(turn.move.to.y)")
            .accessibilityIdentifier("military.lastMove")
    }
    private func marker(_ title: String, position: ArmyPosition) -> some View {
        let point = ArmyAnimationGeometry.center(position, unit: unit)
        return Text(title).font(.system(size: max(8, unit * 0.32), weight: .bold)).foregroundStyle(.white)
            .frame(width: unit * 0.6, height: unit * 0.6).background(turn.outcome.color.opacity(0.9), in: Circle())
            .position(x: point.x, y: point.y - unit * 0.45)
    }
}
