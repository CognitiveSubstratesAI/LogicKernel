# ORIGINAL: R2's D1 gate — clause references as blobs (pl-dbref.c), assert/2, asserta/2, assertz/2, erase/1 and the Ref of '$record_clause'/4 against swipl 10.1.19; upstream tests them through Prolog (tests/db/test_dbref.pl, unit assert2), which needs the loader and plunit (R2).
# test/db/test_clause_ref_swipl.jl — D1's gate (audit D-0227 item 6, design evidence/r2/design/flags_rest.md §4 D11):
#   * ROWS, as a program (the pattern of test/files/test_open_close_swipl.jl): each case is a predicate `t_<id>(R)`;
#     the kernel consults the program and enumerates the answers of every `t_<id>/1`, swipl does the same through
#     a driver, and the lines are compared. EVERY expected value is swipl's own answer (the driver runs live). A
#     clause reference is `clref` in the answer lines, and the atom `term_to_atom/2` makes of one is compared by
#     its SHAPE, `<clause>(0x…)`: the address is no value anyone compares. The `assert2` unit of tests/db/test_dbref.pl
#     is rows b01-b04 (bound, erase, double_erase, retract_erase) under those names; the `recorded` unit is D2's;
#   * WHITE-BOX: the clause blob type is registered by the database (its rank below `mutex`, above `stream`), the
#     payload and the clause table, `acquire_clause_blob`/`release_clause_blob` and the `DBREF_CLAUSE` mark,
#     `lookup_clref`/`clause_clref` and their inverse, `PL_get_dbref`/`PL_get_clref`/`PL_is_dbref` on a live, an
#     erased and a foreign term, `erase/1` and the blob form (the payload holds no clause type), the Ref of
#     `'$record_clause'/4` and the clause reference `compiler_warnings/2` carries.
# SINCE D1's second piece (D-0230 item 1) the rows c01-c32 cover clause/3, '$clause'/4 (the bindings list) and '$rule'/3,
# by enumeration and BY REFERENCE (a bound Ref: erased, qualified, static, SSU, a foreign predicate, a stream blob).
# NOT HERE (waits for nth_clause/3 [LB2] and `instance/2`): the Ref of '$record_clause'/4 read by `nth_clause/3`
# (loader_boot.md H7).
using Test, LogicKernel

const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tls(x) = lk_sym(_TL, Symbol(x))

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

# An atom that is a clause reference's written form is compared by its shape: swipl's address and the kernel's differ.
function _norm(line::AbstractString)::String
    return replace(
        String(line),
        r"a\[([0-9,]+)\]" => function (m)
            try
                txt = String(Char.(parse.(Int, split(m[3:(end - 1)], ','))))
                return if occursin(r"^<clause>\(0x[0-9a-f]+\)$", txt)
                    "aclauseform"
                else
                    String(m)
                end
            catch
                return String(m)
            end
        end
    )
end

# ---- the program: swipl's rows (`t_<id>(R)`). `st/1` is static; `d/1` and `e/1` are dynamic and emptied before each row
const _PROGRAM = """
:- dynamic d/1, e/1.
st(1).
rset :- retractall(d(_)), retractall(e(_)).
ex(G, R) :- catch(( G, R = true ), error(E, C), R = err(E, C)).
btype(S, B) :- ( atom(S) -> B = atom ; atomic(S) -> B = atomic ; B = other ).
"""

