# ORIGINAL: a LIVE differential of copy_predicate_clauses/2 (pl-proc.c, S13BI).
# test/db/test_copy_predicate_clauses_swipl.jl — copy_predicate_clauses/2 against swipl at
# the pin, through a PROGRAM, in the form of test/db/test_retractall_swipl.jl (its helpers
# are copied): each case is a predicate `tN(R)`; the kernel consults the program and
# enumerates every solution of every tN/1, swipl does the same through a driver, the answers
# are compared as lines. Both sides read the SAME file, so the file and line_count
# properties of a copied clause are comparable. The rows share one database and run in
# order, so each row has its own target predicates, and the append/3 row is the only user of
# append/3. format/2 is redefined in a module of its own (`mm`): the swipl driver writes
# with user's format/2.
# The callee rows: msort/2 is a system predicate that is not ISO, so sr/2 refers to it
# through user and the copy looks it up in m5, which has its own; atom_length/2 is referred
# to in system, so the copy keeps it even in m8, which imports from no module.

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
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

# error contexts the kernel and swipl name differently for the same call are NOT normalised here: they are mismatches.
function kernel_lines(path::String, names::Vector{String})::Vector{String}
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * enc(ball::_TL)]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_tls(name)), 1, LK.MODULE_user(gd))
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        sols = String[]
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        pvm = LK.PutVarMap()
        LK.putSlotValue!(ld, a + 1, mk_var(_TL, LK.fresh_var_keys!(1)), pvm)
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        n = 0
        while (n += 1) <= 50
            rc = LK.PL_next_solution(gd, ld, qid)
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                # a term the kernel cannot export (a cycle) is a line of its own, never a throw that ends the file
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
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
        push!(out, "$name" * join(" " .* sols))
    end
    return out
end

