; ModuleID = '/home/toolchain/development/AI_Comparision/Codex_Workspace/docs/test_logs/phase_4_rpm_resident_review_fix/cases/r_mutual.c'
source_filename = "/home/toolchain/development/AI_Comparision/Codex_Workspace/docs/test_logs/phase_4_rpm_resident_review_fix/cases/r_mutual.c"
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-linux-gnu"

$f.c99if = comdat any

; Function Attrs: nofree noinline nosync nounwind memory(none) uwtable
define dso_local i32 @g() local_unnamed_addr #0 {
  %1 = tail call i32 @f.c99if(i32 noundef 4)
  ret i32 %1
}

; Function Attrs: nofree noinline nosync nounwind memory(none) uwtable
define linkonce_odr hidden i32 @f.c99if(i32 noundef %0) local_unnamed_addr #0 comdat {
  %2 = icmp eq i32 %0, 0
  br i1 %2, label %6, label %3

3:                                                ; preds = %1
  %4 = add nsw i32 %0, -1
  %5 = tail call fastcc i32 @helper(i32 noundef %4)
  br label %6

6:                                                ; preds = %1, %3
  %7 = phi i32 [ %5, %3 ], [ 1, %1 ]
  ret i32 %7
}

; Function Attrs: nofree noinline nosync nounwind memory(none) uwtable
define internal fastcc i32 @helper(i32 noundef range(i32 0, -1) %0) unnamed_addr #0 {
  %2 = icmp eq i32 %0, 0
  br i1 %2, label %6, label %3

3:                                                ; preds = %1
  %4 = add nsw i32 %0, -1
  %5 = tail call i32 @f.c99if(i32 noundef %4)
  br label %6

6:                                                ; preds = %1, %3
  %7 = phi i32 [ %5, %3 ], [ 2, %1 ]
  ret i32 %7
}

attributes #0 = { nofree noinline nosync nounwind memory(none) uwtable "min-legal-vector-width"="0" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "target-cpu"="x86-64" "target-features"="+cmov,+cx8,+fxsr,+mmx,+sse,+sse2,+x87" "tune-cpu"="generic" }

!llvm.module.flags = !{!0, !1, !2, !3}
!llvm.ident = !{!4}

!0 = !{i32 1, !"wchar_size", i32 4}
!1 = !{i32 8, !"PIC Level", i32 2}
!2 = !{i32 7, !"PIE Level", i32 2}
!3 = !{i32 7, !"uwtable", i32 2}
!4 = !{!"clang version 21.1.1"}
