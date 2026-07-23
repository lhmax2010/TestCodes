#!/usr/bin/env bash
set -euo pipefail

# Portable, host-native resident regression for the Clang M1 phases.
# Every cell executes a compiler/linker command and keeps its raw output.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CLANG="${CLANG:-$ROOT/llvm-build/bin/clang}"
GCC="${GCC:-$ROOT/gcc-build-r6c/gcc/xgcc}"
GCC_BINDIR="${GCC_BINDIR:-$ROOT/gcc-build-r6c/gcc}"
GCC_SYSTEM_BINDIR="${GCC_SYSTEM_BINDIR:-/usr/lib/gcc/x86_64-linux-gnu/13}"
READELF="${READELF:-readelf}"
AR="${AR:-ar}"
OBJDUMP="${OBJDUMP:-objdump}"
OUT="${1:-$ROOT/docs/test_logs/resident-current}"
CASES="$OUT/cases"
RAW="$OUT/raw"

mkdir -p "$CASES" "$RAW"
: >"$OUT/commands.log"
: >"$OUT/failures.log"
: >"$OUT/assertion_trace.log"
exec 9>>"$OUT/assertion_trace.log"
export BASH_XTRACEFD=9
set -x
FAILURES=0
export PATH="$(dirname "$CLANG"):$PATH"

gcc_r6() {
  "$GCC" -B"$GCC_BINDIR/" -B"$GCC_SYSTEM_BINDIR/" "$@"
}

compile_cc() {
  local compiler=$1 log=$2
  shift 2
  if [[ "$compiler" == gcc ]]; then
    run_raw "$log" gcc_r6 "$@"
  else
    run_raw "$log" "$CLANG" "$@"
  fi
}

link_cc() {
  local compiler=$1 log=$2
  shift 2
  if [[ "$compiler" == gcc ]]; then
    run_raw "$log" gcc_r6 "$@"
  else
    run_raw "$log" "$CLANG" "$@"
  fi
}

quote_command() {
  printf '$' >>"$OUT/commands.log"
  printf ' %q' "$@" >>"$OUT/commands.log"
  printf '\n' >>"$OUT/commands.log"
}

run_raw() {
  local log=$1
  shift
  quote_command "$@"
  "$@" >"$log" 2>&1
}

record() {
  local table=$1 id=$2 status=$3 detail=$4
  printf '%s,%s,%s\n' "$id" "$status" "$detail" >>"$table"
  if [[ "$status" == fail ]]; then
    printf '%s,%s\n' "$id" "$detail" >>"$OUT/failures.log"
    FAILURES=$((FAILURES + 1))
  fi
}

has_defined_symbol() {
  local file=$1 symbol=$2
  "$READELF" -sW "$file" 2>/dev/null |
    awk -v symbol="$symbol" '$7 != "UND" && $8 == symbol { found=1 }
      END { exit !found }'
}

has_undefined_symbol() {
  local file=$1 symbol=$2
  "$READELF" -sW "$file" 2>/dev/null |
    awk -v symbol="$symbol" '$7 == "UND" && $8 == symbol { found=1 }
      END { exit !found }'
}

has_fallback_contract() {
  local file=$1
  "$READELF" -sW "$file" >"$file.contract.symbols.txt" 2>&1 || return 1
  "$READELF" -gW "$file" >"$file.contract.groups.txt" 2>&1 || return 1
  rg -q 'FUNC[[:space:]]+WEAK[[:space:]]+HIDDEN.* f\.c99if$' \
    "$file.contract.symbols.txt" &&
    rg -q 'COMDAT group section.*\[f\.c99if\]' "$file.contract.groups.txt"
}

write_address_cases() {
  cat >"$CASES/address_a_1.c" <<'EOF'
inline int f(void) { return 11; }
int call_1(void) { return f(); }
void *addr_1(void) { return (void *)&f; }
EOF
  cat >"$CASES/address_a_2.c" <<'EOF'
extern inline int f(void) { return 22; }
int call_2(void) { return f(); }
void *addr_2(void) { return (void *)&f; }
EOF
  cat >"$CASES/address_a_main.c" <<'EOF'
extern int f(void), call_1(void), call_2(void);
extern void *addr_1(void), *addr_2(void);
int main(void) {
  return !(call_1() == 22 && call_2() == 22 &&
           addr_1() == addr_2() && addr_1() == (void *)&f);
}
EOF

  cat >"$CASES/address_b_1.c" <<'EOF'
inline int f(void) { return 11; }
int call_1(void) { return f(); }
EOF
  cat >"$CASES/address_b_2.c" <<'EOF'
extern inline int f(void) { return 22; }
int call_2(void) { return f(); }
void *addr_2(void) { return (void *)&f; }
EOF
  cat >"$CASES/address_b_main.c" <<'EOF'
extern int f(void), call_1(void), call_2(void);
extern void *addr_2(void);
int main(void) {
  return !(call_1() == 11 && call_2() == 22 && addr_2() == (void *)&f);
}
EOF

  cat >"$CASES/address_c_1.c" <<'EOF'
inline int f(void) { return 33; }
int call_1(void) { return f(); }
EOF
  cat >"$CASES/address_c_2.c" <<'EOF'
inline int f(void) { return 33; }
void *volatile f_address = (void *)&f;
void *addr_2(void) { return f_address; }
EOF
  cat >"$CASES/address_c_main.c" <<'EOF'
extern int call_1(void);
extern void *addr_2(void);
int main(void) { return call_1() + (addr_2() != 0); }
EOF

  cat >"$CASES/address_d_1.c" <<'EOF'
inline int f(void) { return 3; }
int call_1(void) { return f(); }
EOF
  cat >"$CASES/address_d_2.c" <<'EOF'
inline int f(void) { return 3; }
int call_2(void) { return f(); }
EOF
  cat >"$CASES/address_d_main.c" <<'EOF'
extern int call_1(void), call_2(void);
int main(void) { return !(call_1() * 10 + call_2() == 33); }
EOF
}

run_address_matrix() {
  local table="$OUT/address_matrix.csv"
  printf 'id,status,detail\n' >"$table"
  write_address_cases

  local modes=(
    gcc_bfd gcc_lld clang_bfd clang_lld
    mixed_gcc_clang_bfd mixed_gcc_clang_lld
    mixed_clang_gcc_bfd mixed_clang_gcc_lld
    gcc_lto clang_thinlto clang_fulllto
  )
  local case_name mode stem linker compiler1 compiler2 compiler_main
  local -a compile_extra link_extra mode_lto
  for case_name in a b c d; do
    for mode in "${modes[@]}"; do
      stem="$RAW/address_${case_name}_${mode}"
      linker=bfd
      [[ "$mode" == *_lld || "$mode" == clang_*lto ]] && linker=lld
      compiler1=gcc
      compiler2=gcc
      compiler_main=gcc
      case "$mode" in
        clang_bfd|clang_lld|clang_thinlto|clang_fulllto)
          compiler1=clang
          compiler2=clang
          compiler_main=clang
          ;;
        mixed_gcc_clang_*)
          compiler1=gcc
          compiler2=clang
          compiler_main=gcc
          ;;
        mixed_clang_gcc_*)
          compiler1=clang
          compiler2=gcc
          compiler_main=gcc
          ;;
      esac
      mode_lto=()
      [[ "$mode" == gcc_lto ]] && mode_lto=(-flto)
      [[ "$mode" == clang_thinlto ]] && mode_lto=(-flto=thin)
      [[ "$mode" == clang_fulllto ]] && mode_lto=(-flto)
      compile_extra=(-std=gnu11 -O0 -fno-inline -fPIC
        -fc99-inline-fallback -Wc99-inline-fallback "${mode_lto[@]}")

      local compile_ok=yes
      compile_cc "$compiler1" "$stem.1.log" "${compile_extra[@]}" -c \
        "$CASES/address_${case_name}_1.c" -o "$stem.1.o" || compile_ok=no
      compile_cc "$compiler2" "$stem.2.log" "${compile_extra[@]}" -c \
        "$CASES/address_${case_name}_2.c" -o "$stem.2.o" || compile_ok=no
      compile_cc "$compiler_main" "$stem.main.log" -std=gnu11 -O0 -fPIC \
        "${mode_lto[@]}" -c \
        "$CASES/address_${case_name}_main.c" -o "$stem.main.o" ||
        compile_ok=no
      if [[ "$compile_ok" == no ]]; then
        record "$table" "$case_name/$mode" fail compile
        continue
      fi

      local object_contract=yes
      if [[ "$mode" != *lto ]]; then
        case "$case_name" in
          a)
            has_undefined_symbol "$stem.1.o" f || object_contract=no
            has_defined_symbol "$stem.2.o" f || object_contract=no
            ;;
          b)
            has_fallback_contract "$stem.1.o" || object_contract=no
            has_defined_symbol "$stem.2.o" f || object_contract=no
            ;;
          c)
            has_fallback_contract "$stem.1.o" || object_contract=no
            has_undefined_symbol "$stem.2.o" f || object_contract=no
            ;;
          d)
            has_fallback_contract "$stem.1.o" || object_contract=no
            has_fallback_contract "$stem.2.o" || object_contract=no
            ;;
        esac
      fi
      if [[ "$object_contract" == no ]]; then
        record "$table" "$case_name/$mode" fail object-symbol-group-contract
        continue
      fi

      link_extra=()
      [[ "$linker" == lld ]] && link_extra+=(-fuse-ld=lld)
      [[ "$mode" == gcc_lto ]] && link_extra+=(-flto)
      [[ "$mode" == clang_thinlto ]] && link_extra+=(-flto=thin)
      [[ "$mode" == clang_fulllto ]] && link_extra+=(-flto)
      local link_rc=0
      link_cc "$compiler_main" "$stem.link.log" "${link_extra[@]}" \
        "$stem.main.o" "$stem.1.o" "$stem.2.o" -o "$stem.exe" || link_rc=$?

      if [[ "$case_name" == c ]]; then
        if [[ "$link_rc" -ne 0 ]] &&
           rg -q 'undefined.*f|undefined symbol: f' "$stem.link.log" &&
           ! rg -qi 'warning.*c99if|error.*c99if' "$stem.link.log"; then
          record "$table" "$case_name/$mode" pass expected-undefined-f
        else
          record "$table" "$case_name/$mode" fail negative-link-contract
        fi
        continue
      fi

      if [[ "$link_rc" -ne 0 ]]; then
        record "$table" "$case_name/$mode" fail link
        continue
      fi
      local run_rc=0
      run_raw "$stem.run.log" "$stem.exe" || run_rc=$?
      "$READELF" --dyn-syms -W "$stem.exe" >"$stem.dynsym.txt" 2>&1 || true
      if [[ "$run_rc" -eq 0 ]] && ! rg -q '\.c99if$' "$stem.dynsym.txt"; then
        record "$table" "$case_name/$mode" pass runtime-and-identity
      else
        record "$table" "$case_name/$mode" fail "runtime-$run_rc-or-dynsym"
      fi
    done
  done
}

