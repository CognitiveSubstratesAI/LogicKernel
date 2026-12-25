#!/usr/bin/env bash
# tools/test_warm.sh — the warm lane's own tests (tools/warm.sh, tools/warm_session.jl), each judged
# by the EXIT CODE the lane returns, never by its printed text (user, 2026-10-03: "the lane's own
# mutation-proved tests"). Starts its own daemon and stops it.
#
#   tools/test_warm.sh          # exit 0 only if every case passes
#   tools/test_warm.sh rss      # the daemon's-memory cases alone
#   tools/test_warm.sh structs  # the struct gate's cases alone
#   tools/test_warm.sh fast     # the fast static pre-check's planted-defect cases alone (and the declarations check's)
#   tools/test_warm.sh cap      # the task-ceiling cases alone (no daemon)
#   tools/test_warm.sh workload # the switch of the precompile workload alone (no daemon)
#   tools/test_warm.sh lanes    # the daemon lanes alone (second/third lane plan, the Manifest.toml copy; no daemon)
#   tools/test_warm.sh guard    # the daemon guard alone: one daemon at a time, the idle exit, the budget
#   tools/test_warm.sh bgfiles  # the branch-gate's file selection alone (no daemon)
#   tools/test_warm.sh gatebase # the gate base: committed changes selected (no daemon)
#   tools/test_warm.sh srcmap   # the source-to-test map: a changed src definition selects its tests (no daemon)
#   tools/test_warm.sh noswipl  # the no-swipl pass: CI's Pkg.test condition, the inert guard on
#   tools/test_warm.sh bgbudget # the branch-gate's time budget alone (no daemon)
#   tools/test_warm.sh stale    # the stale-daemon recovery cases alone
#   tools/test_warm.sh refuse   # the pkgdir assertion's refusal alone (no daemon)
#   tools/test_warm.sh inventory # the upstream forwarding and the `inventory` cases alone
#   tools/test_warm.sh main     # the whole flow EXCEPT the cases that are modes of their own (below)
#   tools/test_warm.sh shard NAME # one CI shard (tools/test_warm_shards.tsv): its modes in turn, totals summed
#
# THE SHARDS (D-0059, 2026-10-20): CI runs the suite as several jobs, one `shard NAME` each. The default
# run (no argument) is `main` + every other mode in one process, so the shards' passes sum to the default
# run's by construction; tools/test_warm_shards.tsv declares the shards and that total, and
# tools/evidence_ci.py `warm` fails a run with a shard missing, empty or red, or the sum off.
#
# What a lane must never do, case by case: report a failure as success; run code Revise failed to
# load and present the result as fresh; run a file on fewer implementations than the suite does.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
W="$ROOT/tools/warm.sh"
# (user, 2026-10-16) every preflight here STUBS the full static-analysis file (warm.sh's test seam):
# these cases check the preflight's logic, and the file is 25–28 min on a cold daemon, ~2 min warm —
# the suite must finish in minutes either way. The fast pre-check stays real; the full file is NOT a local
# pre-push step any more (audit D-0220, 2026-10-29): Evidence's static_analysis shards run all of it on every gate
# SHA. Locally it is a debugging tool for a red shard (`warm.sh file test/test_static_analysis.jl reference`, alone).
export LOGICKERNEL_PREFLIGHT_STUB_STATIC=1
# (2026-10-17) the selection cases below were written for a gate base of HEAD (the working tree's own
# changes); the gate's default is the merge base with origin/main (`_gate_base`), which on a branch of
# committed steps names more — `_gatebase_cases` checks that side
export LOGICKERNEL_GATE_BASE=HEAD
# (2026-10-18) the preflight's CI check reads GitHub's verdict on origin/main — another commit's state,
# not this tree's: with main red, every preflight case here failed on it (886e761's own CI, the fix for
# that red main — a deadlock). The check itself is covered hermetically (test/test_gate_split.jl's stubs)
export LOGICKERNEL_CI_CHECK=off
if [ "${1:-}" = shard ]; then                        # one CI shard: its modes in turn, the totals summed
    name="${2:-}"
    # TEST SEAMS (test/test_gate_split.jl): the declaration and the runner of a mode, which are this
    # script and the repository's tsv unless planted
    groups="$(awk -F'\t' -v n="$name" '$1 == "shard" && $2 == n { print $3 }' "${LOGICKERNEL_TEST_WARM_SHARDS:-$ROOT/tools/test_warm_shards.tsv}")"
    [ -n "$groups" ] || { echo "test_warm: no shard '$name' in tools/test_warm_shards.tsv"; exit 2; }
    sp=0 sf=0
    for m in $groups; do
        # printed as it comes, not at the mode's end: a job cancelled at its limit then shows the case it was in (CI job
        # 159959628453, 2026-12-25: `rss` was running and its lines were lost with the variable that held them)
        log="$(mktemp)"; t0=$SECONDS
        "${LOGICKERNEL_TEST_WARM_RUNNER:-$0}" "$m" 2>&1 | tee "$log"; rc=${PIPESTATUS[0]}
        echo "test_warm (shard $name): mode $m took $((SECONDS - t0)) s"
        line="$(grep -E '^test_warm( \([a-z]+\))?: [0-9]+ passed, [0-9]+ failed$' "$log" | tail -1)"
        rm -f "$log"
        if [ -z "$line" ]; then
            echo "test_warm (shard $name): mode $m printed no totals (exit $rc)"; sf=$((sf + 1)); continue
        fi
        sp=$((sp + $(printf '%s' "$line" | sed -E 's/.*: ([0-9]+) passed, ([0-9]+) failed/\1/')))
        mf=$(printf '%s' "$line" | sed -E 's/.*: ([0-9]+) passed, ([0-9]+) failed/\2/')
        sf=$((sf + mf))
        [ "$rc" -eq 0 ] || [ "$mf" -gt 0 ] || sf=$((sf + 1))
    done
    echo "test_warm (shard $name): $sp passed, $sf failed"
    [ "$sf" -eq 0 ]; exit $?
fi
MAIN_ONLY=0; [ "${1:-}" = main ] && MAIN_ONLY=1       # `main`: the cases that are modes of their own are skipped
_unless_main() { [ "$MAIN_ONLY" = 1 ] || "$@"; }
mkdir -p "$ROOT/.warm"
T="$(mktemp -d "$ROOT/.warm/test.XXXXXX")"
trap '[ -f "$T/rules_common.jl.bak" ] && cp "$T/rules_common.jl.bak" "$ROOT/test/core_lang/rules_common.jl"; [ -f "$T/term_interface.jl.bak" ] && cp "$T/term_interface.jl.bak" "$ROOT/src/term_interface.jl"; [ -f "$T/manifest.bak" ] && cp "$T/manifest.bak" "$ROOT/test/static_analysis_manifest.jl"; [ -f "$T/port_check.jl.bak" ] && cp "$T/port_check.jl.bak" "$ROOT/tools/port_check.jl"; [ -f "$T/coverage_zero_known.bak" ] && cp "$T/coverage_zero_known.bak" "$ROOT/tools/coverage_zero_known.txt"; "$W" stop >/dev/null 2>&1; systemctl --user stop "logickernel-warm-decoy$$" "logickernel-warm-decoy$$two" "logickernel-warm-decoy$$sib" >/dev/null 2>&1; rm -rf "$T"; rm -f "$ROOT"/src/_preflight_probe_*.jl "$ROOT"/src/_struct_probe_*.jl "$ROOT"/test/core_lang/test_preflight_probe_*.jl' EXIT
pass=0 fail=0 _case_t=$SECONDS
check() {   # check NAME WANT_EXIT GOT_EXIT
    local s=$((SECONDS - _case_t)); _case_t=$SECONDS    # since the case before: a daemon's start stands on the first case after it
    [ "$s" -lt 5 ] || echo "  [$s s]"
    if [ "$2" = "$3" ]; then pass=$((pass + 1)); echo "  ok   $1"
    else fail=$((fail + 1)); echo "  FAIL $1: exit $3, want $2"; fi
}
has() {     # has NAME FILE PATTERN WANT(1 present / 0 absent)
    if grep -q "$3" "$2"; then got=1; else got=0; fi
    check "$1" "$4" "$got"
}

# THE DAEMON'S MEMORY (2026-10-11): a gate cycle starts by reading the daemon's resident set — under
# the limit it is kept, over it RESTARTED (a new pid) with the reason printed — and every reading
# goes to the log (a temporary one here, LOGICKERNEL_WARM_RSS_LOG). The size is planted
# (LOGICKERNEL_WARM_RSS_FAKE_KB); the preflight behind
# it is cut short by a planted fault, so each case costs seconds.
_rss_cases() {
    export LOGICKERNEL_WARM_RSS_LOG="$T/rss.log"        # planted sizes stay out of the real record
    pid0=$(cat "$ROOT/.warm/ready")
    LOGICKERNEL_WARM_RSS_FAKE_KB=1048576 LOGICKERNEL_PREFLIGHT_FAULT=format-empty LOGICKERNEL_PREFLIGHT_POOL=0 \
        "$W" preflight > "$T/pf" 2>&1
    [ "$(cat "$ROOT/.warm/ready")" = "$pid0" ]; check "rss: a daemon under the limit is kept" 0 $?
    has "…its size printed" "$T/pf" "daemon rss 1.0 GB (limit 5 GB)" 1
    tail -2 "$T/rss.log" > "$T/rss"
    has "…and logged at the gate's start" "$T/rss" "preflight.start.1.0 GB.kept" 1
    has "…and at its end" "$T/rss" "preflight.end.1.0 GB.exit 1" 1
    LOGICKERNEL_WARM_RSS_FAKE_KB=7864320 LOGICKERNEL_PREFLIGHT_FAULT=format-empty LOGICKERNEL_PREFLIGHT_POOL=0 \
        "$W" preflight > "$T/pf" 2>&1
    [ "$(cat "$ROOT/.warm/ready")" != "$pid0" ]; check "rss: a daemon over the limit is RESTARTED" 0 $?
    has "…with its reason" "$T/pf" "restarting the daemon — rss 7.5 GB > 5 GB" 1
    tail -2 "$T/rss.log" > "$T/rss"
    has "…and the restart logged" "$T/rss" "restarted (rss 7.5 GB > 5 GB)" 1
    "$W" send "$T/ok.jl" > /dev/null 2>&1; check "…and the new daemon answers" 0 $?
    pid1=$(cat "$ROOT/.warm/ready")
    LOGICKERNEL_WARM_RSS_MAX_GB=9 LOGICKERNEL_WARM_RSS_FAKE_KB=7864320 LOGICKERNEL_PREFLIGHT_FAULT=format-empty \
        LOGICKERNEL_PREFLIGHT_POOL=0 "$W" preflight > "$T/pf" 2>&1
    [ "$(cat "$ROOT/.warm/ready")" = "$pid1" ]; check "rss: the limit is LOGICKERNEL_WARM_RSS_MAX_GB" 0 $?
    unset LOGICKERNEL_WARM_RSS_LOG
}
# THE STRUCT GATE (2026-10-12): before a snippet is sent, a struct the daemon loaded whose definition
# CHANGED, or went away, restarts the daemon (a new pid), the reason printed and logged — "struct
# changed: <name>"; a NEW struct, a comment or a re-indentation restarts nothing. The probe struct
# is a file under src/ that LogicKernel does not include: the gate reads the source, so the daemon
# need not load it, and nothing else sees it.
_struct_cases() {
    probe="$ROOT/src/_struct_probe_$$.jl"
    pid() { cat "$ROOT/.warm/ready"; }
    sendok() { "$W" send "$T/ok.jl" > "$T/so" 2> "$T/se"; }
    rm -f "$ROOT/.warm/restart.log"
    sendok; check "structs: a send on an unchanged tree" 0 $?
    p0=$(pid)
    printf 'struct WarmStructProbe\n    a::Int\nend\n' > "$probe"
    sendok; check "structs: a NEW struct — the send passes" 0 $?
    [ "$(pid)" = "$p0" ]; check "…and the daemon is KEPT" 0 $?
    has "…with no restart announced" "$T/se" "struct changed" 0
    printf 'struct WarmStructProbe\n    a::Int\n    b::Int\nend\n' > "$probe"
    sendok; check "structs: a field ADDED — the send passes" 0 $?
    [ "$(pid)" != "$p0" ]; check "…on a RESTARTED daemon" 0 $?
    has "…with its reason" "$T/se" "restarting the daemon — struct changed: WarmStructProbe$" 1
    has "…and the reason logged" "$ROOT/.warm/restart.log" "struct changed: WarmStructProbe$" 1
    has "…the snippet's own output intact" "$T/so" "^ok$" 1
    p1=$(pid)
    sendok; [ "$(pid)" = "$p1" ]; check "structs: the next send restarts nothing" 0 $?
    printf '# a comment\nstruct WarmStructProbe\n    a::Int      # the first\n\n    b::Int\nend\n' > "$probe"
    sendok; [ "$(pid)" = "$p1" ]; check "structs: a comment, a blank line, spacing — KEPT" 0 $?
    printf 'struct WarmStructProbe\n    a::Int\n    b::Float64\nend\n' > "$probe"
    sendok; [ "$(pid)" != "$p1" ]; check "structs: a field's TYPE changed — RESTARTED" 0 $?
    p2=$(pid)
    printf 'mutable struct WarmStructProbe\n    a::Int\n    b::Float64\nend\n' > "$probe"
    sendok; [ "$(pid)" != "$p2" ]; check "structs: made mutable — RESTARTED" 0 $?
    p3=$(pid)
    printf 'mutable struct WarmStructProbe\n    a::Int\n    b::Float64\nend\nstruct WarmStructProbe2 x::Int end\n' > "$probe"
    sendok; [ "$(pid)" = "$p3" ]; check "structs: a second, new struct beside it — KEPT" 0 $?
    rm -f "$probe"
    sendok; check "structs: the structs REMOVED — the send passes" 0 $?
    [ "$(pid)" != "$p3" ]; check "…on a RESTARTED daemon" 0 $?
    has "…naming both" "$T/se" "struct changed: WarmStructProbe,WarmStructProbe2$" 1
    [ "$(grep -c 'struct changed' "$ROOT/.warm/restart.log")" = 4 ]; check "…four restarts logged in all" 0 $?
    "$W" file test/test_package.jl reference > /dev/null 2>&1; check "…and the lane still runs a test file" 0 $?
    # the snapshot is taken WHEN THE DAEMON STARTS, not at its first snippet: a struct changed
    # between the two is a change
    printf 'struct WarmStructProbe\n    a::Int\nend\n' > "$probe"
    "$W" stop > /dev/null 2>&1
    "$W" start > /dev/null 2>&1; check "structs: a fresh start with the probe in the tree" 0 $?
    p4=$(pid)
    printf 'struct WarmStructProbe\n    a::Int\n    c::Int\nend\n' > "$probe"
    sendok; [ "$(pid)" != "$p4" ]; check "…changed before the FIRST snippet — RESTARTED" 0 $?
    rm -f "$probe"
    sendok; check "…and removed again" 0 $?
    # (2026-10-17) a top-level CONST is in the snapshot too: Revise does not re-evaluate a changed one (a
    # daemon missed new entries of the `PL_extension` table, and `@<` was no built-in to it)
    cprobe="$ROOT/src/_const_probe_$$.jl"
    pc0=$(pid)
    printf 'const WARM_CONST_PROBE = (\n    1,\n    2\n)\n' > "$cprobe"
    sendok; [ "$(pid)" = "$pc0" ]; check "consts: a NEW const — KEPT" 0 $?
    printf 'const WARM_CONST_PROBE = (\n    1,\n    2,\n    3\n)\n' > "$cprobe"
    sendok; [ "$(pid)" != "$pc0" ]; check "consts: its VALUE changed (an entry added) — RESTARTED" 0 $?
    has "…naming it" "$T/se" "struct changed: const:WARM_CONST_PROBE$" 1
    pc1=$(pid)
    printf '# a table\nconst WARM_CONST_PROBE = (\n    1,    # one\n    2,\n\n    3\n)\n' > "$cprobe"
    sendok; [ "$(pid)" = "$pc1" ]; check "consts: a comment, a blank line, spacing — KEPT" 0 $?
    rm -f "$cprobe"
    sendok; [ "$(pid)" != "$pc1" ]; check "consts: REMOVED — RESTARTED" 0 $?
}
_fast_cases() {
    local ti="$ROOT/src/term_interface.jl" man="$ROOT/test/static_analysis_manifest.jl" rc s
    [ -f "$T/term_interface.jl.bak" ] || cp "$ti" "$T/term_interface.jl.bak"
    [ -f "$T/manifest.bak" ] || cp "$man" "$T/manifest.bak"
    # plant_exempt FUNC TUPLE… — the planted probe's manifest exemption, first in DISPATCH_EXEMPT
    # (Blue-stable there: one line, a trailing comma), so the manifest's coverage — in the fast
    # check since 1dada85, BEFORE the pre-check — passes and the planted defect reaches the stage
    # each case tests (measured 2026-10-14: without it both cases failed at the manifest instead)
    plant_exempt() {
        local f="$1" t n
        shift
        for t in "$@"; do
            n=$(grep -c '^const DISPATCH_EXEMPT = ($' "$man")
            [ "$n" = 1 ] || { echo "  FAIL plant_exempt: the DISPATCH_EXEMPT anchor is there $n times"; fail=$((fail + 1)); return; }
            awk -v l="    ((LK.$f, $t) => \"planted (test_warm)\")," '{ print } /^const DISPATCH_EXEMPT = \($/ { print l }' \
                "$man" > "$man.tmp" && mv "$man.tmp" "$man"
        done
    }

    # THE FAST STATIC PRE-CHECK (user, 2026-10-12): a formatter violation, a JET error and an Aqua
# ambiguity each STOP the preflight within seconds, before the static-analysis stage starts. One
# planted defect per stage (the control; no mutation run).
    fast_case() {   # fast_case NAME EXPECT_PATTERN — the preflight just ran into $T/pf
    check "$1: the preflight FAILS" 1 "$2"
    has "…at the pre-check, naming it" "$T/pf" "$3" 1
    has "…before the static-analysis stage" "$T/pf" "preflight: the static-analysis gate" 0
}
fmt_probe="$ROOT/test/core_lang/test_preflight_probe_fmt_$$.jl"
printf 'x   =   [1,2,\n   3]\nfunction f( a,b )\n a+b end\n' > "$fmt_probe"
s=$(date +%s)
LOGICKERNEL_PREFLIGHT_POOL=0 "$W" preflight > "$T/pf" 2>&1; rc=$?
rm -f "$fmt_probe"
fast_case "fast pre-check, formatter" "$rc" "NOT Blue-formatted"
[ $(( $(date +%s) - s )) -lt 120 ]; check "…in under two minutes" 0 $?
jet="_preflight_probe_jet_$$"
printf '\n%s(x::Int) = %s_undefined(x)\n' "$jet" "$jet" >> "$ti"
plant_exempt "$jet" "Tuple{Int}"
s=$(date +%s)
LOGICKERNEL_PREFLIGHT_POOL=0 "$W" preflight > "$T/pf" 2>&1; rc=$?
cp "$T/term_interface.jl.bak" "$ti"
cp "$T/manifest.bak" "$man"
fast_case "fast pre-check, JET" "$rc" "FAIL (fast static pre-check)"
has "…the JET report names the planted function" "$ROOT/.warm/preflight_static_fast.log" "$jet" 1
# (2026-10-18, tooling 2) the BRANCH-GATE runs the same pre-check as its step 0, in the warm daemon: the same
# planted JET defect stops it there, before any test file (the CI check off: this case is about step 0).
# A branch-gate on main or a detached HEAD refuses itself (exit 2) — and CI checks a push to main out ON
# main (2026-10-18: 0c4d9fa red on its main push, green on its gate push) — so off a branch it runs on a
# scratch branch at HEAD, and the checkout goes back to where it was
bg_head=$(git -C "$ROOT" symbolic-ref --quiet --short HEAD 2> /dev/null)
bg_sha=$(git -C "$ROOT" rev-parse HEAD)
bg_scratch=""
case "$bg_head" in
    "" | main | master)
        bg_scratch="test-warm-bg-$$"
        git -C "$ROOT" switch -q -c "$bg_scratch"
        ;;
