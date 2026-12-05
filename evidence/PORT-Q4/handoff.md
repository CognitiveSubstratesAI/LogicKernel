# PORT-Q4 handoff — pl-rec.c class A (edit-only, nothing run yet)

Branch wip/port-q4 off origin/main 6ef672048. Upstream: src/pl-rec.c at the pin 18168e629eab
(read from the dev-zone checkout with `git show 18168e629eab:src/pl-rec.c`).

## Step 0 result (queue section pl-rec.c, 14 class-A rows)
Existing markers in src/pl-rec.jl are `# PORT: pl-rec.c <name>` (the basename with `.c`); the new ones follow that.
None of the 14 rows had a marker or another implementation (`git grep -w` over src for each name, PORT_NAME_MAP.tsv:
no row). Two were used inline without their own function: `init_copy_vars` (copyRecordToGlobal built the
copy_info with `zeros`) and `init_cycle` (a comment in compileTermToHeap). Nothing "already ported under another name".

## Ported (src/pl-rec.jl, commit 6af7eaefd (code, manifest, test and this file in one commit)), 14 functions + 1 struct
addChars, addAtomValue (after addWord), init_cycle (before unvisit), record_data (struct) + discard_record_data +
readSizeInt (after compileTermToHeap), init_copy_vars + free_copy_vars (after copy_info), fetchFloat, fetchChars,
skipAtom, skipLong, unregister_atom_rec (after fetchWord's neighbours), initRecords + cleanupRecords (before
lookupRecordList). Each has a DIVERGES line where the representation differs.

## Wiring changes to existing code (risk for the first run)
- `copy_info.vars` is no longer `const`; `copyRecordToGlobal` builds `copy_info(1, _NO_COPY_VARS, gbase, gbase)`,
  calls `init_copy_vars(b, r.nvars)` (one `zeros`, as before: no extra allocation) and `free_copy_vars(b)` at the end.
  Watch: the alloc bench / AllocCheck row of copyRecordToGlobal, and every findall/bagof test.
- `compileTermToHeap` calls `init_cycle(info)` (empties `info.marks`, already empty).
- struct `copy_info` changed: a manual daemon restart is automatic.

## Skipped, with reason
Nothing of class A skipped. `unregister_atom_rec` is a no-op (the C body is `PL_unregister_atom`, no atom GC) and,
like `free_copy_vars`, has no effect to mutate. Not in my list but seen: `skipSizeInt` (listed nowhere in the queue).

## Divergence to look at
`readSizeInt` raises `PL_syntax_error(ld, "fastrw_size", nothing)`: the stream form of PL_syntax_error (location
`stream(S, Line, LinePos, CharNo)`) has no Julia twin yet. Named in its DIVERGES. fast_read/2 (B, not mine) will need it.

## Files
- src/pl-rec.jl, test/static_analysis_manifest.jl (rows: typed ones next to addWord and lookupRecordList, the
  term-free ones next to fetchWord).
- test/core_lang/test_rec_class_a_swipl.jl: white box, ALL term types (no `_RDB`), expected values hand-written
  from pl-rec.c (swipl cannot be queried for these internals).
- Mutant rows: none written (no tools/mutants entry); TARGETS for any would be this test file, test_findall_swipl.jl,
  test_bagof_swipl.jl, test_fastrecord_swipl.jl and the recorded-database tests (copyRecordToGlobal/compileTermToHeap).

## First run, in order (nothing was run)
1. `tools/warm.sh fmt`, `tools/warm.sh check`
2. `warm.sh file test/core_lang/test_rec_class_a_swipl.jl` on all three term types
3. `warm.sh file` on test_findall_swipl.jl, test_bagof_swipl.jl, test_fastrecord_swipl.jl (copyRecordToGlobal wiring)
4. `test/test_type_discipline.jl`; JET via the manifest (test_static_analysis)
5. `tools/pkgtest_way.sh test/core_lang/test_rec_class_a_swipl.jl`
Likely first-run failures: `Sgetc` returning -1 at the end of a `Sopen_string` stream (readSizeInt EOF rows);
`PL_exception(ld, 0)` value when none is pending (expected 0); `addSizeInt(typemax(Int)>>1)` row; `_rf("f", ...)`
needs rules_common.jl (included).
