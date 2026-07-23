#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/artifacts/r4-warning-matrix"
CASES="$OUT/cases"
INSTALL="${INSTALL:-$ROOT/builds/gcc-r4-install}"
SYS="${SYS:-/home/linhao/GBS-ROOT-TIZEN-UNIFIED-LLVM/local/BUILD-ROOTS/scratch.armv7l.0}"
CLANG="${CLANG:-/home/linhao/Toolchain/development/MLGO/llvm_optimize_docs/codex-verification-round3-results-20260710/builds/llvm-r3-build/bin/clang}"
GCC="${GCC:-$INSTALL/usr/bin/armv7l-tizen-linux-gnueabi-gcc}"
COMPILERS="${COMPILERS:-gcc clang}"

mkdir -p "$OUT" "$CASES"
export PATH="$INSTALL/usr/bin:$PATH"
export LD_LIBRARY_PATH="$INSTALL/usr/lib64:$INSTALL/usr/lib:${LD_LIBRARY_PATH:-}"

count_pattern() {
  local pattern="$1" file="$2"
  (rg -o "$pattern" "$file" || true) | wc -l
}

compile_case() {
  local compiler="$1" source="$2" object="$3" log="$4"
  shift 4
  if [ "$compiler" = gcc ]; then
    "$GCC" -std=gnu11 -O0 -fno-inline -fPIC "$@" -c "$source" \
      -o "$object" >"$log" 2>&1
  else
    "$CLANG" --target=armv7l-tizen-linux-gnueabi --sysroot="$SYS" \
      -std=gnu11 -O0 -fno-inline -fPIC "$@" -c "$source" \
      -o "$object" >"$log" 2>&1
  fi
}

write_case() {
  local scenario="$1" referenced="$2" path="$3"
  local prefix="" attr="" use=""
  case "$scenario" in
    pure_call) ;;
    address_taken) ;;
    address_only) ;;
    weak) prefix=$'#pragma weak f\n' ;;
    visibility) attr='__attribute__((visibility("default"))) ' ;;
    used) attr='__attribute__((used)) ' ;;
  esac

  if [ "$referenced" = referenced ]; then
    if [ "$scenario" = address_taken ]; then
      use=$'int call(void) { return f(); }\nvoid *addr(void) { return (void *)&f; }'
    elif [ "$scenario" = address_only ]; then
      use='void *addr(void) { return (void *)&f; }'
    else
      use='int call(void) { return f(); }'
    fi
  else
    use='int keep(void) { return 0; }'
  fi

  cat >"$path" <<EOF_CASE
${prefix}${attr}inline int f(void) { return 7; }
${use}
EOF_CASE
}

printf '%s\n' \
  'compiler,scenario,reference,flags,status,inventory_count,audit_count,excluded_count,reason,c99if_count,detail' \
  >"$OUT/matrix.csv"

