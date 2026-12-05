# SURGE-S5 handoff (src/pl-modul.c class A, 10 queue rows)

Branch wip/surge-s5 off origin/main 6ef672048. Edit-only: nothing was run.

## Ported
- `empty_module` (src/pl-modul.jl, after `unallocModule`): `empty_module(gd, ld, key::UInt64, value::Int)`, `value` = the module's index in
  `gd.modules` (upstream: `val2ptr(value)`), calls `unallocModule`. DIVERGES: upstream is the table's `free_symbol` hook run by
  `cleanupModules` at halt; `module_table` has no hook field, so the database and local data are arguments.
- Manifest row `(LK.empty_module, Tuple{GD, LD, UInt64, Int}, false)` after the `unallocModule` row; docs/architecture.md pl-modul row extended.

## Already exists (no second copy), on main under the PRED_IMPL-style Julia names (src/pl-modul.jl, markers `# PORT: pl-modul.c <c name> as <julia name>`)
- `$current_source_module` = `pl_current_source_module1_va`; `$set_source_module` = `pl_set_source_module1_va`
- `$current_typein_module` = `pl_current_typein_module1_va`; `$set_typein_module` = `pl_set_typein_module1_va`
- `$declare_module` = `pl_declare_module6_va`; `$destroy_module` = `pl_destroy_module1_va`
- `$import` = `pl_import2_va` (PRED_IMPL `import` at pl-modul.c:1812); `$undefined_export` = `pl_undefined_export2_va`
- all eight are entries of `PL_predicates_from_module`.

## Blocked on
- `pl_set_prolog_hook` (pl-modul.c:1134): the whole function is under `#ifdef O_PROLOG_HOOK`, and no build file at the pin defines that macro
  (`git grep O_PROLOG_HOOK 18168e629eab`: only the `#ifdef` sites in pl-comp.c, pl-ext.c, pl-incl.h, pl-modul.c, pl-modul.h), so upstream's
  default build does not contain it (its registration `set_prolog_hook/3` in pl-ext.c:158 is under the same macro; docs/r2_upstream.tsv:700
  classes it `other defined(O_PROLOG_HOOK)`). It would also need a `hook` field on `module_t` (struct change, daemon restart; src/pl-incl.jl:1020
  records the field as left out). Left for the dispatcher to rule: leave compiled out (recommended), or add the field and port.

## Test
test/core_lang/test_modul_class_a_swipl.jl (TERM TYPES PER CHUNK: ALL, `_rdb` engine of rules_common.jl): `empty_module` on a made module in
five source/typein combinations, an unused key, the record staying in the table; and the eight registration rows read from
`PL_predicates_from_module` (arity, TRANSPARENT flag, not non-deterministic). Values are hand-written from the C (no goal reaches `empty_module`).

## Conflict note
wip/tag1-sq (0599bf819, unlanded, on gate/wip-tag1sq) REMOVES `unallocModule` (and the manifest row) as halt-time-only code with an inventory
row naming `cleanupModules`, `unallocModuleSymbol`, `unallocModule` as halt cleanup that is not here. `empty_module` calls `unallocModule`: if that
commit lands first this commit needs `empty_module` to go too (or `unallocModule` to stay), and its inventory row to name `empty_module`.

## First-run risks
- the new file's `PL_extension` field reads (`predicate_name`, `arity`, `flags`) and `LK.PL_FA_TRANSPARENT` / `LK.PL_FA_NONDETERMINISTIC` names;
  `LK.MODULE_user`, `LK.isCurrentModule(gd.modules, name)`, `ld.modules_source/typein` as in test_module_path.jl.
- no struct changed (no daemon restart). Left for the gate: fmt, check, the file on three term types, test_type_discipline,
  port_check --write-inventory (pl-modul.c marker count), pkgtest_way.
