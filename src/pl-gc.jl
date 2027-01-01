# UPSTREAM: swipl-devel src/pl-gc.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-gc.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-proc.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-fli.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-fli.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-incl.h @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): structure only, d755bdc4 — pl-gc.c: cell-tag access behind pl-data.h macros, no change of value, order, error or side effect.
# What the kernel takes from SWI-Prolog's garbage collector (pl-gc.c, pl-gc.h): finding the
# generations the predicates are being executed in, for clause GC, growing the local stack, and
# (since V9f) `clearUninitialisedVarsFrame`. Since G1 the stack collector itself is the kernel's too: this file keeps the
# statistics and the scheduler (`gc_stat_start!`, `gc_stat_end!`, `considerGarbageCollect`), the safe-point hook (`considerGC`), the
# virtual signals (`raiseSignal`) and `makeMoreStackSpace`; the mark phase is src/pl-gcmark.jl and src/pl-gcwalk.jl, the trail and
# the sweep src/pl-gctrail.jl and src/pl-gcsweep.jl, the compaction src/pl-gccompact.jl, the driver `garbageCollect` and the VM state
# src/pl-gcdriver.jl. Stack SHIFTING is `growStacks` here and `shiftTightStacks!` in the driver (the stacks are Julia vectors, no `update_pointers`).
# NOT PORTED, the B rows of the port queue (read at the pin 18168e62, LEFTROWS14c; the stacks are Julia vectors, positions are offsets):
#   * debug builds only: `$check_stacks/1`, `check_mark` and `check_new_arguments` (the `O_DEBUG || O_MAINTENANCE` block, :3912-4303;
#     `checkStacks` is the one note on it, below), `do_check_relocation`, `do_relocated_cell` and `printNotRelocated` (`#if O_DEBUG`, :390-520,
#     the `DEBUGGING(CHK_SECURE)` bookkeeping of `check_table`): none exists in the release build.
#   * pointer relocation of a stack shift: `update_gpointer`, `update_lgpointer`, `update_global`, `update_gvars`, `update_new_arguments` and the
#     other `update_*`: nothing moves when a stack grows here (see `grow_stacks!`), so no pointer is updated.
#   * `push_marked`: the push on `LD->cycle.vstack`, a local `Vector{Int}` in `mergeTrailedAssignments` (src/pl-gcwalk.jl, its DIVERGES).

# PORT: pl-gc.c is_pointer_like
# DIVERGES: upstream's argument is a `void *` and the test is on its address: not NULL and aligned to the pointer size (a word that is
# neither is a stale frame slot, not a `Definition`). A `Definition` here is a Julia object, not an address, so there is no alignment to
# test and the one arm that can fail is the NULL one: `nothing` is false, a `Definition` is true. The `Int` method is the C expression
# on an address, as written (`ptr && ((intptr_t)ptr&mask) == 0`).
"Is `ptr` a non-NULL, pointer-aligned address (pl-gc.c `is_pointer_like`)?"
function is_pointer_like(ptr::Int)::Bool
    mask = @static if Sys.WORD_SIZE == 32
        0x3                                         # `#if SIZEOF_VOIDP == 4`
    elseif Sys.WORD_SIZE == 64
        0x7                                         # `#elif SIZEOF_VOIDP == 8`
    else
        error("Unknown pointer size")               # `#error "Unknown pointer size"`
    end
    return ptr != 0 && (ptr & mask) == 0
end
# PORT: pl-proc.c is_pointer_like_def as is_pointer_like
is_pointer_like(ptr::Union{Nothing, Definition})::Bool = ptr !== nothing

# ORIGINAL: upstream's plain store of a frame's generation and its re-check of the global one may pass each other in the processor
# (x86 and ARM let a load overtake an earlier store), so a clause GC could read the frame before the store arrives while the owner
# read the generation before the GC's start. A full barrier in every call would close it at a cost to the call; the kernel's
# `membarrier(2)` puts the barrier into every running thread of this process from the collector's side only. Where the system has none
# (another system, a refused call) nothing is done and the window is upstream's.
"Run a full memory barrier on every running thread of the process (Linux `membarrier(2)`, private expedited); whether it was done."
function _membarrier()::Bool
    @static if Sys.islinux() && Sys.ARCH in (:x86_64, :aarch64)
        nr = Clong(Sys.ARCH === :x86_64 ? 324 : 283)                # __NR_membarrier
        # MEMBARRIER_CMD_REGISTER_PRIVATE_EXPEDITED (1<<4), then MEMBARRIER_CMD_PRIVATE_EXPEDITED (1<<3)
        ccall((:syscall, LIBC), Clong, (Clong, Clong, Clong, Clong), nr, 16, 0, 0) == 0 ||
            return false
        return ccall((:syscall, LIBC), Clong, (Clong, Clong, Clong, Clong), nr, 8, 0, 0) ==
               0
    else
        return false
    end
end

# NOT PORTED: `checkGCWalk` and its `gc_walk_ignored` (11.1.0), a check at the start of an `O_DEBUG` build that `walk_and_mark` knows every VM
# instruction with a variable argument: a release build, which the oracle is, has neither.

# PORT: pl-gc.c markPredicatesInEnvironments
# SYNC: 11.1.0 1c5374679 (a thread that is exiting), 69964b897 (the frame at `lTop`)
# DIVERGES: walks the live FRAME RECORDS where upstream scans every word of the local stack below
# `lTop` for a frame (`isFrame`) — the records are the frames. The one record above `lTop` (the frame a call is filling, src/pl-wam.jl
# `pushFrame!`) is marked too: its generation may be set before `lTop` is raised over it. `ld` may be another, RUNNING engine, read in
# place as upstream's: its `scan_lock` is held (`forThreadLocalDataUnsuspended`), so the vector does not grow; a frame pushed or
# given a new generation after the marking started runs at the start generation or later (`setGenerationFrame`, `_membarrier`).
# `tr_starts` (upstream's `ctx`, `nothing` where the caller has none) gets the generation of a running transaction (pl-gc.c:5903). `erased_skipped` is `ld.clauses_erased_skipped`, counted by `visibleClauseCNT` (S99-CGC; not by the clause index's forms). Then, as upstream, the predicates
# referenced explicitly (`markAccessedPredicates`): clause/2 and retract/1 (foreign predicates since
# NF2, and their sinks) reference theirs with `pushPredicateAccessObj!`. The test of the frame's predicate is upstream's
# `is_pointer_like(def) && lookupHTablePP(...)`, `is_pointer_like` above (a Julia reference has no alignment: only the NULL arm remains).
"Record the generations every predicate is being run or accessed in, for clause GC (pl-gc.c)."
function markPredicatesInEnvironments!(
    ld::PL_local_data{T}, gd::PL_global_data{T},
    tr_starts::Union{Nothing, Vector{gen_t}}=nothing
)::Nothing where {T}
    (@atomic ld.magic) == 0 && return nothing       # thread is exiting; see freePrologThread()

    gen_start = ld.transaction.gen_start
    if gen_start != 0                               # if ( ld->transaction.gen_start )
        PL_LOCK(gd, L_TABLE)
        try
            for ddi in values(gd.procedures_dirty)
                ddi_add_access_gen!(gd, ddi, gen_start)
            end
        finally
            PL_UNLOCK(gd, L_TABLE)
        end
        tr_starts === nothing || push!(tr_starts, ld.transaction.generation)    # addBuffer(tr_starts, ...)
    end

    for i in 1:ld.nframes
        fr = ld.frames[i]
        if isFrame(fr)
            def = fr.predicate
            PL_LOCK(gd, L_TABLE)                        # the dirty table is a Dict (`unregisterDirtyDefinition!`)
            ddi = try
                if is_pointer_like(def)
                    get(gd.procedures_dirty, def::Definition{T}, nothing)
                else
                    nothing
                end
            finally
                PL_UNLOCK(gd, L_TABLE)
            end
            if ddi !== nothing
                gen = generationFrame(fr)
                ddi_add_access_gen!(gd, ddi, gen)
            end
        end
    end

    ld.clauses_erased_skipped = 0                   # ld->clauses.erased_skipped = 0
    markAccessedPredicates!(ld, gd)
    return nothing
end

# PORT: pl-gc.c makeMoreStackSpace
# DIVERGES: `Stack s` is a name; `garbageCollect`'s `boolex_t` is read as the C reads it, true when non-zero, and `vmi_state_of` is `considerGC`'s. The
# request is one position where upstream's is one byte (see `growStacks`). `MEMORY_OVERFLOW` is Julia's `OutOfMemoryError` (`raiseStackOverflow`).
"Make room after `overflow`: the spare while an exception is processed, a collection, a larger stack; else raise it and return false (pl-gc.c `makeMoreStackSpace`)."
function makeMoreStackSpace(ld::PL_local_data, overflow::boolex_t, flags::Int)::Bool
    s = :local
    gc_reason = 0                                   # unsigned int gc_reason = 0;

    if overflow == LOCAL_OVERFLOW                   # switch(overflow)
        s = :local
    elseif overflow == GLOBAL_OVERFLOW
        s = :global
        gc_reason = Int(GC_GLOBAL_OVERFLOW)
    elseif overflow == TRAIL_OVERFLOW
        s = :trail
        gc_reason = Int(GC_TRAIL_OVERFLOW)
    else                                            # default: assert(0); return false;
        @assert false "makeMoreStackSpace: $(overflow)"
        return false
    end

    if ld.exception_processing && _enableSpareStack!(ld, s, true)
        return true
    end

    if ld.gc.inferences != ld.statistics.inferences &&
        (flags & ALLOW_GC) != 0 &&
        gc_reason != 0 &&
        garbageCollect(ld, gc_reason; vmi_state_of=get_vmi_state) != BOOLEX_FALSE
        return true
    end

    if (flags & (ALLOW_SHIFT | ALLOW_GC)) != 0
        l = overflow == LOCAL_OVERFLOW ? 1 : 0      # switch(overflow)
        g = overflow == GLOBAL_OVERFLOW ? 1 : 0
        t = overflow == TRAIL_OVERFLOW ? 1 : 0

        oldsize = _size_stack(ld, s)                # sizeStackP(s)

        rc = growStacks(ld, l, g, t)
        if rc == BOOLEX_TRUE
            newsize = _size_stack(ld, s)            # sizeStackP(s)

            if newsize > oldsize                    # See (*) upstream
                return true
            end
        elseif Int(rc) < 0
            return raiseStackOverflow(ld, rc)
        end
    end

    return raiseStackOverflow(ld, overflow)
end

# ORIGINAL: `enableSpareStack(s, always)` for a stack given by its name (src/pl-alloc.jl has one function per stack).
"Release the spare of the stack `which`; whether it did (pl-alloc.c `enableSpareStack`)."
function _enableSpareStack!(ld::PL_local_data, which::Symbol, always::Bool)::Bool
    which === :local && return enableSpareStack!(ld, always)
    which === :global && return enableSpareStack_global!(ld, always)
    return enableSpareStack_trail!(ld, always)
end

# ── the stack collector's safe-point hook (G1-GC, piece G1-2; docs/g1gc_safe_points.md) ─────────────
# (`considerGarbageCollect`, the scheduler, is below, with the statistics; `garbageCollect`, the driver, is in src/pl-gcdriver.jl)

# ORIGINAL: the hook of a SAFE ALLOW_GC site (pl-gc.c:4707-4719 `f_ensureStackSpace`'s "consider, collect" half); `ensureGlobalSpace` calls it only
# when `flags & ALLOW_GC` and the area is full or `ld.gc_force` is set (the model of `FAKE_GC`, pl-vmi.c:238-251, never defined at the pin). Under
# `gc_force` it records `site` in `ld.gc_safe_hits` and collects; otherwise only `considerGarbageCollect` decides. True iff a collection ran.
"The safe-point hook: run the collector for `reason` at the audited `site` when `flags` allow it and one is due (or forced); true iff one ran."
function considerGC(ld::PL_local_data, flags::Int, reason::Integer, site::Symbol)::Bool
    (flags & ALLOW_GC) == 0 && return false                 # G1-GC safe point: only a site that passed ALLOW_GC
    if ld.gc_force                                          # G1-GC safe point: FAKE_GC's model
        push!(ld.gc_safe_hits, site)
    elseif !considerGarbageCollect(ld, nothing)             # considerGarbageCollect(NULL)
        return false
    end
    return garbageCollect(ld, Int(reason); vmi_state_of=get_vmi_state) == BOOLEX_TRUE   # garbageCollect(reason): the GC_* constants are unsigned hex literals, `Int` here
end

# ── the stack shifter's sizes (G1-D: pl-gc.c:5211-5416 at 18168e62) ─────────────────────────────────────────────────
# Units: upstream's sizes are BYTES, the kernel's are POSITIONS (words); `grow_stacks!`'s limit arm computes in bytes so its rounding
# (`uglobal/GLOBAL_TRAIL_RATIO`, `ROUND(…, 4096)`, the double `f`) is upstream's to the byte. The three stacks, as `grow_stacks` sees them
# (inside `growStacks`, after `include_spare_stack` and `gBase--; gMax++; tMax++`, pl-gc.c:5629-5631):
#   local:  size `lMax + local_spare`, used `lTop`;
#   global: size `global_size + STACK_NALLOC_SLACK` (the allocation: `stack_nrealloc` adds the slack), used `gTop + 1` (the MARK_MASK word
#           below `gBase`, pl-setup.c:1504 `*gBase++ = MARK_MASK`);
#   trail:  size `trail_size + STACK_NALLOC_SLACK`, used `length(ld.trail)`.

