import SceneKit
import simd

// For static, single-atlas, unlit scenery only. Bake the final *placed* geometry
// (including author pivots, centering and handedness). Keep animated characters,
// junction exits, particles and obstacle models in their original hierarchies.
@MainActor enum RunStaticMesh {
    private struct Vertex { var x,y,z,u,v: Float }

    static func batch(_ root: SCNNode) -> SCNNode {
        var verts: [Vertex] = [], indices: [UInt32] = []
        var material: SCNMaterial?, valid = true
        root.enumerateChildNodes { node, stop in
            guard let g = node.geometry else { return }
            guard let p = g.sources(for:.vertex).first, let uv = g.sources(for:.texcoord).first,
                  p.usesFloatComponents, uv.usesFloatComponents, p.bytesPerComponent == 4, uv.bytesPerComponent == 4,
                  p.componentsPerVector == 3, uv.componentsPerVector == 2, uv.vectorCount == p.vectorCount,
                  g.elementCount == 1, let e = g.elements.first, e.primitiveType == .triangles,
                  [1,2,4].contains(e.bytesPerIndex), e.data.count >= e.primitiveCount*3*e.bytesPerIndex else {
                valid=false;stop.pointee=true;return
            }
            let transform=node.simdConvertTransform(matrix_identity_float4x4,to:root)
            let start=UInt32(verts.count)
            p.data.withUnsafeBytes { points in uv.data.withUnsafeBytes { coords in
                for i in 0..<p.vectorCount {
                    let a=p.dataOffset+i*p.dataStride, b=uv.dataOffset+i*uv.dataStride
                    let xyz=transform*SIMD4<Float>(points.loadUnaligned(fromByteOffset:a,as:Float.self),points.loadUnaligned(fromByteOffset:a+4,as:Float.self),points.loadUnaligned(fromByteOffset:a+8,as:Float.self),1)
                    verts.append(Vertex(x:xyz.x,y:xyz.y,z:xyz.z,u:coords.loadUnaligned(fromByteOffset:b,as:Float.self),v:coords.loadUnaligned(fromByteOffset:b+4,as:Float.self)))
                }
            } }
            e.data.withUnsafeBytes { bytes in
                for i in 0..<(e.primitiveCount*3) {
                    let index: UInt32
                    switch e.bytesPerIndex {
                    case 1: index=UInt32(bytes[i])
                    case 2: index=UInt32(bytes.loadUnaligned(fromByteOffset:i*2,as:UInt16.self))
                    default: index=bytes.loadUnaligned(fromByteOffset:i*4,as:UInt32.self)
                    }
                    indices.append(start+index)
                }
            }
            material=g.firstMaterial
        }
        guard valid, !indices.isEmpty, let material else { return root }
        let data=verts.withUnsafeBytes { Data($0) }, stride=MemoryLayout<Vertex>.stride
        let positions=SCNGeometrySource(data:data,semantic:.vertex,vectorCount:verts.count,usesFloatComponents:true,componentsPerVector:3,bytesPerComponent:4,dataOffset:0,dataStride:stride)
        let coords=SCNGeometrySource(data:data,semantic:.texcoord,vectorCount:verts.count,usesFloatComponents:true,componentsPerVector:2,bytesPerComponent:4,dataOffset:12,dataStride:stride)
        let element=SCNGeometryElement(indices:indices,primitiveType:.triangles)
        let geometry=SCNGeometry(sources:[positions,coords],elements:[element]); geometry.materials=[material]
        return SCNNode(geometry:geometry)
    }
}