esac
printf '\n%s(x::Int) = %s_undefined(x)\n' "$jet" "$jet" >> "$ti"
plant_exempt "$jet" "Tuple{Int}"
# …and the guard-first files off too: a red test_lint_globals stopped the gate before step 0 (CI job 160067437772,
# 2026-12-25). Their own stage is judged by test/test_gate_split.jl, on the seam used here
LOGICKERNEL_GUARD_FIRST_FILES="" LOGICKERNEL_CI_CHECK=off "$W" branch-gate > "$T/bgf" 2>&1; rc=$?
cp "$T/term_interface.jl.bak" "$ti"
cp "$T/manifest.bak" "$man"
if [ -n "$bg_scratch" ]; then
    if [ -n "$bg_head" ]; then git -C "$ROOT" switch -q "$bg_head"; else git -C "$ROOT" switch -q --detach "$bg_sha"; fi
    git -C "$ROOT" branch -q -D "$bg_scratch"
fi
# ALWAYS a case, so the suite has the same number of them on every ref (the sharded gather compares the
# total — tools/test_warm_shards.tsv; MEASURED 2026-10-21: this check ran only on main or a detached HEAD, a
# push to main passed 212 cases against 211 on a gate branch)
[ "$(git -C "$ROOT" symbolic-ref --quiet --short HEAD 2> /dev/null)" = "$bg_head" ] &&
    [ "$(git -C "$ROOT" rev-parse HEAD)" = "$bg_sha" ]
check "…the checkout is where it was (back from a scratch branch off main or a detached HEAD, or never left)" 0 $?
check "branch-gate step 0, JET: the gate FAILS" 1 "$rc"
grep -q "branch-gate: FAIL (fast static pre-check)" "$T/bgf" ||
    { echo "       the branch-gate stopped elsewhere; it said:"; tail -40 "$T/bgf" | cut -c1-300 | sed 's/^/       | /'; }
has "…at the fast pre-check" "$T/bgf" "branch-gate: FAIL (fast static pre-check)" 1
has "…before any test file" "$T/bgf" "^branch-gate: test/" 0
has "…the JET report names the planted function" "$ROOT/.warm/branch_gate_static_fast.log" "$jet" 1
amb="_preflight_probe_amb_$$"
printf '\n%s(::Int, ::Any) = 1\n%s(::Any, ::Int) = 2\n' "$amb" "$amb" >> "$ti"
plant_exempt "$amb" "Tuple{Int, Any}" "Tuple{Any, Int}"
s=$(date +%s)
# (a daemon over 2 GB is restarted first: this is its third static run, and the package Aqua compiles in a process of its
# own counts in the daemon's 8 GB too. CI job 160182768761, 2026-12-25: the pre-check failed here with no word of Aqua's in
# its log; the memory was the cause in the steady-state runs below, so most likely here too. A failure prints the log's end)
LOGICKERNEL_WARM_RSS_MAX_GB=2 LOGICKERNEL_PREFLIGHT_POOL=0 "$W" preflight > "$T/pf" 2>&1; rc=$?
cp "$T/pf" "$T/pf_amb"
cp "$T/term_interface.jl.bak" "$ti"
cp "$T/manifest.bak" "$man"
fast_case "fast pre-check, Aqua" "$rc" "FAIL (fast static pre-check)"
grep -q "ambig" "$ROOT/.warm/preflight_static_fast.log" ||
    { echo "       the pre-check failed elsewhere; its log ends:"; tail -60 "$ROOT/.warm/preflight_static_fast.log" | cut -c1-300 | sed 's/^/       | /'; }
has "…the failure is Aqua's ambiguity test" "$ROOT/.warm/preflight_static_fast.log" "ambig" 1
cmp -s "$T/term_interface.jl.bak" "$ti"; check "src/term_interface.jl is restored after the pre-check cases" 0 $?
cmp -s "$T/manifest.bak" "$man"; check "…and the manifest" 0 $?
    # THE DECLARATIONS CHECK (audit D-0206 item 4a, 2026-10-29): `check` — and with it the preflight and the
    # branch-gate — runs tools/term_scopes_check.jl, as Pkg.test reads every term-generic test file's
    # `# TERM TYPES PER CHUNK:` line. BLOB's test_blob.jl declared ALL and named no src/ file: it passed the
    # branch-gate and failed CI (A-0140). A planted file of that kind FAILS `check`, naming the file and the
    # rule; without it the declarations check passes. (The tools' own cases, with no daemon: test/test_gate_split.jl.)
    ts_probe="$ROOT/test/core_lang/test_preflight_probe_scope_$$.jl"
    printf '# ORIGINAL: planted by tools/test_warm.sh — a declaration naming no src/ file\n# TERM TYPES PER CHUNK: ALL — names no source file\ninclude(joinpath(@__DIR__, "..", "term_under_test.jl"))\n' > "$ts_probe"
    "$W" check > "$T/ts_check" 2>&1; rc=$?
    rm -f "$ts_probe"
    check "check: a test file whose ALL declaration names no src/ file FAILS" 1 "$rc"
    has "…naming the file and the rule" "$T/ts_check" "test_preflight_probe_scope_$$.jl: an ALL declaration names the source files" 1
    "$W" term-scopes > "$T/ts_check2" 2>&1; check "…and without it the declarations check passes" 0 $?
    # THE INERT GUARD WITHOUT SWIPL (audit D-0214 1; SSU2 ca51c2a failed it in CI): a changed test file whose
    # testset asserts only when swipl is there is green in a warm run and INERT in Pkg.test. A planted one FAILS
    # `check`, naming the guard; the meta test files pass on the clean tree.
    ip_probe="$ROOT/test/core_lang/test_preflight_probe_inert_$$.jl"
    printf '# ORIGINAL: planted by tools/test_warm.sh — a testset that asserts only with swipl\nusing Test\n@testset "inert without swipl" begin\n    if get(ENV, "LOGICKERNEL_NO_SWIPL", "") != "1"\n        @test true\n    end\nend\n' > "$ip_probe"
    "$W" check > "$T/ip_check" 2>&1; rc=$?
    rm -f "$ip_probe"
    check "check: a changed test file that asserts nothing without swipl FAILS" 1 "$rc"
    has "…the inert-testset guard named, in the Pkg.test-way run" "$T/ip_check" "INERT TESTSETS" 1
    # …and a test that assumes a TERMINAL (S1's test_open_close_swipl.jl: `Suser_output(ld)` was no IOSTREAM under
    # Pkg.test's stdio) fails the same step: the file runs in a fresh julia with stdin /dev/null and stdout and
    # stderr in files (tools/pkgtest_way.sh, audit D-0222), where no stream is a terminal
    tty_probe="$ROOT/test/core_lang/test_preflight_probe_tty_$$.jl"
    printf '# ORIGINAL: planted by tools/test_warm.sh — a test that assumes a terminal\nusing Test\n@testset "needs a tty" begin\n    @test Base.stdout isa Base.TTY\nend\n' > "$tty_probe"
    "$W" check > "$T/tty_check" 2>&1; rc=$?
    rm -f "$tty_probe"
    check "check: a changed test file that assumes a terminal FAILS" 1 "$rc"
    has "…in the Pkg.test-way run, naming the file" "$T/tty_check" "Pkg.test-way run FAILED — test/core_lang/test_preflight_probe_tty_$$.jl" 1
    "$W" meta-check > "$T/mt_check" 2>&1; check "the meta test files pass on the clean tree" 0 $?
    # the steady state: a clean tree, the daemon warm (the first run after an edit pays a Revise and a
    # JET recompile — minutes; measured 137 s, then 9 s). A gate starts by restarting a daemon that has grown past
    # LOGICKERNEL_WARM_RSS_MAX_GB (tools/warm.sh `_rss_gate`), a `file` run does not: so it is done here, printed
    _fast_rss_kb="$(awk '/^VmRSS:/ {print $2}' "/proc/$(cat "$ROOT/.warm/ready" 2> /dev/null)/status" 2> /dev/null)"
    echo "       the daemon's resident set before the steady-state runs: ${_fast_rss_kb:-unknown} kB"
    # (2 GB, not a gate's 5: the package Aqua compiles counts in the daemon's 8 GB too. CI job 160329744706, 2026-12-25: a daemon of
    # 4.96 GB was kept and the OOM killer ended it here; at 5.25 and 5.31 GB, the two runs before, it was restarted and passed)
    if [ "${_fast_rss_kb:-0}" -gt $(( 2 * 1048576 )) ]; then
        echo "       over 2 GB: restarted"
        "$W" restart > /dev/null 2>&1 || echo "       the daemon did not restart"
    fi
    "$W" file test/static_analysis_fast.jl > "$T/fast_clean" 2>&1; rc=$?; check "the pre-check passes on the restored tree" 0 $rc
    [ "$rc" -eq 0 ] || { echo "       the pre-check said:"; grep -vE '^\s*(\[[0-9]+\]|@) |^Stacktrace' "$T/fast_clean" | tail -40 | cut -c1-300 | sed 's/^/       | /'; }
    # a daemon that DIED says why in its unit's journal (the OOM killer) or at the end of its own log
    grep -q "the daemon DIED" "$T/fast_clean" && {
        journalctl --user --since "-2h" --no-pager 2> /dev/null | grep -E 'logickernel-warm.*(killed|oom|exited|memory peak|Failed)' | tail -8 | cut -c1-300 | sed 's/^/       | /'
        tail -20 "$ROOT/.warm/session.log" 2> /dev/null | cut -c1-300 | sed 's/^/       | /'
    }
    s=$(date +%s); "$W" file test/static_analysis_fast.jl > /dev/null 2>&1; rc=$?
    [ "$rc" -eq 0 ] && [ $(( $(date +%s) - s )) -lt 60 ]; check "…and a second run takes under a minute (warm: seconds)" 0 $?

}
# THE TASK CEILING (user, 2026-10-14): warm.sh and run_tests.sh re-run themselves in a scope with
# TasksMax, so their own forks are bounded — the 1558-process fork chain (the backtick cases) ran
# outside every unit. Read the
# ceiling of the cgroup a command run BY warm.sh is in. Only where user systemd exists (not in CI).
# THE BRANCH-GATE'S FILES (user, 2026-10-14): a changed HELPER (a test/ `.jl` not named `test_*`)
# brings in every test file that includes it, directly or through other helpers — its dependents had
# been skipped twice (L1a-1; L1b 1b's dropped PutVarMap, which 13 of them passed without). Each
# case plants a change in a tracked helper and restores it; the baselines are asserted on the
# helper unchanged. No daemon: the selection alone (`branch-gate-files`).
_bgfiles_cases() {
    local rc_f="$ROOT/test/core_lang/rules_common.jl" man_f="$ROOT/test/static_analysis_manifest.jl"
    if git -C "$ROOT" diff --quiet HEAD -- "$rc_f" "$man_f"; then
        "$W" branch-gate-files > "$T/bg0" 2>&1; check "bgfiles: the list is produced" 0 $?
        has "…the tree-wide gates in it" "$T/bg0" '^test/test_type_discipline.jl$' 1
        has "bgfiles: baseline — an unchanged helper's dependent is NOT listed" "$T/bg0" \
            '^test/core_lang/test_rules_swipl.jl$' 0
    else
        check "bgfiles: the planted helpers must be unchanged in this tree" 0 1
    fi
    cp "$rc_f" "$T/rules_common.jl.bak"
    echo "# bgfiles probe" >> "$rc_f"
    "$W" branch-gate-files > "$T/bg1" 2>&1; check "bgfiles: listed with a changed helper" 0 $?
    cp "$T/rules_common.jl.bak" "$rc_f"
    has "bgfiles: a changed helper brings in its UNCHANGED dependent" "$T/bg1" \
        '^test/core_lang/test_rules_swipl.jl$' 1
    has "…every one (test_softcut.jl)" "$T/bg1" '^test/core_lang/test_softcut.jl$' 1
    has "…but not the helper itself (it is no test file)" "$T/bg1" 'rules_common' 0
    has "…nor a file that does not include it" "$T/bg1" '^test/core_lang/test_unify.jl$' 0
    cp "$man_f" "$T/manifest.bak"
    echo "# bgfiles probe" >> "$man_f"
    LOGICKERNEL_BRANCH_GATE_CI_ONLY=none "$W" branch-gate-files > "$T/bg2" 2>&1
    "$W" branch-gate-files > "$T/bg3" 2>&1
    cp "$T/manifest.bak" "$man_f"; rm -f "$T/manifest.bak"
    has "bgfiles: TRANSITIVE — manifest → static_analysis_body.jl → test_static_analysis.jl" \
        "$T/bg2" '^test/test_static_analysis.jl$' 1
    has "…which the gate leaves to CI (JET, Aqua, AllocCheck)" "$T/bg3" '^test/test_static_analysis.jl$' 0
    # THE TOOLING JOB'S TRIGGER (audit D-0214 1): CI runs its tooling suites when tools/, .github/ or
    # test_port_check.jl / test_gate_split.jl changed; a change under tools/ brings in the two tests of the
    # tooling, which no src/ map selects (a tools/ edit that broke them was CI-only)
    local tk="$ROOT/tools/coverage_zero_known.txt"
    if git -C "$ROOT" diff --quiet HEAD -- tools .github; then
        has "bgfiles: baseline — with tools/ and .github/ unchanged the tooling tests are NOT listed" "$T/bg0" \
            '^test/test_gate_split.jl$' 0
    else
        check "bgfiles: tools/ and .github/ must be unchanged in this tree" 0 1
    fi
    cp "$tk" "$T/coverage_zero_known.bak"
    echo "# bgfiles probe" >> "$tk"
    "$W" branch-gate-files > "$T/bg4" 2>&1
    cp "$T/coverage_zero_known.bak" "$tk"
    has "bgfiles: a change under tools/ lists test_gate_split.jl" "$T/bg4" '^test/test_gate_split.jl$' 1
    has "…and test_port_check.jl" "$T/bg4" '^test/test_port_check.jl$' 1
}

