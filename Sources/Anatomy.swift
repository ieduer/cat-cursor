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
        let joint = ((bend.y<0.5 ? V2(u.x,0.52) : V2(0.5,u.y))-u)*dims
        let along = bend.y<0.5 ? uv.y : (bend.y<1.5 ? 1-uv.x : uv.x)
        let t = smooth((along-0.31)/0.61)
        func rot(_ v: V2, _ k: Float)->V2 {
            V2(v.x*cos(k)-v.y*sin(k),v.y*cos(k)+v.x*sin(k))
        }
        let pos = rot((uv-u)*dims-joint,t*bend.x)+joint
        let yz = rot(V2(pos.y,0),a.z+t*bend.z)
        let xz = rot(V2(pos.x,yz.y),a.y)
        let xy = rot(V2(xz.x,yz.x),a.x)
        return V3(root.x+xy.x,root.y+xy.y,root.z+xz.y)
    }

    init(_ house: House, _ p: Pose, _ time: Float, _ beat: Float, _ wind: Float, _ hit: Float) {
        let wave = sin(beat), wave2 = sin(beat-1.2), awake = 1-p.tuck
        let heave = (34-p.chest.z)*1.6
        let neck = (p.headPitch-0.28) * -0.45
        let tail = 0.16*wave2 + p.tailSide*0.26
        let strike = 0.34*hit
        let nod = (p.headRoll*0.33+neck) * awake
        let breathing = sin(time*2.6)*4
        let curl = p.tuck*0.65
        if house == .zhizhi {
            // A swept tube with a varying cross-section, two bends in the
            // ground plane and a travelling dorsal wave. Each limb is
            // socketed on a vertebra, never on the projected image.
            for i in 0..<48 {
                let u = Float(i)/47, a = u*6.28, w = sin(u*Float.pi)
                let x = 102-202*u - (123-18*hit)*sin(a) + 20*w*sin(beat-u*5)
                let y = -94+196*u-42*sin(a+0.35)+19*w*sin(beat-5*u)+heave*(1-u)
                let z = 61*cos(a+0.86)+32*sin(beat-4*u)+24*w*wind
                spine.append(P4(x,y,z,45+8*sin(u*4)-19*u))
            }
            let end = spine[47], head = spine[0]
            mount(2,end.x,end.y,end.z,0.94,0.71,225,161,1.18+tail,0.12,0.08,23,0.26*wave2,1,0.18*wave)
            for j in stride(from: 44, through: 4, by: -8) {
                let a = spine[j]
                mount(5,a.x+5,a.y-24,a.z,0.95,0.5,130,61,0.22+tail,0.14,0.05,9,0.17*wave,1)
            }
            mount(1,0,0,0,0,0,1,1,0,0,0,-1)
            for side: Float in [-1,1] {
                let front = spine[side>0 ? 31 : 28], rear = spine[side>0 ? 17 : 20]
                let paw = side>0 ? p.fl : p.fr
                mount(4,rear.x,rear.y,rear.z+side*27,0.82,0.19,134,141,-0.45+0.12*wave*side,0.09,side*0.24,26,0.18*wave2)
                mount(3,front.x,front.y,front.z+side*29,0.18,0.18,151,158,-0.22-(paw.x-13)*0.016-strike,0.1,side*0.28,23,0.18*wave-strike)
            }
            mount(0,head.x,head.y-3,head.z,0.58,0.58,285,222,nod,p.headYaw,0.1,61,0.09*wave,1,0.1*wave)
        } else if house == .xijing {
            let stroke = (0.41*wave2+tail)*awake
            mount(4,-96,53,-61,0.5,0.45,196,186,0.22*wave,0.1,0.18,13,0.28*wave,1,0,3)
            mount(1,-103,38,-6,0.88,0.12,198,187,0.13+stroke,0.18,0.38*wave,26,0.4*wave2,0,0.46*wave,2)
            mount(2,6,-46,0,0.66,0.94,150,109,-0.16+0.11*wave,0.13,0.08,15)
            mount(0,27,-5,0,0.5,0.5,351,176+breathing,0.08*wave,0,0,76,nod,2,0.24*wave,1)
            mount(5,-12,-12,41,0.91,0.14,177,131,0.29+0.12*wave,0.08,0.11,8,0.13*wave,1)
            for side: Float in [-1,1] {
                mount(3,78,24,side*47,0.84,0.16,142,119,-0.33+0.27*wave2+0.30*side-strike,side*0.2,side*(0.58+0.34*wave),19,0.27*wave2)
            }
        } else if house.winged {
            let hum = house == .chengyi, eagle = house == .mingde
            let phase = beat*(hum ? 2 : 1)
            let flap = sin(phase)*awake, lag = sin(phase-0.9)*awake
            let x: Float = hum ? 36 : (eagle ? 9 : 28)
            let root = x + (hum ? 4 : (eagle ? -4 : 42))
            let rear = x - (hum ? 53 : 72)
            let base: Float = hum ? 24 : (eagle ? 7 : 48)
            let rootY: Float = eagle ? -16 : 0
            let fan = tail+0.12*lag+curl
            if !eagle { mount(4,rear,base,-16,0.91,0.12,239,160,0.5+fan,0.27,0.15,9,0.21*wave2,1) }
            mount(3,rear,base,0,0.9,0.16,eagle ? 209 : 226,188,fan-0.09,0.12,0.21,18,0.16*wave2,1,0.18*wave)
            for side: Float in [-1,1] {
                if eagle { mount(4,x+8,26,side*24,0.22,0.18,132,117,0.28+side*0.17-strike,0.21,side*0.24,17,0.19*wave) }
                let front = side>0, spread = flap*(hum ? 0.52 : 0.38)
                let pitch = side*(-0.66+0.75*flap-0.18*wind)
                mount(front ? 1 : 2,root,rootY,side*24,front ? 0.91 : 0.12,0.84,
                      front ? 250 : 212,front ? 233 : 211,
                      side*(spread+curl+0.16+0.27*hit)-0.06,front ? -0.19 : -0.82,pitch,13,
                      side*0.29*lag,front ? 1 : 2,side*0.55*lag,4)
            }
            mount(0,x,0,0,0.5,0.55,237,(eagle || hum ? 178 : 236)+breathing,0,p.headYaw*0.3,0,46,nod,2,0.12*lag)
            mount(5,root,rootY+17,23,0.92,0.33,222,eagle ? 119 : 69,-0.28+0.15*wave2,0.28,0.14,6,0.18*wave,1)
        } else {
            let lion = house == .gewu, wolf = house == .zhishan, hoof = house.hooves
            let pelvis = (33-p.hip.z)*1.8, drop = (heave+pelvis)*0.5
            let back = (heave-pelvis)/200-(hoof ? 0.13 : 0.02)
            let sweep: Float = lion ? 0.47 : (wolf ? 0.37 : (hoof ? -0.08 : -0.15))
            mount(2,-108,-23+pelvis,-6,0.94,lion || wolf ? 0.68 : 0.44,
                  lion ? 182 : 215,164,sweep+tail,0.23,0.15*wave2,29,0.32*wave2,1,0.42*wave)
            if !lion { mount(5,-79,19+pelvis,-23,0.93,0.3,195,124,-0.11+tail,0.14,0.15,9,0.2*wave,1) }
            mount(1,0,-15+drop,0,0.5,0.53,277,(lion ? 156 : 140)+breathing,back,0,0,70)
            for side: Float in [-1,1] {
                let fore = side>0 ? p.fl : p.fr, hind = side>0 ? p.hl : p.hr
                let reach = (fore.x-13)*0.021, kick = (hind.x+20)*0.019
                let wrist = (fore.z-5)*0.031 + 0.33*reach
                let ankle = (hind.z-5)*0.032 + 0.31*kick
                let fx: Float = lion ? 78 : 91
                let height: Float = lion ? 191 : 180
                mount(3,fx-6*side,7+heave,side*39,lion ? 0.22 : (hoof ? 0.17 : 0.23),0.20,
                      187,height-fore.z+4,0.23-0.31*side-reach+curl,0.06,side*0.17,
                      lion ? 32 : 23,wrist-curl*1.4)
                mount(4,-95-9*side,8+pelvis,side*39,lion ? 0.69 : 0.72,0.20,
                      lion ? 136 : 185,186-hind.z+4,0.0+0.22*side-kick-curl,0.03,side*0.17,
                      lion ? 33 : 26,ankle+curl)
            }
            let hy: Float = lion ? -46 : -43
            let tilt = (p.head.z-54)*0.72
            mount(0,107,hy+heave-tilt,10,lion ? 0.52 : (wolf ? 0.49 : 0.67),hoof ? 0.78 : 0.62,
                  lion ? 261 : 245,lion || hoof ? 233 : 200,nod-0.04,p.headYaw,0.05,lion ? 77 : 51,0.07*wave,1)
            if lion { mount(5,122,9+heave,63,0.52,0.045,40,81,0.19*wave2,0.05,0.11,7,0.31*wave) }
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
        float3 q = float3((uv-socket.xy)*socket.zw,angle.w*side*r);
        float dist = flex.y<.5 ? uv.y : (flex.y<1.5 ? 1.-uv.x : uv.x);
        float t = smoothstep(.31,.92,dist);
        float2 hinge = (flex.y<.5 ? float2(socket.x,.52) : float2(.5,socket.y))-socket.xy;
        hinge *= socket.zw;
        q.xy = turn(q.xy-hinge,t*flex.x)+hinge;
        q.yz = turn(q.yz,angle.z+t*flex.z);
        q.xz = turn(q.xz,angle.y);
        q.xy = turn(q.xy,angle.x);
        local = root.xyz+q;
        // Ambient shadow at limb sockets and overlapping primary feathers.
        occlusion = .22*exp(-dot(q,q)/3800.)+.08*(1.-r);
        if(abs(cos(rot.x))<.76 && r<.35){
            float2 h = float2(.016,0);
            float2 g = float2(thickness(uv+h,slot)-thickness(uv-h,slot),
                              thickness(uv+h.yx,slot)-thickness(uv-h.yx,slot));
            st += g*.074*(1.-smoothstep(.05,.35,r));
        }
    }
    // Feather shafts sweep backwards in a turn. Keep grazing surfaces
    // behind the eye and place the streaming spray beyond the far fin.
    float facing = clamp(cos(rot.x)*1.55,-1.,1.);
    float restZ=local.z;
    if(base>50 && angle.w>=0.) local.z+=(facing-1.)*root.z;
    if(angle.w<0.) local.z+=(facing-1.)*bone[base+id%48].z;
    if(flex.w==4.) local.z*=facing;
    if (flex.w==3.) local.z *= facing;
    local.z=mix(local.z,restZ*sign(cos(rot.x)),hit);
    float3 p = local;
    p.y = -p.y*(1.+squash);
    float twist = curl*(smoothstep(-170.,190.,p.x)-.45)*1.12;
    p.xz = turn(p.xz,-rot.x-twist);
    p.yz = turn(p.yz,rot.y);
    p.xy = turn(p.xy,rot.z);
    p *= cell.w/597.;
    float perspective = 420./(420.-p.z);
    p.xy = p.xy*perspective+cell.yz;
    float2 texUV = rect.xy+clamp(st,.003,.997)*rect.zw;
    float mask = flex.w;
"""
