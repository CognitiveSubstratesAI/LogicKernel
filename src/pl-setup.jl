# UPSTREAM: swipl-devel src/pl-setup.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-incl.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/SWI-Prolog.h @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# What the kernel takes from SWI-Prolog's start-up (pl-setup.c): allocating and emptying the stacks
# of a thread, which leaves one foreign frame at the base of the local stack; since V5d the local
# stack's spare — room reserved above its `max` for handling a stack overflow — given back after
# an exception (`trim_stack`, `trimStacks`).

# setup:1631 the local stack's spare: `512*SIZEOF_WORD + LOCAL_MARGIN` bytes, here in positions.
"`SIGSTKSZ` of Linux x86-64 (`<bits/sigstack.h>`): the bytes `initAltSignalStack` allocates."
const SIGSTKSZ = 8192

"The alternate signal stack of a thread: upstream's `LD->signal.alt_stack` (`void *`, NULL: none), caller-owned (pl-global.h `signal`)."
mutable struct alt_signal_stack
    alt_stack::Union{Nothing, Vector{UInt8}}
end

alt_signal_stack() = alt_signal_stack(nothing)

"The spare of a new local stack, in positions (pl-setup.c `allocStacks`)."
const LOCAL_SPARE = 512 + LOCAL_MARGIN
# setup:1630, :1634 the global stack's spare, `512*SIZEOF_WORD`, and the trail's, `256*SIZEOF_WORD`.
"The spare of a new global stack, in positions (pl-setup.c `allocStacks`)."
const GLOBAL_SPARE = 512
"The spare of a new trail, in positions (pl-setup.c `allocStacks`)."
const TRAIL_SPARE = 256

# PORT: pl-setup.c init_stack as init_stack!
# DIVERGES: the local stack's, in positions; there is no name (the overflow's context names it,
# src/pl-alloc.jl); `min_free`, `gced_size` and the policy, which every stack has, are `_init_stack_params!`. The cells and the
# record pools' first records are made by `_resize_local!`; `stack_malloc` allocated them upstream.
"Set up the local stack: `size` positions, of which `spare` are reserved above its `max` (pl-setup.c)."
function init_stack!(ld::PL_local_data{T}, size::Int, spare::Int)::Nothing where {T}
    ld.lTop = 0                                 # s->top = s->base
    _resize_local!(ld, size)
    ld.local_spare = spare
    ld.local_def_spare = spare
    ld.lMax = size - spare                      # s->max = addPointer(s->base, size - spare)
    return nothing
end

# ORIGINAL: the part of `init_stack` that is the same for the four stacks (pl-setup.c:1589, :1591-1593 at 18168e62): `s->min_free`, `s->gced_size` and
# `gcPolicy(s, GC_FAST_POLICY)`, which sets `s->gc` as well.
"Set the parameters of a new stack: what is free after a trim, the size after the last collection, the policy (pl-setup.c `init_stack`)."
function _init_stack_params!(ld::PL_local_data, s::gc_stack_policy)::Nothing
    s.min_free = STACK_MIN_FREE                 # s->min_free = 256*sizeof(word)
    s.gced_size = 0                             # size after last gc
    gcPolicy(ld, s, GC_FAST_POLICY)
    return nothing
end

# PORT: pl-setup.c allocStacks as allocStacks!
# DIVERGES: the local stack's cells — there is no global, trail or argument stack of fixed size (they
# grow on demand) — and in positions: `minlocal` (4 K words) is `LOCAL_INITIAL`, its spare
# `LOCAL_SPARE`; the global stack's and the trail's spares are reserved below their modelled sizes (since L1f f1b;
# G1-D: `_globalMax`, `_trailMax`, src/pl-gc.jl); nothing is allocated that can fail.
"Allocate the local stack of a new thread (pl-setup.c)."
function allocStacks!(ld::PL_local_data{T})::Bool where {T}
    ld.global_spare = ld.global_def_spare = GLOBAL_SPARE    # init_stack(global, …, 512*SIZEOF_WORD)
    ld.global_size = GLOBAL_INITIAL                         # iglobal = nextStackSizeAbove(minglobal-1) (pl-setup.c:1599/1605; G1-D: a modelled size, `grow_stacks!`)
    init_stack!(ld, LOCAL_INITIAL, LOCAL_SPARE)
    ld.trail_spare = ld.trail_def_spare = TRAIL_SPARE       # init_stack(trail, …, 256*SIZEOF_WORD)
    ld.trail_size = TRAIL_INITIAL                           # itrail = nextStackSizeAbove(mintrail-1) (pl-setup.c:1601/1604; G1: a modelled size, `_growTrail!`)
    ld.gc.argument_def_spare = 0                            # init_stack(argument, …, 0)

    _init_stack_params!(ld, ld.gc.global_policy)
    _init_stack_params!(ld, ld.gc.local_policy)
    _init_stack_params!(ld, ld.gc.trail_policy)
    _init_stack_params!(ld, ld.gc.argument_policy)
    ld.gc.local_policy.min_free = LOCAL_MARGIN              # LD->stacks.local.min_free = LOCAL_MARGIN;

    return true
end

# PORT: pl-setup.c freeStacks as freeStacks!
# DIVERGES: the stacks are the vectors of the local data, not three `stack_malloc` blocks: freeing is emptying them (the global
# stack's words, its value table and the boxes of its values; the local stack's cells and its frame, choice-point, foreign-frame and
# query records; the trail; the argument stack) and setting their tops to 0 (upstream sets the bases and the tops to NULL). The
# `gBase--` that gives back the `MARK_MASK` word `allocStacks` / `emptyStacks` put under the base has no twin (nothing is stored under it).
# The record pools keep their least number of records (their counts go to 0); a following `allocStacks!` and `emptyStacks!` make the stacks again.
"Free the stacks of a thread: every stack is empty and its top is 0 (pl-setup.c `freeStacks`)."
function freeStacks!(ld::PL_local_data{T})::Nothing where {T}
    if !isempty(ld.gstack) || !isempty(ld.slots) || ld.gTop != 0    # if ( gBase ): the local stack is in that block
        empty!(ld.gstack)                                   # stack_free(gBase)
        empty!(ld.vtable)
        empty!(ld.vbox)
        empty!(ld.vblob)
        ld.gblob = 0
        ld.gTop = 0                                         # gTop = NULL; gBase = NULL
        empty!(ld.slots)                                    # lTop = NULL; lBase = NULL (the local stack is in the same block)
        empty!(ld.slot_values)
        ld.lTop = 0
        ld.nframes = 0
        ld.nchoices = 0
        ld.nfliframes = 0
        ld.nqueries = 0
        _give_back!(ld.slots)
        _give_back!(ld.slot_values)
        _cut_pool!(ld.frames, _pool_least(ld.frames))
        _cut_pool!(ld.choices, _pool_least(ld.choices))
        _cut_pool!(ld.fliframes, _pool_least(ld.fliframes))
        _cut_pool!(ld.queries, _pool_least(ld.queries))
    end
    if !isempty(ld.trail)                                   # if ( tBase )
        empty!(ld.trail)                                    # stack_free(tBase); tTop = NULL; tBase = NULL
        ld.trail_size = 0
    end
    ld.gc.remembered = gc_remembered()                      # free(LD->gc.remembered.addrs): see gen_remember() (11.1.0 e7955051e)
    if !isempty(ld.astack) || ld.aTop != 0                  # if ( aBase )
        empty!(ld.astack)                                   # stack_free(aBase); aTop = NULL; aBase = NULL
        ld.aTop = 0
    end
    return nothing
end

# PORT: pl-setup.c trim_stack as trim_stack!
# DIVERGES: the local stack's, in positions.
"Reserve the local stack's spare again above its `max`, as far as its free room allows (pl-setup.c)."
function trim_stack!(ld::PL_local_data{T})::Nothing where {T}
    if ld.local_spare < ld.local_def_spare
        reduce = ld.local_def_spare - ld.local_spare
        room = ld.lMax - ld.lTop                # roomStackP(s)
        if room < reduce
            reduce = max(room, 0)               # SYNC: 10.1.21: never below the top
        end
        ld.lMax -= reduce                       # s->max = addPointer(s->max, -reduce)
        ld.local_spare += reduce
    end
    return nothing
end

# PORT: pl-setup.c trim_stack as trim_stack_global!
# (pl-setup.c:1665-1681 at 18168e62)
# DIVERGES (since L1f f1b; G1-E): the global stack's, in positions. `roomStackP(s)` is the room under the modelled size,
# `_globalMax(ld) - gTop` (src/pl-gc.jl: upstream's `gMax - gTop`); `_globalMax` counts the spare out, so `global_spare +=
# reduce` is `s->max -= reduce; s->spare += reduce`. As upstream, a room smaller than the reserve caps it, and
# with no room nothing is reserved.
"Reserve the global stack's spare again, as far as its room allows (pl-setup.c)."
function trim_stack_global!(ld::PL_local_data)::Nothing
    if ld.global_spare < ld.global_def_spare
        reduce = ld.global_def_spare - ld.global_spare
        room = _globalMax(ld) - ld.gTop                     # roomStackP(s)
        if room < reduce
            reduce = max(room, 0)               # SYNC: 10.1.21: never below the top
        end
        ld.global_spare += reduce                           # s->max -= reduce; s->spare += reduce
    end
    return nothing
end

# PORT: pl-setup.c trim_stack as trim_stack_trail!
# DIVERGES (since L1f f1b; G1-E): as `trim_stack_global!`, the trail's: its room is `_trailMax(ld) - length(ld.trail)`
# (src/pl-gc.jl: upstream's `tMax - tTop`).
"Reserve the trail's spare again, as far as its room allows (pl-setup.c)."
function trim_stack_trail!(ld::PL_local_data)::Nothing
    if ld.trail_spare < ld.trail_def_spare
        reduce = ld.trail_def_spare - ld.trail_spare
        room = _trailMax(ld) - length(ld.trail)             # roomStackP(s)
        if room < reduce
            reduce = max(room, 0)               # SYNC: 10.1.21: never below the top
        end
        ld.trail_spare += reduce                            # s->max -= reduce; s->spare += reduce
    end
    return nothing
end

# PORT: pl-setup.c trimStacks as trimStacks!
# DIVERGES: without `resize` the three spares are reserved again (`trim_stack!`, `_global!`, `_trail!`). `lTop` is
# raised to the query's saved argument pointer while the spares are reserved, as upstream's.
# `LD->trim_stack_requested` is cleared first (pl-setup.c:1715); `outOfStack!` sets it and `garbageCollect` reads it (G1-A);
# SECURE_GC's clearing and the debug checks are left out. With `resize` the record pools are cut too (`_trim_pools!`), unless the shift is
# blocked: upstream's records lie in the block that `growStacks` makes smaller.
"Reclaim the local stack's spare after an exception (pl-setup.c)."
function trimStacks!(ld::PL_local_data{T}, resize::Bool)::Nothing where {T}
    ld.trim_stack_requested = false             # LD->trim_stack_requested = false
    if resize
        growStacks(ld, GROW_TRIM, GROW_TRIM, GROW_TRIM)
        ld.shift_status.blocked == 0 && _trim_pools!(ld)
    end
    lsave = ld.lTop
    if ld.query != 0                            # saved registers above lTop
        q = ld.queries[ld.query]
        if q.registers_fr != 0 && q.registers_argp.form == ARGP_SLOT &&
            q.registers_argp.pos > ld.lTop
            ld.lTop = q.registers_argp.pos
        end
    end
    if !resize
        trim_stack!(ld)
        trim_stack_global!(ld)
        trim_stack_trail!(ld)
    end
    ld.lTop = lsave
    return nothing
end

# PORT: pl-setup.c emptyStack
# DIVERGES: only the parameter record's half: `s->top = s->base` is each stack's own reset in `emptyStacks!` (`ld.lTop = 0`,
# `ld.gTop = 0`, `empty!(ld.trail)`, `ld.aTop = 0`), which have no common stack struct.
"Forget the size after the last collection of a stack (pl-setup.c `emptyStack`)."
function emptyStack(s::gc_stack_policy)::Nothing
    s.gced_size = 0
    return nothing
end

# PORT: pl-setup.c gcPolicy
# DIVERGES: the stack is one of the four parameter records in `ld.gc`, compared by identity as upstream compares the `Stack` pointers.
"Set a stack's collection policy: only the global and the trail stack are collected (pl-setup.c)."
function gcPolicy(ld::PL_local_data, s::gc_stack_policy, policy::Int)::Nothing
    s.gc = (s === ld.gc.global_policy || s === ld.gc.trail_policy)
    if s.gc
        s.small = SMALLSTACK
        s.factor = 3
        s.policy = policy
    else
        s.small = 0
        s.factor = 0
        s.policy = 0
    end
    return nothing
end

# ORIGINAL (S13LVTR): a new term reference is an unbound slot (`new_term_ref`, as upstream); the engine's own ones that
# `emptyStacks!` makes are read through a PERMANENT global cell (see its note), which is made here.
"A new term reference that references a fresh global cell, for the engine's permanent ones (`emptyStacks!`)."
function _new_permanent_ref!(ld::PL_local_data)::term_t
    t = PL_new_term_ref(ld)
    _slot_new_var!(ld, t + 1)
    return t
end

# PORT: pl-setup.c emptyStacks as emptyStacks!
# DIVERGES: the argument stack is emptied.
# `BFR` and `LD->query` are cleared with the stack they point into; there is no `lTop && gTop` guard (the stacks always exist). Of the
# engine's permanent term references upstream allocates in the base foreign frame, the exception's
# four are (`exception_bin`, `exception_printed`, `exception.tmp`, `exception.pending`, in
# upstream's order), then since AV1 `attvar.head` and `attvar.tail`, each with a PERMANENT global cell
# (audit D-0122 Q1 (a), a representation-only divergence: upstream assigns the two local-stack cells
# themselves, pl-attvar.c:127 "on local stack!", and its own TBD, pl-wam.c:1565, names the global
# stack); `trim.dummy` follows `exception.pending`, as upstream's (the loop of `growStacks`, src/pl-gc.jl);
# `attvar.gc_attvars`, the collector's reference to the newest attvar link, is not made here: `save_grefs`
# (src/pl-gcmark.jl) makes it for the length of a collection, in a foreign frame of its own, and `restore_grefs` reads it back; since TAB1 TB4 `tabling.delay_list` (`init_delay_list`, after the
# attvar pair as upstream), since TB6 `tabling.idg_current` (one more reference and permanent cell, right after it as upstream).
# Since TX1e the undo list's cell is the FIRST global cell (`init_undo_list`, pl-setup.c:1557
# "must be first": `Undo!` finds it by position 1), allocated before the permanent cells above; it is not a term reference. So later term references
# lie at other absolute positions than in
# swipl: compare DIFFERENCES between positions with swipl, never absolute ones.
"Empty the local stack and the trail, then open the base foreign frame (pl-setup.c)."
function emptyStacks!(ld::PL_local_data{T})::Nothing where {T}
    ld.environment_frame = 0                    # environment_frame = NULL;
    ld.fli_context = 0                          # fli_context = NULL;
    ld.BFR = 0

    ld.lTop = 0                                 # emptyStack((Stack)&LD->stacks.local);
    ld.nframes = 0
    ld.nchoices = 0
    ld.nfliframes = 0
    ld.nqueries = 0
    ld.query = 0                                # LD->query = NULL;
    ld.aTop = 0                                 # emptyStack((Stack)&LD->stacks.argument);
    empty!(ld.trail)                            # emptyStack((Stack)&LD->stacks.trail);
    ld.gTop = 0                                 # emptyStack((Stack)&LD->stacks.global);
    _truncate_vtable!(ld)                       # (the value table with it: L1b stage C2)
    emptyStack(ld.gc.local_policy)              # s->gced_size = 0L (of the four)
    emptyStack(ld.gc.global_policy)
    emptyStack(ld.gc.trail_policy)
    emptyStack(ld.gc.argument_policy)
    ld.mark_bar = ld.gTop                       # LD->mark_bar = gTop;
    ld.gen_bar = ld.gTop                        # LD->gen_bar = gTop; (10.1.21 25ebf765d)

    PL_open_foreign_frame(ld)                   # (its Mark sets mark_bar = gTop, still 0: the undo cell comes after, as in pl-setup.c:1540-1557)
    ld.undo_list = init_undo_list(ld)           # LD->undo.undo_list = init_undo_list(): FIRST global cell, see __do_undo() (TX1e)
    ld.exception_term = 0
    ld.exception_bin = _new_permanent_ref!(ld)
    ld.exception_printed = _new_permanent_ref!(ld)
    ld.exception_tmp = _new_permanent_ref!(ld)                     # LD->exception.tmp
    ld.exception_pending = _new_permanent_ref!(ld)                 # LD->exception.pending
    ld.trim_dummy = PL_new_term_ref(ld)                            # LD->trim.dummy
    # the three the kernel RESETS (`setVar(*valTermRef(…))`, pl-wam.c resumeAfterException and
    # restore_after_query): their cells, made here below every mark the engine will take, are
    # PERMANENT — a reset makes the slot reference its cell again, unbound (`_reset_exception_slot!`).
    # Until 2026-10-15 a reset allocated a FRESH cell, which the next `Undo!` freed with the slot
    # still pointing at it; the next query laid a compound over the position and
    # `classify_exception` read its functor cell as a value word (test_db.jl's BoundsError).
    ld.exception_cells = unRef(ld.slots[ld.exception_bin + 1])
    @assert unRef(ld.slots[ld.exception_printed + 1]) == ld.exception_cells + 1
    @assert unRef(ld.slots[ld.exception_pending + 1]) == ld.exception_cells + 3
    # the wakeup list's two (AV1; audit D-0122 Q1 (a)): upstream's are cells of the LOCAL stack, assigned
    # with `TrailAssignment` ("on local stack!", pl-attvar.c); here each slot references a PERMANENT global
    # cell, as the exception's three, so the list lives in the cell ("empty" = the cell unbound) and every
    # trail entry stays global — upstream's own TBD (pl-wam.c, `TrailAssignment`'s comment) names the
    # global stack.
    ld.attvar_head = _new_permanent_ref!(ld)                       # LD->attvar.head
    ld.attvar_tail = _new_permanent_ref!(ld)                       # LD->attvar.tail
    @assert unRef(ld.slots[ld.attvar_tail + 1]) == unRef(ld.slots[ld.attvar_head + 1]) + 1
    ld.tabling.delay_list = init_delay_list(ld)                # LD->tabling.delay_list = init_delay_list(); (pl-setup.c:1558, TAB1 TB4)
    # TB6: the current IDG node (pl-setup.c:1559 `LD->tabling.idg_current = PL_new_term_ref()`, right after the delay list): its slot
    # references a PERMANENT global cell, as the wakeup list's head, so `set_idg_current` trails a global cell (src/pl-tabling.jl).
    ld.tabling.idg_current = _new_permanent_ref!(ld)
    destroyGlobalVars!(ld)                                     # destroyGlobalVars(): their values were on the stack that is empty now
    ld.tmp_h = PL_new_term_refs(ld, TMP_PTR_SIZE)              # for(i…) LD->tmp.h[i] = PL_new_term_ref()
    for i in 1:TMP_PTR_SIZE
        _slot_new_var!(ld, ld.tmp_h + i)                       # (each its PERMANENT cell, `tmp_cells`)
    end
    ld.tmp_top = 0                                             # LD->tmp.top = 0
    ld.tmp_cells = unRef(ld.slots[ld.tmp_h + 1])               # (PERMANENT, as the exception's: popTermRef)
    return nothing
end

# PORT: pl-setup.c gc_handler
# (pl-setup.c:829-834 at the pin, registered at :931 `PL_signal(SIG_GC|PL_SIGSYNC, gc_handler)`:
#     static void
#     gc_handler(int sig)
#     { (void)sig;
#       garbageCollect(0);
#     }
# DIVERGES: the collector is given the VM-state callback (`get_vmi_state`), as every kernel caller of `garbageCollect`; reason 0 takes
# `LD->gc.stats.request` (`gc_stat_start!`, pl-gc.c:573-574).
"The handler of `SIG_GC`: run the stack collector for the requested reason (pl-setup.c `gc_handler`)."
function gc_handler(ld::PL_local_data, sig::Int)::Nothing
    garbageCollect(ld, 0; vmi_state_of=get_vmi_state)
    return nothing
end