write_vla_cases() {
  cat >"$CASES/vla_provider.c" <<'EOF'
static int (*seen)(int);
int f(int x) { return x + 10; }
int consume(int (*fn)(int)) { seen = fn; return 3; }
int identity(void) { return seen == &f; }
EOF
  cat >"$CASES/vla_sizeof_vla.c" <<'EOF'
extern int consume(int (*)(int));
inline int f(int x) { return x + 1; }
int probe(void) {
  int n = sizeof(int[consume(f)]);
  return n + f(1);
}
EOF
  cat >"$CASES/vla_typeof_vla.c" <<'EOF'
extern int consume(int (*)(int));
inline int f(int x) { return x + 1; }
int probe(void) {
  __typeof__(int[consume(f)]) value;
  return sizeof(value) + f(1);
}
EOF
  cat >"$CASES/vla_sizeof_fixed.c" <<'EOF'
inline int f(int x) { return x + 1; }
int metadata(void) { return sizeof(&f); }
int probe(void) { return metadata() + f(1); }
EOF
  cat >"$CASES/vla_typeof_fixed.c" <<'EOF'
inline int f(int x) { return x + 1; }
__typeof__(f) *typed_function = (__typeof__(f) *)1;
int probe(void) { return f(1); }
EOF
  cat >"$CASES/vla_main_runtime.c" <<'EOF'
extern int probe(void), identity(void);
int main(void) { return !(probe() == 23 && identity()); }
EOF
  cat >"$CASES/vla_main_sizeof_fixed.c" <<'EOF'
extern int probe(void);
int main(void) { return !(probe() == (int)sizeof(void *) + 2); }
EOF
  cat >"$CASES/vla_main_typeof_fixed.c" <<'EOF'
extern int probe(void);
int main(void) { return !(probe() == 2); }
EOF
}

run_vla_matrix() {
  local table="$OUT/vla_matrix.csv"
  printf 'id,status,detail\n' >"$table"
  write_vla_cases
  local compiler case_name opt lto stem expected main
  local -a lto_flags link_flags objects
  for compiler in gcc clang; do
    for case_name in sizeof_vla typeof_vla sizeof_fixed typeof_fixed; do
      expected=fallback
      main="$CASES/vla_main_${case_name}.c"
      if [[ "$case_name" == *_vla ]]; then
        expected=external
        main="$CASES/vla_main_runtime.c"
      fi
      for opt in O0 O2 Os; do
        for lto in nonlto lto; do
          stem="$RAW/vla_${compiler}_${case_name}_${opt}_${lto}"
          lto_flags=()
          link_flags=()
          if [[ "$lto" == lto ]]; then
            lto_flags=(-flto)
            link_flags=(-flto)
            [[ "$compiler" == clang ]] && link_flags+=(-fuse-ld=lld)
          fi
          local ok=yes
          compile_cc "$compiler" "$stem.candidate.log" -std=gnu11 "-$opt" \
            -fno-inline -fc99-inline-fallback -Wc99-inline-fallback \
            "${lto_flags[@]}" -c "$CASES/vla_${case_name}.c" \
            -o "$stem.candidate.o" || ok=no
          compile_cc "$compiler" "$stem.main.log" -std=gnu11 "-$opt" \
            "${lto_flags[@]}" -c "$main" -o "$stem.main.o" || ok=no
          objects=("$stem.main.o" "$stem.candidate.o")
          if [[ "$expected" == external ]]; then
            compile_cc "$compiler" "$stem.provider.log" -std=gnu11 "-$opt" \
              "${lto_flags[@]}" -c "$CASES/vla_provider.c" \
              -o "$stem.provider.o" || ok=no
            objects+=("$stem.provider.o")
          fi
          if [[ "$ok" == no ]] ||
             ! link_cc "$compiler" "$stem.link.log" "${link_flags[@]}" \
               "${objects[@]}" -o "$stem.exe"; then
            record "$table" "$compiler/$case_name/$opt/$lto" fail \
              compile-or-link
            continue
          fi
          local run_rc=0
          run_raw "$stem.run.log" "$stem.exe" || run_rc=$?
          local diag_ok=yes
          if [[ "$expected" == external ]]; then
            rg -q 'excluded: address-taken' "$stem.candidate.log" || diag_ok=no
          else
            rg -q \
              'emitting hidden COMDAT fallback|emitted a renamed fallback' \
              "$stem.candidate.log" || diag_ok=no
          fi
          if [[ "$run_rc" -eq 0 && "$diag_ok" == yes ]]; then
            record "$table" "$compiler/$case_name/$opt/$lto" pass "$expected"
          else
            record "$table" "$compiler/$case_name/$opt/$lto" fail \
              "runtime-$run_rc-diag-$diag_ok"
          fi
        done
      done
    done
  done
}

write_warning_cases() {
  cat >"$CASES/w_pure.c" <<'EOF'
inline int f(void) { return 7; } int g(void) { return f(); }
EOF
  cat >"$CASES/w_address.c" <<'EOF'
inline int f(void) { return 7; } void *p = (void *)&f;
EOF
  cat >"$CASES/w_unreferenced.c" <<'EOF'
inline int f(void) { return 7; } int g(void) { return 0; }
EOF
  cat >"$CASES/w_weak.c" <<'EOF'
#pragma weak f
inline int f(void) { return 7; } int g(void) { return f(); }
EOF
  cat >"$CASES/w_visibility.c" <<'EOF'
__attribute__((visibility("default"))) inline int f(void) { return 7; }
int g(void) { return f(); }
EOF
  cat >"$CASES/w_used.c" <<'EOF'
__attribute__((used)) inline int f(void) { return 7; }
int g(void) { return f(); }
EOF
  cat >"$CASES/w_constructor.c" <<'EOF'
__attribute__((constructor)) inline void f(void) {}
int g(void) { f(); return 0; }
EOF
  cat >"$CASES/w_section.c" <<'EOF'
__attribute__((section(".special"))) inline int f(void) { return 7; }
int g(void) { return f(); }
EOF
  cat >"$CASES/w_always_inline.c" <<'EOF'
__attribute__((always_inline)) inline int f(void) { return 7; }
int g(void) { return f(); }
EOF
  cat >"$CASES/w_noinline.c" <<'EOF'
__attribute__((noinline)) inline int f(void) { return 7; }
int g(void) { return f(); }
EOF
  cat >"$CASES/w_gnu_inline.c" <<'EOF'
extern __inline __attribute__((gnu_inline)) int f(void) { return 7; }
int g(void) { return f(); }
EOF
  cat >"$CASES/w_extern_inline.c" <<'EOF'
extern inline int f(void) { return 7; } int g(void) { return f(); }
EOF
  cat >"$CASES/w_static_inline.c" <<'EOF'
static inline int f(void) { return 7; } int g(void) { return f(); }
EOF
  cat >"$CASES/w_sizeof_fixed.c" <<'EOF'
inline int f(void) { return 7; }
int g(void) { return sizeof(&f) + f(); }
EOF
  cat >"$CASES/w_typeof_fixed.c" <<'EOF'
inline int f(void) { return 7; }
__typeof__(f) *p = (__typeof__(f) *)1; int g(void) { return f(); }
EOF
  cat >"$CASES/w_generic_unselected.c" <<'EOF'
inline int f(void) { return 7; }
int g(void) { return _Generic(1, int: f(), default: (int)(long)&f); }
EOF
  cat >"$CASES/w_constant_false.c" <<'EOF'
inline int f(void) { return 7; }
int g(void) { return (0 ? (int)(long)&f : 0) + f(); }
EOF
  cat >"$CASES/w_block_extern.c" <<'EOF'
inline int f(void) { return 7; }
int g(void) { extern int f(void); return f(); }
EOF
  cat >"$CASES/w_c23.c" <<'EOF'
inline int f(void) { return 7; } int g(void) { return f(); }
EOF
}

