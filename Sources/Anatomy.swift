import Foundation
import simd

// Local coordinates are right, down, towards the camera. Each bone has a
// mount point, an art-space socket, two extents, three angles and a radius.
// The 4th row describes distal flexion, the bend axis, twist and socket mask.
// Rectangles refer to the untouched six-part 九院爭鋒 motion paintings.
struct Anatomy {
    var parts = [P4]()
    var spine = [P4]()
    var count: Int { parts.count/4 }

    mutating func mount(_ slot: Int, _ x: Float, _ y: Float, _ z: Float,
                        _ u: Float, _ v: Float, _ w: Float, _ h: Float,
                        _ roll: Float, _ yaw: Float, _ pitch: Float, _ radius: Float,
                        _ bend: Float = 0, _ axis: Float = 0, _ twist: Float = 0, _ mask: Float = 0) {
        parts.append(P4(x,y,z,Float(slot)))
        parts.append(P4(u,v,w,h))
        parts.append(P4(roll,yaw,pitch,radius))
        parts.append(P4(bend,axis,twist,mask))
    }

    // Follow the point inside the actual paw, bill or rostrum through
    // its socket, wrist and local twist before placing the contact.
    func tip(_ house: House, _ right: Bool) -> V3 {
        let slot: Float, uv: V2
        switch house {
        case .chengyi: slot=0; uv=V2(0.954,0.022)
        case .hongyi: slot=0; uv=V2(0.949,0.261)
        case .xijing: slot=0; uv=V2(0.957,0.249)
        case .mingde: slot=4; uv=V2(0.932,0.847)
        case .gewu: slot=3; uv=V2(0.975,0.876)
        case .zhishan: slot=3; uv=V2(0.96,0.915)
        case .zhizhi: slot=3; uv=V2(0.968,0.833)
        default: slot=3; uv=V2(0.974,0.97)
        }
        let matches = stride(from:0,to:parts.count,by:4).filter { parts[$0].w == slot }
        let i = right ? matches.first! : matches.last!
        let root = parts[i], socket = parts[i+1], a = parts[i+2], bend = parts[i+3]
        let u = V2(socket.x,socket.y), dims = V2(socket.z,socket.w)
        let socketJoint = bend.w>5 && bend.w<6 ? V2(bend.w-5,0.54) : (bend.y<0.5 ? V2(u.x,0.52) : V2(0.5,u.y))
        let joint = (socketJoint-u)*dims
        let along = bend.y<0.5 ? uv.y : (bend.y<1.5 ? 1-uv.x : uv.x)
        let t = bend.w>5 && bend.w<6 ? smooth((along-0.38)/0.32) : smooth((along-0.31)/0.61)
        func rot(_ v: V2, _ k: Float)->V2 {
            V2(v.x*cos(k)-v.y*sin(k),v.y*cos(k)+v.x*sin(k))
        }
        let pos = rot((uv-u)*dims-joint,t*bend.x)+joint
        let yz = rot(V2(pos.y,0),a.z+t*bend.z)
        let xz = rot(V2(pos.x,yz.y),a.y)
        let xy = rot(V2(xz.x,yz.x),a.x)
        return V3(root.x+xy.x,root.y+xy.y,root.z+xz.y)
    }

