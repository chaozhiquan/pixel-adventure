import SwiftUI
import SpriteKit

// MARK: - 像素风按钮
struct ChunkyButton: View {
    var title: String
    var color: Color
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 18, weight: .black))
                .foregroundColor(.white)
                .frame(maxWidth: 280)
                .padding(.vertical, 13)
                .background(color)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.black, lineWidth: 2.5))
                .shadow(color: .black.opacity(0.35), radius: 0, x: 0, y: 4)
        }
    }
}

private func starPos(_ i: Int) -> CGPoint {
    CGPoint(x: CGFloat((i * 37 + 13) % 100) / 100, y: CGFloat((i * 53 + 7) % 100) / 100)
}

// MARK: - 开屏
struct SplashView: View {
    var onDone: () -> Void
    @State private var done = false
    @State private var blink = false

    private func go() {
        guard !done else { return }
        done = true
        onDone()
    }

    var body: some View {
        ZStack {
            Color(red: 0.04, green: 0.06, blue: 0.13).ignoresSafeArea()
            ForEach(0..<40, id: \.self) { i in
                GeometryReader { geo in
                    Rectangle()
                        .fill(Color.white.opacity(i % 3 == 0 ? 0.9 : 0.4))
                        .frame(width: 3, height: 3)
                        .position(x: starPos(i).x * geo.size.width, y: starPos(i).y * geo.size.height * 0.7)
                }
            }
            VStack(spacing: 14) {
                Image(uiImage: HeroArt.uiImage(px: 9))
                    .interpolation(.none)
                    .resizable()
                    .frame(width: 128, height: 128)
                Text("像素大冒险")
                    .font(.system(size: 42, weight: .black))
                    .foregroundColor(Color(red: 1, green: 0.85, blue: 0.3))
                    .shadow(color: .black, radius: 0, x: 3, y: 3)
                Text("潮 之 圈 工 作 室")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white.opacity(0.65))
                Text("加载中…")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(blink ? 0.9 : 0.3))
                    .padding(.top, 26)
            }
        }
        .onTapGesture { go() }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.5).repeatForever()) { blink = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.9) { go() }
        }
    }
}

// MARK: - 主界面
struct MenuView: View {
    @ObservedObject var settings: SettingsStore
    var onStart: () -> Void
    @State private var showSettings = false
    @State private var showHowTo = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.05, green: 0.1, blue: 0.22), Color(red: 0.09, green: 0.23, blue: 0.35)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            ForEach(0..<36, id: \.self) { i in
                GeometryReader { geo in
                    Rectangle()
                        .fill(Color.white.opacity(0.5))
                        .frame(width: 3, height: 3)
                        .position(x: starPos(i).x * geo.size.width, y: starPos(i).y * geo.size.height * 0.55)
                }
            }
            VStack { Spacer(); Rectangle().fill(Color(red: 0.35, green: 0.62, blue: 0.27)).frame(height: 54) }
                .ignoresSafeArea(edges: .bottom)

            VStack(spacing: 16) {
                Spacer()
                Image(uiImage: HeroArt.uiImage(px: 11))
                    .interpolation(.none)
                    .resizable()
                    .frame(width: 150, height: 150)
                Text("像素大冒险")
                    .font(.system(size: 44, weight: .black))
                    .foregroundColor(Color(red: 1, green: 0.85, blue: 0.3))
                    .shadow(color: .black, radius: 0, x: 3, y: 3)
                Text("开放世界 · 收集宝石 · 大战史莱姆")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white.opacity(0.8))
                if settings.bestWinSeconds > 0 {
                    Text("最佳通关记录：\(fmtTime(settings.bestWinSeconds))")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Color(red: 0.4, green: 0.95, blue: 0.95))
                }
                Spacer()
                VStack(spacing: 12) {
                    ChunkyButton(title: "开始冒险", color: Color(red: 0.25, green: 0.68, blue: 0.3)) { onStart() }
                    ChunkyButton(title: "设置", color: Color(red: 0.2, green: 0.45, blue: 0.85)) { showSettings = true }
                    ChunkyButton(title: "玩法说明", color: Color(red: 0.45, green: 0.5, blue: 0.6)) { showHowTo = true }
                }
                Text("潮之圈工作室出品")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.55))
                    .padding(.bottom, 8)
                Spacer().frame(height: 30)
            }
            .padding(.horizontal, 24)
        }
        .sheet(isPresented: $showSettings) { SettingsView(settings: settings) }
        .sheet(isPresented: $showHowTo) { HowToView() }
    }
}

