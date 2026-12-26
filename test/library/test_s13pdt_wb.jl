# ORIGINAL: S13PDT — packages/PDT/pdt_console.c (3a22d42614d7): the console wrapper of user_input and user_output. The bytes of
# the two Prolog rows are swipl 10.1.20's (`use_module(library(pdt_console)), pdt_install_console` on a pipe).
# TERM TYPES PER CHUNK: ALL — the records carry the term type (src/pl-global.jl, src/pl-load.jl, src/pl-ext.jl)
using Test, LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _PDT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _PDT_PL = """
:- use_module(library(pdt_console)).
t_install :- pdt_install_console.
t_write :- write('a\\eb\\ecd'), nl, flush_output.
t_char(C) :- get_single_char(C).
"""

# the standard streams of `ld` on the two buffers, the flags of a file stream
function _pdt_streams(ld, input::String, outflags::UInt32)
    iin = IOBuffer(input)
    iout = IOBuffer()
    sin = LK.Snew(
        LK.Sjulia_io(iin, false), LK.SIO_INPUT | LK.SIO_TEXT | LK.SIO_FBUF, LK.Siofunctions
    )
    sout = LK.Snew(
        LK.Sjulia_io(iout, false), LK.SIO_OUTPUT | LK.SIO_TEXT | outflags, LK.Siofunctions
    )
    for i in (LK.SNO_USER_INPUT, LK.SNO_CURRENT_INPUT)
        ld.IO_streams[i + 1] = sin
    end
    for i in (LK.SNO_USER_OUTPUT, LK.SNO_CURRENT_OUTPUT)
        ld.IO_streams[i + 1] = sout
    end
    return sin, sout, iout
end

# (`booted`: a database that has run the boot files, for the loader)
function _pdt_new(input::String="", outflags::UInt32=LK.SIO_FBUF; booted::Bool=false)
    gd = booted ? LK.PL_global_data{_PDT}() : LK.setupProlog(_PDT)
    ld = LK.PL_local_data{_PDT}(gd)
    ld.GD = gd
    sin, sout, iout = _pdt_streams(ld, input, outflags)
    return gd, ld, sin, sout, iout
end

_pdt_put(s, text) = (LK.Sfputs(text, s); LK.Sflush(s))
_pdt_taken(io) = String(take!(io))

@testset "S13PDT: every ESC written goes out as ESC ESC, a short count writes the tail again" begin
    _, ld, sin, sout, iout = _pdt_new()
    @test LK.pdt_wrap_console(ld) == LK.FTRUE
    @test sin.functions == LK.Sfilterfunctions && sout.functions == LK.Sfilterfunctions
    @test length(ld.GD.pdt_consoles) == 1
    _pdt_put(sout, "a\eb\ecd\n")
    @test _pdt_taken(iout) == "a\e\eb\e\ecd\nd\n"           # swipl 10.1.20
    _pdt_put(sout, "plain\n")
    @test _pdt_taken(iout) == "plain\n"
    @test_throws AssertionError LK.pdt_wrap_console(ld)     # the C's assert
end

# pdt_console.c pdt_wrap_console has one `assert` a side; with both streams wrapped the second hides the first
@testset "S13PDT: either side wrapped alone is refused (PDT-A1)" begin
    for (n, input) in ((LK.SNO_USER_OUTPUT, true), (LK.SNO_USER_INPUT, false))
        _, ld, sin, sout, _ = _pdt_new()
        LK.pdt_wrap_console(ld)
        fresh = LK.Snew(
            LK.Sjulia_io(IOBuffer(), false),
            (input ? LK.SIO_OUTPUT : LK.SIO_INPUT) | LK.SIO_TEXT | LK.SIO_FBUF,
            LK.Siofunctions
        )
        ld.IO_streams[n + 1] = fresh
        @test LK.pdt_is_wrapped(input ? sin : sout, input)
        @test_throws AssertionError LK.pdt_wrap_console(ld)
        @test fresh.functions == LK.Siofunctions            # refused before anything is replaced
    end
end

@testset "S13PDT: an unbuffered output is written out without a flush" begin
    _, ld, _, sout, iout = _pdt_new("", LK.SIO_NBUF)
    LK.pdt_wrap_console(ld)
    LK.Sfputs("xy", sout)
    @test _pdt_taken(iout) == "xy"
end

