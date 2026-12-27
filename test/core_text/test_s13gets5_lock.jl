# ORIGINAL: a test of this kernel's own, no swipl-devel counterpart.
# PL_write_term (pl-write.c), with_tty_raw/1 and getSingleChar (pl-file.c) lock their stream and give the lock back on every path:
# success, failure, an exception inside, a stream in error, a closed stream, a stream the caller already holds.
# TERM TYPES PER CHUNK: REFERENCE — the lock is the stream layer's, over no term; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _G5 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# The with_tty_raw/1 goals are those swipl 10.1.20 answers the same way (ok, fail, caught x, ok).
const _G5_PROGRAM = raw"""
portray(boom) :- throw(oops).
w_ok :- with_tty_raw(true).
w_fail :- \+ with_tty_raw(fail).
w_throw :- catch(with_tty_raw(throw(x)), x, true).
w_nested :- with_tty_raw(with_tty_raw(true)).
"""

"Whether `name` of module user succeeds once."
function _g5_holds(gd, ld, name::String)::Bool
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_G5, Symbol(name))), 0, LK.MODULE_user(gd))
    @assert proc !== nothing "no predicate $name/0"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
end

function _g5_engine()
    f = joinpath(mktempdir(), "g5.pl")
    write(f, _G5_PROGRAM)
    gd = LK.PL_global_data{_G5}()
    ld = LK.PL_local_data{_G5}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    return gd, ld
end

"An output stream with a mutex."
_g5_stream()::LK.IOSTREAM = LK.Sopen_string(Vector{UInt8}(undef, 256), 256, "w")

"PL_write_term of atom `name` to `s` with `flags`, in a foreign frame; a raised exception is cleared."
function _g5_write(gd, ld, s::LK.IOSTREAM, name::Symbol, flags::Int)::Tuple{Bool, Bool}
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    @assert LK.PL_put_atom(ld, t, LK.mk_sym(_G5, name))
    rc = LK.PL_write_term(gd, ld, s, t, 1200, flags)
    raised = LK.PL_exception(ld, 0) != 0
    raised && LK.PL_clear_exception(ld)
    LK.PL_close_foreign_frame(ld, fid)
    return rc, raised
end

@testset "PL_write_term leaves the lock count as it was (pl-write.c)" begin
    gd, ld = _g5_engine()
    @testset "success, with and without a newline" begin
        s = _g5_stream()
        @test _g5_write(gd, ld, s, :a, 0) == (true, false)
        @test s.locks == 0
        @test _g5_write(gd, ld, s, :a, LK.PL_WRT_NEWLINE) == (true, false)
        @test s.locks == 0
    end
    @testset "an exception from portray/1 inside the write" begin
        s = _g5_stream()
        @test _g5_write(gd, ld, s, :boom, LK.PL_WRT_PORTRAY) == (false, true)
        @test s.locks == 0
    end
    @testset "a stream in error" begin
        s = _g5_stream()
        LK.Sseterr(s, LK.SIO_FERR, "g5")
        @test _g5_write(gd, ld, s, :a, 0)[1] == false
        @test s.locks == 0
    end
    @testset "a closed stream" begin
        s = _g5_stream()
        # S__removebuf drops the buffer before Sclose_string looks for room for its 0 byte (pl-stream.c): ENOSPC
        @test LK.Sclose(s) == -1 && s.magic == LK.SIO_CMAGIC
        @test _g5_write(gd, ld, s, :a, 0) == (false, false)
        @test s.locks == 0
    end
    @testset "a stream the caller holds stays held" begin
        s = _g5_stream()
        @test LK.getStream(s) === s
        @test _g5_write(gd, ld, s, :a, 0) == (true, false)
        @test s.locks == 1
        @test _g5_write(gd, ld, s, :boom, LK.PL_WRT_PORTRAY) == (false, true)
        @test s.locks == 1
        @test LK.releaseStream(s)
    end
end

@testset "with_tty_raw/1 leaves user_input's lock count as it was (pl-file.c)" begin
    gd, ld = _g5_engine()
    ui = LK.Suser_input(ld)
    for name in ["w_ok", "w_fail", "w_throw", "w_nested"]
        @test _g5_holds(gd, ld, name)
        @test (name, ui.locks) == (name, 0)
    end
    @test LK.getStream(ui) === ui
    for name in ["w_ok", "w_fail", "w_throw", "w_nested"]
        @test _g5_holds(gd, ld, name)
        @test (name, ui.locks) == (name, 1)
    end
    @test LK.releaseStream(ui)
end

@testset "getSingleChar holds the lock while it reads and gives it back (pl-file.c:1955, :1982)" begin
    gd = LK.PL_global_data{_G5}()
    ld = LK.PL_local_data{_G5}(gd)
    ld.GD = gd
    s = LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer("a\nb\n"))
    r0 = s.references[]
    @test LK.getSingleChar(ld, s, false) == Int('a')
    @test s.locks == 0 && s.references[] == r0
end
