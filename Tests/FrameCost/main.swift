import AppKit
import QuartzCore

let n = 18000
func measure(_ label: String, _ body: () -> Int) {
    var samples = [Double]()
    var total = body()
    for _ in 0..<5 {
        let start = CACurrentMediaTime()
        total += body()
        samples.append((CACurrentMediaTime() - start) * 1000)
    }
    print(label, "ms for", n, "steps", samples.map {String(format:"%.2f",$0)}, "median", samples.sorted()[2], "check", total)
}
let normal = Style.builtins[0], hero = Style.builtins.first { $0.power == .fire }!
for style in [normal, hero] {
    measure("sleep " + style.name) {
        let p = Powers()
        var check = 0
        for _ in 0..<n {
            p.step(1/60.0, style.power, style: style, feet: .zero, k: 0.72, act: .sleep, cue: nil, paw: .zero)
            if p.empty {check += 1}
        }
        return check
    }
}
measure("rig " + normal.name) {
    let a = Animator()
    var check = 0
    for i in 0..<n {
        let f = buildRig(a.pose, style: normal, heading: Float(i) * 0.01, eyes: a.eyes, spinner: -1, time: Float(i)/60)
        check += f.prims.count + Int(f.paw.x)
    }
    return check
}