run_warning_matrix() {
  local table="$OUT/warning_matrix.csv"
  printf 'id,status,detail\n' >"$table"
  write_warning_cases
  local compiler scenario reference flagset source stem
  local prefix attr use expected_reason reason
  local inventory audit excluded c99if_defs expected_inventory expected_audit
  local expected_excluded expected_c99if status detail
  local -a flags
  for compiler in gcc clang; do
    for scenario in pure_call address_taken weak visibility used; do
      for reference in referenced unreferenced; do
        source="$CASES/warning_${scenario}_${reference}.c"
        prefix=
        attr=
        use='int keep(void) { return 0; }'
        [[ "$scenario" == weak ]] && prefix='#pragma weak f'
        [[ "$scenario" == visibility ]] &&
          attr='__attribute__((visibility("default"))) '
        [[ "$scenario" == used ]] && attr='__attribute__((used)) '
        if [[ "$reference" == referenced ]]; then
          use='int call(void) { return f(); }'
          [[ "$scenario" == address_taken ]] &&
            use=$'int call(void) { return f(); }\nvoid *addr(void) { return (void *)&f; }'
        fi
        printf '%s\n%sinline int f(void) { return 7; }\n%s\n' \
          "$prefix" "$attr" "$use" >"$source"

        for flagset in W f fW; do
          flags=()
          [[ "$flagset" == W ]] && flags=(-Wc99-inline-fallback)
          [[ "$flagset" == f ]] && flags=(-fc99-inline-fallback)
          [[ "$flagset" == fW ]] &&
            flags=(-fc99-inline-fallback -Wc99-inline-fallback)
          stem="$RAW/warning_${compiler}_${scenario}_${reference}_${flagset}"
          status=pass
          detail=ok
          if ! compile_cc "$compiler" "$stem.log" -std=gnu11 -O0 \
               -fno-inline -fPIC "${flags[@]}" -c "$source" -o "$stem.o"; then
            status=fail
            detail=compile
          fi

          inventory="$(rg -c \
            'still requires an external definition|may need a fallback external definition' \
            "$stem.log" || true)"
          audit="$(rg -c \
            'emitting hidden COMDAT fallback definition|emitted a renamed fallback external definition' \
            "$stem.log" || true)"
          excluded="$(rg -c 'not emitting C99 inline fallback' "$stem.log" ||
            true)"
          inventory="${inventory:-0}"
          audit="${audit:-0}"
          excluded="${excluded:-0}"
          c99if_defs=0
          if [[ -f "$stem.o" ]]; then
            "$READELF" -sW "$stem.o" >"$stem.symbols.txt" 2>&1 || true
            c99if_defs="$(awk '$4 == "FUNC" && $7 != "UND" &&
              $8 == "f.c99if" {n++} END {print n+0}' "$stem.symbols.txt")"
          fi
          expected_inventory=0
          expected_audit=0
          expected_excluded=0
          expected_c99if=0
          expected_reason=none
          if [[ "$reference" == referenced ]]; then
            [[ "$flagset" == W ]] && expected_inventory=1
            if [[ "$flagset" == f && "$scenario" == pure_call ]]; then
              expected_c99if=1
            fi
            if [[ "$flagset" == fW ]]; then
              if [[ "$scenario" == pure_call ]]; then
                expected_audit=1
                expected_c99if=1
              else
                expected_excluded=1
              fi
            fi
            case "$scenario" in
              address_taken) expected_reason=address-taken ;;
              weak) expected_reason=weak ;;
              visibility) expected_reason=visibility ;;
              used) expected_reason=used ;;
            esac
          fi
          reason=none
          for candidate_reason in weak visibility used address-taken; do
            if rg -q "excluded: $candidate_reason" "$stem.log"; then
              reason=$candidate_reason
              break
            fi
          done
          if [[ "$inventory" -ne "$expected_inventory" ||
                "$audit" -ne "$expected_audit" ||
                "$excluded" -ne "$expected_excluded" ||
                "$c99if_defs" -ne "$expected_c99if" ]]; then
            status=fail
            detail="counts-i$inventory-a$audit-e$excluded-s$c99if_defs"
          fi
          if [[ "$expected_reason" != none && "$flagset" != f &&
                "$reason" != "$expected_reason" ]]; then
            status=fail
            detail="reason-$reason-expected-$expected_reason"
          fi
          if [[ "$expected_reason" == none && "$reason" != none ]]; then
            status=fail
            detail="unexpected-reason-$reason"
          fi
          record "$table" \
            "$compiler/$scenario/$reference/$flagset" "$status" "$detail"
        done
      done
    done
  done

  cat >"$CASES/uneval_sizeof_address.c" <<'EOF'
inline int f(int x) { return x + 1; }
int metadata(void) { return sizeof(&f); }
int call(int x) { return f(x); }
EOF
  cat >"$CASES/uneval_typeof_expr.c" <<'EOF'
inline int f(int x) { return x + 1; }
__typeof__(f) *typed_function;
int call(int x) { return f(x); }
EOF
  cp "$CASES/w_generic_unselected.c" "$CASES/uneval_generic_unselected_address.c"
  cat >"$CASES/uneval_generic_selected_call.c" <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) { return _Generic(x, int: f(x), default: 0); }
EOF
  cat >"$CASES/uneval_generic_default_first_unselected.c" <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) {
  return _Generic(x, default: (int)(long)&f, int: f(x));
}
EOF
  cp "$CASES/w_constant_false.c" "$CASES/uneval_constant_false_address.c"
  cat >"$CASES/uneval_generic_selected_address.c" <<'EOF'
inline int f(int x) { return x + 1; }
long chosen_address(void) {
  return _Generic(1, int: (long)&f, default: 0L);
}
int call(int x) { return f(x); }
EOF
  cat >"$CASES/uneval_runtime_address.c" <<'EOF'
inline int f(int x) { return x + 1; }
void *address(void) { return (void *)&f; }
int call(int x) { return f(x); }
EOF
  local uneval expected original_und
  for compiler in gcc clang; do
    for uneval in sizeof_address typeof_expr generic_selected_call \
      generic_unselected_address generic_default_first_unselected \
      constant_false_address generic_selected_address runtime_address; do
      expected=rewrite
      case "$uneval" in
        generic_selected_address|runtime_address) expected=exit ;;
      esac
      stem="$RAW/uneval_${compiler}_${uneval}"
      status=pass
      detail=$expected
      if ! compile_cc "$compiler" "$stem.log" -std=gnu11 -O0 -fno-inline \
           -fc99-inline-fallback -Wc99-inline-fallback \
           -c "$CASES/uneval_${uneval}.c" -o "$stem.o"; then
        status=fail
        detail=compile
      fi
      "$READELF" -sW "$stem.o" >"$stem.symbols.txt" 2>&1 || true
      c99if_defs="$(awk '$4 == "FUNC" && $7 != "UND" &&
        $8 == "f.c99if" {n++} END {print n+0}' "$stem.symbols.txt")"
      original_und="$(awk '$7 == "UND" && $8 == "f" {n++}
        END {print n+0}' "$stem.symbols.txt")"
      audit="$(rg -c \
        'emitting hidden COMDAT fallback definition|emitted a renamed fallback external definition' \
        "$stem.log" || true)"
      excluded="$(rg -c 'not emitting C99 inline fallback' "$stem.log" || true)"
      audit="${audit:-0}"
      excluded="${excluded:-0}"
      if [[ "$expected" == rewrite ]]; then
        if [[ "$c99if_defs" -ne 1 || "$original_und" -ne 0 ||
              "$audit" -ne 1 || "$excluded" -ne 0 ]]; then
          status=fail
          detail="rewrite-s$c99if_defs-u$original_und-a$audit-e$excluded"
        fi
      elif [[ "$c99if_defs" -ne 0 || "$original_und" -ne 1 ||
              "$audit" -ne 0 || "$excluded" -ne 1 ]] ||
           ! rg -q 'excluded: address-taken' "$stem.log"; then
        status=fail
        detail="exit-s$c99if_defs-u$original_und-a$audit-e$excluded"
      fi
      record "$table" "$compiler/unevaluated/$uneval" "$status" "$detail"
    done
  done
}

write_release_cases() {
  cat >"$CASES/r_self.c" <<'EOF'
inline int f(int x) { return x ? f(x - 1) + 1 : 0; }
int g(void) { return f(3); }
EOF
  cat >"$CASES/r_mutual.c" <<'EOF'
static int helper(int);
inline int f(int x) { return x ? helper(x - 1) : 1; }
static int helper(int x) { return x ? f(x - 1) : 2; }
int g(void) { return f(4); }
EOF
  cat >"$CASES/r_late_call.c" <<'EOF'
inline int a(int x) { return x + 1; }
inline int b(int x) { return a(x) + 2; }
int g(int x) { return b(x); }
EOF
  cat >"$CASES/r_late_address.c" <<'EOF'
inline int f(int x) { return x + 1; }
static int deferred_address_user(int x) {
  int (*fp)(int) = &f;
  return fp(x);
}
int g(int x) { return deferred_address_user(x); }
EOF
  cat >"$CASES/r_annotate.c" <<'EOF'
__attribute__((annotate("resident"))) inline int f(int x) { return x + 1; }
int g(int x) { return f(x); }
EOF
  cat >"$CASES/r_coverage.c" <<'EOF'
inline int f(int x) { return x + 1; }
int g(int x) { return f(x); }
EOF
}

run_release_matrix() {
  local table="$OUT/release_matrix.csv"
  printf 'id,status,detail\n' >"$table"
  write_release_cases
  local shape opt stem expected expected_defs ir_defs obj_defs original_refs
  local audit_count status detail
  local -a extra
  for shape in self mutual late_call late_address annotate coverage; do
    for opt in O0 O2; do
      stem="$RAW/release_${shape}_${opt}"
      extra=()
      [[ "$shape" == coverage ]] && extra=(-fprofile-instr-generate -fcoverage-mapping)
      local rc=0
      run_raw "$stem.log" "$CLANG" -std=gnu11 "-$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback "${extra[@]}" \
        -S -emit-llvm "$CASES/r_${shape}.c" -o "$stem.ll" || rc=$?
      run_raw "$stem.obj.log" "$CLANG" -std=gnu11 "-$opt" -fno-inline \
        -fc99-inline-fallback "${extra[@]}" \
        -c "$CASES/r_${shape}.c" -o "$stem.o" || rc=$?
      "$READELF" -sW "$stem.o" >"$stem.symbols.txt" 2>&1 || true
      "$OBJDUMP" -dr "$stem.o" >"$stem.disassembly.txt" 2>&1 || true
      ir_defs="$(rg -c '^define .*@[[:alnum:]_]+\.c99if\(' "$stem.ll" || true)"
      ir_defs="${ir_defs:-0}"
      obj_defs="$(awk '$4 == "FUNC" && $7 != "UND" &&
        $8 ~ /\.c99if$/ {n++} END {print n+0}' "$stem.symbols.txt")"
      original_refs="$(
        rg --pcre2 -o '@(f|a|b)(?!\.c99if)(?=[(, )])' "$stem.ll" |
          wc -l || true
      )"
      original_refs="${original_refs//[[:space:]]/}"
      audit_count="$(
        rg -c 'emitted a renamed fallback external definition' "$stem.log" ||
          true
      )"
      audit_count="${audit_count:-0}"
      expected=fallback
      expected_defs=1
      [[ "$shape" == late_call ]] && expected_defs=2
      [[ "$shape" == late_address ]] &&
        { expected=external; expected_defs=0; }
      status=pass
      detail=$expected
      [[ "$rc" -eq 0 ]] || { status=fail; detail="compile-$rc"; }
      if [[ "$expected" == fallback ]]; then
        if [[ "$ir_defs" -ne "$expected_defs" ||
              "$obj_defs" -ne "$expected_defs" ||
              "$original_refs" -ne 0 ||
              "$audit_count" -ne "$expected_defs" ]] ||
           ! rg -q '\.c99if' "$stem.disassembly.txt"; then
          status=fail
          detail="defs-ir$ir_defs-obj$obj_defs-refs$original_refs-audit$audit_count"
        fi
      elif [[ "$ir_defs" -ne 0 || "$obj_defs" -ne 0 ||
              "$original_refs" -lt 1 ]] ||
           ! rg -q 'excluded: address-taken' "$stem.log"; then
        status=fail
        detail="address-ir$ir_defs-obj$obj_defs-refs$original_refs"
      fi
      case "$shape" in
        self|mutual)
          rg -q 'call .*@f\.c99if\(' "$stem.ll" ||
            { status=fail; detail=missing-recursive-edge; }
          ;;
        late_call)
          { rg -q 'call .*@a\.c99if\(' "$stem.ll" &&
            rg -q 'call .*@b\.c99if\(' "$stem.ll"; } ||
            { status=fail; detail=missing-late-candidate-edge; }
          ;;
        annotate)
          rg -q '@llvm\.global\.annotations.*@f\.c99if' "$stem.ll" ||
            { status=fail; detail=annotation-stale; }
          ;;
        coverage)
          { rg -q 'covrec|__profc_' "$stem.ll" &&
            rg -q 'f\.c99if' "$stem.ll"; } ||
            { status=fail; detail=coverage-metadata-missing; }
          ;;
      esac
      if [[ "$status" == pass ]]; then
        detail="$expected-defs-$expected_defs"
      fi
      record "$table" "$shape/$opt" "$status" "$detail"
    done
  done
}

