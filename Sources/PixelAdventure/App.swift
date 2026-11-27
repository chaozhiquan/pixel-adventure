import SwiftUI
import AVFoundation
import UIKit

// MARK: - 设置（本地持久化）
final class SettingsStore: ObservableObject {
    @Published var music: Bool { didSet { UserDefaults.standard.set(music, forKey: "set_music") } }
    @Published var sfx: Bool { didSet { UserDefaults.standard.set(sfx, forKey: "set_sfx") } }
    @Published var haptics: Bool { didSet { UserDefaults.standard.set(haptics, forKey: "set_haptics") } }
    @Published var particles: Bool { didSet { UserDefaults.standard.set(particles, forKey: "set_particles") } }

    init() {
        let d = UserDefaults.standard
        music = d.object(forKey: "set_music") as? Bool ?? true
        sfx = d.object(forKey: "set_sfx") as? Bool ?? true
        haptics = d.object(forKey: "set_haptics") as? Bool ?? true
        particles = d.object(forKey: "set_particles") as? Bool ?? true
    }

    func resetDefaults() {
        music = true; sfx = true; haptics = true; particles = true
    }

    var bestWinSeconds: Int { UserDefaults.standard.integer(forKey: "best_win_seconds") }
    func recordWin(seconds: Int) {
        let cur = bestWinSeconds
        if cur == 0 || seconds < cur { UserDefaults.standard.set(seconds, forKey: "best_win_seconds") }
    }
}

// MARK: - 音频（BGM 循环 + 音效池，全部本地合成音源）
final class AudioManager: ObservableObject {
    private var bgmPlayer: AVAudioPlayer?
    private var sfxPlayers: [String: AVAudioPlayer] = [:]
    weak var settings: SettingsStore?

    private func url(_ name: String) -> URL? { Bundle.module.url(forResource: name, withExtension: "wav") }

    func startBGM() {
        guard settings?.music ?? true else { return }
        if bgmPlayer == nil, let u = url("bgm") {
            bgmPlayer = try? AVAudioPlayer(contentsOf: u)
            bgmPlayer?.numberOfLoops = -1
            bgmPlayer?.volume = 0.55
        }
        bgmPlayer?.play()
    }

    func stopBGM() { bgmPlayer?.stop(); bgmPlayer?.currentTime = 0 }

    func applyMusicSetting() {
        if settings?.music ?? true { startBGM() } else { bgmPlayer?.pause() }
    }

    func playSFX(_ name: String) {
        guard settings?.sfx ?? true else { return }
        if sfxPlayers[name] == nil, let u = url(name) {
            sfxPlayers[name] = try? AVAudioPlayer(contentsOf: u)
        }
        guard let p = sfxPlayers[name] else { return }
        p.currentTime = 0
        p.play()
    }

    func hapticLight() {
        guard settings?.haptics ?? true else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func hapticDamage() {
        guard settings?.haptics ?? true else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }
}

// MARK: - 游戏会话（重开一局时整体重建）
final class GameSession: ObservableObject {
    @Published var bridge: GameBridge
    @Published var scene: GameScene

    init(settings: SettingsStore, audio: AudioManager) {
        let b = GameBridge()
        b.audio = audio
        b.settings = settings
        bridge = b
        scene = GameScene(bridge: b, size: UIScreen.main.bounds.size)
    }

    func restart(settings: SettingsStore, audio: AudioManager) {
        let b = GameBridge()
        b.audio = audio
        b.settings = settings
        bridge = b
        scene = GameScene(bridge: b, size: UIScreen.main.bounds.size)
    }
}

enum AppScreen { case splash, menu, game }

@main
struct PixelAdventureApp: App {
    @StateObject private var settings = SettingsStore()
    @StateObject private var audio = AudioManager()
    @State private var screen: AppScreen = .splash

    var body: some Scene {
        WindowGroup {
            ZStack {
                switch screen {
                case .splash:
                    SplashView { withAnimation { screen = .menu } }
                case .menu:
                    MenuView(settings: settings) { screen = .game }
                case .game:
                    GameScreen(settings: settings, audio: audio) { screen = .menu }
                }
            }
            .preferredColorScheme(.dark)
            .onAppear { audio.settings = settings }
        }
    }
}

func fmtTime(_ s: Int) -> String { String(format: "%02d:%02d", s / 60, s % 60) }
