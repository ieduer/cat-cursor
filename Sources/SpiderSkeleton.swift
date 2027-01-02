import Foundation
import simd

/// Local 3D skeleton, independent from the renderer. Thorax/abdomen have
/// different response rates; each of the eight legs has four connected
/// joints and its own velocity. A planted live toe is kept in screen-space
/// through body translation and turning until swing/replant is necessary.
struct SpiderLeg {
    var root=V3(), knee=V3(), ankle=V3(), toe=V3()
    var points:[V3] { [root,knee,ankle,toe] }
}
struct SpiderSkeletonPose {
    var thorax=V3(6,0,17), abdomen=V3(-16,0,18), headAngles=V3()
    var legs=Array(repeating:SpiderLeg(),count:8)
}
final class SpiderSkeleton {
    private(set) var pose=SpiderSkeletonPose()
    private var velocity=SpiderSkeletonPose(thorax:.zero,abdomen:.zero,headAngles:.zero)
    private var ready=false
    private var priorHeading:Float?
    private var travel=V2()
    private var hasTravel=false
    private var planted=Array(repeating:false,count:8)
    private(set) var gaitWeight:Float=0
    private(set) var stanceLocks=0
    private(set) var lockedLegs:[Int]=[]
    func reset() { ready=false;priorHeading=nil;hasTravel=false;gaitWeight=0;stanceLocks=0;lockedLegs=[] }
    func moved(_ delta:V2,heading:Float) {
        travel=delta
        if priorHeading == nil { priorHeading=heading }
        hasTravel=true
    }
    static func moving(_ a:Act)->Bool { a == .walk || a == .run || a == .drag }
    private static func legPhase(_ a:Animator,_ i:Int)->Float { frac(a.phase+Float((i%4+i/4)%2)*0.5+Float(i%4)*0.065) }
    private func target(_ a:Animator)->SpiderSkeletonPose {
        let act=a.act,t=a.t,phase=a.phase,time=a.time, calm=a.reducedMotion
        let walking=Self.moving(act), run=act == .run
        let bend=clamp01(a.pose.tuck), sit:Float=act == .sleep ? smooth(t/0.8) : (act == .sit ? 0.40 : 0)
        let stretch:Float=act == .stretch ? sin(.pi*clamp01(t/1.3)) : 0
        let wake:Float=act == .wake ? sin(.pi*clamp01(t/0.9)) : 0
        let breath:Float=calm ? 0:sin(time*(act == .sleep ? 1.45:2.8))*0.85
        let bob=sin(phase*4 * .pi)*1.9*gaitWeight*(run ? 1.5:0.7)
        let bank=a.bank,lag=a.followThrough
        let curious=calm || act == .sleep || walking ? 0:sin(time*1.8)*0.12+sin(time*0.71)*0.09
        let headTilt=calm ? 0:cos(time*1.45)*0.14
        let hit=a.strike
        var p=SpiderSkeletonPose()
        p.thorax=V3(7+a.push*2+2*stretch,bank*2.4,18-7*sit+breath+bob+wake*4+hit*1.8+6*a.pose.squash)
        p.abdomen=V3(-16-4*stretch-a.push*2.8,-lag*5,20-8*sit+breath*0.8-bob*0.6+6*a.pose.squash)
        p.headAngles=V3(a.pose.headYaw*0.55+bank*0.34+curious,
                        a.pose.headPitch*0.42+hit*0.10-a.push*0.13+stretch*0.13,
                        a.pose.headRoll*0.48+bank*0.25+headTilt*(walking ? 0.18:1))
        if act == .sleep { p.headAngles = V3(0,-0.23,0.09) }
        for i in 0..<8 {
            let j=i%4,b=Float(j),sign:Float=i<4 ? 1:-1
            let cycle=Self.legPhase(a,i), swing=cycle>0.62, u=swing ? (cycle-0.62)/0.38:0
            let reach:Float=(run ? 16.5:9.5)*max(0,gaitWeight)
            let sweep=swing ? mix(-reach,reach,smooth(u)):mix(reach,-reach,cycle/0.62)
            let lift=swing ? sin(.pi*u)*(run ? 10:6)*gaitWeight:0
            let root=p.thorax+V3(6-b*5.0,sign*7.0,-2.5)
            var toe=V3(([34,19,-15,-34] as [Float])[j]+sweep,sign*([19,31,34,25] as [Float])[j]*min(1.4,max(0.6,a.spiderLegSpan)),1.7+lift)
            toe.x *= 1+0.20*stretch;toe.y *= 1+0.19*stretch
            toe.y += bank*3.0*gaitWeight
            if act == .drag { toe.x += j<2 ? 9:-3;toe.y*=0.92;if j==0 { toe.z+=2.5 } }
            if sit>0 { toe=simd_mix(toe,V3(root.x*1.03,sign*(11+b*2),1.8),V3(repeating:sit*0.78)) }
            if act == .wake { toe.x+=wake*(j<2 ? 6:-6);toe.z+=wake*4 }
            if act == .loading || act == .meow || act == .purr {
                if j==0 { let q=sin(time*7+Float(i)*0.75);toe.z+=3.5+4.5*abs(q);toe.x+=q*4 }
            }
            // A brief, asymmetrical front-leg grooming gesture, like the cat's.
            if (act == .idle || act == .sit) && !calm && j==0 {
                let u=frac(time/6.8+Float(i/4)*0.44)
                if u>0.75 && u<0.98 {
                    let g=sin(.pi*(u-0.75)/0.23)
                    toe=simd_mix(toe,p.thorax+V3(15,sign*4,5),V3(repeating:g*0.70));toe.z+=g*4
                }
            }
            if act == .fall || act == .roll { toe=simd_mix(toe,root+V3(root.x*0.2,sign*(5+b*2),3),V3(repeating:max(0.65,bend))) }
            let pressing=j==0 && (act == .bothPaws || (i<4 ? act == .leftPaw:act == .rightPaw))
            if pressing { toe=simd_mix(toe,V3(35,sign*(act == .bothPaws ? 3:0),1.4),V3(repeating:hit)) }
            let knee=V3(mix(root.x,toe.x,0.42)+(j==0 ? 2:(j==3 ? -2:0)),sign*max(12,abs(toe.y)*0.57),p.thorax.z+7+lift*0.30)
            let ankle=simd_mix(knee,toe,V3(repeating:0.76))
            p.legs[i]=SpiderLeg(root:root,knee:knee,ankle:ankle,toe:toe)
        }
        return p
    }
    private func spring(_ p:inout V3,_ v:inout V3,_ target:V3,_ rate:Float,_ dt:Float) {
        let x=p-target,b=v+rate*x,decay=exp(-rate*dt)
        p=target+(x+b*dt)*decay;v=(v-rate*b*dt)*decay
    }
    func advance(_ a:Animator,_ raw:Float,snap:Bool=false) {
        let dt=min(0.10,max(0,raw)), walking=Self.moving(a.act)
        let want:Float=walking ? 1:0
        gaitWeight=snap || !ready ? want:gaitWeight+(want-gaitWeight)*(1-exp(-9*dt))
        let goal=target(a)
        if snap || !ready {
            pose=goal;velocity=SpiderSkeletonPose(thorax:.zero,abdomen:.zero,headAngles:.zero)
            priorHeading=a.heading;ready=true;planted=Array(repeating:false,count:8);hasTravel=false;lockedLegs=[];stanceLocks=0
            return
        }
        var t=pose.thorax,v=velocity.thorax;spring(&t,&v,goal.thorax,24,dt);pose.thorax=t;velocity.thorax=v
        t=pose.abdomen;v=velocity.abdomen;spring(&t,&v,goal.abdomen,12,dt);pose.abdomen=t;velocity.abdomen=v
        t=pose.headAngles;v=velocity.headAngles;spring(&t,&v,goal.headAngles,26,dt);pose.headAngles=t;velocity.headAngles=v
        let prev=priorHeading ?? a.heading,cp=cos(prev),sp=sin(prev),ch=cos(a.heading),sh=sin(a.heading)
        stanceLocks=0;lockedLegs.removeAll(keepingCapacity:true)
        for i in 0..<8 {
            var p=pose.legs[i],v=velocity.legs[i];let g=goal.legs[i]
            let stance=walking && Self.legPhase(a,i)<0.62
            let canPin=stance && planted[i] && hasTravel && abs(a.pose.rollX)+abs(a.pose.rollY)<0.1
            var locked=false
            if canPin && abs(p.toe.z-1.7)<0.06 {
                let x=p.toe.x*cp-p.toe.y*sp-travel.x
                let y=p.toe.x*sp+p.toe.y*cp-travel.y
                let proposed=V3(x*ch+y*sh,-x*sh+y*ch,1.7)
                if simd_length(proposed-g.toe)<19 && simd_length(proposed-g.root)<58 {
                    p.toe=proposed;v.toe = .zero;locked=true;stanceLocks+=1;lockedLegs.append(i)
                }
            }
            if !locked { spring(&p.toe,&v.toe,g.toe,walking ? 32:20,dt) }
            let root=pose.thorax+(g.root-goal.thorax);p.root=root
            spring(&p.knee,&v.knee,g.knee,25,dt)
            spring(&p.ankle,&v.ankle,simd_mix(p.knee,p.toe,V3(repeating:0.76)),33,dt)
            pose.legs[i]=p;velocity.legs[i]=v;planted[i]=stance
        }
        priorHeading=a.heading;hasTravel=false
    }
}
