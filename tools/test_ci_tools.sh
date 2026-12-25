#!/usr/bin/env bash
# ORIGINAL: no swipl-devel counterpart — the tests of tools/ci_triage.sh, tools/battery_table.sh and
# tools/prepush.sh (audit D-0327 item 4). SAVED real answers only (tools/fixtures/ci/<run id>/: the jobs
# answer and the failed-step lines of the job logs of the runs below); a fake `curl` on PATH that fails the
# case when called, so no case reaches the network; a stub warm.sh and a throwaway git repository for prepush.
#
#   tools/test_ci_tools.sh          # exit 0 only if every case passes
#
# The runs (each fixture log starts with a header line naming its run id):
#   41357787404 P1 red (a stale pin: test_rules_swipl.jl:1559)     41364513951 gate/dstack-b7 red
#   41389618471 S2a red (the Tooling jobs)                         41385566338 S2a red (JET, type discipline)
#   41389662396 O1A2 battery (runaway C8/E5, survivors)            41389662918 SSU12 battery (one survivor)
#   41364514173 MOD3a battery, VOID (its Baseline failed)
# Both sides of every guard: a red run and a green one, a void battery and a clean one, a stop and a pass.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
W="$(mktemp -d "${TMPDIR:-/tmp}/ci_tools.XXXXXX")"
trap 'rm -rf "$W"' EXIT
pass=0 fail=0
ok() {   # ok NAME WANT GOT
    if [ "$2" = "$3" ]; then pass=$((pass + 1)); echo "  ok   $1"
    else fail=$((fail + 1)); echo "  FAIL $1: got '$3', want '$2'"; fi
}
# A here-string, not a pipe: with pipefail, `grep -q` ends at its first match and the writer of a long text then fails
# (SIGPIPE), so a match read as "no match" here and, worse, as "ok" in hasnt.
has() {   # has NAME TEXT PATTERN — TEXT is non-empty and matches the ERE
    if [ -n "$2" ] && grep -qE -- "$3" <<<"$2"; then pass=$((pass + 1)); echo "  ok   $1"
    else fail=$((fail + 1)); echo "  FAIL $1: no match for /$3/ in: $(printf '%s' "$2" | head -c 300 | tr '\n' '|')"; fi
}
hasnt() {   # hasnt NAME TEXT PATTERN — TEXT is non-empty and does NOT match
    if [ -n "$2" ] && ! grep -qE -- "$3" <<<"$2"; then pass=$((pass + 1)); echo "  ok   $1"
    else fail=$((fail + 1)); echo "  FAIL $1: unexpected /$3/ (or empty) in: $(printf '%s' "$2" | head -c 300 | tr '\n' '|')"; fi
}
same() {   # same NAME EXPECTED GOT — line by line, both sides non-empty, the first differing line named
    local name="$1" want="$2" got="$3" i=0 bad="" w g
    if [ -z "$want" ] || [ -z "$got" ]; then fail=$((fail + 1)); echo "  FAIL $name: an empty side"; return; fi
    local nw ng
    nw="$(printf '%s\n' "$want" | grep -c '')"
    ng="$(printf '%s\n' "$got" | grep -c '')"
    while IFS= read -r w; do
        i=$((i + 1))
        g="$(printf '%s\n' "$got" | sed -n "${i}p")"
        if [ "$w" != "$g" ]; then bad="line $i: got '$g', want '$w'"; break; fi
    done <<< "$want"
    if [ -z "$bad" ] && [ "$nw" != "$ng" ]; then bad="$ng lines, want $nw"; fi
    if [ -z "$bad" ]; then pass=$((pass + 1)); echo "  ok   $name ($nw lines)"
    else fail=$((fail + 1)); echo "  FAIL $name: $bad"; fi
}
nlines() { printf '%s\n' "$1" | grep -c ''; }

# no case may reach the network: curl and gh are fakes that leave a mark
mkdir -p "$W/bin"
cat > "$W/bin/curl" <<'EOF'
#!/usr/bin/env bash
echo "curl called" >> "$FAKE_NET_MARK"
exit 7
EOF
cp "$W/bin/curl" "$W/bin/gh"
chmod +x "$W/bin/curl" "$W/bin/gh"
export FAKE_NET_MARK="$W/net_mark"
export PATH="$W/bin:$PATH"
export LOGICKERNEL_CI_FIXTURE_DIR="$ROOT/tools/fixtures/ci"
TRIAGE="$ROOT/tools/ci_triage.sh"
BAT="$ROOT/tools/battery_table.sh"

# ---------------------------------------------------------------- the fixtures themselves
for run in 41357787404 41364513951 41389618471 41385566338 41389662396 41389662918 41364514173; do
    n="$(ls "$LOGICKERNEL_CI_FIXTURE_DIR/$run"/*.log 2> /dev/null | wc -l)"
    [ "$n" -ge 1 ] && ok "fixture $run: has job logs" 1 1 || ok "fixture $run: has job logs" ">=1" "$n"
    hdrs="$(for f in "$LOGICKERNEL_CI_FIXTURE_DIR/$run"/*.log; do sed -n 1p "$f"; done | grep -c "^# fixture: run $run ")"
    ok "fixture $run: every log carries the run id in its header" "$n" "$hdrs"
done
# a fixture log that .gitignore swallows is missing from a fresh checkout (CI found it): none may be ignored
nlog="$(find "$LOGICKERNEL_CI_FIXTURE_DIR" -name '*.log' | wc -l)"
nign="$(find "$LOGICKERNEL_CI_FIXTURE_DIR" -name '*.log' | git -C "$ROOT" check-ignore --stdin 2> /dev/null | wc -l)"
[ "$nlog" -gt 0 ] && ok "fixture logs: none is git-ignored ($nlog logs)" 0 "$nign" || ok "fixture logs exist" ">0" "$nlog"
secret="$(grep -rIlE 'gh[pousr]_[A-Za-z0-9]{20,}|github_pat_|Bearer [A-Za-z0-9._-]{20,}' "$LOGICKERNEL_CI_FIXTURE_DIR" | wc -l)"
ok "fixtures hold no token-looking text" 0 "$secret"
# the token guard can fail: a token-shaped string generated NOW (never stored) is caught by the same pattern,
# and the scan covers at least one file
mkdir -p "$W/leak"
printf 'x %s%s y\n' "ghp_" "$(printf 'a%.0s' $(seq 1 30))" > "$W/leak/f.log"
tokpat='gh[pousr]_[A-Za-z0-9]{20,}|github_pat_|Bearer [A-Za-z0-9._-]{20,}|[Aa]uthorization:'
ok "token guard: a planted token-shaped string is caught" 1 "$(grep -rIlE "$tokpat" "$W/leak" | wc -l)"
ok "token guard: the fixture scan covers files" ">0" "$([ "$(find "$LOGICKERNEL_CI_FIXTURE_DIR" -type f | wc -l)" -gt 0 ] && echo '>0' || echo 0)"
ok "fixtures hold no Authorization header text" 0 "$(grep -rIlE '[Aa]uthorization:' "$LOGICKERNEL_CI_FIXTURE_DIR" | wc -l)"
ansi="$(grep -rIlP '\x1b\[' "$LOGICKERNEL_CI_FIXTURE_DIR" | wc -l)"
ok "fixtures hold no ANSI colour code" 0 "$ansi"
big="$(find "$LOGICKERNEL_CI_FIXTURE_DIR" -type f -size +300k | wc -l)"
ok "no fixture is over 300 KB" 0 "$big"

# ---------------------------------------------------------------- ci_triage.sh
out="$("$TRIAGE" 41357787404)"; rc=$?
ok "triage P1: exit 1 (a job failed)" 1 "$rc"
same "triage P1 (a stale pin), line by line" "$(cat <<'EOF'
ci_triage: run 41357787404  Evidence (three term types)  gate/p1b  374cddf: 7 of 18 jobs not green
failed jobs: alt_interned · files 1/2; alt · files 1/2; reference · files 1/2; alt_interned; reference; alt; Verdict table
first ##[error]: Process completed with exit code 1.  [alt_interned · files 1/2, alt · files 1/2, reference · files 1/2]
first ##[error]: FAIL: alt_interned_g1: the job did not pass  [alt_interned]
first ##[error]: FAIL: reference_g1: the job did not pass  [reference]
first ##[error]: 2 more distinct lines in the other jobs
distinct failing tests: 2
 1. [Test Failed] test/core_lang/test_rules_swipl.jl:1559  the inline compilers' fall-back calls answer as swipl does (V6b2)
      Expression: LK.PL_next_solution(gd, ld, qid) == LK.PL_S_EXCEPTION
      Evaluated: 2 == -1
      in: alt_interned · files 1/2, alt · files 1/2, reference · files 1/2
 2. [Error During Test] test/core_lang/test_rules_swipl.jl:1519  the inline compilers' fall-back calls answer as swipl does (V6b2)
      Error: slot word 0x0000000000000000: a slot read before it was written, or a word that is no slot word
      in: alt_interned · files 1/2, alt · files 1/2, reference · files 1/2
