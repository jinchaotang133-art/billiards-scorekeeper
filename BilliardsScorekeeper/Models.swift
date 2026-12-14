import Foundation

enum GameMode: String, CaseIterable, Codable, Identifiable {
    case chinese8 = "中式八球"
    case chase2 = "追分两人"
    case chase3 = "追分三人"
    case generic = "通用记分"

    var id: String { rawValue }
    var playerCount: Int {
        switch self {
        case .chinese8, .chase2: return 2
        case .chase3: return 3
        case .generic: return 4
        }
    }
    var subtitle: String {
        switch self {
        case .chinese8: return "两人 · 局分"
        case .chase2: return "两人 · 14710"
        case .chase3: return "三人 · 14710"
        case .generic: return "2-4人 · 手动加减"
        }
    }
}

struct PlayerState: Codable, Equatable, Identifiable {
    var id: Int
    var score: Int = 0          // 追分/通用分数
    var racks: Int = 0          // 中八胜局
    var breakClear: Int = 0     // 炸清
    var runOut: Int = 0         // 接清
    var normalWin: Int = 0      // 普胜/黑8胜
    var smallGold: Int = 0
    var bigGold: Int = 0
    var goldenNine: Int = 0
    var fouls: Int = 0
}

struct ScoreSettings: Codable, Equatable {
    var targetRacks: Int = 5
    var normalPoints: Int = 4
    var smallGoldPoints: Int = 7
    var bigGoldPoints: Int = 10
    var goldenNinePoints: Int = 4
    var foulPoints: Int = 1
    var soundEnabled: Bool = true
    var speechEnabled: Bool = true
    var hapticsEnabled: Bool = true
}

struct HistoryEntry: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    var date: Date = Date()
    var mode: String
    var text: String
}

/// 可持久化的全部状态
struct PersistedState: Codable, Equatable {
    var names: [String] = ["玩家一", "玩家二", "玩家三", "玩家四"]
    var mode: GameMode = .chinese8
    var playersByMode: [String: [PlayerState]] = [:]
    var settings: ScoreSettings = ScoreSettings()
    var history: [HistoryEntry] = []
    var genericCount: Int = 2
    /// 追分三人出杆顺序（玩家下标），第一个为开球者
    var chase3Order: [Int] = [0, 1, 2]
    var selectedIndex: Int = 0

    func players(for mode: GameMode) -> [PlayerState] {
        if let saved = playersByMode[mode.rawValue], saved.count == mode.playerCount {
            return saved
        }
        return (0..<mode.playerCount).map { PlayerState(id: $0) }
    }
}
