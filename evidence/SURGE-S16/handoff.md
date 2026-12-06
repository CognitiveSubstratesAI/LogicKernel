# SURGE-S16 handoff (src/pl-pro.c class A, 8 queue rows)

Branch wip/surge-s16 off origin/main 6ef672048. Edit-only: nothing was run.

## Ported (src/pl-pro.jl, before `PL_predicates_from_pro`)
- `setAccessLevel(ld, accept::Int)::Int` (returns the old level), `getAccessLevelMask(ld, a, val::Ref{Int})::Bool`, `accessLevel(ld)`
  (the atom, `nothing` for NULL_ATOM): ld is an argument (DIVERGES lines in the file). They were reachable before only as `setAccessLevel!`
  (src/pl-global.jl) and an inlined mask in `setAccessLevelFromAtom`; those are unchanged.
- `trap_gdb()` and `'$trap_gdb'/0` (`pl_trap_gdb0_va`, registered in `PL_predicates_from_pro`).
- `is_ht_capacity(arity::Int)::Bool` (upstream compiles it under O_DEBUG; its caller `check_data` is not ported), `llvm_dummy()` (0).
- File header: LEFT OUT list no longer names `'$trap_gdb'/0`; "Since SURGE-S16" line added. docs/architecture.md pl-pro row extended.
- Manifest rows (block after `raise_halt_exception`): `trap_gdb`, `is_ht_capacity`, `llvm_dummy` are `true` (no allocation); the rest `false`.

## Already exists (not ported again)
- `$call_no_catch/1` (`call_no_catch`): on wip/r2-demand (ca58e7958, "ADDED: '$call_no_catch'/1 ... R2-DEMAND"); also UPSTREAM-marked at 7483ef103
  (wip/ar1-pin2, wip/b1-preds, ...). Not on main: main's src/pl-pro.jl still lists it as LEFT OUT.
- `$can_yield/0` (`can_yield`): on wip/thr-k1 (6893116f5) and wip/arlim-fix, wip/measure-* (b1b325362); needs `PL_can_yield` of src/pl-wam.jl (the TH1 VM piece),
  which main does not have; the r2_owners row `pred:$can_yield/0` (DBG1) is removed by those commits, so it stays on main.
  When those branches land the "LEFT OUT" line of pl-pro.jl's header (still naming both) needs its edit; the merge will conflict on the same header lines I changed.

## Blocked
None.

## Test: test/core_lang/test_pro_class_a_swipl.jl
`# TERM TYPES PER CHUNK: ALL`. swipl 10.1.20 answers (probed 2026-12-06): `'$trap_gdb'` true; flag `access_level` user -> system after set; `foo` ->
`domain_error(access_level, foo)`. The rest is hand-written from the C (header names the lines). The file name was free on main and on the wip/port-q* branches.

## First-run risks
- `getAccessLevelMask(ld, a, val)`: `a::T` with `ld::PL_local_data{T}`; the test passes `_rs(:user)` of the `_R` type, as `setAccessLevelFromAtom`'s caller does.
- The `'$trap_gdb'/0` row calls it through `_rcall` on the booted `_RDB()`; if `_rcall` renders the goal `'$trap_gdb'` differently it only checks
  "no exception, one answer, deterministic".
- The registered entry adds a predicate: any test that counts the pro table's entries (none found by grep) or `docs/r2_upstream.tsv`/`r2_status`
  (generated; `$trap_gdb/0` is a row at line 308, status regenerated with `tools/port_check.jl --write-inventory`) needs the regeneration.
- No struct changed: no daemon restart. Manifest `T` is the term type of its block (the rows sit inside the block whose neighbours use `LK.control_t{T}`).
- Test default level: `_RDB()` starts at `user` (pl-global.jl:1079); every row restores the saved level.

## First-run command order
tools/warm.sh fmt; tools/warm.sh check; tools/warm.sh file test/core_lang/test_pro_class_a_swipl.jl on the three term types;
test/test_type_discipline.jl; port_check --write-inventory; tools/pkgtest_way.sh test/core_lang/test_pro_class_a_swipl.jl.

REGISTER: none.
