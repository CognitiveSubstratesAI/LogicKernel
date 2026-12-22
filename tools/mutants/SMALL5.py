# ORIGINAL: SMALL5's mutant list (the pl-util.c and os/pl-option.c functions of commits 738467643 and 99ded5322; no swipl-devel counterpart).
# tools/mutants/SMALL5.py - the mutation battery of SMALL5: pl-util.c procedureName, notImplemented, setInteger (src/pl-proc.jl) with
# PL_not_implemented_proc (src/pl-error.jl), and os/pl-option.c dictopt_ctx (DictOptCtx), dict_option, dict_options and the dict branch of
# PL_scan_options (src/os/pl-option.jl), run ONCE, in CI (.github/workflows/mutation.yml). The format is tools/mutate_drive.py's: `id`,
# `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# TARGETS (D-0238): the two new test files. No src/ line calls procedureName, notImplemented, setInteger, PL_not_implemented_proc, dict_option or
# dict_options (grep of src/*.jl, src/*/*.jl at 2eaa1648a: their definitions, DictOptCtx's, and PL_scan_options' call of dict_options), and no other
# test file passes a dict to PL_scan_options (grep of test/ for PL_put_dict and `_{`: none reaches it), so each file's own rows are the only readers:
# util mutants target test_util_small5.jl, option mutants test_option_dict_small5.jl.
# NO MUTANT (candidates a test cannot see, written without Julia, edit-only lane):
#  - the OPT_UNKNOWN_DEFAULT-less warning mode of dict_option (src/os/pl-option.jl `printMessage(ld, :warning, msg) || return -1`, and
#    dropping the whole `if !HAS_OPT_MODE(ctx.flags, OPT_UNKNOWN_IGNORE)` guard): the unknown key then PRINTS a warning and returns 0, which is what
#    the IGNORE rows see; the test file does not capture the message (a candidate test gap, not an equivalent: the output differs).
#  - `return 0` after the store of a known key: without it the loop goes on and, under flags 0, prints the unknown-option warning for a known key:
#    the same gap.
# A suspicion about a mutant that no row can change is a comment; only a mutant whose reason is certain carries an `equivalent=` field.
# Each `old` was counted by a python scan of this tree (once per file). Written BEFORE `tools/warm.sh fmt`: re-check after it.
U = ["test/core_lang/test_util_small5.jl"]
O = ["test/core_lang/test_option_dict_small5.jl"]
TARGETS = U + O                                 # S15: the baseline list the planner needs (D-0238: older option tests owed at gating)
P = "src/pl-proc.jl"
E = "src/pl-error.jl"
OP = "src/os/pl-option.jl"
MUTANTS = [
    # ---- pl-util.c procedureName (src/pl-proc.jl), aimed by the testset `procedureName`
    # ---- pl-util.c notImplemented, pl-error.c ERR_NOT_IMPLEMENTED_PROC (src/pl-proc.jl, src/pl-error.jl), aimed by the testset `notImplemented`
    dict(id="SMALL5-3 notImplemented answers true", file="src/pl-util.jl", targets=U,
         old='PL_error(ld, ERR_NOT_IMPLEMENTED_PROC, (name, arity))',
         new='(PL_error(ld, ERR_NOT_IMPLEMENTED_PROC, (name, arity)); true)'),
    dict(id="SMALL5-4 notImplemented passes the arity plus one", file="src/pl-util.jl", targets=U,
         old='PL_error(ld, ERR_NOT_IMPLEMENTED_PROC, (name, arity))',
         new='PL_error(ld, ERR_NOT_IMPLEMENTED_PROC, (name, arity + 1))'),
    dict(id="SMALL5-5 PL_not_implemented_proc raises unimplemented/2, not not_implemented/2", file=E, targets=U,
         old='    PL_cons_functor(                                # PL_FUNCTOR, FUNCTOR_not_implemented2, PL_ATOM, ATOM_procedure, …\n        ld, formal, _err_functor(ld, :not_implemented, 2),',
         new='    PL_cons_functor(                                # PL_FUNCTOR, FUNCTOR_not_implemented2, PL_ATOM, ATOM_procedure, …\n        ld, formal, _err_functor(ld, :unimplemented, 2),'),
    dict(id="SMALL5-6 PL_not_implemented_proc names the kind `predicate`, not `procedure`", file=E, targets=U,
         old='''_err_functor(ld, :not_implemented, 2),
        _err_atom(ld, mk_sym(T, :procedure)), pi''',
         new='''_err_functor(ld, :not_implemented, 2),
        _err_atom(ld, mk_sym(T, :predicate)), pi'''),
    dict(id="SMALL5-7 PL_not_implemented_proc builds the indicator with `-`, not `/`", file=E, targets=U,
         old='''        ld, :/, _err_atom(ld, mk_sym(T, Symbol(name))), _err_int(ld, arity)''',
         new='''        ld, :-, _err_atom(ld, mk_sym(T, Symbol(name))), _err_int(ld, arity)'''),
    dict(id="SMALL5-8 PL_not_implemented_proc puts the arity plus one into the indicator", file=E, targets=U,
         old='''        ld, :/, _err_atom(ld, mk_sym(T, Symbol(name))), _err_int(ld, arity)''',
         new='''        ld, :/, _err_atom(ld, mk_sym(T, Symbol(name))), _err_int(ld, arity + 1)'''),
    dict(id="SMALL5-9 PL_not_implemented_proc overrules an older exception (KILL `notImplemented`, `first` stays)", file=E, targets=U,
         old='''    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    pi = _message_term(                             # PL_FUNCTOR, FUNCTOR_divide2''',
         new='''    h = _PL_error_open(ld)
    caller, fid, except, formal, swi = h
    pi = _message_term(                             # PL_FUNCTOR, FUNCTOR_divide2'''),
    # ---- pl-util.c setInteger (src/pl-proc.jl), aimed by the testset `setInteger`
    # ---- os/pl-option.c dict_option (src/os/pl-option.jl), aimed by the testsets `PL_scan_options on a dict` and `dict_option ... directly`
    dict(id="SMALL5-16 dict_option goes on with a key that is no atom (KILL `directly`: the type_error row)", file=OP, targets=O,
         old='''    name = PL_get_atom_ex(ld, key)
    name === nothing && return -1
''',
         new='''    name = PL_get_atom_ex(ld, key)
'''),
    dict(id="SMALL5-17 dict_option stores a value for every key but the one named", file=OP, targets=O,
         old='''enumerate(ctx.specs)
        if sym_key(mk_sym(T, s.name)) == sym_key(name)''',
         new='''enumerate(ctx.specs)
        if sym_key(mk_sym(T, s.name)) != sym_key(name)'''),
    dict(id="SMALL5-18 dict_option goes on after a bad value (the value slot takes it)", file=OP, targets=O,
         old='''            ok || return -1
            ctx.values[n] = v''',
         new='''            ctx.values[n] = v'''),
    dict(id="SMALL5-19 dict_option stores every value in the first slot", file=OP, targets=O,
         old='''            ctx.values[n] = v''',
         new='''            ctx.values[1] = v'''),
    dict(id="SMALL5-20 dict_option treats a flag of IGNORE as the mode that reports unknown keys", file=OP, targets=O,
         old='''    if !HAS_OPT_MODE(ctx.flags, OPT_UNKNOWN_IGNORE)''',
         new='''    if HAS_OPT_MODE(ctx.flags, OPT_UNKNOWN_IGNORE)'''),
    dict(id="SMALL5-21 dict_option raises the domain error only when the mode is not ERROR", file=OP, targets=O,
         old='''        if HAS_OPT_MODE(ctx.flags, OPT_UNKNOWN_ERROR)''',
         new='''        if !HAS_OPT_MODE(ctx.flags, OPT_UNKNOWN_ERROR)'''),
    dict(id="SMALL5-22 dict_option builds the unknown option as Value:Key", file=OP, targets=O,
         old='''_err_functor(ld, :(:), 2), key, value) || return -1''',
         new='''_err_functor(ld, :(:), 2), value, key) || return -1'''),
    dict(id="SMALL5-23 dict_option names another option type in the domain error", file=OP, targets=O,
         old='''            PL_error(ld, ERR_DOMAIN, mk_sym(T, Symbol(ctx.opttype)), kv)''',
         new='''            PL_error(ld, ERR_DOMAIN, mk_sym(T, :option), kv)'''),
    dict(id="SMALL5-24 dict_option answers 0 after the domain error (the scan goes on)", file=OP, targets=O,
         old='''# PL_domain_error(ctx->opttype, kv)
            return -1''',
         new='''# PL_domain_error(ctx->opttype, kv)
            return 0'''),
    dict(id="SMALL5-25 dict_option stops the scan at an unprocessed key", file=OP, targets=O,
         old='''    return 0                                        # unprocessed key''',
         new='''    return -1                                       # unprocessed key'''),
    # ---- os/pl-option.c dict_options, dictopt_ctx (src/os/pl-option.jl)
    dict(id="SMALL5-26 dict_options succeeds when the walk fails", file=OP, targets=O,
         old='''    return pl_for_dict(ld, dict, dict_option, ctx, 0) == 0''',
         new='''    return pl_for_dict(ld, dict, dict_option, ctx, 0) != 0'''),
    dict(id="SMALL5-27 dict_options hands the closure the flags 0 (the mode of the caller is lost)", file=OP, targets=O,
         old='''    ctx = DictOptCtx{T, S}(ld, specs, values, opttype, flags)''',
         new='''    ctx = DictOptCtx{T, S}(ld, specs, values, opttype, 0)'''),
    dict(id="SMALL5-28 dict_options hands the closure another option type name", file=OP, targets=O,
         old='''    ctx = DictOptCtx{T, S}(ld, specs, values, opttype, flags)''',
         new='''    ctx = DictOptCtx{T, S}(ld, specs, values, "option", flags)'''),
    # ---- os/pl-option.c PL_scan_options, the dict branch (src/os/pl-option.jl)
    dict(id="SMALL5-29 PL_scan_options never takes the dict branch", file=OP, targets=O,
         old='''    if PL_is_dict(ld, options)''',
         new='''    if false && PL_is_dict(ld, options)'''),
    dict(id="SMALL5-30 PL_scan_options answers the values of a failed dict scan", file=OP, targets=O,
         old='''dict_options(ld, options, flags, opttype, specs, values) ? values : nothing''',
         new='''dict_options(ld, options, flags, opttype, specs, values) ? values : values'''),
]