EOF
)" "$out"
out="$("$TRIAGE" 41364513951)"; rc=$?
ok "triage dstack-b7: exit 1" 1 "$rc"
same "triage dstack-b7, line by line" "$(cat <<'EOF'
ci_triage: run 41364513951  CI  gate/dstack-b7  7408ccc: 4 of 15 jobs not green
failed jobs: Julia 1 · files 3/3; Julia min · files 3/3; Julia min - ubuntu-24.04; Julia 1 - ubuntu-24.04
first ##[error]: Process completed with exit code 1.  [Julia 1 · files 3/3, Julia min · files 3/3]
first ##[error]: FAIL: julia-min_g3: the job did not pass  [Julia min - ubuntu-24.04]
first ##[error]: FAIL: julia-1_g3: the job did not pass  [Julia 1 - ubuntu-24.04]
distinct failing tests: 2
 1. [Test Failed] test/compile/test_ssu_compile_swipl.jl:585  KNOWN DIFFERENCE: a clause for ','/2 (a05, k01) — the kernel's answer pinned, swipl's beside it
      Expression: kl == ["ok", kernel_line]
      Evaluated: ["ok", "t_a05 c[116,95,97,48,53]/1(c[112,101,114,109,105,115,115,105,111,110,95,101,114,114,111,114]/3(a[109,111,100,105,102,121],a[115,116,97,116,105,99,95,11…
      in: Julia 1 · files 3/3, Julia min · files 3/3
 2. [Test Failed] test/files/test_qlf_swipl.jl:448  compileFileList and the boot entry (up to -c; the state after)
      Expression: _ql_list_atoms(kl[2]) == ["additional"]
      Evaluated: ["autoload_off", "additional"] == ["additional"]
      in: Julia 1 · files 3/3, Julia min · files 3/3
EOF
)" "$out"
out="$("$TRIAGE" 41389618471)"; rc=$?
ok "triage S2a Tooling: exit 1" 1 "$rc"
same "triage S2a Tooling jobs, line by line" "$(cat <<'EOF'
ci_triage: run 41389618471  CI  gate/s2a2  b36a947: 4 of 15 jobs not green
failed jobs: Tooling · stale; Tooling · fast; Tooling · main; Tooling suites (warm lane, evidence, oracle cache)
first ##[error]: Process completed with exit code 1.  [Tooling · stale, Tooling · fast, Tooling · main]
first ##[error]: FAIL: shard main: 3 case(s) failed; shard stale: 2 case(s) failed; shard fast: 2 case(s) failed; the shards passed 323 cases, the whole run passes 33…  [Tooling suites (warm lane, evidence, oracle cache)]
distinct failing tests: 8
 1. [FAIL] stale: a daemon-only method restarts the daemon, and the rerun PASSES: exit 1, want 0  [Tooling · stale]
 2. [FAIL] …and the rerun passed: exit 0, want 1  [Tooling · stale]
 3. [FAIL] the pre-check passes on the restored tree: exit 1, want 0  [Tooling · fast]
 4. [FAIL] …and a second run takes under a minute (warm: seconds): exit 1, want 0  [Tooling · fast]
 5. [FAIL] preflight passes on the tree as it is: exit 1, want 0  [Tooling · main]
 6. [JET-test failed] JETBase.jl:1382  | pre-check: JET report_package
      analysed 1: (no Expression line)
      in: Tooling · main
 7. [FAIL] …reaching the static-analysis gate (stubbed here: the tooling seam): exit 0, want 1  [Tooling · main]
 8. [FAIL] …after a REAL fast static pre-check: exit 0, want 1  [Tooling · main]
EOF
)" "$out"
out="$("$TRIAGE" 41385566338)"; rc=$?
ok "triage S2a JET run: exit 1" 1 "$rc"
same "triage S2a JET and type discipline, line by line" "$(cat <<'EOF'
ci_triage: run 41385566338  Evidence (three term types)  gate/s2a2  5aaf169: 11 of 18 jobs not green
failed jobs: static analysis 7/8; static analysis 1/8; reference · files 1/2; static analysis 4/8; static analysis 5/8; static analysis 2/8; static analysis 6/8; static analysis 8/8; static analysis 3/8; reference; Verdict table
first ##[error]: Process completed with exit code 1.  [static analysis 7/8, static analysis 1/8, reference · files 1/2 +6]
first ##[error]: FAIL: reference_g1: the job did not pass  [reference]
first ##[error]: FAIL: reference_g1: the job did not pass; sa_1: the job did not pass; sa_2: the job did not pass; sa_3: the job did not pass; sa_4: the job did not p…  [Verdict table]
distinct failing tests: 4
 1. [JET-test failed] JETBase.jl:1382  JET: zero runtime dispatch on every manifest entry (this shard's)
      analysed 14: _call_stream_property; _fcall_va; boot_from_source!; call_internal_det_foreign; compileFile; discardForeignFrame; pl_dstream_properties2_va; pl_dstream_property2_va; pl_dstreams_properties2_va; query…
      in: static analysis 7/8, static analysis 1/8, static analysis 4/8, static analysis 5/8, static analysis 2/8, static analysis 6/8, static analysis 8/8, static analysis 3/8
 2. [Test Failed] test/test_type_discipline.jl:136  no abstractly typed struct field in LogicKernel
      Expression: isempty(bad)
      Evaluated: isempty(["sprop.fn::Function"])
      in: reference · files 1/2
 3. [JET-test failed] JETBase.jl:1382  JET: no errors anywhere in the package (report_package)
      analysed 1: LogicKernel
      in: static analysis 2/8
 4. [Test Failed] test/static_analysis_body.jl:134  the dispatch check's skips lose nothing
      Expression: length(DISPATCH_MANIFEST) == length(unique(DISPATCH_MANIFEST))
      Evaluated: 3248 == 3245
      in: static analysis 3/8
EOF
)" "$out"
ok "triage JET run: 8 shards' failures are 4 DISTINCT tests, in <= 40 lines" "4" "$(printf '%s\n' "$out" | grep -c '^ *[0-9]*\. \[')"
[ "$(nlines "$out")" -le 40 ] && ok "triage: at most 40 lines" ok ok || ok "triage: at most 40 lines" ok "$(nlines "$out") lines"
hasnt "triage: no ANSI escape in the output" "$out" $'\x1b'
# a green run: nothing to triage, exit 0 (the guard can pass)
mkdir -p "$W/fx/777"
cat > "$W/fx/777/jobs_1.json" <<'EOF'
{"total_count":2,"jobs":[{"id":1,"name":"a","status":"completed","conclusion":"success","workflow_name":"CI","head_branch":"gate/x","head_sha":"0123456789abcdef0123456789abcdef01234567"},
{"id":2,"name":"b","status":"completed","conclusion":"skipped","workflow_name":"CI","head_branch":"gate/x","head_sha":"0123456789abcdef0123456789abcdef01234567"}]}
EOF
out="$(LOGICKERNEL_CI_FIXTURE_DIR="$W/fx" "$TRIAGE" 777)"; rc=$?
ok "triage green run: exit 0" 0 "$rc"
same "triage green run: says so" "ci_triage: run 777  CI  gate/x  0123456: 0 of 2 jobs not green
no failed job (still running, or green)" "$out"
# a failed job whose log cannot be read is named, not skipped
cat > "$W/fx/777/jobs_1.json" <<'EOF'
{"total_count":1,"jobs":[{"id":9,"name":"lost","status":"completed","conclusion":"failure","workflow_name":"CI","head_branch":"gate/x","head_sha":"0123456789abcdef0123456789abcdef01234567"}]}
EOF
out="$(LOGICKERNEL_CI_FIXTURE_DIR="$W/fx" "$TRIAGE" 777)"; rc=$?
ok "triage unreadable log: exit 1" 1 "$rc"
has "triage unreadable log: named" "$out" 'first ##\[error\]: \(log not readable\)  \[lost\]'
# an unknown run is "unreadable" (2), a bad argument is usage (64)
out="$(LOGICKERNEL_CI_FIXTURE_DIR="$W/fx" "$TRIAGE" 888)"; rc=$?
ok "triage unknown run: exit 2" 2 "$rc"
has "triage unknown run: message" "$out" 'run 888: no jobs read'
out="$("$TRIAGE" abc 2>&1)"; rc=$?
ok "triage bad argument: exit 64" 64 "$rc"
out="$("$TRIAGE" 2>&1)"; rc=$?
ok "triage no argument: exit 64" 64 "$rc"
# pagination: a first page of 100 reads the second
python3 -I - "$W/fx" << 'PY'
import json, os, sys
d = sys.argv[1] + "/778"
os.makedirs(d, exist_ok=True)
def job(i, c):
    return {"id": i, "name": "j%d" % i, "status": "completed", "conclusion": c, "workflow_name": "CI", "head_branch": "b", "head_sha": "a" * 40}
json.dump({"total_count": 101, "jobs": [job(i, "success") for i in range(1, 101)]}, open(d + "/jobs_1.json", "w"))
json.dump({"total_count": 101, "jobs": [job(101, "failure")]}, open(d + "/jobs_2.json", "w"))
open(d + "/101.log", "w").write("2026-01-01T00:00:00.0000000Z x: Test Failed at /home/runner/work/LogicKernel/LogicKernel/test/a.jl:5\n2026-01-01T00:00:00.0000001Z   Expression: 1 == 2\n2026-01-01T00:00:00.0000002Z    Evaluated: 1 == 2\n2026-01-01T00:00:00.0000003Z ##[error]Process completed with exit code 1.\n")
PY
out="$(LOGICKERNEL_CI_FIXTURE_DIR="$W/fx" "$TRIAGE" 778)"; rc=$?
ok "triage page 2: the job on it is found (exit 1)" 1 "$rc"
same "triage page 2, line by line" "ci_triage: run 778  CI  b  aaaaaaa: 1 of 101 jobs not green
failed jobs: j101
first ##[error]: Process completed with exit code 1.  [j101]
distinct failing tests: 1
 1. [Test Failed] test/a.jl:5  x
      Expression: 1 == 2
      Evaluated: 1 == 2
      in: j101" "$out"

