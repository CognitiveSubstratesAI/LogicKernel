# ORIGINAL: white-box rows for the pl-file.c functions FILE1 ports, each with the C line its expected value is read off; none has a swipl differential (C-API functions no Prolog goal calls, or a branch swipl takes differently, marked per row).
# test/files/test_file1_rest.jl — FILE1: PL_get_stream_handle, setCloseOnExec, isConsoleStream, is_stream_blob, newline_domain_error,
# shareStandardStream, copyStandardStreams, release_stream_ref, gc_close_stream (+ pl-stream.c Sshare, Sgcclose), wait_for_input/3.
# [WIP, unrun: edit-only lane; the gate decides]
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel

const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}, Bool})
_tls(x) = lk_sym(_TL, Symbol(x))

_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"

# the formal part (the first argument of `error/2`) of the exception the local data holds, as text
function _formal_text(ld)::String
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return "none"
    return _enc(child(lk_answer(ld, ex), 2))
end

function _enc(t)::String
    k = kind(t)
    if k === SYM
        # a blob (a stream) has no text: encode it by its type name, `sym_text` raises on it
        is_blob(t) && return "b" * _codes(String(blob_type(t)))
        return is_nil(t) ? "nil" : "a" * _codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractFloat && return "f$(v)"
        v isa Integer && return "i$v"
        return "?$(typeof(v))"
    elseif k === VAR
        return "V"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_enc(child(t, i)) for i in 2:nchildren(t)], ",") * ")"
end

_term_of(ld, x) = (t=LK.PL_new_term_ref(ld); LK.PL_put_atom(ld, t, x); t)

@testset "FILE1: PL_get_stream_handle (pl-file.c:985-990) is term_stream_handle(SH_ERRORS|SH_ALIAS|SH_NOPAIR)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    # an alias names its stream
    @test LK.PL_get_stream_handle(ld, _term_of(ld, _tls(:user_output))) ===
        LK.Suser_output(ld)
    @test LK.PL_get_stream_handle(ld, _term_of(ld, _tls(:user_input))) ===
        LK.Suser_input(ld)
    @test LK.PL_exception(ld, 0) == 0
    # a number is no stream: domain_error(stream_or_alias, 1.5), the answer swipl gives for nl(1.5)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_float(ld, t, 1.5)
    @test LK.PL_get_stream_handle(ld, t) === nothing
    @test _formal_text(ld) ==
        "c" * _codes("domain_error") * "/2(a" * _codes("stream_or_alias") * ",f1.5)"
    LK.PL_clear_exception(ld)
    # an alias nobody made: existence_error(stream, Alias)
    @test LK.PL_get_stream_handle(ld, _term_of(ld, _tls(:zz_no_such))) === nothing
    @test occursin(_codes("existence_error"), _formal_text(ld))
    LK.PL_clear_exception(ld)
    # a stream blob of an open file names its stream, and not any more once the stream is closed
    dir = mktempdir()
    try
        s, _ = LK.Sopen_file(joinpath(dir, "x"), "w")
        b = LK.PL_new_term_ref(ld)
        @test LK.PL_unify_stream(ld, b, s)
        @test LK.PL_get_stream_handle(ld, b) === s
        LK.Sclose(s)
    finally
        rm(dir; recursive=true, force=true)
    end
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "FILE1: is_stream_blob (pl-file.c:5741-5750): a stream blob only, not an alias, a number or a variable" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    @test !LK.is_stream_blob(ld, _term_of(ld, _tls(:user_output)))      # an alias is an ordinary atom
    @test !LK.is_stream_blob(ld, _term_of(ld, _tls(:foo)))
    t = LK.PL_new_term_ref(ld)
    @test !LK.is_stream_blob(ld, t)                                      # a variable: PL_get_atom fails
    @test LK.PL_put_float(ld, t, 2.5)
    @test !LK.is_stream_blob(ld, t)
    dir = mktempdir()
    try
        s, _ = LK.Sopen_file(joinpath(dir, "x"), "w")
        b = LK.PL_new_term_ref(ld)
        @test LK.PL_unify_stream(ld, b, s)
        @test LK.is_stream_blob(ld, b)
        LK.Sclose(s)
    finally
        rm(dir; recursive=true, force=true)
    end
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "FILE1: newline_domain_error (pl-file.c:2222-2231): domain_error(newline, Atom), the culprit a term reference" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    @test LK.newline_domain_error(ld, _tls(:foo), "") === false
    @test _formal_text(ld) ==
        "c" * _codes("domain_error") * "/2(a" * _codes("newline") * ",a" * _codes("foo") *
          ")"
    LK.PL_clear_exception(ld)
    @test LK.PL_exception(ld, 0) == 0
    # the caller `atom_to_newline_mode` reaches it for every atom that is no mode, and for `detect` on an output stream
    @test LK.atom_to_newline_mode(ld, _tls(:bar), LK.SIO_INPUT) === nothing
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    @test LK.atom_to_newline_mode(ld, _tls(:detect), LK.SIO_OUTPUT) === nothing
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    @test LK.atom_to_newline_mode(ld, _tls(:detect), LK.SIO_INPUT) == LK.SIO_NL_DETECT
    LK.PL_close_foreign_frame(ld, fid)
