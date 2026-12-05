import Foundation

struct ArmyPosition: Hashable, Codable {
    var x: Int
    var y: Int
}

struct ArmyStation {
    var position: ArmyPosition
    var owner: Int?
    var row: Int?
    var column: Int?
    var isCamp = false
    var isHeadquarters = false
}

struct RailDirection: Hashable {
    var x: Int
    var y: Int
    static prefix func - (value: RailDirection) -> RailDirection { .init(x: -value.x, y: -value.y) }
}

struct RailStep: Hashable {
    var position: ArmyPosition
    var direction: RailDirection
}

struct MilitaryBoard {
    static let standard = MilitaryBoard()
    let stations: [ArmyStation]
    let lookup: [ArmyPosition: ArmyStation]
    let roads: [ArmyPosition: Set<ArmyPosition>]
    let rails: [ArmyPosition: Set<ArmyPosition>]
    private let curves: [ArmyPosition: [ArmyPosition: (incoming: RailDirection, outgoing: RailDirection)]]

    static func position(owner: Int, row: Int, column: Int) -> ArmyPosition {
        switch owner {
        case 0: .init(x: 6 + column, y: 11 + row)
        case 1: .init(x: 11 + row, y: 10 - column)
        case 2: .init(x: 10 - column, y: 5 - row)
        default: .init(x: 5 - row, y: 6 + column)
        }
    }

    init() {
        var all: [ArmyStation] = []
        var roads: [ArmyPosition: Set<ArmyPosition>] = [:]
        var rails: [ArmyPosition: Set<ArmyPosition>] = [:]
        func connect(_ a: ArmyPosition, _ b: ArmyPosition, railway: Bool = false) {
            roads[a, default: []].insert(b); roads[b, default: []].insert(a)
            if railway { rails[a, default: []].insert(b); rails[b, default: []].insert(a) }
        }
        let camps = Set([ArmyPosition(x: 1, y: 1), .init(x: 3, y: 1), .init(x: 2, y: 2), .init(x: 1, y: 3), .init(x: 3, y: 3)])
        for owner in 0..<4 {
            for row in 0..<6 {
                for column in 0..<5 {
                    let point = Self.position(owner: owner, row: row, column: column)
                    let camp = camps.contains(.init(x: column, y: row))
                    all.append(.init(position: point, owner: owner, row: row, column: column, isCamp: camp,
                                     isHeadquarters: row == 5 && (column == 1 || column == 3)))
                    if column < 4 { connect(point, Self.position(owner: owner, row: row, column: column + 1), railway: row == 0 || row == 4) }
                    if row < 5 { connect(point, Self.position(owner: owner, row: row + 1, column: column), railway: row < 4 && (column == 0 || column == 4)) }
                    if camp {
                        for dr in [-1, 1] {
                            for dc in [-1, 1] { connect(point, Self.position(owner: owner, row: row + dr, column: column + dc)) }
                        }
                    }
                }
            }
        }
        for y in [6, 8, 10] {
            for x in [6, 8, 10] {
                let point = ArmyPosition(x: x, y: y)
                all.append(.init(position: point))
                if x < 10 { connect(point, .init(x: x + 2, y: y), railway: true) }
                if y < 10 { connect(point, .init(x: x, y: y + 2), railway: true) }
            }
        }
        for value in [6, 8, 10] {
            connect(.init(x: value, y: 5), .init(x: value, y: 6), railway: true)
            connect(.init(x: value, y: 10), .init(x: value, y: 11), railway: true)
            connect(.init(x: 5, y: value), .init(x: 6, y: value), railway: true)
            connect(.init(x: 10, y: value), .init(x: 11, y: value), railway: true)
        }
        // Each curved track joins the side rails of two neighboring countries.
        // Its tangents follow those side rails; only engineers turn at junctions.
        var curves: [ArmyPosition: [ArmyPosition: (incoming: RailDirection, outgoing: RailDirection)]] = [:]
        let bends: [(ArmyPosition, ArmyPosition, RailDirection, RailDirection)] = [
            (.init(x: 10, y: 11), .init(x: 11, y: 10), .init(x: 0, y: -1), .init(x: 1, y: 0)),
            (.init(x: 11, y: 6), .init(x: 10, y: 5), .init(x: -1, y: 0), .init(x: 0, y: -1)),
            (.init(x: 6, y: 5), .init(x: 5, y: 6), .init(x: 0, y: 1), .init(x: -1, y: 0)),
            (.init(x: 5, y: 10), .init(x: 6, y: 11), .init(x: 1, y: 0), .init(x: 0, y: 1))
        ]
        for (a, b, incoming, outgoing) in bends {
            connect(a, b, railway: true)
            curves[a, default: [:]][b] = (incoming, outgoing)
            curves[b, default: [:]][a] = (-outgoing, -incoming)
        }
        stations = all; lookup = Dictionary(uniqueKeysWithValues: all.map { ($0.position, $0) })
        self.roads = roads; self.rails = rails; self.curves = curves
    }

