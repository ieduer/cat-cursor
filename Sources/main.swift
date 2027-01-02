import AppKit
import Carbon.HIToolbox
import SwiftUI

final class App: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    let model = Model()
    let spider = SpiderWebCompanion()
    var overlay: Overlay!, item: NSStatusItem!, window: NSWindow?
    private var updatePanel:NSPanel?
    private var hotKey: EventHotKeyRef?, iconWork: DispatchWorkItem?
    private var weaveWatch: Timer?
    private var weaveTurn: SpiderPetTurn?
    private var leavePetSilk = false
    private var manualWeavePreview = false

    func applicationDidFinishLaunching(_ n: Notification) {
        let me = Bundle.main.bundleIdentifier ?? ""
        if !me.isEmpty, NSRunningApplication.runningApplications(withBundleIdentifier: me).count > 1 { NSApp.terminate(nil); return }
        overlay = Overlay(); overlay.model = model
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu(); menu.delegate = self; item.menu = menu
        model.onToggle = { [weak self] _ in self?.syncCompanion() }
        model.onMode = { [weak self] in self?.syncCompanion(); self?.refreshIcons() }
        model.onMotionSettings = { [weak self] in guard let self else { return }; self.spider.followsSystemReducedMotion = self.model.respectReduceMotion; self.spider.refreshMotionPreference() }
        model.onClearWeb = { [weak self] in self?.clearWeb() }
        model.onPlaceSpider = { [weak self] in self?.placeSpider() }
        model.onStyle = { [weak self] in
            guard let self else { return }
            if self.model.current.animal != .spider {
                if self.model.spiderWeaving { self.model.spiderWeaving = false }
                if self.spider.lingering { self.spider.hide() }
            }
            self.refreshIcons()
        }
        model.onWeave = { [weak self] in self?.togglePetWeave() }
        overlay.onIdleWeave = { [weak self] in
            guard let self, self.model.enabled, !self.model.spiderWeaving,
                  self.model.current.animal == .spider else { return }
            self.manualWeavePreview=false
            self.model.spiderWeaving = true
        }
        if CommandLine.arguments.contains("--spider-pet-window-test") {
            guard ProcessInfo.processInfo.environment["CATCURSOR_DIR"] != nil,
                  Bundle.main.bundleIdentifier == "local.catcursor.spidertest" else { fputs("Use a distinct test bundle and settings directory.\n",stderr); exit(2) }
            testSpiderPetWindow();return
        }
        refreshIcons(); registerHotKey(); buildMainMenu()
        if CommandLine.arguments.contains("--selftest") { SelfTest.run(overlay, model) ; return }
        if let i = CommandLine.arguments.firstIndex(of: "--film") { openStudio(); SelfTest.film(self, CommandLine.arguments[i + 1]); return }
        syncCompanion()
        let login = NSAppleEventManager.shared().currentAppleEvent?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        if !login, !CommandLine.arguments.contains("--background") { openStudio() }
        if ProcessInfo.processInfo.environment["CATCURSOR_DIR"] == nil {
            DispatchQueue.main.asyncAfter(deadline:.now()+1.0) { [weak self] in
                guard UpdateNotice.pending(.standard,version:UpdateNotice.version) else{return}
                self?.showUpdateNotice()
            }
        }
        if let i = CommandLine.arguments.firstIndex(of: "--snapstudio"), CommandLine.arguments.count > i + 1 {
            let p = CommandLine.arguments[i + 1]
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { SelfTest.snap(self.window!.windowNumber, p); print("arrow visible:", SystemPointer.visible); NSApp.terminate(nil) }
        }
    }
    func applicationWillTerminate(_ n: Notification) { weaveWatch?.invalidate(); model.save(); spider.hide(); overlay?.stop() }
    private func syncCompanion() {
        guard overlay != nil else { return }
        weaveWatch?.invalidate(); weaveWatch = nil; weaveTurn = nil
        if !model.enabled { manualWeavePreview=false;if model.spiderWeaving { model.spiderWeaving = false }; spider.hide(); overlay.stop(); return }
        if model.spiderWeaving && model.current.animal == .spider {
            overlay.stop(); SystemPointer.show(); spider.followsSystemReducedMotion = model.respectReduceMotion; spider.show()
            if !spider.isVisible { model.spiderWeaving=false;return }
            placeSpider()
            weaveTurn = SpiderPetTurn(origin:NSEvent.mouseLocation,started:ProcessInfo.processInfo.systemUptime,buttons:clickCount())
            let timer = Timer(timeInterval:0.10,repeats:true) { [weak self] _ in self?.watchPetWeave() }
            timer.tolerance = 0.02; RunLoop.main.add(timer,forMode:.common); weaveWatch = timer
        } else {
            manualWeavePreview=false
            if leavePetSilk && model.current.animal == .spider { spider.leaveSilk(); leavePetSilk=false }
            else { spider.hide();leavePetSilk=false }
            overlay.start()
        }
    }
    private func testSpiderPetWindow() {
        func check(_ name:String,_ condition:Bool) {
            guard condition else { spider.hide();overlay.stop();fputs("FAIL "+name+"\n",stderr);exit(3) }
            print("PASS "+name)
        }
        model.language="en";model.hidePointer=false;model.enabled=true;model.selected="midnight";syncCompanion()
        let menu=NSMenu();menuNeedsUpdate(menu)
        check("Spider is directly visible and only one pet entry",menu.items.contains{$0.title=="Spider / 蜘蛛"} && !menu.items.contains{$0.title=="Spider Web Companion"} && menu.items.first(where:{$0.title=="Style"})?.submenu?.items.prefix(2).map(\.title)==["Midnight","Spider 蜘蛛"])
        model.selectSpider();menuNeedsUpdate(menu)
        check("weave command appears directly for selected spider", menu.items.contains{$0.title=="Weave a Web Now / 織網"})
        check("selected spider is a cursor pet",overlay.running && !spider.isVisible)
        togglePetWeave()
        check("web turn replaces only the cursor pet",model.spiderWeaving && !overlay.running && spider.isVisible && !spider.lingering)
        togglePetWeave()
        check("return resumes cursor and retains anchored silk only",overlay.running && !model.spiderWeaving && spider.lingering && !spider.isAnimating)
        model.selected="midnight"
        check("selecting another animal clears lingering web",overlay.running && !spider.isVisible)
        togglePetWeave()
        check("other animals cannot activate weaving",overlay.running && !spider.isVisible && !model.spiderWeaving)
        model.selectSpider();togglePetWeave()
        check("direct spider selection permits weaving",model.current.animal == .spider && !overlay.running && spider.isVisible)
        model.enabled=false
        check("disable releases the normal pointer",!overlay.running && !spider.isVisible && SystemPointer.visible)
        menuNeedsUpdate(menu)
        check("release notes and update check are discoverable",menu.items.contains{$0.title=="What's new"} && menu.items.contains{$0.title=="Check for Updates…"})
        showUpdateNotice()
        check("update notice opens a real non-activating panel",updatePanel?.isVisible == true && updatePanel?.styleMask.contains(.nonactivatingPanel) == true)
        let shown=updatePanel
        showUpdateNotice()
        check("repeated notice command reuses visible panel",shown === updatePanel)
        updatePanel?.close()
        check("closing notice leaves the normal pointer visible",updatePanel?.isVisible == false && SystemPointer.visible)

        NSApp.terminate(nil)
    }
    private func clickCount()->UInt64 {
        [.leftMouseDown,.rightMouseDown,.otherMouseDown].reduce(UInt64(0)) { $0 + UInt64(CGEventSource.counterForEventType(.combinedSessionState,eventType:$1)) }
    }
    private func watchPetWeave() {
        guard model.spiderWeaving, model.current.animal == .spider, model.enabled else { weaveWatch?.invalidate(); weaveWatch=nil; return }
        guard !spider.isSuspended else { return }
        guard spider.isVisible else { model.spiderWeaving=false; return }
        guard let turn=weaveTurn else { return }
        let now=ProcessInfo.processInfo.systemUptime,clicks=clickCount()
        // An explicit "Weave now" offers a full 15-second preview even when
        // the viewer moves the normal arrow. A real press still ends it.
        if manualWeavePreview && now-turn.started<15 && clicks==turn.buttons { return }
        if turn.shouldReturn(pointer:NSEvent.mouseLocation,now:now,buttons:clicks) {
            leavePetSilk=true;manualWeavePreview=false;model.spiderWeaving=false
        }
    }
    @objc func togglePetWeave() {
        guard model.current.animal == .spider,model.enabled else { return }
        if model.spiderWeaving { leavePetSilk=true;manualWeavePreview=false }
        else { manualWeavePreview=true }
        model.spiderWeaving.toggle()
    }
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows f: Bool) -> Bool { openStudio(); return true }

    /// The menu bar and Dock icons follow the chosen style.
    private func refreshIcons() {
        iconWork?.cancel()
        let w = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let s = self.model.current
            self.item.button?.title = ""; self.item.button?.toolTip = s.animal == .spider ? "Cat Cursor · Spider 蜘蛛" : "Cat Cursor"

            if let i = Still.head(s, px: 66) { let g = NSImage(cgImage: i, size: NSSize(width: 22, height: 22)); g.accessibilityDescription = "Cat Cursor"; self.item.button?.image = g }
            if let i = Still.appIcon(s,px:512,theme:self.model.studioTheme) { NSApp.applicationIconImage = NSImage(cgImage: i, size: NSSize(width: 256, height: 256)) }
        }
        iconWork = w; DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: w)
    }

    func menuNeedsUpdate(_ m: NSMenu) {
        m.removeAllItems()
        func add(_ t: String, _ a: Selector, _ on: Bool = false, key: String = "") { let i = NSMenuItem(title: L(t), action: a, keyEquivalent: key); i.target = self; i.state = on ? .on : .off; m.addItem(i) }
        let t = NSMenuItem(title: L(model.enabled ? "Turn Off" : "Turn On"), action: #selector(toggle), keyEquivalent: "c"); t.keyEquivalentModifierMask = [.control, .option, .command]; t.target = self; m.addItem(t)
        m.addItem(.separator())
        let styles = NSMenuItem(title: L("Style"), action: nil, keyEquivalent: ""), sub = NSMenu()
        for s in model.featuredStyles { let i = NSMenuItem(title: s.name, action: #selector(pick(_:)), keyEquivalent: ""); i.target = self; i.representedObject = s.id; i.state = s.id == model.selected ? .on : .off; let g = Thumbs.image(s).copy() as! NSImage; g.size = NSSize(width: 26, height: 26); i.image = g; sub.addItem(i) }
        styles.submenu = sub; m.addItem(styles)
        add("Spider / 蜘蛛", #selector(selectSpiderPet), model.current.animal == .spider)
        if model.current.animal == .spider {
            add(model.spiderWeaving ? "Return to Cursor / 返回" : "Weave a Web Now / 織網", #selector(togglePetWeave), model.spiderWeaving)
            m.items.last?.isEnabled = model.enabled
        }
        if model.spiderWeaving || spider.lingering {
            add("Clear Spider Web", #selector(clearWeb)); m.items.last?.isEnabled = model.enabled
            if !spider.lingering { add("Move Spider to This Display", #selector(placeSpider)); m.items.last?.isEnabled = model.enabled }
        }
        if IdleToy.supports(model.current) {
            let choose=NSMenuItem(title:L("Idle play"),action:nil,keyEquivalent:"");let sub=NSMenu()
            for toy in IdleToy.allCases {
                let i=NSMenuItem(title:toy.label,action:#selector(pickToy(_:)),keyEquivalent:"")
                i.target=self;i.representedObject=toy.rawValue;i.state=toy==model.idleToy ? .on:.off;sub.addItem(i)
            }
            choose.submenu=sub;m.addItem(choose)
        }
        add(overlay.yarn.present ? "Put the Yarn Away" : "Throw a Ball of Yarn", #selector(yarn))
        m.items.last?.isEnabled = model.enabled && !model.spiderWeaving
        add("Sound Effects", #selector(toggleSounds), model.sounds)
        m.addItem(.separator())
        add("Customize…", #selector(openStudio), key: ",")
        add("What's new", #selector(showUpdateNotice))
        add("Check for Updates…", #selector(openReleaseNotes))
        add("Quit Cat Cursor", #selector(quit), key: "q")
        m.autoenablesItems = false
    }
    @objc func openReleaseNotes() { NSWorkspace.shared.open(UpdateNotice.releases) }
    @objc func showUpdateNotice() {
        if let p=updatePanel,p.isVisible {p.orderFrontRegardless();return}
        guard !UpdateNotice.version.isEmpty else{return}
        let view=UpdateNoticeView(version:UpdateNotice.version,changes:UpdateNotice.changes,close:{[weak self] in self?.updatePanel?.close()})
        let host=NSHostingView(rootView:view)
        let p=NSPanel(contentRect:NSRect(x:0,y:0,width:450,height:270),styleMask:[.titled,.closable,.nonactivatingPanel],backing:.buffered,defer:false)
        p.contentView=host;p.setContentSize(host.fittingSize);p.title="Cat Cursor";p.isReleasedWhenClosed=false
        p.hidesOnDeactivate=false;p.isFloatingPanel=false;p.center()
        updatePanel=p;p.orderFrontRegardless()
        if p.isVisible,ProcessInfo.processInfo.environment["CATCURSOR_DIR"] == nil { UpdateNotice.markShown(.standard,version:UpdateNotice.version) }
    }
    @objc func toggle() { model.enabled.toggle() }
    @objc func toggleSounds() { model.sounds.toggle(); model.sound(.meow) }
    @objc func pick(_ i: NSMenuItem) { if let s = i.representedObject as? String { if model.spiderWeaving { model.spiderWeaving=false }; model.selected = s } }
    @objc func pickToy(_ i:NSMenuItem) { if let k=i.representedObject as? String,let toy=IdleToy(rawValue:k) { model.idleToy=toy } }
    @objc func selectSpiderPet() { model.selectSpider() }
    @objc func clearWeb() { if spider.lingering { spider.hide() } else { spider.clear() } }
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
if let i=args.firstIndex(of:"--spider-pet-sheet"), args.count>i+1 { exit(Still.spiderPetSheet(args[i+1]) ? 0:1) }
if let i=args.firstIndex(of:"--toy-sheet"),args.count>i+1 { exit(Still.toySheet(args[i+1]) ? 0:1) }
if args.contains("--logictest") { let baseline = SelfTest.logic(); let spider = SpiderWebCompanion.logicSelfTest(); exit(baseline && spider ? 0 : 1) }
let app = NSApplication.shared, delegate = App()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