    init(_ house: House, _ p: Pose, _ time: Float, _ beat: Float, _ wind: Float, _ hit: Float, cycle: Float = 0) {
        let wave = sin(beat), wave2 = sin(beat-1.2), awake = 1-p.tuck
        let heave = (34-p.chest.z)*1.6
        let neck = (p.headPitch-0.28) * -0.59
        let tail = 0.16*wave2 + p.tailSide*0.26
        let strike = 0.34*hit
        let glance = 0.10*sin(time*2.14+0.4)+0.045*sin(time*4.2)
        let nod = (p.headRoll*0.37+neck+glance*(1-wind)) * awake
        let breathing = sin(time*2.6)*4
        let curl = p.tuck*0.65
        let jaw = min(1,0.13+0.09*sin(time*3.1)+0.3*wind+0.42*hit+0.8*p.mouth)*awake
        if house == .zhizhi {
            // A swept tube with a varying cross-section, two bends in the
            // ground plane and a travelling dorsal wave. Each limb is
            // socketed on a vertebra, never on the projected image.
            for i in 0..<48 {
                let u = Float(i)/47, a = u*6.28, w = sin(u*Float.pi)
                let travel = beat-7.2*u+0.22*sin(beat-4*u)
                let drift = sin(travel)
                // A rising S. Monotone height keeps the moving coils from
                // pinching each other when the wave reverses at the waist.
                let x = 99-223*u - (114-13*wind)*sin(a) + (15+22*w+7*wind)*drift
                let y = -67+190*u+(14+9*u)*cos(travel)+heave*(1-u)*0.36
                let z = 47*cos(a+0.55)+28*sin(travel+0.87)+19*w*wind
                spine.append(P4(x,y,z,45+6*sin(u*4)-12*u))
            }
            let end = spine[47], head = spine[0]
            mount(2,end.x,end.y,end.z,0.94,0.71,211,187,0.86+tail+0.34*sin(beat-1.77),0.29,0.14,23,0.49*sin(beat-2.49),1,0.37*wave)
            for j in stride(from: 44, through: 4, by: -6) {
                let a = spine[j]
                mount(5,a.x+9,a.y-24,a.z-16,0.95,0.5,185,90,0.23+0.4*sin(beat-Float(j)*0.18),0.21,0.12,9,0.23*wave,1)
            }
            mount(1,0,0,0,0,0,1,1,0,0,0,-1)
            for side: Float in [-1,1] {
                let front = spine[side>0 ? 32 : 29], rear = spine[side>0 ? 44 : 41]
                let paw = side>0 ? p.fl : p.fr
                mount(4,rear.x,rear.y,rear.z+side*27,0.82,0.19,112,108,-0.16+0.29*wave*side,0.09,side*0.24,26,0.18*wave2)
                mount(3,front.x,front.y,front.z+side*29,0.18,0.18,143,133,0.04+side*0.31*sin(beat+0.6)-(paw.x-13)*0.016-strike,0.1,side*0.28,23,0.36*wave-strike)
            }
            mount(0,head.x,head.y-3,head.z,0.58,0.58,311,247,nod+0.14*cos(beat+0.6),0.5*p.headYaw+0.13*wave,0.1,67,0.09*wave,1,0.1*wave,7+jaw)
        } else if house == .xijing {
            // The wave and streamers are separate illustrations, not fins.
            // Rotate all three attachments with the body. The peduncle
            // follows the lumbar socket instead of bobbing on its own.
            let stroke = beat + 0.19*sin(beat-0.4)
            let power = (0.74+0.26*wind)*awake
            let chest = sin(stroke+0.46)*power
            let lumbar = sin(stroke-0.55)*power
            let flukes = sin(stroke-1.53)*power
            let lift = 6*sin(stroke-0.12)*awake
            let pitch = -0.19*chest + 0.07*nod
            let arch = 0.41*lumbar
            let roll = 0.20*cos(stroke-0.37)*power
            func socket(_ x: Float, _ y: Float, _ z: Float, _ angle: Float) -> V3 {
                V3(27+x*cos(angle)-y*sin(angle), -5+lift+x*sin(angle)+y*cos(angle), z)
            }
            let peduncle = socket(-123,42,0,pitch+arch*0.89)
            let dorsal = socket(-23,-48,0,pitch)
            mount(1,peduncle.x,peduncle.y,peduncle.z,0.91,0.119,219,211,
                  0.57+pitch+arch+0.37*flukes,0.13,roll,28,0.46*flukes,0,0.36*cos(stroke-1.51),2)
            mount(2,dorsal.x,dorsal.y,0,0.62,0.91,147,100,pitch-0.13,0.09,roll,14)
            mount(0,27,-5+lift,0,0.5,0.5,351,176+breathing*0.28,pitch,0,roll,76,arch,1,0.10*wave,1)
            for side: Float in [-1,1] {
                let paddle = sin(stroke-0.88+side*0.46)*power
                let fin = socket(46,31-side*roll*47,side*49,pitch)
                mount(3,fin.x,fin.y,fin.z,0.82,0.18,131,107,
                      pitch-0.26+0.47*paddle+0.18*side-strike,side*0.19,
                      side*(0.58+0.42*chest)+roll,19,0.32*flukes)
            }
        } else if house.winged {
            let hum = house == .chengyi, eagle = house == .mingde
            // The upstroke folds the wrist. Eagles pause high to glide,
            // hummingbirds reverse at each end of a figure of eight.
            let raw = beat*(hum ? 3 : 1)
            let phase = raw + (hum ? 0.11 : (eagle ? 0.38 : 0.29))*sin(raw-0.52)
            let glide: Float = hum ? 0 : smooth(0.5+0.5*sin(time*1.78))*0.57*wind
            let flap = sin(phase)*awake, lag = sin(phase-0.9)*awake
            let x: Float = hum ? 36 : (eagle ? 9 : 28)
            let root = x + (hum ? 4 : (eagle ? -4 : 42))
            let rear = x - (hum ? 53 : 72)
            let base: Float = hum ? 24 : (eagle ? 7 : 48)
            let load = (hum ? 3 as Float : (eagle ? 11 : 8))*cos(phase-0.28)*awake
            let rootY: Float = (eagle ? -16 : 0)+load
            let fan = tail+0.21*lag+curl+0.17*sin(beat-1.8)
            if !eagle { mount(4,rear,base,-16,0.91,0.12,239,160,0.5+fan,0.27,0.15,9,0.21*wave2,1) }
            mount(3,rear,base,0,0.9,0.16,eagle ? 209 : 226,188,fan-0.09,0.12,0.21,18,0.16*wave2,1,0.18*wave)
            for side: Float in [-1,1] {
                if eagle {
                    let gather = (0.46+0.26*wind-0.27*lag)*(1-hit)
                    let paw = side>0 ? p.fl : p.fr
                    let rake = 0.11+1.33*gather+side*(0.18+0.15*wave)-(paw.x-13)*0.014
                    mount(4,x+13*side,32-19*gather,side*29,0.22,0.18,135,119,
                          rake,0.13,side*0.27,19,-0.63*gather+0.25*wave-strike)
                }
                let front = side>0
                let amplitude: Float = hum ? 0.87 : (eagle ? 0.94 : 0.97)
                let pitch = 0.47 + amplitude*flap*(1-glide)+0.28*curl
                let sweep: Float = (hum ? 0.66 : 0.42)+0.17*lag+0.17*wind+0.41*curl
                let fold = max(0,cos(phase-0.61))*awake
                let wrist = (sin(phase-0.86)-flap)*(hum ? 0.36 : 0.64)-0.20*fold
                let span: Float = hum ? 210 : (eagle ? 235 : 228)
                mount(front ? 1 : 2,root,rootY,side*28,front ? 0.91 : 0.12,0.84,
                      span,span*0.91,side,sweep+0.19*fold,pitch+0.10*side*p.headRoll,16,wrist,0,0.42*lag,4)
            }
            mount(0,x,load*0.42,0,0.5,0.55,237,(eagle || hum ? 178 : 236)+breathing,0.12*lag,p.headYaw*0.46,0,46,nod,2,0.12*lag)
            mount(5,root,rootY+17,23,0.92,0.33,222,eagle ? 119 : 69,-0.28+0.15*wave2,0.28,0.14,6,0.18*wave,1)
        } else {
            let lion = house == .gewu, wolf = house == .zhishan, hoof = house.hooves
            // Hooves stay on the ground during support. The swing leg
            // folds behind the wrist before reaching forward for landing.
            let drive = smooth(wind/0.48)*(1-hit)*awake
            let gallop = smooth((wind-0.48)/0.48)
            let pace = cycle*2*Float.pi
            let spring = mix(hoof ? 11 : 8,hoof ? 23 : 17,gallop)*drive
            // Shoulder compression precedes lift. Even a settled animal
            // transfers weight between forelegs as it watches the pointer.
            let restWeight = (1-drive)*awake*(1-hit)
            let inhale = (sin(beat)+0.36*sin(beat*2-0.6))*restWeight
            let pad = (wolf ? 9 as Float : (hoof ? 13 : 11))*drive
            let shift = 7*inhale-pad*cos(pace+0.32)
            let withers = drive*(hoof ? 17 as Float : 13)*sin(pace-0.52)
            let seat = smooth((28-p.hip.z)/12)*(1-drive)
            let bow = smooth((29-p.chest.z)/12)*(1-drive)
            let reach = (wind*sin(pace-0.32) + 0.1*sin(time*3))*drive
            let pelvis = 54*seat+3*inhale - spring*cos(2*pace-0.5) + 10*drive*gallop*sin(pace)
            let shoulder = 50*bow-7*inhale - spring*cos(2*pace+0.5) - 11*drive*gallop*sin(pace)
            let drop = (shoulder+pelvis)*0.5
            let back = (shoulder-pelvis)/190-(hoof ? 0.07 : 0.02)
            let sweep: Float = lion ? 0.06 : (wolf ? -0.08 : (house == .xinmin ? -0.41 : -0.27))
            let wag = (wolf ? 0.28 : 0.16)*sin(beat-0.7)*awake
            mount(2,-95,-27+pelvis,-6,0.94,lion || wolf ? 0.68 : 0.44,
                  lion ? 232 : 238,198,sweep+tail+wag+0.17*wind,0.23,0.15*wave2,29,0.36*wave2,1,0.42*wave)
            if !lion { mount(5,-79,19+pelvis,-23,0.93,0.3,195,124,-0.11+tail,0.14,0.15,9,0.27*wave,1) }
            mount(1,shift,-11+drop,0,0.5,0.53,276+22*reach,(lion ? 189 : 166)+breathing,back,
                  0.11*drive*sin(pace)+0.055*inhale,0.09*drive*cos(pace),70,0.10*sin(pace-1.1)*drive,1)
            for side: Float in [-1,1] {
                for fore in [true,false] {
                    let carry: Float = fore ? 1 : -1
                    let offset = shift+carry*(withers+side*drive*9*cos(pace-0.5))
                    let origin = V2((fore ? (lion ? 75 : 83) : -83)+offset,
                                    (fore ? shoulder+10 : pelvis+7)+side*5*inhale)
                    let socket = V2(fore ? (hoof ? 0.17 : 0.23) : 0.69,0.20)
                    let elbow: Float = fore ? (hoof ? 0.62 : 0.42) : (wolf ? 0.43 : 0.36)
                    let toe = V2(fore ? (lion ? 0.74 : 0.92) : (lion ? 0.37 : 0.10),0.982)
                    let dims = V2(fore ? (lion ? 170 : 146) : (lion ? 150 : 163),fore ? 185 : 191)
                    let trail: Float = wolf ? 0.41 : (lion ? 0.22 : (house == .xinmin ? 0.29 : 0.34))
                    let walkOffset: Float = (side>0 ? 0 : 0.5)+(fore ? 0 : trail)
                    let runOffset: Float = (side>0 ? 0 : (hoof ? 0.13 : 0.19))+(fore ? 0 : (wolf ? 0.41 : 0.52))
                    let u = frac(cycle+mix(walkOffset,runOffset,gallop))
                    let stance = mix(0.64,0.33,gallop)
                    let swing = clamp01((u-stance)/(1-stance))
                    // Give each hoof a brief follow-through past the contact
                    // point. Match endpoint velocity on both sides of stance.
                    let edge = 2*(1-stance)/stance
                    let flight = -1 + (2+edge)*smooth(swing)-edge*swing
                    let step = u < stance ? 1-2*u/stance : flight
                    let arc = sin(.pi*swing)
                    let lift = arc*arc*(1+(fore ? 0.32 : -0.29)*cos(.pi*swing))
                    let push = step*mix(52,99,gallop)

                    let paw = fore ? (side>0 ? p.fl : p.fr) : (side>0 ? p.hl : p.hr)
                    let rest = carry*(13+side*21) + (fore ? 41*bow : 47*seat)
                    let accent = (1-drive)*awake
                    let point = fore ? max(-12,min(24,paw.x-13)) : 0
                    let reach = point*accent*(lion ? 3.6 : 2.8)
                    let height = max(0,min(15,paw.z-5))*accent
                    let fold: Float = house == .xinmin ? 89 : (hoof ? 81 : (wolf ? 65 : 71))
                    let tuck = (fore ? -22 as Float : 16)*lift*drive
                    let x = mix(rest,push+carry*9,drive)+carry*curl*58+reach+tuck
                    let y = 160 - drive*lift*mix(hoof ? 52 : 35,fold,gallop) - 38*curl - 3*height
                    let goal = V2(x-offset,y-origin.y)
                    let hinge = V2(elbow,0.54)
                    let upper = (hinge-socket)*dims, lower = (toe-hinge)*dims
                    let l = simd_length(upper), m = simd_length(lower)
                    let length = simd_length(goal)
                    let stretch = max(0.90,length/((l+m)*0.984))
                    let d = length/stretch
                    func angle(_ a: Float, _ b: Float) -> Float {
                        acos(max(-1,min(1,(d*d+a*a-b*b)/(2*d*a))))
                    }
                    let axis = atan2(goal.y,goal.x)
                    let tilt = axis+carry*angle(l,m)-atan2(upper.y,upper.x)
                    let flex = axis-carry*angle(m,l)-atan2(lower.y,lower.x)-tilt
                    let size = dims*stretch
                    mount(fore ? 3 : 4,origin.x,origin.y,side*38,socket.x,socket.y,size.x,size.y,
                          tilt,0,0,lion ? 33 : (hoof ? 18 : 23),flex,0,0,5+elbow)
                }
            }
            let hy: Float = lion ? -25 : (wolf ? -23 : -32)
            let tilt = (p.head.z-54)*0.64
            let bob = drive*(11*sin(pace-0.6)+7*sin(2*pace-0.94))-6*inhale
            let look = 0.09*sin(time*1.83)*awake+0.08*drive*cos(pace-0.7)-0.054*inhale+0.20*bow+0.09*wind
            mount(0,103+shift+wind*12+(p.head.x-23)*0.95,hy+shoulder*0.68-tilt+bob,10,lion ? 0.52 : (wolf ? 0.49 : 0.67),hoof ? 0.78 : 0.62,
                  lion ? 277 : 241,lion || hoof ? 236 : 208,nod+look-(wolf ? 0.11 : 0.06),0.74*p.headYaw+0.14*wave,0.05,lion ? 81 : 57,0.07*wave,1,0,lion ? 9+jaw : (wolf ? 11+jaw : 0))
            if lion { mount(5,122,9+shoulder,63,0.52,0.045,40,81,0.19*wave2,0.05,0.11,7,0.31*wave) }
        }
    }
}

