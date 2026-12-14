import Foundation

@MainActor
final class ScoreStore: ObservableObject {
    @Published private(set) var state: PersistedState {
        didSet { save() }
    }
    @Published private(set) var canUndo = false
    private var undoStack: [PersistedState] = []
    private let defaultsKey = "billiards-scorekeeper-state-v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let decoded = try? JSONDecoder().decode(PersistedState.self, from: data) {
            state = decoded
        } else {
            state = PersistedState()
        }
        normalize()
    }

    // MARK: - 读取
    var mode: GameMode { state.mode }
    var settings: ScoreSettings { state.settings }
    var names: [String] { state.names }
    var history: [HistoryEntry] { state.history }
    var genericCount: Int { state.genericCount }
    var chase3Order: [Int] { state.chase3Order }
    var selectedIndex: Int { min(state.selectedIndex, visibleCount - 1) }

    var visibleCount: Int {
        mode == .generic ? state.genericCount : mode.playerCount
    }

    var players: [PlayerState] {
        Array(state.players(for: mode).prefix(visibleCount))
    }

    func name(_ index: Int) -> String {
        let raw = index < state.names.count ? state.names[index] : ""
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "玩家\(index + 1)" : trimmed
    }

    /// 追分三人：某玩家的上家（出杆顺序中排在他前面的人）
    func upstream(of index: Int) -> Int {
        let order = state.chase3Order
        guard let pos = order.firstIndex(of: index) else { return (index + 2) % 3 }
        return order[(pos + order.count - 1) % order.count]
    }

    var chinese8Champion: Int? {
        guard mode == .chinese8 else { return nil }
        return players.firstIndex { $0.racks >= state.settings.targetRacks }
    }

    // MARK: - 基础操作
    func selectMode(_ newMode: GameMode) {
        guard newMode != state.mode else { return }
        pushUndo()
        state.mode = newMode
        state.selectedIndex = 0
        normalize()
    }

    func select(_ index: Int) {
        state.selectedIndex = index
    }

    func setName(_ name: String, at index: Int) {
        guard state.names.indices.contains(index) else { return }
        state.names[index] = name
    }

    func updateSettings(_ mutate: (inout ScoreSettings) -> Void) {
        mutate(&state.settings)
    }

    func setGenericCount(_ count: Int) {
        pushUndo()
        state.genericCount = min(4, max(2, count))
        if state.selectedIndex >= state.genericCount { state.selectedIndex = 0 }
    }

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        state = previous
        canUndo = !undoStack.isEmpty
        SoundManager.shared.play(.undo, settings: state.settings)
    }

    func resetCurrentMode() {
        pushUndo()
        state.playersByMode[state.mode.rawValue] =
            (0..<state.mode.playerCount).map { PlayerState(id: $0) }
        addHistory("重置\(state.mode.rawValue)比分")
        SoundManager.shared.play(.undo, settings: state.settings)
    }

    func resetAll() {
        pushUndo()
        state.playersByMode = [:]
        state.history = []
        addHistory("重开整场，全部比分清零")
        SoundManager.shared.play(.undo, settings: state.settings)
    }

    func clearHistory() {
        state.history = []
    }

    // MARK: - 中式八球
    enum RackWin { case breakClear, runOut, normal }

    func chinese8Win(player index: Int, kind: RackWin) {
        mutatePlayers { players in
            players[index].racks += 1
            switch kind {
            case .breakClear: players[index].breakClear += 1
            case .runOut: players[index].runOut += 1
            case .normal: players[index].normalWin += 1
            }
        }
        let label: String
        switch kind {
        case .breakClear: label = "炸清"
        case .runOut: label = "接清"
        case .normal: label = "普胜（黑8胜）"
        }
        addHistory("\(name(index)) \(label)，局分 \(players[index].racks)")
        SoundManager.shared.play(kind == .normal ? .normalWin : .smallGold, settings: state.settings)
    }

    func chinese8Foul(player index: Int) {
        mutatePlayers { $0[index].fouls += 1 }
        addHistory("\(name(index)) 犯规（累计 \(players[index].fouls) 次）")
        SoundManager.shared.play(.foul, settings: state.settings)
    }

    // MARK: - 追分（两人/三人共用入口）
    enum ChaseEvent { case normal, smallGold, bigGold, goldenNine, foul }

    func chaseEvent(player index: Int, event: ChaseEvent) {
        let s = state.settings
        let deltas: [Int: Int]
        let label: String
        let effect: SoundManager.Effect
        if mode == .chase2 {
            let other = 1 - index
            switch event {
            case .normal:
                deltas = [index: s.normalPoints, other: -s.normalPoints]; label = "普胜"; effect = .normalWin
            case .smallGold:
                deltas = [index: s.smallGoldPoints, other: -s.smallGoldPoints]; label = "小金"; effect = .smallGold
            case .bigGold:
                deltas = [index: s.bigGoldPoints, other: -s.bigGoldPoints]; label = "大金"; effect = .bigGold
            case .goldenNine:
                deltas = [index: s.goldenNinePoints, other: -s.goldenNinePoints]; label = "黄金九"; effect = .goldenNine
            case .foul:
                deltas = [index: -s.foulPoints, other: s.foulPoints]; label = "犯规"; effect = .foul
            }
        } else { // chase3，14710 口径
            let up = upstream(of: index)
            let others = [0, 1, 2].filter { $0 != index }
            switch event {
            case .normal:
                deltas = [index: s.normalPoints, up: -s.normalPoints]; label = "普胜"; effect = .normalWin
            case .smallGold:
                deltas = [index: s.smallGoldPoints, up: -s.smallGoldPoints]; label = "小金"; effect = .smallGold
            case .bigGold:
                var d = [index: s.bigGoldPoints * 2]
                others.forEach { d[$0] = -s.bigGoldPoints }
                deltas = d; label = "大金"; effect = .bigGold
            case .goldenNine:
                var d = [index: s.goldenNinePoints * 2]
                others.forEach { d[$0] = -s.goldenNinePoints }
                deltas = d; label = "黄金九"; effect = .goldenNine
            case .foul:
                deltas = [index: -s.foulPoints, up: s.foulPoints]; label = "犯规"; effect = .foul
            }
        }
        mutatePlayers { players in
            for (i, delta) in deltas { players[i].score += delta }
            switch event {
            case .normal: players[index].normalWin += 1
            case .smallGold: players[index].smallGold += 1
            case .bigGold: players[index].bigGold += 1
            case .goldenNine: players[index].goldenNine += 1
            case .foul: players[index].fouls += 1
            }
        }
        // 三人普胜/小金后换序：胜者开球，被吃的上家第二，剩下的人末家；大金/黄金九/犯规顺序不变
        if mode == .chase3 && (event == .normal || event == .smallGold) {
            let paid = upstream(of: index)
            let third = [0, 1, 2].first { $0 != index && $0 != paid } ?? index
            state.chase3Order = [index, paid, third]
        }
        var detail = deltas.sorted { $0.key < $1.key }
            .map { "\(name($0.key)) \($0.value >= 0 ? "+" : "")\($0.value)" }
            .joined(separator: "，")
        if mode == .chase3 {
            detail += "，顺序 " + state.chase3Order.map { name($0) }.joined(separator: "→")
        }
        addHistory("\(name(index)) \(label)：\(detail)")
        SoundManager.shared.play(effect, settings: state.settings)
    }

    /// 追分三人：把选中玩家设为开球者（顺序第一位）
    func setBreaker(_ index: Int) {
        pushUndo()
        var order = state.chase3Order
        guard let pos = order.firstIndex(of: index) else { return }
        order = Array(order[pos...] + order[..<pos])
        state.chase3Order = order
        addHistory("开球顺序改为：\(order.map { name($0) }.joined(separator: " → "))")
    }

    /// 追分三人：交换选中玩家与下一位的顺序
    func swapWithNext(_ index: Int) {
        pushUndo()
        var order = state.chase3Order
        guard let pos = order.firstIndex(of: index) else { return }
        order.swapAt(pos, (pos + 1) % order.count)
        state.chase3Order = order
        addHistory("出杆顺序改为：\(order.map { name($0) }.joined(separator: " → "))")
    }

    // MARK: - 通用记分
    func genericAdjust(player index: Int, delta: Int) {
        mutatePlayers { $0[index].score += delta }
        addHistory("\(name(index)) \(delta >= 0 ? "+" : "")\(delta) 分，总分 \(players[index].score)")
        SoundManager.shared.play(delta >= 0 ? .tap : .foul, settings: state.settings)
    }

    // MARK: - 内部
    private func mutatePlayers(_ mutate: (inout [PlayerState]) -> Void) {
        pushUndo()
        var list = state.players(for: state.mode)
        mutate(&list)
        state.playersByMode[state.mode.rawValue] = list
    }

    private func addHistory(_ text: String) {
        state.history.insert(HistoryEntry(mode: state.mode.rawValue, text: text), at: 0)
        if state.history.count > 300 {
            state.history = Array(state.history.prefix(300))
        }
    }

    private func pushUndo() {
        undoStack.append(state)
        if undoStack.count > 100 { undoStack.removeFirst() }
        canUndo = true
    }

    private func normalize() {
        while state.names.count < 4 { state.names.append("玩家\(state.names.count + 1)") }
        if Set(state.chase3Order) != Set([0, 1, 2]) { state.chase3Order = [0, 1, 2] }
        state.genericCount = min(4, max(2, state.genericCount))
        if state.selectedIndex < 0 || state.selectedIndex >= visibleCount {
            state.selectedIndex = 0
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }
}
