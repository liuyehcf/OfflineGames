import Foundation

enum ArmyTurnOutcome: String, Codable {
    case moved, attackerWins, defenderWins, bothDie
    var title: String {
        switch self { case .moved: "行棋完成"; case .attackerWins: "吃掉敌子"; case .defenderWins: "打不过 · 进攻失利"; case .bothDie: "同归于尽" }
    }
    var detail: String {
        switch self {
        case .moved: "棋子到达落点"
        case .attackerWins: "防守方阵亡，进攻方留下"
        case .defenderWins: "进攻方阵亡，防守方留下"
        case .bothDie: "双方棋子一起移除"
        }
    }
}

struct ArmyTurnRecord: Identifiable, Codable {
    var id = UUID()
    var number: Int
    var move: ArmyMove
    var actor: Int
    var defender: Int?
    var outcome: ArmyTurnOutcome
    var route: [ArmyPosition]
    var capturedFlag = false
}

struct ArmyTurnPresentation: Identifiable {
    let record: ArmyTurnRecord
    let piecesBefore: [ArmyPiece]
    let previousTurn: ArmyTurnRecord?
    let attacker: ArmyPiece
    let duration: Double
    let started = Date()
    var id: UUID { record.id }
}