# PORT: pl-incl.h GROW_TRIM
# DIVERGES: a request is a count of positions (an `Int`), so upstream's `((size_t)-1)` is -1; in `grow_stacks!`'s byte arithmetic it is
# the byte count -1 again (upstream's unsigned wrap of `needStack(s) + GROW_TRIM`).
"The request that shrinks a stack to the size nearest above its use (pl-incl.h `GROW_TRIM`, `(size_t)-1`)."
const GROW_TRIM = -1

# PORT: pl-incl.h GLOBAL_TRAIL_RATIO
"The share of the global stack's need `grow_stacks` charges to the trail as well (pl-incl.h:2672 `GLOBAL_TRAIL_RATIO`)."
const GLOBAL_TRAIL_RATIO = 6

# ORIGINAL (G1-D; plan question 1 of evidence/GCPLAN1/plan.md, derived from the C at 18168e62): the room upstream's allocator adds to a
# stack it allocates, in positions. `stack_nalloc`/`stack_nrealloc` are `tmp_nalloc`/`tmp_nrealloc` (pl-alloc.c:1589-1596), whose mmap
# branch (pl-alloc.c:1320-1339, `MMAP_STACK`: every POSIX build) returns `roundpgsize(req + SA_OFFSET) - SA_OFFSET`: for a page-multiple
# request (every size `grow_stacks` asks for: a power of two of at least SMALLSTACK, or `ROUND(…, 4096)`) that is `req + 4096 - 16`
# (page 4096, `SA_OFFSET` = `offsetof(map_region, data)` = 16). The global stack takes it (`gsize = stack_nrealloc(gb, lsize+gsize) - lsize`,
# pl-gc.c:5489; `iglobal = stack_nalloc(iglobal+ilocal) - ilocal`, pl-setup.c:1610), the trail too (`tsize = stack_nrealloc(tb, tsize)`,
# pl-gc.c:5470; pl-setup.c:1608), the local stack not (it lies in the global stack's block). With `init_stack`'s spares and
# `initPrologStacks`' `gBase++; gMax--; tMax--` (pl-setup.c:1504-1506) this gives the three offsets swipl's `statistics/2` shows
# (evidence/GCPLAN1/plan.md section 6): local `2^k - (512*8 + LOCAL_MARGIN)` = `2^k - 12424`; global `2^k + 4080 - 4096 - 16` =
# `2^k - 32`; trail `2^k + 4080 - 2048 - 8` = `2^k + 2024`. A page other than 4096 bytes updates it (upstream's too).
"The words upstream's stack allocator adds to a page-multiple stack request (pl-alloc.c `tmp_nalloc`: page 4096, header 16 bytes)."
const STACK_NALLOC_SLACK = (4096 - 16) ÷ 8

# setup:1589 `s->min_free = 256*sizeof(word)` (the local stack's is `LOCAL_MARGIN`, pl-setup.c:1638).
"The `min_free` a stack starts with, in positions (pl-setup.c `init_stack`)."
const STACK_MIN_FREE = 256

# ORIGINAL (G1-D): the stacks' `sizeStackP`, `usedStackP` and `min_free`/`def_spare` as `grow_stacks` reads them (see the head of this section).
"The size of the stack `which` (`:local`, `:global`, `:trail`) as `grow_stacks` sees it, in positions (pl-incl.h `sizeStackP`)."
function _sizeStackP(ld::PL_local_data, which::Symbol)::Int
    which === :local && return ld.lMax + ld.local_spare
    which === :global && return ld.global_size + STACK_NALLOC_SLACK
    return ld.trail_size + STACK_NALLOC_SLACK
end
"The positions in use on the stack `which` as `grow_stacks` sees it (pl-incl.h `usedStackP`)."
function _usedStackP(ld::PL_local_data, which::Symbol)::Int
    which === :local && return ld.lTop
    which === :global && return ld.gTop + 1 + ld.gblob     # the blobs upstream lays below gTop
    return length(ld.trail)
end
"`s->min_free` of the stack `which`, in positions."
function _min_free(ld::PL_local_data, which::Symbol)::Int
    which === :local && return ld.gc.local_policy.min_free
    which === :global && return ld.gc.global_policy.min_free
    return ld.gc.trail_policy.min_free
end
"`s->def_spare` of the stack `which`, in positions."
function _def_spare(ld::PL_local_data, which::Symbol)::Int
    which === :local && return ld.local_def_spare
    which === :global && return ld.global_def_spare
    return ld.trail_def_spare
end
"`s->def_spare - s->spare` of the stack `which`, in positions."
function _spare_gap(ld::PL_local_data, which::Symbol)::Int
    which === :local && return ld.local_def_spare - ld.local_spare
    which === :global && return ld.global_def_spare - ld.global_spare
    return ld.trail_def_spare - ld.trail_spare
end
"`roomStackP(s)` of the stack `which`, in positions."
function _roomStackP(ld::PL_local_data, which::Symbol)::Int
    which === :local && return ld.lMax - ld.lTop
    which === :global && return _globalMax(ld) - ld.gTop
    return _trailMax(ld) - length(ld.trail)
end
"`s->min_free + s->def_spare` of the stack `which`, in positions."
_stack_reserve(ld::PL_local_data, which::Symbol)::Int =
    _min_free(ld, which) + _def_spare(ld, which)

# PORT: pl-gc.c nextStackSizeAbove
# (pl-gc.c:5221-5262 at 18168e62; the `SWIPL_STACK_INCREMENT` branch is `O_DEBUG` + `CHK_SECURE`, a release build has none)
# DIVERGES: in positions: `2 << MSB(n)` of a word count is the byte count's divided by 8, and `SMALLSTACK` (32 K bytes) is 4096 positions.
"The next stack size above `n` positions: a power of two, at least SMALLSTACK (pl-gc.c `nextStackSizeAbove`)."
function nextStackSizeAbove(n::Int)::Int
    size = 2 << MSB64(Int64(n))                     # size = (size_t)2 << MSB(n);
    if size < SMALLSTACK ÷ 8                        # if ( size < SMALLSTACK )
        size = SMALLSTACK ÷ 8                       #   size = SMALLSTACK;
    end
    return size
end

# PORT: pl-gc.c nextStackSize
# (pl-gc.c:5271-5290 at 18168e62)
# DIVERGES: the stack is named (`which`), its fields are the kernel's (`_sizeStackP`, `_usedStackP`, `_stack_reserve`), in positions.
"The next size of the stack `which` that leaves `minfree` positions free, or its trimmed size for `GROW_TRIM` (pl-gc.c `nextStackSize`)."
function nextStackSize(ld::PL_local_data, which::Symbol, minfree::Int)::Int
    if minfree == GROW_TRIM
        size = nextStackSizeAbove(_usedStackP(ld, which) + _stack_reserve(ld, which))   # usedStackP(s) + s->min_free + s->def_spare
        if size > _sizeStackP(ld, which)
            size = _sizeStackP(ld, which)
        end
    else
        needed = _sizeStackP(ld, which) + minfree + _stack_reserve(ld, which)   # sizeStackP(s) + minfree + s->min_free + s->def_spare
        over = _usedStackP(ld, which) - _sizeStackP(ld, which)
        if over > 0                                 # if ( s->top > s->max )
            needed += over                          #   needed += (char*)s->top - (char*)s->max;
        end
        size = nextStackSizeAbove(needed)
    end
    return size
end

# PORT: pl-gc.c new_stack_size
# (pl-gc.c:5304-5318 at 18168e62)
# DIVERGES: returns `(newsize, requested)` for `rc` and `*newsize`; upstream's `s->overflow_id` (when `nextStackSize` answers 0) cannot
# arise: the size is at least SMALLSTACK.
"The new size of the stack `which` for `request` (0: as before) and whether one was asked for (pl-gc.c `new_stack_size`)."
function new_stack_size(ld::PL_local_data, which::Symbol, request::Int)::Tuple{Int, Bool}
    if request != 0
        return (nextStackSize(ld, which, request), true)
    end
    return (_sizeStackP(ld, which), false)          # *newsize = sizeStackP(s); return false;
end

# PORT: pl-gc.c needStack
# (pl-gc.c:5321-5324 at 18168e62)
"What the stack `which` needs: its use, `min_free` and `def_spare`, in positions (pl-gc.c `needStack`)."
needStack(ld::PL_local_data, which::Symbol)::Int =
    _usedStackP(ld, which) + _stack_reserve(ld, which)

"A request of `r` positions in bytes, `GROW_TRIM` as upstream's unsigned -1 adds it."
_request_bytes(r::Int)::Int = r == GROW_TRIM ? -1 : 8 * r

# ORIGINAL: `s->base` as `PrintStackParms` shows it. The global stack and the trail are the vectors `ld.gstack` and `ld.trail`; the word below `gBase`
# (`MARK_MASK`) is not stored, its address is. The local stack is not one block here (cells and record pools): it is shown where upstream has it, right
# behind the global stack.
"The address of the first word of the stack `which` (pl-incl.h `struct stack`, field `base`)."
function _stackBase(ld::PL_local_data, which::Symbol)::UInt64
    which === :trail && return UInt64(pointer(ld.trail))
    gb = UInt64(pointer(ld.gstack)) - sizeof(word)
    which === :global && return gb
    return gb + UInt64(8 * _sizeStackP(ld, :global))
end

# PORT: pl-gc.c PrintStackParms
# DIVERGES: the stack is named, its fields are `_stackBase`, `_sizeStackP` and `_usedStackP`; `max` is the modelled one (see the head of this section);
# `newsize` is in bytes.
"Write one line on the stack `which`: its range, size and use, and the range and size it gets (pl-gc.c `PrintStackParms`)."
function PrintStackParms(
    ld::PL_local_data, which::Symbol, newbase::UInt64, newsize::Int
)::Nothing
    serror = Serror(ld)::IOSTREAM
    base = _stackBase(ld, which)
    osize = 8 * _sizeStackP(ld, which)              # diffPointers(s->max, s->base)
    oused = 8 * _usedStackP(ld, which)              # diffPointers(s->top, s->base)
    max = base + UInt64(osize)
    newmax = newbase + UInt64(newsize)
    ofill = (oused * 100.0) / Float64(osize)

    Sdprintf(
        serror, "%-6s: %p...%p [%zd] (%f%%) --> ",
        String(which), base, max, osize, ofill
    )
    if base == newbase && max == newmax
        Sdprintf(serror, "(no change)\n")
    else
        perc = (newsize * 100.0) / Float64(osize)
        Sdprintf(serror, "%p...%p [%zd] (%f%%)\n", newbase, newmax, newsize, perc)
    end
    return nothing
end

# PORT: pl-gc.c grow_stacks as grow_stacks!
# (pl-gc.c:5345-5575 at 18168e62)
# DIVERGES: the sizes are set, nothing is moved: positions are offsets and records are indices, so `get_vmi_state`, `update_stacks` and
# `restore_vmi_state` have no work. The local stack's cells get its new size, more or fewer (`_realloc_local!`); its record pools hold what is
# used and a reserve, whatever the size (`_more_records!`, `_trim_pools!`); the global
# stack's and the trail's sizes are the modelled `global_size` / `trail_size` (their vectors grow on demand). `unblockGC`, `unblockSignals` and
# `leaveGC` are `finally`s (a Julia exception must not leave them out).
"Set the three stacks' sizes for the requests `l`, `g`, `t` (positions, 0 or `GROW_TRIM`) within `stacks_limit`: `BOOLEX_TRUE`, `BOOLEX_FALSE` when blocked, or an overflow code (pl-gc.c `grow_stacks`)."
function grow_stacks!(ld::PL_local_data{T}, l::Int, g::Int, t::Int)::boolex_t where {T}
    if l == 0 && g == 0 && t == 0                   # if ( !(l || g || t) )
        return BOOLEX_TRUE                          #   return true;  /* not a real request */
    end
    ld.shift_status.blocked != 0 && return BOOLEX_FALSE    # if ( LD->shift_status.blocked ) return false;

    tsize, _ = new_stack_size(ld, :trail, t)
    gsize, _ = new_stack_size(ld, :global, g)
    lsize, _ = new_stack_size(ld, :local, l)
    if tsize + gsize + lsize > ld.stacks_limit      # if ( tsize + gsize + lsize > LD->stacks.limit )
        ulocal = 8 * needStack(ld, :local) + _request_bytes(l)      # needStack(local) + l  (bytes from here on)
        uglobal = 8 * needStack(ld, :global) + _request_bytes(g)    # needStack(global) + g
        utrail = 8 * needStack(ld, :trail) + _request_bytes(t)      # needStack(trail) + t
        need = ulocal + utrail + uglobal
        limit = 8 * ld.stacks_limit                 # size_t limit = LD->stacks.limit;
        minav = limit ÷ 4                           # size_t minav = limit/4;

        if ld.in_print_message != 0 || ld.exception_processing     # if ( LD->in_print_message || LD->exception.processing )
            if limit < need + 8 * EMERGENCY_LIMIT   # if ( limit < need + 1024*1024 )  raising limit with 1Mb
                limit = need + 8 * EMERGENCY_LIMIT  #   limit = need + 1024*1024;
            end
            minav = 0
        else
            utrail += uglobal ÷ GLOBAL_TRAIL_RATIO  # utrail += uglobal/GLOBAL_TRAIL_RATIO;
            need = ulocal + utrail + uglobal
        end

        if limit > need && limit - need > minav     # if ( limit > need && (space=limit-need) > minav )
            f = Float64(limit) / Float64(need)      # double f = (double)limit/(double)need;
            gsize_b = trunc(Int, Float64(uglobal) * f)
            tsize_b = trunc(Int, Float64(utrail) * f)
            lsize_b = trunc(Int, Float64(ulocal) * f)
            gsize = ((gsize_b + 4095) & ~4095) ÷ 8   # ROUND(gsize, 4096)
            tsize = ((tsize_b + 4095) & ~4095) ÷ 8   # ROUND(tsize, 4096)
            lsize = ((lsize_b + 4095) & ~4095) ÷ 8   # ROUND(lsize, 4096)
        else
            return STACK_OVERFLOW
        end
    end

    lchanged = _sizeStackP(ld, :local) != lsize     # l = (sizeStack(local) != lsize);
    gchanged = _sizeStackP(ld, :global) != gsize    # g = (sizeStack(global) != gsize);
    tchanged = _sizeStackP(ld, :trail) != tsize     # t = (sizeStack(trail) != tsize);
    (lchanged || gchanged || tchanged) || return BOOLEX_TRUE

    ld.shift_status.inferences = ld.statistics.inferences
    mask = ld.gc.shift_sigmask                      # sigset_t mask
    enterGC(ld)                                     # atom-gc synchronisation
    try
        blockSignals(ld, mask)
        try
            blockGC(ld, 0)                          # avoid recursion due to
            try
                clearGcSignal!(ld, SIG_GC)          # PL_clearsig(SIG_GC)
                return _shift_stacks!(
                    ld, lchanged ? lsize : -1, gchanged ? gsize : -1, tchanged ? tsize : -1
                )
            finally
                unblockGC(ld, 0)
            end
        finally
            unblockSignals(mask)
        end
    finally
        leaveGC(ld)
    end
