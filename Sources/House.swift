import simd
import Foundation

/// The nine houses of 九院爭鋒. Each species shares Midnight's rig, eyes and
/// ground plane. The painted materials retain their original eyes and colours.
enum House: String, Codable, CaseIterable {
    case gewu, zhizhi, chengyi, zhengxin, mingde, zhishan, xinmin, xijing, hongyi

    static let styles: [Style] = [
        Style(id: "gewu", name: "格物 · 雄獅", animal: .bear, fur: "B95B29", fur2: "8E351C", outlineWidth: 0, inner: "8E351C", accent: "E47C32", accessoryColor: "E47C32", chub: 1.1, ears: 0.88, tail: 0.78, word: "格物！", house: .gewu),
        Style(id: "zhizhi", name: "致知 · 龍", fur: "95621D", fur2: "8C4E1D", outlineWidth: 0, inner: "8C4E1D", accent: "ECB348", accessoryColor: "ECB348", chub: 1.02, ears: 0.53, tail: 0.78, fluff: 1.38, word: "致知！", house: .zhizhi),
        Style(id: "chengyi", name: "誠意 · 蜂鳥", fur: "008278", fur2: "07545B", outlineWidth: 0, inner: "07545B", accent: "3BBC8F", accessoryColor: "3BBC8F", chub: 0.85, head: 0.85, word: "誠意！", house: .chengyi),
        Style(id: "zhengxin", name: "正心 · 鹿", fur: "20866E", fur2: "17564E", outlineWidth: 0, inner: "17564E", accent: "7DC481", accessoryColor: "7DC481", chub: 0.85, head: 0.9, ears: 0.58, word: "正心！", house: .zhengxin),
        Style(id: "mingde", name: "明德 · 蒼鷹", fur: "334867", fur2: "192A47", outlineWidth: 0, inner: "192A47", accent: "E6AA3C", accessoryColor: "E6AA3C", head: 0.93, word: "明德！", house: .mingde),
        Style(id: "zhishan", name: "至善 · 北極狼", animal: .fox, fur: "646DA0", fur2: "394678", outlineWidth: 0, inner: "394678", accent: "8399DD", accessoryColor: "8399DD", tail: 0.93, fluff: 2.35, word: "至善！", house: .zhishan),
        Style(id: "xinmin", name: "新民 · 獨角獸", fur: "8562A5", fur2: "684492", outlineWidth: 0, inner: "684492", accent: "EEAF5C", accessoryColor: "EEAF5C", chub: 0.88, head: 0.96, ears: 0.68, tail: 0.85, fluff: 1.8, word: "新民！", house: .xinmin),
        Style(id: "xijing", name: "熙敬 · 虎鯨", fur: "192F4E", fur2: "406282", outlineWidth: 0, inner: "406282", accent: "4B9CC4", accessoryColor: "4B9CC4", chub: 1.19, head: 1.04, word: "熙敬！", house: .xijing),
        Style(id: "hongyi", name: "弘毅 · 鳳凰", fur: "B82B39", fur2: "8C183B", outlineWidth: 0, inner: "8C183B", accent: "FF8F27", accessoryColor: "FF8F27", chub: 0.93, head: 0.92, word: "弘毅！", house: .hongyi)
    ]

    var winged: Bool { self == .chengyi || self == .mingde || self == .hongyi }
    var airborne: Bool { winged || self == .xijing }
    var hooves: Bool { self == .zhengxin || self == .xinmin }

    // Author gestures on the joint targets, before Animator's springs. A look
    // leads the neck, then weight transfers across the planted feet. The same
    // velocities carry through an interruption, a turn or a change of gait.
    func gesture(_ p: inout Pose, act: Act, t: Float, side: Float) {
        guard act == .idle || act == .sit else { return }
        func pulse(_ offset: Float, _ attack: Float, _ sustain: Float, _ release: Float) -> Float {
            let u = t - offset
            return smooth(u/attack) * (1 - smooth((u - attack - sustain)/release))
        }
        let standing: Float = act == .idle ? 1 : 0
        let glance = pulse(0.38,0.19,0.61,0.47) - 0.7*pulse(2.94,0.34,0.42,0.52)
        let follow = pulse(0.52,0.42,0.46,0.63) - 0.64*pulse(3.11,0.39,0.38,0.59)
        let weight = pulse(0.71,0.48,0.44,0.74)
        let tilt = pulse(0.16,0.35,0.74,0.63)
        let reach = pulse(0.92,0.35,0.25,0.45) * standing
        let listen = pulse(2.25,0.13,0.10,0.29)
        p.headYaw += side * (0.28*glance + 0.09*follow)
        p.headRoll += side * (0.14 - 0.33*tilt + 0.1*listen)
        p.head.y += side * (1.4 + 4.8*follow)
        p.head.z += 1.8*listen - 2.4*weight
        p.chest.y += side * (1.4 - 3.0*weight)
        p.hip.y -= side * (1.3 + 1.9*weight)
        p.tailSide -= side * (0.2 - 0.39*weight)
        p.earBack -= 0.29*listen
        p.fl.x += 4*standing
        p.fr.x -= 2*standing
        p.hr.x -= 4*standing
        switch self {
        case .gewu:
            let bow = pulse(2.48,0.52,0.24,0.67)*standing
            p.chest.z -= 9*bow; p.head.z -= 12*bow
            p.head.x += 6*bow; p.fl.x += 11*bow
            p.fl.z += 7*reach; p.tailUp += 0.32*bow
        case .zhizhi:
            p.chest.z += 3.2*weight
            p.headPitch += 0.24*follow; p.headRoll -= side*0.16*tilt
            p.fl += V3(5,2,12)*reach
            p.tailSide += 0.42*sin(t*2.4)
        case .zhengxin:
            p.headPitch -= 0.33*weight
            p.head.z -= 7*weight
            p.fl += V3(4,1,15)*reach
            p.earBack += 0.43*pulse(3.51,0.08,0.04,0.20)
        case .zhishan:
            p.headPitch += 0.32*follow; p.head.x += 4*listen
            p.tailSide += 0.32*sin(t*5.5); p.tailUp += 0.23*weight
            p.chest.z += 3.5*weight
        case .xinmin:
            p.fr += V3(6,-1,14)*reach
            p.head.z += 5*reach; p.headPitch -= 0.24*tilt
            p.tailSide += 0.29*sin(t*2.6)
        case .chengyi, .mingde, .hongyi:
            let hop = pulse(1.90,0.14,0.01,0.19) * standing
            let crouch = pulse(1.72,0.12,0.04,0.10) + pulse(2.20,0.10,0,0.17)
            p.headYaw += side * (self == .mingde ? 0.32 : 0.17)*glance
            p.headPitch -= (self == .chengyi ? 0.4 : 0.24)*follow
            p.head.x += 6*weight
            p.lift += (self == .mingde ? 3 : 11)*hop
            p.squash -= 0.08*crouch
        case .xijing:
            p.headPitch += 0.23*glance
            p.rollX += 0.22*follow
            p.rollY -= 0.25*weight
            p.lift += 5*weight
        }
    }

