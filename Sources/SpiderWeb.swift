import AppKit
import Foundation
import CoreGraphics

// MARK: - Deterministic, input-free world

/// Original two-dimensional orb-weaver model. Coordinates are local to a fixed
/// corner panel, in points, with y increasing down. Silk endpoints never move
/// with the spider; only an unfinished strand grows. Repositioning the panel
/// (display geometry changes) starts a deliberately new world.
struct SpiderSilk: Equatable {
    let a: CGPoint
    let b: CGPoint
    let structural: Bool
}
struct SpiderRoute {
    let target: CGPoint
    let makesSilk: Bool
    let structural: Bool
    let pause: CGFloat
}
struct SpiderFoot {
    var point: CGPoint
    var origin: CGPoint
    var target: CGPoint
    var phase: CGFloat
    var swinging = false
    var lift: CGFloat = 0
}

struct SpiderWorld {
    static let maxEdges = 180
    static let targetBuildTime: CGFloat = 13.0
    static let lifetime: CGFloat = 180
    let size: CGSize
    private(set) var hub: CGPoint
    private(set) var anchors: [CGPoint]
    private(set) var silk: [SpiderSilk] = []
    private(set) var position: CGPoint
    private(set) var heading: CGFloat = .pi
    private(set) var age: CGFloat = 0
    private(set) var feet: [SpiderFoot] = []
    private(set) var walking = false
    private(set) var completedAt: CGFloat?
    private(set) var constructionSpeed: CGFloat = 180
    private var route: [SpiderRoute] = []
    private var routeIndex = 0
    private var origin: CGPoint
    private var wait: CGFloat = 0
    private var gait: CGFloat = 0
    private var completeIdle: CGFloat = 0
    private var previousPosition: CGPoint
    private var cycle = 0

    init(size: CGSize, cycle: Int = 0) {
        self.size = size
        self.cycle = cycle
        let w=size.width,h=size.height
        let inset:CGFloat = min(15, min(w,h)*0.09)
        // A compact triangle fixed to two perpendicular desktop boundaries.
        // Fourteen angularly distributed spokes intersect its perimeter;
        // the third side is a suspension strand, not an imaginary wall.
        let left = CGPoint(x:w*0.27,y:inset)
        let corner = CGPoint(x:w-inset,y:inset)
        let bottom = CGPoint(x:w-inset,y:h*0.74)
        hub=CGPoint(x:w*0.72,y:h*0.27)
        anchors=[]
        let triangle=[left,corner,bottom]
        for i in 0..<14 {
            let theta = -CGFloat.pi/2 + 2*CGFloat.pi*CGFloat(i)/14
            let ray=CGPoint(x:cos(theta),y:sin(theta))
            var best=CGFloat.infinity
            for j in triangle.indices {
                let a=triangle[j],b=triangle[(j+1)%3],d=b-a
                let den=ray.x*d.y-ray.y*d.x
                if abs(den)<0.0001 { continue }
                let v=a-hub
                let t=(v.x*d.y-v.y*d.x)/den, u=(v.x*ray.y-v.y*ray.x)/den
                if t>0 && u>=0 && u<=1 { best=min(best,t) }
            }
            if best.isFinite { anchors.append(hub+ray*best) }
        }
        // Begin from one real wall anchor; other wall pins appear when
        // the spider reaches their attachment nodes, avoiding dangling
        // pre-painted wires across an otherwise empty desktop.
        silk.append(SpiderSilk(a:CGPoint(x:anchors[0].x,y:1),b:anchors[0],structural:true))
        position=anchors[0];origin=position;previousPosition=position
        route=makeRoute()
        var prev=position, length:CGFloat=0, delays:CGFloat=0
        for edge in route {
            length += distance(prev,edge.target) / (edge.makesSilk ? 1 : 1.17)
            delays += edge.pause
            prev=edge.target
        }
        // Length-normalised animation means each screen-sized world reaches
        // the same ~13 s build target, without teleports or concurrent silk.
        constructionSpeed=length / max(1,Self.targetBuildTime-delays)
        feet = (0..<8).map { i in
            let p = footRest(i, at: position, angle: heading)
            return SpiderFoot(point:p, origin:p, target:p, phase:CGFloat((i + i/4) % 2) * 0.5)
        }
    }
    /// Every strand is physically traced by the spinner. A radial stitch
    /// alternates via the next perimeter point rather than unnecessarily
    /// backtracking all spokes. Capture silk then runs in a tight continuous
    /// spiral. Each segment is permanently fixed to its completed endpoints.
    private func makeRoute() -> [SpiderRoute] {
        var r:[SpiderRoute]=[]
        func move(_ p:CGPoint,_ silk:Bool,_ structural:Bool=false,_ pause:CGFloat=0.008) {
            r.append(SpiderRoute(target:p,makesSilk:silk,structural:structural,pause:pause))
        }
        move(hub,true,true)
        for i in 1..<anchors.count {
            if i%2 == 1 { move(anchors[i],true,true) }
            else { move(anchors[i],true,true);move(hub,true,true) }
        }
        // Finish the final spoke and outer rim (segments already traversed
        // during radial stitches are reused, never deposited redundantly).
        if anchors.count%2==0 { move(hub,true,true) }
        move(anchors[0],false)
        for i in 1..<anchors.count { move(anchors[i],i%2==1,true) }
        move(anchors[0],true,true)
        // Eight irregular, progressively tighter rings. Slightly bowed
        // capture silk is drawn as a shallow fixed catenary-esque curve.
        // The spiral climbs ring-to-ring from the previous endpoint.
        for (ringIndex,scale) in [CGFloat(0.87),0.75,0.63,0.52,0.41,0.31,0.22,0.14].enumerated() {
            let ring=anchors.enumerated().map { i,p -> CGPoint in
                let d = scale + 0.011*sin(CGFloat(i)*1.7+CGFloat(ringIndex)*1.13)
                return mix(hub,p,d)
            }
            move(ring[0],true,false,0.008)
            for i in 1..<ring.count { move(ring[i],true,false,0.003) }
            move(ring[0],true,false,0.003)
        }
        move(hub,false,false,0)
        return r
    }

