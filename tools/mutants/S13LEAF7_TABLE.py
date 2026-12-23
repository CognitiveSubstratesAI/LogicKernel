# ORIGINAL: S13LEAF7 — packages/table/table_types.jl against its white-box test. NOT RUN.
T = ["test/library/test_s13leaf7_table_types.jl"]
TARGETS = T
F = 'packages/table/table_types.jl'

MUTANTS = [
    dict(id='TAB-max', file=F, targets=T,
         old='const MAXTABLES = 100\n', new='const MAXTABLES = 10\n'),
    dict(id='TAB-shared', file=F, targets=T,
         old='    ReentrantLock(), Union{Nothing, tabletag{T}}[], Union',
         new='    ReentrantLock(), Union{Nothing, tabletag{T}}[nothing], Union'),
]
