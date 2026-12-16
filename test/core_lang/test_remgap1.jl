# ORIGINAL: a differential of pl-arith.c's comparison built-ins and function macros, and pl-comp.c's variable records and put_functor, against swipl at the pin
# test/core_lang/test_remgap1.jl — REMGAP1's rows, through a PROGRAM (the pattern of test/core_lang/test_arith_preds_swipl.jl):
# test_remgap1.pl holds the rows, each a predicate `tN(R)`; the kernel consults it and enumerates every solution of every tN/1, and
# its lines are compared with test_remgap1.out — the pin's own swipl (10.1.20, 18168e62). When `swipl` is on PATH the .out is
# checked against a live run as well, so it cannot go stale. The rows: `<`, `>`, `=<`, `>=`, `=\=`, `=:=` (compareNumbers),
# the members of UNAIRY_FLOAT_FUNCTION, BINAIRY_FLOAT_FUNCTION and BINAIRY_INT_FUNCTION, and the clauses the compiler gives
# slots to (getVarDef, resetVarDefs, freeVarDefs, resetVars) and the decompiler rebuilds (put_functor).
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
        # the kernel's own float writer (write/1 and ~w: format_float(f, 3, 'e'), pl-write.c format_float) = the pin's
        # format("f~w"): Julia's string(::Float64) prints 1.7976931348623157e308 where swipl prints ...e+308 (HARNESS-DIFFERS)
        v isa AbstractFloat && return "f" * LK.format_float(Float64(v), 3, 'e')
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end


const _RG_PL = joinpath(@__DIR__, "test_remgap1.pl")
const _RG_OUT = joinpath(@__DIR__, "test_remgap1.out")

# the rows' names, in the order of the program
_rg_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_RG_PL, String))])

# the solutions of the row `name`/1, as `enc` lines (a Julia exception, a refusal included, is not caught here)
function _rg_row(gd, ld, name::String)::Vector{String}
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
        append!(out, _rg_row(gd, ld, name))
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

# a .out line is `<name>` (swipl answers nothing: t117, t118, t129) or `<name> <answers>`; the space keeps t1 from matching a t10 line
_rg_row_is(l::AbstractString, name::AbstractString) = l == name || startswith(l, name * " ")

@testset "REMGAP1: comparison predicates, function-macro members, clause slots and decompiled compounds == swipl's answers" begin
    names = _rg_names()
    expected = String.(readlines(_RG_OUT))
    # not a vacuous agreement: the .out has a line per row, and the rows' own evidence is in it
    @test length(names) == 325
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    @test count(l -> occursin(_codes("instantiation_error"), l), expected) >= 20
    @test count(l -> occursin(_codes("type_error"), l), expected) >= 36
    @test count(l -> occursin(_codes("float_overflow"), l), expected) >= 4
    @test any(l -> occursin(_codes("undefined"), l), expected)          # acosh(0)
    @test any(l -> occursin("i12347408566102543204075", l), expected)   # \/ on two big integers
    @test any(l -> occursin("V39", l), expected) && any(l -> occursin("V69", l), expected)  # 40 and 70 variables
    @test any(l -> occursin("i1570796", l), expected)                   # atan2(1, 0) to 6 digits
    @test count(l -> endswith(l, "(" * "a" * _codes("true") * ")"), expected) >= 50   # comparisons that hold
    @test count(l -> endswith(l, "(" * "a" * _codes("false") * ")"), expected) >= 60  # comparisons that do not

    kl = kernel_lines(_RG_PL, names)
    @test length(kl) == length(expected)
    for i in eachindex(expected)
        @test (i, kl[i]) == (i, expected[i])
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "REMGAP1 DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        sw = swipl_lines(_RG_PL, names)
        @test sw == expected                                       # the .out is swipl's, still
    end
end

# white box: pl-comp.c getVarDef (the record of a slot's variable as first met; VarDef has no address or saved: resetVars has
# nothing to restore)
@testset "REMGAP1: getVarDef makes a fresh record of the slot" begin
    a = LK.getVarDef(3)
    b = LK.getVarDef(3)
    @test a isa LK.VarDef
    @test a !== b                                                  # one record per variable, never shared
    @test (a.index, a.offset, a.times, a.flags, a.arg_pos, a.name) ==
        (3, -1, 1, UInt32(0), 0, nothing)
    @test LK.getVarDef(0).index == 0 && LK.getVarDef(40).index == 40   # no limit of 32 slots (upstream grows its array by doubling)
    a.times += 1
    @test b.times == 1 && LK.getVarDef(3).times == 1
end

# white box: pl-comp.c put_functor (the compound's functor word, then `arity` unbound cells at the top of the global stack)
@testset "REMGAP1: put_functor lays the compound out at the top of the global stack" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    nw = LK._atom_word!(ld, _tls("foo"))
    for arity in (1, 2, 3, 40)
        f = LK.lookupFunctorDef(ld.functors, nw, arity)
        top = ld.gTop
        p = LK.put_functor(ld, f)
        @test p == top + 1                                         # a = t = gTop (1-based: the cell above the top)
        @test ld.gstack[p] == f
        @test all(i -> ld.gstack[p + i] == 0, 1:arity)             # setVar() on every argument
        @test ld.gTop == p + arity                                 # gTop += 1 + arity
    end
    # the compound is the next one above the last
    f2 = LK.lookupFunctorDef(ld.functors, nw, 2)
    p1 = LK.put_functor(ld, f2)
    p2 = LK.put_functor(ld, f2)
    @test p2 == p1 + 3
end

# pl-comp.c make_atom_reachable and make_atoms_reachable sit in `#if SIZEOF_CODE < SIZEOF_WORD`: false when a code is a word
@testset "REMGAP1: a VM code is as wide as a word (the #if of make_atom(s)_reachable is false)" begin
    @test sizeof(LK.code) == sizeof(LK.word) == 8
    @test !(sizeof(LK.code) < sizeof(LK.word))
end
