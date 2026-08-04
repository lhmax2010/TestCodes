; ModuleID = '/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r7-release-finalization/cases/mutual_static.c'
source_filename = "/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r7-release-finalization/cases/mutual_static.c"
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-linux-gnu"

$f.c99if = comdat any

; Function Attrs: nofree noinline nosync nounwind memory(none) uwtable
define dso_local i32 @call(i32 noundef %n) local_unnamed_addr #0 {
entry:
  %call = tail call i32 @f.c99if(i32 noundef %n)
  ret i32 %call
}

; Function Attrs: nofree noinline nosync nounwind memory(none) uwtable
define linkonce_odr hidden i32 @f.c99if(i32 noundef %n) local_unnamed_addr #0 comdat {
entry:
  %cmp = icmp sgt i32 %n, 0
  br i1 %cmp, label %cond.true, label %cond.end

cond.true:                                        ; preds = %entry
  %sub = add nsw i32 %n, -1
  %call = tail call fastcc i32 @helper(i32 noundef %sub)
  br label %cond.end

cond.end:                                         ; preds = %entry, %cond.true
  %cond = phi i32 [ %call, %cond.true ], [ 1, %entry ]
  ret i32 %cond
}

; Function Attrs: nofree noinline nosync nounwind memory(none) uwtable
define internal fastcc i32 @helper(i32 noundef range(i32 0, 2147483647) %n) unnamed_addr #0 {
entry:
  %cmp.not = icmp eq i32 %n, 0
  br i1 %cmp.not, label %cond.end, label %cond.true

cond.true:                                        ; preds = %entry
  %sub = add nsw i32 %n, -1
  %call = tail call i32 @f.c99if(i32 noundef %sub)
  br label %cond.end

cond.end:                                         ; preds = %entry, %cond.true
  %cond = phi i32 [ %call, %cond.true ], [ 2, %entry ]
  ret i32 %cond
}

attributes #0 = { nofree noinline nosync nounwind memory(none) uwtable "min-legal-vector-width"="0" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "target-cpu"="x86-64" "target-features"="+cmov,+cx8,+fxsr,+mmx,+sse,+sse2,+x87" "tune-cpu"="generic" }

!llvm.module.flags = !{!0, !1, !2, !3}
!llvm.ident = !{!4}

!0 = !{i32 1, !"wchar_size", i32 4}
!1 = !{i32 8, !"PIC Level", i32 2}
!2 = !{i32 7, !"PIE Level", i32 2}
!3 = !{i32 7, !"uwtable", i32 2}
!4 = !{!"clang version 21.1.1 (git://review.tizen.org/git/platform/upstream/llvm 157ff194b1acebec5a9ca7bb3af66c3c45d11847)"}
