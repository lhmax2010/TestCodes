#!/usr/bin/env bash
# Adversarial C99 inline fallback test runner (Phase 1).
# Generates raw logs under tests/results/adversarial/logs/ and writes
# tests/results/adversarial/adversarial.csv.
#
# Verdicts:
#   PASS       - contract satisfied
#   FAIL       - contract violated (BLOCKER/MAJOR)
#   SUSPICIOUS - ambiguous / requires further review
#   RECORD     - frozen baseline divergence (safe, per spec §3.8)
#   ENV        - environment limitation (e.g. no C++ frontend, unsupported syntax)
set -u

# Disable LLVM crash-reporter symbolization so expected "loud failure" crashes
# (e.g. d8_alias_string_ref) do not stall for minutes waiting on llvm-symbolizer.
export LLVM_DISABLE_SYMBOLIZATION=1

WS=/home/toolchain/development/AI_Comparision/Kimi_Code_Workspace
ADV="$WS/tests/results/adversarial"
CASES="$ADV/cases"
LOGS="$ADV/logs"
CLANG="$WS/build/llvm-r6/bin/clang"
CLANGXX="$WS/build/llvm-r6/bin/clang++"
GCC="$WS/build/gcc-r6/install/bin/gcc"
LLD="$WS/build/llvm-r6/bin/ld.lld"
CSV="$ADV/adversarial.csv"

mkdir -p "$LOGS"

# -----------------------------------------------------------------------------
# CSV / evidence helpers
# -----------------------------------------------------------------------------
row() {
  printf '%s,%s,%s,%s,%s,%s\n' "$1" "$2" "$3" "$4" "$5" "$6" >>"$CSV"
}

stem() { echo "$LOGS/$1.$2.$3"; }

log_artifact() { echo "$LOGS"; }

# Compile a single file.  Returns rc via global RET.
compile_one() {
  local compiler="$1" stem="$2"; shift 2
  if [ "$compiler" = clang ]; then
    "$CLANG" "$@" >"$stem.compile.log" 2>&1
  else
    "$GCC" "$@" >"$stem.compile.log" 2>&1
  fi
  RET=$?
  echo "$RET" >"$stem.compile.rc"
}

# Link and run an executable using the same compiler driver.
link_run() {
  local compiler="$1" stem="$2"; shift 2
  if [ "$compiler" = clang ]; then
    "$CLANG" "$@" -o "$stem.exe" >"$stem.link.log" 2>&1
  else
    "$GCC" "$@" -o "$stem.exe" >"$stem.link.log" 2>&1
  fi
  local lrc=$?
  echo "$lrc" >"$stem.link.rc"
  if [ "$lrc" -ne 0 ]; then
    echo "link_failed" >"$stem.run.rc"
    return 1
  fi
  "$stem.exe" >"$stem.run.log" 2>&1
  local rrc=$?
  echo "$rrc" >"$stem.run.rc"
  return "$rrc"
}

# Symbol / relocation inspection
readelf_o() {
  local stem="$1"
  [ -e "$stem.o" ] || return 0
  readelf -sW "$stem.o" >"$stem.readelf.txt" 2>&1
  readelf -rW "$stem.o" >"$stem.reloc.txt" 2>&1
  readelf -gW "$stem.o" >"$stem.groups.txt" 2>&1
  objdump -d "$stem.o" >"$stem.disasm.txt" 2>&1
}

# Count symbol occurrences in readelf output
sym_count() {
  local file="$1" name="$2"
  awk -v name="$name" '$8 == name {n++} END {print n+0}' "$file"
}

# Check if symbol is present (any binding/visibility, non-UND)
has_defined_sym() {
  local file="$1" name="$2"
  awk -v name="$name" '$7 != "UND" && $8 == name {found=1} END {exit !found}' "$file"
}

has_und_sym() {
  local file="$1" name="$2"
  awk -v name="$name" '$7 == "UND" && $8 == name {found=1} END {exit !found}' "$file"
}

# Check reason text in compile log
has_reason() {
  local stem="$1" reason="$2"
  grep -qE "excluded:.*$reason" "$stem.compile.log" 2>/dev/null
}

has_inventory() {
  local stem="$1" name="$2"
  # Match either Clang ASCII quotes or GCC Unicode left/right single quotation marks
  # by searching the warning line for the function name and the "referenced" keyword.
  grep -E "C99 inline function" "$stem.compile.log" 2>/dev/null | grep -F "$name" | grep -qE "referenced"
}

has_audit() {
  local stem="$1" name="$2"
  # Match either Clang ASCII quotes or GCC Unicode left/right single quotation marks
  # by searching the warning line for the function name and the "fallback" keyword.
  grep -E "C99 inline function" "$stem.compile.log" 2>/dev/null | grep -F "$name" | grep -qE "fallback"
}

# Comdat group name in readelf groups
has_comdat_group() {
  local file="$1" name="$2"
  grep -qE "COMDAT group.*: ${name}\$" "$file" 2>/dev/null || grep -qE "${name}\$" "$file" 2>/dev/null
}

# Visibility of a defined symbol: 0=missing, 1=hidden, 2=default/other
sym_vis() {
  local file="$1" name="$2"
  awk -v name="$name" '$7 != "UND" && $8 == name {print $6; found=1} END {if (!found) print "MISS"}' "$file"
}

# Helpers to describe common evidence paths
compile_log() { echo "logs/$1.$2.$3.compile.log"; }
readelf_log() { echo "logs/$1.$2.$3.readelf.txt"; }
link_log() { echo "logs/$1.$2.$3.link.log"; }
run_log() { echo "logs/$1.$2.$3.run.log"; }

# -----------------------------------------------------------------------------
# Generic pattern runners
# -----------------------------------------------------------------------------

# Pattern: candidate should be rewritten; link and run standalone.
# Args: case compiler opt std
run_rewrite_ok() {
  local case="$1" compiler="$2" opt="$3" std="${4:-gnu11}"
  local st; st=$(stem "$case" "$compiler" "$opt")
  compile_one "$compiler" "$st" -std="$std" -"$opt" -fno-inline \
    -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
  local rc=$RET
  readelf_o "$st"
  local verdict=PASS note="rewrite OK, standalone link+run"
  local ev="$(compile_log "$case" "$compiler" "$opt")"

  if [ "$rc" -ne 0 ]; then
    verdict=FAIL; note="compile failed unexpectedly"; ev="$(compile_log "$case" "$compiler" "$opt")"
  elif ! has_defined_sym "$st.readelf.txt" "f.c99if"; then
    verdict=FAIL; note="f.c99if not emitted"; ev="$(readelf_log "$case" "$compiler" "$opt")"
  elif has_und_sym "$st.readelf.txt" "f"; then
    verdict=FAIL; note="UND f remains after rewrite"; ev="$(readelf_log "$case" "$compiler" "$opt")"
  elif [ "$(sym_vis "$st.readelf.txt" f.c99if)" != "HIDDEN" ]; then
    verdict=FAIL; note="f.c99if visibility not HIDDEN"; ev="$(readelf_log "$case" "$compiler" "$opt")"
  elif [ "$(sym_count "$st.readelf.txt" "f.c99if.1")" -ne 0 ]; then
    verdict=FAIL; note="numeric suffix f.c99if.1 escaped"; ev="$(readelf_log "$case" "$compiler" "$opt")"
  else
    compile_one "$compiler" "$st" -std="$std" -"$opt" -fno-inline \
      "$CASES/$case.c" -o "$st.exe" 2>&1
    # reuse compile_one only to capture command, but it runs a compile not link
    # instead use link_run
    link_run "$compiler" "$st" -std="$std" -"$opt" -fno-inline \
      -fc99-inline-fallback -Wc99-inline-fallback "$CASES/$case.c" >/dev/null 2>&1
    local rrc=$?
    if [ "$rrc" -ne 0 ]; then
      verdict=FAIL; note="standalone link/run failed rrc=$rrc"; ev="$(run_log "$case" "$compiler" "$opt")"
    fi
  fi
  row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"
}

