import Foundation
import AVFoundation
import Testing
@testable import OfflineGames

@Suite(.serialized)
@MainActor
struct CardGamesTests {
    private func storage() -> UserDefaults { UserDefaults(suiteName: "CardGamesTests.\(UUID().uuidString)")! }
    private func cards(_ ranks: [Int]) -> [PlayingCard] { ranks.enumerated().map { .init(id: $0.offset, rank: $0.element, suit: $0.offset % 4) } }

    @Test func allClassicMilitaryLayoutsAreLegalAndDeterministic() {
        #expect(ClassicArmyLayouts.all.count == 10)
        for layout in ClassicArmyLayouts.all {
            #expect(layout.isValid)
            for owner in 0..<4 {
                let pieces = layout.pieces(owner: owner)
                #expect(pieces.count == 25)
                for piece in pieces { #expect(ArmyDeployment.allows(piece.kind, at: MilitaryBoard.standard.lookup[piece.position]!, owner: owner)) }
            }
        }
        #expect(ArmyDeployment.make(owner: 1).map(\.position) == ArmyDeployment.make(owner: 1).map(\.position))
    }

    @Test func customMilitaryLayoutSavesRestoresAndBecomesDefault() throws {
        let defaults = storage(), game = MilitaryGame(defaults: defaults)
        game.applyLayout(ClassicArmyLayouts.all[2])
        let a = try #require(game.state.pieces.first { $0.owner == 0 && $0.position == .init(x: 6, y: 11) })
        let b = try #require(game.state.pieces.first { $0.owner == 0 && $0.position == .init(x: 7, y: 11) })
        game.tap(a.position); game.tap(b.position)
        #expect(game.saveLayout(named: "我的布局"))
        let cells = try #require(game.savedLayouts.first).cells
        game.newGame()
        #expect(ArmyLayout.from(pieces: game.state.pieces, name: "").cells == cells)
        let restored = MilitaryGame(defaults: defaults)
        #expect(restored.savedLayouts.count == 1); #expect(restored.savedLayouts[0].cells == cells)
        #expect(restored.saveLayout(named: "我的布局")); #expect(restored.savedLayouts.count == 1)
        restored.deleteLayout(restored.savedLayouts[0]); #expect(MilitaryGame(defaults: defaults).savedLayouts.isEmpty)
    }

    @Test func doudizhuRecognizesEverySupportedPattern() {
        let cases: [([Int], DoudizhuKind)] = [
            ([3], .single), ([4, 4], .pair), ([5, 5, 5], .triple), ([6, 6, 6, 8], .tripleSingle),
            ([7, 7, 7, 9, 9], .triplePair), ([3, 4, 5, 6, 7], .straight), ([3, 3, 4, 4, 5, 5], .pairStraight),
            ([3, 3, 3, 4, 4, 4], .tripleStraight), ([3, 3, 3, 4, 4, 4, 8, 9], .airplaneSingles),
            ([3, 3, 3, 4, 4, 4, 8, 8], .airplaneSingles), ([3, 3, 3, 4, 4, 4, 8, 8, 9, 9], .airplanePairs),
            ([5, 5, 5, 5, 8, 9], .fourSingles), ([5, 5, 5, 5, 8, 8], .fourSingles),
            ([5, 5, 5, 5, 8, 8, 9, 9], .fourPairs), ([9, 9, 9, 9], .bomb), ([16, 17], .rocket)
        ]
        for (ranks, kind) in cases { #expect(DoudizhuRules.pattern(cards(ranks))?.kind == kind) }
        #expect(DoudizhuRules.pattern(cards([11, 12, 13, 14, 15])) == nil)
        #expect(DoudizhuRules.pattern(cards([3, 3, 4, 4])) == nil)
        #expect(DoudizhuRules.pattern(cards([3, 3, 3, 4, 4, 4, 4, 8])) == nil)
    }

    @Test func doudizhuComparesBombsAndMatchingLengths() throws {
        let single = try #require(DoudizhuRules.pattern(cards([15])))
        let bomb = try #require(DoudizhuRules.pattern(cards([3, 3, 3, 3])))
        let rocket = try #require(DoudizhuRules.pattern(cards([16, 17])))
        #expect(bomb.beats(single)); #expect(rocket.beats(bomb)); #expect(!single.beats(bomb)); #expect(!rocket.beats(rocket))
        #expect(!DoudizhuRules.pattern(cards([4, 5, 6, 7, 8, 9]))!.beats(DoudizhuRules.pattern(cards([3, 4, 5, 6, 7]))!))
    }

    @Test func doudizhuDealsAll54CardsAndCompletesMatches() throws {
        for _ in 0..<5 {
            let game = DoudizhuGame(defaults: storage())
            #expect(game.state.hands.allSatisfy { $0.count == 17 })
            #expect(Set((game.state.hands.flatMap { $0 } + game.state.bottom).map(\.id)).count == 54)
            game.bid(3); #expect(game.state.landlord == 0); #expect(game.state.hands[0].count == 20)
            for _ in 0..<250 {
                if game.state.phase == .finished { break }
                if let move = game.suggestedMove(player: game.state.currentPlayer) { #expect(game.play(move)) }
                else { #expect(game.pass()) }
            }
            #expect(game.state.phase == .finished)
            #expect(game.state.hands[try #require(game.state.winner)].isEmpty)
        }
    }

    @Test func doudizhuPassResetsTrickAndRejectsIllegalPlay() {
        let game = DoudizhuGame(defaults: storage()); game.bid(3)
        let card = game.state.hands[0][0]
        #expect(!game.play([card, card])); #expect(game.play([card])); #expect(game.pass()); #expect(game.pass())
        #expect(game.state.currentPlayer == 0); #expect(game.state.lastPattern == nil); #expect(!game.pass())
    }

    @Test func doudizhuPerSeatActionsSurviveTwoPassesAndRestore() throws {
        let defaults = storage(), game = DoudizhuGame(defaults: defaults)
        game.bid(3)
        let card = game.state.hands[0][0]
        #expect(game.play([card]))
        #expect(game.state.currentPlayer == 1)
        #expect(game.action(for: 0)?.cards == [card])
        #expect(game.pass()); #expect(game.state.currentPlayer == 2)
        #expect(game.pass()); #expect(game.state.currentPlayer == 0)
        #expect(game.state.lastCards.isEmpty)
        #expect(game.action(for: 0)?.kind == .play)
        #expect(game.action(for: 1)?.kind == .pass)
        #expect(game.action(for: 2)?.kind == .pass)
        let restored = DoudizhuGame(defaults: defaults)
        #expect(restored.action(for: 0)?.cards == [card])
        #expect(restored.action(for: 1)?.title == "不出")
        #expect(restored.action(for: 2)?.title == "不出")
        #expect(restored.play([restored.state.hands[0][0]]))
        #expect(restored.action(for: 1)?.kind == .pass)
    }

    @Test func doudizhuOldSaveKeepsTurnAndCardsWithoutActionRecords() throws {
        let game = DoudizhuGame(defaults: storage())
        game.bid(3); let card = game.state.hands[0][0]; #expect(game.play([card]))
        var old = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(game.state)) as? [String: Any])
        old.removeValue(forKey: "playerActions")
        let state = try JSONDecoder().decode(DoudizhuState.self, from: JSONSerialization.data(withJSONObject: old))
        let restored = DoudizhuGame(defaults: storage(), initialState: state)
        #expect(restored.state.currentPlayer == 1)
        #expect(restored.state.lastCards == [card])
        #expect(restored.action(for: 0)?.cards == [card])
        #expect(restored.pass()); #expect(restored.state.currentPlayer == 2)
    }

    @Test func doudizhuBombSpringAndSavedScore() {
        let defaults = storage(), game = DoudizhuGame(defaults: defaults)
        game.state.phase = .playing; game.state.landlord = 0; game.state.highestBid = 2
        let bomb = cards([3, 3, 3, 3])
        game.state.hands = [bomb, [.init(id: 20, rank: 4, suit: 0)], [.init(id: 21, rank: 5, suit: 0)]]
        #expect(game.play(bomb)); #expect(game.state.multiplier == 4); #expect(game.state.roundPoints == 16)
        let restored = DoudizhuGame(defaults: defaults)
        #expect(restored.points == 16); #expect(restored.state.phase == .finished)
    }

    @Test func doudizhuFeedbackEmitsForPlaysAndMutePersists() throws {
        let defaults = storage(), game = DoudizhuGame(defaults: defaults)
        game.bid(3)
        let card = game.state.hands[0][0]
        #expect(game.play([card]))
        let event = try #require(game.lastPlayEvent)
        #expect(event.player == 0); #expect(event.cards == [card]); #expect(event.pattern.kind == .single)
        #expect(game.pass()); #expect(game.lastPlayEvent?.id == event.id)
        #expect(game.pass()); #expect(game.lastPlayEvent?.id == event.id)
        #expect(!game.play([])); #expect(game.lastPlayEvent?.id == event.id)
        game.toggleSounds(); #expect(!DoudizhuGame(defaults: defaults).soundsEnabled)
        game.newGame(); #expect(game.lastPlayEvent == nil)
    }

    @Test func doudizhuPreselectionSurvivesAITurns() {
        let game = DoudizhuGame(defaults: storage()); game.bid(3); game.state.currentPlayer = 1
        let card = game.state.hands[0][0]
        game.toggle(card); #expect(game.selected.contains(card.id))
        #expect(game.play([game.state.hands[1][0]])); #expect(game.selected.contains(card.id))
        #expect(game.pass()); #expect(game.selected.contains(card.id))
    }

    @Test func allDoudizhuCalloutsAndEffectsAreBundledAndDecodable() throws {
        var assets: Set<String> = ["ddz_fx_select"]
        for kind in DoudizhuKind.allCases {
            let pattern = DoudizhuPattern(kind: kind, rank: 3, count: 1)
            assets.insert("ddz_fx_\(pattern.effectKey)"); assets.insert("ddz_voice_\(pattern.voiceKey)")
        }
        for rank in 3...17 {
            assets.insert("ddz_voice_single_\(rank)")
            if rank <= 15 { assets.insert("ddz_voice_pair_\(rank)"); assets.insert("ddz_voice_triple_\(rank)") }
        }
        #expect(assets.count == 62)
        for name in assets {
            let url = try #require(Bundle.main.url(forResource: name, withExtension: "wav"))
            let file = try AVAudioFile(forReading: url)
            #expect(file.length > 0); #expect(file.processingFormat.sampleRate == 22050)
        }
    }

    @Test func letterCardsUseSpokenPokerNamesInsteadOfUppercaseLetters() throws {
        let url = try #require(Bundle.main.url(forResource: "ddz_voice_manifest", withExtension: "json"))
        let phrases = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: url))
        for (rank, name) in [(11, "勾"), (12, "圈"), (13, "凯"), (14, "尖")] {
            #expect(phrases["single_\(rank)"] == name)
            #expect(phrases["pair_\(rank)"] == "对\(name)")
            #expect(phrases["triple_\(rank)"] == "三个\(name)")
        }
        #expect(phrases.count == 52)
        for text in phrases.values {
            #expect(!text.contains("大写") && !text.contains("小写"))
            #expect(text.range(of: "[A-Za-z]", options: .regularExpression) == nil)
        }
    }

