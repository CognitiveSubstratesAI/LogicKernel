# RECB8 handoff: CI failures of S01 RECB5 (gate/recb5 at 4142a3786), PROVISIONAL, written at the forced hand-back (150k cap)

Lane clone ~/code/lk-lane-recb5, branch gate/recb5, tip still 4142a3786: NOTHING COMMITTED, nothing pushed. Functions written (b): 0.
All fixes below are STAGED (index == working tree) in the lane clone, ready for the commit.

## Why nothing is committed
`git commit` is blocked by the commit hook: "BLOCKED: the tree was ALTERED since the suite passed — that evidence is for other content.
Re-run the full suite for lk-lane-recb5, then commit." The only marker writer on a gate/ branch is `bash workflows/lk_gate_evidence.sh
<checkout>` (warm.sh check + altered test files on every term type + both scans), which the brief forbade me (no `warm.sh check`, no daemon of mine).
So the three fixes are one staged tree. Separate commits need three evidence runs (the marker is per tree); the per-fix patches
are in evidence/RECB8/recb8_A.patch, _B.patch, _D.patch (`git apply --cached --unidiff-zero`, order A, B, D; they are
`git diff -U0` hunks split by fix). Recommendation: one commit "FIXED: RECB5 CI reds (lint globals, findall allocation pin, four survivors)" unless a bisect point is wanted.
Also: `tools/warm.sh file` needs a running daemon (this lane has none; I do not start one), so the per-file runs below used
`tools/pkgtest_way.sh` (fresh julia, no swipl, 3 GB cap ends the PRECOMPILE by the out-of-memory guard: use `LOGICKERNEL_INERT_MEM_MAX=5G`, and wrap a background call in
`systemd-run --user --scope -p MemoryMax=6G -p MemorySwapMax=0 -p TasksMax=512`).

## A. test_lint_globals.jl:71 (v2_map, v_maps, two #N#val globals): FIXED (staged)
Cause: `const v2_map = Int[...]` and `const v_maps = Union{Nothing,Vector{Int}}[...]` (src/pl-rec.jl ~1840) are mutable module state; their docstrings left the two
`#N#val` copies. Fix: `v2_map` an `NTuple{18,Int}` (`Int(PL_TYPE_EXT_COMPOUND_V2)`, the constant is a UInt8), `v_maps` an `NTuple{8,Union{Nothing,NTuple{18,Int}}}` by `convert`;
`copy_info.version_map` and the 5-argument constructor take `Union{Nothing,NTuple{18,Int}}` (callers: fetchOpCode indexes `vm[tag+1]`, PL_recorded_external assigns `v_maps[v+1]`: as before);
test_recb.jl's `v2` row is a tuple; mutant RECB-CP1's `Int[]` is `ntuple(_ -> 0, 18)`.
Evidence: `LOGICKERNEL_INERT_MEM_MAX=5G tools/pkgtest_way.sh test/test_lint_globals.jl` rc 0 on this tree (peaks.tsv 16:33Z, 3432 MiB, oom_kill 0).

