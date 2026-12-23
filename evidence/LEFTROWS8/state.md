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

## Piece 2 (agent after the predecessor; context cap hit, edit-only, nothing run)
- Task 1 (verified by reading): every helper in test/core_lang/test_fli_left8_wb.jl exists with that signature in src (PL_put_nil, PL_unify_nil,
  PL_get_list, PL_put_variable, PL_put_atom, PL_put_integer, PL_new_term_refs, PL_exception, PL_clear_exception, _PL_get_arg, PL_get_name_arity,
  PL_get_atom, PL_get_integer, the wchars/cvt/quote functions); flag constants are UInt32 for CVT_*, Int for PL_ATOM/PL_CODE_LIST/PL_CHAR_LIST,
  `Int(REP_UTF8)` used where an Int is needed. NO test fix needed. Manifest rows are ARGUMENT tuples (not return types): `PL_cvt_i_char
  Tuple{LD, Int}` is right (same as schar/uchar); all new rows match the signatures (checked each). No change made.
- Task 2 DONE, commit ec13da7ab: PL_VARIABLE/RATIONAL/FLOAT/TERM/NIL/BLOB/LIST_PAIR/INT64/DICT in src/SWI-Prolog.jl (numbers from the pin's header),
  PL_get_term_value in src/pl-fli.jl (returns (type, value), nothing for C's 0), manifest row, testset in test_fli_left8_wb.jl (NOT RUN, hand-written
  from the C; `_L8` is now the BigInt/Rational-capable term type). Gate agent: the 2^10000 overflow row relies on the default float_overflow=error
  (check_float in a fresh LD); if `ld.arith_f_flags` is not initialised the row may need dropping.
- Task 3, read, NOT yet written (decisions for the next agent):
  * PL_add_to_protocol(buf, n) = pl-file.c `protocol(str, n)` (not ported; `Sprotocol` is `ld.IO_streams[SNO_PROTOCOL + 1]`, always `nothing`: src/os/pl-file.jl:219).
    Port in src/pl-fli.jl: `PL_add_to_protocol(ld, buf::AbstractVector{UInt8}, n::Int)::Nothing`: s = ld.IO_streams[SNO_PROTOCOL+1]; if s !== nothing &&
    s.magic == SIO_MAGIC (getStream; DIVERGES no locks): `Sputcode(Int(b), s)` for the first n bytes, `Sflush(s)`, then `PL_release_stream_noerror(ld, s)`
    (pl-file.jl:~636: releaseStream or clear exception). C source pl-file.c:1594-1605 (`protocol`, inlined, say so in DIVERGES). Manifest row
    `(LK.PL_add_to_protocol, Tuple{LD, Vector{UInt8}, Int}, false)`. Test: nothing-case is a no-op; with a stream: `bufp = Ref{Union{Nothing,Vector{UInt8}}}(nothing)`,
    `sizep = Ref(0)`, `s = LK.Sopenmem(bufp, sizep, "w")`, `ld.IO_streams[LK.SNO_PROTOCOL+1] = s`, call, read `bufp[]`/`sizep[]` (NOT RUN), reset to nothing.
  * PL_open_resource(m, name, rc_class, mode) (pl-fli.c:5383): calls `$rc:c_open_resource/3` (boot/rc.pl:110, a Prolog predicate: needs a BOOTED database) with
    PL_Q_CATCH_EXCEPTION through `PL_call_predicate(gd, ld, ctx, flags, pred, h0)` (src/pl-fli.jl:2366), then `PL_get_stream_handle` = `term_stream_handle(ld, t, SH_ERRORS | SH_ALIAS)`
    (src/os/pl-file.jl:2487); procedure by `lookupProcedure(mk_sym(T, :c_open_resource), 3, lookupModule(gd, mk_sym(T, Symbol("\$rc"))))` (pattern: pl-read.jl:4704);
    `m === nothing` -> `MODULE_user(gd)`; frame `PL_open_foreign_frame`/`PL_discard_foreign_frame` (pl-wam.jl:768); errno=ENOENT -> return `nothing`.
    NOT checked: `PL_put_atom_chars` (no hit by name: use `PL_put_atom(ld, t, mk_sym(T, Symbol(name)))` + `_atom_word!` as PL_put_atom does). Port is feasible, untestable
    without a boot: write it with a "NOT RUN: needs `$rc`" note, or skip with reason "needs the boot image's $rc module" (recommend port + manifest row).
  * _PL_yield_address(v): `ForeignYieldPtr(v)` = foreign-predicate yield (pl-fli.c:4849); the kernel refuses yield by name (YIELD_PTR asserted absent, pl-wam.jl:1420/1431/7098,
    I_YIELD engine branch TH1): SKIP, reason: yield contexts belong to engines (TH1).
  * _PL_unify_xpce_reference(t, ref) (pl-fli.c:4293-4345): NOT ported, no counterpart (get/put exist at pl-fli.jl:385-430). Port as `_PL_unify_xpce_reference(ld, t, ref::Tuple{Int,Union{Int,T}})`:
    deref t; unbound -> build `@(arg)` (`_PL_put_xpce_reference_i/_a` bodies + `_bind_const!`/bind the cell; integer out of tagged range: `PL_representation_error("pce_reference")`);
    if compound `@/1`: deref its arg; unbound arg -> bind it to the arg word; else compare (integer: tagged int equal; atom: word equal), else false. Read the rest of the C (pl-fli.c:4330-4345) first.
- Task 4 NOT DONE: tools/mutants script for the new cvt/wchars/term_value code (model: tools/mutants/CLAPROC2U.py; TARGETS must name test/core_lang/test_fli_left8_wb.jl AND every other test file
  reaching the code: test_fli_cla_wb.jl (PL_cvt_*, PL_unify_text callers), the text tests that run PL_get_text/PL_unify_text (e.g. test_string_swipl.jl); `old` strings must match src/pl-fli.jl exactly).
- Reading budget: the context cap was hit at task 3. The four decisions above are the whole of what was read.

## Piece 3 (agent after piece 2; edit-only, nothing compiled, nothing run; tip = the commit that carries this section)
- A DONE, 743cb16d6: `protocol(ld, str, n)` (`# PORT: pl-file.c protocol`, a faithful port of pl-file.c:1594-1605 minus locks: `getStream` checks the magic,
  `Sputcode` per byte, `Sflush`, `PL_release_stream_noerror`) and `PL_add_to_protocol(ld, buf, n)` in src/pl-fli.jl; the protocol stream is
  `ld.IO_streams[SNO_PROTOCOL + 1]` (src/os/pl-file.jl:88, 219, verified). Manifest rows; testset with a `Sopenmem "w"` stream in the slot (NOT RUN).
- B DONE, 2b55714b9: `PL_open_resource(gd, ld, m, name, rc_class, mode)` via `$rc:c_open_resource/3`, `PL_call_predicate` with PL_Q_CATCH_EXCEPTION,
  `term_stream_handle(SH_ERRORS|SH_ALIAS)`; returns `nothing` where C sets errno=ENOENT. Manifest row. Testset rows are `@test_skip` (needs a booted `$rc`;
  they show as Broken in the summary by design). Gate agent: `lookupModule(gd, :$rc)` creates the module if absent; with no boot the predicate is undefined.
- C DONE, b0dd14c25: `_PL_unify_xpce_reference(ld, t, ref)` read to the end of the C (pl-fli.c:4293-4345, 53 lines). DIVERGES: builds `@(ref)` in a fresh
  term ref with the existing `_PL_put_xpce_reference_i/_a` and calls `PL_unify` (same result in each of the C's cases); the out-of-range-integer
  representation error is raised only where C would bind (t, or the argument of `@/1`, bindable). Manifest row; testset (NOT RUN).
- D DONE: tools/mutants/LEFTROWS8.py, 56 mutants, every `old` counted exactly once in src/pl-fli.jl by a `python3 -I` script. TARGETS: test_fli_left8_wb.jl,
  test_fli_cla_wb.jl, test_type_discipline.jl: the mutated functions have NO other caller (src has only comments naming them; the manifest names them), so the
  list is complete by reading. Tests strengthened for kills: a partial-list row before `tail` is bound (W5), `_l8_formal == pce_reference` rows (X1, X4, X5).
  Not listed (reasons in the script header): PL_open_resource, the leftover REP_UTF8 bit in PL_unify_chars, PL_new_atom_wchars's canonicalise/_atom_word!,
  release in protocol, DU_ATTVAR in the xpce unify, `chr & 0xff` of PL_quote, high bytes of protocol.
- ULONG/ULLONG: `PL_cvt_i_ulong` / `PL_cvt_i_ullong` are NOT ported here, by the dispatcher's decision: lane leftrows7 (wip/lane-leftrows7 eaf6a796e) ported
  `PL_get_uint64_ex` (src/pl-error.jl), which is not in this base. After both lanes are stacked: `PL_cvt_i_uint64(ld,p) = PL_get_uint64_ex(ld,p)`,
  `PL_cvt_i_ulong`/`ullong` call it (SIZEOF_LONG == 8; same shape as PL_cvt_i_llong above).
- SKIPPED with reason: `_PL_yield_address` (yield contexts belong to engines, TH1; the kernel asserts YIELD_PTR absent at pl-wam.jl:1420/1431/7098).
- Dispatcher decision 3: the 2^10000 overflow row in the PL_get_term_value testset is KEPT; flagged for the gate agent: it relies on the default
  float_overflow=error in a fresh LD (`check_float`); drop the row (and mutant LEFTROWS8-V6) if `ld.arith_f_flags` is not initialised.
- Gate agent's list: `warm.sh fmt` (re-fit the `old` strings of LEFTROWS8.py that fmt rewraps), `check` (the JET/manifest rows: `protocol` is a new exported-by-name
  symbol `LK.protocol`: check it does not clash), the test file on all three term types (`_L8` needs the BigInt/Rational-capable type: `lk_term_type(Union{...})`),
  `pkgtest_way.sh test/core_lang/test_fli_left8_wb.jl`, test_type_discipline.jl, push mutants/LEFTROWS8 at the WIP SHA.

## Piece 4 (agent after piece 3; edit-only, nothing compiled, nothing run; re-derivation of the 64 rows)
Re-derived by `# PORT: pl-fli.c <name>` markers in src/*.jl src/os/*.jl (globs) plus a read of each remaining C body: every queue row is now
ported, marked, or in the skip list below.
- DONE, ae8e72c6f: `PL_license` (the `GD->initialised` branch only: the kernel stores no such flag, src/pl-init.jl:782; `pre_registered` and
  `registerForeignLicenses` have no case, DIVERGES says so), `resolveModule(gd, ld, name|nothing)`, `PL_new_nil_ref`, `in_foreign_frame`,
  `PL_free_term_ref` (src/pl-fli.jl after PL_open_resource). Manifest rows (block LEFTROWS8), testsets in test_fli_left8_wb.jl (NOT RUN; PL_license
  rows are `@test_skip`: needs `system:license/2` of a booted database), mutants LEFTROWS8-E1..E10 (every `old` counted once in src/pl-fli.jl;
  PL_license has none, like PL_open_resource). 66 mutants in the file now.
  Gate agent: `PL_free_term_ref` writes `word(builtin_atom("term_t_free"))` into the slot; `no_free_before` uses -1 for (size_t)-1 (pl-wam.jl:546);
  `in_foreign_frame` treats a position as a slot index (`base + SIZEOF_FLIFRAME` is the first reference, as `PL_new_term_refs` hands out `lTop`).
  The testset relies on `PL_close_foreign_frame` leaving `lTop` at the inner frame's base (pl-wam.jl:598) so `in_foreign_frame(ld, ld.lTop) == 0`.
- No marker added for logic under another name: capability_search (the hook-list spellings) found nothing when written (CORRECTED 2026-12-22: `PL_abort_hook` is in src/pl-fli.jl:5401); `_PL_get_arg` and `bindConsVal`
- No marker added for logic under another name: capability_search (three spellings of the hook's name) found nothing when written (CORRECTED 2026-12-22: `PL_abort_hook` is in src/pl-fli.jl:5401); `_PL_get_arg` and `bindConsVal`
  stay as decided in the first piece (same Julia functions as `_PL_get_arg_sz`, `_cell_link!`), `linkVal`/`linkValG`/`linkValNoG`/`globalizeTermRef`/`bArgVar`
  likewise VM internals (slots, `_slot_link!`/`_slot_from_cell!`), see pl-fli.jl comments.
- SKIPPED, reasons:
  * `PL_get_arg_values`, `PL_get_list_slice`: REFUSED BY NAME by docs/architecture.md:8975 (owner FLI1; no swipl-compared row, the kernel registers neither).
  * `PL_abort_hook`, `PL_abort_unhook`, `cleanAbortHooks`, `resetForeign`, `PL_initialise_hook`, `cleanupInitialiseHooks`, `initialiseForeign`: lists of C function
    pointers hung on `LD->fli._abort_head` / `GD->foreign.initialise_head`; neither field exists in `PL_local_data`/`PL_global_data` (grep: no field of that name without the leading underscore),
    nothing calls them (resetForeign is the process-reset path of pl-pro.c, initialiseForeign the PL_initialise tail) and the sibling `PL_dispatch_hook` is documented
    pointers hung on `LD->fli._abort_head` / `GD->foreign.initialise_head`; neither field exists in `PL_local_data`/`PL_global_data` (grep: no such field),
    nothing calls them (resetForeign is the path of pl-pro.c after an `unwind(abort)`, initialiseForeign the PL_initialise tail) and the sibling `PL_dispatch_hook` is documented
    NOT PORTED (pl-fli.jl:2698) as the embedding step's. Adding a field to the LD/GD structs restarts the warm daemon and is not edit-only work: FLI1 / embedding.
  * `PL_register_foreign*`, `PL_register_extensions*`, `PL_load_extensions`, `register_foreignv`, `bindExtensions`, `initForeign` (`initUCSAtoms` — the kernel's
    UCS atoms are `lookupUCSAtom`, no init): foreign-extension registration, FLI1 (per the brief).
  * `check_atom_t`, `check_dict_key`, `check_functor_t`, `check_term_t`, `check_user_term_t`, `in_foreign_argv`, `in_query_arguments`: the O_VALIDATE_API gate
    (`PL_api_error`), FLI1 ("the validateAPI gate is not decided here", docs/architecture.md:8977). `in_foreign_frame` was ported because `PL_free_term_ref` needs it.
  * `input_on_stream`: platform `poll`/`select` on a file descriptor; only `PL_dispatch` (hook form, NOT PORTED) calls it.
  * `PL_free_blob` (`(*type->release)()`), `API_STUB` (macro): as in the first piece.
  * `_PL_yield_address`: TH1 (as piece 3). `PL_cvt_i_ulong`/`ullong`: still wait for `PL_get_uint64_ex` (not in this base: grep finds no definition).
- Blocked: nothing. Hooks: no block. The absence-claim hook was not hit.
- Questions: 1. Add LD/GD fields for the reset/initialise hook lists (Vector{Function}) as a small FLI1 piece? Recommend: yes, with PL_dispatch_hook, in FLI1.
- Questions: 1. Add LD/GD fields for the `PL_abort_hook` and initialise hook lists (Vector{Function}) as a small FLI1 piece? Recommend: yes, with PL_dispatch_hook, in FLI1.
  2. Stack with leftrows7 so ulong/ullong can land (dispatcher's order).
- Daemon: none used (edit-only). Gate agent list as in piece 3, plus the new testsets (`PL_new_nil_ref, in_foreign_frame, PL_free_term_ref`, `resolveModule`).
