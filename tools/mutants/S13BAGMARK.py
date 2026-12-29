# tools/mutants/S13BAGMARK.py — the holds of the findall bags' mutex (src/pl-bag.jl) and the push of queue_refs under
# queueTable_mutex (src/pl-thread.jl). Not run when written.
TARGETS = [
    "test/core_lang/test_s13bagmark_wb.jl",
    "test/core_lang/test_baggap1.jl",
    "test/core_lang/test_s13agm2.jl",
    "test/core_lang/test_findall_swipl.jl",
    "test/core_lang/test_bagof_swipl.jl",
    "test/core_lang/test_thr_a20_swipl.jl",
]
B = "src/pl-bag.jl"
TH = "src/pl-thread.jl"
MUTANTS = [
    dict(id='BM-M2 new bag pushed without the mutex (KILL r01)', file=B, targets=TARGETS,
         old='    countingMutexLock(ld.bags_mutex)\n    try\n        push!(ld.bags, bag)                         # LD->bags->bags = bag\n    finally\n        countingMutexUnlock(ld.bags_mutex)\n    end\n',
         new='    push!(ld.bags, bag)                         # LD->bags->bags = bag\n'),
    dict(id='BM-M3 answer pushed without the mutex (KILL r01)', file=B, targets=TARGETS,
         old='    countingMutexLock(ld.bags_mutex)\n    try\n        push!(bag.answers, r)                       # pushRecordSegStack(&bag->answers, r)\n    finally\n        countingMutexUnlock(ld.bags_mutex)\n    end\n',
         new='    push!(bag.answers, r)                       # pushRecordSegStack(&bag->answers, r)\n'),
    dict(id='BM-M4 collect pops without the mutex (KILL r01)', file=B, targets=TARGETS,
         old='            countingMutexLock(ld.bags_mutex)\n            try\n                pop!(bag.answers)                   # popTopOfSegStack(&bag->answers)\n            finally\n                countingMutexUnlock(ld.bags_mutex)\n            end\n',
         new='            pop!(bag.answers)                   # popTopOfSegStack(&bag->answers)\n'),
    dict(id='BM-M5 destroy pops without the mutex (KILL r01)', file=B, targets=TARGETS,
         old='    countingMutexLock(ld.bags_mutex)\n    try\n        pop!(ld.bags)                               # LD->bags->bags = bag->parent\n    finally\n        countingMutexUnlock(ld.bags_mutex)\n    end\n',
         new='    pop!(ld.bags)                               # LD->bags->bags = bag->parent\n'),
    dict(id='BM-M1 markAtomsFindall takes no lock (KILL r02)', file=B, targets=TARGETS,
         old='    countingMutexLock(ld.bags_mutex)                # simpleMutexLock(&state->mutex)\n    try\n        i = length(ld.bags)\n\n        while i >= 1                                    # for( ; bag; bag = bag->parent )\n            bag = ld.bags[i]\n            j = length(bag.answers)\n\n            while j >= 1                                # scanSegStack(&bag->answers, markAtomsAnswers)\n                markAtomsAnswers(ld, bag.answers[j], mark, functors)\n                j -= 1\n            end\n\n            i -= 1\n        end\n    finally\n        countingMutexUnlock(ld.bags_mutex)          # simpleMutexUnlock(&state->mutex)\n    end\n\n',
         new='    i = length(ld.bags)\n\n    while i >= 1                                    # for( ; bag; bag = bag->parent )\n        bag = ld.bags[i]\n        j = length(bag.answers)\n\n        while j >= 1                                # scanSegStack(&bag->answers, markAtomsAnswers)\n            markAtomsAnswers(ld, bag.answers[j], mark, functors)\n            j -= 1\n        end\n\n        i -= 1\n    end\n\n'),
    dict(id='BM-M6 markAtomsFindall keeps the mutex (KILL r02)', file=B, targets=TARGETS,
         old='        countingMutexUnlock(ld.bags_mutex)          # simpleMutexUnlock(&state->mutex)\n',
         new='        nothing\n'),
    dict(id='BM-M7 queue_refs pushed without queueTable_mutex (KILL r06)', file=TH, targets=TARGETS,
         old='    serial = 0\n    lock(ts.queueTable_mutex)                            # markAtomsMessageQueues() reads queue_refs under it\n    try\n        serial = registry_add!(ts.queue_refs, q)         # its own number, not the length: others add too\n    finally\n        unlock(ts.queueTable_mutex)\n    end\n',
         new='    serial = registry_add!(ts.queue_refs, q)\n'),
]
