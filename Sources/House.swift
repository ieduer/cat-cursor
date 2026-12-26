import simd
import Foundation

/// The nine houses of 九院爭鋒. The forms and palettes follow their original
/// paintings. Geometry is expressed in the same local frame as Midnight.
enum House: String, Codable, CaseIterable {
    case gewu, zhizhi, chengyi, zhengxin, mingde, zhishan, xinmin, xijing, hongyi

    static let styles: [Style] = [
        Style(id: "gewu", name: "格物 · 雄獅", animal: .bear, fur: "EFA745", fur2: "AD381D", eye: "B46123", outlineWidth: 0, inner: "A83418", accent: "F78319", accessoryColor: "DF5427", chub: 1.1, ears: 0.88, tail: 0.78, word: "格物！", house: .gewu),
        Style(id: "zhizhi", name: "致知 · 龍", fur: "E8B140", fur2: "FFF2BE", eye: "21A992", outlineWidth: 0, inner: "A74517", accent: "EB9031", accessoryColor: "C77821", chub: 0.86, ears: 0.63, tail: 1.14, fluff: 1.4, word: "致知！", house: .zhizhi),
        Style(id: "chengyi", name: "誠意 · 蜂鳥", fur: "169F89", fur2: "116764", eye: "10567A", outlineWidth: 0, inner: "125565", accent: "5FC629", accessoryColor: "5AD59D", chub: 0.85, head: 0.85, word: "誠意！", house: .chengyi),
        Style(id: "zhengxin", name: "正心 · 鹿", fur: "51AF9A", fur2: "E0FBDC", eye: "1B6155", outlineWidth: 0, inner: "126A68", accent: "239D8D", accessoryColor: "265956", chub: 0.85, head: 0.9, ears: 0.58, word: "正心！", house: .zhengxin),
        Style(id: "mingde", name: "明德 · 蒼鷹", fur: "F4F3E7", fur2: "1D2C51", eye: "EDA635", outlineWidth: 0, inner: "425780", accent: "F3AC36", accessoryColor: "FFB629", head: 0.93, word: "明德！", house: .mingde),
        Style(id: "zhishan", name: "至善 · 北極狼", animal: .fox, fur: "8589BD", fur2: "FFF9FE", eye: "33D2F4", outlineWidth: 0, inner: "535495", accent: "8E55DA", accessoryColor: "7F50BF", tail: 0.93, fluff: 2.35, word: "至善！", house: .zhishan),
        Style(id: "xinmin", name: "新民 · 獨角獸", fur: "F9EFE4", fur2: "8672BA", eye: "8863BF", outlineWidth: 0, inner: "F6A8BB", accent: "C76CC7", accessoryColor: "FFC54A", chub: 0.88, head: 0.96, ears: 0.68, tail: 0.85, fluff: 1.8, word: "新民！", house: .xinmin),
        Style(id: "xijing", name: "熙敬 · 虎鯨", fur: "142340", fur2: "588DBA", eye: "94E3FC", outlineWidth: 0, inner: "133865", accent: "32AED8", accessoryColor: "42C0F8", chub: 1.19, head: 1.04, word: "熙敬！", house: .xijing),
        Style(id: "hongyi", name: "弘毅 · 鳳凰", fur: "CE2D40", fur2: "F36732", eye: "FFF18A", outlineWidth: 0, inner: "99144B", accent: "FB612E", accessoryColor: "FFDA43", chub: 0.93, head: 0.92, word: "弘毅！", house: .hongyi)
    ]

    var shaderCode: Float {
        switch self {
        case .gewu: return 2
        case .zhizhi: return 3
        case .chengyi: return 4
        case .zhengxin: return 5
        case .mingde: return 6
        case .zhishan: return 7
        case .xinmin: return 8
        case .xijing: return 9
        case .hongyi: return 10
        }
    }

    var winged: Bool { self == .chengyi || self == .mingde || self == .hongyi }
    var airborne: Bool { winged || self == .xijing || self == .zhizhi }
    var hooves: Bool { self == .zhengxin || self == .xinmin }

