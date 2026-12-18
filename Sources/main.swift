// Jellyspin — an original rotate-the-world jelly puzzle platformer for macOS.
// Build with ./build.sh

import Cocoa
import SpriteKit

// MARK: - Tuning

let T: CGFloat = 40            // tile size (points)
let FULL_R: CGFloat = 34       // radius of the whole jelly
let MIN_R: CGFloat = 11.5      // smallest piece allowed
let SQUISH: CGFloat = 0.6      // radius multiplier while squished
let GRAV: CGFloat = 9.8
let JUMP: CGFloat = 560
let SPIN_SPEED: CGFloat = 2.4  // radians / second

// MARK: - Vector helpers

func + (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }
func - (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }
func * (a: CGPoint, s: CGFloat) -> CGPoint { CGPoint(x: a.x * s, y: a.y * s) }
prefix func - (a: CGPoint) -> CGPoint { CGPoint(x: -a.x, y: -a.y) }
func dot(_ a: CGPoint, _ b: CGPoint) -> CGFloat { a.x * b.x + a.y * b.y }
func len(_ a: CGPoint) -> CGFloat { sqrt(a.x * a.x + a.y * a.y) }
func norm(_ a: CGPoint) -> CGPoint { let l = len(a); return l > 0.0001 ? a * (1 / l) : .zero }
func rotVec(_ p: CGPoint, _ a: CGFloat) -> CGPoint {
    CGPoint(x: p.x * cos(a) - p.y * sin(a), y: p.x * sin(a) + p.y * cos(a))
}
func clamp(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat { min(hi, max(lo, v)) }
extension CGPoint { init(_ v: CGVector) { self.init(x: v.dx, y: v.dy) } }
extension CGVector { init(_ p: CGPoint) { self.init(dx: p.x, dy: p.y) } }
func hash2(_ a: Int, _ b: Int) -> CGFloat {
    let v = sin(Double(a) * 12.9898 + Double(b) * 78.233) * 43758.5453
    return CGFloat(v - floor(v))
}
func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> SKColor {
    SKColor(calibratedRed: r, green: g, blue: b, alpha: a)
}

// MARK: - Levels
// '#' rock   '.' open   'P' start   '*' starseed   'x' thornball   'O' portal

struct Level { let name: String; let time: Double; let map: String }

let LEVELS: [Level] = [
Level(name: "First Tilt", time: 120, map: """
####################################
#..................................#
#..................................#
#...P..............*...............#
#..................................#
#.........##########.........*.....#
#.........#........#...............#
#..*......#...*....#.......#########
#.........#........#...............#
###########........#...............#
#..................#.......*.......#
#..................#...............#
#.......*..........######......#####
#..................................#
#.........#....#...................#
#.........#....#........*..........#
#..O......#.*..#...................#
####################################
"""),
Level(name: "Pull Apart", time: 150, map: """
#################################
#...............................#
#..P............................#
#...........*...................#
#...............................#
###########.#####################
#.........#.#...................#
#.........#.#.......*...........#
#....*....#.#...................#
#.........#.#........#######....#
#.........#.#........#.....#....#
#.........#.#........#..*..#....#
#.........#..........#.....#....#
#.........############.#####....#
#...............................#
#.......................O.......#
#################################
"""),
Level(name: "Thorn Garden", time: 160, map: """
####################################
#..................................#
#.P................................#
#..................................#
#.......x..........x.........*.....#
#######################.############
#........*.........#.......#.......#
#..................#.......#.......#
#.....x.......x....#...*...#...x...#
#..................#.......#.......#
#.....#######......#.......#.......#
#.....#.....#..........x...........#
#.....#..*..#......................#
#.....#.....#......###...###.......#
#.....##.####......#.......#..*....#
#..................#...O...#.......#
#..................#.......#.......#
####################################
"""),
Level(name: "Snail Shell", time: 180, map: """
##############################
#............................#
#.P..........................#
#............................#
#..####################......#
#..#..................#......#
#..#..*.......x.......#..*...#
#..#..######.#######..#......#
#..#..#............#..#......#
#..#..#..########..#..#......#
#..#..#..#..O...#..#..#......#
#..#..#..#......#..#..#......#
#..#..#..#####..#..#..#......#
#..#..#....*....#..#..#......#
#..#..###########..#..#......#
#..#...............#..#......#
#..#################..#......#
#.....................#......#
#######################......#
#.......*....................#
##############################
"""),
]

// MARK: - Jelly piece

final class Blob {
    let node = SKNode()      // carries the physics body (rolls)
    let face: SKNode         // visual, kept upright on screen
    let shape: SKShapeNode
    let eyes: SKNode
    let pupils: [SKShapeNode]
    let radius: CGFloat
    var squished = false
    var squishT: CGFloat = 0
    var vis: CGFloat = 1
    var s: CGFloat = 0, sv: CGFloat = 0
    var lastVel = CGPoint.zero
    var groundT: CGFloat = 0
    var blinkT: CGFloat = CGFloat.random(in: 1...4)
    let phase = CGFloat.random(in: 0...6)

    init(radius r: CGFloat, at p: CGPoint, vel: CGPoint = .zero) {
        radius = r
        let f = SKNode()
        let sh = SKShapeNode(circleOfRadius: r)
        sh.fillColor = rgb(0.30, 0.88, 0.72)
        sh.strokeColor = rgb(0.08, 0.42, 0.38)
        sh.lineWidth = max(2, r * 0.09)
        let shine = SKShapeNode(ellipseOf: CGSize(width: r * 0.55, height: r * 0.30))
        shine.position = CGPoint(x: -r * 0.38, y: r * 0.50)
        shine.zRotation = 0.55
        shine.fillColor = .white
        shine.strokeColor = .clear
        shine.alpha = 0.5
        sh.addChild(shine)
        let ey = SKNode()
        ey.position = CGPoint(x: 0, y: r * 0.12)
        var ps: [SKShapeNode] = []
        for sx in [-1.0, 1.0] as [CGFloat] {
            let e = SKShapeNode(ellipseOf: CGSize(width: r * 0.30, height: r * 0.40))
            e.fillColor = .white
            e.strokeColor = .clear
            e.position = CGPoint(x: sx * r * 0.25, y: 0)
            let pu = SKShapeNode(circleOfRadius: r * 0.09)
            pu.fillColor = rgb(0.05, 0.08, 0.12)
            pu.strokeColor = .clear
            e.addChild(pu)
            ps.append(pu)
            ey.addChild(e)
        }
        sh.addChild(ey)
        let mouth = CGMutablePath()
        mouth.addArc(center: CGPoint(x: 0, y: -r * 0.18), radius: r * 0.16,
                     startAngle: .pi * 1.15, endAngle: .pi * 1.85, clockwise: false)
        let m = SKShapeNode(path: mouth)
        m.strokeColor = rgb(0.05, 0.30, 0.28)
        m.lineWidth = max(1.5, r * 0.06)
        m.lineCap = .round
        sh.addChild(m)
        f.addChild(sh)
        f.zPosition = 10
        face = f; shape = sh; eyes = ey; pupils = ps

        node.position = p
        node.physicsBody = Blob.makeBody(r)
        node.physicsBody!.velocity = CGVector(vel)
        lastVel = vel
        f.position = p
    }

    static func makeBody(_ r: CGFloat) -> SKPhysicsBody {
        let b = SKPhysicsBody(circleOfRadius: r)
        b.friction = 0.9
        b.restitution = 0.15
        b.linearDamping = 0.15
        b.angularDamping = 0.4
        b.density = 1
        b.allowsRotation = true
        b.categoryBitMask = 1
        b.collisionBitMask = 1 | 2
        b.contactTestBitMask = 1 | 2
        b.usesPreciseCollisionDetection = true
        return b
    }

    var pos: CGPoint { node.position }
    var mass: CGFloat { radius * radius }
    var effR: CGFloat { radius * vis }
    var vel: CGPoint {
        get { CGPoint(node.physicsBody!.velocity) }
        set { node.physicsBody!.velocity = CGVector(newValue) }
    }

    func setBodyRadius(_ r: CGFloat) {
        let old = node.physicsBody!
        let nb = Blob.makeBody(r)
        node.physicsBody = nb
        nb.velocity = old.velocity
        nb.angularVelocity = old.angularVelocity
    }
}

// MARK: - Scene

enum GameState { case title, playing, won, failed, finished }

final class GameScene: SKScene {
    var grid: [[Bool]] = []
    var cols = 0, rows = 0
    var world = SKNode()
    let cam = SKCameraNode()
    var blobs: [Blob] = []
    var seeds: [SKNode] = []
    var thorns: [CGPoint] = []
    var portal = SKNode()
    var portalPos = CGPoint.zero
    var portalOpen = false
    var collected = 0, totalSeeds = 0
    var levelIndex = 0
    var timeLeft: Double = 0
    var angle: CGFloat = 0, angVel: CGFloat = 0
    var keys = Set<UInt16>()
    var state = GameState.title
    var lastTime: TimeInterval = 0
    var clock: CGFloat = 0
    var frameDt: CGFloat = 1.0 / 60

    let hudLevel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    let hudSeeds = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    let hudTime = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    let msgBig = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    let msgSmall = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
    let help = SKLabelNode(fontNamed: "AvenirNext-Medium")
    let toast = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
    let msgPanel = SKShapeNode()
    var background = SKSpriteNode()

    override func didMove(to view: SKView) {
        backgroundColor = rgb(0.07, 0.07, 0.16)
        addChild(cam)
        camera = cam
        background = SKSpriteNode(texture: GameScene.makeBackgroundTexture())
        background.zPosition = -100
        cam.addChild(background)

        for l in [hudLevel, hudSeeds, hudTime] {
            l.fontSize = 22
            l.fontColor = .white
            l.verticalAlignmentMode = .center
            l.zPosition = 100
            cam.addChild(l)
        }
        hudLevel.horizontalAlignmentMode = .left
        hudSeeds.horizontalAlignmentMode = .left
        hudSeeds.fontColor = rgb(1, 0.87, 0.35)
        hudTime.horizontalAlignmentMode = .right

        msgPanel.fillColor = rgb(0.04, 0.04, 0.10, 0.72)
        msgPanel.strokeColor = rgb(0.30, 0.88, 0.72, 0.8)
        msgPanel.lineWidth = 2
        msgPanel.zPosition = 110
        cam.addChild(msgPanel)
        msgBig.fontSize = 54
        msgBig.fontColor = rgb(0.45, 0.95, 0.80)
        msgBig.verticalAlignmentMode = .center
        msgBig.zPosition = 111
        msgBig.position = CGPoint(x: 0, y: 30)
        cam.addChild(msgBig)
        msgSmall.fontSize = 20
        msgSmall.fontColor = .white
        msgSmall.verticalAlignmentMode = .center
        msgSmall.zPosition = 111
        msgSmall.position = CGPoint(x: 0, y: -28)
        cam.addChild(msgSmall)

        help.fontSize = 15
        help.fontColor = rgb(1, 1, 1, 0.7)
        help.zPosition = 100
        help.text = "← → spin world    ↑ / Space jump    ↓ tap to squish    A split    S (hold) merge    R restart"
        cam.addChild(help)

        toast.fontSize = 20
        toast.fontColor = rgb(1, 0.75, 0.45)
        toast.zPosition = 105
        toast.alpha = 0
        toast.position = CGPoint(x: 0, y: -120)
        cam.addChild(toast)

        layoutHUD()
        loadLevel(0)
        state = .title
        showMessage("JELLYSPIN", "Spin the world, roll the jelly. Grab every starseed, then reach the portal.\nPress Enter to start")
    }

    override func didChangeSize(_ oldSize: CGSize) { layoutHUD() }

    func layoutHUD() {
        let w = size.width, h = size.height
        background.size = CGSize(width: w + 4, height: h + 4)
        hudLevel.position = CGPoint(x: -w / 2 + 24, y: h / 2 - 30)
        hudSeeds.position = CGPoint(x: -w / 2 + 24, y: h / 2 - 60)
        hudTime.position = CGPoint(x: w / 2 - 24, y: h / 2 - 30)
        help.position = CGPoint(x: 0, y: -h / 2 + 18)
    }

    func showMessage(_ big: String, _ small: String) {
        msgBig.text = big
        msgSmall.text = small
        msgSmall.numberOfLines = 0
        msgSmall.verticalAlignmentMode = .top
        msgSmall.position = CGPoint(x: 0, y: -4)
        let w = max(msgBig.frame.width, msgSmall.frame.width) + 80
        let h: CGFloat = 70 + msgSmall.frame.height + 50
        msgPanel.path = CGPath(roundedRect: CGRect(x: -w / 2, y: -msgSmall.frame.height - 30, width: w, height: h),
                               cornerWidth: 22, cornerHeight: 22, transform: nil)
        for n in [msgBig, msgSmall, msgPanel] as [SKNode] { n.isHidden = false }
    }

    func hideMessage() { for n in [msgBig, msgSmall, msgPanel] as [SKNode] { n.isHidden = true } }

    func flashToast(_ s: String) {
        toast.text = s
        toast.removeAllActions()
        toast.alpha = 1
        toast.run(.sequence([.wait(forDuration: 0.9), .fadeOut(withDuration: 0.4)]))
    }

    // MARK: Level building

    func solid(_ c: Int, _ r: Int) -> Bool {
        if c < 0 || r < 0 || c >= cols || r >= rows { return true }
        return grid[r][c]
    }

    func cellCenter(_ c: Int, _ r: Int) -> CGPoint {
        CGPoint(x: CGFloat(c) * T + T / 2, y: CGFloat(rows - 1 - r) * T + T / 2)
    }

    func cellRect(_ c: Int, _ r: Int) -> CGRect {
        CGRect(x: CGFloat(c) * T, y: CGFloat(rows - 1 - r) * T, width: T, height: T)
    }

    /// True if a circle at p with radius r doesn't overlap any rock.
    func spaceFree(_ p: CGPoint, _ r: CGFloat) -> Bool {
        let rr = r - 1.5
        let c0 = Int(floor((p.x - rr) / T)), c1 = Int(floor((p.x + rr) / T))
        let y0 = Int(floor((p.y - rr) / T)), y1 = Int(floor((p.y + rr) / T))
        for c in c0...c1 {
            for yi in y0...y1 {
                let row = rows - 1 - yi
                guard solid(c, row) else { continue }
                let rect = cellRect(c, row)
                let q = CGPoint(x: clamp(p.x, rect.minX, rect.maxX), y: clamp(p.y, rect.minY, rect.maxY))
                if len(p - q) < rr { return false }
            }
        }
        return true
    }

    func edgeSegments() -> [(CGPoint, CGPoint)] {
        var segs: [(CGPoint, CGPoint)] = []
        // horizontal lines (top of row r)
        for r in 0...rows {
            var start: Int? = nil
            for c in 0...cols {
                let b = c < cols && solid(c, r - 1) != solid(c, r)
                if b { if start == nil { start = c } }
                else if let s = start {
                    let y = CGFloat(rows - r) * T
                    segs.append((CGPoint(x: CGFloat(s) * T, y: y), CGPoint(x: CGFloat(c) * T, y: y)))
                    start = nil
                }
            }
        }
        // vertical lines (left of col c)
        for c in 0...cols {
            var start: Int? = nil
            for r in 0...rows {
                let b = r < rows && solid(c - 1, r) != solid(c, r)
                if b { if start == nil { start = r } }
                else if let s = start {
                    let x = CGFloat(c) * T
                    segs.append((CGPoint(x: x, y: CGFloat(rows - s) * T), CGPoint(x: x, y: CGFloat(rows - r) * T)))
                    start = nil
                }
            }
        }
        return segs
    }

    func loadLevel(_ i: Int) {
        levelIndex = i
        let lv = LEVELS[i]
        world.removeFromParent()
        world = SKNode()
        addChild(world)
        blobs = []; seeds = []; thorns = []
        collected = 0; totalSeeds = 0
        portalOpen = false
        angle = 0; angVel = 0

        let lines = lv.map.split(separator: "\n").map { Array($0) }
        rows = lines.count
        cols = lines.map { $0.count }.max() ?? 0
        grid = Array(repeating: Array(repeating: true, count: cols), count: rows)
        var start = CGPoint(x: 100, y: 100)
        for r in 0..<rows {
            for c in 0..<cols {
                let ch: Character = c < lines[r].count ? lines[r][c] : "#"
                grid[r][c] = (ch == "#")
                let p = cellCenter(c, r)
                switch ch {
                case "P": start = p
                case "*": addSeed(at: p)
                case "x": addThorn(at: p)
                case "O": addPortal(at: p)
                default: break
                }
            }
        }

        // Rock collision edges
        let segs = edgeSegments()
        for (a, b) in segs {
            let n = SKNode()
            let pb = SKPhysicsBody(edgeFrom: a, to: b)
            pb.friction = 0.9
            pb.restitution = 0.1
            pb.categoryBitMask = 2
            pb.collisionBitMask = 1
            n.physicsBody = pb
            world.addChild(n)
        }

        // Rock artwork
        let M = 10
        let art = SKSpriteNode(texture: makeLevelTexture(segs: segs, margin: M))
        art.size = CGSize(width: CGFloat(cols + 2 * M) * T, height: CGFloat(rows + 2 * M) * T)
        art.position = CGPoint(x: CGFloat(cols) * T / 2, y: CGFloat(rows) * T / 2)
        art.zPosition = 0
        world.addChild(art)

        addBlob(Blob(radius: FULL_R, at: start))
        timeLeft = lv.time
        cam.position = start
        cam.zRotation = 0
        cam.setScale(1)
        physicsWorld.speed = 1
        physicsWorld.gravity = CGVector(dx: 0, dy: -GRAV)
        updateHUD()
    }

    func addBlob(_ b: Blob) {
        blobs.append(b)
        world.addChild(b.node)
        world.addChild(b.face)
    }

    func removeBlob(_ b: Blob) {
        b.node.removeFromParent()
        b.face.removeFromParent()
        blobs.removeAll { $0 === b }
    }

    func starPath(_ r1: CGFloat, _ r2: CGFloat, _ n: Int) -> CGPath {
        let p = CGMutablePath()
        for i in 0..<(n * 2) {
            let a = CGFloat(i) * .pi / CGFloat(n) + .pi / 2
            let r = i % 2 == 0 ? r1 : r2
            let pt = CGPoint(x: cos(a) * r, y: sin(a) * r)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }

    func addSeed(at p: CGPoint) {
        let s = SKShapeNode(path: starPath(14, 6.5, 5))
        s.fillColor = rgb(1, 0.85, 0.30)
        s.strokeColor = rgb(1, 0.97, 0.75)
        s.lineWidth = 2
        s.glowWidth = 5
        s.position = p
        s.zPosition = 5
        s.run(.repeatForever(.rotate(byAngle: .pi * 2, duration: 4)))
        s.run(.repeatForever(.sequence([.scale(to: 1.15, duration: 0.6), .scale(to: 0.9, duration: 0.6)])))
        world.addChild(s)
        seeds.append(s)
        totalSeeds += 1
    }

    func addThorn(at p: CGPoint) {
        let t = SKShapeNode(path: starPath(17, 9, 11))
        t.fillColor = rgb(0.78, 0.16, 0.32)
        t.strokeColor = rgb(0.35, 0.04, 0.12)
        t.lineWidth = 2
        t.position = p
        t.zPosition = 5
        let core = SKShapeNode(circleOfRadius: 6)
        core.fillColor = rgb(1, 0.5, 0.6)
        core.strokeColor = .clear
        t.addChild(core)
        t.run(.repeatForever(.rotate(byAngle: -.pi * 2, duration: 6)))
        world.addChild(t)
        thorns.append(p)
    }

    func addPortal(at p: CGPoint) {
        portal = SKNode()
        portal.position = p
        portal.zPosition = 4
        let glow = SKShapeNode(circleOfRadius: 16)
        glow.fillColor = rgb(0.75, 0.45, 1, 0.8)
        glow.strokeColor = .clear
        glow.glowWidth = 10
        glow.name = "glow"
        portal.addChild(glow)
        let ring = SKShapeNode(circleOfRadius: 26)
        ring.strokeColor = rgb(0.85, 0.65, 1)
        ring.lineWidth = 4
        ring.fillColor = .clear
        portal.addChild(ring)
        let orbit = SKNode()
        for i in 0..<6 {
            let d = SKShapeNode(circleOfRadius: 3.5)
            d.fillColor = .white
            d.strokeColor = .clear
            let a = CGFloat(i) / 6 * .pi * 2
            d.position = CGPoint(x: cos(a) * 26, y: sin(a) * 26)
            orbit.addChild(d)
        }
        orbit.run(.repeatForever(.rotate(byAngle: .pi * 2, duration: 3)))
        portal.addChild(orbit)
        portal.alpha = 0.3
        portal.setScale(0.8)
        world.addChild(portal)
        portalPos = p
    }

    // MARK: Artwork

    static func makeBackgroundTexture() -> SKTexture {
        let W = 512, H = 512
        let cs = CGColorSpaceCreateDeviceRGB()
        let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0,
                            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let grad = CGGradient(colorsSpace: cs, colors: [
            CGColor(red: 0.30, green: 0.12, blue: 0.36, alpha: 1),
            CGColor(red: 0.09, green: 0.10, blue: 0.28, alpha: 1),
        ] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 0, y: H), options: [])
        for i in 0..<40 {
            let x = hash2(i, 1) * CGFloat(W), y = hash2(i, 2) * CGFloat(H)
            let r = 4 + hash2(i, 3) * 30
            ctx.setFillColor(CGColor(red: 0.6, green: 0.8, blue: 1, alpha: 0.03 + hash2(i, 4) * 0.05))
            ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        }
        return SKTexture(cgImage: ctx.makeImage()!)
    }

    func makeLevelTexture(segs: [(CGPoint, CGPoint)], margin M: Int) -> SKTexture {
        let sc: CGFloat = 1.5
        let W = Int(CGFloat(cols + 2 * M) * T * sc), H = Int(CGFloat(rows + 2 * M) * T * sc)
        let cs = CGColorSpaceCreateDeviceRGB()
        let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0,
                            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.scaleBy(x: sc, y: sc)
        ctx.translateBy(x: CGFloat(M) * T, y: CGFloat(M) * T)

        // Cave backdrop
        for r in 0..<rows {
            for c in 0..<cols where !grid[r][c] {
                ctx.setFillColor(CGColor(red: 0.05, green: 0.07, blue: 0.17, alpha: 0.55))
                ctx.fill(cellRect(c, r))
                if hash2(c, r) < 0.18 {
                    let p = cellCenter(c, r)
                    let d = 2 + hash2(r, c) * 3
                    ctx.setFillColor(CGColor(red: 0.6, green: 0.7, blue: 1, alpha: 0.12))
                    ctx.fillEllipse(in: CGRect(x: p.x - d, y: p.y - d, width: d * 2, height: d * 2))
                }
            }
        }
        // Rock
        for r in -M..<(rows + M) {
            for c in -M..<(cols + M) where solid(c, r) {
                let v = hash2(c, r) * 0.05
                ctx.setFillColor(CGColor(red: 0.33 + v, green: 0.22 + v, blue: 0.20 + v, alpha: 1))
                ctx.fill(cellRect(c, r).insetBy(dx: -0.5, dy: -0.5))
            }
        }
        for r in -M..<(rows + M) {
            for c in -M..<(cols + M) where solid(c, r) && hash2(r + 7, c) < 0.5 {
                let p = cellCenter(c, r) + CGPoint(x: (hash2(c, r + 3) - 0.5) * 24, y: (hash2(c + 5, r) - 0.5) * 24)
                let w = 6 + hash2(c, r + 9) * 10
                ctx.setFillColor(CGColor(red: 0.24, green: 0.15, blue: 0.14, alpha: 0.8))
                ctx.fillEllipse(in: CGRect(x: p.x - w / 2, y: p.y - w / 3, width: w, height: w * 0.66))
            }
        }
        // Moss along every surface
        ctx.setLineCap(.round)
        ctx.setLineWidth(10)
        ctx.setStrokeColor(CGColor(red: 0.14, green: 0.45, blue: 0.24, alpha: 1))
        for (a, b) in segs { ctx.move(to: a); ctx.addLine(to: b) }
        ctx.strokePath()
        ctx.setLineWidth(4)
        ctx.setStrokeColor(CGColor(red: 0.55, green: 0.92, blue: 0.42, alpha: 1))
        for (a, b) in segs { ctx.move(to: a); ctx.addLine(to: b) }
        ctx.strokePath()
        return SKTexture(cgImage: ctx.makeImage()!)
    }

    // MARK: Input

    override func keyDown(with e: NSEvent) {
        let k = e.keyCode
        if e.isARepeat { return }
        keys.insert(k)
        let confirm = (k == 36 || k == 49 || k == 76)
        switch state {
        case .title:
            if confirm { state = .playing; hideMessage() }
        case .won:
            if confirm { loadLevel(levelIndex + 1); state = .playing; hideMessage() }
        case .failed:
            if confirm || k == 15 { restart() }
        case .finished:
            if confirm { loadLevel(0); state = .playing; hideMessage() }
        case .playing:
            switch k {
            case 126, 49, 13: jump()       // Up, Space, W
            case 125: squish()             // Down
            case 0: split()                // A
            case 15: restart()             // R
            default: break
            }
        }
    }

    override func keyUp(with e: NSEvent) { keys.remove(e.keyCode) }

    func restart() {
        loadLevel(levelIndex)
        state = .playing
        hideMessage()
    }

    var gdir: CGPoint { CGPoint(x: sin(angle), y: -cos(angle)) }

    func jump() {
        let g = gdir
        for b in blobs where b.groundT > 0 {
            var v = b.vel
            v = v - g * dot(v, g) - g * JUMP
            b.vel = v
            b.groundT = 0
            b.sv -= 2.5
        }
    }

    func squish() {
        for b in blobs {
            if !b.squished {
                b.squished = true
                b.setBodyRadius(b.radius * SQUISH)
            }
            b.squishT = 0.45
            b.sv -= 1.5
        }
    }

    func split() {
        let perp = CGPoint(x: cos(angle), y: sin(angle))
        let g = gdir
        var didSplit = false, blocked = false
        for b in blobs {
            let nr = b.radius / sqrt(2)
            guard nr >= MIN_R, !b.squished else { continue }
            let base = b.pos + g * (b.radius - nr - 1)
            let p1 = base + perp * (nr + 1), p2 = base - perp * (nr + 1)
            guard spaceFree(p1, nr) && spaceFree(p2, nr) else { blocked = true; continue }
            let v = b.vel
            removeBlob(b)
            let a = Blob(radius: nr, at: p1, vel: v + perp * 120)
            let c = Blob(radius: nr, at: p2, vel: v - perp * 120)
            a.sv = 2; c.sv = 2
            addBlob(a); addBlob(c)
            didSplit = true
        }
        if !didSplit {
            flashToast(blocked ? "No room to split here" : "Pieces can't get any smaller")
        }
    }

    func attract(_ dt: CGFloat) {
        guard blobs.count > 1 else { return }
        for a in blobs {
            var best: Blob? = nil
            var bd = CGFloat.infinity
            for b in blobs where b !== a {
                let d = len(b.pos - a.pos)
                if d < bd { bd = d; best = b }
            }
            if let b = best { a.vel = a.vel + norm(b.pos - a.pos) * (1100 * dt) }
        }
    }

    func tryMerge() {
        guard blobs.count > 1 else { return }
        let up = -gdir
        for i in 0..<blobs.count {
            for j in (i + 1)..<blobs.count {
                let a = blobs[i], b = blobs[j]
                guard !a.squished && !b.squished else { continue }
                if len(a.pos - b.pos) < a.radius + b.radius + 5 {
                    let ma = a.mass, mb = b.mass
                    let nr = min(FULL_R, sqrt(ma + mb))
                    let np = (a.pos * ma + b.pos * mb) * (1 / (ma + mb))
                    let big = ma >= mb ? a : b
                    let cands = [np, big.pos, np + up * (nr - min(a.radius, b.radius)), big.pos + up * (nr - big.radius)]
                    if let p = cands.first(where: { spaceFree($0, nr) }) {
                        let v = (a.vel * ma + b.vel * mb) * (1 / (ma + mb))
                        removeBlob(a); removeBlob(b)
                        let m = Blob(radius: nr, at: p, vel: v)
                        m.sv = 3
                        addBlob(m)
                        return
                    }
                }
            }
        }
    }

    // MARK: Loop

    override func update(_ t: TimeInterval) {
        let dt = CGFloat(lastTime == 0 ? 1.0 / 60 : min(1.0 / 20, t - lastTime))
        lastTime = t
        frameDt = dt
        clock += dt

        if state == .playing {
            timeLeft -= Double(dt)
            if timeLeft <= 0 {
                timeLeft = 0
                fail("Out of time!")
            }
            let dir: CGFloat = (keys.contains(124) ? 1 : 0) - (keys.contains(123) ? 1 : 0)
            angVel += (dir * SPIN_SPEED - angVel) * min(1, dt * 7)
            angle += angVel * dt
            physicsWorld.gravity = CGVector(dx: sin(angle) * GRAV, dy: -cos(angle) * GRAV)
            if keys.contains(1) { attract(dt); tryMerge() }
        }

        let g = gdir
        for b in blobs { updateBlob(b, dt, g) }
        if state == .playing { checkPickups() }
        updateHUD()
    }

    func updateBlob(_ b: Blob, _ dt: CGFloat, _ g: CGPoint) {
        let pb = b.node.physicsBody!
        if !pb.allContactedBodies().isEmpty { b.groundT = 0.12 } else { b.groundT -= dt }
        let v = b.vel
        let impact = dot(v - b.lastVel, -g)
        if impact > 120 { b.sv += min(impact, 900) * 0.004 }
        b.lastVel = v

        if b.squished {
            b.squishT -= dt
            if b.squishT <= 0 {
                if spaceFree(b.pos, b.radius) {
                    b.squished = false
                    b.setBodyRadius(b.radius)
                    b.sv += 1.5
                } else {
                    b.squishT = 0.05
                }
            }
        }
        let target: CGFloat = b.squished ? SQUISH : 1
        b.vis += (target - b.vis) * min(1, dt * 14)

        let acc = -240 * b.s - 13 * b.sv
        b.sv += acc * dt
        b.s = clamp(b.s + b.sv * dt, -0.3, 0.3)
        let breathe = 0.025 * sin(clock * 3 + b.phase)
        let sq = b.s + breathe
        b.shape.xScale = b.vis * (1 + sq)
        b.shape.yScale = b.vis * (1 - sq)
        b.shape.position = CGPoint(x: 0, y: -b.radius * b.vis * sq)

        let sv = rotVec(v, -angle)
        let look = norm(sv) * min(1, len(sv) / 300) * (b.radius * 0.07)
        for p in b.pupils { p.position = look }

        b.blinkT -= dt
        if b.blinkT <= 0 {
            b.blinkT = CGFloat.random(in: 2...5)
            b.eyes.run(.sequence([.scaleY(to: 0.1, duration: 0.06), .scaleY(to: 1, duration: 0.08)]))
        }
    }

    override func didSimulatePhysics() {
        for b in blobs {
            b.face.position = b.node.position
            b.face.zRotation = angle
        }
        updateCamera(frameDt)
    }

    func updateCamera(_ dt: CGFloat) {
        guard !blobs.isEmpty else { return }
        var c = CGPoint.zero, m: CGFloat = 0
        for b in blobs { c = c + b.pos * b.mass; m += b.mass }
        c = c * (1 / m)
        var spread: CGFloat = 0
        for b in blobs { spread = max(spread, len(b.pos - c) + b.radius) }
        let half = min(size.width, size.height) / 2
        let target = clamp((spread + 200) / half, 1, 2.4)
        cam.position = cam.position + (c - cam.position) * min(1, dt * 6)
        cam.zRotation = angle
        let s = cam.xScale + (target - cam.xScale) * min(1, dt * 3)
        cam.setScale(s)
    }

    func checkPickups() {
        for b in blobs {
            for s in seeds where s.parent != nil && s.name != "taken" {
                if len(s.position - b.pos) < b.effR + 14 {
                    s.name = "taken"
                    collected += 1
                    s.removeAllActions()
                    s.run(.sequence([.group([.scale(to: 2.2, duration: 0.25), .fadeOut(withDuration: 0.25)]),
                                     .removeFromParent()]))
                    if collected == totalSeeds { openPortal() }
                }
            }
            for t in thorns where len(t - b.pos) < b.effR + 12 {
                fail("Popped by a thornball!")
                return
            }
            if portalOpen && len(portalPos - b.pos) < b.effR + 18 {
                win()
                return
            }
        }
    }

    func openPortal() {
        portalOpen = true
        portal.run(.group([.fadeAlpha(to: 1, duration: 0.4), .scale(to: 1.2, duration: 0.4)]))
        portal.run(.repeatForever(.sequence([.scale(to: 1.3, duration: 0.5), .scale(to: 1.1, duration: 0.5)])))
        flashToast("All starseeds found — the portal is open!")
    }

    func fail(_ why: String) {
        state = .failed
        physicsWorld.speed = 0
        showMessage(why, "Press R or Enter to try again")
    }

    func win() {
        state = .won
        physicsWorld.speed = 0
        let secs = Int(timeLeft)
        if levelIndex + 1 >= LEVELS.count {
            state = .finished
            showMessage("You did it!", "Every level cleared with \(secs / 60):\(String(format: "%02d", secs % 60)) to spare on the last.\nPress Enter to play again")
        } else {
            showMessage("Level clear!", "\(secs / 60):\(String(format: "%02d", secs % 60)) left on the clock.\nPress Enter for the next level")
        }
    }

    func updateHUD() {
        hudLevel.text = "Level \(levelIndex + 1): \(LEVELS[levelIndex].name)"
        hudSeeds.text = "★ \(collected) / \(totalSeeds)" + (blobs.count > 1 ? "     jelly pieces: \(blobs.count)" : "")
        let s = Int(ceil(timeLeft))
        hudTime.text = "\(s / 60):\(String(format: "%02d", s % 60))"
        hudTime.fontColor = timeLeft < 15 ? rgb(1, 0.4, 0.4) : .white
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!

    func applicationDidFinishLaunching(_ n: Notification) {
        let rect = NSRect(x: 0, y: 0, width: 1280, height: 800)
        window = NSWindow(contentRect: rect, styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.title = "Jellyspin"
        window.minSize = NSSize(width: 800, height: 520)
        let view = SKView(frame: rect)
        view.ignoresSiblingOrder = false
        view.preferredFramesPerSecond = 120
        let scene = GameScene(size: rect.size)
        scene.scaleMode = .resizeFill
        view.presentScene(scene)
        window.contentView = view
        window.center()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(view)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
let mainMenu = NSMenu()
let appItem = NSMenuItem()
mainMenu.addItem(appItem)
let appMenu = NSMenu()
appMenu.addItem(withTitle: "Quit Jellyspin", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
appItem.submenu = appMenu
let winItem = NSMenuItem()
mainMenu.addItem(winItem)
let winMenu = NSMenu(title: "Window")
winMenu.addItem(withTitle: "Toggle Full Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
winItem.submenu = winMenu
app.mainMenu = mainMenu
app.run()