# PORT: pl-setup.c gc_tune_handler
# (pl-setup.c:836-841 at the pin, registered at :932 `PL_signal(SIG_TUNE_GC|PL_SIGSYNC, gc_tune_handler)`:
#     static void
#     gc_tune_handler(int sig)
#     { (void)sig;
#       call_tune_gc_hook();
#     }
"The handler of `SIG_TUNE_GC`: call the `prolog:tune_gc/3` hook (pl-setup.c `gc_tune_handler`)."
function gc_tune_handler(ld::PL_local_data, sig::Int)::Nothing
    call_tune_gc_hook(ld)
    return nothing
end

# PORT: pl-setup.c gc_trace_handler
# SYNC: 10.1.21
"""
The handler of `SIG_TRACE_GC` (pl-setup.c `gc_trace_handler`). The signal is synchronous: if printing a message raises an exception,
`print_gc_trace` returns false with the exception pending and `handleSignals` propagates it.
"""
function gc_trace_handler(ld::PL_local_data, sig::Int)::Nothing
    if !print_gc_trace(ld)
        @assert ld.exception_term != 0              # assert(exception_term)
    end
    return nothing
end

# ----- INIT5: the other signal handlers of pl-setup.c, `is_fatal_signal`, the termination signals, `cleanupSignals`, `resetSignals` -----
# (The kernel records the handlers as tokens (`SIGH_*`); `dispatch_signal` below runs them. `agc_handler` and `initAltSignalStack` follow below; neither is
# installed (nothing raises the atom-GC signal, no collection starts by itself; and Julia's signal stack stays).
# `alert_handler` is in the SETUP1 section below, `emptyStack`, `gcPolicy` and the signal-mask functions (`allSignalMask`, `listBlocked`,
# `blockSignals`, `unblockSignals`, `blockSignal`, `unblockSignal`) are in their own places in this file. All line numbers below are
# those of the pin's `src/pl-setup.c`.)

# PORT: pl-setup.c is_fatal_signal
# (swipl-devel 18168e629eab, src/pl-setup.c:460-483)
# DIVERGES (representation only): SIGFPE 8, the invalid memory reference 11 (`SIG_MEMFAULT`) and SIGILL 4 are numbers, the same on
# Linux and macOS; SIGBUS has another number than 11 on both, so upstream's test that the two differ holds.
"Whether `sig` is a signal the program cannot continue after (`SIGFPE`, `SIGSEGV`, `SIGBUS`, `SIGILL`, `SIGSYS`) (pl-setup.c)."
function is_fatal_signal(sig::Int)::Bool
    sig == 8 && return true                             # SIGFPE
    sig == 11 && return true                            # SIGSEGV
    sig == SIGBUS && return true
    sig == 4 && return true                             # SIGILL
    sig == SIGSYS && return true
    return false
end

# PORT: pl-setup.c abort_handler
# (swipl-devel 18168e629eab, src/pl-setup.c:851-856; registered by `initSignals` with `PL_signal(SIG_PLABORT|PL_SIGSYNC, abort_handler)`:
#     static void
#     abort_handler(int sig)
#     { (void)sig;
#       abortProlog();
#     }
# )
"The handler of `SIG_PLABORT`: raise `unwind(abort)` (pl-setup.c `abort_handler`); the exception is left pending."
function abort_handler(ld::PL_local_data, sig::Int)::Nothing
    abortProlog(ld)                                     # the answer is ignored
    return nothing
end

# PORT: pl-setup.c halt_handler
# (swipl-devel 18168e629eab, src/pl-setup.c:858-868; registered by `initSignals` with `PL_signal(SIG_PLHALT|PL_SIGSYNC, halt_handler)`)
# DIVERGES: the database is an argument (`GD->halt.status` is `gd.halt_status`); `Sdprintf` is `_qlf_Sdprintf!`. The failure branch cannot be taken
# here (`raise_halt_exception` with `force` true always raises), it is upstream's out-of-memory path.
"The handler of `SIG_PLHALT`: raise `unwind(halt(Status))` for the halt in progress (`gd.halt_status`), forced; where that fails, say so and end the process (pl-setup.c)."
function halt_handler(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sig::Int
)::Nothing where {T}
    if !raise_halt_exception(ld, gd.halt_status, true)
        _qlf_Sdprintf!(
            ld,
            string(
                "Failed to raise unwind(halt(",
                gd.halt_status & PL_CLEANUP_STATUS_MASK,
                "))\n"
            )
        )
        abortProlog(ld)
    end
    return nothing
end

# PORT: pl-setup.c hupHandler
# (swipl-devel 18168e629eab, src/pl-setup.c:717-724; registered by `initSignals` with `PL_signal(SIGHUP|PL_SIGSYNC, hupHandler)`)
# DIVERGES: the database and the local data are arguments; where the halt seam is off (`gd.halt_exit` false) `PL_halt` returns and so does this.
"The handler of `SIGHUP`: halt with status `128+sig` (pl-setup.c `hupHandler`); the answer of `PL_halt` is ignored."
function hupHandler(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sig::Int
)::Nothing where {T}
    PL_halt(gd, ld, 128 + sig)
    return nothing
end

# PORT: pl-setup.c terminate_handler
# (swipl-devel 18168e629eab, src/pl-setup.c:727-759; registered by `terminate_on_signal` for SIGTERM, SIGABRT and SIGQUIT)
# DIVERGES: `signal(sig, SIG_DFL)` and `kill(getpid(), sig)` are made where the OS handlers are installed (`initOSSignals!`); elsewhere the kill is the seam `_halt_exit!` with
# `128+sig` (the status a shell reports for a process killed by `sig`), as `abort_sig` does where the C ends the process. The hooks run through `run_on_halt!`,
# which empties the list first, with `128+sig`.
"The handler of `SIGTERM`, `SIGABRT` and `SIGQUIT`: run the exit hooks (`PL_exit_hook`) with `128+sig`, then end the process as the signal would (pl-setup.c)."
function terminate_handler(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sig::Int
)::Nothing where {T}
    run_on_halt!(ld, gd.os_exit_hooks, 128 + sig)
    os = gd.signals_handlers[SIGNAL_INDEX(sig)].os
    if os !== nothing && gd.halt_exit && set_sighandler(os, sig, OSIG_DFL)  # signal(sig, SIG_DFL)
        @static if !Sys.iswindows()                     # HAVE_KILL
            ccall(:kill, Cint, (Cint, Cint), Libc.getpid(), sig)        # does not return on thread 1
        end
    end
    _halt_exit!(gd, 128 + sig)                          # kill(getpid(), sig); Windows: exit(128+SIGTERM)
    return nothing
end

# ORIGINAL (S13RULE1M): the last lines of `sigCrashHandler` (os/pl-cstack.c): `signal(sig, SIG_DFL)` and `kill(pid, sig)`. The signals that handler
# is for are Julia's own (`OS_SIGNALS_LEFT`), which `set_sighandler` leaves alone, so the default action is set here, right before the kill.
"End the process by the default action of `sig`; nothing on Windows (no `kill`)."
function _os_kill_default(sig::Int)::Nothing
    @static if !Sys.iswindows()
        ccall(:signal, Ptr{Cvoid}, (Cint, Ptr{Cvoid}), sig, C_NULL)     # SIG_DFL
        _os_sigmask(1, sig)                                             # unblocked: the kill does not return
        ccall(:kill, Cint, (Cint, Cint), _signal_pid(), sig)
    end
    return nothing
end

# PORT: pl-setup.c cgc_handler
# (swipl-devel 18168e629eab, src/pl-setup.c:843-848; registered by `initSignals` with `PL_signal(SIG_CLAUSE_GC|PL_SIGSYNC, cgc_handler)`)
# DIVERGES: the database and the local data are arguments; the answer of `pl_garbage_collect_clauses!` is ignored, as the C's handler
# has no answer.
# SYNC: 10.1.21, 11.1.0 77c3148da
"""
The handler of `SIG_CLAUSE_GC` (pl-setup.c `cgc_handler`). The signal reaches a thread that is not the gc thread to run the global clause GC if
there is no gc thread, or to run the local clause GC for its thread-local predicates (see `localClauseGC`).
"""
function cgc_handler(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sig::Int
)::Nothing where {T}
    if gcByGCThread(ld)
        localClauseGCDue(ld) && gcCodeLevel(gd.modules.gc_sync) != GC_CODE_FALSE &&
            localClauseGC(gd, ld)
    else
        pl_garbage_collect_clauses!(gd, ld)             # also does the local clause GC
    end
    return nothing
end

# PORT: pl-setup.c terminate_on_signal
# (swipl-devel 18168e629eab, src/pl-setup.c:761-764)
# DIVERGES: the handler table is an argument; `PL_signal(signo, terminate_handler)` is `_signal_install!` with the token `SIGH_TERMINATE` and no flags.
"Make signal `signo` run `terminate_handler`: record it in the handler table (pl-setup.c `terminate_on_signal`)."
function terminate_on_signal!(
    handlers::Vector{sig_handler{T}}, signo::Int
)::Nothing where {T}
    _signal_install!(handlers, signo, SIGH_TERMINATE, 0)
    return nothing
end

# PORT: pl-setup.c initTerminationSignals
# (swipl-devel 18168e629eab, src/pl-setup.c:766-778)
# DIVERGES: the handler table is an argument; SIGTERM 15, SIGABRT 6 and SIGQUIT 3 are the numbers of Linux and macOS; on Windows
# SIGABRT is 22 and there is no SIGQUIT.
"Install `terminate_handler` for `SIGTERM`, `SIGABRT` and `SIGQUIT` (pl-setup.c `initTerminationSignals`)."
function initTerminationSignals!(handlers::Vector{sig_handler{T}})::Nothing where {T}
    terminate_on_signal!(handlers, 15)                  # SIGTERM
    terminate_on_signal!(handlers, Sys.iswindows() ? 22 : 6)            # SIGABRT
    Sys.iswindows() || terminate_on_signal!(handlers, 3)                # SIGQUIT
    return nothing
end

# PORT: pl-setup.c cleanupSignals
# (swipl-devel 18168e629eab, src/pl-setup.c:945-951)
# DIVERGES: the handler table is an argument; the `signames` table is the two tables `SIGNAMES` and `SIGNAMES_VIRTUAL` (`SIG_TUNE_GC` has no
# entry upstream either) and the flags of `SIGNAMES_FLAGS` do not matter to it. `PL_cleanup` calls it where the
# process ends or the memory is reclaimed: the handler records are the database's, and a database whose halt returns goes on.
"Return every signal of the signal table to its default state (pl-setup.c `cleanupSignals`): `unprepareSignal!` for each; `SIG_TUNE_GC` is not in the table and keeps its record."
function cleanupSignals!(handlers::Vector{sig_handler{T}})::Nothing where {T}
    for (_, sig) in SIGNAMES
        unprepareSignal!(handlers, sig)
    end
    for (_, sig) in SIGNAMES_VIRTUAL
        unprepareSignal!(handlers, sig)
    end
    return nothing
end

# PORT: pl-setup.c initAltSignalStack
# DIVERGES: `LD->signal.alt_stack` is the field of a caller-owned `alt_signal_stack` (the local data has none). The `malloc(SIGSTKSZ)` is
# made; `sigaltstack` and the `sigaction` of the stack-overflow signal (the C signal name; see pl-setup.c) are NOT called: the Julia runtime owns the process's signal stack and its
# handler for that signal (it reports a C-stack overflow itself), so installing a second one would replace them. Upstream answers true only when the
# main thread's `sigaction` succeeded; no handler is installed here, so the answer is false (as upstream's answer when `sigaltstack`
# or `malloc` fails, or on a thread that is not the main one).
"Allocate the alternate signal stack of `st` (pl-setup.c `initAltSignalStack`): false, no handler for the stack-overflow signal is installed."
function initAltSignalStack(st::alt_signal_stack)::Bool
    st.alt_stack = Vector{UInt8}(undef, SIGSTKSZ)       # LD->signal.alt_stack = malloc(SIGSTKSZ)
    return false
end

# PORT: pl-setup.c localSweepWanted
# SYNC: 10.1.21
"The local atoms of `ld` reached the threshold or a `gc_margin` (pl-setup.c)."
localSweepWanted(ld::PL_local_data)::Bool =
    ld.atoms_local.live >= ld.atoms_local.threshold || ld.atoms_local.units_due

# PORT: pl-setup.c agc_handler
# SYNC: 10.1.21
# DIVERGES: `AGC_wanted()` is an argument (the answer of pl-atom.c `AGC_wanted`, whose budget is the atom table's: this file has no
# atom table) and the handler answers whether `pl_garbage_collect_atoms` was called (upstream: void). `considerAGC` and
# `considerAGCType` (src/pl-atom.jl) raise the signal; while the margin is 0 (`do_init_atoms!`) they do not.
"The handler of `SIG_ATOM_GC`: collect atoms when one is wanted and the collector is not blocked (pl-setup.c `agc_handler`)."
function agc_handler(ld::PL_local_data{T}, sig::Int, agc_wanted::Bool)::Bool where {T}
    if agc_wanted && !gcByGCThread(ld) && ld.gc.status.blocked == 0     # if ( AGC_wanted() && !gcByGCThread() )
        _clear_unread_words!(ld)                        # ORIGINAL: see there (src/pl-gcdriver.jl)
        pl_garbage_collect_atoms(_query_gd(ld), ld)     # also does the local sweep
        return true
    elseif ld.gc.status.blocked == 0 && localSweepWanted(ld)
        considerLocalSweep(ld)
    end
    return false
end

# PORT: pl-setup.c dispatch_signal
# (pl-setup.c:486-633 at the pin 18168e629eab)
# DIVERGES: the engine is the argument (`GET_LD`), so the `!LD` branch (a signal on a thread without an engine) has no twin; the database is
# the engine's. `(*sh->handler)(sig)` is `_run_signal_handler` on the handler's token. `exit(4)` is the seam `_halt_exit!`, and
# `sysError`/`fatalError` end the process through the same seam: where it is off (`gd.halt_exit` false) `ProcessEnded` leaves the function.
# `PL_open_query` answering 0 (no room) is tested. `PL_rethrow()` (`O_THROW`, pl-incl.h:266) jumps to the running `PL_next_solution`: here the exception stays
# pending and the return delivers it, as `PL_throw`'s; whether one runs is `LD->query` (upstream: `LD->exception.throw_environment`). `unblockSignal(sig)` before
# that jump has no call: it takes back the block the OS puts on a signal while its handler runs, and no handler of ours runs in one (S13SIGOS).
"Handle signal `sig`, `sync` when at a safe point: run its Prolog handler, raise it as an error, or run its handler function, in a frame of its own (pl-setup.c)."
function dispatch_signal(ld::PL_local_data{T}, sig::Int, sync::Bool)::Nothing where {T}
    gd = _query_gd(ld)
    sh = gd.signals_handlers[SIGNAL_INDEX(sig)]     # SigHandler sh = &GD->signals.handlers[SIGNAL_INDEX(sig)]

    if (sh.flags & PLSIG_NOFRAME) != 0 && sh.handler != SIGH_NONE
        _run_signal_handler(gd, ld, sh.handler, sig)
        return nothing
    end

    lTopSave = ld.lTop                              # consTermRef(lTop)
    saved_current_signal = ld.signal_current
    saved_sync = ld.signal_is_sync

    if is_fatal_signal(sig) && sig == ld.signal_current
        sysError_noreturn(ld, "Recursively received fatal signal $sig")
    end

    if ld.gc.status.active && !IS_VSIG(sig)
        fatalError_noreturn(
            ld,
            "Received signal $sig ($(signal_name(sig))) while in $(ld.gc.stats.totals.collections)-th garbage collection"
        )
    end

    if (ld.critical != 0 || ((sh.flags & PLSIG_SYNC) != 0 && !sync)) &&
        sh.handler != SIGH_INTERRUPT &&             # sh->handler != PL_interrupt
        !is_fatal_signal(sig)
        PL_raise(ld, sig)                           # wait for better times!
        return nothing
    end

    fid = PL_open_signal_foreign_frame(ld, sync)
    if fid == 0
        if is_fatal_signal(sig)
            sigCrashHandler(gd, ld, sig)            # should not return
            return nothing                          # (it does where `_halt_exit!` is off)
        end
        PL_raise(ld, sig)                           # no space; wait
        return nothing
    end

    sync || blockGC(ld, 0)
    ld.signal_current = sig
    saved_fresh = ld.tabling.fresh_component        # see tbl_discard_fresh_component (SYNC: 11.1.3 c7d9ef55e)
    ld.tabling.fresh_component = nothing
    ld.signal_is_sync = sync

    # DIVERGES (S13FOLD2): the thread also prints its stack here when the stack signal asked for it, whatever handler the signal has
    sig == SIG_THREAD_SIGNAL && print_requested_backtrace(gd, ld, false)

    predicate = sh.predicate
    if predicate !== nothing
        sigterm = PL_new_term_ref(ld)
        olimit = ld.depth_info_limit
        ld.depth_info_limit = DEPTH_NO_LIMIT

        PL_put_atom_chars(ld, sigterm, codeunits(signal_name(sig)))
        qid = PL_open_query(gd, ld, nothing, PL_Q_PASS_EXCEPTION, predicate, sigterm)
        if qid != 0
            PL_next_solution(gd, ld, qid)           # cannot ignore return
            PL_cut_query(ld, qid)
        end
        ld.depth_info_limit = olimit
    elseif (sh.flags & PLSIG_THROW) != 0
        predname = ""                               # NULL
        arity = 0
        if ld.environment_frame != 0
            def = ld.frames[ld.environment_frame].predicate::Definition{T}
            predname = _message_text(def.name)             # stringAtom(environment_frame->predicate->functor->name)
            arity = Int(def.arity)
        end

        PL_error(ld, predname, arity, "", ERR_SIGNALLED, sig, signal_name(sig))
    elseif sh.handler != SIGH_NONE
        ex_pending = ld.exception_term != 0 && !sync
        olimit = ld.depth_info_limit
        ld.depth_info_limit = DEPTH_NO_LIMIT
        _run_signal_handler(gd, ld, sh.handler, sig)
        ld.depth_info_limit = olimit

        if !ex_pending && ld.exception_term != 0 && !sync   # handler: PL_raise_exception()
            fatalError_noreturn(
                ld,
                "Async exception handler for signal $(signal_name(sig)) ($sig) raised an exception"
            )
        end
    end

    ld.signal_current = saved_current_signal
    ld.tabling.fresh_component = saved_fresh        # SYNC: 11.1.3 c7d9ef55e
    ld.signal_is_sync = saved_sync
    if sync
        PL_close_foreign_frame(ld, fid)
    else
        PL_discard_foreign_frame(ld, fid)
    end
    lowerLTop!(ld, lTopSave)                        # lTop = (LocalFrame)valTermRef(lTopSave)

    sync || unblockGC(ld, 0)

    # we cannot return
    if is_fatal_signal(sig)
        if ld.exception_term != 0
            ld.query != 0 && return nothing         # PL_rethrow()
            sigCrashHandler(gd, ld, sig)            # should not return
            return nothing
        end
        _halt_exit!(gd, 4)                          # exit(4)
    end
    return nothing
end

# ORIGINAL (S13SIG2): `(*sh->handler)(sig)` — the handlers are tokens (`SIGH_*`), so the call is a chain of comparisons. The token
# `alert_handler` answers is the saved handler, which upstream's calls itself. A value above `SIGH_MAX` is the address of a C function
# (`'$foreign_function'(Address)` of `$on_signal/4`), called as upstream calls it: an address that is no such function ends the
# process there as here.
# DIVERGES: a negative value (upstream's cast makes an address above user space, and calling it is a memory fault) is not called.
"Run the handler function `handler` (a token, or a C function's address) for signal `sig` (`SIGH_NONE`: nothing)."
function _run_signal_handler(
    gd::PL_global_data{T}, ld::PL_local_data{T}, handler::Int, sig::Int
)::Nothing where {T}
    if handler == SIGH_ALERT
        handler = alert_handler(gd.signals_handlers, sig)
    end
    if handler == SIGH_GC
        gc_handler(ld, sig)
    elseif handler == SIGH_TUNE_GC
        gc_tune_handler(ld, sig)
    elseif handler == SIGH_TRACE_GC
        gc_trace_handler(ld, sig)
    elseif handler == SIGH_THREAD_SIGNAL
        executeThreadSignals(ld, sig)
    elseif handler == SIGH_ALARM
        on_alarm(gd, ld, sig)
    elseif handler == SIGH_AGC
        agc_handler(ld, sig, AGC_wanted(gd.atoms))
    elseif handler == SIGH_CGC
        cgc_handler(gd, ld, sig)
    elseif handler == SIGH_ABORT
        abort_handler(ld, sig)
    elseif handler == SIGH_HALT
        halt_handler(gd, ld, sig)
    elseif handler == SIGH_INTERRUPT
        PL_interrupt(ld, sig)
    elseif handler == SIGH_HUP
        hupHandler(gd, ld, sig)
    elseif handler == SIGH_TERMINATE
        terminate_handler(gd, ld, sig)
    elseif handler == SIGH_CRASH
        sigCrashHandler(gd, ld, sig)
    elseif handler > SIGH_MAX
        func = Ptr{Cvoid}(handler % UInt)                   # the address of a C function
        ccall(func, Cvoid, (Cint,), sig)                    # (*sh->handler)(sig)
    end
    return nothing
