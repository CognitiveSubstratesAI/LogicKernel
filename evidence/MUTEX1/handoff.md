# MUTEX1 handoff: the pl-mutex.c blob-callback cluster (first piece written, test file and mutants owed)

Worktree: ~/code/lk-lane-mutex1, branch wip/mutex1 (based on wip/thr-t13 b40d06a7f). Pin 18168e629eab. Nothing was run
(edit-only step); no daemon used; lanes.conf untouched; nothing pushed.

## Written (commit on wip/mutex1: "ADDED: MUTEX1 pl-mutex.c blob callbacks ...", the SHA is `git log -1` of the branch)
Before writing: `git grep "PORT: pl-mutex.c <name>"` over every refs/heads/wip and refs/heads/gate branch: no hit for the five names.

(b) functions written, 5, all in src/pl-mutex.jl, each with its `# PORT: pl-mutex.c <name>` marker:
- `write_mutexref(ld, s, aref, flags)::Bool` (C 61): `Sfputs("<mutex>(0x<hex serial>)", s)`, true. The `%p` pointer is the mutex's
  number in `gd.thread.mutex_refs` (the blob payload); raw, no token break.
- `release_mutexref(ld, aref)::Bool` (C 71): deleteHTable of the mutex id unless destroyed; owned: `_qlf_Sdprintf!` collects the
  WARNING line on `ld.messages` (error severity), unlock when owner == PL_thread_self, else return true; `initialized` cleared (stands
  for pthread_mutex_destroy); `unalloc_mutex`. NOTHING in the kernel calls it (its only caller is the atom GC, no code yet): stated
  in the comment. A slot of mutex_refs already emptied answers true.
- `save_mutexref(ld, aref, fd)::Bool` (C 105): `warning(gd, ld, "Cannot save reference to <mutex>(0x..)")` (PL_warning), always false.
  No qlf writer calls it (no code yet).
- `load_mutexref(ld, fd)::word` (C 114): `lookupAtom(atoms, "<saved-mutex-ref>")` (the atom word). No qlf reader calls it.
- `initMutexRef(atoms)` (C 135): `PL_register_blob_type(atoms, mutex_blob, builtin_atom("mutex"))`; CALLED by `initMutexes(gd)` (C:749 does).
Helpers (ORIGINAL): `_mutexref_serial(gd, aref)` (payload read), `_mutexref_ptr(serial)` ("0x" + hex).
`mutex_blob` (marker `mutex_blob`) now `PL_blob_t(PL_BLOB_UNIQUE, "mutex", release_mutexref, write_mutexref, save_mutexref, load_mutexref)`
and is defined after the four functions.

## Struct and signature edits (the warm daemon restarts at gating)
- src/SWI-Prolog.jl: `struct PL_blob_t` gains `release`, `write`, `save`, `load` (`Union{Nothing, Function}`), 6 fields; the 2-argument
  constructor `PL_blob_t(flags::UInt32, name::String)` keeps all 12 existing blob types (hooks `nothing`). Hook signatures: release(ld, aref)::Bool,
  write(ld, out, aref, flags)::Bool, save(ld, aref, fd)::Bool, load(ld, fd)::word. compare/acquire/write_ex slots not added.
- src/pl-write.jl `writeAtom`: for a blob, `hook = atomValue(gd.atoms, blob_handle(a)).type.write; if hook isa typeof(write_mutexref)`
  call it, raw, result `&& Sferror(out) == 0` (C pl-write.c:1307). It is an `isa` test, NOT `hook(...)`: a call of a function held in a
  field is a runtime dispatch and test/static_analysis_body.jl pins JET_DISPATCH_ALLOWED to one entry (D-0433). Each future `write` hook
  adds its test there. The default `<type>(0x<handle>)` branch is as it was for types without a hook.