# Pattern: candidate should exit with given reason; baseline parity (cmp byte-identical).
# Args: case compiler opt reason provider_source expected_return
run_exit_base() {
  local case="$1" compiler="$2" opt="$3" reason="$4" prov="$5" exp="$6" std="${7:-gnu11}"
  local st; st=$(stem "$case" "$compiler" "$opt")
  local verdict=PASS note="excluded ($reason), baseline parity"
  local ev="$(compile_log "$case" "$compiler" "$opt")"

  # compile candidate with fallback
  compile_one "$compiler" "$st" -std="$std" -"$opt" -fno-inline \
    -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
  local rc=$RET
  readelf_o "$st"
  # compile baseline without fallback
  compile_one "$compiler" "$st.baseline" -std="$std" -"$opt" -fno-inline \
    -c "$CASES/$case.c" -o "$st.baseline.o"
  readelf_o "$st.baseline"

  if [ "$rc" -ne 0 ]; then
    verdict=FAIL; note="compile failed unexpectedly"
  elif has_defined_sym "$st.readelf.txt" "f.c99if"; then
    verdict=FAIL; note="f.c99if emitted despite exclusion $reason"; ev="$(readelf_log "$case" "$compiler" "$opt")"
  elif ! has_reason "$st" "$reason"; then
    verdict=FAIL; note="exclusion reason '$reason' not in log"; ev="$(compile_log "$case" "$compiler" "$opt")"
  elif [ -e "$st.o" ] && [ -e "$st.baseline.o" ] && ! cmp -s "$st.o" "$st.baseline.o"; then
    verdict=FAIL; note="-f object differs from baseline (exit should preserve baseline)"; ev="logs/$case.$compiler.$opt.{o,baseline.o}"
  else
    # Prefer standalone link (object often contains a non-fallback definition of f for attribute exits).
    link_run "$compiler" "$st" -std="$std" -"$opt" -fno-inline "$st.o" >/dev/null 2>&1
    local rrc=$?
    if [ "$rrc" -eq 0 ]; then
      note="$note; standalone link/run OK"
    else
      # Fallback: address-taken cases leave f as UND, so link with a provider.
      local pstem="$LOGS/provider_$prov.$compiler.$opt"
      compile_one "$compiler" "$pstem" -std="$std" -"$opt" -fno-inline -c "$CASES/$prov" -o "$pstem.o"
      if [ "$RET" -ne 0 ]; then
        verdict=FAIL; note="provider compile failed"; ev="$pstem.compile.log"
      else
        link_run "$compiler" "$st.withprov" -std="$std" -"$opt" -fno-inline "$st.o" "$pstem.o" >/dev/null 2>&1
        rrc=$?
        if [ "$rrc" -ne "$exp" ]; then
          verdict=FAIL; note="with provider expected return $exp got $rrc"; ev="$(run_log "$case" "$compiler" "$opt").withprov"
        fi
      fi
    fi
  fi
  row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"
}

# Pattern: compile expected to fail (collision) - no .o produced.
# Args: case compiler opt
run_collision() {
  local case="$1" compiler="$2" opt="$3" std="${4:-gnu11}"
  local st; st=$(stem "$case" "$compiler" "$opt")
  compile_one "$compiler" "$st" -std="$std" -"$opt" -fno-inline \
    -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
  local rc=$RET
  local verdict=PASS note="hard error: rc=$rc and no .o"
  local ev="$(compile_log "$case" "$compiler" "$opt")"
  if [ "$rc" -eq 0 ] && [ -e "$st.o" ]; then
    verdict=FAIL; note="collision not detected: rc=0 and .o exists"
    # try to link/run to prove wrong-code if possible
    if [ -e "$CASES/$case.c" ]; then
      link_run "$compiler" "$st" -std="$std" -"$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback "$CASES/$case.c" >/dev/null 2>&1
      local rrc=$?
      note="$note; link/run returned $rrc"
    fi
  elif [ "$rc" -eq 0 ]; then
    verdict=FAIL; note="rc=0 but .o missing (unexpected)"
  elif [ -e "$st.o" ]; then
    verdict=FAIL; note="rc=$rc but .o still produced"
  fi
  row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"
}

# Group J first: definition/declaration ordering (the key review clues)
run_j_group() {
  for compiler in clang gcc; do
    for opt in O0 O2 Os; do
      run_rewrite_ok j1_def_then_inline_redecl "$compiler" "$opt"
      run_rewrite_ok j3_def_redecl_call "$compiler" "$opt"
      run_rewrite_ok j4_multi_redecl "$compiler" "$opt"
      run_rewrite_ok j5_decl_def_control "$compiler" "$opt"
    done
  done

  # j2 needs diagnostic completeness check (F-02): warn must still be present
  for compiler in clang gcc; do
    for opt in O0 O2 Os; do
      local case=j2_decl_call_def st; st=$(stem "$case" "$compiler" "$opt")
      # inventory mode (-W only)
      compile_one "$compiler" "$st.w" -std=gnu11 -"$opt" -fno-inline \
        -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.w.o"
      local w_inventory=0
      has_inventory "$st.w" "f" && w_inventory=1
      # audit mode (-f + -W)
      compile_one "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
      local rc=$RET
      readelf_o "$st"
      local w_audit=0
      has_audit "$st" "f" && w_audit=1
      local verdict=PASS note="rewrite OK and diagnostics present"
      local ev="$(compile_log "$case" "$compiler" "$opt")"
      if [ "$rc" -ne 0 ]; then
        verdict=FAIL; note="compile failed"
      elif ! has_defined_sym "$st.readelf.txt" "f.c99if"; then
        verdict=FAIL; note="f.c99if not emitted"; ev="$(readelf_log "$case" "$compiler" "$opt")"
      elif [ "$w_inventory" -eq 0 ]; then
        verdict=FAIL; note="inventory warning missing in -W mode (F-02)"; ev="logs/$case.$compiler.$opt.w.compile.log"
      elif [ "$w_audit" -eq 0 ]; then
        verdict=FAIL; note="audit warning missing in -f -W mode (F-02)"; ev="logs/$case.$compiler.$opt.compile.log"
      else
        link_run "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline \
          -fc99-inline-fallback -Wc99-inline-fallback "$CASES/$case.c" >/dev/null 2>&1
        local rrc=$?
        [ "$rrc" -ne 0 ] && { verdict=FAIL; note="standalone run failed rrc=$rrc"; ev="$(run_log "$case" "$compiler" "$opt")"; }
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"
    done
  done
}

# Group A: comma/statement-expression address-taking
run_a_group() {
  # a1: §3.8③ record cell - Clang rewrites, GCC exits (address-taken)
  for compiler in clang gcc; do
    for opt in O0 O2 Os; do
      if [ "$compiler" = clang ]; then
        run_rewrite_ok a1_void_discard "$compiler" "$opt"
      else
        run_exit_base a1_void_discard "$compiler" "$opt" address-taken provider_f_int.c 0
      fi
    done
  done

  # a2: (0,f)(x) - not a frozen record cell, but Clang rewrites, GCC conservatively exits
  for compiler in clang gcc; do
    for opt in O0 O2 Os; do
      if [ "$compiler" = clang ]; then
        run_rewrite_ok a2_comma_call "$compiler" "$opt"
      else
        run_exit_base a2_comma_call "$compiler" "$opt" address-taken provider_f_int.c 0
      fi
    done
  done
  # Mark these as RECORD in the CSV note after the fact? The generic helper writes PASS/FAIL.
  # We adjust a2 rows post-run to RECORD in the main body.

  # a3: statement expression address materialized -> both exit
  for compiler in clang gcc; do
    for opt in O0 O2 Os; do
      run_exit_base a3_stmt_expr "$compiler" "$opt" address-taken provider_f_int.c 0
    done
  done

  # a4: comma pointer -> both exit
  for compiler in clang gcc; do
    for opt in O0 O2 Os; do
      run_exit_base a4_comma_ptr "$compiler" "$opt" address-taken provider_f_int.c 0
    done
  done
}

# Group B: same CallBase multi-use / address through argument
run_b_group() {
  for compiler in clang gcc; do
    for opt in O0 O2 Os; do
      run_exit_base b1_f_of_f "$compiler" "$opt" address-taken provider_b1.c 0
      run_exit_base b2_varargs_two "$compiler" "$opt" address-taken provider_b2.c 0
      run_exit_base b3_g_f_call "$compiler" "$opt" address-taken provider_b3.c 0
      run_exit_base b4_addr_and_call "$compiler" "$opt" address-taken provider_f_int.c 0
    done
  done
}

