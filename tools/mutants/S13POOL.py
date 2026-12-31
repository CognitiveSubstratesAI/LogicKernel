"""Mutants of S13POOL (the record pools of the local stack hold what is used and a reserve; src/pl-gc.jl, src/pl-setup.jl, src/pl-wam.jl).

No row takes the length test out of a push: the store behind it has no bounds check of its own.
"""

T = "test/core_lang/test_s13pool_wb.jl"
L = "test/core_lang/test_local_stack.jl"
S = "test/core_lang/test_s13gct6_swipl.jl"
E = "test/thread/test_s13gct10_wb.jl"
B = "test/test_barriers.jl"
TARGETS = [T, L, S, E, B]
G = "src/pl-gc.jl"
P = "src/pl-setup.jl"

MUTANTS = [
    dict(id="S13POOL-M1 a pool holds as many records as fit in the stack (KILL a new engine's pools)", file=G, targets=TARGETS,
         old="    return max(n, min(n + max(_pool_least(pool), n >> 3), most))\n", new="    return max(n, most)\n"),
    dict(id="S13POOL-M2 a trim keeps the records (KILL trim_stacks/0 and the rows after an overflow)", file=P, targets=TARGETS,
         old="        ld.shift_status.blocked == 0 && _trim_pools!(ld)\n", new=""),
    dict(id="S13POOL-M3 a blocked shift cuts the pools (KILL the blocked row)", file=P, targets=TARGETS,
         old="        ld.shift_status.blocked == 0 && _trim_pools!(ld)\n", new="        _trim_pools!(ld)\n"),
    dict(id="S13POOL-M4 a smaller local stack keeps its cells (KILL the length of slots after a trim)", file=G, targets=TARGETS,
         old="        if size < length(ld.slots)\n", new="        if false\n"),
    dict(id="S13POOL-M5 the memory above a vector's length is kept (KILL the rows on ref.mem)", file=G, targets=TARGETS,
         old="        sizehint!(v, length(v); shrink=true)\n", new="        nothing\n"),
    dict(id="S13POOL-M6 the frames grow without the scan lock (KILL the lock rows)", file=G, targets=TARGETS,
         old="""    enterGC(ld)
    try
        _grow_pool!(ld, ld.frames, _pool_size(ld, ld.frames, n))
    finally
        leaveGC(ld)
    end
""", new="""    _grow_pool!(ld, ld.frames, _pool_size(ld, ld.frames, n))
"""),
    dict(id="S13POOL-M7 the other pools wait for the scan lock (KILL the lock row: the task does not end)", file=G, targets=TARGETS,
         old="    _grow_pool!(ld, pool, _pool_size(ld, pool, n))\n",
         new="    enterGC(ld)\n    _grow_pool!(ld, pool, _pool_size(ld, pool, n))\n    leaveGC(ld)\n"),
    dict(id="S13POOL-M8 freed stacks keep every frame record (KILL the freeStacks! row)", file=P, targets=TARGETS,
         old="        _cut_pool!(ld.frames, _pool_least(ld.frames))\n", new=""),
    dict(id="S13POOL-M9 the collection of modules reads a host engine's frames without its lock (KILL the static row)",
         file="src/pl-modul.jl", targets=[B],
         old="""                lock(e.scan_lock)                       # its frames are read: they grow under this lock (`_more_frames!`)
                try
                    markVolatileModules(e, marking)
                finally
                    unlock(e.scan_lock)
                end
""", new="""                markVolatileModules(e, marking)
"""),
    dict(id="S13POOL-M10 the collection of procedures reads a host engine's frames without its lock (KILL the static row)",
         file="src/pl-proc.jl", targets=[B],
         old="""                lock(e.scan_lock)                       # its frames are read: they grow under this lock (`_more_frames!`)
                try
                    markVolatileProcedures(e, marking)
                finally
                    unlock(e.scan_lock)
                end
""", new="""                markVolatileProcedures(e, marking)
"""),
]
