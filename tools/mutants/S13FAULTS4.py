# ORIGINAL: a mutant list - a test tool with no twin in swipl-devel.
# STEP S13FAULTS4: rows that ended without a verdict on 11.1.0, each with only the file that reads the faulted state:
#   T8-M18    cut twice at the job limit on 13 files; b11 of the THR-B1 file reads the message (swipl's error term).
#   FW-D5     cut on 12 files; the framewatch file asks next_environment == 0 after a watched last call.
#   AR1-E99   no verdict (no failing test line) on four files; rows ch1..ch5 of the compiled-arithmetic file.
#   SYNCS-C6  cut at the job limit on the SSL files; test_s13agcpkg_wb.jl asks for the exception of a bound stream.
#   S13DIVTHR3-4 survived: both rows of the T8 file had a creator with the default limit; a third thread has another one.

MUTANTS = [
    dict(
        id='T8-M18 the alias error names another message (KILL b11)',
        file='src/pl-thread.jl',
        old='ld, "", 0, "Alias name already taken", ERR_PERMISSION',
        new='ld, "", 0, "Alias taken", ERR_PERMISSION',
        targets=['test/core_lang/test_thr_b1_swipl.jl'],
    ),
    dict(
        id='FW-D5 I_DEPART: next_environment is not reset to NULL (KILL by a GC after the hook: fw05; test_gc_vmi_state.jl)',
        file='src/pl-wam.jl',
        old='            idw_q.next_environment = 0              # LD->query->next_environment = NULL;',
        new='            nothing                                 # LD->query->next_environment = NULL;',
        targets=['test/core_lang/test_framewatch_swipl.jl'],
    ),
    dict(
        id="AR1-E99 _arith_char_constant: a string's code is one too many (KILL the string row)",
        file='src/pl-comp.jl',
        old='    return Int(n.i)',
        new='    return Int(n.i) + 1',
        targets=['test/core_lang/test_arith_compile_swipl.jl'],
    ),
    dict(
        id='SYNCS-C6 a failed open fails without an error',
        file='packages/ssl/crypto4pl.jl',
        old='return PL_uninstantiation_error(ld, new) ? FTRUE : FFALSE\nend\n\n# PORT: crypto4pl.c pl_crypto_stream_hash_context',
        new='return FFALSE\nend\n\n# PORT: crypto4pl.c pl_crypto_stream_hash_context',
        targets=['test/library/test_s13agcpkg_wb.jl'],
    ),
    dict(
        id="S13DIVTHR3-4 a thread's record gets no limit without the option (KILL T8)",
        file='src/pl-thread.jl',
        old='        info.stack_limit = _stack_limit_bytes(ldold) ',
        new='        _stack_limit_bytes(ldold) ',
        targets=['test/core_lang/test_thr_t8_class_a_swipl.jl'],
    ),
]
TARGETS = [t for m in MUTANTS for t in m["targets"]]

# SYNCS-C6: equivalent, with the code that makes it so
next(x for x in MUTANTS if x["id"].startswith("SYNCS-C6 "))["equivalent"] = (
    "PL_unify_stream has already raised when it fails: src/os/pl-file.jl:1874-1876 raises "
    "uninstantiation_error for a bound term (a free one fails only with a resource error pending), and "
    "the second raise is a no-op, PL_error does not overrule a pending exception (src/pl-error.jl:82-83; "
    "pl-error.c PL_error, 'do not overrule older exception')."
)
