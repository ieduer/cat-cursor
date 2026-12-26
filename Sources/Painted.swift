import AppKit
import simd

// Packed controls also drive the browser renderer. Axis convention for
// painting coordinates is right/down. Positive relief faces the viewer.
typealias P4 = SIMD4<Float>
struct PaintedPose {
    let house: House
    var anatomy: Anatomy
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
    private var last: Float = -1
    private var source: Float = 0, previous: Float = 0, remaining: Float = 0
    private var lag: Float = 0, drive = Response(), trailing = Response()
    private var lastBody: Anatomy?, outgoing: Anatomy?
    func reset() { last = -1 }

    func project(_ p: inout PaintedPose, facing: Float, time: Float, act: Act, acceleration: Float) {
        let first = last < 0 || time < last || time-last > 0.25
        let dt = first ? 0 : max(0,time-last)
        // A continuous near-side arc leaves no left/right switch on a
        // vertical gesture. A tap changes the contact point, never the yaw.
        let horizontal = cos(facing)
        // Continuous through a vertical reversal. Keep a profile on
        // diagonal travel without a step when the leading shoulder changes.
        let side = horizontal*sqrt(1.12/(0.12+horizontal*horizontal))
        let target = -.pi/2 + (.pi/2+p.rotation.x)*side
        let rate: Float = p.house == .chengyi ? 19 : (p.house == .xijing || p.house == .zhizhi ? 14 : 16)
        if first {
            yaw = Response(x:wrapAngle(target)); roll = Response(x:p.rotation.z*side)
            height = Response(x:p.cell.z); lateral = Response(x:p.cell.y)
            lag = 0; remaining = 0; outgoing = nil; drive = Response(); trailing = Response()
        } else {
            yaw.approach(target,rate:rate,dt:dt,angular:true)
            roll.approach(p.rotation.z*(act == .roll ? (side < 0 ? -1 : 1) : side),rate:act == .roll ? 33 : 19,dt:dt,angular:true)
            height.approach(p.cell.z,rate:34,dt:dt)
            lateral.approach(p.cell.y,rate:31,dt:dt)
            lag += (yaw.v-lag)*(1-exp(-7*dt))
            drive.approach(acceleration,rate:25,dt:dt)
            trailing.approach(drive.x,rate:12,dt:dt)
            // Preserve limb phase when only the gait changes.
            if Int(source)/24 != Int(p.cell.x)/24 {
                previous = source; outgoing = lastBody
                remaining = 1
            }
            remaining = max(0,remaining-dt/0.18)
        }
        let bank = max(-1,min(1,yaw.v/12))
        let profile = max(-1,min(1,cos(yaw.x)/0.78))
        p.rotation.x = yaw.x
        p.rotation.w = profile
        p.curl = (0.74*bank+0.26*max(-1,min(1,lag/8)))*(1-0.74*profile*profile)
        p.rotation.z = roll.x - (p.house.airborne ? 0.18 : 0.09)*bank
        p.cell.y = lateral.x
        p.cell.z = height.x + (p.house.airborne ? 4 : -3)*abs(bank)
        p.ripple.x -= max(-0.065,min(0.065,lag*0.004))
        p.ripple.w += 0.024*bank
        p.bend.x += 6*bank
        p.bend.w -= min(7,max(-7,lag*0.6))
        p.previous = previous; p.dissolve = smooth(remaining)
        if let from = outgoing, remaining > 0, p.contact.z == 0 {
            let k = p.dissolve*remaining
            for i in p.anatomy.parts.indices {
                p.anatomy.parts[i] += (from.parts[i]-p.anatomy.parts[i])*k
            }
            for i in p.anatomy.spine.indices {
                p.anatomy.spine[i] += (from.spine[i]-p.anatomy.spine[i])*k
            }
        }
        // Load the shoulders on braking. Tail and wing tips keep moving
        // after the weight settles. Leave planted paws and taps untouched.
        let free = 1-p.contact.z
        let load = drive.x*free, drag = (drive.x-trailing.x)*free
        let swimming = p.house == .xijing, flying = p.house.winged
        for i in stride(from: 0, to: p.anatomy.parts.count, by: 4) {
            let slot = Int(p.anatomy.parts[i].w)
            if slot == 0 {
                p.anatomy.parts[i+2].x += (swimming ? 0.12 : 0.08)*load
                if !swimming {
                    p.anatomy.parts[i].x += 7*drag
                    p.anatomy.parts[i].y += 10*load
                }
            } else if flying && (slot == 1 || slot == 2) {
                p.anatomy.parts[i+3].x -= 0.32*drag
                p.anatomy.parts[i+2].y += 0.11*load
            } else if slot == (swimming ? 1 : flying ? 3 : 2) {
                p.anatomy.parts[i+3].x += 0.39*drag
                p.anatomy.parts[i+2].x += 0.16*load
            }
        }
        if p.contact.z > 0 {
            // A bird can dive towards the viewer. Distribute the dip
            // between pitch and roll as the bill crosses the camera.
            let dive: Float = p.house.winged ? 1.17 : (p.house == .xijing ? 0.81 : (p.house == .zhizhi ? 0.34 : 0))
            let weight = p.contact.z
            let front = -sin(yaw.x)
            p.rotation.y = mix(p.rotation.y,dive*front,weight)
            p.rotation.z = mix(p.rotation.z,-max(0.13,dive)*cos(yaw.x),weight)
            roll.x = p.rotation.z
            let dx = p.contact.x, dy = p.contact.y, dz = p.contact.w
            let along = dx*cos(yaw.x)+dz*sin(yaw.x)
            let depth = dz*cos(yaw.x)-dx*sin(yaw.x)
            let vertical = dy*cos(p.rotation.y)-depth*sin(p.rotation.y)
            let perspective = 420/(420-dy*sin(p.rotation.y)-depth*cos(p.rotation.y))
            let x = perspective*(along*cos(p.rotation.z)-vertical*sin(p.rotation.z))
            let y = perspective*(along*sin(p.rotation.z)+vertical*cos(p.rotation.z))
            p.cell.y = mix(p.cell.y,120+33*cos(facing)-x,p.contact.z)
            p.cell.z = mix(p.cell.z,58+14*sin(facing)-y,p.contact.z)
            // Start a drag or release from the last planted position.
            lateral.x = p.cell.y; height.x = p.cell.z
        }
        lastBody = p.anatomy
        source = p.cell.x
        last = time
    }
}