run_record_cells() {
  local table="$OUT/record_cells.csv"
  printf 'id,status,detail\n' >"$table"
  cat >"$CASES/record_void.c" <<'EOF'
inline int f(void) { return 7; }
int g(void) { (void)f; return f(); }
EOF
  cat >"$CASES/record_if0.c" <<'EOF'
inline int f(void) { return 7; }
void *p; int g(void) { if (0) p = (void *)&f; return f(); }
EOF
  local compiler shape stem expected
  for shape in void if0; do
    for compiler in gcc clang; do
      stem="$RAW/record_${compiler}_${shape}"
      local rc=0
      compile_cc "$compiler" "$stem.log" -std=gnu11 -O0 -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback \
        -c "$CASES/record_${shape}.c" -o "$stem.o" || rc=$?
      expected=external
      [[ "$compiler" == clang ]] && expected=fallback
      if [[ "$rc" -eq 0 && "$expected" == fallback ]] &&
         has_defined_symbol "$stem.o" f.c99if; then
        record "$table" "$compiler/$shape" pass clang-discarded-use-rewrites
      elif [[ "$rc" -eq 0 && "$expected" == external ]] &&
           has_undefined_symbol "$stem.o" f &&
           ! has_defined_symbol "$stem.o" f.c99if; then
        record "$table" "$compiler/$shape" pass gcc-conservative-exit
      else
        record "$table" "$compiler/$shape" fail "$expected-diverged"
      fi
    done
  done
}

run_extra_contracts() {
  local table="$OUT/extra_contracts.csv"
  printf 'id,status,detail\n' >"$table"

  # Pure warning mode must be byte-identical.
  run_raw "$RAW/extra_warning_base.log" "$CLANG" -std=gnu11 -O0 -fno-inline \
    -c "$CASES/w_pure.c" -o "$RAW/extra_warning_base.o"
  run_raw "$RAW/extra_warning_only.log" "$CLANG" -std=gnu11 -O0 -fno-inline \
    -Wc99-inline-fallback -c "$CASES/w_pure.c" \
    -o "$RAW/extra_warning_only.o"
  if cmp -s "$RAW/extra_warning_base.o" "$RAW/extra_warning_only.o"; then
    record "$table" pure-W-byte-identity pass identical
  else
    record "$table" pure-W-byte-identity fail objects-differ
  fi
  compile_cc gcc "$RAW/extra_warning_gcc_base.log" -std=gnu11 -O0 \
    -fno-inline -c "$CASES/w_pure.c" -o "$RAW/extra_warning_gcc_base.o"
  compile_cc gcc "$RAW/extra_warning_gcc_only.log" -std=gnu11 -O0 \
    -fno-inline -Wc99-inline-fallback -c "$CASES/w_pure.c" \
    -o "$RAW/extra_warning_gcc_only.o"
  if cmp -s "$RAW/extra_warning_gcc_base.o" \
       "$RAW/extra_warning_gcc_only.o"; then
    record "$table" pure-W-byte-identity-gcc pass identical
  else
    record "$table" pure-W-byte-identity-gcc fail objects-differ
  fi

  # C++ accepts all three public options as silent no-ops, including -Werror.
  cat >"$CASES/extra_cpp.cpp" <<'EOF'
inline int f(void) { return 7; } int g(void) { return f(); }
EOF
  local cpp_rc=0
  run_raw "$RAW/extra_cpp.log" "$CLANG" -std=c++17 -Werror \
    -fc99-inline-fallback -Wc99-inline-fallback -Wc99-inline-static \
    -c "$CASES/extra_cpp.cpp" -o "$RAW/extra_cpp.o" || cpp_rc=$?
  if [[ "$cpp_rc" -eq 0 && ! -s "$RAW/extra_cpp.log" ]]; then
    record "$table" cxx-three-options pass silent-noop
  else
    record "$table" cxx-three-options fail non-silent-or-rejected
  fi

  # GNU89 is a no-op with one note when a source-shape candidate exists.
  local gnu_rc=0
  run_raw "$RAW/extra_gnu89.log" "$CLANG" -std=gnu89 -fgnu89-inline \
    -fc99-inline-fallback -Wc99-inline-fallback \
    -c "$CASES/w_pure.c" -o "$RAW/extra_gnu89.o" || gnu_rc=$?
  local note_count
  note_count="$(rg -c 'GNU89 inline semantics' "$RAW/extra_gnu89.log" || true)"
  note_count="${note_count:-0}"
  if [[ "$gnu_rc" -eq 0 && "$note_count" -eq 1 ]] &&
     ! has_defined_symbol "$RAW/extra_gnu89.o" f.c99if; then
    record "$table" gnu89-note pass one-note-no-rewrite
  else
    record "$table" gnu89-note fail "rc-$gnu_rc-note-$note_count"
  fi
  local gnu_mode gnu_expected
  for gnu_mode in warning_only explicit_off feature_only; do
    local -a gnu_flags=()
    gnu_expected=0
    case "$gnu_mode" in
      warning_only) gnu_flags=(-Wc99-inline-fallback) ;;
      explicit_off)
        gnu_flags=(-fno-c99-inline-fallback -Wc99-inline-fallback) ;;
      feature_only)
        gnu_flags=(-fc99-inline-fallback)
        gnu_expected=1
        ;;
    esac
    local gnu_mode_rc=0 gnu_mode_count
    run_raw "$RAW/extra_gnu89_${gnu_mode}.log" "$CLANG" -std=gnu89 \
      -fgnu89-inline "${gnu_flags[@]}" -c "$CASES/w_pure.c" \
      -o "$RAW/extra_gnu89_${gnu_mode}.o" || gnu_mode_rc=$?
    gnu_mode_count="$(
      rg -c 'GNU89 inline semantics' "$RAW/extra_gnu89_${gnu_mode}.log" ||
        true
    )"
    gnu_mode_count="${gnu_mode_count:-0}"
    if [[ "$gnu_mode_rc" -eq 0 && "$gnu_mode_count" -eq "$gnu_expected" ]]; then
      record "$table" "gnu89-$gnu_mode" pass "notes-$gnu_mode_count"
    else
      record "$table" "gnu89-$gnu_mode" fail \
        "rc-$gnu_mode_rc-notes-$gnu_mode_count"
    fi
  done

  # Warning mappings are location-sensitive even though reporting is TU-final.
  cat >"$CASES/extra_pragma_enable.c" <<'EOF'
#pragma clang diagnostic push
#pragma clang diagnostic warning "-Wc99-inline-fallback"
inline int f(void) { return 7; }
#pragma clang diagnostic pop
int g(void) { return f(); }
EOF
  cat >"$CASES/extra_pragma_ignore.c" <<'EOF'
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wc99-inline-fallback"
inline int f(void) { return 7; }
#pragma clang diagnostic pop
int g(void) { return f(); }
EOF
  run_raw "$RAW/extra_pragma_enable.log" "$CLANG" -std=gnu11 -O0 \
    -fno-inline -c "$CASES/extra_pragma_enable.c" \
    -o "$RAW/extra_pragma_enable.o"
  run_raw "$RAW/extra_pragma_ignore.log" "$CLANG" -std=gnu11 -O0 \
    -fno-inline -Wc99-inline-fallback -c "$CASES/extra_pragma_ignore.c" \
    -o "$RAW/extra_pragma_ignore.o"
  if rg -q '\[-Wc99-inline-fallback\]' "$RAW/extra_pragma_enable.log"; then
    record "$table" pragma-enable-at-definition pass location-mapping-honored
  else
    record "$table" pragma-enable-at-definition fail missing-warning
  fi
  if ! rg -q '\[-Wc99-inline-fallback\]' "$RAW/extra_pragma_ignore.log"; then
    record "$table" pragma-ignore-at-definition pass location-mapping-honored
  else
    record "$table" pragma-ignore-at-definition fail unexpected-warning
  fi

  # Same-TU assembler-name collision must fail loudly.
  cat >"$CASES/extra_collision.c" <<'EOF'
int trap(void) __asm__("f.c99if");
int trap(void) { return 9; }
inline int f(void) { return 7; }
int g(void) { return f() + trap(); }
EOF
  local collision_rc=0
  run_raw "$RAW/extra_collision.log" "$CLANG" -std=gnu11 -O0 -fno-inline \
    -fc99-inline-fallback -c "$CASES/extra_collision.c" \
    -o "$RAW/extra_collision.o" || collision_rc=$?
  if [[ "$collision_rc" -ne 0 ]] &&
     rg -q 'symbol f\.c99if already exists' "$RAW/extra_collision.log" &&
     ! rg -q 'f\.c99if\.1' "$RAW/extra_collision.log" &&
     [[ ! -e "$RAW/extra_collision.o" ]]; then
    record "$table" T21-collision pass loud-error
  else
    record "$table" T21-collision fail collision-not-rejected
  fi

  # At optimized settings the fallback must retain baseline inlining parity
  # and disappear when the only call is fully inlined.
  cat >"$CASES/extra_parity.c" <<'EOF'
