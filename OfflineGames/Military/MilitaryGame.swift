import Combine
import Foundation

enum ArmyKind: Int, CaseIterable, Codable {
    case flag = 0, engineer, platoon, company, battalion, regiment, brigade, division, army, commander, mine, bomb
    var name: String {
        switch self {
        case .flag: "军旗"; case .engineer: "工兵"; case .platoon: "排长"; case .company: "连长"
        case .battalion: "营长"; case .regiment: "团长"; case .brigade: "旅长"; case .division: "师长"
        case .army: "军长"; case .commander: "司令"; case .mine: "地雷"; case .bomb: "炸弹"
        }
    }
    var shortName: String {
        switch self {
        case .flag: "旗"; case .engineer: "工"; case .platoon: "排"; case .company: "连"
        case .battalion: "营"; case .regiment: "团"; case .brigade: "旅"; case .division: "师"
        case .army: "军"; case .commander: "司"; case .mine: "雷"; case .bomb: "炸"
        }
    }
    var mobile: Bool { self != .flag && self != .mine }
    static let armySet: [ArmyKind] = [.flag, .commander, .army, .division, .division, .brigade, .brigade,
        .regiment, .regiment, .battalion, .battalion, .company, .company, .company, .platoon, .platoon, .platoon,
        .engineer, .engineer, .engineer, .mine, .mine, .mine, .bomb, .bomb]
}

struct ArmyPiece: Identifiable, Codable {
    var id = UUID()
    var owner: Int
    var kind: ArmyKind
    var position: ArmyPosition
    var revealed = false
}

enum ArmyCombat {
    enum Outcome { case attackerWins, defenderWins, bothDie }
    static func resolve(_ attacker: ArmyKind, _ defender: ArmyKind) -> Outcome {
        if defender == .flag { return .attackerWins }
        if attacker == .bomb || defender == .bomb { return .bothDie }
        if defender == .mine { return attacker == .engineer ? .attackerWins : .defenderWins }
        if attacker.rawValue == defender.rawValue { return .bothDie }
        return attacker.rawValue > defender.rawValue ? .attackerWins : .defenderWins
    }
}

enum MilitaryPhase: String, Codable { case deployment, playing, finished }

struct ArmyMove: Codable {
    var pieceID: UUID
    var from: ArmyPosition
    var to: ArmyPosition
}

struct MilitaryState: Codable {
    var pieces: [ArmyPiece] = []
    var phase: MilitaryPhase = .deployment
    var currentPlayer = 0
    var eliminated = Array(repeating: false, count: 4)
    var ply = 0
    var quietMoves = 0
    var winningTeam: Int?
    var message = "点击两枚己方棋子交换位置，或从布局库选择经典方案。"
    var log: [String] = []
    var recentMoves: [ArmyMove] = []
    var lastTurn: ArmyTurnRecord?
}

enum ArmyDeployment {
    static func allows(_ kind: ArmyKind, at station: ArmyStation, owner: Int) -> Bool {
        guard station.owner == owner, !station.isCamp, let row = station.row else { return false }
        switch kind {
        case .flag: return station.isHeadquarters
        case .mine: return row >= 4
        case .bomb: return row != 0
        default: return true
        }
    }

    static func make(owner: Int) -> [ArmyPiece] {
        ClassicArmyLayouts.all[owner * 2].pieces(owner: owner)
    }
}

final class MilitaryGame: ObservableObject {
    static let playerNames = ["红方 · 你", "蓝方 · AI", "金方 · 队友", "紫方 · AI"]
    @Published var state: MilitaryState
    @Published var selected: UUID?
    @Published var paused = false
    @Published var savedLayouts: [ArmyLayout]
    @Published var layoutName: String
    @Published var moveDuration: Double
    @Published private(set) var presentation: ArmyTurnPresentation?
    @Published private(set) var hasArrived = false
    var presentationEnabled = false
    static let resultDisplayDuration = 0.8
    var isPresenting: Bool { presentation != nil }
    private let defaults: UserDefaults
    let board = MilitaryBoard.standard