# (id, goal). `ex/2` returns `true` or `err(Formal, Context)`.
const _CASES = [
    # ---- assert/2, asserta/2, assertz/2: the reference
    ("a01", "assertz(d(1), Ref), btype(Ref, B), R = B"),
    ("a02", "asserta(d(1), Ref), blob(Ref, T), R = T"),
    ("a03", "assert(d(1), Ref), blob(Ref, T), R = T"),
    ("a04", "assertz(d(1), Ref), term_to_atom(Ref, A), R = A"),
    ("a05", "assertz(d(1), R1), assertz(d(1), R2), ( R1 == R2 -> R = same ; R = diff )"),
    (
        "a06",
        "assertz(d(1), R1), R2 = R1, ( R1 == R2 -> R0 = same ; R0 = diff ), copy_term(R1, R3), ( R1 == R3 -> R3o = same ; R3o = diff ), R = R0-R3o"
    ),
    (
        "a07",
        "assertz(d(1), R1), assertz(d(2), R2), ( R1 = R2 -> R = unified ; R = apart )"
    ),
    ("a08", "ex(assertz(d(1), foo), R)"),
    ("a09", "ex(assertz(d(1), 1), R)"),
    ("a10", "ex(asserta(d(1), \"s\"), R)"),
    ("a11", "assertz(d(1), Ref), ex(assertz(d(2), Ref), R)"),
    ("a12", "ex(assertz(_, _), R)"),
    ("a13", "ex(assertz(1, _), R)"),
    ("a14", "ex(asserta((foo :- 1), _), R)"),
    ("a15", "ex(assertz(st(2), _), R)"),
    ("a16", "ex(assert(st(2), _), R)"),
    (
        "a17",
        "asserta(e(1), _), asserta(e(2), _), assertz(e(3), _), findall(X, e(X), L), R = L"
    ),
    (
        "a18",
        "assertz((e(X) :- X > 1), _), ( e(2) -> R0 = yes ; R0 = no ), ( e(1) -> R1 = yes ; R1 = no ), R = R0-R1"
    ),
    (
        "a19",
        "assertz(d(1), Ref), compare(O1, Ref, a), compare(O2, Ref, \"a\"), compare(O3, Ref, 1), compare(O4, Ref, []), compare(O5, Ref, f(x)), compare(O6, Ref, Ref), R = [O1,O2,O3,O4,O5,O6]"
    ),
    (
        "a20",
        "assertz(d(1), Ref), ( atom(Ref) -> A = atom ; A = notatom ), ( atomic(Ref) -> B = atomic ; B = notatomic ), ( callable(Ref) -> C = callable ; C = notcallable ), ( compound(Ref) -> D = compound ; D = notcompound ), ( var(Ref) -> E = var ; E = nonvar ), R = [A,B,C,D,E]"
    ),
    (
        "a21",
        "assertz(d(1), Ref), assertz(e(Ref), _), e(X), ( X == Ref -> R = same ; R = diff )"
    ),
    (
        "a22",
        "assertz(d(1), Ref), findall(Ref, d(_), L), L = [X], ( X == Ref -> R = same ; R = diff )"
    ),
    ("a23", "assertz(d(1), Ref), ex(atom_length(Ref, _), R)"),
    ("a24", "assertz(d(1), Ref), msort([Ref, a, 1, \"s\", f(x), []], L), R = L"),
    ("a25", "assertz(m1:q(1), Ref), blob(Ref, T), erase(Ref), R = T"),
    ("a26", "assertz((e(1) :- true), Ref), erase(Ref), ( e(1) -> R = yes ; R = no )"),
    # ---- erase/1: the assert2 unit of tests/db/test_dbref.pl (b01-b04), and the rest
    ("b01", "ex(assert(d(a), noref), R)"),
    ("b02", "assert(d(a), Ref), erase(Ref), ( d(a) -> R = still ; R = gone )"),
    ("b03", "assert(d(a), Ref), erase(Ref), ( erase(Ref) -> R = again ; R = no )"),
    ("b04", "assert(d(a), Ref), retractall(d(_)), ( erase(Ref) -> R = yes ; R = no )"),
    ("e01", "ex(erase(foo), R)"),
    ("e02", "ex(erase(_), R)"),
    ("e03", "ex(erase(1), R)"),
    ("e04", "ex(erase(\"s\"), R)"),
    ("e05", "ex(erase(f(x)), R)"),
    ("e06", "ex(erase([]), R)"),
    ("e07", "assertz(d(1), Ref), erase(Ref), blob(Ref, T), R = T"),
    ("e08", "assertz(d(1), Ref), erase(Ref), term_to_atom(Ref, A), R = A"),
    (
        "e09",
        "assertz(d(1), Ref), erase(Ref), assertz(d(1), Ref2), ( Ref == Ref2 -> R = same ; R = diff )"
    ),
    ("e10", "assertz(d(1), Ref), retract(d(1)), ( erase(Ref) -> R = yes ; R = no )"),
    ("e11", "assertz(d(1), Ref), erase(Ref), ( retract(d(1)) -> R = yes ; R = no )"),
    (
        "e12",
        "assertz(d(1), _), assertz(d(2), R2), ( d(_), erase(R2), fail ; true ), findall(Y, d(Y), L), R = L"
    ),
    (
        "e13",
        "assertz(e(1), _), assertz(e(2), R2), findall(X, ( e(X), erase(R2) ), L), R = L"
    ),
    (
        "e14",
        "assertz(e(1), R1), assertz(e(2), R2), erase(R1), findall(X, e(X), L1), erase(R2), findall(Y, e(Y), L2), R = L1-L2"
    ),
    (
        "e15",
        "assertz(d(1), R1), assertz(d(2), R2), erase(R2), ( erase(R1) -> A = yes ; A = no ), findall(X, d(X), L), R = A-L"
    ),
    # ---- the Ref of '$record_clause'/4: a clause of a file that is loading in neither system (source File:Line)
    (
        "r01",
        "'\$record_clause'(rs1(1), o, f:3, Ref), blob(Ref, T), R = T"
    ),
    ("r02", "'\$record_clause'(rs2(1), o, f:3, Ref), ex(erase(Ref), R)"),
    (
        "r03",
        "'\$record_clause'(rs3(1), o, f:3, R1), '\$record_clause'(rs4(1), o, f:3, R2), ( R1 == R2 -> R = same ; R = diff )"
    ),
    (
        "r04",
        "( '\$record_clause'(rs5(1), o, f:3, foo) -> R0 = yes ; R0 = no ), ( rs5(1) -> R1 = defined ; R1 = missing ), R = R0-R1"
    ),
    (
        "r05",
        "'\$record_clause'(rs6(1), o, f:3, Ref), ( rs6(X) -> R = X ; R = none ), blob(Ref, _)"
    ),
    ("r06", "ex('\$record_clause'(rs7(1), 1, f:3, _), R)"),
    ("r07", "ex('\$record_clause'(rs8(1), o, 3, _), R)"),
    # boot/init.pl:1887,1901 (`'$open_source'`/`'$close_source'`): a stream blob in a dynamic fact, asserta/2's Ref erased
    (
        "i01",
        "open('/dev/null', read, S), asserta(e(S), Ref), e(X), ( X == S -> R0 = same ; R0 = diff ), erase(Ref), ( e(_) -> R1 = left ; R1 = gone ), close(S), R = R0-R1"
    ),
    # ---- clause/3 and '$clause'/4 (D1, D-0230 item 1): the enumeration, the by-reference search, the bindings list
    (
        "c01",
        "assertz(d(1), R0), clause(d(X), B, Ref), ( Ref == R0 -> S = same ; S = diff ), R = X-B-S"
    ),
    (
        "c02",
        "assertz(d(1), _), assertz(d(2), _), findall(X-B, clause(d(X), B, _), L), R = L"
    ),
    ("c03", "assertz(d(1), Ref), clause(H, B, Ref), R = H-B"),
    ("c04", "assertz((e(X) :- X > 1, d(X)), Ref), clause(H, B, Ref), R = H-B"),
    ("c05", "assertz(d(1), Ref), clause(d(1), B, Ref), R = B"),
    ("c06", "assertz(d(1), Ref), ( clause(d(2), _, Ref) -> R = yes ; R = no )"),
    ("c07", "assertz(m1:q(1), Ref), clause(H, B, Ref), R = H-B"),
    ("c08", "assertz(d(1), Ref), erase(Ref), ( clause(_, _, Ref) -> R = yes ; R = no )"),
    ("c09", "assertz(d(1), Ref), erase(Ref), '\$clause'(H, B, Ref, Bnd), R = H-B-Bnd"),
    (
        "c10",
        "assertz((e(X) :- d(X), d(Y), d(Y)), Ref), '\$clause'(H, B, Ref, Bnd), R = H-B-Bnd"
    ),
    (
        "c11",
        "assertz(d(f(A, B, A)), _), assertz(d(2), _), findall(X-Bnd, '\$clause'(d(X), _, _, Bnd), L), R = L"
    ),
    ("c12", "ex(clause(_, _, foo), R)"),
    ("c13", "ex(clause(_, _, 1), R)"),
    ("c14", "ex(clause(_, _, \"s\"), R)"),
    ("c15", "ex(clause(_, _, _), R)"),
    (
        "c16",
        "assertz(d(1), R1), clause(d(1), true, R2), ( R1 == R2 -> R = same ; R = diff )"
    ),
    ("c17", "clause(st(X), B, Ref), blob(Ref, T), R = X-B-T"),
    ("c18", "ex(clause(atom_length(_, _), _, _), R)"),
    ("c19", "open('/dev/null', read, S), ex(clause(_, _, S), R), close(S)"),
    ("c20", "assertz((e(X) => X > 1), Ref), clause(H, B, Ref), R = H-B"),
    ("c21", "assertz((e(X) => X > 1), Ref), '\$rule'(H, Rule, Ref), R = H-Rule"),
    (
        "c22",
        "assertz(d(1), _), assertz(d(2), _), findall(X-Rule, '\$rule'(d(X), Rule, _), L), R = L"
    ),
    ("c23", "assertz(e(1), Ref), ( clause(d(_), _, Ref) -> R = yes ; R = no )"),
    (
        "c24",
        "assertz(d(1), _), assertz(d(2), R2), findall(X, ( clause(d(X), true, _), erase(R2) ), L), R = L"
    ),
    ("c25", "assertz(m1:q(1), Ref), ( clause(user:q(1), _, Ref) -> R = yes ; R = no )"),
    (
        "c26",
        "assertz(d(1), Ref), assertz(m1:q(1), _), ( clause(m1:d(1), B, Ref) -> R = yes-B ; R = no )"
    ),
    ("c27", "assertz(m1:q(1), Ref), clause(m1:q(X), B, Ref), R = X-B"),
    ("c28", "assertz((e(X) => d(X)), Ref), '\$rule'(e(Y), Rule, Ref), R = Y-Rule"),
    ("c29", "assertz((e(X) :- d(X)), Ref), '\$rule'(e(Y), Rule, Ref), R = Y-Rule"),
    ("c30", "assertz(e(a), Ref), '\$rule'(H, Rule, Ref), R = H-Rule"),
    (
        "c31",
        "assertz(d(1), Ref), clause(d(X), B, Ref), clause(d(Y), B2, Ref), R = X-B-Y-B2"
    ),
    ("c32", "assertz(d(1), Ref), ex(clause(d(1), foo, Ref), R)"),
    ("c33", "assertz(d(1), Ref), ( clause(1:d(1), _, Ref) -> R = yes ; R = no )"),
    ("c34", "assertz(d(1), Ref), clause(Q:d(1), _, Ref), R = Q"),
    (
        "c35",
        "assertz(d0, Ref), H = d0(), ( clause(H, _, Ref) -> R = yes ; R = no )"
    ),
    ("c36", "assertz(d(1), Ref), ( '\$clause'(_, _, Ref, [_, _]) -> R = yes ; R = no )"),
    ("c37", "assertz((e(1) => true), Ref), clause(H, B, Ref), R = H-B"),
    ("c38", "assertz((e(1) => true), Ref), '\$rule'(H, Rule, Ref), R = H-Rule"),
    ("n01", "assertz(d(1), Ref), instance(Ref, T), R = T"),
    ("n02", "assertz((e(X) :- d(X), d(Y)), Ref), instance(Ref, T), R = T"),
    ("n03", "assertz((e(X) => d(X)), Ref), instance(Ref, T), R = T"),
    ("n04", "assertz('?=>'(e(X), (X>0, !, true)), Ref), instance(Ref, T), R = T"),
    ("n05", "assertz('?=>'(e(X), (X>0, X<5, !, true)), Ref), instance(Ref, T), R = T"),
    (
        "n06",
        "assertz('?=>'(e(X), (X>0, X<5, X\\==3, !, true)), Ref), instance(Ref, T), R = T"
    ),
    ("n07", "assertz('?=>'(e(X), true), Ref), instance(Ref, T), R = T"),
    ("n08", "assertz('?=>'(e(X), (X>0, true)), Ref), instance(Ref, T), R = T"),
    ("n09", "assertz('?=>'(e(X), (!, true)), Ref), instance(Ref, T), R = T"),
    ("n10", "assertz('?=>'(e(X), !), Ref), instance(Ref, T), R = T"),
    ("n11", "assertz('?=>'(e(X), (X>0, !, true, !, c)), Ref), instance(Ref, T), R = T"),
    ("n12", "assertz(d(1), Ref), erase(Ref), ( instance(Ref, T) -> R = T ; R = no )"),
    ("n13", "ex(instance(foo, _), R)"),
    ("n14", "ex(instance(_, _), R)"),
    ("n15", "ex(instance(1, _), R)"),
    ("n16", "assertz(d(1), Ref), ( instance(Ref, (d(1) :- true)) -> R = yes ; R = no )"),
    ("n17", "assertz(d(1), Ref), ( instance(Ref, d(1)) -> R = yes ; R = no )"),
    ("n18", "clause(st(X), B, Ref), instance(Ref, T), R = X-B-T"),
    ("n19", "assertz(d(f(A, B, A)), Ref), instance(Ref, T), R = T"),
    (
        "n20",
        "assertz((e(X) => d(X)), Ref), '\$rule'(H, Rule, Ref), instance(Ref, T), R = H-Rule-T"
    ),
    # D1-117 (MUTREFIT D1f, audit D-0452 item 4c): the clause blobs a captured continuation holds (`'$cont$'`'s second argument, pl-cont.c put_environment ->
    # lookup_clref) through instance/2; `call/1` of a conjunction runs a goal clause or a system clause, the plain goal the row's own clause
    (
        "n21",
        "reset(call((shift(x), true)), B, C), C = call_continuation(L), findall(I, (member(K, L), arg(2, K, Ref), ( instance(Ref, T) -> I = T ; I = no )), R0), R = B-R0"
    ),
    (
        "n22",
        "reset((shift(x), true), B, C), C = call_continuation(L), findall(I, (member(K, L), arg(2, K, Ref), ( instance(Ref, T) -> I = T ; I = no )), R0), R = B-R0"
    ),
    # D1-96 (D1F-KILL-1): a UNIT clause whose head is itself a `:-/2`, `=>/2` or `?=>/2` compound is stored with UNIT_CLAUSE, but
    # get_head_and_body_clause reads such a head as a neck and answers the neck's flag, so the clause-type test of clause_ndet's
    # by-reference branch (`(rcl.flags & CLAUSE_TYPE_MASK) != hflags`, upstream pl-comp.c:7561) turns it away. Only a DOUBLY nested head
    # gets past unify_head with the template, so the mutant without the test answers H = (r:-s), B = q where swipl 10.1.20 fails.
    # `blob(Ref, T)` is the non-vacuity: the clause was stored (T = clause), the `no` is clause/3's or '$rule'/3's own refusal.
    (
        "c39",
        "assertz((((r:-s):-q) :- true), Ref), blob(Ref, T), ( clause(H, B, Ref) -> R = T-yes(H-B) ; R = T-no )"
    ),
    (
        "c40",
        "assertz((((r:-s):-q) :- true), Ref), blob(Ref, T), ( '\$rule'(H, Rl, Ref) -> R = T-yes(H-Rl) ; R = T-no )"
    ),
    (
        "c41",
        "assertz((((r=>s)=>q) :- true), Ref), blob(Ref, T), ( clause(H, B, Ref) -> R = T-yes(H-B) ; R = T-no )"
    ),
    (
        "c42",
        "assertz(('?=>'('?=>'(r, s), q) :- true), Ref), blob(Ref, T), ( clause(H, B, Ref) -> R = T-yes(H-B) ; R = T-no )"
    ),
    (
        "c43",
        "assertz((((r=>s)=>q) :- true), Ref), blob(Ref, T), ( '\$rule'(H, Rl, Ref) -> R = T-yes(H-Rl) ; R = T-no )"
    ),
    # LAST: nothing follows (the program's last row)
    ("z01", "assertz(d(1), Ref), blob(Ref, T), R = T")
]