end

# PORT: pl-setup.c criticalAtomGC
# SYNC: 10.1.21
"""
`SIG_ATOM_GC` in a critical section such as `sig_atomic/1` (pl-setup.c): the local sweep calls no Prolog, so it is done now. A collection of
all atoms may print messages, so it must wait: then the signal stays pending until the section ends.
"""
function criticalAtomGC(ld::PL_local_data)::Nothing
    AGC_wanted(ld.atoms) && !gcByGCThread(ld) && return nothing

    @atomic ld.gc.sig_pending &= ~SIGMASK_MASK(SIG_ATOM_GC)     # WSIGMASK_CLEAR(LD->signal.pending, SIG_ATOM_GC)
    if ld.gc.status.blocked == 0 && localSweepWanted(ld)
        considerLocalSweep(ld)
    end
    updateAlerted(ld)
    return nothing
end

# PORT: pl-setup.c criticalClauseGC
# SYNC: 10.1.21
# DIVERGES: the size of `GD->procedures.dirty` is read under L_TABLE, as in `pl_garbage_collect_clauses!`.
"""
`SIG_CLAUSE_GC` in a critical section (pl-setup.c). The local clause GC calls no Prolog unless there is an event hook for erased clauses. If it
cannot run, we postpone it. The global clause GC must wait, so without a gc thread the signal remains pending if there are dirty predicates.
"""
function criticalClauseGC(ld::PL_local_data{T})::Nothing where {T}
    gd = _query_gd(ld)
    if localClauseGCDue(ld)
        if event_list_at(gd, ld, event_location{T}(PLEV_ERASED_CLAUSE, nothing)) !== nothing
            postponeLocalClauseGC(ld)
        else
            # (inference barrier, docs/architecture.md "The recursive group")
            Base.invokelatest(localClauseGC, gd, ld)::Int
        end
    end
    PL_LOCK(gd, L_TABLE)
    ndirty = length(gd.procedures_dirty)
    PL_UNLOCK(gd, L_TABLE)
    if gcByGCThread(ld) || ndirty == 0
        @atomic ld.gc.sig_pending &= ~SIGMASK_MASK(SIG_CLAUSE_GC)   # WSIGMASK_CLEAR(LD->signal.pending, SIG_CLAUSE_GC)
        updateAlerted(ld)
    end
    return nothing
end

# PORT: pl-setup.c handleSignals
# (pl-setup.c:1225-1270 at the pin)
# DIVERGES (G1-C, dispatcher decision 1): the pending signals are the bits of `ld.gc.sig_pending` (`SIGMASK_MASK`: one word,
# `SIGMASK_WORDS` 1, the first signal `MINSIGNAL`), dispatched by `dispatch_signal`. `HAS_LD` always holds.
# `LD->critical` is read (THR-T1); its writers are `startCritical`/`endCritical` below.
"Run the handlers of the pending signals; the number handled, 0 while an exception is pending, -1 when a handler raised one (pl-setup.c `handleSignals`)."
function handleSignals(ld::PL_local_data)::Int
    done = 0
    is_signalled(ld) || return 0                    # if ( !is_signalled() ) return 0;
    ld.exception_term != 0 && return 0              # signals are not handled while an exception is pending (SYNC: 10.1.21 f135e5790)
    @static if Sys.iswindows()                      # #ifndef __unix__: "on Unix we ask to signal twice"
        done = handleSigInt(ld)
        done != 0 && return done
    end
    if ld.critical != 0                             # if ( LD->critical )
        # SYNC: 10.1.21
        if ((@atomic :monotonic ld.gc.sig_pending) & SIGMASK_MASK(SIG_ATOM_GC)) != 0
            criticalAtomGC(ld)
        end
        if ((@atomic :monotonic ld.gc.sig_pending) & SIGMASK_MASK(SIG_CLAUSE_GC)) != 0
            criticalClauseGC(ld)
        end
        return 0
    end
    while (@atomic :monotonic ld.gc.sig_pending) != 0  # while( LD->signal.pending[i] )
        sig = MINSIGNAL                             # int sig = MINSIGNAL+SIGMASK_WIDTH*i;
        mask = UInt64(1)                            # sigmask_t mask = 1;
        while mask != 0                             # for( ; mask ; mask <<= 1, sig++ )
            if ((@atomic :monotonic ld.gc.sig_pending) & mask) != 0
                @atomic ld.gc.sig_pending &= ~mask  # ATOMIC_AND(&LD->signal.pending[i], ~mask);
                done += 1
                # (inference barrier, docs/architecture.md "The recursive group")
                Base.invokelatest(dispatch_signal, ld, sig, true)::Nothing  # dispatch_signal(sig, true);
                ld.exception_term != 0 && return -1 # if ( exception_term ) return -1;
            end
            mask <<= 1
            sig += 1
        end
    end
    done != 0 && updateAlerted(ld)                  # if ( done ) updateAlerted(LD);
    return done
end

# PORT: pl-setup.c handleSigInt
# `#ifndef __unix__` (pl-incl.h:364-368 defines it on macOS too): `handleSignals` asks it on Windows only. The body needs no Windows.
# 2 is SIGINT on every system.
"Handle a SIGINT that was raised again while pending, also in a critical region: 1 handled, -1 it raised, 0 none (pl-setup.c)."
function handleSigInt(ld::PL_local_data)::Int
    sigint_forced(ld) || return 0                   # LD->signal.forced == SIGINT
    (@atomic :monotonic ld.gc.sig_pending) & SIGMASK_MASK(W32_SIGINT) != 0 || return 0
    @atomic ld.gc.sig_pending &= ~SIGMASK_MASK(W32_SIGINT)
    @atomic ld.gc.sig_forced = 0
    # (inference barrier, docs/architecture.md "The recursive group")
    Base.invokelatest(dispatch_signal, ld, W32_SIGINT, true)::Nothing
    ld.exception_term != 0 && return -1
    updateAlerted(ld)
    return 1
end

# PORT: pl-setup.c startCritical
# (pl-setup.c:1313-1316 at the pin; THR-T1: `LD->critical++`)
"Enter a critical region: signals are not handled until the matching `endCritical` (pl-setup.c `startCritical`)."
function startCritical(ld::PL_local_data)::Nothing
    ld.critical += 1                                # LD->critical++;
    return nothing
end

# PORT: pl-setup.c endCritical
# (pl-setup.c:1319-1325 at the pin:
#     if ( --LD->critical == 0 && LD->alerted && exception_term ) return false;
#     return true;
# THR-T1)
"Leave a critical region; false when an exception is pending now that signals may be handled again (pl-setup.c `endCritical`)."
function endCritical(ld::PL_local_data)::Bool
    ld.critical -= 1                                # --LD->critical
    return !(
        ld.critical == 0 && (@atomic :monotonic ld.alerted) != 0 && ld.exception_term != 0
    )
end

# PORT: pl-setup.c PL_handle_signals
# (pl-setup.c:1193-1201 at the pin:
#     int
#     PL_handle_signals(void)
#     { GET_LD
#
#       if ( !is_signalled() )
#         return 0;
#       else
#         return handleSignals();
#     }
# )
# DIVERGES: as `handleSignals`'s (the collector's virtual signals). Its caller here is i_metacall_common's
# CHECK_INTERRUPT arm (src/pl-wam.jl) and assert_term's retry (src/pl-comp.jl); the long-loop callers
# (pl-list.c, pl-file.c, ...) keep their own DIVERGES lines.
"Run the pending signals' handlers when one is pending; 0, their number, or -1 for an exception (pl-setup.c `PL_handle_signals`)."
function PL_handle_signals(ld::PL_local_data)::Int
    if !is_signalled(ld)                            # if ( !is_signalled() )
        return 0
    else
        return handleSignals(ld)
    end
end

# PORT: pl-setup.c pl_signal_handler as pl_signal_handler!
# (pl-setup.c:636-639 at the pin:
#     static void
#     pl_signal_handler(int sig)
#     { dispatch_signal(sig, false);
#     }
# )
# DIVERGES: the OS handler is libuv's (`set_sighandler`) and raises the signal, so nothing calls this from `sigaction`; it is the ASYNCHRONOUS entry of
# `dispatch_signal`, taking the database (`GD`) and the engine (`GET_LD`) as arguments.
"The OS-signal entry of the kernel: dispatch `sig` as asynchronous, raising a `PLSIG_SYNC` signal pending (pl-setup.c `pl_signal_handler`)."
function pl_signal_handler!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sig::Int
)::Nothing where {T}
    # (inference barrier, docs/architecture.md "The recursive group")
    Base.invokelatest(dispatch_signal, ld, sig, false)::Nothing
    return nothing
end

# PORT: pl-setup.c resetSignals as resetSignals!
# (pl-setup.c:954-960 at the pin:
#     void
#     resetSignals(void)
#     { GET_LD
#
#       LD->signal.current = 0;
#       for (int i = 0; i < SIGMASK_WORDS; i++)
#         LD->signal.pending[i] = 0;
#     }
# )
# DIVERGES: the pending signals are the one word `ld.gc.sig_pending` (see `handleSignals`). `alerted` is NOT recomputed, as upstream's
# (it clears the bits only; the next `updateAlerted` drops `ALERT_SIGNAL`). On a second thread: the calling engine's own word. On a
# collection: no allocation.
"Forget every pending signal of the engine (pl-setup.c `resetSignals`)."
function resetSignals!(ld::PL_local_data)::Nothing
    ld.signal_current = 0                           # LD->signal.current = 0
    @atomic :monotonic ld.gc.sig_pending = UInt64(0)  # LD->signal.pending[i] = 0
    return nothing
end

# PORT: pl-setup.c no_local_ld
# (pl-setup.c:1851-1854 at the pin, `#ifndef no_local_ld`:
#     PL_local_data_t*
#     no_local_ld(void)
#     { return NULL; }
# )
# DIVERGES (THREAD): upstream's `GET_LD` fallback when the build has no thread-local engine: it answers "no engine". Here the engine
# is always an argument (`ld`), never looked up, so the answer is `nothing`; no caller exists. On a second thread: pure. On a collection:
# no allocation.
"The engine of a thread that has none: `nothing` (pl-setup.c `no_local_ld`)."
no_local_ld()::Nothing = nothing

# PORT: pl-setup.c initPrologStacks
# (pl-setup.c:1492-1511 at the pin: `LD->stacks.limit = limit; if ( !allocStacks() ) return false; …overflow_id…;
#  *gBase++ = MARK_MASK; gMax--; tMax--; emptyStacks(); return true`)
# DIVERGES: `limit` is in bytes (as the `stack_limit` flag) and is kept in positions (`ld.stacks_limit`, see `set_stack_limit!`). The four
# `overflow_id`s are the constants of the overflow errors (src/pl-alloc.jl names the stack in the error), kept nowhere; `*gBase++ =
# MARK_MASK; gMax--; tMax--` reserves the sweep mark's cell of the contiguous global stack and the trail's last cell: this global
# stack and trail have no such layout (the collector keeps its marks in a side table, src/pl-gcmark.jl), so there is no cell to
# reserve. On a second thread: the thread's own engine, as upstream's use from pl-thread.c. On a collection: it runs before the
# engine has any term to collect.
"Create the stacks of an engine: the limit, the local stack with its spare, the empty stacks and the base foreign frame (pl-setup.c)."
function initPrologStacks!(ld::PL_local_data, limit::Int)::Bool
    _set_stack_limit_bytes!(ld, limit)              # LD->stacks.limit = limit
    allocStacks!(ld) || return false                # if ( !allocStacks() ) return false;
    emptyStacks!(ld)                                # emptyStacks();
    return true
end

# PORT: pl-setup.c get_module as get_module_setup
# (pl-setup.c:1352-1360 at the pin, a static helper of `$on_signal/4`; pl-modul.c has another `get_module` with the same name, `get_module`
#  in src/pl-modul.jl, whose `create` form is this one's behaviour)
# DIVERGES: the module, or `nothing` with `type_error(atom, T)` raised, where upstream writes `*m` and returns false; `PL_new_module(a)` is
# `lookupModule` (created if there is none). On a second thread: `lookupModule` takes the module table's own discipline. On a
# collection: an atom word is no stack cell.
"The module named by the atom term reference `t`, created if none; `nothing` after raising `type_error(atom, T)` (pl-setup.c `get_module`)."
function get_module_setup(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, module_t{T}} where {T}
    a = PL_get_atom_ex(ld, t)                       # if ( !PL_get_atom_ex(t, &a) ) return false;
    a === nothing && return nothing
    return lookupModule(gd, a)                      # *m = PL_new_module(a);
end

# No upstream twin: the numbers of `signames` (below) on Linux (x86_64).
# A comment, not a docstring, as for every module-level constant the global-state lint reads.
const SIGNAMES_LINUX = (
    ("hup", 1), ("int", 2), ("quit", 3), ("ill", 4), ("abrt", 6), ("fpe", 8), ("kill", 9),
    ("segv", 11), ("pipe", 13), ("alrm", 14), ("term", 15), ("usr1", 10), ("usr2", 12),
    ("chld", 17), ("cont", 18), ("stop", 19), ("tstp", 20), ("ttin", 21), ("ttou", 22),
    ("trap", 5), ("bus", 7), ("stkflt", 16), ("urg", 23), ("io", 29), ("poll", 29),
    ("xcpu", 24), ("xfsz", 25), ("vtalrm", 26), ("prof", 27), ("pwr", 30), ("sys", 31),
    ("winch", 28)
)
# The same table with the numbers of macOS's <sys/signal.h>: it has `emt` and `info`, and no `stkflt`, `poll` and `pwr`.
const SIGNAMES_DARWIN = (
    ("hup", 1), ("int", 2), ("quit", 3), ("ill", 4), ("abrt", 6), ("fpe", 8), ("kill", 9),
    ("segv", 11), ("pipe", 13), ("alrm", 14), ("term", 15), ("usr1", 30), ("usr2", 31),
    ("chld", 20), ("cont", 19), ("stop", 17), ("tstp", 18), ("ttin", 21), ("ttou", 22),
    ("trap", 5), ("bus", 10), ("urg", 16), ("io", 23), ("xcpu", 24), ("xfsz", 25),
    ("vtalrm", 26), ("prof", 27), ("emt", 7), ("sys", 12), ("winch", 28), ("info", 29)
)
# The six signals of the C runtime's <signal.h> on Windows (mingw-w64 crt/signal.h:18-25).
const SIGNAMES_WIN = (
    ("int", 2), ("ill", 4), ("abrt", 22), ("fpe", 8), ("segv", 11), ("term", 15)
)
# PORT: pl-setup.c signames as SIGNAMES
# DIVERGES: (HALT1, for the audit) the signal numbers are written out, a table for Linux (x86_64), one for macOS and one for Windows:
# upstream reads them from the host's `<signal.h>`; the flags column is `SIGNAMES_FLAGS` and the Prolog signals from 32 up
# (`prolog:gc`, …) are `SIGNAMES_VIRTUAL` (Q10).
const SIGNAMES = if Sys.iswindows()
    SIGNAMES_WIN
elseif Sys.isapple()
    SIGNAMES_DARWIN
else
    SIGNAMES_LINUX
end

# `SIG_PROLOG_OFFSET`, `SIG_GC` and `SIG_TUNE_GC` (pl-incl.h) are defined in src/pl-incl.jl (G1-C: the run loop and the collector, included
# before this file, name them); the other virtual signal numbers are defined here.
# PORT: pl-incl.h MINSIGNAL
"The number of the first signal, with OS signals (pl-incl.h `HAVE_OS_SIGNALS`)."
const MINSIGNAL = 1
# PORT: pl-incl.h MAXSIGNAL
"The highest supported signal number (pl-incl.h)."
const MAXSIGNAL = 64
# PORT: pl-incl.h NUM_SIGNALS
"The number of signals (pl-incl.h)."
const NUM_SIGNALS = MAXSIGNAL - MINSIGNAL + 1
# PORT: pl-incl.h virtual_signum as SIG_ATOM_GC
# DIVERGES: the `SIG_*` numbers (`SIG_PROLOG_OFFSET + VSIG_*`) as `Int` constants; `O_ATOMGC` and `O_ENGINES` are on.
"Prolog signal: atom garbage collection (pl-incl.h `SIG_ATOM_GC`)."
const SIG_ATOM_GC = SIG_PROLOG_OFFSET + 0
"Prolog signal: run the thread's signal queue (pl-incl.h `SIG_THREAD_SIGNAL`)."
const SIG_THREAD_SIGNAL = SIG_PROLOG_OFFSET + 2
"Prolog signal: clause garbage collection (pl-incl.h `SIG_CLAUSE_GC`)."
const SIG_CLAUSE_GC = SIG_PROLOG_OFFSET + 3
"Prolog signal that unwinds to the top level (pl-incl.h `SIG_PLABORT`)."
const SIG_PLABORT = SIG_PROLOG_OFFSET + 4
"Prolog signal: halt (pl-incl.h `SIG_PLHALT`)."
const SIG_PLHALT = SIG_PROLOG_OFFSET + 5
# PORT: pl-incl.h SIG_USER_OFFSET
"The first signal number `PL_sigaction(0, ...)` may hand out (pl-incl.h: `SIG_PROLOG_OFFSET + VSIG_MAX`, `VSIG_MAX` 8)."
const SIG_USER_OFFSET = SIG_PROLOG_OFFSET + 8

# PORT: pl-setup.c PLSIG_USERFLAGS
"The range of the API-visible signal flags (pl-setup.c)."
const PLSIG_USERFLAGS = Int(0x0000ffff)
# PORT: pl-setup.c PLSIG_STATEFLAGS
"The range of the internal signal flags (pl-setup.c)."
const PLSIG_STATEFLAGS = Int(0xffff0000)
# PORT: pl-setup.c PLSIG_PREPARED
"Signal flag: the signal is prepared (pl-setup.c)."
const PLSIG_PREPARED = Int(0x00010000)
# PORT: pl-setup.c PLSIG_IGNORED
"Signal flag: the signal is ignored (pl-setup.c)."
const PLSIG_IGNORED = Int(0x00020000)
# PORT: SWI-Prolog.h PLSIG_THROW
"Signal flag: throw `signal(num, name)` (SWI-Prolog.h)."
const PLSIG_THROW = Int(0x0002)
# PORT: SWI-Prolog.h PLSIG_SYNC
"Signal flag: call the handler synchronously (SWI-Prolog.h)."
const PLSIG_SYNC = Int(0x0004)
# PORT: SWI-Prolog.h PLSIG_NOFRAME
"Signal flag: do not create a Prolog frame (SWI-Prolog.h)."
const PLSIG_NOFRAME = Int(0x0008)
# PORT: SWI-Prolog.h PLSIG_IGNORE
"Signal flag: ignore the signal entirely (SWI-Prolog.h)."
const PLSIG_IGNORE = Int(0x0010)

