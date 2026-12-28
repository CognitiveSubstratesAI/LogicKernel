# ORIGINAL: white-box rows for the lines of gc_close_stream, release_stream_ref and wait_for_input/3 no other file fails on (tools/mutants/FILE1.py): no swipl-devel counterpart.
# test/files/test_file1_gcwait_wb.jl — pl-file.c:757-802 and :2752-2975. Expected values: the C, and swipl 10.1.20 for wait_for_input/3 (asked with open(pipe(..)):
# a pipe at its end is ready; [] with 3000000 and with 1.0e9 raises representation_error(timeout) and domain_error(timeout,1.0e+09); a string is no waitable_stream).
# Every wait here ends by itself, also when the limit is computed wrongly: a descriptor is ready, or a task makes it so.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _GW = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# an engine whose Serror writes to `errio`, with the flag agc_close_streams on; `f(ld, errtext, open_stream)`
function _gw_engine(f::Function)
    gd = LK.PL_global_data{_GW}()
    ld = LK.PL_local_data{_GW}(gd)
    errio = IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, errio)
    LK.setPrologFlagMask!(ld, LK.PLFLAG_AGC_CLOSE_STREAMS)
    LK.PL_open_foreign_frame(ld)
    mktempdir() do dir
        n = Ref(0)
        # a stream in the table whose blob holds its one reference
        function open_stream()
            s, _ = LK.Sopen_file(joinpath(dir, string("f", n[] += 1)), "w")
            @test LK.PL_unify_stream(ld, LK.PL_new_term_ref(ld), s)
            @test s.context != 0 && s.references[] == 1
            return s
        end
        errtext() = (LK.Sflush(LK.Serror(ld)); String(take!(errio)))
        f(ld, errtext, open_stream)
    end
    return nothing
end
_gw_text(what, s) = "WARNING: AGC: $(what) <stream>(0x" * string(s.context; base=16) * ")\n"

@testset "a stream that is closing is left alone, without a warning (FI19; pl-file.c:761)" begin
    _gw_engine() do ld, errtext, open_stream
        s = open_stream()
        s.flags |= LK.SIO_CLOSING
        LK.gc_close_stream(ld, LK.stream_ref(s.context, 0), s)
        @test errtext() == ""
        s.flags &= ~LK.SIO_CLOSING
        @test LK.Sclose(s) == 0
    end
end

@testset "a stream another task has locked is not closed, and the warning says so (FI20; pl-file.c:770-777)" begin
    _gw_engine() do ld, errtext, open_stream
        s = open_stream()
        held, done = Channel{Int}(1), Channel{Nothing}(1)
        t = Threads.@spawn begin
            put!(held, LK.Slock(s))
            take!(done)
            LK.Sunlock(s)
        end
        @test take!(held) == 0
        try
            LK.gc_close_stream(ld, LK.stream_ref(s.context, 0), s)
        finally
            put!(done, nothing)
            wait(t)
        end
        @test s.magic == LK.SIO_MAGIC
        @test errtext() == _gw_text("failed to close (locked)", s)
        @test LK.Sclose(s) == 0
    end
end

@testset "nothing is written about Serror itself (FI21; pl-file.c:772)" begin
    _gw_engine() do ld, errtext, open_stream
        serr = LK.Serror(ld)
        other = open_stream()
        LK.setStandardStream(ld, LK.SNO_USER_ERROR, other)      # user_error is another stream now: Serror is no standard stream
        @test LK.standardStreamIndexFromStream(ld, serr) == -1 && LK.Serror(ld) === serr
        serr.upstream = other                                   # a filter sits on it: the close fails, and it can still be written
        LK.gc_close_stream(ld, LK.stream_ref(1, 0), serr)
        serr.upstream = nothing
        @test serr.magic == LK.SIO_MAGIC
        @test errtext() == ""
    end
end

@testset "release_stream_ref closes at the last reference only (FI22; pl-file.c:792)" begin
    _gw_engine() do ld, errtext, open_stream
        s = open_stream()
        ref = LK.stream_ref(s.context, 0)
        LK.Sacquire(s)
        @test LK.release_stream_ref(ld, ref)
        @test s.references[] == 1 && s.magic == LK.SIO_MAGIC
        @test errtext() == ""
        text = _gw_text("closed", s)
        @test LK.release_stream_ref(ld, ref)
        @test s.magic != LK.SIO_MAGIC
        @test errtext() == text
    end
end

@testset "release_stream_ref closes the write stream of the blob (FI23; pl-file.c:796-797)" begin
    _gw_engine() do ld, errtext, open_stream
        s = open_stream()
        text = _gw_text("closed", s)
        @test LK.release_stream_ref(ld, LK.stream_ref(0, s.context))
        # the count: a closed stream keeps the bit SIO_REF_CLOSED (pl-stream.h)
        @test LK.SIO_REF_COUNT(s.references[]) == 0 && s.magic != LK.SIO_MAGIC
        @test errtext() == text
    end
end

