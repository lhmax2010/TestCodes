#!/usr/bin/env bash
# Generate adversarial C/C++ test cases for C99 inline fallback Phase 1.
set -euo pipefail
WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
CASES="$WS/tests/results/adversarial/cases"
mkdir -p "$CASES"
cd "$CASES"

# Providers used by cases that rely on baseline UND behaviour
cat > provider_f_int.c <<'EOF'
int f(int x) { return x + 1; }
EOF
cat > provider_f_void3.c <<'EOF'
int f(void) { return 3; }
EOF
cat > provider_f_void5.c <<'EOF'
int f(void) { return 5; }
EOF
cat > provider_f_void9.c <<'EOF'
int f(void) { return 9; }
EOF
cat > provider_b1.c <<'EOF'
int f(int (*p)(int)) { return p == 0 ? 5 : 0; }
EOF
cat > provider_b2.c <<'EOF'
int f(int x, ...) { return x; }
EOF
cat > provider_b3.c <<'EOF'
typedef int (*fp_t)(int);
fp_t pick(fp_t p) { return p; }
int f(int x) { return x + 1; }
EOF
cat > provider_c3.c <<'EOF'
int f(int n) { return n > 1 ? n * f(n - 1) : 1; }
EOF

# A: comma/statement-expression address-taking

