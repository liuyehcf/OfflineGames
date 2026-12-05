import SwiftUI

struct DoudizhuAvatar: View {
    let landlord: Bool?
    var player = 0
    var active = false
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let skin = Color(red: 1, green: 0.78, blue: 0.58), hair = Color(red: 0.24, green: 0.15, blue: 0.12)
            let shirt = landlord == true ? Color(red: 0.74, green: 0.22, blue: 0.18) : player == 1 ? Color(red: 0.22, green: 0.48, blue: 0.75) : ArcadeStyle.green
            func ellipse(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ color: Color) {
                context.fill(Path(ellipseIn: CGRect(x: x * w, y: y * h, width: width * w, height: height * h)), with: .color(color))
            }
            func rect(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ color: Color, radius: CGFloat = 0) {
                context.fill(Path(roundedRect: CGRect(x: x * w, y: y * h, width: width * w, height: height * h), cornerRadius: radius * w), with: .color(color))
            }
            ellipse(0, 0, 1, 1, landlord == true ? Color(red: 1, green: 0.87, blue: 0.57) : Color(red: 0.77, green: 0.88, blue: 0.88))
            ellipse(0.13, 0.72, 0.74, 0.58, shirt)
            rect(0.43, 0.63, 0.14, 0.18, skin, radius: 0.04)
            ellipse(0.25, 0.41, 0.12, 0.18, skin); ellipse(0.63, 0.41, 0.12, 0.18, skin)
            ellipse(0.29, 0.26, 0.42, 0.47, skin)
            ellipse(0.28, 0.19, 0.44, 0.21, hair)
            if landlord == true {
                rect(0.28, 0.05, 0.44, 0.28, Color(red: 0.2, green: 0.18, blue: 0.2), radius: 0.07)
                rect(0.27, 0.23, 0.46, 0.055, .yellow)
                ellipse(0.14, 0.27, 0.72, 0.09, Color(red: 0.2, green: 0.18, blue: 0.2))
                ellipse(0.34, 0.58, 0.17, 0.065, hair); ellipse(0.49, 0.58, 0.17, 0.065, hair)
                for y: CGFloat in [0.82, 0.91] { ellipse(0.48, y, 0.04, 0.04, .yellow) }
            } else {
                ellipse(0.27, 0.09, 0.46, 0.23, landlord == nil ? Color.gray : Color(red: 0.93, green: 0.73, blue: 0.3))
                ellipse(0.12, 0.25, 0.76, 0.1, landlord == nil ? Color.gray : Color(red: 0.93, green: 0.73, blue: 0.3))
            }
            ellipse(0.39, 0.46, 0.045, 0.055, hair); ellipse(0.565, 0.46, 0.045, 0.055, hair)
            ellipse(0.32, 0.54, 0.09, 0.05, .pink.opacity(0.4)); ellipse(0.59, 0.54, 0.09, 0.05, .pink.opacity(0.4))
            var smile = Path(); smile.move(to: CGPoint(x: w * 0.43, y: h * 0.65))
            smile.addQuadCurve(to: CGPoint(x: w * 0.57, y: h * 0.65), control: CGPoint(x: w * 0.5, y: h * 0.7))
            context.stroke(smile, with: .color(hair), lineWidth: max(1, w * 0.018))
        }.clipShape(Circle())
            .overlay(Circle().stroke(active ? Color.orange : .white.opacity(0.8), lineWidth: active ? 3 : 2))
            .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
            .accessibilityLabel(landlord == true ? "地主头像" : landlord == false ? "农民头像" : "等待身份")
    }
}
