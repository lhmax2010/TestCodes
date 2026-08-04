; ModuleID = '/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r7-release-finalization/cases/coverage_candidate.c'
source_filename = "/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace/tests/results/r7-release-finalization/cases/coverage_candidate.c"
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-linux-gnu"

$f.c99if = comdat any

$__covrec_58A28E9A67E9B953u = comdat any

$__covrec_CC914F75DD4CA18Fu = comdat any

$__profc_call = comdat nodeduplicate

$__profc_f = comdat any

@__covrec_58A28E9A67E9B953u = linkonce_odr hidden constant <{ i64, i32, i64, i64, [9 x i8] }> <{ i64 6386824015384262995, i32 9, i64 24, i64 -2728462007017211918, [9 x i8] c"\01\01\00\01\01\02\11\00!" }>, section "__llvm_covfun", comdat, align 8
@__covrec_CC914F75DD4CA18Fu = linkonce_odr hidden constant <{ i64, i32, i64, i64, [42 x i8] }> <{ i64 -3706093650706652785, i32 42, i64 99164, i64 -2728462007017211918, [42 x i8] c"\01\01\01\01\05\06\01\01\15\002\01\00\1E\00# \05\02\00\1E\00#\05\00%\00\A6\80\80\80\08\05\00&\00+\02\00.\00/" }>, section "__llvm_covfun", comdat, align 8
@__llvm_coverage_mapping = private constant { { i32, i32, i32, i32 }, [123 x i8] } { { i32, i32, i32, i32 } { i32 0, i32 123, i32 0, i32 6 }, [123 x i8] c"\02\BF\01wx\DA\A5\CB1\0E\C20\0CF\E1\13\15\8F\DD\90\10\13\EA\01\18#\CB\F9\A1\16I\1C\C5\A6\03\0BW\A7=\03\D3\93>\E9\9Di\B5\0A\0A\B3\22+k\A3\8C\0D\C5zE\0B\BA\DC\D2\D5j\E7\A1\AE\D6h\D1\AA;d\A4\BB\8D\97w\16|\FF\DB)\E0\E14\E0\EFrt\9E\06\0A\D81=\B4q\D1\0F\C7q\CA.Nb\1B\06?\91\84[\D6\CC\81\93\FC\00pdIp" }, section "__llvm_covmap", align 8
@__profc_call = private global [1 x i64] zeroinitializer, section "__llvm_prf_cnts", comdat, align 8
@__profd_call = private global { i64, i64, i64, i64, ptr, ptr, i32, [3 x i16], i32 } { i64 6386824015384262995, i64 24, i64 sub (i64 ptrtoint (ptr @__profc_call to i64), i64 ptrtoint (ptr @__profd_call to i64)), i64 0, ptr null, ptr null, i32 1, [3 x i16] zeroinitializer, i32 0 }, section "__llvm_prf_data", comdat($__profc_call), align 8
@__profc_f = linkonce_odr hidden global [2 x i64] zeroinitializer, section "__llvm_prf_cnts", comdat, align 8
@__profd_f = private global { i64, i64, i64, i64, ptr, ptr, i32, [3 x i16], i32 } { i64 -3706093650706652785, i64 99164, i64 sub (i64 ptrtoint (ptr @__profc_f to i64), i64 ptrtoint (ptr @__profd_f to i64)), i64 0, ptr null, ptr null, i32 2, [3 x i16] zeroinitializer, i32 0 }, section "__llvm_prf_data", comdat($__profc_f), align 8
@__llvm_prf_nm = private constant [16 x i8] c"\06\0Ex\DAKN\CC\C9aL\03\00\07\99\02\04", section "__llvm_prf_names", align 1
@llvm.compiler.used = appending global [2 x ptr] [ptr @__profd_call, ptr @__profd_f], section "llvm.metadata"
@llvm.used = appending global [4 x ptr] [ptr @__covrec_58A28E9A67E9B953u, ptr @__covrec_CC914F75DD4CA18Fu, ptr @__llvm_coverage_mapping, ptr @__llvm_prf_nm], section "llvm.metadata"

; Function Attrs: noinline nounwind optnone uwtable
define dso_local i32 @call(i32 noundef %n) #0 {
entry:
  %n.addr = alloca i32, align 4
  store i32 %n, ptr %n.addr, align 4
  %pgocount = load i64, ptr @__profc_call, align 8
  %0 = add i64 %pgocount, 1
  store i64 %0, ptr @__profc_call, align 8
  %1 = load i32, ptr %n.addr, align 4
  %call = call i32 @f.c99if(i32 noundef %1)
  ret i32 %call
}

; Function Attrs: nounwind
declare void @llvm.instrprof.increment(ptr, i64, i32, i32) #1

; Function Attrs: noinline nounwind optnone uwtable
define linkonce_odr hidden i32 @f.c99if(i32 noundef %n) #0 comdat {
entry:
  %n.addr = alloca i32, align 4
  store i32 %n, ptr %n.addr, align 4
  %pgocount = load i64, ptr @__profc_f, align 8
  %0 = add i64 %pgocount, 1
  store i64 %0, ptr @__profc_f, align 8
  %1 = load i32, ptr %n.addr, align 4
  %cmp = icmp sgt i32 %1, 0
  br i1 %cmp, label %cond.true, label %cond.false

cond.true:                                        ; preds = %entry
  %pgocount1 = load i64, ptr getelementptr inbounds ([2 x i64], ptr @__profc_f, i32 0, i32 1), align 8
  %2 = add i64 %pgocount1, 1
  store i64 %2, ptr getelementptr inbounds ([2 x i64], ptr @__profc_f, i32 0, i32 1), align 8
  %3 = load i32, ptr %n.addr, align 4
  %add = add nsw i32 %3, 1
  br label %cond.end

cond.false:                                       ; preds = %entry
  br label %cond.end

cond.end:                                         ; preds = %cond.false, %cond.true
  %cond = phi i32 [ %add, %cond.true ], [ 1, %cond.false ]
  ret i32 %cond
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
