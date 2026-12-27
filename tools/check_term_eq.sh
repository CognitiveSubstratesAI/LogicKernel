#!/usr/bin/env bash
# ORIGINAL: no swipl-devel counterpart — the tree-wide grep for an atom compared with `==` or `!=` against
# `mk_sym(...)` (S13SYMEQ). The alternative term type refuses `==` on terms (test/term_under_test.jl), so such a
# comparison is red on it. The forms are `_sym_is(a, :x)` (src/os/pl-file.jl) and, for two terms,
# `compareStandard(a, b, true) == CMP_EQUAL`.
#
#   tools/check_term_eq.sh [ROOT]     scan ROOT/src and ROOT/packages (default: this checkout), *.jl only
#
# Plain bash + grep, no julia. A line is a hit when it is not a comment line (first non-blank character `#`) and
#     `==` / `!=` is followed by `mk_sym(`, with or without an opening parenthesis of a tuple between, or
#     a whole `mk_sym(...)` call (up to two levels of nested parentheses) is followed by `==` / `!=`.
# `===` is no hit, nor is `sym_key(mk_sym(...)) == k`. A comparison of two term variables is out of reach of a
# grep. Output: `check_term_eq: path:line: text` per hit, then the count. Exit status: 0 no hit; 1 at least one
# hit; 2 usage, or a tree with no .jl file under src/ and packages/. Its cases: tools/test_check_term_eq.sh.
set -u
ROOT="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
[ -d "$ROOT" ] || { echo "check_term_eq: no such directory: $ROOT" >&2; exit 2; }
dirs=()
for d in src packages; do [ -d "$ROOT/$d" ] && dirs+=("$ROOT/$d"); done
[ "${#dirs[@]}" -gt 0 ] || { echo "check_term_eq: $ROOT has neither src/ nor packages/" >&2; exit 2; }
n="$(find "${dirs[@]}" -name '*.jl' | wc -l)"
[ "$n" -gt 0 ] || { echo "check_term_eq: no .jl file under ${dirs[*]}: an empty scan proves nothing" >&2; exit 2; }
FWD='(^|[^=!<>])(==|!=)[[:space:]]*\(?[[:space:]]*mk_sym\('
REV='mk_sym\(([^()]|\(([^()]|\([^()]*\))*\))*\)[[:space:]]*(==|!=)([^=]|$)'
hits="$(grep -rnE --include='*.jl' -e "$FWD" -e "$REV" "${dirs[@]}" | grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' | sed "s|^$ROOT/||")"
if [ -n "$hits" ]; then
    printf '%s\n' "$hits" | sed -E 's/^([^:]+):([0-9]+):[[:space:]]*(.*)$/check_term_eq: \1:\2: \3/' | cut -c1-240
    echo "check_term_eq: $(printf '%s\n' "$hits" | wc -l) hit(s): use \`_sym_is(a, :x)\` or \`compareStandard\`"
    exit 1
fi
echo "check_term_eq: $n .jl file(s) scanned, no term compared with mk_sym"
exit 0
