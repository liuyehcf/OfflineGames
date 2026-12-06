import Combine
import Foundation

enum SpiderMode: Int, CaseIterable, Codable {
    case one = 1, two = 2, four = 4
    var name: String { switch self { case .one: "单花色"; case .two: "双花色"; case .four: "四花色" } }
}
struct SpiderSnapshot: Codable {
    var columns: [[PlayingCard]]
    var stock: [PlayingCard]
    var faceUp: Set<Int>
    var completed: [[PlayingCard]]
    var moves: Int
    var score: Int
}
struct SpiderState: Codable {
    var mode: SpiderMode
    var columns: [[PlayingCard]]
    var stock: [PlayingCard]
    var faceUp: Set<Int>
    var completed: [[PlayingCard]] = []
    var moves = 0
    var score = 500
    var elapsed = 0
    var history: [SpiderSnapshot] = []
    var message = "按 K 到 A 降序接牌；同花色连续牌可以一起移动。"
    var won: Bool { completed.count == 8 }
}
struct SpiderSelection: Equatable { var column: Int; var index: Int }
struct SpiderMove { var from: SpiderSelection; var to: Int }

final class SpiderGame: ObservableObject {
    @Published var state: SpiderState
    @Published var selected: SpiderSelection?
    @Published var hintedColumn: Int?
    @Published var paused = false
    @Published var back: KlondikeBack
    private let defaults: UserDefaults
    init(defaults: UserDefaults = .standard, initialState: SpiderState? = nil) {
        self.defaults = defaults
        back = KlondikeBack(rawValue: defaults.string(forKey: "spider.back") ?? "blue") ?? .blue
        if let initialState { state = initialState }
        else if let saved = LocalSave.read(SpiderState.self, key: "spider.v1", defaults: defaults), saved.columns.count == 10 {
            state = saved
        } else { state = Self.deal(.one) }
    }
    static func deal(_ mode: SpiderMode) -> SpiderState {
        let suits = mode == .one ? [0] : mode == .two ? [0, 1] : [0, 1, 2, 3]
        var deck = (0..<104).map { PlayingCard(id: $0, rank: $0 % 13 + 1, suit: suits[($0 / 13) % suits.count]) }
        deck.shuffle(); var columns: [[PlayingCard]] = [], faceUp: Set<Int> = []
        for index in 0..<10 {
            let count = index < 4 ? 6 : 5
            let column = Array(deck.prefix(count)); deck.removeFirst(count); columns.append(column); faceUp.insert(column.last!.id)
        }
        return SpiderState(mode: mode, columns: columns, stock: deck, faceUp: faceUp)
    }
    func newGame(_ mode: SpiderMode) { state = Self.deal(mode); selected = nil; hintedColumn = nil; paused = false; save() }
    func save() { LocalSave.write(state, key: "spider.v1", defaults: defaults) }
    func setBack(_ style: KlondikeBack) { back = style; defaults.set(style.rawValue, forKey: "spider.back") }
    func canLift(_ selection: SpiderSelection) -> Bool {
        guard (0..<10).contains(selection.column), state.columns[selection.column].indices.contains(selection.index) else { return false }
        let cards = Array(state.columns[selection.column].dropFirst(selection.index))
        return cards.allSatisfy { state.faceUp.contains($0.id) } && zip(cards, cards.dropFirst()).allSatisfy { $0.rank == $1.rank + 1 && $0.suit == $1.suit }
    }
    func canMove(_ selection: SpiderSelection, to destination: Int) -> Bool {
        guard (0..<10).contains(destination), destination != selection.column, canLift(selection) else { return false }
        guard let target = state.columns[destination].last else { return true }
        return state.faceUp.contains(target.id) && target.rank == state.columns[selection.column][selection.index].rank + 1
    }
    @discardableResult func move(_ selection: SpiderSelection, to destination: Int) -> Bool {
        guard !paused, !state.won, canMove(selection, to: destination) else { return false }
        remember(); let moving = Array(state.columns[selection.column].dropFirst(selection.index))
        state.columns[selection.column].removeLast(moving.count); state.columns[destination] += moving
        revealTop(selection.column); state.moves += 1; state.score -= 1; selected = nil; hintedColumn = nil
        clearRuns(); state.message = state.won ? "全部八组收齐！恭喜完成蜘蛛纸牌。" : "已移动 \(moving.count) 张牌。"; save(); ArcadeStyle.feedback(); return true
    }
    func tap(column: Int, index: Int? = nil) {
        guard !paused, !state.won else { return }
        if let selected, selected.column != column {
            if move(selected, to: column) { return }
            state.message = "只能接到大一点的牌下方，或移入空列。"
        }
        guard let index else { return }
        let choice = SpiderSelection(column: column, index: index)
        if canLift(choice) { selected = selected == choice ? nil : choice; hintedColumn = nil }
        else { state.message = "暗牌不能移动；成组移动需要同花色且连续降序。" }
    }
    @discardableResult func dealRow() -> Bool {
        guard !paused, !state.won, state.stock.count >= 10 else { return false }
        guard state.columns.allSatisfy({ !$0.isEmpty }) else { state.message = "先填满空列，才能从发牌堆发牌。"; return false }
        remember()
        for column in 0..<10 { let card = state.stock.removeFirst(); state.columns[column].append(card); state.faceUp.insert(card.id) }
        state.moves += 1; state.score -= 1; selected = nil; hintedColumn = nil; clearRuns()
        state.message = state.won ? "全部八组收齐！" : "每列已发一张牌。"; save(); return true
    }
    func undo() {
        guard !paused, let snapshot = state.history.popLast() else { return }
        state.columns = snapshot.columns; state.stock = snapshot.stock; state.faceUp = snapshot.faceUp; state.completed = snapshot.completed
        state.moves = snapshot.moves; state.score = snapshot.score; selected = nil; hintedColumn = nil; state.message = "已撤销上一步。"; save()
    }
    func moves() -> [SpiderMove] {
        var result: [SpiderMove] = []
        for column in 0..<10 {
            for index in state.columns[column].indices {
                let selection = SpiderSelection(column: column, index: index)
                for destination in 0..<10 where canMove(selection, to: destination) {
                    if index == 0 && state.columns[destination].isEmpty { continue }
                    result.append(.init(from: selection, to: destination))
                }
            }
        }
        return result
    }
    func hint() {
        guard !paused, !state.won else { return }
        func value(_ move: SpiderMove) -> Int {
            let card = state.columns[move.from.column][move.from.index]
            let uncover = move.from.index > 0 && !state.faceUp.contains(state.columns[move.from.column][move.from.index - 1].id)
            let sameSuit = state.columns[move.to].last?.suit == card.suit
            return (uncover ? 20 : 0) + (sameSuit ? 10 : 0) + state.columns[move.from.column].count - move.from.index
        }
        if let move = moves().max(by: { value($0) < value($1) }) {
            selected = move.from; hintedColumn = move.to
            state.message = "将第 \(move.from.column + 1) 列选中的牌移到第 \(move.to + 1) 列。"
        } else { selected = nil; hintedColumn = nil; state.message = state.stock.isEmpty ? "没有可用走法，可撤销或重新开始。" : state.columns.contains(where: \.isEmpty) ? "空列未填满，不能发牌。可撤销或重新开始。" : "暂时没有可用走法，可尝试发牌。" }
    }
    func tick() { if !paused && !state.won { state.elapsed += 1 } }
    private func remember() {
        state.history.append(.init(columns: state.columns, stock: state.stock, faceUp: state.faceUp, completed: state.completed, moves: state.moves, score: state.score))
        if state.history.count > 150 { state.history.removeFirst() }
    }
    private func revealTop(_ column: Int) { if let card = state.columns[column].last { state.faceUp.insert(card.id) } }
    private func clearRuns() {
        for column in 0..<10 {
            while state.columns[column].count >= 13 {
                let tail = Array(state.columns[column].suffix(13))
                guard tail.map(\.rank) == Array((1...13).reversed()), Set(tail.map(\.suit)).count == 1, tail.allSatisfy({ state.faceUp.contains($0.id) }) else { break }
                state.completed.append(tail); state.columns[column].removeLast(13); state.score += 100; revealTop(column)
            }
        }
    }
}
