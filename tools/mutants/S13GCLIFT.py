# ORIGINAL: S13GCLIFT's mutant list — the thread that collects handles ends a dropped engine, and the marking of the main thread's queue (src/pl-thread.jl).
# Format: tools/mutate_drive.py's. Verdicts: the battery has not run.
TH = 'src/pl-thread.jl'
TARGETS = ['test/core_lang/test_thra24_swipl.jl', 'test/core_lang/test_thra23_swipl.jl', 'test/core_lang/test_s02_eng_swipl.jl',
           'test/core_lang/test_s13agm2.jl', 'test/core_lang/test_thr_a20_swipl.jl']
MUTANTS = [
    dict(id='S13GCLIFT-M1 the collector of handles has no destroy_interactor', file=TH,
         old='t = Task(() -> thread_gc_loop(gd, destroy))', new='t = Task(() -> thread_gc_loop(gd))'),
    dict(id='S13GCLIFT-M2 the dropped engine is not destroyed', file=TH,
         old='destroy = (h, gc::Bool, unlock::Bool) -> destroy_interactor!(gd, h, gc, unlock)',
         new='destroy = (h, gc::Bool, unlock::Bool) -> nothing'),
    dict(id='S13GCLIFT-M3 the queue of the main thread is not marked (S13GCQ)', file=TH,
         old='q = ld.GD === nothing ? ld.thread_messages : _thread_queue(ld)', new='q = ld.thread_messages'),
]