extension House {
    private static var icons: [House:CGImage] = [:]
    func resource(_ ext: String, icon: Bool = false, skin: Bool = false) -> URL? {
        let name = rawValue + (icon ? "-icon" : skin ? "-skin" : "")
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
    // Pupil and upper lid on the untouched head atlas rectangle.
    var pupil: V2 {
        switch self {
        case .gewu: return V2(0.85,0.45)
        case .zhizhi: return V2(0.80,0.58)
        case .chengyi: return V2(0.625,0.153)
        case .zhengxin: return V2(0.859,0.56)
        case .mingde: return V2(0.854,0.195)
        case .zhishan: return V2(0.782,0.536)
        case .xinmin: return V2(0.723,0.44)
        case .xijing: return V2(0.80,0.253)
        case .hongyi: return V2(0.862,0.24)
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

    func frame(_ p: Pose, _ s: Style, _ heading: Float, _ time: Float, _ wind: Float, _ hit: Float,
               _ actor: Animator?, _ shadow: Float, _ bones: Bool) -> RigFrame {
        let act = actor?.act ?? .idle, age = actor?.t ?? time
        let phase = actor?.exportCycle ?? actor?.paintPhase ?? frac(time/period)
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
        let bias: Float = winged ? -0.52 : -0.24
        let yaw = min(-0.09,0.27*sin(facing)+0.24*p.headYaw+0.13*bank+0.04*lift+bias)
        let tilt = -0.12+0.16*p.headPitch + 0.04*sin(time*2.2)+0.06*lift-0.07*gait
        var roll = (act == .roll ? wrapAngle(actor?.rollAngle ?? 0) : p.rollX*0.24) + p.headRoll*0.31
        roll += (airborne ? 0.055 : 0.023)*lift - 0.12*bank + 0.065*gait
        roll += carried * (0.22+0.12*sin(time*5))
        if self == .xijing { roll += -0.03-0.11*wind+0.11*sin(beat+0.15) }
        if self == .chengyi { roll += 0.18*(1-wind)-0.13*wind }
        if !airborne && self != .zhizhi && act != .roll { roll *= 0.37 }
        let tuck = p.tuck
        let arc = act == .fall || act == .purr ? actor?.spin ?? 0 : 0
        let side = clamp01((p.fr.x-p.fl.x)/12+0.5)
        let tap = (act == .leftPaw || act == .rightPaw || act == .bothPaws) ? hit : 0
        let size: Float = self == .zhizhi ? 166 : (winged ? 150 : 157)
        let scale = size*(1-0.13*tuck-(winged || self == .xijing ? 0.11 : 0.055)*tap)
        let bob = (p.chest.z-34)*0.23 + p.lift*0.56 + sin(time*2.1)*1.4
        let rise = (airborne ? 6 : 0) + bob + 3*wind - 12*tuck + (airborne ? 4.5 : 1.5)*lift + 4*abs(gait)
        let ground = !airborne && self != .zhizhi
        let hover: Float = self == .chengyi ? 2.3*sin(beat*3-0.72) :
            (self == .xijing ? 10*sin(beat-0.67)*active : (winged ? 6*sin(beat-1.2)*active : 0))
        let floor: Float = ground ? 99 + 0.36*p.lift + 0.6*sin(time*2.4) : (winged ? 96 : 104) + rise + hover
        var x: Float = 120 + sign*(8*sin(arc)+1.7*tailBeat-3*wind)
        var y: Float = floor + 3*(1-cos(arc))
        let anatomy = Anatomy(self,p,time,beat,wind,hit,cycle:actor?.phase ?? 0)
        var contact = P4.zero
        if tap > 0 {
            let tip = anatomy.tip(self,act == .rightPaw)
            let squash = 0.17*p.squash-0.08*tuck
            let dx = tip.x*scale/597, dy = -tip.y*(1+squash)*scale/597
            let dz = tip.z*scale/597
            contact = P4(dx,dy,tap,dz)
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

        var paint = PaintedPose(house:self, anatomy:anatomy, cell:P4(Float(slot),x,y,scale),
            rotation:P4(yaw+0.22*sin(arc),tilt,roll,sign), bend:bend, joints:anchors,pivot:pivot,contact:contact,ripple:ripple,
            shadow:shadow, dye:tint(s.fur,rest.fur),trim:tint(s.fur2,rest.fur2),
            accent:tint(s.accessoryColor,rest.accessoryColor),glint:tint(s.eye,rest.eye),
            edge:SIMD4(NSColorCache.rgba(s.outline).xyzRGB,s.outlineWidth))
        paint.joints.z = pupil.x; paint.joints.w = pupil.y
        paint.ripple.y = actor?.eyes == .closed ? 0 : (actor?.eyes == .happy ? 0.36 : p.eyeOpen)
        paint.ripple.z = 0.8+0.2*sin(time*3.3+p.headYaw)
        paint.ripple.w = max(-1,min(1,p.headYaw*1.7+bank*0.6))
        if let actor, !actor.exportLocalTracks {
            actor.surface.project(&paint,facing:facing,time:time,act:act,acceleration:actor.push)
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
