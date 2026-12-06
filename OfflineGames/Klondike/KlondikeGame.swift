import Combine
import Foundation

enum KlondikeDraw: Int, CaseIterable, Codable { case one = 1, three = 3 }
enum KlondikeBack: String, CaseIterable, Codable { case blue, red, landscape }
enum KlondikeSource: Equatable {
    case waste, tableau(Int, Int), foundation(Int)
    var token: String {
        switch self { case .waste: "w"; case .tableau(let column, let index): "t:\(column):\(index)"; case .foundation(let index): "f:\(index)" }
    }
    init?(token: String) {
        let parts = token.split(separator: ":")
        if token == "w" { self = .waste }
        else if parts.count == 3, parts[0] == "t", let column = Int(parts[1]), let index = Int(parts[2]) { self = .tableau(column, index) }
        else if parts.count == 2, parts[0] == "f", let index = Int(parts[1]) { self = .foundation(index) }
        else { return nil }
    }
}
enum KlondikeTarget: Equatable { case tableau(Int), foundation(Int) }
struct KlondikeMove { var from: KlondikeSource; var to: KlondikeTarget }
struct KlondikeSnapshot: Codable {
    var stock: [PlayingCard]
    var waste: [PlayingCard]
    var tableau: [[PlayingCard]]
    var foundations: [[PlayingCard]]
    var faceUp: Set<Int>
    var score: Int
    var moves: Int
    var recycles: Int
    var elapsed: Int
    var winBonus: Int
}
struct KlondikeState: Codable {
    var draw: KlondikeDraw
    var stock: [PlayingCard]
    var waste: [PlayingCard] = []
    var tableau: [[PlayingCard]]
    var foundations: [[PlayingCard]] = Array(repeating: [], count: 4)
    var faceUp: Set<Int>
    var autoFlip = false
    var back: KlondikeBack = .blue
    var score = 0
    var moves = 0
    var recycles = 0
    var elapsed = 0
    var started = false
    var winBonus = 0
    var history: [KlondikeSnapshot] = []
    var message = "点击牌堆翻牌；红黑交替，按 K 到 A 排列。"
    var won: Bool { foundations.reduce(0) { $0 + $1.count } == 52 }
}

