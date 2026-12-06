import Foundation
import Testing
@testable import OfflineGames

@Suite(.serialized)
@MainActor
struct TetrisVariantTests {
    private func storage() -> UserDefaults { UserDefaults(suiteName: "TetrisVariantTests.\(UUID().uuidString)")! }

    @Test(arguments: Polyomino.allCases)
    func videoShapesRemainConnectedThroughEveryRotation(_ shape: Polyomino) {
        for rotation in 0..<4 {
            let cells = Set(shape.cells(rotation: rotation))
            #expect(cells.count == (shape.isPentomino ? 5 : 4))
            #expect(cells.allSatisfy { $0.x >= 0 && $0.y >= 0 && $0.x < shape.size && $0.y < shape.size })
            var reached: Set<BlockPoint> = [cells.first!], frontier = [cells.first!]
            while let p = frontier.popLast() {
                for delta in [(1,0),(-1,0),(0,1),(0,-1)] {
                    let neighbor = BlockPoint(x: p.x + delta.0, y: p.y + delta.1)
                    if cells.contains(neighbor), reached.insert(neighbor).inserted { frontier.append(neighbor) }
                }
            }
            #expect(reached == cells)
        }
        #expect(Set(shape.cells(rotation: 0)) == Set(shape.cells(rotation: 4)))
    }

    @Test func videoVariantClearsFiveLinesAndRetainsClassicRules() {
        let game = TetrisGame(defaults: storage()); game.newGame(.expanded)
        #expect(game.state.width == 12 && game.state.height == 16)
        for y in 11..<16 { for x in 1..<12 { game.state.board[y * 12 + x] = 6 } }
        game.state.current = FallingPiece(kind: .i5, rotation: 1, x: -2, y: 11)
        game.lock()
        #expect(game.state.lines == 5); #expect(game.state.score == 500)
        #expect(game.state.board.allSatisfy { $0 == 0 }); #expect(!game.state.gameOver)
        game.newGame(.classic)
        #expect(game.state.board.count == 200)
        #expect(game.state.queue.allSatisfy { !$0.isPentomino })
    }

    @Test func videoBagIncludesAllShapesAndHoldCentersFiveCellPieces() {
        let game = TetrisGame(defaults: storage()); game.newGame(.expanded)
        #expect(Set([game.state.current.kind] + Array(game.state.queue.prefix(24))) == Set(Polyomino.allCases))
        game.state.held = .i5; game.hold()
        #expect(game.state.current.kind == .i5); #expect(game.isValid(game.state.current))
        #expect(game.state.current.cells.map(\.x).min() == 3)
    }

    @Test func fiveCellLineRotatesAtTheWallAndAtTheFloor() {
        let game = TetrisGame(defaults: storage()); game.newGame(.expanded)
        game.state.current = FallingPiece(kind: .i5, rotation: 1, x: -2, y: 8)
        game.rotate()
        #expect(game.state.current.rotation == 2); #expect(game.isValid(game.state.current))
        game.state.current = FallingPiece(kind: .i5, x: 3, y: 13)
        game.rotate()
        #expect(game.state.current.rotation == 1); #expect(game.isValid(game.state.current))
        #expect(game.state.current.cells.map(\.y).max() == 15)
    }

    @Test func oldAndNewSavesRestoreTheirOwnBoardSizeAndProgress() throws {
        let defaults = storage(), game = TetrisGame(defaults: defaults); game.newGame(.classic)
        game.hardDrop()
        var legacy = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(game.state)) as? [String: Any])
        legacy.removeValue(forKey: "variant")
        defaults.set(try JSONSerialization.data(withJSONObject: legacy), forKey: "tetris.v1")
        let old = TetrisGame(defaults: defaults)
        #expect(old.state.mode == .classic); #expect(old.state.board == game.state.board); #expect(old.paused)
        old.newGame(.expanded); old.hardDrop(); old.pause()
        let video = TetrisGame(defaults: defaults)
        #expect(video.state.mode == .expanded); #expect(video.state.board.count == 192)
        #expect(video.state.board == old.state.board); #expect(video.state.current.cells == old.state.current.cells)
    }

    @Test func lineClearBlocksInputAndSavesTheCompletedMoveBeforeAnimating() {
        let defaults = storage(), game = TetrisGame(defaults: defaults); game.newGame(.expanded)
        game.presentationEnabled = true
        for x in 0..<12 where x != 4 && x != 5 { game.state.board[15 * 12 + x] = 1 }
        game.state.current = FallingPiece(kind: .o, x: 3, y: 14); game.lock()
        #expect(game.clearPresentation?.rows == [15])
        let current = game.state.current.cells
        #expect(!game.move(1)); game.rotate(); game.hardDrop(); #expect(game.state.current.cells == current)
        #expect(TetrisGame(defaults: defaults).state.board == game.state.board)
        game.tick(0.2); game.tick(0.1)
        #expect(game.clearPresentation == nil); #expect(game.acceptsInput)
    }
}
