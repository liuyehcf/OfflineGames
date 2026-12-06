import Combine
import Foundation

enum TownKind: String, Codable, CaseIterable {
    case grass, bush, tree, hut, house, mansion, castle, floatingCastle, tripleCastle
    case bear, ninja, tombstone, church, cathedral, chest, largeChest, rock, mountain, crystal, bot
    var name: String {
        switch self {
        case .grass: "草地"; case .bush: "灌木"; case .tree: "大树"; case .hut: "小屋"; case .house: "房屋"
        case .mansion: "豪宅"; case .castle: "城堡"; case .floatingCastle: "浮空城堡"; case .tripleCastle: "三重城堡"
        case .bear: "熊"; case .ninja: "忍者熊"; case .tombstone: "墓碑"; case .church: "教堂"; case .cathedral: "大教堂"
        case .chest: "小宝箱"; case .largeChest: "大宝箱"; case .rock: "岩石"; case .mountain: "山峰"; case .crystal: "水晶"; case .bot: "帝国机器人"
        }
    }
    var points: Int {
        switch self {
        case .grass: 5; case .bush: 20; case .tree: 100; case .hut: 500; case .house: 1500; case .mansion: 5000
        case .castle: 20000; case .floatingCastle: 100000; case .tripleCastle: 500000
        case .church: 1000; case .cathedral: 5000; case .chest: 10000; case .largeChest: 50000
        case .rock: 10; case .mountain: 1000; default: 0
        }
    }
    var next: TownKind? {
        switch self {
        case .grass: .bush; case .bush: .tree; case .tree: .hut; case .hut: .house; case .house: .mansion
        case .mansion: .castle; case .castle: .floatingCastle; case .floatingCastle: .tripleCastle
        case .tombstone: .church; case .church: .cathedral; case .cathedral: .chest; case .chest: .largeChest
        case .rock: .mountain; case .mountain: .largeChest; default: nil
        }
    }
    var matchCount: Int { self == .floatingCastle ? 4 : 3 }
    var canBeSuper: Bool { [.bush, .tree, .hut, .house, .mansion, .castle].contains(self) }
    var isEnemy: Bool { self == .bear || self == .ninja }
    var isChest: Bool { self == .chest || self == .largeChest }
    var coinValue: Int { self == .chest ? 500 : self == .largeChest ? 1500 : 0 }
    var isMove: Bool { [.grass, .bush, .tree, .hut, .bear, .ninja, .crystal, .bot].contains(self) }
    var botMultiplier: Int { [.castle, .floatingCastle, .tripleCastle].contains(self) ? 4 : 1 }
    static let crystalCandidates: [TownKind] = [.grass, .bush, .tree, .rock, .tombstone, .hut, .church, .house, .cathedral, .mansion, .mountain, .castle, .chest, .floatingCastle]
}

struct TownBearPlacement: Codable, Equatable {
    let order: Int
    var cell: Int?
}

struct TownTile: Codable, Equatable {
    var kind: TownKind
    var id: Int
    var superObject = false
    // Travels with a bear and its grave; absent in pre-existing saves.
    var bearPlacement: TownBearPlacement?
    var value: Int { kind.points * (superObject ? 2 : 1) }
}

struct TownRandom: Codable, Equatable {
    var state: UInt64
    mutating func number(_ upper: Int) -> Int {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return Int((z ^ (z >> 31)) % UInt64(max(1, upper)))
    }
    mutating func piece() -> TownKind {
        let value = number(100)
        switch value {
        case 0..<61: return .grass
        case 61..<76: return .bush
        case 76..<78: return .tree
        case 78: return .hut
        case 79..<94: return .bear
        case 94: return .ninja
        case 95..<97: return .crystal
        default: return .bot
        }
    }
}