    func curveDirections(from a: ArmyPosition, to b: ArmyPosition) -> (incoming: RailDirection, outgoing: RailDirection)? {
        curves[a]?[b]
    }

    func destinations(for piece: ArmyPiece, pieces: [ArmyPiece]) -> Set<ArmyPosition> {
        Set(routes(for: piece, pieces: pieces).keys)
    }

    func routes(for piece: ArmyPiece, pieces: [ArmyPiece]) -> [ArmyPosition: [ArmyPosition]] {
        guard piece.kind.mobile, lookup[piece.position]?.isHeadquarters != true else { return [:] }
        let occupied = Dictionary(uniqueKeysWithValues: pieces.map { ($0.position, $0) })
        func mayLand(_ point: ArmyPosition) -> Bool {
            guard let target = occupied[point] else { return true }
            return target.owner % 2 != piece.owner % 2 && lookup[point]?.isCamp != true
        }
        var result = Dictionary(uniqueKeysWithValues: (roads[piece.position] ?? []).filter(mayLand).map { ($0, [piece.position, $0]) })
        if piece.kind == .engineer {
            var visited: Set<ArmyPosition> = [piece.position], queue = [piece.position], cursor = 0
            var paths: [ArmyPosition: [ArmyPosition]] = [piece.position: [piece.position]]
            while cursor < queue.count {
                let point = queue[cursor]; cursor += 1
                for next in rails[point] ?? [] where !visited.contains(next) {
                    visited.insert(next)
                    let route = paths[point]! + [next]
                    if mayLand(next), result[next] == nil { result[next] = route }
                    if occupied[next] == nil { paths[next] = route; queue.append(next) }
                }
            }
        } else {
            var queue: [RailStep] = []
            var paths: [RailStep: [ArmyPosition]] = [:]
            for next in rails[piece.position] ?? [] {
                if mayLand(next), result[next] == nil { result[next] = [piece.position, next] }
                if occupied[next] == nil {
                    let direction = curves[piece.position]?[next]?.outgoing ?? Self.direction(from: piece.position, to: next)
                    let step = RailStep(position: next, direction: direction)
                    paths[step] = [piece.position, next]; queue.append(step)
                }
            }
            var visited = Set(queue), cursor = 0
            while cursor < queue.count {
                let step = queue[cursor]; cursor += 1
                for next in rails[step.position] ?? [] where next != piece.position {
                    let outgoing: RailDirection
                    if let curve = curves[step.position]?[next] {
                        guard curve.incoming == step.direction else { continue }; outgoing = curve.outgoing
                    } else {
                        outgoing = Self.direction(from: step.position, to: next)
                        guard outgoing == step.direction else { continue }
                    }
                    let candidate = RailStep(position: next, direction: outgoing)
                    guard visited.insert(candidate).inserted else { continue }
                    let route = paths[step]! + [next]
                    if mayLand(next), result[next] == nil { result[next] = route }
                    if occupied[next] == nil { paths[candidate] = route; queue.append(candidate) }
                }
            }
        }
        result.removeValue(forKey: piece.position)
        return result
    }

    private static func direction(from a: ArmyPosition, to b: ArmyPosition) -> RailDirection {
        .init(x: (b.x - a.x).signum(), y: (b.y - a.y).signum())
    }
}
