//===-- NVPTXDisableLaunchBounds.cpp - Remove selected launch bounds -------===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//
//
// Remove launch-bound attributes before optimizations derive assumptions from
// them. Unlike -nvptx-disable-directives, this changes the IR seen by LLVM as
// well as the directives subsequently emitted for ptxas.
//
//===----------------------------------------------------------------------===//

#include "NVPTX.h"
#include "NVPTXSubtarget.h"
#include "llvm/ADT/SmallVector.h"
#include "llvm/ADT/StringRef.h"
#include "llvm/ADT/StringSwitch.h"
#include "llvm/ADT/Twine.h"
#include "llvm/IR/Function.h"
#include "llvm/IR/Module.h"
#include "llvm/Pass.h"
#include "llvm/Support/ErrorHandling.h"
#include "llvm/Support/NVVMAttributes.h"

using namespace llvm;

static bool disableLaunchBounds(Module &M) {
  const auto &Value = getNVPTXOptions(M).disable_launch_bounds;
  if (!Value)
    return false;

  SmallVector<StringRef, 4> Names;
  Value->split(Names, ',', /*MaxSplit=*/-1, /*KeepEmpty=*/true);
  SmallVector<StringRef, 4> Attrs;
  for (StringRef Spelling : Names) {
    StringRef Name = Spelling.trim();
    if (Name.empty())
      reportFatalUsageError("-nvptx-disable-launch-bounds: empty attribute name");
    if (Name == "all") {
      Attrs.append({NVVMAttr::ReqNTID, NVVMAttr::MaxNTID, NVVMAttr::ClusterDim,
                    NVVMAttr::MaxClusterRank});
      continue;
    }
    Name.consume_front("nvvm.");
    StringRef Attr = StringSwitch<StringRef>(Name)
                         .Case("reqntid", NVVMAttr::ReqNTID)
                         .Case("maxntid", NVVMAttr::MaxNTID)
                         .Case("cluster_dim", NVVMAttr::ClusterDim)
                         .Case("maxclusterrank", NVVMAttr::MaxClusterRank)
                         .Default("");
    if (Attr.empty())
      reportFatalUsageError(
          Twine("-nvptx-disable-launch-bounds: unknown attribute '") +
          Spelling.trim() + "'");
    Attrs.push_back(Attr);
  }

  bool Changed = false;
  for (Function &F : M) {
    for (StringRef Attr : Attrs) {
      if (!F.hasFnAttribute(Attr))
        continue;
      // Removing either required dimension would leave an invalid launch
      // contract. Dropping blocksareclusters as well would change the meaning
      // of the host's launch configuration.
      if (F.hasFnAttribute(NVVMAttr::BlocksAreClusters) &&
          (Attr == NVVMAttr::ReqNTID || Attr == NVVMAttr::ClusterDim))
        reportFatalUsageError(
            Twine("-nvptx-disable-launch-bounds: cannot remove '") + Attr +
            "' from function '" + F.getName() +
            "' with nvvm.blocksareclusters");
      F.removeFnAttr(Attr);
      Changed = true;
    }
  }
  return Changed;
}

namespace {
class NVPTXDisableLaunchBoundsLegacyPass : public ModulePass {
public:
  static char ID;
  NVPTXDisableLaunchBoundsLegacyPass() : ModulePass(ID) {}

  bool runOnModule(Module &M) override { return disableLaunchBounds(M); }
};
} // namespace

char NVPTXDisableLaunchBoundsLegacyPass::ID = 0;

INITIALIZE_PASS(NVPTXDisableLaunchBoundsLegacyPass,
                "nvptx-disable-launch-bounds-legacy", "Remove NVPTX launch bounds",
                false, false)

ModulePass *llvm::createNVPTXDisableLaunchBoundsLegacyPass() {
  return new NVPTXDisableLaunchBoundsLegacyPass();
}

PreservedAnalyses
NVPTXDisableLaunchBoundsPass::run(Module &M, ModuleAnalysisManager &) {
  if (!disableLaunchBounds(M))
    return PreservedAnalyses::all();
  return PreservedAnalyses::none().preserveSet<CFGAnalyses>();
}
