import AppKit

/// One frame of mouse state. The live app reads it from the system; the self-test feeds a script.
struct MouseSample {
    var p = CGPoint.zero
    var left = false, right = false, other = false        // currently held
    var leftClicks = 0, rightClicks = 0, otherClicks = 0  // new presses since last frame
    var scroll: CGFloat = 0
    var volume: Float? = nil                              // set when the volume just changed
    var busy = false, small = false, typed = false
}

/// Decides what the cat does and where it stands. Position is the cat's feet, in screen points.
final class Follower {
    let anim = Animator()
    var pos = CGPoint(x: 400, y: 400)
    var size: CGFloat = 1                 // points per rig unit
    var allowSleep = true
    var idleToy:IdleToy = .off
    var toyAllowed=false
    var toyGame=ToyGame()
    var spider = false { didSet { anim.spider=spider } }
    /// Calm mode keeps functional pointer responses and reduces spontaneous
    /// decorative gestures and shake-driven full-body spinning.
    var reducedMotion = false { didSet { anim.reducedMotion = reducedMotion } }
    private(set) var shrink: CGFloat = 1
    private(set) var idle: Double = 0
    private(set) var gap: CGFloat = 0
    private(set) var cue: Act?            // set for the one frame where a move with a sound begins
    private var last: CGPoint?
    private var trail: CGPoint?           // dragged behind the pointer like a leash, so the cat faces where it is going
    private var velocity = 0.0
    private var glide = CGPoint.zero
    private var wanted: Float = -2.3
    private var downAt: CGPoint?, dragging = false, scrollIdle: Double = 9
    private var reversals: [(at: Double, speed: Double)] = [], dirX: CGFloat = 0, runX: CGFloat = 0, runStart: Double = 0
    private var clock: Double = 0, cooldown: Double = 0, nextStretch = 14.0

