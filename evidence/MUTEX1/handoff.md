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

## Struct / signature changes (the warm daemon restarts at gating)
- src/SWI-Prolog.jl: `struct PL_blob_t` gains `release`, `write`, `save`, `load` (`Union{Nothing, Function}`), 6 fields; the 2-argument
  constructor `PL_blob_t(flags::UInt32, name::String)` keeps all 12 existing blob types (hooks `nothing`). Hook signatures: release(ld, aref)::Bool,
  write(ld, out, aref, flags)::Bool, save(ld, aref, fd)::Bool, load(ld, fd)::word. compare/acquire/write_ex slots not added.
- src/pl-write.jl `writeAtom`: for a blob, `hook = atomValue(gd.atoms, blob_handle(a)).type.write; if hook isa typeof(write_mutexref)`
  call it, raw, result `&& Sferror(out) == 0` (C pl-write.c:1307). It is an `isa` test, NOT `hook(...)`: a call of a function held in a
  field is a runtime dispatch and test/static_analysis_body.jl pins JET_DISPATCH_ALLOWED to one entry (D-0433). Each future `write` hook
  adds its test there. The default `<type>(0x<handle>)` branch is unchanged for types without a hook.
- Visible behaviour change: an anonymous mutex now writes `<mutex>(0x<serial hex>)` (serial 1, 2, ...) instead of `<mutex>(0x<atom handle hex>)`,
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
   per-file pkgtest_way for test_mutex1.jl, and the three files above (writeAtom of a mutex changed text: grep them for `<mutex>`: none found in test/).
4. Owed rows (never hand-edited): docs/port_inventory.md rows for the five names (pl-mutex.c) and the cost TSV row for test_mutex1.jl.

## Open point for the audit
- Upstream registers `mutex_blob` before every other non-text blob type (rank order stream < clause < record < mutex measured, D-0230); the kernel's
  `initMutexes` runs after `initWrap!`. Moving `initMutexRef` before `initDBRef!` in src/pl-setup.jl would give upstream's order but changes the ranks of
  record/clause/trie/undo/closure that test_clause_ref_swipl.jl:577 and test_record_swipl.jl:610 pin as consecutive: left alone, a separate step.

MUTEX1 = pl-mutex.c blob-callback cluster on wip/thr-t13; one step.
Number of functions written (b): 5
