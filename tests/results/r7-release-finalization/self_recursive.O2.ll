; ModuleID = '/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r7-release-finalization/cases/self_recursive.c'
source_filename = "/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r7-release-finalization/cases/self_recursive.c"
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-linux-gnu"

$f.c99if = comdat any

; Function Attrs: noinline nounwind uwtable
define dso_local i32 @call(i32 noundef %n) local_unnamed_addr #0 {
entry:
  %call = tail call i32 @f.c99if(i32 noundef %n)
  ret i32 %call
}

; Function Attrs: noinline nounwind uwtable
define linkonce_odr hidden i32 @f.c99if(i32 noundef %n) local_unnamed_addr #0 comdat {
entry:
  %cmp3 = icmp sgt i32 %n, 0
  br i1 %cmp3, label %cond.true.preheader, label %cond.end

cond.true.preheader:                              ; preds = %entry
  %0 = add nsw i32 %n, -1
  %1 = mul i32 %0, %0
  %2 = add i32 %n, %1
  %3 = zext nneg i32 %0 to i33
  %4 = add nsw i32 %n, -2
  %5 = zext i32 %4 to i33
  %6 = mul i33 %3, %5
  %7 = lshr i33 %6, 1
  %8 = trunc nuw i33 %7 to i32
  %9 = sub i32 %2, %8
  br label %cond.end

cond.end:                                         ; preds = %cond.true.preheader, %entry
  %accumulator.tr.lcssa = phi i32 [ 0, %entry ], [ %9, %cond.true.preheader ]
  ret i32 %accumulator.tr.lcssa
}

attributes #0 = { noinline nounwind uwtable "min-legal-vector-width"="0" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "target-cpu"="x86-64" "target-features"="+cmov,+cx8,+fxsr,+mmx,+sse,+sse2,+x87" "tune-cpu"="generic" }

!llvm.module.flags = !{!0, !1, !2, !3}
!llvm.ident = !{!4}

!0 = !{i32 1, !"wchar_size", i32 4}
!1 = !{i32 8, !"PIC Level", i32 2}
!2 = !{i32 7, !"PIE Level", i32 2}
!3 = !{i32 7, !"uwtable", i32 2}
!4 = !{!"clang version 21.1.1 (git://review.tizen.org/git/platform/upstream/llvm 157ff194b1acebec5a9ca7bb3af66c3c45d11847)"}
