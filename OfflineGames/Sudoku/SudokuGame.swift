import Combine
import Foundation

enum SudokuDifficulty: String, CaseIterable, Codable, Sendable {
    case easy = "轻松", medium = "适中", hard = "困难"
    var clues: Int { switch self { case .easy: 43; case .medium: 34; case .hard: 28 } }
}

struct SudokuPuzzle: Sendable {
    var givens: [Int]
    var solution: [Int]
}

enum SudokuGenerator {
    static func make(_ difficulty: SudokuDifficulty) -> SudokuPuzzle {
        let digits = Array(1...9).shuffled()
        let rows = (0..<3).shuffled().flatMap { band in (0..<3).shuffled().map { band * 3 + $0 } }
        let columns = (0..<3).shuffled().flatMap { stack in (0..<3).shuffled().map { stack * 3 + $0 } }
        let solution = rows.flatMap { row in columns.map { digits[(row * 3 + row / 3 + $0) % 9] } }
        var puzzle = solution
        var count = 81
        for index in (0..<81).shuffled() where count > difficulty.clues {
            let value = puzzle[index]
            puzzle[index] = 0
            if solutionCount(puzzle, limit: 2) == 1 { count -= 1 } else { puzzle[index] = value }
        }
        return SudokuPuzzle(givens: puzzle, solution: solution)
    }

    static func peers(of index: Int) -> Set<Int> {
        let row = index / 9, column = index % 9
        let boxRow = row / 3, boxColumn = column / 3
        var result = Set<Int>()
        for candidate in 0..<81 where candidate != index {
            let candidateRow = candidate / 9, candidateColumn = candidate % 9
            let sameRow = candidateRow == row
            let sameColumn = candidateColumn == column
            let sameBox = candidateRow / 3 == boxRow && candidateColumn / 3 == boxColumn
            if sameRow || sameColumn || sameBox { result.insert(candidate) }
        }
        return result
    }

    static func solutionCount(_ values: [Int], limit: Int = 2) -> Int {
        guard values.count == 81, values.allSatisfy({ (0...9).contains($0) }) else { return 0 }
        var board = values
        var rowMasks = Array(repeating: 0, count: 9)
        var colMasks = rowMasks, boxMasks = rowMasks
        for i in 0..<81 where board[i] != 0 {
            let bit = 1 << board[i], row = i / 9, col = i % 9, box = row / 3 * 3 + col / 3
            guard rowMasks[row] & bit == 0, colMasks[col] & bit == 0, boxMasks[box] & bit == 0 else { return 0 }
            rowMasks[row] |= bit; colMasks[col] |= bit; boxMasks[box] |= bit
        }
        func search() -> Int {
            var chosen = -1, options = 0, minimum = 10
            for i in 0..<81 where board[i] == 0 {
                let mask = 0x3FE & ~(rowMasks[i / 9] | colMasks[i % 9] | boxMasks[i / 27 * 3 + i % 9 / 3])
                let count = mask.nonzeroBitCount
                if count == 0 { return 0 }
                if count < minimum { chosen = i; options = mask; minimum = count }
                if count == 1 { break }
            }
            if chosen == -1 { return 1 }
            let row = chosen / 9, col = chosen % 9, box = row / 3 * 3 + col / 3
            var total = 0
            for digit in 1...9 where options & (1 << digit) != 0 {
                let bit = 1 << digit
                board[chosen] = digit
                rowMasks[row] |= bit; colMasks[col] |= bit; boxMasks[box] |= bit
                total += search()
                board[chosen] = 0
                rowMasks[row] &= ~bit; colMasks[col] &= ~bit; boxMasks[box] &= ~bit
                if total >= limit { return limit }
            }
            return total
        }
        return search()
    }
}

struct SudokuEdit: Codable {
    var values: [Int]
    var notes: [Int]
}

