import AppKit
import Foundation

guard SpiderWebCompanion.logicSelfTest() else {
    fputs("Spider web deterministic world regression failed\n",stderr); exit(1)
}
print("Spider web logic PASS: fixed silk, bounded graph, planted contacts, lifetime reset, display geometry.")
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
} else if CommandLine.arguments.count>1 {
    guard SpiderWebCompanion.previewPNG(at:CommandLine.arguments[1]) else { exit(2) }
}
