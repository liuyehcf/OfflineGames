import SwiftUI

struct DoudizhuCardFace: View {
    let card: PlayingCard
    var cornerWidth: CGFloat = 22
    var faceUp = true
    var selected = false
    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width, height = geometry.size.height
            let ink = card.red ? Color(red: 0.83, green: 0.13, blue: 0.16) : Color(red: 0.13, green: 0.17, blue: 0.22)
            ZStack {
                RoundedRectangle(cornerRadius: 7).fill(faceUp ? Color.white : Color(red: 0.23, green: 0.42, blue: 0.64))
                if faceUp {
                    if card.rank >= 16 {
                        VStack(spacing: 3) {
                            Image(systemName: "crown.fill").font(.system(size: width * 0.34)).foregroundStyle(card.red ? .orange : .gray)
                            Text("JOKER").font(.system(size: width * 0.13, weight: .heavy, design: .serif))
                        }.foregroundStyle(ink).offset(x: width * 0.07)
                    } else if card.rank == 1 || (11...14).contains(card.rank) {
                        VStack(spacing: 1) {
                            Text(card.rankText).font(.system(size: width * 0.44, weight: .bold, design: .serif))
                            Text(card.symbol).font(.system(size: width * 0.24))
                        }.foregroundStyle(ink).offset(x: width * 0.09)
                    } else {
                        let count = card.rank == 15 ? 2 : card.rank
                        ForEach(Array(pips(count).enumerated()), id: \.offset) { _, point in
                            Text(card.symbol).font(.system(size: width * 0.22))
                                .foregroundStyle(ink).position(x: width * point.x, y: height * point.y)
                        }
                    }
                    corner(ink: ink).frame(width: cornerWidth).position(x: cornerWidth / 2 + 2, y: card.rank >= 16 ? 29 : 24)
                    if width >= 45 {
                        corner(ink: ink).frame(width: min(18, cornerWidth)).rotationEffect(.degrees(180))
                            .position(x: width - min(18, cornerWidth) / 2 - 3, y: height - 23)
                    }
                } else {
                    RoundedRectangle(cornerRadius: 4).stroke(.white.opacity(0.4), lineWidth: 1).padding(4)
                    Image(systemName: "suit.spade.fill").font(.system(size: width * 0.5)).foregroundStyle(.white.opacity(0.65))
                }
                RoundedRectangle(cornerRadius: 7).stroke(selected ? Color(red: 0.97, green: 0.65, blue: 0.12) : Color.black.opacity(0.2), lineWidth: selected ? 2 : 0.65)
            }.clipShape(RoundedRectangle(cornerRadius: 7))
                .shadow(color: .black.opacity(0.16), radius: 2, x: -1, y: 2)
        }
    }
    private func corner(ink: Color) -> some View {
        VStack(spacing: 1) {
            if card.rank >= 16 {
                Text(card.rank == 17 ? "大" : "小"); Text("王")
            } else {
                Text(card.rankText).font(.system(size: min(23, cornerWidth * 1.24), weight: .heavy, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.55)
                Text(card.symbol).font(.system(size: min(19, cornerWidth * 0.9)))
            }
        }.font(.system(size: min(17, cornerWidth), weight: .bold)).foregroundStyle(ink)
    }
    private func pips(_ count: Int) -> [CGPoint] {
        if count == 2 { return [.init(x: 0.6, y: 0.3), .init(x: 0.6, y: 0.7)] }
        if count == 3 { return [.init(x: 0.6, y: 0.28), .init(x: 0.6, y: 0.5), .init(x: 0.6, y: 0.72)] }
        let rows = count <= 5 ? [0.28, 0.72] : count <= 8 ? [0.25, 0.5, 0.75] : [0.23, 0.41, 0.59, 0.77]
        var points = rows.flatMap { y in [CGPoint(x: 0.43, y: y), CGPoint(x: 0.77, y: y)] }
        if count == 5 || count == 9 { points.append(.init(x: 0.6, y: 0.5)) }
        if count == 7 { points.append(.init(x: 0.6, y: 0.37)) }
        if count == 8 || count == 10 { points += [.init(x: 0.6, y: 0.34), .init(x: 0.6, y: 0.66)] }
        return points
    }
}