# THE BRANCH-GATE'S TIME BUDGET (user, 2026-10-14 night): the selection is estimated from each
# file's last recorded time; within the budget it runs in full, over it the gate keeps the tree-wide
# gates and the directly changed test files and logs how many it left to CI. A planted helper
# change makes the selection large (as `_bgfiles_cases`); the times are planted (LOGICKERNEL_FILE_TIMES).
_bgbudget_cases() {
    local rc_f="$ROOT/test/core_lang/rules_common.jl" full nfull ndirect
    # the selection against HEAD, so the planted line is the ONLY change: against merge-base(origin/main) a branch
    # that itself edits test_rules_swipl.jl keeps it as a DIRECT change, and "an unchanged dependent trimmed" cannot
    # hold — the case would then test the branch, not the trimming
    local -x LOGICKERNEL_GATE_BASE=HEAD
    cp "$rc_f" "$T/rules_common.jl.bak"
    echo "# bgbudget probe" >> "$rc_f"
    : > "$T/times"
    "$W" branch-gate-files > "$T/bb_all" 2>&1
    nfull=$(grep -c . "$T/bb_all")
    LOGICKERNEL_FILE_TIMES="$T/times" LOGICKERNEL_BRANCH_GATE_DEFAULT_S=1 LOGICKERNEL_BRANCH_GATE_BUDGET_S=100000 \
        "$W" branch-gate-plan > "$T/bb_in" 2> "$T/bb_in_err"
    check "bgbudget: under budget, the plan is produced" 0 $?
    cmp -s "$T/bb_all" "$T/bb_in"; check "bgbudget: …and runs the whole selection ($nfull files)" 0 $?
    has "…saying it is within the budget" "$T/bb_in_err" "within the 100000s budget: all of them" 1
    LOGICKERNEL_FILE_TIMES="$T/times" LOGICKERNEL_BRANCH_GATE_DEFAULT_S=60 LOGICKERNEL_BRANCH_GATE_BUDGET_S=10 \
        "$W" branch-gate-plan > "$T/bb_over" 2> "$T/bb_over_err"
    check "bgbudget: over budget, the plan is produced" 0 $?
    has "bgbudget: …the tree-wide gates kept" "$T/bb_over" '^test/test_type_discipline.jl$' 1
    has "…a helper's unchanged dependent trimmed" "$T/bb_over" '^test/core_lang/test_rules_swipl.jl$' 0
    ndirect=$(grep -c . "$T/bb_over")
    has "…and the count left to CI logged ($((nfull - ndirect)))" "$T/bb_over_err" \
        "over budget: $((nfull - ndirect)) files left to CI" 1
    has "…naming each" "$T/bb_over_err" "left to CI: test/core_lang/test_rules_swipl.jl" 1
    # the estimate reads the RECORDED time: one planted record makes an otherwise small plan exceed it
    printf 'test/core_lang/test_rules_swipl.jl\t5000\n' > "$T/times"
    LOGICKERNEL_FILE_TIMES="$T/times" LOGICKERNEL_BRANCH_GATE_DEFAULT_S=1 LOGICKERNEL_BRANCH_GATE_BUDGET_S=1000 \
        "$W" branch-gate-plan > "$T/bb_rec" 2> "$T/bb_rec_err"
    has "bgbudget: a recorded 5000 s puts the plan over a 1000 s budget" "$T/bb_rec_err" "over budget" 1
    cp "$T/rules_common.jl.bak" "$rc_f"
}

