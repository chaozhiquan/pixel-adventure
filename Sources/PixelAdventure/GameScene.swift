import SpriteKit
import UIKit

// 场景与界面的数据桥：场景写状态，SwiftUI 读；界面写输入（摇杆/攻击），场景读
final class GameBridge: ObservableObject {
    @Published var hearts = 5
    let maxHearts = 5
    @Published var gems = 0
    var gemsTotal = 8
    @Published var coins = 0
    @Published var kills = 0
    @Published var elapsed = 0
    @Published var playerNorm = CGPoint(x: 0.5, y: 0.5)
    @Published var gemDots: [CGPoint] = []
    @Published var slimeDots: [CGPoint] = []
    @Published var finished: Bool? = nil   // true=胜利 false=失败

    var joy = CGVector.zero
    var attackQueued = false
    weak var audio: AudioManager?
    weak var settings: SettingsStore?

    func queueAttack() { attackQueued = true }
}

// 简单确定性随机数，保证世界布局稳定可玩
struct LCG {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state >> 33
    }
    mutating func int(_ n: Int) -> Int { Int(next() % UInt64(max(1, n))) }
    mutating func bool(_ pct: Int) -> Bool { int(100) < pct }
}

private struct Slime {
    var node: SKSpriteNode
    var hp = 2
    var dir = CGVector.zero
    var stateT: Double = 0
    var kb = CGVector.zero
    var animT: Double = 0
    var frameB = false
}

private struct Pickup {
    var node: SKSpriteNode
    var kind: Int   // 0=宝石 1=金币
    var taken = false
}

final class GameScene: SKScene {
    private let bridge: GameBridge
    private let tile: CGFloat = 32
    private let cols = 64
    private let rows = 64
    private var worldSize: CGFloat { tile * CGFloat(cols) }

    private var blocked = Set<String>()
    private var player: SKSpriteNode!
    private var cam: SKCameraNode!
    private var slimes: [Slime] = []
    private var pickups: [Pickup] = []
    private var facing = CGVector(dx: 0, dy: -1)
    private var walkT: Double = 0
    private var walkFrameB = false
    private var iframes: Double = 0
    private var attackCD: Double = 0
    private var shakeT: Double = 0
    private var hudT: Double = 0
    private var timeAcc: Double = 0
    private var lastTime: TimeInterval = 0
    private var rng = LCG(seed: 20261128)

    init(bridge: GameBridge, size: CGSize) {
        self.bridge = bridge
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = UIColor(red: 0.16, green: 0.3, blue: 0.13, alpha: 1)
    }
    required init?(coder: NSCoder) { fatalError() }

    private func key(_ x: Int, _ y: Int) -> String { "\(x),\(y)" }
    private func tileOf(_ p: CGPoint) -> (Int, Int) { (Int(p.x / tile), Int(p.y / tile)) }

    override func didMove(to view: SKView) {
        buildWorld()
    }