// MARK: - 设置
struct SettingsView: View {
    @ObservedObject var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("声音与反馈") {
                    Toggle("背景音乐", isOn: $settings.music)
                    Toggle("音效", isOn: $settings.sfx)
                    Toggle("震动反馈", isOn: $settings.haptics)
                }
                Section("画面") {
                    Toggle("粒子特效", isOn: $settings.particles)
                }
                Section {
                    Button("恢复默认设置", role: .destructive) { settings.resetDefaults() }
                }
                Section("关于") {
                    Text("像素大冒险 v1.0 · 潮之圈工作室")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }
}

// MARK: - 玩法说明
struct HowToView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("你是一名小小冒险家，来到一片开放的像素大陆。")
                Text("· 左下角摇杆移动，右下角按钮挥剑")
                Text("· 收集散落在世界各处的 8 颗宝石，全部集齐就获胜")
                Text("· 绿色史莱姆会追你，碰到你就掉一颗心；你有 5 颗心")
                Text("· 挥剑两下能打倒一只史莱姆，它可能掉金币")
                Text("· 右上角小地图：白点是你，青点是宝石，红点是史莱姆")
                Text("· 村庄附近相对安全，宝石都在远方，出发吧")
                Spacer()
            }
            .font(.system(size: 15))
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .navigationTitle("玩法说明")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("知道了") { dismiss() } } }
        }
    }
}

// MARK: - 游戏画面
struct GameScreen: View {
    let settings: SettingsStore
    let audio: AudioManager
    var onExit: () -> Void
    @StateObject private var session: GameSession

    init(settings: SettingsStore, audio: AudioManager, onExit: @escaping () -> Void) {
        self.settings = settings
        self.audio = audio
        self.onExit = onExit
        _session = StateObject(wrappedValue: GameSession(settings: settings, audio: audio))
    }

    var body: some View {
        GamePlayView(bridge: session.bridge, scene: session.scene, settings: settings, audio: audio,
                     onRestart: { session.restart(settings: settings, audio: audio) }, onExit: onExit)
            .id(ObjectIdentifier(session.bridge))
    }
}

struct GamePlayView: View {
    @ObservedObject var bridge: GameBridge
    let scene: GameScene
    let settings: SettingsStore
    let audio: AudioManager
    var onRestart: () -> Void
    var onExit: () -> Void

    @State private var paused = false
    @State private var showSettings = false
    @State private var joyOffset = CGSize.zero

    private var scenePaused: Bool { paused || bridge.finished != nil }