# THE DAEMON GUARD (user, 2026-10-14, after the machine stalled with four daemons up, three idle for
# hours in other worktrees): `start` REFUSES while another checkout's daemon runs and names it; a
# daemon EXITS after LOGICKERNEL_WARM_IDLE_S with no request; every daemon and capped run sits in ONE
# slice, lk-warm.slice (6G, no swap; D-0287), where the kernel kills past the budget and the rest survives.
# Another checkout's daemon is a DECOY: a unit by the daemons' name, run in $T.
_guard_cases() {
    systemctl --user show-environment > /dev/null 2>&1 || { echo "  (guard: no user systemd here — skipped)"; return 0; }
    local unit decoy="logickernel-warm-decoy$$" dpid cg
    unit="logickernel-warm-$(printf '%s' "$ROOT" | md5sum | cut -c1-8)"
    echo 'println("ok")' > "$T/ok.jl"
    # LOCAL ONLY (user, 2026-10-14): on a GitHub runner the budget is OFF — no slice, and a 1 GB
    # budget that would cut the workers to 1 does not bound them; switched on, it does
    local lib=". \"$ROOT/tools/lib_evidence.sh\""
    [ -z "$(env -u LOGICKERNEL_SHARED_BUDGET GITHUB_ACTIONS=true bash -c "$lib; _lk_slice")" ]
    check "budget: OFF on a GitHub runner — no slice" 0 $?
    env -u LOGICKERNEL_SHARED_BUDGET GITHUB_ACTIONS=true LOGICKERNEL_SLICE_MEM_MAX=1G \
        bash -c "$lib; _shard_count" > "$T/sc1" 2>&1
    has "budget: …and the worker count is not bounded by it" "$T/sc1" "budget off" 1
    LOGICKERNEL_SHARED_BUDGET=1 GITHUB_ACTIONS=true LOGICKERNEL_SLICE_MEM_MAX=1G \
        bash -c "$lib; _shard_count" > "$T/sc2" 2>&1
    has "budget: LOGICKERNEL_SHARED_BUDGET=1 turns it on there — the count bounded by the budget" \
        "$T/sc2" "budget -\?[0-9]* (shared budget headroom" 1
    tail -1 "$T/sc2" > "$T/sc2n"
    has "…to 1 worker" "$T/sc2n" "^1$" 1
    export LOGICKERNEL_SHARED_BUDGET=1                   # the rest exercises it, on a runner too
    "$W" stop > /dev/null 2>&1
    # THE DECOY'S LIFETIME is a TEST BUDGET, not a design value: the cases after it run for as long as the slowest CI runner takes
    # (a preflight with a daemon restart is minutes), and a decoy that has EXPIRED makes a later `start` SUCCEED (exit 0, want 6)
    # and leaves a real daemon of this checkout running, which then makes every following `start` exit 0 as well (CI run
    # 43615006431: the stale-marker case and the mutant-worktree case, 2 failures from ONE expired decoy). 3600 s, and the
    # late cases first assert that their decoy is still alive, so an expiry is a NAMED failure of its own, not a cascade.
    systemd-run --user --unit="$decoy" --collect --quiet --working-directory="$T" sleep 3600
    dpid=$(systemctl --user show "$decoy" -p MainPID --value)
    "$W" start > "$T/g1" 2>&1; check "guard: start is REFUSED while another checkout's daemon runs (exit 6)" 6 $?
    has "…naming its pid" "$T/g1" "pid $dpid," 1
    has "…its worktree" "$T/g1" "worktree $T," 1
    has "…its age and rss" "$T/g1" "age [0-9:-]*, rss [0-9.]* GB" 1
    systemctl --user is-active --quiet "$decoy"; check "…the other daemon is NOT stopped" 0 $?
    ! systemctl --user is-active --quiet "$unit"; check "…and this one is not started" 0 $?
    # PARALLEL MUTANT WORKERS (D-0077 item 6): the opt-in LOGICKERNEL_WARM_SIBLING_MUTANTS=1 excuses only a
    # daemon that sits in a MUTANT worktree (its .warm/MUTANT_WORKTREE marker), never an ordinary checkout's
    LOGICKERNEL_WARM_SIBLING_MUTANTS=1 "$W" start > /dev/null 2>&1
    check "guard: the sibling opt-in does not excuse an ordinary checkout's daemon (exit 6)" 6 $?
    # A SECOND DAEMON (audit D-0114): LOGICKERNEL_WARM_SECOND=1 lets this checkout's daemon start beside
    # ONE other, only with LOGICKERNEL_WARM_SECOND_MIN_GB available, in a slice of its own (lk-warm2.slice)
    LOGICKERNEL_WARM_SECOND=1 LOGICKERNEL_WARM_SECOND_MIN_GB=100000 "$W" start > "$T/g2" 2>&1
    check "second: refused without the memory it needs (exit 6)" 6 $?
    has "…saying how much it needs" "$T/g2" "needs 100000 GB available" 1
    systemd-run --user --unit="${decoy}two" --collect --quiet --working-directory="$T" sleep 3600
    LOGICKERNEL_WARM_SECOND=1 LOGICKERNEL_WARM_SECOND_MIN_GB=0 "$W" start > "$T/g3" 2>&1
    check "second: refused beside TWO other daemons, never a third (exit 6)" 6 $?
    systemctl --user stop "${decoy}two" > /dev/null 2>&1
    LOGICKERNEL_WARM_SECOND=1 LOGICKERNEL_WARM_SECOND_MIN_GB=0 "$W" start > "$T/g4" 2>&1
    check "second: starts beside ONE other daemon with the memory there" 0 $?
    has "…saying so, naming the other" "$T/g4" "SECOND daemon (D-0114)" 1
    [ "$(systemctl --user show "$unit" -p Slice --value)" = lk-warm2.slice ]
    check "second: …in its own slice, lk-warm2.slice, so pressure kills it before the first lane" 0 $?
    # A RESTART KEEPS IT A SECOND DAEMON (A-0079 item 5, D-0130 item 2): the rss gate's automatic restart (planted
    # size, as _rss_cases) and an explicit `restart`, both WITHOUT LOGICKERNEL_WARM_SECOND, beside the decoy — once
    # refused, the second lane died at its first changed struct
    pid2=$(cat "$ROOT/.warm/ready")
    LOGICKERNEL_WARM_RSS_LOG="$T/rss2.log" LOGICKERNEL_WARM_RSS_FAKE_KB=7864320 LOGICKERNEL_PREFLIGHT_FAULT=format-empty \
        LOGICKERNEL_PREFLIGHT_POOL=0 "$W" preflight > "$T/pf2" 2>&1
    [ -f "$ROOT/.warm/ready" ] && [ "$(cat "$ROOT/.warm/ready")" != "$pid2" ]
    check "second: an automatic restart (the rss gate) restarts it, a new pid, beside the other daemon" 0 $?
    has "…and is not refused" "$T/pf2" "REFUSED" 0
    [ "$(systemctl --user show "$unit" -p Slice --value)" = lk-warm2.slice ]
    check "second: …still in lk-warm2.slice" 0 $?
    "$W" restart > "$T/g5" 2>&1; check "second: an explicit restart without the opt-in is not refused (exit 0)" 0 $?
    [ "$(systemctl --user show "$unit" -p Slice --value)" = lk-warm2.slice ]
    check "second: …and the daemon is still in lk-warm2.slice" 0 $?
    # THE STRUCT GATE'S RESTART KEEPS IT TOO (audit D-0157 item 5, reopened on another lane after the fix of
    # A-0079): a struct changed under the running second daemon, the NEXT send restarts it by itself, with no
    # LOGICKERNEL_WARM_SECOND in the caller's environment — a new pid, the reason printed, still in
    # lk-warm2.slice, the marker kept, the other daemon untouched. (A probe file under src/ as _struct_cases.)
    sprobe="$ROOT/src/_struct_probe_second_$$.jl"
    spid() { cat "$ROOT/.warm/ready"; }
    ssend() { env -u LOGICKERNEL_WARM_SECOND "$W" send "$T/ok.jl" > "$T/sso" 2> "$T/sse"; }
    sp0=$(spid)
    printf 'struct WarmStructProbeSecond\n    a::Int\nend\n' > "$sprobe"
    ssend; check "second: a NEW struct beside the other daemon — the send passes" 0 $?
    [ "$(spid)" = "$sp0" ]; check "second: …and the second daemon is KEPT" 0 $?
    printf 'struct WarmStructProbeSecond\n    a::Int\n    b::Int\nend\n' > "$sprobe"
    ssend; check "second: a struct changed — the send passes (the struct gate's restart, exit 0)" 0 $?
    [ -f "$ROOT/.warm/ready" ] && [ "$(spid)" != "$sp0" ]
    check "second: …on a RESTARTED daemon, a new pid, beside the other daemon" 0 $?
    has "second: …with its reason" "$T/sse" "restarting the daemon — struct changed: WarmStructProbeSecond$" 1
    has "second: …and not refused" "$T/sse" "REFUSED" 0
    has "second: …the snippet's own output intact" "$T/sso" "^ok$" 1
    [ -f "$ROOT/.warm/second" ]; check "second: …the marker survived the struct gate's restart" 0 $?
    [ "$(systemctl --user show "$unit" -p Slice --value)" = lk-warm2.slice ]
    check "second: …and the daemon is still in lk-warm2.slice" 0 $?
    systemctl --user is-active --quiet "$decoy"; check "second: …the other daemon is NOT stopped" 0 $?
    # THE MANIFEST CHECK'S LEFTOVER RESTART (`_checks_fresh`) goes through `_restart` as well. The construction is
    # _stale_cases (b)'s: a method loaded FROM SOURCE under a name no syntax tree shows, so the preflight finds a
    # leftover, restarts the daemon once, and then FAILS fast on the rerun (a REAL failure) — a passing rerun would
    # go on to the fast static pre-check (~10 min cold), longer than the decoy lives. No structs here: the probe
    # file of the case above is removed first (a src/ file the manifest has no entry for).
    rm -f "$sprobe"
    ti="$ROOT/src/term_interface.jl"
    cp "$ti" "$T/term_interface.jl.bak"
    printf '\n@eval $(Symbol("_preflight_probe_second_", %s))(x::Int) = x + 1\n' "$$" >> "$ti"
    sp1=$(spid)
    env -u LOGICKERNEL_WARM_SECOND LOGICKERNEL_PREFLIGHT_POOL=0 "$W" preflight > "$T/pf3" 2>&1
    check "second: a leftover on the second daemon — the preflight fails after the restart (exit 1)" 1 $?
    cp "$T/term_interface.jl.bak" "$ti"
    has "second: the manifest check's leftover restart runs" "$T/pf3" "DAEMON LEFTOVERS .*restarting the warm lane once" 1
    [ -f "$ROOT/.warm/ready" ] && [ "$(spid)" != "$sp1" ]
    check "second: …on a RESTARTED daemon, a new pid" 0 $?
    has "second: …and not refused" "$T/pf3" "REFUSED" 0
    [ -f "$ROOT/.warm/second" ]; check "second: …the marker survived the leftover restart" 0 $?
    [ "$(systemctl --user show "$unit" -p Slice --value)" = lk-warm2.slice ]
    check "second: …and the daemon is still in lk-warm2.slice" 0 $?
    "$W" stop > /dev/null 2>&1
    [ ! -e "$ROOT/.warm/second" ]; check "second: a deliberate stop forgets it" 0 $?
    systemctl --user is-active --quiet "$decoy"
    check "second: …the other daemon (the decoy) is still ALIVE for the stale-marker case (its lifetime outlasts the cases before)" 0 $?
    : > "$ROOT/.warm/second"                              # a STALE marker (a crashed second daemon's)…
    "$W" start > "$T/g6" 2>&1; check "second: …does not excuse a plain start beside another daemon (exit 6)" 6 $?
    rm -f "$ROOT/.warm/second"
    systemctl --user stop "$decoy" > /dev/null 2>&1
    mkdir -p "$T/sibling/.warm"; echo "$ROOT" > "$T/sibling/.warm/MUTANT_WORKTREE"
    systemd-run --user --unit="${decoy}sib" --collect --quiet --working-directory="$T/sibling" sleep 3600
    systemctl --user is-active --quiet "${decoy}sib"
    check "guard: …the mutant worktree's decoy is alive before the start that must refuse" 0 $?
    env -u LOGICKERNEL_WARM_SIBLING_MUTANTS "$W" start > /dev/null 2>&1
    check "guard: a mutant worktree's daemon refuses a start WITHOUT the opt-in (exit 6)" 6 $?
    LOGICKERNEL_WARM_SIBLING_MUTANTS=1 "$W" start > /dev/null 2>&1
    check "guard: …and does not refuse a parallel mutant worker WITH it" 0 $?
    "$W" stop > /dev/null 2>&1
    systemctl --user stop "${decoy}sib" > /dev/null 2>&1
    systemctl --user stop "$decoy" > /dev/null 2>&1
    "$W" start > /dev/null 2>&1; check "guard: once it is stopped, start succeeds" 0 $?
    "$W" start > /dev/null 2>&1; check "guard: …and THIS checkout's running daemon is not refused" 0 $?
    # the shared budget: the daemon in the slice, the slice's limits effective in its cgroup
    [ "$(systemctl --user show "$unit" -p Slice --value)" = lk-warm.slice ]
    check "budget: the daemon runs in lk-warm.slice" 0 $?
    cg=$(systemctl --user show lk-warm.slice -p ControlGroup --value)
    [ -n "$cg" ] && [ "$(cat "/sys/fs/cgroup$cg/memory.max")" = 6442450944 ]
    check "budget: …whose memory.max is 6G" 0 $?
    [ -n "$cg" ] && [ "$(cat "/sys/fs/cgroup$cg/memory.swap.max")" = 0 ]
    check "budget: …with no swap" 0 $?
    # past a slice's budget the kernel kills INSIDE it, and the shell that started the job survives.
    # A small nested slice (lk-warm-probe.slice sits inside lk-warm.slice); the control: the same
    # job, outside it, completes.
    cat > "$T/hog.sh" <<'SH'
. "$1/tools/lib_evidence.sh"
s=$(_lk_slice) || exit 90
[ "$2" = in ] || s=""
# shellcheck disable=SC2086
systemd-run --user --scope --quiet $s -p MemorySwapMax=0 python3 -I -c 'b = b"x" * (600 << 20); print(len(b))'
echo "rc=$?"
SH
    LOGICKERNEL_SLICE=lk-warm-probe.slice LOGICKERNEL_SLICE_MEM_MAX=200M bash "$T/hog.sh" "$ROOT" out > "$T/g3" 2>&1
    has "budget: the control — 600 MB outside the slice completes" "$T/g3" "rc=0" 1
    LOGICKERNEL_SLICE=lk-warm-probe.slice LOGICKERNEL_SLICE_MEM_MAX=200M bash "$T/hog.sh" "$ROOT" in > "$T/g3" 2>&1
    check "budget: the shell that started an over-budget job SURVIVES" 0 $?
    has "budget: …and the job, 600 MB in a 200 MB slice, is KILLED (137)" "$T/g3" "rc=137" 1
    rm -f "${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/lk-warm-probe.slice"
    systemctl --user daemon-reload
    # the idle exit: a daemon with a 3 s limit serves a request, then exits by itself
    "$W" stop > /dev/null 2>&1
    local log0                                          # session.log is appended: read only this run's
    log0=$(wc -l < "$ROOT/.warm/session.log" 2>/dev/null || echo 0)
    LOGICKERNEL_WARM_IDLE_S=3 "$W" start > /dev/null 2>&1; check "idle: a daemon starts with a 3 s idle limit" 0 $?
    "$W" send "$T/ok.jl" > /dev/null 2>&1; check "idle: …serves a request" 0 $?
    for _ in $(seq 1 60); do systemctl --user is-active --quiet "$unit" || break; sleep 1; done
    ! systemctl --user is-active --quiet "$unit"; check "idle: …then EXITS by itself" 0 $?
    tail -n +"$((log0 + 1))" "$ROOT/.warm/session.log" > "$T/g4"
    has "…saying why (in this run's log lines)" "$T/g4" "WARM LANE IDLE EXIT: no request for 3 s" 1
    [ ! -f "$ROOT/.warm/ready" ]; check "…and leaves no ready marker" 0 $?
    "$W" start > /dev/null 2>&1; check "idle: …and the lane starts again" 0 $?
    unset LOGICKERNEL_SHARED_BUDGET
}

# THE IDLE HOLD, no daemon (TOOLS a, audit D-0461 item 3a): tools/warm_idle.jl's `check` command judges what the
# daemon's idle loop asks — `exit` or `stay` — on a PLANTED queue file and planted times (idle limit 3600 s, last
# request at 0). The hold is off by default; on, a queued gate branch (a non-blank, non-comment line) keeps the
# daemon; an empty, comment-only or MISSING queue is the old idle exit; the ceiling ends a hold; `stop` is untouched.
_idlehold_cases() {
    local julia wi="$ROOT/tools/warm_idle.jl" q="$T/gate_queue.txt" got
    julia="$(command -v julia)" || { echo "  (idlehold: no julia on PATH — skipped)"; return 0; }
    # idle NOW HOLD QUEUE_FILE MAX_S — what warm_idle.jl says for a daemon whose last request was at 0
    idle() { "$julia" --startup-file=no "$wi" check "$1" 0 3600 "$2" "$3" "$4" 2> /dev/null; }
    printf 'gate/wr2b\n' > "$q"
    [ "$(idle 4000 0 "$q" 43200)" = exit ]; check "idlehold: hold OFF, a queued gate — the old idle exit" 0 $?
    [ "$(idle 3000 0 "$q" 43200)" = stay ]; check "idlehold: …and before the idle limit nothing exits" 0 $?
    [ "$(idle 4000 1 "$q" 43200)" = stay ]; check "idlehold: hold ON, a queued gate — the daemon STAYS" 0 $?
    [ "$(idle 3600 1 "$T/none.txt" 43200)" = stay ]; check "idlehold: …idleness EQUAL to the limit is not yet idle (as before)" 0 $?
    : > "$q"
    [ "$(idle 4000 1 "$q" 43200)" = exit ]; check "idlehold: hold ON, an EMPTY queue — falls back to the idle exit" 0 $?
    printf '# gate/old\n\n   \n' > "$q"
    [ "$(idle 4000 1 "$q" 43200)" = exit ]; check "idlehold: …a queue of comments and blank lines is empty" 0 $?
    [ "$(idle 4000 1 "$T/none.txt" 43200)" = exit ]; check "idlehold: a MISSING queue file is an empty queue" 0 $?
    mkdir -p "$T/qdir"
    [ "$(idle 4000 1 "$T/qdir" 43200)" = exit ]; check "idlehold: …and so is an unreadable one (a directory)" 0 $?
    printf '# landed\n\ngate/tb0   # TB0, queued\n' > "$q"
    [ "$(idle 4000 1 "$q" 43200)" = stay ]; check "idlehold: a gate line among comments, with a trailing note — STAYS" 0 $?
    [ "$(idle 50000 1 "$q" 43200)" = exit ]; check "idlehold: the CEILING (12 h past the last request) ends a hold on a stale queue" 0 $?
    [ "$(idle 43200 1 "$q" 43200)" = stay ]; check "idlehold: …exactly at the ceiling it still stays" 0 $?
    [ "$(idle 500000 1 "$q" 0)" = stay ]; check "idlehold: …a ceiling of 0 means none" 0 $?
    "$julia" --startup-file=no "$wi" check 1 > /dev/null 2>&1; check "idlehold: a malformed call is refused (exit 2)" 2 $?
    # warm.sh and the daemon are wired to it
    has "idlehold: warm.sh start passes the setting to the daemon" "$ROOT/tools/warm.sh" 'LOGICKERNEL_WARM_IDLE_HOLD_QUEUE="\${LOGICKERNEL_WARM_IDLE_HOLD_QUEUE:-0}"' 1
    has "…and the queue file" "$ROOT/tools/warm.sh" 'LOGICKERNEL_WARM_QUEUE_FILE="${LOGICKERNEL_WARM_QUEUE_FILE:-' 1
    has "…and the ceiling" "$ROOT/tools/warm.sh" 'LOGICKERNEL_WARM_IDLE_HOLD_MAX_S="${LOGICKERNEL_WARM_IDLE_HOLD_MAX_S:-43200}"' 1
    has "idlehold: the daemon's loop asks idle_exit_due" "$ROOT/tools/warm_session.jl" 'if idle_exit_due(' 1
    has "…and reads LOGICKERNEL_WARM_IDLE_HOLD_QUEUE" "$ROOT/tools/warm_session.jl" 'get(ENV, "LOGICKERNEL_WARM_IDLE_HOLD_QUEUE"' 1
    has "…default OFF in start" "$ROOT/tools/warm.sh" 'LOGICKERNEL_WARM_IDLE_HOLD_QUEUE:-0' 1
    # `stop` is the manual stop whatever the hold says: it stops the unit, it never reads the queue
    sed -n '/^_stop() {/,/^}/p' "$ROOT/tools/warm.sh" > "$T/stopfn"
    has "idlehold: stop() does not read the hold or the queue" "$T/stopfn" 'HOLD\|QUEUE' 0
    has "…and stops the unit" "$T/stopfn" 'systemctl --user stop "\$UNIT"' 1
    # `status` names the setting the daemon was started with: _idle_setting against a stub systemctl
    mkdir -p "$T/stubbin"
    printf '#!/bin/sh\necho "%s"\n' "\$STUB_ENV" > "$T/stubbin/systemctl"; chmod +x "$T/stubbin/systemctl"
    printf 'UNIT=u\n' > "$T/idleset.sh"; sed -n '/^_idle_setting() {/,/^}/p' "$ROOT/tools/warm.sh" >> "$T/idleset.sh"
    echo '_idle_setting' >> "$T/idleset.sh"
    PATH="$T/stubbin:$PATH" STUB_ENV="LOGICKERNEL_WARM_IDLE_S=3600 LOGICKERNEL_WARM_IDLE_HOLD_QUEUE=1 LOGICKERNEL_WARM_QUEUE_FILE=/q/gate_queue.txt LOGICKERNEL_WARM_IDLE_HOLD_MAX_S=100 PATH=/secret" \
        bash "$T/idleset.sh" > "$T/is1" 2>&1
    has "idlehold: status says HELD, with the queue file and the ceiling" "$T/is1" "HELD while a gate branch is queued in /q/gate_queue.txt (ceiling 100 s)" 1
    has "…and prints nothing of the rest of the environment" "$T/is1" "secret" 0
    PATH="$T/stubbin:$PATH" STUB_ENV="LOGICKERNEL_WARM_IDLE_S=3600 LOGICKERNEL_WARM_IDLE_HOLD_QUEUE=0" bash "$T/idleset.sh" > "$T/is2" 2>&1
    has "idlehold: status with the hold off says so" "$T/is2" "idle exit after 3600 s (queue hold off)" 1
}

