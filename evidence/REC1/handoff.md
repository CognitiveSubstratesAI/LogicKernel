# REC1 handoff: pl-rec.c gap names (swipl-devel 18168e629eab)

Lane ~/code/lk-lane-read1, branch wip/read1, BASE 55dc7bbec (READ1's tip). Never pushed. No Julia process was run: everything was
written from the code and read statically; the gate decides. fmt has not been run (e.g. a long `_re_code(...)` line in the test).

## Commits
- dd31e1323 UPSTREAM: src/pl-rec.jl unallocRecordList, free_recordlist_symbol, unallocRecordRef, scanAtomsRecord (+ skipSizeInt,
  skipLong); R_NOLOCK in src/pl-incl.jl; release_record (src/pl-dbref.jl) calls unallocRecordRef in the C's else branch; manifest rows.
- 64dfbe393 TEST: test/core_lang/test_rec1_swipl.jl, tools/mutants/REC1.py (40 mutants), cost rows (pkgtest 3.5, unit 5.0).

## Gap names (gapscan, 10) and what became of each
free_recordlist_symbol:64 unallocRecordList:187 addUnalignedBuf:273 addFloat:374 PL_record_external:897 scanAtomsRecord:1688
markAtomsRecord:1784 freeRecord:1810 unallocRecordRef:1838 PL_erase_external:1951.
Dedup: `git grep -nw` over HEAD: no definition or marker of any (only comments in pl-rec.jl header, pl-dbref.jl, pl-fli.jl).
- PORTED: free_recordlist_symbol, unallocRecordList (set R_NOLOCK on the reference's flags, freeRecordRef; no caller: PL_cleanup),
  unallocRecordRef (no-op, Julia's GC; wired into release_record's else branch), scanAtomsRecord (hand-walk of the kernel's opcodes,
  the C's `work` counter; func gets the atom WORD; PL_REC_VALUE skipped; no caller: no atom GC) with skipSizeInt, skipLong.
- SKIPPED: addUnalignedBuf, addFloat, PL_record_external, PL_erase_external: external records (byte-order buffer, PL_TYPE_EXT_*
  opcodes, compile_external_record) do not exist; PL_erase_external alone is only PL_free. freeRecord: R_DUPLICATE needs `flags` and
  `references` fields on `record` (a struct change, header says NOT KEPT). markAtomsRecord: needs markAtom (pl-atom.jl: left out, atom GC).

## Static re-read / risk spots (nothing was run)
1. The test builds `record{_RE}` by hand through compile_info + addOpCode/addSizeInt/addWord/addInt64 (`_re_i` marks an Int64 integer,
   since Int === Int64); constructor arities: compile_info 6, record 4, copy_info 4.
2. Test premises that may fail: a root atom/[] compiles through compileTermToHeap (assumed, as the atom-only path); a flat compound
   `p(c,a,b)` scans in argument order; the cyclic row (X = f(X,a) via PL_unify with a shared PutVarMap) compiles with PL_REC_CYCLE;
   `[|]` heads in `_re_enc` answers; `_re_kcall` is test_record_swipl.jl's `_rc_kcall` copied.
3. Manifest rows: skipSizeInt/skipLong marked must_not_allocate true (like fetchSizeInt); the others false; scanAtomsRecord is
   `Tuple{LD, record{T}, Function}`.
4. mutchk-equivalent check (old occurs once, old != new, ids unique): 40 mutants, bad 0; equivalents: release else-branch call (no-op
   function), `work <= 0` (work never negative). TARGETS = REC1 test + test/db/test_record_swipl.jl.
5. Nothing in the kernel calls scanAtomsRecord/unallocRecordList: a regression there is seen only by the REC1 file.