# ORIGINAL: the handler tokens `sig_handler.handler` holds (see `sig_handler`, src/pl-global.jl): upstream's C functions, named
# in the order the start-up installs them. `$on_signal/4` reports a token as `'$foreign_function'(Token)`.
"No handler function (a NULL `handler_t`)."
const SIGH_NONE = 0
"The handler function `PL_interrupt` (the `debug` handler, pl-trace.c)."
const SIGH_INTERRUPT = 1
"The handler function `terminate_handler` (pl-setup.c: `SIGTERM`, `SIGABRT`, `SIGQUIT`)."
const SIGH_TERMINATE = 2
"The handler function `hupHandler` (pl-setup.c: `SIGHUP`)."
const SIGH_HUP = 3
"The handler function `sigCrashHandler` (os/pl-cstack.c: `SIGILL`, `SIGBUS`, `SIGFPE`, `SIGSYS`)."
const SIGH_CRASH = 4
"The handler function `alert_handler` (pl-setup.c: the alert signal)."
const SIGH_ALERT = 5
"The handler function `agc_handler` (pl-setup.c: `SIG_ATOM_GC`)."
const SIGH_AGC = 6
"The handler function `gc_handler` (pl-setup.c: `SIG_GC`)."
const SIGH_GC = 7
"The handler function `gc_tune_handler` (pl-setup.c: `SIG_TUNE_GC`)."
const SIGH_TUNE_GC = 8
"The handler function `cgc_handler` (pl-setup.c: `SIG_CLAUSE_GC`)."
const SIGH_CGC = 9
"The handler function `abort_handler` (pl-setup.c: `SIG_PLABORT`)."
const SIGH_ABORT = 10
"The handler function `halt_handler` (pl-setup.c: `SIG_PLHALT`)."
const SIGH_HALT = 11
"The handler function `executeThreadSignals` (pl-thread.c: `SIG_THREAD_SIGNAL`)."
const SIGH_THREAD_SIGNAL = 12
# ORIGINAL (S13CTIME): the token of `on_alarm` (packages/clib/time.c), a handler function a foreign library installs.
const SIGH_ALARM = 13
"The handler function `gc_trace_handler` (pl-setup.c: `SIG_TRACE_GC`)."
const SIGH_TRACE_GC = 14
"The highest handler token."
const SIGH_MAX = 14

# PORT: pl-setup.c signames as SIGNAMES_VIRTUAL
# DIVERGES: the entries of the `signames` table that follow the OS signals (`prolog:atom_gc` …), here a table of their own; the
# kernel's numbers are `SIG_PROLOG_OFFSET + VSIG_*`. `SIG_TUNE_GC` has no entry upstream either.
const SIGNAMES_VIRTUAL = (
    ("prolog:atom_gc", SIG_ATOM_GC), ("prolog:gc", SIG_GC),
    ("prolog:thread_signal", SIG_THREAD_SIGNAL),
    ("prolog:clause_gc", SIG_CLAUSE_GC), ("prolog:abort", SIG_PLABORT),
    ("prolog:halt", SIG_PLHALT), ("prolog:trace_gc", SIG_TRACE_GC)
)

# PORT: pl-setup.c signames as SIGNAMES_FLAGS
# DIVERGES: the OS signals that start with a flag, `(number, flags)`: `fpe`, `alrm`, `xcpu`, `xfsz`, `vtalrm` throw, `pipe` is
# ignored (the other columns are 0).
const SIGNAMES_FLAGS = if Sys.iswindows()               # of these it has `fpe` only
    ((8, PLSIG_THROW),)
else
    (
        (8, PLSIG_THROW), (13, PLSIG_IGNORE), (14, PLSIG_THROW), (24, PLSIG_THROW),
        (25, PLSIG_THROW), (26, PLSIG_THROW)
    )
end

# PORT: pl-setup.c signal_index
# DIVERGES: `name` is a Julia string; the bound `strlen(name) < 12` is on its UTF-8 bytes, as upstream's.
"The number of the signal `name` names — `term`, or `SIGTERM` (an uppercase `SIG` prefix, then any case) — or -1 (pl-setup.c)."
function signal_index(name::AbstractString)::Int
    if startswith(name, "SIG") && ncodeunits(name) < 12
        name = lowercase(SubString(name, 4))            # strcpy(tmp, name+3); strlwr(tmp)
    end

    for (n, sig) in SIGNAMES
        n == name && return sig
    end
    for (n, sig) in SIGNAMES_VIRTUAL                    # the Prolog signals, listed after the OS signals
        n == name && return sig
    end

    return -1
end

# PORT: pl-setup.c signal_name
"The name of signal `sig`, or `\"unknown\"` (pl-setup.c)."
function signal_name(sig::Int)::String
    for (n, s) in SIGNAMES
        s == sig && return n
    end
    for (n, s) in SIGNAMES_VIRTUAL
        s == sig && return n
    end

    return "unknown"
end

# PORT: pl-setup.c PL_get_signum_ex
# DIVERGES: returns the number, or `nothing` with the error raised (see `PL_get_integer_ex`).
"""
The signal number term reference `sig` holds — an integer, or a signal name (`term`, `SIGTERM`) — in 1..31, or `nothing`
after raising `type_error(signal, Sig)` (neither) or `domain_error(signal, Sig)` (out of range, or no such name) (pl-setup.c).
"""
function PL_get_signum_ex(ld::PL_local_data{T}, sig::term_t)::Union{Nothing, Int} where {T}
    i = PL_get_integer(ld, sig)
    if i === nothing
        s = PL_get_chars(ld, sig, CVT_ATOM)
        if s !== nothing
            i = signal_index(String(map(Char, s)))
        else
            PL_error(ld, ERR_TYPE, mk_sym(T, :signal), sig)
            return nothing
        end
    end

    if i > 0 && i < 32                                  # where to get these?
        return i
    end

    PL_error(ld, ERR_DOMAIN, mk_sym(T, :signal), sig)
    return nothing
end

# PORT: pl-incl.h SIGNAL_INDEX
# DIVERGES: one-based (a Julia vector): `sig - MINSIGNAL + 1`.
"The position of signal `sig` in the handler table (pl-incl.h)."
SIGNAL_INDEX(sig::Int)::Int = sig - MINSIGNAL + 1

# PORT: pl-incl.h IS_VALID_SIGNAL
"Whether `sig` is a signal number (pl-incl.h)."
IS_VALID_SIGNAL(sig::Int)::Bool = sig >= MINSIGNAL && sig <= MAXSIGNAL

# PORT: pl-incl.h IS_VSIG
"Whether `sig` is a Prolog (virtual) signal (pl-incl.h)."
IS_VSIG(sig::Int)::Bool = sig >= SIG_PROLOG_OFFSET

# PORT: pl-incl.h SIGMASK_MASK
# DIVERGES: `SIGMASK_WORDS` is 1 (64 signals, a 64-bit `sigmask_t`), so `SIGMASK_WORD` is always 0 and `SIGMASK_BIT` is `sig - MINSIGNAL`.
"The bit of signal `sig` in the word of the pending signals (pl-incl.h); 0 for a number that is no signal."
SIGMASK_MASK(sig::Int)::UInt64 =
    IS_VALID_SIGNAL(sig) ? UInt64(1) << (sig - MINSIGNAL) : UInt64(0)

# ----- S13SIGOS: the OS signal handlers -----
# DIVERGES (S13SIGOS, for the whole block): upstream's `sigaction` handler runs `dispatch_signal` inside the interrupted code. A Julia
# function cannot run there (it may hit a safepoint, or interrupt the collector), so the handler is libuv's own C handler of a
# `uv_signal_t`, whose callback runs in a turn of Julia's event loop and only notes the signal; the kernel then raises it with
# `raiseSignal`, so every OS signal is served as a SYNCHRONOUS one, at the next call port.
#   Measured with Julia 1.13.4 (probes without the package):
#   - SIGINT, SIGTERM, SIGQUIT and SIGUSR1 are blocked in every thread and taken by the listener thread's `sigwait`
#     (src/signals-unix.c, `sigwait_sigs`): with a handle alone, `kill(getpid(), SIGTERM)` ends Julia. With the signal
#     unblocked in thread 1 the kernel of the OS hands it to that thread's handler: 3000 of 3000 arrived, for 15 also from another
#     process while Julia slept. `signalfd` and a `sigwait` of ours would compete with the listener for the same pending signal.
#   - a busy loop without a turn of the event loop never sees the signal, with one or two Julia threads: a running engine takes a
#     turn itself, in `inference_safepoint` (at most every 10 ms: a turn costs about 20 us) and after `kill/2`.
#   What differs: a long foreign call is not interrupted, and a read or a sleep that waits is not ended by the signal
#   (upstream's EINTR): a Prolog handler runs when the wait is over. `terminate_handler` runs during a wait.

# Signals whose handler stays Julia's: 4 SIGILL, 5 SIGTRAP, SIGBUS, 8 SIGFPE, 11 (`SIG_MEMFAULT`), SIGSYS (its own error reports) and
# SIGUSR2 (its threads signal each other with it).
const OS_SIGNALS_LEFT = (
    4, 5, os_number_ex(:SIGBUS), 8, 11, os_number_ex(:SIGUSR2), os_number_ex(:SIGSYS)
)
# ORIGINAL (S13FOLD2, audit D-1757): the signal that prints the Prolog stacks (`request_backtraces!`, src/os/pl-cstack.jl). It takes no
# signal from a Prolog program: on Linux it is the last real-time signal, SIGRTMAX, which has no name in `signames`, and a number above 31 is a
# Prolog signal for `on_signal/3`; the C library keeps the first two real-time signals, Julia and libuv use none. On macOS and
# the BSDs it is SIGINFO, "information request": Julia asks its own report with it, and a program's own handler for `info` goes first.
"The OS signal that prints the Prolog stack of every thread; 0 where there is none (Windows)."
const OS_SIGNAL_STACK = if Sys.islinux()
    64
elseif Sys.isbsd()
    29
else
    0
end

"Whether the arrived OS signal `sig` asks for the Prolog stacks: it is `OS_SIGNAL_STACK` and no program has prepared it."
_is_stack_signal(handlers::Vector{<:sig_handler}, sig::Int)::Bool =
    sig == OS_SIGNAL_STACK &&
    (IS_VSIG(sig) || (handlers[SIGNAL_INDEX(sig)].flags & PLSIG_STATEFLAGS) == 0)

const OS_SIGNAL_TURN_NS = UInt64(10_000_000)            # a running engine's turns of the event loop: at most one per 10 ms

# the actions `set_sighandler` takes: SIG_DFL, SIG_IGN, `pl_signal_handler`, and the action saved before ours
const OSIG_DFL = 0
const OSIG_IGN = 1
const OSIG_PL = 2
const OSIG_SAVED = 3

"The size of a `uv_signal_t` (libuv's handle type 16): the pointer to the `os_signals_t` is stored behind it."
_os_signal_size()::Int = Int(ccall(:uv_handle_size, Csize_t, (Cint,), 16))

"The libuv callback of an OS signal: note `sig` as arrived and wake the waiting task; runs in a turn of the event loop."
function _os_signal_cb(handle::Ptr{Cvoid}, sig::Cint)::Cvoid
    p = unsafe_load(Ptr{Ptr{Cvoid}}(handle + _os_signal_size()))
    os = unsafe_pointer_to_objref(p)::os_signals_t
    @atomic os.arrived |= UInt64(1) << (sig - 1)
    notify(os.wake)
    return nothing
end

# ORIGINAL (S13PLAT3): what a handler set with the C runtime's `signal` does on Windows. The runtime calls it on a thread of its own
# (SIGINT) or on the raising one; Julia lets such a thread run Julia code.
"Note `sig` as arrived in `os` and wake the waiting task."
function _os_signal_note(os::os_signals_t, sig::Int)::Nothing
    @atomic os.arrived |= UInt64(1) << (sig - 1)
    notify(os.wake)
    return nothing
end

"Block (`how` 0) or unblock (`how` 1) `sig` in the calling thread; whether it was blocked before."
function _os_sigmask(how::Int, sig::Int)::Bool
    set, old = zeros(UInt8, 128), zeros(UInt8, 128)     # sigset_t
    ccall(:sigemptyset, Cint, (Ptr{UInt8},), set)
    ccall(:sigaddset, Cint, (Ptr{UInt8}, Cint), set, sig)
    ccall(:pthread_sigmask, Cint, (Cint, Ptr{UInt8}, Ptr{UInt8}), how, set, old)
    return ccall(:sigismember, Cint, (Ptr{UInt8}, Cint), old, sig) == 1
end

"Give thread 1 the signal mask `os.unblock` asks for; from another thread, wake the task of thread 1 that does it."
function _os_mask_sync!(os::os_signals_t)::Nothing
    if Threads.threadid() != 1
        notify(os.wake)
        return nothing
    end
    want = @atomic os.unblock
    for sig in 1:64                                     # (64: `OS_SIGNAL_STACK`)
        bit = UInt64(1) << (sig - 1)
        if (want & bit) != 0 && (os.unblocked & bit) == 0
            _os_sigmask(1, sig) && (os.unblocked |= bit)
        elseif (want & bit) == 0 && (os.unblocked & bit) != 0
            _os_sigmask(0, sig)
            os.unblocked &= ~bit
        end
    end
    return nothing
end

"Stop and free the libuv handle of `sig`; the action of the signal is then `SIG_DFL`."
function _os_handle_close!(os::os_signals_t, sig::Int)::Nothing
    h = os.handles[sig]
    h == C_NULL && return nothing
    os.handles[sig] = C_NULL
    Base.iolock_begin()
    ccall(:uv_close, Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}), h, cglobal(:free))
    Base.iolock_end()
    return nothing
end

# ORIGINAL (S13PLAT3): the `__WINDOWS__` arm of `set_sighandler`: `signal(sig, func)`. Of the six signals the runtime supports, SIGABRT,
# SIGFPE, SIGILL and the memory fault stay Julia's (as `OS_SIGNALS_LEFT`); any other number the C answers with SIG_IGN and does
# nothing. As upstream, the handler is not set again when a signal came: the runtime has put the action back to SIG_DFL.
# The C runtime calls a SIGINT handler in a thread of its own. The entry of every `@cfunction` takes such a thread in (julia v1.13.5,
# src/codegen.cpp:7638 `allocate_gc_frame(ctx, b0, true)`, src/llvm-ptls.cpp:173 `jl_autoinit_and_adopt_thread`). The closure form
# is refused for ARM and PowerPC only (src/codegen.cpp:7982); this kernel's Windows is 64-bit x86.
@static if Sys.iswindows()
    function _set_sighandler_nt(os::os_signals_t, sig::Int, func::Int)::Bool
        sig == 2 || sig == 15 || return false           # SIGINT, SIGTERM
        saved = os.saved[sig]
        if func == OSIG_SAVED
            isempty(saved) && return false              # never changed
            new = reinterpret(Ptr{Cvoid}, saved)[1]
        elseif func == OSIG_PL
            if isempty(os.callbacks)
                push!(
                    os.callbacks,
                    @cfunction($(s -> _os_signal_note(os, Int(s))), Cvoid, (Cint,))
                )
            end
            new = Base.unsafe_convert(Ptr{Cvoid}, os.callbacks[1])
        else
            new = Ptr{Cvoid}(func)                      # SIG_DFL 0, SIG_IGN 1
        end
        old = ccall(:signal, Ptr{Cvoid}, (Cint, Ptr{Cvoid}), sig, new)
        old == Ptr{Cvoid}(typemax(UInt)) && return false            # SIG_ERR
        if func == OSIG_SAVED
            os.saved[sig] = UInt8[]
        elseif isempty(saved)
            os.saved[sig] = collect(reinterpret(UInt8, [old]))
        end
        return true
    end
end

# PORT: pl-setup.c set_sighandler
# (swipl-devel 18168e629eab, src/pl-setup.c:642-672)
# DIVERGES: see the block above. `func` is an action (`OSIG_*`); the old action is kept in `os.saved` at the first change, where upstream
# returns it for `saved_handler`. A signal of `OS_SIGNALS_LEFT` is left alone, and SIGCHLD is never ignored nor
# restored by `sigaction`: libuv's own child watcher shares it. The `__WINDOWS__` arm is `_set_sighandler_nt`.
"Set the OS action of signal `sig` to `func` (pl-setup.c `set_sighandler`); false where the OS or Julia keeps it."
function set_sighandler(os::os_signals_t, sig::Int, func::Int)::Bool
    @static Sys.iswindows() && return _set_sighandler_nt(os, sig, func)
    sig in OS_SIGNALS_LEFT && return false
    bit = UInt64(1) << (sig - 1)
    if func == OSIG_SAVED && isempty(os.saved[sig])
        return false                                    # never changed
    elseif isempty(os.saved[sig])
        old = zeros(UInt8, 256)                         # struct sigaction old
        ccall(:sigaction, Cint, (Cint, Ptr{Cvoid}, Ptr{UInt8}), sig, C_NULL, old) == 0 ||
            return false
        os.saved[sig] = old
    end

    if func == OSIG_PL
        os.handles[sig] != C_NULL && return true
        size = _os_signal_size()
        h = Libc.malloc(size + sizeof(Ptr{Cvoid}))
        h == C_NULL && return false                     # no memory for the handle: as a failing sigaction()
        unsafe_store!(Ptr{Ptr{Cvoid}}(h), C_NULL)       # handle->data: no Julia object, so the exit of Julia only closes it
        unsafe_store!(Ptr{Ptr{Cvoid}}(h + size), pointer_from_objref(os))
        cb = @cfunction(_os_signal_cb, Cvoid, (Ptr{Cvoid}, Cint))
        Base.iolock_begin()
        if ccall(:uv_signal_init, Cint, (Ptr{Cvoid}, Ptr{Cvoid}), Base.eventloop(), h) != 0
            Base.iolock_end()
            Libc.free(h)                                # no handle was made: `uv_close` must not see it
            os.saved[sig] = UInt8[]
            return false
        end
        rc = ccall(:uv_signal_start, Cint, (Ptr{Cvoid}, Ptr{Cvoid}, Cint), h, cb, sig)
        # referenced: with no live handle a waiting Julia thread sleeps outside the event loop and misses the signal
        Base.iolock_end()
        os.handles[sig] = h
        if rc != 0                                      # SIGKILL, SIGSTOP: as a failing sigaction()
            _os_handle_close!(os, sig)
            os.saved[sig] = UInt8[]
            return false
        end
        @atomic os.unblock |= bit
        _os_mask_sync!(os)
        return true
    end

    @atomic os.unblock &= ~bit                          # blocked while the action changes
    _os_mask_sync!(os)
    _os_handle_close!(os, sig)
    if func == OSIG_SAVED
        old = os.saved[sig]
        sig == SIGCHLD ||
            ccall(:sigaction, Cint, (Cint, Ptr{UInt8}, Ptr{Cvoid}), sig, old, C_NULL)
        os.saved[sig] = UInt8[]
        return true
    end
    sig == SIGCHLD && return false
    ccall(:signal, Ptr{Cvoid}, (Cint, Ptr{Cvoid}), sig, Ptr{Cvoid}(func))   # SIG_DFL 0, SIG_IGN 1
    @atomic os.unblock |= bit
    _os_mask_sync!(os)
    return true
end

# DIVERGES: SIGINT stays Julia's (its InterruptException) while its handler is `PL_interrupt`; it is installed when a program sets
# another handler (`on_signal(int, _, H)`).
"Make the OS action of `sig` what its record `sh` says; nothing where no OS handlers are installed (`sh.os`)."
function _os_signal_sync!(sh::sig_handler, sig::Int)::Nothing
    os = sh.os
    (os === nothing || IS_VSIG(sig)) && return nothing
    if (sh.flags & PLSIG_IGNORED) != 0
        set_sighandler(os, sig, OSIG_IGN)
    elseif (sh.flags & PLSIG_PREPARED) != 0 && !(sig == 2 && sh.handler == SIGH_INTERRUPT)
        set_sighandler(os, sig, OSIG_PL)
    elseif sig == OS_SIGNAL_STACK                       # SIGINFO, back from the program
        set_sighandler(os, sig, OSIG_PL)
    else
        set_sighandler(os, sig, OSIG_SAVED)
    end
    return nothing
end

"Raise the arrived OS signals in the engine `ld`; with `waiting`, `terminate_handler` runs at once (the engine is in a wait)."
function _os_signals_raise!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, os::os_signals_t, waiting::Bool
)::Nothing where {T}
    (@atomic os.arrived) == 0 && return nothing
    bits = @atomicswap os.arrived = UInt64(0)
    if OS_SIGNAL_STACK != 0 && (bits & (UInt64(1) << (OS_SIGNAL_STACK - 1))) != 0 &&
        _is_stack_signal(gd.signals_handlers, OS_SIGNAL_STACK)
        request_backtraces!(gd, ld, waiting)
    end
    for sig in 1:31
        (bits & (UInt64(1) << (sig - 1))) == 0 && continue
        sh = gd.signals_handlers[SIGNAL_INDEX(sig)]
        (sh.flags & PLSIG_PREPARED) == 0 && continue    # the handler was removed meanwhile
        if waiting && sh.handler == SIGH_TERMINATE && ld.critical == 0
            terminate_handler(gd, ld, sig)
        else
            raiseSignal(ld, sig)
        end
    end
    return nothing
