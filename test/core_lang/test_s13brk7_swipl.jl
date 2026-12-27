# ORIGINAL: LK-ONLY - S13BRK7: break-points the run loop stops at (pl-vmi.c D_BREAK, pl-comp.c setBreak and unify_vmi), pin 18168e62.
# test/core_lang/test_s13brk7_swipl.pl is the program (hooks and cases t_<id>(R)); test_s13brk7_swipl.out is swipl 10.1.20's output of
# the driver below on it (`swipl -q -f none -F none`, stdin closed, a time limit). Each row sets one break-point, runs a goal with an
# answer of prolog:break_hook/7 (continue, call(G), an exception, a failing hook), and answers res(Offset, Solutions, Hooks).
# Left out: an invalid hook action (swipl starts its interactive tracer), a hook that throws inside optimised arithmetic, and an
# inlined unification with the flag vmi_builtin true.
# The kill rows are `@test`s INSIDE testsets.
# TERM TYPES PER CHUNK: ALL — the break-point arm rides the term layer: src/pl-wam.jl, src/pl-comp.jl

using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _B = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _BK_PL = joinpath(@__DIR__, "test_s13brk7_swipl.pl")
const _BK_OUT = String.(
    split(chomp(read(joinpath(@__DIR__, "test_s13brk7_swipl.out"), String)), '\n')
)
const _BK_NAMES = String[
    m.captures[1] for m in eachmatch(r"^(t_\w+)\(R\)"m, read(_BK_PL, String))
]