# ---------------------------------------------------------------- battery_table.sh
out="$("$BAT" 41389662396)"; rc=$?
ok "battery O1A2: exit 1 (survivors, a declared equivalent, no verdict)" 1 "$rc"
same "battery O1A2 (runaway C8/E5), line by line" "$(cat <<'EOF'
battery_table: run 41389662396  Mutation battery  mutants/O1A2
baseline: green, 2475 s
131 mutants: caught 120, SURVIVED 8, EQUIVALENT (declared) 1, NO VERDICT 2
121 of 131 decided; blocking: O1A-A1, O1A-A5, O1A-A6, O1A-C8, O1A-D7, O1A-E5, O1A-I2, O1A-I21, O1A-J6, O1A-K4
SURVIVED  O1A-A1  outchr stores a code point above 0x7f as one byte when rubber is pending: emit_rubber decodes garbage (KILL f…
SURVIVED  O1A-A5  outstring buffers `len` characters as one: a later fill point is placed wrongly (KILL f52, f61)
SURVIVED  O1A-A6  outstring does not advance the column over the bytes (KILL f50, f54)
SURVIVED  O1A-D7  ~Ns does not cut a Latin-1 text to N characters (KILL f79)
SURVIVED  O1A-I2  formatFloat's default for h is 6 digits (KILL f33)
SURVIVED  O1A-I21  a rational ~Ne does not correct the exponent of an exact power of ten (KILL f39, f95)
SURVIVED  O1A-J6  the double path's ~g prints the fixed form with a digit too many (KILL f32)
SURVIVED  O1A-K4  a call-back that wrote straight to the stream leaves the current output on the format stream (KILL f65, f66)
EQUIVALENT O1A-C6  the guard `here < flen` of the backquote argument (c is the character at `here`, so it holds whenever c is a backquote) — declared equivalent, pending audit: src/os/pl-fmt.jl:485 (do_format's `elseif c == Int('`') && here < flen`) — read, not run: c is `get_chr_from_text(fmt, here)` (the line befor…
NO VERDICT O1A-C8  a numeric argument past `int` is not refused: the kernel's raise of f…  | job: Process completed with exit code 143.
NO VERDICT O1A-E5  ~1r is a valid radix (KILL e06)  | job: Process completed with exit code 143.
EOF
)" "$out"
[ "$(nlines "$out")" -le 60 ] && ok "battery O1A2: at most 60 lines" ok ok || ok "battery O1A2: at most 60 lines" ok "$(nlines "$out") lines"
has "battery O1A2: the runaway's last error line is shown" "$out" 'NO VERDICT O1A-C8 .*job: Process completed with exit code 143\.'
ok "battery O1A2: the declared equivalent's argument is cut at 300 characters" 1 "$(printf '%s\n' "$out" | grep -c '^EQUIVALENT O1A-C6 .\{200,311\}…$')"
out="$("$BAT" 41389662918)"; rc=$?
ok "battery SSU12: exit 1 (one survivor)" 1 "$rc"
same "battery SSU12, line by line" "$(cat <<'EOF'
battery_table: run 41389662918  Mutation battery  mutants/SSU12
baseline: green, 68 s
28 mutants: caught 27, SURVIVED 1, EQUIVALENT (declared) 0, NO VERDICT 0
27 of 28 decided; blocking: SSU1-T1
SURVIVED  SSU1-T1  retract/1 without the CLAUSE_SSU_FLAGS test: `retract((F => true))` removes the fact F (KILL a22, a23, a24)
EOF
)" "$out"
out="$("$BAT" 41364514173)"; rc=$?
ok "battery MOD3a (void): exit 2" 2 "$rc"
same "battery MOD3a: VOID and stop, line by line" "$(cat <<'EOF'
battery_table: run 41364514173  Mutation battery  mutants/MOD3a
VOID: baseline failed (job 125021793389, conclusion failure): Process completed with exit code 1. (the line before: baseline exit 1)
no verdict of this run counts; fix the unmutated tree and run the battery again
EOF
)" "$out"
hasnt "battery MOD3a: no mutant verdict is printed after VOID" "$out" 'caught|SURVIVED  '
# a clean battery: every mutant caught, exit 0 (the guard can pass); both jobs success
mkdir -p "$W/fx/801"
cat > "$W/fx/801/jobs_1.json" <<'EOF'
{"total_count":4,"jobs":[
{"id":11,"name":"Plan","status":"completed","conclusion":"success","workflow_name":"Mutation battery","head_branch":"mutants/Z","head_sha":"b"},
{"id":12,"name":"Baseline (unmutated)","status":"completed","conclusion":"success","workflow_name":"Mutation battery","head_branch":"mutants/Z","head_sha":"b"},
{"id":13,"name":"Z-1","status":"completed","conclusion":"success","workflow_name":"Mutation battery","head_branch":"mutants/Z","head_sha":"b"},
{"id":14,"name":"Verdict table","status":"completed","conclusion":"success","workflow_name":"Mutation battery","head_branch":"mutants/Z","head_sha":"b"}]}
EOF
cat > "$W/fx/801/14.log" <<'EOF'
2026-01-01T00:00:00.0000000Z ## Mutation battery — tools/mutants/Z.py
2026-01-01T00:00:00.0000001Z Baseline (unmutated targets): **green**, 12 s
2026-01-01T00:00:00.0000002Z | mutant | verdict | time | what it breaks | first failing test line |
2026-01-01T00:00:00.0000003Z |---|---|---|---|---|
2026-01-01T00:00:00.0000004Z | Z-1 | caught | 5 s | a thing (KILL t1) | t: Test Failed at test/t.jl:3 |
2026-01-01T00:00:00.0000005Z | Z-2 | caught | 6 s | another (KILL t2) | t: Test Failed at test/t.jl:4 |
2026-01-01T00:00:00.0000006Z **2 of 2 decided; blocking: none**
EOF
out="$(LOGICKERNEL_CI_FIXTURE_DIR="$W/fx" "$BAT" 801)"; rc=$?
ok "battery clean: exit 0" 0 "$rc"
same "battery clean, line by line" "battery_table: run 801  Mutation battery  mutants/Z
baseline: green, 12 s
2 mutants: caught 2, SURVIVED 0, EQUIVALENT (declared) 0, NO VERDICT 0
2 of 2 decided; blocking: none" "$out"
# the same run with a survivor, or a declared equivalent, in an all-success run: exit 1 each (the guard can fail
# on the table alone, not only through the verdict job's conclusion)
for kind in "SURVIVED" "EQUIVALENT (declared)"; do
    case "$kind" in SURVIVED) n=1;; *) n=2;; esac
    mkdir -p "$W/fx/802$n"
    cp "$W/fx/801/jobs_1.json" "$W/fx/802$n/jobs_1.json"
    sed "s/| Z-2 | caught |/| Z-2 | $kind |/" "$W/fx/801/14.log" > "$W/fx/802$n/14.log"
    out="$(LOGICKERNEL_CI_FIXTURE_DIR="$W/fx" "$BAT" "802$n")"; rc=$?
    ok "battery $kind in an all-success run: exit 1" 1 "$rc"
    has "battery $kind: counted" "$out" "$(printf '%s' "$kind" | cut -c1-4)"
done
# a battery still running: pending (3), never a verdict
sed -i 's/"id":12,"name":"Baseline (unmutated)","status":"completed","conclusion":"success"/"id":12,"name":"Baseline (unmutated)","status":"in_progress","conclusion":null/' "$W/fx/801/jobs_1.json"
out="$(LOGICKERNEL_CI_FIXTURE_DIR="$W/fx" "$BAT" 801)"; rc=$?
ok "battery pending baseline: exit 3" 3 "$rc"
has "battery pending baseline: says PENDING" "$out" 'PENDING: the Baseline job is in_progress'
# a run that is no battery
out="$(LOGICKERNEL_CI_FIXTURE_DIR="$LOGICKERNEL_CI_FIXTURE_DIR" "$BAT" 41357787404)"; rc=$?
ok "battery on a CI run (no Baseline job): exit 2" 2 "$rc"
has "battery on a CI run: says so" "$out" 'no Baseline job in this run'
out="$("$BAT" x1 2>&1)"; rc=$?
ok "battery bad argument: exit 64" 64 "$rc"

# ---------------------------------------------------------------- no network, no secret
ok "no case called curl or gh" "none" "$([ -e "$FAKE_NET_MARK" ] && echo called || echo none)"

