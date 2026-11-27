import SpriteKit
import UIKit

// 像素图工厂：字符串点阵 → 贴图。'.' 为透明，其余字符查调色板。
enum Pix {
    static func image(rows: [String], palette: [Character: UIColor], px: Int = 4) -> UIImage {
        let w = rows.map { $0.count }.max() ?? 0
        let h = rows.count
        let size = CGSize(width: max(1, w * px), height: max(1, h * px))
        return UIGraphicsImageRenderer(size: size).image { ctx in
            for (y, row) in rows.enumerated() {
                for (x, ch) in row.enumerated() {
                    guard let c = palette[ch] else { continue }
                    c.setFill()
                    ctx.fill(CGRect(x: x * px, y: y * px, width: px, height: px))
                }
            }
        }
    }

    static func texture(rows: [String], palette: [Character: UIColor], px: Int = 4) -> SKTexture {
        let tex = SKTexture(image: image(rows: rows, palette: palette, px: px))
        tex.filteringMode = .nearest
        return tex
    }
}

private func C(_ hex: UInt32) -> UIColor {
    UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

// MARK: - 主角（16×16，两帧行走）
enum HeroArt {
    static let palette: [Character: UIColor] = [
        "G": C(0x3F9E4D), "g": C(0x2F7A3B), "F": C(0xF2C288), "E": C(0x22242A),
        "B": C(0x2F6FD0), "b": C(0x24569E), "K": C(0x7A5230), "P": C(0x5B4A8A), "S": C(0x333740),
    ]
    static let frameA: [String] = [
        "................",
        ".....GGGGGG.....",
        "....GGGGGGGG....",
        "....gggggggg....",
        ".....FFFFFF.....",
        ".....FEFFEF.....",
        ".....FFFFFF.....",
        "......FFFF......",
        "....BBBBBBB.....",
        "...FBBBBBBBF....",
        "...FBBBBBBBF....",
        "....BBBBBBB.....",
        "....KKKKKKK.....",
        "....PP...PP.....",
        "....PP...PP.....",
        "...SSS...SSS....",
    ]
    static let frameB: [String] = [
        "................",
        ".....GGGGGG.....",
        "....GGGGGGGG....",
        "....gggggggg....",
        ".....FFFFFF.....",
        ".....FEFFEF.....",
        ".....FFFFFF.....",
        "......FFFF......",
        "....BBBBBBB.....",
        "...FBBBBBBBF....",
        "...FBBBBBBBF....",
        "....BBBBBBB.....",
        "....KKKKKKK.....",
        ".....PPPPP......",
        "......PPP.......",
        ".....SS.SS......",
    ]
    static var texA: SKTexture { Pix.texture(rows: frameA, palette: palette, px: 3) }
    static var texB: SKTexture { Pix.texture(rows: frameB, palette: palette, px: 3) }
    static func uiImage(px: Int = 10) -> UIImage { Pix.image(rows: frameA, palette: palette, px: px) }
}

// MARK: - 史莱姆（16×12，两帧）
enum SlimeArt {
    static let palette: [Character: UIColor] = ["o": C(0x57CC4F), "O": C(0x14532D), "l": C(0x8FE388)]
    static let frameA: [String] = [
        "................",
        "................",
        ".....oooooo.....",
        "...oooooooooo...",
        "..oolloooooooo..",
        "..ooOOooooOOoo..",
        "..ooOOooooOOoo..",
        "..oooooooooooo..",
        "...oooooooooo...",
        "....oooooooo....",
        "................",
        "................",
    ]
    static let frameB: [String] = [
        "................",
        "................",
        "................",
        "................",
        "....oooooooo....",
        "..oooooooooooo..",
        "..oOOooooooOOo..",
        "..oOOooooooOOo..",
        ".oooooooooooooo.",
        ".oooooooooooooo.",
        "................",
        "................",
    ]
    static var texA: SKTexture { Pix.texture(rows: frameA, palette: palette, px: 3) }
    static var texB: SKTexture { Pix.texture(rows: frameB, palette: palette, px: 3) }
}

// MARK: - 地形贴图（16×16）
enum TileArt {
    static let grassPal: [Character: UIColor] = ["g": C(0x5DA244), "d": C(0x4C8A38), "l": C(0x74B657), "w": C(0xFFFFFF), "y": C(0xFFD94D)]
    static let grassA: [String] = [
        "gggggggggggggggg",
        "gggdggggglgggggg",
        "gggggggggggggdgg",
        "gglgggggdggggggg",
        "gggggggggggggggg",
        "gggdggglgggggdgg",
        "gggggggggggggggg",
        "gggglggggggglggg",
        "ggggggggdggggggg",
        "ggdggggggggggggg",
        "ggggglgggdggglgg",
        "gggggggggggggggg",
        "gglgggdggggggggg",
        "ggggggggglggdggg",
        "ggdggggggggggggg",
        "gggggggggggggggg",
    ]
    static let grassB: [String] = [
        "gggggggggggggggg",
        "gggglggggggdgggg",
        "gggggggggggggggg",
        "ggdggggglggggggg",
        "gggggggggggggdgg",
        "gggglgggdggggggg",
        "gggggggggggggggg",
        "gggdgggglggggggg",
        "ggggggggggdggggg",
        "gggglggggggggggg",
        "ggggggdgggglgggg",
        "gggggggggggggggg",
        "gglgggggggdggggg",
        "gggggdgggggggglg",
        "ggggggggglgggggg",
        "gggggggggggggggg",
    ]
    static let grassFlower: [String] = [
        "gggggggggggggggg",
        "gggdgggwgggggdgg",
        "gggggggggggggggg",
        "gglggggggggggygg",
        "gggggwgggggggggg",
        "gggggggggdgggglg",
        "gggygggggggggggg",
        "gggggggglggggggg",
        "ggggdgggggggwggg",
        "gggggggggggggggg",
        "gggglgggdggggggg",
        "ggggggggggggyggg",
        "ggdgggglgggggggg",
        "ggggggggggdggggg",
        "ggggwggggggggggg",
        "gggggggggggggggg",
    ]
    static let waterPal: [Character: UIColor] = ["b": C(0x3D7BD6), "w": C(0x6FA8E8), "d": C(0x2F63B4)]
    static let water: [String] = [
        "bbbbbbbbbbbbbbbb",
        "bbwwbbbbbbddbbbb",
        "bbbbbbbbbbbbbbbb",
        "bbbbbwwbbbbbbbbb",
        "bbbbbbbbbbwwbbbb",
        "bddbbbbbbbbbbbbb",
        "bbbbbbddbbbbwwbb",
        "bbbbbbbbbbbbbbbb",
        "bbwwbbbbbbbbbbbb",
        "bbbbbbbwwbbbbddb",
        "bbbbbbbbbbbbbbbb",
        "bbbddbbbbwwbbbbb",
        "bbbbbbbbbbbbbbbb",
        "bbbbwwbbbbbbddbb",
        "bbbbbbbbbbwwbbbb",
        "bbbbbbbbbbbbbbbb",
    ]
    static let pathPal: [Character: UIColor] = ["s": C(0xD9B878), "d": C(0xC2A364), "l": C(0xEAD096)]
    static let path: [String] = [
        "ssssssssssssssss",
        "ssdssssslsssssss",
        "ssssssssssssdsss",
        "sslssssdssssssss",
        "ssssssssssssssss",
        "ssdsssslssssdsss",
        "ssssssssssssssss",
        "ssslssssssslssss",
        "sssssssdssssssss",
        "ssdsssssssssssss",
        "ssssslsssdssslss",
        "ssssssssssssssss",
        "sslsssdsssssssss",
        "ssssssssslssdsss",
        "ssdsssssssssssss",
        "ssssssssssssssss",
    ]
    static var grassATex: SKTexture { Pix.texture(rows: grassA, palette: grassPal, px: 2) }
    static var grassBTex: SKTexture { Pix.texture(rows: grassB, palette: grassPal, px: 2) }
    static var flowerTex: SKTexture { Pix.texture(rows: grassFlower, palette: grassPal, px: 2) }
    static var waterTex: SKTexture { Pix.texture(rows: water, palette: waterPal, px: 2) }
    static var pathTex: SKTexture { Pix.texture(rows: path, palette: pathPal, px: 2) }
}

// MARK: - 景物
enum PropArt {
    static let treePal: [Character: UIColor] = ["g": C(0x3E8E41), "d": C(0x2C6B30), "l": C(0x5CB85F), "t": C(0x7A5230)]
    static let tree: [String] = [
        ".......gggg.......",
        ".....ggllllgg.....",
        "....gllggggddg....",
        "...glgggggddddg...",
        "...ggggggddddd....",
        "..glgggggddddd....",
        "..gggggggddddg....",
        "...ggggggdddg.....",
        "....ggggggdg......",
        "......tttt........",
        "......tttt........",
        "......tttt........",
    ]
    static let rockPal: [Character: UIColor] = ["r": C(0x9AA3AD), "d": C(0x6F7885), "l": C(0xC3CCD4)]
    static let rock: [String] = [
        "......llll........",
        "....llrrrrdd......",
        "...lrrrrrrddd.....",
        "..lrrrrrrrrddd....",
        "..rrrrrrrrrdddd...",
        ".rrrrddrrrrrdddd..",
        ".rrrddddrrrrrddd..",
        "..rrddrrrrrrdd....",
        "...dddddddddd.....",
    ]
    static let housePal: [Character: UIColor] = ["R": C(0xB5502F), "r": C(0x93431F), "W": C(0xE8D8B0), "D": C(0x7A5230), "Y": C(0xFFD94D), "K": C(0x333740)]
    static let house: [String] = [
        "..........RRRRRRRRRRRRRR..........",
        "........RRRRRRRRRRRRRRRRRR........",
        "......RRRRRRRRRRRRRRRRRRRRRR......",
        "....RRRrrrrrrrrrrrrrrrrrrRRRR....",
        ".....WWWWWWWWWWWWWWWWWWWWWW.....",
        ".....WWWWWWWWWWWWWWWWWWWWWW.....",
        ".....WWKYYYKWWWWWWWWKYYYKWW.....",
        ".....WWKYYYKWWWWWWWWKYYYKWW.....",
        ".....WWKYYYKWWWWWWWWKYYYKWW.....",
        ".....WWWWWWWWDDWWWWWWWWWWWW.....",
        ".....WWWWWWWWDDWWWWWWWWWWWW.....",
        ".....WWWWWWWWDDWWWWWWWWWWWW.....",
        ".....WWWWWWWWDDWWWWWWWWWWWW.....",
        ".....WWWWWWWWDDWWWWWWWWWWWW.....",
    ]
    static var treeTex: SKTexture { Pix.texture(rows: tree, palette: treePal, px: 3) }
    static var rockTex: SKTexture { Pix.texture(rows: rock, palette: rockPal, px: 3) }
    static var houseTex: SKTexture { Pix.texture(rows: house, palette: housePal, px: 3) }
}

// MARK: - 收集物与武器图标
enum ItemArt {
    static let coinPal: [Character: UIColor] = ["y": C(0xFFD94D), "o": C(0xE0A92E), "l": C(0xFFF0A0)]
    static let coin: [String] = [
        "....oooo....",
        "..ooyyyyoo..",
        ".oyyllllyyo.",
        ".oylyyyylyo.",
        "oylyyyyyylyo",
        "oylyyyyyylyo",
        "oylyyyyyylyo",
        ".oylyyyylyo.",
        ".oyyllllyyo.",
        "..ooyyyyoo..",
        "....oooo....",
        "............",
    ]
    static let gemPal: [Character: UIColor] = ["c": C(0x37E0E0), "d": C(0x1EA8B8), "w": C(0xFFFFFF)]
    static let gem: [String] = [
        ".....wwww.....",
        "....wccccw....",
        "...wccccccw...",
        "..wcwccccdcw..",
        "..wccccccdcw..",
        "...wccccdcw...",
        "....wccdcw....",
        ".....wddw.....",
        "......ww......",
    ]
    static let swordPal: [Character: UIColor] = ["s": C(0xDFE6EE), "w": C(0xFFFFFF), "o": C(0xE0A92E), "t": C(0x7A5230)]
    static let sword: [String] = [
        ".............ww.",
        "............wssw",
        "...........wssw.",
        "..........wssw..",
        ".........wssw...",
        "........wssw....",
        "...o...wssw.....",
        "..oooooss......",
        "...o..tt.......",
        "......tt........",
        ".....tt.........",
        "....tt..........",
    ]
    static var coinTex: SKTexture { Pix.texture(rows: coin, palette: coinPal, px: 3) }
    static var gemTex: SKTexture { Pix.texture(rows: gem, palette: gemPal, px: 3) }
    static func swordImage(px: Int = 4) -> UIImage { Pix.image(rows: sword, palette: swordPal, px: px) }
}
