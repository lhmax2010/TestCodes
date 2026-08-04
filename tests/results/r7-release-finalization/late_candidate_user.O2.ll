; ModuleID = '/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r7-release-finalization/cases/late_candidate_user.c'
source_filename = "/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r7-release-finalization/cases/late_candidate_user.c"
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-linux-gnu"

$b.c99if = comdat any

$a.c99if = comdat any

; Function Attrs: noinline nounwind uwtable
define dso_local i32 @call(i32 noundef %n) local_unnamed_addr #0 {
entry:
  %call = tail call i32 @b.c99if(i32 noundef %n)
  ret i32 %call
}

; Function Attrs: noinline nounwind uwtable
define linkonce_odr hidden i32 @b.c99if(i32 noundef %n) local_unnamed_addr #0 comdat {
entry:
  %call = tail call i32 @a.c99if(i32 noundef %n)
  %add = add nsw i32 %call, 2
  ret i32 %add
}

; Function Attrs: noinline nounwind uwtable
define linkonce_odr hidden i32 @a.c99if(i32 noundef %n) local_unnamed_addr #0 comdat {
entry:
  %add = add nsw i32 %n, 1
  ret i32 %add
}

attributes #0 = { noinline nounwind uwtable "min-legal-vector-width"="0" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "target-cpu"="x86-64" "target-features"="+cmov,+cx8,+fxsr,+mmx,+sse,+sse2,+x87" "tune-cpu"="generic" }

!llvm.module.flags = !{!0, !1, !2, !3}
!llvm.ident = !{!4}

!0 = !{i32 1, !"wchar_size", i32 4}
!1 = !{i32 8, !"PIC Level", i32 2}
!2 = !{i32 7, !"PIE Level", i32 2}
!3 = !{i32 7, !"uwtable", i32 2}
!4 = !{!"clang version 21.1.1 (git://review.tizen.org/git/platform/upstream/llvm 157ff194b1acebec5a9ca7bb3af66c3c45d11847)"}
