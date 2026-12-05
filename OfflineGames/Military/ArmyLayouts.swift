import Foundation

struct ArmyLayout: Identifiable, Codable {
    var id: String
    var name: String
    var summary: String
    var cells: [ArmyKind?]

    var isValid: Bool {
        guard cells.count == 30 else { return false }
        let kinds = cells.compactMap { $0 }.sorted { $0.rawValue < $1.rawValue }
        guard kinds == ArmyKind.armySet.sorted(by: { $0.rawValue < $1.rawValue }) else { return false }
        for i in 0..<30 {
            let station = MilitaryBoard.standard.lookup[MilitaryBoard.position(owner: 0, row: i / 5, column: i % 5)]!
            if let kind = cells[i] {
                if !ArmyDeployment.allows(kind, at: station, owner: 0) { return false }
            } else if !station.isCamp { return false }
        }
        return true
    }

    func pieces(owner: Int) -> [ArmyPiece] {
        cells.enumerated().compactMap { index, kind in
            kind.map { ArmyPiece(owner: owner, kind: $0, position: MilitaryBoard.position(owner: owner, row: index / 5, column: index % 5)) }
        }
    }

    static func from(pieces: [ArmyPiece], name: String, id: String = UUID().uuidString) -> ArmyLayout {
        var cells: [ArmyKind?] = Array(repeating: nil, count: 30)
        for piece in pieces where piece.owner == 0 {
            if let station = MilitaryBoard.standard.lookup[piece.position], station.owner == 0,
               let row = station.row, let column = station.column { cells[row * 5 + column] = piece.kind }
        }
        return ArmyLayout(id: id, name: name, summary: "自定义布局", cells: cells)
    }
}

enum ClassicArmyLayouts {
    static let source = "http://old3w.gameabc.com/subjects/5/223.html"
    // Published formation grids from 边锋游戏. Rows run from the frontline to
    // headquarters, viewed from the player's seat; '-' denotes an empty camp.
    static let all: [ArmyLayout] = [
        make("double-happiness", "双喜临门", "两头师长，一路进攻、一路防守；军旗侧三角雷。", ["师兵连排师", "旅-连-炸", "炸营-团旅", "军-兵-连", "司兵营雷排", "团排雷旗雷"]),
        make("midnight-bells", "午夜风铃", "司令居中，中央炸弹兼顾两翼；左侧包角雷护旗。", ["连旅司兵团", "师-炸-军", "团排-连兵", "排-营-营", "雷雷连师炸", "雷旗旅排兵"]),
        make("flying-flowers", "飞花逐月", "司令、军长前置，双炸卡肋；三角雷护旗。", ["连司军兵师", "师-连-旅", "团炸-炸团", "营-排-营", "旅兵兵排雷", "雷旗雷排连"]),
        make("fragrant-sword", "飘香一剑", "双师开局，双炸集中右翼；司令与军长后续接应。", ["师兵连旅师", "团-连-炸", "团营-炸营", "司-兵-连", "军兵旅雷排", "排排雷旗雷"]),
        make("silent-strategy", "于无声处", "大子靠前，中央窝心雷护旗；旗旁旅长防守。", ["师兵军排营", "团-兵-旅", "师炸-连司", "炸-排-连", "营雷连雷团", "旅旗雷排兵"]),
        make("lion-roar", "河东狮吼", "左路军长、司令联动，适合主动抢占要道。", ["军兵兵排团", "司-连-排", "师排-炸师", "团-连-营", "旅炸旅连雷", "兵雷营旗雷"]),
        make("dragon-tail", "乌龙摆尾", "右翼司令、军长配合，副旗侧底线叠炸。", ["营兵团排连", "师-兵-司", "旅连-军排", "连-兵-团", "炸旅师营雷", "炸排雷旗雷"]),
        make("three-sections", "三节阵", "兵力分三段配置，司令军长前置，后方双炸接应。", ["团排军兵司", "连-兵-团", "师炸-兵连", "排-连-旅", "雷营师炸旅", "雷旗雷排营"]),
        make("wolf-arrives", "狼来了", "右翼大子牵制，司令藏左路；双炸分布中线。", ["团兵旅师连", "营-兵-军", "司兵-炸师", "排-炸-团", "营旅连雷连", "排排雷旗雷"]),
        make("misty-sword", "雾山重剑", "小子试探，司令隐于右翼二线，军长守后路。", ["连排兵兵团", "师-连-司", "团营-营师", "炸-兵-旅", "军连旅雷炸", "雷旗雷排排"])
    ]

    private static func make(_ id: String, _ name: String, _ summary: String, _ rows: [String]) -> ArmyLayout {
        let symbols: [Character: ArmyKind] = ["旗": .flag, "兵": .engineer, "排": .platoon, "连": .company,
            "营": .battalion, "团": .regiment, "旅": .brigade, "师": .division, "军": .army, "司": .commander, "雷": .mine, "炸": .bomb]
        return ArmyLayout(id: id, name: name, summary: summary, cells: rows.flatMap { $0.map { symbols[$0] } })
    }
}
