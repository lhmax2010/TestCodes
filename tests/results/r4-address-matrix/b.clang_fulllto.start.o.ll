; ModuleID = '/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r4-address-matrix/b.clang_fulllto.start.o'
source_filename = "/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r4-address-matrix/cases/b.start.c"
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-linux-gnu"

; Function Attrs: noinline nounwind optnone
define void @_start() #0 {
entry:
  %code = alloca i32, align 4
  store i32 0, ptr %code, align 4
  %call = call i32 @call_r5()
  %cmp = icmp eq i32 %call, 11
  br i1 %cmp, label %if.then, label %if.end

if.then:                                          ; preds = %entry
  %0 = load i32, ptr %code, align 4
  %or = or i32 %0, 1
  store i32 %or, ptr %code, align 4
  br label %if.end

if.end:                                           ; preds = %if.then, %entry
  %call1 = call i32 @call_r3()
  %cmp2 = icmp eq i32 %call1, 22
  br i1 %cmp2, label %if.then3, label %if.end5

if.then3:                                         ; preds = %if.end
  %1 = load i32, ptr %code, align 4
  %or4 = or i32 %1, 2
  store i32 %or4, ptr %code, align 4
  br label %if.end5

if.end5:                                          ; preds = %if.then3, %if.end
  %call6 = call ptr @addr_r3()
  %cmp7 = icmp eq ptr %call6, @f
  br i1 %cmp7, label %if.then8, label %if.end10

if.then8:                                         ; preds = %if.end5
  %2 = load i32, ptr %code, align 4
  %or9 = or i32 %2, 4
  store i32 %or9, ptr %code, align 4
  br label %if.end10

if.end10:                                         ; preds = %if.then8, %if.end5
  %3 = load i32, ptr %code, align 4
  call void asm sideeffect "mov $$60, %eax\0A\09syscall", "{di},~{rax},~{rcx},~{r11},~{memory},~{dirflag},~{fpsr},~{flags}"(i32 %3) #2, !srcloc !6
  unreachable
}

declare i32 @call_r5() #1

declare i32 @call_r3() #1

declare ptr @addr_r3() #1

declare i32 @f() #1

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
!6 = !{i64 267, i64 284}

^0 = module: (path: "/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r4-address-matrix/b.clang_fulllto.start.o", hash: (0, 0, 0, 0, 0))
^1 = gv: (name: "_start", summaries: (function: (module: ^0, flags: (linkage: external, visibility: default, notEligibleToImport: 1, live: 0, dsoLocal: 0, canAutoHide: 0, importType: definition), insts: 26, funcFlags: (readNone: 0, readOnly: 0, noRecurse: 0, returnDoesNotAlias: 0, noInline: 1, alwaysInline: 0, noUnwind: 1, mayThrow: 0, hasUnknownCall: 1, mustBeUnreachable: 0), calls: ((callee: ^2), (callee: ^5), (callee: ^4)), refs: (^3)))) ; guid = 9315384113491396937
^2 = gv: (name: "call_r5") ; guid = 9762057393276723618
^3 = gv: (name: "f") ; guid = 14740650423002898831
^4 = gv: (name: "addr_r3") ; guid = 15559856488696701475
^5 = gv: (name: "call_r3") ; guid = 17835023213312809480
^6 = flags: 8
^7 = blockcount: 0
