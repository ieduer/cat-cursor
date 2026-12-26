import AppKit
import simd

// Packed controls also drive the browser renderer. Axis convention for
// painting coordinates is right/down. Positive relief faces the viewer.
typealias P4 = SIMD4<Float>
struct PaintedPose {
    let house: House
    var cell, rotation, bend, joints, pivot, contact, ripple: P4
    var previous: Float = 0, dissolve: Float = 0, curl: Float = 0
    var shadow: Float
    var dye, trim, accent, glint, edge: P4
    var track: [P4] { [cell,rotation,bend,joints,pivot,contact,ripple] }
}

// A single spring carries angular velocity across interruptions. Integrate
// analytically so a display running at 30/60/120 Hz sees the same response.
struct Response {
    var x: Float = 0, v: Float = 0
    mutating func approach(_ goal: Float, rate: Float, dt: Float, angular: Bool = false) {
        let gap = angular ? wrapAngle(x-goal) : x-goal
        let b = v+rate*gap, decay = exp(-rate*dt)
        x = goal+(gap+b*dt)*decay
        if angular { x = wrapAngle(x) }
        v = (v-rate*b*dt)*decay
    }
}

// State belongs to an animator, never to a shared material or renderer.
final class SurfaceMotion {
    private var yaw = Response(), roll = Response(), height = Response(), lateral = Response()
    private var side: Float = 1, last: Float = -1
    private var source: Float = 0, previous: Float = 0, remaining: Float = 0
    private var lag: Float = 0
    func reset() { last = -1 }

    func project(_ p: inout PaintedPose, facing: Float, time: Float, act: Act) {
        let first = last < 0 || time < last || time-last > 0.25
        let dt = first ? 0 : max(0,time-last)
        let contact = p.contact.z >= 0.999
        let horizontal = cos(facing)
        // Keep the same shoulder forward while hovering near the vertical.
        if first || contact || abs(horizontal) > 0.15 { side = horizontal < 0 ? -1 : 1 }
        // Keep the face on the near arc even when the pointer reverses
        // through the far vertical. A planted strike uses the measured angle.
        let look = p.rotation.x
        let target = side > 0 ? look : Float.pi-look
        let rate: Float = p.house == .chengyi ? 19 : (p.house == .xijing || p.house == .zhizhi ? 13 : 16)
        if first || contact {
            yaw = Response(x:wrapAngle(target)); roll = Response(x:p.rotation.z*side)
            height = Response(x:p.cell.z); lateral = Response(x:p.cell.y)
            lag = 0; remaining = 0
        } else {
            yaw.approach(target,rate:rate,dt:dt,angular:true)
            roll.approach(p.rotation.z*side,rate:act == .roll ? 33 : 19,dt:dt,angular:true)
            height.approach(p.cell.z,rate:34,dt:dt)
            lateral.approach(p.cell.y,rate:31,dt:dt)
            lag += (yaw.v-lag)*(1-exp(-7*dt))
            // Resolve only true clip boundaries. Locomotion and atlas wraps
            // keep their own continuous paired flow.
            if Int(source)/24 != Int(p.cell.x)/24 {
                if remaining < 0.5 { previous = source }
                remaining = 1
            }
            remaining = max(0,remaining-dt/0.18)
        }
        let bank = max(-1,min(1,yaw.v/14))
        let profile = max(-1,min(1,cos(yaw.x)/0.78))
        p.rotation.x = yaw.x
        p.rotation.w = profile
        p.curl = bank*(1-profile*profile)
        p.rotation.z = roll.x - (p.house.airborne ? 0.18 : 0.09)*bank
        p.cell.y = lateral.x
        p.cell.z = height.x + (p.house.airborne ? 4 : -3)*abs(bank)
        p.ripple.x -= max(-0.065,min(0.065,lag*0.004))
        p.ripple.w += 0.024*bank
        p.bend.x += 6*bank
        p.bend.w -= min(7,max(-7,lag*0.6))
        p.previous = previous; p.dissolve = smooth(remaining)
        source = p.cell.x
        last = time
    }
}

extension House {
    private static var icons: [House:CGImage] = [:]
    func resource(_ ext: String, icon: Bool = false) -> URL? {
        let name = rawValue + (icon ? "-icon" : "")
        if Bundle.main.bundleIdentifier == "local.catcursor" {
            return Bundle.main.url(forResource:name,withExtension:ext,subdirectory:"Beasts")
        }
        return URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
            .appendingPathComponent("Beasts/\(name).\(ext)")
    }
    var icon: CGImage? {
        if let image = Self.icons[self] { return image }
        guard let url = resource("webp",icon:true),
              let src = CGImageSourceCreateWithURL(url as CFURL,nil),
              let image = CGImageSourceCreateImageAtIndex(src,0,nil) else { return nil }
        Self.icons[self] = image
        return image
    }