# Group C: recursion, mutual recursion, musttail, builtin_expect
run_c_group() {
  for compiler in clang gcc; do
    for opt in O0 O2 Os; do
      run_rewrite_ok c1_recursion "$compiler" "$opt"
      run_rewrite_ok c2_mutual "$compiler" "$opt"
      run_exit_base c3_recursion_addr "$compiler" "$opt" address-taken provider_c3.c 0
      run_rewrite_ok c5_builtin_expect "$compiler" "$opt"
    done
  done

  # c4 musttail: Clang supports it; GCC does not (syntax error in C in this build)
  for compiler in clang gcc; do
    for opt in O2 Os; do
      local case=c4_musttail st; st=$(stem "$case" "$compiler" "$opt")
      compile_one "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
      local rc=$RET
      if [ "$compiler" = gcc ]; then
        # GCC C musttail not supported in this build (syntax error) -> environment limitation, not contract fail
        row "$case" "$compiler" "$opt" ENV "$(compile_log "$case" "$compiler" "$opt")" "GCC C musttail unsupported in this build"
      else
        readelf_o "$st"
        local verdict=PASS note="musttail call to fallback OK"
        local ev="$(compile_log "$case" "$compiler" "$opt")"
        if [ "$rc" -ne 0 ]; then
          verdict=FAIL; note="compile failed"
        elif ! has_defined_sym "$st.readelf.txt" "f.c99if"; then
          verdict=FAIL; note="f.c99if not emitted"; ev="$(readelf_log "$case" "$compiler" "$opt")"
        else
          link_run clang "$st" -std=gnu11 -"$opt" -fno-inline \
            -fc99-inline-fallback -Wc99-inline-fallback "$CASES/$case.c" >/dev/null 2>&1
          [ "$?" -ne 0 ] && { verdict=FAIL; note="musttail standalone run failed"; ev="$(run_log "$case" "$compiler" "$opt")"; }
        fi
        row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"
      fi
    done
  done
}

# Group D: attribute combinations, pragma weak, pragma visibility
run_d_group() {
  for compiler in clang gcc; do
    for opt in O0 O2 Os; do
      # d1: constructor + used + address-taken -> "used,constructor,address-taken"
      local case=d1_ctor_used_addr st; st=$(stem "$case" "$compiler" "$opt")
      compile_one "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
      local rc=$RET
      readelf_o "$st"
      local verdict=PASS note="exclusion reasons used,constructor,address-taken"
      local ev="$(compile_log "$case" "$compiler" "$opt")"
      if [ "$rc" -ne 0 ]; then
        verdict=FAIL; note="compile failed"
      elif has_defined_sym "$st.readelf.txt" "f.c99if"; then
        verdict=FAIL; note="f.c99if emitted despite constructor/used/address-taken"; ev="$(readelf_log "$case" "$compiler" "$opt")"
      elif ! grep -qE "excluded:.*used.*constructor.*address-taken|excluded:.*constructor.*used.*address-taken" "$st.compile.log"; then
        verdict=FAIL; note="canonical reason order not in log"; ev="$(compile_log "$case" "$compiler" "$opt")"
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"

      # d2: section + used -> "used,section"
      run_exit_base d2_section_used "$compiler" "$opt" "used,section" provider_f_void3.c 0

      # d3: pragma visibility region -> REWRITE, no visibility exclusion, f.c99if hidden, neighbor hidden
      case=d3_pragma_vis_hidden; st=$(stem "$case" "$compiler" "$opt")
      compile_one "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
      rc=$RET
      readelf_o "$st"
      verdict=PASS; note="pragma visibility region: rewrite, f.c99if hidden, no visibility exclusion"
      ev="$(compile_log "$case" "$compiler" "$opt")"
      if [ "$rc" -ne 0 ]; then
        verdict=FAIL; note="compile failed"
      elif ! has_defined_sym "$st.readelf.txt" "f.c99if"; then
        verdict=FAIL; note="f.c99if not emitted"; ev="$(readelf_log "$case" "$compiler" "$opt")"
      elif [ "$(sym_vis "$st.readelf.txt" f.c99if)" != "HIDDEN" ]; then
        verdict=FAIL; note="f.c99if not HIDDEN in pragma region"; ev="$(readelf_log "$case" "$compiler" "$opt")"
      elif [ "$(sym_vis "$st.readelf.txt" neighbor)" != "HIDDEN" ]; then
        verdict=FAIL; note="neighbor lost pragma visibility"; ev="$(readelf_log "$case" "$compiler" "$opt")"
      elif grep -qE "excluded:.*visibility" "$st.compile.log"; then
        verdict=FAIL; note="spurious visibility exclusion in pragma region"; ev="$(compile_log "$case" "$compiler" "$opt")"
      else
        link_run "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline \
          -fc99-inline-fallback -Wc99-inline-fallback "$CASES/$case.c" >/dev/null 2>&1
        [ "$?" -ne 0 ] && { verdict=FAIL; note="standalone run failed"; ev="$(run_log "$case" "$compiler" "$opt")"; }
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"

      # d4/d5: pragma weak before/after -> exit weak
      run_exit_base d4_pragma_weak_before "$compiler" "$opt" weak provider_f_void9.c 0
      run_exit_base d5_pragma_weak_after "$compiler" "$opt" weak provider_f_void9.c 0

      # d6: weak on redecl - GCC rejects weak -> fallback (record), Clang exits weak
      case=d6_weak_redecl; st=$(stem "$case" "$compiler" "$opt")
      compile_one "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
      rc=$RET
      readelf_o "$st"
      verdict=PASS; note=""
      ev="$(compile_log "$case" "$compiler" "$opt")"
      if [ "$compiler" = gcc ]; then
        # GCC rejects weak-on-inline: warning, then fallback proceeds
        if [ "$rc" -ne 0 ]; then
          verdict=FAIL; note="GCC compile failed"
        elif ! has_defined_sym "$st.readelf.txt" "f.c99if"; then
          verdict=FAIL; note="GCC rejected weak but fallback missing"; ev="$(readelf_log "$case" "$compiler" "$opt")"
        else
          link_run gcc "$st" -std=gnu11 -"$opt" -fno-inline \
            -fc99-inline-fallback -Wc99-inline-fallback "$CASES/$case.c" >/dev/null 2>&1
          [ "$?" -ne 0 ] && { verdict=FAIL; note="GCC standalone run failed"; ev="$(run_log "$case" "$compiler" "$opt")"; }
        fi
        [ "$verdict" = PASS ] && note="GCC weak-on-inline rejected -> fallback (§3.8② record)"
      else
        # Clang accepts weak -> exit
        if [ "$rc" -ne 0 ]; then
          verdict=FAIL; note="Clang compile failed"
        elif has_defined_sym "$st.readelf.txt" "f.c99if"; then
          verdict=FAIL; note="Clang emitted f.c99if despite weak attr"; ev="$(readelf_log "$case" "$compiler" "$opt")"
        elif ! has_reason "$st" weak; then
          verdict=FAIL; note="Clang weak exclusion reason missing"; ev="$(compile_log "$case" "$compiler" "$opt")"
        else
          local pstem="$LOGS/provider_f_void9.$compiler.$opt"
          compile_one "$compiler" "$pstem" -std=gnu11 -"$opt" -fno-inline \
            -c "$CASES/provider_f_void9.c" -o "$pstem.o"
          if [ "$RET" -ne 0 ]; then
            verdict=FAIL; note="provider compile failed"; ev="$pstem.compile.log"
          else
            link_run clang "$st.withprov" -std=gnu11 -"$opt" -fno-inline \
              "$st.o" "$pstem.o" >/dev/null 2>&1
            [ "$?" -ne 0 ] && { verdict=FAIL; note="Clang with provider run failed"; ev="$(run_log "$case" "$compiler" "$opt").withprov"; }
          fi
        fi
        [ "$verdict" = PASS ] && note="Clang weak attr -> exit weak (§3.8② record)"
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"

      # d7: literal visibility -> exit visibility
      run_exit_base d7_visibility_literal "$compiler" "$opt" visibility provider_f_int.c 0

      # d8: alias by string to inline candidate -> both modes loud failure, behaviour unchanged
      case=d8_alias_string_ref; st=$(stem "$case" "$compiler" "$opt")
      # With fallback
      compile_one "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
      local rc_f=$RET
      # Baseline
      compile_one "$compiler" "$st.baseline" -std=gnu11 -"$opt" -fno-inline \
        -c "$CASES/$case.c" -o "$st.baseline.o"
      local rc_b=$RET
      verdict=PASS; note="alias by string: same loud failure mode with and without fallback"
      ev="$(compile_log "$case" "$compiler" "$opt")"
      if [ "$rc_f" -eq 0 ] && [ "$rc_b" -eq 0 ]; then
        # Both compiled - link with provider and verify parity
        link_run "$compiler" "$st.fallback" -std=gnu11 -"$opt" -fno-inline \
          -fc99-inline-fallback -Wc99-inline-fallback "$st.o" "$LOGS/provider_f_void5.$compiler.$opt.o" >/dev/null 2>&1
        local rrc_f=$?
        link_run "$compiler" "$st.baseline" -std=gnu11 -"$opt" -fno-inline \
          "$st.baseline.o" "$LOGS/provider_f_void5.$compiler.$opt.o" >/dev/null 2>&1
        local rrc_b=$?
        [ "$rrc_f" -ne 0 ] && [ "$rrc_b" -ne 0 ] && note="both fail at link (expected)"
        [ "$rrc_f" -eq 0 ] && [ "$rrc_b" -eq 0 ] && note="both link with provider (acceptable)"
        [ "$rrc_f" -ne "$rrc_b" ] && { verdict=FAIL; note="fallback vs baseline link outcome differ"; ev="$(link_log "$case" "$compiler" "$opt").fallback"; }
      elif [ "$rc_f" -ne "$rc_b" ]; then
        verdict=FAIL; note="compile rc differs with/without fallback (rc_f=$rc_f rc_b=$rc_b)"
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"

      # d9: ifunc declaration (no body) -> not a C99 inline definition, just works
      case=d9_ifunc; st=$(stem "$case" "$compiler" "$opt")
      compile_one "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
      rc=$RET
      readelf_o "$st"
      verdict=PASS; note="ifunc declaration not a C99 inline definition"
      ev="$(compile_log "$case" "$compiler" "$opt")"
      if [ "$rc" -ne 0 ]; then
        verdict=FAIL; note="compile failed"
      elif has_defined_sym "$st.readelf.txt" "f.c99if"; then
        verdict=FAIL; note="spurious f.c99if for ifunc"; ev="$(readelf_log "$case" "$compiler" "$opt")"
      elif grep -qE "C99 inline|c99-inline-fallback" "$st.compile.log"; then
        verdict=FAIL; note="spurious fallback diagnostic for ifunc"; ev="$(compile_log "$case" "$compiler" "$opt")"
      else
        link_run "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline \
          -fc99-inline-fallback -Wc99-inline-fallback "$CASES/$case.c" >/dev/null 2>&1
        [ "$?" -ne 0 ] && { verdict=FAIL; note="run failed"; ev="$(run_log "$case" "$compiler" "$opt")"; }
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"
    done
  done
}