const DRIVER = raw"""
enc(T) :- enc(T, [], _).
enc(V, S0, S) :- var(V), !, ( vidx(S0, V, 0, I) -> S = S0 ; length(S0, I), append(S0, [V], S) ), format("V~w", [I]).
enc(T, S, S) :- T == [], !, write(nil).
enc(T, S, S) :- atom(T), !, atom_codes(T, Cs), format("a~w", [Cs]).
enc(T, S, S) :- string(T), !, string_codes(T, Cs), format("s~w", [Cs]).
enc(T, S, S) :- integer(T), !, format("i~w", [T]).
enc(T, S, S) :- rational(T, N, D), !, format("q~wr~w", [N, D]).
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

const _CPC_PROGRAM = """
:- multifile mf/1.
:- dynamic d/1, pl/1.
:- thread_local tl/1.
f(1).
f(2).
f(3).
g(1).
g(2).
r(X, Y) :- f(X), Y = X.
len([], 0).
len([_|T], N) :- len(T, M), N is M+1.
s(a).
mf(a).
h(here).
m1:h(there).
ip(X) :- h(X).
zz:h(zzz).
k(X) :- zz:h(X).
ssu(X), atom(X) => true.
cp(1).
cpr(X) :- X = 1.
m6:h(m6h).
mq(X) :- user:h(X).
cm(M) :- zz:context_module(M).
m5:msort(_, local).
sr(L, S) :- msort(L, S).
al(A, L) :- atom_length(A, L).
m8:x.
um(M) :- user:context_module(M).
"""
const _CPC_CASES = [
    "copy_predicate_clauses(append/3, ap/3), ap([1], [2], Z), R = Z",
    "copy_predicate_clauses(f/1, f2/1), findall(X, f2(X), L), ( predicate_property(f2(_), dynamic) -> D = dyn ; D = static ), copy_predicate_clauses(f/1, f2/1), findall(Y, f2(Y), L2), copy_predicate_clauses(f2/1, f2/1), findall(Z, f2(Z), L3), length(L3, N), R = [L, D, L2, N]",
    "copy_predicate_clauses(r/2, r2/2), findall(X-Y, r2(X, Y), R)",
    "copy_predicate_clauses(len/2, len2/2), len2([a,b,c], N), findall(B, clause(len2([_|_], _), B), Bs), R = N-Bs",
    "copy_predicate_clauses(len/2, m2:len/2), m2:len([a,b], N0), ( predicate_property(m2:len(_, _), dynamic) -> D = dyn ; D = static ), retract(m2:len([], 0)), assertz(m2:len([], 100)), m2:len([a,b], N1), len([a,b], N2), R = [N0, D, N1, N2]",
    "copy_predicate_clauses(ip/1, m1:ip/1), findall(X, m1:ip(X), L), findall(Y, ip(Y), L0), R = L-L0",
    "copy_predicate_clauses(k/1, k2/1), findall(X, k2(X), R)",
    "copy_predicate_clauses(k/1, m4:k/1), findall(X, m4:k(X), L), findall(Y, k(Y), L0), R = L-L0",
    "copy_predicate_clauses(mq/1, m6:mq/1), findall(X, m6:mq(X), L), findall(Y, mq(Y), L0), R = L-L0",
    "copy_predicate_clauses(cm/1, m7:cm/1), findall(X, m7:cm(X), L), findall(Y, cm(Y), L0), R = L-L0",
    "copy_predicate_clauses(sr/2, m5:sr/2), findall(S, m5:sr([b,a], S), R)",
    "delete_import_module(m8, user), copy_predicate_clauses(al/2, m8:al/2), findall(X, m8:al(abc, X), R)",
    "copy_predicate_clauses(nosuch/1, n2/1), ( predicate_property(n2(_), dynamic) -> D = dyn ; D = static ), findall(X, n2(X), L), R = D-L",
    "catch(copy_predicate_clauses(atom_length/2, a2/2), error(E, C), true), ( predicate_property(a2(_, _), defined) -> D = def ; D = undef ), R = [E, C, D]",
    "catch(copy_predicate_clauses(f/1, atom_length/2), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "catch(copy_predicate_clauses(f/1, atom/1), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "catch(copy_predicate_clauses(f/1, s/1), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "catch(copy_predicate_clauses(f/1, mf/1), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "catch(copy_predicate_clauses(f/1, lists:append/3), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "catch(copy_predicate_clauses(f/1, system:true/0), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "findall(X, s(X), L1), findall(Y, mf(Y), L2), R = L1-L2",
    "catch(copy_predicate_clauses(r/2, mm:format/2), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "catch(copy_predicate_clauses(f/1, print/1), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "catch(copy_predicate_clauses(f/1, system:newsys/1), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "catch(copy_predicate_clauses(foo, bar/1), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "catch(copy_predicate_clauses(f/1, bar), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "catch(copy_predicate_clauses(_, bar/1), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "catch(copy_predicate_clauses(f/1, _), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "catch(copy_predicate_clauses(f/a, bar/1), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "catch(copy_predicate_clauses(f/1, bar/a), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "catch(copy_predicate_clauses(f/(-1), bar/1), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "catch(copy_predicate_clauses(f/1, bar/(-1)), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "catch(copy_predicate_clauses(\"f\"/1, bar/1), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "catch(copy_predicate_clauses(f/1, \"bar\"/1), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "catch(copy_predicate_clauses(3, bar/1), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "catch(copy_predicate_clauses(f/1, 3), error(E, C), true), ( var(E) -> R = ok ; R = E-C )",
    "assertz(e(1)), assertz(e(2)), e(_), retract(e(1)), copy_predicate_clauses(e/1, e2/1), !, findall(X, e2(X), R)",
    "transaction((assertz(tr(1)), copy_predicate_clauses(tr/1, tr2/1), findall(X, tr2(X), L))), findall(Y, tr2(Y), L2), R = L-L2",
    "copy_predicate_clauses(ssu/1, new/1), ( new(a) -> A = yes ; A = no ), ( predicate_property(new(_), ssu) -> P = ssu ; P = plain ), R = A-P",
    "assertz(pl(z)), catch(copy_predicate_clauses(ssu/1, pl/1), error(E, C), true), ( var(E) -> A = ok ; A = E-C ), findall(X, clause(pl(X), _), L), R = A-L",
    "assertz(tl(1)), copy_predicate_clauses(tl/1, tl2/1), findall(X, tl2(X), L), ( predicate_property(tl2(_), thread_local) -> P = local ; P = global ), R = L-P",
    "copy_predicate_clauses(g/1, tl/1), findall(X, tl(X), R)",
    "copy_predicate_clauses(cp/1, cp2/1), clause(cp(_), _, A), clause(cp2(_), _, B), findall(P, ( member(P, [file(_), source(_), line_count(_)]), clause_property(A, P) ), As), findall(P, ( member(P, [file(_), source(_), line_count(_)]), clause_property(B, P) ), Bs), length(As, N), ( As == Bs -> S = same ; S = differ ), findall(L, clause_property(B, line_count(L)), Ls), R = [N, S, Ls]",
    "copy_predicate_clauses(cpr/1, cpr2/1), clause(cpr(_), _, A), clause(cpr2(_), _, B), findall(P, ( member(P, [file(_), source(_), line_count(_)]), clause_property(A, P) ), As), findall(P, ( member(P, [file(_), source(_), line_count(_)]), clause_property(B, P) ), Bs), length(As, N), ( As == Bs -> S = same ; S = differ ), findall(L, clause_property(B, line_count(L)), Ls), R = [N, S, Ls]",
    "copy_predicate_clauses(um/1, m9:um/1), findall(X, m9:um(X), L), findall(Y, um(Y), L0), R = L-L0"
]

@testset "copy_predicate_clauses/2 == live swipl, through a program" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "COPY_PREDICATE_CLAUSES DIFFERENTIAL NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
        @test true
    else
        names = ["t$(i - 1)" for i in eachindex(_CPC_CASES)]
        text =
            _CPC_PROGRAM *
            join(["t$(i - 1)(R) :- ($g).\n" for (i, g) in enumerate(_CPC_CASES)])
        f = joinpath(mktempdir(), "p.pl")
        write(f, text)
        sw = swipl_lines(f, names)
        kl = kernel_lines(f, names)
        @test length(sw) == length(names) + 1 && sw[1] == "ok"
        @test kl == sw
        # not a vacuous agreement: swipl answered every row by a solution, and the error rows are errors
        @test count(l -> occursin(" exception", l) || !occursin(" ", l), sw[2:end]) == 0
        @test count(l -> occursin("114,114,111,114", l), sw) >= 17      # an `…rror` atom: the error rows
    end
end
