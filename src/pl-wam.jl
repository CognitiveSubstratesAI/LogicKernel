# UPSTREAM: swipl-devel src/pl-wam.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-vmi.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-incl.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-gc.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-wam.h @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): structure only, d755bdc4 — pl-gc.c, pl-wam.c (also the fix 7b9d8ba1, already ported): cell-tag access behind pl-data.h macros, no change of value, order, error or side effect. Also re-cited: pl-vmi.c: access-only (d755bdc4), backport 7b9d8ba1 ported; the S_TABLED/S_TRIE_GEN/T_DELAY hunks are ported (S_TABLED, S_TRIE_GEN and T_DELAY each have a body in src/pl-wam.jl, and none has an owners row in docs/r2_owners.tsv); pl-incl.h: access-only (d755bdc4) ported; ATOM_RESERVE_BATCH is pl-incl.jl:460 (commit 5); the PLFLAG_EPILOG comma is no value.
# THE VIRTUAL MACHINE (pl-wam.c): the local stack's operations — creating a choice point, moving a
# last call's arguments into its frame, foreign frames (V3) — and, since V4a, the query API
# (`PL_open_query`, `PL_next_solution`, `PL_cut_query`, `PL_close_query`, `PL_exception`) and the run
# loop `PL_next_solution_guarded`, which holds the bodies of pl-vmi.c's instructions as upstream
# `#include`s them: the supervisors, the head instructions in read and write mode, the exits,
# backtracking over clause choice points and the query's, and the uncaught-exception path. The layout
# they work on is in src/pl-incl.jl § the local stack.
#
# Upstream makes a record by CASTING a position — `(Choice)lTop`, `(FliFrame)lTop`, the frame
# `normal_call` fills at `lTop` — and finds it again by casting its handle (`valTermRef(id)`). The
# kernel's records are pool entries, so the casts are three functions here: `pushFrame!`,
# `pushChoice!` and `pushFliFrame!` take the next record of their pool and give it a base;
# `fliFrameOfFid` finds a foreign frame by its handle.
#
# THE RECORD DISCIPLINE (decision 3, with the user's refinements of 2026-10-05):
#   * live records lie below `lTop`, in base order within each pool. The one exception is a frame
#     being filled ABOVE `lTop`, between `normal_call` and clause selection (vmi:1887);
#   * every assignment that LOWERS `lTop` drops the records at or above the new value
#     (`lowerLTop!`). Dropping lowers the pool's live count and nothing else: upstream reads a frame
#     after lowering `lTop` to it (`exit_continue`, vmi:2214-2224), so a dropped record stays
#     readable until a push reuses it;
#   * a drop never takes a record at or above the current `lTop`, which would be the frame being
#     filled. ASSERTED, so a violation fails loudly instead of corrupting a frame;
#   * backtracking to a choice point drops every record above it before moving it (V4a), because
#     there `lTop` can RISE over dead records (vmi:6677-6706, 6894).

# ── the records: push, find, drop (the casts upstream makes on positions) ───────────────────────
"""
    pushFrame!(ld, p) -> frame index

The frame record at position `p` — upstream's cast of `p` to a `LocalFrame`, where `normal_call`
then fills the frame's fields (vmi:1887-1897). The caller writes every field but `base`.
"""
function pushFrame!(ld::PL_local_data{T}, p::Int)::Int where {T}
    n = ld.nframes
    @assert n == 0 || ld.frames[n].base < p "pushFrame!: a live frame at or above the position — a drop was missed"
    n += 1
    ld.nframes = n
    ld.frames[n].base = p
    return n
end

"""
    pushChoice!(ld, p) -> choice index

The choice-point record at position `p` — upstream's cast `(Choice)lTop` in `newChoice`. The caller
writes every field but `base`.
"""
function pushChoice!(ld::PL_local_data{T}, p::Int)::Int where {T}
    n = ld.nchoices
    @assert n == 0 || ld.choices[n].base < p "pushChoice!: a live choice point at or above the position — a drop was missed"
    n += 1
    ld.nchoices = n
    ld.choices[n].base = p
    return n
end

"""
    pushFliFrame!(ld, p) -> foreign-frame index

The foreign-frame record at position `p` — upstream's cast `(FliFrame)lTop` in
`open_foreign_frame`. The caller writes every field but `base`.
"""
function pushFliFrame!(ld::PL_local_data{T}, p::Int)::Int where {T}
    n = ld.nfliframes
    @assert n == 0 || ld.fliframes[n].base < p "pushFliFrame!: a live foreign frame at or above the position — a drop was missed"
    n += 1
    ld.nfliframes = n
    ld.fliframes[n].base = p
    return n
end

"""
    pushQuery!(ld, p) -> query-frame index

The query-frame record at position `p` — upstream's cast `(QueryFrame)lTop` in `PL_open_query`. The
caller writes every field but `base`.
"""
function pushQuery!(ld::PL_local_data{T}, p::Int)::Int where {T}
    n = ld.nqueries
    @assert n == 0 || ld.queries[n].base < p "pushQuery!: a live query frame at or above the position — a drop was missed"
    n += 1
    ld.nqueries = n
    ld.queries[n].base = p
    return n
end

"""
    fliFrameOfFid(ld, id) -> foreign-frame index, or 0

The open foreign frame whose handle is `id` — upstream's cast `(FliFrame) valTermRef(id)`. Found on
the chain from `fli_context`: a handle that is not on it names no open frame, and gives 0.
"""
function fliFrameOfFid(ld::PL_local_data{T}, id::Int)::Int where {T}
    fr = ld.fli_context
    while fr != 0
        f = ld.fliframes[fr]
        f.base == id && return fr
        f.base < id && return 0                 # the chain descends: `id` is not on it
        fr = f.parent
    end
    return 0
end

"""
    dropRecords!(ld, p)

Drop every record at or above position `p`, of every kind. The records stay readable until a push
reuses them. Asserts that none of them lies at or above `lTop`: that would be a frame being filled
above `lTop` (vmi:1887), which nothing may drop.
"""
function dropRecords!(ld::PL_local_data{T}, p::Int)::Nothing where {T}
    top = ld.lTop
    n = ld.nframes
    while n > 0 && ld.frames[n].base >= p
        @assert ld.frames[n].base < top "dropRecords!: a frame being filled above lTop (normal_call, vmi:1887) must not be dropped"
        n -= 1
    end
    ld.nframes = n
    n = ld.nchoices
    while n > 0 && ld.choices[n].base >= p
        @assert ld.choices[n].base < top "dropRecords!: a live choice point above lTop"
        n -= 1
    end
    ld.nchoices = n
    n = ld.nfliframes
    while n > 0 && ld.fliframes[n].base >= p
        @assert ld.fliframes[n].base < top "dropRecords!: a live foreign frame above lTop"
        n -= 1
    end
    ld.nfliframes = n
    n = ld.nqueries
    while n > 0 && ld.queries[n].base >= p
        @assert ld.queries[n].base < top "dropRecords!: a live query frame above lTop"
        n -= 1
    end
    ld.nqueries = n
    return nothing
end

"""
    lowerLTop!(ld, p)

`lTop = p` where that LOWERS `lTop`: the records at or above `p` are dropped first.
"""
function lowerLTop!(ld::PL_local_data{T}, p::Int)::Nothing where {T}
    @assert p <= ld.lTop "lowerLTop!: the position is above lTop"
    dropRecords!(ld, p)
    ld.lTop = p
    return nothing
end

# PORT: pl-wam.c TrailAssignment as TrailAssignment!
# SYNC: 10.1.21 25ebf765d
# DIVERGES: `p` is a signed location, 1-based with `gTop` the last cell in use, so upstream's
# `p < LD->mark_bar || p >= lBase` is `p <= ld.mark_bar` (a slot is negative, S13LV1; as `_bind_const!`). The old value is saved in a cell allocated at `gTop`
# (`allocGlobalCells!`): the caller ensured the room (`ensureGlobalSpace`), as upstream's assert
# says. A value entry (`tagTrailPtr`) above its address entry, which `Undo!` restores. Since group F
# (D-0123): `link_shared` (src/pl-prims.jl).
"Trail the assignment of the cell or slot at location `p`: its old value saved, restored on undo (pl-wam.c)."
function TrailAssignment!(ld::PL_local_data{T}, p::Int)::Nothing where {T}
    @assert (_loc_word(ld, p) & (MARK_MASK | FIRST_MASK)) == 0

    if p <= ld.mark_bar
        old = allocGlobalCells!(ld, 1)              # Word old = gTop; gTop++

        ld.gstack[old] = _loc_word(ld, p)           # save the old value on the global
        _trail_push!(ld, _trail_loc_addr(p))        # (tTop++)->address = p
        _trail_push!(ld, tagTrailPtr(old))          # (tTop++)->address = tagTrailPtr(old)
    elseif p <= ld.gen_bar                          # old generation (V10.1.21)
        gen_remember(ld, p)
    end
    return nothing
end

# PORT: pl-wam.c reclaim_attvars
# DIVERGES: positions, 0 for upstream's NULL; `gTop` is the last cell in use, so upstream's
# `attvars >= after` (a link cell at or above the new first free cell) is `attvars > after` here, as
# `TrailAssignment!`'s `p <= mark_bar`. Also called by `_release_frozen!` (src/pl-inline.jl), which
# lowers `gTop` as `Undo!` does.
"Drop the links of the attributed variables' chain that lie above global position `after` (pl-wam.c)."
@inline function reclaim_attvars(ld::PL_local_data, after::Int)::Nothing
    while ld.attvar_attvars > after                 # while ( LD->attvar.attvars >= after )
        w = ld.gstack[ld.attvar_attvars]            # word w = *LD->attvar.attvars
        if isVar(w)
            ld.attvar_attvars = 0                   # LD->attvar.attvars = NULL
        else
            ld.attvar_attvars = unRef(w)            # LD->attvar.attvars = unRef(w)
        end
    end
    return nothing
end

# PORT: pl-wam.c do_undo
# (pl-wam.c:1644-1649 at the pin 18168e629eab: the out-of-line `Undo` that code outside pl-wam.c calls through pl-incl.h:2242)
# DIVERGES: `GET_LD` is the `ld` argument; the body, `__do_undo`, is `Undo!` (src/pl-inline.jl).
"Undo every binding made since mark `m` and free the global cells allocated since (pl-wam.c)."
function do_undo(ld::PL_local_data, m::mark)::Nothing
    Undo!(ld, m)                                    # __do_undo(m)
    return nothing
end

# PORT: pl-incl.h ALERT_DEBUG
"Alert bit: the debugger is on, `debugstatus.debugging` (pl-incl.h `ALERT_DEBUG`; S13TRC1)."
const ALERT_DEBUG = Int32(0x080)

# PORT: pl-wam.c updateAlerted
# (swipl-devel 18168e629eab, src/pl-wam.c:207-247) The store is upstream's compare-and-swap loop on the `@atomic` field (a raise
# from another thread between the read and the store makes it recompute).
# DIVERGES: the signal, the wakeup, the undo, the string buffer, since P3 the depth and inference limit bits and since VMID1 the profile bit — `alerted` carries no other (src/pl-incl.jl);
# `is_signalled` reads the collector's virtual signals (G1-C).
# Since TX1e `ALERT_UNDO` while undo goals are scheduled (pl-wam.c:245); since P3 the depth and inference limit bits; since VMIC1
# `LD->slow_unify` (pl-wam.c:216-220, swipl-devel 18168e629eab), the field the body unification instructions read (`_slow_unify`);
# since VMID1 `ALERT_PROFILE` while `ld.profile.active` (pl-wam.c:222-224 at the pin); since COV1 `ALERT_COVERAGE` while the
# coverage collection is active (pl-wam.c:246 at the pin).
# since S13TRC1 `ALERT_DEBUG` while `debugstatus.debugging` is set (pl-wam.c:242); `ALERT_BUFFER` while the string stack is
# not empty (pl-wam.c:244); since S13DIVWAM `ALERT_EXITREQ` while the thread is asked to exit (pl-wam.c:226).
"Recompute `ld.alerted` from the engine's state: `ALERT_SIGNAL` while a signal is pending, `ALERT_WAKEUP` while the wakeup list is not empty, `ALERT_UNDO` while undo goals wait, the limit bits while a limit is set, `ALERT_COVERAGE` while the coverage collection is active; and `ld.slow_unify` from the `vmi_builtin` and `occurs_check` flags (pl-wam.c)."
function updateAlerted(ld::PL_local_data)::Nothing
    while true                                      # do { ... } while ( !COMPARE_AND_SWAP_INT(&ld->alerted, old, mask) )
        mask = Int32(0)
        old = @atomic :monotonic ld.alerted         # old = ld->alerted
        is_signalled(ld) && (mask |= ALERT_SIGNAL)     # if ( is_signalled() ) mask |= ALERT_SIGNAL;
        if !truePrologFlag(ld, PLFLAG_VMI_BUILTIN) ||   # if ( !truePrologFlag(PLFLAG_VMI_BUILTIN) ||
            ld.prolog_flag_occurs_check != OCCURS_CHECK_FALSE  #      ld->prolog_flag.occurs_check != OCCURS_CHECK_FALSE )
            ld.slow_unify = true                        # ld->slow_unify = true;  /* see VMI B_UNIFY_VAR */
        else
            ld.slow_unify = false                       # ld->slow_unify = false;
        end
        ld.profile.active != PROF_INACTIVE && (mask |= ALERT_PROFILE)   # if ( ld->profile.active ) mask |= ALERT_PROFILE;
        ld.thread_exit_requested != 0 && (mask |= ALERT_EXITREQ)    # if ( ld->thread.exit_requested ) mask |= ALERT_EXITREQ;
        ld.depth_info_limit != DEPTH_NO_LIMIT && (mask |= ALERT_DEPTHLIMIT)         # if ( ld->depth_info.limit != DEPTH_NO_LIMIT )
        ld.inference_limit_limit != INFERENCE_NO_LIMIT && (mask |= ALERT_INFERENCELIMIT)   # inference_limit.limit != INFERENCE_NO_LIMIT
        if !isempty(ld.slots)                           # ld->stacks.local.base && (no slots, no local stack: `freeStacks!`)
            (ld.attvar_head != 0 && ld.gstack[_attvar_head_cell(ld)] != 0) &&
                (mask |= ALERT_WAKEUP)                  # !isVar(*valTermRef(ld->attvar.head)); 0: the head is not made yet
        end
        UNDO_SCHEDULED(ld) && (mask |= ALERT_UNDO)      # if ( UNDO_SCHEDULED(ld) ) mask |= ALERT_UNDO
        ld.fli.string_buffers.top != 0 && (mask |= ALERT_BUFFER)   # if ( ld->fli.string_buffers.top ) mask |= ALERT_BUFFER
        ld.debugstatus_debugging && (mask |= ALERT_DEBUG)       # if ( ld->_debugstatus.debugging ) mask |= ALERT_DEBUG
        ld.coverage.active != 0 && (mask |= ALERT_COVERAGE)     # if ( ld->coverage.active ) mask |= ALERT_COVERAGE (COV1)
        (@atomicreplace ld.alerted old => mask).success && break   # seq_cst both ways (pl-inline.h:199-201)
    end
    return nothing
end

# PORT: pl-wam.c raiseSignal
# (swipl-devel 18168e629eab, src/pl-wam.c:258-273) The loop on the `@atomic` `alerted` is upstream's.
# DIVERGES: the pending signals are the bits of the one word `ld.gc.sig_pending` (`SIGMASK_MASK`), an `@atomic` field: a bit is set and
# cleared by one atomic operation (`WSIGMASK_SET`, `WSIGMASK_CLEAR`) and read plainly. `ld` is never NULL.
"Make signal `sig` pending in `ld` and alert it; false for an invalid signal number (pl-wam.c)."
function raiseSignal(ld::PL_local_data, sig::Int)::Bool
    if IS_VALID_SIGNAL(sig)                                      # if ( IS_VALID_SIGNAL(sig) && ld )
        @atomic ld.gc.sig_pending |= SIGMASK_MASK(sig)           # WSIGMASK_SET(ld->signal.pending, sig)
        alertSignal(ld, true)                                    # SYNC 11.0.4: 208da714f
        return true
    end

    return false
end

# PORT: pl-wam.c alertSignal
# SYNC 11.0.4: 208da714f
"""
Set or clear `ALERT_SIGNAL` (pl-wam.c). `handleSignals` clears it if signals must remain pending because we are in a critical section (`sig_atomic/1`,
loading a file, ...), so calls do not take the slow path until the section ends. `endCritical` sets it again.
"""
function alertSignal(ld::PL_local_data, on::Bool)::Nothing
    while true                                                   # do { alerted = ld->alerted; }
        alerted = @atomic :monotonic ld.alerted
        new = on ? alerted | ALERT_SIGNAL : alerted & ~ALERT_SIGNAL
        (@atomicreplace ld.alerted alerted => new).success && break     # while ( !COMPARE_AND_SWAP_INT(..) )
    end
    return nothing
end

# PORT: pl-wam.c pendingSignal
# DIVERGES: the pending signals are the one word `ld.gc.sig_pending` (see `raiseSignal`). `ld`
# is never NULL (upstream's `-1` for `ld == NULL` cannot arise); an invalid signal number is -1, as upstream's.
"Whether signal `sig` is pending: 1 or 0, -1 for an invalid signal number (pl-wam.c)."
function pendingSignal(ld::PL_local_data, sig::Int)::Int
    if IS_VALID_SIGNAL(sig)                         # if ( IS_VALID_SIGNAL(sig) && ld )
        # WSIGMASK_ISSET(ld->signal.pending, sig)
        return ((@atomic :monotonic ld.gc.sig_pending) & SIGMASK_MASK(sig)) != 0 ? 1 : 0
    end

    return -1
end

# THR-T11 (design row R6 (b)): the Julia collector's safepoint cadence. Julia-only: upstream's collector suspends a thread with a
# signal, here a thread stops only at a safepoint, and a loop that neither allocates nor calls a runtime function has none, so every
# other thread waits for it (measured in the threads scope, probe 2). The inference counter `ld.statistics.inferences` is bumped at every
# call, so every 2^14th inference the machine loop calls `inference_safepoint`. The test on the common path is one mask and one compare.
const INFERENCE_SAFEPOINT_MASK = 0x3fff     # 2^14 - 1

# The run loop gets there in every program, so what it runs itself allocates nothing: it is inlined, and what may allocate (a task
# switch, a turn of the event loop) is a call of its own, made only when it is due (S13SPAN, audit D-1694).
# DIVERGES (THR-T11): the owner's `alerted &= ~..` is a load and a store, upstream's plain read-modify-write, so it can overwrite a bit
# that `raiseSignal`'s swap set between the two. `sig_pending` keeps the pending bit; this arm sets `ALERT_SIGNAL` again when a signal is
# pending, so a bit lost that way is back within one cadence.
"The cold arm of the inference counter's test: a Julia safepoint (only with more than one thread) and the re-arm of `ALERT_SIGNAL` for a pending signal (THR-T11)."
@inline function inference_safepoint(ld::PL_local_data)::Nothing
    # the alarm scheduler is a thread of the system beside Julia's (S13UP8), so with it one Julia thread needs the safepoint too
    alarms = @atomic :monotonic _query_gd(ld).time_schedule.scheduler_running
    (alarms || Threads.nthreads() > 1) && GC.safepoint()
    # DIVERGES (S13CTIME): a Prolog thread is a task (R5 (a)): while a program has alarms, a computing one lets another have its Julia thread
    alarms && _scheduler_turn()
    is_signalled(ld) &&
        (@atomic :monotonic ld.alerted = (@atomic :monotonic ld.alerted) | ALERT_SIGNAL)
    os_signals_due(ld) && os_signals_turn!(ld, false)   # S13SIGOS: a running engine sees the OS signals here
    return nothing
end

"Let another task have this Julia thread (`inference_safepoint`: only while `scheduler_running` is set)."
@noinline function _scheduler_turn()::Nothing
    yield()
    return nothing
end

# ── choice points ────────────────────────────────────────────────────────────────────────────────
# PORT: pl-wam.c newChoice
# DIVERGES: returns the choice point's index. Its `value.clause` is RESET (no clause, key 0), where
# upstream leaves `value` to the caller: the reused record must not carry the previous
# enumeration's state (user, 2026-10-05). The two `DEBUG(0, …)` assertions are kept. `prof_node`
# since VMID1 (pl-wam.c:2932-2934 at swipl-devel 18168e629eab).
"Create a choice point of `type` for frame `fr` at `lTop` and make it `BFR` (pl-wam.c)."
function newChoice(ld::PL_local_data{T}, type::choice_type, fr::Int)::Int where {T}
    ch = pushChoice!(ld, ld.lTop)               # Choice ch = (Choice)lTop;
    c = ld.choices[ch]
    @assert c.base + SIZEOF_CHOICE <= ld.lMax "newChoice: past lMax"         # ch+1 <= (Choice)lMax
    @assert ld.BFR == 0 || ld.choices[ld.BFR].base < c.base "newChoice: BFR is not older" # BFR < ch
    ld.lTop = c.base + SIZEOF_CHOICE            # lTop = (LocalFrame)(ch+1);

    c.type = type
    c.frame = fr
    c.parent = ld.BFR
    c.mark = Mark(ld)
    c.prof_node = ld.profile.current            # ch->prof_node = LD->profile.current (O_PROFILE)
    c.value_clause.cref = nothing
    c.value_clause.key = word(0)
    c.value_pc = 0
    c.trie_offset = word(0)
    c.unlinked = false
    ld.BFR = ch

    return ch
end

# PORT: pl-incl.h setJumpChoice as setJumpChoice!
# DIVERGES: `p` is an index into the code of the frame's clause (see `choice`).
"Make choice point `ch` a jump to `p` (pl-incl.h `setJumpChoice`)."
function setJumpChoice!(ld::PL_local_data{T}, ch::Int, p::Int)::Nothing where {T}
    ld.choices[ch].value_pc = p                 # (ch)->value.jump.pc = (p)
    ld.choices[ch].trie_offset = word(0)        # (ch)->value.jump.trie_offset = 0 (pl-incl.h setJumpChoice, TR4)
    return nothing
end

# ORIGINAL (TR4): the four state words of a trie clause's frame (pl-vmi.c TrieTermP, TrieOffset, TrieArgStackP, TrieSavedP:
# `argFrameP(FR, TRIE_ARGS+i)`, i = 0..3) live in four GLOBAL cells, made by T_TRIE_GEN2/3; the frame slot `TRIE_ARGS+i` holds a
# reference to cell `i`. Upstream trails the frame cells themselves (`TrailAssignment`); a slot of the kernel is not trailed, a
# global cell is (`TrailAssignment!`). The cells are older than every T_TRY_* choice point of the clause.
# A collection may make them old while the clause runs, so a store of a compound into one is `gen_assign` (V10.1.21; upstream's
# cells are on the local stack, which has no old part); the offset, an id and `[]` point to nothing and are stored as they are.
"The global cell of the trie state word `i` (0: TrieTermP, 1: TrieOffset, 2: TrieArgStackP, 3: TrieSavedP) of frame `fr`."
Base.@constprop :none @inline _trie_state_cell(
    ld::PL_local_data, @nospecialize(fr::Int), @nospecialize(i::Int)
)::Int =
    unRef(ld.slots[argFrameP(ld.frames[fr].base, TRIE_ARGS + i) + 1])

"Restore the TrieOffset word of the trie frame `fr` from a choice point (pl-vmi.c:6694, :6865: `*TrieOffset = ...trie_offset`)."
@inline Base.@constprop :none function _trie_set_offset!(
    ld::PL_local_data, @nospecialize(fr::Int), @nospecialize(w::word)
)::Nothing
    ld.gstack[_trie_state_cell(ld, fr, 1)] = w
    return nothing
end

# NOT PORTED: `DbgPrintInstruction` (pl-wam.c, `#ifdef O_DEBUG`), the trace of `MSG_VMI`. `NO_VMI(I_FOPEN)` (pl-vmi.c) is inside `#if 0`:
# I_FCALLDETVA and I_FCALLDET<N> call `vmi_fopen` themselves, as here.

# PORT: pl-vmi.c TrieVarP as _trie_var_slot
# DIVERGES: the slot's index in `ld.slots`, upstream's `Word` (`argFrameP(FR, TRIE_VAR_OFFSET-1+n)`); its location is the
# negated index. Unbound until its first occurrence, as upstream's (S13LV6).
"The slot of the trie clause variable `n` (1..) of frame `fr` (pl-vmi.c `TrieVarP`)."
Base.@constprop :none @inline _trie_var_slot(
    ld::PL_local_data, @nospecialize(fr::Int), @nospecialize(n::Int)
)::Int =
    argFrameP(ld.frames[fr].base, TRIE_VAR_OFFSET - 1 + n) + 1

# PORT: pl-vmi.c TrieCurrentP as _trie_current
# DIVERGES: a global POSITION; `argTermP(*TrieTermP, valInt(*TrieOffset)-1)` is `valPtr + valInt` (the functor cell first).
"The global position of the current location of the trie frame `fr` (pl-vmi.c `TrieCurrentP`)."
@inline Base.@constprop :none function _trie_current(
    ld::PL_local_data, @nospecialize(fr::Int)
)::Int
    t = ld.gstack[_trie_state_cell(ld, fr, 0)]
    isRef(t) && return unRef(t)                     # isRef(*TrieTermP) ? unRef(*TrieTermP)
    return valPtr(t) + Int(valInt(ld.gstack[_trie_state_cell(ld, fr, 1)]))
end

# PORT: pl-vmi.c deRef2 as _trie_deref_current
# This is `deRef2(TrieCurrentP, k)` of T_FUNCTOR, T_FLOAT, T_STRING and t_const (:6265, :6512, :6571, :6642 at 18168e62); T_VAR's
# `linkValI(TrieCurrentP)` (:6361) dereferences the same cell.
# DIVERGES: a key-only clause of a MAP trie (T_TRIE_GEN2's `+(Key)`; the trie is compiled by trie_gen_compiled/2 with T_VALUE,
# pl-trie.c:5012-5013, :5120) sets `TrieOffset` to 2 (pl-vmi.c:6202), so the location is the global cell after `+/1`: the functor
# word of the key's compound when the key was built there. No value instruction matches a functor word and T_VAR links it.
# `_deref_loc` refuses a functor word (its assertion, AV1), so it is read here: `(DU_WORD, word, position)`.
# DIVERGES (KD-4): for an atom or small-integer key the location is a cell ABOVE `gTop`; the kernel reads it as the term's own
# functor word, so a non-variable value finds no match. The reason: a stack cell above the top has no defined value in the
# kernel's stack. Documented in docs/architecture.md (TAB1 TR4, item 11); no row pins it.
"The current location of the trie frame `fr`, dereferenced (pl-vmi.c `deRef2(TrieCurrentP, k)`): `(kind, word, position)`."
@inline Base.@constprop :none function _trie_deref_current(
    ld::PL_local_data, @nospecialize(fr::Int)
)::Tuple{UInt8, word, Int}
    p = _trie_current(ld, fr)
    p > ld.gTop &&                                  # past `+(Key)` and above gTop
        return (DU_WORD, ld.gstack[valPtr(ld.gstack[_trie_state_cell(ld, fr, 0)])], p)
    w = ld.gstack[p]
    isFunctor(w) && return (DU_WORD, w, p)          # past `+(Key)`: the key's functor word
    return _deref_loc(ld, p)
end

# PORT: pl-vmi.c TrieSaveState as _trie_save_state!
# DIVERGES: `(void*)BFR > (void*)FR` compares the records' positions; `consTermRef(BFR)` is the choice point's position.
"Trail TrieTermP, TrieArgStackP and TrieSavedP once per choice point younger than the trie frame `fr` (pl-vmi.c `TrieSaveState`)."
Base.@constprop :none function _trie_save_state!(
    ld::PL_local_data, @nospecialize(fr::Int)
)::Nothing
    b = ld.BFR
    if b != 0 && ld.choices[b].base > ld.frames[fr].base
        id = consInt(ld.choices[b].base)            # consInt(consTermRef(BFR))
        s = _trie_state_cell(ld, fr, 3)
        if ld.gstack[s] != id
            TrailAssignment!(ld, _trie_state_cell(ld, fr, 0))   # TrailAssignment(TrieTermP)
            TrailAssignment!(ld, _trie_state_cell(ld, fr, 2))   # TrailAssignment(TrieArgStackP)
            TrailAssignment!(ld, s)                 # TrailAssignment(TrieSavedP)
            ld.gstack[s] = id
        end
    end
    return nothing
end

# PORT: pl-vmi.c TrieNextArg as _trie_next_arg!
"Step the TrieOffset word of the trie frame `fr` to the next argument (pl-vmi.c `TrieNextArg`)."
@inline Base.@constprop :none function _trie_next_arg!(
    ld::PL_local_data, @nospecialize(fr::Int)
)::Nothing
    o = _trie_state_cell(ld, fr, 1)
    ld.gstack[o] = consInt(Int(valInt(ld.gstack[o])) + 1)  # *TrieOffset = consInt(valInt(*TrieOffset)+1)
    return nothing
end

# ORIGINAL (TR4): pl-vmi.c's `FUNCTOR_targp3`, the functor word of `'$targp'/3` in the engine's table (as `_functor_att3`).
"The functor word of `'\$targp'/3` (pl-vmi.c `FUNCTOR_targp3`)."
@inline _functor_targp3(ld::PL_local_data{T}) where {T} =
    lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, Symbol("\$targp"))), 3)

# ORIGINAL (TR4): pl-vmi.c's `FUNCTOR_plus1` / `FUNCTOR_plus2`, the functor word of `+/n` in the engine's table.
"The functor word of `+/n` (pl-vmi.c `FUNCTOR_plus1`, `FUNCTOR_plus2`)."
@inline _functor_plus(ld::PL_local_data{T}, n::Int) where {T} =
    lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :+)), n)

# PORT: pl-vmi.c TriePushArgP as _trie_push_argp!
# DIVERGES: the four cells from `allocGlobalCells!` (`gTop += 4`); no `gMax` assert (the stacks grow on demand).
"Push TrieTermP, TrieOffset and TrieArgStackP of the trie frame `fr` as a `'\$targp'/3` cell (pl-vmi.c `TriePushArgP`)."
Base.@constprop :none function _trie_push_argp!(
    ld::PL_local_data, @nospecialize(fr::Int)
)::Nothing
    t = _trie_state_cell(ld, fr, 0)
    @assert _is_gcompound(ld.gstack[t]) "TriePushArgP: TrieTermP is no compound"   # assert(isTerm(*TrieTermP))
    _trie_save_state!(ld, fr)
    a = allocGlobalCells!(ld, 4)                    # _astack = gTop; gTop += 4
    ld.gstack[a] = _functor_targp3(ld)              # _astack[0] = FUNCTOR_targp3
    ld.gstack[a + 1] = ld.gstack[t]                 # _astack[1] = *TrieTermP
    ld.gstack[a + 2] = ld.gstack[_trie_state_cell(ld, fr, 1)]   # _astack[2] = *TrieOffset
    s = _trie_state_cell(ld, fr, 2)
    ld.gstack[a + 3] = ld.gstack[s]                 # _astack[3] = *TrieArgStackP
    gen_assign(ld, s, consPtr(a, TAG_COMPOUND | STG_GLOBAL))    # *TrieArgStackP = consCompound(_astack)
    return nothing
end

# PORT: pl-vmi.c TriePopArgP as _trie_pop_argp!
"Pop TrieTermP, TrieOffset and TrieArgStackP of the trie frame `fr` from its `'\$targp'/3` cell (pl-vmi.c `TriePopArgP`)."
Base.@constprop :none function _trie_pop_argp!(
    ld::PL_local_data, @nospecialize(fr::Int)
)::Nothing
    s = _trie_state_cell(ld, fr, 2)
    a = valPtr(ld.gstack[s])                        # _astack = valPtr(*TrieArgStackP)
    @assert ld.gstack[a] == _functor_targp3(ld) "TriePopArgP: no '\$targp'/3 cell"
    gen_assign(ld, _trie_state_cell(ld, fr, 0), ld.gstack[a + 1])  # *TrieTermP = _astack[1]
    ld.gstack[_trie_state_cell(ld, fr, 1)] = ld.gstack[a + 2]  # *TrieOffset = _astack[2]
    gen_assign(ld, s, ld.gstack[a + 3])             # *TrieArgStackP = _astack[3]
    return nothing
end

# PORT: pl-vmi.c UnwindTrieArgP as _trie_unwind_argp!
"Unwind the `'\$targp'/3` stack of the trie frame `fr` to the outer term (pl-vmi.c `UnwindTrieArgP`)."
Base.@constprop :none function _trie_unwind_argp!(
    ld::PL_local_data, @nospecialize(fr::Int)
)::Nothing
    s = _trie_state_cell(ld, fr, 2)
    if ld.gstack[s] != ld.atom_nil_w                # if ( *TrieArgStackP != ATOM_nil )
        _trie_save_state!(ld, fr)
        as = valPtr(ld.gstack[s])
        targp = _functor_targp3(ld)
        @assert ld.gstack[as] == targp "UnwindTrieArgP: no '\$targp'/3 cell"
        while ld.gstack[as + 3] != ld.atom_nil_w    # while ( _as[3] != ATOM_nil )
            @assert ld.gstack[as] == targp "UnwindTrieArgP: no '\$targp'/3 cell"
            as = valPtr(ld.gstack[as + 3])
        end
        gen_assign(ld, _trie_state_cell(ld, fr, 0), ld.gstack[as + 1])     # *TrieTermP = _as[1]
        ld.gstack[s] = ld.atom_nil_w                # *TrieArgStackP = ATOM_nil
    end
    return nothing
end

# PORT: pl-vmi.c TRIE_TRY as _trie_try!
# DIVERGES: the choice point's `value.pc` is an index into the clause's code (as `C_OR`'s); `skip` is read by the caller.
"Create the CHP_JUMP choice point of a T_TRY_* instruction of the trie frame `fr`, resuming at `pc` (pl-vmi.c `TRIE_TRY`)."
Base.@constprop :none function _trie_try!(
    ld::PL_local_data, @nospecialize(fr::Int), @nospecialize(pc::Int)
)::Nothing
    ch = newChoice(ld, CHP_JUMP, fr)                # ch = newChoice(CHP_JUMP, FR)
    setJumpChoice!(ld, ch, pc)                      # ch->value.jump.pc = PC+skip
    ld.choices[ch].trie_offset = ld.gstack[_trie_state_cell(ld, fr, 1)]    # ch->value.jump.trie_offset = *TrieOffset
    return nothing
end

# ORIGINAL (TR4, S13TRIECAS): upstream's `clause_clref(dbref)` returns the `ClauseRef` in the blob; the kernel's returns the clause.
# `compile_trie` keeps the reference `assertDefinition!` gave (`trie.clause_cref`, audit D-0487 item 2). It is a second field beside the
# word `trie.clause`, which alone is published: it is used only when it is of the clause that `dbref` names, else (another
# thread has discarded or replaced the clause, or has not stored its reference yet) the answer is a reference of its own.
"The clause reference of the clause atom word `dbref` read from `tr.clause`, or `nothing` when it names no clause (0, `fail`)."
function _trie_clause_cref(
    gd::PL_global_data{T}, tr::trie{T}, dbref::word
)::Union{Nothing, ClauseRef{T}} where {T}
    dbref == 0 && return nothing
    cl = clause_of_word(gd, dbref)
    cl === nothing && return nothing
    cref = tr.clause_cref
    cref !== nothing && cref.clause === cl && return cref
    return ClauseRef{T}(nothing, word(0), cl, nothing)
end

# PORT: pl-wam.c existingChoice
# DIVERGES: takes the choice point's local-stack POSITION `off` (upstream's `(Choice)((Word)lBase+off)`,
# as `PL_unify_choice` gives it, src/pl-trace.jl) and returns the index of the record at that position
# on the chain from `BFR`, 0 for upstream's false; `(Choice)` comparisons are the records' `base`. The
# type test `0 <= type <= CHP_DEBUG` holds for every record (`choice_type`), so it is not repeated. (AV9:
# `$attvars_after_choicepoint/2`.)
"The choice point at local-stack position `off` if it is live (on the chain from `BFR`), else 0 (pl-wam.c)."
function existingChoice(ld::PL_local_data{T}, off::Int)::Int where {T}
    0 <= off < ld.lTop || return 0                  # onStack(local, ch)
    ch2 = ld.BFR                                    # for(ch2 = BFR; ch2 > ch; ch2 = ch2->parent)
    while ch2 != 0 && ld.choices[ch2].base > off
        ch2 = ld.choices[ch2].parent
    end
    ch2 != 0 && ld.choices[ch2].base == off || return 0     # if ( ch2 == ch )
    fr = ld.choices[ch2].frame                      # onStack(local, ch->frame)
    fr != 0 && 0 <= ld.frames[fr].base < ld.lTop || return 0
    return ch2
end

# PORT: pl-wam.c existingFrame
# (pl-wam.c:2655 at the pin 18168e62; unchanged at af9e2e7e)
# DIVERGES: takes the frame's local-stack POSITION `off` (upstream's `(LocalFrame)((Word)lBase+i)`, as `PL_unify_frame` gives it,
# src/pl-trace.jl) and returns the index of the record at that position, 0 for upstream's false; `onStack(local, fr)` is "a live
# record has this position" (`off < lTop`, found by `base`: the pool is ordered by `base`), and for each parent of the walk "a live
# record (index `<= nframes`) whose `base` lies below `lTop`", as `existingChoice` tests `ch->frame`. The parent walk is upstream's; a top
# frame is checked against its query record (`queryOfFrame`'s arithmetic, without its error: no record is false) and
# `qf->magic == QID_MAGIC`.
"The frame at local-stack position `off` if it is a live frame of a live query, else 0 (pl-wam.c)."
function existingFrame(ld::PL_local_data{T}, off::Int)::Int where {T}
    0 <= off < ld.lTop || return 0                  # onStack(local, fr)
    start = 0
    for i in ld.nframes:-1:1                        # the pool is ordered by `base`
        b = ld.frames[i].base
        b == off && (start=i; break)
        b < off && return 0
    end
    start == 0 && return 0
    fr = start
    while true                                      # for(;;)
        1 <= fr <= ld.nframes || return 0           # onStack(local, fr), for every frame of the walk
        f = ld.frames[fr]
        0 <= f.base < ld.lTop || return 0
        isFrame(f) || return 0                      # !isFrame(fr)
        if f.parent != 0                            # if ( fr->parent )
            fr = f.parent
        else
            qb = f.base - QF_TOP_FRAME              # QueryFrame qf = queryOfFrame(fr)
            for i in ld.nqueries:-1:1
                if ld.queries[i].base == qb
                    return ld.queries[i].magic == QID_MAGIC ? start : 0   # qf->magic == QID_MAGIC
                end
            end
            return 0
        end
    end
end

# ── the overwrite points: never below the newest choice point ───────────────────────────────────
# ORIGINAL (L1e e1's assertion; audit D-0029, narrowed in D-0031): a slot has ONE side entry and
# nothing restores a slot word, so no VM writer may OVERWRITE a slot still live below a choice point
# (test_slot_words.jl, the review of 2026-10-15). Asserted where a frame's ARGUMENT slots are written
# over: last-call reuse (`I_DEPART`; `L_NOLCO`, whose L_* instructions then write the arguments into
# the frame itself — not in the review's list, found by its second reuse test) and the next frame of a call — `normal_call`, and
# `i_metacall_common` (call/N, and through it catch/3, setup_call_cleanup/3, findall/3), whose
# `\$dcall1` path does not pass `normal_call`. The body's argument writers (B_*) fill the region the
# next frame takes at `lTop`, so `normal_call`'s check covers them. NOT asserted, with the reason:
# * the first-variable writers (H_FIRSTVAR, B_FIRSTVAR, B_ARGFIRSTVAR, B_UNIFY_FIRSTVAR, C_VAR/C_VAR_N,
#   the A_* results) and a retried clause's variable slots — legal into a frame older than the
#   newest choice point (C_VAR's invariant: such a slot is written again before it is read after
#   backtracking);
# * the FLI's writers (PL_put_*, `new_term_ref`) — e1's own rule (`_slot_older_than_fli`);
# * the exception references (`_reset_exception_slot!`) — permanent cells below every frame.
"Assert that the frame at position `pos`, whose argument slots `site` writes over, is not below the newest choice point."
@inline function _assert_frame_above_choice(
    ld::PL_local_data, pos::Int, site::Symbol
)::Nothing
    b = ld.BFR
    @assert b == 0 || ld.choices[b].base <= pos "$site: a frame's slots written over below the newest choice point (frame $pos < choice $(ld.choices[b].base))"
    return nothing
end

# ── yield debug ──────────────────────────────────────────────────────────────────────────────────
# PORT: pl-wam.c YIELD_TERM_FOREIGN
"`yield_term` of a query frame that yielded in `PL_yield_address()` (pl-wam.c: `(term_t)-1`)."
const YIELD_TERM_FOREIGN = -1
# PORT: pl-wam.c YIELD_TERM_DEBUG
"`yield_term` of a query frame that yielded for the debugger (pl-wam.c: `(term_t)-2`)."
const YIELD_TERM_DEBUG = -2

# PORT: pl-wam.c debug_yield
# DIVERGES: `ld` is an argument; `qf->yield.wstate` and `qf->yield.term` are the pool record's `yield_wstate` and `yield_term`, and
# `LD->trace.yield.port` is `ld.trace_yield_port` (SMALLGAP5). `saveWakeup` returns `nothing` where upstream's returns false (no
# space for the foreign frame); upstream ignores that result and keeps `state.fid` 0 with the flags 0 and `outofstack` set, which is
# the state built here. Its callers are the arms `PL_TRACE_ACTION_YIELD` of the debugger's helpers in the run loop (S13YLD).
"Set the state of the debugger aside for a yield at `port`; the status `PL_next_solution` returns (pl-wam.c)."
function debug_yield(ld::PL_local_data{T}, port::Integer)::Int where {T}
    qf = ld.queries[ld.query]                       # QueryFrame qf = LD->query

    ld.trace_yield_port = Int(port)                 # LD->trace.yield.port = port (a `short`: the port masks are `UInt16`)
    st = saveWakeup(ld, true)                       # saveWakeup(&qf->yield.wstate, true)
    qf.yield_wstate =
        st === nothing ? wakeup_state(0, _stack_code(ld.outofstack), UInt32(0)) : st
    qf.yield_term = YIELD_TERM_DEBUG                # qf->yield.term = YIELD_TERM_DEBUG

    return PL_S_YIELD_DEBUG
end

# ── last-call arguments ─────────────────────────────────────────────────────────────────────────
# PORT: pl-wam.c copyFrameArguments
# DIVERGES: the frames are given by their base positions: upstream's caller passes `lTop` cast to a
# frame as `from` (vmi:2100). The long comment above upstream's body describes a reference fix-up
# pass the body no longer has; the copy is a plain forward copy, safe because `to` is below `from`.
"Copy the `argc` arguments of the frame at `from` into the frame at `to` (pl-wam.c)."
function copyFrameArguments(
    ld::PL_local_data{T}, from::Int, to::Int, argc::Int
)::Nothing where {T}
    if argc == 0
        return nothing
    end

    ARGS = argFrameP(from, 0)
    ARGE = ARGS + argc
    ARGD = argFrameP(to, 0)
    while ARGS < ARGE                           # now copy them
        _slot_copy!(ld, ARGD + 1, ARGS + 1)          # *ARGD++ = *ARGS++ (words, L1b C6a)
        ARGD += 1
        ARGS += 1
    end
    return nothing
end

# ── foreign frames ──────────────────────────────────────────────────────────────────────────────
# PORT: pl-wam.c open_foreign_frame
# DIVERGES: `FLI_SET_VALID` and the `CHK_SECURE` assertion are `O_DEBUG` only.
"Open a foreign frame at `lTop`; its handle (pl-wam.c)."
function open_foreign_frame(ld::PL_local_data{T})::Int where {T}
    fr = pushFliFrame!(ld, ld.lTop)             # FliFrame fr = (FliFrame) lTop;
    f = ld.fliframes[fr]

    @assert f.base + SIZEOF_FLIFRAME <= ld.lMax "open_foreign_frame: past lMax"
    ld.lTop = f.base + SIZEOF_FLIFRAME          # lTop = (LocalFrame)(fr+1);
    f.size = 0
    f.no_free_before = -1                       # (size_t)-1
    f.mark = Mark(ld)
    f.parent = ld.fli_context
    ld.fli_context = fr

    return f.base                               # consTermRef(fr)
end

# PORT: pl-wam.c vmi_fopen
# DIVERGES: `FLI_SET_VALID` is `O_DEBUG` only, and so is the assertion of 18437a273 (V11.0.4:src/pl-wam.c:588: room for ten
# term references).
"Open the foreign frame of a deterministic foreign call of `def` in frame `fr` (pl-wam.c `vmi_fopen`)."
function vmi_fopen(ld::PL_local_data{T}, fr::Int, def::Definition{T})::Nothing where {T}
    p = argFrameP(ld.frames[fr].base, def.arity)        # ffr = (FliFrame)argFrameP(fr, arity)
    if ld.debugstatus_debugging                         # if ( debugstatus.debugging )
        setLTop!(ld, p)                                 # lTop = (LocalFrame)argFrameP(fr, def->functor->arity)
        newChoice(ld, CHP_DEBUG, fr)                    # BFR = newChoice(CHP_DEBUG, fr)
        p = ld.lTop                                     # ffr = (FliFrame)lTop
    end
    ffr = pushFliFrame!(ld, p)
    setLTop!(ld, p + SIZEOF_FLIFRAME)                   # lTop = (LocalFrame)(ffr+1)
    f = ld.fliframes[ffr]
    f.size = 0
    f.mark = NoMark()                                   # NoMark(ffr->mark)
    f.parent = ld.fli_context
    ld.fli_context = ffr
    return nothing
end

# PORT: pl-wam.c error_foreign_return_code
# DIVERGES: one foreign frame — upstream opens one, overwrites its handle with a second, and closes
# only the second (pl-wam.c:582-584); the first is no position anyone reads.
"A foreign predicate returned neither true nor false: raise `domain_error(foreign_return_value, Rc)` (pl-wam.c)."
function error_foreign_return_code(ld::PL_local_data{T}, rc::foreign_t)::Nothing where {T}
    fid = PL_open_foreign_frame(ld)
    if fid != 0
        ex = PL_new_term_ref(ld)
        ex != 0 && PL_put_intptr(ld, ex, reinterpret(Int, rc)) &&
            PL_error(ld, ERR_DOMAIN, mk_sym(T, :foreign_return_value), ex)
        PL_close_foreign_frame(ld, fid)
    end
    return nothing
end

# PORT: pl-wam.c PL_close_foreign_frame
# DIVERGES: a handle that names no open foreign frame is refused (`fliFrameOfFid`), where upstream
# checks only `!id` (`FLI_VALID` is `O_DEBUG` only). `FLI_SET_CLOSED` is `O_DEBUG` only.
# Upstream's `API_STUB` wrapper (pl-wam.c:407) of the same name is the C API's no-LD entry, not a separate function here.
"Close foreign frame `id`, keeping its bindings (pl-wam.c)."
function PL_close_foreign_frame(ld::PL_local_data{T}, id::Int)::Nothing where {T}
    fr = id == 0 ? 0 : fliFrameOfFid(ld, id)

    if fr == 0
        sysError_noreturn(ld, "PL_close_foreign_frame(): illegal frame: $id")
    end
    f = ld.fliframes[fr]
    DiscardMark(ld, f.mark)
    ld.fli_context = f.parent
    lowerLTop!(ld, f.base)                      # lTop = (LocalFrame) fr;
    return nothing
end

# PORT: pl-wam.c PL_open_foreign_frame
# DIVERGES: the room is in positions.
# Upstream's `API_STUB` wrapper (pl-wam.c:366) of the same name is the C API's no-LD entry, not a separate function here.
"Open a foreign frame with room for `MINFOREIGNSIZE` references; its handle, or 0 (pl-wam.c)."
function PL_open_foreign_frame(ld::PL_local_data{T})::Int where {T}
    lneeded = SIZEOF_FLIFRAME + MINFOREIGNSIZE

    if ld.atoms_gc_active                               # if ( LD->atoms.gc_active )
        return 0
    end
    if !ensureLocalSpace(ld, lneeded)
        return 0
    end

    return open_foreign_frame(ld)
end

# PORT: pl-wam.c PL_open_signal_foreign_frame
# (pl-wam.c:372-404 at the pin 18168e629eab; its caller is pl-setup.c:544 `dispatch_signal`, which saves `lTop` before and
# restores it after, pl-setup.c:525/617)
# DIVERGES: the sizes are positions, where upstream's are bytes: `sizeof(struct localFrame)` is `SIZEOF_LOCALFRAME`,
# `MAXARITY*sizeof(word)` is `MAXARITY`. `FLI_SET_VALID` is `O_DEBUG` only. `no_free_before` keeps the record's old value, as
# upstream leaves the word as it was (its two writers in src/ set it, `open_foreign_frame` and the run loop).
"Open a foreign frame to handle a signal, `MAXARITY` positions above `lTop` unless `sync`; its handle, or 0 without room (pl-wam.c)."
function PL_open_signal_foreign_frame(ld::PL_local_data{T}, sync::Bool)::Int where {T}
    minspace = SIZEOF_LOCALFRAME + MINFOREIGNSIZE  # sizeof(struct localFrame) + MINFOREIGNSIZE*sizeof(word)
    margin = sync ? 0 : MAXARITY                    # sync ? 0 : MAXARITY*sizeof(word)

    if !hasLocalSpace(ld, minspace + margin)
        if sync
            if growLocalSpace(ld, minspace, ALLOW_SHIFT) != BOOLEX_TRUE  # (rc=growLocalSpace(...)) != true
                return 0
            end
        else
            return 0
        end
    end

    fr = pushFliFrame!(ld, ld.lTop + margin)       # fr = addPointer(lTop, margin);
    f = ld.fliframes[fr]
    f.size = 0
    f.mark = Mark(ld)                               # Mark(fr->mark);
    f.parent = ld.fli_context
    ld.lTop = f.base + SIZEOF_FLIFRAME              # lTop = (LocalFrame)(fr+1);
    ld.fli_context = fr

    return f.base                                   # consTermRef(fr)
end

# PORT: pl-wam.c PL_rewind_foreign_frame
# DIVERGES: the frame is found by its handle (`fliFrameOfFid`), which must name an open one.
"Undo foreign frame `id`'s bindings and drop its references; the frame stays open (pl-wam.c)."
function PL_rewind_foreign_frame(ld::PL_local_data{T}, id::Int)::Nothing where {T}
    fr = fliFrameOfFid(ld, id)
    @assert fr != 0 "PL_rewind_foreign_frame(): illegal frame: $id"
    f = ld.fliframes[fr]

    ld.fli_context = fr
    Undo!(ld, f.mark)
    lowerLTop!(ld, f.base + SIZEOF_FLIFRAME)    # lTop = addPointer(fr, sizeof(struct fliFrame));
    f.size = 0
    return nothing
end

# PORT: pl-wam.c foreignWakeup
# DIVERGES: the database is the running query's (`_query_gd`); `*valTermRef(LD->attvar.head)` is the
# head's PERMANENT cell (`_attvar_head_cell`, see `registerWakeup`), `setVar` writes 0 there and in the
# tail's; `PROCEDURE_dwakeup1` is `gd.procedures_dwakeup1` (boot/attvar.pl's, loaded at the boot). Since AV4; until then its
# callers refused a pending wakeup (a `NotPortedError` naming AV4, AV3's stand-in).
"""
    foreignWakeup(ld, ex) -> Bool

Run the pending wakeup goals (`'\$wakeup'/1` on the wakeup list) from a foreign predicate, in a query of
their own whose choice points are cut; true when none is pending or they succeed, false when they fail
or raise — then `ex` gets the exception (pl-wam.c). Its callers are implicit cuts: `can_unify` (\\=/2) and
`findCatcher` (catch/3's catcher).
"""
function foreignWakeup(ld::PL_local_data{T}, ex::term_t)::Bool where {T}
    if ((@atomic :monotonic ld.alerted) & ALERT_WAKEUP) != 0   # if ( unlikely(LD->alerted & ALERT_WAKEUP) )
        @atomic :monotonic ld.alerted = (@atomic :monotonic ld.alerted) & ~ALERT_WAKEUP   #   LD->alerted &= ~ALERT_WAKEUP
        h = _attvar_head_cell(ld)
        if ld.gstack[h] != 0                                #   if ( *valTermRef(LD->attvar.head) )
            fid = PL_open_foreign_frame(ld)
            if fid != 0
                gd = _query_gd(ld)
                a0 = PL_new_term_ref(ld)
                rval = false
                PL_put_term(ld, a0, ld.attvar_head)         # PL_put_term(a0, LD->attvar.head)
                qid = PL_open_query(
                    gd, ld, nothing, PL_Q_CATCH_EXCEPTION, gd.procedures_dwakeup1, a0
                )
                if qid != 0
                    ld.gstack[h] = word(0)                  # setVar(*valTermRef(LD->attvar.head))
                    ld.gstack[h + 1] = word(0)              # setVar(*valTermRef(LD->attvar.tail))
                    rval = PL_next_solution(gd, ld, qid) != 0
                    if !rval
                        t = PL_exception(ld, qid)
                        t != 0 && PL_put_term(ld, ex, t)
                    end
                    PL_cut_query(ld, qid)
                end
                PL_close_foreign_frame(ld, fid)
                return rval
            end
            PL_put_term(ld, ex, ld.exception_term)
            return false
        end
    end
    return true
end

# PORT: pl-wam.c findCatcher
# DIVERGES: at the pin cbf4e189 plus upstream's fix 7b9d8ba (the marker line is port_check's strict form).
# Frames and choice points are records found by index, compared by POSITION (`fr <= ch`: the frame lies
# below the newest choice point — it is not catch/3's call port); the result is the catching frame's index
# (0: none) where upstream returns a term reference to it, which GC can move. Since AV4 the catcher's wakeup
# runs (`foreignWakeup`, `ex2`; AV3 refused a pending one). Upstream 7b9d8ba ("exception with two attributed
# catchers whose wakeup fails"): each catcher is tried in a foreign frame of its own (`cfid`), discarded on
# failure, with its own `ex2`; and the choice point is kept as a term reference (`chref`) because the wakeup
# may shift the local stack. Here a choice point is an index whose `base` no stack shift moves: `chpos` is
# read once, where upstream re-reads `valTermRef(chref)`.
"""
    findCatcher(gd, ld, fr, ch, ex0) -> frame index, or 0

The frame running catch/3, from `fr` upward, that has not caught yet (`FR_CAUGHT`: a ball from its
recover goal passes on) and whose catcher unifies with the ball `ex0` references; it is marked
`FR_CAUGHT`. The search runs with NO exception pending (`saveWakeup`), so an error the catcher's
unification raises is raised — and is the ball from there on; each catcher is tried in a foreign frame
of its own, discarded when it does not catch; the bindings of the catching unification are undone when
the search ends (`restoreWakeup`; `b_throw_resume` unifies again) (pl-wam.c).
"""
function findCatcher(
    gd::PL_global_data{T}, ld::PL_local_data{T}, fr::Int, ch::Int, ex0::Int
)::Int where {T}
    catch3 = gd.procedures_catch3.definition
    ex = PL_copy_term_ref(ld, ex0)
    chpos = ch == 0 ? typemax(Int) : ld.choices[ch].base   # term_t chref = consTermRef(ch)
    wstate = saveWakeup(ld, false)
    if wstate === nothing
        ld.outofstack = :local                          # LD->outofstack = (Stack)&LD->stacks.local
        outOfStack!(ld, STACK_OVERFLOW_THROW, :local)   # throws: see outOfStack!
        return 0                                        # assert(0)
    end
    while fr != 0
        f = ld.frames[fr]
        if f.predicate === catch3 &&
            (f.flags & FR_CAUGHT) == 0 &&               # not thrown from recover
            f.base <= chpos                              # not call-port of catch/3
            ex2 = 0                                      # term_t ..., ex2 = 0
            cfid = PL_open_foreign_frame(ld)
            if cfid == 0
                ld.outofstack = :local                  # LD->outofstack = (Stack)&LD->stacks.local
                outOfStack!(ld, STACK_OVERFLOW_THROW, :local)   # throws: see outOfStack!
                return 0                                # assert(0)
            end
            f = ld.frames[fr]                            # fr = (LocalFrame)valTermRef(tref)
            catcher = argFrameP(f.base, 1)               # consTermRef(argFrameP(fr, 1))
            rc = PL_unify(ld, catcher, ex)
            if rc
                ex2 = PL_new_term_ref(ld)
                rc = foreignWakeup(ld, ex2)
            end
            f = ld.frames[fr]                            # fr = (LocalFrame)valTermRef(tref)
            if rc
                PL_close_foreign_frame(ld, cfid)
                restoreWakeup(ld, wstate)
                PL_put_term(ld, ld.exception_term, ex)
                f.flags |= FR_CAUGHT
                return fr
            elseif ex2 != 0 && !PL_is_variable(ld, ex2) # Exception from foreignWakeup()
                PL_raise_exception(ld, ex2)
                PL_put_term(ld, ex, ld.exception_term)
            elseif ld.exception_term != 0               # Exception from PL_unify()
                PL_put_term(ld, ex, ld.exception_term)
            end
            PL_discard_foreign_frame(ld, cfid)
            f = ld.frames[fr]                            # fr = (LocalFrame)valTermRef(tref)
        end
        fr = f.parent
    end
    restoreWakeup(ld, wstate)
    PL_put_term(ld, ld.exception_term, ex)
    return 0
end

# PORT: pl-wam.c findStartChoice
# (pl-wam.c:2028-2044 at the pin 18168e629eab, the `O_DEBUGGER` one; its callers are the debugger's arms of pl-vmi.c (:399,
# :5120, :5127, :7170), which come with the debugger step)
# DIVERGES: frames and choice points are indices, compared by position (`base`), as `in_continuation`; 0 is upstream's NULL,
# and a NULL parent ends the walk (upstream's `(void *)NULL > (void *)fr` is false).
"The choice point of `ch`'s chain that frame `fr` created at its start, within the same query; 0 if none (pl-wam.c)."
function findStartChoice(ld::PL_local_data{T}, fr::Int, ch::Int)::Int where {T}
    frbase = ld.frames[fr].base
    while ch != 0 && ld.choices[ch].base > frbase   # for( ; (void *)ch > (void *)fr; ch = ch->parent )
        c = ld.choices[ch]
        if c.frame == fr
            if c.type == CHP_JUMP                   # case CHP_JUMP:
                if ((ld.frames[fr].predicate::Definition{T}).flags & P_FOREIGN) == 0  # if ( isoff(fr->predicate, P_FOREIGN) )
                    ch = c.parent                   #   continue;
                    continue
                end
            end
            return ch                               # default: return ch;
        end
        ch = c.parent
    end

    return 0
end

# PORT: pl-wam.c findCatchExit
# DIVERGES: the code position (an index into catch/3's clause) where upstream caches the address in
# `GD->exceptions.catch_exit_address`.
"The position of catch/3's `I_EXIT`, the recover goal's return address: its clause's last code (pl-wam.c)."
function findCatchExit(gd::PL_global_data{T})::Code{T} where {T}
    cl =
        (gd.procedures_catch3.definition.impl_clauses.first_clause::ClauseRef{T}).clause::Clause{
            T
        }
    n = length(cl.codes)
    @assert cl.codes[n] == I_EXIT
    return Code{T}(cl.codes, cl.literals, n)
end

# PORT: pl-wam.c PL_discard_foreign_frame
# DIVERGES: the frame is found by its handle (`fliFrameOfFid`), which must name an open one.
"Undo foreign frame `id`'s bindings and close it (pl-wam.c)."
function PL_discard_foreign_frame(ld::PL_local_data{T}, id::Int)::Nothing where {T}
    fr = fliFrameOfFid(ld, id)
    @assert fr != 0 "PL_discard_foreign_frame(): illegal frame: $id"
    f = ld.fliframes[fr]

    ld.fli_context = f.parent
    Undo!(ld, f.mark)
    DiscardMark(ld, f.mark)
    lowerLTop!(ld, f.base)                      # lTop = (LocalFrame) fr;
    return nothing
end

# ── frames: leaving, discarding, finding the parent ──────────────────────────────────────────────
# PORT: pl-wam.c unify_mode
"The VM's unification mode (pl-wam.c): reading the caller's terms, or writing a new one."
@enum unify_mode::UInt8 begin
    uread = 0                       # Unification in read-mode
    uwrite                          # Unification in write mode
end

# PORT: pl-wam.c finished
"Why a frame is finished (pl-wam.c `enum finished`), as `frameFinished` and the discards report it."
@enum finished::UInt8 begin
    FINISH_EXIT = 0                 # keep consistent with reason_decls[]
    FINISH_FAIL
    FINISH_CUT
    FINISH_EXITCLEANUP
    FINISH_EXTERNAL_EXCEPT_UNDO
    FINISH_EXTERNAL_EXCEPT
    FINISH_EXCEPT
end

# PORT: pl-wam.c determinism_error
# DIVERGES: `bfr` is a choice point's index (0: none) and the age test compares positions; the flag
# is read through `determinism_error_flag`, as a symbol; `found` and the declaration are symbols.
"""
    determinism_error(ld, fr, bfr, found) -> Bool

Frame `fr`, which must be deterministic — a `\$/0` guard, in it or in a caller, or the `det`
property — `found` otherwise: `:nondet` (it exits with choice point `bfr` left) or `:fail`
(pl-wam.c). Under the flag `determinism_error`: `error` raises
`determinism_error(PI, det, Found, Decl)` and returns false; `warning` reports it and returns true;
`silent` returns true. A `:nondet` whose `bfr` is older than the frame is no error: true.
"""
function determinism_error(
    ld::PL_local_data{T}, fr::Int, bfr::Int, found::Symbol
)::Bool where {T}
    rc = false
    if found === :nondet
        while bfr != 0 && ld.choices[bfr].type == CHP_DEBUG
            bfr = ld.choices[bfr].parent
        end
        if bfr == 0 || ld.choices[bfr].base < ld.frames[fr].base   # (void*)bfr < (void*)fr
            return true
        end
    end

    a = determinism_error_flag(ld)                  # PL_current_prolog_flag(ATOM_determinism_error, PL_ATOM, &a)
    a === :silent && return true

    fid = PL_open_foreign_frame(ld)
    if fid != 0
        f = ld.frames[fr]
        def = f.predicate::Definition{T}
        if (f.flags & FR_DETGUARD) != 0
            if (f.flags & FR_DETGUARD_SET) != 0
                decl = :guard
            else
                decl = :guard_in_caller
                fr2 = f.parent
                while fr2 != 0
                    if (ld.frames[fr2].flags & FR_DETGUARD_SET) != 0
                        def = ld.frames[fr2].predicate::Definition{T}
                        break
                    end
                    fr2 = ld.frames[fr2].parent
                end
            end
        else
            decl = :property
            if (def.flags & P_DET) == 0
                fr2 = f.parent
                while fr2 != 0
                    def2 = ld.frames[fr2].predicate::Definition{T}
                    if (def2.flags & P_DET) != 0
                        def = def2
                        break
                    end
                    fr2 = ld.frames[fr2].parent
                end
            end
        end

        if a === :warning
            gd = _query_gd(ld)
            pi = PL_new_term_ref(ld)
            rc =
                unify_definition(
                    gd, ld, MODULE_user(gd), pi, def, 0, GP_NAMEARITY | GP_HIDESYSTEM
                ) && printMessage(                      # PL_FUNCTOR, FUNCTOR_error2,
                    ld, :warning,                       #   PL_FUNCTOR, FUNCTOR_determinism_error4,
                    _message_term(                      #     PL_TERM, pi, PL_ATOM ×3,
                        ld, :error,                     #   PL_VARIABLE
                        _message_term(
                            ld, :determinism_error, pi, _err_atom(ld, mk_sym(T, :det)),
                            _err_atom(ld, mk_sym(T, found)), _err_atom(ld, mk_sym(T, decl))
                        ),
                        PL_new_term_ref(ld)
                    )
                )
        else
            rc = PL_error(
                ld, ERR_DETERMINISM, def, mk_sym(T, :det), mk_sym(T, found), mk_sym(T, decl)
            )
        end

        PL_close_foreign_frame(ld, fid)
    end

    return rc
end

# PORT: pl-wam.c ssu_or_det_failed
# (since SSU2 its `FR_SSU_DET` branch: the goal built by `put_frame_goal`, src/pl-trace.jl)
"""
    ssu_or_det_failed(ld, fr) -> Bool

Frame `fr`, which must not fail, failed (pl-wam.c): an SSU frame (`FR_SSU_DET`: no clause matched,
or a `?=>` clause left it set) raises `existence_error(matching_rule, Goal)` with the frame's goal;
any other the determinism error (`determinism_error`). False when an error was raised.
"""
function ssu_or_det_failed(ld::PL_local_data{T}, fr::Int)::Bool where {T}
    if (ld.frames[fr].flags & FR_SSU_DET) == 0      # isoff(fr, FR_SSU_DET)
        return determinism_error(ld, fr, 0, :fail)
    end

    rc = false
    fid = PL_open_foreign_frame(ld)
    if fid != 0
        goal = PL_new_term_ref(ld)
        rc =
            goal != 0 && put_frame_goal(ld, goal, fr) &&
            PL_error(ld, ERR_EXISTENCE, mk_sym(T, :matching_rule), goal)
        PL_close_foreign_frame(ld, fid)
    end

    return rc
end

# PORT: pl-wam.c is_exception_finish
# DIVERGES: `reason_decls`' `is_exception` column, written as the set it marks.
"Whether `reason` finishes a frame because of an exception (pl-wam.c)."
is_exception_finish(reason::finished)::Bool =
    reason == FINISH_EXTERNAL_EXCEPT_UNDO || reason == FINISH_EXTERNAL_EXCEPT ||
    reason == FINISH_EXCEPT

# PORT: pl-wam.c leaveFrame
"Frame `fr` is left: it no longer runs a clause (pl-wam.c)."
function leaveFrame(ld::PL_local_data{T}, fr::Int)::Nothing where {T}
    ld.frames[fr].clause = nothing
    ld.frames[fr].fctx = UInt(0)                # (NF1: upstream's same word, see `localFrame`)
    # leaveDefinition(fr->predicate): (void)0 upstream (pl-incl.h:1348)
    return nothing
end

# Helpers for the VM instructions (pl-wam.c). They do the work; the instruction does the control transfer.
# PORT: pl-wam.c put_bound_var
# SYNC: 11.1.0 af9e2e7e
# DIVERGES: it moves WORDS to where `argp` points: into an argument slot (`_slot_link!`, L1b C6a), into a global cell (`_cell_link!`, L1c).
"""
Store the value of the variable at `voffset` of frame `fr` where `argp` points, for `B_VAR<N>` (pl-wam.c). False, writing nothing, if the
variable is unbound and must be globalised.
"""
@inline function put_bound_var(
    ld::PL_local_data{T}, fr::Int, voffset::Int, argp::argp_t{T}
)::Bool where {T}
    i = varFrameP(ld.frames[fr].base, voffset) + 1  # Word p = varFrameP(fr, voffset)
    isVar(ld.slots[i]) && return false              # if ( unlikely(isVar(*p)) )
    if argp.form == ARGP_SLOT                       # *argp = linkValI(p)
        _slot_link!(ld, argp.pos + 1, i)
    elseif argp.form == ARGP_GLOBAL
        _cell_link!(ld, argp.pos, i)
    else
        error("put_bound_var: read mode never writes into the caller's term")
    end
    return true
end

# PORT: pl-wam.c open_call_frame
# SYNC: 11.1.0 af9e2e7e
# DIVERGES: the foreign context is a word of its own (NF1: upstream's `clause` word, see `localFrame`), cleared with it.
"Fill the slots of the new frame `nfr` common to all calls; the caller makes `nfr` the current frame (pl-wam.c)."
@inline function open_call_frame(
    nfr::localFrame{T}, fr::Int, def::Definition{T}, pc::Code{T}
)::Nothing where {T}
    nfr.parent = fr
    setFramePredicate(nfr, def)                     # TBD
    nfr.programPointer = pc                         # save PC in child
    nfr.clause = nothing                            # for save atom-gc
    nfr.fctx = UInt(0)
    return nothing
end

# PORT: pl-wam.c unify_finished
# DIVERGES: the reason's atom is written out per reason (upstream's `reason_decls[]`).
# `PL_unify_term` with `PL_FUNCTOR, f, PL_TERM, exception_bin` is two steps on the cells (f3b-5b):
# the compound `f(Ball)` laid on the stack (`PL_cons_functor`, its argument a link to the bin's
# ball), then unified with the catcher (`PL_unify`) — where that fails, the compound is garbage
# above the frame's mark, as any failed unification's.
"""
Unify the term reference `catcher` with how a frame finished (pl-wam.c): `exception(Ball)` or
`external_exception(Ball)`, `fail`, `!` (a cut), or `exit` for the cleanup instruction's own exit. A plain
`FINISH_EXIT` fails: that exit is not reported.
"""
function unify_finished(
    ld::PL_local_data{T}, catcher::term_t, reason::finished
)::Bool where {T}
    if is_exception_finish(reason)
        f = reason == FINISH_EXCEPT ? :exception : :external_exception
        fd = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, f)), 1)
        t = PL_new_term_ref(ld)                            # (inside callCleanupHandler's frame)
        PL_cons_functor(ld, t, fd, ld.exception_bin)    # PL_FUNCTOR, f, PL_TERM, exception_bin
        return PL_unify(ld, catcher, t)                 # PL_unify_term(catcher, …)
    elseif reason == FINISH_EXIT
        return false
    else
        # reason_decls[]: ATOM_fail, ATOM_cut — whose text is `!` (src/ATOMS) — ATOM_exit
        name = if reason == FINISH_FAIL
            :fail
        elseif reason == FINISH_CUT
            :!
        else
            :exit
        end
        return PL_unify_atom(ld, catcher, mk_sym(T, name))   # PL_unify_atom(catcher, …name)
    end
end

# PORT: pl-wam.c call_internal_det_foreign
# DIVERGES: the function is the definition's dispatch index, called through `_fcall_va` (decision 5);
# the result is `(used, rc)` where upstream returns `used` and writes `*rc`; the context record is
# the current query's (`fndet_context`, pooled), its fields saved before the call and restored after,
# so a caller holding it — a built-in that ran this cleanup, a nested fast path — reads its own again
# (upstream: one on the C stack per call); a new one only outside any query. A new record per call
# was one of the two allocations per findall/3 sync-2 added (D-0140). The profiler test `!LD->profile.active` since VMID1
# (pl-wam.c:760-762 at swipl-devel 18168e629eab), the debugger test `!debugstatus.debugging` (pl-wam.c:763) since S13TRC1.
"""
    call_internal_det_foreign(gd, ld, proc, av) -> (used, rc)

Call an internal (`system`, `'\$'`-named) deterministic variadic foreign predicate `proc` on the
arguments `av` directly, without a query (pl-wam.c). It has no frame of its own, so an error it
raises takes its caller's frame as context — why the path is limited to internal predicates. `used`
is false when the fast path cannot be used; `rc` is the function's return value.
"""
function call_internal_det_foreign(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}, av::term_t
)::Tuple{Bool, foreign_t} where {T}
    def = proc.definition

    if (def.flags & P_FOREIGN) != 0 && (def.flags & P_VARARG) != 0 &&
        (def.flags & (P_NONDET | P_TRANSPARENT)) == 0 &&
        def.module_ == MODULE_system(gd).index &&
        def.impl_foreign_function != 0 &&
        sym_first_byte(def.name) == UInt8('$') &&    # stringAtom(def->functor->name)[0] == '$'
        ld.profile.active == PROF_INACTIVE &&           # !LD->profile.active (O_PROFILE; VMID1)
        !ld.debugstatus_debugging                   # !debugstatus.debugging
        ld.statistics.inferences += 1               # LD->statistics.inferences++ (Y1)
        if ld.query == 0
            ctx = foreign_context{T}(FRG_FIRST_CALL, UInt(0), def)
            return (true, _fcall_va(def.impl_foreign_function, ld, av, def.arity, ctx))
        end
        ctx = ld.queries[ld.query].fndet_context
        saved = (ctx.control, ctx.context, ctx.predicate)
        ctx.control = FRG_FIRST_CALL                # context.control = FRG_FIRST_CALL
        ctx.context = UInt(0)
        ctx.predicate = def                         # context.predicate = def
        rc = _fcall_va(def.impl_foreign_function, ld, av, def.arity, ctx)
        ctx.control, ctx.context, ctx.predicate = saved
        return (true, rc)
    end

    return (false, FFALSE)
end

# PORT: pl-wam.c call1
# DIVERGES: the module `mdef` is an index into `gd`'s table (since MOD2; `user` before); `call/1` is
# looked up in `system` at each call, where upstream caches the procedure (`GD->procedures.call1`).
"Call the goal in term reference `goal` once through `call/1` in module `mdef`, in a query of its own (pl-wam.c)."
function call1(
    gd::PL_global_data{T}, ld::PL_local_data{T}, mdef::Int, goal::term_t
)::Bool where {T}
    pred = lookupProcedure(mk_sym(T, :call), 1, MODULE_system(gd))

    qid = PL_open_query(gd, ld, gd.modules[mdef], PL_Q_PASS_EXCEPTION, pred, goal)
    rc = PL_next_solution(gd, ld, qid) != 0
    PL_cut_query(ld, qid)

    return rc
end

# PORT: pl-wam.c call_term
# (pl-wam.c:797-802 at the pin: `Module module = mdef; deRef(p); if ( (p=stripModule(p, &module, 0)) )`
# — stripModule OVERWRITES the module of an unqualified goal with the environment frame's context,
# pl-modul.c:833-834, so `mdef` reaches only `call1`.)
# DIVERGES: the database `gd` is an argument; `mdef` is a module index (since MOD2).
# On the WORDS (f3b-5b): the goal's location stripped (`stripModule_cells`), its atom or
# compound word tested as upstream's (`CONTROL_F` from the functor table), the arguments linked
# into the new term references from their cells (`_slot_from_cell!`, `linkValG`).
"""
Call the goal in term reference `goal` once, from the VM (pl-wam.c): a plain goal directly, in a
query of its own; a control construct, a goal that is no text atom or `call/N` beyond 8 through
`call/1`. True when it succeeded; false when it failed or raised (`PL_Q_PASS_EXCEPTION`: the
exception stays pending).
"""
function call_term(
    gd::PL_global_data{T}, ld::PL_local_data{T}, mdef::Int, goal::term_t
)::Bool where {T}
    # p = valTermRef(goal); Module module = mdef; deRef(p); stripModule(p, &module, 0)
    ok, (k, w, _), mi = stripModule_cells(gd, ld, -(goal + 1))
    ok || return false                                  # exception in env
    m = gd.modules[mi]
    av = 0
    if k == DU_WORD && isAtomW(w)                       # isAtom(*p)
        name = _atom_value(ld, w)
        isTextAtom(name) || return call1(gd, ld, mdef, goal)    # functor = lookupFunctorDef(…, 0)
        arity = 0
    elseif k == DU_WORD                                 # isTerm(*p)
        f = ld.gstack[valPtr(w)]                        # fd = valueFunctor(f->definition)
        fn = nameFunctor(ld.functors, f)
        arity = arityFunctor(ld.functors, f)
        fn == ld.atom_dexpr && return call1(gd, ld, mdef, goal)     # (`$expr/n`: no text atom names it)
        name = _atom_value(ld, fn)
        if isTextAtom(name) && (valueFunctor(ld.functors, f).flags & CONTROL_F) == 0 &&
            !(sym_key(name) == gd.subclause_names.atom_call && arity > 8)
            av = PL_new_term_refs(ld, arity)
            for i in 1:arity
                _slot_from_cell!(ld, av + i, valPtr(w) + i)  # *ap = linkValG(&args[i])
            end
        else
            return call1(gd, ld, mdef, goal)
        end
    elseif k == DU_VALUE && isAtom(_value_term(ld, w))  # a non-text blob: isAtom(*p), no text
        return call1(gd, ld, mdef, goal)
    else
        return PL_type_error(ld, "callable", goal)
    end

    proc = resolveProcedure(gd, name, arity, m)
    used, rc = call_internal_det_foreign(gd, ld, proc, av)
    used && return rc != FFALSE
    qid = PL_open_query(gd, ld, m, PL_Q_PASS_EXCEPTION, proc, av)
    rval = PL_next_solution(gd, ld, qid) != 0
    PL_cut_query(ld, qid)

    return rval
end

# ORIGINAL: the Julia-facing query helper (L1c; user, 2026-10-15). STABLE FROM v0.1.0-pre.1 (2026-10-20):
# its signature, its return shape and `PrologException` — what R2 will not change. R2 ADDS to it (a lazy
# iterator, bindings by variable name, goals as text, modules) without changing this call. It
# carries no `pl_` prefix: `pl_`/`PL_` names are ports of upstream functions, and this has no
# counterpart (embedding code discards its frames itself).
# Since L1c a put copies its term onto the global stack and closing a foreign frame keeps global
# data, as upstream's `PL_close_foreign_frame` does — with the collector (G1) giving back only what no frame keeps, a host that ran
# many queries through open/close would grow the stack without bound. So this helper copies every
# answer OUT (resolved: an interface term, no cell of the engine's in it) and then DISCARDS its
# foreign frame (upstream's `PL_discard_foreign_frame`, as embedding code does with libswipl):
# `gTop`, the trail and the local stack are back where they were. A host using the FLI itself must
# open and discard frames the same way (README: "Memory at the boundary").
"""
    PrologException(ball)

An uncaught Prolog exception, thrown to the Julia caller of [`query_answers`](@ref): `ball` is the
exception TERM (not text), resolved — a term of its own, e.g. `error(existence_error(procedure, p/1), _)`
for an unknown procedure. Stable from v0.1.0-pre.1.
"""
struct PrologException{T} <: Exception
    ball::T
end

"""
    query_answers(db, goal; limit=nothing) -> Vector

Run `goal` on the engine `db` and return its answers, in Prolog's order. STABLE from
v0.1.0-pre.1: this signature, the return shape and [`PrologException`](@ref) stay; R2 adds to them
(bindings by variable name, goals as text, a lazy iterator) without changing this call.

  * `goal` is a TERM of the engine's term type `T` — an atom or a compound whose head is an atom
    (`p` or `p(X, a)`), optionally module-qualified (`M:G`, run in module `M`; unqualified: `user`),
    built with `mk_sym`/`mk_expr` and the type's variables (`var_term` for the reference type).
    The goal is taken as SWI-Prolog's `PL_call` takes it (pl-pro.c `callProlog`): its `Module:`
    qualifiers stripped (`PL_strip_module`), then the predicate of its functor resolved in that
    module. Text is not read here (R2). Anything else — a variable, a number, a string, a compound
    with a non-atom head — throws an `ArgumentError` before any query is opened.
  * Each answer is `goal` (its `M:` qualifiers included) with that solution's bindings substituted,
    resolved: a term of its own,
    sharing nothing with the engine. A variable the solution leaves unbound is a fresh variable
    in the answer (not the caller's). The answers carry no names: read a binding by its position
    in the goal (`child(answer, i + 1)` for the `i`-th argument).
  * `limit`: `nothing` returns every answer (the goal must terminate); `n ≥ 0` stops after `n`
    (`0` runs nothing); a negative `limit` throws an `ArgumentError`.
  * An uncaught Prolog exception is thrown as a `PrologException` carrying the ball as a term.
  * The engine's stacks are left as they were found, after an exception too.
  * `db` is an ENGINE (`PL_local_data{T}(gd)`), which carries the database `gd` it was made for —
    an engine is the one object a host holds. One engine is NOT thread-safe: one task at a time.
"""
function query_answers(
    db::PL_local_data{T}, goal::T; limit::Union{Nothing, Int}=nothing
)::Vector{T} where {T}
    (limit === nothing || limit >= 0) ||
        throw(ArgumentError("query_answers: limit must be nothing or ≥ 0, got $limit"))
    gd = db.GD::PL_global_data{T}                   # the engine's database (set when it was made)
    fid = PL_open_foreign_frame(db)
    # the host's entry: its term references through the API stubs, as a foreign caller's (ENG3)
    t = PL_new_term_ref_api(db)
    putSlotValue!(db, t + 1, goal)                  # the goal as ONE term, as PL_call is given it
    # pl-pro.c callProlog: the module qualifiers stripped, then the functor and the arguments
    g = PL_new_term_ref_api(db)
    ok, m = PL_strip_module(gd, db, t, 0, g)
    na = ok ? PL_get_functor(db, g) : nothing       # PL_get_functor(g, &fd): on the words (f3b-5b)
    if na === nothing
        PL_discard_foreign_frame(db, fid)
        throw(
            ArgumentError(
                "query_answers: the goal must be an atom or a compound (Module:Goal too)"
            )
        )
    end
    name, arity = na
    a = PL_new_term_refs_api(db, arity)
    for n in 0:(arity - 1)
        _PL_get_arg(db, n + 1, g, a + n)
    end
    proc = resolveProcedure(gd, name, arity, gd.modules[m])
    qid = PL_open_query(
        gd, db, gd.modules[m], PL_Q_CATCH_EXCEPTION | PL_Q_EXT_STATUS, proc, a
    )
    if qid == 0 && db.exception_term != 0           # the autoloader raised, no query is open (SYNC 11.0.4: 888c722f7)
        ball = export_cells(db, cell_export{T}(), -(db.exception_term + 1))
        PL_clear_exception(db)
        PL_discard_foreign_frame(db, fid)
        throw(PrologException{T}(ball))
    end
    answers = T[]
    while limit === nothing || length(answers) < limit
        rc = PL_next_solution(gd, db, qid)
        if rc == PL_S_TRUE || rc == PL_S_LAST
            # the goal, solved: read off the cells (f3b-5b: f3a's `export_cells`, one per answer)
            push!(answers, export_cells(db, cell_export{T}(), -(t + 1)))
            rc == PL_S_LAST && break
        elseif rc == PL_S_EXCEPTION
            ball = export_cells(db, cell_export{T}(), -(PL_exception(db, qid) + 1))
            PL_close_query(db, qid)
            PL_discard_foreign_frame(db, fid)       # as below: nothing of the query stays
            throw(PrologException{T}(ball))     # {T}: a leaf may be a concrete subtype of T
        else
            break
        end
    end
    PL_close_query(db, qid)
    PL_discard_foreign_frame(db, fid)               # not closed: nothing of the query stays
    return answers
end

# ORIGINAL (R2 LB4 b2-3; loader_boot.md LD7, audit D-0286 item 4): the Julia entry point of the loader. Since the boot
# (b2-1) the database carries boot/init.pl's own loader, so this is the goal `user:load_files(Path, [])`
# (init.pl load_files/2) run through `query_answers`: no loader of its own. The messages of the load go where
# swipl's go, through print_message/2 (boot/messages.pl): a caller that wants them defines `user:message_hook/3`
# (LQ7), as a swipl program does. Replaces R1f's minimal loader (boot/init.jl), whose third result, the messages,
# is gone with it (no shim, D-0286 item 4; docs/release-notes/unreleased.md).
"""
    load_file!(gd, ld, path) -> (status, ball)

Load the Prolog file `path` into the `user` module of the database `gd` on its engine `ld`, as
`load_files(Path, [])` (boot/init.pl). `status` is `:ok` when the goal succeeds, `:failed` when it
fails, or `:exception` with `ball`, the uncaught exception that ended the load; `ball` is `nothing`
otherwise. The load's messages are print_message/2's (define `user:message_hook/3` to collect them).
"""
function load_file!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, path::AbstractString
)::Tuple{Symbol, Union{Nothing, T}} where {T}
    ld.GD === gd || throw(ArgumentError("load_file!: the engine `ld` is not one of `gd`"))
    goal = mk_expr(
        T,
        T[
            mk_sym(T, :(:)), mk_sym(T, :user),
            mk_expr(
                T, T[mk_sym(T, :load_files), mk_sym(T, Symbol(abspath(path))), mk_nil(T)]
            )
        ]
    )
    answers = try
        query_answers(ld, goal; limit=1)
    catch e
        e isa PrologException || rethrow()
        return (:exception, e.ball::T)
    end
    return (isempty(answers) ? :failed : :ok, nothing)
end

# PORT: pl-wam.c callCleanupHandler
# (pl-wam.c:873-944 at the pin; the arity-5 case `'$tbl_leader'/5`, whose cleanup is the C function
# `tbl_leader_finished()` (pl-tabling.c:6639), since TB2c)
# DIVERGES: the frame is an index (it cannot move); the arguments are positions. Upstream's `assert` on `FUNCTOR_dtbl_leader5` is a name check here.
"""
    callCleanupHandler(ld, fr, reason)

Frame `fr` runs one of the cleanup family — `call_cleanup/2`, `setup_call_cleanup/3`,
`setup_call_catcher_cleanup/4`, told apart by arity — and finished for `reason`: unless its handler
ran already (`FR_CAUGHT`), unify the catcher of the `/4` with the reason and call the cleanup goal
once (pl-wam.c). The goal runs with no exception pending; an exception it raises replaces a
pending one only when it is the more urgent.
"""
function callCleanupHandler(
    ld::PL_local_data{T}, fr::Int, reason::finished
)::Nothing where {T}
    f = ld.frames[fr]
    if (f.flags & FR_CAUGHT) == 0                   # from handler
        cid = PL_open_foreign_frame(ld)
        cid == 0 && return nothing                  # exception is in the environment

        arity = (f.predicate::Definition{T}).arity
        arg_catcher = 0
        if arity == 2                               # call_cleanup(Goal, Cleanup)
            arg_cleanup = 2
        elseif arity == 3                           # setup_call_cleanup(Setup, Goal, Cleanup)
            arg_cleanup = 3
        elseif arity == 4                           # setup_call_catcher_cleanup(Stp, Goal, Catcher, Cln)
            arg_cleanup = 4
            arg_catcher = 3
        elseif arity == 5                           # '$tbl_leader'(SCC, Goal, Wrapper, Old, Trie)
            arg_cleanup = 0
            # assert(fr->predicate->functor->functor == FUNCTOR_dtbl_leader5)
            sym_key((f.predicate::Definition{T}).name) ==
            sym_key(mk_sym(T, Symbol("\$tbl_leader"))) ||
                error(
                    "callCleanupHandler: an arity-5 cleanup frame that is not '\$tbl_leader'/5"
                )
        else
            error("callCleanupHandler: a cleanup frame of arity $arity")    # assert(0)
        end

        f.flags |= FR_CAUGHT

        # Unify the catcher
        catcher = 0                                 # term_t catcher = 0
        unified = true
        if arg_catcher != 0
            unified = unify_finished(ld, argFrameP(f.base, arg_catcher - 1), reason)  # else goto out
        elseif arg_cleanup == 0
            catcher = PL_new_term_ref(ld)           # catcher = PL_new_term_ref()
            unified = catcher != 0 && unify_finished(ld, catcher, reason)  # else goto out
        end
        if unified
            # Call the cleanup handler
            wstate = saveWakeup(ld, false)
            if wstate !== nothing
                startCritical(ld)
                if arg_cleanup != 0
                    gd = _query_gd(ld)
                    clean = argFrameP(f.base, arg_cleanup - 1)
                    rval = call_term(gd, ld, contextModule(gd, ld, fr), clean)  # call_term(contextModule(fr), clean)
                else
                    rval = tbl_leader_finished(     # tbl_leader_finished(Old, catcher, SCC, Wrapper)
                        ld, argFrameP(f.base, 3), catcher, argFrameP(f.base, 0),
                        argFrameP(f.base, 2)
                    )
                end
                endCritical(ld) || (rval = false)
                if !rval && ld.exception_term != 0
                    wstate = wakeup_state(
                        wstate.fid, wstate.outofstack,
                        wstate.flags | WAKEUP_KEEP_URGENT_EXCEPTION
                    )
                end
                restoreWakeup(ld, wstate)
            end
        end

        PL_close_foreign_frame(ld, cid)
    end
    return nothing
end

# PORT: pl-wam.c is_qualified
# DIVERGES: `p` is a LOCATION (a position of the global stack, or a negative slot, see `_deref_loc`); the word found there, dereferenced
# as `_deref_loc` does (upstream's callers pass an already dereferenced `p`, where that is the identity), is tested with `_is_colon2_word`.
"Whether the word at location `p` is a `_:_` compound (pl-wam.c)."
function is_qualified(ld::PL_local_data, p::Int)::Bool
    k, w, _ = _deref_loc(ld, p)                     # (p is dereferenced already upstream)
    return _is_colon2_word(ld, k, w)                # hasFunctor(*p, FUNCTOR_colon2)
end

# PORT: pl-wam.c m_qualify_argument
# (pl-wam.c:1785-1847 at the pin; MOD4, called by `S_MQUAL`/`S_LMQUAL`.) The frame argument at offset `arg`
# (`VAROFFSET(i)`, a slot) qualified with the frame's context module when it is not `_:_`; a qualified one
# stripped to its innermost `Atom:` chain link (`a:b:g` → `b:g`, the depth check every 100 links).
# DIVERGES: `ensureGlobalSpace(3, ALLOW_GC)` is asked without `ALLOW_GC` (this site is not ruled SAFE for a collection in
# docs/g1gc_safe_points.md), so nothing moves and `k`, `p` stay. `_cell_link!` gives the argument's word or a
# reference to it (`needsRef(*p) ? makeRefG(p) : *p`). `isVar(*p) && p > lBase` is an unbound cell at a negative location: the
# LOCAL variable is bound to the new compound's cell, trailed (S13LV2). The slot is overwritten untrailed, as upstream's `*k`.
# `is_qualified(p)` (pl-wam.c:1778-1782, `hasFunctor(*p, FUNCTOR_colon2)`) is `is_qualified` below; the body here calls its word form
# `_is_colon2_word` (src/pl-fli.jl) on the `_deref_loc` result it already holds.
# `FUNCTOR_colon2` (pl-wam.c:1809) is the constant word of src/pl-prims.jl, as upstream's generated constant.
"Qualify the argument at offset `arg` of frame `fr` as `Context:Arg` unless it is `_:_` (pl-wam.c); false with an exception on a cyclic chain."
function m_qualify_argument(
    gd::PL_global_data{T}, ld::PL_local_data{T}, fr::Int, arg::Int
)::Bool where {T}
    i = varFrameP(ld.frames[fr].base, arg) + 1      # Word k = varFrameP(fr, arg) (its slot)
    k, w, p = _deref_loc(ld, -i)                    # deRef2(k, p)
    if !_is_colon2_word(ld, k, w)                   # if ( !is_qualified(p) )
        if !hasStackSpace(ld, 3)                    # if ( !hasGlobalSpace(3) )
            f = ld.frames[fr]
            setLTop!(ld, argFrameP(f.base, (f.predicate::Definition{T}).arity))
            ensureGlobalSpace(ld, 3) || return false
        end
        p2 = _alloc_compound!(ld, FUNCTOR_colon2, 2)    # p2 = gTop; gTop += 3; p2[0] = FUNCTOR_colon2
        ld.gstack[p2 + 1] = _atom_word!(ld, gd.modules[contextModule(gd, ld, fr)].atom)  # p2[1] = contextModule(fr)->name
        if k == DU_CELL && p < 0                    # if ( isVar(*p) && p > (Word)lBase )
            ld.gstack[p2 + 2] = word(0)             # setVar(p2[2])
            _bind_const!(ld, p, makeRefG(p2 + 2))   # LTrail(p); *p = makeRefG(&p2[2])
        else
            _cell_link!(ld, p2 + 2, i)              # p2[2] = (needsRef(*p) ? makeRefG(p) : *p)
        end
        ld.slots[i] = consPtr(p2, TAG_COMPOUND | STG_GLOBAL)    # *k = consPtr(p2, STG_GLOBAL|TAG_COMPOUND)
    else
        depth = 100
        while true
            f = valPtr(w)                           # (the functor cell of *p)
            ak, aw, ap = _deref_loc(ld, f + 2)      # p2 = argTermP(*p, 1); deRef2(p2, ap)
            if _is_colon2_word(ld, ak, aw)          # if ( is_qualified(ap) )
                mk, mw, _ = _deref_loc(ld, f + 1)   # a1 = argTermP(*p, 0); deRef(a1)
                (mk == DU_WORD && isAtomW(mw)) || break     # if (! isAtom(*a1)) break
                w = aw                              # p = ap
                depth -= 1
                if depth == 0 && !is_acyclic_cells(ld, ap)  # if ( --depth == 0 && !is_acyclic(p) )
                    # PL_error() uses the local stack (SYNC: 11.1.0 af9e2e7e)
                    af = ld.frames[fr]
                    setLTop!(ld, argFrameP(af.base, (af.predicate::Definition{T}).arity))
                    t = pushWordAsTermRef(ld, (ak, aw, ap))  # term_t t = pushWordAsTermRef(p)
                    PL_error(ld, ERR_TYPE, mk_sym(T, :acyclic_term), t)
                    popTermRef(ld)
                    return false
                end
            else
                break
            end
        end
        ld.slots[i] = w                             # *k = *p
    end
    return true
end

# PORT: pl-wam.c frameFinished
# DIVERGES: the database is the running query's (`_query_gd`) for the `frame_finished` event of an `FR_NOTIFY` frame (EV1).
"""
Frame `fr` is finished for `reason`: run the cleanup handler of a cleanup frame (pl-wam.c). False
when an exception is pending after it.
"""
function frameFinished(ld::PL_local_data{T}, fr::Int, reason::finished)::Bool where {T}
    if (ld.frames[fr].flags & FR_CLEANUP) != 0
        callCleanupHandler(ld, fr, reason)
        ld.exception_term != 0 && return false
    end

    if (ld.frames[fr].flags & FR_NOTIFY) != 0
        return callEventHook(_query_gd(ld), ld, PLEV_FRAMEFINISHED, fr)
    end

    return true
end

# PORT: pl-wam.c mustBeCallable
# (pl-wam.c:920-947 at the pin.) Only `Module:Goal`, as upstream's: since MOD4 the cleanup family's goals
# reach it qualified by their meta-predicate declarations (boot/init.pl:381-383, loaded at the boot; `S_MQUAL`),
# so MOD2's acceptance of an unqualified goal is gone (test_meta_predicate_swipl.jl a25: a user clause running
# `'$call_cleanup'` with an unqualified cleanup goal).
# On the WORDS (f3b-5b): `deRef(p)` and the tests on `*p`, `*ap` are `_deref_loc` and word tests.
"Whether the term reference `call` holds a callable `Module:Goal`, raising the error when not (pl-wam.c)."
function mustBeCallable(ld::PL_local_data{T}, call::term_t)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(call + 1))                   # Word p = valTermRef(call); deRef(p)
    k == DU_CELL && return PL_error(ld, ERR_INSTANTIATION)  # isVar(*p)
    # type_error: PL_error(NULL, 0, NULL, ERR_TYPE, ATOM_callable, call) — ERR_TYPE, so `rewrite_callable`
    # strips the culprit's atom qualifiers (pl-error.c; test_cleanup_swipl.jl's `nc` row)
    _is_colon2_word(ld, k, w) ||                            # !hasFunctor(*p, FUNCTOR_colon2)
        return PL_error(ld, ERR_TYPE, mk_sym(T, :callable), call)
    mk, mw, _ = _deref_loc(ld, valPtr(w) + 1)               # ap = argTermP(*p, 0); deRef(ap)
    mk == DU_CELL && return PL_error(ld, ERR_INSTANTIATION)
    (
        (mk == DU_WORD && isAtomW(mw)) ||                   # isAtom(*ap): a blob too
        (mk == DU_VALUE && isAtom(_value_term(ld, mw)))
    ) || return PL_error(ld, ERR_TYPE, mk_sym(T, :callable), call)
    ak, aw, _ = _deref_loc(ld, valPtr(w) + 2)               # ap = argTermP(*p, 1); deRef(ap)
    ak == DU_CELL && return PL_error(ld, ERR_INSTANTIATION)
    (ak == DU_WORD && (_is_gcompound(aw) || isTextAtom(_atom_value(ld, aw)))) ||
        return PL_error(ld, ERR_TYPE, mk_sym(T, :callable), call)   # isTerm(*ap) || isTextAtom(*ap)

    return true
end

# PORT: pl-wam.c frameFailed
# (the event hook of an `FR_NOTIFY` frame is `frameFinished`'s)
"Frame `fr` failed: report a frame that must not, and run a cleanup frame's handler (pl-wam.c). False when that raised an exception."
function frameFailed(ld::PL_local_data{T}, fr::Int)::Bool where {T}
    ld.environment_frame = fr
    f = ld.frames[fr]
    setLTop!(ld, argFrameP(f.base, (f.predicate::Definition{T}).arity))

    if (f.flags & (FR_SSU_DET | FR_DET | FR_DETGUARD)) != 0
        ssu_or_det_failed(ld, fr)
        ld.exception_term != 0 && return false
    end

    return frameFinished(ld, fr, FINISH_FAIL)
end

# PORT: pl-wam.c discardForeignFrame
# DIVERGES: the context word is the frame's `fctx` (see `localFrame`); a `REDO_PTR` context is passed
# as the word, the pool index in its high bits (`PL_foreign_context_address`). The control argument is
# the current query's `FNDET_CONTEXT` record, where upstream's is a C local: a `FRG_CUTTED` call runs
# no Prolog, and the next call sets every field again. A `YIELD_PTR` context (a query closed while it holds a yield, S13DIVWAM)
# is the word without its tag, as upstream's.
# Since NF4 the `a1, a2, …` convention's `CALL_FCUTTED` runs (`_fcall_ndet` with every argument 0).
# SYNC: 11.1.0 af9e2e7e: it clears the context itself, so the frame is not discarded again, e.g., when the debugger handles the redo port
# of a foreign predicate and an exception unwinds the frame.
"""
Call the non-deterministic foreign predicate of frame `fr` once more, with `FRG_CUTTED`, after which its context is invalid (pl-wam.c).
"""
function discardForeignFrame(ld::PL_local_data{T}, fr::Int)::Nothing where {T}
    f = ld.frames[fr]
    def = f.predicate::Definition{T}
    argc = def.arity
    func = def.impl_foreign_function

    wcl = f.fctx
    t = wcl & FRG_REDO_MASK
    @assert ld.query != 0 "discardForeignFrame: no query"
    context = ld.queries[ld.query].fndet_context
    if t == REDO_INT
        context.context = wcl >> FRG_REDO_BITS      # (uintptr_t)(wcl >> FRG_REDO_BITS): `word`, unsigned
    elseif t == REDO_PTR
        context.context = wcl
    elseif t == YIELD_PTR
        context.context = wcl & ~FRG_REDO_MASK
    end
    context.control = FRG_CUTTED
    context.predicate = def

    fid = PL_open_foreign_frame(ld)
    if (def.flags & P_VARARG) != 0
        _fcall_va(func, ld, 0, argc, context)       # (*(FuncN)function)(0, argc, &context)
    else
        _fcall_ndet(func, ld, 0, context)           # CALL_FCUTTED(argc, function, &context)
    end
    PL_close_foreign_frame(ld, fid)
    f.fctx = UInt(0)                                # fr->clause = NULL
    return nothing
end

# PORT: pl-wam.c discardFrame
# DIVERGES: a foreign frame's redo context is its `fctx` (see `localFrame`), where upstream's is
# `fr->clause`.
"Frame `fr` is discarded (pl-wam.c)."
function discardFrame(ld::PL_local_data{T}, fr::Int)::Nothing where {T}
    f = ld.frames[fr]
    def = f.predicate::Definition{T}
    if (def.flags & P_FOREIGN) != 0
        f.fctx != 0 && discardForeignFrame(ld, fr)  # if ( fr->clause )
    else
        f.clause = nothing              # leaveDefinition() may destroy clauses (no more)
        # leaveDefinition(def): (void)0 upstream
    end
    return nothing
end

# PORT: pl-wam.c in_continuation
# DIVERGES: frames and choice points are compared by position (`base`); a NULL frame or choice
# point is index 0, below every position.
"""
True if frame `fr` is in the continuation of `frame`, or of the frame of choice point `ch` or of
one of `ch`'s parents (pl-wam.c).
"""
function in_continuation(ld::PL_local_data{T}, fr::Int, frame::Int, ch::Int)::Bool where {T}
    frbase = ld.frames[fr].base
    while true
        while frame != 0 && ld.frames[frame].base > frbase
            frame = ld.frames[frame].parent
        end
        frame == fr && return true

        if ch != 0 && ld.choices[ch].base > frbase
            frame = ld.choices[ch].frame
            ch = ld.choices[ch].parent
        else
            return false
        end
    end
end

# PORT: pl-wam.c discardChoicesAfter
# DIVERGES: the age tests compare `base` positions; the stack never moves, so there is no
# re-basing after `frameFinished` (since V9g: the cleanup handler of a discarded cleanup frame).
# `fr` is used for its position only, `frbase`: upstream's `b_throw_unwind_debug` passes a choice point cast to a frame
# (`(LocalFrame)ch`, pl-vmi.c:5143), here `fr` 0 and `frbase` the choice point's position.
"Discard the choice points created after frame `fr` (after the position `frbase`), and the frames they protected (pl-wam.c)."
function discardChoicesAfter(
    ld::PL_local_data{T}, fr::Int, reason::finished, frbase::Int=ld.frames[fr].base
)::Nothing where {T}
    if ld.BFR != 0 && ld.choices[ld.BFR].base > frbase
        me = ld.BFR
        while true
            mec = ld.choices[me]
            me_undone = false

            delto = frbase                          # the position of upstream's frame `delto`
            if mec.parent != 0
                pf = ld.choices[mec.parent].frame
                if ld.frames[pf].base > frbase
                    delto = ld.frames[pf].base
                end
            end

            fr2 = mec.frame
            while ld.frames[fr2].base > delto
                f2 = ld.frames[fr2]
                @assert f2.clause !== nothing ||
                    ((f2.predicate::Definition{T}).flags & P_FOREIGN) != 0
                if (f2.flags & FR_WATCHED) != 0
                    if !me_undone && is_exception_finish(reason)
                        me_undone = true
                        Undo!(ld, mec.mark)
                        DiscardMark(ld, mec.mark)
                    end
                    ld.BFR = me
                    frameFinished(ld, fr2, reason)
                    ld.BFR = ld.choices[ld.BFR].parent
                end

                discardFrame(ld, fr2)
                fr2 = f2.parent
            end

            if mec.parent == 0 || ld.choices[mec.parent].base <= frbase
                if !me_undone
                    if reason == FINISH_EXTERNAL_EXCEPT_UNDO
                        Undo!(ld, mec.mark)
                    end
                    DiscardMark(ld, mec.mark)
                end
                ld.BFR = mec.parent
                return nothing
            end
            me = mec.parent
        end
    end
    return nothing
end

# PORT: pl-wam.c dbg_discardChoicesAfter
# DIVERGES: a grounded side value (since f3-1 a side word, which names the slot) is kept as its value, a Julia reference: the slot is
# the bin itself, and a handler that raises and catches its own ball writes it. Otherwise on the WORDS, as upstream (f3b-1).
"`discardChoicesAfter`, keeping a pending exception (pl-wam.c)."
function dbg_discardChoicesAfter(
    ld::PL_local_data{T}, fr::Int, reason::finished, frbase::Int=ld.frames[fr].base
)::Nothing where {T}
    if ld.exception_term != 0
        k, w, _ = _deref_loc(ld, -(ld.exception_term + 1))   # Word p = valTermRef(exception_term); deRef(p); w = *p
        @assert k != DU_CELL                                 # assert(!isVar(w))
        if _is_side_word(w) || _is_vword(w)                  # an indirect: its entry can go with a choice point's mark
            ball = _indirect_value(ld, w)                    # PushVal(w): the value, not the slot or the entry
            ld.exception_term = 0
            discardChoicesAfter(ld, fr, reason, frbase)
            ld.slot_values[ld.exception_bin + 1] = ball      # PopVal(w); *valTermRef(exception_bin) = w
            ld.slots[ld.exception_bin + 1] = SLOT_VALUE
        else
            PushVal!(ld, w)                                  # PushVal(w)
            ld.exception_term = 0
            discardChoicesAfter(ld, fr, reason, frbase)
            w = PopVal!(ld)                                  # PopVal(w): a handler's collection may have moved the ball
            # (f3b-1, audit D-0090; AV6, D-0163) NOT the identity: a cleanup handler run by the discard may raise
            # and catch its own ball, which clears the bin (`resumeAfterException`); only this puts the pending ball
            # back (rows fb7c/fb7a in test_attvar_wakeup.jl; without it the @assert above fires: mutant FB7).
            ld.slots[ld.exception_bin + 1] = w               # *valTermRef(exception_bin) = w
        end
        ld.exception_term = ld.exception_bin
    else
        discardChoicesAfter(ld, fr, reason, frbase)
    end
    return nothing
end

# PORT: pl-wam.c loffset
# DIVERGES: a position IS the word offset from `lBase` (src/pl-incl.jl § the local stack), so the function is the identity; upstream's
# `NULL` is the position 0. The `IS_WORD_ALIGNED` check has no code here (a position is an integer).
"The word offset of the local-stack position `p` from `lBase` (pl-wam.c, pl-trace.c): `p`."
loffset(p::Int)::Int = p

# PORT: pl-wam.c chp_chars
# DIVERGES: the text is a fresh `String`, where upstream's is a `static char buf[256]` that the next call overwrites and `Ssnprintf`
# cuts at 255 bytes. MEMORY: under a second thread the static buffer is shared (`not thread-safe`); here each call has its own and no
# GC moves it.
"The text describing choice point `ch` for the debug messages (pl-wam.c `chp_chars`): its position, its frame's, the predicate and the type."
function chp_chars(gd::PL_global_data{T}, ld::PL_local_data{T}, ch::Int)::String where {T}
    c = ld.choices[ch]
    f = ld.frames[c.frame]
    ty = if c.type == CHP_JUMP
        "JUMP"
    elseif c.type == CHP_CLAUSE
        "CLAUSE"
    elseif c.type == CHP_TOP
        "TOP"
    elseif c.type == CHP_DEBUG
        "DEBUG"
    elseif c.type == CHP_CATCH
        "CATCH"
    else
        "NONE"
    end
    return string(
        "Choice at #", loffset(c.base), " for frame #", loffset(f.base), " (",
        _autoload_predicate_name(gd, f.predicate::Definition{T}), "), type ", ty
    )
end

# PORT: pl-wam.c dbgRedoFrame
# DIVERGES: a frame is an index, `NULL` is 0. The `DEBUG(MSG_TRACE_REDO, ...)` output is left out (void without
# O_DEBUG). `cht` is not read, as upstream's.
"""
    dbgRedoFrame(ld, fr, cht) -> frame index, or 0

The frame the debugger reports for a retry at frame `fr` (pl-wam.c): `fr` itself in system mode or when it is a user frame,
else the top of the hidden children above it, when that frame is not already in its box (`FR_INBOX`, which is set).
"""
function dbgRedoFrame(ld::PL_local_data{T}, fr::Int, cht::choice_type)::Int where {T}
    if SYSTEM_MODE(ld)
        return fr                                   # system mode; debug everything
    end
    if isDebugFrame(ld, fr, Int(REDO_PORT)) &&
        ((ld.frames[fr].predicate::Definition{T}).flags & HIDE_CHILDS) == 0
        return fr                                   # normal user code
    end
    while fr != 0 && ld.frames[fr].parent != 0 &&
          (
              (ld.frames[ld.frames[fr].parent].predicate::Definition{T}).flags & HIDE_CHILDS
          ) != 0
        fr = ld.frames[fr].parent                   # find top of hidden children
    end
    if fr != 0 && (ld.frames[fr].flags & FR_INBOX) == 0
        ld.frames[fr].flags |= FR_INBOX             # External retry
        return fr
    end

    return 0
end

# PORT: pl-wam.c dbg_except_unwind_ltop
# (pl-wam.c:2792-2819 at the pin 18168e629eab; its caller is `b_throw_unwind_debug` in the run loop, pl-vmi.c:5188)
# DIVERGES: `LD->environment` is `ld.environment_frame` (an index) and the tops are positions: `LD->choicepoints+1` is the
# position above the newest choice point's record (`base + SIZEOF_CHOICE`). `lTop = e_top` is `setLTop!` (decision 3: lowering
# it drops the records above). The foreign frames are compared by position, and 0 (no foreign frame) ends the walk, as at
# the other `fli_context` walks of this file. The `DEBUG(...)` traces and the `CHK_SECURE` check belong to the O_DEBUG build.
"Set `lTop` above the innermost frame's arguments, or above the newest choice point if that lies higher, while unwinding an exception in debug mode (pl-wam.c)."
function dbg_except_unwind_ltop(ld::PL_local_data{T})::Nothing where {T}
    fr = ld.environment_frame                       # LocalFrame fr = LD->environment;
    f = ld.frames[fr]
    e_top = argFrameP(f.base, (f.predicate::Definition{T}).arity)  # argFrameP(fr, fr->predicate->functor->arity)
    c_top = ld.choices[ld.BFR].base + SIZEOF_CHOICE # LD->choicepoints+1

    f.clause = nothing                              # fr->clause = NULL;
    if e_top < c_top
        e_top = c_top
    end
    setLTop!(ld, e_top)                             # lTop = e_top;

    while ld.fli_context != 0 && ld.fliframes[ld.fli_context].base > ld.lTop  # while(fli_context > (FliFrame)lTop)
        ld.fli_context = ld.fliframes[ld.fli_context].parent
    end
    return nothing
end

# PORT: pl-gc.c queryOfFrame
# DIVERGES: the query record whose base lies `QF_TOP_FRAME` positions below the top frame's — the
# same arithmetic as upstream's `offsetof`, over the pool of query records.
"The query frame (an index) whose top frame is `fr` (pl-gc.c)."
function queryOfFrame(ld::PL_local_data{T}, fr::Int)::Int where {T}
    @assert ld.frames[fr].parent == 0
    b = ld.frames[fr].base - QF_TOP_FRAME
    for i in ld.nqueries:-1:1
        ld.queries[i].base == b && return i
    end
    error("queryOfFrame: no query frame below the top frame")
end

# PORT: pl-incl.h parentFrame
# DIVERGES: a top frame's parent is its query's `saved_environment`, read from the query record
# where upstream reads the word `QF_PARENT_ENV_OFFSET` below the frame.
"The frame `fr` returns to: its parent, or for a query's top frame the frame that opened it (pl-incl.h)."
function parentFrame(ld::PL_local_data{T}, fr::Int)::Int where {T}
    p = ld.frames[fr].parent
    p != 0 && return p
    return ld.queries[queryOfFrame(ld, fr)].saved_environment
end

# `lTop = p`, dropping the records at or above `p` when that LOWERS `lTop` (decision 3): the form of
# every assignment upstream makes that can raise or lower it.
function setLTop!(ld::PL_local_data{T}, p::Int)::Nothing where {T}
    if p < ld.lTop
        lowerLTop!(ld, p)
    else
        ld.lTop = p
    end
    return nothing
end

# A frame `normal_call` built above `lTop` whose own call FAILED before a supervisor raised `lTop`
# over it: `S_LIST` takes `FRAME_FAILED` first (vmi:3687-3688), as `S_UNDEF`'s `unknown=fail` does
# upstream (not reachable here: no module flags, src/pl-modul.jl). Upstream abandons it —
# `deep_backtrack` only resets `lTop` (vmi:6894). Here it is dropped
# where `deep_backtrack` leaves it: the ONE drop of a frame being filled that is allowed, on the
# failure path of its own call (user, 2026-10-05); `dropRecords!` still refuses every other. No
# position moves.
function _drop_unfilled_frame!(ld::PL_local_data{T}, fr::Int)::Nothing where {T}
    @assert fr == ld.nframes "_drop_unfilled_frame!: a frame being filled is the newest frame"
    @assert ld.frames[fr].base >= ld.lTop "_drop_unfilled_frame!: the frame was filled"
    ld.nframes = fr - 1
    return nothing
end

# THE POOLS' INVARIANT (user, 2026-10-05; restated 2026-10-12 for `*->`): the pools hold the LIVE
# records — the choice points on the `BFR` chain, the frames on the parent chains of the running
# frame and of those choice points' frames — PLUS the choice-point records `C_SOFTCUT` unlinked
# (`unlinked`) whose stack region is still in use, and (CONT1, audit D-0424) the records a cut in a
# continuation's frame took off the chain BELOW that frame: its choice points `unlinked` (`c_cut`)
# and the frames they protected killed (`killFrame`, upstream's own mark); those are reclaimed when
# that region is popped: by every lowering of `lTop` to or below them (`dropRecords!`), and, where
# upstream reuses the region WITHOUT lowering `lTop` past it — a last call reusing its frame, a
# clause choice point resumed in place — by `dropDeadRecords!` first, on the slow path only (when
# `_no_record_above` is false). So `_no_record_above` stays exact at those points.
# test/core_lang/test_rules_swipl.jl `_rpools_live` checks exactly this at every answer;
# test/core_lang/test_cont_run_swipl.jl `_cr_pools_live` with the continuation's records.
"""
    dropUnlinkedChoices!(ld, p)

Reclaim the choice-point records above position `p` that `C_SOFTCUT` took out of the chain: the
region above `p` is about to be reused. A record above `p` must BE one `C_SOFTCUT` unlinked — "no
LIVE record above `p`" is a precondition at every call site (the LCO guard at `I_DEPART`/`L_NOLCO`,
`_no_record_above` after this call at `shallow_backtrack`), so `unlinked` is a CHECKED assertion
here, not a loop guard: a future call site (V9e's `islocal` temporary clauses, the exception
unwind, tabling) that broke the precondition would be caught here rather than silently reclaiming a
live record (mutation 2026-10-12, SC11′).
"""
function dropUnlinkedChoices!(ld::PL_local_data{T}, p::Int)::Nothing where {T}
    n = ld.nchoices
    while n > 0 && ld.choices[n].base > p
        @assert ld.choices[n].unlinked "dropUnlinkedChoices!: a LIVE choice record above p=$p at n=$n (the pool invariant: no live record above a region about to be reused)"
        n -= 1
    end
    ld.nchoices = n
    return nothing
end

"""
    dropDeadRecords!(ld, p)

The slow path of the three reuses of the region above `p` (`I_DEPART`, `L_NOLCO`, the clause
choice point `shallow_backtrack` resumes in place), taken only when `_no_record_above(ld, p)` is
false: reclaim the choice-point records above `p` that are unlinked (`dropUnlinkedChoices!`) and
the frame records above `p` that `c_cut` killed (`killFrame`: `isFrame` is false). Those are the
records a cut in a continuation's frame left BELOW that frame (CONT1, audit D-0424 option A: the
frame `push_continuation` builds lies above the choice point `shift` kept and the frames it
protected; its cut takes them off the chain while `lTop` stays above them). A frame record above
`p` that was not killed is a CHECKED assertion, as the unlinked mark is in `dropUnlinkedChoices!`.
"""
function dropDeadRecords!(ld::PL_local_data{T}, p::Int)::Nothing where {T}
    dropUnlinkedChoices!(ld, p)
    n = ld.nframes
    while n > 0 && ld.frames[n].base > p
        @assert !isFrame(ld.frames[n]) "dropDeadRecords!: a LIVE frame record above p=$p at n=$n (the pool invariant: no live record above a region about to be reused)"
        n -= 1
    end
    ld.nframes = n
    return nothing
end

# Whether no record of any kind lies above position `p`.
function _no_record_above(ld::PL_local_data{T}, p::Int)::Bool where {T}
    return (ld.nframes == 0 || ld.frames[ld.nframes].base <= p) &&
           (ld.nchoices == 0 || ld.choices[ld.nchoices].base <= p) &&
           (ld.nfliframes == 0 || ld.fliframes[ld.nfliframes].base <= p) &&
           (ld.nqueries == 0 || ld.queries[ld.nqueries].base <= p)
end

# Whether frame `fr` is the newest live record — what last-call reuse relies on (user, 2026-10-05):
# a frame is reused in place only when everything above it is dead, and dead records are dropped on
# every lowering of `lTop`.
function _is_newest_live_frame(ld::PL_local_data{T}, fr::Int)::Bool where {T}
    return fr == ld.nframes && _no_record_above(ld, ld.frames[fr].base)
end

# The procedure a call operand names: an index into the RUNNING clause's procedure table (V1), read
# through `CL` — upstream's `#define CL (FR->clause)` (wam:3511) — where upstream's operand is the
# procedure pointer itself (user, 2026-10-05).
function _call_procedure(ld::PL_local_data{T}, fr::Int, op::code)::Procedure{T} where {T}
    return ((ld.frames[fr].clause::ClauseRef{T}).clause::Clause{T}).procedures[Int(op)]
end

# ── the argument pointer and the argument stack ────────────────────────────────────────────────
# PORT: pl-vmi.c h_const as _unify_const_loc
# (`deRef(k)`; `*k == c`; `canBind(*k)`: `bindConst(k, c)`; else `CLAUSE_FAILED` — also `H_FLOAT`/
# `H_STRING`'s `equalIndirect` and B_UNIFY_VC's test)
# DIVERGES: `c` is the constant's TERM (a literal: an atom, a number, a string); on the WORDS of
# location `l` (f3b-5b): an unbound cell is bound to `c`'s word (`_word_of!`: an atom's word, a
# tagged integer, a value-table word); an atom word or a value word is compared with `c` as
# `unify_simple_ptrs` compares two constants (SWI's identity: `sym_key`, `gnd_equal`); a compound
# fails.
"Unify location `l` with the constant term `c` (pl-vmi.c `h_const`): `true` or `false`."
function _unify_const_loc(ld::PL_local_data{T}, l::Int, c::T)::Bool where {T}
    k, w, p = _deref_loc(ld, l)                     # deRef(k)
    if k == DU_CELL || k == DU_ATTVAR               # canBind(*k) (an attributed variable: AV1)
        bindConst(ld, p, _word_of!(ld, c))          # bindConst(k, c)
        return true
    elseif k == DU_WORD                             # *k == c: an atom's word; a compound fails
        return isAtomW(w) && unify_simple_ptrs(ld, _atom_value(ld, w), c) == BOOLEX_TRUE
    end
    return unify_simple_ptrs(ld, _value_term(ld, w), c) == BOOLEX_TRUE  # *k == c, or equalIndirect
end

# `h_const`'s test where `ARGP` points (f3b-5b): a slot or a global cell on the words
# (`_unify_const_loc`).
"Unify what `ARGP` points at with the constant term `c` (pl-vmi.c `h_const`)."
_argp_unify_const(ld::PL_local_data{T}, a::argp_t{T}, c::T) where {T} =
    _unify_const_loc(ld, _argp_loc(a), c)::Bool

# Write `t` where `ARGP` points (upstream's `*ARGP = t`): a slot (body mode), or a cell of the global
# stack (write mode, L1c) as `t`'s word.
function _argp_store!(ld::PL_local_data{T}, a::argp_t{T}, t::T)::Nothing where {T}
    if a.form == ARGP_SLOT
        setSlotValue!(ld, a.pos + 1, t)
    elseif a.form == ARGP_GLOBAL
        ld.gstack[a.pos] = _word_of!(ld, t)
    else
        error("_argp_store!: read mode never writes into the caller's term")
    end
    return nothing
end

# A fresh variable where `ARGP` points, referenced from slot `i` (upstream's `setVar(*ARGP);
# varFrame(FR, n) = makeRefG(ARGP)`): on the global stack the ARGUMENT CELL is the variable (L1c);
# a slot is an internal error, as upstream's `makeRefG(ARGP)` needs a global ARGP: compileBodyUnify compiles every
# `Var = Var` to `B_UNIFY_FF`/`FV`/`VF`/`VV`, and `B_ARGFIRSTVAR` stands inside a compound only (S13LV6).
function _argp_fresh_var!(ld::PL_local_data{T}, a::argp_t{T}, i::Int)::Nothing where {T}
    if a.form == ARGP_GLOBAL
        ld.gstack[a.pos] = word(0)                  # setVar(*ARGP)
        ld.slots[i] = makeRefG(a.pos)               # varFrame(FR, n) = makeRefG(ARGP)
    elseif a.form == ARGP_SLOT
        error("_argp_fresh_var!: a first variable is written into a global cell only")
    else
        error("_argp_fresh_var!: read mode never writes into the caller's term")
    end
    return nothing
end

# An unbound variable where `ARGP` points (upstream's `setVar(*ARGP)`): the argument cell itself on
# the global stack (L1c), the slot itself in a frame: a local variable, no global cell (S13LV5).
function _argp_void!(ld::PL_local_data{T}, a::argp_t{T})::Nothing where {T}
    if a.form == ARGP_GLOBAL
        ld.gstack[a.pos] = word(0)
    elseif a.form == ARGP_SLOT
        ld.slots[a.pos + 1] = word(0)
    else
        error("_argp_void!: read mode never writes into the caller's term")
    end
    return nothing
end

# `ARGP + n`.
_argp_add(a::argp_t{T}, n::Int) where {T} = argp_t{T}(a.form, a.pos + n, a.term)

# ORIGINAL (f3-2; Q2): H_LIST_FF's `'[|]'/2` against a stack `$expr/3` at `q`, on its CELLS: its
# head cell bound to or compared with `'[|]'` (`_unify_const_loc`), then slots `a` and `b` take its
# two argument cells as H_LIST_FF takes a list cell's (`_slot_from_cell!`) — so `H` and `T` are the
# caller's cells. False: no match (another functor, or a head that is no `'[|]'`).
"H_LIST_FF's `\$expr/3` cross-match on the cells of the compound at `q`; whether it matched."
function _hlistff_cross!(
    ld::PL_local_data{T}, gd::PL_global_data{T}, q::Int, a::Int, b::Int
)::Bool where {T}
    f = ld.gstack[q]
    (nameFunctor(ld.functors, f) == ld.atom_dexpr && arityFunctor(ld.functors, f) == 3) ||
        return false
    _unify_const_loc(ld, q + 1, gd.atom_dot) || return false    # bound, or bindConst
    _slot_from_cell!(ld, a, q + 2)
    _slot_from_cell!(ld, b, q + 3)
    return true
end

# `deRef2(ARGP, p)` on the WORDS (L1c): where ARGP's value lives — `DREF_CELL`: an unbound cell or slot,
# its location in the second word; `DREF_WORD`: an atom, a compound or (L1d step 4) a small integer, its
# word — every reader of it tests for a compound first; `DREF_TERM`: a value
# with no word form (a value-table word, a `SLOT_VALUE`): no compound, no unbound cell.
"`_argp_deref_word`: an unbound cell at the location returned (negative: a slot)."
const DREF_CELL = 0x01
"`_argp_deref_word`: an atom or a compound, the word returned."
const DREF_WORD = 0x02
"`_argp_deref_word`: a value with no word form (no compound, no unbound cell)."
const DREF_TERM = 0x03
"`_argp_deref_word`: an attributed variable (AV1; pl-data.h `TAG_ATTVAR`), its cell's position in the second word — `canBind`, not `isVar`."
const DREF_ATTVAR = 0x04

# ORIGINAL: upstream's `deRef2(ARGP, p)` (pl-data.h) on the words of a slot or a cell (L1c). Since AV1
# (audit D-0122 condition 1) an attributed variable has its own outcome and a global cell's value with
# no word form is ASSERTED to be a value-table word, where any unknown word was `DREF_TERM`; a slot's
# word with no word form is asserted to be `SLOT_VALUE` or a value-table word, as in `_deref_loc`
# (audit D-0150 item 4). The word 0 in a slot is an unbound LOCAL variable (S13LV2): its negative location, as `_deref_loc`'s, is
# carried in the second word, read back with `reinterpret(Int, w)`. (A slot never holds an
# attributed variable's word: `linkValI` gives a reference to it.)
"ARGP dereferenced on the words: `(DREF_CELL, position)`, `(DREF_WORD, word)`, `(DREF_ATTVAR, position)` or `(DREF_TERM, 0)`."
@inline function _argp_deref_word(
    ld::PL_local_data{T}, a::argp_t{T}
)::Tuple{UInt8, word} where {T}
    if a.form == ARGP_SLOT
        w = ld.slots[a.pos + 1]
        if !isRef(w)
            (isAtomW(w) || _is_gcompound(w) || isTaggedIntW(w)) && return (DREF_WORD, w)
            isVar(w) && return (DREF_CELL, reinterpret(word, -(a.pos + 1)))   # a local variable: its location (S13LV2)
            (w == SLOT_VALUE || _is_vword(w)) || throw(_slot_word_error(w))   # asserted (D-0150)
            return (DREF_TERM, word(0))
        end
        p = unRef(w)
    elseif a.form == ARGP_GLOBAL
        p = a.pos
    else
        return (DREF_TERM, word(0))
    end
    while true
        c = ld.gstack[p]
        isVar(c) && return (DREF_CELL, word(p))
        if isRef(c)
            p = unRef(c)
        elseif isAtomW(c) || _is_gcompound(c) || isTaggedIntW(c)
            return (DREF_WORD, c)
        elseif isAttVar(c)                          # an attributed variable (AV1)
            return (DREF_ATTVAR, word(p))
        else                                        # a value-table word, asserted (AV1)
            _is_vword(c) || throw(_cell_word_error(p, c))
            return (DREF_TERM, word(0))
        end
    end
end

# ORIGINAL: upstream's `varFrame(FR, n) = (needsRef(*p) ? makeRefG(p) : *p)` (pl-vmi.c H_LIST_FF) for
# slot `i` and global cell `p` (L1c): the cell's own word when it is an atom, a compound, a small
# integer (L1d step 4) or a reference; else a reference to the cell (an unbound cell, or a value-table
# word: no slot holds one).
"Slot `i` takes global cell `p`'s word, or a reference to the cell (pl-vmi.c H_LIST_FF)."
@inline function _slot_from_cell!(ld::PL_local_data, i::Int, p::Int)::Nothing
    c = ld.gstack[p]
    ld.slots[i] =
        (isRef(c) || isAtomW(c) || _is_gcompound(c) || isTaggedIntW(c)) ? c : makeRefG(p)
    return nothing
end

# h_const's outcomes on the words (`_h_const_word!`): matched or bound, failed, or undecided.
"`_h_const_word!`: the slot's word is the constant, or a cell it reaches was bound to it."
const H_CONST_MATCH = Int8(1)
"`_h_const_word!`: the slot's word reaches another constant (`CLAUSE_FAILED`)."
const H_CONST_FAIL = Int8(0)
"`_h_const_word!`: the slot's word reaches a value with no word form yet: decide on terms."
const H_CONST_TERMS = Int8(-1)

# PORT: pl-vmi.c h_const as _h_const_word!
# (its test and binding, on the words)
# DIVERGES, transitional (L1b stage C6b): decided on the WORDS when argument slot `i` holds its word
# form — a reference to a cell, followed through the cells it is bound to (`deRef`), or an atom
# word: `*k == c` matches; an unbound cell is bound (`bindConst`, pl-attvar.h `varBindConst`:
# `*p = c`, trailed when `p < mark_bar` — `<=` here, `gTop` being the last cell in use, as
# `Trail!` trails a cell); any other atom word, and a compound (L1c), fails. A value-table word (a value with no word form
# yet) and a `SLOT_VALUE` slot are UNDECIDED: the VM decides on their values (`_argp_unify_const`).
"h_const on slot `i`'s words for the constant word `c` (an atom or, L1d step 4, a tagged integer): `H_CONST_MATCH`, `H_CONST_FAIL` or `H_CONST_TERMS`."
@inline function _h_const_word!(ld::PL_local_data, i::Int, c::word)::Int8
    w = ld.slots[i]
    isRef(w) && return _h_const_cell!(ld, unRef(w), c)
    w == c && return H_CONST_MATCH
    (isAtomW(w) || _is_gcompound(w) || isTaggedIntW(w)) && return H_CONST_FAIL
    return H_CONST_TERMS                                            # SLOT_VALUE
end

# PORT: pl-vmi.c h_const as _h_const_cell!
# (its test and binding from global cell `p`: `deRef(ARGP)` through the cells)
# DIVERGES: as `_h_const_word!`; since L1d step 4 a constant is an atom word OR a tagged integer
# (`H_SMALLINT`'s operand), so a tagged word that is not `c` fails as an atom does (two different
# small integers, or a small integer and an atom, never unify); also the VM's read-mode cursor into
# a compound on the stack (`ARGP_GLOBAL`), which went through terms before.
"h_const from global cell `p` for the constant word `c`: `H_CONST_MATCH`, `H_CONST_FAIL` or `H_CONST_TERMS`."
@inline function _h_const_cell!(ld::PL_local_data, p::Int, c::word)::Int8
    while true
        k = ld.gstack[p]
        k == c && return H_CONST_MATCH                              # *k == c
        if needsRef(k)                                              # canBind(*k) (AV1: or attributed)
            bindConst(ld, p, c)                                     # bindConst(k, c)
            return H_CONST_MATCH
        elseif isRef(k)
            p = unRef(k)
        elseif isAtomW(k) || _is_gcompound(k) || isTaggedIntW(k)
            return H_CONST_FAIL
        else                                                        # a value-table word,
            _is_vword(k) || throw(_cell_word_error(p, k))           # asserted (AV1)
            return H_CONST_TERMS
        end
    end
end

# The argument stack's height back to what query `q` saved (`aTop = QF->aSave`).
function _reset_argument_stack!(ld::PL_local_data{T}, q::queryFrame{T})::Nothing where {T}
    ld.aTop = q.aSave
    return nothing
end

# Upstream's `LD->slow_unify`: whether a body unification calls `=/2`. The CACHED field (VMIC1), set by
# `updateAlerted` from `!PLFLAG_VMI_BUILTIN || occurs_check != OCCURS_CHECK_FALSE` (pl-wam.c:216-220) where
# upstream runs it: `debugmode` (debug/0, nodebug/0: src/pl-trace.jl), the occurs_check flag's setter
# (`setOccursCheck`, src/os/pl-prologflag.jl), `notrace`/`restoretrace` and `resetProlog` (src/pl-pro.jl). The flag is not
# read here: `set_prolog_flag(vmi_builtin, false)` alone leaves body unification inline, as swipl's does.
_slow_unify(ld::PL_local_data)::Bool = ld.slow_unify

# ── the registers, saved and loaded (condition 3) ────────────────────────────────────────────────
# Write the run loop's `FR`, `ARGP` and `PC` into query `qid`'s record (`SAVE_REGISTERS`).
function _save_registers!(
    ld::PL_local_data{T}, qid::Int, fr::Int, argp::argp_t{T}, pcc::Vector{code},
    pcl::Vector{T},
    pc::Int
)::Nothing where {T}
    q = ld.queries[QueryFromQid(ld, qid)]
    q.registers_fr = fr
    q.registers_argp = argp
    q.registers_pc = Code{T}(pcc, pcl, pc)
    return nothing
end

# Read them back, clearing `registers.fr` (`LOAD_REGISTERS`).
function _load_registers!(
    ld::PL_local_data{T}, qid::Int
)::Tuple{Int, argp_t{T}, Vector{code}, Vector{T}, Int} where {T}
    q = ld.queries[QueryFromQid(ld, qid)]
    fr = q.registers_fr
    q.registers_fr = 0
    pc = q.registers_pc
    return (fr, q.registers_argp, pc.codes, pc.literals, pc.pc)
end

# PORT: pl-wam.c SAVE_REGISTERS
# DIVERGES: a macro over the run loop's locals, as upstream's; the work is `_save_registers!`, a
# function the static-analysis gate checks. `PC` is three locals (`PCc`, `PCl`, `PC`), and the query
# record is found by position (`QueryFromQid`).
"Save the run loop's registers into query `qid` (pl-wam.c), before calling out of the VM."
macro SAVE_REGISTERS(qid)
    return esc(:(_save_registers!(ld, $qid, FR, ARGP, PCc, PCl, PC)))
end

# PORT: pl-wam.c LOAD_REGISTERS
# DIVERGES: as `SAVE_REGISTERS`: the work is `_load_registers!`.
"Load the run loop's registers from query `qid` (pl-wam.c), after calling out of the VM."
macro LOAD_REGISTERS(qid)
    return esc(:((FR, ARGP, PCc, PCl, PC) = _load_registers!(ld, $qid)))
end

# PORT: pl-vmi.c FASTCOND_FAILED
# DIVERGES: `LD->fast_condition` is an index into the running clause's code (0 for NULL): a fast
# condition holds no call, so the code registers are that clause's.
"A test compiled inline failed (pl-vmi.c): in a fast condition jump to its else branch, else `BODY_FAILED`."
macro FASTCOND_FAILED()
    return esc(
        quote
            if ld.fast_condition == 0
                @goto shallow_backtrack             # BODY_FAILED
            else
                PC = ld.fast_condition
                ld.fast_condition = 0
                @goto next_instruction
            end
        end
    )
end

# PORT: pl-vmi.c A_VAR_TAGGED_INT
# SYNC: 11.1.0 af9e2e7e
# DIVERGES: on the words (`_deref_loc`); the pool of numbers grows by itself, so there is no test for a full stack.
"Push the variable at `offset` and go to the next instruction if it is a tagged integer (pl-vmi.c); else fall through."
macro A_VAR_TAGGED_INT(offset)
    return esc(
        quote
            avt_i = varFrameP(ld.frames[FR].base, $offset) + 1      # Word _p = varFrameP(FR, offset)
            avt_k, avt_w, _ = _deref_loc(ld, -avt_i)                # deRef(_p)
            if avt_k == DU_VALUE && isTaggedIntW(avt_w)
                avt_n = _number_alloc!(ld)          # Number _n = LD->arith.stack.top++
                avt_n.i = valInt(avt_w)
                avt_n.type = V_INTEGER
                @goto next_instruction
            end
        end
    )
end

# PORT: pl-vmi.c TYPE_TEST
# DIVERGES: a macro over the run loop's locals, as upstream's (the `O_DEBUGGER` form, pl-vmi.c:3256-3265
# at 18168e629eab, VMIB1): `functor` is the predicate's name as a `Symbol` (arity 1), handed to the helper
# label `debug_pred1` in `dp1_f` with the operand's slot position in `dp1_p` when `vmi_builtin` is false
# (`set_prolog_flag/2` and `debug/0` clear the flag). On the WORDS (f3b-5b): `test` is the FLI test of the same
# pl-data.h macro on a term reference (`PL_is_integer` … `PL_is_callable`: `deRef(p); test(*p)` on
# `_deref_loc`) — the operand's slot `i` is term reference `i - 1`, so `varFrameP(FR, n)` itself.
# DIVERGES (representation): the test is forced inline (`@inline` at the call) — upstream's TYPE_TEST and its
# tests are macros (pl-vmi.c, pl-data.h); without it AV1's larger `_deref_loc` made six of them out-of-line
# calls (evidence: lk-channel A-0109 jt-trace.md).
"The body of a type-test instruction (pl-vmi.c `TYPE_TEST`): `test` the variable at the operand."
macro TYPE_TEST(functor, test)
    return esc(
        quote
            tt_p = varFrameP(ld.frames[FR].base, Int(PCc[PC]))   # Word p = varFrameP(FR, (int)*PC++)
            PC += 1
            if !truePrologFlag(ld, PLFLAG_VMI_BUILTIN)       # unlikely(!truePrologFlag(PLFLAG_VMI_BUILTIN))
                dp1_f = $functor                            # VMH_GOTO(debug_pred1, functor, p)
                dp1_p = tt_p
                @goto debug_pred1
            end
            tt_v = @inline $test(ld, tt_p)                  # deRef(p); if ( test(*p) )
            tt_v && @goto next_instruction
            @FASTCOND_FAILED
        end
    )
end

# PORT: pl-vmi.c ENSURE_LOCAL_SPACE
# DIVERGES: in positions. Its `ifnot` is `THROW_EXCEPTION` (`@goto b_throw`): the overflow is the
# pending `resource_error` (since V5d).
"Make room for `n` positions above `lTop`, saving the registers around the growth (pl-vmi.c)."
macro ENSURE_LOCAL_SPACE(n)
    return esc(
        quote
            if ld.lTop > ld.lMax || !hasLocalSpace(ld, $n)
                @SAVE_REGISTERS(QID)
                els_rc = growLocalSpace(ld, $n, ALLOW_SHIFT)
                @LOAD_REGISTERS(QID)
                if els_rc != BOOLEX_TRUE
                    raiseStackOverflow(ld, els_rc)
                    @goto b_throw
                end
            end
        end
    )
end

# PORT: pl-vmi.c ENSURE_GLOBAL_SPACE
# (this one macro also holds upstream's ENSURE_STACK_SPACE and GROW_STACK_SPACE, quoted below: one Julia definition cannot carry
# three PORT markers, a marker needs a definition of its own, MARKER-ORPHAN)
# GC-POINT pl-vmi.c:220-235 (G1-C3: the VM's allocation safe point)
#   #define ENSURE_GLOBAL_SPACE(cells, onchange) \
#           ENSURE_STACK_SPACE(cells, 0, onchange)
#   #define ENSURE_STACK_SPACE(g, t, onchange) \
#           if ( !hasStackSpace(g, t) )                     \
#           { GROW_STACK_SPACE(g, t);                       \
#             onchange;                                     \
#           }
#   #define GROW_STACK_SPACE(g, t) \
#           do \
#           { bool __rc;                                    \
#             SAVE_REGISTERS(QID);                          \
#             __rc = ensureStackSpace(g, t);                \
#             LOAD_REGISTERS(QID);                          \
#             if ( __rc != true )                           \
#               THROW_EXCEPTION;                            \
#           } while(0)
# DIVERGES: in cells; `hasStackSpace` is the kernel's (src/pl-alloc.jl); `t` is 0 (ENSURE_GLOBAL_SPACE's): the trail's `BIND_TRAIL_SPACE`
# entries are asked for. `ensureStackSpace(g, t)` is `ensureGlobalSpace(ld, g, ALLOW_GC, site)` (pl-gc.h:95 `ensureStackSpace_ex(g, t,
# ALLOW_GC)`): `considerGarbageCollect` decides on a collection, then the limit is checked; `site` names the VMI (recorded under `gc_force`,
# as at every ALLOW_GC site). `onchange` re-derives what was read before the call (`deRef2(ARGP, p)`, `deRef2(TrieCurrentP, p)`): a
# collection moves the global cells; the slots of the local stack stay where they are, so upstream's `k = varFrameP(FR, …)` onchanges
# (B_FIRSTVAR, B_UNIFY_FIRSTVAR, B_UNIFY_FC) have nothing to redo here: their slot is computed after the call or stays valid. `ARGP` is
# reloaded by LOAD_REGISTERS. In an outlined T_* body (T27) the reloaded registers are the function's own: the trie VMIs keep `ARGP` in
# the local frame. FAKE_GC (pl-vmi.c:238-251, a debugging macro without a user) is `gc_force` at the ALLOW_GC sites.
"Make room for `n` global cells, letting the stack collector run first; on failure the overflow is raised and the VM throws (pl-vmi.c)."
macro ENSURE_GLOBAL_SPACE(n, site, onchange...)
    return esc(
        quote
            if !hasStackSpace(ld, $n)               # if ( !hasStackSpace(g, t) )
                @SAVE_REGISTERS(QID)
                egs_rc = ensureGlobalSpace(ld, $n, ALLOW_GC, $site)   # __rc = ensureStackSpace(g, t);
                @LOAD_REGISTERS(QID)
                egs_rc || @goto b_throw             # if ( __rc != true ) THROW_EXCEPTION;
                $(onchange...)                      # onchange;
            end
        end
    )
end

# ── the T_* instruction bodies, outlined from the run loop (T27, audit D-0563) ───────────────────
# ORIGINAL (T27): the code each of pl-vmi.c's compiled-trie instructions runs (:6134-6662 at 18168e62) is a `@noinline` function,
# each called from its own label of `PL_next_solution_guarded`; the labels, their order, their `# PORT:` markers and the operand
# reads (`*PC++`) stay in the run loop. MEASURED (evidence/EVID/sa3_diag3.md): JET's time on the run loop grows with the
# statements of that one function, and the ~27 T_* bodies inline cost x1.53 of the static analysis. Each body is moved as it
# was — its statements, its variable names, the run loop's register names (`QID`, `FR`, `ARGP`, `PCc`, `PCl`, `PC`) as
# arguments where a macro of the loop reads them — and returns the exit it took as a status the loop's `t_status` label
# dispatches on: `_TS_NEXT` (`next_instruction`, or the label's own successor), `_TS_UNIFY_BACKTRACK` (CLAUSE_FAILED),
# `_TS_THROW` (THROW_EXCEPTION). The `@ENSURE_*_SPACE` macros keep their `@goto b_throw`: a body using one ends with that label.
# DIVERGES (representation): `@SAVE_REGISTERS`/`@LOAD_REGISTERS` inside a body load the registers into the body's arguments,
# not the loop's locals; they are the values saved (nothing between writes a query's `registers_*` but its own
# `_save_registers!`, and positions are indices: no stack shift moves them), so the loop's `FR`, `ARGP`, `PCc`, `PCl` and
# `PC` are what `LOAD_REGISTERS` would have given it.
const _TS_NEXT = 0
const _TS_UNIFY_BACKTRACK = 1
const _TS_THROW = 2

# ORIGINAL (T27): pl-vmi.c TRIE_TRY's T_TRY_* head (:6249, :6389, :6482, :6493, :6504, :6552, :6563, :6595, :6609 at 18168e62), outlined.
# `tt_skip` is `*PC++`, read by the label; `PC` is the loop's after that read.
"The body of a T_TRY_* instruction: `ENSURE_LOCAL_SPACE(SIZEOF_CHOICE)` and `TRIE_TRY` (pl-vmi.c); a `_TS_*` status."
@noinline Base.@constprop :none function _vmi_t_try!(
    ld::PL_local_data{T},
    @nospecialize(QID::Int),
    @nospecialize(FR::Int),
    ARGP::argp_t{T},
    @nospecialize(PCc::Vector{code}),
    PCl::Vector{T},
    @nospecialize(PC::Int),
    @nospecialize(tt_skip::Int)
)::Int where {T}
    @ENSURE_LOCAL_SPACE(SIZEOF_CHOICE)
    _trie_try!(ld, FR, PC + tt_skip)                # TRIE_TRY
    return _TS_NEXT
    @label b_throw                                  # ENSURE_LOCAL_SPACE's THROW_EXCEPTION
    return _TS_THROW
end

# ORIGINAL (T27): the body pl-vmi.c T_TRIE_GEN2 and T_TRIE_GEN3 share (:6134-6199 at 18168e62; the run loop's `t_trie_gen`),
# outlined; `tg_base` is the frame's position, `tg_ar` the arity of `+/n`, `nil_w` the run loop's word of `[]`. Its notes are
# at the labels T_TRIE_GEN2 and t_trie_gen.
"The body of T_TRIE_GEN2/3 (pl-vmi.c) for the trie frame `FR`: a `_TS_*` status."
@noinline Base.@constprop :none function _vmi_t_trie_gen!(
    ld::PL_local_data{T},
    @nospecialize(QID::Int),
    @nospecialize(FR::Int),
    ARGP::argp_t{T},
    @nospecialize(PCc::Vector{code}),
    PCl::Vector{T},
    @nospecialize(PC::Int),
    @nospecialize(tg_base::Int),
    @nospecialize(tg_ar::Int),
    @nospecialize(nil_w::word)
)::Int where {T}
    tg_nvars =
        Int(((ld.frames[FR].clause::ClauseRef{T}).clause::Clause{T}).prolog_vars) -
        TRIE_VAR_OFFSET
    @ENSURE_GLOBAL_SPACE(4 + 1 + tg_ar, :T_TRIE_GEN)
    tg_s = allocGlobalCells!(ld, 4)                 # the four state cells
    ld.gstack[tg_s] = nil_w                         # *TrieTermP = ATOM_nil
    ld.gstack[tg_s + 1] = consInt(1)                # *TrieOffset = consInt(1)
    ld.gstack[tg_s + 2] = nil_w                     # *TrieArgStackP = ATOM_nil
    ld.gstack[tg_s + 3] = consInt(-1)               # *TrieSavedP = consInt(-1)
    for tg_i in 0:3
        ld.slots[argFrameP(tg_base, TRIE_ARGS + tg_i) + 1] = makeRefG(tg_s + tg_i)
    end
    for tg_i in 1:tg_nvars                          # for( ; nvars-- > 0; vp++) setVar(*vp)
        ld.slots[argFrameP(tg_base, TRIE_VAR_OFFSET - 1 + tg_i) + 1] = word(0)
    end
    tg_ap = _alloc_compound!(ld, _functor_plus(ld, tg_ar), tg_ar)  # ap[0] = FUNCTOR_plus1/2; setVar(ap[1..])
    for tg_i in 1:tg_ar                             # unify_ptrs(&ap[i], argFrameP(FR, i), 0)
        unify_ptrs_cells(ld, tg_ap + tg_i, -(argFrameP(tg_base, tg_i) + 1))
    end
    ld.gstack[tg_s] = consPtr(tg_ap, TAG_COMPOUND | STG_GLOBAL)    # *TrieTermP = consCompound(ap)
    return _TS_NEXT                     # (next_instruction)
    @label b_throw                                  # ENSURE_GLOBAL_SPACE's THROW_EXCEPTION
    return _TS_THROW
end

# ORIGINAL (T27): the body of pl-vmi.c T_FUNCTOR (:6254-6304 at 18168e62), outlined; `tf_f` is the operand `f`, read by the
# label. Its port notes are at the label T_FUNCTOR.
"The body of T_FUNCTOR (pl-vmi.c) for the trie frame `FR` and the functor word `tf_f`: a `_TS_*` status."
@noinline Base.@constprop :none function _vmi_t_functor!(
    ld::PL_local_data{T},
    @nospecialize(QID::Int),
    @nospecialize(FR::Int),
    ARGP::argp_t{T},
    @nospecialize(PCc::Vector{code}),
    PCl::Vector{T},
    @nospecialize(PC::Int),
    @nospecialize(tf_f::word)
)::Int where {T}
    tf_k, tf_w, tf_p = _trie_deref_current(ld, FR)  # deRef2(TrieCurrentP, p)
    if tf_k == DU_CELL || tf_k == DU_ATTVAR         # if ( canBind(*p) )
        tf_ar = arityFunctor(ld.functors, tf_f)
        @ENSURE_GLOBAL_SPACE(
            1 + tf_ar + 4 + 6,
            :T_FUNCTOR,
            begin
                tf_k, tf_w, tf_p = _trie_deref_current(ld, FR)   # onchange: deRef2(TrieCurrentP, p)
            end
        )     # 4 extra for the '$targp'/3 cell
        tf_ap = allocGlobalCells!(ld, 1 + tf_ar)    # ap = gTop; gTop += 1+arity
        tf_c = consPtr(tf_ap, TAG_COMPOUND | STG_GLOBAL)   # c = consCompound(ap)
        _trie_push_argp!(ld, FR)                    # TriePushArgP()
        gen_assign(ld, _trie_state_cell(ld, FR, 0), tf_c)  # *TrieTermP = c
        ld.gstack[_trie_state_cell(ld, FR, 1)] = consInt(1)   # *TrieOffset = consInt(1)
        ld.gstack[tf_ap] = tf_f                     # *ap++ = f; the arguments are unbound (allocGlobalCells!)
        bindConst(ld, tf_p, tf_c)                   # bindConst(p, c)
        return _TS_NEXT                     # (next_instruction)
    end
    if tf_k == DU_WORD && _is_gcompound(tf_w)       # if ( isTerm(*p) )
        if ld.gstack[valPtr(tf_w)] == tf_f          # if ( term->definition == f )
            @ENSURE_GLOBAL_SPACE(
                4,
                :T_FUNCTOR,
                begin
                    tf_k, tf_w, tf_p = _trie_deref_current(ld, FR)   # onchange: deRef2(TrieCurrentP, p)
                end
            )
            _trie_push_argp!(ld, FR)                # TriePushArgP()
            gen_assign(ld, _trie_state_cell(ld, FR, 0), tf_w)  # *TrieTermP = *p
            ld.gstack[_trie_state_cell(ld, FR, 1)] = consInt(1)   # *TrieOffset = consInt(1)
            return _TS_NEXT                     # (next_instruction)
        end
    end
    return _TS_UNIFY_BACKTRACK                      # CLAUSE_FAILED
    @label b_throw                                  # ENSURE_GLOBAL_SPACE's THROW_EXCEPTION
    return _TS_THROW
end

# ORIGINAL (T27): the body of pl-vmi.c T_POPN (:6317-6334 at 18168e62), outlined; `tpn_n` is the operand `n`, read by the label.
"The body of T_POPN (pl-vmi.c) for the trie frame `FR`: pop `tpn_n` argument-stack entries and step to the next argument."
@noinline Base.@constprop :none function _vmi_t_popn!(
    ld::PL_local_data, @nospecialize(FR::Int), @nospecialize(tpn_n::Int)
)::Nothing
    _trie_save_state!(ld, FR)                       # TrieSaveState()
    while tpn_n > 0                                 # while(n-->0) TriePopArgP()
        _trie_pop_argp!(ld, FR)
        tpn_n -= 1
    end
    _trie_next_arg!(ld, FR)                         # TrieNextArg()
    return nothing                                  # (next_instruction)
end

# ORIGINAL (T27): the body of pl-vmi.c T_VAR (:6342-6380 at 18168e62), outlined; `tv_n` is the operand `offset`, read by the
# label (the run loop read it inside `TrieVarP`). Its port notes are at the label T_VAR.
"The body of T_VAR (pl-vmi.c) for the trie frame `FR`: a `_TS_*` status."
@noinline Base.@constprop :none function _vmi_t_var!(
    ld::PL_local_data{T},
    @nospecialize(QID::Int),
    @nospecialize(FR::Int),
    ARGP::argp_t{T},
    @nospecialize(PCc::Vector{code}),
    PCl::Vector{T},
    @nospecialize(PC::Int),
    @nospecialize(tv_n::Int)
)::Int where {T}
    tv_v = _trie_var_slot(ld, FR, tv_n)             # Word vp = TrieVarP(offset)
    if isVar(ld.slots[tv_v])                        # if ( isVar(*vp) )
        _bind_const!(ld, -tv_v, _link_val_loc!(ld, _trie_deref_current(ld, FR)))
    else
        @SAVE_REGISTERS(QID)
        tv_ok = unify_ptrs_cells(ld, -tv_v, _trie_current(ld, FR))   # unify_ptrs(vp, TrieCurrentP, ALLOW_GC)
        @LOAD_REGISTERS(QID)
        if !tv_ok
            ld.exception_term != 0 && return _TS_THROW  # THROW_EXCEPTION
            return _TS_UNIFY_BACKTRACK              # CLAUSE_FAILED
        end
    end
    _trie_next_arg!(ld, FR)                         # TrieNextArg()
    return _TS_NEXT                     # (next_instruction)
end

# ORIGINAL (T27): the body of pl-vmi.c T_ATTVARA (:6394-6448 at 18168e62), outlined; `ta_n` is the operand `offset`, read by the
# label. Its port notes are at the label T_ATTVARA.
"The body of T_ATTVARA (pl-vmi.c) for the trie frame `FR`: a `_TS_*` status."
@noinline Base.@constprop :none function _vmi_t_attvara!(
    ld::PL_local_data{T},
    @nospecialize(QID::Int),
    @nospecialize(FR::Int),
    ARGP::argp_t{T},
    @nospecialize(PCc::Vector{code}),
    PCl::Vector{T},
    @nospecialize(PC::Int),
    @nospecialize(ta_n::Int)
)::Int where {T}
    @ENSURE_GLOBAL_SPACE(6 + 4 + 6, :T_ATTVARA)
    ta_v = _trie_var_slot(ld, FR, ta_n)             # Word vp = TrieVarP(offset)
    if isVar(ld.slots[ta_v])                        # first encounter
        ta_gp = allocGlobalCells!(ld, 6)            # gp = gTop; gTop += 6
        register_attvar(ld, ta_gp)                  # register_attvar(gp)
        ld.gstack[ta_gp + 1] = consPtr(ta_gp + 5, TAG_ATTVAR | STG_GLOBAL)    # gp[1] = consAttVar(&gp[5])
        ld.gstack[ta_gp + 2] = _functor_att3(ld)    # gp[2] = FUNCTOR_att3
        ld.gstack[ta_gp + 3] = _link_val_loc!(ld, _deref_loc(ld, _trie_current(ld, FR)))   # gp[3] = linkValI(TrieCurrentP)
        ld.gstack[ta_gp + 4] = makeRefG(ta_gp + 1)  # gp[4] = makeRefG(&gp[1]); setVar(gp[5])
        ta_tuple = consPtr(ta_gp + 2, TAG_COMPOUND | STG_GLOBAL)   # tuple = consCompound(&gp[2])
        _bind_const!(ld, -ta_v, ta_tuple)            # Trail(vp, tuple)
        _trie_push_argp!(ld, FR)                    # TriePushArgP()
        gen_assign(ld, _trie_state_cell(ld, FR, 0), ta_tuple)  # *TrieTermP = tuple
        ld.gstack[_trie_state_cell(ld, FR, 1)] = consInt(3)   # *TrieOffset = consInt(3)
        ta_k, _, ta_p = _deref_loc(ld, ta_gp + 3)   # deRef2(&gp[3], p)
        ta_k == DU_CELL && _bind_const!(ld, ta_p, makeRefG(ta_gp + 1))   # if ( isVar(*p) ) Trail(p, makeRefG(&gp[1]))
    else                                            # 2nd or later encounter
        ta_vi = valPtr(ld.slots[ta_v])             # Functor vi = valueTerm(*vp)
        @assert ld.gstack[ta_vi] == _functor_att3(ld) "T_ATTVARA: the variable holds no att/3"
        ta_cur = _trie_current(ld, FR)
        if isVar(ld.gstack[ta_cur])                 # if ( isVar(*TrieCurrentP) )
            _bind_const!(ld, ta_cur, ld.gstack[ta_vi + 2])  # Trail(TrieCurrentP, vi->arguments[1])
        else
            @SAVE_REGISTERS(QID)
            ta_ok = unify_ptrs_cells(ld, ta_vi + 1, ta_cur)  # unify_ptrs(&vi->arguments[0], TrieCurrentP, ALLOW_GC)
            @LOAD_REGISTERS(QID)
            if !ta_ok
                ld.exception_term != 0 && return _TS_THROW  # THROW_EXCEPTION
                return _TS_UNIFY_BACKTRACK          # CLAUSE_FAILED
            end
        end
        _trie_next_arg!(ld, FR)                     # TrieNextArg()
    end
    return _TS_NEXT                                 # (next_instruction)
    @label b_throw                                  # ENSURE_GLOBAL_SPACE's THROW_EXCEPTION
    return _TS_THROW
end

# ORIGINAL (T27): the body of pl-vmi.c t_attvarz (:6451-6479 at 18168e62), outlined; `tz_n` is the operand `offset`, read by
# the label, `tz_table` the helper's argument `istable`. Its port notes are at the label t_attvarz.
"The body of t_attvarz (pl-vmi.c) for the trie frame `FR`: a `_TS_*` status."
@noinline Base.@constprop :none function _vmi_t_attvarz!(
    ld::PL_local_data{T},
    @nospecialize(FR::Int),
    @nospecialize(tz_n::Int),
    @nospecialize(tz_table::Bool)
)::Int where {T}
    tz_vi = valPtr(ld.slots[_trie_var_slot(ld, FR, tz_n)])   # Functor vi = valueTerm(*vp)
    @assert ld.gstack[tz_vi] == _functor_att3(ld) "t_attvarz: the variable holds no att/3"
    _, _, tz_p2 = _deref_loc(ld, tz_vi + 1)         # deRef2(&vi->arguments[0], p2)
    _, _, tz_av = _deref_loc(ld, tz_vi + 2)         # deRef2(&vi->arguments[1], av)
    if tz_p2 != tz_av                               # read mode
        if !isVar(ld.gstack[tz_p2])
            if tz_table
                TrailAssignment!(ld, tz_p2)         # TrailAssignment(p2)
                ld.gstack[tz_p2] = ld.gstack[tz_vi + 2]     # *p2 = vi->arguments[1]: a reference
            else
                assignAttVar(ld, unRef(ld.gstack[tz_vi + 2]), _deref_loc(ld, tz_p2))  # assignAttVar(unRef(vi->arguments[1]), p2)
            end
        else
            _bind_const!(ld, tz_p2, ld.gstack[tz_vi + 2])   # Trail(p2, vi->arguments[1])
        end
    end
    return _TS_NEXT                                 # (next_instruction)
end

# ORIGINAL (T27): the body of pl-vmi.c T_FLOAT (:6509-6549 at 18168e62), outlined; it reads the operand at `PC` where the body
# did, the label steps `PC` past it on `_TS_NEXT`. Its port notes are at the label T_FLOAT.
"The body of T_FLOAT (pl-vmi.c) for the trie frame `FR`: a `_TS_*` status."
@noinline Base.@constprop :none function _vmi_t_float!(
    ld::PL_local_data{T},
    @nospecialize(FR::Int),
    @nospecialize(PCc::Vector{code}),
    PCl::Vector{T},
    @nospecialize(PC::Int)
)::Int where {T}
    tk_k, tk_w, tk_p = _trie_deref_current(ld, FR)  # deRef2(TrieCurrentP, k)
    (tk_k == DU_WORD && isFunctor(tk_w)) && return _TS_UNIFY_BACKTRACK    # past `+(Key)`: no float, no indirect, no variable
    _unify_const_loc(ld, tk_p, PCl[PCc[PC]]) || return _TS_UNIFY_BACKTRACK   # CLAUSE_FAILED
    _trie_next_arg!(ld, FR)                         # TrieNextArg()
    return _TS_NEXT                                 # (next_instruction)
end

# ORIGINAL (T27): the body of pl-vmi.c T_STRING (:6568-6592 at 18168e62), outlined; it reads the operand at `PC` where the body
# did, the label steps `PC` past it on `_TS_NEXT`. Its port notes are at the label T_STRING.
"The body of T_STRING (pl-vmi.c) for the trie frame `FR`: a `_TS_*` status."
@noinline Base.@constprop :none function _vmi_t_string!(
    ld::PL_local_data{T},
    @nospecialize(FR::Int),
    @nospecialize(PCc::Vector{code}),
    PCl::Vector{T},
    @nospecialize(PC::Int)
)::Int where {T}
    tk_k, tk_w, tk_p = _trie_deref_current(ld, FR)  # deRef2(TrieCurrentP, k)
    (tk_k == DU_WORD && isFunctor(tk_w)) && return _TS_UNIFY_BACKTRACK    # past `+(Key)`: no float, no indirect, no variable
    _unify_const_loc(ld, tk_p, PCl[PCc[PC]]) || return _TS_UNIFY_BACKTRACK   # CLAUSE_FAILED
    _trie_next_arg!(ld, FR)                         # TrieNextArg()
    return _TS_NEXT                                 # (next_instruction)
end

# ORIGINAL (T27): the body of pl-vmi.c t_const (:6640-6654 at 18168e62), outlined; `tk_c` is the helper's argument `c`. Its port
# notes are at the label t_const.
"The body of t_const (pl-vmi.c) for the trie frame `FR` and the constant word `tk_c`: a `_TS_*` status."
@noinline Base.@constprop :none function _vmi_t_const!(
    ld::PL_local_data{T}, @nospecialize(FR::Int), @nospecialize(tk_c::word)
)::Int where {T}
    tk_k, tk_w, tk_p = _trie_deref_current(ld, FR)  # deRef2(TrieCurrentP, k)
    if (tk_k == DU_WORD || tk_k == DU_VALUE) && tk_w == tk_c   # if ( *k == c )
        _trie_next_arg!(ld, FR)                     # TrieNextArg()
        return _TS_NEXT                             # (next_instruction)
    end
    if tk_k == DU_CELL || tk_k == DU_ATTVAR         # if ( canBind(*k) )
        bindConst(ld, tk_p, tk_c)                   # bindConst(k, c)
        _trie_next_arg!(ld, FR)                     # TrieNextArg()
        return _TS_NEXT                             # (next_instruction)
    end
    return _TS_UNIFY_BACKTRACK                      # CLAUSE_FAILED
end

# ── the A_* instruction bodies, outlined from the run loop (AR1, on T27's pattern) ────────────────
# ORIGINAL (AR1): the same measure as T27 (audit D-0563) applies to the arithmetic instructions: the code of the A_* labels
# that call out (`a_var_n`, `common_an`, `A_ROUNDTOWARDS_V`, `A_ADD`, `A_MUL`, `a_cmp`, `A_IS`, `A_FIRSTVAR_IS`) are `@noinline`
# functions, each called from its own label of `PL_next_solution_guarded`; the labels, their `# PORT:` markers and the operand
# reads (`*PC++`) stay in the run loop, the bodies are moved as they were (their statements, their variable names, the run loop's
# register names as arguments where a macro reads them). Each returns the exit it took as a status, the `_TS_*` values of the T_*
# bodies and four of its own, which the loop's `a_status` label dispatches on: `_TS_AR_THROW` (`AR_THROW_EXCEPTION`),
# `_TS_FASTCOND_FAILED` (`FASTCOND_FAILED`), `_TS_BODY_FAILED` (`BODY_FAILED`), `_TS_CHECK_WAKEUP` (`CHECK_WAKEUP`).
# DIVERGES (representation): as the T_* bodies: `@LOAD_REGISTERS` inside a body loads the registers into the body's arguments, not
# the loop's locals; they are the values saved (positions are indices: an evaluation that grows a stack moves none).
const _TS_AR_THROW = 3
const _TS_FASTCOND_FAILED = 4
const _TS_BODY_FAILED = 5
const _TS_CHECK_WAKEUP = 6

# ORIGINAL (AR1): pl-vmi.c a_var_n (:3892-3943 at 18168e62), outlined. `av_off` is the operand's offset, read by the label.
"The body of `A_VAR`, `A_VAR0`, `A_VAR1`, `A_VAR2` (a_var_n): push the value of the variable at `av_off`; a `_TS_*` status."
@noinline Base.@constprop :none function _vmi_a_var!(
    ld::PL_local_data{T},
    @nospecialize(QID::Int),
    @nospecialize(FR::Int),
    ARGP::argp_t{T},
    @nospecialize(PCc::Vector{code}),
    PCl::Vector{T},
    @nospecialize(PC::Int),
    @nospecialize(av_off::Int)
)::Int where {T}
    av_vi = varFrameP(ld.frames[FR].base, av_off) + 1
    av_k, av_w, _ = _deref_loc(ld, -av_vi)              # deRef2(p, p2)
    if av_k == DU_VALUE
        if isTaggedIntW(av_w)                           # isTaggedInt(*p2): speedup common case a bit
            av_n = _number_alloc!(ld)
            av_n.i = valInt(av_w)
            av_n.type = V_INTEGER
            return _TS_NEXT                             # (next_instruction)
        end
        av_v = _indirect_value(ld, av_w)
        av_nk = number_kind(av_v)
        if av_nk === NUM_INTEGER || av_nk === NUM_RATIONAL   # TAG_INTEGER
            get_rational(av_v, _number_alloc!(ld))
            return _TS_NEXT                             # (next_instruction)
        elseif av_nk === NUM_FLOAT                      # TAG_FLOAT
            av_n = _number_alloc!(ld)
            av_n.f = float_value(av_v)
            av_n.type = V_FLOAT
            return _TS_NEXT                             # (next_instruction)
        end
    end
    av_lsafe = ld.lTop                                  # intptr_t lsafe
    @SAVE_REGISTERS(QID)
    setLTop!(ld, argFrameP(ld.lTop, 1))                 # for is/2
    av_rc = false
    av_n = _number_alloc!(ld)                           # the result, pushed (pushArithStack(&result))
    av_fid = PL_open_foreign_frame(ld)
    if av_fid != 0
        av_t = new_term_ref(ld)                         # consTermRef(p)
        _slot_copy!(ld, av_t + 1, av_vi)
        # the pin's a_var_n calls evalExpression, which never touches the hardware mode (A_ENTER set the
        # flag's mode, a roundtoward set its own): the walk WITHOUT the mode scope, not
        # `evalExpression_cells` (it would put the flag's mode back inside a roundtoward).
        av_rc = _evalExpression_walk(ld, av_t, av_n)
        PL_close_foreign_frame(ld, av_fid)
    end
    setLTop!(ld, av_lsafe)
    @LOAD_REGISTERS(QID)
    av_rc || return _TS_AR_THROW                        # AR_THROW_EXCEPTION
    return _TS_NEXT                                     # (next_instruction)
end

# ORIGINAL (AR1): pl-vmi.c common_an (:3993-4003 at 18168e62), outlined; `afn_fn`/`afn_an` as the labels of A_FUNC* set them.
"The body of `A_FUNC0`, `A_FUNC1`, `A_FUNC2`, `A_FUNC` (common_an): run function `afn_fn` on `afn_an` numbers of the stack; a `_TS_*` status."
@noinline Base.@constprop :none function _vmi_a_func!(
    ld::PL_local_data{T},
    @nospecialize(QID::Int),
    @nospecialize(FR::Int),
    ARGP::argp_t{T},
    @nospecialize(PCc::Vector{code}),
    PCl::Vector{T},
    @nospecialize(PC::Int),
    @nospecialize(afn_fn::Int),
    @nospecialize(afn_an::Int)
)::Int where {T}
    @SAVE_REGISTERS(QID)
    afn_rc = ar_func_n(ld, afn_fn, afn_an)
    @LOAD_REGISTERS(QID)
    afn_rc || return _TS_AR_THROW                       # AR_THROW_EXCEPTION
    return _TS_NEXT                                     # (next_instruction)
end

# ORIGINAL (AR1): pl-vmi.c A_ROUNDTOWARDS_V (:4018-4035 at 18168e62), outlined; `arv_slot` is the operand, read by the label.
"The body of `A_ROUNDTOWARDS_V`: push the rounding mode found, set the mode the variable at `arv_slot` holds; a `_TS_*` status."
@noinline Base.@constprop :none function _vmi_a_roundtowards_v!(
    ld::PL_local_data{T},
    @nospecialize(QID::Int),
    @nospecialize(FR::Int),
    ARGP::argp_t{T},
    @nospecialize(PCc::Vector{code}),
    PCl::Vector{T},
    @nospecialize(PC::Int),
    @nospecialize(arv_slot::Int)
)::Int where {T}
    arv_loc = _deref_loc(ld, -(varFrameP(ld.frames[FR].base, arv_slot) + 1))   # deRef(p)
    arv_atom = arv_loc[1] == DU_WORD && isAtomW(arv_loc[2])
    arv_m = arv_atom ? atom_to_rounding(T, _atom_value(ld, arv_loc[2])) : 0   # atom_to_rounding(word2atom(*p), &rm)
    if arv_m != 0
        art_n = _number_alloc!(ld)
        art_n.i = Int64(fegetround())                   # n->value.i = ctx.femode = fegetround()
        art_n.type = V_INTEGER
        set_rounding(arv_m)
        return _TS_NEXT                                 # (next_instruction)
    end
    @SAVE_REGISTERS(QID)                                # the error's context is this frame's predicate
    if arv_atom
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :round), pushWordAsTermRef(ld, arv_loc))
    else
        PL_error(ld, ERR_TYPE, mk_sym(T, :atom), pushWordAsTermRef(ld, arv_loc))
    end
    popTermRef(ld)
    @LOAD_REGISTERS(QID)
    return _TS_AR_THROW                                 # resetArithStack(); THROW_EXCEPTION
end

# ORIGINAL (AR1): pl-vmi.c A_ADD (:4042-4058 at 18168e62), outlined.
"The body of `A_ADD`: add the top two numbers of the arithmetic stack; a `_TS_*` status."
@noinline Base.@constprop :none function _vmi_a_add!(
    ld::PL_local_data{T},
    @nospecialize(QID::Int),
    @nospecialize(FR::Int),
    ARGP::argp_t{T},
    @nospecialize(PCc::Vector{code}),
    PCl::Vector{T},
    @nospecialize(PC::Int)
)::Int where {T}
    aa_top = ld.arith_top                               # argvArithStack(2) + 1
    aa_a0 = ld.arith_numbers[aa_top - 1]                # argv[0]
    aa_a1 = ld.arith_numbers[aa_top]                    # argv[1]
    if aa_a0.type === V_INTEGER && aa_a1.type === V_INTEGER     # (SYNC: 11.1.0 af9e2e7e)
        aa_v, aa_ovf = Base.Checked.add_with_overflow(aa_a0.i, aa_a1.i)
        if !aa_ovf
            aa_a0.i = aa_v                              # replace the two ints by the sum
            ld.arith_top = aa_top - 1
            return _TS_NEXT                             # (next_instruction)
        end
    end
    @SAVE_REGISTERS(QID)
    aa_r = _number_alloc!(ld)                           # number r
    aa_rc = pl_ar_add(ld, ld.arith_numbers[aa_top], ld.arith_numbers[aa_top - 1], aa_r)
    @LOAD_REGISTERS(QID)
    if aa_rc
        moveNumber(ld.arith_numbers[aa_top - 1], aa_r)  # popArgvArithStack(2); pushArithStack(&r)
        ld.arith_top = aa_top - 1
        return _TS_NEXT                                 # (next_instruction)
    end
    return _TS_AR_THROW                                 # AR_THROW_EXCEPTION
end

# ORIGINAL (AR1): pl-vmi.c A_MUL (:4065-4081 at 18168e62), outlined.
"The body of `A_MUL`: multiply the top two numbers of the arithmetic stack; a `_TS_*` status."
@noinline Base.@constprop :none function _vmi_a_mul!(
    ld::PL_local_data{T},
    @nospecialize(QID::Int),
    @nospecialize(FR::Int),
    ARGP::argp_t{T},
    @nospecialize(PCc::Vector{code}),
    PCl::Vector{T},
    @nospecialize(PC::Int)
)::Int where {T}
    am_top = ld.arith_top                               # argvArithStack(2) + 1
    am_a0 = ld.arith_numbers[am_top - 1]                # argv[0]
    am_a1 = ld.arith_numbers[am_top]                    # argv[1]
    if am_a0.type === V_INTEGER && am_a1.type === V_INTEGER     # (SYNC: 11.1.0 af9e2e7e)
        am_v, am_ovf = Base.Checked.mul_with_overflow(am_a0.i, am_a1.i)
        if !am_ovf
            am_a0.i = am_v                              # replace the two ints by the product
            ld.arith_top = am_top - 1
            return _TS_NEXT                             # (next_instruction)
        end
    end
    @SAVE_REGISTERS(QID)
    am_r = _number_alloc!(ld)                           # number r
    am_rc = ar_mul(ld, ld.arith_numbers[am_top], ld.arith_numbers[am_top - 1], am_r)
    @LOAD_REGISTERS(QID)
    if am_rc
        moveNumber(ld.arith_numbers[am_top - 1], am_r)  # popArgvArithStack(2); pushArithStack(&r)
        ld.arith_top = am_top - 1
        return _TS_NEXT                                 # (next_instruction)
    end
    return _TS_AR_THROW                                 # AR_THROW_EXCEPTION
end

# ORIGINAL (AR1): pl-vmi.c CMP_FAST / CMP / a_cmp_out (:4187-4219 at 18168e62), outlined; `ac_what` is the comparison the label set,
# `ar_femode` the mode `A_ENTER` kept. `_TS_FASTCOND_FAILED` is `FASTCOND_FAILED`, which the loop's `a_status` label runs.
"The body of `A_LT` .. `A_NE` (a_cmp): compare the top two numbers, pop both, put the rounding mode back; a `_TS_*` status."
@noinline Base.@constprop :none function _vmi_a_cmp!(
    ld::PL_local_data{T}, @nospecialize(ac_what::Int), @nospecialize(ar_femode::Int)
)::Int where {T}
    ac_top = ld.arith_top                               # argvArithStack(2) + 1
    ac_n1 = ld.arith_numbers[ac_top - 1]                # Number n1 = argvArithStack(2)
    ac_n2 = ld.arith_numbers[ac_top]                    # Number n2 = n1 + 1
    # (11.1.0 leaves the instruction here for two ints, without `a_cmp_out`; the steps are the same ones)
    if ac_n1.type === V_INTEGER && ac_n2.type === V_INTEGER
        ac_i1 = ac_n1.i
        ac_i2 = ac_n2.i
        ac_rc =
            if ac_what == LT
                ac_i1 < ac_i2
            elseif ac_what == LE
                ac_i1 <= ac_i2
            elseif ac_what == GT
                ac_i1 > ac_i2
            elseif ac_what == GE
                ac_i1 >= ac_i2
            elseif ac_what == EQ
                ac_i1 == ac_i2
            else
                ac_i1 != ac_i2
            end
    elseif ac_n1.type === V_FLOAT && ac_n2.type === V_FLOAT
        ac_f1 = ac_n1.f
        ac_f2 = ac_n2.f
        ac_rc =
            if ac_what == LT
                ac_f1 < ac_f2
            elseif ac_what == LE
                ac_f1 <= ac_f2
            elseif ac_what == GT
                ac_f1 > ac_f2
            elseif ac_what == GE
                ac_f1 >= ac_f2
            elseif ac_what == EQ
                ac_f1 == ac_f2
            else
                ac_f1 != ac_f2
            end
    else
        ac_rc = ar_compare(ld, ac_n1, ac_n2, ac_what)
    end
    _number_free!(ld, 2)                                # popArgvArithStack(2)
    fegetround() != ar_femode && fesetround(ar_femode)  # AR_END()
    ac_rc && return _TS_NEXT                            # (next_instruction)
    return _TS_FASTCOND_FAILED                          # FASTCOND_FAILED
end

# ORIGINAL (AR1): pl-vmi.c A_IS (:4261-4339 at 18168e62), outlined; `ais_pos` is `argFrameP(lTop, 0)`, which the label also
# makes `ARGP`.
# CHECK_WAKEUP is made on the path that bound the left side only (pl-vmi.c:4302-4303, `a_is_ok`), as upstream; a bound left side is
# compared and goes to the next instruction or fails (S13DIVWAM). The two paths are one `_unify_const_loc` here, so which of them it is
# is asked before it, and only while a wakeup is already pending (a compare registers none).
"The body of `A_IS`: unify the argument at `ais_pos` with the number on top of the arithmetic stack; a `_TS_*` status."
@noinline Base.@constprop :none function _vmi_a_is!(
    ld::PL_local_data{T}, @nospecialize(ais_pos::Int), @nospecialize(ar_femode::Int)
)::Int where {T}
    ais_n = ld.arith_numbers[ld.arith_top]              # Number n = argvArithStack(1)
    ais_c = put_number(T, ais_n)                        # put_number(&c, n)
    _number_free!(ld, 1)                                # popArgvArithStack(1)
    fegetround() != ar_femode && fesetround(ar_femode)  # AR_END()
    ais_cmp = # !canBind(*k), with a wakeup pending from before
        ((@atomic :monotonic ld.alerted) & ALERT_WAKEUP) != 0 &&
        !_slot_can_bind(ld, ais_pos + 1)
    if _unify_const_loc(ld, -(ais_pos + 1), ais_c)      # deRef2(ARGP, k); canBind(*k): bindConst(k, c)
        ais_cmp && return _TS_NEXT                      # if ( rc ) NEXT_INSTRUCTION
        ((@atomic :monotonic ld.alerted) & ALERT_WAKEUP) != 0 && return _TS_CHECK_WAKEUP   # CHECK_WAKEUP
        return _TS_NEXT                                 # (next_instruction)
    end
    return _TS_BODY_FAILED                              # BODY_FAILED
end

# PORT: pl-vmi.c CMP_SMALLINT
# DIVERGES: a function that answers the comparison; the caller takes `NEXT_INSTRUCTION` or `FASTCOND_FAILED`.
"Whether `i1 <cmp> i2` holds, `cmp` one of `LT`, `GT`, `LE`, `GE`, `NE`, `EQ` (pl-vmi.c)."
@inline function CMP_SMALLINT(cmp::Int, i1::Int64, i2::Int64)::Bool
    cmp == LT && return i1 < i2
    cmp == GT && return i1 > i2
    cmp == LE && return i1 <= i2
    cmp == GE && return i1 >= i2
    cmp == NE && return i1 != i2
    return i1 == i2                                     # EQ
end

# ORIGINAL (AR1's form): the work of pl-vmi.c a_cmp_slow between `SAVE_REGISTERS` and `LOAD_REGISTERS`, outlined; the label steps `PC`.
"The comparison of `A_CMP_VV` (`isvv`) or `A_CMP_VI` at `PC` through `compareNumbers`; false also with the error raised (a_cmp_slow)."
@noinline Base.@constprop :none function _vmi_a_cmp_slow!(
    ld::PL_local_data{T},
    @nospecialize(QID::Int),
    @nospecialize(FR::Int),
    ARGP::argp_t{T},
    @nospecialize(PCc::Vector{code}),
    PCl::Vector{T},
    @nospecialize(PC::Int),
    @nospecialize(isvv::Bool)
)::Bool where {T}
    acs_cmp = Int(PCc[PC])
    acs_v1 = Int(PCc[PC + 1])
    acs_a2 = PCc[PC + 2]
    acs_base = ld.frames[FR].base
    acs_rc = false
    @SAVE_REGISTERS(QID)
    acs_fid = PL_open_foreign_frame(ld)
    if acs_fid != 0
        acs_t1 = varFrameP(acs_base, acs_v1)            # consTermRef(varFrameP(FR, PC[1]))
        if isvv
            acs_t2 = varFrameP(acs_base, Int(acs_a2))
            acs_rc = true
        else
            acs_t2 = PL_new_term_ref(ld)
            acs_rc = acs_t2 != 0 && PL_put_int64(ld, acs_t2, reinterpret(Int64, acs_a2))
        end
        acs_rc = acs_rc && compareNumbers(ld, acs_t1, acs_t2, acs_cmp)
        PL_close_foreign_frame(ld, acs_fid)
    end
    @LOAD_REGISTERS(QID)
    return acs_rc
end

# ORIGINAL (AR1): pl-vmi.c A_FIRSTVAR_IS (:4352-4370 at 18168e62), outlined; `afv_slot` is the operand, read by the label.
"The body of `A_FIRSTVAR_IS`: the slot `afv_slot` gets the number on top of the arithmetic stack; a `_TS_*` status."
@noinline Base.@constprop :none function _vmi_a_firstvar_is!(
    ld::PL_local_data{T},
    @nospecialize(FR::Int),
    @nospecialize(afv_slot::Int),
    @nospecialize(ar_femode::Int)
)::Int where {T}
    afv_n = ld.arith_numbers[ld.arith_top]              # Number n = argvArithStack(1)
    if _holds_payload(T, Int64) && afv_n.type === V_INTEGER     # Speedup the 99% case a bit (SYNC: 11.1.0 af9e2e7e)
        afv_c = consInt(afv_n.i)
        if valInt(afv_c) == afv_n.i
            _number_free!(ld, 1)                        # pop an int: nothing to clear
            fegetround() != ar_femode && fesetround(ar_femode)  # AR_END()
            ld.slots[varFrameP(ld.frames[FR].base, afv_slot) + 1] = afv_c   # *varFrameP(FR, *PC++) = w
            return _TS_NEXT                             # (next_instruction)
        end
    end
    afv_w = put_number(T, afv_n)                        # put_number(&w, n)
    _number_free!(ld, 1)                                # popArgvArithStack(1)
    fegetround() != ar_femode && fesetround(ar_femode)  # AR_END()
    setSlotValue!(ld, varFrameP(ld.frames[FR].base, afv_slot) + 1, afv_w)   # *varFrameP(FR, *PC++) = w
    return _TS_NEXT                                     # (next_instruction)
end

# ── cold VMI and VMH bodies, outlined from the run loop (S13LOOP, on T27's pattern) ───────────────
# ORIGINAL (S13LOOP): the error, debugger and once-per-predicate bodies of pl-vmi.c, each a `@noinline` function called from its own
# label of `PL_next_solution_guarded`; the label, its `# PORT:` marker and its port notes stay in the run loop. A term type
# outside the package image compiles the loop at its first query, and that time grows with the statements of the one function.
# A body is moved as it was. Its registers are its arguments; every exit saves them (`@SAVE_REGISTERS`) and the loop loads them, at the
# call or at `c_status`, so a body that moves `FR` or `PC` hands them back without a tuple. A `@goto` out of the body goes to a label of
# the same name at the body's end, which returns the exit as a `_CS_*` status.
const _CS_DONE = 0          # the label's own successor (at `c_status`: next_instruction)
const _CS_THROW = 1         # THROW_EXCEPTION
const _CS_BACKTRACK = 2     # deep_backtrack (FRAME_FAILED)
const _CS_CALL1 = 3         # VMI_GOTO(I_CALL1)
const _CS_DEPART = 4        # depart_or_retry_continue, with DEF read from the frame
const _CS_YIELD = 5         # SOLUTION_RETURN(debug_yield(..)): the registers stay saved
const _CS_RESUME = 6        # NEXT_INSTRUCTION in another frame or code: DEF is read from the frame (S13LOOP2)
const _CS_BODY_FAILED = 7   # shallow_backtrack (BODY_FAILED)
const _CS_MCALL = 8         # VMH_GOTO(mcall_cont, MODULE_system), of I_RESET only
const _CS_TRUST = 9         # TRUST_CLAUSE(cref), with cref read from the frame's clause
const _CS_EXIT = 10         # VMH_GOTO(exit_checking_wakeup)
const _CS_NO_CODE = typemin(Int)    # I_YIELD's THROW_EXCEPTION: its other answers are yield codes, C ints

# ORIGINAL (S13LOOP): pl-vmi.c D_BREAK (:280-371) at the pin 18168e629eab, outlined; its port notes are at the label.
# `dbk_c` is the replaced instruction, read by the label; `ar_femode` the loop's rounding mode (AR_END).
"The body of `D_BREAK` (pl-vmi.c) on the replaced instruction `dbk_c`: a `_CS_*` status, `_CS_DONE` to run it."
@noinline Base.@constprop :none function _vmi_d_break!(
    gd::PL_global_data{T},
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int,
    dbk_c::code,
    ar_femode::Int
)::Int where {T}
    ph = ld.placeholder
    if ld.fast_condition != 0
        # Upgrade fast choicepoint to real one in case the D_BREAK involves replacing the current instruction with
        # something that fails but is not itself a fast condition
        @ENSURE_LOCAL_SPACE(SIZEOF_CHOICE)          # hasLocalSpace(sizeof(struct choice))
        dbk_ch = newChoice(ld, CHP_JUMP, FR)
        setJumpChoice!(ld, dbk_ch, ld.fast_condition)
        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)    # ARGP = argFrameP(lTop, 0)
        ld.fast_condition = 0                       # LD->fast_condition = NULL
    end
    if dbk_c == I_ENTER                             # switch(c)
        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)    # enter body mode
    end
    dbk_q = ld.queries[QueryFromQid(ld, QID)]
    dbk_q.next_environment = ld.lTop                # LD->query->next_environment = lTop
    @SAVE_REGISTERS(QID)
    setLTopInBody(ld)
    dbk_a, dbk_pop = callBreakHook(ld, FR, ld.BFR, PC - 1, dbk_c)
    if dbk_a == BRK_TRACE                           # switch ( a )
        tracemode(ld, true, nothing)
    elseif dbk_a == BRK_DEBUG
        debugmode(ld, true, nothing, UInt32(0))
    end
    @LOAD_REGISTERS(QID)
    setLTop!(ld, dbk_q.next_environment)            # lTop = LD->query->next_environment
    dbk_q.next_environment = 0                      # LD->query->next_environment = NULL
    if dbk_a == BRK_CALL
        if dbk_pop != 0                             # reset arithmetic stack
            _number_free!(ld, dbk_pop)                          # popArgvArithStack(pop)
            fegetround() != ar_femode && fesetround(ar_femode)  # AR_END()
        end
        if dbk_c == I_ENTER                         # I_ENTER replaces the entire body
            PC = length(PCc)                        # PC = &cl->codes[cl->code_size-1]
        else                                        # skip the old calling instruction
            PC = stepPC(gd, Code{T}(PCc, PCl, PC - 1)).pc       # PC = stepPC(PC-1)
        end
        updateAlerted(ld)
        @goto I_CALL1                               # VMI_GOTO(I_CALL1)
    end
    updateAlerted(ld)
    dbk_a == BRK_ERROR && @goto b_throw             # VMH_GOTO(b_throw)
    if dbk_c == B_UNIFY_VAR || dbk_c == B_UNIFY_FIRSTVAR    # switch(decode(c)). SYNC 11.0.4: e256191cc
        ld.slow_unify = true                        # break on B_UNIFY_EXIT gets the unification as a call to =/2; after updateAlerted()
    end
    @SAVE_REGISTERS(QID)
    return _CS_DONE
    @label I_CALL1                                  # VMI_GOTO(I_CALL1)
    @SAVE_REGISTERS(QID)
    return _CS_CALL1
    @label b_throw                                  # THROW_EXCEPTION
    @SAVE_REGISTERS(QID)
    return _CS_THROW
end

# ORIGINAL (S13LOOP): pl-vmi.c S_UNDEF at the pin 18168e629eab, outlined; its port notes are at the label.
"The body of `S_UNDEF` (pl-vmi.c) for the undefined predicate `DEF`: a `_CS_*` status."
@noinline Base.@constprop :none function _vmi_s_undef!(
    gd::PL_global_data{T},
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int,
    DEF::Definition{T}
)::Int where {T}
    su_unknown = getUnknownModule(gd, gd.modules[DEF.module_])   # getUnknownModule(DEF->module)
    if su_unknown == UNKNOWN_ERROR
        su_caller =
            ld.frames[FR].parent != 0 ? ld.frames[ld.frames[FR].parent].predicate : nothing
        setLTop!(ld, argFrameP(ld.frames[FR].base, DEF.arity))
        newChoice(ld, CHP_DEBUG, FR)
        @SAVE_REGISTERS(QID)
        su_fid = PL_open_foreign_frame(ld)
        if su_fid != 0
            PL_error(ld, ERR_UNDEFINED_PROC, DEF, su_caller)
            PL_close_foreign_frame(ld, su_fid)
        end
        @LOAD_REGISTERS(QID)
        # enterDefinition(DEF): (void)0 upstream (pl-incl.h:1347) — "will be left in exception code"
        @goto b_throw                               # THROW_EXCEPTION
    elseif su_unknown == UNKNOWN_WARNING
        setLTop!(ld, argFrameP(ld.frames[FR].base, DEF.arity))
        @SAVE_REGISTERS(QID)
        su_fid = PL_open_foreign_frame(ld)
        if su_fid != 0
            su_pred = PL_new_term_ref(ld)
            if su_pred != 0 &&                      # (pred=PL_new_term_ref()) &&
                unify_definition(gd, ld, MODULE_user(gd), su_pred, DEF, 0, GP_NAMEARITY)
                # print_message/2 translates the message through dwim_predicates -> `$dwim_predicate/2` (pl-dwim.c:200, src/pl-dwim.jl);
                # the call prints the warning and fails, as swipl's (test_set_flag_swipl.jl "unknown=warning" compares both messages).
                printMessage(                       # PL_FUNCTOR, FUNCTOR_error2,
                    ld, :warning,                   #   PL_FUNCTOR, FUNCTOR_existence_error2,
                    _message_term(                  #     PL_ATOM, ATOM_procedure, PL_TERM, pred,
                        ld, :error,                 #   PL_VARIABLE
                        _message_term(
                            ld, :existence_error, _err_atom(ld, mk_sym(T, :procedure)),
                            su_pred
                        ),
                        PL_new_term_ref(ld)
                    )
                )
            end
            PL_close_foreign_frame(ld, su_fid)
        end
        @LOAD_REGISTERS(QID)
        if ld.exception_term != 0
            @goto b_throw                           # THROW_EXCEPTION
        end
    end
    # UNKNOWN_FAIL, default (pl-vmi.c:3335-3339): FRAME_FAILED = GO(deep_backtrack, PL_TRACE_ACTION_NONE) (pl-wam.c:2465)
    ld.debugstatus_debugging && newChoice(ld, CHP_DEBUG, FR)        # if ( debugstatus.debugging ) newChoice(CHP_DEBUG, FR)
    @goto deep_backtrack
    @label deep_backtrack                           # FRAME_FAILED
    @SAVE_REGISTERS(QID)
    return _CS_BACKTRACK
    @label b_throw                                  # THROW_EXCEPTION
    @SAVE_REGISTERS(QID)
    return _CS_THROW
end

# ORIGINAL (S13LOOP): pl-vmi.c b_throw at the pin 18168e629eab, outlined; its port notes are at the label.
# From `lTop` to the end of the "rewritten" loop: the space for the exception, the catcher and the exception hook.
"The body of `b_throw` (pl-vmi.c) for the pending exception: the frame of the catcher, 0 when there is none."
@noinline Base.@constprop :none function _vmh_b_throw!(
    gd::PL_global_data{T},
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int
)::Int where {T}
    bt_low = argFrameP(ld.frames[FR].base, (ld.frames[FR].predicate::Definition{T}).arity)
    if ld.lTop < bt_low
        ld.lTop = bt_low
    end

    if has_emergency_space_local(ld, SIZEOF_LOCALFRAME)
        bt_fid = open_foreign_frame(ld)
    else                                            # fatal
        ld.outofstack = :local                      # LD->outofstack = (Stack)&LD->stacks.local
        outOfStack!(ld, STACK_OVERFLOW_THROW, :local)   # throws: see outOfStack!
        bt_fid = 0
    end
    # find the catching frame and try to rewrite the exception (pl-vmi.c:4995-5043 at swipl-devel 18168e629eab; since V9f the
    # catcher, since WAM2D the rewrite loop). `bt_catchfr` is declared before the loop: a `for` body is a scope of its own.
    # `uncachableException` is inlined as at b_throw_unwind (`unwind(_)`); `consTermRef(FR)` is the frame index.
    bt_catchfr = 0
    for bt_rewritten in 0:1                         # for(int rewritten=0; rewritten<=1; rewritten++)
        @SAVE_REGISTERS(QID)
        bt_catchfr = findCatcher(gd, ld, FR, ld.BFR, ld.exception_term)
        @LOAD_REGISTERS(QID)

        # Try to rewrite "normal" exceptions (decorate them with context information), at most once.
        if ld.debugstatus_suspendTrace == 0 && bt_rewritten == 0 &&     # debugstatus.suspendTrace == false && !rewritten
            uncachableException(ld, ld.exception_term) == 0 &&      # !uncachableException(exception_term)
            resourceException(ld, ld.exception_term) == 0           # !resourceException(exception_term)
            @SAVE_REGISTERS(QID)
            bt_rc = exception_hook(ld, QID, FR, bt_catchfr)
            @LOAD_REGISTERS(QID)

            if bt_rc
                PL_rewind_foreign_frame(ld, bt_fid)
                if bt_catchfr != 0
                    ld.frames[bt_catchfr].flags &= ~FR_CAUGHT  # clear((LocalFrame)valTermRef(catchfr_ref), FR_CAUGHT)
                end
                continue
            end
        end
        break
    end                                             # Ends "rewritten" loop
    QF = QueryFromQid(ld, QID)                      # may be shifted: the hook ran a query (upstream's LOAD_REGISTERS sets QF)
    PL_close_foreign_frame(ld, bt_fid)
    @SAVE_REGISTERS(QID)
    return bt_catchfr
end

# ORIGINAL (S13LOOP): pl-vmi.c b_throw_debug at the pin 18168e629eab, outlined; its port notes are at the label.
"The body of `b_throw_debug` (pl-vmi.c): report an uncaught exception; true if the tracer is to start during the unwinding."
@noinline Base.@constprop :none function _vmh_b_throw_debug!(
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int,
    bt_catchfr::Int
)::Bool where {T}
    bt_start_tracer = false                         # start_tracer = false
    if bt_catchfr == 0 &&                           # if ( !catchfr_ref &&
        !PL_same_term(ld, ld.exception_term, ld.exception_printed) &&   # !PL_same_term(exception_term, exception_printed) &&
        (ld.queries[QueryFromQid(ld, QID)].flags & PL_Q_CATCH_EXCEPTION) == 0   # isoff(QueryFromQid(QID), PL_Q_CATCH_EXCEPTION) )
        @SAVE_REGISTERS(QID)
        bt_outer = isCaughtInOuterQuery(ld, QID, ld.exception_term)
        @LOAD_REGISTERS(QID)

        if bt_outer == 0                            # uncaught exception
            @SAVE_REGISTERS(QID)
            # DIVERGES: a foreign frame of its own for the references of the messages below. In the C `printMessage` makes them inside the
            # frame `saveWakeup` opens; here `_message_term` makes them before the call, and a reference counts in the innermost frame: that
            # is the caller's of this query, whose slots end where the query begins. Its size then took in slots of the query, and the
            # stack collector followed the old words there.
            bt_mfid = if has_emergency_space_local(ld, SIZEOF_LOCALFRAME)
                open_foreign_frame(ld)
            else
                0
            end
            if PL_is_functor(ld, ld.exception_term, mk_sym(T, :error), 2) &&
                truePrologFlag(ld, PLFLAG_DEBUG_ON_ERROR)
                debugmode(ld, true, nothing, UInt32(0))     # debugmode(NULL, true, NULL, 0)
                if !trace_if_space(ld)              # see (*): the tracer starts during the unwinding
                    bt_start_tracer = true
                else
                    if !printMessage(ld, :error, ld.exception_term)
                        Sdprintf(
                            Serror(ld)::IOSTREAM,
                            "Could not print message for exception:\n\t"
                        )
                        PL_write_term(
                            _query_gd(ld), ld, Suser_error(ld)::IOSTREAM, ld.exception_term,
                            1200,
                            PL_WRT_QUOTED | PL_WRT_NEWLINE
                        )
                    end
                    PL_put_term(ld, ld.exception_printed, ld.exception_term)
                end
            elseif print_unhandled_exception(ld, QID, ld.exception_term)
                PL_put_term(ld, ld.exception_printed, ld.exception_term)
            end
            bt_mfid != 0 && PL_close_foreign_frame(ld, bt_mfid)
            @LOAD_REGISTERS(QID)
        end
    end
    @SAVE_REGISTERS(QID)
    return bt_start_tracer
end

# ORIGINAL (S13LOOP): pl-vmi.c b_throw_unwind_debug at the pin 18168e629eab, outlined; its port notes are at the label.
# `_CS_DONE` is `b_throw_resume`; at `_CS_YIELD` the loop calls `debug_yield`.
"The body of `b_throw_unwind_debug` (pl-vmi.c): unwind to `bt_catchfr` with the exception port; a `_CS_*` status."
@noinline Base.@constprop :none function _vmh_b_throw_unwind_debug!(
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int,
    bt_catchfr::Int,
    bt_outofstack::Union{Nothing, Symbol},
    bt_start_tracer::Bool,
    bt_resume::Int
)::Int where {T}
    ph = ld.placeholder
    if bt_resume == PL_TRACE_ACTION_NONE
        @assert FR == ld.environment_frame          # assert(FR == environment_frame)
    else
        FR = ld.environment_frame
    end
    while FR != 0 && (bt_catchfr == 0 || ld.frames[FR].base > ld.frames[bt_catchfr].base)
        bt_ch = findStartChoice(ld, FR, ld.BFR)
        bt_action = bt_resume
        bt_resume = PL_TRACE_ACTION_NONE
        if bt_action == PL_TRACE_ACTION_NONE
            ld.environment_frame = FR
            ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.frames[FR].base, 0), ph)   # otherwise GC sees `new' arguments
            ld.statistics.inferences += 1           # box exit, needed for GC
        end

        if bt_action == PL_TRACE_ACTION_NONE && bt_ch != 0
            bt_printed = PL_same_term(ld, ld.exception_printed, ld.exception_term)

            setLTop!(ld, ld.choices[ld.BFR].base + SIZEOF_CHOICE)   # lTop = (LocalFrame)(BFR+1)
            @SAVE_REGISTERS(QID)
            dbg_discardChoicesAfter(                # dbg_discardChoicesAfter((LocalFrame)ch, FINISH_EXTERNAL_EXCEPT)
                ld, 0, FINISH_EXTERNAL_EXCEPT, ld.choices[bt_ch].base
            )
            @LOAD_REGISTERS(QID)
            Undo!(ld, ld.choices[bt_ch].mark)
            DiscardMark(ld, ld.choices[bt_ch].mark)
            clearLocalVariablesFrame(ld, FR)
            PL_put_term(ld, ld.exception_pending, ld.exception_term)
            if bt_printed
                PL_put_term(ld, ld.exception_printed, ld.exception_term)
            end

            @SAVE_REGISTERS(QID)
            bt_action = tracePort(ld, FR, bt_ch, EXCEPTION_PORT, Code{T}(PCc, PCl, PC))
            @LOAD_REGISTERS(QID)
        end

        # trace_resume_exception:
        if bt_action == PL_TRACE_ACTION_RETRY       # switch( action )
            @SAVE_REGISTERS(QID)
            discardChoicesAfter(ld, FR, FINISH_CUT)
            resumeAfterException(ld, true, bt_outofstack)
            @LOAD_REGISTERS(QID)
            ld.frames[FR].clause = nothing
            @goto depart_or_retry_continue
        elseif bt_action == PL_TRACE_ACTION_ABORT
            @goto b_throw                           # THROW_EXCEPTION
        elseif bt_action == PL_TRACE_ACTION_YIELD
            ld.trace_yield_exception_catchfr_ref = bt_catchfr
            ld.trace_yield_exception_outofstack = bt_outofstack
            @SAVE_REGISTERS(QID)
            return _CS_YIELD                        # SOLUTION_RETURN(debug_yield(EXCEPTION_PORT))
        end
        if bt_action != PL_TRACE_ACTION_NONE        # inside if ( ch ): tracePort never answers NONE
            _reset_exception_slot!(ld, ld.exception_pending, 3)     # setVar(*valTermRef(LD->exception.pending))
        end

        # discard as much as we can from the local stack
        @SAVE_REGISTERS(QID)
        dbg_except_unwind_ltop(ld)
        dbg_except_discard_frame(ld)
        @LOAD_REGISTERS(QID)

        if bt_start_tracer
            @SAVE_REGISTERS(QID)
            bt_started = dbg_except_start_tracer(ld)
            @LOAD_REGISTERS(QID)
            if bt_started
                bt_start_tracer = false
            end
        end

        PCc = ld.frames[FR].programPointer.codes
        PCl = ld.frames[FR].programPointer.literals
        PC = ld.frames[FR].programPointer.pc
        FR = ld.frames[FR].parent
    end

    if bt_start_tracer
        Sdprintf(
            Serror(ld)::IOSTREAM,
            "Failed to print resource exception due to lack of space\n"
        )
        @SAVE_REGISTERS(QID)
        PL_write_term(
            _query_gd(ld), ld, Serror(ld)::IOSTREAM, ld.exception_term, 1200,
            PL_WRT_QUOTED | PL_WRT_NEWLINE
        )
        @LOAD_REGISTERS(QID)
    end
    @SAVE_REGISTERS(QID)
    return _CS_DONE
    @label depart_or_retry_continue                 # VMH_GOTO(depart_or_retry_continue)
    @SAVE_REGISTERS(QID)
    return _CS_DEPART
    @label b_throw                                  # THROW_EXCEPTION
    @SAVE_REGISTERS(QID)
    return _CS_THROW
end

# ORIGINAL (S13LOOP): pl-vmi.c b_throw_unwind at the pin 18168e629eab, outlined; its port notes are at the label.
"The body of `b_throw_unwind` (pl-vmi.c): unwind to `bt_catchfr` without the debugger."
@noinline Base.@constprop :none function _vmh_b_throw_unwind!(
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int,
    bt_catchfr::Int
)::Nothing where {T}
    ph = ld.placeholder
    while FR != 0 && (bt_catchfr == 0 || ld.frames[FR].base > ld.frames[bt_catchfr].base)
        ld.environment_frame = FR
        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.frames[FR].base, 0), ph)
        ld.statistics.inferences += 1               # box exit, needed for GC (Y1)

        @SAVE_REGISTERS(QID)
        dbg_discardChoicesAfter(ld, FR, FINISH_EXTERNAL_EXCEPT_UNDO)
        @LOAD_REGISTERS(QID)

        setLTop!(
            ld,
            argFrameP(ld.frames[FR].base, (ld.frames[FR].predicate::Definition{T}).arity)
        )
        while ld.fli_context != 0 && ld.fliframes[ld.fli_context].base > ld.frames[FR].base
            ld.fli_context = ld.fliframes[ld.fli_context].parent
        end
        discardFrame(ld, FR)
        if (ld.frames[FR].flags & FR_WATCHED) != 0
            @SAVE_REGISTERS(QID)
            frameFinished(ld, FR, FINISH_EXCEPT)
            @LOAD_REGISTERS(QID)
        end

        PCc = ld.frames[FR].programPointer.codes
        PCl = ld.frames[FR].programPointer.literals
        PC = ld.frames[FR].programPointer.pc
        FR = ld.frames[FR].parent
    end
    @SAVE_REGISTERS(QID)
    return nothing
end

# ORIGINAL (S13LOOP): pl-vmi.c b_throw_resume at the pin 18168e629eab, outlined; its port notes are at the label.
# `_CS_CALL1` calls the recovery goal; `_CS_DONE` ends the query, whose status the label returns.
"The body of `b_throw_resume` (pl-vmi.c): resume at the catcher `bt_catchfr`, or end the query; a `_CS_*` status."
@noinline Base.@constprop :none function _vmh_b_throw_resume!(
    gd::PL_global_data{T},
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int,
    bt_catchfr::Int,
    bt_outofstack::Union{Nothing, Symbol}
)::Int where {T}
    ph = ld.placeholder
    ld.statistics.inferences += 1                   # box exit, needed for GC (Y1)
    if bt_catchfr != 0
        @assert FR == bt_catchfr
        br_base = ld.frames[FR].base
        @SAVE_REGISTERS(QID)
        dbg_discardChoicesAfter(ld, FR, FINISH_EXTERNAL_EXCEPT_UNDO)
        @LOAD_REGISTERS(QID)
        ld.environment_frame = FR
        PL_unify(ld, argFrameP(br_base, 1), ld.exception_term)      # re-unify
        setLTop!(ld, argFrameP(br_base, 3))                         # above the catch/3
        if PL_is_functor(ld, ld.exception_term, mk_sym(T, :unwind), 1)  # (w=uncachableException(exception_term))
            if !has_emergency_space_global(ld, 3)
                fatalError(ld, "Cannot wrap abort exception\n")
                return _CS_DONE                                         # (the seam returned: the run loop ends)
            end
            br_p = _alloc_compound!(ld, FUNCTOR_drecover_and_rethrow2, 2)   # p = gTop; p[0] = FUNCTOR_…; gTop = p+3
            _cell_link!(ld, br_p + 1, argFrameP(br_base, 2) + 1)            # p[1] = argFrame(FR, 2)
            _cell_link!(ld, br_p + 2, ld.exception_term + 1)                # p[2] = w
            ld.slots[argFrameP(ld.lTop, 0) + 1] = consPtr(br_p, TAG_COMPOUND | STG_GLOBAL)  # argFrame(lTop, 0) = consPtr(p, …)
        else
            _slot_copy!(ld, argFrameP(ld.lTop, 0) + 1, argFrameP(br_base, 2) + 1)  # copy recover goal
        end
        br_exit = findCatchExit(gd)                                 # PC = findCatchExit()
        PCc = br_exit.codes
        PCl = br_exit.literals
        PC = br_exit.pc
        br_cq = ld.queries[ld.query]
        br_cq.next_environment = ld.lTop                            # LD->query->next_environment = lTop
        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 1), ph)
        @SAVE_REGISTERS(QID)
        resumeAfterException(ld, true, bt_outofstack)
        @LOAD_REGISTERS(QID)
        br_cq.next_environment = 0                                  # LD->query->next_environment = NULL
        @goto I_CALL1
    end
    QF = QueryFromQid(ld, QID)                      # may be shifted
    br_q = ld.queries[QF]
    br_q.flags |= PL_Q_DETERMINISTIC
    FR = br_q.top_frame
    ld.environment_frame = FR
    setLTop!(
        ld, argFrameP(ld.frames[FR].base, (ld.frames[FR].predicate::Definition{T}).arity)
    )

    Undo!(ld, ld.choices[br_q.choice].mark)
    DiscardMark(ld, ld.choices[br_q.choice].mark)
    br_q.foreign_frame = PL_open_foreign_frame(ld)
    br_q.exception = PL_copy_term_ref(ld, ld.exception_term)

    @SAVE_REGISTERS(QID)
    resumeAfterException(ld, (br_q.flags & PL_Q_PASS_EXCEPTION) == 0, bt_outofstack)
    @LOAD_REGISTERS(QID)
    # GC-POINT pl-vmi.c:5312-5316
    #   if ( PL_pending(SIG_GC) )
    #   { SAVE_REGISTERS(QID);
    #     garbageCollect(LD->gc.stats.request);
    #     LOAD_REGISTERS(QID);
    #   }
    #   QF = QueryFromQid(QID);  /* may be shifted: recompute */
    if pendingGcSignal(ld, SIG_GC)
        @SAVE_REGISTERS(QID)
        garbageCollect(ld, Int(ld.gc.stats.request); vmi_state_of=get_vmi_state)
        @LOAD_REGISTERS(QID)
    end
    @SAVE_REGISTERS(QID)
    return _CS_DONE
    @label I_CALL1                                  # VMI_GOTO(I_CALL1)
    @SAVE_REGISTERS(QID)
    return _CS_CALL1
end

# ORIGINAL (S13LOOP): pl-vmi.c debug_cut_call_continue at the pin 18168e629eab, outlined; its port notes are at the label.
# From `clause = ...` to `ARGP`: the cut of the frame's choice points under the debugger.
"The cut of `debug_cut_call_continue` (pl-vmi.c): discard the choice points of `FR`, keeping a debug choice point at the oldest mark."
@noinline Base.@constprop :none function _vmh_debug_cut_call!(
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int
)::Nothing where {T}
    ph = ld.placeholder
    cc_clause = (ld.frames[FR].clause::ClauseRef{T}).clause::Clause{T}
    cc_ch = findStartChoice(ld, FR, ld.BFR)
    if cc_ch != 0                                   # if ( (ch = findStartChoice(FR, BFR)) )
        cc_mark = ld.choices[cc_ch].mark            # m = ch->mark
        @SAVE_REGISTERS(QID)
        dbg_discardChoicesAfter(ld, FR, FINISH_CUT)
        @LOAD_REGISTERS(QID)
        setLTop!(ld, argFrameP(ld.frames[FR].base, Int(cc_clause.variables)))
        cc_ch = newChoice(ld, CHP_DEBUG, FR)
        ld.choices[cc_ch].mark = cc_mark            # ch->mark = m
    else
        dbg_discardChoicesAfter(ld, FR, FINISH_CUT)
        setLTop!(ld, argFrameP(ld.frames[FR].base, Int(cc_clause.variables)))
    end
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)          # ARGP = argFrameP(lTop, 0)
    @SAVE_REGISTERS(QID)
    return nothing
end

# ORIGINAL (S13LOOP): the walk after the fail port (pl-vmi.c b_failed, `LEAVE_FAILED_FRAME`), outlined; its port notes are at `yield_fail_resume`.
"Leave the failed frame `FR` after its fail port (pl-vmi.c) and make its parent the environment: a `_CS_*` status."
@noinline Base.@constprop :none function _vmh_yield_fail_resume!(
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int
)::Int where {T}
    leaveFrame(ld, FR)                          # LEAVE_FAILED_FRAME(FR)
    if (ld.frames[FR].flags & (FR_WATCHED | FR_SSU_DET | FR_DET | FR_DETGUARD)) != 0
        @SAVE_REGISTERS(QID)
        frameFailed(ld, FR)
        @LOAD_REGISTERS(QID)
        if ld.exception_term != 0
            @goto b_throw                       # THROW_EXCEPTION
        end
    end
    FR = ld.frames[FR].parent
    ld.environment_frame = FR                   # environment_frame = FR = FR->parent
    @SAVE_REGISTERS(QID)
    return _CS_DONE
    @label b_throw                                  # THROW_EXCEPTION
    @SAVE_REGISTERS(QID)
    return _CS_THROW
end

# ORIGINAL (S13LOOP): the fail port of pl-vmi.c b_failed (:6782-6826), outlined; its port notes are at `deep_backtrack`.
"The fail port of `FR` (pl-vmi.c), whose debug choice point is popped: the action of the tracer."
@noinline Base.@constprop :none function _vmh_fail_port!(
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int
)::Int where {T}
    fp_c = ld.choices[ld.BFR]
    Undo!(ld, fp_c.mark)
    DiscardMark(ld, fp_c.mark)
    ld.BFR = fp_c.parent

    ld.environment_frame = FR
    ld.frames[FR].clause = nothing              # FR->clause = NULL
    ld.frames[FR].fctx = UInt(0)                # (NF1: upstream's same word, see `localFrame`)
    # lTop = (LocalFrame)argFrameP(FR, FR->predicate->functor->arity)
    fp_def = ld.frames[FR].predicate::Definition{T}
    setLTop!(ld, argFrameP(ld.frames[FR].base, fp_def.arity))
    @SAVE_REGISTERS(QID)
    dbg_action = tracePort(ld, FR, ld.BFR, FAIL_PORT, nothing)
    @LOAD_REGISTERS(QID)

    @SAVE_REGISTERS(QID)
    return dbg_action
end

# ORIGINAL (S13LOOP): the `LD->alerted` block of pl-vmi.c b_failed (:6840-6856), outlined; its port notes are at `deep_backtrack`.
"The alerts at the choice point `db_c` that is resumed (pl-vmi.c): string buffers, undo goals, the profiler; a `_CS_*` status."
@noinline Base.@constprop :none function _vmh_next_choice_alerted!(
    gd::PL_global_data{T},
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int,
    db_c::choice{T}
)::Int where {T}
    if ((@atomic :monotonic ld.alerted) & ALERT_BUFFER) != 0         # if ( LD->alerted & ALERT_BUFFER )
        @atomic ld.alerted &= ~ALERT_BUFFER             #   LD->alerted &= ~ALERT_BUFFER
        release_string_buffers_from_frame(ld.fli, ld.frames[FR].base)   # consTermRef(FR)
    end
    if UNDO_SCHEDULED(ld)
        ld.lTop > db_c.base + SIZEOF_CHOICE && lowerLTop!(ld, db_c.base + SIZEOF_CHOICE)   # lTop = (LocalFrame)(BFR+1)
        ld.mark_bar != NO_MARK_BAR && (ld.mark_bar = ld.gTop)   # if ( LD->mark_bar != NO_MARK_BAR ) LD->mark_bar = gTop
        @SAVE_REGISTERS(QID)
        bf_rc = run_undo_hooks(gd, ld)          # rc = run_undo_hooks()
        @LOAD_REGISTERS(QID)
        if !bf_rc
            @goto b_throw                       # THROW_EXCEPTION
        end
    end
    if ld.profile.active != PROF_INACTIVE       # Profile(profFail(BFR->prof_node));
        profFail(ld, db_c.prof_node)
    end
    @SAVE_REGISTERS(QID)
    return _CS_DONE
    @label b_throw                                  # THROW_EXCEPTION
    @SAVE_REGISTERS(QID)
    return _CS_THROW
end

# ORIGINAL (S13LOOP): the redo port of a `CHP_JUMP` (pl-vmi.c b_failed), outlined; its port notes are at `deep_backtrack`.
"The redo port of `rp_frame` at a jump choice point (pl-vmi.c): the action of the tracer."
@noinline Base.@constprop :none function _vmh_redo_port_jump!(
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int,
    rp_frame::Int
)::Int where {T}
    @SAVE_REGISTERS(QID)
    dbg_action = tracePort(
        ld, rp_frame, ld.BFR, REDO_PORT, Code{T}(PCc, PCl, PC)
    )
    @LOAD_REGISTERS(QID)

    if ((ld.frames[FR].predicate::Definition{T}).flags & P_FOREIGN) != 0 &&
        (
        dbg_action == PL_TRACE_ACTION_FAIL ||
        dbg_action == PL_TRACE_ACTION_IGNORE ||
        dbg_action == PL_TRACE_ACTION_RETRY ||
        dbg_action == PL_TRACE_ACTION_ABORT
    )
        discardForeignFrame(ld, FR)
    end

    @SAVE_REGISTERS(QID)
    return dbg_action
end

# ORIGINAL (S13LOOP): the signals of a `CHP_CLAUSE` (pl-vmi.c b_failed), outlined; its port notes are at `deep_backtrack`.
"Handle the pending signals before the next clause runs (pl-vmi.c), keeping the clause choice `db_chp`."
@noinline Base.@constprop :none function _vmh_next_clause_signals!(
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int,
    db_chp::ClauseChoice{T}
)::Nothing where {T}
    db_sig_cref = db_chp.cref
    db_sig_key = db_chp.key
    @SAVE_REGISTERS(QID)
    handleSignals(ld)
    @LOAD_REGISTERS(QID)
    db_chp = ld.chp_scratch
    db_chp.cref = db_sig_cref
    db_chp.key = db_sig_key
    @SAVE_REGISTERS(QID)
    return nothing
end

# ORIGINAL (S13LOOP): the redo port of a `CHP_CLAUSE` (pl-vmi.c b_failed), outlined; its port notes are at `deep_backtrack`.
"The redo port of `rp_frame` before the next clause (pl-vmi.c): the action of the tracer."
@noinline Base.@constprop :none function _vmh_redo_port_clause!(
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int,
    rp_frame::Int
)::Int where {T}
    @SAVE_REGISTERS(QID)
    clearLocalVariablesFrame(ld, FR)
    dbg_action = tracePort(ld, rp_frame, ld.BFR, REDO_PORT, nothing)
    @LOAD_REGISTERS(QID)
    @SAVE_REGISTERS(QID)
    return dbg_action
end

# ORIGINAL (S13LOOP): the `CHP_CATCH` arm of pl-vmi.c b_failed, outlined; its port notes are at `deep_backtrack`.
"Fail into the choice point `db_c` of catch/3 or setup_call_cleanup/3 (pl-vmi.c): a `_CS_*` status."
@noinline Base.@constprop :none function _vmh_next_choice_catch!(
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int,
    db_c::choice{T}
)::Int where {T}
    if (ld.frames[FR].flags & FR_WATCHED) != 0  # (BFR->frame is FR here)
        DiscardMark(ld, db_c.mark)
        ld.environment_frame = FR               # environment_frame = FR = BFR->frame
        setLTop!(ld, db_c.base + SIZEOF_CHOICE) # lTop = (LocalFrame)(BFR+1)
        ld.frames[FR].clause = nothing
        if (ld.frames[FR].flags & FR_CLEANUP) != 0
            @SAVE_REGISTERS(QID)
            callCleanupHandler(ld, FR, FINISH_FAIL)
            @LOAD_REGISTERS(QID)
        else
            ld.frames[FR].flags |= FR_CAUGHT
        end
        if ld.exception_term != 0
            @goto b_throw                       # THROW_EXCEPTION
        end
    else
        ld.frames[FR].flags |= FR_CAUGHT        # set(BFR->frame, FR_CAUGHT)
    end
    DiscardMark(ld, db_c.mark)
    ld.BFR = db_c.parent
    dropRecords!(ld, db_c.base)                 # the popped choice point and all above it
    @goto deep_backtrack                        # goto next_choice
    @label deep_backtrack                           # goto next_choice
    @SAVE_REGISTERS(QID)
    return _CS_BACKTRACK
    @label b_throw                                  # THROW_EXCEPTION
    @SAVE_REGISTERS(QID)
    return _CS_THROW
end

# ORIGINAL (S13LOOP): the `CHP_DEBUG` arm of pl-vmi.c b_failed, outlined; its port notes are at `deep_backtrack`.
# SYNC 11.0.4: 3a1317686 (V11.0.4:src/pl-vmi.c:7310-7322). If the frame is det or SSU, `frameFailed` at `deep_backtrack` raises the error. This choice
# point must be gone by then: otherwise the debugger takes it as the start of the frame and traps the exception there.
"Fail into the debug choice point `db_c` (pl-vmi.c): `_CS_BACKTRACK`, with the choice point gone."
@noinline Base.@constprop :none function _vmh_next_choice_debug!(
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int,
    db_c::choice{T}
)::Int where {T}
    DiscardMark(ld, db_c.mark)
    ld.BFR = db_c.parent
    dropRecords!(ld, db_c.base)                 # the popped choice point and all above it
    @SAVE_REGISTERS(QID)                        # goto next_choice
    return _CS_BACKTRACK
end

# ORIGINAL (S13LOOP2): pl-vmi.c I_YIELD (:2410-2449) at the pin 18168e629eab, outlined; its port notes are at the label.
# The answer is the code itself (a C int), so the exit to `THROW_EXCEPTION` has a value no C int has. At a yield the registers stay
# as `SAVE_REGISTERS` left them before the foreign frame was opened: no save at that exit, as upstream.
"The body of `I_YIELD` (pl-vmi.c) in a frame of `DEF`: the yield code, or `_CS_NO_CODE` to throw."
@noinline Base.@constprop :none function _vmi_i_yield!(
    gd::PL_global_data{T},
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int,
    DEF::Definition{T}
)::Int where {T}
    ph = ld.placeholder
    QF = QueryFromQid(ld, QID)
    if (ld.queries[QF].flags & PL_Q_ALLOW_YIELD) == 0    # !(QF->flags&PL_Q_ALLOW_YIELD)
        @SAVE_REGISTERS(QID)
        PL_error(ld, "", 0, "not an engine", ERR_PERMISSION_VMI, "I_YIELD")
        @LOAD_REGISTERS(QID)
        @goto b_throw                               # THROW_EXCEPTION
    end
    if ld.BFR == 0 || ld.choices[ld.BFR].base < ld.frames[FR].base      # if ( (void*)BFR < (void*)FR )
        setLTop!(ld, argFrameP(ld.frames[FR].base, DEF.arity))
    end
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)              # ARGP = argFrameP(lTop, 0)
    @SAVE_REGISTERS(QID)

    ld.queries[QF].foreign_frame = PL_open_foreign_frame(ld)
    ld.queries[QF].yield_term = PL_new_term_ref(ld)
    if isVar(ld.slots[argFrameP(ld.frames[FR].base, 0) + 1])    # if ( isVar(*p) )
        @ENSURE_GLOBAL_SPACE(1, :I_YIELD)
        QF = QueryFromQid(ld, QID)
        globaliseVar!(ld, argFrameP(ld.frames[FR].base, 0) + 1)
    end
    _slot_link!(                                    # *valTermRef(QF->yield.term) = linkValI(p)
        ld, ld.queries[QF].yield_term + 1, argFrameP(ld.frames[FR].base, 0) + 1
    )

    iy_k, iy_w, _ = _deref_loc(ld, -(argFrameP(ld.frames[FR].base, 1) + 1))     # deRef(p)
    if iy_k == DU_VALUE && isTaggedIntW(iy_w)       # if ( isTaggedInt(*p) )
        iy_code = Int(valInt(iy_w))
        @assert typemin(Int32) <= iy_code <= typemax(Int32) "I_YIELD: the code $iy_code is no C int"
        return iy_code                              # SOLUTION_RETURN((int)code)
    end
    iy_t = pushWordAsTermRef(ld, _deref_loc(ld, -(argFrameP(ld.frames[FR].base, 1) + 1)))
    PL_error(ld, ERR_TYPE, mk_sym(T, :integer), iy_t)
    popTermRef(ld)
    @LOAD_REGISTERS(QID)
    @goto b_throw                                   # THROW_EXCEPTION
    @label b_throw                                  # THROW_EXCEPTION
    @SAVE_REGISTERS(QID)
    return _CS_NO_CODE
end

# ORIGINAL (S13LOOP2): pl-vmi.c I_RESET (:5760-5804) at the pin 18168e629eab, outlined; its port notes are at the label.
"The body of `I_RESET` (pl-vmi.c): a `_CS_*` status, `_CS_MCALL` to call `call_continuation/1` in `system`."
@noinline Base.@constprop :none function _vmi_i_reset!(
    gd::PL_global_data{T},
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int
)::Int where {T}
    ph = ld.placeholder
    ir_p = argFrameP(ld.frames[FR].base, 0)
    if _slot_is_var(ld, ir_p + 1)                   # if ( isVar(*p) )
        @SAVE_REGISTERS(QID)
        ir_fid = PL_open_foreign_frame(ld)
        PL_error(ld, ERR_INSTANTIATION)
        PL_close_foreign_frame(ld, ir_fid)
        @LOAD_REGISTERS(QID)
        @goto b_throw                               # THROW_EXCEPTION
    end
    ld.frames[FR].flags |= FR_INRESET               # setLocal(FR, FR_INRESET)
    if ld.frames[FR].predicate === gd.procedures_dtbl_reset6.definition    # FR->predicate == PROCEDURE_dtbl_reset6->definition
        ir_g = _deref_loc(ld, -(ir_p + 1))          # deRef2(p, g)
        _is_colon2_word(ld, ir_g[1], ir_g[2]) &&
            (ir_g = _deref_loc(ld, valPtr(ir_g[2]) + 2))   # deRef2(argTermP(*g, 1), g)
        if ir_g[1] == DU_WORD && _is_gcompound(ir_g[2]) &&
            ld.gstack[valPtr(ir_g[2])] == _cont_functor(ld, :call_continuation, 1)  # hasFunctor(*g, FUNCTOR_call_continuation1)
            ir_list = pushWordAsTermRef(ld, _deref_loc(ld, valPtr(ir_g[2]) + 1))   # pushWordAsTermRef(argTermP(*g, 0))
            @SAVE_REGISTERS(QID)
            ir_pc = push_continuation_list(gd, ld, ir_list, FR, Code{T}(PCc, PCl, PC))
            @LOAD_REGISTERS(QID)
            popTermRef(ld)
            if ir_pc === nothing
                ld.exception_term != 0 && @goto b_throw     # THROW_EXCEPTION
                ir_g = _deref_loc(ld, -(argFrameP(ld.frames[FR].base, 0) + 1))  # contains call(Goal)
                _is_colon2_word(ld, ir_g[1], ir_g[2]) &&
                    (ir_g = _deref_loc(ld, valPtr(ir_g[2]) + 2))
                _slot_from_cell!(ld, argFrameP(ld.lTop, 0) + 1, valPtr(ir_g[2]) + 1)  # *argFrameP(NFR, 0) = linkValI(argTermP(*g, 0))
                @goto mcall_cont                    # VMH_GOTO(mcall_cont, MODULE_system)
            end
            PCc = ir_pc.codes                       # PC = pc
            PCl = ir_pc.literals
            PC = ir_pc.pc
            FR = ld.environment_frame               # FR = environment_frame
            ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)  # ARGP = argFrameP(lTop, 0)
            @goto next_instruction                  # NEXT_INSTRUCTION
        end
    end
    _slot_link!(ld, argFrameP(ld.lTop, 0) + 1, ir_p + 1)    # *argFrameP(lTop, 0) = linkValI(p): B_VAR0
    @goto I_CALL1                                   # VMI_GOTO(I_CALL1)
    @label b_throw                                  # THROW_EXCEPTION
    @SAVE_REGISTERS(QID)
    return _CS_THROW
    @label I_CALL1                                  # VMI_GOTO(I_CALL1)
    @SAVE_REGISTERS(QID)
    return _CS_CALL1
    @label next_instruction                         # NEXT_INSTRUCTION, in the frame and code of the continuation
    @SAVE_REGISTERS(QID)
    return _CS_RESUME
    @label mcall_cont                               # VMH_GOTO(mcall_cont, MODULE_system): the label pushes the frame
    @SAVE_REGISTERS(QID)
    return _CS_MCALL
end

# ORIGINAL (S13LOOP2): pl-vmi.c I_EXITRESET (:5807-5839) at the pin 18168e629eab, outlined; its port notes are at the label.
"The body of `I_EXITRESET` (pl-vmi.c): a `_CS_*` status, `_CS_DONE` when the ball was bound to 0."
@noinline Base.@constprop :none function _vmi_i_exitreset!(
    gd::PL_global_data{T},
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int
)::Int where {T}
    ier_k, ier_w, ier_p = _deref_loc(ld, -(argFrameP(ld.frames[FR].base, 2) + 1))   # p = argFrameP(FR, 2); deRef(p)
    if ier_k == DU_CELL || ier_k == DU_ATTVAR       # canBind(*p)
        if ld.frames[FR].predicate === gd.procedures_dtbl_reset6.definition
            @SAVE_REGISTERS(QID)
            ier_rc = tbl_reset_add_answer(ld, FR)   # opens a foreign frame if needed
            @LOAD_REGISTERS(QID)
            if ier_rc                               # answer completes the table
                @SAVE_REGISTERS(QID)
                discardChoicesAfter(ld, FR, FINISH_CUT)
                @LOAD_REGISTERS(QID)
            end
            ld.exception_term != 0 && @goto b_throw # THROW_EXCEPTION
            @goto shallow_backtrack                 # BODY_FAILED
        end
        bindConst(ld, ier_p, consInt(Int64(0)))     # bindConst(p, consInt(0))
        @goto next_instruction                      # NEXT_INSTRUCTION
    else
        @SAVE_REGISTERS(QID)
        ier_t = pushWordAsTermRef(ld, (ier_k, ier_w, ier_p))
        PL_error(ld, "", 0, "", ERR_UNINSTANTIATION, 0, ier_t)  # PL_uninstantiation_error(pushWordAsTermRef(p))
        popTermRef(ld)
        @LOAD_REGISTERS(QID)
        @goto b_throw                               # THROW_EXCEPTION
    end
    @label b_throw                                  # THROW_EXCEPTION
    @SAVE_REGISTERS(QID)
    return _CS_THROW
    @label shallow_backtrack                        # BODY_FAILED
    @SAVE_REGISTERS(QID)
    return _CS_BODY_FAILED
    @label next_instruction                         # NEXT_INSTRUCTION
    @SAVE_REGISTERS(QID)
    return _CS_DONE
end

# ORIGINAL (S13LOOP2): pl-vmi.c I_CALLCONT (:5839-5862) at the pin 18168e629eab, outlined; its port notes are at the label.
"The body of `I_CALLCONT` (pl-vmi.c), its operand at `PC`: a `_CS_*` status, `_CS_RESUME` to run the continuation."
@noinline Base.@constprop :none function _vmi_i_callcont!(
    gd::PL_global_data{T},
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int
)::Int where {T}
    ph = ld.placeholder
    cc_k, cc_w, cc_p = _deref_loc(ld, -(varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1))
    PC += 1                                         # Word cp = varFrameP(FR, (int)*PC++); deRef(cp)
    if cc_k == DU_WORD && _is_gcompound(cc_w) &&
        ld.gstack[valPtr(cc_w)] == _cont_functor(ld, :call, 1)
        _slot_from_cell!(ld, argFrameP(ld.lTop, 0) + 1, valPtr(cc_w) + 1)  # *ARGP++ = linkValI(argTermP(*cp, 0))
        @goto I_CALL1                               # VMI_GOTO(I_CALL1)
    end
    cc_cont = pushWordAsTermRef(ld, (cc_k, cc_w, cc_p))
    @SAVE_REGISTERS(QID)
    cc_pc = push_continuation(gd, ld, cc_cont, FR, Code{T}(PCc, PCl, PC), false)
    @LOAD_REGISTERS(QID)
    popTermRef(ld)
    if cc_pc !== nothing
        PCc = cc_pc.codes                           # PC = pc
        PCl = cc_pc.literals
        PC = cc_pc.pc
        FR = ld.environment_frame                   # FR = environment_frame
        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)  # ARGP = argFrameP(lTop, 0)
        @goto next_instruction
    else
        @goto b_throw                               # THROW_EXCEPTION
    end
    @label b_throw                                  # THROW_EXCEPTION
    @SAVE_REGISTERS(QID)
    return _CS_THROW
    @label I_CALL1                                  # VMI_GOTO(I_CALL1)
    @SAVE_REGISTERS(QID)
    return _CS_CALL1
    @label next_instruction                         # NEXT_INSTRUCTION, in the frame and code of the continuation
    @SAVE_REGISTERS(QID)
    return _CS_RESUME
end

# ORIGINAL (S13LOOP2): pl-vmi.c shift_common (:5879-5906) at the pin 18168e629eab, outlined; its port notes are at the label.
"The body of `shift_common` (pl-vmi.c), the ball's operand at `PC`: a `_CS_*` status, `_CS_RESUME` after `reset/3`."
@noinline Base.@constprop :none function _vmh_shift_common!(
    gd::PL_global_data{T},
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int,
    sh_copy::Bool
)::Int where {T}
    ph = ld.placeholder
    sh_k, sh_w, sh_p = _deref_loc(ld, -(varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1))
    PC += 1                                         # ballp = varFrameP(FR, (int)*PC++)
    sh_ball = pushWordAsTermRef(ld, (sh_k, sh_w, sh_p))

    @SAVE_REGISTERS(QID)
    sh_fid = PL_open_foreign_frame(ld)
    sh_pc = shift(gd, ld, sh_ball, sh_copy)
    if ld.lTop < sh_fid                             # the trim of `shift` went below the foreign frame
        ld.lTop = sh_fid                            # (a raise: see the DIVERGES above)
    end
    PL_close_foreign_frame(ld, sh_fid)
    @LOAD_REGISTERS(QID)

    popTermRef(ld)

    if sh_pc !== nothing
        PCc = sh_pc.codes                           # PC = pc
        PCl = sh_pc.literals
        PC = sh_pc.pc
        FR = ld.environment_frame                   # FR = environment_frame
        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)  # ARGP = argFrameP(lTop, 0)
        @goto next_instruction
    else
        @goto b_throw                               # THROW_EXCEPTION
    end
    @label b_throw                                  # THROW_EXCEPTION
    @SAVE_REGISTERS(QID)
    return _CS_THROW
    @label next_instruction                         # NEXT_INSTRUCTION, in the frame and code of the continuation
    @SAVE_REGISTERS(QID)
    return _CS_RESUME
end

# ORIGINAL (S13LOOP2): pl-vmi.c S_VIRGIN (:3327-3366) at the pin 18168e629eab, outlined; its port notes are at the label.
"The body of `S_VIRGIN` (pl-vmi.c) for `DEF`: a `_CS_*` status, `_CS_RESUME` to run the supervisor it made."
@noinline Base.@constprop :none function _vmi_s_virgin!(
    gd::PL_global_data{T},
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int,
    DEF::Definition{T}
)::Int where {T}
    setLTop!(
        ld, argFrameP(ld.frames[FR].base, (ld.frames[FR].predicate::Definition{T}).arity)
    )

    if !_impl_any_defined(DEF) && (DEF.flags & PROC_DEFINED) == 0
        @SAVE_REGISTERS(QID)
        DEF = getProcDefinedDefinition(gd, ld, DEF) # since V5c: autoImport, as decided since Q-A
        @LOAD_REGISTERS(QID)
        ld.exception_term != 0 && @goto b_throw     # autoloader raised (SYNC 11.0.4: 888c722f7)
        setFramePredicate(ld.frames[FR], DEF)
        setGenerationFrame(gd, ld, FR)
        if ld.frames[FR].prof_node != 0             # #ifdef O_PROFILE  if ( FR->prof_node )
            profSetHandle(prof_node_at(ld, ld.frames[FR].prof_node)::call_node{T}, DEF)   # profSetHandle(FR->prof_node, DEF);
        end
        if _impl_any_defined(DEF)
            @goto depart_or_retry_continue
        end
    elseif (DEF.flags & P_THREAD_LOCAL) != 0           # pl-vmi.c:3343-3349 (`#ifdef O_PLMT`)
        DEF = getLocalProcDefinition(gd, ld, DEF)      # the calling thread's instance (THR-T18)
        setFramePredicate(ld.frames[FR], DEF)
        setGenerationFrame(gd, ld, FR)
    end

    if setDefaultSupervisor(gd, DEF, ld)
        PCc = DEF.codes
        PCl = gd.no_literals
        PC = 1
        @goto next_instruction
    else                                            # TBD: temporary
        @assert false
        @goto deep_backtrack                        # FRAME_FAILED
    end
    @label b_throw                                  # THROW_EXCEPTION
    @SAVE_REGISTERS(QID)
    return _CS_THROW
    @label depart_or_retry_continue                 # VMH_GOTO(depart_or_retry_continue)
    @SAVE_REGISTERS(QID)
    return _CS_DEPART
    @label deep_backtrack                           # FRAME_FAILED
    @SAVE_REGISTERS(QID)
    return _CS_BACKTRACK
    @label next_instruction                         # NEXT_INSTRUCTION, in the supervisor just made
    @SAVE_REGISTERS(QID)
    return _CS_RESUME
end

# ORIGINAL (S13LOOP2): pl-vmi.c S_WRAP (:3560-3578) at the pin 18168e629eab, outlined; its port notes are at the label.
"The body of `S_WRAP` (pl-vmi.c) for the closure's copy `DEF`: `_CS_RESUME`, to run the wrapped predicate's supervisor."
@noinline Base.@constprop :none function _vmi_s_wrap!(
    gd::PL_global_data{T},
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int,
    DEF::Definition{T}
)::Int where {T}
    sw_c = gd.closure_refs[Int(DEF.impl_foreign_function)]::closure{T}
    sw_codes = sw_c.supervisor                      # Code codes = DEF->impl.wrapped.supervisor
    if sw_codes[1] == S_VIRGIN                      # codes[0] == encode(S_VIRGIN)
        sw_codes = _create_wrapped_supervisor!(gd, sw_c)    # under PL_LOCK(L_PREDICATE)
    end
    DEF = sw_c.predicate                            # DEF = DEF->impl.wrapped.predicate
    setFramePredicate(ld.frames[FR], DEF)
    setGenerationFrame(gd, ld, FR)
    PCc = sw_codes                                  # PC = codes
    PCl = gd.no_literals
    PC = 1
    @goto next_instruction
    @label next_instruction                         # NEXT_INSTRUCTION, in the supervisor just made
    @SAVE_REGISTERS(QID)
    return _CS_RESUME
end

# PORT: pl-vmi.c trie_gen_single as _vmh_trie_gen_single!
# (pl-vmi.c:5996-6013 at the pin.) `trie_gen_compiled/2` for a table with a single answer that is not compiled
# (`tbl_single_answer`): unify the answer with the key argument and exit.
# DIVERGES: the helper's argument `answer` is a node id `tgs_answer` of the trie `tgs_tr` (both set by the jumping site);
# the key is the term reference of argument 2 of the frame (`consTermRef(argFrameP(FR, 1))`).
# DIVERGES (S13LOOP2): a function, not a label of the loop: only the bodies of `S_TRIE_GEN` and `S_TABLED` jump here, and they are functions.
"Unify the single answer `tgs_answer` of trie `tgs_tr` with argument 2 of the frame (pl-vmi.c): a `_CS_*` status."
@noinline Base.@constprop :none function _vmh_trie_gen_single!(
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int,
    tgs_tr::trie{T},
    tgs_answer::Int
)::Int where {T}
    setLTop!(ld, argFrameP(ld.frames[FR].base, 2))  # lTop = (LocalFrame)argFrameP(FR, 2)
    @SAVE_REGISTERS(QID)
    tgs_rc, _ = unify_trie_term(ld, tgs_tr, tgs_answer, argFrameP(ld.frames[FR].base, 1))   # unify_trie_term(answer, NULL, key)
    @LOAD_REGISTERS(QID)
    if !tgs_rc
        ld.exception_term != 0 && @goto b_throw     # if ( exception_term ) THROW_EXCEPTION
        @goto deep_backtrack                        # FRAME_FAILED
    end
    @goto exit_checking_wakeup
    @label b_throw                                  # THROW_EXCEPTION
    @SAVE_REGISTERS(QID)
    return _CS_THROW
    @label deep_backtrack                           # FRAME_FAILED
    @SAVE_REGISTERS(QID)
    return _CS_BACKTRACK
    @label exit_checking_wakeup                     # VMH_GOTO(exit_checking_wakeup)
    @SAVE_REGISTERS(QID)
    return _CS_EXIT
end

# ORIGINAL (S13LOOP2): pl-vmi.c S_TRIE_GEN (:5937-5980) at the pin 18168e629eab, outlined; its port notes are at the label.
"The body of `S_TRIE_GEN` (pl-vmi.c) for `DEF`: a `_CS_*` status, `_CS_TRUST` to run the clause set in the frame."
@noinline Base.@constprop :none function _vmi_s_trie_gen!(
    gd::PL_global_data{T},
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int,
    DEF::Definition{T}
)::Int where {T}
    ph = ld.placeholder
    stg_base = ld.frames[FR].base
    stg_k, stg_w, _ = _deref_loc(ld, -(argFrameP(stg_base, 0) + 1))   # deRef(tp); dbref = word2atom(*tp)
    (stg_k == DU_WORD && isAtomW(stg_w)) || @goto trie_gen_type_error   # if ( !isAtom(dbref) )
    stg_fail = _atom_word!(ld, mk_sym(T, :fail))
    stg_w == stg_fail && @goto deep_backtrack       # if ( dbref == ATOM_fail ) FRAME_FAILED
    stg_cl = clause_clref(gd, _atom_value(ld, stg_w))
    if stg_cl === nothing                           # if ( !(cref = clause_clref(dbref)) )
        stg_tr = symbol_trie(gd, stg_w)
        stg_tr === nothing && @goto trie_gen_type_error     # if ( !(t = symbol_trie(dbref)) )
        stg_tr.gen_call += 1                        # TRIE_STAT_INC(t, gen_call)
        stg_w = stg_tr.clause
        if stg_w == 0                               # if ( !(dbref=t->clause) )
            stg_tr.value_count == 0 && @goto deep_backtrack # FRAME_FAILED
            if DEF.arity == 2                       # if ( DEF->functor->arity == 2 && (answer=tbl_single_answer(t)) )
                tgs_answer = tbl_single_answer(stg_tr)
                if tgs_answer != 0
                    tgs_tr = stg_tr                 # VMH_GOTO(trie_gen_single, answer)
                    @goto trie_gen_single
                end
            end
            setLTop!(ld, argFrameP(stg_base, DEF.arity))   # lTop = (LocalFrame)ARGP
            @SAVE_REGISTERS(QID)
            stg_w = compile_trie(gd, ld, DEF, stg_tr)
            @LOAD_REGISTERS(QID)
            (stg_w == 0 || stg_w == _atom_word!(ld, mk_sym(T, :error))) && @goto b_throw   # THROW_EXCEPTION
        end
        stg_w == stg_fail && @goto deep_backtrack   # if ( dbref == ATOM_fail ) FRAME_FAILED
        trie_maybe_discard_nodes(gd, stg_tr, ld)
        tc_cref = _trie_clause_cref(gd, stg_tr, stg_w)::ClauseRef{T}   # cref = clause_clref(dbref)
    elseif !is_trie_clause(gd, stg_cl)              # } else if ( !is_trie_clause(cl) )
        @goto trie_gen_type_error
    else
        tc_cref = ClauseRef{T}(nothing, word(0), stg_cl, nothing)  # a clause reference argument: a reference of its own
    end
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(stg_base, 0), ph)    # ARGP = argFrameP(FR, 0)
    @goto TRUST_CLAUSE

    # PORT: pl-vmi.c S_TRIE_GEN as trie_gen_type_error
    # DIVERGES: the culprit is a new term reference in a foreign frame of its own holding the argument slot's word, as
    # `call_type_error`'s (upstream: `pushWordAsTermRef`); `lTop` is raised past the arguments first.
    @label trie_gen_type_error
    setLTop!(ld, argFrameP(ld.frames[FR].base, DEF.arity))
    @SAVE_REGISTERS(QID)
    tge_fid = PL_open_foreign_frame(ld)
    if tge_fid != 0
        tge_t = new_term_ref(ld)                    # pushWordAsTermRef(argFrameP(FR, 0))
        _slot_copy!(ld, tge_t + 1, argFrameP(ld.frames[FR].base, 0) + 1)
        PL_type_error(ld, "trie_or_clause", tge_t)
        PL_close_foreign_frame(ld, tge_fid)
    end
    @LOAD_REGISTERS(QID)
    @goto b_throw                                   # THROW_EXCEPTION
    @label b_throw                                  # THROW_EXCEPTION
    @SAVE_REGISTERS(QID)
    return _CS_THROW
    @label deep_backtrack                           # FRAME_FAILED
    @SAVE_REGISTERS(QID)
    return _CS_BACKTRACK
    @label trie_gen_single                          # VMH_GOTO(trie_gen_single, answer)
    return _vmh_trie_gen_single!(ld, QID, FR, ARGP, PCc, PCl, PC, tgs_tr, tgs_answer)
    @label TRUST_CLAUSE                             # TRUST_CLAUSE(cref)
    ld.frames[FR].clause = tc_cref                  # CL = cref: the loop reads it back there
    @SAVE_REGISTERS(QID)
    return _CS_TRUST
end

# ORIGINAL (S13LOOP2): pl-vmi.c S_TABLED (:3646-3677) at the pin 18168e629eab, outlined; its port notes are at the label.
# The debugger's test is at the label.
"The body of `S_TABLED` (pl-vmi.c) for `DEF`: a `_CS_*` status, `_CS_DONE` to go on as `S_CALLWRAPPER`."
@noinline Base.@constprop :none function _vmi_s_tabled!(
    gd::PL_global_data{T},
    ld::PL_local_data{T},
    QID::Int,
    FR::Int,
    ARGP::argp_t{T},
    PCc::Vector{code},
    PCl::Vector{T},
    PC::Int,
    DEF::Definition{T}
)::Int where {T}
    ph = ld.placeholder
    setLTop!(ld, argFrameP(ld.frames[FR].base, DEF.arity))   # lTop = (LocalFrame)argFrameP(FR, DEF->functor->arity)
    @SAVE_REGISTERS(QID)
    st_clref = tbl_complete_answer_clause(ld, DEF, FR)
    @LOAD_REGISTERS(QID)

    st_clref == 0 && @goto S_CALLWRAPPER            # if ( !clref ) VMI_GOTO(S_CALLWRAPPER)
    ld.frames[FR].flags &= ~FR_SSU_DET              # clearLocal(FR, FR_SSU_DET): no => rule runs
    st_clref == _atom_word!(ld, mk_sym(T, :fail)) && @goto deep_backtrack   # FRAME_FAILED
    st_clref == _atom_word!(ld, mk_sym(T, :error)) && @goto b_throw         # THROW_EXCEPTION

    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.frames[FR].base, 0), ph)      # ARGP = argFrameP(FR, 0)
    DEF = gd.procedures_trie_gen_compiled2.definition::Definition{T}       # FR->predicate = DEF = GD->procedures...
    setFramePredicate(ld.frames[FR], DEF)
    st_cl = clause_clref(gd, _atom_value(ld, st_clref))                    # ClauseRef cref = clause_clref(clref)
    if st_cl === nothing                            # single answer: VMH_GOTO(trie_gen_single, trie_single_value_node(symbol_trie(clref)))
        tgs_tr = symbol_trie(gd, st_clref)::trie{T}
        tgs_answer = trie_single_value_node(tgs_tr)
        @goto trie_gen_single
    end
    tc_cref = ClauseRef{T}(nothing, word(0), st_cl, nothing)
    @goto TRUST_CLAUSE                              # TRUST_CLAUSE(cref)
    @label b_throw                                  # THROW_EXCEPTION
    @SAVE_REGISTERS(QID)
    return _CS_THROW
    @label deep_backtrack                           # FRAME_FAILED
    @SAVE_REGISTERS(QID)
    return _CS_BACKTRACK
    @label S_CALLWRAPPER                            # VMI_GOTO(S_CALLWRAPPER)
    @SAVE_REGISTERS(QID)
    return _CS_DONE
    @label trie_gen_single                          # VMH_GOTO(trie_gen_single, answer)
    return _vmh_trie_gen_single!(ld, QID, FR, ARGP, PCc, PCl, PC, tgs_tr, tgs_answer)
    @label TRUST_CLAUSE                             # TRUST_CLAUSE(cref)
    ld.frames[FR].clause = tc_cref                  # CL = cref: the loop reads it back there
    @SAVE_REGISTERS(QID)
    return _CS_TRUST
end

# The run loop's dispatch (ORIGINAL), as a SORTED BRANCH TREE over the opcodes — decision 1's
# fallback. MEASURED 2026-10-05: LLVM makes no single jump table of an if/elseif chain over them; it
# makes four partial ones, broken wherever neighbouring arms share a target, so `S_LIST` was reached
# after nine decisions. The tree reaches each instruction in ⌈log2 n⌉ compares and one equality
# test; a code not listed falls through, past the tree.
function _vmi_dispatch_tree(x::Symbol, pairs::Vector{Tuple{UInt64, Symbol}})::Expr
    if length(pairs) <= 2
        return Expr(
            :block, (:(
                if $x == $v
                    $(Expr(:symbolicgoto, n))
                end
            ) for (v, n) in pairs)...
        )
    end
    mid = length(pairs) ÷ 2 + 1
    return :(
        if $x < $(pairs[mid][1])
            $(_vmi_dispatch_tree(x, pairs[1:(mid - 1)]))
        else
            $(_vmi_dispatch_tree(x, pairs[mid:end]))
        end
    )
end

"""
The instructions the run loop EXECUTES — the leaves of its dispatch tree, each a label of
`PL_next_solution_guarded`. Every declared instruction (pl-vmi.jl) is in this list since S13REFUS2
(`I_NOP` was the last); test/foreign/test_query.jl asserts it. A declared instruction added without a
label here is refused by name with `NotPortedError`.
"""
const VMI_RUN = (
    :D_BREAK,                                       # S13BRK7
    :I_NOP,                                         # S13REFUS2
    :H_SMALLINTW, :B_SMALLINTW, :L_SMALLINTW, :A_INTEGERW, :T_TRY_SMALLINTW, :T_SMALLINTW,
    :B_THROW,                                       # S13DIVWAM
    :H_ATOM, :H_SMALLINT, :H_NIL, :H_FLOAT, :H_MPZ, :H_MPQ, :H_STRING, :H_VOID, :H_VOID_N,
    :H_VAR,
    :H_FIRSTVAR, :H_FUNCTOR, :H_RFUNCTOR, :H_LIST, :H_RLIST, :H_POP, :H_LIST_FF, :B_ATOM,
    :H_PTRINT, :B_PTRINT, :T_TRY_PTRINT, :T_PTRINT,  # S13PTRINT
    :B_SMALLINT, :B_NIL, :B_FLOAT, :B_MPZ, :B_MPQ, :B_STRING, :B_ARGVAR, :B_VAR0, :B_VAR1,
    :B_VAR2,
    :B_VAR, :B_ARGFIRSTVAR, :B_FIRSTVAR, :B_VOID, :B_FUNCTOR, :B_RFUNCTOR, :B_LIST,
    :B_RLIST,
    :B_POP, :I_ENTER, :I_CALL, :I_DEPART, :I_EXIT, :I_EXITFACT, :I_EXITQUERY, :L_NOLCO,
    :L_VAR,
    :L_VOID, :L_ATOM, :L_NIL, :L_SMALLINT, :I_LCALL, :I_TCALL, :I_CUT, :S_VIRGIN, :S_UNDEF,
    :S_STATIC,
    :S_DYNAMIC, :S_MULTIFILE, :S_TRUSTME, :S_LIST, :I_FCALLDETVA, :I_FCALLDET0,
    :I_FCALLDET1,
    :I_FCALLDET2, :I_FCALLDET3, :I_FCALLDET4, :I_FCALLDET5, :I_FCALLDET6, :I_FCALLDET7,
    :I_FCALLDET8, :I_FCALLDET9, :I_FCALLDET10, :I_FEXITDET, :I_VAR, :I_NONVAR, :I_INTEGER,
    :I_RATIONAL, :I_FLOAT, :I_NUMBER, :I_ATOMIC, :I_ATOM, :I_STRING, :I_COMPOUND,
    :I_CALLABLE, :A_ADD_FC, :A_ENTER, :A_INTEGER, :A_MPZ, :A_MPQ, :A_DOUBLE, :A_VAR,
    :A_VAR0,
    :A_VAR1, :A_VAR2, :A_FUNC0, :A_FUNC1, :A_FUNC2, :A_FUNC, :A_ROUNDTOWARDS_A,
    :A_ROUNDTOWARDS_V,
    :A_ADD, :A_MUL, :A_LT, :A_LE, :A_GT, :A_GE, :A_EQ, :A_NE, :A_CMP_VV, :A_CMP_VI, :A_IS,
    :A_FIRSTVAR_IS,
    :B_UNIFY_FIRSTVAR, :B_UNIFY_VAR, :B_UNIFY_EXIT, :B_UNIFY_FF,
    :B_UNIFY_VF, :B_UNIFY_FV, :B_UNIFY_VV, :B_UNIFY_FC, :B_UNIFY_VC, :B_EQ_VV, :B_EQ_VC,
    :B_NEQ_VV, :B_NEQ_VC, :C_VAR, :I_FAIL, :I_TRUE, :C_JMP, :C_OR, :C_VAR_N,
    :C_IFTHENELSE, :C_IFTHEN, :C_CUT, :C_FASTCOND, :C_FASTCUT, :C_END, :C_NOT, :C_FAIL,
    :C_LCUT, :C_LCUTIFTHEN, :C_SOFTIF, :C_SOFTCUT, :C_SOFTIFTHEN, :C_SCUT, :C_LSCUT,
    :I_CALL1, :I_CALLN, :I_CATCH, :I_EXITCATCH, :I_DET, :C_DET, :C_DETTRUE, :C_DETFALSE,
    :I_CALLCLEANUP, :I_EXITCLEANUP, :I_FOPENNDET, :I_FCALLNDETVA, :I_FEXITNDET, :I_FREDO,
    :I_FCALLNDET0, :I_FCALLNDET1, :I_FCALLNDET2, :I_FCALLNDET3, :I_FCALLNDET4,
    :I_FCALLNDET5,
    :I_FCALLNDET6, :I_FCALLNDET7, :I_FCALLNDET8, :I_FCALLNDET9, :I_FCALLNDET10,
    :I_CHP, :I_SSU_CHOICE, :I_SSU_COMMIT, :S_SSU_DET, :S_DET,
    :I_CONTEXT, :I_CALLM, :I_DEPARTM, :S_MQUAL, :S_LMQUAL,
    :I_DEPARTATM, :I_CALLATM, :I_DEPARTATMV, :I_CALLATMV, :B_ARG_CF, :B_ARG_VF,
    :I_YIELD, :I_CUTCHP, :S_WRAP, :S_CALLWRAPPER, :S_TABLED,
    :I_RESET, :I_EXITRESET, :I_CALLCONT, :I_SHIFT, :I_SHIFTCP,
    :S_TRIE_GEN, :T_TRIE_GEN2, :T_TRIE_GEN3, :T_VALUE, :T_DELAY, :T_TRY_FUNCTOR, :T_FUNCTOR,
    :T_POP, :T_POPN,
    :T_TRY_VAR, :T_VAR, :T_TRY_ATTVARA, :T_ATTVARA, :T_TRY_ATTVARZ, :T_ATTVARZ,
    :T_TRY_ATTVARZT, :T_ATTVARZT,
    :T_TRY_FLOAT, :T_FLOAT, :T_TRY_MPZ, :T_MPZ, :T_TRY_STRING, :T_STRING, :T_TRY_ATOM,
    :T_ATOM,
    :T_TRY_SMALLINT, :T_SMALLINT, :T_CHECKWAKEUP,
    :S_INCR_DYNAMIC,                                # TAB1 TB6
    :S_THREAD_LOCAL                                 # S13BRK2
)

"Jump to the label named after instruction `x`, one of those `table` names (a balanced tree of compares)."
macro vmi_dispatch(x, table::Symbol)
    names = getfield(__module__, table)::Tuple
    pairs = sort!([(UInt64(getfield(__module__, n)), n) for n in names]; by=first)
    return esc(_vmi_dispatch_tree(x, pairs))
end

# PORT: pl-wam.c localDefinition
# (pl-wam.c:1663-1688 at the pin; THR-T14)
# DIVERGES: the database `gd` and the local data `ld` are arguments; a block is a `Vector` in the atomic slot of `ldef_block`
# (`PL_malloc_uncollectable` and `COMPARE_AND_SWAP_PTR` are the `@atomicreplace`; the losing thread's block is the garbage collector's);
# a block of size `bs` is indexed by `tid - bs + 1` (upstream: the pointer is offset by `-bs`). `LOCKDEF` is a try/finally.
# SYNC 11.0.4: 029dff8fd: '$destroy_module'/1 may turn `def` into a normal predicate (see abolishThreadLocalProcedure()). It does so holding the
# lock of `def` and only if no other thread has a local definition. It clears P_THREAD_LOCAL before it clears the vector of local definitions.
# So, if `def` is still thread-local after we read the vector, the vector is valid. Else we come after, after which `def` itself is the
# definition to use. We create our local definition holding the lock, so we come either before or after.
# The lock is not recursive (`countingMutexLock` raises an error for a task that holds it). `getLocalProcDefinition` is the only caller, and no region
# that holds `L_PREDICATE` reaches it: none calls it or `getProcDefinition`, below any of them the kernel starts no goal (the events of
# `reconsultFinalizePredicate` are delayed until the lock is free), and `setDefaultSupervisor`, which takes the lock, is called after the release.
"The calling thread's instance of the thread-local predicate `def`: made at the first call, then the same (pl-wam.c)."
@noinline function localDefinition(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::Definition{T} where {T}
    D = definition{T}
    tid = ld.thread_info.pl_tid
    idx = MSB(tid)
    bs = 1 << idx
    v = def.local_

    MEMORY_ACQUIRE()
    if v !== nothing && (def.flags & P_THREAD_LOCAL) != 0
        block0 = @atomic :acquire v.blocks[idx + 1].v
        if block0 !== nothing
            own = block0[tid - bs + 1]
            own === nothing || return own
        end
    end

    # Every way past the region assigns `ld0` or returns. It starts as `def` because the compiler does not follow that through a `finally`
    # with returns inside: JET reported it as possibly undefined (static analysis 2/18, CI run of 757695a48).
    ld0::D = def
    PL_LOCK(gd, L_PREDICATE)                                    # LOCKDEF(def)
    try
        (def.flags & P_THREAD_LOCAL) == 0 && return def
        blk = (def.local_::local_definitions{D}).blocks[idx + 1]
        if (@atomic :acquire blk.v) === nothing
            newblock = Union{Nothing, D}[nothing for _ in 1:bs]     # memset(newblock, 0, bs*sizeof(Definition))
            @atomicreplace blk.v nothing => newblock                # if ( !COMPARE_AND_SWAP_PTR(&v->blocks[idx], NULL, newblock-bs) ) PL_free(newblock)
        end
        block = (@atomic :acquire blk.v)::Vector{Union{Nothing, D}}
        old = block[tid - bs + 1]
        old === nothing || return old
        ld0 = localiseDefinition(gd, ld, def)
        block[tid - bs + 1] = ld0
    finally
        PL_UNLOCK(gd, L_PREDICATE)                              # UNLOCKDEF(def)
    end
    setDefaultSupervisor(gd, ld0, ld)                           # locks L_PREDICATE
    return ld0
end

# PORT: pl-wam.c destroyLocalDefinition
# (pl-wam.c:1690-1703 at the pin; THR-T14)
# DIVERGES: the database `gd` and the running engine `ld` are arguments (`GET_LD` of the functions called).
"""
Remove the instance of the thread `tid` of the thread-local predicate `def` and destroy it (pl-wam.c). Its clauses, and the references of an
index inside a list that linger, are left to clause GC: `destroyDefinition!` registers the instance as dirty.
"""
function destroyLocalDefinition(
    gd::PL_global_data{T}, def::Definition{T}, tid::Integer,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    D = definition{T}
    idx = MSB(tid)
    bs = 1 << idx
    v = def.local_::local_definitions{D}
    block = (@atomic :acquire v.blocks[idx + 1].v)::Vector{Union{Nothing, D}}
    ld0 = block[tid - bs + 1]
    block[tid - bs + 1] = nothing
    if ld0 !== nothing
        ld0.shared = 0                                  # local->local_tid = 0: see isOwnLocalDefinition() (SYNC 11.0.4: 3e6d374f2)
        destroyDefinition!(gd, ld0, ld)
    end
    return nothing
end

# PORT: pl-wam.c getLocalProcDefinition
# (pl-wam.c:1706-1717 at the pin; THR-T14)
# DIVERGES: the database `gd` and the local data `ld` are arguments (`DECL_LD`); there is one branch, the one the pin builds (`O_ENGINES`).
# Since THR-T15 `setThreadLocalDefinition!` makes the vector for every thread-local predicate, so the test is upstream's `ison(def, P_THREAD_LOCAL)`
# alone (THR-T14 guarded on `def.local_ !== nothing` while the switch was pending). `@noinline` (the pin's is a plain function, not `inline`): the call-path
# check exempts it by name, and whether the run loop would inline it is the compiler's choice.
"The calling thread's definition of `def`: its own instance when `def` is thread-local, else `def` (pl-wam.c)."
@noinline function getLocalProcDefinition(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::Definition{T} where {T}
    if (def.flags & P_THREAD_LOCAL) != 0
        MEMORY_ACQUIRE()                                # sync with setThreadLocalDefinition!
        return localDefinition(gd, ld, def)
    end
    return def
end

# PORT: pl-wam.h getProcDefinition
# (pl-wam.h:92 at the pin: `#define getProcDefinition(proc) getLocalProcDefinition(proc->definition)`; THR-T15)
# DIVERGES: a function, the macro's `DECL_LD` made the arguments `gd` and `ld`.
"The calling thread's definition of the procedure `proc`: `getLocalProcDefinition` of `proc.definition` (pl-wam.h)."
getProcDefinition(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}
) where {T} = getLocalProcDefinition(gd, ld, proc.definition)

# PORT: pl-wam.c getProcDefinitionForThread
# (pl-wam.c:1719-1728 at the pin; THR-T14)
# DIVERGES: `nothing` for NULL.
"The instance of the thread-local predicate `def` that the thread `tid` has localised, or `nothing` (pl-wam.c)."
function getProcDefinitionForThread(
    def::Definition{T}, tid::Integer
)::Union{Nothing, Definition{T}} where {T}
    v = def.local_
    v === nothing && return nothing
    idx = MSB(tid)
    block = @atomic :acquire v.blocks[idx + 1].v
    block === nothing && return nothing
    return block[tid - (1 << idx) + 1]
end

# PORT: pl-wam.c getProcDefinedDefinition
# DIVERGES: the database `gd` is an argument (`trapUndefined` reads its modules), and the local data `ld`
# as upstream's `DECL_LD`. Since THR-T14 the thread-local branch is upstream's (`getLocalProcDefinition`). The call instructions
# of the run loop read `proc.definition`, as pl-vmi.c does (`DEF = proc->definition`): a thread-local predicate's supervisor
# `S_THREAD_LOCAL` goes on in the thread's own definition. The sites outside the run loop are routed since THR-T15.
"`def`, or the definition `trapUndefined` resolves it to when it is not defined, or the calling thread's instance when `def` is thread-local (pl-wam.c)."
function getProcDefinedDefinition(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::Definition{T} where {T}
    if !_impl_any_defined(def) && (def.flags & PROC_DEFINED) == 0
        def = trapUndefined(gd, ld, def)
    end
    (def.flags & P_THREAD_LOCAL) != 0 && return getLocalProcDefinition(gd, ld, def)
    return def
end

# PORT: pl-wam.c contextModule
# (pl-wam.c:1746-1756 at the pin:
#     contextModule(LocalFrame fr)
#     { for(; fr; fr = fr->parent)
#       { if ( ison(fr, FR_CONTEXT) )
#           return fr->context;
#         if ( isoff(fr->predicate, P_TRANSPARENT) )
#           return fr->predicate->module;
#       }
#       return MODULE_user;
#     }                                                                          MOD2, design M4)
# DIVERGES: the frame is an index (0 = NULL) and the module an INDEX into `gd`'s table, as
# `definition.module_`; the database `gd` is an argument (`MODULE_user`).
"The context module of frame `fr` — an index into `gd`'s module table (pl-wam.c)."
function contextModule(gd::PL_global_data{T}, ld::PL_local_data{T}, fr::Int)::Int where {T}
    while fr != 0                                   # for(; fr; fr = fr->parent)
        f = ld.frames[fr]
        (f.flags & FR_CONTEXT) != 0 && return f.context     # ison(fr, FR_CONTEXT)
        def = f.predicate::Definition{T}
        (def.flags & P_TRANSPARENT) == 0 && return def.module_  # isoff(fr->predicate, P_TRANSPARENT)
        fr = f.parent
    end
    return MODULE_user(gd).index
end

# PORT: pl-wam.c setContextModule__ as setContextModule__!
# (pl-wam.c:1759-1763: `static inline void setContextModule__(fr, context)`; MOD2, MARK2)
# DIVERGES: the module is an index into the database's table.
"Frame `fr` runs in context module `context` (an index): `fr.context`, and `FR_CONTEXT` set (pl-wam.c `setContextModule__`)."
@inline function setContextModule__!(fr::localFrame, context::Int)::Nothing
    fr.context = context                            # fr->context = context
    fr.flags |= FR_CONTEXT                          # setLocal(fr, FR_CONTEXT)
    return nothing
end

# PORT: pl-wam.c setContextModule as setContextModule!
# (pl-wam.c:1766-1770: the function calls `setContextModule__`, and `#define setContextModule(fr, ctx) setContextModule__(fr, ctx)` makes the call sites use the inline form; MOD2)
# DIVERGES: the module is an index into the database's table.
"Frame `fr` runs in context module `context` (an index): `setContextModule__!` (pl-wam.c `setContextModule`)."
function setContextModule!(fr::localFrame, context::Int)::Nothing
    return setContextModule__!(fr, context)         # setContextModule__(fr, context)
end

# PORT: pl-wam.c checkCallAtContextInstantiation
# (pl-wam.c:1851-1888 at the pin; MOD3b) "Verify that p is of the shape @(Goal,Module) that is
# sufficiently instantiated to avoid teh compiler to generate a meta-call for it. Other errors will
# find their way to the user in other ways."
# DIVERGES: on a LOCATION (`_deref_loc`, as `stripModuleName_cells`); `canBind(*m)` is an unbound or
# an attributed cell (`DU_CELL`, `DU_ATTVAR`); `hasFunctor(*g, FUNCTOR_colon2)` is `_is_colon2_word`.
"Whether the `@(Goal, Module)` at location `p` is instantiated enough to compile, raising the instantiation error when not (pl-wam.c)."
function checkCallAtContextInstantiation(ld::PL_local_data{T}, p::Int)::Bool where {T}
    _, pw, _ = _deref_loc(ld, p)                    # deRef(p)
    mk, _, _ = _deref_loc(ld, valPtr(pw) + 2)       # m = argTermP(*p, 1); deRef(m)
    (mk == DU_CELL || mk == DU_ATTVAR) && return PL_error(ld, ERR_INSTANTIATION)   # canBind(*m)
    ok, gloc, _ = stripModuleName_cells(ld, valPtr(pw) + 1)    # g = argTermP(*p, 0); deRef(g); g = stripModuleName(g, &pm)
    ok || return false
    gk, gw, _ = gloc
    if _is_colon2_word(ld, gk, gw)                  # hasFunctor(*g, FUNCTOR_colon2)
        mk, _, _ = _deref_loc(ld, valPtr(gw) + 1)   # m = argTermP(*g, 0); deRef(m)
        (mk == DU_CELL || mk == DU_ATTVAR) && return PL_error(ld, ERR_INSTANTIATION)   # canBind(*m)
        gk, _, _ = _deref_loc(ld, valPtr(gw) + 2)   # g = argTermP(*g, 1); deRef(g)
    end
    (gk == DU_CELL || gk == DU_ATTVAR) && return PL_error(ld, ERR_INSTANTIATION)   # canBind(*g)
    return true
end

# ORIGINAL: upstream's `setVar(*valTermRef(t))` for the exception term references (pl-wam.c
# resumeAfterException, restore_after_query): the reference's PERMANENT cell (src/pl-setup.jl
# `emptyStacks!`) unbound again, and the slot pointing at it — it held the ball as a value. A
# fresh cell allocated here (until 2026-10-15) died with the next `Undo!` while the slot kept
# pointing at its position; the next query laid a compound there and `classify_exception`
# read a functor cell as a value word (test/db/test_db.jl, test_catch_swipl.jl: BoundsError).
"Make exception term reference `t` an unbound variable again: its permanent cell, `exception_cells + off`."
@inline function _reset_exception_slot!(ld::PL_local_data, t::Int, off::Int)::Nothing
    c = ld.exception_cells + off
    ld.gstack[c] = word(0)                          # setVar(*p)
    ld.slots[t + 1] = makeRefG(c)
    return nothing
end

# PORT: pl-wam.c resumeAfterException
# DIVERGES: `outofstack` is the overflowing stack's name or `nothing` (NULL), `outofstack->gc` its policy's `gc` (`_outofstack_gc`; G1-C decision 2);
# the `gced_size`s are `ld.gc.global_policy`/`trail_policy`'s; `fr_rewritten` is a frame index (WAM2).
# Since S13DIVWAM `clear_low_c_stack` and `updatePendingThreadSignals` (pl-wam.c:1981-1985; src/pl-thread.jl).
"""
    resumeAfterException(ld, clear, outofstack)

After an exception: clear it (when `clear`), consider a stack collection, trim the stacks (their spares
reserved again) and resume normal operation (pl-wam.c).
"""
function resumeAfterException(
    ld::PL_local_data{T}, clear::Bool, outofstack::Union{Nothing, Symbol}
)::Nothing where {T}
    if clear
        ld.exception_term = 0
        ld.exception_fr_rewritten = 0                           # LD->exception.fr_rewritten = 0
        _reset_exception_slot!(ld, ld.exception_bin, 0)         # setVar(*valTermRef(LD->exception.bin))
        _reset_exception_slot!(ld, ld.exception_printed, 1)     # setVar(*valTermRef(LD->exception.printed))
        _reset_exception_slot!(ld, ld.exception_pending, 3)     # setVar(*valTermRef(LD->exception.pending))
    end
    # GC-POINT pl-wam.c:1966-1977
    #   if ( outofstack && outofstack->gc )
    #   { LD->stacks.global.gced_size = 0;
    #     LD->stacks.trail.gced_size  = 0;
    #   }
    #   if ( !considerGarbageCollect((Stack)NULL) )
    #   { trimStacks((outofstack != NULL));
    #   } else
    #   { trimStacks(false);  /* just re-enable the spare stacks */
    #     if ( outofstack != NULL )
    #       LD->trim_stack_requested = true;  /* next time with resize */
    #   }
    if outofstack !== nothing && _outofstack_gc(ld, outofstack)
        ld.gc.global_policy.gced_size = 0
        ld.gc.trail_policy.gced_size = 0
    end
    if !considerGarbageCollect(ld, nothing)
        trimStacks!(ld, outofstack !== nothing)
    else
        trimStacks!(ld, false)                      # just re-enable the spare stacks
        if outofstack !== nothing
            ld.trim_stack_requested = true          # next time with resize
        end
    end
    ld.exception_processing = false
    ld.outofstack = nothing                         # LD->outofstack = NULL
    clear_low_c_stack(ld)
    updatePendingThreadSignals(ld)                  # O_PLMT
    return nothing
end

# ORIGINAL (G1-C): upstream's `outofstack->gc` (pl-incl.h `struct stack`, field `gc`). The kernel's stacks are not structs (`ld.gc`'s three `gc_stack_policy`s carry `gc`, pl-setup.c:1629-1636 `init_stack(..., gc)`:
# global and trail true, local false; `:stack` is `GD->combined_stack`, whose `gc` is set true by `setupProlog`, pl-setup.c:127-129); `stack` is the name `LD->outofstack` keeps (G1-C decision 2). The argument stack never overflows here.
"`outofstack->gc`: can the stack named `stack` be garbage collected (its `init_stack` flag)?"
function _outofstack_gc(ld::PL_local_data, stack::Symbol)::Bool
    if stack === :global
        return ld.gc.global_policy.gc
    elseif stack === :trail
        return ld.gc.trail_policy.gc
    elseif stack === :stack
        return true                                 # GD->combined_stack.gc
    end
    return ld.gc.local_policy.gc
end

# PORT: pl-wam.c exceptionUnwindGC
# DIVERGES: the `gced_size`s are `ld.gc.global_policy`/`trail_policy`'s; the collector is given the VM-state callback (`get_vmi_state`) as every
# kernel caller of `garbageCollect` is. Its one caller, `dbg_except_start_tracer` (pl-wam.c:2857), runs from `b_throw_unwind_debug`
# in the run loop (pl-vmi.c:5196).
"Before the tracer starts on an exception: reset the `gced_size`s, request a trim and collect when one is due (pl-wam.c `exceptionUnwindGC`)."
function exceptionUnwindGC(ld::PL_local_data)::Nothing
    # GC-POINT pl-wam.c:1990-1999
    #   LD->stacks.global.gced_size = 0;
    #   LD->stacks.trail.gced_size = 0;
    #   LD->trim_stack_requested = true;
    #   if ( considerGarbageCollect(NULL) )
    #   { garbageCollect(GC_EXCEPTION);
    #     enableSpareStacks();
    #   }
    ld.gc.global_policy.gced_size = 0
    ld.gc.trail_policy.gced_size = 0
    ld.trim_stack_requested = true
    if considerGarbageCollect(ld, nothing)
        garbageCollect(ld, Int(GC_EXCEPTION); vmi_state_of=get_vmi_state)
        enableSpareStacks!(ld)
    end
    return nothing
end

"""
    PrologThrow()

The kernel's `longjmp` for `PL_throw` (decision 1): thrown, with the exception pending, by a callback
that raises a Prolog exception out of a call; `PL_next_solution` catches it and re-enters its run
loop at the `except` arm. Nothing raises it yet: the foreign predicates ported (V5a2) raise with
`PL_raise_exception` and return false, never `PL_throw`.
"""
struct PrologThrow <: Exception end

# PORT: pl-wam.c initVM
# DIVERGES: returns the top clause and its reference for the database's global data (one per
# database, no process-wide `GD`), its predicate `$c_call_prolog/0` given.
"""
    initVM(dc_call_prolog) -> (top_clause, top_cref)

The one-instruction clause a query's frame returns to — `I_EXITQUERY` — and its reference
(pl-wam.c): created at generation 0, never erased, in no clause list.
"""
function initVM(dc::Procedure{T})::Tuple{Clause{T}, ClauseRef{T}} where {T}
    cl = Clause{T}(
        dc.definition,                  # cl->predicate = PROCEDURE_dc_call_prolog->definition
        gen_t(0),
        ~gen_t(0),                      # cl->generation.erased = ~(gen_t)0
        clsize_t(0),
        clsize_t(0),
        UInt32(0),
        code[I_EXITQUERY],              # cl->code_size = 1; cl->codes[0] = encode(I_EXITQUERY)
        T[],
        Procedure{T}[],
        UInt32(0), UInt32(0), UInt32(0),  # no source
        clsize_t(0)                     # no shared slots
    )
    cref = ClauseRef{T}(nothing, word(0), cl, nothing)     # GD->clauses.top_cref.value.clause = cl
    return (cl, cref)
end

# ── the query API (decision 1) ────────────────────────────────────────────────────────────────────
"`PL_Q_DETERMINISTIC|PL_Q_EXT_STATUS` (pl-vmi.c `DET_EXIT`): a deterministic answer reported as such."
const DET_EXIT = PL_Q_DETERMINISTIC | PL_Q_EXT_STATUS

# PORT: pl-wam.c NDEBUG_SAVE_FLAGS
# DIVERGES: upstream defines it as `RUN_MODE_NORMAL`, a constant of src/os/pl-prologflag.jl,
# which is included after this file, so the two bits are written out.
"The flag-mask bits a `PL_Q_NODEBUG` query saves and restores (pl-wam.c)."
const NDEBUG_SAVE_FLAGS =
    prologFlagMask(PLFLAG_LASTCALL) | prologFlagMask(PLFLAG_VMI_BUILTIN)

# PORT: pl-wam.c PL_open_query
# P3: a `PL_Q_NODEBUG` query saves the depth limit and lifts it (`O_LIMIT_DEPTH`; `restore_after_query` puts it back), so a
# hook run from inside `call_with_depth_limit/3` is not counted.
# DIVERGES: the query is a record at `lTop`, with its CHP_TOP choice point and its top frame and
# frame as records at upstream's offsets (since V3; src/pl-incl.jl); its handle is its position
# (decision 1). It records its database in `ld.GD` (since V9c), which a built-in reads where
# upstream reads its global `GD` (src/pl-global.jl), and refuses a local data that a second stack
# overflow made unusable (since V5d; `outOfStack!`, src/pl-alloc.jl).
# An argument that is an unbound variable is globalised by its copy (`_slot_link!`, S13LV2), where upstream calls
# `globalizeTermRef` on every argument first. Of the debugger state `PL_Q_NODEBUG` saves: all there (`FR_HIDE_CHILDS`, `suspendTrace`,
# `debugging`, the run-mode flags, the depth limit). `updateAlerted` since AV3 (the wakeup
# bit); the context module of a transparent predicate since MOD2 (`ctx`, a module record, or
# `nothing` for upstream's NULL). The profiler's nodes since VMID1 (pl-wam.c:3016-3021,
# 3091-3094 at swipl-devel 18168e629eab).
"""
    PL_open_query(gd, ld, ctx, flags, proc, args) -> qid, or 0

Open a query of procedure `proc` on the term references `args, args+1, …` (pl-wam.c). The caller
must hold an open foreign frame; the query becomes the innermost one.
"""
function PL_open_query(
    gd::PL_global_data{T}, ld::PL_local_data{T}, ctx::Union{Nothing, module_t{T}},
    flags::UInt32,
    proc::Procedure{T}, args::Int
)::Int where {T}
    # an engine runs queries on the database it was made for: its atom words name GD->atoms (L1b)
    @assert ld.atoms === gd.atoms "PL_open_query: the engine was made for another database (PL_local_data{T}(gd))"
    @assert ld.atom_symbols === gd.atom_symbols "PL_open_query: the engine reads another database's atom symbols"
    env = ld.environment_frame
    @assert env == 0 || ld.fliframes[ld.fli_context].base > ld.frames[env].base
    @assert ld.lTop >=
        refFliP(ld.fliframes[ld.fli_context].base, ld.fliframes[ld.fli_context].size)

    ld.unusable && error(                       # (after a second overflow: see outOfStack!)
        "PL_open_query: this local data is unusable after a second local-stack overflow; " *
        "create a fresh PL_local_data"
    )
    ld.GD = gd                                  # (the built-ins' GD; see above)
    def = getProcDefinedDefinition(gd, ld, proc.definition)    # resolve can call-back
    ld.exception_term != 0 && return 0          # the autoloader raised (SYNC 11.0.4: 888c722f7)
    arity = def.arity

    lneeded = SIZEOF_QUERYFRAME + MAXARITY
    if !ensureLocalSpace(ld, lneeded)
        return 0
    end

    qf = pushQuery!(ld, ld.lTop)                # qf = (QueryFrame)lTop;
    q = ld.queries[qf]
    q.saved_ltop = ld.lTop

    ch = pushChoice!(ld, q.base + QF_CHOICE)    # the embedded choice, top frame and frame
    top = pushFrame!(ld, q.base + QF_TOP_FRAME)
    fr = pushFrame!(ld, q.base + QF_FRAME)
    q.choice, q.top_frame, q.frame = ch, top, fr

    t = ld.frames[top]                          # fill top-frame
    t.parent = 0
    t.predicate = gd.procedures_dc_call_prolog0.definition
    t.programPointer = ld.null_code
    t.clause = gd.clauses_top_cref
    if ld.profile.active != PROF_INACTIVE       # #ifdef O_PROFILE  if ( LD->profile.active )
        t.prof_node = profCall(ld, t.predicate::Definition{T})  # top->prof_node = profCall(top->predicate);
    else
        t.prof_node = 0                         # top->prof_node = NULL;
    end
    if env != 0
        setNextFrameFlags(t, ld.frames[env])
        t.flags &= ~FR_INRESET                  # shift/1 can't pass callbacks
    else
        t.flags = FR_MAGIC
        t.level = UInt32(0)
    end
    f = ld.frames[fr]
    f.parent = top
    setNextFrameFlags(f, t)
    t.flags |= FR_HIDE_CHILDS
    f.programPointer = Code(gd.clauses_top_clause, 1)

    if flags == UInt32(1)                       # compatibility: `true`
        flags = PL_Q_NORMAL
    elseif flags == UInt32(0)                   # `false`
        flags = PL_Q_NODEBUG
    end
    flags &= ~PL_Q_DETERMINISTIC                # mask reserved flags

    q.magic = QID_MAGIC
    q.foreign_frame = 0
    q.flags = flags
    q.saved_environment = env
    @assert parentFrame(ld, top) == env
    q.saved_bfr = ld.BFR
    q.aSave = ld.aTop
    q.solutions = 0
    fill!(q.data, Ptr{Cvoid}(0))                # a fresh queryRef: `data[]` is user data, none yet
    q.exception = 0
    q.yield_term = 0                            # qf->yield.term = 0
    q.yield_wstate = wakeup_state(0, UInt8(0), UInt32(0))   # qf->yield.wstate.fid = 0
    q.registers_fr = 0                          # invalid
    q.next_environment = 0                      # see D_BREAK
    # fill frame arguments
    ap = argFrameP(f.base, 0)
    for n in 0:(arity - 1)
        _slot_link!(ld, ap + 1, args + n + 1)          # *ap++ = linkValI(…) — words (L1c)
        ap += 1
    end
    ld.lTop = ap                                # lTop above the arguments

    if (flags & PL_Q_NODEBUG) != 0
        f.flags |= FR_HIDE_CHILDS
        suspendTrace(ld, true)                              # suspendTrace(true)
        q.debugSave = ld.debugstatus_debugging              # qf->debugSave = debugstatus.debugging
        ld.debugstatus_debugging = false                    # debugstatus.debugging = false
        q.flags_saved = ld.prolog_flag_mask & NDEBUG_SAVE_FLAGS # qf->flags_saved
        setPrologRunMode!(ld, RUN_MODE_NORMAL)      # setPrologRunMode(RUN_MODE_NORMAL)
        q.saved_depth_limit = ld.depth_info_limit           # qf->saved_depth_limit   = LD->depth_info.limit
        q.saved_depth_reached = ld.depth_info_reached       # qf->saved_depth_reached = LD->depth_info.reached
        ld.depth_info_limit = DEPTH_NO_LIMIT                # LD->depth_info.limit    = DEPTH_NO_LIMIT
    end
    f.predicate = def
    f.clause = nothing
    f.fctx = UInt(0)                            # (NF1: upstream's same word, see `localFrame`)
    # create initial choicepoint
    c = ld.choices[ch]
    c.type = CHP_TOP
    c.parent = 0
    c.frame = top
    c.prof_node = 0                             # qf->choice.prof_node = NULL;  (O_PROFILE)
    f.prof_node = 0                             # fr->prof_node = NULL;  /* true? */
    c.mark = Mark(ld)
    setGenerationFrame(gd, ld, fr)
    # context module (MOD2; pl-wam.c:3092-3099 at the pin):
    #   if ( ison(def, P_TRANSPARENT) )
    #   { if ( ctx ) setContextModule(fr, ctx);
    #     else if ( qf->saved_environment ) setContextModule(fr, contextModule(qf->saved_environment));
    #     else setContextModule(fr, MODULE_user); }
    if (def.flags & P_TRANSPARENT) != 0
        if ctx !== nothing
            setContextModule!(f, ctx.index)
        elseif q.saved_environment != 0
            setContextModule!(f, contextModule(gd, ld, q.saved_environment))
        else
            setContextModule!(f, MODULE_user(gd).index)
        end
    end
    # publish environment
    ld.BFR = ch
    ld.environment_frame = fr
    q.parent = ld.query
    ld.query = qf
    updateAlerted(ld)

    return QidFromQuery(ld, qf)
end

# PORT: pl-wam.c discard_query
"Discard the choice points and frames a non-deterministic query left (pl-wam.c)."
function discard_query(ld::PL_local_data{T}, qid::Int)::Nothing where {T}
    q = ld.queries[QueryFromQid(ld, qid)]
    discardChoicesAfter(ld, q.frame, FINISH_CUT)
    q = ld.queries[QueryFromQid(ld, qid)]       # may be shifted
    discardFrame(ld, q.frame)
    qfr = ld.frames[q.frame]
    if (qfr.flags & FR_WATCHED) != 0
        setLTop!(ld, argFrameP(qfr.base, (qfr.predicate::Definition{T}).arity))
        frameFinished(ld, q.frame, FINISH_CUT)
    end
    return nothing
end

# PORT: pl-wam.c restore_after_query
# DIVERGES: lowering `lTop` drops the query's records and everything above them (decision
# 3). Of the debugger state of `PL_Q_NODEBUG`: the depth limit since P3,
# `suspendTrace(false)` since WAM2D, `debugging` since S13DL, run-mode flags since S13DP.
# `updateAlerted` since AV3 (the wakeup bit).
"Restore the state the query was opened in (pl-wam.c)."
function restore_after_query(ld::PL_local_data{T}, qf::Int)::Nothing where {T}
    q = ld.queries[qf]
    if q.exception != 0 && ld.exception_term == 0
        _reset_exception_slot!(ld, ld.exception_printed, 1)     # setVar(*valTermRef(LD->exception.printed))
    end

    DiscardMark(ld, ld.choices[q.choice].mark)

    ld.query = q.parent
    ld.BFR = q.saved_bfr
    ld.environment_frame = q.saved_environment
    _reset_argument_stack!(ld, q)
    lowerLTop!(ld, q.saved_ltop)
    if (q.flags & PL_Q_NODEBUG) != 0                # if ( ison(qf, PL_Q_NODEBUG) ) …
        suspendTrace(ld, false)                     #   suspendTrace(false)
        ld.debugstatus_debugging = q.debugSave      #   debugstatus.debugging  = qf->debugSave
        ld.prolog_flag_mask &= ~NDEBUG_SAVE_FLAGS   # mask.flags[0] &= ~NDEBUG_SAVE_FLAGS
        ld.prolog_flag_mask |= q.flags_saved        #   mask.flags[0] |= qf->flags_saved
        ld.depth_info_limit = q.saved_depth_limit   #   LD->depth_info.limit   = qf->saved_depth_limit
        ld.depth_info_reached = q.saved_depth_reached   # LD->depth_info.reached = qf->saved_depth_reached
    end
    updateAlerted(ld)
    return nothing
end

# Shared by `PL_cut_query` and `PL_close_query` (upstream's two bodies are identical but the `Undo`).
function _end_query(ld::PL_local_data{T}, qid::Int, close::Bool)::Int where {T}
    rc = 1
    if qid != 0
        qf = QueryFromQid(ld, qid)
        if qf == 0 || ld.query != qf            # DIVERGES: 0 is a closed or stale handle
            return PL_S_NOT_INNER
        end
        q = ld.queries[qf]
        @assert q.magic == QID_MAGIC
        if q.foreign_frame != 0
            PL_close_foreign_frame(ld, q.foreign_frame)
        end

        if (q.flags & PL_Q_DETERMINISTIC) == 0
            exbefore = ld.exception_term != 0

            discard_query(ld, qid)
            q = ld.queries[QueryFromQid(ld, qid)]
            if !exbefore && ld.exception_term != 0
                rc = 0
            end
        end

        if close && !(q.exception != 0 && (q.flags & PL_Q_PASS_EXCEPTION) != 0)
            Undo!(ld, ld.choices[q.choice].mark)
        end

        qm = ld.choices[q.choice].mark          # (read before restore_after_query drops the records)
        restore_after_query(ld, qf)
        _release_frozen!(ld, qm, close)         # e5 (b): the outermost query's end
        q.magic = QID_CMAGIC                    # disqualify the frame
    end
    return rc
end

# PORT: pl-wam.c PL_cut_query
"End query `qid`, keeping the bindings of its last answer (pl-wam.c): 1, 0, or `PL_S_NOT_INNER`."
PL_cut_query(ld::PL_local_data{T}, qid::Int) where {T} = _end_query(ld, qid, false)::Int

# PORT: pl-wam.c PL_close_query
"End query `qid`, undoing its bindings (pl-wam.c): 1, 0, or `PL_S_NOT_INNER`."
PL_close_query(ld::PL_local_data{T}, qid::Int) where {T} = _end_query(ld, qid, true)::Int

# PORT: pl-wam.c PL_exception
"The exception query `qid` raised (a new term reference), or 0; with `qid` 0, the pending one (pl-wam.c)."
function PL_exception(ld::PL_local_data{T}, qid::Int)::Int where {T}
    if qid != 0
        q = ld.queries[QueryFromQid(ld, qid)]

        if q.exception != 0
            env = ld.environment_frame
            if env != 0 && ld.fliframes[ld.fli_context].base <= ld.frames[env].base
                fatalError_noreturn(ld, "PL_exception(): No foreign environment")
            end

            ex = PL_new_term_ref(ld)
            PL_put_term(ld, ex, q.exception)
            return ex
        end

        return 0
    end
    return ld.exception_term
end

# PORT: pl-wam.c PL_current_query
"The handle of the innermost open query, or 0 (pl-wam.c)."
function PL_current_query(ld::PL_local_data{T})::Int where {T}
    if ld.query != 0 && ld.queries[ld.query].magic == QID_MAGIC
        return QidFromQuery(ld, ld.query)
    end
    return 0
end

# PORT: pl-wam.c PL_can_yield
# (pl-wam.c:3253-3261 at the pin)
# DIVERGES: `HAS_LD` is always true here (the local data is an argument).
"Whether the innermost query was opened with `PL_Q_ALLOW_YIELD`, so the VM may yield from it (pl-wam.c)."
function PL_can_yield(ld::PL_local_data)::Bool
    return ld.query != 0 &&                                             # LD->query
           ld.queries[ld.query].magic == QID_MAGIC &&                   # LD->query->magic == QID_MAGIC
           (ld.queries[ld.query].flags & PL_Q_ALLOW_YIELD) != 0         # ison(LD->query, PL_Q_ALLOW_YIELD)
end

# PORT: pl-wam.c PL_yielded
# DIVERGES: `qid` is the query's handle (a position, decision 1); the term reference is an `Int` (0 = none).
"The term reference an engine's `I_YIELD` left in query `qid`, to be read after `PL_next_solution` returned the yield code (pl-wam.c)."
function PL_yielded(ld::PL_local_data{T}, qid::Int)::Int where {T}
    qf = ld.queries[QueryFromQid(ld, qid)]          # QueryFrame qf = QueryFromQid(qid)
    return qf.yield_term                            # return qf->yield.term
end

# PORT: pl-wam.c PL_query_engine
# DIVERGES: a query handle is a position in ONE engine's local stack (`QueryFromQid`), no record holds an `engine` field: the engine
# of a query is the `ld` it is opened on, which is passed in.
"The engine (`PL_engine_t`) query `qid` runs on: `ld` (pl-wam.c)."
PL_query_engine(ld::PL_local_data, qid::Int) = ld  # return qid->engine

# PORT: pl-wam.c PL_set_query_data
# DIVERGES: the user data of a query is the pool record's `data` vector (`queryFrame`; upstream keeps it in the qid's own
# `queryRef`).
"Store `data` as query `qid`'s user data number `offset` (0 .. `PL_MAX_QUERY_DATA`-1); returns the previous value, `C_NULL` for none (pl-wam.c)."
function PL_set_query_data(ld::PL_local_data, qid::Int, offset::Integer, data::Ptr{Cvoid})
    if 0 <= offset < PL_MAX_QUERY_DATA                  # if ( offset < PL_MAX_QUERY_DATA )
        q = ld.queries[QueryFromQid(ld, qid)]
        old = q.data[offset + 1]                        # void *old = qid->data[offset]
        q.data[offset + 1] = data                       # qid->data[offset] = data
        return old
    end
    PL_api_error(ld, "PL_set_query_data(): invalid offset")
    return Ptr{Cvoid}(0)
end

# PORT: pl-wam.c PL_query_data
# DIVERGES: as `PL_set_query_data`: the record's `data` vector.
"Query `qid`'s user data number `offset`, `C_NULL` for none (pl-wam.c)."
function PL_query_data(ld::PL_local_data, qid::Int, offset::Integer)
    if 0 <= offset < PL_MAX_QUERY_DATA                  # if ( offset < PL_MAX_QUERY_DATA )
        return ld.queries[QueryFromQid(ld, qid)].data[offset + 1]   # return qid->data[offset]
    end
    PL_api_error(ld, "PL_query_data(): invalid offset")
    return Ptr{Cvoid}(0)
end

# PORT: pl-wam.c dbg_except_start_tracer
# DIVERGES: the `DEBUG(MSG_STACK_OVERFLOW, ...)` line is left out (void without O_DEBUG). `trace_if_space` is src/pl-trace.jl's.
# SYNC 11.0.4: 208da714f: `startCritical`/`endCritical` for the bare count. Its caller is `b_throw_unwind_debug` in the run loop (pl-vmi.c:5196).
"Before the tracer shows an uncaught exception: collect and trim, and start the tracer when there is room; true when it started (pl-wam.c)."
function dbg_except_start_tracer(ld::PL_local_data{T})::Bool where {T}
    exceptionUnwindGC(ld)
    if trace_if_space(ld)
        startCritical(ld)                               # do not handle signals
        trimStacks!(ld, false)
        if !printMessage(ld, :error, ld.exception_term)
            Sdprintf(Serror(ld)::IOSTREAM, "Failed to print exception message\n")
        end
        endCritical(ld)
        return true
    end

    return false
end

# PORT: pl-wam.c dbg_except_discard_frame
# DIVERGES: `LD->environment` is `ld.environment_frame` (a frame index); the frames never move, so upstream's reason for re-reading it
# (a GC or stack shift during the discard) does not arise, and it is re-read all the same. Its caller is
# `b_throw_unwind_debug` in the run loop (pl-vmi.c:5189 at the pin).
"Discard the innermost frame while unwinding an exception in debug mode: its choice points, the frame, and `frameFinished` when watched (pl-wam.c)."
function dbg_except_discard_frame(ld::PL_local_data)::Nothing
    if (ld.frames[ld.environment_frame].flags & FR_WATCHED) != 0    # if ( ison(LD->environment, FR_WATCHED) )
        dbg_discardChoicesAfter(ld, ld.environment_frame, FINISH_EXTERNAL_EXCEPT)
        discardFrame(ld, ld.environment_frame)
        frameFinished(ld, ld.environment_frame, FINISH_EXCEPT)
    else
        dbg_discardChoicesAfter(ld, ld.environment_frame, FINISH_EXTERNAL_EXCEPT_UNDO)
        discardFrame(ld, ld.environment_frame)
    end
    return nothing
end

# PORT: pl-wam.c is_yieled_exception
# DIVERGES: `ld` is an argument; `LD->query->yield.wstate` is the current query's pool record's `yield_wstate`, and the saved ball's
# term reference is `wakeup_state_exception`'s (src/pl-attvar.jl, SMALLGAP3). Its caller, the resume branch of
# `PL_next_solution`, asks before `restoreWakeup` ends the frame (S13YLD).
"Whether the exception `ex` is the one that `debug_yield` set aside, at the exception port (pl-wam.c)."
function is_yieled_exception(ld::PL_local_data{T}, ex::term_t)::Bool where {T}
    if ld.trace_yield_port == EXCEPTION_PORT        # if ( LD->trace.yield.port == EXCEPTION_PORT )
        yielded = wakeup_state_exception(ld, ld.queries[ld.query].yield_wstate)

        return yielded != 0 && PL_same_term(ld, yielded, ex)    # return yielded && PL_same_term(yielded, ex)
    end

    return false
end

# ── the break hook's helpers (pl-wam.c: protect_var, unify_gl, put_call_goal) ───────────────────────────────────────
# PORT: pl-wam.c protect_var
# DIVERGES: `l` is the POSITION of a frame variable (a slot; `varFrameP`), upstream's `Word`. The new term
# reference holds a reference to the slot itself, for the collector only (`mark_local_variable`); `_deref_loc` follows it. The
# reference takes no new cell (`_new_term_ref_word!`, as `PL_new_term_ref_noshift`); `assert(0)` for no room, as upstream's.
"Make a term reference hold what the frame variable at position `l` refers to, so a collection marks it (pl-wam.c)."
function protect_var(ld::PL_local_data{T}, l::Int)::Nothing where {T}
    t = _new_term_ref_word!(ld, word(0))                # term_t t = PL_new_term_ref_noshift()
    if t != 0
        ld.slots[t + 1] = makeRefLok(l + 1)             # *valTermRef(t) = makeRefLok(v)
    else
        @assert false "protect_var: cannot happen due to MINFOREIGNSIZE"
    end
    return nothing
end

# PORT: pl-wam.c unify_gl
# DIVERGES: `g` is a global cell and `l` a frame variable's position. An unbound slot is bound to `g`, trailed (S13LV2). For
# a variable that is a global cell already `g` gets a reference to it, where upstream binds the older cell to `g`. `_cell_link!`
# (`linkValI`) covers the other branches: a variable (or an attributed variable) its reference, any other term its word.
"Store in the global cell `g` what the frame variable at position `l` refers to; `has_firstvar` first protects it (pl-wam.c)."
function unify_gl(ld::PL_local_data, g::Int, l::Int, has_firstvar::Bool)::Nothing
    has_firstvar && protect_var(ld, l)
    if isVar(ld.slots[l + 1])                           # if ( isVar(*l) )
        ld.gstack[g] = word(0)                          # setVar(*g)
        _bind_const!(ld, -(l + 1), makeRefG(g))         # *l = makeRefG(g); LTrail(l)
    else
        _cell_link!(ld, g, l + 1)                       # deRef(l); the other branches, as `linkValI`
    end
    return nothing
end

# PORT: pl-wam.c put_call_goal
# DIVERGES: `proc` is a `Procedure`; the functor is looked up as a word (`FunctorDef` has no record here); `NFR` is the running
# query's `next_environment` (a local-stack position, as upstream's); the compound is laid out in one piece at `gTop` and cannot
# fail to allocate (the stack grows), so upstream's `if ( !gt ) return false` goes.
"Put in term reference `t` the goal of the call about to be made — the predicate of `proc` applied to the next frame's arguments (pl-wam.c)."
function put_call_goal(
    ld::PL_local_data{T}, t::term_t, proc::Procedure{T}
)::Bool where {T}
    def = proc.definition::Definition{T}
    arity = def.arity

    if arity > 0
        NFR = ld.queries[ld.query].next_environment     # LocalFrame NFR = LD->query->next_environment
        ap = argFrameP(NFR, 0)                          # Word ap = argFrameP(NFR, 0)
        fw = lookupVolatileFunctor(ld, _atom_word!(ld, def.name), arity)
        gt = _alloc_compound!(ld, fw, arity)            # Word gt = allocGlobal(fd->arity+1); *gp++ = fd->functor
        for i in 0:(arity - 1)
            unify_gl(ld, gt + 1 + i, ap + i, false)     # unify_gl(gp++, ap++, false)
        end
        ld.slots[t + 1] = consPtr(gt, TAG_COMPOUND | STG_GLOBAL)    # *valTermRef(t) = consCompound(gt)
    else
        ld.slots[t + 1] = _atom_word!(ld, def.name)     # *valTermRef(t) = fd->name
    end

    return true
end

# ── the break hook: put_vm_call and callBreakHook (pl-wam.c) ─────────────────────────────────────────────────────────
# PORT: pl-wam.c break_action as BRK_ERROR
"What `callBreakHook` decides (pl-wam.c `break_action`): an exception."
const BRK_ERROR = 0
"What `callBreakHook` decides (pl-wam.c `break_action`): continue execution."
const BRK_CONTINUE = 1
"What `callBreakHook` decides (pl-wam.c `break_action`): trace from here."
const BRK_TRACE = 2
"What `callBreakHook` decides (pl-wam.c `break_action`): debug from here."
const BRK_DEBUG = 3
"What `callBreakHook` decides (pl-wam.c `break_action`): call the term the hook returned."
const BRK_CALL = 4

# The functor word of `name/arity` (upstream's `FUNCTOR_*` constants and `PL_new_functor`).
_vm_functor(ld::PL_local_data{T}, name::Symbol, arity::Int) where {T} =
    lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, name)), arity)

# PORT: pl-wam.c put_vm_call
# DIVERGES: `fr` is the frame INDEX, upstream's `frref` (a term reference holding the frame, re-read through `valTermRef(frref)`
# because a stack shift may move it; frames and choice points are indices here and never move). `PC` is the position of the
# instruction's opcode in the frame's clause `codes` (1-based, as the run loop's `PC`), so `PC[k]` is `codes[PC + k]`; a
# procedure operand is an index in the clause's procedure table, a module operand an index in `gd.modules`, the constant of
# `B_EQ_VC` & co a literal (`clause.literals[operand]`, put as `_word_of!`), the integer of `B_ARG_CF` and `A_ADD_FC` a signed
# code. `pop` is returned as the second value (upstream's `int *pop`). The compounds are laid in ONE block by
# `allocGlobalCells!` (upstream's `allocGlobal`), which cannot fail, so `if ( !gt ) return false` goes; `setVar(*a)` of a first
# variable is the word 0 in its slot; the arithmetic operands are the numbers of `ld.arith_numbers` (`argvArithStack`). `FUNCTOR_*`
# are looked up (`_vm_functor`). Its caller is `callBreakHook`.
"""
    put_vm_call(ld, t, fr, PC, op, has_firstvar) -> (Bool, pop)

Put in term reference `t` the description of the instruction `op` at `PC` of frame `fr`'s clause a break-point applies to, a
`call(Goal)` term, and the number of arithmetic-stack entries it consumed `pop` (pl-wam.c).
"""
function put_vm_call(
    ld::PL_local_data{T}, t::term_t, fr::Int, PC::Int, op::code, has_firstvar::Bool
)::Tuple{Bool, Int} where {T}
    gd = _query_gd(ld)
    fl = ld.frames[fr]
    cl = (fl.clause::ClauseRef{T}).clause::Clause{T}
    codes = cl.codes
    base = fl.base
    call1 = _vm_functor(ld, :call, 1)                   # FUNCTOR_call1

    if op == I_CALL || op == I_DEPART                   # procedure
        proc = cl.procedures[Int(codes[PC + 1])]
        return (put_call_goal(ld, t, proc) && PL_cons_functor_v(ld, t, call1, t), 0)
    elseif op == I_CALLM || op == I_DEPARTM             # module, procedure
        m = gd.modules[Int(codes[PC + 1])]
        av = PL_new_term_refs(ld, 2)
        rc =
            av != 0 &&
            PL_put_atom(ld, av + 0, m.atom) &&
            put_call_goal(ld, av + 1, cl.procedures[Int(codes[PC + 2])]) &&
            PL_cons_functor_v(ld, t, _vm_functor(ld, :(:), 2), av) &&
            PL_cons_functor_v(ld, t, call1, t)
        return (rc, 0)
    elseif op == I_CALLATM || op == I_DEPARTATM         # procm, contextm, proc: call(@(procm:g, contextm))
        procm = gd.modules[Int(codes[PC + 1])]
        contextm = gd.modules[Int(codes[PC + 2])]
        av = PL_new_term_refs(ld, 2)
        rc =
            av != 0 &&
            PL_put_atom(ld, av + 0, procm.atom) &&
            put_call_goal(ld, av + 1, cl.procedures[Int(codes[PC + 3])]) &&
            PL_cons_functor_v(ld, av + 0, _vm_functor(ld, :(:), 2), av) &&
            PL_put_atom(ld, av + 1, contextm.atom) &&
            PL_cons_functor_v(ld, t, _vm_functor(ld, Symbol("@"), 2), av) &&
            PL_cons_functor_v(ld, t, call1, t)
        return (rc, 0)
    elseif op == I_CALLATMV || op == I_DEPARTATMV       # procm, contextm (a variable), proc
        procm = gd.modules[Int(codes[PC + 1])]
        cmv = varFrameP(base, Int(codes[PC + 2]))       # consTermRef(varFrameP(fr, PC[2]))
        av = PL_new_term_refs(ld, 2)
        rc =
            av != 0 &&
            PL_put_atom(ld, av + 0, procm.atom) &&
            put_call_goal(ld, av + 1, cl.procedures[Int(codes[PC + 3])]) &&
            PL_cons_functor_v(ld, av + 0, _vm_functor(ld, :(:), 2), av) &&
            PL_put_term(ld, av + 1, cmv) &&
            PL_cons_functor_v(ld, t, _vm_functor(ld, Symbol("@"), 2), av) &&
            PL_cons_functor_v(ld, t, call1, t)
        return (rc, 0)
    elseif op == I_CALL1
        NFR = ld.queries[ld.query].next_environment     # LocalFrame NFR = LD->query->next_environment
        g = argFrameP(NFR, 0)                           # term_t g = consTermRef(argFrameP(NFR, 0))
        return (PL_cons_functor_v(ld, t, call1, g), 0)
    elseif op == I_CALLN                                # call(call(G, ...))
        extra = codes[PC + 1] % Int
        cf = _vm_functor(ld, :call, 1 + extra)          # PL_new_functor(ATOM_call, 1+extra)
        NFR = ld.queries[ld.query].next_environment
        g = argFrameP(NFR, 0)
        return (PL_cons_functor_v(ld, t, cf, g) && PL_cons_functor_v(ld, t, call1, t), 0)
    elseif op == I_FAIL || op == I_TRUE
        gt = allocGlobalCells!(ld, 2)                   # Word gt = allocGlobal(2)
        ld.gstack[gt] = call1
        ld.gstack[gt + 1] = _atom_word!(
            ld, mk_sym(T, op == I_FAIL ? Symbol("fail") : Symbol("true"))
        )
        ld.slots[t + 1] = consPtr(gt, TAG_COMPOUND | STG_GLOBAL)                      # *valTermRef(t) = consCompound(gt)
        return (true, 0)
    elseif op == B_ARG_CF                               # call(arg(C,T,F))
        gt = allocGlobalCells!(ld, 2 + 1 + 3)
        tm = varFrameP(base, Int(codes[PC + 2]))
        a = varFrameP(base, Int(codes[PC + 3]))
        ld.slots[a + 1] = word(0)                       # setVar(*a)
        ld.gstack[gt] = _vm_functor(ld, :arg, 3)        # FUNCTOR_arg3
        ld.gstack[gt + 1] = consInt(reinterpret(Int64, codes[PC + 1]))     # gt[1] = (word)PC[1]
        unify_gl(ld, gt + 2, tm, has_firstvar)
        unify_gl(ld, gt + 3, a, has_firstvar)
        ld.gstack[gt + 4] = call1
        ld.gstack[gt + 5] = consPtr(gt, TAG_COMPOUND | STG_GLOBAL)
        ld.slots[t + 1] = consPtr(gt + 4, TAG_COMPOUND | STG_GLOBAL)
        return (true, 0)
    elseif op == B_EQ_VC || op == B_NEQ_VC || op == B_UNIFY_VC || op == B_UNIFY_FC
        clean = op == B_UNIFY_FC ? 0x1 : 0x0
        ftor = _vm_functor(
            ld,
            if op == B_EQ_VC
                Symbol("==")
            elseif op == B_NEQ_VC
                Symbol("\\==")
            else
                Symbol("=")
            end,
            2
        )
        gt = allocGlobalCells!(ld, 2 + 1 + 2)           # call(f(V,C))
        v1 = varFrameP(base, Int(codes[PC + 1]))
        (clean & 0x1) != 0 && (ld.slots[v1 + 1] = word(0))    # setVar(*v1)
        ld.gstack[gt] = ftor
        unify_gl(ld, gt + 1, v1, has_firstvar)
        ld.gstack[gt + 2] = _word_of!(ld, cl.literals[Int(codes[PC + 2])])     # gt[2] = (word)PC[2]
        ld.gstack[gt + 3] = call1
        ld.gstack[gt + 4] = consPtr(gt, TAG_COMPOUND | STG_GLOBAL)
        ld.slots[t + 1] = consPtr(gt + 3, TAG_COMPOUND | STG_GLOBAL)
        return (true, 0)
    elseif op == B_EQ_VV || op == B_NEQ_VV || op == B_UNIFY_FF || op == B_UNIFY_VF ||
        op == B_UNIFY_FV || op == B_UNIFY_VV
        clean = if op == B_UNIFY_FF
            0x3
        elseif (op == B_UNIFY_VF || op == B_UNIFY_FV)
            0x1
        else
            0x0
        end
        ftor = _vm_functor(
            ld,
            if op == B_EQ_VV
                Symbol("==")
            elseif op == B_NEQ_VV
                Symbol("\\==")
            else
                Symbol("=")
            end,
            2
        )
        gt = allocGlobalCells!(ld, 2 + 1 + 2)           # call(A=B)
        v1 = varFrameP(base, Int(codes[PC + 1]))
        v2 = varFrameP(base, Int(codes[PC + 2]))
        (clean & 0x1) != 0 && (ld.slots[v1 + 1] = word(0))
        (clean & 0x2) != 0 && (ld.slots[v2 + 1] = word(0))
        ld.gstack[gt] = ftor
        unify_gl(ld, gt + 1, v1, has_firstvar)
        unify_gl(ld, gt + 2, v2, has_firstvar)
        ld.gstack[gt + 3] = call1
        ld.gstack[gt + 4] = consPtr(gt, TAG_COMPOUND | STG_GLOBAL)
        ld.slots[t + 1] = consPtr(gt + 3, TAG_COMPOUND | STG_GLOBAL)
        return (true, 0)
    elseif op == B_UNIFY_EXIT
        if ld.debugstatus_debugging
            return (
                put_call_goal(ld, t, gd.procedures_equals2) &&
                    PL_cons_functor_v(ld, t, call1, t), 0
            )
        end
        return (PL_put_atom(ld, t, mk_sym(T, :unify_exit)), 0)
    elseif op == I_VAR || op == I_NONVAR || op == I_INTEGER || op == I_FLOAT ||
        op == I_NUMBER || op == I_ATOMIC || op == I_ATOM || op == I_STRING ||
        op == I_COMPOUND || op == I_CALLABLE
        gt = allocGlobalCells!(ld, 1 + 1 + 2)           # call(f(A))
        v1 = varFrameP(base, Int(codes[PC + 1]))
        ld.gstack[gt] = _vm_functor(ld, _type_test_name(op), 1)
        unify_gl(ld, gt + 1, v1, has_firstvar)
        ld.gstack[gt + 2] = call1
        ld.gstack[gt + 3] = consPtr(gt, TAG_COMPOUND | STG_GLOBAL)
        ld.slots[t + 1] = consPtr(gt + 2, TAG_COMPOUND | STG_GLOBAL)
        return (true, 0)
    elseif op == A_LT || op == A_LE || op == A_GT || op == A_GE || op == A_EQ || op == A_NE
        ftor = _vm_functor(ld, _arith_goal_name(op), 2)
        n1 = argvArithStack(ld, 2)                      # Number n1 = argvArithStack(2); n2 = n1+1
        av = PL_new_term_refs(ld, 2)
        rc =
            av != 0 &&
            PL_put_number(ld, av + 0, ld.arith_numbers[n1]) &&
            PL_put_number(ld, av + 1, ld.arith_numbers[n1 + 1]) &&
            PL_cons_functor_v(ld, t, ftor, av) &&
            PL_cons_functor_v(ld, t, call1, t)
        return (rc, 2)
    elseif op == A_CMP_VV || op == A_CMP_VI             # call(A <cmp> B)
        gt = allocGlobalCells!(ld, 3 + 2)
        A = varFrameP(base, Int(codes[PC + 2]))
        ld.gstack[gt] = _vm_functor(ld, cmpFunctor(Int(codes[PC + 1])), 2)
        unify_gl(ld, gt + 1, A, has_firstvar)
        if op == A_CMP_VV
            unify_gl(ld, gt + 2, varFrameP(base, Int(codes[PC + 3])), has_firstvar)
        else
            ld.gstack[gt + 2] = consInt(reinterpret(Int64, codes[PC + 3]))
        end
        ld.gstack[gt + 3] = call1
        ld.gstack[gt + 4] = consPtr(gt, TAG_COMPOUND | STG_GLOBAL)
        ld.slots[t + 1] = consPtr(gt + 3, TAG_COMPOUND | STG_GLOBAL)
        return (true, 0)
    elseif op == A_IS
        val = argvArithStack(ld, 1)
        NFR = ld.queries[ld.query].next_environment
        r = argFrameP(NFR, 0)
        av = PL_new_term_refs(ld, 2)
        rc =
            av != 0 &&
            PL_put_term(ld, av + 0, r) &&
            PL_put_number(ld, av + 1, ld.arith_numbers[val]) &&
            PL_cons_functor_v(ld, t, _vm_functor(ld, :is, 2), av) &&
            PL_cons_functor_v(ld, t, call1, t)
        return (rc, 1)
    elseif op == A_FIRSTVAR_IS                          # call(A is B)
        val = argvArithStack(ld, 1)
        A = varFrameP(base, Int(codes[PC + 1]))
        ld.slots[A + 1] = word(0)                       # setVar(*A)
        av = PL_new_term_refs(ld, 2)
        rc =
            av != 0 &&
            PL_put_term(ld, av + 0, A) &&               # r = consTermRef(A)
            PL_put_number(ld, av + 1, ld.arith_numbers[val]) &&
            PL_cons_functor_v(ld, t, _vm_functor(ld, :is, 2), av) &&
            PL_cons_functor_v(ld, t, call1, t)
        return (rc, 1)
    elseif op == A_ADD_FC                               # call(A is B+Int)
        gt = allocGlobalCells!(ld, 2 + 1 + 2 + 1 + 2)
        A = varFrameP(base, Int(codes[PC + 1]))
        B = varFrameP(base, Int(codes[PC + 2]))
        add = reinterpret(Int64, codes[PC + 3])         # intptr_t add = (intptr_t)PC[3]
        ld.slots[A + 1] = word(0)                       # setVar(*A)
        ld.gstack[gt] = _vm_functor(ld, :(+), 2)
        unify_gl(ld, gt + 1, B, has_firstvar)
        ld.gstack[gt + 2] = consInt(add)
        ld.gstack[gt + 3] = _vm_functor(ld, :is, 2)
        unify_gl(ld, gt + 4, A, has_firstvar)
        ld.gstack[gt + 5] = consPtr(gt, TAG_COMPOUND | STG_GLOBAL)         # gt[5] = consCompound(&gt[0])
        ld.gstack[gt + 6] = call1
        ld.gstack[gt + 7] = consPtr(gt + 3, TAG_COMPOUND | STG_GLOBAL)     # gt[7] = consCompound(&gt[3])
        ld.slots[t + 1] = consPtr(gt + 6, TAG_COMPOUND | STG_GLOBAL)       # *valTermRef(t) = consCompound(&gt[6])
        return (true, 0)
    elseif op == I_CUT
        return (PL_put_atom(ld, t, mk_sym(T, Symbol("!"))), 0)     # ATOM_cut
    elseif op == I_ENTER
        return (PL_put_atom(ld, t, mk_sym(T, Symbol(":-"))), 0)    # ATOM_prove = `:-` (probe_wamgap4_goals.out)
    elseif op == I_EXIT
        return (PL_put_atom(ld, t, mk_sym(T, :exit)), 0)           # ATOM_exit
    end

    @assert false "put_vm_call: no goal for $(codeTable(op).name)"     # assert(0)
    return (PL_put_atom(ld, t, mk_sym(T, codeTable(op).name)), 0)      # PL_put_atom_chars(t, codeTable[op].name)
end

# The action of `callBreakHook` when the hook decides nothing (pl-wam.c `default_action:`).
function _break_default_action(ld::PL_local_data)::Int
    ld.exception_term != 0 && return BRK_ERROR          # if ( exception_term )
    ld.debugstatus_debugging && return BRK_TRACE        # if ( debugstatus.debugging )
    return BRK_CONTINUE
end

# PORT: pl-wam.c callBreakHook
# DIVERGES: `frame` and `bfr` are frame and choice-point INDICES (0 for none), `PC` the position of the opcode in the frame's
# clause `codes` (see `put_vm_call`); nothing moves, so `SAVE_PTRS`/`RESTORE_PTRS` have nothing to do. Returns `(action, pop)`, the
# `break_action` and upstream's `*pop`. `prolog:break_hook/7` is looked up each call (upstream caches it in
# `GD->procedures.prolog_break_hook7`); `getProcDefinition` is `proc.definition`. `pc_offset` is the length of the instruction (`stepPC(PC) - PC`, `1 + arguments`); the parent query's saved `PC` is its
# `registers_pc` (an immutable `Code`, replaced). The global-space check names its safe point `:callBreakHook`
# (docs/g1gc_safe_points.md). `PL_warning` is `PL_warningX`. Called by the `D_BREAK` arm of the run loop.
"""
    callBreakHook(ld, frame, bfr, PC, op) -> (action, pop)

Call `prolog:break_hook(+Clause, +PC, +Frame, +Choice, +Goal, +Debug, -Action)` for the break-point at `PC` of `frame`'s clause:
`BRK_CONTINUE`, `BRK_TRACE`, `BRK_DEBUG`, `BRK_CALL` (the hook returned `call(Goal)`, now the next frame's first argument) or
`BRK_ERROR`; and the arithmetic-stack entries to pop (pl-wam.c).
"""
function callBreakHook(
    ld::PL_local_data{T}, frame::Int, bfr::Int, PC::Int, op::code
)::Tuple{Int, Int} where {T}
    gd = _query_gd(ld)
    pop = 0                                             # *pop = 0
    if op == B_UNIFY_VAR || op == B_UNIFY_FIRSTVAR
        return (_break_default_action(ld), pop)         # goto default_action; D_BREAK sets slow_unify (SYNC 11.0.4: e256191cc)
    end
    proc = lookupProcedure(mk_sym(T, :break_hook), 7, lookupModule(gd, mk_sym(T, :prolog)))
    _impl_any_defined(getProcDefinition(gd, ld, proc)) ||
        return (_break_default_action(ld), pop)

    # strchr(VM_ARGTYPES(&codeTable[op]), CA1_FVAR)
    pc_offset = CA1_FVAR in codeTable(op).argtype ? 1 + codeTable(op).arguments : 0

    # make enough space to avoid GC/shift in the critical region
    ensureGlobalSpace(ld, 10, ALLOW_GC, :callBreakHook) || return (BRK_ERROR, pop)   # G1-GC safe point: callBreakHook

    wstate = saveWakeup(ld, false)
    if wstate !== nothing
        cid = PL_open_foreign_frame(ld)
        if cid != 0
            argv = PL_new_term_refs(ld, 7)

            clause = (ld.frames[frame].clause::ClauseRef{T}).clause::Clause{T}
            PL_put_frame(ld, argv + 2, frame)           # first, as it may move
            PL_put_clref(gd, ld, argv + 0, clause)
            PL_put_intptr(ld, argv + 1, PC - 1)         # PC - clause->codes
            PL_put_choice(ld, argv + 3, bfr)
            PL_put_bool(ld, argv + 5, ld.debugstatus_debugging)
            ok = false
            if op == B_UNIFY_EXIT &&
                put_call_goal(ld, argv + 4, gd.procedures_equals2) &&
                PL_cons_functor_v(ld, argv + 4, _vm_functor(ld, :call, 1), argv + 4)
                ok = true
            else
                ok, pop = put_vm_call(ld, argv + 4, frame, PC, op, pc_offset != 0)
            end
            if ok
                qid = PL_open_query(
                    gd, ld, MODULE_user(gd), PL_Q_NODEBUG | PL_Q_PASS_EXCEPTION, proc, argv
                )
                if qid != 0
                    pq = ld.queries[ld.queries[ld.query].parent]    # LD->query->parent
                    pq.registers_pc = Code{T}(       # LD->query->parent->registers.pc += pc_offset; see (*)
                        pq.registers_pc.codes,
                        pq.registers_pc.literals,
                        pq.registers_pc.pc + pc_offset
                    )
                    rc = PL_next_solution(gd, ld, qid) != 0
                    pq.registers_pc = Code{T}(
                        pq.registers_pc.codes,
                        pq.registers_pc.literals,
                        pq.registers_pc.pc - pc_offset
                    )
                    PL_cut_query(ld, qid)

                    if rc
                        action = -1
                        a_action = PL_get_atom(ld, argv + 6)
                        if a_action !== nothing
                            if sym_key(a_action) == sym_key(mk_sym(T, :continue))
                                action = BRK_CONTINUE
                            elseif sym_key(a_action) == sym_key(mk_sym(T, :trace))
                                action = BRK_TRACE
                            elseif sym_key(a_action) == sym_key(mk_sym(T, :debug))
                                action = BRK_DEBUG
                            end
                        elseif PL_is_functor(ld, argv + 6, mk_sym(T, :call), 1)
                            NFR = ld.queries[ld.query].next_environment
                            k, w, _ = _deref_loc(ld, -(argv + 6 + 1))       # p = valTermRef(argv+6); deRef(p)
                            @assert k == DU_WORD && _is_gcompound(w)        # hasFunctor(p[0], FUNCTOR_call1)
                            # p = argTermP(*p, 0); deRef(p); argFrame(NFR, 0) = *p
                            _slot_link_loc!(
                                ld, argFrameP(NFR, 0) + 1, _deref_loc(ld, valPtr(w) + 1)
                            )
                            PL_close_foreign_frame(ld, cid)
                            restoreWakeup(ld, wstate)
                            return (BRK_CALL, pop)
                        end

                        if action != -1
                            PL_close_foreign_frame(ld, cid)
                            restoreWakeup(ld, wstate)
                            return (action, pop)
                        end
                        PL_warningX(gd, ld, "prolog:break_hook/7: invalid action")  # invalid_action:
                    end
                end
            end

            PL_discard_foreign_frame(ld, cid)
        end
        restoreWakeup(ld, wstate)
    end

    return (_break_default_action(ld), pop)             # default_action:
end

# PORT: pl-wam.c grow_trail_ptr
# DIVERGES: the trail is a vector that grows on demand (`_trail_push!`), so no trail space is ever missing; this keeps upstream's
# order — make room (`ensureGlobalSpace`, which may collect and so move the cell, hence the position rides a temporary handle) —
# and trails the location `p`: a global cell, or (negative, S13LV2) a slot, which no collection moves. No caller: upstream's is
# `trail_ptr` (pl-wam.h:102), whose test `hasTrailSpace(1)` the vector's growth stands in for (`AttVar` cells, src/pl-attvar.jl); the
# limit of the trail is checked at the next call (`depart_or_retry_continue`, (2)).
"Trail the location `p` after the trail was found full: make room, then push its address (pl-wam.c)."
function grow_trail_ptr(ld::PL_local_data, p::Int)::Bool
    p > 0 && PushPtr!(ld, p)                            # PushPtr(p)
    rc = ensureGlobalSpace(ld, 0, ALLOW_GC)             # bool rc = ensureGlobalSpace(0, ALLOW_GC)
    p > 0 && (p = PopPtr!(ld))                          # PopPtr(p)
    rc || return false

    _trail_push!(ld, _trail_loc_addr(p))                # (tTop++)->address = p
    return true
end

# PORT: pl-wam.c uncachableException
# DIVERGES: on the WORDS (`_deref_loc`): the functor is looked up, not a generated constant (as `classify_exception_cells`); the word
# returned is the ball's compound word, 0 for none. The pin's `return *p`.
"The word of the ball `t` when it is `unwind(_)`, else 0 (pl-wam.c)."
function uncachableException(ld::PL_local_data{T}, t::term_t)::word where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))              # Word p = valTermRef(t); deRef(p)
    if k == DU_WORD && _is_gcompound(w) &&          # hasFunctor(*p, FUNCTOR_unwind1)
        ld.gstack[valPtr(w)] ==
        lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :unwind)), 1)
        return w                                    # return *p
    end

    return word(0)
end

# PORT: pl-wam.c resourceException
# DIVERGES: see `uncachableException`. The word returned is the resource's, whatever kind it is: an unbound variable reads as 0 (upstream's
# `*p` of a variable is 0, the same "none").
"The word of the resource `R` when the ball `t` is `error(resource_error(R), _)`, else 0 (pl-wam.c)."
function resourceException(ld::PL_local_data{T}, t::term_t)::word where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))              # Word p = valTermRef(t); deRef(p)
    if k == DU_WORD && _is_gcompound(w) &&          # hasFunctor(*p, FUNCTOR_error2)
        ld.gstack[valPtr(w)] ==
        lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :error)), 2)
        ka, wa, _ = _deref_loc(ld, valPtr(w) + 1)   # p = argTermP(*p, 0); deRef(p)
        if ka == DU_WORD && _is_gcompound(wa) &&    # hasFunctor(*p, FUNCTOR_resource_error1)
            ld.gstack[valPtr(wa)] ==
            lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :resource_error)), 1)
            kb, wb, _ = _deref_loc(ld, valPtr(wa) + 1)  # p = argTermP(*p, 0); deRef(p)
            return kb == DU_CELL ? word(0) : wb     # return *p
        end
    end

    return word(0)
end

# PORT: pl-wam.c handles_unwind
# DIVERGES: `qid` 0 stands for upstream's null handle (the running query: `LD->query->qid`); `HAS_LD` is always true here,
# and a database with no open query handles none (upstream reads `LD->query->qid` of a running query only).
"Whether the query `qid` (0: the running one) or one of its parents was opened with a flag in `flags`, e.g. `PL_Q_EXCEPT_HALT` (pl-wam.c)."
function handles_unwind(ld::PL_local_data{T}, qid::Int, flags::UInt32)::Bool where {T}
    qf = qid == 0 ? ld.query : QueryFromQid(ld, qid)    # if ( !qid ) qid = LD->query->qid
    while qf != 0                                       # for(qf = QueryFromQid(qid); qf; qf = qf->parent)
        q = ld.queries[qf]
        (q.flags & flags) != 0 && return true           # ison(qf, flags)
        qf = q.parent
    end
    return false
end

# PORT: pl-wam.c print_unhandled_exception
# DIVERGES: `ex` is a term reference (as upstream's); `GD->halt.cleaning` is the database's `halt_cleaning`; `printMessage` takes
# the message term (`unhandled_exception(Ex)`, built by `_message_term` for upstream's `PL_FUNCTOR_CHARS ... PL_TERM`). Its caller is
# `b_throw_debug` in the run loop, for an exception that no query catches or passes.
"Print `unhandled_exception(Ex)` as an error unless `Ex` is the `unwind(abort)` ball, or a thread exit or halt the query handles (pl-wam.c)."
function print_unhandled_exception(
    ld::PL_local_data{T}, qid::Int, ex::term_t
)::Bool where {T}
    exclass = classify_exception(ld, ex)
    exclass == EXCEPT_ABORT && return false
    if exclass == EXCEPT_THREAD_EXIT && handles_unwind(ld, qid, PL_Q_EXCEPT_THREAD_EXIT)
        return false
    end
    if exclass == EXCEPT_HALT &&
        (
        handles_unwind(ld, qid, PL_Q_EXCEPT_HALT) ||
        _query_gd(ld).halt_cleaning != CLN_NORMAL
    )
        return false
    end

    return printMessage(ld, :error, _message_term(ld, :unhandled_exception, ex))
end

# PORT: pl-wam.c isCaughtInOuterQuery
# DIVERGES: frames are INDICES, so the result is the catching frame's index (upstream's `consTermRef(fr)`), `-1` for "caught in
# C" (upstream's `(term_t)-1`) and 0 for none; a frame arrives by index, never re-read through `valTermRef` (the frames do
# not move). The catcher and the ball are compared by location (`can_unify_cells`, as `findCatcher`'s unification); `qid` is
# the query that threw. Its callers are `exception_hook` (below) and `b_throw_debug` in the run loop.
"The frame running catch/3 in an outer query whose catcher unifies with `ball`, `-1` when the exception is caught by C code, else 0 (pl-wam.c)."
function isCaughtInOuterQuery(ld::PL_local_data{T}, qid::Int, ball::term_t)::Int where {T}
    catch3 = _query_gd(ld).procedures_catch3.definition
    qf = QueryFromQid(ld, qid)

    while qf != 0 && (ld.queries[qf].flags & PL_Q_PASS_EXCEPTION) != 0
        fr = ld.queries[qf].saved_environment
        fr == 0 && break                                # if ( !fr ) break;

        while fr != 0
            f = ld.frames[fr]
            if f.predicate === catch3
                catcher = argFrameP(f.base, 1)          # Word catcher = argFrameP(fr, 1); deRef(catcher)
                k, w, _ = _deref_loc(ld, -(catcher + 1))
                if !(k == DU_WORD && w == ATOM_garbage_collected) &&
                    can_unify_cells(ld, -(catcher + 1), -(ball + 1), 0)     # may shift
                    return fr
                end
            end

            if f.parent != 0                            # if ( fr->parent ) fr = fr->parent;
                fr = f.parent
            else
                qf = queryOfFrame(ld, fr)               # else qf = queryOfFrame(fr); break;
                break
            end
        end
    end

    if qf != 0 && (ld.queries[qf].flags & (PL_Q_CATCH_EXCEPTION | PL_Q_PASS_EXCEPTION)) != 0
        return -1
    end
    return 0
end

# PORT: pl-wam.c FUNCTOR_error2
# (the handle itself is generated into pl-funct.ih from src/ATOMS; resourceException reads it)
"The functor word of `error/2` (pl-funct.ih `FUNCTOR_error2`): the same in every database."
const FUNCTOR_error2 = builtin_functor("error", 2)
# PORT: pl-wam.c FUNCTOR_resource_error1
# (the handle itself is generated into pl-funct.ih from src/ATOMS; resourceException reads it)
"The functor word of `resource_error/1` (pl-funct.ih `FUNCTOR_resource_error1`): the same in every database."
const FUNCTOR_resource_error1 = builtin_functor("resource_error", 1)

# PORT: pl-wam.c exception_hook
# DIVERGES: `fr` and `catchfr_ref` are frame INDICES (0 for none, -1 for "caught in C"); `PROCEDURE_exception_hook5` is
# `gd.procedures_exception_hook5`; `LD->exception.in_hook` and `fr_rewritten` are
# `ld.exception_in_hook` and `ld.exception_fr_rewritten`; `wstate.flags |= ...` makes a new immutable `wakeup_state`; `debugstatus`
# is the `debugstatus_*` fields. `PL_warning` is `PL_warningX`. Called from b_throw's rewrite loop (pl-vmi.c:4996-5043, `@label b_throw`; wired by the WAM2D piece).
"Run `prolog:prolog_exception_hook/5` for the exception pending; true when it raised a (rewritten) exception to use instead (pl-wam.c)."
function exception_hook(
    ld::PL_local_data{T}, pqid::Int, fr::Int, catchfr_ref::Int
)::Bool where {T}
    gd = _query_gd(ld)
    proc = gd.procedures_exception_hook5                # PROCEDURE_exception_hook5, made by initBuildIns! (pl-ext.c:383-384)

    if proc.definition.impl_clauses.first_clause !== nothing
        if !ld.exception_in_hook
            ld.exception_in_hook = true
            wstate = saveWakeup(ld, true)
            wstate === nothing && return false          # if ( !saveWakeup(&wstate, true) ) return false;

            av = PL_new_term_refs(ld, 5)
            PL_put_term(ld, av + 0, ld.exception_bin)
            PL_put_frame(ld, av + 2, fr)

            rc = false
            if catchfr_ref == 0
                catchfr_ref = isCaughtInOuterQuery(ld, pqid, ld.exception_bin)
            end
            skip = false
            if catchfr_ref == -1
                PL_put_atom(ld, av + 3, mk_sym(T, :C))  # PL_put_atom_chars(av+3, "C")
            elseif catchfr_ref != 0 && catchfr_ref == ld.exception_fr_rewritten
                skip = true                             # Already rewritting exception for frame (rc = false; goto done)
            elseif catchfr_ref != 0
                PL_put_frame(ld, av + 3, parentFrame(ld, catchfr_ref))
                ld.exception_fr_rewritten = catchfr_ref
            else
                PL_put_frame(ld, av + 3, 0)             # puts 'none'
            end

            if !skip
                PL_put_bool(ld, av + 4, ld.debugstatus_debugging)

                startCritical(ld)
                qid = PL_open_query(
                    gd, ld, MODULE_user(gd), PL_Q_NODEBUG | PL_Q_CATCH_EXCEPTION, proc, av
                )
                rc = PL_next_solution(gd, ld, qid) != 0
                rc = endCritical(ld) && rc
                debug = ld.debugstatus_debugging
                trace = ld.debugstatus_tracing
                ex = 0
                if rc                                   # pass user setting trace/debug
                    PL_cut_query(ld, qid)
                    debug && (ld.debugstatus_debugging = debug)
                    trace && (ld.debugstatus_tracing = true)
                    PL_is_variable(ld, av + 1) || (ex = av + 1)
                else
                    ex = PL_exception(ld, qid)
                    if ex != 0
                        PL_put_term(ld, av + 1, ex)
                        ex = av + 1
                    end
                    PL_cut_query(ld, qid)
                end

                if ex != 0 &&
                    (ld.exception_term == 0 || !PL_same_term(ld, ex, ld.exception_term))
                    PL_raise_exception(ld, ex)          # copy term again
                    wstate = wakeup_state(
                        wstate.fid, wstate.outofstack,
                        wstate.flags | WAKEUP_STATE_SKIP_EXCEPTION
                    )
                    rc = true                           # handled
                else
                    rc = false
                end
            end

            restoreWakeup(ld, wstate)                   # done:
            ld.exception_in_hook = false

            return rc
        else
            PL_warningX(gd, ld, "Recursive exception in prolog:prolog_exception_hook/5")
        end
    end

    return false
end

# PORT: pl-wam.c PL_query_arguments
# (pl-wam.c:3268-3277 at the pin 18168e629eab)
# DIVERGES: `WITH_LD(qid->engine)` is the `ld` argument (the qid is a position in that engine's local stack); `&qf->frame` is
# the record `q.frame` and the returned reference is its first argument's position. A handle that names no open query
# (`QueryFromQid` gives 0, where upstream reads a closed or reused record and tests its magic) is refused as a record without
# `QID_MAGIC`; where the process end returns the answer is 0, no reference.
"The term references of the arguments of query `qid`'s goal: the position of the first (pl-wam.c)."
function PL_query_arguments(ld::PL_local_data{T}, qid::Int)::Int where {T}
    qf = QueryFromQid(ld, qid)                      # QueryFrame qf = QueryFromQid(qid);
    if qf != 0 && ld.queries[qf].magic == QID_MAGIC
        return argFrameP(ld.frames[ld.queries[qf].frame].base, 0)  # consTermRef(argFrameP(&qf->frame, 0))
    end
    PL_api_error(ld, "PL_query_arguments(): invalid qid")
    return 0
end

# PORT: pl-wam.c PL_next_solution
# DIVERGES: Julia's `try`/`catch` stands for upstream's `setjmp` (decision 1). `@goto` cannot cross a
# `try`, so the whole run loop is `PL_next_solution_guarded`, inside one `try`; the handler is
# outside, and re-enters the loop at its single entry with `except` set — upstream's re-entry after
# `PL_throw`'s `longjmp` (`jc == 1`). The kernel's `PL_throw` is a `PrologThrow` (raised by nothing
# yet). Any other Julia exception — a bug, an interrupt, a stack-limit overflow — ends the query
# (closed, as `PL_close_query` would) and is rethrown, never swallowed (decision 1).
# DIVERGES: the run loop is called through `Base.invokelatest` (`_next_solution_barrier`), an inference barrier. Every call-back into the engine (a signal,
# a hook, `callProlog`) comes through this function, so without the barrier every function that can reach one is one inference
# cycle with the run loop, and Julia compares the edges of all its members pairwise: the package's load took 2,162 s on CI
# where 134 s was usual. The arguments and the answer are those of a direct call; the barrier costs one dynamic call per answer.
# Upstream's `API_STUB` wrapper (pl-wam.c:3726) of the same name is the C API's no-LD entry, not a separate function here.
"""
    PL_next_solution(gd, ld, qid) -> Int

The next answer of query `qid` (pl-wam.c): `PL_S_TRUE` (1), `PL_S_LAST` (2, a deterministic last
answer under `PL_Q_EXT_STATUS`), `PL_S_FALSE` (0), `PL_S_EXCEPTION` (-1, under `PL_Q_EXT_STATUS`; 0
otherwise, with `PL_exception(qid)` set), or `PL_S_NOT_INNER` (-2). While an answer is current its
bindings are in `ld`.
"""
function PL_next_solution(
    gd::PL_global_data{T}, ld::PL_local_data{T}, qid::Int
)::Int where {T}
    except = false
    while true
        try
            return _next_solution_barrier(gd, ld, qid, except)
        catch e
            if e isa PrologThrow
                except = true
            else
                # the process has ended: upstream unwinds nothing, and a step cut in a collection has no frames to close
                e isa ProcessEnded || _abandon_query(ld, qid)
                rethrow()
            end
        end
    end
end

# The inference barrier of `PL_next_solution` (its DIVERGES above), in a function of its own that takes the flag: written inside the
# `try`, the flag's box is a select on the `try`'s own test, a form AllocCheck 0.2.8 refuses to read (it asserts a branch there).
@noinline function _next_solution_barrier(
    gd::PL_global_data{T}, ld::PL_local_data{T}, qid::Int, except::Bool
)::Int where {T}
    return Base.invokelatest(PL_next_solution_guarded, gd, ld, qid, except)::Int
end

# A Julia exception left query `qid` mid-step: close it as `PL_close_query` would (`_close_abandoned!`). An exception that cut a
# step in the middle can leave stacks this cannot walk (a collection has the trail in its own form): what closing the query raises then says
# nothing about the cause and must not take its place, so the first exception is the one that comes out (S13FIXD3B: a `BoundsError` of
# `_untrail!` hid the collector's report). The query stays open, and the handlers of the queries around it see that and leave it alone.
function _abandon_query(ld::PL_local_data{T}, qid::Int)::Nothing where {T}
    try
        _close_abandoned!(ld, qid)
    catch
    end
    return nothing
end

# ORIGINAL: the work of `_abandon_query`: the foreign frames the step left open above the query are dropped first (decision 1).
function _close_abandoned!(ld::PL_local_data{T}, qid::Int)::Nothing where {T}
    qf = QueryFromQid(ld, qid)
    (qf == 0 || ld.query != qf) && return nothing
    q = ld.queries[qf]
    while ld.fli_context != 0 && ld.fliframes[ld.fli_context].base >= q.base
        ld.fli_context = ld.fliframes[ld.fli_context].parent
    end
    q.foreign_frame = 0
    q.flags &= ~PL_Q_DETERMINISTIC
    PL_clear_exception(ld)                          # (f3b-1) with its `setVar`: the ball is cells now
    ld.environment_frame = q.frame                  # as after an answer: the step's own frames are discarded below, a cleanup handler's
    _end_query(ld, qid, true)                       #   foreign frame opens under them
    return nothing
end

# PORT: pl-vmi.c FUNCTOR_drecover_and_rethrow2
# (the handle itself is generated into pl-funct.ih from src/ATOMS; b_throw_resume wraps an unwind(_) ball with it)
"The functor word of `'\$recover_and_rethrow'/2` (pl-funct.ih `FUNCTOR_drecover_and_rethrow2`): the same in every database."
const FUNCTOR_drecover_and_rethrow2 = builtin_functor("drecover_and_rethrow", 2)

# PORT: pl-wam.c FOREACH_VMH
# DIVERGES: the C macro (pl-vmi.h:102, pl-wam.c:3500-3530) walks the VMH list that mkvmi generates from pl-vmi.c and, by
# `VMH_ARGSTRUCT`/`VMH_ARGS`, declares one `struct helper_args_<Name>` per helper for `VMH_GOTO` to fill. Here the macro is
# expanded by design, not iterated: each ported helper is a `@label` of the run loop (`PL_next_solution_guarded`) under its own
# `# PORT: pl-vmi.c <name>` marker, and its arguments are locals named for the helper (no struct, no `VMH_GOTO` macro: each site
# assigns the locals and takes an `@goto`). This constant is the list the macro iterates, as pl-vmi.c's `VMH(` definitions give
# it (57 names, file order); it is documentation of the coverage, no code reads it. A helper's `@label` can carry another Julia
# name (`a_cmp_out` is `a_cmp`); which of the 57 have no label yet is read from the `# PORT: pl-vmi.c` markers, not from here.
"The names of the VM helpers (`VMH`) of pl-vmi.c, in file order: the list upstream's `FOREACH_VMH` iterates (pl-vmi.h)."
const FOREACH_VMH = Tuple(
    Symbol.(
        split(
            """
wakeup retry h_const bvar_globalise unify_var_cont debug_equals2 debug_eq_vv debug_neq_vv arg3_fast
arg3_slow i_enter_alerted normal_call normal_call_grow depart_or_retry_continue depart_alerted i_exit_alerted
exit_continue exit_det_error exit_watched exit_profile exit_checking_wakeup tcall_watched c_lcut_cont c_cut
debug_pred1 a_var_n common_an a_cmp_out a_cmp_slow I_FEXITDET foreign_redo foreign_resume I_FEXITNDET b_throw
b_throw_debug b_throw_unwind_debug b_throw_unwind b_throw_resume i_metacall_common call_type_error
max_arity_overflow mcall_cont shift_common trie_gen_single t_attvarz t_const unify_backtrack
shallow_backtrack deep_backtrack debug_call_continue debug_exit_continue debug_unify_continue
debug_redo_continue debug_cut_call_continue debug_cut_exit_continue debug_resume
"""
        )
    )
)

# PORT: pl-wam.c PL_next_solution_guarded
# DIVERGES: upstream's `switch` build (`!VMCODE_IS_ADDRESS`; user, 2026-10-05), as ONE function: every
# instruction and helper of pl-vmi.c is a `@label` here, with its `# PORT: pl-vmi.c` marker, in
# pl-vmi.c's order, and the dispatch is an `if`/`elseif` chain over the dense opcodes. The registers
# are typed locals (wam:3500-3542): `PC` is three (`PCc`, the code; `PCl`, its literal table; `PC`, the
# index of the next word); `CL` is `FR`'s `clause`; `BFR`, `environment_frame`, `lTop` and
# `fli_context` live in `ld`, as upstream's in `LD`. A helper's arguments (`helper_args`) are locals
# named for the helper (`FOREACH_VMH`, pl-wam.c:3500, generates `struct helper_args_<Name>`: no struct here;
# a helper still receives its arguments, row b08 of test/core_lang/test_colon_body_swipl.jl: `I_CALLM`'s `mc_mi` reaches
# `mcall_cont` and the context of `qm:utp(R)` is `qm`, swipl 10.1.19's answer).
# A declared instruction with no label would raise `NotPortedError` (none is left). The blocks of `LD->alerted` (signals,
# debugger, profiler, depth and inference limits), of `FR_WATCHED` and of a foreign yield (`foreign_resume`) stand where upstream's do; its `DEBUG` output is left out.
"""
    PL_next_solution_guarded(gd, ld, qid, except) -> Int

The run loop of `PL_next_solution` (pl-wam.c): enter query `qid` — at its first call, a retry, or
(`except`) after a `PrologThrow` — and run instructions until an answer, a failure or an uncaught
exception returns.
"""
function PL_next_solution_guarded(
    gd::PL_global_data{T}, ld::PL_local_data{T}, qid::Int, except::Bool
)::Int where {T}
    ph = ld.placeholder
    # register_file REGISTERS, zeroed (wam:3745)
    UMODE::unify_mode = uread
    QID::Int = qid
    QF::Int = 0
    FR::Int = 0
    NFR::Int = 0                                    # the frame a call builds (wam:3513)
    ARGP::argp_t{T} = argp_t{T}(ARGP_SLOT, 0, ph)
    DEF::Definition{T} = gd.procedures_dc_call_prolog0.definition
    PCc::Vector{code} = gd.code_data.exit           # Code PC = NULL
    PCl::Vector{T} = gd.no_literals
    PC::Int = 0
    thiscode::code = code(0)
    # the helpers' arguments (upstream's `helper_args`)
    hc_c::T = ph                                    # h_const's constant
    hc_w::word = word(0)                            # … as an atom word (0: none; L1b C6b)
    nil_w::word = ld.atom_nil_w                     # ATOM_nil, the word of `[]` (L1b C6b; a field since L1c-6)
    tc_cref::ClauseRef{T} = gd.clauses_top_cref     # TRUST_CLAUSE's clause
    bv_voffset::Int = 0                             # bvar_globalise's voffset
    fexitdet_rc::foreign_t = FTRUE                  # I_FEXITDET's rc
    fexitndet_rc::foreign_t = FTRUE                 # I_FEXITNDET's rc (NF1)
    FFR::Int = 0                                    # FFR_ID: foreign_redo's foreign frame (an index)
    SLOW_UNIFY::Bool = false                        # unify_var_cont's copy of LD->slow_unify
    dot_f::word = gd.functor_dot2                   # FUNCTOR_dot2 (L1c)
    bt_outofstack::Union{Nothing, Symbol} = nothing # b_throw's outofstack
    bt_start_tracer::Bool = false                   # b_throw_debug's start_tracer
    bt_resume::Int = PL_TRACE_ACTION_NONE           # b_throw_unwind_debug's action (a resumed yield's, else none)
    rp_is_jump::Bool = false                        # LD->trace.yield.redo.is_jump
    rp_cref::Union{Nothing, ClauseRef{T}} = nothing # LD->trace.yield.redo.chp.cref
    rp_key::word = word(0)                          # LD->trace.yield.redo.chp.key
    wk_h::Int = 0                                   # wakeup's head cell (AV3)
    tg_base::Int = 0                                # t_trie_gen's frame position (TR4)
    tg_ar::Int = 0                                  # t_trie_gen's arity of `+/n` (TR4)
    tz_table::Bool = false                          # t_attvarz's istable (TR4)
    tk_c::word = word(0)                            # t_const's constant word (TR4)
    ts_st::Int = _TS_NEXT                           # the status an outlined T_* body returned (T27)
    ar_base::Int = 0                                # A_ENTER's top of the arithmetic stack (AR_THROW_EXCEPTION's base)
    ar_femode::Int = FE_TONEAREST                   # A_ENTER's rounding mode (AR_END, AR_THROW_EXCEPTION put it back)
    av_off::Int = 0                                 # a_var_n's offset
    afn_fn::Int = 0                                 # common_an's function index
    afn_an::Int = 0                                 # common_an's argument count
    ac_what::Int = 0                                # a_cmp's comparison (LT .. EQ)
    arv_slot::Int = 0                               # A_ROUNDTOWARDS_V's operand (the variable's slot)
    ais_pos::Int = 0                                # A_IS's argFrameP(lTop, 0)
    afv_slot::Int = 0                               # A_FIRSTVAR_IS's operand (the variable's slot)

    if qid == 0                                    # PL_open_query() failed
        return 0
    end

    QF = QueryFromQid(ld, qid)
    if QF == 0                                      # DIVERGES: a closed handle is on no chain
        return 0
    end
    q = ld.queries[QF]
    if q.magic == QID_CMAGIC
        return 0
    end
    if ld.query != QF
        return PL_S_NOT_INNER
    end
    if (q.flags & PL_Q_DETERMINISTIC) != 0          # last one succeeded
        fid = q.foreign_frame
        q.foreign_frame = 0
        PL_close_foreign_frame(ld, fid)
        Undo!(ld, ld.choices[q.choice].mark)
        return 0                                    # fail
    end
    FR = q.frame
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.frames[FR].base, 0), ph)

    if except
        ffr = ld.fli_context

        FR = ld.environment_frame
        DEF = ld.frames[FR].predicate::Definition{T}
        while ffr != 0 && ld.fliframes[ffr].base > ld.frames[FR].base   # discard foreign contexts
            ffr = ld.fliframes[ffr].parent
        end
        ld.fli_context = ffr
        # AR_CLEANUP() has nothing to do here: no memory to free, and `evalExpression_cells` puts the rounding mode back (src/pl-arith.jl)
        if ld.signal_current != 0                   # if ( LD->signal.current ) (pl-wam.c:3864-3867)
            unblockSignal(ld.signal_current)
            ld.signal_current = 0                   # TBD: saved?
        end
        @goto b_throw                               # THROW_EXCEPTION
    end

    DEF = ld.frames[FR].predicate::Definition{T}
    if q.yield_term != 0                            # resume after yield (pl-wam.c:3874-3904 at the pin; S13YLD)
        if q.yield_term == YIELD_TERM_FOREIGN       # PL_yield_address()
            # DIVERGES: DEF is the predicate of the frame that yielded, set again after LOAD_REGISTERS as in the two other arms.
            q.yield_term = 0
            fid = q.foreign_frame
            q.foreign_frame = 0
            PL_close_foreign_frame(ld, fid)
            @LOAD_REGISTERS(qid)
            DEF = ld.frames[FR].predicate::Definition{T}
            @goto foreign_resume                    # VMH_GOTO(foreign_resume)
        elseif q.yield_term == YIELD_TERM_DEBUG     # Debugger
            # DIVERGES: `is_yieled_exception` is asked of the saved ball before `restoreWakeup`, which makes that ball the pending
            # exception and ends the frame `wakeup_state_exception` finds by its handle.
            q.yield_term = 0
            dr_yieled = is_yieled_exception(ld, wakeup_state_exception(ld, q.yield_wstate))
            restoreWakeup(ld, q.yield_wstate)
            @LOAD_REGISTERS(qid)
            DEF = ld.frames[FR].predicate::Definition{T}
            if ld.exception_term != 0 && !dr_yieled # if ( exception_term && !is_yieled_exception(exception_term) )
                ld.trace_yield_port = NO_PORT
                ld.trace_yield_resume_action = PL_TRACE_ACTION_NONE
                @goto b_throw                       # THROW_EXCEPTION
            end
            @goto debug_resume                      # VMH_GOTO(debug_resume)
        end
        # Engine yield using I_YIELD
        q.yield_term = 0
        fid = q.foreign_frame
        q.foreign_frame = 0
        PL_close_foreign_frame(ld, fid)
        @LOAD_REGISTERS(qid)
        DEF = ld.frames[FR].predicate::Definition{T}
        @goto next_instruction                      # NEXT_INSTRUCTION
    elseif q.solutions != 0                         # retry
        fid = q.foreign_frame
        q.foreign_frame = 0
        PL_close_foreign_frame(ld, fid)
        ld.environment_frame = FR                   # shallow backtracking keeps it (SYNC: 10.1.21 e285ef049)
        @goto shallow_backtrack                     # BODY_FAILED
    else                                            # first call
        @goto depart_or_retry_continue
    end

    @label next_instruction
    thiscode = PCc[PC]
    PC += 1
    @label resumebreak                              # VMI_GOTO_CODE(c): D_BREAK runs the instruction it replaced
    @vmi_dispatch(thiscode, VMI_RUN)
    # no declared instruction reaches this (`VMI_RUN` holds them all); a word that is no opcode: `codeTable`'s own error
    @assert false "PL_next_solution: the VM instruction $(codeTable(thiscode).name) has no label"

    # ── debugging (pl-vmi.c) ──────────────────────────────────────────────────────────────────────
    # PORT: pl-vmi.c D_BREAK
    # (pl-vmi.c:280-371 at the pin 18168e629eab; S13BRK7)
    # DIVERGES: `PC` is an index, already past the opcode, so the break-point is at `PC - 1`; `LD->fast_condition` is an index (see
    # `FASTCOND_FAILED`); `callBreakHook` returns the action and the arithmetic-stack entries to pop; `VMI_GOTO_CODE(c)` is the
    # dispatch of `c` with `PC` left where it is (`resumebreak`). No `DEBUG(CHK_SECURE, ..)` and no `memset` of the free stack.
    @label D_BREAK
    dbk_c = replacedBreak(gd, PCc, PC - 1)          # code c = replacedBreak(PC-1)
    ts_st = _vmi_d_break!(gd, ld, QID, FR, ARGP, PCc, PCl, PC, dbk_c, ar_femode)   # the body (S13LOOP: outlined)
    ts_st != _CS_DONE && @goto c_status             # I_CALL1, or THROW_EXCEPTION
    @LOAD_REGISTERS(QID)
    thiscode = dbk_c
    @goto resumebreak                               # VMI_GOTO_CODE(c)

    # I_NOP (pl-vmi.c:443-446 at the pin 18168e629eab): `NEXT_INSTRUCTION`. Only `'$vm_assert'/3` puts one in a clause.
    @label I_NOP
    @goto next_instruction

    # PORT: pl-vmi.c H_SMALLINTW
    # (pl-vmi.c:487, 962, 2537, 3818 at the pin 18168e629eab; S13DIVWAM) Each is `assert(0)` where `CODES_PER_WORD` is 1.
    # DIVERGES: one label body for the four.
    @label H_SMALLINTW
    # PORT: pl-vmi.c B_SMALLINTW
    @label B_SMALLINTW
    # PORT: pl-vmi.c L_SMALLINTW
    @label L_SMALLINTW
    # PORT: pl-vmi.c A_INTEGERW
    @label A_INTEGERW
    @assert false "an integer in its own words: CODES_PER_WORD is 1"
    @goto next_instruction

    # ── head instructions (pl-vmi.c) ──────────────────────────────────────────────────────────────
    # PORT: pl-vmi.c H_ATOM
    # DIVERGES: the operand is packed (`atom_operand`, L1b C6b): the literal, and its atom word —
    # upstream's whole operand (`code2atom(*PC++)`); 0 for an opaque literal, which is no atom.
    @label H_ATOM
    if UMODE == uwrite
        @goto B_ATOM
    end
    hc_c = PCl[atom_literal(PCc[PC])]
    hc_w = atom_operand_word(PCc[PC])
    PC += 1
    pushVolatileAtom(ld, hc_w)                      # pushVolatileAtom(word2atom(c))
    @goto h_const

    # PORT: pl-vmi.c H_SMALLINT
    # (L1d step 4) the operand IS the tagged word (`consInt`), as upstream's: h_const on the words.
    @label H_SMALLINT
    if UMODE == uwrite
        @goto B_SMALLINT
    end
    hc_w = PCc[PC]                                  # c = (word)*PC++
    PC += 1
    @goto h_const

    # PORT: pl-vmi.c H_PTRINT
    # the operand is the tagged word `consPtrInt(i)`, as H_SMALLINT's.
    @label H_PTRINT
    if UMODE == uwrite
        @goto B_PTRINT
    end
    hc_w = PCc[PC]
    PC += 1
    @goto h_const

    # PORT: pl-vmi.c h_const
    # DIVERGES: an atom constant against an argument slot is decided on the words when they can
    # decide it (`_h_const_word!`, L1b C6b); otherwise `_argp_unify_const` decides — on the words
    # (f3b-5b) — with h_const's three outcomes for a constant: the same constant
    # (SWI's identity: `sym_key`, `gnd_equal`), an unbound variable (bound, trailed), anything else;
    # there is no global stack to grow.
    @label h_const
    if hc_w != 0
        hc_r = if ARGP.form == ARGP_SLOT
            _h_const_word!(ld, ARGP.pos + 1, hc_w)
        else                                        # a cell of a compound on the stack (L1d step 4)
            _h_const_cell!(ld, ARGP.pos, hc_w)
        end
        if hc_r == H_CONST_MATCH
            ARGP = _argp_add(ARGP, 1)
            @goto next_instruction
        elseif hc_r == H_CONST_FAIL
            @goto unify_backtrack                   # CLAUSE_FAILED
        end
    end
    isTaggedIntW(hc_w) && (hc_c = _value_term(ld, hc_w))        # H_SMALLINT's term, made only here (L1d step 4)
    if _argp_unify_const(ld, ARGP, hc_c)            # on the words (f3b-5b)
        ARGP = _argp_add(ARGP, 1)
        @goto next_instruction
    end
    @goto unify_backtrack                           # CLAUSE_FAILED

    # PORT: pl-vmi.c H_NIL
    # DIVERGES: `h_const` with the database's `[]` and its word (upstream repeats h_const's body).
    @label H_NIL
    if UMODE == uwrite
        @goto B_NIL
    end
    hc_c = gd.atom_nil
    hc_w = nil_w                                    # c = ATOM_nil
    @goto h_const

    # PORT: pl-vmi.c H_FLOAT
    # DIVERGES: the operand is one word, the literal's index (since V1 L2); identity and binding as `h_const`
    # (`gnd_equal` is the bitwise comparison upstream makes).
    @label H_FLOAT
    if UMODE == uwrite
        @goto B_FLOAT
    end
    if _argp_unify_const(ld, ARGP, PCl[PCc[PC]])    # on the words (f3b-5b)
        PC += 1
        ARGP = _argp_add(ARGP, 1)
        @goto next_instruction
    end
    @goto unify_backtrack

    # PORT: pl-vmi.c H_MPZ
    @label H_MPZ
    @goto H_STRING                                  # SEPARATE_VMI1; VMI_GOTO(H_STRING)

    # PORT: pl-vmi.c H_MPQ
    @label H_MPQ
    @goto H_STRING                                  # SEPARATE_VMI2; VMI_GOTO(H_STRING)

    # PORT: pl-vmi.c H_STRING
    # DIVERGES: as `H_FLOAT`: one operand word, the literal; `gnd_equal` compares kind and bits, as
    # `VM_equalIndirectFromCode` compares the header and the data.
    @label H_STRING
    if UMODE == uwrite
        @goto B_STRING
    end
    if _argp_unify_const(ld, ARGP, PCl[PCc[PC]])    # on the words (f3b-5b)
        PC += 1
        ARGP = _argp_add(ARGP, 1)
        @goto next_instruction
    end
    @goto unify_backtrack

    # PORT: pl-vmi.c H_VOID
    @label H_VOID
    ARGP = _argp_add(ARGP, 1)
    @goto next_instruction

    # PORT: pl-vmi.c H_VOID_N
    @label H_VOID_N
    ARGP = _argp_add(ARGP, Int(PCc[PC]))
    PC += 1
    @goto next_instruction

    # PORT: pl-vmi.c H_VAR
    # DIVERGES: in write mode under `occurs_check=false` the variable's value goes into the argument
    # cell on the WORDS (`_cell_link_lower!`: the test `k > ARGP` binds a higher unbound cell to a
    # reference to ARGP's, else `makeRefG(k)` / `*k` as `_cell_link!`; into a slot `_slot_link!`,
    # f3b-5b) — the trail space disappears (the trail grows on demand). Under `true`/`error`: `setVar(*ARGP)` and
    # unification decides, as upstream (L1c; the
    # "never write under those flags" of decision 3 is retired with the builder).
    @label H_VAR
    hv_k = varFrameP(ld.frames[FR].base, Int(PCc[PC]))
    PC += 1
    if UMODE == uwrite
        if ld.prolog_flag_occurs_check == OCCURS_CHECK_FALSE
            if ARGP.form == ARGP_GLOBAL
                _cell_link_lower!(ld, ARGP.pos, hv_k + 1)
            elseif ARGP.form == ARGP_SLOT               # (f3b-5b) on the words, as into a cell
                _slot_link!(ld, ARGP.pos + 1, hv_k + 1)     # *ARGP = (deRef(k), linkValI)
            else
                error("H_VAR: read mode never writes into the caller's term")
            end
            ARGP = _argp_add(ARGP, 1)
            @goto next_instruction
        end
        _argp_void!(ld, ARGP)                       # setVar(*ARGP)
    end
    # First try the simple case — on the CELLS (L1c sub-commit 4): the variable's slot against
    # ARGP's location.
    if ld.prolog_flag_occurs_check == OCCURS_CHECK_FALSE
        hv_rc = do_unify_cells(ld, -(hv_k + 1), _argp_loc(ARGP))
        if hv_rc == BOOLEX_TRUE
            ARGP = _argp_add(ARGP, 1)
            @goto next_instruction
        end
        if hv_rc == BOOLEX_FALSE
            @goto unify_backtrack
        end
    end

    @SAVE_REGISTERS(QID)
    hv_ok = unify_ptrs_cells(ld, -(hv_k + 1), _argp_loc(ARGP))   # on the cells (L1d step 2)
    @LOAD_REGISTERS(QID)
    if hv_ok
        ARGP = _argp_add(ARGP, 1)
        @goto next_instruction
    end
    if ld.exception_term != 0
        @goto b_throw                               # THROW_EXCEPTION
    end
    @goto unify_backtrack

    # PORT: pl-vmi.c H_FIRSTVAR
    # DIVERGES: in read mode an argument slot is linked (`_slot_link!`: an unbound one globalised, S13LV2), a global cell's
    # word or a reference to it taken (`needsRef(*ARGP) ? makeRefG(ARGP) : *ARGP`, L1c).
    @label H_FIRSTVAR
    hfv_k = varFrameP(ld.frames[FR].base, Int(PCc[PC]))
    PC += 1
    if UMODE == uwrite
        _argp_fresh_var!(ld, ARGP, hfv_k + 1)       # setVar(*ARGP); varFrame = makeRefG(ARGP)
    elseif ARGP.form == ARGP_SLOT
        _slot_link!(ld, hfv_k + 1, ARGP.pos + 1)            # varFrame(FR, *PC++) = (needsRef(*ARGP) ? makeRefG(ARGP) : *ARGP)
    else
        _slot_from_cell!(ld, hfv_k + 1, ARGP.pos)
    end
    ARGP = _argp_add(ARGP, 1)
    @goto next_instruction

    # PORT: pl-vmi.c H_FUNCTOR
    @label H_FUNCTOR
    pushArgumentStack(ld, argstack_entry{T}(_argp_add(ARGP, 1), UMODE == uwrite))
    @goto H_RFUNCTOR

    # PORT: pl-vmi.c H_RFUNCTOR
    # DIVERGES: decided on the WORDS (L1c): an unbound cell gets the compound of fresh arguments
    # laid out at `gTop` and bound to it (`bindConst`), then write mode; a compound with the
    # operand's functor is read in place (`argTermP`). The `$expr` CROSS-MATCH (Q2, user 2026-10-04)
    # — `f/k` matches a compound of k+1 children whose head is `f`, or whose head is not a symbol
    # and unifies with `f`; `$expr/n` (literal 0) any compound of n children, read from its head —
    # is decided on the CELLS too when the compound is on the global stack (f3-2,
    # `H_RFUNCTOR_cross`), so a clause variable met twice is ONE variable, the caller's cell: `f/k`
    # against `$expr/(k+1)` binds or compares the head cell and reads the arguments in place
    # (`argTermP(*p, 1)`); `$expr/n` against `g/(n-1)` reads a block of n cells laid at `gTop` —
    # `g`'s atom word, then a reference to each argument cell — so every cell ARGP reads is bound
    # already and every binding goes to the caller's cells. A value with no word form (`DREF_TERM`)
    # is no compound: it fails.
    @label H_RFUNCTOR
    if UMODE == uwrite
        @goto B_RFUNCTOR
    end
    hf_f = PCc[PC]
    PC += 1
    hf_fw = functor_operand_word(hf_f)
    hf_ar = functor_arity(hf_f)
    hf_lit = functor_literal(hf_f)
    hf_d, hf_w = _argp_deref_word(ld, ARGP)         # deRef2(ARGP, p)
    if hf_d == DREF_CELL || hf_d == DREF_ATTVAR     # canBind(*p) (an attributed variable: AV1)
        @ENSURE_GLOBAL_SPACE(
            1 + hf_ar,
            :H_RFUNCTOR,
            begin
                hf_d, hf_w = _argp_deref_word(ld, ARGP)   # onchange: deRef2(ARGP, p)
            end
        )             # (L1f f2)
        hf_q = _alloc_compound!(ld, hf_fw, hf_ar)
        bindConst(ld, reinterpret(Int, hf_w), consPtr(hf_q, TAG_COMPOUND | STG_GLOBAL))
        ARGP = argp_t{T}(ARGP_GLOBAL, hf_q + 1, ph)
        UMODE = uwrite
        @goto next_instruction
    elseif hf_d == DREF_WORD
        _is_gcompound(hf_w) || @goto unify_backtrack           # an atom or a small integer
        hf_q = valPtr(hf_w)
        if ld.gstack[hf_q] == hf_fw                 # hasFunctor(*p, f)
            ARGP = argp_t{T}(ARGP_GLOBAL, hf_q + 1, ph)        # ARGP = argTermP(*p, 0)
            @goto next_instruction
        end
        @goto H_RFUNCTOR_cross                      # (Q2) on the cells
    end
    @goto unify_backtrack

    # ORIGINAL (f3-2; Q2): H_RFUNCTOR's `$expr` cross-match on the CELLS of the compound at `hf_q`
    # (functor word ≠ the operand's) — see H_RFUNCTOR. Kernel-only: SWI has no `$expr`.
    @label H_RFUNCTOR_cross
    hf_cf = ld.gstack[hf_q]
    hf_cn = nameFunctor(ld.functors, hf_cf)
    hf_ca = arityFunctor(ld.functors, hf_cf)
    if hf_lit != 0                                  # f/k against `$expr/(k+1)`: its head is f
        (hf_cn == ld.atom_dexpr && hf_ca == hf_ar + 1) || @goto unify_backtrack
        _unify_const_loc(ld, hf_q + 1, PCl[hf_lit]) || @goto unify_backtrack   # bound, or bindConst
        ARGP = argp_t{T}(ARGP_GLOBAL, hf_q + 2, ph) # argTermP(*p, 1)
        @goto next_instruction
    end
    (hf_cn != ld.atom_dexpr && hf_ca + 1 == hf_ar) || @goto unify_backtrack   # `$expr/n`, g/(n-1)
    @ENSURE_GLOBAL_SPACE(
        hf_ar,
        :H_RFUNCTOR,
        begin
            hf_d, hf_w = _argp_deref_word(ld, ARGP)   # ORIGINAL onchange (the cross-match is kernel-only): deRef2(ARGP, p)
            hf_q = valPtr(hf_w)                         # and the compound's position again
        end
    )                     # (L1f f2)
    hf_s = allocGlobalCells!(ld, hf_ar)             # the children of g(…), head included:
    ld.gstack[hf_s] = hf_cn                         # g's atom word,
    for hf_i in 1:hf_ca                             # then a reference to each argument cell (a
        ld.gstack[hf_s + hf_i] = makeRefG(hf_q + hf_i)  # bound cell: none ARGP could bind itself)
        @assert isRef(ld.gstack[hf_s + hf_i]) && unRef(ld.gstack[hf_s + hf_i]) < hf_s
    end
    ARGP = argp_t{T}(ARGP_GLOBAL, hf_s, ph)
    @goto next_instruction

    # PORT: pl-vmi.c H_LIST
    @label H_LIST
    pushArgumentStack(ld, argstack_entry{T}(_argp_add(ARGP, 1), UMODE == uwrite))
    @goto H_RLIST

    # PORT: pl-vmi.c H_RLIST
    # DIVERGES: as `H_RFUNCTOR` for `'[|]'/2` (`FUNCTOR_dot2`), a `$expr/3` included (Q2; user,
    # 2026-10-05) — on the CELLS (f3-2, `H_RLIST_cross`: its head cell bound to or compared with
    # `'[|]'`, its arguments read in place).
    @label H_RLIST
    if UMODE == uwrite
        @goto B_RLIST
    end
    hl_d, hl_w = _argp_deref_word(ld, ARGP)         # deRef2(ARGP, p)
    if hl_d == DREF_CELL || hl_d == DREF_ATTVAR     # case TAG_VAR: case TAG_ATTVAR: (AV1)
        @ENSURE_GLOBAL_SPACE(
            3,
            :H_RLIST,
            begin
                hl_d, hl_w = _argp_deref_word(ld, ARGP)   # onchange: deRef2(ARGP, p)
            end
        )                     # (L1f f2)
        hl_q = _alloc_compound!(ld, dot_f, 2)
        bindConst(ld, reinterpret(Int, hl_w), consPtr(hl_q, TAG_COMPOUND | STG_GLOBAL))
        ARGP = argp_t{T}(ARGP_GLOBAL, hl_q + 1, ph)
        UMODE = uwrite
        @goto next_instruction
    elseif hl_d == DREF_WORD
        _is_gcompound(hl_w) || @goto unify_backtrack           # an atom or a small integer
        hl_q = valPtr(hl_w)
        if ld.gstack[hl_q] == dot_f                 # valueTerm(w)->definition == FUNCTOR_dot2
            ARGP = argp_t{T}(ARGP_GLOBAL, hl_q + 1, ph)        # ARGP = argTermP(w, 0)
            @goto next_instruction
        end
        @goto H_RLIST_cross                         # (Q2) on the cells
    end
    @goto unify_backtrack

    # ORIGINAL (f3-2; Q2): H_RLIST's `'[|]'/2` against a stack `$expr/3` at `hl_q`, on its CELLS:
    # its head cell bound to or compared with `'[|]'`, its two arguments read in place.
    @label H_RLIST_cross
    hl_cf = ld.gstack[hl_q]
    (
        nameFunctor(ld.functors, hl_cf) == ld.atom_dexpr &&
        arityFunctor(ld.functors, hl_cf) == 3
    ) || @goto unify_backtrack
    _unify_const_loc(ld, hl_q + 1, gd.atom_dot) || @goto unify_backtrack    # bound, or bindConst
    ARGP = argp_t{T}(ARGP_GLOBAL, hl_q + 2, ph)     # argTermP(w, 1)
    @goto next_instruction

    # PORT: pl-vmi.c H_POP
    @label H_POP
    hp_e = ld.astack[ld.aTop]                       # ARGP = *--aTop
    ld.aTop -= 1
    ARGP = hp_e.argp
    UMODE = hp_e.uwrite ? uwrite : uread
    @goto next_instruction

    # PORT: pl-vmi.c H_LIST_FF
    # DIVERGES: on the WORDS (L1c), as `H_RLIST`; a stack `$expr/3` matches as a list cell on its
    # cells (Q2, f3-2: `_hlistff_cross!`).
    @label H_LIST_FF
    hff_a = varFrameP(ld.frames[FR].base, Int(PCc[PC]))
    hff_b = varFrameP(ld.frames[FR].base, Int(PCc[PC + 1]))
    PC += 2
    if UMODE == uwrite
        @ENSURE_GLOBAL_SPACE(3, :H_LIST_FF)                     # (L1f f2)
        hff_q = _alloc_compound!(ld, dot_f, 2)      # write:
        ld.slots[hff_a + 1] = makeRefG(hff_q + 1)   # varFrame(FR, *PC++) = makeRefG(ap)
        ld.slots[hff_b + 1] = makeRefG(hff_q + 2)
        hff_c = consPtr(hff_q, TAG_COMPOUND | STG_GLOBAL)
        if ARGP.form == ARGP_GLOBAL                 # *p = c
            ld.gstack[ARGP.pos] = hff_c
        else
            ld.slots[ARGP.pos + 1] = hff_c
        end
    else
        hff_d, hff_w = _argp_deref_word(ld, ARGP)   # deRef2(ARGP, p)
        if hff_d == DREF_WORD && _is_gcompound(hff_w) && ld.gstack[valPtr(hff_w)] == dot_f
            hff_q = valPtr(hff_w)                   # isList(*p): p = argTermP(*p, 0)
            _slot_from_cell!(ld, hff_a + 1, hff_q + 1)
            _slot_from_cell!(ld, hff_b + 1, hff_q + 2)
        elseif hff_d == DREF_CELL || hff_d == DREF_ATTVAR   # canBind(*p) (AV1)
            @ENSURE_GLOBAL_SPACE(
                3,
                :H_LIST_FF,
                begin
                    hff_d, hff_w = _argp_deref_word(ld, ARGP)   # onchange: deRef2(ARGP, p) (UMODE != uwrite)
                end
            )                 # (L1f f2)
            hff_q = _alloc_compound!(ld, dot_f, 2)
            ld.slots[hff_a + 1] = makeRefG(hff_q + 1)
            ld.slots[hff_b + 1] = makeRefG(hff_q + 2)
            bindConst(
                ld, reinterpret(Int, hff_w), consPtr(hff_q, TAG_COMPOUND | STG_GLOBAL)
            )
        elseif hff_d == DREF_WORD && _is_gcompound(hff_w) &&            # a stack `$expr` (Q2)
            nameFunctor(ld.functors, ld.gstack[valPtr(hff_w)]) == ld.atom_dexpr
            _hlistff_cross!(ld, gd, valPtr(hff_w), hff_a + 1, hff_b + 1) ||
                @goto unify_backtrack
        else                                        # an atom, a small integer, another functor
            @goto unify_backtrack                   # or a value with no word form
        end
    end
    ARGP = _argp_add(ARGP, 1)
    @goto next_instruction

    # ── body instructions: a body's arguments, and the head's write mode (pl-vmi.c) ─────────────
    # PORT: pl-vmi.c B_ATOM
    # DIVERGES: the operand as `H_ATOM`'s; a slot or a global cell gets the atom WORD (L1b C6b, L1c);
    # an opaque literal (no word) its term.
    @label B_ATOM
    hc_w = atom_operand_word(PCc[PC])
    pushVolatileAtom(ld, hc_w)                      # pushVolatileAtom(word2atom(c))
    if hc_w != 0 && ARGP.form == ARGP_SLOT
        ld.slots[ARGP.pos + 1] = hc_w               # *ARGP++ = code2atom(*PC++)
    elseif hc_w != 0 && ARGP.form == ARGP_GLOBAL
        ld.gstack[ARGP.pos] = hc_w
    else
        _argp_store!(ld, ARGP, PCl[atom_literal(PCc[PC])])
    end
    PC += 1
    ARGP = _argp_add(ARGP, 1)
    @goto next_instruction

    # PORT: pl-vmi.c B_PTRINT
    # `*ARGP++ = consPtrInt(*PC++)`: the operand is that word, so B_SMALLINT writes it.
    @label B_PTRINT
    @goto B_SMALLINT

    # PORT: pl-vmi.c B_SMALLINT
    # (L1d step 4) the operand IS the tagged word: `*ARGP++ = (word)*PC++`, a slot or a global cell.
    @label B_SMALLINT
    hc_w = PCc[PC]
    if ARGP.form == ARGP_SLOT
        ld.slots[ARGP.pos + 1] = hc_w
    elseif ARGP.form == ARGP_GLOBAL
        ld.gstack[ARGP.pos] = hc_w
    else
        error("B_SMALLINT: a body argument is written, never read")
    end
    PC += 1
    ARGP = _argp_add(ARGP, 1)
    @goto next_instruction

    # PORT: pl-vmi.c B_NIL
    # DIVERGES: as `B_ATOM`: a slot or a global cell gets the word.
    @label B_NIL
    if ARGP.form == ARGP_SLOT
        ld.slots[ARGP.pos + 1] = nil_w              # *ARGP++ = ATOM_nil
    elseif ARGP.form == ARGP_GLOBAL
        ld.gstack[ARGP.pos] = nil_w
    else
        _argp_store!(ld, ARGP, gd.atom_nil)
    end
    ARGP = _argp_add(ARGP, 1)
    @goto next_instruction

    # PORT: pl-vmi.c B_FLOAT
    @label B_FLOAT
    _argp_store!(ld, ARGP, PCl[PCc[PC]])
    PC += 1
    ARGP = _argp_add(ARGP, 1)
    @goto next_instruction

    # PORT: pl-vmi.c B_MPZ
    @label B_MPZ
    @goto B_STRING

    # PORT: pl-vmi.c B_MPQ
    @label B_MPQ
    @goto B_STRING

    # PORT: pl-vmi.c B_STRING
    @label B_STRING
    _argp_store!(ld, ARGP, PCl[PCc[PC]])
    PC += 1
    ARGP = _argp_add(ARGP, 1)
    @goto next_instruction

    # PORT: pl-vmi.c B_ARGVAR
    # DIVERGES: on the WORDS into a global cell (L1c: `_cell_link_lower!`, which keeps the direction
    # test `ARGP < k`: the higher unbound cell is bound to a reference to the lower); the trail-space
    # check disappears (the trail grows on demand).
    @label B_ARGVAR
    bav_i = varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1
    if ARGP.form == ARGP_GLOBAL
        _cell_link_lower!(ld, ARGP.pos, bav_i)
    elseif ARGP.form == ARGP_SLOT                   # *ARGP = linkValI(k), slot to slot on the WORDS (L1c-6)
        _slot_link!(ld, ARGP.pos + 1, bav_i)
    else
        error("B_ARGVAR: a body argument is written, never read")
    end
    PC += 1
    ARGP = _argp_add(ARGP, 1)
    @goto next_instruction

    # PORT: pl-vmi.c B_VAR0
    @label B_VAR0
    if put_bound_var(ld, FR, Int(VAROFFSET(0)), ARGP)
        ARGP = _argp_add(ARGP, 1)                   # ARGP++
        @goto next_instruction
    end
    bv_voffset = Int(VAROFFSET(0))
    @goto bvar_globalise

    # PORT: pl-vmi.c B_VAR1
    @label B_VAR1
    if put_bound_var(ld, FR, Int(VAROFFSET(1)), ARGP)
        ARGP = _argp_add(ARGP, 1)                   # ARGP++
        @goto next_instruction
    end
    bv_voffset = Int(VAROFFSET(1))
    @goto bvar_globalise

    # PORT: pl-vmi.c B_VAR2
    @label B_VAR2
    if put_bound_var(ld, FR, Int(VAROFFSET(2)), ARGP)
        ARGP = _argp_add(ARGP, 1)                   # ARGP++
        @goto next_instruction
    end
    bv_voffset = Int(VAROFFSET(2))
    @goto bvar_globalise

    # PORT: pl-vmi.c B_VAR
    @label B_VAR
    bv_voffset = Int(PCc[PC])
    PC += 1
    if put_bound_var(ld, FR, bv_voffset, ARGP)
        ARGP = _argp_add(ARGP, 1)                   # ARGP++
        @goto next_instruction
    end
    @goto bvar_globalise

    # PORT: pl-vmi.c bvar_globalise
    # DIVERGES: a helper label, its argument `bv_voffset` (S13LV2).
    @label bvar_globalise
    @ENSURE_GLOBAL_SPACE(1, :bvar_globalise)
    bvg_v = globaliseVar!(ld, varFrameP(ld.frames[FR].base, bv_voffset) + 1)   # globaliseVar(p)
    if ARGP.form == ARGP_SLOT                       # *ARGP++ = *p
        ld.slots[ARGP.pos + 1] = makeRefG(bvg_v)
    elseif ARGP.form == ARGP_GLOBAL
        ld.gstack[ARGP.pos] = makeRefG(bvg_v)
    else
        error("bvar_globalise: read mode never writes into the caller's term")
    end
    ARGP = _argp_add(ARGP, 1)
    @goto next_instruction

    # PORT: pl-vmi.c B_ARGFIRSTVAR
    # DIVERGES: in a slot (a frame argument) a fresh cell, referenced from both slots; in a global cell
    # (L1c) the cell itself, as upstream (`setVar(*ARGP); varFrame = makeRefG(ARGP)`).
    @label B_ARGFIRSTVAR
    _argp_fresh_var!(ld, ARGP, varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1)
    PC += 1
    ARGP = _argp_add(ARGP, 1)
    @goto next_instruction

    # PORT: pl-vmi.c B_FIRSTVAR
    # DIVERGES: the cell's reference into the slot and where ARGP points, as words (L1b C6a, L1c).
    @label B_FIRSTVAR
    @ENSURE_GLOBAL_SPACE(1, :B_FIRSTVAR)                         # (L1f f2)
    bfv_p = _slot_new_var!(ld, varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1)  # *k = w
    PC += 1
    if ARGP.form == ARGP_GLOBAL                     # *ARGP++ = w
        ld.gstack[ARGP.pos] = makeRefG(bfv_p)
    else
        ld.slots[ARGP.pos + 1] = makeRefG(bfv_p)
    end
    ARGP = _argp_add(ARGP, 1)
    @goto next_instruction

    # PORT: pl-vmi.c B_VOID
    # As upstream (18168e629eab:1648): the argument itself is the variable, a frame slot (S13LV5) or a global cell (L1c).
    @label B_VOID
    _argp_void!(ld, ARGP)                           # setVar(*ARGP++)
    ARGP = _argp_add(ARGP, 1)
    @goto next_instruction

    # PORT: pl-vmi.c B_FUNCTOR
    @label B_FUNCTOR
    pushArgumentStack(ld, argstack_entry{T}(_argp_add(ARGP, 1), false))
    @goto B_RFUNCTOR

    # PORT: pl-vmi.c B_RFUNCTOR
    # DIVERGES: the compound laid out on the global stack in one call (`_alloc_compound!`: the functor
    # word and `setVar` arguments at `gTop`); its word goes where ARGP points — a frame slot (a body
    # argument) or a global cell (inside a compound) — as upstream's (L1c).
    @label B_RFUNCTOR
    bf_f = PCc[PC]
    PC += 1
    @ENSURE_GLOBAL_SPACE(1 + functor_arity(bf_f), :B_RFUNCTOR)   # (L1f f2)
    bf_q = _alloc_compound!(ld, functor_operand_word(bf_f), functor_arity(bf_f))
    bf_c = consPtr(bf_q, TAG_COMPOUND | STG_GLOBAL)     # consPtr(gTop, TAG_COMPOUND|STG_GLOBAL)
    if ARGP.form == ARGP_SLOT                       # *ARGP = …
        ld.slots[ARGP.pos + 1] = bf_c
    elseif ARGP.form == ARGP_GLOBAL
        ld.gstack[ARGP.pos] = bf_c
    else
        error("B_RFUNCTOR: a body argument is written, never read")
    end
    ARGP = argp_t{T}(ARGP_GLOBAL, bf_q + 1, ph)     # ARGP = gTop; *ARGP++ = f
    @goto next_instruction

    # PORT: pl-vmi.c B_LIST
    @label B_LIST
    pushArgumentStack(ld, argstack_entry{T}(_argp_add(ARGP, 1), false))
    @goto B_RLIST

    # PORT: pl-vmi.c B_RLIST
    # DIVERGES: as `B_RFUNCTOR`, for `FUNCTOR_dot2`.
    @label B_RLIST
    @ENSURE_GLOBAL_SPACE(3, :B_RLIST)                         # (L1f f2)
    bl_q = _alloc_compound!(ld, dot_f, 2)
    bl_c = consPtr(bl_q, TAG_COMPOUND | STG_GLOBAL)
    if ARGP.form == ARGP_SLOT
        ld.slots[ARGP.pos + 1] = bl_c
    elseif ARGP.form == ARGP_GLOBAL
        ld.gstack[ARGP.pos] = bl_c
    else
        error("B_RLIST: a body argument is written, never read")
    end
    ARGP = argp_t{T}(ARGP_GLOBAL, bl_q + 1, ph)
    @goto next_instruction

    # PORT: pl-vmi.c B_POP
    @label B_POP
    bp_e = ld.astack[ld.aTop]                       # ARGP = *--aTop
    ld.aTop -= 1
    ARGP = bp_e.argp
    @goto next_instruction

    # ── unification and comparison in the body (pl-vmi.c, O_COMPILE_IS), V9a ─────────────────────
    # PORT: pl-vmi.c B_UNIFY_FIRSTVAR
    @label B_UNIFY_FIRSTVAR
    ARGP = argp_t{T}(ARGP_SLOT, varFrameP(ld.frames[FR].base, Int(PCc[PC])), ph)
    PC += 1
    ld.slots[ARGP.pos + 1] = word(0)                # setVar(*ARGP): needed for GC
    @goto unify_var_cont

    # PORT: pl-vmi.c B_UNIFY_VAR
    @label B_UNIFY_VAR
    ARGP = argp_t{T}(ARGP_SLOT, varFrameP(ld.frames[FR].base, Int(PCc[PC])), ph)
    PC += 1
    @goto unify_var_cont

    # PORT: pl-vmi.c unify_var_cont
    # DIVERGES: a helper label. The slow
    # path (`LD->slow_unify`, the field `updateAlerted` sets: `vmi_builtin` false when it last ran,
    # or `occurs_check` true or error) writes the two arguments of `=/2` above `lTop`, the slot's
    # word copied (`*ARGP++ = *k`) and the second a fresh variable, then the head code runs in WRITE mode, as upstream's (L1c: the read-mode
    # detour of decision 3 is retired with the builder). The fast path runs the head code in read
    # mode on the slot: on its fresh variable `H_RFUNCTOR` binds it to the compound it lays out on
    # the global stack, as upstream binds the frame cell — so `X = f(X)` is cyclic, as upstream's.
    @label unify_var_cont
    SLOW_UNIFY = _slow_unify(ld)                    # if ( (SLOW_UNIFY=LD->slow_unify) )
    if SLOW_UNIFY
        uvc_k = ARGP.pos + 1                        # Word k = ARGP
        if isVar(ld.slots[uvc_k])                   # if ( isVar(*k) )
            @ENSURE_GLOBAL_SPACE(1, :unify_var_cont)
            globaliseVar!(ld, uvc_k)
        end
        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)
        _slot_copy!(ld, ARGP.pos + 1, uvc_k)        # *ARGP++ = *k
        ARGP = _argp_add(ARGP, 1)
        _argp_void!(ld, ARGP)                       # setVar(*ARGP)
        UMODE = uwrite                              # must write for GC to work
        @goto next_instruction
    end
    UMODE = uread                                   # needed?
    @goto next_instruction

    # PORT: pl-vmi.c B_UNIFY_EXIT
    # DIVERGES: the new frame of the slow path is the record pushed at `lTop`, as `I_CALL`'s.
    # `CHECK_WAKEUP` (AV3): the bit test inline, the rest at `check_wakeup`.
    @label B_UNIFY_EXIT
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)
    if SLOW_UNIFY                                   # unify_var_cont's copy of LD->slow_unify
        NFR = pushFrame!(ld, ld.lTop)               # NFR = lTop
        DEF = gd.procedures_equals2.definition
        setNextFrameFlags(ld.frames[NFR], ld.frames[FR])
        @goto normal_call
    end
    ((@atomic :monotonic ld.alerted) & ALERT_WAKEUP) != 0 && @goto check_wakeup   # CHECK_WAKEUP: only for non-first-var
    @goto next_instruction

    # PORT: pl-vmi.c B_UNIFY_FF
    # DIVERGES: one fresh variable in both slots (decision 2: no global stack, `makeRefG`).
    @label B_UNIFY_FF
    @ENSURE_GLOBAL_SPACE(2, :B_UNIFY_FF)                         # (L1f f2)
    buff_1 = varFrameP(ld.frames[FR].base, Int(PCc[PC]))
    buff_2 = varFrameP(ld.frames[FR].base, Int(PCc[PC + 1]))
    PC += 2
    buff_v = _slot_new_var!(ld, buff_1 + 1)                # *v1 = makeRefG(v): a WORD (L1c-6)
    if _slow_unify(ld)                              # if ( LD->slow_unify ): the cached field
        buff_w = _slot_new_var!(ld, buff_2 + 1)            # *v2 = makeRefG(v)
        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)
        ld.slots[ARGP.pos + 1] = makeRefG(buff_v)
        ARGP = _argp_add(ARGP, 1)
        ld.slots[ARGP.pos + 1] = makeRefG(buff_w)
        ARGP = _argp_add(ARGP, 1)
        @goto debug_equals2
    end
    ld.slots[buff_2 + 1] = ld.slots[buff_1 + 1]             # *v2 = *v1
    @goto next_instruction

    # PORT: pl-vmi.c B_UNIFY_VF
    @label B_UNIFY_VF
    @goto B_UNIFY_FV                                # the compiler swapped the operands

    # PORT: pl-vmi.c B_UNIFY_FV
    # DIVERGES: the first-variable slot gets the value as `put_bound_var` stores one (`linkValI`).
    @label B_UNIFY_FV
    @ENSURE_GLOBAL_SPACE(2, :B_UNIFY_FV)                         # (L1f f2)
    bufv_f = varFrameP(ld.frames[FR].base, Int(PCc[PC]))
    bufv_v = varFrameP(ld.frames[FR].base, Int(PCc[PC + 1]))
    PC += 2
    isVar(ld.slots[bufv_v + 1]) && globaliseVar!(ld, bufv_v + 1)   # if ( isVar(*v) ) globaliseVar(v)
    if _slow_unify(ld)                              # if ( LD->slow_unify ): the cached field
        _slot_new_var!(ld, bufv_f + 1)                      # globaliseFirstVar(f): a WORD (L1c-6)
        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)
        _slot_copy!(ld, ARGP.pos + 1, bufv_f + 1)
        ARGP = _argp_add(ARGP, 1)
        _slot_copy!(ld, ARGP.pos + 1, bufv_v + 1)
        ARGP = _argp_add(ARGP, 1)
        @goto debug_equals2
    end
    _slot_link!(ld, bufv_f + 1, bufv_v + 1)          # *f = linkValI(v)
    @goto next_instruction

    # PORT: pl-vmi.c B_UNIFY_VV
    # DIVERGES: `CHECK_WAKEUP` is done below (`ALERT_WAKEUP` -> `check_wakeup`).
    @label B_UNIFY_VV
    buvv_1 = varFrameP(ld.frames[FR].base, Int(PCc[PC]))
    buvv_2 = varFrameP(ld.frames[FR].base, Int(PCc[PC + 1]))
    PC += 2
    if _slow_unify(ld)                              # if ( LD->slow_unify ): the cached field
        if isVar(ld.slots[buvv_1 + 1]) || isVar(ld.slots[buvv_2 + 1])
            @ENSURE_GLOBAL_SPACE(2, :B_UNIFY_VV)
            isVar(ld.slots[buvv_1 + 1]) && globaliseVar!(ld, buvv_1 + 1)   # if ( isVar(*v1) ) globaliseVar(v1)
            isVar(ld.slots[buvv_2 + 1]) && globaliseVar!(ld, buvv_2 + 1)   # if ( isVar(*v2) ) globaliseVar(v2)
        end
        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)
        _slot_copy!(ld, ARGP.pos + 1, buvv_1 + 1)
        ARGP = _argp_add(ARGP, 1)
        _slot_copy!(ld, ARGP.pos + 1, buvv_2 + 1)
        ARGP = _argp_add(ARGP, 1)
        @goto debug_equals2
    end
    # SYNC: 11.1.0 af9e2e7e: as H_VAR, on a stack overflow retry, protected for GC
    if ld.prolog_flag_occurs_check == OCCURS_CHECK_FALSE
        buvv_try = do_unify_cells(ld, -(buvv_1 + 1), -(buvv_2 + 1))     # rc = do_unify(v1, v2)
        if buvv_try == BOOLEX_TRUE
            ((@atomic :monotonic ld.alerted) & ALERT_WAKEUP) != 0 && @goto check_wakeup     # CHECK_WAKEUP
            @goto next_instruction
        end
        if buvv_try == BOOLEX_FALSE
            @goto shallow_backtrack                 # BODY_FAILED
        end
    end
    @SAVE_REGISTERS(QID)
    buvv_rc = unify_ptrs_cells(ld, -(buvv_1 + 1), -(buvv_2 + 1))   # on the cells (L1c-4)
    @LOAD_REGISTERS(QID)
    if buvv_rc
        ((@atomic :monotonic ld.alerted) & ALERT_WAKEUP) != 0 && @goto check_wakeup   # CHECK_WAKEUP (AV3)
        @goto next_instruction
    end
    ld.exception_term != 0 && @goto b_throw         # THROW_EXCEPTION
    @goto shallow_backtrack                         # BODY_FAILED

    # PORT: pl-vmi.c CHECK_WAKEUP as check_wakeup
    # DIVERGES: the macro's body after its `LD->alerted & ALERT_WAKEUP` test, as a shared label,
    # reached from each check point by its inline bit test (B_UNIFY_EXIT, B_UNIFY_VV, B_UNIFY_VC,
    # `i_enter_alerted`); each continues at the next instruction, as the macro falls through to the
    # site's `NEXT_INSTRUCTION`. `exit_checking_wakeup` has its own block.
    @label check_wakeup
    @atomic :monotonic ld.alerted = (@atomic :monotonic ld.alerted) & ~ALERT_WAKEUP   # LD->alerted &= ~ALERT_WAKEUP
    ld.gstack[_attvar_head_cell(ld)] != 0 && @goto wakeup   # if ( *valTermRef(LD->attvar.head) ) ATTVAR_WAKEUP
    @goto next_instruction

    # The macro `VMH(Name, na, at, an)` (pl-vmi.c:195 first use, `wakeup`; defined at pl-wam.c:3454 as `_VMH_DECLARATION` plus a
    # braced prologue, closed by `END_VMH`) declares a helper: a label that a `VMH_GOTO(Name, ...)` enters with the arguments
    # as locals. It has no Julia definition: each helper is an `@label` of this loop under its own `# PORT: pl-vmi.c <name>`
    # (`wakeup`, `shift_common`, `trie_gen_single`, `normal_call`, `normal_call_grow`, ...), and each `VMH_GOTO` site is an
    # assignment of the arguments (named in a comment at the site) and an `@goto` (GAP-W2, result 2).
    # PORT: pl-vmi.c wakeup
    # DIVERGES: the new frame is the record pushed at `lTop`, as `debug_equals2`'s; its argument is the
    # head cell's word (the first `wakeup/3` compound), and the head and tail cells are cleared
    # untrailed (`setVar`: AV1's permanent cells, see `registerWakeup`).
    @label wakeup
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)  # ARGP = argFrameP(NFR, 0)
    wk_h = _attvar_head_cell(ld)
    ld.slots[ARGP.pos + 1] = ld.gstack[wk_h]        # ARGP[0] = *valTermRef(LD->attvar.head)
    ld.gstack[wk_h] = word(0)                       # setVar(*valTermRef(LD->attvar.head))
    ld.gstack[wk_h + 1] = word(0)                   # setVar(*valTermRef(LD->attvar.tail))
    NFR = pushFrame!(ld, ld.lTop)                   # NFR = lTop
    setNextFrameFlags(ld.frames[NFR], ld.frames[FR])
    DEF = gd.procedures_dwakeup1.definition         # DEF = GD->procedures.dwakeup1->definition
    @goto normal_call

    # PORT: pl-vmi.c debug_equals2
    # DIVERGES: a helper label; the new frame is the record pushed at `lTop`, as `I_CALL`'s.
    @label debug_equals2
    NFR = pushFrame!(ld, ld.lTop)                   # NFR = lTop
    DEF = gd.procedures_equals2.definition
    setNextFrameFlags(ld.frames[NFR], ld.frames[FR])
    @goto normal_call

    # PORT: pl-vmi.c B_UNIFY_FC
    # DIVERGES: the constant operand is a literal (src/pl-vmi.jl).
    @label B_UNIFY_FC
    bufc_f = varFrameP(ld.frames[FR].base, Int(PCc[PC]))
    bufc_c = PCl[PCc[PC + 1]]
    PC += 2
    if _slow_unify(ld)                              # if ( LD->slow_unify ): the cached field
        @ENSURE_GLOBAL_SPACE(1, :B_UNIFY_FC)                             # (L1f f2)
        _slot_new_var!(ld, bufc_f + 1)                      # globaliseFirstVar(f): a WORD (L1c-6)
        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)
        _slot_copy!(ld, ARGP.pos + 1, bufc_f + 1)
        ARGP = _argp_add(ARGP, 1)
        _argp_store!(ld, ARGP, bufc_c)
        ARGP = _argp_add(ARGP, 1)
        @goto debug_equals2
    end
    setSlotValue!(ld, bufc_f + 1, bufc_c)                   # *f = c
    @goto next_instruction

    # PORT: pl-vmi.c B_UNIFY_VC
    # DIVERGES: the constant operand is a literal; on the WORDS (f3b-5b) — an atom or a tagged
    # integer by its word (`_h_const_word!`), anything else (a blob, a value-table word, a slot's
    # side value) by `_unify_const_loc` — with the three outcomes of `*k == c`, `canBind(*k)` and the
    # rest, as `h_const`'s (SWI's identity). `CHECK_WAKEUP` (AV3) on BOTH success paths, where
    # upstream's runs after `bindConst` only (`*k == c` skips it): `_h_const_word!`'s MATCH is both
    # outcomes. The extra check on the match path cannot fire — the wakeup bit is set only when
    # something was bound, and the check point after that binding cleared it (main agent's
    # decision, AV3 Q1 (a)).
    @label B_UNIFY_VC
    buvc_k = varFrameP(ld.frames[FR].base, Int(PCc[PC]))
    buvc_c = PCl[PCc[PC + 1]]
    PC += 2
    if _slow_unify(ld)                              # if ( LD->slow_unify ): the cached field
        if isVar(ld.slots[buvc_k + 1])
            @ENSURE_GLOBAL_SPACE(1, :B_UNIFY_VC)
            globaliseVar!(ld, buvc_k + 1)
        end
        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)
        _slot_copy!(ld, ARGP.pos + 1, buvc_k + 1)
        ARGP = _argp_add(ARGP, 1)
        _argp_store!(ld, ARGP, buvc_c)
        ARGP = _argp_add(ARGP, 1)
        @goto debug_equals2
    end
    buvc_w = kind(buvc_c) === SYM ? _atom_word!(ld, buvc_c) : _tagged_int_word(T, buvc_c)
    buvc_r = buvc_w == 0 ? H_CONST_TERMS : _h_const_word!(ld, buvc_k + 1, buvc_w)  # deRef(k)
    if buvc_r == H_CONST_MATCH                      # *k == c, or bindConst(k, c)
        ((@atomic :monotonic ld.alerted) & ALERT_WAKEUP) != 0 && @goto check_wakeup   # CHECK_WAKEUP (AV3)
        @goto next_instruction
    end
    buvc_r == H_CONST_FAIL && @goto unify_backtrack     # CLAUSE_FAILED
    if _unify_const_loc(ld, -(buvc_k + 1), buvc_c)
        ((@atomic :monotonic ld.alerted) & ALERT_WAKEUP) != 0 && @goto check_wakeup   # CHECK_WAKEUP (AV3)
        @goto next_instruction
    end
    @goto unify_backtrack                           # CLAUSE_FAILED

    # PORT: pl-vmi.c B_EQ_VV
    # DIVERGES: no `CMP_ERROR` test: the comparison for equality raises nothing (only the order mode does, `pl_equal2_va`). The
    # `vmi_builtin=false` branch (`set_prolog_flag/2` and `debug/0` clear the flag; pl-vmi.c:1392-1405
    # at 18168e629eab, VMIA1) copies the two slots into the argument slots as `B_UNIFY_VV`'s slow path does.
    @label B_EQ_VV
    beq_1 = varFrameP(ld.frames[FR].base, Int(PCc[PC]))
    beq_2 = varFrameP(ld.frames[FR].base, Int(PCc[PC + 1]))
    PC += 2
    if !truePrologFlag(ld, PLFLAG_VMI_BUILTIN)       # unlikely(!truePrologFlag(PLFLAG_VMI_BUILTIN))
        if isVar(ld.slots[beq_1 + 1]) || isVar(ld.slots[beq_2 + 1])
            @ENSURE_GLOBAL_SPACE(2, :B_EQ_VV)
            isVar(ld.slots[beq_1 + 1]) && globaliseVar!(ld, beq_1 + 1)   # if ( isVar(*v1) ) globaliseVar(v1)
            isVar(ld.slots[beq_2 + 1]) && globaliseVar!(ld, beq_2 + 1)   # if ( isVar(*v2) ) globaliseVar(v2)
        end
        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)    # ARGP = argFrameP(lTop, 0)
        _slot_copy!(ld, ARGP.pos + 1, beq_1 + 1)    # *ARGP++ = *v1
        ARGP = _argp_add(ARGP, 1)
        _slot_copy!(ld, ARGP.pos + 1, beq_2 + 1)    # *ARGP++ = *v2
        ARGP = _argp_add(ARGP, 1)
        @goto debug_eq_vv
    end
    if compareStandard_cells(ld, -(beq_1 + 1), -(beq_2 + 1), true) == CMP_EQUAL   # cells (L1d)
        @goto next_instruction
    end
    @FASTCOND_FAILED

    # PORT: pl-vmi.c debug_eq_vv
    # DIVERGES: a helper label (pl-vmi.c:1417-1423 at 18168e629eab, VMIA1); the new frame is the
    # record pushed at `lTop`, as `debug_equals2`'s.
    @label debug_eq_vv
    NFR = pushFrame!(ld, ld.lTop)                   # NFR = lTop
    DEF = gd.procedures_strict_equal2.definition    # DEF = GD->procedures.strict_equal2->definition
    setNextFrameFlags(ld.frames[NFR], ld.frames[FR])
    @goto normal_call

    # PORT: pl-vmi.c B_EQ_VC
    # DIVERGES: the constant operand is a literal; `*v1 == c` is SWI's identity of atomic terms
    # (`compare_primitives` in equality mode, as `PL_unify_atomic`). The `vmi_builtin=false` branch
    # (pl-vmi.c:1433-1444 at 18168e629eab, VMIA1): the constant goes
    # into the second argument slot as `B_UNIFY_VC`'s slow path stores it (`_argp_store!`).
    @label B_EQ_VC
    beqc_v = -(varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1)   # the slot's location (L1d)
    beqc_c = PCl[PCc[PC + 1]]
    PC += 2
    if !truePrologFlag(ld, PLFLAG_VMI_BUILTIN)       # unlikely(!truePrologFlag(PLFLAG_VMI_BUILTIN))
        if isVar(ld.slots[-beqc_v])
            @ENSURE_GLOBAL_SPACE(1, :B_EQ_VC)
            globaliseVar!(ld, -beqc_v)
        end
        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)    # ARGP = argFrameP(lTop, 0)
        _slot_copy!(ld, ARGP.pos + 1, -beqc_v)      # *ARGP++ = *v1
        ARGP = _argp_add(ARGP, 1)
        _argp_store!(ld, ARGP, beqc_c)              # *ARGP++ = c
        ARGP = _argp_add(ARGP, 1)
        @goto debug_eq_vv
    end
    if _identical_atomic(ld, beqc_v, beqc_c)
        @goto next_instruction
    end
    @FASTCOND_FAILED

    # PORT: pl-vmi.c B_NEQ_VV
    # DIVERGES: as `B_EQ_VV`'s; the argument slots get `linkValI(v)` of each slot, which is the
    # slot's word (`_slot_copy!`) once an unbound slot is globalised.
    @label B_NEQ_VV
    bneq_1 = varFrameP(ld.frames[FR].base, Int(PCc[PC]))
    bneq_2 = varFrameP(ld.frames[FR].base, Int(PCc[PC + 1]))
    PC += 2
    if !truePrologFlag(ld, PLFLAG_VMI_BUILTIN)       # unlikely(!truePrologFlag(PLFLAG_VMI_BUILTIN))
        if isVar(ld.slots[bneq_1 + 1]) || isVar(ld.slots[bneq_2 + 1])
            @ENSURE_GLOBAL_SPACE(2, :B_NEQ_VV)
            isVar(ld.slots[bneq_1 + 1]) && globaliseVar!(ld, bneq_1 + 1)   # if ( isVar(*v1) ) globaliseVar(v1)
            isVar(ld.slots[bneq_2 + 1]) && globaliseVar!(ld, bneq_2 + 1)   # if ( isVar(*v2) ) globaliseVar(v2)
        end
        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)    # ARGP = argFrameP(lTop, 0)
        _slot_copy!(ld, ARGP.pos + 1, bneq_1 + 1)   # *ARGP++ = linkValI(v1)
        ARGP = _argp_add(ARGP, 1)
        _slot_copy!(ld, ARGP.pos + 1, bneq_2 + 1)   # *ARGP++ = linkValI(v2)
        ARGP = _argp_add(ARGP, 1)
        @goto debug_neq_vv
    end
    if compareStandard_cells(ld, -(bneq_1 + 1), -(bneq_2 + 1), true) == CMP_EQUAL   # cells (L1d)
        @FASTCOND_FAILED
    end
    @goto next_instruction

    # PORT: pl-vmi.c debug_neq_vv
    # DIVERGES: as `debug_eq_vv`'s (pl-vmi.c:1493-1499 at 18168e629eab, VMIA1).
    @label debug_neq_vv
    NFR = pushFrame!(ld, ld.lTop)                   # NFR = lTop
    DEF = gd.procedures_not_strict_equal2.definition   # DEF = GD->procedures.not_strict_equal2->definition
    setNextFrameFlags(ld.frames[NFR], ld.frames[FR])
    @goto normal_call

    # PORT: pl-vmi.c B_NEQ_VC
    # DIVERGES: as `B_EQ_VC`'s.
    @label B_NEQ_VC
    bneqc_v = -(varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1)  # the slot's location (L1d)
    bneqc_c = PCl[PCc[PC + 1]]
    PC += 2
    if !truePrologFlag(ld, PLFLAG_VMI_BUILTIN)       # unlikely(!truePrologFlag(PLFLAG_VMI_BUILTIN))
        if isVar(ld.slots[-bneqc_v])
            @ENSURE_GLOBAL_SPACE(1, :B_NEQ_VC)
            globaliseVar!(ld, -bneqc_v)
        end
        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)    # ARGP = argFrameP(lTop, 0)
        _slot_copy!(ld, ARGP.pos + 1, -bneqc_v)     # *ARGP++ = linkValI(v1)
        ARGP = _argp_add(ARGP, 1)
        _argp_store!(ld, ARGP, bneqc_c)             # *ARGP++ = c
        ARGP = _argp_add(ARGP, 1)
        @goto debug_neq_vv
    end
    if !_identical_atomic(ld, bneqc_v, bneqc_c)
        @goto next_instruction
    end
    @FASTCOND_FAILED

    # ── arg/3 special cases (pl-vmi.c), ARGINL ────────────────────────────────────────────────────
    # `arg(Int, Var, FirstVar)` and `arg(Var, Var, FirstVar)`: the argument is linked into the first
    # variable's slot when the compound is there and the index is in range; every other case calls
    # `arg/3` (`GD->procedures.arg3`) with the three slots as its arguments. The operands are the
    # slots (`varFrameP`); the registers of `arg3_fast`/`arg3_slow` are `a3_idx` (the slot of the index
    # variable, 0 for upstream's `NULL`), `a3_ai` (the integer), `a3_term` and `a3_arg` (slots, 1-based).
    # PORT: pl-vmi.c B_ARG_CF
    # DIVERGES: the operand is the integer itself as a signed code (`(scode)PC[-3]`).
    @label B_ARG_CF
    @ENSURE_GLOBAL_SPACE(2, :B_ARG_CF)                         # (L1f f2)
    a3_idx = 0                                      # aidx = NULL
    a3_ai = reinterpret(Int64, PCc[PC])             # (scode)PC[-3]
    a3_term = varFrameP(ld.frames[FR].base, Int(PCc[PC + 1])) + 1
    a3_arg = varFrameP(ld.frames[FR].base, Int(PCc[PC + 2])) + 1
    PC += 3
    @goto arg3_fast

    # PORT: pl-vmi.c arg3_fast
    # DIVERGES: a helper label. The `isVar(*aterm)` test comes after the compound's: an unbound slot is no compound, so it always
    # gets there, and the fast route has no test more. The argument is `linkValI` of the compound's cell, into the
    # first variable's slot (`_slot_link_loc!`).
    @label arg3_fast
    a3_k, a3_w, a3_p = _deref_loc(ld, -a3_term)     # deRef(aterm)
    if a3_k == DU_WORD && _is_gcompound(a3_w) && truePrologFlag(ld, PLFLAG_VMI_BUILTIN)   # isTerm(*aterm)
        a3_q = valPtr(a3_w)
        a3_arity = arityFunctor(ld.functors, ld.gstack[a3_q])        # arityTerm(*aterm)
        if a3_ai > 0 && a3_ai <= a3_arity
            _slot_link_loc!(ld, a3_arg, _deref_loc(ld, a3_q + a3_ai))   # *aarg = linkValI(argTermP(*aterm, ai-1))
            @goto next_instruction
        end
    end
    a3_k == DU_CELL && a3_p < 0 && globaliseVar!(ld, a3_term)   # if ( isVar(*aterm) ) globaliseVar(aterm): the slow route
    @goto arg3_slow

    # PORT: pl-vmi.c arg3_slow
    # DIVERGES: a helper label; the new frame is the record pushed at `lTop`, as `debug_equals2`'s. The
    # index is the slot's word (`*aidx`) when there is a variable, else `consInt(ai)`;
    # `globaliseFirstVar(aarg)` is a fresh cell variable referenced from the slot (`_slot_new_var!`).
    @label arg3_slow
    _slot_new_var!(ld, a3_arg)                      # globaliseFirstVar(aarg)
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)
    if a3_idx != 0
        _slot_copy!(ld, ARGP.pos + 1, a3_idx)       # *ARGP++ = *aidx
    else
        ld.slots[ARGP.pos + 1] = consInt(a3_ai)     # *ARGP++ = consInt(ai)
    end
    ARGP = _argp_add(ARGP, 1)
    _slot_copy!(ld, ARGP.pos + 1, a3_term)          # *ARGP++ = *aterm
    ARGP = _argp_add(ARGP, 1)
    _slot_copy!(ld, ARGP.pos + 1, a3_arg)           # *ARGP++ = *aarg
    ARGP = _argp_add(ARGP, 1)
    NFR = pushFrame!(ld, ld.lTop)                   # NFR = lTop
    DEF = gd.procedures_arg3.definition             # DEF = GD->procedures.arg3->definition
    setNextFrameFlags(ld.frames[NFR], ld.frames[FR])
    @goto normal_call

    # PORT: pl-vmi.c B_ARG_VF
    # DIVERGES: the slot of the index
    # variable is handed on whether or not it holds a tagged integer (upstream hands its dereferenced
    # cell: the same word).
    @label B_ARG_VF
    @ENSURE_GLOBAL_SPACE(3, :B_ARG_VF)                         # (L1f f2)
    a3_idx = varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1        # aidx0
    a3_term = varFrameP(ld.frames[FR].base, Int(PCc[PC + 1])) + 1   # aterm
    a3_arg = varFrameP(ld.frames[FR].base, Int(PCc[PC + 2])) + 1    # aarg
    PC += 3
    isVar(ld.slots[a3_idx]) && globaliseVar!(ld, a3_idx)        # if ( isVar(*aidx0) ) globaliseVar(aidx0)
    isVar(ld.slots[a3_term]) && globaliseVar!(ld, a3_term)      # if ( isVar(*aterm) ) globaliseVar(aterm)
    a3_ik, a3_iw, _ = _deref_loc(ld, -a3_idx)       # deRef2(aidx0, aidx)
    if a3_ik == DU_VALUE && isTaggedIntW(a3_iw)     # isTaggedInt(*aidx)
        a3_ai = Int64(valInt(a3_iw))
        @goto arg3_fast
    end
    a3_ai = Int64(0)
    @goto arg3_slow

    # ── continuations and engines (pl-vmi.c), compiled since LB4 b2 ───────────────────────────────
    # The clauses of reset/3, '$tbl_reset'/6, shift/1, shift_for_copy/1, call_continuation/1 and
    # '$engine_yield'/2 compile to these instructions as upstream's (LB4 b2, audit D-0363 item 2), so
    # listing, decompile and clause shape are swipl's; CONT1 runs them (C2, C4, C5, C6). The tabled
    # branches of I_RESET / I_EXITRESET run since TB2c; the engine branch of I_YIELD since S13YLD (below).
    # PORT: pl-vmi.c I_YIELD
    # (pl-vmi.c:2410-2449 at the pin 18168e629eab; the refusal of a query opened without `PL_Q_ALLOW_YIELD` CONT1 C6, the engine's
    # branch S13YLD) The next `PL_next_solution` goes on after the instruction (the head of this function).
    # DIVERGES: after an
    # error the registers are loaded again, which only clears `registers.fr`.
    @label I_YIELD
    ts_st = _vmi_i_yield!(gd, ld, QID, FR, ARGP, PCc, PCl, PC, DEF)   # the body (S13LOOP2: outlined)
    ts_st != _CS_NO_CODE && return ts_st            # SOLUTION_RETURN((int)code)
    @LOAD_REGISTERS(QID)
    @goto b_throw                                   # THROW_EXCEPTION

    # PORT: pl-vmi.c I_RESET
    # (pl-vmi.c:5760-5804 at the pin; CONT1 C2, the `dtbl_reset6` branch pl-vmi.c:5768-5798, TB2c)
    # DIVERGES: the goal goes to `argFrameP(lTop, 0)` as a value (`_slot_link!`, `linkValI`), as
    # `I_CATCH`'s. In the `dtbl_reset6` branch (`'$tbl_reset'/6` resuming a tabled goal) the list is the
    # DEREFERENCED location of `call_continuation/1`'s argument (`pushWordAsTermRef`, as `I_CALLCONT`'s); the
    # frame of the meta-call is the record pushed at `lTop` (upstream's cast `NFR = lTop`), its argument set first.
    @label I_RESET
    ts_st = _vmi_i_reset!(gd, ld, QID, FR, ARGP, PCc, PCl, PC)   # the body (S13LOOP2: outlined)
    ts_st != _CS_MCALL && @goto c_status            # I_CALL1, the continuation's code, or THROW_EXCEPTION
    @LOAD_REGISTERS(QID)
    NFR = pushFrame!(ld, ld.lTop)                   # NFR = lTop
    DEF = gd.procedures_call_continuation1.definition   # DEF = PROCEDURE_call_continuation1->definition
    mc_mi = MODULE_system(gd).index
    @goto mcall_cont                                # VMH_GOTO(mcall_cont, MODULE_system)

    # PORT: pl-vmi.c I_EXITRESET
    # (pl-vmi.c:5807-5839 at the pin; CONT1 C2, the `dtbl_reset6` branch pl-vmi.c:5812-5826, TB2c: `tbl_reset_add_answer`, pl-tabling.c:4934)
    # DIVERGES: `ENSURE_GLOBAL_SPACE(0)` has nothing to make room for: `bindConst` of a small integer
    # only trails. `tbl_reset_add_answer` takes the frame's index (src/pl-tabling.jl).
    @label I_EXITRESET
    ts_st = _vmi_i_exitreset!(gd, ld, QID, FR, ARGP, PCc, PCl, PC)   # the body (S13LOOP2: outlined)
    @goto c_status                                  # NEXT_INSTRUCTION, BODY_FAILED, or THROW_EXCEPTION

    # PORT: pl-vmi.c I_CALLCONT
    # (pl-vmi.c:5839-5862 at the pin; CONT1 C5)
    # DIVERGES: the continuation is the DEREFERENCED location of the variable (`pushWordAsTermRef`, as
    # `I_SHIFT`'s ball); the `call(Goal)` shortcut stores the goal's argument in the slot `I_CALL1`
    # reads it from (`argFrameP(lTop, 0)`, upstream's `*ARGP++`). The pushed frame is the record
    # `push_continuation` makes at `lTop` (src/pl-cont.jl).
    @label I_CALLCONT
    ts_st = _vmi_i_callcont!(gd, ld, QID, FR, ARGP, PCc, PCl, PC)   # the body (S13LOOP2: outlined)
    @goto c_status                                  # I_CALL1, the continuation's code, or THROW_EXCEPTION

    # PORT: pl-vmi.c I_SHIFT
    # (pl-vmi.c:5874-5877 at the pin; CONT1 C4)
    @label I_SHIFT
    sh_copy = false                                 # VMH_GOTO(shift_common, false)
    @goto shift_common

    # PORT: pl-vmi.c shift_common
    # (pl-vmi.c:5879-5906 at the pin; CONT1 C4)
    # DIVERGES (representation only): upstream's `shift` trims `lTop` to the parent of `reset/3`
    # (pl-cont.c:403-413: `lTop = (LocalFrame)(LD->choicepoints+1)` at :407, or `lTop = (LocalFrame)argFrameP(fr,
    # fr->clause->value.clause->variables)` at :411), and `PL_close_foreign_frame(fid)` (pl-vmi.c:5891) then sets `lTop`
    # back to the foreign frame opened at pl-vmi.c:5889 (pl-wam.c:349, `lTop = (LocalFrame) fr`; the open is
    # pl-wam.c:327, `lTop = (LocalFrame)(fr+1)`), which sits above the trimmed frames: the net `lTop` is the one before `shift`, with the dead
    # frames' words left on the stack. Here the trim (in `shift`, src/pl-cont.jl) DROPS the records of
    # the dead frames above the newest choice point and of the foreign frame, and `lowerLTop!` (inside
    # `PL_close_foreign_frame`) asserts that it only lowers `lTop`; so `lTop` is raised to the foreign
    # frame's position first (a raise, nothing dropped, the dead records stay dead). The net `lTop`
    # is upstream's. The ball is the DEREFERENCED location of the variable (`pushWordAsTermRef`, as
    # `I_EXITRESET`).
    @label shift_common
    ts_st = _vmh_shift_common!(gd, ld, QID, FR, ARGP, PCc, PCl, PC, sh_copy)   # the body (S13LOOP2: outlined)
    @goto c_status                                  # the code after reset/3, or THROW_EXCEPTION

    # PORT: pl-vmi.c I_SHIFTCP
    # (pl-vmi.c:5908-5911 at the pin; CONT1 C4)
    @label I_SHIFTCP
    sh_copy = true                                  # VMH_GOTO(shift_common, true)
    @goto shift_common

    # ── compiled tries (pl-vmi.c:5937-6660 at the pin), TR4 ─────────────────────────────────────────
    # PORT: pl-vmi.c S_TRIE_GEN
    # (pl-vmi.c:5937-5980 at the pin.) The supervisor of `trie_gen_compiled/2,3`: the first argument is a trie, the clause
    # reference of its compiled clause, or `fail`; compile the trie once (`compile_trie`) and run its clause in this frame.
    # DIVERGES: the argument's atom word is read with `_deref_loc`; `clause_clref` returns the clause, so a trie's reference is
    # the one of the word read (`_trie_clause_cref`) and a clause reference argument runs from a reference of its own, as the
    # meta-call's clause does (`I_CALLN`); `lTop` is raised past the arguments (`setLTop!`) before `compile_trie` opens its foreign frame, where upstream sets
    # `lTop = (LocalFrame)ARGP` and `LD->query->next_environment` (GC's); `gen_call` is no atomic addition, nor is upstream's (`TRIE_STAT_INC`: a relaxed load and a relaxed store). A 0 from
    # `compile_trie` (`assertDefinition!` refused the clause and raised its error) throws. `tbl_single_answer` (pl-tabling.c:6270,
    # TB3) is 0 until an IDG node exists (TB6); the single answer is unified by `trie_gen_single` below.
    @label S_TRIE_GEN
    ts_st = _vmi_s_trie_gen!(gd, ld, QID, FR, ARGP, PCc, PCl, PC, DEF)   # the body (S13LOOP2: outlined)
    @goto c_status                                  # TRUST_CLAUSE, exit_checking_wakeup, FRAME_FAILED, or THROW_EXCEPTION

    # PORT: pl-vmi.c T_TRIE_GEN2
    # (pl-vmi.c:6134-6164 at the pin.) The first instruction of a compiled trie of `trie_gen_compiled/2`: the state words, the
    # variables, and the `+(Key)` term the instructions fill, unified with the key argument.
    # DIVERGES: the state words live in four global cells the slots reference (`_trie_state_cell`); the variables are frame slots
    # (`_trie_var_slot`), unbound as upstream's.
    @label T_TRIE_GEN2
    tg_base = ld.frames[FR].base
    ld.slots[argFrameP(tg_base, 2) + 1] = word(0)  # setVar(argFrame(FR, 2))
    tg_ar = 1
    @goto t_trie_gen

    # PORT: pl-vmi.c T_TRIE_GEN3
    # (pl-vmi.c:6167-6199 at the pin.) As T_TRIE_GEN2 with `+(Key, Value)`, unified with the key and the value arguments.
    @label T_TRIE_GEN3
    tg_base = ld.frames[FR].base
    tg_ar = 2
    @goto t_trie_gen

    # ORIGINAL (TR4): the body T_TRIE_GEN2 and T_TRIE_GEN3 share (upstream repeats it), for `+/tg_ar`.
    @label t_trie_gen
    ts_st = _vmi_t_trie_gen!(ld, QID, FR, ARGP, PCc, PCl, PC, tg_base, tg_ar, nil_w)  # the body (T27: outlined)
    @goto t_status

    # PORT: pl-vmi.c T_VALUE
    # (pl-vmi.c:6202-6208 at the pin.) Go to the value argument of `+(Key, Value)`.
    @label T_VALUE
    _trie_unwind_argp!(ld, FR)                      # UnwindTrieArgP()
    ld.gstack[_trie_state_cell(ld, FR, 1)] = consInt(2)    # *TrieOffset = consInt(2)
    @goto next_instruction

    # PORT: pl-vmi.c T_DELAY
    # (pl-vmi.c:6225-6249 at the pin.) Push the condition of a conditional answer onto the delay list.
    # DIVERGES: the body after `UnwindTrieArgP()` is `t_delay!` (src/pl-tabling.jl), split from the run loop as the other VM bodies
    # are; the operand is `trie_node_handle(tr, nid)` (0: upstream's NULL node); the FLI allocates as it goes, so there is no
    # ENSURE_STACK_SPACE here.
    @label T_DELAY
    _trie_unwind_argp!(ld, FR)                      # UnwindTrieArgP()
    t_delay!(ld, FR, Int(PCc[PC]))                  # answer = code2ptr(trie_node*, *PC++), then the body
    PC += 1
    @goto next_instruction

    # PORT: pl-vmi.c T_TRY_FUNCTOR
    @label T_TRY_FUNCTOR
    tt_skip = Int(PCc[PC])                          # intptr_t skip = *PC++
    PC += 1
    ts_st = _vmi_t_try!(ld, QID, FR, ARGP, PCc, PCl, PC, tt_skip)  # ENSURE_LOCAL_SPACE(SIZEOF_CHOICE); TRIE_TRY
    ts_st == _TS_NEXT || @goto t_status
    @goto T_FUNCTOR

    # PORT: pl-vmi.c T_FUNCTOR
    # (pl-vmi.c:6254-6304 at the pin.) An unbound current location gets a compound of the operand's functor with fresh arguments,
    # pushed as the current term; a compound with that functor is pushed as it is; anything else fails the clause.
    # DIVERGES: the operand is the functor WORD (as upstream's); `deRef2` is `_deref_loc`, `canBind` its unbound and attributed
    # kinds; the compound's cells from `allocGlobalCells!` before `TriePushArgP`'s, as upstream lays them out.
    @label T_FUNCTOR
    tf_f = word(PCc[PC])                            # functor_t f = (functor_t) *PC++
    PC += 1
    ts_st = _vmi_t_functor!(ld, QID, FR, ARGP, PCc, PCl, PC, tf_f)   # the body (T27: outlined)
    @goto t_status

    # PORT: pl-vmi.c T_POP
    # (pl-vmi.c:6307-6314 at the pin.)
    @label T_POP
    _trie_save_state!(ld, FR)                       # TrieSaveState()
    _trie_pop_argp!(ld, FR)                         # TriePopArgP()
    _trie_next_arg!(ld, FR)                         # TrieNextArg()
    @goto next_instruction

    # PORT: pl-vmi.c T_POPN
    # (pl-vmi.c:6317-6334 at the pin.)
    @label T_POPN
    tpn_n = Int(PCc[PC])                            # intptr_t n = (intptr_t)*PC++
    PC += 1
    _vmi_t_popn!(ld, FR, tpn_n)                     # the body (T27: outlined)
    @goto next_instruction

    # PORT: pl-vmi.c T_TRY_VAR
    @label T_TRY_VAR
    tt_skip = Int(PCc[PC])                          # intptr_t skip = *PC++
    PC += 1
    ts_st = _vmi_t_try!(ld, QID, FR, ARGP, PCc, PCl, PC, tt_skip)  # ENSURE_LOCAL_SPACE(SIZEOF_CHOICE); TRIE_TRY
    ts_st == _TS_NEXT || @goto t_status
    @goto T_VAR

    # PORT: pl-vmi.c T_VAR
    # (pl-vmi.c:6342-6380 at the pin.) The first occurrence of a variable takes the current location; a later one unifies with it.
    # DIVERGES: the variable is a slot, so its location is negative (`_trie_var_slot`); `Trail(vp, linkValI(TrieCurrentP))` is `_bind_const!` of the
    # word `_link_val_loc!` gives the dereferenced location (a reference to an unbound cell, else its value word).
    @label T_VAR
    tv_n = Int(PCc[PC])                             # intptr_t offset = (intptr_t)*PC++
    PC += 1
    ts_st = _vmi_t_var!(ld, QID, FR, ARGP, PCc, PCl, PC, tv_n)   # the body (T27: outlined)
    @goto t_status

    # PORT: pl-vmi.c T_TRY_ATTVARA
    @label T_TRY_ATTVARA
    tt_skip = Int(PCc[PC])                          # intptr_t skip = *PC++
    PC += 1
    ts_st = _vmi_t_try!(ld, QID, FR, ARGP, PCc, PCl, PC, tt_skip)  # ENSURE_LOCAL_SPACE(SIZEOF_CHOICE); TRIE_TRY
    ts_st == _TS_NEXT || @goto t_status
    @goto T_ATTVARA

    # PORT: pl-vmi.c T_ATTVARA
    # (pl-vmi.c:6394-6448 at the pin.) The first occurrence of an attributed variable: a new attributed variable and the tuple
    # `att(Target, AttVar, Atts)`, pushed as the current term so the attributes are built into its third argument; a later
    # occurrence binds or unifies the current location with it.
    # DIVERGES: positions; the six cells from `allocGlobalCells!` (`gTop += 6`) before they are written; `consAttVar(&gp[5])` is
    # `consPtr(gp+5, TAG_ATTVAR|STG_GLOBAL)`; `linkValI` is `_link_val_loc!`; `Trail(p, w)` on a global cell is `_bind_const!`.
    @label T_ATTVARA
    ta_n = Int(PCc[PC])                             # intptr_t offset = (intptr_t)*PC++
    PC += 1
    ts_st = _vmi_t_attvara!(ld, QID, FR, ARGP, PCc, PCl, PC, ta_n)   # the body (T27: outlined)
    @goto t_status

    # PORT: pl-vmi.c t_attvarz
    # (pl-vmi.c:6451-6479 at the pin.) The end of an attributed variable's attributes: in read mode the target location is bound
    # to the attributed variable — assigned for a table's trie (`istable`), else bound with its wakeup (`assignAttVar`).
    # DIVERGES: a helper label, its argument `tz_table`; `deRef2` is `_deref_loc` (its position).
    @label t_attvarz
    tz_n = Int(PCc[PC])                             # intptr_t offset = (intptr_t)*PC++
    PC += 1
    ts_st = _vmi_t_attvarz!(ld, FR, tz_n, tz_table) # the body (T27: outlined)
    @goto t_status

    # PORT: pl-vmi.c T_TRY_ATTVARZ
    @label T_TRY_ATTVARZ
    tt_skip = Int(PCc[PC])                          # intptr_t skip = *PC++
    PC += 1
    ts_st = _vmi_t_try!(ld, QID, FR, ARGP, PCc, PCl, PC, tt_skip)  # ENSURE_LOCAL_SPACE(SIZEOF_CHOICE); TRIE_TRY
    ts_st == _TS_NEXT || @goto t_status
    @goto T_ATTVARZ

    # PORT: pl-vmi.c T_ATTVARZ
    @label T_ATTVARZ
    tz_table = false                                # VMH_GOTO(t_attvarz, false)
    @goto t_attvarz

    # PORT: pl-vmi.c T_TRY_ATTVARZT
    @label T_TRY_ATTVARZT
    tt_skip = Int(PCc[PC])                          # intptr_t skip = *PC++
    PC += 1
    ts_st = _vmi_t_try!(ld, QID, FR, ARGP, PCc, PCl, PC, tt_skip)  # ENSURE_LOCAL_SPACE(SIZEOF_CHOICE); TRIE_TRY
    ts_st == _TS_NEXT || @goto t_status
    @goto T_ATTVARZT

    # PORT: pl-vmi.c T_ATTVARZT
    @label T_ATTVARZT
    tz_table = true                                 # VMH_GOTO(t_attvarz, true)
    @goto t_attvarz

    # PORT: pl-vmi.c T_TRY_FLOAT
    @label T_TRY_FLOAT
    tt_skip = Int(PCc[PC])                          # intptr_t skip = *PC++
    PC += 1
    ts_st = _vmi_t_try!(ld, QID, FR, ARGP, PCc, PCl, PC, tt_skip)  # ENSURE_LOCAL_SPACE(SIZEOF_CHOICE); TRIE_TRY
    ts_st == _TS_NEXT || @goto t_status
    @goto T_FLOAT

    # PORT: pl-vmi.c T_FLOAT
    # (pl-vmi.c:6509-6549 at the pin.) Bind an unbound current location to the float, or compare a float with it.
    # DIVERGES: the operand is one word, the literal's index (as `H_FLOAT`'s), where upstream inlines the double; binding and
    # comparison by `_unify_const_loc` (`gnd_equal` is the bitwise comparison upstream makes).
    @label T_FLOAT
    ts_st = _vmi_t_float!(ld, FR, PCc, PCl, PC)   # the body (T27: outlined)
    ts_st == _TS_NEXT && (PC += 1)                  # the operand
    @goto t_status

    # PORT: pl-vmi.c T_TRY_MPZ
    @label T_TRY_MPZ
    tt_skip = Int(PCc[PC])                          # intptr_t skip = *PC++
    PC += 1
    ts_st = _vmi_t_try!(ld, QID, FR, ARGP, PCc, PCl, PC, tt_skip)  # ENSURE_LOCAL_SPACE(SIZEOF_CHOICE); TRIE_TRY
    ts_st == _TS_NEXT || @goto t_status
    @goto T_MPZ

    # PORT: pl-vmi.c T_MPZ
    @label T_MPZ
    @goto T_STRING                                  # SEPARATE_VMI1; VMI_GOTO(T_STRING)

    # PORT: pl-vmi.c T_TRY_STRING
    @label T_TRY_STRING
    tt_skip = Int(PCc[PC])                          # intptr_t skip = *PC++
    PC += 1
    ts_st = _vmi_t_try!(ld, QID, FR, ARGP, PCc, PCl, PC, tt_skip)  # ENSURE_LOCAL_SPACE(SIZEOF_CHOICE); TRIE_TRY
    ts_st == _TS_NEXT || @goto t_status
    @goto T_STRING

    # PORT: pl-vmi.c T_STRING
    # (pl-vmi.c:6568-6592 at the pin.) Bind an unbound current location to the indirect, or compare an indirect with it.
    # DIVERGES: as `T_FLOAT`: one operand word, the literal's index; `gnd_equal` compares kind and bits, as
    # `VM_equalIndirectFromCode` compares the header and the data.
    @label T_STRING
    ts_st = _vmi_t_string!(ld, FR, PCc, PCl, PC)   # the body (T27: outlined)
    ts_st == _TS_NEXT && (PC += 1)                  # the operand
    @goto t_status

    # PORT: pl-vmi.c T_TRY_ATOM
    @label T_TRY_ATOM
    tt_skip = Int(PCc[PC])                          # intptr_t skip = *PC++
    PC += 1
    ts_st = _vmi_t_try!(ld, QID, FR, ARGP, PCc, PCl, PC, tt_skip)  # ENSURE_LOCAL_SPACE(SIZEOF_CHOICE); TRIE_TRY
    ts_st == _TS_NEXT || @goto t_status
    @goto T_ATOM

    # PORT: pl-vmi.c T_ATOM
    # DIVERGES: the operand is the atom WORD (as upstream's) in a compiled trie, the packed literal operand in a clause of
    # `'\$vm_assert'/3` or of a state file (`_trie_const_word`).
    @label T_ATOM
    tk_c = _trie_const_word(ld, PCc[PC], PCl)       # atom_t c = code2atom(*PC++)
    PC += 1
    pushVolatileAtom(ld, tk_c)
    @goto t_const                                   # VMH_GOTO(t_const, c)

    # PORT: pl-vmi.c T_TRY_PTRINT
    @label T_TRY_PTRINT
    @goto T_TRY_SMALLINT

    # PORT: pl-vmi.c T_PTRINT
    # the operand is the tagged word `consPtrInt(i)`, matched as T_SMALLINT's.
    @label T_PTRINT
    @goto T_SMALLINT

    # PORT: pl-vmi.c T_TRY_SMALLINT
    @label T_TRY_SMALLINT
    tt_skip = Int(PCc[PC])                          # intptr_t skip = *PC++
    PC += 1
    ts_st = _vmi_t_try!(ld, QID, FR, ARGP, PCc, PCl, PC, tt_skip)  # ENSURE_LOCAL_SPACE(SIZEOF_CHOICE); TRIE_TRY
    ts_st == _TS_NEXT || @goto t_status
    @goto T_SMALLINT

    # PORT: pl-vmi.c T_SMALLINT
    # DIVERGES: the operand IS the tagged word (`consInt`), as `H_SMALLINT`'s.
    @label T_SMALLINT
    tk_c = word(PCc[PC])                            # consInt((scode)*PC++)
    PC += 1
    @goto t_const                                   # VMH_GOTO(t_const, consInt(i))

    # PORT: pl-vmi.c T_TRY_SMALLINTW
    @label T_TRY_SMALLINTW
    tt_skip = Int(PCc[PC])                          # intptr_t skip = *PC++
    PC += 1
    ts_st = _vmi_t_try!(ld, QID, FR, ARGP, PCc, PCl, PC, tt_skip)  # ENSURE_LOCAL_SPACE(SIZEOF_CHOICE); TRIE_TRY
    ts_st == _TS_NEXT || @goto t_status
    @goto T_SMALLINTW

    # PORT: pl-vmi.c T_SMALLINTW
    # (pl-vmi.c:6622-6638 at the pin 18168e629eab; S13DIVWAM) The operand is the integer itself in its own words, one here.
    @label T_SMALLINTW
    tk_c = consInt(reinterpret(Int, PCc[PC]))       # PC = code_get_word(PC, &w); consInt((sword)w)
    PC += 1
    @goto t_const                                   # VMH_GOTO(t_const, consInt((sword)w))

    # PORT: pl-vmi.c t_const
    # (pl-vmi.c:6640-6654 at the pin.) The current location equal to the constant word, or bound to it.
    # DIVERGES: a helper label, its argument `tk_c`; `deRef2` is `_deref_loc`, `canBind` its unbound and attributed kinds; the
    # comparison is on the words (`*k == c`), as `unify_key`'s for an atom or small integer key.
    @label t_const
    ts_st = _vmi_t_const!(ld, FR, tk_c)             # the body (T27: outlined)
    @goto t_status

    # PORT: pl-vmi.c T_CHECKWAKEUP
    # (pl-vmi.c:6657-6662 at the pin.) `CHECK_WAKEUP` before the clause's exit.
    @label T_CHECKWAKEUP
    ((@atomic :monotonic ld.alerted) & ALERT_WAKEUP) != 0 && @goto check_wakeup   # CHECK_WAKEUP
    @goto next_instruction

    # ORIGINAL (T27): the exit an outlined T_* body took (`_TS_*`, see `_vmi_t_try!`), to the label upstream's macro names.
    @label t_status
    ts_st == _TS_UNIFY_BACKTRACK && @goto unify_backtrack      # CLAUSE_FAILED
    ts_st == _TS_THROW && @goto b_throw                        # THROW_EXCEPTION
    @goto next_instruction

    # ORIGINAL (S13LOOP): the exit an outlined cold body took (`_CS_*`): its registers are in the query record.
    @label c_status
    @LOAD_REGISTERS(QID)
    ts_st == _CS_THROW && @goto b_throw                        # THROW_EXCEPTION
    ts_st == _CS_BACKTRACK && @goto deep_backtrack             # FRAME_FAILED
    ts_st == _CS_CALL1 && @goto I_CALL1                        # VMI_GOTO(I_CALL1)
    if ts_st == _CS_DEPART                                     # VMH_GOTO(depart_or_retry_continue)
        DEF = ld.frames[FR].predicate::Definition{T}
        @goto depart_or_retry_continue
    end
    ts_st == _CS_BODY_FAILED && @goto shallow_backtrack        # BODY_FAILED
    if ts_st == _CS_TRUST                                      # TRUST_CLAUSE(cref)
        tc_cref = ld.frames[FR].clause::ClauseRef{T}
        @goto TRUST_CLAUSE
    end
    ts_st == _CS_EXIT && @goto exit_checking_wakeup            # VMH_GOTO(exit_checking_wakeup)
    if ts_st == _CS_RESUME                                     # DEF = FR->predicate; NEXT_INSTRUCTION
        DEF = ld.frames[FR].predicate::Definition{T}
    end
    @goto next_instruction

    # ── single sided unification (pl-vmi.c), SSU2 ─────────────────────────────────────────────────
    # An SSU clause (`Head => Body`, `Head ?=> Body`) starts with `I_CHP`, so a choice point of its
    # frame is marked before the head runs; the head unifies as any head does, and `I_SSU_*` after it
    # fail the clause when the trail grew — a cell of the goal, older than the mark, was bound (design
    # D1: upstream's mechanism, no one-sided matcher).
    # PORT: pl-vmi.c I_CHP
    # DIVERGES: the choice point's frame is an index (`BFR` is never 0 here: the query's `CHP_TOP`).
    @label I_CHP
    if ld.choices[ld.BFR].frame != FR               # if ( BFR->frame != FR )
        newChoice(ld, CHP_DEBUG, FR)
    end
    @goto next_instruction

    # PORT: pl-vmi.c I_SSU_CHOICE
    # DIVERGES: `tTop > BFR->mark.trailtop` on the trail's LENGTH (a mark's `trailtop` is the length
    # then: `Mark`, src/pl-inline.jl).
    @label I_SSU_CHOICE
    if length(ld.trail) > ld.choices[ld.BFR].mark.trailtop     # tTop > BFR->mark.trailtop
        @goto unify_backtrack                       # CLAUSE_FAILED
    end
    @goto I_ENTER                                   # VMI_GOTO(I_ENTER)

    # PORT: pl-vmi.c I_SSU_COMMIT
    # DIVERGES: the trail test as `I_SSU_CHOICE`'s. The pop of the frame's choice point (`lTop =
    # (LocalFrame)BFR; BFR = BFR->parent`) lowers `lTop` with `lowerLTop!`, which drops its record
    # (decision 3); no record lies above it — head unification makes no frame and no choice point
    # (asserted, design H3). With the
    # debugger on the choice point stays, as a `CHP_DEBUG` one (S13TRC1).
    @label I_SSU_COMMIT
    if length(ld.trail) > ld.choices[ld.BFR].mark.trailtop     # tTop > BFR->mark.trailtop
        @goto unify_backtrack                       # CLAUSE_FAILED
    end
    ld.frames[FR].flags &= ~FR_SSU_DET              # clearLocal(FR, FR_SSU_DET)
    ssc_ch = ld.BFR
    if !ld.debugstatus_debugging                    # if ( !debugstatus.debugging )
        ssc_base = ld.choices[ssc_ch].base
        @assert _no_record_above(ld, ssc_base) "I_SSU_COMMIT: a record above the frame's choice point"
        DiscardMark(ld, ld.choices[ssc_ch].mark)    # DiscardMark(BFR->mark)
        ld.BFR = ld.choices[ssc_ch].parent          # BFR = BFR->parent
        lowerLTop!(ld, ssc_base)                    # lTop = (LocalFrame)BFR
    else
        ld.choices[ssc_ch].type = CHP_DEBUG         # BFR->type = CHP_DEBUG
    end
    @goto I_ENTER                                   # VMI_GOTO(I_ENTER)

    # ── calls (pl-vmi.c) ──────────────────────────────────────────────────────────────────────────
    # PORT: pl-vmi.c I_ENTER
    # DIVERGES: the `LD->alerted` test (since AV3) reads the field, which carries the signal and wakeup bits (G1-C) and the two limit bits (P3:
    # the limits are handled in `depart_alerted`; `i_enter_alerted` tests the wakeup bit only).
    @label I_ENTER
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)
    (@atomic :monotonic ld.alerted) != 0 && @goto i_enter_alerted   # if ( unlikely(LD->alerted) )
    @goto next_instruction

    # PORT: pl-vmi.c i_enter_alerted
    # DIVERGES: the argument of `VMH_GOTO(debug_unify_continue, action)` is the local `dbg_action`, as for every `debug_*_continue`.
    @label i_enter_alerted
    Coverage(gd, ld, FR, UNIFY_PORT)                # Coverage(FR, UNIFY_PORT) (COV1)
    if ld.debugstatus_debugging                     # if ( debugstatus.debugging )
        @SAVE_REGISTERS(QID)
        clearUninitialisedVarsFrame(ld, FR, PCc, PC)
        dbg_action = tracePort(ld, FR, ld.BFR, UNIFY_PORT, Code{T}(PCc, PCl, PC))
        @LOAD_REGISTERS(QID)
        @goto debug_unify_continue
    end
    ((@atomic :monotonic ld.alerted) & ALERT_WAKEUP) != 0 && @goto check_wakeup   # CHECK_WAKEUP
    @goto next_instruction

    # PORT: pl-vmi.c I_CONTEXT
    # (pl-vmi.c:1835-1843 at the pin; MOD3a: after `I_ENTER` of a clause compiled with `P_MFCONTEXT`)
    #     Module m = code2ptr(Module, *PC++);
    #     if ( isoff(DEF, P_TRANSPARENT) )
    #       setContextModule(FR, m);
    # DIVERGES: the operand is the module's index (`CA1_MODULE`, src/pl-vmi.jl).
    @label I_CONTEXT
    ict_m = Int(PCc[PC])                            # Module m = code2ptr(Module, *PC++)
    PC += 1
    if (DEF.flags & P_TRANSPARENT) == 0             # isoff(DEF, P_TRANSPARENT)
        setContextModule!(ld.frames[FR], ict_m)     # setContextModule(FR, m)
    end
    @goto next_instruction

    # PORT: pl-vmi.c I_CALL
    # DIVERGES: the operand indexes the running clause's procedure table, read through `CL`
    # (`_call_procedure`; since V1, user 2026-10-05). The new frame is the record pushed at `lTop`,
    # upstream's cast `NFR = lTop`.
    @label I_CALL
    ic_proc = _call_procedure(ld, FR, PCc[PC])
    PC += 1
    NFR = pushFrame!(ld, ld.lTop)                   # LocalFrame nfr = lTop
    ic_f = ld.frames[NFR]
    setNextFrameFlags(ic_f, ld.frames[FR])
    DEF = ic_proc.definition
    open_call_frame(ic_f, FR, DEF, Code{T}(PCc, PCl, PC))       # (SYNC: 11.1.0 af9e2e7e: opened here, not by normal_call)
    FR = NFR
    ld.environment_frame = FR                       # open the frame
    _assert_frame_above_choice(ld, ic_f.base, :I_CALL)          # (L1e e1 assertion)

    if !hasLocalSpace(ld, LOCAL_MARGIN)
        @goto normal_call_grow
    end
    @goto depart_or_retry_continue

    # PORT: pl-vmi.c normal_call
    # DIVERGES: the new frame stays ABOVE `lTop` (vmi:1887) until its supervisor raises `lTop`; one
    # whose call fails first is dropped where `deep_backtrack` leaves it (`_drop_unfilled_frame!`).
    @label normal_call
    nc_f = ld.frames[NFR]
    open_call_frame(nc_f, FR, DEF, Code{T}(PCc, PCl, PC))       # (SYNC: 11.1.0 af9e2e7e)
    FR = NFR
    ld.environment_frame = FR                       # open the frame
    _assert_frame_above_choice(ld, nc_f.base, :normal_call)     # (L1e e1 assertion)

    if !hasLocalSpace(ld, LOCAL_MARGIN)
        @goto normal_call_grow
    end
    @goto depart_or_retry_continue

    # PORT: pl-vmi.c normal_call_grow
    @label normal_call_grow
    setLTop!(ld, argFrameP(ld.frames[FR].base, DEF.arity))
    @SAVE_REGISTERS(QID)
    ncg_rc = growLocalSpace(ld, LOCAL_MARGIN, ALLOW_SHIFT)
    @LOAD_REGISTERS(QID)
    if ncg_rc != BOOLEX_TRUE
        raiseStackOverflow(ld, ncg_rc)
        @goto b_throw                               # THROW_EXCEPTION
    end
    @goto depart_or_retry_continue

    # PORT: pl-vmi.c depart_or_retry_continue
    # DIVERGES: the `LD->alerted` test goes to `depart_alerted` for the signal bit (G1-C), the two limit bits (P3), the undo bit (TX1e),
    # the profile bit (VMID1, swipl-devel 18168e629eab) and the coverage bit (COV1) and the debug bit (S13TRC1), not for the wakeup bit.
    # Upstream's order inside `depart_alerted` is kept:
    # the autoloader's early exit, the pending signals (`is_signalled`, a SAFE POINT of the stack collector), the scheduled undo goals
    # (`run_undo_hooks`; an exception it leaves is thrown), then the depth limit, then the inference limit.
    @label depart_or_retry_continue
    # ORIGINAL (L1f f2, audit D-0029 D1 (a), D-0032; G1-D4): a catch-all once per call and per retried clause, with no
    # counterpart at pl-vmi.c:1922-1940 (18168e62: `setGenerationFrame`, `inferences++`, the `LD->alerted` test), here where
    # every call meets (normal_call, I_DEPART's and L_NOLCO's frame reuse, the query's first call; a last call never passes
    # normal_call: row tcopy_nop), for the cells no check covers: the built-ins that lay out cells through
    # `allocGlobalCells!` directly (C_VAR, C_VAR_N and B_VOID make no global cell, S13LVTR). The H_/B_
    # instructions that lay out terms check as upstream's
    # (`@ENSURE_GLOBAL_SPACE`). It stands in for upstream's per-instruction `hasGlobalSpace(0)` + GROW_STACK_SPACE (pl-vmi.c:510
    # h_const, :4274 a_is) and pl-fli.c:338's `hasGlobalSpace(1)` + `makeMoreStackSpace(GLOBAL_OVERFLOW, ALLOW_GC)`.
    # (1) The global stack, upstream's model (G1-D4): past the modelled size (`hasStackSpace`, src/pl-alloc.jl) the stack grows
    # (`ensureGlobalSpace(ld, 0)`, flags 0: the registers are live here, no collection; while an exception is processed it
    # releases the spare first, and `grow_stacks!` raises the limit, as upstream's) or the overflow is raised and thrown.
    # DIVERGES (2) KERNEL-ONLY, kept beside (1) (Opus word, G1-D4): the ONE limit over the three stacks (`_stacks_in_use`), for
    # the TRAIL: it grows on demand outside `grow_stacks!` (`_growTrail!`, src/pl-inline.jl), so its growth meets no limit
    # anywhere else (upstream's trail overflows in `grow_stacks`' limit arm). The local stack's growth (`growLocalSpace`) and
    # the global stack's (1) pass that arm already. Near the limit (2) can fire slightly before upstream would (the modelled
    # sizes round to 4096 bytes and leave `STACK_NALLOC_SLACK` above `stacks_limit`); upstream's `minav = limit/4` refusal
    # usually comes first. (2) goes when the trail leg (`ensureStackSpace`'s `tcells`, `_growTrail!` through `grow_stacks!`)
    # is ported. No limit while an exception is processed (spare stacks), and none on the sizes a thread starts with
    # (`STACKS_INITIAL`: a thread of `stack_limit(12345)` runs `true`, as swipl's). The sizes are only the quick test: what the
    # stacks need decides (`_stacks_over_limit`), for a caught overflow can leave sizes above the limit. THE OVERSHOOT (audit D-0033): both fire AFTER the
    # fact, so a stack can pass its size by one built-in's layout or one clause's 1-cell allocations before the growth or the
    # error — bounded, not zero (on the divergence list).
    # DIVERGES (3): neither check fires while a stack collection is pending: upstream has no check here, and the collection it
    # asked for (`resumeAfterException`'s `considerGarbageCollect`, after a caught overflow whose frozen ball lies above the
    # dead strings) runs in `depart_alerted` below. The next call checks what is left.
    if !pendingGcSignal(ld, SIG_GC)
        if !hasStackSpace(ld, 0) && !ensureGlobalSpace(ld, 0)  # (1) if ( !hasGlobalSpace(0) ) … GROW_STACK_SPACE
            @goto b_throw                           # THROW_EXCEPTION (ensureGlobalSpace raised GLOBAL_OVERFLOW)
        end
        if _stacks_in_use(ld, 0) > max(ld.stacks_limit, STACKS_INITIAL) &&       # (2)
            !ld.exception_processing && _stacks_over_limit(ld)
            raiseStackOverflow(ld, GLOBAL_OVERFLOW)
            @goto b_throw                           # THROW_EXCEPTION
        end
    end
    setGenerationFrame(gd, ld, FR)
    ld.frames[FR].prof_node = 0                     # FR->prof_node = NULL (O_PROFILE; VMID1)
    dc_inf = ld.statistics.inferences + 1
    ld.statistics.inferences = dc_inf               # LD->statistics.inferences++ (Y1)
    (dc_inf & INFERENCE_SAFEPOINT_MASK) == 0 && inference_safepoint(ld)     # THR-T11: the safepoint cadence (cold arm)
    (
        (@atomic :monotonic ld.alerted) &
        (
            ALERT_SIGNAL | ALERT_PROFILE | ALERT_DEPTHLIMIT | ALERT_INFERENCELIMIT |
            ALERT_UNDO | ALERT_COVERAGE | ALERT_DEBUG
        )
    ) != 0 &&
        @goto depart_alerted   # if ( unlikely(LD->alerted) )
    PCc = DEF.codes
    PCl = gd.no_literals
    PC = 1
    @goto next_instruction

    # PORT: pl-vmi.c depart_alerted
    # (pl-vmi.c:1935-2027 at the pin, the part that is ported: the depth limit and the inference limit; P3)
    #     lTop = (LocalFrame) argFrameP(FR, DEF->functor->arity);
    #     PC = DEF->codes;
    #     ... { size_t depth = levelFrame(FR);
    #           if ( depth > LD->depth_info.reached ) LD->depth_info.reached = depth;
    #           if ( depth > LD->depth_info.limit )
    #           { if ( debugstatus.debugging ) newChoice(CHP_DEBUG, FR);
    #             FRAME_FAILED; } }
    #         if ( LD->statistics.inferences >= LD->inference_limit.limit )
    #         { lTop = (LocalFrame) argFrameP(FR, DEF->functor->arity);
    #           SAVE_REGISTERS(QID); raiseInferenceLimitException(); LOAD_REGISTERS(QID);
    #           if ( exception_term ) THROW_EXCEPTION; }
    #     PC = DEF->codes; NEXT_INSTRUCTION;
    # and, at its start, the autoloader's early exit:
    #     if ( DEF->codes[0] == encode(S_VIRGIN) && !DEF->impl.any.defined && isoff(DEF, PROC_DEFINED) )
    #     { PC = DEF->codes; NEXT_INSTRUCTION; }
    # (pl-vmi.c:1947-2055 at the pin.) G1-C, dispatcher decision 1: the `is_signalled()` arm (a SAFE POINT of the stack collector:
    # `handleSignals` serves a pending `SIG_GC`, pl-setup.c `gc_handler`) is ported, between the autoloader's early exit and the undo goals.
    # DIVERGES: `enterDefinition(DEF)` is `(void)0` (pl-incl.h:1373 at af9e2e7e), so it has no line; `PROCEDURE_catch3` is `gd.procedures_catch3`.
    # Since VMID1 the profiler's call port, `Profile(FR->prof_node = profCall(DEF))` (pl-vmi.c:1995 at swipl-devel 18168e629eab).
    # Since COV1 the call port's `Coverage(FR, CALL_PORT)`, after the profiler's (pl-vmi.c:1996).
    # Since S13TRC1 the debugger's call port (pl-vmi.c:2025-2047), last.
    # `levelFrame(FR)` is the frame's `UInt32` level, compared as `Int`.
    @label depart_alerted
    setLTop!(ld, argFrameP(ld.frames[FR].base, DEF.arity))      # lTop = argFrameP(FR, DEF->functor->arity)
    PCc = DEF.codes
    PCl = gd.no_literals
    PC = 1
    if PCc[1] == S_VIRGIN && !_impl_any_defined(DEF) && (DEF.flags & PROC_DEFINED) == 0
        @goto next_instruction                      # we need the autoloader and get back
    end
    # GC-POINT pl-vmi.c:1958-1984
    #   if ( is_signalled() )
    #   { SAVE_REGISTERS(QID);
    #     DEF = getProcDefinedDefinition(DEF); /* see (*) above */
    #     LOAD_REGISTERS(QID);
    #     if ( FR->predicate != DEF )   /* auto imported/loaded */
    #     { setFramePredicate(FR, DEF);
    #       setGenerationFrame(FR);
    #     }
    #     if ( isoff(DEF, P_SIG_ATOMIC) )
    #     { SAVE_REGISTERS(QID);
    #       handleSignals();
    #       LOAD_REGISTERS(QID);
    #       if ( exception_term )
    #       { CL = NULL;
    #         enterDefinition(DEF);
    #         /* The catch is not yet installed, so we ignore it */
    #         if ( FR->predicate == PROCEDURE_catch3->definition )
    #           setLocal(FR, FR_CAUGHT);
    #         THROW_EXCEPTION;
    #       }
    #     }
    #   }
    if is_signalled(ld)
        @SAVE_REGISTERS(QID)
        DEF = getProcDefinedDefinition(gd, ld, DEF) # see (*) above
        @LOAD_REGISTERS(QID)
        ld.exception_term != 0 && @goto b_throw     # autoloader raised (SYNC 11.0.4: 888c722f7)
        if ld.frames[FR].predicate !== DEF          # auto imported/loaded
            setFramePredicate(ld.frames[FR], DEF)
            setGenerationFrame(gd, ld, FR)
        end
        if (DEF.flags & P_SIG_ATOMIC) == 0          # isoff(DEF, P_SIG_ATOMIC)
            @SAVE_REGISTERS(QID)
            handleSignals(ld)
            @LOAD_REGISTERS(QID)
            if ld.exception_term != 0
                ld.frames[FR].clause = nothing      # CL = NULL
                if ld.frames[FR].predicate === gd.procedures_catch3.definition
                    ld.frames[FR].flags |= FR_CAUGHT    # setLocal(FR, FR_CAUGHT)
                end
                @goto b_throw                       # THROW_EXCEPTION
            end
        end
    end
    if ((@atomic :monotonic ld.alerted) & ALERT_UNDO) != 0 && UNDO_SCHEDULED(ld)   # if ( UNDO_SCHEDULED(LD) ) (TX1e; lTop is set above)
        @SAVE_REGISTERS(QID)
        da_rc = run_undo_hooks(gd, ld)              # rc = run_undo_hooks()
        @LOAD_REGISTERS(QID)
        if !da_rc
            @goto b_throw                           # THROW_EXCEPTION
        end
        setGenerationFrame(gd, ld, FR)              # see the database as the undo left it (SYNC: 11.1.0 af9e2e7e)
    end
    if ld.profile.active != PROF_INACTIVE           # Profile(FR->prof_node = profCall(DEF));
        ld.frames[FR].prof_node = profCall(ld, DEF)
    end
    Coverage(gd, ld, FR, CALL_PORT)                 # Coverage(FR, CALL_PORT) (COV1; after Profile(), before the depth limit)
    da_depth = UInt(levelFrame(ld.frames[FR]))                  # size_t depth = levelFrame(FR)
    if da_depth > ld.depth_info_reached
        ld.depth_info_reached = da_depth
    end
    if da_depth > ld.depth_info_limit
        if ld.debugstatus_debugging
            newChoice(ld, CHP_DEBUG, FR)
        end
        @goto deep_backtrack                        # FRAME_FAILED
    end
    # DIVERGES: upstream compares `uint64_t inferences` with `int64_t limit`, so the limit is converted to unsigned; a limit
    # `$inference_limit/2` stored as a wrapped (negative) sum is a huge unsigned value that is never reached. `Int64` here, so the
    # same unsigned compare is spelled with `reinterpret`.
    if reinterpret(UInt64, ld.statistics.inferences) >=
        reinterpret(UInt64, ld.inference_limit_limit)
        @SAVE_REGISTERS(QID)
        raiseInferenceLimitException(gd, ld)
        @LOAD_REGISTERS(QID)
        if ld.exception_term != 0
            @goto b_throw                           # THROW_EXCEPTION
        end
    end
    if ld.debugstatus_debugging                     # if ( debugstatus.debugging )
        setLTop!(ld, argFrameP(ld.frames[FR].base, DEF.arity))  # lTop = (LocalFrame) argFrameP(FR, DEF->functor->arity)
        @SAVE_REGISTERS(QID)
        DEF = getProcDefinedDefinition(gd, ld, DEF)
        @LOAD_REGISTERS(QID)
        ld.exception_term != 0 && @goto b_throw     # autoloader raised (SYNC 11.0.4: 888c722f7)
        if ld.frames[FR].predicate !== DEF          # auto imported/loaded
            setFramePredicate(ld.frames[FR], DEF)
            setGenerationFrame(gd, ld, FR)
            if ld.frames[FR].prof_node != 0         # if ( FR->prof_node )
                profSetHandle(prof_node_at(ld, ld.frames[FR].prof_node)::call_node{T}, DEF)
            end
            @goto depart_or_retry_continue
        end
        ld.frames[FR].flags |= FR_INBOX             # setLocal(FR, FR_INBOX)

        @SAVE_REGISTERS(QID)
        dbg_action = tracePort(ld, FR, ld.BFR, CALL_PORT, nothing)
        @LOAD_REGISTERS(QID)
        @goto debug_call_continue
    end
    PCc = DEF.codes
    PCl = gd.no_literals
    PC = 1
    @goto next_instruction

    # PORT: pl-vmi.c I_DEPART
    # DIVERGES: the operand as `I_CALL`'s; `BFR <= FR` compares positions (decision 3). Last-call reuse
    # ASSERTS that FR is the newest live record (user, 2026-10-05), which upstream's reuse relies on.
    # Since FRAMEWATCH the `FR_WATCHED` block (pl-vmi.c:2074-2084 at the pin): a frame `prolog_frame_attribute/3`
    # set `FR_NOTIFY` on reports its exit before the reuse (a cleanup frame's clause ends in
    # `I_CALLCLEANUP I_EXITCLEANUP I_EXIT` and makes no last call), `lTop` raised over the just-pushed arguments
    # (`ARGP`, a slot position) and `LD->query->next_environment` the old `lTop` (a position, GC's `qlTop`); and the
    # `HIDE_CHILDS` line (:2096-2097). Since MOD2 the transparent branch (pl-vmi.c:2088-2096 at the pin):
    #     DEF = proc->definition;
    #     if ( ison(DEF, P_TRANSPARENT) )
    #     { FR->context = contextModule(FR); /* must be  before setting FR_CONTEXT */
    #       FR->level++;
    #       FR->flags = ((FR->flags & ~(FR_LCO_CLEAR|FR_CLEAR_ALWAYS)) | FR_CONTEXT);
    #     } else
    #     { lcoSetNextFrameFlags(FR);
    #     }
    # — the context is read while the frame still runs the departing clause's predicate (design H4).
    @label I_DEPART
    id_proc = _call_procedure(ld, FR, PCc[PC])
    PC += 1
    id_def = id_proc.definition
    if (ld.BFR == 0 || ld.choices[ld.BFR].base <= ld.frames[FR].base) &&
        truePrologFlag(ld, PLFLAG_LASTCALL) &&
        (_impl_any_defined(id_def) || (id_def.flags & PROC_DEFINED) != 0)
        id_f = ld.frames[FR]
        if (id_f.flags & FR_WATCHED) != 0           # if ( ison(FR, FR_WATCHED) )
            idw_q = ld.queries[QueryFromQid(ld, QID)]
            @assert ARGP.form == ARGP_SLOT "I_DEPART: the arguments are pushed on the local stack"
            idw_q.next_environment = ld.lTop        # LD->query->next_environment = lTop;
            setLTop!(ld, ARGP.pos)                  # lTop = (LocalFrame)ARGP;
            @SAVE_REGISTERS(QID)
            frameFinished(ld, FR, FINISH_EXIT)      # frameFinished(FR, FINISH_EXIT);
            @LOAD_REGISTERS(QID)
            setLTop!(ld, idw_q.next_environment)    # lTop = LD->query->next_environment;
            idw_q.next_environment = 0              # LD->query->next_environment = NULL;
            ld.exception_term != 0 && @goto b_throw # if ( exception_term ) THROW_EXCEPTION;
            id_f = ld.frames[FR]
            id_def = id_proc.definition             # (DEF = proc->definition below reads it after the hook)
        end
        _assert_frame_above_choice(ld, id_f.base, :I_DEPART)   # (L1e e1 assertion) its arguments
        _no_record_above(ld, id_f.base) || dropDeadRecords!(ld, id_f.base)  # (the region above is reused)
        @assert _is_newest_live_frame(ld, FR) "I_DEPART: last-call reuse of a frame that is not the newest live record"
        id_f.clause = nothing                       # for save atom-gc
        # leaveDefinition(DEF): (void)0 upstream
        DEF = id_def
        if (DEF.flags & P_TRANSPARENT) != 0         # ison(DEF, P_TRANSPARENT)
            id_f.context = contextModule(gd, ld, FR)    # FR->context = contextModule(FR)
            id_f.level += UInt32(1)                 # FR->level++
            id_f.flags = (id_f.flags & ~(FR_LCO_CLEAR | FR_CLEAR_ALWAYS)) | FR_CONTEXT
        else
            lcoSetNextFrameFlags(id_f)
        end
        if (DEF.flags & HIDE_CHILDS) != 0           # if ( ison(DEF, HIDE_CHILDS) )
            id_f.flags |= FR_HIDE_CHILDS            #   setLocal(FR, FR_HIDE_CHILDS);
        end
        setFramePredicate(id_f, DEF)
        copyFrameArguments(ld, ld.lTop, id_f.base, DEF.arity)
        @goto depart_or_retry_continue
    end

    NFR = pushFrame!(ld, ld.lTop)                   # NFR = lTop
    lcoSetNextFrameFlags2(ld.frames[NFR], ld.frames[FR])
    DEF = id_def
    @goto normal_call

    # PORT: pl-vmi.c I_DEPARTM
    # (pl-vmi.c:2126-2137 at the pin; MOD3a)
    #     if ( (void *)BFR > (void *)FR || !truePrologFlag(PLFLAG_LASTCALL) )
    #     { VMI_GOTO(I_CALLM);
    #     } else
    #     { Module m = code2ptr(Module, *PC++);
    #       setContextModule(FR, m);
    #       VMI_GOTO(I_DEPART);
    #     }
    # DIVERGES: `BFR > FR` compares positions, as `I_DEPART`'s `BFR <= FR` (decision 3); the module
    # operand is its index. QUIRK kept: when `I_DEPART` then cannot reuse the frame (an undefined
    # procedure), the context stays set on the departing frame, as upstream's.
    @label I_DEPARTM
    if !(ld.BFR == 0 || ld.choices[ld.BFR].base <= ld.frames[FR].base) ||
        !truePrologFlag(ld, PLFLAG_LASTCALL)
        @goto I_CALLM                               # VMI_GOTO(I_CALLM)
    end
    setContextModule!(ld.frames[FR], Int(PCc[PC]))  # setContextModule(FR, code2ptr(Module, *PC++))
    PC += 1
    @goto I_DEPART                                  # VMI_GOTO(I_DEPART)

    # PORT: pl-vmi.c I_DEPARTATM
    # (pl-vmi.c:2113-2123 at the pin; MOD3b)
    #     PC++;                           /* Ignore :-qualifier */
    #     VMI_GOTO(I_DEPARTM);
    # The procedure-module operand serves the decompiler only.
    @label I_DEPARTATM
    PC += 1                                         # PC++: ignore the :-qualifier
    @goto I_DEPARTM                                 # VMI_GOTO(I_DEPARTM)

    # PORT: pl-vmi.c I_CALL1
    # DIVERGES: the new frame is the record pushed at `lTop`, upstream's cast `NFR = lTop`.
    # The `DEBUG` output is left out.
    @label I_CALL1
    NFR = pushFrame!(ld, ld.lTop)                   # NFR = lTop
    mc_callargs = 0
    mc_call0 = true
    @goto i_metacall_common

    # PORT: pl-vmi.c I_CALLN
    # DIVERGES: as `I_CALL1`'s. The body goal `call()` has no goal argument (`callargs` is -1): upstream reads the word that stands
    # above `lTop`, here the slot is made unbound, which gives swipl's answer, an instantiation error.
    @label I_CALLN
    mc_callargs = PCc[PC] % Int                     # (int)*PC++
    PC += 1
    NFR = pushFrame!(ld, ld.lTop)                   # NFR = lTop
    if mc_callargs < 0
        ld.slots[argFrameP(ld.frames[NFR].base, 0) + 1] = word(0)
    end
    mc_call0 = false
    @goto i_metacall_common

    # PORT: pl-vmi.c i_metacall_common
    # DIVERGES: values for the stack's words: the goal's arguments are copied (`linkValI`) and the
    # extra arguments of `call/N` move without the reference adjustment (a term is a value); the
    # module is an index into the database's table; the procedure is `resolveVolatileProcedure`'s.
    # `max_arity_overflow` raises `lTop` over the frame, as upstream's does; so does a refusal by name
    # (a Julia exception unwinds the frame being filled: no `b_throw`). A stripModule error, a goal
    # clause that does not compile and `call_type_error` reach `b_throw` as upstream's do, with the
    # frame above `lTop`.
    # Since V9e-2 the control constructs and `call/N` for N > 8 under `call/1` run in a temporary
    # clause (`compileGoalClause`, src/pl-comp.jl), entered here as upstream enters it; since MOD3b
    # so is `Goal@Module`, after `checkCallAtContextInstantiation`. Since CONT1 a control construct or `call/N`
    # (N > 8) under a frame with `FR_INRESET` (the body of `reset/3`) is called through `'$meta_call'/1`
    # (`mcall_cont`, pl-vmi.c:5529-5535), as upstream does, where it is compiled to a temporary clause
    # elsewhere. Since WRAP1 a closure (`_PL_closure_blob`: an atom goal, or for `call/1` a compound goal named by it) sets
    # `mc_clo` and its copy of the definition is the callee (pl-vmi.c:5488-5520, :5661-5663); the `mcall_cont` trap of an
    # undefined procedure is the supervisor's `S_VIRGIN`, as for `I_CALL`.
    @label i_metacall_common
    mc_nb = ld.frames[NFR].base
    _assert_frame_above_choice(ld, mc_nb, :i_metacall_common)  # (L1e e1 assertion)
    # (f3b-5b) on the WORDS: the goal's location, stripped (`stripModule_cells`), read as upstream's
    # `goal = *a`
    mc_ok, mc_loc, mc_mi = stripModule_cells(       # stripModule(a, &module, SM_VOLATILE) (SYNC: 11.1.0 77c3148da)
        gd, ld, -(argFrameP(mc_nb, 0) + 1), SM_VOLATILE
    )
    mc_ok || @goto b_throw                          # THROW_EXCEPTION
    mc_k, mc_w, _ = mc_loc                          # goal = *a
    mc_gloc = 0                                     # (the goal's location: a goal clause, f3b-3)
    mc_arity = 0
    mc_clo = nothing                                # closure *clsp = NULL (a closure{T} when the goal is a closure's)
    if mc_k == DU_WORD && isAtomW(mc_w)             # isAtom(goal)
        mc_name = _atom_value(ld, mc_w)
        # ison(ap->type, PL_BLOB_TEXT) || goal == ATOM_nil
        if !(isTextAtom(mc_name) || is_nil(mc_name))
            # else if ( ap->type == &_PL_closure_blob ): clsp = (closure*)ap->name
            mc_clo = closure_of_word(gd, mc_w)
            mc_clo === nothing && @goto call_type_error
        end
    elseif mc_k == DU_WORD                          # isTerm(goal)
        mc_f = ld.gstack[valPtr(mc_w)]              # functor = word2functor(gt->definition)
        mc_fn = nameFunctor(ld.functors, mc_f)      # fd = valueFunctor(functor)
        mc_fn == ld.atom_dexpr && @goto call_type_error     # `$expr/n`: no atom names it
        mc_name = _atom_value(ld, mc_fn)
        mc_arity = arityFunctor(ld.functors, mc_f)  # arity = fd->arity
        if mc_call0 && mc_arity == 2 && sym_key(mc_name) == gd.functors_control.colon
            @goto call_type_error                   # is_call0 && functor == FUNCTOR_colon2
        end
        if !(isTextAtom(mc_name) || is_nil(mc_name))   # !isCallableAtom(fd->name)
            # is_call0 && ap->type == &_PL_closure_blob: clsp = (closure*)ap->name; else a type error
            mc_call0 || @goto call_type_error
            mc_clo = closure_of_word(gd, _atom_word!(ld, mc_name))
            mc_clo === nothing && @goto call_type_error
        end
        mc_arity + mc_callargs > MAXARITY && @goto max_arity_overflow
        if mc_call0 &&
            (
            (valueFunctor(ld.functors, mc_f).flags & CONTROL_F) != 0 ||  # ison(fd, CONTROL_F)
            (sym_key(mc_name) == gd.subclause_names.atom_call && mc_arity > 8)
        )
            # the goal clause is compiled from the goal's LOCATION (f3b-3: `localGoal` on the
            # cells); a goal word held in the slot itself has no position: the slot's location
            # pl-vmi.c:5529-5535: `else if ( ison(FR, FR_INRESET) )`; its inner `isoff(fd, CONTROL_F) && fd->name
            # != ATOM_call` arm ("arity > 8 will raise existence error") cannot hold here, as this branch is
            # reached for CONTROL_F or for call/N with N > 8
            if (ld.frames[FR].flags & FR_INRESET) != 0
                DEF = gd.procedures_dmeta_call1.definition  # DEF = GD->procedures.dmeta_call1->definition
                @goto mcall_cont                            # VMH_GOTO(mcall_cont, module)
            end
            mc_gloc = mc_loc[3] != 0 ? mc_loc[3] : -(argFrameP(mc_nb, 0) + 1)
            @goto i_metacall_clause
        end
    else                                            # a variable, a number, a string, a blob
        @goto call_type_error
    end
    @goto i_metacall_args

    # PORT: pl-vmi.c i_metacall_common as i_metacall_clause
    # (its `compileClause` branch, a helper label: f3b-5b)
    # DIVERGES: see `i_metacall_common`.
    @label i_metacall_clause
    # (pl-vmi.c:5540-5542 at the pin; MOD3b)
    #     if ( fd->functor == FUNCTOR_at_sign2 &&
    #          !checkCallAtContextInstantiation(a) )
    #       THROW_EXCEPTION;
    # Called as `stripModule_cells` above is, with no foreign frame of its own: one opened at `lTop`
    # has the base of the frame being filled, and closing it drops that frame (`dropRecords!`).
    if mc_arity == 2 && sym_key(mc_name) == gd.functors_control.at_sign &&   # fd->functor == FUNCTOR_at_sign2
        !checkCallAtContextInstantiation(ld, mc_gloc)
        @goto b_throw                               # THROW_EXCEPTION
    end
    # lTop = NFR (it is); compileClause(&cl, NULL, a, PROCEDURE_dcall1, module, 0, 0)
    mc_cl = try
        compileGoalClause(gd, ld, mc_gloc, gd.modules[mc_mi], mc_nb)
    catch mc_e
        # A Julia exception out of the compiler (a construct it refuses by name, `Module:Goal`, …; a failed
        # assertion; an out-of-memory) is no Prolog error (those return `nothing`, as upstream's
        # `compileClause` returns false): it unwinds the frame being filled from below lTop, so that
        # `_abandon_query`'s `dropRecords!` does not find the frame above lTop and replace the exception
        # with its own assertion. `PrologThrow` is the one exception the run loop continues at its `except` arm.
        mc_e isa PrologThrow || setLTop!(ld, argFrameP(mc_nb, 1))
        rethrow()
    end
    mc_cl === nothing && @goto b_throw              # case false: THROW_EXCEPTION
    # GC-POINT pl-vmi.c:5558-5581 (the CHECK_INTERRUPT arm: a signal pending at the compiler's test, G1-C)
    #   case LOCAL_OVERFLOW:
    #   case CHECK_INTERRUPT:
    #   { term_t lTopH = consTermRef(lTop);
    #
    #     LD->query->next_environment = NFR;
    #     lTop = (LocalFrame)argFrameP(NFR, 1);
    #     ARGP = (Word)lTop;
    #     SAVE_REGISTERS(QID);
    #     if ( rc == LOCAL_OVERFLOW )
    #     { size_t room = roomStack(local);
    #       rc = growLocalSpace(room*2, ALLOW_SHIFT);
    #     } else
    #     { rc = (PL_handle_signals() >= 0); /* rc = false: exception */
    #     }
    #     LOAD_REGISTERS(QID);
    #     LD->query->next_environment = NULL;
    #     lTop = (LocalFrame)valTermRef(lTopH);
    #     if ( rc != true )
    #     { if ( rc )           /* rc < 0 (*_OVERFLOW): raise overflow exception */
    #         raiseStackOverflow(rc);
    #       THROW_EXCEPTION;
    #     }
    #     VMI_GOTO(I_CALL1);
    #   }
    # DIVERGES: the LOCAL_OVERFLOW case is compileGoalClause's own (`ensureLocalSpace`, see its DIVERGES); lowering `lTop` back to
    # the frame drops the record `I_CALL1` pushed (`dropRecords!`), which `I_CALL1` pushes again, where upstream reuses the
    # position; `lTop` is a position (no stack shift moves it).
    if mc_cl isa boolex_t                           # case CHECK_INTERRUPT:
        @assert mc_cl == CHECK_INTERRUPT
        mc_lTopH = ld.lTop                          # term_t lTopH = consTermRef(lTop);
        mc_q = ld.queries[QueryFromQid(ld, QID)]
        mc_q.next_environment = mc_nb               # LD->query->next_environment = NFR; (NFR's position)
        setLTop!(ld, argFrameP(mc_nb, 1))           # lTop = (LocalFrame)argFrameP(NFR, 1);
        ARGP = argp_t{T}(ARGP_SLOT, ld.lTop, ph)    # ARGP = (Word)lTop;
        @SAVE_REGISTERS(QID)
        mc_rc = PL_handle_signals(ld) >= 0          # rc = (PL_handle_signals() >= 0);
        @LOAD_REGISTERS(QID)
        mc_q.next_environment = 0                   # LD->query->next_environment = NULL;
        setLTop!(ld, mc_lTopH)                      # lTop = (LocalFrame)valTermRef(lTopH);
        mc_rc || @goto b_throw                      # if ( rc != true ) THROW_EXCEPTION;
        @goto I_CALL1                               # VMI_GOTO(I_CALL1);
    end
    DEF = gd.procedures_dcall1.definition           # NFR->predicate
    mc_f2 = ld.frames[NFR]
    setFramePredicate(mc_f2, DEF)                   # (compileClause: fr->predicate)
    setNextFrameFlags(mc_f2, ld.frames[FR])         # setNextFrameFlags(NFR, FR)
    # compileClause's goal-clause frame (MOD2; pl-comp.c:2263-2266 at the pin: `fr->clause = cref;
    # fr->predicate = getProcDefinition(proc); setNextFrameFlags(fr, environment_frame);
    # setContextModule(fr, module);`): the goal clause runs in the module it was stripped to
    setContextModule!(mc_f2, mc_mi)                 # setContextModule(fr, module)
    mc_f2.parent = FR
    mc_f2.programPointer = Code{T}(PCc, PCl, PC)
    mc_f2.prof_node = ld.frames[FR].prof_node       # NFR->prof_node = FR->prof_node (O_PROFILE; VMID1, swipl-devel 18168e629eab)
    setGenerationFrame(gd, ld, NFR)                 # cl->generation set by compileGoalClause
    mc_cref = ClauseRef{T}(nothing, word(0), mc_cl, nothing)
    FR = NFR                                        # environment_frame = FR = NFR
    ld.environment_frame = FR
    setLTop!(ld, argFrameP(mc_nb, Int(mc_cl.variables)))   # lTop = p (compileClause)
    ld.frames[FR].clause = mc_cref                  # fr->clause = cref
    PCc = mc_cl.codes                               # PC = cl->codes
    PCl = mc_cl.literals
    PC = 1
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)
    @goto next_instruction

    # PORT: pl-vmi.c i_metacall_common as i_metacall_args
    # (the arguments, a helper label: f3b-5b)
    # DIVERGES: the frame's words are moved slot to slot (`_slot_copy!`: a slot never references
    # another, so no `makeRefG(a1+shift)` adjustment); the goal's arguments linked from its cells
    # (`_slot_from_cell!`, `linkValI(args)`).
    @label i_metacall_args
    if !mc_call0 && mc_arity != 1
        mc_a1 = argFrameP(mc_nb, 1)                 # pointer to 1-st arg
        mc_shift = mc_arity - 1
        if mc_shift > 0
            for mc_i in (mc_callargs - 1):-1:0
                _slot_copy!(ld, mc_a1 + mc_i + mc_shift + 1, mc_a1 + mc_i + 1)  # a[i+shift] = a[i]
            end
        else
            for mc_i in 0:(mc_callargs - 1)
                _slot_copy!(ld, mc_a1 + mc_i + mc_shift + 1, mc_a1 + mc_i + 1)  # a[i+shift] = a[i]
            end
        end
    end
    for mc_i in 1:mc_arity                          # ARGP = argFrameP(NFR, 0)
        _slot_from_cell!(ld, argFrameP(mc_nb, mc_i - 1) + 1, valPtr(mc_w) + mc_i)  # linkValI
    end
    # assert(clsp != NULL || functor >= 0); if ( clsp ) DEF = &clsp->def; else DEF = resolveVolatileProcedure(...)->definition
    if mc_clo === nothing                           # (SYNC: 11.1.0 ff01f74d8)
        mc_proc = resolveVolatileProcedure(
            gd, ld, mc_name, mc_arity + mc_callargs, gd.modules[mc_mi]
        )
        DEF = mc_proc.definition
    else
        DEF = mc_clo.def                            # DEF = &clsp->def (the copy; S_WRAP switches to the wrapped one)
    end
    @goto mcall_cont

    # PORT: pl-vmi.c I_CALLATM
    # (pl-vmi.c:5331-5341 at the pin; MOD3b) "The procedure-module is provided to support the
    # decompiler."
    #     PC++;
    #     VMI_GOTO(I_CALLM);
    @label I_CALLATM
    PC += 1                                         # PC++: the procedure-module
    @goto I_CALLM                                   # VMI_GOTO(I_CALLM)

    # PORT: pl-vmi.c I_DEPARTATMV
    # (pl-vmi.c:5343-5370 at the pin; MOD3b)
    #     if ( (void *)BFR > (void *)FR || !truePrologFlag(PLFLAG_LASTCALL) )
    #     { VMI_GOTO(I_CALLATMV);
    #     } else
    #     { PC++;
    #       int iv = (int)*PC++;
    #       Word ap = varFrameP(FR, iv);
    #       deRef(ap);
    #       if ( isTextAtom(*ap) )
    #       { Module m = lookupModule(word2atom(*ap));
    #         setContextModule(FR, m);
    #         VMI_GOTO(I_DEPART);
    #       } else
    #       { PL_error(NULL, 0, NULL, ERR_TYPE, ATOM_module, pushWordAsTermRef(ap));
    #         popTermRef();
    #         THROW_EXCEPTION;
    #       }
    #     }
    # DIVERGES: `BFR > FR` compares positions, as `I_DEPARTM`'s; the variable's slot is dereferenced as a
    # location (`_deref_loc`); the module is its index. The type error is the helper label
    # `callatmv_type_error`, shared with `I_CALLATMV`. (H11: `lookupModule` can create a module.)
    @label I_DEPARTATMV
    if !(ld.BFR == 0 || ld.choices[ld.BFR].base <= ld.frames[FR].base) ||
        !truePrologFlag(ld, PLFLAG_LASTCALL)
        @goto I_CALLATMV                            # VMI_GOTO(I_CALLATMV)
    end
    PC += 1                                         # PC++
    atv_iv = Int(PCc[PC])                           # int iv = (int)*PC++
    PC += 1
    atv_k, atv_w, atv_p = _deref_loc(ld, -(varFrameP(ld.frames[FR].base, atv_iv) + 1))  # ap = varFrameP(FR, iv); deRef(ap)
    if atv_k == DU_WORD && isAtomW(atv_w) && isTextAtom(_atom_value(ld, atv_w))    # isTextAtom(*ap)
        setContextModule!(ld.frames[FR], lookupModule(gd, _atom_value(ld, atv_w)).index)  # setContextModule(FR, lookupModule(word2atom(*ap)))
        @goto I_DEPART                              # VMI_GOTO(I_DEPART)
    end
    @goto callatmv_type_error

    # PORT: pl-vmi.c I_CALLATMV
    # (pl-vmi.c:5376-5400 at the pin; MOD3b)
    #     PC++;
    #     int iv = (int)*PC++;
    #     Procedure proc = code2ptr(Procedure, *PC++);
    #     Word ap = varFrameP(FR, iv);
    #     deRef(ap);
    #     if ( isTextAtom(*ap) )
    #     { Module module = lookupModule(word2atom(*ap));
    #       DEF = proc->definition;
    #       NFR = lTop;
    #       VMH_GOTO(mcall_cont, module);
    #     } else
    #     { PL_error(NULL, 0, NULL, ERR_TYPE, ATOM_module, pushWordAsTermRef(ap));
    #       popTermRef();
    #       THROW_EXCEPTION;
    #     }
    # DIVERGES: as `I_DEPARTATMV`'s; the procedure operand indexes the clause's procedure table (as
    # `I_CALLM`'s); the new frame is the record pushed at `lTop`. (H11: `lookupModule` can create a module.)
    @label I_CALLATMV
    PC += 1                                         # PC++
    atv_iv = Int(PCc[PC])                           # int iv = (int)*PC++
    atv_proc = _call_procedure(ld, FR, PCc[PC + 1]) # Procedure proc = code2ptr(Procedure, *PC++)
    PC += 2
    atv_k, atv_w, atv_p = _deref_loc(ld, -(varFrameP(ld.frames[FR].base, atv_iv) + 1))  # ap = varFrameP(FR, iv); deRef(ap)
    if atv_k == DU_WORD && isAtomW(atv_w) && isTextAtom(_atom_value(ld, atv_w))    # isTextAtom(*ap)
        mc_mi = lookupModule(gd, _atom_value(ld, atv_w)).index  # Module module = lookupModule(word2atom(*ap))
        DEF = atv_proc.definition                   # DEF = proc->definition
        NFR = pushFrame!(ld, ld.lTop)               # NFR = lTop
        @goto mcall_cont                            # VMH_GOTO(mcall_cont, module)
    end
    @goto callatmv_type_error

    # PORT: pl-vmi.c I_CALLATMV as callatmv_type_error
    # (the `else` branch of `I_CALLATMV` and `I_DEPARTATMV`, a helper label as `call_type_error`) An
    # unbound variable reaches `PL_error`'s ERR_TYPE rule, which raises the instantiation error, as
    # upstream's.
    @label callatmv_type_error
    @SAVE_REGISTERS(QID)
    atv_t = pushWordAsTermRef(ld, (atv_k, atv_w, atv_p))   # pushWordAsTermRef(ap)
    PL_error(ld, ERR_TYPE, mk_sym(T, :module), atv_t)
    popTermRef(ld)                                  # popTermRef()
    @LOAD_REGISTERS(QID)
    @goto b_throw                                   # THROW_EXCEPTION

    # PORT: pl-vmi.c I_CALLM
    # (pl-vmi.c:5410-5417 at the pin; MOD3a)
    #     Module module = code2ptr(Module, *PC++);
    #     DEF    = code2ptr(Procedure, *PC++)->definition;
    #     NFR = lTop;
    #     VMH_GOTO(mcall_cont, module);
    # DIVERGES: the module operand is its index, the procedure operand indexes the clause's procedure
    # table (as `I_CALL`'s); the new frame is the record pushed at `lTop`.
    @label I_CALLM
    mc_mi = Int(PCc[PC])                            # Module module = code2ptr(Module, *PC++)
    DEF = _call_procedure(ld, FR, PCc[PC + 1]).definition
    PC += 2
    NFR = pushFrame!(ld, ld.lTop)                   # NFR = lTop
    @goto mcall_cont                                # VMH_GOTO(mcall_cont, module)

    # PORT: pl-vmi.c mcall_cont
    # DIVERGES: its `module` argument is the local `mc_mi` (an index), set by `i_metacall_common` and
    # (since MOD3a) `I_CALLM`. Since MOD2 (pl-vmi.c:5725-5726 at the pin):
    #     if ( ison(DEF, P_TRANSPARENT) )
    #       setContextModule(NFR, module);
    # Since MOD3a the undefined definition is resolved first, so the transparency is the resolved
    # predicate's (pl-vmi.c:5703-5723: `DEF = trapUndefined(DEF)`: a thread-local predicate stays the global
    # definition here, its supervisor takes the thread's one). Since AUTOLOAD1 A1 the frame set-up around the call is made as upstream's
    # (pl-vmi.c:5707-5722 at the pin): the new frame is the environment frame and `lTop` is above its
    # arguments while `trapUndefined` runs (a Prolog query may run in it), then `FR` is the parent again.
    # `NFR = valTermRef(nref)` is not needed: a frame is an index, which a stack shift leaves alone.
    @label mcall_cont
    setNextFrameFlags(ld.frames[NFR], ld.frames[FR])
    if !_impl_any_defined(DEF) && (DEF.flags & PROC_DEFINED) == 0
        mc_nf = ld.frames[NFR]
        mc_nf.parent = FR                           # NFR->parent = FR
        setFramePredicate(mc_nf, DEF)               # TBD
        setGenerationFrame(gd, ld, NFR)
        mc_nf.programPointer = Code{T}(PCc, PCl, PC)    # save PC in child
        mc_nf.clause = nothing                      # NFR->clause = NULL
        mc_nf.prof_node = 0                         # NFR->prof_node = NULL (O_PROFILE; VMID1, swipl-devel 18168e629eab)
        setNextFrameFlags(mc_nf, ld.frames[FR])
        FR = NFR                                    # environment_frame = FR = NFR
        ld.environment_frame = FR
        setLTop!(ld, argFrameP(mc_nf.base, DEF.arity))  # lTop = argFrameP(NFR, arity)
        @SAVE_REGISTERS(QID)
        DEF = trapUndefined(gd, ld, DEF)            # DEF = trapUndefined(DEF)
        @LOAD_REGISTERS(QID)
        ld.exception_term != 0 && @goto b_throw     # autoloader raised (SYNC 11.0.4: 888c722f7)
        FR = ld.frames[FR].parent                   # FR = FR->parent
    end
    if (DEF.flags & P_TRANSPARENT) != 0             # ison(DEF, P_TRANSPARENT)
        setContextModule!(ld.frames[NFR], mc_mi)    # setContextModule(NFR, module)
    end
    @goto normal_call

    # PORT: pl-vmi.c call_type_error
    # DIVERGES: the culprit is a new term reference in a foreign frame of its own, holding the goal
    # slot's WORD (`_slot_copy!`, f3b-5b), where upstream pushes a temporary one
    # (`pushWordAsTermRef`, `popTermRef`).
    @label call_type_error
    @SAVE_REGISTERS(QID)
    cte_fid = PL_open_foreign_frame(ld)
    if cte_fid != 0
        cte_t = new_term_ref(ld)                    # pushWordAsTermRef(argFrameP(NFR, 0))
        _slot_copy!(ld, cte_t + 1, argFrameP(mc_nb, 0) + 1)
        PL_error(ld, ERR_TYPE, mk_sym(T, :callable), cte_t)
        PL_close_foreign_frame(ld, cte_fid)
    end
    @LOAD_REGISTERS(QID)
    @goto b_throw                                   # THROW_EXCEPTION

    # PORT: pl-vmi.c max_arity_overflow
    @label max_arity_overflow
    setLTop!(ld, argFrameP(mc_nb, 1))
    @SAVE_REGISTERS(QID)
    mao_fid = PL_open_foreign_frame(ld)
    PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_procedure_arity))
    PL_close_foreign_frame(ld, mao_fid)
    @LOAD_REGISTERS(QID)
    @goto b_throw                                   # THROW_EXCEPTION

    # PORT: pl-vmi.c I_CATCH
    # DIVERGES: the goal goes to `argFrameP(lTop, 0)` as a value (`linkValI`). With the debugger on the frame's `CHP_DEBUG` choice
    # point is retyped (S13TRC1).
    @label I_CATCH
    icatch_p = argFrameP(ld.frames[FR].base, 0)
    icatch_ch = ld.choices[ld.BFR]
    if icatch_ch.frame == FR && icatch_ch.base == argFrameP(ld.frames[FR].base, 3)
        @assert icatch_ch.type == CHP_DEBUG
        icatch_ch.type = CHP_CATCH                  # BFR->type = CHP_CATCH
    else
        newChoice(ld, CHP_CATCH, FR)
    end
    if _slot_is_var(ld, icatch_p + 1)               # isVar(*p): on the words (f3b-5b; AV1b)
        @SAVE_REGISTERS(QID)
        icatch_fid = PL_open_foreign_frame(ld)
        PL_error(ld, ERR_INSTANTIATION)
        PL_close_foreign_frame(ld, icatch_fid)
        @LOAD_REGISTERS(QID)
        @goto b_throw                               # THROW_EXCEPTION
    end
    _slot_link!(ld, argFrameP(ld.lTop, 0) + 1, icatch_p + 1)    # = B_VAR0
    @goto I_CALL1

    # PORT: pl-vmi.c I_EXITCATCH
    # DIVERGES: the CHP_CATCH record taken out of the chain is marked `unlinked` (the soft-cut's
    # record, since V9d): its region is reclaimed when `lTop` drops below it. The `CHP_DEBUG` records
    # stepped over (since SSU2: `I_CHP`'s, left by a `?=>` clause that exited without a cut) are only
    # stepped over, as upstream: `exit_continue`'s `lowerLTop!` releases them (D-0219). With the
    # debugger on the record stays in the chain, as a `CHP_DEBUG` one (S13TRC1).
    @label I_EXITCATCH
    iec_b = ld.BFR
    while iec_b != 0 && ld.choices[iec_b].type == CHP_DEBUG
        iec_b = ld.choices[iec_b].parent
    end
    if iec_b != 0 && ld.choices[iec_b].frame == FR &&
        ld.choices[iec_b].base == argFrameP(ld.frames[FR].base, 3)
        @assert ld.choices[iec_b].type == CHP_CATCH
        if ld.debugstatus_debugging                 # if ( debugstatus.debugging )
            ld.choices[iec_b].type = CHP_DEBUG      # bfr->type = CHP_DEBUG
            ld.BFR = iec_b                          # BFR = bfr
        else
            ld.BFR = ld.choices[iec_b].parent       # BFR = bfr->parent
            ld.choices[iec_b].unlinked = true
        end
        ld.frames[FR].flags |= FR_CAUGHT
    end
    @goto I_EXIT

    # ── the cleanup family (pl-vmi.c), V9g ─────────────────────────────────────────────────────
    # PORT: pl-vmi.c I_CALLCLEANUP
    # (pl-vmi.c:4823-4845 at the pin; the `arity < 5` exemption for `'$tbl_leader'/5`, whose cleanup is
    # the C function `tbl_leader_finished()` (see callCleanupHandler), since TB2c)
    # DIVERGES: the goal goes to `argFrameP(lTop, 0)` as a value (`linkValI`), as `I_CATCH`'s.
    @label I_CALLCLEANUP
    icc_f = ld.frames[FR]
    icc_arity = (icc_f.predicate::Definition{T}).arity
    icc_arg_goal = icc_arity == 2 ? 1 : 2

    # last arg is cleanup ('$tbl_leader'/5: C cleanup)
    if icc_arity < 5                                # if ( arity < 5 && !mustBeCallable(...) )
        @SAVE_REGISTERS(QID)
        icc_fid = PL_open_foreign_frame(ld)
        icc_ok = mustBeCallable(ld, argFrameP(icc_f.base, icc_arity - 1))
        PL_close_foreign_frame(ld, icc_fid)
        @LOAD_REGISTERS(QID)
        if !icc_ok
            @goto b_throw                           # THROW_EXCEPTION
        end
    end

    newChoice(ld, CHP_CATCH, FR)
    icc_f.flags |= FR_CLEANUP                       # set(FR, FR_CLEANUP)
    if icc_arity == 5                               # '$tbl_leader'/5: the leader is protected; SYNC 11.0.4: 5c75c0cd1
        ld.tabling.fresh_component = nothing
    end

    icc_p = argFrameP(icc_f.base, icc_arg_goal - 1)
    if _slot_is_var(ld, icc_p + 1)                  # (as I_CATCH's: on the words, f3b-5b)
        @SAVE_REGISTERS(QID)
        icc_fid = PL_open_foreign_frame(ld)
        PL_error(ld, ERR_INSTANTIATION)
        PL_close_foreign_frame(ld, icc_fid)
        @LOAD_REGISTERS(QID)
        @goto b_throw                               # THROW_EXCEPTION
    end
    _slot_link!(ld, argFrameP(ld.lTop, 0) + 1, icc_p + 1)       # = B_VAR1
    @goto I_CALL1

    # PORT: pl-vmi.c I_EXITCLEANUP
    # DIVERGES: positions for addresses. The frame's `CHP_CATCH` record, and any other the two walks
    # step over, taken out of the chain while its stack region stays in use, is marked `unlinked`
    # (as `I_EXITCATCH`'s): a `CHP_DEBUG` one is `I_CHP`'s, left by a `?=>` clause that exited without
    # a cut (SSU2), or the debugger's (S13TRC1). The first walk moves `BFR` also when it does not end
    # at the `CHP_CATCH` record, as upstream.
    @label I_EXITCLEANUP
    while ld.BFR != 0 && ld.choices[ld.BFR].type == CHP_DEBUG
        DiscardMark(ld, ld.choices[ld.BFR].mark)    # DiscardMark(BFR->mark)
        ld.choices[ld.BFR].unlinked = true
        ld.BFR = ld.choices[ld.BFR].parent          # BFR = BFR->parent
    end
    if ld.BFR != 0 && ld.choices[ld.BFR].frame == FR && ld.choices[ld.BFR].type == CHP_CATCH
        ld.choices[ld.BFR].unlinked = true
        ld.BFR = ld.choices[ld.BFR].parent
        while ld.BFR != 0 && ld.choices[ld.BFR].base > ld.frames[FR].base  # BFR > (Choice)FR
            iecl_c = ld.choices[ld.BFR]
            if iecl_c.type != CHP_DEBUG && ld.frames[iecl_c.frame].base > ld.frames[FR].base
                @goto next_instruction              # choice from setup of setup_call_catcher_cleanup/4
            end
            iecl_c.unlinked = true
            ld.BFR = iecl_c.parent
        end

        @SAVE_REGISTERS(QID)
        frameFinished(ld, FR, FINISH_EXITCLEANUP)
        @LOAD_REGISTERS(QID)
        if ld.exception_term != 0
            @goto b_throw                           # THROW_EXCEPTION
        end
    end
    @goto next_instruction                          # goto i_exit?

    # ── the exits (pl-vmi.c) ──────────────────────────────────────────────────────────────────────
    # PORT: pl-vmi.c I_EXIT
    # Since COV1 the `LD->alerted` test goes to `i_exit_alerted`.
    @label I_EXIT
    (@atomic :monotonic ld.alerted) != 0 && @goto i_exit_alerted         # if ( unlikely(LD->alerted != 0) )
    @goto exit_continue                             # VMH_GOTO(exit_continue)

    # PORT: pl-vmi.c i_exit_alerted
    @label i_exit_alerted
    if ((@atomic :monotonic ld.alerted) & ALERT_BUFFER) != 0             # if ( (LD->alerted&ALERT_BUFFER) )
        @atomic ld.alerted &= ~ALERT_BUFFER                 #   LD->alerted &= ~ALERT_BUFFER
        release_string_buffers_from_frame(ld.fli, ld.frames[FR].base)   # consTermRef(FR)
    end
    Coverage(gd, ld, FR, EXIT_PORT)                 # Coverage(FR, EXIT_PORT) (COV1)
    if ld.debugstatus_debugging                     # if ( debugstatus.debugging )
        @SAVE_REGISTERS(QID)
        dbg_action = tracePort(ld, FR, ld.BFR, EXIT_PORT, Code{T}(PCc, PCl, PC))
        @LOAD_REGISTERS(QID)
        @goto debug_exit_continue
    end
    @goto exit_continue

    # PORT: pl-vmi.c exit_continue
    # DIVERGES: lowering `lTop` to the frame drops its record and everything above it (decision 3),
    # and the record is still read after, as here (since V3). The profiler's `exit_profile` since VMID1
    # (pl-vmi.c:2227-2230 at swipl-devel 18168e629eab).
    @label exit_continue
    ec_f = ld.frames[FR]
    if ld.BFR == 0 || ld.choices[ld.BFR].base <= ec_f.base   # deterministic
        if (ec_f.flags & FR_WATCHED) != 0
            @goto exit_watched
        end
        ec_f.clause = nothing                       # leaveDefinition() destroys clause
        # leaveDefinition(DEF): (void)0 upstream
        lowerLTop!(ld, ec_f.base)                   # lTop = FR
    else
        ec_f.flags &= ~FR_INBOX
        if (ec_f.flags & (FR_DET | FR_DETGUARD)) != 0
            @goto exit_det_error
        end
    end

    PCc = ec_f.programPointer.codes
    PCl = ec_f.programPointer.literals
    PC = ec_f.programPointer.pc
    FR = ec_f.parent
    ld.environment_frame = FR
    DEF = ld.frames[FR].predicate::Definition{T}
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)
    if ld.profile.active != PROF_INACTIVE           # #ifdef O_PROFILE  if ( unlikely(LD->profile.active) )
        @goto exit_profile                          # VMH_GOTO(exit_profile);
    end
    @goto next_instruction

    # PORT: pl-vmi.c exit_det_error
    # DIVERGES: `FR_DET`/`FR_DETGUARD` (`determinism_error`): since V9f (`$/0` sets the guard) and SSU1b
    # (`S_DET` sets the `det` property's `FR_DET`). It ends in `exit_profile` since VMID1 (swipl-devel
    # 18168e629eab).
    @label exit_det_error
    @SAVE_REGISTERS(QID)
    determinism_error(ld, FR, ld.BFR, :nondet)
    @LOAD_REGISTERS(QID)
    if ld.exception_term != 0
        @goto b_throw                               # THROW_EXCEPTION
    end

    ed_f = ld.frames[FR]
    PCc = ed_f.programPointer.codes
    PCl = ed_f.programPointer.literals
    PC = ed_f.programPointer.pc
    FR = ed_f.parent
    ld.environment_frame = FR
    DEF = ld.frames[FR].predicate::Definition{T}
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)
    @goto exit_profile                              # VMH_GOTO(exit_profile)

    # PORT: pl-vmi.c exit_watched
    # DIVERGES: lowering `lTop` drops the record, which is still read after (see `exit_continue`).
    # `leave` (since V9g): a cleanup frame that exits deterministically has run its handler at
    # `I_EXITCLEANUP` (`FR_CAUGHT`), so `frameFinished` runs no handler for it. A frame watched through
    # `FR_NOTIFY` (pl-trace.c:2509: `prolog_frame_attribute/3` sets it on the frame it reads) exits here
    # too, with or without `FR_CLEANUP`: `frameFinished` raises its `frame_finished` event, whose
    # `PL_put_frame` reads the dropped record's `base` after `saveWakeup`/`PL_new_term_refs` raised `lTop`
    # over it (no frame record is pushed in between). The value names no live frame, so the hook's
    # `prolog_frame_attribute/3` raises `type_error(frame_reference, _)`, as swipl's `existingFrame` fails
    # on the overwritten frame (probe T5 at the pin). The profiler's `profResumeParent` since VMID1 (swipl-devel 18168e629eab).
    # DIVERGES: the C's exit_watched has no assertion here (it calls `frameFinished(leave, FINISH_EXIT)`
    # directly); kept as a Julia-side check for CLEANUP frames only (from 0c5db819).
    @label exit_watched
    ew_f = ld.frames[FR]
    @assert (ew_f.flags & FR_CLEANUP) == 0 ||
        (ew_f.flags & FR_CAUGHT) != 0 "exit_watched: a cleanup frame exits before its handler ran"
    ew_leave = FR                                   # LocalFrame leave = FR
    ew_f.clause = nothing                           # leaveDefinition() destroys clause
    # leaveDefinition(DEF): (void)0 upstream
    lowerLTop!(ld, ew_f.base)                       # lTop = FR
    PCc = ew_f.programPointer.codes
    PCl = ew_f.programPointer.literals
    PC = ew_f.programPointer.pc
    FR = ew_f.parent
    ld.environment_frame = FR
    DEF = ld.frames[FR].predicate::Definition{T}
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)
    if ld.profile.active != PROF_INACTIVE           # Profile(profResumeParent(FR->prof_node));
        profResumeParent(ld, ld.frames[FR].prof_node)
    end
    @SAVE_REGISTERS(QID)
    frameFinished(ld, ew_leave, FINISH_EXIT)
    @LOAD_REGISTERS(QID)
    if ld.exception_term != 0
        @goto b_throw                               # THROW_EXCEPTION
    end
    @goto next_instruction

    # PORT: pl-vmi.c exit_profile
    # (pl-vmi.c:2276-2280 at swipl-devel 18168e629eab; VMID1.) The two ways in: `exit_continue` while the profiler is active and
    # `exit_det_error` always, as upstream; the `Profile()` test is the macro's own (pl-wam.c:2552).
    @label exit_profile
    if ld.profile.active != PROF_INACTIVE           # Profile(profResumeParent(FR->prof_node));
        profResumeParent(ld, ld.frames[FR].prof_node)
    end
    @goto next_instruction

    # PORT: pl-vmi.c I_EXITFACT
    # The switch knows two answers only, as upstream's: a fail at the unify port of a fact goes on.
    @label I_EXITFACT
    if (@atomic :monotonic ld.alerted) != 0                              # if ( unlikely(LD->alerted) )
        if ld.debugstatus_debugging                 # if ( debugstatus.debugging )
            @SAVE_REGISTERS(QID)
            dbg_action = tracePort(ld, FR, ld.BFR, UNIFY_PORT, Code{T}(PCc, PCl, PC))
            @LOAD_REGISTERS(QID)
            dbg_action == PL_TRACE_ACTION_RETRY && @goto retry      # TRACE_RETRY
            dbg_action == PL_TRACE_ACTION_ABORT && @goto b_throw    # THROW_EXCEPTION
        end
        Coverage(gd, ld, FR, UNIFY_PORT)            # Coverage(FR, UNIFY_PORT)
    end
    @goto exit_checking_wakeup

    # PORT: pl-vmi.c exit_checking_wakeup
    # DIVERGES: `PC = SUPERVISOR(exit)` is the exit supervisor's code (`gd.code_data.exit`) from its
    # first instruction. Since S13EI the heartbeat: every `yield.frequency` * 16 inferences `prolog:heartbeat/0` is called.
    @label exit_checking_wakeup
    if ((@atomic :monotonic ld.alerted) & ALERT_WAKEUP) != 0   # if ( LD->alerted & ALERT_WAKEUP )
        @atomic :monotonic ld.alerted = (@atomic :monotonic ld.alerted) & ~ALERT_WAKEUP   #   LD->alerted &= ~ALERT_WAKEUP
        if ld.gstack[_attvar_head_cell(ld)] != 0    #   if ( *valTermRef(LD->attvar.head) )
            PCc = gd.code_data.exit                 #     PC = SUPERVISOR(exit)
            PCl = gd.no_literals
            PC = 1
            @goto wakeup                            #     ATTVAR_WAKEUP
        end
    elseif ld.yield_frequency != 0                  # else if ( LD->yield.frequency )
        hb_itrunc = UInt64(ld.statistics.inferences) & ~UInt64(0xf)
        if hb_itrunc % UInt64(ld.yield_frequency) == 0 && ld.yield_fired != hb_itrunc &&
            gd.procedures_heartbeat0.definition.impl_clauses.first_clause !== nothing &&
            ld.exception_term == 0
            ld.yield_fired = hb_itrunc              #     LD->yield.fired = itrunc
            PCc = gd.code_data.exit                 #     PC = SUPERVISOR(exit): see VMH(wakeup)
            PCl = gd.no_literals
            PC = 1
            NFR = pushFrame!(ld, ld.lTop)           #     NFR = lTop
            setNextFrameFlags(ld.frames[NFR], ld.frames[FR])
            DEF = gd.procedures_heartbeat0.definition
            ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)  # ARGP = argFrameP(NFR, 0)
            @goto normal_call
        end
    end
    @goto I_EXIT

    # PORT: pl-vmi.c I_EXITQUERY
    # DIVERGES: `QueryFromQid` is recomputed as upstream does ("may be shifted"), though positions never
    # move. The profiler block since VMID1 (pl-vmi.c:2380-2389 at swipl-devel 18168e629eab). Since FRAMEWATCH the `FR_WATCHED` block (pl-vmi.c:2373-2377 at the pin): the
    # query's TOP frame watched (`FR_NOTIFY` set by `prolog_frame_attribute/3`) reports its exit; as upstream no exception
    # test follows the hook.
    @label I_EXITQUERY
    @assert ld.frames[FR].parent == 0
    QF = QueryFromQid(ld, QID)                      # may be shifted: recompute
    eq_q = ld.queries[QF]
    eq_q.solutions += 1

    @assert FR == eq_q.top_frame

    if ld.BFR == eq_q.choice                        # No alternatives
        eq_q.flags |= PL_Q_DETERMINISTIC
        setLTop!(ld, argFrameP(ld.frames[FR].base, DEF.arity))
        ld.frames[FR].clause = nothing

        if (ld.frames[FR].flags & FR_WATCHED) != 0  # if ( ison(FR, FR_WATCHED) )
            @SAVE_REGISTERS(QID)
            frameFinished(ld, FR, FINISH_EXIT)      # frameFinished(FR, FINISH_EXIT);
            @LOAD_REGISTERS(QID)
        end
    end

    if ld.profile.active != PROF_INACTIVE           # #ifdef O_PROFILE  if ( LD->profile.active )
        eq_parent = parentFrame(ld, FR)             # LocalFrame parent = parentFrame(FR);
        if eq_parent != 0
            profResumeParent(ld, ld.frames[eq_parent].prof_node)   # profResumeParent(parent->prof_node);
        else
            profResumeParent(ld, 0)                 # profResumeParent(NULL);
        end
    end

    eq_q.foreign_frame = PL_open_foreign_frame(ld)

    return (eq_q.flags & DET_EXIT) == DET_EXIT ? PL_S_LAST : PL_S_TRUE    # SOLUTION_RETURN

    # ── the last-call block (pl-vmi.c) ────────────────────────────────────────────────────────────
    # PORT: pl-vmi.c L_NOLCO
    # DIVERGES: the jump counts the kernel's code words from after the operand, as `lco!` fills it
    # (c:3807). Falling through to reuse the frame asserts it is the newest live record, as `I_DEPART`
    # does (user, 2026-10-05).
    @label L_NOLCO
    ln_jmp = Int(PCc[PC])
    PC += 1
    if (ld.BFR == 0 || ld.choices[ld.BFR].base <= ld.frames[FR].base) &&
        truePrologFlag(ld, PLFLAG_LASTCALL)
        _assert_frame_above_choice(ld, ld.frames[FR].base, :L_NOLCO)   # (L1e e1 assertion) L_* write its arguments
        _no_record_above(ld, ld.frames[FR].base) || dropDeadRecords!(ld, ld.frames[FR].base)  # (reused)
        @assert _is_newest_live_frame(ld, FR) "L_NOLCO: last-call reuse of a frame that is not the newest live record"
        @goto next_instruction
    end
    PC += ln_jmp
    @goto next_instruction

    # PORT: pl-vmi.c L_VAR
    # DIVERGES: on the WORDS (L1c, `_slot_link!`): the references followed while their cells are
    # bound, an unbound cell as a reference to it, an atom or a compound as its word (`*v1 = w`); a
    # value with no word form dereferenced; no space check, as upstream has none here: the vector grows on demand.
    # Known difference: we globalise the void argument before the copy (`_slot_link!`, S13LV2); the exact answer is pinned in
    # test/core_lang/test_s13lv2_wb.jl.
    @label L_VAR
    _slot_link!(
        ld,
        varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1,
        varFrameP(ld.frames[FR].base, Int(PCc[PC + 1])) + 1
    )
    PC += 2
    @goto next_instruction

    # PORT: pl-vmi.c L_VOID
    # As upstream (18168e629eab:2504): the slot itself is the variable (S13LV5).
    @label L_VOID
    ld.slots[varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1] = word(0)   # setVar(*varFrameP(FR, *PC++))
    PC += 1
    @goto next_instruction

    # PORT: pl-vmi.c L_ATOM
    # DIVERGES: the operand is `B_ATOM`'s (`atom_operand`, L1b C6b): the slot gets the atom word, or
    # an opaque literal its term, stored by a function of its own (`_slot_store_opaque!`): no program text has such a literal.
    @label L_ATOM
    hc_w = atom_operand_word(PCc[PC + 1])
    pushVolatileAtom(ld, hc_w)                      # pushVolatileAtom(word2atom(c))
    if hc_w != 0
        ld.slots[varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1] = hc_w
    else
        _slot_store_opaque!(
            ld, varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1,
            PCl[atom_literal(PCc[PC + 1])]
        )
    end
    PC += 2
    @goto next_instruction

    # PORT: pl-vmi.c L_NIL
    @label L_NIL
    ld.slots[varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1] = nil_w   # the word (L1b C6b)
    PC += 1
    @goto next_instruction

    # PORT: pl-vmi.c L_SMALLINT
    # (L1d step 4) the operand IS the tagged word, as `B_SMALLINT`'s: the slot gets it.
    @label L_SMALLINT
    ld.slots[varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1] = PCc[PC + 1]
    PC += 2
    @goto next_instruction

    # PORT: pl-vmi.c I_LCALL
    # DIVERGES: the operand as `I_CALL`'s. QUIRK kept: `setFramePredicate` twice (vmi:2571, 2599).
    # Since FRAMEWATCH the `FR_WATCHED` block (pl-vmi.c:2574-2580 at the pin: the hook runs with the frame already
    # carrying the NEW predicate, `lTop` at its arguments' end) and the `HIDE_CHILDS` line (:2596-2597). Since MOD2 the
    # context module (pl-vmi.c:2565-2566, 2588-2595 at the pin):
    #     Module ctx0 = contextModule(FR);                 (before the predicate is replaced: H4)
    #     ...
    #     if ( ison(DEF, P_TRANSPARENT) )
    #     { FR->context = ctx0;
    #       FR->level++;
    #       clearLocal(FR, FR_CLEAR_NEXT);
    #       setLocal(FR, FR_CONTEXT);
    #     } else
    #     { lcoSetNextFrameFlags(FR);
    #     }
    @label I_LCALL
    il_proc = _call_procedure(ld, FR, PCc[PC])
    PC += 1
    il_ctx0 = contextModule(gd, ld, FR)             # Module ctx0 = contextModule(FR)
    il_f = ld.frames[FR]
    # leaveDefinition(DEF): (void)0 upstream
    il_f.clause = nothing
    DEF = il_proc.definition
    setFramePredicate(il_f, DEF)
    setLTop!(ld, argFrameP(il_f.base, DEF.arity))

    if (il_f.flags & FR_WATCHED) != 0               # if ( ison(FR, FR_WATCHED) )
        @SAVE_REGISTERS(QID)
        frameFinished(ld, FR, FINISH_EXIT)          # frameFinished(FR, FINISH_EXIT);
        @LOAD_REGISTERS(QID)
        ld.exception_term != 0 && @goto b_throw     # if ( exception_term ) THROW_EXCEPTION;
        il_f = ld.frames[FR]
    end

    if !_impl_any_defined(DEF) && (DEF.flags & PROC_DEFINED) == 0
        @SAVE_REGISTERS(QID)
        DEF = getProcDefinedDefinition(gd, ld, DEF)
        @LOAD_REGISTERS(QID)
        ld.exception_term != 0 && @goto b_throw     # autoloader raised (SYNC 11.0.4: 888c722f7)
    end
    if (DEF.flags & P_TRANSPARENT) != 0             # ison(DEF, P_TRANSPARENT)
        il_f.context = il_ctx0                      # FR->context = ctx0
        il_f.level += UInt32(1)                     # FR->level++
        il_f.flags &= ~FR_CLEAR_NEXT                # clearLocal(FR, FR_CLEAR_NEXT)
        il_f.flags |= FR_CONTEXT                    # setLocal(FR, FR_CONTEXT)
    else
        lcoSetNextFrameFlags(il_f)
    end
    if (DEF.flags & HIDE_CHILDS) != 0               # if ( ison(DEF, HIDE_CHILDS) )
        il_f.flags |= FR_HIDE_CHILDS                #   setLocal(FR, FR_HIDE_CHILDS);
    end
    setFramePredicate(il_f, DEF)
    @goto depart_or_retry_continue

    # PORT: pl-vmi.c I_TCALL
    # (pl-vmi.c:2604-2615 at the pin.) Since FRAMEWATCH a watched frame goes to `tcall_watched`, and `HIDE_CHILDS`.
    @label I_TCALL
    (ld.frames[FR].flags & FR_WATCHED) != 0 && @goto tcall_watched     # if ( unlikely(ison(FR, FR_WATCHED)) )
    tcallSetNextFrameFlags(ld.frames[FR])
    ld.frames[FR].clause = nothing
    if (DEF.flags & HIDE_CHILDS) != 0               # if ( ison(DEF, HIDE_CHILDS) )
        ld.frames[FR].flags |= FR_HIDE_CHILDS       #   setLocal(FR, FR_HIDE_CHILDS);
    end
    @goto depart_or_retry_continue

    # PORT: pl-vmi.c tcall_watched
    # (pl-vmi.c:2617-2631 at the pin.) The exit of a watched frame is reported BEFORE its flags are reset for the next run.
    @label tcall_watched
    @SAVE_REGISTERS(QID)
    frameFinished(ld, FR, FINISH_EXIT)              # frameFinished(FR, FINISH_EXIT);
    @LOAD_REGISTERS(QID)
    ld.exception_term != 0 && @goto b_throw         # if ( exception_term ) THROW_EXCEPTION;
    tcallSetNextFrameFlags(ld.frames[FR])
    ld.frames[FR].clause = nothing
    if (DEF.flags & HIDE_CHILDS) != 0               # if ( ison(DEF, HIDE_CHILDS) )
        ld.frames[FR].flags |= FR_HIDE_CHILDS       #   setLocal(FR, FR_HIDE_CHILDS);
    end
    @goto depart_or_retry_continue

    # PORT: pl-vmi.c I_DET
    @label I_DET
    ld.frames[FR].flags |= FR_DETGUARD | FR_DETGUARD_SET       # set(FR, FR_DETGUARD|FR_DETGUARD_SET)
    @goto I_CUT

    # PORT: pl-vmi.c I_CUT
    # DIVERGES: the age test compares positions (`base`), as `discardChoicesAfter`'s. The `exception_term` test after
    # the discard is read since V9g: a cleanup frame the cut discards runs its handler
    # (`discardChoicesAfter` → `frameFinished`), which can raise.
    @label I_CUT
    ld.frames[FR].flags &= ~FR_SSU_DET              # clear(FR, FR_SSU_DET)
    (ld.frames[FR].flags & FR_TBL_RESUMED) != 0 && @goto tbl_illegal_cut    # SYNC 11.0.4: ebcaef9c1
    if ld.BFR == 0 || ld.choices[ld.BFR].base <= ld.frames[FR].base   # (LocalFrame)BFR <= FR
        @goto next_instruction
    end
    if ld.debugstatus_debugging                     # if ( debugstatus.debugging )
        @SAVE_REGISTERS(QID)
        dbg_action = tracePort(ld, FR, ld.BFR, CUT_CALL_PORT, Code{T}(PCc, PCl, PC))
        @LOAD_REGISTERS(QID)
        @goto debug_cut_call_continue
    end
    cu_ch = ld.choices[ld.BFR]
    if cu_ch.frame == FR &&
        (cu_ch.parent == 0 || ld.choices[cu_ch.parent].base <= ld.frames[FR].base)
        # if ( BFR->frame == FR && (LocalFrame)BFR->parent <= FR ): only our own choice, no frames to discard
        # (discardChoicesAfter()); a NULL parent (0) is below every frame
        DiscardMark(ld, cu_ch.mark)                 # DiscardMark(BFR->mark)
        cu_ch.unlinked = true
        ld.BFR = cu_ch.parent                       # BFR = BFR->parent
        cu_clause = (ld.frames[FR].clause::ClauseRef{T}).clause::Clause{T}
        setLTop!(ld, argFrameP(ld.frames[FR].base, Int(cu_clause.variables)))   # (the choice's record goes with the lowering)
        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)    # ARGP = argFrameP(lTop, 0)
        @goto next_instruction
    end
    @SAVE_REGISTERS(QID)
    discardChoicesAfter(ld, FR, FINISH_CUT)
    @LOAD_REGISTERS(QID)
    # lTop = (LocalFrame) argFrameP(FR, CL->value.clause->variables): the records of the discarded
    # choice points and frames lie above it, and go with the lowering (decision 3)
    cu_clause = (ld.frames[FR].clause::ClauseRef{T}).clause::Clause{T}
    setLTop!(ld, argFrameP(ld.frames[FR].base, Int(cu_clause.variables)))
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)    # ARGP = argFrameP(lTop, 0)
    ld.exception_term != 0 && @goto b_throw         # THROW_EXCEPTION
    @goto next_instruction

    # ── C_VAR, fail/0 and true/0 (pl-vmi.c), V9a ──────────────────────────────────────────────────
    # PORT: pl-vmi.c C_VAR
    @label C_VAR
    ld.slots[varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1] = word(0)    # setVar(varFrame(FR, *PC++))
    PC += 1
    @goto next_instruction

    # ── disjunctions (pl-vmi.c), V9d ──────────────────────────────────────────────────────────────
    # PORT: pl-vmi.c C_JMP
    @label C_JMP
    PC += Int(PCc[PC])
    PC += 1
    @goto next_instruction

    # PORT: pl-vmi.c C_OR
    # DIVERGES: the choice point's `value.pc` is an index into the clause's code (see `choice`).
    @label C_OR
    co_skip = Int(PCc[PC])
    PC += 1
    @ENSURE_LOCAL_SPACE(SIZEOF_CHOICE)              # hasLocalSpace(sizeof(struct choice))
    co_ch = newChoice(ld, CHP_JUMP, FR)
    setJumpChoice!(ld, co_ch, PC + co_skip)
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)    # ARGP = argFrameP(lTop, 0)
    @goto next_instruction

    # ── the conditionals (pl-vmi.c), V9d ──────────────────────────────────────────────────────────
    # A condition keeps the choice point that was current when it started in a frame slot of its own
    # (upstream: `consTermRef(BFR)`, an offset on the local stack). Here the slot holds the choice
    # point's POSITION (`base`) as a tagged integer WORD (`consInt`), stored as upstream
    # stores its raw word (`varFrame(FR, *PC++) = …`, pl-vmi.c:2661/2728/2742/2991) and
    # read with `valInt` (C_CUT, C_LCUT, C_SOFTCUT, C_LSCUT, C_DETTRUE): never a term, so
    # it works on every term type, one with no `Int64` payload included (D-0231: the
    # `mk_gnd(T, ::Int64)` it held before failed there). `c_cut` compares positions, as
    # `discardChoicesAfter` does (decision 3).
    # PORT: pl-vmi.c C_IFTHENELSE
    # DIVERGES: the slot's value (above).
    @label C_IFTHENELSE
    ld.slots[varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1] = consInt(
        ld.choices[ld.BFR].base
    )                                               # == C_IFTHEN
    PC += 1
    @goto C_OR

    # PORT: pl-vmi.c C_IFTHEN
    # DIVERGES: the slot's value (above).
    @label C_IFTHEN
    ld.slots[varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1] = consInt(
        ld.choices[ld.BFR].base
    )
    PC += 1
    @goto next_instruction

    # PORT: pl-vmi.c C_FASTCOND
    # DIVERGES: the slot's value (above); `LD->fast_condition` is an index (see `FASTCOND_FAILED`).
    # With `vmi_builtin` false (`set_prolog_flag/2` and `debug/0` clear the flag; pl-vmi.c:2820-2823 at
    # 18168e629eab, VMIA2) it is C_IFTHENELSE: a real choice point, so C_FASTCUT finds `fast_condition`
    # 0 and cuts it as C_CUT. PC still points at the operands, which C_IFTHENELSE reads.
    @label C_FASTCOND
    !truePrologFlag(ld, PLFLAG_VMI_BUILTIN) && @goto C_IFTHENELSE   # unlikely(!truePrologFlag(PLFLAG_VMI_BUILTIN))
    ld.slots[varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1] = consInt(
        ld.choices[ld.BFR].base
    )                                               # == C_IFTHEN
    cfc_skip = Int(PCc[PC + 1])
    PC += 2
    ld.fast_condition = PC + cfc_skip
    @goto next_instruction

    # PORT: pl-vmi.c C_FASTCUT
    @label C_FASTCUT
    if ld.fast_condition == 0
        @goto C_CUT
    end
    PC += 1
    ld.fast_condition = 0
    @goto next_instruction

    # PORT: pl-vmi.c I_CUTCHP
    # (pl-vmi.c:2930-2959 at the pin; LB4 b2, audit D-0363 item 2: `'$cut'`, prolog_cut_to/1's body)
    # DIVERGES: the argument holds the choice point's local-stack POSITION (`PL_unify_choice`,
    # src/pl-trace.jl), so `och = (Choice)((Word)lBase + i)` and `existingChoice(och)` are
    # `existingChoice(ld, i)`, the record or 0, and `c_cut` takes the position, as `C_CUT`'s;
    # `consTermRef(a)` is `pushWordAsTermRef` of the dereferenced argument, popped after the error (a
    # term reference is a slot here), as `callatmv_type_error`'s. No `DEBUG(MSG_CUT)`.
    @label I_CUTCHP
    cch_k, cch_w, cch_p = _deref_loc(ld, -(argFrameP(ld.frames[FR].base, 0) + 1))  # a = argFrameP(FR, 0); deRef(a)
    if cch_k == DU_VALUE && isTaggedIntW(cch_w)     # isTaggedInt(*a)
        cch_ch = existingChoice(ld, Int(valInt(cch_w)))     # och = (Choice)((Word)lBase + valInt(*a))
        if cch_ch == 0                              # if ( !existingChoice(och) )
            @SAVE_REGISTERS(QID)
            cch_t = pushWordAsTermRef(ld, (cch_k, cch_w, cch_p))
            PL_error(ld, ERR_EXISTENCE, mk_sym(T, :choice), cch_t)
            popTermRef(ld)
            @LOAD_REGISTERS(QID)
            @goto b_throw                           # THROW_EXCEPTION
        end
        cc_och = ld.choices[cch_ch].base            # VMH_GOTO(c_cut, och)
        @goto c_cut
    end
    @SAVE_REGISTERS(QID)
    cch_t = pushWordAsTermRef(ld, (cch_k, cch_w, cch_p))
    PL_error(ld, ERR_TYPE, mk_sym(T, :choice), cch_t)   # PL_error(…, ERR_TYPE, ATOM_choice, consTermRef(a))
    popTermRef(ld)
    @LOAD_REGISTERS(QID)
    @goto b_throw                                   # THROW_EXCEPTION

    # PORT: pl-vmi.c C_CUT
    # DIVERGES: the slot holds the choice point's position (above).
    # SYNC 11.0.4: ebcaef9c1 (the slot 0 of a choice point under a suspended call: here, in C_LCUT, C_LSCUT and C_DETTRUE).
    @label C_CUT
    cc_chref = ld.slots[varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1]
    cc_chref == word(0) && @goto tbl_illegal_cut
    cc_och = Int(valInt(cc_chref))
    PC += 1                                         # cannot be in macro!
    @goto c_cut

    # PORT: pl-vmi.c tbl_illegal_cut
    # SYNC 11.0.4: ebcaef9c1
    # A cut that prunes a call to an incomplete table: a cut in a frame resumed by tabling (FR_TBL_RESUMED) or a cut to a choice point slot
    # that holds 0 (`put_environment`).
    @label tbl_illegal_cut
    @SAVE_REGISTERS(QID)
    tbl_illegal_cut(ld, FR)
    @LOAD_REGISTERS(QID)
    @goto b_throw                                   # THROW_EXCEPTION

    # PORT: pl-vmi.c c_cut
    # DIVERGES: `och` is a position; the walk compares positions. The frames a choice point
    # protected are discarded and killed as upstream, and their records — with the choice points' —
    # are dropped when `lTop` is lowered (decision 3). Since V9g a cleanup frame cut away runs its
    # handler (`frameFinished`, `cut`); the stack never moves, so there is no re-basing after it.
    @label c_cut
    cc_ch = ld.BFR
    @assert ld.choices[cc_ch].base >= cc_och        # assert(BFR>=och)
    while ld.choices[cc_ch].base > cc_och
        cc_c = ld.choices[cc_ch]
        cc_fr2 = cc_c.frame
        while !in_continuation(ld, cc_fr2, FR, cc_c.parent)     # See (*)
            cc_f2 = ld.frames[cc_fr2]
            @assert cc_f2.clause !== nothing ||
                ((cc_f2.predicate::Definition{T}).flags & P_FOREIGN) != 0
            if (cc_f2.flags & FR_WATCHED) != 0
                ld.BFR = cc_ch
                @SAVE_REGISTERS(QID)
                frameFinished(ld, cc_fr2, FINISH_CUT)
                @LOAD_REGISTERS(QID)
                if ld.exception_term != 0
                    @goto b_throw                   # THROW_EXCEPTION
                end
            end
            discardFrame(ld, cc_fr2)
            killFrame(cc_f2)                        # kill for markPredicates()
            cc_fr2 = cc_f2.parent
        end
        # (CONT1, D-0424: a choice point BELOW the cutting frame — FR a continuation's frame,
        # `push_continuation`, pushed above it — stays below the new `lTop`: unlinked, see
        # `dropDeadRecords!`; the frames it protected are the ones `killFrame` killed above.)
        cc_c.base < ld.frames[FR].base && (cc_c.unlinked = true)
        if cc_c.parent != 0 && ld.choices[cc_c.parent].base == cc_och   # ch->parent == och
            DiscardMark(ld, cc_c.mark)
        end
        cc_ch = cc_c.parent
    end
    @assert ld.choices[cc_ch].base == cc_och        # assert(och == ch)
    ld.BFR = cc_ch
    if cc_och > ld.frames[FR].base                  # (void *)och > (void *)FR
        setLTop!(ld, cc_och + SIZEOF_CHOICE)        # lTop = (LocalFrame)(och+1)
    else
        cc_pred = ld.frames[FR].predicate::Definition{T}
        cc_nvar = if (cc_pred.flags & P_FOREIGN) != 0
            cc_pred.arity
        else
            Int(((ld.frames[FR].clause::ClauseRef{T}).clause::Clause{T}).variables)
        end
        setLTop!(ld, argFrameP(ld.frames[FR].base, cc_nvar))
    end
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)    # ARGP = argFrameP(lTop, 0)
    @goto next_instruction

    # PORT: pl-vmi.c C_LCUT
    # DIVERGES: the slot holds the choice point's position (see `C_IFTHENELSE`).
    @label C_LCUT
    cc_chref = ld.slots[varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1]
    cc_chref == word(0) && @goto tbl_illegal_cut
    cl_och = Int(valInt(cc_chref))
    PC += 1
    @goto c_lcut_cont

    # PORT: pl-vmi.c c_lcut_cont
    # DIVERGES: `och` is a position: the choice point made right after the mark — the
    # condition's own — is the one whose parent lies at it. A NULL `och` (`C_LSCUT` at the bottom
    # of the chain) is position 0.
    @label c_lcut_cont
    cl_ch = ld.BFR
    while cl_ch != 0
        cl_parent = ld.choices[cl_ch].parent
        if (cl_parent == 0 ? 0 : ld.choices[cl_parent].base) == cl_och  # ch->parent == och
            cc_och = ld.choices[cl_ch].base         # VMH_GOTO(c_cut, ch)
            @goto c_cut
        end
        cl_ch = cl_parent
    end
    @assert ld.choices[ld.BFR].base == cl_och       # assert(BFR == och): no choicepoint yet
    @goto next_instruction

    # PORT: pl-vmi.c C_LCUTIFTHEN
    @label C_LCUTIFTHEN
    @goto C_CUT

    # ── the soft-cut (pl-vmi.c), V9d ──────────────────────────────────────────────────────────────
    # PORT: pl-vmi.c C_SOFTIFTHEN
    @label C_SOFTIFTHEN
    @goto C_IFTHEN

    # PORT: pl-vmi.c C_SOFTIF
    # DIVERGES: the slot holds a POSITION (see `C_IFTHENELSE`) — here `lTop`, where `C_OR` is about
    # to make the condition's choice point.
    @label C_SOFTIF
    ld.slots[varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1] = consInt(ld.lTop) # C_SOFTCUT
    PC += 1
    @goto C_OR

    # PORT: pl-vmi.c C_SOFTCUT
    # DIVERGES: the slot holds a position, NEGATED once the soft-cut has run, as upstream negates
    # its term reference. The choice point taken out of the chain is marked `unlinked`: its record
    # stays in the pool while its stack region is in use (see `dropUnlinkedChoices!`), where
    # upstream leaves the struct on the local stack.
    @label C_SOFTCUT
    sc_slot = varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1
    PC += 1
    sc_ref = Int(valInt(ld.slots[sc_slot]))
    if sc_ref > 0
        sc_bfr = ld.BFR
        if ld.choices[sc_bfr].base == sc_ref        # bfr == ch
            ld.choices[sc_bfr].unlinked = true
            ld.BFR = ld.choices[sc_bfr].parent
            ld.slots[sc_slot] = consInt(-ld.choices[ld.BFR].base)   # -consTermRef(BFR)
        else
            while sc_bfr != 0 && ld.choices[sc_bfr].base >= sc_ref      # for(; bfr >= ch; …)
                sc_par = ld.choices[sc_bfr].parent
                if sc_par != 0 && ld.choices[sc_par].base == sc_ref     # bfr->parent == ch
                    ld.choices[sc_par].unlinked = true
                    ld.choices[sc_bfr].parent = ld.choices[sc_par].parent
                    ld.slots[sc_slot] = consInt(-ld.choices[ld.choices[sc_par].parent].base)
                    break
                end
                sc_bfr = sc_par
            end
        end
    end                                             # else: Already killed
    @goto next_instruction

    # PORT: pl-vmi.c C_SCUT
    @label C_SCUT
    @goto next_instruction

    # PORT: pl-vmi.c C_LSCUT
    # DIVERGES: the slot holds a position (see `C_SOFTCUT`); the choice point at it is found on the
    # chain, and its parent's position — 0 for none — is what `c_lcut_cont` cuts back to.
    @label C_LSCUT
    cc_chref = ld.slots[varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1]
    PC += 1
    cc_chref == word(0) && @goto tbl_illegal_cut
    ls_ref = Int(valInt(cc_chref))
    if ls_ref < 0
        ls_ref = -ls_ref
    end
    ls_ch = ld.BFR
    while ls_ch != 0 && ld.choices[ls_ch].base > ls_ref
        ls_ch = ld.choices[ls_ch].parent
    end
    @assert ls_ch != 0 && ld.choices[ls_ch].base == ls_ref "C_LSCUT: the slot's choice point is not on the chain"
    ls_par = ld.choices[ls_ch].parent
    cl_och = ls_par == 0 ? 0 : ld.choices[ls_par].base          # ch->parent
    @goto c_lcut_cont

    # PORT: pl-vmi.c C_END
    @label C_END
    @goto next_instruction

    # PORT: pl-vmi.c C_NOT
    @label C_NOT
    @goto C_IFTHENELSE

    # PORT: pl-vmi.c C_DET
    @label C_DET
    @goto C_IFTHENELSE

    # PORT: pl-vmi.c C_DETTRUE
    # DIVERGES: the slot holds the choice point's position (see `C_IFTHENELSE`), so `ch->parent ==
    # och` compares the parent's position. The block's own choice point, taken out of the chain while
    # its stack region stays in use (upstream lowers nothing here), is marked `unlinked`, as
    # `C_SOFTCUT`'s: the pools hold live records only (decision 3).
    @label C_DETTRUE
    cc_chref = ld.slots[varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1]
    cc_chref == word(0) && @goto tbl_illegal_cut
    cdt_och = Int(valInt(cc_chref))
    cdt_ch = ld.BFR
    cdt_parent = ld.choices[cdt_ch].parent
    if cdt_parent != 0 && ld.choices[cdt_parent].base == cdt_och    # ch->parent == och
        @assert ld.choices[cdt_ch].type == CHP_JUMP
        ld.choices[cdt_ch].unlinked = true
        ld.BFR = cdt_parent                         # BFR = och
        @assert PCc[PC + 1] == C_JMP                # assert(PC[1] == encode(C_JMP))
        PC += Int(PCc[PC + 2])
        PC += 3
        @goto next_instruction
    end
    @SAVE_REGISTERS(QID)
    det_goal_error(ld, FR, PC - 1, :nondet)
    @LOAD_REGISTERS(QID)
    if ld.exception_term != 0
        @goto b_throw                               # THROW_EXCEPTION
    end
    @goto C_CUT

    # PORT: pl-vmi.c C_DETFALSE
    @label C_DETFALSE
    @SAVE_REGISTERS(QID)
    det_goal_error(ld, FR, PC - 1, :fail)
    @LOAD_REGISTERS(QID)
    if ld.exception_term != 0
        @goto b_throw                               # THROW_EXCEPTION
    end
    @goto shallow_backtrack                         # BODY_FAILED

    # PORT: pl-vmi.c C_FAIL
    @label C_FAIL
    @goto shallow_backtrack                         # BODY_FAILED

    # PORT: pl-vmi.c C_VAR_N
    @label C_VAR_N
    cvn_vp = varFrameP(ld.frames[FR].base, Int(PCc[PC]))
    cvn_count = Int(PCc[PC + 1])
    PC += 2
    for cvn_i in 0:(cvn_count - 1)
        ld.slots[cvn_vp + cvn_i + 1] = word(0)      # setVar(*vp++)
    end
    @goto next_instruction

    # PORT: pl-vmi.c I_FAIL
    # With `vmi_builtin` false (`set_prolog_flag/2` and `debug/0` clear the flag) it calls `fail/0`
    # (pl-vmi.c:3155-3167 at 18168e629eab, VMIA2), looked up per call as upstream's `lookupDefinition`.
    @label I_FAIL
    if !truePrologFlag(ld, PLFLAG_VMI_BUILTIN)       # unlikely(!truePrologFlag(PLFLAG_VMI_BUILTIN))
        NFR = pushFrame!(ld, ld.lTop)               # NFR = lTop
        setNextFrameFlags(ld.frames[NFR], ld.frames[FR])
        DEF = lookupProcedure(mk_sym(T, :fail), 0, MODULE_system(gd)).definition  # lookupDefinition(FUNCTOR_fail0, MODULE_system)
        @goto normal_call
    end
    @goto shallow_backtrack                         # BODY_FAILED

    # PORT: pl-vmi.c I_TRUE
    # With `vmi_builtin` false it calls `true/0` (pl-vmi.c:3174-3185 at 18168e629eab, VMIA2), as I_FAIL.
    @label I_TRUE
    if !truePrologFlag(ld, PLFLAG_VMI_BUILTIN)       # unlikely(!truePrologFlag(PLFLAG_VMI_BUILTIN))
        NFR = pushFrame!(ld, ld.lTop)               # NFR = lTop
        setNextFrameFlags(ld.frames[NFR], ld.frames[FR])
        DEF = lookupProcedure(mk_sym(T, Symbol("true")), 0, MODULE_system(gd)).definition  # lookupDefinition(FUNCTOR_true0, MODULE_system)
        @goto normal_call
    end
    @goto next_instruction

    # ── the type tests (pl-vmi.c), V6b ────────────────────────────────────────────────────────────
    # PORT: pl-vmi.c I_VAR
    # DIVERGES: on the WORDS (L1c-6: `deRef2(varFrameP(FR, *PC++), p); canBind(*p)`, `_slot_can_bind`:
    # AV1b, an attributed variable is a variable). With `vmi_builtin` false it goes to `debug_pred1`
    # with `var/1` (pl-vmi.c:3194-3208 at 18168e629eab, VMIB1), as `TYPE_TEST`.
    @label I_VAR
    tt_p = varFrameP(ld.frames[FR].base, Int(PCc[PC]))   # Word p = varFrameP(FR, (int)*PC++)
    PC += 1
    if !truePrologFlag(ld, PLFLAG_VMI_BUILTIN)       # unlikely(!truePrologFlag(PLFLAG_VMI_BUILTIN))
        dp1_f = :var                                # VMH_GOTO(debug_pred1, FUNCTOR_var1, p)
        dp1_p = tt_p
        @goto debug_pred1
    end
    tt_v = _slot_can_bind(ld, tt_p + 1)             # deRef(p); canBind(*p)
    tt_v && @goto next_instruction
    @FASTCOND_FAILED

    # PORT: pl-vmi.c debug_pred1
    # DIVERGES: a helper label (pl-vmi.c:3210-3224 at 18168e629eab, VMIB1); its two arguments are the
    # locals `dp1_f` (the predicate's name, arity 1, for `FUNCTOR_var1` … `FUNCTOR_callable1`) and
    # `dp1_p` (the operand's slot position); the slot's word is copied into the argument
    # slot as `B_EQ_VV`'s branch copies it. The new frame is the record pushed at `lTop`, as
    # `debug_eq_vv`'s; the definition is looked up per call, as upstream's `lookupDefinition`.
    @label debug_pred1
    if isVar(ld.slots[dp1_p + 1])                   # if ( isVar(*p) )
        @ENSURE_GLOBAL_SPACE(1, :debug_pred1)
        globaliseVar!(ld, dp1_p + 1)
    end
    NFR = pushFrame!(ld, ld.lTop)                   # NFR = lTop
    setNextFrameFlags(ld.frames[NFR], ld.frames[FR])
    DEF = lookupProcedure(mk_sym(T, dp1_f), 1, MODULE_system(gd)).definition  # lookupDefinition(fpred, MODULE_system)
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.frames[NFR].base, 0), ph)    # ARGP = argFrameP(NFR, 0)
    _slot_copy!(ld, ARGP.pos + 1, dp1_p + 1)        # *ARGP++ = *p
    ARGP = _argp_add(ARGP, 1)
    @goto normal_call

    # PORT: pl-vmi.c I_NONVAR
    # DIVERGES: as `I_VAR`'s, with `nonvar/1` (pl-vmi.c:3229-3243 at 18168e629eab, VMIB1).
    @label I_NONVAR
    tt_p = varFrameP(ld.frames[FR].base, Int(PCc[PC]))   # Word p = varFrameP(FR, (int)*PC++)
    PC += 1
    if !truePrologFlag(ld, PLFLAG_VMI_BUILTIN)       # unlikely(!truePrologFlag(PLFLAG_VMI_BUILTIN))
        dp1_f = :nonvar                             # VMH_GOTO(debug_pred1, FUNCTOR_nonvar1, p)
        dp1_p = tt_p
        @goto debug_pred1
    end
    tt_v = _slot_can_bind(ld, tt_p + 1)             # deRef(p); !canBind(*p)
    !tt_v && @goto next_instruction
    @FASTCOND_FAILED

    # PORT: pl-vmi.c I_INTEGER
    @label I_INTEGER
    @TYPE_TEST(:integer, _isInteger_p)                  # TYPE_TEST(FUNCTOR_integer1, isInteger)

    # PORT: pl-vmi.c I_RATIONAL
    @label I_RATIONAL
    @TYPE_TEST(:rational, _isRational_p)                # TYPE_TEST(FUNCTOR_rational1, isRational)

    # PORT: pl-vmi.c I_FLOAT
    @label I_FLOAT
    @TYPE_TEST(:float, _isFloat_p)                      # TYPE_TEST(FUNCTOR_float1, isFloat)

    # PORT: pl-vmi.c I_NUMBER
    @label I_NUMBER
    @TYPE_TEST(:number, PL_is_number)                   # TYPE_TEST(FUNCTOR_number1, isNumber)

    # PORT: pl-vmi.c I_ATOMIC
    @label I_ATOMIC
    @TYPE_TEST(:atomic, PL_is_atomic)                   # TYPE_TEST(FUNCTOR_atomic1, isAtomic)

    # PORT: pl-vmi.c I_ATOM
    @label I_ATOM
    @TYPE_TEST(:atom, PL_is_atom)                       # TYPE_TEST(FUNCTOR_atom1, isTextAtom)

    # PORT: pl-vmi.c I_STRING
    @label I_STRING
    @TYPE_TEST(:string, _isString_p)                    # TYPE_TEST(FUNCTOR_string1, isString)

    # PORT: pl-vmi.c I_COMPOUND
    @label I_COMPOUND
    @TYPE_TEST(:compound, _isTerm_p)                    # TYPE_TEST(FUNCTOR_compound1, isTerm)

    # PORT: pl-vmi.c I_CALLABLE
    @label I_CALLABLE
    @TYPE_TEST(:callable, _isCallable_p)                # TYPE_TEST(FUNCTOR_callable1, isCallable)

    # ── arithmetic compiled inline (pl-vmi.c), V8 ─────────────────────────────────────────────────
    # PORT: pl-vmi.c A_ADD_FC
    # DIVERGES: since L1d step 4 the integer operand is the integer itself, as upstream's
    # `(intptr_t)*PC++`, and `B` is read on the WORDS: a tagged `*np` (`isTaggedInt`) gives
    # `r = valInt(*np) + add`, stored as `consInt(r)` when tagged, else as the `Int64` term (the
    # sum of a 57-bit and a portable small integer cannot overflow 64 bits). Writing the result's
    # slot is not a binding (decision 2), as upstream's `*rp = w`. With `vmi_builtin` false
    # (`set_prolog_flag/2` and `debug/0` clear the flag; pl-vmi.c:4101-4121 at 18168e629eab, VMIA2) it
    # builds `+(B, <int>)` on the global stack and calls `is/2`: `bArgVar(&expr[1], np)` (pl-fli.c:429,
    # B_ARGVAR's rule) is `_cell_link_lower!`, `globaliseFirstVar(rp)` a fresh cell referenced from
    # `A`'s slot. The `onchange` re-derivations of `np`
    # and `rp` have nothing to redo: `af_vi` and `af_rp` are slot positions, which a collection keeps.
    @label A_ADD_FC
    af_rp = varFrameP(ld.frames[FR].base, Int(PCc[PC]))                 # A =
    af_vi = varFrameP(ld.frames[FR].base, Int(PCc[PC + 1])) + 1         # B +
    af_add = reinterpret(Int64, PCc[PC + 2])                            # <int>: (intptr_t)*PC++
    PC += 3
    af_k, af_vw, _ = _deref_loc(ld, -af_vi)                             # deRef2(varFrameP(FR, *PC++), np)
    if !truePrologFlag(ld, PLFLAG_VMI_BUILTIN)       # unlikely(!truePrologFlag(PLFLAG_VMI_BUILTIN))
        @ENSURE_GLOBAL_SPACE(4, :A_ADD_FC)
        af_e = allocGlobalCells!(ld, 3)                                 # expr = gTop; gTop += 3
        ld.gstack[af_e] = _functor_plus(ld, 2)                          # expr[0] = FUNCTOR_plus2
        _cell_link_lower!(ld, af_e + 1, af_vi)                          # bArgVar(&expr[1], np)
        ld.gstack[af_e + 2] = consInt(af_add)                           # expr[2] = consInt(add)
        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)          # ARGP = argFrameP(lTop, 0)
        _slot_new_var!(ld, af_rp + 1)                                   # globaliseFirstVar(rp)
        _slot_copy!(ld, ARGP.pos + 1, af_rp + 1)                        # *ARGP++ = *rp
        ARGP = _argp_add(ARGP, 1)
        ld.slots[ARGP.pos + 1] = consPtr(af_e, TAG_COMPOUND | STG_GLOBAL)   # *ARGP++ = consCompound(expr)
        ARGP = _argp_add(ARGP, 1)
        NFR = pushFrame!(ld, ld.lTop)                                   # NFR = lTop
        DEF = gd.procedures_is2.definition                              # DEF = GD->procedures.is2->definition
        setNextFrameFlags(ld.frames[NFR], ld.frames[FR])
        @goto normal_call
    end
    if af_k == DU_VALUE && isTaggedIntW(af_vw)                          # isTaggedInt(*np)
        af_r = valInt(af_vw) + af_add
        if PLMINTAGGEDINT <= af_r <= PLMAXTAGGEDINT
            ld.slots[af_rp + 1] = consInt(af_r)                         # *rp = consInt(r)
        else
            setSlotValue!(ld, af_rp + 1, mk_gnd(T, af_r))               # put_int64(&w, r, 0)
        end
        @goto next_instruction
    end
    @SAVE_REGISTERS(QID)
    af_rc = false
    af_w = ph
    af_fid = PL_open_foreign_frame(ld)                  # Still needed?
    if af_fid != 0
        af_t = new_term_ref(ld)                         # pushWordAsTermRef(np)
        _slot_copy!(ld, af_t + 1, af_vi)                # (its word: dereferenced by the walk)
        af_n = _number_alloc!(ld)
        af_rc = evalExpression_cells(ld, af_t, af_n)
        if af_rc                                        # ensureWritableNumber: numbers are values
            af_rc = ar_add_si(ld, af_n, af_add)
            af_rc && (af_w = put_number(T, af_n))
        end
        _number_free!(ld, 1)                            # clearNumber(&n)
        PL_close_foreign_frame(ld, af_fid)
    end
    @LOAD_REGISTERS(QID)
    af_rc || @goto b_throw                              # THROW_EXCEPTION
    setSlotValue!(ld, varFrameP(ld.frames[FR].base, Int(PCc[PC - 3])) + 1, af_w)  # rp: may have shifted
    @goto next_instruction

    # ── arithmetic on the arithmetic stack (pl-vmi.c A_*), V8/AR1 ────────────────────────────────
    # The arithmetic stack is the local data's pool of numbers (`_number_alloc!`, pl-arith.jl); the
    # last number pushed is `ld.arith_numbers[ld.arith_top]`. DIVERGES (file-wide for these arms):
    # `AR_BEGIN`/`AR_END`/`AR_CLEANUP` hold no GMP context (Julia's GC frees a `BigInt`); what is left
    # of them is the rounding mode (the header of pl-arith.jl): `A_ENTER` keeps the mode found in
    # `ar_femode` and the top of the stack in `ar_base`, every end of an evaluation (`a_cmp`, `A_IS`,
    # `A_FIRSTVAR_IS`, `ar_throw`) puts the mode back, `ar_throw` also cuts the stack to `ar_base`
    # (upstream's `resetArithStack()` cuts it to the stack's base, below a caller's numbers too).
    #
    # ORIGINAL (AR1): the bodies that call out are `@noinline` functions (`_vmi_a_var!` .. `_vmi_a_firstvar_is!`, above the dispatch
    # tree), as T27's T_* bodies: the label reads its operand and calls its body, the `a_status` label takes the exit it returned.

    # PORT: pl-vmi.c AR_THROW_EXCEPTION as ar_throw
    # DIVERGES: a shared label (upstream's macro): stack and rounding mode as above, then `b_throw`.
    # DIVERGES (behavioural, corner case; assumed until Shivaji rules; dispatcher decision of 2026-11-13): the pin's AR_CLEANUP (pl-gmp.h
    # :281-286 and :312-315 at 18168e62) puts back `__PL_ar_ctx.femode` when it is not FE_NOTSET, and `A_ROUNDTOWARDS_A/V` (pl-vmi.c
    # :4009, :4026) store `fegetround()` into that field, the mode BEFORE the roundtoward that ran last; AR_END (:276-280, a no-op
    # for the mode) restores nothing. So after an error thrown inside a NESTED roundtoward the pin leaves the OUTER roundtoward's
    # mode set (probed: `_ is roundtoward(roundtoward(1/0, to_zero), to_positive)` caught, then `Y is 1/3.0` with the flag at
    # to_nearest prints 0.33333333333333337; a single roundtoward, or an error before the inner one ran, leaks nothing). The kernel
    # keeps the ENTRY mode in `ar_femode` (A_ENTER) and puts it back at every end, and A_ENTER sets the flag's mode per evaluation
    # (the model of pl-arith.jl's header), so that leak is not reproduced: its answer is 0.3333333333333333. Pinned both ways by
    # the rows k0/k1 of test/core_lang/test_arith_roundopt_swipl.jl; no change of the model.
    @label ar_throw
    ld.arith_top = ar_base                              # resetArithStack()
    fegetround() != ar_femode && fesetround(ar_femode)  # AR_CLEANUP()
    @goto b_throw                                       # THROW_EXCEPTION

    # PORT: pl-vmi.c A_ENTER
    # DIVERGES: the mode the `float_rounding` flag names is set here, where `evalExpression` sets it
    # (pl-arith.jl `evalExpression_cells`); `AR_END` puts the mode found back.
    # DIVERGES (a Julia exception, corner case): an exception that is not a Prolog error (a `BoundsError`, an `InterruptException`, a
    # `NotPortedError` raised inside `ar_func_n`) between this label and the end of the A_* sequence leaves a non-nearest hardware mode
    # set until the next `A_ENTER` or `evalExpression_cells` scope (that one has a `finally`); only `ar_throw` and the ends of
    # `a_cmp`, `A_IS`, `A_FIRSTVAR_IS` put the mode back. The pin has no such exception: its error paths are `ar_throw`'s.
    @label A_ENTER
    ar_base = ld.arith_top
    ar_femode = fegetround()                            # __PL_ar_ctx.femode, kept
    ar_mode = Int(ld.arith_f_flags & FLT_ROUND_MASK)
    ar_mode != Int(FLT_ROUND_NEAREST) && set_rounding(ar_mode)
    @goto next_instruction

    # PORT: pl-vmi.c A_INTEGER
    @label A_INTEGER
    ai_n = _number_alloc!(ld)                           # allocArithStack()
    ai_n.i = reinterpret(Int64, PCc[PC])                # (scode) *PC++
    ai_n.type = V_INTEGER
    PC += 1
    @goto next_instruction

    # PORT: pl-vmi.c A_MPZ
    # DIVERGES: the operand is a literal (src/pl-vmi.jl), the integer as a value term: `get_rational`.
    @label A_MPZ
    get_rational(PCl[PCc[PC]], _number_alloc!(ld))      # get_mpz_from_code()
    PC += 1
    @goto next_instruction

    # PORT: pl-vmi.c A_MPQ
    # DIVERGES: as `A_MPZ`: the rational as a value term.
    @label A_MPQ
    get_rational(PCl[PCc[PC]], _number_alloc!(ld))      # get_mpq_from_code()
    PC += 1
    @goto next_instruction

    # PORT: pl-vmi.c A_DOUBLE
    # DIVERGES: the operand is a literal, the float as a value term: `get_number` (`cpDoubleData`).
    @label A_DOUBLE
    get_number(PCl[PCc[PC]], _number_alloc!(ld))
    PC += 1
    @goto next_instruction

    # PORT: pl-vmi.c A_VAR
    @label A_VAR
    av_off = Int(PCc[PC])
    PC += 1
    @A_VAR_TAGGED_INT(av_off)
    @goto a_var_n

    # PORT: pl-vmi.c A_VAR0
    @label A_VAR0
    av_off = Int(VAROFFSET(0))
    @A_VAR_TAGGED_INT(av_off)
    @goto a_var_n

    # PORT: pl-vmi.c A_VAR1
    @label A_VAR1
    av_off = Int(VAROFFSET(1))
    @A_VAR_TAGGED_INT(av_off)
    @goto a_var_n

    # PORT: pl-vmi.c A_VAR2
    @label A_VAR2
    av_off = Int(VAROFFSET(2))
    @A_VAR_TAGGED_INT(av_off)
    @goto a_var_n

    # PORT: pl-vmi.c a_var_n
    # DIVERGES: on the WORDS (`_deref_loc`): a tagged integer, a value-table integer or rational and a float are
    # pushed without a term (`get_rational`); anything else is evaluated (`evalExpression_cells` on a
    # fresh term reference, as `A_ADD_FC`'s slow path) into the number pushed. `lTop` is raised past
    # the argument `is/2` has written (`B_VAR`), as upstream's `argFrameP(lTop, 1)`, so the term
    # reference does not overwrite it.
    @label a_var_n
    ts_st = _vmi_a_var!(ld, QID, FR, ARGP, PCc, PCl, PC, av_off)   # outlined (AR1)
    ts_st == _TS_NEXT || @goto a_status
    @goto next_instruction

    # PORT: pl-vmi.c A_FUNC0
    @label A_FUNC0
    afn_fn = Int(PCc[PC])
    PC += 1
    afn_an = 0
    @goto common_an

    # PORT: pl-vmi.c A_FUNC1
    @label A_FUNC1
    afn_fn = Int(PCc[PC])
    PC += 1
    afn_an = 1
    @goto common_an

    # PORT: pl-vmi.c A_FUNC2
    @label A_FUNC2
    afn_fn = Int(PCc[PC])
    PC += 1
    afn_an = 2
    @goto common_an

    # PORT: pl-vmi.c A_FUNC
    @label A_FUNC
    afn_fn = Int(PCc[PC])                               # the function's index (`indexArithFunction`)
    afn_an = Int(PCc[PC + 1])                           # #args
    PC += 2
    @goto common_an

    # PORT: pl-vmi.c common_an
    # DIVERGES: `ar_func_n` (pl-arith.jl) works on the pooled stack and moves the result to the place
    # of the first argument.
    @label common_an
    ts_st = _vmi_a_func!(ld, QID, FR, ARGP, PCc, PCl, PC, afn_fn, afn_an)   # outlined (AR1)
    ts_st == _TS_NEXT || @goto a_status
    @goto next_instruction

    # PORT: pl-vmi.c A_ROUNDTOWARDS_A
    # DIVERGES: the mode found is the number pushed (`fegetround()`, a raw `FE_*` value `ar_roundtoward`
    # puts back); the operand is the `FLT_ROUND_*` value `set_rounding` takes.
    @label A_ROUNDTOWARDS_A
    art_n = _number_alloc!(ld)
    art_n.i = Int64(fegetround())                       # n->value.i = ctx.femode = fegetround()
    art_n.type = V_INTEGER
    set_rounding(Int(PCc[PC]))                          # set_rounding(mode)
    PC += 1
    @goto next_instruction

    # PORT: pl-vmi.c A_ROUNDTOWARDS_V
    # DIVERGES: the variable is read on the words. An operand that is no mode is `domain_error(round, M)` for an
    # atom, else `type_error(atom, M)`, which `PL_error` makes an instantiation error for an unbound `M`.
    @label A_ROUNDTOWARDS_V
    arv_slot = Int(PCc[PC])
    PC += 1
    ts_st = _vmi_a_roundtowards_v!(ld, QID, FR, ARGP, PCc, PCl, PC, arv_slot)   # outlined (AR1)
    ts_st == _TS_NEXT || @goto a_status
    @goto next_instruction

    # PORT: pl-vmi.c A_ADD
    # DIVERGES: the operands are the top two of the pool: `argv+1` the last pushed, `argv` below it; the
    # result is computed in a record above them, then moved to the place of `argv`.
    @label A_ADD
    ts_st = _vmi_a_add!(ld, QID, FR, ARGP, PCc, PCl, PC)   # outlined (AR1)
    ts_st == _TS_NEXT || @goto a_status
    @goto next_instruction

    # PORT: pl-vmi.c A_MUL
    # DIVERGES: as `A_ADD`.
    @label A_MUL
    ts_st = _vmi_a_mul!(ld, QID, FR, ARGP, PCc, PCl, PC)   # outlined (AR1)
    ts_st == _TS_NEXT || @goto a_status
    @goto next_instruction

    # PORT: pl-vmi.c A_LT
    @label A_LT
    ac_what = LT
    @goto a_cmp

    # PORT: pl-vmi.c A_LE
    @label A_LE
    ac_what = LE
    @goto a_cmp

    # PORT: pl-vmi.c A_GT
    @label A_GT
    ac_what = GT
    @goto a_cmp

    # PORT: pl-vmi.c A_GE
    @label A_GE
    ac_what = GE
    @goto a_cmp

    # PORT: pl-vmi.c A_EQ
    @label A_EQ
    ac_what = EQ
    @goto a_cmp

    # PORT: pl-vmi.c A_NE
    @label A_NE
    ac_what = NE
    @goto a_cmp

    # The macros `CMP_FAST` and `CMP` of pl-vmi.c are this label too.
    # PORT: pl-vmi.c a_cmp_out as a_cmp
    # DIVERGES: the macros `CMP`/`CMP_FAST` are one shared label with the comparison in `ac_what`
    # (the `LT .. NE` of pl-arith.jl): equal types `V_INTEGER`/`V_FLOAT` compare directly (a NaN: `<`, `==`
    # false, `!=` true, as C's), anything else through `ar_compare`; the two numbers are the top two of
    # the pool, `n1` below `n2` (`n1` was pushed first, the left operand). `a_cmp_out`: pop both,
    # `AR_END` puts the rounding mode back, success goes on, failure is `FASTCOND_FAILED`.
    @label a_cmp
    ts_st = _vmi_a_cmp!(ld, ac_what, ar_femode)         # outlined (AR1)
    ts_st == _TS_NEXT || @goto a_status
    @goto next_instruction

    # PORT: pl-vmi.c A_CMP_VV
    # (`A_CMP_VV <cmp> <var1> <var2>` and `A_CMP_VI <cmp> <var> <int>` compile `Var1 <cmp> Var2` and `Var <cmp> SmallInt`: small
    # integers are compared inline, anything else by a_cmp_slow, which evaluates the arguments as `compareNumbers` does for the predicates)
    @label A_CMP_VV
    acp_1 = _deref_loc(ld, -(varFrameP(ld.frames[FR].base, Int(PCc[PC + 1])) + 1))   # deRef(p1)
    acp_2 = _deref_loc(ld, -(varFrameP(ld.frames[FR].base, Int(PCc[PC + 2])) + 1))   # deRef(p2)
    if acp_1[1] == DU_VALUE && isTaggedIntW(acp_1[2]) && acp_2[1] == DU_VALUE &&
        isTaggedIntW(acp_2[2])
        acp_rc = CMP_SMALLINT(Int(PCc[PC]), valInt(acp_1[2]), valInt(acp_2[2]))
        PC += 3
        acp_rc && @goto next_instruction
        @FASTCOND_FAILED
    end
    acp_isvv = true
    @goto a_cmp_slow

    # PORT: pl-vmi.c A_CMP_VI
    @label A_CMP_VI
    acp_1 = _deref_loc(ld, -(varFrameP(ld.frames[FR].base, Int(PCc[PC + 1])) + 1))   # deRef(p1)
    if acp_1[1] == DU_VALUE && isTaggedIntW(acp_1[2])
        acp_rc = CMP_SMALLINT(
            Int(PCc[PC]), valInt(acp_1[2]), reinterpret(Int64, PCc[PC + 2])
        )
        PC += 3
        acp_rc && @goto next_instruction
        @FASTCOND_FAILED
    end
    acp_isvv = false
    @goto a_cmp_slow

    # PC points at the <cmp> argument of A_CMP_VV or A_CMP_VI.
    # PORT: pl-vmi.c a_cmp_slow
    @label a_cmp_slow
    acp_rc = _vmi_a_cmp_slow!(ld, QID, FR, ARGP, PCc, PCl, PC, acp_isvv)   # outlined, as the A_* bodies (AR1)
    PC += 3
    acp_rc && @goto next_instruction
    ld.exception_term != 0 && @goto b_throw             # THROW_EXCEPTION
    @FASTCOND_FAILED

    # PORT: pl-vmi.c A_IS
    # DIVERGES: the left operand's cell is the slot `B_VAR` wrote (`argFrameP(lTop, 0)`), read on the
    # WORDS: the number is made a term (`put_number`, no global stack to ensure) and unified with it by
    # `_unify_const_loc`, which binds an unbound or attributed variable and compares anything else by SWI's
    # identity (a compound fails); upstream's own branches for a bound left operand (`get_rational`
    # and `cmpNumbers` for a rational, the bit comparison of a float, else false) are that comparison.
    # `put_number` cannot fail or raise here (no `rc`, no `THROW_EXCEPTION`).
    @label A_IS
    ais_pos = argFrameP(ld.lTop, 0)
    ARGP = argp_t{T}(ARGP_SLOT, ais_pos, ph)            # ARGP = argFrameP(lTop, 0)
    ts_st = _vmi_a_is!(ld, ais_pos, ar_femode)          # outlined (AR1)
    ts_st == _TS_NEXT || @goto a_status
    @goto next_instruction

    # PORT: pl-vmi.c A_FIRSTVAR_IS
    # DIVERGES: `put_number` returns the term (as `A_IS`: no `rc`, no `THROW_EXCEPTION`); the first
    # variable's slot is set (`*varFrameP(FR, *PC++) = w`).
    @label A_FIRSTVAR_IS
    afv_slot = Int(PCc[PC])
    PC += 1
    ts_st = _vmi_a_firstvar_is!(ld, FR, afv_slot, ar_femode)   # outlined (AR1)
    ts_st == _TS_NEXT || @goto a_status
    @goto next_instruction

    # ORIGINAL (AR1): the exit an outlined A_* body took (`_TS_*`, see `_vmi_a_var!`), to the label upstream's macro names.
    @label a_status
    ts_st == _TS_AR_THROW && @goto ar_throw             # AR_THROW_EXCEPTION
    ts_st == _TS_BODY_FAILED && @goto shallow_backtrack  # BODY_FAILED
    ts_st == _TS_CHECK_WAKEUP && @goto check_wakeup     # CHECK_WAKEUP
    if ts_st == _TS_FASTCOND_FAILED
        @FASTCOND_FAILED
    end
    @goto next_instruction

    # ── supervisors (pl-vmi.c) ────────────────────────────────────────────────────────────────────
    # PORT: pl-vmi.c S_VIRGIN
    # The profiler's `profSetHandle` since VMID1 (pl-vmi.c:3337-3340 at
    # swipl-devel 18168e629eab); the node pointer is an index (src/pl-prof.jl file-wide 1), so the node is read through `prof_node_at`.
    @label S_VIRGIN
    ts_st = _vmi_s_virgin!(gd, ld, QID, FR, ARGP, PCc, PCl, PC, DEF)   # the body (S13LOOP2: outlined)
    @goto c_status                                  # the new supervisor, or depart_or_retry_continue

    # PORT: pl-vmi.c S_UNDEF
    # DIVERGES: the `CHP_DEBUG` choice point is pushed as upstream pushes it; only the debugger's
    # retry reads it, and `b_throw` discards it. (The context is qualified as
    # upstream's since V5c: src/pl-error.jl.)
    @label S_UNDEF
    ts_st = _vmi_s_undef!(gd, ld, QID, FR, ARGP, PCc, PCl, PC, DEF)   # the body (S13LOOP: outlined)
    @goto c_status

    # PORT: pl-vmi.c S_STATIC
    # SYNC: 11.1.0 c2d5bf21c. The arguments of the frame are above `lTop`: `firstClauseVM!` only sets `lTop` above them if it needs the
    # general clause selection. It is set here if there is no clause or the stack must grow, and finally to the top of the frame. Atom GC
    # scans above `lTop` for this reason (`markAtomsOnLocalStack`, src/pl-gcdriver.jl).
    # `chp` is the local data's scratch
    # `clause_choice` where upstream's is on the C stack. With no clause, a frame that must not fail
    # (`FR_DETGUARD`, since V9f) gets upstream's `CHP_DEBUG` choice point, as every frame does
    # with the debugger on (S13TRC1).
    @label S_STATIC
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.frames[FR].base, 0), ph)

    ss_chp = ld.chp_scratch
    ss_chp.cref = nothing
    ss_chp.key = word(0)
    ss_cl = firstClauseVM!(
        ld, argv_frame(ld, ARGP.pos), generationFrame(ld.frames[FR]), DEF, ss_chp
    )
    if ss_cl === nothing
        setLTop!(ld, argFrameP(ld.frames[FR].base, DEF.arity))  # lTop = (LocalFrame)argFrameP(FR, DEF->functor->arity)
        if ld.debugstatus_debugging ||
            (ld.frames[FR].flags & (FR_SSU_DET | FR_DET | FR_DETGUARD)) != 0
            newChoice(ld, CHP_DEBUG, FR)
        end
        @goto deep_backtrack                        # FRAME_FAILED
    end

    ss_clause = ss_cl.clause::Clause{T}
    PCc = ss_clause.codes
    PCl = ss_clause.literals
    PC = 1
    ss_ltop = ARGP.pos + Int(ss_clause.variables)   # ltop = ARGP + cl->value.clause->variables
    if ss_ltop > ld.lMax || !f_hasSpace(ss_ltop, ld.lMax, LOCAL_MARGIN, 1)
        setLTop!(ld, argFrameP(ld.frames[FR].base, DEF.arity))  # lTop = (LocalFrame)argFrameP(FR, DEF->functor->arity)
        @SAVE_REGISTERS(QID)
        ss_rc = growLocalSpace(ld, LOCAL_MARGIN + Int(ss_clause.variables), ALLOW_SHIFT)
        @LOAD_REGISTERS(QID)
        if ss_rc != BOOLEX_TRUE
            raiseStackOverflow(ld, ss_rc)
            @goto b_throw                           # THROW_EXCEPTION
        end
        ss_ltop = ARGP.pos + Int(ss_clause.variables)
    end
    ld.frames[FR].clause = ss_cl                    # CL = cl
    setLTop!(ld, ss_ltop)                           # lTop = (LocalFrame)ltop

    if ss_chp.cref !== nothing
        ss_ch = newChoice(ld, CHP_CLAUSE, FR)
        ss_v = ld.choices[ss_ch].value_clause       # ch->value.clause = chp
        ss_v.cref = ss_chp.cref
        ss_v.key = ss_chp.key
    elseif ld.debugstatus_debugging                 # else if ( debugstatus.debugging )
        newChoice(ld, CHP_DEBUG, FR)
    end

    UMODE = uread
    @goto next_instruction

    # PORT: pl-vmi.c S_DYNAMIC
    @label S_DYNAMIC
    # enterDefinition(DEF): (void)0 upstream (pl-incl.h:1347)
    @goto S_STATIC                                  # SEPARATE_VMI1; VMI_GOTO(S_STATIC)

    # PORT: pl-vmi.c S_THREAD_LOCAL
    # (pl-vmi.c:3499-3508 at 18168e629eab.) `assert(DEF->codes)` is the field's type here: `codes` is always a vector.
    @label S_THREAD_LOCAL
    DEF = getLocalProcDefinition(gd, ld, DEF)
    setFramePredicate(ld.frames[FR], DEF)
    setGenerationFrame(gd, ld, FR)
    PCc = DEF.codes                                 # PC = DEF->codes
    PCl = gd.no_literals
    PC = 1
    @goto next_instruction

    # PORT: pl-vmi.c S_INCR_DYNAMIC
    # (pl-vmi.c:3522-3553 at 18168e629eab; TAB1 TB6.) The supervisor of an incremental dynamic predicate: while a table with an
    # IDG node is current, add the edge from it to this call's dynamic table (`'\$idg_add_dyncall'/1` in C), then `S_STATIC`.
    # DIVERGES: the code between `SAVE_REGISTERS` and `LOAD_REGISTERS` is `incr_dynamic_call` (src/pl-tabling.jl), as
    # `S_TABLED` calls `tbl_complete_answer_clause`; `idg_current` is the read of `LD->tabling.idg_current` and `symbol_trie`.
    @label S_INCR_DYNAMIC
    # enterDefinition(DEF): (void)0 upstream (pl-incl.h:1347)
    if (sid_ctrie = idg_current(ld)) !== nothing && sid_ctrie.IDG !== nothing
        setLTop!(ld, argFrameP(ld.frames[FR].base, DEF.arity))   # lTop = (LocalFrame)argFrameP(FR, DEF->functor->arity)
        @SAVE_REGISTERS(QID)
        incr_dynamic_call(ld, DEF, FR, sid_ctrie)
        @LOAD_REGISTERS(QID)
        ld.exception_term != 0 && @goto b_throw     # THROW_EXCEPTION
    end
    @goto S_STATIC                                  # VMI_GOTO(S_STATIC)

    # PORT: pl-vmi.c S_MULTIFILE
    @label S_MULTIFILE
    @goto S_STATIC                                  # SEPARATE_VMI2; VMI_GOTO(S_STATIC)

    # PORT: pl-vmi.c S_TRUSTME
    # DIVERGES: the operand indexes the supervisor's clause-reference table (`codes_crefs`).
    @label S_TRUSTME
    # (WRAP1: after `S_WRAP` the running supervisor is the closure's, so its table is found by `supervisor_crefs`)
    tc_cref = supervisor_crefs(gd, DEF, PCc)[Int(PCc[PC])]   # code2ptr(ClauseRef, *PC++)
    PC += 1
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.frames[FR].base, 0), ph)
    @goto TRUST_CLAUSE

    # PORT: pl-vmi.c TRUST_CLAUSE
    # DIVERGES: a helper label where upstream's is a macro; its argument is `tc_cref`.
    @label TRUST_CLAUSE
    UMODE = uread
    ld.frames[FR].clause = tc_cref                  # CL = cref
    tc_clause = tc_cref.clause::Clause{T}
    setLTop!(ld, ARGP.pos + Int(tc_clause.variables))
    @ENSURE_LOCAL_SPACE(LOCAL_MARGIN)
    ld.debugstatus_debugging && newChoice(ld, CHP_DEBUG, FR)        # if ( debugstatus.debugging ) newChoice(CHP_DEBUG, FR)
    PCc = tc_clause.codes
    PCl = tc_clause.literals
    PC = 1
    @goto next_instruction

    # PORT: pl-vmi.c S_LIST
    # DIVERGES: the operands index `codes_crefs`; a `$expr/3` argument goes to `S_STATIC` as an unbound
    # one does — it can unify with a list-cell clause child by child (Q2; user, 2026-10-05). Decided
    # on the WORDS (L1c): `isList(*k)` is the functor word `FUNCTOR_dot2`, `isNil(*k)` the word of
    # `[]`; a value with no word form is neither: FRAME_FAILED.
    @label S_LIST
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.frames[FR].base, 0), ph)
    sl_d, sl_w = _argp_deref_word(ld, _argp_add(ARGP, Int(PCc[PC])))   # deRef2(ARGP+PC[0], k)
    if sl_d == DREF_CELL || sl_d == DREF_ATTVAR     # canBind(*k) (an attributed variable: AV1)
        PCc = DEF.code_data.staticp                 # PC = SUPERVISOR(staticp) + 1
        PC = 2
        @goto S_STATIC
    elseif sl_d == DREF_WORD
        if _is_gcompound(sl_w)
            sl_f = ld.gstack[valPtr(sl_w)]
            if sl_f == dot_f                        # isList(*k)
                tc_cref = supervisor_crefs(gd, DEF, PCc)[Int(PCc[PC + 2])]
                PC += 3
                @goto TRUST_CLAUSE
            elseif nameFunctor(ld.functors, sl_f) == ld.atom_dexpr &&
                arityFunctor(ld.functors, sl_f) == 3                # a `$expr/3` (Q2)
                PCc = DEF.code_data.staticp
                PC = 2
                @goto S_STATIC
            end
        elseif sl_w == nil_w                        # isNil(*k)
            tc_cref = supervisor_crefs(gd, DEF, PCc)[Int(PCc[PC + 1])]
            PC += 3
            @goto TRUST_CLAUSE
        end
        @goto deep_backtrack                        # FRAME_FAILED
    end
    @goto deep_backtrack                            # (a value with no word form) FRAME_FAILED

    # PORT: pl-vmi.c S_SSU_DET
    # The prefix `chainPredicateSupervisor` puts before an SSU predicate's supervisor (since SSU1): the
    # frame must not fail — `ssu_or_det_failed` raises the matching-rule error — until `I_SSU_COMMIT`
    # or a cut clears the flag.
    @label S_SSU_DET
    ld.frames[FR].flags |= FR_SSU_DET               # setLocal(FR, FR_SSU_DET)
    @goto next_instruction

    # PORT: pl-vmi.c S_DET
    # The prefix `chainPredicateSupervisor` puts before a `det/1` predicate's supervisor (since SSU1b,
    # `P_DET`): the frame's exit and failure are checked by `determinism_error`. The tests that read
    # `FR_DET` (with `FR_DETGUARD`) were ported with V9f: `frameFailed`, the exit paths, `I_DEPART`'s
    # last-call test.
    @label S_DET
    ld.frames[FR].flags |= FR_DET                   # setLocal(FR, FR_DET)
    @goto next_instruction

    # PORT: pl-vmi.c S_MQUAL
    # (pl-vmi.c:3706-3718 at the pin; MOD4.) The prefix `chainPredicateSupervisor` puts before the
    # supervisor of a transparent meta-predicate, one per meta-argument: qualify it with the frame's
    # context module — part of the supervisor, before the first choice point.
    # DIVERGES: the operand is the argument's frame offset (`VAROFFSET(i)`), as upstream's; the slot is
    # `varFrameP(FR, arg)`'s (`m_qualify_argument`).
    @label S_MQUAL
    mq_arg = Int(PCc[PC])                           # int arg = (int)*PC++
    PC += 1
    @SAVE_REGISTERS(QID)
    mq_rc = m_qualify_argument(gd, ld, FR, mq_arg)
    @LOAD_REGISTERS(QID)
    mq_rc || @goto b_throw                          # if ( !rc ) THROW_EXCEPTION
    @goto next_instruction

    # PORT: pl-vmi.c S_LMQUAL
    # (pl-vmi.c:3721-3734 at the pin; MOD4.) The last `S_MQUAL`; then the frame runs in its predicate's
    # module, so the clause's unqualified calls refer to the definition module again.
    @label S_LMQUAL
    lmq_arg = Int(PCc[PC])                          # int arg = (int)*PC++
    PC += 1
    @SAVE_REGISTERS(QID)
    lmq_rc = m_qualify_argument(gd, ld, FR, lmq_arg)
    @LOAD_REGISTERS(QID)
    lmq_rc || @goto b_throw                         # if ( !rc ) THROW_EXCEPTION
    setContextModule!(ld.frames[FR], (ld.frames[FR].predicate::Definition{T}).module_)  # setContextModule(FR, FR->predicate->module)
    @goto next_instruction

    # PORT: pl-vmi.c S_WRAP
    # (pl-vmi.c:3560-3578 at the pin; TAB1-min T3.) The supervisor of a closure's copy of a wrapped predicate: take the wrapped
    # predicate's own supervisor (creating it when it is still `S_VIRGIN`) and continue in it with the frame's predicate set to
    # the wrapped one.
    # DIVERGES: the closure is found by the copy's `impl_foreign_function` (its number in `gd.closure_refs`, set by
    # `unify_closure`), where upstream reads the `impl.wrapped` member of the union in place; `createSupervisor` returns the code and its
    # side table, both stored in the closure by `_create_wrapped_supervisor!` (src/pl-supervisor.jl), which holds the lock.
    @label S_WRAP
    ts_st = _vmi_s_wrap!(gd, ld, QID, FR, ARGP, PCc, PCl, PC, DEF)   # the body (S13LOOP2: outlined)
    @goto c_status                                  # NEXT_INSTRUCTION in the wrapped predicate's supervisor

    # PORT: pl-vmi.c S_CALLWRAPPER
    # (pl-vmi.c:3624-3632 at the pin; TAB1-min T3.) The supervisor `'$c_wrap_predicate'/5` installs on a wrapped predicate: run the
    # wrapper clause the first operand names (`TRUST_CLAUSE`), with the frame's predicate set to that clause's predicate.
    # DIVERGES: the first operand indexes the running supervisor's side table (`supervisor_crefs`, as `S_TRUSTME`'s); the
    # other two operands (the closure atom, the wrapper's name) are laid out as `wrapper_vmi`'s caller writes them
    # (src/pl-wrap.jl) and skipped.
    @label S_CALLWRAPPER
    tc_cref = supervisor_crefs(gd, DEF, PCc)[Int(PCc[PC])]   # ClauseRef cref = code2ptr(ClauseRef, *PC)
    PC += 3
    ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.frames[FR].base, 0), ph)
    DEF = (tc_cref.clause::Clause{T}).predicate     # FR->predicate = DEF = cref->value.clause->predicate
    setFramePredicate(ld.frames[FR], DEF)
    @goto TRUST_CLAUSE

    # PORT: pl-vmi.c S_TABLED
    # (pl-vmi.c:3644-3665 at the pin; TAB1-min T3.) The supervisor of the `table` wrapper of a variant tabled predicate: when its
    # table is complete (`tbl_complete_answer_clause`) run the answer trie as `trie_gen_compiled/2` in this frame, else continue as
    # `S_CALLWRAPPER`, calling `start_tabling/3`.
    # (TB3b: pl-vmi.c:3646-3668 at 18168e62.)
    # DIVERGES: `tbl_complete_answer_clause` gets the frame (upstream reads the saved registers); the clause reference is an atom
    # word; the single-answer path jumps to the VMH `trie_gen_single` (after `trie_gen_type_error`) with the answer node
    # `trie_single_value_node(symbol_trie(gd, st_clref))` and its trie (the node id is a node of that trie); the path is reached only
    # through `tbl_single_answer`, which needs an IDG node (TB6).
    @label S_TABLED
    ld.debugstatus_debugging && @goto S_CALLWRAPPER # if ( unlikely(debugstatus.debugging) ) VMI_GOTO(S_CALLWRAPPER)
    ts_st = _vmi_s_tabled!(gd, ld, QID, FR, ARGP, PCc, PCl, PC, DEF)   # the body (S13LOOP2: outlined)
    if ts_st != _CS_DONE
        DEF = ld.frames[FR].predicate::Definition{T}   # DEF = GD->procedures.trie_gen_compiled2->definition
        @goto c_status                              # TRUST_CLAUSE, exit_checking_wakeup, FRAME_FAILED, or THROW_EXCEPTION
    end
    @LOAD_REGISTERS(QID)
    @goto S_CALLWRAPPER                             # VMI_GOTO(S_CALLWRAPPER)

    # ── deterministic foreign calls (pl-vmi.c; V5a2, decision 5) ─────────────────────────────────
    # PORT: pl-vmi.c I_FCALLDETVA
    # DIVERGES: the operand is the built-in's index in the dispatch table (src/pl-ext.jl), called by
    # `_fcall_va` where upstream calls through the pointer; `FNDET_CONTEXT` is the query record's
    # (see `foreign_context`). `VMH_GOTO(I_FEXITDET, rc)` is the helper's argument and a jump.
    @label I_FCALLDETVA
    fv_i = Int(PCc[PC])
    PC += 1
    fv_h0 = argFrameP(ld.frames[FR].base, 0)        # consTermRef(argFrameP(FR, 0))
    vmi_fopen(ld, FR, DEF)                          # inline I_FOPEN
    fv_ctx = ld.queries[QueryFromQid(ld, QID)].fndet_context
    fv_ctx.control = FRG_FIRST_CALL
    fv_ctx.context = UInt(0)
    fv_ctx.predicate = DEF
    @SAVE_REGISTERS(QID)
    fexitdet_rc = _fcall_va(fv_i, ld, fv_h0, DEF.arity, fv_ctx)
    @goto helper_I_FEXITDET

    # PORT: pl-vmi.c I_FCALLDET0
    # DIVERGES: as `I_FCALLDET1`; upstream's `(*f)()` takes no argument, and does not step past the
    # `I_FEXITDET` word (the exit reloads PC from the frame, so the step is not observable).
    @label I_FCALLDET0
    fd_i = Int(PCc[PC])
    PC += 1
    vmi_fopen(ld, FR, DEF)                          # inline I_FOPEN
    @SAVE_REGISTERS(QID)
    fexitdet_rc = _fcall_det(fd_i, ld, argFrameP(ld.frames[FR].base, 0))
    @goto helper_I_FEXITDET

    # PORT: pl-vmi.c FCALL_DETN as I_FCALLDET1
    # DIVERGES: one label per instruction, all calling `_fcall_det`, whose leaf for each FRG built-in
    # passes its arity's term references `h0, h0+1, …` (FCALL_DETN's `__VA_ARGS__`).
    @label I_FCALLDET1
    @goto fcall_detn
    @label I_FCALLDET2
    @goto fcall_detn
    @label I_FCALLDET3
    @goto fcall_detn
    @label I_FCALLDET4
    @goto fcall_detn
    @label I_FCALLDET5
    @goto fcall_detn
    @label I_FCALLDET6
    @goto fcall_detn
    @label I_FCALLDET7
    @goto fcall_detn
    @label I_FCALLDET8
    @goto fcall_detn
    @label I_FCALLDET9
    @goto fcall_detn
    @label I_FCALLDET10
    @label fcall_detn
    fd_i = Int(PCc[PC])
    PC += 1
    fd_h0 = argFrameP(ld.frames[FR].base, 0)        # consTermRef(argFrameP(FR, 0))
    vmi_fopen(ld, FR, DEF)                          # inline I_FOPEN
    PC += 1
    @SAVE_REGISTERS(QID)
    fexitdet_rc = _fcall_det(fd_i, ld, fd_h0)
    @goto helper_I_FEXITDET

    # PORT: pl-vmi.c I_FEXITDET
    @label I_FEXITDET
    @assert false "I_FEXITDET is never executed: the calls jump to its helper"
    @goto b_throw                                   # THROW_EXCEPTION

    # PORT: pl-vmi.c I_FEXITDET as helper_I_FEXITDET
    # DIVERGES: the label is upstream's switch-build helper name (`helper_ ## Name`, wam:3652) — a
    # Julia label cannot share the instruction's; its argument is `fexitdet_rc`.
    @label helper_I_FEXITDET
    @LOAD_REGISTERS(QID)
    while ld.fli_context != 0 && ld.fliframes[ld.fli_context].base > ld.frames[FR].base
        ld.fli_context = ld.fliframes[ld.fli_context].parent
    end
    if fexitdet_rc == FTRUE
        if ld.exception_term != 0                   # false alarm
            PL_clear_foreign_exception(ld, FR)
        end
        @goto exit_checking_wakeup
    elseif fexitdet_rc == FFALSE
        ld.exception_term != 0 && @goto b_throw     # THROW_EXCEPTION
        @goto deep_backtrack                        # FRAME_FAILED
    end
    error_foreign_return_code(ld, fexitdet_rc)
    @goto b_throw                                   # THROW_EXCEPTION

    # ── non-deterministic foreign calls (pl-vmi.c; NF1, docs/architecture.md) ─────────────────────
    # The supervisor is `I_FOPENNDET, I_FCALLNDETVA f, I_FEXITNDET, I_FREDO` (pl-supervisor.jl). The
    # code registers' PC is an index into it, with upstream's arithmetic: `PC+3` and `PC -= 4` land on
    # the same words. A `CHP_JUMP` whose frame is foreign resumes in `DEF.codes` (both backtrack sites).
    # PORT: pl-vmi.c I_FOPENNDET
    # DIVERGES: `FNDET_CONTEXT` is the query record's (see `foreign_context`).
    @label I_FOPENNDET
    fo_ctx = ld.queries[QueryFromQid(ld, QID)].fndet_context
    fo_ctx.control = FRG_FIRST_CALL
    fo_ctx.context = UInt(0)
    fo_ctx.predicate = DEF
    @goto foreign_redo

    # PORT: pl-vmi.c foreign_redo
    # DIVERGES: `FFR_ID` holds the foreign frame's index (`FFR`). `FLI_SET_VALID` is `O_DEBUG` only.
    # The foreign frame's room is asserted, as `open_foreign_frame`'s.
    @label foreign_redo
    ld.environment_frame = FR
    setLTop!(ld, argFrameP(ld.frames[FR].base, DEF.arity))    # lTop = argFrameP(FR, arity)
    fr_ch = newChoice(ld, CHP_JUMP, FR)
    setJumpChoice!(ld, fr_ch, PC + 3)
    FFR = pushFliFrame!(ld, ld.choices[fr_ch].base + SIZEOF_CHOICE)   # ffr = (FliFrame)(ch+1)
    fr_ffr = ld.fliframes[FFR]
    @assert fr_ffr.base + SIZEOF_FLIFRAME <= ld.lMax "foreign_redo: past lMax"
    ld.lTop = fr_ffr.base + SIZEOF_FLIFRAME         # lTop = (LocalFrame)(ffr+1)
    fr_ffr.size = 0
    fr_ffr.no_free_before = -1                      # (size_t)-1
    fr_ffr.mark = NoMark()                          # NoMark(ffr->mark)
    fr_ffr.parent = ld.fli_context
    ld.fli_context = FFR
    @SAVE_REGISTERS(QID)
    @goto next_instruction

    # PORT: pl-vmi.c foreign_resume
    # (pl-vmi.c:4578-4603 at the pin 18168e629eab; S13DIVWAM) Resume after a foreign predicate returned using `PL_yield_address`;
    # `PC` is at `I_FREDO`.
    # DIVERGES: `FFR_ID` holds the foreign frame's index (`FFR`); the frames are compared by position.
    @label foreign_resume
    @assert PCc[PC] == I_FREDO
    PC -= 3                                         # at I_FCALLNDET*
    fr_ffr_i = ld.fli_context                       # save instead?
    while fr_ffr_i != 0
        fr_parent = ld.fliframes[fr_ffr_i].parent
        if fr_parent == 0 || ld.fliframes[fr_parent].base < ld.frames[FR].base   # (void*)ffr->parent < (void*)FR
            FFR = fr_ffr_i
            break
        end
        fr_ffr_i = fr_parent
    end
    fr_wcl = ld.frames[FR].fctx
    @assert (fr_wcl & FRG_REDO_MASK) == YIELD_PTR
    fr_ctx = ld.queries[QueryFromQid(ld, QID)].fndet_context
    fr_ctx.control = FRG_RESUME
    fr_ctx.context = fr_wcl & ~FRG_REDO_MASK
    @SAVE_REGISTERS(QID)
    @goto next_instruction

    # PORT: pl-vmi.c I_FCALLNDETVA
    # DIVERGES: the operand is the built-in's index in the dispatch table, called by `_fcall_va` (as
    # `I_FCALLDETVA`). `VMH_GOTO(I_FEXITNDET, rc)` is the helper's argument and a jump.
    @label I_FCALLNDETVA
    fn_i = Int(PCc[PC])
    PC += 1
    fn_h0 = argFrameP(ld.frames[FR].base, 0)        # argFrameP(FR, 0) - (Word)lBase
    fexitndet_rc = _fcall_va(
        fn_i, ld, fn_h0, DEF.arity, ld.queries[QueryFromQid(ld, QID)].fndet_context
    )
    @goto helper_I_FEXITNDET

    # PORT: pl-vmi.c I_FCALLNDET0
    # DIVERGES: as `I_FCALLNDET1`; upstream's `(*f)(&FNDET_CONTEXT)` takes the context only, which is
    # the leaf of an arity-0 entry (no term reference before the context).
    @label I_FCALLNDET0
    @goto fcall_ndetn

    # PORT: pl-vmi.c FCALL_NDETN as I_FCALLNDET1
    # DIVERGES: one label per instruction (NF4), all calling `_fcall_ndet`, whose leaf for each
    # non-deterministic FRG built-in passes its arity's term references `h0, h0+1, …` and the context
    # last (FCALL_NDETN's `__VA_ARGS__, &FNDET_CONTEXT`).
    @label I_FCALLNDET1
    @goto fcall_ndetn
    @label I_FCALLNDET2
    @goto fcall_ndetn
    @label I_FCALLNDET3
    @goto fcall_ndetn
    @label I_FCALLNDET4
    @goto fcall_ndetn
    @label I_FCALLNDET5
    @goto fcall_ndetn
    @label I_FCALLNDET6
    @goto fcall_ndetn
    @label I_FCALLNDET7
    @goto fcall_ndetn
    @label I_FCALLNDET8
    @goto fcall_ndetn
    @label I_FCALLNDET9
    @goto fcall_ndetn
    @label I_FCALLNDET10
    @label fcall_ndetn
    fn_i = Int(PCc[PC])
    PC += 1
    fn_h0 = argFrameP(ld.frames[FR].base, 0)        # argFrameP(FR, 0) - (Word)lBase
    fexitndet_rc = _fcall_ndet(
        fn_i, ld, fn_h0, ld.queries[QueryFromQid(ld, QID)].fndet_context
    )
    @goto helper_I_FEXITNDET

    # PORT: pl-vmi.c I_FEXITNDET
    @label I_FEXITNDET
    @goto b_throw                                   # THROW_EXCEPTION

    # PORT: pl-vmi.c I_FEXITNDET as helper_I_FEXITNDET
    # DIVERGES: the label is the switch-build helper's name, as `helper_I_FEXITDET`. A retry context
    # is stored in the frame's `fctx` (`CL = word2ptr(rc)`).
    @label helper_I_FEXITNDET
    @LOAD_REGISTERS(QID)
    PC += 3                                         # saved at in I_FOPENNDET
    @assert PCc[PC] == I_FREDO
    if fexitndet_rc == FTRUE
        ld.fli_context = ld.fliframes[FFR].parent
        if ld.exception_term != 0                   # false alarm
            PL_clear_foreign_exception(ld, FR)
        end
        @assert ld.choices[ld.BFR].value_pc == PC
        if ld.debugstatus_debugging                 # if ( unlikely(debugstatus.debugging) )
            ld.choices[ld.BFR].type = CHP_DEBUG     # BFR->type = CHP_DEBUG
        else
            DiscardMark(ld, ld.choices[ld.BFR].mark)    # DiscardMark(BFR->mark)
            ld.BFR = ld.choices[ld.BFR].parent
        end
        ld.frames[FR].fctx = UInt(0)                # FR->clause = NULL
        @goto exit_checking_wakeup
    elseif fexitndet_rc == FFALSE
        ld.fli_context = ld.fliframes[FFR].parent
        ld.frames[FR].fctx = UInt(0)                # FR->clause = NULL
        ld.exception_term != 0 && @goto b_throw     # THROW_EXCEPTION
        @assert ld.choices[ld.BFR].value_pc == PC
        if ld.debugstatus_debugging                 # if ( unlikely(debugstatus.debugging) )
            ld.choices[ld.BFR].type = CHP_DEBUG     # BFR->type = CHP_DEBUG
        else
            DiscardMark(ld, ld.choices[ld.BFR].mark)    # DiscardMark(BFR->mark)
            ld.BFR = ld.choices[ld.BFR].parent
        end
        @goto deep_backtrack                        # FRAME_FAILED
    end
    if ld.exception_term != 0                       # false alarm
        PL_clear_foreign_exception(ld, FR)
    end
    ld.frames[FR].fctx = UInt(fexitndet_rc)         # CL = word2ptr(ClauseRef, rc)
    if (UInt(fexitndet_rc) & YIELD_PTR) != 0        # PL_yield_address() (S13DIVWAM)
        fid = PL_open_foreign_frame(ld)
        fid == 0 && @goto b_throw                   # THROW_EXCEPTION
        QF = QueryFromQid(ld, QID)
        fy_q = ld.queries[QF]
        if (fy_q.flags & PL_Q_ALLOW_YIELD) == 0
            PL_error(ld, "", 0, "not an async query", ERR_PERMISSION_YIELD)
            @goto b_throw                           # THROW_EXCEPTION
        end
        @SAVE_REGISTERS(QID)
        fy_q.foreign_frame = fid
        fy_q.yield_term = YIELD_TERM_FOREIGN
        return PL_S_YIELD                           # SOLUTION_RETURN(PL_S_YIELD)
    end
    ld.fli_context = ld.fliframes[FFR].parent
    setLTop!(ld, ld.choices[ld.BFR].base + SIZEOF_CHOICE)   # lTop = (LocalFrame)(BFR+1)
    @goto exit_checking_wakeup

    # PORT: pl-vmi.c I_FREDO
    # DIVERGES: the signals are the collector's virtual ones (G1-C, dispatcher decision 1). A `REDO_PTR` context is passed as the word,
    # as upstream's.
    @label I_FREDO
    @assert (DEF.flags & P_FOREIGN) != 0
    # GC-POINT pl-vmi.c:4765-4773
    #   if ( unlikely(LD->alerted) && is_signalled() )
    #   { if ( isoff(DEF, P_SIG_ATOMIC) )
    #     { SAVE_REGISTERS(QID);
    #       handleSignals();
    #       LOAD_REGISTERS(QID);
    #       if ( exception_term )
    #         THROW_EXCEPTION;
    #     }
    #   }
    if (@atomic :monotonic ld.alerted) != 0 && is_signalled(ld)
        if (DEF.flags & P_SIG_ATOMIC) == 0
            @SAVE_REGISTERS(QID)
            handleSignals(ld)
            @LOAD_REGISTERS(QID)
            ld.exception_term != 0 && @goto b_throw # THROW_EXCEPTION
        end
    end
    fd_wcl = ld.frames[FR].fctx
    fd_ctx = ld.queries[QueryFromQid(ld, QID)].fndet_context
    if (fd_wcl & FRG_REDO_MASK) == REDO_INT
        fd_ctx.control = FRG_REDO
        fd_ctx.context = reinterpret(UInt, reinterpret(Int, fd_wcl) >> FRG_REDO_BITS)
    elseif (fd_wcl & FRG_REDO_MASK) == REDO_PTR
        fd_ctx.control = FRG_REDO
        fd_ctx.context = fd_wcl
    else
        @assert false "I_FREDO: a context that is neither REDO_INT nor REDO_PTR"
    end
    PC -= 4                                        # Back to I_FCALL*
    @goto foreign_redo

    # ── the debugger's continuations (pl-vmi.c), S13TRC1 ───────────────
    # Each acts on the answer `dbg_action` of `tracePort` at one port. They are helpers of their own upstream so that a query
    # resumed after a yield can enter them again (`debug_resume`): on `PL_TRACE_ACTION_YIELD` the helper leaves `PL_next_solution` with
    # `SOLUTION_RETURN(debug_yield(<port>))` (S13YLD).

    # PORT: pl-vmi.c retry
    # (pl-vmi.c:386-436 at the pin 18168e629eab)
    # DIVERGES: `debugstatus.retryFrame` is the frame's index, which no stack shift moves, so there is no `rframe_ref`; the
    # `DEBUG(MSG_TRACE_RETRY, ..)` lines are left out.
    @label retry
    rt_frame = ld.debugstatus_retryFrame != 0 ? ld.debugstatus_retryFrame : FR
    ld.debugstatus_retryFrame = 0
    while rt_frame != 0 && findStartChoice(ld, rt_frame, ld.BFR) == 0   # Find a frame with a choicepoint at the start
        rt_frame = ld.frames[rt_frame].parent
    end
    if rt_frame != 0
        @SAVE_REGISTERS(QID)
        discardChoicesAfter(ld, rt_frame, FINISH_EXTERNAL_EXCEPT_UNDO)
        @LOAD_REGISTERS(QID)
        ld.frames[rt_frame].clause = nothing        # rframe->clause = NULL
        ld.frames[rt_frame].fctx = UInt(0)          # (NF1: upstream's same word, see `localFrame`)
        FR = rt_frame
        ld.environment_frame = FR                   # environment_frame = FR = rframe
        DEF = ld.frames[FR].predicate::Definition{T}
        ld.frames[FR].flags &= ~FR_SKIPPED          # clearLocal(FR, FR_SKIPPED)
        ld.exception_term = 0
        @goto depart_or_retry_continue
    end
    Sdprintf(Serror(ld)::IOSTREAM, "[Could not find retry-point]\n")
    @SAVE_REGISTERS(QID)
    abortProlog(ld)                                 # What else?
    @LOAD_REGISTERS(QID)
    @goto b_throw                                   # THROW_EXCEPTION

    # PORT: pl-vmi.c debug_call_continue
    # (pl-vmi.c:7057-7073 at the pin 18168e629eab)
    @label debug_call_continue
    dbg_action == PL_TRACE_ACTION_FAIL && @goto deep_backtrack      # FRAME_FAILED
    dbg_action == PL_TRACE_ACTION_IGNORE && @goto I_EXIT            # VMI_GOTO(I_EXIT)
    dbg_action == PL_TRACE_ACTION_ABORT && @goto b_throw            # THROW_EXCEPTION
    if dbg_action == PL_TRACE_ACTION_YIELD
        @SAVE_REGISTERS(QID)
        return debug_yield(ld, CALL_PORT)
    end
    if dbg_action == PL_TRACE_ACTION_RETRY && ld.debugstatus_retryFrame != 0
        @goto retry                                 # TRACE_RETRY; otherwise retrying the call-port is a no-op
    end
    PCc = DEF.codes                                 # PC = DEF->codes
    PCl = gd.no_literals
    PC = 1
    @goto next_instruction

    # PORT: pl-vmi.c debug_exit_continue
    # (pl-vmi.c:7075-7094 at the pin 18168e629eab)
    # DIVERGES: the `CHP_DEBUG` record taken out of the chain is marked `unlinked` (as `I_EXITCATCH`'s): when an older choice point of
    # the frame keeps the exit nondeterministic, `lTop` stays above it (S13TRC1).
    @label debug_exit_continue
    dbg_action == PL_TRACE_ACTION_RETRY && @goto retry              # TRACE_RETRY
    if dbg_action == PL_TRACE_ACTION_FAIL
        discardChoicesAfter(ld, FR, FINISH_CUT)
        @goto deep_backtrack                        # FRAME_FAILED
    end
    dbg_action == PL_TRACE_ACTION_ABORT && @goto b_throw            # THROW_EXCEPTION
    if dbg_action == PL_TRACE_ACTION_YIELD
        @SAVE_REGISTERS(QID)
        return debug_yield(ld, EXIT_PORT)
    end
    if ld.BFR != 0 && ld.choices[ld.BFR].type == CHP_DEBUG &&
        ld.choices[ld.BFR].frame == FR
        DiscardMark(ld, ld.choices[ld.BFR].mark)    # DiscardMark(BFR->mark)
        ld.choices[ld.BFR].unlinked = true
        ld.BFR = ld.choices[ld.BFR].parent          # BFR = BFR->parent
    end
    @goto exit_continue                             # VMH_GOTO(exit_continue)

    # PORT: pl-vmi.c debug_unify_continue
    # (pl-vmi.c:7096-7111 at the pin 18168e629eab)
    @label debug_unify_continue
    dbg_action == PL_TRACE_ACTION_RETRY && @goto retry              # TRACE_RETRY
    dbg_action == PL_TRACE_ACTION_FAIL && @goto deep_backtrack      # FRAME_FAILED
    dbg_action == PL_TRACE_ACTION_ABORT && @goto b_throw            # THROW_EXCEPTION
    if dbg_action == PL_TRACE_ACTION_YIELD
        @SAVE_REGISTERS(QID)
        return debug_yield(ld, UNIFY_PORT)
    end
    ((@atomic :monotonic ld.alerted) & ALERT_WAKEUP) != 0 && @goto check_wakeup          # CHECK_WAKEUP
    @goto next_instruction

    # PORT: pl-vmi.c debug_redo_continue
    # (pl-vmi.c:7113-7152 at the pin 18168e629eab)
    # DIVERGES: `LD->trace.yield.redo` (`is_jump` and the clause choice `chp`) is three locals of the loop, `rp_is_jump`, `rp_cref` and
    # `rp_key`, set at both redo ports; the yield puts them in the engine and `debug_resume` takes them back.
    @label debug_redo_continue
    dbg_action == PL_TRACE_ACTION_FAIL && @goto deep_backtrack      # FRAME_FAILED
    dbg_action == PL_TRACE_ACTION_IGNORE && @goto I_EXIT            # VMI_GOTO(I_EXIT)
    if dbg_action == PL_TRACE_ACTION_RETRY
        rp_is_jump && @goto retry                   # TRACE_RETRY
        @goto depart_or_retry_continue
    end
    dbg_action == PL_TRACE_ACTION_ABORT && @goto b_throw            # THROW_EXCEPTION
    if dbg_action == PL_TRACE_ACTION_YIELD
        ld.trace_yield_redo_is_jump = rp_is_jump
        ld.trace_yield_redo_chp.cref = rp_cref
        ld.trace_yield_redo_chp.key = rp_key
        @SAVE_REGISTERS(QID)
        return debug_yield(ld, REDO_PORT)
    end
    if !rp_is_jump
        rp_clause = (ld.frames[FR].clause::ClauseRef{T}).clause::Clause{T}
        PCc = rp_clause.codes                       # PC = clause->codes
        PCl = rp_clause.literals
        PC = 1
        setLTop!(ld, argFrameP(ld.frames[FR].base, Int(rp_clause.variables)))
        UMODE = uread

        if rp_cref !== nothing
            rp_new = newChoice(ld, CHP_CLAUSE, FR)
            rp_v = ld.choices[rp_new].value_clause  # ch->value.clause = chp
            rp_v.cref = rp_cref
            rp_v.key = rp_key
        else
            newChoice(ld, CHP_DEBUG, FR)
        end
        @ENSURE_LOCAL_SPACE(LOCAL_MARGIN)
    end
    @goto next_instruction

    # PORT: pl-vmi.c debug_cut_call_continue
    # (pl-vmi.c:7154-7192 at the pin 18168e629eab)
    @label debug_cut_call_continue
    dbg_action == PL_TRACE_ACTION_RETRY && @goto retry              # TRACE_RETRY
    dbg_action == PL_TRACE_ACTION_FAIL && @goto deep_backtrack      # FRAME_FAILED
    dbg_action == PL_TRACE_ACTION_ABORT && @goto b_throw            # THROW_EXCEPTION
    if dbg_action == PL_TRACE_ACTION_YIELD
        @SAVE_REGISTERS(QID)
        return debug_yield(ld, CUT_CALL_PORT)
    end
    _vmh_debug_cut_call!(ld, QID, FR, ARGP, PCc, PCl, PC)   # the body (S13LOOP: outlined)
    @LOAD_REGISTERS(QID)
    ld.exception_term != 0 && @goto b_throw         # THROW_EXCEPTION

    @SAVE_REGISTERS(QID)
    dbg_action = tracePort(ld, FR, ld.BFR, CUT_EXIT_PORT, Code{T}(PCc, PCl, PC))
    @LOAD_REGISTERS(QID)
    @goto debug_cut_exit_continue

    # PORT: pl-vmi.c debug_cut_exit_continue
    # (pl-vmi.c:7194-7210 at the pin 18168e629eab)
    @label debug_cut_exit_continue
    dbg_action == PL_TRACE_ACTION_RETRY && @goto retry              # TRACE_RETRY
    dbg_action == PL_TRACE_ACTION_FAIL && @goto deep_backtrack      # FRAME_FAILED
    dbg_action == PL_TRACE_ACTION_ABORT && @goto b_throw            # THROW_EXCEPTION
    if dbg_action == PL_TRACE_ACTION_YIELD
        @SAVE_REGISTERS(QID)
        return debug_yield(ld, CUT_EXIT_PORT)
    end
    @goto next_instruction

    # PORT: pl-vmi.c deep_backtrack as yield_fail_resume
    # (pl-vmi.c:6802-6822 at the pin 18168e629eab)
    # DIVERGES: the C's label inside `deep_backtrack`, a helper here: a `@goto` does not enter the `if` it stands in.
    @label yield_fail_resume
    if dbg_action == PL_TRACE_ACTION_RETRY      # switch( trace_action )
        ld.environment_frame = FR
        DEF = ld.frames[FR].predicate::Definition{T}
        ld.frames[FR].flags &= ~(FR_CAUGHT | FR_SKIPPED)
        @goto depart_or_retry_continue
    end
    dbg_action == PL_TRACE_ACTION_ABORT && @goto b_throw        # THROW_EXCEPTION
    if dbg_action == PL_TRACE_ACTION_YIELD
        @SAVE_REGISTERS(QID)
        return debug_yield(ld, FAIL_PORT)
    end
    ts_st = _vmh_yield_fail_resume!(ld, QID, FR, ARGP, PCc, PCl, PC)   # the body (S13LOOP: outlined)
    ts_st == _CS_THROW && @goto c_status            # THROW_EXCEPTION
    @LOAD_REGISTERS(QID)
    @goto deep_backtrack                            # goto next_choice

    # PORT: pl-vmi.c debug_resume
    # (pl-vmi.c:7216-7257 at the pin 18168e629eab) `PL_next_solution` returned `PL_S_YIELD_DEBUG` and is called again: go to the helper of
    # the port with the action `PL_set_trace_action` set.
    # DIVERGES: `deep_backtrack`'s test `debugstatus.debugging && trace_action != PL_TRACE_ACTION_NONE` (pl-vmi.c:6782-6784) is made here.
    @label debug_resume
    dr_port = ld.trace_yield_port
    dbg_action = ld.trace_yield_resume_action
    ld.trace_yield_port = NO_PORT
    ld.trace_yield_resume_action = PL_TRACE_ACTION_NONE
    if ld.trace_yield_nodebug
        @SAVE_REGISTERS(QID)
        tracemode(ld, false, nothing)
        debugmode(ld, false, nothing, UInt32(0))
        @LOAD_REGISTERS(QID)
    end
    if dr_port == CALL_PORT                         # switch( port )
        @goto debug_call_continue
    elseif dr_port == EXIT_PORT
        @goto debug_exit_continue
    elseif dr_port == FAIL_PORT
        if ld.debugstatus_debugging && dbg_action != PL_TRACE_ACTION_NONE
            @goto yield_fail_resume
        end
        @goto deep_backtrack
    elseif dr_port == REDO_PORT
        rp_is_jump = ld.trace_yield_redo_is_jump
        rp_cref = ld.trace_yield_redo_chp.cref
        rp_key = ld.trace_yield_redo_chp.key
        @goto debug_redo_continue
    elseif dr_port == UNIFY_PORT
        @goto debug_unify_continue
    elseif dr_port == CUT_CALL_PORT
        @goto debug_cut_call_continue
    elseif dr_port == CUT_EXIT_PORT
        @goto debug_cut_exit_continue
    end
    @assert dr_port == EXCEPTION_PORT "debug_resume: no port $dr_port"     # default: assert(0)
    bt_catchfr = ld.trace_yield_exception_catchfr_ref
    bt_outofstack = ld.trace_yield_exception_outofstack
    bt_start_tracer = ld.trace_yield_exception_start_tracer
    ld.trace_yield_exception_catchfr_ref = 0        # memset(&LD->trace.yield.exception, 0, ..)
    ld.trace_yield_exception_outofstack = nothing
    ld.trace_yield_exception_start_tracer = false
    bt_resume = dbg_action
    @goto b_throw_unwind_debug

    # ── backtracking (pl-vmi.c) ───────────────────────────────────────────────────────────────────
    # PORT: pl-vmi.c unify_backtrack
    # DIVERGES: the builder is reset with the argument stack (Q3).
    @label unify_backtrack
    QF = QueryFromQid(ld, QID)                      # ARGP is pushed an unknown amount
    _reset_argument_stack!(ld, ld.queries[QF])
    @goto shallow_backtrack

    # PORT: pl-vmi.c shallow_backtrack
    # DIVERGES: the choice point MOVES by changing its base; before that, the records above it — the
    # failed attempt's — are dropped (user, 2026-10-05), because `lTop` can rise over them here. A
    # popped choice point is dropped at its old position. When it cannot move for lack of room, its
    # `clause_choice` is copied out first: `newChoice` resets the record it reuses, which is this one.
    # `CHP_JUMP` (since V9d): the popped choice point's record, and any above it, are dropped before
    # `lTop` is lowered to it, and the code registers are reloaded from the frame's clause (see
    # `deep_backtrack`). With the debugger on, the choice point of the last clause stays, as a `CHP_DEBUG` one (S13TRC1).
    @label shallow_backtrack
    sb_ch = ld.BFR
    sb_c = ld.choices[sb_ch]
    if FR == sb_c.frame
        Undo!(ld, sb_c.mark)

        if sb_c.type == CHP_JUMP
            DiscardMark(ld, sb_c.mark)
            # PC = ch->value.pc: an index into the code of the frame's clause, which the code
            # registers need not hold — a retry (PL_next_solution) arrives here from the query's
            # own code. A foreign frame's `value.pc` is an index into its supervisor (NF1).
            sb_def = ld.frames[FR].predicate::Definition{T}
            if (sb_def.flags & P_FOREIGN) != 0
                DEF = sb_def
                PCc = innermost_supervisor(gd, DEF)[1]  # (WRAP1) a wrapped foreign predicate retries in the foreign supervisor
                PCl = gd.no_literals
            else
                sb_jclause = (ld.frames[FR].clause::ClauseRef{T}).clause::Clause{T}
                PCc = sb_jclause.codes
                PCl = sb_jclause.literals
            end
            PC = sb_c.value_pc
            # if ( ch->value.jump.trie_offset ) *TrieOffset = ... (pl-vmi.c:6694, TR4)
            sb_c.trie_offset != 0 && _trie_set_offset!(ld, FR, sb_c.trie_offset)
            ld.BFR = sb_c.parent
            sb_base = sb_c.base
            dropRecords!(ld, sb_base)               # the popped choice point and all above it
            ld.lTop = sb_base                       # lTop = (LocalFrame)ch
            ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)

            @goto next_instruction
        elseif sb_c.type == CHP_CLAUSE
            ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.frames[FR].base, 0), ph)
            sb_cl = nextClause!(
                ld, sb_c.value_clause, argv_frame(ld, ARGP.pos),
                generationFrame(ld.frames[FR]),
                DEF
            )
            if sb_cl === nothing
                @goto deep_backtrack                # can happen if scan-ahead was too short
            end
            ld.frames[FR].clause = sb_cl            # CL = …
            sb_clause = sb_cl.clause::Clause{T}
            sb_ntop = argFrameP(ld.frames[FR].base, Int(sb_clause.variables))
            PCc = sb_clause.codes
            PCl = sb_clause.literals
            PC = 1
            UMODE = uread

            if f_hasSpace(sb_ntop, ld.lMax, LOCAL_MARGIN, 1)
                # MQ18 (user, 2026-10-05): when the failing frame owns the youngest choice point, no
                # record lives above that choice point — every path that removes a younger one also
                # lowers `lTop` — so the drop below finds nothing. Asserted, so every run checks it.
                # (A record C_SOFTCUT unlinked may lie there: it is reclaimed first — `*->`, V9d; so
                # may the records a continuation frame's cut left below it — CONT1, `dropDeadRecords!`.)
                _no_record_above(ld, sb_c.base) || dropDeadRecords!(ld, sb_c.base)
                @assert _no_record_above(ld, sb_c.base) "shallow_backtrack: a record above the resumed choice point"
                dropRecords!(ld, sb_c.base + 1)     # the failed attempt's records (none: above)
                if sb_c.value_clause.cref !== nothing || ld.debugstatus_debugging
                    # else if ( unlikely(debugstatus.debugging) ) ch->type = CHP_DEBUG
                    sb_c.value_clause.cref === nothing && (sb_c.type = CHP_DEBUG)
                    sb_c.base = sb_ntop             # Choice point needs to move
                    ld.lTop = sb_ntop + SIZEOF_CHOICE       # lTop = (LocalFrame)(ch+1)
                    @goto next_instruction
                end

                DiscardMark(ld, sb_c.mark)
                ld.BFR = sb_c.parent
                dropRecords!(ld, sb_c.base)         # the popped choice point
                ld.lTop = sb_ntop                   # lTop = (LocalFrame)ch
                @goto next_instruction
            else                                    # We need GC/shift to move the choice point
                sb_chp = ld.chp_scratch
                DiscardMark(ld, sb_c.mark)
                ld.BFR = sb_c.parent
                sb_chp.cref = sb_c.value_clause.cref    # chp = ch->value.clause
                sb_chp.key = sb_c.value_clause.key
                dropRecords!(ld, sb_c.base)
                ld.lTop = sb_ntop
                @ENSURE_LOCAL_SPACE(LOCAL_MARGIN)

                if sb_chp.cref !== nothing
                    sb_new = newChoice(ld, CHP_CLAUSE, FR)
                    sb_v = ld.choices[sb_new].value_clause      # ch->value.clause = chp
                    sb_v.cref = sb_chp.cref
                    sb_v.key = sb_chp.key
                elseif ld.debugstatus_debugging     # else if ( unlikely(debugstatus.debugging) )
                    newChoice(ld, CHP_DEBUG, FR)
                end
                @goto next_instruction
            end
        end
    end
    @goto deep_backtrack

    # PORT: pl-vmi.c deep_backtrack
    # DIVERGES: frames and choice points are compared by `base`; the popped `CHP_CLAUSE` choice point
    # and the records above it are dropped before `lTop` is set (user, 2026-10-05); `chp` is the local
    # data's scratch `clause_choice`. `CHP_TOP` leaves `lTop` where it is, as upstream:
    # `restore_after_query` drops the dead records. Since S13TRC1 the debugger's fail and redo ports. Of the
    # `LD->alerted` blocks the undo branch is since TX1e, the inference count of `CHP_JUMP` since Y1 and the two `O_INFERENCE_LIMIT`
    # arms (pl-vmi.c:6874-6882 and :6941-6949 at the pin) since S13INFL; the `ALERT_BUFFER` release since S13TIDY. Since V9f: `frameFailed` for a frame that must not fail, and the `CHP_DEBUG`
    # choice point of such a frame (`S_STATIC` with no clause) — the popped record and the dead ones
    # above it are dropped at once, as at `CHP_CATCH`. `CHP_JUMP` (since V9d): the code registers are reloaded from the
    # frame's clause, because `value.pc` is an index into it where upstream's is an address.
    # `CHP_CATCH` (since V9f): the popped record and the dead ones above it are dropped at once, as
    # at `CHP_CLAUSE`; since V9g its `FR_WATCHED` branch: the goal of a cleanup frame failed, the
    # handler runs with `fail` (`callCleanupHandler`).
    @label deep_backtrack                           # next_choice:
    # The fail port (pl-vmi.c:6782-6826 at the pin). DIVERGES: its test is read before the walk the C writes twice, and used after
    # it; the switch on the tracer's answer is the helper `yield_fail_resume` above, where a resumed yield enters with its
    # `trace_action` (`debug_resume`).
    fp_debug =
        ld.debugstatus_debugging && ld.choices[ld.BFR].type == CHP_DEBUG &&
        isDebugFrame(ld, ld.choices[ld.BFR].frame, FAIL_PORT)
    while FR != 0 && ld.frames[FR].base > ld.choices[ld.BFR].base     # NULL is below every choice
        leaveFrame(ld, FR)                          # LEAVE_FAILED_FRAME(FR)
        if (ld.frames[FR].flags & (FR_WATCHED | FR_SSU_DET | FR_DET | FR_DETGUARD)) != 0
            @SAVE_REGISTERS(QID)
            frameFailed(ld, FR)
            @LOAD_REGISTERS(QID)
            if ld.exception_term != 0
                @goto b_throw                       # THROW_EXCEPTION
            end
        end
        if ld.frames[FR].base >= ld.lTop            # its own call failed before it was filled
            _drop_unfilled_frame!(ld, FR)
        end
        FR = ld.frames[FR].parent
    end

    if fp_debug && FR == ld.choices[ld.BFR].frame   # if ( FR == BFR->frame )
        dbg_action = _vmh_fail_port!(ld, QID, FR, ARGP, PCc, PCl, PC)   # the body (S13LOOP: outlined)
        @LOAD_REGISTERS(QID)

        @goto yield_fail_resume
    end

    db_c = ld.choices[ld.BFR]
    FR = db_c.frame
    ld.environment_frame = FR
    if (@atomic :monotonic ld.alerted) != 0         # if ( unlikely(LD->alerted) )
        # Profile(profBacktrack()): before Undo(), see profFail() (SYNC: 11.1.0 e1347f87a)
        ld.profile.active != PROF_INACTIVE && profBacktrack(ld)
    end
    Undo!(ld, db_c.mark)
    QF = QueryFromQid(ld, QID)
    _reset_argument_stack!(ld, ld.queries[QF])
    DEF = ld.frames[FR].predicate::Definition{T}

    # From pl-vmi.c b_failed, the `LD->alerted` block (pl-vmi.c:6840-6856 at the pin): its undo branch (since TX1e): the
    # scheduled undo goals run above the choice point (`lTop = BFR+1`, `mark_bar` at `gTop`), then it is `db_c` that is resumed;
    # its profiler line `Profile(profFail(BFR->prof_node))` since VMID1 (swipl-devel 18168e629eab).
    if (@atomic :monotonic ld.alerted) != 0                              # if ( unlikely(LD->alerted) )
        ts_st = _vmh_next_choice_alerted!(gd, ld, QID, FR, ARGP, PCc, PCl, PC, db_c)   # the body (S13LOOP: outlined)
        @LOAD_REGISTERS(QID)
        ts_st == _CS_THROW && @goto b_throw         # THROW_EXCEPTION
    end

    if db_c.type == CHP_JUMP
        # if ( BFR->value.jump.trie_offset ) *TrieOffset = ... (pl-vmi.c:6865, TR4): a T_TRY_* choice point of a trie clause
        db_c.trie_offset != 0 && _trie_set_offset!(ld, FR, db_c.trie_offset)
        if (DEF.flags & P_FOREIGN) != 0             # (NF1) an index into the supervisor
            PCc = innermost_supervisor(gd, DEF)[1]  # (WRAP1) a wrapped foreign predicate retries in the foreign supervisor
            PCl = gd.no_literals
        else
            db_jclause = (ld.frames[FR].clause::ClauseRef{T}).clause::Clause{T}
            PCc = db_jclause.codes
            PCl = db_jclause.literals
        end
        PC = db_c.value_pc
        DiscardMark(ld, db_c.mark)
        db_jbase = db_c.base
        ld.BFR = db_c.parent
        dropRecords!(ld, db_jbase)                  # the popped choice point and all above it
        ld.lTop = db_jbase                          # lTop = (LocalFrame)(BFR)
        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)
        dj_inf = ld.statistics.inferences + 1
        ld.statistics.inferences = dj_inf           # LD->statistics.inferences++ (Y1)
        (dj_inf & INFERENCE_SAFEPOINT_MASK) == 0 && inference_safepoint(ld)     # THR-T11: the safepoint cadence (cold arm)
        # The inference limit (pl-vmi.c:6874-6882 at the pin), its compare unsigned as in `depart_alerted`; then
        # the redo port of a jump (pl-vmi.c:6883-6908 at the pin). DIVERGES: the `PC` given to `tracePort` is the code
        # register, set above from the resumed choice point's `value.pc`; upstream passes `BFR->value.pc` with `BFR` already the parent.
        if (@atomic :monotonic ld.alerted) != 0                          # if ( unlikely(LD->alerted) )
            if reinterpret(UInt64, ld.statistics.inferences) >=
                reinterpret(UInt64, ld.inference_limit_limit)
                @SAVE_REGISTERS(QID)
                raiseInferenceLimitException(gd, ld)
                @LOAD_REGISTERS(QID)
                if ld.exception_term != 0
                    @goto b_throw                   # THROW_EXCEPTION
                end
            end
            if ld.debugstatus_debugging && ld.debugstatus_suspendTrace == 0
                rp_frame = dbgRedoFrame(ld, FR, CHP_JUMP)
                if rp_frame != 0
                    dbg_action = _vmh_redo_port_jump!(
                        ld, QID, FR, ARGP, PCc, PCl, PC, rp_frame
                    )                               # the body (S13LOOP: outlined)
                    @LOAD_REGISTERS(QID)

                    rp_is_jump = true                   # LD->trace.yield.redo.is_jump = true
                    rp_cref = nothing
                    rp_key = word(0)
                    @goto debug_redo_continue
                end
            end
        end
        @goto next_instruction
    elseif db_c.type == CHP_CLAUSE                  # try next clause
        db_chp = ld.chp_scratch                     # struct clause_choice chp = BFR->value.clause
        db_chp.cref = db_c.value_clause.cref
        db_chp.key = db_c.value_clause.key

        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.frames[FR].base, 0), ph)
        DiscardMark(ld, db_c.mark)
        ld.BFR = db_c.parent
        dropRecords!(ld, db_c.base)                 # the popped choice point and all above it
        db_cl = nextClause!(
            ld, db_chp, argv_frame(ld, ARGP.pos), generationFrame(ld.frames[FR]), DEF
        )
        if db_cl === nothing
            @goto deep_backtrack                    # Can happen of look-ahead was too short
        end

        ld.frames[FR].clause = db_cl                # CL = …
        db_clause = db_cl.clause::Clause{T}
        PCc = db_clause.codes
        PCl = db_clause.literals
        PC = 1
        ld.lTop = argFrameP(ld.frames[FR].base, Int(db_clause.variables))
        UMODE = uread

        # GC-POINT pl-vmi.c:6932-6939
        #   if ( unlikely(LD->alerted) )
        #   { if ( is_signalled() )
        #     { SAVE_REGISTERS(QID);
        #       handleSignals();
        #       LOAD_REGISTERS(QID);
        #       if ( exception_term )
        #         THROW_EXCEPTION;
        #     }
        # DIVERGES: `chp` is the C stack's; here it is `ld.chp_scratch`, which a Prolog hook run by a handler (`prolog:tune_gc/3`)
        # reuses when it backtracks, so its two fields are kept in locals around the call. Since S13INFL the
        # `O_INFERENCE_LIMIT` arm (pl-vmi.c:6941-6949; it runs no Prolog, so `chp` stands). Since S13TRC1 the redo port (pl-vmi.c:6951-6970).
        if (@atomic :monotonic ld.alerted) != 0
            if is_signalled(ld)
                _vmh_next_clause_signals!(ld, QID, FR, ARGP, PCc, PCl, PC, db_chp)   # the body (S13LOOP: outlined)
                @LOAD_REGISTERS(QID)
                db_chp = ld.chp_scratch
                ld.exception_term != 0 && @goto b_throw # THROW_EXCEPTION
            end
            if reinterpret(UInt64, ld.statistics.inferences) >=
                reinterpret(UInt64, ld.inference_limit_limit)
                @SAVE_REGISTERS(QID)
                raiseInferenceLimitException(gd, ld)
                @LOAD_REGISTERS(QID)
                if ld.exception_term != 0
                    @goto b_throw                   # THROW_EXCEPTION
                end
            end
            if ld.debugstatus_debugging && ld.debugstatus_suspendTrace == 0
                rp_frame = dbgRedoFrame(ld, FR, CHP_CLAUSE)
                if rp_frame != 0
                    rp_is_jump = false              # LD->trace.yield.redo.is_jump = false
                    rp_cref = db_chp.cref           # copyClauseChoice(LD->trace.yield.redo.chp, chp): before the call, as above
                    rp_key = db_chp.key
                    dbg_action = _vmh_redo_port_clause!(
                        ld, QID, FR, ARGP, PCc, PCl, PC, rp_frame
                    )                               # the body (S13LOOP: outlined)
                    @LOAD_REGISTERS(QID)
                    @goto debug_redo_continue
                elseif db_chp.cref === nothing
                    newChoice(ld, CHP_DEBUG, FR)
                end
            end
        end

        if db_chp.cref !== nothing
            db_new = newChoice(ld, CHP_CLAUSE, FR)
            db_v = ld.choices[db_new].value_clause  # ch->value.clause = chp
            db_v.cref = db_chp.cref
            db_v.key = db_chp.key
        end
        # require space for the args of the next frame
        @ENSURE_LOCAL_SPACE(LOCAL_MARGIN)
        @goto next_instruction
    elseif db_c.type == CHP_TOP                     # Query toplevel
        DiscardMark(ld, db_c.mark)
        QF = QueryFromQid(ld, QID)
        db_q = ld.queries[QF]
        db_q.flags |= PL_Q_DETERMINISTIC
        db_q.foreign_frame = PL_open_foreign_frame(ld)
        return 0                                    # SOLUTION_RETURN(false)
    elseif db_c.type == CHP_CATCH                   # catch/3 & setup_call_cleanup/3
        ts_st = _vmh_next_choice_catch!(ld, QID, FR, ARGP, PCc, PCl, PC, db_c)   # the body (S13LOOP: outlined)
        @goto c_status                              # goto next_choice, or THROW_EXCEPTION
    elseif db_c.type == CHP_DEBUG                   # Just for debugging purposes
        ts_st = _vmh_next_choice_debug!(ld, QID, FR, ARGP, PCc, PCl, PC, db_c)   # the body (S13LOOP: outlined)
        @goto c_status                              # goto next_choice
    end
    # The pin's switch ends after `CHP_DEBUG` (pl-vmi.c:7036) and the next lines are
    # `assert(0); SOLUTION_RETURN(false)` (pl-vmi.c:7037-7038): a type outside `choice_type`
    # (pl-incl.h:1836-1840) is unreachable there, and here.
    @assert false "PL_next_solution: backtracking into a $(db_c.type) choice point"   # assert(0)

    # ── exceptions (pl-vmi.c) ─────────────────────────────────────────────────────────────────────
    # PORT: pl-vmi.c B_THROW
    # (pl-vmi.c:4955-4958 at the pin 18168e629eab; S13DIVWAM) The term reference is the slot itself, `consTermRef(argFrameP(lTop, 0))`.
    @label B_THROW
    PL_raise_exception(ld, argFrameP(ld.lTop, 0))
    @goto b_throw                                   # THROW_EXCEPTION: sets origin

    # PORT: pl-vmi.c b_throw
    # DIVERGES: since V9f `findCatcher` finds catch/3's frame (an index; 0 when none). `outofstack` is the stack's
    # name (G1-C decision 2); with no emergency space, `outOfStack!`'s second-overflow branch marks the
    # local data unusable and throws, where upstream ends the process (see there). The rewrite loop calls
    # `exception_hook` (`prolog:prolog_exception_hook/5`; wired since WAM2D) while no PL_Q_NODEBUG query is open (`suspendTrace`).
    @label b_throw
    ld.fast_condition = 0                           # A_FUNC exceptions
    QF = QueryFromQid(ld, QID)
    _reset_argument_stack!(ld, ld.queries[QF])
    @assert ld.exception_term != 0
    if ld.tabling.fresh_component !== nothing       # unlikely; SYNC 11.0.4: 5c75c0cd1
        @SAVE_REGISTERS(QID)
        tbl_discard_fresh_component(ld)
        @LOAD_REGISTERS(QID)
    end
    bt_outofstack = ld.outofstack                   # outofstack = LD->outofstack
    ld.outofstack = nothing                         # LD->outofstack = NULL

    bt_catchfr = _vmh_b_throw!(gd, ld, QID, FR, ARGP, PCc, PCl, PC)   # the body (S13LOOP: outlined)
    @LOAD_REGISTERS(QID)
    @goto b_throw_debug

    # PORT: pl-vmi.c b_throw_debug
    # (pl-vmi.c:5049-5109 at swipl-devel 18168e629eab.)
    # DIVERGES: `catchfr_ref` and `outofstack` are the run loop's variables `bt_catchfr` and `bt_outofstack`, `start_tracer` is
    # `bt_start_tracer`.
    @label b_throw_debug
    bt_start_tracer = _vmh_b_throw_debug!(ld, QID, FR, ARGP, PCc, PCl, PC, bt_catchfr)   # the body (S13LOOP: outlined)
    @LOAD_REGISTERS(QID)
    if ld.debugstatus_debugging
        @goto b_throw_unwind_debug
    else
        @goto b_throw_unwind
    end

    # PORT: pl-vmi.c b_throw_unwind_debug
    # (pl-vmi.c:5114-5217 at swipl-devel 18168e629eab: the unwinding in debug mode, with the exception port.)
    # DIVERGES: frames and choice points are indices, compared by position, and never move: no `chref`. The argument `action` is
    # `bt_resume`, not PL_TRACE_ACTION_NONE only when a debugger's yield is resumed: the first turn of the loop then goes to the
    # switch at once (`goto trace_resume_exception`).
    @label b_throw_unwind_debug
    ts_st = _vmh_b_throw_unwind_debug!(
        ld, QID, FR, ARGP, PCc, PCl, PC, bt_catchfr, bt_outofstack, bt_start_tracer,
        bt_resume
    )                                               # the body (S13LOOP: outlined)
    bt_resume = PL_TRACE_ACTION_NONE                # used up by the first frame
    ts_st == _CS_YIELD && return debug_yield(ld, EXCEPTION_PORT)   # SOLUTION_RETURN(debug_yield(EXCEPTION_PORT))
    ts_st != _CS_DONE && @goto c_status             # a retry, or THROW_EXCEPTION
    @LOAD_REGISTERS(QID)
    @goto b_throw_resume

    # PORT: pl-vmi.c b_throw_unwind
    # DIVERGES: frames compared by position; the frames above the catcher (or, with none, up to the
    # query's top) are left; since V9g a cleanup frame left runs its handler (`frameFinished`,
    # `exception(Ball)`), with the ball pending around it.
    @label b_throw_unwind
    _vmh_b_throw_unwind!(ld, QID, FR, ARGP, PCc, PCl, PC, bt_catchfr)   # the body (S13LOOP: outlined)
    @LOAD_REGISTERS(QID)
    @goto b_throw_resume

    # PORT: pl-vmi.c b_throw_resume
    # DIVERGES: since V9f both branches. The catcher's: the recover goal's WORD is copied to
    # `argFrameP(lTop, 0)` (`_slot_copy!`, f3b-5b). An `unwind(_)` ball (`uncachableException`, pl-wam.c:2253-2263, on the words: `PL_is_functor`)
    # wraps the recover goal as `'$recover_and_rethrow'(Goal, Ball)` (boot/init.pl, booted since LB4 b2;
    # pin pl-vmi.c:5266-5278), both arguments stored dereferenced (`_cell_link!`: upstream copies the
    # recover goal's word as is, the ball's deRef'd). The query's arm honours a pending `SIG_GC`
    # (G1-C), the collector given the VM-state callback (`get_vmi_state`).
    @label b_throw_resume
    ts_st = _vmh_b_throw_resume!(
        gd, ld, QID, FR, ARGP, PCc, PCl, PC, bt_catchfr, bt_outofstack
    )                                               # the body (S13LOOP: outlined)
    ts_st == _CS_CALL1 && @goto c_status            # VMI_GOTO(I_CALL1)
    @LOAD_REGISTERS(QID)
    QF = QueryFromQid(ld, QID)                      # may be shifted: recompute
    br_q = ld.queries[QF]

    return (br_q.flags & PL_Q_EXT_STATUS) != 0 ? PL_S_EXCEPTION : 0
end
