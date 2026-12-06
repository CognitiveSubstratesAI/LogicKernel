# ORIGINAL: THR-QTS's gate — the timespec helpers (in the Float64 fold) and the queue message of pl-thread.c (src/pl-thread.jl), getIndexOfTerm of pl-index.c (src/pl-index.jl); upstream has no such test.
# test/thread/test_queue_timeout_class_a_swipl.jl — the C helpers behind swipl-devel's src/Tests/thread/queue_timeout.pl and queue_select.pl
# (thread_get_message/3 with timeout(T) and deadline(D); a message recorded and queued). These are internal C functions: no Prolog goal reaches
# them, so swipl 10.1.20 cannot be asked for their answers. The expected values are written from pl-thread.c at the pin 18168e62 (lines
# 4562-4590 create/free_thread_message, 4697-4790 timespec_set_dbl ... timespec_msecs, 5268-5275 timespec_add_double) and from pl-index.c
# 259-263 (getIndexOfTerm): each row names the arithmetic of the C code and uses values a Float64 holds exactly (halves, quarters, powers of two),
# except the rows that name the cut of timespec_set_dbl (whole nanoseconds, towards zero).
# THE FLOAT64 FOLD: a timespec here is the Float64 of seconds, so the carry of nanoseconds and the borrow of timespec_diff have no rows of their
# own: the rows state the sums and differences those C steps produce.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl, src/pl-index.jl, src/pl-rec.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"An engine with the values of `vs` put into term references; `(ld, t)` — the value `i` is term reference `t + i` (a term reference `r` is the slot `r + 1`)."
function _qt_engine(vs::Vector{_R})
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, length(vs))
    pvm = LK.PutVarMap()
    for (i, v) in enumerate(vs)
        LK.putSlotValue!(ld, t + i, v, pvm)
    end
    return ld, t - 1
end

@testset "THR-QTS timespec helpers (pl-thread.c, Float64 fold)" begin
    @testset "carry_timespec_nanos: the value itself (nothing to carry in one number)" begin
        @test LK.carry_timespec_nanos(1.5) === 1.5
        @test LK.carry_timespec_nanos(0.0) === 0.0
    end

    @testset "get_current_timespec: the wall clock" begin
        a = LK.WallTime()
        t = LK.get_current_timespec()
        b = LK.WallTime()
        @test a <= t <= b || abs(t - a) < 1.0       # (the clock is read between two reads of it)
        @test t > 1.0e9                             # seconds since the Epoch
    end

    @testset "timespec_set_dbl: whole seconds plus whole nanoseconds, cut towards zero" begin
        @test LK.timespec_set_dbl(1.5) === 1.5
        @test LK.timespec_set_dbl(0.25) === 0.25
        @test LK.timespec_set_dbl(0.0) === 0.0
        @test LK.timespec_set_dbl(-1.5) === -1.5    # ip = -1, fp = -0.5: (long)(-0.5e9) = -500000000
        @test LK.timespec_set_dbl(2.0000000004) === 2.0                 # 0.4 ns is cut
        @test LK.timespec_set_dbl(1.0000000015) === 1.0 + 1.0e-9        # 1.5 ns: 1 ns stays
        @test LK.timespec_set_dbl(Inf) === Inf      # the C cast is undefined there: the value is kept
        @test isnan(LK.timespec_set_dbl(NaN))
    end

    @testset "timespec_diff: a - b" begin
        @test LK.timespec_diff(5.0, 3.25) === 1.75
        @test LK.timespec_diff(3.25, 5.0) === -1.75
        @test LK.timespec_diff(2.5, 2.5) === 0.0
        @test LK.timespec_diff(2.0, 1.5) === 0.5    # tv_nsec 0 - 500000000 < 0: one second borrowed
    end

    @testset "timespec_add: spec + add, nanoseconds carried" begin
        @test LK.timespec_add(1.5, 2.75) === 4.25
        @test LK.timespec_add(0.75, 0.5) === 1.25   # 750000000 + 500000000 carries one second
        @test LK.timespec_add(0.0, 0.0) === 0.0
        @test LK.timespec_add(-1.0, 0.5) === -0.5
    end

    @testset "timespec_sign" begin
        @test LK.timespec_sign(1.0) == 1
        @test LK.timespec_sign(1.0e-9) == 1         # tv_sec 0, tv_nsec > 0
        @test LK.timespec_sign(0.0) == 0
        @test LK.timespec_sign(-0.0) == 0
        @test LK.timespec_sign(-1.0e-9) == -1       # normalised: tv_sec -1
        @test LK.timespec_sign(-3.0) == -1
        @test LK.timespec_sign(NaN) == 0
    end

    @testset "timespec_cmp: the sign of the difference" begin
        @test LK.timespec_cmp(2.0, 1.0) == 1
        @test LK.timespec_cmp(1.0, 2.0) == -1
        @test LK.timespec_cmp(1.25, 1.25) == 0
        @test LK.timespec_cmp(3.5, 3.25) == 1       # 500000000 - 250000000 > 0
        @test LK.timespec_cmp(3.25, 3.5) == -1
    end

    @testset "timespec_msecs: tv_sec*1000 + (tv_nsec + 999999) / 1000000, as a DWORD" begin
        @test LK.timespec_msecs(0.0) === UInt32(0)
        @test LK.timespec_msecs(2.5) === UInt32(2500)
        @test LK.timespec_msecs(0.0001) === UInt32(1)           # 100000 ns rounds up to 1 ms
        @test LK.timespec_msecs(1.0) === UInt32(1000)
        @test LK.timespec_msecs(0.5) === UInt32(500)
        @test LK.timespec_msecs(-1.0) === UInt32(2^32 - 1000)   # -1000 as a DWORD
    end

    @testset "timespec_add_double: ts + whole seconds + whole nanoseconds of tmo" begin
        @test LK.timespec_add_double(10.0, 0.5) === 10.5
        @test LK.timespec_add_double(10.0, 1.75) === 11.75
        @test LK.timespec_add_double(0.75, 0.5) === 1.25        # the nanoseconds carry
        @test LK.timespec_add_double(1.0, 0.0) === 1.0
        @test LK.timespec_add_double(1.0, -0.25) === 0.75
        @test LK.timespec_add_double(1.0, Inf) === Inf          # the C cast is undefined there: added as it is
    end
