# ORIGINAL: mutants of S13HOT: a goal clause compiles in the engine's compile buffers, so it takes copies of what the buffers hold.
C = 'src/pl-comp.jl'
TARGETS = ['test/core_lang/test_goal_clause.jl', 'test/core_lang/test_metacall_control.jl']
MUTANTS = [
    dict(id='S13HOT-01 the goal clause keeps the buffers\' codes', file=C,
         old='    gcodes = copy(ci.codes)', new='    gcodes = ci.codes', targets=TARGETS),
    dict(id='S13HOT-02 the goal clause keeps the buffers\' literals', file=C,
         old='    gliterals = copy(ci.literals)', new='    gliterals = ci.literals', targets=['test/core_lang/test_goal_clause.jl']),
]