# THE DAEMON LANES, no daemon (WARM3, D-0283 item 6, D-0276 item 4): `warm.sh lane-plan` prints the lane a start
# would take beside FAKE other daemons (LOGICKERNEL_WARM_OTHERS_FAKE, one line each as `_other_daemons` prints them)
# and a faked MemAvailable (LOGICKERNEL_WARM_MEMAVAIL_KB), starting nothing; the Manifest.toml copy runs on planted
# git repositories. A THIRD daemon runs beside TWO others, only with LOGICKERNEL_WARM_THIRD_MIN_GB (12) available,
# in lk-warm3.slice, never a fourth, never on a tree that already has a daemon; a fresh worktree gets a sibling's
# Manifest.toml when the Project.toml files are byte-identical, and never overwrites one.
_lanes_cases() {
    local o1="unit logickernel-warm-aaaa0001.service, pid 11, worktree /nonexistent/lane_a, age 1:00, rss 1.0 GB"
    local o2="unit logickernel-warm-bbbb0002.service, pid 22, worktree /nonexistent/lane_b, age 2:00, rss 2.0 GB"
    local o3="unit logickernel-warm-cccc0003.service, pid 33, worktree /nonexistent/lane_c, age 3:00, rss 3.0 GB"
    local own="unit logickernel-warm-dddd0004.service, pid 44, worktree $ROOT, age 4:00, rss 4.0 GB"
    local gb=1048576 two plan
    two="$o1"$'\n'"$o2"
    plan() {   # plan OTHERS MEM_GB [VAR=VALUE…] — lane-plan's output on stdout+stderr in $T/lp, its exit code returned
        local others="$1" mem="$2"; shift 2
        env -u LOGICKERNEL_WARM_SECOND -u LOGICKERNEL_WARM_THIRD -u LOGICKERNEL_WARM_SECOND_MIN_GB \
            -u LOGICKERNEL_WARM_THIRD_MIN_GB -u LOGICKERNEL_WARM_THIRD_MEM_MAX -u LOGICKERNEL_WARM_SLICES_FAKE -u LOGICKERNEL_SLICE_MEM_MAX \
            -u LOGICKERNEL_WARM_SECOND_MEM_MAX "$@" \
            LOGICKERNEL_WARM_OTHERS_FAKE="$others" LOGICKERNEL_WARM_MEMAVAIL_KB=$((mem * gb)) \
            "$W" lane-plan > "$T/lp" 2>&1
    }
    plan "" 1; check "lanes: no other daemon — the first lane, no opt-in needed" 0 $?
    has "…in lk-warm.slice" "$T/lp" "^lane: first slice lk-warm.slice" 1
    plan "$o1" 20 LOGICKERNEL_WARM_SECOND=1; check "lanes: SECOND beside one other, 20 GB — allowed" 0 $?
    has "…the second lane, lk-warm2.slice, 6G" "$T/lp" "^lane: second slice lk-warm2.slice mem 6G" 1
    plan "$o1" 7 LOGICKERNEL_WARM_SECOND=1; check "lanes: SECOND with 7 GB available — refused (exit 6, 8 GB line)" 6 $?
    has "…saying how much it needs" "$T/lp" "second daemon needs 8 GB available, 7 GB are" 1
    plan "$o1" 40; check "lanes: one other and no opt-in — nothing (the one-at-a-time refusal is _start's)" 0 $?
    has "…the lane is 'refused'" "$T/lp" "^lane: refused" 1
    plan "$two" 40 LOGICKERNEL_WARM_SECOND=1; check "lanes: SECOND beside TWO others — refused, never the third by that name (exit 6)" 6 $?
    has "…saying ONE other is the limit" "$T/lp" "allows ONE other daemon, 2 are running" 1
    # the THIRD lane
    plan "$two" 12 LOGICKERNEL_WARM_THIRD=1; check "lanes: THIRD beside two others with 12 GB available — allowed" 0 $?
    has "…the third lane, in its own lk-warm3.slice, 6G" "$T/lp" "^lane: third slice lk-warm3.slice mem 6G" 1
    plan "$two" 11 LOGICKERNEL_WARM_THIRD=1; check "lanes: THIRD with 11 GB available — refused below the 12 GB line (exit 6)" 6 $?
    has "…saying how much it needs" "$T/lp" "third daemon needs 12 GB available, 11 GB are" 1
    plan "$two" 15 LOGICKERNEL_WARM_THIRD=1 LOGICKERNEL_WARM_THIRD_MIN_GB=16; check "lanes: …LOGICKERNEL_WARM_THIRD_MIN_GB moves the line (16 GB, 15 available: refused)" 6 $?
    plan "$two" 20 LOGICKERNEL_WARM_THIRD=1 LOGICKERNEL_WARM_THIRD_MEM_MAX=4G; check "lanes: …LOGICKERNEL_WARM_THIRD_MEM_MAX sets the slice's MemoryMax" 0 $?
    has "…4G" "$T/lp" "^lane: third slice lk-warm3.slice mem 4G" 1
    plan "$two"$'\n'"$o3" 64 LOGICKERNEL_WARM_THIRD=1; check "lanes: THIRD beside THREE others — refused, never a fourth (exit 6)" 6 $?
    has "…naming the fourth" "$T/lp" "never a fourth, 3 are running" 1
    plan "$two" 64; check "lanes: two others and no opt-in — no lane (the third needs LOGICKERNEL_WARM_THIRD)" 0 $?
    has "…the lane is 'refused'" "$T/lp" "^lane: refused" 1
    plan "$o1" 64 LOGICKERNEL_WARM_THIRD=1; check "lanes: THIRD beside only ONE other — refused (exit 6), the second lane comes first" 6 $?
    has "…saying so" "$T/lp" "beside TWO other daemons; 1 run" 1
    plan "$o1" 64 LOGICKERNEL_WARM_THIRD=1 LOGICKERNEL_WARM_SECOND=1; check "lanes: both opt-ins beside one other — the SECOND lane" 0 $?
    has "…lk-warm2.slice" "$T/lp" "^lane: second slice lk-warm2.slice" 1
    plan "$two" 64 LOGICKERNEL_WARM_THIRD=1 LOGICKERNEL_WARM_SECOND=1; check "lanes: both opt-ins beside two others — the THIRD lane" 0 $?
    has "…lk-warm3.slice" "$T/lp" "^lane: third slice lk-warm3.slice" 1
    plan "$o1"$'\n'"$own" 64 LOGICKERNEL_WARM_THIRD=1; check "lanes: THIRD with a daemon already on THIS tree — refused (exit 6)" 6 $?
    has "…naming the checkout" "$T/lp" "a daemon already runs in this checkout ($ROOT)" 1
    plan "$own" 64 LOGICKERNEL_WARM_SECOND=1; check "lanes: SECOND with a daemon already on this tree — refused too (exit 6)" 6 $?
    # a restart of the SECOND lane beside the first and a running THIRD (two others, one of them a third)
    mkdir -p "$T/wt_third/.warm"; : > "$T/wt_third/.warm/third"
    local o3t="unit logickernel-warm-eeee0005.service, pid 55, worktree $T/wt_third, age 5:00, rss 5.0 GB"
    plan "$o1"$'\n'"$o3t" 20 LOGICKERNEL_WARM_SECOND=1; check "lanes: SECOND beside the first and a running THIRD — allowed (its restart is not stranded)" 0 $?
    has "…the second lane" "$T/lp" "^lane: second slice lk-warm2.slice" 1
    rm -f "$T/wt_third/.warm/third"
    plan "$o1"$'\n'"$o3t" 20 LOGICKERNEL_WARM_SECOND=1; check "lanes: …but beside two others with no THIRD among them — refused (exit 6)" 6 $?
    # EACH DAEMON GETS A SLICE OF ITS OWN (A-0211 incident: the lane was chosen by the COUNT of others, so a daemon
    # started "second" after the first lane ended shared lk-warm2.slice's 6 GB cap and lk-warm.slice stood empty)
    local ln
    for ln in first second third; do
        mkdir -p "$T/wt_$ln/.warm"
        [ "$ln" = first ] || : > "$T/wt_$ln/.warm/$ln"
        eval "local oL_$ln=\"unit logickernel-warm-$ln.service, pid 66, worktree $T/wt_$ln, age 6:00, rss 6.0 GB\""
    done
    plan "$oL_second" 20 LOGICKERNEL_WARM_SECOND=1; check "lanes: SECOND beside a running second lane (the first ended) — allowed" 0 $?
    has "…takes the FREE first slice, not lk-warm2.slice again" "$T/lp" "^lane: first slice lk-warm.slice mem 6G" 1
    plan "$oL_second"$'\n'"$oL_third" 20 LOGICKERNEL_WARM_SECOND=1; check "lanes: SECOND beside a second and a third lane — allowed" 0 $?
    has "…the free first slice" "$T/lp" "^lane: first slice lk-warm.slice" 1
    plan "$oL_second"$'\n'"$oL_third" 20 LOGICKERNEL_WARM_THIRD=1; check "lanes: THIRD beside a second and a third lane — allowed" 0 $?
    has "…the free first slice, not lk-warm3.slice again" "$T/lp" "^lane: first slice lk-warm.slice" 1
    plan "$oL_first"$'\n'"$oL_second" 20 LOGICKERNEL_WARM_THIRD=1; check "lanes: THIRD beside a first and a second lane — allowed" 0 $?
    has "…lk-warm3.slice, the free one" "$T/lp" "^lane: third slice lk-warm3.slice" 1
    plan "$oL_third" 20 LOGICKERNEL_WARM_SECOND=1; check "lanes: SECOND beside a running third lane — allowed" 0 $?
    has "…lk-warm2.slice, the nominal lane, free" "$T/lp" "^lane: second slice lk-warm2.slice" 1
    # the property over every pair of occupied lanes and every opt-in: a lane that is allowed never shares a slice
    local a b optin n_ok=0 n_shared=0 out got
    _slice_of_lane() { case $1 in first) echo lk-warm.slice ;; second) echo lk-warm2.slice ;; *) echo lk-warm3.slice ;; esac; }
    for a in first second third; do
        for b in none first second third; do
            for optin in LOGICKERNEL_WARM_SECOND=1 LOGICKERNEL_WARM_THIRD=1 "LOGICKERNEL_WARM_SECOND=1 LOGICKERNEL_WARM_THIRD=1"; do
                eval "out=\"\$oL_$a\""
                if [ "$b" != none ]; then eval "out=\"\$out\"\$'\\n'\"\$oL_$b\""; fi
                [ "$a" = "$b" ] && continue
                # shellcheck disable=SC2086
                plan "$out" 64 $optin || continue
                [ -s "$T/lp" ] || continue
                n_ok=$((n_ok + 1))
                case "$(sed -n 's/^lane: \([a-z]*\) .*/\1/p' "$T/lp")" in "$a" | "$b") n_shared=$((n_shared + 1)) ;; esac
            done
        done
    done
    check "lanes: every allowed plan beside lanes in use ($n_ok plans) takes a slice no other daemon holds" 0 "$n_shared"
    [ "$n_ok" -ge 12 ]; check "lanes: …and that property was run on >= 12 plans (a guard that compares nothing proves nothing)" 0 $?
    # D-0287: ONE slice per daemon, 6 GB MemoryMax EACH. The slice a daemon is IN (systemd's answer) is the truth: a
    # lost `.warm/` marker (A-0211: the lk-warm3 daemon after a restart) must not let a second daemon share its slice.
    local sl_a="logickernel-warm-aaaa0001.service" sl_b="logickernel-warm-bbbb0002.service"
    plan "$o1" 20 LOGICKERNEL_WARM_SECOND=1 "LOGICKERNEL_WARM_SLICES_FAKE=$sl_a lk-warm2.slice"
    check "lanes: the other daemon is IN lk-warm2.slice with NO marker (lost) — SECOND start allowed" 0 $?
    has "…but not in that slice: the free first slice" "$T/lp" "^lane: first slice lk-warm.slice mem 6G" 1
    plan "$o1" 64 LOGICKERNEL_WARM_SECOND=1 "LOGICKERNEL_WARM_SLICES_FAKE=$sl_a lk-warm3.slice"
    check "lanes: the other daemon is IN lk-warm3.slice with NO marker — a SECOND start (one other)" 0 $?
    has "…takes lk-warm2.slice" "$T/lp" "^lane: second slice lk-warm2.slice mem 6G" 1
    plan "$two" 64 LOGICKERNEL_WARM_THIRD=1 "LOGICKERNEL_WARM_SLICES_FAKE=$sl_a lk-warm.slice"$'\n'"$sl_b lk-warm3.slice"
    check "lanes: two others in lk-warm.slice and lk-warm3.slice, no markers — THIRD start allowed" 0 $?
    has "…the free lk-warm2.slice, not the third's again" "$T/lp" "^lane: second slice lk-warm2.slice mem 6G" 1
    plan "$two" 64 LOGICKERNEL_WARM_THIRD=1 "LOGICKERNEL_WARM_SLICES_FAKE=$sl_a lk-warm2.slice"$'\n'"$sl_b lk-warm2.slice"
    check "lanes: two others BOTH in lk-warm2.slice (the 05:36Z state) — a THIRD start takes a slice nobody holds" 0 $?
    has "…not lk-warm2.slice, which both hold" "$T/lp" "^lane: second" 0
    plan "$o1" 64 "LOGICKERNEL_WARM_SLICES_FAKE=$sl_a lk-warm2.slice"
    check "lanes: no opt-in beside a daemon with a lost marker (a restart whose marker is gone) — refused, never shared" 0 $?
    has "…the lane is 'refused'" "$T/lp" "^lane: refused" 1
    plan "" 64 LOGICKERNEL_SLICE_MEM_MAX=7G; has "lanes: …LOGICKERNEL_SLICE_MEM_MAX moves the first lane's cap" "$T/lp" "mem 7G" 1
    for ln in first second third; do
        case $ln in first) plan "" 64 ;; second) plan "$o1" 64 LOGICKERNEL_WARM_SECOND=1 ;; third) plan "$two" 64 LOGICKERNEL_WARM_THIRD=1 ;; esac
        has "lanes: the $ln lane's default MemoryMax is 6G (D-0287: 6 GB each, 18 GB in all)" "$T/lp" "^lane: $ln slice [a-z0-9.-]* mem 6G\$" 1
    done
    # the property again with the markers LOST (systemd's slices alone name the lanes): no allowed plan shares a slice
    n_ok=0; n_shared=0
    for a in first second third; do
        for b in none first second third; do
            for optin in LOGICKERNEL_WARM_SECOND=1 LOGICKERNEL_WARM_THIRD=1 "LOGICKERNEL_WARM_SECOND=1 LOGICKERNEL_WARM_THIRD=1"; do
                [ "$a" = "$b" ] && continue
                local fk="$sl_a $(_slice_of_lane $a)" ol="$o1"
                if [ "$b" != none ]; then fk="$fk"$'\n'"$sl_b $(_slice_of_lane $b)"; ol="$o1"$'\n'"$o2"; fi
                # shellcheck disable=SC2086
                plan "$ol" 64 $optin "LOGICKERNEL_WARM_SLICES_FAKE=$fk" || continue
                [ -s "$T/lp" ] || continue
                n_ok=$((n_ok + 1))
                got=$(sed -n 's/^lane: [a-z]* slice \([a-z0-9.-]*\) .*/\1/p' "$T/lp")
                case "$fk" in *" $got"*) n_shared=$((n_shared + 1)) ;; esac
            done
        done
    done
    check "lanes: with every marker lost, every allowed plan ($n_ok) takes a slice no other daemon holds" 0 "$n_shared"
    [ "$n_ok" -ge 12 ]; check "lanes: …and that property was run on >= 12 plans" 0 $?
    has "lanes: a restart beside others keeps the opt-in whatever lane it held (the plan names the lane again)" "$ROOT/tools/warm.sh" '\[ -f "\$DIR/first" \]; then second=1; third=1' 1
    # the lane is remembered across a restart: warm.sh's own source names the marker and the slice it maps to
    has "lanes: a restart keeps the THIRD lane (.warm/third) and its slice (lk-warm3.slice)" "$ROOT/tools/warm.sh" 'if \[ -f "\$DIR/third" \]; then _lane_slice_name third' 1
    # the Manifest.toml copy (a fresh worktree has none; gitignored). Real git repositories in $T, no commit hooks
    # involved: the commit is made with plumbing. GITHUB_ACTIONS is unset (a runner resolves its own manifest).
    local R="$T/mrepo" c idt=(GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t)
    mkdir -p "$R/main"
    git -C "$R/main" init -q
    c=$(env "${idt[@]}" git -C "$R/main" commit-tree "$(git -C "$R/main" mktree < /dev/null)" -m base)
    git -C "$R/main" update-ref refs/heads/base "$c"
    printf 'name = "X"\nversion = "1"\n' > "$R/main/Project.toml"
    printf 'MANIFEST-OF-MAIN\n' > "$R/main/Manifest.toml"
    git -C "$R/main" worktree add -q --detach "$R/wt" base 2> /dev/null
    cp "$R/main/Project.toml" "$R/wt/Project.toml"
    seed() { env -u GITHUB_ACTIONS "$W" manifest-seed "$1" > "$T/ms" 2>&1; }
    seed "$R/wt"; check "manifest: a fresh worktree gets the sibling's Manifest.toml (exit 0)" 0 $?
    cmp -s "$R/main/Manifest.toml" "$R/wt/Manifest.toml"; check "manifest: …byte for byte" 0 $?
    has "…naming the sibling" "$T/ms" "copied from the sibling worktree $R/main" 1
    printf 'MY-OWN-MANIFEST\n' > "$R/wt/Manifest.toml"
    seed "$R/wt"; check "manifest: an existing Manifest.toml — nothing to do (exit 0)" 0 $?
    [ "$(cat "$R/wt/Manifest.toml")" = MY-OWN-MANIFEST ]; check "manifest: …and never overwritten" 0 $?
    rm -f "$R/wt/Manifest.toml"
    printf 'name = "X"\nversion = "2"\n' > "$R/wt/Project.toml"
    seed "$R/wt"; check "manifest: a sibling with a DIFFERENT Project.toml — refused (exit 1)" 1 $?
    has "…saying why" "$T/ms" "byte-identical Project.toml" 1
    [ ! -e "$R/wt/Manifest.toml" ]; check "manifest: …and nothing copied" 0 $?
    cp "$R/main/Project.toml" "$R/wt/Project.toml"; mv "$R/main/Manifest.toml" "$R/main/Manifest.toml.off"
    seed "$R/wt"; check "manifest: a matching sibling that has NO Manifest.toml — refused (exit 1)" 1 $?
    mv "$R/main/Manifest.toml.off" "$R/main/Manifest.toml"
    mkdir -p "$R/plain"; cp "$R/main/Project.toml" "$R/plain/Project.toml"
    seed "$R/plain"; check "manifest: a directory that is no worktree of the repository — refused (exit 1)" 1 $?
    env GITHUB_ACTIONS=true "$W" manifest-seed "$R/wt" > "$T/ms" 2>&1; check "manifest: on a GitHub runner — nothing done (exit 0)" 0 $?
    [ ! -e "$R/wt/Manifest.toml" ]; check "manifest: …no file written there" 0 $?
    _idlehold_cases
}

