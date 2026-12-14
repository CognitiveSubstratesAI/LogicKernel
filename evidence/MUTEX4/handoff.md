# MUTEX4 handoff: message_queue, thread and zipper blob types registered where the C registers them

Worktree ~/code/lk-lane-mutex4, branch wip/mutex4 (off wip/mutex3 e4847e460). Pin 18168e629eab. Edit-only: nothing was run, no daemon used,
~/code/lanes.conf untouched, nothing pushed. STATE: pieces 1-4 committed; tools/mutants/MUTEX4.py written (see DONE block at the end).

## The C order at the pin (file:line), non-text blob types
1. pl-init.c:1498 initPrologThreads (before any atom) and pl-atom.c:2070 (do_init_atoms calls it first): pl-thread.c:1050 initMutexes -> pl-mutex.c:749
   initMutexRef: mutex (-1); pl-thread.c:1058 initMessageQueues (:5543-5548): message_queue (-2), then thread (-3).
2. pl-atom.c:2087 text_atom (text rank 1); pl-ressymbol.c:96-99 reserved_symbol (rank 0, gives its non-text rank back).
3. pl-setup.c:146 initDBRef (pl-dbref.c:306-307): record (-4), clause (-5); :149 initTries (pl-trie.c:5226): trie (-6); :150 initZip (pl-zip.c:1480): zipper (-7);
   :151 initUndo: undo (-8); :152 initWrap: closure (-9); :173 initIO (pl-file.c:547): stream (-10); :176 initLocale (pl-locale.c:945): locale (-11).
   Also: pl-fli.c:833 ucs_atom (a TEXT type, initForeign pl-setup.c:120, before initAtoms: text rank only); pl-atom.c:655 unregistered_blob_atom (only at an unregister).
   Rank rule pl-atom.c:586-623: a higher rank sorts later in the standard order. zipper_blob (pl-zip.c:545-555) is PL_BLOB_NOCOPY, no atom_name set, no ATOM_zipper
   in src/ATOMS: PL_register_blob_type makes the atom `zipper` with PL_new_atom. thread_blob (pl-thread.c:1651-1661) and message_queue_blob (:5529-5539) are PL_BLOB_UNIQUE.

## swipl 10.1.20 (query, scratchpad mq.pl)
`msort/2` of a stream, clause, record, mutex, message queue, thread (thread_create without alias), zipper (library(zip) zip_open(F,write,Z,[])) and trie, then `blob/2`
of each: [stream, zipper, trie, clause, record, thread, message_queue, mutex]: exactly the C ranks. Undo and closure blobs cannot be made from Prolog here: their places
(-8, -9) are the pin's C order only (hand-written, said in test_mutex4.jl's first line).
Upstream note seen (neutral): zip_open_stream/3 on the standard input stream stops in a stream-lock assertion (Sunlock, pl-stream.c) at the pin's 10.1.20 build.

## Julia before and after
Before (wip/mutex3): mutex -1, then record -2, clause -3, trie -4, undo -5, closure -6; message_queue registered by lookupBlob at its first queue (below everything made at
start-up, below stream-independent ranks in the booted copy: -N at first use), thread blob type: no code; zipper: no code. After (commit 0b93bf6f5): mutex -1, message_queue -2,
thread -3, record -4, clause -5, trie -6, zipper -7, undo -8, closure -9 (stream lazily at the first stream, below them: the C -10). Locale: no blob type in the Julia tree (left).

## Commits (wip/mutex4)
- 0b93bf6f5 MODIFIED src: src/pl-thread.jl (`thread_blob` const, `initMessageQueues(atoms)`, call at the end of `initPrologThreads!`, comment above `message_queue_blob`);
  src/pl-zip.jl (`zipper_blob` const, `initZip!(atoms)`, header comment); src/pl-setup.jl (`initMessageQueues(atoms)` after `initMutexRef`, `initZip!(atoms)` and a
  `setAtomSymbol!` line for the atom `zipper` between `initTries!` and `initUndo!`); test/static_analysis_manifest.jl (2 rows: initMessageQueues, initZip!).
- a9414646c MODIFIED tests: test/db/test_clause_ref_swipl.jl (zipper between trie and undo), test/core_lang/test_mutex3.jl (record is mutex-3; undo is trie-2),
  tools/mutants/MUTEX3.py (MQ block read as part of SYMS, ZIP lines as part of TRIES; each old still occurs once in src/pl-setup.jl, checked with python3 -I: 7 of 7 count 1).
- f51c44523 ADDED test/core_lang/test_mutex4.jl (r01 chain -1..-9 and chain index order; r02 name atoms, flags, symbol of atom zipper; r03 idempotence; r04 booted chain,
  stream below, swipl sort order; r05 a live queue vs a live mutex). UNVERIFIED (nothing run): `LK.PL_LOCK`, `LK.unlocked_message_queue_create(ld, v, 0)` called directly
  with `ld.GD = gd`; `LK.indexAtom`, `LK.lookupAtom(atoms, ::Vector{UInt8})` returning the word; `LK.atomSymbol(gd.atom_symbols, i)`; `LK.setupProlog(_R)` for all term types;
  that nothing else registers a non-text type at start-up (r01 filters to the nine names, ranks -1..-9 assume none registers between).

## Risks to check at the gate
- The atom `zipper` is a new text atom after the 1066 built-ins: every later dynamic atom's index shifts by 1 (tests pinning counts: test_atom_table.jl:92 uses a table made by
  do_init_atoms! alone: unaffected; test_gd_template and test_constant_words read counts relatively). The boot image is regenerated from setupProlog: boot_image constants
  ("measured 155" in STATUS) may need a re-measure; look at test/db/test_gd_template.jl and test/core_lang/test_boot_image*.jl on the gate.
