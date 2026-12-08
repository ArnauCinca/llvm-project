; RUN: split-file %s %t
; RUN: not opt -disable-output -passes='default<O2>' -nvptx-disable-launch-bounds=unknown %t/empty.ll 2>&1 | FileCheck %s --check-prefix=UNKNOWN
; RUN: not llc -nvptx-disable-launch-bounds=all,unknown %t/empty.ll -o /dev/null 2>&1 | FileCheck %s --check-prefix=UNKNOWN
; RUN: not opt -disable-output -passes='default<O0>' -nvptx-disable-launch-bounds= %t/empty.ll 2>&1 | FileCheck %s --check-prefix=EMPTY
; RUN: not opt -disable-output -passes='default<O0>' -nvptx-disable-launch-bounds=' ' %t/empty.ll 2>&1 | FileCheck %s --check-prefix=EMPTY
; RUN: not opt -disable-output -passes='default<O2>' -nvptx-disable-launch-bounds=reqntid, %t/empty.ll 2>&1 | FileCheck %s --check-prefix=EMPTY
; RUN: not opt -disable-output -passes='default<O2>' -nvptx-disable-launch-bounds=reqntid %t/cluster.ll 2>&1 | FileCheck %s --check-prefix=REQ
; RUN: not llc -nvptx-disable-launch-bounds=reqntid -nvptx-disable-directives %t/cluster.ll -o /dev/null 2>&1 | FileCheck %s --check-prefix=REQ
; RUN: not llc -nvptx-disable-launch-bounds=cluster_dim %t/cluster.ll -o /dev/null 2>&1 | FileCheck %s --check-prefix=CLUSTER
; RUN: llc -mcpu=sm_90 -mattr=+ptx90 -nvptx-disable-launch-bounds=maxntid,maxclusterrank %t/cluster.ll -o - | FileCheck %s --check-prefix=KEEP
; RUN: not llc -mcpu=sm_90 -mattr=+ptx90 -nvptx-disable-directives=reqntid %t/cluster.ll -o /dev/null 2>&1 | FileCheck %s --check-prefix=EMIT-ERROR
; RUN: llc -mcpu=sm_90 -mattr=+ptx90 -nvptx-disable-directives %t/cluster.ll -o - | FileCheck %s --check-prefix=EMIT-ALL --implicit-check-not=.reqntid --implicit-check-not=.reqnctapercluster --implicit-check-not=.blocksareclusters

; UNKNOWN: -nvptx-disable-launch-bounds: unknown attribute 'unknown'
; EMPTY: -nvptx-disable-launch-bounds: empty attribute name
; REQ: -nvptx-disable-launch-bounds: cannot remove 'nvvm.reqntid' from function 'kernel' with nvvm.blocksareclusters
; CLUSTER: -nvptx-disable-launch-bounds: cannot remove 'nvvm.cluster_dim' from function 'kernel' with nvvm.blocksareclusters
; KEEP: .reqntid 128
; KEEP: .reqnctapercluster 2, 1, 1
; KEEP: .blocksareclusters
; EMIT-ERROR: cannot emit .blocksareclusters when .reqntid or .reqnctapercluster is disabled
; EMIT-ALL: .visible .entry kernel(

;--- empty.ll
target triple = "nvptx64-nvidia-cuda"

;--- cluster.ll
target triple = "nvptx64-nvidia-cuda"
define ptx_kernel void @kernel() "nvvm.reqntid"="128" "nvvm.cluster_dim"="2,1,1" "nvvm.blocksareclusters" "target-cpu"="sm_90" "target-features"="+ptx90" {
  ret void
}