    // MARK: - 世界生成
    private func buildWorld() {
        cam = SKCameraNode()
        camera = cam
        addChild(cam)

        var groundKind = [[Int]](repeating: [Int](repeating: 0, count: cols), count: rows) // 0草 1花草 2水 3路
        // 边缘水环
        for x in 0..<cols { groundKind[0][x] = 2; groundKind[rows - 1][x] = 2 }
        for y in 0..<rows { groundKind[y][0] = 2; groundKind[y][cols - 1] = 2 }
        // 池塘：随机游走的水洼
        for _ in 0..<4 {
            var x = 6 + rng.int(cols - 12), y = 6 + rng.int(rows - 12)
            for _ in 0..<(14 + rng.int(16)) {
                for dy in 0...1 { for dx in 0...1 {
                    let nx = x + dx, ny = y + dy
                    if nx > 1, ny > 1, nx < cols - 2, ny < rows - 2 { groundKind[ny][nx] = 2 }
                } }
                x += rng.int(3) - 1; y += rng.int(3) - 1
                x = max(3, min(cols - 4, x)); y = max(3, min(rows - 4, y))
            }
        }
        // 村庄空地与十字路（中心附近）
        let cx = cols / 2, cy = rows / 2
        for y in (cy - 9)..<(cy + 9) { for x in (cx - 10)..<(cx + 10) { if groundKind[y][x] == 2 { groundKind[y][x] = 0 } } }
        for x in (cx - 11)..<(cx + 12) { groundKind[cy][x] = 3 }
        for y in (cy - 10)..<(cy + 11) { groundKind[y][cx] = 3 }
        // 花草点缀
        for y in 0..<rows { for x in 0..<cols where groundKind[y][x] == 0 {
            if rng.bool(7) { groundKind[y][x] = 1 }
        } }

        // 地面节点
        for y in 0..<rows {
            for x in 0..<cols {
                let kind = groundKind[y][x]
                let tex = kind == 2 ? TileArt.waterTex : kind == 3 ? TileArt.pathTex : kind == 1 ? TileArt.flowerTex : ((x + y) % 2 == 0 ? TileArt.grassATex : TileArt.grassBTex)
                let n = SKSpriteNode(texture: tex, size: CGSize(width: tile, height: tile))
                n.position = CGPoint(x: CGFloat(x) * tile + tile / 2, y: CGFloat(y) * tile + tile / 2)
                n.zPosition = 0
                addChild(n)
                if kind == 2 { blocked.insert(key(x, y)) }
            }
        }

        func isFree(_ x: Int, _ y: Int, margin: Int = 0) -> Bool {
            x > margin && y > margin && x < cols - 1 - margin && y < rows - 1 - margin
                && groundKind[y][x] != 2 && !blocked.contains(key(x, y))
        }
        func tileCenter(_ x: Int, _ y: Int) -> CGPoint { CGPoint(x: CGFloat(x) * tile + tile / 2, y: CGFloat(y) * tile + tile / 2) }

        // 房子（3 间，占地登记碰撞）
        let houseTiles = [(cx - 6, cy + 4), (cx + 3, cy + 5), (cx - 2, cy - 8)]
        for (hx, hy) in houseTiles {
            let n = SKSpriteNode(texture: PropArt.houseTex)
            n.size = CGSize(width: 102, height: 42)
            n.position = tileCenter(hx, hy)
            n.zPosition = 6
            addChild(n)
            for dy in 0...1 { for dx in -1...2 { blocked.insert(key(hx + dx, hy + dy - 1)) } }
        }
        // 树与岩石
        for _ in 0..<120 {
            let x = 2 + rng.int(cols - 4), y = 2 + rng.int(rows - 4)
            guard isFree(x, y), groundKind[y][x] != 3, abs(x - cx) > 3 || abs(y - cy) > 3 else { continue }
            let n = SKSpriteNode(texture: PropArt.treeTex)
            n.size = CGSize(width: 40, height: 26)
            n.position = CGPoint(x: tileCenter(x, y).x, y: tileCenter(x, y).y + 6)
            n.zPosition = 6
            addChild(n)
            blocked.insert(key(x, y))
        }
        for _ in 0..<30 {
            let x = 2 + rng.int(cols - 4), y = 2 + rng.int(rows - 4)
            guard isFree(x, y), groundKind[y][x] != 3 else { continue }
            let n = SKSpriteNode(texture: PropArt.rockTex)
            n.size = CGSize(width: 34, height: 18)
            n.position = tileCenter(x, y)
            n.zPosition = 5
            addChild(n)
            blocked.insert(key(x, y))
        }

        // 主角（出生在十字路口南侧）
        player = SKSpriteNode(texture: HeroArt.texA)
        player.size = CGSize(width: 34, height: 34)
        player.position = tileCenter(cx, cy - 3)
        player.zPosition = 10
        addChild(player)
        cam.position = player.position

        // 宝石 8 颗：离出生点远、彼此分散
        var gemTiles: [(Int, Int)] = []
        var guardN = 0
        while gemTiles.count < bridge.gemsTotal && guardN < 4000 {
            guardN += 1
            let x = 3 + rng.int(cols - 6), y = 3 + rng.int(rows - 6)
            guard isFree(x, y) else { continue }
            let p = tileCenter(x, y)
            guard p.distance(to: player.position) > 420 else { continue }
            guard gemTiles.allSatisfy({ tileCenter($0.0, $0.1).distance(to: p) > 300 }) else { continue }
            gemTiles.append((x, y))
            let n = SKSpriteNode(texture: ItemArt.gemTex)
            n.size = CGSize(width: 26, height: 22)
            n.position = p
            n.zPosition = 4
            n.run(SKAction.repeatForever(SKAction.sequence([
                SKAction.moveBy(x: 0, y: 5, duration: 0.7),
                SKAction.moveBy(x: 0, y: -5, duration: 0.7),
            ])))
            addChild(n)
            pickups.append(Pickup(node: n, kind: 0))
        }
        // 初始金币 10 枚
        for _ in 0..<10 {
            let x = 3 + rng.int(cols - 6), y = 3 + rng.int(rows - 6)
            guard isFree(x, y) else { continue }
            spawnCoin(at: tileCenter(x, y))
        }
        // 史莱姆 12 只
        for _ in 0..<12 {
            var p = CGPoint.zero
            var ok = false
            var tries = 0
            while !ok && tries < 200 {
                tries += 1
                let x = 3 + rng.int(cols - 6), y = 3 + rng.int(rows - 6)
                if isFree(x, y) { p = tileCenter(x, y); ok = p.distance(to: player.position) > 320 }
            }
            guard ok else { continue }
            let n = SKSpriteNode(texture: SlimeArt.texA)
            n.size = CGSize(width: 32, height: 24)
            n.position = p
            n.zPosition = 9
            addChild(n)
            slimes.append(Slime(node: n))
        }
        syncHUD()
    }

