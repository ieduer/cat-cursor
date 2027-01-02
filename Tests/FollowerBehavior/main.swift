import AppKit

var failures = 0
func check(_ name: String, _ passed: Bool) {
    print(passed ? "PASS" : "FAIL", name)
    if !passed { failures += 1 }
}
func mouse(_ x: CGFloat, _ y: CGFloat = 500) -> MouseSample {
    var m = MouseSample(); m.p = CGPoint(x:x,y:y); return m
}
func fresh(rate: Double) -> Follower {
    let f = Follower(); f.size = 0.72; f.jump(to: CGPoint(x:500,y:500))
    for _ in 0..<Int(rate*2) { f.step(1/rate,mouse(500)) }
    return f
}
var endPositions = [CGPoint]()
for Hz in [30.0,60,120] {
    let f = fresh(rate:Hz)
    for n in 0..<Int(Hz*1.2) {
        let t = Double(n+1)/Hz
        f.step(1/Hz, mouse(CGFloat(500 + 180 * min(t / 0.6, 1))))
    }
    endPositions.append(f.pos)
    check("settles after movement at \(Hz) Hz", f.anim.act == .idle)
    for _ in 0..<Int(Hz*45) { f.step(1/Hz,mouse(680)) }
    check("sleeps at \(Hz) Hz", f.anim.act == .sleep)
    f.step(1/Hz,mouse(680.5))
    check("half-point wakes instantly at \(Hz) Hz", f.anim.act == .wake)
    f.anim.play(.sleep); f.anim.seek(1)
    f.allowSleep = false
    f.step(1/Hz,mouse(680.5))
    check("disabling naps wakes at \(Hz) Hz", f.anim.act == .wake)
    f.jump(to:CGPoint(x:1000,y:500))
    let h = f.anim.heading
    f.step(1/Hz,mouse(1000))
    check("jump clears old leash at \(Hz) Hz", abs(wrapAngle(f.anim.heading-h)) < 0.05)
    let p = f.pos
    f.step(0,mouse(1000))
    check("zero frame delta stays finite at \(Hz) Hz",f.pos == p)
    var press=mouse(1400,700); press.leftClicks=1
    f.step(1/Hz,press)
    check("fast click still catches first frame at \(Hz) Hz",f.anim.act == .leftPaw && hypot(f.pos.x-1400,f.pos.y-700)<36)
}
check("refresh-rate endpoints agree",endPositions.allSatisfy { hypot($0.x-endPositions[0].x,$0.y-endPositions[0].y) < 2.0 })
let a = Animator()
a.play(.sit); a.seek(1)
let rest = a.pose.fl
a.seek(3.4)
check("sitting cat grooms with a raised paw", a.pose.fl.z > rest.z + 15)
check("other paw remains planted",a.pose.fr.z == 5)
a.seek(5.1)
check("groom ends on planted paws",a.pose.fl.z == 5 && a.pose.fr.z == 5)
a.seek(3.4); a.play(.leftPaw)
check("groom interrupted by immediate contact", a.act == .leftPaw && a.pose.fl.z == 5)
let calm = fresh(rate:60); calm.reducedMotion = true; calm.allowSleep = false
var calmActions = Set<Act>()
for _ in 0..<Int(60*42) { calm.step(1/60,mouse(500)); calmActions.insert(calm.anim.act) }
check("calm mode sits without spontaneous stretch", calmActions.contains(.sit) && !calmActions.contains(.stretch))
calm.anim.play(.sit); calm.anim.seek(3.4)
check("calm mode groom is suppressed",calm.anim.pose.fl.z == 5 && calm.anim.pose.fr.z == 5)
for i in 0..<160 { calm.step(1/60,mouse(500 + CGFloat(120 * sin(Double(i)*0.8)))); calmActions.insert(calm.anim.act) }
check("calm mode refuses shake spin", !calmActions.contains(.fall) && !calmActions.contains(.purr))
var calmClick=mouse(500); calmClick.rightClicks=1
calm.step(1/60,calmClick)
check("calm mode preserves click", calm.anim.act == .rightPaw)
check("all 16 actions retained",Act.allCases.count == 16)
exit(failures == 0 ? 0 : 1)
