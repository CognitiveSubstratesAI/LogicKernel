# ORIGINAL: LK-ONLY — what pl-gc.c writes under the flag `trace_gc`, and the signals it holds off, white box (S13DIVGC; swipl-devel 18168e629eab,
# `garbageCollect`).
# test/core_lang/test_s13divgc_wb.jl
# The form of every line is swipl 10.1.20's own output of `set_prolog_flag(trace_gc, true)`; the numbers are the engine's, read here from the fields the
# line is built from (an engine without a program has no numbers of swipl's to compare with).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-gcdriver.jl, src/pl-gc.jl, src/pl-alloc.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "alloc_pin.jl"))
const _DG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _dg_engine()
    gd = LK.PL_global_data{_DG}()
    ld = LK.PL_local_data{_DG}(gd)
    ld.GD = gd
    return ld
end

"What `f()` writes to the error stream of `ld`."
function _dg_stderr(f, ld)::String
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    old = ld.IO_streams[LK.SNO_USER_ERROR + 1]
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = s
    ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    try
        f()
    finally
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = old
        ld.S__iob[LK.SNO_USER_ERROR + 1] = old
    end
    LK.Sclose(s)
    return bufp[] === nothing ? "" : String(bufp[][1:sizep[]])
end

"The mask of the calling thread."
function _dg_sigmask()
    m = Ref(LK.SigSet())
    LK._c_sigprocmask(LK.SIG_BLOCK, nothing, m)
    return m[]
end

"`n` cells no root reaches: what a collection gains."
_dg_garbage!(ld, n) = LK.allocGlobalCells!(ld, n)

const _DG_USER = Int(LK.GC_USER)
# Since V10.1.21 a collection and a shift queue an event that `SIG_TRACE_GC` prints as a message (pl-gc.c `queue_gc_trace`); 10.1.20 wrote a line at once.
"The queued `trace_gc` events of `ld`, taken out."
function _dg_events(ld)
    evs = copy(ld.gc.trace.events)
    empty!(ld.gc.trace.events)
    return evs
end

@testset "trace_gc: one event for a collection, with the numbers of its statistics" begin
    ld = _dg_engine()
    @test !LK.truePrologFlag(ld, LK.PLFLAG_TRACE_GC)
    _dg_garbage!(ld, 100)
    n0 = ld.gc.stats.totals.collections
    @test LK.garbageCollect(ld, _DG_USER) == LK.BOOLEX_TRUE
    @test isempty(_dg_events(ld)) && !LK.pendingGcSignal(ld, LK.SIG_TRACE_GC)  # the flag is off
    @test ld.gc.stats.totals.collections == n0 + 1

    LK.setPrologFlagMask!(ld, LK.PLFLAG_TRACE_GC)
    _dg_garbage!(ld, 100)
    @test _dg_stderr(() -> LK.garbageCollect(ld, _DG_USER), ld) == ""          # nothing is written at once
    @test ld.gc.stats.totals.collections == n0 + 2
    @test LK.pendingGcSignal(ld, LK.SIG_TRACE_GC)
    evs = _dg_events(ld)
    @test length(evs) == 1 && evs[1].type == LK.GC_TRACE_GC
    st = LK.last_gc_stats(ld.gc.stats)
    v = evs[1].v
    @test v[1] == st.global_before - st.global_after >= 800                     # 100 cells of 8 bytes
    @test v[2] == st.trail_before - st.trail_after
    @test v[3] == st.global_after && v[4] == st.trail_after
    @test v[5] == 8 * (LK._globalMax(ld) - ld.gTop)                             # nothing was tight, so the sizes are still those
    @test v[6] == 8 * (LK._trailMax(ld) - length(ld.trail))
    @test evs[1].time == st.gc_time
end

@testset "trace_gc: silent while a message is printed; a collection that is not due writes nothing" begin
    ld = _dg_engine()
    LK.setPrologFlagMask!(ld, LK.PLFLAG_TRACE_GC)
    n0 = ld.gc.stats.totals.collections
    ld.in_print_message = 1
    LK.garbageCollect(ld, _DG_USER)
    @test isempty(_dg_events(ld))
    @test ld.gc.stats.totals.collections == n0 + 1
    ld.in_print_message = 0
    ld.gc.status.blocked = 1
    LK.garbageCollect(ld, _DG_USER)
    @test isempty(_dg_events(ld))
    @test ld.gc.stats.totals.collections == n0 + 1
    ld.gc.status.blocked = 0
    LK.garbageCollect(ld, _DG_USER)
    @test [ev.type for ev in _dg_events(ld)] == [LK.GC_TRACE_GC]