# ---- the kernel's lines: for each case, `<name> <answers>`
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

# ---- the kernel's calls, one built-in at a time (the white-box testsets)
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

@testset "clause references == live swipl, through a program: assert/2, erase/1, '\$record_clause'/4" begin
    if _swipl() === nothing
        @info "CLAUSE REFERENCE DIFFERENTIAL NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
        @test length(_CASES) >= 50 && allunique(first.(_CASES)) && _CASES[end][1] == "z01"     # the table is whole
    else
        names = ["t_$(id)" for (id, _) in _CASES]
        text =
            _PROGRAM *
            join(["t_$(id)(R) :- rset, ( $g -> true ).\n" for (id, g) in _CASES])
        f = joinpath(mktempdir(), "p.pl")
        write(f, text)
        kl = kernel_lines(f, names)
        sw = swipl_lines(f, names)
        @test length(sw) == length(names) + 1 && sw[1] == "ok"
        @test length(kl) == length(sw)
        for (k, s) in zip(kl, sw)
            @test (_norm(k)) == (_norm(s))
        end
        # not a vacuous agreement: each kind of answer is in swipl's own lines
        @test count(l -> occursin("aclauseform", _norm(l)), sw) >= 2             # a04, e08: the written form
        @test count(l -> occursin("clref", l), sw) >= 4                          # a reference inside an answer (a11, a23, a24, r02)
        @test count(l -> occursin(_codes("db_reference"), l), sw) == 11          # e01, e03-e06, c12-c14, c19, n13, n15
        @test count(l -> occursin(_codes("uninstantiation_error"), l), sw) == 5  # a08-a11, b01
        @test count(l -> occursin(_codes("permission_error"), l), sw) >= 3       # a15, a16, r02
        @test count(l -> occursin(_codes("instantiation_error"), l), sw) >= 2    # a12, e02
        @test any(l -> startswith(l, "t_a17 ") && occursin("i2", l), sw)         # asserta's order
        @test any(l -> startswith(l, "t_b02 ") && occursin(_codes("gone"), l), sw)
        @test any(l -> startswith(l, "t_b03 ") && occursin(_codes("no"), l), sw)
        @test count(l -> occursin(_codes("clause"), l), sw) >= 6                 # blob/2 answers: a02, a03, a25, e07, r01, z01
        @test count(l -> occursin("c[61]/2(i0,", l), sw) >= 3                     # the bindings list of '$clause'/4 (c09-c11)
        @test any(
            l -> startswith(l, "t_c02 ") && occursin("i1", l) && occursin("i2", l), sw
        )   # clause/3's enumeration
        @test any(l -> startswith(l, "t_c07 ") && occursin(_codes("m1"), l), sw)   # a qualified head back from a reference
        @test any(l -> startswith(l, "t_c21 ") && occursin(_codes("=>"), l), sw)   # '$rule'/3 by reference: the neck
        @test any(l -> l == "t_c32", sw)                                         # a row that FAILS has a line with no answer
        # D1-96 (c39-c43): swipl's own lines say the clause was stored (the blob type `clause`) and the by-reference read is refused (`no`)
        # for each doubly nested head; a line with an answer `yes(` would be the mutant's
        for n in 39:43
            ls = filter(l -> startswith(l, "t_c$n "), sw)
            @test length(ls) == 1 && occursin(_codes("clause"), only(ls)) &&
                occursin(_codes("no"), only(ls))
            @test !any(l -> occursin(_codes("yes"), l), ls)
        end
        @test count(
            l -> any(
                startswith(l, "t_c$n ") && occursin(_codes("no"), l) for n in (33, 35, 36)
            ),
            sw
        ) == 3   # a head that does not name the clause
        @test any(l -> startswith(l, "t_c34 ") && occursin(_codes("user"), l), sw)     # Q:d(1) unbound: the definition's module
        @test any(
            l ->
                startswith(l, "t_c37 ") && occursin("i1", l) && occursin(_codes("true"), l),
            sw
        )   # an SSU clause with body true
        @test any(l -> startswith(l, "t_c38 ") && occursin(_codes("=>"), l), sw)   # '$rule'/3 of it: the neck
        # instance/2 (rows n01-n20): the clause term, fixup_ssu's answers AS IS (upstream drops a lone guard goal, repeats the goals of three)
        @test any(
            l ->
                startswith(l, "t_n01 ") && occursin(_codes(":-"), l) &&
                occursin(_codes("true"), l),
            sw
        )
        @test any(
            l ->
                startswith(l, "t_n04 ") && occursin(_codes("=>"), l) &&
                !occursin(_codes(">"), l),
            sw
        )   # `X>0` is gone
        @test count(l -> startswith(l, "t_n06 ") && count("c[92,61,61]/2", l) == 2, sw) == 1                   # `X\\==3` twice
        @test any(l -> startswith(l, "t_n12 ") && occursin(_codes("no"), l), sw)                              # an erased clause
        # D1-117's probe rows: the clause blob a continuation holds is a system clause (`'$meta_call'/3`), instance/2 gives it as a clause term
        @test count(
            l ->
                any(startswith(l, "t_$n ") for n in ("n21", "n22")) &&
                occursin(_codes("\$meta_call"), l),
            sw
        ) == 2
        @test startswith(last(sw), "t_z01 ")
    end