_cap_cases() {
    systemd-run --user --scope true > /dev/null 2>&1 || { echo "  (cap: no user systemd here — skipped)"; return 0; }
    _pids='cat /sys/fs/cgroup$(cut -d: -f3 /proc/self/cgroup)/pids.max'
    check "cap: warm.sh's own work runs under TasksMax 512" 0 \
        "$([ "$(env -u LOGICKERNEL_TASKS_CAPPED "$W" locked bash -c "$_pids")" = 512 ]; echo $?)"
    check "cap: …LOGICKERNEL_TASKS_MAX sets it" 0 \
        "$([ "$(env -u LOGICKERNEL_TASKS_CAPPED LOGICKERNEL_TASKS_MAX=37 "$W" locked bash -c "$_pids")" = 37 ]; echo $?)"
    check "cap: …a nested call stays in the outer scope" 0 \
        "$([ "$(env -u LOGICKERNEL_TASKS_CAPPED LOGICKERNEL_TASKS_MAX=37 "$W" locked "$W" locked bash -c "$_pids")" = 37 ]; echo $?)"
    # run_tests.sh runs no command of ours, so a systemd-run shim on PATH records how it re-ran itself
    mkdir -p "$T/shim"
    printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> %q\nexec %q "$@"\n' "$T/shim.log" "$(command -v systemd-run)" > "$T/shim/systemd-run"
    chmod +x "$T/shim/systemd-run"
    : > "$T/shim.log"
    env -u LOGICKERNEL_TASKS_CAPPED LOGICKERNEL_TASKS_MAX=37 PATH="$T/shim:$PATH" \
        "$ROOT/tools/run_tests.sh" /nonexistent.jl > /dev/null 2>&1
    has "cap: …and run_tests.sh re-runs itself under TasksMax" "$T/shim.log" "scope --quiet -p TasksMax=37 .*tools/run_tests.sh /nonexistent.jl" 1
}

_stale_cases() {
# preflight RECOVERS from a stale daemon (user, 2026-10-04: "make the gate recover, not just
# detect") — and never suppresses a NOT CHECKED. Both ways:
#   (a) a method the daemon holds but no src/ file defines (as Revise leaves a deleted one): STALE,
#       the daemon restarts, the preflight reruns once — and PASSES;
#   (b) a method loaded FROM SOURCE under a name no syntax tree shows (`@eval` of a built name): the
#       classifier calls it STALE, the daemon restarts — and it is still NOT CHECKED: a REAL failure;
#   (c) a method defined in source by name: REAL at once, the preflight FAILS, and no restart.
stale="_preflight_probe_stale_$$"
printf 'Core.eval(LogicKernel, :(%s(x::Int) = x))\nisdefined(LogicKernel, :%s) || error("not planted")\n' \
    "$stale" "$stale" > "$T/stale.jl"
"$W" send "$T/stale.jl" > "$T/out" 2>&1; check "stale: a daemon-only method is planted" 0 $?
LOGICKERNEL_PREFLIGHT_POOL=0 "$W" preflight > "$T/pf" 2>&1
# Since 1dada85 the manifest's coverage runs in the fast check, BEFORE the static gate: a
# daemon-only method is caught there, as a leftover (defined in no src/ file — the same STALE rule),
# and the restart happens there (_checks_fresh). Measured 2026-10-14: before that rule the fast
# check called it NOT IN THE MANIFEST and nothing restarted — these cases failed, 13 of them.
check "stale: a daemon-only method restarts the daemon, and the rerun PASSES" 0 $?
has "…classified a leftover" "$T/pf" "A DAEMON LEFTOVER (defined in no src/ file.*$stale" 1
has "…restarting the daemon once" "$T/pf" "DAEMON LEFTOVERS .*restarting the warm lane once" 1
has "…and the rerun passed" "$T/pf" "preflight: PASS" 1
grep -q "preflight: PASS" "$T/pf" ||
    { echo "       the preflight said:"; grep -E '^(preflight|check):|Test Failed|Error During' "$T/pf" | tail -30 | cut -c1-300 | sed 's/^/       | /'; }
printf 'isdefined(LogicKernel, :%s) && error("still there")\n' "$stale" > "$T/gone.jl"
"$W" send "$T/gone.jl" > "$T/out" 2>&1; check "…the restart cleared it" 0 $?

ti="$ROOT/src/term_interface.jl"
cp "$ti" "$T/term_interface.jl.bak"
gen="_preflight_probe_gen_$$"
printf '\n@eval $(Symbol("_preflight_probe_gen_", %s))(x::Int) = x + 1\n' "$$" >> "$ti"
LOGICKERNEL_PREFLIGHT_POOL=0 "$W" preflight > "$T/pf" 2>&1
check "real: a source method no syntax tree shows still FAILS after the restart" 1 $?
has "…the daemon was restarted once" "$T/pf" "DAEMON LEFTOVERS .*restarting the warm lane once" 1
has "…and the failure reported REAL after it" "$T/pf" "still FAILS after a daemon restart" 1
has "…naming the method" "$T/pf" "still there after a daemon restart.*$gen" 1
cp "$T/term_interface.jl.bak" "$ti"

real="_preflight_probe_real_$$"
printf '\n%s(x::Int) = x + 1\n' "$real" >> "$ti"
"$W" restart > /dev/null 2>&1          # the daemon may hold the previous case's method
LOGICKERNEL_PREFLIGHT_POOL=0 "$W" preflight > "$T/pf" 2>&1
check "real: a method defined in source by name FAILS at once" 1 $?
has "…classified REAL (not in the manifest, no leftover)" "$T/pf" "  NOT IN THE MANIFEST: $real" 1
has "…with NO restart" "$T/pf" "restarting the warm lane once" 0
cp "$T/term_interface.jl.bak" "$ti"
cmp -s "$T/term_interface.jl.bak" "$ti"; check "src/term_interface.jl is restored" 0 $?
}

# (user, 2026-10-16) the daemon REFUSES to start when LogicKernel loads from ANOTHER checkout
# (warm_session.jl's pkgdir assertion — a Manifest path elsewhere would serve this tree's requests
# with that tree's src/): a second root — this tree's tools/, a Project.toml of its own, its
# Manifest's LogicKernel entry pointing at $ROOT — refuses by the assertion's own verdict, and the
# client exits non-zero as soon as the unit dies (the fixture pays two loads: the precompile check
# and the daemon's own, ~40 s; the bound is on the client's detection, not on Julia). A mutation
# target: the comparison made always-true leaves a daemon up, and the case fails.
_refuse_cases() {
    mkdir -p "$T/root2/tools"
    cp "$ROOT"/tools/*.sh "$ROOT"/tools/*.jl "$ROOT/tools/SWIPL_VERSION" "$T/root2/tools/"
    ln -s "$ROOT/packages" "$T/root2/packages"       # the swipl pin's plunit check runs first (line 70)
    printf '[deps]\nLogicKernel = "%s"\n' "$(sed -n 's/^uuid = "\(.*\)"$/\1/p' "$ROOT/Project.toml")" > "$T/root2/Project.toml"
    # this tree's Manifest with ITS OWN LogicKernel entry (if any — a locally developed one has
    # `path = "."`; CI's, freshly instantiated, has none) replaced by one at $ROOT: both sides
    awk '/^\[\[deps\.LogicKernel\]\]$/ {skip = 1; next} skip && /^\[/ {skip = 0} !skip' "$ROOT/Manifest.toml" > "$T/root2/Manifest.toml"
    _r2_deps=$(sed -n '/^\[deps\]$/,/^$/p' "$ROOT/Project.toml" | sed -nE 's/^([A-Za-z_][A-Za-z0-9_]*) *=.*/"\1"/p' | paste -sd, -)
    printf '\n[[deps.LogicKernel]]\ndeps = [%s]\npath = "%s"\nuuid = "%s"\nversion = "%s"\n' "$_r2_deps" "$ROOT" \
        "$(sed -n 's/^uuid = "\(.*\)"$/\1/p' "$ROOT/Project.toml")" "$(sed -n 's/^version = "\(.*\)"$/\1/p' "$ROOT/Project.toml")" \
        >> "$T/root2/Manifest.toml"
    [ "$(grep -c '^\[\[deps\.LogicKernel\]\]$' "$T/root2/Manifest.toml")" = 1 ]; check "refuse: the fixture's Manifest has ONE LogicKernel entry" 0 $?
    grep -q "^path = \"$ROOT\"\$" "$T/root2/Manifest.toml"; check "…pointing at this checkout" 0 $?
    local s; s=$(date +%s)
    "$T/root2/tools/warm.sh" start > "$T/r2" 2>&1; check "start REFUSES a LogicKernel loaded from another checkout" 1 $?
    [ $(( $(date +%s) - s )) -lt 120 ]; check "…and the client fails fast (under 120 s, two loads included)" 0 $?
    has "…by the assertion's own verdict" "$T/root2/.warm/session.log" "REFUSED to start — LogicKernel was loaded from" 1
    has "…which the client shows" "$T/r2" "REFUSED to start" 1
    echo 'println("x")' > "$T/s2.jl"
    "$T/root2/tools/warm.sh" send "$T/s2.jl" > /dev/null 2>&1; check "…and starts no daemon" 3 $?
    "$T/root2/tools/warm.sh" stop > /dev/null 2>&1            # a mutant that started one: no daemon left behind
    rm -rf "$T/root2"
}

# (2026-10-17) the daemon sees the UPSTREAM CHECKOUTS its caller names (`LOGICKERNEL_UPSTREAM_<REPO>`):
# a unit gets only what it is passed, and CI's daemon saw none — `inventory` failed there on the
# coverage block ("needs every upstream checkout the headers name") while every local run passed.
# The probe variable is set on the start; the daemon must read it back. Then the inventory cases.
_inventory_cases() {
    "$W" stop > /dev/null 2>&1
    LOGICKERNEL_UPSTREAM_TESTPROBE=forwarded "$W" start > /dev/null ||
        { check "upstream: the lane starts" 0 1; return; }
    echo 'println("upstream probe: ", get(ENV, "LOGICKERNEL_UPSTREAM_TESTPROBE", "absent"))' > "$T/up.jl"
    "$W" send "$T/up.jl" > "$T/up" 2>&1; check "upstream: the probe snippet runs" 0 $?
    has "upstream: the daemon sees the caller's LOGICKERNEL_UPSTREAM_* variables" "$T/up" "upstream probe: forwarded" 1
# (user, 2026-10-16) `inventory` rewrites the generated blocks IN THE DAEMON and runs port_check after:
# on a tree whose inventory is current it exits 0, says so, and changes no generated file
    _inv_before=$(cat docs/port_inventory.md docs/architecture.md | md5sum)
    "$W" inventory > "$T/inv" 2>&1; _inv_rc=$?; check "inventory: exits 0 on a current tree" 0 $_inv_rc
    [ "$_inv_rc" -eq 0 ] || { echo "       inventory said:"; grep -vE '^\s+@|^Stacktrace|^\s*\[' "$T/inv" | tail -6 | sed 's/^/       | /'; }
    has "…runs port_check after the rewrite" "$T/inv" "inventory: port_check clean" 1
    [ "$(cat docs/port_inventory.md docs/architecture.md | md5sum)" = "$_inv_before" ]; check "…and changes no generated file" 0 $?
}