end

@testset "the signal mask after a collection is the one before it, also when the collection throws" begin
    ld = _dg_engine()
    before = _dg_sigmask()
    @test LK.garbageCollect(ld, _DG_USER) == LK.BOOLEX_TRUE
    @test _dg_sigmask() == before
    ld = _dg_engine()
    ld.environment_frame = 1                        # an environment frame no query owns: the mark phase throws (test_gc_driver.jl)
    @test_throws Exception LK.garbageCollect(ld, _DG_USER)
    @test _dg_sigmask() == before
    LK.unblockSignals(Ref(before))                  # whatever the rows found: the test process goes on with its own mask
end

"The bytes one pair of `blockSignals` and `unblockSignals` over the engine's masks allocates."
function _dg_mask_bytes(ld)::Int
    pair() =
        (LK.blockSignals(ld, ld.gc.saved_sigmask); LK.unblockSignals(ld.gc.saved_sigmask))
    pair()
    return @lk_least_allocated pair()
end

@testset "the masks of a collection are the engine's (LD->gc.saved_sigmask): no bytes, and the fatal error report restores them" begin
    ld = _dg_engine()
    before = _dg_sigmask()
    all = Ref(LK.SigSet())
    LK.allSignalMask(all)
    @test ld.gc.all_sigmask[] == all[]
    @test _dg_mask_bytes(ld) == 0
    @test _dg_sigmask() == before && ld.gc.saved_sigmask[] == before
    LK.blockSignals(ld, ld.gc.saved_sigmask)
    try
        blocked = _dg_sigmask()
        @test blocked != before && LK._c_sigismember(Ref(blocked), Int(Base.SIGHUP)) == 1
        ld.gc.status.active = true                  # pl-init.c:2171-2176: a fatal error in a collection
        _dg_stderr(() -> LK.printCrashContext(LK._query_gd(ld), ld, "test"), ld)
        @test _dg_sigmask() == before
    finally
        ld.gc.status.active = false
        LK.unblockSignals(Ref(before))
    end
end

# ---- grow_stacks: the shift event; PrintStackParms ----

"What `f()` writes to the error and to the output stream of `ld`; `linepos` is the column the error stream is at before."
function _dg_streams(f, ld; linepos=0)
    bufs = [Ref{Union{Nothing, Vector{UInt8}}}(nothing) for _ in 1:2]
    sizes = [Ref(0) for _ in 1:2]
    ss = [LK.Sopenmem(bufs[i], sizes[i], "w") for i in 1:2]
    at = (LK.SNO_USER_ERROR + 1, LK.SNO_USER_OUTPUT + 1)
    old = [ld.IO_streams[i] for i in at]
    ss[1].position = LK.IOPOS()
    ss[1].position.linepos = linepos
    for i in 1:2
        ld.IO_streams[at[i]] = ld.S__iob[at[i]] = ss[i]
    end
    try
        f()
    finally
        for i in 1:2
            ld.IO_streams[at[i]] = ld.S__iob[at[i]] = old[i]
        end
    end
    foreach(LK.Sclose, ss)
    return ntuple(i -> bufs[i][] === nothing ? "" : String(bufs[i][][1:sizes[i][]]), 2)
end

"The fill of the stack `which`, as `%f` writes it."
function _dg_fill(ld, which)::String
    p = round(Int, 1e6 * (100.0 * LK._usedStackP(ld, which)) / LK._sizeStackP(ld, which))
    return string(p ÷ 1_000_000, ".", lpad(p % 1_000_000, 6, '0'))
end

