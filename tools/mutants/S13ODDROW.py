# tools/mutants/S13ODDROW.py — the two repairs of the odd-argument rows: '$term_multitons'/2 on a root variable
# (src/pl-prims.jl) and the culprit of '$set_candidate_indexes' with a negative Max (src/pl-proc.jl).
TM = "test/core_lang/test_oddrow_multitons.jl"
CI = "test/db/test_index_leftrows15.jl"
TARGETS = [TM, CI]

MUTANTS = [
    dict(id="S13ODDROW-M1 a root variable past maxcount counts as repeated (KILL '$term_multitons'(_, []))",
         file="src/pl-prims.jl", targets=[TM],
         old="""        (flags & TV_SINGLETON) != 0 || return (0, v0)       # no FIRST_MASK: not shared, dropped, also past maxcount
        maxcount < 1 && return (1, v0)                      # if ( ++count > maxcount ) return count
""",
         new="""        maxcount < 1 && return (1, v0)                      # if ( ++count > maxcount ) return count
        (flags & TV_SINGLETON) != 0 || return (0, v0)       # no FIRST_MASK: not shared, dropped, also past maxcount
"""),
    dict(id="S13ODDROW-M2 the Max given is the culprit (KILL instantiation_error for a negative Max)",
         file="src/pl-proc.jl", targets=[CI],
         old='PL_domain_error(ld, "not_less_than_zero", PL_new_term_ref(ld))  # A3 (see above)',
         new='PL_domain_error(ld, "not_less_than_zero", A2)  # A3 (see above)'),
]