end

# ORIGINAL (S13SPAN, audit D-1694): the test before `os_signals_turn!`, which the run loop makes itself (`inference_safepoint`): two reads,
# the thread's number and the clock, no allocation. False exactly when `os_signals_turn!(ld, false)` would do nothing.
"Whether a running engine's turn of the event loop is due: on thread 1, with a signal that came or 10 ms after the last turn."
@inline function os_signals_due(ld::PL_local_data)::Bool
    gd = ld.GD
    gd === nothing && return false                      # an engine without a database: no handler table
    os = gd.signals_handlers[1].os
    (os === nothing || Threads.threadid() != 1) && return false
    return (@atomic os.arrived) != 0 || _uv_hrtime() - os.last_turn >= OS_SIGNAL_TURN_NS
end

# ORIGINAL (S13SPAN): `time_ns()` calls `jl_hrtime`, whose only statement is this call. AllocCheck takes a function of Julia's runtime it
# does not know for one that may allocate, so the clock is read where the runtime reads it.
"The clock of `time_ns()`, in nanoseconds."
@inline _uv_hrtime()::UInt64 = ccall(:uv_hrtime, UInt64, ())

# ORIGINAL: S13IOTHR. `jl_process_events` turns the loop only in the thread that owns it and does nothing in any other (src/jl_uv.c), so
# with the loop on a thread of its own (`start_io_thread`) it would leave a signal that thread 1 sent to its own process for later, where
# swipl runs the handler before the goal after kill/2. `jl_iolock_begin` wakes the owner and takes the loop from it (src/jl_uv.c), so
# one turn can be taken here, whoever owns the loop.
"The `uv_run_mode` value `UV_RUN_NOWAIT` (uv.h)."
const UV_RUN_NOWAIT = Cint(2)

# ORIGINAL: S13IOTHR, the turn itself (see above). Without the setting the loop is where Julia put it, and the turn is Julia's own.
"""One turn of Julia's event loop, without waiting for an event, in the calling thread. Where `LOGICKERNEL_IO_THREAD` is set, whichever
thread owns the loop; else `jl_process_events`."""
function uv_turn!()::Nothing
    if ccall(:getenv, Cstring, (Cstring,), "LOGICKERNEL_IO_THREAD") == C_NULL
        ccall(:jl_process_events, Cint, ())
    else
        ccall(:jl_iolock_begin, Cvoid, ())
        ccall(
            :uv_run,
            Cint,
            (Ptr{Cvoid}, Cint),
            ccall(:jl_global_event_loop, Ptr{Cvoid}, ()),
            UV_RUN_NOWAIT
        )
        ccall(:jl_iolock_end, Cvoid, ())
    end
    return nothing
end

# DIVERGES: the turn is taken only on Julia thread 1 and raises in the engine that takes it: with threads, a busy engine raises the
# signal when it is the one that runs on Julia thread 1, whichever Prolog thread that is (upstream: the kernel of the OS picks the
# thread whose handler runs). While only engines on other Julia threads are busy, the signal waits.
"A running engine's turn of the event loop, on thread 1: the OS signals that came are raised in `ld`; `force`: also within 10 ms of the last."
function os_signals_turn!(ld::PL_local_data{T}, force::Bool)::Nothing where {T}
    gd = ld.GD
    gd === nothing && return nothing                    # an engine without a database: no handler table
    os = gd.signals_handlers[1].os
    (os === nothing || Threads.threadid() != 1) && return nothing
    now = time_ns()
    if force || now - os.last_turn >= OS_SIGNAL_TURN_NS
        os.last_turn = now
        _os_mask_sync!(os)
        uv_turn!()
    end
    _os_signals_raise!(gd, ld, os, false)
    return nothing
end

"The task that serves the OS signals while the engine `ld` waits; it stays on thread 1 and ends with `closeOSSignals!`."
function _os_signals_wait(
    gd::PL_global_data{T}, ld::PL_local_data{T}, os::os_signals_t
)::Nothing where {T}
    while true
        wait(os.wake)
        (@atomic os.open) || return nothing
        _os_mask_sync!(os)
        _os_signals_raise!(gd, ld, os, true)
    end
end

# ORIGINAL: upstream's `setupProlog` runs `initSignals` before the boot file is read; until then a signal has the OS's default action and
# ends the program. Here the database is booted before the options are read, and that takes long where the kernel's code is not compiled
# yet; Julia's listener thread takes these four signals meanwhile, and its orderly exit can wait for ever on a thread that is compiling
# (seen on SIGTERM, 27 Dec 2026). So the start command gives them their default action, on thread 1, until `initOSSignals!` takes them.
const OS_SIGNALS_LISTENED = (2, 3, 15, os_number_ex(:SIGUSR1))      # SIGINT, SIGQUIT, SIGTERM, SIGUSR1: `sigwait_sigs` of Julia

"Let the OS end the process at a signal Julia's listener thread would take (`listener` false), or give those signals back to it."
function _os_signals_listener!(listener::Bool)::Nothing
    @static Sys.iswindows() && return nothing
    Threads.threadid() == 1 || return nothing
    for sig in OS_SIGNALS_LISTENED
        _os_sigmask(listener ? 0 : 1, sig)
    end
    return nothing
end

# DIVERGES: the second half of `initSignals`: the table is made with the database, before the options are read, so the OS part runs
# when the `signals` flag is known. Only `main` asks for it, for a kernel that may end its process (`gd.halt_exit`): a kernel that is
# embedded or tested leaves every signal, Ctrl-C included, to Julia. Outside thread 1 nothing is installed.
"Install the OS handlers of the prepared signals when the `signals` flag is on; whether they are installed."
function initOSSignals!(gd::PL_global_data{T}, ld::PL_local_data{T})::Bool where {T}
    truePrologFlag(ld, PLFLAG_SIGNALS) || return false  # if ( truePrologFlag(PLFLAG_SIGNALS) )
    (gd.halt_exit && Threads.threadid() == 1) || return false
    gd.signals_handlers[1].os === nothing || return true
    _os_signals_listener!(true)                         # no change but for `start_swipl`: `os.unblocked` records a mask that was blocked
    os = os_signals_t()
    for sh in gd.signals_handlers
        sh.os = os
    end
    for sig in 1:31
        sh = gd.signals_handlers[SIGNAL_INDEX(sig)]
        (sh.flags & PLSIG_STATEFLAGS) != 0 && _os_signal_sync!(sh, sig)
    end
    OS_SIGNAL_STACK != 0 && set_sighandler(os, OS_SIGNAL_STACK, OSIG_PL)
    @async _os_signals_wait(gd, ld, os)
    return true
end

"Put back every OS action and mask that was there before `initOSSignals!` (the OS half of pl-setup.c `cleanupSignals`); the records stay."
function closeOSSignals!(gd::PL_global_data)::Nothing
    os = gd.signals_handlers[1].os
    os === nothing && return nothing
    for sig in 1:31
        set_sighandler(os, sig, OSIG_SAVED)
    end
    OS_SIGNAL_STACK != 0 && set_sighandler(os, OS_SIGNAL_STACK, OSIG_SAVED)
    for sh in gd.signals_handlers
        sh.os = nothing
    end
    @atomic os.open = false
    notify(os.wake)
    return nothing
end

# PORT: pl-setup.c prepareSignal
# DIVERGES: the OS handler is set by `_os_signal_sync!`, only where the OS handlers are installed (`initOSSignals!`); the old OS action is
# kept in `sh.os` and the token `saved_handler` stays 0.
"Prepare signal `sig` with the `PLSIG_*` flags `plsig_flags`: record its state (pl-setup.c); the handler record."
function prepareSignal!(
    handlers::Vector{sig_handler{T}}, sig::Int, plsig_flags::Int
)::sig_handler{T} where {T}
    sh = handlers[SIGNAL_INDEX(sig)]
    current_state = sh.flags & PLSIG_STATEFLAGS
    desired_state = (plsig_flags & PLSIG_IGNORE) != 0 ? PLSIG_IGNORED : PLSIG_PREPARED

    plsig_flags &= ~(PLSIG_STATEFLAGS | PLSIG_IGNORE)

    if current_state != desired_state
        sh.flags = 0                                    # clearFlags(sh)
        sh.flags |= desired_state | plsig_flags         # set(sh, desired_state|plsig_flags)
        _os_signal_sync!(sh, sig)                       # if ( !IS_VSIG(sig) ) set_sighandler(sig, ...)
    else
        sh.flags = (sh.flags & ~PLSIG_USERFLAGS) | plsig_flags
    end

    return sh
end

# PORT: pl-setup.c unprepareSignal
# DIVERGES: as `prepareSignal!`: the OS action to restore is in `sh.os`.
"Return signal `sig` to its default state (pl-setup.c)."
function unprepareSignal!(handlers::Vector{sig_handler{T}}, sig::Int)::Nothing where {T}
    sh = handlers[SIGNAL_INDEX(sig)]

    if (sh.flags & PLSIG_STATEFLAGS) != 0
        sh.flags = 0
        sh.handler = SIGH_NONE
        sh.predicate = nothing
        sh.saved_handler = SIGH_NONE
        _os_signal_sync!(sh, sig)                       # set_sighandler(sig, sh->saved_handler): the flags are 0
    end

    return nothing
end

# PORT: pl-setup.c PL_signal as _signal_install!
# DIVERGES: `PL_signal(sig|flags, func)` is `PL_sigaction` with a handler function and no predicate: for a signal not yet prepared
# (or one whose handler is another) it records `func` and prepares the signal with the flags; the kernel has no API entry point
# for it, so this is the call `initSignals!` makes, on a handler token.
"Record handler token `func` for signal `sig` with the flags `flags` (pl-setup.c `PL_signal`'s effect on a fresh record)."
function _signal_install!(
    handlers::Vector{sig_handler{T}}, sig::Int, func::Int, flags::Int
)::Nothing where {T}
    sh = handlers[SIGNAL_INDEX(sig)]
    if (sh.flags & PLSIG_PREPARED) == 0 || func != sh.saved_handler
        sh.handler = func
        sh.predicate = nothing
        sh.flags = (sh.flags & ~PLSIG_USERFLAGS) | flags
        prepareSignal!(handlers, sig, flags)
    end

    return nothing
end

# PORT: SWI-Prolog.h pl_sigaction_t
# DIVERGES: `sa_cfunction` is a handler TOKEN (`SIGH_*`, 0: none) as `sig_handler.handler`, where upstream holds a C function
# pointer; `sa_predicate` is the Prolog handler or `nothing`. The struct is mutable so `PL_sigaction` can fill `old` in place.
"A signal action (SWI-Prolog.h `pl_sigaction_t`): handler token, Prolog handler, `PLSIG_*` flags."
mutable struct pl_sigaction_t{T}
    sa_cfunction::Int
    sa_predicate::Union{Nothing, Procedure{T}}
    sa_flags::Int
end
pl_sigaction_t{T}() where {T} = pl_sigaction_t{T}(0, nothing, 0)

# PORT: pl-setup.c PL_sigaction
# DIVERGES: the callee table is the argument `handlers` (as `prepareSignal!`). Upstream's `sig == 0` search ends with `sh` set, so its `if (!sh)`
# (`EBUSY`) can never hold and a full table would index one past the table: here the search that finds no free slot returns -2,
# the answer upstream means. `act` and `old` are `nothing` for NULL; `act != old` is identity (`!==`).
"Query and set the action of signal `sig`; `sig == 0` takes the first free user signal (pl-setup.c); the signal, -1 or -2."
function PL_sigaction(
    handlers::Vector{sig_handler{T}}, sig::Int,
    act::Union{Nothing, pl_sigaction_t{T}}, old::Union{Nothing, pl_sigaction_t{T}}
)::Int where {T}
    if sig != 0 && !IS_VALID_SIGNAL(sig)
        Libc.errno(EINVAL)
        return -1
    end

    if sig == 0
        found = false
        sig = SIG_USER_OFFSET
        while sig <= MAXSIGNAL                          # for(sig=SIG_USER_OFFSET; sig<=MAXSIGNAL; sig++)
            if handlers[SIGNAL_INDEX(sig)].flags == 0
                found = true
                break
            end
            sig += 1
        end
        if !found
            Libc.errno(EBUSY)
            return -2
        end
    end
    sh = handlers[SIGNAL_INDEX(sig)]

    if old !== nothing
        old.sa_cfunction = sh.handler                   # memset(old, 0, ...); then the three fields
        old.sa_predicate = sh.predicate
        old.sa_flags = sh.flags
    end

    if act !== nothing && act !== old
        active = false

        if (act.sa_flags & PLSIG_THROW) != 0 || act.sa_predicate !== nothing
            if ((act.sa_flags & PLSIG_THROW) != 0 && act.sa_predicate !== nothing) ||
                act.sa_cfunction != 0
                Libc.errno(EINVAL)
                return -1
            end
            active = true
        elseif act.sa_cfunction != 0 &&
            ((sh.flags & PLSIG_PREPARED) == 0 || act.sa_cfunction != sh.saved_handler)
            active = true
        end

        if active
            sh.handler = act.sa_cfunction
            sh.predicate = act.sa_predicate
            sh.flags = (sh.flags & ~PLSIG_USERFLAGS) | act.sa_flags
            prepareSignal!(handlers, sig, act.sa_flags)
        else
            unprepareSignal!(handlers, sig)
            sh.handler = SIGH_NONE
            sh.predicate = nothing
            sh.flags = 0
        end
    end

    return sig
end

# PORT: pl-setup.c initSignals as initSignals!
# DIVERGES: builds the handler table of a new database (upstream fills `GD->signals.handlers`), for the default `signals` flag
# (true): `initTerminationSignals`, `initBackTrace` (os/pl-cstack.c), the signals with a flag in `signames`, `hupHandler`, the
# alert signal (`SIG_ALERT` is SIGUSR2, `sig_alert` upstream's default), and
# the Prolog signals. `initAltSignalStack` (an alternate signal stack installed through `sigaction`, outside the table) has no twin. The handlers
# are tokens (`sig_handler`); the OS handlers follow in `initOSSignals!`, when the options are read.
"The handler records of a new database: `GD->signals.handlers` after `initSignals` (pl-setup.c)."
function initSignals!(::Type{T})::Vector{sig_handler{T}} where {T}
    handlers = [sig_handler{T}() for _ in 1:NUM_SIGNALS]

    initTerminationSignals!(handlers)                       # SIGTERM, SIGABRT, SIGQUIT
    # initBackTrace on Windows is SetUnhandledExceptionFilter, which Julia's runtime has called for its own report (julia v1.13.5,
    # src/signals-win.c:652): left alone
    for sig in (Sys.iswindows() ? () : (4, SIGBUS, 8, SIGSYS))  # initBackTrace: SIGILL, SIGBUS, SIGFPE, SIGSYS (signal 11 is on the alternate stack)
        _signal_install!(handlers, sig, SIGH_CRASH, 0)
    end
    for (sig, flags) in SIGNAMES_FLAGS                      # for( ; sn->name; sn++) if ( sn->flags ) prepareSignal(sn->sig, sn->flags)
        prepareSignal!(handlers, sig, flags)
    end
    @static if !Sys.iswindows()                             # `#ifdef SIGHUP`, `#ifdef SIG_ALERT` (SIGUSR2, pl-thread.h:53-55)
        _signal_install!(handlers, 1, SIGH_HUP, PLSIG_SYNC) # PL_signal(SIGHUP|PL_SIGSYNC, hupHandler)
        # PL_signal(sig_alert|PL_SIGNOFRAME, alert_handler)
        _signal_install!(handlers, os_number_ex(:SIGUSR2), SIGH_ALERT, PLSIG_NOFRAME)
    end

    _signal_install!(handlers, SIG_GC, SIGH_GC, PLSIG_SYNC)
    _signal_install!(handlers, SIG_TUNE_GC, SIGH_TUNE_GC, PLSIG_SYNC)
    _signal_install!(handlers, SIG_TRACE_GC, SIGH_TRACE_GC, PLSIG_SYNC)
    _signal_install!(handlers, SIG_CLAUSE_GC, SIGH_CGC, PLSIG_SYNC)
    _signal_install!(handlers, SIG_PLABORT, SIGH_ABORT, PLSIG_SYNC)
    _signal_install!(handlers, SIG_PLHALT, SIGH_HALT, PLSIG_SYNC)
    _signal_install!(handlers, SIG_THREAD_SIGNAL, SIGH_THREAD_SIGNAL, PLSIG_SYNC)
    _signal_install!(handlers, SIG_ATOM_GC, SIGH_AGC, PLSIG_SYNC)

    return handlers
end

# ORIGINAL (S13DIVSRCF): upstream's `initSignals` runs after the command line is read and skips the OS signals when the flag `signals`
# is false (`--no-signals`); here the table is made with the database, before the options, so those records are given back.
# The alert signal (SIGUSR2) and the Prolog signals are installed in either case.
"Forget the records `initSignals!` made for the OS signals under the flag `signals` (pl-setup.c `initSignals`)."
function _forget_os_signal_records!(handlers::Vector{sig_handler{T}})::Nothing where {T}
    for sig in (15, Sys.iswindows() ? 22 : 6)               # initTerminationSignals: SIGTERM, SIGABRT
        unprepareSignal!(handlers, sig)
    end
    if !Sys.iswindows()
        for sig in (3, 4, SIGBUS, 8, SIGSYS, 1)             # SIGQUIT, initBackTrace's, SIGHUP
            unprepareSignal!(handlers, sig)
        end
    end
    for (sig, _) in SIGNAMES_FLAGS                          # for( ; sn->name; sn++) if ( sn->flags )
        unprepareSignal!(handlers, sig)
    end
    return nothing
end