    // Head centre and near shoulder in the reference exposure, on a
    // normalized 0...1 plane. The dorsal and caudal fields differ by species.
    var anchors: P4 {
        switch self {
        case .gewu: return P4(0.72,0.43,0.55,0.56)
        case .zhizhi: return P4(0.72,0.45,0.53,0.50)
        case .chengyi: return P4(0.70,0.53,0.53,0.59)
        case .zhengxin: return P4(0.73,0.45,0.56,0.61)
        case .mingde: return P4(0.55,0.48,0.48,0.60)
        case .zhishan: return P4(0.77,0.56,0.59,0.63)
        case .xinmin: return P4(0.71,0.43,0.56,0.57)
        case .xijing: return P4(0.77,0.43,0.54,0.57)
        case .hongyi: return P4(0.75,0.35,0.60,0.54)
        }
    }
    var period: Float { [1.32,1.48,0.66,1.48,1.12,1.4,1.51,1.54,1.1][House.allCases.firstIndex(of:self)!] }
    func exposure(_ act: Act, _ t: Float, _ phase: Float) -> Float {
        switch act {
        case .leftPaw, .rightPaw, .bothPaws:
            let mark: Float = act == .leftPaw ? 11 : (act == .rightPaw ? 85 : 38)
            let end: Float = act == .leftPaw ? 23 : (act == .rightPaw ? 95 : 47)
            // Direct contact, a brief hold, then a controlled release.
            let q = clamp01((t-0.16)/((act.duration ?? 0.42)-0.16))
            return mix(mark,end,q*(1.38-0.38*q))
        case .sleep: return 48+10+sin(t*1.7)
        case .wake: return 58+13*smooth(t/0.9)
        case .stretch: return 48+23*clamp01(t/1.3)
        case .fall: return 96+23*smooth((t-0.5)/1.8)
        case .meow: return 23*clamp01(t/1.1)
        // Preserve the same playhead across all continuous locomotion.
        // Transfer the gait to the limbs and trunk below instead of cycling
        // an attack clip when the pointer passes the running threshold.
        default: return 120+min(23.999,24*phase)
        }
    }

    // Measured in the 160-unit contact sheet. Each stroke has a different
    // leading extremity (claw, hoof, bill or rostrum). Do not align the
    // bounding box of the whole animal to the click.
    var contacts: [V2] {
        switch self {
        case .gewu: return [V2(143,91),V2(128,99),V2(128,96)]
        case .zhizhi: return [V2(132,94),V2(137,53),V2(142,66)]
        case .chengyi: return [V2(136,74),V2(130,36),V2(133,72)]
        case .zhengxin: return [V2(142,92),V2(143,54),V2(145,99)]
        case .mingde: return [V2(128,118),V2(130,90),V2(118,103)]
        case .zhishan: return [V2(145,110),V2(148,103),V2(145,108)]
        case .xinmin: return [V2(141,91),V2(146,54),V2(141,94)]
        case .xijing: return [V2(140,65),V2(131,17),V2(144,50)]
        case .hongyi: return [V2(144,66),V2(126,52),V2(140,88)]
        }
    }

