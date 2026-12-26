import AppKit
import Metal

private let paintedShader = """
#include <metal_stdlib>
using namespace metal;
struct Frame { float4 cell, rotation, bend, joints, pivot, contact, ripple, crop, screen, dye, trim, accent, glint, edge, sweep; };
struct V { float4 clip [[position]]; float3 p; float2 uv; float2 st; float2 lid; float2 eyeScale; float mask; float shade; };
static float2 turn(float2 p,float a) { return float2(dot(p,float2(cos(a),-sin(a))),dot(p,float2(sin(a),cos(a)))); }
static float radiusMap(texture2d<float> volume,float2 uv,int slot){
    constexpr sampler linearTap(filter::linear,address::clamp_to_edge);
    return volume.sample(linearTap,(clamp(uv,0.0,1.0)*63.0+float2(.5,.5+64*slot))/float2(64,384),level(0)).r;
}
vertex V shell(uint idx [[vertex_id]], uint inst [[instance_id]], constant Frame &f [[buffer(0)]],
               constant float4 *bone [[buffer(1)]],texture2d<float> volume [[texture(0)]]) {
    int id=int(idx), instance=int(inst), base=int(f.sweep.y);
    float2 uv=float2(id%48,id/48)/47;
    float4 rot=f.rotation,cell=f.cell;
    float2 eye=f.joints.zw;
    float3 softness=f.contact.xyw;
    float curl=f.sweep.x,squash=f.pivot.x,hit=f.contact.z;
    \(anatomyVertex.replacingOccurrences(of:"thickness(",with:"radiusMap(volume,"))
    V v;
    v.p=p; v.st=uv;
    v.lid=slot==0 ? (st-eye)/float2(.052,.045) : float2(5.);
    v.eyeScale=rect.zw*float2(.052,.045); v.mask=mask; v.shade=occlusion;
    v.clip=float4((p.xy-f.crop.xy)*f.screen.x/f.crop.zw*2-1,.5-p.z/400,1);
    v.uv=texUV;
    return v;
}
fragment float4 paint(V v [[stage_in]], constant Frame &f [[buffer(0)]],texture2d<float> art [[texture(0)]]) {
    constexpr sampler tex(filter::linear,mip_filter::linear,address::clamp_to_edge);
    if((v.mask==1 && v.st.x>.86 && v.st.y>.62)||(v.mask==2 && (v.st.y<.46 || (v.st.y<.57 && v.st.x>.42)))) discard_fragment();
    float4 c=art.sample(tex,v.uv);
    float shut=1.-saturate(f.ripple.y);
    if (dot(v.lid,v.lid)<1.) {
        float2 d=v.lid;
        float lid=(1.-smoothstep(.48,1.,length(d)))*shut;
        float4 brow=art.sample(tex,v.uv+float2(0.,(-1.05-d.y)*v.eyeScale.y));
        c=mix(c,brow,lid);
        c.rgb*=1.-.83*lid*(1.-smoothstep(.04,.23,abs(d.y-.24+.29*d.x*d.x)));
        float2 gaze=float2(.24*f.ripple.w,-.09);
        float4 iris=art.sample(tex,v.uv-gaze*v.eyeScale);
        c=mix(c,iris,(1.-smoothstep(.29,.72,length(d)))*(1.-shut));
        float2 spot=(d-gaze+float2(.12,.15))*3.75;
        c.rgb+=c.a*.65*f.ripple.z*(1.-shut)*exp(-dot(spot,spot));
    }
    if(c.a<.09) discard_fragment();
    float coverage = smoothstep(.08,.78,c.a);
    c*=coverage/c.a;
    float3 normal=normalize(cross(dfdx(v.p),dfdy(v.p)));
    if(normal.z<0) normal=-normal;
    float light=dot(normal,float3(-.49,.64,.59));
    float gleam=pow(saturate(dot(normal,float3(-.32,.38,.87))),17.0);
    float rim=pow(1.-saturate(normal.z),3.)*saturate(normal.y+.22);
    float ambient=.725+.0019*v.p.z-v.shade;
    float3 illumination=float3(ambient,ambient+.015,ambient+.045)+float3(.44,.41,.35)*max(0.,light);
    float luma=dot(c.rgb,float3(.3,.59,.11))/max(c.a,.001);
    float3 col=c.rgb;
    col=mix(col,f.dye.rgb*c.a*(.52+luma),.58*f.dye.w);
    col=mix(col,f.trim.rgb*c.a,.47*f.trim.w*(1-smoothstep(.12,.56,luma)));
    col=mix(col,f.accent.rgb*c.a,.58*f.accent.w*smoothstep(.54,.93,luma));
    col=mix(col,f.glint.rgb*c.a,.70*f.glint.w*gleam);
    col=col*illumination+c.a*(.085*gleam+.09*rim);
    if(f.edge.w>0) {
        float outline = 0;
        for(int j=0;j<8;j++) {
            float a = float(j)*.78539816;
            outline=max(outline,art.sample(tex,v.uv+float2(cos(a),sin(a))*f.edge.w*.0017).a);
        }
        col+=f.edge.rgb*outline*(1-c.a);
        c.a+=outline*(1-c.a);
    }

    return float4(min(col,c.aaa),c.a);
}
vertex float4 floorVertex(uint i [[vertex_id]]) {
    return float4(i==2 ? 3 : -1,i==1 ? 3 : -1,.98,1);
}
fragment float4 floorShadow(float4 p [[position]], constant Frame &f [[buffer(0)]]) {
    float2 q=float2(p.x,f.crop.w-p.y)/f.screen.x+f.crop.xy;
    float height=saturate((f.cell.z-92.)/57.);
    float2 center=float2(f.cell.y+5,57.);
    float2 d=(q-center)/float2(42.+16.*abs(cos(f.rotation.x)),10.+8.*height);
    return float4(0,0,0,(.22-.11*height)*f.screen.y*exp(-2.2*dot(d,d)));
}
"""

