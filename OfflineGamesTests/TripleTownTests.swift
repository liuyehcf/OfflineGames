import Foundation
import Testing
@testable import OfflineGames

@Suite(.serialized)
@MainActor
struct TripleTownTests {
    private func defaults() -> UserDefaults { UserDefaults(suiteName:"TripleTownTests.\(UUID().uuidString)")! }
    private func game() -> TripleTownGame { TripleTownGame(defaults:defaults(),initialState:TripleTownGame.make(seed:42,populated:false)) }
    private func put(_ game:TripleTownGame,_ index:Int,_ kind:TownKind,_ superObject:Bool=false) {
        game.state.position.serial += 1
        game.state.position.board[index] = TownTile(kind:kind,id:game.state.position.serial,superObject:superObject)
    }
    private func fill(_ game:TripleTownGame,except empty:Set<Int>) {
        for index in 1..<36 where !empty.contains(index) { put(game,index,.largeChest) }
    }
    @Test func boardHas35PlayableCellsAndNoWrapOrDiagonalNeighbors() {
        #expect(TownRules.neighbors(0).isEmpty)
        #expect(!TownRules.neighbors(5).contains(6)); #expect(!TownRules.neighbors(7).contains(0))
        for i in 1..<36 { for n in TownRules.neighbors(i) { #expect(TownRules.neighbors(n).contains(i)) } }
        let game=game();put(game,1,.grass);put(game,8,.grass);#expect(game.play(15))
        #expect(game.board[15]?.kind == .grass);#expect(game.state.position.score == 5)
    }
    @Test func connectedShapesCollapseAtTheLastPlacedCell() {
        let game=game();put(game,1,.grass);put(game,7,.grass);#expect(game.play(8))
        #expect(game.board[8]?.kind == .bush);#expect(game.board[1] == nil && game.board[7] == nil)
        #expect(game.state.position.score == 25);#expect(game.emptyCount == 34)
    }
    @Test func wholeConnectedGroupBecomesSuperButSuperIsOnePiece() {
        let game=game()
        for i in [1,2,7,13] { put(game,i,.grass) };#expect(game.play(8))
        #expect(game.board[8]?.kind == .bush);#expect(game.board[8]?.superObject == true)
        #expect(game.state.position.score == 45)
        put(game,9,.bush);game.state.position.current = .bush;#expect(game.play(14))
        #expect(game.board[14]?.kind == .tree);#expect(game.board[14]?.superObject == false)
        #expect(game.state.position.score == 165)
    }
    @Test func onePlacementCanChainThroughSeveralLevels() {
        let game=game()
        for i in [7,13] { put(game,i,.grass) };for i in [8,9] { put(game,i,.bush) };for i in [15,21] { put(game,i,.tree) }
        #expect(game.play(14));#expect(game.board[14]?.kind == .hut)
        #expect(game.event?.merges.count == 3);#expect(game.state.position.score == 625)
        #expect(game.board.compactMap { $0 }.count == 1)
    }
    @Test func floatingCastleNeedsFourAndFinalCastleDoesNotMerge() {
        var board=Array<TownTile?>(repeating:nil,count:36),merges:[TownMerge]=[]
        for i in [7,8,13] { board[i]=TownTile(kind:.floatingCastle,id:i) }
        #expect(TownRules.collapse(&board,at:8,merges:&merges) == 0)
        board[14]=TownTile(kind:.floatingCastle,id:14)
        #expect(TownRules.collapse(&board,at:8,merges:&merges) == 500000)
        #expect(board[8]?.kind == .tripleCastle);#expect(board.compactMap { $0 }.count == 1)
        board[7]=TownTile(kind:.tripleCastle,id:7);board[13]=TownTile(kind:.tripleCastle,id:13)
        #expect(TownRules.collapse(&board,at:8,merges:&merges) == 0)
    }
    @Test func crystalChoosesTheMostValuableResultWhenSeveralGroupsCanMatch() {
        let game=game();game.state.position.current = .crystal
        for i in [8,9] { put(game,i,.tree) };for i in [20,26] { put(game,i,.hut) };for i in [13,19] { put(game,i,.tombstone) }
        #expect(TownRules.crystal(at:14,board:game.board) == .hut)
        #expect(game.preview(14)?.result == .house)
        #expect(game.play(14));#expect(game.board[14]?.kind == .house)
        #expect(game.board[13]?.kind == .tombstone);#expect(game.state.position.score == 2000)
    }
    @Test func crystalWithoutMatchIsRockAndRocksBecomeMountain() {
        let game=game();game.state.position.current = .crystal;#expect(game.play(14));#expect(game.board[14]?.kind == .rock)
        game.state.position.current = .crystal;put(game,13,.rock);put(game,19,.rock);#expect(game.play(20))
        #expect(game.board[20]?.kind == .mountain)
    }
    @Test func storehouseSwapsWithoutAdvancingBearsOrTurnAndIsNotPartOfMatches() {
        let game=game();put(game,7,.bear);let before=game.board
        game.store();#expect(game.state.position.stored == .grass);#expect(game.board == before);#expect(game.state.position.turns == 0)
        let random=game.state.position.random,current=game.current
        game.store();#expect(game.current == .grass);#expect(game.state.position.stored == current);#expect(game.state.position.random == random)
        #expect(game.board[0] == nil);#expect(!game.play(0))
    }
    @Test func trappedBearGroupBecomesChurchAndFreesSpaceBeforeGameOver() {
        let game=game();fill(game,except:[1,28,29,34]);for i in [28,29,34] { put(game,i,.bear) }
        #expect(game.play(1));#expect(!game.state.position.finished);#expect(game.emptyCount == 2)
        #expect(game.board.contains { $0?.kind == .church });#expect(!game.board.contains { $0?.kind == .bear })
    }
    @Test func aBearGroupWithAnExitSurvivesEvenWhenOneBearCannotMove() {
        let game=game();fill(game,except:[1,28,29,34,35]);for i in [28,29,34] { put(game,i,.bear) }
        #expect(game.play(1));#expect(game.board.filter { $0?.kind == .bear }.count == 3)
        #expect(!game.board.contains { $0?.kind == .tombstone })
        #expect(game.event!.animals.map(\.from).count <= 3)
    }
    @Test func ninjaJumpsToADistantEmptyCell() {
        let game=game();fill(game,except:[15,33]);game.state.position.current = .ninja
        #expect(game.play(15));#expect(game.board[33]?.kind == .ninja);#expect(game.board[15] == nil)
        #expect(game.event?.animals.first?.from == 15);#expect(game.event?.animals.first?.to == 33)
    }
    @Test func fullBoardKillsNinjasThenAllowsTheirGravesToMerge() {
        let game=game();fill(game,except:[1,28,29,34]);for i in [28,29,34] { put(game,i,.ninja) }
        #expect(game.play(1));#expect(!game.state.position.finished);#expect(!game.board.contains { $0?.kind == .ninja })
        #expect(game.board.contains { $0?.kind == .church })
    }
    @Test func botDefeatsEnemyAndContinuesTheGraveChain() {
        let game=game();game.state.position.current = .bot;put(game,14,.bear);put(game,13,.tombstone);put(game,19,.tombstone)
        #expect(!game.play(2));#expect(game.play(14));#expect(game.board[14]?.kind == .church)
        #expect(game.state.position.score == 1000)
    }
    @Test func botOpensMountainAndChestClickKeepsCurrentPieceAndTurn() {
        let game=game();game.state.position.current = .bot;put(game,14,.mountain)
        #expect(game.play(14));#expect(game.board[14]?.kind == .chest)
        let current=game.current,turns=game.state.position.turns,coins=game.state.position.coins
        #expect(game.play(14));#expect(game.board[14] == nil);#expect(game.current == current)
        #expect(game.state.position.turns == turns);#expect(game.state.position.coins == coins+500)
    }
    @Test func bottingSuperCastleUsesItsDoubleValueAndFourTimesPenalty() {
        let game=game();game.state.position.current = .bot;game.state.position.score = 200000;put(game,14,.castle,true)
        #expect(game.play(14));#expect(game.state.position.score == 40000);#expect(game.board[14] == nil)
    }
    @Test func undoRestoresExactNextPieceAndBearMovementRatherThanRerolling() {
        let game=game();put(game,7,.bear);#expect(game.play(20))
        let board=game.board,random=game.state.position.random,current=game.current,score=game.state.position.score
        game.undo();#expect(game.play(20));#expect(game.board == board)
        #expect(game.state.position.random == random);#expect(game.current == current);#expect(game.state.position.score == score)
    }
    @Test func shopPreservesPendingPieceAndUndoRestoresStockAndCoins() {
        let game=game();game.state.position.coins = 2000
        let item=TownShopItem.all.first { $0.kind == .crystal }!
        #expect(game.buy(item));#expect(game.current == .crystal);#expect(game.state.position.coins == 500)
        #expect(game.state.position.stock[item.id] == 3)
        #expect(game.play(14));#expect(game.current == .grass)
        game.undo();#expect(game.current == .crystal);game.undo()
        #expect(game.current == .grass);#expect(game.state.position.stock[item.id] == 4);#expect(game.state.position.coins == 2000)
    }
    @Test func gameOverCanBeUndoneAndRestartKeepsWallet() {
        let game=game();fill(game,except:[1]);#expect(game.play(1));#expect(game.state.position.finished)
        game.undo();#expect(!game.state.position.finished);#expect(game.board[1] == nil)
        let coins=game.state.position.coins;game.newGame();#expect(game.state.position.coins == coins)
        #expect(game.state.position.stock[TownKind.crystal.rawValue] == 4)
    }
    @Test func stateAndRandomSequencePersistAcrossRelaunch() {
        let storage=defaults(),game=TripleTownGame(defaults:storage,initialState:TripleTownGame.make(seed:123,populated:false))
        game.store();#expect(game.play(14));game.save()
        let restored=TripleTownGame(defaults:storage)
        #expect(restored.board == game.board);#expect(restored.current == game.current)
        #expect(restored.state.position.stored == game.state.position.stored)
        #expect(restored.state.position.random == game.state.position.random);#expect(restored.state.history.count == game.state.history.count)
    }
    @Test func presentationLockPreventsAccidentalSecondPlacement() {
        let game=game();game.presentationEnabled = true;#expect(game.play(14));#expect(!game.play(15))
        game.finishEvent();#expect(game.play(15))
    }
    @Test func initialTownAndDistributionAreReproducible() {
        let a=TripleTownGame.make(seed:314),b=TripleTownGame.make(seed:314)
        #expect(a.position.board == b.position.board);#expect(a.position.board[0] == nil)
        for i in 1..<36 { if let tile=a.position.board[i] { #expect(TownRules.cluster(i,kind:tile.kind,board:a.position.board).count < 3) } }
        var random=TownRandom(state:3),counts:[TownKind:Int]=[:]
        for _ in 0..<10000 { counts[random.piece(),default:0] += 1 }
        #expect((5800...6400).contains(counts[.grass] ?? 0));#expect((1300...1700).contains(counts[.bear] ?? 0))
        #expect(counts.keys.allSatisfy { $0.isMove })
    }
}