    private func spawnCoin(at p: CGPoint) {
        let n = SKSpriteNode(texture: ItemArt.coinTex)
        n.size = CGSize(width: 20, height: 20)
        n.position = p
        n.zPosition = 4
        addChild(n)
        pickups.append(Pickup(node: n, kind: 1))
    }

    // MARK: - 碰撞移动（分轴，贴墙滑行）
    private func collides(at p: CGPoint, half: CGFloat) -> Bool {
        let pts = [
            CGPoint(x: p.x - half, y: p.y - half), CGPoint(x: p.x + half, y: p.y - half),
            CGPoint(x: p.x - half, y: p.y + half), CGPoint(x: p.x + half, y: p.y + half),
            CGPoint(x: p.x, y: p.y - half), CGPoint(x: p.x, y: p.y + half),
        ]
        for pt in pts {
            let (tx, ty) = tileOf(pt)
            if tx < 0 || ty < 0 || tx >= cols || ty >= rows { return true }
            if blocked.contains(key(tx, ty)) { return true }
        }
        return false
    }

    private func tryMove(_ node: SKSpriteNode, delta: CGVector, half: CGFloat) {
        var p = node.position
        let nx = CGPoint(x: p.x + delta.dx, y: p.y)
        if !collides(at: nx, half: half) { p = nx }
        let ny = CGPoint(x: p.x, y: p.y + delta.dy)
        if !collides(at: ny, half: half) { p = ny }
        p.x = max(36, min(worldSize - 36, p.x))
        p.y = max(36, min(worldSize - 36, p.y))
        node.position = p
    }

    // MARK: - 粒子（小方块四溅，手感反馈）
    private func burst(at p: CGPoint, color: UIColor, count: Int = 7) {
        guard bridge.settings?.particles ?? true else { return }
        for _ in 0..<count {
            let s = SKSpriteNode(color: color, size: CGSize(width: 5, height: 5))
            s.position = p
            s.zPosition = 12
            addChild(s)
            let dx = CGFloat(rng.int(121)) - 60
            let dy = CGFloat(rng.int(121)) - 30
            s.run(SKAction.sequence([
                SKAction.group([
                    SKAction.moveBy(x: dx, y: dy, duration: 0.32),
                    SKAction.fadeOut(withDuration: 0.32),
                    SKAction.scale(to: 0.3, duration: 0.32),
                ]),
                SKAction.removeFromParent(),
            ]))
        }
    }

