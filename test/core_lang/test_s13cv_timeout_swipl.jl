# ORIGINAL: S13CV's gate for the stream read/write timeout (pl-stream.c S__wait, pl-file.c set_stream/2 timeout(T), stream_property
# timeout(T), reportStreamError's timeout_error), against swipl. No swipl-devel counterpart as a file.
# Each case is a clause `k_<id> :- ...` that succeeds exactly when the answers are the ones `swipl -f none -F none` gave
# (swipl 10.1.x, 2026-12-22); with `swipl` on PATH the same program is run there too. A pipe's child sleeps before it
# writes, so the timed read has no data; the later read sets `infinite` and blocks until the data is there.
# The rows Sset_filter and Sopen_buffer are white-box, hand-written from pl-stream.c at 18168e629eab (no predicate shows them).
# TERM TYPES PER CHUNK: REFERENCE — the stream layer (src/os/pl-stream.jl, src/os/pl-file.jl) over the term layer; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _CV = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _CV_PROGRAM = raw"""
slow(Cmd, S) :- open(pipe(Cmd), read, S, [bom(false)]).
late(S) :- slow('sleep 2; echo "a. b."', S).
short(S) :- set_stream(S, timeout(0.1)).
long(S) :- set_stream(S, timeout(infinite)).
times_out(S, G) :- catch((G, fail), error(timeout_error(read, S2), _), true), S2 == S.
tp(S, P) :- stream_property(S, timeout(P)), !.

k_01 :- slow('echo hi', S), tp(S, P), P == infinite, close(S).
k_02 :- slow('echo hi', S),
    set_stream(S, timeout(2)), tp(S, A), A == 2.0,
    set_stream(S, timeout(-3)), tp(S, B), B == 0.0,
    set_stream(S, timeout(0.0015)), tp(S, C), C == 0.001,
    set_stream(S, timeout(1.0e300)), tp(S, D), D == 0.0,
    set_stream(S, timeout(infinite)), tp(S, E), E == infinite,
    close(S).
k_03 :- slow('echo hi', S),
    catch(set_stream(S, timeout(abc)), error(E1, _), true), E1 == type_error(float, abc),
    catch(set_stream(S, timeout(_)), error(E2, _), true), E2 == instantiation_error,
    close(S).
k_04 :- late(S), short(S),
    catch(read(S, _), error(timeout_error(read, S2), context(system:read/2, _)), true),
    S2 == S,
    long(S), read(S, A), A == a, read(S, B), B == b, close(S).
k_05 :- late(S), short(S),
    times_out(S, get_code(S, _)), times_out(S, get_code(S, _)),
    long(S), get_code(S, C), C == 0'a, close(S).
k_06 :- late(S), short(S),
    times_out(S, peek_code(S, _)), times_out(S, read_term(S, _, [])),
    times_out(S, at_end_of_stream(S)), times_out(S, read_string(S, _, _)),
    long(S), peek_code(S, C), C == 0'a, close(S).
k_07 :- open(pipe('sleep 2; echo ab'), read, S, [type(binary)]), short(S),
    times_out(S, get_byte(S, _)), long(S), get_byte(S, C), C == 97, close(S).
k_08 :- open(pipe('sleep 2; echo ab'), read, S, [bom(false), alias(s13cv_in)]), short(S),
    catch(get_code(s13cv_in, _), error(E, _), true),
    E == timeout_error(read, s13cv_in), close(S).
k_09 :- slow('echo ab; sleep 2; echo cd', S), set_stream(S, timeout(0.5)),
    times_out(S, read_string(S, _, _)),
    long(S), read_string(S, N, X), N == 3, X == "cd\n", close(S).
k_10 :- slow('echo ab', S), set_stream(S, timeout(5)),
    get_code(S, A), get_code(S, B), get_code(S, C), get_code(S, D),
    [A, B, C, D] == [97, 98, 10, -1], close(S).
