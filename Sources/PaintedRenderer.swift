import AppKit
import Metal

private let paintedShader = """
#include <metal_stdlib>
using namespace metal;
struct Frame { float4 cell, rotation, bend, joints, pivot, contact, ripple, crop, screen, dye, trim, accent, glint, edge, sweep; };
struct V { float4 clip [[position]]; float3 p; float2 uv; float2 nextUV; float2 exitUV; };
static float field(float2 v) { return exp(-dot(v,v)); }
static float2 turn(float2 p,float a) { return float2(dot(p,float2(cos(a),-sin(a))),dot(p,float2(sin(a),cos(a)))); }
vertex V shell(uint id [[vertex_id]], uint side [[instance_id]], constant Frame &f [[buffer(0)]],
               texture2d<float> volume [[texture(0)]], texture2d<float> motion [[texture(1)]]) {
    uint2 pixel = uint2(id%64,id/64);
    uint cell = uint(f.cell.x);
    uint2 origin = uint2(cell%12,cell/12);
    float2 uv = float2(pixel)/63;
    uint next = cell%24==23 ? cell-23 : cell+1;
    float2 originB = float2(next%12,next/12);
    float t = fract(f.cell.x);
    constexpr sampler linearTap(filter::linear,address::clamp_to_edge);
    // Estimate the inverse maps at the intermediate time using both
    // directions. A disagreement limits how far thin features can drift.
    float4 flow = (motion.sample(linearTap,(float2(origin)+clamp(uv,.013,.987))/12,level(0))*255-128)/576;
    float2 delta = (flow.xy*(1-t)-flow.zw*t);
    float2 a = clamp(uv-t*delta,.006,.994), b = clamp(uv+(1-t)*delta,.006,.994);
    float2 at = (float2(origin)+a)/12, bt = (originB+b)/12;
    float radius = mix(volume.sample(linearTap,at,level(0)).r,volume.sample(linearTap,bt,level(0)).r,t);
    uint prev = uint(f.screen.z);
    float2 exitUV = (float2(prev%12,prev/12)+clamp(uv,.008,.992))/12;
    if(f.screen.w>0) radius = mix(radius,volume.sample(linearTap,exitUV,level(0)).r,f.screen.w);
    float2 head = uv-f.joints.xy, joint = uv-f.joints.zw;
    float skull = field(head*float2(6,7));
    float pinion = field((joint+float2(.16,.22))*float2(3.9,4));
    float paw = field((joint-float2(.13,.19))*float2(5,6));
    float tail = field((uv-float2(.22,.60))*float2(4.9,3));
    float ridge = dot(float4(skull,pinion,paw,tail),f.bend)+skull*5+paw*3-tail*4;
    // Expose the rounded cross section on the way through a turn.
    float profile = f.rotation.w, around = 1-profile*profile;
    // Taper the two surfaces to a shared silhouette. At grazing angles
    // pull pigment from just inside the contour to cover the exposed rim.
    float seal = smoothstep(.055,.38,radius);
    float z = ridge*profile + (side==0 ? 1 : -1)*radius*(17+around*12)*mix(1.0,seal,saturate(around*2.5));
    if (around>.01 && radius<.42) {
        float2 h = float2(1./768,0);
        float2 d = float2(volume.sample(linearTap,at+h,level(0)).r-volume.sample(linearTap,at-h,level(0)).r,
                          volume.sample(linearTap,at+h.yx,level(0)).r-volume.sample(linearTap,at-h.yx,level(0)).r);
        float2 inset = d*(.031*saturate(around*2.5)*(1-seal));
        at += inset; bt += inset;
    }
    // The neck takes the bend first, while the rear follows the old path.
    float twist = f.sweep.x*(smoothstep(.18,.83,uv.x)-.46)*1.8;
    float2 xy = (uv-.5)*float2(1,-1);
    xy += skull*(turn(head,f.pivot.y)-head)*float2(1,-1);
    xy.y += f.pivot.z*skull + f.pivot.x*xy.y;
    xy.x += f.pivot.w*pinion;
    xy.y += tail*f.ripple.x + pinion*f.ripple.y + skull*f.ripple.w;
    xy.x += paw*f.ripple.z - tail*f.ripple.z*.44;
    xy.y += paw*abs(f.ripple.z)*.55;
    float3 p = float3(xy*f.cell.w,z);
    p.xz = turn(p.xz,-f.rotation.x-twist);
    p.yz = turn(p.yz,f.rotation.y);
    p.xy = turn(p.xy,f.rotation.z);

    p.xy += f.cell.yz;
    V v;
    v.p=p;
    v.clip=float4((p.xy-f.crop.xy)*f.screen.x/f.crop.zw*2-1,.5-p.z/400,1);
    v.uv=at; v.nextUV=bt; v.exitUV=exitUV;
    return v;
}
fragment float4 paint(V v [[stage_in]], constant Frame &f [[buffer(0)]],texture2d<float> art [[texture(0)]]) {
    constexpr sampler tex(filter::linear,mip_filter::linear,address::clamp_to_edge);
    float t=fract(f.cell.x);
    float4 a=art.sample(tex,v.uv), b=art.sample(tex,v.nextUV);
    float conf=smoothstep(.16,.72,abs(a.a-b.a));
    float4 c=mix(a,b,mix(t,smoothstep(.32,.68,t),conf));
    if(f.screen.w>0) c=mix(c,art.sample(tex,v.exitUV),f.screen.w);
    float3 normal = normalize(cross(dfdx(v.p),dfdy(v.p)));
    if (normal.z<0) normal=-normal;
    float edgeOn = 1-f.rotation.w*f.rotation.w;
    if (edgeOn>.04 && c.a>.18) {
        float coverage=mix(c.a,1.0,smoothstep(.04,.4,edgeOn)*smoothstep(.18,.52,c.a));
        c*=coverage/c.a;
    }
    float light=dot(normal,float3(-.43,.58,.69));
    float gleam=pow(saturate(dot(normal,float3(-.32,.29,.90))),15.0);
    float luma=dot(c.rgb,float3(.3,.59,.11))/max(c.a,.001);
    float3 col=c.rgb;
    col=mix(col,f.dye.rgb*c.a*(.52+luma),.58*f.dye.w);
    col=mix(col,f.trim.rgb*c.a,.47*f.trim.w*(1-smoothstep(.12,.56,luma)));
    col=mix(col,f.accent.rgb*c.a,.58*f.accent.w*smoothstep(.54,.93,luma));
    col=mix(col,f.glint.rgb*c.a,.70*f.glint.w*gleam);
    col=col*(.88+.175*light)+c.a*.04*gleam;
    if(f.edge.w>0) {
        float rim = 0;
        for(int j=0;j<8;j++) {
            float a = float(j)*.78539816;
            rim=max(rim,art.sample(tex,v.uv+float2(cos(a),sin(a))*f.edge.w*.0017).a);
        }
        col+=f.edge.rgb*rim*(1-c.a);
        c.a+=rim*(1-c.a);
    }
    if(c.a < .002+.26*(1-f.rotation.w*f.rotation.w)) discard_fragment();
    return float4(min(col,c.aaa),c.a);
}
vertex float4 floorVertex(uint i [[vertex_id]]) {
    return float4(i==2 ? 3 : -1,i==1 ? 3 : -1,.98,1);
}
fragment float4 floorShadow(float4 p [[position]], constant Frame &f [[buffer(0)]]) {
    float2 q=float2(p.x,f.crop.w-p.y)/f.screen.x+f.crop.xy;
    float r=length((q-float2(121,56))/float2(51,13));
    return float4(0,0,0,.15*f.screen.y*(1-smoothstep(0.0,1.0,r)));
}
"""