end

# ORIGINAL: the part of upstream's `grow_stacks` between `PL_clearsig(SIG_GC)` and `restore_vmi_state` (pl-gc.c:5434-5558), a function so that what
# follows it is a `finally`. DIVERGES: a new size is the model's plus the slack of `stack_nrealloc` (`STACK_NALLOC_SLACK`), except the local stack's.
# V10.1.21: `trace_gc` queues a `shift(done(...))` message (`queue_gc_trace`); the lines printed at once are those of the debug topic `MSG_SHIFT`.
"Give the local, the global and the trail stack their new sizes, -1 for one that keeps its own; the engine's `scan_lock` is held. `BOOLEX_TRUE` or the overflow code of the stack Julia had no memory for."
function _shift_stacks!(ld::PL_local_data, lsize::Int, gsize::Int, tsize::Int)::boolex_t
    fatal = BOOLEX_TRUE                             # Stack fatal = NULL;
    l = lsize >= 0
    g = gsize >= 0
    t = tsize >= 0
    lwords = l ? lsize : _sizeStackP(ld, :local)
    gwords = g ? gsize + STACK_NALLOC_SLACK : _sizeStackP(ld, :global)
    twords = t ? tsize + STACK_NALLOC_SLACK : _sizeStackP(ld, :trail)

    time0 = ThreadCPUTime(CPU_USER)
    if t                                            # tsize = stack_nrealloc(tb, tsize)
        ld.shift_status.trail_shifts += 1
    end

    if g || l
        if !l || _realloc_local!(ld, lsize)         # if ( (nw = stack_realloc(gb, lsize + gsize)) )
            g && (ld.shift_status.global_shifts += 1)
            l && (ld.shift_status.local_shifts += 1)
        else                                        # realloc failed; restore
            fatal = g ? GLOBAL_OVERFLOW : LOCAL_OVERFLOW
            g = l = false
            gwords = _sizeStackP(ld, :global)
            lwords = _sizeStackP(ld, :local)
        end
    end

    if l
        ld.lMax = lsize - ld.local_spare            # LD->stacks.local.max (the spare is `growStacks`' business: 0 here)
    end
    if g
        ld.global_size = gsize                      # LD->stacks.global.max
    end
    if t
        ld.trail_size = tsize                       # LD->stacks.trail.max
    end

    time = ThreadCPUTime(CPU_USER) - time0
    ld.shift_status.time += time
    # SYNC: 10.1.21: the shift is reported by a queued message; the `SHIFT:` lines are printed under the debug topic `MSG_SHIFT` only
    if truePrologFlag(ld, PLFLAG_TRACE_GC) && ld.in_print_message == 0
        queue_gc_trace(
            ld,
            gc_trace_event(
                GC_TRACE_SHIFT, (8 * lwords, 8 * gwords, 8 * twords, 0, 0, 0), time
            )
        )
    end

    return fatal
end

# ORIGINAL: `stack_realloc` of `grow_stacks` for the local stack, the one whose memory is taken when its size is set: Julia's `OutOfMemoryError` is
# upstream's NULL. What was grown before the error stays grown (`_resize_local_entered!` goes on from there). A smaller size gives memory back.
"Give the local stack's vectors `size` positions; false when there is no memory for them."
function _realloc_local!(ld::PL_local_data, size::Int)::Bool
    try
        if size < length(ld.slots)
            _cut_local!(ld, size)
        else
            _resize_local!(ld, size)
        end
    catch e
        e isa OutOfMemoryError || rethrow()
        return false
    end
    return true
end

# PORT: pl-gc.c include_spare_stack
# DIVERGES: the stack is named; the new request is the result (upstream writes it through `size_t *request`), in positions.
"Add the spare of the stack `which` to its size, and what the spare lacks to a positive `request`; the new request (pl-gc.c `include_spare_stack`)."
function include_spare_stack(ld::PL_local_data, which::Symbol, request::Int)::Int
    if request != 0                                 # if ( *request )
        if request != GROW_TRIM
            request += _spare_gap(ld, which)        #   *request += s->def_spare - s->spare;
        elseif _roomStackP(ld, which) < _def_spare(ld, which)
            request = _def_spare(ld, which)
        end
    end

    if which === :local                             # if ( s->spare )
        ld.lMax += ld.local_spare                   #   s->max = addPointer(s->max, s->spare);
        ld.local_spare = 0                          #   s->spare = 0;
    elseif which === :global
        ld.global_spare = 0                         # `_globalMax` counts the spare out
    else
        ld.trail_spare = 0
    end
    return request
end

# PORT: pl-gc.c reenable_spare_stack
# DIVERGES: the stack is named. The comparison is the C's, unsigned: a stack past its size (an unchecked allocation) passes it.
"Reserve the spare of the stack `which` again if it has the room, or `rc` says it did not get its size (pl-gc.c `reenable_spare_stack`)."
function reenable_spare_stack(ld::PL_local_data, which::Symbol, rc::boolex_t)::Nothing
    room = _roomStackP(ld, which)
    if room >= _def_spare(ld, which) || room < 0 || rc != BOOLEX_TRUE
        if which === :local                         # trim_stack(s)
            trim_stack!(ld)
        elseif which === :global
            trim_stack_global!(ld)
        else
            trim_stack_trail!(ld)
        end
    else
        Sdprintf(
            Serror(ld)::IOSTREAM, "Could not reenable %s-stack\n", String(which)
        )
    end
    return nothing
end

# PORT: pl-gc.c growStacks
# SYNC: 11.1.3 392b8b94c
# DIVERGES: the requests are in positions: `GROW_TIGHT` and the 1 of `makeMoreStackSpace` are one position where upstream's are one byte, and the two
# `nextStackSizeAbove` answers differ only when the need plus one position is a power of two. `gBase--; gMax++; tMax++` is in `_sizeStackP`. Of the loop
# over the trail that points an address outside the stacks at `LD->trim.dummy`, only the local stack's arm has work, and only when `lMax` moved: an
# address is a position, so a stack that grows moves nothing, and no global address is left above the global stack.
# A global stack that the kernel's unchecked allocations (`allocGlobalCells!`) have put past its size is asked to grow too: upstream has none.
"Give the stacks new sizes for the requests `l`, `g`, `t` (positions, 0, `GROW_TIGHT` or `GROW_TRIM`), their spares taken in and reserved again; `grow_stacks!`' answer (pl-gc.c `growStacks`)."
function growStacks(ld::PL_local_data{T}, l::Int, g::Int, t::Int)::boolex_t where {T}
    save_backtrace("SHIFT")

    if g == 0 && _roomStackP(ld, :global) < 0
        g = 1
    end
    l = include_spare_stack(ld, :local, l)
    g = include_spare_stack(ld, :global, g)
    t = include_spare_stack(ld, :trail, t)

    olm = ld.lMax
    rc = grow_stacks!(ld, l, g, t)

    reenable_spare_stack(ld, :trail, rc)
    reenable_spare_stack(ld, :global, rc)
    reenable_spare_stack(ld, :local, rc)

    if ld.lMax != olm                               # if ( olb != lBase || olm != lMax || … )
        dummy = _trail_loc_addr(-(ld.trim_dummy + 1))   # valTermRef(LD->trim.dummy)
        for i in length(ld.trail):-1:1              # for(te = tTop; --te >= tBase; )
            e = ld.trail[i]
            isTrailVal(e) && continue
            p = _trail_loc(e)
            if p < 0 && -p > ld.lMax                # !onStack(local, p): a slot is negative, and positions 0 up to lMax-1 are on it
                ld.trail[i] = dummy
                if i < length(ld.trail) && isTrailVal(ld.trail[i + 1])
                    ld.trail[i + 1] = dummy         # Undo would give the dummy an old value that may no longer exist
                end
            end
        end
    end

    clear_unused_stack(ld)

    return rc
end

# ORIGINAL (G1-D): upstream's `gMax - gBase` and `tMax - tBase` (`sizeStack(global)`, `sizeStack(trail)`) for the modelled sizes: the
# allocation (`_sizeStackP`) less the reserved spare and the words `initPrologStacks` keeps below `gBase` and above `gMax`/`tMax`.
# DIVERGES: the blob cells (`ld.gblob`, `globalBlob`) take their room here: they are no positions of the vector, so the highest
# position is lowered by them, and every room test `gTop + n <= _globalMax(ld)` counts them.
"The highest global position the modelled size allows (upstream's `gMax`, relative to `gBase`), in positions."
_globalMax(ld::PL_local_data)::Int =
    ld.global_size + STACK_NALLOC_SLACK - 2 - ld.global_spare - ld.gblob
"The trail entries the modelled size allows (upstream's `tMax`, relative to `tBase`)."
_trailMax(ld::PL_local_data)::Int = ld.trail_size + STACK_NALLOC_SLACK - 1 - ld.trail_spare

# gc:5384 the room `grow_stacks!` adds above the need while an exception is processed or a message printed: 1 MiB, in positions.
"The room above the need `grow_stacks!` allows past `stacks_limit` while an exception is processed (pl-gc.c `limit = need + 1024*1024`)."
const EMERGENCY_LIMIT = (1024 * 1024) ÷ 8

# ORIGINAL: the local stack's part of the `realloc` in `grow_stacks` (pl-gc.c:5476-5528); `init_stack!` comes here directly. An atom GC of
# another thread reads `slots`, a clause GC `frames`: they are replaced under the engine's `scan_lock` (`slot_values` with them).
"Make the cells of the local stack hold `size` positions, and give each record pool its least number of records."
function _resize_local!(ld::PL_local_data{T}, size::Int)::Nothing where {T}
    enterGC(ld)
    try
        _resize_local_entered!(ld, size)
    finally
        leaveGC(ld)
    end
    return nothing
end

# ORIGINAL: see `_resize_local!`.
"`_resize_local!` with the engine's `scan_lock` held."
function _resize_local_entered!(ld::PL_local_data{T}, size::Int)::Nothing where {T}
    n = length(ld.slots)
    if n < size                                     # a new word starts as 0, an unbound
        resize!(ld.slot_values, size)               # variable, as a slot `setVar` made
        resize!(ld.slots, size)                     # last: its length says how far both are grown
        fill!(view(ld.slots, (n + 1):size), word(0))
    end
    _grow_pool!(ld, ld.frames, _pool_size(ld, ld.frames, 0))
    _grow_pool!(ld, ld.choices, _pool_size(ld, ld.choices, 0))
    _grow_pool!(ld, ld.fliframes, _pool_size(ld, ld.fliframes, 0))
    _grow_pool!(ld, ld.queries, _pool_size(ld, ld.queries, 0))
    return nothing
end

# ORIGINAL: `_realloc_local!`'s smaller size (`grow_stacks` with `GROW_TRIM`, or one that shares the limit again). Upstream reallocates the block;
# here the vectors are cut and their memory is given back. `size` is above every position in use (`needStack`).
"Cut the cells of the local stack to `size` positions."
function _cut_local!(ld::PL_local_data, size::Int)::Nothing
    enterGC(ld)
    try
        resize!(ld.slots, size)                     # first: see `_resize_local_entered!`
        resize!(ld.slot_values, size)
        _give_back!(ld.slots)
        _give_back!(ld.slot_values)
    finally
        leaveGC(ld)
    end
    return nothing
