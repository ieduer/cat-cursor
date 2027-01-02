import AppKit
import Carbon.HIToolbox
import SwiftUI

final class App: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    let model = Model()
    let spider = SpiderWebCompanion()
    var overlay: Overlay!, item: NSStatusItem!, window: NSWindow?
    private var hotKey: EventHotKeyRef?, iconWork: DispatchWorkItem?

    func applicationDidFinishLaunching(_ n: Notification) {
        let me = Bundle.main.bundleIdentifier ?? ""
        if !me.isEmpty, NSRunningApplication.runningApplications(withBundleIdentifier: me).count > 1 { NSApp.terminate(nil); return }
        overlay = Overlay(); overlay.model = model
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu(); menu.delegate = self; item.menu = menu
        model.onToggle = { [weak self] _ in self?.syncCompanion() }
        model.onMode = { [weak self] in self?.syncCompanion(); self?.refreshIcons() }
        model.onMotionSettings = { [weak self] in guard let self else { return }; self.spider.followsSystemReducedMotion = self.model.respectReduceMotion; self.spider.refreshMotionPreference() }
        model.onClearWeb = { [weak self] in self?.spider.clear() }
        model.onPlaceSpider = { [weak self] in self?.placeSpider() }
        model.onStyle = { [weak self] in self?.refreshIcons() }
        refreshIcons(); registerHotKey(); buildMainMenu()
        if CommandLine.arguments.contains("--selftest") { SelfTest.run(overlay, model) ; return }
        if let i = CommandLine.arguments.firstIndex(of: "--film") { openStudio(); SelfTest.film(self, CommandLine.arguments[i + 1]); return }
        syncCompanion()
        let login = NSAppleEventManager.shared().currentAppleEvent?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        if !login, !CommandLine.arguments.contains("--background") { openStudio() }
        if let i = CommandLine.arguments.firstIndex(of: "--snapstudio"), CommandLine.arguments.count > i + 1 {
            let p = CommandLine.arguments[i + 1]
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { SelfTest.snap(self.window!.windowNumber, p); print("arrow visible:", SystemPointer.visible); NSApp.terminate(nil) }
        }
    }
    func applicationWillTerminate(_ n: Notification) { model.save(); spider.hide(); overlay?.stop() }
    private func syncCompanion() {
        guard overlay != nil else { return }
        if !model.enabled { spider.hide(); overlay.stop(); return }
        if model.spiderMode { overlay.stop(); SystemPointer.show(); spider.followsSystemReducedMotion = model.respectReduceMotion; spider.show() }
        else { spider.hide(); overlay.start() }
    }
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows f: Bool) -> Bool { openStudio(); return true }

    /// The menu bar and Dock icons follow the chosen style.
    private func refreshIcons() {
        iconWork?.cancel()
        let w = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let s = self.model.current
            if self.model.spiderMode {
                self.item.button?.image = nil; self.item.button?.title = "🕷️"; self.item.button?.toolTip = "Spider Web Companion"; return
            }
            self.item.button?.title = ""; self.item.button?.toolTip = "Cat Cursor"
            if let i = Still.head(s, px: 66) { let g = NSImage(cgImage: i, size: NSSize(width: 22, height: 22)); g.accessibilityDescription = "Cat Cursor"; self.item.button?.image = g }
            if let i = Still.appIcon(s, px: 512) { NSApp.applicationIconImage = NSImage(cgImage: i, size: NSSize(width: 256, height: 256)) }
        }
        iconWork = w; DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: w)
    }

    func menuNeedsUpdate(_ m: NSMenu) {
        m.removeAllItems()
        func add(_ t: String, _ a: Selector, _ on: Bool = false, key: String = "") { let i = NSMenuItem(title: t, action: a, keyEquivalent: key); i.target = self; i.state = on ? .on : .off; m.addItem(i) }
        let t = NSMenuItem(title: model.enabled ? "Turn Off" : "Turn On", action: #selector(toggle), keyEquivalent: "c"); t.keyEquivalentModifierMask = [.control, .option, .command]; t.target = self; m.addItem(t)
        m.addItem(.separator())
        let styles = NSMenuItem(title: "Style", action: nil, keyEquivalent: ""), sub = NSMenu()
        for s in model.all { let i = NSMenuItem(title: s.name, action: #selector(pick(_:)), keyEquivalent: ""); i.target = self; i.representedObject = s.id; i.state = s.id == model.selected && !model.spiderMode ? .on : .off; let g = Thumbs.image(s).copy() as! NSImage; g.size = NSSize(width: 26, height: 26); i.image = g; sub.addItem(i) }
        styles.submenu = sub; m.addItem(styles)
        add("Spider Web Companion", #selector(toggleSpider), model.spiderMode)
        if model.spiderMode {
            add("Clear Spider Web", #selector(clearWeb)); m.items.last?.isEnabled = model.enabled
            add("Move Spider to This Display", #selector(placeSpider)); m.items.last?.isEnabled = model.enabled
        }
        add(overlay.yarn.present ? "Put the Yarn Away" : "Throw a Ball of Yarn", #selector(yarn))
        m.items.last?.isEnabled = model.enabled && !model.spiderMode
        add("Sound Effects", #selector(toggleSounds), model.sounds)
        m.addItem(.separator())
        add("Customize…", #selector(openStudio), key: ",")
        add("Quit Cat Cursor", #selector(quit), key: "q")
        m.autoenablesItems = false
    }
    @objc func toggle() { model.enabled.toggle() }
    @objc func toggleSounds() { model.sounds.toggle(); model.sound(.meow) }
    @objc func pick(_ i: NSMenuItem) { if let s = i.representedObject as? String { model.spiderMode = false; model.selected = s } }
    @objc func toggleSpider() { model.spiderMode.toggle() }
    @objc func clearWeb() { spider.clear() }
    @objc func placeSpider() {
        let screen = window?.isVisible == true ? window?.screen : NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })
        spider.place(on: screen ?? NSScreen.main)
    }
    @objc func yarn() { overlay.yarn.present ? overlay.yarn.remove() : overlay.yarn.toss(from: NSEvent.mouseLocation) }
    @objc func quit() { NSApp.terminate(nil) }

    @objc func openStudio() {
        if window == nil {
            let w = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 940, height: 730), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
            w.title = "Cat Cursor"; w.titlebarAppearsTransparent = true; w.titleVisibility = .hidden; w.isReleasedWhenClosed = false; w.delegate = self
            w.backgroundColor = NSColor(hex: "E8E8E8"); w.contentView = NSHostingView(rootView: Studio(model: model)); w.center(); window = w
        }
        NSApp.setActivationPolicy(.regular); window?.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true)
    }
    func windowWillClose(_ n: Notification) { model.save(); window?.contentView = nil; window = nil; NSApp.setActivationPolicy(.accessory) }

    private func buildMainMenu() {     // gives text fields copy/paste and the usual shortcuts
        let main = NSMenu(), a = NSMenuItem(), e = NSMenuItem(), w = NSMenuItem(); main.items = [a, e, w]
        let am = NSMenu(); am.addItem(withTitle: "Hide Cat Cursor", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"); am.addItem(withTitle: "Quit Cat Cursor", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"); a.submenu = am
        let em = NSMenu(title: "Edit"); for (t, s, k) in [("Undo", "undo:", "z"), ("Cut", "cut:", "x"), ("Copy", "copy:", "c"), ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a")] { em.addItem(withTitle: t, action: Selector(s), keyEquivalent: k) }; e.submenu = em
        let wm = NSMenu(title: "Window"); wm.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"); wm.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m"); w.submenu = wm
        NSApp.mainMenu = main
    }
    private func registerHotKey() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, p in Unmanaged<App>.fromOpaque(p!).takeUnretainedValue().toggle(); return noErr }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
        RegisterEventHotKey(UInt32(kVK_ANSI_C), UInt32(controlKey | optionKey | cmdKey), EventHotKeyID(signature: 0x43415443, id: 1), GetApplicationEventTarget(), 0, &hotKey)
    }
}

let args = CommandLine.arguments
if let i = args.firstIndex(of: "--sheet"), args.count > i + 1 { Still.sheet(args[i + 1]); exit(0) }
if let i = args.firstIndex(of: "--heroes"), args.count > i + 1 { Still.heroes(args[i + 1]); exit(0) }
if let i = args.firstIndex(of: "--icon"), args.count > i + 2 { if let g = Still.appIcon(Style.builtins[0], px: Int(args[i + 1])!) { Still.png(g, args[i + 2]) }; exit(0) }
if let i = args.firstIndex(of: "--spiderpreview"), args.count > i + 1 { exit(SpiderWebCompanion.previewPNG(at: args[i + 1]) ? 0 : 1) }
if args.contains("--logictest") { let baseline = SelfTest.logic(); let spider = SpiderWebCompanion.logicSelfTest(); exit(baseline && spider ? 0 : 1) }
let app = NSApplication.shared, delegate = App()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