# `f(ld, r, w)` with a new pipe; the descriptors `f` closed are not closed again (it returns the open ones)
function _gw_pipe(f::Function)
    gd = LK.PL_global_data{_GW}()
    ld = LK.PL_local_data{_GW}(gd)
    LK.PL_open_foreign_frame(ld)
    fds = Vector{Cint}(undef, 2)
    @test ccall(:pipe, Cint, (Ptr{Cint},), fds) == 0
    for fd in f(ld, Int(fds[1]), Int(fds[2]))
        ccall(:close, Cint, (Cint,), fd)
    end
    return nothing
end
_gw_write(w::Int) = ccall(:write, Cssize_t, (Cint, Ptr{UInt8}, Csize_t), w, UInt8[0x78], 1)

# wait_for_input([Fd], R, Timeout): what it answers and whether R is [Fd] (true), [] (false) or neither (nothing)
function _gw_wait(ld, fd::Int, timeout::Union{Int, Float64})
    t = LK.PL_new_term_refs(ld, 3)
    h = LK.PL_new_term_ref(ld)
    LK.PL_put_integer(ld, h, fd)
    LK.PL_put_nil(ld, t)
    LK.PL_cons_list(ld, t, h, t)
    if timeout isa Int
        LK.PL_put_integer(ld, t + 2, timeout)
    else
        LK.PL_put_float(ld, t + 2, timeout)
    end
    ctx = LK.foreign_context{_GW}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    rc = LK.pl_wait_for_input3_va(ld, t, 3, ctx)
    LK.PL_get_nil(ld, t + 1) && return rc, false
    one = LK.PL_get_list(ld, t + 1, h, t + 1) && LK.PL_get_nil(ld, t + 1)
    return rc, one && LK.PL_get_integer(ld, h) == fd ? true : nothing
end

# the name and the first argument of the pending error's formal term
function _gw_error(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return "none"
    f = child(lk_answer(ld, ex), 2)
    LK.PL_clear_exception(ld)
    return sym_text(child(f, 1)) * "(" * sym_text(child(f, 2)) * ")"
end

@testset "the time limit is in seconds: a byte that comes after half a second is seen (FI29, FI31; pl-file.c:2861-2888)" begin
    for limit in (20, 20.0)                                     # a limit of 20 ms ends before the byte comes
        _gw_pipe() do ld, r, w
            t = Threads.@spawn (sleep(0.5); _gw_write(w))
            @test _gw_wait(ld, r, limit) == (LK.FTRUE, true)
            @test fetch(t) == 1
            (r, w)
        end
    end
end

@testset "a limit of 0 or less does not wait (FI33; pl-file.c:2888)" begin
    for limit in (0.0, -1.5)
        _gw_pipe() do ld, r, w
            t = Threads.@spawn (sleep(1.0); _gw_write(w))       # ends a wait that should not be
            @test _gw_wait(ld, r, limit) == (LK.FTRUE, false)
            @test fetch(t) == 1
            (r, w)
        end
    end
end

@testset "a limit over INT_MAX ms is an error, also when the descriptor is ready (FI30, FI32; pl-file.c:2872, 2884)" begin
    _gw_pipe() do ld, r, w
        @test _gw_write(w) == 1
        @test _gw_wait(ld, r, 3_000_000)[1] == LK.FFALSE
        @test _gw_error(ld) == "representation_error(timeout)"
        @test _gw_wait(ld, r, 1.0e9)[1] == LK.FFALSE
        @test _gw_error(ld) == "domain_error(timeout)"
        (r, w)
    end
end

@testset "a byte, an end of file and an error are all ready (FI34, FI35; pl-file.c:2741-2743)" begin
    _gw_pipe() do ld, r, w
        @test _gw_wait(ld, r, 0) == (LK.FTRUE, false)
        @test _gw_write(w) == 1
        @test _gw_wait(ld, r, 0) == (LK.FTRUE, true)            # POLLIN
        (r, w)
    end
    _gw_pipe() do ld, r, w
        ccall(:close, Cint, (Cint,), w)
        @test _gw_wait(ld, r, 0) == (LK.FTRUE, true)            # POLLHUP alone: the pipe is empty and has no writer
        (r,)
    end
    _gw_pipe() do ld, r, w
        ccall(:close, Cint, (Cint,), r)
        @test _gw_wait(ld, w, 0) == (LK.FTRUE, true)            # POLLERR alone: a pipe nobody reads
        (w,)
    end
end

@testset "a stream without a descriptor is no waitable_stream (FI28; pl-file.c:2827)" begin
    _gw_pipe() do ld, r, w
        # open_string/2's stream (its handle is a memfile; the handle of a `Sopen_string` stream is the stream itself, which has no end under the fault)
        m = LK.Sopenmem(
            Ref{Union{Nothing, Vector{UInt8}}}(Vector{UInt8}("abc")), Ref(3), "r"
        )
        t = LK.PL_new_term_refs(ld, 3)
        h = LK.PL_new_term_ref(ld)
        @test LK.PL_unify_stream(ld, h, m)
        LK.PL_put_nil(ld, t)
        LK.PL_cons_list(ld, t, h, t)
        LK.PL_put_integer(ld, t + 2, 0)
        ctx = LK.foreign_context{_GW}(LK.FRG_FIRST_CALL, UInt(0), nothing)
        @test LK.pl_wait_for_input3_va(ld, t, 3, ctx) == LK.FFALSE
        @test _gw_error(ld) == "domain_error(waitable_stream)"
        (r, w)
    end
end
