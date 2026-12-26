import AppKit

// Exercise the live spring integrator. Feed the output frames to ffmpeg.
let out = URL(fileURLWithPath: CommandLine.arguments[1])
// Match the nine reference paintings in reading order.
let order: [House] = [.chengyi,.gewu,.hongyi,.mingde,.xijing,.xinmin,.zhengxin,.zhishan,.zhizhi]
let styles = order.map { id in House.styles.first { $0.house == id }! }
let actors = styles.map { s -> Animator in
    let a = Animator()
    a.house = s.house
    a.heading = -2.25
    a.snap()
    return a
}
let w = 1080, h = 990, scale: CGFloat = 1.5
let crop = CGRect(x: 0, y: 0, width: 240, height: 220)
for frame in 0..<600 {
    autoreleasepool {
        let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(NSColor(hex: "F8F6F1").cgColor)
        context.fill(CGRect(x: 0, y: 0, width: w, height: h))
        for (j, s) in styles.enumerated() {
            let a = actors[j], t = Float(frame)/60 - Float(j%3)*0.12
            let act: Act
            switch t {
            case ..<2.7: act = .idle
            case ..<3.9: act = .walk
            case ..<5.35: act = .run
            case ..<5.85: act = .leftPaw
            case ..<7.85: act = .purr
            case ..<9.15: act = .stretch
            default: act = .idle
            }
            a.gait = act == .run ? 2.55 : 1.55
            a.play(act)
            a.push = t<2.7 ? 0 : t<2.89 ? 1 : t<3.9 ? 0 : t<4.09 ? 1 : t<5.16 ? 0 : t<5.35 ? -1 : 0
            let next = -2.25 + 2*Float.pi*smooth((t-2.8)/2.52)
            a.turnRate = (next - a.heading) * 60
            a.heading = next
            a.step(1.0/60)
            let f = buildRig(a.pose, style: s, heading: a.heading+a.spin, eyes: a.eyes,
                             spinner: -1, time: a.time, wind: a.wind, strike: a.strike, animation: a)
            let x = 360 * (j%3), y = 330 * (2-j/3)
            let g = Renderer.shared.image(f, crop: crop, scale: scale)!
            context.saveGState()
            context.translateBy(x: CGFloat(x), y: CGFloat(y))
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -crop.minX, y: -crop.minY)
            context.draw(g, in: crop)
            Effects.draw(context, a, f, s)
            context.restoreGState()
        }
        Still.png(context.makeImage()!,out.appendingPathComponent(String(format: "f%04d.png",frame)).path)
    }
}
