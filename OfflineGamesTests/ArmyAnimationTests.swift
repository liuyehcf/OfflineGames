import Foundation
import Testing
@testable import OfflineGames

@Suite(.serialized)
@MainActor
struct ArmyAnimationTests {
    private func storage() -> UserDefaults { UserDefaults(suiteName: "ArmyAnimationTests.\(UUID().uuidString)")! }
    private func battle(_ attack: ArmyKind, _ defense: ArmyKind?, defaults: UserDefaults? = nil) -> (MilitaryGame, ArmyMove) {
        let attacker = ArmyPiece(owner: 0, kind: attack, position: .init(x: 8, y: 8))
        var state = MilitaryState(); state.phase = .playing
        state.pieces = [attacker, .init(owner: 0, kind: .engineer, position: .init(x: 6, y: 15)),
                        .init(owner: 0, kind: .flag, position: .init(x: 7, y: 16)), .init(owner: 1, kind: .flag, position: .init(x: 16, y: 9)),
                        .init(owner: 2, kind: .flag, position: .init(x: 9, y: 0)), .init(owner: 3, kind: .flag, position: .init(x: 0, y: 7))]
        if let defense { state.pieces.append(.init(owner: 1, kind: defense, position: .init(x: 11, y: 8))) }
        return (MilitaryGame(defaults: defaults ?? storage(), initialState: state), .init(pieceID: attacker.id, from: attacker.position, to: .init(x: 11, y: 8)))
    }

    @Test func eachCombatResultIsRecordedAndPersists() throws {
        for (attacker, defender, outcome) in [(ArmyKind.commander, ArmyKind.platoon, ArmyTurnOutcome.attackerWins), (.engineer, .commander, .defenderWins), (.bomb, .platoon, .bothDie)] {
            let defaults = storage(), (game, move) = battle(attacker, defender, defaults: defaults)
            #expect(game.perform(move))
            let turn = try #require(game.state.lastTurn)
            #expect(turn.outcome == outcome); #expect(turn.actor == 0); #expect(turn.defender == 1)
            #expect(turn.route.first == move.from); #expect(turn.route.last == move.to)
            let restored = MilitaryGame(defaults: defaults)
            #expect(restored.state.lastTurn?.outcome == outcome); #expect(restored.state.lastTurn?.route == turn.route)
            #expect(restored.presentation == nil)
        }
    }

    @Test func emptyMovesAndLegacySavesRemainValid() throws {
        let defaults = storage(), (game, move) = battle(.engineer, nil, defaults: defaults)
        let data = try JSONEncoder().encode(game.state)
        var old = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        old.removeValue(forKey: "lastTurn")
        defaults.set(try JSONSerialization.data(withJSONObject: old), forKey: "military.v1")
        let legacy = MilitaryGame(defaults: defaults)
        #expect(legacy.state.lastTurn == nil); #expect(legacy.perform(move)); #expect(legacy.state.lastTurn?.outcome == .moved)
    }

    @Test func animationLocksTurnsAndCapturesDurationAtStart() throws {
        let (game, move) = battle(.engineer, .commander)
        game.presentationEnabled = true; game.setMoveDuration(1.4)
        #expect(game.perform(move)); #expect(game.isPresenting)
        let presentation = try #require(game.presentation)
        game.setMoveDuration(0.2); #expect(game.presentation?.duration == 1.4)
        let ply = game.state.ply; game.playAI(); #expect(game.state.ply == ply)
        let next = try #require(game.bestAIMove()); #expect(!game.perform(next))
        game.arrivePresentation(presentation.id); #expect(game.hasArrived)
        game.finishPresentation(UUID()); #expect(game.isPresenting)
        game.finishPresentation(presentation.id); #expect(!game.isPresenting)
        #expect(game.perform(next)); #expect(game.presentation?.duration == 0.2)
        #expect(game.presentation?.previousTurn?.id == presentation.record.id)
    }

    @Test func speedDefaultsClampsAndPersists() {
        let defaults = storage(), game = MilitaryGame(defaults: defaults)
        #expect(game.moveDuration == 0.5)
        game.setMoveDuration(3); #expect(game.moveDuration == 2)
        game.setMoveDuration(-1); #expect(game.moveDuration == 0.1)
        game.setMoveDuration(.nan); #expect(game.moveDuration == 0.1)
        game.setMoveDuration(0.7); #expect(MilitaryGame(defaults: defaults).moveDuration == 0.7)
    }

    @Test func recordedRoutesFollowLegalEdgesAndRespectBlockers() {
        let board = MilitaryBoard.standard
        let piece = ArmyPiece(owner: 0, kind: .engineer, position: .init(x: 10, y: 12))
        let blocker = ArmyPiece(owner: 1, kind: .platoon, position: .init(x: 11, y: 10))
        for (target, route) in board.routes(for: piece, pieces: [piece, blocker]) {
            #expect(route.first == piece.position); #expect(route.last == target)
            for (a, b) in zip(route, route.dropFirst()) { #expect(board.roads[a]?.contains(b) == true) }
            #expect(!route.dropFirst().dropLast().contains(blocker.position))
        }
        #expect(board.routes(for: piece, pieces: [piece, blocker])[blocker.position] != nil)
    }

    @Test func routeInterpolationHasExactEndpointsIncludingCurves() {
        let board = MilitaryBoard.standard
        let piece = ArmyPiece(owner: 0, kind: .bomb, position: .init(x: 10, y: 12))
        let target = ArmyPosition(x: 11, y: 10)
        let route = board.routes(for: piece, pieces: [piece])[target]!
        #expect(ArmyAnimationGeometry.point(on: route, progress: 0, unit: 20, board: board) == ArmyAnimationGeometry.center(piece.position, unit: 20))
        #expect(ArmyAnimationGeometry.point(on: route, progress: 1, unit: 20, board: board) == ArmyAnimationGeometry.center(target, unit: 20))
    }
}