struct SudokuState: Codable {
    var difficulty: SudokuDifficulty
    var givens: [Int]
    var solution: [Int]
    var values: [Int]
    var notes = Array(repeating: 0, count: 81)
    var history: [SudokuEdit] = []
    var elapsed = 0
    var mistakes = 0
    var hintsUsed = 0
    var completed = false

    init(difficulty: SudokuDifficulty, puzzle: SudokuPuzzle) {
        self.difficulty = difficulty; givens = puzzle.givens; solution = puzzle.solution; values = puzzle.givens
    }
}

final class SudokuGame: ObservableObject {
    @Published var state: SudokuState
    @Published var selected: Int? = nil
    @Published var noteMode = false
    @Published var generating = false
    private let defaults: UserDefaults
    private var generationTask: Task<Void, Never>?
    var hasProgress: Bool { !state.completed && (state.values != state.givens || state.notes.contains { $0 != 0 }) }
    var filled: Int { state.values.filter { $0 != 0 }.count }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let saved = LocalSave.read(SudokuState.self, key: "sudoku.v1", defaults: defaults), saved.values.count == 81,
           saved.givens.count == 81, saved.solution.count == 81, saved.notes.count == 81 {
            state = saved
        } else {
            state = SudokuState(difficulty: .easy, puzzle: SudokuGenerator.make(.easy))
        }
    }

    func newGame(_ difficulty: SudokuDifficulty) {
        generationTask?.cancel()
        generating = true
        generationTask = Task { @MainActor [weak self] in
            let puzzle = await Task.detached { SudokuGenerator.make(difficulty) }.value
            guard !Task.isCancelled, let self else { return }
            self.state = SudokuState(difficulty: difficulty, puzzle: puzzle)
            self.selected = nil; self.noteMode = false; self.generating = false; self.save()
        }
    }

    func enter(_ number: Int) {
        guard let i = selected, state.givens[i] == 0, !state.completed, !generating, (1...9).contains(number) else { return }
        remember()
        if noteMode {
            state.values[i] = 0
            state.notes[i] ^= 1 << number
        } else {
            state.values[i] = number; state.notes[i] = 0
            if number != state.solution[i] { state.mistakes += 1 }
            else { for peer in SudokuGenerator.peers(of: i) { state.notes[peer] &= ~(1 << number) } }
        }
        finishIfNeeded(); save(); ArcadeStyle.feedback()
    }

    func erase() {
        guard let i = selected, state.givens[i] == 0, !state.completed, !generating else { return }
        remember(); state.values[i] = 0; state.notes[i] = 0; save()
    }

    func undo() {
        guard !state.completed, !generating, let edit = state.history.popLast() else { return }
        state.values = edit.values; state.notes = edit.notes; save()
    }

    func hint() {
        guard !state.completed, !generating, state.hintsUsed < 3 else { return }
        let target: Int?
        if let selected, state.givens[selected] == 0, state.values[selected] != state.solution[selected] { target = selected }
        else { target = (0..<81).first { state.values[$0] != state.solution[$0] } }
        guard let i = target else { return }
        remember(); selected = i; state.values[i] = state.solution[i]; state.notes[i] = 0; state.hintsUsed += 1
        for peer in SudokuGenerator.peers(of: i) { state.notes[peer] &= ~(1 << state.solution[i]) }
        finishIfNeeded(); save(); ArcadeStyle.feedback(.medium)
    }

    func isConflict(_ i: Int) -> Bool {
        state.values[i] != 0 && SudokuGenerator.peers(of: i).contains { state.values[$0] == state.values[i] }
    }

    func tick() { if !state.completed && !generating { state.elapsed += 1 } }
    func save() { LocalSave.write(state, key: "sudoku.v1", defaults: defaults) }
    private func remember() {
        state.history.append(SudokuEdit(values: state.values, notes: state.notes))
        if state.history.count > 200 { state.history.removeFirst() }
    }
    private func finishIfNeeded() {
        if state.values == state.solution {
            state.completed = true
            ArcadeStyle.feedback(.heavy)
        }
    }
}