    init(defaults: UserDefaults = .standard, initialState: MilitaryState? = nil) {
        self.defaults = defaults
        let duration = defaults.object(forKey: "military.moveDuration") as? Double ?? 0.5
        moveDuration = min(2, max(0.1, duration))
        savedLayouts = (LocalSave.read([ArmyLayout].self, key: "military.layouts.v1", defaults: defaults) ?? []).filter(\.isValid)
        layoutName = defaults.string(forKey: "military.layoutName") ?? ClassicArmyLayouts.all[0].name
        if let initialState { state = initialState }
        else if let saved = LocalSave.read(MilitaryState.self, key: "military.v1", defaults: defaults), saved.eliminated.count == 4,
           (0..<4).contains(saved.currentPlayer), Set(saved.pieces.map(\.position)).count == saved.pieces.count {
            state = saved
        } else {
            state = MilitaryState(); state.pieces = (0..<4).flatMap { ArmyDeployment.make(owner: $0) }
            applyPreferredLayout()
        }
    }

    var selectedPiece: ArmyPiece? { state.pieces.first { $0.id == selected } }
    var destinations: Set<ArmyPosition> {
        guard !isPresenting, state.phase == .playing, state.currentPlayer == 0, let piece = selectedPiece else { return [] }
        return board.destinations(for: piece, pieces: state.pieces)
    }

    func save() { LocalSave.write(state, key: "military.v1", defaults: defaults) }
    func setMoveDuration(_ seconds: Double) {
        guard seconds.isFinite else { return }
        moveDuration = min(2, max(0.1, seconds))
        defaults.set(moveDuration, forKey: "military.moveDuration")
    }
    func finishPresentation(_ id: UUID? = nil) {
        if id == nil || presentation?.id == id { presentation = nil; hasArrived = false }
    }
    func arrivePresentation(_ id: UUID) {
        if presentation?.id == id { hasArrived = true }
    }
    func newGame() {
        finishPresentation()
        state = MilitaryState(); state.pieces = (0..<4).flatMap { ArmyDeployment.make(owner: $0) }
        applyPreferredLayout()
        selected = nil; paused = false; save()
    }

    func applyLayout(_ layout: ArmyLayout) {
        guard state.phase == .deployment, layout.isValid else { return }
        state.pieces.removeAll { $0.owner == 0 }; state.pieces += layout.pieces(owner: 0)
        layoutName = layout.name; selected = nil
        defaults.set(layout.id, forKey: "military.preferredLayout")
        defaults.set(layout.name, forKey: "military.layoutName")
        state.message = "已使用「\(layout.name)」。可交换棋子调整，再保存自己的布局。"; save()
    }

