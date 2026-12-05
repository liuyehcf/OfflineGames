import SwiftUI

struct ArmyLayoutsView: View {
    @ObservedObject var game: MilitaryGame
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                Section("经典布局") {
                    ForEach(ClassicArmyLayouts.all) { layout in row(layout) }
                }
                Section("我的布局") {
                    if game.savedLayouts.isEmpty { Text("在棋盘交换棋子后，点击「保存布局」。").foregroundStyle(.secondary) }
                    ForEach(game.savedLayouts) { layout in
                        row(layout).swipeActions { Button("删除", role: .destructive) { game.deleteLayout(layout) } }
                    }
                }
            }
            .scrollContentBackground(.hidden).background(QQArmyStyle.table)
            .navigationTitle("布局库").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }.preferredColorScheme(.dark)
    }
    private func row(_ layout: ArmyLayout) -> some View {
        Button { game.applyLayout(layout); dismiss() } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(layout.name).font(.headline).foregroundStyle(.white)
                    Text(layout.summary).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(20), spacing: 2), count: 5), spacing: 2) {
                    ForEach(0..<30) { i in
                        if let kind = layout.cells[i] { ArmyPieceFace(owner: 0, kind: kind).frame(width: 20, height: 16) }
                        else { Circle().stroke(QQArmyStyle.gold.opacity(0.6), lineWidth: 1).frame(width: 16, height: 16) }
                    }
                }.frame(width: 108).accessibilityHidden(true)
            }.padding(.vertical, 6)
        }.buttonStyle(.plain).accessibilityIdentifier("military.layout.\(layout.id)")
    }
}