end

# ORIGINAL: `sizehint!` copies to a smaller block; without memory for that block the vector keeps the one it has.
"Give back the memory of `v` above its length."
function _give_back!(v::Vector)::Nothing
    try
        sizehint!(v, length(v); shrink=true)
    catch e
        e isa OutOfMemoryError || rethrow()
    end
    return nothing
end

# THE RECORD POOLS (ORIGINAL; upstream's records ARE positions of the stack, so its limit counts their memory). A pool holds the records in use
# and a reserve: an eighth of them, and not fewer than `_pool_least`. Until S13POOL each of the four held as many as fit in the whole stack, which
# took about nine times the stack's size. The place that takes a record (`pushFrame!`, `pushChoice!`, `pushFliFrame!`, `pushQuery!`, src/pl-wam.jl)
# compares and calls `_more_frames!` or `_more_records!`; `trimStacks!(ld, true)` and `freeStacks!` give records back. A pool grows and shrinks
# at its end only: a record somebody holds stays the same object, and the records just dropped stay readable.
"The records of its kind a pool keeps above those in use, at least."
_pool_least(::Vector{localFrame{T}}) where {T} = 64
_pool_least(::Vector{choice{T}}) where {T} = 64
_pool_least(::Vector{fliFrame}) = 32
_pool_least(::Vector{queryFrame{T}}) where {T} = 4

"The positions of the local stack a record of the pool takes (the C's `sizeof`)."
_pool_positions(::Vector{localFrame{T}}) where {T} = SIZEOF_LOCALFRAME
_pool_positions(::Vector{choice{T}}) where {T} = SIZEOF_CHOICE
_pool_positions(::Vector{fliFrame}) = SIZEOF_FLIFRAME
_pool_positions(::Vector{queryFrame{T}}) where {T} = SIZEOF_QUERYFRAME

"The records `pool` holds when `n` are in use: with the reserve, but no more than fit in the stack (records of one kind never overlap)."
function _pool_size(ld::PL_local_data, pool::Vector, n::Int)::Int
    most = cld(length(ld.slots), _pool_positions(pool))
    return max(n, min(n + max(_pool_least(pool), n >> 3), most))
end

# ORIGINAL: under the `scan_lock`: clause GC and the collections of procedures and modules read the frames of a running engine
# (`markPredicatesInEnvironments!`, `markLocalPredicateAccess`, `markVolatileProcedures`, `markVolatileModules`). The run loop, the only caller of
# `pushFrame!`, holds no lock such a scan waits for. An allocation may collect Julia's garbage here, as at every growth of a stack.
"Give the pool of frame records room for record `n`: the slow path of `pushFrame!`."
@noinline function _more_frames!(ld::PL_local_data, n::Int)::Nothing
    enterGC(ld)
    try
        _grow_pool!(ld, ld.frames, _pool_size(ld, ld.frames, n))
    finally
        leaveGC(ld)
    end
    return nothing
end

# ORIGINAL: without the `scan_lock`: only its own thread reads these pools, and a foreign frame is opened under locks a scan may wait for.
"Give `pool`, not the frames', room for record `n`: the slow path of `pushChoice!`, `pushFliFrame!` and `pushQuery!`."
@noinline function _more_records!(ld::PL_local_data, pool::Vector, n::Int)::Nothing
    _grow_pool!(ld, pool, _pool_size(ld, pool, n))
    return nothing
end

"Cut the four record pools to what is in use and the reserve."
function _trim_pools!(ld::PL_local_data)::Nothing
    enterGC(ld)
    try
        _cut_pool!(ld.frames, _pool_size(ld, ld.frames, ld.nframes))
        _cut_pool!(ld.choices, _pool_size(ld, ld.choices, ld.nchoices))
        _cut_pool!(ld.fliframes, _pool_size(ld, ld.fliframes, ld.nfliframes))
        _cut_pool!(ld.queries, _pool_size(ld, ld.queries, ld.nqueries))
    finally
        leaveGC(ld)
    end
    return nothing
end

"Cut `pool` to `n` records, if it has more."
function _cut_pool!(pool::Vector, n::Int)::Nothing
    if length(pool) > n
        resize!(pool, n)
        _give_back!(pool)
    end
    return nothing
end

# New records at the end of a pool, up to `n` of them.
function _grow_pool!(
    ld::PL_local_data{T}, pool::Vector{localFrame{T}}, n::Int
)::Nothing where {T}
    while length(pool) < n
        push!(
            pool,
            localFrame{T}(
                0, ld.null_code, 0, nothing, nothing, 0, gen_t(0), 0x0, 0x0, 0, UInt(0)
            )
        )
    end
    return nothing
end
function _grow_pool!(
    ld::PL_local_data{T}, pool::Vector{choice{T}}, n::Int
)::Nothing where {T}
    while length(pool) < n
        push!(
            pool,
            choice{T}(
                0, CHP_JUMP, 0, mark(0, 0, 0), 0, 0, ClauseChoice{T}(nothing, word(0)), 0,
                word(0), false
            )
        )
    end
    return nothing
end
function _grow_pool!(::PL_local_data, pool::Vector{fliFrame}, n::Int)::Nothing
    while length(pool) < n
        push!(pool, fliFrame(0, 0, 0, 0, mark(0, 0, 0)))
    end
    return nothing
end
function _grow_pool!(
    ld::PL_local_data{T}, pool::Vector{queryFrame{T}}, n::Int
)::Nothing where {T}
    while length(pool) < n
        push!(
            pool,
            queryFrame{T}(
                0, UInt(0), 0, argp_t{T}(ARGP_SLOT, 0, ld.placeholder), ld.null_code, 0, 0,
                0, 0,
                UInt32(0), 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
                false, UInt64(0),
                foreign_context{T}(FRG_FIRST_CALL, UInt(0), nothing),
                fill(Ptr{Cvoid}(0), PL_MAX_QUERY_DATA),
                wakeup_state(0, UInt8(0), UInt32(0))
            )
        )
    end
    return nothing
end

# PORT: pl-gc.c growLocalSpace
# DIVERGES: `n` is in positions, where upstream's is in bytes.
"Make room for `n` positions above `lTop`, growing the stack if `flags` allows (pl-gc.c)."
function growLocalSpace(ld::PL_local_data{T}, n::Int, flags::Int)::boolex_t where {T}
    if ld.lTop + n <= ld.lMax                   # addPointer(lTop, bytes) <= (void*)lMax
        return BOOLEX_TRUE
    end
    if ld.exception_processing || ld.gc.status.active
        enableSpareStack!(ld, true)
        if ld.lTop + n <= ld.lMax
            return BOOLEX_TRUE
        end
    end
    if flags == 0
        @goto nospace
    end
    growStacks(ld, n, 0, 0)
    if ld.lTop + n <= ld.lMax
        return BOOLEX_TRUE
    end
    @label nospace
    return LOCAL_OVERFLOW
end

# PORT: pl-gc.h ensureLocalSpace_ex as ensureLocalSpace
# DIVERGES: `n` is in positions.
"Make room for `n` positions above `lTop`, or raise the overflow (pl-gc.h)."
function ensureLocalSpace(ld::PL_local_data{T}, n::Int)::Bool where {T}
    if hasLocalSpace(ld, n)
        return true
    end
    if (rc = growLocalSpace(ld, n, ALLOW_SHIFT)) == BOOLEX_TRUE
        return true
    end
    return raiseStackOverflow(ld, rc)
end

"Make the cell at offset `n` of the frame at `base` a variable (`setVar(varFrame(fr, n))`)."
function _setVar!(ld::PL_local_data{T}, base::Int, n::Int)::Nothing where {T}
    ld.slots[varFrameP(base, n) + 1] = word(0)
    return nothing
end

# PORT: pl-gc.c clearUninitialisedVarsFrame
# DIVERGES: `PC` is the clause's code and an index into it. The instructions walked are
# the ones the kernel declares; an index of 0 is upstream's NULL.
"""
    clearUninitialisedVarsFrame(ld, fr, codes, pc)

Assuming frame `fr`'s clause resumes at `codes[pc]`, set the variables the code from there still
has to initialise to variables (pl-gc.c): what reads the frame meanwhile — the decompiler of
`det_goal_error` — then finds no stale cell.
"""
function clearUninitialisedVarsFrame(
    ld::PL_local_data{T}, fr::Int, codes::Vector{code}, pc::Int
)::Nothing where {T}
    pc == 0 && return nothing                                   # if ( PC != NULL )
    gd = _query_gd(ld)
    base = ld.frames[fr].base
    while true
        c = fetchop(gd, codes, pc)
        while c == C_JMP || c == L_NOLCO                        # jumps
            pc += Int(codes[pc + 1]) + 2
            c = fetchop(gd, codes, pc)
        end
        if c == I_EXIT || c == I_EXITFACT || c == I_EXITCATCH || c == I_EXITRESET ||
            c == I_EXITQUERY ||
            c == I_FEXITDET || c == I_FEXITNDET || c == I_FCALLDETVA || c == I_FREDO ||
            c == S_TRUSTME || c == S_LIST
            return nothing                                      # terminate code list
        elseif c == H_FIRSTVAR || c == B_FIRSTVAR || c == B_ARGFIRSTVAR ||
            c == B_UNIFY_FIRSTVAR || c == C_VAR || c == A_FIRSTVAR_IS   # Firstvar assignments
            _setVar!(ld, base, Int(codes[pc + 1]))
        elseif c == C_VAR_N
            var = Int(codes[pc + 1])
            for i in 0:(Int(codes[pc + 2]) - 1)
                _setVar!(ld, base, var + i)
            end
        elseif c == H_LIST_FF || c == B_UNIFY_FF
            _setVar!(ld, base, Int(codes[pc + 1]))
            _setVar!(ld, base, Int(codes[pc + 2]))
        elseif c == B_UNIFY_FV || c == B_UNIFY_VF || c == B_UNIFY_FC || c == A_ADD_FC
            _setVar!(ld, base, Int(codes[pc + 1]))
        elseif c == B_ARG_CF || c == B_ARG_VF                   # the first variable is the third operand
            _setVar!(ld, base, Int(codes[pc + 3]))
        end
        pc += 1 + codeTable(c).arguments                       # stepPC(PC)
    end
end

# PORT: pl-gc.c pl_garbage_collect
# (FRG("$garbage_collect", 1, pl_garbage_collect, 0), pl-ext.c:168; pl-gc.c:4570-4584 at the pin. The
# Prolog `garbage_collect/0` is boot/syspred.pl:1423-1424: `garbage_collect :- '$garbage_collect'(0).`)
# DIVERGES: the debug level argument `d` is read only under `#if O_DEBUG` (pl-gc.c:4573-4579), which a release build of swipl does
# not define, so `d` is not examined. `garbageCollect(GC_USER)` (pl-gc.c:4581) passes `get_vmi_state` (G1-2b, pl-gcdriver.jl) as the `vmi_state_of`
# callback, so a query inside the VM is collected (since G1-2b; before it the collection DECLINED); the answer is true either way.
"`'\$garbage_collect'(+DebugLevel)`: run the stack garbage collector (pl-gc.c `garbageCollect(GC_USER)`); true either way."
function pl_garbage_collect(ld::PL_local_data{T}, d::term_t)::foreign_t where {T}
    garbageCollect(ld, Int(GC_USER); vmi_state_of=get_vmi_state)
    return FTRUE
end

# ── the liveness walk of an environment (pl-gc.c), CONT1 C3 ──────────────────────────────────────
# PORT: pl-gc.c walk_state
# DIVERGES: only what the ACTIVE walk (`GCM_ACTIVE|GCM_CLEAR|GCM_CHOICE`, `mark_active_environment`)
# reads: the stack collector's fields (`envtop`, `unmarked`, `ARGP`, `adepth`, `MARK_ALT_CLAUSES`'s
# `GCM_ALTCLAUSE` and `mark_argp`) are those of the collector's own walk (src/pl-gcwalk.jl). `c0`, the start of the code list, is read by upstream's debug output only. The walk is on
# an INDEX into the clause's code (the opcode's position, as `clearUninitialisedVarsFrame`), and
# `arity` is `state->frame->predicate->functor->arity`. The flag word is not carried: the active walk always
# sets `GCM_ACTIVE|GCM_CLEAR|GCM_CHOICE`.
"The state of one `walk_and_mark` (pl-gc.c `walk_state`): the bit vectors `active` and `clear` (index `i` is bit `i+1`) and the arity of the frame's predicate."
struct walk_state
    arity::Int                                  # frame->predicate->functor->arity
    active::BitVector                           # bit_vector *active: variables read before they are written
    clear::BitVector                            # bit_vector *clear: variables (and choice slots) written first
end

# PORT: pl-gc.c mark_frame_var
# (the `state->active` branch; the other is the stack collector's)
"Variable operand `v` is read: it is active unless an earlier instruction cleared it (pl-gc.c `mark_frame_var`)."
@inline function mark_frame_var(state::walk_state, v::code)::Nothing
    i = VARNUM(v) + 1
    state.clear[i] || (state.active[i] = true)  # if ( !true_bit(state->clear, i) ) set_bit(state->active, i)
    return nothing
end

