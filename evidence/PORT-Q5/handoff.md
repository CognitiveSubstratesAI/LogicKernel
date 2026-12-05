# PORT-Q5 handoff (src/pl-fli.c class A, first 15)

Branch wip/port-q5 off origin/main 6ef672048. Edit-only: nothing was run.

## Ported (src/pl-fli.jl, inserted before PL_compare; PL_same_compound after it)
PL_cvt_i_bool, PL_cvt_i_int, PL_cvt_i_long, PL_cvt_i_int32, PL_cvt_i_uint32, PL_cvt_i_size_t, PL_cvt_i_float,
PL_cvt_i_single, PL_cvt_i_atom, PL_cvt_i_address, PL_cvt_o_int64, PL_cvt_o_float, PL_cvt_o_single, PL_cvt_o_atom,
PL_same_compound. Each calls the same reader/unifier upstream does (pl-fli.c:1233-1420, 1436 at the pin 18168e62).
Value-out convention as the file's other getters (`Union{Nothing,X}`); PL_cvt_o_* keep upstream's argument order
`(ld, c, p)`. PL_cvt_i_size_t returns a UInt64 (PL_get_size_ex(ld, p, UInt64)); PL_cvt_i_single a Float32.
Manifest rows: test/static_analysis_manifest.jl after PL_cvt_i_uint. docs/architecture.md pl-fli row extended.
Test: test/foreign/test_fli_class_a_swipl.jl (TERM TYPES: ALL — src/pl-fli.jl, src/pl-error.jl).

## Already ported under another name
- PL_cvt_i_uint (same name, MOD4); _PL_get_arg (as `_PL_get_arg_sz as _PL_get_arg`); bindConsVal (as `_cell_link!`,
  src/pl-fli.jl PL_cons_list); PL_dispatch (no-hook form, src/pl-fli.jl:1708; the hook form is the embedding step's).
- utf8_strlen exists in src/os/pl-utf8.jl (PL_utf8_strlen is a one-line wrapper left for the next step).
## Not done (next step)
PL_atom_index, PL_atom_from_index (indexAtom/fetchAtomArray in pl-atom.jl/pl-incl.jl: needs the atoms table of `ld`),
PL_call (callProlog in pl-wam.jl:1080), PL_cvt_set_encoding (sp_encoding state), PL_dispatch_hook,
PL_foreign_context_predicate, PL_get_atom_nchars, PL_get_head, PL_get_tail (PL_get_list is the model: pl-fli.jl:743),
PL_module_name, PL_new_atom_nchars, PL_new_blob, PL_print_message, PL_utf8_strlen, PL_warningX, _PL_cons_small_int,
_PL_get_xpce_reference, _PL_put_xpce_reference_a/_i, _PL_unregister_keys, cleanupInitialiseHooks.
(PL_cvt_o_address needs PL_unify_pointer, which has no definition yet.)

## First-run risks
- docs/port_inventory.md generated rows (pl-fli.c/pl-fli.jl markers 96 -> 111, the DIVERGES column +12, and the R2 status
  counts) need `julia --project=. tools/port_check.jl --write-inventory` (and r2_status) — not hand-edited.
- PL_same_compound test: value 12 is a second `f(x)`; if `putSlotValue!` shares equal ground compounds on alt_interned,
  `!PL_same_compound(t+5, t+12)` fails there: drop that assertion for that type, do not change the port.
- `_q5_formal` reads the ball with `lk_answer(ld, ld.exception_term)` as test_attvar_store.jl does; the unbound-culprit
  case (size_t on a variable) expects `instantiation_error` as PL_error's rule says.
- PL_cvt_i_single: `Float32(1e300)` is Inf32 (the C cast gives inf as well).

## First-run command order
tools/warm.sh fmt; tools/warm.sh check; tools/warm.sh file test/foreign/test_fli_class_a_swipl.jl on the three term types
(LOGICKERNEL_TERM=reference|alt|alt_interned); test/test_type_discipline.jl; the static-analysis manifest (JET via
test/test_static_analysis.jl); port_check --write-inventory; tools/pkgtest_way.sh test/foreign/test_fli_class_a_swipl.jl.
