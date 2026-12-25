# ORIGINAL: S13EF's mutant list — no swipl-devel counterpart.
# tools/mutants/CIFLAG.py — the mutation battery of the `ci_*` flags (S13ED: `ci_set_flag`, `ci_get_flag`, `initClauseIndexing!`,
# `GD->clause_index` and the readers of it in src/pl-index.jl), run ONCE, in CI (.github/workflows/mutation.yml; locally:
# tools/mutate.sh run). The format is tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, optional
# `equivalent` and `targets`. Every KILL names a row of test/db/test_ci_flags_swipl.jl: `cfNN` is a line of the pinned table.
TARGETS = ["test/db/test_ci_flags_swipl.jl"]
T = TARGETS
P = "src/os/pl-prologflag.jl"
I = "src/pl-index.jl"
MUTANTS = [
    dict(id="CIFLAG-S1 ci_set_flag truncates a float flag's value (KILL cf12: ci_max_var_fraction 0.25 reads back 0.0)",
         file=P, targets=T,
         old='''        f = Float32(d)                                  # safe cast''',
         new='''        f = Float32(trunc(d))                           # safe cast'''),
    dict(id="CIFLAG-S2 ci_set_flag writes ci_min_speedup_ratio into min_speedup (KILL cf14: the ratio still reads 3.0)",
         file=P, targets=T,
         old='''            conf.min_speedup_ratio = f''',
         new='''            conf.min_speedup = f'''),
    dict(id="CIFLAG-S3 ci_set_flag writes ci_max_lookahead into min_clauses (KILL cf17: the lookahead still reads 100)",
         file=P, targets=T,
         old='''            conf.max_lookahead = i''',
         new='''            conf.min_clauses = i'''),
    dict(id="CIFLAG-G1 ci_get_flag answers ci_max_lookahead with min_clauses (KILL cf04: 10 for 100)",
         file=P, targets=T,
         old='''return PL_unify_integer(ld, t, conf.max_lookahead)''',
         new='''return PL_unify_integer(ld, t, conf.min_clauses)'''),
    dict(id="CIFLAG-D1 initClauseIndexing! starts min_clauses at 11 (KILL cf05)",
         file=P, targets=T,
         old='''    conf.min_clauses = 10\n''',
         new='''    conf.min_clauses = 11\n'''),
    dict(id="CIFLAG-R1 MIN_CLAUSES_FOR_INDEX ignores the database's value (KILL `LK-ONLY: the ci_* flags decide which indexes a call creates`, g has no index)",
         file=I, targets=T,
         old='''MIN_CLAUSES_FOR_INDEX(conf::clause_index_conf)::Int = conf.min_clauses''',
         new='''MIN_CLAUSES_FOR_INDEX(conf::clause_index_conf)::Int = 10'''),
    dict(id="CIFLAG-R2 MAX_VAR_FRAC ignores the database's value (KILL `LK-ONLY: the ci_* flags decide which indexes a call creates`, b is indexed)",
         file=I, targets=T,
         old='''MAX_VAR_FRAC(conf::clause_index_conf)::Float32 = conf.max_var_fraction''',
         new='''MAX_VAR_FRAC(conf::clause_index_conf)::Float32 = 0.1f0'''),
]
