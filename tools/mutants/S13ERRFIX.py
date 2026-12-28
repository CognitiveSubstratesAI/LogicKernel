# tools/mutants/S13ERRFIX.py - the mutation battery of the repairs that S13ERRDIFF's comparison of the predicates written in C asked for.
# Format: tools/mutate_drive.py's. NOT RUN when written.
IDX = "test/core_lang/test_index_preds_swipl.jl"
TARGETS = [IDX]

MUTANTS = [
    dict(id="S13ERRFIX-1 a predicate without arguments is assessed (KILL ipc54, ipc55)", file="src/pl-index.jl", targets=[IDX],
         old="    ac == 0 && return nothing       # nothing to assess;",
         new="    # nothing to assess;"),
]
