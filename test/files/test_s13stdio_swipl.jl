# ORIGINAL: no upstream file; LogicKernel's own rows for the process's standard streams (SWI-Stream.h `Sinput`, `Soutput`, `Serror`).
# SWI-Stream.h:329-336: the three are `&S__iob[0..2]`, "Libs standard streams"; `Suser_input` and its kin are the streams Prolog bound.
# So what C code writes with `Sdprintf`, `Sprintf` and `Sfprintf(Serror, ..)` does not follow `set_stream(S, alias(user_error))`.
# NOT RUN when written.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"An engine whose process streams and user streams are different, each on a buffer: `(gd, ld, texts)`; `texts()` empties the four output buffers."
function _sio_engine(; booted::Bool=true)
    gd = booted ? LK.PL_global_data{_TL}() : LK.setupProlog(_TL)
    ld = LK.PL_local_data{_TL}(gd)
    ld.GD = gd
    pout, perr, uout, uerr = IOBuffer(), IOBuffer(), IOBuffer(), IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer("p\n"))
    LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, pout)
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, perr)
    for (n, io, flags) in (
        (LK.SNO_USER_INPUT, IOBuffer("u\n"), LK.SIO_INPUT),
        (LK.SNO_USER_OUTPUT, uout, LK.SIO_OUTPUT), (LK.SNO_USER_ERROR, uerr, LK.SIO_OUTPUT)
    )
        s = LK.Snew(ld, LK.Sjulia_io(io, false), flags | LK.SIO_FBUF, LK.Siofunctions)
        LK.setStandardStream(ld, n, s)
    end
    function texts()
        for s in (LK.Soutput(ld), LK.Serror(ld), LK.Suser_output(ld), LK.Suser_error(ld))
            LK.Sflush(s::LK.IOSTREAM)
        end
        return (;
            out=String(take!(pout)), err=String(take!(perr)),
            user_out=String(take!(uout)), user_err=String(take!(uerr))
        )
    end
    return gd, ld, texts
end

_sio_only(; out="", err="", user_out="", user_err="") = (; out, err, user_out, user_err)

# swipl 10.1.20 with user_error bound to a file E: `[1] current_output closed; set to user_output` is on the process's descriptor 2 and
# E is empty (pl-file.c:1717-1734 popOutputContext, Sdprintf)
const _SIO_PL = """
closed :- open('o.txt', write, O), current_output(C), set_output(O),
    with_output_to(string(_), close(O)), set_output(C).
"""

@testset "S13STDIO: Sdprintf writes to Serror, not to user_error" begin
    gd, ld, texts = _sio_engine()
    rc = mktempdir() do d
        cd(d) do
            write("p.pl", _SIO_PL)
            st, _ = LK.load_file!(gd, ld, joinpath(d, "p.pl"))
            @test st === :ok
            texts()
            proc = LK.isCurrentProcedure(
                sym_key(lk_sym(_TL, :closed)), 0, LK.MODULE_user(gd)
            )
            fid = LK.PL_open_foreign_frame(ld)
            r = LK.PL_call_predicate(
                gd, ld, nothing, LK.PL_Q_PASS_EXCEPTION, proc, LK.PL_new_term_refs(ld, 0)
            )
            LK.PL_close_foreign_frame(ld, fid)
            r
        end
    end
    @test rc
    @test texts() == _sio_only(; err="[1] current_output closed; set to user_output\n")
end

# pl-init.c:1764 usage (Sfprintf(Serror, ..)), 1787-1828 version, print_abi_version and arch (Sprintf: Soutput)
@testset "S13STDIO: the texts of --help, --version, --abi-version and --arch" begin
    _, ld, texts = _sio_engine()
    @test LK.usage(ld)
    @test texts() == _sio_only(; err=LK.usage_text())
    @test LK.arch(ld)
    @test texts() == _sio_only(; out=LK.PLARCH * "\n")
    @test LK.print_abi_version(ld, "10-1-2")
    @test texts() == _sio_only(; out="10-1-2\n")
    @test LK.version(ld)
    t = texts()
    @test startswith(t.out, "SWI-Prolog version ") && t == _sio_only(; out=t.out)
