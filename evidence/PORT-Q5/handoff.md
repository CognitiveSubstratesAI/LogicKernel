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

# PORT-Q5b (second piece, src/pl-fli.c class A; edit-only, nothing was run)

Branch wip/port-q5 on 627fa5b17; upstream pl-fli.c at the pin 18168e62 (read with `git show 18168e62:src/pl-fli.c`;
the checkout in ~/dev-zone/swipl-devel is at another commit, line numbers differ).

## Step 0: already under another name
None of the 13 requested names had a definition or a `# PORT: pl-fli` marker (`git grep` over src, no
PORT_NAME_MAP.tsv in this worktree). Related, not the same: `PL_get_pointer_ex` (src/pl-error.jl, body of
PL_get_pointer), `utf8_strlen` (src/os/pl-utf8.jl), `lookupBlob`/`atomSymbol` (the atom table and symbol store the
new atom functions use). Not defined (not asked): PL_get_pointer, PL_put_pointer, PL_new_atom.

## Ported (src/pl-fli.jl; 14 functions + 1 helper; commit 2ebb13088)
PL_get_head, PL_get_tail (after PL_get_list: `_slot_from_cell!` on the cell of arg 1 / 2), PL_get_atom_nchars
(returns `(length, name bytes)` or `nothing`; flag test `PL_BLOB_TEXT` as upstream), PL_new_atom_nchars (byte vector of
ISO Latin-1 text, `len == -1` for `(size_t)-1`, `lookupAtom` then the symbol), the helper `_text_atom_symbol!` (ORIGINAL:
the symbol of a text atom made by a C-style call), PL_atom_index (`indexAtom(_atom_word!(ld, a))`), PL_atom_from_index
(`fetchAtomArray`, then the recorded symbol; `nothing` for a non-text atom with none), PL_unify_pointer
(`unify_int64_ex(t, ptr, false)`; a pointer is an Int as in PL_get_pointer_ex), PL_cvt_o_address (ld, address, p),
PL_module_name (`m.atom`), _PL_cons_small_int (returns the tagged `word`, 0 past the tag range), PL_utf8_strlen
(`utf8_strlen(s, 1, len)`), PL_cvt_encoding + PL_cvt_set_encoding (state `sp_encoding`, a module-level `Ref{Int}`,
process-wide as upstream's `static int`), PL_foreign_context_predicate (`isCurrentProcedure(def.functor_name, def.arity,
_query_gd(ld).modules[def.module_])`; `nothing` when `h.predicate` is `nothing`).
New constants in src/SWI-Prolog.jl: REP_ISO_LATIN_1 (0), REP_MB (0x00200000). Manifest rows: test/static_analysis_manifest.jl
(after PL_get_list; PL_foreign_context_predicate after PL_foreign_context_address). docs/architecture.md pl-fli row extended.
Tests: test/foreign/test_fli_class_a_swipl.jl, five new testsets (list head/tail, atom nchars/new/index/from_index,
pointer unify, small int + utf8 length + encoding, module name + context predicate).

## Left for the next piece
PL_call (callProlog), PL_dispatch_hook, PL_new_blob, PL_print_message, PL_warningX, _PL_get_xpce_reference,
_PL_put_xpce_reference_a/_i, _PL_unregister_keys, cleanupInitialiseHooks. Skipped this step: the list above by the
brief; PL_get_pointer/PL_put_pointer/PL_new_atom are the obvious neighbours still undefined.

## Risks for the first Julia run
1. docs/port_inventory.md is NOT hand-edited: run `julia --project=. tools/port_check.jl --write-inventory` and the
   r2_status generator on the first Julia run (marker and DIVERGES counts both moved: PORT-Q5 +15, PORT-Q5b +14).
2. `PL_get_atom_nchars` on `_rs("é")`: expects the canonical one-byte ISO Latin-1 text (0xE9, length 1) from `textToAtom`;
   if the atom comes back wide (`ucs_atom`), the length is in bytes of `pl_wchar_t` and the test row must read it so.
3. `PL_atom_from_index(ld, 1)`: assumes built-in atom 1 has a recorded symbol (`registerBuiltinAtomSymbols!`) and that
   `_atom_word!` of that symbol gives index 1 back; a reserved-symbol atom 1 would still map to itself.
4. `PL_new_atom_nchars` makes the symbol from the Latin-1 text with `Symbol(join(Char(b) ...))`; a text with a NUL byte
   gives a symbol holding `\0` (the `AtomNotRepresentableError` rule of `_atom_value` is for atoms read from words).
5. `PL_unify_pointer(ld, t+4, 42)` on a float expects false with no error (`unify_int64_ex(..., false)` value branch);
   JET may flag `PL_foreign_context_predicate`'s `Union{Nothing,Procedure}` return if `isCurrentProcedure`'s type differs.
6. `PL_cvt_encoding() == REP_UTF8` is asserted at the start of its testset: another test file that sets the state and
   does not restore it would break it (none does; the setter is new).
7. The manifest row for `_text_atom_symbol!` uses `Tuple{LD, UInt64}` (`word` is UInt64).

## First-run command order
As PORT-Q5 (above): tools/warm.sh fmt; check; warm.sh file test/foreign/test_fli_class_a_swipl.jl on the three term types;
test/test_type_discipline.jl; test_static_analysis.jl; port_check --write-inventory; tools/pkgtest_way.sh on the test file.
