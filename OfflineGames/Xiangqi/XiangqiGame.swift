import Combine
import Foundation

struct EndgamePuzzle: Identifiable, Decodable {
    let id: String
    let name: String
    let source: String
    let sourceURL: String
    let fen: String
    let solution: [String]
    let group: String

    enum CodingKeys: String, CodingKey { case id, name, source, sourceURL = "source_url", fen, solution, group }
    static let book: [Self] = {
        guard let url = Bundle.main.url(forResource: "endgame-book", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Self].self, from: data)) ?? []
    }()
}

struct XiangqiMove: Equatable {
    let from: Int
    let to: Int
    init(_ from: Int, _ to: Int) { self.from = from; self.to = to }
    init?(_ iccs: String) {
        let bytes = Array(iccs.utf8)
        guard bytes.count == 4 else { return nil }
        func square(_ i: Int) -> Int? {
            guard (97...105).contains(bytes[i]), (48...57).contains(bytes[i+1]) else { return nil }
            return (9 - Int(bytes[i+1]-48))*9 + Int(bytes[i]-97)
        }
        guard let from = square(0), let to = square(2) else { return nil }
        self.init(from, to)
    }
}

struct XiangqiBoard: Equatable {
    // FEN order: rank 9 (black's back rank) first, file a on the left.
    private(set) var cells: [Character]
    private(set) var redTurn: Bool
    init?(fen: String) {
        let fields = fen.split(separator: " "), ranks = fields.first?.split(separator: "/") ?? []
        guard ranks.count == 10, fields.count >= 2, ["w","r","b"].contains(fields[1]) else { return nil }
        var cells: [Character] = []
        for rank in ranks {
            let start = cells.count
            for char in rank {
                if let n = char.wholeNumberValue, (1...9).contains(n) { cells += Array(repeating: ".", count: n) }
                else if "rnbakcpRNBAKCP".contains(char) { cells.append(char) }
                else { return nil }
            }
            guard cells.count-start == 9 else { return nil }
        }
        guard cells.filter({ $0 == "k" }).count == 1, cells.filter({ $0 == "K" }).count == 1 else { return nil }
        self.cells = cells; redTurn = fields[1] != "b"
    }

    static func glyph(_ piece: Character) -> String {
        switch piece { case "K": "帅"; case "k": "将"; case "A": "仕"; case "a": "士"; case "B": "相"; case "b": "象"; case "N", "n": "马"; case "R", "r": "车"; case "C", "c": "炮"; case "P": "兵"; case "p": "卒"; default: "" }
    }
    func notation(_ move: XiangqiMove) -> String {
        let p = cells[move.from], red = p.isUppercase
        func digit(_ n: Int) -> String { red ? String(Array("一二三四五六七八九")[n-1]) : String(n) }
        func file(_ i: Int) -> Int { red ? 9-i%9 : 1+i%9 }
        let dy = move.to/9-move.from/9
        let prefix: String
        let peers = cells.indices.filter { $0%9 == move.from%9 && cells[$0] == p }.sorted { red ? $0 < $1 : $0 > $1 }
        if peers.count == 1 { prefix = Self.glyph(p)+digit(file(move.from)) }
        else {
            let i = peers.firstIndex(of: move.from)!
            prefix = (i == 0 ? "前" : i == peers.count-1 ? "后" : peers.count == 3 ? "中" : digit(i+1))+Self.glyph(p)
        }
        let verb = dy == 0 ? "平" : (red ? dy < 0 : dy > 0) ? "进" : "退"
        return prefix+verb+digit(move.from%9 == move.to%9 ? abs(dy) : file(move.to))
    }
    private func attacks(_ from: Int, _ to: Int) -> Bool {
        let p = cells[from], red = p.isUppercase, x = from%9, y = from/9, tx = to%9, ty = to/9
        let dx = tx-x, dy = ty-y, ax = abs(dx), ay = abs(dy)
        guard from != to, p != "." else { return false }
        let palace = (3...5).contains(tx) && (red ? (7...9) : (0...2)).contains(ty)
        switch p.lowercased() {
        case "k" where dx != 0 || cells[to].lowercased() != "k": return palace && ax+ay == 1
        case "a": return palace && ax == 1 && ay == 1
        case "b": return ax == 2 && ay == 2 && (red ? ty >= 5 : ty <= 4) && cells[(y+dy/2)*9+x+dx/2] == "."
        case "n": return ax*ay == 2 && cells[(y+dy/2)*9+x+dx/2] == "."
        case "p": return (dx == 0 && dy == (red ? -1 : 1)) || (dy == 0 && ax == 1 && (red ? y <= 4 : y >= 5))
        default:
            guard dx == 0 || dy == 0 else { return false }
            let step = dx.signum()+9*dy.signum()
            var blockers = 0, i = from+step
            while i != to { if cells[i] != "." { blockers += 1 }; i += step }
            return blockers == (p.lowercased() == "c" && cells[to] != "." ? 1 : 0)
        }
    }
    func isChecked(red: Bool) -> Bool {
        guard let king = cells.firstIndex(of: red ? "K" : "k") else { return true }
        return cells.indices.contains { cells[$0] != "." && cells[$0].isUppercase != red && attacks($0, king) }
    }
    func applying(_ move: XiangqiMove) -> Self? {
        guard cells.indices.contains(move.from), cells.indices.contains(move.to) else { return nil }
        let p = cells[move.from], target = cells[move.to]
        guard p != ".", p.isUppercase == redTurn, target == "." || target.isUppercase != redTurn,
              target.lowercased() != "k", attacks(move.from,move.to) else { return nil }
        var next = self
        next.cells[move.to] = p; next.cells[move.from] = "."; next.redTurn.toggle()
        return next.isChecked(red: redTurn) ? nil : next
    }
    var hasMove: Bool {
        cells.indices.contains { from in cells[from] != "." && cells[from].isUppercase == redTurn && cells.indices.contains { applying(.init(from,$0)) != nil } }
    }
}

