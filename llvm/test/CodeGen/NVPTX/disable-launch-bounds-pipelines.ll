; RUN: opt -S -passes='default<O0>' -nvptx-disable-launch-bounds %s | FileCheck %s --check-prefix=IR --implicit-check-not='"nvvm.reqntid"' --implicit-check-not='"nvvm.maxntid"'
; RUN: opt -S -passes='default<O2>' -nvptx-disable-launch-bounds %s | FileCheck %s --check-prefix=IR --implicit-check-not='"nvvm.reqntid"' --implicit-check-not='"nvvm.maxntid"'
; RUN: opt -S -passes='lto<O2>' -nvptx-disable-launch-bounds %s | FileCheck %s --check-prefix=IR --implicit-check-not='"nvvm.reqntid"' --implicit-check-not='"nvvm.maxntid"'
; RUN: opt -S -passes='thinlto<O2>' -nvptx-disable-launch-bounds %s | FileCheck %s --check-prefix=IR --implicit-check-not='"nvvm.reqntid"' --implicit-check-not='"nvvm.maxntid"'
; RUN: llc -O0 -nvptx-disable-launch-bounds %s -o - | FileCheck %s --check-prefix=PTX --implicit-check-not=.reqntid --implicit-check-not=.maxntid --implicit-check-not=.maxclusterrank
; RUN: llc -O2 -nvptx-disable-launch-bounds %s -o - | FileCheck %s --check-prefix=PTX --implicit-check-not=.reqntid --implicit-check-not=.maxntid --implicit-check-not=.maxclusterrank
; RUN: llc -enable-new-pm -O0 -nvptx-disable-launch-bounds %s -o - | FileCheck %s --check-prefix=PTX --implicit-check-not=.reqntid --implicit-check-not=.maxntid --implicit-check-not=.maxclusterrank
; RUN: llc -enable-new-pm -O2 -nvptx-disable-launch-bounds %s -o - | FileCheck %s --check-prefix=PTX --implicit-check-not=.reqntid --implicit-check-not=.maxntid --implicit-check-not=.maxclusterrank
; RUN: opt -S -passes=nvptx-disable-launch-bounds -nvptx-disable-launch-bounds=' nvvm.reqntid, maxntid,reqntid ' %s | FileCheck %s --check-prefix=IR --implicit-check-not='"nvvm.reqntid"' --implicit-check-not='"nvvm.maxntid"'

target triple = "nvptx64-nvidia-cuda"

; Required removal must also run on optnone functions. The legacy annotations
; must be upgraded and then removed, leaving unrelated attributes intact.
; IR-LABEL: define ptx_kernel void @kernel(
; IR: [[N:%.*]] = call i32 @llvm.nvvm.read.ptx.sreg.ntid.x()
; IR: store i32 [[N]],
; IR: "nvvm.maxnreg"="32"
; PTX-LABEL: .visible .entry kernel(
; PTX: .maxnreg 32
; PTX: mov.u32 {{.*}}, %ntid.x;
define ptx_kernel void @kernel(ptr addrspace(1) %out) noinline optnone "nvvm.maxnreg"="32" {
  %n = call i32 @llvm.nvvm.read.ptx.sreg.ntid.x()
  store i32 %n, ptr addrspace(1) %out
  ret void
}

declare i32 @llvm.nvvm.read.ptx.sreg.ntid.x()

!nvvm.annotations = !{!0, !1}
!0 = !{ptr @kernel, !"reqntidx", i32 128}
!1 = !{ptr @kernel, !"maxntidx", i32 128}

; Codegen introduces new launch bounds on the generated init kernel. The
; option must remove those as well.
@llvm.global_ctors = appending global [1 x { i32, ptr, ptr }] [{ i32, ptr, ptr } { i32 65535, ptr @init, ptr null }]
define internal void @init() {
  call void @external_init()
  ret void
}
declare void @external_init()
; PTX: .entry nvptx$device$init(