# PORT: pl-gc.c clear_frame_var
# (the `state->clear` branch; the `GCM_CLEAR` one writes the frame's cell, as the stack collector's)
"Variable operand `v` is written first here: it is not active before this point (pl-gc.c `clear_frame_var`)."
@inline function clear_frame_var(state::walk_state, v::code)::Nothing
    state.clear[VARNUM(v) + 1] = true           # set_bit(state->clear, i)
    return nothing
end

# PORT: pl-gc.c clear_choice_mark
"A choice-point slot is (re)made at operand `slot`: it is not active before this point (pl-gc.c; `GCM_CHOICE`)."
@inline function clear_choice_mark(state::walk_state, slot::code)::Nothing
    state.clear[VARNUM(slot) + 1] = true
    return nothing
end

# PORT: pl-gc.c mark_choice_mark
"A choice-point slot is read (a cut): it is active unless cleared since (pl-gc.c; `GCM_CHOICE`)."
@inline function mark_choice_mark(state::walk_state, slot::code)::Nothing
    i = VARNUM(slot) + 1
    state.clear[i] || (state.active[i] = true)
    return nothing
end

# PORT: pl-gc.c walk_and_mark
# DIVERGES: `pc` and the result are the INDEX of an opcode in `codes`, not a pointer past it, so an
# operand `PC[k]` is `codes[pc + 1 + k]`; the instructions are those the kernel declares, a literal
# operand is one word (`code_get_indirect`'s block is the table's `arguments`), and `case D_BREAK`
# (`replacedBreak`) is `fetchop`. Left to the stack collector: `mark_argp`,
# `adepth`, `GCM_ALTCLAUSE` (so the control constructs are always walked) and `I_FREDO`'s
# `mark_arguments`.
"""
    walk_and_mark(gd, state, codes, pc, end_op) -> Int

Walk the byte code of a clause from the instruction at `codes[pc]` to the first instruction `end_op`
(or the end of the code list), marking the variables read (`state.active`) and cleared (`state.clear`)
on the way, and return the index of the instruction it stopped at (pl-gc.c). The branches of the
control constructs are walked one after the other: `mark_frame_var` after a `clear` of the same
variable in an earlier instruction of the SAME path does not mark it.
"""
function walk_and_mark(
    gd::PL_global_data{T}, state::walk_state, codes::Vector{code}, pc::Int, end_op::code
)::Int where {T}
    while true
        op = fetchop(gd, codes, pc)
        op == end_op && return pc                   # if ( op == end ) { PC--; return PC; }
        if op == I_EXITQUERY || op == I_EXITFACT || op == I_FCALLDETVA ||
            op == I_FEXITDET ||
            op == I_FEXITNDET || op == S_TRUSTME || op == S_LIST || op == I_FREDO
            return pc                               # return PC-1 (I_FREDO: mark_arguments is the collector's)
        elseif op == C_JMP || op == L_NOLCO         # unconditional jump
            pc += Int(codes[pc + 1]) + 2
            continue
        elseif op == C_OR
            alt = pc + Int(codes[pc + 1]) + 2       # Code alt = PC+PC[0]+1
            walk_and_mark(gd, state, codes, pc + 2, C_JMP)  # PC++; walk_and_mark(state, PC, C_JMP)
            pc = alt
            continue
        elseif op == C_NOT || op == C_DET
            alt = pc + Int(codes[pc + 2]) + 3       # Code alt = PC+PC[1]+2
            ec = op == C_NOT ? C_CUT : C_DETTRUE
            clear_choice_mark(state, codes[pc + 1])
            walk_and_mark(gd, state, codes, pc + 3, ec) # PC += 2: skip the two arguments
            pc = alt
            continue
        elseif op == C_SOFTIF || op == C_IFTHENELSE || op == C_FASTCOND
            alt = pc + Int(codes[pc + 2]) + 3
            clear_choice_mark(state, codes[pc + 1])
            walk_and_mark(gd, state, codes, pc + 3, C_JMP)  # skip the 'MARK' variable and jmp
            pc = alt
            continue
        elseif op == C_IFTHEN || op == C_SOFTIFTHEN
            clear_choice_mark(state, codes[pc + 1])
            pc = walk_and_mark(gd, state, codes, pc + 2, C_END) + 1     # PC++: skip C_END
            continue
        elseif op == C_CUT || op == C_LSCUT || op == C_LCUT || op == C_SOFTCUT ||
            op == C_LCUTIFTHEN || op == C_FASTCUT || op == C_DETTRUE
            mark_choice_mark(state, codes[pc + 1])
        elseif op == B_UNIFY_VAR                    # Var = Term
            mark_frame_var(state, codes[pc + 1])
        elseif op == B_UNIFY_FIRSTVAR || op == B_FIRSTVAR || op == B_ARGFIRSTVAR ||
            op == B_UNIFY_FC || op == C_VAR || op == H_FIRSTVAR || op == A_FIRSTVAR_IS
            clear_frame_var(state, codes[pc + 1])
        elseif op == C_VAR_N
            var = codes[pc + 1]
            for _ in 1:Int(codes[pc + 2])           # while(count--) clear_frame_var(state, var++, PC)
                clear_frame_var(state, var)
                var += code(1)
            end
        elseif op == H_LIST_FF || op == B_UNIFY_FF
            clear_frame_var(state, codes[pc + 1])
            clear_frame_var(state, codes[pc + 2])
        elseif op == A_ADD_FC || op == B_UNIFY_FV || op == B_UNIFY_VF
            clear_frame_var(state, codes[pc + 1])
            mark_frame_var(state, codes[pc + 2])
        elseif op == A_CMP_VV || op == A_CMP_VI
            op == A_CMP_VV && mark_frame_var(state, codes[pc + 3])      # <cmp> Var1 Var2
            mark_frame_var(state, codes[pc + 2])                        # <cmp> Var Int
        elseif op == B_UNIFY_VV || op == B_EQ_VV || op == B_NEQ_VV
            mark_frame_var(state, codes[pc + 1])
            mark_frame_var(state, codes[pc + 2])
        elseif op == B_ARG_VF || op == B_ARG_CF
            op == B_ARG_VF && mark_frame_var(state, codes[pc + 1])
            mark_frame_var(state, codes[pc + 2])
            clear_frame_var(state, codes[pc + 3])
        elseif op == I_VAR || op == I_NONVAR || op == I_INTEGER || op == I_RATIONAL ||
            op == I_FLOAT || op == I_NUMBER || op == I_ATOMIC || op == I_ATOM ||
            op == I_STRING || op == I_COMPOUND || op == I_CALLABLE || op == I_CALLCONT ||
            op == I_SHIFT || op == I_SHIFTCP || op == A_ROUNDTOWARDS_V ||
            op == H_VAR || op == B_UNIFY_VC || op == B_EQ_VC || op == B_NEQ_VC ||
            op == B_ARGVAR || op == B_VAR || op == A_VAR
            mark_frame_var(state, codes[pc + 1])
        elseif op == B_VAR0 || op == A_VAR0
            mark_frame_var(state, VAROFFSET(0))
        elseif op == B_VAR1 || op == A_VAR1
            mark_frame_var(state, VAROFFSET(1))
        elseif op == B_VAR2 || op == A_VAR2
            mark_frame_var(state, VAROFFSET(2))
        elseif op == I_CALLCLEANUP
            arg_goal = state.arity == 2 ? 1 : 2
            mark_frame_var(state, VAROFFSET(arg_goal - 1))          # main goal
        elseif op == I_EXITCLEANUP
            if state.arity == 5                     # '$tbl_leader'/5: C cleanup uses all args
                for i in 0:(state.arity - 1)
                    mark_frame_var(state, VAROFFSET(i))
                end
            else
                state.arity == 4 && mark_frame_var(state, VAROFFSET(state.arity - 2))   # The ball
                mark_frame_var(state, VAROFFSET(state.arity - 1))   # cleanup goal
            end
        elseif op == I_EXITRESET || op == I_EXITCATCH
            if op == I_EXITRESET && state.arity == 6    # '$tbl_reset'/6: worklist, skeleton, delays
                for i in 3:5
                    mark_frame_var(state, VAROFFSET(i))
                end
            end
            mark_frame_var(state, VAROFFSET(1))     # The ball
            mark_frame_var(state, VAROFFSET(2))     # recovery goal
        elseif op == I_CUTCHP
            mark_frame_var(state, VAROFFSET(1))     # choice-point
        elseif op == I_CALLATMV || op == I_DEPARTATMV
            mark_frame_var(state, codes[pc + 2])
        end
        pc += 1 + codeTable(op).arguments
    end
end

# PORT: pl-gc.c mark_active_environment
# DIVERGES: `active` is a `BitVector` the caller sizes (`sizeof_bitvector`, `init_bitvector`); the
# cleared set is a second one made here; `pc` is the index of the instruction the frame resumes at
# in `codes` (upstream: `fr->clause->value.clause->codes` and a pointer into it).
"""
    mark_active_environment(ld, active, fr, codes, pc)

Set bit `i+1` of `active` for each variable slot `i` of frame `fr` whose value the code from the
instruction at `codes[pc]` to the clause's `I_EXIT` still reads (pl-gc.c): the environment a
continuation has to keep (`put_environment`, pl-cont.c).
"""
function mark_active_environment(
    ld::PL_local_data{T}, active::BitVector, fr::Int, codes::Vector{code}, pc::Int
)::Nothing where {T}
    state = walk_state(
        (ld.frames[fr].predicate::Definition{T}).arity, active, falses(length(active))
    )
    walk_and_mark(_query_gd(ld), state, codes, pc, I_EXIT)
    return nothing
end

# ── the stack invariant checker (G1-GC piece G1-9) ───────────────────────────────────────────────
"""
    StackInvariantError(violations)

A stack invariant failed (`check_stacks!`): the report, one text per violation, each starting with the check's
name in brackets (`[gstack-tag]`, `[gstack-ref-cycle]`, …).
"""
struct StackInvariantError <: Exception
    violations::Vector{String}
end
function Base.showerror(io::IO, e::StackInvariantError)
    print(io, "StackInvariantError: ", length(e.violations), " violation(s):")
    for v in e.violations
        print(io, "\n  ", v)
    end
    return nothing
end

# ORIGINAL: how many violations a report keeps; the rest are counted.
"The most violations one `stack_violations` report lists."
const STACK_CHECK_MAX_REPORT = 64

# ORIGINAL: the report of one check run.
mutable struct stack_report
    msgs::Vector{String}                        # the violations, `[check] where: what`
    dropped::Int                                # violations past `STACK_CHECK_MAX_REPORT`
    cells::Int                                  # cells and records examined (upstream's `key`, as a count)
end
stack_report() = stack_report(String[], 0, 0)

function _viol!(r::stack_report, check::String, msg::String)::Nothing
    if length(r.msgs) < STACK_CHECK_MAX_REPORT
        push!(r.msgs, string("[", check, "] ", msg))
    else
        r.dropped += 1
    end
    return nothing
end

_hexw(w::word)::String = string("0x", string(w; base=16, pad=16))

# ORIGINAL: the arity of functor word `w`, -1 when the functor table does not hold it (a corrupt word).
function _functor_arity_checked(ld::PL_local_data, w::word)::Int
    a = _arityFunc_(w)
    a != F_ARITY_MASK && return a
    return try
        arityFunctor(ld.functors, w)
    catch
        -1
    end
end

# ORIGINAL: one word of a global cell (not a functor head): its tag, storage, range and mark bits.
function _check_global_word!(
    r::stack_report, ld::PL_local_data, p::Int, w0::word, allow_marks::Bool
)::Nothing
    w = w0
    if (w & BOTH_MASK) != 0
        allow_marks || _viol!(
            r, "gstack-mark",
            string(
                "global[",
                p,
                "] = ",
                _hexw(w0),
                ": MARK/FIRST bit set outside a collection"
            )
        )
        w &= ~BOTH_MASK
    end
    gtop = ld.gTop
    te = tagex(w)
    if w == word(0)                                         # an unbound variable (`setVar`)
        return nothing
    elseif te == (TAG_ATOM | STG_STATIC) || te == (TAG_INTEGER | STG_INLINE)
        return nothing                                      # an atom, a tagged small integer
    elseif te == (TAG_REFERENCE | STG_GLOBAL)
        q = valPtr(w)
        if q < 1 || q > gtop
            _viol!(
                r, "gstack-ref-range",
                string(
                    "global[",
                    p,
                    "] = ",
                    _hexw(w0),
                    ": reference to ",
                    q,
                    " outside 1..",
                    gtop
                )
            )
        end
    elseif te == (TAG_ATTVAR | STG_GLOBAL)
        q = valPtr(w)
        if q < 1 || q > gtop
            _viol!(
                r, "gstack-ref-range",
                string("global[", p, "] = ", _hexw(w0), ": attributed variable pointer ", q,
                    " outside 1..", gtop)
            )
        end
    elseif te == (TAG_COMPOUND | STG_GLOBAL)
        q = valPtr(w)
        if q < 1 || q > gtop
            _viol!(
                r, "gstack-compound",
                string(
                    "global[",
                    p,
                    "] = ",
                    _hexw(w0),
                    ": compound at ",
                    q,
                    " outside 1..",
                    gtop
                )
            )
        else
            f = ld.gstack[q]
            if !isFunctor(f & ~BOTH_MASK)
                _viol!(
                    r, "gstack-compound",
                    string("global[", p, "] = ", _hexw(w0), ": compound at ", q,
                        " whose cell ", _hexw(f), " is not a functor word")
                )
            end
        end
    elseif te == (TAG_COMPOUND | STG_RESERVED)             # a value-table word
        i = valPtr(w)
        if i < 1 || i > length(ld.vtable)
            _viol!(
                r, "gstack-vword",
                string("global[", p, "] = ", _hexw(w0), ": value-table entry ", i,
                    " outside 1..", length(ld.vtable))
            )
        end
    elseif te == (TAG_ATOM | STG_GLOBAL)
        _viol!(
            r, "gstack-functor",
            string(
                "global[",
                p,
                "] = ",
                _hexw(w0),
                ": a functor word where an argument cell is expected"
            )
        )
    else
        _viol!(
            r, "gstack-tag",
            string("global[", p, "] = ", _hexw(w0), ": tag/storage ", string(te; base=2),
                " is no tag a global cell holds")
        )
    end
    return nothing