inline int f(int x) { return x * 3 + 1; }
int g(int x) { return f(x); }
EOF
  run_raw "$RAW/extra_parity_base.log" "$CLANG" -std=gnu11 -O2 -S \
    "$CASES/extra_parity.c" -o "$RAW/extra_parity_base.s"
  run_raw "$RAW/extra_parity_flag.log" "$CLANG" -std=gnu11 -O2 \
    -fc99-inline-fallback -S "$CASES/extra_parity.c" \
    -o "$RAW/extra_parity_flag.s"
  sed '/^[[:space:]]*\\.ident/d;/^[[:space:]]*\\.addrsig/d' \
    "$RAW/extra_parity_base.s" >"$RAW/extra_parity_base.normalized"
  sed '/^[[:space:]]*\\.ident/d;/^[[:space:]]*\\.addrsig/d' \
    "$RAW/extra_parity_flag.s" >"$RAW/extra_parity_flag.normalized"
  if cmp -s "$RAW/extra_parity_base.normalized" \
       "$RAW/extra_parity_flag.normalized" &&
     ! rg -q '\.c99if' "$RAW/extra_parity_flag.s"; then
    record "$table" parity-and-size pass zero-diff-no-symbol
  else
    record "$table" parity-and-size fail assembly-diverged
  fi

  # Block-scope extern does not broaden file-scope classification.
  run_raw "$RAW/extra_block_scope.log" "$CLANG" -std=gnu11 -O0 \
    -fno-inline -fc99-inline-fallback -Wc99-inline-fallback \
    -c "$CASES/w_block_extern.c" -o "$RAW/extra_block_scope.o"
  if has_defined_symbol "$RAW/extra_block_scope.o" f.c99if; then
    record "$table" T3c-block-scope pass candidate-preserved
  else
    record "$table" T3c-block-scope fail candidate-lost
  fi

  # A user asm label that merely spells like an LLVM retention global is a
  # real runtime address use, not compiler metadata.
  cat >"$CASES/extra_retention_spoof_a.c" <<'EOF'
inline int f(void) { return 1; }
void *p __asm__("llvm.global.annotations") = (void *)&f;
int g(void) { return f(); }
EOF
  cat >"$CASES/extra_retention_spoof_b.c" <<'EOF'
extern void *p __asm__("llvm.global.annotations");
int f(void) { return 2; }
int g(void);
int main(void) { return !((p == (void *)&f) && g() == 2); }
EOF
  local spoof_ok=yes spoof_run=0
  run_raw "$RAW/extra_retention_spoof_a.log" "$CLANG" -std=gnu11 -O0 \
    -fno-inline -fc99-inline-fallback -Wc99-inline-fallback \
    -c "$CASES/extra_retention_spoof_a.c" \
    -o "$RAW/extra_retention_spoof_a.o" || spoof_ok=no
  run_raw "$RAW/extra_retention_spoof_b.log" "$CLANG" -std=gnu11 -O0 \
    -c "$CASES/extra_retention_spoof_b.c" \
    -o "$RAW/extra_retention_spoof_b.o" || spoof_ok=no
  run_raw "$RAW/extra_retention_spoof_link.log" "$CLANG" \
    "$RAW/extra_retention_spoof_a.o" "$RAW/extra_retention_spoof_b.o" \
    -o "$RAW/extra_retention_spoof.exe" || spoof_ok=no
  if [[ "$spoof_ok" == yes ]]; then
    run_raw "$RAW/extra_retention_spoof_run.log" \
      "$RAW/extra_retention_spoof.exe" || spoof_run=$?
  fi
  if [[ "$spoof_ok" == yes && "$spoof_run" -eq 0 ]] &&
     has_undefined_symbol "$RAW/extra_retention_spoof_a.o" f &&
     ! has_defined_symbol "$RAW/extra_retention_spoof_a.o" f.c99if &&
     rg -q 'excluded: address-taken' "$RAW/extra_retention_spoof_a.log"; then
    record "$table" retention-name-spoof pass real-address-use-preserved
  else
    record "$table" retention-name-spoof fail \
      "compile-$spoof_ok-runtime-$spoof_run"
  fi

  # The same CallBase uses f in both callee and argument operand slots.
  cat >"$CASES/extra_same_call_use.c" <<'EOF'
typedef int (*fp)(void *);
inline int f(void *p) { return p ? f((void *)f) : 0; }
int g(void) { return f(0); }
EOF
  local same_call_rc=0
  run_raw "$RAW/extra_same_call_use.log" "$CLANG" -std=gnu11 -O0 \
    -fno-inline -fc99-inline-fallback -Wc99-inline-fallback \
    -c "$CASES/extra_same_call_use.c" \
    -o "$RAW/extra_same_call_use.o" || same_call_rc=$?
  if [[ "$same_call_rc" -eq 0 ]] &&
     has_undefined_symbol "$RAW/extra_same_call_use.o" f &&
     ! has_defined_symbol "$RAW/extra_same_call_use.o" f.c99if &&
     rg -q 'excluded: address-taken' "$RAW/extra_same_call_use.log"; then
    record "$table" direct-call-argument-use pass per-use-exit
  else
    record "$table" direct-call-argument-use fail "rc-$same_call_rc"
  fi

  # C23 and GNU23 retain the same symbol contract at O0.
  local c23_mode c23_rc
  for c23_mode in c23 gnu23; do
    c23_rc=0
    run_raw "$RAW/extra_${c23_mode}.log" "$CLANG" "-std=$c23_mode" -O0 \
      -fno-inline -fc99-inline-fallback -Wc99-inline-fallback \
      -c "$CASES/w_pure.c" -o "$RAW/extra_${c23_mode}.o" || c23_rc=$?
    if [[ "$c23_rc" -eq 0 ]] &&
       has_fallback_contract "$RAW/extra_${c23_mode}.o"; then
      record "$table" "$c23_mode-symbol-contract" pass fallback
    else
      record "$table" "$c23_mode-symbol-contract" fail "rc-$c23_rc"
    fi
  done

  # Real glibc fortify headers use GNU-inline forms and must stay untouched.
  cat >"$CASES/extra_fortify.c" <<'EOF'
#define _FORTIFY_SOURCE 2
#include <string.h>
int copy_first(char *dst, const char *src) {
  strcpy(dst, src);
  return dst[0];
}
EOF
  local fortify_rc=0
  run_raw "$RAW/extra_fortify.log" "$CLANG" -std=gnu11 -O2 \
    -fc99-inline-fallback -Wc99-inline-fallback \
    -c "$CASES/extra_fortify.c" -o "$RAW/extra_fortify.o" || fortify_rc=$?
  if [[ "$fortify_rc" -eq 0 ]] &&
     ! rg -q '\[-Wc99-inline-fallback\]' "$RAW/extra_fortify.log"; then
    record "$table" R1-fortify pass no-candidate-leak
  else
    record "$table" R1-fortify fail "rc-$fortify_rc"
  fi

  # Attribute exits preserve the baseline object exactly.
  run_raw "$RAW/extra_visibility_base.log" "$CLANG" -std=gnu11 -O0 \
    -fno-inline -c "$CASES/w_visibility.c" \
    -o "$RAW/extra_visibility_base.o"
  run_raw "$RAW/extra_visibility_flag.log" "$CLANG" -std=gnu11 -O0 \
    -fno-inline -fc99-inline-fallback -Wc99-inline-fallback \
    -c "$CASES/w_visibility.c" -o "$RAW/extra_visibility_flag.o"
  if cmp -s "$RAW/extra_visibility_base.o" "$RAW/extra_visibility_flag.o" &&
     ! has_defined_symbol "$RAW/extra_visibility_flag.o" f.c99if; then
    record "$table" T3-visibility-no-pollution pass byte-identical
  else
    record "$table" T3-visibility-no-pollution fail object-diverged
  fi

  # Three overlapping exclusion constructions freeze set ordering.
  cat >"$CASES/extra_reason_all.c" <<'EOF'
#pragma weak f
__attribute__((visibility("default"),used,section(".x")))
inline int f(void) { return 7; }
void *p = (void *)&f;
EOF
  cat >"$CASES/extra_reason_weak.c" <<'EOF'
#pragma weak f
__attribute__((used)) inline int f(void) { return 7; }
void *p = (void *)&f;
EOF
  cat >"$CASES/extra_reason_visibility.c" <<'EOF'
__attribute__((visibility("hidden"),section(".x")))
inline int f(void) { return 7; }
void *p = (void *)&f;
EOF
  local reason expected_reason reason_rc
  for reason in all weak visibility; do
    case "$reason" in
      all) expected_reason='weak,visibility,used,section,address-taken' ;;
      weak) expected_reason='weak,used,address-taken' ;;
      visibility) expected_reason='visibility,section,address-taken' ;;
    esac
    reason_rc=0
    run_raw "$RAW/extra_reason_${reason}.log" "$CLANG" -std=gnu11 -O0 \
      -fno-inline -fc99-inline-fallback -Wc99-inline-fallback \
      -c "$CASES/extra_reason_${reason}.c" \
      -o "$RAW/extra_reason_${reason}.o" || reason_rc=$?
    if [[ "$reason_rc" -eq 0 ]] &&
       rg -q "excluded: $expected_reason" "$RAW/extra_reason_${reason}.log"; then
      record "$table" "reason-order-$reason" pass "$expected_reason"
    else
      record "$table" "reason-order-$reason" fail "rc-$reason_rc"
    fi
  done

  # Divergent bodies may choose either COMDAT body, but all calls in the
  # linked image must agree in non-LTO, ThinLTO, and full-LTO modes.
  cat >"$CASES/extra_divergent_1.c" <<'EOF'
inline int f(void) { return 11; } int call_1(void) { return f(); }
EOF
  cat >"$CASES/extra_divergent_2.c" <<'EOF'
