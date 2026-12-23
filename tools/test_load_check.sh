#!/usr/bin/env bash
# ORIGINAL: tools/load_check.jl's own cases — no swipl-devel twin. FIXTURE packages in a temp dir; each case is judged
# by the exit code AND the text the output must hold (file:line of a bad expression, the counts). Both directions: a
# good package passes; an undefined name, two bad expressions, a global typed twice, a wrong include path, a parse error
# and a name a submodule does not see are refused (exit 1); a package with nothing to evaluate and the set-up faults (a
# dependency that is not installed included) are refused (exit 2). Julia: $JULIA or `julia` on PATH. Exit 0 only if every case passes.
# (Julia 1.13 ALLOWS a `const` or a `struct` defined twice, so the "typed twice" case is a typed global.)
set -uo pipefail
REAL="$(cd "$(dirname "$0")/.." && pwd)"
TOOL="$REAL/tools/load_check.jl"
JULIA="${JULIA:-julia}"
W="$(mktemp -d "${TMPDIR:-/tmp}/ldc.XXXXXX")" || { echo "test_load_check: no scratch dir: nothing was tested"; exit 3; }
trap 'rm -rf "$W"' EXIT
pass=0 fail=0

# mk NAME — the fixture package W/NAME, named Fix; its src/Fix.jl is read from stdin
mk() {
    mkdir -p "$W/$1/src"
    printf 'name = "Fix"\n' > "$W/$1/Project.toml"
    cat > "$W/$1/src/Fix.jl"
}

# run_ DIR... — the tool on the arguments; sets out and rc
run_() {
    out="$("$JULIA" --startup-file=no --compile=min -O0 "$TOOL" "$@" 2>&1)"
    rc=$?
}

# want LABEL RC TEXT... — the last run: its exit code is RC and every TEXT occurs in its output
want() {
    local label="$1" code="$2" ok=1 text
    shift 2
    [ "$rc" = "$code" ] || ok=0
    for text in "$@"; do printf '%s' "$out" | grep -qF -- "$text" || ok=0; done
    if [ "$ok" = 1 ]; then pass=$((pass + 1)); echo "  ok   $label (exit $rc)"
    else fail=$((fail + 1)); echo "  FAIL $label: exit $rc, want $code, texts: $*"; printf '%s\n' "$out" | sed 's/^/       /'; fi
}

mk good <<'EOF'
"""a documented module"""
module Fix
const A = 1
include("sub/b.jl")
module Inner
c() = 1
end
end
EOF
mkdir -p "$W/good/src/sub"; printf 'b = A + 1\n' > "$W/good/src/sub/b.jl"
run_ "$W/good"
want "a good package passes, with the count of what was evaluated" 0 "LOAD_CHECK expressions=3 bad=0 seconds="

mk undef <<'EOF'
module Fix
const A = 1
const B = NoSuchName + A
end
EOF
run_ "$W/undef"
want "an undefined name at top level is refused on its file:line" 1 "LOAD_CHECK BAD src/Fix.jl:3: UndefVarError" "NoSuchName" "expressions=2 bad=1 "

mk two <<'EOF'
module Fix
first_bad = MissingOne
include("b.jl")
last_good = 1
end
EOF
printf 'x = 1\ny = MissingTwo\n' > "$W/two/src/b.jl"
run_ "$W/two"
want "two bad expressions are both reported, and the check goes on past them" 1 "src/Fix.jl:2: " "MissingOne" "src/b.jl:2: " "MissingTwo" "expressions=4 bad=2 "

mk empty <<'EOF'
module Fix
include("b.jl")
end
EOF
: > "$W/empty/src/b.jl"
run_ "$W/empty"
want "a package with nothing to evaluate is refused" 2 "expressions=0 bad=0 " "no expression was evaluated"

mk typed <<'EOF'
module Fix
global G::Int = 1
global G::String = "a"
end
EOF
run_ "$W/typed"
want "a global typed twice is refused on its second line" 1 "src/Fix.jl:3: " "cannot set type for global" "bad=1 "

mk path <<'EOF'
module Fix
a = 1
include("nowhere.jl")
end
EOF
run_ "$W/path"
want "a wrong include path is refused on the line of the include" 1 "src/Fix.jl:3: " "nowhere.jl" "bad=1 "

mk parse <<'EOF'
module Fix
include("b.jl")
end
EOF
printf 'a = 1\ny = "\\+ goal"\n' > "$W/parse/src/b.jl"
run_ "$W/parse"
want "a parse error is refused" 1 "src/b.jl:2: " "parse: " "bad=1 "

mk sub <<'EOF'
module Fix
const A = 1
module Inner
b = A
end
end
EOF
run_ "$W/sub"
want "a submodule is a module of its own: a parent's name is not seen in it" 1 "src/Fix.jl:4: UndefVarError" "bad=1 "

run_ "$W/nowhere"
want "no such package directory is refused" 2 "no Project.toml with a name"
mkdir -p "$W/noentry"; printf 'name = "Fix"\n' > "$W/noentry/Project.toml"
run_ "$W/noentry"
want "a package without its entry file is refused" 2 "no entry file"
run_ "$W/good" "$W/good"
want "two arguments are refused" 2 "usage:"
mk nodep <<'EOF'
module Fix
using NotInstalled
end
EOF
printf '[deps]\nNotInstalled = "00000000-0000-0000-0000-000000000001"\n' >> "$W/nodep/Project.toml"
run_ "$W/nodep"
want "a dependency the active project cannot load is a set-up fault, not a bad expression" 2 "dependency NotInstalled" "nothing was checked"

echo "test_load_check: $pass passed, $fail failed"
[ "$fail" = 0 ]