    // MARK: - 攻击
    private func doAttack() {
        attackCD = 0.38
        bridge.audio?.playSFX("swing")
        let origin = player.position
        let dir = facing
        // 挥砍弧光
        let arc = SKShapeNode(circleOfRadius: 40)
        arc.strokeColor = .white
        arc.lineWidth = 5
        arc.fillColor = .clear
        arc.alpha = 0.85
        arc.position = CGPoint(x: origin.x + dir.dx * 34, y: origin.y + dir.dy * 34)
        arc.zPosition = 11
        arc.setScale(0.5)
        addChild(arc)
        arc.run(SKAction.sequence([
            SKAction.group([SKAction.scale(to: 1.15, duration: 0.14), SKAction.fadeOut(withDuration: 0.14)]),
            SKAction.removeFromParent(),
        ]))
        for i in slimes.indices where slimes[i].hp > 0 {
            let sp = slimes[i].node.position
            let d = sp.distance(to: origin)
            guard d < 82 else { continue }
            let to = CGVector(dx: sp.x - origin.x, dy: sp.y - origin.y)
            let dot = (to.dx * dir.dx + to.dy * dir.dy) / max(1, d)
            guard dot > 0.05 else { continue }
            slimes[i].hp -= 1
            slimes[i].kb = CGVector(dx: to.dx / max(1, d) * 260, dy: to.dy / max(1, d) * 260)
            bridge.audio?.playSFX("hit")
            burst(at: sp, color: UIColor(red: 0.45, green: 0.9, blue: 0.4, alpha: 1), count: 6)
            let node = slimes[i].node
            node.run(SKAction.sequence([
                SKAction.colorize(with: .white, colorBlendFactor: 0.9, duration: 0.05),
                SKAction.colorize(withColorBlendFactor: 0, duration: 0.12),
            ]))
            if slimes[i].hp <= 0 {
                burst(at: sp, color: UIColor(red: 0.35, green: 0.85, blue: 0.3, alpha: 1), count: 14)
                node.removeFromParent()
                bridge.kills += 1
                if rng.bool(55) { spawnCoin(at: sp) }
            }
        }
    }

    // MARK: - 受伤与结束
    private func hurtPlayer(from src: CGPoint) {
        guard iframes <= 0, bridge.finished == nil else { return }
        iframes = 1.2
        bridge.hearts -= 1
        bridge.audio?.playSFX("hurt")
        bridge.audio?.hapticDamage()
        shakeT = 0.25
        let away = CGVector(dx: player.position.x - src.x, dy: player.position.y - src.y)
        let len = max(1, hypot(away.dx, away.dy))
        tryMove(player, delta: CGVector(dx: away.dx / len * 46, dy: away.dy / len * 46), half: 11)
        player.run(SKAction.sequence([
            SKAction.colorize(with: .red, colorBlendFactor: 0.75, duration: 0.06),
            SKAction.colorize(withColorBlendFactor: 0, duration: 0.15),
        ]))
        if bridge.hearts <= 0 { finish(win: false) }
    }

    private func finish(win: Bool) {
        guard bridge.finished == nil else { return }
        bridge.finished = win
        bridge.audio?.playSFX(win ? "win" : "lose")
        if win { bridge.settings?.recordWin(seconds: bridge.elapsed) }
    }

    private func syncHUD() {
        let ws = worldSize
        bridge.playerNorm = CGPoint(x: player.position.x / ws, y: 1 - player.position.y / ws)
        bridge.gemDots = pickups.filter { $0.kind == 0 && !$0.taken }.map {
            CGPoint(x: $0.node.position.x / ws, y: 1 - $0.node.position.y / ws)
        }
        bridge.slimeDots = slimes.filter { $0.hp > 0 }.map {
            CGPoint(x: $0.node.position.x / ws, y: 1 - $0.node.position.y / ws)
        }
    }

