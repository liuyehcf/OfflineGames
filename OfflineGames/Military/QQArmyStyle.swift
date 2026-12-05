import SwiftUI

enum ArmyColors {
    // Seats match the classic QQ layout: orange below, green above,
    // blue on the left and purple on the right.
    static let players: [Color] = [Color(red: 0.86, green: 0.46, blue: 0.10), Color(red: 0.58, green: 0.17, blue: 0.66),
                                  Color(red: 0.46, green: 0.64, blue: 0.08), Color(red: 0.08, green: 0.47, blue: 0.67)]
}

enum QQArmyStyle {
    static let table = Color(red: 0.28, green: 0.31, blue: 0.17)
    static let panel = Color(red: 0.22, green: 0.25, blue: 0.12)
    static let border = Color(red: 0.48, green: 0.49, blue: 0.28)
    static let gold = Color(red: 0.92, green: 0.80, blue: 0.42)
    static let names = ["你", "右家 AI", "对家队友", "左家 AI"]
    static func message(_ text: String) -> String {
        var text = text
        for index in 0..<4 { text = text.replacingOccurrences(of: MilitaryGame.playerNames[index], with: names[index]) }
        return text.replacingOccurrences(of: "蓝紫联军", with: "对方联队")
    }
}

struct ArmyPieceFace: View {
    let owner: Int
    let kind: ArmyKind?
    var selected = false
    var body: some View {
        GeometryReader { geometry in
            let color = ArmyColors.players[owner]
            ZStack {
                RoundedRectangle(cornerRadius: 1).fill(LinearGradient(colors: [color.opacity(0.8), color], startPoint: .top, endPoint: .bottom))
                RoundedRectangle(cornerRadius: 1).stroke(.black.opacity(0.5), lineWidth: 0.8)
                Path { path in
                    path.move(to: CGPoint(x: 1, y: geometry.size.height - 1)); path.addLine(to: CGPoint(x: 1, y: 1))
                    path.addLine(to: CGPoint(x: geometry.size.width - 1, y: 1))
                }.stroke(.white.opacity(0.6), lineWidth: 1)
                if let kind {
                    Text(kind.name).font(.system(size: geometry.size.width * 0.38, weight: .bold))
                        .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
                        .shadow(color: .black.opacity(0.45), radius: 0.5, y: 0.5)
                } else {
                    RoundedRectangle(cornerRadius: 1).stroke(.white.opacity(0.15), lineWidth: 0.5).padding(2)
                }
                if selected { Rectangle().stroke(.red, lineWidth: 2) }
            }.shadow(color: .black.opacity(0.35), radius: 0.5, x: 0.5, y: 0.8)
        }.allowsHitTesting(false)
    }
}

struct ArmyPortrait: View {
    let owner: Int
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            func ellipse(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ color: Color) {
                context.fill(Path(ellipseIn: CGRect(x: x * w, y: y * h, width: width * w, height: height * h)), with: .color(color))
            }
            let skin = Color(red: 0.98, green: 0.78, blue: 0.57), uniform = Color(red: 0.22, green: 0.34, blue: 0.16)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(ArmyColors.players[owner].opacity(0.25)))
            ellipse(0.1, 0.7, 0.8, 0.55, uniform)
            ellipse(0.26, 0.28, 0.48, 0.45, skin)
            ellipse(0.24, 0.11, 0.52, 0.29, uniform)
            context.fill(Path(CGRect(x: w * 0.21, y: h * 0.29, width: w * 0.58, height: h * 0.09)), with: .color(uniform))
            ellipse(0.45, 0.22, 0.10, 0.10, .red)
            ellipse(0.37, 0.46, 0.045, 0.04, .black); ellipse(0.58, 0.46, 0.045, 0.04, .black)
            var smile = Path(); smile.move(to: CGPoint(x: w * 0.42, y: h * 0.62))
            smile.addQuadCurve(to: CGPoint(x: w * 0.58, y: h * 0.62), control: CGPoint(x: w * 0.5, y: h * 0.69))
            context.stroke(smile, with: .color(.brown), lineWidth: 1)
            for y: CGFloat in [0.82, 0.91] { ellipse(0.48, y, 0.04, 0.04, .yellow) }
        }.overlay(Rectangle().stroke(ArmyColors.players[owner], lineWidth: 2).allowsHitTesting(false)).accessibilityHidden(true)
    }
}

struct ArmyControl: View {
    let title: String
    var prominent = false
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.system(size: 13, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                .foregroundStyle(prominent ? .white : QQArmyStyle.gold).frame(maxWidth: .infinity, minHeight: 38)
                .background(LinearGradient(colors: prominent ? [Color(red: 0.52, green: 0.61, blue: 0.2), Color(red: 0.28, green: 0.40, blue: 0.08)] : [Color(red: 0.43, green: 0.43, blue: 0.25), QQArmyStyle.panel], startPoint: .top, endPoint: .bottom))
                .overlay(RoundedRectangle(cornerRadius: 3).stroke(QQArmyStyle.border, lineWidth: 1).allowsHitTesting(false))
        }.buttonStyle(.plain)
    }
}

struct ArmyCamouflage: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(QQArmyStyle.panel))
            for i in 0..<22 {
                let x = CGFloat(i) / 22 * size.width, y = CGFloat((i * 7) % 5) / 5 * size.height
                let rect = CGRect(x: x - 15, y: y - 9, width: 40 + CGFloat(i % 3) * 9, height: 22)
                context.fill(Path(roundedRect: rect, cornerRadius: 11), with: .color(i % 2 == 0 ? Color(red: 0.49, green: 0.56, blue: 0.3) : Color(red: 0.33, green: 0.41, blue: 0.19)))
            }
        }.allowsHitTesting(false)
    }
}