    // Lift the body as one unit. Banking, rolling and perspective are applied later.
    func adapt(_ p: inout Pose, time: Float, wind: Float, hit: Float) {
        p.headPitch += 0.13 * (1 - p.tuck)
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
            p.headRoll += side * 0.20
            p.headYaw += side * 0.14
            p.chest.y += side * 3
            if abs(side) < 0.25 { p.headPitch -= 0.18 }
        }
        let stand = clamp01((p.chest.z - p.hip.z + 20) / 16) * (1 - p.tuck)
        if self == .zhizhi {
            let floating = (1 - hit) * stand
            p.chest += V3(1, 0, 9 + 4*sin(time*3)) * floating
            p.head += V3(3, 0, 6 + 4*sin(time*3)) * floating
            p.hip += V3(-5, 5*sin(time*3), -7) * floating
        } else if airborne {
            let hover = (1 - p.tuck) * (1 - hit)
            let bob = sin(time * 4.2) * 3 * hover
            let lift = (self == .xijing ? 5 : 13) * hover + bob
            p.hip.z += lift
            p.chest.z += lift
            p.head.z += lift - (self == .xijing ? 17 : 5) * (1 - p.tuck)
            if self == .xijing {
                p.hip.x -= 6
                p.head.x += 11
                p.hip.z += sin(time * 5) * 4
            }
            p.headPitch *= 0.90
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

    typealias Bone = (V3, Float, V3, Float, Part) -> Void
    func details(_ p: Pose, head H: (Float, Float, Float) -> V3, time: Float, wind: Float,
                 hit: Float, tail: V3, add: Bone) {
        let sides: [Float] = [-1, 1]
        let fan = 1 - 0.72 * p.tuck
        switch self {
        case .gewu:
            // One rounded mane with a clean scalloped silhouette.
            for i in 0..<9 {
                let a = Float(i) * 2 * Float.pi / 9, l = sin(a), u = cos(a)
                add(H(-10, 10*l, 10*u), 12, H(-11, 21*l, 21*u), 10.5, .trim)
            }
            for d in sides {
                add(H(-5, 15*d, 15), 6.5, H(-4, 16*d, 17), 5.5, .coat)
                add(H(9, 3*d, -7), 6, H(15, 4*d, -6), 5, .white)
            }
            add(H(1, 0, 16), 6, H(12, -6, 16), 2.5, .trim)
            add(H(17, 0, -3), 3.4, H(19, 0, -4), 2.5, .ink)
            add(tail, 5.8, tail + V3(-4, 0, 7), 2.6, .trim)
        case .zhizhi, .zhengxin:
            let dragon = self == .zhizhi
            for d in sides {
                let a = H(-4, 9*d, 11), b = H(-9, 14*d, 26)
                add(a, 4, b, 3.2, .acc)
                add(b, 2.8, H(-17, 23*d, dragon ? 34 : 43), 1.1, .acc)
                add(b, 2.5, H(-2, 19*d, 35), 1, .acc)
                if !dragon {
                    add(H(-3, 12*d, 5), 5, H(-7, 25*d, 12), 2.5, .coat)
                } else {
                    add(H(14, 6*d, -6), 1.7, H(18, 15*d, -8), 1.45, .trim)
                    add(H(18, 15*d, -8), 1.45, H(17, 21*d, -8), 1.3, .trim)
                    add(H(17, 21*d, -8), 1.3, H(13, 27*d, -5), 1.1, .trim)
                    add(H(13, 27*d, -5), 1.1, H(9, 29*d, 1+sin(time*4)*3), 0.7, .trim)
                    add(H(-4, 13*d, 1), 5, H(-16, 21*d, 9), 2, .coat)
                }
            }
            add(H(10, 0, -6), 8, H(dragon ? 19 : 16, 0, -7), dragon ? 7 : 5.5, .white)
            if !dragon { add(H(19,0,-4), 3.2, H(21,0,-5), 2.6, .ink) }
            else {
                for d in sides { add(H(23,3*d,-4), 1.65, H(23,3*d,-3), 1.4, .acc) }
                add(H(-3,0,16), 6, H(-11,0,27), 1.6, .acc)
            }
            if dragon {
                // A single continuous S-shaped spine and floating foreclaws.
                var prev = p.chest
                let wave = sin(time * 3.1)
                for i in 1...22 {
                    let t = Float(i)/22
                    let arc = sin(t * .pi * 1.66)
                    let curve = sin(.pi * min(t, 0.56) / 1.12)
                    let base = simd_mix(p.chest, p.hip, V3(repeating: curve))
                    let reach = t * t * (3 - 2*t)
                    let trail = V3(-51*reach, (14+wave*6)*arc, 8*arc + t*t*t*(32+wave*7))
                    let q = base + trail * fan
                    add(prev, 11 - 7.5*(t-1/22), q, 11-7.5*t, .coat)
                    if i == 7 || i == 11 || i == 15 {
                        add(q + V3(0,0,5), 4.3, q + V3(-5,0,13), 1.2, .acc)
                    }
                    prev = q
                }
                add(prev, 5, prev + V3(-2,0,11), 1, .acc)
                for d in sides {
                    let foot = hit > 0 ? (d > 0 ? p.fl : p.fr) : p.chest + V3(8,11*d,-18)
                    add(p.chest + V3(-5,7*d,0), 5.5, foot, 4.5, .coat)
                    add(foot, 5, foot+V3(6,0,0), 4.7, .trim)
                }
            }
        case .xinmin:
            for i in 0...4 {
                let t = Float(i)/4
                let q = simd_mix(H(-7,0,11), p.chest, V3(repeating:t))
                add(q, 8, q + V3(-12, -5, 6), 7.5, .trim)
            }
            add(H(8,0,13), 5.4, H(18,0,42), 0.8, .acc)
            add(H(12,0,23), 4, H(13,0,24), 3.7, .white)
            add(H(11,0,-6), 8.2, H(18,0,-9), 6.8, .inner)
            add(H(3,3,16), 6.2, H(14,-9,12), 3.5, .trim)
            for d in sides { add(H(23,3*d,-8), 1.2, H(23,3*d,-7), 0.95, .trim) }
        case .zhishan:
            for d in sides {
                add(H(-4, 11*d, -6), 8, H(-8, 22*d, -7), 2.4, .white)
                add(p.chest+V3(7, 5*d, 4), 8, p.chest+V3(7,0,-10), 3, .white)
            }
        case .xijing:
            let fin = p.chest + V3(-13,0,12)
            add(fin, 8, fin+V3(-4,0,12), 5, .coat)
            add(fin+V3(-4,0,12), 5, fin+V3(-11,0,22), 1.8, .coat)
            add(p.hip+V3(0,0,-7), 8, p.chest+V3(2,0,-10), 9, .white)
            add(H(0,0,-10), 11, H(10,0,-12), 10.5, .white)
            let peduncle = p.hip + V3(-29,0, 13 * sin(time * 5.2))
            add(p.hip, 13, peduncle, 5, .coat)
            for d in sides {
                add(H(7, 14*d, 6), 5.4, H(-4, 16*d, 9), 3.5, .white)
                add(peduncle, 6, peduncle+V3(-11,22*d,3), 2, .coat)
                let q = p.chest+V3(0,10*d,-4)
                let tip = q + V3(-14+24*hit, 21*d, -11-8*hit)
                add(q, 7, tip, 3.2, .coat)
                add(p.hip + V3(-5, 13*d, -5), 4, p.chest + V3(-8, 13*d, -9), 3, .white)
            }
        case .mingde, .chengyi, .hongyi:
            let humming = self == .chengyi, phoenix = self == .hongyi
            let beat = time * (humming ? 12.56 : 5.24)
            let open = min(1, (0.84 + 0.13 * wind + 0.09 * sin(beat)) * fan)
            let angle = sin(beat) * (humming ? 0.68 : 0.54) + 0.42 - hit * 0.86
            let far = (humming ? 50 : 64) * open
            for d in sides {
                let shoulder = p.chest + V3(-5, 9*d, 2)
                let mid = shoulder + V3(-11, d*far*0.55*cos(angle), far*0.55*sin(angle)+8)
                let coverts: Part = phoenix ? .coat : (humming ? .coat : .inner)
                add(shoulder, 10, mid, 9, coverts)
                for i in 0...4 {
                    let t = Float(i)/4, sweep = 1 - (1-t)*(1-t)
                    let span = far * (0.38 + 0.62*sweep)
                    let reach = -36 + 34*t + 15*hit - 4*sin(t * .pi)
                    let point = shoulder + V3(reach, d*span*cos(angle), span*sin(angle)+11*t)
                    let start = simd_mix(shoulder, mid, V3(repeating: 0.22 + 0.78*t))
                    let bend = simd_mix(start, point, V3(repeating: 0.62)) + V3(3,0,4)
                    add(start, 6.8, bend, 5, .trim)
                    add(bend, 5.6, point, 2.8, .trim)
                    add(start + V3(0,0,3), 6, bend + V3(0,0,4), 2.3, coverts)
                }
                if phoenix {
                    add(H(-1, 14*d, 4), 5.5, H(-12, 23*d, 17), 1.8, .acc)
                }
                if !humming {
                    let foot = hit > 0 ? (d > 0 ? p.fl : p.fr) : p.hip + V3(6, 6*d, -16)
                    add(p.hip + V3(3,5*d,-4), 4.5, foot, 3.2, .acc)
                    add(foot, 3, foot+V3(6,0,-2), 1.2, .acc)
                }
            }
            for i in -1...1 {
                let d = Float(i)
                let q = p.hip + V3(-15, d*6, 3+4*sin(time*4+d))
                add(p.hip, 7, q, 4, .trim)
                let wave = 7 * sin(time*3+d)
                let feather = q + V3(phoenix ? -22 : -13, d*4, phoenix ? wave : -2)
                add(q, 5.4, feather, phoenix ? 4.3 : 2.5, phoenix && i%2 == 0 ? .acc : .inner)
                if phoenix {
                    let tip = feather + V3(-22 + 10*abs(d),d*3,19 + wave)
                    add(feather, 4.3, tip, 1.5, i%2 == 0 ? .acc : .trim)
                }
                if phoenix {
                    add(H(-2, d*3, 12), 3.6, H(-11, d*8, 28-5*abs(d)), 1.3, i%2 == 0 ? .acc : .trim)
                }
            }
            if humming {
                add(H(13,0,-3), 2.8, H(38,0,-5), 0.75, .ink)
                add(p.chest+V3(7,0,7), 9, p.chest + V3(9,0,-6), 6, .acc)
            } else {
                add(H(13,0,-3), 6, H(25,0,-4), 2.4, .acc)
                add(H(24,0,-4), 2.6, H(24,0,-9), 1.1, .acc)
            }
        }
    }
}
