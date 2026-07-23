#!/usr/bin/env bash
set -euo pipefail

usage() {
  printf 'usage: %s OUTPUT_DIR ROOT [ROOT ...]\n' "$0" >&2
  exit 2
}

[ "$#" -ge 2 ] || usage
OUT="$1"
shift
mkdir -p "$OUT"

MATCHES="$OUT/c99if-symbols.tsv"
ERRORS="$OUT/readelf-errors.tsv"
SUMMARY="$OUT/summary.txt"
FILES="$OUT/scanned-files.txt"

: >"$MATCHES"
: >"$ERRORS"
: >"$FILES"
printf 'path\ttable\tbind\tvisibility\tsection\tsymbol\n' >"$MATCHES"

elf_count=0
file_count=0
while IFS= read -r -d '' file; do
  file_count=$((file_count + 1))
  if ! readelf -h "$file" >/dev/null 2>&1; then
    continue
  fi
  elf_count=$((elf_count + 1))
  printf '%s\n' "$file" >>"$FILES"

  sym="$OUT/.symbols.$$"
  if ! readelf -Ws "$file" >"$sym" 2>"$OUT/.error.$$"; then
    printf '%s\t%s\n' "$file" "$(tr '\n' ' ' <"$OUT/.error.$$")" >>"$ERRORS"
    rm -f "$sym" "$OUT/.error.$$"
    continue
  fi

  awk -v path="$file" '
    /^Symbol table / {
      table=$3
      gsub(/[\047:]/, "", table)
      next
    }
    $1 ~ /^[0-9]+:$/ && $8 ~ /\.c99if(@.*)?$/ {
      printf "%s\t%s\t%s\t%s\t%s\t%s\n", path, table, $5, $6, $7, $8
    }
  ' "$sym" >>"$MATCHES"
  rm -f "$sym" "$OUT/.error.$$"
done < <(find "$@" -xdev -type f -print0 2>"$OUT/find-errors.log" | sort -z)

match_count=$(( $(wc -l <"$MATCHES") - 1 ))
{
  printf 'roots:'
  printf ' %s' "$@"
  printf '\nfiles_considered: %s\n' "$file_count"
  printf 'elf_files_scanned: %s\n' "$elf_count"
  printf 'c99if_suffix_symbols: %s\n' "$match_count"
  printf 'readelf_errors: %s\n' "$(wc -l <"$ERRORS")"
} >"$SUMMARY"

if [ "$match_count" -ne 0 ]; then
  exit 1
fi