end

@testset "the clause blob type is registered by the database, below mutex and above stream (pl-setup.c initDBRef)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    reg = LK._blob_registration(gd.atoms, LK.clause_blob)
    @test reg !== nothing && reg.rank < 0 && reg.padding == 0
    @test reg.atom_name == LK.builtin_atom("clause")                  # ATOM_clause: no new atom
    # a stream blob type is registered at the first stream (S1), after the database: lower rank, sorts first
    LK.lookupBlob(
        gd.atoms, UInt8[1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], 16,
        LK.stream_blob, ld
    )
    sreg = LK._blob_registration(gd.atoms, LK.stream_blob)
    @test sreg.rank < reg.rank
    # the type is the one the registration table holds once (a second registration is a no-op)
    n = length(gd.atoms.types)
    LK.initDBRef!(gd.atoms)
    @test length(gd.atoms.types) == n
end

# MUTREFIT D1f D1-3 (initDBRef! registers nothing) survived the testset above: `PL_global_data{_TL}()` copies the BOOTED template, and the boot's own
# clause references register `clause_blob` lazily (src/pl-atom.jl lookupBlob), so it was registered anyway, only later (rank, below closure's).
# The unbooted database has made no clause reference: initDBRef! (pl-setup.c:146) must have registered record, then clause, initTries!
# (:149) the trie after them and initWrap! (:152) closure after that (each later type ranks one lower: stream < clause < record in swipl
# 10.1.19, D-0230 item 2). TAB1 TR1 added the trie registration between clause and closure, as pl-setup.c does (pin 18168e62): the
# pre-TAB1 expectation "closure directly below clause" was an internal-identity expectation that changed by design (D-0083). swipl cannot
# be asked for a blob type's registration order (the standard order of blobs is observable only per live blob), so this pins the
# order the pin's pl-setup.c gives. TAB1 TX1 added the undo blob (initUndo!, src/pl-undo.jl) between trie and closure, as pl-setup.c:146-155
# does (D-0083, the same kind of change: an internal-identity expectation, the rank chain, by design). The pin's order is record, clause,
# trie, zipper (initZip, pl-zip.c:1480), undo, closure: MUTEX4 put the zipper's registration between trie and undo, so the undo type is
# two ranks below the trie type (the zipper's rank lies between), as the pin's order gives.
@testset "initDBRef! registers the clause blob type in a fresh database, before any clause reference: record, clause, trie, undo, closure ranks (pl-setup.c:146-155)" begin
    gd = LK.setupProlog(_TL)       # the unbooted database: no boot clause has made a reference
    @test isempty(gd.clause_refs) && isempty(gd.clause_serials)
    rreg = LK._blob_registration(gd.atoms, LK.record_blob)
    creg = LK._blob_registration(gd.atoms, LK.clause_blob)
    treg = LK._blob_registration(gd.atoms, LK.trie_blob)
    ureg = LK._blob_registration(gd.atoms, LK.undo_blob)
    wreg = LK._blob_registration(gd.atoms, LK.closure_blob)
    @test rreg !== nothing && creg !== nothing && treg !== nothing && ureg !== nothing &&
        wreg !== nothing
    zreg = LK._blob_registration(gd.atoms, LK.zipper_blob)
    @test zreg !== nothing
    @test creg.rank == rreg.rank - 1 && treg.rank == creg.rank - 1 &&
        zreg.rank == treg.rank - 1 && ureg.rank == zreg.rank - 1 &&
        wreg.rank == ureg.rank - 1
    @test creg.atom_name == LK.builtin_atom("clause")