@testset "trace_gc: the event of a shift" begin
    traced() = (ld=_dg_engine(); LK.setPrologFlagMask!(ld, LK.PLFLAG_TRACE_GC); ld)
    shifts(ld) = (
        ld.shift_status.local_shifts, ld.shift_status.global_shifts,
        ld.shift_status.trail_shifts
    )
    for (req, sizes) in (
        ((0, 1, 0), (32768, 135152, 36848)),
        ((1, 0, 0), (65536, 69616, 36848)),
        ((0, 0, 1), (32768, 69616, 69616))
    )
        ld = traced()
        ld.statistics.inferences = 4711
        streams = _dg_streams(ld) do
            @test LK.growStacks(ld, req...) == LK.BOOLEX_TRUE
        end
        @test streams == ("", "")                               # nothing is written at once
        evs = _dg_events(ld)
        @test length(evs) == 1 && evs[1].type == LK.GC_TRACE_SHIFT
        @test evs[1].v == (sizes..., 0, 0, 0) && evs[1].time >= 0.0
        @test LK.pendingGcSignal(ld, LK.SIG_TRACE_GC)
        @test shifts(ld) == req                                 # one tick for the stack that grew
        @test ld.shift_status.inferences == 4711 && ld.shift_status.time >= 0.0
    end
    # the flag off: the same growth, no event
    ld = _dg_engine()
    LK.growStacks(ld, 0, 1, 0)
    @test isempty(_dg_events(ld)) && shifts(ld) == (0, 1, 0)
    # no request: no shift, no event
    ld = traced()
    LK.growStacks(ld, 0, 0, 0)
    @test isempty(_dg_events(ld)) && shifts(ld) == (0, 0, 0)
    # silent while a message is printed
    ld = traced()
    ld.in_print_message = 1
    LK.growStacks(ld, 0, 1, 0)
    @test isempty(_dg_events(ld)) && shifts(ld) == (0, 1, 0)
end

@testset "trace_gc: the queue holds eight events and counts the others" begin
    ld = _dg_engine()
    ev(i) = LK.gc_trace_event(LK.GC_TRACE_SHIFT, (i, 0, 0, 0, 0, 0), 0.0)
    foreach(i -> LK.queue_gc_trace(ld, ev(i)), 1:11)
    @test [x.v[1] for x in ld.gc.trace.events] == 1:8 && ld.gc.trace.dropped == 3
end

# The percentages of the growth are swipl's (10.1.20) for the same shifts: 69616 -> 135152 (194.139278%), 36848 -> 69616 (188.927486%).
@testset "PrintStackParms: one line for a stack" begin
    ld = _dg_engine()
    for (which, to, perc) in
        ((:global, 135152, "194.139278"), (:trail, 69616, "188.927486"))
        base = LK._stackBase(ld, which)
        size = 8 * LK._sizeStackP(ld, which)
        range(n) = "0x$(string(base; base=16))...0x$(string(base + UInt64(n); base=16))"
        head =
            rpad(String(which), 6) *
            ": $(range(size)) [$size] ($(_dg_fill(ld, which))%) --> "
        @test _dg_stderr(() -> LK.PrintStackParms(ld, which, base, to), ld) ==
            head * "$(range(to)) [$to] ($perc%)\n"
        @test _dg_stderr(() -> LK.PrintStackParms(ld, which, base, size), ld) ==
            head * "(no change)\n"
    end
end

@testset "after a shift signals, the collector and the scans of other threads go on; the pending SIG_GC is cleared" begin
    ld = _dg_engine()
    LK.setPrologFlagMask!(ld, LK.PLFLAG_TRACE_GC)
    before = _dg_sigmask()
    LK.raiseSignal(ld, LK.SIG_GC)
    LK.raiseSignal(ld, LK.SIG_TUNE_GC)
    @test LK.growStacks(ld, 0, 1, 0) == LK.BOOLEX_TRUE
    @test _dg_sigmask() == before
    @test (ld.gc.status.blocked, ld.shift_status.blocked, ld.gc.active) == (0, 0, 0)
    @test !LK.pendingGcSignal(ld, LK.SIG_GC) && LK.pendingGcSignal(ld, LK.SIG_TUNE_GC)
end

# A shift writes nothing while it runs (V10.1.21), so no stream sees its state. `_shift_stacks!`, what `grow_stacks!` runs inside its guards,
# gets a method for one more term type, which notes the state and goes on to the kernel's (the alternative term types are one type for every
# payload: there it serves the whole file, and only adds the note).
struct _DGShift end
# payload: one more type, so that this method is for the databases of this testset alone
const _DGS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}, _DGShift})
const _DGS_SEEN = Tuple{Bool, Int, Int, Int, Bool}[]
function LK._shift_stacks!(ld::LK.PL_local_data{_DGS}, l::Int, g::Int, t::Int)::LK.boolex_t
    held = LK._c_sigismember(Ref(_dg_sigmask()), Int(Base.SIGHUP)) == 1
    st = ld.gc.status.blocked, ld.shift_status.blocked, ld.gc.active
    push!(_DGS_SEEN, (held, st..., LK.pendingGcSignal(ld, LK.SIG_GC)))
    return invoke(LK._shift_stacks!, Tuple{LK.PL_local_data, Int, Int, Int}, ld, l, g, t)
