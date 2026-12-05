import SwiftUI

struct PlayingCard: Identifiable, Hashable, Codable {
    var id: Int
    var rank: Int
    var suit: Int
    var symbol: String { ["♠", "♥", "♣", "♦"][max(0, min(3, suit))] }
    var rankText: String {
        switch rank { case 1, 14: "A"; case 11: "J"; case 12: "Q"; case 13: "K"; case 15: "2"; case 16: "小王"; case 17: "大王"; default: "\(rank)" }
    }
    var name: String { rank >= 16 ? rankText : symbol + rankText }
    var red: Bool { suit == 1 || suit == 3 || rank == 17 }
}

struct CardFace: View {
    let card: PlayingCard
    var faceUp = true
    var selected = false
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 5).fill(faceUp ? Color.white : ArcadeStyle.purple)
                RoundedRectangle(cornerRadius: 5).stroke(selected ? Color.orange : Color.black.opacity(0.16), lineWidth: selected ? 2.5 : 0.6)
                if faceUp {
                    HStack(alignment: .top, spacing: 1) {
                        Text(card.rankText).font(.system(size: max(11, geometry.size.width * (card.rank >= 16 ? 0.25 : 0.34)), weight: .bold, design: .rounded))
                        if card.rank < 16 { Text(card.symbol).font(.system(size: max(9, geometry.size.width * 0.24))) }
                    }.foregroundStyle(card.red ? Color.red : ArcadeStyle.ink).padding(4)
                    Text(card.rank >= 16 ? "★" : card.symbol)
                        .font(.system(size: geometry.size.width * 0.45)).foregroundStyle(card.red ? Color.red.opacity(0.7) : ArcadeStyle.ink.opacity(0.6))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    RoundedRectangle(cornerRadius: 3).stroke(.white.opacity(0.3), lineWidth: 1).padding(4)
                    Image(systemName: "suit.spade.fill").font(.system(size: geometry.size.width * 0.4)).foregroundStyle(.white.opacity(0.55))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }
}