end

@testset "the payload, the clause table and the mark: lookup_clref, clause_clref, acquire/release" begin
    gd = LK.setupProlog(_TL)       # the unbooted database: the booted copy's clause table holds the boot's clauses (LB4 b2)
    ld = LK.PL_local_data{_TL}(gd)
    v() = mk_var(_TL, LK.fresh_var_keys!(1))
    d(n) = mk_expr(_TL, _TL[_tls("d"), lk_gnd(_TL, n)])
    @test isempty(gd.clause_refs) && isempty(gd.clause_serials)
    st, a1 = kcall(gd, ld, "assertz", _TL[d(1), v()])
    st2, a2 = kcall(gd, ld, "asserta", _TL[d(2), v()])
    @test st === :true && st2 === :true
    r1, r2 = a1[2], a2[2]
    @test is_blob(r1) && is_blob(r2) && blob_type(r1) === :clause &&
        blob_type(r2) === :clause
    @test blob_handle(r1) != blob_handle(r2) && blob_rank(r1) == blob_rank(r2) < 0
    # the table: two clauses, numbered in the order of their first reference; the payload is the number
    @test length(gd.clause_refs) == 2 && length(gd.clause_serials) == 2
    c1, c2 = LK.clause_clref(gd, r1), LK.clause_clref(gd, r2)
    @test c1 isa LK.Clause{_TL} && c2 isa LK.Clause{_TL} && c1 !== c2
    @test gd.clause_refs[1] === c1 && gd.clause_refs[2] === c2
    @test gd.clause_serials[c1] == 1 && gd.clause_serials[c2] == 2
    at1 = LK.atomValue(gd.atoms, blob_handle(r1))
    @test at1.type === LK.clause_blob && at1.name == LK._clref_bytes(1) &&
        length(at1.name) == 8
    # one atom per clause: looking it up again gives the same blob, no new table entry
    @test blob_handle(LK.lookup_clref(gd, c1)) == blob_handle(r1)
    @test sym_key(LK.lookup_clref(gd, c2)) == sym_key(r2)
    @test length(gd.clause_refs) == 2
    # the clause is the one asserted: `d(1)` was added at the end, `d(2)` at the start of the same predicate
    @test c1.predicate === c2.predicate
    @test c1.predicate.impl_clauses.first_clause.clause === c2
    @test c1.predicate.impl_clauses.last_clause.clause === c1
    # 10.1.21 (values from the C; the installed swipl is 10.1.20): the order of two references is their payload's, and a clause of a
    # thread-local predicate whose definition is not this thread's gives a permission error
    w1, w2 = blob_handle(r1), blob_handle(r2)
    @test LK.compare_dbref(ld, w1, w2) == -1 && LK.compare_dbref(ld, w2, w1) == 1 &&
        LK.compare_dbref(ld, w1, w1) == 0
    @test LK.clause_blob.compare === LK.compare_dbref &&
        LK.record_blob.compare === LK.compare_dbref
    let d = c1.predicate, t = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, t, r1)
        @test !LK.foreignLocalClause(gd, ld, c1)
        @test LK.PL_get_dbref(gd, ld, t) == (LK.DB_REF_CLAUSE, c1) &&
            LK.PL_get_clref(gd, ld, t) == (1, c1)
        d.flags |= LK.P_LOCALISED
        shared, d.shared = d.shared, 0                         # `local_tid`: the instance of no thread (SYNC 11.0.4: 3e6d374f2)
        @test LK.foreignLocalClause(gd, ld, c1)                # no definition of this thread
        @test LK.PL_get_dbref(gd, ld, t) === nothing && LK.PL_exception(ld, 0) != 0
        LK.PL_clear_exception(ld)
        @test LK.PL_get_clref(gd, ld, t) == (0, nothing) && LK.PL_exception(ld, 0) != 0
        # the procedure is gone from its module: the clause is foreign too (pl-dbref.c foreignLocalClause, `!proc`)
        let procs = gd.modules[d.module_].procedures, key = (sym_key(d.name), d.arity)
            proc = procs[key]
            delete!(procs, key)
            @test LK.foreignLocalClause(gd, ld, c1)
            procs[key] = proc
        end
        # swipl 11.1.0, clause/3, instance/2, erase/1 and nth_clause/3 of another thread's clause: permission_error(access, thread_local_clause, Ref)
        formal = child(lk_answer(ld, LK.PL_exception(ld, 0)), 2)
        @test [sym_text(child(formal, i)) for i in 1:3] ==
            ["permission_error", "access", "thread_local_clause"]
        @test sym_key(child(formal, 4)) == sym_key(r1)
        LK.PL_clear_exception(ld)
        d.shared = ld.thread_info.pl_tid
        @test !LK.foreignLocalClause(gd, ld, c1)
        d.flags &= ~LK.P_LOCALISED
        d.shared = shared
    end
    # the mark: set by the first reference (`acquire_clause_blob`), cleared by `release_clause_blob`
    @test (c1.flags & LK.DBREF_CLAUSE) != 0 && (c2.flags & LK.DBREF_CLAUSE) != 0
    @test LK.release_clause_blob(gd, c1) === true
    @test (c1.flags & LK.DBREF_CLAUSE) == 0 && (c2.flags & LK.DBREF_CLAUSE) != 0
    LK.lookup_clref(gd, c1)                                    # the atom exists: found, not created, so no acquire
    @test (c1.flags & LK.DBREF_CLAUSE) == 0
    LK.acquire_clause_blob(gd, r1)
    @test (c1.flags & LK.DBREF_CLAUSE) != 0
    # a term that is no clause blob names no clause: a text atom, `[]`, a number, a blob of another type
    @test LK.clause_clref(gd, _tls(:clause)) === nothing
    @test LK.clause_clref(gd, mk_nil(_TL)) === nothing
    @test LK.clause_clref(gd, lk_gnd(_TL, 1)) === nothing
    otype = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "d1_other")
    ow, _ = LK.lookupBlob(gd.atoms, UInt8[1, 0, 0, 0, 0, 0, 0, 0], 8, otype)
    @test LK.clause_clref(gd, LK._blob_term!(gd.atoms, gd.atom_symbols, _TL, ow)) ===
        nothing
    # the mutex blob type is another type with the same payload shape: not a clause
    sw, _ = LK.lookupBlob(gd.atoms, UInt8[1, 0, 0, 0, 0, 0, 0, 0], 8, LK.mutex_blob)
    @test LK.clause_clref(gd, LK._blob_term!(gd.atoms, gd.atom_symbols, _TL, sw)) ===
        nothing