if [ "${1:-}" = inventory ]; then                    # the upstream forwarding + the inventory cases alone
    _inventory_cases
    "$W" stop > /dev/null 2>&1
    echo "test_warm (inventory): $pass passed, $fail failed"
    [ "$fail" -eq 0 ]; exit $?
fi
if [ "${1:-}" = refuse ]; then                       # the pkgdir assertion's refusal alone (no daemon)
    _refuse_cases
    echo "test_warm (refuse): $pass passed, $fail failed"
    [ "$fail" -eq 0 ]; exit $?
fi
if [ "${1:-}" = stale ]; then                        # the stale-daemon recovery cases alone
    "$W" stop > /dev/null 2>&1
    "$W" start > /dev/null || { echo "test_warm: the lane did not start"; exit 1; }
    _stale_cases
    echo "test_warm (stale): $pass passed, $fail failed"
    [ "$fail" -eq 0 ]
    exit
fi
# _probe_commit TREE MESSAGE — a commit object of TREE for the selection cases, with an identity of its own: a
# CI runner has none (2026-10-18: `commit-tree` failed there, "empty ident name", the base came out EMPTY and
# the gate fell back to its default base — one case red, the other green for the wrong reason)
_probe_commit() {
    GIT_AUTHOR_NAME="test_warm probe" GIT_AUTHOR_EMAIL="probe@test-warm.invalid" \
        GIT_COMMITTER_NAME="test_warm probe" GIT_COMMITTER_EMAIL="probe@test-warm.invalid" \
        git -C "$ROOT" commit-tree "$1" -m "$2"
}
# (2026-10-17) THE GATE BASE: a gate branch of COMMITTED steps runs what its commits changed. A synthetic
# base commit — HEAD's tree with ONE test file's blob replaced (no history needed: a CI checkout at depth 1
# has none) — brings that file into the selection; HEAD as the base leaves it out (both sides)
_gatebase_cases() {
    local f=test/core_lang/test_sort.jl idx="$T/gb.idx" blob tree base
    git -C "$ROOT" diff --quiet HEAD -- "$f" || { check "gatebase: $f must be unchanged in this tree" 0 1; return; }
    blob=$(printf '# a different blob\n' | git -C "$ROOT" hash-object -w --stdin)
    GIT_INDEX_FILE="$idx" git -C "$ROOT" read-tree HEAD
    GIT_INDEX_FILE="$idx" git -C "$ROOT" update-index --cacheinfo "100644,$blob,$f"
    tree=$(GIT_INDEX_FILE="$idx" git -C "$ROOT" write-tree)
    base=$(_probe_commit "$tree" "gatebase probe")
    rm -f "$idx"
    [ -n "$base" ]; check "gatebase: the synthetic base commit is made" 0 $?
    [ -n "$base" ] || return
    LOGICKERNEL_GATE_BASE="$base" "$W" branch-gate-files > "$T/gb1" 2>&1; check "gatebase: the list is produced" 0 $?
    has "gatebase: a file a commit changed is selected" "$T/gb1" "^$f\$" 1
    LOGICKERNEL_GATE_BASE=HEAD "$W" branch-gate-files > "$T/gb0" 2>&1
    has "…and not with HEAD as the base" "$T/gb0" "^$f\$" 0
    has "…the tree-wide gates in both" "$T/gb0" '^test/test_type_discipline.jl$' 1
}