- test_clause_ref_swipl.jl:577-580 and test_mutex3 r01/r03 were adjusted by arithmetic only.

## TO DO (next piece: a new agent)
1. tools/mutants/MUTEX4.py (format ~/code/lk-lane-locgap1/tools/mutants/LOCGAP1.py; file src/pl-setup.jl / src/pl-thread.jl / src/pl-zip.jl; reuse MQ, ZIP, SYMS, DBREF, TRIES(+ZIP), UNDO, WRAP
   strings of tools/mutants/MUTEX3.py). Planned rows (KILL r01, r04 unless noted): message-queue call dropped (initPrologThreads! registers it after closure); moved after
   initDBRef!; moved after initWrap!; zip block moved after initUndo!; zip block moved before initTries!; swap the two lines of initMessageQueues (pl-thread.jl); wrong name atom
   for message_queue / thread (KILL r02); zipper flags NOCOPY->UNIQUE and thread flags UNIQUE->NOCOPY (KILL r02); the `initMessageQueues(gd.atoms)` call in initPrologThreads!
   dropped = EQUIVALENT (setupProlog already registered both: `PL_register_blob_type` returns the found record, src/pl-atom.jl:2346-2349; initPrologThreads! only runs after
   setupProlog in the database constructor); the setAtomSymbol! line dropped (KILL r02: symbol of the atom zipper). Do NOT drop the initZip! call alone (the setAtomSymbol! line
   would read `nothing.atom_name`: a load error, not a kill). TARGETS (D-0238) = test_mutex4.jl + test_mutex3.jl + test_mutex1.jl + test_thr_t12_class_a_swipl.jl + test_thr_t13_class_a_swipl.jl
   + test_blob.jl + test_compare_swipl.jl + test_atom_table.jl + test_wrap_swipl.jl + test_trie_preds_swipl.jl + test/db/test_clause_ref_swipl.jl + test/db/test_record_swipl.jl
   + EVERY file that reaches message queues, zip or thread blobs (list them with a scoped `grep -rlE "message_queue|zip_open|zipper|<thread>" test --include=*.jl`, the hook
   needs `# allow-grep-search: <reason>`; I was cut off before running it). <=256 rows, unique ids, new != old, each old exactly once (python3 -I), then
   `python3 -I tools/mutate_ci.py plan tools/mutants/MUTEX4.py` exits 0. No loop condition or lock wait mutated.
2. D-0164 scan (word-boundary and substring, added lines of e4847e460..HEAD, this handoff, the commit messages): the banned words were avoided by hand in the three commits; run the scan.
3. Merge neighbourhood: stacks on wip/mutex3 (bc18644c4, 4d869b641, e4847e460), which stacks on wip/mutex1; edits MUTEX3's test and mutant file (folded forward). src/pl-setup.jl
   (setupProlog, lines ~634-660), src/pl-thread.jl (initPrologThreads!, queue blob block), src/pl-zip.jl (header, after `struct zipper end`), test/static_analysis_manifest.jl (~5931).

## Owed gates (the dispatcher's lane)
fmt, check (incl. the Pkg.test-way run), test_mutex4.jl / test_mutex3.jl / test_clause_ref_swipl.jl (db) on all three term types, test/test_type_discipline.jl,
`tools/pkgtest_way.sh test/core_lang/test_mutex4.jl` one at a time (and the other edited test files), the rank files (record, atom_table, blob) , mutants push at the WIP SHA once
MUTEX4.py exists, branch-gate, the D-0164 scan, then gate/ and mutants/ at the same SHA.
Owed rows, never hand-edited: cost TSV row for test/core_lang/test_mutex4.jl; docs/port_inventory.md rows for thread_blob, initMessageQueues, zipper_blob, initZip! (4 new Julia items).

Daemon: none used. Whether one is free is the dispatcher's lanes.conf.


## DONE (MUTEX5, edit-only)
tools/mutants/MUTEX4.py: 13 rows, unique ids, each `old` exactly once in its file (python3 -I), new != old, `python3 -I tools/mutate_ci.py plan tools/mutants/MUTEX4.py`
exits 0 (count=13). 12 KILL rows (r01/r04: message-queue call dropped, after initDBRef!, after initWrap!, zip block after initUndo!, zip block before initTries!, the two
registrations swapped; r02: wrong name atom for message_queue and for thread, flags zipper NOCOPY->UNIQUE, thread and message_queue UNIQUE->NOCOPY, the zipper
setAtomSymbol! line dropped) and 1 EQUIVALENT (the `initMessageQueues(gd.atoms)` call in initPrologThreads! dropped: src/pl-atom.jl:2346-2349 returns the found record;
setupProlog registered both types earlier). TARGETS: test_mutex4.jl, MUTEX3's 10 files, test_thr_t4/t6/t7/t8, test_zip1_swipl.jl, test_r2_status.jl,
test/thread/test_message_queue_class_a_swipl.jl (from `git grep -lE "message_queue|zip_open|zipper|<thread>" -- test`).
D-0164 scan done over the added lines of e4847e460..HEAD, this file and the commit messages: the only hits were a substring of an ordinary verb (five places,
reworded); no word-boundary hits.
Remaining: the owed gates above (fmt, check incl. Pkg.test-way, per-file runs on three term types, type discipline, push mutants/MUTEX4 at the WIP SHA, branch-gate,
gate/ and mutants/ at one SHA), all the dispatcher's lane. Nothing was run; no daemon used; lanes.conf untouched.

MUTEX4 = blob/mutex rank order; one step.
Number of functions written (b): 0 in this piece (the step's earlier pieces: 2, initMessageQueues and initZip!, plus 2 const type values thread_blob, zipper_blob)
