# SURGE-S10 handoff (src/pl-read.c class A, 10 queue entries)

Branch wip/surge-s10 off origin/main 6ef672048. Edit-only: nothing was run.

## Ported (src/pl-read.jl, manifest rows in test/static_analysis_manifest.jl, comment SURGE-S10)
- `save_var_name(name, len, rd)`: the name's bytes copied to its own vector; `lookupVariable` calls it.
- `varInfo(tag, rd)`: the variable record a term-stack entry names (`tag` >= 0), else `nothing`; called by `readValHandle!`,
  `build_labeled_subterm`, `build_attvar` (the three inline `tv >= 0 ? var_from_index ...` tests).
- `clear_term_stack(rd)`: empties the stack (counters too). No caller yet: `free_read_data` is not in the kernel.
- `readValHandleConst!(term, rd)`: returns the entry's word and clears the entry; `build_attvar` calls it for the keys.
- `ensureSpaceForTermRefs(ld, n)` = `ensureLocalSpace(ld, n)`; NOT wired into `build_term` (the term references are slots and take no local-stack
  space; wiring would only grow the local stack).
- `unify_ptr_location(here, rd)`: `ptr_to_location` then `unify_location`; `makeErrorTerm` calls it.

## Already exists
- `truePrologFlagNoLD`: wip/port-q8, src/pl-write.jl (`# PORT: pl-write.c truePrologFlagNoLD`, `= truePrologFlag(ld, flag)`); pl-read.c's static is the
  same one-liner. Not written twice here: the reader always has `ld` and calls `truePrologFlag(rd.ld, ...)`. The only upstream caller in pl-read.c
  (`PLFLAG_DOT_IN_ATOM`, tokeniser) is the "no Prolog flags yet" DIVERGES at src/pl-read.jl `dot_in_atom`: a behaviour change, not this step's.
  If the inventory wants a pl-read.c marker, add the comment line when Q8 lands.

## Blocked on: atom GC (PL_register_atom / PL_unregister_atom, `read_data.locked`)
- `need_unlock`, `unlock`: set / release `rd->locked`, an atom lock; read_data has no `locked` field (its header says atom GC is not ported) and
  atoms are never collected here.
- `discard_pframe`: releases `compound.unlock` / `blob.unlock` atom locks of the frames left on a failed read; pframe has no unlock fields;
  the failure path `empty!(stack)` (src/pl-read.jl, complex_term `failed_rc`) is its whole effect.

## Test: test/core_text/test_read_class_a_swipl.jl (committed separately)
Hand-written values (no Prolog goal reaches these helpers; the comment in the header says so). Rows: save_var_name copy, varInfo + lookupVariable
(records, counts, `_` always new), clear_term_stack, readValHandleConst!, ensureSpaceForTermRefs, unify_ptr_location against
`unify_location(ptr_to_location(..))` and inside makeErrorTerm.

## First-run risks
- the test builds read data via `LK.init_read_data(db.gd, db.ld, Sopen_string(...))` on the `_rdb` engine: no earlier test does; `_rb.base` is set by hand.
- `varInfo` returns `Union{Nothing, variable}`: JET/AllocCheck may flag the hot `readValHandle!` (manifest flag false).
- `readValHandleConst!` no longer asserts the entry is a value (upstream asserts `isConst` in debug only).
- no struct changed: no daemon restart.
- docs/port_inventory.md rows need `julia --project=. tools/port_check.jl --write-inventory`; docs/architecture.md pl-read row mentions nothing that changes.
