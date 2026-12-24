# ORIGINAL: S13CLOSEN's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CLOSEN.py — the mutation battery of S13CLOSEN: a failed close is reported by `S__close`, before the close
# hooks (src/os/pl-stream.jl). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13cpstr_swipl.jl"]
TARGETS = T

_REPORT = ("    if rval < 0 && (flags & SIO_CLOSE_GC) == 0 && ld !== nothing\n"
           "        Base.invokelatest(reportStreamError, ld, s)\n"
           "    end\n")
_HOOKS = "    run_close_hooks(s)                          # deletes Prolog registration\n"

MUTANTS = [
    dict(id="CLOSEN-1 a failed close is reported after the close hooks: the alias is gone (KILL t29)",
         file="src/os/pl-stream.jl", targets=T, old=_REPORT + _HOOKS, new=_HOOKS + _REPORT),
    dict(id="CLOSEN-2 closeStream does not give Sclose the engine (KILL the forced close testset)",
         file="src/os/pl-file.jl", targets=T,
         old="    rc = Sclose(s, ld)\n    freeStream(ld, s)\n", new="    rc = Sclose(s)\n    freeStream(ld, s)\n"),
]
