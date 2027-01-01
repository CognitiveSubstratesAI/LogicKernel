# ORIGINAL: a differential of the reload of a source file consulted twice (pl-srcfile.c endReconsult, delete_old_predicates,
# delete_pending_clauses, fix_module; pl-proc.c reconsultFinalizePredicate) against swipl at the pin; the harness of
# test/core_lang/test_bisim_swipl.jl
# test/files/test_reload_swipl.jl — through a PROGRAM: test_reload_swipl.pl holds the rows, each a predicate `tN(R)` that loads a
# source twice under one file name (the versions of tests/unprotected/reload/*.pl at the pin) and answers what is true after it;
# the kernel consults the program and enumerates every solution of every tN/1, and its lines are compared with test_reload_swipl.out,
# swipl's own, printed by the driver below. When `swipl` is on PATH the .out is checked against a live run as well.
# Rows t0-t4 clause add/delete/replace, t5 the same text twice, t6-t7 predicates added and deleted, t8-t11 attributes (public,
# dynamic remains, det), t12-t13 meta predicates, t14 exports, t15 a long dynamic predicate, t16 the file stays one file, t17 a deleted predicate's meta
# declaration, t18 a clause added at run time stays, t19 the file's clause count,
# t20 the deleted predicate defined again (t17-t20 asked of swipl 11.1.0 af9e2e7e).
# UNTESTED when written: nothing was run (edit-only step PORT-D1).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tls(::Type{T}, x) where {T} = lk_sym(T, Symbol(x))

_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function enc(t::T, seen::Vector{UInt64}=UInt64[])::String where {T}
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _RL_PL = joinpath(@__DIR__, "test_reload_swipl.pl")
const _RL_OUT = joinpath(@__DIR__, "test_reload_swipl.out")

# the rows' names, in the order of the program
_rl_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_RL_PL, String))])

# the kernel's lines: `ok` (the program loaded), then each row's name and solutions
function kernel_lines(
    ::Type{T}, path::String, names::Vector{String}
)::Vector{String} where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * enc(ball::T)]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_tls(T, name)), 1, LK.MODULE_user(gd))
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        sols = String[]
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        pvm = LK.PutVarMap()
        LK.putSlotValue!(ld, a + 1, mk_var(T, LK.fresh_var_keys!(1)), pvm)
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        n = 0
        notported = false
        while (n += 1) <= 100
            rc = try
                LK.PL_next_solution(gd, ld, qid)
            catch e
                e isa LK.NotPortedError || rethrow()
                notported = true
                break
            end
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(
                    sols,
                    try
                        enc(mk_expr(T, T[_tls(T, name), lk_answers(ld, (a:a)...)...]))
                    catch e
                        "export-error " * first(sprint(showerror, e), 80)
                    end
                )
                rc == LK.PL_S_LAST && break
            elseif rc == LK.PL_S_EXCEPTION
                push!(sols, "exception")
                break
            else
                break
            end
        end
        if notported
            push!(out, "$name notported")    # the run's ld is thrown away: the query stays open
            return out
        end
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
        push!(out, "$name" * join(" " .* sols))
    end
    return out
end

# the driver swipl runs to print its lines (the .out is its output)
const DRIVER = raw"""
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
    catch(findnsols(100, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
fz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)).
"""
function swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

# ONE extractor for both sides: how many times a line holds an atom (as `enc` writes it)
_rl_count(lines, word) = sum(l -> length(findall(_codes(word), l)), lines; init=0)

@testset "RELOAD: a file consulted twice == swipl's answers (the .out), through a program" begin
    names = _rl_names()
    expected = String.(readlines(_RL_OUT))
    # not a vacuous agreement: the .out has a line per row, and the rows' own evidence is in it
    @test length(names) == 21 && names == ["t$i" for i in 0:20]
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    body = expected[2:end]
    for w in ("yes", "no", "existence_error", "p1", "x")
        @test _rl_count(body, w) >= 1
    end

    kl = kernel_lines(_TL, _RL_PL, names)
    @test length(kl) == length(expected)
    for w in ("yes", "no", "existence_error", "p1", "x")
        @test _rl_count(kl[2:min(end, length(expected))], w) == _rl_count(body, w)
    end
    for i in eachindex(kl)
        @test (i, kl[i]) == (i, expected[i])
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "RELOAD DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        @test swipl_lines(_RL_PL, names) == expected                          # the .out is swipl's, still
    end
end

# pl-srcfile.c:1718-1719 (af9e2e7e) endReconsult: `if ( --LD->reload.nesting == 0 ) LD->reload.generation = GEN_INVALID;`
# White box: the two loads of `again.pl` run in a directive of a loaded program; after it the thread reloads nothing.
@testset "RELOAD: after the outermost reload the thread's reload generation is GEN_INVALID (pl-srcfile.c)" begin
    mktempdir() do d
        f = joinpath(d, "outer.pl")
        write(
            f,
            """
            again(S) :- setup_call_cleanup(open_string(S, In), load_files('again.pl', [stream(In)]), close(In)).
            :- again("p(1).\\n"), again("p(2).\\n"), findall(X, p(X), [2]), assertz(reloaded).
            """
        )
        gd = LK.PL_global_data{_TL}()
        ld = LK.PL_local_data{_TL}(gd)
        st, _ = LK.load_file!(gd, ld, f)
        @test st === :ok
        proc = LK.isCurrentProcedure(sym_key(_tls(_TL, "reloaded")), 0, LK.MODULE_user(gd))
        @test proc !== nothing && LK.isDefinedProcedure(gd, proc)    # the reload ran and answered [2]
        @test ld.reload_nesting == 0
        @test ld.reload_generation == LK.GEN_INVALID
    end
end