# Group E: macro-defined inline functions and diagnostic location
run_e_group() {
  for compiler in clang gcc; do
    for opt in O0 O2 Os; do
      local case=e1_macro_header st; st=$(stem "$case" "$compiler" "$opt")
      # Need header include path
      compile_one "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline -I"$CASES" \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
      local rc=$RET
      readelf_o "$st"
      local verdict=PASS note="macro-defined inline: rewrite OK, diagnostic location in header"
      local ev="$(compile_log "$case" "$compiler" "$opt")"
      if [ "$rc" -ne 0 ]; then
        verdict=FAIL; note="compile failed"
      elif ! has_defined_sym "$st.readelf.txt" "f.c99if"; then
        verdict=FAIL; note="f.c99if not emitted"; ev="$(readelf_log "$case" "$compiler" "$opt")"
      elif ! grep -qE "e1_header\.h:[0-9]+:" "$st.compile.log"; then
        verdict=FAIL; note="diagnostic location not in e1_header.h"; ev="$(compile_log "$case" "$compiler" "$opt")"
      else
        link_run "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline -I"$CASES" \
          -fc99-inline-fallback -Wc99-inline-fallback "$CASES/$case.c" >/dev/null 2>&1
        [ "$?" -ne 0 ] && { verdict=FAIL; note="standalone run failed"; ev="$(run_log "$case" "$compiler" "$opt")"; }
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"

      run_exit_base e2_used_redecl "$compiler" "$opt" used provider_f_void3.c 0
    done
  done
}

# Group F: asm labels and collisions
run_f_group() {
  for compiler in clang gcc; do
    for opt in O0 O2 Os; do
      # f1: fallback name must be h.c99if (not f.c99if). At O0 the body is emitted;
      # at -O2/-Os it may be fully inlined and discarded, which is fine as long as the
      # call resolves and no UND h remains.
      local case=f1_asm_label st; st=$(stem "$case" "$compiler" "$opt")
      local noinline="-fno-inline"
      if [ "$opt" = O2 ] || [ "$opt" = Os ]; then noinline=""; fi
      compile_one "$compiler" "$st" -std=gnu11 -"$opt" $noinline \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
      local rc=$RET
      readelf_o "$st"
      local verdict=PASS note="asm label fallback name h.c99if"
      local ev="$(compile_log "$case" "$compiler" "$opt")"
      if [ "$rc" -ne 0 ]; then
        verdict=FAIL; note="compile failed"
      elif has_defined_sym "$st.readelf.txt" "f.c99if"; then
        verdict=FAIL; note="spurious f.c99if emitted"; ev="$(readelf_log "$case" "$compiler" "$opt")"
      elif [ "$opt" = O0 ]; then
        if ! has_defined_sym "$st.readelf.txt" "h.c99if"; then
          verdict=FAIL; note="h.c99if not emitted at -O0"; ev="$(readelf_log "$case" "$compiler" "$opt")"
        elif [ "$(sym_vis "$st.readelf.txt" h.c99if)" != "HIDDEN" ]; then
          verdict=FAIL; note="h.c99if not HIDDEN at -O0"; ev="$(readelf_log "$case" "$compiler" "$opt")"
        fi
      else
        # -O2/-Os: h.c99if may be fully inlined and discarded
        if has_und_sym "$st.readelf.txt" "h"; then
          verdict=FAIL; note="UND h remains after full inlining"; ev="$(readelf_log "$case" "$compiler" "$opt")"
        fi
      fi
      if [ "$verdict" = PASS ]; then
        link_run "$compiler" "$st" -std=gnu11 -"$opt" $noinline \
          -fc99-inline-fallback -Wc99-inline-fallback "$CASES/$case.c" >/dev/null 2>&1
        [ "$?" -ne 0 ] && { verdict=FAIL; note="standalone run failed"; ev="$(run_log "$case" "$compiler" "$opt")"; }
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"
    done
  done

  # f2: explicit collision with h.c99if -> hard error (rc!=0, no .o)
  for compiler in clang gcc; do
    for opt in O0 O2 Os; do
      run_collision f2_asm_collision "$compiler" "$opt"
    done
  done

  # f3: two candidates colliding via asm label -> hard error expected
  for compiler in clang gcc; do
    for opt in O0 O2 Os; do
      run_collision f3_two_candidate_collision "$compiler" "$opt"
    done
  done
}

# Group G: gnu89 mode
run_g_group() {
  # -std=gnu89: flag no-op, inline definition emits strong external f
  for compiler in clang gcc; do
    for opt in O0 O2 Os; do
      local case=g1_gnu89 st; st=$(stem "$case" "$compiler" "$opt")
      compile_one "$compiler" "$st" -std=gnu89 -"$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
      local rc=$RET
      readelf_o "$st"
      local verdict=PASS note="gnu89 mode: strong f emitted, flag no-op (R2 note Phase 2)"
      local ev="$(compile_log "$case" "$compiler" "$opt")"
      if [ "$rc" -ne 0 ]; then
        verdict=FAIL; note="compile failed"
      elif ! has_defined_sym "$st.readelf.txt" "f"; then
        verdict=FAIL; note="strong f not emitted in gnu89"; ev="$(readelf_log "$case" "$compiler" "$opt")"
      elif has_defined_sym "$st.readelf.txt" "f.c99if"; then
        verdict=FAIL; note="spurious f.c99if in gnu89 mode"; ev="$(readelf_log "$case" "$compiler" "$opt")"
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"
    done
  done
}