    // Lift the body as one unit. Banking, rolling and perspective are applied later.
    func adapt(_ p: inout Pose, time: Float, wind: Float, hit: Float) {
        p.headPitch += 0.09 * (1 - p.tuck)
        p.headRoll += 0.055 * sin(time * 1.8)
        if !airborne {
            let settle = (1 - p.tuck) * (1 - hit)
            p.chest.z -= settle * 2
            p.head.z -= settle * 4
            p.hip.z -= settle * 2
            p.tailUp -= (self == .gewu ? 0.57 : 0.35) * settle
            p.tailSide += 0.26 * sin(time * 2) * settle
        }
        if hit > 0 {
            // A strike banks toward the leading limb. A two-paw strike dives straight ahead.
            let side = max(-1, min(1, (p.fl.x - p.fr.x) / 10))
            p.headRoll += side * 0.20 * hit
            p.headYaw += side * 0.14 * hit
            p.chest.y += side * 3 * hit
            p.headPitch -= (1 - abs(side)) * 0.18 * hit
        }
        let stand = clamp01((p.chest.z - p.hip.z + 20) / 16) * (1 - p.tuck)
        if self == .zhizhi {
            // A four-footed dragon cub. Keep the shoulders over the front
            // paws and drive the tapered tail from Midnight's hip spring.
            p.head.z += 4 * stand
            p.tailUp = min(0.32, p.tailUp)
            p.tailCurl = 0.19 + 0.045 * sin(time * 2.1)
            p.tailSide += 0.59 * stand
        } else if self == .xijing {
            // A compact fusiform body. Carry a single wave through the
            // shoulder, lumbar joint and tail stock with increasing delay.
            let swim = 1 - p.tuck
            let wave = time * 4.4
            let z = max(22, 0.56*p.chest.z + 0.44*p.hip.z) + 2*sin(wave)*swim
            p.chest = V3(7, 0, z)
            p.head = V3(22, p.head.y, z+2+2*sin(wave+0.6)-9*hit)
            p.hip = V3(-19, 5*sin(wave*0.5)*swim, z+6*sin(wave-0.86)*swim)
            p.chestR = 17.5
            p.hipR = 12.7
            p.headPitch *= 0.58
        } else if winged {
            // Perch with folded wings. The wind spring opens them continuously.
            let flying = smooth(wind * 1.85) * (1 - p.tuck)
            let lift = flying * (1 - hit) * (14 + 3*sin(time * 5))
            let rest = (1 - flying) * (1 - p.tuck) * (1 - hit)
            p.hip.x += 12 * rest
            p.hip.z += lift - 10 * rest
            p.chest.z += lift - 5 * rest
            p.head.x -= 9 * rest
            p.head.z += lift - 6 * rest
            p.headPitch *= 0.87
        } else if hooves {
            let rising = stand * (1 - hit)
            let horse = self == .xinmin
            p.head.z += (horse ? 12 : 9) * rising
            p.head.x += (horse ? 7 : 3) * rising
            p.headPitch -= (horse ? 0.24 : 0.06) * rising
            p.chest.z += (horse ? 6 : 7) * rising
            p.hip.x -= (horse ? 7 : 2) * rising
            p.hip.z += (horse ? 4 : 7) * rising
            if horse {
                p.tailUp = min(p.tailUp, 0.23) - 0.28 * rising
                p.tailCurl = -0.155 + 0.04*sin(time*3)
                p.tailSide -= 0.42
            }
        } else if self == .gewu {
            p.tailUp = min(0.28,p.tailUp)
            p.tailSide += 0.86
            p.tailCurl = 0.115
        } else if self == .zhishan {
            p.tailUp -= 0.48 * stand
            p.tailCurl = 0.066
            p.tailSide += 0.43
            p.headPitch -= 0.08
            p.head.x += 5 * stand
            p.chest.z += 3 * stand
        }
    }
}
