import Combine
import Foundation

struct BlockPoint: Hashable, Codable {
    var x: Int
    var y: Int
}

enum Tetromino: Int, CaseIterable, Codable {
    case i = 1, o, t, s, z, j, l

    func cells(rotation: Int) -> [BlockPoint] {
        let base: [BlockPoint]
        switch self {
        case .i: base = [.init(x: 0, y: 1), .init(x: 1, y: 1), .init(x: 2, y: 1), .init(x: 3, y: 1)]
        case .o: return [.init(x: 1, y: 0), .init(x: 2, y: 0), .init(x: 1, y: 1), .init(x: 2, y: 1)]
        case .t: base = [.init(x: 1, y: 0), .init(x: 0, y: 1), .init(x: 1, y: 1), .init(x: 2, y: 1)]
        case .s: base = [.init(x: 1, y: 0), .init(x: 2, y: 0), .init(x: 0, y: 1), .init(x: 1, y: 1)]
        case .z: base = [.init(x: 0, y: 0), .init(x: 1, y: 0), .init(x: 1, y: 1), .init(x: 2, y: 1)]
        case .j: base = [.init(x: 0, y: 0), .init(x: 0, y: 1), .init(x: 1, y: 1), .init(x: 2, y: 1)]
        case .l: base = [.init(x: 2, y: 0), .init(x: 0, y: 1), .init(x: 1, y: 1), .init(x: 2, y: 1)]
        }
        var result = base
        for _ in 0..<(rotation % 4) { result = result.map { .init(x: (self == .i ? 3 : 2) - $0.y, y: $0.x) } }
        return result
    }
}

struct FallingPiece: Codable {
    var kind: Tetromino
    var rotation = 0
    var x = 3
    var y = -1
    var cells: [BlockPoint] { kind.cells(rotation: rotation).map { .init(x: x + $0.x, y: y + $0.y) } }
}

struct TetrisState: Codable {
    var board = Array(repeating: 0, count: 200)
    var current = FallingPiece(kind: .t)
    var queue: [Tetromino] = []
    var held: Tetromino?
    var usedHold = false
    var score = 0
    var lines = 0
    var gameOver = false
    var level: Int { lines / 10 + 1 }
}

final class TetrisGame: ObservableObject {
    @Published var state: TetrisState
    @Published var paused = true
    @Published var highScore: Int
    private let defaults: UserDefaults
    private var gravityElapsed = 0.0
    private var lockElapsed = 0.0
    private var lockResets = 0
    var interval: Double { max(0.06, 0.8 * pow(0.8, Double(state.level - 1))) }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        highScore = defaults.integer(forKey: "tetris.best")
        if let saved = LocalSave.read(TetrisState.self, key: "tetris.v1", defaults: defaults), saved.board.count == 200, !saved.queue.isEmpty {
            state = saved
        } else {
            state = TetrisState()
            refillQueue(); spawn()
        }
    }

    func newGame() {
        state = TetrisState(); gravityElapsed = 0; lockElapsed = 0; lockResets = 0
        refillQueue(); spawn(); paused = false; save()
    }

    func pause() { paused = true; save() }
    func resume() { if !state.gameOver { paused = false; gravityElapsed = 0; lockElapsed = 0 } }
    func save() { LocalSave.write(state, key: "tetris.v1", defaults: defaults) }

    func isValid(_ piece: FallingPiece) -> Bool {
        piece.cells.allSatisfy { point in
            point.x >= 0 && point.x < 10 && point.y < 20 && point.y >= -4 && (point.y < 0 || state.board[point.y * 10 + point.x] == 0)
        }
    }

    var ghost: FallingPiece {
        var piece = state.current
        while true {
            var next = piece; next.y += 1
            if !isValid(next) { return piece }
            piece = next
        }
    }

    @discardableResult func move(_ direction: Int) -> Bool {
        guard !paused, !state.gameOver else { return false }
        var piece = state.current; piece.x += direction
        guard isValid(piece) else { return false }
        state.current = piece; resetLock(); ArcadeStyle.feedback(); return true
    }

    func rotate() {
        guard !paused, !state.gameOver else { return }
        var piece = state.current; piece.rotation = (piece.rotation + 1) % 4
        // Small wall/floor kicks keep rotation usable alongside the board edges.
        for offset in [(0, 0), (-1, 0), (1, 0), (-2, 0), (2, 0), (0, -1), (-1, -1), (1, -1), (0, -2)] {
            var candidate = piece; candidate.x += offset.0; candidate.y += offset.1
            if isValid(candidate) { state.current = candidate; resetLock(); ArcadeStyle.feedback(); return }
        }
    }

    func softDrop() {
        guard !paused, !state.gameOver else { return }
        var piece = state.current; piece.y += 1
        if isValid(piece) { state.current = piece; state.score += 1; gravityElapsed = 0; updateBest() }
    }

    func hardDrop() {
        guard !paused, !state.gameOver else { return }
        let landing = ghost
        state.score += max(0, landing.y - state.current.y) * 2
        state.current = landing; lock(); ArcadeStyle.feedback(.medium)
    }

    func hold() {
        guard !paused, !state.gameOver, !state.usedHold else { return }
        let old = state.current.kind
        if let held = state.held { state.current = FallingPiece(kind: held) }
        else { spawn() }
        state.held = old; state.usedHold = true
        gravityElapsed = 0; lockElapsed = 0; lockResets = 0
        if !isValid(state.current) { state.gameOver = true }
        save(); ArcadeStyle.feedback()
    }

    func tick(_ delta: Double) {
        guard !paused, !state.gameOver else { return }
        let delta = min(delta, 0.2)
        gravityElapsed += delta
        while gravityElapsed >= interval {
            gravityElapsed -= interval
            var next = state.current; next.y += 1
            if isValid(next) { state.current = next }
        }
        var below = state.current; below.y += 1
        if isValid(below) { lockElapsed = 0 }
        else { lockElapsed += delta; if lockElapsed >= 0.45 { lock() } }
    }

    private func resetLock() {
        if lockResets < 15 { lockElapsed = 0; lockResets += 1 }
    }

    private func refillQueue() {
        if state.queue.count < 7 { state.queue.append(contentsOf: Tetromino.allCases.shuffled()) }
    }

    private func spawn() {
        refillQueue(); state.current = FallingPiece(kind: state.queue.removeFirst()); refillQueue()
        state.usedHold = false; gravityElapsed = 0; lockElapsed = 0; lockResets = 0
        if !isValid(state.current) { state.gameOver = true }
    }

    func lock() {
        guard !state.gameOver else { return }
        guard state.current.cells.allSatisfy({ $0.y >= 0 }), isValid(state.current) else {
            state.gameOver = true; updateBest(); save(); return
        }
        for point in state.current.cells { state.board[point.y * 10 + point.x] = state.current.kind.rawValue }
        var remaining: [Int] = [], cleared = 0
        for row in 0..<20 {
            let cells = Array(state.board[(row * 10)..<(row * 10 + 10)])
            if cells.allSatisfy({ $0 != 0 }) { cleared += 1 } else { remaining.append(contentsOf: cells) }
        }
        state.board = Array(repeating: 0, count: cleared * 10) + remaining
        state.score += [0, 100, 300, 500, 800][min(cleared, 4)] * state.level
        state.lines += cleared
        updateBest(); spawn(); save()
    }

    private func updateBest() {
        if state.score > highScore { highScore = state.score; defaults.set(highScore, forKey: "tetris.best") }
    }
}