# PORT: pl-setup.c setupProlog
# (swipl-devel cbf4e189, src/pl-setup.c:101-186; the steps it runs are cited at each line below)
# DIVERGES: upstream fills the process's one `GD`; this makes a NEW database state and returns it (one per
# `PL_global_data{T}`). It is the unbooted half of `PL_initialise` (pl-init.c:1603): `boot_global_data` (src/pl-qlf.jl)
# runs the boot over it, and src/pl-global.jl's `PL_global_data{T}()` is a copy of that booted database (R2 LB4 b2-1).
"The database state before the boot: modules, supervisors, atoms, functors, flags, built-ins, operators (pl-setup.c)."
function setupProlog(::Type{T}, traditional::Bool=false)::PL_global_data{T} where {T}
    cd = initSupervisors()
    modules = module_table{T}()                 # (GD->tables.modules = newHTableWP(MODULEHASHSIZE))
    system, user = initModules!(modules, cd)
    dc = mk_sym(T, Symbol("\$c_call_prolog"))
    dc_def = Definition{T}(
        sym_key(dc), 0, ClauseList{T}(), UInt64(0), dc, cd.virgin, ClauseRef{T}[], cd, 0,
        system.index, 1
    )
    dc_proc = Procedure{T}(dc_def, PROC_PINNED, UInt32(0))
    top_clause, top_cref = initVM(dc_proc)
    system.procedures[(sym_key(dc), 0)] = dc_proc
    @atomic system.definitions += 1                         # newDefinition: see module GC (SYNC: 11.1.0 77c3148da)
    @atomic modules.gc_sync.statistics_predicates += 1      # lookupProcedure: ATOMIC_INC(&GD->statistics.predicates)
    ATOMIC_ADD(system, Val(:code_size), SIZEOF_PROC)     # upstream makes it with lookupProcedure (pl-ext.c:375 LOOKUPPROC, pl-proc.c:152)
    atoms = atoms_t()                          # initAtoms (setup: before everything here)
    # MUTEX3: upstream's do_init_atoms (pl-atom.c:2070) calls initPrologThreads first, which runs initMutexes -> initMutexRef (pl-thread.c:1050,
    # pl-mutex.c:749): the mutex type is the FIRST non-text blob type, before initDBRef (setup:146). Here the database `gd` that
    # initPrologThreads! needs does not exist yet, so the registration is made on the atom table now, before the table is filled, as upstream:
    # `blob_type_property/2` enumerates mutex, message_queue, thread, text, reserved_symbol, ucs_text, record, ... (text and reserved_symbol take
    # no non-text rank: reserved_symbol puts `nontext_rank` back), and the ranks are stream < clause < record < mutex (swipl 10.1.20).
    initMutexRef(atoms)                        # initMutexRef (pl-mutex.c:134-138)
    # MUTEX4: initPrologThreads goes on to initMessageQueues (pl-thread.c:1058, :5543-5548): message_queue, then thread, right after mutex and
    # before record (pl-dbref.c:306), so the C ranks are mutex -1, message_queue -2, thread -3, record -4, clause -5, trie -6, zipper -7, undo -8,
    # closure -9, then the stream type at its first stream (initIO, pl-file.c:547); swipl 10.1.20 sorts stream < zipper < trie < clause < record
    # < thread < message_queue < mutex.
    initMessageQueues(atoms)                   # initMessageQueues (pl-thread.c:5543-5548)
    do_init_atoms!(atoms, traditional)         # initAtoms: the rest of do_init_atoms
    syms = atom_symbols{T}()                   # (the atoms' symbols: filled as words are made)
    registerBuiltinAtomSymbols!(atoms, syms)   # (the built-in atoms' symbols: upstream's a->name, pl-atom.c:1977)
    functors = initFunctors!(functors_t(atoms))    # initFunctors (after the atoms, as upstream's)
    # initForeign (setup:120): the blob type `ucs_text`, so a database that made no wide atom yet can read one from a .qlf file (pl-qlf.c
    # getBlobType). Upstream's initForeign reaches initAtoms through PL_new_atom, so the type comes after reserved_symbol and before record.
    initForeign(atoms)
    setAtomSymbol!(
        syms,
        indexAtom(_blob_registration(atoms, ucs_atom).atom_name),
        mk_sym(T, :ucs_text)
    )   # the symbol of the atom initForeign made (as the built-ins')
    initDBRef!(atoms)                          # initDBRef (setup:146): the clause blob type (D1)
    initTries!(atoms)                          # initTries (setup:149): the trie blob type (TAB1 TR1)
    initZip!(atoms)                            # initZip (setup:150): the zipper blob type (MUTEX4); makes the atom `zipper`, as PL_new_atom does
    setAtomSymbol!(
        syms,
        indexAtom(_blob_registration(atoms, zipper_blob).atom_name),
        mk_sym(T, :zipper)
    )   # the symbol of the atom initZip made (as the built-ins')
    initUndo!(atoms)                           # initUndo (setup:151): the undo blob type (TX1e)
    initWrap!(atoms)                           # initWrap (setup:152): the closure blob type (TAB1-min)
    dexpr = first(lookupBlob(atoms, Vector{UInt8}(codeunits("\$expr")), 5, reserved_symbol))
    # the two list constants of this database (`GD->options.traditional`): SWI-7's `'[|]'` and reserved `[]`, or the text atoms `'.'` and `'[]'`
    atom_dot = mk_sym(T, traditional ? Symbol(".") : LIST_CONS_NAME)
    atom_nil = traditional ? mk_sym(T, NIL_NAME) : mk_nil(T)
    dot2 = lookupFunctorDef(functors, _atom_word!(atoms, syms, atom_dot), 2)
    nilw = _atom_word!(atoms, syms, atom_nil)   # ATOM_nil's word, once (L1c-6)
    # (L1d step 4) the index's fixed keys ARE the database's words — built-ins registered in a fixed
    # order (`registerBuiltinAtoms`, `registerBuiltinFunctors`), as upstream's generated handles
    dot2 == FUNCTOR_dot2 ||
        error("FUNCTOR_dot2 is not this database's list constructor word")
    nilw == ATOM_nil || error("ATOM_nil is not this database's [] word")
    modules.gc_sync.functor_atoms = functor_atoms{T}(functors, atoms, syms)     # (from here on a new definition finds the functor table)
    dc_def.functor = _definition_functor(system, dc, 0, true)   # newDefinition: permanentFunctor(fd->functor)
    gd = PL_global_data{T}(
        gen_t(0),
        Dict{Definition{T}, dirty_def_info{T}}(),
        false,
        8,                                      # clauses_cgc_space_factor: pl-setup.c:180
        0.03,                                   # clauses_cgc_stack_factor: pl-setup.c:181
        1.0,                                    # clauses_cgc_clause_factor: pl-setup.c:182
        registerControlFunctors(T),
        modules,
        user,
        system,
        _subclause_names(T),
        cd,
        dc_proc,
        dc_proc,                                # procedures_equals2: set by initBuildIns!
        dc_proc,                                # procedures_dcall1: set by initBuildIns!
        dc_proc,                                # procedures_dgarbage_collect1: set by initBuildIns!
        dc_proc,                                # procedures_catch3: set by initBuildIns!
        dc_proc,                                # procedures_dwakeup1: set by initBuildIns!
        dc_proc,                                # procedures_arg3: set by initBuildIns!
        dc_proc,                                # procedures_is2: set by initBuildIns!
        dc_proc,                                # procedures_strict_equal2: set by initBuildIns!
        dc_proc,                                # procedures_not_strict_equal2: set by initBuildIns!
        top_clause,
        top_cref,
        atom_nil,
        atom_dot,
        T[],
        Dict{UInt64, SourceFile{T}}(),
        module_blocks{SourceFile{T}}(),
        1,                                      # files.no_hole_before = 1
        IdDict{IOSTREAM, T}(),
        Dict{UInt64, IOSTREAM}(),
        Dict{Int, Vector{T}}(),
        module_blocks{Union{Nothing, IOSTREAM}}(),
        Dict{Int, IOSTREAM}(),
        Dict{Int, Int}(),                       # stream_context_flags
        atoms,
        syms,
        functors,
        dexpr,
        dot2,
        nilw,
        prolog_flag_table{T}(),                 # prolog_flag: none yet (initPrologFlags! defines them)
        module_blocks{Union{Nothing, Clause{T}}}(),   # clause_refs: no clause has a reference yet
        IdDict{Clause{T}, Int}(),               # clause_serials
        false,                                  # bootsession: true while `-b` compiles the boot files
        Dict{word, RecordList{T}}(),            # record_lists: no key has a record yet
        module_blocks{RecordList{T}}(),         # record_lists_order
        newHTable(8),                           # record_names (pl-rec.c initRecords; S13ORDER2)
        module_blocks{Union{Nothing, RecordRef{T}}}(),   # record_refs: no record has a reference yet
        0,                                      # halt_status: no halt in progress
        0,                                      # halt_thread
        CLN_NORMAL,                             # halt_cleaning
        0,                                      # halt_cancelled
        true,                                   # halt_exit: the process exit
        Int[],                                  # halt_exited
        event_hooks{T}(),                       # event.hook: no listener yet (R2 EV1)
        module_blocks{Union{Nothing, closure{T}}}(),     # closure_refs: no closure has a reference yet (TAB1-min)
        trie_table{trie{T}}(),                  # tries: no trie has a handle yet (TAB1 TR1)
        "",                                     # paths.CWDdir: none until the first PL_cwd (R2 LB2b)
        dc_proc,                                # procedures_print_message2: set by initBuildIns!
        dc_proc,                                # procedures_reset3: set by initBuildIns!
        dc_proc,                                # procedures_dtbl_reset6: set by initBuildIns!
        dc_proc,                                # procedures_call_continuation1: set by initBuildIns!
        dc_proc,                                # procedures_dmeta_call1: set by initBuildIns!
        dc_proc,                                # procedures_findall_loop4: set by findReset
        dc_proc,                                # procedures_trie_gen_compiled2: set by initTries!(gd) (TR4)
        dc_proc,                                # procedures_trie_gen_compiled3: set by initTries!(gd) (TR4)
        initDefaultOptions!(pl_options_t()),    # options: pl-init.c initDefaultOptions, before the command line is read (R2 LB7)
        pl_cmdline_t(),                         # cmdline: no arguments, packs on, no -O (R2 LB7)
        nothing,                                # defaults_home: set with the `home` flag by initPrologFlags!
        LDTable(),                              # ld_table: no wrapped stream yet (R2 TOP1b E)
        name_table{Int, delay_info}(),          # tabling_answer_delay_infos: initTabling's newHTablePP(64) (pl-tabling.c:12696; TAB1 TB0)
        0,                                      # tabling_start_node_ids: no start node id handed out (pl-tabling.c:12348; TAB1 TB1)
        module_blocks{Union{Nothing, record{T}}}(),            # undo_refs: no undo goal has a blob yet (TX1e)
        Dict{Int, record{T}}(),                 # janus_records: Python holds no term
        dc_proc,                                # procedures_drun_undo1: set by run_undo_hooks at its first call (TX1e)
        module_blocks{Tuple{Int, Procedure{T}}}(),  # format_predicates: no user directive (pl-fmt.c: format_predicates is NULL until format_predicate/2)
        initSignals!(T),                        # signals_handlers: setup:122 initSignals (Q10)
        locale_state{T}(),                      # locale: empty until initLocale! (below)
        dc_proc,                                # procedures_exception_hook5: set by initBuildIns! (pl-ext.c:383-384)
        dc_proc,                                # procedures_tune_gc3: set by initBuildIns! (pl-ext.c:385-386)
        0,                                      # statistics_errors: no message printed yet
        0,                                      # statistics_warnings
        0,                                      # clauses_cgc_count: no clause GC run yet (MISC3)
        0,                                      # clauses_cgc_reclaimed
        0.0,                                    # clauses_cgc_time
        Dict{String, Int}(),                    # os_tmp_files: no temporary file yet (pl-os.c temporary_entry; W12-TMPFILES)
        0,                                      # os_temp_counter: no temporary name made (pl-os.c `temp_counter`; W12-TMPFILES)
        Vector{canonical_dir}[],                # os_dir_table: size 0 until the first createCanonicalDir (pl-os.c; LEFTROWS7)
        module_blocks{fastheap_term{T}}(),                     # fastheap_refs: no `$fast_record/2` yet (FAST-RECORD)
        Dict{word, flag{T}}(),                  # flags_table: initFlags's newHTableWP, empty (pl-flag.c; FL1)
        module_blocks{word}(),                  # flags_order: no flag made yet (S13AZ)
        newHTable(FLAGHASHSIZE),                # flags_names: the same (pl-flag.c initFlags; S13ORDER2)
        true,                                   # thread_enabled: enableThreads(!GD->options.nothreads), pl-init.c:1609 (TH1-B)
        1,                                      # statistics_threads_created: the main thread, pl-thread.c:952 (TH1-B)
        0,                                      # statistics_threads_finished: pl-thread.c:953 (TH1-B)
        0.0,                                    # statistics_thread_cputime: pl-thread.c:1045 (S13THRC)
        0.0,                                    # statistics_user_cputime: not read yet
        0,                                      # statistics_indexes_created
        0,                                      # statistics_indexes_destroyed
        [procps_entry() for _ in 1:CACHED_PROCPS_ENTRIES],   # procps_entries: all free (pl-thread.c)
        0,                                      # sem_synctime: no post
        false,                                  # will_exec
        new_PL_mutexes(atoms),                  # mutexes: the L_* table, unlocked (TH1-B); L_REHASH_ATOMS is the atom table's
        thread_state{T}(),                      # thread: the thread table, the main thread made by `initPrologThreads!` below (THR-T2)
        break_point{T}[],                       # comp_breakpoints: no break-point set (COMP4)
        0,                                      # zip_serial: no zipper has a blob yet (src/pl-zip.jl)
        module_blocks{Union{Nothing, AbstractZipper}}(),       # zippers: none yet (src/pl-zip.jl)
        module_blocks{Union{Nothing, AbstractSfilter}}(),      # memory_files: none yet (packages/clib/memfile.jl)
        module_blocks{Union{Nothing, AbstractSfilter}}(),      # archives: none yet (packages/archive/archive4pl.jl)
        IdDict{Vector{UInt8}, emitter_ref}(),  # yaml_emitters: none yet (packages/yaml/yaml4pl.jl)
        ReentrantLock(),                        # yaml_emitters_lock
        module_blocks{Union{Nothing, re_data}}(),              # pcre_regexes: none yet (packages/pcre/pcre4pl.jl)
        Union{Nothing, AbstractSfilter}[],     # crypto_hash_contexts: none yet (packages/ssl/crypto4pl.jl)
        Union{Nothing, AbstractSfilter}[],     # atom_maps: none yet (packages/semweb/atom_map.jl)
        Union{Nothing, AbstractSfilter}[],     # crypto_curves: none yet (packages/ssl/crypto4pl.jl)
        AbstractSfilter[],                     # ssl_contexts: no SSL configuration (packages/ssl/ssl4pl.jl)
        Cint(-1),                               # ssl_ctx_idx: no ex-data index yet (S13SSL6)
        Cint(-1),                               # ssl_orig_idx: the same
        C_NULL,                                 # ssl_system_root_store: not fetched (packages/ssl/ssl4pl.jl)
        ReentrantLock(),                        # ssl_root_store_lock
        AbstractSfilter[],                     # rdf_dbs: no RDF database yet (packages/semweb/rdf_db_gc.jl)
        module_blocks{Union{Nothing, AbstractSfilter}}(),  # turtle_parsers: none yet (packages/semweb/turtle.jl)
        bdb_state(),                            # bdb: no database or environment (packages/bdb/bdb4pl.jl)
        jpl_statics(),                          # jpl: no JVM, neither JPL nor the PVM initialised (S13JPL1)
        tex_statics(),                          # tex: empty command and environment tables (S13TEX1)
        shared_list(),                          # el_clist: nothing wrapped (packages/libedit/libedit4pl.jl)
        shared_list(),                          # pdt_consoles: none (packages/PDT/pdt_console.jl)
        AbstractSfilter[],                      # odbc_states: none until install_odbc4pl (packages/odbc/odbc_install.jl)
        AbstractSfilter[],                      # cpp_states: none until a C++ plugin is installed (packages/cpp/SWI-cpp2.jl)
        nothing,                                # resources_DB: no resource database (pl-global.h resources.DB = NULL; S13AS)
        nothing,                                # resources_handle: no symbol for it yet (S13AS)
        Union{Nothing, trie{T}}[],              # tabling_waiting (TABWAIT1)
        Threads.Condition(),                    # tabling_cvar (TABWAIT1)
        counting_mutex("L_SHARED_TABLING"),     # tabling_mutex: the counters of the lock in tabling_cvar
        0,                                      # tabling_variant_table: no shared table yet (S13EH)
        nothing,                                # tabling_node_pool: made by `variant_table(ld, true)` (S13EH)
        nothing,                                # tabling_start_nodes (S13EH)
        idg_registry_new(idg_node{T}),          # tabling_idg_registry: pl-tabling.c:12685 initTabling (S13EP)
        initCharConversion(Vector{Int}(undef, 257)), # char_conversion_table: the identity, pl-read.c initCharConversion (READ2)
        false,                                  # initialised: pl-init.c:989 `GD->initialised = false` (INIT2)
        false,                                  # gmp_initialised: `initGMP!` has not run (GMPLIC1)
        dl_state{T}(),                          # dl: no shared object open (pl-load.c `dl_plid` 0, `dl_head` NULL; LOADGAP1)
        Function[],                             # foreign_initialise_hooks: none (`GD->foreign.initialise_head` NULL; FLIGAP1)
        Ptr{Cvoid}(C_NULL),                     # foreign_dispatch_events: none (`GD->foreign.dispatch_events` NULL; FLIGAP2)
        0,                                      # clauses.erased_size_last: no CGC has run (S99-CGC)
        0,                                      # clauses.erased_size: no clause was erased (S13GCT8)
        0,                                      # clauses.erased: no clause was erased
        ClauseRef{T}[],                         # clauses.lingering: no reference was unlinked (S13HOLD)
        ReentrantLock(),                        # clauses_lingering_lock (S13HOLD4)
        0,                                      # clauses.dirty: no predicate is dirty (S13GCT8)
        0,                                      # statistics.codes: no clause yet (S13GCT8)
        0,                                      # statistics.clauses
        0,                                      # vsysError_active: pl-init.c's `static int active = 0` (INIT2)
        0,                                      # vfatalError_active: likewise (INIT2)
        false,                                  # printCrashContext_running: `static bool running = false` (INIT2)
        OnHalt[],                               # os_on_halt_list: no PL_on_halt yet (INIT3)
        OnHalt[],                               # os_exit_hooks: no PL_exit_hook yet (INIT3)
        ForeignLicense[],                       # foreign_pre_registered_licenses: `pre_registered` = NULL (pl-fli.c; INIT7)
        nothing,                                # os_myhome: NULL, set by the first `~` (pl-os.c expandVars)
        nothing,                                # os_fred: NULL, set by the first `~user`
        0,                                      # debug_level: GD is static storage (S13DL)
        BitSet(),                               # debug_topics: NULL (S13DL)
        typemax(UInt32),                        # debug_last_code: `static unsigned last_code = -1` (pl-debug.c)
        nothing,                                # debug_last_name: `static const char *last_name = NULL`
        0,                                      # http_debuglevel: `static int debuglevel = 0` (http_stream.c; S13H1)
        0,                                      # http_cgi_current_id (cgi_stream.c; S13H3)
        0,                                      # http_cgi_bytes_sent (cgi_stream.c; S13H3)
        ReentrantLock(),                        # http_cgi_mutex (cgi_stream.c; S13H3)
        terminal_state{T}(),                    # terminal: not initialised (pl-term.c)
        trie_stripes(),                         # tries.stripes: 256 unlocked mutexes, as initTries (pl-trie.c:5228-5229; IDG1)
        clause_index_conf(),                    # clause_index: initPrologFlags! -> initClauseIndexing! (pl-setup.c:123)
        TtyGlobals(),                           # os_tty: nothing saved, not modified, no descriptor (S13EI)
        0,                                      # os_gui_app
        dc_proc,                                # procedures_heartbeat0: set by initBuildIns!
        gd_profile(),                           # profile: no thread is profiled (S13PROF1)
        clib_schedule{T}(),                     # time.c: no alarm, no scheduler (S13CTIME)
        Union{Nothing, ordtable{T}}[nothing for _ in 1:MAXTABLES],  # order.c: no order table (S13TAB)
        table_statics{T}(),                     # table.c: no table, no query (S13TAB2)
        trie_chunk_list(),                      # trie_chunks: no trie has a chunk (S13AGM2)
        nothing,                                # paths_executable: no command line read yet (S13RULE1I)
        op_name_set(),                          # op_names: no operator yet; initOperators! (below) enters the first (S13OPCHK)
        gd_date()                               # date: tzset not yet run, no zone name asked
    )
    initPrologThreads!(gd)                      # pl-thread.c initPrologThreads: thread 1 (before any engine is made for `gd`)
    initPrologFlags!(gd)                        # setup:136 (src/os/pl-prologflag.jl): before the built-ins (:158), whose boot clauses read the mask
    initExpand!(gd)                             # initOs -> initExpand (pl-os.c): the canonical directory cache of CANONICAL_PATHS, HOME, PWD, CWD (LEFTROWS7)
    initTries!(gd)                              # initTries (setup:149), its tail: trie_gen_compiled/2,3 (TR4, src/pl-trie.jl)
    initBuildIns!(gd)                           # setup:158 (src/pl-ext.jl)
    initOperators!(gd)                          # setup:164 (src/pl-op.jl)
    # initIO's `PL_register_blob_type(&stream_blob)` (pl-file.c:547), before initLocale as upstream: a saved state can name the type
    # `stream` in a database that made no stream yet (pl-qlf.c getBlobType). The streams themselves stay per engine (`initIO`).
    PL_register_blob_type(gd.atoms, stream_blob, builtin_atom("stream"))
    initMalloc(gd)                              # setup:162 (src/pl-alloc.jl): the flag `malloc`
    initLocale!(gd)                             # setup:176 (src/os/pl-locale.jl): after initIO, the locale blob type and the default locale
    setABIVersionPrologFlag(gd, _bare_local_data(gd))   # setup:178 (src/os/pl-prologflag.jl)
    aliasThread!(_bare_local_data(gd), 1, mk_sym(T, :thread), mk_sym(T, :main))     # PL_initialise, after setupProlog (pl-init.c:1607)
    return gd
end

# PORT: pl-setup.c get_meta_arg
# DIVERGES: the call `get_meta_arg(arg, m, t)` the predicate makes with `t` the same reference as `arg` reads the argument first,
# then overwrites `t`, as `_PL_get_arg` does here (`valPtr(w)` is taken before the slot is written).
"Split the `Module:Term` term reference `arg` into `m` and `t`, or raise `type_error(meta_argument, Arg)` (pl-setup.c)."
function get_meta_arg(
    ld::PL_local_data{T}, arg::term_t, m::term_t, t::term_t
)::Bool where {T}
    if PL_is_functor(ld, arg, mk_sym(T, :(:)), 2)
        _PL_get_arg(ld, 1, arg, m)
        _PL_get_arg(ld, 2, arg, t)
        return true
    end

    return PL_error(ld, ERR_TYPE, mk_sym(T, :meta_argument), arg)