    @Test(arguments: SpiderMode.allCases)
    func spiderDeals104CardsWithCorrectSuitCounts(_ mode: SpiderMode) {
        let state = SpiderGame.deal(mode)
        let deck = state.columns.flatMap { $0 } + state.stock
        #expect(deck.count == 104); #expect(Set(deck.map(\.id)).count == 104)
        #expect(Set(deck.map(\.suit)).count == mode.rawValue)
        #expect(state.columns.map(\.count) == [6, 6, 6, 6, 5, 5, 5, 5, 5, 5])
        #expect(state.stock.count == 50); #expect(state.faceUp.count == 10)
    }

    @Test func spiderMovesSameSuitRunOntoAnotherSuitAndRevealsCard() {
        let game = SpiderGame(defaults: storage())
        let hidden = PlayingCard(id: 0, rank: 10, suit: 1)
        let eight = PlayingCard(id: 1, rank: 8, suit: 0), seven = PlayingCard(id: 2, rank: 7, suit: 0)
        let nine = PlayingCard(id: 3, rank: 9, suit: 1)
        game.state.columns = [[hidden, eight, seven], [nine]] + Array(repeating: [], count: 8)
        game.state.faceUp = [1, 2, 3]
        #expect(game.move(.init(column: 0, index: 1), to: 1))
        #expect(game.state.columns[1] == [nine, eight, seven]); #expect(game.state.faceUp.contains(0)); #expect(game.state.score == 499)
        game.undo(); #expect(game.state.columns[0] == [hidden, eight, seven]); #expect(!game.state.faceUp.contains(0)); #expect(game.state.score == 500)
        game.state.columns[0][2].suit = 1
        #expect(!game.canLift(.init(column: 0, index: 1))); #expect(game.canLift(.init(column: 0, index: 2)))
    }

