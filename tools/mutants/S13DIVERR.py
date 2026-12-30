# ORIGINAL: S13DIVERR's mutant list: what reading src/pl-error.c and src/pl-trace.c line by line repaired.
TRACE1A = "test/core_lang/test_trace1a.jl"
TARGETS = [TRACE1A]

MUTANTS = [
    dict(
        id="S13DIVERR-01 messageToString answers a text with a code above 255 (KILL TRACE1A messageToString)",
        file="src/pl-trace.jl",
        targets=[TRACE1A],
        old="any(>('\\u00ff'), s) && (s = nothing)",
        new="nothing",
    ),
    dict(
        id="S13DIVERR-02 messageToString takes ASCII only (KILL TRACE1A messageToString)",
        file="src/pl-trace.jl",
        targets=[TRACE1A],
        old="any(>('\\u00ff'), s) && (s = nothing)",
        new="any(>('\\u007f'), s) && (s = nothing)",
    ),
]
