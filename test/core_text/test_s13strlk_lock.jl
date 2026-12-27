# ORIGINAL: a test of this kernel's own, no swipl-devel counterpart.
# The lock count of the current and user streams (pl-file.c getOutputStream, getInputStream, setupOutputRedirect; pl-fmt.c
# format_impl): write/1, print/2, format/2,3 and reads to and from the current streams and `user` give every lock back,
# on success and on an error; a byte an unbuffered stream cannot write is an error at once (pl-stream.c S__flushbufc).
# TERM TYPES PER CHUNK: REFERENCE — the lock is the stream layer's, over no term; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# The outcomes are those of swipl 10.1.20 on the same goals, its input `foo. bar. a b. xyz`: each succeeds, the error rows
# with the error named. swipl cannot show a lock count: "0 afterwards" is read off pl-file.c (each exit releases).
const _SL_PROGRAM = raw"""
portray(boom) :- throw(oops).
w_cur :- write(a).
p_user :- print(user, b).
f_cur :- format('~w', [c]).
f_user :- format(user, '~w', [d]).
r_user :- read(user, X), X == foo.
r_cur :- read(X), X == bar.
e_read :- catch(read(user, _), error(syntax_error(operator_expected), _), true).
g_user :- get_char(user, _).
e_print_cur :- catch(print(boom), oops, true).
e_print_user :- catch(print(user, boom), oops, true).
e_format_cur :- catch(format('~w~w', [a]), error(format('not enough arguments'), _), true).
e_format_user :- catch(format(user, '~w~w', [a]), error(format('not enough arguments'), _), true).
e_put_byte :- catch(put_byte(user, 1), error(permission_error(output, text_stream, user), _), true).
e_peek_byte :- catch(peek_byte(user, _), error(permission_error(input, text_stream, user), _), true).
"""

"Whether `name` of module user succeeds once."
function _sl_holds(gd, ld, name::String)::Bool
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_SL, Symbol(name))), 0, LK.MODULE_user(gd))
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

"The lock counts of the user and the current streams: input, output, error, current input, current output."
function _sl_locks(ld)::Vector{Int}
    slots = (
        LK.SNO_USER_INPUT, LK.SNO_USER_OUTPUT, LK.SNO_USER_ERROR, LK.SNO_CURRENT_INPUT,
        LK.SNO_CURRENT_OUTPUT
    )
    return Int[(ld.IO_streams[i + 1]::LK.IOSTREAM).locks for i in slots]
end

"An engine with the program loaded, its user input and output buffers; the output buffer."
function _sl_engine()
    f = joinpath(mktempdir(), "strlk.pl")
    write(f, _SL_PROGRAM)
    gd = LK.PL_global_data{_SL}()
    ld = LK.PL_local_data{_SL}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    out = IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer("foo. bar. a b. xyz"))
    LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, out)
    return gd, ld, out
end

const _SL_FREE = [0, 0, 0, 0, 0]

@testset "the locks of the current and user streams" begin
    gd, ld, out = _sl_engine()
    @test _sl_locks(ld) == _SL_FREE
    @testset "$name" for name in ("w_cur", "p_user", "f_cur", "f_user")
        @test _sl_holds(gd, ld, name)
        @test _sl_locks(ld) == _SL_FREE
    end
    LK.Sflush(LK.Suser_output(ld)::LK.IOSTREAM)
    @test String(take!(out)) == "abcd"
    @testset "$name" for name in (
        "r_user", "r_cur", "e_read", "g_user", "e_print_cur", "e_print_user",
        "e_format_cur", "e_format_user", "e_put_byte", "e_peek_byte"
    )
        @test _sl_holds(gd, ld, name)
        @test _sl_locks(ld) == _SL_FREE
    end
end

# pl-file.c getOutputStream, getInputStream: the stream answered is locked once, also when it is a standard one.
@testset "the getters lock the stream they answer" begin
    _, ld, _ = _sl_engine()
    out = LK.getTextOutputStream(ld, 0)::LK.IOSTREAM
    @test out.locks == 1
    @test LK.streamStatus(ld, out)
    @test out.locks == 0
    in = LK.getTextInputStream(ld, 0)::LK.IOSTREAM
    @test in.locks == 1
    @test LK.streamStatus(ld, in)
    @test in.locks == 0
end

# /dev/full refuses every write: an unlocked unbuffered stream has no buffer, so the byte itself fails (pl-stream.c
# S__flushbufc); a locked one keeps the byte in its temporary buffer and fails at the release (Sunlock).
if ispath("/dev/full")
    @testset "an unbuffered stream on a full device" begin
        full, _ = LK.Sopen_file("/dev/full", "w")
        full.flags |= LK.SIO_NBUF
        @test LK.Sputc(Int('a'), full) == -1
        @test (full.flags & LK.SIO_FERR) != 0
        LK.Sclearerr(full)
        @test LK.Slock(full) == 0
        @test LK.Sputc(Int('a'), full) == Int('a')
        @test LK.Sunlock(full) == -1
        @test full.locks == 0
        LK.Sclose(full)
    end
end
