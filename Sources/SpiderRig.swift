import Foundation
import simd

/// Sculpted, expressive eight-legged fantasy pet. The visible primitives and
/// the skeleton overlay both use the same independently spring-driven joints.
enum SpiderRig {
    static func frame(_ pose:Pose, style s:Style,heading:Float,eyes:EyeMode,spinner:Float,time:Float,shadow:Float,bones:Bool,animation a:Animator?)->RigFrame {
        var r=RigFrame()
        let actor:Animator
        if let a,a.spider { actor=a }
        else {
            actor=Animator();actor.spider=true;actor.spiderLegSpan=s.ears
            actor.heading=heading;actor.play(a?.act ?? .idle);actor.gait=a?.gait ?? 1.3;actor.seek(a?.t ?? time)
        }
        let rig=actor.spiderSkeleton.pose, act=actor.act, t=actor.t
        let ch=cos(heading),sh=sin(heading),cs:Float=0.56,cc:Float=0.8285
        let tum=rig.abdomen,thor=rig.thorax
        let rolling=act == .roll || act == .fall
        let sx=sin(pose.rollX),cx=cos(pose.rollX),sy=sin(pose.rollY),cy=cos(pose.rollY)
        let lift:Float=rolling ? min(20,max(-2,pose.lift*0.48)):0
        func world(_ p:V3)->V3 {
            var w=p
            if rolling {
                let q=p-V3(0,0,14),v=V3(q.x*cy+q.z*sy,q.y,-q.x*sy+q.z*cy)
                w=V3(v.x,v.y*cx-v.z*sx,v.y*sx+v.z*cx)+V3(0,0,14+lift)
            }
            return V3(w.x*ch-w.y*sh,w.x*sh+w.y*ch,w.z)
        }
        func project(_ p:V3)->V3 { V3(p.x+originU.x,p.y*cs+p.z*cc+originU.y,-p.y*cc+p.z*cs) }
        func flat(_ p:V3)->V2 { let v=project(world(p));return V2(v.x,v.y) }
        func part(_ pa:V3,_ ra:Float,_ pb:V3,_ rb:Float,_ kind:Float,_ soften:Float=0) {
            let a=world(pa),b=world(pb),x=project(a),y=project(b)
            let ga=V2(originU.x+a.x+a.z*0.24,originU.y+(a.y-a.z*0.02)*cs)
            let gb=V2(originU.x+b.x+b.z*0.24,originU.y+(b.y-b.z*0.02)*cs)
            r.prims.append(Prim(a:SIMD4(x,ra),b:SIMD4(y,rb),sh:SIMD4(ga.x,ga.y,gb.x,gb.y),up:SIMD4(0,cc,cs,soften),info:SIMD4(kind,0,1,0)))
        }
        let stretch=actor.act == .stretch ? sin(.pi*clamp01(t/1.3)):0
        let pulse:Float=actor.reducedMotion ? 0:0.36*sin(time*2.1)
        let abR=(12.8+pulse)*s.chub, headR=14.0*s.head
        // Rounded body, compact abdomen and a plate-like soft thorax.
        part(tum-V3(4.6+stretch*2,0,0),abR*0.94,tum+V3(4,0,0),abR,20,1.5)
        part(tum+V3(7,0,-2.6),5.2,thor-V3(5,0,0),6.0,19,2)
        part(thor-V3(4,0,-0.7),headR*0.94,thor+V3(3,0,0),headR,20,1.2)
        // Two very small soft dorsal accents give the abdomen shape rather
        // than a row of raised brown bars. They deform with the abdomen.
        if s.pattern != .solid {
            for j in 0..<2 {
                let x=tum.x+3-Float(j)*6
                for sign:Float in [-1,1] { part(V3(x,sign*2.7,tum.z+abR*0.95),0.95,V3(x-3,sign*6,tum.z+abR*0.82),0.74,21,0.1) }
            }
        }
        var paw=flat(V3(33,0,1))
        let contact = actor.strike
        for i in 0..<8 {
            let j=i%4,sign:Float=i<4 ? 1:-1
            let leg=rig.legs[i],root=leg.root
            var toe=leg.toe,knee=leg.knee,ankle=leg.ankle
            let press=j==0 && (act == .bothPaws || (i<4 ? act == .leftPaw:act == .rightPaw))
            if press {
                // A fresh press owns contact rather than waiting for the soft body spring.
                if contact>0.55 {
                    toe=simd_mix(toe,V3(34,sign*(act == .bothPaws ? 3:0),1.3),V3(repeating:contact))
                    if let tap=a?.tapPoint, !rolling, contact>0.78 {
                        let x=tap.x-originU.x,y=(tap.y-originU.y-1.4*cc)/cs
                        let p=V3(x*ch+y*sh,-x*sh+y*ch+(act == .bothPaws ? sign*1.3:0),1.4)
                        if simd_length(V2(p.x-root.x,p.y-root.y))<68 { toe=p }
                    }
                    knee=V3(mix(root.x,toe.x,0.4),sign*max(11,abs(toe.y)*0.57),rig.thorax.z+6)
                    ankle=simd_mix(knee,toe,V3(repeating:0.76))
                }
                paw=flat(toe)
            }
            // Rounded segments, pale cuffs, dark tips. Each knee and ankle
            // follows its true 3D skeleton rather than stretching a sprite.
            part(root,3.15,knee,2.85,22,0.65)
            part(knee,2.85,ankle,2.12,19,0.32)
            let cuff=simd_mix(knee,ankle,V3(repeating:0.72))
            part(cuff,2.21,ankle,2.03,21,0.2)
            part(ankle,2.02,toe,1.28,22,0.22)
            if bones { r.bones.append([flat(root),flat(knee),flat(ankle),flat(toe)]) }
        }
        // The face has its own sprung yaw/pitch/roll, attached to the thorax.
        // Large primary eyes and four tiny side eyes read as a gentle jumping
        // spider, while web building is an imaginative pet behaviour.
        let yaw=rig.headAngles.x,pitch=rig.headAngles.y,roll=rig.headAngles.z
        let F=V3(cos(yaw)*cos(pitch),sin(yaw)*cos(pitch),sin(pitch))
        let left=V3(-sin(yaw),cos(yaw),0),up=simd_cross(F,left)
        let L=left*cos(roll)+up*sin(roll),U=up*cos(roll)-left*sin(roll)
        let faceCenter=thor+F*3.0
        func H(_ f:Float,_ l:Float,_ u:Float)->V3 { faceCenter+(F*f+L*l+U*u)*s.head }
        let expression=eyes == .closed ? 0.18:(eyes == .happy ? 0.70:(eyes == .dizzy ? 0.95:max(0.20,pose.eyeOpen)))
        let gaze:Float=actor.reducedMotion ? 0: max(-0.8,min(0.8,actor.bank*0.95+0.20*sin(time*1.9)))
        for sign:Float in [-1,1] {
            // A broad cream eyebrow / cheek and round fuzzy palps, not fangs.
            part(H(7.0,sign*7.9,-2.0),3.35,H(10.0,sign*7.5,-4.3),3.03,21,0.5)
            let palpMotion:Float=act == .meow ? 2.5*sin(t*15+sign): (act == .purr ? 1.5*sin(time*9+sign):0.2*sin(time*3+sign))
            part(H(11.0,sign*5.4,-5.5),3.1,H(15.3,sign*4.1,-7+palpMotion),2.5,21,0.4)
            part(H(15.3,sign*4.1,-7+palpMotion),2.4,H(17.0,sign*2.9,-6+palpMotion),1.65,22,0.2)
            for j in 0..<4 {
                let main=j==0,mid=j==1
                let radius:Float=(main ? 5.5:(mid ? 3.2:1.45))*s.eyeSize
                let f:Float=main ? 11.7:(mid ? 8.0:(j==2 ? 3.0:-1))
                let l:Float=sign*(main ? 5.1:(mid ? 11.5:(j==2 ? 12:11.5)))
                let u:Float=main ? 4.2:(mid ? 4.0:(j==2 ? 8:9))
                let center=H(f,l,u)
                // Jumping spiders do not have lids; this is a stylized expressive squint.
                if expression < 0.30 {
                    part(center-L*radius*0.75,0.75,center+L*radius*0.75,0.75,21)
                } else {
                    let er=radius*(main ? mix(0.76,1,expression):1)
                    part(center,er,center+F*0.6,er*0.94,17)
                    let pupil=center+F*(er*0.55+0.6)+L*gaze+U*(0.5*expression)
                    let pr=er*s.pupilSize
                    part(pupil,pr,pupil+F*0.45,pr*0.94,18)
                    if main || mid {
                        let gl=pupil+F*(pr*0.62)+U*(pr*0.50)-L*(pr*0.27)
                        part(gl,max(0.55,pr*0.18),gl+F*0.15,max(0.55,pr*0.16),11)
                        if main { let small=pupil+F*(pr*0.60)-U*pr*0.34+L*pr*0.36;part(small,0.57,small,0.57,11) }
                    }
                }
            }
        }
        let hc=project(world(faceCenter));r.head=V2(hc.x,hc.y);r.earTop=flat(H(0,0,17));r.paw=paw
        r.u.headC=SIMD4(hc,headR)
        r.u.headF=SIMD4(ch,sh*cs,-sh*cc,0);r.u.headL=SIMD4(-sh,ch*cs,-ch*cc,0);r.u.headU=SIMD4(0,cc,cs,0)
        r.u.fur=NSColorCache.rgba(s.fur);r.u.fur2=NSColorCache.rgba(s.fur2);r.u.eye=NSColorCache.rgba(s.eye);r.u.pupil=NSColorCache.rgba(s.pupil)
        r.u.outline=NSColorCache.rgba(s.outline);r.u.inner=NSColorCache.rgba(s.inner);r.u.acc=NSColorCache.rgba(s.accessoryColor);r.u.line=NSColorCache.rgba(s.fur2)
        r.u.p1=SIMD4(0,1.8*s.outlineWidth,eyes.rawValue,pose.eyeOpen);r.u.p2=SIMD4(0,spinner,0,1);r.u.p3=SIMD4(0.15*shadow,s.pupilSize,6,2)
        r.u.view.z=Float(r.prims.count);r.u.view.w=time
        if bones { r.bones.append([flat(tum),flat(thor),flat(faceCenter)]);r.bones.append([flat(faceCenter),flat(H(12,0,4))]) }
        return r
    }
}
