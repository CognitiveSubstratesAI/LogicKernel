# ORIGINAL: ported from swipl-devel 1412ce49 ("'$current_prolog_flag'/5 ... enumerating `local` scope without local flags",
# pl-prologflag.c pl_prolog_flag5); the mutant list of the Q8 mirror step — no swipl-devel counterpart.
# tools/mutants/Q8.py — the mutation battery of the Q8 mirror (pl_prolog_flag5: an explicit `local` scope fails before the
# enumerator is made, the state freed), run ONCE, in CI. The format is tools/mutate_drive.py's. Killed by
# test/core_lang/test_prolog_flag_swipl.jl (the scope-argument testset: the `local` query has no answer and leaves no live state).
TARGETS = ["test/core_lang/test_prolog_flag_swipl.jl"]
T = TARGETS
P = "src/os/pl-prologflag.jl"
MUTANTS = [
    dict(id="Q8-M1 an explicit `local` scope does not fail early", file=P, targets=T,
         old="            if e.is_local && ld.prolog_flag_table === nothing   # if ( !LD->prolog_flag.table ) (upstream 1412ce49)\n",
         new="            if false\n"),
    dict(id="Q8-M2 the early failure leaves the state allocated", file=P, targets=T,
         old="""            if e.is_local && ld.prolog_flag_table === nothing   # if ( !LD->prolog_flag.table ) (upstream 1412ce49)
                free_foreign_state!(pool, idx)
""",
         new="""            if e.is_local && ld.prolog_flag_table === nothing   # if ( !LD->prolog_flag.table ) (upstream 1412ce49)
"""),
    dict(id="Q8-M3 the early failure succeeds", file=P, targets=T,
         old="""                free_foreign_state!(pool, idx)
                return FFALSE
            end
        else""",
         new="""                free_foreign_state!(pool, idx)
                return FTRUE
            end
        else"""),
    dict(id="Q8-M4 every named scope fails early (`global` too)", file=P, targets=T,
         old="            if e.is_local && ld.prolog_flag_table === nothing   # if ( !LD->prolog_flag.table ) (upstream 1412ce49)\n",
         new="            if e.explicit_scope\n"),
]