// Geometry and texture storage are shared by consecutive frames. A down
// event changes the frame uniform only, even during an interrupted action.
final class PaintedRenderer {
    private let device: MTLDevice
    private let surface, shadow: MTLRenderPipelineState
    private let depth: MTLDepthStencilState
    private let indices: MTLBuffer
    private var depthTex, art, volume: MTLTexture?
    private var rects = [P4]()
    private var current: House?
    // Only the offline motion reel alternates all nine textures every frame.
    private var reel: [House:(MTLTexture,MTLTexture,[P4])] = [:]

    init(_ d: MTLDevice) {
        device = d
        do {
            let lib = try d.makeLibrary(source:paintedShader,options:nil)
            func pipe(_ vs: String, _ fs: String) throws -> MTLRenderPipelineState {
                let p = MTLRenderPipelineDescriptor()
                p.vertexFunction = lib.makeFunction(name:vs)
                p.fragmentFunction = lib.makeFunction(name:fs)
                p.colorAttachments[0].pixelFormat = .bgra8Unorm
                let a = p.colorAttachments[0]!
                a.isBlendingEnabled = true
                a.sourceRGBBlendFactor = .one
                a.sourceAlphaBlendFactor = .one
                a.destinationRGBBlendFactor = .oneMinusSourceAlpha
                a.destinationAlphaBlendFactor = .oneMinusSourceAlpha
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
        for j in 0..<47 {
            for k in 0..<47 {
                let a = UInt16(j*48+k), b = a+1
                grid.append(contentsOf:[a,b,a+48,b,b+48,a+48])
            }
        }
        indices = d.makeBuffer(bytes:grid,length:grid.count*2,options:.storageModeShared)!
    }

    private func load(_ house: House, _ cb: MTLCommandBuffer) -> Bool {
        if house == current { return true }
        if let pair = reel[house] {
            (art,volume,rects) = pair
            current = house
            return true
        }
        guard let url = house.resource("webp",skin:true), let path = house.resource("mesh"),
              let src = CGImageSourceCreateWithURL(url as CFURL,nil),
              let image = CGImageSourceCreateImageAtIndex(src,0,nil),
              image.width == 1536, image.height == 1024,
              let map = try? Data(contentsOf:path), map.count == 24672 else { return false }
        let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:1536,height:1024,mipmapped:true)
        td.usage = .shaderRead
        let vd = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.r8Unorm,width:64,height:384,mipmapped:false)
        vd.usage = .shaderRead
        guard let tex = device.makeTexture(descriptor:td), let shape = device.makeTexture(descriptor:vd),
              let c = CGContext(data:nil,width:1536,height:1024,bitsPerComponent:8,bytesPerRow:1536*4,
                                space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = c.data, let b = cb.makeBlitCommandEncoder() else { return false }
        c.draw(image,in:CGRect(x:0,y:0,width:1536,height:1024))
        tex.replace(region:MTLRegionMake2D(0,0,1536,1024),mipmapLevel:0,withBytes:data,bytesPerRow:1536*4)
        map.withUnsafeBytes { bytes in
            rects = (0..<6).map { bytes.loadUnaligned(fromByteOffset:$0*16,as:P4.self) }
            shape.replace(region:MTLRegionMake2D(0,0,64,384),mipmapLevel:0,withBytes:bytes.baseAddress!+96,bytesPerRow:64)
        }
        b.generateMipmaps(for:tex)
        b.endEncoding()
        art = tex; volume = shape; current = house
        if Bundle.main.bundleIdentifier == nil && ProcessInfo.processInfo.environment["CATCURSOR_REEL"] == "1" {
            reel[house] = (tex,shape,rects)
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
                                   P4(scale,p.shadow,p.previous,p.dissolve),p.dye,p.trim,p.accent,p.glint,p.edge,P4(p.curl,Float(6+p.anatomy.parts.count),0,0)]
        controls.withUnsafeBytes {
            e.setVertexBytes($0.baseAddress!,length:$0.count,index:0)
            e.setFragmentBytes($0.baseAddress!,length:$0.count,index:0)
        }
        e.setDepthStencilState(depth)
        e.setRenderPipelineState(shadow)
        e.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
        e.setRenderPipelineState(surface)
        e.setVertexTexture(volume,index:0)
        let rig = rects+p.anatomy.parts+p.anatomy.spine
        rig.withUnsafeBytes { e.setVertexBytes($0.baseAddress!,length:$0.count,index:1) }
        e.setFragmentTexture(art,index:0)
        e.drawIndexedPrimitives(type:.triangle,indexCount:indices.length/2,indexType:.uint16,
                                indexBuffer:indices,indexBufferOffset:0,instanceCount:p.anatomy.count*2)
        e.endEncoding()
        return true
    }
}
