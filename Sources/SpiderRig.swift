import Foundation
import simd

/// An original articulated arachnid. Eight independently posed legs plus two
/// pedipalps, a separate abdomen and cephalothorax. It uses the existing
/// depth/shadow renderer rather than a bouncing emoji or four-legged cat.
enum SpiderRig {
    static func frame(_ pose: Pose, style s: Style, heading: Float, eyes: EyeMode, spinner: Float, time: Float, shadow: Float, bones: Bool, animation a: Animator?) -> RigFrame {
        var r = RigFrame()
        let act = a?.act ?? .idle, t=a?.t ?? 0, phase=a?.phase ?? 0
        let calm = a?.reducedMotion ?? false
        let ch=cos(heading),sh=sin(heading), cs:Float=0.56,cc:Float=0.8285
        let movement = act == .walk || act == .run || act == .drag
        let run = act == .run, reach:Float = run ? 14 : 8
        let strike = act == .leftPaw || act == .rightPaw || act == .bothPaws
        let hit = strike ? max(0,1-(max(0,t-0.10)/0.27)) : 0
        let stretch = act == .stretch ? sin(.pi*clamp01(t/1.3)) : 0
        let wake = act == .wake ? sin(.pi*clamp01(t/0.9)) : 0
        let crouch:Float = act == .sleep ? smooth(t/0.7) : (act == .sit ? 0.32 : 0)
        let sx=sin(pose.rollX), cx=cos(pose.rollX), sy=sin(pose.rollY), cy=cos(pose.rollY)
        let breathing:Float = calm ? 0 : sin(time*(act == .sleep ? 1.5 : 2.6))*0.6
        let bodyZ:Float = 13 - 7*crouch + wake*4 + breathing
        let lift:Float = min(20,max(-2,pose.lift*0.48))
        func world(_ p:V3)->V3 {
            let q=p-V3(0,0,12)
            let v=V3(q.x*cy+q.z*sy,q.y,-q.x*sy+q.z*cy)
            let w=V3(v.x,v.y*cx-v.z*sx,v.y*sx+v.z*cx)+V3(0,0,12+lift)
            return V3(w.x*ch-w.y*sh,w.x*sh+w.y*ch,w.z)
        }
        func project(_ p:V3)->V3 { V3(p.x+originU.x,p.y*cs+p.z*cc+originU.y,-p.y*cc+p.z*cs) }
        func flat(_ p:V3)->V2 { let v=project(world(p)); return V2(v.x,v.y) }
        func part(_ pa:V3,_ ra:Float,_ pb:V3,_ rb:Float,_ kind:Float,_ soften:Float=0) {
            let a=world(pa),b=world(pb),x=project(a),y=project(b)
            let ga=V2(originU.x+a.x+a.z*0.24,originU.y+(a.y-a.z*0.02)*cs)
            let gb=V2(originU.x+b.x+b.z*0.24,originU.y+(b.y-b.z*0.02)*cs)
            r.prims.append(Prim(a:SIMD4(x,ra),b:SIMD4(y,rb),sh:SIMD4(ga.x,ga.y,gb.x,gb.y),up:SIMD4(0,cc,cs,soften),info:SIMD4(kind,0,1,0)))
        }
        let tummy=V3(-17-4*stretch,0,bodyZ+3), thorax=V3(7,0,bodyZ)
        part(tummy-V3(5,0,0),13.5*s.chub,tummy+V3(4,0,0),14.5*s.chub,0)
        part(tummy+V3(8,0,-3),6,thorax-V3(5,0,0),6,19)
        part(thorax-V3(3,0,0),10.8*s.head,thorax+V3(3,0,0),10.6*s.head,0)
        // Dorsal chevrons, brown against ochre. Not extra legs.
        if s.pattern != .solid {
            for j in 0..<3 { let x=tummy.x-Float(j)*3+3
                for sign:Float in [-1,1] { part(V3(x,0,tummy.z+13*s.chub),1.1,V3(x-3,sign*5.5,tummy.z+11*s.chub),0.8,19) }
            }
        }
        var paw = flat(V3(33,0,1))
        for side in 0..<2 {
            let sign:Float = side == 0 ? 1 : -1
            for j in 0..<4 {
                let b=Float(j),group=(j+side)%2
                let cycle=frac(phase+(group == 0 ? 0 : 0.5))
                let swing = movement && cycle > 0.58
                let swingT = swing ? (cycle-0.58)/0.42 : 0
                let sweep:Float = movement ? (swing ? mix(-reach,reach,smooth(swingT)) : mix(reach,-reach,cycle/0.58)) : 0
                let raised = swing ? sin(.pi*swingT)*(run ? 9:5.5) : 0
                let root = V3(11-b*5.0,sign*6.5,bodyZ-1)
                let len = min(1.4,max(0.6,s.ears))
                var toe = V3(([32,19,-15,-34] as [Float])[j]+sweep,sign*([20,32,34,24] as [Float])[j]*len,1.4+raised)
                toe.x *= 1+0.25*stretch;toe.y *= 1+0.22*stretch
                if act == .drag { toe.x += j<2 ? 8 : -2; toe.z += j==0 ? 2:0; toe.y *= 0.92 }
                if crouch > 0 { toe=simd_mix(toe, V3(root.x*1.1,sign*(11+b*1.9),2), V3(repeating:crouch*0.76)) }
                if act == .loading || act == .meow || act == .purr {
                    if j==0 { toe.z += 3+4*abs(sin(time*6+Float(side)*2.5));toe.x += 2*sin(time*5) }
                }
                if act == .idle || act == .sit, !calm, j == 0, frac(time/8)>0.82 {
                    toe.z += 3*sin(.pi*clamp01((frac(time/8)-0.82)/0.18))
                }
                if act == .wake { toe.x += wake*(j<2 ? 6:-6); toe.z += wake*3 }
                if act == .fall { toe=simd_mix(toe,V3(root.x*1.3,sign*(8+b*2),bodyZ+1),V3(repeating:0.8*clamp01(t*3))) }
                if act == .roll { toe=simd_mix(toe,V3(root.x*1.2,sign*(12+b*2),bodyZ+1),V3(repeating:0.72)) }
                let active = strike && j==0 && (act == .bothPaws || (side==0 ? act == .leftPaw:act == .rightPaw))
                if active {
                    toe = simd_mix(toe,V3(35,sign*(act == .bothPaws ? 3:0),1),V3(repeating:hit))
                    // Cursor click has an independent physical dot; align a foreleg to its exact local target.
                    if let tap=a?.tapPoint, abs(pose.rollX)+abs(pose.rollY)<0.05, hit>0.83 {
                        let x=tap.x-originU.x,y=(tap.y-originU.y-1.4*cc)/cs
                        let local=V3(x*ch+y*sh,-x*sh+y*ch+(act == .bothPaws ? sign*1.3:0),1.4-lift)
                        if simd_length(V2(local.x-root.x,local.y-root.y))<68 { toe=local }
                    }
                }
                let knee = V3(mix(root.x,toe.x,0.38)+((j==0 || j==3) ? (j==0 ? 3:-3):0),sign*max(12,abs(toe.y)*0.56),bodyZ+7+raised*0.28)
                let ankle=V3(mix(knee.x,toe.x,0.76),mix(knee.y,toe.y,0.76),mix(knee.z,toe.z,0.78))
                part(root,2.8,knee,2.25,3);part(knee,2.25,ankle,1.6,19);part(ankle,1.6,toe,1.05,7)
                if active { paw=flat(toe) }
                if bones { r.bones.append([flat(root),flat(knee),flat(ankle),flat(toe)]) }
            }
        }
        // Pedipalps gesture during speaking and greeting. Eight legs remain distinct.
        for sign:Float in [-1,1] {
            let q=V3(14,sign*4.7,bodyZ-1)
            let liftPalp:Float = act == .meow ? 3*abs(sin(t*14)):0
            part(q,2.3,V3(20,sign*6,bodyZ-5+liftPalp),1.9,19)
            part(V3(20,sign*6,bodyZ-5+liftPalp),1.8,V3(22,sign*3,bodyZ-6+liftPalp),1.1,19)
            let open:Float = eyes == .closed || act == .sleep ? 0.35 : max(0.35,pose.eyeOpen)
            for j in 0..<4 {
                let x:Float = j<2 ? 14.5:12.0
                let y:Float = sign*(j%2==0 ? 4.8:8.0)
                let z=bodyZ+(j<2 ? 7.5:6.0)
                let radius:Float=(j==0 ? 2.75 : (j==1 ? 1.9:1.25))*s.eyeSize
                part(V3(x,y,z),radius*open,V3(x+0.8,y,z),radius*open,17)
                part(V3(x+0.9,y,z+0.65),radius*s.pupilSize*open,V3(x+1.2,y,z+0.65),radius*s.pupilSize*open,18)
                if open>0.5 && j<2 { part(V3(x+1.4,y-0.4,z+1),0.55,V3(x+1.4,y-0.4,z+1),0.55,11) }
            }
        }
        let hc=project(world(thorax))
        r.head=V2(hc.x,hc.y);r.earTop=flat(thorax+V3(0,0,13));r.paw=paw
        r.u.headC=SIMD4(hc,12)
        r.u.headF=SIMD4(ch,sh*cs,-sh*cc,0);r.u.headL=SIMD4(-sh,ch*cs,-ch*cc,0);r.u.headU=SIMD4(0,cc,cs,0)
        r.u.fur=NSColorCache.rgba(s.fur);r.u.fur2=NSColorCache.rgba(s.fur2);r.u.eye=NSColorCache.rgba(s.eye);r.u.pupil=NSColorCache.rgba(s.pupil)
        r.u.outline=NSColorCache.rgba(s.outline);r.u.inner=NSColorCache.rgba(s.inner);r.u.acc=NSColorCache.rgba(s.accessoryColor);r.u.line=NSColorCache.rgba(s.fur2)
        // Explicit coloration for the arachnid; no mammalian face, coat/ear/tail shader.
        r.u.p1=SIMD4(0,2.2*s.outlineWidth,eyes.rawValue,pose.eyeOpen);r.u.p2=SIMD4(0,spinner,0,1);r.u.p3=SIMD4(0.15*shadow,s.pupilSize,6,2)
        r.u.view.z=Float(r.prims.count);r.u.view.w=time
        if bones { r.bones.append([flat(tummy),flat(thorax)]) }
        return r
    }
}
