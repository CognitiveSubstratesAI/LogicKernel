# MUTEX3 handoff: the mutex blob type is registered where the C registers it

Worktree ~/code/lk-lane-mutex3, branch wip/mutex3 (off wip/mutex1 7279d4e7e). Pin 18168e629eab. Edit-only: nothing was run, no daemon used,
~/code/lanes.conf untouched, nothing pushed.

## The C order at the pin (file:line)
- pl-atom.c:2068-2070 `do_init_atoms()` calls `initPrologThreads()` FIRST (before the atom table exists, before `text_atom`, pl-atom.c:2087).
- pl-thread.c:1050 initPrologThreads -> `initMutexes()` (pl-mutex.c:746-750) -> `initMutexRef()` (pl-mutex.c:134-138, call at :749):
  `PL_register_blob_type(&mutex_blob)`. pl-thread.c:1058 `initMessageQueues()` (:5543-5547) then registers `message_queue`, then `thread`.
- pl-atom.c:2087 text_atom; pl-ressymbol.c:96-99 reserved_symbol (registers, rank := 0, `nontext_rank++`: it takes no non-text rank).
- pl-setup.c:134 initAtoms, :146 initDBRef (pl-dbref.c:305-307: record, then clause), :149 initTries (trie), :150 initZip (zipper), :151 initUndo,
  :152 initWrap (closure), then initIO (pl-file.c:547 stream), initLocale (pl-locale.c:945 locale).
- Rank rule, pl-atom.c:586-623: a non-text type gets `--nontext_rank` (from 0), so the C ranks are mutex -1, message_queue -2, thread -3, record -4,
  clause -5, trie -6, zipper -7, undo -8, closure -9, stream -10, locale -11; a higher rank sorts later in the standard order.

## swipl query (10.1.20, ~/.. scratchpad mx.pl)
`current_output(S), clause(main,_,C), recorda(k,v,R), mutex_create(M)`, then `compare(O,X,Y)` on S-C, S-R, S-M, C-R, C-M, R-M: every answer `<`;
`msort([M,R,C,S],L)` and `blob/2` on the sorted list: `[stream,clause,record,mutex]`. So mutex is the highest rank, as the C rules give.

## The Julia before and after
- Before: `initMutexRef` ran in `initMutexes`, which `initPrologThreads!(gd)` calls AFTER `initWrap!` in `setupProlog` (src/pl-setup.jl), so the
  kernel's order was stream < mutex < closure < undo < trie < clause < record (mutex wrongly below clause and record).
- After (commit bc18644c4): `setupProlog` calls `initMutexRef(atoms)` right after `do_init_atoms!(atoms_t())` and before `initDBRef!`, with a
  comment naming pl-atom.c:2070 / pl-mutex.c:749. `do_init_atoms!` is left as it was: test_atom_table.jl:185 pins `atoms.nontext_rank == 0` of a fresh
  table, and the position in `atoms.types` is not observable (only `_blob_registration` reads that list), so the ranks are the C's relative ones:
  mutex -1, record -2, clause -3, trie -4, undo -5, closure -6 (message_queue, thread and zipper have no registration at construction here: gaps
  in the C numbers, see "left" below). `initMutexes`' later call is a no-op (the type is registered). The comment of `initMutexRef` in
  src/pl-mutex.jl says so.

## Tests that pin ranks, checked by arithmetic (not run)
- test/db/test_clause_ref_swipl.jl:577-578 (`creg.rank == rreg.rank - 1`, trie, undo, closure one lower each): RELATIVE, the new mutex slot lies above
  record, so the chain is the same. Same answer. test/db/test_record_swipl.jl:610 (`creg.rank < rreg.rank`): relative, same answer. Both tests' texts
  ("below mutex") now hold; before they did not (mutex was below). No hand-written number includes a mutex slot; none needed an update.
