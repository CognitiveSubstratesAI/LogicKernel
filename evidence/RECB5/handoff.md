# RECB5 handoff: the RECB stack on origin/main 202366c8 (edit-only step, nothing run)

Branch `wip/recb5` (worktree ~/code/lk-lane-recb5), new tip = the commit that carries this file (see the git log; the code
tip before this file was a03040eaa). `wip/recb` (c3e6f70fd) was NOT touched. No Julia ran, no daemon, nothing pushed.

## What was on main already
`git cherry origin/main wip/recb`: 24 '+' lines, 0 '-' : none of RECB's 24 commits is on main under another SHA.
merge-base(origin/main, wip/recb) = 6852d28f65f2f4cd2a2890f22004389d76a6f6ae. Main is 45 commits ahead of that base; four files
overlap with RECB: src/pl-incl.jl, src/pl-rec.jl, src/SWI-Prolog.jl, test/static_analysis_manifest.jl.
Main landed (commits 9b5f2dbe8, 1a97d5150: REC1) free_recordlist_symbol, unallocRecordList, unallocRecordRef, skipSizeInt, skipLong,
scanAtomsRecord: RECB wrote the first five again.

## Old to new SHAs (wip/recb to wip/recb5, same order)
5214f80a2>03e60e150 630655afc>da6e290aa 49d901c38>a987b8555 512feb89b>1f5643228 586e977c4>74cdef691 0baef7712>b2d44a6b5
934a5583c>289c31c34 598c100ed>b1d18bd6e 062cb6423>1f0dad19d aa18fc3a3>2aec1109b 731101dea>bab68b7af 0fd2065b7>30959f401
bf59cd222>7dccac8ba d780054d8>d1f40440c 5a70c536d>5b6e1ea69 d2c2064e6>9e2b3ccec 51c3ea2f1>2ebac74d3 840a85cc9>dacd833b2
e63e718f7>a4eaf32ba 5f5dc6565>e8657c539 68e08ac1c>2adffb4df bbfd8f88a>27af59024 a868770bd>390bbd5c4 c3e6f70fd>d393de620
then the fit commit (MODIFIED: RECB5 fit ...) a03040eaa. The messages of four old commits were reworded (each held a word of the term scan lists:
the old "not"-"ported" wording, and three words that contain a listed substring); trees are identical to the pre-reword tree 581d45a6.

## Conflicts (rebase --onto), by file
- src/pl-rec.jl, 630655afc (initRecords/cleanupRecords): comment lines; main's comment kept, the old "no code" wording of the new
  rows reworded (unallocRecordList and free_recordlist_symbol are on main).