    var activeSilk: SpiderSilk? {
        guard routeIndex < route.count, route[routeIndex].makesSilk,
              distance(origin,position) > 0.8 else { return nil }
        return SpiderSilk(a: origin,b:position,structural:route[routeIndex].structural)
    }
    var opacity: CGFloat { min(1,max(0,(Self.lifetime-age)/8)) }
    var completed: Bool { completedAt != nil }
    var bodyRadius: CGFloat { min(0.86, min(size.width,size.height)/180) }

    mutating func step(_ raw:CGFloat) {
        // Draw at ordinary display cadence, integrate short physical steps
        // so high-speed weaving cannot skip landings or strand endpoints.
        var remaining=min(0.10,max(0,raw))
        while remaining>0.00001 {
            let dt=min(remaining,1.0/120)
            integrate(dt);remaining-=dt
        }
    }
    private mutating func integrate(_ dt:CGFloat) {
        age+=dt
        if age>=Self.lifetime { self=SpiderWorld(size:size,cycle:cycle+1);return }
        previousPosition=position
        if wait>0 { wait=max(0,wait-dt) }
        else if routeIndex<route.count {
            let edge=route[routeIndex],delta=edge.target-position
            let remain=hypot(delta.x,delta.y)
            if remain<0.01 { arrive(edge) }
            else {
                let rate:CGFloat = completed ? 29 : constructionSpeed*(edge.makesSilk ? 1:1.17)
                let speed=rate*(0.985+0.015*sin(gait*2*CGFloat.pi))
                let amount=min(remain,dt*speed)
                position=position+delta*(amount/remain)
                let desired=atan2(delta.y,delta.x)
                let turn=atan2(sin(desired-heading),cos(desired-heading))
                heading+=turn*min(1,dt*(completed ? 12:36))
                if remain<=amount+0.0001 { arrive(edge) }
            }
        } else {
            if completedAt == nil { completedAt=age }
            completeIdle+=dt
            if completeIdle>3.5 {
                let i=(cycle*3+Int(age*0.27))%anchors.count
                route=[
                    SpiderRoute(target:mix(hub,anchors[i],0.55),makesSilk:false,structural:false,pause:0.38),
                    SpiderRoute(target:hub,makesSilk:false,structural:false,pause:0.20)
                ]
                routeIndex=0;origin=position;completeIdle=0
            }
        }
        let velocity=(position-previousPosition)*(1/dt)
        let speed=hypot(velocity.x,velocity.y)
        walking=speed>0.1
        gait+=dt*min(10.5,max(walking ? 1.4:0,speed/20))
        updateFeet(dt,velocity:velocity)
    }