// Shared by Metal and the web exporter. The depth buffer resolves all joints
// together, including both sides of every wing and every turn of the spine.
let anatomyVertex = """
    int at = 6 + (instance/2)*4;
    float4 root = bone[at], socket = bone[at+1], angle = bone[at+2], flex = bone[at+3];
    int slot = int(root.w+0.5);
    float4 rect = bone[slot];
    float side = instance%2==0 ? 1.0 : -1.0;
    float3 local;
    float2 st = uv;
    float occlusion = 0.0;
    if(angle.w < 0.0){
        // Transport the ring's frame along the tangent of the spine.
        int i = id%48;
        float4 ring = bone[base+i];
        float3 tangent = normalize(bone[base+min(47,i+1)].xyz-bone[base+max(0,i-1)].xyz);
        float3 up = normalize(cross(tangent,float3(0,0,1)));
        float3 nearAxis = cross(up,tangent);
        float arc = (uv.y-.5)*3.14159265;
        local = ring.xyz + ring.w*(up*sin(arc)+nearAxis*side*cos(arc));
        st = float2(.075+.85*abs(fract(uv.x*3.5)*2.-1.),.47-.44*sin(arc));
    } else {
        // Two meeting skins enclose each bone. The body, leg, plume and
        // flight feather each have their own independently sampled radius.
        float r = thickness(uv,slot);
        float boundary=min(min(uv.x,1.-uv.x),min(uv.y,1.-uv.y));
        float radius=r*smoothstep(.10,.57,r)*smoothstep(0.,.035,boundary);
        float3 q = float3((uv-socket.xy)*socket.zw,angle.w*side*radius);
        if(flex.w==1.){
            // Taper the last third of the torso around its centreline.
            // Both sides overlap the root of the stock through the kick.
            float taper=1.-smoothstep(.025,.27,uv.x);
            float axis=(.86-.72*uv.x-socket.y)*socket.w;
            q.y=mix(q.y,axis,.41*taper);
            q.z*=1.-.39*taper;
        }
        if(slot==0 && flex.w>=7.){
            // Art-space jaw pivots below each painted cheek. Keep the eye,
            // whiskers and upper muzzle on the cranium.
            float jaw=flex.w>10. ? flex.w-11. : (flex.w>8. ? flex.w-9. : flex.w-7.);
            float2 chin=flex.w>10. ? float2(.73,.70) : (flex.w>8. ? float2(.77,.59) : float2(.73,.69));
            float2 pivot=(chin-socket.xy)*socket.zw;
            float weight=smoothstep(chin.x-.06,chin.x+.12,uv.x)*smoothstep(chin.y-.06,chin.y+.11,uv.y);
            q.xy=turn(q.xy-pivot,weight*(jaw-.58)*.39)+pivot;
        }
        // Pull the paint inside the closed rim on a grazing surface.
        // The UV stays unmodified over the eyes, scales and feather cores.
        if(r<.42 && flex.w!=4.){
            float2 h=float2(.016,0.);
            float2 g=float2(thickness(uv+h,slot)-thickness(uv-h,slot),
                            thickness(uv+h.yx,slot)-thickness(uv-h.yx,slot));
            float oblique=1.-smoothstep(.20,.93,abs(cos(rot.x-angle.y)));
            st+=g*(.014+.064*oblique)*(1.-smoothstep(.05,.42,r));
        }
        // On the frontal arc the paint wraps from each temple to the
        // bridge of the nose. Parameterise that patch by cheek depth so
        // the iris remains visible on either side of the muzzle.
        if(slot==0){
            float facing=1.-smoothstep(.025,.63,abs(cos(rot.x-angle.y+.51*curl*(1.-hit))));
            float cheek=smoothstep(-.145,-.015,uv.x-eye.x);
            float brow=1.-smoothstep(.046,.15,abs(uv.y-eye.y));
            float temple=eye.x+(.53-radius)*.25;
            st.x=mix(st.x,temple,facing*cheek*brow);
            if(flex.w>=7. || socket.y>.74){
                // Front view uses a narrow snout between the cheeks.
                // Wrap the iris around the brow and keep the side view
                // of the mouth off the full width of the face.
                float wolf=flex.w>10. ? 1. : 0.;
                float mane=flex.w>8. && flex.w<10. ? 1. : 0.;
                float chin=smoothstep(.012,.126,uv.y-eye.y);
                float ridge=smoothstep(eye.x-.13,eye.x+.13,uv.x);
                float snout=chin*ridge*facing;
                q.z*=1.-snout*(.49+.14*mane);
                float cheekU=eye.x+(.52-radius)*(.32-.07*wolf);
                float muzzleU=mix(cheekU,.967-.40*radius,chin);
                float zone=1.-smoothstep(.16,.30,abs(uv.y-eye.y));
                st.x=mix(st.x,muzzleU,zone*facing*cheek);
                st.y+=facing*cheek*brow*(eye.y-st.y)*.23;
                q.z-=side*2.5*facing*(1.-smoothstep(.03,.38,radius));
                // Bring the nose beyond the chest armour on a frontal canter.
                if(socket.y>.74){
                    q.x+=facing*32.;
                    q.y-=facing*13.;
                }
            }
        }
        if(flex.w==4.){
            // Resolve each wing in a shoulder frame: span along the long
            // feather shafts, chord toward the leading edge, then thickness.
            float wing=angle.x;
            float span=dot(q.xy,float2(-.7071*wing,-.7071));
            float chord=dot(q.xy,float2(.7071,-.7071*wing));
            float reach=smoothstep(28.,204.,span);
            float stroke=angle.z+flex.x*reach;
            float fold=smoothstep(-.12,.85,-flex.x*1.6)*reach;
            span*=1.-.20*fold;
            float sweep=angle.y+.19*reach+.18*fold;
            float3 along=float3(-sin(sweep)*cos(stroke),-sin(stroke),wing*cos(sweep)*cos(stroke));
            float3 edge=float3(cos(sweep),0.,wing*sin(sweep));
            float3 normal=cross(along,edge);
            // Camber keeps the feather fan readable on a shallow glide.
            float camber=-.90+.64*smoothstep(-.37,1.12,stroke)+flex.z*reach;
            camber+=.21*clamp(chord/94.,-1.,1.);
            float2 feather=turn(float2(chord*1.22,q.z),wing*camber);
            q=span*along+feather.x*edge+feather.y*normal;
        } else {
        float dist = flex.y<.5 ? uv.y : (flex.y<1.5 ? 1.-uv.x : uv.x);
        float t = smoothstep(.31,.92,dist);
        float2 hinge = (flex.y<.5 ? float2(socket.x,.52) : float2(.5,socket.y))-socket.xy;
        if(flex.w>5. && flex.w<6.){
            hinge=float2(flex.w-5.,.54)-socket.xy;
            t=smoothstep(.38,.70,dist);
        }
        hinge *= socket.zw;
        if(flex.w==2.){
            // Both flukes pivot at their shared notch, turning out of
            // the plane as the tip yields to water pressure.
            hinge=(float2(.36,.59)-socket.xy)*socket.zw;
            t=smoothstep(.49,.84,uv.y);
            q.xz=turn(q.xz-float2(hinge.x,0.),.69*t)+float2(hinge.x,0.);
        }
        q.xy = turn(q.xy-hinge,t*flex.x)+hinge;
        q.yz = turn(q.yz,angle.z+t*flex.z);
        q.xz = turn(q.xz,angle.y);
        q.xy = turn(q.xy,angle.x);
        }
        local = root.xyz+q;
        // Ambient shadow at limb sockets and overlapping primary feathers.
        occlusion = .115*exp(-dot(q,q)/3800.)+.047*(1.-r);
    }
    // Turn the mounts with the torso. Yaw the skull about the neck and
    // let the tail follow, without shearing the legs or reversing depth.
    float3 p = local;
    p.y = -p.y*(1.+squash);
    float lead = curl*(1.-hit);
    float turnWeight = angle.w < 0. ? bone[base+id%48].x : root.x;
    float bend = (smoothstep(-147.,151.,turnWeight)-.5)*lead*.64;
    float2 mount = angle.w < 0. ? p.xz : root.xz;
    float2 offset = p.xz-mount;
    float look = slot==0 ? .51*lead : (slot==2 ? -.23*lead : 0.);
    p.xz = turn(mount,-rot.x-bend)+turn(offset,-rot.x-bend-look);
    p.yz = turn(p.yz,rot.y);
    p.xy = turn(p.xy,rot.z);
    p *= cell.w/597.;
    float perspective = 420./(420.-p.z);
    p.xy = p.xy*perspective+cell.yz;
    float2 texUV = rect.xy+clamp(st,.003,.997)*rect.zw;
    float mask = flex.w;
"""