end

@testset "a shift holds off signals, the collector and the scans of other threads, and clears the pending SIG_GC" begin
    gd = LK.setupProlog(_DGS)                       # not booted: a boot compiles the kernel once more for this type (22 minutes, 2026-12-25)
    ld = LK.PL_local_data{_DGS}(gd)
    ld.GD = gd
    empty!(_DGS_SEEN)
    before = _dg_sigmask()
    # SIGHUP: Julia blocks SIGINT, SIGQUIT, SIGUSR1 and SIGTERM in every thread of its own (/proc/PID/status), so they would tell nothing
    @test LK._c_sigismember(Ref(before), Int(Base.SIGHUP)) == 0      # else the row below says nothing
    LK.raiseSignal(ld, LK.SIG_GC)
    @test LK.growStacks(ld, 0, 1, 0) == LK.BOOLEX_TRUE
    @test !isempty(_DGS_SEEN) && all(==((true, 1, 1, 1, false)), _DGS_SEEN)
    @test _dg_sigmask() == before
    @test (ld.gc.status.blocked, ld.shift_status.blocked, ld.gc.active) == (0, 0, 0)
end

@testset "growStacks: the answers, and the spares taken in and reserved again" begin
    spares(ld) = (ld.local_spare, ld.global_spare, ld.trail_spare)
    ld = _dg_engine()
    full = spares(ld)
    @test all(>(0), full)
    LK.enableSpareStack_global!(ld, true)
    LK.enableSpareStack_trail!(ld, true)
    @test spares(ld) == (full[1], 0, 0)
    @test LK.growStacks(ld, 1, 0, 0) == LK.BOOLEX_TRUE          # the local stack alone; all three spares are reserved again
    @test spares(ld) == full
    # blocked: false, nothing grown
    ld.shift_status.blocked = 1
    size = (ld.lMax, ld.global_size, ld.trail_size)
    @test LK.growStacks(ld, 1, 1, 1) == LK.BOOLEX_FALSE
    @test (ld.lMax, ld.global_size, ld.trail_size) == size && spares(ld) == full
    ld.shift_status.blocked = 0
    # over the limit
    ld.stacks_limit = 1
    @test LK.growStacks(ld, 0, 1, 0) == LK.STACK_OVERFLOW
    @test (ld.lMax, ld.global_size, ld.trail_size) == size && spares(ld) == full
    # no memory for the local stack: its overflow (2^46 positions are past the address space)
    ld = _dg_engine()
    ld.stacks_limit = typemax(Int) >> 4
    size = (ld.lMax, ld.global_size, ld.trail_size)
    @test LK.growStacks(ld, 1 << 45, 0, 0) == LK.LOCAL_OVERFLOW
    @test (ld.lMax, ld.global_size, ld.trail_size) == size && spares(ld) == full
    @test ld.shift_status.local_shifts == 0 && ld.gc.active == 0
    @test LK.growStacks(ld, 1, 0, 0) == LK.BOOLEX_TRUE          # and the stack still grows
    @test length(ld.slots) == length(ld.slot_values) >= 8192
    # too little room for a spare after a shift that succeeded: swipl's line, the spare stays out
    ld = _dg_engine()
    LK.enableSpareStack_global!(ld, true)
    LK.allocGlobalCells!(ld, LK._globalMax(ld) - ld.gTop - 3)
    @test _dg_stderr(() -> LK.growStacks(ld, 1, 0, 0), ld) ==
        "Could not reenable global-stack\n"
    @test ld.global_spare == 0
end