    // MARK: - 主循环
    override func update(_ currentTime: TimeInterval) {
        if lastTime == 0 { lastTime = currentTime }
        let dt = min(0.05, currentTime - lastTime)
        lastTime = currentTime
        guard bridge.finished == nil else { return }

        timeAcc += dt
        if timeAcc >= 1 {
            timeAcc -= 1
            bridge.elapsed += 1
        }
        if iframes > 0 {
            iframes -= dt
            player.alpha = (Int(iframes * 12) % 2 == 0) ? 0.35 : 1
            if iframes <= 0 { player.alpha = 1 }
        }
        if attackCD > 0 { attackCD -= dt }
        if bridge.attackQueued {
            bridge.attackQueued = false
            if attackCD <= 0 { doAttack() }
        }

        // 玩家移动
        let joy = bridge.joy
        let mag = hypot(joy.dx, joy.dy)
        if mag > 0.12 {
            let speed: CGFloat = 155 * min(1, mag)
            let d = CGVector(dx: joy.dx / max(1, mag) * speed * CGFloat(dt), dy: joy.dy / max(1, mag) * speed * CGFloat(dt))
            tryMove(player, delta: d, half: 11)
            facing = CGVector(dx: joy.dx / max(1, mag), dy: joy.dy / max(1, mag))
            if abs(joy.dx) > 0.25 { player.xScale = joy.dx < 0 ? -1 : 1 }
            walkT += dt
            if walkT > 0.16 {
                walkT = 0
                walkFrameB.toggle()
                player.texture = walkFrameB ? HeroArt.texB : HeroArt.texA
            }
        }

        // 史莱姆 AI：游荡 / 追击（简单状态机）
        for i in slimes.indices where slimes[i].hp > 0 {
            var s = slimes[i]
            if abs(s.kb.dx) > 4 || abs(s.kb.dy) > 4 {
                tryMove(s.node, delta: CGVector(dx: s.kb.dx * CGFloat(dt), dy: s.kb.dy * CGFloat(dt)), half: 10)
                s.kb.dx *= 0.82; s.kb.dy *= 0.82
            } else {
                let dist = s.node.position.distance(to: player.position)
                var move = CGVector.zero
                if dist < 175 {
                    let dx = player.position.x - s.node.position.x
                    let dy = player.position.y - s.node.position.y
                    let l = max(1, dist)
                    move = CGVector(dx: dx / l * 86 * CGFloat(dt), dy: dy / l * 86 * CGFloat(dt))
                } else {
                    s.stateT -= dt
                    if s.stateT <= 0 {
                        s.stateT = 1.4 + Double(rng.int(16)) / 10
                        if rng.bool(35) { s.dir = .zero }
                        else {
                            let a = Double(rng.int(628)) / 100
                            s.dir = CGVector(dx: cos(a), dy: sin(a))
                        }
                    }
                    move = CGVector(dx: s.dir.dx * 42 * CGFloat(dt), dy: s.dir.dy * 42 * CGFloat(dt))
                }
                tryMove(s.node, delta: move, half: 10)
            }
            s.animT += dt
            if s.animT > 0.3 {
                s.animT = 0
                s.frameB.toggle()
                s.node.texture = s.frameB ? SlimeArt.texB : SlimeArt.texA
            }
            slimes[i] = s
            if s.node.position.distance(to: player.position) < 30 {
                hurtPlayer(from: s.node.position)
            }
        }

        // 收集
        for i in pickups.indices where !pickups[i].taken {
            let d = pickups[i].node.position.distance(to: player.position)
            if d < (pickups[i].kind == 0 ? 32 : 28) {
                pickups[i].taken = true
                let p = pickups[i].node.position
                pickups[i].node.removeFromParent()
                if pickups[i].kind == 0 {
                    bridge.gems += 1
                    bridge.audio?.playSFX("gem")
                    burst(at: p, color: UIColor(red: 0.3, green: 0.95, blue: 0.95, alpha: 1), count: 10)
                    if bridge.gems >= bridge.gemsTotal { finish(win: true) }
                } else {
                    bridge.coins += 1
                    bridge.audio?.playSFX("coin")
                    burst(at: p, color: UIColor(red: 1, green: 0.85, blue: 0.3, alpha: 1), count: 5)
                }
            }
        }

        // 相机跟随（平滑 + 边界夹紧 + 受击震屏）
        var target = player.position
        let hw = size.width / 2, hh = size.height / 2
        target.x = hw >= worldSize / 2 ? worldSize / 2 : max(hw, min(worldSize - hw, target.x))
        target.y = hh >= worldSize / 2 ? worldSize / 2 : max(hh, min(worldSize - hh, target.y))
        cam.position = CGPoint(
            x: cam.position.x + (target.x - cam.position.x) * 0.14,
            y: cam.position.y + (target.y - cam.position.y) * 0.14
        )
        if shakeT > 0 {
            shakeT -= dt
            cam.position.x += CGFloat(rng.int(9)) - 4
            cam.position.y += CGFloat(rng.int(9)) - 4
        }

        hudT += dt
        if hudT > 0.12 {
            hudT = 0
            syncHUD()
        }
    }
}

extension CGPoint {
    func distance(to other: CGPoint) -> CGFloat { hypot(x - other.x, y - other.y) }
}