## B. test_zero_exports.jl:430 findall/bagof pin (+2000 each): CAUSE FOUND, FIXED (staged), NOT YET MEASURED
Cause (commit 1f0dad19d/ the compile_info of the RECB stack, src/pl-rec.jl `compile_info`): the six-argument constructor built `econtext = zeros(word, 2)`, a Vector,
for EVERY `compileTermToHeap` (one per findall solution, 1000 per call): one array = 2 allocations (Array + Memory) x 1000 = +2000, exactly the delta for both programs.
Unforced (upstream's `atom_t econtext[2]` is inline). Fix: `econtext::NTuple{2,word}` (a mutable, non-const field), the constructor `(word(0), word(0))`, addAtom
writes `info.econtext = (a, info.econtext[2])`; reads `econtext[1]` as before; test_rec_helpers.jl lines 205/207 and the mutant rows (AA5, AA6, AA7, EA3, CI1) follow.
The pin stays 8887 / 11031 (not touched). OWED: the pin's run on the reference type (in the main run below, test_zero_exports.jl).

## C. Tooling fast
The pre-check in tools/test_warm.sh is `test/static_analysis_fast.jl` = Aqua + JET report_package, NOT the lint; so A does not obviously fix it. The two earlier FAILs
("fast pre-check: exit 0, want 1", "the JET report names the planted function: exit 0, want 1") look like the JET planted-defect cases not seeing the defect, and the
restored-tree exit 1 may be a real Aqua/JET finding of the new pl-rec.jl code (the JET pin differs: the CI log shows JET.jl rev 6f20b0f). I could not run JET (rule): expect NOT fixed by A;
the first thing to read is `bash workflows/ci_job_log.sh 151714014299 'pre-check|Aqua|JET'` around the restored-tree case, or one `tools/warm.sh static` run on a free daemon.

## D. Four survivors (all staged)
- RECB-G2 (add_mpz_size_buffer high byte): the old rows only had counts 9/-9 where the bytes at >>24 and >>16 agree. New rows in test_recb.jl "pl-gmp.c ... add": swipl 10.1.20 measured 2026-12-14,
  `fast_term_serialized` of 2^524288 gives the count [0,1,0,1] (65537 magnitude bytes), of -2^524288 [255,254,255,255]; direct `add_mpz_size_buffer` rows (hand: 2^24 -> [1,0,0,0], -2^24 -> [255,0,0,0], 2^31-1, 65536, 258).
  Hand check of the mutant by arithmetic: first byte becomes (h>>16)&0xff: 1 vs 0, 254 vs 255. NOT YET RUN on a copy.
- RECB-RD5 (float vs external float reader): EQUIVALENT, src/pl-rec.jl:773 `double_byte_order = (0..7)`: `fetchExtFloat` puts byte i at bit 8*(i-1), the same as `fetchWord` in `fetchFloat`. Recorded as `equivalent=` in tools/mutants/RECB.py and in its header note.
- RECB-SR2 (`(len-3)÷4` for `(len-4)÷4`): equal for every cell `_string_cell_bytes` makes (len = 4 + 4n); differs only when len mod 4 = 3. Row added: `_string_from_cell_bytes(UInt8[87,0,0,0,65,0,0,0,66,0,0]) == "A"` (hand: the C's integer division `(size - sizeof(wchar_t))/sizeof(wchar_t)`; the mutant reads past the end: error). NOT YET RUN on a copy.
- RECB-RF5 (`size <= 8` -> `< 8`): no fast_read row had an 8-byte integer body. Rows added to the `recs` list of the fast_write/fast_read testset: swipl's 2^62 `[118,8,64,0,0,0,0,0,0,0]` and -2^62 `[118,8,192,0,...]` (measured with `fast_term_serialized`, 2026-12-14). NOT YET RUN. CHECK: the testset also asserts `PL_record_external(ld, refs[i]) == rec`: if this kernel writes such an integer in another form the row fails: then drop that assertion for those two rows, or move them to a read-only row.
tools/mutants/RECB.py: every `old` still occurs exactly once (script run on the final file: 132 rows, 0 bad).

## What was running at the cap
1. `evidence/RECB8/run_main.sh` (a capped scope; background id b4rtcjotg): test_recb.jl, test_rec_helpers.jl, test_zero_exports.jl, each on reference, alt, alt_interned, one at a time through pkgtest_way
   (`LOGICKERNEL_TERM=<type>`). Results: `/tmp/claude-1000/s/999818198650/scratchpad/recb8/main_results.tsv` (file, type, rc; last line DONE), logs `run_*.log`, `out_*_<type>.txt`, `err_*`. READ THEM:
   rc 0 + the pass line = pass; grep Warning/SKIP. If the scratchpad is gone, rerun the script.
2. Scratch worktree `~/code/lk-scratch-recb8` (detached at 4142a3786, the four altered files copied in, Manifest.toml copied, RECB-G2 APPLIED there by `mut.py`): the run is NOT started. Next: run `tools/pkgtest_way.sh test/db/test_recb.jl` there
   (5G cap, capped scope), expect a Test Failed at the new G2 rows; then restore src/pl-gmp.jl (`git checkout src/pl-gmp.jl`), apply RECB-SR2 (`python3 evidence/RECB8/mut.py RECB-SR2`, edit its `root` if the path differs), run, restore, RECB-RF5, run. One mutant at a time. Remove the worktree afterwards (`git worktree remove`).

## Results table (so far)
| step | result |
|---|---|
| test_lint_globals.jl via pkgtest_way, this tree | rc 0 |
| test_recb.jl / test_rec_helpers.jl / test_zero_exports.jl x 3 types | running (see 1) |
| mutants G2, SR2, RF5 killed by hand | not yet run |
| RD5 | EQUIVALENT (recorded) |

## Owed
1. Read main_results.tsv; fix whatever fails (most likely: the RF5 round-trip assertion, see D).
2. The three mutant runs above.
3. The commit(s): the marker needs `bash workflows/lk_gate_evidence.sh ~/code/lk-lane-recb5` (dispatcher's decision, check + per-file runs + scans); then the push, CI.
4. `tools/warm.sh check` includes the manifest: the `copy_info`/`compile_info` field types altered (a struct edit restarts a warm daemon by itself); no new functions, so no manifest rows.
5. Daemon: this lane has none running; none was started by me.
