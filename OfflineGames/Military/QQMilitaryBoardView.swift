import SwiftUI

struct MilitaryBoardView: View {
    @ObservedObject var game: MilitaryGame
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: game.presentation == nil)) { timeline in
        GeometryReader { geometry in
            let unit = geometry.size.width / 17
            let presentation = game.presentation
            let elapsed = presentation.map { max(0, timeline.date.timeIntervalSince($0.started)) } ?? 0
            let visible = presentation?.piecesBefore ?? game.state.pieces
            let pieces = Dictionary(uniqueKeysWithValues: visible.map { ($0.position, $0) })
            let live = Dictionary(uniqueKeysWithValues: game.state.pieces.map { ($0.id, $0) })
            let destinations = game.destinations
            ZStack {
                QQArmyStyle.table
                Canvas { context, _ in
                    func center(_ p: ArmyPosition) -> CGPoint { .init(x: (CGFloat(p.x) + 0.5) * unit, y: (CGFloat(p.y) + 0.5) * unit) }
                    for station in game.board.stations {
                        let a = station.position
                        for b in game.board.roads[a] ?? [] where a.y * 17 + a.x < b.y * 17 + b.x {
                            var path = Path(); path.move(to: center(a))
                            if let curve = game.board.curveDirections(from: a, to: b) {
                                let start = center(a), end = center(b), handle = unit * 0.25
                                path.addCurve(to: end, control1: .init(x: start.x + CGFloat(curve.incoming.x) * handle, y: start.y + CGFloat(curve.incoming.y) * handle), control2: .init(x: end.x - CGFloat(curve.outgoing.x) * handle, y: end.y - CGFloat(curve.outgoing.y) * handle))
                            } else { path.addLine(to: center(b)) }
                            if game.board.rails[a]?.contains(b) == true {
                                context.stroke(path, with: .color(Color(red: 0.37, green: 0.60, blue: 0.68)), lineWidth: max(2, unit * 0.14))
                                context.stroke(path, with: .color(.white.opacity(0.9)), lineWidth: max(1, unit * 0.045))
                                context.stroke(path, with: .color(QQArmyStyle.table), style: StrokeStyle(lineWidth: unit * 0.10, dash: [unit * 0.08, unit * 0.19]))
                            } else { context.stroke(path, with: .color(Color(red: 0.69, green: 0.58, blue: 0.28)), lineWidth: max(0.8, unit * 0.035)) }
                        }
                    }
                    if game.state.lastTurn == nil, let last = game.state.recentMoves.last, game.state.phase != .deployment {
                        let a = center(last.from), b = center(last.to)
                        var arrow = Path(); arrow.move(to: a); arrow.addLine(to: b)
                        let angle = atan2(b.y - a.y, b.x - a.x), length = unit * 0.35
                        arrow.move(to: .init(x: b.x - cos(angle - 0.5) * length, y: b.y - sin(angle - 0.5) * length))
                        arrow.addLine(to: b); arrow.addLine(to: .init(x: b.x - cos(angle + 0.5) * length, y: b.y - sin(angle + 0.5) * length))
                        context.stroke(arrow, with: .color(.yellow.opacity(0.6)), lineWidth: 1.3)
                    }
                }.allowsHitTesting(false)
                ForEach(game.board.stations, id: \.position) { station in
                    let piece = pieces[station.position], highlighted = destinations.contains(station.position)
                    let sideways = station.owner == 1 || station.owner == 3
                    ZStack {
                        if station.isCamp {
                            Circle().fill(QQArmyStyle.table).overlay(Circle().stroke(Color(red: 0.75, green: 0.57, blue: 0.3), lineWidth: max(1, unit * 0.065)))
                                .frame(width: unit * 0.83, height: unit * 0.83)
                        } else {
                            RoundedRectangle(cornerRadius: 2).fill(QQArmyStyle.table)
                                .overlay(RoundedRectangle(cornerRadius: 2).stroke(Color(red: 0.40, green: 0.58, blue: 0.64), lineWidth: max(1, unit * 0.05)))
                                .frame(width: unit * 0.70, height: unit * 0.66)
                        }
                        if let piece, piece.id != presentation?.attacker.id {
                            let known = piece.owner == 0 || piece.revealed || (presentation != nil && elapsed >= presentation!.duration && live[piece.id]?.revealed == true)
                            let opacity = presentation == nil || elapsed < presentation!.duration || live[piece.id] != nil ? 1.0 : max(0, 1 - (elapsed - presentation!.duration) / 0.32)
                            ArmyPieceFace(owner: piece.owner, kind: known ? piece.kind : nil, selected: piece.id == game.selected)
                                .frame(width: unit * 0.94, height: unit * 0.69)
                                .rotationEffect(.degrees(sideways ? 90 : 0))
                                .scaleEffect(0.7 + opacity * 0.3).opacity(opacity)
                        }
                        if highlighted {
                            if piece != nil {
                                Rectangle().stroke(.red, lineWidth: 2).frame(width: unit * 0.96, height: unit * 0.93)
                            } else {
                                Circle().fill(QQArmyStyle.gold).frame(width: unit * 0.22, height: unit * 0.22)
                            }
                        }
                    }.frame(width: unit, height: unit).contentShape(Rectangle())
                        .onTapGesture { game.tap(station.position) }
                        .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
                        .accessibilityAction { game.tap(station.position) }
                        .position(x: (CGFloat(station.position.x) + 0.5) * unit, y: (CGFloat(station.position.y) + 0.5) * unit)
                        .accessibilityLabel(label(station, piece: piece))
                        .accessibilityValue(highlighted ? (piece == nil ? "可移动到此处" : "可攻击") : piece?.id == game.selected && piece != nil ? "已选择" : "")
                        .accessibilityIdentifier("military.cell.\(station.position.x).\(station.position.y)")
                }
                if let turn = game.isPresenting && !game.hasArrived ? presentation?.previousTurn : game.state.lastTurn {
                    ArmyMoveMarkers(turn: turn, unit: unit, board: game.board)
                }
                if let presentation {
                    ArmyMovingPiece(presentation: presentation, elapsed: elapsed, unit: unit, board: game.board)
                }
                seat(2, unit: unit).position(x: geometry.size.width * 0.17, y: geometry.size.height * 0.19)
                seat(1, unit: unit).position(x: geometry.size.width * 0.83, y: geometry.size.height * 0.19)
                seat(3, unit: unit).position(x: geometry.size.width * 0.17, y: geometry.size.height * 0.81)
                seat(0, unit: unit).position(x: geometry.size.width * 0.83, y: geometry.size.height * 0.81)
            }
        }
        }.accessibilityElement(children: .contain).accessibilityIdentifier("military.board").accessibilityValue(game.isPresenting ? "行棋动画中" : "静止")
    }
    private func seat(_ player: Int, unit: CGFloat) -> some View {
        VStack(spacing: 3) {
            ArmyPortrait(owner: player).frame(width: unit * 1.6, height: unit * 1.6)
            Text(QQArmyStyle.names[player]).font(.system(size: max(9, unit * 0.39), weight: .semibold)).foregroundStyle(.white)
            Text(game.state.eliminated[player] ? "已出局" : player % 2 == 0 ? "我方 · \(game.state.pieces.filter { $0.owner == player }.count) 枚" : "对手 · \(game.state.pieces.filter { $0.owner == player }.count) 枚")
                .font(.system(size: max(8, unit * 0.34))).foregroundStyle(.white.opacity(0.7))
            if (game.presentation?.record.actor ?? game.state.currentPlayer) == player && game.state.phase == .playing {
                Text(game.paused ? "暂停" : game.isPresenting && game.hasArrived ? "刚刚行棋" : "行棋中").font(.system(size: max(8, unit * 0.34))).foregroundStyle(.yellow)
            }
        }.padding(5).background(QQArmyStyle.panel.opacity(0.7))
            .overlay(Rectangle().stroke((game.presentation?.record.actor ?? game.state.currentPlayer) == player && game.state.phase == .playing ? QQArmyStyle.gold : .clear, lineWidth: 1).allowsHitTesting(false))
            .allowsHitTesting(false)
    }
    private func label(_ station: ArmyStation, piece: ArmyPiece?) -> String {
        if let piece { return "\(MilitaryGame.playerNames[piece.owner])，\(piece.owner == 0 || piece.revealed ? piece.kind.name : "暗棋")，位置 \(station.position.x), \(station.position.y)" }
        return "\(station.isCamp ? "营地" : station.isHeadquarters ? "大本营" : "空站")，位置 \(station.position.x), \(station.position.y)"
    }
}
