import SwiftUI
import UIKit

struct XPCardView: View {
    let card: PlayingCard
    var faceUp = true
    var selected = false
    var back: KlondikeBack = .blue
    var body: some View {
        face.overlay {
            // Keep the same view tree when selection changes so an in-progress
            // click or drag can finish on the original input view.
            face.colorInvert().opacity(selected ? 1 : 0).allowsHitTesting(false)
        }
    }
    private var face: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4).fill(.white)
            if faceUp {
                Image(uiImage: UIImage(named: "klondike_\(card.suit)_\(card.rank)") ?? UIImage()).resizable().interpolation(.high).scaledToFit().padding(3)
            } else { XPCardBack(style: back).padding(3) }
            RoundedRectangle(cornerRadius: 4).stroke(.black, lineWidth: 0.8)
        }
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

struct XPCardBack: View {
    let style: KlondikeBack
    var body: some View {
        Canvas { context, size in
            let base = style == .red ? Color(red: 0.68, green: 0.06, blue: 0.13) : Color(red: 0.08, green: 0.18, blue: 0.66)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(base))
            if style == .landscape {
                context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: size.height * 0.55)), with: .color(Color(red: 0.32, green: 0.64, blue: 0.91)))
                var hill = Path(); hill.move(to: CGPoint(x: 0, y: size.height))
                hill.addLine(to: CGPoint(x: 0, y: size.height * 0.6))
                hill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.5), control: CGPoint(x: size.width * 0.6, y: size.height * 0.1))
                hill.addLine(to: CGPoint(x: size.width, y: size.height)); hill.closeSubpath()
                context.fill(hill, with: .color(Color(red: 0.27, green: 0.61, blue: 0.09)))
            } else {
                let unit = max(4, size.width / 9)
                for row in 0...Int(size.height / unit) {
                    for column in 0...Int(size.width / unit) {
                        let x = CGFloat(column) * unit, y = CGFloat(row) * unit
                        var diamond = Path(); diamond.move(to: CGPoint(x: x, y: y - unit * 0.36))
                        diamond.addLine(to: CGPoint(x: x + unit * 0.36, y: y)); diamond.addLine(to: CGPoint(x: x, y: y + unit * 0.36))
                        diamond.addLine(to: CGPoint(x: x - unit * 0.36, y: y)); diamond.closeSubpath()
                        context.stroke(diamond, with: .color(.white.opacity(0.7)), lineWidth: 0.55)
                    }
                }
            }
            context.stroke(Path(CGRect(x: 1, y: 1, width: size.width - 2, height: size.height - 2)), with: .color(.white), lineWidth: 1)
        }.clipShape(RoundedRectangle(cornerRadius: 2))
    }
}

struct XPButton: View {
    let title: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.system(size: 13)).foregroundStyle(.black).padding(.horizontal, 16).padding(.vertical, 7)
                .background(Color(red: 0.88, green: 0.87, blue: 0.82))
                .overlay {
                    Rectangle().stroke(.white, lineWidth: 2)
                    Rectangle().stroke(.gray, lineWidth: 1).padding(.top, 2).padding(.leading, 2)
                }
        }.buttonStyle(.plain)
    }
}

struct KlondikeVictory: View {
    @State private var start = Date()
    var body: some View {
        TimelineView(.animation) { timeline in
            let elapsed = timeline.date.timeIntervalSince(start)
            Canvas { context, size in
                let width = min(65, size.width / 8), height = width * 1.45
                for index in 0..<52 {
                    let age = elapsed - Double(index) * 0.16
                    guard age >= 0 else { continue }
                    let suit = index % 4, rank = 13 - index / 4
                    let image = context.resolve(Image(uiImage: UIImage(named: "klondike_\(suit)_\(rank)") ?? UIImage()))
                    let velocity = Double(index % 3 + 1) * 65 * (index % 2 == 0 ? 1 : -1)
                    let origin = size.width * (0.5 + CGFloat(suit) * 0.11)
                    for trail in stride(from: 0.0, through: min(age, 0.5), by: 0.08) {
                        let time = age - trail
                        let x = origin + CGFloat(time * velocity)
                        let floor = max(1, size.height - height)
                        let fall = CGFloat(70 * time + 160 * time * time).truncatingRemainder(dividingBy: floor * 2)
                        let y = fall < floor ? fall : floor * 2 - fall
                        guard x + width > 0, x < size.width else { continue }
                        let rect = CGRect(x: x, y: y, width: width, height: height)
                        context.opacity = trail == 0 ? 1 : 0.3
                        context.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(.white))
                        context.draw(image, in: rect.insetBy(dx: 2, dy: 2))
                    }
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}
