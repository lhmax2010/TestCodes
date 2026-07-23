; ModuleID = 'docs/test_logs/phase_1_resident_final2/cases/r_coverage.c'
source_filename = "docs/test_logs/phase_1_resident_final2/cases/r_coverage.c"
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-linux-gnu"

$f.c99if = comdat any

$__covrec_B671664347FFF5B2u = comdat any

$__covrec_CC914F75DD4CA18Fu = comdat any

$__profc_g = comdat nodeduplicate

$__profc_f = comdat any

@__covrec_B671664347FFF5B2u = linkonce_odr hidden constant <{ i64, i32, i64, i64, [9 x i8] }> <{ i64 -5300342847281564238, i32 9, i64 24, i64 3021153208571972304, [9 x i8] c"\01\01\00\01\01\02\0E\00\1E" }>, section "__llvm_covfun", comdat, align 8
@__covrec_CC914F75DD4CA18Fu = linkonce_odr hidden constant <{ i64, i32, i64, i64, [9 x i8] }> <{ i64 -3706093650706652785, i32 9, i64 24, i64 3021153208571972304, [9 x i8] c"\01\01\00\01\01\01\15\00&" }>, section "__llvm_covfun", comdat, align 8
@__llvm_coverage_mapping = private constant { { i32, i32, i32, i32 }, [108 x i8] } { { i32, i32, i32, i32 } { i32 0, i32 108, i32 0, i32 6 }, [108 x i8] c"\02uix\DA\0D\CBA\0A\021\0C\05\D0\1B\19t\A7;\99\95'p\19B\FA\9D\16\DB\FE\D2\94\C1\E3;\DB\07\EF!\99\0D\B2\C8\EA\D9J\97\84\03\95\A3\A1/y\BEtc\1B6K\14v\D9\98\F0\D37\E77\869\EE\89\1E\B2\10K+\F7\90\91-\A0W\9D\88\92\CE\AE\9F\D2\AD\DE\C4O\0E\99\EA<0m\C7\C5\FFK\97,\C9" }, section "__llvm_covmap", align 8
@__profc_g = private global [1 x i64] zeroinitializer, section "__llvm_prf_cnts", comdat, align 8
@__profd_g = private global { i64, i64, i64, i64, ptr, ptr, i32, [3 x i16], i32 } { i64 -5300342847281564238, i64 24, i64 sub (i64 ptrtoint (ptr @__profc_g to i64), i64 ptrtoint (ptr @__profd_g to i64)), i64 0, ptr null, ptr null, i32 1, [3 x i16] zeroinitializer, i32 0 }, section "__llvm_prf_data", comdat($__profc_g), align 8
@__profc_f = linkonce_odr hidden global [1 x i64] zeroinitializer, section "__llvm_prf_cnts", comdat, align 8
@__profd_f = private global { i64, i64, i64, i64, ptr, ptr, i32, [3 x i16], i32 } { i64 -3706093650706652785, i64 24, i64 sub (i64 ptrtoint (ptr @__profc_f to i64), i64 ptrtoint (ptr @__profd_f to i64)), i64 0, ptr null, ptr null, i32 1, [3 x i16] zeroinitializer, i32 0 }, section "__llvm_prf_data", comdat($__profc_f), align 8
@__llvm_prf_nm = private constant [13 x i8] c"\03\0Bx\DAKgL\03\00\01\A0\00\CF", section "__llvm_prf_names", align 1
@llvm.compiler.used = appending global [2 x ptr] [ptr @__profd_g, ptr @__profd_f], section "llvm.metadata"
@llvm.used = appending global [4 x ptr] [ptr @__covrec_B671664347FFF5B2u, ptr @__covrec_CC914F75DD4CA18Fu, ptr @__llvm_coverage_mapping, ptr @__llvm_prf_nm], section "llvm.metadata"

; Function Attrs: noinline nounwind optnone uwtable
define dso_local i32 @g(i32 noundef %x) #0 {
entry:
  %x.addr = alloca i32, align 4
  store i32 %x, ptr %x.addr, align 4
  %pgocount = load i64, ptr @__profc_g, align 8
  %0 = add i64 %pgocount, 1
  store i64 %0, ptr @__profc_g, align 8
  %1 = load i32, ptr %x.addr, align 4
  %call = call i32 @f.c99if(i32 noundef %1)
  ret i32 %call
}

; Function Attrs: nounwind
declare void @llvm.instrprof.increment(ptr, i64, i32, i32) #1

; Function Attrs: noinline nounwind optnone uwtable
define linkonce_odr hidden i32 @f.c99if(i32 noundef %x) #0 comdat {
entry:
  %x.addr = alloca i32, align 4
  store i32 %x, ptr %x.addr, align 4
  %pgocount = load i64, ptr @__profc_f, align 8
  %0 = add i64 %pgocount, 1
  store i64 %0, ptr @__profc_f, align 8
  %1 = load i32, ptr %x.addr, align 4
  %add = add nsw i32 %1, 1
  ret i32 %add
}

attributes #0 = { noinline nounwind optnone uwtable "frame-pointer"="all" "min-legal-vector-width"="0" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "target-cpu"="x86-64" "target-features"="+cmov,+cx8,+fxsr,+mmx,+sse,+sse2,+x87" "tune-cpu"="generic" }
attributes #1 = { nounwind }

!llvm.module.flags = !{!0, !1, !2, !3, !4, !5}
!llvm.ident = !{!6}

!0 = !{i32 2, !"EnableValueProfiling", i32 0}
!1 = !{i32 1, !"wchar_size", i32 4}
!2 = !{i32 8, !"PIC Level", i32 2}
!3 = !{i32 7, !"PIE Level", i32 2}
!4 = !{i32 7, !"uwtable", i32 2}
!5 = !{i32 7, !"frame-pointer", i32 2}
!6 = !{!"clang version 21.1.1 (git://review.tizen.org/git/platform/upstream/llvm 157ff194b1acebec5a9ca7bb3af66c3c45d11847)"}
