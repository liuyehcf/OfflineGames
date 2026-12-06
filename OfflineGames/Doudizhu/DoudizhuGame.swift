import Combine
import Foundation

enum DoudizhuPhase: String, Codable { case bidding, playing, finished }
struct DoudizhuPlayEvent: Identifiable {
    let id = UUID()
    let player: Int
    let pattern: DoudizhuPattern
    let cards: [PlayingCard]
}
enum DoudizhuActionKind: String, Codable { case bid, play, pass }
struct DoudizhuPlayerAction: Codable, Identifiable {
    var player: Int
    var kind: DoudizhuActionKind
    var cards: [PlayingCard]
    var title: String
    var number: Int
    var id: Int { player }
}
struct DoudizhuState: Codable {
    var hands: [[PlayingCard]] = [[], [], []]
    var bottom: [PlayingCard] = []
    var phase: DoudizhuPhase = .bidding
    var currentPlayer = 0
    var landlord: Int?
    var highestBid = 0
    var highestBidder: Int?
    var bidsMade = 0
    var bids = [-1, -1, -1]
    var lastCards: [PlayingCard] = []
    var lastPattern: DoudizhuPattern?
    var lastPlayer: Int?
    var passes = 0
    var multiplier = 1
    var playCounts = [0, 0, 0]
    var winner: Int?
    var roundPoints = 0
    var actionNumber = 0
    var message = "轮到你叫分，最高叫分者成为地主。"
    var log: [String] = []
    // Optional for compatibility with games saved before per-seat actions were added.
    var playerActions: [DoudizhuPlayerAction]?
}