    private mutating func arrive(_ edge: SpiderRoute) {
        position = edge.target
        if edge.makesSilk && distance(origin,position) > 0.9 && silk.count < Self.maxEdges {
            let segment = SpiderSilk(a:origin,b:position,structural:edge.structural)
            if !silk.contains(where:{ ($0.a == segment.a && $0.b == segment.b) || ($0.a == segment.b && $0.b == segment.a) }) {
                silk.append(segment)
            }
        }
        let inset=min(15,min(size.width,size.height)*0.09)
        if let p=anchors.first(where:{ distance($0,position)<0.001 }) {
            let wall:CGPoint?
            if abs(p.y-inset)<0.05 { wall=CGPoint(x:p.x,y:1) }
            else if abs(p.x-(size.width-inset))<0.05 { wall=CGPoint(x:size.width-1,y:p.y) }
            else { wall=nil }
            if let wall,silk.count<Self.maxEdges {
                let pin=SpiderSilk(a:wall,b:p,structural:true)
                if !silk.contains(pin) { silk.append(pin) }
            }
        }
        origin = position
        routeIndex += 1
        wait = edge.pause
    }

    private mutating func updateFeet(_ dt: CGFloat, velocity: CGPoint) {
        // Four diagonally opposed legs in group A, four in B.
        // In stance, the contact point stays EXACTLY fixed in world space.
        // During swing, interpolate between the old point and predicted new
        // contact; a sine arch raises the knee. Never translate planted toes
        // with the body. At slow/idle, finish an existing swing then hold.
        let cadence = min(10.5,max(1.4,hypot(velocity.x,velocity.y)/20))
        for i in feet.indices {
            var foot = feet[i]
            if walking {
                let old = foot.phase
                foot.phase = (foot.phase + dt*cadence).truncatingRemainder(dividingBy:1)
                let swingStart: CGFloat = 0.56
                let stretched = distance(foot.point,position) > 23*bodyRadius
                if !foot.swinging && ((old < swingStart && foot.phase >= swingStart) || stretched) {
                    foot.swinging=true;foot.origin=foot.point
                    if stretched { foot.phase=swingStart }
                    let lead=min(0.12,0.38/cadence)
                    foot.target=footRest(i,at:position+velocity*lead,angle:heading)
                }
                if foot.swinging {
                    if foot.phase < swingStart {
                        foot.point = foot.target; foot.swinging=false; foot.lift=0
                    } else {
                        let u = min(1,max(0,(foot.phase-swingStart)/(1-swingStart)))
                        // A swing can react to a sharp change of travel,
                        // while the earlier ground contact was immutable.
                        if distance(foot.target,position)>25*bodyRadius {
                            let newTarget=footRest(i,at:position+velocity*min(0.12,0.22/cadence),angle:heading)
                            foot.target=mix(foot.target,newTarget,0.45)
                        }
                        foot.point=mix(foot.origin,foot.target,u*u*(3-2*u))
                        foot.lift=sin(u*CGFloat.pi)*2.8*bodyRadius
                    }
                }
            } else if foot.swinging {
                foot.phase += dt*cadence
                let u = min(1,max(0,(foot.phase-0.56)/0.44))
                foot.point = mix(foot.origin,foot.target,u*u*(3-2*u))
                foot.lift = sin(u*CGFloat.pi)*2.8*bodyRadius
                if u >= 1 { foot.swinging=false;foot.phase=0;foot.lift=0 }
            }
            // No movement for a stance phase, even around a turn. A leg
            // whose reach is strained will recover on its next swing.
            feet[i] = foot
        }
    }

    private func footRest(_ index: Int, at p: CGPoint, angle: CGFloat) -> CGPoint {
        let j = index % 4
        let side: CGFloat = index >= 4 ? -1 : 1
        let base = [CGFloat(12.5),5.0,-4.0,-11.5][j]
        let lateral = [CGFloat(10.8),15.6,15.6,11.9][j] * side
        let s = bodyRadius
        let x = p.x + (cos(angle)*base - sin(angle)*lateral)*s
        let y = p.y + (sin(angle)*base + cos(angle)*lateral)*s
        return CGPoint(x:min(size.width-1,max(1,x)),y:min(size.height-1,max(1,y)))
    }