@testset "f_ensureStackSpace: the trail's leg" begin
    ld = _dg_engine()
    room = LK._trailMax(ld) - length(ld.trail)
    @test LK.f_ensureStackSpace(ld, 0, room) == LK.BOOLEX_TRUE
    @test ld.shift_status.trail_shifts == 0
    @test LK.f_ensureStackSpace(ld, 0, room + 1) == LK.BOOLEX_TRUE
    @test ld.shift_status.trail_shifts == 1 && ld.shift_status.global_shifts == 0
    @test LK._trailMax(ld) - length(ld.trail) > room
    # a global stack that is tight grows with it, when cells are asked for
    for (cells, shifts) in ((1, 1), (0, 0))
        ld = _dg_engine()
        LK.allocGlobalCells!(ld, LK._globalMax(ld) - ld.gTop - 100)
        @test LK.tight(ld, :global) == LK.GROW_TIGHT
        @test LK.f_ensureStackSpace(ld, cells, LK._trailMax(ld) + 1) == LK.BOOLEX_TRUE
        @test ld.shift_status.trail_shifts == 1 && ld.shift_status.global_shifts == shifts
    end
    # blocked: the overflow of the stack without room; raised as the resource error, the trail the stack that is out
    ld = _dg_engine()
    ld.shift_status.blocked = 1
    @test LK.f_ensureStackSpace(ld, 0, LK._trailMax(ld) + 1) == LK.TRAIL_OVERFLOW
    @test LK.f_ensureStackSpace(ld, LK._globalMax(ld) + 1, 0) == LK.GLOBAL_OVERFLOW
    @test ld.exception_term == 0
    @test !LK.ensureStackSpace_ex(ld, 0, LK._trailMax(ld) + 1)
    @test ld.exception_term != 0 && ld.outofstack === :trail
    # the spares are released while an exception is processed
    ld = _dg_engine()
    ld.exception_processing = true
    @test LK.f_ensureStackSpace(ld, 0, LK._trailMax(ld) + 1) == LK.BOOLEX_TRUE
    @test ld.trail_spare == 0 && ld.global_spare == 0 && ld.shift_status.trail_shifts == 0
    # makeMoreStackSpace for the trail
    ld = _dg_engine()
    @test LK.makeMoreStackSpace(ld, LK.TRAIL_OVERFLOW, LK.ALLOW_SHIFT)
    @test ld.shift_status.trail_shifts == 1 && ld.shift_status.global_shifts == 0
end

@testset "include_spare_stack and reenable_spare_stack: one stack at a time" begin
    size(ld, w) = LK._sizeStackP(ld, w)
    spare(ld, w) =
        if w === :local
            ld.local_spare
        elseif w === :global
            ld.global_spare
        else
            ld.trail_spare
        end
    for w in (:local, :global, :trail)
        ld = _dg_engine()
        full, n, room = spare(ld, w), size(ld, w), LK._roomStackP(ld, w)
        @test LK.include_spare_stack(ld, w, 5) == 5             # the spare was whole: nothing is added to the request
        @test spare(ld, w) == 0 && size(ld, w) == n && LK._roomStackP(ld, w) == room + full
        @test LK.include_spare_stack(ld, w, 5) == 5 + full      # there is none: the request asks for it too
        @test LK.include_spare_stack(ld, w, 0) == 0
        @test LK.include_spare_stack(ld, w, LK.GROW_TRIM) == LK.GROW_TRIM
        LK.reenable_spare_stack(ld, w, LK.BOOLEX_TRUE)
        @test spare(ld, w) == full && size(ld, w) == n && LK._roomStackP(ld, w) == room
    end
    # a trim of a stack with less room than its spare asks for the spare
    ld = _dg_engine()
    LK.allocGlobalCells!(ld, LK._globalMax(ld) - ld.gTop - 3)
    @test LK.include_spare_stack(ld, :global, LK.GROW_TRIM) == ld.global_def_spare
    # a shift that failed reserves what room there is, without a line
    ld = _dg_engine()
    LK.enableSpareStack_global!(ld, true)
    LK.allocGlobalCells!(ld, LK._globalMax(ld) - ld.gTop - 3)
    ld.stacks_limit = 1
    @test _dg_stderr(ld) do
        @test LK.growStacks(ld, 0, 1, 0) == LK.STACK_OVERFLOW
    end == ""
    @test ld.global_spare == 3
    # the limit's code reaches the caller of f_ensureStackSpace
    @test LK.f_ensureStackSpace(ld, 100, 0) == LK.STACK_OVERFLOW
    # a global stack past its size grows with any request
    ld = _dg_engine()
    LK.allocGlobalCells!(ld, LK._globalMax(ld) - ld.gTop + 5)
    @test LK.growStacks(ld, 1, 0, 0) == LK.BOOLEX_TRUE
    @test ld.shift_status.global_shifts == 1 && ld.gTop < LK._globalMax(ld)