end

# PORT: pl-setup.c $on_signal as pl_on_signal4_va
# (PRED_IMPL("$on_signal", 4, on_signal, 0), pl-setup.c:1366-1477 at the pin)
# DIVERGES (TH1): an OS handler is installed only by `main` (`initOSSignals!`, S13SIGOS; the handler table records the Prolog-visible
# state). A handler FUNCTION is an integer: `'$foreign_function'(F)` with `F` in `0:SIGH_MAX` is one of the kernel's handler tokens (`SIGH_*`,
# src/pl-setup.jl), a larger one the address of a C function, stored as upstream stores the pointer.
"`'\$on_signal'(?SigNum, ?SigName, :Old, :New)`: report and set how a signal is handled (pl-setup.c)."
function pl_on_signal4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    gd = _query_gd(ld)
    handlers = gd.signals_handlers
    mold = PL_new_term_ref(ld)
    mnew = PL_new_term_ref(ld)

    sig = A1
    name = A2
    old = A3
    new = A4

    if !get_meta_arg(ld, old, mold, old) || !get_meta_arg(ld, new, mnew, new)
        return FFALSE
    end

    sign = PL_get_integer(ld, sig)
    if sign !== nothing && IS_VALID_SIGNAL(sign)
        PL_unify_atom(ld, name, mk_sym(T, Symbol(signal_name(sign)))) || return FFALSE
    else
        sn = _atom_cstring(ld, name)
        if sn !== nothing                               # PL_get_atom_chars(name, &sn)
            sign = signal_index(sn)
            if sign != -1
                PL_unify_integer(ld, sig, sign) || return FFALSE
            else
                return PL_error(ld, ERR_DOMAIN, mk_sym(T, :signal), name) ? FTRUE : FFALSE
            end
        else
            return PL_error(ld, ERR_TYPE, mk_sym(T, :signal), sig) ? FTRUE : FFALSE
        end
    end

    sh = handlers[SIGNAL_INDEX(sign)]

    if (sh.flags & PLSIG_STATEFLAGS) == 0               # not handled
        PL_unify_atom(ld, old, mk_sym(T, :default)) || return FFALSE
    elseif (sh.flags & PLSIG_IGNORED) != 0              # signal ignored
        PL_unify_atom(ld, old, mk_sym(T, :ignore)) || return FFALSE
    elseif (sh.flags & PLSIG_THROW) != 0                # throw exception
        PL_unify_atom(ld, old, mk_sym(T, :throw)) || return FFALSE
    elseif sh.predicate !== nothing                     # call predicate
        def = sh.predicate.definition
        modname = gd.modules[def.module_].atom

        if PL_unify_atom(ld, mold, modname)
            PL_unify_atom(ld, old, def.name) || return FFALSE
        else
            PL_unify(
                ld,
                old,
                _message_term(ld, :(:), _err_atom(ld, modname), _err_atom(ld, def.name))
            ) ||
                return FFALSE
        end
    elseif sh.handler != SIGH_NONE
        if sh.handler == SIGH_INTERRUPT                 # PL_interrupt
            PL_unify_atom(ld, old, mk_sym(T, :debug)) || return FFALSE
        else
            h = PL_new_term_ref(ld)                     # PL_FUNCTOR, FUNCTOR_foreign_function1, PL_POINTER, sh->handler
            PL_put_pointer(ld, h, Int(sh.handler)) &&
            PL_unify(ld, old, _message_term(ld, Symbol("\$foreign_function"), h)) ||
                return FFALSE
        end
    end

    rc = PL_compare(ld, old, new)
    rc == CMP_EQUAL && (rc = PL_compare(ld, mold, mnew))
    rc == CMP_ERROR && return FFALSE
    rc == CMP_EQUAL && return FTRUE                             # no change

    a = PL_get_atom(ld, new)
    if a !== nothing
        key = sym_key(a)
        if key == sym_key(mk_sym(T, :default))
            unprepareSignal!(handlers, sign)
        elseif key == sym_key(mk_sym(T, :ignore))
            prepareSignal!(handlers, sign, PLSIG_IGNORE)        # request to ignore this signal
        elseif key == sym_key(mk_sym(T, :throw))
            sh = prepareSignal!(handlers, sign, PLSIG_THROW | PLSIG_SYNC)
            sh.handler = SIGH_NONE
            sh.predicate = nothing
            _os_signal_sync!(sh, sign)                          # SIGINT is Julia's until here
        elseif key == sym_key(mk_sym(T, :debug))
            sh = prepareSignal!(handlers, sign, 0)
            sh.handler = SIGH_INTERRUPT
            sh.predicate = nothing
            _os_signal_sync!(sh, sign)                          # SIGINT goes back to Julia
        else
            m = get_module_setup(gd, ld, mnew)                      # if ( !get_module(mnew, &m) ) return false;
            m === nothing && return FFALSE
            pred = lookupProcedure(a, 1, m)

            sh = prepareSignal!(handlers, sign, PLSIG_SYNC)
            sh.handler = SIGH_NONE
            sh.predicate = pred
            _os_signal_sync!(sh, sign)                          # SIGINT is Julia's until here
        end
    elseif PL_is_functor(ld, new, mk_sym(T, Symbol("\$foreign_function")), 1)
        p = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, new, p)

        f = PL_get_pointer(ld, p)                              # PL_get_pointer(a, &f)
        if f !== nothing
            sh = prepareSignal!(handlers, sign, 0)
            sh.handler = f
            sh.predicate = nothing
            _os_signal_sync!(sh, sign)                          # SIGINT is Julia's until here
            return FTRUE
        end

        return PL_error(ld, ERR_DOMAIN, mk_sym(T, :signal_handler), new) ? FTRUE : FFALSE
    else
        return PL_error(ld, ERR_TYPE, mk_sym(T, :signal_handler), new) ? FTRUE : FFALSE
    end

    return FTRUE
end

# PORT: pl-setup.c trim_stacks as pl_trim_stacks0_va
# (PRED_IMPL("trim_stacks", 0, trim_stacks, 0), pl-setup.c:1751-1757 at the pin)
"`trim_stacks`: release the free parts of the stacks (pl-setup.c)."
function pl_trim_stacks0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    trimStacks!(ld, true)                               # trimStacks(true)
    return FTRUE
end

# ORIGINAL (G1-E): set_stack_limit's `sizeStack(local) + sizeStack(global) + sizeStack(trail)` (pl-setup.c:1865-1873 at 18168e62),
# in bytes.
"The bytes the three stacks are sized to (pl-setup.c `sizeStack(local) + sizeStack(global) + sizeStack(trail)`)."
function _stacks_size(ld::PL_local_data{T})::Int where {T}
    return _size_stack(ld, :local) + _size_stack(ld, :global) + _size_stack(ld, :trail)
end

# PORT: pl-setup.c set_stack_limit as set_stack_limit!
# DIVERGES: the limit is `ld.stacks_limit`, in positions (words); `limit` is in bytes, as the `stack_limit` flag and
# `'$set_prolog_stack'/4` give it: the stacks take its whole words, every report its exact bytes (`_stack_limit_bytes`).
# `sizeStack(local) + sizeStack(global) + sizeStack(trail)` is `_stacks_size(ld)`, in bytes: the
# local stack's `lMax`, the global stack's and the trail's modelled sizes (`_size_stack`, src/pl-prims.jl; G1-E, upstream's
# `max - base`, where it was the one-limit sum `_stacks_in_use` before). `garbageCollect(GC_USER)` is
# the collector's with the VM-state callback `get_vmi_state` (src/pl-gcdriver.jl), as `pl_garbage_collect` passes it (G1-6; the collection declines
# while the collector is blocked or off, and `trimStacks(true)` follows either way).
"Set the combined limit of the stacks to `limit` bytes; a limit below what the stacks hold after trimming them is `permission_error(limit, stacks, Limit)` (pl-setup.c)."
function set_stack_limit!(ld::PL_local_data{T}, limit::Int)::Bool where {T}
    if limit < _stack_limit_bytes(ld) && limit < _stacks_size(ld)
        garbageCollect(ld, Int(GC_USER); vmi_state_of=get_vmi_state)   # garbageCollect(GC_USER)
        trimStacks!(ld, true)                           # trimStacks(true)

        if limit < _stacks_size(ld)
            ex = PL_new_term_ref(ld)
            return PL_put_int64(ld, ex, limit) &&
                   PL_error(
                ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :limit), mk_sym(T, :stacks), ex
            )
        end
    end

    _set_stack_limit_bytes!(ld, limit)                  # LD->stacks.limit = limit
    return true
end

