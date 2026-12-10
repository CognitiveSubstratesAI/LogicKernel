# ORIGINAL: white-box rows for the pl-file.c functions FILE1 ports, each with the C line its expected value is read off; none has a swipl differential (C-API functions no Prolog goal calls, or a branch swipl takes differently, marked per row).
# test/files/test_file1_rest.jl — FILE1: PL_get_stream_handle, setCloseOnExec, isConsoleStream, is_stream_blob, newline_domain_error,
# shareStandardStream, copyStandardStreams, release_stream_ref, gc_close_stream (+ pl-stream.c Sshare, Sgcclose).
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

_term_of(ld, x) = (t = LK.PL_new_term_ref(ld); LK.PL_put_atom(ld, t, x); t)

@testset "FILE1: PL_get_stream_handle (pl-file.c:985-990) is term_stream_handle(SH_ERRORS|SH_ALIAS|SH_NOPAIR)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    # an alias names its stream
    @test LK.PL_get_stream_handle(ld, _term_of(ld, _tls(:user_output))) === LK.Suser_output(ld)
    @test LK.PL_get_stream_handle(ld, _term_of(ld, _tls(:user_input))) === LK.Suser_input(ld)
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
        "c" * _codes("domain_error") * "/2(a" * _codes("newline") * ",a" * _codes("foo") * ")"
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

# setCloseOnExec: upstream (pl-file.c:2138-2165) answers permission_error(close_on_exec, stream, S) when `Sfileno(s) < 0`, else sets
# FD_CLOEXEC. THE KERNEL ANSWERS THE ERROR FOR EVERY STREAM (the DIVERGES of the port: no descriptor, no fcntl); swipl succeeds on a file
# stream and on user_output, so these rows pin the kernel's answer, not swipl's.
@testset "FILE1: setCloseOnExec raises permission_error(close_on_exec, stream, S) for every stream (known difference from swipl)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    uo = LK.Suser_output(ld)
    for val in (true, false)
        t = _term_of(ld, _tls(:user_output))
        @test LK.setCloseOnExec(ld, uo, t, val) === false
        @test _formal_text(ld) ==
            "c" * _codes("permission_error") * "/3(a" * _codes("close_on_exec") * ",a" *
              _codes("stream") * ",a" * _codes("user_output") * ")"
        LK.PL_clear_exception(ld)
    end
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "FILE1: isConsoleStream is the non-Windows macro `false` (pl-file.c:1335-1341)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    for i in (LK.SNO_USER_INPUT, LK.SNO_USER_OUTPUT, LK.SNO_USER_ERROR)
        @test LK.isConsoleStream(ld.IO_streams[i + 1]) === false
    end
end

# shareStandardStream (pl-file.c:351-368) and copyStandardStreams (pl-file.c:371-395), read off the C. The kernel has no stream mutex (Sshare is
# 0 for every stream), so the OWNER branch shares a stream as it is and a FOREIGN caller (`owner` false) gets the process's Sinput, Soutput,
# Serror, which the port reads off `ldold`'s user streams (the DIVERGES); no swipl differential: a C-internal function no goal calls.
@testset "FILE1: shareStandardStream (pl-file.c:351): owner keeps the stream, a foreign caller gets the user streams" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    dir = mktempdir()
    try
        f, _ = LK.Sopen_file(joinpath(dir, "x"), "w")
        for i in (LK.SNO_USER_INPUT, LK.SNO_USER_OUTPUT, LK.SNO_USER_ERROR, LK.SNO_CURRENT_INPUT, LK.SNO_CURRENT_OUTPUT, LK.SNO_PROTOCOL)
            @test LK.shareStandardStream(ld, f, i, true) === f
        end
        @test LK.shareStandardStream(ld, f, LK.SNO_USER_INPUT, false) === LK.Suser_input(ld)
        @test LK.shareStandardStream(ld, f, LK.SNO_CURRENT_INPUT, false) === LK.Suser_input(ld)
        @test LK.shareStandardStream(ld, f, LK.SNO_USER_OUTPUT, false) === LK.Suser_output(ld)
        @test LK.shareStandardStream(ld, f, LK.SNO_CURRENT_OUTPUT, false) === LK.Suser_output(ld)
        @test LK.shareStandardStream(ld, f, LK.SNO_USER_ERROR, false) === LK.Suser_error(ld)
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
        r0 = (sin.references, sout.references, serr.references)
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
        @test (sin.references, sout.references, serr.references) == r0 .+ (2, 2, 1)
        # PL_THREAD_CUR_STREAMS: all six entries are shared (the owner's own, a file as current output and protocol), no tail
        f, _ = LK.Sopen_file(joinpath(dir, "x"), "w")
        ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] = f
        ld.IO_streams[LK.SNO_PROTOCOL + 1] = f
        rf = f.references
        ldcur = LK.PL_local_data{_TL}(gd)
        LK.copyStandardStreams(ld, ldcur, ld, LK.PL_THREAD_CUR_STREAMS)
        @test ldcur.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] === f
        @test ldcur.IO_streams[LK.SNO_PROTOCOL + 1] === f
        @test ldcur.IO_streams[LK.SNO_CURRENT_INPUT + 1] === sin
        @test f.references == rf + 2
        # a caller that is not the owner of `ldold`: the file cannot be shared, the process's streams stand in (the protocol: NULL)
        ldnon = LK.PL_local_data{_TL}(gd)
        LK.copyStandardStreams(ldnew, ldnon, ld, LK.PL_THREAD_CUR_STREAMS)
        @test ldnon.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] === sout
        @test ldnon.IO_streams[LK.SNO_PROTOCOL + 1] === nothing
        @test f.references == rf + 2
        ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] = sout
        ld.IO_streams[LK.SNO_PROTOCOL + 1] = nothing
        LK.Sclose(f)
    finally
        rm(dir; recursive=true, force=true)
    end
end

@testset "FILE1: Sshare is 0 without a mutex, Sgcclose closes (pl-stream.c)" begin
    dir = mktempdir()
    try
        f, _ = LK.Sopen_file(joinpath(dir, "x"), "w")
        @test LK.Sshare(f) == 0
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
        LK.Sacquire(s); LK.Sacquire(s)
        @test LK.release_stream_ref(ld, ref)
        @test s.references == 1
        @test s.magic == LK.SIO_MAGIC
        # the last reference, the flag `agc_close_streams` off (the default): the stream stays open
        @test LK.release_stream_ref(ld, ref)
        @test s.references == 0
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
        @test String(take!(errio)) == "WARNING: AGC: closed <stream>(0x" * string(s.context; base = 16) * ")\n"
        LK.PL_close_foreign_frame(ld, fid)
    finally
        rm(dir; recursive=true, force=true)
    end
end