end

# setCloseOnExec (pl-file.c:2138-2165): permission_error(close_on_exec, stream, S) when `Sfileno(s) < 0`, else FD_CLOEXEC is set or
# cleared with fcntl; stream_close_on_exec_prop reads it back (fcntl F_GETFD). The predicates against swipl:
# test/files/test_s13divstr_fileno_swipl.jl.
@testset "FILE1: setCloseOnExec sets and clears FD_CLOEXEC; permission_error for a stream without a descriptor" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    t = _term_of(ld, _tls(:x))
    mktempdir() do d
        s, _ = LK.Sopen_file(joinpath(d, "x"), "w")
        fd = LK.Sfileno(s)
        @test fd > 2
        @test LK._c_fcntl(fd, LK.F_GETFD, 0) == 1           # Snew: FD_CLOEXEC
        @test LK.setCloseOnExec(ld, s, t, false) === true
        @test LK._c_fcntl(fd, LK.F_GETFD, 0) == 0
        @test LK.setCloseOnExec(ld, s, t, true) === true
        @test LK._c_fcntl(fd, LK.F_GETFD, 0) == 1
        LK.Sclose(s)
    end
    m = LK.Sopen_string(Vector{UInt8}("abc"), 3, "r")
    for val in (true, false)
        @test LK.setCloseOnExec(ld, m, t, val) === false
        @test _formal_text(ld) ==
            "c" * _codes("permission_error") * "/3(a" * _codes("close_on_exec") * ",a" *
              _codes("stream") * ",a" * _codes("x") * ")"
        LK.PL_clear_exception(ld)
    end
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "FILE1: isConsoleStream is false off Windows (pl-file.c:1322-1341)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    for i in (LK.SNO_USER_INPUT, LK.SNO_USER_OUTPUT, LK.SNO_USER_ERROR)
        @test LK.isConsoleStream(ld, ld.IO_streams[i + 1]) ===
            (Sys.iswindows() && i != LK.SNO_USER_INPUT)
    end
end