end

"The four parameter records of `ld`, in the order local, global, trail, argument."
_dg_params(ld) = (
    ld.gc.local_policy, ld.gc.global_policy, ld.gc.trail_policy, ld.gc.argument_policy
)
"The sizes of the three stacks in bytes, as the SHIFT lines give them."
_dg_sizes(ld) = map(w -> 8 * LK._sizeStackP(ld, w), (:local, :global, :trail))
"`'\$set_prolog_stack'(stack, prop, Old, new)`: whether it is true, and Old."
function _dg_set(ld, stack, prop, new)
    ctx = LK.foreign_context{_DG}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    t = LK.PL_new_term_refs(ld, 4)
    LK.PL_put_atom(ld, t, LK.mk_sym(_DG, stack))
    LK.PL_put_atom(ld, t + 1, LK.mk_sym(_DG, prop))
    LK.PL_put_int64(ld, t + 3, new)
    rc = LK.pl_set_prolog_stack4_va(ld, t, 4, ctx)
    return rc == LK.FTRUE, LK.PL_get_integer(ld, t + 2)
end

# Every size here is swipl 10.1.20's in a new thread with `trace_gc` on (`l+g+t = ...`), every start value its `'$set_prolog_stack'(S, P, V, V)`.
@testset "low, factor and min_free are the engine's: a growth and the collector read them" begin
    start = ((0, 0, 1041), (32768, 3, 256), (32768, 3, 256), (0, 0, 256))
    params(ld) = map(p -> (p.small, p.factor, p.min_free), _dg_params(ld))
    ld = _dg_engine()
    other = LK.PL_local_data{_DG}(ld.GD)                        # a second engine of the same database
    @test params(ld) == start && params(other) == start
    @test _dg_sizes(ld) == (32768, 69616, 36848)

    # the predicate sets the record of the engine that calls it, and of no other
    @test _dg_set(ld, :global, :min_free, 100000) == (true, 256)
    @test _dg_set(ld, :global, :low, 7) == (true, 32768)
    @test _dg_set(ld, :trail, :factor, 9) == (true, 3)
    @test _dg_set(ld, :argument, :min_free, 11) == (true, 256)
    @test _dg_set(ld, :argument, :spare, 13) == (true, 0)
    @test _dg_set(ld, :argument, :spare, 0) == (true, 13)
    @test params(ld) == ((0, 0, 1041), (7, 3, 100000), (32768, 9, 256), (0, 0, 11))
    @test params(other) == start

    # min_free is added to a request: 100000 words take the global stack to 1 Mb at once (swipl: statistics(global, 1048544) after one shift)
    @test LK.growStacks(ld, 0, 1, 0) == LK.BOOLEX_TRUE
    @test _dg_sizes(ld) == (32768, 2^20 + 4080, 36848)
    @test LK.growStacks(other, 0, 1, 0) == LK.BOOLEX_TRUE
    @test _dg_sizes(other) == (32768, 135152, 36848)
    # and it makes a stack tight (swipl: l:g:t = 1:0:1, 262144+69616+266224)
    ld = _dg_engine()
    _dg_set(ld, :local, :min_free, 20000)
    _dg_set(ld, :trail, :min_free, 20000)
    @test LK.shiftTightStacks!(ld) == LK.BOOLEX_TRUE
    @test _dg_sizes(ld) == (262144, 69616, 266224)

    # the collector: 20000 cells are above `low`, and below what a larger `low` or `factor` allows
    ld = _dg_engine()
    LK.allocGlobalCells!(ld, 20000)
    ld.statistics.inferences = ld.gc.inferences + 1
    due() = (r=LK.considerGarbageCollect(ld, :global); LK.clearGcSignal!(ld, LK.SIG_GC); r)
    @test due()
    @test _dg_set(ld, :global, :low, 10^6)[1] && !due()
    @test _dg_set(ld, :global, :low, 0)[1] && due()
    ld.gc.global_policy.gced_size = 80000
    @test !due()                                                # 160000 is not above 3*80000
    @test _dg_set(ld, :global, :factor, 1)[1] && due()

    # emptyStacks forgets the size after the last collection, and keeps the parameters
    foreach(p -> p.gced_size = 5, _dg_params(ld))
    before = params(ld)
    LK.emptyStacks!(ld)
    @test all(p -> p.gced_size == 0, _dg_params(ld)) && params(ld) == before
    # allocStacks starts them again
    LK.freeStacks!(ld)
    @test LK.allocStacks!(ld) && params(ld) == start