    var body: some View {
        ZStack {
            SpriteView(scene: scene, options: [.ignoresSiblingOrder])
                .ignoresSafeArea()

            // 顶部 HUD
            VStack {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 2) {
                            ForEach(0..<bridge.maxHearts, id: \.self) { i in
                                Text("♥")
                                    .font(.system(size: 19))
                                    .foregroundColor(i < bridge.hearts ? .red : .white.opacity(0.3))
                                    .shadow(color: .black.opacity(0.5), radius: 1, x: 1, y: 1)
                            }
                        }
                        HStack(spacing: 12) {
                            Label("\(bridge.gems)/\(bridge.gemsTotal)", systemImage: "diamond.fill")
                                .foregroundColor(Color(red: 0.4, green: 0.95, blue: 0.95))
                            Label("\(bridge.coins)", systemImage: "circle.fill")
                                .foregroundColor(Color(red: 1, green: 0.85, blue: 0.3))
                            Text(fmtTime(bridge.elapsed))
                                .foregroundColor(.white)
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                        }
                        .font(.system(size: 13, weight: .bold))
                        .shadow(color: .black.opacity(0.6), radius: 1, x: 1, y: 1)
                    }
                    Spacer()
                    VStack(spacing: 8) {
                        MinimapView(bridge: bridge)
                        Button {
                            paused = true
                            scene.isPaused = true
                        } label: {
                            Image(systemName: "pause.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 38, height: 38)
                                .background(Color.black.opacity(0.45))
                                .clipShape(Circle())
                        }
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)

            // 底部操作区
            VStack {
                Spacer()
                HStack(alignment: .bottom) {
                    // 虚拟摇杆
                    ZStack {
                        Circle().fill(Color.white.opacity(0.13)).frame(width: 116, height: 116)
                            .overlay(Circle().stroke(Color.white.opacity(0.3), lineWidth: 2))
                        Circle().fill(Color.white.opacity(0.4)).frame(width: 54, height: 54)
                            .offset(joyOffset)
                    }
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { v in
                                let dx = v.translation.width, dy = v.translation.height
                                let len = max(1, hypot(dx, dy))
                                let cl = min(len, 42)
                                let ux = dx / len, uy = dy / len
                                joyOffset = CGSize(width: ux * cl, height: uy * cl)
                                bridge.joy = CGVector(dx: ux * (cl / 42), dy: -uy * (cl / 42))
                            }
                            .onEnded { _ in
                                joyOffset = .zero
                                bridge.joy = .zero
                            }
                    )
                    Spacer()
                    // 攻击按钮
                    Button {
                        bridge.queueAttack()
                        audio.hapticLight()
                    } label: {
                        Image(uiImage: ItemArt.swordImage(px: 4))
                            .interpolation(.none)
                            .resizable()
                            .frame(width: 44, height: 44)
                            .frame(width: 76, height: 76)
                            .background(Color(red: 0.85, green: 0.3, blue: 0.25).opacity(0.9))
                            .clipShape(Circle())
                            .overlay(Circle().stroke(Color.black, lineWidth: 2.5))
                            .shadow(color: .black.opacity(0.35), radius: 0, x: 0, y: 4)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 22)
            }

            if paused && bridge.finished == nil {
                overlayPanel {
                    Text("已暂停").font(.system(size: 24, weight: .black)).foregroundColor(.white)
                    ChunkyButton(title: "继续游戏", color: Color(red: 0.25, green: 0.68, blue: 0.3)) {
                        paused = false
                        scene.isPaused = false
                    }
                    ChunkyButton(title: "设置", color: Color(red: 0.2, green: 0.45, blue: 0.85)) { showSettings = true }
                    ChunkyButton(title: "回主界面", color: Color(red: 0.45, green: 0.5, blue: 0.6)) { onExit() }
                }
            }

            if let win = bridge.finished {
                overlayPanel {
                    Text(win ? "冒险成功！" : "游戏结束")
                        .font(.system(size: 28, weight: .black))
                        .foregroundColor(win ? Color(red: 1, green: 0.85, blue: 0.3) : .white)
                    VStack(spacing: 6) {
                        statRow("用时", fmtTime(bridge.elapsed))
                        statRow("宝石", "\(bridge.gems)/\(bridge.gemsTotal)")
                        statRow("金币", "\(bridge.coins)")
                        statRow("打倒史莱姆", "\(bridge.kills)")
                        if win && settings.bestWinSeconds > 0 {
                            statRow("最佳通关", fmtTime(settings.bestWinSeconds))
                        }
                    }
                    ChunkyButton(title: "再来一局", color: Color(red: 0.25, green: 0.68, blue: 0.3)) { onRestart() }
                    ChunkyButton(title: "回主界面", color: Color(red: 0.45, green: 0.5, blue: 0.6)) { onExit() }
                }
            }
        }
        .sheet(isPresented: $showSettings, onDismiss: { audio.applyMusicSetting() }) {
            SettingsView(settings: settings)
        }
        .onAppear {
            scene.isPaused = false
            audio.startBGM()
        }
        .onDisappear { audio.stopBGM() }
        .onChange(of: bridge.finished) { fin in
            if fin != nil { scene.isPaused = true }
        }
    }

    private func statRow(_ k: String, _ v: String) -> some View {
        HStack {
            Text(k).foregroundColor(.white.opacity(0.7))
            Spacer()
            Text(v).fontWeight(.bold).foregroundColor(.white)
        }
        .font(.system(size: 15))
        .frame(maxWidth: 240)
    }

    private func overlayPanel<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 14) { content() }
                .padding(26)
                .background(Color(red: 0.08, green: 0.11, blue: 0.2))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.25), lineWidth: 2))
                .padding(.horizontal, 40)
        }
    }
}

// MARK: - 小地图
struct MinimapView: View {
    @ObservedObject var bridge: GameBridge
    private let size: CGFloat = 78

    var body: some View {
        Canvas { ctx, sz in
            for g in bridge.gemDots {
                ctx.fill(Path(ellipseIn: CGRect(x: g.x * sz.width - 2.5, y: g.y * sz.height - 2.5, width: 5, height: 5)),
                         with: .color(Color(red: 0.4, green: 0.95, blue: 0.95)))
            }
            for s in bridge.slimeDots {
                ctx.fill(Path(ellipseIn: CGRect(x: s.x * sz.width - 2, y: s.y * sz.height - 2, width: 4, height: 4)),
                         with: .color(.red))
            }
            let p = bridge.playerNorm
            ctx.fill(Path(ellipseIn: CGRect(x: p.x * sz.width - 3.5, y: p.y * sz.height - 3.5, width: 7, height: 7)),
                     with: .color(.white))
        }
        .frame(width: size, height: size)
        .background(Color.black.opacity(0.45))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.3), lineWidth: 1.5))
    }
}
