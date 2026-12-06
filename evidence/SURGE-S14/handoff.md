# SURGE-S14 handoff (src/pl-trie.c class A, 10 queue entries)

Branch wip/surge-s14 off origin/main 6ef672048. Edit-only: nothing was run. The ten rows need no new Julia function; the step
adds the test file test/tabling/test_trie_class_a_swipl.jl and a comment in the header of src/pl-trie.jl.

## Ported
none (no new function; no manifest row, no architecture row).

## Already exists (or not needed) — by what the code does
- `acquire_key`, `release_key`: blocked on: atom GC (PL_register_atom / PL_unregister_atom; atoms live for ever in the kernel).
  Documented in the src/pl-trie.jl header (DIVERGES, audit D-0453 Q5); the call sites there (add_child, delete_child, trie_insert ...) say so.
- `register_chunk_keys`, `link_chunk`, `unlink_chunk`: blocked on: atom GC (the global chunk list GD->trie_chunks exists only so atom-GC can
  mark/register the keys of full chunks). Same header note.
- `register_trie_clause_atom`: blocked on: atom GC (PL_register_atom over the atoms of a compiled trie clause, forAtomsInClause).
  The compiled clause is src/pl-trie.jl "COMPILED TRIES" (trie_compile_state ...); header note added now.
- `move_buffer`: not needed: its only caller (trie_gen_raw, pl-trie.c :4161) moves the choicepoints/branches/frames TmpBuffers of a
  stack-allocated state to a heap state; the kernel's state is a `trie_gen_state` record of `ld.trie_gens` (`alloc_foreign_state!`,
  src/pl-trie.jl ~3064) whose buffers are Vectors, never a static buffer. Header note added now.
- `trie_insert_insert`, `trie_lookup_gen`, `trie_lookup_delete`: not defined at the pin: the code (:4355-4461) and the registration
  (:5213-5216) are inside `#if O_NESTED_TRIES`, defined nowhere. Already recorded: src/pl-trie.jl "NOT DEFINED AT THE PIN" (~3294) and
  PL_predicates_from_trie comment, docs/architecture.md lines ~8031 and ~8143, docs/r2_upstream.tsv 817-823, test_trie_gen_swipl.jl header.
- Searched: `git log --all -S"PORT: pl-trie <name>" -- src` for all ten: no hit on any ref.

## Test file: test/tabling/test_trie_class_a_swipl.jl (new directory test/tabling)
Header `# TERM TYPES PER CHUNK: ALL`; includes term_under_test.jl and core_lang/rules_common.jl (`_RDB`, `_rcall`, `_rf`, `_rv`).
A small Prolog program `_S14_PL` is written to a temp file, consulted with `LK.load_file!`, and its rows are answered through `_rcall`:
s14_u1..u3 (existence_error(procedure, Name/3) of the three nested-trie predicates), s14_keys ([a,c]: atom-keyed trie, insert/delete/gen/destroy),
s14_count (9: two trie_gen enumerations of one trie, one inside the other). Expected values probed with swipl 10.1.20 on 2026-12-05
(the canonical lines are in the test's `_S14_ROWS`) and re-checked live when `swipl` is on PATH (`_s14_swipl`). A second testset: the three
names are in neither module (`LK.isCurrentProcedure`) nor in `LK.PL_predicates_from_trie`, with trie_new/1, trie_gen/3, trie_insert/3 as the
positive control (the guard can pass).

## First-run risks
- The row program's answer text through `_rcall` is `_rcanonical`'s; `s14_u*` are ground so the text equals swipl's `write_canonical`.
- `LK.load_file!(db.gd, db.ld, path)` returns `(st, ball)`; the test reads only `st === :ok` (as test_trie_gen_swipl.jl's `_tp_load`).
- `msort/2`, `findall/3`, `length/2` come from the booted `_RDB()` (the template copy), as in the other rules differentials.
- Whether `_RDB()` registers `trie_*` in the system module before any load: the control rows check it.
- src/pl-trie.jl changed by comments only (a `src/` commit: it goes to the branch-gate); no struct changed, no daemon restart.
- New test directory test/tabling: test/runtests.jl walks the test subdirectories (line 180), so no listing is needed; test/pkgtest_costs.tsv has no row for the file yet.

## First-run command order
tools/warm.sh fmt; tools/warm.sh check; tools/warm.sh file test/tabling/test_trie_class_a_swipl.jl on the three term types;
test/test_type_discipline.jl; tools/pkgtest_way.sh test/tabling/test_trie_class_a_swipl.jl.
