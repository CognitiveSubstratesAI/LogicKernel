# ORIGINAL: S13RUN3's mutant list — no swipl-devel counterpart.
# tools/mutants/S13RUN3.py — the boot files' imports into `user` move to `system` (src/pl-qlf.jl replay_boot_imports!). Format:
# tools/mutate_drive.py's. NOT RUN when written: no mutant has a verdict yet.
QLF = ["test/files/test_qlf_swipl.jl", "test/db/test_boot_image_swipl.jl"]
T3 = ["test/core_lang/test_thr_t3_class_a_swipl.jl"]
TARGETS = QLF + T3
Q = "src/pl-qlf.jl"

MUTANTS = [
    dict(id="S13RUN3-1 the imports stay in user", file=Q, targets=QLF,
         old="    replay_boot_imports!(gd, ld)                                  # the", new="    # the"),
    dict(id="S13RUN3-2 user keeps the imports as well", file=Q, targets=QLF,
         old="        delete!(user.procedures, k)\n        (flags & PROC_IMPORTED)", new="        (flags & PROC_IMPORTED)"),
    dict(id="S13RUN3-3 the moved import is a strong one", file=Q, targets=QLF,
         old="def, Int(flags & PROC_WEAK)) ||", new="def, 0) ||"),
    dict(id="S13RUN3-4 user's share of the definition stays counted", file=Q, targets=QLF,
         old="        unshareDefinition(def)\n        n += 1\n", new="        n += 1\n"),
    # S13RUN4: the first stacks of a thread below its limit; the message queues of the boot's loads
    dict(id="S13RUN4-1 the limit counts the stacks a thread starts with", file="src/pl-wam.jl", targets=T3,
         old="> max(ld.stacks_limit, STACKS_INITIAL) &&", new="> ld.stacks_limit &&",
         equivalent="src/pl-wam.jl:7784: the size test is only the quick one, `_stacks_over_limit` decides and takes max(ld.stacks_limit, STACKS_INITIAL) itself (src/pl-alloc.jl:646-648); without the term it is asked more often, with the same answer"),
    dict(id="S13RUN4-2 the template keeps the queues' slots", file=Q, targets=QLF[:1],
         old="    empty!(ts.queue_refs)\n", new=""),
    dict(id="S13RUN4-3 the template keeps the queue table", file=Q, targets=QLF[:1],
         old="    ts.queue_table = nothing                                      # made", new="    # made"),
    dict(id="S13RUN4-4 the collections of the boot stay counted", file=Q, targets=QLF[:1],
         old="    gd.atoms.gc = 0  ", new="    # "),
    dict(id="S13RUN4-5 a live queue is dropped", file=Q, targets=QLF[:1],
         old="q === nothing || (q::message_queue{T}).destroyed ||", new="true ||"),
    dict(id="S13RUN4-6 the last atom the boot let go of is kept", file=Q, targets=QLF[:1],
         old="    @atomic ld.atoms_unregistering = UInt64(0) ", new="    # "),
    dict(id="S13RUN4-7 the erased clauses keep a queue's atom", file=Q, targets=QLF[:1],
         old="    pl_garbage_collect_clauses!(gd, ld)\n    freeStacks!(ld)", new="    freeStacks!(ld)"),
]
