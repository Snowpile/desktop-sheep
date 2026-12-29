import Foundation

/// Props and effects drawn around the pet, in body-space coordinates (negative rows reach
/// into the headroom above the pet).
extension PetArt {
    static func drawGearBehind(_ c: inout PixelCanvas, _ gear: Pose.Gear) {
        switch gear {
        case let .parachute(sway):
            drawParachute(&c, sway: sway)
        case let .meteor(frame):
            drawFlameTrail(&c, frame: frame)
        case let .jetpack(frame):
            drawJetpack(&c, frame: frame)
        case .none, .impact, .countdown, .hearts, .butterfly, .scuffle, .grip, .alert, .dirt, .gore:
            break
        }
    }

    static func drawGearInFront(_ c: inout PixelCanvas, _ gear: Pose.Gear) {
        if case let .impact(frame) = gear { drawImpact(&c, frame: frame) }
        if case let .jetpack(frame) = gear { drawJetFlame(&c, frame: frame) }
        switch gear {
        case let .countdown(n): drawCountdown(&c, digit: n)
        case let .scuffle(f): drawScuffle(&c, frame: f)
        case let .gore(f, meal): drawGore(&c, frame: f, size: PetArt.bodyLength(meal) / PetArt.bodyLength(.sheep))
        default: break
        }
    }