    func frame(_ p: Pose, _ s: Style, _ heading: Float, _ time: Float, _ wind: Float, _ hit: Float,
               _ actor: Animator?, _ shadow: Float, _ bones: Bool) -> RigFrame {
        let act = actor?.act ?? .idle, age = actor?.t ?? time
        let phase = actor?.paintPhase ?? frac(time/period)
        let slot = exposure(act,age,phase)
        let beat = phase*2 * .pi
        let stride = (actor?.phase ?? 0)*2 * .pi
        let bank = actor?.bank ?? 0, follow = actor?.followThrough ?? 0
        let active = 1-p.tuck
        let lift = sin(beat-0.48)*active
        let tailBeat = sin(beat-1.35)*active
        let gait = wind*sin(stride)
        let carried = act == .drag ? 1 as Float : 0
        let rest = House.styles.first { $0.house == self }!
        func tint(_ value: String, _ base: String) -> P4 {
            value == base ? .zero : NSColorCache.rgba(value)
        }
        let facing = heading - (actor?.spin ?? 0)
        let sign: Float = cos(facing) < 0 ? -1 : 1
        let yaw = min(-0.075,0.28*sin(facing)+0.22*p.headYaw+0.12*bank+0.07*lift-0.34)
        let tilt = 0.16*p.headPitch + 0.07*sin(time*2.2)+0.08*lift-0.1*gait
        var roll = (act == .roll ? wrapAngle(actor?.rollAngle ?? 0) : p.rollX*0.24) + p.headRoll*0.31
        roll += (airborne ? 0.09 : 0.042)*lift - 0.12*bank + 0.065*gait
        roll += carried * (0.22+0.12*sin(time*5))
        let tuck = p.tuck
        let arc = act == .fall || act == .purr ? actor?.spin ?? 0 : 0
        let side = clamp01((p.fr.x-p.fl.x)/12+0.5)
        let tap = (act == .leftPaw || act == .rightPaw || act == .bothPaws) ? hit : 0
        let scale: Float = (self == .chengyi ? 157 : 148) * (1-0.13*tuck)
        let bob = (p.chest.z-34)*0.23 + p.lift*0.56 + sin(time*2.1)*1.4
        let rise = (airborne ? 6 : 0) + bob + 3*wind - 12*tuck + (airborne ? 4.5 : 1.5)*lift + 4*abs(gait)
        let floor: Float = 111 + rise
        var x: Float = 120 + sign*(8*sin(arc)+1.7*tailBeat-3*wind)
        var y: Float = floor + 3*(1-cos(arc))
        var contact = P4.zero
        if tap > 0 {
            let point = contacts[act == .leftPaw ? 0 : (act == .rightPaw ? 1 : 2)]
            let dx = (point.x/160-0.5)*scale, dy = (0.5-point.y/160)*scale
            roll -= tap*(atan2(dy,dx)+0.64)
            contact = P4(dx,dy,tap,0)
            let along = dx*cos(yaw)
            let vertical = dy*cos(tilt)+dx*sin(yaw)*sin(tilt)
            x = mix(x,120+33*cos(facing)-sign*(along*cos(roll)-vertical*sin(roll)),tap)
            y = mix(y,58+14*sin(facing)-along*sin(roll)-vertical*cos(roll),tap)
        }
        let flap = sin(beat)
        let wing: Float = winged ? 8*flap : (self == .xijing ? 4*flap : 0)
        let near = (p.fl.z-p.fr.z)*0.21 + (0.5-side)*tap*10
        let tail = p.tailSide*5 + 5*tailBeat + p.hip.y*0.36-9*follow
        let bend = P4(p.head.y*0.42+5*p.headYaw,wing,near,tail)
        let pivot = P4(0.17*p.squash-0.08*tuck,0.22*p.headRoll,0.11*p.headPitch,0.08*sin(arc))
        let swing = (p.fl.x-p.fr.x)*0.003
        let reach = max(-0.06,min(0.06,swing))*(1-tap)
        let give = (1-tap)*active
        let lag: Float = (self == .xijing || self == .zhizhi ? 0.067 : 0.035)*tailBeat
        let ripple = P4((lag-0.055*follow)*give,(winged ? 0.054 : 0.016)*flap*give,
                        reach,(0.035*lift+0.04*bank)*give)
        var paint = PaintedPose(house:self, cell:P4(Float(slot),x,y,scale),
            rotation:P4(yaw+0.22*sin(arc),tilt,roll,sign), bend:bend, joints:anchors,pivot:pivot,contact:contact,ripple:ripple,
            shadow:shadow, dye:tint(s.fur,rest.fur),trim:tint(s.fur2,rest.fur2),
            accent:tint(s.accessoryColor,rest.accessoryColor),glint:tint(s.eye,rest.eye),
            edge:SIMD4(NSColorCache.rgba(s.outline).xyzRGB,s.outlineWidth))
        if let actor, !actor.exportLocalTracks {
            actor.surface.project(&paint,facing:facing,time:time,act:act)
        } else if sign < 0 {
            paint.rotation.x = .pi-paint.rotation.x
            paint.rotation.z *= -1
        }
        x = paint.cell.y; y = paint.cell.z
        var f = RigFrame()
        f.painted = paint
        func anchor(_ u: Float, _ v: Float) -> V2 {
            V2(x+(u-0.5)*scale*cos(paint.rotation.x),y+(0.5-v)*scale)
        }
        f.head = anchor(anchors.x,anchors.y)
        f.earTop = V2(f.head.x,y+scale*0.34)
        f.paw = V2(120+33*cos(facing),58+14*sin(facing))
        if bones {
            let chest = anchor(anchors.z,anchors.w), hip = anchor(0.36,0.61)
            f.bones = [[anchor(0.12,0.56),hip,chest,f.head],
                       [chest,anchor(0.57,winged ? 0.4 : 0.7),anchor(winged ? 0.24 : 0.72,winged ? 0.2 : 0.83)],
                       [hip,anchor(0.31,0.75),anchor(0.22,0.85)]]
        }
        return f
    }
}

private extension SIMD4 where Scalar == Float {
    var xyzRGB: V3 { V3(x,y,z) }
}
