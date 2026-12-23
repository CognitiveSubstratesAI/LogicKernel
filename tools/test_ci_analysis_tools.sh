#!/usr/bin/env bash
# ORIGINAL: no swipl-devel counterpart — the tests of tools/ci_analysis_tools.sh --check: planted differences in a STUB
# environment (a hand-written Project.toml and Manifest.toml) against a stub workflow. No julia, no network, no compile.
#
#   tools/test_ci_analysis_tools.sh          # exit 0 only if every case passes
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
S="$ROOT/tools/ci_analysis_tools.sh"
T="$(mktemp -d "${TMPDIR:-/tmp}/ci_analysis.XXXXXX")"
trap 'rm -rf "$T"' EXIT
pass=0 fail=0
check() {   # check NAME WANT_EXIT GOT_EXIT
    if [ "$2" = "$3" ]; then pass=$((pass + 1)); echo "  ok   $1"
    else fail=$((fail + 1)); echo "  FAIL $1: exit $3, want $2"; fi
}
has() {   # has NAME FILE PATTERN
    grep -qE -- "$3" "$2"; check "$1" 0 $?
}

cat > "$T/CI.yml" <<'YML'
      - name: Install the analysis tools into the default environment
        run: |
          julia -e 'using Pkg; Pkg.add([
            PackageSpec(url="https://x.invalid/a/LoweredCodeUtils.jl", rev="aaaa"),
            PackageSpec(url="https://x.invalid/a/JET.jl", rev="bbbb"),
            PackageSpec(url="https://x.invalid/a/Aqua.jl", rev="cccc"),
            PackageSpec(name="AllocCheck"),
            PackageSpec(name="LLVM", version="10.4.3")])'
YML

stub() {   # stub DIR — an environment that matches the workflow above
    mkdir -p "$1"
    printf '[deps]\n' > "$1/Project.toml"
    printf 'manifest_format = "2.0"\n' > "$1/Manifest.toml"
    local p
    for p in LoweredCodeUtils:aaaa JET:bbbb Aqua:cccc AllocCheck: LLVM:; do
        printf '%s = "00000000-0000-0000-0000-000000000000"\n' "${p%:*}" >> "$1/Project.toml"
        printf '[[deps.%s]]\nversion = "%s"\n' "${p%:*}" "$([ "${p%:*}" = LLVM ] && echo 10.4.3 || echo 1.0.0)" >> "$1/Manifest.toml"
        [ -z "${p#*:}" ] || printf 'repo-rev = "%s"\n' "${p#*:}" >> "$1/Manifest.toml"
    done
}
run() {   # run ENV OUT [YML]
    LOGICKERNEL_CI_YML="${3:-$T/CI.yml}" LOGICKERNEL_ANALYSIS_ENV="$1" "$S" --check > "$2" 2>&1
}

stub "$T/good"
run "$T/good" "$T/out";                                check "a matching environment exits 0" 0 $?
[ "$(grep -c '^  ok ' "$T/out")" = 5 ];                check "…naming all five packages" 0 $?

stub "$T/rev";  sed -i 's/"bbbb"/"b000"/' "$T/rev/Manifest.toml"
run "$T/rev" "$T/out";                                 check "another revision exits 1" 1 $?
has "…with the wanted and the installed one" "$T/out" 'DIFF JET +wanted rev bbbb, installed b000'
[ "$(grep -c '^  DIFF ' "$T/out")" = 1 ];              check "…and only that package differs" 0 $?

stub "$T/reg";  sed -i '/repo-rev = "cccc"/d' "$T/reg/Manifest.toml"
run "$T/reg" "$T/out";                                 check "a registry install where CI takes a revision exits 1" 1 $?
has "…saying it has none" "$T/out" 'DIFF Aqua .*no revision'

stub "$T/ver";  sed -i 's/"10\.4\.3"/"11.0.0"/' "$T/ver/Manifest.toml"
run "$T/ver" "$T/out";                                 check "another LLVM version exits 1" 1 $?
has "…naming it" "$T/out" 'DIFF LLVM +wanted version 10\.4\.3, installed 11\.0\.0'

stub "$T/gone"; sed -i '/^AllocCheck = /d' "$T/gone/Project.toml"
run "$T/gone" "$T/out";                                check "a package that is no direct dependency exits 1" 1 $?
has "…as not installed" "$T/out" 'DIFF AllocCheck .*not installed'

run "$T/absent" "$T/out";                              check "no environment exits 1" 1 $?
has "…saying so" "$T/out" 'no environment at'
[ ! -e "$T/absent" ];                                  check "…and --check creates nothing" 0 $?

cp "$T/CI.yml" "$T/split.yml"
echo '            PackageSpec(url="https://x.invalid/a/JET.jl", rev="dddd")' >> "$T/split.yml"
run "$T/good" "$T/out" "$T/split.yml";                 check "two revisions of one URL exit 1" 1 $?
has "…naming the URL" "$T/out" 'two revisions .*JET\.jl'

# the real workflow: --check reads all five from it (every one a DIFF against an empty environment)
LOGICKERNEL_ANALYSIS_ENV="$T/absent" "$S" --check > "$T/real" 2>&1
[ "$(grep -c '^  DIFF ' "$T/real")" = 5 ];             check "CI.yml itself yields five packages" 0 $?

echo "tools/test_ci_analysis_tools.sh: $pass passed, $fail failed"
[ "$fail" = 0 ]
