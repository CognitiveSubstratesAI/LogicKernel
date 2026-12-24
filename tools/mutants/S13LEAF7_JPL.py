# ORIGINAL: S13LEAF7 — packages/jpl/jpl_types.jl against its white-box test. NOT RUN.
T = ["test/library/test_s13leaf7_jpl_types.jl"]
TARGETS = T
F = 'packages/jpl/jpl_types.jl'

MUTANTS = [
    dict(id='JPL-jchar', file=F, targets=T,
         old='const jchar = UInt16\n', new='const jchar = UInt8\n'),
    dict(id='JPL-raw', file=F, targets=T,
         old='const JPL_INIT_RAW = 101\n', new='const JPL_INIT_RAW = 102\n'),
    dict(id='JPL-xrs', file=F, targets=T,
         old='const jvm_ia = ("-Xrs",)\n', new='const jvm_ia = ()\n'),
    dict(id='JPL-syntax', file=F, targets=T,
         old='        JPL_SYNTAX_UNDEFINED, Threads.Condition()', new='        0, Threads.Condition()'),
]