final class DoudizhuGame: ObservableObject {
    static let names = ["你", "右家 AI", "左家 AI"]
    static let aiDelay: Double = 2.5
    static func nextPlayer(after player: Int) -> Int { (player + 1) % 3 }
    @Published var state: DoudizhuState
    @Published var selected: Set<Int> = []
    @Published var paused = false
    @Published var points: Int
    @Published var soundsEnabled: Bool
    @Published var lastPlayEvent: DoudizhuPlayEvent?
    private let defaults: UserDefaults
    init(defaults: UserDefaults = .standard, initialState: DoudizhuState? = nil) {
        self.defaults = defaults; points = defaults.integer(forKey: "doudizhu.points")
        soundsEnabled = defaults.object(forKey: "doudizhu.sounds") as? Bool ?? true
        if let initialState { state = initialState }
        else if let saved = LocalSave.read(DoudizhuState.self, key: "doudizhu.v1", defaults: defaults), saved.hands.count == 3 {
            state = saved
        } else { state = Self.deal() }
    }
    static func deal() -> DoudizhuState {
        var deck = (0..<52).map { PlayingCard(id: $0, rank: $0 / 4 + 3, suit: $0 % 4) }
        deck += [PlayingCard(id: 52, rank: 16, suit: 0), PlayingCard(id: 53, rank: 17, suit: 1)]
        deck.shuffle(); var state = DoudizhuState()
        for player in 0..<3 { state.hands[player] = sort(Array(deck[(player * 17)..<(player * 17 + 17)])) }
        state.bottom = Array(deck.suffix(3)); return state
    }
    static func sort(_ hand: [PlayingCard]) -> [PlayingCard] { hand.sorted { $0.rank == $1.rank ? $0.suit < $1.suit : $0.rank > $1.rank } }
    func newGame() { state = Self.deal(); selected = []; lastPlayEvent = nil; paused = false; save() }
    func toggleSounds() { soundsEnabled.toggle(); defaults.set(soundsEnabled, forKey: "doudizhu.sounds") }
    func save() { LocalSave.write(state, key: "doudizhu.v1", defaults: defaults) }
    func toggle(_ card: PlayingCard) {
        guard state.phase == .playing, !paused else { return }
        if !selected.insert(card.id).inserted { selected.remove(card.id) }
        ArcadeStyle.feedback()
    }
    func bid(_ value: Int) {
        guard state.phase == .bidding, !paused, value == 0 || (value > state.highestBid && value <= 3) else { return }
        let player = state.currentPlayer
        state.bids[player] = value; state.bidsMade += 1
        if value > 0 { state.highestBid = value; state.highestBidder = player }
        event("\(Self.names[player])\(value == 0 ? "不叫" : "叫 \(value) 分")。")
        recordAction(player, kind: .bid, title: value == 0 ? "不叫" : "叫 \(value) 分")
        if value == 3 || state.bidsMade == 3 {
            if let landlord = state.highestBidder {
                state.landlord = landlord; state.hands[landlord] = Self.sort(state.hands[landlord] + state.bottom)
                state.phase = .playing; state.currentPlayer = landlord
                state.message = "\(Self.names[landlord])成为地主，先出牌。"
            } else { state = Self.deal(); state.message = "三家都不叫，重新发牌。" }
        } else { state.currentPlayer = Self.nextPlayer(after: player) }
        save()
    }
    @discardableResult func play(_ cards: [PlayingCard]) -> Bool {
        guard state.phase == .playing, !paused, !cards.isEmpty,
              cards.allSatisfy({ state.hands[state.currentPlayer].contains($0) }) else { return false }
        guard let pattern = DoudizhuRules.pattern(cards) else { state.message = "所选牌不构成合法牌型，请重新选择。"; return false }
        if let previous = state.lastPattern, !pattern.beats(previous) { state.message = "需要相同牌型、相同张数且更大的牌，或使用炸弹。"; return false }
        let player = state.currentPlayer, ids = Set(cards.map(\.id))
        state.hands[player].removeAll { ids.contains($0.id) }; state.lastCards = Self.sort(cards)
        state.lastPattern = pattern; state.lastPlayer = player; state.passes = 0; state.playCounts[player] += 1
        if pattern.kind == .bomb || pattern.kind == .rocket { state.multiplier *= 2 }
        if player == 0 { selected = [] }
        lastPlayEvent = DoudizhuPlayEvent(player: player, pattern: pattern, cards: cards)
        event("\(Self.names[player])出\(pattern.kind.name)：\(cards.map(\.name).joined(separator: " "))")
        recordAction(player, kind: .play, title: pattern.announcement, cards: state.lastCards)
        if state.hands[player].isEmpty { finish(player) } else { state.currentPlayer = Self.nextPlayer(after: player) }
        save(); ArcadeStyle.feedback(); return true
    }
    func playSelected() { guard state.currentPlayer == 0 else { return }; _ = play(state.hands[0].filter { selected.contains($0.id) }) }
    @discardableResult func pass() -> Bool {
        guard state.phase == .playing, !paused, state.lastPattern != nil, state.lastPlayer != state.currentPlayer else { state.message = "本轮由你领出，不能不出。"; return false }
        let player = state.currentPlayer; state.passes += 1
        if player == 0 { selected = [] }
        event("\(Self.names[player])不出。")
        recordAction(player, kind: .pass, title: "不出")
        state.currentPlayer = Self.nextPlayer(after: player)
        if state.passes == 2 { state.lastPattern = nil; state.lastCards = []; state.lastPlayer = nil; state.passes = 0; state.message = "其他两家不出，本轮由\(Self.names[state.currentPlayer])领出。" }
        save(); return true
    }
    func hint() {
        guard state.currentPlayer == 0, state.phase == .playing, !paused else { return }
        if let cards = suggestedMove(player: 0) { selected = Set(cards.map(\.id)); state.message = "已选中建议牌型，点击「出牌」。" }
        else { selected = []; state.message = "没有能压过上家的牌，可以选择不出。" }
    }
    func suggestedMove(player: Int) -> [PlayingCard]? {
        if state.lastPattern?.kind == .rocket { return nil }
        let hand = state.hands[player], moves = DoudizhuRules.moves(in: hand, beating: state.lastPattern)
        if let finish = moves.first(where: { $0.count == hand.count }) { return finish }
        return moves.max { score($0, leading: state.lastPattern == nil) < score($1, leading: state.lastPattern == nil) }
    }
    private func score(_ cards: [PlayingCard], leading: Bool) -> Double {
        let pattern = DoudizhuRules.pattern(cards)!
        let bombPenalty = pattern.kind == .bomb || pattern.kind == .rocket ? 15.0 : 0
        return (leading ? Double(cards.count) * 3 : 0) - Double(pattern.rank) * 0.15 - bombPenalty
    }
    func playAI() {
        guard state.currentPlayer != 0, !paused, state.phase != .finished else { return }
        let player = state.currentPlayer
        if state.phase == .bidding {
            let hand = state.hands[player]
            let strength = hand.reduce(0) { $0 + ($1.rank >= 16 ? 5 : $1.rank == 15 ? 2 : $1.rank == 14 ? 1 : 0) }
                + Dictionary(grouping: hand, by: \.rank).values.filter { $0.count == 4 }.count * 4
            let desired = strength >= 13 ? 3 : strength >= 8 ? 2 : strength >= 5 ? 1 : 0
            bid(desired > state.highestBid ? desired : 0)
        } else if let cards = suggestedMove(player: player) {
            if let last = state.lastPlayer, last != state.landlord && player != state.landlord && cards.count != state.hands[player].count { pass() }
            else { play(cards) }
        } else { pass() }
    }
    func action(for player: Int) -> DoudizhuPlayerAction? {
        if let action = state.playerActions?.first(where: { $0.player == player }) { return action }
        if state.lastPlayer == player, let pattern = state.lastPattern {
            return DoudizhuPlayerAction(player: player, kind: .play, cards: state.lastCards, title: pattern.announcement, number: state.actionNumber)
        }
        if state.bids.indices.contains(player), state.bids[player] >= 0, state.phase == .bidding {
            let bid = state.bids[player]
            return DoudizhuPlayerAction(player: player, kind: .bid, cards: [], title: bid == 0 ? "不叫" : "叫 \(bid) 分", number: 0)
        }
        return nil
    }
    private func recordAction(_ player: Int, kind: DoudizhuActionKind, title: String, cards: [PlayingCard] = []) {
        var actions = state.playerActions ?? []
        actions.removeAll { $0.player == player }
        actions.append(DoudizhuPlayerAction(player: player, kind: kind, cards: cards, title: title, number: state.actionNumber))
        state.playerActions = actions
    }
    private func event(_ message: String) { state.message = message; state.log.insert(message, at: 0); if state.log.count > 30 { state.log.removeLast() }; state.actionNumber += 1 }
    private func finish(_ winner: Int) {
        let landlord = state.landlord!
        if winner == landlord && (0..<3).filter({ $0 != landlord }).allSatisfy({ state.playCounts[$0] == 0 }) { state.multiplier *= 2 }
        if winner != landlord && state.playCounts[landlord] == 1 { state.multiplier *= 2 }
        state.winner = winner; state.phase = .finished
        let humanWins = (winner == landlord) == (landlord == 0)
        state.roundPoints = state.highestBid * state.multiplier * (landlord == 0 ? 2 : 1) * (humanWins ? 1 : -1)
        points += state.roundPoints; defaults.set(points, forKey: "doudizhu.points")
        state.message = "\(winner == landlord ? "地主" : "农民")获胜！你本局\(state.roundPoints >= 0 ? "+" : "")\(state.roundPoints) 分。"
    }
}