    func step(_ dt: Double, _ m: MouseSample) {
        // A paused display link may return an invalid delta. Do not let it
        // poison direction, spring velocity or the next pointer contact.
        guard dt.isFinite, dt > 0 else { return }
        clock += dt; cooldown -= dt; cue = nil
        let oldBody = pos
        let from = last ?? m.p; last = m.p
        let dx = m.p.x - from.x, moved = hypot(dx, m.p.y - from.y)
        let wasIdle = idle
        let activeInput = moved > 0 || m.leftClicks + m.rightClicks + m.otherClicks > 0 || m.scroll != 0
        toyGame.step(dt,kind:idleToy,allowed:toyAllowed && !reducedMotion && !spider && anim.house==nil,interrupted:activeInput || m.typed || m.busy || m.left || m.right || m.other || m.volume != nil)
        if activeInput { idle = 0 } else { idle += dt }
        if idle < wasIdle { nextStretch = .random(in: 12...17) }
        shrink += ((m.small ? 0.62 : 1) - shrink) * CGFloat(1 - exp(-12 * dt))
        let k = size * shrink, act = anim.act

        // Shake: several quick left-right reversals. Speed tells petting from shaking.
        if dx != 0 {
            if dx * dirX < 0 {
                if abs(runX) > 14, clock - runStart < 0.6 { reversals.append((clock, Double(abs(runX)) / max(0.01, clock - runStart))) }
                runX = 0; runStart = clock
            }
            if runX == 0 { runStart = clock - dt }
            runX += dx; dirX = dx
        }
        reversals.removeAll { clock - $0.at > 1.3 }
        var shake: Act?
        if reversals.count >= 5, cooldown <= 0, !m.left, !reducedMotion {
            let v = reversals.map(\.speed).reduce(0, +) / Double(reversals.count)
            shake = v > 1100 ? .fall : .purr
            reversals.removeAll(); cooldown = 3
        }

        // Where to look and stand: paws just behind the pointer.
        let reach: Float = 33
        func paw(_ h: Float) -> CGPoint { let g = projectGround(cos(h) * reach, sin(h) * reach); return CGPoint(x: CGFloat(g.x) * k, y: CGFloat(g.y) * k - 1) }
        let to = CGPoint(x: m.p.x - pos.x, y: m.p.y - pos.y), dist = hypot(to.x, to.y)
        let tail = trail ?? m.p, pull = CGPoint(x: m.p.x - tail.x, y: m.p.y - tail.y), leash = hypot(pull.x, pull.y), reachLeash = 12 * k
        trail = tail
        if leash > reachLeash {
            trail = CGPoint(x: m.p.x - pull.x / leash * reachLeash, y: m.p.y - pull.y / leash * reachLeash)
            wanted = atan2(Float(pull.y) / 0.62, Float(pull.x))
        }
        else if idle > 0.35, !m.left, act != .fall, act != .purr {
            // Settle facing the viewer, so the body never hides what the pointer is on for long.
            wanted = cos(wanted) <= 0 ? -2.35 : -0.8
        }
        let locked = (act == .fall || act == .purr) && !anim.finished
        if !locked {
            var turn = wrapAngle(wanted - anim.heading)
            // Turn around through the front, so the face stays in view.
            if abs(turn) > 2.2, sin(wanted) < 0.4, sin(anim.heading + turn / 2) > 0.1 { turn -= turn > 0 ? 2 * .pi : -2 * .pi }
            let maxTurn = Float(dt) * 15, now = max(-maxTurn, min(maxTurn, turn * Float(1 - exp(-18 * dt))))
            anim.heading = wrapAngle(anim.heading + now)
            anim.turnRate += (now / Float(dt) - anim.turnRate) * Float(1 - exp(-20 * dt))
        } else { anim.turnRate = 0 }
        let q = paw(anim.heading), goal = CGPoint(x: m.p.x - q.x, y: m.p.y - q.y)
        let ex = goal.x - pos.x, ey = goal.y - pos.y, err = hypot(ex, ey)
        gap = dist
        var speed: CGFloat = 0
        // Busy spinning or purring: stay put, but glide along if the pointer leaves.
        let pullIn = locked ? max(0, 1 - 90 / max(err, 1)) : 1
        if anim.house == nil && m.leftClicks + m.rightClicks + m.otherClicks > 0 {
            // Place the paw on the new target even if the last movement outran the body.
            pos = goal
            velocity = 0; glide = .zero
        } else {
            // Integrate the exact critical-damping solution. The guardian
            // retains its established rates/foot planting; Midnight now has
            // momentum continuity rather than stopping on every target sample.
            let rate: CGFloat = anim.house != nil ? (dragging ? 43 : 23) : (m.left ? 48 : 28)
            let h = CGFloat(dt), decay = exp(-rate*h)
            func advance(_ delta: CGFloat, _ v: inout CGFloat) -> CGFloat {
                let gap = delta*pullIn, b = v-rate*gap
                v = (v-rate*b*h)*decay
                return gap*(1-decay)+b*h*decay
            }
            let mx = advance(ex,&glide.x), my = advance(ey,&glide.y)
            pos.x += mx; pos.y += my
            speed = hypot(mx,my)/max(h,0.0001)
        }
        if anim.house != nil || spider {
            anim.tapPoint = originU + V2(Float((m.p.x-pos.x)/k),Float((m.p.y-pos.y)/k))
        } else { anim.tapPoint = nil }
        let unit = speed / k   // rig units per second
        let push = (Double(unit) - velocity) * (1 - exp(-9 * dt)); velocity += push
        anim.push = max(-1, min(1, Float(push / dt) / 2200))

        // Pick the move, most urgent first.
        anim.held = m.left || m.right || m.other
        if m.leftClicks > 0 { downAt = m.p }
        if !m.left { downAt = nil; dragging = false } else if let d = downAt, hypot(m.p.x - d.x, m.p.y - d.y) > 6 { dragging = true }
        scrollIdle = m.scroll != 0 ? 0 : scrollIdle + dt
        let moving = unit > 26 || err > 9 * k
        if m.leftClicks > 0 { anim.play(.leftPaw, restart: true); cue = .leftPaw }
        else if m.rightClicks > 0 { anim.play(.rightPaw, restart: true); cue = .rightPaw }
        else if m.otherClicks > 0 { anim.play(.bothPaws, restart: true); cue = .bothPaws }
        else if let s = shake {
            if s == .fall { anim.heading = cos(anim.heading) <= 0 ? -2.75 : -0.4; wanted = anim.heading }
            anim.play(s, restart: true); cue = s
        }
        else if dragging { anim.play(.drag) }
        else if let v = m.volume {
            anim.loudness = v
            let again = act == .meow
            anim.play(.meow, restart: true); cue = .meow
            if again { anim.step(0.13) }          // already talking: skip the pop-in
        }
        else if act.duration != nil, !anim.finished, !(moving && (act == .stretch || act == .wake) && dist > 70 * k) { }
        else if scrollIdle < 0.32, abs(m.scroll) > 0 || act == .roll { if act != .roll { cue = .roll }; anim.play(.roll) }
        else if act == .sleep, (activeInput || !allowSleep), (dist < 90 * k || !moving) { anim.play(.wake) }
        else if moving { anim.play(unit > (act == .run ? 190 : 260) ? .run : .walk) }
        else if m.busy { anim.play(.loading) }
        else if act == .sleep, idle < 0.1 { anim.play(.wake) }
        else if idle > 40, allowSleep, !anim.held { anim.play(.sleep) }
        else if toyGame.beat != nil { anim.play(.sit) }
        else if idle > 6 { if !reducedMotion, idle > nextStretch { nextStretch = idle + .random(in: 14...24); anim.play(.stretch, restart: true) } else { anim.play(.sit) } }
        else { anim.play(.idle) }

        anim.gait = anim.act == .run ? Float(min(3.4, max(2, unit / 120))) : Float(min(2.6, max(1.1, unit / 55)))
        if let house = anim.house, !house.airborne, house != .zhizhi, anim.act == .walk || anim.act == .run {
            // One support interval sweeps twice the reach past the body.
            // Cap only the very fastest cursor excursions.
            let run = smooth((anim.wind-0.48)/0.48)
            let travel = 2*mix(52,99,run)*157/597 / mix(0.64,0.33,run)
            anim.gait = min(4.25,Float(unit)/travel)
        }
        if m.scroll != 0 { anim.rollSpeed = max(4, min(16, Float(abs(m.scroll)) * 1.1 + 4)) * (m.scroll > 0 ? -1 : 1) }
        anim.toyBeat=(anim.act == .sit || anim.act == .idle) ? toyGame.beat:nil
        if spider { anim.spiderSkeleton.moved(V2(Float((pos.x-oldBody.x)/k),Float((pos.y-oldBody.y)/(k*0.56))),heading:anim.heading) }
        anim.step(Float(dt))
    }
    func jump(to p: CGPoint) {
        // A relocated overlay is not a high-speed mouse movement. Clear the
        // old screen's leash, momentum and shake streak; preserve action/pose.
        pos = p; last = p; trail = p; glide = .zero; velocity = 0; idle = 0
        reversals.removeAll(keepingCapacity: true); dirX = 0; runX = 0; runStart = clock
        wanted = anim.heading
        toyGame.reset();anim.toyBeat=nil
        if spider { anim.spiderSkeleton.reset() }
    }
}