# shareStandardStream (pl-file.c:351-368) and copyStandardStreams (pl-file.c:371-395), read off the C. A stream made with
# SIO_NOMUTEX (Sopenmem, with_output_to/2) has no mutex: the OWNER shares it (Sshare) and a FOREIGN caller (`owner` false) gets the process's
# Sinput, Soutput, Serror for it; every other stream is shared by both. The port reads the process's streams off `ldold` (`process_stream`); no swipl differential: a C-internal function no goal calls.
@testset "FILE1: shareStandardStream (pl-file.c:351): owner keeps the stream, a foreign caller gets the user streams" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    dir = mktempdir()
    try
        f, _ = LK.Sopen_file(joinpath(dir, "x"), "w")
        for i in (LK.SNO_USER_INPUT, LK.SNO_CURRENT_OUTPUT, LK.SNO_PROTOCOL)        # a file has a mutex: any caller shares it
            @test LK.shareStandardStream(ld, f, i, false) === f
        end
        f.flags |= LK.SIO_NOMUTEX                        # as Sopenmem makes a stream
        f.mutex = nothing
        for i in (
            LK.SNO_USER_INPUT,
            LK.SNO_USER_OUTPUT,
            LK.SNO_USER_ERROR,
            LK.SNO_CURRENT_INPUT,
            LK.SNO_CURRENT_OUTPUT,
            LK.SNO_PROTOCOL
        )
            f.flags |= LK.SIO_NOMUTEX
            f.mutex = nothing
            @test LK.shareStandardStream(ld, f, i, true) === f
            @test (f.flags & LK.SIO_NOMUTEX) == 0        # Sshare made it a shared stream
        end
        f.flags |= LK.SIO_NOMUTEX
        f.mutex = nothing
        @test LK.shareStandardStream(ld, f, LK.SNO_USER_INPUT, false) === LK.Suser_input(ld)
        @test LK.shareStandardStream(ld, f, LK.SNO_CURRENT_INPUT, false) ===
            LK.Suser_input(ld)
        @test LK.shareStandardStream(ld, f, LK.SNO_USER_OUTPUT, false) ===
            LK.Suser_output(ld)
        @test LK.shareStandardStream(ld, f, LK.SNO_CURRENT_OUTPUT, false) ===
            LK.Suser_output(ld)
        @test LK.shareStandardStream(ld, f, LK.SNO_USER_ERROR, false) === LK.Suser_error(ld)
        LK.setStandardStream(ld, LK.SNO_USER_OUTPUT, LK.Suser_error(ld))                # rebound: still the process's Soutput
        @test LK.shareStandardStream(ld, f, LK.SNO_USER_OUTPUT, false) ===
            LK.process_stream(ld, LK.SNO_USER_OUTPUT) !== LK.Suser_output(ld)
        LK.restoreStandardStream(ld, LK.SNO_USER_OUTPUT)
        @test LK.shareStandardStream(ld, f, LK.SNO_PROTOCOL, false) === nothing        # the `default:` case
        @test LK.shareStandardStream(ld, nothing, LK.SNO_USER_OUTPUT, false) === nothing # a NULL stream stays NULL
        @test LK.shareStandardStream(ld, nothing, LK.SNO_USER_OUTPUT, true) === nothing
        LK.Sclose(f)
    finally
        rm(dir; recursive=true, force=true)
    end
end

