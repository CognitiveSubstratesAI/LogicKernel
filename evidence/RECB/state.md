# RECB state (wip/recb, stacked on wip/rec2 598c100ed), edit-only, nothing run

Committed 062cb6423: src/pl-rec.jl, pl-incl.jl (R_NOLOCK), SWI-Prolog.jl (PL_REC_VERSION), manifest rows.
Ported (11): addUnalignedBuf, addFloat, addAtom, addFunctor, fetchOpCode, free_recordlist_symbol, unallocRecordList,
unallocRecordRef, freeRecord, is_external, PL_erase_external. Also: compile_info.external, copy_info.version_map (+4-arg ctor),
opcodes PL_TYPE_FLOAT/DICT/EXT_*, REC_* consts, cleanupRecords calls free_recordlist_symbol, freeRecordRef calls freeRecord.
Skipped: PL_record_external, fast_write, fast_term_serialized (need compile_external_record, class D); PL_recorded_external,
fast_read (need copy_record over PL_TYPE_EXT_* opcodes, check/recorded_external; no code yet).
Pin note: ~/dev-zone/swipl-devel working tree is NEWER than 18168e62 (is_external differs); source read via
`git show 18168e629eab:src/pl-rec.c`.

Uncommitted: test/db/test_recb.jl (written, never run). TODO for the next agent:
1. line ~117 `@test (LK.PL_TYPE_DICT, ...) == (10, 11, 12, 13)` exceeds 92 cols: split into four `@test LK.PL_TYPE_X == n`.
2. commit the test (TEST: prefix; message must not say 'no code yet').
3. gate: tools/warm.sh fmt, check; test file on all three term types; test_type_discipline.jl; pkgtest_way.sh test/db/test_recb.jl;
   test_rec_helpers.jl, test_record_swipl.jl (copy_info/compile_info struct altered). Unverified risks: lookupBlob/lookupFunctorDef
   with a blob name, manifest bool flags (fetchOpCode false, PL_erase_external true), ATOM_dict/FUNCTOR_dot2 referenced before
   their include.
4. mutants: add tools/mutants/RECB.py (TARGETS: test_recb.jl, test_rec_helpers.jl, test_record_swipl.jl, test_findall_swipl.jl).
