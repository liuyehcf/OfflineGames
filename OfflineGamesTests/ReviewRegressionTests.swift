import Testing
import Foundation
@testable import OfflineGames

@Suite(.serialized) @MainActor
struct ReviewRegressionTests {
    private func storage() -> UserDefaults { UserDefaults(suiteName:"ReviewTests.\(UUID())")! }
    @Test func wrongSudokuEntryDoesNotEraseACorrectPeerNote() throws {
        let game = SudokuGame(defaults:storage())
        let blanks = game.state.givens.indices.filter { game.state.givens[$0] == 0 }
        let i = try #require(blanks.first { !SudokuGenerator.peers(of:$0).isDisjoint(with:blanks) })
        let j = try #require(SudokuGenerator.peers(of:i).first { blanks.contains($0) }), digit = game.state.solution[j]
        game.selected = j; game.noteMode = true; game.enter(digit); #expect(game.hasProgress)
        game.noteMode = false; game.selected = i; game.enter(digit)
        #expect(game.state.mistakes == 1); #expect(game.state.notes[j] == 1 << digit)
    }
    @Test func troopLayoutNameSurvivesRelaunchAndPausedArmyCannotCommit() throws {
        let d = storage(), game = MilitaryGame(defaults:d)
        let team = game.state.pieces.filter { $0.owner == 0 && $0.kind == .engineer }
        game.tap(team[0].position); game.tap(team[1].position)
        let loaded = MilitaryGame(defaults:d); #expect(loaded.layoutName == "自定义布阵")
        loaded.begin(); let move = try #require(loaded.bestAIMove()); loaded.paused = true
        #expect(!loaded.perform(move)); #expect(loaded.state.ply == 0)
    }
    @Test func signedRotationIndicesAndSpiderHintsRespectTheRules() {
        for kind in Polyomino.allCases { #expect(kind.cells(rotation:-1) == kind.cells(rotation:3)) }
        let game = SpiderGame(defaults:storage()); game.state.columns = (0..<9).map { [PlayingCard(id:$0,rank:8,suit:0)] }+[[]]
        game.state.faceUp = Set(0..<9); game.hint(); #expect(game.state.message.contains("不能发牌")); #expect(!game.dealRow())
    }
    @Test func airborneSteeringDoesNotConsumeTheGroundedLockResetBudget() {
        let game=TetrisGame(defaults:storage()); game.newGame(.classic)
        game.state.current=FallingPiece(kind:.o,x:3,y:2)
        for _ in 0..<10 { #expect(game.move(1)); #expect(game.move(-1)) }
        game.state.current.y=18; game.tick(0.2); game.tick(0.2)
        #expect(game.move(1)); game.tick(0.1)
        #expect(game.state.board.allSatisfy { $0 == 0 }); #expect(game.state.current.y == 18)
    }
    @Test func aPausedSaveCannotBeOverwrittenByAnEarlierRunnerCheckpoint() {
        let d = storage(), game = TempleRunGame(defaults:d); game.start(seed:7); game.apply(.boost)
        for _ in 0..<310 { game.tick(1.0/60) }; game.pause()
        let loaded = TempleRunGame(defaults:d); #expect(loaded.state.phase == .paused); #expect(loaded.state.distance == game.state.distance)
    }
}