- test/core_lang/test_atom_table.jl:183-186: `_at_table()` is `do_init_atoms!(atoms_t())`, not altered by this step: `nontext_rank == 0` holds.
- test/core_lang/test_blob.jl:35 builds its own `PL_blob_t` values and sets ranks by hand (mutex -1, clause -2, stream -3): unaffected.
- test_compare_swipl.jl:107-135 compares the SAME place of each blob type against terms, not blob types against one another: unaffected.
- The grep `blob_types|n_blob|registered_types|BLOB_` over test/ found no count of registered types; the grep of `atoms.types|nontext_rank|.rank` found
  only the rows named above plus test_mutex1.jl r02 (`length(atoms.types)` before and after a second `initMutexRef`: relative, same answer).

## Written
- 0 new functions in src; one added call and comment in `setupProlog` (src/pl-setup.jl), one comment in src/pl-mutex.jl (commit bc18644c4).
- test/core_lang/test_mutex3.jl (commit 4d869b641): r01 the unbooted database's rank chain (mutex -1, record, clause, trie, undo, closure) and
  the order in `atoms.types`; r02 type record, name atom `builtin_atom("mutex")`, one record, a second `initMutexRef` and `initPrologThreads!` leave the
  table, text 1 and reserved_symbol 0; r03 the booted copy and the stream type below clause (stream < clause < record < mutex, as swipl answered);
  r04 an anonymous mutex: `blob_type` `:mutex`, `blob_rank` -1 above record and clause, written `<mutex>(0x<hex>)`.
  UNVERIFIED (nothing run): that `LK.setupProlog(_R)` exists for every term type as the clause test's `setupProlog(_TL)`; that the unbooted database
  has no other non-text type registered at `initTries!(gd)`/`initBuildIns!` (r01 uses `nontext_rank <=` the closure rank, since `initLocale!`
  registers locale after it); that `LK.text_atom` / `LK.reserved_symbol` are reachable as those names.
- tools/mutants/MUTEX3.py (this commit): 7 rows, 6 kill rows (call dropped; moved after initDBRef!, initTries!, initUndo!, initWrap!; between record
  and clause) and 1 equivalent (`MUTEX3-call-registers-no-name-atom`, src/pl-atom.jl:2359-2361). `python3 -I tools/mutate_ci.py plan` exits 0; each `old`
  occurs once in src/pl-setup.jl (python3 -I); unique ids; new differs from old; TARGETS = test_mutex3 plus the 10 files that read these ranks.
  No loop condition and no lock wait is mutated.

## Left / owed
1. Gates (the dispatcher's lane): fmt, check (incl. the Pkg.test-way run), test_mutex3.jl on all three term types, test_type_discipline,
   `tools/pkgtest_way.sh test/core_lang/test_mutex3.jl`, the clause/record/atom_table/blob files on all three types (ranks), mutants/MUTEX3 at the WIP SHA.
   This branch stacks on wip/mutex1 (MUTEX1/2 owed gates too).
2. Owed rows, never hand-edited: the cost TSV row for test/core_lang/test_mutex3.jl; no new port_inventory row (no new function).
3. Left, a separate step: the C registers `message_queue` and `thread` right after mutex (pl-thread.c:5543-5547) and `zipper` between trie and undo
   (pl-zip.c:1480); here message_queue is registered at its first queue (src/pl-thread.jl:1430 comment) and thread and zipper have no code at construction.
   Their ranks relative to record/clause/mutex differ from the C's: message_queue ranks below closure here, above record in C. Not observable in
   swipl's standard order of the three types the tests name; observable between a queue blob and a record/clause blob.
4. Upstream notes: none seen.

Daemon: none used. Whether one is free is the dispatcher's lanes.conf.

MUTEX3 = blob registration order; one step.
Number of functions written (b): 0

D-0164 scan (word-boundary and substring, added lines of 7279d4e7e..HEAD, this handoff, commit messages): one hit left, in the message of bc18644c4 (its
last body line holds the substring that the scan lists for the word meaning 'same'): history is not rewritten here; the dispatcher decides whether to reword before the gate push.
