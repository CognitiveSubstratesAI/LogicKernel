# SURGE-S20 handoff (pl-termwalk.c, pl-flag.c, pl-copyterm.c class A)

Branch wip/surge-s20 off origin/main 6ef672048. Edit-only: nothing was run. Piece 1 (code + manifest + docs) is committed
(9fa27f0c4). PIECE 2 (the test file) is NOT written into test/: the agent hit the context cap first. The next agent writes
test/core_lang/test_termwalk_flag_copy_class_a_swipl.jl (name free), from the plan below (model: PORT-Q8's
test/core_text/test_write_class_a_swipl.jl and test/db/test_flag_swipl.jl; header `# ORIGINAL:` and `# TERM TYPES PER CHUNK: ALL`).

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

## PIECE 2 PLAN (the test file, ~200 lines; the agent had written it in full and lost it at the cap)
Includes: `test/term_under_test.jl` and `test/core_lang/rules_common.jl` (gives `_R`, `_rs`, `_rg`, `_rv`, `_rf`, `_rdb`).
Engine helper `_s20_engine(vs)`: `db=_rdb(Tuple{_R,Union{Nothing,_R}}[])`, `ld=db.ld`, `PL_open_foreign_frame(ld)`, `t=PL_new_term_refs(ld,n)`,
one `pvm=LK.PutVarMap()`, `putSlotValue!(ld, t+i, v, pvm)`. Position helper: `k,w,_ = LK._deref_loc(ld, -(t+1))`, `LK.valPtr(w)` = the functor cell.
1. `initCellAgendaLR0!` (no engine): `cell_agendaLR(0,0,0,0,NTuple{4,Int}[])`; init(2,10,20,1), next == (true,11,21); push(1,50,60,1) -> stack length 1;
   LR0 -> stack empty, size 0, next == (false,0,0); push(2,30,40,1) pushes nothing; next (31,41), (32,42), then (false,0,0). Hand-written (nextTermAgendaLR on size 0 and empty stack).
2. `nextCellAgenda!`: X shared var (`_rv(1)`) and `f(X, a, g(b))`; `cell_agenda(0,0,NTuple{2,Int}[])`, `initCellAgenda!(a,3,q+1)`; each answer == `LK._deref_loc(ld, q+i)`
   (kinds DU_CELL, DU_WORD atom, DU_WORD compound); then `(0x00, UInt64(0), 0)` twice; after `PL_unify_atom(ld, t, _rs("c"))` arg 1 is DU_WORD; pushWorkCellAgenda order.
3. LRS: left f(a,g(b)), right f(c,g(d)), h(a,b,c); `a = LK.initCellAgendaLRS(ld, ql, qr, pop, :outer)`: work.left/right, arg 0, arity 2, data, `a.pop === pop`, empty stack;
   `pushWorkCellAgendaLRS!(ld, a, qgl, qgr, :inner)`: stack length 1 holding the old work, arity 1; push with h: arity 3 (arity is the LEFT functor's); no pop call from init or push.
4. `current_flag/1` against swipl: program cases cf01-cf10 run by the driver of test/db/test_flag_swipl.jl (`_FG_DRIVER`, `_fg_enc`, `_fg_query`, `_fg_kernel` copied with an `_s20` prefix),
   answers compared as a SET (swipl answers in hash order: cf04 gives cf_b before cf_a). Goals (each wrapped `catch((G), error(E,_), R = raised(E))`):
   cf01 `set_flag(cf_k1,1), current_flag(cf_k1), R = yes`; cf02 `current_flag(cf_nokey), R = yes`; cf03 `get_flag(cf_k3,_), current_flag(cf_k3), R = yes`;
   cf04 `set_flag(cf_a,1), set_flag(cf_b,2), current_flag(K), ( K == cf_a ; K == cf_b ), R = K`; cf05 `set_flag(cf_f(1,2),1), current_flag(K), K = cf_f(_,_), R = K`;
   cf06 `set_flag(7,x), current_flag(K), K == 7, R = K`; cf07 `current_flag(1.5), R = x`; cf08 `( current_flag(K), K == cf_a -> R = K ; R = none )`;
   cf09 `set_flag(cf_g(x),1), current_flag(cf_g(y)), R = yes`; cf10 `current_flag(K), K == cf_a, R = K`.
   PINS (swipl 10.1.20, probed 2026-12-06, `swipl -q` with the driver; the name codes of `t_cf01` are `[116,95,99,102,48,49]`):
   `ok`; cf01 `...(a[121,101,115])`; cf02 (no answer, the bare name `t_cf02`); cf03 yes; cf04 `a[99,102,95,98]` then `a[99,102,95,97]`; cf05 `c[99,102,95,102]/2(V0,V1)`;
   cf06 `i7`; cf07 `c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[107,101,121],f1.5))`; cf08 `a[99,102,95,97]`; cf09 yes; cf10 `a[99,102,95,97]`.
   Re-probe with the driver if in doubt (a scratch file `cases.pl` of the ten clauses, `swipl -q drv.pl`).
   LK-ONLY testset: program `t_set` (4 flags), `t_all(K) :- current_flag(K).` gives 4 distinct answers in creation order; `t_none` (`\+ current_flag(cfa_none)`) leaves the table at 4;
   `t_cut` (`current_flag(K), !`) one answer; `t_add` (set_flag inside the enumeration) leaves 5 flags.
   Registration testset: `LK.foreigns` entry names (`e.predicate_name`): `current_flag` directly after `garbage_collect_clauses`, `e.function_ === LK.pl_current_flag`, `PL_FA_NONDETERMINISTIC` set.

## First-run risks
- `pl_current_flag` iterates `values(gd.flags_table)` per redo (O(n^2) over an enumeration; flags are few). It relies on the Dict only growing.
- `current_flag` enters the FRG dispatch trees (`_fcall_ndet`) and `_extension_sigs`: a check of the tree build is needed (compile time of the tree is per entry).
- `initCellAgendaLRS` reads `ld.functors` / `ld.gstack` on an UNTYPED `ld` (pl-termwalk.jl is included before pl-global.jl): JET/inference rows are typed `PL_local_data{T}` in the manifest.
- Manifest rows for the LRS functions use `typeof(identity)` as the pop type and `Int` data; the manifest is the only place those types are fixed.
- test_r2_status / docs/r2_upstream.tsv: the `current_flag/1` row (docs/r2_upstream.tsv:433) was NOT touched; `tools/port_check.jl --write-inventory` regenerates the inventory.
- No struct of an existing type changed (new types only): no daemon restart needed.

## Gate order left
fmt, check, the new test on all three term types, test_type_discipline, `tools/pkgtest_way.sh <file>` (one at a time), pubscan `bash ~/backups/lk-tools/pubscan.sh origin/main..HEAD x` must read 0/0/0 (not yet run), port_check --write-inventory.