# (2026-10-17, audit D-0001) THE NO-SWIPL PASS: LOGICKERNEL_NO_SWIPL=1 runs a file as CI's Pkg.test does —
# every test file's swipl check yields nothing, swipl is not required, the inert-testset guard is on. A testset
# asserting only inside its swipl branch FAILS that pass by the guard's verdict, and passes a normal run.
_noswipl_cases() {
    local probe="$ROOT/test/core_lang/test_zz_noswipl_probe_$$.jl"
    cat > "$probe" <<'JLP'
using Test
const _NSP_SWIPL = (get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl"))
@testset "a differential that asserts only beside swipl" begin
    if _NSP_SWIPL !== nothing
        @test 1 + 1 == 2
    end
end
JLP
    "$W" file "$probe" > "$T/ns1" 2>&1; check "noswipl: the probe passes a normal run" 0 $?
    LOGICKERNEL_NO_SWIPL=1 "$W" file "$probe" > "$T/ns2" 2>&1; check "noswipl: …and FAILS the no-swipl pass" 1 $?
    has "…by the inert-testset guard" "$T/ns2" "INERT TESTSETS" 1
    has "…saying it ran without swipl" "$T/ns2" "WITHOUT swipl (LOGICKERNEL_NO_SWIPL=1)" 1
    rm -f "$probe"
    LOGICKERNEL_NO_SWIPL=1 "$W" file test/core_lang/test_compare_cells.jl > "$T/ns3" 2>&1
    check "noswipl: a file that asserts on the kernel side too passes it" 0 $?
}

if [ "${1:-}" = noswipl ]; then                      # the no-swipl pass alone
    "$W" start > /dev/null || { echo "test_warm: the lane did not start"; exit 1; }
    _noswipl_cases
    echo "test_warm (noswipl): $pass passed, $fail failed"
    [ "$fail" -eq 0 ]; exit $?
fi
# (2026-10-18) THE SOURCE-TO-TEST MAP: a src definition the diff since the gate base touches selects the test files
# that NAME it. A synthetic base — HEAD's tree with src/pl-prims.jl's `compareStandard_cells` definition line
# altered — must select test_compare_cells.jl (it names the function), and HEAD as the base must not
_srcmap_cases() {
    local src=src/pl-prims.jl f=test/core_lang/test_compare_cells.jl idx="$T/sm.idx" blob tree base
    git -C "$ROOT" diff --quiet HEAD -- "$src" "$f" || { check "srcmap: $src and $f must be unchanged in this tree" 0 1; return; }
    [ "$(git -C "$ROOT" show "HEAD:$src" | grep -c '^function compareStandard_cells(')" = 1 ] ||
        { check "srcmap: the definition anchor is there once" 0 1; return; }
    blob=$(git -C "$ROOT" show "HEAD:$src" | sed 's/^function compareStandard_cells(\(.*\)$/function compareStandard_cells(\1   # an older text/' |
        git -C "$ROOT" hash-object -w --stdin)
    GIT_INDEX_FILE="$idx" git -C "$ROOT" read-tree HEAD
    GIT_INDEX_FILE="$idx" git -C "$ROOT" update-index --cacheinfo "100644,$blob,$src"
    tree=$(GIT_INDEX_FILE="$idx" git -C "$ROOT" write-tree)
    base=$(_probe_commit "$tree" "srcmap probe")
    rm -f "$idx"
    [ -n "$base" ]; check "srcmap: the synthetic base commit is made" 0 $?
    [ -n "$base" ] || return
    LOGICKERNEL_GATE_BASE="$base" "$W" branch-gate-files > "$T/sm1" 2>&1; check "srcmap: the list is produced" 0 $?
    has "srcmap: a test naming a changed src definition is selected" "$T/sm1" "^$f\$" 1
    has "…and it is not itself changed" "$T/sm1" "^$src\$" 0
    LOGICKERNEL_GATE_BASE=HEAD "$W" branch-gate-files > "$T/sm0" 2>&1
    has "…not with HEAD as the base" "$T/sm0" "^$f\$" 0
}

if [ "${1:-}" = srcmap ]; then                       # the source-to-test map alone (no daemon)
    _srcmap_cases
    echo "test_warm (srcmap): $pass passed, $fail failed"
    [ "$fail" -eq 0 ]; exit $?
fi
if [ "${1:-}" = gatebase ]; then                     # the gate base's selection alone (no daemon)
    _gatebase_cases
    echo "test_warm (gatebase): $pass passed, $fail failed"
    [ "$fail" -eq 0 ]; exit $?
fi
if [ "${1:-}" = bgfiles ]; then                      # the branch-gate's file selection alone (no daemon)
    _bgfiles_cases
    echo "test_warm (bgfiles): $pass passed, $fail failed"
    [ "$fail" -eq 0 ]; exit $?
fi
if [ "${1:-}" = bgbudget ]; then                     # the branch-gate's time budget alone (no daemon)
    trap '[ -f "$T/rules_common.jl.bak" ] && cp "$T/rules_common.jl.bak" "$ROOT/test/core_lang/rules_common.jl"; rm -rf "$T"' EXIT
    _bgbudget_cases
    echo "test_warm (bgbudget): $pass passed, $fail failed"
    [ "$fail" -eq 0 ]
    exit
fi
if [ "${1:-}" = guard ]; then                        # the daemon guard alone: one daemon, idle exit, budget
    _guard_cases
    echo "test_warm (guard): $pass passed, $fail failed"
    [ "$fail" -eq 0 ]
    exit
fi
if [ "${1:-}" = lanes ]; then                        # the daemon lanes alone (no daemon: fakes and planted repositories)
    trap 'rm -rf "$T"' EXIT                            # nothing to stop: these never start the lane
    _lanes_cases
    echo "test_warm (lanes): $pass passed, $fail failed"
    [ "$fail" -eq 0 ]
    exit
fi
# `workload on|off|status` writes PrecompileTools' preference and never loads the package (which would
# compile the workload that `off` turns off): the environment here is a temporary project that has
# LogicKernel's name and uuid and NO source, so a command that loads it fails. `status` reads through
# Base.get_preferences, the read PrecompileTools' load_preference makes.
_workload_cases() {
    local e="$T/wl" w
    w() { LOGICKERNEL_WORKLOAD_ENV="$e" "$W" workload "$1" > "$T/wl.out" 2>&1; }
    mkdir -p "$e"
    printf 'name = "LogicKernel"\nuuid = "%s"\n' "$(sed -n 's/^uuid = "\(.*\)"$/\1/p' "$ROOT/Project.toml")" > "$e/Project.toml"
    w status; check "workload: status without a preference file exits 0" 0 $?
    has "…saying the default" "$T/wl.out" "precompile workload: on (default)" 1
    [ ! -e "$e/LocalPreferences.toml" ]; check "…and writes nothing" 0 $?
    printf '[LogicKernel]\nkept = 7\n\n[Other]\nflag = "x"\n' > "$e/LocalPreferences.toml"
    w off; check "workload: off exits 0" 0 $?
    has "…writing the preference" "$e/LocalPreferences.toml" "^precompile_workload = false" 1
    has "…keeping the package's other keys" "$e/LocalPreferences.toml" "^kept = 7" 1
    has "…and other packages' keys" "$e/LocalPreferences.toml" '^flag = "x"' 1
    w status; has "…which Julia reads" "$T/wl.out" "precompile workload: off" 1
    w on; check "workload: on exits 0" 0 $?
    has "…writing the preference" "$e/LocalPreferences.toml" "^precompile_workload = true" 1
    has "…once" "$e/LocalPreferences.toml" "^precompile_workload = false" 0
    w maybe; check "workload: another word is refused" 2 $?
}

if [ "${1:-}" = workload ]; then                     # the workload switch alone (no daemon)
    trap 'rm -rf "$T"' EXIT                            # nothing to stop: these never start the lane
    _workload_cases
    echo "test_warm (workload): $pass passed, $fail failed"
    [ "$fail" -eq 0 ]
    exit
fi
if [ "${1:-}" = cap ]; then                          # the task-ceiling cases alone (no daemon)
    trap 'rm -rf "$T"' EXIT                            # nothing to stop: these never start the lane
    _cap_cases
    echo "test_warm (cap): $pass passed, $fail failed"
    [ "$fail" -eq 0 ]
    exit
fi
if [ "${1:-}" = fast ]; then                         # the fast pre-check's planted-defect cases alone
    "$W" stop > /dev/null 2>&1
    "$W" start > /dev/null || { echo "test_warm: the lane did not start"; exit 1; }
    _fast_cases
    echo "test_warm (fast): $pass passed, $fail failed"
    [ "$fail" -eq 0 ]
    exit
fi
if [ "${1:-}" = structs ]; then                      # the struct gate's cases alone (a mutation target)
    "$W" stop > /dev/null 2>&1
    "$W" start > /dev/null || { echo "test_warm: the lane did not start"; exit 1; }
    echo 'println("ok")' > "$T/ok.jl"
    _struct_cases
    echo "test_warm (structs): $pass passed, $fail failed"
    [ "$fail" -eq 0 ]
    exit
fi
if [ "${1:-}" = rss ]; then                          # the memory cases alone (a mutation target)
    "$W" stop > /dev/null 2>&1
    "$W" start > /dev/null || { echo "test_warm: the lane did not start"; exit 1; }
    echo 'println("ok")' > "$T/ok.jl"
    _rss_cases
    echo "test_warm (rss): $pass passed, $fail failed"
    [ "$fail" -eq 0 ]
    exit
fi

"$W" stop >/dev/null 2>&1
echo 'println("x")' > "$T/s.jl"
"$W" send "$T/s.jl" > /dev/null 2>&1; check "no daemon: send exits 3" 3 $?

# the daemon's differentials judge against the swipl on its PATH: a swipl that is not the pin
# (a fake one first on PATH) refuses the start, and no daemon is left behind
mkdir -p "$T/fakebin"
printf '#!/bin/sh\necho "SWI-Prolog version 0.0.1 for x86_64-linux"\n' > "$T/fakebin/swipl"
chmod +x "$T/fakebin/swipl"
PATH="$T/fakebin:$PATH" "$W" start > /dev/null 2>&1; check "start REFUSES a swipl that is not the pin" 1 $?
"$W" send "$T/s.jl" > /dev/null 2>&1; check "…and starts no daemon" 3 $?

_unless_main _refuse_cases                           # the pkgdir assertion (user, 2026-10-16)

"$W" start || { echo "test_warm: the lane did not start"; exit 1; }

# preflight: a port_check violation (a src file with no header) fails it FAST, before the slow gate;
# the tree as it is passes (the pool is skipped here: LOGICKERNEL_PREFLIGHT_POOL=0)
probe_src="$ROOT/src/_preflight_probe_$$.jl"
printf 'x = 1\n' > "$probe_src"
s=$(date +%s)
LOGICKERNEL_PREFLIGHT_POOL=0 "$W" preflight > "$T/pf" 2>&1; check "preflight FAILS on a port_check violation" 1 $?
rm -f "$probe_src"
[ $(( $(date +%s) - s )) -lt 120 ]; check "…before the slow gate (fail fast)" 0 $?
LOGICKERNEL_PREFLIGHT_POOL=0 "$W" preflight > "$T/pf" 2>&1; _pf_rc=$?; check "preflight passes on the tree as it is" 0 $_pf_rc
[ "$_pf_rc" -eq 0 ] || { echo "       the preflight said:"; grep -vE '^\s*(\[[0-9]+\]|@) |^Stacktrace' "$T/pf" | tail -40 | cut -c1-300 | sed 's/^/       | /'; }
has "…reaching the static-analysis gate (stubbed here: the tooling seam)" "$T/pf" "test_static_analysis.jl STUBBED" 1
has "…after a REAL fast static pre-check" "$T/pf" "fast static pre-check clean" 1
# the preflight runs the CURRENT tools/port_check.jl: an edit to the checker made after an earlier
# preflight (above) loaded it is seen — the checker's inventory end marker, renamed in place, makes
# it report the inventory section missing — and FAILS the next preflight BY THAT VERDICT (a daemon
# that kept the first checker passed M1's docs against the pre-M1 inventory format, 2026-10-04).
# The edit keeps the file Blue-formatted: a planted line that is not would fail the format check
# first, which proves nothing about this one (measured: the first version of this case did).
cp "$ROOT/tools/port_check.jl" "$T/port_check.jl.bak"
n=$(grep -c '^const INVENTORY_END = "<!-- END GENERATED -->"$' "$ROOT/tools/port_check.jl")
[ "$n" = 1 ]; check "…the checker edit's anchor is there once" 0 $?
sed -i 's/^const INVENTORY_END = "<!-- END GENERATED -->"$/const INVENTORY_END = "<!-- END GENERATED PROBE -->"/' "$ROOT/tools/port_check.jl"
LOGICKERNEL_PREFLIGHT_POOL=0 "$W" preflight > "$T/pf" 2>&1; check "preflight FAILS on an edited checker (no stale port_check)" 1 $?
has "…by the edited checker's own verdict" "$T/pf" "INVENTORY-MISSING.*END GENERATED PROBE" 1
has "…past the format check" "$T/pf" "preflight: Blue-clean" 1
cp "$T/port_check.jl.bak" "$ROOT/tools/port_check.jl" && rm -f "$T/port_check.jl.bak"
# a CHANGED test file that fails (an untracked one) is run, and fails the preflight — BY ITS OWN
# VERDICT: the file carries a valid header, so port_check passes and the failure is the test's
# (a first version had none, and passed through port_check alone: mutation MP3 survived)
probe_test="$ROOT/test/core_lang/test_preflight_probe_$$.jl"
printf '# ORIGINAL: a planted failing test (tools/test_warm.sh); never committed.\nusing Test\n@testset "planted" begin\n    @test 1 + 1 == 3\nend\n' > "$probe_test"
LOGICKERNEL_PREFLIGHT_POOL=0 "$W" preflight > "$T/pf" 2>&1; check "preflight FAILS on a failing changed test file" 1 $?
rm -f "$probe_test"
has "…past format and port_check" "$T/pf" "port_check clean" 1
has "…by that file's own failure" "$T/pf" "planted: Test Failed" 1

_unless_main _stale_cases

_unless_main _fast_cases
rm -f "$T/term_interface.jl.bak"
"$W" restart > /dev/null 2>&1

cat > "$T/ok.jl" <<'JL'
using Test
@testset "passes" begin @test 1 + 1 == 2 end
JL
"$W" send "$T/ok.jl" > "$T/out" 2>&1; check "a passing snippet exits 0" 0 $?

cat > "$T/bad.jl" <<'JL'
using Test
@testset "fails" begin @test 1 + 1 == 3 end
JL
"$W" send "$T/bad.jl" > "$T/out" 2>&1; check "a FAILING snippet exits 1" 1 $?
"$W" send "$T/ok.jl" > /dev/null 2>&1; check "…and the next one is judged afresh" 0 $?

# Revise: an edit to a tracked file is live in the NEXT snippet, with no restart
printf 'module LKWarmProbe\nf() = 1\nend\n' > "$T/probe.jl"
printf 'Revise.includet(raw"%s")\nLKWarmProbe.f() == 1 || error("stale")\n' "$T/probe.jl" > "$T/use1.jl"
"$W" send "$T/use1.jl" > "$T/out" 2>&1; check "a tracked file loads" 0 $?
sleep 1                                          # a new mtime for the file watcher
printf 'module LKWarmProbe\nf() = 2\nend\n' > "$T/probe.jl"
echo 'LKWarmProbe.f() == 2 || error("STALE: the edit was not revised")' > "$T/use2.jl"
"$W" send "$T/use2.jl" > "$T/out" 2>&1; check "an edit is revised before the next snippet" 0 $?
# (a same-signature redefinition is logged as a method DELETION plus its replacement, so any
# non-zero action count is the evidence — measured through the lane itself)
has "…and Revise's audit trail reports it" "$T/out" "revised: \([1-9][0-9]* eval\|0 eval(s), [1-9]\)" 1

# what Revise cannot propagate — a macro, a @generated function, a type alias — is detected, so the
# daemon re-evaluates the whole module; plain methods and value constants are not
printf 'macro m(x)\n    x\nend\n' > "$T/c_macro.jl"
printf '@generated g(x) = :(x)\n' > "$T/c_gen.jl"
printf 'const Clause{T} = clause{T, definition{T}}\n' > "$T/c_alias.jl"
printf 'f(x) = x + 1\nconst N = 3\nconst S = "a{b}"\n' > "$T/c_plain.jl"
cat > "$T/cls.jl" <<JL
Main._needs_module_revise(raw"$T/c_macro.jl") || error("a macro was not detected")
Main._needs_module_revise(raw"$T/c_gen.jl") || error("@generated was not detected")
Main._needs_module_revise(raw"$T/c_alias.jl") || error("a type alias was not detected")
Main._needs_module_revise(raw"$T/c_plain.jl") && error("plain methods and constants were flagged")
JL
"$W" send "$T/cls.jl" > "$T/out" 2>&1; check "macros, @generated and aliases force a module revise" 0 $?

# a FAILED revision refuses the snippet: it must not run at all
sleep 1
printf 'module LKWarmProbe\nf() = (\nend\n' > "$T/probe.jl"
echo 'println("SNIPPET RAN")' > "$T/ran.jl"
"$W" send "$T/ran.jl" > "$T/out" 2>&1; check "a failed revision exits 1" 1 $?
has "…says REVISE FAILED" "$T/out" "REVISE FAILED" 1
has "…and the snippet did NOT run" "$T/out" "SNIPPET RAN" 0
sleep 1
printf 'module LKWarmProbe\nf() = 3\nend\n' > "$T/probe.jl"
echo 'LKWarmProbe.f() == 3 || error("stale after the fix")' > "$T/use3.jl"
"$W" send "$T/use3.jl" > "$T/out" 2>&1; check "once fixed, the next snippet runs fresh" 0 $?

# `file`: a real term-generic test file runs on EVERY implementation, as the suite runs it
"$W" file test/core_lang/test_sort.jl > "$T/out" 2>&1; check "file: a passing test file exits 0" 0 $?
for impl in reference alt alt_interned; do
    has "file: …ran on [$impl]" "$T/out" "test_sort.jl \[$impl\]" 1
done
mkdir -p "$T/core_lang"
cat > "$T/core_lang/test_wfail.jl" <<'JL'
using Test, LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
@testset "wfail" begin @test kind(lk_sym(lk_term_type(Int64), :a)) === VAR end
JL
cp "$ROOT/test/term_under_test.jl" "$T/term_under_test.jl"
mkdir -p "$T/core_lang" && cp "$ROOT/test/core_lang/alt_term.jl" "$T/core_lang/alt_term.jl"
"$W" file "$T/core_lang/test_wfail.jl" > "$T/out" 2>&1; check "file: a FAILING test file exits 1" 1 $?

# THE LANE LOCK (2026-10-07): a RUN (preflight, evidence, `locked CMD`) holds the lane for its WHOLE
# run; its own calls pass, from subshells too, and anyone else's are REFUSED (exit 5) — a probe
# between a preflight's steps would change the daemon under it.
_wait_owner() {     # _wait_owner PID — until the lane's owner is PID (at most 30 s)
    for _ in $(seq 1 150); do
        [ "$(cat "$ROOT/.warm/run.owner" 2>/dev/null)" = "$1" ] && return 0
        sleep 0.2
    done
    return 1
}
"$W" locked sleep 20 > /dev/null 2>&1 &
holder=$!
_wait_owner "$holder"; check "lane: a run takes it" 0 $?
"$W" send "$T/ok.jl" > "$T/out" 2>&1; check "lane: a probe while a run holds it is REFUSED (exit 5)" 5 $?
has "…saying so" "$T/out" "REFUSED" 1
WARM_LOCK_OWNER=99999 "$W" send "$T/ok.jl" > "$T/out" 2>&1
check "lane: …and a forged owner marker bypasses nothing" 5 $?
WARM_RUN_LOCK_WAIT_S=2 "$W" locked true > "$T/out" 2>&1; check "lane: a second run is REFUSED too" 5 $?
wait "$holder"
"$W" send "$T/ok.jl" > "$T/out" 2>&1; check "lane: once the run ends, a probe runs" 0 $?
"$W" locked bash -c '"$0" send "$1" && ( "$0" send "$1" )' "$W" "$T/ok.jl" > "$T/out" 2>&1
check "lane: inside a run its own sends pass, from a subshell too (no self-deadlock)" 0 $?
LOGICKERNEL_PREFLIGHT_FAULT=format-empty LOGICKERNEL_PREFLIGHT_POOL=0 "$W" preflight > "$T/pf" 2>&1 &
pf=$!
_wait_owner "$pf"; check "lane: a preflight takes it" 0 $?
"$W" send "$T/ok.jl" > "$T/out" 2>&1; check "lane: a probe mid-preflight is REFUSED (exit 5)" 5 $?
wait "$pf"; check "…and the preflight's verdict is its own (the planted fault: exit 1)" 1 $?
has "…NO VERDICT, as planted" "$T/pf" "preflight: NO VERDICT" 1

# THE SEND LOCK (2026-10-07): two concurrent senders each get their OWN verdict and output — without
# it, the second overwrote the first's snippet and the first waited for a run never made (R1d: a
# preflight step "passed" with an empty log). A short timeout makes a lost run FAIL, not hang.
printf 'sleep(3); println("A-OUT")\n' > "$T/la.jl"
printf 'println("B-OUT")\n' > "$T/lb.jl"
( WARM_TIMEOUT_S=90 "$W" send "$T/la.jl" > "$T/la.out" 2>&1; echo $? > "$T/la.rc" ) &
sleep 1
WARM_TIMEOUT_S=90 "$W" send "$T/lb.jl" > "$T/lb.out" 2>&1; check "lock: the second of two concurrent senders gets its verdict" 0 $?
wait
check "lock: …and so does the first" 0 "$(cat "$T/la.rc")"
has "…the first its own output" "$T/la.out" "A-OUT" 1
has "…the second its own output" "$T/lb.out" "B-OUT" 1
has "…and not the first's" "$T/lb.out" "A-OUT" 0

# FAIL CLOSED (2026-10-07, after R1d's false green: a step "passed" with an EMPTY log, its run never
# made): a step whose output is empty, or lacks its own end marker, is a FAILURE whatever its exit
# code — `file` exits 4 (NO VERDICT), and the preflight fails. Faults injected by the TEST SEAMS
# (LOGICKERNEL_WARM_FAULT, LOGICKERNEL_PREFLIGHT_FAULT) after a real, passing run.
for fault in empty cut; do
    LOGICKERNEL_WARM_FAULT=$fault "$W" file test/core_lang/test_sort.jl > "$T/out" 2>&1
    check "file: a passing run whose output is $fault is NO VERDICT (exit 4)" 4 $?
    has "…saying so" "$T/out" "NO VERDICT" 1
done
"$W" file test/core_lang/test_sort.jl > "$T/out" 2>&1; check "…and the same run, whole, passes" 0 $?
for fault in format-empty format-cut; do
    s=$(date +%s)
    LOGICKERNEL_PREFLIGHT_FAULT=$fault LOGICKERNEL_PREFLIGHT_POOL=0 "$W" preflight > "$T/pf" 2>&1
    check "preflight FAILS on a step log that is $fault" 1 $?
    has "…saying NO VERDICT" "$T/pf" "preflight: NO VERDICT" 1
    [ $(( $(date +%s) - s )) -lt 120 ]; check "…before the slow gate" 0 $?
done

_unless_main _rss_cases
_unless_main _noswipl_cases
echo 'println("ok")' > "$T/ok.jl"
_unless_main _struct_cases

# NO BACKTICK IN AN UNQUOTED HEREDOC (measured 2026-10-14): the snippets tools/warm.sh writes with
# `<<JL` expand `$ROOT`, so a backtick in their Julia text is COMMAND SUBSTITUTION. A comment naming
# `_checks_fresh` in backticks made expanding the snippet RUN that function, which expands the
# snippet again: a fork chain of 1558 processes before it was killed. Count them in every <<JL body.
_bt=$(awk '/<<JL$/{f=1; next} /^JL$/{f=0} f && /`/{n++} END{print n+0}' "$ROOT/tools/warm.sh")
check "no backtick inside an unquoted <<JL heredoc of tools/warm.sh (found $_bt)" 0 "$_bt"
_bt_fixture=$(printf 'cat > f <<JL\n# a `name` here\nJL\n' | awk '/<<JL$/{f=1; next} /^JL$/{f=0} f && /`/{n++} END{print n+0}')
check "…the count sees a planted backtick (the control)" 1 "$_bt_fixture"

# (user, 2026-10-16) an alternative type asked for a file that is not term-generic is REFUSED, never
# silently run on the reference type
"$W" file test/test_lint_globals.jl alt > "$T/ng" 2>&1; check "file: alt on a non-generic file is refused" 2 $?
has "…saying why" "$T/ng" "is not term-generic" 1

_unless_main _inventory_cases

_unless_main _workload_cases

# (user, 2026-10-16) `fmt` formats the changed .jl files IN PLACE (write mode): an untracked file
# written unformatted comes back Blue-formatted, and a second run rewrites nothing
_fm_probe="$ROOT/tools/zz_fmt_probe.jl"
printf 'f(x)=x+1\n' > "$_fm_probe"
"$W" fmt > "$T/fmt" 2>&1; check "fmt: exits 0" 0 $?
# (measured 2026-10-16: JuliaFormatter 2.14.0 keeps the source's spacing around `+`, cold and warm, under
# every style — `x+1` stays; a hand-written `x + 1` here failed two runs identically. Expected = measured.)
[ "$(cat "$_fm_probe")" = 'f(x) = x+1' ]; _fm_rc=$?; check "…and rewrote the changed file in place" 0 $_fm_rc
[ "$_fm_rc" -eq 0 ] || echo "       probe now: '$(cat "$_fm_probe")'; fmt said: $(tr '\n' '|' < "$T/fmt")"
has "…naming it" "$T/fmt" "fmt: formatted tools/zz_fmt_probe.jl" 1
"$W" fmt > "$T/fmt2" 2>&1; check "fmt: a second run exits 0" 0 $?
has "…and rewrites nothing" "$T/fmt2" "fmt: 0 file(s) rewritten" 1
rm -f "$_fm_probe"

_unless_main _guard_cases
_unless_main _lanes_cases
_unless_main _cap_cases
_unless_main _bgfiles_cases
_unless_main _gatebase_cases
_unless_main _srcmap_cases
_unless_main _bgbudget_cases

if [ "$MAIN_ONLY" = 1 ]; then echo "test_warm (main): $pass passed, $fail failed"
else echo "test_warm: $pass passed, $fail failed"; fi
[ "$fail" -eq 0 ]