end

@testset "PL_get_dbref, PL_get_clref and PL_is_dbref: a live clause, an erased one, and what is no reference" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    v() = mk_var(_TL, LK.fresh_var_keys!(1))
    d(n) = mk_expr(_TL, _TL[_tls("d"), lk_gnd(_TL, n)])
    st, a1 = kcall(gd, ld, "assertz", _TL[d(1), v()])
    @test st === :true
    r1 = a1[2]
    c1 = LK.clause_clref(gd, r1)
    ref(x) =
        (t=LK.PL_new_term_refs(ld, 1); LK.putSlotValue!(ld, t + 1, x, LK.PutVarMap()); t)
    t = ref(r1)
    @test LK.PL_is_dbref(gd, ld, t)
    got = LK.PL_get_dbref(gd, ld, t)
    @test got !== nothing && got[1] == LK.DB_REF_CLAUSE && got[2] === c1
    rc, cl = LK.PL_get_clref(gd, ld, t)
    @test rc == 1 && cl === c1
    # not a reference: PL_get_dbref and PL_get_clref raise type_error(db_reference, T) (context: none, outside a query)
    for bad in (_tls(:foo), lk_gnd(_TL, "s"), mk_nil(_TL))
        tb = ref(bad)
        @test LK.PL_get_dbref(gd, ld, tb) === nothing
        ball = lk_answer(ld, LK.PL_exception(ld, 0))
        @test occursin(
            "c" * _codes("type_error") * "/2(a" * _codes("db_reference") * ",", enc(ball)
        )
        LK.PL_clear_exception(ld)
        @test LK.PL_get_clref(gd, ld, tb) == (0, nothing)
        ball = lk_answer(ld, LK.PL_exception(ld, 0))
        @test occursin(
            "c" * _codes("type_error") * "/2(a" * _codes("db_reference") * ",", enc(ball)
        )
        LK.PL_clear_exception(ld)
    end
    tv = ref(v())                                             # an unbound variable: instantiation_error
    @test LK.PL_get_dbref(gd, ld, tv) === nothing
    @test occursin(
        _codes("instantiation_error"), enc(lk_answer(ld, LK.PL_exception(ld, 0)))
    )
    LK.PL_clear_exception(ld)
    # …and PL_is_dbref is false, quietly
    @test !LK.PL_is_dbref(gd, ld, ref(_tls(:clause)))
    @test !LK.PL_is_dbref(gd, ld, ref(lk_gnd(_TL, 1)))
    @test !LK.PL_is_dbref(gd, ld, ref(v()))
    # the clause is erased (by erase/1): PL_get_clref says -1 and keeps the clause, PL_get_dbref is NULL (no error)
    st, _ = kcall(gd, ld, "erase", _TL[r1])
    @test st === :true && (c1.flags & LK.CL_ERASED) != 0
    t = ref(r1)                                               # kcall closed its frame: a new reference to the same blob
    rc, cl = LK.PL_get_clref(gd, ld, t)
    @test rc == -1 && cl === c1
    @test LK.PL_get_dbref(gd, ld, t) === nothing
    @test LK.PL_is_dbref(gd, ld, t)                                  # still a clause blob: erased clauses are named
    # erase/1 of it again fails; of a non-reference raises; the mark is still set (no release without atom GC)
    @test first(kcall(gd, ld, "erase", _TL[r1])) === :false
    @test first(kcall(gd, ld, "erase", _TL[_tls(:foo)])) === :exception
    @test first(kcall(gd, ld, "erase", _TL[lk_gnd(_TL, "s")])) === :exception
    @test (c1.flags & LK.DBREF_CLAUSE) != 0
