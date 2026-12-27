# ORIGINAL: S13ED — the `ci_*` flags of the clause indexing (pl-index.c `ci_set_flag`/`ci_get_flag`/`initClauseIndexing`,
# src/os/pl-prologflag.jl) against swipl at the pin (18168e62): written, NOT run (edit-only step).
# test/db/test_ci_flags_swipl.jl — the answers and errors of set_prolog_flag/2 and current_prolog_flag/2 on the five flags, as a PROGRAM consulted by
# the kernel's loader with cases `t_<id>(R)` run IN ORDER in one database, each wrapped in `catch(Goal, error(E, _), R = raised(E))`.
#   * Every answer line is swipl's, PINNED; with `swipl` on PATH the live answers are compared with the pins too.
#   * The effect on index creation is LK-ONLY: the testset does not read `predicate_property(P, indexed(L))`: it reads the
#     clause list and states what swipl reports for the same program.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the flag table and the clause indexing, built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _CF = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_cfs(x) = lk_sym(_CF, Symbol(x))

_cf_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
"A term as the driver's `enc/1` writes it: `V<i>` by first occurrence, atoms and functors by their codes."
function _cf_enc(t::_CF, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _cf_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _cf_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _cf_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_cf_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

# the swipl side: the driver (consult, then every answer of each t_<id>/1, `enc`oded)
const _CF_DRIVER = raw"""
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
cz_pred(N) :-
    format("~w", [N]), functor(G, N, 1),
    catch(findnsols(50, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
cz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), cz_pred(N)).
"""
function _cf_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _CF_DRIVER * ":- initialization((cz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

# (id, goal), run IN ORDER in one database (a flag set by one case is read by the next)
const _CF_CASES = [
    ("cf01", raw"current_prolog_flag(ci_min_speedup, R)"),
    ("cf02", raw"current_prolog_flag(ci_max_var_fraction, R)"),
    ("cf03", raw"current_prolog_flag(ci_min_speedup_ratio, R)"),
    ("cf04", raw"current_prolog_flag(ci_max_lookahead, R)"),
    ("cf05", raw"current_prolog_flag(ci_min_clauses, R)"),
    (
        "cf06",
        raw"set_prolog_flag(ci_min_speedup, 2), current_prolog_flag(ci_min_speedup, R)"
    ),
    (
        "cf07",
        raw"set_prolog_flag(ci_min_speedup, -1.5), current_prolog_flag(ci_min_speedup, R)"
    ),
    (
        "cf08",
        raw"set_prolog_flag(ci_min_speedup, 1.0e300), current_prolog_flag(ci_min_speedup, V), V > 1.0e308, R = big"
    ),
    ("cf09", raw"set_prolog_flag(ci_min_speedup, abc)"),
    ("cf10", raw"""set_prolog_flag(ci_min_speedup, "1")"""),
    ("cf11", raw"set_prolog_flag(ci_min_speedup, _)"),
    (
        "cf12",
        raw"set_prolog_flag(ci_max_var_fraction, 0.25), current_prolog_flag(ci_max_var_fraction, R)"
    ),
    (
        "cf13",
        raw"X is 1 rdiv 3, set_prolog_flag(ci_max_var_fraction, X), current_prolog_flag(ci_max_var_fraction, R)"
    ),
    (
        "cf14",
        raw"set_prolog_flag(ci_min_speedup_ratio, 4), current_prolog_flag(ci_min_speedup_ratio, R)"
    ),
    ("cf15", raw"set_prolog_flag(ci_min_speedup_ratio, [])"),
    ("cf16", raw"set_prolog_flag(ci_max_lookahead, 1.0)"),
    (
        "cf17",
        raw"set_prolog_flag(ci_max_lookahead, -3), current_prolog_flag(ci_max_lookahead, R)"
    ),
    ("cf18", raw"set_prolog_flag(ci_max_lookahead, 3000000000)"),
    ("cf19", raw"set_prolog_flag(ci_max_lookahead, -3000000000)"),
    ("cf20", raw"set_prolog_flag(ci_max_lookahead, 100000000000000000000)"),
    ("cf21", raw"current_prolog_flag(ci_max_lookahead, R)"),
    (
        "cf22",
        raw"set_prolog_flag(ci_min_clauses, 2147483647), current_prolog_flag(ci_min_clauses, R)"
    ),
    ("cf23", raw"set_prolog_flag(ci_min_clauses, 2147483648)"),
    ("cf24", raw"set_prolog_flag(ci_min_clauses, abc)"),
    ("cf25", raw"set_prolog_flag(ci_min_clauses, _)"),
    ("cf26", raw"current_prolog_flag(ci_min_clauses, R)"),
    ("cf27", raw"\+ current_prolog_flag(ci_min_clauses, abc), R = ok")
]

# swipl's answers (the pin's swipl, the driver above over the cases)
const _CF_PINNED = [
    # PINS
    "ok",
    "t_cf01 c[116,95,99,102,48,49]/1(f1.5)",
    "t_cf02 c[116,95,99,102,48,50]/1(f0.10000000149011612)",
    "t_cf03 c[116,95,99,102,48,51]/1(f3.0)",
    "t_cf04 c[116,95,99,102,48,52]/1(i100)",
    "t_cf05 c[116,95,99,102,48,53]/1(i10)",
    "t_cf06 c[116,95,99,102,48,54]/1(f2.0)",
    "t_cf07 c[116,95,99,102,48,55]/1(f-1.5)",
    "t_cf08 c[116,95,99,102,48,56]/1(a[98,105,103])",
    "t_cf09 c[116,95,99,102,48,57]/1(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[102,108,111,97,116],a[97,98,99])))",
    "t_cf10 c[116,95,99,102,49,48]/1(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[102,108,111,97,116],s[49])))",
    "t_cf11 c[116,95,99,102,49,49]/1(c[114,97,105,115,101,100]/1(a[105,110,115,116,97,110,116,105,97,116,105,111,110,95,101,114,114,111,114]))",
    "t_cf12 c[116,95,99,102,49,50]/1(f0.25)",
    "t_cf13 c[116,95,99,102,49,51]/1(f0.3333333432674408)",
    "t_cf14 c[116,95,99,102,49,52]/1(f4.0)",
    "t_cf15 c[116,95,99,102,49,53]/1(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[102,108,111,97,116],nil)))",
    "t_cf16 c[116,95,99,102,49,54]/1(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[105,110,116,101,103,101,114],f1.0)))",
    "t_cf17 c[116,95,99,102,49,55]/1(i-3)",
    "t_cf18 c[116,95,99,102,49,56]/1(c[114,97,105,115,101,100]/1(c[114,101,112,114,101,115,101,110,116,97,116,105,111,110,95,101,114,114,111,114]/1(c[105,110,116]/1(i3000000000))))",
    "t_cf19 c[116,95,99,102,49,57]/1(c[114,97,105,115,101,100]/1(c[114,101,112,114,101,115,101,110,116,97,116,105,111,110,95,101,114,114,111,114]/1(c[105,110,116]/1(i-3000000000))))",
    "t_cf20 c[116,95,99,102,50,48]/1(c[114,97,105,115,101,100]/1(c[114,101,112,114,101,115,101,110,116,97,116,105,111,110,95,101,114,114,111,114]/1(c[105,110,116]/1(i100000000000000000000))))",
    "t_cf21 c[116,95,99,102,50,49]/1(i-3)",
    "t_cf22 c[116,95,99,102,50,50]/1(i2147483647)",
    "t_cf23 c[116,95,99,102,50,51]/1(c[114,97,105,115,101,100]/1(c[114,101,112,114,101,115,101,110,116,97,116,105,111,110,95,101,114,114,111,114]/1(c[105,110,116]/1(i2147483648))))",
    "t_cf24 c[116,95,99,102,50,52]/1(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[105,110,116,101,103,101,114],a[97,98,99])))",
    "t_cf25 c[116,95,99,102,50,53]/1(c[114,97,105,115,101,100]/1(a[105,110,115,116,97,110,116,105,97,116,105,111,110,95,101,114,114,111,114]))",
    "t_cf26 c[116,95,99,102,50,54]/1(i2147483647)",
    "t_cf27 c[116,95,99,102,50,55]/1(a[111,107])"
    # PINS-END
]

"The program and cases as one file; the case predicates' names."
function _cf_file()::Tuple{String, Vector{String}}
    names = ["t_$(id)" for (id, _) in _CF_CASES]
    text = join([
        "t_$(id)(R) :- catch(($g), error(CfE, _), R = raised(CfE)).\n" for
        (id, g) in _CF_CASES
    ])
    f = joinpath(mktempdir(), "ci_flags.pl")
    write(f, text)
    return f, names
end

"The kernel's answers to the query `name(R)` in `gd`: the encoded lines, at most 50 answers; a Julia exception propagates."
function _cf_query(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(_cfs(name)), 1, LK.MODULE_user(gd))
    if proc === nothing || !LK.isDefinedProcedure(gd, proc)
        return "$name undefined"
    end
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_CF, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    n = 0
    try
        while (n += 1) <= 50
            rc = LK.PL_next_solution(gd, ld, qid)
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(
                    sols,
                    _cf_enc(mk_expr(_CF, _CF[_cfs(name), lk_answers(ld, (a:a)...)...]))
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
    return "$name" * join(" " .* sols)
end

"The kernel's lines for `names` after consulting `path` on the booted database."
function _cf_kernel(path::String, names::Vector{String})
    gd = LK.PL_global_data{_CF}()
    ld = LK.PL_local_data{_CF}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * _cf_enc(ball::_CF)]
    for name in names
        push!(out, _cf_query(gd, ld, name))
    end
    return out, gd, ld
end

@testset "the ci_* flags as swipl's (cf01-cf27)" begin
    f, names = _cf_file()
    kl, gd, _ = _cf_kernel(f, names)
    @test length(kl) == length(_CF_PINNED)
    for (k, p) in zip(kl, _CF_PINNED)
        k == p || println(stderr, "  ours  ", k, "\n  swipl ", p)
        @test k == p
    end
    # not vacuous: the pins hold both kinds of answer through the one extractor
    raised = "c" * _cf_codes("raised")
    @test count(l -> occursin(raised, l), _CF_PINNED) >= 10
    @test count(l -> !occursin(raised, l) && startswith(l, "t_"), _CF_PINNED) >= 12
    # LK-ONLY: the flags write `GD->clause_index` of THIS database; a new database holds initClauseIndexing's values
    @test gd.clause_index.min_clauses == 2147483647
    @test gd.clause_index.max_lookahead == -3
    @test gd.clause_index.min_speedup_ratio === 4.0f0
    conf = LK.PL_global_data{_CF}().clause_index
    @test conf !== gd.clause_index
    @test (conf.min_speedup, conf.max_var_fraction, conf.min_speedup_ratio) ===
        (1.5f0, 0.1f0, 3.0f0)
    @test (conf.max_lookahead, conf.min_clauses) === (100, 10)
end

# The argument lists of the indexes of `name`/2, in the order of the clause list (empty: no index)
function _cf_indexed(gd, name::String)::Vector{Int}
    proc = LK.isCurrentProcedure(sym_key(_cfs(name)), 2, LK.MODULE_user(gd))
    cip = proc.definition.impl_clauses.clause_indexes
    cip === nothing && return Int[]
    return Int[Int(ci.args[1]) for ci in cip if ci !== nothing && !LK.ISDEADCI(ci)]
end

# LK-ONLY: what swipl's `predicate_property(P, indexed(L))` reports for the same calls (swipl 11.1.0, one run):
#   a (30 clauses, call a(_,3))                               hash on argument 2
#   b (30 clauses, call b(_,3), ci_max_var_fraction = -1.0)   hash on argument 2 (10.1.20: none; no clause has a variable there)
#   c (30 clauses, 4 with a variable, call c(_,3))            none
#   d (as c, ci_max_var_fraction = 1.0)                       hash on argument 2
#   e (30 clauses, 1 with a variable, fraction = -1.0)        hash on argument 2 (the variables take no more than the clauses)
#   h (30 clauses, 2 with a variable, fraction = 0.0)         none
#   f (5 clauses, call f(3,_))                                none
#   g (5 clauses, call g(3,_), ci_min_clauses = 2)            hash on argument 1
@testset "LK-ONLY: the ci_* flags decide which indexes a call creates" begin
    path = joinpath(mktempdir(), "ci_eff.pl")
    write(
        path,
        "mk(P, N) :- between(1, N, I), G =.. [P, I, I], assertz(G), fail.\n" *
        "mk(_, _).\n" *
        "vr(P, N) :- between(1, N, I), G =.. [P, I, _], assertz(G), fail.\n" *
        "vr(_, _).\n" *
        "fr(F, G) :- set_prolog_flag(ci_max_var_fraction, F), call(G), set_prolog_flag(ci_max_var_fraction, 0.1).\n" *
        "w_c(R) :- mk(c, 30), vr(c, 4), findall(x, c(_, 3), _), R = ok.\n" *
        "w_d(R) :- fr(1.0, (mk(d, 30), vr(d, 4), findall(x, d(_, 3), _))), R = ok.\n" *
        "w_e(R) :- fr(-1.0, (mk(e, 30), vr(e, 1), findall(x, e(_, 3), _))), R = ok.\n" *
        "w_h(R) :- fr(0.0, (mk(h, 30), vr(h, 2), findall(x, h(_, 3), _))), R = ok.\n" *
        "w_a(R) :- mk(a, 30), findall(x, a(_, 3), _), R = ok.\n" *
        "w_b(R) :- set_prolog_flag(ci_max_var_fraction, -1.0), mk(b, 30), findall(x, b(_, 3), _),\n" *
        "    set_prolog_flag(ci_max_var_fraction, 0.1), R = ok.\n" *
        "w_f(R) :- mk(f, 5), findall(x, f(3, _), _), R = ok.\n" *
        "w_g(R) :- set_prolog_flag(ci_min_clauses, 2), mk(g, 5), findall(x, g(3, _), _),\n" *
        "    set_prolog_flag(ci_min_clauses, 10), R = ok.\n"
    )
    gd = LK.PL_global_data{_CF}()
    ld = LK.PL_local_data{_CF}(gd)
    st, _ = LK.load_file!(gd, ld, path)
    @test st === :ok
    ok = "a" * _cf_codes("ok") * ")"
    for name in ("a", "b", "c", "d", "e", "h", "f", "g")
        @test endswith(_cf_query(gd, ld, "w_$name"), ok)
    end
    @test _cf_indexed(gd, "a") == [2]
    @test _cf_indexed(gd, "b") == [2]
    @test _cf_indexed(gd, "c") == Int[]
    @test _cf_indexed(gd, "d") == [2]
    @test _cf_indexed(gd, "e") == [2]
    @test _cf_indexed(gd, "h") == Int[]
    @test _cf_indexed(gd, "f") == Int[]
    @test _cf_indexed(gd, "g") == [1]
end

@testset "the pins are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    # the pinned table is the driver's whole output (the inert-testset guard: an assertion either way)
    @test length(_CF_PINNED) == length(_CF_CASES) + 1
    if swipl === nothing
        @info "S13ED LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        f, names = _cf_file()
        @test _cf_swipl_lines(f, names) == _CF_PINNED
    end
end
