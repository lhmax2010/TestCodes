; ModuleID = '/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r4-address-matrix/c.clang_fulllto.start.o'
source_filename = "/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r4-address-matrix/cases/c.start.c"
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-linux-gnu"

; Function Attrs: noinline nounwind optnone
define void @_start() #0 {
entry:
  %code = alloca i32, align 4
  %call = call i32 @call_a()
  %call1 = call ptr @addr_b()
  %cmp = icmp ne ptr %call1, null
  %conv = zext i1 %cmp to i32
  %add = add nsw i32 %call, %conv
  store i32 %add, ptr %code, align 4
  %0 = load i32, ptr %code, align 4
  call void asm sideeffect "mov $$60, %eax\0A\09syscall", "{di},~{rax},~{rcx},~{r11},~{memory},~{dirflag},~{fpsr},~{flags}"(i32 %0) #2, !srcloc !6
  unreachable
}

declare i32 @call_a() #1

declare ptr @addr_b() #1

attributes #0 = { noinline nounwind optnone "frame-pointer"="all" "min-legal-vector-width"="0" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "target-cpu"="x86-64" "target-features"="+cmov,+cx8,+fxsr,+mmx,+sse,+sse2,+x87" "tune-cpu"="generic" }
attributes #1 = { "frame-pointer"="all" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "target-cpu"="x86-64" "target-features"="+cmov,+cx8,+fxsr,+mmx,+sse,+sse2,+x87" "tune-cpu"="generic" }
attributes #2 = { nounwind }

!llvm.module.flags = !{!0, !1, !2, !3, !4}
!llvm.ident = !{!5}

!0 = !{i32 1, !"wchar_size", i32 4}
!1 = !{i32 8, !"PIC Level", i32 2}
!2 = !{i32 7, !"frame-pointer", i32 2}
!3 = !{i32 1, !"ThinLTO", i32 0}
!4 = !{i32 1, !"EnableSplitLTOUnit", i32 1}
!5 = !{!"clang version 21.1.1 (git://review.tizen.org/git/platform/upstream/llvm 157ff194b1acebec5a9ca7bb3af66c3c45d11847)"}
!6 = !{i64 134, i64 151}

^0 = module: (path: "/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r4-address-matrix/c.clang_fulllto.start.o", hash: (0, 0, 0, 0, 0))
^1 = gv: (name: "call_a") ; guid = 7553626939437852507
^2 = gv: (name: "_start", summaries: (function: (module: ^0, flags: (linkage: external, visibility: default, notEligibleToImport: 1, live: 0, dsoLocal: 0, canAutoHide: 0, importType: definition), insts: 10, funcFlags: (readNone: 0, readOnly: 0, noRecurse: 0, returnDoesNotAlias: 0, noInline: 1, alwaysInline: 0, noUnwind: 1, mayThrow: 0, hasUnknownCall: 1, mustBeUnreachable: 1), calls: ((callee: ^1), (callee: ^3))))) ; guid = 9315384113491396937
^3 = gv: (name: "addr_b") ; guid = 11654880508741387093
^4 = flags: 8
^5 = blockcount: 0