end

@testset "debugmode raises min_free and grows the tight stacks" begin
    ld = _dg_engine()
    other = LK.PL_local_data{_DG}(ld.GD)
    w = 8 * 1024
    free(ld) = map(p -> p.min_free, _dg_params(ld))
    # swipl, `debug` in a new thread: l:g:t = 1:1:1, 131072+266224+135152; a second `debug` and `nodebug` shift nothing
    @test LK.enlargeMinFreeStacks(ld, 8w, 8w, 8w) == LK.BOOLEX_TRUE
    @test free(ld) == (w, w, w, 256) && _dg_sizes(ld) == (131072, 266224, 135152)
    @test LK.enlargeMinFreeStacks(ld, 8w, 8w, 8w) == LK.BOOLEX_TRUE
    @test _dg_sizes(ld) == (131072, 266224, 135152) && ld.shift_status.global_shifts == 1
    # debugmode does it when the mode is switched on; another engine's stacks it leaves to that engine
    @test LK.debugmode(other, true, nothing, UInt32(0), ld) && other.debugstatus_debugging
    @test free(other) == (w, w, w, 256) && _dg_sizes(other) == (32768, 69616, 36848)
    @test LK.growStacks(other, 0, 1, 0) == LK.BOOLEX_TRUE
    @test _dg_sizes(other) == (32768, 266224, 36848)
    # no room for the debugger: the mode is switched on, the stacks stay
    other = LK.PL_local_data{_DG}(ld.GD)
    other.stacks_limit = 100000
    LK.debugmode(other, true, nothing, UInt32(0))               # its own call: the answer is the message's, not looked at
    @test other.debugstatus_debugging && free(other) == (1041, 256, 256, 256)
    # `have_space_for_debugging(void)` looks at the calling engine: its limit counts, the other's does not
    third = LK.PL_local_data{_DG}(ld.GD)
    @test LK.debugmode(third, true, nothing, UInt32(0), other) &&
        free(third) == (1041, 256, 256, 256)
    LK.debugmode(third, false, nothing, UInt32(0), ld)
    third.stacks_limit = 100000
    @test LK.debugmode(third, true, nothing, UInt32(0), ld) &&
        free(third) == (1024 * 8, 1024 * 8, 1024 * 8, 256)
    # shifting is blocked: false, the mode as it was
    ld = _dg_engine()
    ld.shift_status.blocked = 1
    @test !LK.debugmode(ld, true, nothing, UInt32(0)) && !ld.debugstatus_debugging
end

# pl-trace.c:2201, :2237: `min_free` is raised on the engine named, `shiftTightStacks(void)` is the calling thread's
@testset "debugmode on another engine: its owner shifts at the next check, no other stacks change (audit D-1665)" begin
    ld = _dg_engine()
    other, third, own = LK.PL_local_data{_DG}(ld.GD),
    LK.PL_local_data{_DG}(ld.GD),
    LK.PL_local_data{_DG}(ld.GD)
    free(e) = map(p -> p.min_free, _dg_params(e))
    state(e) =
        (e.debugstatus_debugging, e.debugstatus_skiplevel, e.debugstatus_tracing, free(e))
    free0, size0, state0 = free(ld), _dg_sizes(ld), state(ld)
    LK.debugmode(own, true, nothing, UInt32(0))                 # an engine's own call shifts at once
    @test _dg_sizes(own) == (131072, 266224, 135152)            # swipl, `debug` in a new thread
    @test LK.debugmode(other, true, nothing, UInt32(0), ld)
    @test state(other) == state(own)                            # nothing else differs from the engine's own call
    @test _dg_sizes(other) == size0 && other.shift_status.global_shifts == 0
    # the owner's next check: the end of a collection
    @test LK.garbageCollect(other, _DG_USER) == LK.BOOLEX_TRUE
    @test _dg_sizes(other) == _dg_sizes(own) && other.shift_status.global_shifts == 1
    # neither the calling engine nor a third one is touched
    for e in (ld, third)
        @test state(e) == state0 && free(e) == free0 && _dg_sizes(e) == size0
        @test e.shift_status.global_shifts == 0
    end
    # the calling engine's own tight stacks are shifted by the call (swipl: main's global_shifts goes from 0 to 1), the other's are not
    ld.gc.global_policy.min_free = 100000
    @test LK.debugmode(third, true, nothing, UInt32(0), ld)
    @test _dg_sizes(ld)[2] == 2^20 + 4080 && ld.shift_status.global_shifts == 1
    @test _dg_sizes(third) == size0 && third.shift_status.global_shifts == 0 &&
        free(third) == free(own)