struct DoudizhuHand: View {
    let cards: [PlayingCard]
    @Binding var selected: Set<Int>
    var enabled: Bool
    var compact = false
    var short = false
    var selectionSound: () -> Void = {}
    @State private var dragStart: Int?
    @State private var baseline: Set<Int> = []
    @State private var selecting = true

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let cardWidth = min(compact ? 62 : 92, max(54, width * 0.18))
            let cardHeight = min(cardWidth * (compact ? 1.38 : 1.48), short ? 76 : 200)
            let step = min(cardWidth * 0.48, max(1, (width - cardWidth) / CGFloat(max(1, cards.count - 1))))
            let total = cardWidth + step * CGFloat(max(0, cards.count - 1))
            let left = (width - total) / 2
            ZStack(alignment: .topLeading) {
                ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                    let y = top(index: index) - (selected.contains(card.id) ? 24 : 0)
                    DoudizhuCardFace(card: card, cornerWidth: max(12, min(28, step - 2)), selected: selected.contains(card.id))
                        .frame(width: cardWidth, height: cardHeight)
                        .offset(x: left + CGFloat(index) * step, y: y)
                        .zIndex(Double(index)).accessibilityHidden(true)
                }
                // Input is divided into exposed strips. No neighboring card can
                // intercept a tap, even when most of a card is visually covered.
                ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                    let exposed = index == cards.count - 1 ? cardWidth : step
                    Rectangle().fill(.clear).frame(width: exposed, height: cardHeight)
                        .contentShape(Rectangle())
                        .offset(x: left + CGFloat(index) * step, y: top(index: index) - (selected.contains(card.id) ? 24 : 0))
                        .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
                        .zIndex(1000)
                        .accessibilityLabel(card.name).accessibilityValue(selected.contains(card.id) ? "已选中" : "未选中")
                        .accessibilityAction { toggle(card.id) }.accessibilityIdentifier("doudizhu.card.\(card.id)")
                }
            }.frame(width: width, height: geometry.size.height, alignment: .topLeading)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard enabled, !cards.isEmpty else { return }
                        func index(_ x: CGFloat) -> Int { min(cards.count - 1, max(0, Int(floor((x - left) / step)))) }
                        if dragStart == nil {
                            let start = index(value.startLocation.x)
                            let y = top(index: start) - (selected.contains(cards[start].id) ? 24 : 0)
                            guard value.startLocation.x >= left, value.startLocation.x <= left + total,
                                  value.startLocation.y >= y, value.startLocation.y <= y + cardHeight else { return }
                            dragStart = start; baseline = selected; selecting = !selected.contains(cards[start].id)
                        }
                        guard let start = dragStart else { return }
                        let end = index(value.location.x)
                        let ids = Set(cards[min(start, end)...max(start, end)].map(\.id))
                        var next = baseline
                        if selecting { next.formUnion(ids) } else { next.subtract(ids) }
                        if next != selected { selected = next; ArcadeStyle.feedback(); selectionSound() }
                    }
                    .onEnded { _ in dragStart = nil; baseline = [] })
                .animation(.spring(response: 0.22, dampingFraction: 0.85), value: selected)
                .accessibilityElement(children: .contain).accessibilityIdentifier("doudizhu.hand")
        }
    }
    private func top(index: Int) -> CGFloat {
        let middle = Double(max(1, cards.count - 1)) / 2
        return 28 + CGFloat(pow((Double(index) - middle) / max(1, middle), 2)) * 5
    }
    private func toggle(_ id: Int) {
        guard enabled else { return }
        if !selected.insert(id).inserted { selected.remove(id) }
        ArcadeStyle.feedback(); selectionSound()
    }
}

struct DoudizhuPlayedRow: View {
    let cards: [PlayingCard]
    var body: some View {
        GeometryReader { geometry in
            let cardWidth = min(60, geometry.size.height / 1.48)
            let step = max(1, min(cardWidth * 0.52, (geometry.size.width - cardWidth) / CGFloat(max(1, cards.count - 1))))
            let total = cardWidth + step * CGFloat(max(0, cards.count - 1))
            ZStack {
                ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                    DoudizhuCardFace(card: card, cornerWidth: max(11, min(21, step - 2)))
                        .frame(width: cardWidth, height: cardWidth * 1.48)
                        .position(x: (geometry.size.width - total) / 2 + cardWidth / 2 + CGFloat(index) * step, y: geometry.size.height / 2)
                }
            }
        }.accessibilityElement(children: .ignore).accessibilityLabel(cards.map(\.name).joined(separator: "，"))
    }
}
