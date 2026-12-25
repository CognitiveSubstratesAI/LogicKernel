# ORIGINAL: mutants of S13R5F5: `listBlocked` without an argument (src/pl-setup.jl). The lists and the text are INIT18's (INIT18-L1..L6).
T = ["test/core_lang/test_init18_swipl.jl"]
TARGETS = list(T)

MUTANTS = [
    dict(id="S13R5F5-B1 listBlocked() writes to the standard output (KILL 'listBlocked': the text on stderr)",
         file="src/pl-setup.jl", targets=T,
         old="listBlocked(_std_io(Base.stderr, 2))",
         new="listBlocked(_std_io(Base.stdout, 1))"),
]
