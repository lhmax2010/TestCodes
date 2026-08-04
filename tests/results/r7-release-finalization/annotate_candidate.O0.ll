; ModuleID = '/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r7-release-finalization/cases/annotate_candidate.c'
source_filename = "/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r7-release-finalization/cases/annotate_candidate.c"
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-linux-gnu"

$f.c99if = comdat any

@.str = private unnamed_addr constant [13 x i8] c"r6-candidate\00", section "llvm.metadata"
@.str.1 = private unnamed_addr constant [128 x i8] c"/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r7-release-finalization/cases/annotate_candidate.c\00", section "llvm.metadata"
@llvm.global.annotations = appending global [1 x { ptr, ptr, ptr, i32, ptr }] [{ ptr, ptr, ptr, i32, ptr } { ptr @f.c99if, ptr @.str, ptr @.str.1, i32 1, ptr null }], section "llvm.metadata"

; Function Attrs: noinline nounwind optnone uwtable
define dso_local i32 @call(i32 noundef %n) #0 {
entry:
  %n.addr = alloca i32, align 4
  store i32 %n, ptr %n.addr, align 4
  %0 = load i32, ptr %n.addr, align 4
  %call = call i32 @f.c99if(i32 noundef %0)
  ret i32 %call
}

; Function Attrs: noinline nounwind optnone uwtable
define linkonce_odr hidden i32 @f.c99if(i32 noundef %n) #0 comdat {
entry:
  %n.addr = alloca i32, align 4
  store i32 %n, ptr %n.addr, align 4
  %0 = load i32, ptr %n.addr, align 4
  %add = add nsw i32 %0, 1
  ret i32 %add
}

attributes #0 = { noinline nounwind optnone uwtable "frame-pointer"="all" "min-legal-vector-width"="0" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "target-cpu"="x86-64" "target-features"="+cmov,+cx8,+fxsr,+mmx,+sse,+sse2,+x87" "tune-cpu"="generic" }

!llvm.module.flags = !{!0, !1, !2, !3, !4}
!llvm.ident = !{!5}

!0 = !{i32 1, !"wchar_size", i32 4}
!1 = !{i32 8, !"PIC Level", i32 2}
!2 = !{i32 7, !"PIE Level", i32 2}
!3 = !{i32 7, !"uwtable", i32 2}
!4 = !{i32 7, !"frame-pointer", i32 2}
!5 = !{!"clang version 21.1.1 (git://review.tizen.org/git/platform/upstream/llvm 157ff194b1acebec5a9ca7bb3af66c3c45d11847)"}