end

# ORIGINAL: the global stack's cells, compound by compound.
function _check_global_cells!(
    r::stack_report, ld::PL_local_data, allow_marks::Bool
)::Nothing
    gtop = ld.gTop
    if gtop < 0 || gtop > length(ld.gstack)
        _viol!(r, "gstack-top", string("gTop = ", gtop, " outside 0..", length(ld.gstack)))
        return nothing
    end
    p = 1
    while p <= gtop
        w0 = ld.gstack[p]
        w = w0 & ~BOTH_MASK
        r.cells += 1
        if isFunctor(w)                                     # a compound's head: its arguments follow
            (w0 & BOTH_MASK) != 0 && !allow_marks &&
                _viol!(
                    r, "gstack-mark",
                    string(
                        "global[",
                        p,
                        "] = ",
                        _hexw(w0),
                        ": MARK/FIRST bit set on a functor cell outside a collection"
                    )
                )
            n = _functor_arity_checked(ld, w)
            if n < 0
                _viol!(
                    r, "gstack-functor-arity",
                    string(
                        "global[",
                        p,
                        "] = ",
                        _hexw(w0),
                        ": functor not in the functor table"
                    )
                )
                p += 1
            elseif p + n > gtop
                _viol!(
                    r, "gstack-functor-arity",
                    string(
                        "global[",
                        p,
                        "] = ",
                        _hexw(w0),
                        ": arity ",
                        n,
                        " runs past gTop = ",
                        gtop
                    )
                )
                p += 1
            else
                for i in 1:n
                    _check_global_word!(r, ld, p + i, ld.gstack[p + i], allow_marks)
                    r.cells += 1
                end
                p += n + 1
            end
        else
            _check_global_word!(r, ld, p, w0, allow_marks)
            p += 1
        end
    end
    return nothing
end

# ORIGINAL: the reference chains are acyclic. Each chain is followed once (`state`: 0 new, 1 on the
# chain being followed, 2 known to end); a one-cell chain (a cell referencing itself) is the unbound
# variable of upstream and passes.
function _check_ref_chains!(r::stack_report, ld::PL_local_data)::Nothing
    gtop = ld.gTop
    (gtop < 1 || gtop > length(ld.gstack)) && return nothing
    state = zeros(UInt8, gtop)
    path = Int[]
    for start in 1:gtop
        state[start] == 0x00 || continue
        empty!(path)
        p = start
        while true
            w = ld.gstack[p] & ~BOTH_MASK
            if !(tagex(w) == (TAG_REFERENCE | STG_GLOBAL))  # the chain ends at a non-reference
                break
            end
            q = valPtr(w)
            if q < 1 || q > gtop                            # (reported by the cell check)
                break
            end
            if q == p                                       # self-reference: an unbound variable
                break
            end
            if state[p] == 0x02
                break
            end
            if state[p] == 0x01
                _viol!(
                    r, "gstack-ref-cycle",
                    string(
                        "global[",
                        p,
                        "]: reference chain from ",
                        start,
                        " returns to a cell on it"
                    )
                )
                break
            end
            state[p] = 0x01
            push!(path, p)
            p = q
        end
        for c in path
            state[c] = 0x02
        end
        state[p] == 0x00 && (state[p] = 0x02)
    end
    return nothing
end

# ORIGINAL: the value table's boxes: one per entry, ascending, each the entry's own word. An entry is a grounded value: the atom GC does
# not read the table (src/pl-gcdriver.jl), so a blob there would be missed.
function _check_vbox!(r::stack_report, ld::PL_local_data)::Nothing
    nv = length(ld.vtable)
    if length(ld.vbox) != nv
        _viol!(
            r,
            "vbox",
            string("length(vbox) = ", length(ld.vbox), " but length(vtable) = ", nv)
        )
        return nothing
    end
    gtop = ld.gTop
    prev = 0
    for i in 1:nv
        b = ld.vbox[i]
        r.cells += 1
        kind(ld.vtable[i]) === GND ||
            _viol!(r, "vtable", string("vtable[", i, "] is no grounded value"))
        if b < 1 || b > gtop || b > length(ld.gstack)
            _viol!(r, "vbox", string("vbox[", i, "] = ", b, " outside 1..", gtop))
            continue
        end
        if b <= prev
            _viol!(
                r,
                "vbox",
                string("vbox[", i, "] = ", b, " not above vbox[", i - 1, "] = ", prev)
            )
        end
        prev = b
        want = consPtr(i, TAG_COMPOUND | STG_RESERVED)
        got = ld.gstack[b] & ~BOTH_MASK
        if got != want
            _viol!(
                r, "vbox",
                string("global[", b, "] = ", _hexw(ld.gstack[b]), " is not the box word ",
                    _hexw(want),
                    " of value-table entry ", i)
            )
        end
    end
    return nothing
end

# ORIGINAL: the trail: address entries name cells of the global stack or slots of the local one, a value entry follows an
# address entry and names the saved old value above it (`TrailAssignment!`).
function _check_trail!(r::stack_report, ld::PL_local_data)::Nothing
    gtop = ld.gTop
    tr = ld.trail
    for i in 1:length(tr)
        e = tr[i]
        r.cells += 1
        if isTrailVal(e)
            p = trailValP(e)
            if i == 1 || isTrailVal(tr[i - 1])
                _viol!(
                    r,
                    "trail",
                    string(
                        "trail[",
                        i,
                        "] = ",
                        _hexw(e),
                        ": a value entry not above an address entry"
                    )
                )
            end
            if p < 1 || p > gtop
                _viol!(
                    r,
                    "trail",
                    string(
                        "trail[",
                        i,
                        "] = ",
                        _hexw(e),
                        ": saved value at ",
                        p,
                        " outside 1..",
                        gtop
                    )
                )
            elseif i > 1 && !isTrailVal(tr[i - 1]) && p <= _trail_loc(tr[i - 1])
                _viol!(
                    r, "trail",
                    string("trail[", i, "] = ", _hexw(e), ": saved value at ", p,
                        " not above its cell ", _trail_pos(tr[i - 1]))
                )
            end
        else
            if _trail_stack(e) == TRAIL_LOCAL       # a slot; it may lie above lTop: its frame has left
                p = _trail_pos(e)
                if p < 1 || p > length(ld.slots)
                    _viol!(
                        r, "trail",
                        string("trail[", i, "] = ", _hexw(e), ": slot ", p, " outside 1..",
                            length(ld.slots))
                    )
                end
                continue
            end
            if _trail_stack(e) != TRAIL_GLOBAL
                _viol!(
                    r,
                    "trail",
                    string(
                        "trail[",
                        i,
                        "] = ",
                        _hexw(e),
                        ": stack code ",
                        _trail_stack(e),
                        " names no stack here"
                    )
                )
                continue
            end
            p = _trail_pos(e)
            if p < 1 || p > gtop
                _viol!(
                    r,
                    "trail",
                    string(
                        "trail[", i, "] = ", _hexw(e), ": cell ", p, " outside 1..", gtop
                    )
                )
            end
        end
    end
    return nothing
end

# ORIGINAL: the chain of attributed variables: each link cell is unbound (the end) or a reference to an older link.
function _check_attvar_chain!(r::stack_report, ld::PL_local_data)::Nothing
    gtop = ld.gTop
    p = ld.attvar_attvars
    steps = 0
    while p != 0
        r.cells += 1
        if p < 1 || p > gtop
            _viol!(r, "attvar-chain", string("link ", p, " outside 1..", gtop))
            return nothing
        end
        steps += 1
        if steps > gtop + 1
            _viol!(r, "attvar-chain", "the chain does not end")
            return nothing
        end
        w = ld.gstack[p] & ~BOTH_MASK
        if isVar(w)
            return nothing
        elseif tagex(w) == (TAG_REFERENCE | STG_GLOBAL) && valPtr(w) < p
            p = valPtr(w)
        else
            _viol!(
                r, "attvar-chain",
                string("link cell global[", p, "] = ", _hexw(ld.gstack[p]),
                    " is neither unbound nor a reference to an older link")
            )
            return nothing
        end
    end
    return nothing
end

# ORIGINAL: the record pools of the local stack and the registers into them.
function _check_local_records!(
    r::stack_report, ld::PL_local_data{T}
)::Nothing where {T}
    ltop = ld.lTop
    if ltop < 0 || ltop > length(ld.slots)
        _viol!(r, "lstack-top", string("lTop = ", ltop, " outside 0..", length(ld.slots)))
    end
    if ld.aTop < 0 || ld.aTop > length(ld.astack)
        _viol!(
            r, "astack-top", string("aTop = ", ld.aTop, " outside 0..", length(ld.astack))
        )
    end
    gtop = ld.gTop
    ntr = length(ld.trail)
    if ld.frozen_bar < 0 || ld.frozen_bar > gtop
        _viol!(
            r, "frozen-bar", string("frozen_bar = ", ld.frozen_bar, " outside 0..", gtop)
        )
    end
    # the pools: live records in base order; a frame still being filled may lie at or above lTop
    nf = ld.nframes
    if nf < 0 || nf > length(ld.frames)
        _viol!(r, "frame", string("nframes = ", nf, " outside 0..", length(ld.frames)))
        nf = 0
    end
    for i in 1:nf
        fr = ld.frames[i]
        r.cells += 1
        fr.base < 1 && _viol!(
            r,
            "frame",
            string("frames[", i, "].base = ", fr.base, " is below the stack")
        )
        i > 1 && fr.base <= ld.frames[i - 1].base &&
            _viol!(
                r, "frame",
                string(
                    "frames[", i, "].base = ", fr.base, " not above frames[", i - 1, "]"
                )
            )
        i < nf && fr.base >= ltop &&
            _viol!(
                r, "frame",
                string("frames[", i, "].base = ", fr.base, " at or above lTop = ", ltop)
            )
        if isFrame(fr) && (fr.parent < 0 || fr.parent >= i)  # a killed frame's links are stale
            _viol!(
                r,
                "frame",
                string("frames[", i, "].parent = ", fr.parent, ": not an older frame")
            )
        end
    end
    nc = ld.nchoices
    if nc < 0 || nc > length(ld.choices)
        _viol!(r, "choice", string("nchoices = ", nc, " outside 0..", length(ld.choices)))
        nc = 0
    end
    for i in 1:nc
        c = ld.choices[i]
        r.cells += 1
        i > 1 && c.base <= ld.choices[i - 1].base &&
            _viol!(
                r, "choice",
                string(
                    "choices[", i, "].base = ", c.base, " not above choices[", i - 1, "]"
                )
            )
        c.base >= ltop && _viol!(
            r, "choice",
            string("choices[", i, "].base = ", c.base, " at or above lTop = ", ltop)
        )
    end
    # the chain from BFR: older records, older marks, marks within the stacks
    ch = ld.BFR
    if ch < 0 || ch > nc
        _viol!(r, "choice", string("BFR = ", ch, " outside 0..", nc))
    else
        prev = nothing
        steps = 0
        while ch != 0
            c = ld.choices[ch]
            steps += 1
            if steps > nc + 1
                _viol!(r, "choice", "the choice-point chain does not end")
                break
            end
            if c.unlinked
                _viol!(
                    r,
                    "choice",
                    string("choices[", ch, "] is on the chain but marked unlinked")
                )
            end
            if c.frame < 0 || c.frame > nf
                _viol!(
                    r,
                    "choice",
                    string("choices[", ch, "].frame = ", c.frame, " outside 0..", nf)
                )
            end
            if c.mark.trailtop != NOT_A_MARK
                if c.mark.globaltop < 0 || c.mark.globaltop > gtop
                    _viol!(
                        r, "choice-mark",
                        string(
                            "choices[",
                            ch,
                            "].mark.globaltop = ",
                            c.mark.globaltop,
                            " above gTop = ",
                            gtop
                        )
                    )
                end
                if c.mark.trailtop < 0 || c.mark.trailtop > ntr
                    _viol!(
                        r, "choice-mark",
                        string(
                            "choices[",
                            ch,
                            "].mark.trailtop = ",
                            c.mark.trailtop,
                            " above the trail's ",
                            ntr
                        )
                    )
                end
                if prev !== nothing && prev.mark.trailtop != NOT_A_MARK &&
                    (
                        c.mark.globaltop > prev.mark.globaltop ||
                        c.mark.trailtop > prev.mark.trailtop
                    )
                    _viol!(
                        r, "choice-mark",
                        string(
                            "choices[", ch, "]'s mark is above the newer choice point's"
                        )
                    )
                end
            end
            if c.parent < 0 || c.parent >= ch
                _viol!(
                    r,
                    "choice",
                    string(
                        "choices[",
                        ch,
                        "].parent = ",
                        c.parent,
                        ": not an older choice point"
                    )
                )
                break
            end
            prev = c
            ch = c.parent
        end
    end
    nfl = ld.nfliframes
    if nfl < 0 || nfl > length(ld.fliframes)
        _viol!(
            r,
            "fliframe",
            string("nfliframes = ", nfl, " outside 0..", length(ld.fliframes))
        )
        nfl = 0
    end
    for i in 1:nfl
        f = ld.fliframes[i]
        r.cells += 1
        i > 1 && f.base <= ld.fliframes[i - 1].base &&
            _viol!(
                r, "fliframe",
                string(
                    "fliframes[",
                    i,
                    "].base = ",
                    f.base,
                    " not above fliframes[",
                    i - 1,
                    "]"
                )
            )
        (f.parent < 0 || f.parent >= i) && _viol!(
            r, "fliframe",
            string(
                "fliframes[", i, "].parent = ", f.parent, ": not an older foreign frame"
            )
        )
        if f.mark.trailtop != NOT_A_MARK &&
            (f.mark.globaltop > gtop || f.mark.trailtop > ntr)
            _viol!(
                r, "fliframe",
                string("fliframes[", i, "].mark (", f.mark.trailtop, ", ", f.mark.globaltop,
                    ") above the trail ", ntr, " / gTop ", gtop)
            )
        end
    end
    nq = ld.nqueries
    if nq < 0 || nq > length(ld.queries)
        _viol!(r, "query", string("nqueries = ", nq, " outside 0..", length(ld.queries)))
        nq = 0
    end
    for i in 2:nq
        r.cells += 1
        ld.queries[i].base <= ld.queries[i - 1].base && _viol!(
            r, "query", string("queries[", i, "].base not above queries[", i - 1, "]")
        )
    end
    return nothing
