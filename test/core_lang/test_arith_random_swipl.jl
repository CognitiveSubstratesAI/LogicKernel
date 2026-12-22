# ORIGINAL: a differential of pl-arith.c's set_random/1, random_property/1 and the functions random/1 and random_float/0 (GMP's Mersenne twister) against swipl at the pin
# test/core_lang/test_arith_random_swipl.jl — AR1's rows, through a PROGRAM (the pattern of test/files/test_lb2b_swipl.jl):
# test_arith_random_swipl.pl holds the rows, each a predicate `tN(R)`; the kernel consults it and enumerates every solution of
# every tN/1, and its lines are compared with test_arith_random_swipl.out — swipl af9e2e7e's own output (11.1.0, the TAG1
# target; rows t132/t134/t138/t141 sit at the 2^56 edge, tagged at 10.1.20 and a big integer at the 8-bit mask). When `swipl` is on PATH the .out is checked against a live run as well, so it cannot go stale.
# UNTESTED on the kernel: written without a compile, the gate decides
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tls(x) = lk_sym(_TL, Symbol(x))

_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function enc(t::_TL, seen::Vector{UInt64}=UInt64[])::String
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


const _AP_PL = joinpath(@__DIR__, "test_arith_random_swipl.pl")
const _AP_OUT = joinpath(@__DIR__, "test_arith_random_swipl.out")

# the rows' names, in the order of the program
_ap_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_AP_PL, String))])

# the solutions of the row `name`/1, as `enc` lines (a Julia exception, a refusal included, is not caught here)
function _ap_row(gd, ld, name::String)::Vector{String}
    proc = LK.isCurrentProcedure(sym_key(_tls(name)), 1, LK.MODULE_user(gd))
    if proc === nothing || !LK.isDefinedProcedure(gd, proc)
        return String["$name undefined"]
    end
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_TL, LK.fresh_var_keys!(1)), pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    try
        n = 0
        while (n += 1) <= 100
            rc = LK.PL_next_solution(gd, ld, qid)
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(
                    sols,
                    try
                        enc(mk_expr(_TL, _TL[_tls(name), lk_answers(ld, (a:a)...)...]))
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
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
    return String["$name" * join(" " .* sols)]
end

# the kernel's lines: `ok` (the program loaded), then each row's name and solutions
function kernel_lines(path::String, names::Vector{String})::Vector{String}
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * enc(ball::_TL)]
    for name in names
        append!(out, _ap_row(gd, ld, name))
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
        read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

@testset "AR1: set_random/1, random_property/1, random/1, random_float/0 == swipl's answers" begin
    names = _ap_names()
    expected = String.(readlines(_AP_OUT))
    # not a vacuous agreement: the .out has a line per row, and the rows' own evidence is in it
    @test length(names) >= 140
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    @test count(l -> occursin(_codes("type_error"), l), expected) >= 25
    @test count(l -> occursin(_codes("instantiation_error"), l), expected) >= 3
    @test count(l -> occursin(_codes("not_less_than_one"), l), expected) >= 3
    @test any(
        l -> occursin(_codes("domain_error") * "/2(a" * _codes("random_option"), l),
        expected
    )
    cons = "c" * _codes("[|]") * "/2("                                  # a list cell, as `enc` writes it
    @test any(l -> occursin("i315,$(cons)i206,$(cons)i978,nil))", l), expected)  # seed(1), random(1000): the twister's stream
    @test any(l -> occursin("i19975", l), expected)                      # the state's msb after a seed
    @test count(l -> occursin("a" * _codes("same"), l), expected) >= 4   # the state round-trips

    kl = kernel_lines(_AP_PL, names)
    @test length(kl) == length(expected)
    for i in eachindex(expected)
        @test (i, kl[i]) == (i, expected[i])
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "AR1 DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        sw = swipl_lines(_AP_PL, names)
        # TAG1G (audit D-1501 item 2; guard comes out in the pin-move step): t132, t134, t138 and t141 use integers between the
        # two tagged edges. The .out holds af9e2e7e's answers (+-2^55, a big integer there); swipl 10.1.20 (+-2^56) draws other
        # numbers for t132/t134 and answers `type_error(state, 72057594037927935)` / `type_error(state, -72057594037927936)` for
        # t138/t141. The four rows are left out of both sides while the live range is not the branch's; every other is compared.
        edge = ("t132", "t134", "t138", "t141")
        if lk_range_edge_skip(
            @__FILE__, "t132, t134, t138 and t141: integers between 2^55 and 2^56"
        )
            @test length(lk_range_edge_drop_rows(expected, edge)) == length(expected) - 4
            @test lk_range_edge_drop_rows(sw, edge) ==
                lk_range_edge_drop_rows(expected, edge)
        else
            @test sw == expected                                   # the .out is swipl's, still
        end
    end
end

# white box: GMP's generator pieces against numbers the pin's swipl answers (set_random(seed(1)), random_property(state(S)))
@testset "AR1: the twister's pieces" begin
    mt = UInt32[]
    LK._mt_randseed!(mt, big(1))
    @test length(mt) == 625 && mt[625] == 128                            # mti = WARM_UP % N
    s = LK._mt_get_state(mt)
    @test s % 1000 == 770 && ndigits(s; base=2) - 1 == 19975             # swipl: S mod 1000 = 770, msb(S) = 19975
    @test [LK._mt_randget!(mt, 10) % 1000 for _ in 1:2] isa Vector{BigInt}
    mt = UInt32[]
    LK._mt_randseed!(mt, big(1))
    @test LK._mt_getnext!(mt) isa UInt32 && mt[625] == 129
    # a state written and read back is the same integer
    mt2 = copy(mt)
    @test LK._mt_set_state!(mt2, LK._mt_get_state(mt)) && mt2 == mt
    @test !LK._mt_set_state!(mt2, big(2)^20100)                          # more than 313 limbs
    @test LK._ulong_seed(Int64(-1)) == big(2)^64 - 1
end