struct TownSnapshot: Codable {
    var board: [TownTile?]
    var current: TownKind
    var stored: TownKind?
    var reserve: [TownKind]
    var random: TownRandom
    var serial: Int
    var score: Int
    var coins: Int
    var turns: Int
    var stock: [String: Int]
    var finished: Bool
    var message: String
}
struct TownState: Codable {
    var position: TownSnapshot
    var history: [TownSnapshot] = []
}
struct TownMerge {
    var cells: [Int]
    var anchor: Int
    var result: TownTile
}
struct TownAnimalMove { var from: Int; var to: Int; var kind: TownKind }
struct TownEvent: Identifiable {
    let id = UUID()
    var merges: [TownMerge] = []
    var animals: [TownAnimalMove] = []
    var changed: [Int] = []
    var anchor: Int?
    var delta = 0
    var sound = "place"
}
struct TownPreview {
    var result: TownKind?
    var superObject = false
    var cells: Set<Int> = []
    var points = 0
    var text: String
}
struct TownShopItem: Identifiable {
    let kind: TownKind
    let price: Int
    let amount: Int
    var id: String { kind.rawValue }
    static let all = [TownShopItem(kind: .grass, price: 100, amount: 7), .init(kind: .bush, price: 200, amount: 7), .init(kind: .tree, price: 300, amount: 7), .init(kind: .crystal, price: 1500, amount: 4), .init(kind: .bot, price: 1000, amount: 4)]
}

enum TownRules {
    static func neighbors(_ index: Int) -> [Int] {
        guard (1..<36).contains(index) else { return [] }
        let row = index / 6, col = index % 6
        return [(row-1,col),(row+1,col),(row,col-1),(row,col+1)].compactMap { r,c in
            guard (0..<6).contains(r), (0..<6).contains(c), r * 6 + c != 0 else { return nil }
            return r * 6 + c
        }
    }
    // Diagonal traversal keeps simultaneous bear and grave events reproducible.
    static let traversal = (1..<36).sorted {
        let a = $0 / 6 + $0 % 6, b = $1 / 6 + $1 % 6
        return a == b ? $0 / 6 > $1 / 6 : a < b
    }
    static func cluster(_ index: Int, kind: TownKind, board: [TownTile?]) -> [Int] {
        guard board.indices.contains(index), board[index]?.kind == kind else { return [] }
        var seen: Set<Int> = [index], queue = [index]
        while let cell = queue.popLast() {
            for neighbor in neighbors(cell) where board[neighbor]?.kind == kind {
                if seen.insert(neighbor).inserted { queue.append(neighbor) }
            }
        }
        return seen.sorted()
    }
    @discardableResult static func collapse(_ board: inout [TownTile?], at index: Int, merges: inout [TownMerge]) -> Int {
        var points = 0
        while let tile = board[index], let next = tile.kind.next {
            let cells = cluster(index, kind: tile.kind, board: board)
            guard cells.count >= tile.kind.matchCount else { break }
            let result = TownTile(kind: next, id: tile.id, superObject: next.canBeSuper && cells.count >= 4)
            for cell in cells { board[cell] = nil }
            board[index] = result; points += result.value
            merges.append(TownMerge(cells: cells, anchor: index, result: result))
        }
        return points
    }
    static func mergeTrappedGraves(near killed: Set<Int>, board: inout [TownTile?], merges: inout [TownMerge]) -> Int {
        // Decide against the same board for every group. Clearing one group's
        // graves must not make an originally occupied home eligible for another.
        let before = board
        var visited: Set<Int> = [], groups: [(cells: [Int], latest: Int, order: Int)] = []
        for cell in killed.sorted() where !visited.contains(cell) {
            let cells = cluster(cell,kind:.tombstone,board:before)
            visited.formUnion(cells)
            guard cells.count >= TownKind.tombstone.matchCount,
                  let latest = cells.compactMap({ i in before[i]?.bearPlacement.map { (i,$0.order) } }).max(by: { $0.1 < $1.1 }) else { continue }
            groups.append((cells,latest.0,latest.1))
        }
        var anchors: [Int] = [], points = 0
        for g in groups.sorted(by: { $0.order > $1.order }) {
            guard let grave = before[g.latest] else { continue }
            var anchor = g.latest
            if let home = grave.bearPlacement?.cell, (1..<before.count).contains(home),
               !anchors.contains(home), before[home] == nil || g.cells.contains(home) { anchor = home }
            for i in g.cells { board[i] = nil }
            let church = TownTile(kind:.church,id:grave.id)
            board[anchor] = church; points += church.value; anchors.append(anchor)
            merges.append(.init(cells:g.cells,anchor:anchor,result:church))
        }
        for anchor in anchors where board[anchor]?.kind == .church {
            points += collapse(&board,at:anchor,merges:&merges)
        }
        return points
    }
    static func crystal(at index: Int, board: [TownTile?]) -> TownKind {
        var best = TownKind.rock, bestValue = -1
        for kind in TownKind.crystalCandidates {
            var trial = board, merges: [TownMerge] = []
            trial[index] = TownTile(kind: kind, id: -1)
            _ = collapse(&trial, at: index, merges: &merges)
            guard !merges.isEmpty, let final = trial[index] else { continue }
            if final.value >= bestValue { best = kind; bestValue = final.value }
        }
        return best
    }
}