    func jointRoots(_ index: Int) -> (CGPoint, CGPoint) {
        let j=index%4, side:CGFloat=index>=4 ? -1:1
        let root = local(CGPoint(x:[CGFloat(4.4),2,-0.6,-2.4][j],y:side*3.4))
        // Two bend joints: the first elbow rotates with thorax; the second
        // is calculated in world space from the planted toe.
        let knee = local(CGPoint(x:[CGFloat(8),3.5,-3,-8][j],y:side*8.2))
        return (root,knee)
    }

    func local(_ v: CGPoint) -> CGPoint {
        let s=bodyRadius
        return CGPoint(x:position.x+s*(cos(heading)*v.x-sin(heading)*v.y),
                       y:position.y+s*(sin(heading)*v.x+cos(heading)*v.y))
    }
}

// Scoped math (do not introduce overloads into existing cat code).
private func +(a: CGPoint,b: CGPoint) -> CGPoint { CGPoint(x:a.x+b.x,y:a.y+b.y) }
private func -(a: CGPoint,b: CGPoint) -> CGPoint { CGPoint(x:a.x-b.x,y:a.y-b.y) }
private func *(p: CGPoint,s: CGFloat) -> CGPoint { CGPoint(x:p.x*s,y:p.y*s) }
private func mix(_ a: CGPoint,_ b: CGPoint,_ t: CGFloat) -> CGPoint { a+(b-a)*t }
private func distance(_ a: CGPoint,_ b: CGPoint) -> CGFloat { hypot(a.x-b.x,a.y-b.y) }

// MARK: - Compact, vector-drawn original artwork

