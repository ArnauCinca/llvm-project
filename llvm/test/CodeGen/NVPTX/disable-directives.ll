; RUN: llc -mcpu=sm_90 -mattr=+ptx90 %s -o - | FileCheck %s --check-prefix=DEFAULT
; RUN: llc -mcpu=sm_90 -mattr=+ptx90 -nvptx-disable-directives %s -o - | FileCheck %s --check-prefix=ALL
; RUN: llc -mcpu=sm_90 -mattr=+ptx90 -nvptx-disable-directives=all %s -o - | FileCheck %s --check-prefix=ALL
; RUN: llc -mcpu=sm_90 -mattr=+ptx90 -nvptx-disable-directives='.maxntid, minnctapersm,maxnreg,maxclusterrank,abi_preserve,pragma' %s -o - | FileCheck %s --check-prefix=SELECT --implicit-check-not=.maxntid --implicit-check-not=.minnctapersm --implicit-check-not=.maxnreg --implicit-check-not=.maxclusterrank --implicit-check-not='.abi_preserve ' --implicit-check-not=.pragma
; RUN: not llc -nvptx-disable-directives=all,unknown %s -o /dev/null 2>&1 | FileCheck %s --check-prefix=UNKNOWN
; RUN: not llc -nvptx-disable-directives= %s -o /dev/null 2>&1 | FileCheck %s --check-prefix=EMPTY
; RUN: not llc -nvptx-disable-directives=' ' %s -o /dev/null 2>&1 | FileCheck %s --check-prefix=EMPTY
; RUN: not llc -nvptx-disable-directives=reqntid, %s -o /dev/null 2>&1 | FileCheck %s --check-prefix=EMPTY

target triple = "nvptx64-nvidia-cuda"

; ALL: .version
; ALL-NOT: .maxntid
; ALL-NOT: .reqntid
; ALL-NOT: .minnctapersm
; ALL-NOT: .maxnreg
; ALL-NOT: .maxclusterrank
; ALL-NOT: .explicitcluster
; ALL-NOT: .reqnctapercluster
; ALL-NOT: .abi_preserve
; ALL-NOT: .noreturn
; ALL-NOT: .pragma

; DEFAULT-DAG: .noreturn
; DEFAULT-DAG: .abi_preserve 8
; DEFAULT-DAG: .abi_preserve_control 2
; DEFAULT-LABEL: .visible .entry bounded(
; DEFAULT: .maxntid 128
; DEFAULT: .minnctapersm 2
; DEFAULT: .maxnreg 32
; DEFAULT: .maxclusterrank 8
; DEFAULT: .pragma "nounroll";
; SELECT-DAG: .noreturn
; SELECT-DAG: .abi_preserve_control 2
define ptx_kernel void @bounded(i32 %n) "nvvm.maxntid"="128" "nvvm.minctasm"="2" "nvvm.maxnreg"="32" "nvvm.maxclusterrank"="8" {
entry:
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %next, %loop ]
  call void @work()
  %next = add i32 %i, 1
  %continue = icmp ult i32 %next, %n
  br i1 %continue, label %loop, label %exit, !llvm.loop !0
exit:
  ret void
}

; DEFAULT-LABEL: .visible .entry clustered(
; DEFAULT: .reqntid 128
; DEFAULT: .explicitcluster
; DEFAULT: .reqnctapercluster 2, 1, 1
; SELECT-LABEL: .visible .entry clustered(
; SELECT: .reqntid 128
; SELECT: .explicitcluster
; SELECT: .reqnctapercluster 2, 1, 1
define ptx_kernel void @clustered() "nvvm.reqntid"="128" "nvvm.cluster_dim"="2,1,1" {
  call void @stop()
  unreachable
}

; Function declarations and indirect-call prototypes must both be filtered.
declare void @work() "nvvm.abi_preserve"="8" "nvvm.abi_preserve_control"="2"
declare void @stop() noreturn

; DEFAULT-LABEL: .visible .func indirect(
; DEFAULT: .callprototype
; DEFAULT-NEXT: .abi_preserve 8
; DEFAULT-NEXT: .abi_preserve_control 2
; SELECT-LABEL: .visible .func indirect(
; SELECT: .callprototype
; SELECT-NEXT: .abi_preserve_control 2
define void @indirect(ptr %callee) {
  call void %callee() "nvvm.abi_preserve"="8" "nvvm.abi_preserve_control"="2"
  ret void
}

!0 = distinct !{!0, !1}
!1 = !{!"llvm.loop.unroll.disable"}

; UNKNOWN: -nvptx-disable-directives: unknown directive 'unknown'
; EMPTY: -nvptx-disable-directives: empty directive name
