import Combine
import Foundation

struct BlockPoint: Hashable, Codable {
    var x: Int
    var y: Int
}

enum Polyomino: Int, CaseIterable, Codable {
    case i = 1, o, t, s, z, j, l
    case f5, i5, l5, p5, n5, t5, u5, v5, w5, x5, y5, z5
    case f5Mirror, l5Mirror, p5Mirror, n5Mirror, y5Mirror, z5Mirror
    static var classic: [Polyomino] { [.i, .o, .t, .s, .z, .j, .l] }
    var isPentomino: Bool { rawValue > 7 }
    var size: Int { self == .i5 ? 5 : self == .i || [.l5, .n5, .y5, .l5Mirror, .n5Mirror, .y5Mirror].contains(self) ? 4 : 3 }


    func cells(rotation: Int) -> [BlockPoint] {
        if isPentomino {
            var points = pentominoCells
            for _ in 0..<((rotation % 4 + 4) % 4) { points = points.map { .init(x: size - 1 - $0.y, y: $0.x) } }
            return points
        }
        let base: [BlockPoint]
        switch self {
        case .i: base = [.init(x: 0, y: 1), .init(x: 1, y: 1), .init(x: 2, y: 1), .init(x: 3, y: 1)]
        case .o: return [.init(x: 1, y: 0), .init(x: 2, y: 0), .init(x: 1, y: 1), .init(x: 2, y: 1)]
        case .t: base = [.init(x: 1, y: 0), .init(x: 0, y: 1), .init(x: 1, y: 1), .init(x: 2, y: 1)]
        case .s: base = [.init(x: 1, y: 0), .init(x: 2, y: 0), .init(x: 0, y: 1), .init(x: 1, y: 1)]
        case .z: base = [.init(x: 0, y: 0), .init(x: 1, y: 0), .init(x: 1, y: 1), .init(x: 2, y: 1)]
        case .j: base = [.init(x: 0, y: 0), .init(x: 0, y: 1), .init(x: 1, y: 1), .init(x: 2, y: 1)]
        case .l: base = [.init(x: 2, y: 0), .init(x: 0, y: 1), .init(x: 1, y: 1), .init(x: 2, y: 1)]
        default: return []
        }
        var result = base
        for _ in 0..<((rotation % 4 + 4) % 4) { result = result.map { .init(x: (self == .i ? 3 : 2) - $0.y, y: $0.x) } }
        return result
    }

    private var pentominoCells: [BlockPoint] {
        let coordinates: [(Int, Int)]
        switch self {
        case .f5, .f5Mirror: coordinates = [(1,0),(2,0),(0,1),(1,1),(1,2)]
        case .i5: coordinates = [(0,2),(1,2),(2,2),(3,2),(4,2)]
        case .l5, .l5Mirror: coordinates = [(0,0),(0,1),(0,2),(0,3),(1,3)]
        case .p5, .p5Mirror: coordinates = [(0,0),(1,0),(0,1),(1,1),(0,2)]
        case .n5, .n5Mirror: coordinates = [(0,0),(0,1),(1,1),(1,2),(1,3)]
        case .t5: coordinates = [(0,0),(1,0),(2,0),(1,1),(1,2)]
        case .u5: coordinates = [(0,0),(2,0),(0,1),(1,1),(2,1)]
        case .v5: coordinates = [(0,0),(0,1),(0,2),(1,2),(2,2)]
        case .w5: coordinates = [(0,0),(0,1),(1,1),(1,2),(2,2)]
        case .x5: coordinates = [(1,0),(0,1),(1,1),(2,1),(1,2)]
        case .y5, .y5Mirror: coordinates = [(1,0),(0,1),(1,1),(1,2),(1,3)]
        case .z5, .z5Mirror: coordinates = [(0,0),(1,0),(1,1),(1,2),(2,2)]
        default: return []
        }
        let mirrored: Set<Polyomino> = [.f5Mirror, .l5Mirror, .p5Mirror, .n5Mirror, .y5Mirror, .z5Mirror]
        return coordinates.map { .init(x: mirrored.contains(self) ? size - 1 - $0.0 : $0.0, y: $0.1) }
    }

}

struct FallingPiece: Codable {
    var kind: Polyomino
    var rotation = 0
    var x = 3
    var y = -1
    var cells: [BlockPoint] { kind.cells(rotation: rotation).map { .init(x: x + $0.x, y: y + $0.y) } }
}

enum TetrisMode: String, Codable, CaseIterable {
    case classic, expanded
    var width: Int { self == .classic ? 10 : 12 }
    var height: Int { self == .classic ? 20 : 16 }
    var title: String { self == .classic ? "经典玩法" : "视频玩法" }
    var shapes: [Polyomino] { self == .classic ? Polyomino.classic : Polyomino.allCases }
}
struct TetrisClearPresentation {
    var board: [Int]
    var rows: [Int]
    var kind: Polyomino
    var elapsed = 0.0
    static let duration = 0.28
}
struct TetrisState: Codable {
    // Missing mode in an old save means the original 10x20 game.
    var variant: TetrisMode?
    var mode: TetrisMode { variant ?? .classic }
    var width: Int { mode.width }
    var height: Int { mode.height }
    var board: [Int]
    init(mode: TetrisMode = .expanded) {
        variant = mode; board = Array(repeating: 0, count: mode.width * mode.height)
    }
    var current = FallingPiece(kind: .t)
    var queue: [Polyomino] = []
    var held: Polyomino?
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
    @Published var clearPresentation: TetrisClearPresentation?
    var presentationEnabled = false
    var acceptsInput: Bool { !paused && !state.gameOver && clearPresentation == nil }
    private let defaults: UserDefaults
    private var gravityElapsed = 0.0
    private var lockElapsed = 0.0
    private var lockResets = 0
    var interval: Double { max(0.06, 0.8 * pow(0.8, Double(state.level - 1))) }