    /// Red drips off the tiger's chin while it chomps; afterwards the leftovers: a splat and
    /// a little skeleton in front of its paws.
    /// `size` is the meal's body length relative to a sheep's; the bones grow or shrink with it.
    private static func drawGore(_ c: inout PixelCanvas, frame f: Int, size: Double) {
        if f < gulpFrames.count {
            for (i, x) in [32, 34, 35].enumerated() {
                let len = 1 + (f + i * 2) % 4
                c.fill(x: x, y: 15, width: 1, height: len, 38)
                c[x, 15 + len] = 39
            }
            // Flecks flying off the bites.
            for k in 0..<3 {
                let t = (f + k * 3) % 6
                c[36 + t, 11 - t / 2 + k] = k == 1 ? 39 : 38
            }
            return
        }
        let spine = max(6, Int((8 * size).rounded())), ribTop = ground - max(4, Int((5 * size).rounded()))
        let skullX = 33 + spine, end = skullX + 3
        // A splat on the ground with the bones lying in it.
        c.fill(x: 31, y: ground, width: end - 30, height: 1, 38)
        c.fill(x: 33, y: ground - 1, width: end - 34, height: 1, 38)
        c[30, ground] = 39
        c[end + 1, ground] = 39
        // Tufts of the meal's fur left lying about.
        c.plot([(29, ground - 1), (30, ground - 2), (end + 1, ground - 1), (end + 2, ground - 2)], 40)
        c.plot([(29, ground), (end + 2, ground - 1)], 41)
        // Spine, ribs and a little round skull, outlined so they read against the splat.
        var bones = (33..<skullX).map { ($0, ground - 3) }
        for x in stride(from: 34, to: skullX - 1, by: 2) { bones += (ribTop...ground - 1).map { (x, $0) } }
        for y in ground - 5...ground - 3 { bones += (skullX...skullX + 2).map { ($0, y) } }
        bones += [(skullX, ground - 2), (skullX + 1, ground - 2)]
        let bone = Set(bones.map { [$0.0, $0.1] })
        for (x, y) in bones { for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1)] where !bone.contains([x + dx, y + dy]) {
            c[x + dx, y + dy] = 1
        } }
        c.plot(bones, 24)
        c[skullX + 1, ground - 4] = 1
        // Licking its lips: a pink tongue on alternate frames.
        if f % 2 == 1 { c.fill(x: 33, y: 15, width: 2, height: 2, 6) }
    }

    /// Small props drawn straight at sprite resolution, so every pixel is the same size.
    static func drawCrispGear(_ c: inout PixelCanvas, _ gear: Pose.Gear, lift: Int) {
        let at = { (x: Int, y: Int) in spritePoint(x, y, lift: lift) }
        switch gear {
        case let .hearts(f): drawHearts(&c, frame: f, at: at)
        case let .butterfly(f): drawButterfly(&c, frame: f, at: at)
        case .alert: drawAlert(&c, at: at)
        case let .dirt(f): drawDirt(&c, frame: f, at: at)
        default: break
        }
    }

    /// Copies a picture onto the canvas with its top-left at (x, y); "." is transparent.
    static func stamp(_ c: inout PixelCanvas, _ rows: [String], x: Int, y: Int, _ colors: [Character: UInt8]) {
        for (dy, row) in rows.enumerated() {
            for (dx, ch) in row.enumerated() { if let i = colors[ch] { c[x + dx, y + dy] = i } }
        }
    }

    /// Hearts rising from between the two pets, red with a pink shine.
    private static func drawHearts(_ c: inout PixelCanvas, frame f: Int, at: (Int, Int) -> (x: Int, y: Int)) {
        let heart = [".RR.RR.",
                     "RPRRRRR",
                     "RRRRRRR",
                     ".RRRRR.",
                     "..RRR..",
                     "...R..."]
        for (x, y) in [(33, -1 - f)] + (f >= 2 ? [(38, -4 - (f - 2))] : []) {
            let p = at(x, y)
            stamp(&c, heart, x: p.x - 2, y: p.y - 1, ["R": 21, "P": 6])
        }
    }

    /// Dirt clods thrown back between the hind legs, and a growing mound in front.
    private static func drawDirt(_ c: inout PixelCanvas, frame f: Int, at: (Int, Int) -> (x: Int, y: Int)) {
        // Clods spray up from the front paws and arc back over the pet, further along every frame.
        for i in 0..<5 {
            let t = Double((f + i) % 5) / 4 // 0 = leaving the paws, 1 = landing behind
            let p = at(30 - Int(t * 34), ground - 3 - Int(sin(t * .pi) * 30))
            if i % 2 == 0 {
                stamp(&c, ["LD.", "DDD", ".DD"], x: p.x - 1, y: p.y - 1, ["L": 35, "D": 36])
            } else {
                c.fill(x: p.x, y: p.y, width: 2, height: 2, 35)
            }
        }
        // A dark hole under the front paws with a mound piling up beside it.
        let hole = (at(29, ground), at(35, ground)), base = hole.0.y
        c.fill(x: hole.0.x - 1, y: base, width: hole.1.x - hole.0.x + 2, height: 1, 36)
        let pile = 3 + f % 2, mound = at(37, ground).x
        var heap = PixelCanvas(width: 9, height: pile + 1)
        heap.ellipse(cx: 4, cy: pile, rx: 4, ry: pile, 35)
        for y in 0...pile { for x in 0..<9 where heap.pixel(x, y) != 0 { c[mound - 4 + x, base - pile + y] = 35 } }
        c.fill(x: mound - 1, y: base - pile, width: 3, height: 1, 36)
        c.plot([(mound + 2, base - pile + 2), (mound - 3, base - 1)], 36)
    }

    /// A butterfly looping just ahead of and above the pet's nose.
    private static func drawButterfly(_ c: inout PixelCanvas, frame f: Int, at: (Int, Int) -> (x: Int, y: Int)) {
        let path = [(36, 6), (38, 4), (40, 3), (41, 5), (40, 7), (38, 8), (36, 9), (35, 7)]
        let (x, y) = path[f % path.count], p = at(x, y)
        let open = ["1.....1..",
                    ".1...1...",
                    "RO.1.OR..",
                    "OYO1OYO..",
                    "OOO1OOO..",
                    ".RR1RR...",
                    ".RR.RR..."]
        let folded = ["1...1",
                      ".1.1.",
                      ".O.O.",
                      "OOROO",
                      "OYOYO",
                      ".O1O.",
                      "..1..",
                      "..1.."]
        let colors: [Character: UInt8] = ["1": 1, "O": 22, "Y": 26, "R": 28]
        if f % 2 == 0 { stamp(&c, open, x: p.x - 3, y: p.y - 4, colors) }
        else { stamp(&c, folded, x: p.x - 2, y: p.y - 5, colors) }
    }

    /// A startled "!" with little shock lines either side.
    private static func drawAlert(_ c: inout PixelCanvas, at: (Int, Int) -> (x: Int, y: Int)) {
        let top = -9, p = at(32, top)
        stamp(&c, ["1111", "1RR1", "1RR1", "1RR1", "1RR1", "1RR1", "1RR1", "1RR1", "1111",
                   "....", "1111", "1RR1", "1RR1", "1111"], x: p.x - 1, y: p.y, ["1": 1, "R": 21])
        for (from, to) in [((27, top + 2), (28, top + 4)), ((37, top + 2), (36, top + 4)), ((26, top + 7), (28, top + 7)), ((38, top + 7), (36, top + 7))] {
            let a = at(from.0, from.1), b = at(to.0, to.1)
            line(&c, from: (a.x, a.y), to: (b.x, b.y), 1)
        }
    }

    /// A tumbling dust cloud with stars in front of the face.
    private static func drawScuffle(_ c: inout PixelCanvas, frame f: Int) {
        // A cartoon dust cloud of overlapping puffs that churns from frame to frame.
        let puffs = [(35, 24, 3), (40, 22, 4), (44, 25, 3), (39, 27, 3)]
        var cloud = PixelCanvas(width: c.width, height: c.height)
        cloud.originX = c.originX; cloud.originY = c.originY
        for (i, (x, y, r)) in puffs.enumerated() {
            cloud.disc(cx: x + (i + f) % 2, cy: y - (i + f + 1) % 2, r: r, 29)
        }
        for y in -20..<40 { for x in -10..<50 where cloud[x, y] != 0 {
            let edge = [cloud[x - 1, y], cloud[x + 1, y], cloud[x, y - 1], cloud[x, y + 1]].contains(0)
            let lower = cloud[x, y + 2] == 0
            c[x, y] = edge ? 30 : (lower ? 29 : 5)
        } }
        // Stars and a flailing paw popping out of the cloud.
        let star = [(0, -1), (-1, 0), (0, 0), (1, 0), (0, 1)]
        let s = [(34, 18), (45, 19), (41, 30)][f % 3]
        c.plot(star.map { ($0.0 + s.0, $0.1 + s.1) }, 26)
        let paw = [(46, 21), (33, 27), (43, 17), (37, 30)][f % 4]
        c.fill(x: paw.0, y: paw.1, width: 2, height: 2, 1)
    }

    /// Straight pixel line (Bresenham).
    static func line(_ c: inout PixelCanvas, from a: (Int, Int), to b: (Int, Int), _ color: UInt8) {
        var (x, y) = a
        let dx = abs(b.0 - x), dy = -abs(b.1 - y)
        let sx = x < b.0 ? 1 : -1, sy = y < b.1 ? 1 : -1
        var err = dx + dy
        while true {
            c[x, y] = color
            if x == b.0 && y == b.1 { return }
            let e2 = 2 * err
            if e2 >= dy { err += dy; x += sx }
            if e2 <= dx { err += dx; y += sy }
        }
    }

    /// Striped canopy above the pet with three strings down to its back.
    private static func drawParachute(_ c: inout PixelCanvas, sway: Int) {
        let cx = 17 + sway, top = -15, bottom = -6
        for (from, to) in [((cx - 13, bottom), (10, 15)), ((cx, bottom), (16, 13)), ((cx + 13, bottom), (22, 14))] {
            line(&c, from: from, to: to, 1)
        }
        for y in top...bottom {
            let t = Double(y - bottom) / Double(top - bottom) // 0 at rim, 1 at top
            let half = Int((14 * (1 - t * t)).squareRoot() * 3.75)
            for x in (cx - half)...(cx + half) {
                let edge = x == cx - half || x == cx + half || y == top
                let band = ((x - cx + 15) / 5) % 2 == 0
                c[x, y] = edge ? 1 : (band ? 21 : 14)
            }
        }
        // Scalloped rim.
        for x in stride(from: cx - 13, through: cx + 13, by: 2) { c[x, bottom + 1] = 1 }
    }

    /// Fire trailing up and behind a falling meteor pet.
    private static func drawFlameTrail(_ c: inout PixelCanvas, frame: Int) {
        let f = frame % 3
        let blobs: [(Int, Int, Int)] = [(12, 14, 9), (5, 7, 7), (0, 1, 5), (-3, -5, 3), (-5, -10, 2)]
        for (i, (x, y, r)) in blobs.enumerated() {
            let wobble = (i + f) % 3 - 1
            c.disc(cx: x + wobble, cy: y - wobble, r: r + (f == 1 ? 1 : 0), 28)
            if r > 2 { c.disc(cx: x + wobble + 1, cy: y - wobble + 1, r: r - 2, 27) }
            if r > 4 { c.disc(cx: x + wobble + 2, cy: y - wobble + 2, r: r - 4, 26) }
        }
        // Sparks.
        for (x, y) in [(-6 + f, 2 - f), (2 - f, -8 + f), (9 + f, 2 - f * 2)] { c[x, y] = 26 }
    }

    /// A little pack on the back.
    private static func drawJetpack(_ c: inout PixelCanvas, frame: Int) {
        c.fill(x: 5, y: 6, width: 7, height: 9, 1)
        c.fill(x: 6, y: 7, width: 5, height: 7, 31)
        c.fill(x: 6, y: 9, width: 5, height: 1, 21)
        c.fill(x: 4, y: 12, width: 2, height: 3, 1) // nozzle
    }

    /// Exhaust flame streaming back and down from the nozzle.
    private static func drawJetFlame(_ c: inout PixelCanvas, frame: Int) {
        let len = frame == 0 ? 7 : 10
        for i in 0..<len {
            let w = max(3 - i / 3, 1)
            let color: UInt8 = i < 2 ? 26 : (i < 5 ? 27 : 28)
            c.fill(x: 3 - i, y: 13 + i / 3 - w / 2, width: 1, height: w, color)
        }
    }

    /// Dust puffs spreading along the ground, a crack, and circling stars.
    private static func drawImpact(_ c: inout PixelCanvas, frame: Int) {
        let g = ground
        if frame < 5 {
            let spread = frame * 2
            for (x, r) in [(2 - spread, 2 + frame / 2), (32 + spread, 2 + frame / 2), (-2 - spread, 1), (36 + spread, 1)] {
                c.disc(cx: x, cy: g - r + 1, r: r, frame < 3 ? 29 : 30)
            }
        }
        line(&c, from: (6, g), to: (28, g), 33)
        let stars = [(0, -1), (1, 0), (0, 1), (-1, 0)]
        for i in 0..<3 {
            let angle = Double(frame) * 0.8 + Double(i) * 2.1
            let sx = 28 + Int((cos(angle) * 6).rounded()), sy = 8 + Int((sin(angle) * 2).rounded())
            c[sx, sy] = 26
            for (dx, dy) in stars { c[sx + dx, sy + dy] = 26 }
        }
    }
}
