import Foundation

enum DoudizhuKind: String, Codable, CaseIterable {
    case single, pair, triple, tripleSingle, triplePair, straight, pairStraight, tripleStraight, airplaneSingles, airplanePairs, fourSingles, fourPairs, bomb, rocket
    var name: String {
        switch self {
        case .single: "单张"; case .pair: "对子"; case .triple: "三张"; case .tripleSingle: "三带一"; case .triplePair: "三带二"
        case .straight: "顺子"; case .pairStraight: "连对"; case .tripleStraight: "飞机"; case .airplaneSingles: "飞机带单"; case .airplanePairs: "飞机带对"
        case .fourSingles: "四带二"; case .fourPairs: "四带两对"; case .bomb: "炸弹"; case .rocket: "王炸"
        }
    }
}

struct DoudizhuPattern: Codable, Equatable {
    var kind: DoudizhuKind
    var rank: Int
    var count: Int
    func beats(_ other: DoudizhuPattern) -> Bool {
        if other.kind == .rocket { return false }
        if kind == .rocket { return true }
        if kind == .bomb && other.kind != .bomb { return true }
        return kind == other.kind && count == other.count && rank > other.rank
    }
}

enum DoudizhuRules {
    static func pattern(_ cards: [PlayingCard]) -> DoudizhuPattern? {
        guard !cards.isEmpty, Set(cards.map(\.id)).count == cards.count else { return nil }
        let groups = Dictionary(grouping: cards, by: \.rank).mapValues(\.count), n = cards.count
        let ranks = groups.keys.sorted()
        func result(_ kind: DoudizhuKind, _ rank: Int) -> DoudizhuPattern { .init(kind: kind, rank: rank, count: n) }
        func consecutive(_ values: [Int]) -> Bool { values.last! <= 14 && zip(values, values.dropFirst()).allSatisfy { $1 == $0 + 1 } }
        if n == 2 && ranks == [16, 17] { return result(.rocket, 17) }
        if groups.count == 1, let rank = ranks.first {
            switch n { case 1: return result(.single, rank); case 2: return result(.pair, rank); case 3: return result(.triple, rank); case 4: return result(.bomb, rank); default: return nil }
        }
        if n == 4, let rank = ranks.first(where: { groups[$0] == 3 }) { return result(.tripleSingle, rank) }
        if n == 5, groups.values.sorted() == [2, 3], let rank = ranks.first(where: { groups[$0] == 3 }) { return result(.triplePair, rank) }
        if n >= 5 && groups.values.allSatisfy({ $0 == 1 }) && consecutive(ranks) { return result(.straight, ranks.last!) }
        if n >= 6 && n % 2 == 0 && groups.values.allSatisfy({ $0 == 2 }) && consecutive(ranks) { return result(.pairStraight, ranks.last!) }
        if n >= 6 && n % 3 == 0 && groups.values.allSatisfy({ $0 == 3 }) && consecutive(ranks) { return result(.tripleStraight, ranks.last!) }
        if let four = ranks.first(where: { groups[$0] == 4 }) {
            if n == 6 { return result(.fourSingles, four) }
            if n == 8 && groups.filter({ $0.key != four }).values.sorted() == [2, 2] { return result(.fourPairs, four) }
        }
        for (size, kind) in [(4, DoudizhuKind.airplaneSingles), (5, .airplanePairs)] where n % size == 0 && n / size >= 2 {
            let length = n / size
            guard length <= 12 else { continue }
            for start in 3...(15 - length) {
                let body = Array(start..<(start + length))
                guard body.allSatisfy({ groups[$0] == 3 }) else { continue }
                let wings = groups.filter { !body.contains($0.key) }
                if kind == .airplaneSingles && wings.values.reduce(0, +) == length && wings.values.allSatisfy({ $0 <= 2 }) { return result(kind, body.last!) }
                if kind == .airplanePairs && wings.count == length && wings.values.allSatisfy({ $0 == 2 }) { return result(kind, body.last!) }
            }
        }
        return nil
    }

    static func moves(in hand: [PlayingCard], beating previous: DoudizhuPattern? = nil) -> [[PlayingCard]] {
        let groups = Dictionary(grouping: hand.sorted { $0.id < $1.id }, by: \.rank), ranks = groups.keys.sorted()
        var candidates: [[PlayingCard]] = []
        func append(_ cards: [PlayingCard]) {
            if let pattern = pattern(cards), previous == nil || pattern.beats(previous!) { candidates.append(cards) }
        }
        for rank in ranks {
            let cards = groups[rank]!
            for count in 1...cards.count { append(Array(cards.prefix(count))) }
            if cards.count >= 3 {
                for wing in ranks where wing != rank {
                    append(Array(cards.prefix(3)) + [groups[wing]![0]])
                    if groups[wing]!.count >= 2 { append(Array(cards.prefix(3)) + Array(groups[wing]!.prefix(2))) }
                }
            }
            if cards.count == 4 {
                let rest = ranks.filter { $0 != rank }.flatMap { groups[$0]! }
                if rest.count >= 2 { append(cards + Array(rest.prefix(2))) }
                let pairs = ranks.filter { $0 != rank && groups[$0]!.count >= 2 }
                if pairs.count >= 2 { append(cards + pairs.prefix(2).flatMap { groups[$0]!.prefix(2) }) }
            }
        }
        if let small = groups[16]?.first, let big = groups[17]?.first { append([small, big]) }
        for copies in 1...3 {
            let minimum = copies == 1 ? 5 : copies == 2 ? 3 : 2
            for start in 3...14 {
                var body: [PlayingCard] = [], bodyRanks: [Int] = []
                for end in start...14 {
                    guard let cards = groups[end], cards.count >= copies else { break }
                    body += cards.prefix(copies); bodyRanks.append(end)
                    if bodyRanks.count < minimum { continue }
                    append(body)
                    if copies == 3 {
                        let others = ranks.filter { !bodyRanks.contains($0) }
                        let singles = others.flatMap { Array(groups[$0]!.prefix(2)) }
                        if singles.count >= bodyRanks.count { append(body + singles.prefix(bodyRanks.count)) }
                        let pairs = others.filter { groups[$0]!.count >= 2 }
                        if pairs.count >= bodyRanks.count { append(body + pairs.prefix(bodyRanks.count).flatMap { groups[$0]!.prefix(2) }) }
                    }
                }
            }
        }
        return candidates
    }
}
