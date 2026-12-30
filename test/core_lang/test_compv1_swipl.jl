# ORIGINAL: COMPV1 — the VM assembler of pl-comp.c (src/pl-comp.jl): `'$vm_assert'/3`, `vm_compile`, `vm_compile_instruction`, `lookup_vmi`, `fill_ca1_info`, `vm_list`, `stepDynPC`; upstream tests it through library(vm) and the compiler's own tests (tests/core/test_vmi.pl), which need the loader and plunit.
# test/core_lang/test_compv1_swipl.jl — on every term type, swipl 10.1.20 (swipl-devel 18168e629eab) live:
#   * ROWS, as a program (the pattern of test/db/test_clause_ref_swipl.jl): each case is a predicate `t_<id>(R)`; the kernel consults the program and
#     enumerates the answers of every `t_<id>/1`, swipl does the same through a driver, and the lines are compared. EVERY expected value is
#     swipl's own answer (the driver runs live). v01-v31 assemble a clause from a list of instructions and read it back by calling it and by
#     clause/3 (every operand family: atom, small integer, float, string, rational, functor, variable, procedure, module, arithmetic function,
#     a clause reference replaced in place, a predicate indicator that defines); x01-x46 (numbering with gaps) are the errors, each raised with a LIVE clause
#     reference as the first argument (as upstream: a first argument that is no clause reference raises in PL_get_clref, the predicate
#     indicator is tried next and that error surfaces when the later one fails, so the masked errors are not rows); w01-w08 build the
#     clauses the white-box testset reads back;
#   * WHITE-BOX, from the C (pl-comp.c at the pin): `stepDynPC` (:4822) = the position plus one word per operand kind, for every instruction of the
#     table, against `stepPC`; `vm_list` (:7851) lines "%-3zd %s", the stop at an exit instruction when no end is given; `fill_ca1_info` (:8064-8104)
#     the operand-kind atoms in `ca1_name`'s order; `lookup_vmi` (:8216) by the table name, NULL when unknown; `vm_assert`'s clause (:8431-8515):
#     UNIT_CLAUSE of `i_exitfact`, `variables` and `prolog_vars` (CA1_VAR/CA1_FVAR count both, CA1_CHP only `variables`), the module's `code_size`
#     grown by `sizeofClause + SIZEOF_CREF_CLAUSE`, `ERR_RESOURCE program_space` at `code_limit`, line/source of the replaced clause kept.
# NOT HERE: one case the dispatcher withholds, the operand kinds
# CA1_WORD (no instruction of the table has it) and CA1_FOREIGN (assert(0) upstream).
using Test, LogicKernel

const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tls(x) = lk_sym(_TL, Symbol(x))
_tg(v) = lk_gnd(_TL, v)
_tf(f, xs::_TL...) = mk_expr(_TL, _TL[_tls(f), xs...])
_tlist(xs::_TL...) = foldr((h, t) -> _tf("[|]", h, t), xs; init=LK.mk_nil(_TL))
_tpi(n, a) = _tf("/", _tls(n), _tg(Int64(a)))

_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"

# the answer lines' encoding of a term (the driver's `enc/3` prints the same); a clause blob is `clref`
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
        is_blob(t) && return blob_type(t) === :clause ? "clref" : "blob"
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

# ---- the program: swipl's rows (`t_<id>(R)`). `d/1` and `e/1` are dynamic and emptied before each row; `src/1` is a dynamic fact
# of the file (its clause carries a source line), `st/1` a static one
const _PROGRAM = """
:- dynamic d/1, e/1, src/1.
src(a).
st(1).
rset :- retractall(d(_)), retractall(e(_)).
ex(G, R) :- catch(( G, R = true ), error(E, C), R = err(E, C)).
"""
const _SRC_LINE =
    1 + count(==('\n'), _PROGRAM[1:(first(findfirst("src(a).", _PROGRAM)) - 1)])