enum SpiderWebDrawing {
    static func draw(_ world: SpiderWorld, in c: CGContext, silkOnly:Bool = false) {
        c.saveGState()
        c.setAlpha(world.opacity)
        c.setLineCap(.round); c.setLineJoin(.round)
        // Paired ink and soft light strands read over both white and dark
        // desktops, with genuinely fixed graph endpoints.
        strokeSilks(world.silk,c)
        if !silkOnly, let s=world.activeSilk { thread(s,c,active:true) }
        if silkOnly { c.restoreGState(); return }
        let s=world.bodyRadius
        let heading=world.heading
        // Legs are above the silk, below the body. Eight feet, each with
        // genuinely pinned stance and articulated joints.
        for i in 0..<8 {
            let f=world.feet[i]
            let (root,knee)=world.jointRoots(i)
            let elbow=CGPoint(x:knee.x+0.2*(f.point.x-knee.x) - f.lift*sin(heading),
                              y:knee.y+0.2*(f.point.y-knee.y)+f.lift*cos(heading))
            let ankle=mix(elbow,f.point,0.64)
            c.beginPath();c.move(to:root);c.addLine(to:elbow);c.addLine(to:ankle);c.addLine(to:f.point)
            c.setStrokeColor(CGColor(red:0.085,green:0.105,blue:0.14,alpha:0.97))
            c.setLineWidth(1.35*s);c.strokePath()
            c.beginPath();c.move(to:root);c.addLine(to:elbow);c.addLine(to:ankle)
            c.setStrokeColor(CGColor(red:0.55,green:0.57,blue:0.61,alpha:0.76))
            c.setLineWidth(0.55*s);c.strokePath()
            if !f.swinging {
                c.setFillColor(CGColor(red:0.12,green:0.14,blue:0.18,alpha:0.96))
                c.fillEllipse(in:CGRect(x:f.point.x-0.48*s,y:f.point.y-0.48*s,width:0.96*s,height:0.96*s))
            }
        }
        c.saveGState();c.translateBy(x:world.position.x,y:world.position.y);c.rotate(by:heading);c.scaleBy(x:s,y:s)
        // Abdomen, cephalothorax, pedipalps, small fangs/eyes. Textured
        // brown ochre and warm highlights, not a black emoji silhouette.
        c.setShadow(offset:CGSize(width:0.5,height:1.0),blur:1.6,color:CGColor(gray:0,alpha:0.42))
        let abdomen=CGRect(x:-10.3,y:-4.8,width:12.4,height:9.6)
        c.setFillColor(CGColor(red:0.09,green:0.11,blue:0.15,alpha:1));c.fillEllipse(in:abdomen)
        c.setShadow(offset:.zero,blur:0,color:nil)
        c.saveGState();c.addEllipse(in:abdomen);c.clip()
        let colors=[CGColor(red:0.36,green:0.40,blue:0.46,alpha:1),CGColor(red:0.075,green:0.09,blue:0.13,alpha:1)]
        if let grad=CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB),colors:colors as CFArray,locations:[0,1]) {
            c.drawRadialGradient(grad,startCenter:CGPoint(x:-5,y:-2.6),startRadius:0,endCenter:CGPoint(x:-4,y:0),endRadius:7.7,options:[.drawsAfterEndLocation])
        }
        // Muted dorsal chevrons and sparse fine setae, with low contrast.
        for i in 0..<3 {
            let x = -7.5 + CGFloat(i)*2.7
            c.beginPath();c.move(to:CGPoint(x:x-1.1,y:-2.6));c.addQuadCurve(to:CGPoint(x:x+0.75,y:0),control:CGPoint(x:x+0.4,y:-1.8));c.addQuadCurve(to:CGPoint(x:x-1.1,y:2.6),control:CGPoint(x:x+0.4,y:1.8))
            c.setLineWidth(0.65);c.setStrokeColor(CGColor(red:0.69,green:0.66,blue:0.57,alpha:0.58));c.strokePath()
        }
        c.restoreGState()
        c.setFillColor(CGColor(red:0.12,green:0.15,blue:0.20,alpha:1));c.fillEllipse(in:CGRect(x:-1.7,y:-3.8,width:8.1,height:7.6))
        c.setFillColor(CGColor(red:0.34,green:0.38,blue:0.45,alpha:0.80));c.fillEllipse(in:CGRect(x:0.0,y:-2.9,width:4.3,height:2.4))
        for side in [CGFloat(-1),1] {
            c.setStrokeColor(CGColor(red:0.71,green:0.66,blue:0.58,alpha:1))
            c.setLineWidth(0.8);c.beginPath();c.move(to:CGPoint(x:4.7,y:side*1.4));c.addQuadCurve(to:CGPoint(x:8.2,y:side*2.6),control:CGPoint(x:7.6,y:side*4.1));c.strokePath()
            c.setFillColor(CGColor(red:0.94,green:0.76,blue:0.39,alpha:1))
            c.fillEllipse(in:CGRect(x:3.75,y:side*1.65-0.9,width:1.8,height:1.8))
            c.setFillColor(CGColor(red:0.025,green:0.04,blue:0.075,alpha:1))
            c.fillEllipse(in:CGRect(x:4.0,y:side*1.65-0.70,width:1.40,height:1.40))
            c.setFillColor(CGColor(gray:0.91,alpha:0.81));c.fillEllipse(in:CGRect(x:4.20,y:side*1.4-0.40,width:0.32,height:0.32))
        }
        c.restoreGState()
        c.restoreGState()
    }

    /// Batch paths by material. Four silk draw calls per frame rather than
    /// 2*N, bounded at 180 segments, with a finer capture strand than radial.
    private static func addPath(_ s:SpiderSilk,_ c:CGContext) {
        c.move(to:s.a)
        if s.structural { c.addLine(to:s.b) }
        else {
            let m=mix(s.a,s.b,0.5),d=s.b-s.a,l=hypot(d.x,d.y)
            // A subtle sag fixed by endpoint geometry. No animated movement
            // of completed threads; tiny curves reduce polygonal rigidity.
            let sag=min(0.8,l*0.035)
            c.addQuadCurve(to:s.b,control:CGPoint(x:m.x,y:m.y+sag))
        }
    }
    private static func strokeSilks(_ strands:[SpiderSilk],_ c:CGContext) {
        for structural in [true,false] {
            for shadow in [true,false] {
                c.beginPath()
                for strand in strands where strand.structural==structural { addPath(strand,c) }
                if shadow {
                    c.setStrokeColor(CGColor(gray:0.12,alpha:structural ? 0.23:0.13))
                    c.setLineWidth(structural ? 0.77:0.49)
                } else {
                    c.setStrokeColor(CGColor(red:0.93,green:0.95,blue:0.98,alpha:structural ? 0.69:0.48))
                    c.setLineWidth(structural ? 0.46:0.28)
                }
                c.strokePath()
            }
        }
    }
    private static func thread(_ s:SpiderSilk,_ c:CGContext,active:Bool=false) {
        c.beginPath();addPath(s,c);c.setLineWidth(s.structural ? 0.54:0.36)
        c.setStrokeColor(CGColor(red:0.95,green:0.97,blue:1,alpha:active ? 0.87:0.55));c.strokePath()
    }

}

