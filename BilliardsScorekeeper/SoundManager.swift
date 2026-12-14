import Foundation
import AVFoundation
#if canImport(UIKit)
import UIKit
#endif

/// 程序合成音效 + 中文语音播报，无第三方/版权音频。
final class SoundManager {
    static let shared = SoundManager()
    private var player: AVAudioPlayer?
    private let synthesizer = AVSpeechSynthesizer()

    enum Effect {
        case smallGold, bigGold, goldenNine, normalWin, foul, undo, tap
    }

    func play(_ effect: Effect, settings: ScoreSettings) {
        if settings.hapticsEnabled {
            #if canImport(UIKit)
            let style: UINotificationFeedbackGenerator.FeedbackType
            switch effect {
            case .bigGold, .smallGold, .goldenNine, .normalWin: style = .success
            case .foul: style = .warning
            case .undo, .tap: style = .success
            }
            UINotificationFeedbackGenerator().notificationOccurred(style)
            #endif
        }
        if settings.soundEnabled {
            let notes: [(Double, Double)] // (频率Hz, 时长秒)
            switch effect {
            case .smallGold:  notes = [(880, 0.14), (1174.7, 0.14), (1568, 0.28)]
            case .bigGold:    notes = [(659.3, 0.16), (880, 0.16), (1174.7, 0.16), (1568, 0.22), (2093, 0.45)]
            case .goldenNine: notes = [(1046.5, 0.14), (1318.5, 0.14), (1760, 0.30)]
            case .normalWin:  notes = [(784, 0.12), (1046.5, 0.20)]
            case .foul:       notes = [(220, 0.22), (185, 0.30)]
            case .undo:       notes = [(880, 0.10), (587.3, 0.16)]
            case .tap:        notes = [(1046.5, 0.07)]
            }
            playTones(notes)
        }
        if settings.speechEnabled {
            let text: String?
            switch effect {
            case .smallGold: text = "恭喜小金"
            case .bigGold: text = "恭喜大金"
            case .goldenNine: text = "恭喜黄金九"
            default: text = nil
            }
            if let text {
                // 稍等提示音响起再播报，避免完全重叠
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                    guard let self else { return }
                    let utterance = AVSpeechUtterance(string: text)
                    utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
                    utterance.rate = 0.48
                    utterance.volume = 1.0
                    self.synthesizer.speak(utterance)
                }
            }
        }
    }

    private func playTones(_ notes: [(Double, Double)]) {
        let sampleRate = 44100.0
        var samples: [Int16] = []
        for (freq, duration) in notes {
            let count = Int(sampleRate * duration)
            for i in 0..<count {
                let t = Double(i) / sampleRate
                let envelope = min(1.0, Double(i) / (sampleRate * 0.01)) *
                    max(0.0, 1.0 - Double(i) / Double(count))
                let value = sin(2 * Double.pi * freq * t) * 0.55 * envelope
                samples.append(Int16(max(-1, min(1, value)) * Double(Int16.max)))
            }
            // 音符间小间隔
            samples.append(contentsOf: [Int16](repeating: 0, count: Int(sampleRate * 0.03)))
        }
        let data = wavData(samples: samples, sampleRate: Int(sampleRate))
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            player = try AVAudioPlayer(data: data)
            player?.volume = 1.0
            player?.play()
        } catch {
            // 音效失败不影响记分
        }
    }

    private func wavData(samples: [Int16], sampleRate: Int) -> Data {
        var data = Data()
        let byteCount = samples.count * 2
        func appendString(_ s: String) { data.append(contentsOf: Array(s.utf8)) }
        func appendUInt32(_ v: UInt32) { var x = v.littleEndian; data.append(Data(bytes: &x, count: 4)) }
        func appendUInt16(_ v: UInt16) { var x = v.littleEndian; data.append(Data(bytes: &x, count: 2)) }
        appendString("RIFF"); appendUInt32(UInt32(36 + byteCount)); appendString("WAVE")
        appendString("fmt "); appendUInt32(16); appendUInt16(1); appendUInt16(1)
        appendUInt32(UInt32(sampleRate)); appendUInt32(UInt32(sampleRate * 2))
        appendUInt16(2); appendUInt16(16)
        appendString("data"); appendUInt32(UInt32(byteCount))
        for s in samples { var x = s.littleEndian; data.append(Data(bytes: &x, count: 2)) }
        return data
    }
}
