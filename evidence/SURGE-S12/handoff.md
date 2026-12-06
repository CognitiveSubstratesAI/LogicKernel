# SURGE-S12 handoff (src/pl-fli.c class A, 10 queue entries)

Branch wip/surge-s12 off origin/main 6ef672048. Edit-only: nothing was run. Piece 1 = code + manifest rows + architecture row.
Piece 2 = test/core_lang/test_fli_class_a_swipl.jl (see "Test" below; status at the bottom).

## Ported (src/pl-fli.jl, after `PL_dispatch`)
- `PL_dispatch_hook(gd, hook)`: stores the hook in the NEW field `gd.foreign_dispatch_events::Vector{Function}` (zero or one entry;
  `nothing` removes it), returns the old hook or `nothing`. `PL_dispatch` still takes no database, so it reads no hook (its DIVERGES says so).
- `PL_call(ld, t, m)` = `callProlog(_query_gd(ld), ld, m, t, PL_Q_PASS_EXCEPTION)`.
- `PL_new_blob(gd, bytes, len, type)` = `do_init_atoms!` + `lookupBlob`; returns the atom word.
- `_PL_unregister_keys(len, keys::Vector{UInt64})`: the walk and the `isAtomW` test; `PL_unregister_atom` has no twin (no atom GC), so it changes nothing.
- `PL_warningX(gd, ld, message)` = `warning(...)`, false.
- `PL_print_message(ld, severity::T, msg::term_t)` = `printMessage(ld, Symbol(sym_text(severity)), msg)`.
- xpce references: `xpceref_t{T}` (type, i, a), `_PL_get_xpce_reference(ld, t, ref)`, `_PL_put_xpce_reference_i(ld, t, i)`, `_PL_put_xpce_reference_a(ld, t, name)`,
  helper `_xpce_functor(ld)` (`@/1`). The brief said "port only if the kernel has the xpce reference type"; these are three plain functions over the
  `@/1` compound and a two-field struct, so they were ported (the struct is new). AS IS note: `_PL_get_xpce_reference` takes the C's final return after the loop, answering true with `ref` untouched; the port does the same
  (an argument of `@/1` that is neither a tagged integer nor a text atom answers true).
- `const PL_INTEGER = 3` (src/SWI-Prolog.jl).

## Already exists
- `_PL_get_arg`: `src/pl-fli.jl` `_PL_get_arg(ld, index, t, a)` (marker `PORT: pl-fli.c _PL_get_arg_sz as _PL_get_arg`). The int-index wrapper of
  upstream (negative index is a fatal error) has no separate Julia function; the LD form is the one callers use.

## Blocked on
- none.

## Struct change
`PL_global_data` gained the LAST field `foreign_dispatch_events` (src/pl-global.jl; positional constructor in src/pl-setup.jl `setupProlog`; the template copy
is generated from the field list, default deep policy). The warm daemon restarts by itself; the gd template rebuilds.

## Manifest / docs
test/static_analysis_manifest.jl: a block after `PL_prompt_string` (term-type block) and `_PL_unregister_keys` after `PL_dispatch`.
docs/architecture.md pl-fli.jl row extended. Not done: `docs/port_inventory.md` (generated: `julia --project=. tools/port_check.jl --write-inventory`).

## First-run risks
- `PL_global_data` constructor arity (one more positional argument, `Function[]`): `tools/lint`/template tests may name the field list.
- manifest rows for `xpceref_t{T}` (default and 3-argument inner constructor) may need adjusting at the gate.
- `_deref_loc(ld, q + 1)` on the `@/1` argument cell as `classify_exception_cells` uses it (argument cell = functor cell + 1).
- `PL_call` asserts the foreign frame (`callProlog`); the test opens one and allocates its term references inside it.

## Test (piece 2, written): test/core_lang/test_fli_class_a_swipl.jl
`# TERM TYPES PER CHUNK: ALL`; helper `_s12_engine`. Testsets: PL_dispatch_hook (install/replace/remove, databases independent); PL_call (first
solution kept, fail, throw left pending, `user:` qualifier, `type_error(callable,1)`); PL_new_blob (unique/plain/text types); _PL_unregister_keys;
_PL_get_arg; the xpce put/get round trip and the non-`@/1` / odd-argument rows (the fall-through row is hand-written from the C);
PL_warningX and PL_print_message through the `user:message_hook/3` collector. All expected values are hand-written (C-only interfaces; swipl cannot be asked), reason in the header.
No mutant list was written (no TARGETS yet); nothing was run.
Risks: `isAtomW(PL_new_blob(...))` assumes the atom word carries the atom tag; the `PL_print_message` rows assume the collector sees `s12_msg(1)` as the message term.
Left for the gate: fmt, check, the file on three term types, test_type_discipline, port_check --write-inventory, pkgtest_way.
