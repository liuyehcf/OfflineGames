import Foundation
import SceneKit
import simd
import UIKit

@MainActor final class RunGLBAsset {
    struct Accessor {
        var bytes:Data
        var count:Int
        var components:Int
        var type:Int
        var stride:Int
        var componentBytes:Int { type == 5120 || type == 5121 ? 1 : type == 5122 || type == 5123 ? 2 : 4 }
        func values(_ index:Int) -> [Float] {
            guard index >= 0,index < count else { return [] }
            return (0..<components).map { component in
                let offset=index*stride+component*componentBytes
                switch type {
                case 5126: return Float(bitPattern:read(offset,4))
                case 5123:return Float(read(offset,2))
                case 5121:return Float(read(offset,1))
                case 5125:return Float(read(offset,4))
                default:return 0
                }
            }
        }
        func read(_ offset:Int,_ length:Int) -> UInt32 {
            guard offset+length <= bytes.count else { return 0 }
            var value:UInt32=0;for i in 0..<length { value |= UInt32(bytes[offset+i]) << UInt32(i*8) };return value
        }
    }
    struct Channel { var node:Int;var path:String;var times:[Float];var values:[[Float]];var step:Bool }
    struct Clip { var duration:Float;var channels:[Channel] }
    let root=SCNNode()
    private(set) var nodes:[SCNNode]=[]
    private(set) var clips:[String:Clip]=[:]
    private var json:[String:Any]=[:]
    private var binary=Data()
    private var materials:[SCNMaterial]=[]
    private var accessors:[Accessor]=[]
    private let flipTextureCoordinates:Bool
    init?(name:String,flipTextureCoordinates:Bool=false) {
        self.flipTextureCoordinates=flipTextureCoordinates
        guard let url=Bundle.main.url(forResource:name,withExtension:"glb"),let data=try? Data(contentsOf:url),data.count>=28 else { return nil }
        func word(_ offset:Int)->Int { Int(data[offset]) | Int(data[offset+1])<<8 | Int(data[offset+2])<<16 | Int(data[offset+3])<<24 }
        guard word(0)==0x46546C67 else { return nil }
        var offset=12
        while offset+8<=data.count {
            let length=word(offset),type=word(offset+4);offset+=8
            guard offset+length<=data.count else { return nil }
            let chunk=data.subdata(in:offset..<offset+length)
            if type==0x4E4F534A { json=(try? JSONSerialization.jsonObject(with:chunk)) as? [String:Any] ?? [:] }
            if type==0x004E4942 { binary=chunk };offset+=length
        }
        build()
    }
    private func array(_ key:String)->[[String:Any]] { json[key] as? [[String:Any]] ?? [] }
    private func build() {
        let views=array("bufferViews")
        for a in array("accessors") {
            let type=a["componentType"] as? Int ?? 5126
            let components=["SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16][a["type"] as? String ?? ""] ?? 1
            let byteCount=type==5120 || type==5121 ? 1 : type==5122 || type==5123 ? 2 : 4
            let count=a["count"] as? Int ?? 0,viewIndex=a["bufferView"] as? Int ?? -1
            let v=views.indices.contains(viewIndex) ? views[viewIndex] : [:]
            let stride=v["byteStride"] as? Int ?? components*byteCount
            var bytes=Data(repeating:0,count:count*stride)
            if views.indices.contains(viewIndex) {
                let start=(v["byteOffset"] as? Int ?? 0)+(a["byteOffset"] as? Int ?? 0)
                let length=max(0,count-1)*stride+components*byteCount
                if start+length<=binary.count { bytes.replaceSubrange(0..<length,with:binary.subdata(in:start..<start+length)) }
            }
            if let sparse=a["sparse"] as? [String:Any],let indices=sparse["indices"] as? [String:Any],let values=sparse["values"] as? [String:Any],let iv=indices["bufferView"] as? Int,let vv=values["bufferView"] as? Int,views.indices.contains(iv),views.indices.contains(vv) {
                let indexBytes=indices["componentType"] as? Int == 5121 ? 1 : indices["componentType"] as? Int == 5123 ? 2 : 4
                let indexStart=(views[iv]["byteOffset"] as? Int ?? 0)+(indices["byteOffset"] as? Int ?? 0)
                let valueStart=(views[vv]["byteOffset"] as? Int ?? 0)+(values["byteOffset"] as? Int ?? 0)
                for item in 0..<(sparse["count"] as? Int ?? 0) {
                    var vertex=0
                    for k in 0..<indexBytes { vertex |= Int(binary[indexStart+item*indexBytes+k]) << (k*8) }
                    let offset=valueStart+item*components*byteCount,length=components*byteCount
                    if vertex<count,offset+length<=binary.count { bytes.replaceSubrange(vertex*stride..<vertex*stride+length,with:binary.subdata(in:offset..<offset+length)) }
                }
            }
            accessors.append(.init(bytes:bytes,count:count,components:components,type:type,stride:stride))
        }
        let images=array("images").map { image -> UIImage? in
            if let index=image["bufferView"] as? Int,views.indices.contains(index) {
                let view=views[index],start=view["byteOffset"] as? Int ?? 0,length=view["byteLength"] as? Int ?? 0
                guard start+length<=binary.count else { return nil };return UIImage(data:binary.subdata(in:start..<start+length))
            }
            if let uri=image["uri"] as? String { return UIImage(named:URL(fileURLWithPath:uri).lastPathComponent) };return nil
        }
        let textures=array("textures")
        for item in array("materials") {
            let material=SCNMaterial();material.name=item["name"] as? String
            material.lightingModel = .lambert;material.isDoubleSided=item["doubleSided"] as? Bool ?? false
            let pbr=item["pbrMetallicRoughness"] as? [String:Any] ?? [:]
            if let factor=pbr["baseColorFactor"] as? [Double],factor.count==4 { material.diffuse.contents=UIColor(red:factor[0],green:factor[1],blue:factor[2],alpha:factor[3]) }
            if let texture=pbr["baseColorTexture"] as? [String:Any],let index=texture["index"] as? Int,textures.indices.contains(index),let source=textures[index]["source"] as? Int,images.indices.contains(source),let image=images[source] { material.diffuse.contents=image }
            material.ambient.contents=UIColor.white;material.specular.contents=UIColor.black
            if item["alphaMode"] as? String == "BLEND" { material.transparencyMode = .aOne }
            if item["alphaMode"] as? String == "MASK" { material.transparencyMode = .aOne;material.writesToDepthBuffer=true }
            materials.append(material)
        }
        let definitions=array("nodes")
        nodes=definitions.map { item in
            let node=SCNNode();node.name=item["name"] as? String
            if let matrix=(item["matrix"] as? [NSNumber])?.map({ $0.floatValue }),matrix.count==16 { node.simdTransform=simd_float4x4(columns:(SIMD4(matrix[0],matrix[1],matrix[2],matrix[3]),SIMD4(matrix[4],matrix[5],matrix[6],matrix[7]),SIMD4(matrix[8],matrix[9],matrix[10],matrix[11]),SIMD4(matrix[12],matrix[13],matrix[14],matrix[15]))) }
            else {
                if let p=(item["translation"] as? [NSNumber])?.map({ $0.floatValue }),p.count==3 { node.simdPosition=SIMD3(p[0],p[1],p[2]) }
                if let q=(item["rotation"] as? [NSNumber])?.map({ $0.floatValue }),q.count==4 { node.simdOrientation=simd_quatf(vector:SIMD4(q[0],q[1],q[2],q[3])) }
                if let s=(item["scale"] as? [NSNumber])?.map({ $0.floatValue }),s.count==3 { node.simdScale=SIMD3(s[0],s[1],s[2]) }
            };return node
        }
        for (index,item) in definitions.enumerated() { for child in item["children"] as? [Int] ?? [] where nodes.indices.contains(child) { nodes[index].addChildNode(nodes[child]) } }
        for n in nodes where n.parent==nil { root.addChildNode(n) }
        let meshes=array("meshes"),skins=array("skins")
        for (index,item) in definitions.enumerated() {
            guard let meshIndex=item["mesh"] as? Int,meshes.indices.contains(meshIndex) else { continue }
            for primitive in meshes[meshIndex]["primitives"] as? [[String:Any]] ?? [] {
                let attributes=primitive["attributes"] as? [String:Int] ?? [:]
                var sources:[SCNGeometrySource]=[]
                for (key,semantic) in [("POSITION",SCNGeometrySource.Semantic.vertex),("NORMAL",.normal),("TEXCOORD_0",.texcoord),("TEXCOORD_1",.texcoord)] {
                    if let ai=attributes[key],accessors.indices.contains(ai) { sources.append(source(ai,semantic)) }
                }
                guard let indices=primitive["indices"] as? Int,accessors.indices.contains(indices),!sources.isEmpty else { continue }
                let a=accessors[indices]
                let element=SCNGeometryElement(data:a.bytes,primitiveType:.triangles,primitiveCount:a.count/3,bytesPerIndex:a.componentBytes)
                let geometry=SCNGeometry(sources:sources,elements:[element])
                if let mi=primitive["material"] as? Int,materials.indices.contains(mi) { geometry.materials=[materials[mi]] }
                let geometryNode=SCNNode(geometry:geometry);geometryNode.name=nodes[index].name.map { $0+".mesh" };nodes[index].addChildNode(geometryNode)
                if let si=item["skin"] as? Int,skins.indices.contains(si),let wi=attributes["WEIGHTS_0"],let ji=attributes["JOINTS_0"] {
                    let skin=skins[si],joints=skin["joints"] as? [Int] ?? []
                    var matrices:[NSValue]=[]
                    if let bi=skin["inverseBindMatrices"] as? Int,accessors.indices.contains(bi) {
                        let binds=accessors[bi]
                        for j in joints.indices {
                            let f=binds.values(j)
                            if f.count==16 { matrices.append(NSValue(scnMatrix4:SCNMatrix4(m11:f[0],m12:f[1],m13:f[2],m14:f[3],m21:f[4],m22:f[5],m23:f[6],m24:f[7],m31:f[8],m32:f[9],m33:f[10],m34:f[11],m41:f[12],m42:f[13],m43:f[14],m44:f[15]))) }
                        }
                    }
                    if matrices.count==joints.count {
                        geometryNode.skinner=SCNSkinner(baseGeometry:geometry,bones:joints.map { nodes[$0] },boneInverseBindTransforms:matrices,boneWeights:source(wi,.boneWeights),boneIndices:source(ji,.boneIndices))
                        if let skeleton=skin["skeleton"] as? Int,nodes.indices.contains(skeleton) { geometryNode.skinner?.skeleton=nodes[skeleton] }
                    }
                }
            }
        }
        for animation in array("animations") {
            let samplers=animation["samplers"] as? [[String:Any]] ?? []
            var channels:[Channel]=[],duration:Float=0
            for channel in animation["channels"] as? [[String:Any]] ?? [] {
                guard let si=channel["sampler"] as? Int,samplers.indices.contains(si),let target=channel["target"] as? [String:Any],let ni=target["node"] as? Int,let path=target["path"] as? String,let input=samplers[si]["input"] as? Int,let output=samplers[si]["output"] as? Int else { continue }
                let a=accessors[input],b=accessors[output],times=(0..<a.count).map { a.values($0)[0] }
                let cubic=samplers[si]["interpolation"] as? String == "CUBICSPLINE"
                let values=(0..<a.count).map { b.values(cubic ? $0*3+1 : $0) }
                duration=max(duration,times.last ?? 0)
                channels.append(.init(node:ni,path:path,times:times,values:values,step:samplers[si]["interpolation"] as? String == "STEP"))
            }
            clips[animation["name"] as? String ?? ""] = .init(duration:duration,channels:channels)
        }
    }
    private func source(_ index:Int,_ semantic:SCNGeometrySource.Semantic)->SCNGeometrySource {
        let a=accessors[index]
        if semantic == .texcoord && flipTextureCoordinates {
            var values:[Float]=[]
            for i in 0..<a.count {
                let uv=a.values(i);values.append(uv[0]);values.append(1-uv[1])
            }
            let data=values.withUnsafeBytes { Data($0) }
            return SCNGeometrySource(data:data,semantic:.texcoord,vectorCount:a.count,usesFloatComponents:true,componentsPerVector:2,bytesPerComponent:4,dataOffset:0,dataStride:8)
        }
        return SCNGeometrySource(data:a.bytes,semantic:semantic,vectorCount:a.count,usesFloatComponents:a.type==5126,componentsPerVector:a.components,bytesPerComponent:a.componentBytes,dataOffset:0,dataStride:a.stride)
    }
    func pose(_ name:String,time:Double,loop:Bool=true) {
        guard let clip=clips[name],clip.duration>0 else { return }
        let t=loop ? Float(time).truncatingRemainder(dividingBy:clip.duration) : min(clip.duration,Float(time))
        for c in clip.channels where !c.times.isEmpty && nodes.indices.contains(c.node) {
            var low=0,high=c.times.count-1
            while low<high { let middle=(low+high+1)/2;if c.times[middle]<=t { low=middle } else { high=middle-1 } }
            let next=min(low+1,c.times.count-1),factor=c.step || low==next ? Float(0) : max(0,min(1,(t-c.times[low])/max(0.00001,c.times[next]-c.times[low])))
            let a=c.values[low],b=c.values[next],node=nodes[c.node]
            guard a.count==b.count else { continue }
            if c.path=="rotation",a.count==4 { node.simdOrientation=simd_slerp(simd_quatf(vector:SIMD4(a[0],a[1],a[2],a[3])),simd_quatf(vector:SIMD4(b[0],b[1],b[2],b[3])),factor) }
            if c.path=="translation",a.count==3 { node.simdPosition=SIMD3(a[0],a[1],a[2])+(SIMD3(b[0],b[1],b[2])-SIMD3(a[0],a[1],a[2]))*factor }
            if c.path=="scale",a.count==3 { node.simdScale=SIMD3(a[0],a[1],a[2])+(SIMD3(b[0],b[1],b[2])-SIMD3(a[0],a[1],a[2]))*factor }
        }
    }
    func named(_ name:String)->SCNNode? { nodes.first { $0.name==name } }
    func overrideTexture(_ image:UIImage?,whereName predicate:(String)->Bool) {
        root.enumerateChildNodes { node,_ in
            guard predicate(node.name ?? "") else { return }
            for material in node.geometry?.materials ?? [] { if let image { material.diffuse.contents=image } }
        }
    }
}