// MARK: - Opt-in companion independent from cursor

private final class SpiderWebView: NSView {
    var world: SpiderWorld
    var silkOnly = false
    init(size: CGSize) {
        world=SpiderWorld(size:size)
        super.init(frame:CGRect(origin:.zero,size:size))
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func draw(_ dirtyRect: NSRect) {
        guard let c=NSGraphicsContext.current?.cgContext else { return }
        SpiderWebDrawing.draw(world,in:c,silkOnly:silkOnly)
    }
}
private final class SpiderPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Explicit lifecycle only. No CGEvent, accessibility permissions, key
/// monitoring, mouseLocation, NSCursor or SystemPointer calls.
final class SpiderWebCompanion {
    private var timer: Timer?
    private var expiry: Timer?
    private(set) var lingering = false
    private var panel: SpiderPanel?
    private var content: SpiderWebView?
    private var screenID: NSNumber?
    private var screenObserver: NSObjectProtocol?
    private var workspaceObservers: [NSObjectProtocol] = []
    private var lockObservers: [NSObjectProtocol] = []
    private var locked = false
    private var sleeping = false
    private var sessionInactive = false
    /// Honor macOS Reduce Motion without continuously ticking an invisible
    /// or static panel. Optional override is explicit and defaults to respect.
    var followsSystemReducedMotion = true { didSet { refreshMotionPreference() } }
    private var last: TimeInterval = 0
    private(set) var isVisible = false
    var isAnimating: Bool { timer?.isValid == true }