    init(defaults: UserDefaults = .standard, initialState: TetrisState? = nil) {
        self.defaults = defaults
        highScore = defaults.integer(forKey: "tetris.best")
        if let initialState { state = initialState }
        else if let saved = LocalSave.read(TetrisState.self, key: "tetris.v1", defaults: defaults), saved.board.count == saved.width * saved.height, !saved.queue.isEmpty {
            state = saved
        } else {
            state = TetrisState()
            refillQueue(); spawn()
        }
    }

    func newGame(_ mode: TetrisMode? = nil) {
        state = TetrisState(mode: mode ?? state.mode); clearPresentation = nil; gravityElapsed = 0; lockElapsed = 0; lockResets = 0
        refillQueue(); spawn(); paused = false; save()
    }

    func pause() { paused = true; clearPresentation = nil; save() }
    func resume() { if !state.gameOver { paused = false; gravityElapsed = 0; lockElapsed = 0 } }
    func save() { LocalSave.write(state, key: "tetris.v1", defaults: defaults) }

    func isValid(_ piece: FallingPiece) -> Bool {
        piece.cells.allSatisfy { point in
            point.x >= 0 && point.x < state.width && point.y < state.height && point.y >= -5 && (point.y < 0 || state.board[point.y * state.width + point.x] == 0)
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
        guard acceptsInput else { return false }
        var piece = state.current; piece.x += direction
        guard isValid(piece) else { return false }
        resetLockIfGrounded(); state.current = piece; ArcadeStyle.feedback(); return true
    }

    func rotate() {
        guard acceptsInput else { return }
        var piece = state.current; piece.rotation = (piece.rotation + 1) % 4
        // Small wall/floor kicks keep rotation usable alongside the board edges.
        for offset in [(0, 0), (-1, 0), (1, 0), (-2, 0), (2, 0), (0, -1), (-1, -1), (1, -1), (0, -2)] {
            var candidate = piece; candidate.x += offset.0; candidate.y += offset.1
            if isValid(candidate) { resetLockIfGrounded(); state.current = candidate; ArcadeStyle.feedback(); return }
        }
    }

    func softDrop() {
        guard acceptsInput else { return }
        var piece = state.current; piece.y += 1
        if isValid(piece) { state.current = piece; state.score += 1; gravityElapsed = 0; updateBest() }
    }

    func hardDrop() {
        guard acceptsInput else { return }
        let landing = ghost
        state.score += max(0, landing.y - state.current.y) * 2
        state.current = landing; lock(); ArcadeStyle.feedback(.medium)
    }

    func hold() {
        guard acceptsInput, !state.usedHold else { return }
        let old = state.current.kind
        if let held = state.held { state.current = makePiece(held) }
        else { spawn() }
        state.held = old; state.usedHold = true
        gravityElapsed = 0; lockElapsed = 0; lockResets = 0
        if !isValid(state.current) { state.gameOver = true }
        save(); ArcadeStyle.feedback()
    }

    func tick(_ delta: Double) {
        guard !paused, !state.gameOver else { return }
        let delta = max(0, min(delta, 0.2))
        if clearPresentation != nil {
            clearPresentation!.elapsed += delta
            if clearPresentation!.elapsed >= TetrisClearPresentation.duration { clearPresentation = nil }
            return
        }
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

    private func resetLockIfGrounded() {
        var below = state.current; below.y += 1
        guard !isValid(below), lockResets < 15 else { return }
        lockElapsed = 0; lockResets += 1
    }

    private func refillQueue() {
        if state.queue.count < state.mode.shapes.count { state.queue.append(contentsOf: state.mode.shapes.shuffled()) }
    }

    private func makePiece(_ kind: Polyomino) -> FallingPiece {
        FallingPiece(kind: kind, x: (state.width - kind.size) / 2, y: -max(1, kind.cells(rotation: 0).map(\.y).min() ?? 0))
    }

    private func spawn() {
        refillQueue(); state.current = makePiece(state.queue.removeFirst()); refillQueue()
        state.usedHold = false; gravityElapsed = 0; lockElapsed = 0; lockResets = 0
        if !isValid(state.current) { state.gameOver = true }
    }

    func lock() {
        guard !state.gameOver, clearPresentation == nil else { return }
        guard state.current.cells.allSatisfy({ $0.y >= 0 }), isValid(state.current) else {
            state.gameOver = true; updateBest(); save(); return
        }
        for point in state.current.cells { state.board[point.y * state.width + point.x] = state.current.kind.rawValue }
        let before = state.board
        var remaining: [Int] = [], rows: [Int] = []
        for row in 0..<state.height {
            let cells = Array(state.board[(row * state.width)..<((row + 1) * state.width)])
            if cells.allSatisfy({ $0 != 0 }) { rows.append(row) } else { remaining.append(contentsOf: cells) }
        }
        state.board = Array(repeating: 0, count: rows.count * state.width) + remaining
        state.score += state.mode == .expanded ? rows.count * 100 : [0, 100, 300, 500, 800][min(rows.count, 4)] * state.level
        state.lines += rows.count
        if presentationEnabled, !rows.isEmpty {
            clearPresentation = TetrisClearPresentation(board: before, rows: rows, kind: state.current.kind)
        }
        updateBest(); spawn(); save()
    }

    private func updateBest() {
        if state.score > highScore { highScore = state.score; defaults.set(highScore, forKey: "tetris.best") }
    }
}
