import AppKit
import Foundation

guard SpiderWebCompanion.logicSelfTest() else {
    fputs("Spider web deterministic world regression failed\n",stderr); exit(1)
}
print("Spider web logic PASS: fixed silk, bounded graph, planted contacts, lifetime reset, display geometry.")
// Density and timing are observable requirements, independent of UI/clock.
var densityWorld=SpiderWorld(size:CGSize(width:220,height:220))
let milestones=[3:15,6:30,10:65,15:145]
for second in 1...15 {
    for _ in 0..<30 { densityWorld.step(1/30) }
    if let floor=milestones[second] {
        guard densityWorld.silk.count>=floor else { fputs("FAIL density at \(second)s\n",stderr);exit(4) }
        print("PASS density \(second)s = \(densityWorld.silk.count) pinned strands")
    }
}
guard let done=densityWorld.completedAt, (10...15).contains(done),
      Set(densityWorld.silk.map { s in "\(s.a.x),\(s.a.y):\(s.b.x),\(s.b.y)" }).count == densityWorld.silk.count,
      densityWorld.silk.count<=SpiderWorld.maxEdges else {
    fputs("FAIL completed web timing or duplicate strand\n",stderr);exit(4)
}
print("PASS complete at \(String(format:"%.2f",Double(done)))s; \(densityWorld.silk.count)/\(SpiderWorld.maxEdges) strand limit")

if CommandLine.arguments.contains("--window-test") {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    guard let screen = NSScreen.main else { fputs("No display\n",stderr); exit(2) }
    let spider = SpiderWebCompanion()
    func check(_ name: String, _ condition: Bool) {
        guard condition else { spider.hide(); fputs("FAIL \(name)\n",stderr); exit(3) }
        print("PASS \(name)")
    }
    spider.followsSystemReducedMotion = false
    spider.show()
    check("visible companion owns timer",spider.isVisible && spider.isAnimating)
    let windows = app.windows.filter { $0.isVisible }
    check("single click-through nonactivating safe panel",windows.count == 1 && windows.allSatisfy {
        $0.ignoresMouseEvents && !$0.canBecomeKey && !$0.canBecomeMain && screen.visibleFrame.contains($0.frame)
    })
    NSWorkspace.shared.notificationCenter.post(name:NSWorkspace.screensDidSleepNotification,object:nil)
    check("sleep removes timer and hides panel",!spider.isAnimating && windows.allSatisfy { !$0.isVisible })
    NSWorkspace.shared.notificationCenter.post(name:NSWorkspace.screensDidWakeNotification,object:nil)
    check("wake resumes active companion",spider.isAnimating && windows.allSatisfy { $0.isVisible })
    spider.leaveSilk(seconds:2)
    check("finished silk lingers without a second moving spider",spider.lingering && spider.isVisible && !spider.isAnimating)
    NSWorkspace.shared.notificationCenter.post(name:NSWorkspace.screensDidSleepNotification,object:nil)
    NSWorkspace.shared.notificationCenter.post(name:NSWorkspace.screensDidWakeNotification,object:nil)
    check("silk-only panel never restarts its animation",spider.lingering && !spider.isAnimating)
    spider.show()
    check("next weaving turn resumes one animated spider",spider.isVisible && !spider.lingering && spider.isAnimating)
    spider.clear(); spider.hide()
    check("hide stops timer and orders panel out",!spider.isVisible && !spider.isAnimating && windows.allSatisfy { !$0.isVisible })
    NSWorkspace.shared.notificationCenter.post(name:NSWorkspace.screensDidWakeNotification,object:nil)
    check("disabled companion cannot auto-resume",!spider.isVisible && !spider.isAnimating)
} else if let i=CommandLine.arguments.firstIndex(of:"--density-preview"), CommandLine.arguments.count>i+1 {
    let dir=URL(fileURLWithPath:CommandLine.arguments[i+1],isDirectory:true)
    try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
    for seconds in [3,6,10,15] {
        let path=dir.appendingPathComponent("web-\(seconds)s.png").path
        guard SpiderWebCompanion.previewPNG(at:path,seconds:CGFloat(seconds)) else { exit(2) }
    }
} else if CommandLine.arguments.count>1 {
    guard SpiderWebCompanion.previewPNG(at:CommandLine.arguments[1]) else { exit(2) }
}