# Group H: C++ no-op
run_h_group() {
  # Clang: two implemented options should be no-op; third is Phase 2 not implemented yet
  for opt in O0 O2 Os; do
    local case=h1_cxx st; st=$(stem "$case" clang "$opt")
    # Test -fc99-inline-fallback and -Wc99-inline-fallback together with -Werror
    compile_one clang "$st" -std=c++17 -"$opt" -fno-inline \
      -fc99-inline-fallback -Wc99-inline-fallback -Werror -c "$CASES/$case.cpp" -o "$st.o"
    local rc=$RET
    readelf_o "$st"
    local verdict=PASS note="C++ two implemented options: zero diagnostics, byte-identical with baseline"
    local ev="$(compile_log "$case" clang "$opt")"
    if [ "$rc" -ne 0 ]; then
      verdict=FAIL; note="C++ compile failed with -Werror"; ev="$(compile_log "$case" clang "$opt")"
    elif [ -s "$st.compile.log" ]; then
      verdict=FAIL; note="unexpected diagnostics in C++ mode"; ev="$(compile_log "$case" clang "$opt")"
    else
      # Baseline without flags
      compile_one clang "$st.baseline" -std=c++17 -"$opt" -fno-inline -c "$CASES/$case.cpp" -o "$st.baseline.o"
      readelf_o "$st.baseline"
      if [ -e "$st.o" ] && [ -e "$st.baseline.o" ] && ! cmp -s "$st.o" "$st.baseline.o"; then
        verdict=FAIL; note="C++ object differs with flags vs baseline"; ev="logs/$case.clang.$opt.{o,baseline.o}"
      fi
    fi
    row "$case" clang "$opt" "$verdict" "$ev" "$note"
  done

  # Third option -Wc99-inline-static is not registered in this Phase 1 build
  for opt in O0 O2 Os; do
    local case=h1_cxx st; st=$(stem "$case" clang "$opt")
    compile_one clang "$st.static" -std=c++17 -"$opt" -fno-inline \
      -Wc99-inline-static -c "$CASES/$case.cpp" -o "$st.static.o"
    local rc=$RET
    local verdict=SUSPICIOUS note="-Wc99-inline-static not registered in this Phase 1 build (Phase 2 item)"
    local ev="$st.static.compile.log"
    [ "$rc" -ne 0 ] && note="$note; compile failed with rc=$rc"
    row "$case" clang "$opt" "$verdict" "$ev" "$note"
  done

  # GCC C++: no cc1plus in this build -> environment blocked
  for opt in O0 O2 Os; do
    row h1_cxx gcc "$opt" ENV "logs/h1_cxx.gcc.$opt.compile.log" "GCC C++ frontend not built in this environment (no cc1plus)"
  done
}

# Group I: LTO, archive, shared library
run_i_group() {
  # i1: full LTO (fat for GCC with -ffat-lto-objects, full for Clang)
  for compiler in clang gcc; do
    for opt in O2; do
      local case=i1_lto_fat st; st=$(stem "$case" "$compiler" "$opt")
      local lto_flags
      if [ "$compiler" = clang ]; then lto_flags="-flto"; else lto_flags="-flto -ffat-lto-objects"; fi
      compile_one "$compiler" "$st.a" -std=gnu11 -"$opt" -fno-inline $lto_flags \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/i1_tu_a.c" -o "$st.a.o"
      compile_one "$compiler" "$st.b" -std=gnu11 -"$opt" -fno-inline $lto_flags \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/i1_tu_b.c" -o "$st.b.o"
      local verdict=PASS note="full LTO: two TU f.c99if comdat merge, no dup, run OK"
      local ev="$(compile_log "$case" "$compiler" "$opt").a"
      if [ "$(cat "$st.a.compile.rc")" -ne 0 ] || [ "$(cat "$st.b.compile.rc")" -ne 0 ]; then
        verdict=FAIL; note="LTO compile failed"
      else
        if [ "$compiler" = clang ]; then
          "$CLANG" -std=gnu11 -"$opt" -flto -fuse-ld=lld "$st.a.o" "$st.b.o" -o "$st.exe" >"$st.link.log" 2>&1
        else
          "$GCC" -std=gnu11 -"$opt" -flto "$st.a.o" "$st.b.o" -o "$st.exe" >"$st.link.log" 2>&1
        fi
        local lrc=$?; echo "$lrc" >"$st.link.rc"
        if [ "$lrc" -ne 0 ]; then
          verdict=FAIL; note="LTO link failed"; ev="$(link_log "$case" "$compiler" "$opt")"
        else
          "$st.exe" >"$st.run.log" 2>&1; local rrc=$?; echo "$rrc" >"$st.run.rc"
          if [ "$rrc" -ne 0 ]; then
            verdict=FAIL; note="LTO run failed rrc=$rrc"; ev="$(run_log "$case" "$compiler" "$opt")"
          fi
        fi
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"
    done
  done

  # i2: thin LTO (Clang only)
  for opt in O2; do
    local case=i2_lto_thin st; st=$(stem "$case" clang "$opt")
    compile_one clang "$st.a" -std=gnu11 -"$opt" -fno-inline -flto=thin \
      -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/i1_tu_a.c" -o "$st.a.o"
    compile_one clang "$st.b" -std=gnu11 -"$opt" -fno-inline -flto=thin \
      -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/i1_tu_b.c" -o "$st.b.o"
    local verdict=PASS note="thin LTO: comdat merge, run OK"
    local ev="$(compile_log "$case" clang "$opt").a"
    if [ "$(cat "$st.a.compile.rc")" -ne 0 ] || [ "$(cat "$st.b.compile.rc")" -ne 0 ]; then
      verdict=FAIL; note="thin LTO compile failed"
    else
      "$CLANG" -std=gnu11 -"$opt" -flto=thin -fuse-ld=lld "$st.a.o" "$st.b.o" -o "$st.exe" >"$st.link.log" 2>&1
      local lrc=$?; echo "$lrc" >"$st.link.rc"
      if [ "$lrc" -ne 0 ]; then
        verdict=FAIL; note="thin LTO link failed"; ev="$(link_log "$case" clang "$opt")"
      else
        "$st.exe" >"$st.run.log" 2>&1; local rrc=$?; echo "$rrc" >"$st.run.rc"
        [ "$rrc" -ne 0 ] && { verdict=FAIL; note="thin LTO run failed rrc=$rrc"; ev="$(run_log "$case" clang "$opt")"; }
      fi
    fi
    row "$case" clang "$opt" "$verdict" "$ev" "$note"
  done

  # i3: archive cross-boundary comdat deduplication (no LTO)
  for compiler in clang gcc; do
    for opt in O2; do
      local case=i3_archive st; st=$(stem "$case" "$compiler" "$opt")
      compile_one "$compiler" "$st.a" -std=gnu11 -"$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/i3_tu_a.c" -o "$st.a.o"
      compile_one "$compiler" "$st.b" -std=gnu11 -"$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/i3_tu_b.c" -o "$st.b.o"
      compile_one "$compiler" "$st.main" -std=gnu11 -"$opt" -fno-inline -c "$CASES/i3_main.c" -o "$st.main.o"
      local verdict=PASS note="archive cross-boundary: comdat dedup, no linker warnings, run OK"
      local ev="$(compile_log "$case" "$compiler" "$opt").a"
      if [ "$(cat "$st.a.compile.rc")" -ne 0 ] || [ "$(cat "$st.b.compile.rc")" -ne 0 ] || [ "$(cat "$st.main.compile.rc")" -ne 0 ]; then
        verdict=FAIL; note="archive member compile failed"
      else
        ar rcs "$st.libadv.a" "$st.a.o" "$st.b.o" >"$st.ar.log" 2>&1
        if [ "$compiler" = clang ]; then
          "$CLANG" -std=gnu11 -"$opt" -fno-inline "$st.main.o" "$st.libadv.a" -fuse-ld=lld -o "$st.exe" >"$st.link.log" 2>&1
        else
          "$GCC" -std=gnu11 -"$opt" -fno-inline "$st.main.o" "$st.libadv.a" -o "$st.exe" >"$st.link.log" 2>&1
        fi
        local lrc=$?; echo "$lrc" >"$st.link.rc"
        if [ "$lrc" -ne 0 ]; then
          verdict=FAIL; note="archive link failed"; ev="$(link_log "$case" "$compiler" "$opt")"
        else
          "$st.exe" >"$st.run.log" 2>&1; local rrc=$?; echo "$rrc" >"$st.run.rc"
          [ "$rrc" -ne 0 ] && { verdict=FAIL; note="archive run failed rrc=$rrc"; ev="$(run_log "$case" "$compiler" "$opt")"; }
        fi
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"
    done
  done

  # i4: LTO full inline -> final binary .c99if count = 0
  for compiler in clang gcc; do
    for opt in O2; do
      local case=i4_lto_inline st; st=$(stem "$case" "$compiler" "$opt")
      local lto_flags
      if [ "$compiler" = clang ]; then lto_flags="-flto"; else lto_flags="-flto -ffat-lto-objects"; fi
      compile_one "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline $lto_flags \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
      local rc=$RET
      local verdict=PASS note="LTO full inline: final binary contains no f.c99if"
      local ev="$(compile_log "$case" "$compiler" "$opt")"
      if [ "$rc" -ne 0 ]; then
        verdict=FAIL; note="compile failed"
      else
        if [ "$compiler" = clang ]; then
          "$CLANG" -std=gnu11 -"$opt" -flto -fuse-ld=lld "$st.o" -o "$st.exe" >"$st.link.log" 2>&1
        else
          "$GCC" -std=gnu11 -"$opt" -flto "$st.o" -o "$st.exe" >"$st.link.log" 2>&1
        fi
        local lrc=$?; echo "$lrc" >"$st.link.rc"
        if [ "$lrc" -ne 0 ]; then
          verdict=FAIL; note="LTO link failed"; ev="$(link_log "$case" "$compiler" "$opt")"
        else
          readelf -sW "$st.exe" >"$st.final.readelf.txt" 2>&1
          if [ "$(sym_count "$st.final.readelf.txt" "f.c99if")" -ne 0 ]; then
            verdict=FAIL; note="f.c99if present in final binary after LTO"; ev="$st.final.readelf.txt"
          fi
          "$st.exe" >"$st.run.log" 2>&1; local rrc=$?; echo "$rrc" >"$st.run.rc"
          [ "$rrc" -ne 0 ] && { verdict=FAIL; note="run failed rrc=$rrc"; ev="$(run_log "$case" "$compiler" "$opt")"; }
        fi
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"
    done
  done

  # i5: shared library - .dynsym must not contain f.c99if
  for compiler in clang gcc; do
    for opt in O0; do
      local case=i5_shared st; st=$(stem "$case" "$compiler" "$opt")
      compile_one "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline -fPIC \
        -fc99-inline-fallback -Wc99-inline-fallback -shared "$CASES/$case.c" -o "$st.so"
      local rc=$RET
      local verdict=PASS note="shared lib: f.c99if absent from .dynsym, present in .symtab (LOCAL DEFAULT is acceptable for non-exported DSO symbol)"
      local ev="$(compile_log "$case" "$compiler" "$opt")"
      if [ "$rc" -ne 0 ]; then
        verdict=FAIL; note="shared lib compile failed"
      else
        readelf -sW "$st.so" >"$st.symtab.txt" 2>&1
        readelf --dyn-syms "$st.so" >"$st.dynsym.txt" 2>&1
        if grep -qE "f\.c99if" "$st.dynsym.txt"; then
          verdict=FAIL; note="f.c99if leaked into .dynsym"; ev="$st.dynsym.txt"
        elif ! grep -qE "f\.c99if" "$st.symtab.txt"; then
          verdict=FAIL; note="f.c99if not present in .symtab (was not emitted)"; ev="$st.symtab.txt"
        else
          # link main against .so
          compile_one "$compiler" "$st.main" -std=gnu11 -"$opt" -fno-inline -c "$CASES/i5_main.c" -o "$st.main.o"
          if [ "$compiler" = clang ]; then
            "$CLANG" -std=gnu11 -"$opt" -fno-inline "$st.main.o" "$st.so" -fuse-ld=lld -o "$st.exe" >"$st.link.log" 2>&1
          else
            "$GCC" -std=gnu11 -"$opt" -fno-inline "$st.main.o" "$st.so" -o "$st.exe" >"$st.link.log" 2>&1
          fi
          local lrc=$?; echo "$lrc" >"$st.link.rc"
          if [ "$lrc" -ne 0 ]; then
            verdict=FAIL; note="shared lib link failed"; ev="$(link_log "$case" "$compiler" "$opt")"
          else
            LD_LIBRARY_PATH="$LOGS" "$st.exe" >"$st.run.log" 2>&1; local rrc=$?; echo "$rrc" >"$st.run.rc"
            [ "$rrc" -ne 0 ] && { verdict=FAIL; note="shared lib run failed rrc=$rrc"; ev="$(run_log "$case" "$compiler" "$opt")"; }
          fi
        fi
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"
    done
  done
}

