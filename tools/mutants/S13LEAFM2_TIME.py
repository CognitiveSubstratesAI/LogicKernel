# ORIGINAL: S13LEAFM2 — packages/clib/time_types.jl against its white-box test. NOT RUN.
T = ["test/library/test_s13leafm2_time_types.jl"]
TARGETS = T
F = 'packages/clib/time_types.jl'

MUTANTS = [
    dict(id='S13LEAFM2-time-1 a new schedule says its scheduler runs', file=F, targets=T,
         old='nothing, nothing, false, Threads.Condition(), false, nothing', new='nothing, nothing, false, Threads.Condition(), true, nothing'),
    dict(id='S13LEAFM2-time-2 a new schedule is stopped', file=F, targets=T,
         old='nothing, nothing, false, Threads.Condition(), false, nothing', new='nothing, nothing, true, Threads.Condition(), false, nothing'),
    dict(id='S13LEAFM2-time-3 a new schedule prints its messages', file=F, targets=T,
         old='Union{Nothing, clib_event{T}}[], ReentrantLock(), false, 0\n', new='Union{Nothing, clib_event{T}}[], ReentrantLock(), false, 1\n'),
    dict(id='S13LEAFM2-time-4 a copy is not remembered', file=F, targets=T,
         old='    stay[s] = y\n', new=''),
    dict(id='S13LEAFM2-time-5 a copy is the schedule itself', file=F, targets=T,
         old='    y = clib_schedule{T}()\n', new='    y = s\n'),
]
