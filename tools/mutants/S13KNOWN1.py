# S13KNOWN1: rows that pinned an answer of ours which was not swipl's; the repairs, faulted (NOT RUN when written).
TARGETS = ["test/core_lang/test_q10_swipl.jl"]

MUTANTS = [
    dict(id='S13KNOWN1-1 _set_stack_limit_bytes!: the bytes past the last word are dropped',
         file='src/pl-thread.jl', targets=TARGETS, old='    ld.stacks_limit_rest = limit % 8\n',
         new='    ld.stacks_limit_rest = 0\n'),
]
