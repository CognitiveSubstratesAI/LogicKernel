# ORIGINAL: S13LOOP2's mutant list: no swipl-devel counterpart.
# tools/mutants/S13LOOP2.py: the mutation battery of S13LOOP2 (the continuation, yield and supervisor arms of
# PL_next_solution_guarded as functions, their `_CS_*` exits). Run ONCE, in CI. Format: tools/mutate_drive.py's
# (`id`, `file`, `old` (EXACTLY once), `new`, `targets`). Written, not run.
L2 = "test/core_lang/test_s13loop2_swipl.jl"
CONT = "test/core_lang/test_cont_run_swipl.jl"
CONTB = "test/core_lang/test_cont_boot_swipl.jl"
YLD = "test/core_lang/test_s13yld_swipl.jl"
TRIEC = "test/core_lang/test_trie_compiled_swipl.jl"
TRIEG = "test/core_lang/test_trie_gen_swipl.jl"
TMIN = "test/core_lang/test_tabling_min_swipl.jl"
TANS = "test/core_lang/test_tabling_answers_swipl.jl"
WRAP = "test/core_lang/test_wrap_swipl.jl"
OLD = [L2, CONT, CONTB, YLD, TRIEC, TRIEG, TMIN, TANS, WRAP]
M20 = ["test/core_lang/test_s13mut20.jl"]     # '$tbl_reset'/6's clause on call_continuation([call(Goal)])
TARGETS = OLD + M20
W = "src/pl-wam.jl"
MUTANTS = [
    dict(id="S13LOOP2-1 c_status ignores _CS_BODY_FAILED (KILL: '$tbl_reset'/6 goes on after an answer was added)",
         file=W, targets=OLD,
         old="    ts_st == _CS_BODY_FAILED && @goto shallow_backtrack        # BODY_FAILED\n",
         new=""),
    dict(id="S13LOOP2-2 c_status does not read DEF for _CS_RESUME (KILL: the wrapped predicate and the continuation run as the caller)",
         file=W, targets=OLD,
         old="    if ts_st == _CS_RESUME                                     # DEF = FR->predicate; NEXT_INSTRUCTION\n",
         new="    if false\n"),
    dict(id="S13LOOP2-3 c_status ignores _CS_TRUST (KILL: every compiled trie)",
         file=W, targets=OLD,
         old="    if ts_st == _CS_TRUST                                      # TRUST_CLAUSE(cref)\n",
         new="    if false\n"),
    dict(id="S13LOOP2-4 I_YIELD's throw is taken for a yield code (KILL: the yield outside an engine)",
         file=W, targets=OLD,
         old="    ts_st != _CS_NO_CODE && return ts_st            # SOLUTION_RETURN((int)code)\n",
         new="    return ts_st\n"),
    dict(id="S13LOOP2-5 I_RESET's _CS_MCALL goes to c_status (KILL: a tabled goal resumed with a list whose element is call(Goal))",
         file=W, targets=M20,
         old="    ts_st != _CS_MCALL && @goto c_status            # I_CALL1, the continuation's code, or THROW_EXCEPTION\n",
         new="    @goto c_status\n"),
    dict(id="S13LOOP2-6 S_TABLED runs the wrapper although the table is complete (KILL: the white-box rows of a complete table)",
         file=W, targets=OLD,
         old="    ts_st = _vmi_s_tabled!(gd, ld, QID, FR, ARGP, PCc, PCl, PC, DEF)   # the body (S13LOOP2: outlined)\n",
         new="    @goto S_CALLWRAPPER\n"),
]
