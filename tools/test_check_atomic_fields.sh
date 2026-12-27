#!/usr/bin/env bash
# ORIGINAL: tools/check_atomic_fields.sh's own cases — no swipl-devel counterpart. FAKE trees in a temp dir; each
# case is judged by the exit code AND the text the message names. Both directions: a clean tree passes (it holds
# the look-alikes: every atomic macro form, a comment, a string, a plain field of the same name on another type),
# each planted access fails on its own line, and a tree with nothing to check is refused with exit 2. The scan
# runs over the real tree too. Exit 0 only if every case passes.
set -uo pipefail
REAL="$(cd "$(dirname "$0")/.." && pwd)"
TOOL="$REAL/tools/check_atomic_fields.sh"
W="$(mktemp -d "${TMPDIR:-/tmp}/caf.XXXXXX")"
trap 'rm -rf "$W"' EXIT
pass=0 fail=0

mk() {   # mk NAME — a clean fake tree W/NAME with src/a.jl (11 lines) and test/b.jl (3 lines)
    mkdir -p "$W/$1/src" "$W/$1/test"
    cat > "$W/$1/src/a.jl" <<'EOF'
mutable struct atom
    @atomic references::UInt32
end
mutable struct PL_local_data
    @atomic atoms_unregistering::UInt64
end
mutable struct stream
    references::Int
end
f(ld) = @atomic ld.atoms_unregistering
g(s::stream) = s.references
EOF
    cat > "$W/$1/test/b.jl" <<'EOF'
# ld.atoms_unregistering in a comment, and "ld.atoms_unregistering" in a string, are not code
@atomic ld.atoms_unregistering = 0; x = (@atomic :acquire ld.atoms_unregistering) + @atomicswap ld.atoms_unregistering = 1
r(at, w) = @atomic LK.fetchAtomArray(at, w).references
EOF
}
# case LABEL WANT_RC NAMED DIR — the tool on DIR; NAMED (when given) must occur in the output
case_() {
    local label="$1" want="$2" named="$3" dir="$4" out rc ok=1
    out="$("$TOOL" "$dir" 2>&1)"
    rc=$?
    [ "$rc" = "$want" ] || ok=0
    if [ -n "$named" ]; then printf '%s' "$out" | grep -qF -- "$named" || ok=0; fi
    if [ "$ok" = 1 ]; then pass=$((pass + 1)); echo "  ok   $label (exit $rc)"
    else fail=$((fail + 1)); echo "  FAIL $label: exit $rc, want $want, named '$named'"; printf '%s\n' "$out" | head -20 | sed 's/^/       /'; fi
}
plant() {   # plant NAME LINE... — a clean tree with the lines added to test/b.jl (the first is line 4)
    local name="$1"; shift
    mk "$name"; printf '%s\n' "$@" >> "$W/$name/test/b.jl"
}

mk clean
case_ "a clean tree, look-alikes included, passes" 0 "2 .jl file(s) scanned, 2 @atomic field name(s)" "$W/clean"

plant read 'y = ld.atoms_unregistering'
case_ "a plain read is a hit, on its line" 1 "test/b.jl:4: plain access of the @atomic field \`atoms_unregistering\` of \`ld\`" "$W/read"
plant write 'ld.atoms_unregistering = 0'
case_ "a plain write is a hit" 1 "test/b.jl:4:" "$W/write"
plant rhs '@atomic ld.atoms_unregistering = ld.atoms_unregistering + 1'
case_ "the right side of an atomic write is a plain read" 1 "1 finding(s)" "$W/rhs"
plant interp 's = "v=$(ld.atoms_unregistering)"'
case_ "an interpolation in a string is code" 1 "test/b.jl:4:" "$W/interp"
plant byname 'y = getfield(ld, :atoms_unregistering)'
case_ "getfield without an order is a hit" 1 "test/b.jl:4:" "$W/byname"
plant ordered 'y = getfield(ld, :atoms_unregistering, :acquire)'
case_ "getfield with an order is not" 0 "" "$W/ordered"
plant destr '(; atoms_unregistering) = ld'
case_ "a property destructuring is a hit" 1 "test/b.jl:4:" "$W/destr"
plant call 'y = LK.fetchAtomArray(at, 1).references'
case_ "a shared name: what a producer returns" 1 "test/b.jl:4: plain access of the @atomic field \`references\`" "$W/call"
plant helper '_ap(at, w) = LK.atomValue(at, w)' 'y = _ap(at, 1).references'
case_ "a shared name: what a helper over a producer returns" 1 "test/b.jl:5:" "$W/helper"
plant bound 'a = LK.atomValue(at, w)' 'y = a.references'
case_ "a shared name: a variable bound to a producer" 1 "test/b.jl:5:" "$W/bound"
plant typed 'h(a::LK.atom) = a.references'
case_ "a shared name: a variable typed with the holder" 1 "test/b.jl:4:" "$W/typed"
plant scope 'function p(at)' '    a = LK.atomValue(at, 1)' '    return @atomic a.references' 'end' 'function q(a)' '    return a.references' 'end'
case_ "a binding does not reach past its block's end" 0 "" "$W/scope"
plant ref 'y = a.references[]' 'a = LK.atomValue(at, 1)'
case_ "a Ref named references is not the atom's field" 0 "" "$W/ref"

mk noentry; printf 'mutable struct z\n    @atomic zz::Int\nend\nstruct y\n    zz::Int\nend\n' >> "$W/noentry/src/a.jl"
case_ "a shared name without an exception entry fails" 1 "\`zz\` (atomic at src/a.jl:13) is also a plain field" "$W/noentry"

mkdir -p "$W/empty/src"
case_ "a tree with no declaration is refused" 2 "an empty scan proves nothing" "$W/empty"
case_ "no such directory is refused" 2 "no such directory" "$W/nowhere"

case_ "the real tree has no plain access" 0 "no plain access" "$REAL"
if "$TOOL" "$REAL" | grep -q 'names no @atomic field'; then fail=$((fail + 1)); echo "  FAIL the real tree has a stale exception"
else pass=$((pass + 1)); echo "  ok   no exception of the real tree is stale"; fi

echo "test_check_atomic_fields: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