# Group K: miscellaneous tricky forms
run_k_group() {
  for compiler in clang gcc; do
    for opt in O0 O2 Os; do
      # k1: two candidates in same TU; f address-taken (exit), g pure (rewrite)
      local case=k1_two_candidates_split st; st=$(stem "$case" "$compiler" "$opt")
      compile_one "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
      local rc=$RET
      readelf_o "$st"
      local verdict=PASS note="f address-taken exit, g rewritten independently"
      local ev="$(compile_log "$case" "$compiler" "$opt")"
      if [ "$rc" -ne 0 ]; then
        verdict=FAIL; note="compile failed"
      elif has_defined_sym "$st.readelf.txt" "f.c99if"; then
        verdict=FAIL; note="f.c99if emitted despite address-taken"; ev="$(readelf_log "$case" "$compiler" "$opt")"
      elif ! has_defined_sym "$st.readelf.txt" "g.c99if"; then
        verdict=FAIL; note="g.c99if not emitted"; ev="$(readelf_log "$case" "$compiler" "$opt")"
      elif ! has_reason "$st" address-taken; then
        verdict=FAIL; note="address-taken exclusion for f missing"; ev="$(compile_log "$case" "$compiler" "$opt")"
      elif grep -qE "excluded:.*g" "$st.compile.log"; then
        verdict=FAIL; note="spurious exclusion for g"; ev="$(compile_log "$case" "$compiler" "$opt")"
      else
        # compile provider for f and link
        local pstem="$LOGS/provider_f_int.$compiler.$opt"
        compile_one "$compiler" "$pstem" -std=gnu11 -"$opt" -fno-inline -c "$CASES/provider_f_int.c" -o "$pstem.o"
        link_run "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline "$st.o" "$pstem.o" >/dev/null 2>&1
        [ "$?" -ne 0 ] && { verdict=FAIL; note="link/run with provider failed"; ev="$(run_log "$case" "$compiler" "$opt")"; }
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"

      # k2: dead static caller - no fallback emitted, no diagnostics for f
      case=k2_dead_static_caller; st=$(stem "$case" "$compiler" "$opt")
      compile_one "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
      rc=$RET
      readelf_o "$st"
      verdict=PASS; note="dead static caller: no f.c99if, no UND f, no c99-inline diagnostics"
      ev="$(compile_log "$case" "$compiler" "$opt")"
      if [ "$rc" -ne 0 ]; then
        verdict=FAIL; note="compile failed"
      elif has_defined_sym "$st.readelf.txt" "f.c99if"; then
        verdict=FAIL; note="spurious f.c99if for unreferenced candidate"; ev="$(readelf_log "$case" "$compiler" "$opt")"
      elif has_und_sym "$st.readelf.txt" "f"; then
        verdict=FAIL; note="UND f for unreferenced candidate"; ev="$(readelf_log "$case" "$compiler" "$opt")"
      elif grep -qE "C99 inline|c99-inline-fallback" "$st.compile.log"; then
        verdict=FAIL; note="unexpected c99-inline diagnostic for unreferenced candidate"; ev="$(compile_log "$case" "$compiler" "$opt")"
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"

      # k3: sizeof(f(0)) + real call -> rewrite (sizeof dropped)
      run_rewrite_ok k3_sizeof_call_plus_call "$compiler" "$opt"

      # k4: VM sizeof [f(x)] -> evaluated direct call -> rewrite
      run_rewrite_ok k4_vm_sizeof_call "$compiler" "$opt"

      # k5: noinline attribute -> rewrite (f.c99if present even -O2)
      run_rewrite_ok k5_noinline_attr "$compiler" "$opt"

      # k6: always_inline -> rewrite, fully inlined -> f.c99if count 0 in .o
      case=k6_always_inline; st=$(stem "$case" "$compiler" "$opt")
      compile_one "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
      rc=$RET
      readelf_o "$st"
      verdict=PASS; note="always_inline candidate: all calls inlined, f.c99if count 0 in object"
      ev="$(compile_log "$case" "$compiler" "$opt")"
      if [ "$rc" -ne 0 ]; then
        verdict=FAIL; note="compile failed"
      elif [ "$(sym_count "$st.readelf.txt" "f.c99if")" -ne 0 ]; then
        verdict=FAIL; note="f.c99if not discarded after full inlining"; ev="$(readelf_log "$case" "$compiler" "$opt")"
      elif has_und_sym "$st.readelf.txt" "f"; then
        verdict=FAIL; note="UND f remains after full inlining"; ev="$(readelf_log "$case" "$compiler" "$opt")"
      else
        link_run "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline \
          -fc99-inline-fallback -Wc99-inline-fallback "$CASES/$case.c" >/dev/null 2>&1
        [ "$?" -ne 0 ] && { verdict=FAIL; note="standalone run failed"; ev="$(run_log "$case" "$compiler" "$opt")"; }
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"

      # k7: full inline count0 at -O2/-Os, f.c99if present at -O0.
      # Do NOT use -fno-inline for the -O2/-Os check, otherwise the body is forced out.
      case=k7_full_inline_count0; st=$(stem "$case" "$compiler" "$opt")
      local noinline7="-fno-inline"
      if [ "$opt" = O2 ] || [ "$opt" = Os ]; then noinline7=""; fi
      compile_one "$compiler" "$st" -std=gnu11 -"$opt" $noinline7 \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
      rc=$RET
      readelf_o "$st"
      verdict=PASS; note="small candidate fully inlined at -O2/-Os -> f.c99if count 0; present at -O0"
      ev="$(readelf_log "$case" "$compiler" "$opt")"
      if [ "$rc" -ne 0 ]; then
        verdict=FAIL; note="compile failed"
      elif [ "$opt" = O2 ] || [ "$opt" = Os ]; then
        if [ "$(sym_count "$st.readelf.txt" "f.c99if")" -ne 0 ]; then
          verdict=FAIL; note="f.c99if should be 0 after full inlining at -O2/-Os"; ev="$(readelf_log "$case" "$compiler" "$opt")"
        elif has_und_sym "$st.readelf.txt" "f"; then
          verdict=FAIL; note="UND f remains after full inlining"; ev="$(readelf_log "$case" "$compiler" "$opt")"
        fi
      else
        if [ "$(sym_count "$st.readelf.txt" "f.c99if")" -ne 1 ]; then
          verdict=FAIL; note="f.c99if should be present at -O0"; ev="$(readelf_log "$case" "$compiler" "$opt")"
        fi
      fi
      [ "$verdict" = PASS ] && { link_run "$compiler" "$st" -std=gnu11 -"$opt" $noinline7 \
        -fc99-inline-fallback -Wc99-inline-fallback "$CASES/$case.c" >/dev/null 2>&1 || { verdict=FAIL; note="standalone run failed"; ev="$(run_log "$case" "$compiler" "$opt")"; }; }
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"

      # k11: C23 mode -> rewrite
      case=k11_c23; st=$(stem "$case" "$compiler" "$opt")
      local std=c23
      compile_one "$compiler" "$st" -std="$std" -"$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
      rc=$RET
      readelf_o "$st"
      verdict=PASS; note="C23 mode rewrite OK"
      ev="$(compile_log "$case" "$compiler" "$opt")"
      if [ "$rc" -ne 0 ]; then
        verdict=FAIL; note="C23 compile failed"
      elif ! has_defined_sym "$st.readelf.txt" "f.c99if"; then
        verdict=FAIL; note="f.c99if not emitted in C23"; ev="$(readelf_log "$case" "$compiler" "$opt")"
      else
        link_run "$compiler" "$st" -std="$std" -"$opt" -fno-inline \
          -fc99-inline-fallback -Wc99-inline-fallback "$CASES/$case.c" >/dev/null 2>&1
        [ "$?" -ne 0 ] && { verdict=FAIL; note="C23 standalone run failed"; ev="$(run_log "$case" "$compiler" "$opt")"; }
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"
    done
  done

  # k10: nested function (GCC supports; Clang does not)
  for opt in O0 O2 Os; do
    local case=k10_nested_fn st; st=$(stem "$case" gcc "$opt")
    compile_one gcc "$st" -std=gnu11 -"$opt" -fno-inline \
      -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
    local rc=$RET
    readelf_o "$st"
    local verdict=PASS note="GCC nested function calling candidate -> rewrite"
    local ev="$(compile_log "$case" gcc "$opt")"
    if [ "$rc" -ne 0 ]; then
      verdict=FAIL; note="GCC nested function compile failed"
    elif ! has_defined_sym "$st.readelf.txt" "f.c99if"; then
      verdict=FAIL; note="f.c99if not emitted"; ev="$(readelf_log "$case" gcc "$opt")"
    else
      link_run gcc "$st" -std=gnu11 -"$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback "$CASES/$case.c" >/dev/null 2>&1
      [ "$?" -ne 0 ] && { verdict=FAIL; note="nested function run failed"; ev="$(run_log "$case" gcc "$opt")"; }
    fi
    row "$case" gcc "$opt" "$verdict" "$ev" "$note"
  done
  for opt in O0 O2 Os; do
    local case=k10_nested_fn st; st=$(stem "$case" clang "$opt")
    compile_one clang "$st" -std=gnu11 -"$opt" -fno-inline -c "$CASES/$case.c" -o "$st.o"
    local rc=$RET
    local verdict=ENV note="Clang does not support nested functions"
    local ev="$(compile_log "$case" clang "$opt")"
    [ "$rc" -eq 0 ] && { verdict=FAIL; note="Clang unexpectedly accepted nested function"; }
    row "$case" clang "$opt" "$verdict" "$ev" "$note"
  done

  # k12: divergent bodies - accepted spec deviation, record actual result
  for opt in O2; do
    for compiler in clang gcc; do
      local case=k12_divergent st; st=$(stem "$case" "$compiler" "$opt")
      compile_one "$compiler" "$st.a" -std=gnu11 -"$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/k12_divergent_a.c" -o "$st.a.o"
      compile_one "$compiler" "$st.b" -std=gnu11 -"$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/k12_divergent_b.c" -o "$st.b.o"
      local verdict=RECORD note="divergent bodies accepted deviation"
      local ev="$(compile_log "$case" "$compiler" "$opt").a"
      if [ "$(cat "$st.a.compile.rc")" -ne 0 ] || [ "$(cat "$st.b.compile.rc")" -ne 0 ]; then
        verdict=FAIL; note="compile failed"
      else
        if [ "$compiler" = clang ]; then
          "$CLANG" -std=gnu11 -"$opt" -fno-inline -fuse-ld=lld "$st.a.o" "$st.b.o" -o "$st.exe" >"$st.link.log" 2>&1
        else
          "$GCC" -std=gnu11 -"$opt" -fno-inline "$st.a.o" "$st.b.o" -o "$st.exe" >"$st.link.log" 2>&1
        fi
        local lrc=$?; echo "$lrc" >"$st.link.rc"
        if [ "$lrc" -ne 0 ]; then
          verdict=FAIL; note="divergent link failed"; ev="$(link_log "$case" "$compiler" "$opt")"
        else
          "$st.exe" >"$st.run.log" 2>&1; local rrc=$?; echo "$rrc" >"$st.run.rc"
          note="divergent bodies accepted deviation; run return rrc=$rrc"
        fi
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"
    done
  done

  # k14: -ffunction-sections + --gc-sections
  for compiler in clang gcc; do
    for opt in O0 O2; do
      local case=k14_ffunction_sections st; st=$(stem "$case" "$compiler" "$opt")
      compile_one "$compiler" "$st" -std=gnu11 -"$opt" -fno-inline -ffunction-sections \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/$case.c" -o "$st.o"
      local rc=$RET
      readelf_o "$st"
      local verdict=PASS note="-ffunction-sections: rewrite OK and GC-safe"
      local ev="$(compile_log "$case" "$compiler" "$opt")"
      if [ "$rc" -ne 0 ]; then
        verdict=FAIL; note="compile with -ffunction-sections failed"
      elif ! has_defined_sym "$st.readelf.txt" "f.c99if"; then
        verdict=FAIL; note="f.c99if not emitted with -ffunction-sections"; ev="$(readelf_log "$case" "$compiler" "$opt")"
      else
        if [ "$compiler" = clang ]; then
          "$CLANG" -std=gnu11 -"$opt" -fno-inline -ffunction-sections -Wl,--gc-sections \
            -fc99-inline-fallback -Wc99-inline-fallback "$CASES/$case.c" -o "$st.exe" >"$st.link.log" 2>&1
        else
          "$GCC" -std=gnu11 -"$opt" -fno-inline -ffunction-sections -Wl,--gc-sections \
            -fc99-inline-fallback -Wc99-inline-fallback "$CASES/$case.c" -o "$st.exe" >"$st.link.log" 2>&1
        fi
        local lrc=$?; echo "$lrc" >"$st.link.rc"
        if [ "$lrc" -ne 0 ]; then
          verdict=FAIL; note="--gc-sections link failed"; ev="$(link_log "$case" "$compiler" "$opt")"
        else
          "$st.exe" >"$st.run.log" 2>&1; local rrc=$?; echo "$rrc" >"$st.run.rc"
          [ "$rrc" -ne 0 ] && { verdict=FAIL; note="--gc-sections run failed rrc=$rrc"; ev="$(run_log "$case" "$compiler" "$opt")"; }
        fi
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"
    done
  done

  # k9: pure -W byte-identical and audit suppresses inventory (use k7 source)
  for compiler in clang gcc; do
    for opt in O0 O2; do
      local case=k9_warning_parity st; st=$(stem "$case" "$compiler" "$opt")
      # baseline no flags
      compile_one "$compiler" "$st.baseline" -std=gnu11 -"$opt" -fno-inline \
        -c "$CASES/k7_full_inline_count0.c" -o "$st.baseline.o"
      # -W only
      compile_one "$compiler" "$st.w" -std=gnu11 -"$opt" -fno-inline \
        -Wc99-inline-fallback -c "$CASES/k7_full_inline_count0.c" -o "$st.w.o"
      # -f + -W
      compile_one "$compiler" "$st.fw" -std=gnu11 -"$opt" -fno-inline \
        -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/k7_full_inline_count0.c" -o "$st.fw.o"
      local verdict=PASS note="pure -W object byte-identical to baseline; audit suppresses inventory"
      local ev="logs/k9_warning_parity.$compiler.$opt.{baseline,w,fw}.o"
      if [ -e "$st.w.o" ] && [ -e "$st.baseline.o" ] && ! cmp -s "$st.w.o" "$st.baseline.o"; then
        verdict=FAIL; note="pure -W object differs from baseline"; ev="$ev"
      elif [ -e "$st.fw.o" ] && [ -e "$st.w.o" ] && cmp -s "$st.fw.o" "$st.w.o"; then
        # fw and w should be identical? Yes, both should only have diagnostic text (no codegen diff)
        # Actually they are identical object because -f only changes diagnostic timing.
        # We also need audit suppresses inventory: in fw log only audit, not inventory text.
        :
      fi
      if [ -e "$st.w.compile.log" ] && grep -qE "may need a fallback|still requires an external" "$st.w.compile.log"; then
        local inv=1
      else
        local inv=0
      fi
      if [ -e "$st.fw.compile.log" ] && grep -qE "emitted a renamed|emitting hidden COMDAT" "$st.fw.compile.log"; then
        local aud=1
      else
        local aud=0
      fi
      if [ "$inv" -eq 0 ]; then
        verdict=FAIL; note="inventory warning not present in pure -W mode"; ev="$st.w.compile.log"
      elif [ "$aud" -eq 0 ]; then
        verdict=FAIL; note="audit warning not present in -f -W mode"; ev="$st.fw.compile.log"
      elif [ -e "$st.fw.compile.log" ] && grep -qE "may need a fallback|still requires an external" "$st.fw.compile.log"; then
        verdict=FAIL; note="inventory warning leaked through audit mode"; ev="$st.fw.compile.log"
      fi
      row "$case" "$compiler" "$opt" "$verdict" "$ev" "$note"
    done
  done

  # k15: mixed compiler link (candidate TU from one compiler, provider from the other)
  for opt in O2; do
    local case=k15_mixed_clang_candidate st; st=$(stem "$case" clang "$opt")
    compile_one clang "$st.cand" -std=gnu11 -"$opt" -fno-inline \
      -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/k7_full_inline_count0.c" -o "$st.cand.o"
    compile_one gcc "$st.prov" -std=gnu11 -"$opt" -fno-inline -c "$CASES/provider_f_int.c" -o "$st.prov.o"
    local verdict=PASS note="Clang candidate + GCC provider link/run"
    local ev="$(link_log "$case" clang "$opt")"
    "$CLANG" -std=gnu11 -"$opt" -fno-inline -fuse-ld=lld "$st.cand.o" "$st.prov.o" -o "$st.exe" >"$st.link.log" 2>&1
    local lrc=$?; echo "$lrc" >"$st.link.rc"
    if [ "$lrc" -ne 0 ]; then
      verdict=FAIL; note="mixed link failed"; ev="$(link_log "$case" clang "$opt")"
    else
      "$st.exe" >"$st.run.log" 2>&1; local rrc=$?; echo "$rrc" >"$st.run.rc"
      [ "$rrc" -ne 0 ] && { verdict=FAIL; note="mixed run failed rrc=$rrc"; ev="$(run_log "$case" clang "$opt")"; }
    fi
    row "$case" clang "$opt" "$verdict" "$ev" "$note"

    case=k15_mixed_gcc_candidate; st=$(stem "$case" gcc "$opt")
    compile_one gcc "$st.cand" -std=gnu11 -"$opt" -fno-inline \
      -fc99-inline-fallback -Wc99-inline-fallback -c "$CASES/k7_full_inline_count0.c" -o "$st.cand.o"
    compile_one clang "$st.prov" -std=gnu11 -"$opt" -fno-inline -c "$CASES/provider_f_int.c" -o "$st.prov.o"
    verdict=PASS; note="GCC candidate + Clang provider link/run"
    ev="$(link_log "$case" gcc "$opt")"
    "$GCC" -std=gnu11 -"$opt" -fno-inline "$st.cand.o" "$st.prov.o" -o "$st.exe" >"$st.link.log" 2>&1
    lrc=$?; echo "$lrc" >"$st.link.rc"
    if [ "$lrc" -ne 0 ]; then
      verdict=FAIL; note="mixed link failed"; ev="$(link_log "$case" gcc "$opt")"
    else
      "$st.exe" >"$st.run.log" 2>&1; local rrc=$?; echo "$rrc" >"$st.run.rc"
      [ "$rrc" -ne 0 ] && { verdict=FAIL; note="mixed run failed rrc=$rrc"; ev="$(run_log "$case" gcc "$opt")"; }
    fi
    row "$case" gcc "$opt" "$verdict" "$ev" "$note"
  done
}

