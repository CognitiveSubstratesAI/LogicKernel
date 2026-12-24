# ORIGINAL: S13VP1's mutant list: no swipl-devel counterpart.
# Mutation battery of the write side of var_prefix (src/pl-write.jl) and of PL_action's BACKTRACE (src/pl-fli.jl). Format: tools/mutate_drive.py's. Run once, in CI.
# NOT RUN: every KILL is an EXPECTATION read off the testset "S13VP1: the write module's var_prefix", none observed.
T = "test/core_text/test_write_class_a_swipl.jl"
WT = [
    T,
    "test/core_text/test_write_swipl.jl",
    "test/core_text/test_write_family_swipl.jl",
    "test/core_text/test_float_write_swipl.jl",
    "test/core_lang/test_write_cells.jl",
]
W = "src/pl-write.jl"
F = "src/pl-fli.jl"
FT = ["test/core_lang/test_fli_api1_cells.jl"]
TB = "src/pl-tabling.jl"
TT = ["test/core_lang/test_tabling_variant_swipl.jl", "test/core_lang/test_tabling_tabling_upstream_a_swipl.jl",
      "test/core_lang/test_tabling_tabling_upstream_c_swipl.jl", "test/core_lang/test_uptest4_clpfd_swipl.jl"]
TARGETS = WT + FT + TT
MUTANTS = [
    dict(id="S13VP1-OP1 out_var_prefix answers 0 again (KILL: `?B` rows)", file=W, targets=WT,
         old="out_var_prefix(options::write_options)::Int = options.m.var_prefix",
         new="out_var_prefix(options::write_options)::Int = 0"),
    dict(id="S13VP1-AT1 atomType forgets the var_prefix (KILL: `Abc` quoted in user)", file=W, targets=WT,
         old="        (var_prefix != 0 && f_is_prolog_var_start(c0) && c0 != var_prefix)\n",
         new="        false\n"),
    dict(id="S13VP1-NS1 needSpace joins ?(a,x) into a?x (KILL: needSpace row)", file=W, targets=WT,
         old="    if prefix != 0 && s.lastc == prefix && f_is_prolog_identifier_continue(c)",
         new="    if false && f_is_prolog_identifier_continue(c)"),
    dict(id="S13VP1-NV1 writeNumberVar writes no prefix before a generated name (KILL: `?B`)", file=W, targets=WT,
         old="        out_var_prefix(options) != 0 && !PutVarPrefix(options) && return -1\n",
         new=""),
    dict(id="S13VP1-NV2 writeNumberVar writes no prefix before a standard name (KILL: `?B`, `?_Z` rows)", file=W,
         targets=WT,
         old="            if !plain && !PutVarPrefix(options)\n",
         new="            if false\n"),
    dict(id="S13VP1-NQ1 \\$needs_quotes ignores the user module's var_prefix (KILL: needs_quotes row)", file=W,
         targets=WT,
         old="        a, MODULE_user(gd).var_prefix, truePrologFlagNoLD(ld, PLFLAG_DOT_IN_ATOM)\n",
         new="        a, 0, truePrologFlagNoLD(ld, PLFLAG_DOT_IN_ATOM)\n"),
    # PL_action(PL_ACTION_BACKTRACE)
    dict(id="S13VP1-BT1 PL_action prints a stack during a collection (KILL: the 3-th collection row)", file=F,
         targets=FT, old="        if ld.gc.status.active                              # gc_status.active\n",
         new="        if false\n"),
    dict(id="S13VP1-BT2 PL_action does not test GD->initialised (KILL: the uninitialised row)", file=F, targets=FT,
         old="elseif gd.bootsession || !gd.initialised", new="elseif gd.bootsession"),
    dict(id="S13VP1-BT3 PL_action does not call PL_backtrace (KILL: the \"No stack??\" row)", file=F, targets=FT,
         old="            PL_backtrace(ld, depth, 0)                      # PL_backtrace(a, 0)\n", new=""),
    # trie_ret_arity / unify_trie_ret
    dict(id="S13VP1-RA1 trie_ret_arity counts an attributed variable twice (KILL: tv_av1)", file=TB, targets=TT,
         old="        isAttVar(_loc_word(ld, vars[i])) && (i += 1)    # skip attribute\n", new=""),
    dict(id="S13VP1-RA2 unify_trie_ret takes the attribute as an argument (KILL: tv_av4 / tv_av3)", file=TB, targets=TT,
         old="        i += isAttVar(c) ? 2 : 1                        # skip attribute\n", new="        i += 1\n"),
]
