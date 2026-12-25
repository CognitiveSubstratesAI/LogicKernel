# ORIGINAL: a test of this kernel's own, no swipl-devel counterpart.
# The stream lock (pl-file.c getStream, tryGetStream, releaseStream): taken by the getters, released by every
# predicate on its way out, and held against a second task. A second task is enough: the mutex is per task.
# The goals are those swipl also succeeds on.
# TERM TYPES PER CHUNK: REFERENCE — the lock is the stream layer's, over no term; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LCK = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _LCK_PROGRAM = raw"""
l_01 :- tmp_file_stream(text, F, S), write(S, 'a. b.'), nl(S), format(S, "~w~n", [c]), close(S),
    open(F, read, R), read(R, a), peek_char(R, _), get_char(R, _), line_count(R, _),
    stream_property(R, position(_)), set_stream(R, alias(lck_in)), read_term(lck_in, b, []),
    \+ at_end_of_stream(R), close(R).
l_02 :- tmp_file_stream(text, F, S), put_char(S, x), put_code(S, 0'y), tab(S, 2),
    flush_output(S), set_stream(S, line_position(0)), close(S),
    open(F, read, R), tmp_file_stream(text, _, W), copy_stream_data(R, W), close(W), close(R).
l_03 :- write(user_output, ''), flush_output(user_error), flush_output.
l_04 :- current_output(S), current_input(I), stream_property(S, mode(_)), stream_property(I, mode(_)).
l_05 :- tmp_file_stream(binary, F, S), put_byte(S, 1), close(S),
    open(F, read, R, [type(binary)]), peek_byte(R, 1), get_byte(R, 1), get_byte(R, -1), close(R).
"""

const _LCK_NAMES = ["l_01", "l_02", "l_03", "l_04", "l_05"]

"Whether `name` of module user succeeds once."
function _lck_holds(gd, ld, name::String)::Bool
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_LCK, Symbol(name))), 0, LK.MODULE_user(gd))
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

_lck_held(gd, ld) = sum(
    s -> s === nothing ? 0 : s.locks,
    vcat(collect(gd.stream_table), collect(ld.IO_streams)); init=0
)

@testset "no predicate leaves a stream locked" begin
    f = joinpath(mktempdir(), "lck.pl")
    write(f, _LCK_PROGRAM)
    gd = LK.PL_global_data{_LCK}()
    ld = LK.PL_local_data{_LCK}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    @test _lck_held(gd, ld) == 0
    for name in _LCK_NAMES
        @test _lck_holds(gd, ld, name)
        @test (name, _lck_held(gd, ld)) == (name, 0)
    end
end

"A string output stream with a mutex."
_lck_stream()::LK.IOSTREAM = LK.Snew(nothing, LK.SIO_OUTPUT, LK.Sstringfunctions)

@testset "getStream and tryGetStream count a lock, releaseStream gives it back" begin
    s = _lck_stream()
    @test s.locks == 0
    @test LK.getStream(s) === s
    @test s.locks == 1
    @test LK.tryGetStream(s) === s                    # the mutex is recursive
    @test s.locks == 2
    @test LK.releaseStream(s)
    @test LK.releaseStream(s)
    @test s.locks == 0
    @test LK.PL_acquire_stream(s) === s
    @test s.locks == 1
    @test LK.releaseStream(s)
    @test LK.getStream(nothing) === nothing
    @test LK.tryGetStream(nothing) === nothing
end

@testset "a second task waits for the lock; tryGetStream does not" begin
    s = _lck_stream()
    @test LK.getStream(s) === s
    tried = @async LK.tryGetStream(s)
    @test fetch(tried) === nothing
    waiter = @async begin
        got = LK.getStream(s)
        got === nothing || LK.releaseStream(got)
        got !== nothing
    end
    yield()
    @test !istaskdone(waiter)
    @test LK.releaseStream(s)
    @test s.locks == 0
    s.locks == 0 && @test fetch(waiter)              # never wait on a lock that was not given back
end