- test/static_analysis_manifest.jl, 0baef7712: RECB's REC2 rows vs main's two REC1 rows (skipSizeInt, skipLong): main's rows kept, RECB's copies dropped.
  Silent duplicate (no marker): 512feb89b added src/pl-rec.jl skipSizeInt and skipLong with main's signature; removed in 0baef7712's resolution (main's stay).
- 062cb6423 (src/pl-incl.jl, src/pl-rec.jl x3, manifest): R_NOLOCK docstring = main's (RECB's dropped); file header text = RECB's, reworded
  to "NO CODE YET" for term_complexity, atom marking and the record's atoms; initRecords/cleanupRecords comments = RECB's (cleanupRecords now loops over
  main's `free_recordlist_symbol`); RECB's free_recordlist_symbol, unallocRecordList, unallocRecordRef definitions and their 3 manifest rows removed
  (main's definitions at pl-rec.jl and manifest rows REC1 stay; main's DIVERGES lines said "no caller": now "cleanupRecords calls it").
  RECB's freeRecordRef (calls freeRecord) stays as the one definition.
- 5a70c536d (src/pl-rec.jl header): RECB's header taken.
- No conflict markers anywhere in src/ test/ tools/.

## Fit commit a03040eaa (what it edited)
- the header of pl-rec.jl names skipSizeInt/skipLong as REC1's; four mutant rows re-fitted because their `old` moved:
  RECB-UL2 (`n = r.next ... # n = r->next` of main's unallocRecordList), RECB-FS1 (`unallocRecordList(l)`), REC2-CR1 (`empty!(...)# destroyHTableWP(t)`),
  REC2-SA1 (`len = fetchSizeInt(code, b)\n    b.data += len`); and two rows OF MAIN's lists that the stack breaks: tools/mutants/D2d.py D2-12 (freeRecordRef now has
  `r.record = nothing  # r->record = NULL`) and tools/mutants/RECSIZEINT.py RECSIZEINT-1 (the one-byte test moved to addUintBuffer, `~UInt(0x7f)`).
- term-scan words reworded in the evidence files, pl-rec.jl:732 comment, test_rec_helpers.jl header, REC2.py and RECB.py comments.

## Checks done (edit-only: git grep, python3 -I)
- conflict markers: 0. Added `# PORT:` markers: 71; each occurs once in src/; none stacked.
  Two markers are not directly followed by a definition of their own name (both RECB's design, read at gating): `# PORT: pl-rec.c cerror` before
  `const ENONE` (cerror is upstream's enum type) and `# PORT: pl-gmp.c mpz_export` before `_mpz_magnitude_bytes` (the libgmp call, DIVERGES says so).
  `addSizeInt` shows as added in the diff only because it moved below addUintBuffer; one marker.
- no function defined twice among the added names (constructors of compile_info/copy_info excepted).
- tools/mutants/RECB.py: 132 rows (<= 256, one battery), ids unique, new != old, each `old` exactly once in its file on this tree,
  `python3 -I tools/mutate_ci.py plan tools/mutants/RECB.py` exit 0, targets: test_recb, test_rec_helpers, test_record_swipl, test_findall_swipl.
  tools/mutants/REC2.py: 37 rows, same checks, plan exit 0 (REC2 plan targets include test_slot_indirects.jl).
- every `old` of every list that targets src/pl-rec.jl and held once on main still holds once (the two exceptions above were re-fitted).
- term scan over the added lines of the diff to main and over the 25 messages, with the full lists of the brief and of D-0164 (the words, also as
  substrings, of five word families and of three further D-0164 terms, and the "no code yet" phrases): no match.
  Author and committer of all 25 commits: the repo identity.

## Regeneration owed (NOT hand-merged; branch carries main's)
- docs/port_inventory.md and the code graph (71 new PORT markers in src/pl-rec.jl, src/pl-gmp.jl, src/SWI-Prolog.jl (PL_REC_VERSION), src/pl-incl.jl).
- test/pkgtest_costs.tsv and test/unit_costs.tsv: no rows yet for test/db/test_recb.jl and test/db/test_rec_helpers.jl (new files).
- boot pin `_BI_KERNEL_MISSING_FOREIGN` (test/db/test_boot_image_swipl.jl:283, main's value 132): measure at gating. The branch registers
  fast_term_serialized/2, fast_write/2 and fast_read/2 (pl-rec.jl), so the pin may move (the old note guessed 3 fewer): read the PIN line of a warm run on all three term types.

## Struct additions (a struct with new fields restarts the warm daemon by itself, CLAUDE.md RULE 2 item 2)
- `compile_info{T}` (src/pl-rec.jl): fields `error::Int`, `econtext::Vector{word}`, `external::Bool` added; the six-argument constructor stays.
- `copy_info`: fields `version_map` and `dicts` added; the 4- and 5-argument constructors stay (main's scanAtomsRecord uses the 4-argument one).
- src/pl-incl.jl: comment-only edit of `recordRef` (flags may hold R_NOLOCK); no field added. No `gd`/`ld` field added.

## Exact gate list owed (nothing of it run here)
1. `tools/warm.sh fmt` (long lines in test_recb.jl/test_rec_helpers.jl will be rewrapped; RE-FIT any mutant `old` the formatter moves: rerun the exactly-once check).
2. `tools/warm.sh check` incl. the Pkg.test-way run (D-0222/D-0245).
3. Each new test file on all three term types (`warm.sh file`): test/db/test_recb.jl, test/db/test_rec_helpers.jl; plus the existing files the code reaches:
   test/db/test_record_swipl.jl, test/core_lang/test_findall_swipl.jl, test/db/test_boot_image_swipl.jl (the pin).
4. test/test_type_discipline.jl.
5. `tools/pkgtest_way.sh <file>` one at a time (~3 GB): test/db/test_recb.jl, then test/db/test_rec_helpers.jl.
6. Push `mutants/RECB` at the WIP SHA (list and TARGETS exist), branch-gate, the term scan again (D-0164).
7. Then push `gate/recb5` (or the dispatcher's name) and `mutants/RECB` at the SAME SHA; commit evidence with `bash workflows/lk_gate_evidence.sh <checkout>`.
RECB4's own risk list (evidence/RECB4/handoff.md, "UNCHECKED") still stands: nothing of RECB4 ever ran in Julia. Likely first failures: `_rbx_fast_read` type of
`foreign_t`, the hot path `copy_record` gained `fetchOpCode` and ~9 elseif tests (bench/alloc check owed: dispatcher's go).
Daemon: none used by this agent. Functions written (b): 0.