@testset "FILE1: copyStandardStreams (pl-file.c:371): user streams, then current streams or the PL_THREAD_CUR_STREAMS copy" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    dir = mktempdir()
    try
        sin, sout, serr = LK.Suser_input(ld), LK.Suser_output(ld), LK.Suser_error(ld)
        r0 = (sin.references[], sout.references[], serr.references[])
        ld.IO_stream_type_check = LK.ST_TRUE
        # flags 0: user_input/output/error copied (one reference each), then current_input/output = the user streams (a second reference)
        ldnew = LK.PL_local_data{_TL}(gd)
        LK.copyStandardStreams(ld, ldnew, ld, 0)
        @test ldnew.IO_stream_type_check == LK.ST_TRUE
        @test ldnew.IO_streams[LK.SNO_USER_INPUT + 1] === sin
        @test ldnew.IO_streams[LK.SNO_USER_OUTPUT + 1] === sout
        @test ldnew.IO_streams[LK.SNO_USER_ERROR + 1] === serr
        @test ldnew.IO_streams[LK.SNO_CURRENT_INPUT + 1] === sin
        @test ldnew.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] === sout
        @test ldnew.IO_streams[LK.SNO_PROTOCOL + 1] === nothing
        @test (sin.references[], sout.references[], serr.references[]) == r0 .+ (2, 2, 1)
        # PL_THREAD_CUR_STREAMS: all six entries are shared (the owner's own, a file as current output and protocol), no tail
        f, _ = LK.Sopen_file(joinpath(dir, "x"), "w")
        ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] = f
        ld.IO_streams[LK.SNO_PROTOCOL + 1] = f
        rf = f.references[]
        ldcur = LK.PL_local_data{_TL}(gd)
        LK.copyStandardStreams(ld, ldcur, ld, Int(LK.PL_THREAD_CUR_STREAMS))
        @test ldcur.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] === f
        @test ldcur.IO_streams[LK.SNO_PROTOCOL + 1] === f
        @test ldcur.IO_streams[LK.SNO_CURRENT_INPUT + 1] === sin
        @test f.references[] == rf + 2
        # a caller that is not the owner of `ldold`: a stream without a mutex cannot be shared, the process's streams stand in (the protocol: NULL)
        f.flags |= LK.SIO_NOMUTEX
        f.mutex = nothing                               # `!s->mutex` is what shareStandardStream asks (pl-file.c:352)
        ldnon = LK.PL_local_data{_TL}(gd)
        LK.copyStandardStreams(ldnew, ldnon, ld, Int(LK.PL_THREAD_CUR_STREAMS))
        @test ldnon.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] === sout
        @test ldnon.IO_streams[LK.SNO_PROTOCOL + 1] === nothing
        @test f.references[] == rf + 2
        ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] = sout
        ld.IO_streams[LK.SNO_PROTOCOL + 1] = nothing
        LK.Sclose(f)
    finally
        rm(dir; recursive=true, force=true)
    end
end

@testset "FILE1: Sshare is 0 and clears SIO_NOMUTEX, Sgcclose closes (pl-stream.c)" begin
    dir = mktempdir()
    try
        f, _ = LK.Sopen_file(joinpath(dir, "x"), "w")
        f.flags |= LK.SIO_NOMUTEX
        f.mutex = nothing
        @test LK.Sshare(f) == 0 && (f.flags & LK.SIO_NOMUTEX) == 0
        @test LK.Sgcclose(f, LK.SIO_CLOSE_TRYLOCK) == 0
        @test f.magic != LK.SIO_MAGIC
        @test LK.Sgcclose(f, LK.SIO_CLOSE_TRYLOCK) == -1     # already closed: S__close's first test
    finally
        rm(dir; recursive=true, force=true)
    end
end