    deinit {
        timer?.invalidate(); expiry?.invalidate()
        if let o=screenObserver { NotificationCenter.default.removeObserver(o) }
        for o in workspaceObservers { NSWorkspace.shared.notificationCenter.removeObserver(o) }
        for o in lockObservers { DistributedNotificationCenter.default().removeObserver(o) }
        panel?.orderOut(nil)
    }
    private var suspended: Bool { sleeping || sessionInactive || locked }
    var isSuspended: Bool { suspended }
    private var reducedMotion: Bool {
        followsSystemReducedMotion && NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    func show() {
        if lingering { hide() }
        guard !isVisible else { return }
        guard let screen=preferredScreen() else { return }
        place(on:screen)
        guard panel != nil else { return }
        isVisible=true
        panel?.orderFrontRegardless()
        if lingering { timer?.invalidate();timer=nil;return }
        if reducedMotion { content?.world = Self.staticWorld(size:frameSize);content?.needsDisplay=true }
        refreshMotionPreference()
        let nc=NSWorkspace.shared.notificationCenter
        workspaceObservers = [
            nc.addObserver(forName:NSWorkspace.screensDidSleepNotification,object:nil,queue:.main) { [weak self] _ in self?.sleeping=true;self?.refreshMotionPreference() },
            nc.addObserver(forName:NSWorkspace.screensDidWakeNotification,object:nil,queue:.main) { [weak self] _ in self?.sleeping=false;self?.refreshMotionPreference() },
            nc.addObserver(forName:NSWorkspace.sessionDidResignActiveNotification,object:nil,queue:.main) { [weak self] _ in self?.sessionInactive=true;self?.refreshMotionPreference() },
            nc.addObserver(forName:NSWorkspace.sessionDidBecomeActiveNotification,object:nil,queue:.main) { [weak self] _ in self?.sessionInactive=false;self?.refreshMotionPreference() },
            nc.addObserver(forName:NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,object:nil,queue:.main) { [weak self] _ in self?.refreshMotionPreference() }
        ]
        // Best effort screen-lock notifications supplement the documented
        // workspace session and display sleep notifications. Only notification
        // names are observed, without reading event data or input.
        let distributed=DistributedNotificationCenter.default()
        lockObservers = [
            distributed.addObserver(forName:Notification.Name("com.apple.screenIsLocked"),object:nil,queue:.main) { [weak self] _ in self?.locked=true;self?.refreshMotionPreference() },
            distributed.addObserver(forName:Notification.Name("com.apple.screenIsUnlocked"),object:nil,queue:.main) { [weak self] _ in self?.locked=false;self?.refreshMotionPreference() }
        ]
        // Screen removal/visible frame changes: old coordinates do not
        // migrate, clip or stretch. Rebuild a new safe corner world.
        screenObserver=NotificationCenter.default.addObserver(forName:NSApplication.didChangeScreenParametersNotification,object:nil,queue:.main) { [weak self] _ in
            guard let self, self.isVisible else { return }
            if self.lingering { self.hide();return }
            self.place(on:self.preferredScreen());self.refreshMotionPreference()
        }
    }
    /// Leave finished silk anchored, without a second spider or animation timer.
    func leaveSilk(seconds:TimeInterval = 20) {
        guard isVisible, let content else { return }
        timer?.invalidate();timer=nil
        lingering=true;content.silkOnly=true;content.needsDisplay=true
        expiry?.invalidate()
        let e=Timer(timeInterval:max(0.1,seconds),repeats:false) { [weak self] _ in self?.hide() }
        expiry=e;RunLoop.main.add(e,forMode:.common)
    }
    func hide() {
        expiry?.invalidate();expiry=nil;lingering=false
        timer?.invalidate();timer=nil
        if let o=screenObserver { NotificationCenter.default.removeObserver(o) };screenObserver=nil
        for o in workspaceObservers { NSWorkspace.shared.notificationCenter.removeObserver(o) }
        workspaceObservers.removeAll()
        for o in lockObservers { DistributedNotificationCenter.default().removeObserver(o) }
        lockObservers.removeAll();sleeping=false;sessionInactive=false;locked=false
        panel?.orderOut(nil);panel=nil;content=nil;last=0;isVisible=false
    }
    func toggle() { isVisible ? hide():show() }
    func clear() {
        guard let content else { return }
        content.world=SpiderWorld(size:content.bounds.size)
        content.needsDisplay=true
    }
    func place(on screen: NSScreen? = nil) {
        guard let screen=screen ?? preferredScreen() else { if isVisible { hide() };return }
        let frame=Self.safeFrame(in:screen.visibleFrame)
        guard frame.width>=80 && frame.height>=80 else { if isVisible { hide() };return }
        screenID=screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        if let panel, panel.frame == frame { return }
        panel?.orderOut(nil)
        let win=SpiderPanel(contentRect:frame,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        win.isOpaque=false;win.backgroundColor = .clear;win.hasShadow=false;win.ignoresMouseEvents=true
        win.hidesOnDeactivate=false;win.isReleasedWhenClosed=false;win.isMovable=false
        // Below the existing animal cursor window, and not above system menus.
        win.level = .floating
        win.animationBehavior = .none
        win.collectionBehavior=[.canJoinAllSpaces,.stationary,.fullScreenAuxiliary,.ignoresCycle]
        let v=SpiderWebView(size:frame.size);win.contentView=v;win.setFrame(frame,display:false)
        panel=win;content=v
        if isVisible && !suspended { win.orderFrontRegardless() }
    }
    private func preferredScreen() -> NSScreen? {
        if let sid=screenID,let s=NSScreen.screens.first(where:{ ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)==sid }) { return s }
        return NSScreen.main ?? NSScreen.screens.first
    }
    static func safeFrame(in visible: CGRect) -> CGRect {
        // No menu-bar, notch, Dock, or display-boundary intersection.
        let w=max(0,min(220,visible.width-12)),h=max(0,min(220,visible.height-12))
        return CGRect(x:visible.maxX-w-4,y:visible.maxY-h-4,width:w,height:h)
    }
    private var frameSize: CGSize { content?.bounds.size ?? CGSize(width:220,height:220) }
    func refreshMotionPreference() {
        guard isVisible else { return }
        if suspended {
            timer?.invalidate();timer=nil;panel?.orderOut(nil);return
        }
        panel?.orderFrontRegardless()
        if lingering { timer?.invalidate();timer=nil;return }
        if reducedMotion {
            timer?.invalidate();timer=nil
            // Keep existing arrangement static when system preference changes.
            content?.needsDisplay=true
        } else if timer == nil {
            startTimer()
        }
    }
    private static func staticWorld(size:CGSize) -> SpiderWorld {
        var world=SpiderWorld(size:size)
        for _ in 0..<(30*16) { world.step(1/30) }
        return world
    }
    private func startTimer() {
        timer?.invalidate()
        last=ProcessInfo.processInfo.systemUptime
        let t=Timer(timeInterval:1/30,repeats:true) { [weak self] _ in
            guard let self,self.isVisible,let v=self.content else { return }
            let now=ProcessInfo.processInfo.systemUptime
            v.world.step(CGFloat(now-self.last));self.last=now
            v.needsDisplay=true
        }
        t.tolerance=0.004
        timer=t;RunLoop.main.add(t,forMode:.common)
    }

    /// Offscreen test artwork, no windows, screenshots, or interactive input.
    /// Gallery image generated by the same renderer, with transparent
    /// background. No actual desktop content or screen capture.
    private static let galleryImage: NSImage? = {
        guard let g = previewCG(darkBackground:false) else { return nil }
        return NSImage(cgImage:g,size:NSSize(width:220,height:220))
    }()
    static func previewImage() -> NSImage? { galleryImage }
    private static func previewCG(darkBackground:Bool, seconds:CGFloat=16) -> CGImage? {
        let w=220,h=220
        var world=SpiderWorld(size:CGSize(width:w,height:h))
        for _ in 0..<Int(seconds*30) { world.step(1/30) }
        guard let c=CGContext(data:nil,width:w*2,height:h*2,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        if darkBackground {
            c.setFillColor(CGColor(red:0.15,green:0.17,blue:0.19,alpha:1));c.fill(CGRect(x:0,y:0,width:w*2,height:h*2))
        }
        c.translateBy(x:0,y:CGFloat(h*2));c.scaleBy(x:2,y:-2)
        SpiderWebDrawing.draw(world,in:c)
        return c.makeImage()
    }
    static func previewPNG(at path: String, seconds:CGFloat=16) -> Bool {
        guard let image=previewCG(darkBackground:true,seconds:seconds),let data=NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]) else { return false }
        do {try data.write(to:URL(fileURLWithPath:path),options:.atomic);return true} catch {return false}
    }