    @Test func spiderCompletesAndUndoesKingToAceRun() {
        let defaults = storage(), game = SpiderGame(defaults: defaults)
        let run = (1...13).reversed().map { PlayingCard(id: $0, rank: $0, suit: 0) }
        game.state.columns = [[run.last!], Array(run.dropLast())] + Array(repeating: [], count: 8)
        game.state.faceUp = Set(run.map(\.id))
        #expect(game.move(.init(column: 0, index: 0), to: 1)); #expect(game.state.completed.count == 1)
        #expect(game.state.completed[0] == run); #expect(game.state.score == 599)
        #expect(SpiderGame(defaults: defaults).state.completed.count == 1)
        game.undo(); #expect(game.state.completed.isEmpty); #expect(game.state.columns[1].count == 12)
    }

    @Test func spiderDealsTenCardsAndPreventsDealingWithEmptyColumns() {
        let game = SpiderGame(defaults: storage()), original = game.state.columns
        #expect(game.dealRow()); #expect(game.state.stock.count == 40); #expect(game.state.faceUp.count == 20)
        for column in 0..<10 { #expect(game.state.columns[column].count == original[column].count + 1) }
        game.undo(); #expect(game.state.columns == original); #expect(game.state.stock.count == 50)
        game.state.columns[0] = []; #expect(!game.dealRow()); #expect(game.state.stock.count == 50)
    }
}