end

# ORIGINAL: the side values of the local stack's cells: grounded values, as the value table's (`_check_vbox!`).
function _check_side_values!(r::stack_report, ld::PL_local_data)::Nothing
    for i in 1:min(ld.lTop, length(ld.slots))
        ld.slots[i] == SLOT_VALUE && kind(ld.slot_values[i]) !== GND &&
            _viol!(r, "side-value", string("slot_values[", i, "] is no grounded value"))
    end
    return nothing
end

# ORIGINAL: every check, into a report.
function _check_stacks(ld::PL_local_data, allow_marks::Bool)::stack_report
    r = stack_report()
    _check_global_cells!(r, ld, allow_marks)
    _check_ref_chains!(r, ld)
    _check_vbox!(r, ld)
    _check_side_values!(r, ld)
    _check_trail!(r, ld)
    _check_attvar_chain!(r, ld)
    _check_local_records!(r, ld)
    return r
end

"""
    stack_violations(ld; allow_marks=false) -> Vector{String}

The invariants of the global stack, the trail and the local records that do not hold, one text each (empty: the
stacks are sound). `allow_marks` accepts the collector's MARK/FIRST bits (during a collection only).
"""
function stack_violations(ld::PL_local_data; allow_marks::Bool=false)::Vector{String}
    r = _check_stacks(ld, allow_marks)
    r.dropped > 0 && push!(r.msgs, string("... and ", r.dropped, " more"))
    return r.msgs
end

# PORT: pl-gc.c checkStacks as check_stacks!
# DIVERGES: not a transliteration. Upstream's `checkStacks` (compiled under `O_DEBUG`/`O_MAINTENANCE` only, the
# `HAVE_CHECK_STACKS` block of pl-gc.c:3912-4310) walks the frames from the VM state, `checkData`s every argument,
# variable and foreign-frame term reference it reaches and sums a key; the kernel has no pointers to follow and its
# words are its own (`pl-data.h` tags over POSITIONS, `ORIGINAL` value-table words), so this checks the INVARIANTS the
# collector will rely on, over the kernel's representation, and reports every violation as text instead of asserting
# the first: the cells of the global stack (tag, storage, range, compound heads and their arities, reference chains,
# the value table's boxes, MARK/FIRST bits), the trail's entries, the attributed-variable chain, the frame, choice,
# foreign-frame and query records. The local stack's WORDS are not scanned: a frame's variable cells hold stale words
# until their first write (`clearUninitialisedVarsFrame`), which no invariant over the words can tell from a corrupt
# one; the collector's own mark phase (G1-3) reads the live ones. The `key` upstream returns is the number of cells
# checked here. The record pools are checked in their live ranges (`frames[1:nframes]`, …).
"""
    check_stacks!(ld; allow_marks=false) -> Int

Check the stacks (`stack_violations`); throw a `StackInvariantError` carrying the whole report if any invariant
fails, else return how many cells and records were examined (upstream's `checkStacks` returns a key; a count here,
so a test can tell a check that looked at something from one that looked at nothing).
"""
function check_stacks!(ld::PL_local_data; allow_marks::Bool=false)::Int
    r = _check_stacks(ld, allow_marks)
    if !isempty(r.msgs)
        r.dropped > 0 && push!(r.msgs, string("... and ", r.dropped, " more"))
        throw(StackInvariantError(r.msgs))
    end
    return r.cells
end

# PORT: pl-gc.c PL_check_stacks
# DIVERGES: none of value — `HAVE_CHECK_STACKS` is defined only in the `O_DEBUG || O_MAINTENANCE` block
# (pl-gc.c:4215), which a release build of swipl (the pin) leaves out, so upstream returns false without checking.
"`PL_check_stacks()`: false, as the pinned release build answers (pl-gc.c); `check_stacks!` is the kernel's checker."
function PL_check_stacks(ld::PL_local_data)::Bool
    return false
end

# PORT: pl-gc.c $check_stacks as pl_dcheck_stacks1_va
# (PRED_IMPL("$check_stacks", 1, check_stacks, 0), pl-gc.c:4288-4301 at the pin, inside the `O_DEBUG`/`O_MAINTENANCE` block that holds `checkStacks`;
# `'$check_stacks'(+Label)`: an atom is printed as `[thread N] Checking stacks [Label] ...` before the check and ` (done)` after it; it always succeeds:
#     { char *s = NULL;
#       if ( PL_get_atom_chars(A1, &s) )
#         Sdprintf("[thread %d] Checking stacks [%s] ...", PL_thread_self(), s);
#       checkStacks(NULL);
#       if ( s )
#         Sdprintf(" (done)\n");
#       succeed;
#     }
# )
# DIVERGES: the pinned release build leaves this predicate out of `BeginPredDefs(gc)` (the `O_DEBUG || O_MAINTENANCE` line of pl-gc.c:5937-5939), so it is
# NOT in `PL_predicates_from_gc` and swipl 10.1.20 raises `existence_error(procedure, '$check_stacks'/1)`: a host that calls the function directly gets it.
# `checkStacks(NULL)` is `check_stacks!` (its DIVERGES); a broken invariant is a thrown `StackInvariantError`, where upstream's `assert` stops
# the process. `Sdprintf` writes to `Serror(ld)` (`_init_Serror!`); `PL_get_atom_chars` takes a
# text atom: a reserved symbol (`[]`) and a blob give no label, as upstream's.
"`'\$check_stacks'(+Label)`: check the stacks (`check_stacks!`), printing the label of an atom argument around the check (pl-gc.c); not registered, a release build has none."
function pl_dcheck_stacks1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    label = _atom_cstring(ld, A1)                           # char *s = NULL; PL_get_atom_chars(A1, &s)
    if label !== nothing
        _init_Serror!(
            ld,
            string("[thread ", PL_thread_self(ld), "] Checking stacks [", label, "] ...")
        )
    end
    check_stacks!(ld)                                       # checkStacks(NULL)
    label === nothing || _init_Serror!(ld, " (done)\n")     # if ( s ) Sdprintf(" (done)\n")
    return FTRUE
end

# ── the stack collector's statistics and scheduler (G1-GC, piece G1-1; pl-gc.c:524-703, :3834-3909, :4592-4606) ──
# DIVERGES (D8, audit D-0634): the pinned build collects atoms and clauses in its collector thread (flag `gc_thread`, O_PLMT), and so does the
# kernel (`GCthread`, `GCmain`, src/pl-thread.jl; not with one Julia thread), and `enterGC`/`leaveGC`
# (src/pl-gcdriver.jl) hold the engine's `scan_lock` against its scans. Everything below stays ZERO until `garbageCollect` (src/pl-gcdriver.jl) calls
# `gc_stat_start!` and `gc_stat_end!` around a collection.

# PORT: pl-fli.h PL_pending as pendingGcSignal
# DIVERGES: see `raiseSignal`.
"Is the signal `sig` pending (pl-fli.h `PL_pending`)?"
pendingGcSignal(ld::PL_local_data, sig::Int)::Bool =
    ((@atomic :monotonic ld.gc.sig_pending) & SIGMASK_MASK(sig)) != 0

# PORT: pl-fli.c PL_clearsig as clearGcSignal!
# DIVERGES: see `raiseSignal`; `HAS_LD` always holds.
"Clear the signal `sig` and recompute `alerted`; false for an invalid signal number (pl-fli.c `PL_clearsig`)."
function clearGcSignal!(ld::PL_local_data, sig::Int)::Bool
    IS_VALID_SIGNAL(sig) || return false                            # if ( IS_VALID_SIGNAL(sig) && HAS_LD )
    @atomic ld.gc.sig_pending &= ~SIGMASK_MASK(sig)                 # WSIGMASK_CLEAR(LD->signal.pending, sig)
    updateAlerted(ld)                                               # updateAlerted(LD)
    return true
end

# PORT: pl-gc.c STAT_NEXT_INDEX
"The ring index after `i` in a window of `GC_STAT_WINDOW_SIZE` entries (0-based, pl-gc.c `STAT_NEXT_INDEX`)."
STAT_NEXT_INDEX(i::Int)::Int = i + 1 == GC_STAT_WINDOW_SIZE ? 0 : i + 1

# PORT: pl-gc.c STAT_PREV_INDEX
"The ring index before `i` in a window of `GC_STAT_WINDOW_SIZE` entries (0-based, pl-gc.c `STAT_PREV_INDEX`)."
STAT_PREV_INDEX(i::Int)::Int = i > 0 ? i - 1 : GC_STAT_WINDOW_SIZE - 1

# PORT: pl-gc.c gc_percentage
# DIVERGES (the decomposition's "*100" is wrong): a FRACTION, as upstream: `gc_time/(gc_time+prolog_time)`, 0.0 when no time was spent.
"The fraction of the CPU time of the window `stat` spent collecting (pl-gc.c `gc_percentage`)."
gc_percentage(stat::gc_stat)::Float64 =
    stat.gc_time == 0.0 ? 0.0 : stat.gc_time / (stat.gc_time + stat.prolog_time)

# PORT: pl-gc.c gc_stat_aggregate as gc_stat_aggregate!
# DIVERGES: the arrays are 1-based vectors, `aggr_index` stays 0-based (`aggr[aggr_index + 1]`); `reason` is summed, not averaged, as upstream's.
"Aggregate the last `GC_STAT_WINDOW_SIZE` collections into the next `aggr` entry: sums divided by the window size (pl-gc.c `gc_stat_aggregate`)."
function gc_stat_aggregate!(stats::gc_stats)::Nothing
    this = stats.aggr[stats.aggr_index + 1]
    gb = 0
    ga = 0
    tb = 0
    ta = 0
    lo = 0
    gt = 0.0
    pt = 0.0
    rs = UInt64(0)
    for i in 1:GC_STAT_WINDOW_SIZE                          # memset(this, 0); then the sums
        l = stats.last[i]
        gb += l.global_before
        ga += l.global_after
        tb += l.trail_before
        ta += l.trail_after
        lo += l.local_used
        gt += l.gc_time
        pt += l.prolog_time
        rs += l.reason
    end
    this.global_before = gb ÷ GC_STAT_WINDOW_SIZE
    this.global_after = ga ÷ GC_STAT_WINDOW_SIZE
    this.trail_before = tb ÷ GC_STAT_WINDOW_SIZE
    this.trail_after = ta ÷ GC_STAT_WINDOW_SIZE
    this.local_used = lo ÷ GC_STAT_WINDOW_SIZE
    this.gc_time = gt / GC_STAT_WINDOW_SIZE
    this.prolog_time = pt / GC_STAT_WINDOW_SIZE
    this.reason = rs                                        # not divided
    stats.aggr_index = STAT_NEXT_INDEX(stats.aggr_index)
    return nothing
end

