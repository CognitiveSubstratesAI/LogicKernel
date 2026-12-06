# SURGE-S20 handoff (pl-termwalk.c, pl-flag.c, pl-copyterm.c class A)

Branch wip/surge-s20 off origin/main 6ef672048. Edit-only: nothing was run. Piece 1 (code + manifest + docs) is committed
(4eab3b568). PIECE 2 (the test file) is WRITTEN, UNRUN: test/core_lang/test_termwalk_flag_copy_class_a_swipl.jl
(`# TERM TYPES PER CHUNK: ALL`). Its testsets: initCellAgendaLR0!; nextCellAgenda! (with pushWorkCellAgenda!); initCellAgendaLRS and
pushWorkCellAgendaLRS!; current_flag/1 cf01-cf10 against swipl (pins re-probed with swipl 10.1.20 on 2026-12-06, answers compared as a set);
LK-ONLY enumeration order and table; LK-ONLY registration entry; the live-pins check. No test/pkgtest_costs.tsv row was added.

## Ported (piece 1)
- src/pl-termwalk.jl: `initCellAgendaLR0!` (initTermAgendaLR0); `cell_aNodeLRS`, `cell_agendaLRS` (types aNodeLRS, term_agendaLRS,
  needed by the two LRS rows); `initCellAgendaLRS` (initTermAgendaLRS, returns a new agenda; `ld` untyped, pl-global.jl is included later);
  `pushWorkCellAgendaLRS!` (pushWorkAgendaLRS); `nextCellAgenda!(ld, a)` (nextTermAgenda: `_deref_loc`'s `(kind, word, pos)`, `(0x00, 0, 0)` when done).
- src/pl-flag.jl: `pl_current_flag(ld, k, h)` (state = number of flags visited, `PL_retry(n)`; Dict iteration order = insertion order, flags never removed);
  header comment updated. src/pl-ext.jl: `PL_extension("current_flag", 1, pl_current_flag, PL_FA_NONDETERMINISTIC)` after garbage_collect_clauses (pl-ext.c:173) + comment line.
- test/static_analysis_manifest.jl rows (T block after ac_pushTermAgenda; `pl_current_flag` after the get/set_flag row; `initCellAgendaLR0!` in the dispatch tuple);
  docs/architecture.md rows (pl-termwalk, pl-flag); test/db/test_flag_swipl.jl header comment now points at the new test file.

## already exists / no second copy
- pl-copyterm.c `pushForMark`, `popForMark`: already exists: wip/surge-s9 (src/pl-arith.jl `pushForMark(stack::Vector{Int}, p::Int, wr::Bool)`, `popForMark(stack)::Tuple{Int,Bool}`, word `(p<<1)|wr`). The pl-copyterm.c statics are a different C function pair of the same shape (MC_TAG, mode bits); this port's `mark_for_copy_cells` (src/pl-copyterm.jl:143) inlines exactly that stack (`(loc << 1) | walk_ref` on `ld.cp_stack`). A second copy would collide with S9's method names (same signature `popForMark(::Vector{Int})`): none added.
- pl-copyterm.c `TrailCyclic`, `initCyclicCopy`: already exist as inline forms in src/pl-copyterm.jl (`push!(ld.cp_lstack, ...)` comments "# TrailCyclic(p)" at lines 393-444; line 485 "# initCyclicCopy: nothing to do", the unit size being a Julia Vector). No function wrapper was added: an unused marker function would be an orphan; a follow-up may wrap `push!(ld.cp_lstack, p)` as `TrailCyclic(ld, p)` and use it at the five sites.
- pl-flag.c `initFlags`, `cleanupFlags`: already exists: src/pl-setup.jl:706 (the database constructor makes `flags_table` empty) and the file header of src/pl-flag.jl (covered by the constructor, by design).
- pl-flag.c `freeFlagValue`: blocked on: atom GC (`PL_unregister_atom`; the kernel has none).
- pl-termwalk.c `initTermAgendaLRD0`: blocked on: `cell_agendaLRD`, which is not on main (commit 499dda71e, on wip/eng3d-union and gate/stack-b5..b8). Port it when that lands: `empty!(a.stack); a.size = 0` like `initCellAgendaLR0!`.

## REGISTER
REGISTER: initTermAgendaLR0, src/pl-termwalk.c:324-330
REGISTER: pl_current_flag, src/pl-flag.c:210-250

## PIECE 2 (written, unrun)
The plan of the first handoff was followed: `_s20_engine(vs)` puts the values into term references (value i = term reference t+i-1, slot t+i),
the compound's functor cell is `LK.valPtr` of `_deref_loc`'s word. cf01-cf10 and their pins are in the file (`_S20_CASES`, `_S20_PINNED`).

## First-run risks
- The test file is unrun: the nextCellAgenda! testset assumes that value 1 (`_rv(1)`) and the first argument of the compound in value 2
  share one cell through the one `PutVarMap` (DU_CELL before the unify, DU_WORD after `PL_unify_atom(ld, t, ...)`); if the slot variable is
  not the compound's cell, those two assertions are the ones to look at.
- `_s20_sols` copies test/db/test_flag_swipl.jl's query loop on the `_R` type; the LK-ONLY testset expects `gd.flags_table` empty at the start
  and the answer for a functor key as `cfa_f(V0)`.
- `pl_current_flag` iterates `values(gd.flags_table)` per redo (O(n^2) over an enumeration; flags are few). It relies on the Dict only growing.
- `current_flag` enters the FRG dispatch trees (`_fcall_ndet`) and `_extension_sigs`: a check of the tree build is needed (compile time of the tree is per entry).
- `initCellAgendaLRS` reads `ld.functors` / `ld.gstack` on an UNTYPED `ld` (pl-termwalk.jl is included before pl-global.jl): JET/inference rows are typed `PL_local_data{T}` in the manifest.
- Manifest rows for the LRS functions use `typeof(identity)` as the pop type and `Int` data; the manifest is the only place those types are fixed.
- test_r2_status / docs/r2_upstream.tsv: the `current_flag/1` row (docs/r2_upstream.tsv:433) was NOT touched; `tools/port_check.jl --write-inventory` regenerates the inventory.
- No struct of an existing type changed (new types only): no daemon restart needed.

## Gate order left
fmt, check, the new test on all three term types, test_type_discipline, `tools/pkgtest_way.sh <file>` (one at a time), pubscan `bash ~/backups/lk-tools/pubscan.sh origin/main..HEAD x` must read 0/0/0 (not yet run), port_check --write-inventory.