final class TripleTownGame: ObservableObject {
    @Published var state: TownState
    @Published var highScore: Int
    @Published var event: TownEvent?
    @Published var paused = false
    var presentationEnabled = false
    private let defaults: UserDefaults
    var board: [TownTile?] { state.position.board }
    var current: TownKind { state.position.current }
    var emptyCount: Int { board.dropFirst().filter { $0 == nil }.count }
    var canAct: Bool { !paused && !state.position.finished && (!presentationEnabled || event == nil) }
    var canUndo: Bool { !state.history.isEmpty && (!presentationEnabled || event == nil) }
    init(defaults: UserDefaults = .standard, initialState: TownState? = nil) {
        self.defaults = defaults; highScore = defaults.integer(forKey: "tripleTown.best")
        if let initialState { state = initialState }
        else if let saved = LocalSave.read(TownState.self, key: "tripleTown.v1", defaults: defaults), saved.position.board.count == 36, saved.position.board[0] == nil, saved.position.current.isMove { state = saved }
        else { state = Self.make() }
    }
    static func make(seed: UInt64 = UInt64.random(in: 1...UInt64.max), coins: Int = 1000, populated: Bool = true) -> TownState {
        var position = TownSnapshot(board: Array(repeating: nil, count: 36), current: .grass, stored: nil, reserve: [], random: .init(state: seed), serial: 0, score: 0, coins: coins, turns: 0, stock: Dictionary(uniqueKeysWithValues: TownShopItem.all.map { ($0.id, $0.amount) }), finished: false, message: "三个相邻的草地，会长成一片灌木。")
        if populated {
            for kind in [TownKind.grass, .grass, .grass, .bush, .bush, .tree, .rock, .rock] {
                let empty = (1..<36).filter { position.board[$0] == nil }
                for _ in 0..<36 {
                    let index = empty[position.random.number(empty.count)]
                    position.serial += 1; position.board[index] = TownTile(kind: kind, id: position.serial)
                    if TownRules.cluster(index, kind: kind, board: position.board).count < 3 { break }
                    position.board[index] = nil
                }
            }
        }
        return TownState(position: position)
    }
    func newGame() { state = Self.make(coins: state.position.coins); event = nil; paused = false; save() }
    func save() { LocalSave.write(state, key: "tripleTown.v1", defaults: defaults); defaults.set(highScore, forKey: "tripleTown.best") }
    private func remember() { state.history.append(state.position); if state.history.count > 100 { state.history.removeFirst() } }
    private func tile(_ kind: TownKind) -> TownTile { state.position.serial += 1; return TownTile(kind: kind, id: state.position.serial) }
    private func grave(for bear: TownTile) -> TownTile {
        var grave = tile(.tombstone)
        grave.bearPlacement = bear.bearPlacement ?? .init(order:bear.id,cell:nil)
        return grave
    }
    private func advance() {
        if !state.position.reserve.isEmpty { state.position.current = state.position.reserve.removeFirst() }
        else { state.position.current = state.position.random.piece() }
    }
    func finishEvent(_ id: UUID? = nil) { if id == nil || event?.id == id { event = nil } }
    func store() {
        guard canAct else { return }
        remember()
        let previous = state.position.stored; state.position.stored = current
        if let previous { state.position.current = previous } else { advance() }
        state.position.message = "仓库里的物件不参与合成；点击仓库可以交换。"
        event = TownEvent(sound: "store"); save(); ArcadeStyle.feedback()
    }
    @discardableResult func buy(_ item: TownShopItem) -> Bool {
        guard canAct, state.position.coins >= item.price, (state.position.stock[item.id] ?? 0) > 0 else { return false }
        remember(); state.position.coins -= item.price; state.position.stock[item.id, default: 0] -= 1
        state.position.reserve.insert(current, at: 0); state.position.current = item.kind
        state.position.message = "已取出\(item.kind.name)，放置后会继续使用原来的物件。"; save(); return true
    }
    func undo() {
        guard canUndo, let previous = state.history.popLast() else { return }
        state.position = previous; event = nil; paused = false; save(); ArcadeStyle.feedback()
    }
    func preview(_ index: Int) -> TownPreview? {
        guard (1..<36).contains(index) else { return nil }
        if let target = board[index], target.kind.isChest { return TownPreview(cells: [index], text: "打开\(target.kind.name) · +\(target.kind.coinValue) 金币") }
        if current == .bot {
            guard let target = board[index] else { return nil }
            let result: TownKind? = target.kind.isEnemy ? .tombstone : target.kind == .mountain ? .chest : nil
            var trial = board, merges: [TownMerge] = []
            trial[index] = result.map { TownTile(kind: $0, id: target.id) }
            if result != nil { _ = TownRules.collapse(&trial, at: index, merges: &merges) }
            let cells = Set(merges.flatMap(\.cells) + [index])
            return TownPreview(result: trial[index]?.kind, superObject: trial[index]?.superObject ?? false, cells: cells, text: target.kind.isEnemy ? "击败\(target.kind.name)，留下墓碑" : target.kind == .mountain ? "开山 · 得到小宝箱" : "拆除\(target.kind.name) · −\(target.value * target.kind.botMultiplier) 分")
        }
        guard board[index] == nil else { return nil }
        let kind = current == .crystal ? TownRules.crystal(at: index, board: board) : current
        var trial = board, merges: [TownMerge] = []
        trial[index] = TownTile(kind: kind, id: -1)
        let points = kind.points + TownRules.collapse(&trial, at: index, merges: &merges)
        return TownPreview(result: trial[index]?.kind, superObject: trial[index]?.superObject ?? false, cells: Set(merges.flatMap(\.cells) + [index]), points: points, text: merges.isEmpty ? current == .crystal ? "没有可合成的组合，水晶会变成岩石" : "放置\(kind.name)" : "\(trial[index]!.superObject ? "超级" : "")\(trial[index]!.kind.name) · +\(points) 分")
    }
    @discardableResult func play(_ index: Int) -> Bool {
        guard canAct, (1..<36).contains(index) else { return false }
        if let chest = board[index], chest.kind.isChest {
            remember(); state.position.coins += chest.kind.coinValue; state.position.board[index] = nil
            state.position.message = "打开\(chest.kind.name)，获得 \(chest.kind.coinValue) 金币！"
            event = TownEvent(changed: [index], anchor: index, sound: "coin"); save(); return true
        }
        guard current == .bot ? board[index] != nil : board[index] == nil else { return false }
        remember(); let beforeScore = state.position.score
        var effect = TownEvent(anchor: index)
        // Only a committed placement invalidates a home, not bear movement,
        // hovering, or opening a chest. Undo restores this with the board.
        for i in board.indices where board[i]?.bearPlacement?.cell == index {
            state.position.board[i]?.bearPlacement?.cell = nil
        }
        if current == .bot, let target = board[index] {
            if target.kind.isEnemy { state.position.board[index] = grave(for:target); effect.sound = "bear" }
            else if target.kind == .mountain { state.position.board[index] = tile(.chest); effect.sound = "coin" }
            else { state.position.score -= target.value * target.kind.botMultiplier; state.position.board[index] = nil; effect.sound = "bot" }
        } else {
            let kind = current == .crystal ? TownRules.crystal(at: index, board: board) : current
            var placed = tile(kind)
            if kind.isEnemy { placed.bearPlacement = .init(order:placed.id,cell:index) }
            state.position.board[index] = placed; state.position.score += kind.points
            effect.sound = current == .crystal ? "merge" : kind.isEnemy ? "bear" : "place"
        }
        state.position.turns += 1
        state.position.score += TownRules.collapse(&state.position.board, at: index, merges: &effect.merges)
        resolveBears(effect: &effect)
        moveBears(effect: &effect)
        advance()
        effect.changed = Array(Set(effect.changed + effect.merges.flatMap(\.cells) + effect.merges.map(\.anchor) + [index])).sorted()
        effect.anchor = effect.merges.last?.anchor ?? index
        effect.delta = state.position.score - beforeScore
        if !effect.merges.isEmpty { effect.sound = "merge"; state.position.message = "合成\(effect.merges.last!.result.superObject ? "超级" : "")\(effect.merges.last!.result.kind.name) · \(effect.delta >= 0 ? "+" : "")\(effect.delta) 分" }
        else { state.position.message = effect.sound == "bear" ? "熊每回合移动。把一群熊围住，就能留下墓碑。" : "下一步，放置\(current.name)。" }
        if emptyCount == 0 {
            state.position.finished = true
            let bonus = max(0, state.position.score / 1000) + state.position.turns / 10 + board.compactMap { $0 }.reduce(0) { sum, tile in
                sum + (tile.kind == .mansion ? 100 : tile.kind == .castle ? 500 : tile.kind == .floatingCastle ? 1000 : tile.kind == .tripleCastle ? 5000 : 0)
            }
            state.position.coins += bonus; state.position.message = "小镇满了！本局获得 \(bonus) 金币，可以撤销最后一步再试试。"
        }
        highScore = max(highScore, state.position.score); event = effect; save(); ArcadeStyle.feedback(effect.merges.isEmpty ? .light : .medium); return true
    }
    private func resolveBears(effect: inout TownEvent) {
        var killed = Set<Int>()
        if emptyCount == 0 { for index in 1..<36 where board[index]?.kind == .ninja { killed.insert(index) } }
        var visited = Set<Int>()
        for index in TownRules.traversal where board[index]?.kind == .bear && !visited.contains(index) {
            let group = TownRules.cluster(index, kind: .bear, board: board); visited.formUnion(group)
            let canEscape = group.contains { cell in TownRules.neighbors(cell).contains { board[$0] == nil || board[$0]?.kind == .ninja && !killed.contains($0) } }
            if !canEscape { killed.formUnion(group) }
        }
        guard !killed.isEmpty else { return }
        for index in killed.sorted() {
            if let bear = board[index] { state.position.board[index] = grave(for:bear) }
        }
        effect.changed += killed.sorted(); effect.sound = "bear"
        state.position.score += TownRules.mergeTrappedGraves(near:killed,board:&state.position.board,merges:&effect.merges)
    }
    private func moveBears(effect: inout TownEvent) {
        for kind in [TownKind.ninja, .bear] {
            let ids = TownRules.traversal.compactMap { board[$0]?.kind == kind ? board[$0]?.id : nil }
            for id in ids {
                guard let from = (1..<36).first(where: { board[$0]?.id == id }) else { continue }
                let options = kind == .ninja ? (1..<36).filter { board[$0] == nil } : TownRules.neighbors(from).filter { board[$0] == nil }
                guard !options.isEmpty else { continue }
                let to = options[state.position.random.number(options.count)]
                state.position.board[to] = board[from]; state.position.board[from] = nil
                effect.animals.append(.init(from: from, to: to, kind: kind))
            }
        }
    }
}
