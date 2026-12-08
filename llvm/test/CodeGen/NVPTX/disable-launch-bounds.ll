; RUN: opt -S -passes='default<O2>' %s | FileCheck %s --check-prefix=BOUND
; RUN: opt -S -passes='nvptx-disable-launch-bounds,default<O2>' %s | FileCheck %s --check-prefix=BOUND
; RUN: opt -S -passes='default<O2>' -nvptx-disable-directives=reqntid %s | FileCheck %s --check-prefix=BOUND
; RUN: opt -S -passes='default<O2>' -nvptx-disable-launch-bounds=reqntid %s | FileCheck %s --check-prefix=REQ
; RUN: opt -S -passes='default<O2>' -nvptx-disable-launch-bounds=nvvm.reqntid %s | FileCheck %s --check-prefix=REQ
; RUN: opt -S -passes='default<O2>' -nvptx-disable-launch-bounds=maxntid,cluster_dim,nvvm.maxclusterrank %s | FileCheck %s --check-prefix=OTHER
; RUN: opt -S -passes='default<O2>' -nvptx-disable-launch-bounds %s | FileCheck %s --check-prefix=ALL --implicit-check-not='"nvvm.'
; RUN: opt -S -passes='default<O2>' -nvptx-disable-launch-bounds=all %s | FileCheck %s --check-prefix=ALL --implicit-check-not='"nvvm.'
; RUN: opt -S -passes='nvptx-disable-launch-bounds,nvptx-disable-launch-bounds,function(nvvm-intr-range,instcombine)' -nvptx-disable-launch-bounds=all %s | FileCheck %s --check-prefix=ALL --implicit-check-not='"nvvm.'
; RUN: opt -S -passes='default<O2>' %s | llc -mcpu=sm_90 -nvptx-disable-directives=reqntid | FileCheck %s --check-prefix=EMIT
; RUN: opt -S -passes='default<O2>' -nvptx-disable-launch-bounds=reqntid %s | llc -mcpu=sm_90 | FileCheck %s --check-prefix=EARLY
; RUN: opt -S -passes='default<O2>' -nvptx-disable-launch-bounds=reqntid %s | llc -mcpu=sm_90 -nvptx-disable-directives | FileCheck %s --check-prefix=EARLY

target triple = "nvptx64-nvidia-cuda"

; The printer-only option still permits this constant fold. Removing reqntid
; before range inference must keep the block dimension dynamic instead.
; BOUND-LABEL: define ptx_kernel void @required_size(
; BOUND: store i32 128,
; REQ-LABEL: define ptx_kernel void @required_size(
; REQ: [[N:%.*]] = {{.*}}call{{.*}} @llvm.nvvm.read.ptx.sreg.ntid.x()
; REQ: store i32 [[N]],
; OTHER-LABEL: define ptx_kernel void @required_size(
; OTHER: store i32 128,
; ALL-LABEL: define ptx_kernel void @required_size(
; ALL: [[N:%.*]] = {{.*}}call{{.*}} @llvm.nvvm.read.ptx.sreg.ntid.x()
; ALL: store i32 [[N]],
; EMIT-LABEL: .visible .entry required_size(
; EMIT-NOT: .reqntid
; EMIT-NOT: %ntid.x
; EMIT: st.global.b32 {{.*}}, 128;
; EMIT: ret;
; EARLY-LABEL: .visible .entry required_size(
; EARLY-NOT: .reqntid
; EARLY: mov.u32 {{.*}}, %ntid.x;
; EARLY: ret;
define ptx_kernel void @required_size(ptr addrspace(1) %out) "nvvm.reqntid"="128" {
  %n = call i32 @llvm.nvvm.read.ptx.sreg.ntid.x()
  store i32 %n, ptr addrspace(1) %out
  ret void
}

; Removing reqntid must not disable optimizations using maxntid in another
; kernel. Removing all bounds must retain the comparison.
; BOUND-LABEL: define ptx_kernel void @maximum_size(
; BOUND: store i32 1,
; REQ-LABEL: define ptx_kernel void @maximum_size(
; REQ: store i32 1,
; OTHER-LABEL: define ptx_kernel void @maximum_size(
; OTHER: [[T:%.*]] = {{.*}}call{{.*}} @llvm.nvvm.read.ptx.sreg.tid.x()
; OTHER: icmp{{( samesign)?}} ult i32 [[T]], 128
; ALL-LABEL: define ptx_kernel void @maximum_size(
; ALL: [[T:%.*]] = {{.*}}call{{.*}} @llvm.nvvm.read.ptx.sreg.tid.x()
; ALL: icmp{{( samesign)?}} ult i32 [[T]], 128
define ptx_kernel void @maximum_size(ptr addrspace(1) %out) "nvvm.maxntid"="128" {
  %t = call i32 @llvm.nvvm.read.ptx.sreg.tid.x()
  %within = icmp ult i32 %t, 128
  %v = zext i1 %within to i32
  store i32 %v, ptr addrspace(1) %out
  ret void
}

; BOUND-LABEL: define ptx_kernel void @cluster_size(
; BOUND: store i32 4,
; REQ-LABEL: define ptx_kernel void @cluster_size(
; REQ: store i32 4,
; OTHER-LABEL: define ptx_kernel void @cluster_size(
; OTHER: [[C:%.*]] = {{.*}}call{{.*}} @llvm.nvvm.read.ptx.sreg.cluster.nctaid.x()
; OTHER: store i32 [[C]],
; ALL-LABEL: define ptx_kernel void @cluster_size(
; ALL: [[C:%.*]] = {{.*}}call{{.*}} @llvm.nvvm.read.ptx.sreg.cluster.nctaid.x()
; ALL: store i32 [[C]],
define ptx_kernel void @cluster_size(ptr addrspace(1) %out) "nvvm.cluster_dim"="4,1,1" {
  %c = call i32 @llvm.nvvm.read.ptx.sreg.cluster.nctaid.x()
  store i32 %c, ptr addrspace(1) %out
  ret void
}

; BOUND-LABEL: define ptx_kernel void @maximum_cluster_size(
; BOUND: store i32 1,
; REQ-LABEL: define ptx_kernel void @maximum_cluster_size(
; REQ: store i32 1,
; OTHER-LABEL: define ptx_kernel void @maximum_cluster_size(
; OTHER: [[R:%.*]] = {{.*}}call{{.*}} @llvm.nvvm.read.ptx.sreg.cluster.ctarank()
; OTHER: icmp{{( samesign)?}} ult i32 [[R]], 8
; ALL-LABEL: define ptx_kernel void @maximum_cluster_size(
; ALL: [[R:%.*]] = {{.*}}call{{.*}} @llvm.nvvm.read.ptx.sreg.cluster.ctarank()
; ALL: icmp{{( samesign)?}} ult i32 [[R]], 8
define ptx_kernel void @maximum_cluster_size(ptr addrspace(1) %out) "nvvm.maxclusterrank"="8" {
  %r = call i32 @llvm.nvvm.read.ptx.sreg.cluster.ctarank()
  %within = icmp ult i32 %r, 8
  %v = zext i1 %within to i32
  store i32 %v, ptr addrspace(1) %out
  ret void
}

declare i32 @llvm.nvvm.read.ptx.sreg.ntid.x()
declare i32 @llvm.nvvm.read.ptx.sreg.tid.x()
declare i32 @llvm.nvvm.read.ptx.sreg.cluster.nctaid.x()
declare i32 @llvm.nvvm.read.ptx.sreg.cluster.ctarank()