end

@testset "THR-QTS queue message (pl-thread.c create_thread_message, free_thread_message)" begin
    vals = _R[
        _rf("f", _rs("x")),     # 1: a compound
        _rs("a"),               # 2: an atom
        _rv(7),                 # 3: an unbound variable
        _rf("f", _rs("y")),     # 4: another compound, the same functor
        _rf("g", _rs("x")),     # 5: another functor
    ]
    ld, t = _qt_engine(vals)

    @testset "getIndexOfTerm: a functor for a compound, the atom itself, 0 for a variable" begin
        kc = LK.getIndexOfTerm(ld, t + 1)
        @test kc != 0
        @test LK.getIndexOfTerm(ld, t + 4) == kc                # same functor, other argument
        @test LK.getIndexOfTerm(ld, t + 5) != kc                # other functor
        @test LK.getIndexOfTerm(ld, t + 2) != 0                 # an atom_t
        @test LK.getIndexOfTerm(ld, t + 2) != kc
        @test LK.getIndexOfTerm(ld, t + 3) == 0                 # TAG_VAR
    end

    @testset "create_thread_message: record, key, no successor, sequence 0" begin
        msg = LK.create_thread_message(ld, t + 1)
        @test msg isa LK.thread_message
        @test msg.next === nothing
        @test msg.message isa LK.record
        @test msg.key == LK.getIndexOfTerm(ld, t + 1)
        @test msg.sequence_id == UInt64(0)
        m4 = LK.create_thread_message(ld, t + 4)
        @test m4.key == msg.key                                 # the same functor
        @test m4.message.code != msg.message.code               # a different term, a different record
        again = LK.create_thread_message(ld, t + 1)
        @test again.message.code == msg.message.code            # the same term, the same record
        @test again !== msg
    end

    @testset "create_thread_message: an unbound variable is recorded with key 0" begin
        msg = LK.create_thread_message(ld, t + 3)
        @test msg.message isa LK.record
        @test msg.key == 0
    end

    @testset "free_thread_message!: the record is dropped, a second call is harmless" begin
        msg = LK.create_thread_message(ld, t + 2)
        @test msg.message !== nothing
        @test LK.free_thread_message!(msg) === nothing
        @test msg.message === nothing
        @test LK.free_thread_message!(msg) === nothing
        @test msg.message === nothing
    end
end