k_11 :- slow('sleep 1; echo ab', S), short(S), long(S), get_code(S, C), C == 97, close(S).
k_12 :- open_string("ab", S), set_stream(S, timeout(1)), tp(S, P), P == 1.0,
    catch(read_string(S, _, _), error(E, context(system:read_string/3, M)), true),
    E = io_error(read, S2), S2 == S, M == 'not a socket', close(S).
k_13 :- open(pipe('sleep 3'), write, S), short(S), tp(S, P), P == 0.1,
    catch((between(1, 100000, _), format(S, 'xxxxxxxxxxxxxxxxxxxx~n', []), fail ; true),
          error(timeout_error(write, S2), _), true),
    S2 == S, catch(close(S, [force(true)]), _, true).
k_14(F) :- open(F, read, S), set_stream(S, timeout(0)), tp(S, P), P == 0.0,
    read(S, X), X == q, close(S).
% read_pending_codes/3 takes what the buffer holds (no SIO_RP_BLOCK): an empty buffer gives `[]`-`[]`, no timeout
k_15 :- late(S), short(S), read_pending_codes(S, C, T), C == [], T == [], close(S).
"""

const _CV_NAMES = ["k_" * lpad(i, 2, '0') for i in [1:13; 15]]

"The program in `dir` with the data file's path for k_14; its path and the data file's."
function _cv_file(dir::String)::Tuple{String, String}
    data = joinpath(dir, "q.pl")
    write(data, "q.\n")
    f = joinpath(dir, "s13cv.pl")
    write(f, _CV_PROGRAM)
    return f, data
end

"Whether `name(args...)` of module user succeeds once."
function _cv_holds(gd, ld, name::String, args::Vector{_CV})::Bool
    proc = LK.isCurrentProcedure(
        sym_key(lk_sym(_CV, Symbol(name))), length(args), LK.MODULE_user(gd)
    )
    @assert proc !== nothing "no predicate $name/$(length(args))"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, max(length(args), 1))
    pvm = LK.PutVarMap()
    for (i, x) in enumerate(args)
        LK.putSlotValue!(ld, a + i, x, pvm)
    end
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
end

@testset "stream timeouts as swipl's (k_01-k_15)" begin
    f, data = _cv_file(mktempdir())
    gd = LK.PL_global_data{_CV}()
    ld = LK.PL_local_data{_CV}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    for name in _CV_NAMES
        ok = _cv_holds(gd, ld, name, _CV[])
        ok || println(stderr, "  fails: ", name)
        @test ok
    end
    @test _cv_holds(gd, ld, "k_14", _CV[lk_sym(_CV, Symbol(data))])
end

@testset "the same cases hold in swipl (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    @test length(_CV_NAMES) == 14
    if swipl === nothing
        @info "S13CV LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        dir = mktempdir()
        f, data = _cv_file(dir)
        goal =
            "forall(member(G, [" * join(_CV_NAMES, ",") * ", k_14('" * data *
            "')]), (catch(G, _, fail) -> true ; writeq(G), nl)), writeq(done), nl, halt"
        out = read(
            pipeline(`swipl -q -f none -F none -g $goal $f`; stdin=devnull, stderr=devnull),
            String
        )
        @test out == "done\n"
    end
end

@testset "Sset_filter copies the parent's timeout (pl-stream.c:3313); a buffer stream does not wait" begin
    b = UInt8[0x61]
    parent = LK.Sopen_string(b, length(b), "r")
    filter = LK.Sopen_string(b, length(b), "r")
    @test LK.Sset_timeout(parent, 250) == 0
    @test filter.timeout == -1
    @test LK.Sset_filter(parent, filter) == 0
    @test filter.timeout == 250
    s = LK.Sopen_buffer(Vector{UInt8}(undef, 16), 16)
    @test s.timeout == 0
    @test LK.S__wait(s) == 0
    @test LK.Sferror(s) == 0
end

@testset "S__wait: a stream with no descriptor is refused as not a socket" begin
    b = UInt8[0x61]
    s = LK.Sopen_string(b, length(b), "r")
    @test LK.S__wait(s) == -1
    @test LK.Sferror(s) != 0
    @test s.message == "not a socket"
end
