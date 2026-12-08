# CLAPROC2: set_max_len (D-1333 (a)) and the pl-util.c rows on src/pl-proc.jl (D-1333 (b))

Worktree ~/code/lk-lane-claproc, branch wip/lane-claproc, base wip/stack-c1 ec694e9b4. Edit-only: NOTHING RUN (no Julia, no daemon, no push).
Pin 18168e62.

## Finding on the ruling
`set_max_len` is NOT in pl-prims.c: `git grep set_max_len 18168e62 -- src` = src/pl-trace.c:893 (definition) and :937-942 (the four calls in
`helpTrace`). The queue row is under "src/pl-trace.c (38; A 7 ...)" of PORT_QUEUE.md. It was ported into src/pl-trace.jl (the file of pl-trace.c).

## Commits (wip/lane-claproc, local)
1. 420684a77 ADDED set_max_len: src/pl-trace.jl (`# PORT: pl-trace.c set_max_len`, Ref{Cint} out-parameter, strlen = bytes before first NUL,
   `size_t > int` kept unsigned, DIVERGES declared incl. second thread/GC), manifest row `(LK.set_max_len, Tuple{Base.RefValue{Cint}, String}, false)`,
   docs/port_inventory.md pl-trace.c counts edited BY HAND (20 -> 21 ported, 15 -> 16 diverging; second table 19 -> 20, 15 -> 16).
2. 7a07c9710 TEST: test/core_lang/test_set_max_len.jl (hand-written from the C: static helper, swipl cannot be asked; no term, so term-type independent) and
   tools/mutants/CLAPROC2.py (9 rows S1-S9; TARGETS the one test file; only caller of the function in the tree is the manifest).
3. 696d46fa9 ADDED pl-util.c rows in src/pl-proc.jl: the file ALREADY had the third `# UPSTREAM: ... pl-util.c` header (OPEN-ROWS-1b); header text updated,
   `isUserSystemPredicate` (extracted from `_autoload_predicate_name`; includes upstream's `GD->halt.cleaning != CLN_DATA` test, which the old inline
   copy lacked), `predicateName` marker `# PORT: pl-util.c predicateName as _autoload_predicate_name` (was an ORIGINAL comment), `clauseNo` (new:
   `visibleClause(ld, c, gen)` over `def.impl_clauses` list; `i++` for every listed clause as upstream; no acquire_def, DIVERGES declared). Manifest rows for
   isUserSystemPredicate and clauseNo; inventory pl-util.c 0 -> 3 ported/3 diverging (by hand).
4. 8e5285a47 TEST: test/core_lang/test_util_clause_no.jl (clauseNo 8 rows incl. erased-keeps-number; isUserSystemPredicate 7 rows) and
   tools/mutants/CLAPROC2U.py (10 rows; TARGETS = this file + test_autoload_trap.jl + test_wrap_swipl.jl + test/db/test_reload_blocks_swipl.jl, the files that
   reach predicateName's text).

## Skipped rows (step 3)
- pl-prims.c class A (PORT_QUEUE.md): `$is_char`, `$is_char_code`, `$is_char_list`, `$is_code_list` are ALREADY ported (src/pl-prims.jl:2817-2895, registered
  at :5921); `$term_id`, `$unbind_template` were CLAPRIMS's. Nothing left in class A of pl-prims.c.
- pl-prims.c B `$filled_array`, `append_text_to_buffer`: queue says "reaches a C, D or O" (no wave): not touched.
- pl-util.c A `setInteger` (pl-util.c:314): its data has no Julia counterpart: all three C callers (`leash/1`, `visible/1` pl-trace.c:2386/2392,
  `$debuglevel` :2398) store into `debugstatus.leashing`, `debugstatus.visible`, `GD->debug_level`, none of which exists in src/pl-global.jl; the callers are the
  unported tracer. A port would be a `Ref{Cint}` function with no caller.
- pl-util.c B `atom_summary`, `text_summary`: ported without a PORT marker as `_text_summary` in src/pl-modul.jl:1277 (a file that does not mirror pl-util.c:
  header rule, not touched). `functorName`, `generationName`, `keyName`, `procedureName`, `sourceFileName`, `string_summary`: B rows, queue "reaches a C, D or O".
- pl-util.c `notImplemented`: not in the queue (macro-like wrapper over PL_error ERR_NOT_IMPLEMENTED_PROC): not looked at.

## Needs before any push
`tools/warm.sh fmt` (my long lines carry aligned trailing comments; a rewrap breaks the `old` strings of CLAPROC2U U1-U3, C1/C2 re-check them),
`tools/warm.sh check`, `warm.sh file` of test_set_max_len.jl and test_util_clause_no.jl on all three term types, `tools/pkgtest_way.sh` on each,
test/test_type_discipline.jl, `tools/warm.sh inventory` (regenerates the hand-edited inventory counts: a mismatch there is mine), the term grep, the battery.
Rows most likely to fail first (UNRUN): test_util_clause_no `c1.generation_created > g_before` (assumes assertDefinition! stamps a NEW generation:
pl-proc.jl:768), the `compileClause` 6-argument call for the loose clause (as rules_common `_radd!`), `autoImport` row (as test_autoload_trap).
The manifest type tuples: `Tuple{LD, LK.Clause{T}, UInt64}` for clauseNo.
