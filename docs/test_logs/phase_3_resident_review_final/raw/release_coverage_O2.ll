; ModuleID = 'docs/test_logs/phase_3_resident_review_final/cases/r_coverage.c'
source_filename = "docs/test_logs/phase_3_resident_review_final/cases/r_coverage.c"
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-linux-gnu"

$f.c99if = comdat any

$__covrec_B671664347FFF5B2u = comdat any

$__covrec_CC914F75DD4CA18Fu = comdat any

$__profc_g = comdat nodeduplicate

$__profc_f = comdat any

@__covrec_B671664347FFF5B2u = linkonce_odr hidden constant <{ i64, i32, i64, i64, [9 x i8] }> <{ i64 -5300342847281564238, i32 9, i64 24, i64 6124286161785593474, [9 x i8] c"\01\01\00\01\01\02\0E\00\1E" }>, section "__llvm_covfun", comdat, align 8
@__covrec_CC914F75DD4CA18Fu = linkonce_odr hidden constant <{ i64, i32, i64, i64, [9 x i8] }> <{ i64 -3706093650706652785, i32 9, i64 24, i64 6124286161785593474, [9 x i8] c"\01\01\00\01\01\01\15\00&" }>, section "__llvm_covfun", comdat, align 8
@__llvm_coverage_mapping = private constant { { i32, i32, i32, i32 }, [113 x i8] } { { i32, i32, i32, i32 } { i32 0, i32 113, i32 0, i32 6 }, [113 x i8] c"\02{nx\DA\0D\CB\B1\0EB!\0CF\E17\B2\83\9B\8B1w\F2\09\1C\9B\A6\FC^\1A\81\12J\D0\C7\97\ED$_\CE\8D\B2W\D0t/\9A\C5\1A%,\14\EF\15m\D2\E3\C9\87\D7.\C3\C2\BC\D1\E1\09?~\F9\F8D\17\C5=\B9\06M\C4\E4\E2gP\CF\12\E0+\0F\84\A5\BD\EFX\86/\BF\ADI!\DD\184X}a\C8\89\8B\FE\01n\B6/\90" }, section "__llvm_covmap", align 8
@__profc_g = private global [1 x i64] zeroinitializer, section "__llvm_prf_cnts", comdat, align 8
@__profd_g = private global { i64, i64, i64, i64, ptr, ptr, i32, [3 x i16], i32 } { i64 -5300342847281564238, i64 24, i64 sub (i64 ptrtoint (ptr @__profc_g to i64), i64 ptrtoint (ptr @__profd_g to i64)), i64 0, ptr null, ptr null, i32 1, [3 x i16] zeroinitializer, i32 0 }, section "__llvm_prf_data", comdat($__profc_g), align 8
@__profc_f = linkonce_odr hidden global [1 x i64] zeroinitializer, section "__llvm_prf_cnts", comdat, align 8
@__profd_f = private global { i64, i64, i64, i64, ptr, ptr, i32, [3 x i16], i32 } { i64 -3706093650706652785, i64 24, i64 sub (i64 ptrtoint (ptr @__profc_f to i64), i64 ptrtoint (ptr @__profd_f to i64)), i64 0, ptr null, ptr null, i32 1, [3 x i16] zeroinitializer, i32 0 }, section "__llvm_prf_data", comdat($__profc_f), align 8
@__llvm_prf_nm = private constant [13 x i8] c"\03\0Bx\DAKgL\03\00\01\A0\00\CF", section "__llvm_prf_names", align 1
@llvm.used = appending global [4 x ptr] [ptr @__covrec_B671664347FFF5B2u, ptr @__covrec_CC914F75DD4CA18Fu, ptr @__llvm_coverage_mapping, ptr @__llvm_prf_nm], section "llvm.metadata"
@llvm.compiler.used = appending global [2 x ptr] [ptr @__profd_f, ptr @__profd_g], section "llvm.metadata"

; Function Attrs: noinline nounwind uwtable
define dso_local i32 @g(i32 noundef %x) local_unnamed_addr #0 {
entry:
  %pgocount = load i64, ptr @__profc_g, align 8
  %0 = add i64 %pgocount, 1
  store i64 %0, ptr @__profc_g, align 8
  %call = tail call i32 @f.c99if(i32 noundef %x)
  ret i32 %call
}

; Function Attrs: noinline nounwind uwtable
define linkonce_odr hidden i32 @f.c99if(i32 noundef %x) local_unnamed_addr #0 comdat {
entry:
  %pgocount = load i64, ptr @__profc_f, align 8
  %0 = add i64 %pgocount, 1
  store i64 %0, ptr @__profc_f, align 8
  %add = add nsw i32 %x, 1
  ret i32 %add
}

attributes #0 = { noinline nounwind uwtable "min-legal-vector-width"="0" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "target-cpu"="x86-64" "target-features"="+cmov,+cx8,+fxsr,+mmx,+sse,+sse2,+x87" "tune-cpu"="generic" }

!llvm.module.flags = !{!0, !1, !2, !3, !4}
!llvm.ident = !{!5}

!0 = !{i32 2, !"EnableValueProfiling", i32 0}
!1 = !{i32 1, !"wchar_size", i32 4}
!2 = !{i32 8, !"PIC Level", i32 2}
!3 = !{i32 7, !"PIE Level", i32 2}
!4 = !{i32 7, !"uwtable", i32 2}
!5 = !{!"clang version 21.1.1 (git://review.tizen.org/git/platform/upstream/llvm 157ff194b1acebec5a9ca7bb3af66c3c45d11847)"}
