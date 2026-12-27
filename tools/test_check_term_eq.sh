#!/usr/bin/env bash
# ORIGINAL: tools/check_term_eq.sh's own cases — no swipl-devel counterpart. FAKE trees in a temp dir; each case is
# judged by the exit code AND the file:line the message names. Both directions: a clean tree passes (it holds the
# look-alikes), each planted form fails on its own line, the same file passes once the line is replaced, and a
# tree with no .jl file is refused with exit 2. Then the real tree. Exit 0 only if every case passes.
set -uo pipefail
REAL="$(cd "$(dirname "$0")/.." && pwd)"
TOOL="$REAL/tools/check_term_eq.sh"
W="$(mktemp -d "${TMPDIR:-/tmp}/cte.XXXXXX")"
trap 'rm -rf "$W"' EXIT
pass=0 fail=0

mk() {   # mk NAME — a clean fake tree W/NAME with src/a.jl and packages/p/b.jl
    mkdir -p "$W/$1/src" "$W/$1/packages/p"
    cat > "$W/$1/src/a.jl" <<'EOJ'
f(a) = _sym_is(a, :x)
g(T, k) = sym_key(mk_sym(T, :x)) == k
# a == mk_sym(T, :x) in a comment is not code
h(T, a) = a === mk_sym(T, :x)
i(T) = lookup(mk_sym(T, :(==)), 2)
EOJ
    cat > "$W/$1/packages/p/b.jl" <<'EOJ'
j(T) = mk_sym(T, Symbol("a"))
EOJ
}
case_() {   # case LABEL WANT_RC NAMED DIR
    local label="$1" want="$2" named="$3" dir="$4" out rc ok=1
    out="$("$TOOL" "$dir" 2>&1)"
    rc=$?
    [ "$rc" = "$want" ] || ok=0
    if [ -n "$named" ]; then printf '%s' "$out" | grep -qF -- "$named" || ok=0; fi
    if [ "$ok" = 1 ]; then pass=$((pass + 1)); echo "  ok   $label (exit $rc)"
    else fail=$((fail + 1)); echo "  FAIL $label: exit $rc, want $want, named '$named'"; printf '%s\n' "$out" | sed 's/^/       /'; fi
}
# plant NAME LINE — a clean tree with LINE appended to src/a.jl (line 6)
plant() { mk "$1"; printf '%s\n' "$2" >> "$W/$1/src/a.jl"; }

mk clean
case_ "a clean tree, look-alikes and a comment included, passes" 0 "2 .jl file(s) scanned" "$W/clean"
plant t1 'x(T, a) = a == mk_sym(T, :x)'
case_ "a == mk_sym is a hit, on its line" 1 "src/a.jl:6:" "$W/t1"
plant t2 'x(T, a) = a != mk_sym(T, :x)'
case_ "a != mk_sym is a hit" 1 "src/a.jl:6:" "$W/t2"
plant t3 'x(T, a) = mk_sym(T, :x) == a'
case_ "reversed order is a hit" 1 "src/a.jl:6:" "$W/t3"
plant t4 'x(T, a) = mk_sym(T, Symbol(String(a))) != a'
case_ "reversed order with nested calls is a hit" 1 "src/a.jl:6:" "$W/t4"
plant t5 'x(T, f) = f == (mk_sym(T, :x), 1)'
case_ "a tuple holding mk_sym is a hit" 1 "src/a.jl:6:" "$W/t5"
mk t6; printf 'x(T, a) = a == mk_sym(T, :x)\n' >> "$W/t6/packages/p/b.jl"
case_ "packages/ is scanned" 1 "packages/p/b.jl:2:" "$W/t6"
sed -i 's/a == mk_sym(T, :x)$/_sym_is(a, :x)/' "$W/t6/packages/p/b.jl"
case_ "the same tree passes once the line is fixed" 0 "no term compared" "$W/t6"
mkdir -p "$W/empty/src"
case_ "a tree with no .jl file is refused" 2 "an empty scan proves nothing" "$W/empty"
case_ "no such directory is refused" 2 "no such directory" "$W/nowhere"
case_ "the real tree passes" 0 "no term compared" "$REAL"

echo "test_check_term_eq: $pass passed, $fail failed"
[ "$fail" = 0 ]