end

@testset "a second thread sets debugmode on this thread's engine: this one shifts at its own check (audit D-1665)" begin
    ld = _dg_engine()                                           # this task's
    theirs, third = LK.PL_local_data{_DG}(ld.GD), LK.PL_local_data{_DG}(ld.GD)
    size0 = _dg_sizes(ld)
    task = Threads.@spawn (
        Threads.threadid(), LK.debugmode(ld, true, nothing, UInt32(0), theirs)
    )
    @test timedwait(() -> istaskdone(task), 60.0) === :ok
    @test fetch(task)[2]
    @test ld.debugstatus_debugging && !theirs.debugstatus_debugging &&
        !third.debugstatus_debugging
    @test _dg_sizes(ld) == size0 && ld.shift_status.global_shifts == 0         # the stacks are as this thread left them
    @test LK.shiftTightStacks!(ld) == LK.BOOLEX_TRUE            # its next check
    @test _dg_sizes(ld) == (131072, 266224, 135152) && ld.shift_status.global_shifts == 1
    for e in (theirs, third)
        @test _dg_sizes(e) == size0 && e.shift_status.global_shifts == 0
    end
end

@testset "considerGarbageCollect does not look at the room below the stack limit" begin
    # swipl 10.1.20: a list of 200000 is live, the limit is lowered to 8700000, garbage fills the 8 Mb global stack: resource_error, no collection first
    ld = _dg_engine()
    ld.statistics.inferences = ld.gc.inferences + 1
    @test LK.growStacks(ld, 0, 100000, 0) == LK.BOOLEX_TRUE &&
        _dg_sizes(ld)[2] == 2^20 + 4080
    LK.allocGlobalCells!(ld, LK._globalMax(ld) - ld.gTop - 10)
    ld.gc.global_policy.gced_size = 400000                      # below 3*gced_size + low, far above gced_size + limit/32
    ld.stacks_limit = 1_130_000 ÷ 8
    @test !LK.considerGarbageCollect(ld, nothing) && !LK.pendingGcSignal(ld, LK.SIG_GC)
end

@testset "hasStackSpace and ensureStackSpace_ex keep the room to bind: 7 cells, 6 trail entries (pl-incl.h:2658-2664, pl-gc.h:119)" begin
    ld = _dg_engine()
    LK._growGlobalStack!(ld, LK._globalMax(ld))                 # the vector holds the whole modelled size: only the sizes decide
    LK.allocGlobalCells!(ld, LK._globalMax(ld) - ld.gTop - 20)
    troom = LK._trailMax(ld) - length(ld.trail)
    @test troom > 256                                           # not tight
    @test LK.hasStackSpace(ld, 13) && !LK.hasStackSpace(ld, 14)
    @test LK.hasStackSpace(ld, 0, troom - 6) && !LK.hasStackSpace(ld, 0, troom - 5)
    shifts() = (ld.shift_status.global_shifts, ld.shift_status.trail_shifts)
    @test LK.ensureStackSpace_ex(ld, 13, troom - 6) && shifts() == (0, 0)
    @test LK.ensureStackSpace_ex(ld, 14, 0) && shifts() == (1, 0)
    @test LK.ensureStackSpace_ex(ld, 0, troom - 5) && shifts() == (1, 1)
    # pl-dict.c's `gTop+n > gMax` has no such margin
    ld = _dg_engine()
    LK._growGlobalStack!(ld, LK._globalMax(ld))
    LK.allocGlobalCells!(ld, LK._globalMax(ld) - ld.gTop - 20)
    @test !LK._dict_overflow(ld, 20, true) && LK._dict_overflow(ld, 21, true)
end
