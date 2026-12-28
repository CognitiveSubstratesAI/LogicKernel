# ORIGINAL: S13GETS6's mutant list - a test tool with no twin in swipl-devel.
# The reference `Slock` counts and `Sunlock` gives back (pl-stream.c), and the lock pairs of gc_close_stream and getSingleChar
# (pl-file.c). Written from the files' text, NOT run.
B = ["test/core_lang/test_s13b1c_wb.jl"]
L = ["test/core_text/test_s13gets5_lock.jl"]
N = ["test/core_lang/test_s13mut15.jl"]     # the release slot called directly: the collector goes on after its exception
TARGETS = B + L + N
S = "src/os/pl-stream.jl"
F = "src/os/pl-file.jl"
MUTANTS = [
    dict(id="S13GETS6-1 Sunlock keeps the reference of Slock", file=S, targets=B + L,
         old="    unalloc = Sunreference_free(s)\n",
         new="    unalloc = SIO_REF_COUNT(s.references[]) == 0 && s.erased\n"),
    dict(id="S13GETS6-2 the collector's warning leaves the error stream locked", file=F, targets=B,
         old="                Sunlock(serr)\n",
         new=""),
    dict(id="S13GETS6-3 the collector's warning takes no lock", file=F, targets=N,
         old="                Slock(serr)\n",
         new="\n"),
    dict(id="S13GETS6-4 getSingleChar leaves the stream locked", file=F, targets=L,
         old="    Sunlock(stream)\n    return c\n",
         new="    return c\n"),
    dict(id="S13GETS6-5 getSingleChar takes no lock", file=F, targets=L,
         old="    Slock(stream)\n    Sflush(stream)\n",
         new="    Sflush(stream)\n"),
]