    @discardableResult func saveLayout(named name: String) -> Bool {
        guard state.phase == .deployment else { return false }
        let name = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(30))
        guard !name.isEmpty else { return false }
        let existing = savedLayouts.first { $0.name == name }
        let layout = ArmyLayout.from(pieces: state.pieces, name: name, id: existing?.id ?? UUID().uuidString)
        guard layout.isValid else { return false }
        if let index = savedLayouts.firstIndex(where: { $0.id == layout.id }) { savedLayouts[index] = layout }
        else { savedLayouts.append(layout) }
        LocalSave.write(savedLayouts, key: "military.layouts.v1", defaults: defaults)
        defaults.set(layout.id, forKey: "military.preferredLayout"); defaults.set(layout.name, forKey: "military.layoutName")
        layoutName = name; state.message = "已保存「\(name)」，下次布阵可直接使用。"; save(); return true
    }

    func deleteLayout(_ layout: ArmyLayout) {
        savedLayouts.removeAll { $0.id == layout.id }
        LocalSave.write(savedLayouts, key: "military.layouts.v1", defaults: defaults)
        if defaults.string(forKey: "military.preferredLayout") == layout.id { defaults.removeObject(forKey: "military.preferredLayout") }
    }

    private func applyPreferredLayout() {
        let id = defaults.string(forKey: "military.preferredLayout")
        let layout = (ClassicArmyLayouts.all + savedLayouts).first { $0.id == id } ?? ClassicArmyLayouts.all[0]
        state.pieces.removeAll { $0.owner == 0 }; state.pieces += layout.pieces(owner: 0); layoutName = layout.name
        defaults.set(layoutName, forKey: "military.layoutName")
        state.message = "当前布局：\(layout.name)。点击己方两枚棋子交换，或打开布局库。"
    }
    func begin() {
        guard state.phase == .deployment else { return }
        state.phase = .playing; state.currentPlayer = 0; selected = nil; paused = false
        state.message = "轮到你：选择红方棋子，再点击高亮的落点。"; save()
    }

    func tap(_ position: ArmyPosition) {
        guard !paused, !isPresenting, state.phase != .finished else { return }
        let target = state.pieces.first { $0.position == position }
        if state.phase == .deployment {
            guard let target, target.owner == 0 else { return }
            if let source = selectedPiece, source.id != target.id {
                guard let a = board.lookup[source.position], let b = board.lookup[target.position],
                      ArmyDeployment.allows(source.kind, at: b, owner: 0), ArmyDeployment.allows(target.kind, at: a, owner: 0) else {
                    state.message = "军旗须在大本营，地雷须在后两排，炸弹不能在第一排。"; return
                }
                let sourceIndex = state.pieces.firstIndex { $0.id == source.id }!
                let targetIndex = state.pieces.firstIndex { $0.id == target.id }!
                state.pieces[sourceIndex].position = target.position; state.pieces[targetIndex].position = source.position
                selected = nil; layoutName = "自定义布阵"; defaults.set(layoutName, forKey: "military.layoutName"); state.message = "已交换布阵位置，可保存为自定义布局。"; save(); ArcadeStyle.feedback()
            } else { selected = target.id }
            return
        }
        guard state.currentPlayer == 0 else { return }
        if let source = selectedPiece, destinations.contains(position) { perform(.init(pieceID: source.id, from: source.position, to: position)); return }
        if let target, target.owner == 0 {
            selected = selected == target.id ? nil : target.id
            if !target.kind.mobile { state.message = "\(target.kind.name)不能移动。" }
            else if board.lookup[target.position]?.isHeadquarters == true { state.message = "进入大本营的棋子不能再移动。" }
            else { state.message = "已选择\(target.kind.name)，点击高亮落点行棋。" }
        } else if let source = selectedPiece {
            if let target, target.owner % 2 == source.owner % 2 { state.message = "不能攻击队友的棋子。" }
            else if target != nil && board.lookup[position]?.isCamp == true { state.message = "营地内的棋子受保护，不能攻击。" }
            else { state.message = source.kind == .engineer ? "这个位置不可达，请选择高亮落点。" : "这个位置不可达；铁路岔口转弯需要工兵。" }
        }
    }

    @discardableResult func perform(_ move: ArmyMove) -> Bool {
        guard !paused, !isPresenting, state.phase == .playing, let attacker = state.pieces.first(where: { $0.id == move.pieceID }),
              attacker.owner == state.currentPlayer, attacker.position == move.from,
              let route = board.routes(for: attacker, pieces: state.pieces)[move.to] else { return false }
        let before = state.pieces
        var turn = ArmyTurnRecord(number: state.ply + 1, move: move, actor: attacker.owner, defender: nil, outcome: .moved, route: route)
        var removed: [ArmyPiece] = []
        var event: String
        if let defender = state.pieces.first(where: { $0.position == move.to }) {
            turn.defender = defender.owner
            state.quietMoves = 0
            let outcome = ArmyCombat.resolve(attacker.kind, defender.kind)
            switch outcome {
            case .attackerWins: turn.outcome = .attackerWins; removed = [defender]; event = "\(Self.playerNames[attacker.owner])吃掉\(Self.playerNames[defender.owner])的棋子。"
            case .defenderWins: turn.outcome = .defenderWins; removed = [attacker]; event = "\(Self.playerNames[attacker.owner])进攻失利，进攻棋子阵亡；\(Self.playerNames[defender.owner])的棋子留下。"
            case .bothDie: turn.outcome = .bothDie; removed = [attacker, defender]; event = "\(Self.playerNames[attacker.owner])与\(Self.playerNames[defender.owner])双方同归于尽。"
            }
            state.pieces.removeAll { piece in removed.contains { $0.id == piece.id } }
            if outcome == .attackerWins, let index = state.pieces.firstIndex(where: { $0.id == attacker.id }) { state.pieces[index].position = move.to }
            for piece in removed where piece.kind == .commander {
                if let index = state.pieces.firstIndex(where: { $0.owner == piece.owner && $0.kind == .flag }) { state.pieces[index].revealed = true }
                event += " \(Self.playerNames[piece.owner])司令阵亡，军旗亮出。"
            }
            if defender.kind == .flag {
                turn.capturedFlag = true
                eliminate(defender.owner); event = "\(Self.playerNames[attacker.owner])夺取军旗！\(Self.playerNames[defender.owner])出局。"
            }
        } else {
            state.quietMoves += 1
            if let index = state.pieces.firstIndex(where: { $0.id == attacker.id }) { state.pieces[index].position = move.to }
            event = "\(Self.playerNames[attacker.owner])完成行棋。"
        }
        state.ply += 1; selected = nil
        let previousTurn = state.lastTurn
        state.lastTurn = turn
        if presentationEnabled { hasArrived = false; presentation = .init(record: turn, piecesBefore: before, previousTurn: previousTurn, attacker: attacker, duration: moveDuration) }
        state.recentMoves.append(move); if state.recentMoves.count > 16 { state.recentMoves.removeFirst() }
        appendLog(event)
        advanceTurn(); save(); ArcadeStyle.feedback(); return true
    }

    func playAI() {
        guard !paused, !isPresenting, state.phase == .playing, state.currentPlayer != 0 else { return }
        if let move = bestAIMove() { perform(move) }
        else { eliminate(state.currentPlayer); appendLog("无棋可走，\(Self.playerNames[state.currentPlayer])出局。"); advanceTurn(); save() }
    }

    func bestAIMove() -> ArmyMove? {
        let owner = state.currentPlayer
        let targets = (0..<4).filter { $0 % 2 != owner % 2 && !state.eliminated[$0] }
            .flatMap { opponent in [1, 3].map { MilitaryBoard.position(owner: opponent, row: 5, column: $0) } }
        let occupied = Dictionary(uniqueKeysWithValues: state.pieces.map { ($0.position, $0) })
        var best: ArmyMove?, bestScore = -Double.infinity
        for piece in state.pieces where piece.owner == owner && piece.kind.mobile {
            for destination in board.destinations(for: piece, pieces: state.pieces) {
                let oldDistance = targets.map { distance(piece.position, $0) }.min() ?? 0
                let newDistance = targets.map { distance(destination, $0) }.min() ?? 0
                var score = Double(oldDistance - newDistance) * 0.7 - Double(newDistance) * 0.05 + Double.random(in: 0...1.4)
                if board.lookup[destination]?.isCamp == true { score += 0.7 }
                if board.lookup[destination]?.isHeadquarters == true { score -= 4 }
                if state.recentMoves.contains(where: { $0.pieceID == piece.id && $0.from == destination }) { score -= 6 }
                if let defender = occupied[destination] {
                    // AI sees its own ranks and publicly revealed flags only.
                    // Unrevealed enemy ranks never enter the evaluation.
                    if defender.revealed {
                        switch ArmyCombat.resolve(piece.kind, defender.kind) {
                        case .attackerWins: score += defender.kind == .flag ? 1000 : 12
                        case .defenderWins: score -= 20
                        case .bothDie: score += 3
                        }
                    } else {
                        score += piece.kind == .bomb ? 7 : 3 + Double(piece.kind.rawValue) * 0.55
                        if (board.lookup[destination]?.row ?? 0) >= 4 && piece.kind == .engineer { score += 4 }
                        if board.lookup[destination]?.isHeadquarters == true { score += 10 }
                    }
                }
                if score > bestScore { bestScore = score; best = .init(pieceID: piece.id, from: piece.position, to: destination) }
            }
        }
        return best
    }

    private func distance(_ a: ArmyPosition, _ b: ArmyPosition) -> Int { abs(a.x - b.x) + abs(a.y - b.y) }
    private func eliminate(_ player: Int) { state.eliminated[player] = true; state.pieces.removeAll { $0.owner == player } }
    private func appendLog(_ event: String) {
        state.log.insert(event, at: 0); if state.log.count > 40 { state.log.removeLast() }
        state.message = event
    }
    private func checkVictory() -> Bool {
        for team in 0..<2 where (0..<4).filter({ $0 % 2 == team }).allSatisfy({ state.eliminated[$0] }) {
            state.phase = .finished; state.winningTeam = 1 - team
            state.message = 1 - team == 0 ? "你和队友获得胜利！" : "蓝紫联军获胜，再来挑战吧。"
            return true
        }
        if state.quietMoves >= 300 {
            state.phase = .finished; state.winningTeam = nil; state.message = "连续 300 步未发生战斗，本局和棋。"; return true
        }
        return false
    }
    private func advanceTurn() {
        if checkVictory() { return }
        for _ in 0..<4 {
            state.currentPlayer = (state.currentPlayer + 1) % 4
            if state.eliminated[state.currentPlayer] { continue }
            let canMove = state.pieces.filter { $0.owner == state.currentPlayer }.contains { !board.destinations(for: $0, pieces: state.pieces).isEmpty }
            if !canMove {
                let owner = state.currentPlayer; eliminate(owner); appendLog("\(Self.playerNames[owner])无棋可走，出局。")
                if checkVictory() { return }
                continue
            }
            return
        }
        _ = checkVictory()
    }
}