final class KlondikeGame: ObservableObject {
    @Published var state: KlondikeState
    @Published var selected: KlondikeSource?
    @Published var hintTarget: KlondikeTarget?
    @Published var paused = false
    private var collecting = false
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard, initialState: KlondikeState? = nil) {
        self.defaults = defaults
        if let initialState { state = initialState }
        else if let saved = LocalSave.read(KlondikeState.self, key: "klondike.v1", defaults: defaults), saved.tableau.count == 7, saved.foundations.count == 4 {
            state = saved
        } else { state = Self.deal(.three) }
    }
    static func deal(_ draw: KlondikeDraw) -> KlondikeState {
        var deck = (0..<52).map { PlayingCard(id: $0, rank: $0 % 13 + 1, suit: $0 / 13) }
        deck.shuffle(); var tableau: [[PlayingCard]] = [], faceUp: Set<Int> = []
        for count in 1...7 {
            let pile = Array(deck.prefix(count)); deck.removeFirst(count)
            tableau.append(pile); faceUp.insert(pile.last!.id)
        }
        return KlondikeState(draw: draw, stock: deck, tableau: tableau, faceUp: faceUp)
    }
    func newGame(draw: KlondikeDraw? = nil, autoFlip: Bool? = nil) {
        let back = state.back, flip = autoFlip ?? state.autoFlip
        state = Self.deal(draw ?? state.draw); state.back = back; state.autoFlip = flip
        selected = nil; hintTarget = nil; paused = false; save()
    }
    func save() { LocalSave.write(state, key: "klondike.v1", defaults: defaults) }
    func cards(from source: KlondikeSource) -> [PlayingCard] {
        switch source {
        case .waste: return state.waste.last.map { [$0] } ?? []
        case .foundation(let index):
            guard (0..<4).contains(index) else { return [] }; return state.foundations[index].last.map { [$0] } ?? []
        case .tableau(let column, let index):
            guard (0..<7).contains(column), state.tableau[column].indices.contains(index) else { return [] }
            return Array(state.tableau[column].dropFirst(index))
        }
    }
    func canLift(_ source: KlondikeSource) -> Bool {
        let moving = cards(from: source)
        guard !moving.isEmpty else { return false }
        if case .tableau = source {
            return moving.allSatisfy { state.faceUp.contains($0.id) } && zip(moving, moving.dropFirst()).allSatisfy { $0.rank == $1.rank + 1 && $0.red != $1.red }
        }
        return true
    }
    func canMove(_ source: KlondikeSource, to target: KlondikeTarget) -> Bool {
        guard canLift(source), let card = cards(from: source).first else { return false }
        switch target {
        case .tableau(let column):
            guard (0..<7).contains(column) else { return false }
            if case .tableau(let origin, _) = source, origin == column { return false }
            guard let top = state.tableau[column].last else { return card.rank == 13 }
            return state.faceUp.contains(top.id) && top.rank == card.rank + 1 && top.red != card.red
        case .foundation(let index):
            guard (0..<4).contains(index), cards(from: source).count == 1 else { return false }
            if case .foundation = source { return false }
            guard let top = state.foundations[index].last else { return card.rank == 1 }
            return top.suit == card.suit && top.rank + 1 == card.rank
        }
    }
    @discardableResult func move(_ source: KlondikeSource, to target: KlondikeTarget) -> Bool {
        guard !paused, !state.won, canMove(source, to: target) else { return false }
        remember(); let moving = cards(from: source)
        switch source {
        case .waste: state.waste.removeLast()
        case .foundation(let index): state.foundations[index].removeLast()
        case .tableau(let column, _): state.tableau[column].removeLast(moving.count)
        }
        switch target {
        case .tableau(let column):
            state.tableau[column] += moving
            if source == .waste { adjust(5) }
            if case .foundation = source { adjust(-15) }
        case .foundation(let index): state.foundations[index] += moving; adjust(10)
        }
        if case .tableau(let column, _) = source, state.autoFlip { reveal(column) }
        finishAction("已移动 \(moving.count) 张牌。"); return true
    }
    @discardableResult func drawCards() -> Bool {
        guard !paused, !state.won, !state.stock.isEmpty || !state.waste.isEmpty else { return false }
        remember()
        if state.stock.isEmpty {
            state.stock = Array(state.waste.reversed()); state.waste = []; state.faceUp.subtract(state.stock.map(\.id))
            state.recycles += 1
            if state.draw == .one { adjust(-100) }
            else if state.recycles >= 3 { adjust(-20) }
            finishAction("已重新翻回牌堆。")
        } else {
            let count = min(state.draw.rawValue, state.stock.count)
            for _ in 0..<count {
                let card = state.stock.removeLast(); state.waste.append(card); state.faceUp.insert(card.id)
            }
            finishAction("已翻 \(count) 张牌。")
        }
        return true
    }
    @discardableResult func flipTop(_ column: Int) -> Bool {
        guard !paused, !state.won, (0..<7).contains(column), let card = state.tableau[column].last, !state.faceUp.contains(card.id) else { return false }
        remember(); reveal(column); finishAction("已翻开一张暗牌。"); return true
    }
    func tapTableau(_ column: Int, index: Int? = nil) {
        guard !paused, !state.won, (0..<7).contains(column) else { return }
        if let selected, move(selected, to: .tableau(column)) { return }
        if let index, index == state.tableau[column].count - 1, flipTop(column) { return }
        if let index {
            let source = KlondikeSource.tableau(column, index)
            if canLift(source) { selected = selected == source ? nil : source; hintTarget = nil }
            else { state.message = "只能移动红黑交替、连续降序的明牌。" }
        } else if selected != nil { state.message = "空列只能放 K 或以 K 开头的一组牌。" }
    }
    func tapWaste() { guard !paused, !state.won, !state.waste.isEmpty else { return }; selected = selected == .waste ? nil : .waste; hintTarget = nil }
    func tapFoundation(_ index: Int) {
        guard !paused, !state.won, (0..<4).contains(index) else { return }
        if let selected, move(selected, to: .foundation(index)) { return }
        if !state.foundations[index].isEmpty { selected = selected == .foundation(index) ? nil : .foundation(index); hintTarget = nil }
        else { state.message = "收牌区从 A 开始，按同花色升序排列。" }
    }
    @discardableResult func sendToFoundation(_ source: KlondikeSource) -> Bool {
        for index in 0..<4 where canMove(source, to: .foundation(index)) { return move(source, to: .foundation(index)) }
        return false
    }
    var canAutoFinish: Bool { !state.won && state.stock.isEmpty && state.waste.isEmpty && state.tableau.flatMap({ $0 }).allSatisfy { state.faceUp.contains($0.id) } }
    func autoFinish() {
        guard canAutoFinish, !paused else { return }
        collecting = true
        defer { collecting = false; save(); ArcadeStyle.feedback() }
        while !state.won {
            var moved = false
            for column in 0..<7 where !state.tableau[column].isEmpty {
                if sendToFoundation(.tableau(column, state.tableau[column].count - 1)) { moved = true }
            }
            if !moved { break }
        }
    }
    func hint() {
        guard !paused, !state.won else { return }
        for column in 0..<7 {
            if let top = state.tableau[column].last, !state.faceUp.contains(top.id) {
                selected = nil; hintTarget = .tableau(column); state.message = "点击第 \(column + 1) 列露出的暗牌，将它翻开。"; return
            }
        }
        var sources: [KlondikeSource] = [.waste]
        for column in 0..<7 { sources += state.tableau[column].indices.map { .tableau(column, $0) } }
        for source in sources where canLift(source) {
            for foundation in 0..<4 where canMove(source, to: .foundation(foundation)) {
                selected = source; hintTarget = .foundation(foundation); state.message = "把选中的牌移到高亮收牌区。"; return
            }
        }
        for source in sources where canLift(source) {
            for column in 0..<7 where canMove(source, to: .tableau(column)) {
                if case .tableau(_, let index) = source, index == 0, state.tableau[column].isEmpty { continue }
                selected = source; hintTarget = .tableau(column); state.message = "把选中的牌移到第 \(column + 1) 列。"; return
            }
        }
        selected = nil; hintTarget = nil; state.message = state.stock.isEmpty && state.waste.isEmpty ? "没有可见走法，可撤销或开始新局。" : "可以点击左上角的牌堆继续翻牌。"
    }
    func undo() {
        guard !paused, let snapshot = state.history.popLast() else { return }
        state.stock = snapshot.stock; state.waste = snapshot.waste; state.tableau = snapshot.tableau; state.foundations = snapshot.foundations; state.faceUp = snapshot.faceUp
        state.score = max(0, snapshot.score - 2 - (state.elapsed / 10 - snapshot.elapsed / 10) * 2)
        state.moves = snapshot.moves; state.recycles = snapshot.recycles; state.winBonus = snapshot.winBonus
        selected = nil; hintTarget = nil; state.message = "已撤销上一步。"; save()
    }
    func tick() {
        guard state.started, !paused, !state.won else { return }
        state.elapsed += 1; if state.elapsed % 10 == 0 { adjust(-2) }
    }
    private func remember() {
        state.history.append(.init(stock: state.stock, waste: state.waste, tableau: state.tableau, foundations: state.foundations, faceUp: state.faceUp, score: state.score, moves: state.moves, recycles: state.recycles, elapsed: state.elapsed, winBonus: state.winBonus))
        if state.history.count > 200 { state.history.removeFirst() }
    }
    private func reveal(_ column: Int) {
        if let top = state.tableau[column].last, state.faceUp.insert(top.id).inserted { adjust(5) }
    }
    private func adjust(_ points: Int) { state.score = max(0, state.score + points) }
    private func finishAction(_ message: String) {
        state.started = true; state.moves += 1; selected = nil; hintTarget = nil; state.message = message
        if state.won { state.winBonus = state.elapsed > 30 ? 700000 / state.elapsed : 0; adjust(state.winBonus); state.message = "恭喜！四个花色全部收齐。" }
        if !collecting { save(); ArcadeStyle.feedback() }
    }
}