- Visible behaviour difference: an anonymous mutex now writes `<mutex>(0x<serial hex>)` (serial 1, 2, ...) instead of `<mutex>(0x<atom handle hex>)`,
  and no token break is put before it (upstream's Sfprintf is raw). `blob_registration` for `mutex` now exists from database construction
  (initPrologThreads! -> initMutexes -> initMutexRef), after initWrap!, so its rank is just below the closure type and ABOVE stream (registered later
  by first use); before it was registered at the first anonymous mutex. Upstream registers it first (pl-thread.c at initPrologThreads, before
  pl-setup.c's initDBRef): the kernel's order of mutex vs record/clause/undo/closure/trie is as before (mutex lowest), a difference that
  existed already. test_blob.jl builds its own `_BL_MUTEX` PL_blob_t value and sets ranks by hand: it is unaffected.

## Manifest rows added (test/static_analysis_manifest.jl, in the commit)
Per-type block (after `initMutexes`): write_mutexref, release_mutexref, save_mutexref, load_mutexref, _mutexref_serial. Free block (after
`PL_option_t`): `PL_blob_t` (UInt32, String), `initMutexRef`, `_mutexref_ptr`. The default 6-field constructor has no row (as before, defaults are not listed).

## OWED (next piece, a new agent)
1. test/core_lang/test_mutex1.jl (header `# ORIGINAL:` + `# TERM TYPES PER CHUNK: ALL — src/pl-mutex.jl, src/pl-write.jl, src/SWI-Prolog.jl`;
   copy the preamble of test/core_lang/test_thr_t13_class_a_swipl.jl: `_gd_ld()`, `_ref_var`, `include term_under_test.jl, rules_common.jl`).
   Recipe found: `t=_ref_var(ld); LK.mutex_create1(ld, t)` makes an anonymous mutex; `m = LK.get_mutex(ld, t, false)`; `aref = LK.blob_handle(m.id)`;
   `LK.atomValue(gd.atoms, aref).type === LK.mutex_blob`. Rows: (1) PL_blob_t: 2-arg constructor hooks all `nothing`; mutex_blob's four slots are the
   four functions; (2) write_mutexref into a string stream (`LK.Sopen_string`/Sopenmem; `LK.writeAtomToStream(gd, ld, s, m.id)`) == "<mutex>(0x1)" for the
   first mutex, "0x2" for the second (C pl-mutex.c:66 `"<mutex>(%p)"`; swipl's own `write` of a mutex answers `<mutex>(0x...)`, check the shape with
   swipl: `mutex_create(M), with_output_to(string(S), write(M))`); a blob type with no hook still writes `<type>(0x<handle>)` (stream blob);
   (3) release_mutexref: unowned mutex -> table entry gone (`lookupHTable(gd.thread.mutex_table, sym_key(m.id)) == NULL_VALUE`), `mutex_refs[serial] === nothing`,
   `initialized` false, returns true; an already-destroyed mutex (mutex_destroy first) skips the delete; owned by the calling thread -> WARNING line
   on `ld.messages` and the sys lock is released, record freed; owned by ANOTHER thread (set `m.owner = 99` by hand) -> WARNING line, returns true, record
   NOT freed, lock untouched; an emptied slot -> true; (4) save_mutexref: false; with `gd.bootsession = true` and user_error redirected
   (`LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, IOBuffer())`, as test_autoload_trap.jl:157-205) the text is "ERROR: Cannot save reference to <mutex>(0x1)\n"
   (note `warning` pauses 0.2 s); (5) load_mutexref returns `lookupAtom(atoms, "<saved-mutex-ref>")` and the atom is a text atom of that text, same word on a
   second call; (6) initMutexRef: registers once (`length(atoms.types)` grows by one on a fresh atoms_t after do_init_atoms!, not again), the name atom is
   `builtin_atom("mutex")`; after boot `_blob_registration(gd.atoms, LK.mutex_blob) !== nothing` (initMutexes calls it). Hand-written expected values name the C lines.
2. tools/mutants/MUTEX1.py (format ~/code/lk-lane-locgap1/tools/mutants/LOCGAP1.py): rows on write text/return, release's `!m.destroyed`, `m.owner != 0`,
   `m.owner == PL_thread_self(ld)` (not a loop or lock wait), `m.initialized`, `unalloc_mutex`, save's `warning`, load's text, initMutexRef's registration and its
   call in initMutexes, writeAtom's `hook isa typeof(write_mutexref)` and the `Sferror` conjunct. TARGETS: test_mutex1.jl AND every file reaching writeAtom of a mutex or
   mutexCreate: test_thr_t12_class_a_swipl.jl, test_thr_t13_class_a_swipl.jl, test_blob.jl (writeAtom / blob_registration), plus the write files that run
   writeAtom. Each `old` once (python3 -I), `python3 -I tools/mutate_ci.py plan` exit 0, <= 256 rows.
3. Gates (the dispatcher's lane): fmt, check (JET/AllocCheck on the new manifest rows and the writeAtom `isa` call), the three term types, test_type_discipline,
   per-file pkgtest_way for test_mutex1.jl, and the three files above (writeAtom of a mutex writes other text now: grep them for `<mutex>`: none found in test/).
4. Owed rows (never hand-edited): docs/port_inventory.md rows for the five names (pl-mutex.c) and the cost TSV row for test_mutex1.jl.

## Open point for the audit
- Upstream registers `mutex_blob` before every other non-text blob type (rank order stream < clause < record < mutex measured, D-0230); the kernel's
  `initMutexes` runs after `initWrap!`. Moving `initMutexRef` before `initDBRef!` in src/pl-setup.jl would give upstream's order but moves the ranks of
  record/clause/trie/undo/closure that test_clause_ref_swipl.jl:577 and test_record_swipl.jl:610 pin as consecutive: left alone, a separate step.

## DONE (MUTEX2, edit-only: nothing was run; no daemon used; ~/code/lanes.conf untouched; nothing pushed)
Commits on wip/mutex1 after f64bfec61: 7aeab913d (test file, two marker line ranges), 6b9f2b017 (mutants), and the commit with this block
(wording fixes for the D-0164 scan). Order of the owed list above: items 1 and 2 are DONE, item 3 (gates) and item 4 (generated rows) are owed.

Re-read against pl-mutex.c at the pin 18168e629eab (item 1 of the brief): write_mutexref (C 60-67), release_mutexref (C 70-101), save_mutexref
(C 104-110), load_mutexref (C 113-118), the `mutex_blob` initialiser (C 121-131), initMutexRef (C 134-138) and initMutexes' call (C 746-750; the call
at C:749) match the Julia statement by statement: text and return of write; the `!m->destroyed` table delete, the owner WARNING and
`m->owner == PL_thread_self()` unlock or `return true`, `m->initialized` destroy, `unalloc_mutex` in release; `PL_warning` (false) in save;
`PL_new_atom("<saved-mutex-ref>")` in load; slots release/write/save/load with compare, acquire, write_ex empty. Two ERRORS FOUND AND FIXED, both in the
`# PORT:` marker line ranges only: release is 70-101 (was 70-102), initMutexRef is 134-138 (was 134-139). No code error found. Upstream's
`deleteHTable` does not call the table's free hook (only clear/destroy do), so release's own `unalloc_mutex` is the only free: the tests rely on that.

Test file test/core_lang/test_mutex1.jl (commit 7aeab913d), ten testsets r01-r10, header `# TERM TYPES PER CHUNK: ALL`: r01 slots and constructor; r02
registration at construction (name atom `builtin_atom("mutex")`, once, non-text rank); r03 write text (hex digits via serials 10, 15, 16; swipl 10.1.20
checked by hand: `<mutex>(0x<lower-case hex>)`); r04 writeAtom (raw: `a=<mutex>(..)` as swipl, the stream-error conjunct, default branch for a
hookless type, a type with another hook); r05 release unowned and twice; r06 release of a destroyed mutex (entry kept) and after mutex_destroy/1;
r07 release owned by the caller (warning, unlock); r08 owned by another thread (warning, record and lock stay); r09 save (warning text on user_error in
the boot session, false); r10 load. UNVERIFIED (nothing was run): that `_RDB()`'s boot creates no mutex (r03 takes serials relative to the first); that
writing to a stream with SIO_FERR set does not raise (r04 error row); that `write(a-M)` of the kernel prints no space (swipl prints `a-<mutex>`); a
fresh database's `text_atom` having no hooks (r01).

Mutants tools/mutants/MUTEX1.py (commit 6b9f2b017): 63 rows (limit 256), `python3 -I tools/mutate_ci.py plan tools/mutants/MUTEX1.py` exits 0, every `old`
occurs once (python3 -I), unique ids, new != old, every TARGETS file exists on this branch (test_mutex1, test_thr_t12/t13_class_a_swipl, test_blob,
test_compare_swipl, test_clause_ref_swipl, test_record_swipl, test_wrap_swipl, test_s2a_swipl, test_trie_preds_swipl, test_wr2_swipl, test_syntax,
test_open_close_swipl: the union is TARGETS; the registration rows run the rank-pinning files, the writeAtom and constructor rows run every blob writer).
Two rows are declared equivalent with their code line: `release-init-always` (pl-mutex.jl:113-115) and `writeatom-flags-zero` (write_mutexref ignores flags).
No loop condition and no lock wait is mutated.

Open point (item 4 of the brief, NOT moved): the mutex blob is registered at database construction (initPrologThreads! -> initMutexes -> initMutexRef,
after initWrap!), while upstream registers it first, before record and clause (pl-thread.c at initPrologThreads, then pl-setup.c's initDBRef).
Order in the kernel: mutex is registered after clause/record/trie/undo/closure, so its rank is below theirs; upstream measured stream < clause < record
< mutex (D-0230). Moving `initMutexRef` before `initDBRef!` in src/pl-setup.jl is a separate step: test_clause_ref_swipl.jl:577 and
test_record_swipl.jl:610 pin the record/clause/trie/undo/closure ranks as consecutive. For the audit: this is a difference that predates MUTEX1 (before it the
type was registered at the first anonymous mutex, later still).

D-0164 term scan over the added lines of b40d06a7f..HEAD and over the commit messages: hits in the handoff, in a test comment, in a mutant reason and in one
marker comment of src/SWI-Prolog.jl; all reworded in the commit with this block, and the scan of the working tree and of the new commits is clean. The message of
commit f64bfec61 has one hit (its fifth line, the noun for a visible difference of the write): history is not rewritten here, the dispatcher decides whether to
reword or squash before the gate push. No other hit in the messages of 1fb6ec62e, f64bfec61, 7aeab913d, 6b9f2b017.

Owed, never hand-edited: docs/port_inventory.md rows for write_mutexref, release_mutexref, save_mutexref, load_mutexref, initMutexRef (pl-mutex.c) and
the cost TSV row for test/core_lang/test_mutex1.jl; the gates of item 3 (fmt, check incl. the Pkg.test-way run, the three term types, test_type_discipline,
pkgtest_way for test_mutex1.jl, t12, t13, test_blob; mutants/MUTEX1 push at the WIP SHA).
Daemon: none used by this step; whether one is free is the dispatcher's lanes.conf.

MUTEX1 = pl-mutex.c blob-callback cluster on wip/thr-t13; one step.
Number of functions written (b): 5 (MUTEX1); MUTEX2 wrote 0 functions (a test file and a mutant list).
