import AppKit
import QuartzCore
import simd

/// Tests that use a scripted mouse, so the real pointer is never moved.
enum SelfTest {
    /// Runs the follower without any window and checks each reaction.
    static func logic() -> Bool {
        var ok = true
        func check(_ n: String, _ b: Bool, _ note: String = "") { print(b ? "PASS" : "FAIL", n, note); ok = ok && b }
        func run(_ secs: Double, _ f: Follower, _ g: (Double, Int) -> MouseSample) -> Set<Act> { var s = Set<Act>(); for i in 0..<Int(secs * 60) { f.step(1 / 60, g(Double(i) / 60, i)); s.insert(f.anim.act) }; return s }
        func at(_ x: CGFloat, _ y: CGFloat) -> MouseSample { var m = MouseSample(); m.p = CGPoint(x: x, y: y); return m }
        func fresh() -> Follower { let f = Follower(); f.size = 0.72; f.jump(to: CGPoint(x: 500, y: 500)); _ = run(1.5, f) { _, _ in at(500, 500) }; return f }

        check("default active cadence supports high refresh", CursorFrameBudget.preferred(quiet:false, sleeping:false, idle:0, energySaving:false) == 60 && CursorFrameBudget.maximum(preferred:60,energySaving:false) == 120)
        check("settled guardian cadence reduces from 60 to 30", CursorFrameBudget.preferred(quiet:true,sleeping:false,idle:5,energySaving:false) == 30)
        check("sleep settled cadence remains 15", CursorFrameBudget.preferred(quiet:true,sleeping:true,idle:46,energySaving:false) == 15)
        check("energy saving lowers resting and active cadence", CursorFrameBudget.preferred(quiet:true,sleeping:false,idle:5,energySaving:true) == 20 && CursorFrameBudget.preferred(quiet:false,sleeping:false,idle:0,energySaving:true) == 45)
        check("active motion always leaves slow sleep pacing", CursorFrameBudget.preferred(quiet:false,sleeping:true,idle:46,energySaving:false) == 60)
        if let spider = Style.builtins.first(where:{$0.animal == .spider}) {
            var signatures = Set<String>()
            for act in Act.allCases {
                let a = Animator();a.spider=true;a.play(act);a.gait = 2
                var finite = true, eight = true, maxExtent:Float = 0
                for heading:Float in [0,.pi/2,.pi,-.pi/2] {
                    for t:Float in [0.08,0.26,0.57,0.80] {
                        a.heading=heading;a.seek(t)
                        let r=buildRig(a.pose,style:spider,heading:heading+a.spin,eyes:a.eyes,spinner:-1,time:t,bones:true,animation:a)
                        eight = eight && r.bones.filter{$0.count==4}.count==8 && r.prims.count>=40
                        for p in r.prims { for v in [p.a,p.b,p.sh,p.up,p.info] { finite = finite && v.x.isFinite && v.y.isFinite && v.z.isFinite && v.w.isFinite };maxExtent=max(maxExtent,abs(p.a.x-originU.x)+p.a.w,abs(p.b.x-originU.x)+p.b.w) }
                        if heading==0 && t==0.26 { signatures.insert(r.prims.map{String(format:"%.1f,%.1f",$0.b.x,$0.b.y)}.joined(separator:";")) }
                    }
                }
                check("Orb Weaver eight articulated legs, finite geometry — "+act.rawValue,eight && finite && maxExtent<117)
            }
            check("Orb Weaver distinct action poses",signatures.count==16,"\(signatures.count) distinct")
            // A live moving spider's stance toe stays in world-space even
            // as the body translates and changes heading.
            let live=Follower();live.spider=true;live.size=0.72;live.jump(to:CGPoint(x:500,y:500))
            func toeWorld(_ f:Follower,_ point:V3,_ h:Float,_ pos:CGPoint)->V2 {
                let k=Float(f.size*f.shrink),ch=cos(h),sh=sin(h)
                return V2(Float(pos.x)+k*(point.x*ch-point.y*sh),Float(pos.y)+k*((point.x*sh+point.y*ch)*0.56+point.z*0.8285))
            }
            var locks=0,maxError:Float=0,peakChange:Float=0
            for n in 0..<180 {
                let before=live.anim.spiderSkeleton.pose, h=live.anim.heading,p=live.pos
                let t=Double(n)/60
                live.step(1/60,at(500+100*t,500+24*sin(t*2)))
                let sk=live.anim.spiderSkeleton
                for j in sk.lockedLegs {
                    let old=toeWorld(live,before.legs[j].toe,h,p),new=toeWorld(live,sk.pose.legs[j].toe,live.anim.heading,live.pos)
                    maxError=max(maxError,simd_length(old-new));locks+=1
                }
                if n>2 { peakChange=max(peakChange,simd_length(sk.pose.abdomen-before.abdomen)) }
            }
            check("Spider stance contacts pinned during pursuit",locks>100 && maxError<0.1,"\(locks) locked updates, \(maxError) pt drift")
            check("Spider rear body spring finite and continuous",peakChange>0 && peakChange<4,"\(peakChange) rig units/frame")
            let beforeStop=live.anim.spiderSkeleton.gaitWeight
            live.anim.play(.idle);live.anim.step(1/60)
            check("Spider gait blends after stopping",beforeStop>0.4 && live.anim.spiderSkeleton.gaitWeight>0 && live.anim.spiderSkeleton.gaitWeight<beforeStop)
            let reactive=Animator();reactive.spider=true;reactive.play(.idle);reactive.seek(0)
            reactive.turnRate=9;reactive.push=1;reactive.step(1/60)
            let sp=reactive.spiderSkeleton.pose
            check("Spider expressive head and abdomen have independent response",abs(sp.headAngles.x)>0 && abs(sp.thorax.y)>abs(sp.abdomen.y))
            let sf = fresh();sf.spider=true
            var sample=at(760,520);sample.leftClicks=1;sf.step(1/60,sample)
            let a=sf.anim, rig=buildRig(a.pose,style:spider,heading:a.heading+a.spin,eyes:a.eyes,spinner:-1,time:a.time,bones:true,animation:a)
            let expected=a.tapPoint ?? .zero
            check("Orb Weaver foreleg contacts click",a.act == .leftPaw && simd_length(rig.paw-expected)<3)
            check("Orb Weaver automatic web only idle and not held",!SpiderPetTurn.wantsWeave(idle:49.9,held:false) && !SpiderPetTurn.wantsWeave(idle:52,held:true) && SpiderPetTurn.wantsWeave(idle:50,held:false))
            let turn=SpiderPetTurn(origin:CGPoint(x:10,y:20),started:100,buttons:42)
            check("Orb Weaver movement or click wakes after grace",!turn.shouldReturn(pointer:CGPoint(x:20,y:20),now:100.4,buttons:43) && !turn.shouldReturn(pointer:CGPoint(x:12,y:20),now:102,buttons:42) && turn.shouldReturn(pointer:CGPoint(x:18,y:20),now:102,buttons:42) && turn.shouldReturn(pointer:CGPoint(x:10,y:20),now:102,buttons:43))
        } else { check("Orb Weaver built-in exists",false) }

        check("system language resolves Traditional separately from Simplified",
              AppText.preferred(["zh-HK"])=="zh-Hant" && AppText.preferred(["zh-Hans-CN"])=="zh-Hans" && AppText.preferred(["ja-JP"])=="ja" && AppText.preferred(["de-DE","es-MX"])=="es")
        let oldLanguage=AppText.active
        for code in ["zh-Hant","zh-Hans","fr","es","ja"] {
            AppText.use(code)
            check("UI language translates controls "+code,L("Walk") != "Walk" && L("Customize…") != "Customize…" && L("not a key")=="not a key")
        };AppText.use(oldLanguage)
        func pack(_ name:String,_ strings:[String:String])->Data { try! JSONEncoder().encode(AppText.Pack(name:name,strings:strings)) }
        check("translation accepts a valid text-only pack", (try? AppText.decode(pack("Test",["Walk":"W"]))) != nil)
        check("translation rejects unknown keys and controls", (try? AppText.decode(pack("Test",["execute":"bad"]))) == nil && (try? AppText.decode(pack("Test",["Walk":"\u{202E}W"]))) == nil)
        check("translation rejects oversized data", (try? AppText.decode(Data(repeating:32,count:131073))) == nil)
        check("all curated themes have different accent colours",Set(StudioTheme.allCases.map(\.accentHex)).count==StudioTheme.allCases.count)
        check("theme controls have 4.5:1 contrast on editor backgrounds",StudioTheme.allCases.allSatisfy {
            StudioTheme.contrast($0.controlHex,$0.backgroundHex)>=4.5 && StudioTheme.contrast($0.controlHex,$0.cardHex)>=4.5
        })
        if ProcessInfo.processInfo.environment["CATCURSOR_DIR"] != nil {
            let m=Model(),old=(m.language,m.idleToy,m.studioTheme)
            m.language="zh-Hant";m.idleToy = .fish;m.studioTheme = .ocean
            let n=Model()
            check("locale, toy, and theme preferences persist",n.language=="zh-Hant" && n.idleToy == .fish && n.studioTheme == .ocean)
            (m.language,m.idleToy,m.studioTheme)=old
        }
        check("release notice first launch and numeric upgrade",UpdateNotice.shouldShow(current:"1.5.4",previous:nil) && UpdateNotice.shouldShow(current:"1.5.10",previous:"1.5.9"))
        check("release notice no repeat or downgrade",!UpdateNotice.shouldShow(current:"1.5.4",previous:"1.5.4") && !UpdateNotice.shouldShow(current:"1.5.3",previous:"1.5.4"))
        check("release notice malformed current version rejected",!UpdateNotice.shouldShow(current:"",previous:nil) && !UpdateNotice.shouldShow(current:"1.x",previous:"1.5.3"))
        let noticeSuite="local.catcursor.notice."+UUID().uuidString
        if let d=UserDefaults(suiteName:noticeSuite) {
            check("update notice only first launch of each release",UpdateNotice.pending(d,version:"1.5.4"))
            UpdateNotice.markShown(d,version:"1.5.4")
            UpdateNotice.markShown(d,version:"1.5.3")
            check("seen version is monotonic and stored",!UpdateNotice.pending(d,version:"1.5.4") && d.string(forKey:UpdateNotice.seenKey)=="1.5.4" && UpdateNotice.pending(d,version:"1.5.5"))
            d.removePersistentDomain(forName:noticeSuite)
        }
        var game=ToyGame()
        for _ in 0..<719 { game.step(1/60,kind:.mouse,allowed:true,interrupted:false) }
        check("idle toy does not start before quiet 12 seconds",game.beat==nil)
        for _ in 0..<5 { game.step(1/60,kind:.mouse,allowed:true,interrupted:false) }
        check("idle mouse toy starts after quiet time",game.beat?.kind == .mouse)
        game.step(1/60,kind:.mouse,allowed:true,interrupted:true)
        check("toy interrupts immediately on input",game.beat==nil && game.calm==0)
        var seen=Set<String>()
        for _ in 0..<4 {
            game.reset()
            for _ in 0..<122 {game.step(0.1,kind:.surprise,allowed:true,interrupted:false)}
            if let b=game.beat {seen.insert(b.kind.rawValue)}
        }
        check("surprise toy visits all four options",seen.count==4)
        for toy in IdleToy.playable {
            var finite=true,changes=Set<String>()
            for n in 0..<72 {
                let beat=ToyBeat(kind:toy,seconds:Float(n)/6),q=beat.spot
                var pose=Pose();beat.apply(&pose)
                finite=finite && [q.x,q.y,q.z,pose.head.x,pose.fl.z,pose.fr.z].allSatisfy{$0.isFinite} && simd_length(q)<90
                changes.insert(String(format:"%.1f,%.1f,%.1f",pose.head.x,pose.fl.z,pose.fr.z))
            }
            check("original idle toy moves and coordinates poses "+toy.rawValue,finite && changes.count>5)
        }
        let tf=fresh();tf.idleToy = .feather;tf.toyAllowed=true
        for _ in 0..<780 {tf.step(1/60,at(500,500))}
        check("optional toy integrates with existing sitting animation",tf.anim.toyBeat?.kind == .feather)
        var typed=at(500,500);typed.typed=true;tf.step(1/60,typed)
        check("typing suppresses toy without recording keys",tf.anim.toyBeat==nil)
        check("spider and painted guardians retain their own idle behaviors",Style.builtins.filter{$0.animal == .spider || $0.house != nil}.allSatisfy{!IdleToy.supports($0)})
        var fadeToy=TypingFade();fadeToy.step(1/60,enabled:true,pressed:true,idle:8)
        for _ in 0..<1799 {fadeToy.step(1/60,enabled:true,pressed:false,idle:12,toyPlaying:true)}
        check("typing keeps pointer native before 30 seconds quiet",fadeToy.hiding)
        for _ in 0..<5 {fadeToy.step(1/60,enabled:true,pressed:false,idle:42,toyPlaying:true)}
        check("optional play may return after long quiet typing pause",!fadeToy.hiding)
        var f = fresh(); check("settles to idle", f.anim.act == .idle, f.anim.act.rawValue)
        let paw = projectGround(cos(f.anim.heading) * 33, sin(f.anim.heading) * 33)
        check("paws rest on the pointer", hypot(f.pos.x + CGFloat(paw.x) * 0.72 - 500, f.pos.y + CGFloat(paw.y) * 0.72 - 501) < 2)
        for (n, x, y) in [("right", 900.0, 500.0), ("left", 100, 500), ("up", 500, 900), ("down", 500, 100)] {
            f = fresh(); let s = run(0.6, f) { _, _ in at(x, y) }
            check("runs \(n)", s.contains(.run)); check("catches up \(n)", hypot(f.pos.x - x, f.pos.y - y) < 45, "gap \(Int(f.gap))")
        }
        for (n, a) in [("right", Float(0)), ("left", .pi), ("up", .pi / 2), ("down", -.pi / 2)] { for v in [60.0, 150, 400] {
            f = fresh(); _ = run(1, f) { t, _ in at(500 + CGFloat(cos(a)) * v * t, 500 + CGFloat(sin(a)) * v * t) }
            check("faces \(n) when going \(n) at \(Int(v))", abs(wrapAngle(f.anim.heading - a)) < 0.3, "\(f.anim.heading)")
        } }
        f = fresh(); var worst: Float = 0; _ = run(20, f) { t, i in   // frantic use: the springs must never fly apart
            var m = at(500 + 380 * CGFloat(sin(t * 3.1) * cos(t * 1.7)), 500 + 300 * CGFloat(sin(t * 2.3))); m.leftClicks = i % 47 == 0 ? 1 : 0; m.scroll = i % 200 < 30 ? 6 : 0
            let p = f.anim.pose; worst = max(worst, simd_length(p.head), simd_length(p.hip), simd_length(p.chest), simd_length(p.fl)); if worst.isNaN { worst = 999 }; return m }
        check("body holds together", worst < 95, "\(worst)")
        f = fresh(); for _ in 0..<40 { var m = at(900, 500); m.leftClicks = 1; f.step(0.5, m) }
        check("survives a slow computer", simd_length(f.anim.pose.head) < 95)
        f = fresh(); check("slow move walks", run(1, f) { t, _ in at(500 + 90 * t, 500) }.contains(.walk))
        f = fresh(); check("left click", run(0.1, f) { _, i in var m = at(500, 500); m.leftClicks = i == 2 ? 1 : 0; return m }.contains(.leftPaw))
        f = fresh(); check("right click", run(0.1, f) { _, i in var m = at(500, 500); m.rightClicks = i == 2 ? 1 : 0; return m }.contains(.rightPaw))
        f = fresh(); check("middle click", run(0.1, f) { _, i in var m = at(500, 500); m.otherClicks = i == 2 ? 1 : 0; return m }.contains(.bothPaws))
        f = fresh(); check("drag", run(0.5, f) { t, i in var m = at(500 + 100 * t, 500); m.left = true; m.leftClicks = i == 0 ? 1 : 0; return m }.contains(.drag))
        _ = run(1, f) { _, _ in at(550, 500) }; check("drag ends", f.anim.act == .idle, f.anim.act.rawValue)
        f = fresh(); check("scroll rolls", run(0.4, f) { _, _ in var m = at(500, 500); m.scroll = 4; return m }.contains(.roll))
        _ = run(1, f) { _, _ in at(500, 500) }; check("roll ends", f.anim.act == .idle, f.anim.act.rawValue)
        f = fresh(); check("volume talks", run(0.1, f) { _, i in var m = at(500, 500); m.volume = i == 1 ? 0.5 : nil; return m }.contains(.meow))
        f = fresh(); check("busy waits", run(0.2, f) { _, _ in var m = at(500, 500); m.busy = true; return m }.contains(.loading))
        f = fresh(); var s = run(1.6, f) { t, _ in at(500 + 35 * CGFloat(sin(t * 2 * .pi * 3)), 500) }; check("gentle shake purrs", s.contains(.purr) && !s.contains(.fall))
        f = fresh(); s = run(1.6, f) { t, _ in at(500 + 150 * CGFloat(sin(t * 2 * .pi * 4)), 500) }; check("hard shake falls", s.contains(.fall) && !s.contains(.purr))
        for (n, wide, fast, a) in [("spinning", 150.0, 4.0, Act.fall), ("purring", 35.0, 3.0, Act.purr)] {
            f = fresh()
            for i in 0..<200 where f.anim.act != a { f.step(1 / 60.0, at(500 + CGFloat(wide * sin(Double(i) / 60 * 2 * .pi * fast)), 500)) }
            var stalls = 0, busy = 0, far: CGFloat = 0
            for i in 0..<100 {
                let q = Double(i) / 60 * 2.2, p = f.pos
                f.step(1 / 60.0, at(500 + CGFloat(400 * sin(q)), 900 - CGFloat(400 * cos(q))))
                if f.anim.act == a { busy += 1 }
                if i > 30 { far = max(far, f.gap); if hypot(f.pos.x - p.x, f.pos.y - p.y) < 2 { stalls += 1 } }
            }
            check("glides along while \(n)", stalls == 0 && busy == 100 && far < 260)
        }
        f = fresh(); s = run(60, f) { _, _ in at(500, 500) }; check("sits, then sleeps", s.contains(.sit) && f.anim.act == .sleep)
        check("wakes", run(0.3, f) { _, _ in at(530, 500) }.contains(.wake))
        f = fresh(); f.allowSleep = false; check("no nap when off", !run(60, f) { _, _ in at(500, 500) }.contains(.sleep))
        func cues(_ secs: Double, _ g: (Double, Int) -> MouseSample) -> [Act] { let f = fresh(); var l: [Act] = []; for i in 0..<Int(secs * 60) { f.step(1 / 60, g(Double(i) / 60, i)); if let c = f.cue { l.append(c) } }; return l }
        check("one sound per click", cues(1) { _, i in var m = at(500, 500); m.leftClicks = i == 2 ? 1 : 0; return m } == [.leftPaw])
        check("one sound per scroll", cues(1) { _, _ in var m = at(500, 500); m.scroll = 4; return m } == [.roll])
        check("one sound per volume change", cues(1) { _, i in var m = at(500, 500); m.volume = i == 1 ? 0.5 : nil; return m } == [.meow])
        check("hard shake sounds once", cues(1.6) { t, _ in at(500 + 150 * CGFloat(sin(t * 2 * .pi * 4)), 500) } == [.fall])
        check("moving and resting are silent", cues(60) { t, _ in at(500 + min(400, 300 * t), 500) }.isEmpty)
        let broken = Sounds.shared.broken(); check("every sound file plays", broken.isEmpty, broken.joined(separator: " "))
        var fade = TypingFade()
        fade.step(1/60, enabled: true, pressed: true, idle: 0.1)
        check("typing during mouse movement stays visible", !fade.hiding && fade.alpha == 1)
        for _ in 0..<60 { fade.step(1/60, enabled: true, pressed: true, idle: 1) }
        check("typing reaches zero opacity", fade.hiding && fade.alpha == 0)
        fade.step(1/60, enabled: true, pressed: false, idle: 0)
        check("pointer input wakes on the first frame", !fade.hiding && fade.alpha > 0)
        fade.step(1/60, enabled: true, pressed: true, idle: 1)
        fade.step(1/60, enabled: false, pressed: false, idle: 1)
        check("changing the typing setting restores visibility", !fade.hiding)
        for delta: CGFloat in [0.5, 0.25] {
            let still = fresh()
            var hidden = TypingFade()
            for _ in 0..<60 { hidden.step(1/60, enabled: true, pressed: true, idle: still.idle) }
            let faded = hidden.hiding && hidden.alpha == 0
            still.step(1/120, at(500 + delta, 500))
            hidden.step(1/120, enabled: true, pressed: false, idle: still.idle)
            check("typing wakes on \(delta) pt movement", faded && !hidden.hiding && hidden.alpha > 0)
        }
        var handoff = PointerHandoff()
        func hide(_ arrow: Bool = true, drew: Bool = true, visible: Bool = true,
                  marked: Bool = true, frame: Bool = true) -> Bool {
            handoff.shouldHide(arrowRequested: arrow, drew: drew, visible: visible, marked: marked, displayFrame: frame)
        }
        check("click cannot prime before display", !hide(frame: false) && !hide() && hide())
        check("no drawable restores native immediately", !hide(drew: false) && !hide() && hide())
        check("off Space restores native immediately", !hide(visible: false) && !hide() && hide())
        check("missing marker prevents hiding", !hide(marked: false) && !hide() && hide())
        check("native shape or typing keeps native pointer", !hide(false) && !hide() && hide())
        let anim = Animator()
        func rig(_ bones: Bool) -> RigFrame {
            buildRig(anim.pose, style: Style.builtins[0], heading: anim.heading, eyes: anim.eyes, spinner: -1, time: 0, bones: bones)
        }
        let plain = rig(false), debug = rig(true)
        check("bones are only built for the debug view", plain.bones.isEmpty && debug.bones.count == 8 &&
              plain.prims.count == debug.prims.count && plain.paw == debug.paw && plain.head == debug.head)
        for _ in 0..<200 { let r = Style.random(); if (try? JSONDecoder().decode(Style.self, from: JSONEncoder().encode(r))) != r { check("style round trip", false) } }
        f = fresh(); _ = run(0.6, f) { _, _ in at(900, 500) }; _ = run(1.5, f) { _, _ in at(900, 500) }
        check("turns back to face you", abs(wrapAngle(f.anim.heading + 0.8)) < 0.1, "\(f.anim.heading)")
        if ProcessInfo.processInfo.environment["CATCURSOR_DIR"] != nil {
            let q = Model(), was = (q.sounds, q.soundVolume);
            let defaults=UserDefaults(suiteName:"local.catcursor.test")!
            let settings=(q.spiderAutoWeave,q.respectReduceMotion,q.energyAware,q.selected)
            q.spiderAutoWeave=false;q.respectReduceMotion=false;q.energyAware=false
            check("spider and motion settings persist",{ let r=Model();return !r.spiderAutoWeave && !r.respectReduceMotion && !r.energyAware }())
            defaults.set(true,forKey:"spiderMode")
            let migrated=Model()
            check("old standalone web migration chooses complete Spider",migrated.selected=="orbweaver" && !defaults.bool(forKey:"spiderMode") && !migrated.spiderWeaving)
            check("Spider always among the first two featured pets",migrated.featuredStyles.prefix(2).map(\.id)==["midnight","orbweaver"] && migrated.featuredStyles.filter{$0.id=="orbweaver"}.count==1)
            migrated.selectSpider()
            check("direct Spider shortcut selects the full pet",migrated.current.animal == .spider && !migrated.spiderWeaving)
            (q.spiderAutoWeave,q.respectReduceMotion,q.energyAware,q.selected)=settings
            q.sounds=false;q.soundVolume=0.3
            check("sound settings are remembered", { let r = Model(); return !r.sounds && r.soundVolume == 0.3 }()); (q.sounds, q.soundVolume) = was
            let a = Model(); a.selected = "marmalade"; a.edit { $0.fur = "3366FF" }; a.edit { $0.name = "Blue" }
            check("editing a built-in makes one copy", a.custom.count == 1 && a.current.name == "Blue" && Style.builtins[1].fur == "F08C2E")
            a.save(); let b = Model(); check("custom style survives a restart", b.custom == a.custom && b.current == a.current)
            b.remove(b.current); check("delete falls back to Midnight", b.custom.isEmpty && b.current.id == "midnight")
            b.save()
            check("intentional deletion persists", Model().custom.isEmpty)
            do {
                let fm = FileManager.default, dir = Store.folder.appendingPathComponent(UUID().uuidString)
                try fm.createDirectory(at: dir, withIntermediateDirectories: false)
                defer { try? fm.removeItem(at: dir) }
                let url = dir.appendingPathComponent("styles.json"), bad = Data("incomplete".utf8)
                let first = Model(file: url)
                first.save()
                check("first launch leaves the disk alone", first.styleNotice == nil && !fm.fileExists(atPath: url.path))
                try bad.write(to: url)
                let damaged = Model(file: url)
                damaged.save()
                check("closing preserves unreadable styles", damaged.styleNotice != nil && (try? Data(contentsOf: url)) == bad)
                damaged.duplicate(); damaged.save()
                let backups = try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil).filter { $0.lastPathComponent.hasPrefix("styles-unreadable-") }
                check("editing keeps an exact backup before recovery", backups.count == 1 &&
                      (try? Data(contentsOf: backups[0])) == bad && Model(file: url).custom.count == 1)
            } catch { check("style storage", false, error.localizedDescription) }
        }
        for (i, action) in [Act.leftPaw, .rightPaw, .bothPaws].enumerated() {
            f = fresh(); f.anim.play(.sleep); f.anim.seek(45)
            var m = at(500, 500)
            if i == 0 { m.leftClicks = 1 } else if i == 1 { m.rightClicks = 1 } else { m.otherClicks = 1 }
            for dt in [1.0/15, 1.0/120] {
                f.step(dt, m)
                let pose = f.anim.pose
                check("first frame contact from sleep or repeat \(action) \(dt)",
                      f.cue == action && (i == 1 || pose.fl.z < 8) && (i == 0 || pose.fr.z < 8))
            }
        }
        f = fresh()
        var fastClick = at(960, 800); fastClick.leftClicks = 1
        f.step(1.0 / 120, fastClick)
        check("fast click catches the new point immediately", hypot(f.pos.x - 960, f.pos.y - 800) < 36)
        for style in [Style.builtins[0]] + House.styles {
            let f = buildRig(Pose(), style: style, heading: -2.3, eyes: Animator().eyes, spinner: -1, time: 0)
            let cat = Style.builtins[0]
            check("Midnight eyes \(style.name)", style.eye == cat.eye && style.pupil == cat.pupil && style.pattern == .solid)
            check("no outline \(style.name)", f.u.p1.y == 0)
        }
        check("nine house styles", Set(House.styles.map { $0.id }).count == 9)
        for style in House.styles {
            let house = style.house!
            let src = house.resource("webp",skin:true).flatMap { CGImageSourceCreateWithURL($0 as CFURL,nil) }
            let dims = src.flatMap { CGImageSourceCopyPropertiesAtIndex($0,0,nil) as? [CFString:Any] }
            let volume = house.resource("mesh").flatMap { try? Data(contentsOf:$0) }
            check("paint and depth " + style.name, house.icon != nil &&
                  dims?[kCGImagePropertyPixelWidth] as? Int == 1536 &&
                  dims?[kCGImagePropertyPixelHeight] as? Int == 1024 && volume?.count == 24672)
            let body = Anatomy(house,Pose(),0,0,0,0)
            check("solid sockets and vertebrae " + style.name, (house == .xijing ? body.count == 5 : body.count >= 6) &&
                  body.spine.count == (house == .zhizhi ? 48 : 0) &&
                  (0..<body.count).allSatisfy { body.parts[$0*4+2].w != 0 })
            if house == .xijing {
                check("orca has two flippers and no attached water or streamers",
                      (0..<body.count).map { Int(body.parts[$0*4].w) }.sorted() == [0,1,2,3,3])
            }
            let action = Anatomy(house,Pose(),0.3,1.4,0.6,0)
            check("independent depth motion " + style.name,
                  (0..<body.count).contains { body.parts[$0*4+2].z != action.parts[$0*4+2].z ||
                                             body.parts[$0*4+3].z != action.parts[$0*4+3].z })
            let braking = Animator()
            braking.house = house
            braking.play(.run)
            let coasting = SurfaceMotion()
            var deflections: [Float] = []
            for i in 0..<60 {
                braking.push = i < 15 ? 1 : (i < 32 ? -1 : 0)
                braking.step(1/60)
                func frame(_ local: Bool) -> PaintedPose {
                    braking.exportLocalTracks = local
                    return buildRig(braking.pose,style:style,heading:0,eyes:braking.eyes,spinner:-1,
                                    time:braking.time,wind:braking.wind,animation:braking).painted!
                }
                let local = frame(true), live = frame(false)
                let face = (0..<body.count).first { body.parts[$0*4].w == 0 }!*4
                // An orca's torso and stock must never rotate separately.
                // Its acceleration travels through the shared deformation.
                var reference = local
                coasting.project(&reference,facing:0,time:braking.time,act:.run,acceleration:0)
                deflections.append(house == .xijing ? live.contact.x-reference.contact.x :
                    live.anatomy.parts[face+2].x - local.anatomy.parts[face+2].x)
            }
            check("launch and brake settle independently " + style.name,
                  deflections[14]>0.07 && deflections[31] < -0.07 && abs(deflections[59]) < 0.001,"\(deflections[14]) \(deflections[31]) \(deflections[59])")
            let continuity = Animator()
            continuity.house = house
            var previous: Float = 0, continuous = true
            for i in 0..<180 {
                continuity.play([Act.idle,.walk,.run,.drag,.sit,.idle][i/30])
                continuity.step(1.0/60)
                let phase = continuity.paintPhase
                let d = frac(phase-previous)
                continuous = continuous && d > 0 && d < 0.05
                previous = phase
            }
            check("gait changes keep their phase " + style.name, continuous)
            for fps in [30,60,120] {
                let rider = Animator()
                rider.house = house
                let dt = 1/Float(fps)
                var prior: Float?, peak: Float = 0, middle = false, settled = false
                var rollExit: Float = 0, bridge = false
                for i in 0..<(fps*3) {
                    rider.heading = i < fps/3 ? 0 : -.pi
                    rider.play(i < fps ? .run : i < fps*3/2 ? .roll : i < fps*2 ? .stretch : .idle)
                    rider.step(dt)
                    let p = buildRig(rider.pose,style:style,heading:rider.heading,eyes:rider.eyes,
                                     spinner:-1,time:rider.time,wind:rider.wind,animation:rider).painted!
                    if let prior { peak = max(peak,abs(wrapAngle(p.rotation.x-prior))) }
                    if i < fps { middle = middle || abs(p.rotation.w)<0.6 }
                    if i == fps-1 { settled = p.rotation.w < -0.95 }
                    if i == fps*3/2 { rollExit = abs(p.rotation.z); bridge = p.dissolve > 0.8 }
                    prior = p.rotation.x
                }
                check("continuous turn and settle \(fps) " + style.name,
                      middle && settled && peak < 23*dt,"peak \(peak)")
                check("roll inertia and exposure bridge \(fps) " + style.name, rollExit > 1 && bridge)
            }
            // The press marker must land at the real click without teleporting
            // the animal, even when the pointer outruns a turn.
            for tap: Act in [.leftPaw,.rightPaw,.bothPaws] {
                let rider = fresh(), a = rider.anim
                a.house = house
                var prior: PaintedPose?, peak: Float = 0, error: Float = 0
                var continuous = true
                for i in 0..<55 {
                    let pressed = i==15 || i==23 || i==42
                    let x: CGFloat = i<15 ? 500 : (i<42 ? 710 : 480)
                    var m = at(x,500)
                    if pressed {
                        if tap == .leftPaw { m.leftClicks = 1 }
                        if tap == .rightPaw { m.rightClicks = 1 }
                        if tap == .bothPaws { m.otherClicks = 1 }
                    }
                    let was = rider.pos
                    rider.step(1/60,m)
                    let f = buildRig(a.pose,style:style,heading:a.heading,eyes:a.eyes,
                                     spinner:-1,time:a.time,wind:a.wind,strike:a.strike,animation:a)
                    let v = f.painted!
                    if let old = prior {
                        let dx = v.cell.y-old.cell.y, dy = v.cell.z-old.cell.z
                        peak = max(peak,hypot(dx,dy))
                        continuous = continuous && abs(wrapAngle(v.rotation.x-old.rotation.x))<0.4
                            && abs(v.rotation.y-old.rotation.y)<0.13 && abs(v.rotation.z-old.rotation.z)<0.18
                    }
                    if pressed {
                        let point = (f.paw-originU)*Float(rider.size)
                        error = max(error,simd_distance(point,V2(Float(x-rider.pos.x),Float(500-rider.pos.y))))
                        continuous = continuous && a.act==tap && a.strike==1 &&
                            hypot(rider.pos.x-was.x,rider.pos.y-was.y)<45
                    }
                    prior = v
                }
                check("continuous press " + style.name + tap.rawValue,continuous && peak<6 && error<0.002,
                      "point \(error) peak \(peak)")
            }
            if house == .zhizhi {
                var shortest: Float = .infinity, longest: Float = 0, reach: Float = .infinity
                var opposition: Float = 0
                for i in 0..<72 {
                    let beat = Float(i)*Float.pi/36
                    for speed: Float in [0,0.45,1] {
                        let b = Anatomy(house,Pose(),0,beat,speed,0)
                        for j in 1..<48 {
                            let d = b.spine[j]-b.spine[j-1]
                            let span = simd_length(V3(d.x,d.y,d.z))
                            shortest = min(shortest,span); longest = max(longest,span)
                        }
                        if speed == 1 {
                            reach = min(reach,b.spine[0].x-b.spine[47].x)
                            let other = Anatomy(house,Pose(),0,beat + .pi,speed,0)
                            opposition += (b.spine[0].y-other.spine[0].y)*(b.spine[47].y-other.spine[47].y)
                        }
                    }
                }
                check("dragon spine keeps continuous spacing",shortest>3 && longest<17,"\(shortest)...\(longest)")
                check("dragon extends low with half-cycle tail delay",reach>345 && opposition<0,"\(reach) \(opposition)")
            }
            if house == .xijing {
                var joined = true
                for i in 0..<72 {
                    let b = Anatomy(house,Pose(),0,Float(i)*0.1,Float(i%2),0).parts
                    joined = joined && b[0].x==b[8].x && b[0].y==b[8].y && b[0].z==b[8].z &&
                             b[2].x==b[10].x && b[2].z==b[10].z && b[3].x==b[11].x
                }
                check("orca stock and flukes share the same coordinate frame",joined)
            }
            var strokes = Set<Int>()
            for act in Act.allCases {
                let actor = Animator()
                actor.house = house
                actor.play(act)
                var valid = true, moving = false
                var prior: [P4]?
                for i in 0..<Int((act.duration ?? 1.5) * 60) {
                    actor.step(1.0/60)
                    let frame = buildRig(actor.pose, style: style, heading: -2.3 + actor.spin,
                                         eyes: actor.eyes, spinner: act == .loading ? frac(actor.time) : -1,
                                         time: actor.time, wind: actor.wind, bones: true, strike: actor.strike, animation: actor)
                    guard let a = frame.painted else { valid = false; break }
                    let packed = a.anatomy.parts + a.anatomy.spine
                    valid = valid && packed.allSatisfy { simd_length_squared($0).isFinite }
                    valid = valid && !frame.bones.isEmpty && a.track.allSatisfy { simd_length_squared($0).isFinite }
                    valid = valid && a.cell.x >= 0 && a.cell.x < 144 && a.cell.w > 0
                    if i == 0 && [.leftPaw,.rightPaw,.bothPaws].contains(act) {
                        valid = valid && a.contact.z == 1
                        strokes.insert(Int(a.cell.x))
                    }
                    if let previous = prior { moving = moving || previous != a.track }
                    prior = a.track
                }
                check("skeleton \(style.id) \(act.rawValue)", valid && moving)
            }
            check("distinct contact exposures " + style.name, strokes == Set([11,85,38]))
            let f = buildRig(Pose(),style:style,heading:0,eyes:.open,spinner:-1,time:0)
            let g = buildRig(Pose(),style:style,heading:1,eyes:.open,spinner:-1,time:0)
            check("3D turn " + style.name, f.painted?.rotation.x != g.painted?.rotation.x &&
                  f.painted?.cell.x == 120 && g.painted?.cell.x == 120 && f.prims.isEmpty)
        }
        // Heroes
        check("six heroes", Style.builtins.filter { $0.power != .none }.count == 6)
        let old = #"{"pattern":1,"name":"Old","accent":"E5B437","accessory":"collar","fluff":1,"outline":"FAFAF7","ears":1,"word":"MEOW!","head":1,"emoji":"🐸","pupil":"15181C","eye":"F2D24B","accessoryColor":"D8392F","animal":"cat","eyeSize":1,"outlineWidth":1,"fur2":"59626F","pupilSize":0.8,"inner":"C8A3A6","nose":true,"chub":1,"tail":1,"id":"OLD","fur":"8E97A3"}"#
        check("styles saved before heroes still open", (try? JSONDecoder().decode(Style.self, from: Data(old.utf8)))?.power == Power.none)
        for s in Style.builtins {
            let p = Powers(), hero = s.power != .none; f = fresh(); var most = 0, slow = 0.0
            func go(_ secs: Double, _ g: (Double, Int) -> MouseSample) { for i in 0..<Int(secs * 60) { f.step(1 / 60, g(Double(i) / 60, i)); let t = CACurrentMediaTime(); p.step(1 / 60, s.power, style: s, feet: f.pos, k: 0.72, act: f.anim.act, cue: f.cue, paw: f.pos); most = max(most, p.sparks(s, k: 0.72).count); slow = max(slow, CACurrentMediaTime() - t) } }
            go(3) { t, _ in at(500 + 700 * sin(t * 4), 500 + 300 * cos(t * 5)) }; let trail = most
            most = 0; go(3) { _, _ in at(500, 500) }; most = 0; go(0.4) { _, i in var m = at(500, 500); m.leftClicks = i == 2 ? 1 : 0; return m }
            check("\(s.name): trail and tap", hero ? trail > 15 && most > 3 : trail == 0 && most == 0, "trail \(trail), tap \(most), slowest \(String(format: "%.2f", slow * 1000)) ms")
            go(45) { _, _ in at(500, 500) }; check("\(s.name): nothing left while asleep", p.empty)
            _ = trail
        }
        return ok
    }

    /// Plays every reaction on screen with a scripted pointer, saving pictures of the overlay window only.
    static func run(_ o: Overlay, _ m: Model) {
        let s = NSScreen.main!.frame, c = CGPoint(x: s.midX, y: s.midY)
        o.script = { t in
            var x = MouseSample(); x.p = c
            switch t {
            case ..<1.5: x.p = CGPoint(x: c.x + 300 * cos(t * 3), y: c.y + 160 * sin(t * 3))
            case ..<3: x.leftClicks = 0; if abs(t - 2.2) < 0.009 { x.leftClicks = 1 }
            case ..<4: x.scroll = 5
            case ..<5.5: if abs(t - 4.4) < 0.009 { x.volume = 0.8 }
            case ..<7: x.p = CGPoint(x: c.x + 160 * sin(t * 25), y: c.y)
            case ..<10: break
            default: return nil
            }
            return x
        }
        o.start()
        guard let i = CommandLine.arguments.firstIndex(of: "--selftest"), CommandLine.arguments.count > i + 1 else { return }
        let dir = CommandLine.arguments[i + 1]; var n = 0
        Timer.scheduledTimer(withTimeInterval: 0.31, repeats: true) { _ in n += 1; snap(o.windowNumber, "\(dir)/f\(n).png"); if o.power.showing { snap(o.power.windowNumber, "\(dir)/p\(n).png") } }
    }

    /// Films the real window for the promo while styles are picked in it: 30 pictures a second, 8 seconds.
    static func film(_ a: App, _ dir: String) {
        a.model.selected = "midnight"; a.model.sounds = false
        var todo: [(Double, () -> Void)] = [(1.55, { a.model.selected = "voltpaw" }), (2.4, { Stage.shown?.play(.run) }), (4.4, { a.model.selected = "emberfox" }), (4.95, { a.model.selected = "frostbun" }), (5.5, { a.model.selected = "bouldor" }), (6.05, { a.model.selected = "duskclaw" }), (6.6, { a.model.selected = "novahound" })]
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            typealias Fn = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
            let f = unsafeBitCast(dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImage"), to: Fn.self), id = UInt32(a.window!.windowNumber), t0 = CACurrentMediaTime(); var shots: [CGImage] = []
            Timer.scheduledTimer(withTimeInterval: 1 / 120, repeats: true) { tm in
                let t = CACurrentMediaTime() - t0
                while let n = todo.first, t >= n.0 { n.1(); todo.removeFirst() }
                while Double(shots.count) / 30 <= t, shots.count < 240 { if let i = f(.null, CGWindowListOption.optionIncludingWindow.rawValue, id, CGWindowImageOption.boundsIgnoreFraming.rawValue)?.takeRetainedValue() { shots.append(i) } else { break } }
                if shots.count >= 240 { tm.invalidate(); a.window?.orderOut(nil); DispatchQueue.concurrentPerform(iterations: shots.count) { n in autoreleasepool { try? NSBitmapImageRep(cgImage: shots[n]).representation(using: .png, properties: [.compressionFactor: 0.2])?.write(to: URL(fileURLWithPath: String(format: "%@/ui%03d.png", dir, n))) } }; NSApp.terminate(nil) }
            }
        }
    }

    /// Picture of one of this app's own windows (needs no Screen Recording permission).
    static func snap(_ id: Int, _ path: String) {
        typealias Fn = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard let f = dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImage") else { return }
        if let i = unsafeBitCast(f, to: Fn.self)(.null, CGWindowListOption.optionIncludingWindow.rawValue, UInt32(id), CGWindowImageOption.boundsIgnoreFraming.rawValue)?.takeRetainedValue() { Still.png(i, path) }
    }
}