# PORT: pl-gc.c gc_stat_start as gc_stat_start!
# DIVERGES: the stacks' sizes are `_used_stack` (bytes, src/pl-prims.jl); `stats` is `ld.gc.stats` or any `gc_stats` (the white-box tests' own).
"Start the statistics of a collection: the sizes before, the CPU time spent since the last one; `reason` 0 takes the pending request (pl-gc.c `gc_stat_start`)."
function gc_stat_start!(ld::PL_local_data, stats::gc_stats, reason::UInt64)::Nothing
    this = stats.last[stats.last_index + 1]
    cpu = ThreadCPUTime(CPU_USER)

    if stats.last_index == 0 && this.global_before != 0
        gc_stat_aggregate!(stats)
    end

    if reason == 0
        reason = stats.request
    end
    stats.request = 0

    this.reason = reason
    this.global_before = _used_stack(ld, :global)
    this.trail_before = _used_stack(ld, :trail)
    this.local_used = _used_stack(ld, :local)
    this.prolog_time = cpu - stats.thread_cpu
    stats.thread_cpu = cpu
    return nothing
end

# PORT: pl-gc.c gc_stat_end as gc_stat_end!
# DIVERGES: `LD->stacks.global.gced_size` and `.trail.gced_size` are `ld.gc.global_policy.gced_size` and `ld.gc.trail_policy.gced_size`; `PL_raise(SIG_TUNE_GC)`
# is `raiseSignal` (a pending bit: the handler, `gc_tune_handler` pl-setup.c:838, is src/pl-setup.jl's, run by `handleSignals`).
# SYNC: 10.1.21 25ebf765d (the argument `minor`)
"End the statistics of a collection: the sizes after, the time it took, the totals; asks for `prolog:tune_gc/3` above 20% (pl-gc.c `gc_stat_end`)."
function gc_stat_end!(ld::PL_local_data, stats::gc_stats, minor::Bool)::gc_stat
    this = stats.last[stats.last_index + 1]
    cpu = ThreadCPUTime(CPU_USER)

    this.global_after = _used_stack(ld, :global)
    this.trail_after = _used_stack(ld, :trail)
    this.gc_time = cpu - stats.thread_cpu
    stats.thread_cpu = cpu
    stats.last_index = STAT_NEXT_INDEX(stats.last_index)

    ld.gc.global_policy.gced_size = this.global_after
    ld.gc.trail_policy.gced_size = this.trail_after

    stats.totals.global_gained += this.global_before - this.global_after
    stats.totals.trail_gained += this.trail_before - this.trail_after
    stats.totals.time += this.gc_time
    stats.totals.collections += 1
    minor && (stats.totals.minor_collections += 1)

    if gc_percentage(this) > 0.2
        raiseSignal(ld, SIG_TUNE_GC)
    end

    return this
end

# PORT: pl-gc.c last_gc_stats
"The statistics of the most recent collection (pl-gc.c `last_gc_stats`)."
last_gc_stats(stats::gc_stats)::gc_stat = stats.last[STAT_PREV_INDEX(stats.last_index) + 1]

# PORT: pl-gc.c gc_avg
"The mean of `gc_percentage` over the `aggr` window (pl-gc.c `gc_avg`)."
function gc_avg(stats::gc_stats)::Float64
    d = 0.0
    for i in 1:GC_STAT_WINDOW_SIZE
        d += gc_percentage(stats.aggr[i])
    end
    d /= GC_STAT_WINDOW_SIZE
    return d
end

# PORT: pl-gc.c unify_gc_reason
# The shift of `ur` is upstream's 36, `GC_USER` is bit 40: copied as is (pl-gc.c:696).
"Unify `t` with `gc(GlobalOverflow, GlobalRequest, TrailOverflow, TrailRequest, Exception, User)`, the bytes of the reason of `stat` (pl-gc.c `unify_gc_reason`)."
function unify_gc_reason(ld::PL_local_data{T}, t::term_t, stat::gc_stat)::Bool where {T}
    r = stat.reason
    go = Int((r >> 0) & 0xff)
    gr = Int((r >> 8) & 0xff)
    to = Int((r >> 16) & 0xff)
    tr = Int((r >> 24) & 0xff)
    ex = Int((r >> 32) & 0xff)
    ur = Int((r >> 36) & 0xff)

    return PL_unify_term(
        _query_gd(ld), ld, t, PL_FUNCTOR, _err_functor(ld, :gc, 6),
        PL_INT, go, PL_INT, gr, PL_INT, to, PL_INT, tr, PL_INT, ex, PL_INT, ur
    )
end

# PORT: pl-gc.c unify_gc_stats
# DIVERGES: the ring `index` is 0-based as upstream's, `stats` a vector indexed `index + 1`.
"Unify `t` with the list of the `gc_stats(Reason, GlobalBefore, GlobalAfter, TrailBefore, TrailAfter, Local, GcTime, GcPercentage)` of the entries of the ring `stats` that hold a collection, newest first (pl-gc.c `unify_gc_stats`)."
function unify_gc_stats(
    ld::PL_local_data{T}, t::term_t, stats::Vector{gc_stat}, index::Int
)::Bool where {T}
    tail = PL_copy_term_ref(ld, t)
    head = PL_new_term_ref(ld)
    rt = PL_new_term_ref(ld)

    for i in 1:GC_STAT_WINDOW_SIZE
        index = STAT_PREV_INDEX(index)
        this = stats[index + 1]

        if this.global_before != 0
            PL_unify_list(ld, tail, head, tail) || return false
            PL_put_variable(ld, rt) || return false
            unify_gc_reason(ld, rt, this) || return false
            PL_unify_term(
                _query_gd(ld), ld, head, PL_FUNCTOR, _err_functor(ld, :gc_stats, 8),
                PL_TERM, rt,
                PL_INTPTR, this.global_before, PL_INTPTR, this.global_after,
                PL_INTPTR, this.trail_before, PL_INTPTR, this.trail_after,
                PL_INTPTR, this.local_used,
                PL_FLOAT, this.gc_time, PL_FLOAT, gc_percentage(this)
            ) || return false
        end
    end

    return PL_unify_nil(ld, tail)
end

# PORT: pl-gc.c gc_statistics as pl_dgc_statistics5_va
# (PRED_IMPL("$gc_statistics", 5, gc_statistics, 0), pl-gc.c:4592; `'$gc_statistics'(-Last, -Aggr, -LastPercentage, -AggrPercentage, -Average)`)
"`'\$gc_statistics'(-Recent, -Aggregated, -LastFraction, -AggregatedFraction, -Average)` (pl-gc.c): the stack collector's statistics."
function pl_dgc_statistics5_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4, A5 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__t0 + 4
    stats = ld.gc.stats
    last = last_gc_stats(stats)
    aggr = stats.aggr[STAT_PREV_INDEX(stats.aggr_index) + 1]

    return if (
        unify_gc_stats(ld, A1, stats.last, stats.last_index) &&
        unify_gc_stats(ld, A2, stats.aggr, stats.aggr_index) &&
        PL_unify_float(ld, A3, gc_percentage(last)) &&
        PL_unify_float(ld, A4, gc_percentage(aggr)) &&
        PL_unify_float(ld, A5, gc_avg(stats))
    )
        FTRUE
    else
        FFALSE
    end
end

# PORT: pl-gc.c BeginPredDefs as PL_predicates_from_gc
# DIVERGES: `$gc_statistics/5` only; `$check_stacks/1` (O_DEBUG or O_MAINTENANCE: not in a release build) and `gc_counts/1` (GC_COUNTING) are not
# in the pinned build; `PRED_DEF` ors in `PL_FA_VARARGS`.
"pl-gc.c's registration table (`BeginPredDefs(gc)`): the entries of a release build."
const PL_predicates_from_gc = (
    PL_extension("\$gc_statistics", 5, pl_dgc_statistics5_va, PL_FA_VARARGS),
)

# ORIGINAL: `sizeStackP(&GD->combined_stack)`. `setupProlog` sets the name, gc and overflow_id of this record (pl-setup.c:127-129), not its base and max.
"The size in bytes of upstream's record for the combined stack, as `considerGarbageCollect` reads it."
const COMBINED_STACK_SIZE = 0

# PORT: pl-gc.c considerGarbageCollect
# DIVERGES: `Stack s` is `:global`, `:trail`, `:local` or `:combined` (`nothing` = NULL: the global and the trail, as `&GD->combined_stack`); the stacks are not
# structs: sizes are `_used_stack` (bytes), the combined stack's size is `COMBINED_STACK_SIZE`, and `gc`, `small`, `factor`,
# `gced_size` are `ld.gc.global_policy` etc. `PL_raise(SIG_GC)` is `raiseSignal` (a pending bit). The `DEBUG(MSG_GC_SCHEDULE, ...)` output is left out,
# and so is the arm of the topic `MSG_GC_STRESS` (10.1.21 25ebf765d), which upstream has in a debug build (`O_DEBUG`) only.
# The (*) of upstream: while no inference ran since the last collection (`LD->gc.inferences`) nothing is requested, and the stack's `gced_size` follows its use.
"Is a stack collection due (pl-gc.c `considerGarbageCollect`)? If so the request is recorded and `SIG_GC` raised; true when `SIG_GC` is pending."
function considerGarbageCollect(ld::PL_local_data, s::Union{Nothing, Symbol}=nothing)::Bool
    if truePrologFlag(ld, PLFLAG_GC)
        if pendingGcSignal(ld, SIG_GC)
            return true
        end

        if s === nothing || s === :combined
            return considerGarbageCollect(ld, :global) || considerGarbageCollect(ld, :trail)
        else
            pol = if s === :global
                ld.gc.global_policy
            elseif s === :trail
                ld.gc.trail_policy
            else
                ld.gc.local_policy
            end
            if pol.gc
                used = UInt(_used_stack(ld, s))                 # size_t: amount in actual use
                limit = UInt(COMBINED_STACK_SIZE) - UInt(_used_stack(ld, :local))
                space = limit > used ? limit - used : UInt(0)
                low = (_used_stack(ld, :local) + pol.small) % UInt

                if s === :global
                    low += UInt(_used_stack(ld, :trail))
                else
                    low += UInt(_used_stack(ld, :global)) ÷ 8
                end

                if ld.gc.inferences == ld.statistics.inferences && !ld.exception_processing
                    pol.gced_size = used                        # (*)
                    return false
                end

                if used > pol.factor * pol.gced_size + low
                    # request on the stack (MSG_GC_SCHEDULE)
                elseif space < limit ÷ 8 && used > pol.gced_size + limit ÷ 32
                    # request on low space (MSG_GC_SCHEDULE)
                else
                    return false
                end

                ld.gc.stats.request = UInt64(
                    s === :global ? GC_GLOBAL_REQUEST : GC_TRAIL_REQUEST
                )

                return raiseSignal(ld, SIG_GC)
            end
        end
    end

    return false
end

# PORT: pl-gc.c call_tune_gc_hook
# DIVERGES: the database is the running query's (`_query_gd`); `PROCEDURE_tune_gc3` is its `procedures_tune_gc3`, made by initBuildIns!
# (`PL_predicate("tune_gc", 3, "prolog")`, pl-ext.c:385-386 at the pin; ALLOC-FIX f). The caller, `gc_tune_handler` (pl-setup.c:838-840, on `SIG_TUNE_GC`), is src/pl-setup.jl's; `gc_stat_end!` raises
# `SIG_TUNE_GC` (`raiseSignal`) when a collection took more than 20% and `handleSignals` runs the handler at the next safe point.
"Call `prolog:tune_gc(+GcTime, +LastFraction, +AggregatedFraction)` if the program defines it (pl-gc.c `call_tune_gc_hook`)."
function call_tune_gc_hook(ld::PL_local_data{T})::Nothing where {T}
    gd = _query_gd(ld)
    proc = gd.procedures_tune_gc3                   # PROCEDURE_tune_gc3, made by initBuildIns! (pl-ext.c:385-386)

    if isDefinedProcedure(gd, proc)
        fid = PL_open_foreign_frame(ld)
        if fid != 0
            av = PL_new_term_refs(ld, 3)
            stats = ld.gc.stats
            last = last_gc_stats(stats)
            aggr = stats.aggr[STAT_PREV_INDEX(stats.aggr_index) + 1]

            if PL_unify_float(ld, av, last.gc_time) &&
                PL_unify_float(ld, av + 1, gc_percentage(last)) &&
                PL_unify_float(ld, av + 2, gc_percentage(aggr))
                PL_call_predicate(
                    gd, ld, nothing, PL_Q_NODEBUG | PL_Q_PASS_EXCEPTION, proc, av
                )
            end

            PL_close_foreign_frame(ld, fid)
        end
    end
    return nothing
end

# PORT: pl-gc.c blockGC
# DIVERGES: `gc_status` is `ld.gc.status` (pl-gc.c `#define gc_status LD->gc.status`).
"Block the collector unless `flags` has `ALLOW_GC`, the shifter unless it has `ALLOW_SHIFT` (pl-gc.c `blockGC`)."
function blockGC(ld::PL_local_data, flags::Int)::Nothing
    if (flags & ALLOW_GC) == 0
        ld.gc.status.blocked += 1
    end
    if (flags & ALLOW_SHIFT) == 0
        ld.shift_status.blocked += 1
    end
    return nothing
end

# PORT: pl-gc.c unblockGC
"Undo `blockGC` for the same `flags` (pl-gc.c `unblockGC`)."
function unblockGC(ld::PL_local_data, flags::Int)::Nothing
    if (flags & ALLOW_GC) == 0
        ld.gc.status.blocked -= 1
    end
    if (flags & ALLOW_SHIFT) == 0
        ld.shift_status.blocked -= 1
    end
    return nothing
end