inline int f(void) { return 22; } int call_2(void) { return f(); }
EOF
  cat >"$CASES/extra_divergent_main.c" <<'EOF'
extern int call_1(void), call_2(void);
int main(void) {
  int a = call_1(), b = call_2();
  return !(a == b && (a == 11 || a == 22));
}
EOF
  local div_mode div_stem div_run_rc
  local -a div_flags div_link
  for div_mode in nonlto thinlto fulllto; do
    div_stem="$RAW/extra_divergent_$div_mode"
    div_flags=()
    div_link=()
    [[ "$div_mode" == thinlto ]] &&
      { div_flags=(-flto=thin); div_link=(-flto=thin -fuse-ld=lld); }
    [[ "$div_mode" == fulllto ]] &&
      { div_flags=(-flto); div_link=(-flto -fuse-ld=lld); }
    local div_ok=yes
    run_raw "$div_stem.1.log" "$CLANG" -std=gnu11 -O0 -fno-inline \
      -fc99-inline-fallback "${div_flags[@]}" \
      -c "$CASES/extra_divergent_1.c" -o "$div_stem.1.o" || div_ok=no
    run_raw "$div_stem.2.log" "$CLANG" -std=gnu11 -O0 -fno-inline \
      -fc99-inline-fallback "${div_flags[@]}" \
      -c "$CASES/extra_divergent_2.c" -o "$div_stem.2.o" || div_ok=no
    run_raw "$div_stem.main.log" "$CLANG" -std=gnu11 -O0 \
      "${div_flags[@]}" -c "$CASES/extra_divergent_main.c" \
      -o "$div_stem.main.o" || div_ok=no
    if [[ "$div_ok" == yes ]] &&
       run_raw "$div_stem.link.log" "$CLANG" "${div_link[@]}" \
         "$div_stem.main.o" "$div_stem.1.o" "$div_stem.2.o" \
         -o "$div_stem.exe"; then
      div_run_rc=0
      run_raw "$div_stem.run.log" "$div_stem.exe" || div_run_rc=$?
      if [[ "$div_run_rc" -eq 0 ]]; then
        record "$table" "divergent-$div_mode" pass consistent-prevailing-body
      else
        record "$table" "divergent-$div_mode" fail "runtime-$div_run_rc"
      fi
    else
      record "$table" "divergent-$div_mode" fail compile-or-link
    fi
  done

  # T21 report: preserve the original undefined symbol on an address exit and
  # inventory the renamed definition on a pure-call object.
  {
    printf '%s\n' '--- pure fallback symbols'
    "$READELF" -sW "$RAW/warning_clang_pure_call_referenced_fW.o"
    printf '%s\n' '--- address-exit symbols'
    "$READELF" -sW "$RAW/warning_clang_address_taken_referenced_fW.o"
  } >"$OUT/t21_symbol_inventory.txt"
  if has_defined_symbol "$RAW/warning_clang_pure_call_referenced_fW.o" \
       f.c99if &&
     has_undefined_symbol \
       "$RAW/warning_clang_address_taken_referenced_fW.o" f; then
    record "$table" T21-symbol-inventory pass fallback-and-und-recorded
  else
    record "$table" T21-symbol-inventory fail inventory-mismatch
  fi
}

run_dual_compiler_contracts() {
  local table="$OUT/dual_compiler_contracts.csv"
  printf 'id,status,detail\n' >"$table"
  if [[ ! -x "$GCC" ]]; then
    record "$table" gcc-r6-build fail missing-xgcc
    return
  fi

  cat >"$CASES/dual_archive.c" <<'EOF'
inline int f(void) { return 3; }
int from_archive(void) { return f(); }
EOF
  cat >"$CASES/dual_main.c" <<'EOF'
inline int f(void) { return 3; }
extern int from_archive(void);
int main(void) { return !(f() + from_archive() == 6); }
EOF

  local archive_compiler main_compiler linker stem
  for archive_compiler in gcc clang; do
    if [[ "$archive_compiler" == gcc ]]; then
      main_compiler=clang
    else
      main_compiler=gcc
    fi
    for linker in bfd lld; do
      stem="$RAW/t16c_${archive_compiler}_${main_compiler}_${linker}"
      local ok=yes
      if [[ "$archive_compiler" == gcc ]]; then
        run_raw "$stem.archive.compile.log" gcc_r6 -std=gnu11 -O0 \
          -fno-inline -fc99-inline-fallback -c "$CASES/dual_archive.c" \
          -o "$stem.archive.o" || ok=no
      else
        run_raw "$stem.archive.compile.log" "$CLANG" -std=gnu11 -O0 \
          -fno-inline -fc99-inline-fallback -c "$CASES/dual_archive.c" \
          -o "$stem.archive.o" || ok=no
      fi
      run_raw "$stem.ar.log" "$AR" rcs "$stem.a" "$stem.archive.o" || ok=no

      if [[ "$main_compiler" == gcc ]]; then
        run_raw "$stem.main.compile.log" gcc_r6 -std=gnu11 -O0 \
          -fno-inline -fc99-inline-fallback -c "$CASES/dual_main.c" \
          -o "$stem.main.o" || ok=no
      else
        run_raw "$stem.main.compile.log" "$CLANG" -std=gnu11 -O0 \
          -fno-inline -fc99-inline-fallback -c "$CASES/dual_main.c" \
          -o "$stem.main.o" || ok=no
      fi

      local -a link_flags=()
      [[ "$linker" == lld ]] && link_flags=(-fuse-ld=lld)
      local link_rc=0
      if [[ "$main_compiler" == gcc ]]; then
        run_raw "$stem.link.log" gcc_r6 "${link_flags[@]}" \
          "$stem.main.o" "$stem.a" -o "$stem.exe" || link_rc=$?
      else
        run_raw "$stem.link.log" "$CLANG" "${link_flags[@]}" \
          "$stem.main.o" "$stem.a" -o "$stem.exe" || link_rc=$?
      fi
      local run_rc=0 c99if_defs=0
      if [[ "$ok" == yes && "$link_rc" -eq 0 ]]; then
        run_raw "$stem.run.log" "$stem.exe" || run_rc=$?
        c99if_defs="$("$READELF" -sW "$stem.exe" |
          awk '$7 != "UND" && $8 == "f.c99if" {n++} END {print n+0}')"
      fi
      if [[ "$ok" == yes && "$link_rc" -eq 0 && "$run_rc" -eq 0 &&
            "$c99if_defs" -eq 1 ]] &&
         ! rg -qi 'warning.*c99if|error.*c99if' "$stem.link.log"; then
        record "$table" \
          "$archive_compiler-archive/$main_compiler-main/$linker" pass \
          one-comdat-no-linker-diagnostic
      else
        record "$table" \
          "$archive_compiler-archive/$main_compiler-main/$linker" fail \
          "compile-$ok-link-$link_rc-run-$run_rc-defs-$c99if_defs"
      fi
    done
  done
}

run_parity_matrix() {
  local table="$OUT/parity_matrix.csv"
  local builtins="$ROOT/llvm/compiler-rt/lib/builtins"
  printf 'id,status,detail\n' >"$table"
  local source opt state stem off on text_off text_on text_delta c99if
  for source in extendsfdf2.c extendhfsf2.c truncdfsf2.c; do
    for opt in O2 Os; do
      for state in off on; do
        stem="$RAW/parity_${source%.c}_${opt}_${state}"
        local -a parity_flags=()
        [[ "$state" == on ]] && parity_flags=(-fc99-inline-fallback)
        run_raw "$stem.log" "$CLANG" -std=gnu11 "-$opt" \
          "${parity_flags[@]}" -Rpass=inline -Rpass-missed=inline \
          -c "$builtins/$source" -o "$stem.o"
        sed -n 's/^.*remark: /remark: /p' "$stem.log" |
          sort >"$stem.remarks"
        "$READELF" -sW "$stem.o" >"$stem.symbols.txt"
      done
      off="$RAW/parity_${source%.c}_${opt}_off"
      on="$RAW/parity_${source%.c}_${opt}_on"
      text_off="$(size -A "$off.o" |
        awk '$1 == ".text" {print $2 + 0}')"
      text_on="$(size -A "$on.o" |
        awk '$1 == ".text" {print $2 + 0}')"
      text_delta=$((text_on - text_off))
      c99if="$(awk '$8 ~ /\.c99if$/ {n++} END {print n+0}' \
        "$on.symbols.txt")"
      if cmp -s "$off.remarks" "$on.remarks" &&
         [[ "$text_delta" -eq 0 && "$c99if" -eq 0 ]]; then
        record "$table" "${source%.c}/$opt" pass \
          "text-off-$text_off-text-on-$text_on-delta-0-c99if-0"
      else
        record "$table" "${source%.c}/$opt" fail \
          "text-off-$text_off-text-on-$text_on-delta-$text_delta-c99if-$c99if"
      fi
    done
  done
}

run_gnu_inline_matrix() {
  local table="$OUT/gnu_inline_matrix.csv"
  printf 'id,status,detail\n' >"$table"
  cat >"$CASES/gnu_inline_plain.c" <<'EOF'
__attribute__((__gnu_inline__)) inline int f(int x) { return x + 1; }
int call(int x) { return f(x); }
EOF
  cat >"$CASES/gnu_inline_extern.c" <<'EOF'
extern __inline __attribute__((__gnu_inline__))
int f(int x) { return x + 1; }
int call(int x) { return f(x); }
EOF
  cat >"$CASES/gnu_inline_fortify.c" <<'EOF'
#include <stdio.h>
#include <string.h>
int fortified_copy_and_format(char *out, const char *in, unsigned long n) {
  char local[64];
  if (n > sizeof(local) - 1) n = sizeof(local) - 1;
  memcpy(local, in, n);
  local[n] = 0;
  return sprintf(out, "%s", local);
}
EOF
  local compiler case_name stem rc c99if_count diag_count
  local -a fortify_flags
  for compiler in gcc clang; do
    for case_name in plain extern fortify; do
      stem="$RAW/gnu_inline_${compiler}_${case_name}"
      fortify_flags=()
      [[ "$case_name" == fortify ]] && fortify_flags=(-D_FORTIFY_SOURCE=2)
      rc=0
      compile_cc "$compiler" "$stem.log" -std=gnu11 -O2 \
        -fc99-inline-fallback -Wc99-inline-fallback "${fortify_flags[@]}" \
        -S "$CASES/gnu_inline_${case_name}.c" -o "$stem.s" || rc=$?
      c99if_count="$(rg -o '[[:alnum:]_]+\.c99if' "$stem.s" |
        sort -u | wc -l || true)"
      c99if_count="${c99if_count//[[:space:]]/}"
      diag_count="$(rg -c \
        'C99 inline fallback|fallback external definition' "$stem.log" || true)"
      diag_count="${diag_count:-0}"
      if [[ "$rc" -eq 0 && "$c99if_count" -eq 0 &&
            "$diag_count" -eq 0 ]]; then
        record "$table" "$compiler/$case_name" pass gnu-inline-carveout
      else
        record "$table" "$compiler/$case_name" fail \
          "rc-$rc-c99if-$c99if_count-diag-$diag_count"
      fi
    done
  done
}