end

@testset "erase/1 of a clause of a static predicate: permission_error(clause, erase, Ref), context erase/1" begin
    gd = LK.setupProlog(_TL)       # the unbooted database: the booted copy's clause table holds the boot's clauses (LB4 b2)
    ld = LK.PL_local_data{_TL}(gd)
    v() = mk_var(_TL, LK.fresh_var_keys!(1))
    src(f, l) = mk_expr(_TL, _TL[_tls(":"), _tls(f), lk_gnd(_TL, l)])
    # the consult path of '$record_clause'/4 defines a STATIC predicate; its Ref is a clause blob
    st, a = kcall(
        gd, ld, "\$record_clause",
        _TL[mk_expr(_TL, _TL[_tls("rs"), lk_gnd(_TL, 1)]), _tls(:o), src("f", 3), v()]
    )
    @test st === :true && is_blob(a[4]) && blob_type(a[4]) === :clause
    cl = LK.clause_clref(gd, a[4])
    @test cl isa LK.Clause{_TL} && (cl.predicate.flags & LK.P_DYNAMIC) == 0 &&
        (cl.flags & LK.DBREF_CLAUSE) != 0
    st, ball = kcall(gd, ld, "erase", _TL[a[4]])
    @test st === :exception
    e = enc(ball[1])
    @test occursin(
        "c" * _codes("permission_error") * "/3(a" * _codes("clause") * ",a" *
        _codes("erase") * ",clref)",
        e
    )
    @test occursin("c" * _codes("/") * "/2(a" * _codes("erase") * ",i1)", e)       # context(erase/1, _): not system:erase/1
    @test (cl.flags & LK.CL_ERASED) == 0                                          # nothing was erased
    # the Ref is not unified when it is bound to something else: the clause is added, the call fails (pl-comp.c record_clause)
    st, _ = kcall(
        gd, ld, "\$record_clause",
        _TL[
            mk_expr(_TL, _TL[_tls("rs"), lk_gnd(_TL, 2)]), _tls(:o), src("f", 3), _tls(:foo)
        ]
    )
    @test st === :false
    nclauses = length(gd.clause_refs)
    @test nclauses == 2                                                           # the failing call made its blob too (PL_unify_clref looks it up first)
    # /3 makes no reference
    st, _ = kcall(
        gd, ld, "\$record_clause",
        _TL[mk_expr(_TL, _TL[_tls("rs"), lk_gnd(_TL, 3)]), _tls(:o), src("f", 3)]
    )
    @test st === :true && length(gd.clause_refs) == nclauses
