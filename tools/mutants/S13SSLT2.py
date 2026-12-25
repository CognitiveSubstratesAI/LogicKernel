# ORIGINAL: S13SSLT2's mutant list — no swipl-devel counterpart.
# tools/mutants/S13SSLT2.py — the mutation battery of S13SSLT2 (packages/ssl/ssl4pl.jl). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13sslt_wb.jl"]
TARGETS = T
R = "packages/ssl/ssl4pl.jl"

M = [
    ("1 the closure gets another SSL term", "PL_put_atom_api(ld, av + 1, config.atom)\n    if error_unknown",
     "PL_put_atom_api(ld, av + 2, config.atom)\n    if error_unknown"),
    ("2 an unknown error is passed as a bare atom", "    if error_unknown\n        val = PL_unify_term(",
     "    if !error_unknown\n        val = PL_unify_term("),
    ("3 the answer of the closure is inverted", "    PL_close_foreign_frame(ld, fid)\n\n    return val\nend",
     "    PL_close_foreign_frame(ld, fid)\n\n    return !val\nend"),
    ("4 an exception of the closure is caught",
     "config.gd, ld, config.cb_cert_verify.var\"module\", PL_Q_PASS_EXCEPTION,",
     "config.gd, ld, config.cb_cert_verify.var\"module\", PL_Q_CATCH_EXCEPTION,"),
    ("5 the pending exception is not answered",
     "Libc.strerror(e)),\n        PL_VARIABLE\n    )\n        return ex\n    end\n\n    return PL_exception(ld, 0)",
     "Libc.strerror(e)),\n        PL_VARIABLE\n    )\n        return ex\n    end\n\n    return term_t(0)"),
    ("6 the seconds of a GeneralizedTime are dropped", "time_tm[1] = digit(10) * 10 + digit(11)     # tm_sec",
     "time_tm[1] = 0                              # tm_sec"),
    ("7 a short GeneralizedTime is taken", "        if len < 13\n", "        if len < 12\n"),
]
MUTANTS = [
    dict(id="SSLT2-" + i, file=R, targets=T, old=old, new=new) for (i, old, new) in M
]