_bk_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
"A term as the driver's `enc/1` writes it: `V<i>` by first occurrence, atoms and functors by their codes."
function _bk_enc(t::_B, seen::Vector{UInt64}=UInt64[])::String
    k = LK.kind(t)
    if k === LK.VAR
        i = findfirst(==(LK.var_key(t)), seen)
        if i === nothing
            push!(seen, LK.var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === LK.SYM
        return LK.is_nil(t) ? "nil" : "a" * _bk_codes(LK.sym_text(t))
    elseif k === LK.GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _bk_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = LK.child(t, 1)
    return (LK.is_nil(h) ? "c[]" : "c" * _bk_codes(LK.sym_text(h))) *
           "/$(LK.nchildren(t) - 1)(" *
           join([_bk_enc(LK.child(t, i), seen) for i in 2:LK.nchildren(t)], ",") * ")"
end

const _BK_DRIVER = raw"""
enc(T) :- enc(T, [], _).
enc(V, S0, S) :- var(V), !, ( vidx(S0, V, 0, I) -> S = S0 ; length(S0, I), append(S0, [V], S) ), format("V~w", [I]).
enc(T, S, S) :- T == [], !, write(nil).
enc(T, S, S) :- atom(T), !, atom_codes(T, Cs), format("a~w", [Cs]).
enc(T, S, S) :- string(T), !, string_codes(T, Cs), format("s~w", [Cs]).
enc(T, S, S) :- integer(T), !, format("i~w", [T]).
enc(T, S, S) :- rational(T, N, D), !, format("q~wr~w", [N, D]).
enc(T, S, S) :- float(T), !, format("f~w", [T]).
enc(T, S0, S) :- compound_name_arity(T, N, A),
    ( N == [] -> write('c[]') ; atom_codes(N, Cs), format("c~w", [Cs]) ),
    format("/~w(", [A]), encargs(1, A, T, S0, S), write(')').
encargs(I, A, _, S, S) :- I > A, !.
encargs(I, A, T, S0, S) :- arg(I, T, X), enc(X, S0, S1), ( I < A -> write(',') ; true ),
    I1 is I+1, encargs(I1, A, T, S1, S).
vidx([X|_], V, I, I) :- X == V, !.
vidx([_|Xs], V, I0, I) :- I1 is I0+1, vidx(Xs, V, I1, I).
fz_pred(N) :-
    format("~w", [N]), functor(G, N, 1),
    catch(findnsols(50, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
fz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)).
"""


function _bk_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _BK_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(
            pipeline(addenv(`swipl -q $f`, "LC_ALL" => "C"); stdin=devnull, stderr=devnull),
            String
        )
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

"A fresh kernel with the file consulted: `(gd, ld, first line of the driver's output)`."
function _bk_load(path::String)
    gd = LK.PL_global_data{_B}()
    ld = LK.PL_local_data{_B}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    return gd, ld, (st === :ok ? "ok" : "exc " * _bk_enc(ball::_B))
end

"The driver's line for `pred/1` (every answer, at most 50)."
function _bk_ask(gd, ld, pred::String)::String
    proc = LK.isCurrentProcedure(
        LK.sym_key(LK.mk_sym(_B, Symbol(pred))), 1, LK.MODULE_user(gd)
    )
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "$pred undefined"
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, LK.mk_var(_B, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    n = 0
    while (n += 1) <= 50
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            push!(
                sols,
                _bk_enc(
                    LK.mk_expr(
                        _B, _B[LK.mk_sym(_B, Symbol(pred)), lk_answers(ld, (a:a)...)...]
                    )
                )
            )
            rc == LK.PL_S_LAST && break
        elseif rc == LK.PL_S_EXCEPTION
            push!(sols, "exception")
            break
        else
            break
        end
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return pred * join(" " .* sols)
end

"The clause of `p1/1` of a fresh load, the database and the local data."
function _bk_p1()
    gd, ld, st = _bk_load(_BK_PL)
    proc = LK.isCurrentProcedure(LK.sym_key(LK.mk_sym(_B, :p1)), 1, LK.MODULE_user(gd))
    return gd, ld, st, proc.definition.impl_clauses.first_clause.clause
end

"The bytes `saveWicClause` writes for `cl`."
function _bk_saved(ld, cl)::Vector{UInt8}
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    st = LK.wic_state{_B}()
    st.wicFd = w
    LK.initXR(st)
    LK.saveWicClause(ld, st, cl)
    LK.Sclose(w)
    return bufp[][1:sizep[]]
end

@testset "S13BRK7 c01: the rows are swipl's" begin
    gd, ld, st = _bk_load(_BK_PL)
    kl = [st; [_bk_ask(gd, ld, n) for n in _BK_NAMES]]
    @test length(kl) == length(_BK_OUT) == length(_BK_NAMES) + 1
    for (k, p) in zip(kl, _BK_OUT)
        k == p || println(stderr, "  ours  ", k, "\n  pinned ", p)
        @test k == p
    end
end

@testset "S13BRK7 c02: setBreak writes D_BREAK, a second one answers BRK_EXISTS, clearBreak puts the word back" begin
    gd, ld, st, cl = _bk_p1()
    codes0 = copy(cl.codes)
    @test st == "ok" && codes0[3] == LK.I_CALL
    @test LK.setBreak(gd, ld, cl, 2) == LK.BRK_SET
    @test cl.codes[3] == LK.D_BREAK && count(cl.codes .!= codes0) == 1
    @test LK.setBreak(gd, ld, cl, 2) == LK.BRK_EXISTS
    @test length(gd.comp_breakpoints) == 1
    @test LK.clearBreak(gd, ld, cl, 2)
    @test cl.codes == codes0
end

@testset "S13BRK7 c03: a saved clause holds no break word (pl-qlf.c saveWicClause, DIVERGES)" begin
    gd, ld, _, cl = _bk_p1()
    plain = _bk_saved(ld, cl)
    @test !isempty(plain)
    @test LK.setBreak(gd, ld, cl, 2) == LK.BRK_SET
    @test cl.codes[3] == LK.D_BREAK
    @test _bk_saved(ld, cl) == plain            # swipl writes the number of D_BREAK here
    @test LK.clearBreak(gd, ld, cl, 2)
end

@testset "S13BRK7 c04: the pins are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "S13BRK7 LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
        # without swipl the pins are all there is: the load line `ok`, then one line per case, in order
        @test _BK_OUT[1] == "ok"
        @test [first(split(l, " ")) for l in _BK_OUT[2:end]] == _BK_NAMES
    else
        @test _bk_swipl_lines(_BK_PL, _BK_NAMES) == _BK_OUT
    end
end
