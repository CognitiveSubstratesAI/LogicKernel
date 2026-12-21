# QLFB2 handoff: the blocking row QLFB-QM2 (battery run 50729719986 at 20fdfc6ca)

Written by a Sonnet step on wip/s04j (HEAD 0d35941fc at the start). No Julia was run; no test file was edited.

## Result: no test can kill QLFB-QM2; no row was added

The row (tools/mutants/QLFB.py:643-647):

    old: '            popXrIdTable(state)\n        end\n        if proceed\n'
    new: '        end\n        if proceed\n'

It removes the `popXrIdTable(state)` call of the Q_MODULE block of `qlfInfo` (src/pl-qlf.jl:1987-1991).

### What the pop does (pin 18168e629eab, pl-qlf.c:349-389; port src/pl-qlf.jl:2064-2082)
- Upstream `popXrIdTable`: `state->XR = t->previous`, then `PL_unregister_atom` for every atom the table holds, `freeHeap` of the
  blocks and of the table. The port does only the first line: `state.XR = t.previous` (src/pl-qlf.jl:2078-2081). The atom unregistering and
  the freeing are dropped (DIVERGES comment at :2075-2076: no atom GC, the table is a Julia object).
- With the pop: after the Q_MODULE block `state.XR === nothing` (the table below the pushed one: the initial state has none).
  Without it: `state.XR` is still the table `pushXrIdTable` made (depth 1 instead of 0).

### What an observer can see afterwards: nothing
1. `state` is a LOCAL of `qlfInfo` (src/pl-qlf.jl:1960, `state = wic_state{T}(file)`). It is not returned, not stored in `ld`, not passed to a
   callback that keeps it. The only code that runs after the pop with `state` is:
   - `qlfFilesInfo` (:1901) -> `qlfSourceInfo` (:1859) -> `loadFileName` (:1838) -> `qlfGetString` + `qlfFixSourcePath` (:1801-1831), and
     `qlfLoadFileHash` (:1847); none of them reads `state.XR`. The readers of `state.XR` in the file are `lookupXrId` (:2008), `_xr_ptr2word`
     (:2037), `_xr_word2ptr` (:2045, :2055), `popXrIdTable` (:2079), `storeXrId` (:2090), `loadXRc` (:2200) and the writer-side users at :3418-3473
     (their own state). `qlfFilesInfo`'s path does not call `loadXR`/`loadXRc`, so even `Q_MODULE | Q_FILES` in one call (which a test can make
     by calling `qlfInfo` directly, Int(Q_MODULE) | Int(Q_FILES)) never meets the stale table.
   - `popPathTranslation` (:1763), which touches the path translation, not the XR table.
2. Upstream's observable effect of the pop is the atom reference count (`PL_unregister_atom`); the port has no counts, so there is nothing to
   compare (DIVERGES at :2075-2076).
3. The table object itself is garbage once `qlfInfo` returns, in both variants (the local `state` dies); a GC or WeakRef probe would see the
   same in both.
4. The two outputs of `qlfInfo` (the Bool, the unified `minfo` dict) and the stream state (closed by `Sclose(s)`) are computed before or
   independent of the pop. The existing test (test/core_lang/test_qlfb.jl:1130-1161) already pins them, and the mutated line is reached 4 times
   (the battery's "reached 4 times"): reach is there, difference is not.

So the mutation edits only a field of a dead local. The argument is the one recorded in the row's `equivalent=` text (commit 0e1c334bf,
audit D-1584 item 2); this step re-derived it from the code and the pin and finds it holds. The battery run 50729719986 ran at 20fdfc6ca,
which is BEFORE 0e1c334bf (`git merge-base --is-ancestor 20fdfc6ca 0e1c334bf` is true), so the "blocking: QLFB-QM2" verdict is the
pre-record one: a re-run at the current HEAD reports the row as EQUIVALENT with its reason.

A test that "kills" it would have to read `state.XR` after `qlfInfo`, which no code path allows without shaping the API for the gate
(a returned state, a global, a counter in `popXrIdTable`). A guard that cannot fail on any reachable behaviour is useless (CLAUDE.md
Health Gate), so no row was written.

## Notes for the dispatcher
- The equivalent text's line numbers are 8 behind the file at 0d35941fc: the pop block is now src/pl-qlf.jl:1987-1991 (the text says
  1996-1998) and `popXrIdTable` is :2078-2081 (text says :2078, right). Cosmetic; an edit of the text only (not `old`/`new`) can fix it.
- The row's own "Due as a kill row if" conditions (state or its XR table outliving qlfInfo, a later step reading XR, `popXrIdTable`
  unregistering atoms or freeing blocks) are all false at this HEAD.

## Options (numbered)
1. (recommended) Keep QLFB-QM2 as EQUIVALENT (row already has `equivalent=`), re-run the QLFB battery at the current HEAD; the verdict
   should read 235 of 235 decided.
2. Make the state observable (e.g. `qlfInfo` takes an optional `state` out-parameter, or `popXrIdTable` records a depth counter in
   `ld`) and add a row that checks `state.XR === nothing` after the call. Rejected: it shapes the API for a gate and tests a dead field.

## Daemon
No Julia process was started by this step; I do not know the lanes' state (lanes.conf is the dispatcher's).
