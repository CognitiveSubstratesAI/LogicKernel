# ORIGINAL: a differential of the observable behaviour of the 21 GAPS4 (c) candidates (D-1443) against swipl at the pin; upstream's suites have no unit for them
# test/core_lang/test_evid3.jl — EVID3 (audit D-1443): for each of the 21 GAPS4 (c) candidates the Julia
# construct that replaces it (evidence/EVID3/handoff.md) and a ROW showing the same observable behaviour, through a PROGRAM (the pattern of
# test/db/test_evid1.jl): test_evid3.pl holds the rows, each a predicate `tN(R)`; the kernel consults it and enumerates every solution of every
# tN/1, and its lines are compared with test_evid3.out — the pin's own swipl (10.1.20, 18168e62). When `swipl` is on PATH the .out is checked
# against a live run as well, so it cannot go stale.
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


const _EV_PL = joinpath(@__DIR__, "test_evid3.pl")
const _EV_OUT = joinpath(@__DIR__, "test_evid3.out")

# the rows' names, in the order of the program
_ev_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_EV_PL, String))])

# the solutions of the row `name`/1, as `enc` lines (a Julia exception, a refusal included, is not caught here)
function _ev_row(gd, ld, name::String)::Vector{String}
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
        append!(out, _ev_row(gd, ld, name))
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

@testset "EVID3: the (c) names' observable behaviour == swipl's answers" begin
    names = _ev_names()
    expected = String.(readlines(_EV_OUT))
    # not a vacuous agreement: the .out has a line per row, and the rows' own evidence is in it
    @test length(names) == 23
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    line(n) = only(filter(l -> startswith(l, n * " "), expected))
    @test count("a[111,107]", line("t0")) == 13                          # every string length answers ok
    @test occursin(_codes("positive"), line("t4"))                       # the stack size is a positive integer
    @test occursin(_codes("grown"), line("t5"))                          # it grows with the list
    @test occursin(_codes("not_larger"), line("t6"))                     # trim_stacks does not leave it larger
    @test occursin(_codes("existence_error"), line("t7")) &&
        occursin(_codes("malloc_property"), line("t7"))
    @test occursin(_codes("existence_error"), line("t9"))                # '$track_atom'/2 does not exist
    @test occursin("i400,i400", line("t10"))                             # a clause of 400 variables
    @test occursin("i943844,i2041", line("t12"))                         # a 300! the bigint memory held
    @test occursin("i1,i2", line("t16"))                                 # the wakeup ran both goals
    @test occursin(_codes("key"), line("t17"))                           # the compiled trie answers its one key
    @test occursin(_codes("trie_or_clause"), line("t18"))                 # trie_gen_type_error
    @test occursin(_codes("false"), line("t19"))                         # a failing wakeup goal fails the unification
    @test count("a[111,107]", line("t20")) == 18                         # the integers at the bounds of cleanupGMP's constants read back
    @test occursin("i9223372036854775808,c", line("t21")) &&
        occursin("i-9223372036854775809", line("t21"))
    @test occursin("i1152921504606846975,c", line("t22")) &&
        occursin("i18446744073709551616,nil", line("t22"))

    kl = kernel_lines(_EV_PL, names)
    @test length(kl) == length(expected)
    for i in eachindex(expected)
        @test (i, kl[i]) == (i, expected[i])
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "EVID3 DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        sw = swipl_lines(_EV_PL, names)
        @test sw == expected                                        # the .out is swipl's, still
    end
end

# white box: the constructs that replace the C names (evidence/EVID3/handoff.md, per name)
@testset "EVID3: the replacing constructs" begin
    # pl-comp.c make_atom_reachable (#if SIZEOF_CODE < SIZEOF_WORD): false at the pin, `code` is `word` (src/pl-incl.jl:60, :69)
    @test LK.code === LK.word
    @test sizeof(LK.code) == sizeof(LK.word) == 8
    # pl-atom.c static_assert(sizeof(reserved) + 5*sizeof(size_t) == 8*sizeof(void*)): the blob type is a Julia record, no layout
    # the order of SWI-Prolog.h:813-820 (after `magic`)
    @test fieldnames(LK.PL_blob_t) ==
        (:flags, :name, :release, :compare, :write, :acquire, :save, :load)
    # pl-alloc.c globalBlob: a string is a payload term, not header words on the global stack
    s = lk_gnd(_TL, "abcdefgh")
    @test kind(s) === GND && lk_value(s) == "abcdefgh"
    # pl-alloc.c stack_*: the stack sizes statistics(stack, X) sums are the stacks' own sizes
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    @test LK._size_stack(ld, :global) >= 0 && LK._size_stack(ld, :local) >= 0 &&
        LK._size_stack(ld, :trail) >= 0
    # pl-gmp.c mp_alloc: a big integer is a BigInt payload, no limbs on a stack
    b = lk_gnd(_TL, big(3)^2000)
    @test lk_value(b) isa BigInt && lk_value(b) == big(3)^2000
    # pl-gmp.c cleanupGMP: no constant to clear; the bounds of its MPZ_* constants are comparisons (src/pl-gmp.jl:750 mpz_to_int64,
    # :761 mpz_to_uint64, :108 put_mpz), read at their edges: the rows t20-t22 are swipl's answers at the same integers
    @test LK.mpz_to_int64(big(typemax(Int64))) == (true, typemax(Int64))
    @test LK.mpz_to_int64(big(typemax(Int64)) + 1) == (false, 0)
    @test LK.mpz_to_int64(big(typemin(Int64))) == (true, typemin(Int64))
    @test LK.mpz_to_int64(big(typemin(Int64)) - 1) == (false, 0)
    @test LK.mpz_to_uint64(big(typemax(UInt64))) == (0, typemax(UInt64))
    @test LK.mpz_to_uint64(big(typemax(UInt64)) + 1) == (1, UInt64(0))
    @test LK.mpz_to_uint64(big(-1)) == (-1, UInt64(0))
