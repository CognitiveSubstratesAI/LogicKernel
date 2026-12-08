# LEFTROWS7 state (lane leftrows7, branch wip/lane-leftrows7, base ec694e9b4; edit-only, NOTHING RUN)

Pin 18168e62. Rows from ~/backups/lk-reports/progress_main/PORT_QUEUE.md. Forced hand-back at ~150k context.

## Done (commits on wip/lane-leftrows7)
- pl-flag.c (4 rows: cleanupFlags, freeFlagValue, initFlags, freeFlagSymbol): SKIPPED all, no edit. Reasons (already in the
  file header of src/pl-flag.jl): initFlags/cleanupFlags = the table is made empty by the database constructor
  (src/pl-setup.jl) and dies with it; freeFlagSymbol/freeFlagValue = PL_unregister_atom of an atom value, no atom GC.
- pl-gvar.c (4 rows): de576c41e ADDED destroyGlobalVars!, free_nb_linkval_name!, free_nb_linkval_value!, free_nb_linkval_symbol!
  (src/pl-gvar.jl; pl_nb_delete1_va now calls free_nb_linkval_value!, behaviour unchanged; manifest rows).
  885db2902 TEST test/core_lang/test_gvar_destroy.jl (term-generic, NOT RUN).
- pl-ressymbol.c (4 rows): fe3f5fcc1 ADDED _PL_atoms (+ const special_atoms), blob_write_reserved_symbol, new_reserved_symbol,
  textToReservedSymbol (src/pl-ressymbol.jl; pl-inline.jl _atom_word! calls new_reserved_symbol, behaviour unchanged; manifest rows).
  82c0215c6 TEST test/core_lang/test_ressymbol_rows.jl (NOT RUN; swipl 10.1.20 checked: write([]) = [], [] == '[]' fails, atom([]) false).

## NOT DONE (next agent), src/pl-error.c (11 rows), nothing written yet. Findings from the reading:
- PL_get_char_ex: Julia `PL_get_char` (src/pl-string.jl:471, marker pl-privitf.c) already raises type_error(character); add
  `PL_get_char_ex(ld, t, eof)` in src/pl-error.jl: `c = PL_get_char(...)`; `c === nothing || return c`; `PL_error(ld, ERR_TYPE, mk_sym(T,:character), t)` (does not overrule the pending exception: `_PL_error_open` returns nothing); return nothing. Marker `# PORT: pl-error.c PL_get_char_ex`.
- PL_get_uint64_ex, pl_get_uint64(ld, t, ex::Bool): copy the structure of PL_get_size_ex (src/pl-error.jl:~832, uses _deref_loc, isTaggedIntW,
  _value_term, integer_is_int64, bigint_value) with `ex` guarding every PL_error and "uint64_t" as the representation error; return Union{Nothing,UInt64}.
- PL_representation_error(ld, String), PL_existence_error(ld, String, t), PL_permission_error(ld, op::String, type::String, obj): add as functions
  (`PL_error(ld, ERR_REPRESENTATION, mk_sym(T,Symbol(s)))`, `ERR_EXISTENCE` (atom, term_t), `ERR_PERMISSION` (op, type, obj; see src/os/pl-file.jl:3034 `_PL_permission_error`, which can then call it)); DIVERGES: atom made from text, not registered. Callers inline them today (pl-fli.jl:1535, pl-locale.jl:364/743, pl-text.jl:481, pl-pro.jl:279, pl-fli.jl:638).
- PL_get_module_ex: `a = PL_get_atom(ld,t)`; nothing => `PL_error(ld, ERR_TYPE, mk_sym(T,:atom), t)`; else `lookupModule(_query_gd(ld), a)` (C PL_get_module = PL_get_atom + lookupModule, pl-fli.c:2588; not ported separately).
- PL_get_arg_ex(ld, n::Int, term, arg): C: `PL_get_arg(n,term,arg)` (bounded: compound and 0<n<=arity; not ported, `_PL_get_arg` src/pl-fli.jl:834 is the unbounded one) else domain_error(natural, n) via PL_put_uint64 (not on this base: use PL_put_integer). Use PL_get_name_arity(ld,term) for the arity check then `_PL_get_arg`.
- evaluation_error(formal, which): static helper; Julia has it inline in `PL_error(ld, id)` (src/pl-error.jl:~262, PL_cons_functor of `_err_functor(ld,:evaluation_error,1)`): add `evaluation_error(ld, formal, which)::Bool` with marker and make that branch call it.
- printMessage (varargs wrapper): the one Julia function carries `# PORT: pl-error.c printMessagev as printMessage` (src/pl-error.jl:1083), so the row `printMessage` has no marker of its own. tools/port_check.jl needs ONE definition after each marker before the next marker (MARKER-ORPHAN / DEF-MISMATCH), so two markers on one function do not work. Options: (a) rename the big function to `printMessagev` and add a thin `printMessage(ld, severity, msg) = printMessagev(...)` with its own marker (callers of `printMessage` must be renamed or keep the wrapper name: the wrapper keeps the name `printMessage`, so no caller changes; only the manifest row and the marker of the big function change); recommend (a). Not counted yet: how many callers (the grep was blocked by the context cap).
- API_STUB (class D): macro wrapper `API_STUB(bool)(PL_x)(...)` that makes the public non-LD entry; no Julia counterpart (no GET_LD split): SKIP.
- Manifest rows go in test/static_analysis_manifest.jl; tests in a new test/core_lang/test_error_rows.jl (term-generic, expected values from swipl 10.1.20 via catch/print of error terms).

## NOT STARTED: src/pl-segstack.c (10 rows), src/os/pl-os.c (38 rows)
Hints: there is NO src/pl-segstack.jl (the segmented stacks are Julia Vectors: ld.cycle_vstack, ld.cycle_cells); most rows (next_chunk_size,
free_segstack_chunks, clearSegStack_, pushSegStack_, popSegStack_, popTopOfSegStack_, topOfSegStack, scanSegStack, scan_chunk,
pushRecordSegStack) have no data on the Julia side: likely SKIP all with that reason after a `capability_search.sh segstack` check.
pl-os.c: read the PORT_QUEUE.md section "### src/os/pl-os.c" (line 1241), CODEMAP, src/os/pl-os.jl markers.

## Notes
- Hooks hit: grep `| head` on file lists (blocked), edit + commit in one call (blocked; split). Commit messages end with the Co-Authored-By line.
- No daemon touched; no Julia run; a daemon is free for the dispatcher (this lane started none).
