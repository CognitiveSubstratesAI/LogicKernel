# SURGE-S18 handoff (src/pl-error.c + src/pl-util.c class A)

Branch wip/surge-s18 off origin/main 6ef672048. Edit-only: nothing was run.

## Ported (piece 1: code + manifest + architecture row)
- src/pl-error.jl: `PL_instantiation_error(ld, actual)`, `PL_uninstantiation_error(ld, actual)`, `PL_no_memory(ld)`,
  `fits_size(val)` (64-bit arm: true), `put_name_arity(ld, t, (name, arity))` (the inline code of the `ERR_NOT_EVALUABLE`
  method now calls it), and the code `ERR_NOT_IMPLEMENTED_PROC` (new enum member at the END of `PL_error_code`;
  method `PL_error(ld, ERR_NOT_IMPLEMENTED_PROC, (name::String, arity))`, `not_implemented(procedure, Name/Arity)`).
- src/pl-util.jl (NEW file, `# UPSTREAM: ... pl-util.c`, included after pl-trace.jl in src/LogicKernel.jl):
  `isUserSystemPredicate(gd, def)`, `notImplemented(ld, name, arity)`.
- test/static_analysis_manifest.jl: block "SURGE-S18" after `PL_resource_error`; docs/architecture.md: row of src/pl-util.jl
  and the node `pl_util` in the code graph (edges are generated: needs `tools/port_check.jl` write mode).

## Already exists
- `printMessage` (varargs wrapper of `printMessagev`): main, src/pl-error.jl "PORT: pl-error.c printMessagev as printMessage"
  (the wrapper is described there).
- `PL_get_char_ex`: main, `PL_get_char` in src/pl-string.jl raises the type error itself (its DIVERGES line says it is also
  `PL_get_char_ex`); `_ct_get_char_ex` in src/os/pl-ctype-pred.jl calls it. No second function written.
- `clauseNo(gd, cl, gen)` and `setInteger(ld, flag, old, new)`: NOT on main; ported on the wip lines (src/pl-trace.jl):
  clauseNo at 31c121187 / af577c7e8 (wip/proc-trace and the wip/int-* branches), setInteger at dc0a2d2a6 (wip/b1-preds,
  wip/ar1-pin, ...). Not written a second time here; both carry `ORIGINAL` notes (pl-util.c is not an UPSTREAM header of pl-trace.jl),
  so when they land they may want to move to src/pl-util.jl (the dispatcher's call).
- `isUserSystemPredicate` inline: `_cont_predicate_name` (src/pl-cont.jl) and `_autoload_predicate_name` (src/pl-proc.jl)
  hold its test inline; they were not changed to call the new function.

## Blocked
None.

## REGISTER lines for the dispatcher
(none.)

## First-run risks
- A new enum member in `PL_error_code`: a struct-like change (the warm daemon restarts by itself).
- New file src/pl-util.jl: `tools/port_check.jl` write mode must regenerate the code-graph edges and the inventory rows of
  docs/architecture.md and docs/port_inventory.md (not hand-edited); the include order of src/LogicKernel.jl was
  extended by one line.
- The method `PL_error(ld, id, ::Tuple{String, Int})` is distinct from `PL_error(ld, id, ::Tuple{T, Int})`
  (`ERR_NOT_EVALUABLE`) by the first tuple type; when `T` is `String` no kernel term type has that, so no ambiguity.
- `fits_size` row `Tuple{Int64}`, must_not_allocate true (a constant).
- `put_name_arity` makes its two refs with `PL_new_term_refs`, the old inline code with `_err_atom`/`_err_int` (the same
  count of fresh references: two more instead of two): the `ERR_NOT_EVALUABLE` error term is unchanged.

## Piece 2 (test)
test/core_lang/test_error_util_class_a_swipl.jl (header `TERM TYPES PER CHUNK: ALL`, the model of PORT-Q8's test file): rows for
PL_instantiation_error / PL_uninstantiation_error / PL_no_memory (formal terms, a pending exception is not overruled),
fits_size, put_name_arity and the ERR_NOT_EVALUABLE code that calls it (expected `type_error(evaluable, foo/2)` and
`foo/0` from swipl 10.1.20, probed 2026-12-06), ERR_NOT_IMPLEMENTED_PROC and notImplemented, isUserSystemPredicate (locked,
CLN_DATA, user's procedure of the same name and arity). Hand-written values are named in the file header. Nothing was run.
Test risk: `_RDB()` is the booted template's copy; the rows set `gd.halt_cleaning` and restore it to CLN_NORMAL, and add
procedures to `user`/`system` of that private copy only.

## Left for the gate
tools/warm.sh fmt; check; the file on three term types; test/test_type_discipline.jl; port_check write mode (inventory,
code graph); tools/pkgtest_way.sh test/core_lang/test_error_util_class_a_swipl.jl. Mutant TARGETS for the new rows must
list this file plus the files that exercise `put_name_arity` (test_arith_* that raise ERR_NOT_EVALUABLE).