# ---------------------------------------------------------------- prepush.sh (stub warm.sh, throwaway repository)
PRE="$ROOT/tools/prepush.sh"
idt=(GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t.invalid)
mkrepo() {   # mkrepo DIR — a repository whose origin/main is the base commit
    local R="$1" c
    mkdir -p "$R/src" "$R/test"
    git init -q -b main "$R"
    printf 'f(x) = x\n' > "$R/src/a.jl"
    printf '# KNOWN DIFFERENCE: foo/2 is interim\n@test true\n' > "$R/test/t.jl"
    git -C "$R" add -A
    c="$(env "${idt[@]}" git -C "$R" commit-tree "$(git -C "$R" write-tree)" -m base)"
    git -C "$R" update-ref refs/heads/main "$c"
    git -C "$R" update-ref refs/remotes/origin/main "$c"
    git -C "$R" reset -q --hard main
}
commit() {   # commit DIR MESSAGE — everything staged becomes one commit on main
    local R="$1" c
    git -C "$R" add -A
    c="$(env "${idt[@]}" git -C "$R" commit-tree "$(git -C "$R" write-tree)" -p HEAD -m "$2")"
    git -C "$R" update-ref refs/heads/main "$c"
    git -C "$R" reset -q --hard main
}
cat > "$W/warm_stub.sh" <<'EOF'
#!/usr/bin/env bash
# stands for tools/warm.sh: records its calls; STUB_DOWN, STUB_FAIL (a subcommand), STUB_REWRITE (a subcommand
# that rewrites a tracked file) steer it
echo "$*" >> "$STUB_LOG"
[ "$1" = status ] && { [ "${STUB_DOWN:-}" = 1 ] && exit 3; echo "warm lane: running (stub)"; exit 0; }
[ "${STUB_FAIL:-}" = "$1" ] && { echo "stub: $1 failed: something specific"; exit 1; }
[ "${STUB_REWRITE:-}" = "$1" ] && printf 'rewritten by %s\n' "$1" >> "$STUB_REPO/src/a.jl"
exit 0
EOF
chmod +x "$W/warm_stub.sh"
cat > "$W/scan_stub.sh" <<'EOF'
#!/usr/bin/env bash
# stands for tools/secret_scan.sh: records its calls; STUB_SCAN_RC is the exit status of a scan (not of --check),
# STUB_SCAN_DOWN=1 makes --check fail
echo "scan $*" >> "$STUB_SCAN_LOG"
if [ "$1" = --check ]; then [ "${STUB_SCAN_DOWN:-}" = 1 ] && { echo "stub: gitleaks not installed"; exit 3; }; exit 0; fi
[ "${STUB_SCAN_RC:-0}" != 0 ] && { echo "stub: FINDING in $1"; exit "$STUB_SCAN_RC"; }
echo "stub: scan clean"
EOF
chmod +x "$W/scan_stub.sh"
R="$W/repo"
mkrepo "$R"
printf 'f(x) = x\ng(x) = x # registers foo/2\n' > "$R/src/a.jl"
commit "$R" "ADDED: g"
export STUB_LOG="$W/stub.log" STUB_SCAN_LOG="$W/scan.log" STUB_REPO="$R"
runpre() { : > "$STUB_LOG"; : > "$STUB_SCAN_LOG"; LOGICKERNEL_PREPUSH_WARM="$W/warm_stub.sh" LOGICKERNEL_PREPUSH_SECRETS="$W/scan_stub.sh" LOGICKERNEL_PREPUSH_REPO="$R" "$PRE" "$@" 2>&1; }
out="$(runpre S1)"; rc=$?
ok "prepush all passing: exit 0" 0 "$rc"
same "prepush: the stub saw the steps in the playbook order" "status
inventory
fmt
check
file test/static_analysis_fast.jl" "$(cat "$STUB_LOG")"
has "prepush: ALL PASSED line" "$out" '^prepush: ALL PASSED for S1 at [0-9a-f]{7} \(1 commit\(s\) over origin/main\)'
has "prepush: the stale-pin hunt lists the hit naming a name the diff adds" "$out" 'test/t.jl:1:# KNOWN DIFFERENCE: foo/2 is interim'
has "prepush: next command, ls-remote first" "$out" 'git ls-remote origin refs/heads/gate/S1'
has "prepush: next command, rename and bare push" "$out" 'git branch -m .* gate/S1 && git push -u origin gate/S1'
hasnt "prepush: never --no-verify, never force" "$out" '\-\-no-verify|\-\-force'
# the secret scan (audit D-0340): checked at step 0, run last over the merge-base range, a finding stops with exit 1
ok "prepush: the scanner was checked, then asked for origin/main..HEAD" "scan --check
scan origin/main..HEAD" "$(cat "$STUB_SCAN_LOG")"
has "prepush: the scan's result line is shown" "$out" 'stub: scan clean'
out="$(STUB_SCAN_RC=1 runpre S1)"; rc=$?
ok "prepush a finding: exit 1" 1 "$rc"
has "prepush a finding: named, and says not to allowlist it" "$out" '^prepush: FAILED at secret scan'
has "prepush a finding: its report is shown" "$out" 'stub: FINDING in origin/main\.\.HEAD'
has "prepush a finding: the instruction" "$out" 'do NOT allowlist or ignore'
hasnt "prepush a finding: no ALL PASSED" "$out" '^prepush: ALL PASSED'
out="$(STUB_SCAN_RC=2 runpre S1)"; rc=$?
ok "prepush a scan that itself failed: exit 1 (fails closed)" 1 "$rc"
out="$(STUB_SCAN_DOWN=1 runpre S1)"; rc=$?
ok "prepush scanner not installed: exit 3" 3 "$rc"
has "prepush scanner not installed: says nothing was run" "$out" 'secret scanner is not ready; nothing was run'
ok "prepush scanner not installed: no warm step ran after status" "status" "$(cat "$STUB_LOG")"
# the warm lane is down: loud, exit 3, nothing run
out="$(STUB_DOWN=1 runpre S1)"; rc=$?
ok "prepush warm lane down: exit 3" 3 "$rc"
has "prepush warm lane down: says so and how to start it" "$out" 'NOT up; nothing was run'
ok "prepush warm lane down: only status was asked" "status" "$(cat "$STUB_LOG")"
# a failing step stops there and is named; later steps are not run
out="$(STUB_FAIL=check runpre S1)"; rc=$?
ok "prepush check fails: exit 1" 1 "$rc"
has "prepush check fails: named" "$out" '^prepush: FAILED at check'
has "prepush check fails: its output is shown" "$out" 'stub: check failed: something specific'
ok "prepush check fails: the static pre-check did not run" "status
inventory
fmt
check" "$(cat "$STUB_LOG")"
out="$(STUB_FAIL=file runpre S1)"; rc=$?
ok "prepush static pre-check fails: exit 1" 1 "$rc"
has "prepush static pre-check fails: named" "$out" '^prepush: FAILED at static'
# fmt rewrites a tracked file: stop, say to commit it
out="$(STUB_REWRITE=fmt runpre S1)"; rc=$?
ok "prepush fmt rewrote a file: exit 1" 1 "$rc"
has "prepush fmt rewrote a file: named" "$out" '^prepush: FAILED at fmt'
has "prepush fmt rewrote a file: the file is listed" "$out" 'M src/a.jl'
git -C "$R" reset -q --hard main
out="$(STUB_REWRITE=inventory runpre S1)"; rc=$?
ok "prepush inventory rewrote a file: exit 1" 1 "$rc"
has "prepush inventory rewrote a file: named" "$out" '^prepush: FAILED at inventory'
git -C "$R" reset -q --hard main
# a dirty tree and an untracked file stop it before any step
printf 'x\n' >> "$R/src/a.jl"
out="$(runpre S1)"; rc=$?
ok "prepush dirty tree: exit 1" 1 "$rc"
has "prepush dirty tree: named" "$out" '^prepush: FAILED at 0 clean tree'
ok "prepush dirty tree: no warm step ran" "status" "$(cat "$STUB_LOG")"
git -C "$R" reset -q --hard main
printf 'x\n' > "$R/src/new.jl"
out="$(runpre S1)"; rc=$?
ok "prepush untracked file: exit 1" 1 "$rc"
has "prepush untracked file: listed" "$out" 'src/new.jl'
rm -f "$R/src/new.jl"
# the D-0164 term grep: an added line, then a commit message (assembled so this file does not match itself)
term='cra''sh'
printf 'h(x) = x # this %s the process\n' "$term" >> "$R/src/a.jl"
commit "$R" "ADDED: h"
out="$(runpre S1)"; rc=$?
ok "prepush D-0164 term in the diff: exit 1" 1 "$rc"
has "prepush D-0164 term in the diff: named" "$out" '^prepush: FAILED at D-0164 term grep'
has "prepush D-0164 term in the diff: the line is shown" "$out" "this $term the process"
mkrepo "$W/repo2"
R="$W/repo2"; STUB_REPO="$R"
printf 'k(x) = x\n' >> "$R/src/a.jl"
commit "$R" "ADDED: k, the $term of the old path"
out="$(runpre S2)"; rc=$?
ok "prepush D-0164 term in a commit message: exit 1" 1 "$rc"
has "prepush D-0164 term in a message: named" "$out" '^prepush: FAILED at D-0164 term grep'
# no step, no name: usage
out="$("$PRE" 2>&1)"; rc=$?
ok "prepush without a step: exit 64" 64 "$rc"
# the script itself: no gate marker, no hook bypass, no push
body="$(grep -v '^ *#' "$PRE")"
hasnt "prepush code: no --no-verify" "$body" '\-\-no-verify'
hasnt "prepush code: executes no push" "$body" '^ *(git|command git) push'
hasnt "prepush code: no marker file is written" "$body" 'marker'

# ---------------------------------------------------------------- ci_api.sh and the token (audit D-0338 item 3)
# A fake git (credential fill answers a token made up NOW) and a fake curl that records argv, stdin, and
# writes a log: the token reaches curl on stdin only, never in argv, the output, a file left behind.
mkdir -p "$W/tokbin" "$W/tmpd"
FAKETOK="tk$(printf 'q%.0s' $(seq 1 24))"
REALGIT="$(command -v git)"
cat > "$W/tokbin/git" <<EOF
#!/usr/bin/env bash
case "\$*" in
    *credential*) printf 'protocol=https\nhost=github.com\nusername=u\npassword=$FAKETOK\n';;
    *) exec "$REALGIT" "\$@";;
