import AppKit
import CoreAudio
import QuartzCore

/// Hides the real arrow system-wide. A background app needs this window-server property for the hide to stick.
enum SystemPointer {
    private typealias Conn = @convention(c) () -> Int32
    private typealias SetProp = @convention(c) (Int32, Int32, CFString, CFTypeRef) -> Int32
    private(set) static var hidden = false
    private static let ready: Bool = {
        let h = dlopen(nil, RTLD_NOW)
        guard let a = dlsym(h, "_CGSDefaultConnection") ?? dlsym(h, "CGSMainConnectionID"), let b = dlsym(h, "CGSSetConnectionProperty") else { return false }
        let c = unsafeBitCast(a, to: Conn.self)()
        return unsafeBitCast(b, to: SetProp.self)(c, c, "SetsCursorInBackground" as CFString, kCFBooleanTrue) == 0
    }()
    private static let isVisible: (@convention(c) () -> UInt32)? = dlsym(dlopen(nil, RTLD_NOW), "CGCursorIsVisible").map { unsafeBitCast($0, to: (@convention(c) () -> UInt32).self) }
    static var visible: Bool { (isVisible?() ?? 1) != 0 }

    static func hide() {
        guard isVisible != nil, ready else { return }
        if hidden {
            guard visible else { return }
            // macOS can bring the arrow back on app activation. Balance the old hide first.
            show()
            guard !hidden else { return }
        }
        hidden = CGDisplayHideCursor(CGMainDisplayID()) == .success
    }
    static func show() {
        if hidden, CGDisplayShowCursor(CGMainDisplayID()) == .success { hidden = false }
    }
}

enum SystemVolume {
    static func read() -> Float? {
        var dev = AudioDeviceID(0), n = UInt32(MemoryLayout<AudioDeviceID>.size)
        var a = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &n, &dev) == noErr else { return nil }
        var v = Float32(0); n = 4
        a = AudioObjectPropertyAddress(mSelector: AudioObjectPropertySelector(0x766D7663) /* 'vmvc' main volume */, mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(dev, &a, 0, nil, &n, &v) == noErr else { return nil }
        var mute = UInt32(0); n = 4
        a.mSelector = kAudioDevicePropertyMute
        if AudioObjectGetPropertyData(dev, &a, 0, nil, &n, &mute) == noErr, mute == 1 { return 0 }
        return v
    }
}