// Geometry and texture storage are shared by consecutive frames. A down
// event changes the frame uniform only, even during an interrupted action.
final class PaintedRenderer {
    private let device: MTLDevice
    private let surface, shadow: MTLRenderPipelineState
    private let depth: MTLDepthStencilState
    private let indices: MTLBuffer
    private var depthTex, art, volume, motion: MTLTexture?
    private var current: House?
    // Only the offline motion reel alternates all nine textures every frame.
    private var reel: [House:(MTLTexture,MTLTexture,MTLTexture)] = [:]

    init(_ d: MTLDevice) {
        device = d
        do {
            let lib = try d.makeLibrary(source:paintedShader,options:nil)
            func pipe(_ vs: String, _ fs: String) throws -> MTLRenderPipelineState {
                let p = MTLRenderPipelineDescriptor()
                p.vertexFunction = lib.makeFunction(name:vs)
                p.fragmentFunction = lib.makeFunction(name:fs)
                p.colorAttachments[0].pixelFormat = .bgra8Unorm
                p.depthAttachmentPixelFormat = .depth32Float
                return try d.makeRenderPipelineState(descriptor:p)
            }
            surface = try pipe("shell","paint")
            shadow = try pipe("floorVertex","floorShadow")
        } catch { fatalError("Painted surface shader: \(error)") }
        let z = MTLDepthStencilDescriptor()
        z.depthCompareFunction = .less
        z.isDepthWriteEnabled = true
        depth = d.makeDepthStencilState(descriptor:z)!
        var grid: [UInt16] = []
        for j in 0..<63 {
            for k in 0..<63 {
                let a = UInt16(j*64+k), b = a+1
                grid.append(contentsOf:[a,b,a+64,b,b+64,a+64])
            }
        }
        indices = d.makeBuffer(bytes:grid,length:grid.count*2,options:.storageModeShared)!
    }