# (id, goal). `ex/2` returns `true` or `err(Formal, Context)`. `Ref` is a clause reference, `R` the answer.
const _CASES = [
    (
        "v01",
        raw"'$vm_assert'(pa1/1, [h_atom(a), i_exitfact], Ref), blob(Ref, T), pa1(X), clause(pa1(Y), B), R = T-X-Y-B"
    ),
    (
        "v02",
        raw"'$vm_assert'(pa2/2, [h_smallint(3), h_float(1.5), i_exitfact], _), pa2(X, Y), clause(pa2(A, C), B), R = X-Y-A-C-B"
    ),
    (
        "v03",
        raw"'$vm_assert'(pa3/1, [h_functor(f/2), h_atom(x), h_void, h_pop, i_exitfact], _), pa3(X), clause(pa3(Y), B), R = X-Y-B"
    ),
    (
        "v04",
        raw"'$vm_assert'(pa4/1, [i_enter, b_unify_vc(0, hello), i_exit], _), pa4(X), R = X"
    ),
    (
        "v05",
        raw"'$vm_assert'(pa5/0, [i_enter, i_call(true/0), i_exit], _), ( pa5 -> R = yes ; R = no )"
    ),
    (
        "v06",
        raw"'$vm_assert'(pa6/1, [h_string(\"ab\"), i_exitfact], _), pa6(X), clause(pa6(Y), B), R = X-Y-B"
    ),
    (
        "v07",
        raw"'$vm_assert'(pa7/1, [h_var(0), i_exitfact], _), pa7(X), clause(pa7(Y), B), R = X-Y-B"
    ),
    (
        "v08",
        raw"'$vm_assert'(pa8/1, [h_rfunctor(g/1), h_atom(y), i_exitfact], _), pa8(X), clause(pa8(Y), B), R = X-Y-B"
    ),
    (
        "v09",
        raw"'$vm_assert'(pa9/1, [h_atom(a), i_exitfact], R1), '$vm_assert'(pa9/1, [h_atom(b), i_exitfact], _), findall(X, pa9(X), L1), '$vm_assert'(R1, [h_atom(z), i_exitfact], R3), findall(X, pa9(X), L2), ( R3 == R1 -> S = same ; S = diff ), ( erase(R1) -> E = yes ; E = no ), findall(X, pa9(X), L3), R = L1-L2-S-E-L3"
    ),
    (
        "v10",
        raw"'$vm_assert'(pa10/2, [h_nil, h_list, h_var(1), h_atom(x), h_pop, i_exitfact], _), pa10(N, S), S = [H|T], ( N == [] -> A = nil ; A = other ), ( H == S -> B = cyc ; B = nocyc ), ( T == x -> C = x ; C = notx ), ( cyclic_term(S) -> D = cyclic ; D = acyclic ), R = [A, B, C, D]"
    ),
    (
        "v11",
        raw"'$vm_assert'(pa11/0, [i_exitfact], Ref), clause(pa11, B, Ref2), ( Ref == Ref2 -> S = same ; S = diff ), R = B-S"
    ),
    # v12 was h_mpz(1r3), accepted by 10.1.20; refused since 10.1.21 (45a758817): test_synchk_fixes.jl, sk1
    ("v13", raw"assertz(d(a), Ref), '$vm_assert'(Ref, [i_exitfact(a)], _), R = ok"),
    (
        "v14",
        raw"'$vm_assert'(pa14/2, [h_void_n(2), i_exitfact], _), ( pa14(a, b) -> R = yes ; R = no )"
    ),
    (
        "v15",
        raw"'$vm_assert'(pa15/2, [h_void, h_void, i_exitfact], _), clause(pa15(A, B), T), ( pa15(1, 2) -> R0 = yes ; R0 = no ), R = A-B-T-R0"
    ),
    (
        "v16",
        raw"'$vm_assert'(pa16/0, [i_enter, i_callm(user, true/0), i_exit], _), ( pa16 -> R = yes ; R = no )"
    ),
    (
        "v17",
        raw"'$vm_assert'(pa17/1, [i_enter, b_unify_vc(0, 5), i_exit], _), pa17(X), R = X"
    ),
    (
        "v18",
        raw"'$vm_assert'(pa18/1, [h_mpq(1r3), i_exitfact], _), clause(pa18(X), B), R = X-B"
    ),
    (
        "v19",
        raw"assertz(d(a), Ref), '$vm_assert'(Ref, [h_float(1), i_exitfact], _), R = ok"
    ),
    (
        "v20",
        raw"'$vm_assert'(pa20/1, [i_enter, b_var0, a_enter, a_integer(2), a_integer(1), a_func2((+)/2), a_is, i_exit], _), pa20(X), clause(pa20(Y), B), R = X-Y-B"
    ),
    (
        "v21",
        raw"'$vm_assert'(pa21/0, [i_enter, i_context(user), i_exit], _), ( pa21 -> R = yes ; R = no )"
    ),
    (
        "v22",
        raw"'$vm_assert'(m1:pa22/1, [h_atom(k), i_exitfact], Ref), clause(M:pa22(X), B, Ref), R = M-X-B"
    ),
    (
        "v23",
        raw"assertz(d(a), R1), '$vm_assert'(R1, [i_exitfact, i_exitfact], R2), ( clause(d(_), true, R2) -> R = yes ; R = no )"
    ),
    (
        "v24",
        raw"'$vm_assert'(pa24/1, [h_smallint(7), i_exitfact], _), pa24(X), clause(pa24(Y), B), R = X-Y-B"
    ),
    ("v25", raw"'$vm_assert'(pa25/1, [h_smallint(-7), i_exitfact], _), pa25(X), R = X"),
    ("v26", raw"'$vm_assert'(pa26/1, [h_nil, i_exitfact], _), pa26(X), R = X"),
    ("v27", raw"'$vm_assert'(pa27/1, [h_atom([]), i_exitfact], _), pa27(X), R = X"),
    (
        "v29",
        raw"assertz(d(a), R1), assertz(d(b), _), '$vm_assert'(R1, [h_atom(c), i_exitfact], R2), findall(X, d(X), L), R = L"
    ),
    (
        "v30",
        raw"'$vm_assert'(pa30/1, [h_atom(a), i_exitfact], _), '$vm_assert'(pa30/1, [h_atom(b), i_exitfact], _), findall(X, pa30(X), L), R = L"
    ),
    ("v31", raw"'$vm_assert'(m2:pa31/0, [i_exitfact], _), ( m2:pa31 -> R = yes ; R = no )"),
    ("w01", raw"'$vm_assert'(pw1/1, [h_atom(a), i_exitfact], _), R = ok"),
    ("w02", raw"'$vm_assert'(pw2/1, [h_var(3), i_exitfact], _), R = ok"),
    ("w03", raw"'$vm_assert'(pw3/1, [i_enter, c_ifthen(6), i_exit], _), R = ok"),
    ("w04", raw"'$vm_assert'(pw4/1, [i_enter, b_unify_vc(2, a), i_exit], _), R = ok"),
    ("w05", raw"'$vm_assert'(pw5/1, [i_enter, i_exit], _), R = ok"),
    (
        "w06",
        raw"clause(src(_), _, Ref), '$vm_assert'(Ref, [h_atom(z), i_exitfact], _), findall(X, src(X), L), R = L"
    ),
    (
        "w07",
        raw"clause(st(_), _, Ref), '$vm_assert'(Ref, [h_atom(y), i_exitfact], _), findall(X, st(X), L), R = L"
    ),
    ("w08", raw"'$vm_assert'(pw8/1, [h_firstvar(2), i_exitfact], _), R = ok"),
    ("x01", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [no_such_vmi], _), R)"),
    ("x02", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, foo, _), R)"),
    ("x03", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [1], _), R)"),
    ("x04", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_atom(f(x))], _), R)"),
    ("x05", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [b_unify_vc(0, f(x))], _), R)"),
    ("x06", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_atom(\"s\")], _), R)"),
    ("x07", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_string(abc)], _), R)"),
    ("x08", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [i_exitfact|t], _), R)"),
    (
        "x09",
        raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_mpz(100000000000000000000)], _), R)"
    ),
    ("x10", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_mpz(1)], _), R)"),
    ("x11", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_float(a)], _), R)"),
    ("x12", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_var(-1)], _), R)"),
    ("x13", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_var(a)], _), R)"),
    ("x14", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [i_call(1)], _), R)"),
    ("x15", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_functor(foo)], _), R)"),
    ("x16", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [\"x\"], _), R)"),
    ("x17", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_smallint(a)], _), R)"),
    (
        "x18",
        raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_smallint(100000000000000000000)], _), R)"
    ),
    ("x19", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [b_unify_vc(0, 1.5)], _), R)"),
    ("x20", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_mpq(a)], _), R)"),
    ("x21", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_mpq(1)], _), R)"),
    ("x22", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [i_callm(1, true/0)], _), R)"),
    ("x23", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [i_callm(_, true/0)], _), R)"),
    ("x24", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [a_func2(foo)], _), R)"),
    ("x25", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [i_call(foo/a)], _), R)"),
    ("x26", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_var(_)], _), R)"),
    ("x27", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, _, _), R)"),
    ("x28", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [_], _), R)"),
    ("x29", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [foo(a)], _), R)"),
    ("x30", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_string(1)], _), R)"),
    ("x31", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_atom(1.5)], _), R)"),
    (
        "x32",
        raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [i_exitfact, no_such_vmi], _), R)"
    ),
    ("x33", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_atom(a), h_float(b)], _), R)"),
    ("x34", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_void_n(a)], _), R)"),
    ("x35", raw"ex('$vm_assert'(foo, [i_exitfact], _), R)"),
    ("x36", raw"assertz(d(a), Ref), erase(Ref), ex('$vm_assert'(Ref, [i_exitfact], _), R)"),
    ("x37", raw"ex('$vm_assert'(_, [i_exitfact], _), R)"),
    ("x38", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_atom(a)|_], _), R)"),
    ("x39", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [a_func2((+)/a)], _), R)"),
    ("x40", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [i_exitfact], bound), R)"),
    ("x41", raw"ex('$vm_assert'(1, [i_exitfact], _), R)"),
    ("x42", raw"ex('$vm_assert'(pax42/1, [no_such_vmi], _), R)"),
    (
        "x43",
        raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [h_atom(100000000000000000000)], _), R)"
    ),
    ("x44", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [a_integer(a)], _), R)"),
    ("x46", raw"assertz(d(a), Ref), ex('$vm_assert'(Ref, [b_unify_vc(0, \"s\")], _), R)"),
    # S13COVK: a trie instruction in a user clause reads the packed operand of `'$vm_assert'/3` (an atom, a small integer)
    (
        "ta1",
        raw"functor(H, tga, 10), assertz(H, R0), '$vm_assert'(R0, [t_trie_gen2, t_atom(a), i_exitfact], _), tga(z, K, _, _, _, _, _, _, _, _), ( tga(z, b, _, _, _, _, _, _, _, _) -> N = yes ; N = no ), R = K-N"
    ),
    (
        "ta2",
        raw"functor(H, tgi, 10), assertz(H, R0), '$vm_assert'(R0, [t_trie_gen2, t_atom(-5), i_exitfact], _), tgi(z, K, _, _, _, _, _, _, _, _), ( tgi(z, -5, _, _, _, _, _, _, _, _) -> N = yes ; N = no ), R = K-N"
    ),
    ("z01", raw"'$vm_assert'(paz/1, [h_atom(a), i_exitfact], Ref), blob(Ref, T), R = T")
]

