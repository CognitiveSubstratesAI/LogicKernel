# ORIGINAL: a differential of pl-bisim.c's predicates (term_factorized/3,4, term_minimal/2, '$term_canonical_form'/2, term_automaton/2,
# automaton_minimal/2,3) against swipl at the pin; test/core_lang/test_dwim_swipl.jl's harness
# test/core_lang/test_bisim_swipl.jl — through a PROGRAM: test_bisim_swipl.pl holds the rows, each a predicate `tN(R)`; the kernel
# consults it and enumerates every solution of every tN/1, and its lines are compared with test_bisim_swipl.out — swipl 11.1.0's
# own (the pin's), printed by the driver below. When `swipl` is on PATH the .out is checked against a live run as well.
# Rows t0-t17 are term_factorized/3,4 (cyclic terms, shared and equal subterms, '$VAR' left alone, both options and their errors),
# t18-t24 term_minimal/2, t25-t31 '$term_canonical_form'/2, t32-t45 term_automaton/2 both ways, t46-t60 automaton_minimal/2,3,
# t79-t93 attributed variables, special leaves, deep terms, options and culprits (S13DIVBISIM); t61-t71 the errors (instantiation, type, domain, existence of a state), t72-t73 the option defaults of term_factorized/4, t74 an arity-1 compound beside t63/t71's arity 0. t75-t76 a class only `refine` splits (a chain of differing depth; two cyclic terms equal until the b). t77-t78 the global stack term_factorized/3 keeps (the cells it reserves). UNTESTED when written: nothing compiled (lane F, pl-bisim).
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
        # a float as swipl's `format("f~w")` spells it (`1.0e+300`, `1.5NaN`), not as Julia does
        v isa AbstractFloat && return "f" * LogicKernel.format_float(Float64(v), 3, 'e')
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _BS_PL = joinpath(@__DIR__, "test_bisim_swipl.pl")
const _BS_OUT = joinpath(@__DIR__, "test_bisim_swipl.out")

# the rows' names, in the order of the program
_bs_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_BS_PL, String))])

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
_bs_count(lines, word) = sum(l -> length(findall(_codes(word), l)), lines; init=0)

@testset "BISIM: pl-bisim.c's predicates == swipl's answers (the .out), through a program" begin
    names = _bs_names()
    expected = String.(readlines(_BS_OUT))
    # not a vacuous agreement: the .out has a line per row, and the rows' own evidence is in it
    @test length(names) == 94 && names == ["t$i" for i in 0:93]
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    body = expected[2:end]
    for w in (
        "automaton",
        "map",
        "type_error",
        "existence_error",
        "domain_error",
        "instantiation_error",
        "same",
        "diff",
        "failed"
    )
        @test _bs_count(body, w) >= 1
    end
    @test _bs_count(body, "automaton") >= 20 && _bs_count(body, "=") >= 10

    kl = kernel_lines(_TL, _BS_PL, names)
    @test length(kl) == length(expected)
    for w in (
        "automaton",
        "map",
        "type_error",
        "existence_error",
        "domain_error",
        "instantiation_error",
        "same",
        "diff",
        "failed"
    )
        @test _bs_count(kl[2:min(end, length(expected))], w) == _bs_count(body, w)
    end
    for i in eachindex(kl)
        @test (i, kl[i]) == (i, expected[i])
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "BISIM DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        @test swipl_lines(_BS_PL, names) == expected                          # the .out is swipl's, still
    end
end

# i_metacall_clause (src/pl-wam.jl): a Julia exception out of the temporary clause's compiler is the one the caller sees.
# The injection is the key counter itself (`fresh_var_keys!` refuses when the process-wide counter is exhausted): set to
# its last value after the query is open, so the first variable key `compileGoalClause` asks for (an argvar of the
# goal `p(f(a))` under catch/3's `call/1`) raises the AssertionError, then restored. Before the unwinding of the frame
# being filled, `_abandon_query`'s `dropRecords!` assertion replaced it.
function metacall_compile_exception(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    path = joinpath(mktempdir(), "mc.pl")
    write(path, "t(R) :- catch((p(f(a)), true), _, R = caught).\np(_).\n")
    st, _ = LK.load_file!(gd, ld, path)
    st === :ok || return "load: $st"
    proc = LK.isCurrentProcedure(sym_key(_tls(T, "t")), 1, LK.MODULE_user(gd))
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(T, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    saved = Threads.atomic_xchg!(LK._KERNEL_VAR_COUNTER, typemax(UInt64))
    try
        return LK.PL_next_solution(gd, ld, qid)
    catch e
        return e
    finally
        Threads.atomic_xchg!(LK._KERNEL_VAR_COUNTER, saved)
    end
end

@testset "i_metacall_clause: a non-Prolog exception from the clause compiler surfaces as itself" begin
    e = metacall_compile_exception(_TL)
    @test e isa AssertionError
    @test e isa AssertionError && occursin("kernel variable keys exhausted", e.msg)
    @test !(e isa AssertionError && occursin("dropRecords!", e.msg))
    # the counter is restored: the kernel issues keys again
    @test LK.fresh_var_keys!(1) >= LK.KERNEL_VAR_BASE
end
