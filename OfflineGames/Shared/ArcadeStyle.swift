import SwiftUI
import UIKit

enum ArcadeStyle {
    static let background = Color(red: 0.96, green: 0.95, blue: 0.92)
    static let ink = Color(red: 0.13, green: 0.15, blue: 0.22)
    static let purple = Color(red: 0.40, green: 0.32, blue: 0.83)
    static let green = Color(red: 0.12, green: 0.48, blue: 0.39)
    static let orange = Color(red: 0.86, green: 0.37, blue: 0.19)

    static func feedback(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        guard UserDefaults.standard.object(forKey: "haptics") as? Bool ?? true else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    static func clock(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}

enum LocalSave {
    static func read<T: Decodable>(_ type: T.Type, key: String, defaults: UserDefaults = .standard) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    static func write<T: Encodable>(_ value: T, key: String, defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }
}

struct ArcadeButton: View {
    let title: String
    let icon: String
    var tint: Color = ArcadeStyle.purple
    var compact = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if compact { Label(title, systemImage: icon).font(.system(size: 11, weight: .semibold)) }
                else {
                    VStack(spacing: 6) {
                        Image(systemName: icon).font(.title3)
                        Text(title).font(.caption.weight(.semibold))
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: compact ? 44 : 56)
            .foregroundStyle(tint)
            .background(tint.opacity(0.09), in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

struct StatPill: View {
    let label: String
    let value: String
    var tint: Color = ArcadeStyle.purple

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.system(.title3, design: .rounded, weight: .bold)).monospacedDigit().foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.white.opacity(0.8), in: RoundedRectangle(cornerRadius: 16))
    }
}

struct RulesSheet: View {
    let title: String
    let rules: [String]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    ForEach(Array(rules.enumerated()), id: \.offset) { index, rule in
                        HStack(alignment: .top, spacing: 12) {
                            Text("\(index + 1)").font(.headline).foregroundStyle(ArcadeStyle.purple)
                            Text(rule).font(.body).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }.padding(24)
            }
            .background(ArcadeStyle.background)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
