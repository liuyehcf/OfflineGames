import Foundation
import Testing
@testable import OfflineGames

@Suite(.serialized)
@MainActor
struct OfflineGamesTests {
    private func storage() -> UserDefaults { UserDefaults(suiteName: "OfflineGamesTests.\(UUID().uuidString)")! }

    @Test(arguments: SudokuDifficulty.allCases)
    func sudokuPuzzlesHaveExactlyOneSolution(_ difficulty: SudokuDifficulty) {
        for _ in 0..<4 {
            let puzzle = SudokuGenerator.make(difficulty)
            #expect(puzzle.givens.count == 81)
            #expect(SudokuGenerator.solutionCount(puzzle.givens) == 1)
            #expect(SudokuGenerator.solutionCount(puzzle.solution) == 1)
            #expect(puzzle.givens.filter { $0 != 0 }.count >= difficulty.clues)
            for i in 0..<81 { #expect(puzzle.givens[i] == 0 || puzzle.givens[i] == puzzle.solution[i]) }
        }
    }

    @Test func sudokuRejectsInvalidBoardsAndFindsPeers() {
        #expect(SudokuGenerator.peers(of: 40).count == 20)
        #expect(!SudokuGenerator.peers(of: 40).contains(40))
        var board = Array(repeating: 0, count: 81); board[0] = 1; board[1] = 1
        #expect(SudokuGenerator.solutionCount(board) == 0)
        #expect(SudokuGenerator.solutionCount([1, 2]) == 0)
    }

    @Test func sudokuPeersAreCompleteAndSymmetricAcrossTheBoard() {
        let corner: Set<Int> = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 18, 19, 20, 27, 36, 45, 54, 63, 72]
        #expect(SudokuGenerator.peers(of: 0) == corner)
        for index in 0..<81 {
            let peers = SudokuGenerator.peers(of: index)
            #expect(peers.count == 20)
            #expect(!peers.contains(index))
            for peer in peers { #expect(SudokuGenerator.peers(of: peer).contains(index)) }
        }
    }

    @Test func sudokuNotesUndoHintsAndSave() throws {
        let defaults = storage(), game = SudokuGame(defaults: defaults)
        let empty = try #require(game.state.givens.firstIndex(of: 0))
        game.selected = empty; game.noteMode = true; game.enter(5)
        #expect(game.state.notes[empty] == 1 << 5)
        game.undo(); #expect(game.state.notes[empty] == 0)
        game.noteMode = false; game.enter(game.state.solution[empty])
        #expect(game.state.values[empty] == game.state.solution[empty])
        game.undo(); #expect(game.state.values[empty] == 0)
        game.hint(); game.hint(); game.hint(); game.hint()
        #expect(game.state.hintsUsed == 3)
        game.state.elapsed = 123; game.save()
        let restored = SudokuGame(defaults: defaults)
        #expect(restored.state.values == game.state.values)
        #expect(restored.state.notes == game.state.notes)
        #expect(restored.state.elapsed == 123)
        #expect(restored.state.hintsUsed == 3)
    }

    @Test func sudokuFixedCellsAndCompletion() throws {
        let game = SudokuGame(defaults: storage())
        let fixed = try #require(game.state.givens.firstIndex { $0 != 0 })
        let original = game.state.values[fixed]
        game.selected = fixed; game.enter(original % 9 + 1); game.erase()
        #expect(game.state.values[fixed] == original)
        let empty = try #require(game.state.givens.firstIndex(of: 0))
        game.state.values = game.state.solution; game.state.values[empty] = 0
        game.selected = empty; game.enter(game.state.solution[empty])
        #expect(game.state.completed)
        game.erase(); #expect(game.state.values == game.state.solution)
    }

    @Test(arguments: Polyomino.classic)
    func tetrominoRotationsHaveFourDistinctCells(_ kind: Polyomino) {
        for rotation in 0..<4 {
            #expect(Set(kind.cells(rotation: rotation)).count == 4)
            #expect(kind.cells(rotation: rotation).allSatisfy { $0.x >= 0 && $0.y >= 0 && $0.x <= 3 && $0.y <= 3 })
        }
        #expect(kind.cells(rotation: 0) == kind.cells(rotation: 4))
    }

    @Test func tetrisClearsFourRowsAndScores() {
        let game = TetrisGame(defaults: storage()); game.newGame(.classic)
        for y in 16..<20 { for x in 1..<10 { game.state.board[y * 10 + x] = 6 } }
        game.state.current = FallingPiece(kind: .i, rotation: 1, x: -2, y: 16)
        game.lock()
        #expect(game.state.lines == 4)
        #expect(game.state.score == 800)
        #expect(game.state.board.allSatisfy { $0 == 0 })
        #expect(game.highScore == 800)
        #expect(!game.state.gameOver)
    }

    @Test func tetrisLevelUsesLevelBeforeClear() {
        let game = TetrisGame(defaults: storage()); game.newGame(.classic); game.state.lines = 9
        for x in 0..<10 where x != 4 && x != 5 { game.state.board[190 + x] = 1 }
        game.state.current = FallingPiece(kind: .o, x: 3, y: 18); game.lock()
        #expect(game.state.lines == 10); #expect(game.state.level == 2); #expect(game.state.score == 100)
    }

    @Test func tetrisCollisionGhostHoldAndPause() {
        let game = TetrisGame(defaults: storage()); game.newGame(.classic)
        game.state.current = FallingPiece(kind: .i, x: 0, y: 0)
        #expect(!game.move(-1)); #expect(game.ghost.y == 18)
        let first = game.state.current.kind
        game.hold(); #expect(game.state.held == first)
        let next = game.state.current.kind
        game.hold(); #expect(game.state.current.kind == next)
        game.pause(); let before = game.state.current.cells
        game.tick(1); game.rotate(); game.hardDrop()
        #expect(game.state.current.cells == before)
        game.resume(); game.hardDrop(); #expect(!game.state.usedHold)
    }

    @Test func tetrisWallKickTopOutAndSave() {
        let defaults = storage(), game = TetrisGame(defaults: defaults); game.newGame(.classic)
        game.state.current = FallingPiece(kind: .i, rotation: 1, x: -2, y: 4)
        game.rotate(); #expect(game.isValid(game.state.current)); #expect(game.state.current.rotation == 2)
        game.state.board = Array(repeating: 1, count: 200)
        game.state.current = FallingPiece(kind: .o, x: 3, y: -1); game.lock()
        #expect(game.state.gameOver)
        let restored = TetrisGame(defaults: defaults)
        #expect(restored.state.gameOver); #expect(restored.state.board == game.state.board); #expect(restored.paused)
    }

    @Test func tetrisSevenBagHasNoMissingShapes() {
        let game = TetrisGame(defaults: storage()); game.newGame(.classic)
        #expect(Set([game.state.current.kind] + Array(game.state.queue.prefix(6))) == Set(Polyomino.classic))
        #expect(Set(game.state.queue.dropFirst(6).prefix(7)) == Set(Polyomino.classic))
    }

    @Test func militaryBoardAndDeployment() throws {
        let board = MilitaryBoard.standard
        #expect(board.stations.count == 129); #expect(board.lookup.count == 129)
        #expect(board.stations.filter(\.isCamp).count == 20)
        #expect(board.stations.filter(\.isHeadquarters).count == 8)
        for owner in 0..<4 {
            for _ in 0..<10 {
                let pieces = ArmyDeployment.make(owner: owner)
                #expect(pieces.count == 25); #expect(Set(pieces.map(\.position)).count == 25)
                #expect(pieces.map(\.kind).sorted { $0.rawValue < $1.rawValue } == ArmyKind.armySet.sorted { $0.rawValue < $1.rawValue })
                for piece in pieces { #expect(ArmyDeployment.allows(piece.kind, at: try #require(board.lookup[piece.position]), owner: owner)) }
            }
        }
        for (a, neighbors) in board.roads { for b in neighbors { #expect(board.lookup[b] != nil); #expect(board.roads[b]?.contains(a) == true) } }
    }

    @Test func militaryCombatSpecialCases() {
        #expect(ArmyCombat.resolve(.engineer, .mine) == .attackerWins)
        #expect(ArmyCombat.resolve(.commander, .mine) == .defenderWins)
        #expect(ArmyCombat.resolve(.bomb, .mine) == .bothDie)
        #expect(ArmyCombat.resolve(.commander, .bomb) == .bothDie)
        #expect(ArmyCombat.resolve(.platoon, .platoon) == .bothDie)
        #expect(ArmyCombat.resolve(.army, .division) == .attackerWins)
        #expect(ArmyCombat.resolve(.engineer, .commander) == .defenderWins)
        #expect(ArmyCombat.resolve(.bomb, .flag) == .attackerWins)
    }

    @Test func militaryRailwaysEngineersAndBlockers() {
        let board = MilitaryBoard.standard
        let start = ArmyPosition(x: 6, y: 15), straight = ArmyPosition(x: 6, y: 6), turn = ArmyPosition(x: 8, y: 8)
        let soldier = ArmyPiece(owner: 0, kind: .platoon, position: start)
        #expect(board.destinations(for: soldier, pieces: [soldier]).contains(straight))
        #expect(!board.destinations(for: soldier, pieces: [soldier]).contains(turn))
        var engineer = soldier; engineer.kind = .engineer
        #expect(board.destinations(for: engineer, pieces: [engineer]).contains(turn))
        let blocker = ArmyPiece(owner: 2, kind: .platoon, position: .init(x: 6, y: 13))
        let destinations = board.destinations(for: soldier, pieces: [soldier, blocker])
        #expect(!destinations.contains(blocker.position)); #expect(!destinations.contains(straight))
    }

    @Test func militaryCurvedRailwayCampsAndHeadquarters() {
        let board = MilitaryBoard.standard
        let soldier = ArmyPiece(owner: 0, kind: .platoon, position: .init(x: 10, y: 12))
        #expect(board.destinations(for: soldier, pieces: [soldier]).contains(.init(x: 12, y: 10)))
        let frontline = ArmyPiece(owner: 0, kind: .platoon, position: .init(x: 8, y: 11))
        #expect(!board.destinations(for: frontline, pieces: [frontline]).contains(.init(x: 11, y: 8)))
        let attacker = ArmyPiece(owner: 0, kind: .army, position: .init(x: 11, y: 9))
        let protected = ArmyPiece(owner: 1, kind: .engineer, position: MilitaryBoard.position(owner: 1, row: 1, column: 1))
        #expect(!board.destinations(for: attacker, pieces: [attacker, protected]).contains(protected.position))
        var headquarters = soldier; headquarters.position = MilitaryBoard.position(owner: 0, row: 5, column: 1)
        #expect(board.destinations(for: headquarters, pieces: [headquarters]).isEmpty)
        var mine = soldier; mine.kind = .mine
        #expect(board.destinations(for: mine, pieces: [mine]).isEmpty)
    }

    @Test func militarySideRailwayBendsConnectAllFourCountriesBothWays() {
        let board = MilitaryBoard.standard
        func rotate(_ point: ArmyPosition, _ count: Int) -> ArmyPosition {
            var point = point
            for _ in 0..<count { point = .init(x: 16 - point.y, y: point.x) }
            return point
        }
        for corner in 0..<4 {
            let start = rotate(.init(x: 10, y: 12), corner)
            let cornerStation = rotate(.init(x: 10, y: 11), corner)
            let enemyStation = rotate(.init(x: 11, y: 10), corner)
            let beyond = rotate(.init(x: 12, y: 10), corner)
            let bomb = ArmyPiece(owner: 0, kind: .bomb, position: start)
            let enemy = ArmyPiece(owner: 1, kind: .platoon, position: enemyStation)
            #expect(board.destinations(for: bomb, pieces: [bomb]).contains(beyond))
            #expect(board.destinations(for: bomb, pieces: [bomb, enemy]).contains(enemyStation))
            #expect(!board.destinations(for: bomb, pieces: [bomb, enemy]).contains(beyond))
            let blocker = ArmyPiece(owner: 2, kind: .platoon, position: cornerStation)
            #expect(!board.destinations(for: bomb, pieces: [bomb, blocker, enemy]).contains(enemyStation))
            let reverse = ArmyPiece(owner: 1, kind: .bomb, position: beyond)
            #expect(board.destinations(for: reverse, pieces: [reverse]).contains(start))
        }
    }

    @Test func militaryScreenshotBombCanAttackThroughTheCorner() {
        let game = MilitaryGame(defaults: storage())
        let bomb = ArmyPiece(owner: 0, kind: .bomb, position: .init(x: 10, y: 12))
        let enemy = ArmyPiece(owner: 1, kind: .platoon, position: .init(x: 11, y: 10))
        // The screenshot's frontline corner is empty; clear the preset piece
        // there so this fixture reproduces that open railway path.
        game.state.pieces.removeAll { $0.position == bomb.position || $0.position == enemy.position || $0.position == .init(x: 10, y: 11) }
        game.state.pieces += [bomb, enemy]; game.state.phase = .playing
        game.tap(bomb.position)
        #expect(game.destinations.contains(enemy.position))
        game.tap(enemy.position)
        #expect(!game.state.pieces.contains { $0.id == bomb.id || $0.id == enemy.id })
        #expect(game.state.ply == 1)
    }

    @Test func militaryCapturingFlagEliminatesArmyAndWins() {
        let game = MilitaryGame(defaults: storage())
        let attacker = ArmyPiece(owner: 0, kind: .engineer, position: .init(x: 15, y: 9))
        let flag = ArmyPiece(owner: 1, kind: .flag, position: .init(x: 16, y: 9))
        let reserve = ArmyPiece(owner: 1, kind: .commander, position: .init(x: 15, y: 10))
        game.state.pieces = [attacker, flag, reserve]; game.state.phase = .playing; game.state.eliminated[3] = true
        #expect(game.perform(.init(pieceID: attacker.id, from: attacker.position, to: flag.position)))
        #expect(game.state.eliminated[1]); #expect(!game.state.pieces.contains { $0.owner == 1 })
        #expect(game.state.phase == .finished); #expect(game.state.winningTeam == 0)
    }

    @Test func militaryCommanderDeathRevealsFlag() throws {
        let game = MilitaryGame(defaults: storage())
        let attacker = ArmyPiece(owner: 0, kind: .bomb, position: .init(x: 6, y: 11))
        let commander = ArmyPiece(owner: 1, kind: .commander, position: .init(x: 6, y: 10))
        let flag = ArmyPiece(owner: 1, kind: .flag, position: .init(x: 16, y: 9))
        game.state.pieces += [attacker, commander]
        game.state.pieces.removeAll { ($0.owner == 1 && $0.kind == .flag) || $0.position == flag.position }; game.state.pieces.append(flag)
        game.state.pieces.removeAll { $0.position == attacker.position && $0.id != attacker.id }
        game.state.phase = .playing
        #expect(game.perform(.init(pieceID: attacker.id, from: attacker.position, to: commander.position)))
        #expect(try #require(game.state.pieces.first { $0.id == flag.id }).revealed)
    }

    @Test func militaryAIPlaysLegalMovesAndSaveRestores() throws {
        let defaults = storage(), game = MilitaryGame(defaults: defaults); game.begin()
        for _ in 0..<60 {
            if game.state.phase == .finished { break }
            let move = try #require(game.bestAIMove())
            #expect(game.perform(move))
            #expect(Set(game.state.pieces.map(\.position)).count == game.state.pieces.count)
            #expect(game.state.pieces.allSatisfy { game.board.lookup[$0.position] != nil })
        }
        game.save(); let restored = MilitaryGame(defaults: defaults)
        #expect(restored.state.ply == game.state.ply)
        #expect(restored.state.currentPlayer == game.state.currentPlayer)
        #expect(restored.state.pieces.map(\.position) == game.state.pieces.map(\.position))
    }

    @Test func militaryRejectsMovingOutOfTurnAndInvalidDeploymentSwap() throws {
        let game = MilitaryGame(defaults: storage())
        let flag = try #require(game.state.pieces.first { $0.owner == 0 && $0.kind == .flag })
        let front = try #require(game.state.pieces.first { $0.owner == 0 && game.board.lookup[$0.position]?.row == 0 })
        game.tap(flag.position); game.tap(front.position)
        #expect(game.state.pieces.first { $0.id == flag.id }?.position == flag.position)
        game.begin()
        let enemy = try #require(game.state.pieces.first { $0.owner == 1 && $0.kind.mobile })
        #expect(!game.perform(.init(pieceID: enemy.id, from: enemy.position, to: .init(x: 8, y: 8))))
    }
}
