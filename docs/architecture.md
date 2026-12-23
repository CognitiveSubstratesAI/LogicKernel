# LogicKernel architecture

## The rulebook: swipl-devel, as is

Decided 2026-10-03 (user): **LogicKernel follows swipl-devel as is — its logic, its data structures,
its semantics.** Where SWI uses a mechanism, the kernel uses that mechanism; a departure is a
`# DIVERGES:` with its reason, never a design preference. The sampled audit of those markers
(docs/divergence_audit.md, 2026-10-06) found none unjustified. About two in three are forced by the
representation. Their comments rot, though: 19 of 40 needed rewording, four of them stale. So,
since the audit (user, 2026-10-06):
* **Two markers.** `# DIVERGES` marks where the kernel behaves, or is structured, differently from
  upstream; `# NOT PORTED: <what>, <why>` marks an absence. A file's old markers are split as
  chunks touch them. port_check counts the two apart, and the preflight prints the counts.
* **A step named in a marker is a WAIT** (`(V9)`, `until R1`) **or HISTORY** (written
  `since V5b`). port_check fails on a wait for a step port_inventory marks DONE (`MARKER-STALE`), so
  each chunk's preflight lists the markers its own completion made stale. A decided question counts
  as done (port_inventory § "Decided questions", `✅ DECIDED`): a marker waits for the step that
  implements the decision, and cites the decision as history, `since Q-B`.
* **Each chunk re-reads the markers of the code it changes.** Rot without a named step — a fact that
  changed, as when built-ins became foreign — is caught only by reading.

Two consequences that differ from Core:

* **Bindings use SWI's trail with marks.** Unification binds in a mutable binding store and records
  each binding on a trail; `Mark` before an attempt, `Undo` back to it afterwards — `pl-prims.c`'s
  `do_unify` and `pl-wam.c`'s `do_undo`, under upstream's names. The workspace's execution rules
  (sink/continuations, no choice points, no trail) govern **Core**, not the kernel's internals.
* **Grounded values unify by SWI's identity, not by `==`.** In the reference term type, `1 = 1.0`
  fails, `0.0 = -0.0` fails (floats compare by bit pattern), and a NaN unifies with an identical NaN.
  MeTTa's `==` matching belongs to Core's implementation of the term interface, which supplies its own
  `gnd_equal`/`gnd_key` — the separation the interface exists for.

## Commit messages follow SWI's categories

Decided 2026-10-03 (user), from that date on (history is not rewritten). Every commit message starts
with a category, as SWI-Prolog's history does, so the history can generate a changelog and match
ports against upstream:

* `ADDED:`, `FIXED:`, `ENHANCED:`, `MODIFIED:`, `DOC:`, `TEST:`, `CLEANUP:`.
* `UPSTREAM:` for a commit that ports or syncs code from swipl-devel (or scryer-prolog, swipl-bench).
  It names the upstream file(s), the functions and the upstream commit, e.g.
  `UPSTREAM: pl-wam.c PL_open_query/PL_next_solution (swipl-devel bae881a2)`. It is never `PORT:`,
  which in SWI means a platform port.

**Enforced by git itself** (since 2026-10-03): `tools/githooks/commit-msg` refuses a message without a
known prefix. Git hands it the final message file however the message was supplied, and it applies to
every committer. Install it once per clone with `git config core.hooksPath tools/githooks`;
`tools/run_tests.sh` refuses a full run without it. Its contract, both sides, is
`test/test_commit_msg_hook.jl`. It replaces a workspace-side check of the command text, which is now
retired.

## The commit gate runs in CI; a full local run is the fallback (user, 2026-10-13)

An evidence run on all three term types takes about an hour on the development machine, and the
machine can do nothing else meanwhile. So the gate for `main` is CI's:

1. **Commit on a branch, after the local preflight** (`tools/warm.sh preflight`: format, port_check,
   the static analysis, the changed test files). The preflight records its pass as evidence for a
   BRANCH commit only; on `main` the commit hook still asks for a full local suite.
2. **Push the commit as `gate/<name>`.** There `.github/workflows/evidence.yml` runs the whole suite
   with every gate required, SHARDED (D-0059, 2026-10-20; test/ci_slices.jl): per term type
   (`LOGICKERNEL_TERM_ONLY`; the files that are not term-generic go with the reference type; each job
   asserts the OTHER types built no compound) in 2 FILE GROUPS (`LOGICKERNEL_FILE_GROUP`, balanced by
   test/unit_costs.tsv), and the static analysis in 18 SHARDS of its own (`LOGICKERNEL_SA_SHARD`: a weighted cycle
   of the manifest entries, `LK_SA_ENTRY_WEIGHTS[18]` in test/ci_slices.jl, derived from the measured shard times of run
   50815366652, audit D-1323 and D-1599; Aqua and the other one-off gates one per shard in the first nine; CI.yml's own
   analysis shards stay nine, its table `[9]`). `tools/evidence_ci.py`
   gathers: one job per type under the type's name, and the Verdict table — every unit run exactly once
   by a job of its own type, the shards' counts summing to the manifest's with none at zero; a dropped
   job turns it red. CI.yml's `test` (Pkg.test, likewise in 3 file groups, gathered under the name
   `Julia <version> - <os>` with the coverage ratchet on the merged lcov) and `format` jobs run on the
   gate branch too; its `analysis` job (the same suite in ONE job, unsliced — the cross-check that a
   slice hides no order dependence) is skipped there and still runs on `main`.
3. **Fast-forward `main` to that commit.** `tools/githooks/pre-push` refuses a push to `main` unless
   `tools/ci_status.sh --require "Evidence (three term types)" <sha>` is green for EXACTLY the pushed
   commit: every run completed and succeeded, the evidence workflow among them. A run that is
   missing, red or still going, and an unreadable answer, are refusals. The run is not named in the
   commit: it exists only after the commit does, and amending would make `main` a commit CI never
   saw. The handoff records the run.
4. **The fallback, when CI itself is down:** a full local run (`tools/warm.sh evidence`, every term
   type), then `LOGICKERNEL_PUSH_LOCAL_EVIDENCE=<the full SHA>` on the push — the hook checks that
   it names the pushed commit, that the checkout IS that commit, and that the evidence marker says
   a full suite on every term type passed on this tree.

**The oracle is one recipe** (`.github/actions/oracle`): swipl built at the pin by
`tools/build_oracle.sh`, cached by pinned commit + build flags, put on PATH and checked to be that
build — used by CI.yml, evidence.yml and mutation.yml alike.

**LogicKernel's local paths run one Julia: the version in `tools/WARM_JULIA_VERSION`, whatever the machine
default is** (audit D-0465: the daemons, the Pkg.test-way runs and the local mutation runs ran 1.13.2 while CI's
`'1.13'` resolved to 1.13.3). `tools/lib_julia.sh` puts the bin directory of that version (juliaup's install
under `~/.julia/juliaup`) first on PATH; `tools/warm.sh`, `run_tests.sh`, `pkgtest_way.sh`, `bench.sh`,
`prepush.sh`, `mutate.sh`, `mutate_ci.py`, `mutate_sa_part.sh`, `mutate_suite.sh` and the fuzzer's test all go
through it (`tools/julia_pin.sh run CMD…` starts anything else, e.g. `tools/fuzz.jl`, under the pin). It FAILS
LOUDLY (exit 7): the pinned version is not installed (the message says `juliaup add <ver>`), the `julia` found
prints another version, or a running daemon records another one (`.warm/julia_version`, written by
`tools/warm_session.jl`; `warm.sh status` prints `julia <ver>`, and every command that uses the daemon refuses a
mismatch until it is restarted). `LOGICKERNEL_JULIA_PIN_OFF=1` switches the pin off FOR TESTS ONLY, says so, and
is refused in the pre-push bundle, `warm.sh branch-gate|preflight|evidence` and every mutation path. CI is not
touched: setup-julia resolves its own version, and `tools/lib_evidence.sh` WARNs when the pin and CI's
resolved version differ. A bump is a one-line commit of `tools/WARM_JULIA_VERSION` (with a dated note in its
comment); `juliaup default` is the machine's setting and is never read or changed by the tools.

**The mutation battery runs once per step, at its close, in CI** (`.github/workflows/mutation.yml`,
started by hand with the step's list, `tools/mutants/<step>.py`): a baseline job, ONE JOB PER MUTANT
(`fail-fast: false`), and a verdict table in the last job's summary. `tools/mutate_ci.py` applies
the local driver's rules — a target exits 1 = caught, every target exits 0 = SURVIVED, past the
limit = TIMEOUT, another code = INVALID, a declared `equivalent` must survive — and SURVIVED,
TIMEOUT, INVALID, BADMATCH, a refuted equivalence, a missing verdict and a baseline that is not
green all block. No benchmarks in CI: shared runners vary, `tools/bench.jl` stays local.
Started by PUSHING the commit to the branch `mutants/<step>` — the list is then
`tools/mutants/<step>.py` and the targets its own `TARGETS` — or by hand in Actions. (The API's
`workflow_dispatch` needs a token that may start workflows; the stored one may not: HTTP 403,
2026-10-13.)

Every guard here has planted cases in test/test_gate_split.jl: the push hook (no run found, CI green
without the evidence run, still running, red, another commit's run, unreadable, deleting `main`, a
fallback that names another commit), the partition check (a unit run by no job, by two, by a job of
another type, outside the suite; two suites; an empty one; a job that failed, died or was dropped; a
job run as the wrong slice; a static-analysis shard with no counts, a zero count, counts that do not
sum, a one-off gate run twice or never), the slices themselves (test/ci_slices.jl: total, independent
of order, balanced), the tooling shards (declared, in CI.yml's matrix, covering every mode of test_warm.sh;
the gather on a dropped, empty, red, unreadable, skipped and mis-summed shard) and the mutant verdicts (each of the eight outcomes, and what blocks).

## A full run of `tools/run_tests.sh` is the local gate

Besides the suite, a FULL run first refuses to start unless:
* the commit-msg hook above is installed;
* the tree is Blue-formatted, checked as CI's Format job checks it (`format(".")` without writing),
  with the JuliaFormatter version CI pins — read from `.github/workflows/CI.yml`, so the two cannot
  drift.

So a formatting slip stops the commit locally instead of turning CI red afterwards. A single-file
run (`tools/run_tests.sh test/x.jl`) is for iteration and skips both checks; it is never evidence.

**The warm lane is for iteration, never evidence (user, 2026-10-03).** `tools/warm.sh` keeps one
daemon with LogicKernel loaded under Revise (`tools/warm_session.jl`) for single files on every term
implementation, mutation proofs, the bench and probes. A long-lived process is where state leaks
hide — values of a type's old layout, test residue, an update that failed partway (in Core a
setting left off in a daemon faked a green result, and a polluted daemon made a bisect name the wrong
file) — so evidence is a process that started clean. The daemon follows Revise's own documentation:
* it starts from the last precompile cache and revises it to the source (`Revise.stale_load`),
  instead of re-precompiling; revision is manual (`JULIA_REVISE=manual`), before every snippet;
* a struct edit needs no restart (Julia ≥ 1.12 redefines types); the second implementation is
  tracked in `:eval` mode, so its structs and constants revise too;
* an edit to a file defining a macro, a `@generated` function or a type alias (`const Clause{T} =
  clause{…}`) re-evaluates the whole module, which Revise would not propagate otherwise;
* a failed update, a queued Revise error or a cache rewritten by another process REFUSES the
  snippet; snippets run through `invokelatest`; Revise's audit trail (`debug_logger`) is reported
  with every snippet, and a `src/` Revise is not watching refuses the daemon's start;
* `start` PRECOMPILES the current source into the daemon's depot first (no daemon is running then,
  so no cache can be refused), and `stale_load` starts from a cache that IS the source. Evidence
  compiles elsewhere, so that cache had only aged: measured, a start revised 445 methods;
* the static-analysis gate's method walk counts only methods CURRENT in this world
  (`_current_method`): since Julia 1.12 a redefined method stays in the table with its world range
  closed, and a revised daemon showed every one of them as "NOT CHECKED" (a control pins it);
* a checkout COPY (parallel mutation proofs) runs its own daemon with `LOGICKERNEL_WARM_DEPOT`: a
  depot of its own and a normal load, since `stale_load` would take the original's cache and watch
  ITS `src/` (the "not watching" guard refused exactly that, measured);
* **The idle exit and its hold** (user 2026-10-14; the hold: audit D-0461 item 3a, 2026-11-09): a daemon
  with no request for `LOGICKERNEL_WARM_IDLE_S` (3600 s) exits by itself — a fresh daemon costs about
  1900 s more than a warm one (start 317 s, JET 423 s against 14 s, the first test file's JIT 150-230 s;
  evidence/TOOLS/profile_summary.md), so lanes that wait between gates can ask for a HOLD:
  `LOGICKERNEL_WARM_IDLE_HOLD_QUEUE=1` at `start` (default 0: nothing changes) keeps the daemon alive while a
  gate branch is queued. The queue is an explicit file, `LOGICKERNEL_WARM_QUEUE_FILE` (default
  `~/code/gate_queue.txt`, written by the dispatcher: one `gate/<name>` per line, `#` comments and blank lines
  ignored, a line deleted when the branch lands) — not `lanes.conf`, whose rows are free text. A missing or
  empty queue is the old idle exit; a hold ends anyway `LOGICKERNEL_WARM_IDLE_HOLD_MAX_S` (43200 s) after the
  last request, so a stale line cannot pin ~3.9 GB for days; the queue is read at most every 30 s, only once
  idle. `warm.sh stop` is untouched, `warm.sh status` prints the setting the daemon was started with, and
  the daemon's log says `WARM LANE IDLE HOLD` once per idle spell. The rule is `tools/warm_idle.jl`, judged
  without a daemon by test_warm.sh's `lanes` mode;
* **The warm client's timeout** (audit D-0206 item 4b): a send waits 1800 s; a `file` run of
  test/test_static_analysis.jl alone waits 3600 s (`_file_timeout` in tools/warm.sh; the file takes
  32 min since SSU1), and an explicit `WARM_TIMEOUT_S` wins. test/test_gate_split.jl fails when the
  static file's timeout drops back.
* **`tools/warm.sh preflight`, before every full run (user, 2026-10-04: "do not waste time on cold
  starts"):**
  * the fast checks fail fast: Blue formatting, as CI checks it, and `port_check` — also on their
    own, `tools/warm.sh check` (seconds; user, 2026-10-13: after an edit to a header, a marker or
    the inventory, before a preflight is started at all) — and the term-scope declarations
    (`tools/term_scopes_check.jl`, audit D-0206 item 4a, 2026-10-29): every term-generic test file's
    `# TERM TYPES PER CHUNK:` line is read by test/term_scope.jl's own extractor, so a file whose
    ALL declaration names no src/ file (BLOB's test_blob.jl, A-0140: green in the branch-gate, red in
    CI's Pkg.test) fails locally. `tools/warm.sh term-scopes` runs that step alone. The branch-gate
    and the preflight run the same fast check; and the other CI-only checks that cost seconds (audit
    D-0214 finding 1): the package-level test files Pkg.test runs (`test_package.jl`: every package a
    test file loads is declared for Pkg.test; the commit-message hook; the JUnit writer), the
    Pkg.test-way run of the changed test files (`tools/pkgtest_way.sh`, audit D-0222: a fresh julia, no
    swipl, stdin from /dev/null, stdout and stderr to PIPES (audit D-0247, as CI's julia-runtest), the inert-testset guard over the result;
    within a time budget, the cold estimate being 3x the last warm time; it starts from the last precompile
    cache only if that cache is THIS checkout's, `tools/pkgtest_way_load.jl`, audit D-0249: another
    checkout's cache is refused and the run repeats in a fresh process that builds its own);
    audit D-0242: the runs go one at a time (a lock, `.warm/pkgtest_way.lock`), each in its own `systemd-run --user --scope` with
    `MemoryMax=3G` (`LOGICKERNEL_INERT_MEM_MAX`), no swap and `OOMPolicy=continue`, nested in the lane's
    slice (`_lane_slice`: lk-warm.slice, lk-warm2.slice for the second daemon, lk-warm3.slice for the third: `LOGICKERNEL_WARM_THIRD=1`, beside two others, 12 GB available, D-0276 item 4; ONE slice per daemon, 6 GB MemoryMax each, 18 GB in all, and a start in a slice another daemon holds is refused: the other daemons' slices are read from systemd, D-0287), so a runaway test process
    is killed and named `KILLED` while the daemon, a sibling in the slice, survives; the scope's peak
    memory is printed in the log and appended to `.warm/pkgtest_way/peaks.tsv`), the daemon's
    JuliaFormatter version against CI's pin, and every unit's closing assertion that the shared empty
    child vector is still empty (`_file`). The branch-gate also runs `test_gate_split.jl` and
    `test_port_check.jl` when `tools/` or `.github/` changed (the tooling job's own trigger). What stays in
    CI, and why: `evidence/TOOL-TS/handoff.md`;
  * then, while the evidence workers pre-warm for the tree (`pool`): the static-analysis gate (26 s
    warm, against ~200 s in a cold worker) and every test file changed since HEAD, on every
    implementation.
  MEASURED the day it was built: two of three cold runs (~11 min each) had failed on exactly those
  checks, port_check and JET;
  * **it FAILS CLOSED (2026-10-07, after a false green in R1d):** a step passes only when its own
    output SHOWS the verdict — a test file's summary line (`warm: <file> |`), the format and
    port_check pass lines. An empty or truncated output is NO VERDICT, a failure whatever the exit
    code (`tools/warm.sh file` exits 4). R1d's preflight had a step "pass" with an EMPTY log: a probe
    sent to the daemon meanwhile raced it (`send` had no lock; it holds `flock` now), and any other
    lost run — a crash, a killed process — would look the same. tools/test_warm.sh injects an empty
    and a cut-off output into passing runs (`LOGICKERNEL_WARM_FAULT`, `LOGICKERNEL_PREFLIGHT_FAULT`)
    and requires both to fail; mutation-proved (with the check removed, both "pass"). A commit never
    rested on a preflight: only a full `tools/run_tests.sh` in fresh processes records the evidence
    the commit hook reads, for the exact tree, and it never goes through the daemon. `send`'s lock
    covers ONE snippet (write, wait, read the verdict, in a subshell holding the lock): one held
    for the whole process deadlocked the preflight's rerun after a daemon restart, which sends
    from a subshell against its parent. tools/test_warm.sh: two concurrent senders each get their
    own verdict and output;
  * **a RUN holds the whole lane (the lane lock):** a preflight, an evidence run, or
    `tools/warm.sh locked CMD` (a mutation driver) takes `run.lock` exclusively for its whole run
    and exports `WARM_LOCK_OWNER`; its own subshells and child calls pass, and every other command
    is REFUSED (exit 5) — a probe between a preflight's steps could define a method, load a file or
    trigger Revise, and a later step would test a daemon the preflight did not set up. The marker
    counts only for the run holding the lane now (its pid in `run.owner`, alive, the lock held).
    tools/test_warm.sh: a probe during a run, and mid-preflight, is refused while the preflight's
    verdict stays its own; a forged marker bypasses nothing; a second run is refused; a run's own
    sends pass from a subshell; mutation-proved (with the check disabled, 4 cases fail);
  * **the CI gate reads through the rate limit:** `tools/ci_status.sh` uses the stored token
    whenever GitHub's anonymous answer is no run list, not only for "Not Found" — the anonymous
    limit (60 an hour, used up by a CI poll every 30 s) made every later preflight stop at
    "unreadable" (fail closed, but blind to what it was run to check); and the gate's own poll
    waits 150 s between reads (`LOGICKERNEL_CI_POLL_S`; it was 30);
  * **reading a red run, a battery and the pre-push bundle are tools** (TOOLS1, audit D-0327):
    `tools/ci_triage.sh <run>` lists the distinct failing tests of a CI or Evidence run (eight shards
    of one JET failure are one entry) in at most 40 lines; `tools/battery_table.sh <run>` prints a
    mutation battery's table and says VOID (exit 2) when its Baseline job failed; `tools/prepush.sh
    <STEP>` runs inventory, fmt, check, the fast static run, the stale-pin grep and the D-0164 term
    grep, and stops at the first failure. Both read the API through `tools/ci_api.sh` (GET only; the
    stored token is read at call time, handed to curl on stdin, never printed, stored or put in
    argv). `tools/test_ci_tools.sh` (CI Tooling job, light shard) runs them on saved real answers in
    `tools/fixtures/ci/`, with no network; every guard in it was hand-proved to fail with its check
    removed. `python3 -I tools/verdict_read.py <SHA> [--set evidence/gate_set.txt] [--json]` reads ALL
    the runs of one commit into one table (every battery's counts, blockers first: survivors with no
    owner in `evidence/survivors.tsv`, declared equivalents with no D-entry in `evidence/equivalents.tsv`,
    jobs that ended without a verdict) plus the landing checks; `--ledger` merges the survivors into the
    ledger, and `--json` carries `landable`; `tools/test_verdict_read.sh` tests it on saved answers.
    **A secret scan runs before every gate push and in CI** (SECRETS1, audit D-0340): `tools/prepush.sh`
    step 7 and the CI job `Secret scan` run `tools/secret_scan.sh <range>`, the pinned gitleaks
    (`tools/gitleaks.pin`: version, archive and binary SHA-256, from the release's published checksums
    file) over the patches of `origin/main..HEAD`. The binary is installed by the explicit
    `tools/install_gitleaks.sh` (archive checked BEFORE extraction, binary checked before install; no hook
    downloads anything at push time) into the git-ignored `tools/bin/`, and `prepush.sh` stops at step 0
    when it is missing or does not match the pin. A finding stops the push, is printed redacted (rule,
    file, line, commit) and is never allowlisted by an agent: the configuration is the built-in rules
    (`tools/gitleaks.toml`, which the scan refuses if it carries an allowlist), `gitleaks:allow` comments and
    GITLEAKS_* variables are not honoured, a `.gitleaksignore` in the repository is refused.
    `tools/test_secret_scan.sh` (CI Tooling job, light shard) generates its fake secrets at run time and
    never prints or stores one; every route above was hand-proved closed by removing its check.
  * **it RECOVERS from a stale daemon** (user, 2026-10-04: "make the gate recover, not just
    detect"). Revise can leave a deleted method alive in the daemon: Julia's method table keeps it,
    and the manifest gate's live-method filter (`which(m.sig) === m`) cannot tell it from a live one,
    so the gate reports it NOT CHECKED. That is a daemon condition, not a code failure: evidence
    runs are fresh processes and never see it (measured in V1 L2: `_decompiled!`).
    * Each NOT CHECKED name is classified from the SYNTAX TREE of every file under `src/`
      (port_check's `definitions`): STALE when no file defines it, REAL otherwise.
    * When that gate's coverage test is the preflight's ONLY failure and every name is STALE, the
      daemon restarts and the preflight reruns ONCE. The rerun's verdict is the verdict; a failure
      after the restart is reported REAL.
    * It never suppresses a NOT CHECKED: the only way to pass is a clean rerun in a fresh daemon.
      Any other failure, or a REAL name, fails at once, with the names classified;
* evidence processes compile into their own depot, `.warm/evidence-depot`, ahead of the user's
  (`_evidence_depot_path`; a bare trailing `:` would DROP `~/.julia`, measured). So a precompile for
  evidence never rewrites the cache the daemon loaded — which the daemon rightly refuses to revise
  past — and the pool warms while the daemon works;
* the daemon starts only under the PINNED swipl (tools/SWIPL_VERSION), checked in the daemon itself
  (`tools/swipl_pin.jl`); it runs with its caller's PATH, as a systemd service would otherwise start
  from systemd's own (see the evidence run below);
* the include list of src/LogicKernel.jl stays LITERAL `include("…")` lines: Revise notices a removed
  include only for a literal path (any generated list, M1's included, must write literal lines).
`tools/test_warm.sh` tests all of it (the preflight fails fast on a planted port_check violation,
fails BY THE TEST'S OWN VERDICT on a planted failing changed test file, and passes on the tree as it
is). Its stale-daemon cases go both ways:
* a daemon-only method is STALE, and the restarted rerun PASSES;
* a method loaded from source under a name no syntax tree shows (`@eval` of a built name) is
  classified STALE, but still fails after the restart, so it is REAL;
* a method defined in source by name is REAL at once, with no restart.

The verdict, Revise's refusal, Revise itself, the daemon's pin check and the PATH it is given are
mutation-proved.

**Evidence: a SHARDED run in fresh processes (user, 2026-10-03).** The suite is single-threaded and
this machine's CPU is old (a 2012 i7-3630QM, 4 cores): a full run took 10–16 min on one core, 2m44s
in CI. A full `tools/run_tests.sh` now splits it across fresh worker processes (`tools/worker.jl`,
count from cores and memory — 3 here; `LOGICKERNEL_SHARDS` overrides, `=1` the old single process):
* a unit is one test file on one term implementation; workers CLAIM units, costliest first, by an
  atomic `mkdir` in a directory made fresh for the run (`.evidence/<run id>/`), so they balance
  themselves and a killed run's claims can never make a later one skip units;
* each worker logs the exact sequence it ran; `LOGICKERNEL_REPLAY=.evidence/<run>/seq_<k>.tsv
  tools/run_tests.sh` replays one in order, in one process — never evidence;
* one precompile before any worker; workers run with `JULIA_PKG_PRECOMPILE_AUTO=0`;
* workers never load Revise, run once, and REFUSE a run whose tree fingerprint differs from the one
  they started with; `tools/warm.sh pool` pre-warms them for the current tree;
* each worker USES JET and AllocCheck once on a function of no package before it reports `ready`:
  their own compilation (18.7 s in a fresh process, measured) is then paid while the worker waits in
  the pool, not inside the timed run; nothing of LogicKernel is analysed early;
* 🔴 each worker checks the PINNED swipl where it runs (`tools/swipl_pin.jl`), refusing to start
  (exit 4) under any other, and runs with the coordinator's PATH. A `systemd-run --user` SERVICE
  starts from systemd's own environment, not its caller's: MEASURED 2026-10-04, that PATH found
  `/usr/local/bin/swipl` 10.1.12 while the coordinator's shell found the pinned 10.1.16, so the
  coordinator checked the pin in one environment and every differential of `18b0829`'s evidence run
  ran in the other — against 10.1.12. (CI, which installs 10.1.16, was green on that commit. Single-
  process runs use `--scope`, which inherits the caller's environment, so earlier evidence was
  against the pin.)
* only the coordinator gives the verdict — every shard green, every unit run EXACTLY once, the
  second implementation exercised across all shards (`_check_run`, tools/lib_evidence.sh) — and only
  it writes evidence, against the tree fingerprint taken at launch;
* each unit's COMPILE time is recorded beside its wall time (Julia's own counter, as `@time`), and
  the summary prints the run's compile share — what threads in one process would compile once, where
  three cold workers compile it three times (user, 2026-10-04: "are we using Julia multi threading");
* the summary records what the MACHINE did (user, 2026-10-04: a slow run must say whether it was
  the host): a fixed single-core probe timed before and after (about 2.0 s quiet), the steal share,
  and the clock. This VM reported 0 steal over 16 h and a fixed 2394.569 MHz, so here the probe is
  the signal.
MEASURED: 6m05s wall for the whole run (3 workers, 321/313/314 s of units each), against 16m07s in
one process just before. The longest unit is the static-analysis gate (217 s); the rest are at most
~54 s. `tools/test_evidence.sh` tests the coordinator's verdict on fixture runs (a unit skipped, run
twice, twice-and-another-never, an empty run, no sharing), a real worker refusing a changed tree
a real worker refusing a swipl that is not the pin, the machine numbers' helpers, and a worker
loading from the evidence depot (22 cases); the duplicate check, the AltTerm
check, the worker's two refusals and the PATH it is given are mutation-proved.

**The gate split (user, 2026-10-06).** The two alternative term implementations took 59% of a
cold run's unit time (1514 s of 2564 s, almost all of it compiling). CI already runs every unit on
all three implementations on every push. So the LOCAL commit gate runs only a declared subset on
the alternative ones between milestones (test/term_scope.jl), and CI keeps the full run.
* **Declarations:** every term-generic test file declares its term types per chunk in ONE line. The
  runner refuses a file without exactly one declaration of a known kind:
  * `# TERM TYPES PER CHUNK: ALL — the term layer: src/…` marks the 12 files that test the term
    layer and the primitives that walk terms (the term interface, bindings, unification, comparison
    and sort, hashing, variants, the occurs check, `$expr`), each naming the sources behind it;
  * `# TERM TYPES PER CHUNK: REFERENCE — …` marks the other 23, which run on the reference
    implementation alone in a chunk.
  One extractor (test/term_scope.jl) serves the runner, the coordinator's decision and the
  declarations check of `tools/warm.sh check` (`tools/term_scopes_check.jl`: it adds no rule, only
  the guards that it never passes on nothing and reads the runner's own tree and files).
* **The term types of a run** (`tools/term_scope.jl`, from every path that differs from
  `origin/main`, untracked files included):
  * `chunk` by default;
  * `all` when a TRIGGER changed: the term layer (the interface, the reference type, the alternative
    type and its test library), a source an ALL file names, or the gate's own logic;
  * `all` too when `LOGICKERNEL_FULL=1` marks a milestone, or with no `origin/main` to compare.
  * The coordinator hands the types to every worker in its `go` file, since workers inherit no
    environment. Every shard records the types it ran, and `_check_run` refuses a shard that ran
    others.
  * `LOGICKERNEL_TERM_TYPES_FORCE` forces them for a verification of the split itself, and such a
    run never writes evidence.
* **The condition: no gate cycle passes while the previous push is red** (`tools/ci_status.sh`,
  `_ci_gate` in tools/lib_evidence.sh):
  * The preflight reads `origin/main`'s CI first, and so does a full run, before the suite: red or
    unreadable stops it in seconds.
  * No verdict yet passes at a cycle's start. At a full run's end it is waited for (up to
    `LOGICKERNEL_CI_WAIT_S`, 1200 s), and evidence is written only for a green push.
  * `LOGICKERNEL_CI_CHECK=off` skips the check loudly, for a machine without network.
  * **A cancelled run is superseded (D-0071)** — the predicate, exactly: `conclusion == "cancelled"`
    AND `created_at` present AND some OTHER run `o`, among all the runs the API returned, has the
    same workflow (`workflow_id`; the name when the API gave none), the same `head_sha`, the same
    `head_branch`, `status == "completed"`, `conclusion == "success"` and a later `created_at`. So a
    later green commit never excuses an earlier commit's cancelled run. MEASURED 2026-10-20:
    re-pushing the tag v0.1.0-pre.1 cancelled the first tag push's CI, and the gate read the commit
    red though its re-run was green. Only `cancelled`: `failure`, `timed_out`, `startup_failure`,
    `action_required` and `stale` stay red however often they are re-run. This RELAXES the gate of
    2026-10-06 (any non-success run was red).
  * **The declared fix (user, 2026-10-11)** is the one way past a red push, for the commit that
    fixes it — until then that commit went in with the whole check switched off (`264a7f2`).
    `LOGICKERNEL_CI_FIX=<sha>` lets a gate cycle pass a RED verdict on exactly that commit, which
    must be the push the gate reads; while it is set, a green push, one with no verdict yet, an
    unreadable answer and any other commit all FAIL, so it cannot outlive the fix. The cycle
    records the commit (`.warm/CI_FIX`), and git's commit-msg hook then holds the ONE commit made
    on it to the trailer `CI-Fix: <sha>`: refused without it; refused with it unless `<sha>` is
    the commit's parent, `tools/ci_status.sh` reports that commit red, and a cycle recorded it. The
    post-commit hook removes the record: one use. Gates: test/test_gate_split.jl (the gate, on CI
    fixtures) and test/test_commit_msg_hook.jl (the trailer, in a scratch repository).
* **MEASURED:** a forced `chunk` run ran 71 units instead of 116, with 1573 s of unit time against
  2564 s (−39%), and 9.5 min wall against 14.5. The static-analysis unit now sets the floor (about
  8.5 min alone).
* **Gate:** test/test_gate_split.jl:
  * the declarations, and the parser's refusals;
  * the trigger set and the term types on fixture paths;
  * the units a REFERENCE file runs;
  * `ci_status.sh` on 22 CI fixtures (14 for the superseded cancel) and one unreadable answer;
  * `_ci_gate` at a cycle's start and after a wait;
  * `_check_run`'s term-type check.

  The preflight and a full run stop on a red fixture in under 3 s (checked). Mutation-proved — 13 of 13 caught at verdict level:
  * twelve judged by test_gate_split.jl:
    * a missing declaration taken as REFERENCE; an ALL one without sources accepted; a named
      source that does not exist accepted;
    * a changed trigger ignored; the named sources dropped from the triggers;
    * a REFERENCE file run on every implementation;
    * a failed CI run, or no verdict, read as green; another commit's runs counted;
    * an unreadable CI, or no verdict after the wait, passing the gate;
    * `_check_run` ignoring the shards' types;
  * one end to end: a worker ignoring its `go` file's types made every shard run all 117 units,
    and the coordinator refused the run.

**The mutation lane: a separate worktree** (Tooling 1, 2026-10-11; `tools/mutate.sh`,
`tools/mutate_drive.py`). A mutant is a deliberately broken line; applied in the working tree it
sat one killed driver away from a commit (measured 2026-10-08: a SIGTERM left one in
src/pl-fli.jl) and kept the tree and its daemon from anything else for the whole run.
* `tools/mutate.sh run MUTANTS.py TARGET…` applies the mutants in a second `git worktree` of the
  repository (`~/code/lk-mutants/worktree`, outside the workspace), on a detached HEAD at the main
  tree's HEAD, with the chunk's uncommitted work copied over it: what differs from HEAD, staged or
  not, what is untracked, deletions, and the two ignored files that decide what loads
  (`Manifest.toml`, `LocalPreferences.toml`).
* **The guard:** `setup` refuses unless both trees then hold the same content — the evidence
  run's own tree fingerprint, over a non-empty file list. A mutant judged on other code than the
  chunk's proves nothing about the chunk.
* **It never commits or pushes:** `.warm/MUTANT_WORKTREE` marks it, and git's own `pre-commit` and
  `pre-push` hooks (tools/githooks) refuse there and do nothing anywhere else.
* **Its own daemon**, in a depot of its own, capped at 6 GB: the main tree's daemon and its
  preflight go on meanwhile. Not beside an EVIDENCE run, whose worker count and timings it would
  change — `run` refuses while one holds the main lane (`.warm/run.kind`), and a full
  `tools/run_tests.sh` refuses to start while a mutation run holds the worktree's lane.
* **One driver for every chunk** (`tools/mutate_drive.py`): each mutant's text must match exactly
  once; the targets are whole test files, green before the first mutant and after the last; the
  verdict is the exit code (1 caught, 0 survived, anything else invalid). A chunk keeps only its
  mutant list.
* **Parallel (D-0077 item 6, 2026-10-21):** `tools/mutate.sh run-parallel N MUTANTS TARGET…` (N = 2 or 3) makes N
  mutant worktrees, one daemon each (`LOGICKERNEL_WARM_SIBLING_MUTANTS=1` lets those daemons sit beside each
  other and nothing else), runs the list round-robin over them (`MUTATE_SHARD=k/n` of the driver) and merges the
  verdicts in the list's order (`mutate_drive.py --merge`). A mutant is applied only in its worker's own tree.
  The memory rule: N × 2500 MB plus a quarter of the machine free, else exit 4. MEASURED on this 4-core VM: the
  same four mutants give IDENTICAL verdicts serially and on two workers, in the SAME time (790 s and 777 s) — a
  target that fills the cores gains nothing; a target that touches machine-wide state (test_warm.sh guard's
  systemd decoys) is not parallel-safe and must run serially.
* **The sentinel stays**, in whichever tree the mutant is applied; `tools/mutate.sh recover`
  handles both trees; `run-in-tree` is the old lane, where the commit hook refuses every commit
  while the sentinel exists. `tools/mutate.sh remove` ends it (`git worktree remove`).
* Gate: test/test_gate_split.jl builds a scratch repository and drives `setup`, the guard, the
  hooks, `recover` and `remove` on it.
* **Mutation-proved in the lane itself — 30 of 30 caught at verdict level**, its first use:
  * 24 judged by test/test_gate_split.jl and test/test_commit_msg_hook.jl — the declared fix
    passing whatever the verdict or the commit named, not recorded, falling back to the ordinary
    gate, a stale record kept; a lane read as held, as this tree's, as an evidence run, when it
    is not; the fingerprint guard comparing nothing; any worktree taken for the mutants'; a left
    mutation overwritten; the sync missing staged changes or keeping a deleted file; `recover`
    blind to the worktree; the worktree committing or pushing, no tree committing; `remove`
    removing nothing; and six on the trailer (not required, any commit, any verdict, no record,
    any shape, the record outliving its commit);
  * one of them SURVIVED first: an unmarked worktree was "refused" only because a later step
    failed, after `checkout -f` and `clean` had already run on it. The test now plants an edit and
    an untracked file there and requires both to be left alone;
  * 6 judged by `tools/test_warm.sh rss`, on the daemon's memory check below.

**The daemon's memory** (user, 2026-10-11; `tools/warm.sh` `_rss_gate`). Measured that day: after
eight runs of the static-analysis gate the daemon held 7.5 GB, the evidence run that followed got
two workers instead of three — its shard count is read from free memory — and took 33 min instead
of about 25. A gate cycle (`preflight`, `evidence`) now starts by reading the daemon's resident
set: above `LOGICKERNEL_WARM_RSS_MAX_GB` (5) the daemon is restarted, the reason printed, "rss
<n> GB > 5 GB". Every reading goes to `.warm/rss.log` — when, which gate, start or end, the size,
kept or restarted — so the growth is on record: a daemon that grows within ONE run has a leak to
find, and the restart only keeps it from costing a worker meanwhile. Gate: tools/test_warm.sh
(a planted size under, over and at a raised limit).

**A changed struct restarts the daemon** (user, 2026-10-12; `tools/warm.sh` `_struct_gate`,
`tools/struct_snapshot.py`). Measured twice on 2026-10-12 (V9d): a field added to a struct —
`choice`, then `PL_local_data` — left the daemon with a method compiled for the OLD type beside
the one for the new (src/pl-op.jl's `defOperator!`: the type sits inside a `Union` in its
signature, and Revise did not re-evaluate it), so every call failed as ambiguous. Both times it
was found by running the tests and reading the `MethodError`. Now, before a snippet is sent, the
struct definitions under src/ are compared with the ones the daemon started from (each hashed
from its `struct` line to its `end`, comments and spacing left out): a definition that CHANGED
or went away restarts the daemon, the reason printed and written to `.warm/restart.log` — "struct
changed: <name>[,<name>…]". A new struct, a comment or a re-indentation restarts nothing. A
snapshot that cannot be taken fails the send (the gate does not fail open). Gate:
`tools/test_warm.sh structs` (22 cases on a planted probe struct: new, a field added, a comment,
a type changed, made mutable, a second new one, both removed).

**The pin and the oracle are ONE commit** (user, 2026-10-11; `tools/SWIPL_VERSION`,
`tools/build_oracle.sh`). Until then the pin was a version: the local oracle was a build of
`bae881a2`, CI ran inside the image of the release 20 commits before it, and nothing held the
ported files' headers to either.
* `tools/SWIPL_VERSION` names a `version` and a `commit`. The oracle is a BUILD of that commit —
  core system, no packages, Release, GMP — made by `tools/build_oracle.sh`, the same recipe here
  and in CI, where the install is cached by the commit and the build flags (`--key`).
* **Every gate asserts it where it runs** (`_check_swipl_pin`, tools/swipl_pin.jl: the runner,
  each evidence worker, the warm daemon, CI): `swipl --version` is the pinned version AND the
  binary's `version_git` flag names the pinned commit. A release binary has no such flag and is
  refused; so is a build of another commit.
* **Every ported file cites it** (port_check `PIN-MISMATCH`): a `# UPSTREAM: swipl-devel … @
  <commit>` header at another commit is a violation.
* **A sync** moves the pin and the oracle FIRST, then ports upstream's changes file by file:
  * `sync-from:` in the pin file names the previous pin, which a header may still cite until its
    file's upstream changes are ported; a file identical at both commits moves at once;
  * **test/sync_expected_mismatch.jl** lists every differential case that differs from the new
    oracle, each with the upstream fix that clears it. A differential routes its mismatches
    through it: one on the list is expected, any other fails as before, and an entry that no
    longer mismatches is STALE and fails too — so porting a fix forces its entries out. A
    mismatch's key is the whole of it (the case, the kernel's result, swipl's);
  * the list exists exactly while `sync-from:` does, and no test file uses it without an entry
    (test/test_gate_split.jl). It is empty once the last fix is ported; the sync's last commit
    removes it and the `sync-from:` line. (The 2026-10-11 sync's list, with its functions, is in
    the history, last at `5b0c136`: the next sync starts from that file.)
* **The 2026-10-11 sync, upstream file by upstream file** (each fix's entries leave the list in
  the commit that ports it):
  * `pl-comp.c` — `97370c0e` (`arg1Key`: `H_MPQ`; the kernel already had it), `0728e8c`
    (`skipArgs`: an exact landing at the end of an `H_VOID_N` run — upstream's fix is the
    kernel's own of 2026-10-02, so the index differential now compares those predicates in full),
    `699e53c` (`analyseVariables2`: a variable goal ends the run of moved unifications),
    `27dd7c3` (`compileArgument`: `CL_HEAD_TERMS` at every moved unification; its decompiler
    part, `mark_bvar_access`, is not ported yet and comes with V9's decompiler). Upstream's new
    units: test_jit.pl `h_void_n_1`, `h_void_n_2`, `b_primary`; test_moved_ubody.pl `var_goal`
    as a head-code case; test_rational.pl `first_arg`'s answers. Mutants 4 of 4.
  * `pl-read.c` — `abdcf74` (`makeErrorTerm`: the argument is UTF-8 text; `escape_char`: the
    character itself, not its low byte), `5f50eb2` (`setErrorLocation`: the buffer is moved to
    its start only when something was read), `baf5745` (`str_number`: `0'` at the end of the
    text is NUM_ERROR — so `atom_number/2` tests the end as upstream does, without the kernel's
    extra length test), `bb2f6a2` (`read_term_options`: `cycles` and `dotlists` are
    `OPT_STDBOOL`; the kernel's scan was not affected, and both option orders are back in the
    read_term_from_atom/3 differential). `f0d9cac7` (`callCommentHook`, `comment_hook/4`) is in
    code the kernel has not ported. Upstream's new units of test_read.pl: `eof_in_quoted`,
    `undefined_char_escape` (two), `eof_in_comment`, `dotlists`, `dotlists_cycles` (three),
    `quote_eos` (the first; the second calls number_codes/2).
  * `pl-write.c` — `765ef01` (`atomType`: every character, the first included, is tested as
    an unsigned value; `writeText`: the token opens with an unsigned value — so Latin-1 atoms
    are quoted under `quote_non_ascii(true)` and `dynamic é` keeps its space), `b0eadba`
    (`bracketPairAtom`: ASCII `()` and `[]` are not bracket terms). 615 expected mismatches
    leave the list, and the round-trip test's two named exclusions are lifted. Upstream's units
    of test_write.pl (`quote_non_ascii`, `op_4`, `bracket_1..3`) are pinned in
    test/core_text/test_write_swipl.jl. Mutants 4 of 6 caught, 2 equivalent: the casts in
    `atomType`'s symbol branch change nothing while no Latin-1 code point is a symbol
    character, which a test now pins.
  * `pl-termhash.c` — `e02d93f` (`hash_compile`: `data` advances by each chunk copied, so a piece
    that crosses a block is hashed whole; hash values of such terms change). The kernel feeds it
    pieces of at most 8 bytes, so only a word straddling a block was affected. Upstream's units
    `long_atom`, `long_string` in test/core_lang/test_hash.jl; the function's pin, on upstream's
    own two texts, flipped in test/core_lang/test_termhash.jl.
  * `pl-fli.c` — `85d0cc2` (`classify_exception_p`: `error(resource_error(_), _)` is
    `EXCEPT_RESOURCE`; the bare atom is an ordinary error's formal). The stack limit's own error
    is now of the resource class, so no ordinary error replaces it while it is pending. The last
    8 expected mismatches leave the list: THE LIST IS EMPTY.
  * `os/pl-file.c` — `cd76c1a` (`get_stream_handle`: a standard alias with no stream goes to
    `noent` once, not through a second unlock). The kernel already raised
    `existence_error(stream, Alias)` there; the three `protocol` goals join the live write-family
    differential, and upstream's unit `no_protocol_out` is test/core_text/test_io.jl (new).
  * `pl-gc.c` — `ac807ba` (`f_ensureStackSpace` uses the spare stacks while an exception is
    processed). No code: the kernel has no global or trail stack to grow, and its bindings' trail
    is a vector. With the fix a swipl process no longer ends by a signal on the unification
    differentials, so both run ONE swipl process per mode again and a process that ends by a
    signal is an error. Upstream's unit `occurs_check_error_space: full_stack` needs catch/3 (V9).
  * **The commits that are not fixes** change no function the kernel has, in the ported files
    they touch: `os/pl-prologflag.c` (`9e1eddc0`,
    `d99ea669`, `ae07a733`: shared flags, the `theme` flag, `user_flags`; `setDoubleQuotes` and
    `setBackQuotes` are byte-identical at both pins), `pl-trace.c` (`099d5ce8`: `setupFind`,
    `traceAction`), `boot/init.pl` (`1619b15d`: the .qlf checks; `f0d9cac7`: `comment_hook/4`),
    `pl-global.h` (the shared-flag mutex, `comment_hook4`), `SWI-Prolog.h` (`fad80029`:
    `PLVERSION` 100117 — the kernel has no such constant; the pin file carries the version).
    Their headers moved in the last commit, with no code.
  * **FINISHED 2026-10-11**: 906 expected mismatches at the pin's move, 0 at the end; the list
    file and the `sync-from:` line are gone; every header is at `ac807ba8bcc7`. The index
    differential compares every predicate in full (its carve-out for predicates with an
    `H_VOID_N` is removed). The canonical differential's two named exclusions STAY, measured
    (50 balls a run are still named and counted): a ball holding a cut UTF-8 sequence (not
    compared; register Q1) and a string holding the character 0 (the term interface's gap, closed
    since by NUL-ATOM-1).
* **The 2026-10-13 mini-sync: `ac807ba8` → `8609e216`** (10.1.18; 26 upstream commits, 10 of them
  in `src/` or `boot/`; the pin was frozen at upstream's head when the sync started). ONE commit
  here, so no `sync-from:` line and no expected-mismatch list were needed: the pin, the oracle,
  the port and every header moved together.
  * **Ported — `pl-comp.c`:** `7dba157e` (`compileBodyEQ`, `compileBodyNEQ`: each `C_VAR` for a
    first occurrence now marks the variable, `isFirstVarSet` — six sites) and `27c742f0` (the new
    `alwaysFirstVar`: a test replaced by `I_TRUE`/`I_FAIL` under `optimise` still initialises and
    marks its variable; called by `compileBodyVar1`, `compileBodyNonVar1`, `compileTypeTest`).
    With them the kernel's own defensive initialisation is removed (decision 2's section).
  * **Header only, no function the kernel has changes:** `pl-write.c` (`c1d618a1`:
    `atomIsVarName`, `atomIsAnyVarName`, `separate_number` read a code point where they read a
    `wchar_t` unit — different only where `wchar_t` is 16 bits; the kernel walks a `String` by
    code point), `os/pl-text.c` (`266a7c07`: `PL_unify_text_units`, `PL_text_unit_offset`,
    `text_next_code`, `text_prev_code`, `text_chr` — none ported), `pl-proc.c` (`78073eae`:
    `reconsultFinalizePredicate` — the reload path, ported in src/pl-proc.jl, where the fix and
    upstream's `tests/unprotected/reload/del_clause_indexed.pl` go with it), `SWI-Prolog.h`
    (`b7c0c6b6`: `PLVERSION` 100118 — the kernel has no version constant and no `version` flag;
    the pin file carries the version. R2 adds the `version` and `version_data` flags).
  * **Not ported files:** `os/pl-fmt.c` (`c1d31af1`), `pl-string.c` (`266a7c07`),
    `pl-tabling.c` (`986463d0`, #1545), `pl-prof.c` (`fff4ff0d`), `boot/messages.pl` and
    `boot/toplevel.pl` (`1d4fc09e`: theme predicates only — no message rule or text changes, and
    the kernel mirrors neither file), `library/prolog_clause.pl` (`8609e216`).
  * **Upstream's tests taken:** tests/test.pl `control(not-3)` … `(not-7)` — in
    test/core_lang/test_firstvar_swipl.jl with four more shapes upstream's units do not reach
    (the constant on the left, two variables both met first) and one case per clause-entry
    point, under default flags AND `optimise`; tests/core_text/test_write.pl's two
    `variable_names` units (a name with a code point above 0xffff) in the write differential;
    its `float_format_non_bmp` unit needs a `float_format` other than `~h` (ported since WR2).
  * **Mutation-proved, the fix lines:** 8 of 8 caught by test_firstvar_swipl.jl — `alwaysFirstVar`
    without the mark, without `C_VAR`, and each of the six guards of `compileBodyEQ`/`NEQ`. The
    first run caught 4: the `const == Var` and `Var1 == Var2` guards had no case of their shape,
    in upstream's units or here; four cases were added and all eight rerun.
* **Backport list (upstream fixes newer than the pin `cbf4e189`)** (D-0175 item 2: port upstream's fixes,
  not our own; each entry names its upstream commit in the `# PORT:` line of the function it fixes):
  * `c6087acb` (Q6, `pl-srcfile.c source_file_property`) — **already equal, taken by PIN1 step C (PIN1, 18168e62):** `'$source_file_property'(+Unknown, loaded, -V)`
    FAILS in swipl 10.1.20 (`sf && sf->ltime != 0.0 ? unify : false`; 10.1.19 read through the NULL `sf`) and in the kernel
    (pl-srcfile.jl `sf === nothing || sf.ltime == 0.0`, written so since LB2). Rows f22, f23 of test_source_file_swipl.jl compare it live.
  * **The eight of 2026-10-29 (BP2, audit D-0221), each its own commit, one gate:** the pin file lists them as `backports:`; the
    oracle is the pin with them cherry-picked (`tools/build_oracle.sh`, committer fixed; `oracle:` names the result, version_git
    `10.1.19-9-ge0323664`, and both pin checks read it). The next full sync absorbs them.
    * `cd67bb35` (Q12, `pl-file.c newline_domain_error`, `atom_to_newline_mode`) — **ported:** open/4's invalid `newline(Mode)` is
      `domain_error(newline, Mode)` (the culprit a term reference); the refusal by name is gone. Rows e36-e39 (test_open_close_swipl.jl).
    * `1582e8b3` (Q5, `pl-arith.c ar_powm`) — **ported:** the three type checks return their error (the kernel already did; the
      DIVERGES is gone and the three float rows moved into the pinned arith-c table).
    * `8b24de91` (Q4, `pl-prims.c free_variables_loop`) — **ported:** the goal after `Module:` is dereferenced (rows m6, m7 of
      test_bagof_swipl.jl).
    * `627ecb5d` (Q2, `pl-comp.c moved_unifications`) — **ported:** `last = -1`; no bit set and no body gives `true`.
    * `1772f406` (Q7, `pl-op.c addOpsFromTable`, `scanVisibleOperators`, `current_op`) — **ported:** no priority parameter; the
      priority is matched by the enumeration's unification (rows s04, s06, s07 of test_current_op_swipl.jl; s04 moved).
    * `ea1b569b` (Q9, `pl-comp.c clause_functor`, `pl-proc.c retract`) — **ported:** `clause_functor` takes the flags; `cl` has the
      neck of the call's SSU flags (rows of test_ssu_compile_swipl.jl moved).
    * `7f8024cc` (Q1, `pl-read.c setErrorLocation`, `rawSyntaxErrorAt`) — **ported:** an unterminated quote or block comment is
      located at its opening; the string context holds the text read and the offset. The cut-UTF-8 exclusions are gone.
    * `ace539d7` (Q13, `pl-write.c writeAttVar`, `writing_attvar`) — **ported:** an attributed variable met while its own
      attributes are written is written as its name.
  * `1412ce49` (Q8, `pl-prologflag.c pl_prolog_flag5`) — **ported (Q8 mirror):** an explicit `local` scope without a
    thread-local flag table fails before the enumerator is made; the kernel has no such table, so `local` always fails
    (the state is freed). No answer changes (the old walk of the global table could not unify the scope `global` with the
    named `local` either); upstream has no unit for it, swipl 10.1.19 gives no answer; the row is the `local` query of
    test/core_lang/test_prolog_flag_swipl.jl, mutants tools/mutants/Q8.py.
  * `d4621369` (Q10, `pl-attvar.c attv_unify`) — **ported (this step):** `pl_attv_unify2_va` returns before
    the link when A2 dereferences to the attributed variable itself, and computes the link word before
    dereferencing A1 again; test/core_lang/test_attvar_store.jl (white-box, the oracle 10.1.19 hangs here),
    mutants tools/mutants/Q10fix.py.
  * `7b9d8ba1` (Q11, `pl-wam.c findCatcher`, `pl-vmi.c` b_throw call) — **ported (AV4):** each catcher is tried in its own
    foreign frame (`PL_open_foreign_frame`; 0 is an out-of-stack error), the exception reference `ex2` is made after a
    successful unify, the frame is closed when the catcher matches and discarded when it does not; the `fid` parameter
    is dropped. upstream's `failing_catchers` unit (tests/core_lang/test_exception.pl) is the row hk11b in
    test/core_lang/test_attvar_wakeup.jl; mutant AV4-K4 (tools/mutants/AV4.py).
* **The 2026-10-24 sync-2: `8e1bc111` → `cbf4e189` (V10.1.19 + one xpce bump)** (D-0123, D-0126,
  D-0137, D-0138; plunit `bdac3ecf` did not move; 79 upstream commits; 29 ported files changed, 41 markers
  in 30 functions). Every `# UPSTREAM`
  header is at `cbf4e1896275`; no `sync-from:` line is left. The oracle is a build of the pin
  (`version_git` 10.1.19-1-gcbf4e189).
  * **Ported — `call_internal_det_foreign` (pl-wam.c, `d4dfa740`):** an internal (`system`, `'$'`-named)
    deterministic variadic foreign predicate called from C runs with no frame of its own, so an error it
    raises takes the CALLER's context. Upstream calls it from `call_term` (the cleanup goals) and from
    `callProlog` under `PL_Q_PASS_EXCEPTION` (the setup goals, through `sig_atomic/1`); both are ported.
    **Changed upstream between 10.1.18 and 10.1.19**, pinned to 10.1.19 (test_cleanup_swipl.jl k39–k48):
    a setup goal `'$record_clause'(_,_,_)` raised with `context(system:'$record_clause'/3,_)`, now
    `context(system:sig_atomic/1,_)`; as a cleanup goal, now the cleanup predicate's
    (`setup_call_cleanup/3`, `setup_call_catcher_cleanup/4`, `call_cleanup/2`). A plain call did not move.
    **Its name test without a String (D-0140, after NF1):** upstream reads the name's first byte in place
    (`stringAtom(def->functor->name)[0] == '$'`); sync-2's `startswith(sym_text(…), '$')` built a
    `String` per check, +2 allocations per findall/3 and bagof/3 call (their bag's setup and cleanup).
    The term interface gained `sym_first_byte(t)::UInt8` (0x00 for `''`), read in place on `Term{G}`
    (AllocCheck), through the decoded text on `AltTerm`, conformance-tested on the three types;
    test_zero_exports.jl pins the two programs' allocations per call on the reference type.
  * **The run loop's split helpers (`7f98a32f`):** upstream moved the slow paths out of `I_ENTER`,
    `I_EXIT`, `exit_continue`, `normal_call`, `depart_or_retry_continue`, `I_TCALL` and `bvar_cont` into
    nine VMH helpers. The three that hold code the kernel ports are labels here (`normal_call_grow`,
    `exit_det_error`, `exit_watched`); the six that hold only unported code (signals, the profiler,
    `globaliseVar`, `FR_WATCHED` in `I_TCALL`) are named in their parent's NOT PORTED note.
  * **Names mirrored (Q1):** `setJumpChoice!` (pl-incl.h, `dd79d15c`: `value.pc` became
    `value.jump.pc`; `trie_offset` is compiled tries only) at `C_OR`; `moveNumber` (pl-arith.h, a
    shallow number copy) at `evalExpression`'s four result copies.
  * **Header only:** the perf refactors (`copyClauseChoice`, `copyWordsScalarUp/Down`, `setLocal`/
    `clearLocal`, the module cache of `isCurrentModule`), new fields of unported features in
    `PL_global_data`/`PL_local_data`, and the tabling-only branches (`I_CALLCLEANUP`'s `arity < 5`,
    `callCleanupHandler`'s arity 5, `CHP_JUMP`'s `TrieOffset`, two new `LOOKUPPROC`s) — each a NOT
    PORTED note at its site (Q4).
  * **The atom and functor tables** are regenerated from `src/ATOMS` at the pin (1056 atoms, 336
    functors); built-in atom indices shift.
* **The 2026-10-20 sync-1: `8609e216` → `8e1bc111`** (D-0074, D-0076; version 10.1.18 and the plunit
  submodule `bdac3ecf` did not move; 16 upstream commits). ONE commit here, no `sync-from:` line. 19 upstream files changed in the range, ONE ported:
  * **Ported — `pl-index.c` `candidate_indexes` (`8e1bc111`):** the remaining single-argument
    candidates were merged only inside `if (nassessments >= 2)`, so exactly one poor-but-useful
    argument (the parent argument of `bintree(Parent, Child)` next to a good child index) was
    dropped, and calls on it scanned every clause (upstream measured 60× on bintree18). Answers never
    changed — an index does not change answers. The merge now runs whenever any single-argument
    candidate remains; the combinations are assessed only when two or more remain. Upstream also
    frees the assessment keys, which has no equivalent here (garbage collected).
  * **Upstream's test taken:** `tests/db/test_jit.pl` `bintree` (test/db/test_jit.jl):
    `bintree(100, X)` answers 200 and the realised single-argument indexes are `[1]`. It FAILS on the
    code of `8609e216` (checked: the old `candidate_indexes!` returns a different realised set) and
    passes on the port, on all three term types.
  * **Header only (no function the kernel has changes):** `pl-rec.c` (`2744a56` `variantRecords`, a
    `memcpy` where `memcmp` was meant, which corrupted a stored trie value — the function is NOT PORTED, it arrives with the recorded
    database).
  * **Not ported files:** `pl-tabling.c`/`.h`, `pl-trie.c`/`.h`, `boot/tabling.pl` (the tabling and
    trie rewrite; when tabling is ported, port from the new version), `library/prolog_clause.pl`,
    the build and platform scripts, the tabling/trie tests.
  * **Not taken on purpose:** the performance-only restructure of pl-vmi.c and pl-wam.c (tail-calling
    VMI functions, HOT/COLD placement, store-forwarding, non-atomic frame flags, per-thread module
    cache) lies beyond `8e1bc111` (master has 91 commits past `8609e216` as of 2026-10-20); the full sync waits until L1 is finished, because it collides with
    the term boundary work.
  * **Oracle:** a build of `8e1bc111` (`version_git` 10.1.18-22-g8e1bc111); the CI cache key follows
    the commit, so the first CI run builds it cold.
* **The build runs capped.** MEASURED 2026-10-11: the recipe's first version made a partial
  clone (`--filter=blob:none`) of a LOCAL repository — an empty promisor clone in which every git
  command fetched what it lacked, and the fetch fetched again: thousands of small processes,
  20 GB in minutes, and the kernel's OOM killer took the machine. It ran as a plain background
  command, in no memory-capped unit. Now: a full clone only, `GIT_NO_LAZY_FETCH`, a partial clone
  refused, and the script re-runs itself in a scope with a memory AND a task ceiling.
* Gates: test/test_gate_split.jl (a fake `swipl` on PATH: the oracle; another commit; a release;
  another version; a pin naming no commit — in the shell and in Julia; the list's rules),
  test/test_port_check.jl (`read_pin`, `pin_violation`, and the rule on the fixture).
  Mutation-proved, 15 of 15 caught at verdict level: the shell and the Julia check each ignoring
  `version_git`, accepting any version, a release, or a suffix too short to name a commit; every
  header counted as at the pin; any commit allowed during a sync; the rule not applied; a pin file
  naming no commit; a mismatch off the list passing; a stale entry never reported; an entry
  removed; an entry that does not mismatch; an entry under another file's name.

**The static-analysis gate's own cost** (Tooling 2, 2026-10-11; test/static_analysis_manifest.jl).
The unit had grown to 19–22 min of an evidence run and 16 min of a preflight. MEASURED, testset by
testset in a fresh process on a quiet machine, before any change: 783 s, 504 s of it compiling —
and the analysis itself (Aqua, JET's package and per-entry checks, the coverage check, AllocCheck)
was about 370 s. The rest was the gate's OWN code:
* The manifest was one tuple of 1,663 entries, so a tuple type with 1,663 different element types.
  Every closure and every loop over it made Julia infer that type again: ~10 s each (probed: 9.5 s
  and 9.9 s for two closures over the tuple, 0.05 s and 0.02 s over a vector). The call-path test
  alone has 30 such closures; the duplicate check cost ~120 s more.
* A warm daemon paid it on every preflight, because each run includes the file into a new module
  and its closures are new.
* **The change:** the entries are written as before and held as a `Vector{ManifestEntry}`, one
  concrete struct type that destructures and indexes as its tuple did. The gate's code
  (test/static_analysis_body.jl, `manifest_uncovered`) is unchanged, byte for byte.
* **What is checked did not change:** the 1,663 entries dumped before and after are identical, in
  order (560 marked allocation-free); the unit passes the same 2,300 tests in the daemon.
* **MEASURED after:** a fresh process 246 s (48 s compiling); the daemon 5 min 30 s where the
  last preflight took 16 min 14 s.
* **Mutation-proved — 5 of 5 caught at verdict level**, baselines green before and after: a
  written entry twice; the conversion dropping the last entry; the conversion losing the
  allocation flag, or setting it on every entry; an allocating entry marked allocation-free.
* The unit was NOT split. A split spreads a cost over the shards; this cost was not analysis and
  is gone. Whether the unit still sets a run's floor is read from the runs' own unit timings
  (`slowest units`, printed by every evidence run), and a split is decided on those.

**The precompile workload** (`src/precompile_workload.jl`, PrecompileTools — the one allowlisted
dependency): the hot paths on `DefaultTerm`, compiled at precompile time. MEASURED (three fresh
processes each, a quiet machine): the first call of the workload in a fresh process fell from
10.0–13.3 s to 0.52–0.73 s; `using` rose from 0.02 s to 0.05 s; one precompile after a `src` edit costs
16.2 s with it against 6.0 s without — so `tools/warm.sh workload off` turns it off for one checkout
(the gitignored `LocalPreferences.toml`); CI and fresh clones keep it.

## The layout mirrors swipl-devel

Decided 2026-10-02: LogicKernel is a **full mirror** of [swipl-devel](https://github.com/SWI-Prolog/swipl-devel)
(first priority) with [scryer-prolog](https://github.com/mthom/scryer-prolog) as the second reference,
so comparing with upstream — and tracking it commit by commit — stays a mechanical job.

| upstream | LogicKernel |
|---|---|
| swipl-devel `src/pl-prims.c` | `src/pl-prims.jl` |
| swipl-devel `boot/tabling.pl` | `boot/tabling.jl` |
| swipl-devel `tests/core_lang/test_bips.pl` | `test/core_lang/test_bips.jl` |
| swipl-devel `bench/programs/derive.pl` (the `bench` submodule, repo `swipl-bench`) | `bench/programs/derive.jl` |
| scryer-prolog `src/lib/tabling.pl` | `scryer-prolog/src/lib/tabling.jl` |

* A ported **file** lives at upstream's path; a ported **function** or **test unit** keeps upstream's
  name (`!` appended when it mutates an argument). Each carries a `# PORT:` marker.
* Code with **no upstream counterpart** opens with `# ORIGINAL: <why>` and lives in the nearest SWI
  area: `src/` for source, `test/<SWI tests area>/` for its tests, `test/` root for package
  infrastructure. It may never sit at a path that shadows an upstream file, and never in `boot/`.
* Directories exist only where swipl-devel has them.

`tools/port_check.jl` enforces every rule above in the suite (with a fixture proving each check can
fail), and the workspace hook `require-logickernel-port-header.sh` catches the common mistakes at
write time. The generated table in [`port_inventory.md`](port_inventory.md) lists every port;
`tools/upstream_drift.jl` reports what changed upstream since each one.

**Where Julia forces a different name** (the only deviations, each required by the language):

| swipl-devel | LogicKernel | why |
|---|---|---|
| `tests/` | `test/` | `Pkg.test` runs `test/runtests.jl` |
| `tests/test.pl` (driver) | `test/runtests.jl` | same |
| — | `src/LogicKernel.jl` | a package's entry file must be `src/<Name>.jl` |
| — | `ext/` | Julia package extensions |
| `doc/`, `man/` | `docs/` | Julia documentation convention |

Porting this way finds defects in swipl-devel itself; they are recorded in
[`upstream_reports.md`](upstream_reports.md), an index: each is described there once upstream has
fixed it or a public issue exists.

## What is here now

| file | what | upstream |
|---|---|---|
| `src/LogicKernel.jl` | the module entry file: the include order (the code graph below follows it) and the exports (ORIGINAL) | — |
| `src/term_interface.jl` | the term interface (ORIGINAL — settled 2026-10-02; `term_type` added 2026-10-03, found by the second implementation; `sym_text`, an atom's text, added in R1a, as decided since Q-AR7; `sym_first_byte`, its first byte in place, 2026-10-24, D-0140) | — |
| `src/pl-prims.jl` | the standard order of terms: `compareStandard` for values, and on the cells (`compareStandard_cells`, `compare_descend_cells`, `is_acyclic_cells`; the term chain under bindings went in L1f f3); UNIFICATION — on the cells (`do_unify_cells`), the `occurs_check` flag's three modes, `=`, `\=`, `unify_with_occurs_check/2`, `?=`, `unifiable/3` (answers are read off the cells by `export_cells`, src/pl-comp.jl, since L1f f3); since V6b1 the type checks (`var/1` … `callable/1`) and `\==/2`; since V5d `throw/1`; since R1c `atom_number/2` (a float's text since R1e's floats); since R1e's write/1 family `skip_list` and `lengthList`; since R1e's canonical `numberVars`, `do_number_vars` (`nv_options`); since L1c sub-commit 4 UNIFICATION ON THE CELLS — `do_unify_cells` (pl-prims.c `do_unify` on locations: a global position or a slot; `_deref_loc`, `unify_simple_cells`, the cycle links on the functor cells `_link_cells!`/`_exit_cycles!`, Q2's head pair in `_push_compound_pair!`, the boundary to terms `_loc_term`), `raw_unify_cells`, `unify_ptrs_cells` — the hot callers `H_VAR`, `B_UNIFY_VV` and `PL_unify`; since group F (D-0123) FACTORIZE on the cells — `scan_shared`, `unscan_shared`, `reverse_factor_pointers`, `link_shared`, `restore_shared_functors`, `PL_factorize_term` — and `PL_var_occurs_in`, the cyclic write's; since T1 (R2) atom_length/2, name/2, atom_codes/2, atom_chars/2, number_codes/2, number_chars/2, number_string/2, char_code/2, atom_concat/3, atomic_concat/3 (`text_length`, `x_chars`, `concat`); since Y1 statistics/2 (`pl_statistics2_va`, `swi_statistics`, `qp_statistics`, `programSpace`) | `src/pl-prims.c`, `src/pl-incl.h`, `src/pl-prims.h`, `src/pl-termwalk.c` |
| `src/default_term.jl` | `Term{G}`, the reference implementation (ORIGINAL) | — |
| `test/core_lang/test_bips.jl` | SWI's own `ground/1`, `compare/3`, `==/2` tests | `tests/core_lang/test_bips.pl` |
| `test/core_lang/test_compare_swipl.jl` | live differential: `compare/3` on every pair vs `swipl` | — |
| `test/core_lang/test_term_interface.jl` | the conformance suite, run on BOTH implementations | — |
| `test/core_lang/alt_term.jl` | `AltTerm`, the SECOND implementation of the term interface (ORIGINAL), deliberately unlike `Term{G}` — an abstract type with a leaf per kind and per compound ARITY, interned symbol ids from 0, children in an `NTuple` inside a mutable struct, boxed values, fewer grounded keys, `==`/`hash` that throw; `AltTerm{true}` also shares (hash-conses) ground compounds. A correctness vehicle, not a performance one | — |
| `test/term_under_test.jl` | the implementation a TERM-GENERIC test runs on (`lk_term_type`, `lk_sym`, …); `test/runtests.jl` runs every file that includes it once per implementation, the others as `<file> [alt]` and `<file> [alt_interned]` | — |
| `bench/programs/{derive,nreverse,qsort,poly_10}.jl` | the STANDALONE CONSUMER: four of SWI's benchmark programs written on `DefaultTerm` with exported names only, beside the verbatim `.pl` files | swipl-bench `programs/*.pl` |
| `test/test_standalone_consumer.jl` | runs them: only exported names (checked by parsing), independent oracles, and identical `write_canonical` output to swipl running the upstream programs | — |
| `src/pl-index.jl` | just-in-time clause indexing, function by function: lookup, index creation, assessment, candidate indexes, the primary index, deep (list) indexes, the `indexed` property | `src/pl-index.c` |
| `test/core_lang/test_index_preds_swipl.jl` | live differential (WRAPPERS-4): 200 rows against swipl at the pin for `$candidate_indexes`, `$set_candidate_indexes`, `$set_source_files`, `$clause_from_source`, `$flush_predicate`, `$flushed_predicate`, `redefine_system_predicate` and `$predefine_foreign`, plus 9 kernel-only rows for foreign predicates | — |
| `src/pl-incl.jl` | the structs the clause store and its indexes are built from (`clause`, `clause_ref`, `clause_index`, `clause_list`, `definition`, …), the predicate table's (`procedure`, `module` as `module_t`) and the word layout of keys; THE LOCAL STACK's layout (V3): positions and upstream's struct widths, `VAROFFSET`, the frame, choice-point and foreign-frame records, the frame flags and their macros; V4a's query frame (`queryFrame`, upstream's 47 words), the argument-pointer value `argp_t`, the argument-stack entry and the builder frame, a definition's supervisor and the database's shared supervisor blocks (`PL_code_data`); V5b's exception classes (`except_class`); V6b1's type tests on a term (pl-data.h: `canBind`, `isTextAtom`, `isInteger`, …), and V6b2's `isAtom` and `isTaggedInt`; R1b's operator types and kinds (`OP_FX` … `OP_YFX`, `OP_PREFIX`, `OP_INFIX`, `OP_POSTFIX`, `OP_MAXPRIORITY`) and a module's operator table; R1c's module syntax flags (`M_CHARESCAPE`, `DBLQ_*`, `BQ_*`, `RAT_*`, `M_RDSTRING_TERM`) and `strnumstat`; R1d's text conversion results (`CVT_status`, `CVT_result`); R1f's source-file record (`sourceFile`), a clause's `line_no`/`source_no`/`owner_no`, a procedure's `source_no`, the style-check and predicate-attribute flags; since V9g-b a recorded term (`record`: the term itself, its cyclic references beside it) and the bag of a findall/3 in progress (`findall_bag`, pl-bag.c's — the local data holds the bags, so the struct is declared here); since L1b stage C1 the WORDS of the stacks (pl-data.h): every tag and storage bit, `tag`, `storage`, `valInt`/`valUInt`, `isIndirect`, the type tests on a word (other methods of the term-level tests' functions), `consInt`/`consUInt`, the indirect headers (`mkIndHdr`, `wsizeofInd`, `padHdr`, `mkBlobHdr`) and pl-gmp.h's size words (`mpz_size_stack`, `mpq_size_stack`, `mpz_stack_size`); since NF1 a frame's redo context (`fctx`), the redo tags (pl-builtin.h) and the state pool, with between/3's state (`between_state`, pl-arith.c's); since NF2 retract/1's context (`retract_context`, pl-proc.c's); since NF3 the state of current_op/3 and `$local_op/3` (`op_enum`, pl-op.c's); since R2 F1a the Prolog-flag table's types and the mask's bits (`prolog_flag`, `oneof_t`, `FT_*`, `FF_*`, `PLFLAG_*`, `prolog_flag_enum`, `prolog_flag_table`); since TAB1 TB0 the allocation pool (`alloc_pool`) and the table state of pl-tabling.h/.c (`cluster`, `worklist`, `worklist_set`, `component_set`, `tbl_component`, `tbl_status`, `suspension`, the `sindex_*` structs, `delay`, `delay_set`, `delay_info`, `delay_usage`, the `CLUSTER_*`, `SCC_*`, `*_MAGIC` and `TF_MONOTONIC_LAZY` constants as `Int`s) ; since R2 stack 1 the structs of pl-table.h (`symbol`, `KVS`, `Table`, `TableEnum`), pl-coverage.c's site records (`cov_obj`, `cov_data_state`, `ld_coverage`) and pl-prof.c's call tree (`call_node`, `ld_profile`, `ld_profile_clock`) | `src/pl-incl.h`, `src/pl-data.h`, `src/pl-global.h`, `src/pl-builtin.h`, `src/SWI-Prolog.h`, `src/pl-bag.c`, `src/pl-gmp.h`, `src/pl-arith.c`, `src/pl-proc.c`, `src/pl-comp.c`, `src/pl-op.c`, `src/os/pl-prologflag.h`, `src/os/pl-prologflag.c`, `src/pl-rec.h`, `src/pl-rec.c`, `src/pl-flag.c`, `src/pl-event.h`, `src/pl-event.c`, `src/pl-copyterm.h`, `src/pl-gvar.c`, `src/pl-tabling.h`, `src/pl-tabling.c`, `src/pl-allocpool.h`, `src/pl-wrap.h`, `src/pl-trie.c`, `src/pl-trie.h`, `src/pl-indirect.h`, `src/pl-transaction.h`, `src/pl-transaction.c`, `src/pl-thread.h`, `src/pl-idgset.h`, `src/os/pl-table.h`, `src/pl-coverage.h`, `src/pl-coverage.c`, `src/pl-prof.c`, `src/pl-mutex.h`, `src/pl-thread.c`, `src/pl-alloc.h` |
| `src/pl-comp.jl` | the head side of the clause compiler — the variable analysis of head AND body (control constructs, the branches of `;`, the goal of `\+`; V1), `compileArgument`, the `H_VOID_N` merging, the clause's literal table (V1 L2) — the head decompiler (`decompileHead`, `decompile_head`), and the code readers the index uses (`skipArgs`, `argKey`); the body compiler (V2: `compileBody`, `compileSubClause`, the LCO block), since V6b1 the type tests compiled as upstream decides (`compileTypeTest`, `compileBodyVar1`/`NonVar1`, `always`) under the compiling thread's flags (`ld`); since V6c2 `is/2` and the comparisons (the ARITH_F branch, `compileSimpleAddition`, which emits `A_ADD_FC` since V8); since V6b2 the other goals compiled inline (`compileBodyUnify`, `compileBodyEQ`/`NEQ`, `compileBodyArg3`, `compileBodyCallContinuation`, `compileBodyShift`, `is_portable_constant`): since V9a the unification family emits (`skippedVar`, and `always` under `optimise`), the rest refused until V9; since V9b the unifications moved into the head (`optimise_unify`: `annotate_unification`, `argMoveUnify`, `isUnifiedArg`, `CL_HEAD_TERMS`); since V9c its errors raised with `PL_error`, and assert/1, assertz/1, asserta/1 (`assert_term!`, `get_head_and_body_clause`, `is_neck`, `PL_predicates_from_comp`); since V5c `unify_definition` (a definition's reference, module-qualified); since R1f the consult path of `assert_term!` (a clause's file, line and owner; `overruleImportedProcedure`, `redefineProcedure`) and `record_clause`, `'$record_clause'/3`; since V9d (`;`) `compileBody!`'s frames for a disjunction with the variable tables it balances (`setVars`, `balanceVars`, `c_var`, `orVars`, `copyVarTable`), and the BODY DECOMPILER (`decompile!`, `decompileBody!`, `decompileBodyNoShift!`, `build_term!`) with clause/2 over rule bodies (`pl_clause!` with a body); since V9d (`->`) the conditionals' frames, `allocChoiceVar!` and `try_fast_condition!`, (`\+`) the negation's frame, and the decompiler's moved unifications (`mark_bvar_access`, `moved_unifications!`); since D1 clause/3, `'$clause'/4` and `'$rule'/3` (`clause_ndet`'s `ref`/`bindings`, its by-reference branch, `decompile_bindings!`, `unify_definition`'s bound-head branch) and assert/2, assertz/2, asserta/2 with the Ref of `'$record_clause'/4` | `src/pl-comp.c`, `src/pl-comp.h`, `src/pl-incl.h` |
| `src/pl-atom.jl` | since L1b stage A, the ATOM TABLE (pl-atom.c), one per database (`atoms_t`, `GD->atoms`): `struct atom`, the blocks (`allocateAtomBlock`, `fetchAtomArray`), `reserveAtom`, `same_name`, `lookupBlob`, `lookupAtom`, `rehashAtoms`, `registerBuiltinAtoms`, `lockAtoms`, `do_init_atoms!`, blob registration per database (`PL_register_blob_type`, `blob_registration`); the built-in atoms GENERATED from src/ATOMS at the pin by tools/gen_atoms.jl (1048, the empty atom first); with `ucs_atom`/`lookupUCSAtom` (pl-fli.jl), `PL_canonicalise_text`/`textToAtom` (os/pl-text.jl) and `initReservedSymbols!` (pl-ressymbol.jl). Stage C's words read it. The atom GC's sweep on the table alone is at the end of the file (`collectAtoms`, `markAtom`, `invalidateAtom`, `destroyAtom`, `unregister_atom`, `AGC_wanted`, `considerAGC` over `atoms_t.non_garbage`, `cleanupAtoms`, the dead blobs `deadBlobType`/`newDeadBlob`); `collectAtoms` has no caller, and the GC step proper (pl-gc.c, the marking from the stacks) has no code yet | `src/pl-atom.c`, `src/ATOMS`, `src/pl-incl.h` |
| `src/pl-funct.jl` | the control functors (`registerControlFunctors`, upstream's `CONTROL_F` set) and the names compileSubClause treats specially (`SubClauseNames`: `true`, `call`, the goals compiled inline, each O_COMPILE_IS functor by name since V6b2), registered once per database into the global data, which the clause compiler reads them from; since L1b stage B, the FUNCTOR TABLE (pl-funct.c), one per database (`functors_t`, `GD->functors`): `functorDef`, the blocks (`allocateFunctorBlock`, `fetchFunctorArray`), `registerFunctor`, `lookupFunctorDef`, `isCurrentFunctor`, `rehashFunctors` (with os/pl-table.h's `pointerHashValue`), `registerBuiltinFunctors` over the 333 built-ins GENERATED from src/ATOMS at the pin by tools/gen_atoms.jl (index 1 first), `initFunctors!`, which sets `CONTROL_F`/`ARITH_F` on the table's definitions; pl-data.h's `indexFunctor`, `valueFunctor`, `arityFunctor` (arity 31 and up from the table), `isAtomFunctor`, `nameFunctor` (pl-incl.jl). Nothing reads the table yet but its tests: the compiler keeps `ControlFunctors`/`_arith_functors` until stage C's words | `src/pl-funct.c`, `src/ATOMS`, `src/pl-incl.h`, `src/os/pl-table.h` |
| `src/pl-vmi.jl` | the VM instructions clauses compile to — head, body, calls, the LCO block — with upstream's flags (`VIF_*`) and operand kinds (`CA1_*`), in pl-vmi.c's order (declarations only) | `src/pl-vmi.c`, `src/pl-incl.h`, `src/pl-codetable.c` |
| `src/pl-proc.jl` | the clause database: predicates (`lookupProcedure` in the user module's procedure table, `isCurrentProcedure`, `isDefinedProcedure`, `setDynamicDefinition!`; since V9c `assert_term`'s checks `get_head_functor`, `checkModifySystemProc`, `isStaticSystemProcedure`, and `assertProcedure!`); since V5c `autoImport` and `trapUndefined` (a call from `user` reaches a `system` built-in), assert with generations, retract (the logical update view), clause garbage collection, `retract/1`, `retractall/1`; since R1f `overruleImportedProcedure`, `redefineProcedure` (the `discontiguous` and `redefined_procedure` warnings), `lookupProcedureToDefine`, `get_procedure` (`GP_DEFINE`), `'$set_predicate_attribute'/3` with `attribute_mask` and `setAttrDefinition`, registered as `PL_predicates_from_proc`; the text of a predicate in a message, `predicateName` (pl-util.c:137, with `isUserSystemPredicate` inlined) as `_autoload_predicate_name` | `src/pl-proc.c`, `src/pl-proc.h`, `src/pl-util.c`, `src/pl-index.c`, `src/pl-tabling.c` |
| `src/pl-srcfile.jl` | source files (R1f): the record of each consulted file (`lookupSourceFile`, numbered as upstream), the procedures it defines (`addProcedureSourceFile`), a clause added on its behalf (`assertProcedureSource`), `startConsult`/`endConsult`, `setAttrProcedureSource`; since the S09 stack (PROC-SRCFILE) a second consult starts a reload: `startConsult` calls `startReconsultFile`, `endConsult` calls `endReconsult`, and `unloadFile`, `registerReloadModule`, `delete_old_predicates` and `fix_module` carry it out | `src/pl-srcfile.c` |
| `src/pl-global.jl` | the database state — upstream's GD and LD, as values the caller passes; GD holds the control functors the clause compiler reads and, since V5c, the module table (`system`, `user`), LD the bindings, the trail, the `occurs_check` flag and the local stack (its cells, record pools and registers), since V9c the running query's database (`GD`, which a built-in reads), and since V5d the local stack's spare, `exception.processing`, `outofstack` and the unusable mark; since R1c `source_location`; since R1f the source files (`files.table`, `files.array`), the streams' file names, `LD->read_source`, the style checks, `modules.source`, the messages `printMessage` collects; since R1e's write/1 family the standard streams (`IO.streams`), `stream_type_check`, the numbervars frame, and the flags `unknown_option`, `write_attributes`, `character_escapes_unicode`; since L1d 8a the `=@=` walk's side vector, node buffer and agenda (`vt_node`, `vt_pairs`: pl-variant.c's `node`, `argPairs`); since Y1 the LD statistics (`ld_statistics`: inferences, the cputime/walltime bases) | `src/pl-global.h`, `src/pl-incl.h`, `src/pl-init.h`, `src/os/pl-locale.h`, `src/pl-variant.c`, `src/os/pl-file.c`, `src/pl-gc.c`, `src/pl-qlf.c`, `src/os/pl-os.c`, `src/os/pl-os.h`, `src/pl-term.c`, `src/pl-load.c`, `src/pl-fli.c`, `src/pl-trace.c` |
| `src/pl-inline.jl` | clause visibility, the database generation, key cleaning; the binding primitives `deRef`, `linkValI`, `Trail!`, `Mark`, `DiscardMark`, `NoMark`, `Undo!` (kept at or above the frozen ball's cells: `freezeGlobal!`, L1e e5a); `hasLocalSpace` | `src/pl-inline.h`, `src/pl-incl.h`, `src/pl-data.h`, `src/pl-gvar.c` |
| `src/pl-thread.jl`, `src/pl-gc.jl` | the predicate references an enumeration registers, so clause GC keeps what it can still see; since THR-QTS the timespec helpers of the queue code (a timespec is a Float64 of seconds) and the queue message (`thread_message`, `create_thread_message`, `free_thread_message!`); the message queue as upstream has it (`message_queue`: a linked list of `thread_message`s, `head` to `tail`, with `size`, `max_size`, `sequence_next`, the waiting counts, a `ReentrantLock` and two `Threads.Condition`s; `init_message_queue!`, `queue_message!`, `wait_queue_message`, `get_message!` — it unlinks the matching node wherever it is —, `destroy_message_queue!`, `free_queue_symbol`, and over the conditions `cv_timedwait` with a `Timer`, `dispatch_cond_wait`, `cv_signal`, `cv_broadcast`; `is_signalled_unblocked` and the alert record are stubs until the thread core); growing the local stack (`growLocalSpace`, `growStacks`, `ensureLocalSpace` — the only allocating path; since V5d with the spare on top, and the limit stretched by 1 MiB while an exception is processed) | `src/pl-thread.c`, `src/pl-thread.h`, `src/pl-gc.c`, `src/pl-gc.h`, `src/pl-fli.c`, `src/pl-fli.h`, `src/pl-builtin.h` , `src/pl-mutex.h`, `src/pl-incl.h`, `src/SWI-Prolog.h` |
| `src/pl-gcmark.jl` | G1 (the stack garbage collector, in pieces): the MARK phase's cell-bit helpers, `mark_variable` (pointer reversal), the term-reference roots and the per-frame marking helpers; cells are addressed by an Int (global position, or a negated local slot index); it moves and frees nothing | `src/pl-gc.c`, `src/pl-data.h`, `src/pl-incl.h`, `src/pl-fli.c` |
| `src/pl-gcwalk.jl` | G1: the drivers of the mark phase — the collector's own walk over a clause's byte code (`walk_and_mark_gc`), `mark_alt_clauses`, early reset of the trail (`early_reset_vars`), `mark_choicepoints`, `mark_environments`, `mark_query_stacks`, `mark_stacks`, `mark_phase` and `unmark_*` (pl-gc.c) | `src/pl-gc.c` |
| `src/pl-gctrail.jl` | G1: the trail half of the collector — `compact_trail`, `tag_trail`/`untag_trail`, `is_dead_attvar`, `clean_attvar_chain` (pl-gc.c) | `src/pl-gc.c` |
| `src/pl-gcsweep.jl` | G1: the sweep and the relocation chains it threads — every referrer of a marked global cell (a term reference, a frame slot, a trail entry, the global top of a mark) into the chain of the cell it references (`into_relocation_chain`, `update_relocation_chain`, `sweep_mark`, `sweep_frozen_bar`); it moves and frees nothing (pl-gc.c) | `src/pl-gc.c` |
| `src/pl-gccompact.jl` | G1: the compaction — `compact_global`, `downskip_combine_garbage`, `collect_phase`, the `unsweep_*` family and the passes that join the trail half to the sweep, pl-gc.c | `src/pl-gc.c` |
| `src/pl-gcdriver.jl` | G1: the driver — `garbageCollect`, the space check before it (`gcEnsureSpace`), the VM state at the safe point (`get_vmi_state`, `restore_vmi_state`) and the tightness check after it (`tight`, `shiftTightStacks`, `clear_unused_stack`); it owns no phase of its own (pl-gc.c) | `src/pl-gc.c`, `src/pl-incl.h` |
| `src/pl-alloc.jl` | raising a local-stack overflow — since V5d as upstream's `error(resource_error(stack), Ctx)` (`raiseStackOverflow`, `outOfStack!`; Ctx a `stack_overflow` dict for both stacks, built by `push_overflow_context` with the counts of `env_frames` and `choice_points`: the fixed keys and, with an environment frame, one of `cycle`, `non_terminating` or `stack`, the goals of `push_goal`), the spare enabled (`enableSpareStack!`), a second overflow before recovery marking the local data unusable; growing the argument stack; the global stack's limit (`ensureGlobalSpace` — L1f f2); `thread_idle/2` and `trim_heap/0` (Q10, `PL_predicates_from_alloc`) | `src/pl-alloc.c`, `src/pl-gc.h`, `src/pl-incl.h`, `src/pl-gc.c`, `src/pl-atom.c`, `src/pl-alloc.h` |
| `src/pl-wam.jl` | the local stack's operations (V3): `newChoice`, `copyFrameArguments`, the foreign frames; the record discipline — pushing a record (upstream's casts of a position), dropping the records above a lowered `lTop`; THE RUN LOOP (V4a): `PL_next_solution_guarded`, one function holding pl-vmi.c's head, exit and supervisor instructions and its backtracking and throw paths as labels, inside one `try` (`PL_next_solution`); the query API (`PL_open_query`, `PL_next_solution`, `PL_cut_query`, `PL_close_query`, `PL_exception`, `PL_current_query`); RULES (V4b): the calls and last calls (`I_ENTER`, `I_CALL`, `normal_call`, `I_DEPART`, the `L_*` block, `I_LCALL`, `I_TCALL`) and the body arguments (`B_*`, through the head's builder); since V5b the undefined procedure (`S_UNDEF`); since V6a the cut (`I_CUT`); since V6b1 the type tests (`I_VAR` … `I_CALLABLE`, `TYPE_TEST`); since V8 `A_ADD_FC`; since V9a the inline unification family (`B_UNIFY_*`, `unify_var_cont`, `debug_equals2`, `B_EQ_*`, `B_NEQ_*`, `C_VAR`, `I_TRUE`, `I_FAIL`); since V5d `b_throw`'s emergency space and `resumeAfterException` giving the spare back, and `PL_open_query` refusing an unusable local data; since V5c `getProcDefinedDefinition` where upstream calls it (`PL_open_query`, `I_LCALL`, `S_VIRGIN`); since V9d (`;`) `C_OR`, `C_JMP`, `C_VAR_N` and backtracking into a `CHP_JUMP` choice point (`shallow_backtrack`, `deep_backtrack`); since V9d (`->`) `C_IFTHENELSE`, `C_IFTHEN`, `C_CUT` (`c_cut`, `in_continuation`), `C_FASTCOND`/`C_FASTCUT` (`FASTCOND_FAILED`), `C_END`, (`\+`) `C_NOT`, `C_FAIL`, and (the local cut) `C_LCUT`, `C_LCUTIFTHEN`; since L1c compounds BUILT IN PLACE on the global stack (`B_RFUNCTOR`/`H_RFUNCTOR`/`H_LIST_FF` as pl-vmi.c's, `ARGP_GLOBAL`), read mode and the argument moves on words, `S_LIST` on words (sub-commit 2), the transitional term boundary (`_compound_term` the counted cold export with its identity memo, `_compound_word!` the counted cold import), and the ORIGINAL Julia-facing `query_answers(db, goal; limit=nothing)` with `PrologException` (stable from v0.1.0-pre.1: signature, return shape, the exception; exported) | `src/pl-wam.c`, `src/pl-vmi.c`, `src/pl-incl.h`, `src/pl-gc.c` , `src/pl-wam.h` |
| `src/pl-fli.jl` | term references: positions on the local stack inside the innermost foreign frame (`PL_new_term_refs`, `PL_new_term_ref` — the unchecked LD forms, as pl-fli.c:450-508 — `PL_reset_term_refs`, `PL_copy_term_ref`, `PL_put_term`); since ENG3 the foreign-environment check (pl-fli.c:535-550 at cbf4e189) is in the API stubs `PL_new_term_ref_api`, `PL_new_term_refs_api`, which src/pl-wam.jl `query_answers` calls; `PL_raise_exception`, with upstream's class rule since V5b (`classify_exception`, `classify_exception_p`; `error(resource_error(_), _)` is the resource class since upstream's `85d0cc2`); since V5a2 the subset built-ins use (`PL_unify`, `PL_unify_atomic`/`_atom`/`_integer`, `PL_is_variable`, `PL_put_intptr`, `PL_compare`, `PL_clear_exception`, `PL_clear_foreign_exception`); since V6b1 the type tests on a term reference (`PL_is_integer` … `PL_is_callable`, `isCallable`); since V5d the ball copied with its cycles kept as untrailed bindings (`copy_exception!`), and `has_emergency_space`; since V5c `PL_strip_module_ex`; since R1a `charCode`; since R1b `PL_get_atom`, `PL_get_integer`, `PL_get_list`, `PL_get_nil`, `PL_is_list`, `PL_strip_module`; since R1e's write/1 family `atom_to_bool`, `PL_get_stdbool`, `PL_get_bool`, `PL_get_name_arity`, `_PL_get_arg`, `PL_is_functor`; since T1 `codeToAtom`; since Y1 `PL_get_float`, `PL_get_float_ex`; since FILESEX-1 `bindForeign` and `notify_registered_foreign`, reached from a static extension's install function (src/pl-load.jl) | `src/pl-fli.c`, `src/pl-fli.h`, `src/pl-incl.h`, `src/pl-atom.c`, `src/os/pl-file.c`, `src/SWI-Prolog.h`, `src/os/pl-text.h` |
| `src/SWI-Prolog.jl` | the query API's flags (`PL_Q_*`) and return codes (`PL_S_*`); the foreign interface's types (`term_t`, `fid_t`, `foreign_t`), registration flags (`PL_FA_*`) and record (`PL_extension`); since R1c `PL_CTYPE_SPACE`; since R1d the text conversion flags (`CVT_*`), the text types `PL_ATOM`, `PL_STRING`, and since R1e every write flag (`PL_WRT_*`, as `Int`); since R1e's write/1 family the option types (`OPT_*`) and `PL_option_t` | `src/SWI-Prolog.h` |
| `src/pl-supervisor.jl` | supervisors: the code a call enters first — `S_VIRGIN` installing `S_UNDEF`, `S_DYNAMIC`, `S_MULTIFILE`, `S_TRUSTME`, `S_LIST` or `S_STATIC` (`createSupervisor`, `setDefaultSupervisor`), reset when the clauses change (`freeCodesDefinition!`); since V5c `createUndefSupervisor` | `src/pl-supervisor.c` |
| `src/pl-error.jl` | building and raising an ISO error term for the running predicate (`PL_error`, one typed method per code family: instantiation, type, domain and occurs-check errors, since V5b the undefined procedure's existence error with its caller, since V6c1 arithmetic's (`ERR_NOT_EVALUABLE`, the evaluation errors) with upstream's `pred`, `arity`, `msg`, since V8 `ERR_AR_TYPE`, and since V9c `ERR_REPRESENTATION`, `ERR_MODIFY_STATIC_PROC` and `rewrite_callable`, since R1b `ERR_PERMISSION`; `PL_type_error`, `PL_domain_error`; since R1b `PL_get_atom_ex`, `PL_get_integer_ex`, `PL_get_list_ex`, `PL_get_nil_ex`); since R1f `ERR_PERMISSION_PROC` and `printMessage` (the message collected, not printed: print_message/2 is R2's); since R1e's write/1 family `ERR_EXISTENCE`, `ERR_STREAM_OP`, `PL_get_stdbool_ex`, `PL_get_bool_ex`, `PL_unify_bool_ex`; since T1 `ERR_SYNTAX`; since Y1 `ERR_FILE_OPERATION`, `ERR_SYSCALL` (with `errno`) | `src/pl-error.c`, `src/pl-error.h` |
| `src/pl-ext.jl` | registering the built-ins in the `system` module (`initBuildIns!`, `registerBuiltins!`, `builtin_pred_flags`; pl-ext.c's FRG table `foreigns`) and their DISPATCH: sorted branch trees over the tables by call shape (`_fcall_va`, `_fcall_det`; decision 5, measured against a typed function pointer); the tables in `initBuildIns`' order (arith, comp, prims, variant, trace, read — since R1d — proc — since R1f — write — since R1e's write/1 family — op); pl-ext.c's own FRG table, since R1e's write/1 family with write/1,2, writeq/1,2, writeln/1,2, print/1,2 | `src/pl-ext.c` |
| `src/pl-attvar.jl` | `saveWakeup`, `restoreWakeup`, `restore_exception` — the pending exception set aside while `findCatcher` unifies the ball with the catchers (since V9f); `varBindConst` (L1c: the VM's `bindConst` of a global cell); `bindConst` (AV1: its attributed-variable branch is refused, a `NotPortedError` naming AV3, until AV3); since AV2 the attribute STORE — `PL_get_attr`, `link_attvar`, `make_new_attvar`, `put_new_attvar`, `find_attr`, `put_att_value`, `put_attr`, `get_attr`, `del_attr` and attvar/1, put_attr/3, get_attr/3, del_attr/2, del_attrs/1, get_attrs/2, put_attrs/2, `$attv_unify/2` (`PL_predicates_from_attvar`; `PL_is_attvar` in src/pl-fli.jl); binding and waking them is AV3's — AV1 ported their word layer (`DU_ATTVAR`/`DREF_ATTVAR`, `linkValI` by `needsRef`, the index key, the chain: `register_attvar` in src/pl-inline.jl, `reclaim_attvars` in src/pl-wam.jl) | `src/pl-attvar.c`, `src/pl-attvar.h` |
| `src/pl-rsort.jl` | `sort_r!` — the reentrant sort of `compar(a, b, arg)` (stable; one of the orders `qsort_r` may produce for elements that compare equal) | `src/pl-rsort.c` , `src/pl-rsort.h` |
| `src/pl-string.jl` | the string predicates (since T2, R2): atom_string/2, string_codes/2, string_chars/2, text_to_string/2, string_length/2, string_concat/3, sub_string/5 (`sub_text`, shared with sub_atom/5), string_code/3, get_string_code/3, split_string/4, string_bytes/3, read_string/3,5, open_string/2 (`PL_predicates_from_strings`, src/pl-ext.jl); the UTF-16 decode and `PL_text_recode` of string_bytes/3 are local to this file | `src/pl-string.c`, `src/pl-prims.c`, `src/pl-privitf.c`, `src/pl-error.c`, `src/os/pl-text.c`, `src/os/pl-text.h`, `src/os/pl-utf8.h`, `src/os/pl-file.c` |
| `src/pl-pro.jl` | `callProlog` — a goal called from foreign code, in a query of its own — and `sig_atomic/1`, through which the cleanup family runs its Setup goal (since V9g); since HALT1 also `raise_halt_exception` (the `unwind(halt(Status))` ball) and the other entries of the HALT1 block; since TOP1b also `prologToplevel`, `pl_break1`, `pl_break` (`break/0`), `currentBreakLevel` and `PL_toplevel` (`pl-fli.c`); the metacut is left out | `src/pl-pro.c`, `src/pl-fli.c`, `src/pl-funct.c` |
| `src/pl-mutex.jl` | since BOOTPRED, `with_mutex/2` (`pl_with_mutex`) in the form pl-mutex.c has for a build without threads: `once/1` through `callProlog`, the mutex argument not examined (swipl 10.1.19 examines it); since the S02 THREAD stack the mutex table, the `mutex_*` predicates and the blob callbacks are written (the stack's own rows hold them) | `src/pl-mutex.c` , `src/pl-thread.h` |
| `src/pl-init.jl` | since HALT1, `PL_cleanup`, the clean-up `halt/1` ends with, in a reduced form (`exit_status` flag, `'$run_at_halt'/0` as one query, flush of the standard streams; the command line, the saved states and the foreign hook lists are left out), `_query_run_at_halt`, `MAX_HALT_CANCELLED`; `PL_halt`, `haltProlog` and `PL_abort_process` stay in `src/pl-fli.jl` (pl-fli.c), `signal_index` and `PL_get_signum_ex` in `src/pl-setup.jl`, `halt/1` in `src/pl-prims.jl`; see the HALT1 block | `src/pl-init.c` |
| `src/pl-init.jl` (SURGE-S3) | the class-A helpers `find_longopt`, `is_boot_session`, `remove_trailing_whitespace`, `match_abi_version` (with the `BAD_HOME_*` answers), `is_hash_bang_file`, `replace_extension`, `getVarFromStream` and `PL_is_initialised` (`GD->initialised` is `gd.cmdline.initialised`); `abi_version` and `PL_set_resource_db_mem` wait for the foreign and VM signatures and a zip reader | `src/pl-init.c` |
| `src/pl-init.jl` (INIT2) | the class-A functions of pl-init.c that need no new field: `opt_append`, `setStringP`, `cleanupOptListP`, `cleanupPaths!`, `initDefaults!` (`PLARCH`), `loadStateOptions`, `emacs_module_init`, `setupGNUEmacsInferiorMode`, `version`, `arch`, `warn_bad_home`, `run_on_halt!` (`OnHalt`), `abort_sig`, `set_cleanup_timeout`, `$run_state/1` (`PL_predicates_from_init` has two entries), the home search `findHomeFromEnvironment`, `findHomeFromExecutable`, `findRelHome`, `findHomeFromFramework` (answers `nothing`); `abi_version`, `initPaths` and the resource database wait for fields and callees named in evidence/INIT1/state.md | `src/pl-init.c` |
| `src/pl-init.jl` (INIT2b) | the error family `printCrashContext`, `vfatalError`, `vsysError`, `sysError`, `fatalError`, `PL_system_error`, `PL_api_error` (the message is the caller's finished string; the three `static` variables are the database's fields `vsysError_active`, `vfatalError_active`, `printCrashContext_running`), `fatalNoResources` (without the verbose `searchHome`) and `setEarlyDefines` (with `setFileNameCaseHandlingName` of src/os/pl-prologflag.jl); `register_halt`, `PL_on_halt`, `PL_exit_hook` (INIT3: a foreign `halt_function` is a C function pointer, `Ptr{Cvoid}` from `@cfunction`, called by `run_on_halt!` through `ccall`: DIVERGES, representation only, the allowlist row `pl-init.jl ccall`; the lists are `gd.os_on_halt_list` and `gd.os_exit_hooks`) | `src/pl-init.c` |
| `src/pl-setup.jl` (INIT5) | the other signal functions of pl-setup.c: `is_fatal_signal` (`SIGFPE`, `SIGSEGV`, `SIGBUS`, `SIGILL`, `SIGSYS`), the handlers `abort_handler`, `halt_handler`, `hupHandler`, `terminate_handler`, `cgc_handler`, `terminate_on_signal!`, `initTerminationSignals!` (called by `initSignals!`), `cleanupSignals!`, `resetSignals`; also there: `alert_handler`, the signal-mask functions (`allSignalMask`, `listBlocked`, `blockSignals`, `unblockSignals`, `blockSignal`, `unblockSignal`), `emptyStack`, `gcPolicy`; left out: `agc_handler` (the atom GC it calls), `initAltSignalStack` | `src/pl-setup.c`, `src/pl-incl.h`, `src/SWI-Prolog.h` |
| `src/pl-fli.jl` (INIT7) | the hook lists and the license registry of pl-fli.c: `PL_abort_hook`, `PL_abort_unhook`, `cleanAbortHooks`, `resetForeign` (a local-data field `fli_reset_hooks`), `PL_initialise_hook`, `initialiseForeign`, `cleanupInitialiseHooks` (a database field `foreign_initialise_hooks`), `PL_license` (calls `system:license/2` once `gd.cmdline.initialised`, else keeps the pair in `foreign_pre_registered_licenses`), `registerForeignLicenses`; the function pointers are `Ptr{Cvoid}` called with `ccall` (a host's `@cfunction`; allowlist row `pl-fli.jl ccall`); `PL_initialise_tail!` calls none of them; left out: `check_*`/`in_foreign_*` (`O_VALIDATE_API`), `register_foreignv`/`PL_register_extensions*`/`PL_load_extensions`/`bindExtensions` (need pl-ext.c's `rememberExtensions`), `initForeign` (`initUCSAtoms`), `lookupLocalUCSAtom`, `_PL_yield_address`, `cleanupProlog` | `src/pl-fli.c`, `src/pl-fli.h`, `src/pl-incl.h`, `src/pl-atom.c`, `src/os/pl-file.c`, `src/SWI-Prolog.h`, `src/os/pl-text.h` |
| `src/pl-load.jl` | since FILESEX-1, the static-extension route of pl-load.c only (`activate_static_extension`, `'$activate_static_extension'/1`, the table `static_extensions`): how `use_foreign_library/1` reaches a library whose foreign half is ported to Julia (packages/clib/files.jl), the binding of its predicates being `bindForeign` in src/pl-fli.jl; the shared-object loader of pl-load.c is not ported | `src/pl-load.c`, `src/pl-error.c` |
| `src/pl-qlf.jl` | since LB3 (R2), the boot loop of pl-qlf.c with no state file (LD2): `compileFile` (see the file, read terms, `:- if`/`else`/`endif`, directives, clauses), `compileFileList`, `boot_from_source!` (pl-init.c's `bootsession` branch), `directiveClause`, `update_conditional_compilation`, the 8 write-side shells and the 14 predicates refused by name (`PL_predicates_from_wic`, src/pl-ext.jl) | `src/pl-qlf.c`, `src/SWI-Prolog.h`, `src/pl-vmi.h`, `src/pl-fli.c` |
| `src/pl-dict.jl` | since BOOTPRED, dicts as pl-dict.c lays them out (`dict`/(2N+1), tag then value/key pairs sorted by the key word): `is_dict/1,2`, `dict_create/3`, `put_dict/3,4`, `select_dict/3`, `get_dict/3,5`, `dict_pairs/3`, `del_dict/4`, `:</2`, `>:</2`, `dict_same_keys/2`, `$get_dict_ex/3`, `$get_dict_kv/4,6,8` (`PL_predicates_from_dict`) with `dict_lookup_ptr`, `dict_order`, `dict_order_term_refs`, `PL_get_dict_ex`, `pl_for_dict` and their helpers; the reader reads dict syntax since RDDICT (src/pl-read.jl), the writer's dict arm, `is_most_general_dict/1`, the public `PL_for_dict`, `b_set_dict/3`, `nb_set_dict/3`, `nb_link_dict/3` and the functional notation's `./3` wait for their steps | `src/pl-dict.c`, `src/pl-dict.h`, `src/SWI-Prolog.h`, `src/pl-fli.c`, `src/pl-index.c` |
| `src/pl-btree.jl` | since DICT-REC, `'$btree_find_node'/5` (pl-btree.c): the search library(assoc) runs on its AVL trees, `Pos = 256*256*KeyPos + 256*LeftPos + RightPos`; the one divergence: a position one past the last argument is a type error. | `src/pl-btree.c` |
| `src/pl-rec.jl` | recorded terms (since V9g-b): `compileTermToHeap` — a term taken off the stacks, as a copy whose cyclic references are kept beside it instead of in the binding store — and `copyRecordToGlobal`, which puts it back with fresh variables whose standard order is the order of upstream's cells; `erase/1` and `instance/2` (with `fixup_ssu`) of a clause reference (since D1); the recorded database (`recorda/3`, `recorded/3`, `erase/1` and `instance/2` of a record) is not ported | `src/pl-rec.c` |
| `src/pl-dbref.jl` | since R2 D1, database references: the clause blob type (`clause_blob`, registered by the database, `initDBRef!`), `lookup_clref`, `clause_clref`, `PL_unify_clref`, `PL_put_clref`, `PL_is_dbref`, `PL_get_dbref`, `PL_get_clref`, `acquire_clause_blob`/`release_clause_blob` (the `DBREF_CLAUSE` mark); the payload is the clause's number in `gd.clause_refs` (upstream: the pointer); the record blob is D2's | `src/pl-dbref.c`, `src/pl-dbref.h` |
| `src/pl-rec.jl` | recorded terms (since V9g-b): `compileTermToHeap` — a term taken off the stacks, as a copy whose cyclic references are kept beside it instead of in the binding store — and `copyRecordToGlobal`, which puts it back with fresh variables whose standard order is the order of upstream's cells; `erase/1` and `instance/2` (with `fixup_ssu`) of a clause reference (since D1); since D2 the recorded database (`recorda/2,3`, `recordz/2,3`, `recorded/2,3`, `current_key/1`, the record branches of `erase/1` and `instance/2`: lists, keys, the `recorded` state, section D2 below) | `src/pl-rec.c` |
| `src/pl-dbref.jl` | since R2 D1, database references: the clause blob type (`clause_blob`, registered by the database, `initDBRef!`), `lookup_clref`, `clause_clref`, `PL_unify_clref`, `PL_put_clref`, `PL_is_dbref`, `PL_get_dbref`, `PL_get_clref`, `acquire_clause_blob`/`release_clause_blob` (the `DBREF_CLAUSE` mark); the payload is the clause's number in `gd.clause_refs` (upstream: the pointer); since D2 the record blob (`record_blob`, registered FIRST in `initDBRef!`, `recref_record`, `acquire_record`, `release_record`, `PL_unify_recref`, `PL_get_recref`, and the record branch of `PL_is_dbref`/`PL_get_dbref`) | `src/pl-dbref.c`, `src/pl-dbref.h` |
| `src/pl-bag.jl` | the bags of findall/3 (since V9g-b): `'$new_findall_bag'/0`, `'$add_findall_bag'/1,2`, `'$collect_findall_bag'/2`, `'$destroy_findall_bag'/0` — the innermost bag of the thread is implicit, the answers are records, and the last answer is put back first; `'$suspend_findall_bag'/0` (findnsols/4,5: a nondeterministic foreign predicate) is not ported | `src/pl-bag.c` |
| `src/pl-gvar.jl` | global variables (since R2 G1): `b_setval/2`, `b_getval/2`, `nb_setval/2`, `nb_linkval/2`, `nb_getval/2`, `nb_current/2`, `nb_delete/1`, `auto_define_gvar` over `user:exception/3` (section G1 below) | `src/pl-gvar.c` |
| `src/pl-list.jl` | lists (since V9g-b): `is_list/1`, `'$length'/2`, and `sort/2`, `msort/2`, `keysort/2` over `nat_sort` — Richard O'Keefe's bottom-up natural merge sort, ported line for line over records that are indices into three vectors; `sort/4` and `'$memberchk'/3` are not ported | `src/pl-list.c` |
| `src/pl-trace.jl` | `prolog_current_frame/1` and `prolog_current_choice/1` (`PL_unify_frame`, `PL_unify_choice`) — the positions V3's oracle compares; since R2 F1c `debugmode`, `tracemode` (the debug flag) | `src/pl-trace.c`, `src/pl-trace.h`, `src/pl-incl.h`, `src/pl-thread.h`, `src/SWI-Prolog.h` |
| `src/pl-util.jl` | `isUserSystemPredicate` (a locked predicate that `user` also has) and `notImplemented` (`not_implemented(procedure, Name/Arity)`, the `ERR_NOT_IMPLEMENTED_PROC` code of pl-error.jl); `clauseNo` and `setInteger` are on the PROC-TRACE line | `src/pl-util.c` |
| `src/pl-gmp.jl` | the number core of arithmetic (V6c1): a term read as a `number` and written back (`get_rational`, `put_number`, `PL_unify_number`), the promotions, `cmpNumbers`, the doubles of a big integer or a rational (`mpz_to_double`, `mpz_fdiv`); since V8 the largest big integer (`maxBigIntSize`, `MPZ_MAX_BYTES`); since R1c `clearNumber`, and a stored NaN is the canonical `1.5NaN` (upstream's `put_double`) | `src/pl-gmp.c`, `src/pl-gmp.h`, `src/pl-inline.h`, `src/pl-comp.h`, `src/libbf/bf_gmp.c` |
| `src/pl-arith.jl` | evaluation (`valueExpression`, `evalExpression`), the functions ported (`+`, `-`, `*`, unary `-`/`+`), `check_float`, `compareNumbers`, and the built-ins `is/2`, `</2`, `>/2`, `=</2`, `>=/2`, `=\=/2`, `=:=/2` (V6c1); since V8 `>>` and `<<` (`ar_shift`), `A_ADD_FC`'s `ar_add_si`, and the integer size checks (`int_bits_ok`, `check_int_bits`); since R1a `[Atom]` (`arithChar` through `charCode`); since R1c `ar_rdiv_mpz` (a rational read) and `PL_nan`; since arith-a and arith-b the functions of arith_funcs_design.md §2 (`ar_pow`, the libm functions, `pi`/`e`/`cputime`/`random`) | `src/pl-arith.c`, `src/pl-arith.h`, `src/pl-incl.h`, `src/pl-inline.h`, `src/os/pl-os.c`, `src/pl-gmp.c` |
| `src/pl-modul.jl` | the module table (`module_table`, a vector with a name index) and any module of it, created on its first name — `system`, `user`, `$`-modules, classes, flags, the super modules (`_lookupModule!`, `lookupModule`, `isCurrentModule`, `setSuperModule` and its helpers; since V5c, MOD1) — stripping `Module:` (`stripModuleName`, `stripModule`), and what a call of an undefined predicate reads: the `unknown` flag, inherited through the supers (`getUnknownModule`, `inheritUnknown`); since R1c the syntax flags a module is created with (SWI-7's); since MOD1 `set_module/1`, `'$module_property'/2`, `'$current_source_module'/1`, `'$current_typein_module'/1` and their setters, `add_import_module/3`, `delete_import_module/2`, `ReadingSource`, `MODULE_parse` | `src/pl-modul.c`, `src/pl-incl.h`, `src/pl-util.c` |
| `src/pl-op.jl` | the operator tables (since R1b): each module's table, `system`'s holding SWI's defaults (`initOperators!`), defining an operator (`defOperator!`, `op/3`) and looking one up through the supers (`currentOperator`, `priorityOperator`); what `current_op/3` enumerates (`scanVisibleOperators!`); since NF3 `current_op/3` and `'$local_op'/3` themselves, upstream's non-deterministic foreign predicates (`current_op_ndet`, `get_op_module`, their states a pool of the local data) | `src/pl-op.c` |
| `src/pl-write.jl` | the writer: since R1c the NaN helpers the reader needs (`NaN_value`, `make_nan`: `1.5NaN`); since R1d the quoting rules the parser asks of a quoted name (`unquoted_atom`); since R1e's core the WRITER — the quoting rules with write options (`atomType`, `unquoted_text`, `bracketPairAtom`, …), the token layer (`needSpace`, `PutOpenToken`, `PutToken`, `putQuoted`), atoms, strings, integers, rationals and `'$VAR'`, `writeTerm2`'s state machine over an explicit stack (operators, block operators, lists and the dotted notation, `{}`, bracket pairs), `writeTopTerm` (a cyclic term refused; since group F, D-0123, written `@(Template, Substitutions)`) and `PL_write_term`; since group F `callPortray` calls user:portray/1 and write_term's `portray_goal`; since AV10 `writeAttVar`'s `attributes(portray)` calls `'$attvar':portray_attvar/1`; since R1e's floats `format_float` (Ryu's digits in pl-write.c's layout), `format_special_float`, `writeNaN`, `writeINF`; since R1e's write/1 family nl/0,1, write_term/2,3 (`pl_write_term3`, `bind_varnames`), write/writeq/writeln/print /1,2 (`do_write2`), since R1e's canonical write_canonical/1,2 | `src/pl-write.c`, `src/pl-incl.h`, `src/os/pl-utf8.h`, `src/pl-fli.c`, `src/pl-atom.c` |
| `src/pl-read.jl` | the reader (R1); since R1c its SCANNER: the Unicode classifiers over the map (`PlBlankW`, `PlIdContW`, …), the read buffer, `raw_read` (one term's text from a stream: comments dropped, positions kept, quoted items as written, the full stop), syntax errors with their location (`string(Text, CharNo)`, `file(…)`), numbers (`str_number`: every base syntax, digit groups, `1r3`, floats with `Inf`/`NaN`, other scripts' digits), escapes and quoted text (`escape_char`, `get_string`), the variable table (`lookupVariable`), the tokeniser (`get_token`); since R1d the PARSER — the term stack and `readValHandle` (the variables' order is swipl's), the operator queues and their resolution (`isOp`, `modify_op`, `can_reduce`, `must_reduce`, `reduce_op`, `build_op_term` with block operators), `complex_term`'s state machine, the list, bracket and compound readers, `read_term` — and `atom_to_term/3`, `term_to_atom/2`, `term_string/2` (both directions since R1e: the write through `PL_write_term`); since R1f `read_clause` (the consult's read: singletons reported, a syntax error reported and the next clause read), `check_singletons` and its kin, `reportReadError`, `LD->read_source`; since R1e's canonical `read_term_from_stream` with `read_term_options` (read_term_from_atom/3), `bind_variables`, `check_singletons`' list | `src/pl-read.c` |
| `src/pl-umap.jl` | the Unicode map (since R1c): the syntax category and display width of every code point (`uflags_map`), its POSIX class (`uctype_map`, `ctype_to_flags`), the decimal digit runs, the paired brackets and quotes — data GENERATED from pl-umap.c by `tools/gen_umap.jl`, byte for byte — and their lookups (`uflagsRaw`, `uctypeRaw`, `pl_pair_lookup`) | `src/pl-umap.c`, `src/Unicode/prolog_syntax_map.pl` |
| `src/os/pl-utf8.jl` | UTF-8 over a byte buffer (since R1c): decoding (`utf8_get_char`, `_PL__utf8_code_point`), encoding (`utf8_put_char`), skipping | `src/os/pl-utf8.c`, `src/os/pl-utf8.h` |
| `src/os/pl-ctype.jl` | the ASCII character types (since R1c): `_PL_char_types` and the `is*` macros (`toLower`, `makeLower` since DWIM1); `isBlankW` through the Unicode classes | `src/os/pl-ctype.c`, `src/os/pl-ctype.h` |
| `src/os/pl-string.jl` | `digitValue` (since R1c), a digit's value in a base | `src/os/pl-string.c` |
| `src/os/pl-stream.jl` | the IOSTREAM subset (since R1c; user, 2026-10-07): a stream with upstream's buffer discipline (the undo area, `S__fillbuf`, `S__flushbuf`), characters in its encoding (`Sgetcode`, `Speekcode`, `Sputcode`, `Sungetc`), the position record (`IOPOS`, `Supdatepos` with ANSI escapes and wide characters), the error flags, memory streams (`Sopenmem`), string streams (`Sopen_string`) and a Julia IO (`Sopen_julia_io`: a file or a buffer, since R1e's write/1 family a terminal or a pipe; a failing IO is a write error); since TOP1b E the record of a wrapped stream (`wrappedIO`, `pl-file.c`) | `src/os/pl-stream.c`, `src/os/SWI-Stream.h`, `src/os/pl-file.c`, `src/os/pl-utf8.h`, `src/os/pl-locale.h` |
| `src/os/pl-text.jl` | the text a term holds (since R1d): `PL_get_text` — an atom, a string, an integer or a rational, a code or character list, since R1e's floats a float (`format_float`) — with its errors, and a stream reading it (`Sopen_text`); `PL_chars_t`; since T1 unify with a text, compare, concatenate (`PL_unify_text`, `PL_unify_text_range`, `PL_cmp_text`, `PL_concat_text`, `PL_mb_text`), `CVT_VARNOFAIL`; DIVERGES, pl-text.c: a text from an atom or a string is UTF-8 and canonicalised by its consumer; since CLAATOM `is_identifier_text` (pl-atom.c, placed here because `PL_chars_t` is defined here) | `src/os/pl-text.c`, `src/os/pl-text.h`, `src/pl-atom.c` |
| `src/os/pl-file.jl` | the file an open stream reads (R1f): `fileNameStream`, `setFileNameStream` — pl-file.c's stream context, the part the loader needs; since R1e's write/1 family THE STANDARD STREAMS — `initIO` over stdin/stdout/stderr (decision 2a), the host's `set_standard_stream!`, an output stream by alias (`getOutputStream`, `get_stream_handle`, `check_stream_mode`, `checkStreamType`) with upstream's errors, `streamStatus` and `reportStreamError`; since MOD2 a standard stream over the OS file descriptor when Julia's stdX is none the stream layer holds (`_std_io`, pl-stream.c `S__iob0`) | `src/os/pl-file.c`, `src/os/pl-file.h`, `src/pl-global.h`, `src/os/pl-stream.c`, `src/pl-incl.h`, `src/pl-privitf.c`, `src/os/pl-prologflag.c`, `src/os/SWI-Stream.h`, `src/SWI-Prolog.h` |
| `src/os/pl-fmt.jl` | formatted output (since R2 O1A): `format/1,2,3`, `format_predicate/2`, `current_format_predicate/2` — `do_format` and the column machinery (`format_state`, the pending fill points), `formatInteger` and `formatFloat` (section O1A below) | `src/os/pl-fmt.c`, `src/os/pl-fmt.h` |
| `src/os/pl-option.jl` | option lists (since R1e's write/1 family): `PL_scan_options` over `PL_option_t` tables — `Name(V)`, `Name = V`, a bare Boolean `Name`; unknown options ignored, warned about or an error, as the `unknown_option` flag says; `get_optval` | `src/os/pl-option.c`, `src/os/pl-option.h` |
| `src/os/pl-prologflag.jl` | Prolog flags: `setBackQuotes`, `setDoubleQuotes`; since R2 F1a the flag table (`setPrologFlag`, `initPrologFlags!` with the flags of `initArith`, `initClauseIndexing` and tabling), the mask of the fast Boolean flags (`truePrologFlag`), `current_prolog_flag/2` and `'$current_prolog_flag'/5`, `PL_current_prolog_flag`, `PL_get_prolog_flag` | `src/os/pl-prologflag.c`, `src/os/pl-prologflag.h`, `src/pl-atom.c`, `src/pl-fli.c`, `src/pl-incl.h`, `src/pl-read.c`, `src/pl-tabling.c`, `src/pl-index.c` |
| `src/os/pl-codelist.jl` | the text of a code list or a character list (since R1d): `codes_or_chars_to_buffer`, with its partial, wide and non-code results | `src/os/pl-codelist.c` |
| `src/os/pl-os.jl` | the operating-system layer (Y1): `CpuTime` (moved from src/pl-arith.jl), `WallTime`, `getenv3`, `Setenv`, `Unsetenv`, `Pause`, `CPU_USER`/`CPU_SYSTEM`, the Linux `CLOCK_*` ids; the C library by `ccall` (`clock_gettime`, `setenv`, `unsetenv`) | `src/os/pl-os.c`, `src/os/pl-os.h` |
| `src/os/pl-files.jl` | file names and deleting a file (Y1): `get_file_name`, `PL_get_file_name`, `RemoveFile` (`remove(3)` by `ccall`), delete_file/1 (`PL_predicates_from_files`) | `src/os/pl-files.c`, `src/os/pl-files.h`, `src/os/pl-file.c`, `src/os/pl-file.h` |
| `src/os/pl-glob.jl` | wildcards and file-name expansion (LB2b): `compilePattern`, `matchPattern`, wildcard_match/2,3, `expand`, expand_file_name/2, directory_files/2 (`PL_predicates_from_glob`) | `src/os/pl-glob.c` |
| `src/pl-sys.jl` | the system built-ins (Y1): getenv/2, setenv/2, unsetenv/1, get_time/1, sleep/1, shell/2 (Q10; `System`, src/os/pl-os.jl) (`PL_predicates_from_system`); setlocale/3 (CT1a, `PL_predicates_from_ctype`) | `src/pl-sys.c`, `src/os/pl-ctype.c` |
| `src/pl-dwim.jl` | since DWIM1 (R2), pl-dwim.c's two foreign predicates: `dwim_match/3` (`pl_dwim_match`, pl-ext.c:155) and `'$dwim_predicate'/2` (`pl_dwim_predicate`, NDET, pl-ext.c:156) over `dwimMatch` and its rules (`oneTypo`, `twoTransposed`, `oneInserted`, `differentSeparated`, `subWord`, `subwordsTransposed`) on NUL-terminated byte vectors (the C strings); the text of an argument is `PL_get_chars(CVT_ALL)` as ISO Latin-1 (`_dwim_chars`: a character above 0xFF fails silently), the name of an atom `stringAtom` (`_dwim_stringAtom`: a wide atom is read as UTF-32LE bytes up to the first NUL, as swipl's rows show); `dwim_match/2` is Prolog (boot/syspred.pl) | `src/pl-dwim.c` |
| `src/pl-setup.jl` | `emptyStacks`: a new local data's stacks, with one foreign frame at the base; since V5d `allocStacks`/`init_stack` (the local stack's spare reserved above `max`) and `trim_stack`/`trimStacks` (the spare given back after an exception); the signal tables (`sig_handler`, `initSignals!`, `prepareSignal!`) and the stack parameters (`initStackParams`) of the database, `$on_signal/4`, `$set_prolog_stack/4` and `trim_stacks/0` (Q10, `PL_predicates_from_setup`; no OS signal is installed or delivered) | `src/pl-setup.c`, `src/pl-incl.h`, `src/SWI-Prolog.h` |
| `test/core_lang/test_rules_swipl.jl` | V4b's gate: nreverse and an execution differential over random rule clauses identical to swipl (answers and determinism), the body family covered; a call failing before its frame is filled; positions after deterministic exits (MQ6) pinned and live, with the record pools held to the live records; flatness of the last-call optimisation (and its absence growing the stack); open/next/close cycles at their baseline; warm, calls and exits allocate nothing | — |
| `test/foreign/test_builtins_swipl.jl` | V5a2's gate: the built-ins' registration; the first users as queries against a live swipl (600 random goals × 3 `occurs_check` modes), from clause bodies, and the position built-ins pinned to libswipl | — |
| `test/core_lang/test_arith_swipl.jl` | V6c1's gate: SWI's test_arith.pl units for what is ported; the error order and terms; a bound `is/2`; the rounding to double; a live differential of 600 `is/2` goals and 300 comparisons; the interims (Q-AR1, Q-AR7) and, since V5d, Q-AR8's real cyclic culprit; the kernel-only terms | — |
| `test/foreign/test_typetests_swipl.jl` | V6b1's gate: the type tests and `\==` registered; the truth table of the eleven tests on thirteen values, called, inline and as a body call, pinned to swipl and live; kernel-only terms | — |
| `test/foreign/test_exceptions_swipl.jl` | V5b's gate: an undefined procedure's error, return codes and caller pinned to libswipl; the exception classes and `PL_raise_exception`'s rule against a live swipl's `'$urgent_exception'/3` | — |
| `test/foreign/test_query.jl` | V4a's query API: answers, return codes and determinism; the supervisors; positions identical to swipl's; nested queries; cut against close; a closed `qid`; exceptions caught and passed; the stack limit's `resource_error` at the boundary (since V5d); clause GC under a running query; warm allocation | — |
| `test/foreign/test_query_answers.jl` | L1c's Julia-facing helper `query_answers(db, goal; limit=nothing)` (stable from v0.1.0-pre.1 — signature, return shape, `PrologException`; exported; `db` the engine, which carries its database): the answers as swipl's (`_rswipl`), `limit`, `limit=0` running nothing and a negative `limit` refused, an unbound variable returned fresh, a goal that is not an atom or atom-headed compound refused, an uncaught exception thrown as `PrologException` with the frame discarded, 10^4 queries leaving `gTop`/trail/`lTop` at baseline (the frame DISCARDED, mutation-proved) | — |
| `test/foreign/test_readme_example.jl` | the README's "Using it from Julia" block, read from README.md as published and run in a module of its own: each claim in its comments (the load's `(:ok, nothing, [])`, the answers, `limit=1`, the exception's ball) and the answers against swipl's for the same file and goal | — |
| `test/core_lang/test_compound_cells.jl` | L1c white-box: the cold import copies a term onto the stack (one variable twice in one write is one cell, two writes are two: L1f f3-2's write-local map); the export memo it pinned went in L1f f3 | — |
| `test/core_lang/test_head_unify_swipl.jl` | V4a's differential: head unification of random and pinned fact queries identical to swipl under `occurs_check` false, true and error (the error term included), every head instruction exercised in each mode; since V9a the same for body unification (22 cases, every instruction of the family; the cyclic `X = f(X)` pinned) | — |
| `test/db/test_index_argv.jl` | a bound argument narrows the index through both argument views (frame and term), dereferenced | — |
| `test/core_lang/test_local_stack.jl` | V3's tests: positions identical to swipl's (frame and choice-point placement, pinned and live), the record discipline, foreign frames and term references, growth, and that the primitives allocate nothing warm | — |
| `src/pl-hash.jl` | MurmurHash2, for multi-argument keys and the term hashes | `src/pl-hash.c`, `src/pl-hash.h` |
| `src/pl-variant.jl` | `=@=` (`is_variant_ptr`): the argument agenda and the two-way variable correspondence; under bindings (`ld`, V5a1) upstream's node numbering — `var_id`, `term_id`, `Root`, `isomorphic`; `init_agenda`, `univ` and `reset_terms` are named functions (SURGE-S8) | `src/pl-variant.c` |
| `src/pl-termset.jl` | term sets (SURGE-S8): a set of term references ordered by the address of their cell, an AA tree (`skew`, `split` as `termset_split`) over chunks of 256 nodes: `new_term_set`, `term_set_insert`, `term_set_contains`, `term_set_destroy` | `src/pl-termset.c`, `src/pl-termset.h` |
| `src/pl-copyterm.jl` | `copy_term/2`, `copy_term_nat/2`, `duplicate_term/2` (attribute-free): one bottom-up walk over values with an explicit work stack — variables renamed consistently, a compound with no variable below SHARED (`copy_term`) or rebuilt (`duplicate_term`), a cyclic term (through the binding store) copied as a fresh variable bound to the copy | `src/pl-copyterm.c` |
| `src/pl-ressymbol.jl` | reserved symbols (SWI-7's `[]`): `isReservedSymbol`, `compareReservedSymbol`, their rank, `ATOM_nil`'s index key; the reserved set and what is not ported; and Q2's reserved functor `$expr/n` (literal 0 in `H_FUNCTOR`'s operand since V1 L2, DIVERGES) | `src/pl-ressymbol.c` |
| `test/db/test_procedures.jl` | V1's predicate table: one procedure per functor and database, `[]` apart from `'[]'`, `:- dynamic`, defined = a `PROC_DEFINED` flag or a clause visible now | — |
| `test/compile/test_body_code_swipl.jl` | V2's differential: whole-clause code (operands by kind, the LCO label) identical to swipl's on pinned clauses, 400 random rule clauses, and nreverse and qsort as swipl consults them; V2's refusals and swipl's `type_error(callable, Body)` (raised with `PL_error` since V9c); clause/2 and retract/1 on rules | — |
| `test/compile/test_call_operands.jl` | V1's call operands: `lookupBodyProcedure` (the database's procedure; non-callable goals refused as swipl refuses them, `$expr/n` too), the clause's procedure table, `Output_3`/`Output_n` | — |
| `test/compile/test_decompile.jl` | V1 L2's own tests: each literal decompiled exactly, kind included; random heads back as variants; the table referenced once per literal and `argKey` equal to the argument's key on the words (`ix_key`; the term `indexOfWord` until 2026-10-23); `NUM_OTHER` as an opaque literal | — |
| `test/core_lang/test_expr_functor.jl` | Q2's own tests: `$expr/n`'s standard order, its head code, the index keeping it a wildcard (top level and among same-functor clauses), unification and `=@=` child by child | — |
| `test/core_lang/test_sort.jl` | SWI's own `reserved` unit: `[]` sorts before text atoms | `tests/core_lang/test_sort.pl` |
| `test/compile/test_portable_smallint_swipl.jl` | `is_portable_smallint` under `portable_vmi`, and the tagged-integer range against a live swipl's flags | — |
| `src/pl-termwalk.jl` | the term agendas: the pre-order walk the variant digests use, the plain one `var_occurs_in` uses, the two-term one `do_unify` uses; since L1c sub-commit 4 the two-term agenda on global POSITIONS (`cell_agendaLR`: `do_unify_cells` walks argument cells) | `src/pl-termwalk.c` |
| `test/core_lang/test_acyclic_cells.jl` | L1d step 3: `is_acyclic` on CELLS (`ph_acyclic_mark_cells`/`ph_acyclic_unmark_cells`, ACYCLIC_TEMP_MASK = FIRST_MASK, ACYCLIC_PERM_MASK = MARK_MASK on the functor cells) — acyclic (a 10^4 list, a DAG) and cyclic (self, last-argument, inner-argument, mutual) terms, every mark cleared; the keyed-variable boundary counted; compare_std's guard: a linked acyclic pair ordered alike, every functor cell intact after a linked compare | — |
| `test/core_lang/test_occurs_cells.jl` | L1d step 2: the occurs check on CELLS (`var_occurs_in_cells`, `unify_with_occurs_check_cells`) — `X = f(X)` directly and through a head, a cycle made through the trail walk, the error's ball, unify_with_occurs_check/2, in each `occurs_check` mode against swipl; no functor cell left with FIRST_MASK; the keyed-variable boundary counted | — |
| `test/core_lang/test_compare_cells.jl` | L1d step 1: the standard order on CELLS (`compareStandard_cells`) — compare/3, ==, \==, @< and the VM's B_EQ/B_NEQ forms over a corpus of pairs against swipl; rational trees equal and ordered with every functor cell restored; Q2's `$expr/n` first (kernel-only); the keyed-variable boundary; `==` on two lists makes no cold export | — |
| `test/core_lang/test_zero_exports.jl` | the L1c plan's condition 3: one call of swipl's benchmark programs nreverse and qsort (bench/programs) leaves the three counters of the term boundary unchanged — `cold_exports`, `cold_imports`, `cold_vars`; the first call's traffic and the export memo's entry count reported | — |
| `test/core_lang/test_var_identity.jl` | L1c sub-commit 6: a variable is its KEY — two reads of one cell (two terms since `_cell_var` builds on demand) act as one variable in the term-level unifier, the standard order, copy_term, the occurs check, the writer's names, numbervars and the variable collectors of term_variables/2 and bagof/setof | — |
| `test/core_lang/test_index_words.jl` | L1c sub-commit 5: first-argument indexing from WORDS — the key read on a word equals the compiler's `argKey` of the same term (and, for atoms, functors, lists and tagged integers, the word itself; the term `indexOfWord` until 2026-10-23) for every word form (atoms, `[]` vs `'[]'`, compounds, `[|]/2`, the `$expr` wildcard, value-table values), unbound cells and reference chains, the keyed-variable boundary; the deep descent through a compound's argument cells (`argv_cells`); a deep-indexed call makes no cold export, its answers swipl's | — |
| `test/core_lang/test_unify_cells.jl` | L1c sub-commit 4: `do_unify_cells` — the binding direction (only global cells are bound, the higher to the lower, both argument orders, no global → local reference, the slots untouched), the simple cases and compounds against swipl through the head and body paths, the partial-binding contract, rational trees with every functor cell restored, Q2 (kernel-only), the keyed-variable boundary, the zero-export meter of a head unification | — |
| `test/core_lang/test_unify.jl` | SWI's own `unify`, `can_compare` and `unifiable` units (rational trees included) but unify_fv and gc_1 | `tests/core_lang/test_unify.pl` |
| `test/core_lang/test_occurs_check.jl` | SWI's own occurs-check units in all three modes but the attributed-variable ones | `tests/core_lang/test_occurs_check.pl` |
| `test/core_lang/test_module_path.jl` | V5c's units: the module table (`system`, `user` and its super, other names refused until R2), a definition's module index, `autoImport` and `trapUndefined`, `unify_definition`'s qualification, `PL_strip_module_ex` | — |
| `test/core_lang/test_op_swipl.jl` | R1b's gate: the operators visible from `user` as a set against swipl's `current_op/3` (boot's `$` the one difference), `currentOperator` and `priorityOperator` by kind, `op/3`'s outcomes and errors identical to swipl's, and a cancelled kind hiding `system`'s | — |
| `test/core_lang/test_read_swipl.jl` | R1c's reader gate: `atom_number/2` on every number syntax and generated texts, `raw_read` against `'$raw_read'/2`, raw syntax errors and their `string(Text, CharNo)` against `term_to_atom/2`, escapes, and the tokens (`[]` vs `'[]'`, `{}`, strings, `0'c`, `1r3`); `const_nan` is `str_number`'s `1.5NaN`; an atom holding the character 0 | — |
| `test/files/test_stream_swipl.jl` | R1c's stream gate: memory and string streams round trip, peek and push-back, a Julia IO; the position record (character, line, line position, byte) against swipl's `stream_position_data/3` on `open_string/2` | — |
| `test/files/test_load_swipl.jl` | R1f's loader gate: 13 case files consulted by the kernel and by swipl — the message TERMS (`message_hook/3`; the compiler's warnings among them since R1g), the load's status, every solution of the case's predicates and their dynamic flag; the bench programs' answers; a loaded predicate's source record; the refusals | — |
| `test/db/test_clause_ref_swipl.jl` | R2 D1's gate: `assert/2`, `asserta/2`, `assertz/2`, `erase/1` and the Ref of `'$record_clause'/4` as program rows against swipl 10.1.19 (the assert2 unit of `test_dbref.pl` included), and white-box testsets of the clause blobs | — |
| `test/db/test_record_swipl.jl` | R2 D2's gate: `recorda/2,3`, `recordz/2,3`, `recorded/2,3`, `current_key/1` and the record branches of `erase/1` and `instance/2` as program rows r01-r101 against swipl 10.1.19 (two byte-identical pins), and white-box testsets of the record blob, the lists, the key words and the references of a list | — |
| `test/core_text/test_roundtrip_swipl.jl` | R1f's round trip, both directions (kernel writes → swipl reads, swipl writes → kernel reads) over R1d's and R1e's hand corpora, the four bench programs' clauses and 2,000 random terms; nothing excluded but the texts a side cannot read (texts holding the character 0 round-trip since NUL-ATOM-1); floats round-trip since R1e's floats (the exclusion lifted), and 22 floats in operator contexts | — |
| `test/core_text/test_atom_nul_swipl.jl` | NUL-ATOM-1: atoms whose text holds the character 0 through a program (test_atom_nul_swipl.pl) against swipl's answers (the .out): making and taking apart, writeq and read-back, format, the standard order, term_hash/2, first-argument clause selection; and the `C0 80` escape of the interface `Symbol` itself | — |
| `test/core_text/test_float_write_swipl.jl` | R1e's float gate: `format_float` against swipl's write/1 on 500,943 floats (400,000 random bit patterns, 100,000 random short decimals, the edge cases); ±Inf and NaN read and written (a NaN term is canonical); the kernel reads its own text back bit for bit; the callers | — |
| `test/core_text/test_write_family_swipl.jl` | R1e's write/1 family gate: 250 corpus terms and 1,000 random terms, each written by 40 calls (write/1,2, writeq/1,2, print/1,2, writeln/1,2, write_term/2 with 30 option lists, write_term/3), and 91 hand goals (every stream error, every option error, `variable_names`, max_depth/max_text/truncated, fullstop, nl/0,1) — each compared with swipl on user_output, user_error and the verdict; since group F (D-0123) 20 print/1 goals with a user portray/1, each on a database of its own; a standard alias with no stream pinned (internal record #13); portray_goal refused until group F (D-0123), then 20 goals and 6 error goals compared with swipl; the host's streams, a write error, the variable_names bindings undone | — |
| `test/core_text/test_canonical_readatom_swipl.jl` | R1e's last gate: write_canonical/1,2 on 400 corpus lines + 1,000 random terms, literally as swipl (variables numbered both sides) and read back; read_term_from_atom/3 on every corpus text × 15 option lists (term, options after, verdict, messages) and 49 hand goals; the refusals; no named exclusion | — |
| `test/core_text/text_corpora_testlib.jl` | the reader's and the writer's hand corpora and the random-term generator, shared by their differentials and the round trip (R1f) | — |
| `test/core_text/test_read_term_swipl.jl` | R1d's parser gate: `term_to_atom/2` against swipl on 270 hand texts, 2,624 random token-soup texts (whole error balls, positions included), 1,500 random operator terms written by swipl's writeq/1, and user operators (infix-and-postfix, prefix-and-infix, block operators as postfix and prefix) — each term exact with its variables' order; the text a term holds and its errors; atom_to_term/3's bindings; the refusals (dicts, quasi-quotations); a float's text read back (since R1e's floats); `$` not an operator (pinned); `unquoted_atom` | — |
| `test/core_text/test_write_swipl.jl` | R1e's writer gate: every term written five ways (term_to_atom/2, term_string/2, writeq/1's, print/1's and write/1's flags) against swipl on 252 hand texts, 3,000 random terms and user operators (postfix, prefix-and-infix, block operators as postfix, prefix and infix); twelve write_term flag sets against `write_term/2` on the corpus and 1,000 random terms; the variable naming; upstream's units for its fixes of #11 and #12 pinned; the refusals (a cyclic term and a cyclic ball); portray/1 defined, called and compared with swipl since group F (D-0123); `$expr`; 100,000-deep terms; its hand corpus and random terms live in text_corpora_testlib.jl since R1f | — |
| `test/core_text/test_syntax.jl` | SWI's `syntax` and `iso_op_table_6` units (R1d): operators, quoting and escapes, bases, the blob notation's errors | `tests/core_text/test_syntax.pl` |
| `test/core_text/test_read.jl` | SWI's `read_op` (block operators), `read_numbers` and `read_deep` units (R1d): terms nested 20,000 deep | `tests/core_text/test_read.pl` |
| `test/core_text/test_op.jl` | SWI's `op_syntax` units (R1d) over 84 user operators | `tests/core_text/test_op.pl` |
| `test/charset/test_umap_swipl.jl` | R1c's map gate: the generated tables are pl-umap.c's (where a checkout is found); every code point's 20 `code_type/2` classes, width and bracket and quote mates against swipl | — |
| `test/core_lang/test_exception.jl` | SWI's own `throw` unit (test_exception.pl): `throw/1` through the query API — a variable, a ground, an unbound and a CYCLIC ball, which keeps its cycle after the undo (since V5d) | `tests/core_lang/test_exception.pl` |
| `test/core_lang/test_resource_error.jl` | SWI's own `local` unit (test_resource_error.pl): the local stack's overflow under upstream's small limit (since V5d) | `tests/core_lang/test_resource_error.pl` |
| `test/core_lang/test_stack_overflow_swipl.jl` | V5d's differential: three overflowing programs; the formal, the context dict's tag, its keys (the optional `cycle`, `non_terminating` or `stack` among them) and `stack_limit` identical to swipl's; recovery and the spare; a second overflow making the local data unusable, later queries refused | — |
| `test/rational/test_ieee754.jl` | SWI's identity and standard-order assertions on IEEE floats (`0.0 \== -0.0`, `nan == nan`, the order of NaN, ±Inf, ±0.0) | `tests/rational/test_ieee754.pl` |
| `test/core_lang/test_bindings.jl` | the trail on the cells (`Mark`/`Undo!`, marks nest, a failed unification's partial bindings undone); the keyed store's testsets went in L1f f3 | — |
| `test/core_lang/test_unify_swipl.jl` | live differential: `=/2` on 1500 hard random pairs in each `occurs_check` mode, outcomes and bindings identical to swipl's | — |
| `src/pl-term.jl` | `tty_size/2` (the `ioctl(TIOCGWINSZ)` of the user's input descriptor, `system_error` when it is not a terminal), and `tty_get_capability/3`, `tty_goto/2`, `tty_put/2` with upstream's argument checks and error terms: their terminal-library calls (tgetent, tgetnum, tgetflag, tgetstr, tgoto, tputs) are refused by name, owner TTY2 | `src/pl-term.c` |
| `src/pl-termhash.jl` | `term_hash/2`, `variant_sha1/2`, `variant_hash/2`; Gladman's SHA-1 and the incremental MurmurHash — atoms hash by `sym_hash` and grounded values by `gnd_key`, so the digests are reproducible across processes but are not SWI's values | `src/pl-termhash.c`, `src/pl-termhash.h` |
| `test/core_lang/test_term.jl` | SWI's own `variant` (`=@=`) tests, the rational-tree ones on the cells and (AV5, UNRUN when written) the two attvar ones | `tests/core_lang/test_term.pl` |
| `test/core_lang/test_hash.jl` | SWI's own `variant_sha1`, `variant_hash`, `term_hash2` tests (term_hash's pinned values as the properties they stand for) | `tests/core_lang/test_hash.pl` |
| `test/core_lang/test_termhash.jl` | SHA-1 against FIPS 180 and Julia's SHA stdlib, the kept `hash_compile` defect, digests identical in another process, digest equality ⇔ `=@=` on interface-only shapes | — |
| `test/core_lang/test_variant_swipl.jl` | live differential: `=@=` and the digests on 2000 random hard pairs vs swipl | — |
| `tools/bench.jl` | the per-chunk performance report: each primitive against swipl on the same terms (three runs, one process), then a profile of the worst; and three diagnostic reports, each instead of the timing run (user, 2026-10-13), full output under `.warm/bench/`: `--descend[=A,B]` — Cthulhu's typed view of the hot functions with only the non-concrete types shown (the run loop, where Cthulhu's view fails on the `@goto` body, through `code_typed`: the variables and used call results that are not concrete); `--code` — the run loop's `code_llvm` and `code_native`, counted (dynamic calls, allocations, boxes, jump tables, bounds checks); `--flame[=CASE]` — a profile of the case, saved, and ProfileView's flame graph where there is a display. Cthulhu and ProfileView come from the global environment; neither is a dependency | — |
| `tools/warm.sh`, `tools/warm_session.jl`, `tools/warm_idle.jl`, `tools/test_warm.sh` | the warm lane — a Revise daemon for iteration (never evidence), its idle exit and the queue hold on it, and its own tests | — |
| `tools/worker.jl`, `tools/lib_evidence.sh`, `tools/test_evidence.sh` | the sharded evidence run — fresh workers, the coordinator's verdict, and their own tests | — |
| `tools/swipl_pin.jl` | the pinned-swipl check a worker and the warm daemon make WHERE THEY RUN | — |
| `tools/gen_umap.jl` | generates src/pl-umap.jl's tables from swipl-devel's src/pl-umap.c, byte for byte (`--check`: exit 1 if stale); test/charset/test_umap_swipl.jl checks it wherever a checkout is found | — |
| `src/precompile_workload.jl` | the precompile workload: the hot paths on `DefaultTerm` (ORIGINAL; PrecompileTools) | — |
| `test/db/test_jit.jl` | SWI's own JIT-indexing tests (`jit`, `jit_static`), every unit but the static-determinism checks of supervisors — on one shared `d/2`, as upstream | `tests/db/test_jit.pl` |
| `test/db/test_db.jl` | SWI's own `assert` tests (cyclic heads and body, the maximum arity; since V9c, through the query API) and its `retract` and `retractall` tests that need no clause bodies, modules or threads | `tests/db/test_db.pl` |
| `test/db/test_assert_swipl.jl` | V9c's differential: assertz/1 and asserta/1 called from clauses through the VM, every outcome and error identical to swipl's, then each changed predicate's code (the first assertz moved, the second and a declared dynamic not); assert/1 and its interim until V5c; `rewrite_callable`; the refusals | — |
| `test/db/test_clause_variables.jl` | clause variables: renamed apart from the goal's, kernel keys unique across attempts and databases (a retained answer moves between databases), `var_term` rejecting the kernel's half, a sink's bindings gone after it — also when it throws | — |
| `test/db/test_update_view_gc.jl` | the logical update view under clause GC: an enumeration still sees a clause retracted and collected after it started — pinned and live against swipl | — |
| `test/db/test_index_swipl.jl` | the indexing contract, the kernel's fix of SWI-Prolog/swipl-devel#1537 pinned, and a live differential: random programs give identical answers to swipl for every call, and identical determinism, indexes and primary indexes wherever the fix cannot apply | — |
| `test/compile/test_head_code_swipl.jl` | live differential: compiled heads are instruction-for-instruction swipl's `vm_list`, frame-slot operands included (slots compacted past voids above the arity, 2026-10-03), with three hand-pinned heads and their frame sizes | — |
| `test/compile/test_compiler_warnings_swipl.jl` | R1g's gate: the compiler's warnings of 33 pinned + 3,000 random clauses (control constructs: the analysis; inline goals: the whole compiler), in two style passes, compared with swipl's `compiler_warnings/2` in order and by variable name | — |
| `test/compile/test_analyse_variables_swipl.jl` | live differential of the variable analysis of clauses WITH A BODY (V1): head code to `i_enter`, the slot of every body variable occurrence (swipl's `clause_vm/2`), and the frame size (the `$cont$` frame a `shift/1` captures), on 600 random and 18 pinned clauses | — |
| `test/compile/code_testlib.jl` | how both code differentials write an instruction, the kernel's and swipl's alike: operands by meaning, literals by value | — |
| `tools/githooks/commit-msg` | git's commit-msg hook: a commit message must start with a category (`ADDED:` … `UPSTREAM:`); installed with `git config core.hooksPath tools/githooks` | — |
| `test/test_commit_msg_hook.jl` | the commit-msg hook's contract, both sides (26 cases) | — |
| `test/test_manifest_entries.jl` | `_manifest_entries` (static_analysis_manifest.jl) unit-tested on a sample: every entry kept, in order, each with its own allocation flag — without the analysis tools, so in every suite (its mutants were caught only by the static analysis's AllocCheck pass, which ran past an hour) | — |
| `tools/test_warm_shards.tsv` | How CI spreads tools/test_warm.sh (D-0059, 2026-10-20): the shards (`tools/test_warm.sh shard NAME` runs that line's modes and sums their totals) and `total`, the whole run's pass count. CI.yml's `tooling` matrix names the same shards; the gather `tooling_gather` (named as main's ruleset requires, `Tooling suites (warm lane, evidence, oracle cache)`) runs `tools/evidence_ci.py warm`: a shard missing, empty or red fails it, and so do passes that do not sum to `total`. test/test_gate_split.jl holds the declaration, the matrix and the script's modes equal. | — |
| `test/ci_slices.jl`, `test/unit_costs.tsv` | CI's slices of one run (D-0059): `LOGICKERNEL_FILE_GROUP=k/G` (test files in G groups balanced by the cost table, longest first) and `LOGICKERNEL_SA_SHARD=k/N` (the k-th share of the static analysis' manifest entries, a weighted cycle for the N of `LK_SA_ENTRY_WEIGHTS` (9 and 18), else every N-th; and every N-th one-off gate); the cost table is the Verdict table's `unit-costs` artifact, never hand-edited | — |
| `tools/evidence_ci.py` | the gather of a run spread over jobs: Evidence's Verdict table and per-type gathers, the static analysis's shards (their counts summing to the manifest's, each non-zero, every one-off gate run once), CI.yml's Pkg.test groups; every unit run exactly once by a job of its type — planted cases in test/test_gate_split.jl | — |
| `tools/mutate_suite.sh` | the whole suite as ONE mutation target (`sh:tools/mutate_suite.sh`), on the reference type, as Evidence's slices run in parallel processes (2 file groups + 2 static-analysis shards, 3 at a time); exit 1 when a slice failed a test | — |
| `docs/release-notes/v0.1.0-pre.1.md` | the release notes of v0.1.0-pre.1, byte for byte the annotated tag's message (SHA-256 b50689ee…0f4bd) | — |
| `src/pl-event.jl` | EV1 (R2): the event lists of pl-event.c over the 9-row `PL_events` table (`event_type`, `event_location`; a list is a vector, the `fastheap_term` of a closure is its record): registration (`prolog_listen/2,3`: `as(first|last)`, `name(Name)`, an event name or a predicate indicator, module-qualified callable closures), `prolog_unlisten/2`, `destroy_event_list!`, and the calling side (`callEventHook`, `PL_call_event_hook(_va)`, `call_event_list`, `predicate_update_event`, `retractall_event`, `table_answer_event`, `delayEvent(s)`, `sendDelayedEvents`); table `PL_predicates_from_event` (src/pl-ext.jl). Wired raise sites: assert, retract, retractall `start`/`end`, the erase of a record, the clause GC's erase, the destroy of a pristine abolish; the rest is deferred (section EV1) | `src/pl-event.c`, `src/pl-event.h` |
| `src/pl-flag.jl` | FL1 (replayed): pl-flag.c whole, the flags of `get_flag/2` and `set_flag/2`: `lookupFlagEntry` over the table `GD->flags.table` (`flags_table`; the `flag` struct and its `FLG_ATOM`/`FLG_INTEGER`/`FLG_FLOAT` kinds in src/pl-incl.jl), `pl_get_flag2_va`, `pl_set_flag2_va`, `_set_flag_number` | `src/pl-flag.c` |
| `src/pl-allocpool.jl` | TAB1 TB0 (R2): pl-allocpool.c whole, the counted allocation pool behind the flag `table_space`: `new_alloc_pool`, `free_alloc_pool`, `alloc_from_pool` (charges `bytes`, `resource_error(Name)` past the limit), `free_to_pool`; the struct `alloc_pool` is in src/pl-incl.jl; counts only, Julia's collector frees (section TAB1 TB0) | `src/pl-allocpool.c` |
| `src/pl-tabling.jl` | TAB1-min (R2): the load-time slice of pl-tabling.c that boot/tabling.pl's `:- table` expansion asks for: `'$tbl_trienode'/1`, `'$tbl_is_trienode'/1` (the reserved symbol `trienode`), the tabling properties of a predicate (`table_props`, `definition.tabling`: `tbl_get_predicate_attribute`, `tbl_set_predicate_attribute`, `tbl_set_incremental_predicate`, `tbl_reset_tabling_attributes!`) behind the `tabled`, `tabled_variant`, `incremental`, `monotonic`, `tshared`, `opaque`, `lazy`, `abstract`, `subgoal_abstract`, `answer_abstract` and `max_answers` keys of `'$set_predicate_attribute'/3` and `'$get_predicate_attribute'/3`; table `PL_predicates_from_tabling` (src/pl-ext.jl). The tries, worklists and `start_tabling/3` are TAB1 (section TAB1-min) Since TAB1 TB0 the constants and sentinels of pl-tabling.c (`WL_*`, `WLFS_*`, `DV_DELETED`, `DL_UNDEFINED`, `CAND_*`, `TBL_FREE_*`), the freed-object lists (`tbl_alloc`, `tbl_free`, `free_tbl_free_objects`), `initTabling!` (the restraints) and `setMonotonicMode` (section TAB1 TB0); since TAB1 TB5 the abolish and reclaim of the tables (`abolish_table`, `clear_variant_table`, `clearThreadTablingData`, `untable_from_clause`, `$tbl_destroy_table/1`, `$tbl_abolish_local_tables/0`; section TAB1 TB5); since TAB1 TB8 the restraint flags (`tbl_get_restraint_flag`, `tbl_set_restraint_flag`, `set_restraint`, `set_restraint_action`, `unify_restraint`), the tripwires (`tbl_pred_tripwire`, `tbl_wl_tripwire`, `tripwire_incomplete_subgoals`, `tripwire_scc_subgoals`), the answer restraints (`generalise_answer_substitution`, `add_answer_count_restraint`, `add_radial_restraint`), `droppable_table`, `children_of_component`, `drop_intermediate_tables`, `$tbl_sdg/3` and `$tbl_incomplete/3` (section TAB1 TB8). Since TAB1 TB1 the start-node cache, the pointers to tries, `variant_table`, the answer table (`get_answer_table`, `reset_answer_table`), the status family and the 13 `$tbl_*` predicates over them (section TAB1 TB1). SURGE S22 added the O_DEBUG prints (`print_worklist`, `print_dl_dependency`, `print_delay`, `print_answer`, `print_answer_table`, `put_delay_info`): each collects one message on the local data, no caller yet | `src/pl-tabling.c`, `src/pl-trie.c`, `src/pl-trie.h`, `src/pl-vmi.c` |
| `src/pl-idgset.jl` | TAB1 TB6 (R2): pl-idgset.c whole, the edge sets of the nodes of the incremental dependency graph and the registry of a thread's IDG nodes: the set's blocks and their index (`new_block`, `grow_block`, `retire_block`, `index_insert`, `find_pos`), `idg_set_add`, `idg_set_delete`, `idg_set_contains`, `idg_set_size`, `idg_set_sizeof`, `idg_set_clear`, the enumeration (`idg_set_next`), the deferred free (`idg_free_or_defer`) and the registry (`idg_registry_new`, `idg_registry_add`, `idg_registry_delete`, `idg_registry_get`, `idg_registry_release_n`, `idg_registry_sizeof`); the structs (`idg_set`, `idg_set_block`, `idg_set_enum`, `idg_registry`) are in src/pl-incl.jl; single-thread build, blocks charged to the allocation pool (section TAB1 TB6) | `src/pl-idgset.c`, `src/pl-idgset.h` |
| `src/pl-wrap.jl` | TAB1-min (R2): pl-wrap.c's closure blob (`closure_blob`, a record in `gd.closure_refs`), `'$c_wrap_predicate'/5` installing a wrapper supervisor (`S_CALLWRAPPER` or `S_TABLED` over the predicate's own supervisor), `find_wrapper`, `assert_wrapper`, `unify_wrapped`, `wrapper_vmi`, `skipWrapperPrefix`, `isCallWrapper`, `resetWrappedSupervisor` (called by `freeCodesDefinition!`, src/pl-supervisor.jl); table `PL_predicates_from_wrap`. `wrapped_predicate/2`, `unwrap_predicate/2`, `$wrapped_implementation/3` and `$closure_predicate/2` are left to WRAP1 (section TAB1-min) | `src/pl-wrap.c`, `src/pl-wrap.h` |
| `src/pl-trie.jl` | TAB1 TR1 (part A): pl-trie.c's trie as arenas of records (`trie{T}`, `trie_node`, `trie_children_block`, `trie_node_chunk` in src/pl-incl.jl): `trie_create`, `trie_destroy`, `trie_empty`, `trie_empty_take`, `trie_clean`, the children and blocks (`get_child`, `next_child!`, `add_child`, `delete_child`, `compact_children`), node allocation in both modes (individual nodes under TRIE_CONCURRENT, chunks otherwise), `clear_node`, `prune_node`, `prune_trie`, `insert_child`, `follow_node`, the indirect table (pl-indirect.c: `intern_indirect`, `trie_intern_indirect`), the lookups `trie_lookup_abstract`, `trie_lookup_flat`, `trie_insert_flat`, `is_ground_trie_node`, `map_trie_node`, `stat_trie`, `trie_table_size`, and the trie blob (`trie_blob`, `initTries!`, `trie_symbol`, `symbol_trie`, `get_trie`, `trie_error`). The PRED_IMPLs and the value helpers are part B; the DIVERGES are in section TAB1 TR1. SURGE-S24 added `write_trie_ref` (the trie blob's text, called from `writeAtom`) and the three `#if O_NESTED_TRIES` functions `pl_trie_insert_insert3_va`, `pl_trie_lookup_gen3_va`, `pl_trie_lookup_delete3_va` (not registered, as at the pin) | `src/pl-trie.c`, `src/pl-trie.h`, `src/pl-indirect.c`, `src/pl-tabling.c`, `src/os/pl-table.h` |
| `src/pl-transaction.jl` | TX1 (R2): the transaction state's operations of pl-transaction.c: retract and assert inside a transaction, visibility, the last-modified table, commit, discard, the merge of a nested transaction's tables, the list of updates (TX1a), and the Prolog connection `$transaction/2,3`, `$snapshot/1`, `transaction_updates/1` (TX1b); the data structures (`tr_stack`, `ld_transaction`, the `TR_*` flags, the `GEN_*` marks) are in src/pl-incl.jl; the tables' share of a transaction is left to TAB1 TB9 (section TX1) | `src/pl-transaction.c` |
| `src/pl-undo.jl` | TX1e (R2): pl-undo.c's `undo/1`: `'$undo'(Goal)` records the goal in a blob of type `undo` and conses it on the list in the first global cell, a trailed assignment; when backtracking resets that cell the goals on the list are scheduled and run at the next predicate call and after the next backtrack (section TX1) | `src/pl-undo.c`, `src/pl-undo.h` |
| `src/gd_template.jl` | LB4 b1 (R2): the template database (ORIGINAL): `copy_global_data`, generated field by field from `PL_global_data` (the stream tables an empty copy of the same shape, every other field one deep copy that keeps the identities inside the database), the per-process, per-term-type registry (`gd_template`, `PL_global_data_from_template`, `reset_gd_templates!`, `gd_template_built`); no constructor calls it until b2 | — |
| `src/boot_image.jl` | LB4 b1-3 (R2): the readers of a booted database for the boot check, read from the definition tables and `files_array` (no syspred.pl): `boot_image_predicates` (T1: module, name, arity, defined, dynamic, foreign, number_of_clauses, locked, iso, transparent, meta, public, exported) and `boot_image_source_files` (T3: the `$time_source_file/3` order and the `$source_file_property/3` columns) | — |
| `src/pl-cont.jl` | since CONT1 (R2), delimited continuations at run time: `findReset`, `put_environment`, `put_continuation` and `shift` (what `shift/1` and `shift_for_copy/1` collect from the frames between the shifting frame and its `reset/3`), `push_continuation` (the frame `call_continuation/1` makes again); the VMI bodies `I_RESET`, `I_EXITRESET`, `I_CALLCONT`, `I_SHIFT`, `I_SHIFTCP`, `I_YIELD` are in src/pl-wam.jl, the liveness walk `walk_and_mark` in src/pl-gc.jl; the tabled branches are TAB1's | `src/pl-cont.c` |
| `src/os/pl-cstack.jl` | since CSTACK (R2), C-stack backtraces: the pin's fallback block only (`save_backtrace`, `print_backtrace`, `CStackSize`), the unwinding itself a named refusal; `sigCrashHandler` is the `BTRACE_DONE` arm's (report, exit hooks, end of the process) | `src/os/pl-cstack.c` |
| `src/os/pl-ctype-pred.jl` | since CT1b/CT1c (R2) (ORIGINAL): the part of pl-ctype.c that needs the FLI, split from src/os/pl-ctype.jl: `char_type/2`, `code_type/2`, `downcase_atom/2`, `upcase_atom/2`, `string_lower/2`, `string_upper/2`, `normalize_space/2`, the locale's encoding; each function keeps its `# PORT: pl-ctype.c` marker | `src/os/pl-ctype.c` |
| `src/os/pl-libtai.jl` | since TAI1 (R2) (ORIGINAL): the libtai pieces pl-tai.c needs (`caldate_mjd`, `caldate_frommjd`, `caltime_tai`, `caltime_utc`, the leap-second table), in one file; each function keeps its `# PORT: <libtai file>` marker | — |
| `src/os/pl-locale.jl` | since CT1 LOCALE (R2): the locale object, the table of aliased locales, the system default and current locale, `locale_property/2`, `locale_create/3`, `locale_destroy/1`, `set_locale/1`, `current_locale/1` | `src/os/pl-locale.c`, `src/pl-thread.h`, `src/pl-thread.c` |
| `src/os/pl-table.jl` | since R2 lane F: upstream's hash tables, word to word (`Table`, `KVS`, enumerators, `PL_HT_*`); the structs are in src/pl-incl.jl | `src/os/pl-table.c`, `src/os/pl-table.h`, `src/SWI-Prolog.h` |
| `src/os/pl-tai.jl` | since TAI1 (R2): `stamp_date_time/3`, `date_time_stamp/2`, `format_time/3,4`, on the libtai pieces of src/os/pl-libtai.jl; the host parts through libc | `src/os/pl-tai.c`, `src/os/pl-os.c` |
| `src/pl-bisim.jl` | since R2 lane F: the smallest graph denoting the same tree as a term: `term_factorized/3,4`, `term_minimal/2`, `term_automaton/2`, `automaton_minimal/2,3`, `'$term_canonical_form'/2` | `src/pl-bisim.c`, `src/pl-bisim.h` |
| `src/pl-coverage.jl` | since R2 lane F: the data layer of the coverage collection (`'$cov_data'/3`, `'$cov_add'/3` and four more predicates) | `src/pl-coverage.c`, `src/pl-coverage.h` |
| `src/pl-prof.jl` | since PROF1 (R2): the profiler: the call tree and the predicates that read or reset it; since S13PROF1 the collection too (the hooks at the VM's ports, the clocks, the sampling timer, start and stop, the foreign profile types) | `src/pl-prof.c`, `src/pl-prof.h` |
| `src/pl-zip.jl` | since ZIP1 (R2): the zip archive predicates, the zipper (its locks and states, the entry streams, the blob of the archive, the mapping of a file) over the minizip files of src/minizip | `src/pl-zip.c`, `src/pl-zip.h` |
| `src/minizip/ioapi.jl` | since ZIP1 (R2): minizip's file function tables (`zlib_filefunc64_def`, `zlib_filefunc64_32_def`) and the three sources the zip port opens through them (a file, a Prolog stream, a memory region) | `src/minizip/ioapi.c`, `src/minizip/ioapi.h` |
| `src/minizip/unzip.jl` | since ZIP1 (R2): minizip's reader as far as pl-zip.c reaches it: `unzOpen2_64`, `unzClone`, `unzClose`, the walk over the central directory, the entry info, `unzOpenCurrentFile3`, `unzReadCurrentFile`, `unzCloseCurrentFile` | `src/minizip/unzip.c`, `src/minizip/unzip.h` |
| `src/minizip/zip.jl` | since ZIP1 (R2): minizip's writer as far as pl-zip.c reaches it: `zipOpen2_64`, `zipOpenNewFileInZip4_64`, `zipWriteInFileInZip`, `zipCloseFileInZip*`, `zipClose` and the end records | `src/minizip/zip.c`, `src/minizip/zip.h` |
| `src/zlib4pl.jl` | since ZLIB1 (R2) (ORIGINAL): the carrier binding of packages/zlib/zlib4pl.c: the typed `ccall` wrappers of libz (Zlib_jll), the `z_stream` and `gz_header` records; the zip port's deflate and inflate run through it | — |
| `src/defatom-main.jl` | PLAT14: `update_file` and `main` of the atom-table generator defatom.c, a build tool | `src/defatom.c` |
| `src/mkvmi.jl` | TOOLS2: the build tool that reads pl-vmi.c and writes the VMI table's header and metadata files | `src/mkvmi.c` |
| `src/pl-main-win.jl` | PLAT20: the Windows names of pl-main.c (`consoleHandlerRoutine`, `claim_control_c`, `wmain`), the Win32 calls a seam | `src/pl-main.c` |
| `src/pl-main.jl` | MISC3, MAINGAP1: `main`, `force_malloc_dependency`, `__asan_default_options` | `src/pl-main.c` |
| `src/swipl-ld.jl` | TOOLS2: the linker driver `swipl-ld`: its options, paths, quoting and the compile and link steps | `src/swipl-ld.c` |
| `src/wrap-gcc.jl` | PLAT8: the compiler wrapper of the profile-guided build | `src/wrap-gcc.c` |
| `src/defatom.jl` | the comparison of defatom.c, `cmp_file`; the atom tables themselves are written by tools/gen_atoms.jl | `src/defatom.c` |
| `src/os/dtoa.jl` | DTOAGAP1: David M. Gay's dtoa.c as SWI-Prolog compiles it: the bigint arithmetic and the conversions between text and doubles | `src/os/dtoa.c`, `src/os/pl-dtoa.c` |
| `src/os/pl-buffer.jl` | BUF1: the growable byte buffer (`Buffer`) and the stack of string buffers that `PL_get_chars(..., BUF_STACK)` hands its strings out of | `src/os/pl-buffer.c`, `src/os/pl-buffer.h` |
| `src/os/windows/uxnt.jl` | PLAT5: the Unix-on-NT layer (uxnt.c, utf8.c, ssl_applink.c), every Win32 or CRT call an injected callable | `src/os/windows/uxnt.c`, `src/os/windows/utf8.c`, `src/os/windows/ssl_applink.c`, `src/os/windows/uxnt.h`, `src/os/windows/utf8.h`, `src/os/windows/dirent.h`, `src/os/pl-prologflag.c` |
| `src/pl-assert.jl` | UNAS1: the handler of a failed C `assert()`: file, line, function and assertion, the backtrace and context report, then the halt seam | `src/pl-assert.c` |
| `src/pl-bf.jl` | the allocation hooks of pl-bf.c: the default functions, the `alloc_wrapper` record and the two wrappers; the kernel has no libbf | `src/pl-bf.c` |
| `src/pl-dde.jl` | PLAT1: the Windows DDE client and server of `library(dde)`, the DDEML calls a seam | `src/pl-dde.c`, `src/pl-error.c` |
| `src/pl-debug.jl` | the debug topics: their table, the look-up and switching of a topic or level, `prolog_debug/1`, `prolog_nodebug/1` | `src/pl-debug.c`, `src/pl-debug.h` |
| `src/pl-nt.jl` | PLAT2: the MS-Windows platform layer, every Win32 call an injected callable | `src/pl-nt.c`, `src/os/windows/uxnt.h`, `src/SWI-Prolog.h` |
| `src/pl-ntconsole.jl` | PLAT3: the Windows console: the ANSI-escape state machine, the output buffer, the console stream functions and the wrapping of the standard streams | `src/pl-ntconsole.c` |
| `src/pl-segstack.jl` | SEGGAP1: the chunked stack as a model of the memory; no kernel code calls it, its tests drive it | `src/pl-segstack.c`, `src/pl-segstack.h` |
| `src/pl-version.jl` | `setGITVersion`: the read-only flags `version_git` and `cmake_build_type` | `src/pl-version.c`, `src/pl-version.h` |

## Code graph — src/, generated (M1)

The source files in include order (src/LogicKernel.jl) and an edge `a --> b` wherever `a` uses a
name `b` defines at top level — the whole package is one module, so a use may point at a file
included later (late binding). Regenerated by `tools/port_check.jl --write-inventory`; `port_check`
holds this block to its generator, here and in CI. The subsystem graph below groups upstream files;
this one is the code.

<!-- BEGIN GENERATED code graph by tools/port_check.jl --write-inventory — do not hand-edit -->
```mermaid
graph LR
    term_interface["term_interface.jl"]
    default_term["default_term.jl"]
    pl_hash["pl-hash.jl"]
    defatom["defatom.jl"]
    os_pl_utf8["os/pl-utf8.jl"]
    pl_umap["pl-umap.jl"]
    os_pl_ctype["os/pl-ctype.jl"]
    os_pl_string["os/pl-string.jl"]
    os_pl_stream["os/pl-stream.jl"]
    pl_incl["pl-incl.jl"]
    ___packages_clib_time_types["../packages/clib/time_types.jl"]
    SWI_Prolog["SWI-Prolog.jl"]
    pl_atom["pl-atom.jl"]
    pl_termwalk["pl-termwalk.jl"]
    pl_vmi["pl-vmi.jl"]
    pl_index["pl-index.jl"]
    pl_funct["pl-funct.jl"]
    os_pl_buffer["os/pl-buffer.jl"]
    pl_global["pl-global.jl"]
    pl_modul["pl-modul.jl"]
    pl_inline["pl-inline.jl"]
    pl_prims["pl-prims.jl"]
    pl_ressymbol["pl-ressymbol.jl"]
    pl_comp["pl-comp.jl"]
    pl_variant["pl-variant.jl"]
    pl_termset["pl-termset.jl"]
    pl_copyterm["pl-copyterm.jl"]
    pl_rec["pl-rec.jl"]
    pl_flag["pl-flag.jl"]
    pl_termhash["pl-termhash.jl"]
    pl_bisim["pl-bisim.jl"]
    pl_coverage["pl-coverage.jl"]
    pl_prof["pl-prof.jl"]
    pl_thread["pl-thread.jl"]
    pl_gc["pl-gc.jl"]
    pl_gcmark["pl-gcmark.jl"]
    pl_gcwalk["pl-gcwalk.jl"]
    pl_gctrail["pl-gctrail.jl"]
    pl_gcsweep["pl-gcsweep.jl"]
    pl_gccompact["pl-gccompact.jl"]
    pl_gcdriver["pl-gcdriver.jl"]
    pl_cont["pl-cont.jl"]
    pl_alloc["pl-alloc.jl"]
    pl_wam["pl-wam.jl"]
    pl_fli["pl-fli.jl"]
    pl_attvar["pl-attvar.jl"]
    pl_rsort["pl-rsort.jl"]
    pl_error["pl-error.jl"]
    pl_allocpool["pl-allocpool.jl"]
    pl_segstack["pl-segstack.jl"]
    pl_idgset["pl-idgset.jl"]
    pl_dbref["pl-dbref.jl"]
    pl_gmp["pl-gmp.jl"]
    pl_arith["pl-arith.jl"]
    os_pl_codelist["os/pl-codelist.jl"]
    os_pl_option["os/pl-option.jl"]
    os_pl_prologflag["os/pl-prologflag.jl"]
    pl_version["pl-version.jl"]
    os_pl_text["os/pl-text.jl"]
    os_pl_os["os/pl-os.jl"]
    os_pl_files["os/pl-files.jl"]
    os_pl_glob["os/pl-glob.jl"]
    os_pl_cstack["os/pl-cstack.jl"]
    pl_assert["pl-assert.jl"]
    os_pl_table["os/pl-table.jl"]
    os_pl_file["os/pl-file.jl"]
    pl_setup["pl-setup.jl"]
    pl_proc["pl-proc.jl"]
    pl_srcfile["pl-srcfile.jl"]
    pl_main["pl-main.jl"]
    pl_main_win["pl-main-win.jl"]
    pl_supervisor["pl-supervisor.jl"]
    pl_trace["pl-trace.jl"]
    pl_util["pl-util.jl"]
    pl_pro["pl-pro.jl"]
    pl_debug["pl-debug.jl"]
    pl_init["pl-init.jl"]
    pl_bf["pl-bf.jl"]
    pl_event["pl-event.jl"]
    pl_transaction["pl-transaction.jl"]
    pl_undo["pl-undo.jl"]
    pl_mutex["pl-mutex.jl"]
    pl_bag["pl-bag.jl"]
    pl_gvar["pl-gvar.jl"]
    pl_list["pl-list.jl"]
    pl_dict["pl-dict.jl"]
    pl_btree["pl-btree.jl"]
    pl_tabling["pl-tabling.jl"]
    pl_wrap["pl-wrap.jl"]
    pl_trie["pl-trie.jl"]
    pl_op["pl-op.jl"]
    pl_write["pl-write.jl"]
    os_dtoa["os/dtoa.jl"]
    pl_sys["pl-sys.jl"]
    pl_dde["pl-dde.jl"]
    pl_ntconsole["pl-ntconsole.jl"]
    pl_read["pl-read.jl"]
    pl_qlf["pl-qlf.jl"]
    pl_string["pl-string.jl"]
    os_pl_fmt["os/pl-fmt.jl"]
    pl_dwim["pl-dwim.jl"]
    os_pl_ctype_pred["os/pl-ctype-pred.jl"]
    os_pl_libtai["os/pl-libtai.jl"]
    os_pl_tai["os/pl-tai.jl"]
    os_pl_locale["os/pl-locale.jl"]
    pl_term["pl-term.jl"]
    pl_nt["pl-nt.jl"]
    os_windows_uxnt["os/windows/uxnt.jl"]
    ___packages_clib_error["../packages/clib/error.jl"]
    ___packages_clib_files["../packages/clib/files.jl"]
    ___packages_clib_form["../packages/clib/form.jl"]
    ___packages_clib_cgi["../packages/clib/cgi.jl"]
    ___packages_clib_unix["../packages/clib/unix.jl"]
    ___packages_clib_time["../packages/clib/time.jl"]
    ___packages_clib_uri["../packages/clib/uri.jl"]
    ___packages_clib_md5["../packages/clib/md5.jl"]
    ___packages_clib_sha["../packages/clib/sha.jl"]
    ___packages_clib_md5passwd["../packages/clib/md5passwd.jl"]
    ___packages_clib_crypt["../packages/clib/crypt.jl"]
    ___packages_clib_hash_stream["../packages/clib/hash_stream.jl"]
    ___packages_clib_process["../packages/clib/process.jl"]
    ___packages_clib_uid["../packages/clib/uid.jl"]
    ___packages_clib_readutil["../packages/clib/readutil.jl"]
    ___packages_clib_memfile["../packages/clib/memfile.jl"]
    ___packages_clib_prolog_stream["../packages/clib/prolog_stream.jl"]
    ___packages_clib_rlimit["../packages/clib/rlimit.jl"]
    ___packages_clib_syslog["../packages/clib/syslog.jl"]
    ___packages_clib_mallocinfo["../packages/clib/mallocinfo.jl"]
    ___packages_clib_streaminfo["../packages/clib/streaminfo.jl"]
    ___packages_clib_uuid["../packages/clib/uuid.jl"]
    ___packages_clib_sched["../packages/clib/sched.jl"]
    ___packages_clib_nonblockio["../packages/clib/nonblockio.jl"]
    ___packages_clib_socket["../packages/clib/socket.jl"]
    ___packages_sgml_sgmldefs["../packages/sgml/sgmldefs.jl"]
    ___packages_sgml_utf8["../packages/sgml/utf8.jl"]
    ___packages_sgml_util["../packages/sgml/util.jl"]
    ___packages_sgml_model_h["../packages/sgml/model_h.jl"]
    ___packages_sgml_dtd["../packages/sgml/dtd.jl"]
    ___packages_sgml_charmap["../packages/sgml/charmap.jl"]
    ___packages_sgml_model["../packages/sgml/model.jl"]
    ___packages_sgml_xmlns_h["../packages/sgml/xmlns_h.jl"]
    ___packages_sgml_parser_h["../packages/sgml/parser_h.jl"]
    ___packages_sgml_xmlns["../packages/sgml/xmlns.jl"]
    ___packages_sgml_xml_unicode["../packages/sgml/xml_unicode.jl"]
    ___packages_sgml_error["../packages/sgml/error.jl"]
    ___packages_sgml_quote["../packages/sgml/quote.jl"]
    ___packages_sgml_catalog["../packages/sgml/catalog.jl"]
    ___packages_sgml_parser["../packages/sgml/parser.jl"]
    ___packages_sgml_xsd["../packages/sgml/xsd.jl"]
    ___packages_sgml_sgml2pl["../packages/sgml/sgml2pl.jl"]
    pl_load["pl-load.jl"]
    zlib4pl["zlib4pl.jl"]
    minizip_ioapi["minizip/ioapi.jl"]
    minizip_unzip["minizip/unzip.jl"]
    minizip_zip["minizip/zip.jl"]
    pl_zip["pl-zip.jl"]
    swipl_ld["swipl-ld.jl"]
    wrap_gcc["wrap-gcc.jl"]
    mkvmi["mkvmi.jl"]
    defatom_main["defatom-main.jl"]
    pl_ext["pl-ext.jl"]
    gd_template["gd_template.jl"]
    boot_image["boot_image.jl"]
    precompile_workload["precompile_workload.jl"]
    term_interface --> default_term
    term_interface --> pl_incl
    term_interface --> pl_tabling
    term_interface --> pl_trie
    term_interface --> pl_dde
    term_interface --> pl_read
    default_term --> term_interface
    default_term --> pl_incl
    default_term --> pl_global
    default_term --> pl_prims
    default_term --> pl_ressymbol
    default_term --> pl_gmp
    pl_hash --> default_term
    defatom --> default_term
    defatom --> pl_incl
    os_pl_utf8 --> default_term
    os_pl_utf8 --> pl_incl
    os_pl_utf8 --> pl_tabling
    os_pl_utf8 --> pl_trie
    os_pl_utf8 --> pl_dde
    os_pl_utf8 --> pl_read
    pl_umap --> default_term
    pl_umap --> pl_incl
    os_pl_ctype --> default_term
    os_pl_ctype --> os_pl_stream
    os_pl_ctype --> SWI_Prolog
    os_pl_ctype --> pl_global
    os_pl_ctype --> pl_thread
    os_pl_ctype --> pl_read
    os_pl_ctype --> os_pl_ctype_pred
    os_pl_string --> default_term
    os_pl_string --> os_pl_utf8
    os_pl_string --> os_pl_ctype
    os_pl_string --> pl_prims
    os_pl_string --> minizip_unzip
    os_pl_string --> mkvmi
    os_pl_stream --> default_term
    os_pl_stream --> os_pl_utf8
    os_pl_stream --> os_pl_ctype
    os_pl_stream --> pl_incl
    os_pl_stream --> pl_global
    os_pl_stream --> pl_fli
    os_pl_stream --> pl_idgset
    os_pl_stream --> pl_arith
    os_pl_stream --> os_pl_text
    os_pl_stream --> os_pl_os
    os_pl_stream --> os_pl_files
    os_pl_stream --> os_pl_file
    os_pl_stream --> pl_tabling
    os_pl_stream --> pl_trie
    os_pl_stream --> pl_write
    os_pl_stream --> pl_sys
    os_pl_stream --> pl_dde
    os_pl_stream --> pl_read
    os_pl_stream --> pl_string
    os_pl_stream --> os_pl_fmt
    os_pl_stream --> os_pl_ctype_pred
    os_pl_stream --> ___packages_clib_unix
    os_pl_stream --> ___packages_clib_hash_stream
    os_pl_stream --> ___packages_clib_process
    os_pl_stream --> ___packages_clib_memfile
    os_pl_stream --> ___packages_clib_prolog_stream
    os_pl_stream --> ___packages_clib_socket
    os_pl_stream --> ___packages_sgml_sgml2pl
    os_pl_stream --> minizip_unzip
    os_pl_stream --> pl_zip
    pl_incl --> term_interface
    pl_incl --> default_term
    pl_incl --> ___packages_clib_time_types
    pl_incl --> pl_atom
    pl_incl --> pl_global
    pl_incl --> pl_inline
    pl_incl --> pl_comp
    pl_incl --> pl_variant
    pl_incl --> pl_coverage
    pl_incl --> pl_thread
    pl_incl --> pl_arith
    pl_incl --> os_pl_text
    pl_incl --> pl_tabling
    pl_incl --> pl_wrap
    pl_incl --> pl_trie
    pl_incl --> pl_op
    pl_incl --> pl_read
    pl_incl --> ___packages_clib_time
    pl_incl --> ___packages_sgml_model
    pl_incl --> gd_template
    ___packages_clib_time_types --> pl_incl
    ___packages_clib_time_types --> pl_tabling
    ___packages_clib_time_types --> pl_trie
    ___packages_clib_time_types --> pl_read
    ___packages_clib_time_types --> gd_template
    SWI_Prolog --> pl_incl
    pl_atom --> term_interface
    pl_atom --> default_term
    pl_atom --> pl_hash
    pl_atom --> os_pl_utf8
    pl_atom --> os_pl_stream
    pl_atom --> pl_incl
    pl_atom --> SWI_Prolog
    pl_atom --> pl_inline
    pl_atom --> pl_prims
    pl_atom --> pl_ressymbol
    pl_atom --> pl_fli
    pl_atom --> pl_arith
    pl_atom --> os_pl_text
    pl_atom --> pl_tabling
    pl_atom --> ___packages_clib_uri
    pl_termwalk --> term_interface
    pl_termwalk --> default_term
    pl_termwalk --> pl_incl
    pl_termwalk --> pl_comp
    pl_vmi --> pl_incl
    pl_vmi --> pl_wam
    pl_vmi --> pl_arith
    pl_vmi --> os_pl_text
    pl_index --> term_interface
    pl_index --> default_term
    pl_index --> pl_hash
    pl_index --> pl_incl
    pl_index --> pl_vmi
    pl_index --> pl_global
    pl_index --> pl_inline
    pl_index --> pl_prims
    pl_index --> pl_ressymbol
    pl_index --> pl_comp
    pl_index --> pl_cont
    pl_index --> pl_alloc
    pl_index --> pl_wam
    pl_index --> pl_arith
    pl_index --> os_pl_text
    pl_index --> pl_proc
    pl_index --> pl_transaction
    pl_index --> pl_dict
    pl_index --> pl_tabling
    pl_index --> pl_trie
    pl_index --> pl_dde
    pl_index --> pl_read
    pl_index --> pl_qlf
    pl_index --> ___packages_sgml_sgml2pl
    pl_funct --> term_interface
    pl_funct --> default_term
    pl_funct --> pl_incl
    pl_funct --> pl_atom
    pl_funct --> pl_inline
    pl_funct --> pl_comp
    pl_funct --> pl_tabling
    pl_funct --> pl_read
    os_pl_buffer --> default_term
    os_pl_buffer --> pl_incl
    os_pl_buffer --> pl_inline
    os_pl_buffer --> pl_alloc
    os_pl_buffer --> pl_arith
    os_pl_buffer --> os_pl_text
    os_pl_buffer --> os_pl_cstack
    os_pl_buffer --> os_pl_file
    os_pl_buffer --> minizip_unzip
    pl_global --> term_interface
    pl_global --> default_term
    pl_global --> os_pl_stream
    pl_global --> pl_incl
    pl_global --> ___packages_clib_time_types
    pl_global --> SWI_Prolog
    pl_global --> pl_atom
    pl_global --> pl_termwalk
    pl_global --> pl_index
    pl_global --> pl_funct
    pl_global --> os_pl_buffer
    pl_global --> pl_inline
    pl_global --> pl_comp
    pl_global --> pl_gcwalk
    pl_global --> pl_arith
    pl_global --> os_pl_text
    pl_global --> os_pl_os
    pl_global --> os_pl_file
    pl_global --> pl_setup
    pl_global --> pl_trace
    pl_global --> pl_transaction
    pl_global --> pl_tabling
    pl_global --> pl_read
    pl_global --> gd_template
    pl_modul --> term_interface
    pl_modul --> default_term
    pl_modul --> pl_incl
    pl_modul --> SWI_Prolog
    pl_modul --> pl_atom
    pl_modul --> pl_funct
    pl_modul --> pl_global
    pl_modul --> pl_inline
    pl_modul --> pl_prims
    pl_modul --> pl_comp
    pl_modul --> pl_wam
    pl_modul --> pl_fli
    pl_modul --> pl_error
    pl_modul --> pl_arith
    pl_modul --> os_pl_prologflag
    pl_modul --> os_pl_text
    pl_modul --> pl_proc
    pl_modul --> pl_srcfile
    pl_modul --> pl_init
    pl_modul --> pl_tabling
    pl_modul --> ___packages_sgml_parser
    pl_modul --> ___packages_sgml_sgml2pl
    pl_modul --> minizip_unzip
    pl_inline --> term_interface
    pl_inline --> default_term
    pl_inline --> pl_incl
    pl_inline --> pl_atom
    pl_inline --> pl_funct
    pl_inline --> pl_global
    pl_inline --> pl_ressymbol
    pl_inline --> pl_thread
    pl_inline --> pl_alloc
    pl_inline --> pl_wam
    pl_inline --> pl_fli
    pl_inline --> pl_attvar
    pl_inline --> pl_gmp
    pl_inline --> pl_arith
    pl_inline --> os_pl_text
    pl_inline --> pl_transaction
    pl_inline --> pl_undo
    pl_prims --> term_interface
    pl_prims --> default_term
    pl_prims --> pl_hash
    pl_prims --> os_pl_utf8
    pl_prims --> os_pl_ctype
    pl_prims --> pl_incl
    pl_prims --> SWI_Prolog
    pl_prims --> pl_atom
    pl_prims --> pl_termwalk
    pl_prims --> pl_funct
    pl_prims --> pl_global
    pl_prims --> pl_inline
    pl_prims --> pl_ressymbol
    pl_prims --> pl_comp
    pl_prims --> pl_variant
    pl_prims --> pl_copyterm
    pl_prims --> pl_termhash
    pl_prims --> pl_thread
    pl_prims --> pl_gc
    pl_prims --> pl_alloc
    pl_prims --> pl_wam
    pl_prims --> pl_fli
    pl_prims --> pl_attvar
    pl_prims --> pl_error
    pl_prims --> pl_gmp
    pl_prims --> pl_arith
    pl_prims --> os_pl_option
    pl_prims --> os_pl_prologflag
    pl_prims --> os_pl_text
    pl_prims --> os_pl_os
    pl_prims --> os_pl_cstack
    pl_prims --> os_pl_file
    pl_prims --> pl_setup
    pl_prims --> pl_proc
    pl_prims --> pl_tabling
    pl_prims --> pl_read
    pl_prims --> pl_string
    pl_prims --> ___packages_sgml_sgml2pl
    pl_prims --> minizip_unzip
    pl_ressymbol --> term_interface
    pl_ressymbol --> default_term
    pl_ressymbol --> os_pl_stream
    pl_ressymbol --> pl_incl
    pl_ressymbol --> SWI_Prolog
    pl_ressymbol --> pl_atom
    pl_ressymbol --> pl_global
    pl_ressymbol --> pl_inline
    pl_ressymbol --> pl_prims
    pl_ressymbol --> os_pl_text
    pl_ressymbol --> pl_tabling
    pl_ressymbol --> pl_trie
    pl_ressymbol --> pl_write
    pl_ressymbol --> pl_dde
    pl_ressymbol --> pl_read
    pl_comp --> term_interface
    pl_comp --> default_term
    pl_comp --> pl_incl
    pl_comp --> SWI_Prolog
    pl_comp --> pl_atom
    pl_comp --> pl_vmi
    pl_comp --> pl_index
    pl_comp --> pl_funct
    pl_comp --> pl_global
    pl_comp --> pl_modul
    pl_comp --> pl_inline
    pl_comp --> pl_prims
    pl_comp --> pl_ressymbol
    pl_comp --> pl_variant
    pl_comp --> pl_thread
    pl_comp --> pl_gc
    pl_comp --> pl_alloc
    pl_comp --> pl_wam
    pl_comp --> pl_fli
    pl_comp --> pl_attvar
    pl_comp --> pl_error
    pl_comp --> pl_dbref
    pl_comp --> pl_gmp
    pl_comp --> pl_arith
    pl_comp --> os_pl_prologflag
    pl_comp --> os_pl_text
    pl_comp --> os_pl_file
    pl_comp --> pl_setup
    pl_comp --> pl_proc
    pl_comp --> pl_srcfile
    pl_comp --> pl_supervisor
    pl_comp --> pl_init
    pl_comp --> pl_event
    pl_comp --> pl_gvar
    pl_comp --> pl_tabling
    pl_comp --> pl_read
    pl_comp --> pl_string
    pl_comp --> ___packages_sgml_sgml2pl
    pl_comp --> minizip_unzip
    pl_variant --> term_interface
    pl_variant --> default_term
    pl_variant --> pl_incl
    pl_variant --> SWI_Prolog
    pl_variant --> pl_global
    pl_variant --> pl_inline
    pl_variant --> pl_prims
    pl_variant --> pl_comp
    pl_variant --> pl_wam
    pl_termset --> default_term
    pl_termset --> SWI_Prolog
    pl_termset --> pl_tabling
    pl_copyterm --> term_interface
    pl_copyterm --> default_term
    pl_copyterm --> pl_incl
    pl_copyterm --> SWI_Prolog
    pl_copyterm --> pl_termwalk
    pl_copyterm --> pl_funct
    pl_copyterm --> pl_global
    pl_copyterm --> pl_inline
    pl_copyterm --> pl_prims
    pl_copyterm --> pl_comp
    pl_copyterm --> pl_rec
    pl_copyterm --> pl_gc
    pl_copyterm --> pl_alloc
    pl_copyterm --> pl_wam
    pl_copyterm --> pl_fli
    pl_copyterm --> pl_attvar
    pl_copyterm --> pl_error
    pl_copyterm --> minizip_unzip
    pl_rec --> term_interface
    pl_rec --> default_term
    pl_rec --> os_pl_stream
    pl_rec --> pl_incl
    pl_rec --> SWI_Prolog
    pl_rec --> pl_atom
    pl_rec --> pl_termwalk
    pl_rec --> pl_funct
    pl_rec --> pl_global
    pl_rec --> pl_inline
    pl_rec --> pl_prims
    pl_rec --> pl_ressymbol
    pl_rec --> pl_comp
    pl_rec --> pl_coverage
    pl_rec --> pl_thread
    pl_rec --> pl_alloc
    pl_rec --> pl_wam
    pl_rec --> pl_fli
    pl_rec --> pl_error
    pl_rec --> pl_dbref
    pl_rec --> pl_gmp
    pl_rec --> pl_arith
    pl_rec --> os_pl_text
    pl_rec --> os_pl_file
    pl_rec --> pl_proc
    pl_rec --> pl_event
    pl_rec --> pl_dict
    pl_rec --> pl_tabling
    pl_rec --> pl_trie
    pl_rec --> pl_dde
    pl_rec --> pl_read
    pl_rec --> pl_string
    pl_rec --> minizip_unzip
    pl_flag --> term_interface
    pl_flag --> default_term
    pl_flag --> pl_incl
    pl_flag --> SWI_Prolog
    pl_flag --> pl_global
    pl_flag --> pl_comp
    pl_flag --> pl_rec
    pl_flag --> pl_fli
    pl_flag --> pl_error
    pl_flag --> pl_gmp
    pl_flag --> pl_arith
    pl_termhash --> term_interface
    pl_termhash --> default_term
    pl_termhash --> pl_hash
    pl_termhash --> pl_incl
    pl_termhash --> SWI_Prolog
    pl_termhash --> pl_termwalk
    pl_termhash --> pl_global
    pl_termhash --> pl_inline
    pl_termhash --> pl_prims
    pl_termhash --> pl_comp
    pl_termhash --> pl_variant
    pl_termhash --> pl_bisim
    pl_termhash --> pl_wam
    pl_termhash --> pl_fli
    pl_termhash --> pl_error
    pl_termhash --> pl_tabling
    pl_termhash --> pl_trie
    pl_termhash --> pl_dde
    pl_termhash --> pl_read
    pl_termhash --> ___packages_clib_sha
    pl_termhash --> ___packages_sgml_sgml2pl
    pl_termhash --> minizip_unzip
    pl_bisim --> term_interface
    pl_bisim --> default_term
    pl_bisim --> pl_incl
    pl_bisim --> SWI_Prolog
    pl_bisim --> pl_termwalk
    pl_bisim --> pl_funct
    pl_bisim --> pl_global
    pl_bisim --> pl_inline
    pl_bisim --> pl_prims
    pl_bisim --> pl_gc
    pl_bisim --> pl_alloc
    pl_bisim --> pl_fli
    pl_bisim --> pl_error
    pl_bisim --> pl_arith
    pl_bisim --> os_pl_option
    pl_bisim --> os_pl_text
    pl_bisim --> pl_tabling
    pl_bisim --> pl_trie
    pl_bisim --> pl_dde
    pl_bisim --> pl_read
    pl_bisim --> ___packages_sgml_sgml2pl
    pl_coverage --> term_interface
    pl_coverage --> default_term
    pl_coverage --> pl_incl
    pl_coverage --> SWI_Prolog
    pl_coverage --> pl_global
    pl_coverage --> pl_prims
    pl_coverage --> pl_comp
    pl_coverage --> pl_rec
    pl_coverage --> pl_wam
    pl_coverage --> pl_fli
    pl_coverage --> pl_error
    pl_coverage --> pl_dbref
    pl_coverage --> pl_arith
    pl_coverage --> os_pl_prologflag
    pl_coverage --> os_pl_text
    pl_coverage --> os_pl_table
    pl_coverage --> pl_main
    pl_coverage --> pl_string
    pl_prof --> term_interface
    pl_prof --> default_term
    pl_prof --> pl_incl
    pl_prof --> SWI_Prolog
    pl_prof --> pl_global
    pl_prof --> pl_modul
    pl_prof --> pl_prims
    pl_prof --> pl_comp
    pl_prof --> pl_thread
    pl_prof --> pl_gcwalk
    pl_prof --> pl_wam
    pl_prof --> pl_fli
    pl_prof --> pl_error
    pl_prof --> os_pl_os
    pl_prof --> pl_setup
    pl_prof --> pl_proc
    pl_prof --> pl_pro
    pl_prof --> pl_init
    pl_prof --> pl_tabling
    pl_prof --> pl_trie
    pl_prof --> ___packages_sgml_sgml2pl
    pl_thread --> term_interface
    pl_thread --> default_term
    pl_thread --> os_pl_stream
    pl_thread --> pl_incl
    pl_thread --> SWI_Prolog
    pl_thread --> pl_atom
    pl_thread --> pl_index
    pl_thread --> pl_funct
    pl_thread --> pl_global
    pl_thread --> pl_modul
    pl_thread --> pl_inline
    pl_thread --> pl_prims
    pl_thread --> pl_comp
    pl_thread --> pl_rec
    pl_thread --> pl_prof
    pl_thread --> pl_gc
    pl_thread --> pl_alloc
    pl_thread --> pl_wam
    pl_thread --> pl_fli
    pl_thread --> pl_error
    pl_thread --> pl_arith
    pl_thread --> os_pl_option
    pl_thread --> os_pl_prologflag
    pl_thread --> os_pl_text
    pl_thread --> os_pl_os
    pl_thread --> os_pl_cstack
    pl_thread --> os_pl_table
    pl_thread --> os_pl_file
    pl_thread --> pl_setup
    pl_thread --> pl_proc
    pl_thread --> pl_main
    pl_thread --> pl_supervisor
    pl_thread --> pl_trace
    pl_thread --> pl_pro
    pl_thread --> pl_init
    pl_thread --> pl_event
    pl_thread --> pl_transaction
    pl_thread --> pl_mutex
    pl_thread --> pl_tabling
    pl_thread --> pl_write
    pl_thread --> pl_read
    pl_thread --> pl_qlf
    pl_thread --> ___packages_sgml_sgml2pl
    pl_gc --> term_interface
    pl_gc --> default_term
    pl_gc --> pl_incl
    pl_gc --> SWI_Prolog
    pl_gc --> pl_vmi
    pl_gc --> pl_global
    pl_gc --> pl_inline
    pl_gc --> pl_prims
    pl_gc --> pl_comp
    pl_gc --> pl_copyterm
    pl_gc --> pl_thread
    pl_gc --> pl_gcdriver
    pl_gc --> pl_alloc
    pl_gc --> pl_wam
    pl_gc --> pl_fli
    pl_gc --> pl_arith
    pl_gc --> os_pl_prologflag
    pl_gc --> os_pl_text
    pl_gc --> os_pl_os
    pl_gc --> pl_setup
    pl_gc --> pl_proc
    pl_gc --> pl_init
    pl_gcmark --> default_term
    pl_gcmark --> pl_incl
    pl_gcmark --> pl_global
    pl_gcmark --> pl_inline
    pl_gcmark --> pl_comp
    pl_gcmark --> pl_gc
    pl_gcmark --> pl_gcwalk
    pl_gcmark --> pl_wam
    pl_gcmark --> pl_arith
    pl_gcmark --> os_pl_text
    pl_gcwalk --> default_term
    pl_gcwalk --> pl_incl
    pl_gcwalk --> pl_atom
    pl_gcwalk --> pl_vmi
    pl_gcwalk --> pl_global
    pl_gcwalk --> pl_inline
    pl_gcwalk --> pl_comp
    pl_gcwalk --> pl_gcmark
    pl_gcwalk --> pl_gcdriver
    pl_gcwalk --> pl_wam
    pl_gcwalk --> pl_arith
    pl_gcwalk --> os_pl_text
    pl_gcwalk --> pl_tabling
    pl_gctrail --> default_term
    pl_gctrail --> pl_incl
    pl_gctrail --> pl_global
    pl_gctrail --> pl_inline
    pl_gctrail --> pl_comp
    pl_gctrail --> pl_gcmark
    pl_gctrail --> pl_arith
    pl_gctrail --> os_pl_text
    pl_gctrail --> pl_tabling
    pl_gctrail --> pl_trie
    pl_gctrail --> pl_dde
    pl_gctrail --> pl_read
    pl_gcsweep --> default_term
    pl_gcsweep --> pl_incl
    pl_gcsweep --> pl_global
    pl_gcsweep --> pl_inline
    pl_gcsweep --> pl_gcmark
    pl_gcsweep --> pl_gcwalk
    pl_gcsweep --> pl_gcdriver
    pl_gcsweep --> pl_wam
    pl_gcsweep --> pl_arith
    pl_gcsweep --> os_pl_text
    pl_gccompact --> default_term
    pl_gccompact --> pl_incl
    pl_gccompact --> pl_global
    pl_gccompact --> pl_inline
    pl_gccompact --> pl_gcmark
    pl_gccompact --> pl_gctrail
    pl_gccompact --> pl_gcsweep
    pl_gccompact --> pl_wam
    pl_gccompact --> pl_arith
    pl_gccompact --> os_pl_text
    pl_gccompact --> pl_tabling
    pl_gccompact --> pl_trie
    pl_gccompact --> pl_dde
    pl_gccompact --> pl_read
    pl_gcdriver --> term_interface
    pl_gcdriver --> default_term
    pl_gcdriver --> pl_incl
    pl_gcdriver --> pl_vmi
    pl_gcdriver --> pl_global
    pl_gcdriver --> pl_comp
    pl_gcdriver --> pl_prof
    pl_gcdriver --> pl_gc
    pl_gcdriver --> pl_gcmark
    pl_gcdriver --> pl_gcwalk
    pl_gcdriver --> pl_gctrail
    pl_gcdriver --> pl_gccompact
    pl_gcdriver --> pl_alloc
    pl_gcdriver --> pl_wam
    pl_gcdriver --> os_pl_prologflag
    pl_gcdriver --> pl_setup
    pl_gcdriver --> pl_proc
    pl_cont --> term_interface
    pl_cont --> default_term
    pl_cont --> pl_incl
    pl_cont --> SWI_Prolog
    pl_cont --> pl_atom
    pl_cont --> pl_vmi
    pl_cont --> pl_funct
    pl_cont --> pl_global
    pl_cont --> pl_modul
    pl_cont --> pl_inline
    pl_cont --> pl_prims
    pl_cont --> pl_comp
    pl_cont --> pl_gc
    pl_cont --> pl_alloc
    pl_cont --> pl_wam
    pl_cont --> pl_fli
    pl_cont --> pl_error
    pl_cont --> pl_dbref
    pl_cont --> os_pl_prologflag
    pl_cont --> pl_proc
    pl_cont --> pl_trace
    pl_cont --> pl_qlf
    pl_cont --> ___packages_sgml_sgml2pl
    pl_alloc --> term_interface
    pl_alloc --> default_term
    pl_alloc --> os_pl_utf8
    pl_alloc --> pl_incl
    pl_alloc --> SWI_Prolog
    pl_alloc --> pl_atom
    pl_alloc --> pl_funct
    pl_alloc --> pl_global
    pl_alloc --> pl_inline
    pl_alloc --> pl_prims
    pl_alloc --> pl_comp
    pl_alloc --> pl_variant
    pl_alloc --> pl_gc
    pl_alloc --> pl_wam
    pl_alloc --> pl_error
    pl_alloc --> pl_arith
    pl_alloc --> os_pl_text
    pl_alloc --> os_pl_os
    pl_alloc --> pl_setup
    pl_alloc --> pl_pro
    pl_alloc --> pl_init
    pl_alloc --> pl_dict
    pl_alloc --> pl_tabling
    pl_alloc --> minizip_unzip
    pl_wam --> term_interface
    pl_wam --> default_term
    pl_wam --> pl_incl
    pl_wam --> SWI_Prolog
    pl_wam --> pl_atom
    pl_wam --> pl_vmi
    pl_wam --> pl_index
    pl_wam --> pl_funct
    pl_wam --> os_pl_buffer
    pl_wam --> pl_global
    pl_wam --> pl_modul
    pl_wam --> pl_inline
    pl_wam --> pl_prims
    pl_wam --> pl_comp
    pl_wam --> pl_coverage
    pl_wam --> pl_prof
    pl_wam --> pl_thread
    pl_wam --> pl_gc
    pl_wam --> pl_gcwalk
    pl_wam --> pl_gcdriver
    pl_wam --> pl_cont
    pl_wam --> pl_alloc
    pl_wam --> pl_fli
    pl_wam --> pl_attvar
    pl_wam --> pl_error
    pl_wam --> pl_dbref
    pl_wam --> pl_gmp
    pl_wam --> pl_arith
    pl_wam --> os_pl_prologflag
    pl_wam --> os_pl_text
    pl_wam --> os_pl_file
    pl_wam --> pl_setup
    pl_wam --> pl_proc
    pl_wam --> pl_supervisor
    pl_wam --> pl_trace
    pl_wam --> pl_pro
    pl_wam --> pl_init
    pl_wam --> pl_event
    pl_wam --> pl_undo
    pl_wam --> pl_tabling
    pl_wam --> pl_wrap
    pl_wam --> pl_trie
    pl_wam --> pl_write
    pl_wam --> pl_read
    pl_wam --> pl_qlf
    pl_wam --> ___packages_sgml_parser
    pl_wam --> ___packages_sgml_sgml2pl
    pl_wam --> pl_ext
    pl_fli --> term_interface
    pl_fli --> default_term
    pl_fli --> os_pl_utf8
    pl_fli --> os_pl_string
    pl_fli --> os_pl_stream
    pl_fli --> pl_incl
    pl_fli --> SWI_Prolog
    pl_fli --> pl_atom
    pl_fli --> pl_funct
    pl_fli --> pl_global
    pl_fli --> pl_modul
    pl_fli --> pl_inline
    pl_fli --> pl_prims
    pl_fli --> pl_ressymbol
    pl_fli --> pl_comp
    pl_fli --> pl_copyterm
    pl_fli --> pl_rec
    pl_fli --> pl_thread
    pl_fli --> pl_gc
    pl_fli --> pl_alloc
    pl_fli --> pl_wam
    pl_fli --> pl_attvar
    pl_fli --> pl_error
    pl_fli --> pl_gmp
    pl_fli --> pl_arith
    pl_fli --> os_pl_codelist
    pl_fli --> os_pl_prologflag
    pl_fli --> os_pl_text
    pl_fli --> os_pl_os
    pl_fli --> os_pl_file
    pl_fli --> pl_setup
    pl_fli --> pl_proc
    pl_fli --> pl_supervisor
    pl_fli --> pl_trace
    pl_fli --> pl_pro
    pl_fli --> pl_init
    pl_fli --> pl_dict
    pl_fli --> pl_tabling
    pl_fli --> pl_trie
    pl_fli --> pl_write
    pl_fli --> pl_dde
    pl_fli --> pl_read
    pl_fli --> pl_qlf
    pl_fli --> pl_string
    pl_fli --> os_pl_ctype_pred
    pl_fli --> ___packages_sgml_sgml2pl
    pl_fli --> minizip_unzip
    pl_fli --> pl_ext
    pl_attvar --> term_interface
    pl_attvar --> default_term
    pl_attvar --> pl_incl
    pl_attvar --> SWI_Prolog
    pl_attvar --> pl_atom
    pl_attvar --> pl_funct
    pl_attvar --> pl_global
    pl_attvar --> pl_inline
    pl_attvar --> pl_prims
    pl_attvar --> pl_comp
    pl_attvar --> pl_alloc
    pl_attvar --> pl_wam
    pl_attvar --> pl_fli
    pl_attvar --> pl_error
    pl_attvar --> pl_tabling
    pl_error --> term_interface
    pl_error --> default_term
    pl_error --> os_pl_stream
    pl_error --> pl_incl
    pl_error --> SWI_Prolog
    pl_error --> pl_atom
    pl_error --> pl_funct
    pl_error --> pl_global
    pl_error --> pl_modul
    pl_error --> pl_inline
    pl_error --> pl_prims
    pl_error --> pl_comp
    pl_error --> pl_wam
    pl_error --> pl_fli
    pl_error --> pl_attvar
    pl_error --> pl_arith
    pl_error --> os_pl_prologflag
    pl_error --> os_pl_text
    pl_error --> os_pl_file
    pl_error --> pl_proc
    pl_error --> pl_trace
    pl_error --> pl_init
    pl_error --> pl_read
    pl_error --> pl_qlf
    pl_error --> pl_string
    pl_error --> ___packages_sgml_parser
    pl_allocpool --> pl_incl
    pl_allocpool --> pl_global
    pl_allocpool --> pl_error
    pl_segstack --> default_term
    pl_segstack --> pl_incl
    pl_segstack --> pl_alloc
    pl_segstack --> pl_arith
    pl_segstack --> os_pl_text
    pl_segstack --> pl_tabling
    pl_idgset --> default_term
    pl_idgset --> pl_incl
    pl_idgset --> pl_global
    pl_idgset --> pl_comp
    pl_idgset --> pl_allocpool
    pl_idgset --> pl_arith
    pl_idgset --> pl_trie
    pl_dbref --> term_interface
    pl_dbref --> default_term
    pl_dbref --> os_pl_stream
    pl_dbref --> pl_incl
    pl_dbref --> SWI_Prolog
    pl_dbref --> pl_atom
    pl_dbref --> pl_global
    pl_dbref --> pl_inline
    pl_dbref --> pl_comp
    pl_dbref --> pl_rec
    pl_dbref --> pl_fli
    pl_dbref --> pl_error
    pl_dbref --> pl_tabling
    pl_dbref --> pl_trie
    pl_dbref --> pl_dde
    pl_dbref --> pl_read
    pl_gmp --> term_interface
    pl_gmp --> default_term
    pl_gmp --> pl_hash
    pl_gmp --> pl_incl
    pl_gmp --> SWI_Prolog
    pl_gmp --> pl_global
    pl_gmp --> pl_inline
    pl_gmp --> pl_prims
    pl_gmp --> pl_alloc
    pl_gmp --> pl_fli
    pl_gmp --> pl_attvar
    pl_gmp --> pl_error
    pl_gmp --> pl_arith
    pl_gmp --> os_pl_text
    pl_gmp --> pl_tabling
    pl_gmp --> pl_trie
    pl_gmp --> pl_dde
    pl_gmp --> pl_read
    pl_gmp --> minizip_unzip
    pl_arith --> term_interface
    pl_arith --> default_term
    pl_arith --> pl_incl
    pl_arith --> SWI_Prolog
    pl_arith --> pl_atom
    pl_arith --> pl_global
    pl_arith --> pl_inline
    pl_arith --> pl_prims
    pl_arith --> pl_cont
    pl_arith --> pl_alloc
    pl_arith --> pl_fli
    pl_arith --> pl_error
    pl_arith --> pl_gmp
    pl_arith --> os_pl_prologflag
    pl_arith --> os_pl_text
    pl_arith --> os_pl_os
    pl_arith --> pl_read
    pl_arith --> ___packages_sgml_parser
    pl_arith --> ___packages_sgml_sgml2pl
    os_pl_codelist --> term_interface
    os_pl_codelist --> default_term
    os_pl_codelist --> os_pl_utf8
    os_pl_codelist --> pl_incl
    os_pl_codelist --> SWI_Prolog
    os_pl_codelist --> pl_global
    os_pl_codelist --> pl_inline
    os_pl_codelist --> pl_prims
    os_pl_codelist --> pl_fli
    os_pl_option --> term_interface
    os_pl_option --> default_term
    os_pl_option --> pl_incl
    os_pl_option --> SWI_Prolog
    os_pl_option --> pl_global
    os_pl_option --> pl_prims
    os_pl_option --> pl_fli
    os_pl_option --> pl_error
    os_pl_option --> pl_arith
    os_pl_option --> os_pl_prologflag
    os_pl_option --> os_pl_text
    os_pl_option --> pl_init
    os_pl_option --> pl_dict
    os_pl_option --> pl_string
    os_pl_option --> ___packages_sgml_sgml2pl
    os_pl_prologflag --> term_interface
    os_pl_prologflag --> default_term
    os_pl_prologflag --> os_pl_stream
    os_pl_prologflag --> pl_incl
    os_pl_prologflag --> SWI_Prolog
    os_pl_prologflag --> pl_atom
    os_pl_prologflag --> pl_global
    os_pl_prologflag --> pl_modul
    os_pl_prologflag --> pl_inline
    os_pl_prologflag --> pl_prims
    os_pl_prologflag --> pl_comp
    os_pl_prologflag --> pl_variant
    os_pl_prologflag --> pl_thread
    os_pl_prologflag --> pl_wam
    os_pl_prologflag --> pl_fli
    os_pl_prologflag --> pl_error
    os_pl_prologflag --> pl_allocpool
    os_pl_prologflag --> pl_gmp
    os_pl_prologflag --> pl_arith
    os_pl_prologflag --> os_pl_option
    os_pl_prologflag --> os_pl_text
    os_pl_prologflag --> os_pl_os
    os_pl_prologflag --> os_pl_files
    os_pl_prologflag --> os_pl_file
    os_pl_prologflag --> pl_setup
    os_pl_prologflag --> pl_proc
    os_pl_prologflag --> pl_trace
    os_pl_prologflag --> pl_pro
    os_pl_prologflag --> pl_init
    os_pl_prologflag --> pl_dict
    os_pl_prologflag --> pl_tabling
    os_pl_prologflag --> pl_write
    os_pl_prologflag --> pl_read
    os_pl_prologflag --> pl_string
    os_pl_prologflag --> ___packages_sgml_sgml2pl
    os_pl_prologflag --> minizip_unzip
    pl_version --> pl_incl
    pl_version --> pl_global
    pl_version --> os_pl_prologflag
    os_pl_text --> term_interface
    os_pl_text --> default_term
    os_pl_text --> os_pl_utf8
    os_pl_text --> os_pl_stream
    os_pl_text --> pl_incl
    os_pl_text --> SWI_Prolog
    os_pl_text --> pl_atom
    os_pl_text --> pl_global
    os_pl_text --> pl_inline
    os_pl_text --> pl_prims
    os_pl_text --> pl_comp
    os_pl_text --> pl_wam
    os_pl_text --> pl_fli
    os_pl_text --> pl_error
    os_pl_text --> pl_gmp
    os_pl_text --> pl_arith
    os_pl_text --> os_pl_codelist
    os_pl_text --> pl_setup
    os_pl_text --> pl_tabling
    os_pl_text --> pl_trie
    os_pl_text --> pl_write
    os_pl_text --> pl_dde
    os_pl_text --> pl_read
    os_pl_text --> pl_string
    os_pl_text --> minizip_unzip
    os_pl_os --> term_interface
    os_pl_os --> default_term
    os_pl_os --> pl_hash
    os_pl_os --> os_pl_ctype
    os_pl_os --> os_pl_stream
    os_pl_os --> pl_incl
    os_pl_os --> SWI_Prolog
    os_pl_os --> pl_atom
    os_pl_os --> pl_global
    os_pl_os --> pl_inline
    os_pl_os --> pl_comp
    os_pl_os --> pl_thread
    os_pl_os --> pl_fli
    os_pl_os --> pl_error
    os_pl_os --> pl_arith
    os_pl_os --> os_pl_prologflag
    os_pl_os --> os_pl_text
    os_pl_os --> os_pl_files
    os_pl_os --> os_pl_file
    os_pl_os --> pl_setup
    os_pl_os --> pl_init
    os_pl_os --> pl_tabling
    os_pl_os --> pl_trie
    os_pl_os --> pl_dde
    os_pl_os --> pl_read
    os_pl_os --> pl_nt
    os_pl_os --> ___packages_sgml_sgml2pl
    os_pl_os --> minizip_unzip
    os_pl_files --> term_interface
    os_pl_files --> default_term
    os_pl_files --> os_pl_utf8
    os_pl_files --> os_pl_stream
    os_pl_files --> pl_incl
    os_pl_files --> SWI_Prolog
    os_pl_files --> pl_atom
    os_pl_files --> pl_global
    os_pl_files --> pl_modul
    os_pl_files --> pl_comp
    os_pl_files --> pl_wam
    os_pl_files --> pl_fli
    os_pl_files --> pl_error
    os_pl_files --> pl_idgset
    os_pl_files --> pl_arith
    os_pl_files --> os_pl_prologflag
    os_pl_files --> os_pl_text
    os_pl_files --> os_pl_os
    os_pl_files --> os_pl_file
    os_pl_files --> pl_proc
    os_pl_files --> pl_string
    os_pl_files --> ___packages_sgml_model
    os_pl_files --> minizip_unzip
    os_pl_glob --> term_interface
    os_pl_glob --> default_term
    os_pl_glob --> pl_incl
    os_pl_glob --> SWI_Prolog
    os_pl_glob --> pl_global
    os_pl_glob --> pl_fli
    os_pl_glob --> pl_error
    os_pl_glob --> os_pl_option
    os_pl_glob --> os_pl_prologflag
    os_pl_glob --> os_pl_text
    os_pl_glob --> os_pl_os
    os_pl_glob --> os_pl_files
    os_pl_glob --> os_pl_file
    os_pl_glob --> pl_tabling
    os_pl_glob --> pl_trie
    os_pl_glob --> pl_dde
    os_pl_glob --> pl_read
    os_pl_glob --> pl_string
    os_pl_glob --> ___packages_sgml_parser
    os_pl_glob --> minizip_unzip
    os_pl_cstack --> default_term
    os_pl_cstack --> os_pl_stream
    os_pl_cstack --> pl_incl
    os_pl_cstack --> pl_global
    os_pl_cstack --> os_pl_file
    os_pl_cstack --> pl_setup
    os_pl_cstack --> pl_init
    os_pl_cstack --> pl_tabling
    os_pl_cstack --> pl_trie
    os_pl_cstack --> pl_dde
    os_pl_cstack --> pl_read
    os_pl_cstack --> pl_qlf
    os_pl_cstack --> ___packages_sgml_sgml2pl
    pl_assert --> pl_global
    pl_assert --> os_pl_cstack
    pl_assert --> pl_qlf
    os_pl_table --> default_term
    os_pl_table --> pl_incl
    os_pl_table --> pl_funct
    os_pl_table --> pl_global
    os_pl_table --> os_pl_cstack
    os_pl_table --> pl_tabling
    os_pl_table --> pl_read
    os_pl_table --> pl_qlf
    os_pl_table --> ___packages_clib_time
    os_pl_file --> term_interface
    os_pl_file --> default_term
    os_pl_file --> os_pl_utf8
    os_pl_file --> os_pl_ctype
    os_pl_file --> os_pl_stream
    os_pl_file --> pl_incl
    os_pl_file --> SWI_Prolog
    os_pl_file --> pl_atom
    os_pl_file --> pl_global
    os_pl_file --> pl_modul
    os_pl_file --> pl_inline
    os_pl_file --> pl_prims
    os_pl_file --> pl_comp
    os_pl_file --> pl_wam
    os_pl_file --> pl_fli
    os_pl_file --> pl_error
    os_pl_file --> pl_idgset
    os_pl_file --> pl_arith
    os_pl_file --> os_pl_option
    os_pl_file --> os_pl_prologflag
    os_pl_file --> os_pl_text
    os_pl_file --> os_pl_os
    os_pl_file --> os_pl_files
    os_pl_file --> pl_setup
    os_pl_file --> pl_trace
    os_pl_file --> pl_pro
    os_pl_file --> pl_init
    os_pl_file --> pl_tabling
    os_pl_file --> pl_trie
    os_pl_file --> pl_write
    os_pl_file --> os_dtoa
    os_pl_file --> pl_dde
    os_pl_file --> pl_read
    os_pl_file --> pl_string
    os_pl_file --> os_pl_locale
    os_pl_file --> minizip_unzip
    pl_setup --> term_interface
    pl_setup --> default_term
    pl_setup --> os_pl_stream
    pl_setup --> pl_incl
    pl_setup --> ___packages_clib_time_types
    pl_setup --> SWI_Prolog
    pl_setup --> pl_atom
    pl_setup --> pl_funct
    pl_setup --> pl_global
    pl_setup --> pl_modul
    pl_setup --> pl_inline
    pl_setup --> pl_prims
    pl_setup --> pl_ressymbol
    pl_setup --> pl_comp
    pl_setup --> pl_coverage
    pl_setup --> pl_thread
    pl_setup --> pl_gc
    pl_setup --> pl_gcdriver
    pl_setup --> pl_wam
    pl_setup --> pl_fli
    pl_setup --> pl_error
    pl_setup --> pl_idgset
    pl_setup --> pl_dbref
    pl_setup --> pl_arith
    pl_setup --> os_pl_prologflag
    pl_setup --> os_pl_text
    pl_setup --> os_pl_os
    pl_setup --> os_pl_cstack
    pl_setup --> os_pl_file
    pl_setup --> pl_proc
    pl_setup --> pl_supervisor
    pl_setup --> pl_trace
    pl_setup --> pl_pro
    pl_setup --> pl_init
    pl_setup --> pl_transaction
    pl_setup --> pl_undo
    pl_setup --> pl_mutex
    pl_setup --> pl_tabling
    pl_setup --> pl_wrap
    pl_setup --> pl_trie
    pl_setup --> pl_op
    pl_setup --> pl_read
    pl_setup --> pl_qlf
    pl_setup --> os_pl_locale
    pl_setup --> ___packages_clib_time
    pl_setup --> pl_zip
    pl_setup --> pl_ext
    pl_proc --> term_interface
    pl_proc --> default_term
    pl_proc --> pl_incl
    pl_proc --> SWI_Prolog
    pl_proc --> pl_atom
    pl_proc --> pl_vmi
    pl_proc --> pl_index
    pl_proc --> pl_funct
    pl_proc --> pl_global
    pl_proc --> pl_modul
    pl_proc --> pl_inline
    pl_proc --> pl_prims
    pl_proc --> pl_comp
    pl_proc --> pl_thread
    pl_proc --> pl_gc
    pl_proc --> pl_alloc
    pl_proc --> pl_wam
    pl_proc --> pl_fli
    pl_proc --> pl_error
    pl_proc --> pl_dbref
    pl_proc --> pl_arith
    pl_proc --> os_pl_prologflag
    pl_proc --> os_pl_text
    pl_proc --> os_pl_os
    pl_proc --> os_pl_cstack
    pl_proc --> os_pl_file
    pl_proc --> pl_srcfile
    pl_proc --> pl_supervisor
    pl_proc --> pl_init
    pl_proc --> pl_event
    pl_proc --> pl_transaction
    pl_proc --> pl_dict
    pl_proc --> pl_tabling
    pl_proc --> pl_trie
    pl_proc --> pl_read
    pl_proc --> pl_qlf
    pl_proc --> ___packages_sgml_parser
    pl_proc --> ___packages_sgml_sgml2pl
    pl_proc --> minizip_unzip
    pl_srcfile --> term_interface
    pl_srcfile --> default_term
    pl_srcfile --> pl_incl
    pl_srcfile --> SWI_Prolog
    pl_srcfile --> pl_global
    pl_srcfile --> pl_modul
    pl_srcfile --> pl_inline
    pl_srcfile --> pl_comp
    pl_srcfile --> pl_thread
    pl_srcfile --> pl_wam
    pl_srcfile --> pl_fli
    pl_srcfile --> pl_error
    pl_srcfile --> pl_dbref
    pl_srcfile --> pl_arith
    pl_srcfile --> os_pl_text
    pl_srcfile --> pl_proc
    pl_srcfile --> pl_supervisor
    pl_srcfile --> pl_event
    pl_srcfile --> pl_tabling
    pl_srcfile --> pl_qlf
    pl_srcfile --> os_pl_tai
    pl_srcfile --> ___packages_sgml_sgml2pl
    pl_srcfile --> minizip_unzip
    pl_main --> pl_global
    pl_main --> pl_fli
    pl_main --> os_pl_prologflag
    pl_main --> pl_pro
    pl_main --> pl_init
    pl_main --> ___packages_sgml_sgml2pl
    pl_main_win --> default_term
    pl_main_win --> pl_global
    pl_main_win --> pl_fli
    pl_main_win --> os_pl_prologflag
    pl_main_win --> pl_main
    pl_main_win --> pl_pro
    pl_main_win --> pl_init
    pl_main_win --> ___packages_sgml_sgml2pl
    pl_supervisor --> default_term
    pl_supervisor --> pl_incl
    pl_supervisor --> pl_vmi
    pl_supervisor --> pl_index
    pl_supervisor --> pl_global
    pl_supervisor --> pl_inline
    pl_supervisor --> pl_ressymbol
    pl_supervisor --> pl_comp
    pl_supervisor --> pl_thread
    pl_supervisor --> pl_alloc
    pl_supervisor --> pl_wam
    pl_supervisor --> pl_arith
    pl_supervisor --> os_pl_text
    pl_supervisor --> pl_proc
    pl_supervisor --> pl_tabling
    pl_supervisor --> pl_wrap
    pl_supervisor --> pl_trie
    pl_trace --> term_interface
    pl_trace --> default_term
    pl_trace --> os_pl_ctype
    pl_trace --> os_pl_stream
    pl_trace --> pl_incl
    pl_trace --> SWI_Prolog
    pl_trace --> pl_atom
    pl_trace --> pl_vmi
    pl_trace --> pl_index
    pl_trace --> pl_funct
    pl_trace --> pl_global
    pl_trace --> pl_modul
    pl_trace --> pl_inline
    pl_trace --> pl_prims
    pl_trace --> pl_comp
    pl_trace --> pl_rec
    pl_trace --> pl_thread
    pl_trace --> pl_gc
    pl_trace --> pl_gcdriver
    pl_trace --> pl_wam
    pl_trace --> pl_fli
    pl_trace --> pl_attvar
    pl_trace --> pl_error
    pl_trace --> pl_dbref
    pl_trace --> pl_arith
    pl_trace --> os_pl_prologflag
    pl_trace --> os_pl_text
    pl_trace --> os_pl_os
    pl_trace --> os_pl_cstack
    pl_trace --> os_pl_table
    pl_trace --> os_pl_file
    pl_trace --> pl_setup
    pl_trace --> pl_proc
    pl_trace --> pl_pro
    pl_trace --> pl_init
    pl_trace --> pl_tabling
    pl_trace --> pl_trie
    pl_trace --> pl_write
    pl_trace --> pl_dde
    pl_trace --> pl_read
    pl_trace --> ___packages_sgml_sgml2pl
    pl_trace --> minizip_unzip
    pl_util --> pl_global
    pl_util --> pl_error
    pl_pro --> term_interface
    pl_pro --> default_term
    pl_pro --> os_pl_stream
    pl_pro --> pl_incl
    pl_pro --> SWI_Prolog
    pl_pro --> pl_atom
    pl_pro --> pl_funct
    pl_pro --> pl_global
    pl_pro --> pl_inline
    pl_pro --> pl_prims
    pl_pro --> pl_comp
    pl_pro --> pl_wam
    pl_pro --> pl_fli
    pl_pro --> pl_attvar
    pl_pro --> pl_error
    pl_pro --> os_pl_prologflag
    pl_pro --> os_pl_file
    pl_pro --> pl_setup
    pl_pro --> pl_proc
    pl_pro --> pl_trace
    pl_pro --> pl_event
    pl_pro --> pl_tabling
    pl_pro --> pl_write
    pl_pro --> pl_string
    pl_pro --> ___packages_sgml_sgml2pl
    pl_debug --> term_interface
    pl_debug --> default_term
    pl_debug --> pl_incl
    pl_debug --> SWI_Prolog
    pl_debug --> pl_global
    pl_debug --> pl_comp
    pl_debug --> pl_fli
    pl_debug --> pl_error
    pl_debug --> pl_qlf
    pl_debug --> minizip_unzip
    pl_init --> term_interface
    pl_init --> default_term
    pl_init --> os_pl_utf8
    pl_init --> os_pl_ctype
    pl_init --> os_pl_stream
    pl_init --> pl_incl
    pl_init --> SWI_Prolog
    pl_init --> pl_global
    pl_init --> pl_prims
    pl_init --> pl_comp
    pl_init --> pl_prof
    pl_init --> pl_thread
    pl_init --> pl_wam
    pl_init --> pl_fli
    pl_init --> pl_error
    pl_init --> pl_gmp
    pl_init --> pl_arith
    pl_init --> os_pl_prologflag
    pl_init --> os_pl_text
    pl_init --> os_pl_os
    pl_init --> os_pl_files
    pl_init --> os_pl_cstack
    pl_init --> os_pl_file
    pl_init --> pl_setup
    pl_init --> pl_proc
    pl_init --> pl_trace
    pl_init --> pl_pro
    pl_init --> pl_tabling
    pl_init --> pl_write
    pl_init --> pl_read
    pl_init --> pl_qlf
    pl_init --> pl_term
    pl_init --> pl_nt
    pl_init --> ___packages_clib_time
    pl_init --> ___packages_clib_sha
    pl_init --> ___packages_sgml_model
    pl_init --> ___packages_sgml_sgml2pl
    pl_init --> minizip_unzip
    pl_init --> pl_zip
    pl_bf --> pl_incl
    pl_event --> term_interface
    pl_event --> default_term
    pl_event --> pl_incl
    pl_event --> SWI_Prolog
    pl_event --> pl_atom
    pl_event --> pl_funct
    pl_event --> pl_global
    pl_event --> pl_inline
    pl_event --> pl_prims
    pl_event --> pl_comp
    pl_event --> pl_copyterm
    pl_event --> pl_thread
    pl_event --> pl_wam
    pl_event --> pl_fli
    pl_event --> pl_attvar
    pl_event --> pl_error
    pl_event --> pl_dbref
    pl_event --> os_pl_option
    pl_event --> pl_proc
    pl_event --> pl_trace
    pl_event --> pl_tabling
    pl_event --> ___packages_sgml_sgml2pl
    pl_event --> minizip_unzip
    pl_transaction --> term_interface
    pl_transaction --> default_term
    pl_transaction --> pl_incl
    pl_transaction --> SWI_Prolog
    pl_transaction --> pl_global
    pl_transaction --> pl_inline
    pl_transaction --> pl_comp
    pl_transaction --> pl_thread
    pl_transaction --> pl_wam
    pl_transaction --> pl_fli
    pl_transaction --> pl_error
    pl_transaction --> pl_dbref
    pl_transaction --> os_pl_option
    pl_transaction --> pl_proc
    pl_transaction --> pl_pro
    pl_transaction --> pl_event
    pl_transaction --> pl_tabling
    pl_transaction --> ___packages_sgml_sgml2pl
    pl_undo --> term_interface
    pl_undo --> default_term
    pl_undo --> os_pl_stream
    pl_undo --> pl_incl
    pl_undo --> SWI_Prolog
    pl_undo --> pl_atom
    pl_undo --> pl_global
    pl_undo --> pl_modul
    pl_undo --> pl_inline
    pl_undo --> pl_comp
    pl_undo --> pl_alloc
    pl_undo --> pl_wam
    pl_undo --> pl_fli
    pl_undo --> pl_attvar
    pl_undo --> pl_error
    pl_undo --> pl_proc
    pl_undo --> pl_tabling
    pl_undo --> pl_trie
    pl_undo --> pl_dde
    pl_undo --> pl_read
    pl_mutex --> term_interface
    pl_mutex --> default_term
    pl_mutex --> os_pl_stream
    pl_mutex --> pl_incl
    pl_mutex --> SWI_Prolog
    pl_mutex --> pl_atom
    pl_mutex --> pl_global
    pl_mutex --> pl_inline
    pl_mutex --> pl_comp
    pl_mutex --> pl_thread
    pl_mutex --> pl_fli
    pl_mutex --> pl_error
    pl_mutex --> os_pl_option
    pl_mutex --> os_pl_table
    pl_mutex --> pl_setup
    pl_mutex --> pl_pro
    pl_mutex --> pl_init
    pl_mutex --> pl_qlf
    pl_bag --> term_interface
    pl_bag --> default_term
    pl_bag --> pl_incl
    pl_bag --> SWI_Prolog
    pl_bag --> pl_global
    pl_bag --> pl_comp
    pl_bag --> pl_rec
    pl_bag --> pl_alloc
    pl_bag --> pl_fli
    pl_bag --> pl_error
    pl_bag --> pl_idgset
    pl_gvar --> term_interface
    pl_gvar --> default_term
    pl_gvar --> pl_incl
    pl_gvar --> SWI_Prolog
    pl_gvar --> pl_global
    pl_gvar --> pl_inline
    pl_gvar --> pl_prims
    pl_gvar --> pl_comp
    pl_gvar --> pl_copyterm
    pl_gvar --> pl_alloc
    pl_gvar --> pl_wam
    pl_gvar --> pl_fli
    pl_gvar --> pl_error
    pl_gvar --> pl_proc
    pl_gvar --> pl_tabling
    pl_gvar --> pl_read
    pl_gvar --> minizip_unzip
    pl_list --> term_interface
    pl_list --> default_term
    pl_list --> pl_incl
    pl_list --> SWI_Prolog
    pl_list --> pl_funct
    pl_list --> pl_global
    pl_list --> pl_inline
    pl_list --> pl_prims
    pl_list --> pl_alloc
    pl_list --> pl_wam
    pl_list --> pl_fli
    pl_list --> pl_error
    pl_list --> pl_arith
    pl_list --> pl_dict
    pl_list --> pl_tabling
    pl_list --> pl_trie
    pl_list --> pl_dde
    pl_list --> pl_read
    pl_dict --> term_interface
    pl_dict --> default_term
    pl_dict --> pl_incl
    pl_dict --> SWI_Prolog
    pl_dict --> pl_atom
    pl_dict --> pl_vmi
    pl_dict --> pl_index
    pl_dict --> pl_funct
    pl_dict --> pl_global
    pl_dict --> pl_inline
    pl_dict --> pl_prims
    pl_dict --> pl_comp
    pl_dict --> pl_alloc
    pl_dict --> pl_wam
    pl_dict --> pl_fli
    pl_dict --> pl_attvar
    pl_dict --> pl_error
    pl_dict --> pl_proc
    pl_dict --> pl_tabling
    pl_dict --> pl_trie
    pl_dict --> pl_dde
    pl_dict --> pl_read
    pl_dict --> ___packages_sgml_sgml2pl
    pl_dict --> minizip_unzip
    pl_btree --> term_interface
    pl_btree --> default_term
    pl_btree --> pl_incl
    pl_btree --> SWI_Prolog
    pl_btree --> pl_global
    pl_btree --> pl_inline
    pl_btree --> pl_prims
    pl_btree --> pl_fli
    pl_btree --> pl_error
    pl_tabling --> term_interface
    pl_tabling --> default_term
    pl_tabling --> os_pl_stream
    pl_tabling --> pl_incl
    pl_tabling --> SWI_Prolog
    pl_tabling --> pl_atom
    pl_tabling --> pl_vmi
    pl_tabling --> pl_index
    pl_tabling --> pl_funct
    pl_tabling --> pl_global
    pl_tabling --> pl_modul
    pl_tabling --> pl_inline
    pl_tabling --> pl_prims
    pl_tabling --> pl_comp
    pl_tabling --> pl_variant
    pl_tabling --> pl_copyterm
    pl_tabling --> pl_termhash
    pl_tabling --> pl_thread
    pl_tabling --> pl_alloc
    pl_tabling --> pl_wam
    pl_tabling --> pl_fli
    pl_tabling --> pl_error
    pl_tabling --> pl_allocpool
    pl_tabling --> pl_idgset
    pl_tabling --> pl_dbref
    pl_tabling --> pl_arith
    pl_tabling --> os_pl_text
    pl_tabling --> os_pl_file
    pl_tabling --> pl_setup
    pl_tabling --> pl_proc
    pl_tabling --> pl_supervisor
    pl_tabling --> pl_init
    pl_tabling --> pl_event
    pl_tabling --> pl_transaction
    pl_tabling --> pl_wrap
    pl_tabling --> pl_trie
    pl_tabling --> pl_write
    pl_tabling --> os_dtoa
    pl_tabling --> pl_dde
    pl_tabling --> pl_read
    pl_tabling --> pl_qlf
    pl_tabling --> ___packages_sgml_model
    pl_tabling --> ___packages_sgml_parser
    pl_tabling --> ___packages_sgml_sgml2pl
    pl_wrap --> term_interface
    pl_wrap --> default_term
    pl_wrap --> os_pl_stream
    pl_wrap --> pl_incl
    pl_wrap --> SWI_Prolog
    pl_wrap --> pl_atom
    pl_wrap --> pl_vmi
    pl_wrap --> pl_global
    pl_wrap --> pl_inline
    pl_wrap --> pl_comp
    pl_wrap --> pl_thread
    pl_wrap --> pl_alloc
    pl_wrap --> pl_wam
    pl_wrap --> pl_fli
    pl_wrap --> pl_error
    pl_wrap --> pl_dbref
    pl_wrap --> pl_arith
    pl_wrap --> os_pl_text
    pl_wrap --> pl_proc
    pl_wrap --> pl_supervisor
    pl_wrap --> pl_tabling
    pl_wrap --> ___packages_sgml_sgml2pl
    pl_trie --> term_interface
    pl_trie --> default_term
    pl_trie --> os_pl_stream
    pl_trie --> pl_incl
    pl_trie --> SWI_Prolog
    pl_trie --> pl_atom
    pl_trie --> pl_termwalk
    pl_trie --> pl_vmi
    pl_trie --> pl_funct
    pl_trie --> pl_global
    pl_trie --> pl_inline
    pl_trie --> pl_prims
    pl_trie --> pl_comp
    pl_trie --> pl_rec
    pl_trie --> pl_coverage
    pl_trie --> pl_prof
    pl_trie --> pl_gc
    pl_trie --> pl_alloc
    pl_trie --> pl_wam
    pl_trie --> pl_fli
    pl_trie --> pl_attvar
    pl_trie --> pl_error
    pl_trie --> pl_allocpool
    pl_trie --> pl_idgset
    pl_trie --> pl_dbref
    pl_trie --> pl_arith
    pl_trie --> os_pl_text
    pl_trie --> os_pl_file
    pl_trie --> pl_proc
    pl_trie --> pl_tabling
    pl_trie --> pl_dde
    pl_trie --> pl_read
    pl_op --> term_interface
    pl_op --> default_term
    pl_op --> pl_incl
    pl_op --> SWI_Prolog
    pl_op --> pl_atom
    pl_op --> pl_global
    pl_op --> pl_modul
    pl_op --> pl_inline
    pl_op --> pl_comp
    pl_op --> pl_wam
    pl_op --> pl_fli
    pl_op --> pl_error
    pl_op --> pl_arith
    pl_op --> os_pl_text
    pl_op --> pl_tabling
    pl_op --> ___packages_sgml_sgml2pl
    pl_write --> term_interface
    pl_write --> default_term
    pl_write --> os_pl_utf8
    pl_write --> os_pl_ctype
    pl_write --> os_pl_stream
    pl_write --> pl_incl
    pl_write --> SWI_Prolog
    pl_write --> pl_atom
    pl_write --> pl_funct
    pl_write --> pl_global
    pl_write --> pl_modul
    pl_write --> pl_inline
    pl_write --> pl_prims
    pl_write --> pl_comp
    pl_write --> pl_thread
    pl_write --> pl_wam
    pl_write --> pl_fli
    pl_write --> pl_attvar
    pl_write --> pl_error
    pl_write --> pl_dbref
    pl_write --> pl_arith
    pl_write --> os_pl_option
    pl_write --> os_pl_prologflag
    pl_write --> os_pl_text
    pl_write --> os_pl_file
    pl_write --> pl_proc
    pl_write --> pl_undo
    pl_write --> pl_mutex
    pl_write --> pl_dict
    pl_write --> pl_tabling
    pl_write --> pl_wrap
    pl_write --> pl_trie
    pl_write --> pl_op
    pl_write --> pl_dde
    pl_write --> pl_read
    pl_write --> pl_string
    pl_write --> os_pl_fmt
    pl_write --> os_pl_locale
    pl_write --> ___packages_clib_memfile
    pl_write --> ___packages_sgml_sgml2pl
    os_dtoa --> default_term
    os_dtoa --> os_pl_utf8
    pl_sys --> term_interface
    pl_sys --> default_term
    pl_sys --> os_pl_ctype
    pl_sys --> os_pl_stream
    pl_sys --> pl_incl
    pl_sys --> SWI_Prolog
    pl_sys --> pl_global
    pl_sys --> pl_prims
    pl_sys --> pl_wam
    pl_sys --> pl_fli
    pl_sys --> pl_error
    pl_sys --> os_pl_text
    pl_sys --> os_pl_os
    pl_sys --> os_pl_file
    pl_sys --> os_pl_locale
    pl_sys --> minizip_unzip
    pl_dde --> term_interface
    pl_dde --> default_term
    pl_dde --> pl_incl
    pl_dde --> SWI_Prolog
    pl_dde --> pl_global
    pl_dde --> pl_modul
    pl_dde --> pl_comp
    pl_dde --> pl_wam
    pl_dde --> pl_fli
    pl_dde --> pl_error
    pl_dde --> pl_arith
    pl_dde --> os_pl_text
    pl_dde --> pl_proc
    pl_dde --> pl_tabling
    pl_dde --> pl_trie
    pl_dde --> pl_ntconsole
    pl_dde --> pl_read
    pl_dde --> pl_nt
    pl_ntconsole --> term_interface
    pl_ntconsole --> default_term
    pl_ntconsole --> os_pl_stream
    pl_ntconsole --> SWI_Prolog
    pl_ntconsole --> pl_comp
    pl_ntconsole --> pl_arith
    pl_ntconsole --> os_pl_file
    pl_ntconsole --> pl_tabling
    pl_ntconsole --> pl_trie
    pl_ntconsole --> pl_dde
    pl_ntconsole --> pl_read
    pl_ntconsole --> pl_string
    pl_ntconsole --> pl_nt
    pl_read --> term_interface
    pl_read --> default_term
    pl_read --> pl_hash
    pl_read --> os_pl_utf8
    pl_read --> pl_umap
    pl_read --> os_pl_ctype
    pl_read --> os_pl_string
    pl_read --> os_pl_stream
    pl_read --> pl_incl
    pl_read --> SWI_Prolog
    pl_read --> pl_atom
    pl_read --> pl_index
    pl_read --> pl_funct
    pl_read --> pl_global
    pl_read --> pl_modul
    pl_read --> pl_inline
    pl_read --> pl_prims
    pl_read --> pl_comp
    pl_read --> pl_variant
    pl_read --> pl_gc
    pl_read --> pl_alloc
    pl_read --> pl_wam
    pl_read --> pl_fli
    pl_read --> pl_attvar
    pl_read --> pl_error
    pl_read --> pl_gmp
    pl_read --> pl_arith
    pl_read --> os_pl_option
    pl_read --> os_pl_prologflag
    pl_read --> os_pl_text
    pl_read --> os_pl_file
    pl_read --> pl_proc
    pl_read --> pl_pro
    pl_read --> pl_init
    pl_read --> pl_dict
    pl_read --> pl_tabling
    pl_read --> pl_trie
    pl_read --> pl_op
    pl_read --> pl_write
    pl_read --> pl_dde
    pl_read --> pl_string
    pl_read --> os_pl_tai
    pl_read --> ___packages_clib_uri
    pl_read --> ___packages_sgml_sgml2pl
    pl_read --> minizip_unzip
    pl_qlf --> term_interface
    pl_qlf --> default_term
    pl_qlf --> os_pl_stream
    pl_qlf --> pl_incl
    pl_qlf --> SWI_Prolog
    pl_qlf --> pl_atom
    pl_qlf --> pl_vmi
    pl_qlf --> pl_funct
    pl_qlf --> pl_global
    pl_qlf --> pl_modul
    pl_qlf --> pl_inline
    pl_qlf --> pl_prims
    pl_qlf --> pl_comp
    pl_qlf --> pl_cont
    pl_qlf --> pl_alloc
    pl_qlf --> pl_wam
    pl_qlf --> pl_fli
    pl_qlf --> pl_error
    pl_qlf --> pl_dbref
    pl_qlf --> pl_gmp
    pl_qlf --> pl_arith
    pl_qlf --> os_pl_option
    pl_qlf --> os_pl_prologflag
    pl_qlf --> os_pl_text
    pl_qlf --> os_pl_os
    pl_qlf --> os_pl_files
    pl_qlf --> os_pl_glob
    pl_qlf --> os_pl_table
    pl_qlf --> os_pl_file
    pl_qlf --> pl_setup
    pl_qlf --> pl_proc
    pl_qlf --> pl_srcfile
    pl_qlf --> pl_pro
    pl_qlf --> pl_init
    pl_qlf --> pl_dict
    pl_qlf --> pl_tabling
    pl_qlf --> pl_trie
    pl_qlf --> pl_dde
    pl_qlf --> pl_read
    pl_qlf --> ___packages_clib_uri
    pl_qlf --> ___packages_sgml_sgml2pl
    pl_qlf --> minizip_unzip
    pl_qlf --> gd_template
    pl_string --> term_interface
    pl_string --> default_term
    pl_string --> os_pl_utf8
    pl_string --> os_pl_stream
    pl_string --> pl_incl
    pl_string --> SWI_Prolog
    pl_string --> pl_atom
    pl_string --> pl_global
    pl_string --> pl_prims
    pl_string --> pl_alloc
    pl_string --> pl_wam
    pl_string --> pl_fli
    pl_string --> pl_error
    pl_string --> pl_arith
    pl_string --> os_pl_text
    pl_string --> os_pl_file
    pl_string --> pl_tabling
    pl_string --> pl_trie
    pl_string --> pl_dde
    pl_string --> pl_read
    pl_string --> ___packages_sgml_sgml2pl
    pl_string --> minizip_unzip
    os_pl_fmt --> term_interface
    os_pl_fmt --> default_term
    os_pl_fmt --> os_pl_utf8
    os_pl_fmt --> os_pl_ctype
    os_pl_fmt --> os_pl_stream
    os_pl_fmt --> pl_incl
    os_pl_fmt --> SWI_Prolog
    os_pl_fmt --> pl_global
    os_pl_fmt --> pl_prims
    os_pl_fmt --> pl_comp
    os_pl_fmt --> pl_wam
    os_pl_fmt --> pl_fli
    os_pl_fmt --> pl_error
    os_pl_fmt --> pl_gmp
    os_pl_fmt --> pl_arith
    os_pl_fmt --> os_pl_text
    os_pl_fmt --> os_pl_file
    os_pl_fmt --> pl_proc
    os_pl_fmt --> pl_pro
    os_pl_fmt --> pl_tabling
    os_pl_fmt --> pl_trie
    os_pl_fmt --> pl_write
    os_pl_fmt --> pl_dde
    os_pl_fmt --> pl_read
    os_pl_fmt --> pl_string
    os_pl_fmt --> ___packages_sgml_sgml2pl
    pl_dwim --> term_interface
    pl_dwim --> default_term
    pl_dwim --> os_pl_ctype
    pl_dwim --> pl_incl
    pl_dwim --> SWI_Prolog
    pl_dwim --> pl_global
    pl_dwim --> pl_comp
    pl_dwim --> pl_fli
    pl_dwim --> os_pl_text
    pl_dwim --> pl_proc
    pl_dwim --> pl_tabling
    pl_dwim --> ___packages_sgml_sgml2pl
    os_pl_ctype_pred --> term_interface
    os_pl_ctype_pred --> default_term
    os_pl_ctype_pred --> os_pl_utf8
    os_pl_ctype_pred --> pl_umap
    os_pl_ctype_pred --> os_pl_ctype
    os_pl_ctype_pred --> os_pl_stream
    os_pl_ctype_pred --> pl_incl
    os_pl_ctype_pred --> SWI_Prolog
    os_pl_ctype_pred --> pl_atom
    os_pl_ctype_pred --> pl_global
    os_pl_ctype_pred --> pl_thread
    os_pl_ctype_pred --> pl_wam
    os_pl_ctype_pred --> pl_fli
    os_pl_ctype_pred --> pl_error
    os_pl_ctype_pred --> pl_arith
    os_pl_ctype_pred --> os_pl_text
    os_pl_ctype_pred --> os_pl_os
    os_pl_ctype_pred --> os_pl_file
    os_pl_ctype_pred --> pl_tabling
    os_pl_ctype_pred --> pl_trie
    os_pl_ctype_pred --> pl_sys
    os_pl_ctype_pred --> pl_dde
    os_pl_ctype_pred --> pl_read
    os_pl_ctype_pred --> pl_string
    os_pl_ctype_pred --> ___packages_sgml_sgml2pl
    os_pl_libtai --> default_term
    os_pl_tai --> term_interface
    os_pl_tai --> default_term
    os_pl_tai --> os_pl_stream
    os_pl_tai --> pl_incl
    os_pl_tai --> SWI_Prolog
    os_pl_tai --> pl_global
    os_pl_tai --> pl_comp
    os_pl_tai --> pl_fli
    os_pl_tai --> pl_error
    os_pl_tai --> pl_arith
    os_pl_tai --> os_pl_text
    os_pl_tai --> os_pl_os
    os_pl_tai --> os_pl_file
    os_pl_tai --> pl_srcfile
    os_pl_tai --> pl_tabling
    os_pl_tai --> pl_trie
    os_pl_tai --> pl_write
    os_pl_tai --> pl_dde
    os_pl_tai --> pl_read
    os_pl_tai --> os_pl_fmt
    os_pl_tai --> os_pl_libtai
    os_pl_tai --> minizip_unzip
    os_pl_locale --> term_interface
    os_pl_locale --> default_term
    os_pl_locale --> os_pl_ctype
    os_pl_locale --> os_pl_stream
    os_pl_locale --> pl_incl
    os_pl_locale --> SWI_Prolog
    os_pl_locale --> pl_atom
    os_pl_locale --> pl_global
    os_pl_locale --> pl_inline
    os_pl_locale --> pl_comp
    os_pl_locale --> pl_thread
    os_pl_locale --> pl_fli
    os_pl_locale --> pl_error
    os_pl_locale --> os_pl_text
    os_pl_locale --> os_pl_os
    os_pl_locale --> os_pl_file
    os_pl_locale --> pl_srcfile
    os_pl_locale --> pl_read
    os_pl_locale --> os_pl_tai
    os_pl_locale --> ___packages_sgml_sgml2pl
    os_pl_locale --> minizip_unzip
    pl_term --> term_interface
    pl_term --> default_term
    pl_term --> os_pl_stream
    pl_term --> pl_incl
    pl_term --> SWI_Prolog
    pl_term --> pl_global
    pl_term --> pl_inline
    pl_term --> pl_comp
    pl_term --> pl_thread
    pl_term --> pl_fli
    pl_term --> pl_error
    pl_term --> os_pl_os
    pl_term --> os_pl_file
    pl_term --> pl_tabling
    pl_term --> pl_trie
    pl_term --> pl_dde
    pl_term --> pl_read
    pl_term --> ___packages_sgml_sgml2pl
    pl_nt --> term_interface
    pl_nt --> default_term
    pl_nt --> pl_incl
    pl_nt --> SWI_Prolog
    pl_nt --> pl_global
    pl_nt --> pl_comp
    pl_nt --> pl_wam
    pl_nt --> pl_fli
    pl_nt --> pl_error
    pl_nt --> pl_arith
    pl_nt --> os_pl_text
    pl_nt --> os_pl_os
    pl_nt --> os_pl_files
    pl_nt --> os_pl_file
    pl_nt --> pl_init
    pl_nt --> os_dtoa
    pl_nt --> pl_dde
    pl_nt --> pl_ntconsole
    pl_nt --> pl_read
    pl_nt --> pl_string
    pl_nt --> ___packages_sgml_parser
    pl_nt --> pl_load
    os_windows_uxnt --> default_term
    os_windows_uxnt --> os_pl_utf8
    os_windows_uxnt --> pl_incl
    os_windows_uxnt --> SWI_Prolog
    os_windows_uxnt --> pl_global
    os_windows_uxnt --> pl_error
    os_windows_uxnt --> pl_arith
    os_windows_uxnt --> os_pl_text
    os_windows_uxnt --> pl_tabling
    os_windows_uxnt --> pl_trie
    os_windows_uxnt --> pl_dde
    os_windows_uxnt --> pl_read
    os_windows_uxnt --> pl_string
    os_windows_uxnt --> ___packages_sgml_util
    os_windows_uxnt --> ___packages_sgml_parser
    os_windows_uxnt --> ___packages_sgml_sgml2pl
    os_windows_uxnt --> minizip_unzip
    ___packages_clib_error --> term_interface
    ___packages_clib_error --> default_term
    ___packages_clib_error --> os_pl_stream
    ___packages_clib_error --> SWI_Prolog
    ___packages_clib_error --> pl_global
    ___packages_clib_error --> pl_wam
    ___packages_clib_error --> pl_fli
    ___packages_clib_error --> pl_error
    ___packages_clib_error --> pl_arith
    ___packages_clib_error --> os_pl_text
    ___packages_clib_files --> term_interface
    ___packages_clib_files --> default_term
    ___packages_clib_files --> pl_incl
    ___packages_clib_files --> SWI_Prolog
    ___packages_clib_files --> pl_global
    ___packages_clib_files --> pl_fli
    ___packages_clib_files --> pl_error
    ___packages_clib_files --> os_pl_os
    ___packages_clib_files --> os_pl_files
    ___packages_clib_files --> ___packages_clib_error
    ___packages_clib_files --> ___packages_sgml_model
    ___packages_clib_files --> pl_ext
    ___packages_clib_form --> term_interface
    ___packages_clib_form --> default_term
    ___packages_clib_form --> pl_incl
    ___packages_clib_form --> SWI_Prolog
    ___packages_clib_form --> pl_global
    ___packages_clib_form --> pl_fli
    ___packages_clib_form --> pl_error
    ___packages_clib_form --> pl_arith
    ___packages_clib_form --> os_pl_os
    ___packages_clib_form --> pl_tabling
    ___packages_clib_form --> pl_trie
    ___packages_clib_form --> pl_dde
    ___packages_clib_form --> pl_read
    ___packages_clib_form --> pl_string
    ___packages_clib_form --> ___packages_clib_error
    ___packages_clib_form --> ___packages_sgml_sgml2pl
    ___packages_clib_cgi --> default_term
    ___packages_clib_cgi --> pl_incl
    ___packages_clib_cgi --> SWI_Prolog
    ___packages_clib_cgi --> pl_global
    ___packages_clib_cgi --> pl_fli
    ___packages_clib_cgi --> os_pl_os
    ___packages_clib_cgi --> pl_read
    ___packages_clib_cgi --> ___packages_clib_form
    ___packages_clib_cgi --> pl_ext
    ___packages_clib_unix --> term_interface
    ___packages_clib_unix --> default_term
    ___packages_clib_unix --> os_pl_stream
    ___packages_clib_unix --> pl_incl
    ___packages_clib_unix --> SWI_Prolog
    ___packages_clib_unix --> pl_global
    ___packages_clib_unix --> pl_comp
    ___packages_clib_unix --> pl_fli
    ___packages_clib_unix --> pl_error
    ___packages_clib_unix --> os_pl_os
    ___packages_clib_unix --> os_pl_file
    ___packages_clib_unix --> pl_setup
    ___packages_clib_unix --> pl_tabling
    ___packages_clib_unix --> pl_trie
    ___packages_clib_unix --> pl_dde
    ___packages_clib_unix --> pl_read
    ___packages_clib_unix --> pl_string
    ___packages_clib_unix --> ___packages_clib_error
    ___packages_clib_unix --> ___packages_clib_hash_stream
    ___packages_clib_unix --> ___packages_clib_process
    ___packages_clib_unix --> ___packages_clib_memfile
    ___packages_clib_unix --> ___packages_clib_prolog_stream
    ___packages_clib_unix --> ___packages_clib_socket
    ___packages_clib_unix --> ___packages_sgml_sgml2pl
    ___packages_clib_unix --> minizip_unzip
    ___packages_clib_unix --> pl_zip
    ___packages_clib_unix --> pl_ext
    ___packages_clib_time --> term_interface
    ___packages_clib_time --> default_term
    ___packages_clib_time --> os_pl_stream
    ___packages_clib_time --> pl_incl
    ___packages_clib_time --> ___packages_clib_time_types
    ___packages_clib_time --> SWI_Prolog
    ___packages_clib_time --> pl_global
    ___packages_clib_time --> pl_comp
    ___packages_clib_time --> pl_thread
    ___packages_clib_time --> pl_wam
    ___packages_clib_time --> pl_fli
    ___packages_clib_time --> pl_error
    ___packages_clib_time --> pl_arith
    ___packages_clib_time --> os_pl_option
    ___packages_clib_time --> pl_setup
    ___packages_clib_time --> pl_tabling
    ___packages_clib_time --> pl_trie
    ___packages_clib_time --> pl_read
    ___packages_clib_time --> ___packages_clib_error
    ___packages_clib_time --> ___packages_sgml_sgml2pl
    ___packages_clib_time --> pl_ext
    ___packages_clib_uri --> term_interface
    ___packages_clib_uri --> default_term
    ___packages_clib_uri --> os_pl_utf8
    ___packages_clib_uri --> pl_incl
    ___packages_clib_uri --> SWI_Prolog
    ___packages_clib_uri --> pl_global
    ___packages_clib_uri --> pl_cont
    ___packages_clib_uri --> pl_fli
    ___packages_clib_uri --> pl_error
    ___packages_clib_uri --> pl_arith
    ___packages_clib_uri --> pl_tabling
    ___packages_clib_uri --> pl_trie
    ___packages_clib_uri --> pl_dde
    ___packages_clib_uri --> pl_read
    ___packages_clib_uri --> pl_string
    ___packages_clib_uri --> pl_ext
    ___packages_clib_md5 --> term_interface
    ___packages_clib_md5 --> default_term
    ___packages_clib_md5 --> pl_incl
    ___packages_clib_md5 --> SWI_Prolog
    ___packages_clib_md5 --> pl_global
    ___packages_clib_md5 --> pl_fli
    ___packages_clib_md5 --> pl_error
    ___packages_clib_md5 --> os_pl_option
    ___packages_clib_md5 --> pl_ext
    ___packages_clib_sha --> term_interface
    ___packages_clib_sha --> default_term
    ___packages_clib_sha --> pl_incl
    ___packages_clib_sha --> SWI_Prolog
    ___packages_clib_sha --> pl_global
    ___packages_clib_sha --> pl_fli
    ___packages_clib_sha --> pl_error
    ___packages_clib_sha --> os_pl_option
    ___packages_clib_sha --> pl_tabling
    ___packages_clib_sha --> pl_trie
    ___packages_clib_sha --> pl_dde
    ___packages_clib_sha --> pl_read
    ___packages_clib_sha --> ___packages_clib_error
    ___packages_clib_sha --> minizip_unzip
    ___packages_clib_sha --> pl_ext
    ___packages_clib_md5passwd --> default_term
    ___packages_clib_md5passwd --> pl_incl
    ___packages_clib_md5passwd --> ___packages_clib_md5
    ___packages_clib_crypt --> term_interface
    ___packages_clib_crypt --> default_term
    ___packages_clib_crypt --> os_pl_stream
    ___packages_clib_crypt --> pl_incl
    ___packages_clib_crypt --> SWI_Prolog
    ___packages_clib_crypt --> pl_global
    ___packages_clib_crypt --> pl_comp
    ___packages_clib_crypt --> pl_fli
    ___packages_clib_crypt --> pl_error
    ___packages_clib_crypt --> os_pl_file
    ___packages_clib_crypt --> pl_nt
    ___packages_clib_crypt --> ___packages_clib_error
    ___packages_clib_crypt --> ___packages_clib_md5passwd
    ___packages_clib_crypt --> pl_load
    ___packages_clib_crypt --> minizip_unzip
    ___packages_clib_crypt --> pl_ext
    ___packages_clib_hash_stream --> term_interface
    ___packages_clib_hash_stream --> default_term
    ___packages_clib_hash_stream --> os_pl_stream
    ___packages_clib_hash_stream --> pl_incl
    ___packages_clib_hash_stream --> SWI_Prolog
    ___packages_clib_hash_stream --> pl_global
    ___packages_clib_hash_stream --> pl_fli
    ___packages_clib_hash_stream --> pl_error
    ___packages_clib_hash_stream --> os_pl_option
    ___packages_clib_hash_stream --> os_pl_file
    ___packages_clib_hash_stream --> pl_string
    ___packages_clib_hash_stream --> ___packages_clib_unix
    ___packages_clib_hash_stream --> ___packages_clib_md5
    ___packages_clib_hash_stream --> ___packages_clib_sha
    ___packages_clib_hash_stream --> ___packages_clib_process
    ___packages_clib_hash_stream --> ___packages_clib_memfile
    ___packages_clib_hash_stream --> ___packages_clib_prolog_stream
    ___packages_clib_hash_stream --> ___packages_clib_socket
    ___packages_clib_hash_stream --> ___packages_sgml_sgml2pl
    ___packages_clib_hash_stream --> pl_zip
    ___packages_clib_hash_stream --> pl_ext
    ___packages_clib_process --> term_interface
    ___packages_clib_process --> default_term
    ___packages_clib_process --> os_pl_stream
    ___packages_clib_process --> pl_incl
    ___packages_clib_process --> SWI_Prolog
    ___packages_clib_process --> pl_global
    ___packages_clib_process --> pl_comp
    ___packages_clib_process --> pl_fli
    ___packages_clib_process --> pl_error
    ___packages_clib_process --> pl_arith
    ___packages_clib_process --> os_pl_option
    ___packages_clib_process --> os_pl_text
    ___packages_clib_process --> os_pl_os
    ___packages_clib_process --> os_pl_file
    ___packages_clib_process --> pl_setup
    ___packages_clib_process --> pl_tabling
    ___packages_clib_process --> pl_trie
    ___packages_clib_process --> pl_dde
    ___packages_clib_process --> pl_read
    ___packages_clib_process --> pl_string
    ___packages_clib_process --> ___packages_clib_error
    ___packages_clib_process --> ___packages_clib_unix
    ___packages_clib_process --> ___packages_clib_hash_stream
    ___packages_clib_process --> ___packages_clib_memfile
    ___packages_clib_process --> ___packages_clib_prolog_stream
    ___packages_clib_process --> ___packages_clib_socket
    ___packages_clib_process --> ___packages_sgml_sgml2pl
    ___packages_clib_process --> minizip_unzip
    ___packages_clib_process --> pl_zip
    ___packages_clib_process --> pl_ext
    ___packages_clib_uid --> term_interface
    ___packages_clib_uid --> default_term
    ___packages_clib_uid --> os_pl_stream
    ___packages_clib_uid --> pl_incl
    ___packages_clib_uid --> SWI_Prolog
    ___packages_clib_uid --> pl_global
    ___packages_clib_uid --> pl_fli
    ___packages_clib_uid --> pl_error
    ___packages_clib_uid --> os_pl_os
    ___packages_clib_uid --> pl_setup
    ___packages_clib_uid --> ___packages_clib_unix
    ___packages_clib_uid --> ___packages_sgml_sgml2pl
    ___packages_clib_uid --> minizip_unzip
    ___packages_clib_uid --> pl_ext
    ___packages_clib_readutil --> term_interface
    ___packages_clib_readutil --> default_term
    ___packages_clib_readutil --> os_pl_utf8
    ___packages_clib_readutil --> os_pl_stream
    ___packages_clib_readutil --> pl_incl
    ___packages_clib_readutil --> SWI_Prolog
    ___packages_clib_readutil --> pl_global
    ___packages_clib_readutil --> pl_wam
    ___packages_clib_readutil --> pl_fli
    ___packages_clib_readutil --> os_pl_file
    ___packages_clib_readutil --> pl_string
    ___packages_clib_readutil --> pl_ext
    ___packages_clib_memfile --> term_interface
    ___packages_clib_memfile --> default_term
    ___packages_clib_memfile --> os_pl_stream
    ___packages_clib_memfile --> pl_incl
    ___packages_clib_memfile --> SWI_Prolog
    ___packages_clib_memfile --> pl_atom
    ___packages_clib_memfile --> pl_global
    ___packages_clib_memfile --> pl_comp
    ___packages_clib_memfile --> pl_wam
    ___packages_clib_memfile --> pl_fli
    ___packages_clib_memfile --> pl_error
    ___packages_clib_memfile --> pl_idgset
    ___packages_clib_memfile --> pl_arith
    ___packages_clib_memfile --> os_pl_option
    ___packages_clib_memfile --> os_pl_file
    ___packages_clib_memfile --> pl_read
    ___packages_clib_memfile --> ___packages_clib_error
    ___packages_clib_memfile --> ___packages_clib_unix
    ___packages_clib_memfile --> ___packages_clib_hash_stream
    ___packages_clib_memfile --> ___packages_clib_process
    ___packages_clib_memfile --> ___packages_clib_prolog_stream
    ___packages_clib_memfile --> ___packages_clib_socket
    ___packages_clib_memfile --> ___packages_sgml_sgml2pl
    ___packages_clib_memfile --> pl_zip
    ___packages_clib_memfile --> pl_ext
    ___packages_clib_prolog_stream --> term_interface
    ___packages_clib_prolog_stream --> default_term
    ___packages_clib_prolog_stream --> os_pl_ctype
    ___packages_clib_prolog_stream --> os_pl_stream
    ___packages_clib_prolog_stream --> pl_incl
    ___packages_clib_prolog_stream --> SWI_Prolog
    ___packages_clib_prolog_stream --> pl_global
    ___packages_clib_prolog_stream --> pl_comp
    ___packages_clib_prolog_stream --> pl_wam
    ___packages_clib_prolog_stream --> pl_fli
    ___packages_clib_prolog_stream --> pl_error
    ___packages_clib_prolog_stream --> os_pl_file
    ___packages_clib_prolog_stream --> os_pl_ctype_pred
    ___packages_clib_prolog_stream --> os_pl_locale
    ___packages_clib_prolog_stream --> ___packages_clib_unix
    ___packages_clib_prolog_stream --> ___packages_clib_hash_stream
    ___packages_clib_prolog_stream --> ___packages_clib_process
    ___packages_clib_prolog_stream --> ___packages_clib_memfile
    ___packages_clib_prolog_stream --> ___packages_clib_socket
    ___packages_clib_prolog_stream --> ___packages_sgml_sgml2pl
    ___packages_clib_prolog_stream --> pl_zip
    ___packages_clib_prolog_stream --> pl_ext
    ___packages_clib_rlimit --> default_term
    ___packages_clib_rlimit --> pl_incl
    ___packages_clib_rlimit --> SWI_Prolog
    ___packages_clib_rlimit --> pl_global
    ___packages_clib_rlimit --> pl_fli
    ___packages_clib_rlimit --> os_pl_os
    ___packages_clib_rlimit --> ___packages_clib_error
    ___packages_clib_rlimit --> pl_ext
    ___packages_clib_syslog --> default_term
    ___packages_clib_syslog --> pl_incl
    ___packages_clib_syslog --> SWI_Prolog
    ___packages_clib_syslog --> pl_global
    ___packages_clib_syslog --> pl_fli
    ___packages_clib_syslog --> pl_error
    ___packages_clib_syslog --> os_pl_os
    ___packages_clib_syslog --> ___packages_clib_rlimit
    ___packages_clib_syslog --> pl_ext
    ___packages_clib_mallocinfo --> term_interface
    ___packages_clib_mallocinfo --> default_term
    ___packages_clib_mallocinfo --> pl_incl
    ___packages_clib_mallocinfo --> SWI_Prolog
    ___packages_clib_mallocinfo --> pl_global
    ___packages_clib_mallocinfo --> pl_comp
    ___packages_clib_mallocinfo --> pl_fli
    ___packages_clib_mallocinfo --> os_pl_os
    ___packages_clib_mallocinfo --> ___packages_clib_error
    ___packages_clib_mallocinfo --> minizip_unzip
    ___packages_clib_mallocinfo --> pl_ext
    ___packages_clib_streaminfo --> default_term
    ___packages_clib_streaminfo --> os_pl_stream
    ___packages_clib_streaminfo --> pl_incl
    ___packages_clib_streaminfo --> SWI_Prolog
    ___packages_clib_streaminfo --> pl_global
    ___packages_clib_streaminfo --> pl_fli
    ___packages_clib_streaminfo --> os_pl_file
    ___packages_clib_streaminfo --> pl_tabling
    ___packages_clib_streaminfo --> pl_trie
    ___packages_clib_streaminfo --> pl_dde
    ___packages_clib_streaminfo --> pl_read
    ___packages_clib_streaminfo --> pl_string
    ___packages_clib_streaminfo --> ___packages_clib_error
    ___packages_clib_streaminfo --> pl_ext
    ___packages_clib_uuid --> term_interface
    ___packages_clib_uuid --> default_term
    ___packages_clib_uuid --> pl_incl
    ___packages_clib_uuid --> SWI_Prolog
    ___packages_clib_uuid --> pl_atom
    ___packages_clib_uuid --> pl_global
    ___packages_clib_uuid --> pl_comp
    ___packages_clib_uuid --> pl_fli
    ___packages_clib_uuid --> pl_error
    ___packages_clib_uuid --> os_pl_option
    ___packages_clib_uuid --> pl_init
    ___packages_clib_uuid --> pl_read
    ___packages_clib_uuid --> pl_ext
    ___packages_clib_sched --> term_interface
    ___packages_clib_sched --> default_term
    ___packages_clib_sched --> os_pl_stream
    ___packages_clib_sched --> pl_incl
    ___packages_clib_sched --> SWI_Prolog
    ___packages_clib_sched --> pl_global
    ___packages_clib_sched --> pl_fli
    ___packages_clib_sched --> pl_error
    ___packages_clib_sched --> os_pl_os
    ___packages_clib_sched --> ___packages_clib_error
    ___packages_clib_sched --> pl_ext
    ___packages_clib_nonblockio --> term_interface
    ___packages_clib_nonblockio --> default_term
    ___packages_clib_nonblockio --> os_pl_stream
    ___packages_clib_nonblockio --> pl_incl
    ___packages_clib_nonblockio --> SWI_Prolog
    ___packages_clib_nonblockio --> pl_global
    ___packages_clib_nonblockio --> pl_comp
    ___packages_clib_nonblockio --> pl_fli
    ___packages_clib_nonblockio --> pl_error
    ___packages_clib_nonblockio --> pl_arith
    ___packages_clib_nonblockio --> os_pl_text
    ___packages_clib_nonblockio --> pl_setup
    ___packages_clib_nonblockio --> pl_read
    ___packages_clib_nonblockio --> minizip_unzip
    ___packages_clib_socket --> term_interface
    ___packages_clib_socket --> default_term
    ___packages_clib_socket --> os_pl_stream
    ___packages_clib_socket --> pl_incl
    ___packages_clib_socket --> SWI_Prolog
    ___packages_clib_socket --> pl_atom
    ___packages_clib_socket --> pl_global
    ___packages_clib_socket --> pl_comp
    ___packages_clib_socket --> pl_wam
    ___packages_clib_socket --> pl_fli
    ___packages_clib_socket --> pl_error
    ___packages_clib_socket --> os_pl_option
    ___packages_clib_socket --> os_pl_files
    ___packages_clib_socket --> os_pl_file
    ___packages_clib_socket --> pl_dict
    ___packages_clib_socket --> pl_tabling
    ___packages_clib_socket --> pl_trie
    ___packages_clib_socket --> pl_dde
    ___packages_clib_socket --> pl_read
    ___packages_clib_socket --> pl_string
    ___packages_clib_socket --> ___packages_clib_unix
    ___packages_clib_socket --> ___packages_clib_hash_stream
    ___packages_clib_socket --> ___packages_clib_process
    ___packages_clib_socket --> ___packages_clib_memfile
    ___packages_clib_socket --> ___packages_clib_prolog_stream
    ___packages_clib_socket --> ___packages_clib_nonblockio
    ___packages_clib_socket --> ___packages_sgml_sgml2pl
    ___packages_clib_socket --> minizip_unzip
    ___packages_clib_socket --> pl_zip
    ___packages_clib_socket --> pl_ext
    ___packages_sgml_utf8 --> default_term
    ___packages_sgml_utf8 --> pl_incl
    ___packages_sgml_utf8 --> pl_tabling
    ___packages_sgml_utf8 --> pl_trie
    ___packages_sgml_utf8 --> pl_dde
    ___packages_sgml_utf8 --> pl_read
    ___packages_sgml_util --> default_term
    ___packages_sgml_util --> pl_incl
    ___packages_sgml_util --> pl_cont
    ___packages_sgml_util --> pl_tabling
    ___packages_sgml_util --> pl_trie
    ___packages_sgml_util --> pl_dde
    ___packages_sgml_util --> pl_read
    ___packages_sgml_util --> ___packages_sgml_sgmldefs
    ___packages_sgml_util --> ___packages_sgml_utf8
    ___packages_sgml_util --> ___packages_sgml_sgml2pl
    ___packages_sgml_model_h --> pl_tabling
    ___packages_sgml_model_h --> ___packages_sgml_dtd
    ___packages_sgml_dtd --> default_term
    ___packages_sgml_dtd --> pl_incl
    ___packages_sgml_dtd --> pl_tabling
    ___packages_sgml_dtd --> ___packages_sgml_sgmldefs
    ___packages_sgml_dtd --> ___packages_sgml_model_h
    ___packages_sgml_dtd --> ___packages_sgml_parser
    ___packages_sgml_charmap --> ___packages_sgml_sgmldefs
    ___packages_sgml_charmap --> ___packages_sgml_dtd
    ___packages_sgml_model --> default_term
    ___packages_sgml_model --> pl_incl
    ___packages_sgml_model --> pl_prims
    ___packages_sgml_model --> pl_tabling
    ___packages_sgml_model --> ___packages_sgml_model_h
    ___packages_sgml_model --> ___packages_sgml_dtd
    ___packages_sgml_xmlns_h --> pl_tabling
    ___packages_sgml_xmlns_h --> ___packages_sgml_dtd
    ___packages_sgml_parser_h --> pl_incl
    ___packages_sgml_parser_h --> pl_global
    ___packages_sgml_parser_h --> ___packages_sgml_sgmldefs
    ___packages_sgml_parser_h --> ___packages_sgml_util
    ___packages_sgml_parser_h --> ___packages_sgml_dtd
    ___packages_sgml_parser_h --> ___packages_sgml_xmlns_h
    ___packages_sgml_parser_h --> ___packages_sgml_sgml2pl
    ___packages_sgml_xmlns --> default_term
    ___packages_sgml_xmlns --> pl_incl
    ___packages_sgml_xmlns --> pl_tabling
    ___packages_sgml_xmlns --> ___packages_sgml_sgmldefs
    ___packages_sgml_xmlns --> ___packages_sgml_util
    ___packages_sgml_xmlns --> ___packages_sgml_dtd
    ___packages_sgml_xmlns --> ___packages_sgml_xmlns_h
    ___packages_sgml_xmlns --> ___packages_sgml_parser_h
    ___packages_sgml_xmlns --> ___packages_sgml_catalog
    ___packages_sgml_xmlns --> ___packages_sgml_parser
    ___packages_sgml_xmlns --> ___packages_sgml_sgml2pl
    ___packages_sgml_error --> term_interface
    ___packages_sgml_error --> default_term
    ___packages_sgml_error --> SWI_Prolog
    ___packages_sgml_error --> pl_global
    ___packages_sgml_error --> pl_wam
    ___packages_sgml_error --> pl_fli
    ___packages_sgml_error --> pl_error
    ___packages_sgml_error --> ___packages_clib_error
    ___packages_sgml_quote --> term_interface
    ___packages_sgml_quote --> default_term
    ___packages_sgml_quote --> pl_incl
    ___packages_sgml_quote --> SWI_Prolog
    ___packages_sgml_quote --> pl_global
    ___packages_sgml_quote --> pl_fli
    ___packages_sgml_quote --> pl_error
    ___packages_sgml_quote --> ___packages_sgml_dtd
    ___packages_sgml_quote --> ___packages_sgml_charmap
    ___packages_sgml_quote --> ___packages_sgml_xml_unicode
    ___packages_sgml_quote --> ___packages_sgml_error
    ___packages_sgml_catalog --> term_interface
    ___packages_sgml_catalog --> default_term
    ___packages_sgml_catalog --> pl_incl
    ___packages_sgml_catalog --> pl_arith
    ___packages_sgml_catalog --> os_pl_text
    ___packages_sgml_catalog --> pl_tabling
    ___packages_sgml_catalog --> ___packages_sgml_sgmldefs
    ___packages_sgml_catalog --> ___packages_sgml_util
    ___packages_sgml_catalog --> ___packages_sgml_dtd
    ___packages_sgml_catalog --> ___packages_sgml_parser
    ___packages_sgml_parser --> default_term
    ___packages_sgml_parser --> os_pl_utf8
    ___packages_sgml_parser --> pl_incl
    ___packages_sgml_parser --> pl_global
    ___packages_sgml_parser --> pl_comp
    ___packages_sgml_parser --> pl_arith
    ___packages_sgml_parser --> os_pl_text
    ___packages_sgml_parser --> pl_tabling
    ___packages_sgml_parser --> pl_trie
    ___packages_sgml_parser --> pl_dde
    ___packages_sgml_parser --> pl_read
    ___packages_sgml_parser --> ___packages_clib_uri
    ___packages_sgml_parser --> ___packages_sgml_sgmldefs
    ___packages_sgml_parser --> ___packages_sgml_util
    ___packages_sgml_parser --> ___packages_sgml_dtd
    ___packages_sgml_parser --> ___packages_sgml_charmap
    ___packages_sgml_parser --> ___packages_sgml_model
    ___packages_sgml_parser --> ___packages_sgml_xmlns_h
    ___packages_sgml_parser --> ___packages_sgml_parser_h
    ___packages_sgml_parser --> ___packages_sgml_xmlns
    ___packages_sgml_parser --> ___packages_sgml_xml_unicode
    ___packages_sgml_parser --> ___packages_sgml_catalog
    ___packages_sgml_parser --> ___packages_sgml_sgml2pl
    ___packages_sgml_xsd --> term_interface
    ___packages_sgml_xsd --> default_term
    ___packages_sgml_xsd --> pl_incl
    ___packages_sgml_xsd --> SWI_Prolog
    ___packages_sgml_xsd --> pl_global
    ___packages_sgml_xsd --> pl_fli
    ___packages_sgml_xsd --> pl_error
    ___packages_sgml_xsd --> pl_arith
    ___packages_sgml_xsd --> os_pl_text
    ___packages_sgml_xsd --> pl_tabling
    ___packages_sgml_xsd --> pl_trie
    ___packages_sgml_xsd --> pl_dde
    ___packages_sgml_xsd --> pl_read
    ___packages_sgml_xsd --> pl_string
    ___packages_sgml_xsd --> ___packages_sgml_sgml2pl
    ___packages_sgml_xsd --> minizip_unzip
    ___packages_sgml_sgml2pl --> term_interface
    ___packages_sgml_sgml2pl --> default_term
    ___packages_sgml_sgml2pl --> os_pl_stream
    ___packages_sgml_sgml2pl --> pl_incl
    ___packages_sgml_sgml2pl --> SWI_Prolog
    ___packages_sgml_sgml2pl --> pl_atom
    ___packages_sgml_sgml2pl --> pl_global
    ___packages_sgml_sgml2pl --> pl_comp
    ___packages_sgml_sgml2pl --> pl_cont
    ___packages_sgml_sgml2pl --> pl_wam
    ___packages_sgml_sgml2pl --> pl_fli
    ___packages_sgml_sgml2pl --> pl_error
    ___packages_sgml_sgml2pl --> pl_arith
    ___packages_sgml_sgml2pl --> os_pl_option
    ___packages_sgml_sgml2pl --> os_pl_text
    ___packages_sgml_sgml2pl --> os_pl_os
    ___packages_sgml_sgml2pl --> os_pl_file
    ___packages_sgml_sgml2pl --> pl_setup
    ___packages_sgml_sgml2pl --> pl_tabling
    ___packages_sgml_sgml2pl --> pl_trie
    ___packages_sgml_sgml2pl --> pl_dde
    ___packages_sgml_sgml2pl --> pl_read
    ___packages_sgml_sgml2pl --> pl_string
    ___packages_sgml_sgml2pl --> ___packages_clib_error
    ___packages_sgml_sgml2pl --> ___packages_clib_unix
    ___packages_sgml_sgml2pl --> ___packages_clib_hash_stream
    ___packages_sgml_sgml2pl --> ___packages_clib_process
    ___packages_sgml_sgml2pl --> ___packages_clib_memfile
    ___packages_sgml_sgml2pl --> ___packages_clib_prolog_stream
    ___packages_sgml_sgml2pl --> ___packages_clib_socket
    ___packages_sgml_sgml2pl --> ___packages_sgml_sgmldefs
    ___packages_sgml_sgml2pl --> ___packages_sgml_util
    ___packages_sgml_sgml2pl --> ___packages_sgml_dtd
    ___packages_sgml_sgml2pl --> ___packages_sgml_model
    ___packages_sgml_sgml2pl --> ___packages_sgml_xmlns_h
    ___packages_sgml_sgml2pl --> ___packages_sgml_parser_h
    ___packages_sgml_sgml2pl --> ___packages_sgml_xmlns
    ___packages_sgml_sgml2pl --> ___packages_sgml_error
    ___packages_sgml_sgml2pl --> ___packages_sgml_quote
    ___packages_sgml_sgml2pl --> ___packages_sgml_catalog
    ___packages_sgml_sgml2pl --> ___packages_sgml_parser
    ___packages_sgml_sgml2pl --> ___packages_sgml_xsd
    ___packages_sgml_sgml2pl --> pl_zip
    ___packages_sgml_sgml2pl --> pl_ext
    pl_load --> term_interface
    pl_load --> default_term
    pl_load --> pl_incl
    pl_load --> SWI_Prolog
    pl_load --> pl_global
    pl_load --> pl_comp
    pl_load --> pl_thread
    pl_load --> pl_wam
    pl_load --> pl_fli
    pl_load --> pl_error
    pl_load --> os_pl_option
    pl_load --> os_pl_text
    pl_load --> os_pl_os
    pl_load --> os_pl_files
    pl_load --> pl_read
    pl_load --> pl_nt
    pl_load --> ___packages_clib_files
    pl_load --> ___packages_clib_cgi
    pl_load --> ___packages_clib_unix
    pl_load --> ___packages_clib_time
    pl_load --> ___packages_clib_uri
    pl_load --> ___packages_clib_md5
    pl_load --> ___packages_clib_sha
    pl_load --> ___packages_clib_crypt
    pl_load --> ___packages_clib_hash_stream
    pl_load --> ___packages_clib_process
    pl_load --> ___packages_clib_uid
    pl_load --> ___packages_clib_readutil
    pl_load --> ___packages_clib_memfile
    pl_load --> ___packages_clib_prolog_stream
    pl_load --> ___packages_clib_rlimit
    pl_load --> ___packages_clib_syslog
    pl_load --> ___packages_clib_mallocinfo
    pl_load --> ___packages_clib_streaminfo
    pl_load --> ___packages_clib_uuid
    pl_load --> ___packages_clib_sched
    pl_load --> ___packages_clib_socket
    pl_load --> ___packages_sgml_sgml2pl
    zlib4pl --> default_term
    minizip_ioapi --> default_term
    minizip_ioapi --> os_pl_stream
    minizip_ioapi --> pl_incl
    minizip_ioapi --> pl_error
    minizip_ioapi --> os_pl_files
    minizip_ioapi --> pl_trie
    minizip_ioapi --> pl_string
    minizip_unzip --> default_term
    minizip_unzip --> pl_incl
    minizip_unzip --> pl_init
    minizip_unzip --> pl_read
    minizip_unzip --> zlib4pl
    minizip_unzip --> minizip_ioapi
    minizip_zip --> default_term
    minizip_zip --> pl_incl
    minizip_zip --> pl_idgset
    minizip_zip --> zlib4pl
    minizip_zip --> minizip_ioapi
    minizip_zip --> minizip_unzip
    pl_zip --> term_interface
    pl_zip --> default_term
    pl_zip --> os_pl_stream
    pl_zip --> pl_incl
    pl_zip --> SWI_Prolog
    pl_zip --> pl_atom
    pl_zip --> pl_global
    pl_zip --> pl_inline
    pl_zip --> pl_comp
    pl_zip --> pl_thread
    pl_zip --> pl_fli
    pl_zip --> pl_error
    pl_zip --> pl_arith
    pl_zip --> os_pl_option
    pl_zip --> os_pl_text
    pl_zip --> os_pl_os
    pl_zip --> os_pl_files
    pl_zip --> os_pl_file
    pl_zip --> pl_tabling
    pl_zip --> pl_trie
    pl_zip --> pl_read
    pl_zip --> pl_string
    pl_zip --> os_pl_tai
    pl_zip --> ___packages_clib_unix
    pl_zip --> ___packages_clib_hash_stream
    pl_zip --> ___packages_clib_process
    pl_zip --> ___packages_clib_memfile
    pl_zip --> ___packages_clib_prolog_stream
    pl_zip --> ___packages_clib_socket
    pl_zip --> ___packages_sgml_sgml2pl
    pl_zip --> zlib4pl
    pl_zip --> minizip_ioapi
    pl_zip --> minizip_unzip
    pl_zip --> minizip_zip
    swipl_ld --> default_term
    swipl_ld --> pl_incl
    swipl_ld --> os_pl_os
    swipl_ld --> os_pl_files
    swipl_ld --> pl_tabling
    swipl_ld --> pl_trie
    swipl_ld --> pl_dde
    swipl_ld --> pl_read
    swipl_ld --> minizip_unzip
    wrap_gcc --> default_term
    wrap_gcc --> pl_incl
    wrap_gcc --> os_pl_file
    mkvmi --> default_term
    mkvmi --> pl_hash
    mkvmi --> os_pl_string
    mkvmi --> pl_incl
    mkvmi --> pl_comp
    mkvmi --> os_pl_files
    mkvmi --> pl_tabling
    mkvmi --> pl_trie
    mkvmi --> pl_dde
    mkvmi --> pl_read
    defatom_main --> default_term
    defatom_main --> defatom
    defatom_main --> pl_incl
    defatom_main --> pl_atom
    defatom_main --> os_pl_files
    defatom_main --> pl_read
    defatom_main --> minizip_unzip
    defatom_main --> mkvmi
    pl_ext --> term_interface
    pl_ext --> default_term
    pl_ext --> pl_hash
    pl_ext --> pl_incl
    pl_ext --> SWI_Prolog
    pl_ext --> pl_global
    pl_ext --> pl_modul
    pl_ext --> pl_prims
    pl_ext --> pl_comp
    pl_ext --> pl_variant
    pl_ext --> pl_copyterm
    pl_ext --> pl_rec
    pl_ext --> pl_flag
    pl_ext --> pl_termhash
    pl_ext --> pl_bisim
    pl_ext --> pl_coverage
    pl_ext --> pl_prof
    pl_ext --> pl_thread
    pl_ext --> pl_gc
    pl_ext --> pl_alloc
    pl_ext --> pl_fli
    pl_ext --> pl_attvar
    pl_ext --> pl_error
    pl_ext --> pl_arith
    pl_ext --> os_pl_prologflag
    pl_ext --> os_pl_text
    pl_ext --> os_pl_files
    pl_ext --> os_pl_glob
    pl_ext --> os_pl_file
    pl_ext --> pl_setup
    pl_ext --> pl_proc
    pl_ext --> pl_srcfile
    pl_ext --> pl_supervisor
    pl_ext --> pl_trace
    pl_ext --> pl_pro
    pl_ext --> pl_debug
    pl_ext --> pl_init
    pl_ext --> pl_event
    pl_ext --> pl_transaction
    pl_ext --> pl_undo
    pl_ext --> pl_mutex
    pl_ext --> pl_bag
    pl_ext --> pl_gvar
    pl_ext --> pl_list
    pl_ext --> pl_dict
    pl_ext --> pl_btree
    pl_ext --> pl_tabling
    pl_ext --> pl_wrap
    pl_ext --> pl_trie
    pl_ext --> pl_op
    pl_ext --> pl_write
    pl_ext --> pl_sys
    pl_ext --> pl_read
    pl_ext --> pl_qlf
    pl_ext --> pl_string
    pl_ext --> os_pl_fmt
    pl_ext --> pl_dwim
    pl_ext --> os_pl_ctype_pred
    pl_ext --> os_pl_tai
    pl_ext --> os_pl_locale
    pl_ext --> pl_term
    pl_ext --> ___packages_clib_files
    pl_ext --> ___packages_clib_cgi
    pl_ext --> ___packages_clib_unix
    pl_ext --> ___packages_clib_time
    pl_ext --> ___packages_clib_uri
    pl_ext --> ___packages_clib_md5
    pl_ext --> ___packages_clib_sha
    pl_ext --> ___packages_clib_crypt
    pl_ext --> ___packages_clib_hash_stream
    pl_ext --> ___packages_clib_process
    pl_ext --> ___packages_clib_uid
    pl_ext --> ___packages_clib_readutil
    pl_ext --> ___packages_clib_memfile
    pl_ext --> ___packages_clib_prolog_stream
    pl_ext --> ___packages_clib_rlimit
    pl_ext --> ___packages_clib_syslog
    pl_ext --> ___packages_clib_mallocinfo
    pl_ext --> ___packages_clib_streaminfo
    pl_ext --> ___packages_clib_uuid
    pl_ext --> ___packages_clib_sched
    pl_ext --> ___packages_clib_socket
    pl_ext --> ___packages_sgml_quote
    pl_ext --> ___packages_sgml_xsd
    pl_ext --> ___packages_sgml_sgml2pl
    pl_ext --> pl_load
    pl_ext --> pl_zip
    gd_template --> default_term
    gd_template --> pl_incl
    gd_template --> ___packages_clib_time_types
    gd_template --> pl_global
    gd_template --> pl_arith
    gd_template --> os_pl_text
    gd_template --> pl_proc
    gd_template --> pl_qlf
    gd_template --> minizip_unzip
    boot_image --> term_interface
    boot_image --> default_term
    boot_image --> pl_incl
    boot_image --> pl_atom
    boot_image --> pl_global
    boot_image --> pl_proc
    boot_image --> pl_srcfile
    precompile_workload --> term_interface
    precompile_workload --> default_term
    precompile_workload --> pl_incl
    precompile_workload --> SWI_Prolog
    precompile_workload --> pl_global
    precompile_workload --> pl_inline
    precompile_workload --> pl_prims
    precompile_workload --> pl_comp
    precompile_workload --> pl_variant
    precompile_workload --> pl_termhash
    precompile_workload --> pl_wam
    precompile_workload --> pl_fli
    precompile_workload --> pl_setup
    precompile_workload --> pl_proc
```
<!-- END GENERATED code graph -->

## R2 status — what the kernel has of the boot's C, generated (R2GEN)

What the boot (boot/init.pl and the files boot/load.pl consults, plus the library files they reach at depth 1) still needs from
swipl-devel's C, counted from the sources: predicates, refusal sites, Prolog flags and VM instructions, each done, refused, missing
or platform, with the step that owns the rest. The upstream side is the committed snapshot `docs/r2_upstream.tsv` (the pin's
`src/*.c`, read with `git show`); the owners are the hand-edited `docs/r2_owners.tsv`. Regenerated by
`tools/port_check.jl --write-inventory`; `port_check` holds the snapshot to the pin's C (where a checkout has the pin) and this block
to its generator, here and in CI. The history of this block in git is the burn-down.

<!-- BEGIN GENERATED R2 status by tools/port_check.jl --write-inventory — do not hand-edit -->
Generated from `docs/r2_upstream.tsv` (swipl-devel `18168e62`: 1042 definitions), `docs/r2_owners.tsv` and the kernel's `src/`.
A row is **done** (registered, defined or marked in the kernel), **refused** (the kernel raises the refusal on purpose), **missing**,
or **platform** (a Windows or macOS definition, or one its owner line refuses as absent in the pin: out of the count). **NO OWNER** counts missing and refused rows no step owns yet.

| category | done | refused | missing | platform | NO OWNER |
|---|---:|---:|---:|---:|---:|
| predicates (C-defined, reached by the boot) | 421 | 0 | 1 | 3 | 1 |
| refusal sites | 0 | 25 | 0 | 0 | 15 |
| Prolog flags | 71 | 0 | 18 | 0 | 18 |
| VM instructions | 233 | 0 | 0 | 0 | 0 |
| **total** | 725 | 25 | 19 | 3 | 34 |

#### The boot and library files

Predicate rows each file's calls reach (a predicate several files call counts in each, so the columns do not add up to the table above).

| file | state | done | missing | platform |
|---|---|---:|---:|---:|
| `boot/init.pl` | loaded | 161 | 0 | 1 |
| `boot/load.pl` | loaded | 5 | 0 | 0 |
| `boot/gc.pl` | loaded | 9 | 0 | 0 |
| `boot/expand.pl` | loaded | 55 | 0 | 0 |
| `boot/dcg.pl` | loaded | 20 | 0 | 0 |
| `boot/license.pl` | loaded | 5 | 0 | 0 |
| `boot/syspred.pl` | loaded | 113 | 0 | 0 |
| `boot/messages.pl` | loaded | 85 | 0 | 1 |
| `boot/toplevel.pl` | loaded | 98 | 1 | 2 |
| `boot/attvar.pl` | loaded | 29 | 0 | 0 |
| `boot/bags.pl` | loaded | 22 | 0 | 0 |
| `boot/apply.pl` | loaded | 4 | 0 | 0 |
| `boot/history.pl` | loaded | 21 | 0 | 0 |
| `boot/dwim.pl` | loaded | 31 | 0 | 0 |
| `boot/autoload.pl` | loaded | 77 | 0 | 0 |
| `boot/iri.pl` | loaded | 3 | 0 | 0 |
| `boot/qlf.pl` | loaded | 10 | 0 | 0 |
| `boot/rc.pl` | loaded | 22 | 0 | 0 |
| `boot/predopts.pl` | loaded | 11 | 0 | 0 |
| `boot/packs.pl` | loaded | 23 | 0 | 0 |
| `boot/dicts.pl` | loaded | 22 | 0 | 0 |
| `boot/engines.pl` | loaded | 10 | 0 | 0 |
| `boot/tabling.pl` | loaded | 139 | 0 | 0 |
| `boot/topvars.pl` | loaded | 37 | 0 | 0 |
| `boot/threads.pl` | loaded | 0 | 0 | 0 |
| `library/debug.pl` | loaded | 25 | 0 | 0 |
| `library/lists.pl` | loaded | 18 | 0 | 0 |
| `library/prolog_stack.pl` | loaded | 39 | 0 | 0 |
| `library/option.pl` | loaded | 20 | 0 | 0 |
| `library/dcg/high_order.pl` | loaded | 8 | 0 | 0 |

#### What is left, by owner

| owner | rows | missing | refused | which (first 8) |
|---|---:|---:|---:|---|
| REFUSED | 4 | 0 | 4 | `refusal PL_register_atom (pl-atom.c:1591)`, `refusal PL_unregister_atom (pl-atom.c:1751)`, `refusal _PL_debug_register_atom (pl-atom.c:1071)`, `refusal _PL_debug_unregister_atom (pl-atom.c:109…` |
| CONT1 | 1 | 0 | 1 | `refusal backtracking into a $(db_c.type) choice …` |
| LB3 | 1 | 0 | 1 | `refusal an L_SMALLINT of an integer outside the …` |
| TAB1 | 1 | 0 | 1 | `refusal the VM instruction $(codeTable(thiscode)…` |
| TB5-TB9 | 1 | 0 | 1 | `refusal what` |
| WR2 | 1 | 0 | 1 | `refusal writing a grounded value SWI has no type…` |
| WRAP1 | 1 | 0 | 1 | `refusal freeCodesDefinition! of a wrapped predic…` |
| NO OWNER | 34 | 19 | 15 | `apple_current_locale_identifier/1`, `flag app_name`, `flag apple`, `flag apple_universal_binary`, `flag associated_file`, `flag bundle`, `flag color_term`, `flag emscripten`, … +26 |

#### Missing and refused per category

```mermaid
xychart-beta
    title "R2: missing (bars) and refused (line) rows"
    x-axis ["predicates", "refusal sites", "flags", "VM instructions"]
    y-axis "rows" 0 --> 50
    bar [1, 0, 18, 0]
    line [0, 25, 0, 0]
```

<!-- END GENERATED R2 status -->

## Subsystems — a grouping of upstream files, not directories

The kernel is built in this order; each subsystem is the set of SWI files it ports. An arrow reads
"depends on".

```mermaid
graph TD
    unify --> terms
    constraints --> unify
    trie --> terms
    trie --> unify
    index --> terms
    db --> terms
    db --> index
    tabling --> unify
    tabling --> trie
    tabling --> db
    vm --> unify
    vm --> constraints
    vm --> index
    vm --> db
    vm --> tabling
```

| subsystem | port class | swipl-devel files | notes |
|---|---|---|---|
| `terms` | design + code | `src/pl-prims.c` (standard order) | the interface is ORIGINAL; compounds are children with the head as child 1 |
| `unify` | code | `src/pl-variant.c`, `src/pl-termhash.c`, unification in `src/pl-prims.c` | variant checking and term hashing ported 2026-10-03 (finite trees: no cycle marking, no attributed variables); unification ported 2026-10-03 as SWI's: a binding store and a trail with marks, the occurs-check modes, rational trees through bindings |
| `constraints` | code | `src/pl-attvar.c` | attributed-variable hooks |
| `trie` | code | `src/pl-trie.c` | answer and variant tables, variables keyed by first occurrence |
| `index` | code | `src/pl-index.c` | ported 2026-10-02, verbatim: keys are read from compiled head code as upstream reads them — and `skipArgs`'s H_VOID_N defect fixed ([SWI-Prolog/swipl-devel#1537](https://github.com/SWI-Prolog/swipl-devel/issues/1537)): an argument right after `_,_` is indexed, as in swipl since upstream's own fix `0728e8c` (no divergence left since the 2026-10-11 sync); see the contract below |
| `db` | code | `src/pl-proc.c` | clauses in source order, generations (logical update view), clause GC — ported 2026-10-02 with retract/1, retractall/1, clause/2, which unify with the kernel's unification since 2026-10-03; since V1 L2 (2026-10-04) each attempt DECOMPILES the head from the clause's code and literal table (`decompile_head`, as upstream) — a clause stores no head term. Not yet: abolish, reload, transactions |
| `tabling` | code (WFS) | `src/pl-tabling.c`, `boot/tabling.pl`; scryer `src/lib/tabling.pl` | SLG: suspension, SCC completion, WFS delays; scryer's is the delimited-control design |
| `vm` | design | `src/pl-comp.c`, `src/pl-wam.c` | SWI is ZIP-based, not the WAM; compiled clauses decompile back to terms. The head side of pl-comp.c is ported — the head instructions as swipl selects them (V1 L1), the clause's literal table and the head decompiler (V1 L2), the variable analysis of head and body (V1, pl-funct.c's control functors with it); body code and the instructions' execution are not |

## Invariants every subsystem keeps

1. **Indexing never changes answers.** Any narrowing yields a superset; enumeration yields exactly
   the true multiset, in source order. A flag that disables narrowing must disable EVERY narrowing.
   SWI's deep (list) indexes keep this by construction, so the port needs no extra step:
   `addClauseBucket` puts a variable clause into EVERY functor's clause list and starts each new
   list with the variable clauses already there, and `addClauseToIndex` refuses a variable clause
   into a list index (the index is dropped instead). An earlier note here, written before
   pl-index.c was read in full, claimed the opposite (corrected 2026-10-02).
2. **A grounded key follows the term type's `gnd_equal`** — SWI's identity in the reference type
   (`1` and `1.0`, `0.0` and `-0.0` unify apart and key apart); a type matching by `==` (Core's)
   keys by `==`. Where agreement cannot be guaranteed, the key is `nothing` — a wildcard, never a
   shared bucket. `gnd_equal` is the only grounded matching in the kernel.
3. **Answers in order, duplicates kept.** Deduplication and tabling modes are caller options.
4. **No module-level mutable state** (`tools/lint_globals.jl`, run by the suite).
5. **No runtime dispatch, no abstract fields, no `Any`** — enforced by the suite with JET, Aqua,
   AllocCheck and the type-discipline gates; every method must be in the dispatch manifest. These
   are checked on the REFERENCE term type: they make the kernel fast on a concrete term type, and
   say nothing about correctness — that is invariant 8.
   **No unchecked memory access beyond an allowlist, and a bounds-checked run** (user, 2026-10-04,
   on Julia 1.13: `Pkg.test` no longer forces `--check-bounds=yes`, so an out-of-range index
   inside `@inbounds` would corrupt memory silently instead of failing a test — and the VM's stacks
   are where it would hurt most):
   * `test/test_type_discipline.jl` (run everywhere) lists every `@inbounds`, `@boundscheck`,
     `@propagate_inbounds`, `unsafe_*` call and `ccall` in `src/` from the PARSED code. They must
     equal an allowlist, each entry with its reason; a new one fails until a measured performance
     step justifies it, and a listed one that is gone fails too. Today there are two, both in
     src/pl-termhash.jl: SHA-1's message schedule (`@inbounds`, every index masked `& 15`) and
     `_sha1_memcpy!`'s `unsafe_copyto!` — which is unchecked in EVERY bounds mode, so it now
     checks its byte range first, tested;
   * CI's `test` jobs run bounds-checked: julia-runtest passes `--check-bounds=yes` (its
     `check_bounds` input, now stated in CI.yml — measured in the logs, its own precompile cache),
     and `test/test_check_bounds.jl` FAILS those jobs if it is not really on
     (`LOGICKERNEL_REQUIRE_CHECK_BOUNDS=1`): `JLOptions().check_bounds`, and an out-of-range read
     inside `@inbounds` throwing.
6. **SWI's execution model inside the kernel; the caller's sink at the boundary** (user, 2026-10-03).
   The VM is ported as is — frames, choice points and the trail included — and bindings follow SWI:
   a binding store and a trail with marks. Answers leave the kernel through upstream's own query API
   (`PL_open_query`/`PL_next_solution`/`PL_cut_query`/`PL_close_query`, pl-wam.c), with a sink (and an
   iterator) as thin conveniences on top; until the VM lands, retract/1, retractall/1 and clause/2
   call a sink per answer and undo its bindings when it returns. Core's execution rules (no choice
   points, no trail) govern Core, not the kernel's internals.
7. **Standalone.** No dependency on any CognitiveSubstratesAI package. One allowlisted ecosystem
   dependency, PrecompileTools (user, 2026-10-03); any other is a deliberate act with a reason.
8. **Correct on ANY implementation of the term interface** (2026-10-03). A term type may be an
   abstract hierarchy — Core's `Atom` is — so the kernel never takes the term type from `typeof(t)`
   (a leaf there) but asks `term_type(t)`, and never compares or hashes terms outside the interface
   (Base `==`/`hash`). `===` on compounds is constant-time and `a === b` implies the terms are
   identical; SHARED subterms are permitted, as SWI's own `copy_term/2` shares ground subterms
   (pl-copyterm.c). Every TERM-GENERIC test runs on the reference `Term{G}` and on the
   deliberately different `AltTerm` (test/core_lang/alt_term.jl), both plain (`AltTerm{false}`) and
   SHARING ground compounds (`AltTerm{true}`, hash-consed); `test/runtests.jl` holds a floor on how
   many files that is, and checks each variant built its own compounds and the sharing one shared. What the second implementation found (its first run: 6516 passed,
   2002 failed, 43 errored on it; the reference unaffected):
   * 18 kernel methods bound the term type from a term argument (`f(t::T) where {T}`) — the
     standard-order chain by a DIAGONAL signature `(t1::T, t2::T)`, which never matches two leaves,
     the rest building agendas, renamed heads and hash nodes with a leaf type. Fixed with
     `term_type`; `compareStandard` and `is_variant_ptr` now refuse two term types explicitly,
     which the diagonal signature used to do implicitly;
   * `atomic_compare` is the implementation's, but SWI's leaf orders it is built from
     (`compareAtoms`, `compareStrings`, `compare_neq_floats`, `compare_mixed_float_rational`)
     were internal. Exported;
   * the kernel's "same term" test (`===`, upstream's cell-address compare) and its identity
     maps (`IdDict`) need `===` on compounds to be CHEAP. `AltTerm`'s first compounds were
     immutable tuple values, so `===` walked them — exponentially on shared subterms — and the
     live unification differential never finished. First stated as "a compound has object
     identity, twins are never `===`" — too strong: it forbade the sharing SWI's terms have, and
     failed on `AltTerm{true}` at `()`. Restated (user): constant-time, `a === b` ⇒ identical,
     sharing permitted — with conformance properties for both halves (a 2^24-path DAG's twins;
     `===` against the standard order over every sample pair, and near misses like `f(1)`/`f(1.0)`);
   * in the tests: ported `==/2` checks written as Base `==` on terms — 13 sites in test_jit.jl and
     test_db.jl; `bigint` exposed the first (a boxed `BigInt` is not `===`), and making `AltTerm`'s
     `==` THROW found the rest; they use `lk_eq` now — containers whose element type was inferred
     from a leaf, and an allocation property in a term-generic file (now the reference's only);
   * and in itself: with ONE compound leaf, a mutation reverting `do_compare` to `typeof` SURVIVED
     (its agenda holds only compounds). `AltExpr{N}` puts the arity in the type, and the standard-
     order samples nest two arities, so the conformance suite catches it;
   * SHARING, proven before pl-copyterm.c arrives: `AltTerm{true}` interns ground compounds, and all
     19 term-generic files pass on it (31375 assertions), so nothing reached by the suite assumes a
     different occurrence is a different object. The runner prints how much was shared;
   * a timing guard written `@elapsed(a === b)` measured NOTHING — the compiler deletes an unused
     `===` — and passed with structural compounds (mutation-proved). Now `_timed` keeps the result
     (`Base.donotdelete`), at depths measured to fail in under a second;
   * the two-term-type check runs once, at the public entries (`compareStandard`,
     `is_variant_ptr`); the variant walk calls the unchecked chain (`compare_std`).

## The VM — five design decisions (DECIDED 2026-10-03 — audited by the user)

Invariant 6 decided the model: SWI's frames, choice points and trail inside the kernel, upstream's
query API at the boundary. These five decisions say HOW (COMPILER_PLAN 3h). The user audited them
against `pl-vmi.c`, `pl-wam.c`, `pl-inline.h` and `pl-comp.c` at `bae881a2` and approved them, with
the answers and conditions in § "Decided answers and conditions" at the end of this section — those
take precedence over the text above them where they differ. The inventory, the measurement and the step plan (V1–V9) are in
[`port_inventory.md`](port_inventory.md) § "The VM". Each decision cites upstream at `bae881a2`:
`wam:` = `src/pl-wam.c`, `vmi:` = `src/pl-vmi.c`, `c:` = `src/pl-comp.c`, `incl:` = `src/pl-incl.h`.

### Decision 1 — the boundary is upstream's query API, nested queries included

* **Ported as is, under upstream's names:** `PL_open_query`, `PL_next_solution`, `PL_cut_query`,
  `PL_close_query`, `PL_exception` (wam:2945-3321).
* **Query setup, as upstream:**
  * a `queryFrame` with a dummy `top_frame`;
  * the real frame, whose return address is the one-instruction clause `I_EXITQUERY` built at start-up
    (`initVM`, wam:3950);
  * an embedded `CHP_TOP` choice point holding the query's `Mark`.
* **Flags kept:** `PL_Q_NORMAL`, `PL_Q_NODEBUG`, `PL_Q_CATCH_EXCEPTION`, `PL_Q_PASS_EXCEPTION`,
  `PL_Q_EXT_STATUS`. **Not ported:** the yield, halt and thread-exit flags.
* **Return protocol, upstream's integers:** `TRUE`, `FALSE`, `PL_S_LAST` (a deterministic last answer
  under `EXT_STATUS`), `PL_S_EXCEPTION`, `PL_S_NOT_INNER`.
* **`qid_t`:** the position of the query frame on the local stack, checked by a magic field as upstream
  checks it. Upstream mallocs a `{engine, offset}`; this kernel has one engine.
* **Answers:** an answer is read from the bindings while it is current. Two rules carry over:
  * calling `PL_next_solution` again after a deterministic last answer undoes it (wam:3813-3819);
  * `PL_cut_query` keeps the bindings and `PL_close_query` undoes them — unless the query ended in an
    exception it passes on (`qf->exception && PL_Q_PASS_EXCEPTION`, wam:3222). That is the only
    difference between the two.
* **Putting a Julia value into a term reference — SWI's semantics (user, 2026-10-14; L1b):
  variable identity = handle; separate puts create new variables.**
  * `putSlotValue!(ld, slot, v[, vm])` (`# ORIGINAL`, src/pl-inline.jl) is the boundary. It copies `v`
    as `copyRecordToGlobal` copies a record (pl-rec.c). Bindings are followed, and every unbound
    variable becomes a fresh variable of the engine, a caller's variable or one of the engine's
    own alike. There is one fresh variable per variable per `PutVarMap`. Since L1f f3b-1 the value is
    laid out on the cells directly (`_put_compound!`: the new variables' cells first, in depth-first
    order of first occurrence — the order of the term walk it replaced, and of swipl's reader — then
    the compounds depth-first; a compound met again by identity — a cycle through a binding, a shared
    subterm — laid once), with no term walk and no export; every compound is copied, and the put
    returns nothing: the value is read through the slot.
  * Puts that pass the same `vm` share their variables, as the arguments of ONE record do. A
    goal's arguments, put slot by slot before `PL_open_query`, take one map. Without `vm` a put
    has a map of its own, so two separate puts of one caller variable make TWO variables.
  * A map is valid while its cells live. It does not carry across backtracking below the puts.
  * Sharing with a variable already in the engine goes through its handle, as in SWI's C
    interface: `PL_put_term(t2, t1)` is `setSlotValue!`, the ENGINE's write, which keeps variable
    identity.
  * An answer is read through the term references, off the cells: `export_cells` of the argument
    references, ONE export per answer so a variable shared between arguments stays shared (L1f f3-2;
    `slotValue`/`resolve_term` went in f3). It is never read through the caller's variables, which the
    engine no longer binds.
  * The put never asks whether a variable is a live cell, so it adds no stamp site (the L1 ratchet,
    tools/port_check.jl `STAMP_SITES_MAX`).
  * **DELETED with the stamp in f3 (2026-10-23, audit D-0088):** f3b-1's TRANSITIONAL pair,
    `ld.import_origin` (an imported cell's key → the caller's keyed variable, so an answer left the engine
    with the variable the caller passed) and `ld.ball_word` (the word of the ball a query copied, so
    `slotValue` read the exception ball whole). An answer's variables are now the export's — in SWI there
    is no caller variable to hand back — and the ball is read off the cells like any other term
    (`export_cells`; a cyclic ball is checked with `is_acyclic_cells` and compared on the cells).
  * **Equivalent today, re-check trigger (audit D-0090, battery mutant FB7):** the ball's restore in
    `dbg_discardChoicesAfter` (`ld.slots[ld.exception_bin + 1] = w`, src/pl-wam.jl) is the identity,
    because every writer of the bin stores a direct word (src/pl-alloc.jl `outOfStack!`, src/pl-fli.jl
    `PL_raise_exception`, src/pl-attvar.jl `restore_exception`). TRIGGER: attributed variables entering the
    port — then a bin may hold a reference and the restore does work, and FB7 must be killed by a test.
  * The test helpers that read answers through the caller's goal were adapted in the same commit,
    each with a comment citing this decision. No check was weakened: the answer text and the
    sharing between arguments are compared as before.
* **Nested queries, upstream's rules:**
  * queries form a stack (`LD->query`, `qf->parent`);
  * only the innermost query may be advanced, cut or closed — anything else returns `PL_S_NOT_INNER`
    (wam:3173, 3207, 3810);
  * a query opens only inside an open foreign frame (asserted, wam:2967-2968), which the CALLER provides —
    a built-in runs inside its own (`vmi_fopen`), and `callCleanupHandler` opens one (wam:884, 942). A
    built-in that calls back into Prolog does what `call1`/`call_term` do (wam:778-849): open a query with
    `PL_Q_PASS_EXCEPTION` or `PL_Q_CATCH_EXCEPTION`, take one solution, cut it.
* **Exceptions crossing Julia (DIVERGES — the only one in this decision):** upstream's `PL_throw` longjmps
  to a `setjmp` in `PL_next_solution` (wam:3711-3740).
  * Here, built-ins raise the way most upstream built-ins already do: `PL_raise_exception` plus a `FALSE`
    return.
  * `PL_next_solution` holds the one `try`/`catch` — the `setjmp`'s place. It turns the kernel's own
    `PL_throw` exception type into the `b_throw` path.
  * Any other Julia exception (a bug, an interrupt) restores the query to closed and is rethrown, never
    swallowed.
  * The ball must survive `Undo`. Upstream freezes the global stack under it (`freezeGlobal`,
    pl-fli.c:4761; `frozen_bar`, wam:1632). Here too the ball lives on the cells, kept below
    `frozen_bar` (L1e e5) and read off them (`export_cells`) since L1f f3.
* **`# ORIGINAL` conveniences on top, nothing more:**
  * a sink — `f(ld)` is called for each answer while its bindings are live; returning `false` cuts the
    query;
  * a do-block iterator that yields answers read off the cells (`export_cells`, one export per answer) and closes the query however the
    block exits. A plain Julia iterator cannot know when it is abandoned.
* **The existing sink-based `retract/1`, `retractall/1` and `clause/2`** stay as they are until V9. There
  they become what they are upstream: non-deterministic foreign predicates (since NF2 retract/1 and
  clause/2 are; retractall/1 stays deterministic, audit D-0136 Q6; the sinks stay until their callers are
  re-pointed, D-0136 Q3).

### Decision 2 — the data model: immutable terms, a binding store, and mutable frame slots

SWI builds terms cell by cell on a mutable global stack. A variable is a cell, and a binding is a write
to that cell (trailed when the cell is older than the newest choice point). The kernel has:

* **immutable terms** (the interface; `mk_expr` takes a finished children vector);
* **variables as keys**, bound in `LD.bindings` and recorded on the trail — every binding trailed, as
  today;
* **mutable frame slots:** the local stack's cells, each holding a term.

Writing a slot is not a binding, and upstream does not trail it either (vmi:741-747, 1620-1641).

| instruction family | upstream (cells) | kernel |
|---|---|---|
| frame slots (arguments = slots `0..arity-1`, then clause variables) | words after the frame header, `argFrameP`/`varFrameP` (incl:1237-1247) | positions on the local stack: `slots::Vector{T}`, each a term (an unbound variable is a `VAR` term) |
| head, READ mode (`H_ATOM`, `H_SMALLINT`, `H_NIL`, `H_FUNCTOR`, `H_LIST`, …) | `deRef(ARGP)`, compare the cell; descend with `ARGP = argTermP` | `deRef` through the store; compare by IDENTITY (`sym_key`, `gnd_equal`, head + arity); descend with a cursor `(term, child index)` |
| head, WRITE mode (the caller's argument is unbound) | allocate `f(_,…,_)` on the global stack, bind the argument to it (trailed), then later `H_*` fill the cells in place, untrailed (vmi:782-812). `H_VAR` in write mode COPIES only under `occurs_check=false`; otherwise it unifies the slot with the cell, against the argument ALREADY bound to the partial term (vmi:680-736) | **under `occurs_check=false`, a builder:** later `H_*`/`B_*` write children into a scratch frame, and the closing `H_POP` (or the end of an `R`-chain) builds `mk_expr` and binds the argument (trailed). That is observably the same as binding first: `p(X, f(X))` called as `p(A, A)` gives `A = f(A)` both ways. **Under `true`/`error` it is NOT** — swipl fails `p(A,A)` (`true`), and for `p3(X,Y,f(Y,X))` called as `p3(A,A,A)` raises `occurs_check(_A,f(_A,_B))` (`error`), which a late bind would report as `occurs_check(A,f(A,A))`. So at write-mode entry the builder reads `LD.prolog_flag_occurs_check` as vmi:680 does: under `true`/`error` it takes upstream's order for that compound — `mk_expr` with fresh-variable children, bind the argument (trailed), then `pl_unify!` each `H_VAR` child. The builder state is reset on `CLAUSE_FAILED`, as `unify_backtrack` resets `aTop` (vmi:6639-6641); trailing voids the compiler omits (`f(a,g(_))` ends in `h_rfunctor(g/1) h_pop`) become fresh variables. **For your audit.** |
| body arguments (`B_ATOM`, `B_SMALLINT`, `B_NIL`, `B_VAR*`, `B_ARGVAR`, `B_FUNCTOR`, `B_LIST`, `B_POP`, …) | `*ARGP++ = cell`, straight into the next frame's argument cells above `lTop` (vmi:1796), or into a compound being built | slot writes above `lTop`; compounds through the same builder |
| first occurrences (`H_FIRSTVAR`, `B_FIRSTVAR`, `B_ARGFIRSTVAR`, `B_VOID`) | `H_FIRSTVAR` in READ mode stores the caller's child in the slot (vmi:755); otherwise a fresh global cell, or `setVar` of a cell, with the slot pointing at it | read mode: the caller's child, stored in the slot; otherwise a fresh variable key (`fresh_var_keys!`) stored in the slot (and in the child being built) |
| variable reads (`B_VAR`, `B_ARGVAR`, `H_VAR` in write mode) | `linkValI`, `globaliseVar`, and **binding direction chosen by address** (`k > ARGP`, `ARGP < k`; vmi:683, 1050) | `deRef(slot)` copied. **The address rule that keeps a variable's identity stays** (ARGVAR, audit D-0260): an unbound cell ABOVE the argument cell is bound to a reference to it (`_cell_link_lower!`, `ARGP < k` / `k > ARGP`), so the lower cell is the variable, as standard order sees it (pl-prims.c compareStandard); only the trail-space check goes |
| `H_VAR` in read mode, `B_UNIFY_*` | `do_unify`/`unify_ptrs` (pl-prims.c) | `pl_unify!` — already ported |
| constants (`H_ATOM`, `B_ATOM`, …) | the operand IS the atom or the small integer | the operand indexes a per-clause **literal table** (`Vector{T}`): `B_ATOM` PUTs the term and `H_ATOM` compares by identity. `argKey` derives the index key from the literal (`sym_hash`/`gnd_key`, as today), so the indexes do not change. This replaces today's hash operand, which cannot be decompiled and is not identity — for `H_FUNCTOR`/`B_FUNCTOR` too (`B_FUNCTOR` must construct the head symbol). Only symbols and small integers become `B_ATOM`/`B_SMALLINT` literals: floats, big integers and strings keep `B_FLOAT`/`B_MPZ`/`B_STRING`, which are not `VIF_LCO`, so `lco()` (c:3744) refuses them as upstream does (needs Q1) |
| LCO (`L_VAR`, `L_*`, `copyFrameArguments`) | raw copies between a frame's own cells (vmi:2487; wam:2473) | slot copies — safe for the same reason as upstream: nothing refers INTO a slot |
| choice point `Mark` | `{trailtop, globaltop, saved_bar}`; `Undo` resets the trail and `gTop` (wam:1601-1641) | `{trailtop}`; `Undo!` deletes the trailed keys from the store. Julia's GC reclaims what `gTop` would |
| trail elision (`LD->mark_bar`) | a GLOBAL cell newer than the newest choice point is not trailed; a local-stack cell always is (pl-inline.h:536-543) | **not ported — every binding is trailed** (the existing `Trail!` DIVERGES). A key has no age that `Undo` could truncate, so an untrailed binding would leave a stale store entry after backtracking: a leak, not a wrong answer |
| `term_t` (decision 5) | a word offset into the local stack (incl:2311) | a slot position |

**Where a flat term store would change this:**
* write mode would fill cells in place, so no builder;
* a `Mark` would regain `globaltop`, and `Undo` would truncate the store — which brings back `mark_bar`
  trail elision;
* constants would be cells;
* building a compound would be a bump allocation instead of a `Vector` per `mk_expr`.

The instruction semantics, frames, choice points and query API above are independent of that choice.

**The defensive initialisation of 2026-10-12 is GONE (the 2026-10-13 mini-sync).** For one day a
clause carried a list of variable offsets, `init_vars`, whose cells were set to fresh variables at
every point that hands a frame to a clause — the kernel's own guard against an upstream compiler
defect: a variable whose FIRST occurrence was a test (`==`, `\==`, and under `optimise` `var/1`,
`nonvar/1`) inside `\+` in a branch of `;` was initialised without being marked, so the code after
the disjunction read whatever the local stack held. Upstream fixed it in `7dba157e` and `27c742f0`;
both are ported (src/pl-comp.jl `compileBodyEQ`, `compileBodyNEQ`, `alwaysFirstVar`) and the guard,
its field, its five call sites, its coverage check and the differentials' skip list are removed.
Gate: test/core_lang/test_firstvar_swipl.jl, against the oracle under default flags and `optimise`.

### Decision 3 — frames and choice points: vector-backed stacks, integer positions

* **One position space, as upstream's one local stack.**
  * `lTop::Int`.
  * A frame and a choice point each record their `base` position.
  * `FR`, `BFR` and `parent` are integer indices into `LD.frames` / `LD.choices` (vectors of concrete
    immutable records: `localFrame{T}` with `programPointer` as clause + index, `parent`, `clause`,
    `predicate`, `generation`, `level`, `flags`; `choice` with `type`, `parent`, `mark`, `frame` and the
    `ClauseChoice` or the jump target).
* **Every age test upstream makes by address compares `base` positions** (`BFR <= FR`, `fr <= ch`,
  `FR > catcher`; wam:2103, 2687; vmi:2070, 2209, 2470, 2658, 5216). Frames are reused by LCO and popped
  by an exit, so this is a stack HEIGHT, not a timestamp — the same as upstream.
* **Upstream's stack moves, carried over:**
  * a deterministic exit sets `lTop` to the frame's base and drops the records above it (vmi:2209-2216, 2327-2334);
  * LCO reuses the frame record in place (vmi:2067-2108);
  * the move of a `CHP_CLAUSE` choice point to just above the next clause's variables (vmi:6677-6685,
    `copyWordsScalarUp`/`copyWordsScalarDown`, "not memmove()")
    becomes an update of its `base`.
* **Registers and state, as upstream splits them.** `FR`, `NFR`, `ARGP`, `DEF`, `PC` are run-loop
  locals (wam:3500-3542). `BFR` is NOT a register: it is `LD->choicepoints` (wam:76). `CL` is
  `FR->clause` (wam:3511). `environment_frame` is written on every call and exit (vmi:1897, 2296),
  because built-ins and nested queries read it (wam:3016, 3043-3045). The kernel keeps `BFR`,
  `environment_frame` and `lTop` in `LD` — or syncs them before every foreign call.
* **FliFrames and query frames are records in the same position space.** FliFrames (`fli_context`,
  `{size, mark, parent}`) are compared with frames by address (wam:2967, 3031, 3310; pl-fli.c:537-568;
  vmi:4505, 4583, 5228), and a query's `choice` sits below its `top_frame` and `frame`
  (pl-incl.h:2009-2014). **Every** assignment that lowers `lTop` drops the records above it, not only a
  deterministic exit: `I_CUT` (vmi:2674), shallow and deep backtracking (vmi:6664, 6698, 6796),
  `restore_after_query` (wam:3149).
* **Allocation:**
  * the stacks are pre-sized at `PL_local_data` creation;
  * `growLocalSpace` (upstream's name) is the ONLY allocating path;
  * the AllocCheck gate checks the call, exit and supervisor paths and admits allocation sites only
    inside it;
  * a warmed run at capacity must allocate nothing on those paths, apart from the compounds the program
    builds;
  * upstream raises `resource_error` at the stack limit (vmi:1911-1915). That needs V5's exception path;
    until then, a limit on `growLocalSpace` raises a Julia error rather than letting runaway recursion
    exhaust memory.

### Decision 4 — determinism detection, ported with the run loop

Upstream's own mechanisms, as is:

* **No choice point when there is no alternative:**
  * `S_TRUSTME` for a single clause, and `S_LIST` for a `[]`/`[_|_]` pair, which dispatches without the
    index;
  * `S_STATIC` creates `CHP_CLAUSE` only when `firstClause` leaves a candidate (vmi:3445-3464);
  * shallow backtracking pops the choice point BEFORE the last alternative runs (vmi:6698-6703).
* **Deterministic exit:** `I_EXIT` with `BFR <= FR` pops the frame (`lTop = FR`, vmi:2209-2216, 2327-2334).
* **Last-call frame reuse:**
  * `I_DEPART`'s LCO (`BFR <= FR`, the `last_call` flag and a defined target, vmi:2070-2073;
    `copyFrameArguments`);
  * the compiler's in-place block `L_NOLCO …; I_TCALL | I_LCALL` (vmi:2452-2640; c:3715-3812).
* **`I_CUT`:** a no-op when `BFR <= FR`, otherwise `discardChoicesAfter` (vmi:2655-2681).

Measured above: for the bench's calls (first argument always a bound list), `nreverse` runs on
`S_TRUSTME` and `S_LIST` alone, so it creates no clause choice point. `S_LIST` falls into `S_STATIC` on an
unbound argument (vmi:3685-3688): `concatenate(A,B,[1])` is non-deterministic, as in swipl.

**The gate:**
* (a) `concatenate/3` on lists of 10³, 10⁴ and 10⁵ elements reaches the same local-stack high-water mark;
* (b) a failure-driven loop of `nreverse` returns the trail, the binding store and both stacks to their
  baseline on every iteration;
* (c) determinism per answer (`PL_S_LAST`) equals swipl's on every differential query.

### Decision 5 — the built-in interface: upstream's foreign-predicate protocol, Julia functions

* **Calling convention:** a built-in is a Julia function with upstream's signature —
  `pl_<fname><arity>_va(ld, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t)::foreign_t`, where `fname` is
  upstream's C name (`unify`, `variant`, …; `PRED_SHARE` gives `pl_<fname>va_va`, as for `clause/2`) —
  with a `# PORT:` marker. `A1`…`An` are `PL__t0 + i`, and **`term_t` is a slot position, so a
  built-in's handles ARE its frame's argument slots** (vmi:4399, 4430).
* **The FLI it needs is ported from pl-fli.c under upstream's names** and works on `(ld, term_t)`:
  `PL_new_term_ref(s)`, `PL_get_*`, `PL_put_*`, `PL_unify_*`. Upstream's built-in bodies (`is/2` at
  pl-arith.c:4772: `valueExpression(A2)`, then `PL_unify_number(A1)`) then port nearly line for line.
* **Registration as upstream:** `PRED_DEF` tables (`PL_predicates_from_<file>`), `registerBuiltins` at
  `PL_global_data` creation (pl-ext.c:302-565), and `createForeignSupervisor` giving
  `I_FCALLDETVA <f>` for a `PRED_DEF` built-in (pl-supervisor.c:143-182). The FRG table
  (pl-ext.c:96-190) is not VARARGS and gets `I_FCALLDET<N>, I_FEXITDET`.
* **Dispatch (DIVERGES — the reason is invariant 5):** upstream stores a C function pointer in the
  operand.
  * A Julia function stored in a container is called by DYNAMIC dispatch, which the zero-dispatch gate
    rejects.
  * So the system tables are compiled into ONE generated dispatcher: an `if`/`elseif` over the table index
    whose every branch is a static call.
  * The operand is the table index.
  * User registration (`PL_register_foreign`) is deferred until a consumer needs it, and will need its
    own typed design.
* **Return protocol, upstream's `I_FEXITDET`:** `TRUE` exits, `FALSE` fails — or throws if an exception
  is pending — and any other value is a domain error (vmi:4502-4522).
* **Non-deterministic built-ins** (NF1, 2026-10-24; design: the channel's evidence/nf/design.md, audit
  D-0136) run upstream's supervisor `I_FOPENNDET, I_FCALLNDETVA f, I_FEXITNDET, I_FREDO` (pl-supervisor.jl)
  with upstream's instruction bodies (pl-wam.jl, "non-deterministic foreign calls"):
  * `foreign_redo` makes a `CHP_JUMP` choice point whose `value_pc` is the `I_FREDO` word and a foreign
    frame directly above it; `I_FEXITNDET` pops both on `TRUE`/`FALSE`, and on a retry context keeps the
    choice point and drops the foreign frame (`lTop = BFR+1`); `I_FREDO` decodes the context and calls
    again (`PC -= 4`). The PC arithmetic is upstream's: the code registers index the supervisor.
  * **Both backtrack sites load `DEF.codes` for a foreign frame's `CHP_JUMP`** — upstream's PC is an
    address and needs no reload; here a `CHP_JUMP` normally reloads its frame's clause. A query opened on
    a non-deterministic built-in retries through `shallow_backtrack` with the foreign frame as `FR`.
  * **The redo context is the frame's own field `fctx`**, holding upstream's `FR->clause` word with
    upstream's tags (`REDO_PTR` 0, `YIELD_PTR` 1, `REDO_INT` 2; pl-builtin.h): `PL_retry(n)` and
    `PL_retry_address(i)` return upstream's values, and `discardFrame` calls `discardForeignFrame`
    (`FRG_CUTTED`) for a frame whose `fctx` is set — at a cut, an exception unwind and a query's close.
  * **`REDO_PTR` is an index into a typed pool** (`foreign_state_pool`, one per built-in that keeps a
    state, in the local data: `between_states`; since NF2 `retract_contexts` and `clause_contexts`), where
    upstream's is a `malloc`'d address: a redo reads its state with no dynamic dispatch and allocates
    nothing. `live_states(ld)` (unexported, tests only) counts the live states of every pool: a missing
    `FRG_CUTTED` is a count that does not return to 0. A first call's C-stack buffer (retract/1's
    `ctxbuf`, clause/2's `chp_buf`) is a scratch record of the local data (`retract_ctxbuf`,
    `chp_scratch`): it is copied into the pool only when a second answer is possible, as upstream copies
    it to the heap.
  * `FNDET_CONTEXT` is the query record's (one per query); a `FRG_CUTTED` call uses the current query's,
    as it runs no Prolog. NOT PORTED: `YIELD_PTR` (decision 1). (The signals of `I_FREDO` since G1-C, the debugger's
    `CHP_DEBUG` since S13TRC1.) The `a1, a2, …` convention's `I_FCALLNDET0..10` are declared and built into a supervisor
    but refused by name in the run loop until NF4.
  * First user: `between/3` (pl-arith.c). Since NF2 `retract/1` (pl-proc.c) and `clause/2` (pl-comp.c,
    `PRED_SHARE`): the search generation is the foreign frame's (`setGenerationFrameVal`), the predicate
    access reference stays pushed between answers and is popped at the last answer or by `FRG_CUTTED`.
    Since D1 clause/3, `'$clause'/4` and `'$rule'/3` are the same `clause_ndet` (section D1 below: the by-reference first-call
    branch, the `ref` unified per answer, `bindings`). The sinks `pl_retract!` and
    `pl_clause!` stay until their Julia callers are re-pointed (audit D-0136 Q3).
  * Since NF3 `current_op/3` and `'$local_op'/3` (pl-op.c, `PRED_IMPL` with `PL_FA_NONDETERMINISTIC`): one
    enumeration, `current_op_ndet`, with `inherit` true or false; its state (`op_enum`: the matching
    operators `scanVisibleOperators!` collected, the next to try) is a record of the pool `op_enums`, taken
    at the first call, kept between answers, freed at the last answer, on failure and at `FRG_CUTTED`.
    `get_op_module` strips `Module:` off the name (`stripModuleName_cells`) and picks the module as upstream
    does; a module that does not exist is `user` (the kernel's table holds `system` and `user`). The
    ANSWER ORDER is the Dict's, not upstream's hash table's: the answers are upstream's as a set (the rows
    `msort`, and no row compares a multi-answer order). Upstream's priority filter drops a `user`
    redefinition before `system`'s operator is hidden by it, so `op(250, yfx, rem)` leaves
    `current_op(400, T, rem)` answering `yfx`: ported as it is (row s04, from swipl).
  * Since NF4 the `a1, a2, …` convention (pl-ext.c's FRG table, `NDET`): the supervisor `I_FOPENNDET,
    I_FCALLNDET<arity> f, I_FEXITNDET, I_FREDO` runs; the eleven instructions share one label calling
    `_fcall_ndet` (src/pl-ext.jl), a third generated tree over `foreigns` whose leaves pass the arity's term
    references and the context last (FCALL_NDETN); each tree's leaf for an entry of the other kind is a named
    error. discardForeignFrame's `CALL_FCUTTED` passes every argument as 0 (`h0 == 0`). First user:
    `repeat/0` (pl-prims.c), an integer retry context (`REDO_INT`, `ForeignRedoInt(2)`) — the first user of
    I_FREDO's arithmetic decode and of discardForeignFrame's unsigned one (`(uintptr_t)(wcl >>
    FRG_REDO_BITS)` on a `word`: NF1 had made the latter arithmetic, corrected here). `sub_atom/5` follows as
    NF4b, after T1 brings pl-text.c's functions.
    Since T1 `atom_concat/3` (pl-prims.c `concat`, PRED_IMPL = VARARGS, served by `I_FCALLNDETVA`), a `REDO_INT` user
    after `repeat/0`: the context is the position of the next split (`PL_retry(at_n+1)`), `FRG_CUTTED` is answered before
    anything is read, there is no state pool.
* **First users:**
  * the ALREADY-PORTED predicates, registered as upstream registers them (V5): pl-prims.c's table
    (pl-prims.c:6570-6623) and `=@=` (pl-variant.c:544);
  * then pl-arith.c (V6);
  * then `clause/2` and `retract/1`, which upstream implements as non-deterministic foreign predicates
    (V9).

### The questions put to the user (answered below)

The read surfaced three things the settled term interface cannot express. Each changes what the
compiler can emit.

1. **Q1 — reserved symbols and numbers.**
   * **What upstream needs:**
     * the compiler dispatches on reserved symbols — `,` `;` `->` `*->` `\+` `!` `true` `fail` `call` `is`
       `=` `==`, `[]` and `'[|]'` (c:2465-2652, 3474-3560);
     * the choice of instructions depends on them: `H_NIL`/`B_NIL`, `H_LIST`/`H_LIST_FF`/`B_LIST`,
       `H_SMALLINT`/`B_SMALLINT`, `S_LIST`, `A_ADD_FC`;
     * built-ins need number values and constructors (`is/2` builds its result; type tests like
       `I_INTEGER`; errors build `error(type_error(…), …)`).
   * **What the interface has:** no symbol constructor, no grounded constructor and no number access —
     only `mk_var` and `mk_expr`.
   * **Proposal:** a small Prolog layer in the interface, `# ORIGINAL`:
     * `mk_sym(T, name)` and `mk_gnd(T, v)`;
     * one numeric accessor for integers and floats;
     * the reserved symbols built once per `PL_global_data`.

     Without it, the compiler emits `B_ATOM`/`B_FUNCTOR` for `[]` and lists. That changes no answer and
     no LCO decision (both are LCO-able, or both are not). But it loses `H_LIST_FF` and `S_LIST` — so
     `nreverse` would run on `S_STATIC` with indexing — and poly_10 cannot get `A_ADD_FC`. And `is/2`,
     type tests and error terms cannot be written at all.
2. **Q2 — compounds whose head is not a symbol** (MeTTa's variable and compound heads; SWI has none).
   * **Today:** they compile as `H_FUNCTOR 0` with every child as an argument (`src/pl-comp.jl:382`). That
     is enough for the index, but **unsound to execute** (no arity check) and cannot be decompiled.
   * **Proposal:** a reserved functor `$expr/n`, where `n = nchildren`, whose arguments are all the
     children, the head included — `# DIVERGES`, since SWI has no such terms.
3. **Q3 — the builder in write mode** (decision 2). The proposal is BOTH, chosen by the `occurs_check`
   flag, as upstream itself branches on it (vmi:680): the builder under `false` (the default, and the hot
   path), and upstream's order under `true`/`error` — `mk_expr` with fresh-variable children first, bind
   the argument, then unify each `H_VAR` child — because only that order gives swipl's failures and error
   terms there (verified by probe, decision 2). The alternative is upstream's order always: one store
   entry and one trail entry per cell, and longer `deRef` chains, on every write-mode compound.

### Decided answers and conditions (user, 2026-10-03)

**Q1 — a small Prolog layer in the interface: APPROVED**, on two conditions:
* **SWI-7's `[]`, exactly.** `[]` is a reserved constant distinct from the atom `'[]'` (`[] == '[]'` is
  false), and lists are `'[|]'/2`. Pinned with SWI's own tests for `[]` and `'[|]'`, not with
  assumptions.
* **The numeric accessor preserves the KIND** — small integer, big integer, float (and rational if
  ported) — because SWI's instruction choice (`H_SMALLINT` / `H_MPZ` / `H_FLOAT`) and the standard order
  depend on it. **REFINED (user, 2026-10-03):** the kinds are SWI's SEMANTIC ones — integer (any size),
  rational, float; "small vs big integer" is storage and instruction selection, decided by upstream's own
  `is_portable_smallint` (pl-comp.c), a separate helper. *(Corrected in V1's L1, 2026-10-04, by
  upstream's source and a probe: a HEAD integer is chosen by tagged STORAGE in `compileArgument` —
  `H_SMALLINT` up to ±2^56 (±2^55 since TAG1's 8-bit cell mask), `H_MPZ` beyond, identically under `portable_vmi` true and false;
  `is_portable_smallint` serves body arithmetic, `A_ADD_FC`, alone. There is no `H_INTEGER` or
  `H_INT64` in 10.1.16.)* And the accessor is a kind query plus one
  TYPED getter per representation (`Int64`, `BigInt`, `Rational{BigInt}`, `Float64`), so a caller
  branches once and stays type-stable.

**Q1 — BUILT (2026-10-03), on all three term implementations.** The decisions taken while building it
(user):
* **A reserved symbol is a `SYM` with a flag** (`is_reserved_symbol`), not a kind of its own: upstream
  gives `[]` the atom tag and makes the blob type a property of the atom, and every `kind === SYM` site
  (indexing, functor heads, unification) stays right for `[]`. Proven by `AltTerm`, whose reserved
  symbols are a LEAF TYPE of their own.
* **The surface**: `mk_sym`, `mk_gnd`, `mk_reserved_symbol` / `is_reserved_symbol` (pl-ressymbol.c),
  `mk_nil` / `is_nil` (the foreign interface's `PL_put_nil` / `PL_get_nil`), `NumKind` with
  `number_kind`, `integer_is_int64`, `int64_value`, `bigint_value`, `rational_value`, `float_value`
  (and, since V1 L1, `NUM_STRING`/`NUM_OTHER` with `string_value` — below).
* **The reserved set** is upstream's: `[]`, and four atoms the same init retypes (`dict`, `trienode`,
  `no_value`, `term_t_free`) — those four NOT PORTED, with their subsystems (src/pl-ressymbol.jl).
* **What swipl 10.1.16 says, probed, and where each fact is pinned** (`[]` against the text atom `'[]'`):

  | fact | pinned by |
  |---|---|
  | `[] == '[]'` and `[] = '[]'` fail | conformance (distinct `sym_key`); the `=/2` differential (each the other's near twin) |
  | `[]` sorts before every text atom, `''` included, after strings; `'[\|]'` is a text atom | conformance; `test_sort.jl` (`reserved`, SWI's own unit); the `compare/3` differential (`[]`, `'[]'`, `'[\|]'`, `[a]`, `[a\|b]`, `f([])`, `f('[]')`) |
  | `'[\|]'(a, []) == [a]`; `[a\|b] =.. ['[\|]', a, b]`; `'.'(a, [])` is not `[a]` | the `compare/3` differential (lists are `'[\|]'/2` of a text atom) |
  | `term_hash([]) == term_hash('[]')` (atoms hash by TEXT); `variant_sha1`/`variant_hash` differ (they add the blob type's name) | test_termhash.jl; conformance (`sym_hash` equal) |
  | `[]` compiles to `H_NIL`, keyed `ATOM_nil` — apart from `'[]'` | the head-code differential (`[]` in its random heads); the index differential (profile `nil_vs_quoted`) |
  | `atom([])` fails, `atomic([])` succeeds | `is_reserved_symbol` — awaits the type-test built-ins (V5) |
  | `atom_length([], 0)` (a code list, CVT_LIST); `atom_codes([], C)` raises `type_error(atom, [])`; `term_to_atom([], '[]')`; `write_canonical` writes `[]` and `'[]'` | NOT YET TESTABLE: recorded here for when the text built-ins and the writer arrive |
* **The audit of every `SYM` site** (user): identity sites (`sym_key`: unification, `\=`, `=@=`, functor
  matching) were already right, as `[]` and `'[]'` have different keys; `compileArgument!` now takes
  upstream's `isNil` branch (`H_NIL`), and `skipArgs`/`argKey`/`indexOfWord` key `[]` as `ATOM_nil`;
  `variant_sha1`/`variant_hash` hash the blob type's name, as upstream; `term_hash` keeps the text hash,
  as upstream. Every test-side writer goes through one `lk_atom_text` (`[]` bare, `'[]'` quoted), and
  the standalone consumer's writer and benchmark programs recognise `[]` by `is_nil`, not by its name.
* **Not in Q1**: `H_LIST`/`H_RLIST`/`H_LIST_FF` (the `'[|]'/2` case of `H_FUNCTOR`) and the numeric
  head instructions come with the literal and compound operands, the next V1 step (done: L1 below).

**V1, L1 — the head instructions, as swipl selects them: BUILT (2026-10-04), on all three term
implementations.** V1's "literal operands" step is split in two: L1 selects the instructions (this);
L2 gives the operands decision 2's per-clause literal table.
* **Probed first** (swipl 10.1.16, `vm_list`, 2026-10-04):
  * integers go by tagged storage, not `is_portable_smallint`: `2^56-1` and `-2^56` are
    `h_smallint`; `2^56`, `-2^56-1` and `2^63-1` are `h_mpz`. The listing is identical under
    `portable_vmi` true and false, and `4r2` is `h_smallint(2)`;
  * `1r3` → `h_mpq`, `2.5` → `h_float`, `"abc"` → `h_string`, `[]` → `h_nil`, `'[]'` → `h_atom`;
  * lists: `[a,b,c]` → `h_list h_atom h_rlist h_atom h_rlist h_atom h_nil h_pop`;
    `p([X|Y], f(X,Y))` → `h_list_ff(2,3)`; `[X|X]` → `h_list h_firstvar h_var`; `f([X|Y])` with
    singletons → `h_functor h_rlist h_pop`.
* **The interface gains `is_pair`** (user, 2026-10-04: SWI's `PL_is_pair`, chosen over a per-type
  cached key or an operand on `H_LIST`). It is true exactly for a compound whose head is the TEXT atom
  `'[|]'` with two arguments, pinned by conformance on all three implementations.
  * `FUNCTOR_dot2` is a kernel constant, like `ATOM_nil`.
  * `compileArgument!` emits `H_LIST`/`H_RLIST`, or `H_LIST_FF` (`compileListFF`, `isFirstVarP`),
    where upstream tests `fdef == FUNCTOR_dot2`.
  * `argKey` reads `FUNCTOR_dot2` from all three, `indexOfWord` gives it to every list cell, and
    nothing is carried through the index readers — as upstream.
* **Numbers and strings:** `H_SMALLINT`/`H_MPZ`/`H_MPQ`/`H_FLOAT`/`H_STRING` by `number_kind` and
  tagged storage (`_gnd_head_code`). Each holds ONE operand: the index key, and since L2 the index
  of its literal in the clause's table.
* **Every code reader** handles the new instructions as upstream does: `skipArgs`, `argKey`,
  `skipToTerm` (an `H_LIST_FF` reads upstream's two-void dummy, `H_LIST_FF_VOIDS`, allowlisted as
  the read-only mirror of its `static code var[2]`), `indexableCompound` and `addClauseToIndex`.
  `pl-vmi.jl` now loads before `pl-index.jl`.
* **Pinned:**
  * the head-code differential compares instruction names EXACTLY (the `h_smallint`→`h_atom` mapping
    is gone) on a second random sample of literal and list heads, with `h_list_ff`'s slots;
  * the user's three list spellings `[a|T]`, `'[|]'(a,T)` and `[a,b]`, plus `H_LIST_FF`, `f(a,[b])`
    and the ±2^55 edges (±2^56 before TAG1), by value and live against swipl;
  * the index differential's `_xlit` keys a predicate by every new instruction, dynamic and static.
* **Open, for the user:**
  * ~~`H_STRING` needs a string kind in the interface~~ — RESOLVED (user, 2026-10-04): the kind
    query is the ONE place for a grounded value's Prolog type. `NumKind` gains `NUM_STRING` (SWI's
    `TAG_STRING`, any `AbstractString`; its typed getter `string_value` returns a `String`) and
    `NUM_OTHER` (a grounded value SWI has no type for: a `Bool`, a `BigFloat`, a container);
    `NUM_NONE` now means "not grounded".
    * A string compiles to `H_STRING`, as swipl does (`"abc"` → `h_string`), keyed by its
      `gnd_key` until L2. A `NUM_OTHER` value stays `H_ATOM` until L2 makes it an opaque literal
      compared by `gnd_equal` (`# DIVERGES` there).
    * The standard order's class is DERIVED from the kind query in both implementations
      (`_atomic_rank`, `_rank`). Before, it used `v isa Real`, so a `BigFloat` sorted as a number
      while `number_kind` called it no number; it now sorts as other.
    * **Where "other" sorts is LogicKernel's decision, `# DIVERGES`** (user, 2026-10-04): SWI has no
      such value, so it follows SWI's nearest analogue, the NON-TEXT BLOBS. The order is
      number < string < other < `[]` < text atom < compound. pl-atom.c gives each non-text blob
      type a rank below 0 (`--nontext_rank`), the reserved symbols 0 and the text types above 0.
      `OTHER_BLOB_RANK` = -1 is written beside those ranks (src/pl-ressymbol.jl), and
      `compare_primitives` and `atomic_compare`'s contract state it. Until then "other" sorted
      after every atom, a choice made with the first terms commit (`1a0bb75`) and never decided.
      * swipl 10.1.16, probed: a stream, a clause reference and a mutex sort after `"str"` and
        before `[]` and `''`.
      * Pinned on all three implementations by conformance ("a value of no SWI type sorts as a
        non-text blob": after numbers and strings, before `[]`, `''`, text atoms and compounds),
        and LIVE by the compare differential: a kernel value of no SWI type compares with every
        oracle term exactly as swipl's stream, clause and mutex blobs do.
      * Mutation-proved (O1–O3): "other" last again, on the reference and on `AltTerm`, and
        "other" first.
    * Pinned by conformance (each kind and `string_value` on all three implementations; "the
      standard order's class follows the kind query", pairwise over every host value plus atoms), by
      the head-code differential (strings in its random heads, `h_string` live against swipl) and by
      the index differential (`_xlit` keys a predicate by strings). Mutation-proved: strings left
      as other, both ranks back on `v isa Real` (caught through `big"1.5"`), and no `H_STRING`;
  * ~~a `Rational` with denominator 1 is `NUM_RATIONAL`~~ — RESOLVED (user, 2026-10-04):
    CANONICALISED at construction. `mk_gnd` stores a denominator-1 `Rational` as the integer, in
    both implementations, so identity, order and hashing agree by construction. swipl 10.1.16
    (`prefer_rationals=false`, its default) probed: `2r1 == 2`, `integer(2r1)`,
    `compare(=, 2r1, 2)`, equal `term_hash` and `variant_sha1`; `-3r1`, `4 rdiv 2` and `6r3` are
    integers too.
    * The reference type stores it in an integer type its payload holds (the numerator's own, else
      `Int64` when it fits, else `BigInt`), and refuses when there is none.
    * Pinned by conformance (Int64 and BigInt cases) and by test_default_term.jl (each branch).
    * Arithmetic (3i/V6) must canonicalise its results the same way.

**V1, L2 — the literal table: BUILT (2026-10-04), on all three term implementations.** Decision 2,
approved by the user and marked `# DIVERGES` (src/pl-comp.jl § the literal table).
* **The table.** A clause keeps the terms its literal operands stand for, `clause.literals`, each the
  very term the clause held; `compileInfo` builds it and `Code` carries it, so `argKey(PC, skip)`
  keeps upstream's signature.
  * `H_ATOM`, `H_SMALLINT`, `H_MPZ`, `H_MPQ`, `H_FLOAT` and `H_STRING` hold a (1-based) index into
    it, where upstream's operand IS the atom, the tagged integer or the inline number or text.
  * `H_FUNCTOR`/`H_RFUNCTOR` hold ONE packed operand, `functor_operand(i, arity)`: the literal of
    the head symbol and the arity. `$expr/n` is literal 0, which no symbol-headed compound has.
  * A grounded value SWI has no type for (`NUM_OTHER`) is an `H_ATOM` whose literal is the value: an
    OPAQUE literal, matched by `gnd_equal` (`# DIVERGES`; SWI's nearest case, a blob, is an atom).
* **Index keys are derived from the literal** (`argKey` → `indexOfWord`), so the indexes are the
  ones the kernel had: `argKey` and `indexOfWord` agree on every argument, pinned over random heads.
  (Since 2026-10-23 the call side is keyed only on the words — the term `indexOfWord` and `argv_term`
  were deleted — and the pin compares `argKey` with the argument's key on the words, `ix_key`.)
* **Q2's marking bit is retired** (user, 2026-10-04): `expr_functor`, `isExprFunctor`,
  `EXPR_FUNCTOR_MASK` and `FIRST_MASK` (added only for it) are gone. `$expr/n` is still a WILDCARD
  in the index on all three implementations: the index mutation proof, re-pointed, keys literal 0
  in `argKey` and is caught on each of them.
* **The decompiler is ported** (pl-comp.c `decompileHead`/`decompile_head`). The clause rebuilds
  its head from the CODE and the table, as upstream, so the clause no longer stores its head term
  or its variables (`head`, `head_vars` and the renaming helpers are gone).
  * Since f3b-2b (2026-10-22, audit D-0095 item 4) in upstream's shape: the head is unified TOP-DOWN
    into the cells of the term reference `head` through argument-pointer pairs (`get_arg_ref!`,
    `next_arg_ref!`, `_next_arg!`), its functor unified first (`PL_unify_compound`); the body is built
    bottom-up on WORDS (`makeVarRef`, `build_term!`, `unifyVar`); the clause's variables are term
    references (`PL_new_term_refs(prolog_vars)`), freed on return; clause/2, retract/1 and
    retractall/1 take term references and search the index on the head's argument cells
    (`_head_argv`, `argv_cells`). `# DIVERGES`, Q2: `$expr/n` matches any compound of n children,
    child by child (`_head_compound!`, as the VM's H_FUNCTOR term path). Until f3b-2b each argument
    was built bottom-up as a term with fresh kernel keys and the functor was not unified.
  * **unifyVar's invariant, asserted (audit D-0100):** two unbound sides are global cells (`pv > 0 &&
    p > 0`: no term reference holds an unbound slot) and the clause variable's cell is the OLDER (`pv <
    p`). Every location unifyVar binds is a cell this decompilation allocated (`build_term!`'s
    compound, `_dput_functor!`'s, `decompileBody!`'s `vbody`), after every cell a clause variable can
    dereference to (its own from `PL_new_term_refs`, or an older one: the caller's head, a running
    frame's). So upstream's `v < var` always binds the location to the variable. Battery mutant FD10
    (the compare on the undereferenced locations) is equivalent BECAUSE of it; FD12 (the assert
    flipped) is caught by the assert firing; FD1 (the direction flipped) by the order row
    (test_body_code_swipl.jl `cy`, swipl's `<`).
  * **Equivalent today, re-check triggers (audit D-0100):**
    * FD2 (`build_term!` ignoring `dir`): every caller passes the default -1 (src/pl-comp.jl
      decompileBodyNoShift!, decompileBody!). TRIGGER: a caller passing `dir` 1 — upstream's
      BUILD_TERM_REV (A_ADD, A_MUL, A_FUNC*) entering the port — then FD2 must be killed by a test.
    * FD8 (`next_arg_ref!` stepping past the last argument): a NEXTARG past the last argument is
      always followed by the pair's reset before any read (H_POP's `PL_reset_term_refs`, the exit's
      loop guarded by `argn < arity`, the end of an H_VOID_N run). TRIGGER: a read of the argument
      pointer after a NEXTARG without that reset — then FD8 must be killed by a test.
* **Pinned:**
  * the head-code differential compares every literal BY VALUE. swipl's `vm_list` operands are read
    back as terms by swipl itself and written by kind: atoms and strings as code lists, integers
    and rationals by value, floats by their BITS through `~h`, functors as name and arity. Indices
    are never compared. The float sample gains `0.1` and `5.0e-324`;
  * test/compile/test_decompile.jl, on all three implementations:
    * the user's pairs come back exact, kind included, at the top, in a compound and in a list:
      `1`/`1.0`, `[]`/`'[]'`, `"abc"`/`abc`, `-0.0`/`0.0`, `2^55-1`/`2^55` (`2^56-1`/`2^56` before TAG1), `2^70`/`2.0^70`,
      `1r3`/`1/3`, `true`/`1`, `[1.0]`/`1.0`, `""`/`''`;
    * 500 random heads come back as variants (`=@=`), with voids, shared variables, lists,
      `$expr/n` and every kind of literal;
    * every literal is referenced exactly once, and `argKey == indexOfWord` at every argument (since
      2026-10-23 the key on the words, `ix_key`);
    * `NUM_OTHER` gets its own tests: the opaque literal, its key, and `true`/`1` and `[1.0]`/`1.0`
      kept apart by the index;
  * test_expr_functor.jl: the bit's testset is replaced by literal 0 against every symbol head's own
    literal.
* **Mutation-proved (M1–M8):** a wrong literal index; a wrong functor arity; `argKey` keying
  `$expr/n`, caught three times, once per implementation; `indexOfWord` keying it; the decompiler
  collapsing `[]` into `'[]'`; nested voids sharing a slot; `argKey` returning the raw index;
  `NUM_OTHER` not on `H_ATOM`.
* **Found while building it:** `AltTerm{true}` shares a ground compound with an IDENTICAL one built
  earlier, so a head written with the `Int64` `2^56` may hold the `BigInt` `2^56` that another test
  interned. They are the same SWI integer. The decompiler returns exactly the term the head holds;
  exactness is pinned against the head's own term, identity against the value written.

**V1 — the variable analysis of a clause WITH A BODY: BUILT (2026-10-04), on all three term
implementations** (src/pl-comp.jl `analyseVariables2!`, `analyse_variables!`; pl-comp.c c:839-1375).
* **What it is.** `analyse_variables!(ci, head, body)` walks the head (`argn = -1`, not control) and
  then the body (`argn = arity`, control), as upstream:
  * a body variable gets the next slot ABOVE the arity, even as a goal's direct argument;
  * the arguments of a CONTROL functor are control too, and those of any other compound are not.
    The set is pl-funct.c's `registerControlFunctors`: `,/2`, `;/2`, `|/2`, `->/2`, `*->/2`, `\+/1`,
    `:/2`, `$/1`, `@/2`. It is `# DIVERGES`: there is no functor table, so the set holds the
    `sym_key`s of the names, resolved per term type for a clause with a body. A fact never builds it.
    **Superseded the same day:** the set is registered once per database, in the global data (see
    "the control functors in the global data" below);
  * **`;` (control only):** a variable INTRODUCED in a branch counts as often as in the branch that
    uses it more — `times = max`, through `branch_var`'s saved counts. So `(q(Y) ; r(Y))` makes `Y`
    a void, while a variable met before the branches keeps its sum;
  * **`\+` (control only):** the variables introduced in its goal are taken back out of the
    enclosing branch's list (upstream's `seekBuffer`), so `(\+ q(Y) ; r(Y))` keeps `Y`;
  * then, unchanged, the slot walk: a variable met once is a void, the rest compacted past the voids
    above the arity. The frame size `nv` is the clause's `prolog_vars` and `variables`. Past
    `MAX_VARIABLES` it throws `representation_error(max_frame_size)` instead of unwinding — nothing
    outside `ci` has changed.
* **The head of a clause with a body** compiles through `_compile_clause_head!`, shared with the fact
  path (`compileClause`). It ends with `I_ENTER`, which a trailing void merges into, as upstream's
  table does. The body code (`compileBody`, `I_EXIT`) is V2. Until then this path has ONE caller,
  the differential below, and `compileClause` stays fact-only.
* **Not ported, and where each comes:**
  * `islocal` goal clauses (`subclausearg`, `argvars`, AV_SUBCLAUSE_LOOP, `link_local_var`) arrive
    with the meta-call (V9). They have no clean oracle before then: a goal clause's `variables` also
    counts the clause's own words in the frame (c:2257);
  * the moved head unifications (`head_unify`, `annotate_unification`, `argMoveUnify`,
    `argUnifiedTo`, `isUnifiedArg`) arrive with O_COMPILE_IS's inline unification (V9). Until then
    the kernel compiles what swipl compiles with `optimise_unify` false. **Probed for V9:** an
    `assertz` to a FRESH predicate moves the unification too (`assertz((d1(X) :- X = f(Y), q(Y)))`
    compiles `h_functor(f/1)`), so the predicate's state at compile time decides it, not "dynamic";
  * warnings: singletons, multitons and unbalanced branch variables (`VD_*` flags, `singletons`)
    — PORTED since R1g (below).
* **Pinned — test/compile/test_analyse_variables_swipl.jl (new, ORIGINAL, term-generic), live
  against swipl 10.1.16:**
  * the head code to `i_enter`, written by test/compile/code_testlib.jl, which the head-code
    differential now shares;
  * the slot of EVERY body variable occurrence, left to right, from swipl's `clause_vm/2`. Every
    `L_*` instruction is skipped: when a last call's arguments can move, swipl compiles them twice,
    the `L_*` moves first and then plain `B_*` code that has each occurrence once (probed). An
    instruction it does not classify fails the comparison;
  * the frame size, for a FRAMED clause `H :- shift(k), B, zz`: the arity of the `$cont$` frame
    `shift/1` captures, minus 3 (pl-cont.c `put_environment`), minus the choice variables that
    `allocChoiceVar` adds for each `->`, `*->` and `\+`. Those are read off the c_* operands and
    checked to be numbered from the Prolog variables up;
  * BARE clauses `H :- B` cover the shape a framed one cannot: a top-level goal whose direct
    arguments are numbered above the arity;
  * 400 framed and 200 bare random clauses, over `,`, `;`, `->`, `*->` (with and without an else),
    `\+`, variable goals, and control functors used as DATA in arguments; 18 pinned clauses, each
    probed;
  * a coverage check that branch voids, bare top goals and slots past 2 all occur in the sample.
* **Mutation-proved, M1–M6, at verdict level:**
  * M1, a branch counted as a sum;
  * M2, no `\+` seek-back;
  * M3, control passed into a goal's arguments;
  * M4, `->` not a control functor;
  * M5, branches keeping the lower count;
  * M6, body variables numbered as arguments. It SURVIVED the framed clauses alone, because their
    top term is always `,`. The bare clauses were added for it.
* **Found on the way, for V2:**
  * swipl refuses a clause whose variable goal is a void: `p :- q, _` is a `type_error(callable, …)`
    (`NOT_CALLABLE`, c:3472). The generator draws a variable goal as `(V, gv(V))` until V2 compiles
    bodies and pins this itself;
  * `report_package` proved that a `cf::ControlFunctors` assert throws in the head walk's
    `cf::Nothing` specialisation. One check at entry now covers every control walk, and
    `cf !== nothing` narrows where `cf` is read. **Superseded the same day:** the walk reads the set
    from the global data, so there is no `Nothing` case, no check and no narrowing.

**V1 — the control functors in the global data: BUILT (2026-10-04)** (user's review of `5276b3a`;
src/pl-funct.jl, src/pl-global.jl).
* **Once per database.** `registerControlFunctors` moved to its upstream file, src/pl-funct.jl, with
  the same PORT marker; its DIVERGES note now says when it runs. `PL_global_data{T}()` registers the
  set into the `const` field `functors_control`, as upstream's `initFunctors` flags `CONTROL_F` on
  its functor table at start-up. The file is included before src/pl-global.jl, which needs the type.
* **Passed in, as upstream reaches its functor table through GD:** `compileClause(gd, def, head)`,
  `_compile_clause_head!(gd, ci, head, body)`, `analyse_variables!(gd, ci, head, body)` and
  `analyseVariables2!(gd, ci, head, nvars, argn, control)`. The head walk now reads the same set and
  never consults it (`control` is false), so the `Union{Nothing, ControlFunctors}` argument is gone.
* **Every caller in the same commit, none building a set of its own:** tools/bench.jl, the
  precompile workload, the test helpers (each test file compiles in one database of its own; the
  analysis differential's coverage check reads `functors_control`), and the static-analysis
  manifest.
* **Bench: no allocation drop, because there was none to drop.** `rule head + analysis` is 32
  allocations / 2528 bytes before and after, and `compileClause fact` is 22 / 1312. Probed in the
  warm daemon on the reference type: building the set allocates nothing, because the nine `mk_sym`s
  are elided when only `sym_key` is used, and takes about 8 ns, against about 2 ns to read the field.
  That saving is below the case's noise (about 1.5 µs). The change stands on upstream's timing and on
  there being one set per database, not on speed.

**R1g — the compiler's warnings: BUILT (2026-10-10)** (port_inventory row R1, its split;
src/pl-comp.jl, src/pl-read.jl, boot/init.jl, pl-global.jl, pl-incl.jl).
* **Ported (C):** pl-comp.c `cw_def`/`cw_defs`, `c_warning`, `compiler_warning`,
  `push_compiler_warnings`, `get_variable_names`, `in_branch`; the `VD_MAYBE_SINGLETON`,
  `VD_SINGLETON`, `VD_MAYBE_UNBALANCED`, `VD_UNBALANCED` flags and `branch_var.saved_flags` in
  `analyseVariables2!` (a variable met again, the left branch's reset, the join after the right
  branch, the exit of `\+`), the warnings loop of `analyse_variables!`; the `no_effect` warnings
  of `compileBodyEQ`, `compileBodyNEQ` and `always`; `compileClause`'s `warnings` argument and
  `assert_term!`'s `compiler_warnings(Clause, Warnings)` message. pl-read.c `atom_is_named_var`,
  `read_clause_options` and read_clause's option scan (`variable_names`, `syntax_errors`).
  pl-incl.h `VARBRANCH_CHECK`. boot/init.pl: `'$term_in_file'` reads with
  `variable_names(Bindings)` and sets `$variable_names`.
* **Ten warnings are raised upstream, nine by default:** `branch_singleton`,
  `negation_singleton`, `multiton` (the analysis), `eq_singleton`, `eq_vv`, `neq_singleton`,
  `neq_vv`, `always` (the body compiler), and `unbalanced_var` under
  `style_check(+var_branches)`. `unify_singleton` is commented out upstream; `nonvar_false`,
  `integer_false` and `integer_true` are declared and never raised.
* **DIVERGES, each marked at its function:**
  * `$variable_names` is a GLOBAL VARIABLE upstream (`b_setval`, pl-gvar.c). The kernel has no
    global variables, so it is a term reference of the local data (`variable_names`, 0: none)
    that the loader sets per clause; `compileClause` resolves its value into the compilation.
  * `compiler_warnings(Clause, Warnings)`: `Clause` was an UNBOUND VARIABLE until R2's D1 (below), where upstream passes
    the clause reference; since D1 it is the clause blob (`PL_put_clref`).
  * the style checks are a field of the compilation (`styleCheck`), copied from the local data
    when it starts, where upstream reads the global `debugstatus.styleCheck` at each test;
  * a warning's arguments are terms, kept in the order raised (upstream: addresses, in a
    newest-first chain that `push_compiler_warnings` reverses); a warned variable is rebuilt from
    its slot's key (`vd->address`).
* **NOT REACHABLE THROUGH THE LOADER YET:** a clause whose body has `;`, `->`, `*->` or `\+` is
  analysed — its warnings are computed — and then refused by the body compiler (V9: control
  constructs). So `branch_singleton`, `negation_singleton` and `unbalanced_var` are gated at the
  ANALYSIS (below), and reach a user when V9 compiles those bodies; nothing else is needed then.
* **NOT PORTED:** read_clause's other options (`comments`, `process_comment(true)`, `var_prefix`,
  `unicode_atoms`, `blob`: refused, as read_term's) and `style_check/1` (R2: boot's flags).
  `term_position`, `subterm_positions` and `read_clause/3` as a predicate came with LB1 (below).
* **Gates:** test/compile/test_compiler_warnings_swipl.jl (new): 33 pinned clauses + 1,500
  random clauses nesting `,`, `;`, `->`, `*->`, `\+` (the analysis) + 1,500 random conjunctions
  of `==`, `\==`, `=`, `var`, `nonvar`, nine type tests and user goals (the whole compiler), each
  in two passes (default style; with `var_branches`), the warnings compared with swipl's IN ORDER
  and BY VARIABLE NAME: 0 diverging on three term types — always 1,876, branch_singleton 1,316,
  eq_singleton 754, eq_vv 170, multiton 3,506, negation_singleton 296, neq_singleton 716, neq_vv
  128, unbalanced_var 360. test/files/test_load_swipl.jl: the named exclusion is LIFTED — the 12
  `compiler_warnings/2` messages of its corpus (a new case file among them) are compared as the
  other messages are, in their place between the reader's singletons and the next clause.
* **Mutants: 40 of 40 caught** (the workspace's R1g_mutation/README.md): the flags at every
  point they are set, cleared, saved and restored, each name class, each body-compiler warning,
  the list's order, the message, the loader's and the reader's names.
* **Bench:** allocation counts unchanged in every program case (nreverse 2941, compare/3 body
  7000, derive 527, qsort 2733, poly_10 188268); `compileClause rule` 40 allocations as before,
  3248 bytes (+80: the compilation's five new fields and a name per variable record),
  `compileClause fact` 24 / 1664 (+16). The machine was not quiet, so no ratio is quoted.

**R1e (canonical, read_term_from_atom) — write_canonical/1,2 and read_term_from_atom/3: BUILT
(2026-10-10)** (port_inventory row R1, its split — the LAST piece of R1e; src/pl-prims.jl,
src/pl-write.jl, src/pl-read.jl, src/os/pl-prologflag.jl, pl-ext.jl, pl-global.jl).
* **Ported (C):** pl-prims.c `numberVars`, `do_number_vars` (the term agenda; `nv_options`,
  `av_action`, the `NV_*` codes), pl-write.c `pl_write_canonical2`/`pl_write_canonical`
  (`BEGIN_NUMBERVARS`; the flags upstream passes), pl-read.c `read_term_from_stream` with
  `read_term_options`, `read_term_from_atom`, `bind_variables`, `check_singletons`' LIST branch
  (`singletons(S)`: `LIST_SINGLETONS`), pl-prologflag.c `setDoubleQuotes`.
* **DIVERGES:** a `'$VAR'` compound `numberVars` makes holds a FRESH VARIABLE as its argument, bound
  through the trail and rebound in the singletons passes (`_` → `var` → the number) — upstream
  writes the argument cell in place; "a compound this walk made" is `ld.numbervars_made` (upstream:
  above the mark's global top), the visited marks `ld.numbervars_visited` (an IdDict) — since L1d step
  7a on the cells as upstream (the mark's global top; the functor-cell marks), the two fields deleted
  2026-10-23 (audit D-0115); no attributed
  variables, no signals, no stack growth. `read_term_from_stream` REFUSES (`NotPortedError`) the
  options it cannot honour: `comments`, `var_prefix`,
  `quasi_quotations` (`term_position`, `subterm_positions` were refused until LB1), `unicode_atoms` (the NFC hook), `blob` (no blobs);
  `cycles(true)` was accepted and did nothing (no `@(T, B)` was read into a cycle: decision 4a)
  until group F (D-0123), which ports `instantiate_template`: the template unified with the term,
  then each `Var = Value` of the list (`type_error(list|equal, …)`, "invalid template", as upstream).
  A reported syntax error and a singleton warning are COLLECTED (`printMessage`), where swipl
  prints them (print_message/2: R2). write_canonical of a CYCLIC term was refused (4a; swipl
  factorises it, `@(_, [=(_, f(_))])`) until group F (D-0123), which writes it as swipl does.
* **Named exclusions (the gate): none.** Both former ones are lifted: a syntax error whose culprit
  holds a CUT UTF-8 byte (`«x`, since BP2) and a STRING holding the character 0 (atoms can hold it
  since NUL-ATOM-1).
* **Gates:** test/core_text/test_canonical_readatom_swipl.jl (new): write_canonical/1 and /2 on
  the reader's and writer's hand corpora (400 lines) and 1,000 random terms, compared LITERALLY
  with swipl (both sides number the variables: `A`, `B`, `_`), and read back; read_term_from_atom/3
  on every corpus text × 15 option lists — the term and the options after the call (the bindings
  of `variable_names`, `variables`, `singletons`), the verdict (a syntax error's ball, position
  included) and the MESSAGES (`dec10`'s error, `singletons(warning)`'s warning, through swipl's
  message_hook); 42 hand goals (the text argument's errors, option errors, `end_of_file`, a
  second term ignored, 300-wide terms); the refusals; numberVars' bindings undone. All three term
  types.

**R1e (write/1 family) — the standard streams, write/1,2, writeq/1,2, writeln/1,2, print/1,2,
write_term/2,3, nl/0,1: BUILT (2026-10-08)** (port_inventory row R1, its split; src/pl-write.jl,
src/os/pl-file.jl; src/os/pl-option.jl and src/os/pl-prologflag.jl NEW; pl-fli.jl, pl-error.jl,
pl-prims.jl, pl-global.jl, pl-ext.jl, SWI-Prolog.jl, os/pl-stream.jl). Decided by the user,
2026-10-07: 2a — the current output a Julia IO in the local data the host sets (stdout by
default), the aliases `user_output` and `user_error`, any other stream refused until R2's stream
table; 3a — print/1 as swipl's with portray/1 undefined, pinned. The rest of R1e (write_canonical/1,2
with `numberVars`, read_term_from_atom/3) is the next commit.
* **Ported (C):** pl-write.c `pl_nl`, nl/0,1, `do_write2`, `pl_write2`/`pl_writeln2`/`pl_writeq2`/
  `pl_print2` and their /1 forms, `pl_write_term3` with `write_term_options`, `writeAttributeMask`,
  `writeBlobMask`, `bind_varnames`, write_term/2,3; pl-incl.h `BEGIN_NUMBERVARS`/`END_NUMBERVARS`;
  pl-file.c `initIO` (per engine, when it is made — below), `getOutputStream`, `getTextOutputStream`,
  `get_stream_handle`, `check_stream_mode`, `checkStreamType`, `no_stream`, `not_a_stream`,
  `symbol_no_stream`, `symbol_stream_wrong_mode`, `PL_unify_stream_or_alias`, `reportStreamError`,
  `streamStatus`, `standardStreams` and the `SNO_*`, `SH_*`, `ST_*` constants; pl-option.c
  `PL_scan_options` (`vscan_options`), `get_optval`; pl-prologflag.c `setBackQuotes`; pl-fli.c
  `atom_to_bool`, `PL_get_stdbool`, `PL_get_bool`, `PL_get_name_arity`, `_PL_get_arg`,
  `PL_is_functor`; pl-error.c `PL_get_stdbool_ex`, `PL_get_bool_ex`, `PL_unify_bool_ex`,
  `ERR_EXISTENCE`, `ERR_STREAM_OP`; pl-prims.c `skip_list`, `lengthList`. The FRG entries in
  pl-ext.c's order; `PL_predicates_from_write` between proc and op, as `initBuildIns`.
* **`numbervars_frame` (the writer core's deferred item):** with `variable_names`, a `'$VAR'` in
  the term itself stays a term (`f($VAR(1),X)`), one made by the option is a name — upstream
  compares the compound's address with the frame's mark; the kernel decides by how it is reached:
  through a variable bound since the frame opened (`_numbervars_newer`; equivalent — nothing else
  makes compounds inside the frame). The list writers pass a tail before dereferencing it, so `[a|X]`
  reaches it too. The bindings are undone with the frame (pinned).
* **DIVERGES:** the standard streams are opened when a local data is made (`PL_local_data{T}(gd)`, since S2a3),
  per local data (upstream: once at start-up, setupProlog), over Julia's stdin, stdout and stderr when each is a file, a buffer, a
  terminal or a pipe; the host replaces one with `set_standard_stream!` (ORIGINAL — decision 2a's
  interface), current input/output following; no locks (stream blobs and user aliases: since S1, below);
  `Sjulia_io` holds four concrete IO types (no dynamic dispatch) and a throwing IO is a write error
  (`io_error(write, Alias)`, message "I/O error": a Julia IO has no `errno`); `PL_scan_options`
  returns the values (`nothing` where the list gives none); option dicts not ported (no dicts);
  print/2 always reads the `print_write_options` flag's default, `[portray(true), quoted(true),
  numbervars(true)]` (boot/toplevel.pl; no flag table to change it).
* **A standard alias with no stream** (docs/upstream_reports.md #13): at `get_stream_handle` the
  kernel raised `existence_error(stream, Alias)` where swipl 10.1.16 failed an assertion; fixed
  upstream in `cd76c1a` and compared with swipl since the 2026-10-11 sync.
  An oddity, ported AS IS: write_term's
  `back_quotes(symbol_char)` never sets `PL_WRT_BACKQUOTE_IS_SYMBOL` — upstream tests the module's
  WHOLE flag word against 0, not its `BQ_*` bits — and swipl agrees (no effect, probed).
* **Refused, explicitly (`NotPortedError`):** write_term's `portray_goal` (calling Prolog: V9) —
  until group F (D-0123), which ports it as upstream: `put_write_options` (the options without
  `priority/1`, then `priority(P)`), `PL_qualify` (pl-fli.c), `callPortray` calling `call/3` with
  the goal, the subterm and the options, `P` bound to the subterm's priority; `call/2..8` defined
  as boot/init.pl's (src/pl-ext.jl `_boot_cleanup!`). write_canonical/1,2 and read_term_from_atom/3 followed in the next commit ("R1e (canonical,
  read_term_from_atom)", above).
* **Gates:** test/core_text/test_write_family_swipl.jl (new): 250 hand-corpus terms and 1,000 random
  terms, each written by 40 calls — write/1, writeq/1, print/1, writeln/1, the /2 forms to
  `user_output`, `user_error` and `user`, write_term/2 with 30 option lists (every ported option;
  `Name = V` and bare `Name`; an unknown option ignored) and write_term/3 — and 91 hand goals (every
  stream argument's error, every option error, `variable_names` and its errors, max_depth,
  max_text, `truncated`, fullstop, nl/0,1): each compared with swipl on THREE outputs — user_output,
  user_error, the verdict (the exception term, context included); swipl's run rebinds the two
  aliases and the current output to files per call, as the host gives the kernel a buffer per
  call; non-vacuity asserted (texts on both streams). Plus the pin of #13's three goals, a cyclic option list
  (`type_error(list, L)` after 1,000 items, as swipl), the `portray_goal` refusal (since group F,
  D-0123: 20 portray_goal goals and 6 error goals, compared with swipl), the host
  interface, a write error, the bindings undone. All three term types.
* **Mutation-proved — 46 of 46 caught at verdict level, targeted** (the workspace's
  R1e_writefamily_mutation/): every stream error and alias, the error stream's buffering, current
  output following the host, `io_error`'s operation, `streamStatus`; the bare Boolean, `Name = V`,
  unknown options, the list's end, the cyclic-list guard (O5: caught by its HANG, the unmutated test
  asserting the guard's error), a bad item, a bad Boolean; 1, `on`, `truncated`, `lengthList`;
  nl/0,1, the module's escapes in write/1, writeln's newline, writeq/2's quotes, print's quotes and
  its numbervars, ignore_ops' brace terms, the priority, spacing, attributes and blobs checks, the
  unicode-escapes flag, back_quotes, variable_names' checks and its frame (W16 SURVIVED the first
  run: the test read the variable after the query had undone it; now read inside the query), the
  `'$VAR'` rule both ways, the list tail, fullstop and nl, max_depth, max_text, portray_goal,
  write_term/3's stream, setBackQuotes. The run first WEDGED the warm daemon on O5's hang — the
  driver since restarts it after any timeout, and writes a sentinel the commit hook refuses on
  (`tools/mutate.sh recover`, tested in test/test_gate_split.jl and mutation-proved, lifts it).

**R1e (floats) — `format_float`: BUILT (2026-10-08)** (port_inventory row R1, its split; src/pl-write.jl,
src/os/pl-text.jl, src/pl-prims.jl). Decided by the user (2026-10-07: "floats Ryu's digits with
`format_float`'s layout, backed by a large float differential"; 2026-10-08: "the large differential
… is the gate that matters most; that's where Ryu and dtoa could differ").
* **Ported (C):** pl-write.c `format_float` (`~Nh`'s layout: fixed point, or the exponential form
  `%c%03d` / `%c+%02d` past `N`), `format_special_float`, `writeNaN` (the payload's float, then
  `NaN`), `writeINF`; `writeNumber`'s float branch (`separate_number` by the SIGN BIT, so `a- -0.0`);
  pl-text.c `PL_get_text`'s `CVT_FLOAT` (term_to_atom/2 of a float for the atom); atom_number/2's
  float text.
* **DIVERGES — the digit source only:** `_dtoa_mode0` takes the shortest round-trip digits from
  Julia's `Base.Ryu.reduce_shortest` where upstream calls David Gay's dtoa (pl-dtoa.c, mode 0); the
  layout around them is pl-write.c's line for line. Each returns the text, where upstream fills a
  buffer.
* **NaN is canonical in a term** (pl-alloc.c `put_double`: "SWI-Prolog canonical 1.5NaN"; the
  kernel's `put_number` since R1c): a payload in a NaN's text does not survive a read, in either
  system. `writeNaN`'s payload text is reached only from a host value and is checked at the function
  (`1.5000000000000002NaN`, `1.75NaN`, `1.571111111111111NaN`).
* **`float_format` other than `~h`** (write_term/2,3's option) is written since WR2: `writeNumber`
  routes it to `do_format` as upstream does (the default `~h` stays the direct `format_float` call).
* **Gates:** test/core_text/test_float_write_swipl.jl (new) — THE FLOAT DIFFERENTIAL: `format_float`
  against swipl 10.1.16's write/1 on **500,943 floats, 0 diverging**: 400,000 random bit patterns
  (every finite float equally likely by its bits — subnormals, both exponent extremes), 100,000
  random short decimals (1–17 significant digits, where the shortest-digit choice is tightest) and
  the edge cases (±0.0, the smallest and largest subnormal, the smallest normal, the largest finite,
  every power of ten and of two in range, 2^53 and its neighbours, 1e22, 1e23, 0.1–0.3, integers
  filling 1–17 places); the float crosses to swipl as Julia's shortest text, asserted to read back
  to the same bits. ±Inf and NaN texts read and written by both systems; the kernel reads its own
  text back bit for bit (22,500 samples); the callers (the writer's `- 1.5`, `- -1.5`, `- -0.0`,
  `a- -0.0`, `a-0.0`, `f(-0.0,1.0Inf)`, term_to_atom/2 both ways, atom_number/2). The round trip's
  FLOAT EXCLUSION IS LIFTED: the hand corpora's floats round-trip (388 texts), and 22 floats in
  operator contexts (`- 1.0`, `a- -0.0`, `-(1.0Inf)`, `1.5NaN`, `2.5e-7 * -1.0e300`, …) both
  directions. test_write_swipl.jl's float refusal and test_read_term_swipl.jl's float-text refusal
  became checks of the written float. All three term types.
* **Mutation-proved — 18 of 18 caught at verdict level, targeted** (the workspace's
  R1e_float_mutation/): the NaN suffix, a NaN's payload ignored, the infinity's sign, an infinity
  not special, zero's sign, the decimal point off by one, both exponent thresholds and widths, a
  one-digit mantissa without `.0`, the leading and the trailing zeros, the dot at the end, the
  `.0`, `separate_number` by `f < 0` (F16: it SURVIVED the first run — `- -0.0` is spaced by the
  prefix operator, not by `separate_number`; `a- -0.0` added, caught), PL_get_text's and
  atom_number/2's float text. Dropped as equivalent before the run, with the reason: zero's
  `decpt` 1 → 0 (both lay out `0.0`), and `N >= 0` dropped from the dot-inside test (every caller
  passes `N = 3`).

**R1f — the minimal loader: BUILT (2026-10-07)** (port_inventory row R1, its split; boot/init.jl,
src/pl-srcfile.jl and src/os/pl-file.jl NEW; pl-comp.jl, pl-proc.jl, pl-read.jl, pl-error.jl,
pl-incl.jl, pl-global.jl, pl-ext.jl; tools/bench.jl). Decided by the user, 2026-10-07 ("1a 2a 3a
4 yes", with three additions; the workspace's docs/research/logickernel-step-memos/R1f_plan.md).
* **Ported (C):** pl-comp.c `assert_term`'s consult path (`loc`: the clause's file, line and owner,
  `overruleImportedProcedure`, `redefineProcedure`, the file's current procedure,
  `assertProcedureSource`) and `record_clause`/`'$record_clause'/3`; pl-srcfile.c for a FIRST load
  (`sourceFile`, `lookupSourceFile`, `registerSourceFile`, `addProcedureSourceFile`,
  `hasProcedureSourceFile`, `associateSource`, `assertProcedureSource`, `setAttrProcedureSource`,
  `startConsult`, `endConsult`); pl-proc.c `overruleImportedProcedure`, `redefineProcedure`
  (`discontiguous(…)` and `redefined_procedure(…)` warnings), `lookupProcedureToDefine`,
  `get_procedure` (`GP_DEFINE`), `'$set_predicate_attribute'/3` (`attribute_mask`, `patt_masks`,
  `get_bool_or_int_ex`, `setAttrDefinition`), registered as `PL_predicates_from_proc` between read
  and op; pl-read.c `read_clause` (no options: singletons from the style check, `syntax_errors(dec10)`),
  `check_singletons`, `is_singleton`, `warn_singleton`, `warn_multiton`, `var_name_body`,
  `singletonWarning`, `reportReadError`, `set_module_read_data`, `LD->read_source`; pl-file.c
  `fileNameStream`/`setFileNameStream`; pl-error.c `printMessage`, `ERR_PERMISSION_PROC`.
* **boot/init.jl (CLASS design: boot/init.pl's Prolog, R2):** `load_file!(gd, ld, path)` —
  `'$start_consult'`, the read loop (`read_clause`, bindings undone after each term),
  `'$valid_term'` (`[]` skipped; a variable's error printed, then raised), `'$compile_term'`,
  `'$store_clause'` (through `'$record_clause'/3` by the query API — so an error's context is
  swipl's — `cannot_redefine_comma`), `'$execute_directive_3'` (one goal or a `,`-conjunction,
  each through the query API, BACKTRACKING into an earlier conjunct; a failure gives
  `goal_failed(directive, user:Goal)`, an `error(_,_)` the error AND `goal_failed`, any other
  exception ENDS the load, returned), `'$pattr_directive'`/`'$set_pattr'`/`'$pi_head'` (through
  `'$set_predicate_attribute'/3`; each error printed with `context(Name/1, _)`; a variable spec ends
  the load), `'$end_consult'`. A goal resolves as the compiler resolves a call
  (`lookupBodyProcedure`: an ISO built-in from `system`, else the user module's procedure, which the
  call links) — so a clause for a called non-ISO built-in raises swipl's
  `permission_error(redefine, built_in_procedure, PI)`.
* **The messages are swipl's TERMS:** `printMessage` collects `(kind, term)` (print_message/2 is
  boot/messages.pl's, R2) and `load_file!` returns them; the differential compares them with the
  terms swipl's `message_hook/3` sees, contexts included.
* **DIVERGES:** a directive goal's error context is the query's top frame,
  `system:'$c_call_prolog'/0`, where swipl's is `system:catch/3` (boot's wrapper) — normalised by
  name in the test, counted; no reload context (a FIRST load; since the S09 stack a second consult starts a reload); no stream table
  (the file name an open stream reads is the database's `stream_filenames`); the source-file table
  never makes a hole (no unload); a file's procedures a vector; `read_clause` closes its foreign
  frame.
* **Refused, explicitly (`NotPortedError`):** DCG rules (`-->`), `term_expansion`/`goal_expansion`
  defined, `:- module`, `:- use_module`, `:- ensure_loaded`, `:- include`, `:- initialization`,
  `:- encoding`, conditional compilation (`:- if/elif/else/endif`), a directive that needs the
  meta-call (`;`, `->`, `*->`, `\+`, `call/N`, a variable goal, the inlined `true`/`fail`/`false`/`!`:
  V9), a reconsult, `abolishProcedure` (a second file — or a file after an `assertz` — defining a
  predicate: after swipl's `redefined_procedure` warning), `as/2` declarations, thread-local, det
  and clausable attributes.
* **The compiler's own warnings** (`compiler_warnings(Clause, …)`: pl-comp.c's variable
  analysis, `VD_*` — a multiton `v(_A, _A)`, a singleton in one branch of a disjunction) were a
  named, counted exclusion in the differential here; PORTED in R1g (above), the exclusion lifted.
* **The round trip's exclusions, each with its cause:** a float — the writer's floats were R1e's
  rest (LIFTED since R1e (floats)); #11, #12 — upstream defects, ported as is (LIFTED at the 2026-10-11 sync: fixed upstream in `765ef01`, `b0eadba`); a text holding the character 0 — a KERNEL GAP in
  the term interface (an atom is named by a Julia `Symbol`, which cannot hold `\0`; swipl writes
  and reads it back unchanged, so no report), planned in the R1 row (LIFTED since: NUL-ATOM-1).
* **Gates:** test/files/test_load_swipl.jl (new): 12 case files consulted by the kernel and by
  swipl — messages (as terms), status, every solution and the dynamic flag of each case predicate;
  the four bench programs' answers vs swipl; a loaded predicate's source record (static, file,
  lines); 25 refusals. test/core_text/test_roundtrip_swipl.jl (new): both directions over R1d's and
  R1e's hand corpora (383 texts), the four bench programs' 31 clauses (NOTHING excluded: the float
  condition holds) and 2,000 random terms — floats, #11, #12 and (until NUL-ATOM-1) texts holding the character 0
  excluded by name and counted, and an excluded #11/#12 must still FAIL (a stale exclusion is an
  error). All three term types.
* **The bench switch (decision addition 3):** tools/bench.jl loads the four programs from their .pl
  files; at load it ASSERTS that every loaded predicate compiles to exactly the hand-built clauses'
  VM code, literal table, called procedures, frame size and flags (`_vm_code_differences`), and the
  cases run the loaded clauses.
* **Mutation-proved — 24 of 24 caught at verdict level, targeted** (the workspace's
  R1f_mutation/): singletons reported, `_x` and `__z`, dec10 reading on, the syntax error reported,
  its file name, a clause's line, an import overruled, the file's current procedure, discontiguous
  declared, a system predicate declared, an attribute's mask, `goal_failed`, backtracking into a
  conjunct, a non-error exception ending the load, a comma clause, `[]` skipped (L17b: its first
  target never looked), a variable term's error, a variable spec ending the load, `Name//Arity`,
  `Name/0`, a directive goal resolved as the compiler resolves it; and the round trip's guards (#12
  fixed ⇒ a stale exclusion; #11 undetected ⇒ the excluded items fail). The bench guard proved by
  hand: a hand-built clause changed makes the bench refuse to load, naming the clause.
* **Also in this commit:** tools/ci_status.sh resolves a short SHA to the full one (it read "no run"
  for a short SHA — the API filter needs the full SHA) with test/test_gate_split.jl's test that a
  short, a full SHA and `HEAD` give one answer (mutant without it: 7 failures); upstream #11's
  notes say the kernel follows swipl ON X86-64 (`# DIVERGES (platform)` at `_signed_char`); the
  reader's and writer's corpora moved to test/core_text/text_corpora_testlib.jl.

**R1e (core) — the writer: BUILT (2026-10-07)** (port_inventory row R1, its split; src/pl-write.jl,
src/SWI-Prolog.jl, src/pl-read.jl's write direction). Decided by the user, 2026-10-07: 1b — the
writer's CORE first (then R1f the loader, then the rest of R1e); 2a — the current output a Julia
IO (with the rest of R1e); 3a — print/1 as swipl's with portray/1 undefined, pinned against swipl;
4a — a cyclic term refused explicitly.
* **Ported (pl-write.c 36–2760, 3044–3067):** `write_options` (`WRITE_OPTIONS_DEFAULTS`), the
  `W_*` locations, `wf_kind`, `wsub`, `wframe`; the quoting rules with write options
  (`atomType` with the stream and flags, `unquoted_text`, `atomIsVarName`, `atomIsAnyVarName`,
  `text_has_combining`, `atom_has_combining`, `bracketPairAtom`); the TOKEN LAYER (`Putc`,
  `PutString`, `PutComma`, `PutBar`, the `C_*` flags of `lastc`, `isquote`, `needSpace`,
  `PutOpenToken`, `PutToken`, `PutVarName`, `PutElipsis`, `PutOpenBrace`, `PutCloseBrace`,
  `unicode_quoted_escape`, `putQuoted`); atoms, strings and numbers (`write_chars`, `writeText`
  with `max_text`, `writeAtom`, `writeUCSAtom`, `writeReservedSymbol`, `writeString`, `writeMPZ`,
  `separate_number`, `writeNumber` — integers and rationals, `varName`, `writePrimitive`,
  `writeNumberVar`); `callPortray`, `isBlockOp`, `sub_term`; the list writers (`[…|…]` and the
  dotted notation), the operator writers (prefix, postfix, infix, BLOCK operators), `writeCanonArg`;
  `writeTerm2`, `writeTermResume`, `writeTerm` — a state machine over an explicit stack, no
  recursion (a term 100,000 deep is written) — `writeTopTerm` and `PL_write_term`; SWI-Prolog.h's
  `PL_WRT_*` flags, all of them, as `Int`. `atom_to_term`'s write direction: term_to_atom/2 and
  term_string/2 write the term to a memory stream with `PL_WRT_QUOTED`, as upstream.
* **print/1 is NOT writeq/1 with portray (decision 3a's condition, measured):** swipl's print/1
  goes through `pl_write_term3` with `print_write_options` `[portray(true), quoted(true),
  numbervars(true)]`, and `pl_write_term3` adds `PL_WRT_CHARESCAPES_UNICODE` from the
  `character_escapes_unicode` flag (on by default): print/1 writes `'\u0001'` where writeq/1 writes
  `'\x1\'`. The differential runs print/1's flags with it, and with portray/1 undefined the
  writer never calls Prolog; DEFINED, `callPortray` refused (`NotPortedError`: the meta-call, V9)
  until group F (D-0123), which ports it — `PL_call_predicate` on `user:portray/1`, the nesting
  limit (`enterPortray`, `resource_error(portray_nesting)`), the current output the write's stream,
  the bindings undone (`saveWakeup`/`restoreWakeup`) — never on a variable (upstream does not ask
  portray/1 about one).
* **Ported AS IS until the 2026-10-11 sync, two upstream defects (docs/upstream_reports.md #11,
  #12; fixed upstream in `765ef01` and `b0eadba`, and the kernel follows the fixes — see "The
  2026-10-11 sync"). As they were:**
  (#11) a single-byte atom's characters are read as C's signed `char` — `writeText`'s
  `PutOpenToken(s[0])`, so `dynamic é` is written `dynamicé`, and `atomType`'s
  `code_requires_quoted(*s)` (with the first character never tested), so `quote_non_ascii(true)`
  — write_canonical/1's — leaves `aé` unquoted; the kernel passes the same value
  (`_signed_char`); (#12) `bracketPairAtom` takes ASCII pairs too, so `'[]'(a)` is written `[a]`
  and `'()'(a)` `(a)`. Both pinned, and a mutant fixing either is caught.
* **DIVERGES:** a level of the stack holds its terms themselves, where upstream holds term
  references in a foreign frame per level (no garbage collector moves a kernel term); the stack is
  a frame pool in the options, reused; the token layer takes the stream and the flags where
  upstream takes the options; a variable is written `_<key>` (upstream: `_<stack offset>`; no test
  compares the number — the differential renames both sides' variables by first occurrence); an
  integer is written by `~d`'s rule directly (the hot path: DIVERGES, pl-write.jl `writeNumber`;
  another `integer_format` goes to `do_format`, WR2); a compound whose head is no symbol (the kernel's `$expr/n`) is written
  `'$expr'(Child, …)`; the write module's `var_prefix` is read since S13VP1; no stream lock or acquire/release.
* **Refused, explicitly (`NotPortedError`):** a float (`format_float`, R1e's floats — the rest of
  R1e; written since R1e (floats)); a CYCLIC term (decision 4a: `PL_factorize_term`'s `@(Template, Substitutions)`;
  written so since group F, D-0123 — `scan_shared`, `reverse_factor_pointers`, `link_shared` with
  pl-wam.c's `TrailAssignment`, `restore_shared_functors`, `reunify_acyclic_substitutions`), tested
  first, so no write walks a cycle — `X = f(X)`, a cycle through two lists, a cyclic exception
  ball (V5d); with `cycles(false)` the domain error, as upstream; user:portray/1 defined (above;
  called since group F, D-0123); a grounded value SWI has no type for.
* **DIVERGES (WR2, src/os/pl-text.jl:62 `_get_text_write`, PL_get_text's `case_write`):** the stream layer
  writes UTF-8 only (ENC1 refusals in src/os/pl-stream.jl), so the `CVT_WRITE*` text is written as UTF-8
  and returned as a non-canonical `PL_chars_t` (as an atom's text is); upstream tries ISO Latin-1, then
  `ENC_WCHAR` (`ENC_UTF8` only under `REP_UTF8`): the code points are the same, a representation-only
  difference. The numbervars frame is also ended on an `NV_ERROR`, where upstream's `goto error` skips it.
  No src/ caller passes `CVT_WRITE*` at the pin and swipl cannot answer `PL_get_text`: the rows of
  test/core_text/test_wr2_swipl.jl compare it with the Prolog equivalents swipl computes (equivalent-based
  rows, each kind's evaluated goal named in the test header). The flag-to-option mapping, at the pin
  (swipl-devel 18168e629eab): src/os/pl-text.c:372-373 `CVT_WRITEQ` -> `PL_WRT_QUOTED|PL_WRT_NUMBERVARS`;
  :374-377 `CVT_WRITE_CANONICAL` -> `PL_WRT_QUOTED|PL_WRT_QUOTE_NON_ASCII|PL_WRT_IGNOREOPS|PL_WRT_VARNAMES|
  PL_WRT_NODOTINATOM|PL_WRT_BRACETERMS`; :378-379 `CVT_WRITE` -> `PL_WRT_NUMBERVARS`; :382-389
  `BEGIN_NUMBERVARS(true)` and `numberVars` with `'$VAR'/1`, `AV_SKIP`, `singletons = PL_is_acyclic(l)`,
  `numbered_check = false`. The equivalents are `write/1` (src/pl-write.c:3145), `writeq/1` (:3155) and
  `write_canonical/1` (:3177-3194: the same numbering, the same flags plus `PL_WRT_PATTERN_SYNTAX_SOLO`).
* **DIVERGES (WR2, owner ENC1): no non-ASCII `CVT_WRITE_CANONICAL` row.** The only oracle for the flag is
  `write_canonical/1`, which differs from the C flags by `PL_WRT_PATTERN_SYNTAX_SOLO` (src/pl-write.c:3192)
  and writes over the stream's own encoding, while `case_write` negotiates ISO Latin-1 then `ENC_WCHAR`
  (src/os/pl-text.c:363-370); the kernel's stream layer is UTF-8 only until ENC1, so test_wr2_swipl.jl
  holds ASCII canonical rows only (non-ASCII text is covered for `CVT_WRITE`/`CVT_WRITEQ`). ENC1 owns the
  row when the stream layer takes encodings.
* **NOT PORTED (the rest of R1e):** `format_float` and the float differential (since R1e (floats):
  ported); write/1,
  writeq/1, print/1, write_canonical/1, writeln/1, write_term/2,3 with `PL_scan_options` and their
  options (`max_depth`, `max_text`, `spacing`, `variable_names`, `portray_goal`, …), nl/0,1, the
  stream table's current output (decision 2a), `numbervars_frame`, read_term_from_atom/3. Never:
  attributed variables, dicts, blobs other than reserved symbols.
* **Gates:** test/core_text/test_write_swipl.jl (new): every term written FIVE ways —
  term_to_atom/2, term_string/2 (through the query API), and `PL_write_term` with writeq/1's,
  print/1's and write/1's flags — against swipl's own predicates, on a hand corpus of 252 texts
  (operators of every type and priority, prefix operators before numbers, brackets and symbols,
  operator atoms as arguments, quoting and escapes, Latin-1, wide and combining characters,
  `'$VAR'` in and out of the tagged range, lists, `{}`, bracket pairs, rationals, big integers,
  strings) and 3,000 random terms built on both sides from one encoding; user operators in three
  databases (postfix, prefix-and-infix, the block operators `[]` and `{}` as postfix, prefix and
  infix); WRITE_TERM's FLAGS through `PL_write_term` — twelve sets (ignore_ops, dotlists,
  no_lists, brace_terms(false), portable, quote_non_ascii, pattern_syntax_solo,
  back_quotes(string), character_escapes(false), character_escapes_unicode(false), and two
  without quoting) against `write_term/2` with the options that give them, on the corpus and on
  1,000 random terms; the variable naming; the two defects pinned; the refusals; `$expr`; depth
  (100,000 levels, a 100,000-element list, 100,000 prefix and infix operators). swipl's boot-file
  operator `$` (R2) is removed in the driver, so both sides write with pl-op.c's table.
* **Mutation-proved — 65 of 67 caught at verdict level, TARGETED (each mutant against its own
  texts, against a green baseline of all 67 targets), two equivalent with reach proven:**
  needSpace's every rule (the sign, `(`, `{` and symbol after a prefix op — `(` shown after a
  prefix block's `]`, punctuation — the infix `(` exit, identifier and symbol pairs, the `C_*`
  bits cleared); putQuoted (the quote raw, hex case, `\u` padding, width-0 characters); #11 and #12
  each FIXED (caught: the pins hold); bracket pairs off; atomType's `{}`, `/*`, `.`; combining
  marks; strings' quote and back_quotes(string); `separate_number`; a rational's `lastc`;
  `'$VAR'` letters, modulus, `S_`, the tagged range, quoting, `?x`; operator atoms as arguments;
  `{Term}`; the priorities of prefix, fx, xfx/yfx right, xfx/xfy left, xf arguments; the space
  after an alphanumeric infix op (shown before `-1` and `(`); `C_INFIX_OP`, `C_PREFIX_OP` (shown
  before `{`), the sign only for `-`; postfix `{}` blocks, block operators, prefix blocks; list
  tail, first element and compound arguments at 999; dotlists (`.`, the end, the parentheses),
  no_lists, ignore_ops, portable's comma, brace_terms(false), pattern_syntax_solo,
  quote_non_ascii, character_escapes(false) and its doubled quote; portray/1 defined and never
  for a variable; the variable's `_`; `$expr`; term_string/2's string; the frame pool; `[]`; a big
  negative integer's space. EQUIVALENT: `{Term}` written by the bracket-pair branch when its own
  is removed (`{` `}` is an `f_paren_close` pair, written the same); an infix block operator's
  block at 999 (a block is a list or `{…}`, never an operator term, so its priority cannot show).
  First run: three survivors had targets without the distinguishing input, two patterns did not
  match — fixed and rerun. Driver, mutants and logs: the workspace's
  docs/research/logickernel-step-memos/R1e_mutation/.
* **Bench** (QUIET before and after): a new case, `term_to_atom write clause` — R1d's clause term
  written back: 56.5 µs against swipl's 17.7 µs (3.19×; 153 allocations); R1d's read is 3.40×.
  HALF the time is `is_acyclic` (pl-prims.jl `ph_acyclic_mark`'s `IdDict`), not the writer —
  upstream marks in place; a candidate for later.

**R1d — the parser: BUILT (2026-10-07)** (port_inventory row R1, its split; src/pl-read.jl,
src/os/pl-text.jl and src/os/pl-codelist.jl NEW, pl-write.jl, pl-incl.jl, SWI-Prolog.jl,
pl-ext.jl). Decided by the user, 2026-10-07: SWI-7's default syntax only, refused constructs an
explicit error, term positions refused until needed.
* **Ported (pl-read.c 4094–6630, 7140–7444):** the TERM STACK (`alloc_term`, `term_av`,
  `truncate_term_stack`, `init_term_stack`), `readValHandle`, `build_term`; the OPERATOR QUEUES
  (`op_entry`, `out_entry`, `queue_side_op`, `side_op`, `side_p0`, `queue_out_op`, `out_op`,
  `op_name`, `build_op_term` with BLOCK operators, `isOp`, `modify_op`, `bad_operator`,
  `can_reduce`, `must_reduce`, `reduce_one_op`, `reduce_op`, `is_name_token`, `name_token`,
  `prepare_op`, `finish_block_op`, `stop_matches_codepoint`); `complex_term`, the state machine,
  its labels as upstream's (`@label`/`@goto`), its suspended levels a vector of `pframe`s — no Julia
  stack in proportion to the nesting (test_read.pl's 20,000-deep units); `simple_term`,
  `start_pframe`, `resume_pframe`, the list, bracket (with Unicode pairs: `⟨a⟩` is `'⟨⟩'(a)`) and
  compound readers (`f()` is a compound with no arguments); `read_term` and
  `bind_variable_names`; `atom_to_term` and the predicates `atom_to_term/3`, `term_to_atom/2`,
  `term_string/2` (read direction), registered as `PL_predicates_from_read` between `trace` and
  `op`, as `initBuildIns` orders them; pl-read.c's classifiers `f_is_prolog_*`,
  `f_is_pattern_syntax`, `f_paren_close`; pl-write.c's quoting rules the parser asks of a quoted
  name (`atomType`, `unquoted_text`, `unquoted_atomW`, `unquoted_atom`, `wr_is_symbol`,
  `wr_is_solo`, `code_requires_quoted`); pl-text.c `PL_get_text` (atom, string, integer, rational,
  code and character lists, `[]` as the empty list) and `Sopen_text`; pl-codelist.c
  `codes_or_chars_to_buffer`; pl-incl.h `CVT_status`, `CVT_result`; SWI-Prolog.h's `CVT_*`,
  `PL_ATOM`, `PL_STRING`, `PL_WRT_QUOTE_NON_ASCII`, `PL_WRT_PATTERN_SYNTAX_SOLO`.
* **The variables' order is swipl's.** swipl orders unbound variables by address, and a read
  variable gets its cell where `readValHandle` places it — so `f(A,g(B))` gives `B @< A`. The
  kernel makes each variable's key there (a new term reference, whose fresh key IS the variable),
  so its `var_key` order is the same; the differential compares the order of every term it reads.
* **Fixed, an R1c defect:** swipl's `quasi_quotations` flag is ON by default; R1c had it off, so
  `a||b` read silently where swipl raises `end_of_file_in_quasi_quotation`. Now `raw_read2` reads a
  quasi-quotation's raw text from `||` (`raw_read_quasi_quotation`, and `0'||`), and `get_token`
  makes `{|` `TK_QQ_OPEN` and `||` `TK_QQ_BAR` — `[|` and `{ |` too, by upstream's fallthrough;
  `[|a]` is `double_bar_outside_quasiquotation`, as swipl's. pl-write.jl's `atomType` (uncommitted
  from the previous session) took the text atom `'[]'` as `AT_SPECIAL`; upstream compares the ATOM
  with `ATOM_nil`, SWI-7's reserved `[]`, so `'[]'` is quoted (writeq('[]') writes `'[]'`).
* **Fixed, found by SWI's `read_deep` units on the alternative term types:** the term layer's `is_ground_walk` — the interface's default `is_ground`, which an implementation without a cached bit uses — recursed, so `resolve_term` overflowed the Julia stack on an answer 80,000 levels deep (`f([{-…}])`); it walks an agenda now (typed by `term_type`, JET-clean on the manifest's types; a 200,000-deep term checked). The reference type caches the bit and never walked.
* **Fixed, the warm lane (tools/warm.sh):** `send` held no lock, so two senders raced on the daemon's input and verdict. MEASURED: a probe sent during the preflight made its test_read_term_swipl.jl step pass with an EMPTY log — the run never made. `_send` now holds `flock` for ONE snippet; proved both ways (without it, two concurrent sends lose one run; with it, each gets its own output). (A first version held it until the process exited, and deadlocked the preflight's own rerun, which sends from a subshell: corrected in the next commit, R1e's first item.)
* **Ported AS IS until the 2026-10-11 sync, an upstream defect (docs/upstream_reports.md #10;
  fixed upstream in `abdcf74`: the argument is the character itself now). As it was:** the argument
  of `end_of_file_in_quoted(Quote)` is made with `PL_CHARS` (ISO Latin-1) from the quote's UTF-8, so
  `«x` raises `end_of_file_in_quoted('Â«')`; `makeErrorTerm` does the same. The other text caller, `escape_char`'s undefined escape, passes the code
  point's LOW BYTE (`(char)c`): `\Ω` raises `undefined_char_escape('©')`, `\∀` an empty atom — ported
  as is too (R1d had passed UTF-8 there, turning `\é` into `'Ã©'`: FIXED in R1e's first commit).
* **DIVERGES:** the term stack holds the terms themselves (immutable values) with a tag each — a
  plain value, an unbound cell, or a variable record — where upstream holds term references; a
  list is built when it ends from the elements kept in its frame (each made a value where upstream
  places it), where upstream extends it cell by cell through a tail reference; `op_entry` and
  `cterm_state` are copied where upstream copies the struct; an operator's block is the term
  itself; `read_data` carries the database (`gd`); `bad_operator` moves the position past the
  operator's name by its UTF-8 length (upstream: its stored text's, Latin-1 for an atom with no
  wide character — the same for every ASCII name); `bind_variable_names` builds the list and
  unifies it once; an atom's or a string's text is UTF-8 in `PL_chars_t`, where upstream's is
  Latin-1 or `wchar_t`.
* **Refused, explicitly (`NotPortedError`):** a blob (`<type>(…)`, read only with the blob option), a
  quasi-quotation (`{|Syntax||Text|}`) — at `start_pframe`, where swipl raises a syntax error
  inside one (pinned); a dict (`Tag{…}`, `-{a}`, `X{…}`) is read since RDDICT (`read_dict_start`; section RDDICT); term-to-text
  (`term_to_atom(+T, -A)`, `term_string(+T, -S)`: `PL_write_term`, R1e) and a float's text
  (`PL_get_text`'s `format_float`, R1e) — both ported since, R1e's core and R1e (floats).
* **NOT PORTED:** read_term/2,3 and read_clause/3 (a stream argument: the stream table, R2),
  read_term_from_atom/3 (its options need `PL_scan_options`, which write_term/2,3 needs too: R1e),
  so `bind_variables`, `check_singletons`, `instantiate_template` (their options) and
  `parse_quasi_quotations` (none is ever collected); term positions; atom locks (`Unlock`,
  `rd->locked`: no atom GC); `$code_class/2`, `$is_named_var/1`, `$qq_open/2`; `PL_get_text`'s
  `CVT_VARIABLE`, `CVT_VARNOFAIL` (`CVT_WRITE*`: ported since WR2). `$` is no operator: swipl's `op(1, fx, $)` comes
  from boot/topvars.pl (R1b noted it, as boot/init.pl's), which the kernel does not load until R2
  — never a misread: without it a `$` that takes an operand is two operands in a row (pinned).
* **Gates:** test/core_text/test_read_term_swipl.jl (new): `term_to_atom/2` against swipl on a
  hand corpus of 270 texts, on 2,624 random token-soup texts (mostly syntax errors: each
  ball compared whole, `string(Text, CharNo)` included), on 1,500 random operator terms swipl
  writes with writeq/1, and with user operators (infix-and-postfix, prefix-and-infix, the block
  operators `[]` and `{}` as postfix and as prefix) — each term compared exactly (atoms by their codes, variables by first
  occurrence) WITH ITS VARIABLES' ORDER; `term_to_atom/2` and `term_string/2` on every text a term
  holds and their errors; `atom_to_term/3`'s bindings and errors; the refusals; the variables'
  order probed for `f(A,g(B),_,h(_C))`; `unquoted_atom`. test/core_text/test_syntax.jl (new, SWI's
  `syntax` and `iso_op_table_6` units, 47 assertions: operators, quoting, escapes, bases, the
  blob-notation errors) and test/core_text/test_read.jl (new, SWI's `read_op` — block operators —
  `read_numbers` and `read_deep`: terms nested 20,000 deep) and test/core_text/test_op.jl (new,
  SWI's `op_syntax` units over 84 user operators). All on the three term types.
* **Mutation-proved — 31 of 32 caught at verdict level (exit 1 each), one equivalent:** ISO off (maxpri not raised); `xfx`'s left, `xfy`'s right, `yfx`'s left and `fy`'s right priority each off by one; `must_reduce` without its `fy 2 yf` case; a prefix operator never taken as an atom; an infix operator never as postfix; arguments placed right to left (the variables' order); `|` in a list taken as `,`; no `list_rest`; `{Term}` without its `'{}'`; `f()` not read; a dict read as a compound; raw `||` not detected; `{|` not `TK_QQ_OPEN`; `[|` without upstream's fallthrough; a quoted name always an operator; `bad_operator` without its offset; no `punct(Op, Next)`; a block operator's operands not shifted; the error argument UTF-8 instead of Latin-1 (#10); `nocode` and `nochar` swapped; a wide list not retried; no type check of the bindings; a lone variable not placed; raw `0'||` not read; `|` as an operand; `)` starting a term; `alloc_term` reusing a stale tag; every `_` one variable. Two first SURVIVED the file each was assigned to — the block shift (test_read.jl uses a block only as an atom-like prefix with no operand) and the stale tag (it shows only after a PREFIX block operator) — and are caught by the differential, the second after adding prefix block operators to it. EQUIVALENT: `bind_variable_names` taking `_` (a `_` is a variable record only under the `variables(V)` option, which nothing sets). Driver and logs: the workspace's docs/research/logickernel-step-memos/R1d_mutation/.
* **Bench** (a freshly restarted daemon, after the mutants; QUIET before and after): a new case, `term_to_atom clause` — one clause's text (operators of several kinds and priorities, a list with a tail, a string, brackets) read through the query API — 47–55 µs against swipl's 14–18 µs (3.32×), 354 allocations (17,848 bytes) a read: the term stack's entries, a frame and its copies per construct, the terms built. The run-time allocations unchanged (nreverse 2941, compare/3 body 7000, unify inline 10000, derive 527, qsort 2733, poly_10 188268), the compile cases too (1648, 3168 bytes). Ratios to swipl: nreverse 12.50×, derive 6.95×, qsort 8.05×, poly_10 7.64×.

**R1c — the scanner: BUILT (2026-10-07)** (port_inventory row R1, its split; src/pl-read.jl,
src/pl-umap.jl, src/os/pl-utf8.jl, src/os/pl-ctype.jl, src/os/pl-string.jl, src/os/pl-stream.jl,
src/pl-write.jl NEW; pl-incl.jl, pl-global.jl, pl-modul.jl, pl-prims.jl, pl-gmp.jl, pl-arith.jl,
SWI-Prolog.jl; tools/gen_umap.jl). Decided by the user, 2026-10-07: the IOSTREAM subset over a
Julia IO, UTF-8, with memory streams and the position record; SWI-7's default syntax only, refused
constructs an explicit error.
* **Ported:** the STREAM LAYER (pl-stream.c): upstream's buffer discipline with the undo area
  (`S__setbuf`, `S__fillbuf`, `S__flushbuf`, `Snpgetc`), characters in the stream's encoding
  (`Sgetcode`, `Speekcode`, `Sputcode`, `Sungetc`, `Scanrepresent`, `reperror`), the position
  record (`IOPOS`, `Supdatepos` with ANSI escape sequences and display widths), the error flags,
  memory files (`Sopenmem`), string streams (`Sopen_string`); UTF-8 (pl-utf8.c/h); the ASCII
  character types and the `is*` macros (pl-ctype.c/h); `digitValue` (pl-string.c); the UNICODE MAP
  (pl-umap.c: both maps, the classes, the decimal runs, the paired brackets and quotes) — its
  tables GENERATED from pl-umap.c by tools/gen_umap.jl, byte for byte; the SCANNER (pl-read.c):
  the classifiers (`PlBlankW` … `PlInvalidW`, `PL_wcwidth`, `decimal_weight`), the read buffer,
  `raw_read2`/`raw_read`, the syntax errors with their location (`string(Text, CharNo)`,
  `file(…)`), numbers (`str_number` with `scan_decimal`, `scan_number`, `special_float`,
  `to_double` through the C library's `strtod`), `escape_char`, `get_string`, the Unicode quote
  pairs, the variable table (`lookupVariable`: moved here from R1d, as `get_token` calls it),
  `get_token`; `make_nan` and `NaN_value` (pl-write.c); `atom_number/2` (pl-prims.c, registered
  between `unifiable` and `throw`); `ar_rdiv_mpz`, `PL_nan`; `clearNumber`; the module syntax
  flags (`M_CHARESCAPE | DBLQ_STRING | BQ_CODES`, SWI-7's) set when a module is created.
* **Fixed, found by the differentials:** a stored float that is a NaN is now the canonical
  `1.5NaN`, as upstream's `put_double` stores every NaN (`atom_number('-1.5NaN', X)`: swipl's NaN
  is positive); `const_nan`'s DIVERGES, whose reason ("no number reader yet") R1c removed, now
  says why it stays a constant, and a test ties it to `str_number`'s bits. Caught by the first
  preflight: JET's package analysis found `UTF8_MALFORMED_REPLACEMENT` a `UInt16` literal (`0xfffd`),
  so a malformed UTF-8 sequence would have raised a `MethodError` in `Sgetcode` — the character
  constants are `Int` now, and malformed input is tested, each case as swipl reads it from a file
  (a truncated sequence gives two U+FFFD: `Sungetc` pushes EOF back as `0xff`, upstream and here);
  the global-state lint found the tables `Vector`s — the map's pages and indexes are Strings now,
  the small tables tuples.
* **DIVERGES:** a C pointer into a buffer is an index into a byte vector (the streams, the read
  buffer, every scanner function, which return the moved index); a stream's function table is an
  enum over three function sets and a typed handle; `Sopen_julia_io` in place of the OS file
  functions; a text stream takes `LD->encoding` (`initEncoding`, UTF-8 at the start, not the locale's); the read buffer is zeroed
  (`clearBuffer`) and, until the 2026-10-11 sync, `pl_atom_number2_va` had one more end test
  (docs/upstream_reports.md #8 and #9, fixed upstream in `5f50eb2` and `baf5745`); an atom holds the
  character 0 (NUL-ATOM-1: written `C0 80` in the term interface's `Symbol`); the `swi_backslash_newline` warning is not printed
  (no message system); `nan15()` is a constant.
* **NOT PORTED (explicit errors where reachable):** ENC_ANSI, UTF-16 and wchar encodings (UTF-8
  only); a non-file, non-string stream's error location (it names a stream: the stream table, R2;
  `comments(C)` and reading past the end of a stream that raises it are RD2a's); blobs,
  the NFC and non-ASCII atom policies, `dot_in_atom`, `char_conversion/2` (SWI-7's defaults: off);
  the case tables of pl-umap.c; the parser (R1d). CORRECTED in R1d: R1c listed quasi-quotations
  here as off by default — swipl's `quasi_quotations` flag is ON, and R1d detects them (`||`, `{|`).
* **Gates:** test/core_lang/test_read_swipl.jl (new): `atom_number/2` on every number syntax and
  400 generated texts, each outcome (the number to the bit, `fails`, the error) as swipl's;
  `raw_read` against `'$raw_read'/2`; raw syntax errors with their `string(Text, CharNo)` against
  `term_to_atom/2`; escapes; tokens (`[]` and `'[]'`, `{}`, strings, `0'c`, `1r3`, `-1` and `- 1`).
  test/files/test_stream_swipl.jl (new): memory and string streams, peek and push-back, a Julia
  IO, and the position record against swipl's `stream_position_data/3` on `open_string/2` (which
  keeps Latin-1 text Latin-1) over 315 texts. test/charset/test_umap_swipl.jl (new): the tables are
  pl-umap.c's; every code point's 20 classes, width and bracket and quote mates as swipl's
  `code_type/2`. test_type_discipline.jl: the TERM-TYPE RULE as a gate (a method that builds terms
  binds `T` from `Type{T}` or an invariant parametric type, never from a term argument — it broke
  the alternative term types three times, last in R1b), with a fixture; and the `strtod` `ccall`
  allowlisted. port_check: a generated first upstream with no copyright notice is checked against
  the file's other upstreams (its generator), with a fixture.
* **Mutation-proved — 23 of 23 caught at verdict level (exit 1 each):** rationals not read; `\n` read as `\r`; digit groups not skipped; a tab advancing one column; ANSI escapes counted; `get_byte` not counting bytes; a constant map page's byte; every pair an opener; nested comments not counted; `[]` read as the text atom; the read buffer not zeroed; a stored NaN not canonical; `pl_atom_number2_va`'s extra end test dropped; an atom holding character 0 accepted; `isBlankW` blind to non-ASCII layout; `Speekcode` not restoring the buffer; a string stream's end needing a full stop; the R1b defect planted back (the gate); the gate blind to a `Union`; UTF-8 continuation bits dropped; `-1.0Inf` read as `+Inf`; a malformed UTF-8 start not replaced; a map entry's high byte dropped. Two gaps were closed before the run: a full stop before a non-ASCII blank, and a string stream's text without one. Not mutated, as equivalent: `decimal_weight`'s `code > *m + 10` (upstream's bound; valid digits are `*m..*m+9`, so `+ 9` answers the same).
* **Bench** (a freshly restarted daemon; the machine quiet before and after): the run-time allocations unchanged (nreverse 2941, compare/3 body 7000, derive 527, qsort 2733, poly_10 188268) and the compile cases as R1b left them (1648, 3168 bytes), measured before the tables
  became Strings and tuples, which no bench case reaches; `variant_sha1` one allocation (32 bytes) fewer than R1b's run, which no R1c change touches: noted, not traced. Ratios to swipl: nreverse 12.55×, derive 6.29×, qsort 7.75×, poly_10 7.20×.

**R1b — the operator tables: BUILT (2026-10-07)** (port_inventory row R1, its split; src/pl-op.jl
NEW, pl-fli.jl, pl-error.jl, pl-incl.jl, pl-modul.jl, pl-global.jl, pl-ext.jl). Decided by the user,
2026-10-07: R1's split, R1b first.
* **Ported (pl-op.c):** SWI's default operator table in the `system` module, with `.` (yfx 100) and
  `:=` (xfx 800) as SWI-7 adds them (`initOperators`, at the end of the database's set-up, as
  setup:164 runs it); `defOperator` (`,` and `|` protected as upstream); `visibleOperator`,
  `currentOperator`, `maxOp`, `scanPriorityOperator`, `priorityOperator`; `op/3`, registered after
  `trace`'s table as `initBuildIns` orders it; `addOpToBuffer`, `addOpsFromTable`,
  `scanVisibleOperators`, what `current_op/3` enumerates.
* **Ported for it:** `PL_get_atom`, `PL_get_integer`, `PL_get_list`, `PL_get_nil`, `PL_is_list`,
  `PL_strip_module` (pl-fli.c); `PL_get_atom_ex`, `PL_get_integer_ex`, `PL_get_list_ex`,
  `PL_get_nil_ex`, and `ERR_PERMISSION` (pl-error.c).
* **DIVERGES:** a module's table is created with it, keyed by the name's `sym_key`, each entry
  upstream's `operator` record as a tuple with its key atom; `MODULE_parse` is `user` (no source
  being loaded until R1f); the table's iteration order is the Dict's, so an enumeration is compared
  as a set: its order differs, and with it which answer leaves no choice point (D-0157 item 2). No
  row asserts the last answer's determinism of a multi-answer enumeration unless the order is pinned.
* **NOT PORTED:** the thread-local table (no threads). `current_op/3` and `$local_op/3` were not ported
  here (non-deterministic: V9); since NF3 they are (below, "Non-deterministic built-ins"). test_op.pl's
  units need `current_op/3` and the reader (R1d).
* **Gates:** test/core_lang/test_op_swipl.jl (new): the 66 operators visible from `user` against
  swipl's `current_op/3` — the one difference `$` (fx 1), which boot/init.pl defines (Prolog, R2);
  `currentOperator` and `priorityOperator` by kind; 22 `op/3` goals with swipl's outcomes (errors,
  `system:foo` protected, `[]` and lists, `|` and `,`), live and pinned; a cancelled infix `+` in
  `user` hiding `system`'s while the prefix kind stays visible.
* **Bench** (a freshly restarted daemon; the first run NOT QUIET, so rerun; the second quiet before
  and after): the run-time allocations unchanged — nreverse 2941, compare/3 body 7000, derive 527,
  qsort 2733, poly_10 188268. compileClause fact and rule each 48 bytes more (1648, 3168), the same
  allocation counts (24, 40): `module_t`'s new field is 8 bytes in every `compileInfo`, which holds
  its module inline, and takes it from 392 to 400 bytes — past the GC's 400-byte size class, to the
  448-byte one (measured: R1a's tree 1600 and 3120 in a cold process, this tree 1648 and 3168; with
  `initOperators!` a no-op, still 3168). Ratios to swipl: nreverse 12.77×, derive 6.33×, qsort
  7.04×, poly_10 7.20×.
* **Mutation-proved — 11 of 11 caught at verdict level (exit 1 each):** `,` unprotected; `|` at
  priority 0 refused; the supers ignored; an inherited kind taken from the module's own record; a
  cancelled operator current; `maxOp` counting a kind twice; `system`'s operators unprotected; -1
  accepted in `user`; a partial list accepted; `.` missing from the defaults; `PL_get_integer`
  without the `int` range. Not mutated, as unreachable here: `defOperator`'s "already inherited"
  early return — -1 is refused in `user`, and `system` is protected, the only modules.

**R1a — an atom's text: BUILT (2026-10-07)** (port_inventory row R1, its first item, as decided
since Q-AR7; src/term_interface.jl, default_term.jl, pl-fli.jl, pl-arith.jl).
* **The interface:** `sym_text(t) -> String`, the TEXT of a symbol, in the Prolog layer — `"[]"`
  for SWI-7's `[]` and for the text atom `'[]'` alike: they differ by their blob type, not their
  text (Q-AR7). Implemented by the reference type and by the test-only `AltTerm`, and
  conformance-tested on the three implementations (test/core_lang/term_interface_testlib.jl): the
  empty atom, `[|]`, a space, an astral code point, `é`.
* **Ported:** `charCode` (pl-fli.c): a text atom of one character gives its code, `[]` -1; and
  `arithChar`'s atom branch through it (pl-arith.c), so `X is [a]` answers — the refusal Q-AR7 left
  until R1 is gone.
* **DIVERGES:** `charCode` reads the atom's text as UTF-8: one code point gives its code, where
  upstream reads a one-byte ISO-Latin-1 atom or a one-`wchar_t` UCS atom — the same characters.
* **Gates:** the conformance block on three implementations; test/core_lang/test_arith_swipl.jl
  pins `[a]` 97, `['é']` 233, `['\U0001D11E']` 119070 and `type_error(character, X)` for `ab`,
  `'[]'`, `[]`, `''` and `"a"`, as swipl 10.1.16 answers (probed 2026-10-07).
* **Mutation-proved — 4 of 4 caught at verdict level (exit 1 each):** `[]` given another text;
  `charCode` taking a longer atom's first character, or counting bytes not characters; `arithChar`
  ignoring an atom. Not mutated, as EQUIVALENT: `charCode`'s test for a reserved symbol — no
  reserved symbol has a one-character name, so its length test already gives -1.

**V5c — the module path: BUILT (2026-10-07)** (port_inventory row V5, its split; src/pl-modul.jl,
pl-proc.jl, pl-wam.jl, pl-comp.jl, pl-fli.jl, pl-error.jl, pl-global.jl, pl-incl.jl,
pl-supervisor.jl). As decided since Q-A — upstream's minimum — and by the user, 2026-10-07: (1) a
definition's module is an INDEX into the database's module VECTOR; (2) `user` and `system` only,
`system` the super module of `user`, other names refused until R2 (MOD1 lifted this: any name creates its module); (3) `Module:Goal` in a body
refused until V9; (4) MQ6 with the real built-ins. Research: the workspace's
`docs/research/logickernel-step-memos/V5c_memo.md`.
* **Ported:**
  * The module table, as `initModules` builds it: `system` (a system module, `unknown` = `error`),
    then `user`, its super `system` (`_lookupModule`, `lookupModule`, `isCurrentModule`).
  * A call from `user` reaches a `system` built-in through `autoImport`, which LINKS the super's
    definition into `user`'s procedure; `trapUndefined` (no autoloader) installs `S_UNDEF` when none
    is found; `getProcDefinedDefinition` where upstream calls it (`PL_open_query`, `I_LCALL`,
    `S_VIRGIN`); `getUnknownModule` inherits through the supers.
  * `unify_definition` and `unify_functor`: an error's context reads `system:compare/3`, as swipl's;
    a `user` predicate stays `p/2`; `GP_HIDESYSTEM` for the static procedure's PI.
  * `PL_strip_module_ex`, `stripModule`, `stripModuleName`: `assert_term` strips `Module:` off the
    clause and the head; a module that is no atom raises `type_error(module, M)`, a variable
    `instantiation_error`, a cyclic chain `type_error(acyclic_term, …)`.
* **DIVERGES:** a definition's module is its index (`module_`; `module` is a Julia keyword), where
  upstream holds a pointer: a module record holds its definitions, and Julia cannot declare
  mutually recursive struct types — an index is as cheap to follow (user, 2026-10-07). A module's
  super modules are indices too. The context module is always `user` (no frame keeps one: every
  clause is `user`'s until R2's `module/2`).
* **NOT PORTED:** any module but `system` and `user` (`NotPortedError`, until R2); `$`-modules;
  `Module:Goal` in a body (V9); the context module of a transparent predicate; the autoloader; a
  module's syntax flags, public table and class; `SM_NOCREATE`. (`unify_definition`'s bound-head
  branch came with D1, for clause/3 by reference.)
* **The interims it ended, each pinned to fail when it did:** assert/1 from a clause (now through
  `autoImport`); `rational/1` and `string/1` as body calls (test_typetests_swipl.jl's body row is
  swipl's); `Module:Clause` refused (now stripped; an unknown module is refused, R2); MQ6's stand-in
  facts (the real built-ins answer the seven cases); and every differential's stripping of swipl's
  `system:` (test_builtins_swipl.jl, test_head_unify_swipl.jl, test_assert_swipl.jl,
  test_arith_swipl.jl, test_exceptions_swipl.jl compare the qualified contexts).
* **Gates:**
  * test/core_lang/test_module_path.jl (new): the table, the index, `autoImport` (linking, a defined
    procedure kept, `P_AUTOLOAD`), `trapUndefined`'s `S_UNDEF`, `unify_definition`'s qualification,
    `PL_strip_module_ex`'s cases.
  * test/db/test_assert_swipl.jl: assert/1 back in the program, from clauses; `user:uf`,
    `(user:uh :- true)`, `1:x` and `_:x` against swipl; the refusal of `mm:foo` names R2.
  * test/foreign/test_builtins_swipl.jl: 600 goals × 3 modes with the qualified contexts (all 119
    of swipl's errors qualified, the kernel's identical); the non-ISO first users from a clause body.
  * test/core_lang/test_rules_swipl.jl: MQ6's seven cases with the real built-ins, the distance read
    from the answer as swipl's.
* **The call-path AllocCheck gate, changed:** `I_LCALL` now resolves an undefined predicate
  (`getProcDefinedDefinition`, as upstream's `I_LCALL` does), and that cold path allocates
  (`trapUndefined` installs `S_UNDEF` with a fresh table; `autoImport` may create a procedure). It
  runs once per predicate, at its first call, so the gate (test/static_analysis_body.jl) no longer
  counts sites whose backtrace passes through `getProcDefinedDefinition`; every other site in the
  call path's spans still counts, and the gate asserts the exemption matches real sites.
  Mutation-proved at verdict level: an allocation planted in `I_LCALL` outside the exemption is
  caught, and an exemption that swallows every site is caught.
* **Bench** (a freshly restarted daemon; quiet before and after): the run-time allocations unchanged
  (nreverse 2941, compare/3 body 7000, derive 527, qsort 2733, poly_10 188268); compileClause rule
  40 allocations, 3120 bytes (+32: the definition's `module_`); nreverse 12.02×, derive 6.91×,
  qsort 7.93×, poly_10 8.22×.
* **Mutation-proved — 12 of 12 caught at verdict level (exit 1 each):** `user` without its super;
  `autoImport` not linking; `S_VIRGIN` not resolving; `trapUndefined` without `S_UNDEF`;
  `unify_definition` never qualifying, ignoring `GP_HIDESYSTEM`, or qualifying its own module; a
  module that is no atom accepted; the outermost qualifier winning; `inheritUnknown` ignoring the
  supers; every definition `system`'s; a defined procedure imported over. NOT mutated, as
  EQUIVALENT here: the `getProcDefinedDefinition` of `PL_open_query` and `I_LCALL` — an unresolved
  definition's code is `S_VIRGIN`, which resolves it; ported as upstream calls it.

**V5d — throw/1, cyclic balls, the stack limit's error and the spare: BUILT (2026-10-07)**
(port_inventory row V5, its split; src/pl-alloc.jl, pl-fli.jl, pl-setup.jl, pl-gc.jl, pl-wam.jl,
pl-prims.jl, pl-error.jl, pl-global.jl, pl-incl.jl). As decided since Q-B and Q-D, and by the user,
2026-10-07: (0) V5d before V5c; (1) a cyclic ball keeps its cycles; (2) a second overflow marks the
local data unusable; (3) the spare stacks ported. Research: the workspace's
`docs/research/logickernel-step-memos/V5d_memo.md`.
* **Ported:**
  * `throw/1` (pl-prims.c:6546-6553), registered from the prims table (`PL_FA_ISO`).
  * `PL_raise_exception` as upstream: `exception.processing` set, the spare enabled for a resource
    error, the ball copied (`copy_exception`).
  * `raiseStackOverflow` → `outOfStack` (pl-alloc.c:669-765): the spare enabled, the exception
    processed, `outofstack` set, the ball `error(resource_error(stack), Ctx)` built into the bin,
    `Ctx` the `stack_overflow` dict of `push_overflow_context` since OVFCTX-1 (at V5d: the stack's
    name atom, as decided at Q-B for the time before dicts). The fixed keys are
    `stack_limit`, `localused`, `globalused`, `trailused`, `depth` (with an environment frame),
    `environments` and `choicepoints`, the last two counted by `env_frames` and `choice_points`.
    With an environment frame there is one more key, a list of `frame(Level, Module:Goal, [])` laid
    by `push_stack`, `push_cycle` and `push_goal`: `cycle` or `non_terminating` when the local room is
    below the spare's size and `LOCAL_MARGIN` and `find_non_terminating_recursion` finds a recursion,
    else `stack`, the five innermost frames (`top_of_stack`).
    The values are the kernel's own sizes and counts, the pairs in the order of its key words.
  * The local stack's SPARE: `init_stack` and `allocStacks` reserve it above `max`;
    `enableSpareStack(s)`, `has_emergency_space`, `trim_stack`, `trimStacks`; `growStacks` sizes
    with the spare on top and, while an exception is processed, stretches the limit by 1 MiB
    (`grow_stacks`); `growLocalSpace` enables the spare while an exception is processed; `b_throw`
    checks for emergency space (fatal without it); `resumeAfterException` gives the spare back and
    clears `outofstack` and `exception.processing`; `PL_error` sets `exception.processing`.
* **DIVERGES:**
  * **A cyclic ball** (user, 2026-10-07, 1 (a)): the ball is resolved through the bindings
    (decision 1), and a compound met again on its own path is cut by a fresh variable bound to its
    copy WITHOUT a trail entry, so no undo removes it — upstream's `freezeGlobal` in the kernel's
    terms. So test_exception.pl's `cyclic` unit runs, and **Q-AR8's placeholder is gone**: the
    arithmetic error carries the real cyclic culprit, as upstream.
  * **A second overflow before recovery** (user, 2026-10-07, 2 (a) with the addition): upstream
    ends the process (`fatalError`). The kernel throws upstream's message and marks the local data
    UNUSABLE: `PL_open_query` refuses every later query on it, while a fresh local data runs on the
    same database.
  * The local stack is the only stack with a spare and the only one that overflows; the stack is
    never shrunk (`trimStacks`' resize).
* **Left at V5d:** reclaiming frozen bindings (the binding
  store has no collector until G1); `trim_stack_requested` (its readers are the stack GC's, G1); the
  backtraces and messages; `STACK_OVERFLOW_THROW`'s longjmp (every local-stack caller takes the fatal
  branch first); test_exception.pl's `ex_coroutining` (freeze/2) and test_resource_error.pl's other
  units (the global stack, as decided since Q-C; strings, `length/2`, threads).
* **Gates:**
  * test/core_lang/test_exception.jl (new): SWI's `throw` unit — error, ground, unbound, cyclic.
  * test/core_lang/test_resource_error.jl (new): SWI's `local` unit under its small limit.
  * test/core_lang/test_stack_overflow_swipl.jl (new at V5d): three overflowing programs; the
    formal, the context dict's tag, its keys (the optional `cycle`, `non_terminating` or `stack`
    among them) and `stack_limit` identical to swipl's;
    recovery with the spare reserved again; a second overflow before recovery making the local data
    unusable, the next query refused, a fresh one running.
  * test/core_lang/test_overflow_context_swipl.jl (OVFCTX-1): the context read in Prolog by both
    systems, and white-box rows for `push_overflow_context`, `env_frames` and `choice_points`.
  * test/core_lang/test_local_stack.jl: the spare in a new local data, growth with the spare on
    top, the overflow enabling it near the top, the 1 MiB stretch, recovery, `has_emergency_space`
    and `trim_stack`.
  * test/foreign/test_query.jl: the limit's `resource_error` at the boundary (it was a Julia
    exception); test/core_lang/test_arith_swipl.jl: Q-AR8's real culprit.
* **Bench** (a freshly restarted daemon; the first run NOT QUIET — `apt-check` at 101% of a CPU — so
  rerun; the second quiet before and after): the run-time allocations unchanged (nreverse 2941,
  compare/3 body 7000, derive 527, qsort 2733, poly_10 188268), the compile cases too; nreverse
  11.25×, derive 6.19×, qsort 7.48×, poly_10 7.39×.
* **Mutation-proved — 18 of 18 caught at verdict level (exit 1 each):** `throw(_)` not an
  instantiation error; the cycle's binding trailed, or left unbound; the overflow's context not the
  stack's name; a second overflow not fatal, the local data not marked, `PL_open_query` not refusing;
  the spare not enabled at the overflow, not given back after it, ignored by growth, by
  `growLocalSpace` while processing, by `has_emergency_space`, or by a resource ball; no 1 MiB
  stretch; `PL_error` or `PL_raise_exception` not setting `exception.processing`; the recovery
  leaving it set; the overflow a plain failure. **The driver's own guard failed first:** it counted
  any non-zero exit as caught, and three mutants "caught" by a timeout (2) and a dead daemon (3).
  Only exit 1 is a verdict now. With `exception.processing` stuck, every overflow stretched the limit
  by 1 MiB more, without end (as upstream would); the follow-up overflow is guarded so the testset's
  own check fails fast. `PL_error` setting the flag survived until a test opened its foreign frame at
  the limit.

**copy_term/2, copy_term_nat/2, duplicate_term/2 — MERGED (2026-10-13)** (V9g's groundwork, written
2026-10-12 on a branch and merged at the user's order right after V9f-a; src/pl-copyterm.jl NEW,
pl-ext.jl, pl-fli.jl). Ported from pl-copyterm.c's attribute-free path, upstream names.
* **Ported:** `copy_term` — one bottom-up walk over values with an explicit work stack (a long list
  copies without recursion), where upstream marks cells with the GC bits, copies, and clears the
  marks. Variables are renamed consistently; a compound with no variable below is SHARED
  (`copy_term/2`, `copy_term_nat/2`: `COPY_SHARE`) or rebuilt (`duplicate_term/2`); a CYCLIC term —
  one that exists only through the binding store — is copied as a cyclic term: a fresh variable,
  trailed, bound to the copy that holds it. Registered in upstream's table order (after variant).
* **ONE implementation of a duplicate (user, 2026-10-13):** `copy_exception!` (src/pl-fli.jl) is
  upstream's `duplicate_term(ex, bin, 0, 0)` — `copy_term` without sharing — and V9f-a's own
  variable renaming is gone. A ball must survive the unwind, cycles included, so the trail entries of
  the copy's OWN bindings are dropped after the copy (no undo removes them): upstream's
  `freezeGlobal`, in the kernel's terms. One direct `ld.bindings` site fewer (the ceiling is 13).
* **DIVERGES, representation only (found by CI on the merge, 2026-10-13):** the copy keeps the
  term, not the identity of its cells. A compound met both directly and through the variable bound
  to it is copied twice; at the entry of a cycle the copy is the cycle unrolled by one compound
  (`[a|R]`, `R = [a|R]`). swipl copies one cell: `X = [a|X], copy_term(f(X), f(Y)), Y = [_|T],
  same_term(Y, T)` is true there. CLOSED on the cells (L1d step 6: the copy marks cells as
  upstream's does) and observable since L1f f1c (`same_term/2`, test/core_lang/test_same_term_swipl.jl:
  a compound met twice in a copy, and in a findall/3 answer, is one compound, as swipl's); the term walk
  went with the boundary in L1f f3 (the term `copy_term` had no live caller left: plan Q6).
* **L1f f1b:** the copy's compounds are `allocGlobalNoShift`'s and `copy_term_refs` is upstream's loop
  (`makeMoreStackSpace`): a copy that passes the limit raises `resource_error(stack)` INSIDE copy_term/2
  (row `tcopy_in`, test_stack_limit.jl).
* **NOT PORTED:** attributed variables (`COPY_ATTRS`), `copy_term/4`, `copy_term_nat/4`,
  `size_abstract_term/3`, the fast heap terms.
* **Gates — against the oracle, all three term types:** test/core_lang/test_copyterm_swipl.jl — 49
  answers (renaming, variables shared among a term's arguments, bound variables, atomic arguments,
  a copy that fails to unify, cyclic copies `X = f(X)`, `X = f(X, Y)`, a mutual cycle, a
  20,000-element list), the record pools checked at every answer; identity tests (`copy_term/2`
  shares a ground compound, `duplicate_term/2` does not). The ball: test_catch_swipl.jl (the caught
  ball's variables fresh, their sharing kept; the occurs-check error's shared variable),
  test_arith_swipl.jl and test_exception.jl (a cyclic ball keeps its cycle past the unwind).
  Mutation-proved on its branch: 10 mutants, 8 caught, 2 declared equivalent (the `done` memo; the
  atomic shortcut) — they join V9g's battery in CI.

**V9f-b: `$/1` and `$/0`, the determinism guards — BUILT (2026-10-13)** (the second gate of V9f;
port_inventory row V9; src/pl-vmi.jl, pl-comp.jl, pl-wam.jl, pl-error.jl, pl-gc.jl, pl-funct.jl,
pl-global.jl, pl-ext.jl). Ported from pl-vmi.c, pl-comp.c, pl-wam.c, pl-error.c and pl-gc.c at the
pin `8609e216`, upstream names.
* **Ported — the instructions:** `I_DET` (`$/0`: sets `FR_DETGUARD|FR_DETGUARD_SET` on the frame,
  then `I_CUT`); `C_DET` (`$(Goal)`: as `C_NOT`, a `C_IFTHENELSE`); `C_DETTRUE` (the block's own
  choice point is the newest → drop it and jump over the failure exit; else `det_goal_error(nondet)`
  and, when that only warns, `C_CUT`); `C_DETFALSE` (`det_goal_error(fail)`, then `BODY_FAILED`).
  Numbered 124–127, after `I_EXITCATCH`.
* **Ported — the compiler:** `$/1` shares `\+`'s branch of `compileBody` (`cb_frame.isnot`, the
  field upstream has): `C_DET var L1, <Goal>, C_DETTRUE var, C_JMP L2, <fresh variables>, L1:
  C_DETFALSE, L2:`; a cut in the goal is local. The goal atom `$` is `I_DET`. The decompiler
  rebuilds both.
* **Ported — the errors:** `det_goal_error` and `start_of_cdet` (pl-comp.c: which `C_DET` an error
  location belongs to — nested blocks apart), `decompile_body_range` (the goal decompiled with the
  RUNNING frame's variables: `decompileInfo.variables`, as upstream's `di->variables`),
  `clearUninitialisedVarsFrame` (pl-gc.c: before a failed goal is decompiled, the variables its
  code would still initialise are made fresh); `determinism_error`, `ssu_or_det_failed`,
  `frameFailed` (pl-wam.c), called where upstream calls them: a nondeterministic exit
  (`exit_continue`), a failing frame left (`deep_backtrack`'s `LEAVE_FAILED_FRAME`), and the
  `CHP_DEBUG` choice point `S_STATIC` pushes for a guarded frame no clause matches. `PL_error`'s
  `ERR_DETERMINISM` and `ERR_DET_GOAL`. The declaration is `guard` in the frame that ran `$`,
  `guard_in_caller` in a frame a last call made of it (`I_DEPART` keeps `FR_DETGUARD`, drops
  `_SET`), `property` for the `det` declaration.
* **The flag `determinism_error`** (`:error`, the default; `:warning`; `:silent`) is a row of the flag
  table (F1b: the stand-in field `prolog_flag_determinism_error` of the local data is deleted);
  `determinism_error_flag` reads it where upstream reads the flag table. Under
  `warning` the error term goes to `printMessage` — the local data's `messages`, until
  boot/messages.pl prints it (R2).
* **A port defect of V9e-2 found here, fixed:** the goal clauses' predicate (`PROCEDURE_dcall1`)
  was named `$call`; upstream's `ATOM_dcall` is the text `<meta-call>` (src/ATOMS). The
  differential showed it as the context of a ball raised from a `$(Goal)` under call/1:
  `context(system:'<meta-call>'/1, _)`.
* **DIVERGES, representation:** the slot of a block holds the choice point's POSITION (as every
  conditional's); the block's choice point that `C_DETTRUE` takes out of the chain while its stack
  region stays in use is marked `unlinked`, as `C_SOFTCUT`'s (the pools hold live records only).
* The debugger's `CHP_DEBUG` branches (the `if ( debugstatus.debugging )` ones of pl-vmi.c) came with S13TRC1; det and SSU
  frames take theirs also with the debugger off. (`frameFinished` on a failed `FR_WATCHED` frame runs since V9g, in
  `frameFailed`; the SSU branch of `ssu_or_det_failed` runs since SSU2; `det/1`'s setter and `FR_DET` are SSU1b's:
  the `property` branch is reachable since.)
* **R2 checklist:** `$/1` and `$/0` as PREDICATES (boot/init.pl: `$(Goal) :- $(Goal).`, `$ :- $.`
  — what `call($)` reaches); (`det/1`'s setter, `'$set_predicate_attribute'(…, det, …)`, is SSU1b's: see
  its section); `set_prolog_flag(determinism_error, …)`; the mirror of upstream's
  tests/core_lang/test_det_decl.pl under plunit (its `det_decl` unit runs since SSU1b as
  rows of test/core_lang/test_det_ssu_swipl.jl; the plunit mirror needs `with_debug/1`'s debugger and `garbage_collect/0`).
* **Gates — against the oracle, all three term types:** test/core_lang/test_det_swipl.jl — 37
  cases, 49 goals: every answer, ball and determinism equal swipl's under `error`, `silent` and
  `warning` (there the reported terms too, in order — including the frame no clause matches, which
  reports twice, as swipl), the record pools checked at every answer; upstream's `det_guard` and
  `det_goal` units among them; `start_of_cdet` on nested blocks; the guard's frame flags and the
  block's unlinked record. test/compile/test_body_code_swipl.jl — nine `$` clauses compile to
  swipl's code (`vm_list`) and decompile to swipl's `clause/2`.

**V9g's MUTATION BATTERY (2026-10-14, in CI; `tools/mutants/V9g.py`, 66 mutants — 24 of the
cleanup family, 31 of the bags, copy_term's 10, MC17 carried from the meta-call).** First run (run
38486691571 on `63e631a`, started by a push to `mutants/V9g`; baseline green): **57 caught, 4
declared equivalent** (MG12, MG21, CT9, CT10 — each with its code reason in the list) **and 5
blocking**, all of the cleanup family, each settled before the step closed:
* **All five were missing tests**, now in test/core_lang/test_cleanup_swipl.jl, each equal to swipl:
  MG15 (`c_cut` does not run the handler of a frame it discards) — every cut of the tests was a
  clause's own `!`, which goes through `discardChoicesAfter`; killed by `k31`, `k32` (the cut of an
  if-then-else CONDITION). MG14 (`discardChoicesAfter` does not undo before an exception's
  handler) — no cleanup goal looked at the goal's bindings; killed by `k33` (the handler logs
  them: unbound). MG24 (`mustBeCallable` accepts any bound term) — the pinned type error is raised
  by `call_term` too, later; killed by `k34` (the goal must NOT have run). MG18 (backtracking into
  the cleanup frame's `CHP_CATCH` does not lower `lTop`) — killed by the handler's frame position at
  a failure, read with `prolog_current_frame/1` on both sides: one position whatever the goal's
  depth, swipl's.
  MG17 (that same branch does not run the handler) looked equivalent — `deep_backtrack`'s first
  loop leaves the cleanup frame right after and `frameFailed` runs the handler for the same
  reason, so every answer and log is the same — and was first written down so; the position test
  REFUTED it: the handler then runs where the popped choice point was, 9 positions below swipl's
  (78 against 87). It is killed by that test, and nothing is recorded equivalent for it.
* Every mutant of the bags and of copy_term was caught; MC17 stays caught. The closing run is on
  the commit that carries this text.
* **Found by the same push, not by a mutant:** the evidence run failed in test/db/test_jit.jl — a
  database over `Term{BigInt}` could not be created, because length/2's boot clauses hold the
  integers 0, 1 and 2. They are now defined only where the term type can hold an `Int64`
  (`_holds_payload`); `'$append'/3` always. The preflight runs only the changed test files, so
  this showed in CI only.

**V9g-b: the bags — `findall/3,4`, `bagof/3`, `setof/3` — BUILT (2026-10-13)** (the user's
overnight queue; port_inventory row V9; src/pl-rec.jl, pl-bag.jl, pl-list.jl (all new), pl-prims.jl,
pl-fli.jl, pl-error.jl, pl-ext.jl, pl-incl.jl, pl-global.jl). Ported from pl-bag.c, pl-rec.c,
pl-list.c, pl-prims.c and pl-fli.c at the pin `8609e216`, upstream names; boot/bags.pl's clauses
and the four of boot/init.pl they call are compiled at database creation until R2 loads the files.
* **Ported — recorded terms (pl-rec.c):** `compileTermToHeap` and `copyRecordToGlobal`. A record
  is the term itself (decision 2), copied by `copy_term`'s walk with its cyclic references kept
  beside it instead of in the binding store, so backtracking cannot touch it; putting it back
  renames its variables to fresh ones. THE STANDARD ORDER OF THOSE FRESH VARIABLES IS UPSTREAM'S:
  `copy_record` lays a compound's cells out when it meets the compound and a variable lives in the
  lowest argument cell that holds it, so `_rec_copy` gives a compound's own variable arguments
  their keys before it descends (tested: `f(g(X), Y)` comes back with `Y` older than `X`).
* **Ported — the bag (pl-bag.c):** `'$new_findall_bag'/0`, `'$add_findall_bag'/1,2`,
  `'$collect_findall_bag'/2`, `'$destroy_findall_bag'/0` — the bag is implicit, the innermost of
  the thread (the local data's `bags`); the answers are taken from the top, so the LAST answer's
  variables are the oldest, as upstream's.
* **Ported — the sorts (pl-list.c):** `nat_sort`, Richard O'Keefe's bottom-up natural merge sort,
  line for line over records that are indices into three vectors; `sort/2`, `msort/2`, `keysort/2`
  (`pl_nat_sort`, `prolog_list_to_sort_list`, `extract_key`, `put_sort_list`); `is_list/1`;
  `'$length'/2`.
* **Ported — what bagof/3 and setof/3 call of pl-prims.c:** `'$free_variable_set'/3`
  (`free_variables_loop`: the free variables of `Template^Goal` as ISO 7.1.1.4 defines them, the
  goal without its `^` and `Module:` prefixes), `term_variables/2,3` (`term_variables_loop`),
  `functor/3`, `ground/1` (`ph_ground`), `'$skip_list'/3`. From pl-fli.c: `PL_cons_list`,
  `PL_unify_list`, `PL_unify_nil`, `PL_skip_list`, `PL_unify_functor`, `PL_unify_arg`; from
  pl-error.c `PL_get_size_ex`.
* **The boot clauses** (src/pl-ext.jl, as catch/3's): boot/bags.pl's findall/3,4, `cleanup_bag/2`,
  `findall_loop/4`, bagof/3, setof/3, `alloc_bind_key_list/2`, `bind_bagof_keys/2`, `pick/3`,
  `select_bag/5`, `pick_first/4`, `pick_same/4` (`_boot_bags!`, `_boot_bagof!`), and boot/init.pl's
  length/2, `'$length3'/3`, `'$append'/3` (`_boot_lists!`) — each clause as upstream's, built as a
  term and compiled into `system`. The exported predicates are locked system predicates; the
  PRIVATE predicates of the module `'$bags'` are `system`'s but NOT locked, so `user` may define
  predicates of those names (tested). The two goals findall/4 hands to `cleanup_bag/2` are
  written `system:Goal`: upstream's meta-predicate declaration qualifies them, and unqualified
  they would be called in `user`.
* **DIVERGES:** a record is a term, not a byte code (representation only; every answer equal). `free_variables_loop`
  has the dereference of upstream fix 8b24de911 (BP2, the backport list). A call from `user` to one of
  the private names that `user` does not define reaches `system`'s predicate, where swipl raises
  an existence error; the context of an error raised inside findall/3 names `system:findall_loop/4`
  where swipl's names `'$bags':findall_loop/4` (pinned in the test) — both go with R2's modules.
* **NOT PORTED:** findnsols/4,5 and `'$suspend_findall_bag'/0` (the kernel has no
  NONDETERMINISTIC foreign predicate yet); `sort/4`, `'$memberchk'/3`; the recorded database; the
  GLOBAL STACK's overflow — upstream raises a resource error for a findall/3 whose answers, a
  `'$length'/2` whose list or a functor/3 whose term does not fit the stacks: the two built-ins
  refuse such a size (`NotPortedError`). SINCE L1f f1a findall/3 is upstream's: the records are
  pl-rec.c's byte code with `gsize`, `'$add_findall_bag'` raises at `gsize + solutions*3` past the limit
  and `'$collect_findall_bag'` ensures all of it first (D-0032's DIVERGES closed).
* **Gates — against the oracle, all three term types:** test/core_lang/test_findall_swipl.jl (39
  cases: the answers in order, fresh and shared variables, nesting, findall/4, a bound list, a cut,
  a ball and three errors out of the goal — the bag is closed every time — a rational tree, the
  standard order of the fresh variables, the primitives; "no bag open" at every answer; the
  records, white box); test/core_lang/test_bagof_swipl.jl (65 cases: a bag for each binding of the
  free variables in the order of the bindings, `^`, witnesses that are not ground, setof/3 on both
  of its paths, nesting, `Module:Goal`, a bound list, errors, 300 answers in three bags, and 20
  cases of `'$free_variable_set'/3`; `user` defining every private name; the flags);
  test/core_lang/test_sortlist_swipl.jl (118 cases of sort/2, msort/2, keysort/2, length/2,
  is_list/1, `'$skip_list'/3`, `'$length'/2`, functor/3, term_variables/2,3, ground/1; and
  `nat_sort` against a stable sort for every length up to 40, with and without duplicates, both
  directions).

**V9g-a: the cleanup family — `setup_call_cleanup/3`, `setup_call_catcher_cleanup/4`,
`call_cleanup/2` — BUILT (2026-10-13)** (the user's overnight queue; port_inventory row V9;
src/pl-vmi.jl, pl-comp.jl, pl-wam.jl, pl-pro.jl (new), pl-ext.jl, pl-funct.jl). Ported from pl-vmi.c,
pl-wam.c, pl-comp.c and pl-pro.c at the pin `8609e216`, upstream names.
* **Ported — the instructions:** `'$call_cleanup'` compiles to `I_CALLCLEANUP I_EXITCLEANUP` and
  decompiles back. `I_CALLCLEANUP` checks the cleanup goal (`mustBeCallable`), pushes the frame's
  `CHP_CATCH` choice point, marks the frame `FR_CLEANUP` and calls the goal (which argument is
  which follows from the predicate's arity); `I_EXITCLEANUP` runs the handler when the goal left
  no choice point (reason `exit`).
* **Ported — the handler, at every way out:** `callCleanupHandler` (once per frame: `FR_CAUGHT`;
  the catcher of the `/4` unified by `unify_finished` — `exit`, `fail`, `!`, `exception(Ball)`,
  `external_exception(Ball)`; the goal run with no exception pending — `saveWakeup` — and an
  exception it raises replacing a pending one only when it is the more urgent), `frameFinished`,
  called where upstream calls it: `I_EXITCLEANUP` (exit); backtracking into the frame's `CHP_CATCH`
  (fail; `deep_backtrack`); `c_cut` and `discardChoicesAfter` (cut — and an exception from outside
  while the goal still has choice points: `external_exception`); `b_throw_unwind` (exception);
  `discard_query` (a query cut with answers left); `frameFailed`; the deterministic exit's `leave`.
* **Ported — calling a goal from the VM:** `call_term` (a plain goal in a query of its own; a
  control construct through `call/1`: `call1`), and pl-pro.c's `callProlog` with `sig_atomic/1`,
  which runs the Setup goal as once/1. These are the kernel's first NESTED runs of the VM from
  inside it: the registers are saved and loaded around each (`SAVE_REGISTERS`/`LOAD_REGISTERS`),
  the nested query's records lie above `lTop` and go when it is cut.
* **The boot clauses** (src/pl-ext.jl `_boot_cleanup!`, as catch/3's): boot/init.pl's three
  clauses of the family and `call(Goal) :- Goal.`, compiled when the database is created; R2 loads
  boot/init.pl instead. `_boot_control!` (D stack, O1A) adds `','/2`, `;/2` (two clauses), `->/2`, `*->/2` and `\+/1` as
  init.pl:398-402 and 530 define them, with their meta-predicate masks: a goal that reaches `callProlog` (pl-pro.c resolves the
  goal's functor: with_output_to/2, `~@`) is a control construct there.
* **DIVERGES:** `mustBeCallable` — upstream accepts only `Module:Goal`, which the family's
  meta-predicate declarations supply; with no module transparency before R2 an unqualified term
  is checked as the goal itself, so the culprit of `type_error(callable, _)` is the plain term
  where swipl's is `user:Term` (pinned in the test; R2 checklist). The context module of the
  handler's goal is `user` (`contextModule(fr)`: R2). The records taken out of the chain at
  `I_EXITCLEANUP` are marked `unlinked` (the pools' invariant).
* **NOT PORTED:** `startCritical`/`endCritical` around Setup and the handler (no signals);
  `FR_NOTIFY` and the event hook (the debugger) — so `frameFinished` at `I_DEPART`, `I_LCALL`,
  `I_TCALL` and on a query's TOP frame stays asserted absent: a cleanup frame makes no last call;
  `callProlog`'s `ex` argument (no caller asks for it yet).
  (Superseded by FRAMEWATCH, 2026-12-01: `FR_NOTIFY` is set by `prolog_frame_attribute/3`, and the `FR_WATCHED`
  blocks of `I_DEPART`, `I_LCALL`, `I_TCALL`/`tcall_watched` and `I_EXITQUERY` run `frameFinished` as upstream.)
* **Gates — against the oracle, all three term types:** test/core_lang/test_cleanup_swipl.jl —
  30 cases, each followed by a listing of what the cleanup goals logged so far (549 lines equal to
  swipl's: answers, determinism, WHAT ran and WHEN): the four ways out, the catcher's five values,
  nesting (exit, fail, exception, a cut two frames up), a cleanup goal that fails, binds, raises at
  exit and at fail, raises while a ball is pending (the ball stays) and raises an error while a
  ball is pending (the error wins), a control construct as cleanup goal, a failing, a
  nondeterministic and a raising Setup, `call_cleanup/2`, an unbound goal (the handler runs: the
  frame is a cleanup frame before the error); the pools and "no exception pending" at every
  answer; the frame flags; a query cut with answers left. test_body_code_swipl.jl:
  `'$call_cleanup'` compiles to swipl's code and decompiles to swipl's clause.

**V9f's MUTATION BATTERY (2026-10-13, in CI; `tools/mutants/V9f.py`, 44 mutants — 20 of catch/3,
22 of `$/1` and `$/0`, 2 carried from the meta-call).** First run (run 38441762084, started by a push
to `mutants/V9f`; baseline green): **37 caught, 7 blocking**, each settled before the step closed:
* **Two were missing tests.** MK6 (`restoreWakeup` does not make the saved exception pending
  again): with `exception_term` 0 the ball is written to and read from term reference 0, so every
  catch still worked; killed by test/foreign/test_query.jl (a ball passed on is pending after the
  query), which was not among the targets — it is now. MK11 (the catcher branch does not clear the
  exception): every recover goal of the tests was a FOREIGN predicate, whose success clears a
  pending exception itself; killed by the new case `t30` (a recover goal that is a program clause,
  then an error of `PL_error`, which is not built while an older exception is pending) and by "no
  exception is pending at an answer".
* **Four are recorded equivalent, each with its code reason in the list:** MK2 (`fr <= ch` in
  `findCatcher`: the call port of catch/3, where nothing can raise), MK13 (`I_EXITCATCH`'s
  `unlinked` mark: the frame's deterministic exit drops the record at the next instruction), MD22
  (`frameFailed`'s `lTop`: only where the error's foreign frame opens), MC19 (an `lTop` raise before
  a throw: every way out of `b_throw` sets `lTop` itself — `cp5` does NOT kill it, as V9f-a claimed).
* **One equivalence was refuted, rightly:** MC17 (`mcall_cont` does not set the next frame's flags)
  was equivalent while nothing read the frame flags; V9f-b reads the guard flags, and the mutant is
  caught. The claim is withdrawn.

**V9f-a: `catch/3` — BUILT (2026-10-13)** (the user's order: V9f in two gates, catch/3 then `$/1`;
port_inventory row V9; src/pl-comp.jl, pl-vmi.jl, pl-wam.jl, pl-attvar.jl (new), pl-fli.jl, pl-ext.jl,
pl-prims.jl, pl-funct.jl, pl-global.jl, pl-incl.jl). Ported from pl-comp.c, pl-vmi.c, pl-wam.c and
pl-attvar.c at the pin `ac807ba8`, upstream names.
* **Ported — the compiler:** the goal atom `$catch` is `I_CATCH I_EXITCATCH` (c:3539-3541), and
  decompiles back (`I_CATCH` → the atom, `I_EXITCATCH` → nothing); `I_EXITCATCH` joins `I_EXITFACT`
  in `argKey`, `arg1Key` and `decompile_head`, as upstream lists it.
* **Ported — the VM:** `I_CATCH` (a `CHP_CATCH` choice point for the frame, an instantiation error
  for an unbound goal, the goal to `argFrameP(lTop, 0)`, then `I_CALL1`); `I_EXITCATCH` (the frame's
  own `CHP_CATCH` taken off the chain when it is the newest choice — the goal left none — and
  `FR_CAUGHT` set; then `I_EXIT`); `findCatcher` (pl-wam.c: from the throwing frame upward, a frame
  of catch/3 that is not `FR_CAUGHT` and lies below the newest choice point, whose catcher unifies
  with the ball); `saveWakeup`/`restoreWakeup` around that search (pl-attvar.c, src/pl-attvar.jl:
  the pending exception is set aside in a foreign frame of its own and `exception_term` cleared, so
  an error the catcher's unification raises — the occurs check under `occurs_check = error` — IS
  raised, `PL_error` refusing to overrule a pending exception, and is the ball from there on; the
  frame's discard undoes the catcher's bindings, which is why `b_throw_resume` unifies again);
  `b_throw` calls it; `b_throw_unwind` stops
  at the catcher frame; `b_throw_resume`'s catcher branch (discard the choices above, re-unify the
  catcher, `lTop = argFrameP(FR, 3)`, the recover goal to `argFrameP(lTop, 0)`, `PC = findCatchExit()`
  — catch/3's `I_EXIT` —, `resumeAfterException(true, …)`, `I_CALL1`); `deep_backtrack`'s `CHP_CATCH`
  case (the goal failed, or its last answer was left: `FR_CAUGHT`, pop, next choice).
* **Ported — the predicates:** `true/0`, `fail/0` and `$fail/0` as foreign predicates (pl-prims.c
  `pl_true`, `pl_fail`; pl-ext.c's table order) — a meta-called `true`, as a recover goal often is,
  resolves the predicate; in a clause body they still compile inline (`I_TRUE`, `I_FAIL`).
* **A divergence REMOVED — the ball's variables are fresh:** since V5d `copy_exception!` resolved the
  ball and kept each unbound variable's key, logged as a DIVERGES from upstream's `duplicate_term`;
  nothing could observe it without catch/3. Now `catch(throw(f(X)), f(Y), true), X == Y` can: swipl
  answers no, the kernel answered yes. The copy renames each unbound variable, one fresh variable
  per variable (sharing kept), as upstream. (Since the copy_term merge, 2026-10-13, the ball copy
  IS upstream's `duplicate_term`: see the next entry up.)
* **Two defects of the first draft, found by the differential and fixed before the gate:** the
  draft left `saveWakeup` out as "attributed variables only" — so under `occurs_check = error` a
  catcher whose unification would build a cycle let the ORIGINAL ball pass uncaught, where swipl
  raises `occurs_check(A, g(A))` in `throw/1`'s context and an outer catch/3 catches that; and the
  ball's variables (above).
* **DIVERGES (behaviour as upstream's, logged):** catch/3's ONE clause, boot/init.pl:564-565
  `catch(_Goal, _Catcher, _Recover) :- '$catch'.`, is compiled when the database is created
  (`_boot_catch3!`, src/pl-ext.jl; `P_ISO|P_LOCKED`), because boot/init.pl is not loaded until R2 —
  which then defines it the same way. **Representation:** `findCatcher` answers the frame's index
  (0: none) where upstream answers a term reference; `findCatchExit` a code position in catch/3's
  clause where upstream caches an address; `I_EXITCATCH` marks the record it takes off the chain
  `unlinked` (V9d's mechanism: its region is still in use), and `deep_backtrack` drops the popped
  `CHP_CATCH` record with the dead ones above it, as at `CHP_CLAUSE`.
* **NOT PORTED, refused by name or asserted absent:** an `unwind(_)` ball reaching a catcher
  (`uncachableException`: `'$recover_and_rethrow'/2`, boot/init.pl — R2; pinned, swipl's answer in
  the test's comment); the wakeup list `saveWakeup` also saves and `foreignWakeup` (attributed
  variables); `exception_hook` (it runs
  only when `'$exception_hook'/5` has clauses: none); the `FR_WATCHED` branches (`callCleanupHandler`,
  `frameFinished`: setup_call_cleanup/3, V9g); the debugger's `CHP_DEBUG` retyping (since S13TRC1); the
  meta-predicate declaration `catch(0, ?, 0)` (modules, R2); `!/0` as a predicate (`pl_metacut`,
  pl-pro.c — R2). **R2 items:** `call/1..8` meta-called as a TERM (`catch(call(1), …)`) resolve
  boot/init.pl's predicates (pinned for `call/8` in test_metacall.jl).
* **Gates — against swipl 10.1.17 (`ac807ba8`), all three term types:**
  test/core_lang/test_catch_swipl.jl — 28 goals, every answer with its determinism equal to swipl's
  and the record pools checked at every answer: a ball and its catcher, a catcher that does not
  match (the ball passes to the outer catch/3), a ball thrown five frames down, a built-in's error
  caught by its formal, a ball from the recover goal (not caught by the same catch/3), backtracking
  into the goal and out of catch/3 (the last answer deterministic), a cut inside the goal, bindings
  undone at the ball and the catcher's kept, an unbound goal, a failing recovery, a failing goal,
  a ball from a recovery that left a choice point above catch/3's frame (`FR_CAUGHT` alone decides),
  `assertz/1` into catch/3 (locked: `permission_error`), a catcher whose unification builds a cycle
  (caught under `occurs_check = false`; the occurs-check error the ball under `error`, a second
  testset), the caught ball's variables fresh with their sharing kept;
  FIVE FRAME POSITIONS after catch/3, read with `prolog_current_frame/1` on both sides (after a
  caught ball, after a goal that exits, inside the recover goal, and after a looping `user:X`
  qualifier chain is caught — **MC19's kill test**, V9e-1). test/compile/test_body_code_swipl.jl:
  the code of `p :- '$catch'` and `p :- q, '$catch'` equal swipl's listing, and their decompiled
  clauses are variants of swipl's clause/2.

**V9d: the SOFT-CUT `*->` — BUILT (2026-10-12)** (user's decision; port_inventory row V9;
src/pl-comp.jl, pl-vmi.jl, pl-wam.jl, pl-incl.jl, pl-gc.jl, pl-global.jl). Ported from pl-comp.c
and pl-vmi.c at the pin `ac807ba8`, upstream names.
* **Ported — the compiler:** `compileBody`'s `*->` arms — `(A *-> B ; C)` shares the conditional
  path with `->` (`C_SOFTIF` in place of `C_IFTHENELSE`, `C_SOFTCUT` in place of `C_CUT`, the
  local cut `C_LSCUT` in place of `C_LCUT`), and `(A *-> B)` shares the if-then path
  (`C_SOFTIFTHEN`, `C_SCUT`). `$/1` stays refused by name (V9f).
* **Ported — the VM:** `C_SOFTIF` keeps the choice point the condition is about to make and runs
  as `C_OR`; `C_SOFTCUT` takes that one choice point OUT of the chain, once, and leaves A's
  choice points in place, so B runs for every answer of A; `C_SOFTIFTHEN`/`C_SCUT` are the
  else-less form; `C_LSCUT` is a `!` in a soft condition.
* **Ported — the decompiler:** `*->` in both `(A *-> B ; C)` (`C_SOFTIF` → `*->`/`;`) and
  `(A *-> B)` (`C_SOFTIFTHEN`), telling `C_SCUT` (no operand) from `C_CUT`.
* **The pool invariant, RESTATED (user, 2026-10-12):** upstream leaves a soft-cut choice point's
  struct on the local stack, unreachable, until `lTop` falls below it. Here the record stays in
  the pool, marked `unlinked` (`choice.unlinked`), and the pools hold the live records PLUS the
  unlinked ones whose stack region is still in use; they are reclaimed when that region is popped
  — by every lowering of `lTop` (`dropRecords!`), and, where upstream reuses the region without
  lowering `lTop` (a last call reusing its frame, a clause choice point resumed in place), by
  `dropUnlinkedChoices!` first (`I_DEPART`, `L_NOLCO`, `shallow_backtrack`). So `_no_record_above`
  stays exact. `_rpools_live` checks it AT EVERY ANSWER: a record on the chain is never unlinked,
  one off the chain always is and lies below `lTop`.
* **DIVERGES (representation, logged — behaviour identical on every differential):** `choice.unlinked`
  marks the pooled record where upstream tells by address; the soft-cut's frame slot holds the
  condition's choice-point POSITION as an integer, NEGATED once the cut has run, where upstream
  holds a (negated) local-stack term reference.
* **Gate — against swipl 10.1.17 (`ac807ba8`), all three term types:** 524 queries, 994 answers
  with their determinism identical to swipl's, the pools checked at every answer (475 answers hold
  an unlinked record); 24 pinned programs (every answer of A then B; the else branch; A with no
  choice point; `!` in a soft condition; a last call after a soft-cut, the frame reused 2,000
  times; a clause choice point resumed in place) and ~500 random soft-cut predicates; the frame
  POSITIONS around a soft-cut, read with `prolog_current_frame/1` on both sides, equal swipl's
  `[20, 11, 37, 11, 11, 20, 28]`. (Until the 2026-10-13 mini-sync the random differentials left out
  three predicates on which upstream was undefined; with upstream's fix ported they run in full.)
* **Mutation-proved — at verdict level:** `C_SOFTCUT` not dropping the dead record, the record not
  marked `unlinked`, the slot not negated, each `C_LSCUT` step, each clause of `_rpools_live`,
  and `dropUnlinkedChoices!` at the reuse points.

**V9e-2: CONTROL CONSTRUCTS under `call/1` — the temporary goal clause — BUILT (2026-10-13)** (the
user's order: V9e in two gates; port_inventory row V9; src/pl-comp.jl, pl-wam.jl, pl-incl.jl,
pl-global.jl, pl-ext.jl). Ported from pl-vmi.c `i_metacall_common`'s control branch and pl-comp.c
`compileClause` with a NULL head, at the pin `ac807ba8`.
* **Ported — the compiler:** `compileGoalClause` is upstream's `compileClause(&cl, NULL, goal,
  PROCEDURE_dcall1, module)`: `islocal`, `argvars = argvar = 1`, `arity 0`, no procedure (NO LCO), no
  head unification, `GOAL_CLAUSE`; the goal in pseudo variable 1. The analysis under `islocal`: a
  sub-goal's arguments are walked with `subclausearg` (`AV_SUBCLAUSE_LOOP`), each compound or string
  argument counting a pseudo variable; control functors are walked as control; no branch analysis
  for `;`/`\+`; no voids. `compileArgument`: a compound or string argument goes into the next pseudo
  variable's cell and is loaded by `B_VAR0..2`/`B_VAR n` (`argvar`), a variable is linked into its own
  cell (`link_local_var`). Arithmetic and `O_COMPILE_IS` are not inlined; `'<meta-call>'/1` (upstream's
  `ATOM_dcall`; named `$call` here until V9f-b, corrected there) is created in `system`
  (`LOOKUPPROC(dcall1)`, `P_DYNAMIC|P_LOCKED`).
* **Ported — the VM:** the control branch compiles the goal clause into the frame at `lTop`, makes it
  the environment with its own clause reference, generation and program pointer, and runs its code;
  `call/N` for N > 8 under `call/1` goes the same way. `lTop` lands where upstream's does: the frame
  size grows by `SIZEOF_CREF_CLAUSE + sizeofClause(code_size)` (3 + 8 + code positions on a 64-bit
  build), the space upstream's clause occupies on the local stack.
* **DIVERGES (representation):** the goal clause is a heap `Clause` no definition holds, freed by
  Julia's GC with its frame (upstream: on the local stack, freed when `lTop` drops); `localGoal`
  dereferences the goal's control skeleton and its sub-goals' arguments first, where upstream
  dereferences each cell as it walks (the kernel's compiler is written for clauses without bindings);
  the cells hold values (a keyed variable is its own reference); the variable table is all set under
  `islocal` where upstream has none and skips its uses — the same code.
* **NOT PORTED, refused by name:** `Goal@Module` (R2), `$/1` (V9f), `Module:Goal` inside the goal
  (modules); `FR_INRESET` (no `reset/3`: `'$meta_call'/1`) asserted absent. **R2 items:** `call/2..8`
  meta-called as a TERM resolve boot/init.pl's predicates (none here: the kernel answers an existence
  error for `call/8` where swipl calls the goal — pinned exactly in test_metacall.jl).
* **Gates:** test/core_lang/test_metacall_control.jl — answers and determinism of every control
  construct, the local cut against a clause's cut, shared variables, pseudo variables (`B_VAR n`),
  nesting, call/9, equal swipl's with the record pools checked at every answer; the error formals;
  14 frame positions inside meta-called goals equal swipl's (a string argument included, its swipl
  clause written by hand: the program writer writes strings as atoms).

**V9e-1: the META-CALL of plain goals — BUILT (2026-10-12)** (the user's order: V9e in two gates,
plain goals first; port_inventory row V9; src/pl-comp.jl, pl-vmi.jl, pl-wam.jl, pl-proc.jl).
Ported from pl-comp.c `compileSubClause` and pl-vmi.c at the pin `ac807ba8`.
* **Ported — the compiler:** a non-void variable goal is its argument then `I_CALL1`; `call/1` is
  `I_CALL1`, `call/N` is `I_CALLN N-1` (the goal's arguments first, as for any call); a void
  variable stays `type_error(callable, Body)`. `A_NOARGVAR` is passed as upstream passes it. The
  decompiler rebuilds `call(G)` and `call(G, …)`.
* **Ported — the VM:** `I_CALL1` and `I_CALLN` push the frame at `lTop` and enter
  `i_metacall_common`: strip the module (`stripModule`), find the name and arity (an atom, or a
  compound whose head is a text atom; else `call_type_error`), `max_arity_overflow` past
  `MAXARITY`, move `call/N`'s extra arguments up or down past the goal's own, copy the goal's
  arguments (`linkValI`), `resolveProcedure` (`visibleProcedure`, else a new undefined procedure),
  `mcall_cont` and `normal_call`. `visibleProcedure`, `resolveProcedure` and
  `isDefinedOrAutoloadProcedure` are ported from pl-proc.c.
* **DIVERGES (representation):** a term is a value, so the references upstream adjusts when it
  shifts `call/N`'s arguments are plain copies; the module is an index into the database's table;
  `max_arity_overflow` raises `lTop` over the frame being filled, as upstream's does; so do a
  `stripModule` error and the V9e-2 refusal, which a Julia exception unwinds (no `b_throw`).
* **NOT PORTED, refused by name (V9e-2):** `call/1` of a control construct, and of `call/N` for
  N > 8 — upstream compiles a temporary clause (`compileClause(…, NULL, …)`); closures,
  `FR_INRESET` (asserted absent) and `Goal@Module`'s check. The V9e checklist stands: the temporary
  clauses respect `dropUnlinkedChoices!`.
* **Gates:** test/core_lang/test_metacall.jl (its own file, so upstream's test_call.pl path is not
  shadowed): answers and determinism of variable goals, `call/1..4`, builtins through the visible
  path, equal swipl's; the error formals (instantiation, type, existence, `max_procedure_arity`)
  equal swipl's; 120 random programs mixing the call forms, answers equal swipl's, the record pools
  checked at every answer; the control-construct refusal. test/compile/test_body_code_swipl.jl: 14
  cells, each clause's code equal swipl's.

**V9d: the decompiler puts MOVED UNIFICATIONS back — BUILT (2026-10-12)** (src/pl-comp.jl). The
decompiler part of upstream's 27dd7c3 (swipl-devel#1540), whose compiler part came with the sync.
* **Ported:** `mark_bvar_access` with `add_bvar_access` — the head arguments the clause's code
  READS (`B_VAR<N>`, an operand that is a variable to read, an inline unification of two
  variables); the head decompiler's use of the bits (`decompile_head!` with `bvar_access`,
  `bvar_args`): an argument that is read and whose head code is not a void holds a unification
  moved into the head — the head's argument gets its slot's variable, the term is kept, the bit
  stays; every other bit is cleared (a void, an `H_VOID_N` run, the arguments after `I_ENTER`);
  `moved_unifications!` — `Arg = Term` for each bit left, in argument order, before the body's
  own goals. So `decompile!` no longer refuses a clause with `CL_HEAD_TERMS`, and clause/2
  (`pl_clause!` with a body) answers for clauses compiled under the default flags.
* **As upstream, pinned:** a moved argument the code never reads again leaves no bit
  (`mark_bvar_access` gives `nothing`), so its term stays in the head: `p(X) :- X = f(a)` comes
  back as `p(f(a)) :- true`; `true` skipped before a moved unification stays skipped.
* **DIVERGES (representation):** the bits are a BitVector (`nothing` for NULL) and the moved
  terms a Vector; `moved_unifications!` BUILDS the body — the unifications, then the decompiled
  goals — and unifies it once, where upstream unifies conjunct by conjunct as it goes.
* **Gate — against swipl 10.1.17 (`ac807ba8`), all three term types:** 2,090 clauses compiled
  under the DEFAULT flags — V9b's 27 moved-unification cells, the 93 cells of the constructs
  above, 400 random clauses that start with unifications on their head arguments, and the 1,200
  random bodies of `;`, `->` and `\+` — each decompiled to a VARIANT of swipl's own clause/2; 310
  of them have `CL_HEAD_TERMS`. The 27 cells are pinned as text.
* **Mutation-proved — 12 of 12 caught at verdict level:** what counts as a read (a write, `B_VAR0`,
  an inline unification, a slot past the arguments), which bits are cleared (a void argument, the
  arguments after `I_ENTER`), where the moved term goes, the order and the direction of the
  unifications, their place before the body's goals, and the two ends upstream leaves as they are.

**V9d, fourth construct BUILT: the cut inside a condition and a negation (2026-10-12)**
(src/pl-wam.jl). The compiler and the decompiler have had it since the conditionals (`ci.cut`,
`C_LCUT`/`C_LCUTIFTHEN` → `!`); this step RUNS it.
* **Ported — the VM:** `C_LCUT` with `c_lcut_cont` — a `!` in the condition of `(A -> B ; C)` or in
  `\+ A` cuts the choice points made since the construct started but NOT the construct's own (the
  one whose parent is the mark), by `c_cut` to that choice point — and `C_LCUTIFTHEN`, the `!` in
  the condition of `(A -> B)`, which is `C_CUT`: an if-then has no choice point of its own.
* **Gate — against swipl 10.1.17 (`ac807ba8`), all three term types:** 516 ANSWERS of 518 queries
  identical with their determinism — 18 pinned (upstream's own case `\+ (b, !, fail)`; a cut that
  stops the condition retrying, beside the same clause without it; the choice points made BEFORE
  the construct left alone; deeper frames' choice points cut; nested conditions; a cut first, a
  cut never reached) and 500 on 250 random predicates with `!` anywhere, a choice point often
  made before the construct; the frame POSITIONS inside the condition after the cut, read with the
  real `prolog_current_frame/1` on both sides, beside the same clauses without it: 20 / 37 and
  11 / 28 — the construct's own choice point kept by `C_LCUT`, none by `C_LCUTIFTHEN`.
* **Mutation-proved — 5 of 5 caught at verdict level:** `C_LCUT` cutting the construct's own
  choice point too, cutting nothing, cutting to the newest choice point; `C_LCUTIFTHEN` cutting
  nothing, or keeping the first choice point after the mark as `C_LCUT` does.

**V9d, third construct BUILT: negation `\+ A` (2026-10-12)** (src/pl-comp.jl, pl-wam.jl,
pl-vmi.jl). Taken before `*->`, which waits for a decision of the user's (see the handoff).
* **Ported — the compiler:** `compileBody!`'s `CB_NOT_INNER` frame: `C_NOT <A> C_CUT C_FAIL`, A's
  goals called with `I_CALL`, a `!` in A cutting locally (`C_LCUT`). Afterwards the variables A
  first used stay "used" for the compiler, so `balanceVars` makes them fresh on the way out — a
  `C_JMP` over those `C_VAR`s — and when there is none the jump is deleted again
  (`seekBuffer(tc_jmp-2)`), as upstream.
* **Ported — the VM:** `C_NOT` (`C_IFTHENELSE` under a name of its own), `C_FAIL`.
* **Ported — the decompiler:** `C_NOT … C_CUT C_FAIL` comes back as `\+ A`.
* **Gate — against swipl 10.1.17 (`ac807ba8`), all three term types:** the CODE of 16 pinned
  cells and 400 random bodies of `,`, `;`, `->` and `\+` identical (both forms occur: with the
  jump and without); 295 ANSWERS of 421 queries identical with their determinism — nothing A
  binds survives, a slot A wrote directly (`A_ADD_FC`) is fresh afterwards, `\+ \+`, `\+` as a
  condition and inside a disjunction; the frame POSITIONS after a negation succeeded identical
  (11); the 416 clauses DECOMPILED to variants of swipl's clause/2, the 16 cells pinned as text.
* **Mutation-proved — 11 of 11 caught at verdict level** (7 compiler, 2 VM, 2 decompiler),
  upstream's commented-out `copyVarTable(ci->used_var, vsave)` among them: with it the code of
  every later use of the negation's variables differs from swipl's.

**V9d, second construct: the conditionals `(A -> B ; C)` and `(A -> B)` — BUILT (2026-10-12)**
(src/pl-comp.jl, pl-wam.jl, pl-vmi.jl, pl-incl.jl, pl-global.jl). `*->` stays refused until its
own gate.
* **Ported — the compiler:** `compileBody!`'s frames `CB_ITE_COND`/`CB_ITE_THEN`/`CB_ITE_ELSE`
  (`C_IFTHENELSE <A> C_CUT <B> C_JMP <C>`, the branches balanced as a disjunction's) and
  `CB_IT_COND`/`CB_IT_THEN` (`C_IFTHEN <A> C_CUT <B> C_END`); `allocChoiceVar!` — each condition
  takes a frame slot past the Prolog variables, so a clause's `variables` exceeds its
  `prolog_vars` (`compileInfo.variables`); the cut context saved and restored around the
  condition, where a `!` compiles to `C_LCUT` (if-then-else) or `C_LCUTIFTHEN` (if-then);
  `try_fast_condition!` — a condition of type tests and `==`/`\==` only becomes
  `C_FASTCOND … C_FASTCUT`, with upstream's list as written (`rational/1` is not in it).
* **Ported — the VM:** `C_IFTHENELSE`, `C_IFTHEN`, `C_CUT` with `c_cut` and `in_continuation`
  (pl-wam.c), `killFrame` (pl-incl.h), `C_FASTCOND`, `C_FASTCUT`, `C_END`; `FASTCOND_FAILED` at
  every inline test (`LD->fast_condition`: a failing test in a fast condition jumps to the else
  branch, no choice point made); `b_throw` clears it.
* **Ported — the decompiler:** upstream's `ifcommon` (`C_IFTHENELSE`, `C_FASTCOND`) and
  `c_ifthen`; `C_LCUT`/`C_LCUTIFTHEN` come back as `!`.
* **`C_LCUT`, `C_LCUTIFTHEN` were declared and compiled in this step, and RUN since the cut's own
  step (above):** a `!` inside a condition compiled and decompiled here (both compared with
  swipl) while the VM still refused the instruction by name.
* **DIVERGES (representation):** the choice reference a condition keeps in its slot (upstream:
  `consTermRef(BFR)`, an offset on the local stack) is the choice point's POSITION as an integer
  term, and `c_cut` compares positions, as `discardChoicesAfter` does; `LD->fast_condition` is an
  index into the running clause's code (a fast condition holds no call); `cb_frame` carries the
  three variable tables as one tuple. Flagged for the user in the handoff (the alternative for
  the slot is a side table per frame).
* **Gate — against swipl 10.1.17 (`ac807ba8`), all three term types:**
  * **the code:** 20 pinned cells and 400 random bodies of `,`, `;` and `->` (conditions of
    tests only, of calls, mixed; `!` in conditions, in then, in else; nesting three deep) —
    identical; the sample is checked to exercise all eight new instructions;
  * **the answers:** 37 pinned queries and 400 on 200 random predicates (no `!` in a condition) —
    570 answers with their determinism, identical: the commit to the condition's first answer,
    the then branch keeping its own choices, the condition's bindings undone for the else branch,
    fast conditions taken and not taken, a condition that is a disjunction or a conditional,
    if-then failing into the next clause, a 2,000-deep recursion through an else branch; no
    fast condition is left open; the pools hold only live records;
  * **the positions:** after the commit of a condition that left choice points, of one that left
    none, of a fast one; in the else branch after a callee failed and after a fast test failed;
    after an if-then — 11 each (the frame header, two variables, the condition's slot), swipl's
    distances, live;
  * **the decompiler:** the 420 clauses, each a variant of swipl's clause/2; the 20 cells pinned
    as text.
* **Mutation-proved — 21 of 22 caught at verdict level, 1 EQUIVALENT** (9 compiler, 9 VM, 4
  decompiler). The equivalent one removes `discardFrame` from `c_cut`: every frame `c_cut`
  discards lies at or above the bound it then lowers `lTop` to, so its record is dropped, and a
  reused record's `clause` is written before it is read — the reason, by file and line, is in the
  workspace's mutation memo.

**V9d — control constructs, ONE CONSTRUCT PER GATE. First: the disjunction `;` — BUILT
(2026-10-12)** (port_inventory row V9; src/pl-comp.jl, pl-wam.jl, pl-vmi.jl, pl-incl.jl,
pl-gc.jl). Ported from pl-comp.c and pl-vmi.c at the pin `ac807ba8`, where `compileBody` is an
explicit state machine. The order (user, 2026-10-11): `;` → `->` → `*->` → `\+` → cut, each with
its decompiler cases and a full gate.
* **Ported — the compiler:** `compileBody!`'s frames `CB_SEMI_A`/`CB_SEMI_B` beside
  `CB_COMMA_RHS` (`cb_kind`, `cb_frame`): `C_OR <A> C_JMP <B>`, the first branch's goals called
  with `I_CALL`, the second's last goal with the body's own call; `;` and `|` alike. The variable
  tables: `setVars` (the variables of a branch), `balanceVars` with `c_var`/`c_var_state` (a
  `C_VAR`, or `C_VAR_N`, for every variable one branch leaves unset and the other sets),
  `orVars`, `copyVarTable`. `c_var` is upstream's as written: a slot joins a run only when it
  follows the run's FIRST slot, so four slots in a row are two `C_VAR_N` of two — pinned, and
  identical to swipl's code.
* **Ported — the VM:** `C_OR` (a `CHP_JUMP` choice point whose `value.pc` is where the second
  branch starts), `C_JMP`, `C_VAR_N`; `shallow_backtrack` and `deep_backtrack` into a `CHP_JUMP`.
* **Ported — the decompiler, which the kernel did not have beyond the head:** `decompile!`
  (`Head :- Body` from a clause's code; a fact's body is `true`), `decompileBody!`,
  `decompileBodyNoShift!` — upstream's stack machine: each goal built from its argument
  instructions (`build_term!`), the goals joined by `,/2`, right-nested — for EVERY instruction the
  compiler emits in a body today: the `B_` arguments, the `H_` ones that build the other side of
  an inline `Var = Term`, `I_CALL`/`I_DEPART` (the last-call block skipped at `L_NOLCO`), the
  inline `=`, `==`, `\==`, the type tests, `A_ADD_FC`, `!`, `true`, `fail`, and `C_OR`'s two
  ranges. clause/2 answers for rule bodies: `pl_clause!(gd, ld, def, head, body, sink)`.
* **DIVERGES (representation, as the existing ports):** the choice point's `value.pc` is an
  index into the code of its frame's clause, where upstream holds an address — so both backtrack
  paths reload the code registers from that clause (a retry reaches `shallow_backtrack` from the
  query's own code); the variable tables are `BitVector`s, three per frame in one tuple; the
  decompilation stack is a Vector and a variable reference is the variable itself (slot `i`'s
  variable has key `base + i`, as `decompile_head!`'s), so `build_term!` unifies nothing and
  there is no stack to overflow or retry after.
* **Still refused, by name (`NotPortedError`, step V9d):** `*->`, alone or as the left side of
  a `;` (`->` and `\+` since the constructs above); `$/1`; `:/2`, `@/2` (modules). Decompiling a clause with
  `CL_HEAD_TERMS` was refused too until the step above (`mark_bvar_access`,
  `moved_unifications!`); the three constructs' own decompiler differentials still compile with
  `optimise_unify` false, and the step above runs every corpus again under the default flags.
* **Gate — three live differentials against swipl 10.1.17 (`ac807ba8`), all three term types:**
  * **the code** (test/compile/test_body_code_swipl.jl): 20 pinned cells and 400 random bodies of
    `,` and `;` over plain goals, cuts, `true`/`fail` and the inline goals — every instruction,
    operand and label identical to swipl's (`clause_vm/2`, `vmi_labels/2`); the sample is checked
    to exercise `C_OR`, `C_JMP`, `C_VAR`, `C_VAR_N` and nesting three deep;
  * **the answers** (test/core_lang/test_rules_swipl.jl): 32 pinned queries and 300 on 150 random
    predicates — 1,707 answers, each with its determinism, identical to swipl's; `deep_backtrack`
    into the choice point from a frame below, a retry into it, a cut after and inside it; a slot
    the failed branch wrote DIRECTLY (`Y is X + 1`: `A_ADD_FC`, no binding to undo) is fresh
    afterwards — what `C_VAR` exists for; the record pools hold only live records afterwards;
  * **the positions** (same file): where the next frame lands after backtracking into the
    choice point — from the clause itself, after a callee's own choice point, from a callee that
    fails — and while the choice point is alive: 10, 10, 10, 19, 19, swipl's
    `prolog_current_frame/1` distances, live;
  * **the decompiler** (test/compile/test_body_code_swipl.jl): 637 clauses — the 20 cells, 17
    cells for every inline goal and argument kind, the 400 random disjunction bodies and 200 of
    V2's random rule bodies — each a VARIANT (`=@=`) of what swipl's own clause/2 returns for the
    same clause; the 37 cells' texts are pinned, so the jobs without swipl check them too.
* **Mutation-proved — 24 of 24 caught at verdict level** (7 compiler, 8 VM, 9 decompiler). Three
  survived the first run and each showed a missing test, now added: `deep_backtrack` not lowering
  `lTop` (the position case meant for it ended in `shallow_backtrack`), `C_VAR_N` resetting one
  slot too few (every stale slot held an unbound variable of the failed branch — a slot written
  directly did not exist in the tests), `H_VOID_N` decompiled as one variable (the cell's
  variable was a singleton, so every argument was a void).
* **What the first runs found:** (1) a retry (`PL_next_solution` on a query with answers) jumps to
  `shallow_backtrack` with the code registers of the QUERY's code — an index into the wrong
  vector until both paths reload them from the frame's clause; (2) the body decompiler must take
  the `H_` instructions too (`B_UNIFY_VAR`'s other side is head code); (3) `decompile∘compile` is
  NOT a fixed point after one round, by upstream's design — `X = X` comes back as `true`, and a
  variable that then occurs once in each of two branches is compiled as two voids — so the
  kernel-only check is pinned texts, and the judge is swipl's clause/2.

**V9c — assert/1, assertz/1 and asserta/1: BUILT (2026-10-07)** (port_inventory row V9, its
split; the head-unification chunk's fourth commit; src/pl-comp.jl, pl-proc.jl, pl-error.jl,
pl-ext.jl, pl-global.jl, pl-wam.jl, pl-incl.jl, pl-index.jl). Decided by the user, 2026-10-06
(Q8 (a): the assertz path of `assert_term`, with upstream's exact sequence and its errors compared
with swipl's; the predicates registered from upstream's table, so the differential runs them from
Prolog clauses through the VM; what is left out marked for R1). Research and plan: the workspace's
`docs/research/v9-inline-unification/plan_commit4_assert.md`.
* **Ported:**
  * `assert_term` (pl-comp.c:4854-5042), the path with `loc` NULL: `get_head_and_body_clause` and
    `is_neck` (721-747), `get_head_functor` (pl-proc.c:663-697), `isCurrentProcedure`, else
    `checkModifySystemProc` and `isStaticSystemProcedure` (pl-proc.c:466-494) and
    `lookupProcedure`; `compileClause`; then for a predicate that is not dynamic the static
    procedure's `permission_error(modify, static_procedure, PI)` if it is defined, else
    `setDynamicDefinition`; `assertProcedure` (pl-proc.c:1493). So the FIRST assertz into a fresh
    predicate compiles as static code (V9b's moves apply), and every later one as dynamic code.
  * `assertz1`, `asserta1` and `BeginPredDefs(comp)`'s `assert/1`, `assertz/1`, `asserta/1`
    (`META` = `PL_FA_TRANSPARENT`; the last two `PL_FA_ISO`), registered between arith and prims
    as `initBuildIns` registers them.
  * `compileClause` raises its errors with `PL_error` and answers `nothing` (pl-comp.c:2052-2059,
    2142-2152): `type_error(callable, Body)` and `representation_error(max_procedure_arity)` were
    Julia exceptions until now.
  * `PL_error`'s `ERR_REPRESENTATION` and `ERR_MODIFY_STATIC_PROC` (pl-error.c:298-325), and
    `rewrite_callable` (pl-error.c:72), which a `callable` type error runs.
* **DIVERGES:** a built-in reaches its database through `ld.GD`, set by `PL_open_query`, where
  upstream reads the global `GD` (a built-in here receives LD alone). The clause term is checked for
  cycles and resolved through the bindings before it is compiled (`compileClause` takes terms
  without bindings): `representation_error(cyclic_term)` is raised there, after the procedure is
  looked up, as upstream's analysis raises it.
* **NOT PORTED:** `PL_strip_module_ex` — a module-qualified clause or head is REFUSED
  (`NotPortedError`) until V5c; the SSU necks (refused until SSU1); `PL_CREATE_*` (assert/2's flags: no
  tabling, no threads); the module's assert hook (`O_PROLOG_HOOK`); the `CHECK_INTERRUPT` retry; the
  consult path `loc` (source file and line, owner, reconsult, redefinition, system-mode locking,
  compiler warnings) — R1's loader; transactions (`assertDefinition!`'s).
* **The interim until V5c:** assert/1 is not ISO, so a clause of `user` does not reach it —
  `lookupBodyProcedure` prefers `system` for ISO predicates only, and the rest come through
  `autoImport` (V5c). Called through the query API it works, as assertz/1; from a clause it raises
  `existence_error(procedure, assert/1)` where swipl answers. Pinned against swipl's `ok`, so the
  testset FAILS once V5c lands (as the `Module:Clause` refusal's does), and the interim cannot
  outlive its reason (user, 2026-10-07).
* **Found and fixed:** `clearTriedIndexes!` asserted the per-argument table's type BEFORE its loop,
  so a dynamic predicate of arity 0 (whose table is `nothing`, upstream's NULL) failed at its first
  clause: upstream's loop simply runs zero times. No test had added a clause to one.
* **Gates:**
  * test/db/test_assert_swipl.jl (new): a program whose clauses call assertz/1 and asserta/1,
    compiled into the kernel and consulted by swipl, its 26 goals run in order through the VM —
    every outcome identical to swipl's (`ok`, or the error term, the context's `system:` stripped
    until V5c): permission errors on a static predicate and on ISO built-ins, the callable type
    errors (the whole body), instantiation errors, the cyclic and arity representation errors; then
    each changed predicate's dynamic flag and its clauses' code instruction by instruction: the
    first assertz moved, the second and a declared dynamic predicate not, asserta's clause first.
    Pinned for the jobs without swipl. assert/1 through the query API; its interim from a clause.
    The refusals (`Module:Clause`, SSU until SSU1, a variable goal).
  * test/db/test_db.jl: upstream's `assert` units — right_cyclic_head, cyclic_head, cyclic_body,
    max_procedure_arity ×2 — through the query API; cut_cond waits for `->` (V9).
  * test/compile/test_body_code_swipl.jl: the not-callable and arity pins read the raised error.
* **Bench** (a freshly restarted daemon; the machine quiet before and after): the run-time
  allocations unchanged — nreverse 2941, compare/3 body 7000, derive 527, qsort 2733, poly_10
  188268 — and the compile cases as V9b left them (compileClause rule 40 allocations, 3088 bytes).
  Ratios to swipl: nreverse 10.87× (its runs spread 62%), derive 7.62×, qsort 9.21×, poly_10 8.52×.
* **Mutation-proved — 16 of 16 caught at verdict level:** compiling after the dynamic flag (the
  first assertz no longer moves), no static-procedure error, a new predicate left static, ISO
  built-ins modifiable, asserta at the end, no head arity check, no callable-atom check on the
  head's name, no cycle check, compileClause's two errors not raised, `rewrite_callable` not run or
  without its `atom` branch, `GD` not set, `clearTriedIndexes!`'s defect restored, the arity message
  dropped; and V5c simulated (a clause of `user` reaching a non-ISO built-in), which fails the
  interim's testset. Its first form, the table's ISO flag, never took effect in the warm daemon:
  `_PRED_TABLES` captured the table when it loaded, and Revise does not re-evaluate it.

**V9b — the unifications moved into the head: BUILT (2026-10-06)** (port_inventory row V9, its
split; the head-unification chunk's third commit; src/pl-comp.jl, pl-incl.jl, pl-global.jl). Decided
by the user, 2026-10-06 (4a, 5a; identity by position). Research and plan: the workspace's
`docs/research/v9-inline-unification/` (memo § A, `plan_commit3_moved.md`).
* **Ported:**
  * `optimise_unify` (a local-data flag, default true, pl-prologflag.c:2405); `compileClause` sets
    `head_unify` on static code under it (pl-comp.c:2017-2022; its SSU terms since SSU1).
  * The detection in `analyseVariables2`: a leading `=/2` at a control position is annotated
    (`annotate_unification`, `annotate_unify`, `is_argument_var`, pl-comp.c:750-797); `,` and `true`
    keep the run going; any other compound, an atomic goal, `;` and `\+` end it (1007-1011, 1047,
    1073-1080, 1108-1109).
  * The head code: `argMoveUnify` compiles the moved term as the head argument itself (3116-3119);
    `isUnifiedArg` makes the goal compile to nothing (4266-4270); `argUnifiedTo` and `CL_HEAD_TERMS`
    where upstream sets it (3100, 3127, 4252).
* **E1, ported AS IS until the 2026-10-11 sync** (user, 2026-10-06; upstream report #6, fixed
  upstream in `699e53c`: a variable goal ENDS the run now, here too): a VARIABLE goal did not end
  the run, so `c(X) :- G = var(X), G, X = a.` moved `X = a` past the meta-call. The kernel refuses
  a variable goal until V9, so the head code is pinned and compared with swipl's.
* **E2:** `CL_HEAD_TERMS` is not set by a use through `B_UNIFY_VC`, `B_EQ_*`, `B_NEQ_*` or a type
  test, as upstream; upstream report #7's fix (`27dd7c3`) sets it at every moved unification
  (taken at the sync), and its decompiler part comes with V9's decompiler.
* **DIVERGES:** the goal moved is identified by its ORDINAL among the body's `=/2` goals at control
  positions, counted alike by the analysis and the compiler, where upstream compares the address of
  its other side: the kernel's terms are values, and a term type may share structure
  (alt_interned). The term moved is kept in `compileInfo.arg_value` by the argument's slot (`VarDef`
  has no term type).
* **NOT PORTED:** SSU's moves (`?=>` always, `=>` never: ported in SSU1).
* **Gates:**
  * test/compile/test_body_code_swipl.jl, a new testset: 27 move cells from the research memo's
    probes, each identical to swipl's code (swipl compiles them through `assertz` into a fresh
    predicate, which compiles as static code). The same cells under `optimise_unify` false equal
    swipl's under the flag. A dynamic predicate does not move. E1 and the ends of the run at `;`
    and `\+` are pinned in the head code and against swipl. `CL_HEAD_TERMS` is pinned at upstream's
    three sites, and NOT set through `B_EQ_VC` (E2).
  * test/core_lang/test_head_unify_swipl.jl: the 22 body cases run with the flag on and off, each
    against swipl under the same flag, in every mode. A moved `X = f(X)` raises its occurs-check
    error from the head, naming the clause's predicate, as swipl's.
  * test/core_lang/test_rules_swipl.jl is unchanged and passes: the bench programs compile as swipl
    consults them.
* **Mutation-proved — 15 of 15 caught at verdict level** (reference term type, one warm file per
  mutant, the tree restored byte for byte after each):
  * nothing moving; a dynamic predicate moving; a variable goal ending the run (E1 "fixed");
  * an atomic goal not ending it; `true` ending it;
  * the reversed side not tried; a second `=` moving again; `X = Var` moving;
  * the moved goal compiled in the body too; `isUnifiedArg` ignoring which goal; the term moved
    twice; `CL_HEAD_TERMS` not set by a head `H_VAR`;
  * nothing moving, seen at run time (the three-mode differential).

  `;` and `\+` not ending the run SURVIVED at first. The pins' branches held an atomic goal, which
  ends the run anyway. The memo's own probes, `(X = a ; X = b)` and `\+ X = a`, discriminate:
  re-run with them, both were caught.

**V9a — unification and comparison inline in a body: BUILT (2026-10-06)** (port_inventory row V9,
its split; the head-unification chunk's second commit; src/pl-vmi.jl, pl-wam.jl, pl-comp.jl,
pl-funct.jl, pl-global.jl, pl-ext.jl). Decided by the user, 2026-10-06 (1a, 2a, 3a). Research and
plan: the workspace's `docs/research/v9-inline-unification/`.
* **Ported:**
  * 16 instructions (vmi:1159-1529, 2856, 3154, 3174): `B_UNIFY_FIRSTVAR`, `B_UNIFY_VAR`,
    `unify_var_cont`, `B_UNIFY_EXIT`, `B_UNIFY_FF`/`VF`/`FV`/`VV`, `debug_equals2`, `B_UNIFY_FC`/`VC`,
    `B_EQ_VV`/`VC`, `B_NEQ_VV`/`VC`, `C_VAR`, `I_FAIL`, `I_TRUE`.
  * Their emissions, as upstream decides: `compileBodyUnify`, `compileBodyEQ`, `compileBodyNEQ`,
    `skippedVar` (c:4172-4465). `always` and `compileTypeTest` under `optimise` (`I_TRUE`/`I_FAIL`,
    then a first occurrence's `C_VAR`); the goals `true` and `fail` (c:3527-3533).
  * `GD->procedures.equals2`, set where upstream sets it: `setBuiltinPredicateProperties`
    (`LOOKUPPROC(equals2)` in `system`, pl-ext.c:367), at the end of `initBuildIns`.
* **The slow path (2a).** Under `occurs_check` `true`/`error` upstream's `LD->slow_unify` holds, and
  every `B_UNIFY_*` writes the two arguments of `=/2` above `lTop` and calls it (`debug_equals2`). An
  error's context is therefore `=/2`, as swipl's (`system:(=)/2` once V5c qualifies contexts). After
  `B_UNIFY_VAR`, the head code then runs in READ mode over the fresh second argument, where upstream
  writes: it builds the term as a head argument is built under those flags (decision 3), so the VM
  still never writes a head in write mode under `true`/`error`, and `H_VAR`'s assert stands
  (`# DIVERGES`).
* **`B_UNIFY_FIRSTVAR` (3a).** The slot gets a fresh variable and the term is built into one holder
  cell of the builder, which `B_UNIFY_EXIT` binds the variable to; upstream points the slot at the
  compound at once (`# DIVERGES`, decision 2: one trail entry and one builder cell upstream does not
  need). A use of the variable inside the term reads the fresh variable, so `X = f(X)` is cyclic.
* **NOT PORTED:** `CHECK_WAKEUP` (no attributed variables); the `vmi_builtin=false` branches of
  `B_EQ_*`, `B_NEQ_*`, `I_TRUE`, `I_FAIL` (only the debugger clears the flag); `isUnifiedArg` and
  `CL_HEAD_TERMS`, the moved head unifications, until V9b; the atom registration of a constant
  operand (no atom GC).
* **Gates:**
  * test/compile/test_body_code_swipl.jl: every `=`, `==` and `\==` cell is compiled now, and its
    code is identical to swipl's: 15 instructions each reached by a cell, `[]` written as swipl writes
    it (`?:[]`). Under `optimise`, all 121 type-test cells and the `==`/`\==` cells are identical to
    swipl's under the flag. The moved cells are identical to swipl's under `optimise_unify` false, as
    the kernel compiles until V9b. Still refused at that step: `B_ARG_*`, `I_CALLCONT`, `I_SHIFT`, `I_SHIFTCP`
    (`B_ARG_CF` and `B_ARG_VF` compile since ARGINL, the block after P1's `arg/3` bullet below).
  * test/core_lang/test_head_unify_swipl.jl, a new testset: 22 cases of body unification, compared
    with swipl consulting the same clauses (`optimise_unify` false until V9b) in every
    `occurs_check` mode, the context's `system:` stripped until V5c; every instruction of the
    family compiled. PINNED (3a): `X = f(X)` with `X` first is cyclic under `false`, fails under
    `true`, and raises `error(occurs_check(…), context((=)/2, _))` under `error`; the cyclic term
    compared with itself and with another equal cyclic term (`==`, `compare/3` gives `=`).
  * tools/bench.jl: a new case, `unify inline ×1000, body`.
* **Mutation-proved — 15 of 15 caught at verdict level** (reference term type, one warm file per
  mutant, the tree restored byte for byte after each):
  * FIRSTVAR without the holder (an acyclic `X = f(X)`), and no slow path under `true`/`error`
    (the pins);
  * the slow `B_UNIFY_VAR` in write mode, as upstream (the assert fires);
  * `B_UNIFY_VF`'s operands not swapped; `==` on a first occurrence without its `C_VAR`;
    `skippedVar!` not marking (the new cell `ub16`); `[]` written as an atom (eb6);
  * `B_UNIFY_VC` succeeding on a mismatch; `B_EQ_VV` and `B_NEQ_VC` inverted; `I_FAIL`
    continuing; `B_UNIFY_FF` not aliasing; `B_UNIFY_FV` not linking (the swipl differential);
  * under `optimise`, a type test's first occurrence without its `C_VAR`, and `always`'s
    `I_TRUE`/`I_FAIL` swapped (the type-test cells against swipl).

**S10 — the occurs-check error raised by the unifier: BUILT (2026-10-06)** (the divergence audit's
S10, docs/divergence_audit.md; the head-unification chunk's first commit, user 2026-10-06;
src/pl-prims.jl, pl-wam.jl, pl-fli.jl, pl-proc.jl, pl-comp.jl). Research: the workspace's
`docs/research/v9-inline-unification/` (both memos, § C).
* **Ported:** `failed_unify_with_occurs_check` raises the error itself, as upstream
  (pl-prims.c:666-686): `PL_error(ERR_OCCURS_CHECK, Var, Term)`, the result false, the error
  pending. The Julia `OccursCheckError` and the wrapper that turned it into the Prolog error
  (`_unify_ptrs_raising`) are gone; `H_VAR`, `PL_unify`, `can_unify(…, ex)` and `unifiable/3` call
  `unify_ptrs` directly, as upstream's do.
* **What follows from "false, the error pending", each as upstream:**
  * `unify_all_trail_ptrs` undoes only when no exception is pending (pl-prims.c:4164-4185). Not
    observable today: `unify_with_occurs_check` undoes before it raises (mutant MS8, equivalent).
  * The term-level `\=` and `?=` fail with the error pending, as their predicates raise it; before,
    a failed unification read as "cannot unify".
  * `retract/1` stops at a pending exception (pl-proc.c:3240-3241); `retractall/1` returns false,
    stopping on a head's error or a failed retract with an exception (pl-proc.c:3341-3370).
  * `clause/2` does NOT stop. Upstream raises the error in `unify_head`, after `decompile`, and
    checks `exception_term` only when `decompile` fails (pl-comp.c:7402-7435). swipl 10.1.16, probed
    with `q(Y, Y). q(a, f(a)).` and `clause(q(A, f(A)), B)` under `error`, answers from the second
    clause and warns that the exception was not cleared.
* **NOT PORTED:** `blockGC`/`unblockGC` around `PL_error`; they hold off the stack garbage
  collector, which the kernel does not have until G1.
* **Gates:**
  * test/core_lang/test_occurs_check.jl: upstream's `occurs_check_error` units read the ball
    pending in `ld` (`error(occurs_check(V, T), _)`) after the call fails.
  * test/core_lang/test_unify_swipl.jl: the live differential reads "error" from the pending
    exception and clears it before the next pair (`PL_error` never overrules one); a new testset
    pins the term-level `\=` and `?=`.
  * test/db/test_clause_variables.jl: retract, retractall and clause against swipl's probed
    behaviour.
  * test/test_port_check.jl: a `# DIVERGES (interim, …)` marker naming a decided question is stale
    (user, 2026-10-06), so MARKER-STALE provably covers the annotated form.
* **Mutation-proved — 13 of 14 caught at verdict level** (reference term type, one warm file
  per mutant, the tree restored byte for byte after each). Caught:
  * the unifier raising nothing, seen both from test_occurs_check.jl and from the VM's
    head-unification differential;
  * the term-level `\=` and `?=` reading a pending error as "cannot unify";
  * retract/1 going on past the error, retractall/1 ignoring it, clause/2 stopping at it;
  * `=/2` losing the error `PL_unify` leaves pending (the live first-users differential);
  * a marker that needs a colon (the new `(interim, …)` fixture).

  **MS8 is EQUIVALENT:** `unify_all_trail_ptrs` undoing whatever happens. The only exception raised
  inside the unification is the occurs-check error, and `unify_with_occurs_check!` undoes its
  bindings before it raises; the variable path binds nothing. So on every path the kernel reaches,
  the conditional undo has nothing to keep. It stays upstream's, for an exception that was pending
  beforehand.
* **Also proved here, after the fact, for `95064ce`**, which was committed without mutants:
  MARKER-STALE's question rows. A question row not read as a plan row, `DECIDED` not counted as
  done, a marker's question not read as a wait, a question given a step's advice: 4 of 4 caught.

**V6b2 — the other goals compiled inline, as upstream decides: BUILT (2026-10-06)** (port_inventory
row V6, its split; src/pl-comp.jl, pl-funct.jl, pl-incl.jl). From the cut memo (scratchpad
`V6_memo_cut.md` § 5, Q-1 (a)). V2's interim refused these functors whole (choice Q5). It is gone:
every O_COMPILE_IS functor now gets upstream's own decision.
* **Ported:**
  * compileSubClause's O_COMPILE_IS chain (c:3488-3517), in upstream's order. Its functors are
    named in the global data (`SubClauseNames`: `atom_equals` … `atom_arg`, which replace the
    `inline_functors` set).
  * `compileBodyUnify`, `compileBodyEQ`, `compileBodyNEQ`, `compileBodyArg3`,
    `compileBodyCallContinuation` and `compileBodyShift`. Every emission is of an instruction V9
    brings (`I_TRUE`, `I_FAIL`, `C_VAR`, `B_UNIFY_*`, `B_EQ_*`, `B_NEQ_*`, `B_ARG_*`, `I_CALLCONT`,
    `I_SHIFT`, `I_SHIFTCP`), and throws `NotPortedError` naming it. Each `false` is upstream's, and
    compiles as a call.
    (Since ARGINL `compileBodyArg3` emits `B_ARG_CF` and `B_ARG_VF` and no longer throws.)
  * `is_portable_constant` (c:269-290), over the tagged-word rule. Under `portable_vmi` an integer
    is portable within -2^23 <= i < 2^23 since TAG1 (8 mask bits; ±2^24 with 7, V10.1.20), because its WORD
    `i << 8 | TAG_INTEGER` must survive int32.
  * pl-data.h's `isAtom` (a symbol, or a kernel-only value, which is a non-text blob) and
    `isTaggedInt` (the tagged range: an `Int64` past it is an indirect in SWI).
* **The fall-backs, now calls:**
  * `Term = Term`;
  * `==` and `\==` on a void side, a non-portable constant (a compound, a float, a string, an
    integer outside -2^23 <= i < 2^23 or past the tagged range) or two non-variables;
  * `arg/3` in any shape but `arg(Int, Seen, First)` and `arg(Seen, Seen, First)`;
  * `$call_continuation/1`, `$shift/1` and `$shift_for_copy/1` on anything but a seen variable.

  `=`, `==` and `\==` are registered, so their calls run as swipl's do.
* **NOT PORTED: the unifications moved to the head** (`optimise_unify`, swipl's default). In swipl,
  `p(X) :- X = f(a), …` compiles to head code. The kernel compiles what swipl compiles with the flag
  false, which is a `B_UNIFY_*`, refused. So no clause compiles to code that differs from swipl's.
* **Interim (pinned):** `arg/3` is nondeterministic (`PL_FA_NONDETERMINISTIC`), a foreign predicate
  that V9 brings. Its fall-back calls compile as swipl's do, and raise
  `existence_error(procedure, arg/3)` until then. The same holds for `$call_continuation/1` and
  `$shift/1` (delimited continuations, V9).
* **Gates:**
  * test/compile/test_body_code_swipl.jl, three term types:
    * 53 decision cells, one exit of a compiler each, tied to swipl. The kernel refuses exactly the
      inline cells, and swipl's code has the instruction; every call cell's code is identical to
      swipl's.
    * The boundary cells: ±2^24, 2^60, 2^57 (past the tagged range), `[]` and `-1`.
    * Under `optimise`, the void and first-occurrence cells are refused (`I_TRUE`/`I_FAIL`).
      Without `portable_vmi`, every tagged integer is portable.
    * The two moved-to-head cells are refused, and swipl compiles them as head code (probed).
    * A goal of the same name and another arity (`=/1`, `=/3`, `==/1`, `arg/2`, `$shift/2`) is a
      call of a user predicate.
    * The refusal testset loses `X == a` and `arg(1, X, Y)` with voids: they are calls now, as in
      swipl.
  * test/core_lang/test_rules_swipl.jl, three term types: 15 goals through the fall-back calls of
    `=`, `==` and `\==`, every answer and its determinism swipl's. `arg/3`'s interim is pinned.
* **Mutation-proved — 20 of 20 caught at verdict level** (baseline 43 s after a restart, limit 360 s). The mutants: `Term = Term` refused; `=` with a void side falling back to a call; `X = X` taken for two variables (caught by the coverage check, which needs each emission named); `==` on a void side refused; `const == Var` not compiled inline; a void side under `optimise` not refused; `\==` dispatched to `compileBodyEQ`; `is_portable_constant` ignoring `portable_vmi`, and each bound off by one; `isAtom` without `[]`; `isTaggedInt` taking any `Int64`; `arg/3` without each of its three first-occurrence tests; `$call_continuation` on a first occurrence; `$shift_for_copy` taken as `$shift`, or not dispatched; and `=/2` and `arg/3` dispatched whatever the arity (caught by the other-arity calls).
* **Also in this commit:** docs/upstream_reports.md: #4 reported to the maintainers by email, #5
  filed as swipl-devel#1535 (both 2026-10-06).
* **Not here:** the instructions themselves (V9); then the gate split, the divergence audit and R1,
  in that order (user, 2026-10-06).

**V8 — `A_ADD_FC`, the shifts, and the `poly_10` milestone: BUILT (2026-10-06)** (port_inventory
row V8; src/pl-wam.jl, pl-vmi.jl, pl-comp.jl, pl-arith.jl, pl-gmp.jl, pl-error.jl). **MILESTONE:
`poly_10` runs, and every answer and its determinism are identical to swipl's** (swipl consulting
bench/programs/poly_10.pl). **All four bench programs now run identically to swipl.**
* **Ported:**
  * `A_ADD_FC` (vmi:4084-4163), `M is N-1` compiled inline:
    * its fast path is an `Int64` in the tagged range (upstream's `isTaggedInt`), so the sum
      cannot overflow;
    * its slow path evaluates the operand (`evalExpression`) and adds (`ar_add_si`). Its error names
      the CLAUSE's predicate, as upstream's does (`p/2`, where a call of `is/2` names `is/2`);
    * NOT PORTED: the `vmi_builtin=false` branch, which only the debugger and coverage take.
  * `compileSimpleAddition`'s emission (c:3666), refused since V6c2. Its integer operand is a
    literal-table index, as every literal operand is (`# DIVERGES`).
  * `>>` and `<<`: `ar_shift`, `ar_shift_left`/`right`, `shift_to_far`, `toIntegerNumber`,
    `ar_sign_i`, `MSB64`. A left shift's size is checked before GMP is asked
    (`O_BIGNUM_PRECHECK_ALLOCATIONS`, on upstream).
  * The integer size checks: `int_bits_ok` and `check_int_bits` (pl-arith.c), and `maxBigIntSize`
    and `MPZ_MAX_BYTES` (pl-gmp.h). V6c1's `check_int_bits` accepted every size. GMP aborts on a
    number it cannot hold, so the check is upstream's now: the stack limit, in bytes.
  * `PL_error`'s `ERR_AR_TYPE`: `type_error(integer, 1.5)`, in the shift's own context.
* **Found while building it:** Julia's `sign` of a `BigInt` is a `BigInt`, an allocation the static
  gate caught. `ar_sign_i` reads the sign with `cmp(x, 0)`, as GMP's `mpz_sgn` reads the size field.
* **Interim (`# DIVERGES`, pinned by a test):** `int_too_big` raises `NotPortedError` where upstream
  raises the global stack's resource error. That error's context is a dict (the user's Q-B), on a
  stack the kernel does not have (Q-C). The query closes, as on every Julia exception (decision 1),
  and GMP is never asked.
* **Gates:**
  * test/core_lang/test_rules_swipl.jl, **poly_10** (three term types): `test_poly`, `pt(1)`,
    `pt(2)`, `pt(3)`, `pt(10)`, `poly_10` and `top`. Every answer is identical to swipl's, and every
    call is deterministic, as in swipl.
  * test/compile/test_body_code_swipl.jl: poly_10.pl's clauses compile to code identical to swipl's,
    `A_ADD_FC` and its literal included. Every `is/2` cell compiles now. The column that said
    "refused" now says "has `a_add_fc`", and is tied to swipl.
  * test/core_lang/test_arith_swipl.jl:
    * the live differential draws shifts (amounts -70 to 100), and compares a float by its bit
      pattern inside an error term too;
    * A_ADD_FC's fast and slow paths: the tagged boundary, `typemin(Int64)`, a rational, a float and
      a one-character string; its error's context;
    * an integer over 10000 bits, the shifts too far, and the floor of a big integer's right shift,
      each pinned to swipl.
  * tools/bench.jl: a `poly_10` case.
* **Static:** every new method is in the manifest. A_ADD_FC's fast path builds the sum's term
  (`mk_gnd`), which allocates by nature for DefaultTerm, as the builders do. So the fast path is
  not in the call path's allocation-free set.
* **Mutation-proved — 20 of 20 caught at verdict level** (baselines 48 s and 63 s after a restart, limit 360 s). The mutants: A_ADD_FC's fast path adding one more, or taking every `Int64` (the tagged test dropped); its slow path skipping the addition, or writing the source's slot; `ar_add_si` subtracting after an overflow, adding to a rational's numerator only, or subtracting from a float; `compileSimpleAddition` emitting nothing, or dropping a difference's sign; `>>` shifting left; a big integer's right shift truncating instead of flooring; an `Int64` right shift by 64 or more giving 0 for a negative; `toIntegerNumber` converting a float unasked; `ERR_AR_TYPE` naming the other shift, or expecting `evaluable`; `shift_to_far`'s direction reversed; `ar_shift` without its zero check; `int_bits_ok` without the stacks-limit bound; `ar_sign_i` of a big integer always 1; and `>>` missing from `ar_funcdefs`, restarted before its run (a load-time table). **Two NOT RUN, on purpose:** `int_bits_ok` always true, and `maxBigIntSize` without the stacks limit. Either makes `1 << (1 << 40)` ask GMP for 128 GiB, which would exhaust the machine; the testset's `@test_throws` pins both bounds.
* **Not here:** the other inline compilers' decisions (V6b2), then the reader and writer (R1).

**V7 — the `qsort` milestone: REACHED (2026-10-06)** (port_inventory row V7). As the row foresaw,
nothing new was needed: `=</2` is V6c1's built-in, called from a body, and the cut after it is
V6a's. **qsort's answer and its determinism are identical to swipl's** (test_rules_swipl.jl, three
term types), and so is `partition/4` on its own. qsort's `partition/4` stays flat, as V4b's
concatenate does: on 10^3, 10^4 and 10^5 elements it reaches one high-water mark, through both its
clauses. The check can fail — without the last-call optimisation the mark grows. tools/bench.jl
gains a `qsort` case. No code changed, so there were no mutants. The building blocks were proved in
V6a (the cut) and V6c1 (`=</2`); the flatness test carries its own negative control.

**V6c2 — arithmetic in a body, and the `derive` milestone: BUILT (2026-10-06)** (port_inventory row
V6, its split; src/pl-comp.jl, pl-funct.jl). **MILESTONE: `derive` runs, and every answer and its
determinism are identical to swipl's** (swipl consulting bench/programs/derive.pl). It is the first
bench program with cuts, a type test and `is/2` in its bodies.
* **Ported:**
  * compileSubClause's ARITH_F branch (c:3474-3482), upstream's decision. `is/2` tries
    `compileSimpleAddition` (c:3641-3688): `NewVar is Var +/- SmallInt`, with the arguments swapped
    for `+`. Its one emission, `A_ADD_FC`, is V8's and is REFUSED (`NotPortedError`) wherever
    upstream would emit it. Every other shape, and every comparison, compiles as a call of the
    built-in. Under `optimise`, upstream compiles arithmetic inline (`compileArith`), which is
    refused (the memo's Q-AR3).
  * `registerArithFunctors` as a set of keys (no functor table); `is/2` leaves the refused set.
* **Gates:**
  * test/compile/test_body_code_swipl.jl:
    * derive.pl's clauses, as swipl consults them, compiled to identical code;
    * thirteen `is/2` and comparison cells, each verdict tied to swipl: compiled ⇒ identical code;
      refused ⇒ swipl's code has `a_add_fc`. The cells cover the result in the head; `Var - 1`,
      `Var + 1` and `1 + Var` (swapped); `1 - Var` (not swapped); a non-portable constant; the
      variable a first occurrence; a float; another function; a void result; a chain; a comparison;
      `=:=`;
    * the refusal testset no longer lists `X is Y+1` with voids, which swipl compiles as a call.
  * test/core_lang/test_rules_swipl.jl: **derive** (three term types). The three bench inputs, a
    failing `d(x^a, x, D)` (the cut precedes `integer/1`), `d(x, x, D)`, `d(3, x, D)`, `ops8`,
    `log10`, `divide10` and `top`. Every answer is identical to swipl's, written in functional
    notation on both sides, and every call is deterministic, as in swipl.
  * tools/bench.jl: a `derive` case — the kernel's `top`, swipl's `ops8, log10, divide10` from the
    same file.
* **Mutation-proved — 7 of 7 caught at verdict level** (baseline 35 s after a restart, limit 360 s): `compileSimpleAddition` never matching; swapping a difference too; taking any small integer (the portable test dropped); taking a first occurrence; taking a result in the head (caught by derive.pl's own code: its `N1 is N-1` would be refused); no ARITH_F branch; `optimise` not refusing compiled arithmetic.
* **Not here:** `A_ADD_FC` (V8, poly_10); the other inline compilers' decisions (V6b2); qsort (V7).

**V6c1 — arithmetic at run time: BUILT (2026-10-06)** (port_inventory row V6, its split; src/pl-gmp.jl
and src/pl-arith.jl NEW; src/pl-error.jl, pl-incl.jl, pl-prims.jl, pl-global.jl, pl-ext.jl,
default_term.jl). From the arithmetic memo (scratchpad `V6_memo_arith.md`). `is/2` and the six
comparisons run as built-ins. Compiling them from a clause body is V6c2.
* **Ported:**
  * the number core (pl-gmp.c), as `number` records (pl-incl.h's `numtype`, `number`):
    * reading and writing terms: `get_rational`, `get_number`, `put_number`, `put_mpz`;
    * `PL_unify_number`, where a bound float compares by its bit pattern;
    * the promotions: `promoteToMPZNumber`/`MPQ`/`Float`, `promoteNumber`,
      `make_same_type_numbers`, `same_type_numbers`;
    * `cmpNumbers` and `cmpFloatNumbers`, where an integer meets a float AS A DOUBLE: not exact,
      as upstream;
    * `mpz_to_double` and `mpz_fdiv`/`mpq_to_double`, rounded to nearest as upstream rounds;
  * evaluation (pl-arith.c):
    * `valueExpression` and `evalExpression`, last argument first, with upstream's cycle check
      every 1024 compounds;
    * `getCharExpression` and `arithChar` for one-character strings and `[Code]`;
    * the functions the programs reach — `pl_ar_add`, `ar_minus`, `ar_mul`/`mul64`, `ar_u_minus`,
      `ar_u_plus` — with overflow promoting to a big integer;
    * `check_float` under upstream's default flags;
    * `ar_compare` and `compareNumbers`;
    * the seven PRED_IMPLs, registered before pl-prims.c's, as pl-ext.c does;
  * `PL_error`: the arithmetic codes (`ERR_NOT_EVALUABLE`, `ERR_AR_UNDEF`/`OVERFLOW`/`UNDERFLOW`/
    `RAT_OVERFLOW`) and upstream's leading `pred`, `arity`, `msg`. They are `String`s, empty for
    upstream's NULL, because three `Union` arguments would dispatch at run time (the static gate
    caught it).
* **Found while building it:**
  * GMP's comparisons return ANY sign, and upstream normalises them (`SCALAR_TO_CMP`). The first port
    returned Julia's `cmp` of two rationals as is, which gave 2, read as "not equal". The live
    differential caught it: five comparisons between a rational and an integer said `false` where
    swipl said `true`.
  * `mpz_to_double(0)`: upstream's comment says "a != 0", yet a big-integer 0 does reach it from
    inside an expression. It returns 0.0 because `sa - mpz_scan1(0)` WRAPS in `size_t`. Julia's
    `trailing_zeros(big(0))` throws, so the wrap is written out (probed: swipl compares such a 0
    correctly).
* **Interims (`# DIVERGES`, each pinned by a test, each the user's open question):**
  * **Q-AR1:** a result `DefaultTerm` cannot hold (`BigInt`/`Rational{BigInt}`) raises a Julia
    `ArgumentError`, and the query closes. A compile-time payload check (`_holds_payload`) folds the
    branch away for a type that holds them.
  * **Q-AR7:** `[Atom]` is refused (`NotPortedError`): the term interface has no atom text.
  * **Q-AR8 (NEW):** the cycle is detected as upstream detects it, but the error's ball holds the
    rational tree. A ball is resolved into an interface term (decision 1), which a rational tree does
    not have (V5a1), so `resolve_term` raises.
* **Kernel-only terms (Q-AR5), `# DIVERGES`:** a `NUM_OTHER` value is `type_error(evaluable, V)`; a
  `$expr/n` evaluates its arguments, then is not evaluable (`'$expr'/n`).
* **Gate — NEW test/core_lang/test_arith_swipl.jl** (three term types, a payload with `BigInt` and
  `Rational{BigInt}`):
  * SWI's own test_arith.pl units that need only what is ported: arith_1/2/4, cmp_1, add_promote1/2,
    neg_1, neg_promote, ar_add_ui, mpz_to_int64, minint and maxint promotion ×6 each;
  * the error order, formals, contexts and messages (the memo's probes), pinned;
  * a bound left side of `is/2` (`1 is 1.0` and `-0.0 is 0.0` fail);
  * a big integer between two doubles, rounded to the nearer;
  * the comparison's left side evaluated first;
  * a LIVE differential of 600 random `is/2` goals and 300 random comparisons. The leaves sit at the
    Int64 and tagged boundaries and include big integers, floats with `-0.0`, rationals, strings and
    planted errors. Every value, every error formal, context predicate (module stripped) and message
    is identical to swipl's, 123 of them errors. Both sides print a structural encoding, and a float
    is compared by its bit pattern.
* **Static:** every new method in the manifest; the arithmetic is checked over DefaultTerm, its big
  results folded to the interim.
* **Mutation-proved — 14 of 14 run, all caught at verdict level** (baseline 49 s after a restart, limit 360 s). The mutants: evaluating the first argument first; the rational comparison without `SCALAR_TO_CMP` (the defect found while building); `+`, `-`, `*` and unary `-` wrapping instead of promoting; a big integer truncated to a double instead of rounded; `PL_unify_number` comparing floats by value; `check_float` letting an infinity through; a function found whatever its arity; a string of any length taken as its first character; `compareNumbers` evaluating the right side first; `=<` taken as `<`; `mpz_fdiv`'s hard case truncating. **One NOT RUN, on purpose:** removing the cycle check. `is/2` on a rational tree then never ends, and its term stack grows by gigabytes a second, so the run would exhaust the machine's memory before any timeout. The check is the only way such an evaluation terminates, and the cyclic test pins it.
* **Not here:** compiling arithmetic in a body, so `derive` runs (V6c2); `A_ADD_FC` (V8); `>>`,
  `<<` and every other function (when a program needs them); `optimise=true`'s inline arithmetic
  (memo Q-AR3).

**V6b1 — the type tests: BUILT (2026-10-06)** (port_inventory row V6, its split; src/pl-comp.jl,
pl-funct.jl, pl-wam.jl, pl-vmi.jl, pl-prims.jl, pl-fli.jl, pl-incl.jl, pl-global.jl). From the cut
memo (scratchpad `V6_memo_cut.md` § 4-5). `derive`'s clause 5 has `integer(N)`, so `derive` did not
even compile before this step.
* **Ported:**
  * **at compile time — upstream's own decision:** `compileBodyVar1`, `compileBodyNonVar1`,
    `compileTypeTest`, `type_tests[]` with `compileBodyTypeTest`, and `always`, hooked into
    `compileSubClause` where upstream's `O_COMPILE_IS` chain tests them. A type test compiles to its
    `I_<TEST>` on a variable already seen (a head argument, a head-subterm variable, an earlier body
    occurrence). Every other shape — a first occurrence, a void, any non-variable — is a CALL of the
    predicate, because `always` falls back unless `optimise` is on.
  * **the compile-time flags:** the compiler now takes `ld`, as upstream's `DECL_LD` compile
    functions read LD. A new LD flag `optimise` (default off, as without `-O`) sits beside
    `portable_vmi`. Under `optimise` upstream emits `I_TRUE`/`I_FAIL`/`C_VAR`, which are V9's; those
    emissions are refused (`NotPortedError`). `always`'s style-check warning is not ported (the
    compiler has no warnings).
  * **at run time:**
    * the instructions `I_VAR`, `I_NONVAR`, `I_INTEGER`, `I_RATIONAL`, `I_FLOAT`, `I_NUMBER`,
      `I_ATOMIC`, `I_ATOM`, `I_STRING`, `I_COMPOUND` and `I_CALLABLE` (codes 74-84, pl-vmi.c's order),
      the nine through upstream's `TYPE_TEST` macro. `FASTCOND_FAILED` is `BODY_FAILED`, since only
      `C_FASTCOND` (V9) sets `fast_condition`. NOT PORTED: the `vmi_builtin=false` branch (only the
      debugger and coverage clear it).
    * pl-data.h's tests over the term interface's kinds: `canBind`, `isTextAtom`, `isRational`,
      `isFloat`, `isString`, `isTerm`, `isInteger`, `isNumber`, `isAtomic`; pl-fli.c's `isCallable`.
  * **the predicates a fall-back calls:** pl-prims.c's eleven type checks and `\==`, with the FLI's
    `PL_is_*`. They are registered in upstream's table order and flags: ISO, except `rational/1` and
    `string/1`.
* **Settled from the memo** (its open questions, by the rulebook):
  * `var/1` and `nonvar/1` are V6's, inside the row's own instruction range (Q-2);
  * the predicates are registered (Q-4);
  * kernel-only terms follow the kernel's existing decisions, `# DIVERGES` (Q-5): a `$expr/n`
    compound is a compound but not callable; a `NUM_OTHER` value is atomic and nothing else;
  * the coverage lives in the test, never in the compiler (Q-6);
  * `FASTCOND_FAILED` is `BODY_FAILED` (Q-7).
* **Known gap, pinned:** a body CALL of `rational/1` or `string/1` resolves to `user` and raises
  `existence_error`, because `lookupBodyProcedure` binds only ISO built-ins. They wait for module
  resolution (V5c, Q-A).
* **Gates:**
  * test/compile/test_body_code_swipl.jl: all eleven tests × eleven argument shapes (the probe's
    nine, a float and a string). The class of each cell is asserted (inline on argvar, headvar,
    notlast; a call elsewhere), and its code == live swipl's. A goal of a type test's NAME with arity
    2 is a user call, as in swipl. Under `optimise`, the fall-back cells are refused. The refusal
    testset no longer lists `integer(X)`.
  * NEW test/foreign/test_typetests_swipl.jl (three term types): the registration, and the truth
    table of the eleven tests on thirteen values, three ways — called, inline (the instruction
    asserted present) and as a body call. It is pinned to swipl and compared with a live swipl,
    together with the kernel-only rows.
  * test/core_lang/test_rules_swipl.jl: type tests in the random-rule differential. An inline test
    fails into the frame's own clause choice point (shallow backtracking) and into a callee's (deep);
    the fall-back calls are covered too. 384 queries, 654 answers == swipl, with V4b's corpus kept
    (the added queries' random values come from the V6 generator).
  * test/foreign/test_builtins_swipl.jl: `\==` joins the first users' live differential (600 random
    goals × 3 modes).
* **Static:** every new method in the manifest; the eleven labels join the call path that must not
  allocate, their tests among its checked callees. The coverage gate caught an inner closure in
  `_subclause_names`; it is now the top-level `_name_key`.
* **Mutation-proved — 16 of 17 caught at verdict level; 1 EQUIVALENT, argued** (baselines 14-46 s after a restart, limit 360 s). Caught:
  * a first occurrence compiled inline; `always` claiming the outcome is known; `var/1` not hooked; the arity check dropped; `type_tests`' entries swapped; the operand off by one; `always` ignoring `optimise`;
  * `I_INTEGER` testing `isRational`; `I_VAR` and `I_NONVAR` inverted; `isTextAtom` accepting `[]`; `isCallable` accepting a non-symbol head; `isAtomic` counting a compound; `PL_is_rational` answering `isInteger`;
  * `rational/1` registered as ISO. This one needed a daemon restart BEFORE its run: the table feeds load-time constants, which Revise does not re-evaluate (V5a2's dispatch-tree lesson, again);
  * `\==` answering as `==`.

  Equivalent: **a failing inline test backtracking deep instead of shallow.** For the frame's own clause choice point, `deep_backtrack`'s `CHP_CLAUSE` branch pops it, takes the next clause and pushes a new one at `argFrameP(FR, variables)` with the same mark after `Undo`. That is the state `shallow_backtrack` reaches by moving it there; upstream's shallow path is the fast path of the deep one for this case (vmi:6652-6731, 6876-).
* **Not here:** the other inline compilers' decisions — `=/2`, `==/2`, `\==/2`, `arg/3`,
  `$call_continuation/1`, `$shift/1` — still refused whole (V6b2, after V6c); arithmetic and `derive`
  (V6c).

**V6a — the cut: BUILT (2026-10-06)** (port_inventory row V6, its split; src/pl-wam.jl,
src/pl-vmi.jl). The first step of V6, from the two V6 research memos (scratchpad
`V6_memo_cut.md`, `V6_memo_arith.md`). Without `I_CUT`, `derive` gives WRONG answers, not merely
extra choice points: clause 9's cut is what removes clause 10, so `d(x, x, D)` would answer
`D = 1` and then `D = 0`.
* **Ported:** `I_CUT` (pl-vmi.c), as is:
  * clear `FR_SSU_DET`;
  * nothing to do when the newest choice point is not newer than the frame;
  * otherwise `discardChoicesAfter(FR, FINISH_CUT)` between `SAVE_REGISTERS` and `LOAD_REGISTERS`,
    then `lTop` lowered to the clause's variables (`argFrameP(FR, CL->variables)`), `ARGP` at
    `lTop`, and `THROW_EXCEPTION` if one is pending.

  The lowering drops the records of the discarded choice points and frames (decision 3). NOT PORTED:
  the debugger branch (its cut ports since S13TRC1). `discardChoicesAfter` was already ported (for `PL_cut_query`/`PL_close_query`
  and the throw path); the cut is the first caller that discards callee frames holding choice
  points.
* **Gate — test/core_lang/test_rules_swipl.jl** (three term types):
  * where the next frame lands after a cut, pinned to swipl and live (scratchpad `v6a_cut/cutpos.pl`,
    stable over runs). It lands 10 positions above the clause's frame (the header plus two
    variables) when the cut discards a callee's choice point, the clause's own clause choice point,
    or a callee frame that holds choice points. Without the cut it lands at 27 and 19. It is read as
    MQ6 reads positions, with a stand-in `prolog_current_frame/1` until V5c.
  * the random-rule differential with `!`: a cut placed in 35% of the random bodies, by a separate
    generator so the rest of V4b's corpus is unchanged. Fixed clauses cover each path: a cut after
    a non-deterministic call, mid-body, first, with nothing to cut, the clause's own clause choice
    point, callee frames holding choice points, and a clause that shallow backtracking moved to.
    240 queries, 444 answers, every answer and its determinism identical to swipl; `I_CUT` joins the
    family the corpus must compile.
* **Static:** `I_CUT` joins the call path whose labels must not allocate (static_analysis_body.jl),
  with `discardChoicesAfter` and the register save/load among its checked callees.
* **Mutation-proved — 6 of 10 caught at verdict level; the other 4 EQUIVALENT, each argued from the code and one measured** (baseline 21 s after a restart, limit 360 s). Caught: no `lTop` lowering, the age test inverted, `discardChoicesAfter` keeping the last choice point it reaches, `ARGP` not reset, cutting from the parent frame, the cut doing nothing. Equivalent:
  * **the early return removed.** When no choice point is newer than the frame, `discardChoicesAfter` returns at once, and `lTop` and `ARGP` already sit where the cut puts them. MEASURED by a temporary probe over the gate: 17 early returns, all 17 with `lTop` and `ARGP` in place; 82 discarding cuts.
  * **`discardFrame` skipped.** It only clears the frame record's `clause`. The lowering right after drops the record, and clause GC's frame scan reads live records only.
  * **a pending exception ignored.** `exception_term` is set only by `PL_raise_exception`, and every raising path leaves for `b_throw` or clears it.
  * **`FR_SSU_DET` not cleared.** Nothing set it until SSU2. RETIRED by SSU2: `S_SSU_DET` sets it, and the mutant
    is killed by the guard form's `(G, !, B)` rows (test/core_lang/test_ssu_swipl.jl s50, d04; tools/mutants/SSU2.py
    SSU2-K1).
* **Not here:** the type tests and the inline-vs-call decision (V6b); arithmetic and the `derive`
  milestone (V6c); `I_CUTCHP` and the local cuts of the control constructs (V9).

**V5b — errors: the undefined procedure and the exception classes: BUILT (2026-10-06)**
(port_inventory row V5, its split; src/pl-modul.jl NEW; src/pl-wam.jl, src/pl-error.jl,
src/pl-fli.jl, src/pl-incl.jl). Built from the errors memo. Only the parts the memo and "SWI as is"
settle are here; the stack limit's `resource_error` waits for the user's Q-B (its context, a dict
upstream).
* **Ported:**
  * `S_UNDEF` (pl-vmi.c), its `unknown=error` branch. It names the caller (the parent frame's
    predicate, so the last-call optimisation decides it), lowers `lTop` to the arguments, pushes
    upstream's `CHP_DEBUG` choice point, raises `existence_error(procedure, Name/Arity)` inside its
    own foreign frame and goes to `b_throw`. The `unknown` flag is read through `getUnknownModule`
    (NEW src/pl-modul.jl, with `UNKNOWN_FAIL`/`_WARNING`/`_ERROR` from pl-incl.h). A module has no
    flags here, so the flag is always the default, `error`. The warning and fail branches cannot be
    reached and are not ported (`# DIVERGES`).
  * `PL_error`'s `ERR_UNDEFINED_PROC` (`Definition def, Definition clr`): the given caller replaces
    the running frame's predicate in the context, as upstream.
  * the exception classes: `except_class` (pl-incl.h), `classify_exception_p` (pl-fli.c) and
    `classify_exception` (pl-fli.h), AS IS, upstream defect #5 included (below; fixed upstream in
    `85d0cc2` and taken at the 2026-10-11 sync).
    `PL_raise_exception` now applies upstream's rule: a ball raised over a pending one replaces it
    only if its class is not lower. Before V5b every raise replaced.
* **Upstream defect #5, kept AS IS until the 2026-10-11 sync** (docs/upstream_reports.md;
  swipl-devel#1535, fixed in `85d0cc2`: `error(resource_error(_), _)` is `EXCEPT_RESOURCE` now,
  here too). As it was:
  `classify_exception_p` tests a resource error's formal for the ATOM `resource_error`, where
  pl-incl.h documents `error(resource_error(_), _)`. Every resource error swipl raises has the
  compound formal, so none is `EXCEPT_RESOURCE`: a real stack overflow's
  `error(resource_error(stack), _)` ranks as an ordinary error. swipl probed: `'$urgent_exception'/3`
  keeps a type error over it.
* **Gate — NEW test/foreign/test_exceptions_swipl.jl** (three term types):
  * an undefined procedure, pinned to libswipl through the C query API (scratchpad
    `v5err/qerr.c`): for the query's own call, a last call, a non-last call, and a call after a
    choice point, the return code, the next term reference (+46), the error term, the CALLER
    (`$c_call_prolog/0`, unqualified: Q-A), the exception pending or not under each flag
    combination, and the binding undone;
  * with `last_call_optimisation=false`, the last call keeps its parent as the caller (swipl live);
  * 10^3 raising queries leave every pool and the trail as they were;
  * the `CHP_DEBUG` choice point `S_UNDEF` pushes, for the undefined call's frame, read back from
    its record (only the debugger's retry reads it, as upstream; that is ported since S13TRC1);
  * the classes, as written, defect #5 included;
  * every ordered pair of 14 balls (one per class, plus the forms the arity and atom tests decide)
    against a LIVE swipl's `'$urgent_exception'/3`. The same table drives `PL_raise_exception`'s
    rule: `j` raised over `i` replaces it iff swipl's `'$urgent_exception'(j, i, U)` keeps `j`.
* **Static:** every new method in the manifest, with `except_class`'s generated hash.
* **Found while building it:** the functor test `_hasFunctor` was first typed `(p::T, name::T)`.
  The AltTerm runs failed at once, because an implementation's compound and symbol are different
  concrete types under one term type. It is untyped now, as the interface's other leaf readers are.
* **Mutation-proved — 14 of 14 caught at verdict level** (baseline 11 s after a restart, limit 240 s). The mutants: `S_UNDEF` naming no caller or its own frame's predicate as the caller, failing instead of throwing, or not lowering `lTop` to the arguments; `PL_error` ignoring the caller it is given; `PL_raise_exception`'s rule inverted, or keeping the old ball on an equal class; defect #5 fixed (the documented shape); `_hasFunctor` ignoring the arity or the name; `unwind(halt(_))` losing its class; `unwind(Atom)` taken as abort for any atom; the atom `time_limit_exceeded` losing its class. **One was BLIND until a direct test was added:** `S_UNDEF` without its `CHP_DEBUG` choice point. Nothing reads that choice point on the no-catcher path, so the test now reads back its record.
* **Not here:** the stack limit's `resource_error`, the spare stack and the overflow's context
  (Q-B); global-stack overflow (Q-C); `throw/1` (Q-D); the `unknown` flag's other values (they need
  module flags: V5c, Q-A); qualified contexts (Q-A); catch/3 (V9).

**V5a2 — the built-in call path: BUILT (2026-10-05)** (port_inventory row V5, its split; decision 5;
src/pl-ext.jl, src/pl-trace.jl NEW; src/pl-wam.jl, src/pl-vmi.jl, src/pl-incl.jl, src/SWI-Prolog.jl,
src/pl-fli.jl, src/pl-error.jl, src/pl-supervisor.jl, src/pl-comp.jl, src/pl-global.jl,
src/pl-prims.jl, src/pl-variant.jl). Built from the call-path memo and decision 5; only genuinely new
questions parked (session-log §0: Q-A..Q-D).
* **Ported:**
  * the types and flags — `term_t`, `fid_t`, `foreign_t`, `FTRUE`/`FFALSE`, `PL_FA_*`,
    `PL_extension`, `frg_code`, `foreign_context`/`control_t` (on the query record, pooled: upstream's
    is a C local of the run loop), the `P_*` bits `registerBuiltins` sets, `definition`'s
    `impl_foreign_function`;
  * registration as upstream registers — `builtin_pred_flags`, `registerBuiltins!`, `initBuildIns!`
    (FRG first, then prims, variant, trace), into a `system` module record (with `$c_call_prolog/0`,
    where `setBuiltinPredicateProperties` puts it), `createForeignSupervisor!`: `I_FCALLDETVA f`, or
    `I_FCALLDET<n> f I_FEXITDET`;
  * the instructions — `I_FCALLDETVA`, `I_FCALLDET0..10`, `I_FEXITDET` (asserting) and its helper
    `helper_I_FEXITDET` (upstream's switch-build label), `vmi_fopen`, `error_foreign_return_code`,
    `discardFrame`'s foreign branch, `SAVE_REGISTERS`/`LOAD_REGISTERS` at upstream's points;
  * `lookupBodyProcedure`'s ISO branch — a body goal binds an ISO built-in at compile time;
  * the FLI subset — `PL_unify` (an occurs-check error RAISED, never a Julia exception out of a
    built-in), `PL_unify_atomic`/`_atom`/`_integer`, `PL_is_variable`, `PL_put_intptr`, `PL_compare`,
    `PL_clear_exception`, `PL_clear_foreign_exception`; `PL_error` as one typed method per code family
    (`ERR_INSTANTIATION`, `ERR_TYPE`, `ERR_CHARS_TYPE`, `ERR_DOMAIN`, `ERR_OCCURS_CHECK`; upstream's
    `instantiation_error` rule for an unbound culprit), `PL_type_error`, `PL_domain_error`;
  * the first users' PRED_IMPLs, line for line over term references — `=`, `\=` (with
    `can_unify(…, ex)`), `unify_with_occurs_check/2`, `==`, `compare/3`, `?=`, `unifiable/3`, `=@=` —
    and the position built-ins `prolog_current_frame/1` (FRG) and `prolog_current_choice/1`.
* **The dispatch — MEASURED, decision 5's condition 2** (src/pl-ext.jl, the numbers in its header):
  the generated branch tree against a typed function pointer (FunctionWrappers' mechanism, written
  locally — the memos' Q3). The tree is as fast as a direct call at V5's table size (99 ns vs the
  pointer's 170 ns, a ~70 ns harness included); the pointer is opaque to AllocCheck ("dynamic
  dispatch") and allocates 192 bytes a call; 785 tree leaves compile in 10.8 s, 785 pointers in
  19.3 s. The tree was kept, the pointer removed.
* **Gate — test/foreign/test_builtins_swipl.jl** (three term types): registration (system module,
  flags, supervisors); the first users as queries against a LIVE swipl, 600 random goals × the three
  `occurs_check` modes — every outcome identical (true with bindings, false, cyclic, or the error's
  formal and the context's predicate), the context's module stripped and counted (swipl qualifies
  every built-in context: Q-A); the ISO ones from clause bodies, a non-last call and a last call,
  identical to the direct call; the position built-ins as queries pinned to libswipl's (probed:
  frame at the handle + 31, choice + 21); a built-in's foreign frame leaves every pool and the trail
  as they were over 10^4 queries, raising ones included. test/core_lang/test_bips.jl: SWI's
  `iso_8_4_2_3_a/b` (compare/3's type and domain errors) ported, through the built-in.
* **Static (static_analysis_body.jl):** every new method in the manifest — JET finds no dispatch in
  the run loop with the foreign labels, nor in the dispatch trees, which are built at load time
  from named leaf builders; and a FOREIGN call's own path allocates nothing — every allocation site
  in the foreign labels' spans lies inside the built-in it calls or on an error path (a bad return
  value, the "false alarm"), the check seeing the built-ins' own allocations so it cannot pass by
  seeing nothing.
* **Found while building it:** kernel code had used `sym_name`, which only the reference term type
  has — the AltTerm runs failed at once (the same lesson as V4a's `_body_functor`): a symbol is
  identified by `sym_key` through the interface. And a gate run after a struct change read stale
  methods from Revise's old world (`@world(...)` in the uncovered list): the daemon was restarted,
  as the warm lane's rule says.
* **Mutation-proved — 12 of 12 caught at verdict level** (baseline 14 s after a restart, limit 240 s): the exit helper taking a failure for success and an error for a failure, `vmi_fopen` not raising `lTop`, the foreign frames not popped (by the timeout), the ISO branch removed, the dispatch tree calling the next entry (a restart BEFORE the run: Revise would not re-expand the macro), `\=` swallowing its error, `compare/3` taking any atom for `<`, `unify_with_occurs_check/2` not restoring the flag, `prolog_current_frame` not skipping its own frame, `prolog_current_choice` skipping the newest choice point. **One was BLIND until a direct test was added:** `ERR_DOMAIN` without upstream's instantiation rule — no first user passes an unbound culprit (`compare/3` tests `canBind` first), so the rule is now tested on `PL_error` itself.**
* **Not here:** module resolution — `user`'s super module, `autoImport` for the non-ISO built-ins,
  qualified error contexts (V5c, Q-A); `S_UNDEF`'s `existence_error` and the stack limit's
  `resource_error` (V5b); non-deterministic built-ins (V9); `PL_register_foreign`.

**V5a1 — the standard order and `=@=` under bindings: BUILT (2026-10-05)** (port_inventory row V5,
its split; src/pl-prims.jl, src/pl-variant.jl, src/pl-global.jl). The first step of V5, from the two
V5 research memos: a built-in reads its arguments from slots whose variables may be BOUND (decision
2), and upstream's `compareStandard` and `is_variant_ptr` take `DECL_LD` and dereference at every
step — the kernel's took terms alone. Settled by "SWI as is" (the memos' Q1): both now have an `ld`
entry, and since through bindings a term can be a RATIONAL TREE, the port takes upstream's cyclic
machinery with them. The entries without `ld` stay, for resolved (finite) terms, unchanged.
* **Ported:** `do_compare` with `linkTermsCyclic` (only pairs reached through a binding, as
  `do_unify` and for the same reason), `compare_fast`, `compare_descend` (Brent's cycle detection),
  `ph_acyclic_mark`/`is_acyclic` (the temporary and permanent marks as two identity maps),
  `compare_std`'s fallback to the descent, `compareStandard(ld, …)`; pl-variant.c's `node`, `var_id`,
  `term_id`, `Root`, `isomorphic`, `variant` and `is_variant_ptr(ld, …)` — a compound numbered by
  IDENTITY where upstream numbers its cell (the same answer: argued at `variant_buffer`).
  `compare_primitives` gained upstream's first test, `w1 == w2` (the same term is equal at once).
* **NOT PORTED:** the `incomparable` flag's `error` value — it raises a ball holding the cyclic pair,
  which `PL_raise_exception` cannot copy yet (it resolves the ball) — so an incomparable pair keeps
  the fast order, as swipl's default `incomparable=arbitrary` does; `CMP_MODE_PARTIAL`.
  Since CHEAPROWS4 the value is written by `setIncomparable` and `compareStandard_cells` reads it (`ld.prolog_flag_incomparable_error`,
  src/pl-prims.jl); this note records the state before that row.
* **Found, not guessed — the missing `w1 == w2`:** the first differential run did not finish. A
  backtrace taken from the running daemon (SIGUSR1) showed it in `_cyclic_deref`, from the new
  `do_compare`: two sides reaching the SAME compound object, with no link followed, were linked to
  each other — a self-link, followed forever. Upstream never links such a pair: `compare_primitives`
  returns equal for identical words first.
* **Gate — test/core_lang/test_unify_swipl.jl, live swipl, three term types:**
  * the unify differential (2000 pairs × 3 modes) now also compares the pool's six variables pairwise
    after every unification, under its bindings — `==`, `=@=`, and `compare/3` when both are ground —
    identical to swipl's on every outcome (among the rational trees: 9 identical pairs, 3566 variant
    but not identical, 10 ordered; the tests require about half of each);
  * ground rational trees: 1500 families of three variables bound to compounds over themselves, the
    three pairs `==`/`=@=`/`compare/3` identical to swipl's (39 identical, 2309 `<`, 2152 `>`);
  * the descent: 25 pairs where the FAST order is wrong — searched for, about one family in 1300 —
    and `compare/3`'s answer identical to swipl's on all 25.
  * test/core_lang/test_term.jl: SWI's own rational-tree variant tests — `cyclic` ×4, `cycle`,
    `ground`, `sharing_cycles`, `cycle_with_prefix` — ported, each `fail` case asserting that its
    setup unifies, so that `=@=` is what fails.
* **Mutation-proved — 8 of 9 caught:** by the differentials, the descent never taken, `is_acyclic`
  always true, `isomorphic` always true; by NON-TERMINATION (the 240 s limit, the baseline 23 s
  after a restart, or the daemon killed at its memory limit), the missing `w1 == w2`, no cyclic link
  followed, the descent's cycle never detected, a compound's partner ignored, `isomorphic` never
  uniting. **Two were BLIND until the targeted case was added** (the descent never taken; `is_acyclic`
  always true): the fixed corpus met no pair whose fast order is wrong. **Equivalent, argued:** a
  variable's right-to-left link not checked — `node[i].a` and `node[j].b` are written only together,
  in the one branch that requires both zero, so `m == j` implies `n == i`.

**V4b — rules: calls, last calls and body arguments → MILESTONE `nreverse`: BUILT (2026-10-05)**
(port_inventory row V4b; src/pl-wam.jl, src/pl-incl.jl, src/pl-global.jl). Plan: two research
memos — the call path (every instruction with its vmi lines and the kernel mapping) and the gate
(MQ6/MQ18, flatness, the nreverse oracle; swipl and libswipl probed live) — whose questions went to
the user.
* **Decided by the user (2026-10-05):**
  1. **Body compounds use the SAME builder as the head's write mode**, with the frame slot as a
     third destination (`bframe.slot`; decision 2: "compounds through the same builder"). `B_FUNCTOR`
     / `B_LIST` push an entry, `B_RFUNCTOR` / `B_RLIST` open a builder into the slot or the parent
     cell, `B_POP` closes the builders opened since its entry — the outermost into its slot,
     untrailed (above `lTop`, upstream's "this is above the stack anyway").
  2. **A frame whose call fails before it is filled** — `S_LIST` takes `FRAME_FAILED` before any
     supervisor raises `lTop` over the frame `normal_call` built above it (vmi:3687-3688) — is
     dropped where `deep_backtrack` leaves it (`_drop_unfilled_frame!`): the ONE allowed drop of a
     frame being filled, on the failure path of its own call; `dropRecords!` still refuses every other
     (the user's narrowing of V3's assertion, which was too strict). No position moves. The research
     memo found it by reading; the gate's `p42 :- q42(foo). p42.` with `q42([]). q42([_|_]).` runs it.
  3. **A call operand reaches its procedure through the running clause** (`_call_procedure`,
     upstream's `CL`, wam:3511).
  4. **`last_call_optimisation`** is an LD field, on by default (pl-prologflag.c:2410), read at run
     time by `I_DEPART` and `L_NOLCO` as upstream does (Q-14).
  5. **Last-call reuse ASSERTS that the frame is the newest live record** (`_is_newest_live_frame`)
     at `I_DEPART` and at `L_NOLCO`'s fall-through.
  6. **The whole body family now**, driven by an execution differential over random rule clauses.
  7. **MQ18 is recorded as an equivalent mutant**, with the argument (when the failing frame owns the
     youngest choice point, every path that removed a younger one also lowered `lTop`, so nothing
     lives above it), an `@assert` beside the drop so every run checks the claim, and two REACHABLE
     mutants beside it (MR2 `deep_backtrack`'s drop, MR3 the choice point not moved).
  8. **`HIDE_CHILDS` is not ported**: no test here could observe it. Its only effect is the frame bit
     `FR_HIDE_CHILDS`, which only the debugger reads (pl-trace.c:227-274), and what sets it — system
     mode, `debuginfo=false` at a predicate's first definition, foreign predicates — does not exist
     here either. Listed (port_inventory § "Not ported: nothing here can set or observe it"), as
     `TRY_CLAUSE` is.
     (Superseded by FRAMEWATCH, 2026-12-01: what sets it exists now and `prolog_frame_attribute/3`'s `hidden` key
     observes it; the four `HIDE_CHILDS` lines are ported, the port_inventory row is gone.)
  9. **`B_ARGFIRSTVAR` and `B_VOID` make a fresh variable**, as upstream's `setVar`.
  10. **MQ6's oracle**: stand-in FACTS named `prolog_current_frame/1` and `prolog_current_choice/1`
      in the kernel, on the very clause text swipl runs with the real built-ins, plus libswipl's
      query-API positions, pinned. V5 replaces the stand-ins (port_inventory row V5).
  11. **The high-water mark is TEST instrumentation**: a sentinel fill of the slots and growth turned
      into an error (`stacks_limit = lMax`), no production field.
  12. **AllocCheck on the call path's labels both ways** — static attribution and a warm runtime check.
  13. **The bench quotes ratios only on a machine MEASURED quiet**: CPU idle over a few seconds and no
      other busy julia or swipl process; the load average is context only (it misleads here: 97% idle
      at a load of 3).
* **Ported** (src/pl-wam.jl, each a label of the run loop and a name in `VMI_RUN` — the one list
  the dispatch tree is built from and the refusal test reads): `I_ENTER`,
  `I_CALL`, `normal_call`, `I_DEPART` with last-call reuse, the last-call block `L_NOLCO`, `L_VAR`,
  `L_VOID`, `L_ATOM`, `L_NIL`, `L_SMALLINT`, the tail calls `I_LCALL` and `I_TCALL`, and the body
  family `B_ARGVAR`, `B_VAR0`, `B_VAR1`, `B_VAR2`, `B_VAR`, `bvar_cont`, `B_ARGFIRSTVAR`, `B_FIRSTVAR`,
  `B_VOID`, `B_FUNCTOR`, `B_LIST`, `B_POP` (`B_RFUNCTOR`/`B_RLIST` gained the slot); the `NFR`
  register. Quirks kept (memo Q-1..Q-14): the new frame built above `lTop`; `I_DEPART`'s non-LCO
  branch uses `lcoSetNextFrameFlags2`; `I_LCALL` sets `lTop` itself and `setFramePredicate` twice;
  every call and tail call re-stamps the frame's generation. NOT PORTED where they stand: the
  alerted blocks (debugger, coverage, signals, limits), `FR_WATCHED` (asserted absent), the context
  module and `P_TRANSPARENT` (one module), `getProcDefinedDefinition` (V5), `pushVolatileAtom`,
  `globaliseVar` and the global-stack checks (decision 2 — a keyed variable lives in no cell).
* **Gate — test/core_lang/test_rules_swipl.jl** (term-generic: the three types):
  * nreverse's answer and its determinism identical to swipl's, the next term reference at +45 as
    libswipl's;
  * an execution differential over 12 random programs (layered facts and rules, fixed rules for the
    last-call forms and for a variable first seen inside a body compound, 156 queries, 313 answers —
    174 non-deterministic, one cyclic, written `cyclic` on both sides): every answer and its
    determinism identical to swipl's; the corpus compiles every instruction of the family; a query is
    stopped at 10,000 answers, so a regression that answers without end fails instead of hanging;
  * the frame failing before it is filled, against swipl;
  * a tail call's `lTop`: `I_LCALL` into a failing `S_LIST`, the next term reference pinned to
    libswipl's 54 (probed, V4b); the logical update view PER CALL: a clause retracted between two
    answers is not seen by the later call (swipl live, the retract inside the query);
  * POSITIONS after deterministic exits (MQ6): the seven clauses of the memo, identical to swipl's
    differences pinned and live (20, 20, 20, 23, 10, 24, 23), libswipl's query-API positions pinned
    (p6 70→45, p6det 45, k 67→45, s 66→45), and at every answer the record pools hold exactly the
    live records (the `BFR` chain; the frames on the parent chains);
  * FLATNESS: concatenate/3 on 10^3, 10^4, 10^5 elements reaches the same high-water mark, qid+52
    (swipl's bottom frame is equally flat, +24), with N+1 trail entries and N+1 binding-store entries
    at the answer, reported — they grow until the store's collector exists (G1); with
    `last_call_optimisation` off the mark grows with the list, so the check can fail;
  * 10^4 open/next/close cycles of nreverse leave every stack, the trail and the store at their
    baseline;
  * warm, a query of calls and exits allocates nothing; statically, no allocation site lies in the
    call path's labels and every function they call is an allocation-free manifest entry
    (static_analysis_body.jl).
* **The refusal test CHOOSES its instruction** (test/foreign/test_query.jl; user, 2026-10-05): V4a's
  named a rule's `I_ENTER`, which V4b runs — the first evidence run found it, not the preflight, as
  the file had not changed. It now takes any declared instruction outside `VMI_RUN` (today `I_NOP`,
  `I_CHP`, `I_CUT`) and fails with "this test has served its purpose — retire it" when none is left.
  Mutant MQ20 (the refusal no longer names the instruction): caught, by this testset.
* **Mutation-proved — 18 of 19 caught at verdict level** (MR1-MR19; every test file passes unmutated
  first, timed; every revert restores the tree byte for byte): V4a's MQ6 (`exit_continue` not
  lowering `lTop`), `deep_backtrack`'s drop and the choice point not moved (MQ18's reachable
  stand-ins), the unfilled frame not dropped and every frame dropped as unfilled, the last-call flag
  ignored at `L_NOLCO` and at `I_DEPART`, last-call reuse without moving the arguments, `L_VAR`
  reading its target, `L_NOLCO` never jumping, `B_POP` not closing, `B_ARGFIRSTVAR` and `B_FIRSTVAR`
  not writing the slot, `normal_call` not saving the return point, `I_LCALL` not setting `lTop`, a
  call not re-stamping its generation, and an allocation in `I_CALL` (the warm runtime check and the
  static per-label check).
  * **Four tests were BLIND until their mutants survived, and were fixed:** a frame failing before
    it is filled happens only on a call AFTER the supervisor is installed (the first goes through
    `S_VIRGIN`, which raises `lTop`); `I_LCALL`'s `lTop` is observable only when the callee's `S_LIST`
    fails and `CHP_TOP` opens the answer's foreign frame there (pinned to libswipl's 54); a call's
    generation only when the database changes between two calls (a retract between answers); a
    variable first seen inside a body compound only when a later call routes it into the answer.
  * **Timeouts, TRACED (user, 2026-10-05: println to the root cause, and a timeout counts only far
    inside the limit).** Five mutants first timed out; a call trace, an instruction cap, a `deRef`
    cap and an answer log found three different causes. MR9 is a genuine FLAT infinite tail
    recursion — the same frame re-entered, its level climbing — and is the only one still caught by
    the timeout (the baseline takes 24 s after a daemon restart, the limit 240 s). MR8 answered
    without end (12,596 answers to one query in 400 s); the test now caps a query at 10,000 answers,
    so it fails fast and says why. MR10-MR12 never hung: the driver had restarted the daemon BEFORE
    restoring the file, so it loaded the previous mutant; fixed, they fail in seconds.
  * **Survives, with the reason:** MR17 (`bvar_cont` storing the slot's term undereferenced) is
    equivalent: every reader dereferences, and a binding undone by backtracking takes the callee's
    frame with it. MQ18 is equivalent by its argument, asserted.
* **Bench:** tools/bench.jl's `nreverse` — the query opened, its one answer, closed — beside swipl's
  own `nreverse` from bench/programs/nreverse.pl; a ratio is quoted only when the machine is
  MEASURED quiet (`quiet_check`: at least 90% of the CPUs idle over 3 s, no other julia or swipl
  process using more than 5% of one). The numbers of each run are in its commit message.
* **After V4b, before V5 (user, 2026-10-05):**
  * **Leaves share ONE empty child vector per term type** (`_no_children`, src/default_term.jl) —
    nreverse's profile charged 20% to `mk_var`, an empty vector per fresh variable. Nothing may push to
    it: test_default_term.jl asserts the sharing, test/runtests.jl that it is still empty after EVERY
    unit, and the static gate that no leaf constructor allocates a child vector. Mutation-proved:
    a push is caught by the dedicated test and — on a unit whose own tests pass with it — by the
    runner's check alone; the sharing undone is caught by the identity test and the static gate.
    MEASURED: a leaf still allocates ITSELF — `DefaultTerm` is not stored inline (its `value` is a
    Union holding a `String`), and an integer leaf also boxes the integer; that is the term
    representation, for phase 2's flat store.
  * **The bench measures both sides with ONE statistic** (tools/bench.jl `julia_times`,
    `swipl_times`): N calls per run, N doubled until a run takes `RUN_S` (0.5 s; 0.1 s was short
    enough that one collection doubled a run), a full collection before each run and every collection
    during it counted, WALL time per call, the minimum of three. The machine is measured before and
    after the runs, the bench's own process excluded from the load and the busiest other process
    named; a ratio is quoted only if both checks are quiet.
* **Not here:** `I_CUT`'s execution (V6) — so qsort runs at V7, with `=</2` (V5/V6); a call reaching a
  built-in, `S_UNDEF`'s `existence_error` (V5); `C_*`, the meta-call, catch/3 (V9).

**V4a — the run loop and the query API, over facts: BUILT (2026-10-05)** (port_inventory row V4a;
src/pl-wam.jl, src/pl-supervisor.jl, src/pl-error.jl, src/SWI-Prolog.jl, src/pl-incl.jl,
src/pl-global.jl, src/pl-inline.jl, src/pl-alloc.jl, src/pl-fli.jl, src/pl-gc.jl, src/pl-proc.jl,
src/pl-index.jl, src/pl-vmi.jl). Plan: two research memos (the head instructions; the query API and
the supervisors), every claim cited by line; libswipl probed live through its C query API for the
return codes, the positions and the closed handle; the open questions went to the user.
* **Corrections accepted (user, 2026-10-05):** `enterDefinition`/`leaveDefinition` are `(void)0`
  upstream (pl-incl.h:1347-1348), so entering and leaving a predicate does nothing; `I_EXIT` and
  `exit_continue` are V4a's, and so are the write-mode body instructions `H_*` jump to (`B_ATOM`,
  `B_SMALLINT`, `B_NIL`, `B_FLOAT`, `B_MPZ`, `B_MPQ`, `B_STRING`, `B_RFUNCTOR`, `B_RLIST`);
  **`argv_at` not dereferencing was a real defect** — a bound argument reached the index as the
  variable it was bound through, so it narrowed nothing. Fixed: one argument view per source (the
  frame's slots, a call term), both dereferencing (pl-index.jl `argv_frame`, `argv_term` — the latter
  deleted 2026-10-23 with the term path: a goal is put on the cells, `argv_cells`), with a
  test where a bound argument must narrow (test_index_argv.jl) and the determinism differential
  confirming it.
* **Decided by the user (2026-10-05):**
  1. **The run loop: one function with labels — upstream's switch build.** `PL_next_solution_guarded`
     holds pl-vmi.c's instructions and helpers as `@label`s, each under its `# PORT: pl-vmi.c NAME`
     marker, over typed register locals (`FR`, `ARGP`, `PC`, `DEF`, `UMODE`, …). `@goto` cannot
     leave a `try`, so the split is upstream's (wam:3712-3740): the whole loop inside one `try` in
     `PL_next_solution`, the handler outside, re-entering through ONE entry — `except = true` for a
     `PrologThrow` (the kernel's `longjmp`), and any other Julia exception closes the query
     (`_abandon_query`) and is rethrown. **The dispatch, MEASURED:** LLVM makes no single jump table
     of an `if`/`elseif` chain over the 36 opcodes — it makes four partial ones (opcodes 1-4, 8-21,
     …), broken wherever neighbouring arms share a target, so `S_LIST` was reached after nine
     decisions. Hence the agreed fallback, a SORTED BRANCH TREE (`@vmi_dispatch`, generated from
     the instruction list): ⌈log2 n⌉ compares and one equality test to any instruction, a code not
     listed falling through to `NotPortedError` by name. On the fact queries the two measured the
     same within noise (four alternating runs in one process: tree 339-349 µs, chain 345-357 µs for
     1000 answers); the tree was kept because its depth grows as log n where V4b adds ~100
     instructions, and the chain's late arms grow linearly. Compile time and first-call latency are
     in the bench (fresh process); the precompile workload runs a query, so a fresh process does
     not compile the loop for `DefaultTerm`.
  2. **`ARGP` is one concrete immutable value** `argp_t{T}(form, position, term)`: a slot (body
     mode), a cursor into a caller's compound (head read mode) or a builder cell (head write mode).
     The register, the argument-stack entry and the saved registers hold the same type. JET finds
     no dispatch in the loop; AllocCheck confirms the register save and load, the argument pointer's
     operations and the record discipline allocate nothing, and that the argument stack's push
     allocates only where it grows (static_analysis_body.jl).
  3. **Write mode under `occurs_check` `true`/`error`: read mode over a freshly built compound**
     (`_fresh_compound`, `# DIVERGES`): the variable is bound to a compound of fresh variables at
     once and the rest of the head reads it, so the occurs check runs where unification runs. Under
     `false` the builder writes as upstream does (`_bopen!`/`_bclose!`: every argument cell starts as
     a fresh variable — upstream `setVar`s each cell it allocates — so `H_VOID` in write mode leaves
     one). The condition is met: the three-mode differential exercises EVERY head instruction under
     `true` and `error`, the list forms and `H_FIRSTVAR` included (coverage asserted per mode).
  4. **Exceptions: upstream's no-catcher path, now.** `H_VAR` under `occurs_check=error` raises
     `error(occurs_check(V, T), context(Name/Arity, _))` (`PL_error`, pl-error.c, for the running
     predicate) through `PL_raise_exception`; `b_throw` finds no catcher (catch/3 is V9) and the query
     returns `PL_S_EXCEPTION` under `PL_Q_CATCH_EXCEPTION`, the ball in `exception_bin`, read with
     `PL_exception`; `PL_Q_PASS_EXCEPTION` leaves it pending. The gate compares the complete term.
  5. **Clause GC: `markPredicatesInEnvironments`' frame scan, ported** (pl-gc.c): every live frame
     below `lTop` records its generation, so a clause retracted while a query runs through it is not
     reclaimed until the query is done.
  6. **`[H|T]` and `'[|]'(H,T)` match the same way whichever instruction** (Q2): `H_LIST`,
     `H_RLIST` and `H_LIST_FF` accept a `$expr/3` whose head unifies with `'[|]'`, and `S_LIST`
     given a `$expr/3` first argument falls through to `S_STATIC` as for an unbound one. The pinned
     pair now covers a list head and an `S_LIST` predicate, both directions.
  * Defaults agreed: a query handle is the query frame's bare position (a closed one answers 0 —
    only what upstream guarantees is pinned); `$c_call_prolog/0` lives in the global data, outside
    the user table; query records in a pool; a supervisor's clause references in a side table
    (`codes_crefs`); the builder flat and reset with the argument stack (`aSave`, at every site
    upstream resets `aTop`); one dereferencing argument view per source; quirks kept (`S_STATIC`'s
    `ARGP + arity` adds whole frames — `8·arity` positions, probed); `NOT PORTED` markers for the
    debugger, the alerted blocks and the profiler; `PL_new_term_ref`'s foreign-environment check;
    bindings compared up to renaming; `CHP_TOP` leaves its dead frames for `restore_after_query`.
* **Ported:**
  * the run loop (`PL_next_solution`, `PL_next_solution_guarded`): `depart_or_retry_continue`; the
    supervisors `S_VIRGIN`, `S_UNDEF`, `S_STATIC`, `S_DYNAMIC`, `S_MULTIFILE`, `S_TRUSTME`,
    `TRUST_CLAUSE`, `S_LIST`; every `H_*` read and write (`h_const` included), the `B_*` they jump
    to; `I_EXIT`, `exit_continue`, `I_EXITFACT`, `exit_checking_wakeup`, `I_EXITQUERY`; backtracking
    — `unify_backtrack`, `shallow_backtrack` (the choice point moves, the failed attempt's records
    dropped first), `deep_backtrack` (`CHP_CLAUSE`, `CHP_TOP`); `b_throw` to `b_throw_resume`
    without a catcher; `SAVE_REGISTERS`, `LOAD_REGISTERS`, `ENSURE_LOCAL_SPACE`;
  * the query API (pl-wam.c): `initVM` (the top clause, `I_EXITQUERY`), `PL_open_query`,
    `PL_next_solution`, `PL_cut_query`, `PL_close_query`, `discard_query`, `restore_after_query`,
    `PL_exception`, `PL_current_query`; `leaveFrame`, `discardFrame`, `discardChoicesAfter`,
    `dbg_discardChoicesAfter`, `resumeAfterException`; `queryOfFrame`, `parentFrame`;
    `QueryFromQid`, `QidFromQuery`, `pushArgumentStack`/`f_pushArgumentStack`; the `queryFrame`
    record (upstream's 47 words: choice at +21, saved environment +30, top frame +31, frame +39);
    the flags and return codes (SWI-Prolog.h);
  * the supervisors (pl-supervisor.c): `initSupervisors`, `createSupervisor` and its selectors,
    `setDefaultSupervisor`, `freeCodesDefinition` (a changed predicate returns to `S_VIRGIN`),
    `equalSupervisors`, `getClauses`; `chainPredicateSupervisor` is the identity (no det, SSU or
    meta-predicate declarations exist; `S_SSU_DET` since SSU1); `arg1Key` (pl-comp.c);
  * `PL_error` for `ERR_OCCURS_CHECK` and `PL_raise_exception`; `markPredicatesInEnvironments`'
    frame scan; `setGenerationFrame`'s frame-writing form.
* **AN UPSTREAM DEFECT, FIXED here:** pl-comp.c `arg1Key` lists `H_MPZ` but not `H_MPQ`, which falls
  to `assert(0)`: swipl 10.1.16 ABORTS on the first call of `p(1r3, a). p(2r3, b).` (two clauses —
  the list supervisor's test runs; probed: `arg1Key: Assertion failed`). The kernel treats `H_MPQ`
  as `H_MPZ` (not found). Recorded as #4 in `docs/upstream_reports.md`, pinned in
  test/foreign/test_query.jl; fixed upstream the same way in `97370c0e`, so the `# DIVERGES` went
  at the 2026-10-11 sync.
* **Gate:**
  * test/foreign/test_query.jl (term-generic: the three types): answers, return codes and
    determinism as libswipl's (1, 1, `PL_S_LAST` under `PL_Q_EXT_STATUS`, then 0); the supervisors
    each call installs; POSITIONS identical to libswipl's — the query frame, its choice point, top
    frame and frame at upstream's offsets, the first term reference after an answer at +63
    (non-deterministic) or +45 (deterministic), after a failing call of f/1 at +61 and of h/2 at +69
    (the `S_STATIC` quirk), a nested query at +63; nested queries (`PL_S_NOT_INNER`); cut keeps the
    bindings and close undoes them; after a deterministic last answer the next call fails and no
    term reference can be made; a closed handle answers 0; an uncaught exception, caught and passed;
    the `except` arm; a Julia exception closing the query; an instruction the loop does not hold yet
    refused by name; clause GC while a query runs through a retracted clause (erased, not reclaimed,
    until the query is closed); the argument stack and the builder back at the query's height at an
    answer after a head failed inside a nested compound;
    warm, the push and the register save allocate nothing;
  * test/core_lang/test_head_unify_swipl.jl (term-generic): 400 random clause heads and goals plus pinned
    cases under `occurs_check` `false`, `true` and `error` — bindings up to renaming, failures and
    the complete error term identical to swipl's, every head instruction exercised in each mode;
  * test/db/test_index_swipl.jl: the VM answers every call as the index path does, and its
    determinism is swipl's; test/db/test_index_argv.jl: a bound argument narrows the index through
    both views; test/core_lang/test_expr_functor.jl: the pinned `$expr` pair, wired to the VM and
    turned from `@test_broken` into `@test`, extended to a list head and an `S_LIST` predicate,
    both directions;
  * the static gate: every new method in the manifest (JET, no dispatch), AllocCheck on the
    allocation-free ones and on the argument stack's push.
* **Mutation-proved — 16 of 18 caught at verdict level (MQ1-MQ18; the driver asserts every replacement
  matches once and the tree is byte-identical after each revert):** `argv_at` not dereferencing, no
  frame scan, `_bopen!` leaving the cells as they were, `S_LIST` failing on a `$expr/3`, `H_RFUNCTOR`
  ignoring the `$expr` rule, `I_EXITQUERY` never deterministic, `PL_S_LAST` without
  `PL_Q_EXT_STATUS`, `S_STATIC`'s quirk as `+ arity`, `PL_error` without its context, no reset at
  `unify_backtrack`, `PL_new_term_ref`'s check removed, `deep_backtrack` past the top frame, the
  dispatch tree's leaves without their equality test, and port_check's two changes (a `@label` is a
  definition; the VM inventory compares its rows only).
  * **Two tests were BLIND until the mutants said so, and were fixed:** (1) the clause-GC test passed
    without the frame scan — a reclaimed clause is only unlinked here, the choice point still holds
    it, so the answers cannot show it; and a clause erased in the CURRENT generation is never garbage
    (`ddi_is_garbage`), so the generation, not the scan, had kept it. The test now moves the
    generation past the erasure and reads `erased_clauses` (1 while the query runs, 0 after it is
    closed). (2) the reset test read the heights after the close, which resets them anyway; it now
    reads them at an answer after a head failed INSIDE a nested compound — a repeated variable
    (`f(A, A)` against `f(a, b)`), since a deep index skips a clause that differs at a constant.
  * **Survive, with the reason:** MQ6 (`exit_continue` not lowering `lTop`) and MQ18
    (`shallow_backtrack` not dropping the failed attempt's records) — facts cannot reach them: every
    exit returns to `I_EXITQUERY`, which sets `lTop` itself, and a fact's attempt leaves no records.
    Both are written into V4b's gate. MQ15 (the builder's heights not reset) — no instruction can fail
    while a builder frame is open: write mode never fails under `false`, and `true`/`error` build no
    frame. The reset stays (the user's default: the builder is reset with the argument stack).
* **Not here:** rules (`I_ENTER`, `I_CALL`, `I_DEPART`, the remaining `B_*`, `L_*`): V4b; `I_CUT`'s
  execution: V6; catch/3 and the catcher search: V9; foreign predicates and `S_UNDEF`'s
  `existence_error`: V5 (`S_UNDEF` raises `NotPortedError` by name until then).

**V3 — machine state: BUILT (2026-10-05)** (port_inventory row V3; src/pl-incl.jl § the local stack,
src/pl-global.jl, src/pl-inline.jl, src/pl-gc.jl, src/pl-alloc.jl, src/pl-wam.jl, src/pl-fli.jl,
src/pl-setup.jl). Plan: two research memos (subagents), one on upstream's structs and one on its
operations, every claim cited by line and the decisive ones re-read; their open questions went to
the user.
* **Decided by the user (2026-10-05):**
  1. **Header widths: upstream's word sizes** — frame 8, choice point 9, foreign frame 6 (the default
     x86_64 Linux build: `O_PROFILE` on, `O_DEBUG` off). So a position is swipl's own, and
     `prolog_current_frame/1` and `prolog_current_choice/1` are the oracle for frame placement, reuse
     and popping — compared as DIFFERENCES, since swipl's base holds its own toplevel frames.
  2. **Decision 3's drop rule, refined four ways** (upstream's actual behaviour):
     * dropping lowers a count; a dropped record stays readable until a push reuses it —
       `exit_continue` reads `FR->programPointer` and `FR->parent` after `lTop = FR` (vmi:2214-2224);
     * backtracking drops the records above the resumed choice point BEFORE moving it, because
       `lTop` can rise over dead records there (vmi:6677-6706, 6894) — V4a's;
     * nothing drops a frame being filled above `lTop` (`normal_call`, vmi:1887) — ASSERTED;
     * query and foreign-frame handles stay positions, found by walking their chains.
  3. **Clause choice points: a pool per slot.** Each choice-point record owns its `clause_choice`, as
     upstream embeds the struct and passes a pointer to it; `newChoice` resets it; allocation is
     measured after the pool has grown, and growth is the only allocating path.
  4. **The V3/V4a boundary:** V3 tests its own primitives; `restore_after_query`, `PL_open_query` and
     instruction-level behaviour (an exit, last-call reuse) come with V4a.
  * Defaults agreed: a function unreachable upstream is NOT ported (`TRY_CLAUSE`: port_inventory §
    "Not ported: unreachable upstream", re-checked by tools/upstream_drift.jl); upstream's no-ops and
    quirks inside ported functions are kept as written, each with a comment (`f_hasSpace`'s unsigned
    division, `DiscardMark`); omitted fields still count in the widths; the flag and magic values
    verbatim; dropped records not cleared; bounds checks on until V4's flatness gate.
* **Choice made while building (told to the user the same day):** the records are MUTABLE,
  preallocated and reused per index, where decision 3 said immutable. Upstream writes their fields
  one at a time (`normal_call`, the last-call branch, `ch->value.clause = chp`); the kernel already
  ports such structs as mutable (`clause_ref`, `definition`, `clause_choice`); and the pool keeps
  growth the only allocating path. Positions, indices and the rest of decision 3 are as decided.
* **Ported:**
  * the layout — `SIZEOF_*`, `ARGOFFSET`, `VAROFFSET`/`VARNUM` (moved from pl-comp.jl), `MAXARITY`,
    `MINFOREIGNSIZE`, `LOCAL_MARGIN`, `argFrameP`/`varFrameP`/`refFliP`;
  * the records `localFrame`, `choice`, `fliFrame` and `choice_type`; the `FR_*` flags and
    `setNextFrameFlags`, `lcoSetNextFrameFlags2`, `lcoSetNextFrameFlags`, `tcallSetNextFrameFlags`,
    `setFramePredicate`, `levelFrame`, `setLevelFrame`;
  * `newChoice`; `copyFrameArguments`; `open_foreign_frame` and `PL_open_foreign_frame`,
    `PL_close_foreign_frame`, `PL_rewind_foreign_frame`, `PL_discard_foreign_frame`;
  * `PL_new_term_refs`, `new_term_ref`, `PL_new_term_ref`, `PL_reset_term_refs`, `PL_copy_term_ref`,
    `PL_put_term`, `linkValI`;
  * `f_hasSpace`, `hasLocalSpace`, `growLocalSpace`, `growStacks` (the local stack only: nothing moves,
    so upstream's shifting has no counterpart), `ensureLocalSpace`, `raiseStackOverflow` (a Julia
    `LocalStackOverflow` until V5's exception path);
  * `emptyStacks` — the base foreign frame, so no `term_t` or `fid_t` is 0; the engine's permanent
    term references are not allocated (their subsystems are not ported);
  * `DiscardMark` (a no-op: no `mark_bar`), `NoMark`, `isRealMark`, and `Undo!` refusing a `NoMark`;
  * LD's local stack: the cells, the three record pools, and the registers under upstream's macro
    names (`lTop`, `lMax`, `BFR`, `environment_frame`, `fli_context`); its initial size upstream's
    `minlocal` (4096 positions) and its limit `stack_limit`'s default (1 GiB, in words).
* **The record discipline** (src/pl-wam.jl): `pushFrame!`, `pushChoice!` and `pushFliFrame!` are
  upstream's casts of a position to a record, each asserting that no live record of its kind lies at
  or above the position (a missed drop is caught there); `dropRecords!` and `lowerLTop!` drop on every
  lowering, asserting that nothing dropped lies at or above `lTop`; `fliFrameOfFid` is the cast of a
  handle.
* **`VAROFFSET` is slot + 8 now.** swipl's `vm_list` prints `VARNUM`, so the V2 differential could not
  see the change, and it passes unchanged. One test printed `VAROFFSET(slot)` as if it were the slot
  (test_analyse_variables_swipl.jl); it agreed with swipl only because the identity hid the
  difference, and now prints the slot.
* **Gate — test/core_lang/test_local_stack.jl** (term-generic: 281 assertions on the three types):
  * POSITIONS ARE SWIPL'S — a callee's frame `8 + variables` above its caller's and a
    non-deterministic callee's choice point `8 + variables` above the callee's frame, from the
    KERNEL's compiled `clause.variables`, on 9 caller/callee pairs (voids, arguments only, many body
    variables, a head compound; facts and rules as first clauses): identical to swipl 10.1.16's
    differences, pinned and live;
  * every lowering drops the records at or above it and a dropped record stays readable (an exit's
    frame read after it); a frame being filled above `lTop` is never dropped; a missed drop is caught
    at the next push, for each kind; a reused choice point carries nothing over; foreign frames
    (close keeps bindings, rewind and discard undo them, a bad handle is refused); term references;
    `copyFrameArguments`; the frame flags; growth, the limit, `f_hasSpace`'s quirk;
  * warm, a frame + choice point + foreign frame cycle and 1000 nested frames with choice points
    allocate nothing; growth does. The static gate (test_static_analysis.jl) checks the same claims
    — `must_not_allocate` on `newChoice`, the pushes, the drops and the foreign frames — and every new
    method for runtime dispatch.
* **Mutation-proved:** MV1–MV16, each caught at its own test — `lowerLTop!` not dropping, the pooled
  `clause_choice` not reset, the in-construction assertion removed, a 7-word frame and an 8-word
  choice point (the swipl positions), `f_hasSpace` without its quirk, `newChoice`'s `BFR` assertion
  and `pushFrame!`'s guard removed, the choice pool not growing, a close leaving `lTop`, a rewind not
  undoing, `copyFrameArguments` reversed, a drop clearing its frame, `newChoice` allocating,
  `emptyStacks` without its base frame, and the unreachable check counting a definition as a use.
  The first allocation mutant (`length(copy(trail))` on an empty trail) SURVIVED because the compiler
  elides it — no allocation happened; the mutant that allocates into LD was caught.
* **Moved to V4a** (port_inventory row V4a): `queryFrame`, `initVM` and `$c_call_prolog/0`,
  `discard_query`/`restore_after_query`, `SAVE_REGISTERS`/`LOAD_REGISTERS` with `ARGP`'s two forms,
  the backtracking drop, `chp` copied into the pooled `clause_choice`, `firstClause!`/`nextClause!`
  on the frame's slots, and `setGenerationFrame`'s frame-writing form.

**V2 — `!` compiled: BUILT (2026-10-05)** (the user's answer to V2's choice Q1: the COMPILE side
belongs with the body compiler, execution stays in V6; src/pl-comp.jl, src/pl-vmi.jl, src/pl-incl.jl,
src/pl-funct.jl).
* **Ported as is:**
  * compileSubClause's `ATOM_cut` branch (c:3521-3526): `I_CUT`, or `cut.instruction` on `cut.var`
    when a local cut is set;
  * `cutInfo` (c:372-375) and `compileInfo`'s `cut`, zeroed per clause (c:2068-2069). Only V9's
    control constructs set a local cut (`\+`, `->`, `*->`; c:2522, 2570, 2606), so today it is
    always zero;
  * `COMMIT_CLAUSE` (pl-incl.h) on the clause when its body's first instruction is `I_CUT`
    (c:2165-2167, `OpCode(ci, bi)`);
  * `I_CUT` declared (pl-vmi.c:2655, `VIF_BREAK`, no operands), numbered after the instructions
    already declared. Its execution, `discardChoicesAfter`, is V6.
* **Gate — test/compile/test_body_code_swipl.jl:**
  * all six qsort clauses identical to swipl, partition/4 clause 1 (`X =< Y, !, …`) included;
  * four more pinned live clauses: a cut first, last, mid-body, and `p :- !` — 427 clauses in all;
  * the random generator draws `!` goals, and the coverage check requires `i_cut`;
  * `COMMIT_CLAUSE` set exactly when the body starts with `!`: pinned both ways, qsort's clause
    included (its `X =< Y` comes first);
  * MC1–MC3 caught at verdict level: `!` compiled as a call to `!/0`, `COMMIT_CLAUSE` never set,
    `COMMIT_CLAUSE` set for a cut anywhere in the body.
* **Recorded for V6, the user's obligation:** V2 refuses an inline-compiled goal whole (Q5). V6 ports
  upstream's inline-vs-call decision AS IS, case by case, with the differential covering each branch
  (port_inventory row V6).

**V2 — the body compiler: BUILT (2026-10-05)** (port_inventory row V2; src/pl-comp.jl, src/pl-vmi.jl,
src/pl-funct.jl). Plan: a research memo on upstream's code paths (subagent), with its open questions
Q0–Q14. The user was asleep and had said to continue without asking, taking SWI as is and listing
every choice for review — the choices are in the list below.
* **Ported:**
  * the body side of `compileArgument` — every head/body choice keyed as upstream keys it, `H_LIST_FF`
    only in a head, `B_POP` in a body;
  * `compileSubClause` for plain goals, `compileBody` for `,`, `reverse_code`, `lco`;
  * the rule path of `compileClause`: `I_ENTER`, the body, `I_EXIT`; a body `true` makes a fact.
  * 31 instructions declared with upstream's flags and operand kinds (`code_info` gains `flags` and
    `argtype`; `codeTable` is a tuple lookup); `VARNUM`, `MAXARITY`, `NOT_CALLABLE`,
    `MAX_ARITY_OVERFLOW`.
* **Gate — test/compile/test_body_code_swipl.jl, live against swipl 10.1.16, all three term types:**
  * whole-clause code, operands by kind and the `L_NOLCO` label, IDENTICAL to swipl's on 423 clauses:
    6 pinned with swipl's code written in the file, 17 pinned live, 400 random rule clauses;
  * nreverse and qsort as swipl CONSULTS bench/programs, each clause tied to the kernel's by `=@=`;
  * coverage: every declared body instruction occurs, LCO with `I_TCALL` and with `I_LCALL`, an empty
    L-block, LCO abandoned;
  * MB1–MB18 caught at verdict level (the plan's 16, plus clause/2 and retract/1 answering rules).
* **Choices made, for the user's review (V2 plan Q0–Q14):**
  * Q0: M1 first, as planned (done, `2c04b1e`).
  * **Q1, `!`: NOT compiled in V2** — the inventory put `I_CUT` in V6, and moving it was a plan
    change. **Answered (user, 2026-10-05): compile it now, execute it in V6** — done, § "V2 — `!`
    compiled" above.
  * Q3: compileSubClause's names in the global data, once per database (`subclause_names`), like the
    control functors.
  * Q4: a construct not yet ported throws `NotPortedError(culprit, what, step)` before any code.
  * Q5: an inline-compiled functor (`=`, `==`, `\==`, `var`, `nonvar`, the nine type tests, `arg/3`,
    `$call_continuation/1`, `$shift/1`, `$shift_for_copy/1`) and `is/2` are refused whole —
    upstream's inline compilers sometimes fall back to a call, but refusing never emits wrong code.
    **Answered (user, 2026-10-05): fine as an interim**, with an obligation on V6 to port upstream's
    decision as is (port_inventory row V6).
  * Q6: `type_error(callable, Body)` — the WHOLE body, probed in swipl (`p :- q, 1` reports
    `(q,1)`). `lookupBodyProcedure` keeps its own refusal; compileSubClause returns NOT_CALLABLE
    before reaching it, as upstream.
  * Q7: `L_ATOM`/`L_SMALLINT` and `I_LCALL` copy the `B_*`/`I_DEPART` operand word, as upstream.
  * Q8: opcodes renumbered in pl-vmi.c's order (`B_VAR0 + index` needs them consecutive).
  * Q9: `code_info` carries `flags` and `argtype` verbatim.
  * Q10: clause/2 and retract/1 answer for the body `true`, so they skip rules; retractall/1 takes
    them (it decompiles only the head).
  * Q11: `MAXARITY` now. Q12: `compileClause`'s body is `Union{Nothing, T}`. Q13: the program tie
    via swipl's consult and `=@=`. Q14: a rule of a multifile predicate is refused (`I_CONTEXT`).
* **Kernel-only, pinned:** `$expr/n` as data in a body is `B_FUNCTOR $expr/n` (literal 0, its
  children every argument); a value SWI has no type for is an opaque `B_ATOM` literal, moved by
  `L_ATOM` with the same index; `$expr/n` as a goal is `type_error(callable, Body)`.

**M1 — the code map, generated: BUILT (2026-10-04)** (port_inventory row M1; tools/port_check.jl).
* **One tool.** `tools/port_check.jl --write-inventory` writes three generated blocks:
  * the inventory table, now with a `diverging` column;
  * a COVERAGE block in port_inventory.md;
  * the CODE GRAPH (§ "Code graph" above).
  `port_check` holds each block to its generator, running both sides through ONE extractor
  (`_section`). Both sides must be non-empty: an empty generator is a violation, even against an
  empty block.
* **Coverage** is per upstream file AT ITS RECORDED COMMIT: functions ported, of how many, how many
  diverge. Upstream's functions come from `upstream_names`' heuristic (moved here from
  tools/upstream_drift.jl; it now also counts pl-vmi.c's `VMI(NAME, …)` instructions). Counting
  needs the checkouts, so the block is compared where every checkout it names is found — the local
  suite asserts that it WAS compared — and otherwise must be present and non-empty, as in CI. That
  follows port_check's existing split for upstream existence.
  `# choice made for the user's review:` upstream DRIFT (commits since) is not a block, because it
  moves whenever the checkout is pulled; it stays `tools/upstream_drift.jl`'s report.
* **The code graph** covers src/ in include order, with an edge wherever a file uses a name another
  file defines. It is checked everywhere.
* **The hand-kept "What is here now" table is CHECKED, not replaced:**
  * every src/ and bench/ file must be listed;
  * every listed file must exist;
  * each row's upstream column must name exactly its files' UPSTREAM headers.
  Its first run found five rows whose upstream column had drifted from the headers (pl-index,
  pl-comp, pl-vmi, pl-global, pl-hash) and the missing `src/LogicKernel.jl` row; all are fixed.
* **First numbers:** 276 of 1541 upstream functions ported, 91 diverging. **Read the total as a
  per-file measure** (user, 2026-10-05): 1541 counts the functions of the upstream files the kernel
  already touches (the coverage block's rows), not of the engine. pl-wam.c, pl-arith.c, pl-fli.c and
  the tabling files have no row yet, and a file like pl-thread.c counts all 267 of its functions for
  the 4 ported. The ratio says how far each touched file is ported, not how far the port is.
* **Gate:** test/test_port_check.jl's M1 fixture covers each block stale, empty, missing, an empty
  generator against an empty block, and every "What is here now" failure. MM1-MM7 are caught: a
  stale block never reported, no empty-generator guard, an unlisted file passing, extra upstream
  names passing, coverage counting every marker, a graph without edges, coverage computed but not
  compared.
* **Found while building it — the preflight used a STALE CHECKER.** `tools/warm.sh preflight`
  loaded tools/port_check.jl into the daemon once (`isdefined(Main, :port_check) || include`), so
  every later preflight in that daemon held the tree to the FIRST checker it had loaded. M1's own
  docs failed against the pre-M1 inventory format. It now loads the current checker into a fresh
  module each run, at both sites (the port_check step and the stale-method classifier).
  tools/test_warm.sh gained a case: after an earlier preflight, the checker's inventory end marker
  is renamed in place (a Blue-neutral edit), and the next preflight must fail BY THAT VERDICT. A
  first version planted an unformatted line and failed on the format check instead, which the
  verdict assertion caught. Mutation-proved: with the old load restored, the verdict assertion
  fails (43/44). The bare exit-code assertion does NOT discriminate here: a changed
  test_port_check.jl makes the preflight fail through the changed-test path anyway.

**V1 — procedures and call operands: BUILT (2026-10-04)** (user's decisions, same day; src/pl-incl.jl,
src/pl-global.jl, src/pl-proc.jl, src/pl-comp.jl).
* **One way to get a predicate, as upstream.** `lookupProcedure(name, arity, m)` is pl-proc.c's
  lookup-or-create in the module's procedure table, keyed by the FUNCTOR (the name's `sym_key` and
  the arity). It returns a `Procedure{T}` (pl-incl.h `struct procedure`, wrapping the definition).
  `:- dynamic` is `setDynamicDefinition!` on the found definition. The old flags argument is gone, and
  a test that needs a FRESH predicate uses a fresh database (no escape hatch in the API).
* **Modelled as a module, with one.** `module_t{T}` (pl-incl.h `struct module`; `module` is a Julia
  keyword, `module_t` is SWI-Prolog.h's own name) holds the name `user` and the procedure table; GD
  holds it as `modules_user`, reached through `MODULE_user(gd)`. `# DIVERGES`: one module per
  database, no `system` module until built-ins are registered there (V5).
* **`isCurrentProcedure`, `hasClausesDefinition`, `isDefinedProcedure`** are ported. "Defined" is a
  `PROC_DEFINED` flag or a clause visible in the current generation.
* **`lookupBodyProcedure(gd, goal, tm)`** takes the GOAL, not its functor (`# DIVERGES`). A goal whose
  head is not a symbol (`$expr/n`) has no functor: it is a call through the meta-call (V9), and it is
  refused with `CallableTypeError` (`type_error(callable, Goal)`). So are the other goals
  compileSubClause finds `NOT_CALLABLE` (c:3464-3559), probed in swipl 10.1.16: a number, a string,
  `[]`; `'[]'` and a compound named `[]` are callable. The branch preferring an ISO `system`
  predicate is deferred to V5.
* **Call operands index the clause's PROCEDURE TABLE** (`clause.procedures`, built by
  `addProcedure!`, 1-based), as literal operands index the literal table (`# DIVERGES`: upstream's
  operand is the `Procedure` pointer). Decoding stays local to the clause. A differential compares
  procedures by name and arity, never by index. Nothing emits `I_CALL` until V2.
* **`compileClause(gd, head, body, proc, m)`** now has upstream's parameters: the procedure and the
  module, and `body` (`nothing`: the rule path is V2). `compileInfo` gains upstream's `module`
  (`module_`) and `procedure`.
* **`Output_3!`, `Output_an!`, `Output_n!` in full:** the operands are a tuple where upstream passes
  a pointer.
* **`B_FUNCTOR`'s literal needs nothing new.** Upstream gives `B_FUNCTOR`/`B_RFUNCTOR` the SAME
  functor operand as `H_FUNCTOR`; only the opcode follows `where & A_HEAD` (c:3208-3213). L2's
  operand already names the literal that holds the head SYMBOL TERM, which is what construction
  needs. `$expr/n` (literal 0) constructs from its n children, the head being argument 0. EMITTING
  `B_FUNCTOR` is the body side of `compileArgument`, which is V2: alone it would leave the children
  compiled as `H_*`.
* **The remaining `compileInfo`/`clause` fields** belong to subsystems not yet ported. `compileInfo`
  lacks `islocal`, `subclausearg`, `head_unify`, `argvars`, `argvar` (V9), the warnings,
  `progress` and the module contexts. `clause` lacks the source-file fields, `references` and
  `tr_erased_no`; `code_size` is `length(codes)`.

**Q2 — a reserved `$expr/n` functor: APPROVED**, marked `# DIVERGES`. Its standard-order position is
defined explicitly: with the other compounds, by arity then name, as `compareStandard` already orders
them. It stays OUT of the swipl differentials (SWI cannot express it) and has its own tests.

**Q2 — BUILT (2026-10-03), on all three term implementations** (src/pl-ressymbol.jl § `$expr/n`).
* **The functor.** A compound whose head is not a symbol — a variable, a grounded value, a compound,
  or none (`()`) — has the functor `$expr/n`, `n` its number of children, every child an argument.
  Its name is RESERVED, as upstream's reserved symbol `dict` names the dict functor (pl-dict.c
  `FUNCTOR_dict`): `'$expr'(X, a)` is another functor. No term is the symbol `$expr`.
* **Standard order** (`compare_functors`): arity first — `f(a) @< (X a)`, `(X a b) @> f(a, b)` —
  then `$expr` before every symbol name of the same arity (a reserved name before text atoms, and
  `$` before `[` by `strcmp`), then the children left to right. Before Q2 the kernel ordered by
  the number of CHILDREN, so `(X a) @< f(a)`.
* **Head code**: `H_FUNCTOR $expr/n` (`expr_functor(n)`, one operand per `n`) where it was
  `H_FUNCTOR 0` — the arity is in the code. The word is a hashed functor word like every other
  until V1's functor table; it carries `FIRST_MASK`'s bit, which no upstream key or operand
  carries, so `isExprFunctor` is exact. **Superseded by V1 L2:** the operand is
  `functor_operand(0, n)`, literal 0, which no symbol-headed compound has, and the bit and its
  helpers are gone.
* **Unification is unchanged and decides the index**: `$expr/n` unifies with ANY compound of `n`
  children, child by child (`(X a) = f(a)` binds `X = f`; `_unify_functor`). So `argKey` and
  `indexOfWord` key it as a WILDCARD, as a variable. Among same-functor clauses it then keeps the
  index from going deep, as `q(_)` does in swipl (10.1.16, probed) — where a deep key would read
  its arguments misaligned with theirs. The VM must match the same way (V2–V4): `H_FUNCTOR $expr/n`
  against any compound of `n` children, `H_FUNCTOR f/k` against a `$expr/(k+1)`.
* **Reviewed (user, 2026-10-04): all three choices approved** — the reserved name; child-by-child
  unification with the index wildcard; the marking bit. Two requirements came with them, both done:
  * the VM's obligation is pinned NOW, in both directions, as expected failures (`@test_broken`)
    until V4a: `H_FUNCTOR $expr/n` against any compound of n children, and `H_FUNCTOR f/k` against
    a `$expr/(k+1)` argument. `ok1 == ok2` fails a VM that does one side only, and a
    `PL_next_solution` in the kernel without the test wired to it fails too (V4a's gate);
  * the bit (`EXPR_FUNCTOR_MASK` = upstream's `FIRST_MASK`) is documented beside the word layout
    (src/pl-incl.jl) and tested: no `name/arity` word over 20000 random names and arities, no
    symbol-headed head's operand, and no all-ones `MK_FUNCTOR`/`MK_ATOM` input carries it.
    (Retired in V1 L2, with the test re-pointed to literal 0.)
* **`=@=` and the hashes** already treated it as one functor (same number of children; name hash 0;
  `C` and the child count) — now named so.
* **Pinned failing first** (test/core_lang/test_expr_functor.jl, 48 assertions on each
  implementation): 4 standard-order and 3 head-code assertions failed before. The index assertions
  passed before (key 0) and are mutation-proved: keying `$expr/n` by its word drops the answer of
  `p(f(a))` from `p((X a))`.
* **Found while building it — Q1's `[]` as a FUNCTOR name:** functor words named a symbol by its
  `sym_hash`, a text hash, so `[](K)` and `'[]'(K)` shared a key that swipl's two atom handles never
  share (`[](a) \== '[]'(a)`, probed). The index differential pins it (`nqf_d`, `nqf_s`: before the
  fix, `nqf_d('[]'(3), 58)` was nondet where swipl is det, and the assessment differed). Now a functor
  named `[]` is named by `ATOM_nil`, as the atom `[]` is keyed (`_functor_name`).

**Q3 — the builder under `false`, upstream's order under `true`/`error`: APPROVED.** Upstream confirms the
split: under `false`, `H_VAR` in write mode copies (or trails a local-stack variable to the new cell) and
continues; otherwise it falls through to `do_unify`/`unify_ptrs` against the already-bound structure.
Two additions:
* the builder is a **stack** (write mode nests — an `H_FUNCTOR` inside a structure being built) and is
  reset on every `CLAUSE_FAILED`;
* the three-mode differential extends to **head unification** in V4a: random clause heads called with
  random goals under all three `occurs_check` modes, comparing bindings, failures and error terms with
  swipl.

**Condition 1 — memory outside the local stack.** Upstream keeps deterministic programs small two ways:
trail elision (`Trail()` skips global cells newer than `mark_bar`) and garbage collection of the global
stack. The kernel trails every binding and shrinks the binding store only by backtracking to a mark, so
a long deterministic run (`concatenate/3` on 10⁵ elements, an agent loop) grows the trail and the store
linearly even with a flat local stack — and a local-stack gate cannot see it.
* Trail length and store size join the flatness measurements, so the growth is VISIBLE and measured.
* **Design item, recorded now: a binding-store collector** — the analogue of `pl-gc.c`'s marking from
  frames and choice points — designed before any long-running workload uses the VM.
* Correction to decision 2's reasoning: a key DOES have an age. Kernel-issued keys come from a monotonic
  counter, so a key's value is its age, and a choice point can record the counter at creation. That
  makes `mark_bar`-style elision possible — but an untrailed binding then needs the collector to reclaim
  its entry. Both routes lead to the same collector; which one is decided when it is designed.

**Condition 2 — decision 5's dispatch: typed function pointers are a candidate.** Every built-in has the
same signature, so a `FunctionWrappers.jl`-style typed wrapper (one concrete type per term type `T`)
stores a callable pointer in a table without dynamic dispatch — what upstream does with C function
pointers. It would make `PL_register_foreign` the same mechanism instead of a deferred separate design,
and avoid one very large generated function. V5 measures both (call overhead, JET, compile latency) and
takes the faster one that passes the zero-dispatch gate.

**Condition 3 — registers mirror upstream's `SAVE_REGISTERS`/`LOAD_REGISTERS` exactly.** Of decision 3's
two options, the second: run-loop locals for speed, written back to `LD` and reloaded at exactly the
places upstream calls `SAVE_REGISTERS(QID)`/`LOAD_REGISTERS(QID)`, under those names — so the port stays
line-for-line comparable and a missing sync shows as a missing macro.

**Condition 4 — V9 is split** into separate steps, each with its own gate, when it is reached.

**Decision 3, refined when V3 was built (user, 2026-10-05):** upstream's struct widths, so positions
are swipl's; four refinements of the drop rule; a per-slot `clause_choice` pool; mutable pooled
records — § "V3 — machine state" below. They take precedence over decision 3's text where they differ.

## MOD1 — the module table, the super modules, `'$module_property'/2`, `set_module/1` (R2, D-0149)

pl-modul.c at the pin, the module record and table of pl-incl.h. Decisions (D-0149 MQ1-MQ9, D-0151 item 7):
* **`module_t` is mutable** (MQ1; bench H1). Fields as upstream plus `atom`, `index`, `public_order`, `code_data`.
  `public` is a contextual keyword of Julia 1.11, so the field is `public_`.
* **`module_table` versus the design's `modules_table` Dict (D-0151 item 7, design M2).** The design kept
  `gd.modules::Vector` and added a name Dict beside it. MOD1 makes `gd.modules` ONE `module_table{T} <: AbstractVector{module_t{T}}`
  (the vector in creation order plus a name index `names::Dict{UInt64,Int}`, keyed on `sym_key`). Reason: `gd.modules[i]`,
  `length`, `sys, user = gd.modules` and the callers `isCurrentModule(gd.modules, name)` (pl-read.jl, pl-write.jl, pl-proc.jl)
  and `_lookupModule!(modules, cd, name)` keep their form, so no edit in another stream's reader; the table and its index
  cannot be updated apart from each other. Upstream's table is one hash table by atom (`GD->tables.modules`); this is the same
  single table, enumerated in creation order (D-0149 item 1 DIVERGES class).
* **No per-thread lookup cache** (MQ2, representation-only): it returns what the table returns.
* **`size(_)` answers the kernel's own byte count** (MQ3), computed by walking the module's clauses; **`program_size(_)` reads
  `code_size`**, kept at upstream's sites in bytes (S13PSP); compared with swipl by relations. `last_modified_generation`
  is ported: `setLastModifiedPredicate!` (pl-proc.jl) is called from `assertDefinition!` and `retract_clause!`.
* **`set_module(program_space(N))`** (S13PSP): N below the use raises `permission_error(limit, program_space, M)`, else N is the
  limit `compileClause` and `'$vm_assert'/3` check (`resource_error(program_space)`).
* **`ReadingSource(ld)`** is the test the source-file reads already made (line above 0 and a file set); upstream's is `source_line_no >= 0`.
* The `module` PRED_DEF table is registered between `list` and `prims` (pl-ext.c order); 8 entries.
* Not in MOD1: `import_module/2`, `'$current_module'/2` (MOD6), `strip_module/3` and the context module (MOD2),
  export/import (MOD5a), `$declare_module`/`$destroy_module` (MOD5b).

## LB1 — the reader's term positions, `read_clause/3` (R2, loader_boot.md LD10)

* **Ported (C)**, pl-read.c @ cbf4e189: `get_int_arg`, `opPos`, `unify_atomic_position`,
  `unify_string_position`, `set_range_position`, `unify_read_term_position` (`'$stream_position'/4`),
  the `positions`/`pin`/`pv` threading of `complex_term`, `simple_term`, `queue_out_op`,
  `build_op_term`, `prepare_op` and the list, bracket and compound readers (`term_position/5`,
  `list_position/4`, `brace_term_position/3`, `parentheses_term_position/3`, `string_position/2`,
  `From-To`); `read_clause` with `term_position` and `subterm_positions` honoured, registered as
  `read_clause/3` (PRED_IMPL); pl-file.c `getInputStream`, `getTextInputStream`.
* **DIVERGES:** a position term is laid out on the cells by the ORIGINAL `_unify_position!` (no
  `PL_unify_term`, as pl-error.jl since f3b-4); `out_entry` is immutable, so `build_op_term`
  rebuilds the entry with `opPos`'s term; `get_int_arg` reads the term type's integer; the stream
  argument of `read_clause/3` is a standard stream's alias (`get_stream_handle`: S1's stream table
  widens it).
* **NOT PORTED:** `end_range` (its one caller is the dict reader); a syntax error on a standard
  stream keeps `unify_location`'s refusal (`stream(S, L, LP, C)`, with S1).
* **Gates:** test/core_text/test_read_positions_swipl.jl (new, three term types; `subterm_positions`
  and `term_position` compared as terms with swipl 10.1.19 over a hand corpus, kind-aimed texts,
  user operators incl. block operators, generated `writeq` texts, and read_clause/3 on streams);
  test_read.jl's upstream `valid_position_*` and `pos_block` units. Mutants: tools/mutants/LB1.py.
  No bench: the reader, not the run loop (D-0185).

## AV6 — copying attributed variables and the walkers that see them (att. vars, step 6)

What AV6 ports (all on the cells; the C half only, design.md Q3 (a)):

- **pl-copyterm.c**: `COPY_SHARE` / `COPY_ATTRS` flags in `cp_options`; `COPY_ATTRS` copies an attvar's attribute list into a new
  attvar (`alloc_attvar`, pl-attvar.c, in src/pl-attvar.jl) — `copy_term/2`, `duplicate_term/2` and the exception ball
  (`copy_exception!`) pass it, `copy_term_nat/2` does not (an attvar becomes a plain variable). Also `unshare_attvar`,
  `must_copy_attvar`, the attvar branches of `can_share`, `mark_for_copy`, `mark_for_duplicate`, `cp_unmark`,
  `exitCyclicCopy` (two stack entries per attvar, told apart by `isRef`) and `copy_term`. An attvar's copy marks live in its word
  (the tag survives them); without `COPY_ATTRS` a shared attvar's `VAR_MARK` is the side-vector bit, as for a variable.
  `unshare_attvar` is written for an attribute list made of `att/3` terms; the kernel supports no other compound in such a
  list.
- **pl-rec.c**: `PL_TYPE_ATTVAR` (0x0f) and `PL_REC_ALLOCVAR` (0x10) in `compile_term_to_heap` / `copy_record` / `restoreVars`, so
  findall/3 and bagof/3 keep the attributes of a stored variable (assert should drop them: pl-comp.jl:365 exports an attvar
  as a variable since AV3 — verified: swipl 10.1.19 `put_attr(X,a,1), assertz(f(X)), f(Y)` gives a plain Y; the compiler was not touched). DIVERGES: an attvar's `vars` entry is two Ints, its saved word under the NEGATED position (upstream: the low
  bit of the pointer, `mkAttVarP`).
- **pl-prims.c**: `term_attvars/2` and `'$term_attvar_variables'/2` (upstream pl-prims.c:3733/3763, not pl-attvar.c) on
  `term_variables_loop_cells` with `TV_ATTVAR` (1) and `TV_ATTS` (8); `free_variables_loop_cells` admits an attvar (`canBind`),
  so bagof/3 and `^` see it as a free variable.
- **Not ported / waits**: `copy_term/3` and `attribute_goals//1` (R2: phrase/DCG), `copy_term/4` (`COPY_MARKED`), `frozen/2`.
- **FB7**: `put_attr(X,a,1), catch(throw(X),B,true)` — `throw/1` refuses an attributed ball as a variable (`PL_is_variable`), so B is
  the instantiation_error (swipl 10.1.19, probed 2026-10-27; row fb7). Rows fb7c/fb7a: a cleanup run by
  `dbg_discardChoicesAfter` can raise and catch its own ball and clear the bin, so only the restore after the discard puts the outer
  ball back — which makes mutant FB7 non-equivalent (tools/mutants/F3b1.py); the `@assert k != DU_CELL` at src/pl-wam.jl fires on those rows.

Tests: `_WK_AV6_ROWS` (test/core_lang/test_attvar_wakeup.jl); mutants: tools/mutants/AV6.py.

## AV7 — freeze/2: `'$freeze'/2` and boot/attvar.pl's freeze clauses (att. vars, step 7)

What AV7 ports:

- **pl-attvar.c `freeze`** as `pl_dfreeze2_va` (src/pl-attvar.jl, registered as `'$freeze'/2` in `system`): a plain variable gets a
  `freeze` attribute holding the goal; an attvar with a `freeze` attribute gets `'$and'(Old, New)` (the old goal first); an attvar
  without one gets `att(freeze, Goal, [])` appended where its list ends (`vp`); a bound first argument fails, so freeze/2 calls the goal.
- **boot/attvar.pl** as boot stand-ins in `system` (src/pl-ext.jl, after `_boot_attvar!`; design Q2 (a), until R2 loads boot/):
  `_boot_freeze_uhook!` defines `uhook(freeze, Goal, Y)` before the general `uhook/3` clause, as in the file (attvar.pl:76-84: an
  attvar Y with a freeze goal G2 gets `'$and'(G2, Goal)`, an attvar without one gets Goal, otherwise `unfreeze(Goal)` runs it) and
  unfreeze/1 (attvar.pl:98-102, `'$and'` split); `_boot_freeze!` defines freeze/2 (attvar.pl:109-116), both clauses `P_LOCKED`.
- **DIVERGES** (representation only, behaviour identical on every row): the cells come from `allocGlobalCells!` (upstream
  `gTop += 3` / `+= 4`); upstream's `*goal` is `_link_val_loc!(goal)` — an unbound goal (only by a direct call of the private
  `'$freeze'/2`) stores a FRESH variable (word 0; swipl 10.1.19 prints `fresh` too, rows fz16/fz17), an attvar goal its reference
  where upstream copies the attvar word. No `meta_predicate` before R2 (design Q4 (a)): freeze/2's first clause qualifies the goal
  itself with the context module, which is `user` until contextModule is ported.
- **Not ported / waits**: frozen/2 (R2: it needs `attribute_goals//1`/phrase; six known-difference rows `_FZ_KD` pin the
  existence_error with swipl's answer in a comment), the O_CALL_RESIDUE entries (AV9); `'$suspend'/3` and when/2: AV8.

Tests: `_WK_AV7` (21 rows) and `_FZ_KD` (6) in test/core_lang/test_attvar_wakeup.jl; mutants: tools/mutants/AV7.py. Row fz18
holds uhook's cut (mutant AV7-U2): the rows share a fixture whose `user:attr_unify_hook/2` module `freeze` sees by default
import, so without the cut fz04/fz15 still answer `no`/`failed` (swipl 10.1.19 with the cut removed, too); fz18 asserts a
succeeding `freeze:attr_unify_hook/2`, which only the general clause reaches.

## AV8 — when/2's C half: `'$eval_when_condition'/2`, `'$suspend'/3` (att. vars, step 8)

What AV8 ports:

- **pl-attvar.c `when_condition`, `is_or`, `add_or`, `make_disj_list`** and `eval_when_condition` as
  `pl_deval_when_condition2_va` (src/pl-attvar.jl, `'$eval_when_condition'/2` in `system`): satisfied `nonvar/1`, `ground/1`
  conditions become `true`, a `,` keeps what is left, a `;` with a true side is `true`, nested disjunctions join into
  `or(List)`; an unbound condition is the instantiation error, any other non-condition `domain_error(when_condition, A1)`,
  a cyclic one (checked at depth 100) `type_error(acyclic_term, A1)`. An attributed variable as the condition is not `isVar`
  (pl-data.h:229): E_DOMAIN_ERROR, which pl-error.c:266 (`PL_is_variable`, canBind) turns into instantiation_error (row we13).
- **pl-attvar.c `suspend`** as `pl_dsuspend3_va` (`'$suspend'/3`, `PL_FA_TRANSPARENT`): the goal qualified with the context
  module unless `_:_`; a plain variable gets attribute `call(Goal)`, an attvar whose attribute is `call(G0)` gets `call((G0,Goal))`
  (trailed), any other value fails, a missing attribute is appended; a bound first argument is `uninstantiation_error`.
- **library/when.pl** is no longer ported by a stand-in: the boot stand-in `_boot_when!` (when/2 and trigger_first/2 in `system`)
  was removed by WHEN2 (audit D-0446 item 1) once trapUndefined autoloaded; when/2 is autoloaded from library/when.pl, as in swipl
  (rows wm01-wm04 pin `current_module(when)`, `imported_from` and a pending goal).
- **DIVERGES** (representation only, behaviour identical on every row): `when_status` as Int constants, E_NOSPACE never returned
  (`allocGlobalCells!` grows the stack; no `retry:`); results returned as `(rc, word)`; `'$suspend'` dereferences its goal and
  builds `call(Goal)` in 2 cells (upstream 3); the context module is `user` until contextModule is ported (design Q4 (a)).

Tests: `_WK_AV8` (33 rows: we01-we21, su01-su08 from lk-channel evidence/AV8/swipl_probe_rows.pl, wh05-wh07, wh10) and `_WK_AV8W` (4 rows, WHEN2) in
test/core_lang/test_attvar_wakeup.jl, re-checked on swipl 10.1.19; mutants: tools/mutants/AV8.py.

## AV9 — deterministic/1 and call_residue_vars/2 (att. vars, step 9)

What AV9 ports:

- **pl-prims.c `deterministic`** as `pl_deterministic1_va` (src/pl-prims.jl): walks the choice points from `BFR`, skipping every
  type but CHP_CLAUSE and CHP_JUMP (catch/3's CHP_CATCH, the query's CHP_TOP); the calling clause's own CHP_CLAUSE (`frame == FR`)
  answers `true`, a CHP_CLAUSE/CHP_JUMP above the clause's frame `false`, one below it `true` (the CHP_CLAUSE case falls through
  into CHP_JUMP's, as upstream's `switch`). `FR` is `environment_frame->parent`: the foreign call's own frame is the environment.
- **pl-attvar.c O_CALL_RESIDUE**: `trail_new_attvar` (a BARE address entry for the new attvar cell while
  `call_residue_vars_count` is not 0, called by `make_new_attvar` and `put_new_attvar` just before the `Trail(p, …)`, as upstream),
  `get_value`, `deRefM`, `has_attributes_after` (an att/3 made after the choice point, a value cell assigned after it, or a value
  compound made after it), `scan_trail`, `'$attvars_after_choicepoint'/2`, `'$call_residue_vars_start'/0`, `'$call_residue_vars_end'/0`;
  the LD field `attvar_call_residue_vars_count` (src/pl-global.jl). **pl-wam.c `existingChoice`** (src/pl-wam.jl).
- **boot/attvar.pl** call_residue_vars/2 (two clauses: `setup_call_cleanup` over run_crv/4, then `(Det == true -> ! ; true)`; the
  second clause fails) and run_crv/4, as the boot stand-in `_boot_call_residue_vars!` (src/pl-ext.jl, after `_boot_when!`,
  `system`, `P_LOCKED`; design Q2 (a)). No `meta_predicate call_residue_vars(0, -)` before R2 (design Q4 (a)).
- **THE MARK (representation, AS IS — no side set, no DIVERGES):** `scan_trail` sets and clears upstream's `MARK_MASK`, bit 6 of the
  assigned cell's word. The bit is free in every word here (src/pl-prims.jl "THE BITS": tag bits 0-2, storage 3-4, variant 5, MARK 6, FIRST 7,
  payload from 8; `isRef`/`isAttVar`/`isTermW` read the tag bits, `unRef`/`valPtr` the payload). Every trailed assignment is of a
  global cell (`TrailAssignment!`, which asserts MARK clear), and `scan_trail(ld, ch, false)` clears every mark before the predicate
  returns, as upstream. A bare `trail_new_attvar` entry is skipped by `scan_trail` (only value entries step down) and undone by
  `Undo!`'s `_untrail!` (`setVar(*p)`), as upstream's. It matters where backtracking keeps the global stack: a compound ball
  (`freezeGlobal!`) — row cr35.
- **DIVERGES** (representation only): positions for addresses — a mark's `globaltop` is the LAST cell in use, so upstream's
  `>= mark.globaltop` is `> globaltop`; the trail entries above a mark are `trailtop+1:length(trail)`; `Chp` is the choice point's
  local-stack position (`PL_unify_choice`), which `existingChoice` takes and turns into the record's index (0: none); the type-range
  test of `existingChoice` holds for every `choice_type`, so it is not repeated; `deRefM` returns `(p, w)`; the list cells come
  from `allocGlobalCells!`, which grows the stack (no `grow:`/`retry:`); `pushWordAsTermRef(list)` is a new term reference freed
  with the foreign frame (as unifiable/3's). deterministic/1 compares the records' `base` for `(void*)BFR > (void*)FR` (a top
  frame's NULL parent is position 0).
- **Not ported**: `on_attvar_chain` (a CHK_SECURE check only), `wakeup_state_exception`.

Known-difference checklist item (AV9, pending R2): **cr11** `call_residue_vars(_, _)` raises
`error(instantiation_error, context(system:run_crv/4, _))` in the kernel, where swipl 10.1.19 names `'$attvar':run_crv/4` —
run_crv/4 is boot/attvar.pl's, in module `'$attvar'`, and the stand-in is `system`'s until R2 loads boot/attvar.pl in its module.
Pinned in test/core_lang/test_attvar_wakeup.jl (`_CR11_KERNEL`, `_CR11_SWIPL`, re-run live); it closes when R2 moves the stand-in.

Tests: `_WK_AV9` (51 rows: dt01-dt10, cr01-cr07, cr09, cr10, cr12-cr15 from lk-channel evidence/AV9/swipl_probe_rows.pl; dt11-dt16,
cr07b, cr16-cr27, cr29-cr35, cr38, cr39 added for the mutants; cr08 dropped: its module has no hook) and the cr11 block in
test/core_lang/test_attvar_wakeup.jl, re-checked on swipl 10.1.19 (the probe's t1..t10 as `av9_t1..`, the fixture
`_WK_AV9_FIXTURE`, passed to `_wk_check_rows` as `extra`); a white-box test of `trail_new_attvar`'s bare entry and the count's
up and down (no Prolog-level row sees it); mutants: tools/mutants/AV9.py. The fixture defines its own `av9_once/1` and
`av9_member/2` (swipl's lists.pl definition): `once/1`, `member/2` and the other library predicates are not in the kernel before
R2 (an existence error), and both engines run the same fixture code.

## SSU1 — single sided unification: compile, store, decompile (R2, evidence/r2/design/ssu.md §7)

What SSU1 ports (pl-comp.c, pl-proc.c, pl-supervisor.c, pl-error.c, boot/init.pl at the pin; the run loop is NOT touched):

- **Reading the clause:** `is_neck` returns the SSU flags (`=>/2` `SSU_COMMIT_CLAUSE` 0x0100, `?=>/2` `SSU_CHOICE_CLAUSE`
  0x0200, pl-incl.h, with `CLAUSE_TYPE_MASK` and `CLAUSE_SSU_FLAGS`); `get_head_and_body_clause` returns them, `UNIT_CLAUSE`
  for a fact (design D3: DIVERGES only in returning what upstream writes through a pointer).
- **Compiling** (`compileClause`'s `flags`, `_compile_clause_head!`): `I_CHP` first; after the head `I_SSU_COMMIT` or
  `I_SSU_CHOICE` where a rule has `I_ENTER`; an SSU clause whose body is `true` gets `I_SSU_*` and `I_EXIT` and is no
  `UNIT_CLAUSE`; `head_unify` as upstream's (`?=>` always moves leading unifications into the head, `=>` never); the four
  `initVMIMerge` entries (a void before `I_SSU_*` merges away). The three instructions are declared after `I_FREDO`
  (codes 145-147) with their `code_info`; `I_CHP` (38) was declared before.
- **Storing:** `add_ssu_clause` (design D4): the first clause decides `P_SSU_DET`; mixing raises
  `permission_error(assert, procedure, PI)` (`ERR_PERMISSION_SSU_DEF`). `assertDefinition!` takes `ld` and returns
  `nothing` when refused, before anything is linked; `assertProcedure!`, `assertProcedureSource` and `assert_term!` pass
  the `nothing` on. A 4-argument `assertDefinition!` without `ld` stays for the tests' database builders: it asserts the
  clause and the predicate are not SSU.
- **The supervisor:** `chainPredicateSupervisor` prepends `S_SSU_DET` for a `P_SSU_DET` predicate (H7: every reader of a
  supervisor starts at its first word, and `codes_crefs` is indexed by operand).
- **Decompiling** (design D5): `_body_start` and the head walkers (`skipArgs`, `argKey`, `arg1Key`, `decompile_head!`)
  treat `I_SSU_*` as `I_ENTER`; clause/2 splits any neck; `'$rule'/2` (`IS_RULE`, `pl_ruleva_va`) builds
  `clause_functor(flags)(H, B)`, or the bare head of a fact. retract/1 writes upstream's `CLAUSE_SSU_FLAGS` test; since BP2
  (upstream ea1b569bd) `cl` takes the neck of the call's flags, so `retract((H => B))` removes an SSU clause (the backport list).
- **The consult stand-in** (D7, boot/init.jl `store_clause!`, deleted with the file at LB4): `(H, G) => B` becomes
  `?=>(H, (G, !, B))`, or `H => B` when `'$is_true'(G)` and the `optimise` flag (init.pl:4114-4121, 4131-4133).
- **Calling an SSU predicate** raised `NotPortedError` naming `S_SSU_DET` until SSU2 (the run loop's refusal of a
  declared instruction outside `VMI_RUN`); SSU2 runs `I_CHP`, `I_SSU_*`, `S_SSU_DET` and the matching-rule error.
- **Not here:** `'$rule'/3`, clause/3's `CLAUSE_TYPE_MASK` test and `fixup_ssu` (instance/2's clause branch) came with D1; rule/2,3 and
  expand.pl's guard expansion (LB4); listing (LB5); `fix_ssu`/`check_ssu` (reconsult: LB6); QLF flags (no QLF).

Closed difference (SSU1 checklist, closed by the D stack): **a05** `assertz((d5(X), X > 0 => true))` and **k01** `assertz((a, b))`
raise swipl 10.1.19's `permission_error(modify, static_procedure, (',')/2)` since `_boot_control!` (src/pl-ext.jl:240) defines
`system:','/2`, so `isStaticSystemProcedure` finds it. Not an SSU gap (k01 has no SSU neck). Parity rows in
test/compile/test_ssu_compile_swipl.jl (`_SU_PARITY`, swipl's line re-run live).

Tests: test/compile/test_ssu_compile_swipl.jl (the v-, c- and a-rows of evidence/r2/design/ssu_rows.out, swipl 10.1.19;
test/db/test_assert_swipl.jl's SSU refusal flipped to the assert's answer and the call's refusal); mutants: tools/mutants/SSU1.py.

## BLOB — non-text atoms (`blob/2`) in the term interface (R2, D-0153, D-0200)

What BLOB adds (pl-atom.c blob types, seen through the term interface; `is_blob` / `blob_type` / `blob_handle` / `blob_rank`):

- **A blob is an atom term that is not text**: `atom/1` is false, `atomic/1` true, `callable/1` and `compound/1` false;
  `atom_length/2`, `atom_codes/2`, `atom_string/2`, `atom_chars/2` raise a `type_error`. `isTextAtom` (pl-incl.h), `charCode`,
  `PL_is_callable` (pl-fli.c) and the compiler's callable test (pl-comp.c, five sites) exclude it. The compiler's atom word for a
  blob is its handle (`_blob_term!`, `_atom_word!` in pl-inline.jl): no text, no lookup.
- **`blob/2`** (pl-atom.c `PRED_IMPL("blob", 2, ...)`, as `pl_blob2_va` in pl-fli.jl, which `PL_is_blob` it calls): `stream`, `clause`,
  `mutex`, `text`, `reserved_symbol` (`[]`); it fails on a number and a string.
- **`current_blob/2`** (pl-atom.c, `current_blob` in pl-fli.jl): the first-call branch is `blob/2`'s; with a variable blob it walks the
  atom table by index (`ForeignRedoInt(index+1)`), skipping the atoms that hold no interface symbol (no Prolog term can hold one); no AGC.
- **Standard order** (pl-prims.c `compareAtoms`): by `type->rank`: numbers, strings, then the blob types in registration order
  (stream, clause, mutex: ranks -3, -2, -1), then `[]` (0), then text atoms (>= 1). Verified against swipl 10.1.19 (78 live rows).
- **Term hash** (pl-termhash.c): a blob hashes the TYPE name, as `[]` (`reserved_symbol`) and `'[]'` (`text`) hash apart.
- **Written form**: `<stream>(0x<hex>)`, `<clause>(0x..)`, `<mutex>(0x..)` for write/print/writeq/write_canonical (also `show` of
  the reference type). swipl prints the C address, which a `Term` cannot reproduce: the test pins the SHAPE, not the digits
  (upstream's default `writeBlob` would print `<#hex>` of the payload; the stream/clause/mutex types print the shape above).
  Known-difference checklist item: `<clause>`, `<record>`, `<undo>`, `<stream>`, `<thread>`, `<message_queue>` and `<trie>` blobs are
  written by their `write` hooks, raw as upstream's `Sfprintf`, with the number in the database's table where swipl prints an address.
  Pinned with the exact number in test/core_lang/test_blobhooks_leftrows17.jl, swipl's form in a comment.
- **Not covered**: dead blobs (`deadBlobType`), blob types with their own `compare`/`write`/`release` hooks.

Known-difference checklist item (D-0200, D-0149): two blobs of ONE type compare by CREATION INDEX (the handle) in the kernel
(`compareAtomsBlob`, src/pl-prims.jl; `compare/3` in default_term.jl), where swipl orders streams and clause references by ADDRESS
(`S` before `S2` can give `compare(>, S, S2)`; `msort([S,S2,O])` gave `O,S2,S`, 10.1.19). A representation DIVERGES: the payload
is a C pointer a `Term` does not have. Pinned in test/core_lang/test_blob.jl (known-difference block) with swipl's answer in a
comment.

Tests: test/core_lang/test_blob.jl (182 tests per term type: 78 live swipl rows + 39 pinned `_BL_TABLE` rows + the interface block);
mutants: tools/mutants/BLOB.py.

## SSU2 — single sided unification: the run loop (R2, evidence/r2/design/ssu.md §7)

What SSU2 ports (pl-vmi.c, pl-wam.c, pl-trace.c at the pin; design D1, D2, D6, D8):

- **`I_CHP`, `I_SSU_CHOICE`, `I_SSU_COMMIT`, `S_SSU_DET`** join `VMI_RUN` as labels of the run loop. `I_CHP` pushes a
  `CHP_DEBUG` choice point unless the newest one is the frame's own (`S_STATIC`'s `CHP_CLAUSE`, or the one
  `shallow_backtrack` moved), so the mark is taken before the head runs. `I_SSU_*` fail the clause (`CLAUSE_FAILED`)
  when the trail grew past that mark — the head bound a cell of the goal, which is older than the mark and so always
  trailed (`mark_bar`; design H1, white-box tested per head instruction). `I_SSU_COMMIT` clears `FR_SSU_DET` and pops
  the choice point: `lowerLTop!` to its record (dropped, decision 3; no record above it, asserted: H3), `BFR` to its
  parent, no `DiscardMark` (D2, as upstream). `S_SSU_DET`, the supervisor prefix since SSU1, sets `FR_SSU_DET`.
- **The matching-rule error:** `ssu_or_det_failed`'s `FR_SSU_DET` branch (its assertion removed) raises
  `existence_error(matching_rule, Goal)`, the goal built by `put_frame_goal` (pl-trace.c, NEW in src/pl-trace.jl: the
  frame's arguments as they are, `Module:Goal` outside `user` and the system modules). The three ways there were
  already ported for `$/0` (V9f): `S_STATIC`'s `CHP_DEBUG` on an index miss, the `CHP_DEBUG` branch of
  `deep_backtrack`, and `frameFailed` (an `S_LIST` miss: no choice point of the frame).
- **`?=>` as upstream (D8):** a `?=>` clause that exits without a cut leaves `I_CHP`'s choice point with `FR_SSU_DET`
  set, so backtracking into it raises the error (s48, s49, d03). catch/3's `I_EXITCATCH` and call_cleanup/2's
  `I_EXITCLEANUP` step over `CHP_DEBUG` choice points (pl-vmi.c), so inside them it never comes (s26, d05, as swipl).
  The stepped-over `CHP_DEBUG` records are released by `exit_continue`'s `lowerLTop!` (src/pl-wam.jl), the kernel's form
  of upstream's stack-pointer move (pl-vmi.c:4908-4911 I_EXITCATCH, :4843-4844 I_EXITCLEANUP: only `BFR` moves); no
  marking (D-0219). The F1 white-box testset checks the pools at every answer under catch/3 and setup_call_cleanup/3.
- **Static:** the four labels join the call path whose spans must not allocate (static_analysis_body.jl); an SSU call
  allocates at most one pooled choice record. `put_frame_goal` has its manifest entry.
- **Not here:** the debugger's branches (`BFR->type = CHP_DEBUG` in `I_SSU_COMMIT` and `I_EXITCATCH`; since S13TRC1); `put_frame_goal`'s
  tracer callers (pl-trace.c:1165, :1282, :1334, :2583); library(lists)' SSU predicates (s54/s55: LB5; their
  qualification is tested on a module of the test's own, s58/s59).

Tests: test/core_lang/test_ssu_swipl.jl (the s-, d- and a01/a04/a09 rows of evidence/r2/design/ssu_rows.pl, re-run on swipl
10.1.19 and extended: s58-s68, d05; the H1 white-box; determinism at the query API); test/db/test_assert_swipl.jl's SSU
call flipped from the refusal to `ok`; test/compile/test_ssu_compile_swipl.jl's refusal testset removed. Mutants:
tools/mutants/SSU2.py.

## SSU1b — the `det/1` supervisor prefix `S_DET` and its setter (R2, evidence/TAB1/ssu1b_handoff.md)

`S_DET` is NOT the SSU opcode: at the pin it is the `det/1` supervisor prefix (pl-vmi.c:3749 `VMI(S_DET,0,0,()) { setLocal(FR, FR_DET); }`;
the SSU one is `S_SSU_DET`, :3743, SSU1/SSU2). What SSU1b ports:

- **The opcode** `S_DET` in the table (src/pl-vmi.jl, right after `S_SSU_DET`; every later number is derived by tools/renumber_vmi.py) and its
  label in the run loop (src/pl-wam.jl: one store, `FR_DET` into the frame's flags). With the label, `exit_det_error`'s `property` branch is
  reachable (the frame a `det/1` predicate leaves with a choice point or fails).
- **The emission** (`chainPredicateSupervisor`, pl-supervisor.c:379-418): when `P_DET` is set the supervisor starts `S_DET`, after `S_SSU_DET`
  when both flags are set, before the `S_MQUAL` run of a transparent meta-predicate, as upstream orders them. A tabled predicate gets the prefix
  through the same chain (`$c_wrap_predicate` calls it). `skipWrapperPrefix` (pl-wrap.c:181) steps over the one-word `S_DET` as over `S_SSU_DET`.
- **The setter** `setDetDefinition!` (pl-proc.c:3744-3758) reached from `setAttrDefinition` (`'$set_predicate_attribute'(P, det, Bool)`): set or
  clear `P_DET`, then reset the supervisor to `S_VIRGIN` (`freeCodesDefinition!`), so the next call chains `S_DET` in or out. The refusal
  `setAttrDefinition: attribute $attr` is deleted.
- **The reload half:** `fix_det` (pl-srcfile.c:1302-1310, src/pl-srcfile.jl) was ported with LB6a and matches the C line by line; it drops `P_DET`
  and, through `freeCodesDefinition!`, the `S_DET` supervisor of a predicate whose reload no longer declares det (`setAttrProcedureSource` records
  `P_DET` in the reload and also applies it, as `P_DET` is outside `P_ATEND`). White-box rows: test/db/test_reload_blocks_swipl.jl `r19b`; the second
  consult itself is written on the S09 stack (`startConsult` calls `startReconsultFile`).
- **Not here:** the `det/1` directive and `$/1` as predicates (boot/init.pl: R2's consult); `PRED_DET` of the saved state (pl-qlf.c:1162 in
  `loadPredicateFlags`, :3136 in `predicateFlags`): both functions are unwritten in the kernel, on main and on the QLF line (`wip/qlfrd2`: the
  predicate writer and reader of the state file are unwritten, `state` is `nothing`); owner LB3 (docs/r2_owners.tsv `kfile:pl-qlf.jl`).

Tests: test/core_lang/test_det_ssu_swipl.jl (upstream's `det_decl` unit of tests/core_lang/test_det_decl.pl and the tabled SSU case
`ssu_complete_fails` of tests/tabling/test_tabled_supervisor.pl as kernel rows, answers pinned on the pinned swipl; white-box rows on the supervisor
and the frame flag; the wrapper-skip rows). Mutants: tools/mutants/SSU1B.py.

## S1 — stream blobs, user aliases, open/3,4 and close/1,2 (R2, D-0149, flags_rest.md §4 D10)

What S1 adds (pl-file.c, pl-files.c `PL_get_file_name`, pl-stream.c `Sopen_file`/BOM/references, pl-error.c `ERR_FILE_OPERATION`):

- **A stream Prolog knows has a table entry** (`getStreamContext`: `gd.stream_table`, `IOSTREAM.context` its index; upstream's
  `streamContext` hash table and `stream_context`). **User aliases** are `gd.stream_aliases` (key: the atom's `sym_key`) and
  `gd.stream_alias_names` (each stream's alias list); the standard names stay `standardStreams`.
- **A stream blob is an atom of the non-text blob type `stream`** (`stream_blob`: `PL_BLOB_UNIQUE`, the BLOB commit's interface, D-0153):
  its payload is the 16 bytes of a `stream_ref{read, write}` — the stream's number in the table (upstream: two `IOSTREAM *`), so one
  stream is one atom (`lookupBlob`) and `_blob_term!` makes the term of any term type. `open/3,4` unifies with the first alias, else
  the blob (`PL_unify_stream_or_alias`); `close/1,2` and every stream argument read it back (`get_stream_handle`, `_stream_ref_of`).
  Closing frees the entry, the aliases and the file name (`freeStream`, run by the closers as upstream runs it as the close hook);
  the blob of a closed stream stays a blob (no atom GC) and names no stream: `existence_error(stream, S)` / "already closed".
- **Files** are opened by Julia (`Sopen_file`, one `ccall(:umask)` for `create(Modes)`); a failure's error comes from its errno
  (`ERR_FILE_OPERATION`, Linux values). BOM check and write (`ScheckBOM`, `SwriteBOM`) are ported.
- **Refused BY NAME** (`NotPortedError`) before a file is opened: `pipe(Cmd)`, `lock(read|shared|write|exclusive)`, `locale(_)`,
  `unicode_atoms(_)`, the encodings `text`/`utf16*`/`wchar_t`, `newline(X)` other than posix/dos/detect-on-input, a stream pair.
  **`newline(foo)` / `newline(detect)` on output** are upstream's `domain_error(newline, Mode)` since BP2 (cd67bb35e, the
  backport list): `atom_to_newline_mode` and `newline_domain_error` are ported, rows e36-e39 of the program table.
- **Mutants S1-8 and S1-15 are equivalent, with their conditions** (D-0223 items 2-3, D-0226): S1-8 (`aliasStream` keeps the alias of
  its previous holder) is equivalent ONLY WHILE set_stream/2 has no alias branch — `openStream` refuses a taken alias first
  (pl-file.c:4358 at cbf4e189) and is `aliasStream`'s only caller here; re-open it when set_stream/2's alias branch (pl-file.c:2230,
  which does not refuse) is ported: that step adds the row `open(F1,write,S1,[alias(a)]), open(F2,write,S2),
  set_stream(S2,alias(a))`, then `stream_property(S1, alias(_))` against swipl (the alias moves). S1-15 (`pl_close` raises over a
  pending exception) is equivalent: PL_error returns without raising while an exception is pending (pl-error.c:119 at cbf4e189,
  "do not overrule older exception"; src/pl-error.jl:70). The create(Modes) row compares kernel and swipl at umask 0, 022 and 077.
- Tests: test/files/test_open_close_swipl.jl (97 program rows against swipl 10.1.19 incl. the files left and the streams still open,
  14 reading rows, white-box rows); mutants: tools/mutants/S1.py.

## MOD2 — the context module (R2, evidence/r2/design/modules.md §7, M4)

What MOD2 ports (pl-wam.c, pl-vmi.c, pl-modul.c, pl-fli.c, pl-proc.c, pl-comp.c at the pin):

- **`localFrame.context`** (an INDEX into the module table, as `definition.module_`; valid only under `FR_CONTEXT`, which
  `FR_CLEAR_ALWAYS` clears on every new frame and `tcallSetNextFrameFlags` keeps), **`contextModule(gd, ld, fr)`** and
  **`setContextModule!(fr, m)`** line for line (pl-wam.c:1746-1770): the first frame up the chain that has `FR_CONTEXT`
  answers its `context`, the first whose predicate is not transparent its predicate's module, else `user`.
- **Where a context is set:** `I_DEPART`'s last-call reuse and `I_LCALL` into a transparent predicate (the context read
  BEFORE the frame's predicate is replaced, design H4: pl-vmi.c:2090, :2566), `mcall_cont` (a metacalled transparent
  predicate gets the module the goal was stripped to, pl-vmi.c:5725), `PL_open_query` (`ctx`, else the saved environment's
  context — reached by callPortray's `user:portray/1`, row c36 — else `user`, pl-wam.c:3092-3099) and the goal clause of a control construct under call/1 (pl-comp.c:2266).
- **Where it is read:** `stripModule_cells` (an unqualified term: the environment frame's context, pl-modul.c:834),
  `PL_strip_module`, `PL_strip_module_ex` (pl-fli.c), `get_procedure`'s `GP_FIND` default (clause/2, pl-proc.c:727),
  `'$suspend'/3` (pl-attvar.c:1139), the cleanup handler (`call_term(contextModule(fr), …)`, pl-wam.c:928), and the two
  new predicates `context_module/1` (pl-ext.c's FRG table, `META`) and `strip_module/3` (pl-modul.c, transparent).
- **`P_TRANSPARENT` now means what it means upstream** (design H6). The built-ins upstream makes transparent through
  `PL_meta_predicate` (pl-ext.c:390-421) are, for the ported ones: retractall/1 gains the flag (its PRED_DEF has none). The
  boot stand-ins get the transparency of their upstream meta-predicate declarations — since MOD4 the declarations
  themselves (`_boot_meta!`, see MOD4); MOD2's interim in-clause qualification (`_boot_mqual`, `_boot_transparent!`,
  `_interim_mqual_cleanup`, audit D-0209/D-0212) is gone, and the cleanup handler's line is upstream's
  `rval = call_term(contextModule(fr), clean)` (pl-wam.c:928). `call_term` and `stripModule` are upstream's verbatim (an
  unqualified goal: the environment frame's context; `mdef` reaches only `call1`). The wrap was not dead code under
  MOD2 (D-0233/D-0234/D-0237): where the query's goal IS the cleanup frame (test/core_lang/test_cleanup_swipl.jl:295) the
  handler's environment is the query's system frame; since MOD4 `S_MQUAL` qualifies the cleanup argument at the frame's
  entry, so that row, c08, c35 and c37-c42 of test/core_lang/test_context_module_swipl.jl stay green by design.
- **Unchanged for a program in `user`** (every test before MOD2): each context resolves to `user` as the hard-wired
  default did.
- **Not here:** `I_CONTEXT`, `I_CALLM`, `I_DEPARTM`, `M:Goal` in a body (MOD3a); `Goal@Module` (MOD3b); `P_META`,
  `meta_predicate/1`, `S_MQUAL`/`S_LMQUAL`, `m_qualify_argument` (MOD4, below).

Tests: test/core_lang/test_context_module_swipl.jl (rows c01-c42: a program of module `m2` asserted by directives, run
through call/1 vs swipl 10.1.19 pins; the query API's context; `PL_open_query`'s branches white-box). Mutants:
tools/mutants/MOD2u.py.

## MOD3a — `M:Goal` in a clause body (R2, evidence/r2/design/modules.md §7, M5 and M6's colon half)

What MOD3a ports (pl-comp.c, pl-vmi.c at the pin):

- **Three instructions appended to the table** (src/pl-vmi.jl, after SSU1's): `I_CONTEXT m` (pl-vmi.c:1835: after
  `I_ENTER`, a non-transparent predicate's frame takes the context `m`), `I_CALLM m proc` (:5410: the new frame goes to
  `mcall_cont` with `m`) and `I_DEPARTM m proc` (:2126: with no choice point above the frame and `last_call` on, the
  frame takes the context `m` and departs; else `I_CALLM`). A `CA1_MODULE` operand is the module's INDEX in the table (as
  `definition.module_`); the procedure operand keeps upstream's kind `CA1_PROC` and indexes the clause's procedure
  table, as `CA1_LPROC`'s does.
- **`mcall_cont` resolves an undefined definition first** (pl-vmi.c:5703-5723, `trapUndefined`), so a predicate
  `qm:p` that `qm` inherits from `user` is tested for `P_TRANSPARENT` as the resolved one (row b08); through
  `getProcDefinedDefinition`, as `I_LCALL` resolves — the kernel's `trapUndefined` runs no Prolog, so upstream's frame
  set-up around it is not made.
- **The compiler's colon context** (pl-comp.c): `target_module` (`TM_NONE`/`TM_MODULE`/`TM_VAR`; a module index),
  `compileInfo.colon_context`, `getTargetModule!` (:1748-1784: a variable met before — or any under a goal clause, linked
  into its cell — `TM_VAR`; a variable met first `instantiation_error`; a text atom its module, created; any other term
  `type_error(module, T)` — an unbound one is reported as `instantiation_error` by PL_error, as swipl's), `pushTargetModule!`,
  `compileBody!`'s `CB_COLON` frame (`cb_kind` gains a member; `cb_frame.tmsave`, the last field) with the unwind that
  restores the saved contexts on an error, and `compileSubClause!`'s three uses (:3443-3465, :3574-3632): a variable
  goal or any goal under `TM_VAR` is meta-called as `Module:Goal` (`B_FUNCTOR :/2`, the module, the goal, `B_POP`,
  `I_CALL1`); `call/N` compiles to `I_CALL1`/`I_CALLN` only with no context; a goal is looked up in the colon module, and
  is `I_CALL`/`I_DEPART` (with LCO) when that is the clause's module, else `I_CALLM`/`I_DEPARTM` (`mcall`, no LCO).
  Goals compiled inline (`=/2`, the type tests, `!`, `true`) ignore the context, as upstream's.
- **`P_MFCONTEXT` and `I_CONTEXT`** (pl-comp.c:2133-2142): a rule whose body module is not its predicate's (`assertz((qm:p :-
  B))` from `user`, `qm:p :- B` consulted in `user`), or of a multifile predicate, sets `P_MFCONTEXT` on the definition;
  every rule of such a predicate then starts its body with `I_CONTEXT <body module>` and carries `CL_BODY_CONTEXT`. The
  refusal of a multifile predicate's rule (since V2, "modules") is lifted.
- **The decompiler** (pl-comp.c:6315-6324, 6842-6851): a body starting with `I_CONTEXT m` is `m:Body` (`_decompile_context!`),
  `I_CALLM`/`I_DEPARTM` decompile to `M:Goal`; the meta-calls decompile to `call(M:G)` as before.
- **boot/attvar.pl's `uhook/3`** is compiled as written, `Module:attr_unify_hook(AttVal, Value)` (a variable module), no
  longer through `call/1` (the DIVERGES is gone).
- **Not here:** `Goal@Module` (`I_CALLATM`, `I_DEPARTATM`, `I_CALLATMV`, `I_DEPARTATMV`, `CB_ATSIGN`, `at_context`: MOD3b);
  `clauseBodyContext` and `'$get_clause_attribute'(module)` (pl-proc.c:3959; the "rest" sibling); the temporary-module
  refusal of getTargetModule is ported but unreached until MOD5b makes temporary modules; the breakpoint/tracer readers of
  `I_CALLM` (pl-wam.c put_vm_call, pl-trace.c is_meta_call: no debugger).

Tests: test/core_lang/test_colon_body_swipl.jl (rows b01-b46: test_qcall.pl's colon cases, test_module.pl's cross/qcontrol,
`qm:Head :- Body`, getTargetModule's errors, goal clauses, clause/2, and b45/b46 (D-0229): I_DEPARTM's frame reuse read through
`statistics(localused, _)` = `8 * lTop` at depth 1000 and 2000 — the same with LCO, growing when a choice point sends
I_DEPARTM to I_CALLM's path — a consulted program vs swipl 10.1.19 pins);
test/compile/test_body_code_swipl.jl's MOD3a testset (each instruction and operand vs swipl's `clause_vm/2`) and the
multifile pin (flipped from the refusal). Mutants: tools/mutants/MOD3a.py.

## MOD5a — `export/1`, `import/1`, `'$import'/2`, `'$undefined_export'/2`, `'$def_modules'/2` (R2, evidence/r2/design/modules.md §7)

What MOD5a ports (swipl-devel cbf4e1896275):

- **`get_functor`** (pl-proc.c:614-672, src/pl-proc.jl, beside `get_functor_procedure`, which stays as its `GF_PROCEDURE` core): strips
  a module qualifier unless `GP_NOT_QUALIFIED` (0x2000, pl-incl.h:1020), reads `Name/Arity` (`GF_NAMEARITY`, 0x4) or a head
  (`GF_PROCEDURE`, 0x2; pl-incl.h:1024-1025).
- **Export** (src/pl-modul.jl; pl-modul.c): `isPublicModule` (:844), `exportProcedure` (:1504), `export_pi1` and `export_pi`
  (:1514-1554: a comma list, with the acyclic check at depth 100; `Name//Arity` as `Arity+2`), `fixExportModule`
  and `fixExport` (:1635-1660: a module's exports are re-linked after a later definition), `pl_export1_va`
  (`export/1`, transparent, varargs) and `pl_undefined_export2_va` (`'$undefined_export'/2`, which `autoImport`s a predicate that an
  export names but the module has not yet defined). `exportProcedureSource` (pl-srcfile.c:1427, src/pl-srcfile.jl) is
  `exportProcedure`: the load-time `:- ma:export(pdir/0).` reaches it through `export_pi1`'s ReadingSource branch.
- **Import** (:1663-1802): `atomToImportStrength` (`strong` | `weak`), `import_` (the whole of pl-modul.c's `import`: the checks for
  a defined predicate of the same name, a built-in, an import from another module, a self import, a weak import over a strong
  one), `pl_import1_va` (`import/1`) and `pl_import2_va` (`'$import'/2`, the strength as the second argument).
- **`'$def_modules'/2`** (:1157-1277): `find_modules_with_defs` walks the module and its `supers` (depth counter, at most 10 target
  predicates, `resource_error(target_predicates)` beyond) and `pl_def_modules2_va` builds the answer list of `Module-[PI|...]`
  pairs.
- **Definitions share a count** (pl-proc.c:569-579, 2897-2907, 122): `definition.shared::Int` (pl-incl.h:1769) is the LAST field of
  `definition`; `shareDefinition` and `unshareDefinition` change it, `autoImport` shares the definition it links and unshares the
  one it replaces, `lookupProcedure` starts it at 1. **STRUCT CHANGE: the warm daemon restarts by itself and the first compile
  is cold (~30 min).** The three positional constructors gained the trailing count: `lookupProcedure` (1), the `$c_call_prolog`
  definition in src/pl-global.jl (1) and the idle index definition (0).
- **`PROC_IMPORTED = 0x0004`** (pl-incl.h:1807, src/pl-incl.jl, after `PROC_MULTISOURCE`): `import_` sets it, with the strength
  flags, on the destination's procedure once that procedure shares the source definition.
- **`ERR_IMPORT_PROC`** (pl-error.c:447-470): a `PL_error_code` member (appended; the manifest keys `_enum_hash` by enum type, so
  no new entry) and a `PL_error` method; the context message term is built by `_PL_error_close!`'s new 10-argument method (the
  9-argument one forwards to it).

Divergences, each also in the code comment:

- The public table is walked in INSERTION order (D-0149 gives the module table that order; swipl walks a hash table).
- GC stands in for `lingerDefinition`: a replaced definition is dropped from the table and the collector frees it.
- `error("OOPS loop in default modules???")` stands in for upstream's `sysError`, a kernel error and no Prolog exception.
- **F5**: `abolishProcedure` is owed to a later step (pl-proc.jl names it at several sites). The weak-import refusal in
  `overruleImportedProcedure` (src/pl-proc.jl:1028, a `NotPortedError`) is kept, and `'$import'(PI, weak)` is now the producer
  of a `PROC_WEAK` procedure, so the refusal is reachable: swipl answers `mwf:wq(9).` over a weak import, the kernel refuses.
- The two warnings (`import_private`, `ignored_weak_import`) are written to `ld.messages` (swipl: stderr). The rows compare the
  formal of an error, never the warning or the message in its context.

Tests: test/core_lang/test_export_import_swipl.jl (77 cases against swipl 10.1.19, generated by evidence/MOD5a/gen_rows.py with
one extractor `_mx_enc`; the testsets of the `definition.shared` counts, of non-vacuity and of F5). The rows listed UNVERIFIED in
the file's header (e09, e21-e24, d05, d11-d13, i09, i12, i13, i15) had no kernel run when written; the shared counts are derived
by hand from pl-proc.c. Mutants: tools/mutants/MOD5a2.py (46 entries, 4 declared equivalent; TARGETS name every file that reaches
`autoImport` and the share count, D-0238).

## MOD3b — `Goal@Module` in a clause body (R2, evidence/r2/design/modules.md §7, M6's at half)

What MOD3b ports (pl-comp.c, pl-vmi.c at the pin; edit-only so far, nothing compiled or run):

- **Four instructions appended after MOD3a's** (src/pl-vmi.jl, opcodes 153-156): `I_DEPARTATM`, `I_CALLATM`, `I_DEPARTATMV`,
  `I_CALLATMV`. Operands: the procedure-module (the module INDEX, or 0 for upstream's NULL, which the decompiler renders
  `M:0` on both sides in the tests), the context (a module index for `ATM`, a frame-variable offset for `ATMV`), the
  procedure. `I_CALLATM` skips the procedure-module and runs `I_CALLM`; `I_DEPARTATM` skips it and runs `I_DEPARTM`
  (frame reuse and context set-up are `I_DEPARTM`'s); the `V` forms dereference the variable's cell, take a text atom's
  module (`lookupModule`) or raise `type_error(module, V)` (an unbound one is `instantiation_error` through PL_error's
  ERR_TYPE rule), and continue as `I_CALLM` (`mcall_cont`) or `I_DEPART` after `setContextModule!`.
- **`Goal@Module` has the module as child 3 and the goal as child 2**, the reverse of `:`. `compileBody!` gets a
  `CB_ATSIGN` frame (`cb_kind` gains a member; it saves `tmsave` as `CB_COLON` does) and `getTargetModule!` an `at`
  argument that writes `compileInfo.at_context` instead of `colon_context` (a STRUCT CHANGE: `at_context`, the last field
  of `compileInfo`; the warm daemon restarts by itself). The `@assert false` after the `@` branch replaces upstream's
  `assert(0)`.
- **`compileSubClause!`** (O_CALL_AT_MODULE): a goal under an at context is `callatm`/`callatmv` of `I_CALL`/`I_DEPART`
  (no `I_CALL1`/`I_CALLN` for `call/N`); the call is looked up in the colon module, and the procedure-module operand is 0
  when that is the clause's own module; a variable goal is meta-called as `@(Goal, Module)` with the colon wrapper inside.
- **`checkCallAtContextInstantiation`** (pl-vmi.c:5540-5542 at the pin) and the metacall `@` branch of
  `i_metacall_common`: a goal `G@M` given to `call/1` is checked for an unbound goal or module before the goal clause is
  compiled, and the errors are PL_error's `instantiation_error` / `type_error(module, M)`; the check is needed, since
  without it the meta-call of `@(G, M)` compiles to `call(@(G, M))` again.
- **The decompiler** (pl-comp.c:6801-6840): the four instructions decompile to `Goal@Module`, with `PM:Goal` as the goal
  when the procedure-module is not 0; a variable context is the clause variable.
- **Unverified on the kernel:** row a39 (a cyclic goal under `call(G@user)`: swipl says `no`; the kernel may raise
  `representation_error(cyclic_term)` from the goal-clause compile: trace it, do not re-pin), and every other row until
  the first run.
- **H11 (for the gate):** `lookupModule` in `I_CALLATMV`/`I_DEPARTATMV` can create a module and so may allocate; those two
  labels are not in the allocation path list of test/static_analysis_body.jl (`I_DEPARTATM`/`I_CALLATM` are): the AllocCheck
  run decides whether they need the same exemption.

Tests: test/core_lang/test_at_body_swipl.jl (rows a01-a77, pins from swipl 10.1.19: at/atv shapes, restore and nesting,
run-time errors, `call/1` of `G@M`, clause/2, assert-time errors, goal clauses, frame reuse a70-a73, retried frame a74-a75,
nested restore a76-a77; generator evidence/MOD3b/gen_rows.py); test/compile/test_body_code_swipl.jl's `_BC_MOD3B` rows
(instruction and operand vs `clause_vm/2`). Mutants: tools/mutants/MOD3b.py.

## MOD5b — `'$declare_module'/6`, `'$destroy_module'/1`, the temporary module class (R2, evidence/r2/design/modules.md §7)

What MOD5b ports (swipl-devel cbf4e1896275; src/pl-modul.jl unless named):

- **`declareModule`** (pl-modul.c:1287-1366) and its predicate **`'$declare_module'/6`** (`pl_declare_module6_va`, :1376-1400:
  Module, Class, Super and File are atoms, Line an integer, Redefine a stdbool). The order is upstream's: the class is set FIRST (so
  a refused re-declaration has changed it: row a06), then the `permission_error(redefine, module, M)` for a module loaded from
  another file unless Redefine, then the file (`addModuleSourceFile`), the line, the source module, the abolish loop over the
  procedures, the public table cleared and the super module replaced. The file is the source file's INDEX (0: none); the module
  holds the reference `lookupSourceFile` took until it is destroyed (on the equal-file and refusal paths the kernel does not release it).
- **The temporary class and the destroy**: `acquireModule` (:195), `acquireModulePtr` (:208), `releaseModule_unlocked` (:217),
  `releaseModule` (:233), `unallocModule` (:351), `markSourceFilesProcedure` (:389), `unlinkSourceFilesModule` (:402),
  `destroyModule` (:429) and `pl_destroy_module1_va` (`'$destroy_module'/1`, :1826-1848: a temporary module is destroyed, any other
  class is `permission_error(destroy, module, M)`, a name of no module succeeds). `unlinkSourceFileModule` (pl-srcfile.c:544,
  src/pl-srcfile.jl). Only the class `temporary` counts references. The destroy takes the NAME out of `gd.modules.names` and sets
  `M_DESTROYED`; the last release resets the source and typein modules that were the destroyed one to `user`.
- **`_text_summary`** (pl-util.c:67-116, `text_summary`/`atom_summary`) for the "Already loaded from …" message.
- **`abolishProcedure`'s imported-link branch** (pl-proc.c:1517-1530, `abolishProcedure!` since PR1b; MOD5b ported it first as `_abolishProcedure_pristine`): an auto-imported link of a
  re-declared module is replaced by a fresh definition of the module (`shared` 0, as upstream's `memset`), the old one unshared. A
  link to a DYNAMIC predicate survives, because the loop skips a definition with `P_DYNAMIC|P_MULTIFILE|P_FOREIGN` and tests the
  imported definition (rows b04/b05 against b06, which links a static predicate).

Q7 (modules.md §8, FLAGGED for the audit): re-declaring a module whose own static predicate has clauses (or flags) needs the rest of
`abolishProcedure` (pl-proc.c:1531-1550: `resetProcedure`, `removeClausesPredicate`, ...), which stays with F5. The kernel refuses by
name with `NotPortedError{T}(name, "redeclaring a module that has predicates (abolishProcedure)", "R2")`; a predicate with nothing
to abolish is left alone. The narrowing to "pristine" is the port's own. The refusal comes AFTER class, file and source module are set,
as in upstream's order. swipl's answers are pinned (`_MB_Q7_SWIPL`: the call succeeds and the old clauses are gone; the
`declare_module(M, abolish(PIs))` warning goes to stderr); the `abolish(PIs)` warning branch of `declareModule` is written for the day
F5 lands.

Representation notes (each in a comment too):

- **GC frees a destroyed module**: `unallocModule` resets the source and typein modules and leaves the record in the module table's
  vector (indices stay valid); the old record keeps `M_DESTROYED`, `references == 0`, `file == 0`, and its definitions name the old
  index. A later lookup of the name makes a NEW module (a higher index). Rows e02 and the "H3" testset pin both records.
- The procedures are walked in the order of the module's table (Julia's `Dict`), where upstream's follows its hash table (D-0149 item 1).
- `class` and `super` are atoms; the source file has no `reload` (reconsult stays with the loader); the invariant print of
  `destroyModule` and `GD->modules.generation` have no counterpart.
- **`unlinkSourceFileModule` and `$init_goal/3`**: the second half of upstream's test (the `$init_goal/3` clauses of a file) belongs to
  the loader (L6); the filter here is the first half, `module has a procedure of this functor`.
- **The compiler's refusal of a temporary module** (src/pl-comp.jl, `getTargetModule!`) needs NO change: it was reachable through
  `set_module(M:class(temporary))`; MOD5b adds the producer `'$declare_module'(M, temporary, ...)` and the way out. After a destroy the
  name has left the table, so a LATER lookup makes a fresh user-class module (row f04) while clauses compiled earlier keep the old
  index. Rows f01-f05 pin both sides (a temporary module in a clause body is `permission_error(reference, module, M)`; `call(M:G)` is fine).

Tests: test/core_lang/test_declare_destroy_swipl.jl (50 cases a01-f05 against swipl 10.1.19 through a consulted PROGRAM, generated by
evidence/MOD5b/gen_rows.py with one extractor `_mb_enc`; the pins `_MB_PINNED`/`_MB_Q7_SWIPL`; testsets of non-vacuity, of the destroyed
module's record, of Q7 and the live swipl compare). **UNVERIFIED on the kernel when written (no Julia run)**: b04, c01-c02, d03, b02,
b05, b06, e01, e02, f01-f05 and the white-box lines on b06's definitions; the gate decides. Mutants: tools/mutants/MOD5b2.py (36
entries, 3 declared equivalent; TARGETS the rows file, the only caller of the mutated code, D-0238).

## MOD6 — `import_module/2`, `'$current_module'/2`, the `module_enum` pool (R2, evidence/r2/design/modules.md §7)

What MOD6 ports (swipl-devel cbf4e1896275; src/pl-modul.jl unless named):

- **`import_module/2`** (`pl_import_module2_va`, pl-modul.c:876-918): the super modules of a module in order, a module never seen is
  made by the call. NF1's protocol: the redo context is the position, `PL_retry(i + 1)` (as `$time_source_file`, src/pl-srcfile.jl), and
  the choice point is left only while a super follows AND the second argument is unbound. A BOUND second argument tests the FIRST
  super only (rows i11, i12: `import_module(M, S2)` with S2 the second super fails). The supers are walked by position, as
  upstream's integers, so a change of the list under the enumeration is seen (row i19).
- **`'$current_module'/2`** (`pl_current_module2_va`, pl-modul.c:983-1075): four modes: module → file (`[]` for a module of no file),
  file → module or the list of the file's modules (`get_existing_source_file`, :952), and the enumeration of the pairs. Every
  answer of the enumeration is `PL_retry_address(k)` (as current_op_ndet, src/pl-op.jl), so a choice point stays after the last
  answer too (row c15); `FRG_CUTTED` frees the state. A failed unify of the pair ends the enumeration (the `break` upstream marks
  "must be an error"). The `system`-class modules other than `system` are listed in system mode only (the branch awaits a
  settable access level).
- **The state**: `module_enum` (pl-incl.h:2209-2213, `MENUM_TEMP` :2207) is a record of the pool `ld.module_enums`
  (`foreign_state_pool`, as NF1's others), its index the `REDO_PTR` context; `newModuleEnum` (:242), `advanceModuleEnum` (:260)
  and `freeModuleEnum` (:289) follow upstream. `live_states` adds the pool: a cut, a closed query or an exhausted enumeration
  returns it to 0 (white-box rows).

**STRUCT CHANGE**: `module_enums` is appended LAST to `PL_local_data` (and to its constructor call), so the warm daemon restarts.
A rebase onto landed MOD3b or MOD5 work needs a hand-merge at the end of that field list. Gate: test_zero_exports and
test_ball_cells on all three term types (allocation pins).

DIVERGES (logged in the code comments): the walk is in CREATION order where swipl's is its hash table's, so every enumeration row
is compared sorted (H9, D-0149); `tenum` is a vector index (`module_enum.next`), `current` the index of the temporary module held;
the state is a pool record, so the allocation-failure return (`PL_no_memory`) has nothing to guard; a destroyed module's record
stays in the module vector and the walk skips a record whose name maps to another index (upstream's deleted table entry).

Upstream facts the rows pin: `'$current_module'/2` enumerates with `newModuleEnum(0)`, so a temporary module is never listed at this
pin (`MENUM_TEMP` is written and exercised white-box only); a choice point remains after the last answer (c15); a bound second
argument of `import_module/2` tests the first super (i11, i12). Rows d02, d06 and d07 (the file → module mode on a file whose module
was destroyed) were dropped because swipl itself cannot answer them.

Tests: test/core_lang/test_module_enum_swipl.jl (47 cases s01, i01-i21, c01-c21, d01, d03-d05 against swipl 10.1.19 through a
consulted PROGRAM; generated by evidence/MOD6/gen_rows.py; testsets of non-vacuity, of `FRG_CUTTED` and the pool, of the destroyed
module's record and of the live swipl compare). **UNVERIFIED on the kernel when written (no Julia run)**: `mme_det`
(`call_cleanup/2` detecting determinism), s01's file with two modules (`addModuleSourceFile`), c07 (the order of a file's modules),
c14 and c15, and the white-box testsets; the gate decides. Mutants: tools/mutants/MOD6d.py (34 entries, 4 declared equivalent, 1 expected hang, the
first battery's five survivors closed and named in its header; TARGETS the rows file, test_module_swipl.jl for `import_module/2`, and every reader of
`live_states`, D-0238).

## D1 — clause references as blobs: `assert/2`, `erase/1`, the `Ref` of `'$record_clause'/4` (R2, D-0227 item 6, flags_rest.md §4 D11)

What D1 adds (pl-dbref.c; pl-comp.c `assertz2`, `asserta2`, `mustBeVar`, `record_clause`'s `ref`; pl-rec.c `erase`'s clause branch):

- **A clause reference is an atom of the non-text blob type `clause`** (`clause_blob`: `PL_BLOB_UNIQUE`, src/pl-dbref.jl): `lookup_clref`
  (one atom per clause), `clause_clref` (the clause a blob names, `nothing` for any other term), `PL_unify_clref`, `PL_put_clref`,
  `PL_is_dbref`, `PL_get_dbref` (`type_error(db_reference, T)` for a non-reference, **false without an error for an erased clause**) and
  `PL_get_clref` (`1` live, `-1` erased, `0` after the error). `initDBRef!` registers the type where the database is made
  (pl-setup.c:146), so its rank in the standard order is upstream's: stream < clause < record < mutex (measured on swipl 10.1.19);
  registered lazily it would rank by first use.
- **Payload (DIVERGES, representation):** upstream's blob holds the `Clause` pointer; the kernel's holds the clause's NUMBER in
  `gd.clause_refs` (`gd.clause_serials` is the inverse), 8 bytes, given at the clause's first reference. The table keeps the clause for as
  long as its atom lives (for ever: no atom GC, as the stream blobs). `DBREF_CLAUSE` (pl-incl.h) is set by `acquire_clause_blob` for a NEW
  atom and cleared by `release_clause_blob` (no caller without atom GC; white-box tested). `DBREF_ERASED_CLAUSE`, `db_erased_refs` and
  `unallocClause` are NOT PORTED (Julia's GC frees a clause nothing names).
- **Written form and order:** `<clause>(0x…)` and the standard order are BLOB's (the type has no `compare` hook, so the backport
  2db0c03ac of the audit D-0208 item 2 does not touch it); two clause references compare by creation of the BLOB, swipl's by address
  (BLOB's known difference, D-0200).
- **`assertz/2`, `assert/2`, `asserta/2`** (`mustBeVar`: `uninstantiation_error(Ref)`, context `'2-nd argument'`), the **Ref of
  `'$record_clause'/4`** (a bound Ref that does not unify fails AFTER the clause was added, as upstream), and **`erase/1`** for a clause:
  `permission_error(clause, erase, Ref)` with `erase/1` (not `system:erase/1`) as the context for a static predicate's clause. The record
  branch of `erase/1` and `PL_get_dbref` is D2's (the recorded database); `compiler_warnings(Clause, Warnings)` now carries the reference.
- **`clause/3`, `'$clause'/4`, `'$rule'/3`** (pl-comp.c `clause()`: `PRED_SHARE` clause/2, clause/3, `$clause/4`, `$rule/2`, `$rule/3`; the
  same `clause_ndet`, whose `ref` and `bindings` arguments are read only when `CTX_ARITY` has them): with `Ref` unbound the enumeration
  unifies `Ref` with each clause's blob (`PL_unify_clref`) and `Bindings` with `[0=V0, 1=V1, …]` (`decompile_bindings!`, the top of
  upstream's `decompile_head`; `prolog_vars` counts the argument slots too, swipl's `'$clause'(d(1),…,[0=_])`); with `Ref` bound the first
  call answers BY REFERENCE and leaves no choice point: `PL_get_clref` (a non-reference: `type_error(db_reference, X)`, context
  `system:clause/3`; an ERASED clause fails at arity 3 and is still decompiled for `'$clause'/4`), `protected_predicate`, `decompile!`,
  `unify_definition`'s **bound-head branch** (pl-comp.c: the head may be `Module:Head`, the module a super module of the clause's
  definition's, an unbound qualifier is bound to that module; the `ATOM_garbage_collected` arm has no counterpart, a definition's
  module is never NULL) and `unify_head`, then the body. The `CLAUSE_TYPE_MASK` comparison is ported but cannot fail here (the term is
  built from the clause's own flags; mutant D1-96 declared equivalent with its reason, row c37). **DIVERGES (representation):** the
  by-reference branch builds the clause term from the two sides (`_rule_term`) because `decompile!` returns two sides.
  `'$clause_term_position'/3` is LB5's (listing), `nth_clause/3` and `'$get_clause_attribute'/3` are LB2's.
- **`instance/2`** (pl-rec.c `instance`, `pl_instance2_va`; ONE predicate with a clause branch and a record branch): `Ref` is read by `PL_get_dbref`
  (`instance(foo, _)`: `type_error(db_reference, foo)` with context `system:instance/2`; an unbound `Ref`: `instantiation_error`; an
  ERASED clause: fails). The clause branch: a fact (`UNIT_CLAUSE`) is answered as `Head :- true` (so `instance(Ref, d(1))` for a fact FAILS,
  the term is `d(1):-true`); a `?=>` clause (`SSU_CHOICE_CLAUSE`) goes through `fixup_ssu`; anything else is the rule term (`:-`, `=>`).
  `GOAL_CLAUSE` and a clause not visible in the frame's generation fail. The record branch (`copyRecordToGlobal` of a record) is refused by name:
  a `NotPortedError` naming D2, unreachable until D2 adds the record branch to `PL_get_dbref`.
- **`fixup_ssu`** (pl-rec.c), AS IS, with the term-reference arithmetic (`--g`, `g > guard`) of upstream: `p ?=> g1, ..., !, body` becomes
  `p, g1, ... => body`. swipl 10.1.19 answers, pinned by rows n04 and n06: a LONE guard goal before the cut is dropped (`p ?=> X>0, !, true`
  becomes `p => true`), and with three or more goals before the cut the goals after the first are repeated (`((p,G2,G3),G1,G2,G3)`); a term
  without a cut is unified as it is (row n07). The one divergence is the construction (`PL_cons_functor` into a new reference and `PL_unify`
  for `PL_unify_term`, the cut compared by `sym_key`).
- **Not here:** the record branch of `instance/2` (D2), and the other `PL_get_clref` / `PL_unify_clref` callers of pl-proc.c, pl-trace.c, pl-cont.c (their steps);
  the QLF hooks `save_clause_ref`/`load_clause_ref` (LB3).

Tests: test/db/test_clause_ref_swipl.jl (the program rows against swipl 10.1.19 incl. the assert2 unit of tests/db/test_dbref.pl, rows
c01-c38 for clause/3, `'$clause'/4`, `'$rule'/3`, rows n01-n20 for instance/2 and fixup_ssu, and the white-box testsets); test/core_lang/test_blob.jl pins its three ranks (the database now registers `clause`); mutants: tools/mutants/D1f.py.

## MOD4 — meta-predicate declarations and argument qualification (R2, evidence/r2/design/modules.md §7)

What MOD4 ports (pl-proc.c, pl-supervisor.c, pl-vmi.c, pl-wam.c at the pin):

- **`P_META` and the argument masks** (pl-incl.h): `P_META = FLAG64(21)`, `MA_META`/`MA_VAR`/`MA_ANY`/`MA_NONVAR`/`MA_HAT`/
  `MA_DCG` and `MA_NEEDS_TRANSPARENT` (an argument `0..9`, `:`, `^` or `//`). The masks are `arg_info.meta` in
  `def.impl_clauses.args` (upstream's `def->impl.any.args`).
- **The declarations** (pl-proc.c:1992-2122, 2173-2231): `isTransparentMetamask`, `setMetapredicateMask`,
  `meta_declaration`, `meta_predicate` and the predicates `meta_predicate/1` and `mode/1` (PRED_DEF order, before
  `retract/1`); `PL_meta_predicate` (the C spec string); `get_procedure` gains upstream's `h` (the stripped head);
  `PL_get_uint`/`PL_cvt_i_uint` (pl-fli.c). **REFUSED BY NAME:** a declaration while a file loads (`ReadingSource`) needs
  the loader's `setMetapredicateSource` (pl-srcfile.c) — `NotPortedError` naming LB2 (A-0149 decision 2, D-0246);
  LB2's checklist replaces it with upstream's branch.
- **`S_MQUAL n` / `S_LMQUAL n`** (pl-vmi.c:3698-3734, opcodes appended after MOD3a's): `chainPredicateSupervisor`
  (pl-supervisor.c:379-418) prepends one per argument whose mask needs transparency to a `P_META`+`P_TRANSPARENT`
  predicate's supervisor, the last as `S_LMQUAL`, which also sets the frame's context to the predicate's module.
  `m_qualify_argument` (pl-wam.c:1785-1847) makes an argument that is not `_:_` `Context:Arg`. A foreign predicate's
  supervisor is not chained (`createForeignSupervisor`, as upstream's): its masks serve predicate_property/2.
- **The boot declarations** (`_boot_meta!`, src/pl-ext.jl): the stand-ins' masks as init.pl:360-386, bags.pl:57-64,
  attvar.pl:109-110/250-251 and when.pl:40-41 declare them; findall/4, call_residue_vars/2, when/2 and freeze/2 take
  their goal as upstream's clauses do (qualified on entry). `setBuiltinPredicateProperties!` makes pl-ext.c:391-421's
  `PL_meta_predicate` calls for the predicates the kernel defines.
- **Not here:** `setMetapredicateSource` and the `:- meta_predicate` directive in a consulted file (LB2); the masks' reader `'$get_predicate_attribute'(P, meta_predicate, Spec)`
  (pl-proc.c; not in the kernel's PRED_DEF table, checked 2026-10-29); goal expansion of meta-arguments (no expansion).

Tests and mutants: see evidence/MOD4/handoff.md (rows vs swipl 10.1.19; tools/mutants/MOD4.py).

## LB2 — the source-file predicates, system mode, `source_location/2` (R2 loader_boot, audit D-0244)

What LB2 adds so far (pl-srcfile.c, pl-file.c, pl-incl.h, pl-proc.c; written edit-only, nothing compiled when this was written):

- **The eight pl-srcfile.c predicates**, registered in upstream's order (`PL_predicates_from_srcfile`, between proc and write):
  `'$source_file'/2`, `'$source_file_predicates'/2`, `'$time_source_file'/3` (non-deterministic: the index is the redo context),
  `'$source_file_property'/3`, `'$set_source_file'/3`, `'$start_consult'/2`, `'$end_consult'/1`, `'$fixup_reconsult'/1`. Helpers:
  `highSourceFileIndex`, `addModuleSourceFile` (appends, once), `unify_src_file_time` (the time of a real file as a float, else the integer 0).
- **DIVERGES, kept:** `'$source_file'/2` is declared transparent in `PRED_IMPL` but the TABLE's flags (0) win, measured: an unqualified head is
  looked up in `system`, an unknown module qualifier means `user` and creates no module (`get_procedure_findhere`, src/pl-proc.jl);
  `sf.procedures` is a vector with the newest LAST, so `'$source_file_predicates'/2` walks it in reverse to answer upstream's newest-first
  list; a partly bound list with a bound element (`unify_definition`'s bound-head branch) refuses by name; a RE-consult (`startConsult` with
  `count > 1`) starts a reload on the S09 stack (`startReconsultFile`), and `reloading` reads `sf.reload`.
  `'$source_file_property'(+Unknown, loaded, -V)` **fails**, as swipl 10.1.20 does since `c6087acb` (10.1.19 read through a NULL pointer; H10, no longer a difference).
- **KNOWN DIFFERENCE, TEMPORARY (owner LB6, audit D-0248): `releaseSourceFile` only counts.** Upstream (pl-srcfile.c:376-395) destroys a
  source file whose last reference goes when it has no procedures, no modules, is not a system file and has no current procedure. So an EMPTY file
  consulted once (`'$start_consult'(F, 0), '$end_consult'(F)`) keeps a record in the kernel: `load_count` 1 and `'$time_source_file'/3` (hence
  `source_file/1`) lists it; swipl 10.1.19 answers load_count 0 and lists nothing. Pinned by the white-box testset "KNOWN DIFFERENCE" in
  test/db/test_source_file_swipl.jl with swipl's answers in comments; `# DIVERGES` at `releaseSourceFile`. **LB6: port `destroySourceFile`
  (`gd.files_array` then needs holes: `Union{Nothing, SourceFile}`), flip these rows.**
- **System mode (H5):** `GD.bootsession` (a boot-session database makes a new source file system / from_state / resource), `LD.prolog_flag_access_level`
  (`ACCESS_LEVEL_USER` / `SYSTEM`, `setAccessLevel!`), `SYSTEM_MODE(ld)`, the `access_level` flag getter, and the sites that read it: `associateSource` and
  `assert_term` (a predicate defined in system mode gets `P_LOCKED | HIDE_CHILDS`), `isStaticSystemProcedure`, `defOperator!`, `put_frame_goal`,
  `lookupBodyProcedure`. Not flipped (not in the kernel): pl-trace.c:500/528/1209, 1381, 2671. There is no `set_prolog_flag(access_level, _)` yet (F1b).
- **`source_location/2`, `'$set_source_location'/2`** (pl-file.c:5805-5822): `ReadingSource` now tests `lineno >= 0` as pl-incl.h:2734, so line 0 counts.
- **`'$start_aux'/2`, `'$end_aux'/2`** (pl-comp.c:5197-5240; `pl_start_aux2_va`, `pl_end_aux2_va`, rows a01-a16): `$start_aux(File, CP)` takes a reference on the file and
  answers the file's `current_procedure` as `M:Name/Arity` if it is defined, else `[]`; `$end_aux(File, CP)` sets `current_procedure` (`[]` clears it; a PI is looked up by
  `get_procedure_find_namearity`, unqualified = context `system` since the predicate is not transparent: swipl fails `$end_aux(F, foo/1)` for user's foo/1) and drops
  both references. A PI naming no procedure fails; `$end_aux` without a prior `$start_aux` makes `releaseSourceFile` raise its internal error (upstream repairs the count; the loader always pairs them).
- **`compile_predicates/1`** (pl-comp.c:5289-5316; `pl_compile_predicates1_va`, rows c01-c28 of test/db/test_nth_clause_swipl.jl): for each `Name/Arity` (or head, or
  `Name//Arity`) of the list, found in its module ONLY (`GP_FINDHERE`) or `existence_error(procedure, M:Item)`, `setDynamicDefinition!(def, false)`; the earlier items stay
  compiled when a later one raises. Behind it the get_procedure family: `get_functor_procedure` (pl-proc.c get_functor: `/`, `//` +2, the arity limit, a head, else
  `type_error(predicate_indicator, _)`) and `get_procedure_namearity(gd, ld, descr, context, how)` (`GP_FIND`/`GP_FINDHERE`, `GP_EXISTENCE_ERROR`), which `$end_aux/2` also uses
  through `get_procedure_find_namearity`; a qualifier naming no module CREATES it (PL_strip_module, as swipl: measured). DIVERGES: the unqualified context is `user`
  (transparent `contextModule` not ported). `$end_aux`'s row a16 pins the resolution via the default import.
- **`nth_clause/3`** (pl-comp.c:7527; `pl_nth_clause3_va`, rows n01-n39): three ways in: a bound reference (`PL_get_clref` must answer `true`, so an ERASED reference fails; the index
  counts the visible clauses before it in the generation of the call; `unify_definition` with the head, whose BOUND-head branch is now ported: a `M:` qualifier must be the
  definition's module or one it is a super module of, the functor must match), a bound index (the nth visible clause), or the enumeration (state = a record of clause/2's pool,
  `cref` and the index in the `key` word; the generation is kept in the frame; DIVERGES: `contextModule` is `user`). The results of the two final unifications are IGNORED as upstream's,
  so `nth_clause(p(_), a, R)` enumerates and binds `R` (row n06). The foreign-predicate check is kept though the kernel's foreign definition has no clause list.
- **`'$get_clause_attribute'/3`** (pl-proc.c:3910; `pl_get_clause_attribute3_va`, rows g01-g31): `line_count` (only when non-zero), `file`, `owner` (the clause's `source_no` and `owner_no`
  through `indexToSourceFile`: an asserted clause has 0, so both fail), `size`, `fact`, `erased` (visibility in the environment frame's generation), `predicate_indicator` (`unify_definition`
  with `GP_QUALIFY|GP_NAMEARITY`: `user:d/1` for an unbound value; a BOUND value goes through the bound-head branch, so `d/1` matches too), `module`; any other attribute fails. An ERASED
  reference is not refused (`PL_get_clref` rc -1), a non-reference is `type_error(db_reference, _)`. DIVERGES: `size` is `8 * sizeofClause(length(codes))` bytes, upstream's formula over the
  kernel's code words (rows pin `integer(S), S > 0`; a white-box testset pins the formula); `module` is the predicate's module — the kernel has no `CL_BODY_CONTEXT`/`I_CONTEXT`, so a rule asserted
  from `user` into another module (`assertz((m2:i(1) :- m3:foo))`) answers `m2` where swipl 10.1.19 answers `user` (measured; a fact answers its predicate's module in both).
- **`thread_local`** (SUPERSEDED: since THR-T15 the function is the `O_ENGINES` body, pl-proc.c:3797-3828, and since S13BRK2 it installs `SUPERVISOR(thread_local)`,
  whose instruction `S_THREAD_LOCAL` the run loop has; what follows is the state of TH1-A) (pl-proc.c:3829-3838; `setThreadLocalDefinition!(ld, def, val)`, reached through `setAttrDefinition`, rows t01-t18 on `'$set_predicate_attribute'(Head, thread_local, Val)`):
  the kernel is the build MULTI_THREADED=OFF ENGINES=OFF (TH1a, D-0716), so this is the `#else` body of upstream's function, ported as written (TH1-A, audit D-0740 item 2): `setDynamicDefinition!(def, val)`,
  then `P_VOLATILE|P_THREAD_LOCAL` set (val) or cleared, the answer always true; no refusal, no early return, no per-thread `new_ldef_vector()`, no `S_THREAD_LOCAL` supervisor (the predicate's own clause
  list is the one thread's). The pinned swipl is THREADED and runs the `O_ENGINES` body (pl-proc.c:3799-3828), which refuses a predicate with clauses and thread-local to static: those rows were KNOWN
  DIFFERENCES with both answers pinned (test/db/test_thread_local_off_swipl.jl rows tl13-tl20, test_nth_clause_swipl.jl `_NTH_OFF`: t02 t03 t06 t09 t17) until the second oracle (D-0716 Q2 (b)).
  `'$local_definitions'/2` (pl-proc.c:4426-4428) is registered only under O_ENGINES: an unknown procedure here. `redefineProcedure` for a
  thread-local predicate another file defines: upstream's pl-proc.c:4014 branch is dead (the local definition has `P_THREAD_LOCAL` cleared, :8102), the observable is the `Redefined static
  procedure` warning, then abolishProcedure's `permission_error(modify, thread_local_procedure, PI)` (row t16, measured); the thread's own instance (THR-T15: `getLocalProcDefinition`) holds the local definition's clauses.
  The `:- thread_local p/1.` DIRECTIVE is still refused by the loader (boot/init.pl's thread_local/1 is Prolog; test_load_swipl.jl:531 pins the refusal).
- **Named exception to the D-0716 build rule: `thread_exit/1`** (THREAD-EXIT, src/pl-thread.jl `pl_thread_exit1_va`; exception granted by audit D-1167 (2)). The kernel is built without threads (D-0716), and upstream
  defines `thread_exit/1` only under `O_PLMT`: at swipl-devel `af9e2e7e` its `PRED_DEF` is pl-thread.c:9345, inside `#ifdef O_PLMT` (:9341, closed at :9385); the `PRED_IMPL` (:3217) is inside `#ifdef O_PLMT` (:3033),
  itself inside `#ifdef O_ENGINES` (:524). At `18168e62` the guards and the function's text are the same and only the line numbers differ (`PRED_DEF` :8865 in :8861-:8905; `PRED_IMPL` :3028 in :2850, in :520).
  The kernel registers the predicate all the same. So `thread_exit/1` is outside the no-threads kernel's upstream surface, and its rows (test/core_lang/test_thread_exit_swipl.jl, compared with the threaded swipl)
  are not parity evidence for D-0716. The exception is for this predicate alone: among the predicates docs/r2_upstream.tsv lists under `O_PLMT` conditions only, it is the one the kernel registers with `PL_extension`.
- **Still to come in LB2:**
  modules L3 (`exportProcedureSource`, pl-srcfile.c:1427) and L4 (`setMetapredicateSource`, :1334) wait for MOD4 (`exportProcedure` and
  `setMetapredicateMask` do not exist on this base); with them MOD4's `meta_declaration` ReadingSource refusal is replaced by upstream's branch (D-0246).

Tests: test/db/test_source_file_swipl.jl (96 program rows against swipl 10.1.19, the white-box testsets), test/db/test_nth_clause_swipl.jl (compile_predicates/1 rows c01-c28, nth_clause/3 rows n01-n39, '$get_clause_attribute'/3 rows g01-g31); mutants: tools/mutants/LB2c.py.

## BOOTPRED — the boot-needed predicates: `'$garbage_collect'/1`, `thread_self/1`, `with_mutex/2`, the six pl-dict.c predicates (R2, audit D-0281)

What BOOTPRED adds (written edit-only; nothing was compiled or run when this was written; swipl-devel pin `cbf4e1896275`, oracle swipl 10.1.19):

- **Three small ports.** `'$garbage_collect'/1` (pl-gc.c `pl_garbage_collect`; `garbage_collect/0` itself is boot/syspred.pl:1423, Prolog) answers true and
  looks at nothing (no stack GC in the kernel; upstream reads its argument only under `O_DEBUG`). `thread_self/1` (pl-thread.c `pl_thread_self`) unifies `main`.
  `with_mutex/2` (pl-mutex.c:758, NEW src/pl-mutex.jl) takes upstream's own non-`O_PLMT` branch, `once(Goal)` through `callProlog` with `PL_Q_PASS_EXCEPTION`;
  KNOWN DIFFERENCE: swipl 10.1.19 examines the mutex (`with_mutex(_, true)` raises `instantiation_error`), the kernel does not (pinned in
  test/core_lang/test_bootpred_swipl.jl with swipl's answers in comments).
- **pl-dict.c, NEW src/pl-dict.jl** (`PL_predicates_from_dict`, six entries in upstream's order, appended to `_PRED_TABLES` and `_FOREIGN_VA` after attvar as pl-ext.c:536-574
  has it; gvar, locale and debug, between the two, are left out of the kernel): `is_dict/1,2`, `dict_create/3`, `put_dict/3`, `get_dict/3` (non-deterministic, the redo
  context is the pair index), `select_dict/3`. Representation as upstream: a compound `dict`/(2N+1) whose child 1 after the functor is the tag, then value and key
  per pair, the pairs ordered by the key WORD (`dict_ordered`, `dict_order`, a binary `dict_lookup_ptr`). `PL_get_dict_ex` reads a list of `Key-Value`, `Key=Value`,
  `Key:Value` and `Key(Value)`; `duplicate_key(Key)` and `type_error(dict-key | dict-data | key-value | dict, _)` as upstream. The rest of a `select_dict/3` carries the tag `dyndict`
  (the atom `#`), which `unify_tags` accepts on either side.
- **DIVERGES, representation only** (each in a comment at its site): the kernel's atom words are not swipl's, so the pair ORDER of a dict (enumeration of `get_dict/3`) differs;
  rows compare sorted. No `dict_functors` cache; `dict_order` sorts with `sortperm` and writes back; `put_dict` plans the merge and allocates the exact size (upstream trims `gTop`);
  no `Mark`/`Undo` retry on a stack overflow (`ensureGlobalSpace` raises); `PL_duplicate_key_error` is a function of its own, no `ERR_DUPLICATE_KEY` code.
- **Left out of the six, by name:** `$get_dict_ex/3` (`pl_get_dict` already takes `ex`; the registration is for the audit), `dict_pairs/3`, `dict_same_keys/2`, `put_dict/4`, `get_dict/5`,
  `del_dict/4`, `:</2`, `>:</2`, `b_set_dict/3`, `nb_set_dict/3`, `nb_link_dict/3`, `$get_dict_kv/4,6,8`. The reader refuses dicts (pl-read.jl, R1's decision) and the writer has no dict arm:
  dicts exist through `dict_create/3` and `put_dict/3` only, and `print` of one shows the compound `dict(Tag, V, K, ...)`. `'$style_check'/2` is NOT STARTED (it waits for F1b).

Tests: test/core_lang/test_bootpred_swipl.jl (rows bp01-bp128: thread_self, with_mutex, `'$garbage_collect'`, then the dict predicates with a sorted `dpairs/2` helper; swipl 10.1.19 pins from
two byte-identical runs, a non-vacuity testset, the live check when `swipl` is on PATH); tools/mutants/BOOTPRED3.py (9 mutants for gc/thread/mutex, 19 for pl-dict.jl, none declared equivalent; M4 mutates the meta spec of with_mutex/2, since the registration flag alone is overridden by it).
Rows over a dict in an answer do not exist on purpose: nothing prints a dict in swipl's order.
## G1 — global variables, pl-gvar.c whole (R2, evidence/r2/design/flags_rest.md §4 D7/D8, §5 H6-H9)

What G1 ports (pl-gvar.c at the pin cbf4e189; edit-only so far, nothing compiled or run):

- **The predicates** (src/pl-gvar.jl, table `PL_predicates_from_gvar` after attvar's in `_PRED_TABLES`/`_FOREIGN_VA`):
  `b_setval/2`, `b_getval/2`, `nb_setval/2`, `nb_linkval/2`, `nb_getval/2` (pl-gvar.c:398-430), `nb_delete/1` (:436-460),
  `nb_current/2` (:464-520, nondeterministic: a `REDO_PTR` state in the pool `ld.gvar_enums`, the keys snapshotted at the first
  call). Helpers as upstream's: `new_gvar!`, `lookup_gvar` (:98-125), `PL_getval` (:133-141), `word_is_attvar`,
  `setval_duplicate` (:153-189), `gvar_setval` (`setval`, :194-262; `SETVAL_BACKTRACKABLE` moves the value into a fresh global
  cell, `freezeGlobal!`, `TrailAssignment!`), `auto_define_gvar`, `gvar_value` (:272-343), `is_gval`, `gvar_getval` (:346-395).
  `destroyGlobalVars` (:56-63) has no thread end to run at.
- **STRUCT CHANGE** (pl-global.jl, pl-incl.jl, pl-fli.jl; the warm daemon restarts by itself, a ~30 min cold compile):
  `PL_local_data` gains `gvar_nb_vars::Dict{UInt64,UInt64}` (an EMPTY table stands for upstream's NULL), `gvar_grefs::Int` and
  `gvar_enums`; `live_states` counts the new pool. `duplicate_term(ld, in, copy)` (pl-copyterm.jl) is the C function, called by
  `duplicate_term/2` and by `setval_duplicate`.
- **D7:** `_release_frozen!` (src/pl-inline.jl), while `ld.gvar_grefs > 0`, scans the global variables' values (`_gvar_reach`, ENG2a) and
  returns, keeping the frozen region, only when a value reaches above the reset target or above an open foreign frame's mark
  (frame 1 excluded); with every value at or below both it releases the region as without global variables (a global variable's
  value lives on the global stack and the end-of-query reset must not free it; upstream keeps `frozen_bar` for the thread's life).
- **D8:** `setBuiltinPredicateProperties!` makes `user:exception/3` dynamic (boot/init.pl:945 before init.pl is loaded), so
  `auto_define_gvar`'s `PL_call_predicate` finds a predicate without clauses; the later declaration is harmless.
- **Divergences:** (a) `duplicate_term` copies the whole term: upstream's `nshare`/`share` are a later port; (b) a float, string
  or big number counts as "on the global stack" for freeze and `gvar_grefs` (`_gvar_on_global`); (c) `nb_current/2` enumerates
  in the table's insertion order, upstream in hash order, so the rows compare sorted; (d) `auto_define_gvar` keeps upstream's
  `rc = PL_get_atom_ex()` quirk: an answer other than `retry`/`fail` runs the hook a second time, then raises the existence
  error; (e) `nb_delete/1` on an empty table does nothing (upstream: NULL table); (f) `b_setval` over an `nb_setval`'ed unbound
  variable binds that variable (upstream's quirk, swipl: `nb_setval(k, X), b_setval(k, 1)` gives `X = 1`). `ld.variable_names`
  stays until LB4: `compileClause` does not read `'$variable_names'` as a global variable yet.
- **Unverified on the kernel:** rows g15 (a cyclic value), g25 (the full ball with its context term), g35 (`string_codes/2`),
  g42 (an attributed variable value) and every other row until the first run.

Tests: test/core_lang/test_gvar_swipl.jl (rows g01-g59 and the h9 database, pins from swipl 10.1.19; generator
evidence/G1/gen_rows.py). Mutants: tools/mutants/G1d.py.

## T2 — the string predicates (R2, pl-string.c and the string family of pl-prims.c)

What T2 adds (new file src/pl-string.jl, included before pl-ext.jl; written edit-only, nothing compiled when this was written):

- **The predicates**, table `PL_predicates_from_strings` (pl-string.c's `BeginPredDefs(strings)`, plus three from pl-prims.c):
  `atom_string/2`, `string_codes/2`, `string_chars/2`, `string_bytes/3`, `text_to_string/2`, `string_length/2`, `string_concat/3`
  (non-deterministic; T1's `concat` with `PL_STRING`), `sub_string/5` (non-deterministic; `sub_text`, the body `sub_atom/5` will share),
  `string_code/3` (non-deterministic: the index is the redo context), `get_string_code/3`, `split_string/4`, `read_string/5`,
  `read_string/3`, `open_string/2`. `number_string/2` is T1's. `sub_atom/5` is pl-ext.c's table and is registered by whoever ports it (`sub_text` is ready).
- **Registration:** the table is the last of `_PRED_TABLES` and `_FOREIGN_VA` (src/pl-ext.jl), where upstream puts it after prims and
  before variant, so the dispatch indices of the earlier tables do not move.
- **Helpers:** `unify_text` (the text comparison upstream's `PL_unify_text` fallback makes), `string_x`, `get_positive_integer_or_unbound`,
  `text_code_at`, `PL_get_char`, `PL_get_int64_ex`, `PL_error_range`, `text_chr` (pl-text.h), `backSkipPadding`, `PL_text_recode`,
  `utf16_to_text`, `unit_length`, `PL_syntax_error` (the form without a stream), `PL_release_stream`.
- **DIVERGES, kept:** the `sub_text` enumeration state (type 3 bits, `n1` and `n2` 29 bits each) is packed into the `REDO_INT`
  context instead of upstream's heap record behind `ForeignRedoPtr` (`SUB_STATE_LIMIT`: a text of 2^29 characters or more raises
  `representation_error(size_t)`); `PL_error_range` builds `domain_error(range(L, H), Arg)` from the open and close halves of
  `PL_error` as `ERR_RANGE` is a member left to the audit (src/pl-error.jl:35); `text_chr` keeps the C string semantics of `strchr`
  (a NUL is found at the first NUL or the end), measured on swipl 10.1.19 (`split_string("a\0b", "", "", L)`); the encoding
  `text` (`ENC_ANSI`, the locale) is refused by name in `string_bytes/3`; `ERR_TEXT_ILLEGAL_UTF16` and
  `ERR_TEXT_INCOMPLETE_MULTIBYTE_SEQUENCE` and the UTF-16 decode live in src/pl-string.jl, not in src/os/pl-text.jl.
- **Pinned quirks** (swipl 10.1.19): `sub_string("abab", X, 2, X, "ab")` answers X = 2 (the same variable for Before and After: the
  last candidate of the search is returned without its unifications checked); `string_code(-1, "abc", _)` and
  `sub_string("abc", -1, _, _, _)` raise `domain_error(not_less_than_zero, -1)`; a syntax error from `string_bytes/3` has an unbound context.
- **Flags for the audit** (evidence/T2/handoff.md): the packed state; the `ERR_RANGE` member; `PL_get_char`'s `eof` argument.

Tests: test/core_lang/test_string_swipl.jl (214 + 91 program rows against swipl 10.1.19, two byte-identical runs; a live check when
`swipl` is on PATH), mutants tools/mutants/T2c.py (24, four equivalent with reasons). The `su` rows (`string_bytes/3` UTF-16 and the
streams of `open_string/2`, `read_string/3,5`) are marked for the gate to decide on the kernel.

## D2 — the recorded database: `recorda/2,3`, `recordz/2,3`, `recorded/2,3`, `current_key/1`, the record branches of `erase/1` and `instance/2` (R2, D-0230 item 2, D-0252, flags_rest.md §4 D11)

What D2 adds (pl-rec.c `recorda`, `recordz`, `recorded`, `current_key`, `erase`'s and `instance`'s record branches, the list helpers; pl-dbref.c
`record_blob` and its readers; pl-incl.h `recordList`, `recordRef`, `RL_DIRTY`, `R_ERASED`, `R_DBREF`; pl-rec.h `record_az`). Since D2 this section supersedes the
D1 section where it says the record branch of `erase/1`, `instance/2` and `PL_get_dbref` is D2's, or refused by name.

- **The lists.** The records of a key are a `RecordList` (src/pl-incl.jl: `firstRecord`, `lastRecord`, `key`, `references`, `flags`); a record is a
  `RecordRef` (`record`, `list`, `next`, `prev`, `flags`, `serial`). The database holds `gd.record_lists` (key word -> list, upstream's hash table
  `GD->recorded_db.record_lists`), `gd.record_lists_order` (the lists in the order of their creation) and `gd.record_refs` (the references that have a blob).
  `recorda` links at the front, `recordz` at the end (`PL_record_az`, `RECORDA`/`RECORDZ` are Int constants, no `@enum`); `lookupRecordList` makes the list
  at the first record; a list that is emptied STAYS (upstream keeps it), `isCurrentRecordList(gd, key, true)` and `current_key/1` skip it.
- **The keys** (`getKeyEx`, `unifyKey`): an atom, a small integer (the tagged-int range: rows r16-r19 pin swipl's edge) or a compound, whose key is its FUNCTOR
  (`f(a,b)` and `f(c,d)` share a list; `recorded(f(_,_), X)` finds both); a float or a string is `type_error(key, K)`, an unbound key
  `instantiation_error`. An unbound key in `recorded/2,3` and `current_key/1` enumerates the lists (DIVERGES: in `gd.record_lists_order`, upstream's order is the hash
  table's, so rows compare the sorted answers of an unbound key; F4 of the handoff).
- **The record blob** (`record_blob`, `PL_BLOB_UNIQUE`, src/pl-dbref.jl): registered FIRST in `initDBRef!`, so the standard order is stream < clause < record < mutex
  (test_blob.jl pins the ranks). `recorda/3` and `recordz/3` hand back the blob (`PL_unify_recref`; `uninstantiation_error` for a bound `Ref`); the payload is the
  reference's number in `gd.record_refs`, as the clause blob's (DIVERGES, representation); `R_DBREF` marks a record that has a blob (`acquire_record`; `release_record`
  has no caller without atom GC). `PL_get_dbref` now answers `(DB_REF_RECORD, ref)`; `PL_get_recref` is the reader `recorded/3` uses.
- **`recorded/2,3`** (ONE function, `pl_recordedva_va`, NONDETERMINISTIC): with a bound `Ref` the first call answers by reference (`PL_get_recref`: a clause
  reference is `type_error(db_reference, Ref)`; an erased record fails); otherwise the state (`recorded_state`, a pool in the local data, `ld.recorded_states`)
  holds the next record and the list's `references` count. A running `recorded/3` keeps its list alive: `erase/1` then only sets `R_ERASED` on the record and
  `RL_DIRTY` on the list, and `cleanRecordList` unlinks the marked records when the last `recorded` leaves the list (`advance_state`, `free_state` on a cut).
  The next record is taken when an answer is returned, as upstream: a record erased after that is still answered (row r88; F7).
- **`erase/1`** of a record: `remove_record` when no `recorded` runs over the list (the reference then answers erased: `PL_get_dbref` is `nothing`, erase fails
  without an error), else the mark above. `callEventHook(PLEV_ERASED_RECORD)` is upstream's no-hook answer, true (F2). **`instance/2`** of a record: `copyRecordToGlobal`
  of the record, unified with the term (a record's variables are fresh each time: row r80).
- **`current_key/1`** (pl-rec.c:1997; added by this plan, in the same table): NONDETERMINISTIC over `gd.record_lists_order`, the state an integer index (a cut has nothing to free).
- **Registration** (`PL_predicates_from_rec`) in upstream's order: `recorded/2,3` (NDET), `recordz/2,3`, `recorda/2,3`, `erase/1`, `instance/2`, `current_key/1` (NDET);
  recorda, recordz and recorded share ONE function over both arities (`PRED_SHARE`; `PL__ac` is the arity).
- **State:** `gd.record_lists`, `gd.record_lists_order`, `gd.record_refs` (src/pl-global.jl, the end of the struct) and `ld.recorded_states` (the end of the local data;
  `src/pl-fli.jl`'s `live_states` counts it). **Not here:** the `erase` event of a record is raised through src/pl-event.jl (EV1), `PL_cleanup`'s `cleanupRecords`, atom references of a record (no atom GC), the
  QLF save of records.

Tests: test/db/test_record_swipl.jl (rows r01-r101 against swipl 10.1.19 with two byte-identical pins, evidence/D2/{gen_rows.py,d2_rows.pl,d2_driver.pl,d2_rows.out}; the
record-reference rows of `erase/1` and `instance/2` of D-0252: r65, r67 and r73, r75; white-box testsets of the blob, the lists, the key words and the references of a list);
test/core_lang/test_blob.jl pins the ranks; mutants: tools/mutants/D2d.py (45) and tools/mutants/D1f.py (D1-56 and D1-119 re-anchored, no longer equivalent).

## LB4 chunk a — the vendored boot/ and library/ (R2 loader_boot, audit D-0286 items 1-2)

What chunk (a) adds (swipl-devel pin `cbf4e1896275`, oracle swipl 10.1.19):

- **`vendor/swipl-devel/{boot,library}`**: swipl-devel's own files at the commit `tools/SWIPL_VERSION` pins (26 boot files, 210 library files, the upstream `LICENSE`, and
  `PIN` naming the commit), copied BYTE FOR BYTE by `tools/vendor_swipl.sh` (`git show <pin>:<path>`, never the upstream working tree) and NEVER edited: a fix goes in the port,
  or in an audit entry naming the upstream change. `.gitattributes` marks `vendor/**` `-text -whitespace linguist-vendored`, so git changes no byte; the formatter
  (`.JuliaFormatter.toml`), Codecov (`codecov.yml`) and the port check leave it alone.
- **The manifest** `tools/swipl_vendor_blobs.txt` is `git ls-tree -r <pin> boot library LICENSE` (mode, blob id, upstream's own path), plus the five generated lines below
  its `# GENERATED` marker. `test/test_vendored_swipl.jl` holds every vendored file to its blob id (`git hash-object --no-filters`), requires that nothing is added or
  missing (the present set equals the manifest plus `PIN`), that `PIN` and the manifest header name the commit of `tools/SWIPL_VERSION`, and, with an upstream checkout
  (in CI always: the workflows check swipl-devel out at the pin and the testset FAILS without it), that the manifest equals `git ls-tree` of the pin. Same shape as
  `test/test_vendored_plunit.jl`.
- **The five `INDEX.pl`** (library, clp, dcg, unicode, lynx: `src/CMakeLists.txt:120-121` `SWIPL_DATA_INDEXED_DIRS`) are not upstream's files: swipl's build writes them
  (`cmake/LibIndex.cmake`, `make_library_index/1`). `tools/gen_library_index.sh` has the oracle at the pin write them from the VENDORED files only (1269 entries, a second run
  byte-identical); they are vendored with their own manifest lines, and a test row checks that each entry names a vendored file. They list 58 entries that the Linux install's
  own `INDEX.pl` lacks (dom.pl, help.pl, wasm.pl and win_dde's dde.pl are not installed by upstream's build here): the autoloader of LB5 will find e.g. `apropos/1` where the oracle
  does not (audit question 1 of evidence/LB4A/handoff.md).
- **The home tree** `home` (gitignored), built by `tools/build_home.jl` (ORIGINAL; the shape is `cmake/InstallSource.cmake:8-25`): a tree of RELATIVE symbolic links, directories
  real and files links, `home/boot/<f>.pl` and `home/library/<path>` over `vendor/swipl-devel`, and `home/library/ext/plunit` over `packages/plunit`
  (so `library(plunit)` resolves through boot/init.pl's `'$ext_library_directory'`, no search-path clause of ours). `build_home(dest)` brings any state to the wanted one
  (makes a missing link, replaces a link with another text, removes a link nothing wants and the directory it leaves empty) and refuses to delete a real file.
  `test/test_home_tree.jl` builds into a temporary directory: 26 + 210 + 5 + 1 = 242 links, each relative and resolving, the set found by an extractor of the test's own equal
  to the set wanted, a second build changes nothing, a stale tree is repaired, nothing is written into `vendor/`.
- **The `home` Prolog flag** (`pl-prologflag.c:2548-2549`, defined where `systemDefaults.home` is known) names that tree, `<package>/home`: a read-only machine flag whose value is the
  kernel's own, so swipl's install path is no expectation (a testset in `test/core_lang/test_prolog_flag_swipl.jl` pins the shape and builds the tree).
- **Mutants**: tools/mutants/LB4A3.py, 15 (vendored byte changes, a manifest line dropped and added, `PIN` and header mismatches, a stale index entry, six of `build_home.jl`, the flag); none
  declared equivalent. Its TARGETS name `test_vendored_*`, so `mutation.yml` checks the pin out for them.
- **Left for LB4 (b)**: the template, the readers and the copy rows read this tree; where the tree lives for a Pkg-INSTALLED (read-only) package is audit question 3 of the handoff.
  `docs/port_inventory.md` is regenerated at the gate, not here.
## O1B — the output redirect and `with_output_to/2` (R2 O1, pl-file.c at the pin)

What O1B ports (appended to src/os/pl-file.jl; src/pl-global.jl, src/pl-pro.jl; edit-only, nothing compiled or run):

- **The output context stack** (pl-file.c `pushOutputContext`, `popOutputContext`, `setStandardStream`): the current output waits on
  `LD->IO.output_stack` (the one appended LD field `IO_output_stack`, a struct change: alloc pins x3 at the gate) while a redirect is in force.
  DIVERGES (representation): a `Vector` of the streams, upstream a linked list of `struct output_context`; no `Sdprintf` message when the
  stream waiting on the stack was closed meanwhile (`user_output` is restored).
- **`redir_context`** (pl-incl.h) and **`setupOutputRedirect`, `closeOutputRedirect`, `discardOutputRedirect`**: the three functions `format/3`
  (O1A, pl-fmt.jl) and `with_output_to/2` share. The sink is the current output (`to == 0`), a stream, an alias or `user`, or one of `atom(A)`,
  `string(S)`, `codes(C)`, `codes(C, T)`, `chars(C)`, `chars(C, T)`; an input stream is `permission_error(output, stream, S)`, any other
  term `type_error(output, S)`. DIVERGES (representation): the memory stream is UTF-8 (upstream `ENC_WCHAR`, which the stream layer here
  refuses, R1's UTF-8 rule) and the sink is unified through `PL_unify_text` on the bytes; no 1024-byte `buffer` in the context.
- **`with_output_to/2`** (`pl_with_output_to2_va`, PL_FA_TRANSPARENT; its own table `PL_predicates_from_redirect`, since `callProlog` loads
  after pl-file.jl): the goal runs once under `PL_Q_CATCH_EXCEPTION`; success closes the redirect (the sink unified with the text), failure or
  an exception discards it (the exception is raised again).
- **`callProlog`** (pl-pro.jl) takes upstream's `ex` out-argument (pl-pro.c:476-575); the 5-argument form stays as a forwarder.
- **`tellString`/`toldString`**: the redirect of the current output to a memory stream that `format/2`'s column handling and `~@` use (O1A).
- **Unverified on the kernel:** rows w43 w44 w64 w68 w69 w70 (a kernel error term may differ from swipl's pin: trace, do not re-pin), and every
  other row until the first run.

Tests: test/core_lang/test_with_output_to_swipl.jl (rows w01-w72, pins from swipl 10.1.19: the sink kinds, difference lists, wide
characters, bound sinks, failure and exceptions, nesting, explicit streams, stream sinks, sink and goal errors; generator
evidence/O1B/gen_rows.py). Mutants: tools/mutants/O1B.py.

## SETARG — `setarg/3`, `nb_setarg/3`, `nb_linkarg/3`, `duplicate_term`'s `nshare` (R2, pl-prims.c setarg, pl-copyterm.c; boot/bags.pl needs `nb_setarg/3`)

What SETARG adds (src/pl-prims.jl before the predicate table, src/pl-copyterm.jl; written edit-only, nothing compiled when this was written):

- **The three predicates** share `setarg(ld, argn, term, value, flags)` (pl-prims.c `setarg`) and `setarg_t` (the argument number in a term
  reference): `SETARG_BACKTRACKABLE` trails the old cell (`TrailAssignment!`, one global cell, `ensureGlobalSpace(ld, 1)` first) and a
  variable cell takes the value by unification; `nb_setarg/3` (no flag) duplicates a compound value and freezes the global stack
  (`freezeGlobal!`), so no undo frees what the cell holds; `nb_linkarg/3` (`SETARG_LINK`) stores the value as it is. `unify_vp` is the
  untrailed unification of the cell and `may_share_in_duplicate` the term reference upstream passes as `share`. The table entries sit before `$skip_list`.
- **`duplicate_term(ld, in, copy, nshare, share)`** (pl-copyterm.c): `cp_options` carries `flags`, `nshare`, `share`;
  `mark_for_duplicate_cells` has a 4-argument form (the 3-argument one forwards with `nshare` 0) and marks the `nshare` compounds at
  `share` ground (`share_for_duplicate_cells`), so the copy keeps them shared. `nb_setarg/3` keeps the OLD argument's compound shared.
- **DIVERGES (representation, logged in the comments):** positions stay put, so `term`'s compound is not re-read after `duplicate_term` or
  `ensureGlobalSpace`; `freezeGlobal!` runs AFTER `unify_vp` (assigning a side value allocates its value-table entry, which the frozen
  region holds); `storage(*v) == STG_GLOBAL` is: a compound, an attributed variable, a value-table word or a side word; a value-table
  word is stored as `_value_word!` makes it (upstream copies the word).
- **With G1 (landed):** G1 added the 3-argument `duplicate_term(ld, in, copy)` in the same place and `pl_duplicate_term2_va` calls it;
  SETARG's 5-argument method is the same function (a second method); G1's DIVERGES comment names it (evidence/SETARG/handoff.md, "Overlap with G1").
- **Next:** `b_set_dict/3`, `nb_set_dict/3`, `nb_link_dict/3` (pl-dict.c `setdict`) call `setarg(ld, argn, term, value, SETARG_BACKTRACKABLE or SETARG_LINK)`
  and follow in the dict branch.

Tests: test/core_lang/test_setarg_swipl.jl (83 rows against swipl 10.1.19, two byte-identical runs; sa43-sa47 freeze, sa56-sa58 sharing,
sa68-sa83 attributed variables and cycles are the rows to read first if the kernel differs), mutants tools/mutants/SETARG.py (27, two equivalent with reasons).

## O1A — `format/2,3` (R2 O1, pl-fmt.c at swipl-devel cbf4e1896275; `src/os/pl-fmt.jl`)

What O1A ports (written edit-only, nothing compiled when this was written; writer B's `with_output_to/2` and the redirect live in the O1B block):

- **`format/2` and `format/3`** (`pl_format2_va`, `pl_format3_va` over `format_impl`/`format_`): the output goes to `Scurout` or, for `format/3`, through the redirect of the
  first argument (`setupOutputRedirect`, `closeOutputRedirect`, `discardOutputRedirect`, all O1B's). A non-list argument is one argument; the text may be any text type. The
  sub-format helpers `prepare_sub_format`/`end_sub_format` and `get_int_expression` (the `*` argument and `~Nd` expressions) are 1:1.
- **`do_format`, every directive**: `~a ~c ~s ~i ~k ~p ~q ~w ~W ~@ ~*`; numbers `~d ~D ~r ~R ~I ~e ~f ~g ~h` (with the colon and the radix forms); columns `~t ~| ~+` with
  `` ~`ct `` fill characters; literals `~n ~N ~~`. The column state (`format_state`, `update_column`, the pending-text buffer) and the rubber (`distribute_rubber`, `emit_rubber`)
  are upstream's, including the pending-buffer rule for text after `~t`. `~@` is upstream's `callProlog` with O1B's `ex::Ref{Int}`, then `PL_raise_exception`.
- **`formatInteger`** with `lappend`, `countGroups`, `ths_to_utf8`, `find_decimal_point`, `localizeDecimalPoint`, `groupDigits`.
- **`formatFloat`**, `~e ~f ~g ~h` over three value kinds: a float through `Base.Ryu` (exact, ties to even: what glibc prints); a bignum (|n| >= 2^63; a small integer goes through
  the double path as upstream's V_INTEGER does) through `_fmt_print_mpz_f!`/`_fmt_print_mpz_e!` and `mpz_sizeinbase10`; a rational through `_fmt_mpq_e!`/`_fmt_mpq_f!`; the
  `g` of a bignum or rational through an emulation of GMP's mpf (`_fmt_mpf_set_z`, `_fmt_mpf_set_q`, `_fmt_round_sig`, `_fmt_print_mpf_g!`). A negative argument other than for `~h`
  raises `domain_error(not_less_than_zero, N)`.
- **The registration table** `PL_predicates_from_format` (format/2,3 and `format_predicate/2` TRANSPARENT|VARARGS; `current_format_predicate/2` adds NONDETERMINISTIC). It is
  wired into `_PRED_TABLES` and `_FOREIGN_VA` of src/pl-ext.jl (commit b3171b3); O1B's redirect table is appended to the same tuples, so the stack owner resolves that textual clash.
  `include("os/pl-fmt.jl")` sits in src/LogicKernel.jl between pl-read.jl and pl-ext.jl; the merge include order is os/pl-file.jl (the redirect is its tail), pl-write.jl, os/pl-fmt.jl, pl-ext.jl.
- **INTERFACE TO B** (what pl-fmt.c needs from pl-file.c, under upstream's names; O1B supplies them): `tellString(ld, bufp, sizep, enc)::Bool` (pl-file.c:2629) and
  `toldString(ld)::Bool` (:2642), `redir_context` with its `.stream`, `setupOutputRedirect(ld, to, ctx, redir)::Bool` (:1708, `to == 0` is the current output),
  `closeOutputRedirect(ld, ctx)::Bool` (:1774), `discardOutputRedirect(ld, ctx)::Nothing` (:1826), and the six-argument `callProlog` (wip/o1b 3cb3a13) that `~@` calls.
  The merge needs O1B's commits first.
- **User directives (W5b):** `format_predicate/2` fills `gd.format_predicates` (a vector of (character, procedure) pairs in insertion order; upstream's `GD->format.predicates` is a hash table), `current_format_predicate/2` answers its entries (redo context = the next index) and `do_format` looks a directive up there before the built-in ones. The first argument of `current_format_predicate/2` is answered as the pinned swipl answers (pl-fmt.c:300-304 at 18168e62; rows t19-t22). Rows: test/core_lang/test_format_predicate_swipl.{pl,jl}. The LibBF branch of `formatFloat` and the `__WINDOWS__` exponent fix-up are left out (the pinned swipl is a GMP build).
- **DIVERGES, kept (the audit decides the behaviour-changing ones; O1A decided none):**
  `~:d`, `~:D`, `~:f` use the C locale: the stream has no locale field (D9), swipl groups the digits (`~:f` of 10**10 is `10,000,000,000.000000` there); the K rows pin the kernel's answer
  with swipl's in the row. `format("a~")`: swipl raises `existence_error(format_character, '\0')`; `codeToAtom(T, 0)` is refused in the kernel (handoff flag b). a bignum `formatInteger` with
  more fraction digits than digits pads `0` where upstream reads before the buffer; `~25d` of 2^64 is therefore left out of the rows. a raw Latin-1 byte in pending rubber is decoded as
  UTF-8 as upstream does. the mpf of `g` is a truncated exact rational (GMP: `prec+1` limbs of 64 bits, cut by limb); the mpq cut is placed by bit length, so a result differs from GMP only within
  2^-(64*prec) of a rounding boundary. float `~e ~f ~g` use `Base.Ryu` in place of libc snprintf. `mpz_sizeinbase(z, 10)` is emulated as floor(bits*log10 2)+1, GMP's value (one too big at times),
  so the exponent guesses behave as upstream's. `PL_format_error`/`PL_format_arg_error` are functions, not `PL_error` codes (no `ERR_FORMAT` in the enum). `format_` is named with
  a trailing underscore; the state is built in `prepare_sub_format`. a numeric argument that overflows an `Int`: upstream's `int arg2 = arg*10+dw` wraps in C (undefined behaviour); compiled swipl
  10.1.19 prints `1` for `format("~3000000000d", [1])`, the port raises `argument overflow` (flag k, a KNOWN DIFFERENCE accepted by D-0283 item 4; pinned by row k03 of test_format_swipl.jl and killed-by mutant O1A-C8).
- **Status:** parsed and run in landing B's gate (the first run needed the usual fix commits); the GMP details above were written from memory and are covered by the `~e ~f ~g ~Nd` rows against swipl 10.1.19.

Tests: test/core_lang/test_format_swipl.jl (123 rows against swipl 10.1.19, generated by evidence/O1A/gen_rows.py; rows f13-f15 and f65-f74 observe `tellString`/`toldString` through `~@`,
columns and `with_output_to`). Mutants: tools/mutants/O1A.py (131 mutants over src/os/pl-fmt.jl, one declared equivalent).

## S2a — the boot-referenced stream predicates: `prompt/2`, `prompt1/1`, the input context, `flush_output/1`, `ttyflush/0`, `is_stream/1`, `get_char/2`, `peek_char/2`, `skip/2`, `get_single_char/1`, the `$stream_property` family, `set_stream/2` (R2, pl-file.c, swipl-devel cbf4e189)

What S2a adds (the gate decides; the first load was edit-only). The stream predicates boot/*.pl calls and the kernel had not
registered. All sit in `PL_predicates_from_file` (src/os/pl-file.jl), in upstream's order where the table's neighbours allow.

- **`prompt/2`, `prompt1/1`**: `LD->prompt` is three fields of `PL_local_data` (`prompt_current`, `prompt_first`,
  `prompt_first_used`), appended after LB3's `qlf_write_state`; `prompt_current` starts as `|: ` as `initIO` sets it. Atoms are not
  registered (no atom garbage collection). `prompt1(_)` unifies only when a first prompt is set (upstream's `NULL_ATOM` test).
- **`$push_input_context/1`, `$pop_input_context/0`, `$input_context/1`**: the three predicates over LB3's
  `ld.input_context_stack`, `push_input_context` and `pop_input_context` (the stack `pl_see`/`pl_seen` use); no second stack. The
  standard streams are open from the engine's creation (S2a3), as they are from the boot on upstream. `$input_context/1` lists
  `input(Type, File, Line, Stream)` top first, `-` and 0 for a context pushed with no source file.
- **`flush_output/1`, `ttyflush/0`, `is_stream/1`, `$alias_stream/2`**: `flush_output(ld, out)` is the C function the
  predicate and later callers share.
- **`get_char/2`, `peek_char/2`, `skip/2`, `get_single_char/1`**: `PL_unify_char` lives here (upstream: pl-privitf.c) and takes a
  Symbol `how`. DIVERGES: `getSingleChar` has no tty raw mode (`PushTty` is left out), so on a terminal `get_single_char/1` is
  line-buffered where swipl reads one key; a PushTty step is for the audit when the toplevel runs interactively.
- **`$stream_property/2`, `$stream_properties/2`, `$streams_properties/2`**: the `sprop_list` of 26 properties and one
  `stream_*_prop` function each. Property answers that the kernel's streams cannot give honestly (representation only, the
  `DIVERGES` comments cite the upstream line): `nlink`, `close_on_exec`, `locale` answer `false`, and `file_no` for every stream but the
  three standard ones (FILENO1, below); `timeout` answers
  `infinite` (swipl's default); `reposition` is true only for a Julia `IOStream` file handle (stands in for the `fstat`
  `S_ISREG` test).
- **`set_stream/2`**: `set_stream`, `ss_info` (the `SS_*` flags) and `prop_get_stream`, with `Ssetbuffer` and `Ssetenc` in
  src/os/pl-stream.jl. Refusals, each a known difference: `alias(Std)` of a standard stream was refused here and is lifted by
  the LB5 block below (`setStandardStream`); `locale(L)` and `unicode_atoms(nfc)` raise `NotPortedError`; `timeout(T)` other than `infinite` and
  `close_on_exec(B)` raise upstream's `permission_error` (swipl 10.1.19 accepts both on a file; the rows leave them out);
  `buffer_size(N)` on an input stream holding more than `N` buffered bytes stops in `S__setbuf`'s `@assert`.
- **Left to R3 on evidence** (the boot does not call them; in boot/dicts.pl they are dict-function names): `get/1,2`, `put/1,2`.

Tests: test/core_lang/test_s2a_swipl.jl (rows s001-s137; pins from swipl 10.1.19, two byte-identical runs; generator
evidence/S2A/gen_rows.py; rows marked `UNVERIFIED on the kernel` were judged by the gate). Mutants: tools/mutants/S2A.py (not run:
tier 3).

### S2a3 — the process streams at the engine's creation (audit D-0431 item 5)

`PL_local_data{T}(gd)` calls `initIO` (pl-file.c:510-560, run once by setupProlog at pl-setup.c:173 on upstream) before it returns:
`Suser_input`, `Suser_output`, `Suser_error`, `Scurin` and `Scurout` are bound to the process's stdin, stdout and stderr (flags as pl-stream.c
`S__iob0`) and registered in the database's stream table. The lazy `_initIO` and its 19 call sites are gone; nothing opens the streams
on a first use any more, so `push_input_context` (the autoloader's, src/pl-proc.jl) never stores `nothing`. `_bare_local_data(gd)` is the
engine without the streams, for the engine `setupProlog` makes for its own use (the flag records; `_boot_when!` was the second until WHEN2): the booted template's
stream table stays empty, and `copy_global_data` still starts a database with empty tables (`GD_COPY_POLICY :streams`). Left as DIVERGES:
each local data opens its own three streams (upstream: one set per process, referenced by every thread). cbf4e189..V10.1.20: `initIO` and
setupProlog are unchanged (diff read); the one pl-file.c hunk near the pin's `setStandardStream` is a PIN1 item.
Known-difference checklist item (S2a3, closed by FILENO1): the standard streams' `file_no` rows (10, 20, 30) were pinned `none` here with swipl's answers in a comment;
FILENO1 answers `file_no(0)`, `file_no(1)`, `file_no(2)` and the rows are swipl's, compared live. See the FILENO1 section.
Tests: test/files/test_process_streams_swipl.jl (a row per stream; the unbooted autoloader row). Mutants: tools/mutants/PSTREAM.py.

### FILENO1 — `file_no` of the standard streams (R2, swipl-devel cbf4e189; audit D-0436 item 4, D-0438 item 1)

UPSTREAM: os/pl-file.c `stream_file_no_prop` :4996-5005 (`Sfileno(s) >= 0` -> `PL_unify_integer`), os/pl-stream.c `Sfileno` :3861-3872 (the `fileno` cached by `Snew`; the three `S__iob` entries have 0, 1, 2).
Both are unchanged up to V10.1.20 (the one pl-stream.c hunk is `Sshare`, unrelated).

- **What changed.** `stream_file_no_prop` answers 0, 1 or 2 for the process's standard streams (`_std_fileno`, src/os/pl-file.jl): `isSinput` -> 0; `isSoutputOrSerror` -> 2 when the stream is bound to the `user_error` slot of
  the engine and not to `user_output`'s, 1 for the reverse; bound to both or neither (a standard stream aliased away or onto the other slot) it falls back on the flag it was made with, `SIO_NBUF` (`Serror`) -> 2, else 1.
  The slots come first because `set_stream(user_error, buffer(line))` clears `SIO_NBUF`. No struct change.
- **Remaining representation difference (owner FILENO1; DIVERGES kept).** The stream has no `fileno` field and the stream layer holds a Julia IO, not an OS descriptor, so every other stream (`open/3`, memory, string) answers no `file_no`;
  swipl's is a number >= 3. `nlink` and `close_on_exec` stay `false` for all streams (no `fstat`/`fcntl`). A host that replaces a standard stream (`set_standard_stream!`) keeps the descriptor of its slot.
- Rows: test/files/test_process_streams_swipl.jl: rows 10, 20, 30 of the first table (were `none`) and the second table fn01-fn12 (swipl compared live except fn10-fn12, which pin OUR `none` with swipl's answer shape in a comment:
  `has`, an integer >= 3, `has`); mutants tools/mutants/FILENO1.py (11).

## Q10 — the unowned stubs of the loader/boot design (LDB 3.3), `'$style_check'/2` (R2, audit D-0290)

What Q10 adds (written edit-only; nothing was compiled or run when this was written; swipl-devel pin `cbf4e1896275`, oracle swipl 10.1.19):

- **Checked against main first:** pl-dict.c's six predicates, `thread_self/1`, `with_mutex/2` and `'$garbage_collect'/1` landed with BOOTPRED
  (the BOOTPRED block above); `garbage_collect/0` itself is Prolog (boot/syspred.pl:1423-1424) and arrives with the boot load (LB4).
  `'$style_check'/2` was the one predicate left.
- **`'$style_check'(-Old, +New)`** (`pl_style_check2_va`, src/pl-prims.jl, pl-prims.c:6523-6537; table `PL_predicates_from_prims`, after
  `statistics/2` as upstream's table has it): unifies `Old` with `debugstatus.styleCheck`, then stores the C `int` `New`; fails, without an
  error, when `Old` does not unify or `New` is no `int` (a float, an atom, an unbound variable, a value outside `-2^31 .. 2^31-1`).
- **Representation:** `debugstatus.styleCheck` is the local data's `debugstatus_styleCheck` (src/pl-global.jl; default 202 =
  `SINGLETON_CHECK | SEMSINGLETON_CHECK | DISCONTIGUOUS_STYLE | NOEFFECT_CHECK`, pl-init.c:1663), the field the reader (pl-read.jl), the
  compiler (pl-comp.jl `ci.styleCheck`) and the clause-adding code (pl-proc.jl) already read; `style_check/1` (boot/syspred.pl) builds on it.

Tests: test/core_lang/test_style_check_swipl.jl (20 rows against swipl 10.1.19, two byte-identical runs; a live check when `swipl` is on
PATH), mutants tools/mutants/Q10.py (8). Left to others: the dict predicates outside the six that boot/dicts.pl calls (`dict_pairs/3`,
`get_dict/5`, `put_dict/4`, `del_dict/4`, `:<`/2, `>:<`/2, `'$get_dict_ex'/3`, `dict_same_keys/2`), SSU compilation, os/pl-files.c (LB2b).

## F2 — `push_prolog_flag/2`, `pop_prolog_flag/1` (R2, pl-prologflag.c at the pin, written, not yet gated)

What F2 ports (src/os/pl-prologflag.jl, section "push and pop"; stacked on F1b, which supplies `set_flag_value`,
`new_prolog_flag`, `clean_prolog_flag`, `check_flag_write_access`, `deletePrologFlag!` and the `pushed` field):

- **`copy_prolog_flag`, `put_saved_flag_value`, `ensure_local_flag`** (pl-prologflag.c:387, 1822, 1849). The copy has no
  `pushed` chain, shares the `oneof` (its count raised) and duplicates the record of a term flag. `put_saved_flag_value`
  puts the saved value back as an atom, integer, float or recorded term; `PL_put_float` (src/pl-fli.jl) is new for it.
- **`push_prolog_flag/2`** (:1862): a flag that exists is checked for write access, refused if `FF_SHARED`
  (`permission_error(push, prolog_flag, Flag)`), copied, then written through `set_flag_value`; on success the copy is
  linked below the flag's `pushed`, on failure it is cleaned and the flag keeps its frames. A flag that does not exist
  is created from the value (`FT_FROM_VALUE`) carrying one frame marked `FF_PUSH_ABSENT`.
- **`pop_prolog_flag/1`** (:1929): `existence_error(pushed_flag, Flag)` without a frame; an absent-marked frame deletes the
  flag (`deletePrologFlag!`: the table slot is emptied, not reused); any other frame is put back through
  `put_saved_flag_value` and `set_flag_value`, then cleaned. The two predicates are the last entries of
  `PL_predicates_from_prologflag`, as upstream's table.
- **DIVERGES (design D1, the single-threaded build):** one table, so a push is process-wide where upstream's is per
  thread (`ensure_local_flag` is `return f`, as upstream without `O_PLMT`); no `register_local_flag`. The refusals of F1b
  stay: a push/pop of a flag whose side effect `set_flag_value` refuses by name ends in `NotPortedError`.
- **Left out:** the thread-local table (`LD->prolog_flag.table`) and the `FF_LOCAL` copies, with the threads.

Tests and mutants: evidence/F2/handoff.md (rows pf01-pf44 against swipl 10.1.19 in
test/core_lang/test_push_flag_swipl.jl; tools/mutants/F2.py).

## PR1 — pl-proc.c remainder: `abolish/1,2`, `garbage_collect_clauses/0`, `current_predicate/1`, `'$c_current_predicate'/2`, `'$get_predicate_attribute'/3` (R2, audit D-0306 items 2-3)

What PR1 adds (written edit-only; nothing was compiled or run when this was written; swipl-devel pin `cbf4e1896275`, oracle swipl 10.1.19; plan and verdicts: evidence/PR1/handoff.md):

- **Abolish (pl-proc.c, src/pl-proc.jl, src/pl-index.jl).** `deleteIndexes!` (pl-index.c), `resetProcedure!`, `removeClausesPredicate!` and `abolishProcedure!` with its four
  branches (an imported link is replaced by a fresh definition, a foreign predicate is made normal, a thread-local one is refused with `permission_error`, a normal one has its
  clauses erased and its flags reset), then `get_arity`, `do_abolish`, `pl_abolish`, `pl_abolish1`; the entries `abolish/1` (META|ISO), `abolish/2` (META) and
  `garbage_collect_clauses/0` (pl-ext.c:125, 126, 171; the Julia function `pl_garbage_collect_clauses!` was there already) are in the `foreigns` table of src/pl-ext.jl.
- **Two enumerations.** `'$c_current_predicate'/2` (non-deterministic, module-sensitive; `PL_strip_module_nocreate`: a qualifier that names no module makes the strip FAIL,
  pl-modul.c SM_NOCREATE) and `current_predicate/1` (the module and predicate enumerations, `Name/Arity` and `Name//Arity`, the super chain of a bound module). Their state is a
  record in a pool of the local data (`cur_pred_enum`, `cur_enum{T}`; `ld.cur_pred_enums`, `ld.cur_enums`, counted by `live_states`), the redo context its index; a cut frees it.
- **The attribute reader.** `'$get_predicate_attribute'/3` with `unify_meta_argument`, `unify_meta_pattern`, `num_visible_clauses`, `sizeof_predicate` and the flag keys.
- **DIVERGES (each in a comment at its site; the audit decides the behaviour-visible ones):** the key `indexed` raises `NotPortedError` (its value is a dict per index);
  the tabling keys FAIL, as upstream does for a definition whose `tabling` is NULL (no predicate is tabled until TAB1); `last_modified_generation` is the module's value
  and `size` the kernel's own count; `num_visible_clauses` ignores a reload; `resetProcedure!` does not set `TRACE_ME` (as `lookupProcedure`); the enumerations walk the keys
  of the table at their first call, in its order.
- **The three abolish refusals are re-pointed at `abolishProcedure!`** (PR1b; boot/load.pl:47,49 abolish predicates that have clauses): `declareModule` (pl-modul.c:1338), `overruleImportedProcedure`
  (pl-proc.c:515-529, the `ignored_weak_import` warning under `warn_override_implicit_import`, then the abolish of the link) and `redefineProcedure` (pl-proc.c:4003-4040, the foreign and the other-file branches).
  `_abolishProcedure_pristine` is gone. Left to R3: `'$foreign_predicate_source'/2`, `'$addr2line'/2`, `'$local_definitions'/2`, `'$default_predicate'/2`, `copy_predicate_clauses/2`, `'$cgc_params'/6` (no boot file calls them).

Tests: test/core_lang/test_pr1_swipl.jl (rows pr01-pr127 and the two-file rows t_rd1-t_rd7: abolish, the two enumerations, the attribute reader, the re-pointed refusals; swipl 10.1.19 pins from two byte-identical runs of
evidence/PR1/gen_rows.py, a non-vacuity testset, a white-box testset on `erased_clauses` and the dead index slots, `live_states(ld) == 0`, the live check when `swipl` is on PATH); tools/mutants/PR1c.py (60 mutants; PR1-A2 declared equivalent with its code reason, D-0373).

## LB2b — locating files: os/pl-files.c, os/pl-glob.c and the file-name helpers of os/pl-os.c (R2 loader_boot, rows 208 and 415)

What LB2b adds (swipl-devel cbf4e1896275; written edit-only, nothing compiled when this was written):

- **pl-files.c** (`src/os/pl-files.jl`, extended): the helpers `LastModifiedFile`, `SizeFile` (each `(value, errno)`), `access_mode`, `AccessFile`, `AccessDirectory`,
  `ExistsFile`, `ExistsDirectory`, `ReadLink`, `DeRefLink1`, `DeRefLink` (20 links, then `permission_error(dereference, symlink, _)`), `SameFile`, `RenameFile`,
  `MarkExecutable`, `file_name_is_iri`; `get_file_name` honours `PL_FILE_ABSOLUTE`, `OSPATH`, `EXIST/READ/WRITE/EXECUTE` and the `file_name_variables` flag
  (`expandVars`). The predicates, registered in upstream's order (`PL_predicates_from_files`, 23 entries): `time_file/2`, `size_file/2`, `access_file/2`, `read_link/3`,
  `exists_file/1`, `exists_directory/1`, `is_absolute_file_name/1`, `same_file/2`, `file_base_name/2`, `file_directory_name/2`, `delete_file/1`, `delete_directory/1`,
  `make_directory/1`, `rename_file/2`, `file_name_extension/3`, `prolog_to_os_filename/2`, `$absolute_file_name/2`, `$cwd/1`, `$chdir/1`, `$mark_executable/1`, `$my_file/1`.
- **pl-os.c file names** (`src/os/pl-os.jl`, an appended block): `PrologPath`, `OsPath` (identity on Unix), `IsAbsolutePath`, `canonicaliseFileName` (in place on a
  byte buffer), `utf8_path_lwr`, `canonicalisePath`, `BaseName`, `DirName`, `takeWord`, `expandVars`, `AbsoluteFile`, `PL_cwd`, `PL_changed_cwd`, `is_cwd`, `ChDir`.
  `GD->paths.CWDdir` is the new field `paths_CWDdir` of `PL_global_data` (the logical working directory with its closing slash; a symlinked directory stays logical).
- **pl-glob.c** (`src/os/pl-glob.jl`, NEW, registered as `PL_predicates_from_glob` after `_files`): `compilePattern` (`?`, `*`, `[...]` with ranges, `{a,b}`, backslash escapes),
  `matchPattern`, `wildcard_match/2,3` (option `case_sensitive`), `expand`, `sort_expand`, `expand_file_name/2`, `directory_files/2`.
- **DIVERGES, kept:** `stat` is `Base.stat`, so a modification time is `sec + nsec * 1e-9`; `~user` (W5c) calls `getpwnam` and reads `pw_dir` at a byte offset known on Linux 64-bit only (refused by name elsewhere), and neither it nor HOME is cached (upstream
  caches them in `GD->os.fred`/`GD->os.myhome`); `expand` and `directory_files` list `.` and `..` first and then `readdir(sort=false)`; `$chdir/1` fails when `AbsoluteFile` already raised.
- **Ported since W12-TMPFILES:** `tmp_file/2` and `$tmp_file_stream/4` (`TemporaryFile`, `DeleteTemporaryFile`, `RemoveTemporaryFiles` of pl-os.c; the registry is `os_tmp_files`, the name counter `os_temp_counter`; `Sfdopen`).
- **Refused by name:** an IRI argument (`file_name_is_iri != 0`) of time_file, size_file, access_file, exists_file, exists_directory (the `$iri` hook is Prolog: LB4). `PL_FILE_SEARCH` calls `absolute_file_name/3` since R2 LB4 (`get_file_name`, `add_option`).
- **Rows:** 393 oracle rows against swipl 10.1.19 (`evidence/LB2B/gen_lb2b_rows.py`, driver `run_lb2b_rows.sh`, fixtures `fixtures.sh`); several rows need a non-root user.

Tests: test/files/test_lb2b_swipl.jl (the .pl and .out beside it), the mutant list tools/mutants/LB2B.py (47, two declared equivalent).

## LB4 b1 — the template database and the boot-image readers (R2 loader_boot LD4 / H3, audit D-0286)

What LB4 b1 adds (new files src/gd_template.jl and src/boot_image.jl, included after src/pl-ext.jl; written edit-only, nothing compiled when this was written):

- **The template database.** Upstream boots once per process and every thread shares the one `GD`. The kernel's `GD` is a value,
  one per database, so a database made after the boot gets a COPY of a booted one: the boot (b2) is paid once per process and
  term type. `copy_global_data(gd)` is `@generated` from the fields of `PL_global_data`, so a field a sibling stack appends
  is copied with no edit. `GD_COPY_POLICY` lists the exceptions (`:streams`: `stream_filenames`, `stream_aliases`,
  `stream_table` get empty tables of the same shape, and a template holding a live `IOSTREAM` REFUSES the copy); every other
  field is deep-copied through ONE `IdDict` for the whole GD, so the identities inside the database hold in its copy
  (`modules_user` is an entry of `modules`, the `procedures_*` of the system module's table, every definition holds the one
  `code_data`). The H3 rows (test/db/test_gd_template.jl) walk both graphs for the mutable objects reachable from both and assert there are
  none for a template and its copy; the walk is test code and has negative controls.
- **The registry.** `gd_template(T, build)` builds the template of term type `T` ONCE per process, under a lock;
  `PL_global_data_from_template(T)` is a copy of it; `reset_gd_templates!()` and `gd_template_built(T)` are for tests. DORMANT:
  no constructor calls any of it (the default `build` is the UNBOOTED `PL_global_data{T}()`); b2 swaps the default for the booted
  constructor. The registry is the one module-level state of the kernel: `LogicKernel._GD_TEMPLATES`, allowlisted in
  tools/lint_globals.jl (audit D-0291 item 4: an entry is written once per term type and never replaced or mutated; a row in
  test/db/test_gd_template.jl fails if it is).
- **The readers of a booted database.** `boot_image_predicates(gd)` (T1: a row per predicate DEFINED in a module, the columns of
  `'$get_predicate_attribute'/3`, `number_of_clauses` as pl-proc.c:3648-3658, sorted by module, name, arity) and
  `boot_image_source_files(gd)` (T3: the loaded files in the order of `'$time_source_file'/3`, the columns of
  `'$source_file_property'/3`). Both read the definition and file tables; neither depends on boot/syspred.pl (loader_boot.md:380).
- **Not here:** the boot itself, the stand-ins' removal and `load_file!` (b2); the `bare` constructor (after the first boot
  measurement, D-0286 item 3). When O1B lands, `IO_output_stack` joins `GD_COPY_POLICY` as `:streams`.

Tests: test/db/test_gd_template.jl (the H3 rows), test/db/test_boot_image_readers.jl (hand-built rows and a swipl 10.1.19
`predicate_property/2` oracle block, evidence/LB4B1/); mutants: tools/mutants/LB4B1.py (41); the boot-time bench is described in
evidence/LB4B1/bench_note.md and NOT RUN.

## Still to come

* 🔜 **THE ORDER FROM HERE (user, 2026-10-14):** V9 is done; next **L1** — SWI's term layout
  (pl-data.h: tagged words; global, local and trail stacks; bindings in the cell; conditional
  trailing; `mark_bar`) behind the existing interface, its design document first — then
  **attributed variables** (`pl-attvar.c`, faithfully: attributes, wakeup, `attr_unify_hook`), then
  **R2** (modules, the boot loader, plunit). Why this order: boot/expand.pl puts an attribute on the
  variables of every clause it loads, so R2 needs attributed variables, and the 93 built-ins R2
  needs before plunit runs would otherwise be ported twice (the workspace's R2 plan, draft 2).
  **plunit** is SWI-Prolog/packages-plunit at the commit the pin names (`tools/SWIPL_VERSION`
  `plunit:`), vendored read-only at packages/plunit and built into the oracle.
* **A test-time cost, not a defect (found 2026-10-03).** The reference type orders two Julia-only
  host types by `string(T)` (`_cmp_types` in src/default_term.jl), and printing a type searches
  every loaded module for an alias (`make_typealias`), so its cost grows with the modules loaded —
  one per test file per implementation. Production payloads (`Int64`, `Float64`, `String`) never
  reach it; the conformance suite's exotic values do, in its O(n³) transitivity loop (profiled).
  A cheaper reproducible order on types would remove it.
* ✅ **The standalone consumer** — done (four swipl-bench programs, above). It found a real gap on
  the way: a client could not read a symbol's NAME or a grounded VALUE through the public API, so
  `Term{G}` gained `sym_name` and `gnd_value` (the interface rightly has neither — the kernel never
  needs them). Each new subsystem extends the consumer with what it makes possible.
* ✅ **The clause database** — generations, retract, clause GC, `retract/1`, `retractall/1`,
  `clause/2` — done, with test_jit.pl's `remove`/`retract`/`retract2`/`clause` and test_db.pl's
  `retract`/`retractall` units.
* ✅ **Variant checking and term hashing** (`=@=`, `term_hash/2`, `variant_sha1/2`,
  `variant_hash/2`) — done 2026-10-03. Measured by `tools/bench.jl` on 8191-cell trees against
  swipl 10.1.16: `=@=` 0.2–0.4× swipl's time, `term_hash` 0.45×, `variant_sha1` 1.3–1.9×,
  `variant_hash` 1.5–2.1×. The variant digests' remaining cost is the variable-numbering map, which
  upstream does not pay — it overwrites each variable's cell in place, and interface terms cannot
  be marked.
* ✅ **Unification** (`=`, `\=`, `unify_with_occurs_check/2`, `?=`, `unifiable/3`, the `occurs_check`
  flag) — done 2026-10-03, SWI's design: bindings in a store with a trail, undone to a mark. Against
  swipl 10.1.16 on 8191-cell trees (`tools/bench.jl`): 2.4–5.5× swipl's time, no allocation. The
  first version linked every compound pair for cycle detection as upstream does and was 27–38×
  slower — the link is one pointer write upstream and an identity-map entry here — so only pairs
  reached through a binding are linked (DIVERGES in `do_unify`). The rest is the store itself: a
  `Dict` entry per binding where SWI writes a cell. The differential found an upstream
  defect (docs/upstream_reports.md #3; fixed upstream in `ac807ba`).
  ✅ retract/1, retractall/1 and clause/2 use it (2026-10-03): a mark per candidate clause, the
  answer's bindings live while the caller's sink runs, undone after it (in a `finally`: ≲ 0.1 µs).
  Variable keys: a caller owns those below 2^63 (`var_term` checks), the kernel takes its own from
  one process-wide counter. `clause/2` over 1000 facts: 0.55× swipl's time. Found on the way and
  fixed next: `nextClause!` allocated an `index_context` per call (upstream: the C stack); it now
  resets one scratch context in the local data and is gated allocation-free.
* **The canonical-encoding property** — the kernel's variant key of a term equals MORK's De Bruijn
  bytes for it. It arrives with variant canonicalisation (`unify`) and a PathMap extension.
* **Writing a Prolog flag** (`set_prolog_flag/2`, `create_prolog_flag/3`; pl-prologflag.c `set_flag_value`,
  `set_prolog_flag`, `keep_flag`, `check_oneof_flag`) — R2 F1b (gated with landing B: rows in test_set_flag_swipl.jl, test_prolog_flag_swipl.jl, mutants F1B and D1g). The Boolean flags are bits of
  the mask (`truePrologFlag`, `setPrologFlagMask!`, `clearPrologFlagMask!`); the five stand-in fields of the local data
  (`last_call_optimisation`, `portable_vmi`, `optimise`, `optimise_unify`, `character_escapes_unicode`) and the field of
  `determinism_error` are deleted, so the compiler, the VM and `write` read the flags as upstream does, and
  `determinism_error_flag` reads the table. The side effects of a flag whose subsystem has no kernel counterpart yet
  (debugger, threads, terminal, signals, tabling, the arithmetic flags, ~~the clause-indexing flags~~ (written since S13ED, `ci_set_flag`),
  `autoload`, `encoding`) are refused by name with `NotPortedError` at the write, after the
  type and `oneof` checks (design D4). Since CHEAPROWS4 `incomparable` is written (`setIncomparable`, src/os/pl-prologflag.jl) and since
  CHEAPROWS3 `theme` is (`setTheme`): both are off the refused list. A new engine starts from the database's mask while `set_flag_value` writes the
  calling engine's mask: the audit decides whether the database mask follows (design H5). Rows:
  `test/core_lang/test_set_flag_swipl.jl` (sf01-sf89 against swipl 10.1.19); mutants: `tools/mutants/F1B.py`.
* **Known-difference checklist item (R2 F1b `set_stack_limit`, pending a byte-exact limit): `stack_limit` not a multiple of 8.** The flag and
  `'$set_prolog_stack'(S, limit, Old, New)` now take a changed limit (`set_stack_limit!`, src/pl-setup.jl; pl-setup.c:1946: a limit below the
  stacks in use is tried after `trimStacks`, else `permission_error(limit, stacks, Limit)`). swipl keeps the exact byte count; the kernel's
  field `stacks_limit` counts whole words, so the value is rounded DOWN (`set_prolog_flag(stack_limit, 2000001)` reads back 2000001 in
  swipl 10.1.20, 2000000 here). Pinned with swipl's answer in a comment as `_QX_KERNEL_DIFF["t_sl19"]` in test/core_lang/test_q10_swipl.jl;
  rows th04 and sl01-sl20 of that file pin the rest (Q10-33's `trim_stacks` proof is th04).

## LB3 — `src/pl-qlf.jl`, the C boot loop (R2 loader_boot, audit D-0272/D-0273)

What LB3 adds (pl-qlf.c, os/pl-file.c, pl-init.c; written edit-only, nothing compiled when this was written):

- **The loop that compiles a source file as the boot does** (`compileFile`, pl-qlf.c:4691-4780): `pl_see` the file, read terms under
  `ld.read_source`, run a `:- Goal` directive through `directiveClause` + `callProlog`, assert every other term with `assert_term!` at the
  END of its predicate (`addClauseWic`), `pl_seen` at the end. A directive that fails is collected as `File:Line: directive failed`,
  a syntax error is skipped, a file that cannot be opened is `Failed to open <path>` and a false return. `'$:-'` terms are told from clauses
  by `directiveClause` and run in `user`. `compileFileList` (:4783-4820) compiles each file up to the argument `-c` in system mode with
  `autoload` off, restores both, then calls `user:'$load_additional_boot_files'/0` with `PL_Q_DEBUG`.
- **Conditional compilation** (`:- if`, `:- elif`, `:- else`, `:- endif` in a boot file): `condc` holds a stack of `iftrue` levels
  (`IF_TRUE`, `IF_FALSE`, `IF_ELSE_FALSE`), `MAX_IFDEF_NEST` = 3, `update_conditional_compilation` answers whether the directive was a
  conditional one. `elif` is NOT a conditional in this loop: it runs as a directive in `user`. A nest past the bound and an `endif` at
  the file's own level end the boot by a Julia `error` (upstream: `fatalError`).
- **The boot entry `boot_from_source!`** is an ORIGINAL name: pl-init.c has no function of its own for the `GD->bootsession` branch of
  `PL_initialise`. System mode, `gd.bootsession` on, `compileFileList`, the flag off, the style checks of every later load, user mode.
  DIVERGES (representation, LD2): no state file, so `qlfStartFile`, `qlfEndPart` and `addDirectiveWic` are `true` bodies and the clauses
  are asserted at once; `PL_halt`, `$boot_message` and the resource database (`SopenZIP`) are left out.
- **`PL_predicates_from_wic`: 22 entries**, registered after `read` and before `file` (pl-ext.c:518-522), in `_PRED_TABLES` and
  `_FOREIGN_VA`. EIGHT take the no-state branch: `'$qlf_start_module'/1`, `'$qlf_start_sub_module'/1`, `'$qlf_start_file'/1`,
  `'$qlf_end_part'/0`, `'$add_directive_wic'/1` (transparent), `'$qlf_assert_clause'/2`, `'$import_wic'/3` succeed; `'$qlf_include'/5`
  checks its five arguments and FAILS. The other 14 are refused by name (`NotPortedError`, step LB4): the readers and writers of the state file.
  `'$import_wic'/3` is the eighth shell (audit flag Q1): init.pl calls it in boot mode through `'$ifcompiling'`.
- **The input context** (os/pl-file.c:1584-1619, :4447-4501): `push_input_context` / `pop_input_context` on `ld.input_context_stack`
  save and restore the source file, the line and the current input stream; `pl_see` / `pl_seen` use them. Two pieces are left out:
  `findStreamFromFile` and the `IO_SEE` flag (see/1 is not registered, so no stream can carry it).
- **Seams still to re-point:** `AbsoluteFile` / `LastModifiedFile` are Julia's `abspath` / `stat` (LB2b ports pl-os.c). `fatalError` is a
  Julia exception. compileFile's syntax-error `continue` and the `eof` `break` leave a foreign frame open, as upstream; an `addClauseWic`
  failure leaves `assert_term!`'s exception pending, as upstream. LB4 checks the stacks after the boot (H11).
- **Pinned by** test/files/test_qlf_swipl.jl: the loadable program against swipl 10.1.19's answers (generator and pins in
  evidence/LB3/ql/), plus white-box rows (prefix `_ql_`); every row that depends on the kernel carries `UNVERIFIED on the kernel: gate decides`.
  Mutants: tools/mutants/LB3C.py (54).

## P1 — term inspection: `arg/3`, `compound_name_arity/3`, `compound_name_arguments/3`, `subsumes_term/2`, `'$factorize_term'/3`, `'$term_size'/3`, `term_singletons/2`, `'$term_multitons'/2`, `is_most_general_term/1` (R2 boot C predicates, audit D-0306 items 2-3)

Pin: swipl-devel cbf4e1896275, `src/pl-prims.c`. Nine `PRED_IMPL`s, all in `src/pl-prims.jl` and registered in `PL_predicates_from_prims`
(`_PRED_TABLES`, `_FOREIGN_VA`). The boot calls every one of them (13 boot files call `arg/3`, 9 each `compound_name_arity/3` and
`compound_name_arguments/3`; the others dwim, init, syspred, expand, toplevel, topvars, tabling).

| predicate | upstream (pl-prims.c) | Julia |
|---|---|---|
| `arg/3` (nondeterministic, ISO) | :2704 + `get_arg_integer_ex` :2655 | `pl_arg3_va`, `get_arg_integer_ex` |
| `compound_name_arity/3` | :2508 | `pl_compound_name_arity3_va` |
| `compound_name_arguments/3` | :3161 | `pl_compound_name_arguments3_va` |
| `subsumes_term/2` (ISO) | :3954 `subsumes` | `pl_subsumes_term2_va`, `subsumes_cells` |
| `'$factorize_term'/3` | :1485 | `pl_factorize_term3_va` over `PL_factorize_term` |
| `'$term_size'/3` | :993 | `pl_term_size3_va`, `term_size_cells`, `_indirect_cells`, `_limbs64` |
| `term_singletons/2`, `'$term_multitons'/2` | :3741, :3752 | `pl_term_singletons2_va`, `pl_term_multitons2_va` |
| `is_most_general_term/1` | :3850 | `pl_is_most_general_term1_va`, `is_most_general_term_cells`, `_tv_marked`, `_tv_mark!` |

- **`term_variables()` gained a dispatch line.** `TV_SINGLETON` and `TV_SHARED` select `term_variables_loop_first_cells` and
  `term_variables_to_termv_first_cells` (the FIRST marks of upstream's `term_variables_loop` are a local `Set{Int}` of cell positions; no
  field of `PL_local_data` changed). Every caller of `term_variables/2,3` and `term_attvars/2` passes through the dispatch; their tests are
  the mutants' targets (tools/mutants/P1.py).
- **`arg/3` in a clause body** compiles to the inline `B_ARG_CF`/`B_ARG_VF` forms since ARGINL (`compileBodyArg3`, src/pl-comp.jl; the
  block below); the predicate here is the callable form (`call(arg, ...)`, `maplist(arg(N), ...)`), as upstream's pl-prims.c is next to
  pl-comp.c's, and the slow route of the inline form calls it.
- **DIVERGES (1, representation):** `'$term_size'/3` computes the cells of a number or a string from the value-table entry
  (`_indirect_cells`; GMP limbs by `_limbs64`), calibrated on swipl 10.1.19; the kernel keeps no indirect on the global stack.
- **DIVERGES (2):** `term_variables_to_termv_first_cells` FAILS when the count exceeds `maxcount`, where upstream filters a reference it
  never made. Reached only by `'$term_multitons'/2` with a proper list shorter than the variables as second argument (no row reaches it).
- **DIVERGES (3):** `compound_name_arity/3` and `compound_name_arguments/3` on a `$expr/n` compound answer the name `$expr` and all
  children, as `PL_get_name_arity` does here (a kernel-only testset in the rows file).
- **DIVERGES (4):** `arg/3` sets no GC or shift flags (the kernel has no stack shift on this path).
- **Left out, as in the existing walks:** the retries after `TV_NOSPACE`, `TV_EINTR`, `TV_NOMEM`, and signals in the walks.
- **Moved to R3** (no call in boot/*.pl at the pin): `nonground/2`, `functor/4`, `$filled_array/4`, `term_factorized/3,4`. The setarg family
  is the SETARG step.
- **Pinned by** test/core_lang/test_p1_swipl.jl: rows p001-p176 against swipl 10.1.19 (generator and pins in evidence/P1/), plus a
  kernel-only `$expr/n` testset. Mutants: tools/mutants/P1.py.

## ARGINL — `arg/3` inline in a clause body: `B_ARG_CF`, `B_ARG_VF` (R2, edit-only: nothing was compiled when this was written; the gate decides)

Pin: swipl-devel cbf4e1896275. Files: `src/pl-comp.jl` (pl-comp.c `compileBodyArg3`, `decompileBodyNoShift`'s `B_ARG_CF`/`B_ARG_VF` case),
`src/pl-wam.jl` (pl-vmi.c:1537-1598 `B_ARG_CF`, `arg3_fast`, `arg3_slow`, `B_ARG_VF`), `src/pl-gc.jl` (pl-gc.c
`clearUninitialisedVarsFrame`'s case), `src/pl-global.jl` and `src/pl-ext.jl` (`GD->procedures.arg3`, the field `procedures_arg3`).

- **Ported:** `arg(Int, Var, FirstVar)` compiles to `B_ARG_CF` and `arg(Var, Var, FirstVar)` to `B_ARG_VF` (compound and index already
  seen, result a first occurrence; a different shape compiles as a call). The run loop links the argument into the first variable's slot
  when the compound is a compound, the flag `vmi_builtin` is true and the index is in `1..arity`; every other case calls `arg/3` through
  `procedures_arg3` with the three slots as its arguments. The decompiler reads both back as `arg/3`; the garbage-collection walk clears
  the third operand as a first variable. The code of ten cells (ab1-ab10 of test/compile/test_body_code_swipl.jl) is compared whole with
  swipl's.
- **DIVERGES (1, representation):** the integer operand of `B_ARG_CF` is the integer itself as a signed code (`(scode)PC[-3]`, as
  `A_ADD_FC`'s); a negative index, zero or one past the arity fails the range test and takes the slow route, a call of `arg/3`.
- **DIVERGES (2, representation):** upstream's `isVar(*aterm)` followed by `globaliseVar` has no counterpart: a slot is never an unbound
  variable (decision 2), a variable dereferences to a cell that is no compound, and the slow route raises the instantiation error as
  upstream's. `B_ARG_VF` hands on the index slot whether or not it holds a tagged integer (upstream hands its dereferenced cell: the same
  word). `arg3_fast` and `arg3_slow` are helper labels of the run loop.
- **Pinned by** test/core_lang/test_arg_body_swipl.jl (177 rows against swipl 10.1.19: `g_*` run the clauses, `o_*` the same goals with
  `vmi_builtin` false, `rb_*` read the clauses back, `inf_*` count the inference the inline form saves, `g_dg*` run `arg/3` as the goal
  of `$/1`; generator and pins in evidence/ARGINL/). Mutants: tools/mutants/ARGINL.py (27).

## P2 — pl-prims.c text predicates: `atomic_list_concat/2,3`, `atomics_to_string/2,3`, `sub_atom/5` (R2, audit D-0306 item 2)

What P2 adds (edit-only: nothing was compiled when this was written; the gate decides). The predicates boot/init.pl builds its
paths with (`atomic_list_concat/2,3`, `sub_atom/5`) and boot/messages.pl its message prefixes with (`atomics_to_string/2`):

- **`atomic_list_concat/2,3` and `atomics_to_string/2,3`** (src/pl-prims.jl `atomic_list_concat`, `split_atom`; four `pl_*_va`
  wrappers): one body, `ret_type` `PL_ATOM` or `PL_STRING`. The join takes each element's `PL_get_text` (`CVT_ATOMIC`) and puts
  the separator between them; upstream's `tmp_buffer` with its encoding promotion is a vector of canonical texts joined by
  `PL_concat_text` (representation only). The atom version keeps the historical mode (-,+,+): an unbound element with a
  separator turns the call into a split of the atom at the (non-empty) separator (`split_atom`, pieces made atoms). Errors as
  upstream: `type_error(text, Elem)`, `type_error(text, Sep)`, `type_error(list, Tail)`, `domain_error(non_empty_atom, Sep)`,
  and `lengthList(l, true)` at the 100th element (a long partial list is refused where a short one is split).
- **`sub_atom/5`** (`pl_sub_atom5_va`): pl-ext.c's `FRG("sub_atom", 5, pl_sub_atom, NDET|ISO)`; the body is T2's `sub_text`
  with `PL_ATOM`, the one `sub_string/5` shares.
- **Registration**: the five entries sit in `PL_predicates_from_strings` beside `sub_string/5` (as T2 placed `string_length/2`),
  so the dispatch indices of the earlier tables stay as they were.
- **Left to R3** (the boot never calls them): `$filled_array/4`, `$is_char/1`, `$is_char_code/1`, `$is_char_list/2`,
  `$is_code_list/2`, `$seek_list/4`, `$unbind_template/1`, `collation_key/2`, `sub_atom_icasechk/3`.

Tests: test/core_lang/test_p2_swipl.jl (rows p01-p70; pins from swipl 10.1.19, two byte-identical runs; generator
evidence/P2/gen_rows.py). Mutants: tools/mutants/P2.py.

**P2b** (lane F relay F6, edit-only, UNTESTED: nothing was compiled): the two predicates of the P2 owner rows that the list above left to R3.

- **`'$seek_list'/4`** (src/pl-prims.jl `pl_seek_list4_va`): skips up to `Count` cells of `List` on the cells' locations (as `skip_list_cells`);
  `RestCount` is the count left, `Rest` the dereferenced tail. DIVERGES: upstream's `PL_handle_signals()` at every 1024th cell has no twin.
- **`sub_atom_icasechk/3`** (`pl_sub_atom_icasechk3_va`, `_icasechk_search`, `_c_char`, `_pl_tolower`): the narrow loop (both texts ISO Latin-1,
  upstream's `char *` pair) compares with swipl's `toLower(c) = c + 'a' - 'A'` for EVERY character on SIGNED bytes (so a needle `@` matches a
  haystack space and a needle NUL the byte 0xE0: rows q08, q17, q35); the wide loop (`pl_wchar_t *`) lowers with `PL_tolower` (Julia's
  `lowercase(::Char)` stands in for src/pl-umap.c's table). A text that is not Latin-1 or no text at all goes to the wide loop, which raises as upstream.
- Registered in `PL_predicates_from_prims` beside `'$skip_list'/3`; the two owner rows left docs/r2_owners.tsv.

Tests: test/core_lang/test_p2b_swipl.jl (rows q01-q37 and q40-q59; pins from swipl 10.1.19, two byte-identical runs; generator
evidence/F6/gen_p2b.py). Mutants: tools/mutants/P2B.py (29). The generated R2 table above regenerates at the gate.

## ZIP1 — pl-zip.c: the zip predicates as the pin answers a non-zipper, named refusals at the first minizip call (R2; lane F relay ZIP1b, edit-only, UNTESTED: nothing was compiled)

pl-zip.c @ 18168e62 (1495 lines) drives minizip (a zip reader and writer over zlib's deflate) behind ten predicates. The kernel has no
zip library and no deflate on the day ZIP1 was written, so no zipper could be made; since S13Y minizip's writer and reader are ported (src/minizip/) and
`zip_open_stream/3` makes a zipper. src/pl-zip.jl keeps what runs BEFORE the first minizip call and refuses by name there.

- **The ten predicates** (`PL_predicates_from_zip`, registered beside the profiler table in src/pl-ext.jl): `zip_open_stream/3`, `zip_clone/2`,
  `zip_close_/2`, `zip_lock/1`, `zip_unlock/1`, `zipper_open_new_file_in_zip/4`, `zipper_goto/2`, `zipper_open_current/3`, `zip_file_info_/3`,
  `'$rc_handle'/1`. Six carry an owner row of the boot scan (docs/r2_owners.tsv); the other four are not called by a boot file.
- **`get_zipper`**: a term is a zipper only as a blob of the `zipper` type whose payload is a number in `gd.zippers` (S13Y: `zipper_of_word`; the 3-argument
  `unify_zipper` puts a new zipper there); any other term raises `type_error(zipper, T)` (the instantiation error for an unbound one). `zip_clone`,
  `zip_close_`, `zip_lock`, `zip_unlock`, `zipper_goto` and `zip_file_info_` give the pin's answer for a non-zipper argument (differential rows `t*`); for a
  real zipper (rows `kz*`, S13AA) the code after the call is the named refusal.
- **Options before the archive**: `zip_open_stream/3` reads `close_parent(Bool)` and the stream (`term_stream_handle`, `SH_ERRORS`), then
  opens `zipOpen2_64` (an output stream) or `unzOpen2_64` over `ZStreamSource` and answers the zipper (S13Y; rows `kw*`); `zipper_open_current/3` reads type, encoding, bom, release, reposition,
  checks encoding and type, reads the zipper, then refuses at `unzOpenCurrentFile`.
- **DIVERGES** (the header of src/pl-zip.jl): (1) `struct zipper end` is constructed by nothing; (2) `zipper_open_new_file_in_zip/4` refuses at entry,
  its options `extra`, `comment` (`OPT_STRING`) and `time` (`OPT_DOUBLE`) are types `PL_scan_options` does not read; (3) `'$rc_handle'/1` fails, the
  kernel opens no resource database (`GD->resources.DB` has no twin); the pin's swipl answers a zipper blob (its boot zip), so the row is
  kernel-only; (4) the stream is read without `PL_get_stream`'s lock.
- **Named refusals** (11 sites since S13Y, rows `refusal:src/pl-zip.jl::...` of docs/r2_owners.tsv, owner ZIP1): the ten predicates above except
  `'$rc_handle'/1` and `zip_open_stream/3`, `zip_open_archive`, `zip_open_archive_mem`, `SopenZIP`.
- **Ported**: `rc_strerror`, `zip_open_stream_options`, `zipopen3_options`, the RC_* flags of pl-zip.h. **Left out** as unreachable without a
  zipper (pl-zip.c line ranges): the lock and state machine `zown` ... `zrelease` (102-224), the minizip file functions (235-449), the blob hooks
  (452-555), `unify_zipper`, the entry streams (732-840), `zset_time`/`zget_time` (842-875), the mapping `map_file`/`unmap_file` (1207-1322),
  `zip_close_archive`, `zipper_file`, `initZip`.

Tests: test/core_lang/test_zip1_swipl.jl (differential rows `t*` against the pin's swipl, two byte-identical runs; kernel-only rows `k*`;
refusal rows `kr*` and `kz*`; zipper-making rows `kw*`). Mutants: tools/mutants/ZIP1.py (256 rows), tools/mutants/ZIP1D.py (the registry). The generated R2 table above regenerates at the gate.

## RD1 — pl-read.c's stream readers: `read_term/2,3`, `read/1,2`, `$raw_read/1,2`, `$is_named_var/1` (R2)

What RD1 registers (edit-only when written: nothing was compiled; the gate decides). The predicates that read a term from a
stream, over the reader R1 built (`read_term_from_stream`); the pin tree is swipl-devel cbf4e189 (10.1.19):

* **Ported (C)**, pl-read.c @ cbf4e189: `read_term` as `read_term/3` (`pl_read_term3_va`, `PRED_IMPL` with `PL_FA_ISO`, pl-read.c:7108-7124,
  table entry 7444) and `read_term/2` (`pl_read_term2_va`, input from `getTextInputStream(ld, 0)`, pl-read.c:7129-7145, table 7445);
  `is_named_var` as `$is_named_var/1` (`pl_is_named_var1_va` over `atom_is_named_var`, pl-read.c:537-545, table 7451);
  `pl_read` and `pl_read2` as `read/1,2` (pl-read.c:6738-6741 and 6713-6736; pl-ext.c:116 and 175, `ISO`); `pl_raw_read` and
  `pl_raw_read2` as `$raw_read/1,2` (pl-read.c:6708-6710 and 6652-6706; pl-ext.c:117-118). The four `FRG` entries sit in
  `foreigns` of src/pl-ext.jl in pl-ext.c's order; `PL_predicates_from_read` holds `read_term/3`, `read_term/2` and `$is_named_var/1`
  beside the entries R1 registered, in pl-read.c's table order (7443-7456).
* **DIVERGES:** no stream locks (`Slock`/`Sunlock`) and no `free_read_data`; `$raw_read` makes its atom from the buffer's bytes as
  `_text_term` does (UTF-8 text), and the buffer is not written (`*top = EOS`): the text is the slice up to `top`; the stream argument
  of a syntax error on an `open_string/2` stream keeps `unify_location`'s refusal (below), as the reader had it since R1.
* **Rows:** test/core_text/test_read_stream_swipl.jl, 207 rows over string and file streams (pins from swipl 10.1.19, two
  byte-identical runs; generator and pins in evidence/RD1/), 16 of them KNOWN (the kernel's answer read from the source, to be
  settled by the gate's first run). Mutants: tools/mutants/RD1c.py, 33 mutants (21 over the wrappers, 12 over the blob option), 2 declared equivalent (the two
  `PL_FA_ISO` flag mutants; read, not run). test/core_text/test_io.jl carries the upstream `no_protocol_in` unit
  (`read_term/3` on the `protocol` alias: `existence_error(stream, protocol)`).
* **DEFERRED, each with its reason (none dropped):**
  * `char_conversion/2` and `current_char_conversion/2` (pl-read.c:552-620, `FRG` at pl-ext.c:120-121): upstream keeps a static
    257-entry table that `init_read_data` hands to the reader when the flag `char_conversion` is true (pl-read.c:851-854, 1430-1433).
    **Since the S12 stack (src/pl-read.jl `initCharConversion`, `pl_char_conversion`, `pl_current_char_conversion`):** the table is
    `GD->char_conversion_table` and the two predicates read and write it; the reader still does no conversion in `getchr__` (`read_data`
    has no table), so the table is stored and never consulted.
  * `$qq_open/2` (pl-read.c:2425-2468, `O_QUASIQUOTATIONS`): **since the S12 stack** written as `pl_qq_open2_va` (src/pl-read.jl), over the
    quasi-quotation reader of the same stack (`get_quasi_quotation`, `parse_quasi_quotations`, `read_qq_start`, `read_qq_resume`; handle `read_data.qq_id`).
  * `$code_class/2` (pl-read.c:7402, in the table at 7451): not in the sizing's RD1 list; library/prolog_colour.pl is its one
    caller. Deferred to the library step.
  * The `unify_location` refusal (src/pl-read.jl:1087, the reader's refusal exception, "a stream's location, `stream(S, L, LP, C)`"): a syntax
    error on a stream with no file name that is no string stream. The stream table exists since S1, so the branch can be written;
    it is the reader's internals, so it waits for a step of its own (question to the audit, flag 4 of evidence/RD1/handoff.md).
    Rows over `open_string/2` streams that end in a syntax error hit it and are the KNOWN ones.
  * The read_term options the reader refuses: `comments`, `var_prefix`, `quasi_quotations` and `unicode_atoms`
    (the refusal exception in `read_term_from_stream`, existing since R1; rows rt300-rt302 and rt304 pin the refusal). Each waits for the
    reader feature behind it (comment collection, the variable-prefix flag, quasi-quotations, Unicode atoms). (`quasi_quotations`: the option is read
    on the S12 stack (`rd.quasi_quotations`, src/pl-read.jl; see `$qq_open/2` above), so a refusal row for it is the gate's to re-pin.)
* **RD1b, the `blob(Mode)` read option (pl-read.c:669-677, 3605-3670, 3905-3921, 5940-6010, 6771-6790, 6801, 6988; the
  option the toplevel passes, toplevel.pl:1327 and history.pl:80):** ported as upstream has it in `read_term/2,3` and `read_clause/3`:
  `atom_to_blob_mode_ex` takes `error`, `dead` and `resolve` (`rd.blobs`, one new field of `read_data`) and raises
  `domain_error(blob, Atom)` for another atom; the tokeniser claims `<type>(` (`blob_syntax_available`, `blob_name_char`,
  `scan_blob_name`) only in `dead` and `resolve` mode, where an operator is not expected and `<` is no prefix operator of the module.
  **Since BLOB-READ-1 and BLOB-READ-2 (swipl-devel 18168e62):** a claimed `<type>(` is read as a dead blob: `read_blob_start`, `read_blob_arg`,
  `read_blob_resume` and `read_blob_end` as upstream's (the arguments are read as terms and dropped from the term stack, the buffer
  text from the `<` to after the `)` is kept), `newDeadBlob` makes a new atom of the `unavailable` blob type (flags 0: not text, not
  unique; the text is the atom's name bytes), `blob/2` answers the type the text names (`deadBlobType`), `writeAtom` writes the text
  by code points (`write_unavailable`), `-(From, To)` is the subterm position. With `blob(resolve)`, `newDeadBlob` first asks `lookupLiveBlob`
  (`scanLiveBlobs`, src/pl-write.jl: the live blob that writes as the text, found by the address in the text or by the type name; ambiguity falls
  back to a dead blob). New fields: `read_data.blob_start`, `pframe` `blob_start`, `blob_argv0`, `blob_name`, `blob_pos_start`. Rows rt320 and rt321
  are cases now; test_blob_dead_swipl.jl holds the dead rows of test_blob.pl, the `blob_resolve` rows and the white-box rows.
  **DIVERGES, named (paths to close):** (1) `compare/3` and the standard order of two dead blobs go by creation handle
  (`compareAtomsBlob`), upstream's `compare_unavailable` by text, then length, then address: the term interface has no atom-table
  link (D-0200); rows bd90 and bd91 pin both answers; close: that link. (2) No atom lock (`rd->locked`, `unlock`): the kernel has no
  atom GC; close: an atom GC. (3) The address a kernel blob writes is its atom word, `<type>(0x<word>)`, not a C address (the zipper rows wait for ZIP1).
  Text with no `<type>(` reads as upstream's in every mode (the toplevel's `blob(resolve)` reads), rows rt303 and rt305-rt319 pin this.
* **Tier 3:** no Tier-1 file changed and no enum, so no `_enum_hash` entry and no allocation pins (RD1b adds the field `blobs` to
  `read_data`); the manifest gets eleven entries (test/static_analysis_manifest.jl). No battery.
* **RD2a, the comments collector, `eof_action(error)`, `var_prefix` and the comment hook (pl-read.c at 18168e62: `add_comment` 1626-1661,
  `raw_read2` 1664-1864, `callCommentHook` 6827-6862, `read_clause` 6871-6954, `read_term_from_stream` 7017-7120; edit-only, the gate
  decides):** `comments(C)` of `read_term/2,3` and `read_clause/3` collects each block comment and each run of `%` lines as one
  `Pos-String` (`-`-String without a position); reading past the end of a stream whose `eof_action` is `error` raises
  `permission_error(input, past_end_of_stream, Stream)`; `var_prefix(P)` is honoured (after the module, as upstream);
  `read_clause/3` calls `prolog:comment_hook(Comments, TermPos, Term, VarNames)` when it has clauses (`process_comment`, default true then).
  **DIVERGES:** the comment text is a byte vector where upstream uses a `tmp_buffer`; the hook procedure is looked up at each `read_clause`
  call (upstream caches it) and given `P_MULTIFILE` there, which boot/init.pl does (`:- multifile prolog:comment_hook/4`; no boot file here);
  `callCommentHook` discards its foreign frame also when the term references could not be made; a syntax error retried by `read_clause`
  with a hook defined: swipl 10.1.20 FAILS the read (observed on `% c\nf(a b).\n% d\ng(_).`, cause not traced), the kernel resets
  `tpos` at each retry and goes on. **Still refused, owners unchanged:** a blob `<type>(...)` (PF_BLOB), quasi-quotations, read_term's
  `quasi_quotations` option (RD2), `unicode_atoms` of `read_clause`/`read_term` (ENC1). New helpers `add_comment`, `callCommentHook`
  (manifest entries added). Rows: test/core_text/test_read_comments_swipl.jl (new, pinned from swipl 10.1.20); rt300 and rt301 of
  test_read_stream_swipl.jl moved from the known rows to the cases. The generated R2 status block (the RD2 row, line ~2103) is
  regenerated with `tools/r2_status.jl` at the gate, never by hand.

## HALT1 — `halt/1`, `abort/0`, `PL_halt`, `PL_cleanup` (R2, pl-fli.c, pl-init.c, pl-setup.c, pl-pro.c, pl-wam.c at swipl-devel cbf4e189; edit-only: nothing was compiled when this was written, the gate decides)

### pl-init.c (NEW src/pl-init.jl, `# allow-new-artifact: pl-init.c mirror`)

What HALT1 adds, in upstream's files: `halt/1` (pl-prims.c, `pl_halt1_va`, the last entry of the table); `abort/0` (pl-pro.c, `pl_abort0_va`,
`abortProlog`, `raise_halt_exception`; the first 0-arity `PL_FA_VARARGS` entry); `handles_unwind` (pl-wam.c: the query chain tested for
`PL_Q_EXCEPT_HALT`); `haltProlog`, `PL_halt`, `PL_abort_process` (pl-fli.c); `signal_index`, `PL_get_signum_ex` (pl-setup.c, the signal
names `halt/1` accepts: `halt(term)`, `halt('SIGusr1')`, status `128 + signal`); `PL_cleanup` and `MAX_HALT_CANCELLED` (pl-init.c, new file).
`halt(Status)` raises `unwind(halt(Status))` where the query handles it (`PL_Q_EXCEPT_HALT`), else it runs `PL_halt`: the clean-up, which
`cancel_halt/1` may veto up to 10 times, then the process exit.

### DIVERGES (HALT1; each needs a D-entry before it is relied on)

- **The exit seam (a).** Upstream's `exit(status)` and the C process-abort call are `_halt_exit!(gd, status)` (src/pl-global.jl): `gd.halt_exit::Bool` (true:
  the real `exit(status)`) and `gd.halt_exited::Vector{Int}` (false: the raw status, flags included, is recorded). With the seam off `PL_halt`
  RETURNS false, where upstream never returns; a test that embeds the kernel sets `gd.halt_exit = false` and can halt again (`PL_halt` returns
  `halt_cleaning` to `CLN_NORMAL`). A `Bool` and a vector, not a function field: an abstractly typed field fails test_type_discipline.jl.
- **`PL_cleanup` is reduced (b).** No foreign hook lists (`run_on_halt`: the kernel has none), no `exitPrologThreads`, no `qlfCleanup`,
  no `unload_all_foreign_libraries`, no `cleanupSignals`, no memory reclaim, no debug-mode switch, no `emptyStacks`; `RemoveTemporaryFiles` runs
  after `CLN_DATA` (W12-TMPFILES);
  `dieIO` is the flush of `user_output` and `user_error`. `query_loop(ATOM_dollar_run_at_halt, false)` is the query
  `system:'$run_at_halt'/0` (`PL_Q_NORMAL|PL_Q_EXCEPT_HALT`), once, run only where the loader defined it; an exception from it counts as
  "did not cancel". The `CLN_*` stages are `Int` constants (d), passed in upstream's order; the state stays `CLN_DATA` on return, as upstream.
- **One thread (c).** The `O_PLMT` forwarding branch of `PL_halt` (a halt from another thread) is never taken; `halt_thread` is 1.
- **A Linux-only signal table (e).** `SIGNAMES` holds the Linux numbers (32 entries, plus `sys` and `winch`, which swipl 10.1.19 on Linux has);
  no `emt` or `info` (swipl: `domain_error(signal, ...)`), no `PLSIG_*` flags, no `prolog:gc` entries. `halt(31)` and `halt(32)` as integers
  are plain statuses; only an atom is range-checked.
- **Left to the toplevel step (f).** `query_loop`, `halt_from_exception` and `restore_after_exception` are left out: until the toplevel step
  an uncaught `unwind(halt(N))` is not turned into the process exit status for a query opened by `PL_open_query` with `PL_Q_EXCEPT_HALT`; only
  the seam path (a query without that flag) exits.
- **`abortProlog` (g)** has no trace/debug switches, no discard of pending input and no `O_MAINTENANCE` backtrace; it raises
  `unwind(abort)`. **`PL_abort_process` (h)** ends through the seam with status `128 + 6`, not through a signal.

Tier 1 files touched: src/pl-wam.jl (`handles_unwind`) and src/pl-global.jl (the struct): the alloc pins x3 at the gate.

Tests: test/core_lang/test_halt_swipl.jl (eight testsets against swipl 10.1.19, one process per live row; the catch/cleanup rows and the
`at_halt` rows are gated and print a SKIP note where the loader is absent). Mutants: tools/mutants/HF1.py (the HALT1 part: 39, F9 declared equivalent).

## F1c — the `debug` flag setter and the build flags `shared_object_extension`, `version_git`, `libswipl` (R2, audit D-0370 item 5, edit-only: nothing was compiled when this was written; the gate decides)

UPSTREAM: swipl-devel cbf4e1896275 — os/pl-prologflag.c (`set_flag_value`, `unify_prolog_flag_value`, `initPrologFlags`, `set_libswipl`),
pl-trace.c (`debugmode`, `tracemode`), pl-incl.h (`setPrologRunMode`, `clearPrologRunMode`, `RUN_MODE_NORMAL`), pl-version.c (`setGITVersion`).
F1b refused `debug` and `debugger_show_context` by name (design D4); F1c follows upstream (D-0370 item 5).

- **The setter** (src/os/pl-prologflag.jl `set_flag_value`, pl-prologflag.c:1317-1326): `debug` true calls `debugmode(ld, true, nothing, DBG_ALL)`;
  false calls `tracemode(ld, false, nothing) && debugmode(ld, false, nothing, 0)`; `rval` is their answer. `debugger_show_context` stores
  `ld.debugstatus_showContext`. The read side (`unify_prolog_flag_value`, :2113-2116) answers the engine's field, not the table's value,
  as upstream. `1`/`0` and `on`/`off` are accepted (the bool reader's).
- **`debugmode` and `tracemode`** (src/pl-trace.jl, pl-trace.c:2223-2275, :2133-2158): the debugger status of the engine is four fields
  appended at the END of `PL_local_data` (`debugstatus_skiplevel`, `debugstatus_tracing`, `debugstatus_debugging`,
  `debugstatus_showContext`; initial values as `resetTracer`, pl-trace.c:1882-1892): a struct change, so a Tier 1 gate (alloc pins x3, type
  discipline, a cold daemon compile). While the debug mode is on `RUN_MODE_NORMAL` (the `PLFLAG_LASTCALL` and `PLFLAG_VMI_BUILTIN` bits of
  `ld.prolog_flag_mask`) is cleared and `skiplevel` is `SKIP_VERY_DEEP`; off, or `debug` false while already off (pl-trace.c:2253
  `else if (!doit)`), sets the bits again whatever the table's `last_call_optimisation` says. A change sends the `silent` message
  `debug_mode(Bool)` (`trace_mode(Bool)` for the trace mode) through `printMessage`: the kernel keeps them in `ld.messages` until boot/messages.pl
  runs, so a toplevel that sets `debug` on every query grows that list.
- **The build flags** (`initPrologFlags!`): `shared_object_extension` = `so` (read-only, pl-prologflag.c:2595), `version_git` =
  `10.1.19-1-gcbf4e189` (read-only; `git describe --match V*` of the pin, the V cut, pl-version.c:44), `libswipl` (pl-prologflag.c:2470-2493).
  `xref` has no definition in upstream's C (boot/init.pl creates it): left to the loader.
- **DIVERGES (owner DBG1, each in a comment at its site)**: `have_space_for_debugging` and `enlargeMinFreeStacks` (pl-trace.c:2163-2204,
  :2236-2241: the kernel's stacks grow by doubling); `qf->debugSave = true` for `DBG_ALL` (:2246-2249: the query frame has no slot;
  `PL_Q_NODEBUG` is deferred as well); `validUserStreams` (:2269); `LD->trace.find->searching = false` in `tracemode` (no `LD->trace`).
  The run loop still treats `debugstatus.debugging` as never set where it would push a `CHP_DEBUG` choice point at `UNKNOWN_FAIL` and at the
  frame's entry: src/pl-wam.jl:3252, :3763, :4545, :4610. With `debug` true the kernel therefore differs from upstream there (a missing
  `CHP_DEBUG` record: the choice-point walks that step over it have nothing to step over). DBG1 closes it.
- **Not touched**: `tty_control` and `debug_on_interrupt` stay refused by name (the terminal, signals).
- **Known-difference checklist item (F1c, pending F8): `libswipl`**. swipl 10.1.19's flag is read-only and holds the path of the loaded library
  (`dladdr`, pl-prologflag.c:2483-2488, `FF_READONLY`); the kernel loads no library, so the `LIBPL_PATH` fallback (:2491-2493, `FT_ATOM`,
  WRITABLE) answers `<pkgdir>/lib/libswipl.so`. The access differs (`read` there, `write` here) and the value is machine-dependent: the rows
  compare only the suffix, the last testset of test/core_lang/test_debug_flag_swipl.jl pins the access with swipl's answer in a comment.
  `version_git` rows compare the prefix `10.1.19` only (the installed oracle was built from 10.1.19-9-ge0323664, the pin is 10.1.19-1-gcbf4e189);
  the kernel's exact value is pinned white-box.

Tests: test/core_lang/test_debug_flag_swipl.jl (rows db01-db35 from swipl 10.1.19, two byte-identical runs, generator evidence/F1C/gen_rows.py;
a white-box testset for the debugger fields, the messages, the run-mode bits, `libswipl`'s access and the exact `version_git`);
test_set_flag_swipl.jl, test_push_flag_swipl.jl and test_prolog_flag_swipl.jl lost their refusal rows and pinned-only entries for the five
names. Mutants: tools/mutants/HF1.py (the F1c part: 35, four declared equivalent).

## BOOTPRED3 — five boot-load-path predicates no step owned (R2, audit D-0354 ruling 2)

What BOOTPRED3 adds (swipl-devel pin `cbf4e1896275`, oracle swipl 10.1.19; written edit-only, the rows run on the kernel at the gate):

- **`'$memberchk'(?Elem, ?List, -Tail)`** (`pl_memberchk3_va`, src/pl-list.jl, pl-list.c:109-152; table `PL_predicates_from_list`): memberchk/2's C
  part (boot/init.pl). `Tail` is `[]` when `Elem` was found, else the open tail of a partial `List`; a non-list is `type_error(list, Tail)`.
  The signal check at every 10000th cell is left out (no signal queue); the stack-use check beside it is kept (row bp3m16, 12000 cells).
- **`'$inc_message_count'(+Level)`** (`pl_inc_message_count1_va`, src/pl-error.jl, pl-error.c:1457-1474; new table `PL_predicates_from_error`):
  checks that `Level` is an atom and counts it: `error` and `warning` add one to the database's and the local data's counts, any other
  level is ignored. `statistics(errors, N)` and `statistics(warnings, N)` read the database's counts (rows bp3i11, bp3i12; bp3i13-bp3i17 add the other levels, three errors, both counters
  together, invalid levels and `'$error_count'/2` of boot/init.pl, R2 T25).
- **`'$notrace'(-Flags, -SkipLevel)`, `'$restore_trace'(+Flags, +SkipLevel)`** (src/pl-pro.jl, pl-pro.c:317-390, not pl-trace.c): the saved
  state is the tracing and debugging status, the last-call and VMI built-in flag bits (`NOTRACE_*`, 1/2/4/8) and the skip level (-1
  `SKIP_VERY_DEEP`, -2 `SKIP_REDO_IN_SKIP`). Since DBG1-SMALL (audit D-0431 item 2) they read and write the local data's
  `debugstatus_tracing`, `_debugging` and `_skiplevel` (R2 F1c) as upstream does, and `'$notrace'/2` also sets the normal run mode
  (`setPrologRunMode(RUN_MODE_NORMAL)`: last-call and VMI built-in bits on). The rows bp3n01, bp3n07 and bp3n18, once KNOWN DIFFERENCES
  (initial level 0, a restored -2 read back), are swipl's answers now; test_notrace_swipl.jl (rows nt01-) pins the debugger bits, the
  skip levels, the run mode and the `debug` flag against swipl. Left to DBG1: the tracer that READS this status (the kernel's VM never
  starts a trace or consults the skip level) and `'$notrace'/1`.
- **`prolog_listen/2,3`** (src/pl-event.jl, pl-event.c:241-290; table `PL_predicates_from_event`): options, event name and closure are
  checked here; EV1 (section EV1 below) keeps the hook and raises the events, so row bp3l33 is swipl's answer now.
- **`variant_sha1/2`** (`pl_variant_sha1_2_va`, src/pl-termhash.jl, pl-termhash.c:659-681; table `PL_predicates_from_termhash`): the 40 hex digits
  as an atom. The digest VALUES are swipl's (src/pl-termhash.jl DIVERGES 1; row bp3v15 pins swipl's digest of `foo` on every term type).

Tests: test/core_lang/test_bootpred3_swipl.jl (rows bp3m, bp3i, bp3n, bp3l, bp3v; pins from swipl 10.1.19, two byte-identical runs; generator
evidence/BOOTPRED3/gen_rows.py). Mutants: tools/mutants/BOOTPREDSUB.py. Left to others: `'$notrace'/1`, the rest of pl-pro.c, `variant_hash/2`,
`term_hash/2` on the cells (the event lists and the calling side are EV1's, the section below).

## EV1 — the event lists of pl-event.c: `prolog_listen/2,3`, `prolog_unlisten/2` and the raise sites that have a function (R2, swipl-devel cbf4e189)

What EV1 adds (pin `cbf4e1896275`, oracle swipl 10.1.19; written edit-only over six writers, the rows run on the kernel at the gate):
- **src/pl-event.jl** is the real port of pl-event.c: the 9-row `PL_events` table (ENGINES=OFF since TH1a, D-0716; EV1 first kept the 12 rows of the O_ENGINES build; `erase` and `break` resolve to their FIRST row),
  `event_location` (a list's place), `link_event`, `get_callback`, `add_event_hook` (the `name(N)` replacement swaps the closure and keeps the
  position), `get_event_list!`, `register_event_hook`, `get_event_listp` (an event NAME, or a predicate indicator resolved by
  `get_procedure_resolve_namearity`, src/pl-proc.jl), `prolog_listen`, `prolog_unlisten` (deletes EVERY matching listener; a variable closure
  matches the first, because the unification binds it), `destroy_event_list!`, `cleanupEvents`, `call_event_list`, `callEventHook`,
  `PL_call_event_hook(_va)`, `predicate_update_event`, `retractall_event`, `table_answer_event`, `delayEvent`/`delayEvents`/`sendDelayedEvents`.
  `PL_put_frame` is in src/pl-trace.jl.
- **Structures** (src/pl-incl.jl, src/pl-global.jl, src/pl-copyterm.jl): `fastheap_term{T}`, `event_callback{T,D}`, `event_list{T,D}`, `delayed_event{T}`, the
  `PLEV_*` constants; ONE field `events` appended to `definition` (an outer 11-argument constructor keeps the four positional sites textual), `event_hook`
  appended to the global data, `event_buffered`, `event_delay_nesting`, `event_hook_onthreadexit` appended to the local data. No `@enum` was added.
- **Raise sites WIRED:** `_assertDefinition!` (pl-proc.c:1472-1478: a listener that fails VETOES the assert, the clause is retracted again),
  `retractClauseDefinition!` (:1706-1712: a failing listener vetoes the retract), `pl_retractall!` (:3308 `start` before, :3397 `end` after; no `end` on upstream's early
  returns: no clause, or a clause choice that ends), the erase of a record (pl-rec.c:2468; a failing listener does NOT stop it), `announceErasedClause` in the
  clause GC pass (`cleanDefinition!`, pl-proc.c:1773, 1850), `frameFinished` (pl-wam.c:959), and `destroy_event_list!` in `resetProcedure!` (pl-proc.c:409; `abolishProcedure!` calls it since PR1b; the imported-link branch drops the old definition to Julia's
  garbage collector: `unallocDefinition`'s call, pl-proc.c:269). A listener's exception breaks the loop and propagates (`WAKEUP_KEEP_URGENT_EXCEPTION`).
- **Raise sites DEFERRED** (no Julia function yet; each step that ports the function raises the event): break events and `$break_at` (pl-comp.c:9084-9173, DBG1; `frameFinished`'s raise is
  wired but unreachable until DBG1, nothing sets `FR_NOTIFY`), `abort` (pl-pro.c:105, DBG1), `untable` (pl-tabling.c:11317) and `table_answer_event`'s caller (pl-tabling.c:10156, TAB1; boot/tabling.pl's
  `prolog_listen(untable, untable_reconsult)` registers), thread start/exit and `PL_thread_at_exit` (pl-thread.c, TH1; the thread events throw `NotPortedError`, a C-function listener counts as a failure),
  `delayEvents` in `unloadFile`/`endReconsult` and `reconsultFinalizePredicate` (pl-srcfile.c, pl-proc.c:1937: the reload step), transactions (pl-transaction.c), `cleanupEvents` (`PL_cleanup`, pl-init.c:2037),
  `freePrologLocalData` (pl-setup.c:1796), and `unallocDefinition` (no such function).
- **DIVERGES (representation only, each needs the audit's D-entry):** a list is a Vector (no head/tail chain, no lock; `call_event_list` walks a SNAPSHOT); a closure is the term's record
  (`fastheap_term`: upstream's relocatable cells need the word stacks); attributed variables in a closure are unchecked; the foreign frame of `prolog_unlisten/2` is closed at the return;
  `definition.events` is typed `event_list{T, definition{T}}` (the struct cycle).
- **KNOWN DIFFERENCE, no row:** a listener that unlistens itself while the list is walked (upstream walks the live chain; the snapshot cannot see it).

Tests: test/core_lang/test_event_swipl.jl (80 rows ev1p, ev1o, ev1u, ev1v, ev1e, ev1r, ev1g; pins from swipl 10.1.19, two byte-identical runs; generator evidence/EV1/gen_rows.py; ev1g01 is white-box:
`garbage_collect_clauses/0` is not registered yet, the row calls `pl_garbage_collect_clauses!`). Mutants: tools/mutants/EV1c.py (51; three declared EQUIVALENT with file:line) and the event ones of tools/mutants/BOOTPREDSUB.py.

**EV1 answer hook (TAB1, wip/ev1e; written edit-only, UNVERIFIED until a lane runs it):** `atrie_answer_event(ld, atrie, nid)` (src/pl-tabling.jl, pl-tabling.c:11443-11463) replaced the named refusal
(owner EV1). Its one caller is `'$tbl_monotonic_add_answer'/2` (a new answer of a normal, not answer-subsumption, table); the answer-subsumption branch and an answer that already has a value send no event, as upstream.
The listeners are called as `Closure(new_answer, M:Variant)` with the answer unified into the variant; a listener that fails is ignored, one that raises makes the predicate raise; the tabling status is saved and cleared
around the call (`table_answer_event`, W2's `save_tabling_status`), so a listener may call a tabled predicate even while a tabling evaluation is active. The upstream test is tests/tabling/test_mono_subsumptive.pl,
unit mono_abstract, test `new_answer` (the only test of the event in the pin; its row ev01 needs the monotonic dependency on a dynamic predicate, which is red until `$idg_add_mono_dyn_dep/3`'s `get_procedure(.., GP_FIND)`
is replaced by `get_procedure_find`, the one-line fix named in evidence/TAB1/ev1_handoff.md). Rows ev02-ev13 reach the hook through `'$tbl_monotonic_add_answer'/2` directly. Tests:
test/core_lang/test_tabling_events_swipl.jl (pins swipl 10.1.20, evidence/TAB1/ev1_verify.md); mutants tools/mutants/EV1T.py.

## BOOTPRED-dict — the remaining pl-dict.c predicates the boot and library files reference (R2b, audit D-0290, D-0291 item 5)

What BOOTPRED-dict adds to src/pl-dict.jl (written edit-only; nothing compiled or run when this was written; swipl-devel pin `cbf4e1896275`, oracle swipl 10.1.19):

- **Fourteen registrations**, appended to `PL_predicates_from_dict` in upstream's table order: `$get_dict_ex/3` (pl-dict.c `get_dict_ex`; `pl_get_dict` takes `ex = true`),
  `get_dict/5` (`get_dict`, the value and the replaced dict in one step through `put_dict`), `put_dict/4` (`put_dict4`), `dict_pairs/3` (`pl_for_dict`, `pl_dict_pairs`,
  `pl_dict_sort_indexes`, `pl_dict_pair`, `put_pair`; the pairs come out in the standard order of the keys, and an unbound dict is made from a pair list by `PL_get_dict_ex`),
  `del_dict/4` (`del_dict`), `:</2` (`unify_left_dict`), `>:</2` (`partial_unify_dict`), `dict_same_keys/2` (`copy_keys_dict`, `same_keys_dict`) and
  `$get_dict_kv/4,6,8` (`get_dict_kv`, one body for the three arities).
- **DIVERGES, representation only** (each in a comment at its site): `get_dict/5` and `put_dict/4` hand `put_dict` two GLOBAL cells (value, key) where upstream hands two term
  references; the value cell links its source as `linkValI` does (`_dict_link!`). No `Mark`/`Undo` retry loops: `ensureGlobalSpace` raises the overflow. `pl_dict_sort_indexes`
  returns the index vector and sorts with `compareStandard_cells` on the key cells, which is upstream's `cmp_dict_index` order (numbers before atoms, integers by value, atoms
  by `compareAtoms`). `PL_for_dict`'s closure is a Julia function `func(key, value, last)`. `$get_dict_ex/3` is registered under that name (upstream's `PRED_IMPL` name is `get_dict_ex`).
- **Left to the SETARG follow-up:** `b_set_dict/3`, `nb_set_dict/3`, `nb_link_dict/3` call pl-prims.c `setarg` (`setarg_t`, the trailed assignment), which the SETARG step ports first;
  three small registrations follow it. Dict syntax in the reader and the dict arm of the writer stay with R1/R3; `boot/dicts.pl`'s `./3`, `.put`, `.get` come with the boot (LB4).

Tests: test/core_lang/test_dict_preds_swipl.jl (rows dp01-dp164 generated by evidence/DICT/mk_rows.py from cases.py; the term encoder, driver and kernel runner are test_bootpred_swipl.jl's;
swipl 10.1.19 pins from two byte-identical runs, a non-vacuity testset, the live check when `swipl` is on PATH; no answer holds a dict: a dict is observed through `dict_pairs/3`,
`dpairs/2` or one lookup); tools/mutants/DICT.py (25 mutants, two declared equivalent with file:line; TARGETS the new rows file, test_bootpred_swipl.jl and test_type_discipline.jl).

## RDDICT — dict syntax in the reader and the `var_tag` flag helpers (R2b, audit D-0363 item 3, D-0368)

UPSTREAM: pl-read.c (`is_key_token`, `read_dict_start/key/resume/end`, `build_dict`, `build_attvar`, `build_labeled_subterm`), pl-dict.c (`dict_order_term_refs`),
os/pl-prologflag.c (`setVarTagFlag`, `getVarTagFlag`, the `var_tag` arm of `current_prolog_flag`). Written edit-only on wip/rddict (swipl-devel pin `cbf4e1896275`, oracle swipl 10.1.19); the gate
parsed and ran it for the first time (test_read_dict_swipl.jl: all 357 assertions passed on `reference`; evidence/RDDICT/gate1.md). The step is stacked on DICT (wip/dict: the
remaining pl-dict.c predicates), which was not on main and rides in the same gate.

- **Reader.** `Tag{Key:Value, ...}` is read by `read_dict_start` (the class token: an atom, a variable or `_`), `read_dict_key` (`Key:` and the value request, `maxpri` as the arguments'),
  `read_dict_resume` (`,` or `}`) and `read_dict_end` (closes the positions and calls `build_dict`). With `subterm_positions`, the term is `dict_position/5` with
  `key_value_position/7` elements (`end_range` reads a value's end from its position term). A variable tag is tied to its variable on the term stack (`X{a:X}` shares), and
  `build_dict` sorts the keys with `dict_order_term_refs` (a duplicate answers `duplicate_key(Key)`). Keys are small integers (+-2^55 as swipl af9e2e7e, +-2^56 at 10.1.16: beyond it `key_domain`) or atoms.
- **The mode** is the module's `var_tag` flag (`VARTAG_*` bits of `module_t.flags`, default `dict` = bits 0, so a fresh module needs no initialisation and no struct changed):
  `dict` makes an anonymous tag a variable, `#` the atom `dyndict`, `warning` the same after a message, `error` raises `var_tag`, `attvar` builds an attributed variable (`build_attvar`:
  each pair an attribute; `= : Value` labels the variable, `build_labeled_subterm`). `setVarTagFlag(ld, atom, flags)` and `getVarTagFlag(T, flags)` are the pure helpers; a bad atom
  raises `domain_error(var_tag, A)`.
- **DIVERGES, representation only:** (1) the errors of `build_dict`, `build_attvar` and `build_labeled_subterm` go through the read data (`errorWarning`), as every syntax error of this
  reader, where upstream raises them through `PL_error`/`PL_syntax_error` on the C stack; the answer (`syntax_error(Id)` and the character position) is the same. (2) A token's atom is a
  field (`_key_atom`); a punctuation token's atom is the character's. (3) The values and keys are term-stack entries, not term references; no atom locks. (4) `build_dict` has no global
  stack to run out of (`ensureGlobalSpace` raises the overflow).
- **The flag's write arm** (pl-prologflag.c:1383, `setVarTagFlag(a, &m->flags)`) is ported since READ-OPTIONS-1: the mode rows' file carries `:- set_prolog_flag(var_tag, Mode).` atop for the kernel as for swipl. `current_prolog_flag(var_tag, R)` reads it back (row rm24).
- **Not here:** the dict-dot functional notation `X.y` is read as the generic `'.'/2` term (no new reader code; the boot files' expansion comes with LB4), the writer's dict arm stays
  with R3. The `warning` mode's message sink is not observed by any row.

Tests: test/core_lang/test_read_dict_swipl.jl (152 main rows rd01-rd152 and the mode rows rm01-rm24 over the five modes, generated by evidence/RDDICT/mk_rows.py from cases.py; swipl 10.1.19
pins from two byte-identical runs; a testset for the setter and getter as functions); tools/mutants/RDDICT.py (52 mutants; omissions declared in its header: `maxpri = 999`, the warning
message, `_key_atom`'s punctuation arm; TARGETS the new rows file, test_read_swipl.jl and test_read_term_swipl.jl (or, for the flag mutants, test_prolog_flag_swipl.jl, test_set_flag_swipl.jl and test_push_flag_swipl.jl), and test_type_discipline.jl).
The gate flipped the dict refusal: test_read_term_swipl.jl's refusal testset now compares the dict syntax errors with swipl and checks that the dict texts read; the quasi-quotations stay refused.

## ENG3 — the foreign-environment check of `PL_new_term_ref(s)` moves to the API stubs (R2, audit D-0379)

What ENG3 changes (edit-only when written: nothing was compiled; the gate decides). Upstream's `PL_new_term_ref(DECL_LD)` and
`PL_new_term_refs(DECL_LD size_t n)` make no foreign-environment check; the check is in the API stubs of the same names, which
only code linked against SWI-Prolog.h reaches. The kernel had put the check into its one `PL_new_term_ref` (the V4a DIVERGES,
aa3b6bb), so an internal port that took a reference above a running frame (pl-proc.c `unify_definition`) was refused; the cp5 row
of test/core_lang/test_catch_swipl.jl MC19 shows it. The pin tree is swipl-devel cbf4e189 (10.1.19).

* **UPSTREAM:** pl-fli.c @ cbf4e189: `PL_new_term_refs` (:450-476), `new_term_ref` (:479-500), `PL_new_term_ref` (:503-508) — the LD forms,
  no check; the API stubs `API_STUB(term_t)(PL_new_term_refs)(size_t n)` (:535-541) and `API_STUB(term_t)(PL_new_term_ref)()` (:544-550),
  each `if ((void*)fli_context <= (void*)environment_frame) fatalError("PL_new_term_ref(s)(): No foreign environment")` and then the
  LD form. pl-fli.h:72-74 maps the kernel's own `PL_new_term_ref()`/`PL_new_term_refs(n)` to the LDFUNC forms. Rows of
  docs/port_inventory.md: pl-fli.c, pl-fli.h (src/pl-fli.jl).
* **Ported:** src/pl-fli.jl `PL_new_term_refs`, `PL_new_term_ref` are the LD forms (the check and the V4a DIVERGES sentences removed);
  `PL_new_term_refs_api`, `PL_new_term_ref_api` are the stubs (`_check_foreign_environment`, then the LD form). The host entry
  `query_answers` (src/pl-wam.jl, three sites) is the one src caller of the stubs.
* **DIVERGES:** the stubs have names of their own, `PL_new_term_ref_api` and `PL_new_term_refs_api` (upstream's stub and its LD form
  share the name, the LDFUNC macro tells them apart), and take the local data as an argument (upstream: `GET_LD`). The V4a DIVERGES
  (the check inside the one `PL_new_term_ref`) is removed.
* **ORIGINAL:** the classification of every caller (src/: 315 code call sites by grep, comments included): the API surface is
  `query_answers`; every other site is inside a port of an upstream C file and uses the LD form, as upstream's C files do;
  src/precompile_workload.jl (4 sites) warms the LD form the engine calls. The per-file counts and the tests' side are in
  evidence/ENG3/handoff.md. The V4a history above (the check in `PL_new_term_ref`; mutant "`PL_new_term_ref`'s check removed") stays
  as written.
* **Rows and mutants:** test/foreign/test_query.jl (the stubs' exact fatalError text, read from pl-fli.c:538/547; the LD forms take
  their references at `lTop` in the same state; the stub with a foreign frame above a running query's frame; all `n` references),
  tools/mutants/ENG3.py, 11 mutants (1 declared equivalent). cp5 stays in
  test/core_lang/test_catch_swipl.jl MC19 for the b2 gate: no row reproduces it on main (test_meta_predicate_swipl.jl a24 passes
  on main through the same chain), because the state arises only with b2's booted catch/3.
* **Tier 1** (engine core file src/pl-fli.jl): allocation pins expected unchanged (the check was a branch); the manifest gets two
  entries (test/static_analysis_manifest.jl); `PL_new_nil_ref` (pl-fli.c:563-574, same check) has no port in the kernel.

## LB5 — the stream predicates the plunit and listing path reach: `current_input/1`, `current_output/1`, `line_count/2`, `line_position/2`, `tab/1,2`, `at_end_of_stream/0,1`, `get_code/1,2`, `put_code/1,2` (+ `put_char/1,2`), `write_size/4`, `set_stream/2` `alias(Std)` (R2, audit D-0386 items 1c and 2; edit-only: nothing was compiled when this was written; the gate decides)

UPSTREAM: swipl-devel cbf4e1896275 — os/pl-file.c (`setStandardStream` use in `set_stream`, :2215-2227; `current_io`, :5693-5735; `getStreamWithPosition`,
:5524-5540; `line_count`, :5773-5785; `line_position`, :5789-5801; `tab`, :3809-3848; `at_end_of_stream`, :5827-5860; `get_code`, :3626-3652; `put_code`,
:3427-3459; the table entries), pl-write.c (`write_size`, `write_length_options`, :3283-3380, table :3437), pl-arith.c (`PL_eval_expression_to_int64_ex`, :5346),
os/pl-option.c (`get_optval`'s `OPT_INT64`). Sizing: evidence/R2/lb5_sizing.md of the audit channel.

- **Ported** (src/os/pl-file.jl): `set_stream(S, alias(Std))` of `user_input`, `user_output`, `user_error` calls `setStandardStream` (the refusal the S2a block above
  describes is lifted); `is_stream_blob`, `current_io` and `current_input/1`, `current_output/1` (an unbound argument is unified with the stream, a bound one
  is a stream blob or alias and is compared; any other term is `domain_error(stream, T)` (rows lb017-lb019)); `getStreamWithPosition`, `line_count/2`, `line_position/2`
  (`permission_error(property, position, S)` for a stream that records none); `tab/1,2` (the amount is an integer expression); `at_end_of_stream/0,1`;
  `get_code/1,2`, `put_code/1,2` and `put_char/1,2` (upstream's table maps `put_char` to the `put_code` functions). Flags as upstream's table: `PL_FA_ISO` for
  `get_code`, `put_code`, `at_end_of_stream`, `current_input`, `current_output`.
- **Ported** (src/pl-arith.jl): `PL_eval_expression_to_int64_ex` (`type_error(integer_expression, T)` for a non-integer, `int_overflow` past 64 bits). (src/os/pl-option.jl):
  the `OPT_INT64` branch of `get_optval`. (src/pl-write.jl): `write_length_options`, `write_size/4` registered `PL_FA_TRANSPARENT`, no ISO flag, as upstream.
- **DIVERGES (each in a comment at its site)**: `getStreamWithPosition` answers the stream or `nothing` (no lock to release); `current_io` answers `existence_error` where
  upstream dereferences a NULL current stream; no lock (`releaseStream`) anywhere.
- **DIVERGES — write_size/4 (representation only; audit D-0388 item 6 rules when it is in a gate; OWNER: the stream layer's custom-write-function step)**:
  upstream writes into a stream of its own (`limit_size_stream`, function set `Swrite_lss`) that tracks the position of every character and fails the write with
  `EINVAL` as soon as the width or the height passes the limit. The kernel's stream layer has no custom write function (its function sets are the memory, string
  and OS-file ones), so the term is written into a memory stream (`tellString`/`toldString`, with the ISO flag cleared and restored as upstream does) and
  measured AFTERWARDS: the UTF-8 text is walked with `Supdatepos` over a fresh `IOPOS`, the width is the largest `linepos`, the height `lineno + 1` (0 for no text).
  **Limits are checked after the write, not during it**: the answers are the same, and the two differ only for output that would exhaust memory (produced in
  full before the call fails). **Owner: S2b** (audit D-0389; row below and in evidence/R2/status_board.md). Upstream (pin cbf4e1896275): `write_size` (pl-write.c:3366-3430)
  writes into a `limit_size_stream` whose function set `lss_functions` (pl-write.c:3352-3357) has its own `Swrite_lss` (:3293-3350); it checks the limits per buffer and
  breaks the write with `errno = EINVAL` (:3338). The kernel's stream layer has no custom write function. S2b removes this DIVERGES.
  (Since the S12 stack the type `limit_size_stream` and its `Swrite_lss`, `Sclose_lss` exist in src/pl-write.jl, driven directly by their test; `write_size` does not make one yet.)
- **Known differences and flags for the audit**: (1) `set_stream(S, alias(user_input))` sets `LD->prompt.next` (upstream :2224-2225) since R2 LB5b: the field `prompt_next` is the
  last of `PL_local_data` (src/pl-global.jl). `ResetTty` (from `initIO`) sets it at start-up too. Since R2 TOP1 three readers are ported (`PL_write_prompt` :1884, `PL_prompt_next` pl-fli.c:5349,
  `resetProlog` pl-pro.c:67; see the block "R2 TOP1"); `Sread_user` pl-file.c:5992-6004, `wrapIO` :6150 and pl-os.c `Sread_terminal` are ported too. Rows: test/core_lang/test_lb5b_prompt.jl (white-box; swipl cannot
  read the flag). (2) A stream captured as a standard alias and then closed leaves the standard slot as it is
  (`restoreStandardStream`: NOT STARTED); the rows restore the alias inside the row. (3) `current_input/1` and `put_char/1,2` were outside the sizing's list; they
  are the twin of `current_output/1` in one upstream function and upstream's aliases of `put_code`. (4) Rows lb010-lb011 pin swipl's answer for
  `open(..., [record_position(false)])` (`ok-1`, `ok-0`); the kernel's stream may answer `permission_error` there: UNVERIFIED, judged by the gate.
  (5) The /0 forms that read the process's standard input (`at_end_of_stream/0`, `get_code/1`) have no row.
- **Left out of this step** (the dispatcher's ruling, D-0388 and the writer handoff; `succ/2` (pl-arith.c:274-355) is written since AR1, src/pl-arith.jl `pl_succ2_va`): `peek_string/3`, `seek/4`, `set_stream_position/2`
  (these two need `Sseek64`/`Stell64`: the stream layer has none), `with_tty_raw/1`, `nb_set_dict/3` and `del_dict/4` (they wait for pl-dict).

Tests: test/core_lang/test_lb5_swipl.jl (ORIGINAL; rows lb001-lb110 from swipl 10.1.19 under `LC_ALL=C.UTF-8`, two byte-identical runs, generator
evidence/LB5/gen_rows.py; the live compare of the pins runs when `swipl` is on the path). Mutants: tools/mutants/LB5.py (ORIGINAL; 18 mutants and 2 declared
equivalent: write_size's ISO clear and restore; not run when this was written).

## S2b — stream-layer custom functions (DEFERRED; owner of the LB5 DIVERGES; after R2b, NOT on the first-boot path; audit D-0389 items 1-2)

UPSTREAM: swipl-devel cbf4e1896275 — os/pl-stream.c (`Sseek64` :2020, `Stell64` :2116, `Sunit_size` :1967), pl-write.c (`Swrite_lss`, `lss_functions`, `write_size`, :3293-3430),
os/pl-file.c (`seek/4` :5613, `set_stream_position/2` :5569, `setStandardStream` :331, `restoreStandardStream` :374, called from the stream lookup at :898).

- **What S2b will hold**: a stream with a function set of its own (the kernel's function sets are the memory, string and OS-file ones: `Smemfunctions`, `Sstringfunctions`,
  `Siofunctions`), `Sseek64`/`Stell64`/`Sunit_size`, `seek/4`, `set_stream_position/2`, the write_size/4 custom write function, and `restoreStandardStream` (a captured
  standard stream that is closed: the kernel leaves the standard slot as it is; upstream restores the saved original at the next lookup, pl-file.c:898).
- **Until then**: LB5's rows that restore a standard alias do so inside the row and cite S2b in their comment; write_size/4 measures after the write (the DIVERGES above).
- **SEEK (wip/seek-r1; unrun when this was written)**: `Sunit_size`, `Sseek64`, `Sseek`, `Stell64`, `Stell`, `Sread_pending`,
  `Spending`, `seek/4`, `set_stream_position/2` and `set_end_of_stream/1` are ported ahead of S2b over the function sets the kernel
  has (`S_seek64` dispatches on them; a Julia IO seeks with Julia's `seek`). S2b keeps the custom function sets, `Swrite_lss` with
  `write_size/4`'s write function, and `restoreStandardStream`. Tests: `test/files/test_seek_swipl.jl`; mutants:
  `tools/mutants/SEEK.py`. Known difference, pinned there: `set_end_of_stream/1` on a pipe raises
  `permission_error(set_end_of_stream, stream, S)` (swipl: `existence_error(stream, S)`, from `ftruncate`).

SEEK rows: test/files/test_seek_swipl.jl compares all 99 rows with swipl's answers. t35 and t90 read a file's text holding the
character 0 into an atom (swipl: `4-'ab\0\0c'` and `'ab\0\0'`; NUL-ATOM-1).

## TAB1-min — the load-time slice of tabling: pl-tabling.c's reserved node and attributes, pl-wrap.c's closure and `'$c_wrap_predicate'/5`, pl-supervisor.c's wrapper branch (R2, swipl-devel cbf4e189)

What TAB1-min adds (pin `cbf4e1896275`, oracle swipl 10.1.19; written edit-only over seven writers; NOTHING was compiled or run when this block was written:
every claim below is UNVERIFIED until the gate). The aim is that boot/tabling.pl's `:- table` expansion (`wrappers//2`, tabling.pl:1273-1334) and the
`'$wrap_predicate'/5` it ends in (boot/syspred.pl:1717-1732) can LOAD; nothing evaluates a tabled goal.
- **UPSTREAM files:** `src/pl-tabling.c` (src/pl-tabling.jl: T1 `'$tbl_trienode'/1`, `'$tbl_is_trienode'/1`; T2 the tabling attributes), `src/pl-tabling.h` (src/pl-incl.jl:
  `TP_*`, `table_props`), `src/pl-wrap.c` and `src/pl-wrap.h` (src/pl-wrap.jl: T4 the closure blob, `'$c_wrap_predicate'/5`, `find_wrapper`, `assert_wrapper`, `unify_wrapped`,
  `wrapper_vmi`; T5 `skipWrapperPrefix`, `isCallWrapper`, `resetWrappedSupervisor`, `unregisterWrappedSupervisor`; src/pl-incl.jl: `closure`), `src/pl-supervisor.c`
  (src/pl-supervisor.jl: T5 the wrapper branch of `freeCodesDefinition!`), `src/pl-proc.c` (src/pl-proc.jl: T2 the tabling branch of `'$set_predicate_attribute'/3`,
  the getter's tabling keys, `resetProcedure!` clearing the properties; `_assertDefinition!` passes the database to `freeCodesDefinition!`).
- **Ported:** `'$tbl_trienode'/1`, `'$tbl_is_trienode'/1`; `clear_table_props!`, `get_predicate_table_props!`, `tbl_get_predicate_attribute`, `get_size_or_inf`,
  `tbl_set_incremental_predicate`, `set_bool_attr`, `tbl_set_predicate_attribute`, `tbl_reset_tabling_attributes!`; the closure blob and `'$c_wrap_predicate'/5` (a first wrap
  makes a closure and installs the wrapper supervisor, a second wrap of the same name replaces the wrapper clause and retracts the old one); the wrapper branch of
  `freeCodesDefinition!` (a clause added to a wrapped predicate keeps the wrapper and resets the wrapped supervisor, so tabling.pl:2358's `:- table` followed by clauses works).
  This SUPERSEDES the sentence of section PR1 (`'$get_predicate_attribute'/3`) that says the tabling keys of `'$get_predicate_attribute'/3` fail: they fail only for a definition without properties.
- **T3 (the supervisor opcodes, the `wrapper` block, the run loop's named refusals), ported** (`src/pl-vmi.c` S_WRAP, S_CALLWRAPPER, S_TABLED; `src/pl-supervisor.c`
  `MAKE_SV1(wrapper, S_WRAP)`): `src/pl-vmi.jl` declares `S_WRAP` = 161, `S_CALLWRAPPER` = 162, `S_TABLED` = 163, numbered with LB4 b2's `I_YIELD` = 159 and `I_CUTCHP` = 160 after `B_ARG_VF` in pl-vmi.c's order (:2410, :2935, :3560,
  :3624, :3644; audit D-0407 item 3) with their `_CODE_TABLE` rows (`S_WRAP` no operands; the other two three: `CA1_CLAUSEREF`, `CA1_DATA`, `CA1_DATA`); `PL_code_data` (src/pl-incl.jl) has a 7th block,
  `wrapper` (after `staticp`, upstream's order), built by `initSupervisors` as `[S_WRAP, I_EXIT]`, known to `_shared_supervisor`, and the supervisor of a closure's copy of a
  wrapped predicate (`unify_closure`); the idle `index_context` literal in src/pl-global.jl carries all seven. The three names are in `VMI_RUN` (src/pl-wam.jl), each label a
  NAMED REFUSAL (at that time; `S_WRAP`/`S_CALLWRAPPER` have bodies since WRAP1 and `S_TABLED` since TAB1 TB3): `NotPortedError` naming the instruction, owner `WRAP1` for `S_WRAP` and `S_CALLWRAPPER`, owner `TAB1` for `S_TABLED`. Removal condition: a wrapped goal is
  called (WRAP1: the closure branch of `I_CALL1`/`I_CALLN`, pl-vmi.c:5482-5520, with the refusal code for `S_WRAP` and `S_CALLWRAPPER`), a tabled goal is called (TAB1: `S_TABLED`,
  tries, `start_tabling/3`). Installing a wrapper (`'$c_wrap_predicate'/5`) never enters them. `:I_NOP` (code 0) stays the first declared opcode outside `VMI_RUN`, so
  test/foreign/test_query.jl:305-330 keeps its refusal. LB4 b2's `I_YIELD` and `I_CUTCHP` (159, 160) precede them and `I_RESET` .. `I_SHIFTCP` (164..168) follow, as in pl-vmi.c; a renumber of the
  landed steps' whole table to pl-vmi.c's order is a separate decision (audit D-0407); no test or tool pins 161..163 but the rows of test_tabling_min_swipl.jl.
- **DIVERGES (representation only):**
  1. `table_props` sizes (`abstract`, `subgoal_abstract`, `answer_abstract`, `max_answers`) are `Int` with -1 for `(size_t)-1` ("none", `infinite`); a size above `typemax(Int)` is
     refused by `PL_get_size_ex` with `representation_error(size_t)` where upstream accepts up to 2^64-1. Owner TAB1.
  2. `lazy_queue` (the `Buffer` of clauses monotonic tabling queues) is not a field of `table_props`: left to TAB1, its first user.
  3. Q-A (dispatcher ruling, provisional, pending the audit): `freeCodesDefinition!` has no database where `setDynamicDefinition!`, `resetProcedure!` and
     `setThreadLocalDefinition!` call it, and the closure of a wrapper is found through `gd.closure_refs`. The 2-argument method therefore REFUSES a wrapped predicate by
     name (`NotPortedError` naming "freeCodesDefinition! of a wrapped predicate needs the database"): `dynamic/1` or `abolish/1` of a WRAPPED predicate raises until TAB1
     threads the database through those callers. The 3-argument method (used by `_assertDefinition!` and the tabling attribute setter) is the whole function. Owner TAB1.
  4. (CLOSED by WRAP1, see the WRAP1 section.) Printing a closure (`<closure>(m:p/1)`, pl-wrap.c `write_closure`) needed a blob write hook in the writer.
  5. The closure is a RECORD (`closure{T}` in `gd.closure_refs`; the blob's payload is its number), not a memcpy of `struct definition` in the blob; the blob type has no
     `release`/`write`/`acquire`/`save`/`load` slots; atoms keep no reference counts, so `unregisterWrappedSupervisor` is a no-op (audit D-0388 item 5, Q1 (a); owner WRAP1).
  6. T3's opcode numbers (161..163) follow the tail of the table (from `B_ARG_CF`) in pl-vmi.c's relative order, where upstream's numbers follow the whole VMI list; no behaviour reads an absolute number. Owner: none.
  7. The code behind `S_TABLED` was a named refusal (owner TAB1) when this was written; it has a body since TAB1 TB3 (section TAB1 TB3). `S_WRAP` and `S_CALLWRAPPER` are ported by WRAP1 (see the WRAP1 section).
- **Left out (each needs its subsystem):** (`wrapped_predicate/2`, `unwrap_predicate/2`, `$wrapped_implementation/3`, `$closure_predicate/2`: ported by WRAP1); the other `$tbl_*` predicates, the
  tries, worklists, answer tables and `start_tabling/3` (TAB1); `tbl_set_incremental_predicate`'s effect on a trie
  (the incremental dependency graph is TAB1's).
- **ORIGINAL (no upstream counterpart):** the payload of a closure blob (`_closure_bytes`, `closure_of_word`), the zero-argument `table_props()`, the layout of a wrapper
  supervisor (`code[op, 1, closure atom word, wrapper name atom word]` with the clause reference in `codes_crefs`), tools/mutants/TAB1MIN.py and the LK-only white-box rows.

Tests: test/core_lang/test_tabling_min_swipl.jl (65 rows tmt, tma, tmw, tmc; pins from swipl 10.1.19, two byte-identical runs; generator evidence/TAB1MIN/gen_rows.py; plus LK-only
white-box rows for the wrapper supervisors and a unit testset for `skipWrapperPrefix`/`isCallWrapper`; and a T3 white-box testset for the opcodes, the wrapper block and the refusals). Mutants: tools/mutants/TAB1MIN.py (49; none
declared EQUIVALENT; the NOT LISTED ones with reasons in its header).

## TAB1 TB0 — the table state: pl-allocpool.c, the structs of pl-tabling.h, the freed-object lists, `initTabling`, `setMonotonicMode`, the tabling flags (R2, swipl-devel 18168e62)

What TB0 adds (pin `18168e629eab`, oracle swipl 10.1.20; written edit-only by three agents on branch wip/tb0: NOTHING was compiled or run when this block was
written, every claim below is UNVERIFIED until the gate). TB0 is the state the later TAB1 steps stand on: no tabled goal runs yet.
- **UPSTREAM files:** `src/pl-allocpool.c` (src/pl-allocpool.jl, the whole file, 4 functions), `src/pl-allocpool.h` and `src/pl-tabling.h` and the structs of `src/pl-tabling.c`
  (src/pl-incl.jl:2378-2631), `src/pl-global.h` (`LD->tabling`, `LD->table_flags`: src/pl-global.jl:364-420, :682-684), `src/pl-tabling.c` (src/pl-tabling.jl:19-190: the file-level
  constants, `tbl_alloc`, `tbl_free`, `free_tbl_free_objects`, `initTabling`, `setMonotonicMode`), `src/os/pl-prologflag.c` (the setters of `table_monotonic`, `table_space`,
  `table_compile_threshold`, `table_drop_intermediate`: src/os/pl-prologflag.jl:1399-1435), `statistics(table_space_used)` of `src/pl-prims.c` (src/pl-prims.jl:4161).
- **Ledger (pl-allocpool.c):** src/pl-allocpool.jl carries `# UPSTREAM: swipl-devel src/pl-allocpool.c @ 18168e629eab` (the only upstream of that file; its four functions are
  `# PORT:` markers `new_alloc_pool`, `free_alloc_pool`, `alloc_from_pool`, `free_to_pool`, all present at the pin), and src/pl-incl.jl gained `# UPSTREAM: swipl-devel src/pl-allocpool.h`
  and `src/pl-tabling.c` (the markers of `suspension`, `sindex_*` and `answer` name pl-tabling.c). The generated tables (docs/port_inventory.md, the code graph above) are
  regenerated by `tools/port_check.jl --write-inventory` at the gate, never by hand.
- **DIVERGES (representation only; each with its place):**
  1. A `trie *` is an `Int` index into the database's trie table and a `trie_node *` an `Int` node id, 0 for NULL, shared with TR1's trie (audit D-0453 Q3): src/pl-incl.jl:2378-2392
     (the block header), `delay.variant`/`.answer`, `delay_info.variant`, `answer.node`, `delay_usage.answers`, `worklist.table`, `tbl_component.leader`, `ld_tabling.variant_table`.
  2. The pointer sentinels `WL_GROUND` (0x21), `WL_DYNAMIC` (0x41), `DV_DELETED` (-1: every table trie has a serial >= 1, TB1) and `DL_UNDEFINED` (1) are INTEGERS: src/pl-tabling.jl:30-33, :60, :63; `WL_IS_SPECIAL`
     (:37), `WL_IS_WORKLIST` and `DL_IS_DELAY_LIST` test them as upstream's macros do. Owners of the code that stores them: TB1/TB3/TB4.
  3. The enums `cluster_type`, `scc_status`, `scc_neg_status` (and `WLFS_*`, `CAND_*`, `TBL_FREE_*`) are `Int` constants, not an `@enum` (an `@enum` needs a `_enum_hash` manifest entry; the
     repo's precedent is `RECORDA`): src/pl-incl.jl:2405-2432, src/pl-tabling.jl:39-95. A value out of range is therefore not refused by the type.
  4. The freed-object lists `LD->tabling.free_objects.list[kind]` + `count[kind]` are four typed vectors (the count is the length), the kind a `Val` of a `TBL_FREE_*`
     (`tbl_free_list`, src/pl-tabling.jl:99-102); `tbl_alloc` (:109) hands back a freed object or `nothing` (the caller builds a new one: the memset) and `tbl_free` (:119) keeps it
     when fewer than `TBL_FREE_MAX` are kept and the thread is not closing: src/pl-global.jl:385-397.
  5. Anonymous structs are flattened or separate types: `tbl_component.drop` is `drop_symbol`, `drop_size`, `drop_gen_calls`, `drop_recompute` (src/pl-incl.jl:2592); `LD->tabling.restraint`
     is `tbl_restraint{T}` (src/pl-global.jl:364); `LD->table_flags` is `table_flags_compile_threshold` and `table_flags_drop_intermediate` (:682-684, nesting flattened).
  6. `cluster.members` (a `buffer` of `trie_node *` or of `suspension` by `type`) is two vectors, `answers` and `suspensions`, one of them empty (src/pl-incl.jl:2498); the other
     `buffer`s are typed vectors, the bit-fields `Bool`s, `size_t` an `Int` with -1 for `(size_t)-1`.
  7. `alloc_pool` COUNTS only: `alloc_from_pool(ld, pool, bytes)::Bool` charges `bytes` or raises `resource_error(Name)` and answers false, allocates and returns no memory; `free_to_pool`
     takes no `mem`; `free_alloc_pool` only marks the pool (src/pl-allocpool.jl:8-13, src/pl-incl.jl:2394); `new_alloc_pool` cannot fail (no `malloc`). The memory is Julia's.
  8. `initTabling!` sets only the per-thread state (the five restraints and their actions, `in_assert_propagation`): the table of `answer_delay_infos` is `gd.tabling_answer_delay_infos`
     (src/pl-global.jl:178, src/pl-setup.jl), the flags are `_init_tabling_flags!`, `initIDGReaders()` and the shared mutex are TB6 and TH1 (src/pl-tabling.jl:140-148).
- **Deferred, each with its owner:** the IDG structs `idg_node`, `idg_mdep`, `idg_mono` and the macros `IDG_CHANGED_*` (TB6, they hold pl-idgset.h's `idg_set`); `tbl_trail` and its
  transaction structs (TB9); `trie_array`/`node_array`, `start_nodes`, `start_node_ids`, `TRIE_ARRAY_PREALLOCATED` (TB1); `node_delayinfo` and `set_node_delayinfo` (TB4: they read and set the
  node flag `TN_DELAYINFO` of TR1's trie node); `fast_ret_functor` and `cleanupTabling` (TB3; the `O_PLMT` shared tables are TH1); `wkl_step_state` and `TBL_ANSWER_*` (TB2, with the
  code that uses them); `LD->tabling.idg_registry` (TB6).
- **To verify at the gate (unverified by construction):** `tbl_component{T}` reaches itself through `worklist_set{worklist{T, tbl_component{T}}}` (src/pl-incl.jl:2592) and the alias
  `tbl_worklist{T}` (:2618) closes the cycle; the `Val{TBL_FREE_*}` signatures; the white-box rows of test/core_lang/test_tabling_state_swipl.jl; the `swipl -s` live row; the PIN1 mutants T1-T4
  (the `max_*` restraint flags, src/os/pl-prologflag.jl:1517, are reached as before, D-0456 item 2); the merge with TR1 (`PL_global_data` and the `setupProlog` call both gain a field).
- **ORIGINAL (no upstream counterpart):** `tbl_free_list` (the `Val` dispatch over the four lists), the zero-argument constructors of the state structs, the field `freed` of `alloc_pool`.

Tests: test/core_lang/test_tabling_state_swipl.jl (pins from the 10.1.20 oracle, a live comparison when swipl is on PATH, white-box rows for the pool, the free lists, the restraint
defaults, the `TF_*` bits and the sentinels); test/core_lang/test_set_flag_swipl.jl (four flags un-refused from `_SF_REFUSED`, 15 left); manifest rows in test/static_analysis_manifest.jl.

## TAB1 TB1 — the variant tables: `variant_table`, the answer tables, the status family, the `$tbl_*` predicates over them (R2, swipl-devel 18168e62)

What TB1 adds (pin `18168e629eab`, oracle swipl 10.1.20; written edit-only on branch wip/tb1, in three parts: NOTHING was compiled or run when this block was written, every claim below
is UNVERIFIED until the gate). A table that already exists can be found and asked about; a new one cannot be made yet (the create path is TB2).
- **UPSTREAM:** `src/pl-tabling.c` (src/pl-tabling.jl): `variant_table` (:2583), `reset_answer_table` (:2642), `release_variant_table_node` (:2679), `is_variant_trie`, `trie_ret_arity`,
  `ret_functor`, `unify_trie_ret` (:2951-3021), `release_answer_node` and `tbl_release_node` (:3024-3045), `pred_max_table_subgoal_size`, `get_answer_table` with the `AT_*` flags (:3056-3228),
  `unify_fresh`, `complete_or_invalid_status`, `unify_complete_or_invalid`, `unify_table_status`, `table_status`, `table_is_incomplete`, `unify_skeleton` (:4189-4390), `tbl_variant_table`
  (:5977-6020), `is_tabled`, `tbl_implementation` (:7302-7342), the node cache `new_node_array`, `start_node_id`, `start_node_array`, `get_start_node`, `set_start_node` (:12348-12437), and
  `pl-trie.h`'s `isTriePtrValue`, `triePtrValue`, `valueTriePtr` and `pl-trie.c`'s `value_trie`. The 13 predicates: `$tbl_variant_table/6`, `$tbl_abstract_table/6`,
  `$tbl_moded_variant_table/6`, `$tbl_existing_variant_table/5`, `$tbl_local_variant_table/1`, `$tbl_global_variant_table/1`, `$tbl_variant_table/1`, `$tbl_table_status/2,4`,
  `$tbl_table_pi/2`, `$tnot_implementation/2`, `$tbl_implementation/2`, `$is_answer_trie/2` (registered in `PL_predicates_from_tabling`, src/pl-ext.jl needs no edit).
- **DIVERGES (representation and single-thread; each with its place in src/pl-tabling.jl, nothing here changes an answer):**
  1. A trie reference is the trie's serial in `gd.tries` (0: none); `ld.tabling.variant_table` is that serial. EVERY table trie is registered at creation (the variant table by
     `trie_symbol`, an answer trie by TB1's `trie_serial!`), so a table trie's serial is 1 or more and `DV_DELETED` is -1 (audit D-0475 item 5, option A).
  2. The node value of a private variant-table node is a trie POINTER VALUE `(serial << 3) | 7` (`TRIE_PTR_TAG`, pl-trie.h:201-211): `isTriePtrValue`, `triePtrValue`, `valueTriePtr`. The
     trie needs to find an answer trie from the variant table alone, so `trie.registry` (a field of TR1's `trie`) is `gd.tries` shared by reference; `release_variant_table_node` reads it.
  3. A `node_array` is a growable `Vector{Int}` of node ids indexed by `start_id` (no blocks, no concurrent readers); `start_node_ids` is the counter `gd.tabling_start_node_ids` and the cache
     is `ld.tabling.start_nodes` (struct change: src/pl-global.jl, src/pl-setup.jl).
  4. No return-functor cache (`fast_ret_functor` is TB3's): `ret_functor` looks the functor up each time. `unify_trie_ret` builds the `ret/N` term with `PL_unify`; an attributed variable
     in the call (`O_TRIE_ATTVAR`) is TR3's.
  5. Only private tables: `variant_table(ld, true)`, `AT_SHARED` and a shared tabled predicate are refused by name (owner TH1); `claim_answer_table` and `clref` do not exist, so a complete table
     is always unified as its symbol and `unify_table_status` (`O_PLMT`, TR4). `$tbl_global_variant_table/1` always fails (there is no shared table); `$tbl_variant_table/1` is deterministic
     (it names the local table; upstream is nondeterministic over the local and the shared one).
  6. `get_answer_table` does not retry after a stack overflow (the kernel stacks grow): the retry loop of pl-tabling.c:3085-3228 is a single pass.
- **Refused by name, each with its owner** (`tbl_refuse`, a `NotPortedError` whose third field is the owner; `refusal:src/pl-tabling.jl::tbl_refuse::what` in docs/r2_owners.tsv): only the
  worklist branch of `reset_answer_table` stays refused (owner TB5, see the TB2 section); the create path (`unify_fresh` with `create`), the worklist branch of `unify_table_status` and the
  closure-less `$tbl_variant_table/6` (`get_procedure_resolve`) are real calls, and the two tripwires (`tripwire_incomplete_subgoals`, `tripwire_scc_subgoals`) refuse only past a limit TB8 sets;
  delay info on an answer node (`release_answer_node`) TB4; an IDG node (`complete_or_invalid_status`, `is_answer_trie`, `idg_init_variant`, `idg_add_edge` inlined as their guards) TB6; a monotonic predicate
  (`inner_is_monotonic`) TB7; the subgoal-size tripwire (`tbl_pred_tripwire`) TB8; a tracked table (`tt_abolish_table`) TB9; shared tables and a symbol value TH1. NOT TB1 (owner TB5):
  `abolish_table`, `empty_variant_table`, `clear_variant_table`, `reset_table_bulk`, `destroy_answer_trie`, `delayed_destroy_table` and the orphan code (pl-tabling.c:2700-2950, :4472-4690).
- **Merge with TR1 (APPLIED on the stack, batch 2: TR1's stub `tbl_release_node` is gone):** `trie.worklist` widens by `Int` (`trie.predicate` was already `Union{Nothing, definition{T}}` from TB0); `trie.registry` is new (the last field, `trie_create` passes `trie{T}[]`);
  `trie_symbol` registers a trie only when its serial is 0; `release_value` and `unify_value` gain the pointer-value branch (a table node's value is a pointer value, not a symbol: release destroys a symbol-less answer trie, unify gives its symbol). test_trie_swipl.jl's release_node rows now read TB1's answers (a symbol value: `NotPortedError` owner TH1; a node with delay information: owner TB4), and the manifest keeps one `tbl_release_node` entry (TB1's). TR4 (stacked after) threads the database through `trie_empty`/`trie_destroy`/`trie_delete` (for `trie_discard_clause`); `release_node` and `release_value` have none, so TB1's table releases use `table_trie_empty` / `table_trie_destroy` (src/pl-tabling.jl: `empty_trie` / `trie_destroy` without the discard; a table trie with a compiled clause is refused by name, owner TB3, which threads the database through the release chain).
- **Pinned from the oracle:** 55 rows (6 before any table exists, 49 after) of test/core_lang/test_tabling_variant_swipl.jl (swipl 10.1.20, two identical runs). Two pinned calls end swipl itself and have no row (an unbound variant to
  `$tbl_existing_variant_table/5`, `$tbl_table_pi/2` of the variant table); the kernel raises or fails there by its own code, untested.
- **To verify at the gate (unverified by construction):** the compile of the 830 lines (handoff2 lists the likely first failures); `trie_lookup_abstract`'s return `(rc, node)` and the location
  `-(t + 1)`; the rows of tvl06 (`trie_gen/3` over the variant table needs `unify_value`'s pointer-value branch, TR1 edit 5); the `permission_error` indicator of tvn03-tvn07 (swipl prints
  `tv_q/1` without the module).
- **gd threaded through the release chain (TAB1 stack, batch 3; replaces the batch-2 interim form):** since TR4 `trie_empty`, `trie_destroy`, `trie_delete`, `trie_clean`, `empty_trie` and `set_trie_value_word` take the
  database (`trie_discard_clause` retracts the compiled clause through it); upstream reaches it through the process-wide state. TB3 compiles answer tries, so the release chain gets the database too: `release_node`, `release_value`,
  `clear_node`, `clear_nodes`, `trie_clear_nodes`, `destroy_node`, `prune_node`, `prune_trie`, `prune_error`, `trie_release_value` (src/pl-trie.jl) and `tbl_release_node`, `release_variant_table_node`, `release_answer_node`,
  `reset_answer_table`, `prune_answer_cluster` (src/pl-tabling.jl) take `gd` as first argument. `reset_answer_table` calls `trie_empty(gd, atrie)` and `release_value` `trie_destroy(gd, t)` as upstream does;
  the interim `table_trie_empty` and `table_trie_destroy` (and their named refusal, owner TB3) are gone. `insert_child` keeps its arguments: its failure path (`destroy_node` after a failed `add_child`) is left out,
  `add_child` always returns true here (no resource error).
- **ORIGINAL (no upstream counterpart):** `tbl_refuse`, `trie_serial!`, the field `trie.registry`, `gd.tabling_start_node_ids`.

Tests: test/core_lang/test_tabling_variant_swipl.jl (the pins above, the white-box state of the two tables the test makes with `get_answer_table(AT_CREATE)` and `TRIE_COMPLETE`, a live comparison
when swipl is on PATH); the `DV_DELETED` row of test/core_lang/test_tabling_state_swipl.jl; manifest rows in test/static_analysis_manifest.jl; mutants in tools/mutants/TB1.py.

## TAB1 TB2 — worklists, SCCs, completion and the engine hooks of tabling (R2, swipl-devel 18168e62)

What TB2 adds (pin `18168e629eab`, oracle swipl 10.1.20; written edit-only by six relay agents on branch wip/tb2: NOTHING was compiled or run when this
block was written, every claim below is UNVERIFIED until the gate).
- **UPSTREAM:** `src/pl-tabling.c` (src/pl-tabling.jl): the components (`new_component` … `merge_one_component`), the worklists and worklist sets, the answer and
  suspension clusters with the suspension index (`sindex_*`, `scp_index`), `$tbl_pop_worklist/2`, the `$tbl_wkl_*` predicates, `$tbl_wkl_work/6`
  (non-deterministic), completion (`table_complete_all`, `$tbl_table_complete_all/3`, `$tbl_leader_complete/4`, `tbl_leader_finished`), freeing
  (`$tbl_free_component/1`, `$tbl_table_discard_all/1`), inspection (`$tbl_scc/1`, `$tbl_scc_data/2`, `$tbl_worklist_data/2`, `$tbl_wkl_table/2`),
  `tbl_reset_add_answer`; `src/pl-cont.c` `push_continuation_list` (src/pl-cont.jl); the ENGINE (src/pl-wam.jl): the `dtbl_reset6` branches of
  `I_RESET` (pl-vmi.c:5768-5798) and `I_EXITRESET` (:5812-5826), `I_CALLCLEANUP`'s `arity < 5` exemption (:4823-4845) and `callCleanupHandler`'s
  arity-5 case for `'$tbl_leader'/5` (pl-wam.c:873-944).
- **DIVERGES (TAB1 TB2):** a worklist or component handle is an integer index into `ld.tabling.pointers` (upstream: the C address,
  `PL_unify_pointer`); `wkl_step_state` (the state of `$tbl_wkl_work/6`) keeps an answer as a trie node id, member numbers from 0, `SINDEX_MAX+1` keys
  with slot 1 unused, and lives in a pool record (`ld.tabling.wkl_states`); `$tbl_wkl_work/6`'s mark is a local `Mark`; suspension keys come from
  dereferenced arguments; a sindex cursor's link is the vector itself; freed clusters are emptied by `empty!`; `unify_leader_clause` returns
  `(rc, is_trie)` and unifies a trie by TR4's `unify_trie` (`compile_trie` 0 is false); `wls_reeval_complete` refuses an IDG table (TB6's);
  `unify_cluster` takes the answer trie; `$tbl_worklist_data/2` unifies 0 for a worklist without a component; `$tbl_wkl_table/2` and
  `$tbl_wkl_answer_trie/2` unify the trie by `unify_trie`; `$tbl_pop_worklist/2` has no `scc->simplifications` test because the pin defines
  `O_AC_EAGER` (pl-tabling.c:71); `push_continuation_list` keeps dereferenced locations; `callCleanupHandler`'s assert on `FUNCTOR_dtbl_leader5` is a
  name check that raises; `tbl_reset_add_answer` takes the frame's index.
- **DIVERGES (named refusal, `reset_answer_table`'s worklist branch):** upstream (pl-tabling.c:2640-2652) destroys the depending worklists
  (`destroy_depending_worklists`), the delay info of a worklist with `undefined` answers (`destroy_delay_info_worklist`), clears `TRIE_ABOLISH_ON_COMPLETE` and calls
  `free_worklist`. The Julia twins (`destroy_depending_worklists`, `free_worklist`, TB4 and TB2) take the engine `ld` (the pointer table `ld.tabling.pointers`, `free_cluster`),
  while `reset_answer_table(gd, atrie, flags)` and the release chain above it (`release_node`, `tbl_release_node`, `release_variant_table_node`) carry only `gd`, and `gd` holds no link
  to its `ld`. So `reset_answer_table` on a table that still has a worklist throws `NotPortedError` (what: the worklist branch; owner "TB5"). It can fire only for an abolish of a
  table under evaluation (a live worklist: `abolish_all_tables` or `abolish_table_subgoals` inside a tabled call); a complete or fresh table never has one. What is needed: an `ld`
  reaching the chain (an `ld` argument threaded through the release chain, or a GD-to-LD reference): TB5's abolish callers hold the engine. OWNER ASSIGNMENT (dispatcher decision): the call from this
  branch to `destroy_depending_worklists` and `free_worklist` is TB5's (batch 4); wip/tb5 calls `reset_answer_table(atrie, flags)` with two arguments, the stack's is
  `(gd, atrie, flags)`: the call sites to change are in evidence/TAB1/stack4_handoff5.md (batch-4 carry list); the r2_owners row of `tbl_refuse` names TB5.
- **DIVERGES, the engine edits** (all relays of the pin's code, src/pl-wam.jl and src/pl-cont.jl): the `dtbl_reset6` branch of `I_RESET`
  (pl-vmi.c:5768-5798) strips the module colon, tests `call_continuation/1`, calls `push_continuation_list` (pl-cont.c:586-626) and, when that returns
  nothing, raises the pending exception or meta-calls `call_continuation/1` in module system through the loop's own `mcall_cont` path (the frame is pushed
  after `argFrameP(lTop, 0)` is set); the branch of `I_EXITRESET` (:5812-5826) calls `tbl_reset_add_answer(ld, FR)` (it takes the frame's index, pl-tabling.c:4934),
  then `discardChoicesAfter(ld, FR, FINISH_CUT)` when it answers true, raises the exception, or continues at `shallow_backtrack`; `I_CALLCLEANUP` exempts
  arity 5 from the callable test (`icc_arity < 5`, pl-vmi.c:4823-4845); `callCleanupHandler` handles `'$tbl_leader'/5` with `arg_cleanup = 0` and a fresh
  `catcher` term unified by `unify_finished`, then calls `tbl_leader_finished(ld, argFrameP(f.base, 3), catcher, argFrameP(f.base, 0), argFrameP(f.base, 2))`
  instead of `call_term` (pl-wam.c:873-944). The two refusals of the dtbl_reset6 branches leave docs/r2_owners.tsv. src/pl-vmi.jl:35 still cites the OLDER pin
  numbering (`I_RESET` :5754, `I_EXITRESET` :5801, shared with `I_CALLCONT`/`I_SHIFT`): untouched, test_cont_boot_swipl.jl compares that tail's order; the
  cites in src/pl-wam.jl are the pin's lines, checked.
- **Ownership of two predicates:** `$tbl_wkl_negative/1` and `$tbl_wkl_is_false/1` are TB4's by decision (the dispatcher, handoff 3); TB2 carries interim copies
  (`pl_tbl_wkl_negative1_va`, `pl_tbl_wkl_is_false1_va`, registered), the stack gate keeps one copy and drops the other's two manifest lines; their rows stay in
  docs/r2_owners.tsv with owner TAB1 and a note naming TB4.
- **Interface choices at the stack:** `answer_is_conditional` is called as TB4's `(gd, atrie, nid)` (TB3 defines `(tr, nid)`); `tbl_unify_answer`, `unify_dependency`,
  `idg_set_current_wl` are TB3's (removed from TB2); `set_idg_current` must return true while `ld.tabling.idg_current == 0` (`tbl_leader_finished` relies on it).
  `set_idg_current` takes `nothing` (NULL, an unbound `OldCurrent`) as upstream does. `'$idg_set_current'/2` (`pl_idg_set_current2_va`, called by `'$tbl_leader'/5`) is a minimal port
  of pl-tabling.c's function body added with batch 3: TB6 supersedes it with the real IDG register.
  `'$idg_add_edge'/1` (`pl_idg_add_edge1_va`, called by `tnot/1`) is added the same way: with no IDG register it succeeds, as upstream with a NULL current node.
  Also added with batch 3 (each is called by TB2's completion path and was refused or absent): TB5's `destroy_answer_trie`, `delayed_destroy_table` and the orphan sweep
  (`sweep_orphan_dynamic_tables`, TB5 supersedes them with `abolish_table`); `droppable_table` and `drop_intermediate_tables` refused by name (owner TB8, flag `table_drop_intermediate`);
  TR4's `trie_discard_nodes` and `trie_clause_refers_to_nodes` (pl-trie.c:352-395; and `trie_restore_nodes` (:398-441; a discarded trie is restored by a query of `trie_gen_compiled/2` on its clause, `get_trie_nodes` calls it: `$tbl_answer/3` on a completed table); the database is an argument of both).
- **Assumed from other TAB1 steps** (called by contract): TB1 `destroy_answer_trie`, `sweep_orphan_dynamic_tables`; TB3 `tbl_unify_answer`,
  `unify_dependency`, `idg_set_current_wl`; TB4 `answer_is_conditional(gd, atrie, nid)`, `$tbl_wkl_negative/1`, `$tbl_wkl_is_false/1` (TB2 holds copies
  until the stack gate keeps one); TB6 `set_idg_current`; TB8 `droppable_table`, `drop_intermediate_tables`; TR1/TR4 `unify_trie`, `compile_trie`,
  `trie_single_value_node`, `trie_maybe_discard_nodes`.
- **Tests:** test/core_lang/test_tabling_worklist_swipl.jl (16 rows: left recursion `tw_path/2`, mutual recursion `tw_ev/1`-`tw_od/1` and
  `tw_r1/2`-`tw_r2/2`, pinned from swipl 10.1.20 at the pin); the static-analysis manifest holds every new function (test/static_analysis_manifest.jl).
- **Owners:** docs/r2_owners.tsv loses the rows TB2 ports (`$tbl_pop_worklist/2`, `$tbl_wkl_add_suspension/2,3`, `$tbl_wkl_make_follower/1`,
  `$tbl_wkl_work/6`, `$tbl_table_complete_all/3`, `$tbl_leader_complete/4`, `$tbl_wkl_table/2`, the two `dtbl_reset6` refusals); the generated R2
  status and code graph are regenerated by `tools/port_check.jl --write-inventory` at the gate.

## TAB1 TB5 — abolish and reclaim of the tables: `abolish_table`, `clear_variant_table`, `untable_from_clause`, the two `$tbl_*` predicates over them (R2, swipl-devel 18168e62)

Written edit-only by two agents on branch wip/tb5 (TB5, TB5b): NOTHING was compiled or run, every claim below is UNVERIFIED until the gate.
- **UPSTREAM files:** `src/pl-tabling.c` (abolish_table, destroy_answer_trie, delayed_destroy_table, orphan_dynamic_table, delete_dynamic_table, collect_dynamic_children,
  delete_orphan_dynamic_tables, sweep_orphan_dynamic_tables, destroy_delay_info_table, reset_table_bulk, sort_table_values, empty_variant_table, clear_variant_table,
  clearThreadTablingData, untable_from_clause, `$tbl_destroy_table/1`, `$tbl_abolish_local_tables/0`: src/pl-tabling.jl, the block before `PL_predicates_from_tabling`'s tuple),
  `src/pl-trie.c` (`get_trie_from_node`, `release_trie_value`), `src/pl-proc.c` (the callers of `freeCodesDefinition!` that hold the database: src/pl-proc.jl `setDynamicDefinition!`,
  `resetProcedure!`), `boot/tabling.pl` (`abolish_all_tables`, `abolish_private_tables`, `abolish_shared_tables`, `abolish_table_subgoals`, `abolish_module_tables`, `untable`: loaded
  as is, they call the two predicates).
- **DIVERGES (representation only; each with its place):**
  1. The tables of a thread are `gd.tries[ld.tabling.variant_table]`: `get_trie_from_node` returns that trie for a node of the private variant table where upstream walks up to the
     root chunk of the node; a shared variant table (`TRIE_ISSHARED`) raises through `tbl_refuse` with the owner TH1, so do the `O_PLMT` branches of `abolish_table`
     (`take_trie`, `drop_trie`), `destroy_answer_trie` and `clear_variant_table` (`ld == NULL`, the shared table).
  2. `release_trie_value`: upstream unregisters the trie's symbol when it has one (the atom GC then frees it) and destroys it otherwise; the kernel has no atom reference counts, so
     a trie that has a symbol is left to Julia's collector and one without is destroyed at once. TR1's `release_value` must call it (TB1's tr1_edits item 4 said "nothing to do").
  3. The IDG parts are TB6's: `orphan_dynamic_table` answers false for every table (`WL_DYNAMIC` is written only by TB6), `collect_dynamic_children`, `reset_table_bulk` and
     `empty_variant_table` raise through `tbl_refuse` for a table with an IDG node or private IDG nodes with shared children; no `idg_release_registry`, `idg_registry_release_n`,
     `idg_unlink_concurrent_table` call exists yet.
  4. `empty_variant_table` has one path for the private table: the values come from `trie_empty_take`, are sorted by `sort!` (a table value is `(serial << 3) | 7`, so the order is the
     creation order; upstream sorts the addresses with an LSD radix sort for the cache), reset in that order, then released; upstream's malloc-failure fallback is the second branch.
  5. `clear_variant_table(ld)` works on the thread's variant table and its start-node cache (upstream takes the two pointers; `ld == NULL` is the shared table); the reference count is
     the trie's `references` without atomics; `PL_unregister_atom(vtrie->symbol)` is not done; `free_node_array` is dropping the vector. `clearThreadTablingData` keeps its `exit`
     argument for the callers.
  6. `sweep_orphan_dynamic_tables`: upstream's callback `collect_orphan_dynamic_table(node, ctx)` is a closure over the buffer `b`; `destroy_delay_info_table(gd)` returns the
     `map_trie_node` callback `map(tr, nid)`.
  7. `untable_from_clause(gd, ld, cl)` takes the database and the local data and reads the first instruction of the clause through `decode`; `fatalError` is an `error`. **The call
     sites are written on the S09 stack:** upstream calls it from `unloadFile` (pl-srcfile.c:1476) and `endReconsult` (:1544, `delete_old_predicates`); the kernel's `unloadFile` and `delete_old_predicates` (src/pl-srcfile.jl) call `untable_definition_clauses` (ORIGINAL: the loop of
     pl-srcfile.c:1460-1478) where upstream calls `untable_from_clause`. The row is in docs/r2_owners.tsv (the LB6 reconsult row).
  8. `setDynamicDefinition!(gd, def, isdyn)` and `resetProcedure!(gd, proc, isnew)` carry the database (upstream's `freeCodesDefinition(def)` reaches `LD`/`GD` from globals): one shared
     body each (`_setDynamicDefinition!`, `_resetProcedure!`, `gd::Union{Nothing,PL_global_data}`); the 2-argument methods stay for callers without a database (src/pl-ext.jl boot,
     src/precompile_workload.jl, tests) and pass `nothing`, which selects the 2-argument `freeCodesDefinition!` (it still refuses a wrapped predicate by name, owner TAB1).
- **MERGE HAZARDS (the stack of wip/tb1, wip/tb5, TB2-TB4):** (a) the tuple of `PL_predicates_from_tabling` gains lines in TB1 and TB5: keep both sets; (b) the manifest block of TB5
  sits before `# AUTOLOAD1 A4` and TB1's after `setMonotonicMode`: no overlap, but both edit the same tuple; (c) the foreign-row count pin of test/db/test_boot_image_swipl.jl is
  lowered by TB1 and by TB5 (the stack's value is the base minus both counts); (d) this section and TB1's are inserted at nearly the same place of docs/architecture.md; (e) the interfaces
  TB5 assumes (`value_trie`, `valueTriePtr`, `reset_answer_table(atrie, flags::Int)`, `table_is_incomplete`, `tbl_refuse`, `reset_global_worklist`, `reset_newly_created_worklists`,
  `destroy_delay_info_worklist`, `map_trie_node(tr, nid, map)`, `trie_empty_take`, `trie.registry`) are the names of the parallel steps; the first compile names any that differ.
- **ORIGINAL (no upstream counterpart):** `_wl_is` (the sentinel test of a worklist slot that holds an `Int`), `untable_definition_clauses`.
- **KNOWN DIFFERENCE, a shared table (TB5-A9; owner TH1; checklist item).** swipl 10.1.20 (`:- table sp/1 as shared.`, probed): the table is in `'$tbl_global_variant_table'/1`;
  `'$tbl_destroy_table'(T)` answers true and the table stays in the global variant table with status `fresh`; `abolish_shared_tables`, `abolish_all_tables` and
  `abolish_private_tables` leave it so. The kernel has no shared tables: a trie with `TRIE_ISSHARED` is refused by name (`NotPortedError`, step TH1). The refusal that raises
  is `get_trie_from_node`'s, which `abolish_table` calls first and which reads the same flag of the same trie, so the refusal written in `abolish_table` itself is behind it. Measured over the white-box rows of the file (S3p counters, reverted): the `TRIE_ISSHARED` test in `abolish_table` is reached 6 times with the flag set 0 times; the guard of `get_trie_from_node` is reached 12 times with the flag set once (the row, raising). Case analysis: nothing between the two tests writes the flag, so the branch in `abolish_table` is true only where `get_trie_from_node` has already raised, and is a no-op otherwise. TB5-A9 is a candidate EQUIVALENT, left to the audit to rule; src untouched for it. The row
  "abolish_table of a shared table is refused by name" in test/core_lang/test_tabling_abolish_swipl.jl pins the exact text that raises and that nothing is touched; TH1 replaces
  both refusals with `take_trie`/`drop_trie` and the row with swipl's answer above.
- **The call sites of `untable_from_clause` (TB5-U1, TB5-U5; item 7 above).** Before the S09 stack no kernel function called `untable_from_clause` or `untable_definition_clauses`; test/core_lang/test_tabling_abolish_swipl.jl
  calls them directly (events pinned from swipl's reload of a file that loses its `'$tabled'/2` clauses; the failing-listener row is kernel-only and pins the kernel's own answer).
  The rows led to two lookups of these two functions being corrected (the functions have no src caller): the `'$tabled'` test now compares the definition's `sym_key` with the `sym_key` of the name (before: a built-in atom word under an id the table spells `dtabled`), and the procedure is looked up by the name's `sym_key`, which is what `isCurrentProcedure` takes (before: an atom word). Both now use the idiom of the rest of the file (`sym_key(mk_sym(T, :name))`, `sym_key(_atom_value(ld, nameFunctor(...)))`). The call sites of the S09 stack (`delete_old_predicates`, `delete_pending_clauses`) reach the corrected lookups.
- **Deferred, each with its owner:** the abolish of a table under evaluation (`delayed_destroy_table` sets `TRIE_ABOLISH_ON_COMPLETE`; the completion code that reads it is TB2), the
  depending worklists and the delay info back-references (TB4), the IDG registry (TB6), the shared tables (TH1), the answer discard (test_answer_discard.pl: compiled tries, TB3).
- **To verify at the gate:** the second `'$tbl_destroy_table'(T)` on a trie the first call destroyed (swipl answers true: the pin row abd02; the kernel's `trie_delete` of a node id the
  first call pruned must be harmless); `untable/1` needs the `table` wrapper of TAB1's pl-wrap.jl (the abu rows are gated on `$wrap_predicate/5`).

Tests: test/core_lang/test_tabling_abolish_swipl.jl (pins from the 10.1.20 oracle, generated by evidence/TB5/gen/ab_gen.py; a live comparison when swipl is on PATH; direct white-box
rows); manifest rows in test/static_analysis_manifest.jl; mutants tools/mutants/TB5.py.

## TRIE1 — the 19 trie predicates of pl-trie.c and the TAB1 step that ports each (audit D-0453 items 1 and 3, owner rows in docs/r2_owners.tsv; edit-only, nothing was compiled)

TAB1 ports pl-trie.c whole (audit D-0453), in three steps; the owner of every pl-trie.c row is TRIE1 (`cfile:pl-trie.c`). `BeginPredDefs(trie)` of the pin 18168e62
(src/pl-trie.c:5196-5219, read with `git show 18168e629eab:src/pl-trie.c`) registers these 19; `PRED_IMPL` lines at :2492-:5155:

| step | predicates (upstream order of the `PRED_IMPL`s) | state |
|---|---|---|
| TR1 (trie core) | `trie_new/1`, `is_trie/1`, `trie_destroy/1`, `trie_insert/3`, `trie_insert/2`, `$trie_insert_abstract/3`, `trie_update/3`, `trie_insert/4`, `trie_delete/3`, `trie_lookup/3`, `trie_term/2` (11) | written on wip/tr1, in the TR1 gate |
| TR2 (enumeration, properties, nested tries) | `trie_gen/3`, `trie_gen/2`, `$trie_gen_node/3`, `$trie_property/2`, `trie_insert_insert/3`, `trie_lookup_gen/3`, `trie_lookup_delete/3` (7) | after TR1 |
| TR4 (compiled tries) | `$trie_compile/2` (pl-trie.c:5155), and the system predicates `trie_gen_compiled/2,3` that `initTries` creates (:5233-5243, not in the table) | written on wip/tr4 (edit-only), after TR3 |

Seven of the 19 have an exact `pred:` row (`is_trie/1`, `trie_lookup/3`, `trie_term/2`, `trie_gen/2`, `trie_gen/3`, `$trie_gen_node/3`, `$trie_property/2`: they are called by a scanned
boot or library file); TR1 removes the first three, TR2 the other four. The other 12 (`trie_new/1`, `trie_insert/2`, `trie_insert/3`, `trie_insert/4`, `trie_update/3`, `trie_delete/3`, `trie_destroy/1`,
`$trie_insert_abstract/3`, `trie_insert_insert/3`, `trie_lookup_gen/3`, `trie_lookup_delete/3`, `$trie_compile/2`) have no `pred:` row on purpose (none is called by a scanned file, D-0448 item 1);
the `cfile:pl-trie.c` row gives them their owner. TAB1 owns the tables (pl-tabling.c), TRIE1 the trie (D-0453 item 1); the node representation is an arena of integer node ids
shared with TB0's structs (item 3; the DIVERGES line is TR1's, written with its code).

- **`trie_insert_insert/3`, `trie_lookup_gen/3`, `trie_lookup_delete/3`** are inside `#if O_NESTED_TRIES` (pl-trie.c:5213; the code at :4355-4461 is `#ifdef`). No file under src/ or cmake/ at the pin
  defines `O_NESTED_TRIES`, and the pin build has none of the three (`predicate_property(system:H, defined)` fails for each, probed 2026-11-09 on ~/.local/swipl-pin1-18168e62); the other 16
  are defined there. TR2 owns the three; whether it ports the compiled-out code or records them as absent from the build is raised to the audit.
- **TR3 (`O_TRIE_ATTVAR`, pl-trie.c:99 and the guards after it) has no predicate of its own**: it changes the insert, lookup and gen bodies the steps above write (audit D-0453 item 5).

## WRAP1 — calling a wrapped predicate: the closure branch of `I_CALL1`/`I_CALLN`, `S_WRAP`, `S_CALLWRAPPER`, the wrap predicates, `write_closure` (R2, pin 18168e62, edit-only)

UPSTREAM: swipl-devel 18168e629eab — pl-vmi.c (`i_metacall_common` :5484-5680 with the closure branch :5488-5520 and :5661-5663; `S_WRAP` :3557-3578;
`S_CALLWRAPPER` :3610-3632), pl-wrap.c (:50-78 `write_closure`, :406-556 the four predicates). Written EDIT-ONLY over the parallel writers: NOTHING was compiled or
run when this block was written; every claim is UNVERIFIED until the gate.
- **Ported:** the closure branch of `i_metacall_common` and `i_metacall_args` (src/pl-wam.jl, `mc_clo`); `S_WRAP` and `S_CALLWRAPPER` (src/pl-wam.jl `@label S_WRAP`,
  `@label S_CALLWRAPPER`); `supervisor_crefs` and `innermost_supervisor` (src/pl-wrap.jl); `unwrap_predicate/2`, `$wrapped_predicate/2`, `$wrapped_implementation/3`,
  `$closure_predicate/2` (src/pl-wrap.jl, in `PL_predicates_from_wrap`); the `write_closure` hook in `writeAtom` (src/pl-write.jl). `S_TABLED` stayed a TAB1 refusal at that time; it has a body since TAB1 TB3.
- **DIVERGES (all representation):**
  1. The closure's number is the copy's `impl_foreign_function` (src/pl-wrap.jl `unify_closure`, `cdef.impl_foreign_function = length(gd.closure_refs)`): upstream's `impl` union
     holds `impl.closure` (`wrapped.predicate`, `wrapped.supervisor`) in the copy, so `impl.any.defined` is true for a closure definition and `S_WRAP` reads the union in place.
     Here `_impl_any_defined` (src/pl-proc.jl) reads `impl_foreign_function != 0`, and `S_WRAP` finds the record by `gd.closure_refs[DEF.impl_foreign_function]`. No `definition` field was
     added (a struct change costs every predicate a word and restarts the daemon). The closure's copy never runs a foreign function: `S_WRAP` switches `DEF` at once.
  2. A supervisor's clause-reference operands index a side table, so after `S_WRAP` (frame predicate = the wrapped one, running supervisor = the closure's) `S_TRUSTME`, `S_LIST` and
     `S_CALLWRAPPER` find the table of the RUNNING supervisor by `supervisor_crefs(gd, DEF, PCc)` (src/pl-wrap.jl:187; `def.codes_crefs` when `PCc === def.codes`, else the wrapper chain's
     `closure.supervisor_crefs`), where upstream's operands are the clause references. `unwrap_predicate/2` installs both code and table back. ORIGINAL, no upstream counterpart.
  3. A non-deterministic foreign predicate that is wrapped retries (`shallow_backtrack`, `deep_backtrack`, src/pl-wam.jl:5361, :5476) in `innermost_supervisor(gd, DEF)` (src/pl-wrap.jl:207):
     the kernel re-derives a foreign frame's code by `DEF.codes`, which for a wrapped predicate is the wrapper; upstream's choice point holds the code pointer. ORIGINAL.
  4. (CLOSED by S13CQ.) `write_closure` (src/pl-wrap.jl) is the `write` hook of `closure_blob` and writes raw, as upstream's `Sfprintf`; it closes TAB1-min DIVERGES item 4.
  5. `get_procedure_resolve_head` (src/pl-wrap.jl:341) is `get_procedure`'s `GP_RESOLVE` arm without `GP_NAMEARITY` (a head), which the kernel's `get_procedure` has only for `GP_DEFINE`. ORIGINAL.
  6. `$wrapped_predicate/2` builds `Name-ClauseRef` with `PL_unify_functor`/`PL_unify_arg` where upstream uses `PL_unify_term`; `$wrapped_implementation/3` builds the goal by `unify_wrapped`.
- **NOT done (owner WRAP1b):** the 2-argument `freeCodesDefinition!` refusal (docs/r2_owners.tsv row 271; TAB1-min DIVERGES item 3): `setDynamicDefinition!` (~10 callers in four files),
  `resetProcedure!` and `setThreadLocalDefinition!` lack `gd`. WRAP1b: thread `gd` through those callers, after TR1/TB0/def1 land. Until then `dynamic/1` or `abolish/1` of a wrapped predicate
  raises by name.
- **Closes (when the gate is green):** docs/r2_owners.tsv rows 104 (`pred:$wrapped_implementation/3`), 145 (`pred:unwrap_predicate/2`), 218 and 219 (the `S_WRAP` and `S_CALLWRAPPER` refusals). The two predicates
  `$wrapped_predicate/2` and `$closure_predicate/2` had no row and are ported here, so need none.
- **Left out (unchanged):** the closure blob's `release` (no atom GC: closures live in `gd.closure_refs` for ever), the GC walker's `setStartOfVMI` comment of `S_CALLWRAPPER` (no GC walker reads `DEF`).

Tests: test/core_lang/test_wrap_swipl.jl (+ .pl/.out), pins from the oracle swipl 10.1.20 (18168e62). Mutation list: tools/mutants/WRAP1.py is a LATER step.

## TAB1 TR1 — tries: pl-trie.c's trie, its children blocks, node allocation, the indirect table, the lookups and the trie blob (part A; swipl-devel 18168e62, edit-only: NOTHING was parsed, loaded or run when this block was written, the gate decides)

UPSTREAM: swipl-devel 18168e629eab — `src/pl-trie.c`, `src/pl-trie.h`, `src/pl-indirect.c` (the indirect table), `src/pl-indirect.h` (`indirect_table`), `src/pl-tabling.c` (`tbl_release_node`, a refusal) and `src/pl-termwalk.c`
(the `AC_TERM_WALK_POP` agenda). Ledger line (PIN1): pl-trie.c is a FIRST port at the pin, no earlier pin; the `# UPSTREAM:` lines of src/pl-trie.jl (pl-trie.c, pl-trie.h, pl-indirect.c, pl-tabling.c, os/pl-table.h) and of src/pl-incl.jl
(pl-trie.h, pl-indirect.h) cite 18168e62. Design and line ranges: lk-channel evidence/TAB1/tr1_state.md and tr1_partA_status.md (audit D-0453 Q3, Q5).

Part A is the algorithm file and its records; part B (the PRED_IMPLs `trie_new/1`, `trie_destroy/1`, `is_trie/1`, `trie_insert/2,3,4`, `trie_update/3`, `trie_delete/3`, `'$trie_insert_abstract'/3`, `trie_lookup/3`,
`trie_term/2`, `unify_trie_term`/`unify_key`, the value helpers and the registration table `PL_predicates_from_trie`) is in src/pl-trie.jl after the part A code (B1 values, B2 unification, B3 predicates; items 12-17); the swipl-compared test file of the predicates (test_trie_preds_swipl) is part B5.
- **Ported:** src/pl-incl.jl (TN_*, TRIE_*, TRIE_LOOKUP_*, TAGEX_* of the tries, `trie_child`, `trie_children_block`, `trie_node_chunk`, `trie_node`, `indirect_table`, `trie`); src/pl-trie.jl (`trie_create`, `trie_destroy`, `trie_empty`,
  `trie_empty_take`, `trie_clean`, the children and blocks, node allocation in both modes, `clear_node`, `prune_node`, `prune_trie`, `insert_child`, `follow_node`, `prune_error`, the indirect table, `trie_lookup_abstract`,
  `trie_lookup_flat`, `trie_insert_flat`, `is_ground_trie_node`, `map_trie_node`, `stat_node`, `stat_trie`, `trie_table_size`, the trie blob and `get_trie`); src/pl-termwalk.jl (`cell_agenda_P`: `initCellAgenda_P`, `nextCellAgenda_P!`,
  `pushWorkCellAgenda_P!`, `pushWorkCellAgenda_P0!`, `clearCellAgenda_P!`); src/pl-global.jl (`tries`) and src/pl-setup.jl (`initTries!` before `initWrap!`, pl-setup.c:149).
- **DIVERGES (representation only unless said), each owner TR1 unless named:**
  1. **Arena ids** (audit D-0453 Q3): a node, a children block and a node chunk are Julia records; a node is named by its id in `trie.nodes` (id 1 the root, 0 upstream's NULL), a block by its id in `trie.blocks`, and
     `trie_node.children` holds `0` (none), `(id<<1)|1` (a single child, upstream's TRIE_SINGLE_CHILD tag) or `bid<<1` (a block): `single_child_code`, `children_block_id`, `block_code` (src/pl-trie.jl:110-114; records
     src/pl-incl.jl:1353-1445). The positions in a block are 1-based, `block_find` returns 0 where upstream returns -1 (src/pl-trie.jl:268), `child_hash` is the 64-bit multiplicative hash on `UInt64`. A freed chunk node stays in the arena on the head
     chunk's free list (linked through `parent` as upstream), a freed individual node's id goes on `trie.free_ids` (src/pl-trie.jl:612, :672).
  2. **No atom reference counts and no atom-GC** (audit D-0453 Q5): `acquire_key`, `release_key`, `mark_new_key`, `register_chunk_keys`, `release_chunk_keys`, `markAtomsInTries`, `freeZombieTrieChunks` and the global chunk
     list (`link_chunk`, `unlink_chunk`, `gprev`, `gnext`, CHUNK_ZOMBIE handling) are left out; `CHUNK_ZOMBIE` and `CHUNK_REGISTERED` are declared and never set (src/pl-trie.jl:55-60). The chunk bookkeeping that stays
     (`used`, `live`, `free`, `nfree`, `sweep_at`, `bytes`) is what the free-list discipline and `stat_trie`'s sizes need. Removal condition: an atom-GC step.
  3. **No locks** (owner TH1): `lock_children` and `unlock_children` are left out; `TRIE_CONCURRENT` (src/pl-incl.jl:1307) is kept because it decides how nodes are allocated (individually, no chunks: `trie_new/1` sets it) and whether a replaced
     block lingers (`trie.lingering`, freed by `free_lingering_blocks`, src/pl-trie.jl:376, :387).
  4. **Refusals by name** (`TrieRefusal(what, owner)`, src/pl-trie.jl:95, a thrown record): `tbl_release_node` (owner TB1: was a stub here, now TB1's code in src/pl-tabling.jl, see the TAB1 TB1 section); a compiled clause in `trie_discard_clause` (owner TR4, :164-181); (an attributed variable in `trie_lookup_abstract` is no refusal since TR3: item 18); O_PLMT regions (`acquire_trie`, `release_trie`, `tid`, the alloc pool; owner TH1). `release_value` erases a record value (item 12) and does nothing for an atom (not counted; the trie-pointer values are TB1).
  5. **`get_trie_from_node` is left out**: a node does not point to its trie, so `prune_node` takes the trie as an argument (src/pl-trie.jl:794), as every function that upstream gives a node.
  6. **`initTries!` registers the blob only** (src/pl-trie.jl:1367): the mutex stripes are TH1, the procedure lookups at the end of upstream's `initTries` are TR2 and TB1. The blob (`trie_blob`, :1360, NOCOPY, not unique) has no
     release, write, save or load slots; a trie is a record in `gd.tries` and the blob's payload is its serial (as `closure_refs`).
  7. **The indirect table** (pl-indirect.c; `indirect_table`, src/pl-incl.jl:1412, functions src/pl-trie.jl:~903-975): upstream hashes the bytes of an interned float, bigint or string (MurmurHash) and compares header and data; the table here
     holds the VALUES in a per-trie vector, found through buckets keyed by `gnd_key` and compared with `gnd_equal` (the type's identity, so equal values intern to one handle and `1` and `1.0` do not), and a value whose `gnd_key` is `nothing`
     is a WILDCARD held in the `wild` field: a lookup of any value also searches `wild`, and a lookup of a wildcard searches every value (`indirect_table.wild`). The handle is `consTagged(index, tagex)` with the tagex by `number_kind`
     (float, string, else integer); `extern_indirect` returns the value, not a global-stack indirect; no reference counts (a trie never releases a single indirect; `destroy_indirect_table` drops the table).
  8. **The lookups on locations** (src/pl-trie.jl:992-1270): `trie_lookup_abstract(ld, tr, node, k, add, abstraction, vars)` and `trie_lookup_flat` take locations (a global position, or `-i` for slot `i`), not `Word*`, dereferenced by
     `trie_deref` (its own dereference: a numbered-variable cell is final); the abstraction parameter is named `abstraction` because `abstract` is a Julia keyword; the results are TUPLES, `(rc, node)` for `trie_lookup_abstract` and `trie_insert_flat`,
     `(rc, start, node)` for `trie_lookup_flat` (`rc` 1, 0, or the TRIE_* code; upstream returns the int and fills `*nodep`/`*startp`). `vars` is a `Vector{Int}` of locations (a slot's variable is never unbound, so position 0 writes nothing).
     `trie_lookup_flat` takes the databases because the names of the module and of the predicate are read from them. `map_trie_node`'s function returns `nothing` to go on, `stat_trie` returns the statistics (upstream fills `*stats`).
  9. **`stat_trie` counts upstream's bytes**, from `SIZEOF_TRIE_NODE` = 40, `SIZEOF_TRIE` = 152, `SIZEOF_TRIE_CHILD` = 16, `SIZEOF_TRIE_CHILDREN_BLOCK` = 32 and the chunk header 72 (a C file copying the pl-trie.h structs measured them), not what the records take.
  10. **`trie{T}` sits after TB0's tabling structs** (src/pl-incl.jl, after `tbl_worklist`): `worklist` is `Union{Nothing, tbl_worklist{T}}` and `predicate` is `Union{Nothing, definition{T}}` (the TR1 rebase on TB0 widened them); `IDG` stays a `Nothing` slot until TB6 (TB0 leaves the IDG node records to it), a field typed `Any` fails the gate of nonconcrete fields. There is no `alloc_pool` field: only a table's trie has a pool, TB1 adds it with the charges (`trie_new/1` passes NULL).
  11. **`cell_agenda_P`** (src/pl-termwalk.jl:203, `nextCellAgenda_P!` :228): upstream's `term_agenda_P` (`AC_TERM_WALK_POP`) on the cells, with the POP count as the second result of `nextCellAgenda_P!`; the src/pl-termwalk.jl header names the variant.
  12. **Records live in `trie.records`** (part B; src/pl-incl.jl:1464-1465, src/pl-trie.jl:1484-1516): upstream keeps a `record_t` pointer in the node value and tells it from an atom or tagged integer by the low two bits being 0 (`isRecord`); a node value that is a record is `index << 2` into `trie.records` (`new_record_value!`, `record_of_value`, `erase_value!`: a freed slot is `nothing` and on `free_records`), so `isRecord` is the same test. For this the `record{T}` struct MOVED above `trie{T}` in src/pl-incl.jl (a field type must precede it); `variantRecords` (src/pl-rec.jl:363) compares two `record{T}` (the code, `gsize`, `nvars`, the indirects in the type's identity).
  13. **`release_value`, `equal_value`, `intern_value`, `unify_value`, `put_trie_value` take the trie** (src/pl-trie.jl:161, :1522, :1534, :1546, :1559): a record is a slot of the trie, so `release_value(tr, value)` (it was `release_value(value)` in part A); there is no `acquire_key` (item 2). The value of a variant table node (`isTriePtrValue`, the answer trie) is TB1's and is NOT handled (named in `unify_value`'s DIVERGES, src/pl-trie.jl:1543).
  14. **The node handle is an integer** (src/pl-trie.jl:1888, :2041): `trie_insert/4` hands out `(trie.serial << 32) | node id` through `PL_unify_integer` and `trie_term/2` reads it with `PL_get_pointer_ex` (as upstream: a non-integer is `type_error(address, X)`), where upstream's handle is the node pointer (`PL_unify_pointer`). A handle naming no live trie or no node is `existence_error(trie_node, Handle)` where upstream dereferences the pointer.
  15. **`ukey_state{T}` owns its argument stack, and there is no retry loop** (src/pl-trie.jl:1662, :1699, :1794): upstream pushes the `(next location | umode)` words on the engine's argument stack (`pushArgumentStack`, `a_offset`); the state holds a `Vector{Tuple{Int, Bool}}`, so there is no `destroy_ukey_state`. `unify_trie_term(ld, tr, nid, term)` takes the trie, returns `(rc, parent)` and on GLOBAL_OVERFLOW returns `raiseStackOverflow` (upstream: `Undo`, `makeMoreStackSpace`, `init_ukey_state(..., reinit)`, retry): the stacks grow on demand, there is no mark to undo to.
  16. **Attributed variables in `unify_key` are ported (TR3; O_TRIE_ATTVAR is defined at the pin, pl-incl.h:256)** (src/pl-trie.jl:~1772, ~1823-1860): a functor key that meets an attributed variable in read mode makes the compound with `assignAttVar` (the wakeup is registered); the keys `TAGEX_TRIE_ATTVAR` (a new attributed variable made in place of `register_attvar(gp)` after `gTop += 3`: `allocGlobalCells!` and `register_attvar`; the attvar cell is recorded in `ukey_state.attrs`, upstream's `varinfo.attributes`) and `TAGEX_TRIE_ATTVAR_END` (read mode: `assignAttVar` of the new attvar to the term's value, or its attributes unified with the term's attvar; the table case `TRIE_ISTABLE` is ported as upstream and reached from TB1 on) are upstream's branches without `hasGlobalSpace(0)` (the stacks grow on demand) and with `unify_ptrs_cells` returning a Bool; an atom or integer key that meets one is bound by `bindConst` (it wakes as `h_const` does). Indirect keys use `extern_indirect` of the trie's table (item 7), written by `_vword_at!` and unified by `_unify_const_loc`.
  17. **`trie_new/1` tries are TRIE_CONCURRENT and live in `gd.tries`** (src/pl-trie.jl:~1900): upstream registers and unregisters the symbol atom (`PL_unregister_atom`); there is no atom-GC here, so a trie lives as long as `gd.tries` (`trie_destroy/1` empties it, the record stays).
  18. **Attributed variables in `trie_lookup_abstract` (TR3)** (src/pl-trie.jl:~1027-1168): upstream's `avm`/`attvars` buffers are the vector `attvars` of `(compound depth, attvar location)` made on the first attributed variable; `vars` receives, for an attributed variable, a PAIR (its location, the location of its attribute list) and the restore loop skips the second of the pair (a later `unify_trie_ret` of the tabling step, owner TB, counts the pair as one return variable: upstream's `trie_ret_arity`, pl-tabling.c :2953-2975). The attributes are walked as a compound with `pushWorkCellAgenda_P0!` (no merge with the last argument's POP) and end with the keys POP and `TAGEX_TRIE_ATTVAR_END`; `TRIE_LOOKUP_CONTAINS_ATTVAR` is never returned (upstream returns it only without O_TRIE_ATTVAR). The `trie_gen` branches (pl-trie.c :3357, :3626, :3743-3871) are TR2's, the compiled attvar keys (:4472-4920, `T_ATTVARA/Z/ZT`, `T_TRY_ATTVAR*`) TR4's; rows: test/core_lang/test_trie_swipl.jl (the keys, `vars`, restored cells), test_trie_preds_swipl.jl t77-t86 and test_trie_attvar_swipl.jl a1-a17 (g0-g15 through `trie_gen/2` run once TR2 is stacked), mutants tools/mutants/TRIE3.py.
- **Left out / not here (each to its owner):** `trie_gen/2,3`, `$trie_gen_node/3`, `$trie_property/2` and the nested-trie predicates (TR2); compiled tries and clauses, `trie_discard_nodes` (TR4); the attributed-variable branches of `trie_gen` (TR2) and of compiled tries (TR4); `tbl_release_node` and trie-pointer values (TB1); the procedure lookups and the mutex stripes (TR2, TH1);
  the unwrapped `get_trie_from_node` (item 5).
- **ORIGINAL (no upstream counterpart):** `TrieRefusal`, the arena helpers (`block_at`, `new_node_slot!`, `free_block`), `trie_deref`, `indirect_tagex`, `is_indirect_word`, `trie_stats`'s `mutable struct`, the LK-only white-box rows of
  test/core_lang/test_trie_swipl.jl.
- **Mermaid graph:** the code graph above is GENERATED (tools/port_check.jl `code_graph`, `--write-inventory`, checked everywhere): the node `pl_trie` and its edges come with the next regeneration at the gate; docs/port_inventory.md likewise.

Tests: test/core_lang/test_trie_swipl.jl (white-box rows, part A; the swipl-compared rows are part B). Manifest: `_manifest_tr1` in test/static_analysis_manifest.jl.

## TAB1 TR2 — trie enumeration: `trie_gen/2,3`, `$trie_gen_node/3`, `$trie_property/2` (swipl-devel 18168e62, edit-only: NOTHING was parsed, loaded or run when this block was written, the gate decides)

UPSTREAM: swipl-devel 18168e629eab — `src/pl-trie.c` (the enumeration, :3260-4245, and the PRED_IMPLs `trie_gen`, `trie_gen_node`, `trie_property`). Ledger line (PIN1): a FIRST port at the pin, as TR1; the `# UPSTREAM:` lines of src/pl-trie.jl
and src/pl-incl.jl cite 18168e62. Design: lk-channel evidence/TRIE2/handoff.md; state after each piece: handoff2.md, handoff3.md.
- **Ported:** src/pl-incl.jl (`qframe`, `qcursor`, `CH_ONE`/`CH_ENUM`/`CH_VARS`, `trie_choice`, `trie_branch`, `trie_gen_state`; `child_iter` moved here from src/pl-trie.jl); src/pl-global.jl (`trie_gens`, the last field of
  `PL_local_data`); src/pl-fli.jl (`live_states` counts the pool); src/pl-trie.jl (`query_token`, `copy_cursor!`, `init_trie_state!`, `add_branch!`, `push_choice!`, `pop_choice!`, `clear_trie_state!`, `check_epoch!`, `root_cursor!`,
  `skip_query!`, `drop_frames!`, `enter_query_compound!`, `pop_query_frame!`, `concrete_ahead`, `peek_query`, `align_pruning_key!`, `align_key!`, `keep_cursor!`, `advance_node!`, `add_choice!`, `descent_node!`,
  `restore_cursor!`, `next_choice0!`, `next_choice!`, `unify_trie_path!`, `trie_gen_raw`, `trie_gen`, and the four predicates, registered in `PL_predicates_from_trie` after `trie_term/2`).
- **DIVERGES (representation only), owner TR2 unless named:**
  1. **The state is a pooled record** (`ld.trie_gens`, a `foreign_state_pool`): its index is the `REDO_PTR` context. Upstream keeps a C-stack copy of the state until the first retry and then calls `allocForeignState`; a record with
     `tr === nothing` is free (upstream's `allocated`).
  2. **The choice and branch stacks are pooled records** used up to `nch` and `nbr` (never resized down), so one step allocates nothing; `trie_choice.branch` is 1-based (0: none), `child` is a node id; the two scratch cursors
     `before` and `cur` of `next_choice0!` are fields of the state (upstream's stack locals). The query's locations are global positions (0: NULL) or `-(t+1)` for the slot of a term reference; a cursor is a mutable record,
     `copy_cursor!` makes upstream's by-value copy.
  3. **Epoch and collector**: the kernel has no global-stack collector and no shift that moves a position, so `check_epoch!` sees a constant count and the epoch never advances; there is no `gbase_seen`. `ld.trie_gen_force_epoch`
     (a `Ref{Bool}`, ORIGINAL) starts a new epoch at every call, so the replay path of `restore_cursor!` runs; test_trie_gen_swipl.jl reruns every row with it set, the answers must not change. Removal condition: a collector step.
  5. **`trie_gen` takes `Root::Int`** (0: the trie's root, node id 1) where upstream passes a node pointer; `trie_gen_raw` takes the trie as `Union{Nothing, trie{T}}` (ignored on redo and cut); `Value` and `Data` are term
     references where 0 means none (the arguments are always >= 1). `$trie_gen_node/3` unifies the integer node handle of item 14 of section TAB1 TR1, where upstream uses `PL_unify_pointer`.
  4. **A `TrieRefusal` leaves the foreign frame open** (src/pl-trie.jl, `trie_gen_raw`): the state is released, the frame opened by `PL_open_foreign_frame` is not closed when the exception propagates; the gate checks that the kernel's
     exception path does not need it closed.
  6. **`$trie_property/2`**: the property atoms are compared by `sym_key` (also the builtin ones); `size` is `stat_trie(tr).bytes` without the `Sdprintf` cross-checks of upstream; `discarded` reads `TRIE_DISCARDED`;
     `compiled_size` is `8 * sizeofClause(length(codes))` bytes of the kept clause (the kernel's number; it fails without a clause, as upstream) and `idg_size` is `SIZEOF_IDG_NODE` + the two edge-set sizes
     + `SIZEOF_IDG_MONO` + `sizeofTablePP` with a modelled capacity (TBP; an integer > 0, not swipl's number); `wait` and `deadlock` (`trie->stats.wait`, `.deadlock`, O_PLMT) are the constant 0 (single-threaded, owner TH1);
     `invalidated`, `reevaluated`, `idg_affected_count` and `idg_dependent_count` read the IDG node of the trie (TBP, pl-trie.c:4326-4340) and fail for a trie without one, as upstream.
  7. `acquire_trie` (first call) and `release_trie` (`clear_trie_state!`) are pl-trie.h's, unconditional (E4: a reference held for the whole enumeration, so `trie_delete` does not prune and `trie_destroy` does not empty under it); no `DEBUG` prints.
- **Not defined at the pin (O_NESTED_TRIES):** `trie_insert_insert/3`, `trie_lookup_gen/3` and `trie_lookup_delete/3` sit in pl-trie.c :5213-5216 inside `#if O_NESTED_TRIES`, and that macro is defined nowhere at the pin, so swipl
  10.1.20 has no such predicates (`predicate_property(system:H, defined)` fails for all three). Nothing is registered for them and docs/r2_owners.tsv carries no row; if a later pin defines the macro, they are a new step.
- **Left out (each to its owner):** `trie_gen_compiled/2,3` and `$trie_compile/2` (TR4); the attributed-variable keys of `trie_lookup_abstract` and `unify_key` are TR3's (section TAB1 TR1 items 16 and 18; `unify_trie_path!` runs `unify_key`, so `trie_gen` takes them with it), the attributed-variable branches of the enumeration itself (`attvar_mask`, `var_tag` in `add_choice!`/`align_pruning_key!`) are written here; the IDG and the wait counters (TB6, TH1).
- **Owner table:** the four rows of TRIE1 for these predicates (`trie_gen/2`, `trie_gen/3`, `$trie_gen_node/3`, `$trie_property/2`) leave docs/r2_owners.tsv; the generated R2 block of this file is regenerated at the gate, not edited by hand.
- **Known hazard (not tested):** a deleted node id that a later insert reuses while a live choice still names it (rows t11 and t12 of the test delete or insert, not both).

Tests: test/core_lang/test_trie_gen_swipl.jl (30 rows t0-t29 against swipl 10.1.20 through the .pl driver and the .out file, the kill rows, the `ld.trie_gen_force_epoch` rerun, `ld.trie_gens.live == 0` after each row). Manifest: `_manifest_tr1` and
`_MANIFEST_TR2_FREE` in test/static_analysis_manifest.jl.

## TAB1 TR4 — compiled tries: compile_trie, the T_* instructions, S_TRIE_GEN, trie_gen_compiled/2,3 and `$trie_compile`/2 (swipl-devel 18168e62; edit-only: NOTHING was compiled or run when this was written, the gate decides)

UPSTREAM: swipl-devel 18168e629eab, `src/pl-trie.c` (the compile block :4462-5190, `initTries` :5233-5243, `trie_compile` :5155), `src/pl-trie.h` (`trie_maybe_discard_nodes`),
`src/pl-vmi.c` (`S_TRIE_GEN` :5937, `T_TRIE_GEN2` :6134 to `T_CHECKWAKEUP`, the macros `TrieVarP`, `TrieCurrentP`, `TrieSaveState`, `TrieNextArg`, `TriePushArgP`, `TriePopArgP`, `UnwindTrieArgP`, `TRIE_TRY`),
`src/pl-incl.h` (`choice.value.jump.trie_offset`). Ledger line (PIN1): a FIRST port at the pin. Design and states: lk-channel evidence/TRIE4/handoff.md to handoff5.md.

- **Ported:** src/pl-trie.jl (`trie_compile_state` and its emitters `add_vmi!`, `add_vmi_d!`, `add_vmi_w!`, `add_else!`, `add_vmi_else_d!`, `add_vmi_else_w!`, `fixup_else!`, `add_indirect!`, `add_smallint!`,
  `add_vmi_else_i!`; `compile_trie_value`, `compile_trie_node`, `fixup_last_fail!`, `create_trie_clause`, `compile_trie_code`, `compile_trie`, `set_trie_clause_general_undefined`, `trie_discard_clause` (whole body),
  `trie_maybe_discard_nodes`, `pl_trie_compile2_va`, `initTries!(gd)` for the supervisor tail); src/pl-vmi.jl (28 declarations `S_TRIE_GEN`, `T_TRIE_GEN2`, `T_TRIE_GEN3`, `T_VALUE`, `T_DELAY`, the `T_TRY_*`/`T_*` pairs,
  `T_CHECKWAKEUP`); src/pl-wam.jl (their bodies in `PL_next_solution_guarded` and the helpers `_trie_*`); src/pl-incl.jl (`choice.trie_offset`, `PL_code_data.trie_gen`), src/pl-global.jl
  (`procedures_trie_gen_compiled2/3`), src/pl-supervisor.jl (`code[S_TRIE_GEN, I_EXIT]` and `_shared_supervisor`).
- **DIVERGES (representation only unless said), owner TR4:**
  1. **The four trie state words live in GLOBAL cells** (src/pl-wam.jl `_trie_state_cell`): upstream keeps `TrieTermP`, `TrieOffset`, `TrieArgStackP`, `TrieSavedP` in frame cells and trails them
     (`TrailAssignment`); a kernel frame slot is not trailed, so T_TRIE_GEN2/3 allocate four global cells, the frame slot `TRIE_ARGS+i` holds a reference to cell `i`, and `TrieSaveState` trails the cell with
     `TrailAssignment!`. The variables of the clause (`TrieVarP`) are likewise slots holding a reference to a fresh global cell (T_VAR binds that cell, the variable `*vp` stands for).
  2. **One pass, no sizing pass** (`trie_compile_state`): upstream sizes the code first, then fills a buffer (`elses`, `grow_codes`, `start_trie_code`, `clean_trie_compile_state`: a C-memory device); the kernel
     pushes onto a growing `Vector{code}` and `sizing` is always false. `else_loc == 0` means "no else chain" (code 0 is always `T_TRIE_GEN2/3`).
  3. **Operands:** T_FUNCTOR and T_ATOM hold the functor and atom WORD as upstream; T_SMALLINT the tagged word (as H_SMALLINT; `T_SMALLINTW`/`T_TRY_SMALLINTW` are not declared, `CODES_PER_WORD == 1`,
     refused rows like `H_SMALLINTW`); T_FLOAT, T_MPZ and T_STRING hold ONE word, a 1-based index into `clause.literals` (the compiler's literal table, as H_FLOAT), where upstream inlines the header and the data;
     `T_DELAY`'s operand is `trie_node_handle(tr, nid)` (0 = NULL after `set_trie_clause_general_undefined`).
  4. **`trie.clause_cref`** (src/pl-incl.jl, after `clause`): `compile_trie` keeps the `ClauseRef` that `assertDefinition!` returns (coordinator ruling D-0487 item 2); `S_TRIE_GEN` reads it for a trie
     (`_trie_clause_cref(tr)`), `trie_discard_clause(gd, tr)` retracts through it (`retractClauseDefinition!(gd, def, cl, false)`, the `ld`-less method) when `gd.halt_cleaning == CLN_NORMAL`. Upstream finds the
     reference through `clause_clref`. Every function that reaches `trie_discard_clause` therefore takes `gd` first (`empty_trie`, `trie_empty`, `trie_empty_take`, `trie_destroy`, `trie_clean`,
     `set_trie_value_word`, `set_trie_value`, `trie_delete`).
  5. **A detached `ClauseRef` for a clause passed as the first argument** (`S_TRIE_GEN`, the clause-blob path): `trie_gen_compiled(Clause, K)` after `'$trie_compile'(T, Clause)` knows no trie, so the run uses
     `ClauseRef{T}(nothing, word(0), cl, nothing)` (the I_CALLN idiom); a clause the trie has discarded since still answers what the trie held when it was compiled (the same as swipl, row t40 of
     test_trie_compiled_swipl). Alternative left open: a gd table clause -> reference. Open question to the coordinator, recommendation: keep.
  6. **`T_DELAY` has its body since the TB4 stack edit** (`t_delay!`, src/pl-tabling.jl; the arm runs `UnwindTrieArgP`, the call, `PC += 1`): `compile_trie_node` emits it for a conditional answer. `tbl_single_answer` is
     TB3's: `S_TRIE_GEN` calls it for an arity-2 call and jumps to `trie_gen_single` for a non-zero answer (as upstream). An attributed variable in a key is refused by name (TR3).
  7. **`lTop`**: `setLTop!(ld, argFrameP(base, DEF.arity))` before `compile_trie` and before the type error's foreign frame (upstream `lTop = (LocalFrame)ARGP`); a `compile_trie` that returns 0 raises, as ATOM_error.
  8. **No CAS, no retry** in `compile_trie` (single thread, owner TH1); no atom registration (`forAtomsInClause`) in `create_trie_clause`.
  9. **The kernel-prolog list of the boot image is EMPTY** (test/db/test_boot_image_swipl.jl): `trie_gen_compiled/2,3` are made by `initTries!(gd)` (`lookupProcedure`, flags `P_LOCKED_SUPERVISOR | P_VOLATILE`,
     `codes = gd.code_data.trie_gen`), the kernel-foreign count constant is 373 (374 before `'$trie_compile'/2` was registered). The generated R2 blocks are not hand-edited; they follow the next regeneration.
  10. **DIVERGES (named), the argument check of `trie_gen_compiled/2,3`:** an argument that is neither a trie nor a clause, and, for `trie_gen_compiled/2`, a
     clause reference of a trie with non-true values, raise `type_error(trie_or_clause, X)` in the kernel (kernel-only testset KD-1).
  11. **Key-only clause of a map trie (KD-4, t39/t53-t55):** `trie_gen_compiled/2` on a MAP trie compiles T_TRIE_GEN2 and T_VALUE (pl-trie.c:5012-5013, :5120); T_VALUE sets `TrieOffset` 2, so the value code reads
     the global cell after `+(Key)` (pl-vmi.c:6202). When the key's compound was built there, that cell is its functor word, which `_trie_deref_current` (src/pl-wam.jl) reads as a word (rows t39, t53-t55).
     For an ATOM or small-integer key that cell is above `gTop`, where a cell has no defined value in the kernel's stack: the kernel reads the term's own functor word there, so a non-variable value finds
     no answer. No row pins it (named DIVERGES in `_trie_deref_current`; test/core_lang/test_trie_compiled_swipl.jl header, KD-4).
- **Left out / not here (each to its owner):** conditional answers (TB4), a table's answer trie (TB3/TB6), attributed variables in keys (TR3), (`trie_restore_nodes` is ported, batch 3).
- **Mermaid graph:** the code graph is GENERATED (tools/port_check.jl); the nodes come with the next regeneration at the gate.

Tests: test/core_lang/test_trie_compiled_swipl.{jl,pl,out} (47 swipl-pinned rows; t42-t46 run once TR2 is stacked), test/core_lang/test_trie_swipl.jl (white-box rows), test/db/test_boot_image_swipl.jl,
test/core_lang/test_cont_boot_swipl.jl. Manifest: `_manifest_tr4` in test/static_analysis_manifest.jl. Mutants: tools/mutants/TRIE4.py.

## TAB1 TB3 — the answers of a table: answers into the worklist, answer subsumption, `$tbl_answer/3`, `$tbl_answer_c/4`, the complete-table fast path and `S_TABLED` (R2, swipl-devel 18168e62, edit-only: NOTHING was compiled or run when this block was written, the gate decides)

Code: src/pl-tabling.jl (pl-tabling.c :4729-5554 the answers, :6269 and :7061-7157 the answer predicates, :12229-12636 the supervisor's fast path) and the label `S_TABLED` of
the run loop in src/pl-wam.jl (pl-vmi.c:3646-3677); the registration of `$tbl_wkl_add_answer/4`, `$tbl_answer/3` and `$tbl_answer_c/4` in `PL_predicates_from_tabling`.
Engine function changed: `PL_next_solution_guarded`, the label `S_TABLED` only. One new struct, `sa_context{T}` (src/pl-tabling.jl). No existing struct changed.

DIVERGES (each also stands at its code):
  1. **An answer is named `answer_ref(serial, nid) = serial << 32 | nid`** (dispatcher decision, D-0477): upstream hands out the `trie_node *`; the kernel's answer reference is TR2's node
     handle (`trie_node_handle`), TB4's `answer_ref` defines it and TB3 does not; `unify_delay_info` reads TB4's `node_delayinfo(gd, tr, nid)` only when the node has `TN_DELAYINFO`
     (only TB4 sets it) and unifies `true` otherwise; a delay list is `put_delay_set`'s (TB4's block of src/pl-tabling.jl, ported at the stack).
  2. **`answer_is_conditional` has ONE definition, TB4's `(gd, atrie, nid)`** (dispatcher decision, D-0477): TB3's own two-argument form is deleted; on wip/tb3 alone the three-argument
     method does not exist, so a moded table or `tbl_add_answer_found` runs on the stack with TB4.
  3. **`TN_PRIMARY` is not set by `wkl_mode_add_answer`**: upstream has no such line there; `set_trie_value_word` sets the flag (pl-trie.c:2631), TR1's `set_trie_value_word` does the same.
  4. **A single answer of a complete table is unified by the VMH `trie_gen_single`** (src/pl-wam.jl, label after `trie_gen_type_error`; the stack edit of TR4, done): `S_TABLED` jumps to it with
     `trie_single_value_node(symbol_trie(gd, clref))` and so does `S_TRIE_GEN` for an arity-2 call when `tbl_single_answer` is non-zero; `tbl_single_answer` reads `atrie->data.IDG`,
     which is `nothing` until TB6, so the path is reached only with an IDG node. The TR2 stack edit: `trie_gen_raw` gets `data_kind == TRIE_GEN_DELAY_INFO` (= 2) and calls `unify_delay_info`.
  5. **Nodes are ids, a trie is an argument, NULL is 0 or `nothing`** (every function of the section); `wl` is `nothing` for monotonic tabling; `(size_t)-1` is -1.
  6. **Refused by name, each to its owner**: `update_delay_list_any`, `push_delay_list` (TB4); the IDG register and reevaluation, `prune_deleted_mdeps`, `idg_init_variant`/`idg_add_edge` for an
     incremental or monotonic table (TB6); `inner_is_monotonic` (TB7); the answer size and count restraints, `tbl_wl_tripwire`, `add_radial_restraint` (TB8); the `O_PLMT` shared tables (TH1);
     `compile_trie`, `trie_maybe_discard_nodes` and `procedures_trie_gen_compiled2` are assumed names of TR4.
  7. **`'$tabling':update/7` is looked up at each call** (upstream caches it in `GD->procedures.update7`); the `MSG_TABLING_MODED` and `TABLING_NO_EARLY_COMPLETION` debug topics do not exist here.
  8. **A redo or a cut of `$tbl_answer_c/4` goes to `trie_gen_raw` with no trie** (its state holds the trie and the root); the condition's skeleton is `Key`, upstream `ctx.skel = A2`: read only by `put_delay_set` (TB4).
  9. **`S_TABLED`'s debugger branch** (`debugstatus.debugging`: goto `S_CALLWRAPPER`) is there since `debug/0` sets the flag; frame slots are written through `_frame_arg_slot` (ORIGINAL helper).

Tests: test/core_lang/test_tabling_answers_swipl.jl (47 swipl-pinned rows; the taa and tas rows run once TB2 and TB5 are stacked). Mutants: tools/mutants/TB3.py. Manifest: the TAB1 TB3 block of `_manifest_index` in test/static_analysis_manifest.jl.

## TAB1 TB4 — well-founded semantics: delay infos, delay lists, simplification, answer completion, `t_delay!`, the ten WFS predicates (R2, swipl-devel 18168e62; edit-only: NOTHING was compiled or run when this block was written, the gate decides)

What TB4 adds (branch wip/tb4 off wip/stack1; written by three agents TB4a, TB4b, TB4c; every claim is UNVERIFIED until the gate). Owner rows: docs/r2_owners.tsv lost the ten
`pred:` rows TB4 registers; the `refusal:` row of the instruction `T_DELAY` left with the stack edit (see "Stack edits").
- **UPSTREAM:** `src/pl-tabling.c` :290-330 and :960-2560 (src/pl-tabling.jl, the block "TAB1 TB4: WFS and delays" and "TB4b"), `src/pl-setup.c` `emptyStacks` :1558,
  `src/pl-vmi.c` `T_DELAY` :6225-6249, `src/pl-tabling.h` (the delay structs, already in src/pl-incl.jl since TB0), `library/wfs.pl` (vendored by the existing mechanism: blob 8f01fb2a is
  the pin's `git ls-tree`, tools/swipl_vendor_blobs.txt, indexed in vendor/swipl-devel/library/INDEX.pl; nothing edited).
- **Registered** (`PL_predicates_from_tabling`, upstream order :12754-12798): `$tbl_wkl_negative/1`, `$tbl_wkl_is_false/1`, `$tbl_delay_list/1`, `$tbl_set_delay_list/1`,
  `$tbl_add_global_delays/2`, `$tbl_answer_update_dl/2,3` (`PL_FA_NONDETERMINISTIC | PL_FA_VARARGS`), `$tbl_force_truth_value/3`, `$tbl_set_answer_completed/1`,
  `$tbl_is_answer_completed/1`. The boot-image count (the constant of test/db/test_boot_image_swipl.jl for swipl's foreign rows the kernel registers later) goes 374 -> 364 (ten foreign rows of `system` in the .out,
  decoded). It is a COUNT constant, hand-edited by the registering step; no generated block was edited. At the stack TB1, TB2 and TB3 lower it further; TB2's `$tbl_wkl_negative`
  and `$tbl_wkl_is_false` (same text as TB4b's) must be counted once.
- **DIVERGES (representation only; behaviour identical on every row):**
  1. An answer is a node id in its answer trie, not a `trie_node *`. `answer_ref(serial, nid) = serial << 32 | nid` (src/pl-tabling.jl) is the key of
     `gd.tabling_answer_delay_infos`, an entry of `worklist.pos_undefined`, and the integer handed to Prolog by `$tbl_force_truth_value/3` (upstream: the node's address).
     `answer_ref_trie` and `answer_ref_node` take it apart. TB3's answer predicates must use the same encoding.
  2. `delay.variant` and `delay_info.variant` hold the answer trie's serial in `gd.tries`; `worklist.delays` holds `delay(serial, nid)`.
  3. `DL_UNDEFINED` is the identity sentinel `DL_UNDEFINED_INFO` (upstream `(delay_info*)0x1`); TB0's integer `DL_UNDEFINED` stays for its readers; `DL_IS_DELAY_LIST` has a second
     method on `Union{Nothing, delay_info}`.
  4. A variable-sharing record (`REC_DELAY`) is a slot of the owning answer trie's `records`: `delay(0, -slot)` (upstream: the record pointer with bit 0 set and a NULL variant).
  5. A ground delay's data integer is the node id within the `atrie+Int` trie (upstream: the node's address); the row wf32 projects it.
  6. The term walks use the FLI (`PL_get_list`, `_PL_get_arg`, `PL_cons_functor_v`) where upstream walks words; `update_delay_list_any`'s `ensureGlobalSpace` + retry is dropped;
     `$tbl_add_global_delays/2` builds its copy backwards.
  7. `answer_completion`/`call_answer_completion`: only the `O_AC_EAGER` branch, which is the one compiled at the pin (:72); `'$tabling':answer_completion/2` is looked up per call.
  8. `TRIE_GEN_UPDATE_DL = 4` (ORIGINAL): the `data_kind` of TR2's `trie_gen_raw` that selects `answer_update_delay_list` (TB3's `TRIE_GEN_DELAY_INFO` is 2; 3 is left for upstream's
     `unify_delay_info_dl`; the gate stack ported it as `TRIE_GEN_DELAY_INFO_DL = 3`, with `'$tbl_answer_dl'/3,4`, because `tnot/1` calls them).
  9. `init_delay_list` makes two term references where upstream makes one: the slot of `tmp_h` shifts by two; nothing reads its position.
  10. `put_delay_set` (pl-tabling.c:6952-7062: ported at the stack, no other step had it; `unify_delay_info`'s delay-list loop calls it) gets the answer's trie `tr` as an argument for the
     variable-sharing record (`record_of_value`); a delay DELETED by `propagate_to_answer` keeps its answer as `answer_ref(serial, nid)` (upstream keeps the node pointer, which knows its
     trie; `delay.variant` is `DV_DELETED` there), so the ground test of a deleted delay can find the trie. The condition is built with the FLI, `;/2` over the sets, `,/2` over the delays,
     `tnot/1` for a negative one, `Ret/ModeArgs` for a moded answer.
- **Engine:** `emptyStacks!` (src/pl-setup.jl) sets `ld.tabling.delay_list = init_delay_list(ld)` after the attvar pair (pl-setup.c:1558); `ld.tabling.delay_list` is 0 until then and
  every delay-list function reads it. The T_DELAY body is `t_delay!(ld, fr, h)` (pl-vmi.c:6225-6249, split from the run loop as the other VM bodies are; its `NULL` node case
  makes `tbl_push_delay` and `delay_to_data` take `at::Union{Nothing, trie{T}}`).
- **Stack edits (recorded in evidence/TB4/handoff2.md, not on this branch):** (a) TR4 declares the instruction `T_DELAY` (code 173) and says its body is TB4's: the run loop's
  dispatch tuple (src/pl-wam.jl) gains `:T_DELAY` and the arm `@label T_DELAY` runs `UnwindTrieArgP`, `t_delay!(ld, FR, Int(PCc[PC]))`, `PC += 1`, then the next instruction;
  `vmi:T_DELAY` leaves docs/r2_owners.tsv with that edit. (b) TB2's `negative_worklist` names `simplify_component` as a refusal (owner TB4): at the stack it calls
  `simplify_component(ld, scc)::Bool`, and `tbl_refuse`'s owner list loses "TB4 delay info". (c) TB1's `release_answer_node` names TN_DELAYINFO (owner TB4): it calls
  `destroy_delay_info(gd, atrie, nid, false)` (pin :3024-3035). (d) TR2's `trie_gen_raw` data step gains the `TRIE_GEN_UPDATE_DL` arm. (e) TB3's `answer_is_conditional(tr, nid)` and
  TB4's `(gd, atrie, nid)` are one function at the stack, TB4's, because it reads the delay-info table.
- **Still refused, with its owner:** the IDG branch of `update_delay_list_any` (`tbl_refuse(.., "IDG reevaluation", "TB6")`, dead while `atrie.IDG` is `Nothing`; `table_has_no_answers` carries TB6's re-evaluation test the same way);
  monotonic, tripwire and tracked-table paths keep TB1's owners (TB7, TB8, TB9); shared tables TH1.
- **Tests:** test/core_lang/test_tabling_wfs_swipl.jl, 25 rows pinned from swipl 10.1.20 (two byte-identical runs): wf01-wf05 the delay list alone, wf06-wf11 the type errors,
  wf20-wf33 the program `wp :- tnot(wq). wq :- tnot(wp). wr :- tnot(wr). ws(X). wv :- wp.` (call_delays, answer_residual, call_residual_program, `$tbl_answer_update_dl`); wf20+ need
  TB1-TB5 stacked. wf10: swipl answers `type_error(address, foo)` for `$tbl_force_truth_value`; the kernel's read of the `answer_ref` integer must raise the same.
  Manifest: `_manifest_index(T)` (per type) and the type-free table in test/static_analysis_manifest.jl.

## TAB1 TB8 — table statistics and diagnostics, the restraint flags and tripwires, dropping intermediate tables (swipl-devel 18168e62, edit-only: NOTHING was parsed, loaded or run when this block was written, the gate decides)

UPSTREAM: swipl-devel 18168e629eab — `src/pl-tabling.c` (the restraints and tripwires :11704-11960, `droppable_table` :6350, `children_of_component` :6360, `drop_intermediate_tables` :6374, `$tbl_sdg/3` :9526-9785,
`$tbl_incomplete/3` :9787-9820) and `src/os/pl-prologflag.c` (:1628 the setter dispatch, :2127 the getter dispatch). A FIRST port at the pin; the `# PORT:` markers of src/pl-tabling.jl cite the C names.
Design and state: lk-channel evidence/TB8/handoff.md, handoff2.md, handoff3.md. Branch wip/tb8 (parts 1-4 by TB8a/b, the manifest, docs and mutants by TB8c).
- **Ported:** src/pl-tabling.jl — `unify_restraint`, `tbl_get_restraint_flag`, `set_restraint_action`, `set_restraint`, `tbl_set_restraint_flag`, `generalise_answer_substitution`, `add_answer_count_restraint`, `add_radial_restraint`,
  `tbl_wl_tripwire`, `tbl_pred_tripwire`, `tripwire_incomplete_subgoals`, `tripwire_scc_subgoals`, `droppable_table`, `children_of_component`, `drop_intermediate_tables`, `sdg_push_root`, `sdg_collect`, `sdg_count_edges`,
  `sdg_unify_table`, `pl_tbl_sdg3_va`, `pl_tbl_incomplete3_va`, registered in `PL_predicates_from_tabling`; src/os/pl-prologflag.jl — the four restraint flags are set by `tbl_set_restraint_flag` and read by
  `tbl_get_restraint_flag` (the stand-in `_tbl_restraint_unlimited` is deleted).
- **ORIGINAL helpers:** `_tbl_is` (an atom against a name), `_trie_atom` (the atom of a trie), `_tbl_put_pointer` (`PL_put_pointer` of a worklist or component: TB2's `tbl_pointer!` handle), `PL_get_thread_id_ex` (pl-thread.jl)
  (`PL_get_thread_id_ex`: the one thread, `main` or 1).
- **DIVERGES (representation only), owner TB8:**
  1. **Setters and getters return a `Bool` and the value** (`set_restraint_action` the action atom or `nothing`, `set_restraint` the limit or `nothing`) where upstream stores through a pointer; `(size_t)-1` is `-1` and `infinite` is `-1`;
     a key that is no restraint flag (upstream's -1) is `true` in the setter and `false` in the getter, and neither is reachable (the callers test `tbl_is_restraint_flag` first).
  2. **The key is compared as an atom** (`_tbl_is`, `sym_key`), not by the `ATOM_*` constant.
  3. **The tripwire predicates are looked up** (`lookupProcedure` of `'$tabling':tripwire/3`, `system:answer_count_restraint/0`, `system:radial_restraint/0`), no `GD->procedures` cache; they are Prolog (boot/tabling.pl), so a call needs
     the tabling boot file loaded.
  4. **`droppable_table` takes `ld`** (upstream reads `LD`), and its result is a state of the component (`drop_symbol`, `drop_recompute`); `drop_intermediate_tables` collects the order in a `Vector`.
  5. **No `PL_register_atom` / `PL_unregister_atom`** around the stored action atoms (no atom collector).
  6. **`PL_unify_uint64` of a restraint value is `unify_int64_ex(..., true)`**: the integer unification that raises the type error of upstream (`current_prolog_flag(max_answers_for_subgoal, a)` raises `type_error(integer, a)` in swipl 10.1.20).
  7. **`$tbl_sdg/3`: the graph order is insertion order.** Upstream iterates two `pair_map`s by hash; its tests `msort`. Components, tables and edges are vectors with an `IdDict` index; the handles are `tbl_pointer!`
     integers, not addresses; the flags of a table are consed in upstream's order, so the printed list reads `[negative, pending, executing, delays]`; the variant is read from the variant table of the thread.
  8. `$tbl_incomplete/3` of the thread answers its two counters, `ld.tabling.incomplete_tables` and `ld.tabling.active_components`.
  9. **No segstack** (`sdg_push_root` pushes on a `Vector`), no `outOfCore`, no `sdg_init` (the atoms are interned where they are built).
- **Refusal sites of TB1, TB2 and TB3 that TB8's functions replace** (replaced on wip/tb8m, the branch that merges wip/tb8 over the TB5-TB7 tree: commits `get_answer_table`, `tbl_add_answer_found` answer size, answer count, `table_complete_all`; the refusal key of these sites is the generic `refusal:src/pl-tabling.jl::tbl_refuse::what`, which stays for the other owners' sites):
  - wip/tb1 `get_answer_table` (pl-tabling.c:3138-3146): the subgoal-size tripwire refusal becomes `tbl_pred_tripwire(ld, def, action, max_table_subgoal_size)`: true resets `sa` to unlimited and retries the lookup, false returns `nothing`.
  - wip/tb1 `unify_table_status`, the table with a worklist: after `merge_component`, `tripwire_scc_subgoals(ld, wl, size0) || return false` with `size0 = wls_size(created_worklists)` read BEFORE the merge.
  - wip/tb2 `_unify_fresh_create`: already calls `tripwire_incomplete_subgoals(ld, def)` (same signature).
  - wip/tb2 `table_complete_all`: `droppable_table(c, leader)` becomes `droppable_table(ld, c, leader)`; `drop_intermediate_tables(ld, c)` as is.
  - wip/tb3 `tbl_add_answer_found`, the answer-size restraint (pl-tabling.c:4800-4806): `add_radial_restraint(ld)` for `bounded_rationality`, else `tbl_wl_tripwire(ld, wl, action, max_table_answer_size)`.
  - wip/tb3 `tbl_add_answer_found`, the answer-count restraint (pl-tabling.c:4824-4850): `generalise_answer_substitution` and `add_answer_count_restraint` for `bounded_rationality`, else `tbl_wl_tripwire(ld, wl, action, max_answers_for_subgoal)`.
  - wip/tb3 `tbl_add_answer_found`, `add_anyway` (pl-tabling.c:4851-4857): the IDG add flag (`TN_IDG_ADDED`, `new_answer`) while the IDG node reevaluates, added with the count restraint.
- **Left out (each to its owner):** the IDG (TB6) and nothing of threads: `$tbl_sdg/3` reads the calling thread's state, as upstream, and `$tbl_incomplete/3` that of the thread it names.
- **Owner table:** `$tbl_sdg/3` and `$tbl_incomplete/3` are rows of `cfile:pl-tabling.c` (group T5 of the PIN1 note); the note of that row records that TB8 ports them. The generated R2 block of this file is regenerated at the gate, not edited by hand.
- **Known hazards (not tested):** `tbl_pred_tripwire` with a `nothing` definition (upstream would fail the same way; the stack guards the call); the compile risks listed in handoff2.md item 7 are UNVERIFIED.

Tests: test/core_lang/test_tabling_sdg_swipl.jl (132 rows, pinned from swipl 10.1.20 run twice: defaults, limits, actions, `$tbl_incomplete`, `$tbl_sdg` outside an evaluation) and the four restraint rows of
test/core_lang/test_set_flag_swipl.jl (no longer refused). Manifest: `_manifest_index` in test/static_analysis_manifest.jl. Mutants: tools/mutants/TB8.py.

## AUTOLOAD1 (A1, A4, Q3) — `ld` in trapUndefined, the `autoload` flag setter, the loud boot-session error (R2, audit D-0387 item 3, edit-only: nothing was compiled when this was written; the gate decides)

UPSTREAM: swipl-devel cbf4e1896275 — pl-proc.c (`trapUndefined`, :3008-3063), pl-wam.c (`getProcDefinedDefinition`, :1731-1741),
pl-vmi.c (`mcall_cont`, :5707-5722), os/pl-prologflag.c (`setAutoload`, :928-945; `propagateAutoload`, :987-1000; `set_prolog_flag_ptr`, :1681),
pl-fli.c (`PL_set_prolog_flag`, the `PL_BOOL` case), pl-qlf.c (`compileFileList`, :4798 and :4808).
The autoloader itself (`autoLoader`, `test_autoload_loop`, the `autoload.nesting` fields of the local data, the retry) is A3, left to the
next AUTOLOAD1 step after ENG3 and EV1; A5-A7 wait for the first boot. Plan: lk-channel evidence/R2/autoload1_sizing.md.

Ported:
- **A1** (src/pl-proc.jl `trapUndefined(gd, ld, def)`, src/pl-wam.jl `getProcDefinedDefinition(gd, ld, def)`): the local data is an argument (design Q1 (a)),
  carried by the five call sites (`PL_open_query`, `mcall_cont`, the `I_DEPART` family's resolve, `S_VIRGIN`, src/pl-comp.jl `clause/2`) and read from A3 on.
  `mcall_cont` makes upstream's frame set-up around the call (pl-vmi.c:5707-5722): the new frame is the environment frame and `lTop` is
  above its arguments while the call runs, then `FR` is the parent again. No behaviour change.
- **A4** (src/os/pl-prologflag.jl): `setAutoload` (`false` clears the mask bit `PLFLAG_AUTOLOAD`; `explicit`, `true`, `user`, `user_or_explicit` set it;
  any other atom is `domain_error(autoload, A)`, the setter alone checks the domain: design Q7), `propagateAutoload` (calls `$autoload:set_autoload/1` with
  `PL_Q_PASS_EXCEPTION` unless `gd.bootsession`), `set_flag_value`'s `autoload` branch (the former refusal by name is gone), `set_prolog_flag_ptr` (calls
  `propagateAutoload` first, as :1681), and `PL_set_prolog_flag(gd, ld, name, ::Bool)` (the `PL_BOOL` case of pl-fli.c). src/pl-qlf.jl `compileFileList`
  sets `autoload` false before the boot files and true after them through it, so the mask bit follows the flag (the former atom-only writes left it set).
  `push_prolog_flag(autoload, V)` and `pop_prolog_flag` work as a consequence (they use `set_flag_value`).
- **Q3** (src/pl-proc.jl `trapUndefined`): an undefined predicate during `gd.bootsession` raises a Julia `error(...)` naming `Module:name/arity`
  before `createUndefSupervisor`.

DIVERGES:
- **Q3, representation only**: upstream's `sysError("Undefined predicate: %s")` (pl-proc.c:3051-3053) ends the process; the kernel raises a Julia error
  naming the predicate. Same class as the other fatal errors of the kernel (audit D-0361 item 3, D-0387 item 3(b)). The boot-files lane reads it as
  a loud failure instead of the soft `existence_error` S_UNDEF raised before.
- **`ld` is explicit** wherever upstream has `GET_LD` (trapUndefined, getProcDefinedDefinition, setAutoload, propagateAutoload, PL_set_prolog_flag); the
  database `gd` is an argument as everywhere in the kernel. `PL_predicate("set_autoload", 1, "$autoload")` is `lookupProcedure` in `lookupModule`'s
  module on each call (both create what is not there), not a cached `predicate_t`.
- **The rows run on the booted database (RESOLVED by A5 post-boot part 2, the af08 flip)** (test/core_lang/test_autoload_flag_swipl.jl): `propagateAutoload`
  reaches `$autoload:set_autoload/1` (boot/autoload.pl:945-956) for real, as in swipl, so every row, af08 included (`set_prolog_flag(autoload, X)`, X unbound:
  the first clause binds X to the current value, answer `true`), equals swipl's pin; the former kernel-documented af08 answer and its missing-seam DIVERGES are
  gone. The LK-ONLY testsets state what swipl cannot: the mask bit, `PL_set_prolog_flag`, the propagation skipped in the boot session (upstream's
  `!GD->bootsession`, pl-prologflag.c:990: an unbound value is an `instantiation_error`) and the Q3 error. Row af26 pins the message
  `$autoload:set_autoload(false)` prints, `print_message(informational, autoload(disabled(Count)))` (boot/autoload.pl:954): swipl 10.1.19 prints
  `% Disabled autoloading (loaded 0 files)` on stderr too, so the kernel's stderr line is correct; the row compares the message term the program's
  `user:message_hook/3` records (kind, count, lines) with swipl's.

ORIGINAL: none in the source (the generator evidence/AUTOLOAD1/gen_af_rows.py and the mutant list tools/mutants/AUTOLOAD1.py are the step's own).

Removal conditions: the `_boot_when!` stand-in was removed by WHEN2 (trapUndefined autoloads `when/2` from library(when) on a booted database); the
mcall_cont `lTop` line gets its mutant with A3 (a query runs inside `trapUndefined` from A3 on).

Tests: test/core_lang/test_autoload_flag_swipl.jl (26 swipl rows af01-af26, pins from swipl 10.1.19, two byte-identical runs; LK-ONLY testsets: the mask
bit after each value, `PL_set_prolog_flag`, the skipped propagation with the boot session on, the Q3 error with it on); test_qlf_swipl.jl (the
`compileFileList` rows run in the boot session; `boot_from_source!` expects the Q3 error for the undefined `$load_additional_boot_files/0`);
test_set_flag_swipl.jl and test_push_flag_swipl.jl lost their `("autoload","false")` refusal pins; test_module_path.jl calls `trapUndefined(gd, ld, def)`.
Mutants: tools/mutants/AUTOLOAD1.py (14; the A1 mutants of MOD3a.py and MOD3a2.py were re-fitted to the new call text).

## AUTOLOAD1 (A2, A3) — the autoloader branch of `trapUndefined`, the two local-data fields (R2, audit D-0387 item 3, D-0398; edit-only: nothing was compiled when this was written; the gate decides)

UPSTREAM: swipl-devel cbf4e1896275 — pl-proc.c (`test_autoload_loop` :2932-2955, `autoLoader` :2962-2998, `trapUndefined` :3008-3063), pl-global.h
(`LD->autoload.nesting`, `LD->autoload.loop`, :897-899), pl-incl.h (`struct definition_chain`, :1780), pl-util.c (`predicateName` :137,
`isUserSystemPredicate` :295). Plan: lk-channel evidence/R2/autoload1_sizing.md.

Ported:
- **A2** (src/pl-global.jl): `PL_local_data.autoload_nesting` (`definition_chain`: a `Vector{definition{T}}`, the innermost LAST, as `input_context_stack`;
  no `definition_chain` struct is added) and `autoload_loop` (`nothing` = NULL). Struct change: the daemon restarts cold when A2 first loads.
- **A3** (src/pl-proc.jl): `trapUndefined` is a `while` loop for upstream's `goto retry` / `goto error`: `autoImport`; `PROC_DEFINED` or `unknown = fail`
  returns `def`; with the `autoload` flag and outside the boot session, `test_autoload_loop` (a hit returns `def` at once), `autoLoader`, then
  the refreshed definition (`lookupDefinition`), and the answer: `fail` returns `def`, `error` goes to the error label, `retry` goes round again once
  and warns on the second (`retry_times++`), anything else goes to the error label. The error label is the Q3 boot-session error or
  `createUndefSupervisor`. `autoLoader` calls `system:'$undefined_procedure'(Module, Name, Arity, Action)` in a query of its own
  (`PL_Q_NODEBUG|PL_Q_PASS_EXCEPTION`, the autoloader's input context pushed, `def` on the nesting) and returns the atom `Action`, or `nothing` for
  `ATOM_nil`; the chain, the input context and the foreign frame are restored after the query, an exception it raised is left pending as upstream.

DIVERGES:
- **The Prolog half is not loaded (RESOLVED by A5 part 1, the first boot)**: `autoLoader` creates `system:'$undefined_procedure'/4` with `lookupProcedure`
  as pl-proc.c:2969-2971 does (`PL_pred`, no cache), and the boot defines it (boot/init.pl:949, vendored verbatim). The guard that returned the nil answer
  for a missing or undefined hook, its mutant (AUTOLOAD1-A3a) and the test-defined `system:'$undefined_procedure'/4` rows are gone; the white-box rows run on the
  booted database and steer the real hook through `user:exception/3` clauses (audit D-0416 item 2, option (a); the clause is asked first, init.pl:959-963). An
  UNBOOTED database (`setupProlog`: no boot file loaded) has no hook, and an undefined predicate there queries the missing hook (measured: the call raises the existence error of
  `system:'$undefined_procedure'/4` itself, after two "autoload loop" reports): the rows that call an undefined predicate run on the booted template.
- **`resetProlog` (RESOLVED by R2 TOP1; see the block "R2 TOP1")**: upstream sets `LD->autoload.nesting` and `.loop` to NULL in `resetProlog`
  (pl-pro.c:89-90), which `query_loop` calls (pl-pro.c:162); since TOP1 both exist (src/pl-pro.jl) and the row of test_top1_pro.jl reads both after the reset.
  `autoload_loop` is set by `test_autoload_loop` and cleared only there, as upstream.
- **The chain is a vector** (innermost last) instead of a linked chain of stack cells (`struct definition_chain cell` on the C stack).
- **The loop report is collected**: upstream's `Sdprintf` ("ERROR: autoload loop:", the chain lines, innermost first up to the definition)
  goes to `ld.messages` through `_qlf_Sdprintf!` (src/pl-qlf.jl), as the boot loop's; the kernel has no stream-side `Sdprintf`. The retry
  report (`warning("[Thread %d]: exception handler failed to define %s")`, the thread number is 1) is pl-init.c's `warning`, ported as
  `warning` (src/pl-init.jl; added later, unrun when this was written): print_message(error, message_lines(Lines)), or the text on `user_error`
  where upstream does not call Prolog. Its differences from `vwarning` are the `DIVERGES` lines at the function: `GD->initialised` is not tested
  (the test is true where `trapUndefined` calls it), the text arrives formatted and is not cut at `LINESIZ`, and the tracer of the flag
  `debug_on_error` is not started (owner DBG1).
- **`predicateName`** (pl-util.c:137) is the ORIGINAL helper `_autoload_predicate_name(gd, def)` in src/pl-proc.jl (pl-util.c is the third UPSTREAM header of that file since OPEN-ROWS-1b):
  `[module:]name/arity`, the prefix unless the module is `user` or the predicate is `P_LOCKED` and also in `user` (`isUserSystemPredicate`); no atom summary
  (50 characters) and no `(nil)` module (`GD->halt.cleaning`).
- `GD->procedures.undefinterc4` is not cached; `gd`, `ld` are arguments; the module and functor of `def` are fixed through the retries as upstream's locals.

Removal conditions: the hook guard went with A5 part 1 (see above); the reset went in with R2 TOP1; the `_boot_when!` stand-in was removed by WHEN2.

Tests: test/core_lang/test_autoload_trap.jl (LK-only white-box, on the booted database: a fresh local data, `user:exception/3` clauses as the hook with each
answer and the Pred argument, the retry's post-increment, the loop report, the restored chain, input context and frame, the flag and boot-session skips,
`autoImport` first, the refreshed definition, `predicateName`, and A1's `lTop` killer through `call(user:foo)`).
Tests (swipl-compared): test/core_lang/test_autoload_swipl.jl (the same hook as `user:exception/3` clauses run by swipl 10.1.19 and the kernel: each goal's answer and the
retry warnings, pinned between PINS-BEGIN/END).
Mutants: tools/mutants/AUTOLOAD1.py (A3b-A3r, and A1e, the mcall_cont `lTop` line, moved out of NOT LISTED; unkillable ones are under NOT LISTED with
their reason). Manifest: three rows (`_autoload_predicate_name`, `test_autoload_loop`, `autoLoader`), no `::Any` argument.

## TOP1 — `resetProlog`, `query_loop` and the prompt functions (R2, edit-only: nothing was compiled when this was written; the gate decides)

UPSTREAM: swipl-devel cbf4e1896275 — pl-pro.c (`resetProlog` :60-94, `halt_from_exception` :100-124, `restore_after_exception` :126-145, `query_loop`
:147-218), pl-trace.c (`resetTracer` :1882, `enable_debug_on_interrupt` :2092), pl-file.c (`validUserStreams` :1488, `PL_write_prompt` :1868,
`PrologPrompt` :3795), pl-fli.c (`PL_prompt_next` :5345), pl-write.c (`writeAtomToStream` :1318).

Ported:
- **src/pl-pro.jl**: `resetProlog(ld, clear_stacks)` (the user streams made current, the error on `user_input` cleared with `prompt_next` set, the pending
  exception cleared, `resetTracer`, `emptyStacks!` when `clear_stacks` and no `nb_setval/2` variable, and `autoload_nesting`/`autoload_loop` reset:
  the AUTOLOAD1 A2 DIVERGES is RESOLVED); `restore_after_exception` (tracing and debugging off; for `unwind(abort)` the `abort` event and the informational
  `unwind(abort)` message); `halt_from_exception` (`unwind(halt(S))` halts with `S & 0xff`); `query_loop(gd, ld, goal, loop) -> 1 | 0 | -1` over
  `system:goal/0`, with upstream's loop: after an exception the goal runs again only with `loop`, a halt ball, a thread exit or a user stream in error end it.
- **src/pl-trace.jl**: `resetTracer` and the flag half of `enable_debug_on_interrupt`.
- **src/os/pl-file.jl**: `validUserStreams`, `PrologPrompt` (prompt1/1's atom once, else prompt/2's at the start of a line, else `nothing`), `PL_write_prompt`
  (writes the prompt, flushes, clears `prompt_next`). **src/pl-fli.jl**: `PL_prompt_next`. **src/pl-write.jl**: `writeAtomToStream`.

DIVERGES (representation only unless marked):
- **`resetProlog` leaves out, by field, each with its owner**: `gc_status.blocked` and `LD->shift_status.blocked` (the garbage collector's step; the kernel's stacks grow
  by doubling, src/pl-gc.jl), `LD->in_print_message` (the `print_message/2` step), `LD->depth_info.limit` (P3, the `$depth_limit*` family), and in `resetTracer`
  `debugstatus.suspendTrace` and `debugstatus.retryFrame` (DBG1; the local data holds no field). The SIGINT handler of `enable_debug_on_interrupt`
  (`PL_signal`, `terminate_on_signal`) is left to the signal step: the flag is set and cleared, an interrupt does not reach the debugger.
- `resetProlog` calls `emptyStacks!` mid-life (written for the constructor): UNVERIFIED on the kernel, the gate decides. It resets the local, argument, trail and
  global stacks, the value table, the frames and the queries to the constructor's state, so a term reference or foreign frame id held across the call is
  invalid after it, as upstream. `query_loop` passes `clear_stacks = (ld.query == 0)`; the rows pin the effect through `ld.nfliframes`.
- **`_query_run_at_halt` (src/pl-init.jl) stays as it is (audit D-0403 item 5)**: DIVERGES, a reduced `query_loop(.., false)` for `PL_cleanup`; switching it to
  `query_loop` adds `resetProlog`, `restore_after_exception` and `halt_from_exception` to the at-halt query, a behaviour change. **Owner: TOP1b.**
- With the seam `gd.halt_exit` off `PL_halt` returns false, so `halt_from_exception` returns false; the rows read `gd.halt_exited`.
- The error exit of `query_loop` (`goto error`) leaves the foreign frame open, as upstream; the next `resetProlog` that empties the stacks closes it.
  One thread: `PL_thread_self()` is 1, so `halt_from_exception` is always tried and `exit_requested` is never set.

Left to TOP1b (status board, PROPOSED): `Sread_user`, `wrapIO`, `set_prolog_IO/3` (pl-file.c:5987, :6047, :6125), `Sread_terminal` (pl-os.c:2171-2224, :2462).
`prologToplevel`, `pl_break`, `currentBreakLevel` with the `break_level` flag (a `break_level` field), `PL_prompt_is_continuation` and `PL_prompt_string` are
TOP1b pieces A-D, see the block "TOP1b (A-D)" below.
Why: the stream layer dispatches on the closed enum `IOFUNCTIONS` and `S_read` takes no local data. **DECIDED (audit D-0403 item 3)**: a new function-set member plus an
`ld` reference in the stream handle, as the single DIVERGES (upstream reads the thread-local LD in `Sread_user`; the closed `IOFUNCTIONS` enum has no `ld`); owner TOP1b.
TOP1b is not on the first-boot path: after b2 and AUTOLOAD1 A5, before CONT1 C5/C6 only if a writer is free. Until then no read of `user_input` calls `PL_write_prompt`; the pty rows model `Sread_user`'s three lines by hand.

Tests: test/core_lang/test_top1_prompt_swipl.jl (twelve swipl 10.1.19 transcripts driven on a pty by evidence/TOP1/gen_top1_rows.py; swipl prints the prompt only for
a TTY stdin, pl-os.c:2171-2185; the test reads the committed evidence/TOP1/top1_rows.out; kernel side: `PL_write_prompt` over buffers sharing one position record) and
test/core_lang/test_top1_pro.jl (LK-only white-box rows of every function above, `# UNVERIFIED on the kernel: gate decides`; none was run).
Mutants: tools/mutants/TOP1.py (28; the abort branch's `Sclearerr` has no kill row and is under NOT LISTED). Manifest: eleven rows. Tier 1: src/pl-fli.jl gains
`PL_prompt_next` (no struct or existing body changed): the alloc pins x3 at the gate, expected unchanged.

## TOP1b (A-D) — the break level, `break/0`, `prologToplevel`, `PL_toplevel`, the terminal mode and the prompt queries (R2, edit-only: nothing was compiled when this was written; the gate decides)

UPSTREAM: swipl-devel cbf4e1896275 — pl-pro.c (`pl_break1` :227-276, `pl_break` :285-300, `currentBreakLevel` :303-308, `prologToplevel` :662-679),
pl-fli.c (`PL_toplevel` :5019-5027, `PL_ttymode` :5329-5341, `PL_prompt_is_continuation` :5364-5371, `PL_prompt_string` :5374-5398, `PL_dispatch` :5484-5506),
pl-os.c (`Sttymode` :2149-2152, `Sset_ttymode` :2154-2160), pl-ext.c (`FRG("break", 0, pl_break, 0)` :108), pl-prologflag.c (the `break_level` flag :2117-2121),
pl-setup.c (`LD->break_level = -1` :199), SWI-Stream.h (`SIO_RAW`, `SmakeFlag(28)`), SWI-Prolog.h (`PL_NOTTY`, `PL_RAWTTY`, `PL_COOKEDTTY`, `PL_DISPATCH_*`).

Ported (four commits on wip/top1b, one per piece, each with its manifest rows):
- **A**: `PL_local_data.break_level::Int` (the last field, initial -1), `currentBreakLevel(ld)` (src/pl-pro.jl), the flag arm of `break_level`
  (src/os/pl-prologflag.jl: `bl >= 0 && PL_unify_integer`, so the flag fails outside a toplevel as before), `SIO_RAW` (bit 27, src/os/pl-stream.jl),
  `TTY_COOKED`, `TTY_RAW`, `TTY_SAVE`, `Sttymode` and `Sset_ttymode` (src/os/pl-os.jl; the kernel has no tty, only the flag bit moves).
- **B**: `PL_ttymode`, `PL_prompt_is_continuation`, `PL_prompt_string` (src/pl-fli.jl) and `PL_NOTTY`, `PL_RAWTTY`, `PL_COOKEDTTY` (src/SWI-Prolog.jl).
- **C**: `pl_break1(gd, ld, goal)`, `pl_break(gd, ld)`, `prologToplevel(gd, ld, goal)` (src/pl-pro.jl), `PL_toplevel(gd, ld)`; `break/0` is registered in
  `PL_predicates_from_pro` through `pl_break_va` (an ORIGINAL registration adapter; upstream's `FRG` sits in pl-ext.c).
- **D**: `PL_dispatch(in, wait)` and `PL_DISPATCH_NOWAIT`, `PL_DISPATCH_WAIT`, `PL_DISPATCH_INSTALLED`.

DIVERGES (representation only unless marked):
- **`save_tabling_status`/`restore_tabling_status` in `pl_break1` are left out. Owner: TAB1** (the local data holds no tabling status; `tbl_status` has no
  kernel counterpart). **`debugstatus.suspendTrace` is left out. Owner: DBG1** (the same cut as `resetTracer`, TOP1).
- `Sinput`/`Soutput` in `pl_break1` are `Suser_input(ld)`/`Suser_output(ld)`, the kernel's convention (the streams belong to the local data, src/os/pl-file.jl:1318, :1328);
  the database `gd` is an argument of `pl_break1`, `pl_break`, `prologToplevel` and `PL_toplevel`, as `query_loop`'s. The goal is the atom as a term.
- `PL_prompt_string` answers a `String` (UTF-8, `REP_UTF8`) or `nothing` for upstream's NULL: there is no `char *` and no `PL_save_text` buffer.
- `PL_dispatch` is the no-hook form (`GD->foreign.dispatch_events` is NULL): `PL_DISPATCH_INSTALLED` answers false, every other mode true at once. Owner of the hook form:
  the embedding step (`PL_dispatch_hook`).
- `PL_ttymode`, `PL_prompt_is_continuation`, `PL_prompt_string`, `currentBreakLevel` take the local data as an argument (upstream's `LD`/`GET_LD`).
- **Struct change**: `PL_local_data` gains `break_level` (the one appended field, one more positional entry in the constructor, src/pl-global.jl): a Tier 1 gate,
  the alloc pins x3 (test_zero_exports, test_local_stack, test/foreign/test_query, test_rules_swipl pin the constructor's allocation), and the warm daemon restarts by itself.
- `break/0`'s owner in docs/r2_owners.tsv (`pred:break/0`, line 109) is DBG1 and moves to TOP1b at the owners step; until then the port check may report the line.

The audit ruled on where the stream handle's local data lives (A-0321 Q1; `IOSTREAM.handle` is at the four-member Union limit of test/test_type_discipline.jl
`field_type_ok`): pieces **E** and **F** are written, see "TOP1b (E, F)" below. **G** (`ResetTty` in `initIO`, `Sread_terminal`; a fresh local data has `prompt_next` true) is
written in S13TTY1; **H** (`_query_run_at_halt` onto `query_loop`, src/pl-init.jl; its own gate) is NOT written.

Tests: test/core_lang/test_top1b_swipl.jl (twelve testsets; seven swipl 10.1.19 pins tb01, tb02, tb03, tb03n, tb04, tb06a, tb06b generated by
evidence/TOP1B/gen_top1b_rows.py and held between `# PINS-BEGIN` / `# PINS-END`; the rest hand-written from the C with the line named, every row
`# UNVERIFIED on the kernel: gate decides`; the toplevel rows use `system:` stand-ins for `$query_loop`/`$toplevel` on an unbooted database, as test_top1_pro.jl).
The old row t_e15 of test_prolog_flag_swipl.jl (the flag fails outside a toplevel) must still pass.
Mutants: tools/mutants/TOP1B.py (28; one declared equivalent; the skiplevel and tracing restores of `pl_break1` have no kill row, listed in the header). Manifest: nine
rows in the term-type block plus three (`Sttymode`, `Sset_ttymode`, `PL_dispatch`) outside the term-type block; `noalloc=true` is GUESSED for `currentBreakLevel`, `Sttymode`, `PL_dispatch`.

### TOP1b (E, F) — `Sread_user`, `wrapIO`, `closeWrappedIO`, `set_prolog_IO/3`, `getIOStreams`, `Swrite_stderr` (R2, edit-only: nothing was compiled or run; the gate decides)

UPSTREAM: swipl-devel cbf4e1896275 — pl-file.c (`Sread_user` :5992-6004, `wrapIO` :6150, `closeWrappedIO`, `getIOStreams`, `set_prolog_IO/3` :6125, `Swrite_stderr`).

Ported (commits 4616c999 E, 1aaee69f F, rows f10ba0fa, mutants 46196b80, all on wip/top1b):
- **E**: `abstract type AbstractLocalData`, `LDTable = Vector{Union{Nothing, AbstractLocalData}}`, `registerLocalData!`/`unregisterLocalData!`, `mutable struct wrappedIO`
  (`table::LDTable`, `ld::Int`, `user_read::Bool`, `saved_flags::UInt32`) in src/os/pl-stream.jl; `Sread_user(ld::PL_local_data{T}, s, wio, mem, from, size)` (and a `::Nothing`
  method answering -1), `closeWrappedIO`, `wrapIO(gd, ld, s, read)`, `WRAP_CLEAR_FLAGS` in src/os/pl-file.jl. `S_read` sends a wrapped reader to `Sread_user`
  (else `S_read_wrapped`, the old body), `S_close` a wrapped stream to `closeWrappedIO` (else `S_close_wrapped`, the old body).
- **F**: `Sstderrfunctions`, a new member of `@enum IOFUNCTIONS` (its `_enum_hash` manifest row exists), `S_write`/`S_close` dispatch on it, `Swrite_stderr`,
  `getIOStreams(ld, tin, tout, terror)`, `pl_set_prolog_IO3_va` (registered as `set_prolog_IO/3`, PL_FA_VARARGS, in the table of src/os/pl-file.jl).
  `pred:set_prolog_IO/3` is registered, so docs/r2_owners.tsv needs no owner line for it (it lists none; `r2_owner_violations` would report one as R2-OWNER-STALE).

Struct changes (Tier 1; the warm daemon restarts by itself): `PL_global_data` gains the LAST field `const ld_table::LDTable` (src/pl-global.jl; `setupProlog` passes `LDTable()`;
src/gd_template.jl policy `ld_table=:streams`: a copy gets an empty table, a template holding an entry is refused); `IOSTREAM` gains the LAST field
`wrapped::Union{Nothing, wrappedIO}` (two members; `handle` stays at four). `PL_local_data{T}` is now `<: AbstractLocalData`. Alloc pins to re-measure, not guess:
test_zero_exports, test_local_stack, test/foreign/test_query, test_rules_swipl; and test/db/test_gd_template.jl (alias census over the copy).

DIVERGES (the five of writer 6; representation only):
1. `wrappedIO` carries the TABLE (`table::LDTable`) next to the index, because `S_read(s, ...)` has no `gd`; a module-level registry is not taken (tools/lint_globals.jl forbids
   module-level mutable state). **Owner: TH1** (the table's home).
2. A wrapped stream keeps its `handle` and `functions`; `wrapped !== nothing` is the marker (upstream replaces both with the record and a `Swrappedfunctions` block), so
   `file_name`, `Ssize`, `isStringStream` need no edit. **Owner: TH1.**
3. A stream wrapped twice keeps ONE record: the earlier engine is unregistered and the new one registered in its place. **Owner: TH1.**
4. `wrapIO` sets `ld.GD = gd` when it is nothing (`Sread_user` reads `ld.GD`). **Owner: TH1.**
5. `controlWrappedIO` is left out: the kernel's function sets have no `control`. **Owner: TH1.**

Type discipline and the JET risk (audit D-0420 item 1): every new field is concrete by `isconcretetype` and the `Any` scan finds no `Any`. The typeassert form
(`gd.ld_table[i]::PL_local_data{T}`) needs `T` at the use site, but `S_read` is reached from `S__fillbuf(s)`, and a stream is not parametrised. EXPECTED: `JET.report_opt`
reports ONE runtime dispatch in `S_read`, the call `Sread_user(w.table[w.ld], ...)` on a `Union{Nothing, AbstractLocalData}` (`Sread_user`'s own body is type-stable). It is
one call per buffer fill, not on the run loop. RULED (audit D-0433, Shivaji 2026-11-06): option (a), the ONE allowlist entry `S_read` -> `Sread_user(::Union{Nothing,AbstractLocalData}, ...)`
(test/static_analysis_manifest.jl `JET_DISPATCH_ALLOWED`; the entry names the function and the argument types, not a module), because upstream does the same thing (pl-file.c:5987-5997,
an indirect call per buffer fill, same as upstream). Nothing else is loosened: `S_read` stays at exactly one JET report, `S_write`, `S_close`, `S_read_wrapped`, `S_close_wrapped`,
`S_seek64` and `Swrite_stderr` at none (`JET_DISPATCH_FAMILY`, part `jet_allowlist` of test/static_analysis_body.jl), `nonconcrete_fields` stays empty and `field_type_ok` is unchanged; a new runtime
dispatch anywhere else goes to the audit. The rejected options: (b) a manual union split over the three term types (the set of `T` is open); (c) parametrise `IOSTREAM{L}`/`wrappedIO{T}`
(touches the stream layer, plan 7 (d)); (d) a `FunctionWrapper`-style closure (a new dependency); (e) run the hook from the callers of the reading predicates (changes WHEN the prompt appears, plan 7 (c)).

Tests: test/core_lang/test_top1b_wrap_swipl.jl (21 pinned cases e01-e17 from swipl 10.1.19, generated by evidence/TOP1B/gen_top1b_wrap_rows.py between PINS markers, plus
hand-written white-box testsets: registry, wrapIO, wrapIO twice, close, `Sread_user` direct, freed entry, set_prolog_IO/3 flags, `Swrite_stderr`, template refusal; every row
`# UNVERIFIED on the kernel: gate decides`). Mutants: tools/mutants/TOP1B.py now 78 (two declared equivalent, E1 and E2); TARGETS_EF lists the wrap, top1b, top1_prompt, lb5b_prompt, top1_pro,
db/test_gd_template and prolog_flag files and fifteen stream tests (D-0238).

## LB4 b2 — the atomic boot: every database is a copy of one booted from boot/init.pl (R2 loader_boot, audit D-0286, D-0354)

What LB4 b2 changes (edit-only: nothing was compiled when this was written; the first boot run and the gate decide). Upstream
files, swipl-devel cbf4e189:

- **pl-setup.c** `setupProlog`: the old body of `PL_global_data{T}()` (flag table, built-ins, operators) is now
  `setupProlog(T)` (src/pl-global.jl), the UNBOOTED database. `boot_global_data(T)` (src/pl-qlf.jl) is the boot over it: a
  fresh engine runs LB3's `boot_from_source!` over `[HOME/boot/init.pl]` (pl-init.c's boot branch, as src/CMakeLists.txt
  builds boot.prc), then checks that the engine's stacks are empty again. `PL_global_data{T}()` is
  `PL_global_data_from_template(T)`, and the registry's default build (`gd_template(T)`) is `() -> boot_global_data(T)`: the
  boot is paid once per process and term type, every later database is a copy (LB4 b1's template). The precompile workload
  uses `setupProlog(T)`, so precompiling neither boots nor fills the registry.
- **The stand-ins go.** boot/init.jl and the `_boot_*!` clause builders of src/pl-ext.jl (init.pl, syspred.pl, bags.pl,
  attvar.pl, when.pl sets) are deleted: those predicates are defined by the boot files themselves.
- **pl-qlf.c** `addClauseWic`: a clause the boot cannot compile prints `Failed to compile: ` followed by the clause
  (`pl_write(term)`, pl-qlf.c:3220-3238; `_qlf_pl_write!`).
- **pl-error.c** `printMessage` / `printMessagev` (pl-error.c:992-1063): a message calls `print_message/2` of
  boot/messages.pl in a foreign frame, nesting bounded by `OK_RECURSIVE` (10), the wakeup state saved and restored, the
  fallback branches' `Sdprintf`/`PL_write_term(Serror, …)` collected on `ld.messages` as the boot loop's diagnostics are
  (a representation difference). A message print_message/2 handles reaches a test through a `user:message_hook/3`
  collector.
- **The compiler's variable names** come from the global variable `$variable_names` (init.pl:1948-1949 `b_setval`);
  the field `ld.variable_names` is removed (a struct change of `PL_local_data`).
- **pl-vmi.c** `b_throw_resume`, the `unwind(_)` branch (pl-vmi.c:5266-5278): a catcher's recover goal does not stop an
  `unwind(_)` ball; the goal is wrapped as `'$recover_and_rethrow'(Recover, Ball)` (`FUNCTOR_drecover_and_rethrow2`).
- **`load_file!(gd, ld, path)`** is `load_files(Path, [])` in `user` through the query API and returns `(status, ball)`:
  `:ok`, `:failed`, or `:exception` with the uncaught ball (the old shape is gone; docs/release-notes/unreleased.md).
- **Recorded DIVERGES** (D-0354 ruling 1): the kernel boots with `threads` false, upstream's single-thread build; the oracle
  rows on the thread paths (`$mt_load_file`, with_mutex, message queues) are pinned as DIVERGES with the upstream line.
  Open for the audit: `-O` at the boot (the oracle rows are generated without it), `open_shared_object` (syspred.pl's
  foreign-library branches).
- **`open_shared_object/2,3` binds everything at open** (DIVERGES, recorded 2026-12-22, S13DT): an object with an
  unresolvable function is refused under every option; swipl 10.1.20 binds lazily by default and opens it, refusing
  only under `now(true)`. Comment at `open_shared_object` (src/pl-load.jl), pinned in test/db/test_s13cz_swipl.jl.
- **`statistics(erased_clauses, _)` after clause GC** (DIVERGES, recorded 2026-12-22,
  S13DT): after one retracted clause and two collections swipl 10.1.20 still counts 1, here
  0 (no lingering clause references; upstream's cause not traced). Comment at
  `cleanDefinition!` (src/pl-proc.jl), pinned in
  test/core_lang/test_erased_clauses_swipl.jl.

Tests: test/db/test_boot_image_swipl.jl (T1 predicates, T3 source files, H12), test/db/test_boot_clauses_swipl.jl (T2: a
hash per static predicate, 1389 rows), test/db/test_boot_messages_swipl.jl (T4: the boot messages); oracle swipl 10.1.19, two
byte-identical runs. Mutants: tools/mutants/LB4B2.py (19). Handoff: evidence/LB4B2/handoff.md.

**LB4 b2 checklist: what the first boot exposes** (pinned in the tests, each with its cause; dispatcher rulings on the
boot-files STOPs, option (b) and option 1, provisional and pending audit; every list only shrinks). Upstream lines at
cbf4e189.

- **The boot loads whole** (T3, missing_prolog, cols; re-measured at the LB4 b2 gate, 2026-11-04). The earlier "tabling chain"
  (boot/tabling.pl:2356 `:- table` raising `existence_error('$tabling':'$tbl_trienode'/1)`, the message's translation reaching
  `'$dwim':'$dwim_predicate'/2`, tabling.pl's load ending at :2356 and topvars.pl never loaded) is gone: pl-wrap.c's
  `wrap_predicate` landed with TAB1-min, so the five `'$wrap$...'` closures (`'$tabling':'$wrap$eval_subgoal_in_residual'/2`,
  and `system:'$wrap$answer_count_restraint'/0`, `'$wrap$radial_restraint'/0`, `'$wrap$tabled_call'/1`, `'$wrap$undefined'/0`)
  exist on both sides and are compared as any row (they are rows of the oracle's .out; their names are code lists there; the old
  LD12 rewrite that deleted them from the oracle is removed). T3 lists the same 24 files on both sides and differs in one count:
  load.pl 22 vs 23 (threads.pl's `'$load_context_module'/3` fact, which load.pl:78-80 does not consult in the single-thread
  configuration, FLAG F6). T1 has no cols difference and no lacking module. T1's ONLY rows were `system:when/2` and
  `system:trigger_first/2` (the AV8 stand-in `_boot_when!`, src/pl-ext.jl, which defined them natively where swipl has them in
  library/when.pl, not in the boot image); WHEN2 removed the stand-in, `_BI_KERNEL_ONLY` is empty.
- **trie_gen_compiled/2,3** (T1 missing_prolog): system predicates with supervisor code that pl-trie.c:4975-4987
  (initTries) creates; made by TR4's `initTries!(gd)` (see the TAB1 TR4 section); the two rows are in the boot image, the kernel-prolog list is empty.
- **T4 and dwim**: test_boot_messages passes with `_BM_KNOWN` empty, before and after DWIM1 (src/pl-dwim.jl registers
  `'$dwim_predicate'/2`, pl-ext.c:156 -> pl-dwim.c:200, and `dwim_match/3`, pl-ext.c:155 -> pl-dwim.c:179): the guard's rows
  need no pin for it, and a message whose translation reaches the predicate now finds it.
- **unknown=warning (FLIPPED by DWIM1; ruling on A-0317, audit D-0413 items 1-2).** With `unknown=warning` S_UNDEF (pl-vmi.c;
  src/pl-wam.jl) calls print_message/2 with `error(existence_error(procedure, P), _)`; the translation reaches
  `dwim_predicates/2` (messages.pl:466-470) -> `dwim_predicate/2` (dwim.pl:449-457) -> `'$dwim_predicate'/2`. Until DWIM1 the
  kernel did not register it, so the call RAISED `error(existence_error(procedure, '$dwim':'$dwim_predicate'/2), context('$dwim':dwim_pred/2, _))`;
  now it collects `unknown_in_module_user`, then `error(existence_error(procedure, zz_nopred_xx/0), _)`, and fails, as swipl 10.1.19.
  test_set_flag_swipl.jl ("unknown=warning") compares the kernel's two messages and its answer with `_SF90_PINNED` and `no`
  (`ours == theirs`; refusal-flip rule, D-0375/D-0376, the `_SF90_KERNEL_DIFFERS` pin is gone). The two predicates left DBG1 in
  docs/r2_owners.tsv with DWIM1's landing (the rest of DBG1 stays).
- **DWIM1 (src/pl-dwim.jl; test/core_lang/test_dwim_swipl.jl, tools/mutants/DWIM1.py).** `dwim_match/3` and `'$dwim_predicate'/2`
  are ported as pl-dwim.c has them; `dwim_match/2` is Prolog (boot/syspred.pl:230) and `'$dwim_predicate'/2` enumerates the procedures
  of the ONE module its argument strips to (the walk over the super-modules is Prolog, boot/dwim.pl). DIVERGES (representation only,
  as `pl_current_predicate`): the answers come in the table's key order (swipl: the hash order of `module->procedures`), so the rows
  compare each answer set sorted; the 1024-byte stack buffers of `subwordsTransposed` are vectors. Oracle: swipl 10.1.19 answers
  the 35 rows on the three term types. A wide-character atom name is read as swipl reads it (`stringAtom` of a `wchar_t` array as a
  `char` string: UTF-32LE bytes up to the first NUL); rows t32 and t33 agree.
- **missing_foreign = 388**: swipl's foreign (C) predicates in the boot modules the kernel does not register yet (T1);
  the count only falls, by the steps that register them (R2 owners table).
- **test_load L1-L6** (test/files/test_load_swipl.jl `_TL_KNOWN_DIFFS`, `(line, kernel, swipl)` per line):
  L1 `'$dwim_predicate'/2` FLIPPED by DWIM1 (the cases "directives", "disjunction", "if-then", "negation" are `ours == theirs`),
  L2 `'$syspreds':'$foreign_predicate_source'/2` (pl-proc.c:4146, owner PR1),
  L3 `:- dynamic(p/1 as incremental)`: `'$tabling':unwrap_monotonic/1` calls `prolog_wrap:unwrap_predicate/2` (pl-wrap.c),
  which is undefined (owner WRAP1, docs/r2_owners.tsv): the directive raises and the loader prints undefined_export
  (prolog_wrap, unwrap_predicate/2) where swipl answers `ok`. L4 `initialization(main)` (swipl autoloads library(main)
  and prints an initialization_error for main/1; since DWIM1 the kernel's load is `ok` and runs main/0, whose `set_signals`
  reaches the undefined `'$syspreds':'$on_signal'/4`, so line 2 carries that existence_error: owner Q10, docs/r2_owners.tsv).
  L5 FLIPPED at the LB4 b2 gate (audit D-0410
  item 7): redefineProcedure no longer refuses, and both rows (a predicate another file defined; asserted-then-file) load as
  swipl 10.1.19 loads them (`ok`, then `warning redefined_procedure(static, s/1)`), compared with `@test ours == theirs`.
  L6 a reconsult: `startConsult` starts a reload on the S09 stack (`startReconsultFile`, src/pl-srcfile.jl); it raised NotPortedError on main before.
- **T1 driver** (fixed): `locked` is read as `'$get_predicate_attribute'(M:H, system, 1)` (pl-proc.c:3472-3473); the
  driver had asked predicate_property(_, system), which syspred.pl does not define, and compared 0 with P_LOCKED.
- **T2 rewritten rows**: the four `_BC_REWRITTEN` hashes are swipl's, computed by the driver over the clause texts the
  single-thread configuration compiles (evidence/LB4B2/rw.pl); the kernel's equal them.
- **The template keeps no autoImport link of the boot session** (fixed, ruling R-A, audit D-0377 item 2).
  compileFileList's last call (pl-qlf.c:4811-4812, `user:'$load_additional_boot_files'/0`) linked user's procedure to
  system's definition (autoImport, pl-proc.c:2870-2903), and a user clause for it was refused
  (`permission_error(redefine, built_in_procedure, ...)`, overruleImportedProcedure pl-proc.c:507-509). A started swipl
  loads the saved state, and autoImport links made while compiling the boot files are run-time resolution, not saved
  state: the writer records a reference by its definition's module (saveXRProc, pl-qlf.c:2646-2648), the loader
  resolves it afresh (XR_PRED, pl-qlf.c:771-777), and only the 'I' records carry links (pl-qlf.c:3257-3271). So
  `drop_boot_autoimports!` (src/gd_template.jl) gives the 96 such procedures (user's and ten boot modules') a fresh
  definition; system's 139 weak imports stay. Rows in test/files/test_qlf_swipl.jl.
- **when/2's boot stand-in is REMOVED (WHEN2, audit D-0446 item 1).** `_boot_when!` (a `# DIVERGES` marker; ruling on wh05-wh07,
  option 1, audit D-0378) defined when/2 and trigger_first/2 in `system` while trapUndefined's autoloader was deferred. Since
  AUTOLOAD1 the autoloader works (src/pl-proc.jl), so when/2 is autoloaded from library/when.pl as in swipl:
  `current_module(when)` fails until the first when/2 call, `imported_from` gives `when`, a pending `when(nonvar(X), G)` works.
  Rows wh05-wh07 answer as before; new rows wm01-wm04 (test_attvar_wakeup.jl) pin swipl 10.1.19's answers.
- **Rows that agree with swipl since the first boot**: test_attvar_wakeup.jl nv04 ('$attvar':uhook/3) and fz02, fz06,
  fz10, fz11, fz13, fz14 (frozen/2) lost their known-difference pins and assert swipl's answer.
- **The copy resets the cached working directory** (src/gd_template.jl; audit D-0408 item 4). `GD_COPY_POLICY` has a third
  kind, `:reset`: the copy gets the start-up value `GD_COPY_RESET` names for the field (the value `setupProlog` passes to the
  constructor), not the template's. `paths_CWDdir` is the one field: upstream sets `GD->paths.CWDdir = NULL` at start
  (pl-os.c:989) and computes it at the first `PL_cwd` (:1860-1866), so a database made after the boot has no cached directory
  and `working_directory/2` answers the directory of the process when it is asked. Row and mutants LB4B2-CWD1, CWD2.

## CT1a — `setlocale/3` (pl-ctype.c, pulled into LB4 b2: the boot's `os_user_lang` calls it; edit-only, the gate decides)

The boot (boot/messages.pl `os_user_lang`) calls `setlocale(messages, _, '')` under `catch/3`; a predicate undefined in the
boot session ends the boot, so `setlocale/3` of swipl-devel cbf4e189 `src/os/pl-ctype.c` (`PRED_IMPL("setlocale", 3,
setlocale, 0)`, with `lccats`) is ported ahead of the rest of that file.

- **Split.** The categories (`LC_*`, `lccat`, `lccats` in upstream's order) are in src/os/pl-ctype.jl, which loads BEFORE
  the FLI; the predicate (`pl_setlocale3_va`, the text reader `_ctype_chars`, libc's call `_libc_setlocale`, the table
  `PL_predicates_from_ctype`) is in src/pl-sys.jl, which needs the FLI. src/pl-sys.jl carries the second `# UPSTREAM`
  line for pl-ctype.c. The table is registered after glob (pl-ext.c:526, `REG_PLIST(ctype)`) in `_PRED_TABLES` and
  `_FOREIGN_VA`, so every `_FOREIGN_VA` index after glob moves up by one.
- **Platform: the `LC_*` values are glibc's** (`<locale.h>` -> bits/locale.h: LC_CTYPE 0, LC_NUMERIC 1, LC_TIME 2,
  LC_COLLATE 3, LC_MONETARY 4, LC_MESSAGES 5, LC_ALL 6), as the kernel runs on Linux/glibc (`LIBC`, src/os/pl-os.jl). A libc
  with other values (musl, macOS, Windows) needs its own table; DIVERGES owner: none needed, the CI runs ubuntu-24.04 only (glibc 2.39, the version of the pins).
- **Semantics as pl-ctype.c:912-955.** The text of A1, and of A3 when it is nonvar, is read as `PL_get_chars(.., CVT_ATOM|
  CVT_EXCEPTION)`: ISO Latin-1 text, so a character above 0xFF raises `representation_error(encoding)` (swipl 10.1.19:
  context message 'cannot represent text using encoding iso_latin_1') and the name ends at its first NUL. Then: category by
  name; Old = libc `setlocale(cat, NULL)` unified with A2 as an atom; when `PL_compare(A2, A3)` is not equal, libc
  `setlocale(cat, locale)` sets it (a NULL A3 only queries); NULL with errno ENOENT -> `existence_error(locale, A3)`, any
  other errno -> `system_error` (ERR_SYSCALL "setlocale"); an unknown category -> `domain_error(category, A1)`.
- **DIVERGES (representation only):** the old locale is an atom of its UTF-8 text; the comparison raises no `CMP_ERROR`
  (the kernel's compare raises nothing); a failed query fails. `lccats` is a tuple, not a NULL-terminated array.
- **DIVERGES (errno; representation only, owner: CT1, the platform locale step that keeps `updateLocale`, D-0408 item 3; measured at the first kernel run):** glibc 2.39 sets `errno` to ENOENT only the FIRST time it fails to
  find a locale name and leaves it untouched on every later try of that name (a C program with `errno = 0` before the
  second try reads `0`), so upstream's `errno == ENOENT` test (pl-ctype.c:938) rests on whatever `errno` held before; swipl 10.1.19 answers
  `existence_error(locale, Name)` every time because its `errno` stays ENOENT by accident. The kernel clears `errno` before
  the call (`_libc_setlocale`) and reads a failure that left it 0 as ENOENT; another errno (EINVAL for a name of 5000
  characters, row t24) stays `system_error`. Mutants CT1a-A3, A3b, A4.
- **The character 0 (NUL-ATOM-1):** a locale name may hold it; libc reads the name up to its first NUL (`_ctype_chars` cuts it
  there). Rows t25 (`'C'`), t26 (`ok`) and t31 (`representation_error(encoding)`) agree with swipl.
- **LEFT to the port of pl-locale.c, owner CT1:** `updateLocale(category, locale)` (`#ifdef O_LOCALE`), the update of the
  default locale object after a successful set. It shows in `locale_property/2`, `current_locale/1` and `format/2`'s
  grouping, whose rows are `pred:locale_create/3` and its neighbours in docs/r2_upstream.tsv (class `other`). The gate
  regenerates the R2 tables: the row `pred setlocale/3` flips missing -> done and the owner line
  `pred:setlocale/3	CT1` of docs/r2_owners.tsv goes; the updateLocale half stays with CT1.
- **Rows:** test/core_lang/test_setlocale_swipl.jl (t0..t31, swipl 10.1.19's answers byte-identical in two runs and under
  LANG=C, LANG unset, LC_ALL set); the locales named are C, POSIX, '' and C.utf8, and every row puts the locale and its
  environment variables back. Mutants: tools/mutants/CT1A.py.

## CT1b / CT1c — the rest of pl-ctype.c: `char_type/2`, `code_type/2`, the case predicates, `normalize_space/2` (edit-only, UNTESTED, nothing compiled)

- **src/os/pl-ctype-pred.jl** (loaded after pl-dwim.jl; its table `PL_predicates_from_ctype_pred` is the LAST of `_PRED_TABLES` and `_FOREIGN_VA`, so the
  dispatch indices of the earlier tables stay): CT1b `char_type/2`, `code_type/2` with the class tests and the enumeration; CT1c `downcase_atom/2`,
  `upcase_atom/2`, `string_lower/2`, `string_upper/2` (all `modify_case_atom`), `normalize_space/2` (`write_normalize_space` through the output redirect),
  `enc_from_locale`, `init_locale` (the last two are written, not called at boot: a text stream here is UTF-8).
- **Rows:** test/core_text/test_char_type_swipl.jl (t0-t41) and test/core_text/test_ctype_text_swipl.jl (t0-t33, plus a unit test of `enc_from_locale`);
  swipl 10.1.20's answers, identical in two runs. Mutants: tools/mutants/CT1B.py, CT1C.py.

## CONT1 — continuations at run time: `reset/3`, `shift/1`, `shift_for_copy/1`, `call_continuation/1` (R2, audit D-0402 item 2d; pl-cont.c, pl-vmi.c, pl-gc.c at swipl-devel cbf4e1896275)

What CONT1 adds (written edit-only on top of LB4 b2's declarations and compile side; nothing was compiled or run when this was written):

- **The instructions** (src/pl-wam.jl): `I_RESET` and `I_EXITRESET` (pl-vmi.c:5754-5833; `FR_INRESET` on the `reset/3` frame, and the
  `mcall_cont` branch of `i_metacall_common`, :5529-5535, so a control construct under `reset/3` runs through `'$meta_call'/1`), `I_CALLCONT`
  (:5839-5862, with the `call(Goal)` shortcut), `I_SHIFT` / `I_SHIFTCP` / `shift_common` (:5874-5915) and the non-engine branch of `I_YIELD`
  (:2410-2418: `permission_error(execute, vmi, 'I_YIELD')` through the new `ERR_PERMISSION_VMI`, src/pl-error.jl).
- **src/pl-cont.jl** (new, after pl-gc.jl): `findReset`, `env_functor`, `env3_predicate`, `is_last_call`, `put_environment`, `put_continuation`,
  `shift`, `push_continuation` (pl-cont.c:74-548). `put_environment` builds `'$cont$'(Module, Clause, PC, Slot...)` with the slots the
  liveness walker finds active; `push_continuation` reads it back and pushes the frame.
- **src/pl-gc.jl**: `walk_state`, `walk_and_mark`, `mark_active_environment` and the four mark/clear leaves (pl-gc.c:1709-1726, 1866-2287): which
  variables of a frame are read before they are written from a given instruction on. `src/pl-fli.jl`: `PL_cons_functor_v`, `PL_cons_list_v`.
- **src/pl-global.jl** grows by five fields (`procedures_reset3`, `dtbl_reset6`, `call_continuation1`, `dmeta_call1`, `findall_loop4`; the
  last is looked up by `findReset`, as upstream does): Tier 1, allocation pins on all three term types.
- **DIVERGES (representation only, logged in the comments):**
  - `lTop`: upstream's `shift` trims `lTop` (pl-cont.c:403-413, the assignments at :407 and :411) and `shift_common`'s `PL_close_foreign_frame`
    (pl-vmi.c:5891; `lTop = (LocalFrame) fr` at pl-wam.c:349) sets it back to the foreign frame opened before the trim (pl-vmi.c:5889;
    pl-wam.c:327), so the net `lTop` is the one before `shift`. Here `shift` uses `setLTop!` (which drops the records of the dead frames) and
    `shift_common` raises `lTop` to the foreign frame's base before the close (a raise, nothing dropped). The net `lTop` is upstream's.
  - The PC of a `'$cont$'` term is stored as `pc - 1` (swipl's 0-based offset); `push_continuation` adds the 1 back (`codes[offset + 1]`).
  - `push_continuation` asks for `SIZEOF_LOCALFRAME + variables + LOCAL_MARGIN` cells (the margin is the stack's own spare upstream); growing
    the local stack moves nothing here, so there is no `retry`. The blob word upstream stores below the frame (atom-GC protection) is
    left out: `gd.clause_refs` keeps every clause. `onStackArea(local, cl)` is left out: a clause is a Julia object.
  - The text of `Shift: clause of ...` (the `shift_check` flag) names the predicate with `_cont_predicate_name`; the backtrace and the clause
    number of that message are left to DBG1.
- **Left to later steps (refused by name, owner in the message):** the `'$tbl_reset'/6` branches of `I_RESET` / `I_EXITRESET` and
  `push_continuation_list` (TAB1: they need the worklists of tabling); the engine branch of `I_YIELD` (TH1). `PL_Q_ALLOW_YIELD` is declared
  (src/SWI-Prolog.jl) but no query carries it, so only the permission error is reachable.
- **An erased clause** in a resumed frame is restarted as upstream restarts it (`clause_clref` answers for any serial of the append-only
  table); the first run reads it through a retract between `shift` and `call_continuation`.

Tests: test/core_lang/test_cont_run_swipl.jl (43 rows against swipl 10.1.19, two byte-identical runs, evidence/CONT1/cr_rows.out) and the six
`c_*` rows of test/core_lang/test_cont_boot_swipl.jl, which now assert swipl's answers. Read first if the kernel differs: r_slots (where
`<inactive>` sits), r_lco (the empty list), r_ctx (a transparent frame's context), r_nested (which `reset/3` takes a ball). Mutants
tools/mutants/CONT1.py (26, one equivalent with its reason; the choice-slot restore has no separating row and is listed as such).

## AUTOLOAD1 (A5, part 1) — the A1c row, the first-boot list (R2, audit D-0397 item 3, D-0398 item 2, D-0400 item 2; edit-only: nothing was compiled when this was written; the gate decides)

UPSTREAM: swipl-devel cbf4e1896275 — boot/init.pl (`'$undefined_procedure'/4` :949-969), boot/autoload.pl (`'$autoload'/1`, `set_autoload/1` :945-946),
pl-proc.c (`autoLoader` :2962, `trapUndefined` :3008-3063), pl-init.c (`vwarning` :2347). Plan and list: evidence/AUTOLOAD1/handoff_a5.md.

Written: the Prolog half of the hook is upstream's own text, vendored verbatim (vendor/swipl-devel/boot); the loader defines it at the first boot
(LB4 b2), so no Prolog is written here. `autoLoader` already reaches it as pl-proc.c does. The A1c mutant (mcall_cont's `ld.environment_frame = FR`)
changes only the parent frame of the autoloader's query: the DEFERRED KILL declaration in tools/mutants/AUTOLOAD1.py is replaced by a KILL naming the
LK-only row "A1c's killer" of test/core_lang/test_autoload_trap.jl, in its post-boot form (audit D-0416 item 2, option (a)): the real hook runs a
`user:exception(undefined_predicate, foo, retry)` clause through `call(user:foo)`; the clause records `prolog_current_frame/1`; the row walks the
frames as `parentFrame` does (exception/3 -> `$undefined_procedure/4` -> the query's top frame `$c_call_prolog/0` -> its `saved_environment`, which
must be foo's frame). The pool records are copied inside the `at` callback, and the clause ends in `true` so that exception/3's frame is not
replaced by a last call. The swipl-compared form needs `prolog_frame_attribute/3` (DBG1).

Post-boot part 1 (done): the test-hook rows converted (A1c's G1 row included), the hook guard, its mutant (A3a) and the TRANSIENT DIVERGES deleted The swipl-compared rows are test/core_lang/test_autoload_swipl.jl (new): 18 goals over 12 `user:exception/3` clauses, the kernel's
answers and retry warnings against pins generated from swipl 10.1.19 (evidence/AUTOLOAD1/gen_autoload_rows.py).
Post-boot part 2 (done): the af08 flip (the rows of test_autoload_flag_swipl.jl run on the booted database; af08 is swipl-compared; the LK-ONLY existence-error
half, `_AF_KERNEL_DIFFERS` and the `gd.bootsession` toggles are gone; row af26 for the message). 
The retry warning through `print_message/2` is done (added later, unrun when this was written): pl-init.c's `vwarning` is `warning`
(src/pl-init.jl) with no struct change, `GD->initialised` left out under a `DIVERGES` line; the rows are in test_autoload_swipl.jl and
test_autoload_trap.jl, the mutants AUTOLOAD1-W1-W9. Left: the clause/2 `@assert` removal with the NF2-C5 kill row.

## LB6a — reload bookkeeping: `startReconsultFile`, `reloadContext`, the reload branches of the assert path, the attribute and metapredicate recording, `visibleClause` with the reload generation (R2 loader_boot, audit D-0403 item 6 and D-0415; edit-only: nothing was compiled when this was written; the gate decides)

UPSTREAM: swipl-devel cbf4e1896275 — pl-srcfile.c:889-1405 (`GEN_RELOAD`, `startReconsultFile`, `find_clause`, `advance_clause`, `copy_clause_source`, `keep_clause`,
`equal_clause`, `reloadHasClauses`, `isRedefinedProcedure`, `reloadContext`, `assertProcedureSource`, `setAttrProcedureSource`, `check_ssu`, `fix_attributes`, `fix_det`,
`fix_ssu`, `setMetapredicateSource`, `equal_meta`, `fix_metapredicate`; `acquireSourceFileNo` :355, `releaseSourceFileNo` :408), pl-inline.h:655-680 (`visibleClause`),
pl-index.c:155-162 (`STATIC_RELOADING`), pl-proc.c:2235-2242 (`clear_meta_declaration`), 1722-1740 (`freeClause`, the release part), 3996-4004 (`redefineProcedure`),
pl-thread.c:8682-8704 (`popNPredicateAccess`), pl-incl.h:1129-1131 and 2122-2152 (`P_NEW`, `P_NO_CLAUSES`, `P_CHECK_SSU`; `p_reload`, `m_reload`, `sf_reload`),
pl-global.h:892-899 (`LD->reload`). Plan and rulings: evidence/LB6/plan.md and handoff.md of the audit channel (sizing: evidence/R2/lb67_sizing.md).

- **What it is.** The first half of upstream's reload (the sizing's groups a-d plus the attribute and metapredicate recording): the record of what a file had before a
  second consult (`p_reload`, `m_reload`, `sf_reload`, `sourceFile.reload`), `startReconsultFile` (marks the file's clauses erased at the reload generation, sets
  `P_RELOADING`, clears `P_DISCONTIGUOUS` and `P_AUTOLOAD`), `reloadContext`, and the matching of each new clause against the old ones in `assertProcedureSource`
  (`find_clause`, `advance_clause`, `keep_clause`, `equal_clause`, `copy_clause_source`; a kept clause is the OLD clause object, an inserted one is created at the reload generation
  and sets `P_MODIFIED`). `setAttrProcedureSource` and `setMetapredicateSource` record into the `p_reload` while reloading, and `check_ssu`, `fix_attributes`, `fix_det`,
  `fix_ssu`, `equal_meta`, `fix_metapredicate`, `clear_meta_declaration` apply the record. `visibleClause` and `STATIC_RELOADING` read the reload generation (clauses erased at
  it stay visible to the reloading thread, clauses created at it are invisible to the others). `GEN_RELOAD` is a constant; `freeClause!` releases a clause's source-file
  references; `popNPredicateAccess!` drops reference-stack entries; `redefineProcedure` and `addProcedureSourceFile` take the `sf.reload` arms.
- **What it is NOT (state at LB6a; the S09 stack PROC-SRCFILE since re-pointed it).** At LB6a the code was dead: `startConsult` (src/pl-srcfile.jl) refused a second consult. It now calls `startReconsultFile`, so a second consult can alter answers. `endReconsult`, `delete_old_predicates`, `reconsultFinalizePredicate`, `registerReloadModule`, `fix_module`, `unloadFile` and `$unload_file/1`
  and the `$fixup_reconsult/1` reload arm are written on the S09 stack; `destroySourceFile!` is ported (LEFTROWS13) and `releaseSourceFile` still does not call it (its DIVERGES). The swipl-compared reload rows (exports, clause lists after a reload,
  `source_file_property`) are test/files/test_reload_swipl.jl's (S09 stack); LB6a's rows are white-box (Julia calls on a hand-built reload context), each marked UNVERIFIED on the kernel.
- **DIVERGES (each in a comment at its site):**
  - *representation, owner TH1:* `gd.reload_generation` (a field of `PL_global_data`) stands in for `LD->reload.generation` and is its ONLY copy (audit D-0416 item 3; the local data has
    no such field). A function that has the database reads it directly (`hasClausesDefinition` and so `isDefinedProcedure`, `num_visible_clauses`,
    `getClauses`, `setDefaultSupervisor`); one that has the local data reads it through `ld.GD` (`visibleClause`/`visibleClauseCNT` with `ld`, `firstClause!`, `nextClause!`, which
    refresh the index context from it at every entry, D-0415 item 1). `startReconsultFile` writes it; `endReconsult` (LB6b) must clear it. `LD->reload.nesting` stays in the local data (`ld.reload_nesting`). `GEN_RELOAD = GEN_MAX-1` is the value of upstream's non-threaded
    branch (pl-srcfile.c:896); the per-thread value is TH1's. Thread-local predicates (`P_THREAD_LOCAL` arms) are TH1's; no lock, no `acquire_def`/`release_def`.
  - *representation, owner LB6b (the step that wires clause reclamation and `endReconsult`; audit D-0416 item 5):* `visibleClause(cl, gen, rgen)` skips the two reload tests when
    `rgen == GEN_INVALID` (0), because the kernel's generations start at 0 where upstream's start at 1. The guard is named at its site (src/pl-inline.jl).
  - *representation:* the index context holds `reload_generation` (the search's copy of `LD->reload.generation`, D-0415 item 1), READ AT EVERY ENTRY into the search (first call and
    every redo, `_index_context!`) and not at every clause, because the context lives in a choice point and is resumed on redo; a reload started between two solutions changes what the second sees.
  - *`equal_clause` comparison (representation; D-0415 item 3):* upstream `memcmp`s the code words, which hold atoms, functors, numbers, strings and procedures. A kernel clause's code
    words index its `literals` and `procedures` tables, so the clauses are equal when the code vectors are equal, the literal tables are equal element by element by identity
    (`atomic_compare(a, b) == 0`: atoms and functors by key, strings by content, floats by their bits, so `1` and `1.0` differ and `0.0` and `-0.0` differ) and the procedure tables hold the
    same procedures; not the standard order. `atomic_compare` takes integers by value without a Julia type distinction (SWI has one integer type), so an `Int64` and a `BigInt` of the same
    value are one integer there (flagged for the audit).
  - *representation:* `TablePP` is an `IdDict` (`sf_reload.procedures`, `modules`); `m_reload.public_` is a `Dict` plus the keys in order added; `sourceFile.reload` is the LAST field
    (upstream puts it after `modules`; one positional constructor call site); `nothing` is upstream's NULL in `args`, `current_clause` and the `find_clause` result (a method of its own for `nothing`).
  - *debug and assertions:* the `DEBUG(MSG_RECONSULT_CLAUSE, ...)` messages and the loop upstream runs over the deleted clauses only to print them are not kept; `assert(proc == sf->current_procedure)` is
    not kept (a debug-build assertion, and the rows call `assertProcedureSource` without a loader). `check_ssu`'s `Sdprintf` text goes to `ld.messages` (`ERROR: Mixed SSU (=> and :-) clauses in <pred>`), not a `permission_error`.
  - *`freeClause!` is the RELEASE part only* (audit Q2): the kernel has no `unallocClause`, so a clause's source-file references are released by this function and its wiring into clause
    reclamation is LB6b's group g (with a row). `untable_from_clause` (owner TAB1) and `clearBreakPointsClause` (owner DBG1) are left out.
  - *`setAttrProcedureSource` and `setMetapredicateSource` take `gd` FIRST* (callers `$set_predicate_attribute` and `meta_declaration` updated); a reloaded non-multifile predicate with no meta
    declaration has `args == nothing`, so `equal_meta` is false and `fix_metapredicate` runs `freeCodesDefinition!` for every reloaded predicate, as upstream (its `args` is NULL).
- **Struct changes (Tier 1; the allocation pins MUST be re-measured on all three term types at the gate):** `PL_local_data` +1 field (`reload_nesting::Int`, appended last,
  positional constructor tail `0`), `PL_global_data` +1 field (`reload_generation::gen_t`, last; constructor argument in src/pl-setup.jl), `sourceFile.reload` (one positional
  constructor call site in `lookupSourceFile_unlocked`), flags `P_NEW`, `P_NO_CLAUSES`, `P_CHECK_SSU` (FLAG64 37-39), `P_ATEND`; `index_context.reload_generation` (last field). A struct change restarts the daemon
  (a cold compile). Signature changes: `visibleClause`, `visibleClauseCNT`, `STATIC_RELOADING` and `update_primary_index!` take the reload generation (a 1-argument `update_primary_index!` stays for callers
  outside a reload), `_index_context!` has a new last argument (`rgen`, read by `firstClause!`/`nextClause!` from `ld.GD.reload_generation`). The manifest (test/static_analysis_manifest.jl) gains the entries of the new functions with `must_not_allocate = false` until the gate measures.
- **Tests / mutants:** test/db/test_reload_blocks_swipl.jl (white-box rows r01-r22, r04b (two files reloading in turn, D-0416 item 3) and the Q1, Q3, Q6, A12, A19, A20, A26/A27 testsets), tools/mutants/LB6A.py (39 mutants; TARGETS follow D-0238:
  the new file plus the files that exercise the mutated visibility and index code). The tests index_testlib.jl and test_procedures.jl use the 3-argument `visibleClause` with `GEN_INVALID`.
- **Left out of this step:** `endReconsult` and the rest of LB6b above (written on the S09 stack); the wiring of `freeClause!` into clause reclamation; `untable_from_clause` (TAB1); breakpoints (DBG1); thread-local
  predicates and the per-thread reload generation (TH1). `tools/warm.sh inventory` regenerates docs/port_inventory.md and the R2 block of this file (function counts move; predicate and refusal counts do not).

## LB7 — the command line and the start-up of pl-init.c, `$cmd_option_val/2`, `$cmd_option_set/2`, `$usage/0` (R2 loader_boot; edit-only, the gate decides)

swipl-devel cbf4e189 `src/pl-init.c` reads the command line before the Prolog part boots, and `boot/init.pl` asks for the result
through `'$cmd_option_val'/2` (pl-prims.c). LB7 ports that Prolog-visible part: the option parser, the options record, the
flags the options feed, the usage text, and the two option predicates. Nothing here ran on the kernel when it was written.

- **Where.** src/pl-init.jl: `optcmp`, `is_longopt`, `skip_wsep`, `is_bool_opt`, `on_error_style`, `find_define` with
  `is_early_define`, `initDefaultOptions!`, `memarea_limit`, `parseCommandLineOptions` with `_parse_long_option!`, `USAGE_TEXT`
  with `usage_text` / `usage` / `$usage/0` (`PL_predicates_from_init`, in `_PRED_TABLES` and `_FOREIGN_VA`), `defaultSystemInitFile`,
  `apply_options_to_flags!`, `PL_initialise_tail!`, `PL_initialise!`. src/pl-prims.jl: `OPTDEFS`, `_optdef_get`,
  `pl_cmd_option_val2_va`, `set_pl_option`, `pl_cmd_option_set2_va`, registered right after `statistics`. src/pl-read.jl:
  `unify_location` builds `stream(S, Line, LinePos, CharNo)` for any stream (`_stream_or_alias_term`).
- **The struct change (commit ec3f899d).** `PL_global_data` gets three fields at its tail: `options` (`pl_options_t`, `GD->options`),
  `cmdline` (`pl_cmdline_t`, `GD->cmdline`) and `defaults_home` (`GD->defaults.home`, set with the home flag in `initPrologFlags!`).
  The constructor call in src/pl-setup.jl gives them their defaults; the template copy (`copy_global_data`, generated) deep-copies
  them. A changed struct restarts the daemon, and the allocation pins of the `PL_global_data` construction move (three pins, re-measured
  at the gate). **Coordination with LB6a** (`reload_generation` on `PL_global_data`): whichever step gates second rebases onto the
  first, so one cold restart serves both; the textual conflicts are the struct tail and the constructor's argument list, resolved by
  keeping both field blocks.
- **DIVERGES (owner DBG1):** `-d topic` takes its word and is ignored; the kernel has no debug topics (`prolog_debug_from_string`).
- **DIVERGES (owner TOP1b, only what the reduced `query_loop` leaves out):** `PL_initialise!` ends with `query_loop(goal, false)`, which
  is upstream's own path (`prologToplevel`, pl-pro.c:663-676, its `loop == false` branch). What the kernel's reduced `query_loop`
  does not do of upstream's is TOP1b's; LB7 adds no loop code.
- **DIVERGES (refused by name, `NotPortedError`):** `--traditional` (`setTraditional`; the kernel is SWI-7 only). `-c` (`$compile`) and
  `--dump-runtime-variables` (`$config`) run the Prolog toplevel goals and then `PL_halt` (pl-init.c:1672-1680; ENC1/LB7 relay 9). `--tty` / `--no-tty` go through the `tty_control` flag as upstream and so raise where its value changes, naming
  `PushTty and PopTty (the terminal)` (src/os/pl-prologflag.jl `_flag_not_ported`); the owner is the step that ports PushTty.
- **DIVERGES (representation):** the stack limit goes to the local data in words (`ld.stacks_limit`), upstream's `LD->stacks.limit` is
  bytes; `memarea_limit` answers `nothing` for `MEMAREA_INVALID_SIZE`, and a negative number or one above 64 bits is invalid (upstream
  casts it to `size_t`); `optcmp` and `is_bool_opt` return their value (`String`, `(rc, bool)`) where upstream fills a pointer;
  `parseCommandLineOptions` returns the words left (`nothing` is upstream's `-1`); `--sigalert=N` is range-checked (0..31) and ignored.
- **DIVERGES (flags):** `verbose` is written only for `-q` (`FF_KEEP`: the early defines are not applied); `threads` is read-only
  `false`; `xpce` and `shared_table_space` are not defined (those flags exist in the threaded configuration only).
- **DIVERGES (usage and names):** the usage text is the pinned build's configuration (`--shared-table-space` present; no `-d topic` line; not
  Windows), and the program name in it is always `swipl` (upstream's `prog = "swipl"` is assigned whether or not `BaseName` succeeded), so
  `usage_text()` equals `swipl --help`; `defaultSystemInitFile` keeps the 255-character limit and answers `swipl` for a name `PrologPath` refuses.
- **DIVERGES (reduced start-up):** `PL_initialise!` runs the command-line part of `PL_initialise` (:1501-1597) on the booted template's copy;
  `setupProlog`, the boot-state loading, `initOs`, `initDefaults`, `setEarlyDefines`, `giveVersionInfo` and the saved-state options belong to the
  template build; `GD->initialised` is not stored; foreign libraries, the resource database and `enableThreads` have nothing to do.
- **Rows.** test/core_lang/test_lb7_swipl.jl: 43 oracle rows (31 run, 12 usage) compared with swipl 10.1.19 one process each, `swipl --help` against
  the pinned usage text, a non-vacuity testset, and hand rows for `optcmp`, `is_bool_opt`, `find_define`, `memarea_limit`, the words left,
  the options set, `initDefaultOptions!`, `OPTDEFS`, `defaultSystemInitFile` and the stack limit in words. The 15 rows of
  test/core_text/test_read_stream_swipl.jl that show `stream(...)` locations moved there. Mutants: tools/mutants/LB7.py (31 and one equivalent).
- **Left out (first-boot rows).** Calling `'$usage'` (it writes to `user_error`; no capture seam), the `argv` flag after `$initialise`, and every
  row that needs the booted `$initialise` (the effect of `-p` and `-D` on `file_search_path`): the gate agent's first-boot rows come first,
  their mutants after. The generated tables (the R2 block above, docs/port_inventory.md, docs/r2_upstream.tsv) are regenerated by
  `warm.sh inventory` at the gate, never by hand. The owner of `$cmd_option_set/2` is the line `pred:$cmd_option_set/2  LB7` of docs/r2_owners.tsv.

## CLOSESTREAM — closeStream and do_close test the process's standard streams (R2, swipl-devel cbf4e189; audit D-0431 option (b))

UPSTREAM: os/pl-file.c `closeStream` :1503-1521 (`s == Sinput`; `s == Soutput || s == Serror`), `do_close` :4668-4690. Both are unchanged up to V10.1.20.

- **What changed.** `closeStream` and `do_close` no longer compare `s` with the stream `user_input`, `user_output` or `user_error` is bound to now (the S1 reading): a file stream
  under `set_stream(S, alias(user_input))` is really closed by `close/1,2`, and `freeStream` puts a standard stream back. The original standard streams are only flushed or have their error state cleared.
- **Known representation difference (not a behaviour difference on any row).** Upstream compares addresses with the process-wide objects `Sinput`, `Soutput`, `Serror`; the kernel keeps no permanent
  standard stream (`restoreStandardStream` makes a fresh one, a host replaces them with `set_standard_stream!`). The kernel therefore tests flags: `isSinput(s)` is
  `(s.flags & (SIO_STATIC | SIO_INPUT)) == (SIO_STATIC | SIO_INPUT)`, `isSoutputOrSerror(s)` likewise with `SIO_OUTPUT` (src/os/pl-file.jl). `SIO_STATIC` is carried only by the streams `initIO`,
  `set_standard_stream!` and `restoreStandardStream` make (`open/3` streams do not have it). A host-replaced `user_input` is also a "Sinput" (a no-op close), as before. A literal identity test would need a
  7th slot in `ld.IO_streams` holding the original and `restoreStandardStream` giving it back: an engine decision, NOT taken (dispatcher, provisional, pending audit).
- **The condition of the flag test (audit D-0436).** Upstream's static streams are exactly the three `S__iob` entries, so the test stands in for the address test only if no other
  kernel stream carries `SIO_STATIC`. The testset "no stream but the standard ones carries SIO_STATIC" builds one stream per constructor of the stream layer (`Sopen_file` r/w/a/u,
  `Sopen_string`, `Sopenmem`, `Sopen_julia_io`) and `open/3` in each mode, and asserts the flag and both predicates are false; the three standard streams do carry it.
  Mutants CS-14..CS-19 make each constructor static and remove the flag test. A new stream constructor must not set `SIO_STATIC`.
- Rows: test/files/test_open_close_swipl.jl cs01-cs10 (swipl 10.1.19's pinned answers) and the white-box testsets; mutants tools/mutants/CLOSESTREAM.py (19).

## TAB1 TB7 — monotonic tables: the MONOTONIC TABLING block of pl-tabling.c (pl-tabling.c:9883-11100, R2, swipl-devel 18168e62)

What TB7 adds (pin `18168e629eab`, oracle swipl 10.1.20; written edit-only on branch wip/tb7r, stacked on wip/tb6: NOTHING was compiled or run, every claim below is
UNVERIFIED until the gate). It is the part of the table machinery that keeps a `:- table _ as monotonic` table up to date when a monotonic dynamic predicate gets a clause:
the dependency chains `idg_mdep`, the `mono_index` of a source node, the answer queues, the propagation, the reevaluation and the sixteen predicates around them.
- **UPSTREAM files:** `src/pl-tabling.c` (src/pl-tabling.jl, the block `# ── MONOTONIC TABLING` before `PL_predicates_from_tabling`; the refusal sites of TB6 in `idg_destroy`,
  `idg_destroy_private`, `idg_free_mdeps`, `idg_add_child`, `idg_edge_gen`, `idg_changed_loop` are replaced by calls into it); `src/pl-global.h` (`LD->tabling`: src/pl-global.jl
  `ld_tabling{T}`). The structs `idg_mdep`, `idg_mono` and `idg_node` are TB6's and are not edited.
- **Registered predicates** (src/pl-tabling.jl, `PL_predicates_from_tabling`, after `$tbl_reeval_wait/2`, upstream's order, pl-tabling.c:12823-12838): `$tbl_monotonic_add_answer/2`,
  `$idg_add_monotonic_dep/3`, `$idg_add_mono_dyn_dep/3`, `$idg_mono_affects/3` (nondeterministic), `$idg_mono_affects_eager/3` (nondeterministic), `$idg_mono_affects_lazy/5`
  (nondeterministic), `$idg_mono_index/2`, `$idg_mono_index_deps/4` (nondeterministic), `$tbl_propagate_start/1`, `$tbl_propagate_end/1`, `$tbl_collect_mono_dep/0`, `$mono_idg_changed/2`,
  `$mono_reeval_prepare/2`, `$mono_reeval_done/3`, `$idg_mono_empty_queue/2`, `$idg_mono_invalidate/1`. The boot-image count of kernel foreign rows (test/db/test_boot_image_swipl.jl) falls 356 -> 340.
- **Struct changes (restart of the warm daemon):** `ld_tabling{T}` gains three fields after `idg_edge_states` (src/pl-global.jl): `mdep_by_ref::Dict{Int, idg_mdep{T, idg_node{T}}}`,
  `mdep_ref_of::IdDict{idg_mdep{T, idg_node{T}}, Int}`, `mdep_ref_serial::Int`; new `mono_scc_state{T}` (src/pl-tabling.jl, the SCC walk of `mono_scc_is_complete`).
  `idg_free_mdeps` takes `ld` as its first argument (its manifest entry changed with it).
- **DIVERGES (representation; each with its place):**
  1. An `idg_mdep *` is an INTEGER reference (`mdep_ref!`, `mdep_of_ref`, `ld.tabling.mdep_by_ref`): the pointer upstream puts into a Prolog integer (`PL_unify_pointer`) is never an address;
     a stale reference makes `$idg_mono_empty_queue/2` fail (upstream's failed `magic` test), `$idg_mono_index_deps/4` and `$idg_mono_affects*/3,5` read the table, not memory.
  2. The chain of one edge (child -> parent) ends in the CHILD node (`next` is an `idg_node` there; upstream tells the two apart by `magic`); a freed dependency has `magic == 0`.
  3. A queue entry (`mdep.queue::Vector{Int}`) is the id of a node of the child's answer trie (> 0) or, for the pseudo table of a dynamic predicate, a clause reference as `-serial` (< 0;
     upstream: a node pointer or an atom word): `clref_serial`, `mono_answer_live`, `get_mono_answer`. Answers go to Prolog as node ids.
  4. The `mono_index` trie of a node is a serial in `gd.tries` and stays there after `mono_index_release` (no atom GC). The variant hash is `variant_hash(...).murmur` of the cells exported
     (src/pl-termhash.jl); the variant table is TB1's `variant_table`.
  5. The transaction branches (`LD->transaction.generation`, `tt_add_table`, `tt_add_answer`, `tt_mono_status`, `tt_new_dep`, `tt_abolish_table`) are omitted: the kernel has no `ld.transaction`
     (owner TX1/TB9; `prepare_reeval`'s `tt_add_table` stays the TB9 refusal). `Buffer`s are `Vector{Int}`, `TablePP`/`TablePW` are `Dict`/`IdDict`, `segstack` is a `Vector`.
  6. `mono_reeval_done_node` counts the deleted leaves through a `Ref` and allocates a closure per call (not an allocation-free function; its manifest row says `false`).
- **Named refusals, each with its owner:** `$idg_add_mono_dyn_dep/3` calls `get_procedure(gd, ld, A1, GP_FIND)`, which src/pl-proc.jl refuses for anything but `GP_DEFINE` (owner V9): the predicate
  throws `NotPortedError` until V9, so a monotonic table over a monotonic DYNAMIC predicate cannot run on the kernel before then. `atrie_answer_event` (the new-answer event of a predicate with `events`,
  EV1 answer hook, pl-tabling.c:11443-11463) is ported: it builds the wrapper (`unify_skeleton`) and the answer (`unify_trie_term`) and calls `table_answer_event`; see "EV1 answer hook" below.
- **Stack-merge sites (other branches; evidence/TB7/handoff3.md):** wip/tb3 `prune_deleted_mdeps(ld, idg)` and `inner_is_monotonic(ld)`, wip/tb1 `tbl_variant_table`'s monotonic branch.
- **To verify at the gate (unverified by construction):** the cross-branch names the block uses (TB1 `tbl_refuse`, `variant_table`, `unify_trie_term`; TB3 `wkl_mode_add_answer`, `WL_DYNAMIC`;
  TB6 `table_is_incomplete`); the FLI forms (`PL_discard_foreign_frame`, `PL_new_term_refs`, `PL_put_variable`, `_err_functor(ld, :monotonic, 1)`); `variant_hash(t, HASH_MURMUR)` and `cell_export{T}()`;
  `gd.clause_refs` indexing and the `CL_ERASED` flag; `trie_lookup(ld, tr, 0, k, add, nothing)`; `map_trie_node(atrie, 1, f)` visiting the root; the `@goto next` out of the `dep != 0`
  block of `idg_edge_gen`; the rows of test/core_lang/test_tabling_monotonic_swipl.jl (all eight kernel answers) and the TB7 mutants (tools/mutants/TB7.py).
- **Upstream defects:** see the private register.

## PIN1 step C — deferred owners of the V10.1.20 hunks the kernel does not take (swipl-devel 18168e62; audit D-0446 item 3, D-0447 items 1-3; edit-only: nothing was compiled or run when this was written, the gate decides)

UPSTREAM: pl-tabling.c, pl-tabling.h, pl-idgset.c/h (new), pl-thread.c, os/pl-stream.c (`Sshare`), pl-prof.c, pl-init.c (`stopProfiler`), pl-fli.c, pl-fli.h and SWI-Prolog.h, cbf4e189 to 18168e62.
The table of every hunk: evidence/PIN1/step_c/decomposition.tsv and part2_notes.md. Nothing below changes behaviour: each item is the owner of a hunk group the kernel does not port at the pin.

- **Tabling (owner TAB1; TRIE1 for the trie half).** The groups the kernel leaves to TAB1 (pl-tabling.c 250 net hunks): T1 the IDG edge sets and the node layout (`TablePP` replaced by `idg_set`, pl-idgset.c/h,
  node 120 to 80 bytes; new `'$idg_thread_summary'/3`, `'$idg_thread_space'/2`, `'$idg_predicate_edges'/3`); T2 trie and table memory (node 48 to 40 bytes, trie 168 to 152, the atom only on demand; the `T_DELAY` flag);
  T3 reclaim and abolish; T4 answers and WFS (pl-vmi.c `S_TABLED`/`S_TRIE_GEN`);
  T5 diagnostics and tripwires (new `'$tbl_sdg'/3`, `'$tbl_incomplete'/3`). The ported bodies (`tbl_trienode`, `tbl_is_trienode`, `clear_table_props`, `tbl_reset_tabling_attributes`,
  `get_predicate_table_props`, `tbl_get_predicate_attribute`, `get_size_or_inf`, `tbl_set_incremental_predicate`, `set_bool_attr`, `tbl_set_predicate_attribute`) are text-identical at the pin; `tbl_is_restraint_flag`
  gained 4 names (done, pl-prologflag.jl). Status since TAB1 TB0-TB9 (TABPLAN-1, 2026-12): the groups are ported for the single-thread build and `S_TABLED` has a body (label `S_TABLED` of `PL_next_solution_guarded`, src/pl-wam.jl), so the sentence "`S_TABLED` stays the named refusal" of the PIN1 note no longer holds; the `cfile:pl-tabling.c` row has left docs/r2_owners.tsv. What is left for a later piece is group TH1 (`O_PLMT` shared tables, locks, the deadlock wait), plan evidence/TABPLAN/plan.md.
- **Threads (owner TH1).** `'$thread_local_predicate_size'/3` (pl-thread.c, O_ENGINES), `Sshare` (os/pl-stream.c, 87fc7589), the thread-contention hunks of pl-atom.c (fde0211d; for one thread only
  non-unique blobs are not looked up and `no_hole_before` is set to the index, ATOM1 for that part). The row: `cfile:pl-thread.c`.
- **Atom batch reservation (owner ATOM1; PIN1 step C commit 5, fde0211d).** `ATOM_RESERVE_BATCH` (pl-incl.h:1431, 64) is ported in pl-incl.jl and PINNED by test/core_lang/test_atom_table.jl (a literal: the oracle cannot answer a C constant);
  no kernel code reads it, so a mutant of its VALUE (63, 0, 128) is killed by the pin row alone, and a mutant of a READER of the value is `DEFERRED KILL, owner ATOM1` (not equivalent: ATOM1 ports `reserveAtomSlots`/`claimAtomSlot`/`releaseReservedAtoms`, a one-thread kernel gains no speed, and the constant then has a reader to mutate).
  The one-thread half of the same commit: `lookupBlob` already skips the table lookup and insert for a non-unique blob (white-box row in the same file); it still checks the rehash trigger for every blob type (upstream only inside the unique branch,
  so non-unique blobs no longer cause a rehash), `reserveAtom` sets `no_hole_before` to index+1 after the hole scan (upstream: index): ATOM1 (no mutants of these here).
- **Profiler (new deferred owner PROF1).** pl-prof.c (638 lines added): `'$prof_exact_ok'/1`, `'$prof_clock_cost'/1`, `'$prof_statistics'/8` (was /7); pl-init.c `stopProfiler` (c9196b38); the `LD->profile` fields of
  pl-global.h. No kernel code and no step before PROF1. Only library/prolog_profile.pl calls these, and the R2 scan does not read it.
- **FLI (new deferred step FLI1).** `PL_get_arg_values()` and `PL_get_list_slice()` (SWI-Prolog.h, pl-fli.h, pl-fli.c; a2e0b6aa 8a5d5265 6d364967) are REFUSED BY NAME: the kernel registers neither
  (SWI-Prolog.jl, "Not ported"). The C API is not reachable from `swipl -g`, so no swipl-compared row exists; FLI1 owes the port and its white-box rows. The `validateAPI` gate of pl-fli.c is not
  decided here (decomposition question 3; PIN1 V5 is a DEFERRED KILL).
- **Why only some of this is a row of docs/r2_owners.tsv.** The R2 status makes a row only for a predicate that a boot or library file the scan reads calls (tools/r2_status.jl `r2_pred_rows`); an owner line whose
  key names no such row is `R2-OWNER-STALE` (port_check). None of the nine new predicates (`'$thread_local_predicate_size'/3`, the five tabling ones, the three profiler ones) is called by a scanned file, so a `pred:`
  line for them would be stale at once: the two `cfile:` rows (TAB1, TH1) hold the names in their notes, PROF1 and FLI1 have no row kind that fits and live here. When a scanned file starts to call one of them, its
  `pred:` line is added. The generated owner table above (R2 status block) is regenerated at the gate: `cfile:pl-tabling.c` and `cfile:pl-thread.c` give an owner to rows that showed NO OWNER.
- **Header re-cites at 18168e62 (PIN1 step C commits 6 and 7; D-0447 Q1; `sync-from:` removed by commit 7).** 19 Julia files had `# UPSTREAM:` lines moved cbf4e189 to 18168e62 with no code change, only for the upstream files whose whole diff cbf4e189..18168e62
  is ported or has an owner row in docs/r2_owners.tsv: pl-data.h, pl-incl.h (ATOM_RESERVE_BATCH is pl-incl.jl:460), pl-arith.c, pl-gmp.h, pl-gvar.c, pl-rec.c, pl-op.c, pl-read.c, pl-proc.c, pl-prims.c, pl-srcfile.c, ATOMS, os/pl-prologflag.c (all ported:
  the changed lines minus d755bdc4 minus the named commits are empty), pl-tabling.c, pl-tabling.h, pl-vmi.c (TAB1 rows `cfile:pl-tabling.c`, the S_TABLED refusal, `vmi:S_TRIE_GEN`, `vmi:T_DELAY`; all four rows have since left docs/r2_owners.tsv, the three instructions have bodies) and pl-thread.c (`cfile:pl-thread.c`, TH1).
  The other 13 Julia files (19 `# UPSTREAM:` lines) were re-cited by PIN1 step C commit 7 (D-0447 Q1, D-0448 item 1) on THIS section as their owner record, one ledger line per file, no code change: pl-atom.c (fde0211d, owner ATOM1: the batch slot reservation,
  and with it the rehash trigger for non-unique blobs, `no_hole_before`, `claimAtomSlot`, `releaseReservedAtoms`, the `collectAtoms` mark test and the `rehashAtoms` skip of a reserved slot), pl-global.h (the tabling fields are the TAB1 row `cfile:pl-tabling.c`, `LD->profile`
  is PROF1, `LD->atoms.reserved` is ATOM1), pl-init.c (`stopProfiler`, PROF1), pl-fli.c, pl-fli.h, SWI-Prolog.h (`PL_get_arg_values`, `PL_get_list_slice`, the `validateAPI` macros: FLI1; the rest of these three files is access-only d755bdc4 or the ported `validate_api` flag and PLVERSION),
  os/pl-file.c and os/pl-stream.c (`Sshare` and `shareStandardStream`, 87fc7589: TH1; the other hunks cd67bb35, dfc1c55d, 4f259069 are ported). Each file's hunks were compared as in commit 6: the changed lines minus d755bdc4 minus the named commits leave only the groups listed here.
  No `# UPSTREAM:` line cites cbf4e189 any more, so the `sync-from:` line of tools/SWIPL_VERSION, tools/fetch_sync_from.sh, its steps in CI.yml, evidence.yml and mutation.yml and its section of tools/test_ci_tools.sh are removed, and with them the
  empty test/sync_expected_mismatch.jl (test/test_gate_split.jl holds that file to exist exactly while `sync-from:` does). tools/port_check.jl still reads an optional `sync-from:` line (a later sync writes it again and restores the fetch step and the list from this commit's parent; test/test_port_check.jl feeds it a fixture pin).

## TAB1 TB6 — the incremental dependency graph: pl-idgset.c, the IDG of pl-tabling.c, reevaluation, `S_INCR_DYNAMIC` (R2, swipl-devel 18168e62)

What TB6 adds (pin `18168e629eab`, oracle swipl 10.1.20; written edit-only by five agents on branch wip/tb6, off wip/stack1 4c1ef9fe: NOTHING was compiled or run when this block
was written, every claim below is UNVERIFIED until the gate; the rows were pinned from swipl 10.1.20, the white-box rows from the C source). Evidence: evidence/TB6/handoff*.md.
- **UPSTREAM files:** `src/pl-idgset.c` and `src/pl-idgset.h` (NEW src/pl-idgset.jl, the whole file, single-thread build); `src/pl-tabling.c` (src/pl-tabling.jl, four blocks:
  IDG CONSTRUCTION :7824-8560, IDG QUERYING :8562-8850, IDG CHANGE PROPAGATION :8994-9203 with `$idg_changed/1`, `$idg_falsecount/2`, `$idg_set_falsecount/2`, `$idg_forced/1`
  (:9826-9963), IDG REEVALUATION :7416-7438 and :11053-11430); `src/pl-tabling.h` (the structs `idg_node`, `idg_mdep`, `idg_mono`: src/pl-incl.jl); `src/pl-vmi.c` `S_INCR_DYNAMIC`
  (:3522-3553), `src/pl-supervisor.c` `dynamicSupervisor` (:330-339), `src/pl-comp.c` `assert_term` (:4915-4920), `src/pl-global.h` (`PL_code_data.incr_dynamic`).
- **Ports (18 predicates registered in `PL_predicates_from_tabling`, upstream order):** `$idg_add_dyncall/1`, `$idg_add_edge/1`, `$idg_set_current/1,2`, `$idg_reset_current/0`,
  `$idg_edge/3` (NDET), `$idg_changed/1`, `$idg_thread_summary/3`, `$idg_thread_space/2`, `$idg_predicate_edges/3`, `$idg_falsecount/2`, `$idg_forced/1`, `$idg_set_falsecount/2`,
  `$idg_false_edge/3` (NDET), `$tbl_reeval_wait/2`, `$tbl_reeval_prepare_top/2`, `$tbl_reeval_prepare/2`, `$tbl_reeval_abandon/1`; the supervisor `S_INCR_DYNAMIC`; the flag of
  `assert_term` that makes a new procedure incremental (`tbl_set_incremental_predicate`). The boot-image kernel-foreign count of test/db/test_boot_image_swipl.jl moves 374 -> 356
  (the TB6 registrations as foreign rows of `system`). docs/r2_owners.tsv lost the 10 `pred:` rows these register and the `vmi:S_INCR_DYNAMIC` row.
- **NAMED REFUSALS (each `tbl_refuse(T, fname, what, owner)`, one owner row `refusal:src/pl-tabling.jl::tbl_refuse::what`):** monotonic tabling is TB7: a monotonic dependency
  (`idg_mdeps`, `find_dep`, `new_mdep`, `mono_index_*`, `free_mdep_chain`), `force_reeval`/`mdep_empty_queues` of a monotonic parent in `idg_changed_loop`, `$idg_mono_affects*` in
  `idg_edge_gen`; the 13 monotonic predicates (`$idg_mono_*`, `$idg_add_mono*`, `$mono_idg_changed/2`, `$mono_reeval_*`, `$tbl_collect_mono_dep/0`) are not registered and their rows in
  docs/r2_owners.tsv now name TB7. The nodes of shared tables are here (S13EO, S13EP):
  `idg_new`, `idg_add_child`, `trie_for_dynamic_predicate` and `idg_reader_registry` take the database's registry `gd.tabling_idg_registry` under the shared-table mutex.
  `assert_term`'s `PL_CREATE_THREAD_LOCAL` is ported since S13BRK1 (`setAttrDefinition`, as upstream).
  `tt_add_table` (`prepare_reeval`) is TB9; `tt_has_modified_dependencies` answers false because no transaction can be open.
- **Refusal sites of TB2/TB4/TB1/TB3 that TB6's code replaces AT THE STACK GATE (branch, function; none is edited on wip/tb6 itself):** wip/tb1 `reset_answer_table`
  (`atrie.IDG === nothing || tbl_refuse(... TB6)` -> `idg_reset` / `idg_destroy`), `complete_or_invalid_status` (the IDG branches: falsecount, reevaluating), `tbl_variant_table`
  (-> `idg_init_variant(ld, atrie, def, variant)` + `idg_add_edge(ld, atrie, nothing)`), `is_answer_trie` (`incremental`, `monotonic(How)`); wip/tb3 `set_idg_current` stub (DELETE:
  TB6's `set_idg_current(ld, ::Union{Nothing,trie{T}})` replaces it) and `call_complete_table` (-> `idg_init_variant` + `idg_add_edge`); wip/tb2 `free_worklist_set`
  (-> `reset_reevaluation`, pl-tabling.c:938-941), `wls_reeval_complete` (-> `reeval_complete` per reevaluating node, pl-tabling.c:6226-6255), `answer_nodes_discardable`,
  `complete_worklist` (-> `tt_has_modified_dependencies`); wip/tb4 `update_delay_list_any` (-> the reevaluating branch, pl-tabling.c:1365-1368), the early-completion test, `add_answer`
  (`TN_IDG_ADDED`), `table_has_no_answers`. The stack gate's conflicts are in `ld_tabling` (TB1 inserts `start_nodes`, TB2 appends `pointers`, `free_pointers`, `wkl_states`).
- **DIVERGES (representation or placement; each with its place):**
  1. **`S_INCR_DYNAMIC` renumbers the VM.** The opcode is `code(161)` in the pin's order (pl-vmi.c:3522, between `I_CUTCHP` and `S_WRAP`): src/pl-vmi.jl:621-623, the
     `_CODE_TABLE` row before `S_WRAP`. `S_WRAP`, `S_CALLWRAPPER`, `S_TABLED`, `I_RESET`, `I_EXITRESET`, `I_CALLCONT`, `I_SHIFT`, `I_SHIFTCP` move from 161..168 to 162..169, and TR4's trie
     opcodes (the T_* family) shift by one with them at the stack. The numbers are internal identity (no file, QLF or oracle row reads them: the only pin is the opcode-order row of
     test/core_lang/test_cont_boot_swipl.jl, the tail length 12 -> 13: the D-0407 item 3 rule, the tail stays in pl-vmi.c's order; disclosed per D-0083). A `.qlf` or boot image
     compiled before TB6 carries the old numbers (the images are rebuilt by the gate).
  2. **The VM branch is a function.** The body of `S_INCR_DYNAMIC` between `SAVE_REGISTERS` and `LOAD_REGISTERS` is `incr_dynamic_call(ld, def, fr, ctrie)` (ORIGINAL, src/pl-tabling.jl;
     as `S_TABLED` calls `tbl_complete_answer_clause`); the branch reads `LD->tabling.idg_current` through `idg_current(ld)` and `symbol_trie` (src/pl-wam.jl:4959-4973).
     `put_supervisor_goal` is TB3's (the frame is an argument); the abstract-goal warning of `incr_dynamic_call` is a TB3 row (DEFERRED KILL in tools/mutants/TB6.py).
  3. **Structs.** NEW `idg_set_block{P}`, `idg_set{P}`, `idg_set_enum{P}`, `idg_registry{P}`, `idg_mdep{T,N}`, `idg_mono{T,N}`, `idg_node{T}`, `idg_propagate_state{T}`, `idg_edge_state{T}`,
     `pair_map{T}` (src/pl-incl.jl:2845-3065); the generic `P`/`N` close the cycle node -> set -> node as `worklist{T,C}` does. `trie{T}.IDG` was `Nothing`, now
     `Union{Nothing, idg_node{T}}`. `ld_tabling{T}` gains `idg_registry` (after `node_pool`; `nothing`: NULL) and, as its LAST field, `idg_edge_states::foreign_state_pool{idg_edge_state{T}}`
     (the records of `$idg_edge/3`'s REDO states, upstream's `allocForeignState` copies); `PL_code_data` gains `incr_dynamic::Vector{code}` after `dynamic` (pl-global.h:82; the constructor
     call in src/pl-global.jl takes 8 arguments). A changed struct restarts the warm daemon at the gate.
  4. **The sets are records, not tagged words.** `idg_set` is `single` / `block` / empty (both `nothing`) instead of pl-idgset.h's tagged pointer; an `idg_set_block` has `capacity`
     slots and `entry_dead[i]` instead of the low-bit mark; the pointer hashed by `hash_slot` is `objectid(p)` (identity, as the address); the registry slot holds the node, `nothing`, or
     (a free slot) the `Int` upstream keeps as a tagged word. `SIZEOF_IDG_SET_BLOCK` 24, `SIZEOF_IDG_NODE` 80, `SIZEOF_IDG_MONO` 24 (64-bit, `O_TRIE_STATS` on) are CHARGED to the table pool
     (`alloc_from_pool`) and discharged (`free_to_pool`); memory is Julia's.
  5. **Single-thread reader hooks.** `initIDGReaders`, `idg_reader_enter`, `idg_reader_exit` do nothing and `idg_free_or_defer` calls the function at once (`#ifndef O_PLMT`, the file header
     of src/pl-idgset.jl); `COMPARE_AND_SWAP_PTR` and the barriers are plain stores; `lock_set`/`REG_LOCK` are empty. The deferred list `lingering` is the owning node's. The threads' readers are TH1's.
  6. **Enumerations and summaries.** `idg_set_enum_init` and `idg_set_next` return their state (upstream fills `*offset` and the caller's struct); `idg_thread_summary` returns a named
     tuple (nodes, edges, bytes); `$idg_predicate_edges/3` lists the `pair_map` in the order the pairs are first met (upstream: hash slot order, an order of addresses), parallel vectors keyed on `objectid`s.
  7. **The current IDG node** `LD->tabling.idg_current` is a PERMANENT global cell made at setup (src/pl-setup.jl, as the wakeup list's head; pl-setup.c:1559); the old current symbol is
     unified as `unify_trie` does. `idg_free_affected` and its siblings take `ctx` as a tuple `(ld, node)`; the `Sdprintf` of a backlink that is not found is `@warn`; the `DEBUG` prints are not kept.
  8. **The variant trie** of `idg_init_variant` and `change_incomplete_error` is TB1's `variant_table(ld, shared)` (upstream finds it from the node); `WL_DYNAMIC` / `WL_GROUND` are TB1's sentinels in `trie.worklist`.
- **UNPINNED OBSERVATION (not a TB6 row):** in swipl 10.1.20, after `$idg_add_dyncall(ti_d2(_))` on an incremental dynamic predicate, `assertz(ti_d2(1))` did NOT raise the falsecount of the
  dependent table T. Nothing pins it and the port does not claim it either way; how assert reaches the dynamic table's IDG node is for a later check (the assert-side propagation, `$idg_changed/1`
  called from the dynamic-predicate update path, is not a TB6 function).
- **To verify at the gate (unverified by construction):** the 4 differential rows `idg01`-`idg04` and the 3 hand-built kernel rows `t_idg05`-`t_idg07` of test/core_lang/test_tabling_idg_swipl.jl
  (the kernel rows need `start_tabling` of TB2/TB3: they gate on the stack); the white-box testsets `idg10`-`idg15` (edge sets, registry, edge halves, falsecount chain, reevaluation, `idg_destroy`;
  values from the C source, NOT run: `_ti_node` calls `idg_new` on a fresh `PL_local_data` whose `node_pool` is `nothing`); `@goto`/`@label` across the loop of `idg_edge_gen`; the
  `ld.tabling.idg_edge_states` `live_states` row (src/pl-fli.jl, not added); `tbl_refuse`, `get_answer_table`, `variant_table`, `table_status`, `put_supervisor_goal`, `destroy_delay_info`,
  `simplify_answer` are other branches' and undefined on wip/tb6 alone.
- **ORIGINAL (no upstream counterpart):** `incr_dynamic_call`, `idg_current`/`set_idg_current` (the global cell), the `idg_pool` helper, `reg_block`/`reg_block_size`, the `_manifest_tb6` rows.

Tests: test/core_lang/test_tabling_idg_swipl.jl (pinned rows from swipl 10.1.20, two identical runs, and the white-box testsets); test/core_lang/test_cont_boot_swipl.jl (the opcode-order row);
test/db/test_boot_image_swipl.jl (the kernel-foreign count); manifest rows `_manifest_tb6(T)` per term type in test/static_analysis_manifest.jl; mutants in tools/mutants/TB6.py.

## TX1 — transactions and undo: pl-transaction.c, pl-undo.c (R2, swipl-devel 18168e62; edit-only; audit D-0479)

What TX1 adds (pin `18168e629eab`, oracle swipl 10.1.20; written edit-only by several agents on branch wip/tx1: NOTHING was compiled or run when this block was
written, every claim below is UNVERIFIED until the gate). TX1 is `transaction/1,2,3`, `snapshot/1`, `current_transaction/1`, `transaction_updates/1` and `undo/1`.
- **UPSTREAM files and the Julia files:** `src/pl-transaction.c` and `pl-transaction.h` (src/pl-transaction.jl, the whole file; the flags and marks `TR_*`, `GEN_*` and the structs
  `tr_stack`, `ld_transaction`, `tr_update`, `tr_enum` in src/pl-incl.jl, where `index_context` can name them), `src/pl-undo.c` (src/pl-undo.jl, the whole file). The engine hooks:
  src/pl-inline.jl (`visibleClause` takes the transaction state; `Undo!` pushes the undo record when the first global cell is reset), src/pl-index.jl (`index_context.transaction`, read at the
  entry of every search), src/pl-proc.jl (`_assertDefinition!` gives a clause its generation from the transaction's space, `retract_clause!` and `retractClauseDefinition!` take the transaction branch of pl-proc.c:1652-1664
  and `transaction_set_last_modified`), src/pl-wam.jl (`updateAlerted` sets `ALERT_UNDO`; `depart_or_retry_continue` and `deep_backtrack` call `run_undo_hooks`), src/pl-ext.jl (the two registration tables).
- **Registered predicates:** `'$transaction'/2`, `'$transaction'/3`, `'$snapshot'/1`, `current_transaction/1`, `transaction_updates/1` (`PL_predicates_from_transaction`), `'$undo'/1` (`PL_predicates_from_undo`).
  The library side (`transaction/1,2,3`, `snapshot/1`, `undo/1`, `'$run_undo'/1`) is boot/syspred.pl as loaded at the pin. The four seed rows of docs/r2_owners.tsv for the predicates of the `TX1` owner are removed
  (a `pred:` key for a ported predicate is `R2-OWNER-STALE`); the generated R2 block (`| TX1 | 4 | 4 | 0 |`) is regenerated at the gate by `tools/port_check.jl --write-inventory`, never by hand.
- **STRUCT CHANGES (the warm daemon restarts at the gate):** `PL_local_data` gains `transaction`, `transaction_enums`, `undo_list`, `undo_scheduled`, `undo_running` (src/pl-global.jl:687-691);
  `index_context` gains `transaction` (src/pl-index.jl:83); `PL_global_data` gains `undo_refs` (src/pl-global.jl:179). `LK.Undo!` is no longer allocation-free in the manifest (it pushes to a Vector).
- **DIVERGES (representation only; each with its place, the full list is `grep -n "^# DIVERGES" src/pl-transaction.jl src/pl-undo.jl`):**
  1. The tables of a transaction (`tr_stack.clauses`, `.predicates`) are Julia `Dict`s made on demand, not upstream's `Table` of `tr_gen_t`; there are no reference counts, so `acquire_clause`,
     `release_clause` and `tr_erased_no` are unwritten and `transaction_visible_clause` always looks the clause up in the table (the same answer): src/pl-transaction.jl header.
  2. The table trail (`table_trail`, `transaction_commit_tables`, `transaction_rollback_tables`, `merge_tabling_trail`) is left to TAB1 TB9: the tables' share of a transaction. `is_trie_clause` answers false for every clause until then.
  3. The undo hooks: `Undo!` (src/pl-inline.jl:1144-1160) tests `_trail_pos(a) == ld.undo_list` and calls `push_undo` BEFORE the cell is restored (pl-wam.c:1612-1613); the undo cell is global position 1 (`init_undo_list`,
     allocated first by `emptyStacks!`, src/pl-setup.jl:156); the schedule `ld.undo_scheduled` is a Vector of atom words that is emptied, not freed; `updateAlerted` (src/pl-wam.jl:206-214) sets `ALERT_UNDO` while it is not empty;
     `run_undo_hooks` runs at the two run-loop sites of pl-vmi.c (:1989 the next predicate call, :6850 after a backtrack: src/pl-wam.jl:3613 and :5471) and looks `'$syspreds':'$run_undo'/1` up on each call.
  4. The undo blob has its `write`, `save` and `load` hooks installed; `release` is not (no atom GC). A saved state cannot hold one; its payload is the number of the goal's record
     in `gd.undo_refs`, not a pointer.
  5. `current_transaction/1`'s redo state is a record of the pool `ld.transaction_enums` (`tr_enum`), freed at the last answer, at a failure and at a cut (upstream frees nothing: its context is the stack pointer).
  6. The debug predicate `pred_generations/1` (`O_DEBUG`) has no registration: the oracle is a release build, and asking it for `pred_generations/1` is an `existence_error` for the procedure.
  7. The mutex argument of `'$transaction'/3` is not examined (no mutex table; one thread); `PL_representation_error` of the generation space is raised in `ld`.
  8. The first-clause searches of src/pl-proc.jl, src/pl-supervisor.jl and src/pl-wrap.jl have no local data: inside a transaction they see the global generations only (the form of `visibleClause` without `tr`).
- **A RAISING undo goal is a named refusal, owner P3.** `'$run_undo'/1` calls `'$urgent_exception'/3` when the goal raises; that predicate is the P3 row of docs/r2_owners.tsv (its note names this use). The rows of
  `undo(1)`, `undo(_)` and `undo(throw(boom))` are left out of the evidence file; the success path (order and timing of the goals) is run by the rows.
- **Behaviour pinned by the oracle (swipl 10.1.20, two identical runs):** on an OUTERMOST transaction `bulk(true)` raises the update events during the goal and again at the commit (txe03 to txe05); `bulk(false)` and `[]` only in the goal.
  Where the pin shows a defect of swipl itself, the kernel follows the pin and the defect is recorded: see the private register.
- **Tests:** `test/core_lang/test_transaction_swipl.jl` (101 swipl-differential rows, ids `txc`, `txn`, `txu`, `txr`, `txd`, `txe`, a non-vacuity testset and a live check), the manifest entries `_manifest_tx1` and `_MANIFEST_TX1_FREE` in
  test/static_analysis_manifest.jl, the mutants `tools/mutants/TX1.py`.
- **To verify at the gate (unverified by construction):** the default constructors of `tr_update{T}`, `tr_stack{T}` and `tr_enum{T}` against the manifest; the allocation flags of the free functions (`LGEN`, `update_gen`, `cmp_updates`,
  `UNDO_SCHEDULED`); that boot's `transaction/1` finds `'$syspreds'` loaded in the test kernel; `nb_setval`, `limit/2` and `prolog_listen/2` as the rows use them; the Pkg.test-way run of the new test file.

## TAB1 INT3 — ENGINE FINDING: an exception out of the cleanup goal of `answer_completion/2` (KNOWN DIFFERENCE, OPEN; owner row pending: engine-core slot after AR1; audit D-0659 item 3)

- **The finding.** `'$tabling':answer_completion/2` (vendor/swipl-devel/boot/tabling.pl:2252-2260) is called from C (`call_answer_completion`, src/pl-tabling.jl) and ends in
  `call_cleanup(answer_completion_guarded(...), abolish_table_subgoals(eval_subgoal_in_residual(_,_)))`. When that cleanup goal raises, the engine breaks (`AssertionError: newChoice:
  BFR is not older`, src/pl-wam.jl, from C_OR; `tabling(unexpected_result(...))`); swipl 10.1.20 passes the exception to the caller. Found by the TB4FIX-B reduction
  (evidence/TAB1/b4fix_handoff.md), where the raising goal was an existence_error for the then undefined `'$tbl_destroy_table'/1`; with that builtin present the path no longer runs by itself.
- **The reproducer needs no undefined builtin:** test/core_lang/test_tabling_engine_finding_cleanup_throw_swipl.jl wraps `'$tabling':abolish_table_subgoals/1` with a goal that throws and runs the
  6-predicate positive loop of the reduction. swipl: `raised(ef_cleanup_thrown)` for `re` and for `rf` (two identical runs, evidence/TAB1/int3_verify.md). The control group (no wrap) answers `no`, `yes`.
- **Convention.** The row asserts SWIPL's answer and FAILS today (`@test`, no skip): the kernel's current behaviour is a Julia exception, not an answer line, so there is no current answer to pin. The row
  is a copy on wip/tab-int only: its commit is dropped before a gate push, and it becomes a gated row when the engine-core slot's owner row exists.
- **Not on origin/main:** main vendors the same Prolog text but has no C side that calls it (`call_answer_completion`, `$tbl_wkl_work` are tabling-branch code), so the finding cannot arise there.

## TAI1 — DIVERGES (stamp_date_time/3, date_time_stamp/2, format_time/3,4: pl-tai.c, R2, swipl-devel 18168e62; found by the TAI1-FUZZ differential, 50300 case-runs)

Three KNOWN DIFFERENCES in these predicates; what follows states the kernel's side of each. Each is a row pair in
test/core_text/test_tai_format_swipl.jl (third and fourth testset): the kernel's exact answer pinned (`test_tai_known_*_kernel.out`) and swipl's (`*_swipl.out`),
a comment in the `.pl` program naming both. CHECKLIST: close a DIVERGES = make the kernel match and delete its pins.

- **TAI1-INT32-WRAP.** The kernel does the integer arithmetic on the date fields (hour, minute, year) in `Int` (64 bits).
  `date_time_stamp(date(2000,1,1,1073741824,0,0,0,-,-), O)`: 3866417251200.0; `day_of_the_week(date(-2147483648,-1,12), O)`: 2. Rows test_tai_known_diff.pl t0-t2.
- **TAI1-NAN-CAST.** `stamp_date_time(1.5NaN, O, 'UTC')`: the kernel answers year 292277026596; the seconds field
  is not pinned (only the year and the zone name are). Row t3 of test_tai_known_diff.pl.
- **TAI1-TZNAME-CACHE.** The kernel's `tz_name_as_atom` keeps no cache (module-level process state, which tools/lint_globals.jl refuses) and names the zone
  of the stamp being converted. TZ=Europe/Amsterdam: `stamp_date_time(-5000000000,D1,local)` gives LMT and `stamp_date_time(2147483647,D2,local)` gives CET,
  in either order of the two calls. Rows test_tai_known_tzcache1.pl and test_tai_known_tzcache2.pl.

Not a TAI1 difference: `parse_time/2,3` (library(date)) needs `code_type/2`, which belongs to the ENGINE unit (CT1b/CT1c); without it the call is an existence_error. With a
shim for `code_type/2` the fuzz found 0 `parse_time` differences in about 830 cases per seed.

Known-difference checklist item (AR1, assumed until Shivaji rules; dispatcher decision of 2026-11-13): **the rounding mode a throw inside a
NESTED `roundtoward` leaves behind.** The pin's `AR_CLEANUP` (pl-gmp.h, 18168e62) puts back the mode BEFORE the last `roundtoward` that ran, so
after `catch(_ is roundtoward(roundtoward(1/0, to_zero), to_positive), _, true)` (the `is` in a compiled clause, `optimise` on) the process stays at
to_positive while the `float_rounding` flag reads to_nearest, and a later `Y is 1/3.0` is 0.33333333333333337. The kernel sets the flag's mode per
evaluation (`A_ENTER`) and restores the entry mode at every end, so it answers 0.3333333333333333; reproducing the leak needs a mode held between
evaluations, which the model of src/pl-arith.jl's header excludes. Pinned both ways by rows k0/k1 of test/core_lang/test_arith_roundopt_swipl.jl
(swipl's lines re-run live); the DIVERGES comment is at `ar_throw` in src/pl-wam.jl. A single roundtoward, or an error before the inner one ran,
leaks nothing on the pin, and those rows (t15..t19) agree.

## READ-OPTIONS-1/2 — the `unicode_atoms` option of `read_term/3` and `read_clause/3` (ENC1, RD2)

Ported edit-only on wip/read-opts: pl-prologflag.c `atom_to_unicode_atoms_ex` and `ensure_unicode_normalize_hook` (src/os/pl-prologflag.jl), pl-read.c `atom_text_has_non_ascii`,
`atom_text_not_in_nfc` and the policy at `get_token`'s `functor:` label (src/pl-read.jl), and the option's arm in `read_term_from_stream` and `read_clause` in the C order.

- **The modes:** `accept` keeps the text; `error` raises `syntax_error(non_nfc_atom)` for an unquoted atom with a combining mark (a code point at or above U+0300 with `wcwidth < 1`);
  `reject` raises `syntax_error(non_ascii_atom)` for one with any byte at or above 0x80. A quoted atom is never checked. Another atom raises `domain_error(unicode_atoms, A)`.
- **DIVERGES (S13O, D-1592 item 2):** the normalisation hook is the field `GD->atoms.normalize_hook` (`atoms_t.normalize_hook`, `nothing` = NULL, pl-global.h:248), as in the pin. Its only value is the kernel's
  `_normalize_hook` (Julia's `Unicode.normalize(s, :NFC)`), installed by the first successful `nfc` request in `ensure_unicode_normalize_hook` (pl-prologflag.c:862-889) through `PL_atom_normalize_hook`
  (pl-atom.c:1550), which also sets the `atom_normalize_hook` flag. Where the pin loads library(unicode) (and raises `existence_error(source_sink, library(unicode))` when it is missing) the kernel installs its own
  normaliser and answers true. Until then `atom_text_not_in_nfc` takes the pin's conservative branch (pl-read.c:964-968: a combining mark means "not NFC"), so row d387 of test_lane_d_swipl.jl is swipl-compared;
  after the install the exact test (pl-read.c:947-960) runs (rows n11, n12). Out of scope here, each to its owner: `set_prolog_flag(unicode_atoms, Mode)`, `open/4`'s option, the normaliser itself.

Tests: rows rt304 and rt324-rt338 of test/core_text/test_read_stream_swipl.jl (values queried from swipl 10.1.20; non-ASCII text through `rt_u8/2`, as code lists); tools/mutants/READOPTS.py
(25 mutants, 2 declared equivalent; TARGETS every reader test file). The generated ENC1 and RD2 owner blocks and the R2 owned-row floor are to be re-measured by a Julia step.

## COPYTERM4 — DIVERGES ledger (copy_term/4, copy_term_nat/4, size_abstract_term/3: pl-copyterm.c, R2, swipl-devel 18168e62; audit D-1186)

- **COPYTERM4-SIZE-CLAMP (representation only; accepted by D-1186 item 1).** The kernel's `cp_options.abstract` is an `Int`, swipl's is a `size_t`.
  `pl_size_abstract_term3_va` reads the size as `UInt64` (`PL_get_size_ex`, so a negative size and a size above 2^64-1 raise swipl's errors) and clamps it to
  `typemax(Int)`, which the copy engine already takes as "no limit" (`(size_t)-1` upstream). Every size from 2^63 to 2^64-1 therefore behaves as no limit; no term has
  2^63 compounds, so no answer differs. PATH TO CLOSE: a UInt-wide limit in the copy engine, not planned. Site: the DIVERGES comment above `pl_size_abstract_term3_va` in
  src/pl-copyterm.jl (commit 82670eb2). Rows of test/core_lang/test_copy_term4_swipl.jl, all plain equal-to-swipl rows (no known-difference row): c44 (2^63), c45 (2^64-1),
  c47 (typemax(Int)), b44 (-1: `domain_error(not_less_than_zero, -1)`), c46 (2^64: `representation_error(size_t)`); pins from swipl 10.1.20.
