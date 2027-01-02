import AppKit
import simd

/// Optional local play. No extra overlay windows, input capture, network or
/// new permanent action; play is a short pose layer inside an idle/sit state.
enum IdleToy: String, CaseIterable, Identifiable {
    case off, surprise, yarn, mouse, feather, fish
    var id:String { rawValue }
    var label:String { L(["off":"No toy","surprise":"Surprise toy","yarn":"Yarn ball","mouse":"Wind-up mouse","feather":"Feather","fish":"Plush fish"][rawValue]!) }
    static let playable:[Self] = [.yarn,.mouse,.feather,.fish]
    static func supports(_ s:Style)->Bool { s.house == nil && s.animal != .picture && s.animal != .spider }
}
struct ToyBeat {
    let kind:IdleToy
    let seconds:Float
    /// One coherent toy trajectory, used both to render and to aim the paw.
    var spot:V3 {
        let t=seconds
        switch kind {
        case .mouse:
            let u=t.truncatingRemainder(dividingBy:4.6),catchWeight=smooth((u-2.2)/0.48)*(1-smooth((u-3.6)/0.6))
            return V3(mix(43+7*cos(u*4),32,catchWeight),mix(14*sin(u*4),0,catchWeight),5)
        case .feather:
            return V3(37+3*cos(t*2),16*sin(t*2.2),35+12*sin(t*1.6))
        case .fish:
            let u=t.truncatingRemainder(dividingBy:4.8),catchWeight=smooth((u-1.9)/0.6)*(1-smooth((u-3.9)/0.7))
            return simd_mix(V3(38,0,8),V3(20,0,25),V3(repeating:catchWeight))
        default:
            let u=frac(t/0.96),a=cos(t*2 * .pi/1.92)
            return V3(39+4*sin(t*3.2),12*a,9+9*4*u*(1-u))
        }
    }
    func apply(_ p:inout Pose) {
        let q=spot,t=seconds
        let entry=smooth(t/0.36),exit=1-smooth((t-11.2)/0.8),w=entry*exit
        guard w>0.001 else{return}
        var goal=Pose()
        goal.hip=V3(-16,0,30);goal.chest=V3(9,0,28);goal.head=V3(18,q.y*0.20,46)
        goal.headYaw=max(-0.7,min(0.7,q.y/35));goal.headPitch=max(-0.55,min(0.45,(q.z-40)/60))
        goal.headRoll=sin(t*2.3)*0.11;goal.tailUp=0.82+sin(t*2.7)*0.2;goal.tailSide=sin(t*4)*0.38
        var reach:Float=0, both=false
        switch kind {
        case .mouse:
            let u=t.truncatingRemainder(dividingBy:4.6)
            goal.chest.z=mix(17,29,smooth((u-2.2)/0.5));goal.head.z=goal.chest.z+15
            both=true;reach=smooth((u-2.0)/0.55)*(1-smooth((u-3.7)/0.5))
            goal.lift=sin(.pi*clamp01((u-2.13)/0.48))*9
        case .feather:
            reach=max(0,sin(t*6))*0.96
            goal.hip.z=22;goal.chest.z=38;goal.head.z=53
        case .fish:
            let u=t.truncatingRemainder(dividingBy:4.8)
            both=true;reach=smooth((u-1.7)/0.65)*(1-smooth((u-4.0)/0.65))
        default: reach=max(0,sin(t*2 * .pi/0.96))
        }
        let reachL:Float=both || q.y>0 ? reach:0,reachR:Float=both || q.y<=0 ? reach:0
        let target=V3(q.x-3,q.y,q.z+2)
        goal.fl=simd_mix(V3(14,8,5),target+V3(0,both ? 5:1,0),V3(repeating:reachL))
        goal.fr=simd_mix(V3(14,-8,5),target+V3(0,both ? -5:-1,0),V3(repeating:reachR))
        goal.hl=V3(-19,8,5);goal.hr=V3(-19,-8,5)
        for kp in [\Pose.hip,\Pose.chest,\Pose.head,\Pose.fl,\Pose.fr,\Pose.hl,\Pose.hr] { p[keyPath:kp]=simd_mix(p[keyPath:kp],goal[keyPath:kp],V3(repeating:w)) }
        for kp in [\Pose.headYaw,\Pose.headPitch,\Pose.headRoll,\Pose.tailUp,\Pose.tailSide,\Pose.lift] { p[keyPath:kp]=mix(p[keyPath:kp],goal[keyPath:kp],w) }
    }
    /// Original compact vector foley props: only used in the pet canvas.
    func draw(_ c:CGContext,heading:Float) {
        let q=spot,ch=cos(heading),sh=sin(heading)
        let x=q.x*ch-q.y*sh,y=q.x*sh+q.y*ch
        c.saveGState();c.translateBy(x:CGFloat(originU.x+x),y:CGFloat(originU.y+y*0.42+q.z*0.9075))
        c.setLineCap(.round);c.setLineJoin(.round)
        func ellipse(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ color:String){c.setFillColor(NSColor(hex:color).cgColor);c.fillEllipse(in:CGRect(x:x-w/2,y:y-h/2,width:w,height:h))}
        func line(_ pts:[CGPoint],_ color:String,_ width:CGFloat){guard let p=pts.first else{return};c.beginPath();c.move(to:p);for p in pts.dropFirst(){c.addLine(to:p)};c.setLineWidth(width);c.setStrokeColor(NSColor(hex:color).cgColor);c.strokePath()}
        c.setShadow(offset:CGSize(width:1,height:-2),blur:2,color:NSColor.black.withAlphaComponent(0.18).cgColor)
        switch kind {
        case .mouse:
            ellipse(0,0,20,12,"726F79");ellipse(7,1,9,9,"A9A4AD");ellipse(5,5,6,6,"C5BFC5");ellipse(10,2,2.6,2.6,"23232B")
            line([CGPoint(x:-8,y:-2),CGPoint(x:-15,y:-5),CGPoint(x:-20,y:-3)],"BB8A91",1.9)
            line([CGPoint(x:-2,y:7),CGPoint(x:-2,y:11),CGPoint(x:3,y:11)],"D1B05A",2.2)
        case .feather:
            line([CGPoint(x:-9,y:-13),.zero,CGPoint(x:8,y:12)],"795A43",1.6)
            for j in 0..<6 { let x=CGFloat(j)*2.6-6, y=x*1.3
                ellipse(x-3,y+1,9,4.4,j%2==0 ? "CB7490":"E8B47E");ellipse(x+3,y-1,8,4.2,j%2==0 ? "789A99":"DCA5B4")
            }
        case .fish:
            c.setFillColor(NSColor(hex:"5A97A5").cgColor);let tail=CGMutablePath();tail.move(to:CGPoint(x:-7,y:0));tail.addLine(to:CGPoint(x:-17,y:7));tail.addLine(to:CGPoint(x:-17,y:-7));tail.closeSubpath();c.addPath(tail);c.fillPath()
            ellipse(0,0,25,14,"7CBCC4");ellipse(7,2,2.8,2.8,"24383E")
            line([CGPoint(x:-5,y:4),CGPoint(x:-3,y:0),CGPoint(x:-5,y:-4)],"E5DDC9",1.3)
            line([CGPoint(x:0,y:4),CGPoint(x:2,y:0),CGPoint(x:0,y:-4)],"E5DDC9",1.3)
        default:
            ellipse(0,0,17,17,"C76D79")
            c.saveGState();c.addEllipse(in:CGRect(x:-8.5,y:-8.5,width:17,height:17));c.clip()
            for i in -3...3 { let j=CGFloat(i)*3
                line([CGPoint(x:j-7,y:-8),CGPoint(x:j-2,y:0),CGPoint(x:j+6,y:8)],i%2==0 ? "F3B4B7":"914954",1.2)
            };c.restoreGState()
            line([CGPoint(x:5,y:-5),CGPoint(x:10,y:-10),CGPoint(x:15,y:-8)],"C76D79",1.6)
        }
        c.restoreGState()
    }
}
struct ToyGame {
    private(set) var calm:Double=0
    private var choice:IdleToy = .off
    private var round = -1
    private var surpriseIndex=0
    private(set) var beat:ToyBeat?
    mutating func reset() { calm=0;choice = .off;round = -1;beat=nil }
    mutating func step(_ dt:Double,kind:IdleToy,allowed:Bool,interrupted:Bool) {
        guard allowed,kind != .off,!interrupted else { reset();return }
        if kind != choice { reset();choice=kind }
        calm += min(0.1,max(0,dt))
        guard calm>=12,calm<40 else { beat=nil;return }
        let elapsed=calm-12,n=Int(elapsed/20),u=elapsed-Double(n)*20
        guard u<12 else { beat=nil;return }
        if n != round || beat==nil {
            round=n
            let selected=kind == .surprise ? IdleToy.playable[surpriseIndex%IdleToy.playable.count]:kind
            if kind == .surprise { surpriseIndex=(surpriseIndex+1)%IdleToy.playable.count }
            beat=ToyBeat(kind:selected,seconds:Float(u))
        } else if let b=beat { beat=ToyBeat(kind:b.kind,seconds:Float(u)) }
    }
}