end

# white box, pl-prof.c free_relatives: a `prof_ref` chain is a Vector in a `node_sum` made per call (src/pl-prof.jl:243, :450), so the
# chain that '$prof_procedure_data'/8 builds is dropped with the call and a second call starts from an empty sum. The counts must be
# exact, so no run collects them: the tree is built by hand (`new_call_node!`, as test_prof_swipl.jl). The tree:
# pf/1 (3 calls, 2 fails, 2 exits, 5 ticks, 2 recursive calls) is the root and has the children pg/1 (1 call, 7 ticks), ph/1 (2 calls,
# 3 ticks) and pg/1 again (4 calls, 1 tick): the chains are built in that order and read last added first (pl-prof.c
# add_parent_ref, add_recursive_ref, add_sibling_ref: `r->next = callers; callers = r`), the second pg/1 joining the first one's reference.
_ea(s) = "a" * _codes(s)
_ec(f, args...) = "c" * _codes(f) * "/$(length(args))(" * join(args, ",") * ")"
_elist(xs...) = isempty(xs) ? "nil" : _ec("[|]", xs[1], _elist(xs[2:end]...))
_en(name, cy, ti, si, ca, re, ex) =
    _ec("n", _ea(name), "i$cy", "i$ti", "i$si", "i$ca", "i$re", "i$ex")

# node/8 since 11.1.0: the last argument is the memory of the node (pl-prof.c unify_relatives), here nothing
const _FR_PL = raw"""
pf(_).
pg(_).
ph(_).
norm(node(Id, Cy, Ti, Si, Ca, Re, Ex, mem(0, 0, 0, 0)), n(N, Cy, Ti, Si, Ca, Re, Ex)) :-
    ( atom(Id) -> N = Id ; ( Id = _:PI -> true ; PI = Id ), PI = N/_ ).
w0(R) :- findall(Cr-Ce, ( between(1, 3, _), '$prof_procedure_data'(pf/1, _, _, _, _, _, Cr, Ce, _) ), L),
    L = [X, X, X], X = Cr0-Ce0, maplist(norm, Cr0, Cr1), maplist(norm, Ce0, Ce1), R = Cr1-Ce1.
w1(R) :- '$prof_procedure_data'(pg/1, _, _, _, _, _, Cr, Ce, _), maplist(norm, Cr, Cr1), maplist(norm, Ce, Ce1), R = Cr1-Ce1.
"""

@testset "EVID3: free_relatives, the relatives chains of a hand-built call tree" begin
    mktempdir() do d
        f = joinpath(d, "fr.pl")
        write(f, _FR_PL)
        gd = LK.PL_global_data{_TL}()
        ld = LK.PL_local_data{_TL}(gd)
        st, _ = LK.load_file!(gd, ld, f)
        @test st === :ok
        defof(name) =
            LK.isCurrentProcedure(sym_key(_tls(name)), 1, LK.MODULE_user(gd)).definition
        a = LK.new_call_node!(ld, defof("pf"), LK.PROF_TYPE_DEFAULT)
        b = LK.new_call_node!(ld, defof("pg"), LK.PROF_TYPE_DEFAULT)
        c = LK.new_call_node!(ld, defof("ph"), LK.PROF_TYPE_DEFAULT)
        e = LK.new_call_node!(ld, defof("pg"), LK.PROF_TYPE_DEFAULT)
        @test (a, b, c, e) == (1, 2, 3, 4)
        na, nb, nc, ne = (LK.prof_node_at(ld, i)::LK.call_node{_TL} for i in (a, b, c, e))
        na.calls, na.fails, na.exits, na.ticks, na.recur, na.siblings = 3, 2, 2, 5, 2, b
        nb.parent, nb.calls, nb.exits, nb.ticks, nb.next = a, 1, 1, 7, c
        nc.parent, nc.calls, nc.exits, nc.ticks, nc.next = a, 2, 2, 3, e
        ne.parent, ne.calls, ne.exits, ne.ticks = a, 4, 4, 1
        ld.profile.roots = a
        # pf/1 called three times answers the same lists each time: callers <recursive> then <spontaneous> (the last added first),
        # callees ph/1 then pg/1 (the two pg/1 nodes added into one reference: 1+4 calls, 7+1 ticks)
        callers = _elist(
            _en("<recursive>", 0, 0, 0, 2, 0, 0), _en("<spontaneous>", 0, 5, 11, 3, 1, 2)
        )
        callees = _elist(_en("ph", 0, 3, 0, 2, 0, 2), _en("pg", 0, 8, 0, 5, 0, 5))
        @test _ev_row(gd, ld, "w0") == ["w0 " * _ec("w0", _ec("-", callers, callees))]
        # pg/1: one caller (pf/1, the two nodes in one reference), no callees; this call starts from an empty sum too
        @test _ev_row(gd, ld, "w1") ==
            ["w1 " * _ec("w1", _ec("-", _elist(_en("pf", 0, 8, 0, 5, 0, 5)), "nil"))]
    end
end
