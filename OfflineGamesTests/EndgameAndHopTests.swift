import Foundation
import Testing
@testable import OfflineGames

@Suite(.serialized) @MainActor
struct EndgameAndHopTests {
    private func storage() -> UserDefaults { UserDefaults(suiteName:"NewGameTests.\(UUID())")! }

    @Test func everyPublishedLineIsLegalAndEndsInRedWin() throws {
        let book = EndgamePuzzle.book
        #expect(book.count >= 35); #expect(Set(book.map(\.id)).count == book.count)
        for p in book {
            var board = try #require(XiangqiBoard(fen:p.fen)); #expect(board.redTurn); #expect(!p.solution.isEmpty)
            for token in p.solution {
                let m = try #require(XiangqiMove(token)); board = try #require(board.applying(m), "\(p.name) \(token)")
            }
            #expect(!board.redTurn && !board.hasMove,"\(p.name) does not end with mate or stalemate")
        }
    }
    @Test func heCharacterPuzzleUsesThePublishedOpeningAndClosesInFifteenTurns() throws {
        let game=XiangqiGame(defaults:storage()); game.choose("taoqing-he-020")
        let p=try #require(game.puzzle); #expect(p.name == "贺字局"); #expect(p.solution.count == 29)
        for i in stride(from:0,to:29,by:2) {
            let m=try #require(XiangqiMove(p.solution[i])); let board=try #require(game.board)
            if i == 0 { #expect(board.notation(m) == "兵三平四") }
            if i == 28 { #expect(board.notation(m) == "后马退四") }
            game.tap(m.from);game.tap(m.to)
        }
        #expect(game.finished && game.solved(p.id)); game.undo(); #expect(game.ply == 28 && !game.finished)
    }
    @Test func pinnedPiecesAndBlockedHorseElephantAndCannonMoves() throws {
        func allowed(_ fen: String,_ token: String) throws -> Bool {
            try #require(XiangqiBoard(fen:fen)).applying(#require(XiangqiMove(token))) != nil
        }
        #expect(try !allowed("4k4/9/9/9/4R4/9/9/9/9/4K4 w","e5d5"))
        #expect(try !allowed("3k5/9/9/9/9/9/9/9/1P7/1N2K4 w","b0c2"))
        #expect(try !allowed("3k5/9/9/9/9/9/9/9/3P5/2B1K4 w","c0e2"))
        #expect(try !allowed("3k5/9/9/9/9/9/9/p8/9/C3K4 w","a0a2"))
        #expect(try allowed("3k5/9/9/9/9/9/9/p8/P8/C3K4 w","a0a2"))
        #expect(try !allowed("3k5/9/9/9/9/9/P8/9/9/4K4 w","a3b3"))
    }
    @Test func hintDoesNotMoveAndEachPuzzleRestoresItsOwnPosition() throws {
        let defaults = storage(), game = XiangqiGame(defaults:defaults)
        let p = try #require(game.puzzle), m = try #require(XiangqiMove(p.solution[0]))
        game.hint(); #expect(game.hintMove == m); #expect(game.ply == 0)
        game.tap(m.to); #expect(game.ply == 2)
        let position = game.board; game.choose(game.puzzles[1].id); #expect(game.ply == 0)
        game.choose(p.id); #expect(game.board == position)
        let loaded = XiangqiGame(defaults:defaults); #expect(loaded.board == position)
        loaded.undo(); #expect(loaded.ply == 0)
        for i in stride(from:0,to:p.solution.count,by:2) {
            let move = try #require(XiangqiMove(p.solution[i])); loaded.tap(move.from); loaded.tap(move.to)
        }
        #expect(loaded.finished); #expect(loaded.solved(p.id)); loaded.restart(); #expect(!loaded.finished && loaded.solved(p.id))
    }
    @Test func jumpDistanceMatchesTouchTimeAndEdgesUseThePadShape() throws {
        let defaults = storage(), game = HopGame(defaults:defaults)
        game.press(at:10); game.press(at:10.3); game.release(at:10.6)
        let first = try #require(game.flight); #expect(first.landing == .next); game.land(first); game.land(first)
        #expect(game.state.score == 2 && game.current.id == 1)
        let duration = (game.target.center-game.state.standing).length/4
        game.press(at:12); game.release(at:12+duration); game.land(try #require(game.flight))
        #expect(game.state.score == 6 && game.state.streak == 2)
        let loaded = HopGame(defaults:defaults); #expect(loaded.state.pads == game.state.pads && loaded.state.score == 6)
        let round = HopPad(id:42,center:.init(x:0,z:0),radius:1,kind:.disc)
        #expect(!round.contains(.init(x:0.8,z:0.8))); #expect(round.contains(.init(x:1,z:0)))
        #expect(HopPad(id:42,center:round.center,radius:1,kind:.block).contains(.init(x:0.8,z:0.8)))
    }
    @Test func samePadMissInterruptAndRestartPreserveBest() throws {
        let game = HopGame(defaults:storage()); game.press(at:0); game.release(at:0.02)
        let tiny = try #require(game.flight); #expect(tiny.landing == .same); game.land(tiny); #expect(game.state.jumps == 0)
        game.press(at:1); game.interrupt(); game.release(at:5); #expect(game.flight == nil)
        game.press(at:6); game.release(at:6+(game.target.center-game.state.standing).length/4); game.land(try #require(game.flight))
        game.press(at:7); game.release(at:30); let miss = try #require(game.flight); #expect(miss.landing == .miss)
        game.interrupt(); game.land(miss); #expect(!game.state.over)
        game.press(at:31); game.release(at:42); game.land(try #require(game.flight)); #expect(game.state.over)
        game.restart(); #expect(game.state.best == 2 && game.state.score == 0)
    }
    @Test func specialPadBonusIsPaidOnceAndRequiresTheCurrentPlatform() throws {
        let game = HopGame(defaults:storage())
        for _ in 0..<4 { game.press(at:1); game.release(at:1+(game.target.center-game.state.standing).length/4); game.land(try #require(game.flight)) }
        let score = game.state.score, pad = game.current; #expect(pad.kind.bonus>0)
        game.claimBonus(on:pad.id-1); #expect(game.state.score == score)
        game.claimBonus(on:pad.id); game.claimBonus(on:pad.id); #expect(game.state.score == score+pad.kind.bonus)
    }
}
