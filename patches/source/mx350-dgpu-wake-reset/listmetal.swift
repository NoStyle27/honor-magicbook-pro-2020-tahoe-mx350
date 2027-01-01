import Foundation
import Metal
let devs = MTLCopyAllDevices()
print("devices=\(devs.count)")
for (i,d) in devs.enumerated() { print("DEV[\(i)] \(d.name) headless=\(d.isHeadless)") }
if let nv = devs.first(where: { $0.name.contains("NVIDIA") }) {
 let src = "#include <metal_stdlib>\nusing namespace metal;\nkernel void k(device const float *a [[buffer(0)]], device float *c [[buffer(1)]], uint i [[thread_position_in_grid]]) { c[i] = a[i] * 3.0f + 7.0f; }"
 do { let lib=try nv.makeLibrary(source:src,options:nil); let fn=lib.makeFunction(name:"k")!; let p=try nv.makeComputePipelineState(function:fn); let q=nv.makeCommandQueue()!; let n=1_000_000; let a=nv.makeBuffer(length:n*4,options:.storageModeShared)!; let c=nv.makeBuffer(length:n*4,options:.storageModeShared)!; let pa=a.contents().bindMemory(to:Float.self,capacity:n); for i in 0..<n { pa[i]=Float(i%31) }; let cmd=q.makeCommandBuffer()!; let e=cmd.makeComputeCommandEncoder()!; e.setComputePipelineState(p); e.setBuffer(a,offset:0,index:0); e.setBuffer(c,offset:0,index:1); e.dispatchThreads(MTLSize(width:n,height:1,depth:1),threadsPerThreadgroup:MTLSize(width:p.threadExecutionWidth,height:1,depth:1)); e.endEncoding(); cmd.commit(); cmd.waitUntilCompleted(); let pc=c.contents().bindMemory(to:Float.self,capacity:n); print("NV compute status=\(cmd.status.rawValue) c[12345]=\(pc[12345]) expected=\(Float(12345%31)*3+7)") } catch { print("NV compute error:\(error)") }
}