@testset "FILE1: _stream_ref_text, release_stream_ref, gc_close_stream (pl-file.c:758-800)" begin
    @test LK._stream_ref_text(LK.stream_ref(255, 0)) == "<stream>(0xff)"
    @test LK._stream_ref_text(LK.stream_ref(0, 16)) == "<stream>(0x10)"
    @test LK._stream_ref_text(LK.stream_ref(255, 16)) == "<stream>(0xff,0x10)"
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    errio = IOBuffer()
    serr = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, errio)
    dir = mktempdir()
    try
        fid = LK.PL_open_foreign_frame(ld)
        s, _ = LK.Sopen_file(joinpath(dir, "x"), "w")
        b = LK.PL_new_term_ref(ld)
        @test LK.PL_unify_stream(ld, b, s)                 # the stream is in the table: its number is `s.context`
        ref = LK.stream_ref(s.context, 0)
        @test s.context != 0
        # a blob of no known stream, and a blob whose stream is still referenced: nothing closed
        @test LK.release_stream_ref(ld, LK.stream_ref(0, 0))
        @test LK.release_stream_ref(ld, LK.stream_ref(99999, 0))
        # the blob `PL_unify_stream` made holds one reference already (os/pl-file.c:739 `acquire_stream_ref`)
        @test s.references[] == 1
        LK.Sacquire(s)
        @test LK.release_stream_ref(ld, ref)
        @test s.references[] == 1
        @test s.magic == LK.SIO_MAGIC
        # the last reference, the flag `agc_close_streams` off (the default): the stream stays open
        @test LK.release_stream_ref(ld, ref)
        @test s.references[] == 0
        @test s.magic == LK.SIO_MAGIC
        # the flag on, an erased stream: unallocStream only, the stream is not closed again
        LK.setPrologFlagMask!(ld, LK.PLFLAG_AGC_CLOSE_STREAMS)
        s.erased = true
        LK.gc_close_stream(ld, ref, s)
        @test s.magic == LK.SIO_MAGIC
        s.erased = false
        # a standard stream is never closed
        LK.gc_close_stream(ld, LK.stream_ref(1, 0), LK.Suser_output(ld))
        @test LK.Suser_output(ld).magic == LK.SIO_MAGIC
        LK.Sflush(serr)
        @test String(take!(errio)) == ""
        # the flag on, the last reference: closed, and the warning on user_error
        LK.Sacquire(s)
        @test LK.release_stream_ref(ld, ref)
        @test s.magic != LK.SIO_MAGIC
        LK.Sflush(serr)
        @test String(take!(errio)) ==
            "WARNING: AGC: closed <stream>(0x" * string(s.context; base=16) * ")\n"
        LK.PL_close_foreign_frame(ld, fid)
    finally
        rm(dir; recursive=true, force=true)
    end
end

# wait_for_input/3 (pl-file.c:2752-2940, the HAVE_POLL branch). Descriptors are real pipes, so the rows are deterministic (the standard
# input's readiness depends on how the runner starts it: not tested). Expected values are read off the pin's C (the line in each comment);
# swipl was not queried (its answers for a pipe descriptor are the same by that code). A stream without a
# descriptor (a string) raises domain_error(waitable_stream, S); a file is always ready.
function _wfi_pipe()
    fds = Vector{Cint}(undef, 2)
    @assert ccall(:pipe, Cint, (Ptr{Cint},), fds) == 0
    return (Int(fds[1]), Int(fds[2]))
end
_wfi_write(w::Int) = ccall(:write, Cssize_t, (Cint, Ptr{UInt8}, Csize_t), w, UInt8[0x78], 1)
_wfi_close(fds...) = foreach(fd -> ccall(:close, Cint, (Cint,), fd), fds)

# the integers of the proper list `t` holds, or nothing
function _wfi_ints(ld, t)
    out = Int[]
    h = LK.PL_new_term_ref(ld)
    l = LK.PL_copy_term_ref(ld, t)
    while LK.PL_get_list(ld, l, h, l)
        v = LK.PL_get_integer(ld, h)
        v === nothing && return nothing
        push!(out, v)
    end
    return LK.PL_get_nil(ld, l) ? out : nothing
end

# run wait_for_input(Fds, R, Timeout): the result `foreign_t`, the term reference of R
function _wfi_call(ld, fds::Vector{Int}, put_timeout::Function)
    ctx = LK.foreign_context{_TL}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    t = LK.PL_new_term_refs(ld, 3)
    l = LK.PL_new_term_ref(ld)
    h = LK.PL_new_term_ref(ld)
    LK.PL_put_nil(ld, l)
    for fd in reverse(fds)
        LK.PL_put_integer(ld, h, fd)
        LK.PL_cons_list(ld, l, h, l)
    end
    LK.PL_put_term(ld, t, l)
    put_timeout(ld, t + 2)
    return LK.pl_wait_for_input3_va(ld, t, 3, ctx), t
end