for compiler in $COMPILERS; do
  for scenario in pure_call address_taken weak visibility used; do
    for reference in referenced unreferenced; do
      source="$CASES/${scenario}.${reference}.c"
      write_case "$scenario" "$reference" "$source"
      for flagset in W f fW; do
        case "$flagset" in
          W) flags=(-Wc99-inline-fallback) ;;
          f) flags=(-fc99-inline-fallback) ;;
          fW) flags=(-fc99-inline-fallback -Wc99-inline-fallback) ;;
        esac

        stem="$OUT/${compiler}.${scenario}.${reference}.${flagset}"
        status=pass
        detail=ok
        if ! compile_case "$compiler" "$source" "$stem.o" "$stem.log" "${flags[@]}"; then
          status=fail
          detail=compile_failed
        fi

        inventory_count="$(count_pattern 'still requires an external definition|may need a fallback external definition' "$stem.log")"
        audit_count="$(count_pattern 'emitting hidden COMDAT fallback definition|emitted a renamed fallback external definition' "$stem.log")"
        excluded_count="$(count_pattern 'not emitting C99 inline fallback' "$stem.log")"
        c99if_count=0
        if [ -f "$stem.o" ]; then
          readelf -s -W "$stem.o" >"$stem.sym" 2>&1 || true
          c99if_count="$(count_pattern 'FUNC.* f\.c99if$' "$stem.sym")"
        fi

        expected_inventory=0
        expected_audit=0
        expected_excluded=0
        expected_c99if=0
        expected_reason=""
        if [ "$reference" = referenced ]; then
          case "$flagset" in
            W) expected_inventory=1 ;;
            f)
              if [ "$scenario" = pure_call ]; then expected_c99if=1; fi
              ;;
            fW)
              if [ "$scenario" = pure_call ]; then
                expected_audit=1
                expected_c99if=1
              else
                expected_excluded=1
              fi
              ;;
          esac
          case "$scenario" in
            address_taken) expected_reason=address-taken ;;
            weak) expected_reason=weak ;;
            visibility) expected_reason=visibility ;;
            used) expected_reason=used ;;
          esac
        fi

        reason=none
        for candidate in address-taken visibility weak used; do
          if rg -q "excluded: $candidate" "$stem.log"; then
            reason="$candidate"
            break
          fi
        done

        if [ "$inventory_count" -ne "$expected_inventory" ] ||
           [ "$audit_count" -ne "$expected_audit" ] ||
           [ "$excluded_count" -ne "$expected_excluded" ] ||
           [ "$c99if_count" -ne "$expected_c99if" ]; then
          status=fail
          detail=count_or_symbol_mismatch
        fi
        if [ -n "$expected_reason" ] && [ "$flagset" != f ] &&
           [ "$reason" != "$expected_reason" ]; then
          status=fail
          detail=missing_exclusion_reason
        fi
        if [ -z "$expected_reason" ] && [ "$reason" != none ]; then
          status=fail
          detail=unexpected_exclusion_reason
        fi

        printf '%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n' \
          "$compiler" "$scenario" "$reference" "$flagset" "$status" \
          "$inventory_count" "$audit_count" "$excluded_count" "$reason" \
          "$c99if_count" "$detail" >>"$OUT/matrix.csv"
      done
    done
  done
done

source="$CASES/address_only.referenced.c"
write_case address_only referenced "$source"
for compiler in $COMPILERS; do
  stem="$OUT/${compiler}.address_only.referenced.fW"
  status=pass
  detail=ok
  if ! compile_case "$compiler" "$source" "$stem.o" "$stem.log" \
      -fc99-inline-fallback -Wc99-inline-fallback; then
    status=fail
    detail=compile_failed
  fi

  inventory_count="$(count_pattern 'still requires an external definition|may need a fallback external definition' "$stem.log")"
  audit_count="$(count_pattern 'emitting hidden COMDAT fallback definition|emitted a renamed fallback external definition' "$stem.log")"
  excluded_count="$(count_pattern 'not emitting C99 inline fallback' "$stem.log")"
  reason=none
  rg -q 'excluded: address-taken' "$stem.log" && reason=address-taken
  c99if_count=0
  if [ -f "$stem.o" ]; then
    readelf -s -W "$stem.o" >"$stem.sym" 2>&1 || true
    c99if_count="$(count_pattern 'FUNC.* f\.c99if$' "$stem.sym")"
  fi

  if [ "$inventory_count" -ne 0 ] || [ "$audit_count" -ne 0 ] ||
     [ "$excluded_count" -ne 1 ] || [ "$reason" != address-taken ] ||
     [ "$c99if_count" -ne 0 ]; then
    status=fail
    detail=address_only_exclusion_mismatch
  fi

  printf '%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n' \
    "$compiler" address_only referenced fW "$status" \
    "$inventory_count" "$audit_count" "$excluded_count" "$reason" \
    "$c99if_count" "$detail" >>"$OUT/matrix.csv"
done

if rg -q ',fail,' "$OUT/matrix.csv"; then
  exit 1
fi
