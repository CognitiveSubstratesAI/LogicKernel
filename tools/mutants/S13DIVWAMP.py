# ORIGINAL: S13DIVWAM's mutant list for the lines written when print_message/2 raises: no swipl-devel counterpart.
# tools/mutants/S13DIVWAMP.py: rows 13 and 14 of S13DIVWAM, whose test is a file of its own. Format: tools/mutate_drive.py's. Not run.
T = ["test/core_lang/test_s13divwam_print_wb.jl"]
W = "src/pl-wam.jl"
M19 = "test/core_lang/test_s13mut19.jl"     # 13: the ball of T, unwind(abort), needs no quotes
TARGETS = T + [M19]
MUTANTS = [
    dict(id="S13DIVWAM-13 the unprintable exception is written unquoted (KILL test_s13mut19.jl: unwind(thread_exit('S13 a')))",
         file=W, targets=[M19],
         old='                            _query_gd(ld), ld, Suser_error(ld)::IOSTREAM, ld.exception_term,\n                            1200,\n                            PL_WRT_QUOTED | PL_WRT_NEWLINE\n', new="""                            _query_gd(ld), ld, Suser_error(ld)::IOSTREAM, ld.exception_term, 1200,
                            PL_WRT_NEWLINE
"""),
    dict(id="S13DIVWAM-14 the tracer starts without a line when the message raised (KILL: Failed to print exception message)",
         file=W, targets=T,
         old="        if !printMessage(ld, :error, ld.exception_term)\n            Sdprintf(Serror(ld)::IOSTREAM, \"Failed",
         new="        if printMessage(ld, :error, ld.exception_term)\n            Sdprintf(Serror(ld)::IOSTREAM, \"Failed"),
]