end

"A frame of the foreign between/3 as the engine's environment, its parent off the stack, where the walk of the backtrace stays (`_dbhand` of test_dbg1_callers.jl)."
function _sio_frame!(gd, ld)
    def =
        LK.isCurrentProcedure(sym_key(lk_sym(_TL, :between)), 3, LK.MODULE_system(gd)).definition
    LK.clear(def, LK.HIDE_CHILDS)                         # isDebugFrame asks a top frame of a system predicate for its query: `z` has none
    z = LK.pushFrame!(ld, ld.lTop)
    ld.frames[z].predicate = def
    ld.frames[z].clause = nothing
    ld.frames[z].parent = 0
    ld.frames[z].level = UInt32(0)
    ld.lTop = LK.argFrameP(ld.frames[z].base, 0)
    fr = LK.pushFrame!(ld, ld.lTop)
    f = ld.frames[fr]
    LK.setNextFrameFlags(f, ld.frames[z])
    f.predicate = def
    f.clause = nothing
    f.parent = z
    f.level = UInt32(1)
    arg = LK._atom_word!(ld, lk_sym(_TL, :sio_arg))
    for i in 0:2
        ld.slots[LK.argFrameP(f.base, i) + 1] = arg
    end
    ld.lTop = LK.argFrameP(f.base, 3)
    ld.frames[z].base = 1 << 60
    LK.PL_open_foreign_frame(ld)
    ld.environment_frame = fr
    return nothing
end

# pl-error.c:1024-1052: user_error in error: the message goes to Serror with debug_on_error, unless Serror is in error as well;
# print_message/2 not defined: the text goes to Serror, PL_backtrace(5, 1) to user_error (pl-trace.c:1439-1443). Without a query and an
# environment frame `ctx.fr` is NULL and the walk writes nothing (pl-trace.c:1402, 1671-1693): not even "No stack??", since the engine is there.
@testset "S13STDIO: printMessage falls back to Serror" begin
    gd, ld, texts = _sio_engine(; booted=false)
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, lk_sym(_TL, :sio_msg))
    @test LK.PL_backtrace_string(ld, 5, LK.PL_BT_SAFE) == ""
    LK.printMessage(ld, :error, t)
    @test texts() == _sio_only(; err="print_message/2: recursive call: sio_msg\n")

    _sio_frame!(gd, ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, lk_sym(_TL, :sio_msg))
    bt = something(LK.PL_backtrace_string(ld, 5, LK.PL_BT_SAFE), "")
    @test startswith(bt, "  [1] ") && count(==('\n'), bt) == 5
    LK.printMessage(ld, :error, t)
    @test texts() ==
        _sio_only(; err="print_message/2: recursive call: sio_msg\n", user_err=bt)

    LK.setPrologFlagMask!(ld, LK.PLFLAG_DEBUG_ON_ERROR)
    LK.Sseterr(LK.Suser_error(ld), LK.SIO_FERR, "full")
    LK.printMessage(ld, :error, t)
    LK.Sclearerr(LK.Suser_error(ld))
    want = "[$(LK.PL_thread_self(ld))] printMessage(): Cannot write to user_error:\nsio_msg\n"
    @test texts() == _sio_only(; err=want)

    LK.clearPrologFlagMask!(ld, LK.PLFLAG_DEBUG_ON_ERROR)
    LK.Sseterr(LK.Suser_error(ld), LK.SIO_FERR, "full")
    LK.printMessage(ld, :error, t)
    LK.setPrologFlagMask!(ld, LK.PLFLAG_DEBUG_ON_ERROR)
    LK.Sseterr(LK.Serror(ld), LK.SIO_FERR, "full")
    LK.printMessage(ld, :error, t)
    LK.Sclearerr(LK.Suser_error(ld))
    LK.Sclearerr(LK.Serror(ld))
    @test texts() == _sio_only()
