# LEFTROWS9 state (worktree ~/code/lk-lane-leftrows9, branch wip/lane-leftrows9, base 867ba9178). Edit-only: NOTHING RUN, nothing pushed. Pin 18168e62.

## Commits
1. 9512f54ce ADDED pl-copyterm.c TrailCyclic, initCyclicCopy, pushForMark, popForMark (src/pl-copyterm.jl: @inline named functions called by
   copy_term_cells, mark_for_copy_cells, do_copy_term_cells; each DIVERGES MEMORY; manifest rows (initCyclicCopy true, others false); inventory
   pl-copyterm.c 41/20 -> 45/24 and 23/27/19 -> 27/27/23 BY HAND).
2. bf5ca032b ADDED pl-util.c: `_autoload_predicate_name` (src/pl-proc.jl) now uses `atom_summary(.., 50)` and writes `(nil):` for module_ == 0 or
   halt_cleaning == CLN_DATA (upstream's `!def` => "(nil)" not written, DIVERGES); `_text_summary` (src/pl-modul.jl) got `# PORT: pl-util.c text_summary`
   (logic matches text_summary with q=0; DIVERGES: String, no quote arg, Int maxlen) and pl-modul.jl a third `# UPSTREAM: pl-util.c` header; NEW
   `atom_summary(name::T, maxlen)` there (nil -> "[]" via sym_text, blob -> "<blob>"). Test test/core_lang/test_util_predicate_name.jl (hand-written
   from the C: static helpers, swipl cannot be asked), mutants CLAPROC2U-N1..N8 in tools/mutants/CLAPROC2U.py (all `old` strings count 1), manifest row
   atom_summary, inventory pl-util.c 3/3 -> 5/5 with a new pl-modul.jl row (hand-edited).
   Reason `_text_summary` was NOT moved into pl-proc.jl: tools/mutants/MOD5b2.py mutates it in src/pl-modul.jl.

## Piece 3 (pl-index.c) — CODE COMMITTED (c4266de62), test and mutants committed
- src/pl-index.jl: `deleteClauseList!`, `deleteClauseBucket!`, `delClauseFromIndex!` (PORT markers + DIVERGES; before deleteActiveClauseFromBucket!),
  the two NOT PORTED header comments updated (deleteIndexesDefinition stays NOT PORTED: needs halt).
- test/static_analysis_manifest.jl: rows deleteClauseList! (CL,C) true, deleteClauseBucket! (CB,C,UInt64,Bool) true, delClauseFromIndex! (D,C) false.
- docs/port_inventory.md: pl-index.c 111/34 -> 114/37 and 91/124/29 -> 94/124/32 (hand-edited; `warm.sh inventory` regenerates).
- DONE (committed, nothing run): src+manifest+inventory in c4266de62 (absence record: CognitiveSubstratesAI/workflows/absence_verified/deleteindexesdefinition);
  test/core_lang/test_index_delete_clause.jl (547a3df3e, plus two testsets added after it: `a keyed delete that leaves the list`, `key 0 deletes an indexable list`);
  tools/mutants/LEFTROWS9.py (D1-D5 deleteClauseList!, B1-B14 deleteClauseBucket!; TARGETS = the test file; every `old` counted once in src/pl-index.jl by a script).
  delClauseFromIndex! has no row (needs a realised index; no caller upstream) and no mutant. The draft evidence/LEFTROWS9/test_index_delete_clause.jl.draft is now superseded.
- Test rows most likely to fail first (UNRUN): `_ix_db` (setDynamicDefinition!(def, true) on a fresh `_RDB()` proc, then `_radd!` x3); the key-0 row order of cells
  [K2, K1, 0] (new list cells go to CL_START); `addClauseBucket!` copying the var clauses into a new list (vars first, then the new clause).
## Piece 4: review of test/core_lang/test_util_predicate_name.jl (by reading, nothing run)
- 50-char cut: pl-util.c text_summary loop (put char i; at i == maxlen-6 put "...", i = length-4, then i++) = first maxlen-5 chars, "...", last 3 (0-based
  length-3..length-1); `_text_summary` has the same loop; rows 49/50/60 chars and maxlen 30 agree. Also: ASCII shorter-than-maxlen as is; "café" through the loop gives "café".
- `def.module_ = 0`: `definition.module_::Int` (src/pl-incl.jl:985) is a non-const field of a mutable struct; module indices are 1-based (`gd.modules[i]`), so 0 is the NULL
  of the C; the row is sound. `mk_blob(_R, UInt64(5), :stream, -3)` is the signature of src/default_term.jl:189 and the call test_blob.jl uses; `is_blob` is false for nil,
  `sym_text(nil)` is "[]". `halt_cleaning::Int` and `CLN_DATA` exist (src/pl-global.jl). Only change: the `rational/1` autoImport row moved BEFORE `halt_cleaning = CLN_DATA`
  (same order as test_autoload_trap.jl:349-351) so autoImport does not run in the cleanup state, and a `"rational/1"` row was added for the not-cleaning answer.


## Skipped
- deleteIndexesDefinition: needs `halt` (as brief).
- `$fast_record`: class O (brief).

## Needs before any push (as CLAPROC2's list)
`tools/warm.sh fmt` (aligned trailing comments; CLAPROC2U's N1-N8 `old` strings are short but re-check after a rewrap), `warm.sh check`, `warm.sh file` of
test_util_predicate_name.jl (+ test_index_delete_clause.jl) on all three term types, `tools/pkgtest_way.sh` each, test/test_type_discipline.jl,
`warm.sh inventory` (my hand-edited counts), static_analysis (AllocCheck rows: pushForMark/popForMark/TrailCyclic false and initCyclicCopy true are
guesses: if popForMark's `true` is wanted and fails, set false), the term grep, the battery.
Rows most likely to fail first (UNRUN): test_util_predicate_name `(nil) for a NULL module` (assumes `def.module_` is a mutable Int field and module index 0 means NULL),
the `mk_blob(_R, UInt64(5), :stream, -3)` blob row (atom_summary relies on `is_blob`), the 50-character row (cut at index 44 = maxlen-6, last three kept).
