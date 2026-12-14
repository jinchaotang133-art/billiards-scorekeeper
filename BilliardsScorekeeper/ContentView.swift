import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: ScoreStore
    @State private var showSettings = false
    @State private var showHistory = false
    @State private var showRules = false
    @State private var confirmResetAll = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    modePicker
                    if let champion = store.chinese8Champion {
                        Text("🏆 \(store.name(champion)) 已达到 \(store.settings.targetRacks) 局，赢下整场！")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(12)
                            .background(Color.yellow.opacity(0.25), in: RoundedRectangle(cornerRadius: 14))
                    }
                    playerGrid
                    actionPanel
                    recentHistory
                }
                .padding()
            }
            .navigationTitle("台球计分器")
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button { store.undo() } label: { Label("撤销", systemImage: "arrow.uturn.backward") }
                        .disabled(!store.canUndo)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { showHistory = true } label: { Image(systemName: "list.bullet.rectangle") }
                    Button { showRules = true } label: { Image(systemName: "book") }
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                    Menu {
                        Button("重置当前模式比分", role: .destructive) { store.resetCurrentMode() }
                        Button("重开整场（全部清零）", role: .destructive) { confirmResetAll = true }
                    } label: { Image(systemName: "arrow.counterclockwise") }
                }
            }
            .confirmationDialog("确定重开整场？所有模式比分和历史都会清零，名字和设置保留。",
                                isPresented: $confirmResetAll, titleVisibility: .visible) {
                Button("重开整场", role: .destructive) { store.resetAll() }
                Button("取消", role: .cancel) {}
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showHistory) { HistoryView() }
            .sheet(isPresented: $showRules) { RulesView() }
        }
    }

    // MARK: 模式切换
    private var modePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(GameMode.allCases) { mode in
                    Button {
                        store.selectMode(mode)
                    } label: {
                        VStack(spacing: 2) {
                            Text(mode.rawValue).font(.headline)
                            Text(mode.subtitle).font(.caption)
                        }
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .foregroundStyle(store.mode == mode ? Color.white : Color.primary)
                        .background(store.mode == mode ? Color.green : Color.gray.opacity(0.15),
                                    in: RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: 玩家卡片
    private var playerGrid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
            ForEach(Array(store.players.enumerated()), id: \.offset) { index, player in
                Button { store.select(index) } label: {
                    VStack(spacing: 6) {
                        HStack {
                            Text(store.name(index))
                                .font(.title3.bold())
                                .lineLimit(1)
                            if store.mode == .chase3 {
                                Text(orderLabel(index))
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 6).padding(.vertical, 2)
                                    .background(Color.green.opacity(0.2), in: Capsule())
                            }
                        }
                        Text(mainScore(player))
                            .font(.system(size: 64, weight: .heavy, design: .rounded))
                            .minimumScaleFactor(0.5)
                            .lineLimit(1)
                        Text(detailLine(player))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14).padding(.horizontal, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 18)
                            .fill(store.selectedIndex == index ? Color.green.opacity(0.16) : Color.gray.opacity(0.08))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(store.selectedIndex == index ? Color.green : Color.clear, lineWidth: 3)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func orderLabel(_ index: Int) -> String {
        guard let pos = store.chase3Order.firstIndex(of: index) else { return "" }
        return ["开球", "下家", "末家"][pos]
    }

    private func mainScore(_ player: PlayerState) -> String {
        store.mode == .chinese8 ? "\(player.racks)" : "\(player.score)"
    }

    private func detailLine(_ player: PlayerState) -> String {
        switch store.mode {
        case .chinese8:
            return "炸清 \(player.breakClear) · 接清 \(player.runOut)\n普胜 \(player.normalWin) · 犯规 \(player.fouls)"
        case .chase2, .chase3:
            return "普胜 \(player.normalWin) · 小金 \(player.smallGold)\n大金 \(player.bigGold) · 黄金九 \(player.goldenNine) · 犯规 \(player.fouls)"
        case .generic:
            return "点下方按钮加减分"
        }
    }

    // MARK: 操作区
    @ViewBuilder
    private var actionPanel: some View {
        let selected = store.selectedIndex
        VStack(alignment: .leading, spacing: 10) {
            Text(actionTitle(selected: selected))
                .font(.headline)
            switch store.mode {
            case .chinese8:
                HStack(spacing: 10) {
                    bigButton("炸清", color: .orange) { store.chinese8Win(player: selected, kind: .breakClear) }
                    bigButton("接清", color: .teal) { store.chinese8Win(player: selected, kind: .runOut) }
                    bigButton("普胜", color: .green) { store.chinese8Win(player: selected, kind: .normal) }
                }
                HStack(spacing: 10) {
                    bigButton("\(store.name(selected)) 犯规", color: .red) { store.chinese8Foul(player: selected) }
                    Stepper("目标局数 \(store.settings.targetRacks)",
                            value: Binding(get: { store.settings.targetRacks },
                                           set: { v in store.updateSettings { $0.targetRacks = min(99, max(1, v)) } }),
                            in: 1...99)
                        .padding(.horizontal, 8)
                }
            case .chase2, .chase3:
                HStack(spacing: 10) {
                    bigButton("普胜 +\(store.settings.normalPoints)", color: .green) {
                        store.chaseEvent(player: selected, event: .normal)
                    }
                    bigButton("小金 +\(store.settings.smallGoldPoints)", color: .orange) {
                        store.chaseEvent(player: selected, event: .smallGold)
                    }
                }
                HStack(spacing: 10) {
                    bigButton("大金 +\(store.mode == .chase3 ? store.settings.bigGoldPoints * 2 : store.settings.bigGoldPoints)",
                              color: .purple) {
                        store.chaseEvent(player: selected, event: .bigGold)
                    }
                    bigButton("黄金九 +\(store.mode == .chase3 ? store.settings.goldenNinePoints * 2 : store.settings.goldenNinePoints)",
                              color: .yellow) {
                        store.chaseEvent(player: selected, event: .goldenNine)
                    }
                }
                bigButton("\(store.name(selected)) 犯规 -\(store.settings.foulPoints)", color: .red) {
                    store.chaseEvent(player: selected, event: .foul)
                }
                if store.mode == .chase3 {
                    Text("出杆顺序：\(store.chase3Order.map { store.name($0) }.joined(separator: " → "))（\(store.name(selected)) 的上家是 \(store.name(store.upstream(of: selected)))）")
                        .font(.subheadline).foregroundStyle(.secondary)
                    HStack(spacing: 10) {
                        bigButton("设为开球者", color: .blue) { store.setBreaker(selected) }
                        bigButton("与下一位换序", color: .gray) { store.swapWithNext(selected) }
                    }
                }
            case .generic:
                Picker("人数", selection: Binding(get: { store.genericCount },
                                                  set: { store.setGenericCount($0) })) {
                    ForEach(2...4, id: \.self) { Text("\($0) 人").tag($0) }
                }
                .pickerStyle(.segmented)
                HStack(spacing: 10) {
                    bigButton("+1", color: .green) { store.genericAdjust(player: selected, delta: 1) }
                    bigButton("+5", color: .teal) { store.genericAdjust(player: selected, delta: 5) }
                    bigButton("-1", color: .red) { store.genericAdjust(player: selected, delta: -1) }
                    bigButton("-5", color: .orange) { store.genericAdjust(player: selected, delta: -5) }
                }
            }
        }
        .padding()
        .background(Color.gray.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
    }

    private func actionTitle(selected: Int) -> String {
        switch store.mode {
        case .chinese8: return "先点选胜者，再点胜法（当前：\(store.name(selected))）"
        case .chase2: return "先点选赢家/犯规者，再点事件（当前：\(store.name(selected))）"
        case .chase3: return "先点选赢家/犯规者，再点事件（当前：\(store.name(selected))）"
        case .generic: return "给 \(store.name(selected)) 加减分"
        }
    }

    private func bigButton(_ title: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.title3.bold())
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(color, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }

    // MARK: 最近流水
    private var recentHistory: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("最近记录").font(.headline)
            if store.history.isEmpty {
                Text("暂无记录，点上面的按钮开始记分。")
                    .foregroundStyle(.secondary).font(.subheadline)
            } else {
                ForEach(store.history.prefix(8)) { entry in
                    HStack(alignment: .top) {
                        Text(entry.mode).font(.caption.bold())
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Color.green.opacity(0.15), in: Capsule())
                        Text(entry.text).font(.subheadline)
                        Spacer()
                        Text(entry.date, style: .time).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.gray.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
    }
}

// MARK: - 设置
struct SettingsView: View {
    @EnvironmentObject private var store: ScoreStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("玩家名字（自动保存）") {
                    ForEach(0..<4, id: \.self) { index in
                        TextField("玩家\(index + 1)", text: Binding(
                            get: { store.names[index] },
                            set: { store.setName($0, at: index) }
                        ))
                    }
                }
                Section("追分分值（默认 14710，可改）") {
                    stepper("普胜", \.normalPoints)
                    stepper("小金", \.smallGoldPoints)
                    stepper("大金", \.bigGoldPoints)
                    stepper("黄金九", \.goldenNinePoints)
                    stepper("犯规", \.foulPoints)
                }
                Section("中式八球") {
                    stepper("目标局数", \.targetRacks)
                }
                Section("声音") {
                    Toggle("音效", isOn: binding(\.soundEnabled))
                    Toggle("语音播报（恭喜小金/大金）", isOn: binding(\.speechEnabled))
                    Toggle("震动", isOn: binding(\.hapticsEnabled))
                }
            }
            .navigationTitle("设置")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private func stepper(_ title: String, _ keyPath: WritableKeyPath<ScoreSettings, Int>) -> some View {
        Stepper("\(title)：\(store.settings[keyPath: keyPath])",
                value: Binding(get: { store.settings[keyPath: keyPath] },
                               set: { v in store.updateSettings { $0[keyPath: keyPath] = min(99, max(0, v)) } }),
                in: 0...99)
    }

    private func binding(_ keyPath: WritableKeyPath<ScoreSettings, Bool>) -> Binding<Bool> {
        Binding(get: { store.settings[keyPath: keyPath] },
                set: { v in store.updateSettings { $0[keyPath: keyPath] = v } })
    }
}

// MARK: - 历史
struct HistoryView: View {
    @EnvironmentObject private var store: ScoreStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if store.history.isEmpty {
                    Text("暂无记录").foregroundStyle(.secondary)
                }
                ForEach(store.history) { entry in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(entry.text)
                        Text("\(entry.mode) · \(entry.date.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("历史流水")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("清空", role: .destructive) { store.clearHistory() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}

// MARK: - 规则说明
struct RulesView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("各地、各球房规则不同，本应用只是记分工具。开打前请先和球友确认口径，分值都可以在设置里改。")
                        .font(.headline)

                    Group {
                        Text("追分三人（默认 14710 口径）").font(.title3.bold())
                        Text("普胜：赢家 +4，上家 -4。\n小金：赢家 +7，上家 -7。\n大金：赢家 +20，另外两家各 -10。\n黄金九：赢家 +8，另外两家各 -4。\n犯规：本人 -1，上家 +1。\n上家指出杆顺序中排在你前面的人；开球者与顺序可在主界面调整。")
                    }
                    Group {
                        Text("追分两人").font(.title3.bold())
                        Text("默认普胜 4、小金 7、大金 10、黄金九 4、犯规 1，赢家得分、对手扣同等分；犯规者扣分、对手得分。分值可调。")
                    }
                    Group {
                        Text("中式八球").font(.title3.bold())
                        Text("按局分记：炸清、接清、普胜（黑8胜）各记 1 局并分别统计次数，犯规单独计数，目标局数可调。")
                    }
                    Group {
                        Text("参考来源（公开页面）").font(.title3.bold())
                        Link("台球追分规则与民间玩法（AimGeometry）",
                             destination: URL(string: "https://aimgeometry.com/zh/blog/billiards-folk-games/")!)
                        Link("中式八球规则说明（AimGeometry）",
                             destination: URL(string: "https://aimgeometry.com/blog/heyball-rules/")!)
                        Link("台球规则大全（Hi8）",
                             destination: URL(string: "https://hi8.com/g/billiards/guize")!)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
            }
            .navigationTitle("规则说明")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