    private func load(_ house: House, _ cb: MTLCommandBuffer) -> Bool {
        if house == current { return true }
        if let pair = reel[house] {
            (art,volume,motion) = pair
            current = house
            return true
        }
        guard let url = house.resource("webp"), let path = house.resource("volume"),
              let src = CGImageSourceCreateWithURL(url as CFURL,nil),
              let image = CGImageSourceCreateImageAtIndex(src,0,nil),
              image.width == 3456, image.height == 3456,
              let flow = house.resource("flow"), let vectors = try? Data(contentsOf:flow), vectors.count == 480*480*4,
              let map = try? Data(contentsOf:path), map.count == 768*768 else { return false }
        let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:3456,height:3456,mipmapped:true)
        td.usage = .shaderRead
        let vd = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.r8Unorm,width:768,height:768,mipmapped:false)
        vd.usage = .shaderRead
        let md = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:480,height:480,mipmapped:false)
        md.usage = .shaderRead
        guard let field = device.makeTexture(descriptor:md), let tex = device.makeTexture(descriptor:td), let shape = device.makeTexture(descriptor:vd),
              let c = CGContext(data:nil,width:3456,height:3456,bitsPerComponent:8,bytesPerRow:3456*4,
                                space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = c.data, let b = cb.makeBlitCommandEncoder() else { return false }
        c.draw(image,in:CGRect(x:0,y:0,width:3456,height:3456))
        tex.replace(region:MTLRegionMake2D(0,0,3456,3456),mipmapLevel:0,withBytes:data,bytesPerRow:3456*4)
        map.withUnsafeBytes { shape.replace(region:MTLRegionMake2D(0,0,768,768),mipmapLevel:0,
                                           withBytes:$0.baseAddress!,bytesPerRow:768) }
        vectors.withUnsafeBytes { field.replace(region:MTLRegionMake2D(0,0,480,480),mipmapLevel:0,
                                                withBytes:$0.baseAddress!,bytesPerRow:480*4) }
        motion = field
        b.generateMipmaps(for:tex)
        b.endEncoding()
        art = tex; volume = shape; current = house
        if Bundle.main.bundleIdentifier == nil && ProcessInfo.processInfo.environment["CATCURSOR_REEL"] == "1" {
            reel[house] = (tex,shape,field)
        }
        return true
    }

    func encode(_ p: PaintedPose, _ cb: MTLCommandBuffer, _ tex: MTLTexture, _ scale: Float, _ offset: V2) -> Bool {
        guard load(p.house,cb) else { return false }
        if depthTex?.width != tex.width || depthTex?.height != tex.height {
            let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.depth32Float,width:tex.width,height:tex.height,mipmapped:false)
            td.storageMode = .private; td.usage = .renderTarget
            depthTex = device.makeTexture(descriptor:td)
        }
        guard depthTex != nil else { return false }
        let rp = MTLRenderPassDescriptor()
        let c = rp.colorAttachments[0]!
        c.texture = tex; c.loadAction = .clear; c.storeAction = .store
        c.clearColor = MTLClearColorMake(0,0,0,0)
        rp.depthAttachment.texture = depthTex
        rp.depthAttachment.clearDepth = 1
        rp.depthAttachment.loadAction = .clear; rp.depthAttachment.storeAction = .dontCare
        guard let e = cb.makeRenderCommandEncoder(descriptor:rp) else { return false }
        let controls = p.track + [P4(offset.x,offset.y,Float(tex.width),Float(tex.height)),
                                   P4(scale,p.shadow,p.previous,p.dissolve),p.dye,p.trim,p.accent,p.glint,p.edge,P4(p.curl,0,0,0)]
        controls.withUnsafeBytes {
            e.setVertexBytes($0.baseAddress!,length:$0.count,index:0)
            e.setFragmentBytes($0.baseAddress!,length:$0.count,index:0)
        }
        e.setDepthStencilState(depth)
        e.setRenderPipelineState(shadow)
        e.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
        e.setRenderPipelineState(surface)
        e.setVertexTexture(volume,index:0)
        e.setVertexTexture(motion,index:1)
        e.setFragmentTexture(art,index:0)
        e.drawIndexedPrimitives(type:.triangle,indexCount:indices.length/2,indexType:.uint16,
                                indexBuffer:indices,indexBufferOffset:0,instanceCount:2)
        e.endEncoding()
        return true
    }
}