cat > a1_void_discard.c <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) { (void)f; return f(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
EOF

cat > a2_comma_call.c <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) { return (0, f)(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
EOF

cat > a3_stmt_expr.c <<'EOF'
inline int f(int x) { return x + 1; }
int (*saved)(int);
int call(int x) { saved = ({ f; }); return f(x); }
int main(void) { return call(41) == 42 && saved(1) == 2 ? 0 : 1; }
EOF

cat > a4_comma_ptr.c <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) { int (*p)(int) = (0, f); return p(x) + f(0); }
int main(void) { return call(41) == 43 ? 0 : 1; }
EOF

# B: same CallBase multi-use / address-taking through argument

cat > b1_f_of_f.c <<'EOF'
inline int f(int (*p)(int)) { return p == 0 ? 5 : 0; }
int call(void) { return f(f); }
int main(void) { return call() == 0 ? 0 : 1; }
EOF

cat > b2_varargs_two.c <<'EOF'
inline int f(int x, ...) { return x; }
int call(void) { return f(7, f, f); }
int main(void) { return call() == 7 ? 0 : 1; }
EOF

cat > b3_g_f_call.c <<'EOF'
typedef int (*fp_t)(int);
inline int f(int x) { return x + 1; }
fp_t pick(fp_t p) { return p; }
int call(int x) { return pick(f)(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
EOF

cat > b4_addr_and_call.c <<'EOF'
inline int f(int x) { return x + 1; }
int (*saved)(int) = f;
int call(int x) { return saved(x) + f(0); }
int main(void) { return call(41) == 43 ? 0 : 1; }
EOF

# C: recursion, mutual recursion, musttail, builtin_expect

cat > c1_recursion.c <<'EOF'
inline int f(int n) { return n > 1 ? n * f(n - 1) : 1; }
int main(void) { return f(5) == 120 ? 0 : 1; }
EOF

cat > c2_mutual.c <<'EOF'
inline int h(int n);
inline int f(int n) { return n > 0 ? h(n - 1) + 1 : 0; }
inline int h(int n) { return n > 0 ? f(n - 1) + 1 : 0; }
int main(void) { return f(6) == 6 ? 0 : 1; }
EOF

cat > c3_recursion_addr.c <<'EOF'
inline int f(int n) { int (*p)(int) = f; return n > 1 ? n * p(n - 1) : 1; }
int main(void) { return f(5) == 120 ? 0 : 1; }
EOF

cat > c4_musttail.c <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) { __attribute__((musttail)) return f(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
EOF

cat > c5_builtin_expect.c <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) { return __builtin_expect(f(x) > 40, 1) ? f(x) : 0; }
int main(void) { return call(41) == 42 ? 0 : 1; }
EOF

# D: attribute combinations, pragma weak, pragma visibility

cat > d1_ctor_used_addr.c <<'EOF'
inline void f(void) __attribute__((constructor, used));
inline void f(void) { }
void (*saved)(void) = f;
void call(void) { f(); }
int main(void) { return 0; }
EOF

cat > d2_section_used.c <<'EOF'
inline int f(void) __attribute__((section(".advsec"), used));
inline int f(void) { return 3; }
int call(void) { return f(); }
int main(void) { return call() == 3 ? 0 : 1; }
EOF

cat > d3_pragma_vis_hidden.c <<'EOF'
#pragma GCC visibility push(hidden)
inline int f(int x) { return x + 1; }
int neighbor(int x) { return x - 1; }
#pragma GCC visibility pop
int call(int x) { return f(x) + neighbor(0); }
int main(void) { return call(41) == 41 ? 0 : 1; }
EOF

cat > d4_pragma_weak_before.c <<'EOF'
#pragma weak f
inline int f(void) { return 9; }
int call(void) { return f(); }
int main(void) { return call() == 9 ? 0 : 1; }
EOF

cat > d5_pragma_weak_after.c <<'EOF'
inline int f(void) { return 9; }
#pragma weak f
int call(void) { return f(); }
int main(void) { return call() == 9 ? 0 : 1; }
EOF

cat > d6_weak_redecl.c <<'EOF'
inline int f(void);
inline int f(void) __attribute__((weak));
inline int f(void) { return 9; }
int call(void) { return f(); }
int main(void) { return call() == 9 ? 0 : 1; }
EOF

cat > d7_visibility_literal.c <<'EOF'
inline int f(int x) __attribute__((visibility("hidden")));
inline int f(int x) { return x + 1; }
int call(int x) { return f(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
EOF

cat > d8_alias_string_ref.c <<'EOF'
inline int f(void) { return 5; }
extern int g(void) __attribute__((alias("f")));
int call(void) { return g(); }
int main(void) { return call() == 5 ? 0 : 1; }
EOF

cat > d9_ifunc.c <<'EOF'
static int impl(void) { return 11; }
static void *resolve_f(void) { return (void *)impl; }
inline int f(void) __attribute__((ifunc("resolve_f")));
int call(void) { return f(); }
int main(void) { return call() == 11 ? 0 : 1; }
EOF

# E: macro-defined inline functions, diagnostic location

cat > e1_header.h <<'EOF'
#ifndef E1_HEADER_H
#define E1_HEADER_H
#define DEF_F inline int f(int x) { return x + 1; }
DEF_F
#endif
EOF

cat > e1_macro_header.c <<'EOF'
#include "e1_header.h"
int call(int x) { return f(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
EOF

cat > e2_used_redecl.c <<'EOF'
inline int f(void);
inline int f(void) __attribute__((used));
inline int f(void) { return 3; }
int call(void) { return f(); }
int main(void) { return call() == 3 ? 0 : 1; }
EOF

# F: asm labels and collisions

cat > f1_asm_label.c <<'EOF'
inline int f(void) __asm__("h");
inline int f(void) { return 21; }
int call(void) { return f(); }
int main(void) { return call() == 21 ? 0 : 1; }
EOF

cat > f2_asm_collision.c <<'EOF'
int z(void) __asm__("h.c99if");
int z(void) { return 2; }
inline int f(void) __asm__("h");
inline int f(void) { return 21; }
int call(void) { return f() + z(); }
EOF

cat > f3_two_candidate_collision.c <<'EOF'
inline int f(void) { return 1; }
inline int g(void) __asm__("f");
inline int g(void) { return 2; }
int call(void) { return f() + g(); }
int main(void) { return call() == 3 ? 0 : 1; }
EOF

# G: gnu89 mode

cat > g1_gnu89.c <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) { return f(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
EOF

# H: C++ no-op

cat > h1_cxx.cpp <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) { return f(x); }
int main() { return call(41) == 42 ? 0 : 1; }
EOF

# I: LTO, archive, shared library

cat > i1_tu_a.c <<'EOF'
inline int f(int x) { return x + 1; }
int a_fn(int x) { return f(x); }
EOF

cat > i1_tu_b.c <<'EOF'
inline int f(int x) { return x + 1; }
int a_fn(int);
int b_fn(int x) { return f(x) + 1; }
int main(void) { return (a_fn(41) == 42 && b_fn(41) == 43) ? 0 : 1; }
EOF

cat > i3_tu_a.c <<'EOF'
inline int f(int x) { return x + 1; }
int a_fn(int x) { return f(x); }
EOF

cat > i3_tu_b.c <<'EOF'
inline int f(int x) { return x + 1; }
int b_fn(int x) { return f(x) + 1; }
EOF

cat > i3_main.c <<'EOF'
int a_fn(int);
int b_fn(int);
int main(void) { return (a_fn(41) == 42 && b_fn(41) == 43) ? 0 : 1; }
EOF

cat > i5_shared.c <<'EOF'
inline int f(int x) { return x + 1; }
int sh_call(int x) { return f(x); }
EOF

cat > i5_main.c <<'EOF'
int sh_call(int);
int main(void) { return sh_call(41) == 42 ? 0 : 1; }
EOF

cat > i4_lto_inline.c <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) { return f(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
EOF

# J: definition / declaration ordering (review clue F-01/F-02)

cat > j1_def_then_inline_redecl.c <<'EOF'
inline int f(int x) { return x + 1; }
inline int f(int x);
int call(int x) { return f(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
EOF

cat > j2_decl_call_def.c <<'EOF'
inline int f(int x);
int call(int x) { return f(x); }
inline int f(int x) { return x + 1; }
int main(void) { return call(41) == 42 ? 0 : 1; }
EOF

cat > j3_def_redecl_call.c <<'EOF'
inline int f(int x) { return x + 1; }
inline int f(int x);
int call(int x) { return f(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
EOF

cat > j4_multi_redecl.c <<'EOF'
inline int f(int x);
inline int f(int x) { return x + 1; }
inline int f(int x);
inline int f(int x);
int call(int x) { return f(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
EOF

cat > j5_decl_def_control.c <<'EOF'
inline int f(int x);
inline int f(int x) { return x + 1; }
int call(int x) { return f(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
EOF

# K: misc

cat > k1_two_candidates_split.c <<'EOF'
inline int f(int x) { return x + 1; }
inline int g(int x) { return x + 2; }
int (*saved)(int) = f;
int call(int x) { return g(x) + saved(0); }
int main(void) { return call(40) == 43 ? 0 : 1; }
EOF

cat > k2_dead_static_caller.c <<'EOF'
inline int f(int x) { return x + 1; }
static int dead(int x) { return f(x); }
int main(void) { return 0; }
EOF

cat > k3_sizeof_call_plus_call.c <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) { int s = (int)sizeof(f(0)); return f(x) + s; }
int main(void) { return call(38) == 43 ? 0 : 1; }
EOF

cat > k4_vm_sizeof_call.c <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) { return (int)sizeof(int[f(x)]) + f(0); }
int main(void) { return call(10) == 45 ? 0 : 1; }
EOF

cat > k5_noinline_attr.c <<'EOF'
inline int f(int x) __attribute__((noinline));
inline int f(int x) { return x + 1; }
int call(int x) { return f(x) + f(x + 1); }
int main(void) { return call(20) == 43 ? 0 : 1; }
EOF

cat > k6_always_inline.c <<'EOF'
inline int f(int x) __attribute__((always_inline));
inline int f(int x) { return x + 1; }
int call(int x) { return f(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
EOF

cat > k7_full_inline_count0.c <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) { return f(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
EOF

cat > k10_nested_fn.c <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) { auto int nested(int); int nested(int y) { return f(y); } return nested(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
EOF

cat > k11_c23.c <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) { return f(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
EOF

cat > k12_divergent_a.c <<'EOF'
inline int f(void) { return 1; }
int a_fn(void) { return f(); }
EOF

cat > k12_divergent_b.c <<'EOF'
inline int f(void) { return 2; }
int a_fn(void);
int b_fn(void) { return f(); }
int main(void) { return a_fn() * 10 + b_fn(); }
EOF

cat > k14_ffunction_sections.c <<'EOF'
inline int f(int x) { return x + 1; }
int call(int x) { return f(x); }
int main(void) { return call(41) == 42 ? 0 : 1; }
EOF

echo "Generated $(find . -maxdepth 1 -type f | wc -l) files in $CASES"