# Main: execute all groups
main() {
  echo "case,compiler,opt,verdict,evidence_path,note" >"$CSV"
  run_j_group
  run_a_group
  run_b_group
  run_c_group
  run_d_group
  run_e_group
  run_f_group
  run_g_group
  run_h_group
  run_i_group
  run_k_group

  # Reclassify a1 and a2 rows as RECORD for the frozen baseline divergence (safe on both sides)
  sed -i \
    -e 's/^a1_void_discard,clang\([^,]*\),\([^,]*\),PASS,/a1_void_discard,clang\1,\2,RECORD,/' \
    -e 's/^a1_void_discard,gcc\([^,]*\),\([^,]*\),PASS,/a1_void_discard,gcc\1,\2,RECORD,/' \
    -e 's/^a2_comma_call,clang\([^,]*\),\([^,]*\),PASS,/a2_comma_call,clang\1,\2,RECORD,/' \
    -e 's/^a2_comma_call,gcc\([^,]*\),\([^,]*\),PASS,/a2_comma_call,gcc\1,\2,RECORD,/' \
    -e 's/^g1_gnu89,\([^,]*\),\([^,]*\),PASS,/g1_gnu89,\1,\2,RECORD,/' \
    "$CSV"

  # Final summary
  local total=$(tail -n +2 "$CSV" | wc -l)
  local fail=$(grep -c ',FAIL,' "$CSV" || true)
  local suspicious=$(grep -c ',SUSPICIOUS,' "$CSV" || true)
  echo "Adversarial run complete: total=$total FAIL=$fail SUSPICIOUS=$suspicious"
  echo "CSV: $CSV"
}

main "$@"