    /// Pure deterministic no-window regression. Test fixed graph contacts,
    /// growing bounded graph, foot stance invariance, expiration and screens.
    static func logicSelfTest() -> Bool {
        var world=SpiderWorld(size:CGSize(width:220,height:220))
        let old=world.silk
        var former=world
        var stanceCount=0, swingCount=0, silkGrew=false
        for _ in 0..<(120*145) {
            world.step(1/120)
            if world.silk.count > old.count { silkGrew=true }
            guard world.silk.starts(with: old), world.silk.starts(with:former.silk),world.silk.count<=SpiderWorld.maxEdges,
                  world.feet.count==8,world.position.x.isFinite,world.position.y.isFinite,
                  world.position.x>=0,world.position.x<=220,world.position.y>=0,world.position.y<=220 else { return false }
            for i in 0..<8 {
                let a=former.feet[i],b=world.feet[i]
                if !a.swinging && !b.swinging {
                    stanceCount += 1
                    if a.point != b.point { return false }
                }
                if b.swinging { swingCount += 1 }
                if !(0...220).contains(b.point.x) || !(0...220).contains(b.point.y) { return false }
            }
            former=world
        }
        guard silkGrew,world.silk.count>=145,world.completedAt != nil,world.completedAt!>=10,world.completedAt!<=15,stanceCount>500,swingCount>500 else { return false }
        for _ in 0..<(120*36) { world.step(1/120) }
        guard world.age<2,world.silk.count<=10 else { return false }
        for f in [CGRect(x:-1920,y:120,width:1920,height:1040),CGRect(x:0,y:0,width:1440,height:800),CGRect(x:1440,y:-250,width:1024,height:700),CGRect(x:0,y:0,width:120,height:132)] {
            let r=safeFrame(in:f)
            guard f.contains(r),r.width<=220,r.height<=220 else { return false }
        }
        return true
    }
}

/// Explicit finite state for a selected spider's temporary weaving turn.
/// Ordinary input ends the turn; a stationary cursor never silently changes
/// the chosen animal. The permanent corner mode is not subject to this rule.
struct SpiderPetTurn {
    static let idleThreshold:Double = 50
    let origin:CGPoint
    let started:Double
    let buttons:UInt64
    static func wantsWeave(idle:Double,held:Bool)->Bool { idle >= idleThreshold && !held }
    func shouldReturn(pointer:CGPoint,now:Double,buttons:UInt64)->Bool {
        guard now-started>=0.8 else { return false }
        return buttons != self.buttons || hypot(pointer.x-origin.x,pointer.y-origin.y)>5
    }
}
