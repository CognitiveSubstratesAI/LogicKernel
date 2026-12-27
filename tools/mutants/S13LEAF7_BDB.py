# ORIGINAL: S13LEAF7 — packages/bdb/bdb4pl_types.jl against its white-box test. NOT RUN.
T = ["test/library/test_s13leaf7_bdb4pl_types.jl"]
TARGETS = T
F = 'packages/bdb/bdb4pl_types.jl'

MUTANTS = [
    dict(id='BDB-clong', file=F, targets=T,
         old='const D_CLONG = 4\n', new='const D_CLONG = 5\n'),
    dict(id='BDB-env', file=F, targets=T,
         old='        dbenvh(C_NULL, word(0), 0, UInt32(0), 0, nothing), ReentrantLock()\n',
         new='        dbenvh(C_NULL, word(1), 0, UInt32(0), 0, nothing), ReentrantLock()\n'),
    dict(id='BDB-pad', file=F, targets=T,
         old='    flags::UInt32\n    pad::UInt32\nend\n', new='    flags::UInt32\n    pad::UInt64\nend\n'),
]