end

# swipl 10.1.20: `WARNING: AGC: closed <stream>(0x..)` is on descriptor 2, a rebound user_error gets nothing (pl-file.c:758-790)
@testset "S13STDIO: the warning of a stream the atom collector closes" begin
    _, ld, texts = _sio_engine()
    LK.setPrologFlagMask!(ld, LK.PLFLAG_AGC_CLOSE_STREAMS)
    s = LK.Snew(ld, LK.Sjulia_io(IOBuffer(), false), LK.SIO_OUTPUT, LK.Siofunctions)
    n = LK.getStreamContext(ld, s)
    ref = LK.stream_ref(n, 0)
    LK.gc_close_stream(ld, ref, s)
    @test s.magic != LK.SIO_MAGIC
    @test texts() ==
        _sio_only(; err="WARNING: AGC: closed " * LK._stream_ref_text(ref) * "\n")
end

# pl-os.c:2171-2230
@testset "S13STDIO: ResetTty and Sread_terminal take the process's streams" begin
    gd, ld, texts = _sio_engine()
    in, uin = LK.Sinput(ld), LK.Suser_input(ld)
    LK.ResetTty(ld)
    @test in.iofunctions !== nothing && uin.iofunctions === nothing
    @test LK.Soutput(ld).iofunctions === in.iofunctions === LK.Serror(ld).iofunctions
    @test LK.Suser_output(ld).iofunctions === nothing

    # `ison(Soutput, SIO_ISATTY)` decides, `Suser_output` is flushed
    mem = zeros(UInt8, 8)
    uout = LK.Suser_output(ld)
    ld.prompt_next = false
    LK.Sputcode(Int('x'), uout)
    uout.flags |= LK.SIO_ISATTY
    @test LK.Sread_terminal(gd, ld, in, mem, 1, 1) == 1
    @test uout.bufp != uout.buffer                                  # Soutput is no terminal: not flushed
    uout.flags &= ~LK.SIO_ISATTY
    LK.Soutput(ld).flags |= LK.SIO_ISATTY
    @test LK.Sread_terminal(gd, ld, in, mem, 1, 1) == 1
    @test uout.bufp == uout.buffer
    @test texts() == _sio_only(; user_out="x")
end

# pl-file.c:6248-6254: `in != Sinput`, `out != Soutput`, `error != Serror` compare the streams, not their descriptors
@testset "S13STDIO: set_system_IO/3 knows the process's streams by identity" begin
    _, ld, _ = _sio_engine()
    for (n, flags) in (
        (LK.SNO_USER_INPUT, LK.SIO_LBUF | LK.SIO_INPUT),
        (LK.SNO_USER_OUTPUT, LK.SIO_LBUF | LK.SIO_OUTPUT),
        (LK.SNO_USER_ERROR, LK.SIO_NBUF | LK.SIO_OUTPUT)
    )
        LK.setStandardStream(ld, n, LK._std_stream(ld, IOBuffer(), LK.SIO_STDIO | flags))
    end
    LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 3)
    for (i, name) in enumerate((:user_input, :user_output, :user_error))
        LK.PL_put_atom(ld, a + i - 1, lk_sym(_TL, name))
    end
    log = Tuple{Int, Int}[]
    @test LK._set_system_IO(ld, a, a + 1, a + 2, (x, y) -> (push!(log, (x, y)); 0))
    @test log == [(0, 0), (1, 1), (2, 2)]
end

# A difference that stands: a process stream that a host closes is made again; upstream's stays, closed.
@testset "S13STDIO: Serror after a host closed it" begin
    _, ld, _ = _sio_engine()
    err, uerr = LK.Serror(ld), LK.Suser_error(ld)
    LK.getStreamContext(ld, err)
    LK.Sclose(err, ld)
    @test LK.Serror(ld) !== err && LK.Serror(ld).magic == LK.SIO_MAGIC
    @test LK.Suser_error(ld) === uerr
end
