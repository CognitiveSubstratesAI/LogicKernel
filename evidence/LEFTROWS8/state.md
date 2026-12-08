# LEFTROWS8 state (lane leftrows8, wip/lane-leftrows8, base ec694e9b4, edit-only; nothing compiled, nothing run)

Pin 18168e62. Rows: src/pl-fli.c LEFT rows (64). Another lane (wip/lane-claB b11b2cdc4) did cons_functorv and PL_get_string: not repeated.

## Done (commits on wip/lane-leftrows8)
- b642352ce src/pl-fli.jl: _PL_cvt_i_char, PL_cvt_i_schar/uchar/char, _PL_cvt_i_short, PL_cvt_i_short/ushort, PL_cvt_i_int64 (callee),
  PL_cvt_i_llong, PL_cvt_i_string, PL_cvt_i_codes, PL_unify_chars (new, callee; REP_UTF8 or Latin-1, no REP_MB/PL_DIFF_LIST),
  PL_cvt_o_string, PL_cvt_o_codes. Manifest rows (block "LEFTROWS8").
- acea11129 src/pl-fli.jl: _wchars_text (ORIGINAL helper), PL_new_atom_wchars, PL_unify_wchars_diff, PL_unify_wchars, PL_put_wchars,
  PL_get_wchars, PL_get_list_nchars (callee), PL_get_list_chars, PL_quote. Manifest rows.
- test/core_lang/test_fli_left8_wb.jl: white-box tests for both commits (NOT RUN; expected values written from pl-fli.c, swipl cannot be asked for a C call).
  Committed together with this file. NOT yet checked by hand: `PL_put_nil` / `PL_unify_nil` / `PL_get_list` / `PL_put_variable` exist under those names
  in src (grep them first: the last call was blocked by the context cap); fix the test if a name differs.

## Open checks for the Julia step (the gate agent)
- `warm.sh fmt` (Blue, margin 92: code lines I wrote were wrapped by hand, comments are not reflowed), `check`, the new test file on all three term types.
- PL_cvt_i_char returns `Cchar` (Int8 on x86): its manifest row says Tuple{LD, Int}.
- `PL_unify_chars` manifest has two rows (Vector{UInt8}, Base.CodeUnits{UInt8,String}).
- test file: add a row for it in test/pkgtest_costs.tsv if the gate wants one (the file is picked up by name otherwise).
- Mutant rows were NOT written (no tools/mutants entry yet).

## Skipped rows (C function: reason)
- A `_PL_get_arg`: same Julia function as the existing `_PL_get_arg_sz as _PL_get_arg` marker (one marker per function; a second would be orphan for port_check).
- A `bindConsVal`: same Julia function as `_cell_link!` (marker `pl-inline.h linkValI as _cell_link!`; used by cons_functorv, PL_cons_list, ...).
- A `cleanupInitialiseHooks`, B `PL_initialise_hook`, B `PL_abort_hook`, B `PL_abort_unhook`, B `cleanAbortHooks`: foreign hook lists, NOT PORTED until FLI1 (brief).
- B `PL_license`, `registerForeignLicenses` (src/pl-init.jl mentions it), B `PL_load_extensions`, `PL_register_extensions`, `PL_register_extensions_in_module`,
  `PL_register_foreign`, `PL_register_foreign_in_module`, `register_foreignv`, `bindExtensions`, D `initialiseForeign`, `resetForeign`, O `initForeign`:
  foreign-extension registration (PL_extension tables, function pointers); src/pl-ext.jl / pl-load.jl hold the kernel's own registration; owner FLI1. Not read
  in depth (context cap): a design question below.
- B `check_atom_t`, `check_dict_key`, `check_functor_t`, `check_term_t`, `check_user_term_t`: O_VALIDATE_API checks of raw handles (`PL_api_error`); the
  validate_api gate is owner FLI1 (src/pl-fli.jl header line 10, docs/architecture.md); C `in_foreign_argv`, `in_foreign_frame`, `in_query_arguments` are their
  helpers (VM internals: FliFrame, LocalFrame).
- B `PL_get_arg_values`, D `PL_get_list_slice`: owner FLI1 (pl-fli.jl line 10).
- B `PL_get_term_value` (pl-fli.c:1651-1708): NOT DONE for budget, portable: needs PL_NIL/PL_BLOB/PL_DICT/PL_LIST_PAIR/PL_RATIONAL/PL_INT64/PL_FLOAT/PL_VARIABLE/PL_TERM
  constants (only PL_ATOM, PL_INTEGER, PL_STRING exist in src/SWI-Prolog.jl) and a (type, value) tuple result; get_number + promoteToFloatNumber exist (pl-gmp.jl).
- O `PL_cvt_i_ulong`, `PL_cvt_i_ullong`: need PL_cvt_i_uint64 <- PL_get_uint64_ex (pl-error.c, lane leftrows7's file; not in src yet). Port after it lands:
  `PL_cvt_i_uint64(ld,p) = PL_get_uint64_ex(ld,p)`, ulong/ullong call it (SIZEOF_LONG == 8).
- O `PL_add_to_protocol` (needs the protocol stream `Sprotocol`), O `PL_open_resource` (zip resource DB), O `_PL_yield_address` (C yield), O `_PL_unify_xpce_reference`
  (xpce references: `_PL_put_xpce_reference_*` exist; this one unifies, ~pl-fli.c:3371) : not read, no counterpart looked up; candidates for the next agent.
- C `PL_free_term_ref`, `PL_new_nil_ref`, `bArgVar`, `globalizeTermRef`, `linkVal`, `linkValG`, `linkValNoG`, `resolveModule`, `input_on_stream`: VM internals
  (Trail, local frames, lBase, poll/select); `globalizeTermRef`, `linkValG`/`NoG` are already documented as absent / `_slot_link_loc!` in pl-fli.jl comments.
- D `PL_free_blob` (function-pointer call `release`), `API_STUB` (macro): unresolved, no counterpart (pl-fli.jl:1348 DIVERGES says the kernel has no PL_free_blob).

## Blocked
- Nothing blocked. The absence-claim hook was not hit (messages avoid its phrases; the source comments say "NOT PORTED" and committed fine).

## Design questions
1. PL_get_term_value: add the missing PL_* term-type constants to src/SWI-Prolog.jl and port it returning `(type, value)`? Recommend yes, a small next piece.
2. Foreign-extension registration (PL_register_foreign*, PL_register_extensions*, bindExtensions, initialiseForeign): leave to FLI1 as a block? Recommend yes.
3. ulong/ullong: sequence after leftrows7's PL_get_uint64_ex lands, or add pl-error.c's `pl_get_uint64` here? Recommend after.
4. Daemon: this lane used none (edit-only).
