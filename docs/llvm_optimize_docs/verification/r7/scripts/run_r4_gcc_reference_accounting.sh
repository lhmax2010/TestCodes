#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/artifacts/r4-gcc-reference-accounting"
CASES="$OUT/cases"
INSTALL="${INSTALL:-$ROOT/builds/gcc-r4-install}"
GCC="${GCC:-$INSTALL/usr/bin/armv7l-tizen-linux-gnueabi-gcc}"

mkdir -p "$OUT" "$CASES"
export PATH="$INSTALL/usr/bin:$PATH"
export LD_LIBRARY_PATH="$INSTALL/usr/lib64:$INSTALL/usr/lib:${LD_LIBRARY_PATH:-}"

cat >"$CASES/plain_direct.c" <<'EOF'
inline int f(void) { return 7; }
int g(void) { return f(); }
EOF

cat >"$CASES/parenthesized_direct.c" <<'EOF'
inline int f(void) { return 7; }
int g(void) { return (f)(); }
EOF

cat >"$CASES/explicit_address.c" <<'EOF'
inline int f(void) { return 7; }
void *g(void) { return (void *)&f; }
EOF

cat >"$CASES/global_initializer.c" <<'EOF'
inline int f(void) { return 7; }
void *volatile p = (void *)&f;
int g(void) { return p != 0; }
EOF

printf '%s\n' 'case,status,fallback_symbol,external_f,address_warning' \
  >"$OUT/assertions.csv"

overall=0
for name in plain_direct parenthesized_direct explicit_address global_initializer; do
  source="$CASES/$name.c"
  object="$OUT/$name.o"
  log="$OUT/$name.log"
  sym="$OUT/$name.sym"

  "$GCC" -std=gnu11 -O0 -fno-inline -fPIC -fc99-inline-fallback \
    -Wc99-inline-fallback -c "$source" -o "$object" >"$log" 2>&1
  readelf -s -W "$object" >"$sym"

  fallback=no
  external=no
  warning=no
  rg -q 'f\.c99if$' "$sym" && fallback=yes
  rg -q 'UND f$' "$sym" && external=yes
  rg -q 'excluded: address-taken' "$log" && warning=yes

  status=pass
  case "$name" in
    plain_direct|parenthesized_direct)
      [ "$fallback" = yes ] && [ "$external" = no ] && [ "$warning" = no ] || status=fail
      ;;
    explicit_address|global_initializer)
      [ "$fallback" = no ] && [ "$external" = yes ] && [ "$warning" = yes ] || status=fail
      ;;
  esac

  printf '%s,%s,%s,%s,%s\n' "$name" "$status" "$fallback" "$external" "$warning" \
    >>"$OUT/assertions.csv"
  [ "$status" = pass ] || overall=1
done

exit "$overall"