# ORIGINAL (S13THIN17): the `spare` and `min_free` of `$set_prolog_stack/4`. Upstream keeps `n*sizeof(word)` bytes in a `size_t` and answers
# them divided by `sizeof(word)`: the number loses its three highest bits.
"The number of words term reference `t` holds, modulo 2^61, or `nothing` after the error of `PL_get_size_ex`."
function _get_stack_words(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    v = PL_get_size_ex(ld, t, UInt64)
    return v === nothing ? nothing : Int((v << 3) >> 3)
end

# PORT: pl-setup.c $set_prolog_stack as pl_set_prolog_stack4_va
# (PRED_IMPL("$set_prolog_stack", 4, set_prolog_stack, 0), pl-setup.c:1892-1960 at the pin)
# DIVERGES: the stack is its parameter record in `ld.gc`, whose `min_free` is in words as the predicate reports it; `def_spare` is the local data's
# (`*_def_spare`). The argument stack doubles (src/pl-alloc.jl), so there is nothing of it to trim: setting its `spare` or `min_free` only records.
# `limit` (deprecated) reports and sets the one limit of the three stacks, in bytes (`set_stack_limit!`), at most `typemax(Int)`: a larger
# one is no limit either, and is answered as 2^63-8 (forced: the limit is kept in words and its bytes are an `Int`).
"`'\$set_prolog_stack'(+Stack, +Property, -Old, +New)`: read and set a stack parameter (pl-setup.c)."
function pl_set_prolog_stack4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3

    name = A1
    prop = A2
    old = A3
    value = A4

    which = 0                                           # 1 local, 2 global, 3 trail, 4 argument
    a = PL_get_atom(ld, name)
    if a !== nothing
        key = sym_key(a)
        if key == sym_key(mk_sym(T, :local))
            which = 1
        elseif key == sym_key(mk_sym(T, :global))
            which = 2
        elseif key == sym_key(mk_sym(T, :trail))
            which = 3
        elseif key == sym_key(mk_sym(T, :argument))
            which = 4
        end
    end
    if which == 0
        return PL_error(ld, ERR_EXISTENCE, mk_sym(T, :stack), name) ? FTRUE : FFALSE
    end
    stack = if which == 1
        ld.gc.local_policy
    elseif which == 2
        ld.gc.global_policy
    elseif which == 3
        ld.gc.trail_policy
    else
        ld.gc.argument_policy
    end

    k = PL_get_atom_ex(ld, prop)
    k === nothing && return FFALSE
    key = sym_key(k)

    if key == sym_key(mk_sym(T, :low))
        PL_unify_int64(ld, old, stack.small) || return FFALSE
        v = _get_size_bits(ld, value)
        v === nothing && return FFALSE
        stack.small = v
        return FTRUE
    end
    if key == sym_key(mk_sym(T, :factor))
        PL_unify_integer(ld, old, stack.factor) || return FFALSE
        v = PL_get_integer_ex(ld, value)
        v === nothing && return FFALSE
        stack.factor = v
        return FTRUE
    end
    if key == sym_key(mk_sym(T, :limit))
        printMessage(
            ld, :warning,
            _message_term(
                ld, :deprecated,
                _message_term(ld, :set_prolog_stack, A1, _err_atom(ld, mk_sym(T, :limit)))
            )
        ) || return FFALSE

        limit = _stack_limit_bytes(ld)                  # in bytes, as the stack_limit flag reports it
        PL_unify_int64(ld, old, limit) || return FFALSE
        newlimit = PL_get_size_ex(ld, value)
        newlimit === nothing && return FFALSE
        return set_stack_limit!(ld, newlimit) ? FTRUE : FFALSE
    end
    if key == sym_key(mk_sym(T, :spare))
        spare = if which == 1
            ld.local_def_spare
        elseif which == 2
            ld.global_def_spare
        elseif which == 3
            ld.trail_def_spare
        else
            ld.gc.argument_def_spare
        end
        PL_unify_int64(ld, old, spare) || return FFALSE
        v = _get_stack_words(ld, value)
        v === nothing && return FFALSE
        if which == 1
            ld.local_def_spare = v
            trim_stack!(ld)
        elseif which == 2
            ld.global_def_spare = v
            trim_stack_global!(ld)
        elseif which == 3
            ld.trail_def_spare = v
            trim_stack_trail!(ld)
        else
            ld.gc.argument_def_spare = v
        end
        return FTRUE
    end
    if key == sym_key(mk_sym(T, :min_free))
        PL_unify_int64(ld, old, stack.min_free) || return FFALSE
        v = _get_stack_words(ld, value)
        v === nothing && return FFALSE
        stack.min_free = v
        which == 1 && trim_stack!(ld)
        which == 2 && trim_stack_global!(ld)
        which == 3 && trim_stack_trail!(ld)
        return FTRUE
    end

    return PL_error(ld, ERR_DOMAIN, mk_sym(T, :stack_parameter), prop) ? FTRUE : FFALSE
end

# ORIGINAL: pl-setup.c `GD->signals.sig_alert`, as _sig_alert
# DIVERGES: the database has no field for it: the alert signal is the one whose handler record holds `SIGH_ALERT` (what
# `initSignals!` and `prolog_alert_signal/2` install), 0 when none does (`unprepareSignal!` clears the record). A signal given
# `'$foreign_function'(Token)` with the alert handler's token by `$on_signal/4` would be read as the alert signal too.
"The alert signal of the database: the signal whose record carries `SIGH_ALERT`, or 0 (pl-setup.c `GD->signals.sig_alert`)."
function _sig_alert(handlers::Vector{sig_handler{T}})::Int where {T}
    for sig in MINSIGNAL:MAXSIGNAL
        sh = handlers[SIGNAL_INDEX(sig)]
        if (sh.flags & PLSIG_PREPARED) != 0 && sh.handler == SIGH_ALERT
            return sig
        end
    end

    return 0
end

# ORIGINAL (S13RULE1Q): the assignments of pl-setup.c:1382-1389 (af9e2e7e) in a function: `prolog_alert_signal/2` and `--sigalert=N` make them.
"Make `new` the alert signal of the handler table, 0 for none; the old one returns to its default state."
function _set_sig_alert!(handlers::Vector{sig_handler{T}}, new::Int)::Nothing where {T}
    old = _sig_alert(handlers)
    if old != 0
        unprepareSignal!(handlers, old)                 # GD->signals.sig_alert = 0
    end
    if new != 0
        _signal_install!(handlers, new, SIGH_ALERT, PLSIG_NOFRAME)
    end
    return nothing
end

# PORT: pl-setup.c prolog_alert_signal as pl_prolog_alert_signal2_va
# (PRED_IMPL("prolog_alert_signal", 2, prolog_alert_signal, 0), pl-setup.c:1274-1310 at the pin, under `SIG_ALERT`)
# DIVERGES: the old signal is read with `_sig_alert` (above); `PL_signal(sig|PL_SIGNOFRAME, alert_handler)` is `_signal_install!`
# on the alert token (no OS handler: `prepareSignal!`). The arm for a build without `SIG_ALERT` (the predicate is then undefined) is left out.
"`prolog_alert_signal(-Old, +New)`: unify `Old` with the signal that wakes a thread (name, or number when unnamed) and set it to `New` (pl-setup.c)."
function pl_prolog_alert_signal2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    handlers = _query_gd(ld).signals_handlers
    sig_alert = _sig_alert(handlers)
    sname = signal_name(sig_alert)

    if sname == "unknown"
        PL_unify_integer(ld, A1, sig_alert) || return FFALSE
    else
        PL_unify_atom(ld, A1, mk_sym(T, Symbol(sname))) || return FFALSE
    end

    rc = PL_compare(ld, A1, A2)
    rc == CMP_EQUAL && return FTRUE
    rc == CMP_ERROR && return FFALSE

    new = PL_get_integer(ld, A2)
    if !(new !== nothing && new == 0)                   # PL_get_integer(A2, &new) && new == 0
        new = PL_get_signum_ex(ld, A2)                  # || PL_get_signum_ex(A2, &new)
        new === nothing && return FFALSE
    end

    _set_sig_alert!(handlers, new)

    return FTRUE
end

# PORT: pl-setup.c BeginPredDefs as PL_predicates_from_setup
# DIVERGES: none: upstream's four entries, `prolog_alert_signal/2` last (under `SIG_ALERT`, as the table's tail).
"pl-setup.c's registration table (`BeginPredDefs(setup)`): `\$set_prolog_stack/4`, `trim_stacks/0`, `\$on_signal/4`, `prolog_alert_signal/2`."
const PL_predicates_from_setup = (
    PL_extension("\$set_prolog_stack", 4, pl_set_prolog_stack4_va, PL_FA_VARARGS),
    PL_extension("trim_stacks", 0, pl_trim_stacks0_va, PL_FA_VARARGS),
    PL_extension("\$on_signal", 4, pl_on_signal4_va, PL_FA_VARARGS),
    PL_extension("prolog_alert_signal", 2, pl_prolog_alert_signal2_va, PL_FA_VARARGS)
)

# ----- INIT18: the OS signal mask and `set_sighandler` (pl-setup.c:642-670, 973-1084) -----
# The C functions, each making the libc call upstream makes, on records of the glibc layout (Linux, x86_64 and aarch64). Callers, as in the C: the stack
# collector and the stack shift, `PL_next_solution`, `PL_cleanup_fork`. DIVERGES: the thread start does not call `blockSignal(SIGINT)`: a mask belongs
# to an OS thread, which runs other tasks too, thread 1 among them, where `initOSSignals!` has unblocked that signal; every other thread has it blocked by Julia's
# runtime (S13SIGOS). test/core_lang/test_s13rule1i_wb.jl has the row. Linux numbers, as `SIGNAMES`.
"`SIG_BLOCK` (Linux)."
const SIG_BLOCK = Cint(os_number_ex(:SIG_BLOCK))
"`SIG_UNBLOCK` (Linux)."
const SIG_UNBLOCK = Cint(os_number_ex(:SIG_UNBLOCK))
"`SIG_SETMASK` (Linux)."
const SIG_SETMASK = Cint(os_number_ex(:SIG_SETMASK))
"`SIGQUIT` (Linux)."
const SIGQUIT = 3
"`SIGBUS` (Linux)."
const SIGBUS = os_number_ex(:SIGBUS)
"`SIGSYS`."
const SIGSYS = os_number_ex(:SIGSYS)
"The memory-fault signal, number 11 (Linux)."
const SIG_MEMFAULT = 11
"`SIGCONT` (Linux)."
const SIGCONT = os_number_ex(:SIGCONT)
"`SIGSTOP` (Linux)."
const SIGSTOP = os_number_ex(:SIGSTOP)
"`SIGCHLD`."
const SIGCHLD = os_number_ex(:SIGCHLD)
"`SIGPROF` (Linux; `O_PROFILE` is on in the pin's build)."
const SIGPROF = 27
"`SIG_DFL`: the default action (a NULL `handler_t`)."
const SIG_DFL = Ptr{Cvoid}(0)
"`SIG_IGN`: ignore the signal (`(handler_t)1`)."
const SIG_IGN = Ptr{Cvoid}(1)

# ORIGINAL (INIT18): glibc's `struct sigaction` (handler, mask, flags, restorer: 152 bytes on Linux x86_64 and aarch64); `sigset_t` is `SigSet`,
# src/pl-global.jl (the collector's record holds sets).
# Plain records: Julia lays them out as C does (the layout testset asserts the sizes).
"The action of a signal (`struct sigaction`, glibc Linux)."
struct SigAction
    handler::Ptr{Cvoid}
    mask::SigSet
    flags::Cint
    restorer::Ptr{Cvoid}
end
"The all-zero action (`memset(&new, 0, sizeof(new))`)."
SigAction() = SigAction(SIG_DFL, SigSet(), Cint(0), SIG_DFL)

# ORIGINAL (INIT18): one `ccall` for each libc function of the group, each answering what the C answers. `sigprocmask(how, new, old)` is
# `pthread_sigmask` here (upstream: `#define sigprocmask(how, new, old) pthread_sigmask(how, new, old)` under `O_PLMT`); a NULL set is `nothing`.
"`sigfillset(set)`: 0 on success."
function _c_sigfillset(set::Base.RefValue{SigSet})::Int
    return Int(ccall((:sigfillset, LIBC), Cint, (Ref{SigSet},), set))
end
"`sigemptyset(set)`: 0 on success."
function _c_sigemptyset(set::Base.RefValue{SigSet})::Int
    return Int(ccall((:sigemptyset, LIBC), Cint, (Ref{SigSet},), set))
end
"`sigaddset(set, sig)`: 0 on success."
function _c_sigaddset(set::Base.RefValue{SigSet}, sig::Integer)::Int
    return Int(ccall((:sigaddset, LIBC), Cint, (Ref{SigSet}, Cint), set, sig))
end
"`sigdelset(set, sig)`: 0 on success."
function _c_sigdelset(set::Base.RefValue{SigSet}, sig::Integer)::Int
    return Int(ccall((:sigdelset, LIBC), Cint, (Ref{SigSet}, Cint), set, sig))
end
"`sigismember(set, sig)`: 1 when `sig` is in the set."
function _c_sigismember(set::Base.RefValue{SigSet}, sig::Integer)::Int
    return Int(ccall((:sigismember, LIBC), Cint, (Ref{SigSet}, Cint), set, sig))
end
"`pthread_sigmask(how, set, old)` of the calling thread (a NULL `set` or `old` is `nothing`): 0 on success."
function _c_sigprocmask(
    how::Cint,
    set::Union{Nothing, Base.RefValue{SigSet}},
    old::Union{Nothing, Base.RefValue{SigSet}}
)::Int
    if set !== nothing && old !== nothing
        return Int(
            ccall(
                (:pthread_sigmask, LIBC),
                Cint,
                (Cint, Ref{SigSet}, Ref{SigSet}),
                how,
                set,
                old
            )
        )
    elseif set !== nothing
        return Int(
            ccall(
                (:pthread_sigmask, LIBC),
                Cint,
                (Cint, Ref{SigSet}, Ptr{Cvoid}),
                how,
                set,
                C_NULL
            )
        )
    elseif old !== nothing
        return Int(
            ccall(
                (:pthread_sigmask, LIBC),
                Cint,
                (Cint, Ptr{Cvoid}, Ref{SigSet}),
                how,
                C_NULL,
                old
            )
        )
    end
    return Int(
        ccall(
            (:pthread_sigmask, LIBC),
            Cint,
            (Cint, Ptr{Cvoid}, Ptr{Cvoid}),
            how,
            C_NULL,
            C_NULL
        )
    )
end
"`sigaction(sig, new, old)`: 0 on success."
function _c_sigaction(
    sig::Integer, new::Base.RefValue{SigAction}, old::Base.RefValue{SigAction}
)::Int
    return Int(
        ccall(
            (:sigaction, LIBC), Cint, (Cint, Ref{SigAction}, Ref{SigAction}), sig, new, old
        )
    )
end

# PORT: pl-setup.c set_sighandler
# (pl-setup.c:642-670 at the pin, with the `__WINDOWS__` branch)
# DIVERGES: the handler is a pointer (`Ptr{Cvoid}`: `SIG_DFL` 0, `SIG_IGN` 1, or the address of a C function), not a Julia function: the kernel's
# own handlers are tokens (`prepareSignal!` records them and installs none).
"""
    set_sighandler(sig, func) -> Ptr{Cvoid}

Install `func` as the handler of `sig` with `sigaction()` (no flags, an empty mask) and return the previous handler; `SIG_DFL` when the call fails
(pl-setup.c).
"""
function set_sighandler(sig::Int, func::Ptr{Cvoid})::Ptr{Cvoid}
    @static if Sys.iswindows()
        any(row -> row[2] == sig, SIGNAMES_WIN) || return SIG_IGN    # it fails for a number it does not support
        return ccall(:signal, Ptr{Cvoid}, (Cint, Ptr{Cvoid}), sig, func)
    end
    new = Ref(SigAction(func, SigSet(), Cint(0), SIG_DFL))      # memset(&new, 0, sizeof(new)); new.sa_handler = func
    old = Ref(SigAction())

    if _c_sigaction(sig, new, old) == 0                         # if ( sigaction(sig, &new, &old) == 0 )
        return old[].handler                                    #   return old.sa_handler
    else
        return SIG_DFL
    end
end

# PORT: pl-setup.c allSignalMask
# (pl-setup.c:973-995 at the pin, under `O_SIGNALS && HAVE_SIGPROCMASK`)
# DIVERGES: the result is the `Ref` argument (`*set = allmask`); the memo (`static sigset_t allmask; static int done`) is the field
# `all_sigmask` of each engine's `LD->gc`, because module-level state is refused (tools/lint_globals.jl): this builds the mask on each call.
"""
    allSignalMask(set) -> Nothing

Store in `set` every signal but `SIGSTOP`, `SIGCONT`, `SIGQUIT`, the memory-fault signal (11), `SIGBUS` and `SIGPROF` (the ones we neither can nor should block) (pl-setup.c).
"""
function allSignalMask(set::Base.RefValue{SigSet})::Nothing
    tmp = Ref(SigSet())

    _c_sigfillset(tmp)
    _c_sigdelset(tmp, SIGSTOP)
    _c_sigdelset(tmp, SIGCONT)
    _c_sigdelset(tmp, SIGQUIT)
    _c_sigdelset(tmp, SIG_MEMFAULT)
    _c_sigdelset(tmp, SIGBUS)
    _c_sigdelset(tmp, SIGPROF)                                  # #ifdef O_PROFILE

    set[] = tmp[]                                               # *set = allmask
    return nothing
end

# PORT: pl-setup.c listBlocked
# (pl-setup.c:999-1018 at the pin: inside `#if 0`, so upstream does not build it)
# DIVERGES: the text goes to `io` (upstream's `Sdprintf`, stderr: the method without an argument) and the two lists are returned.
"""
    listBlocked([io]) -> (blocked, unblocked)

Write to `io` (without it: to the standard error stream) the signals 1..31 that the calling thread blocks, then those it does not, and return both lists (pl-setup.c, a debugging aid).
"""
function listBlocked(io::IO)::Tuple{Vector{Int}, Vector{Int}}
    current = Ref(SigSet())
    _c_sigprocmask(SIG_BLOCK, nothing, current)                 # sigprocmask(SIG_BLOCK, NULL, &current)

    blocked = Int[]
    unblocked = Int[]
    print(io, "Blocked: ")
    for i in 1:31
        if _c_sigismember(current, i) == 1
            push!(blocked, i)
            print(io, " ", i)
        end
    end
    print(io, "\n")
    print(io, "UnBlocked: ")
    for i in 1:31
        if _c_sigismember(current, i) != 1
            push!(unblocked, i)
            print(io, " ", i)
        end
    end
    print(io, "\n\n")
    return (blocked, unblocked)
end
# `stderr` is a global of the abstract type `IO`: `_std_io` narrows it to the four types a standard stream has, so the call is static
listBlocked()::Tuple{Vector{Int}, Vector{Int}} = listBlocked(_std_io(Base.stderr, 2))

# PORT: pl-setup.c blockSignals
# (pl-setup.c:1021-1029 at the pin)
# DIVERGES: `old` is a `Ref` or `nothing` (a NULL `old`); the `DEBUG(1, ...)` line is not written.
"Block every signal of `allSignalMask` in the calling thread; the previous mask goes to `old` (pl-setup.c)."
function blockSignals(old::Union{Nothing, Base.RefValue{SigSet}})::Nothing
    set = Ref(SigSet())

    allSignalMask(set)

    _c_sigprocmask(SIG_BLOCK, set, old)                         # sigprocmask(SIG_BLOCK, &set, old)
    return nothing
end
# ORIGINAL: `blockSignals` of the stack collector and the stack shift, which allocate nothing: the set is the engine's memo.
"Block every signal of the memo `ld.gc.all_sigmask`; the previous mask goes to `old`."
function blockSignals(ld::PL_local_data, old::Base.RefValue{SigSet})::Nothing
    _c_sigprocmask(SIG_BLOCK, ld.gc.all_sigmask, old)
    return nothing
end

# PORT: pl-setup.c unblockSignals
# (pl-setup.c:1032-1045 at the pin)
# DIVERGES: as `blockSignals`; the two `DEBUG(1, ...)` lines are not written.
"Restore the mask `old`, or with `nothing` unblock every signal of `allSignalMask` (pl-setup.c)."
function unblockSignals(old::Union{Nothing, Base.RefValue{SigSet}})::Nothing
    if old !== nothing
        _c_sigprocmask(SIG_SETMASK, old, nothing)               # sigprocmask(SIG_SETMASK, old, NULL)
    else
        set = Ref(SigSet())

        allSignalMask(set)

        _c_sigprocmask(SIG_UNBLOCK, set, nothing)               # sigprocmask(SIG_UNBLOCK, &set, NULL)
    end
    return nothing
end

# PORT: pl-setup.c unblockSignal
# (pl-setup.c:1048-1057 at the pin)
# DIVERGES: the `DEBUG(1, ...)` line is not written.
"Unblock the signal `sig` in the calling thread (pl-setup.c)."
function unblockSignal(sig::Int)::Nothing
    set = Ref(SigSet())

    _c_sigemptyset(set)
    _c_sigaddset(set, sig)

    _c_sigprocmask(SIG_UNBLOCK, set, nothing)                   # sigprocmask(SIG_UNBLOCK, &set, NULL)
    return nothing
end

# PORT: pl-setup.c blockSignal
# (pl-setup.c:1059-1068 at the pin)
# DIVERGES: the `DEBUG(1, ...)` line is not written.
"Block the signal `sig` in the calling thread (pl-setup.c)."
function blockSignal(sig::Int)::Nothing
    set = Ref(SigSet())

    _c_sigemptyset(set)
    _c_sigaddset(set, sig)

    _c_sigprocmask(SIG_BLOCK, set, nothing)                     # sigprocmask(SIG_BLOCK, &set, NULL)
    return nothing
end

# PORT: pl-setup.c resetSignalMask
# (pl-setup.c:1078-1084 at the pin: the clean mask of a forked child)
"Give the calling thread an empty signal mask, as the child of a `fork()` gets (pl-setup.c)."
function resetSignalMask()::Nothing
    set = Ref(SigSet())

    _c_sigemptyset(set)
    _c_sigprocmask(SIG_SETMASK, set, nothing)                   # sigprocmask(SIG_SETMASK, &set, NULL)
    return nothing
end

# ----- SETUP1: `initPrologLocalData`, `alert_handler`, `freePrologLocalData` of pl-setup.c -----

# PORT: pl-setup.c initPrologLocalData as initPrologLocalData!
# (pl-setup.c:189-212 at the pin, `O_LIMIT_DEPTH`, `O_INFERENCE_LIMIT`, `O_PLMT`, the alert condition variable of `STDC_CV_ALERT`:
#     LD->depth_info.limit = DEPTH_NO_LIMIT;
#     LD->inference_limit.limit = INFERENCE_NO_LIMIT;
#     LD->break_level = -1;
#     LD->prolog_flag.write_attributes = PL_WRT_ATTVAR_IGNORE;
#     simpleMutexInit(&LD->thread.scan_lock);
#     LD->transaction.gen_base = GEN_INFINITE;
#     cnd_init(&LD->signal.alert_cv); mtx_init(&LD->signal.alert_mtx, mtx_plain);
#     updateAlerted(LD);
# )
# DIVERGES: the constructor of `PL_local_data` already stores these start-up values (src/pl-global.jl); this function is the second, explicit
# write of upstream's order, the one a thread that is reset (a recycled engine) takes. The scan lock is made with
# the record, and the condition an alerted thread waits on is stored when it waits (`thread_alert_cond`, src/pl-thread.jl).
"Give the local data its start-up values for the depth and inference limits, the break level, `write_attributes` and the transaction base, then recompute `alerted` (pl-setup.c)."
function initPrologLocalData!(ld::PL_local_data)::Nothing
    ld.depth_info_limit = DEPTH_NO_LIMIT                    # LD->depth_info.limit = DEPTH_NO_LIMIT
    ld.inference_limit_limit = INFERENCE_NO_LIMIT           # LD->inference_limit.limit = INFERENCE_NO_LIMIT
    ld.break_level = -1                                     # LD->break_level = -1
    ld.prolog_flag_write_attributes = PL_WRT_ATTVAR_IGNORE  # LD->prolog_flag.write_attributes = PL_WRT_ATTVAR_IGNORE
    ld.transaction.gen_base = GEN_INFINITE                  # LD->transaction.gen_base = GEN_INFINITE
    updateAlerted(ld)                                       # updateAlerted(LD)
    return nothing
end

# PORT: pl-setup.c alert_handler
# (pl-setup.c:877-889 at the pin, under `SIG_ALERT`; the handler `prolog_alert_signal/2` and `initSignals` install with `PL_SIGNOFRAME`:
#     static void
#     alert_handler(int sig)
#     { SigHandler sh = &GD->signals.handlers[SIGNAL_INDEX(sig)];
#
#       if ( sh->saved_handler &&
#            sh->saved_handler != SIG_IGN &&
#            sh->saved_handler != SIG_DFL )
#         (*sh->saved_handler)(sig);
#     }
# )
# DIVERGES: the handler records are an argument; the handlers are tokens (`SIGH_*`), so the function ANSWERS the saved handler's token for its
# caller to run (0 where upstream calls nothing) instead of calling it. `SIG_DFL` is the token `SIGH_NONE` (0, as NULL); an ignored signal is
# `PLSIG_IGNORED` in the flags, which the `saved_handler` field never holds. `DEBUG(MSG_THREAD_SIGNAL, …)` is the debug build's.
"The saved handler token `alert_handler` hands on for `sig`: the one `prepareSignal` found before the alert handler, `SIGH_NONE` (0) when there is none (pl-setup.c)."
function alert_handler(handlers::Vector{sig_handler{T}}, sig::Int)::Int where {T}
    sh = handlers[SIGNAL_INDEX(sig)]                        # &GD->signals.handlers[SIGNAL_INDEX(sig)]
    if sh.saved_handler != SIGH_NONE                        # saved_handler && != SIG_IGN && != SIG_DFL
        return sh.saved_handler                             # (*sh->saved_handler)(sig)
    end
    return SIGH_NONE
end

# PORT: pl-setup.c freePrologLocalData
# (pl-setup.c:1770-1838 at the pin, in upstream's order; the callers are `freePrologThread!` and `PL_cleanup`)
# DIVERGES: four calls have no object: `freeVarDefs` (the compiler's variable definitions are its `compileInfo`'s), the QLF string buffer, the
# alternate signal stack (`alt_signal_stack` is its caller's) and `btrace_destroy` (no backtrace is stored). `clearThreadTablingData(ld, true)`
# drops the thread's tables, so only a finished thread or a database that ends may call this. `free_coverage_data` runs for every local data;
# it ends the collection first, as upstream's order.
"Release what the local data of a finished thread holds: its buffers, global variables, findall bags, arithmetic state, flag table, its `this_thread_exit` listeners, its current locale, the thread's tables, the coverage data, the scheduled undo goals, the reset hooks and the references to its standard streams (pl-setup.c)."
function freePrologLocalData!(ld::PL_local_data{T})::Nothing where {T}
    gd = ld.GD
    discardBuffer!(ld.fli.discardable)                      # discardBuffer(&ld->fli._discardable_buffer)
    discardStringStack(ld.fli.string_buffers)               # discardStringStack(&ld->fli.string_buffers)
    destroyGlobalVars!(ld)                                  # destroyHTable(ld->gvar.nb_vars)
    cleanup_bags(ld)                                        # cleanup_bags(ld)
    empty!(ld.cycle_vstack)                                 # clearSegStack(&ld->cycle.vstack); (`cycle.lstack` is a local vector of its users)
    freeArithLocalData(ld)                                  # freeArithLocalData(ld)
    if gd !== nothing
        destroyPrologFlagTable!(gd, ld)                     # destroyHTableWP(ld->prolog_flag.table), under L_PLFLAG
    end
    free_predicate_references!(ld)                          # free_predicate_references(ld)
    if gd !== nothing
        # destroy_event_list(&ld->event.hook.onthreadexit)
        destroy_event_list!(gd, ld, event_location{T}(PLEV_THIS_THREAD_EXIT, nothing))
    end
    free_thread_wait(ld)                                    # free_thread_wait(ld)
    locale = ld.locale_current                              # if ( ld->locale.current ) releaseLocale(ld->locale.current)
    if locale !== nothing
        ld.locale_current = nothing
        releaseLocale(locale)
    end
    clearThreadTablingData(ld, true)                        # clearThreadTablingData(ld, true)
    pool = ld.tabling.node_pool
    if pool !== nothing                                     # if ( ld->tabling.node_pool )
        free_alloc_pool(pool)
        ld.tabling.node_pool = nothing
    end
    free_coverage_data(ld)                                  # free_coverage_data(ld)
    free_undo_data(ld)                                      # free_undo_data(ld)
    cleanAbortHooks(ld)                                     # cleanAbortHooks(ld)
    unreferenceStandardStreams(ld)                          # unreferenceStandardStreams(ld)
    return nothing
end

# ORIGINAL (S13START2): the part of `setupProlog` that reads the running process, run again on a database that was booted in
# another one (the state of the package image, src/gd_template.jl). Upstream runs all of `setupProlog` and then loads its
# state, so these are the values of its own process there too: `initPrologFlags` (`pid`, `tmp_dir`, `timezone`, `cpu_count`),
# `initExpand` (the canonical directories) and `initLocale` (the default locale). `executable` is the caller's
# (`_swipl_engine`), the flag `encoding` `_init_encoding_flag!`'s.
# The copy (`GD_COPY_POLICY`) has already reset the streams, the statistics of messages, indexes and clause GC, and the paths
# this process asks for. What is left is what a boot of this process would not have: the build's process and threads, its
# handles into C libraries, and the counts of work this process has not done. test/db/test_boot_state_fields.jl lists every
# field of `PL_global_data` as kept or reset.
"Set in `gd` the values `setupProlog` reads from the running process, and forget those of the process that booted it."
function _init_process_values!(gd::PL_global_data{T})::Nothing where {T}
    gd.date.tz_initialized = false                          # before setTZPrologFlag, which reads this process's zone
    fill!(gd.date.tz_names, nothing)
    set_system_thread_id(gd.thread.infos[1]::PL_thread_info{T})     # the OS thread of this process
    gd.statistics_threads_created = 1
    gd.statistics_threads_finished = 0
    gd.statistics_thread_cputime = 0.0
    foreach(i -> gd.procps_entries[i] = procps_entry(), eachindex(gd.procps_entries))
    gd.sem_synctime = 0
    gd.will_exec = false
    gd.atoms.gc = 0                                         # statistics(atoms_gc): this process ran no atom GC
    gd.atoms.collected = 0
    gd.atoms.gc_time = 0.0
    gd.atoms.gc_hook = C_NULL
    gd.atoms.t_tracking = nothing
    gd.atoms.atomLogFd = nothing
    empty!(gd.os_tmp_files)                                 # the build's temporary files are not this process's to delete
    @atomic gd.os_temp_counter = 0
    gd.ssl_ctx_idx = Cint(-1)                               # indexes and pointers of the C libraries of the build's process
    gd.ssl_orig_idx = Cint(-1)
    gd.ssl_system_root_store = C_NULL
    gd.foreign_dispatch_events = C_NULL
    gd.resources_DB = nothing                               # a resource database is an open file
    gd.resources_handle = nothing
    setPrologFlag(gd, "executable", FT_ATOM | FF_READONLY, _running_program())
    setPrologFlag(gd, "pid", FT_INTEGER | FF_READONLY, Int(Libc.getpid()))
    setTmpDirPrologFlag(gd)
    setTZPrologFlag(gd)
    setOSPrologFlags(gd)                                    # cpu_count
    foreach(empty!, gd.os_dir_table)
    initExpand!(gd)
    def = gd.locale.default_locale
    if def !== nothing                                      # `new_locale(NULL)`'s reading, into the record that is there
        ok, _ = fill_locale_from_name!(def, "")
        ok || init_locale_strings!(def, nothing)
    end
    return nothing
end