private struct EndgameProgress: Codable {
    var current: String
    var played: [String: [String]] = [:]
    var solved: Set<String> = []
}

final class XiangqiGame: ObservableObject {
    let puzzles: [EndgamePuzzle]
    private let defaults: UserDefaults
    @Published private var progress: EndgameProgress
    @Published private(set) var board: XiangqiBoard?
    @Published private(set) var selected: Int?
    @Published private(set) var hintMove: XiangqiMove?
    @Published private(set) var lastMove: XiangqiMove?
    @Published private(set) var message = "红方先行。点选棋子，再点落点。"
    @Published private(set) var finished = false
    var puzzle: EndgamePuzzle? { puzzles.first { $0.id == progress.current } }
    var ply: Int { progress.played[progress.current]?.count ?? 0 }
    func solved(_ id: String) -> Bool { progress.solved.contains(id) }
    init(defaults: UserDefaults = .standard, puzzles: [EndgamePuzzle] = EndgamePuzzle.book) {
        self.defaults = defaults; self.puzzles = puzzles
        progress = LocalSave.read(EndgameProgress.self,key:"xiangqi.endgames.v1",defaults:defaults) ?? .init(current:puzzles.first?.id ?? "")
        if puzzle == nil { progress.current = puzzles.first?.id ?? "" }; restore()
    }
    private func restore() {
        selected = nil; hintMove = nil; lastMove = nil; finished = false
        guard let p = puzzle, var position = XiangqiBoard(fen:p.fen) else { board = nil; return }
        var valid: [String] = []
        for token in progress.played[p.id] ?? [] {
            guard let m = XiangqiMove(token), let next = position.applying(m) else { break }
            valid.append(token); position = next; lastMove = m
        }
        progress.played[p.id] = valid; board = position; finished = !position.hasMove
        message = finished ? "此局已解。可复盘或选择下一局。" : "红方走棋 · 按谱解局"
    }
    func choose(_ id: String) { guard puzzles.contains(where:{ $0.id == id }) else { return }; progress.current = id; restore(); save() }
    func restart() { progress.played[progress.current] = []; restore(); save() }
    func undo() {
        guard ply > 0, let board else { return }
        progress.played[progress.current]?.removeLast(min(ply, board.redTurn ? 2 : 1)); restore(); save()
    }
    func hint() {
        guard !finished, let p = puzzle, p.solution.indices.contains(ply), let m = XiangqiMove(p.solution[ply]), let board else { return }
        hintMove = m; selected = m.from; message = "提示：\(board.notation(m))"
    }
    func tap(_ square: Int) {
        guard !finished, let board, board.cells.indices.contains(square), board.redTurn, let p = puzzle else { return }
        if board.cells[square].isUppercase { selected = selected == square ? nil : square; hintMove = nil; return }
        guard let from = selected else { return }
        let m = XiangqiMove(from,square)
        guard let next = board.applying(m) else { message = "此步不合法，不能送将或让将帅照面。"; return }
        let mate = !next.hasMove
        guard p.solution.indices.contains(ply), m == XiangqiMove(p.solution[ply]) || mate else {
            message = "这是合法着法，但不是本谱主线。可重选或查看提示。"; return
        }
        let files = Array("abcdefghi")
        func code(_ s: Int) -> String { "\(files[s%9])\(9-s/9)" }
        progress.played[p.id,default:[]].append(code(from)+code(square)); self.board = next; lastMove = m
        selected = nil; hintMove = nil
        if mate { finished = true; progress.solved.insert(p.id); message = next.isChecked(red:false) ? "将死！此局已解。" : "困毙！此局已解。" }
        else if p.solution.indices.contains(ply), let reply = XiangqiMove(p.solution[ply]), let after = next.applying(reply) {
            let token = p.solution[ply]
            progress.played[p.id,default:[]].append(token); self.board = after; lastMove = reply
            message = "红：\(board.notation(m))　黑：\(next.notation(reply))"
        }
        save(); ArcadeStyle.feedback()
    }
    func save() { LocalSave.write(progress,key:"xiangqi.endgames.v1",defaults:defaults) }
}