@testset "FILE1: wait_for_input/3 (pl-file.c:2752-2940): ready descriptors in list order, [] on timeout" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    r1, w1 = _wfi_pipe()
    r2, w2 = _wfi_pipe()
    try
        # the empty list and a timeout of 0: [] (C 2790-2800: no descriptor, poll(NULL, 0, 0) returns 0)
        rc, t = _wfi_call(ld, Int[], (ld, a) -> LK.PL_put_integer(ld, a, 0))
        @test rc == LK.FTRUE
        @test _wfi_ints(ld, t + 1) == Int[]
        # nothing written: the pipes are not ready within a timeout of 0 (integer, float, negative)
        for put in (
            (ld, a) -> LK.PL_put_integer(ld, a, 0),
            (ld, a) -> LK.PL_put_integer(ld, a, -5),
            (ld, a) -> LK.PL_put_float(ld, a, 0.0),
            (ld, a) -> LK.PL_put_float(ld, a, -1.5)
        )
            rc, t = _wfi_call(ld, [r1, r2], put)
            @test rc == LK.FTRUE
            @test _wfi_ints(ld, t + 1) == Int[]
        end
        # a byte on the second pipe: exactly that descriptor, whichever the timeout form
        @test _wfi_write(w2) == 1
        for put in (
            (ld, a) -> LK.PL_put_integer(ld, a, 0),
            (ld, a) -> LK.PL_put_integer(ld, a, 1),
            (ld, a) -> LK.PL_put_float(ld, a, 0.25),
            (ld, a) -> LK.PL_put_atom(ld, a, _tls(:infinite))
        )
            rc, t = _wfi_call(ld, [r1, r2], put)
            @test rc == LK.FTRUE
            @test _wfi_ints(ld, t + 1) == [r2]
        end
        # both ready: both, in the list's order
        @test _wfi_write(w1) == 1
        rc, t = _wfi_call(ld, [r2, r1], (ld, a) -> LK.PL_put_integer(ld, a, 0))
        @test rc == LK.FTRUE
        @test _wfi_ints(ld, t + 1) == [r2, r1]
    finally
        _wfi_close(r1, w1, r2, w2)
        LK.PL_close_foreign_frame(ld, fid)
    end
end

