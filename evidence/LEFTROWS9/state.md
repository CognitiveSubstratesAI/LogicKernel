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

## Piece 3 (pl-index.c) — CODE WRITTEN, UNCOMMITTED at the 150k cap (check `git status`; the cap hook blocked the Write of the test)
- src/pl-index.jl: `deleteClauseList!`, `deleteClauseBucket!`, `delClauseFromIndex!` (PORT markers + DIVERGES; before deleteActiveClauseFromBucket!),
  the two NOT PORTED header comments updated (deleteIndexesDefinition stays NOT PORTED: needs halt).
- test/static_analysis_manifest.jl: rows deleteClauseList! (CL,C) true, deleteClauseBucket! (CB,C,UInt64,Bool) true, delClauseFromIndex! (D,C) false.
- docs/port_inventory.md: pl-index.c 111/34 -> 114/37 and 91/124/29 -> 94/124/32 (hand-edited; `warm.sh inventory` regenerates).
- STILL TO DO (next agent): copy evidence/LEFTROWS9/test_index_delete_clause.jl.draft to test/core_lang/test_index_delete_clause.jl with the ORIGINAL header
  and the `# TERM TYPES PER CHUNK` line; write tools/mutants/LEFTROWS9.py (ideas at the end of the draft; TARGETS = that file; no other test reaches the code);
  commit src+manifest+inventory (if the cap blocks, the next agent commits them first). delClauseFromIndex! has no row (needs a realised index; no caller upstream).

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
