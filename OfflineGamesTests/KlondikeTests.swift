import Foundation
import Testing
import UIKit
@testable import OfflineGames

@Suite(.serialized)
@MainActor
struct KlondikeTests {
    private func storage() -> UserDefaults { UserDefaults(suiteName: "KlondikeTests.\(UUID().uuidString)")! }
    private func card(_ rank: Int, _ suit: Int = 0) -> PlayingCard { .init(id: suit * 13 + rank - 1, rank: rank, suit: suit) }

    @Test(arguments: KlondikeDraw.allCases)
    func dealHas52UniqueCardsAndSevenExposedTops(_ draw: KlondikeDraw) {
        let state = KlondikeGame.deal(draw)
        let deck = state.stock + state.tableau.flatMap { $0 }
        #expect(deck.count == 52); #expect(Set(deck.map(\.id)).count == 52)
        #expect(state.stock.count == 24); #expect(state.tableau.map(\.count) == [1, 2, 3, 4, 5, 6, 7])
        #expect(state.faceUp.count == 7); #expect(state.tableau.allSatisfy { state.faceUp.contains($0.last!.id) })
    }

    @Test func drawThreePreservesOrderAndOnlyWasteTopIsMovable() {
        let game = KlondikeGame(defaults: storage()), original = game.state.stock
        #expect(game.drawCards()); #expect(game.state.stock.count == 21)
        #expect(game.state.waste == Array(original.suffix(3).reversed()))
        #expect(game.cards(from: .waste) == [game.state.waste.last!])
        game.undo(); #expect(game.state.stock == original); #expect(game.state.waste.isEmpty)
        game.state.stock = [card(1), card(2), card(3), card(4)]
        #expect(game.drawCards()); #expect(game.drawCards()); #expect(game.state.waste.count == 4)
        #expect(game.state.message.contains("1 张"))
    }

    @Test func recycleRestoresStockOrderAndUsesClassicPenalties() {
        let game = KlondikeGame(defaults: storage()), original = game.state.stock
        game.state.score = 100
        for pass in 1...3 {
            while !game.state.stock.isEmpty { #expect(game.drawCards()) }
            #expect(game.drawCards()); #expect(game.state.stock == original); #expect(game.state.waste.isEmpty)
            #expect(game.state.score == (pass < 3 ? 100 : 80))
        }
        game.newGame(draw: .one); game.state.score = 250
        while !game.state.stock.isEmpty { #expect(game.drawCards()) }
        #expect(game.drawCards()); #expect(game.state.score == 150)
    }

    @Test func tableauUsesAlternatingColorsAndKingOnlyEmptyColumns() {
        let game = KlondikeGame(defaults: storage()), queen = card(12, 1), jack = card(11, 2), king = card(13)
        game.state.tableau = [[queen, jack], [king]] + Array(repeating: [], count: 5)
        game.state.faceUp = [queen.id, jack.id, king.id]
        #expect(game.canLift(.tableau(0, 0))); #expect(game.move(.tableau(0, 0), to: .tableau(1)))
        #expect(game.state.tableau[1] == [king, queen, jack]); #expect(game.state.tableau[0].isEmpty)
        #expect(!game.canMove(.tableau(1, 1), to: .tableau(2)))
        #expect(game.canMove(.tableau(1, 0), to: .tableau(2)))
        game.state.tableau[1][2] = card(11, 1); game.state.faceUp.insert(card(11, 1).id)
        #expect(!game.canLift(.tableau(1, 1)))
    }

    @Test func exposedHiddenCardRequiresClickUnlessAutoFlipEnabled() {
        let game = KlondikeGame(defaults: storage()), hidden = card(5), queen = card(12, 1), jack = card(11, 2), king = card(13)
        game.state.tableau = [[hidden, queen, jack], [king]] + Array(repeating: [], count: 5)
        game.state.faceUp = [queen.id, jack.id, king.id]
        #expect(game.move(.tableau(0, 1), to: .tableau(1))); #expect(!game.state.faceUp.contains(hidden.id))
        #expect(game.flipTop(0)); #expect(game.state.faceUp.contains(hidden.id)); #expect(game.state.score == 5)
        game.undo(); #expect(!game.state.faceUp.contains(hidden.id))
        game.undo(); game.state.autoFlip = true
        #expect(game.move(.tableau(0, 1), to: .tableau(1))); #expect(game.state.faceUp.contains(hidden.id)); #expect(game.state.score == 5)
    }

    @Test func foundationsRequireAceThenMatchingSuitAndNextRank() {
        let game = KlondikeGame(defaults: storage())
        game.state.waste = [card(2)]; #expect(!game.canMove(.waste, to: .foundation(2)))
        game.state.waste = [card(1)]; #expect(game.move(.waste, to: .foundation(2))); #expect(game.state.score == 10)
        game.state.waste = [card(2, 1)]; #expect(!game.canMove(.waste, to: .foundation(2)))
        game.state.waste = [card(2)]; #expect(game.move(.waste, to: .foundation(2))); #expect(game.state.score == 20)
        game.state.tableau[0] = [card(3, 1)]; game.state.faceUp.insert(card(3, 1).id)
        #expect(game.move(.foundation(2), to: .tableau(0))); #expect(game.state.score == 5)
    }

    @Test func wasteToTableauScoresFiveAndSaveRestoresAllPiles() {
        let defaults = storage(), game = KlondikeGame(defaults: defaults), queen = card(12, 1), king = card(13)
        game.state.waste = [queen]; game.state.tableau = [[king]] + Array(repeating: [], count: 6); game.state.faceUp = [king.id, queen.id]
        #expect(game.move(.waste, to: .tableau(0))); #expect(game.state.score == 5)
        game.state.back = .red; game.save()
        let restored = KlondikeGame(defaults: defaults)
        #expect(restored.state.tableau == game.state.tableau); #expect(restored.state.score == 5)
        #expect(restored.state.back == .red); #expect(restored.state.history.count == 1)
    }

    @Test func timerStartsOnFirstActionAndUndoKeepsTimePenalties() {
        let game = KlondikeGame(defaults: storage()); game.tick(); #expect(game.state.elapsed == 0)
        game.state.score = 100; #expect(game.drawCards())
        for _ in 0..<20 { game.tick() }
        #expect(game.state.elapsed == 20); #expect(game.state.score == 96)
        game.undo(); #expect(game.state.elapsed == 20); #expect(game.state.score == 94)
        game.paused = true; game.tick(); #expect(game.state.elapsed == 20)
    }

    @Test func autoCompleteWinsAndCanUndoTheFinalCard() {
        let game = KlondikeGame(defaults: storage())
        game.state.stock = []; game.state.waste = []
        game.state.foundations = (0..<4).map { suit in (1...12).map { card($0, suit) } }
        game.state.tableau = (0..<4).map { [card(13, $0)] } + Array(repeating: [], count: 3)
        game.state.faceUp = Set((0..<4).map { card(13, $0).id }); game.state.score = 480; game.state.elapsed = 45
        #expect(game.canAutoFinish); game.autoFinish()
        #expect(game.state.won); #expect(game.state.foundations.allSatisfy { $0.count == 13 })
        #expect(game.state.score == 520 + 700000 / 45)
        game.undo(); #expect(!game.state.won); #expect(game.state.foundations.reduce(0) { $0 + $1.count } == 51)
        #expect(game.state.winBonus == 0)
    }

    @Test func allTraditionalCardImagesAreIncluded() throws {
        for suit in 0..<4 {
            for rank in 1...13 {
                #expect(UIImage(named: "klondike_\(suit)_\(rank)") != nil)
            }
        }
    }
}