end

@testset "assert/2: the clause blob is an atom, the payload holds no clause type" begin
    T0 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
    gd = LK.PL_global_data{T0}()
    ld = LK.PL_local_data{T0}(gd)
    v() = mk_var(T0, LK.fresh_var_keys!(1))
    st, a = kcall(
        gd, ld, "assertz", T0[mk_expr(T0, T0[lk_sym(T0, :d), lk_gnd(T0, 1)]), v()]
    )
    @test st === :true && is_blob(a[2]) && blob_type(a[2]) === :clause
    st, _ = kcall(gd, ld, "erase", T0[a[2]])
    @test st === :true
    st, _ = kcall(gd, ld, "erase", T0[a[2]])
    @test st === :false
end

@testset "compiler_warnings/2 carries the clause reference (pl-comp.c PL_put_clref)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    path = joinpath(mktempdir(), "w.pl")
    write(path, "p(_X, _X).\n")                                      # a singleton-marked variable twice: the `multiton` warning
    st, ball, msgs = lk_load_file_messages!(gd, ld, path)
    @test st === :ok
    ws = [
        m for (k, m) in msgs if kind(m) === EXPR && kind(child(m, 1)) === SYM &&
            !is_blob(child(m, 1)) && sym_text(child(m, 1)) == "compiler_warnings"
    ]
    @test length(ws) == 1
    cref = child(ws[1], 2)
    @test is_blob(cref) && blob_type(cref) === :clause
    cl = LK.clause_clref(gd, cref)
    @test cl isa LK.Clause{_TL} && (cl.flags & LK.DBREF_CLAUSE) != 0
    @test cl.predicate ===
        LK.isCurrentProcedure(sym_key(_tls("p")), 2, LK.MODULE_user(gd)).definition
end

# D1-118 (MUTREFIT D1f, audit D-0452 item 4b): instance/2 of a clause that a RELOAD has erased at the reload generation. Since LB6a `visibleClause` reads the
# reload generation, and `startReconsultFile` sets `generation_erased` on the file's old clauses WITHOUT CL_ERASED (pl-srcfile.c:933-935), so
# PL_get_dbref still hands the clause over; only the visibility test of pl-rec.c instance/2 turns it away. The kernel's Prolog level cannot reconsult yet
# (LB6b: `load_file!` refuses the second consult), so the reload is started by hand, as test_reload_blocks_swipl.jl does; swipl's own answer comes from
# a live swipl that really reconsults the file, with a directive at the TOP of the reloaded file (it runs before the clause is re-added and matched to the old one).
const _RL_FILE = "p(1).\np(2) :- true.\n"
const _RL_SWIPL = raw"""
:- dynamic held/1, seen/1.
probe(Tag) :- held(R), ( instance(R, _) -> S = yes ; S = no ), assertz(seen(Tag-S)).
write_file(F, Text) :- open(F, write, S), write(S, Text), close(S).
main(F) :-
    write_file(F, 'p(1).\np(2) :- true.\n'),
    consult(F), clause(p(1), true, R), assertz(held(R)),
    probe(before),
    write_file(F, ':- ( user:held(R), ( instance(R, _) -> S = yes ; S = no ) -> assertz(user:seen(during-S)) ; true ).\np(1).\np(2) :- true.\n'),
    consult(F),
    probe(after),
    forall(seen(S), ( print(S), nl )).
"""

@testset "D1-118: instance/2 of an old clause during a reload is false (visibleClause reads the reload generation); true before and after, == live swipl" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    d = realpath(mktempdir())
    f = joinpath(d, "r.pl")
    write(f, _RL_FILE)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    sf = LK.lookupSourceFile(gd, lk_sym(_TL, Symbol(f)), false)
    @test sf !== nothing
    v() = mk_var(_TL, LK.fresh_var_keys!(1))
    p1 = mk_expr(_TL, _TL[_tls("p"), lk_gnd(_TL, 1)])
    st, a = kcall(gd, ld, "clause", _TL[p1, _tls("true"), v()])
    @test st === :true && is_blob(a[3]) && blob_type(a[3]) === :clause
    ref = a[3]
    old = LK.clause_clref(gd, ref)::LK.Clause{_TL}
    # before the reload: the clause is live and instance/2 answers it
    @test old.generation_erased == LK.GEN_MAX && (old.flags & LK.CL_ERASED) == 0
    st, a = kcall(gd, ld, "instance", _TL[ref, v()])
    @test st === :true
    inst_before = enc(a[2])
    @test occursin("c" * _codes(":-") * "/2(", inst_before)
    # during the reload: erased at the reload generation but not CL_ERASED, so PL_get_dbref still gives the clause; the visibility test turns it away
    @test LK.startReconsultFile(gd, ld, sf)
    st_during = :unset
    try
        @test ld.reload_generation != LK.GEN_INVALID &&
            old.generation_erased == ld.reload_generation
        @test (old.flags & LK.CL_ERASED) == 0
        st_during, _ = kcall(gd, ld, "instance", _TL[ref, v()])
    finally
        ld.reload_generation = LK.GEN_INVALID      # what endReconsult does to the values startReconsultFile writes
        ld.reload_nesting = 0
    end
    @test st_during === :false
    # the reload over: visible again
    st, a = kcall(gd, ld, "instance", _TL[ref, v()])
    @test st === :true && enc(a[2]) == inst_before
    # swipl really reconsults the file: the same three verdicts
    if _swipl() === nothing
        @info "D1-118 RELOAD DIFFERENTIAL NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        sw = joinpath(d, "sw.pl")
        write(
            sw,
            _RL_SWIPL * ":- initialization((main('" * joinpath(d, "s.pl") * "'), halt)).\n"
        )
        out = read(pipeline(`swipl -q $sw`; stderr=devnull), String)
        @test Set(split(chomp(out), '\n'; keepempty=false)) ==
            Set(["before-yes", "during-no", "after-yes"])
    end
end
