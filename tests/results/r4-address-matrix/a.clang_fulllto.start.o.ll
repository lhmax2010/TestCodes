; ModuleID = '/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r4-address-matrix/a.clang_fulllto.start.o'
source_filename = "/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r4-address-matrix/cases/a.start.c"
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-linux-gnu"

; Function Attrs: noinline nounwind optnone
define void @_start() #0 {
entry:
  %code = alloca i32, align 4
  store i32 0, ptr %code, align 4
  %call = call i32 @call_r5()
  %cmp = icmp eq i32 %call, 22
  br i1 %cmp, label %if.then, label %if.end

if.then:                                          ; preds = %entry
  %0 = load i32, ptr %code, align 4
  %or = or i32 %0, 1
  store i32 %or, ptr %code, align 4
  br label %if.end

if.end:                                           ; preds = %if.then, %entry
  %call1 = call ptr @addr_r5()
  %call2 = call ptr @addr_r3()
  %cmp3 = icmp eq ptr %call1, %call2
  br i1 %cmp3, label %if.then4, label %if.end6

if.then4:                                         ; preds = %if.end
  %1 = load i32, ptr %code, align 4
  %or5 = or i32 %1, 2
  store i32 %or5, ptr %code, align 4
  br label %if.end6

if.end6:                                          ; preds = %if.then4, %if.end
  %call7 = call ptr @addr_r5()
  %cmp8 = icmp eq ptr %call7, @f
  br i1 %cmp8, label %if.then9, label %if.end11

if.then9:                                         ; preds = %if.end6
  %2 = load i32, ptr %code, align 4
  %or10 = or i32 %2, 4
  store i32 %or10, ptr %code, align 4
  br label %if.end11

if.end11:                                         ; preds = %if.then9, %if.end6
  %call12 = call i32 @call_r3()
  %cmp13 = icmp eq i32 %call12, 22
  br i1 %cmp13, label %if.then14, label %if.end16

if.then14:                                        ; preds = %if.end11
  %3 = load i32, ptr %code, align 4
  %or15 = or i32 %3, 8
  store i32 %or15, ptr %code, align 4
  br label %if.end16

if.end16:                                         ; preds = %if.then14, %if.end11
  %4 = load i32, ptr %code, align 4
  call void asm sideeffect "mov $$60, %eax\0A\09syscall", "{di},~{rax},~{rcx},~{r11},~{memory},~{dirflag},~{fpsr},~{flags}"(i32 %4) #2, !srcloc !6
  unreachable
}

declare i32 @call_r5() #1

declare ptr @addr_r5() #1

declare ptr @addr_r3() #1

declare i32 @f() #1

declare i32 @call_r3() #1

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
!6 = !{i64 336, i64 353}

^0 = module: (path: "/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r4-address-matrix/a.clang_fulllto.start.o", hash: (0, 0, 0, 0, 0))
^1 = gv: (name: "_start", summaries: (function: (module: ^0, flags: (linkage: external, visibility: default, notEligibleToImport: 1, live: 0, dsoLocal: 0, canAutoHide: 0, importType: definition), insts: 34, funcFlags: (readNone: 0, readOnly: 0, noRecurse: 0, returnDoesNotAlias: 0, noInline: 1, alwaysInline: 0, noUnwind: 1, mayThrow: 0, hasUnknownCall: 1, mustBeUnreachable: 0), calls: ((callee: ^2), (callee: ^3), (callee: ^5), (callee: ^6)), refs: (^4)))) ; guid = 9315384113491396937
^2 = gv: (name: "call_r5") ; guid = 9762057393276723618
^3 = gv: (name: "addr_r5") ; guid = 12114415709958974964
^4 = gv: (name: "f") ; guid = 14740650423002898831
^5 = gv: (name: "addr_r3") ; guid = 15559856488696701475
^6 = gv: (name: "call_r3") ; guid = 17835023213312809480
^7 = flags: 8
^8 = blockcount: 0