run_attribute_matrix() {
  local table="$OUT/attribute_matrix.csv"
  printf 'id,status,detail\n' >"$table"
  local visibility
  for visibility in default protected internal; do
    cat >"$CASES/attr_visibility_${visibility}.c" <<EOF
__attribute__((visibility("$visibility"))) inline int f(void) { return 7; }
int call(void) { return f(); }
EOF
  done
  cat >"$CASES/attr_pragma_visibility.c" <<'EOF'
#pragma GCC visibility push(default)
inline int f(void) { return 7; }
int call(void) { return f(); }
#pragma GCC visibility pop
EOF
  cat >"$CASES/attr_weak.c" <<'EOF'
__attribute__((weak)) inline int f(void) { return 7; }
int call(void) { return f(); }
EOF
  cat >"$CASES/attr_pragma_weak.c" <<'EOF'
#pragma weak f
inline int f(void) { return 7; }
int call(void) { return f(); }
EOF
  cat >"$CASES/attr_used.c" <<'EOF'
__attribute__((used)) inline int f(void) { return 7; }
int call(void) { return f(); }
EOF
  cat >"$CASES/attr_section.c" <<'EOF'
__attribute__((section(".resident"))) inline int f(void) { return 7; }
int call(void) { return f(); }
EOF
  cat >"$CASES/attr_alias.c" <<'EOF'
int target(void) { return 7; }
extern int f(void) __attribute__((alias("target")));
int call(void) { return f(); }
EOF
  cat >"$CASES/attr_ifunc.c" <<'EOF'
static int impl(void) { return 7; }
static void *resolve_f(void) { return (void *)impl; }
int f(void) __attribute__((ifunc("resolve_f")));
int call(void) { return f(); }
EOF
  cp "$CASES/w_constructor.c" "$CASES/attr_constructor.c"
  cp "$CASES/w_always_inline.c" "$CASES/attr_always_inline.c"
  cp "$CASES/w_noinline.c" "$CASES/attr_noinline.c"

  local compiler case_name stem rc status detail
  for compiler in gcc clang; do
    for case_name in visibility_default visibility_protected visibility_internal \
      pragma_visibility weak pragma_weak used constructor section alias ifunc \
      always_inline noinline; do
      stem="$RAW/attribute_${compiler}_${case_name}"
      rc=0
      compile_cc "$compiler" "$stem.base.log" -std=gnu11 -O0 -fno-inline \
        -c "$CASES/attr_${case_name}.c" -o "$stem.base.o" || rc=$?
      compile_cc "$compiler" "$stem.flag.log" -std=gnu11 -O0 -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback \
        -c "$CASES/attr_${case_name}.c" -o "$stem.flag.o" || rc=$?
      status=pass
      detail=attribute-contract
      if [[ "$case_name" == pragma_visibility ]]; then
        if ! has_fallback_contract "$stem.flag.o" ||
           rg -q 'excluded: visibility' "$stem.flag.log"; then
          status=fail
          detail=pragma-treated-as-literal
        fi
      elif [[ "$case_name" == weak && "$compiler" == gcc ]]; then
        # GCC rejects weak-on-inline and discards the attribute: frozen record.
        if ! has_fallback_contract "$stem.flag.o"; then
          status=fail
          detail=gcc-weak-record-diverged
        else
          detail=gcc-rejected-weak-record
        fi
      elif [[ "$case_name" == alias || "$case_name" == ifunc ]]; then
        if ! cmp -s "$stem.base.o" "$stem.flag.o" ||
           has_defined_symbol "$stem.flag.o" f.c99if ||
           rg -q 'C99 inline fallback|c99-inline-fallback' "$stem.flag.log"; then
          status=fail
          detail=noncandidate-polluted
        else
          detail=noncandidate-record
        fi
      elif [[ "$case_name" == always_inline ]]; then
        if ! cmp -s "$stem.base.o" "$stem.flag.o" ||
           has_defined_symbol "$stem.flag.o" f.c99if ||
           rg -q 'excluded:' "$stem.flag.log"; then
          status=fail
          detail=always-inline-polluted
        else
          detail=not-an-exclusion
        fi
      elif [[ "$case_name" == noinline ]]; then
        if ! has_fallback_contract "$stem.flag.o" ||
           ! rg -q \
             'emitting hidden COMDAT fallback|emitted a renamed fallback' \
             "$stem.flag.log" ||
           rg -q 'excluded:' "$stem.flag.log"; then
          status=fail
          detail=noinline-treated-as-exclusion
        else
          detail=not-an-exclusion
        fi
      elif ! cmp -s "$stem.base.o" "$stem.flag.o" ||
           has_defined_symbol "$stem.flag.o" f.c99if; then
        status=fail
        detail=exit-not-byte-identical
      elif [[ "$case_name" == visibility_* ]] &&
           ! rg -q 'excluded: visibility' "$stem.flag.log"; then
        status=fail
        detail=missing-visibility-warning
      elif [[ "$case_name" == weak || "$case_name" == pragma_weak ]] &&
           ! rg -q 'excluded: weak' "$stem.flag.log"; then
        status=fail
        detail=missing-weak-warning
      elif [[ "$case_name" == used || "$case_name" == constructor ||
              "$case_name" == section ]] &&
           ! rg -q "excluded: $case_name" "$stem.flag.log"; then
        status=fail
        detail="missing-$case_name-warning"
      fi
      [[ "$rc" -eq 0 ]] || { status=fail; detail="compile-$rc"; }
      record "$table" "$compiler/$case_name" "$status" "$detail"
    done
  done

  # T3b: any file-scope non-inline declaration flips to the external definition.
  cat >"$CASES/order_before.c" <<'EOF'
int f(void);
inline int f(void) { return 1; }
EOF
  cat >"$CASES/order_after.c" <<'EOF'
inline int f(void) { return 1; }
int f(void);
EOF
  cat >"$CASES/order_extern_before.c" <<'EOF'
extern int f(void);
inline int f(void) { return 1; }
EOF
  local order
  for compiler in gcc clang; do
    for order in before after extern_before; do
      stem="$RAW/order_${compiler}_${order}"
      rc=0
      compile_cc "$compiler" "$stem.log" -std=gnu11 -O0 -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback \
        -c "$CASES/order_${order}.c" -o "$stem.o" || rc=$?
      if [[ "$rc" -eq 0 ]] && has_defined_symbol "$stem.o" f &&
         ! has_defined_symbol "$stem.o" f.c99if &&
         ! rg -q '\[-Wc99-inline-fallback\]' "$stem.log"; then
        record "$table" "$compiler/T3b-$order" pass external-definition
      else
        record "$table" "$compiler/T3b-$order" fail "rc-$rc"
      fi
    done
  done
}