# ---- the kernel's lines: for each case, `<name> <answers>`
function kernel_lines(
    path::String, names::Vector{String};
    gd::LK.PL_global_data{_TL}=LK.PL_global_data{_TL}(),
    ld::LK.PL_local_data{_TL}=LK.PL_local_data{_TL}(gd)
)::Vector{String}
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * enc(ball::_TL)]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_tls(name)), 1, LK.MODULE_user(gd))
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        # a Julia error that leaves a query is a line of its own: it fails the testsets below, the file still loads. The engine
        # is not in a state for a further query then
        try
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
        catch e
            push!(out, "julia-error $name: " * first(sprint(showerror, e), 80))
            break
        end
    end
    return out
end

# swipl's side. `enc/3` as the kernel's `enc` (a clause blob is `clref`, any other blob `blob`).
const DRIVER = raw"""
enc(T) :- enc(T, [], _).
enc(V, S0, S) :- var(V), !, ( vidx(S0, V, 0, I) -> S = S0 ; length(S0, I), append(S0, [V], S) ), format("V~w", [I]).
enc(T, S, S) :- T == [], !, write(nil).
enc(T, S, S) :- blob(T, clause), !, write(clref).
enc(T, S, S) :- atom(T), blob(T, text), !, atom_codes(T, Cs), format("a~w", [Cs]).
enc(T, S, S) :- blob(T, _), !, write(blob).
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

"Run swipl on a program file: its output lines."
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

"Call the system predicate `name` on `args`: `(status, answers)`; status `:true`, `:false` or `:exception` (the ball is the answer)."
function kcall(gd::LK.PL_global_data{T}, ld, name::String, args::Vector{T}) where {T}
    proc = LK.isCurrentProcedure(
        sym_key(lk_sym(T, Symbol(name))), length(args), LK.MODULE_system(gd)
    )
    @assert proc !== nothing "no system predicate $name/$(length(args))"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, length(args))
    pvm = LK.PutVarMap()
    for (i, x) in enumerate(args)
        LK.putSlotValue!(ld, a + i, x, pvm)
    end
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    status = :false
    ans = T[]
    rc = LK.PL_next_solution(gd, ld, qid)
    if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        status = :true
        ans = lk_answers(ld, [a + i - 1 for i in 1:length(args)]...)
    elseif rc == LK.PL_S_EXCEPTION
        status = :exception
        ans = T[lk_answer(ld, LK.PL_exception(ld, qid))]
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return status, ans
end

_swipl() = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")

# the kernel runs the program once, on ONE database: the differential compares its lines, the white-box testsets read its clauses back
const _NAMES = ["t_$(id)" for (id, _) in _CASES]
const _TEXT =
    _PROGRAM * join(["t_$(id)(R) :- rset, ( $g -> true ).\n" for (id, g) in _CASES])
const _PATH = joinpath(mktempdir(), "p.pl")
write(_PATH, _TEXT)
const _GD = LK.PL_global_data{_TL}()
const _LD = LK.PL_local_data{_TL}(_GD)
const _KL = kernel_lines(_PATH, _NAMES; gd=_GD, ld=_LD)

# swipl-devel b6869c094 (11.0.4): '$vm_assert'/3 takes only a database reference as a clause reference, so no error of PL_get_clref is pending for
# another first argument and an erased clause fails. 10.1.20 answers type_error(predicate_indicator, Ref), type_error(db_reference, 1) and
# type_error(db_reference, pax42/1). asked of 11.0.4.
@testset "'\$vm_assert'/3 with an erased clause, an integer and a predicate indicator (swipl-devel b6869c094)" begin
    line(n) = _KL[findfirst(==(n), _NAMES) + 1]
    @test line("t_x36") == "t_x36"                                         # no solution
    @test occursin(
        "c$(_codes("type_error"))/2(a$(_codes("predicate_indicator")),i1)", line("t_x41")
    )
    @test occursin(
        "c$(_codes("existence_error"))/2(a$(_codes("vmi")),a$(_codes("no_such_vmi")))",
        line("t_x42")
    )
end

@testset "the kernel runs the program without a Julia error" begin
    @test filter(startswith("julia-error"), _KL) == String[]
end

"The clauses of the predicate `name/arity` of module user, in chain order."
function _chain(gd, name::String, arity::Int=1)
    proc = LK.isCurrentProcedure(sym_key(_tls(name)), arity, LK.MODULE_user(gd))
    proc === nothing && return Any[]
    out = Any[]
    cr = proc.definition.impl_clauses.first_clause
    while cr !== nothing
        push!(out, cr.clause)
        cr = cr.next
    end
    return out
end

"The clause of `name/1` whose first instruction is `H_ATOM a` for the atom `a` (the one the replacing call made)."
function _h_atom_clause(gd, name::String, a::String)
    for cl in _chain(gd, name)
        if length(cl.codes) == 3 && LK.decode(LK.Code(cl, 1)) == LK.H_ATOM &&
            sym_key(cl.literals[LK.atom_literal(cl.codes[2])]) == sym_key(_tls(a))
            return cl
        end
    end
    return nothing
end

@testset "'\$vm_assert'/3 == live swipl, through a program" begin
    if _swipl() === nothing
        @info "VM ASSEMBLER DIFFERENTIAL NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
        @test length(_CASES) >= 80 && allunique(first.(_CASES)) && _CASES[end][1] == "z01"     # the table is whole
        @test _KL[1] == "ok"
    else
        sw = swipl_lines(_PATH, _NAMES)
        @test length(sw) == length(_NAMES) + 1 && sw[1] == "ok"
        @test length(_KL) == length(sw)
        for (k, s) in zip(_KL, sw)
            @test k == s
        end
        # not a vacuous agreement: each kind of answer is in swipl's own lines
        te(f) = "c$(_codes("type_error"))/2(a$(_codes(f))"
        @test count(l -> occursin(te("vmi"), l), sw) == 2                      # x03, x16
        @test count(l -> occursin(te("atomic"), l), sw) == 7                   # x04-x06, x19, x31, x43, x46
        @test count(l -> occursin(te("integer"), l), sw) == 7                  # x10, x13, x17, x25, x34, x39, x44
        @test count(l -> occursin(te("string"), l), sw) == 2                   # x07, x30
        @test count(l -> occursin(te("list"), l), sw) == 2                     # x02, x08
        @test count(l -> occursin(te("float"), l), sw) == 2                    # x11, x33
        @test count(l -> occursin(te("rational"), l), sw) == 2                 # x20, x21
        @test count(l -> occursin(te("predicate_indicator"), l), sw) == 4      # x14, x15, x24, x41
        @test count(l -> occursin(te("db_reference"), l), sw) == 0             # 2 (x41, x42) before b6869c094
        @test count(l -> occursin(te("atom"), l), sw) == 1                     # x22
        @test count(
            l -> occursin("c$(_codes("existence_error"))/2(a$(_codes("vmi"))", l), sw
        ) == 4                                                                 # x01, x29, x32, x42
        @test count(
            l -> occursin("c$(_codes("err"))/2(a$(_codes("instantiation_error"))", l), sw
        ) == 6                                                                 # x23, x26-x28, x37, x38
        @test count(l -> occursin(_codes("not_less_than_zero"), l), sw) == 1   # x12
        @test count(l -> occursin(_codes("representation_error"), l), sw) == 1 # x18
        # the context message of the mpz error is in swipl's own line of x10
        mpz = filter(l -> occursin(_codes("must be an mpz"), l), sw)
        @test first.(split.(mpz, ' ')) == ["t_x10"]
        @test any(l -> l == "t_x40", sw)                                       # a bound Ref: the unification fails, no answer
        @test any(l -> startswith(l, "t_x35 ") && occursin(_codes("true"), l), sw) # a plain atom is a predicate indicator foo/0
        # the instructions read back: the clause as clause/3 gives it, the call as it answers
        @test any(
            l ->
                startswith(l, "t_v01 ") && occursin(_codes("clause"), l) &&
                occursin(_codes("true"), l),
            sw
        )
        @test any(
            l -> startswith(l, "t_v02 ") && occursin("i3", l) && occursin("f1.5", l), sw
        )
        @test any(l -> startswith(l, "t_v04 ") && occursin(_codes("hello"), l), sw)
        @test any(l -> startswith(l, "t_v06 ") && occursin("s$(_codes("ab"))", l), sw)
        @test any(l -> startswith(l, "t_v08 ") && occursin(_codes("g"), l), sw)
        @test any(l -> startswith(l, "t_v10 ") && occursin(_codes("cyclic"), l), sw)   # `S = [S|x]`
        @test any(l -> startswith(l, "t_v17 ") && occursin("i5", l), sw)
        @test any(l -> startswith(l, "t_v18 ") && occursin("q1r3", l), sw)
        @test any(l -> startswith(l, "t_v20 ") && occursin("i3", l), sw)               # the arithmetic function operand
        @test any(l -> startswith(l, "t_v25 ") && occursin("i-7", l), sw)
        @test any(l -> startswith(l, "t_v26 ") && occursin("nil", l), sw)
        # a clause reference replaced IN PLACE (v09: [a,b] -> [z,b], the reference is gone, erase fails; w06, w07: the dynamic and the static)
        @test any(
            l ->
                startswith(l, "t_v09 ") && occursin(_codes("diff"), l) &&
                occursin(_codes("no"), l),
            sw
        )
        @test any(l -> startswith(l, "t_w06 ") && occursin(_codes("z"), l), sw)
        @test any(l -> startswith(l, "t_w07 ") && occursin(_codes("y"), l), sw)
        @test startswith(last(sw), "t_z01 ")
    end
end

@testset "the instructions of a clause the kernel assembled (pl-comp.c vm_compile_instruction)" begin
    gd = _GD
    only1(name, arity=1) = only(_chain(gd, name, arity))
    # pw1: [h_atom(a), i_exitfact] on a/1: i_exitfact sets UNIT_CLAUSE; no variable operand, so both counts are the arity
    cl = only1("pw1")
    @test length(cl.codes) == 3
    @test LK.decode(LK.Code(cl, 1)) == LK.H_ATOM
    @test LK.decode(LK.stepPC(LK.Code(cl, 1))) == LK.I_EXITFACT
    @test sym_key(cl.literals[LK.atom_literal(cl.codes[2])]) == sym_key(_tls("a"))
    @test cl.flags & LK.UNIT_CLAUSE != 0
    @test cl.variables == 1 && cl.prolog_vars == 1
    @test LK.atom_operand_word(cl.codes[2]) != 0             # an atom operand holds its atom word
    # pw2: [h_var(3), i_exitfact]: CA1_VAR counts BOTH (var 3 needs 4 variables), the operand is VAROFFSET(3)
    cl = only1("pw2")
    @test cl.codes[2] == LK.VAROFFSET(3)
    @test cl.variables == 4 && cl.prolog_vars == 4
    # pw3: [i_enter, c_ifthen(6), i_exit]: CA1_CHP counts `variables` only
    cl = only1("pw3")
    @test LK.decode(LK.Code(cl, 1)) == LK.I_ENTER && cl.codes[3] == LK.VAROFFSET(6)
    @test cl.variables == 7 && cl.prolog_vars == 1
    @test cl.flags & LK.UNIT_CLAUSE == 0
    # pw4: [i_enter, b_unify_vc(2, a), i_exit]: the variable operand first, the atom second
    cl = only1("pw4")
    @test cl.codes[3] == LK.VAROFFSET(2) && cl.variables == 3 && cl.prolog_vars == 3
    @test LK.decode(LK.stepPC(LK.Code(cl, 1))) == LK.B_UNIFY_VC
    # (`B_UNIFY_VC` names its literal by the plain index; the packed `atom_operand` is `H_ATOM`'s and `B_ATOM`'s)
    @test sym_key(cl.literals[Int(cl.codes[4])]) == sym_key(_tls("a"))
    # pw5: no operand at all, no unit clause
    cl = only1("pw5")
    @test length(cl.codes) == 2 && cl.flags & LK.UNIT_CLAUSE == 0 && cl.variables == 1
    # pw8: [h_firstvar(2), i_exitfact]: CA1_FVAR counts BOTH, as CA1_VAR does
    cl = only1("pw8")
    @test cl.codes[2] == LK.VAROFFSET(2) && cl.variables == 3 && cl.prolog_vars == 3
    # pa24, pa25: the tagged word of a small integer (`consInt`), as the compiler emits it
    @test only1("pa24").codes[2] == LK.consInt(Int64(7))
    @test only1("pa25").codes[2] == LK.consInt(Int64(-7))
    # pa2: [h_smallint(3), h_float(1.5), i_exitfact] on a/2: the float is a literal
    cl = only1("pa2", 2)
    @test any(l -> kind(l) === GND && lk_value(l) === 1.5, cl.literals)
    @test cl.variables == 2
    # pa3: [h_functor(f/2), ...]: the functor operand holds the arity
    @test LK.functor_arity(only1("pa3").codes[2]) == 2
    # pa5: i_call(true/0): one procedure, true/0
    cl = only1("pa5", 0)
    @test length(cl.procedures) == 1 && cl.procedures[1].definition.arity == 0
    # pa16: [i_enter, i_callm(user, true/0), i_exit]: the module operand is the module's index, then the procedure
    cl = only1("pa16", 0)
    @test cl.codes[3] == LK.code(LK.MODULE_user(gd).index) && length(cl.procedures) == 1
    # a clause reference replaced in place carries the source line and file of the original (w06: src/1, line `_SRC_LINE`; w07: static st/1)
    z = _h_atom_clause(gd, "src", "z")
    @test z !== nothing && z.line_no == _SRC_LINE && z.source_no != 0
    @test z.owner_no == z.source_no || z.owner_no != 0
    y = _h_atom_clause(gd, "st", "y")
    @test y !== nothing && y.line_no == _SRC_LINE + 1 && y.source_no == z.source_no
    # the assembled clause belongs to the predicate named by the reference: pa9's two clauses are on one definition
    cls = _chain(gd, "pa9")
    @test !isempty(cls) && all(c -> c.predicate === cls[1].predicate, cls)
end

@testset "'\$vm_assert'/3: the module's code size and its limit (pl-comp.c:8431-8515)" begin
    gd, ld = _GD, _LD
    m = LK.MODULE_user(gd)
    args = _TL[
        _tpi("pcs", 1), _tlist(_tf("h_atom", _tls("a")), _tls("i_exitfact")),
        mk_var(_TL, LK.fresh_var_keys!(1))
    ]
    before = m.code_size
    st, ans = kcall(gd, ld, "\$vm_assert", args)
    @test st === :true
    ref = ans[3]                                           # the clause reference of pcs/1
    @test m.code_size - before ==
        LK.SIZEOF_PROC + 8 * (LK.sizeofClause(3) + LK.SIZEOF_CREF_CLAUSE)   # bytes
    # at the limit: nothing asserted; also for a predicate indicator the answer is the resource error (swipl-devel b6869c094; before it
    # PL_get_clref's type_error(db_reference), which PL_error does not overrule)
    m.code_limit = 1
    before = m.code_size
    args2 = _TL[
        _tpi("pcl", 1), _tlist(_tf("h_atom", _tls("a")), _tls("i_exitfact")),
        mk_var(_TL, LK.fresh_var_keys!(1))
    ]
    st, ans = kcall(gd, ld, "\$vm_assert", args2)
    m.code_limit = 0
    @test st === :exception
    @test occursin(_codes("resource_error"), enc(ans[1]))
    @test !occursin(_codes("db_reference"), enc(ans[1]))
    @test m.code_size == before + LK.SIZEOF_PROC           # the procedure is made before the clause is refused
    @test isempty(_chain(gd, "pcl"))
    # with a clause reference no older exception is pending: resource_error(program_space), the size and the chain as before
    m.code_limit = 1
    before = m.code_size
    args4 = _TL[
        ref, _tlist(_tf("h_atom", _tls("a")), _tls("i_exitfact")),
        mk_var(_TL, LK.fresh_var_keys!(1))
    ]
    st, ans = kcall(gd, ld, "\$vm_assert", args4)
    m.code_limit = 0
    @test st === :exception
    @test occursin(_codes("resource_error"), enc(ans[1]))
    @test occursin(_codes("program_space"), enc(ans[1]))
    @test m.code_size == before && length(_chain(gd, "pcs")) == 1
    # a limit with room for the clause does not refuse it
    m.code_limit =
        m.code_size + LK.SIZEOF_PROC + 8 * (LK.sizeofClause(3) + LK.SIZEOF_CREF_CLAUSE)
    args3 = _TL[
        _tpi("pcm", 1), _tlist(_tf("h_atom", _tls("a")), _tls("i_exitfact")),
        mk_var(_TL, LK.fresh_var_keys!(1))
    ]
    st, ans = kcall(gd, ld, "\$vm_assert", args3)
    m.code_limit = 0
    @test st === :true && length(_chain(gd, "pcm")) == 1
end

@testset "lookup_vmi, fill_ca1_info (pl-comp.c:8064-8104, :8216)" begin
    # lookup_vmi: the opcode of the table name, the atom of the lower-case name; unknown names and upper-case spellings give nothing
    @test LK.lookup_vmi(_TL, _tls("b_unify_vc")) == LK.B_UNIFY_VC
    @test LK.lookup_vmi(_TL, _tls("h_atom")) == LK.H_ATOM
    @test LK.lookup_vmi(_TL, _tls("i_nop")) == LK.I_NOP
    @test LK.lookup_vmi(_TL, _tls("d_break")) == LK.D_BREAK == LK.code(0)  # the first entry (`for(i=0; ...)`)
    @test LK.lookup_vmi(_TL, _tls("i_exitfact")) == LK.I_EXITFACT
    @test LK.lookup_vmi(_TL, _tls("no_such_vmi")) === nothing
    @test LK.lookup_vmi(_TL, _tls("H_ATOM")) === nothing
    @test LK.lookup_vmi(_TL, _tls("")) === nothing
    n = length(LK._CODE_TABLE)
    @test n > 200
    lastname = Symbol(lowercase(String(LK._CODE_TABLE[n].name)))
    @test LK.lookup_vmi(_TL, _tls(lastname)) == LK.code(n - 1)             # the last entry: `i < I_HIGHEST`
    # every entry is found, by its name, at the first entry that carries it
    for i in 0:(n - 1)
        nm = lowercase(String(LK.codeTable(LK.code(i)).name))
        j = findfirst(c -> lowercase(String(c.name)) == nm, LK._CODE_TABLE)
        @test LK.lookup_vmi(_TL, _tls(nm)) == LK.code(j - 1)
    end
    # fill_ca1_info: `ca1_name` of the C, entry `i` for operand kind `i`
    want = [
        LK.CA1_PROC => "proc", LK.CA1_LPROC => "lproc", LK.CA1_FUNC => "func",
        LK.CA1_DATA => "data", LK.CA1_INTEGER => "integer", LK.CA1_WORD => "int64",
        LK.CA1_FLOAT => "float", LK.CA1_STRING => "string", LK.CA1_MPZ => "mpz",
        LK.CA1_MPQ => "mpq", LK.CA1_MODULE => "module", LK.CA1_VAR => "var",
        LK.CA1_FVAR => "fvar", LK.CA1_CHP => "chp", LK.CA1_FOREIGN => "foreign",
        LK.CA1_CLAUSEREF => "clauseref", LK.CA1_JUMP => "jump", LK.CA1_AFUNC => "afunc",
        LK.CA1_TRIE_NODE => "trie_node"
    ]
    info = LK.fill_ca1_info(_TL)
    @test length(info) == length(want) == 19
    for (k, nm) in want
        @test sym_key(info[Int(k)]) == sym_key(_tls(nm))
    end
    @test allunique(sym_key.(info))
end

@testset "stepDynPC (pl-comp.c:4822): the position after the operands" begin
    codes = fill(LK.code(0), 12)
    # hand values: operands of h_nil 0, h_atom 1, h_string/h_mpz/h_mpq/h_float 1 (the literal index), b_unify_vc 2, c_ifthenelse 2, i_callm 2
    for (op, nops) in (
        (LK.H_NIL, 0), (LK.H_ATOM, 1), (LK.H_STRING, 1), (LK.H_MPZ, 1), (LK.H_MPQ, 1),
        (LK.H_FLOAT, 1), (LK.B_UNIFY_VC, 2), (LK.C_IFTHENELSE, 2), (LK.I_CALLM, 2),
        (LK.I_NOP, 0), (LK.I_EXITFACT, 0)
    )
        @test LK.stepDynPC(LK.Code{_TL}(codes, _TL[], 6), LK.codeTable(op)).pc == 6 + nops
    end
    # the position stays where it is for no operand, and it is the one `stepPC` reaches from the instruction before it
    for i in 0:(length(LK._CODE_TABLE) - 1)
        op = LK.code(i)
        ci = LK.codeTable(op)
        nops = count(!=(0x00), ci.argtype)
        @test LK.stepDynPC(LK.Code{_TL}(codes, _TL[], 6), ci).pc == 6 + nops
        cs = fill(op, 12)
        @test LK.stepDynPC(LK.Code{_TL}(cs, _TL[], 6), ci).pc ==
            LK.stepPC(LK.Code{_TL}(cs, _TL[], 5)).pc
    end
    # the position's vectors are the ones given
    p = LK.stepDynPC(LK.Code{_TL}(codes, _TL[], 6), LK.codeTable(LK.H_ATOM))
    @test p.codes === codes
end

@testset "vm_list (pl-comp.c:7851): \"%-3zd %s\" per instruction" begin
    c(ops...) = LK.code[ops...]
    out(f) = (io=IOBuffer(); f(io); String(take!(io)))
    nop = LK.code(0)
    # the list stops after the first exit instruction when no end is given: `0   h_atom` (offset padded to 3, a space, the name), operand skipped
    codes = c(LK.H_ATOM, nop, LK.I_EXITFACT, LK.H_NIL)
    start = LK.Code{_TL}(codes, _TL[], 1)
    @test out(io -> LK.vm_list(_GD, io, start, nothing)) == "0   h_atom\n2   i_exitfact\n"
    # with an end the list runs to it, over the exit instruction
    @test out(io -> LK.vm_list(_GD, io, start, LK.Code{_TL}(codes, _TL[], 5))) ==
        "0   h_atom\n2   i_exitfact\n3   h_nil\n"
    @test out(io -> LK.vm_list(_GD, io, start, LK.Code{_TL}(codes, _TL[], 3))) ==
        "0   h_atom\n"
    @test out(io -> LK.vm_list(_GD, io, start, start)) == ""
    # offsets count from `start`
    s3 = LK.Code{_TL}(codes, _TL[], 3)
    @test out(io -> LK.vm_list(_GD, io, s3, nothing)) == "0   i_exitfact\n"
    # every exit instruction stops the list, the others do not
    for op in (
        LK.I_EXIT, LK.I_EXITFACT, LK.I_EXITCATCH, LK.I_EXITRESET, LK.I_EXITQUERY,
        LK.I_FEXITDET, LK.I_FEXITNDET, LK.I_FCALLDETVA, LK.I_FREDO, LK.S_TRUSTME, LK.S_LIST
    )
        ci = LK.codeTable(op)
        cs = vcat(LK.code[op], fill(nop, ci.arguments), LK.code[LK.H_NIL])
        nm = lowercase(String(ci.name))
        @test out(io -> LK.vm_list(_GD, io, LK.Code{_TL}(cs, _TL[], 1), nothing)) ==
            "0   $nm\n"
        @test occursin(
            "h_nil",
            out(
                io -> LK.vm_list(
                    _GD,
                    io,
                    LK.Code{_TL}(cs, _TL[], 1),
                    LK.Code{_TL}(cs, _TL[], length(cs) + 1)
                )
            )
        )
    end
    for op in (LK.I_ENTER, LK.I_NOP, LK.H_NIL, LK.I_CUT)
        ci = LK.codeTable(op)
        cs = vcat(LK.code[op], fill(nop, ci.arguments), LK.code[LK.I_EXIT])
        @test occursin(
            "i_exit",
            out(io -> LK.vm_list(_GD, io, LK.Code{_TL}(cs, _TL[], 1), nothing))
        )
    end
    # the offset column is `%-3zd`: two digits get one pad space, three none
    big = vcat(fill(LK.I_NOP, 100), LK.code[LK.I_EXITFACT])
    lines = split(
        out(io -> LK.vm_list(_GD, io, LK.Code{_TL}(big, _TL[], 1), nothing)),
        '\n';
        keepempty=false
    )
    @test length(lines) == 101
    @test lines[1] == "0   i_nop" && lines[11] == "10  i_nop" &&
        lines[101] == "100 i_exitfact"
    # the listing of an assembled clause (pw1): the names of its instructions
    cl = only(_chain(_GD, "pw1"))
    @test out(io -> LK.vm_list(_GD, io, LK.Code(cl, 1), nothing)) ==
        "0   h_atom\n2   i_exitfact\n"
    cl = only(_chain(_GD, "pw3"))
    @test out(io -> LK.vm_list(_GD, io, LK.Code(cl, 1), nothing)) ==
        "0   i_enter\n1   c_ifthen\n3   i_exit\n"
end

@testset "every name carries its marker line" begin
    src = read(joinpath(@__DIR__, "..", "..", "src", "pl-comp.jl"), String)
    for nm in (
        "ca1_name", "fill_ca1_info", "lookup_vmi", "vm_compile_instruction", "vm_compile",
        "\$vm_assert as pl_vm_assert3_va", "stepDynPC", "vm_list"
    )
        @test occursin("# PORT: pl-comp.c $nm\n", src)
    end
end