esac
EOF
cat > "$W/tokbin/curl" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$TOK_ARGV"
cat >> "$TOK_STDIN"
out=""; while [ $# -gt 0 ]; do [ "$1" = -o ] && out="$2"; shift; done
[ -n "$out" ] && printf 'a log line\n' > "$out"
printf '200'
EOF
chmod +x "$W/tokbin/git" "$W/tokbin/curl"
: > "$W/tok_argv"; : > "$W/tok_stdin"
got="$(env -u LOGICKERNEL_CI_FIXTURE_DIR PATH="$W/tokbin:$PATH" TMPDIR="$W/tmpd" TOK_ARGV="$W/tok_argv" TOK_STDIN="$W/tok_stdin" ROOT="$ROOT" \
    bash -c '. "$ROOT/tools/ci_api.sh"; ci_job_log 123 777' 2>&1)"
ok "ci_api: the log comes back" "a log line" "$got"
ok "ci_api: the token reached curl on stdin" 1 "$(grep -c "$FAKETOK" "$W/tok_stdin")"
ok "ci_api: the token is not in curl's argv" 0 "$(grep -c "$FAKETOK" "$W/tok_argv")"
ok "ci_api: curl was called (the argv side is non-empty)" 1 "$([ -s "$W/tok_argv" ] && echo 1 || echo 0)"
ok "ci_api: the token is not in the output" 0 "$(printf '%s' "$got" | grep -c "$FAKETOK")"
ok "ci_api: no temp file is left behind" 0 "$(ls "$W/tmpd" | wc -l)"
ok "ci_api: the token is stored in no file under tools/" 0 "$(grep -rIlF "$FAKETOK" "$ROOT/tools" | wc -l)"
# N8: the same call under `bash -x` (stderr merged into the output): xtrace is off while the token lives, so the
# trace never prints it; the trace itself must be non-empty (else the zero proves nothing: a guard that cannot fail).
: > "$W/tok_argv"; : > "$W/tok_stdin"
xt="$(env -u LOGICKERNEL_CI_FIXTURE_DIR PATH="$W/tokbin:$PATH" TMPDIR="$W/tmpd" TOK_ARGV="$W/tok_argv" TOK_STDIN="$W/tok_stdin" ROOT="$ROOT" \
    bash -x -c '. "$ROOT/tools/ci_api.sh"; ci_job_log 123 777' 2>&1)"
ok "ci_api under bash -x: the token appears 0 times in the trace" 0 "$(printf '%s\n' "$xt" | grep -c "$FAKETOK")"
ok "ci_api under bash -x: the trace is non-empty (the guard can fail)" 1 "$([ "$(printf '%s\n' "$xt" | grep -c '^+')" -gt 5 ] && echo 1 || echo 0)"
ok "ci_api under bash -x: the token still reached curl on stdin" 1 "$(grep -c "$FAKETOK" "$W/tok_stdin")"
# review2 N10: the other two callers of the shared helper, each under `bash -x`: one pinned row each
for fn in "ci_runs_for_sha 0123456789abcdef0123456789abcdef01234567" "ci_jobs_page 123 1"; do
    : > "$W/tok_argv"; : > "$W/tok_stdin"
    xt="$(env -u LOGICKERNEL_CI_FIXTURE_DIR PATH="$W/tokbin:$PATH" TMPDIR="$W/tmpd" TOK_ARGV="$W/tok_argv" TOK_STDIN="$W/tok_stdin" ROOT="$ROOT" \
        bash -x -c '. "$ROOT/tools/ci_api.sh"; '"$fn" 2>&1)"
    ok "${fn%% *} under bash -x: the token appears 0 times in the trace" 0 "$(printf '%s\n' "$xt" | grep -c "$FAKETOK")"
    ok "${fn%% *} under bash -x: the trace is non-empty" 1 "$([ "$(printf '%s\n' "$xt" | grep -c '^+')" -gt 5 ] && echo 1 || echo 0)"
    ok "${fn%% *} under bash -x: the token still reached curl on stdin" 1 "$(grep -c "$FAKETOK" "$W/tok_stdin")"
done

# ---------------------------------------------------------------- the local Julia pin (tools/lib_julia.sh, audit D-0465/D-0466)
# A throwaway HOME holds juliaup-shaped installs whose `julia` is a STUB that prints a version: no real Julia starts.
# GITHUB_ACTIONS is unset for these (CI itself skips the pin by design: the "CI: no pin" case sets it).
LIBJ="$ROOT/tools/lib_julia.sh"
mkjulia() {   # mkjulia HOME VERSION PRINTS — an install of VERSION whose julia prints "julia version PRINTS"
    mkdir -p "$1/.julia/juliaup/julia-$2+0.x64.linux.gnu/bin"
    printf '#!/bin/sh\necho "julia version %s"\n' "$3" > "$1/.julia/juliaup/julia-$2+0.x64.linux.gnu/bin/julia"
    chmod +x "$1/.julia/juliaup/julia-$2+0.x64.linux.gnu/bin/julia"
}
mkjulia "$W/jh" 1.13.3 1.13.3                   # the pinned one, installed
mkjulia "$W/jh" 1.13.5 1.13.2                   # an install whose binary prints another version
mkdir -p "$W/jh/default" "$W/jfix/tools" "$W/jfix2/tools" "$W/jfix3/tools" "$W/jfix4/tools" "$W/jempty"
printf '#!/bin/sh\necho "julia version 1.13.2"\n' > "$W/jh/default/julia"; chmod +x "$W/jh/default/julia"
printf '1.13.3  # a comment\n' > "$W/jfix/tools/WARM_JULIA_VERSION"
printf '1.13.4\n' > "$W/jfix2/tools/WARM_JULIA_VERSION"                       # not installed
printf '1.13.5\n' > "$W/jfix3/tools/WARM_JULIA_VERSION"                       # installed, prints 1.13.2
printf '# no version here\n' > "$W/jfix4/tools/WARM_JULIA_VERSION"
pinrun() {   # pinrun HOME ROOT [ENV=V…] -- ARGS… — _julia_pin_apply ARGS in a clean bash; prints rc, PATH head, the exported pin
    local h="$1" r="$2"; shift 2
    local ev=()
    while [ "$1" != -- ]; do ev+=("$1"); shift; done; shift
    env -u GITHUB_ACTIONS -u LOGICKERNEL_JULIA_PIN_OFF -u LOGICKERNEL_JULIA_PIN_GATE -u LOGICKERNEL_JULIA_PIN "${ev[@]}" HOME="$h" \
        PATH="$h/default:/usr/bin:/bin" LIBJ="$LIBJ" R="$r" \
        bash -c '. "$LIBJ"; _julia_pin_apply "$R" who "$@"; echo "rc=$? first=${PATH%%:*} pin=${LOGICKERNEL_JULIA_PIN:-none} gate=${LOGICKERNEL_JULIA_PIN_GATE:-0}"' _ "$@" 2>&1 | tr '\n' ' '
}
out="$(pinrun "$W/jh" "$W/jfix" --)"
has "julia pin: the pinned install goes first on PATH and is exported" "$out" "rc=0 first=$W/jh/.julia/juliaup/julia-1.13.3\\+0.x64.linux.gnu/bin pin=1.13.3 gate=0"
out="$(pinrun "$W/jh" "$W/jfix2" --)"
has "julia pin: not installed — the juliaup add hint" "$out" "REFUSED — Julia 1.13.4 .* is not installed: juliaup add 1.13.4"
has "julia pin: not installed — rc 7" "$out" "rc=7 "
out="$(pinrun "$W/jh" "$W/jfix3" --)"
has "julia pin: the julia found prints another version — refused, both versions named" "$out" "REFUSED — the julia found first prints '1.13.2', the pin is 1.13.5"
has "julia pin: …rc 7 and no pin exported" "$out" "rc=7 .* pin=none"
out="$(pinrun "$W/jh" "$W/jfix4" --)"
has "julia pin: a pin file without a version — refused (exit 7)" "$out" "REFUSED — tools/WARM_JULIA_VERSION is missing or holds no X.Y.Z version"
has "julia pin: …rc 7" "$out" "rc=7 "
out="$(pinrun "$W/jh" "$W/nonesuch" --)"
has "julia pin: no pin file — refused (exit 7)" "$out" "REFUSED — tools/WARM_JULIA_VERSION is missing.*rc=7 "
out="$(pinrun "$W/jh" "$W/jfix" LOGICKERNEL_JULIA_PIN_OFF=1 --)"
has "julia pin: the test override works outside a gate and says so" "$out" "NOTICE — LOGICKERNEL_JULIA_PIN_OFF=1: the Julia pin is OFF, running '1.13.2'.*rc=0 first=$W/jh/default pin=none"
out="$(pinrun "$W/jh" "$W/jfix" LOGICKERNEL_JULIA_PIN_OFF=1 -- gate)"
has "julia pin: the override is REFUSED in a gate path (exit 7)" "$out" "REFUSED — LOGICKERNEL_JULIA_PIN_OFF=1 is for tests only.*rc=7 .* gate=1"
out="$(pinrun "$W/jh" "$W/jfix" LOGICKERNEL_JULIA_PIN_OFF=1 LOGICKERNEL_JULIA_PIN_GATE=1 --)"
has "julia pin: …and in a child of a gate path (the gate flag is inherited)" "$out" "REFUSED — LOGICKERNEL_JULIA_PIN_OFF=1 is for tests only.*rc=7"
out="$(env -u LOGICKERNEL_JULIA_PIN_OFF GITHUB_ACTIONS=true HOME="$W/jempty" PATH="/usr/bin:/bin" LIBJ="$LIBJ" R="$W/jfix2" bash -c '. "$LIBJ"; _julia_pin_apply "$R" who gate; echo "rc=$? path=$PATH"' 2>&1)"
has "julia pin: CI (GITHUB_ACTIONS=true) applies no pin — setup-julia's version runs" "$out" "^rc=0 path=/usr/bin:/bin$"
want="$(env -u GITHUB_ACTIONS bash -c '. "$1"; _julia_pin_want "$2"' _ "$LIBJ" "$ROOT")"
has "julia pin: tools/WARM_JULIA_VERSION holds one X.Y.Z (a trailing comment is allowed)" "$want" '^1\.13\.[0-9]+$'
ok "julia pin: _julia_pid_version has no install path for a plain process" "" "$(bash -c '. "$1"; _julia_pid_version $$' _ "$LIBJ")"
# the command line and every entry point (a stub HOME, never a real Julia)
JP="$ROOT/tools/julia_pin.sh"
mkjulia "$W/jhreal" "$want" "$want"
out="$(env -u GITHUB_ACTIONS -u LOGICKERNEL_JULIA_PIN_OFF HOME="$W/jh" "$JP" want)"
ok "julia_pin.sh want: prints the pin file's version" "$want" "$out"
out="$(env -u GITHUB_ACTIONS -u LOGICKERNEL_JULIA_PIN_OFF HOME="$W/jhreal" PATH="$W/jh/default:/usr/bin:/bin" "$JP" path gate)"; rc=$?
ok "julia_pin.sh path gate: exit 0" 0 "$rc"
has "julia_pin.sh path gate: the pinned install first on the printed PATH" "$out" "^$W/jhreal/.julia/juliaup/julia-$want\\+0.x64.linux.gnu/bin:"
out="$(env -u GITHUB_ACTIONS -u LOGICKERNEL_JULIA_PIN_OFF HOME="$W/jhreal" PATH="$W/jh/default:/usr/bin:/bin" "$JP" run julia --version)"
ok "julia_pin.sh run: the stub of the pinned install runs, not the default one" "julia version $want" "$out"
env -u GITHUB_ACTIONS LOGICKERNEL_JULIA_PIN_OFF=1 HOME="$W/jhreal" "$JP" run gate true > /dev/null 2>&1; rc=$?
ok "julia_pin.sh run gate: the override is refused (exit 7)" 7 "$rc"
env -u GITHUB_ACTIONS -u LOGICKERNEL_JULIA_PIN_OFF HOME="$W/jempty" "$JP" path > /dev/null 2>&1; rc=$?
ok "julia_pin.sh path: the pin not installed — exit 7" 7 "$rc"
# every GATE entry point refuses LOGICKERNEL_JULIA_PIN_OFF=1 (exit 7; prepush: 3 'nothing was run'), before it starts anything
gate_refuses() {   # gate_refuses NAME WANT_RC CMD…
    local name="$1" want_rc="$2" o r
    shift 2
    # (the stub julia first on PATH: were the refusal missing, the entry point would meet a stub, not a real Julia or a daemon)
    o="$(env -u GITHUB_ACTIONS LOGICKERNEL_JULIA_PIN_OFF=1 HOME="$W/jhreal" PATH="$W/jh/default:$PATH" "$@" 2>&1 < /dev/null)"; r=$?
    ok "$name: LOGICKERNEL_JULIA_PIN_OFF=1 is refused (exit $want_rc)" "$want_rc" "$r"
    has "$name: …and the message says why" "$o" "LOGICKERNEL_JULIA_PIN_OFF=1 is for tests only"
}
gate_refuses "warm.sh branch-gate" 7 "$ROOT/tools/warm.sh" branch-gate
gate_refuses "warm.sh preflight" 7 "$ROOT/tools/warm.sh" preflight
gate_refuses "warm.sh evidence" 7 "$ROOT/tools/warm.sh" evidence
gate_refuses "prepush.sh" 3 "$ROOT/tools/prepush.sh" S1
gate_refuses "mutate.sh" 7 "$ROOT/tools/mutate.sh" status
gate_refuses "mutate_ci.py baseline" 7 python3 -I "$ROOT/tools/mutate_ci.py" baseline 10 tools/WARM_JULIA_VERSION
gate_refuses "mutate_ci.py one" 7 python3 -I "$ROOT/tools/mutate_ci.py" one tools/mutants/AV1.py AV1-M1 10 tools/WARM_JULIA_VERSION
gate_refuses "mutate_sa_part.sh" 7 "$ROOT/tools/mutate_sa_part.sh"
gate_refuses "mutate_suite.sh" 7 "$ROOT/tools/mutate_suite.sh"
env -u GITHUB_ACTIONS LOGICKERNEL_JULIA_PIN_OFF=1 LOGICKERNEL_JULIA_PIN_GATE=1 HOME="$W/jhreal" PATH="$W/jh/default:$PATH" "$ROOT/tools/run_tests.sh" tools/WARM_JULIA_VERSION > /dev/null 2>&1 < /dev/null; rc=$?
ok "run_tests.sh under a gate (the inherited flag): the override is refused (exit 7)" 7 "$rc"
# the paths that are not gates: the pin is applied and a missing install refuses (exit 7) before anything starts
for c in start check pool; do
    env -u GITHUB_ACTIONS -u LOGICKERNEL_JULIA_PIN_OFF HOME="$W/jempty" "$ROOT/tools/warm.sh" "$c" > /dev/null 2>&1 < /dev/null; rc=$?
    ok "warm.sh $c: the pin not installed — refused (exit 7)" 7 "$rc"
done
mkdir -p "$W/pkgout"
env -u GITHUB_ACTIONS -u LOGICKERNEL_JULIA_PIN_OFF HOME="$W/jempty" LOGICKERNEL_PKGTEST_WAY_OUT="$W/pkgout" "$ROOT/tools/pkgtest_way.sh" "$ROOT/tools/WARM_JULIA_VERSION" > /dev/null 2>&1; rc=$?
ok "pkgtest_way.sh: the pin not installed — refused (exit 7), no Julia started" 7 "$rc"
env -u GITHUB_ACTIONS -u LOGICKERNEL_JULIA_PIN_OFF HOME="$W/jempty" "$ROOT/tools/bench.sh" > /dev/null 2>&1 < /dev/null; rc=$?
ok "bench.sh: the pin not installed — refused (exit 7)" 7 "$rc"
env -u GITHUB_ACTIONS -u LOGICKERNEL_JULIA_PIN_OFF HOME="$W/jempty" "$ROOT/tools/warm.sh" status > /dev/null 2>&1; rc=$?
[ "$rc" != 7 ] && rc=not7
ok "warm.sh status: needs no Julia, never refused for the pin" not7 "$rc"
# the WARN of tools/lib_evidence.sh compares the PIN with what CI resolves
mkdir -p "$W/wfix/.github/workflows" "$W/wfix/tools" "$W/wh/.julia/juliaup"
printf 'jobs:\n  a:\n    steps:\n      - uses: julia-actions/setup-julia@v2\n        with:\n          version: '"'1.13'"'\n' > "$W/wfix/.github/workflows/x.yml"
printf '{"AvailableChannels": {"1.13": {"Version": "1.13.3+0.x64.linux.gnu"}}}\n' > "$W/wh/.julia/juliaup/versiondb-x86_64-unknown-linux-musl.json"
warnrun() {   # warnrun PINTEXT — _check_julia_ci with a pin file holding PINTEXT; CI "resolves" to 1.13.3 (the db; curl is the failing fake)
    printf '%s\n' "$1" > "$W/wfix/tools/WARM_JULIA_VERSION"
    env HOME="$W/wh" PATH="$W/bin:/usr/bin:/bin" LIBE="$ROOT/tools/lib_evidence.sh" R="$W/wfix" bash -c '. "$LIBE"; _check_julia_ci "$R" who; echo "rc=$?"' 2>&1
}
out="$(warnrun 1.13.2)"
has "WARN: a pin older than CI's resolved version is named, with the bump advice" "$out" "who: WARN: the Julia pin \\(tools/WARM_JULIA_VERSION\\) is 1.13.2 but CI resolves '1.13' to 1.13.3.*bump the pin"
out="$(warnrun 1.13.3)"
hasnt "WARN: a pin equal to CI's resolved version says nothing" "$out" "WARN"

# ---------------------------------------------------------------- tools/pkgtest_costs.py, the log-based mode (D-0536 item 4)
# CANNED job logs in the runner's format (a timestamp prefix, `  [unit] <file> [<type>]  X s  (compiling Y s)  N passed, M
# broken`): `logs DIR` sums the seconds per file over the term types, leaves the static analysis out of the table, reports
# the compile share on stderr; `fetch-logs RUN` reads the jobs and logs through tools/ci_api.sh's fixture seam
PC="$ROOT/tools/pkgtest_costs.py"
mkdir -p "$W/pc/logs" "$W/pc/fx/777"
{
    echo '2026-11-10T12:00:00.0000000Z Run: julia --project test/runtests.jl'
    echo '2026-11-10T12:00:09.1000000Z   [unit] core_lang/test_a.jl [reference]  3.5 s  (compiling 2.5 s)  10 passed, 0 broken'
    echo '2026-11-10T12:00:12.1000000Z   [unit] core_lang/test_a.jl [alt]  2.5 s  (compiling 1.5 s)  10 passed, 0 broken'
    echo '2026-11-10T12:00:14.1000000Z   [unit] test_static_analysis.jl [reference]  100.0 s  (compiling 90.0 s)  5 passed, 0 broken'
    echo '2026-11-10T12:00:15.1000000Z a line that is no unit: 3 s (compiling 1 s)'
} > "$W/pc/logs/g1.log"
{
    echo '2026-11-10T12:10:00.0000000Z   [unit] test_b.jl [reference]  4.0 s  (compiling 3.0 s)  7 passed, 1 broken'
    echo '2026-11-10T12:10:05.0000000Z   [unit] test_b.jl [mutable]  1.0 s  (compiling 0.0 s)  7 passed, 1 broken'
} > "$W/pc/logs/g2.log"
out="$(python3 -I "$PC" logs "$W/pc/logs" 2> "$W/pc/err")"; rc=$?
ok "pkgtest_costs logs: exit 0" 0 "$rc"
has "…a file's seconds are summed over its term types" "$out" $'^core_lang/test_a.jl\t6.0$'
has "…and over a second log's units" "$out" $'^test_b.jl\t5.0$'
hasnt "…the static analysis is in no table row" "$out" "^test_static_analysis"
ok "…two entries and no more" 2 "$(printf '%s\n' "$out" | grep -c $'\t')"
# (unit time 3.5+2.5+100+4+1 = 111 s, compiling 2.5+1.5+90+3+0 = 97 s: 87 %: the static analysis counts in the share)
has "…the compile share is reported, whole units counted" "$(cat "$W/pc/err")" "111 s of unit time, 97 s compiling \\(87 %\\)"
# the table is the one `parse` makes of the notice with the same entries: one validator, one format
printf 'core_lang/test_a.jl=6.0;test_b.jl=5.0\n' > "$W/pc/notice.txt"
want="$(python3 -I "$PC" parse "$W/pc/notice.txt" | grep $'\t')"
same "…rows equal the rows parse makes of the matching notice" "$want" "$(printf '%s\n' "$out" | grep $'\t')"
# both sides of the guards: a log with no unit line, a directory with no log, a missing directory
printf 'no unit here\n' > "$W/pc/logs/g3.log"
python3 -I "$PC" logs "$W/pc/logs" > /dev/null 2>&1; rc=$?
ok "pkgtest_costs logs: a log without a unit line is invalid (exit 1)" 1 "$rc"
mkdir -p "$W/pc/empty"
python3 -I "$PC" logs "$W/pc/empty" > /dev/null 2>&1; rc=$?
ok "pkgtest_costs logs: a directory without a log is invalid (exit 1)" 1 "$rc"
python3 -I "$PC" logs "$W/pc/nodir" > /dev/null 2>&1; rc=$?
ok "pkgtest_costs logs: no such directory is a usage error (exit 2)" 2 "$rc"
# fetch-logs: the run's jobs, three of them named like CI's (two groups and the gather), the logs saved by job id
MID=$'\xc2\xb7'
jobsjson() {   # jobsjson CONCLUSION_OF_GROUP_2 [GROUP2_NAME]
    printf '{"total_count":3,"jobs":[{"id":1001,"name":"Julia 1 %s files 1/2","conclusion":"success"},{"id":1002,"name":"%s","conclusion":"%s"},{"id":1003,"name":"Julia 1 - ubuntu-24.04","conclusion":"success"}]}\n' \
        "$MID" "${2:-Julia 1 $MID files 2/2}" "$1"
}
cp "$W/pc/logs/g1.log" "$W/pc/fx/777/1001.log"
cp "$W/pc/logs/g2.log" "$W/pc/fx/777/1002.log"
jobsjson success > "$W/pc/fx/777/jobs_1.json"
out="$(LOGICKERNEL_CI_FIXTURE_DIR="$W/pc/fx" python3 -I "$PC" fetch-logs 777 2> "$W/pc/err")"; rc=$?
ok "pkgtest_costs fetch-logs: exit 0" 0 "$rc"
has "…the groups' units are summed (a)" "$out" $'^core_lang/test_a.jl\t6.0$'
has "…the groups' units are summed (b)" "$out" $'^test_b.jl\t5.0$'
has "…and it says which run" "$out" "Measured: run 777"
jobsjson failure > "$W/pc/fx/777/jobs_1.json"
LOGICKERNEL_CI_FIXTURE_DIR="$W/pc/fx" python3 -I "$PC" fetch-logs 777 > /dev/null 2>&1; rc=$?
ok "pkgtest_costs fetch-logs: a failed group is invalid (exit 1)" 1 "$rc"
jobsjson success "Julia 1 $MID files 1/2" > "$W/pc/fx/777/jobs_1.json"
LOGICKERNEL_CI_FIXTURE_DIR="$W/pc/fx" python3 -I "$PC" fetch-logs 777 > /dev/null 2>&1; rc=$?
ok "pkgtest_costs fetch-logs: group 2 missing is invalid (exit 1)" 1 "$rc"
jobsjson success > "$W/pc/fx/777/jobs_1.json"
rm "$W/pc/fx/777/1002.log"
LOGICKERNEL_CI_FIXTURE_DIR="$W/pc/fx" python3 -I "$PC" fetch-logs 777 > /dev/null 2>&1; rc=$?
ok "pkgtest_costs fetch-logs: an unreadable log is exit 2" 2 "$rc"

# ---------------------------------------------------------------- the `unit-costs` notices in parts (D-1117 (5)(f))
# GitHub cuts an annotation's message at 4096 characters, so tools/evidence_ci.py write_tables prints numbered parts and
# tools/pkgtest_costs.py joins them. The notices are the gather's REAL output over planted units (311 files, as many as
# the suite has), the rows expected are the planted ones; a set with a part missing, twice or cut is refused.
NP="$W/np"
mkdir -p "$NP"
npgen() {   # npgen NFILES — the lines write_tables prints in CI for NFILES planted files; "$NP/want": their table rows
    GITHUB_ACTIONS=true python3 -I -B -c 'import sys
sys.path.insert(0, sys.argv[1]); import evidence_ci
files = ["core_lang/test_planted_file_%04d_swipl.jl" % i for i in range(int(sys.argv[3]))]
g = evidence_ci.Gather(sys.argv[2])
g.units = {"j": {"ran": [(f + " [reference]", 1, 0, i + 0.5) for i, f in enumerate(files)]}}
g.write_tables()
open(sys.argv[2] + "/want", "w").write("".join("%s\t%.1f\n" % (f, i + 0.5) for i, f in enumerate(files)))' \
        "$ROOT/tools" "$NP" "$1"
}
nprows() { printf '%s\n' "$1" | grep $'\t'; }
nprefused() {   # nprefused NAME FILE PATTERN — parse FILE: exit 1, the reason, and no table row
    local out rc
    out="$(python3 -I -B "$PC" parse "$2" 2>&1)"; rc=$?
    ok "$1: exit 1" 1 "$rc"
    has "$1: the reason" "$out" "$3"
    ok "$1: no row written" 0 "$(printf '%s\n' "$out" | grep -c $'\t')"
}
npgen 311 > "$NP/all"
np="$(grep -c '^::notice title=unit-costs ' "$NP/all")"
ok "unit-costs parts: 311 files take 4 notices, nothing else printed" "4 4" "$np $(grep -c '' "$NP/all")"
ok "…titled 1/4 to 4/4, each message starting with its number" 4 \
    "$(for k in 1 2 3 4; do sed -n "${k}p" "$NP/all" | grep -E "^::notice title=unit-costs $k/4::part $k/4, [0-9]+ chars: core_lang/"; done | grep -c '')"
ok "…no message over 4000 characters" 0 "$(sed 's/^::notice title=[^:]*:://' "$NP/all" | awk 'length($0) > 4000' | grep -c '')"
ok "…cut between whole entries only (every part ends and starts with one)" 4 \
    "$(grep -cE 'chars: core_lang/test_planted_file_[0-9]{4}_swipl\.jl=[0-9]+\.5(;core_lang/test_planted_file_[0-9]{4}_swipl\.jl=[0-9]+\.5)*$' "$NP/all")"
out="$(python3 -I -B "$PC" parse "$NP/all")"; rc=$?
ok "unit-costs parts: the whole set parses (exit 0)" 0 "$rc"
same "…into exactly the planted rows" "$(cat "$NP/want")" "$(nprows "$out")"
tac "$NP/all" > "$NP/rev"
same "…in any order" "$(cat "$NP/want")" "$(nprows "$(python3 -I -B "$PC" parse "$NP/rev")")"
sed 's/^::notice title=[^:]*:://' "$NP/all" > "$NP/msgs"
same "…and from the messages alone" "$(cat "$NP/want")" "$(nprows "$(python3 -I -B "$PC" parse "$NP/msgs")")"
sed 2d "$NP/all" > "$NP/bad"
nprefused "a missing middle part" "$NP/bad" "of 4 parts, missing: 2$"
sed '$d' "$NP/all" > "$NP/bad"
nprefused "a missing last part" "$NP/bad" "of 4 parts, missing: 4$"
sed -n 1p "$NP/msgs" > "$NP/bad"
nprefused "one part of four, its message alone" "$NP/bad" "of 4 parts, missing: 2, 3, 4$"
{ cat "$NP/all"; sed -n 2p "$NP/all"; } > "$NP/bad"
nprefused "a part twice" "$NP/bad" "part 2/4 is there twice"
sed '2s/.$//' "$NP/all" > "$NP/bad"     # `…=N.5` cut to `…=N.`: still a number, only the length tells
has "…the cut part's last entry still reads as a number" "$(sed -n 2p "$NP/bad")" '=[0-9]+\.$'
nprefused "a part cut inside its last number" "$NP/bad" "part 2/4 is cut: [0-9]+ characters, [0-9]+ declared"
sed '2s/;[^;]*$//' "$NP/all" > "$NP/bad"
nprefused "a part cut at an entry boundary" "$NP/bad" "part 2/4 is cut"
sed '3s/part 3\/4,/part 3\/5,/' "$NP/all" > "$NP/bad"
nprefused "parts of two sets (3 of 5 among 4)" "$NP/bad" "disagree on their number: 4 and 5"
sed '3s/part 3\/4,/part 7\/4,/' "$NP/all" > "$NP/bad"
nprefused "a part number outside the set" "$NP/bad" "part 7/4: no such part"
{ cat "$NP/all"; echo '::notice title=unit-costs::z.jl=1.0'; } > "$NP/bad"
nprefused "an unnumbered notice among the parts" "$NP/bad" "not a numbered unit-costs part"
# the one-part case, numbered and unnumbered (the form before the split)
npgen 3 > "$NP/one"
ok "unit-costs parts: a small suite is one notice, 1/1" "1 1" "$(grep -c '' "$NP/one") $(grep -c '^::notice title=unit-costs 1/1::part 1/1, ' "$NP/one")"
same "…and parses" "$(cat "$NP/want")" "$(nprows "$(python3 -I -B "$PC" parse "$NP/one")")"
npold() {   # npold LEN — a VALID unnumbered message of exactly LEN characters (8-character entries, the last one padded)
    python3 -I -B -c 'import sys
n = int(sys.argv[1]); s = ";".join("%04d.jl=1" % i for i in range(300)); print(s + ";" + "p" * (n - len(s) - 6) + ".jl=1", end="")' "$1"
}
for len in 4095 4097; do
    npold "$len" > "$NP/old"
    python3 -I -B "$PC" parse "$NP/old" > /dev/null 2>&1; rc=$?
    ok "an unnumbered message of $len characters parses" "$len 0" "$(wc -c < "$NP/old") $rc"
done
npold 4096 > "$NP/old"
nprefused "an unnumbered message of 4096 characters (where GitHub cuts)" "$NP/old" "4096 characters long.*it is cut"
# more parts than GitHub shows: every one is printed, and a warning says so; 311 files print none (above)
npgen 1000 > "$NP/big"
nb="$(grep -c '^::notice title=unit-costs ' "$NP/big")"
ok "unit-costs parts: 1000 files take more than 9 notices, with a warning" "more 1" "$([ "$nb" -gt 9 ] && echo more) $(grep -c '^::warning title=cost parts::' "$NP/big")"
# `fetch`: the gather job's annotations from planted API answers (LOGICKERNEL_GH_FIXTURE), the parts in any order
npfx() {   # npfx FILE_OF_NOTICE_LINES — annotations.json of those lines and one other annotation
    python3 -I -B -c 'import json, re, sys
anns = [dict(zip(("title", "message"), re.match(r"::notice title=([^:]*)::(.*)$", x).groups())) for x in open(sys.argv[1]).read().splitlines()]
json.dump(anns + [{"title": "Julia 1", "message": "3 units"}], open(sys.argv[2], "w"))' "$1" "$NP/annotations.json"
}
echo '{"jobs": [{"id": 11, "name": "Julia 1 - ubuntu-24.04", "conclusion": "success", "head_sha": "0123456789"}]}' > "$NP/jobs.json"
npgen 311 > "$NP/all"
tac "$NP/all" > "$NP/rev"
npfx "$NP/rev"
out="$(LOGICKERNEL_GH_FIXTURE="$NP" python3 -I -B "$PC" fetch 777 2>&1)"; rc=$?
ok "unit-costs parts: fetch joins the annotations (exit 0)" 0 "$rc"
same "…into exactly the planted rows" "$(cat "$NP/want")" "$(nprows "$out")"
sed 3d "$NP/all" > "$NP/bad"
npfx "$NP/bad"
out="$(LOGICKERNEL_GH_FIXTURE="$NP" python3 -I -B "$PC" fetch 777 2>&1)"; rc=$?
ok "unit-costs parts: fetch with an annotation missing: exit 1" 1 "$rc"
has "…and the reason" "$out" "of 4 parts, missing: 3"
# `logs` builds the same entries without a notice: a table longer than one annotation is no cut notice
mkdir -p "$NP/logs"
for i in $(seq 1000 1310); do echo "2026-11-10T12:00:00.0Z   [unit] core_lang/test_planted_file_$i.jl [reference]  1.5 s  (compiling 0.5 s)  1 passed, 0 broken"; done > "$NP/logs/g1.log"
out="$(python3 -I -B "$PC" logs "$NP/logs" 2> /dev/null)"; rc=$?
ok "unit-costs parts: logs of 311 files still make a whole table" "0 311" "$rc $(printf '%s\n' "$out" | grep -c $'\t')"

# ---------------------------------------------------------------- tools/test_mutate_ci.py: a cut's evidence window, and the baseline covers every mutant target
# (it also holds EVERY list of tools/mutants/ to that rule; a failure names the list, the mutant and the file)
out="$(python3 -I -B "$ROOT/tools/test_mutate_ci.py" 2>&1)"; rc=$?
ok "test_mutate_ci.py: exit 0 (an outside or empty mutant target is refused by plan, one and the local driver; every list of tools/mutants/ passes)" 0 "$rc"
[ "$rc" = 0 ] || printf '%s\n' "$out"

# ---------------------------------------------------------------- THE TOOL TESTS NO WORKFLOW STEP NAMES: their slot is here (audit D-1705 item 3)
# This script is a step of CI.yml's `light` tooling shard, so what it runs is reached (test/ci_reach.jl reads the list below, and
# test/test_gate_split.jl fails when a tools/test_* file is reached by nothing and gives no reason). test_check_parse and
# test_load_check start Julia ($JULIA or `julia` on PATH, no package loaded); the others are shell and Python.
for t in test_check_atomic_fields test_check_term_eq test_check_parse test_ci_analysis_tools test_load_check test_renumber_vmi; do
    out="$("$ROOT/tools/$t.sh" 2>&1)"; rc=$?
    ok "tools/$t.sh: exit 0" 0 "$rc"
    [ "$rc" = 0 ] || printf '%s\n' "$out" | tail -40
done

# ---------------------------------------------------------------- tools/mutate_ci.py: a RED BASELINE names its cause (D-0709 item 3)
# THE ONE EXTRACTOR is mutate_ci.baseline_cause(log): the failing file, the first failing test and its message, the Test Summary,
# at most 30 lines; a green log gives nothing. `baseline` prints it in the job log, `collect` once in the table. Run from a
# copy of the tool (mc_check DIR) so a hand-broken copy is judged by the SAME rows (mutation proof at verdict level).
MCW="$W/mc"
mkdir -p "$MCW"
printf '=== test/test_ok.jl: exit 0\nTest Failed at /r/test/passing_should_not_show.jl:1\n  Expression: shown_by_a_passing_target\n=== test/test_b.jl: exit 1\nPrecompiling LogicKernel\nTest Failed at /r/test/test_b.jl:12\n  Expression: f(1) == 2\n   Evaluated: 1 == 2\n\nStacktrace:\n [1] top\nTest Failed at /r/test/test_b.jl:99\n  Expression: the_later_failure\nTest Summary: | Pass  Fail  Total\ntest_b        |    3     2      5\nERROR: LoadError: Some tests did not pass\n' > "$MCW/red.log"
printf '=== test/test_e.jl: exit 1\nError During Test at /r/test/test_e.jl:30\n  Got exception outside of a @test\n  LoadError: UndefVarError: `g` not defined\n' > "$MCW/err.log"
printf '=== test/test_l.jl: exit 1\nERROR: LoadError: ParseError: unexpected token at test_l.jl:4\nin expression starting at test_l.jl:4\nl1\nl2\nl3\nl4\nl5\nl6\nl7\n' > "$MCW/noload.log"
printf '=== test/test_n.jl: exit 1\nn1\nn2\n\nn3\nn4\nn5\nn6\nn7\n' > "$MCW/plain.log"
printf '=== test/test_a.jl: exit 0\nTest Summary: | Pass  Total\nall           |    5      5\n=== test/test_b.jl: exit 0\nok\n' > "$MCW/green.log"
{ printf '=== test/test_big.jl: exit 1\nTest Failed at /r/test/test_big.jl:7\n  Expression: big\n'; for i in $(seq 1 25); do printf '  Evaluated: term %s\n' "$i"; done
  printf 'Stacktrace:\n [1] x\nTest Summary: | Pass  Fail  Total\n'; for i in $(seq 1 20); do printf 'row%s | 1 | 1 | 2\n' "$i"; done; } > "$MCW/big.log"
mc_cause() { python3 -B -I -c 'import sys; sys.path.insert(0, sys.argv[1]); import mutate_ci; print("\n".join(mutate_ci.baseline_cause(open(sys.argv[2]).read())))' "$1" "$2" 2>&1; }
mc_in() { printf '%s\n' "$1" | grep -qxF -- "$2"; }      # mc_in TEXT LINE — LINE is a whole line of TEXT
mc_check() {   # mc_check DIR — the number of row groups that do NOT hold for the tool copy in DIR (0 for the real tool)
    local d="$1" n=0 out cnt
    export GITHUB_ACTIONS=true       # CI's setting: no Julia pin, no Julia (the targets here are `sh:` commands)
    # (a) a red log: the failing file first, the first failing test, its Evaluated line, the Summary; not the passing target's text, not the later failure
    out="$(mc_cause "$d" "$MCW/red.log")"
    [ "$(printf '%s\n' "$out" | sed -n 1p)" = 'failing file: test/test_b.jl (exit 1)' ] || n=$((n + 1))
    mc_in "$out" 'Test Failed at /r/test/test_b.jl:12' && mc_in "$out" '  Expression: f(1) == 2' && mc_in "$out" '   Evaluated: 1 == 2' || n=$((n + 1))
    mc_in "$out" 'Test Summary: | Pass  Fail  Total' && mc_in "$out" 'test_b        |    3     2      5' || n=$((n + 1))
    { ! printf '%s' "$out" | grep -qE 'passing_should_not_show|the_later_failure|test_b.jl:99'; } || n=$((n + 1))
    out="$(mc_cause "$d" "$MCW/err.log")"
    mc_in "$out" 'failing file: test/test_e.jl (exit 1)' && mc_in "$out" 'Error During Test at /r/test/test_e.jl:30' && mc_in "$out" '  LoadError: UndefVarError: `g` not defined' || n=$((n + 1))
    out="$(mc_cause "$d" "$MCW/noload.log")"
    mc_in "$out" 'failing file: test/test_l.jl (exit 1)' && mc_in "$out" 'ERROR: LoadError: ParseError: unexpected token at test_l.jl:4' && ! mc_in "$out" 'l7' || n=$((n + 1))
    out="$(mc_cause "$d" "$MCW/plain.log")"
    mc_in "$out" 'failing file: test/test_n.jl (exit 1)' && mc_in "$out" 'n7' && mc_in "$out" 'n3' && ! mc_in "$out" 'n2' || n=$((n + 1))
    # (b) a GREEN log (non-empty: it holds a Test Summary) and an empty one print nothing
    out="$(mc_cause "$d" "$MCW/green.log")"
    [ -s "$MCW/green.log" ] && [ -z "$out" ] || n=$((n + 1))
    # (c) the cap: a failure block and a summary of 50 lines together give EXACTLY 30, the failing file first
    out="$(mc_cause "$d" "$MCW/big.log")"
    [ "$(printf '%s\n' "$out" | grep -c '')" = 30 ] && [ "$(printf '%s\n' "$out" | sed -n 1p)" = 'failing file: test/test_big.jl (exit 1)' ] || n=$((n + 1))
    # the job log: `baseline` on a red and a green target, through the CLI (sh: targets, no Julia)
    mkdir -p "$MCW/run"
    out="$(cd "$MCW/run" && python3 -I "$d/mutate_ci.py" baseline 20 "sh:cat $MCW/red.log | sed 1,4d; exit 1" 2>&1)"; rc=$?
    [ "$rc" = 1 ] && mc_in "$out" 'baseline exit 1' && mc_in "$out" '  Expression: f(1) == 2' && mc_in "$out" '   Evaluated: 1 == 2' && printf '%s' "$out" | grep -qF 'failing file: sh:cat' || n=$((n + 1))
    out="$(cd "$MCW/run" && python3 -I "$d/mutate_ci.py" baseline 20 "sh:cat $MCW/green.log" 2>&1)"; rc=$?
    [ "$rc" = 0 ] && [ "$out" = 'baseline exit 0' ] || n=$((n + 1))
    # the gather: a red baseline gives ONE cause section (not one per mutant) and every NO VERDICT row points at it; a green one none
    mkdir -p "$MCW/g" && cd "$MCW/g" || return 1
    printf 'MUTANTS = [{"id": "M1 a", "file": "f", "old": "a", "new": "b"}, {"id": "M2 b", "file": "f", "old": "a", "new": "b"}, {"id": "M3 c", "file": "f", "old": "a", "new": "b"}]\n' > m.py
    rm -rf mutation-out; mkdir mutation-out
    printf '{"name": "baseline", "exit": 1, "seconds": 3}' > mutation-out/baseline.json
    sed 1,3d "$MCW/red.log" > mutation-out/baseline.log
    out="$(python3 -I "$d/mutate_ci.py" collect m.py 3 2>&1)"; rc=$?
    [ "$rc" = 1 ] && [ "$(printf '%s\n' "$out" | grep -c '^### Baseline cause$')" = 1 ] && [ "$(printf '%s\n' "$out" | grep -cF 'Evaluated: 1 == 2')" = 1 ] || n=$((n + 1))
    [ "$(printf '%s\n' "$out" | grep -c '^| M. | NO VERDICT .*baseline red, failing file: test/test_b.jl (exit 1) |$')" = 3 ] || n=$((n + 1))
    rm -rf mutation-out; mkdir mutation-out
    printf '{"name": "baseline", "exit": 0, "seconds": 3}' > mutation-out/baseline.json
    for m in M1 M2 M3; do printf '{"name": "%s", "verdict": "caught", "seconds": 1}' "$m" > "mutation-out/$m.json"; done
    cp "$MCW/green.log" mutation-out/baseline.log
    out="$(python3 -I "$d/mutate_ci.py" collect m.py 3 2>&1)"; rc=$?
    [ "$rc" = 0 ] && printf '%s' "$out" | grep -qF 'Baseline (unmutated targets): **green**' && ! printf '%s' "$out" | grep -qE 'Baseline cause|baseline red' || n=$((n + 1))
    cd "$MCW" || return 1
    echo "$n"
}
MCD="$W/mcd"
mkdir -p "$MCD"
cp "$ROOT/tools/mutate_ci.py" "$ROOT/tools/mutate_drive.py" "$ROOT/tools/ci_compile_summary.py" "$ROOT/tools/julia_pin.sh" "$ROOT/tools/lib_julia.sh" "$MCD/"
n="$(mc_check "$MCD")"
ok "mutate_ci baseline cause: failing file + first failing test + message, nothing on green, capped at 30, job log and gather (rows broken: $n)" 0 "$n"
mc_mutant() {   # mc_mutant LABEL OLD NEW — a hand-broken copy of the tool must break at least one row
    local label="$1" cnt
    mkdir -p "$W/mcb" && cp "$MCD"/* "$W/mcb/"
    python3 - "$W/mcb/mutate_ci.py" "$2" "$3" <<'PYEOF'
import sys
p, old, new = sys.argv[1:4]
s = open(p).read()
assert s.count(old) == 1, "mutant text matches %d times: %r" % (s.count(old), old)
open(p, "w").write(s.replace(old, new))
PYEOF
    [ $? = 0 ] || { fail=$((fail + 1)); echo "  FAIL mutant $label: could not be built"; return; }
    cnt="$(mc_check "$W/mcb")"
    if [ "$cnt" != 0 ]; then pass=$((pass + 1)); echo "  ok   mutate_ci mutant caught: $label ($cnt row group(s) fail)"
    else fail=$((fail + 1)); echo "  FAIL mutate_ci mutant SURVIVED: $label"; fi
}
mc_mutant "the first target, not the first red one" 'm.group(2) != "0"), None)' 'True), None)'
mc_mutant "no cap" '[x[:300] for x in out][:MAX_CAUSE_LINES]' '[x[:300] for x in out]'
mc_mutant "cap of 31" 'MAX_CAUSE_LINES = 30' 'MAX_CAUSE_LINES = 31'
mc_mutant "the LAST failing test" $'for i, ln in enumerate(sec):\n        if ANCHOR_TEST.match(ln):' $'for i, ln in reversed(list(enumerate(sec))):\n        if ANCHOR_TEST.match(ln):'
mc_mutant "no Evaluated line" 'for x in sec[i + 1 : i + 21]:' 'for x in sec[i + 1 : i + 2]:'
mc_mutant "no Test Summary" 'if SUMMARY_LINE.match(ln):' 'if False and SUMMARY_LINE.match(ln):'
mc_mutant "no load-error line" 'if LOAD_ERROR.match(ln):' 'if False:'
mc_mutant "fallback the FIRST five lines" '[-5:]' '[:5]'
mc_mutant "the failing file line dropped" 'out = ["failing file: %s (exit %s)" % (red[1].group(1), red[1].group(2))]' 'out = ["failing file"]'
mc_mutant "baseline prints no cause" 'if rc != 0:                       # the cause in the JOB LOG' 'if False:                       # the cause in the JOB LOG'
mc_mutant "baseline prints for a green run too" 'if rc != 0:                       # the cause in the JOB LOG' 'if True:                       # the cause in the JOB LOG'
mc_mutant "collect: no cause section" 'if not base_ok:                   # once' 'if False:                   # once'
mc_mutant "collect: a cause section on a green baseline" 'if not base_ok:                   # once' 'if True:                   # once'
mc_mutant "collect: NO VERDICT rows do not point" 'if cause and v.startswith("NO VERDICT"):' 'if False:'
mc_mutant "collect: the cause repeated" '+ ["~~~", ""] if cause else []' '+ ["~~~", ""] + cause if cause else []'

echo "tools/test_ci_tools.sh: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