@testset "FILE1: wait_for_input/3 raises the errors of the C (list, element and timeout checks)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    ctx = LK.foreign_context{_TL}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    fid = LK.PL_open_foreign_frame(ld)
    zero_timeout = (ld, a) -> LK.PL_put_integer(ld, a, 0)
    function call_with(put_list, put_timeout)
        t = LK.PL_new_term_refs(ld, 3)
        put_list(ld, t)
        put_timeout(ld, t + 2)
        return LK.pl_wait_for_input3_va(ld, t, 3, ctx)
    end
    # an unbound list: instantiation_error (C 2780); a partial list the same; not a list: type_error(list, foo)
    @test call_with((ld, a) -> LK.PL_put_variable(ld, a), zero_timeout) == LK.FFALSE
    @test _formal_text(ld) == "a" * _codes("instantiation_error")
    LK.PL_clear_exception(ld)
    @test call_with(
        (ld, a) -> (
            h=LK.PL_new_term_ref(ld); v=LK.PL_new_term_ref(ld);
            LK.PL_put_integer(ld, h, 3); LK.PL_cons_list(ld, a, h, v)
        ),
        zero_timeout
    ) == LK.FFALSE
    @test _formal_text(ld) == "a" * _codes("instantiation_error")
    LK.PL_clear_exception(ld)
    @test call_with((ld, a) -> LK.PL_put_atom(ld, a, _tls(:foo)), zero_timeout) == LK.FFALSE
    @test _formal_text(ld) ==
        "c" * _codes("type_error") * "/2(a" * _codes("list") * ",a" * _codes("foo") * ")"
    LK.PL_clear_exception(ld)
    # an element that names no stream: existence_error (PL_get_stream with SH_ALIAS, C 2815)
    @test call_with(
        (ld, a) -> (
            h=LK.PL_new_term_ref(ld);
            LK.PL_put_atom(ld, h, _tls(:zz_no_such));
            LK.PL_put_nil(ld, a); LK.PL_cons_list(ld, a, h, a)
        ),
        zero_timeout
    ) == LK.FFALSE
    @test occursin(_codes("existence_error"), _formal_text(ld))
    LK.PL_clear_exception(ld)
    # a timeout that is no number: type_error(float, foo) (PL_get_float_ex, C 2866); the list is checked first, so [] reaches it
    @test call_with(
        (ld, a) -> LK.PL_put_nil(ld, a), (ld, a) -> LK.PL_put_atom(ld, a, _tls(:foo))
    ) == LK.FFALSE
    @test _formal_text(ld) ==
        "c" * _codes("type_error") * "/2(a" * _codes("float") * ",a" * _codes("foo") * ")"
    LK.PL_clear_exception(ld)
    # an integer timeout whose milliseconds exceed INT_MAX: representation_error(timeout) (C 2850-2862)
    @test call_with(
        (ld, a) -> LK.PL_put_nil(ld, a), (ld, a) -> LK.PL_put_integer(ld, a, 3_000_000)
    ) == LK.FFALSE
    @test _formal_text(ld) ==
        "c" * _codes("representation_error") * "/1(a" * _codes("timeout") * ")"
    LK.PL_clear_exception(ld)
    # a float timeout whose milliseconds exceed INT_MAX: domain_error(timeout, 1.0e9) (C 2873-2880)
    @test call_with(
        (ld, a) -> LK.PL_put_nil(ld, a), (ld, a) -> LK.PL_put_float(ld, a, 1.0e9)
    ) == LK.FFALSE
    @test _formal_text(ld) ==
        "c" * _codes("domain_error") * "/2(a" * _codes("timeout") * ",f1.0e9)"
    LK.PL_clear_exception(ld)
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "FILE1: wait_for_input/3 on a file stream answers it, on a string stream raises domain_error(waitable_stream, S)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    ctx = LK.foreign_context{_TL}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    dir = mktempdir()
    try
        write(joinpath(dir, "x"), "abc")
        fid = LK.PL_open_foreign_frame(ld)
        s, _ = LK.Sopen_file(joinpath(dir, "x"), "r")
        t = LK.PL_new_term_refs(ld, 3)
        h = LK.PL_new_term_ref(ld)
        @test LK.PL_unify_stream(ld, h, s)
        LK.PL_put_nil(ld, t)
        LK.PL_cons_list(ld, t, h, t)
        LK.PL_put_integer(ld, t + 2, 0)
        @test LK.pl_wait_for_input3_va(ld, t, 3, ctx) == LK.FTRUE
        ready = LK.PL_new_term_ref(ld)
        @test LK.PL_get_list(ld, t + 1, ready, t + 1) && LK.PL_get_nil(ld, t + 1)
        @test LK.compareStandard_cells(ld, -(ready + 1), -(h + 1), true) == LK.CMPEX_EQUAL
        LK.Sclose(s)
        m = LK.Sopen_string(Vector{UInt8}("abc"), 3, "r")
        t = LK.PL_new_term_refs(ld, 3)
        h = LK.PL_new_term_ref(ld)
        @test LK.PL_unify_stream(ld, h, m)
        LK.PL_put_nil(ld, t)
        LK.PL_cons_list(ld, t, h, t)
        LK.PL_put_integer(ld, t + 2, 0)
        @test LK.pl_wait_for_input3_va(ld, t, 3, ctx) == LK.FFALSE
        f = _formal_text(ld)
        @test occursin("c" * _codes("domain_error") * "/2(a" * _codes("waitable_stream"), f)
        LK.PL_clear_exception(ld)
        LK.PL_close_foreign_frame(ld, fid)
    finally
        rm(dir; recursive=true, force=true)
    end
end