run_targeted_matrix() {
  local table="$OUT/targeted_matrix.csv"
  printf 'id,status,detail\n' >"$table"
  cat >"$CASES/target_main_normal.c" <<'EOF'
int main(void) { return 0; }
EOF
  cat >"$CASES/target_constructor_address.c" <<'EOF'
inline void f(void) __attribute__((constructor));
inline void f(void) {}
void (*saved)(void) = f;
void call(void) { f(); }
EOF
  cat >"$CASES/target_alias.c" <<'EOF'
int target(void) { return 1; }
extern int f(void) __attribute__((alias("target")));
int call(void) { return f(); }
EOF
  cat >"$CASES/target_always_inline.c" <<'EOF'
__attribute__((always_inline)) inline int f(void) { return 7; }
int call(void) { return f(); }
EOF
  cat >"$CASES/target_noinline.c" <<'EOF'
__attribute__((noinline)) inline int f(void) { return 7; }
int call(void) { return f(); }
EOF
  cat >"$CASES/target_static_inline.c" <<'EOF'
static inline int f(void) { return 7; }
int call(void) { return f(); }
EOF
  cat >"$CASES/target_main_plain.c" <<'EOF'
inline int main(void) { return 0; }
EOF
  cat >"$CASES/target_main_recursive.c" <<'EOF'
inline int main(void) { return main(); }
EOF

  local compiler case_name stem rc status detail
  for compiler in gcc clang; do
    for case_name in main_normal constructor_address alias always_inline \
      noinline static_inline; do
      stem="$RAW/target_${compiler}_${case_name}"
      rc=0
      if [[ "$case_name" == static_inline ]]; then
        compile_cc "$compiler" "$stem.base.log" -std=gnu11 -O0 -fno-inline \
          -c "$CASES/target_${case_name}.c" -o "$stem.base.o" || rc=$?
      fi
      compile_cc "$compiler" "$stem.log" -std=gnu11 -O0 -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback \
        -c "$CASES/target_${case_name}.c" -o "$stem.o" || rc=$?
      status=pass
      detail=targeted-contract
      if [[ "$case_name" == main_normal ]]; then
        if [[ "$rc" -ne 0 ]] || ! has_defined_symbol "$stem.o" main ||
           has_defined_symbol "$stem.o" main.c99if ||
           rg -q 'C99 inline fallback|c99-inline-fallback' "$stem.log"; then
          status=fail
          detail=main-exclusion
        fi
      elif [[ "$case_name" == constructor_address ]]; then
        if [[ "$rc" -ne 0 ]] ||
           ! rg -q 'excluded: constructor,address-taken' "$stem.log" ||
           has_defined_symbol "$stem.o" f.c99if; then
          status=fail
          detail=constructor-address-reasons
        fi
      elif [[ "$case_name" == alias ]]; then
        if [[ "$rc" -ne 0 ]] || has_defined_symbol "$stem.o" f.c99if ||
           rg -q 'C99 inline fallback|c99-inline-fallback' "$stem.log"; then
          status=fail
          detail=alias-noncandidate
        fi
      elif [[ "$case_name" == always_inline ]]; then
        if [[ "$rc" -ne 0 ]] || has_defined_symbol "$stem.o" f.c99if ||
           rg -q 'excluded:' "$stem.log"; then
          status=fail
          detail=always-inline-is-not-exclusion
        fi
      elif [[ "$case_name" == static_inline ]]; then
        if [[ "$rc" -ne 0 ]] || ! cmp -s "$stem.base.o" "$stem.o" ||
           has_defined_symbol "$stem.o" f.c99if ||
           rg -q 'C99 inline fallback|c99-inline-fallback' "$stem.log"; then
          status=fail
          detail=static-inline-polluted
        fi
      elif [[ "$rc" -ne 0 ]] || ! has_fallback_contract "$stem.o" ||
           ! rg -q \
             'emitting hidden COMDAT fallback|emitted a renamed fallback' \
             "$stem.log" ||
           rg -q 'excluded:' "$stem.log"; then
        status=fail
        detail=noinline-is-not-exclusion
      fi
      record "$table" "$compiler/$case_name" "$status" "$detail"
    done
  done

  # Frozen §3.8 record: the two frontends retain their pre-existing inline-main
  # diagnostic difference, while neither enters the fallback path.
  local main_shape
  for compiler in gcc clang; do
    for main_shape in main_plain main_recursive; do
      stem="$RAW/target_${compiler}_${main_shape}"
      rc=0
      compile_cc "$compiler" "$stem.log" -std=gnu11 -O0 -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback \
        -c "$CASES/target_${main_shape}.c" -o "$stem.o" || rc=$?
      status=record
      if [[ "$compiler" == clang ]]; then
        if [[ "$rc" -eq 0 ]] ||
           ! rg -q 'main.*not allowed.*inline' "$stem.log"; then
          status=fail
        fi
        detail=clang-rejects-inline-main
      else
        if [[ "$rc" -ne 0 ]] ||
           ! rg -q 'cannot inline function.*main' "$stem.log" ||
           has_defined_symbol "$stem.o" main.c99if; then
          status=fail
        fi
        detail=gcc-warns-and-keeps-main
      fi
      if rg -q 'C99 inline fallback|c99-inline-fallback' "$stem.log"; then
        status=fail
        detail=fallback-diagnostic-leak
      fi
      record "$table" "$compiler/$main_shape" "$status" "$detail"
    done
  done
}

run_reason_matrix() {
  local table="$OUT/reason_matrix.csv"
  printf 'id,status,detail\n' >"$table"
  cat >"$CASES/reason_weak_address.c" <<'EOF'
#pragma weak f
inline int f(int x) { return x + 1; }
void *address(void) { return (void *)&f; }
int call(int x) { return f(x); }
EOF
  cat >"$CASES/reason_visibility.c" <<'EOF'
static int state = 3;
__attribute__((visibility("default")))
inline int f(int x) { return x + state; }
int call(int x) { return f(x); }
EOF
  cat >"$CASES/reason_used.c" <<'EOF'
__attribute__((used))
inline int f(int x) {
  static int local_state;
  return x + ++local_state;
}
int call(int x) { return f(x); }
EOF

  local compiler case_name expected stem rc
  for compiler in gcc clang; do
    for case_name in weak_address visibility used; do
      case "$case_name" in
        weak_address) expected='weak,address-taken' ;;
        visibility) expected=visibility ;;
        used) expected=used ;;
      esac
      stem="$RAW/reason_${compiler}_${case_name}"
      rc=0
      compile_cc "$compiler" "$stem.log" -std=gnu11 -O0 -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback \
        -c "$CASES/reason_${case_name}.c" -o "$stem.o" || rc=$?
      if [[ "$rc" -eq 0 ]] &&
         rg -q "excluded: $expected" "$stem.log" &&
         ! has_defined_symbol "$stem.o" f.c99if; then
        record "$table" "$compiler/$case_name" pass "$expected"
      else
        record "$table" "$compiler/$case_name" fail "rc-$rc-expected-$expected"
      fi
    done
  done
}

run_t21_scan() {
  local table="$OUT/t21_scan.csv"
  local report="$OUT/t21_static_scan.txt"
  printf 'id,status,detail\n' >"$table"
  : >"$report"
  local compiler shape state stem rc
  for compiler in gcc clang; do
    for shape in pure address; do
      for state in baseline feature; do
        stem="$RAW/t21_${compiler}_${shape}_${state}"
        local -a t21_flags=()
        [[ "$state" == feature ]] &&
          t21_flags=(-fc99-inline-fallback -Wc99-inline-fallback)
        rc=0
        compile_cc "$compiler" "$stem.log" -std=gnu11 -O0 -fno-inline \
          "${t21_flags[@]}" -c "$CASES/w_${shape}.c" -o "$stem.o" || rc=$?
        "$READELF" -sW "$stem.o" >"$stem.symbols.txt"
        awk '$7 == "UND" && $8 != "" {print $8}' "$stem.symbols.txt" |
          sort -u >"$stem.und"
        printf '%s/%s/%s compile_rc=%s\n' \
          "$compiler" "$shape" "$state" "$rc" >>"$report"
      done

      comm -23 "$RAW/t21_${compiler}_${shape}_baseline.und" \
        "$RAW/t21_${compiler}_${shape}_feature.und" \
        >"$RAW/t21_${compiler}_${shape}.und_baseline_only"
      comm -13 "$RAW/t21_${compiler}_${shape}_baseline.und" \
        "$RAW/t21_${compiler}_${shape}_feature.und" \
        >"$RAW/t21_${compiler}_${shape}.und_feature_only"
      {
        printf '%s/%s baseline-only UND:\n' "$compiler" "$shape"
        sed 's/^/  /' "$RAW/t21_${compiler}_${shape}.und_baseline_only"
        printf '%s/%s feature-only UND:\n' "$compiler" "$shape"
        sed 's/^/  /' "$RAW/t21_${compiler}_${shape}.und_feature_only"
      } >>"$report"

      if [[ "$shape" == address ]]; then
        if cmp -s "$RAW/t21_${compiler}_${shape}_baseline.und" \
             "$RAW/t21_${compiler}_${shape}_feature.und"; then
          record "$table" "$compiler/address-UND-diff" pass identical
        else
          record "$table" "$compiler/address-UND-diff" fail changed
        fi
      elif rg -qx f "$RAW/t21_${compiler}_${shape}.und_baseline_only" &&
           [[ ! -s "$RAW/t21_${compiler}_${shape}.und_feature_only" ]] &&
           has_defined_symbol "$RAW/t21_${compiler}_${shape}_feature.o" \
             f.c99if; then
        record "$table" "$compiler/pure-UND-diff" pass \
          f-replaced-by-f.c99if
      else
        record "$table" "$compiler/pure-UND-diff" fail unexpected-diff
      fi
    done
  done

  local elf_file elf_count=0 symbol_count=0 malformed=0
  printf '%s\n' 'local ELF .c99if inventory (raw and @suffix-stripped):' \
    >>"$report"
  while IFS= read -r elf_file; do
    if ! "$READELF" -h "$elf_file" >/dev/null 2>&1; then
      continue
    fi
    elf_count=$((elf_count + 1))
    while IFS= read -r symbol; do
      [[ -n "$symbol" ]] || continue
      symbol_count=$((symbol_count + 1))
      printf '  %s raw=%s stripped=%s\n' \
        "$elf_file" "$symbol" "${symbol%%@*}" >>"$report"
      if [[ "${symbol%%@*}" =~ \.c99if\.[0-9]+$ ]]; then
        malformed=$((malformed + 1))
      fi
    done < <("$READELF" -sW "$elf_file" 2>/dev/null |
      awk '$8 ~ /\.c99if($|[.@])/ {print $8}')
  done < <(find "$RAW" -maxdepth 1 -type f | sort)
  printf 'elf_files_scanned=%s\nc99if_symbol_rows=%s\nnumeric_suffixes=%s\n' \
    "$elf_count" "$symbol_count" "$malformed" >>"$report"
  if [[ "$elf_count" -gt 0 && "$symbol_count" -gt 0 &&
        "$malformed" -eq 0 ]]; then
    record "$table" local-ELF-inventory pass \
      "elf-$elf_count-symbols-$symbol_count-numeric-suffix-0"
  else
    record "$table" local-ELF-inventory fail \
      "elf-$elf_count-symbols-$symbol_count-malformed-$malformed"
  fi
}

printf 'compiler=%s\n' "$("$CLANG" --version | head -1)" >"$OUT/environment.txt"
printf 'host=%s\n' "$(uname -a)" >>"$OUT/environment.txt"

run_address_matrix
run_vla_matrix
run_warning_matrix
run_release_matrix
run_record_cells
run_extra_contracts
run_dual_compiler_contracts
run_parity_matrix
run_gnu_inline_matrix
run_attribute_matrix
run_targeted_matrix
run_reason_matrix
run_t21_scan

for table in address_matrix vla_matrix warning_matrix release_matrix \
             record_cells extra_contracts dual_compiler_contracts \
             parity_matrix gnu_inline_matrix attribute_matrix targeted_matrix \
             reason_matrix t21_scan; do
  rows="$(($(wc -l <"$OUT/$table.csv") - 1))"
  failed="$(awk -F, '$2 == "fail" {n++} END {print n+0}' "$OUT/$table.csv")"
  printf '%s rows=%s failed=%s\n' "$table" "$rows" "$failed"
done | tee "$OUT/summary.txt"

if [[ "$FAILURES" -ne 0 ]]; then
  printf 'resident matrix failed: %d cells\n' "$FAILURES" >&2
  exit 1
fi
printf 'resident matrix passed\n'
set +x
exec 9>&-
