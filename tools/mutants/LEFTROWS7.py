# ORIGINAL: LEFTROWS7's mutant list — no swipl-devel counterpart.
# tools/mutants/LEFTROWS7.py — the mutation battery of LEFTROWS7 (the pl-gvar.c, pl-ressymbol.c, pl-error.c and pl-os.c LEFT rows written on
# wip/lane-leftrows7): src/pl-gvar.jl `destroyGlobalVars!`, `free_nb_linkval_{name,value,symbol}!` (wired into `pl_nb_delete1_va`);
# src/pl-ressymbol.jl `_PL_atoms`/`special_atoms`, `blob_write_reserved_symbol`, `new_reserved_symbol` (wired into `_atom_word!`),
# `textToReservedSymbol`; src/pl-error.jl `evaluation_error` (wired into `PL_error(ld, id)`), `PL_get_char_ex`, `pl_get_uint64`,
# `PL_get_arg_ex`, `PL_get_module_ex`, `PL_representation_error`, `PL_existence_error`, `PL_permission_error`, the `printMessage`
# wrapper over `printMessagev`; src/os/pl-os.jl `OsError`, `CpuCount`, `setOSPrologFlags`, `UsedMemory`, `FreeMemory` (wired into
# `initPrologFlags!` and `qp_statistics`). Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as tools/mutants/DICT.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, optional
# `equivalent` (the REASON, file:line).
# NOT RUN YET (written edit-only, 2026-12-08, NOTHING compiled or run): the KILLs are read off the rows of the four new files
# (test_gvar_destroy.jl = GD, test_ressymbol_rows.jl = RR, test_error_rows.jl = ER, test_os_rows.jl = OR) and the sibling files named in
# each id. Every `old` was counted EXACTLY once in its file at the wip/lane-leftrows7 tip by a python3 -I script (a text count, no Julia).
# RE-FIT any `old` that `tools/warm.sh fmt` rewraps.
# NOT LISTED (each with its reason):
#   * free_nb_linkval_name!: a one-line no-op (`= nothing`), nothing to mutate (its CALL in free_nb_linkval_symbol! is mutant V8, declared equivalent).
#   * pl-flag.c rows, pl-segstack.c rows, the pl-os.c dir cache and terminal rows: not ported (state.md); there is no code to mutate.
#   * FreeMemory/UsedMemory bodies beyond the constants: they are constants.
#   * printMessagev's body: renamed, not changed (its own mutants belong to the step that ported it).
# EQUIVALENT (declared, with the code reason): V8 (free_nb_linkval_name! is a no-op), E3 (PL_get_char raises the type error first), E7 (a
#   compound's arity is 0 for an atom), O5 (CpuCount is never 0).
# TARGETS (audit D-0238): every mutant lists every test file that exercises its mutated code (callers read 2026-12-08):
#   * destroyGlobalVars!, free_nb_linkval_symbol!: no caller outside GD; free_nb_linkval_value! also runs from nb_delete/1 (GD's new
#     nb_delete row, test_gvar_swipl.jl's nb_delete rows, which do not read gvar_grefs, so they only prove the answers stay).
#   * new_reserved_symbol runs from `_atom_word!` (src/pl-inline.jl) for every reserved symbol: the atom/blob/term files below.
#   * PL_get_char_ex, pl_get_uint64, PL_get_arg_ex, PL_get_module_ex, PL_*_error: no caller yet (the inline PL_error sites were not
#     switched, state.md question 3): only ER runs them. evaluation_error runs from PL_error(ld, ERR_AR_*) in every arithmetic file
#     that checks an error.
#   * printMessage: the pl_break1/boot/flag-warning files below.
#   * setOSPrologFlags runs from initPrologFlags! (every setupProlog: OR and the flag file); UsedMemory/FreeMemory from qp_statistics (OR).
# test/test_type_discipline.jl (the three term types) is in every list as DICT.py's.
GD = "test/core_lang/test_gvar_destroy.jl"
GV = "test/core_lang/test_gvar_swipl.jl"
RR = "test/core_lang/test_ressymbol_rows.jl"
AT = "test/core_lang/test_atom_table.jl"
AW = "test/core_lang/test_atom_words.jl"
BL = "test/core_lang/test_blob.jl"
DT = "test/core_lang/test_default_term.jl"
AA = "test/core_lang/test_atom_api_swipl.jl"
ER = "test/core_lang/test_error_rows.jl"
AS = "test/core_lang/test_arith_swipl.jl"
AP = "test/core_lang/test_arith_preds_swipl.jl"
AR = "test/core_lang/test_arith_round_swipl.jl"
ARO = "test/core_lang/test_arith_roundopt_swipl.jl"
PF = "test/core_lang/test_prolog_flag_swipl.jl"
TB = "test/core_lang/test_top1b_swipl.jl"
T1 = "test/core_lang/test_top1_pro.jl"
PR1 = "test/core_lang/test_pr1_swipl.jl"
DET = "test/core_lang/test_det_swipl.jl"
BM = "test/db/test_boot_messages_swipl.jl"
EX = "test/foreign/test_exceptions_swipl.jl"
OR = "test/core_lang/test_os_rows.jl"
TT = "test/test_type_discipline.jl"
GVAR = [GD, GV, TT]
RESSYM = [RR, AT, AW, BL, DT, AA, TT]
EVAL = [ER, AS, AP, AR, ARO, PF, TT]
PMSG = [ER, TB, T1, PR1, DET, BM, EX, TT]
OS = [OR, PF, TT]
TARGETS = [*GVAR, *RESSYM, *EVAL, *PMSG, *OS]   # the baseline's targets (mutate_ci.py plan reads TARGETS): every file a mutant lists
PG = "src/pl-gvar.jl"
PR = "src/pl-ressymbol.jl"
PI = "src/pl-inline.jl"
PE = "src/pl-error.jl"
PO = "src/os/pl-os.jl"
PP = "src/pl-prims.jl"
PX = "src/os/pl-prologflag.jl"
MUTANTS = [
    # ── pl-gvar.c destroyGlobalVars / free_nb_linkval_* ──
    dict(id="LR7-V1 destroyGlobalVars! leaves the table (KILL GD: `isempty(ld.gvar_nb_vars)` and the lookups after it)", file=PG, targets=GVAR,
         old="        empty!(ld.gvar_nb_vars)\n",
         new="        nothing\n"),
    dict(id="LR7-V2 destroyGlobalVars! keeps the grefs count (KILL GD `ld.gvar_grefs == 0`)", file=PG, targets=GVAR,
         old="    ld.gvar_grefs = 0                                     # LD->gvar.grefs = 0\n",
         new="    ld.gvar_grefs = ld.gvar_grefs                         # LD->gvar.grefs = 0\n"),
    dict(id="LR7-V3 destroyGlobalVars! keeps the frozen bar (KILL GD `ld.frozen_bar == 0`)", file=PG, targets=GVAR,
         old="    ld.frozen_bar = 0                                     # LD->frozen_bar = NULL (0: none)\n",
         new="    ld.frozen_bar = ld.frozen_bar                         # LD->frozen_bar = NULL (0: none)\n"),
    dict(id="LR7-V4 free_nb_linkval_value! counts down a value NOT on the global stack (KILL GD: the atom word leaves grefs at 2, the global one at 1)", file=PG, targets=GVAR,
         old="    elseif _gvar_on_global(value)                   # else if ( isGlobalPtr(value) ) { LD->gvar.grefs--; }\n",
         new="    elseif !_gvar_on_global(value)                  # else if ( isGlobalPtr(value) ) { LD->gvar.grefs--; }\n"),
    dict(id="LR7-V5 free_nb_linkval_value! counts UP (KILL GD `ld.gvar_grefs == 1` after the free)", file=PG, targets=GVAR,
         old="        ld.gvar_grefs -= 1\n    end\n    return nothing\nend\n\n# PORT: pl-gvar.c free_nb_linkval_symbol as free_nb_linkval_symbol!\n",
         new="        ld.gvar_grefs += 1\n    end\n    return nothing\nend\n\n# PORT: pl-gvar.c free_nb_linkval_symbol as free_nb_linkval_symbol!\n"),
    dict(id="LR7-V6 free_nb_linkval_symbol! forgets the value (KILL GD free_nb_linkval_symbol! row: grefs stays 1)", file=PG, targets=GVAR,
         old="    free_nb_linkval_value!(ld, value)               # free_nb_linkval_value((word)value)\n",
         new="    nothing                                         # free_nb_linkval_value((word)value)\n"),
    dict(id="LR7-V7 nb_delete/1 no longer releases the value it drops (KILL GD's nb_delete row: grefs stays 1)", file=PG, targets=GVAR,
         old="                free_nb_linkval_value!(ld, w)\n",
         new="                nothing\n"),
    dict(id="LR7-V8 free_nb_linkval_symbol! forgets the name", file=PG, targets=GVAR,
         old="    free_nb_linkval_name!(ld, name)                 # free_nb_linkval_name((atom_t)name)\n",
         new="    nothing                                         # free_nb_linkval_name((atom_t)name)\n",
         equivalent="src/pl-gvar.jl:63 free_nb_linkval_name! is `= nothing` (PL_unregister_atom: no atom GC), the call has no effect"),
    # ── pl-ressymbol.c ──
    dict(id="LR7-R1 special_atoms: `dict` is listed twice, `trienode` never (KILL RR `a[3:6]` and `length(unique(a)) == 7`)", file=PR, targets=RESSYM,
         old="    builtin_atom(\"trienode\"),                       # 3: <trienode>\n",
         new="    builtin_atom(\"dict\"),                           # 3: <trienode>\n"),
    dict(id="LR7-R2 special_atoms has no 0 at its end (KILL RR `a[end] == 0`)", file=PR, targets=RESSYM,
         old="    UInt64(0)                                      # (atom_t)0\n",
         new="    builtin_atom(\"term_t_free\")                    # (atom_t)0\n"),
    dict(id="LR7-R3 special_atoms starts with `dict`, not `[]` (KILL RR `a[1] == ATOM_nil`)", file=PR, targets=RESSYM,
         old="    ATOM_nil,                                       # 0: []\n",
         new="    builtin_atom(\"dict\"),                           # 0: []\n"),
    dict(id="LR7-R4 blob_write_reserved_symbol answers -1 for a written symbol (KILL RR `_rs_write(nil, 0) == (1, \"[]\")`)", file=PR, targets=RESSYM,
         old="    return rc ? 1 : -1                              # return rc ? 1 : -1\n",
         new="    return rc ? -1 : 1                              # return rc ? 1 : -1\n"),
    dict(id="LR7-R5 blob_write_reserved_symbol drops the flags (KILL RR `_rs_write(rs, PL_WRT_QUOTED) == (1, \"C'gvrs'\")`)", file=PR, targets=RESSYM,
         old="    rc = writeReservedSymbol(fd, atom, flags)       # bool rc = writeReservedSymbol(fd, atom, flags)\n",
         new="    rc = writeReservedSymbol(fd, atom, 0)           # bool rc = writeReservedSymbol(fd, atom, flags)\n"),
    dict(id="LR7-R6 new_reserved_symbol drops the last byte of a name longer than 2 (KILL RR new_reserved_symbol row: the symbol made for `gvrs` has length 4 and the name `gvrs`; for every length `[]` is no longer ATOM_nil and the boot check refuses: no verdict)", file=PR, targets=RESSYM,
         old="    return first(lookupBlob(atoms, s, len, reserved_symbol))    # lookupBlob(s, len, &reserved_symbol, &new)\n",
         new="    return first(lookupBlob(atoms, s, len > 2 ? len - 1 : len, reserved_symbol))    # lookupBlob(s, len, &reserved_symbol, &new)\n"),
    dict(id="LR7-R7 textToReservedSymbol skips the canonicalisation (KILL RR: the UTF-8 `é` and the narrow WCHAR rows come back 0)", file=PR, targets=RESSYM,
         # the earlier form (`|| nothing`, the call kept, only the early return gone) was EQUIVALENT: the one failure of PL_canonicalise_text
         # (src/os/pl-text.jl:266, an invalid code point of a WCHAR text) returns before the encoding changes, so the `ENC_ISO_LATIN_1` test
         # of src/pl-ressymbol.jl:160 fails and the answer is 0 either way.
         old="    PL_canonicalise_text(text) == 1 || return UInt64(0)",
         new="    nothing"),
    dict(id="LR7-R8 textToReservedSymbol accepts the text that is NOT Latin-1 (KILL RR `textToReservedSymbol(wide) == 0`)", file=PR, targets=RESSYM,
         old="    if text.encoding === ENC_ISO_LATIN_1\n        return new_reserved_symbol(",
         new="    if text.encoding !== ENC_ISO_LATIN_1\n        return new_reserved_symbol("),
    dict(id="LR7-R9 textToReservedSymbol passes a length one too long (KILL RR `w == new_reserved_symbol(atoms, 4, bytes)`)", file=PR, targets=RESSYM,
         old="        return new_reserved_symbol(atoms, text.length, text.text)\n",
         new="        return new_reserved_symbol(atoms, text.length + 1, text.text)\n"),
    dict(id="LR7-R10 _atom_word! makes a reserved symbol of a name longer than 2 one byte short (the wiring of new_reserved_symbol; KILL AW: the reserved symbol `rsabc` read back with length 5; `length(bytes) + 1` indexed past the name at boot: no verdict)", file=PI, targets=RESSYM,
         old="        new_reserved_symbol(atoms, length(bytes), bytes)\n",
         new="        new_reserved_symbol(atoms, length(bytes) > 2 ? length(bytes) - 1 : length(bytes), bytes)\n"),
    # ── pl-error.c evaluation_error ──
    dict(id="LR7-E1 evaluation_error always says `undefined` (KILL ER evaluation_error row: zero_divisor)", file=PE, targets=EVAL,
         old="        ld, formal, _err_functor(ld, :evaluation_error, 1), _err_atom(ld, which)\n",
         new="        ld, formal, _err_functor(ld, :evaluation_error, 1), _err_atom(ld, mk_sym(T, :undefined))\n"),
    dict(id="LR7-E2 evaluation_error builds `error_evaluation(Which)` (KILL ER both evaluation rows)", file=PE, targets=EVAL,
         old="        ld, formal, _err_functor(ld, :evaluation_error, 1), _err_atom(ld, which)\n",
         new="        ld, formal, _err_functor(ld, :type_error, 1), _err_atom(ld, which)\n"),
    dict(id="LR7-E2b PL_error(ld, ERR_AR_*) passes `undefined` for every code (KILL ER overflow/underflow/rational rows)", file=PE, targets=EVAL,
         old="        evaluation_error(ld, formal, mk_sym(T, what))   # evaluation_error(formal, which)\n",
         new="        evaluation_error(ld, formal, mk_sym(T, :undefined))   # evaluation_error(formal, which)\n"),
    # ── PL_get_char_ex ──
    dict(id="LR7-E3 PL_get_char_ex raises `atom` instead of `character` after a failed PL_get_char", file=PE, targets=[ER, TT],
         old="    PL_error(ld, ERR_TYPE, mk_sym(T, :character), t)\n    return nothing\nend\n\n# PORT: pl-error.c PL_unify_bool_ex\n",
         new="    PL_error(ld, ERR_TYPE, mk_sym(T, :atom), t)\n    return nothing\nend\n\n# PORT: pl-error.c PL_unify_bool_ex\n",
         equivalent="src/pl-string.jl:476-493 PL_get_char has raised the same error first and src/pl-error.jl:74 _PL_error_open does not overrule a pending exception"),
    dict(id="LR7-E3b PL_get_char_ex returns `nothing` for a good character (KILL ER `PL_get_char_ex(ld, t, false) == 97`)", file=PE, targets=[ER, TT],
         old="    c === nothing || return c\n    PL_error(ld, ERR_TYPE, mk_sym(T, :character), t)",
         new="    c === nothing && return c\n    PL_error(ld, ERR_TYPE, mk_sym(T, :character), t)"),
    # ── pl_get_uint64 / PL_get_uint64_ex ──
    dict(id="LR7-E4 pl_get_uint64: a tagged zero is refused (KILL ER `PL_get_uint64_ex(ld, t + 8) == 0`)", file=PE, targets=[ER, TT],
         old="        valInt(x) >= 0 && return UInt64(valInt(x))          # *i = v\n",
         new="        valInt(x) > 0 && return UInt64(valInt(x))           # *i = v\n"),
    dict(id="LR7-E4b pl_get_uint64: a non-negative int64 beyond the tagged range is refused (KILL ER `PL_get_uint64_ex(ld, t + 1) == typemax(Int64)`)", file=PE, targets=[ER, TT],
         old="                v >= 0 && return UInt64(v)\n                ex && PL_error(",
         new="                v <= 0 && return UInt64(v)\n                ex && PL_error("),
    dict(id="LR7-E4c pl_get_uint64: 2^64-1 is a representation error (KILL ER `PL_get_uint64_ex(ld, t + 2) == typemax(UInt64)`)", file=PE, targets=[ER, TT],
         old="            elseif bv <= typemax(UInt64)                    # case 0\n",
         new="            elseif bv < typemax(UInt64)                     # case 0\n"),
    dict(id="LR7-E4d pl_get_uint64: the too-big error names size_t (KILL ER row 5: representation_error(uint64_t))", file=PE, targets=[ER, TT],
         old="                ex && PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :uint64_t))\n",
         new="                ex && PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :size_t))\n"),
    dict(id="LR7-E4e pl_get_uint64: a negative tagged integer raises a type error, not a domain error (KILL ER row 3)", file=PE, targets=[ER, TT],
         old="        ex && PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), t)\n        return nothing\n    end\n    if k == DU_VALUE\n",
         new="        ex && PL_error(ld, ERR_TYPE, mk_sym(T, :integer), t)\n        return nothing\n    end\n    if k == DU_VALUE\n"),
    dict(id="LR7-E4f pl_get_uint64: the final type error is raised with `ex` false too (KILL ER `ld.exception_term == 0` after pl_get_uint64(1.5, false))", file=PE, targets=[ER, TT],
         old="    ex && PL_error(ld, ERR_TYPE, mk_sym(T, :integer), t)\n    return nothing\nend\n\n# PORT: pl-error.c PL_get_uint64_ex\n",
         new="    PL_error(ld, ERR_TYPE, mk_sym(T, :integer), t)\n    return nothing\nend\n\n# PORT: pl-error.c PL_get_uint64_ex\n"),
    dict(id="LR7-E4g PL_get_uint64_ex asks for no error (KILL ER: `PL_get_uint64_ex(-1)` leaves a formal)", file=PE, targets=[ER, TT],
         old="PL_get_uint64_ex(ld::PL_local_data{T}, t::term_t) where {T} = pl_get_uint64(ld, t, true)\n",
         new="PL_get_uint64_ex(ld::PL_local_data{T}, t::term_t) where {T} = pl_get_uint64(ld, t, false)\n"),
    # ── PL_get_arg_ex ──
    dict(id="LR7-E5 PL_get_arg_ex accepts argument 0 (KILL ER `!PL_get_arg_ex(ld, 0, …)`)", file=PE, targets=[ER, TT],
         old="PL_is_compound(ld, term) && n > 0 && n <= na[2]",
         new="PL_is_compound(ld, term) && n >= 0 && n <= na[2]"),
    dict(id="LR7-E5b PL_get_arg_ex refuses the last argument (KILL ER `PL_get_arg_ex(ld, 2, f(a,b))`)", file=PE, targets=[ER, TT],
         old="PL_is_compound(ld, term) && n > 0 && n <= na[2]",
         new="PL_is_compound(ld, term) && n > 0 && n < na[2]"),
    dict(id="LR7-E5c PL_get_arg_ex accepts an argument past the arity (KILL ER n = 3 on f/2)", file=PE, targets=[ER, TT],
         old="PL_is_compound(ld, term) && n > 0 && n <= na[2]",
         new="PL_is_compound(ld, term) && n > 0 && n <= na[2] + 1"),
    dict(id="LR7-E5d PL_get_arg_ex's culprit is n + 1 (KILL ER domain_error(natural, n))", file=PE, targets=[ER, TT],
         old="    PL_put_integer(ld, a, n)                                # PL_put_uint64(a, n)\n",
         new="    PL_put_integer(ld, a, n + 1)                            # PL_put_uint64(a, n)\n"),
    dict(id="LR7-E5e PL_get_arg_ex raises `positive` (KILL ER domain_error(natural, n))", file=PE, targets=[ER, TT],
         old="    return PL_error(ld, ERR_DOMAIN, mk_sym(T, :natural), a)\n",
         new="    return PL_error(ld, ERR_DOMAIN, mk_sym(T, :positive), a)\n"),
    dict(id="LR7-E7 PL_get_arg_ex without the compound test", file=PE, targets=[ER, TT],
         old="na !== nothing && PL_is_compound(ld, term) && n > 0",
         new="na !== nothing && n > 0",
         equivalent="src/pl-fli.jl:807-826 PL_get_name_arity answers arity 0 for an atom, so `n > 0 && n <= na[2]` already refuses it"),
    # ── PL_get_module_ex ──
    dict(id="LR7-E6 PL_get_module_ex does not create a module (KILL ER `m !== nothing`)", file=PE, targets=[ER, TT],
         old="    a === nothing || return lookupModule(_query_gd(ld), a)\n",
         new="    a === nothing || return isCurrentModule(_query_gd(ld).modules, a)\n"),
    dict(id="LR7-E6b PL_get_module_ex raises `module` (KILL ER type_error(atom, 1.5))", file=PE, targets=[ER, TT],
         old="    PL_error(ld, ERR_TYPE, mk_sym(T, :atom), name)\n    return nothing\nend\n",
         new="    PL_error(ld, ERR_TYPE, mk_sym(T, :module), name)\n    return nothing\nend\n"),
    # ── PL_representation_error / PL_existence_error / PL_permission_error ──
    dict(id="LR7-E8 PL_representation_error names the wrong representation (KILL ER representation_error(uint64_t))", file=PE, targets=[ER, TT],
         old="    PL_error(ld, ERR_REPRESENTATION, mk_sym(T, Symbol(representation)))\n",
         new="    PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :int))\n"),
    dict(id="LR7-E8b PL_existence_error raises a domain error (KILL ER existence_error(blob_type, thing))", file=PE, targets=[ER, TT],
         old="    PL_error(ld, ERR_EXISTENCE, mk_sym(T, Symbol(type)), actual)\n\n# PORT: pl-error.c PL_permission_error\n",
         new="    PL_error(ld, ERR_DOMAIN, mk_sym(T, Symbol(type)), actual)\n\n# PORT: pl-error.c PL_permission_error\n"),
    dict(id="LR7-E8c PL_permission_error swaps the operation and the type (KILL ER permission_error(modify, static_procedure, thing))", file=PE, targets=[ER, TT],
         old="ERR_PERMISSION, mk_sym(T, Symbol(op)), mk_sym(T, Symbol(type)), obj\n",
         new="ERR_PERMISSION, mk_sym(T, Symbol(type)), mk_sym(T, Symbol(op)), obj\n"),
    # ── printMessage wrapper ──
    dict(id="LR7-E9 printMessage answers the opposite of printMessagev (KILL test_top1b_swipl.jl / test_top1_pro.jl: pl_break1's `rc && printMessage(end)`; the callers' `|| return`)", file=PE, targets=PMSG,
         old="    return Base.invokelatest(printMessagev, ld, severity, msg)::Bool\n",
         new="    return !(Base.invokelatest(printMessagev, ld, severity, msg)::Bool)\n"),
    # ── pl-os.c ──
    dict(id="LR7-O1 OsError(errno) reads the next errno's text (KILL OR `OsError(2) == \"No such file or directory\"`)", file=PO, targets=OS,
         old="OsError(errno::Integer)::String = Base.Libc.strerror(errno)\n",
         new="OsError(errno::Integer)::String = Base.Libc.strerror(errno + 1)\n"),
    dict(id="LR7-O2 OsError() ignores the calling task's errno (KILL OR `errno(2); OsError() == \"No such file or directory\"`)", file=PO, targets=OS,
         old="OsError()::String = OsError(Int(Base.Libc.errno()))\n",
         new="OsError()::String = OsError(0)\n"),
    dict(id="LR7-O3 CpuCount is one more than the machine's (KILL OR `CpuCount() == Sys.CPU_THREADS`)", file=PO, targets=OS,
         old="CpuCount()::Int = Sys.CPU_THREADS\n",
         new="CpuCount()::Int = Sys.CPU_THREADS + 1\n"),
    dict(id="LR7-O4 setOSPrologFlags defines the flag only for a NEGATIVE count (KILL OR: the cpu_count flag is missing after setupProlog)", file=PO, targets=OS,
         old="    cpu_count > 0 && setPrologFlag(",
         new="    cpu_count < 0 && setPrologFlag("),
    dict(id="LR7-O5 setOSPrologFlags defines the flag for a count of 0 too", file=PO, targets=OS,
         old="    cpu_count > 0 && setPrologFlag(",
         new="    cpu_count >= 0 && setPrologFlag(",
         equivalent="src/os/pl-os.jl:791 CpuCount is Sys.CPU_THREADS, libuv's count of online processors: at least 1, never 0"),
    dict(id="LR7-O6 setOSPrologFlags names the flag `cpu_counts` (KILL OR `PL_current_prolog_flag(gd, cpu_count, :integer)`)", file=PO, targets=OS,
         old="setPrologFlag(gd, \"cpu_count\", FT_INTEGER, cpu_count)\n",
         new="setPrologFlag(gd, \"cpu_counts\", FT_INTEGER, cpu_count)\n"),
    dict(id="LR7-O7 setOSPrologFlags stores the count plus one (KILL OR `flag == CpuCount()`)", file=PO, targets=OS,
         old="setPrologFlag(gd, \"cpu_count\", FT_INTEGER, cpu_count)\n",
         new="setPrologFlag(gd, \"cpu_count\", FT_INTEGER, cpu_count + 1)\n"),
    dict(id="LR7-O8 UsedMemory is 1 (KILL OR `UsedMemory() == 0`, the qp_statistics row)", file=PO, targets=OS,
         old="UsedMemory()::Int = 0\n",
         new="UsedMemory()::Int = 1\n"),
    dict(id="LR7-O9 FreeMemory is 0 (KILL OR `FreeMemory() == -1`, the qp_statistics row)", file=PO, targets=OS,
         old="        rlim_cur == typemax(UInt64) && return -1 ",
         new="        rlim_cur == typemax(UInt64) && return 0 "),
    dict(id="LR7-O10 qp_statistics(:memory) swaps the two values (KILL OR qp_statistics row `v == [0, -1]`)", file=PP, targets=OS,
         old="        v[1] = UsedMemory()\n        v[2] = FreeMemory()\n",
         new="        v[1] = FreeMemory()\n        v[2] = UsedMemory()\n"),
    dict(id="LR7-O11 initPrologFlags! no longer calls setOSPrologFlags (KILL OR: no cpu_count flag on a setupProlog database)", file=PX, targets=OS,
         old="    setOSPrologFlags(gd)                                                # cpu_count\n",
         new="    nothing                                                             # cpu_count\n"),
]