func overlayWindow(_ size: CGSize, level: Int) -> NSWindow {
    let w = NSPanel(contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    w.isOpaque = false; w.backgroundColor = .clear; w.hasShadow = false; w.ignoresMouseEvents = true; w.hidesOnDeactivate = false; w.isReleasedWhenClosed = false
    w.level = NSWindow.Level(level); w.animationBehavior = .none
    w.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
    return w
}

/// Keep sampling the mouse after the fade, without rendering invisible frames.
struct TypingFade {
    private(set) var hiding = false
    private(set) var alpha: CGFloat = 1
    private var quietSinceKey:Double=0
    mutating func step(_ dt: Double, enabled: Bool, pressed: Bool, idle: Double, toyPlaying:Bool=false) {
        if pressed { quietSinceKey=0 } else { quietSinceKey+=dt }
        if !enabled || idle < 0.05 || (toyPlaying && quietSinceKey>=30) { hiding = false }
        else if pressed && idle > 0.3 { hiding = true }
        let target: CGFloat = hiding ? 0 : 1
        alpha += (target - alpha) * CGFloat(1 - exp(-10 * dt))
        if abs(alpha - target) < 0.005 { alpha = target }
    }
}

/// Wait for a complete display interval with a replacement before hiding.
/// In particular, a click between two display callbacks cannot prime the next frame.
struct PointerHandoff {
    private var primed = false

    mutating func shouldHide(arrowRequested: Bool, drew: Bool, visible: Bool,
                             marked: Bool, displayFrame: Bool) -> Bool {
        guard arrowRequested && drew && visible && marked else {
            primed = false
            return false
        }
        let ready = primed
        if displayFrame { primed = true }
        return ready
    }
}

/// Native frame pacing: keep interaction responsive, but stop running a resting
/// house guardian at 60 fps indefinitely. Low Power Mode is read-only.
struct CursorFrameBudget {
    static func preferred(quiet: Bool, sleeping: Bool, idle: Double, energySaving: Bool) -> Float {
        if quiet && sleeping && idle > 45 { return 15 }
        if quiet { return energySaving ? 20 : 30 }
        return energySaving ? 45 : 60
    }
    static func maximum(preferred: Float, energySaving: Bool) -> Float {
        preferred == 60 && !energySaving ? 120 : preferred
    }
}

final class Overlay: NSObject {
    let follower = Follower()
    private let cat = CatView(frame: .zero)
    private let win = overlayWindow(CGSize(width: 100, height: 100), level: 2001)
    private let dotWin = overlayWindow(CGSize(width: 96, height: 96), level: 2002)
    private let dot = CALayer()
    private var link: CADisplayLink?, before: CFTimeInterval = 0, slow: Double = 0, tick = 0
    private var counts: [UInt32] = [0, 0, 0], keys: UInt32 = 0, fade = TypingFade()
    private var nextMenuCheck: CFTimeInterval = 0
    private var lastFrame: CGRect?, lastDot: CGPoint?
    private var scroll: CGFloat = 0, monitors: [Any] = [], volume: Float?, volumeEvent: Float?, busyUntil: CFTimeInterval = 0, menuOpen = false, observers: [NSObjectProtocol] = []
    private var arrowSig = "", isArrow = false
    private var recovery: Timer?
    private var screenObserver: NSObjectProtocol?
    private var suspended = false, handoff = PointerHandoff()
    private var lastDisplayFrame: CFTimeInterval = 0
    private var systemReducedMotion = false, systemLowPower = false
    let yarn = Yarn(), power = PowerLayer()
    /// Self-test only: replaces the real mouse.
    var script: ((Double) -> MouseSample?)?
    var onIdleWeave: (() -> Void)?
    private var scriptT = 0.0
    private(set) var running = false
    var model: Model!

    override init() {
        super.init()
        win.contentView = cat
        let v = NSView(); v.wantsLayer = true; dotWin.contentView = v
        dot.bounds = CGRect(x: 0, y: 0, width: 9, height: 9); dot.cornerRadius = 4.5; dot.position = CGPoint(x: 48, y: 48)
        dot.borderWidth = 1.5; dot.borderColor = NSColor.white.cgColor; dot.backgroundColor = NSColor(white: 0.25, alpha: 0.95).cgColor
        dot.shadowOpacity = 0.3; dot.shadowRadius = 1.5; dot.shadowOffset = .zero
        v.layer!.addSublayer(dot)
    }

    func start() {
        guard !running else { return }
        running = true; before = 0; slow = 0; tick = 0
        fade = TypingFade(); lastFrame = nil; lastDot = nil
        menuOpen = false; nextMenuCheck = 0; scroll = 0; volumeEvent = nil; busyUntil = 0
        dotWin.alphaValue = 0
        suspended = false; handoff = PointerHandoff(); isArrow = false; lastDisplayFrame = 0
        cat.isHidden = false; win.alphaValue = CGFloat(model.opacity)
        counts = readCounts(); keys = CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown)
        volume = SystemVolume.read(); arrowSig = Self.signature(NSCursor.arrow)
        refreshSystemPreferences()
        follower.jump(to: CGPoint(x: NSEvent.mouseLocation.x + 60, y: NSEvent.mouseLocation.y + 30))
        win.orderFrontRegardless(); dotWin.orderFrontRegardless()
        let events: NSEvent.EventTypeMask = [.scrollWheel, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        let input: (NSEvent) -> Void = { [weak self] e in
            guard let self, self.running, self.script == nil else { return }
            if e.type == .scrollWheel {
                self.scroll += e.scrollingDeltaY == 0 ? e.scrollingDeltaX : e.scrollingDeltaY
            } else if let link = self.link, self.readCounts() != self.counts {
                // sample() consumes the same counters as the display link. Whichever
                // arrives first owns this press, even at the 15 Hz nap cadence.
                self.advance(link)
            }
        }
        if let g = NSEvent.addGlobalMonitorForEvents(matching: events, handler: input) { monitors.append(g) }
        if let l = NSEvent.addLocalMonitorForEvents(matching: events, handler: { input($0); return $0 }) { monitors.append(l) }
        let nc = NSWorkspace.shared.notificationCenter
        observers = [nc.addObserver(forName: NSWorkspace.willLaunchApplicationNotification, object: nil, queue: .main) { [weak self] _ in self?.busyUntil = CACurrentMediaTime() + 12 },
                     nc.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { [weak self] _ in self?.busyUntil = min(self?.busyUntil ?? 0, CACurrentMediaTime() + 0.8) }]
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.willSleepNotification] {
            observers.append(nc.addObserver(forName:name,object:nil,queue:.main) { [weak self] _ in
                self?.suspended = true
                self?.releaseArrow()
            })
        }
        for name in [NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification, NSWorkspace.didWakeNotification, NSWorkspace.activeSpaceDidChangeNotification] {
            observers.append(nc.addObserver(forName:name,object:nil,queue:.main) { [weak self] _ in
                self?.resumeDisplay()
            })
        }
        screenObserver = NotificationCenter.default.addObserver(forName:NSApplication.didChangeScreenParametersNotification,object:nil,queue:.main) { [weak self] _ in
            self?.resumeDisplay()
        }
        makeLink()
        // A screen link may stop entirely when the display sleeps. Balance
        // only our own hide if it stalls without a workspace notification.
        let timer = Timer(timeInterval:0.20,repeats:true) { [weak self] _ in
            guard let self, self.running, !self.suspended, self.lastDisplayFrame > 0,
                  CACurrentMediaTime()-self.lastDisplayFrame > 0.32 else { return }
            self.releaseArrow()
            self.lastDisplayFrame = 0
            self.makeLink()
        }
        timer.tolerance = 0.04
        RunLoop.main.add(timer,forMode:.common); recovery = timer
    }
    private func releaseArrow() {
        SystemPointer.show()
        dotWin.alphaValue = 0; handoff = PointerHandoff(); isArrow = false; tick = 0
        lastDot = nil; lastFrame = nil
    }
    private func resumeDisplay() {
        guard running else { return }
        releaseArrow()
        suspended = false; before = 0; slow = 0; tick = 0
        lastDisplayFrame = 0
        win.orderFrontRegardless(); dotWin.orderFrontRegardless()
        makeLink()
    }
    func stop() {
        guard running else { return }
        running = false
        releaseArrow()
        recovery?.invalidate(); recovery = nil
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
        screenObserver = nil
        link?.invalidate(); link = nil
        monitors.forEach(NSEvent.removeMonitor); monitors = []
        observers.forEach(NSWorkspace.shared.notificationCenter.removeObserver); observers = []
        win.orderOut(nil); dotWin.orderOut(nil); power.hide(); yarn.remove()
    }
    private func makeLink() {
        link?.invalidate()
        // A link owned by the transparent window pauses if it is hidden
        // or falls off the desktop. Keep sampling on the display instead.
        let screen = win.screen ?? NSScreen.main
        link = screen?.displayLink(target:self,selector:#selector(frame(_:))) ??
            win.displayLink(target:self,selector:#selector(frame(_:)))
        link?.add(to: .main, forMode: .common)       // .common keeps the cat alive while menus are open
    }

    private func readCounts() -> [UInt32] {
        [.leftMouseDown, .rightMouseDown, .otherMouseDown].map { CGEventSource.counterForEventType(.combinedSessionState, eventType: $0) }
    }
    private static func signature(_ c: NSCursor) -> String { "\(c.image.size)\(c.hotSpot)" }

    private func sample() -> MouseSample {
        var m = MouseSample(); m.p = NSEvent.mouseLocation
        let b = NSEvent.pressedMouseButtons; m.left = b & 1 != 0; m.right = b & 2 != 0; m.other = b & 4 != 0
        let c = readCounts()
        m.leftClicks = Int(c[0] &- counts[0]); m.rightClicks = Int(c[1] &- counts[1]); m.otherClicks = Int(c[2] &- counts[2]); counts = c
        m.scroll = scroll; scroll = 0; m.volume = volumeEvent; volumeEvent = nil
        m.busy = CACurrentMediaTime() < busyUntil; m.small = menuOpen
        return m
    }

    /// Things that only need checking a few times a second.
    private func refreshSystemPreferences() {
        systemReducedMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        systemLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    }
    private func slowPoll(_ now: CFTimeInterval) {
        refreshSystemPreferences()
        if let v = SystemVolume.read() { if let o = volume, abs(o - v) > 0.004 { volumeEvent = v }; volume = v }
        guard !fade.hiding else { return }
        // Enumerating all windows is expensive. Return to frequent checks on input.
        if now >= nextMenuCheck || follower.idle < 1.5 || menuOpen {
            let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
            menuOpen = list.contains { ($0[kCGWindowLayer as String] as? Int) == 101 }
            nextMenuCheck = now + 1
        }
        identifyArrow()
    }
    private func identifyArrow() {
        // Never hide the system cursor to display a copy of its image.
        // Text, resize, hand and unknown cursors remain native.
        isArrow = NSCursor.currentSystem.map { Self.signature($0) == arrowSig } ?? false
    }
    @objc private func frame(_ l: CADisplayLink) {
        guard running, l === link, !suspended else { return }
        let now = CACurrentMediaTime()
        if lastDisplayFrame > 0 && now - lastDisplayFrame > 0.32 { releaseArrow() }
        lastDisplayFrame = now
        advance(l, displayFrame: true)
    }
    private func advance(_ l: CADisplayLink, displayFrame: Bool = false) {
        guard running, !suspended else { return }
        let now = CACurrentMediaTime(), dt = before == 0 ? 1 / 60.0 : min(0.1, now - before); before = now
        guard dt > 0 else { return }
        tick += 1; slow += dt
        var m: MouseSample
        if let s = script { scriptT += dt; guard let x = s(scriptT) else { NSApp.terminate(nil); return }; m = x } else { m = sample() }

        let pressed = m.leftClicks + m.rightClicks + m.otherClicks > 0
        let kc = script == nil ? CGEventSource.counterForEventType(.combinedSessionState,eventType:.keyDown):keys
        m.typed = script == nil && kc != keys
        if !pressed && slow >= 0.2 { slow = 0; if script == nil { slowPoll(now) } }
        let k = CGFloat(model.size) / 100
        follower.size = k; follower.allowSleep = model.naps
        let style = model.current
        let reduced = model.respectReduceMotion && systemReducedMotion
        let energySaving = model.energyAware && systemLowPower
        follower.reducedMotion = reduced
        let wasP = follower.pos
        follower.anim.house = style.house
        follower.idleToy=model.idleToy
        follower.toyAllowed=IdleToy.supports(style) && !menuOpen && !yarn.present
        follower.spider = style.animal == .spider && style.house == nil
        follower.anim.spiderLegSpan = style.ears
        follower.step(dt, m)
        if script == nil, let c = follower.cue { model.sound(c) }

        // Step aside while typing, like the normal pointer does.
        if script == nil {
            let wasHidden = fade.hiding
            if pressed { fade = TypingFade() }
            fade.step(dt, enabled: model.hideTyping, pressed: m.typed, idle: follower.idle,toyPlaying:follower.anim.toyBeat != nil)
            if (tick == 1 || wasHidden) && !fade.hiding { identifyArrow() }
            keys = kc
        }
        var drew = false
        if fade.alpha == 0 {
            // Hide the view, not the display-link window, so mouse input still wakes it.
            if !cat.isHidden { cat.isHidden = true; power.hide() }
        } else {
            if cat.isHidden { cat.isHidden = false }
            let alpha = fade.alpha * CGFloat(model.opacity)
            if win.alphaValue != alpha { win.alphaValue = alpha }
            let q = follower.shrink < 0.995 ? k * follower.shrink : k
            let frame = CGRect(x: follower.pos.x - CGFloat(originU.x) * q, y: follower.pos.y - CGFloat(originU.y) * q,
                               width: CGFloat(canvasW) * q, height: CGFloat(canvasH) * q)
            // AppKit can round fractional frame sizes. Compare requested geometry.
            if lastFrame != frame {
                if lastFrame?.size != frame.size { win.setFrame(frame, display: false) }
                else { win.setFrameOrigin(frame.origin) }
                lastFrame = frame
            }
            drew = cat.render(follower.anim, style)
            if reduced { if power.showing { power.hide() } } else { power.step(dt, style, follower, k: q, alpha: alpha) }
        }

        let live = script == nil
        let requested = model.hidePointer && !fade.hiding && (!live || isArrow)
        let showDot = requested && model.showDot
        if showDot && lastDot != m.p {
            dotWin.setFrameOrigin(CGPoint(x:m.p.x-48,y:m.p.y-48))
            lastDot = m.p
        }
        if showDot && pressed && style.house != nil && !reduced {
            let pulse = CAKeyframeAnimation(keyPath:"transform.scale")
            pulse.values = [1,1.55,1]; pulse.keyTimes = [0,0.32,1]
            pulse.duration = 0.17
            dot.add(pulse, forKey:"press")
        }
        let dotAlpha: CGFloat = showDot ? 1 : 0
        if dotWin.alphaValue != dotAlpha { dotWin.alphaValue = dotAlpha }
        // Commit one visible frame before substituting the system pointer.
        // A missing Metal drawable, off-Space window or inactive screen
        // must leave a native arrow at the actual pointer location.
        let visible = requested && drew && !cat.isHidden && win.alphaValue >= 0.15 &&
            win.isVisible && win.isOnActiveSpace && win.occlusionState.contains(.visible)
        let marked = showDot ? (dotWin.isVisible && dotWin.isOnActiveSpace &&
            dotWin.occlusionState.contains(.visible) && dotWin.frame.contains(m.p)) : win.frame.contains(m.p)
        let current = lastDisplayFrame > 0 && now - lastDisplayFrame <= 0.32
        if handoff.shouldHide(arrowRequested: live && requested && current, drew: drew,
                              visible: visible, marked: marked, displayFrame: displayFrame) {
            if !SystemPointer.hidden || tick % 6 == 0 { SystemPointer.hide() }
        } else { SystemPointer.show() }
        yarn.step(dt, pointer: m.p, held: m.left, catDrag: false)
        if live && follower.spider && model.spiderAutoWeave && !reduced &&
            !fade.hiding && !menuOpen && !yarn.present &&
            SpiderPetTurn.wantsWeave(idle:follower.idle,held:follower.anim.held) {
            // Defer the handoff until the current display-link callback returns.
            DispatchQueue.main.async { [weak self] in
                guard let self,self.running,self.model.current.animal == .spider,
                      self.model.spiderAutoWeave,self.follower.idle>=SpiderPetTurn.idleThreshold else { return }
                self.onIdleWeave?()
            }
        }

        // Napping costs next to nothing: drop the frame rate when little is happening.
        let quiet = follower.idle > 1.5 && hypot(follower.pos.x - wasP.x, follower.pos.y - wasP.y) < 0.05 && !yarn.moving && !power.showing && follower.anim.toyBeat == nil
        let want = CursorFrameBudget.preferred(quiet: quiet, sleeping: follower.anim.act == .sleep, idle: follower.idle, energySaving: energySaving)
        let ceiling = CursorFrameBudget.maximum(preferred: want, energySaving: energySaving)
        if l.preferredFrameRateRange.preferred != want || l.preferredFrameRateRange.maximum != ceiling { l.preferredFrameRateRange = CAFrameRateRange(minimum: min(15, want), maximum: ceiling, preferred: want) }
    }

    var windowNumber: Int { win.windowNumber }
}

/// A ball of yarn that lives on the screen. Drag it, throw it, or let the cat bump into it.
final class Yarn: NSObject {
    private var win: NSWindow?, view: YarnView?
    private var c = CGPoint.zero, v = CGVector.zero, spin: CGFloat = 0, grabbed = false, lastP = CGPoint.zero
    private let r: CGFloat = 17
    var moving: Bool { win != nil && (grabbed || hypot(v.dx, v.dy) > 3) }
    var present: Bool { win != nil }

    func toss(from p: CGPoint) {
        if win == nil {
            let w = overlayWindow(CGSize(width: 64, height: 64), level: 2000); w.ignoresMouseEvents = false
            let y = YarnView(frame: CGRect(x: 0, y: 0, width: 64, height: 64)); y.owner = self
            w.contentView = y; win = w; view = y
        }
        c = CGPoint(x: p.x, y: p.y); v = CGVector(dx: .random(in: 380...620) * (Bool.random() ? 1 : -1), dy: .random(in: -300...300))
        win?.orderFrontRegardless(); place()
    }
    func remove() { win?.orderOut(nil); win = nil; view = nil }
    func grab() { grabbed = true; v = .zero }
    private func place() { win?.setFrameOrigin(CGPoint(x: c.x - 32, y: c.y - 32)) }

    func step(_ dt: Double, pointer p: CGPoint, held: Bool, catDrag: Bool) {
        guard win != nil else { return }
        let d = CGFloat(dt), pv = CGVector(dx: (p.x - lastP.x) / d, dy: (p.y - lastP.y) / d); lastP = p
        if grabbed {
            if held {
                v.dx += (pv.dx - v.dx) * 0.35; v.dy += (pv.dy - v.dy) * 0.35
                spin -= (p.x - c.x) / r; c = p
            } else { grabbed = false; let s = hypot(v.dx, v.dy); if s > 1600 { v.dx *= 1600 / s; v.dy *= 1600 / s } }
        } else {
            let ox = c.x - p.x, oy = c.y - p.y, dd = hypot(ox, oy), sp = hypot(pv.dx, pv.dy)
            if !held, dd < r + 4, sp > 420 { let n = max(dd, 1), push = min(700, sp * 0.45); v = CGVector(dx: ox / n * push * 0.4 + pv.dx / sp * push, dy: oy / n * push * 0.4 + pv.dy / sp * push) }
            c.x += v.dx * d; c.y += v.dy * d; spin -= v.dx * d / r
            let f = CGFloat(exp(-1.5 * dt)); v.dx *= f; v.dy *= f
            if hypot(v.dx, v.dy) < 3 { v = .zero }
            let scr = (NSScreen.screens.first { $0.frame.contains(c) } ?? NSScreen.screens.min { a, b in hypot(a.frame.midX - c.x, a.frame.midY - c.y) < hypot(b.frame.midX - c.x, b.frame.midY - c.y) })?.visibleFrame ?? .zero
            let b = scr.insetBy(dx: r, dy: r)
            if c.x < b.minX { c.x = b.minX; v.dx = abs(v.dx) * 0.7 }; if c.x > b.maxX { c.x = b.maxX; v.dx = -abs(v.dx) * 0.7 }
            if c.y < b.minY { c.y = b.minY; v.dy = abs(v.dy) * 0.7 }; if c.y > b.maxY { c.y = b.maxY; v.dy = -abs(v.dy) * 0.7 }
        }
        if moving { place(); view?.spin = spin; view?.needsDisplay = true }
    }
}

final class YarnView: NSView {
    weak var owner: Yarn?
    var spin: CGFloat = 0
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
    override func hitTest(_ p: NSPoint) -> NSView? { hypot(p.x - 32, p.y - 32) < 20 ? self : nil }
    override func mouseDown(with e: NSEvent) { owner?.grab() }
    override func rightMouseDown(with e: NSEvent) { owner?.remove() }
    override func draw(_ d: NSRect) {
        let c = NSGraphicsContext.current!.cgContext, r: CGFloat = 16, gold = NSColor(hex: "E5B437").cgColor, dark = NSColor(hex: "B98A1E").cgColor
        c.setFillColor(NSColor(white: 0, alpha: 0.14).cgColor); c.fillEllipse(in: CGRect(x: 20, y: 11, width: 34, height: 11))
        let tail = CGMutablePath(); tail.move(to: CGPoint(x: 38, y: 18)); tail.addCurve(to: CGPoint(x: 61, y: 15), control1: CGPoint(x: 48, y: 8), control2: CGPoint(x: 52, y: 22))
        c.setLineCap(.round)
        c.addPath(tail); c.setStrokeColor(.white); c.setLineWidth(4.6); c.strokePath()
        c.setFillColor(.white); c.fillEllipse(in: CGRect(x: 32 - r - 1.8, y: 32 - r - 1.8, width: 2 * r + 3.6, height: 2 * r + 3.6))
        c.addPath(tail); c.setStrokeColor(gold); c.setLineWidth(2); c.strokePath()
        c.translateBy(x: 32, y: 32); c.rotate(by: spin)
        c.addEllipse(in: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r)); c.clip(); c.setFillColor(gold); c.fill(CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r))
        c.setStrokeColor(dark); c.setLineWidth(1.1)
        for (g, n) in [(0.5, 5), (-1.0, 4), (2.2, 4)] as [(CGFloat, Int)] {
            c.saveGState(); c.rotate(by: g)
            for i in 0..<n { let y = 3 + CGFloat(i) * 3.2; c.move(to: CGPoint(x: -r, y: y - 5)); c.addQuadCurve(to: CGPoint(x: r * 0.7, y: y - 3), control: CGPoint(x: 0, y: y + 7)); c.strokePath() }
            c.restoreGState()
        }
    }
}