# An IOBuffer has the bytes at once; a pipe whose writes Julia buffers keeps them until a flush (the C's write is `write(2)`)
@testset "S13PDT: the bytes leave the buffer of an unbuffered output's pipe (PDT-N1)" begin
    for (outflags, held) in ((LK.SIO_NBUF, 0), (LK.SIO_FBUF, 2))
        _, ld, _, sout, _ = _pdt_new("", outflags)
        p = Pipe()
        Base.link_pipe!(p; reader_supports_async=true, writer_supports_async=true)
        Base.buffer_writes(p.in)
        sout.handle = LK.Sjulia_io(p.in, false)
        c = LK.find_console(ld, UInt(0), LK.pdt_handle(sout))
        @test c.org_output_functions == LK.Siofunctions
        mem = Vector{UInt8}(codeunits("xy"))
        @test LK.pdt_org_write(c, sout, mem, 1, 2, false) == 2
        @test bytesavailable(p.in.sendbuf) == held
        close(p.in)
        close(p.out)
    end
end

@testset "S13PDT: a raw terminal asks for one character, else the stream reads as before" begin
    _, ld, sin, sout, iout = _pdt_new("xy\nrest\n")
    LK.pdt_wrap_console(ld)
    LK.setPrologFlagMask!(ld, LK.PLFLAG_TTY_CONTROL)
    sin.flags |= LK.SIO_RAW
    @test LK.Sgetc(sin) == Int('x')
    @test _pdt_taken(iout) == "\es"
    sin.flags &= ~LK.SIO_RAW
    @test LK.Sgetc(sin) == Int('\n')                        # the console's two bytes were "xy"
    @test _pdt_taken(iout) == ""
end

@testset "S13PDT: control and seek are the stream's own" begin
    _, ld, sin, sout, _ = _pdt_new("abc")
    @test LK.S_has_seek(sin)
    LK.pdt_wrap_console(ld)
    @test LK.S_has_seek(sin) && LK.S_has_seek_member(sin)
    @test LK.S_seek64(sin, Int64(2), LK.SIO_SEEK_SET) == (2, 0)
    @test LK.Sgetc(sin) == Int('c')
    @test LK.S_control(sout, LK.SIO_FLUSHOUTPUT, nothing) == 0
    @test LK.S_control(sin, LK.SIO_LASTERROR, nothing) == -1          # Scontrol_file: EINVAL
end

@testset "S13PDT: closing gives the functions back" begin
    _, ld, sin, sout, _ = _pdt_new()
    LK.pdt_wrap_console(ld)
    pin = sin.filter[]
    pout = sout.filter[]
    c = pin.c
    @test LK.Sfilter_close(pin) == 0
    @test sin.functions == LK.Siofunctions && sin.filter === nothing
    @test sout.functions == LK.Sfilterfunctions
    @test c.input_handle == 0 && length(ld.GD.pdt_consoles) == 1
    @test LK.Sfilter_close(pin) == -1                       # no record for it now
    @test LK.Sfilter_close(pout) == 0
    # upstream restores user_input's functions on either side
    @test sin.functions == LK.Siofunctions
    @test sout.functions == LK.Sfilterfunctions
    @test isempty(ld.GD.pdt_consoles)
end

@testset "S13PDT: library(pdt_console) through use_module/1" begin
    gd, ld, _, _, iout = _pdt_new("xy\nrest\n"; booted=true)
    cd(mktempdir()) do
        write("pdt.pl", _PDT_PL)
        st, ball = LK.load_file!(gd, ld, "pdt.pl")
        @test st === :ok && ball === nothing
    end
    call(g) = collect(
        LK.query_answers(
            ld,
            LK.mk_expr(_PDT, _PDT[lk_sym(_PDT, Symbol(":")), lk_sym(_PDT, :user), g])
        )
    )
    @test length(call(lk_sym(_PDT, :t_install))) == 1
    _pdt_taken(iout)
    @test length(call(lk_sym(_PDT, :t_write))) == 1
    @test _pdt_taken(iout) == "a\e\eb\e\ecd\nd\n"          # swipl 10.1.20
    g = LK.mk_expr(_PDT, _PDT[lk_sym(_PDT, :t_char), lk_var(_PDT, UInt64(1))])
    answers = call(g)
    @test length(answers) == 1
    @test lk_value(LK.child(LK.child(answers[1], 3), 2)) == 120
    @test _pdt_taken(iout) == "\es"                         # swipl 10.1.20
end
