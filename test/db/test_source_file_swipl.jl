# ORIGINAL: R2's LB2 gate — the source-file predicates of pl-srcfile.c ('$source_file'/2, '$source_file_predicates'/2, '$time_source_file'/3, '$source_file_property'/3, '$set_source_file'/3, '$start_consult'/2, '$end_consult'/1, '$fixup_reconsult'/1) and system mode against swipl 10.1.19; upstream tests them through Prolog (boot/init.pl's loader), which needs the loader (R2).
# test/db/test_source_file_swipl.jl — LB2's gate (audit D-0244, design evidence/r2/design/loader_boot.md §2.6, §3.2, §5 H5/H7/H10):
#   * ROWS, as a program (the pattern of test/db/test_clause_ref_swipl.jl): each case is a predicate `t_<id>(R)`; the kernel
#     consults the program and enumerates the answers of every `t_<id>/1`, swipl does the same through a driver, and the lines
#     are compared. EVERY expected value is swipl's own answer (the driver runs live). `@FILE@` in a goal is the program's path
#     (the source file's name in both systems), so the two systems ask about the same file;
#   * WHITE-BOX: what swipl cannot be asked — the module
#     list of a source file, the start and end of a reconsult by `'$start_consult'`/`'$end_consult'`, and system mode (H5: `access_level`, the P_LOCKED / HIDE_CHILDS
#     bits of a predicate defined in system mode, `isStaticSystemProcedure`).
# NOT HERE: `nth_clause/3` and `'$get_clause_attribute'/3` rows (test/db/test_nth_clause_swipl.jl), the module sites
# (`exportProcedureSource`, `setMetapredicateSource`: after MOD4, loader_boot.md §3.4 L3/L4), a reconsult (test/files/test_reload_swipl.jl).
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


# ---- the program: swipl's rows (`t_<id>(R)`). foo/1, bar/1, baz/0 are defined in that order; d/1 is declared dynamic first.
const _PROGRAM = """
:- dynamic d/1.
foo(1).
foo(2).
bar(1).
baz :- foo(_).
mem(X, [X|_]).
mem(X, [_|T]) :- mem(X, T).
ex(G, R) :- catch(( G, R = true ), error(E, C), R = err(E, C)).
keep(L, L1) :- findall(P, ( mem(P, L), P = user:H, functor(H, N, _), mem(N, [foo,bar,baz,d]) ), L1).
:- dynamic sloc/2.
:- source_location(F, L), assertz(sloc(F, L)).
"""

# (id, goal). `ex/2` returns `true` or `err(Formal, Context)`. `@FILE@` is the program's path.
const _CASES = [
    # ---- '$source_file'/2: not transparent (the table's flags win over PRED_IMPL's), unknown module names mean `user`
    ("s01", "'\$source_file'(user:foo(_), F), ( F == '@FILE@' -> R = same ; R = F )"),
    ("s02", "( '\$source_file'(foo(_), F) -> R = F ; R = fails )"),
    ("s03", "'\$source_file'(nomod:foo(_), F), ( F == '@FILE@' -> R = same ; R = F )"),
    ("s04", "( '\$source_file'(user:nothere(_), F) -> R = F ; R = fails )"),
    ("s05", "'\$source_file'(user:d(_), F), ( F == '@FILE@' -> R = same ; R = F )"),
    ("s06", "'\$source_file'(user:baz, F), ( F == '@FILE@' -> R = same ; R = F )"),
    ("s07", "ex('\$source_file'(_, _), R)"),
    ("s08", "ex('\$source_file'(1, _), R)"),
    ("s09", "ex('\$source_file'(user:\"s\", _), R)"),
    ("s10", "( '\$source_file'(user:foo(_), 3) -> R = yes ; R = no )"),
    ("s11", "( '\$source_file'(system:atom_length(_, _), F) -> R = F ; R = fails )"),
    (
        "s12",
        "'\$source_file'(user:foo(_), F), '\$source_file'(user:bar(_), F2), ( F == F2 -> R = same ; R = diff )"
    ),
    ("s13", "( '\$source_file'(user:foo(_), '@FILE@') -> R = yes ; R = no )"),
    ("s14", "ex('\$source_file'(user:(foo/1), _), R)"),
    # ---- '$source_file_predicates'/2: the newest predicate first
    ("p01", "'\$source_file_predicates'('@FILE@', L), keep(L, L1), R = L1"),
    ("p02", "( '\$source_file_predicates'('/no/such/file', L) -> R = L ; R = fails )"),
    ("p03", "ex('\$source_file_predicates'(_, _), R)"),
    ("p04", "ex('\$source_file_predicates'(1, _), R)"),
    ("p05", "( '\$source_file_predicates'('@FILE@', [_]) -> R = yes ; R = no )"),
    ("p06", "'\$source_file_predicates'('@FILE@', L), length(L, N), N > 10, R = many"),
    ("p07", "'\$source_file_predicates'('@FILE@', [user:H|_]), functor(H, N, A), R = N/A"),
    ("p08", "'\$source_file_predicates'('@FILE@', L), mem(user:foo(X), L), var(X), R = ok"),
    ("p09", "( '\$source_file_predicates'('@FILE@', foo) -> R = yes ; R = no )"),
    # ---- '$time_source_file'/3: non-deterministic
    (
        "t01",
        "findall(Ty-K, ( '\$time_source_file'('@FILE@', T, Ty), ( float(T) -> K = flt ; K = int ) ), L), R = L"
    ),
    ("t02", "findall(x, '\$time_source_file'('@FILE@', _, _), L), length(L, N), R = N"),
    ("t03", "findall(F, ( '\$time_source_file'(F, _, user), F == '@FILE@' ), L), R = L"),
    ("t04", "( '\$time_source_file'(_, _, _), ! ; true ), R = ok"),
    ("t05", "( '\$time_source_file'('/no/such', _, _) -> R = yes ; R = no )"),
    ("t06", "( '\$time_source_file'('@FILE@', 0, _) -> R = yes ; R = no )"),
    ("t07", "( '\$time_source_file'('@FILE@', _, system) -> R = yes ; R = no )"),
    ("t08", "'\$time_source_file'('@FILE@', T, _), T > 0, R = positive"),
    ("t09", "findall(F, ( '\$time_source_file'(F, _, _), F == '@FILE@' ), L), R = L"),
    # ---- '$source_file_property'/3
    ("f01", "'\$source_file_property'('@FILE@', load_count, V), R = V"),
    ("f02", "'\$source_file_property'('@FILE@', reloading, V), R = V"),
    ("f03", "'\$source_file_property'('@FILE@', number_of_clauses, V), R = V"),
    ("f04", "'\$source_file_property'('@FILE@', resource, V), R = V"),
    ("f05", "'\$source_file_property'('@FILE@', from_state, V), R = V"),
    (
        "f06",
        "'\$source_file_property'('@FILE@', loaded, V), ( float(V) -> R = flt ; R = V )"
    ),
    ("f07", "'\$source_file_property'('@FILE@', loaded, V), V > 0, R = positive"),
    ("f08", "ex('\$source_file_property'('@FILE@', nope, _), R)"),
    ("f09", "ex('\$source_file_property'('@FILE@', 1, _), R)"),
    ("f10", "ex('\$source_file_property'(_, load_count, _), R)"),
    ("f11", "ex('\$source_file_property'(1, load_count, _), R)"),
    ("f12", "ex('\$source_file_property'('@FILE@', _, _), R)"),
    ("f13", "'\$source_file_property'('/no/such/file', load_count, V), R = V"),
    ("f14", "'\$source_file_property'('/no/such/file', number_of_clauses, V), R = V"),
    ("f15", "'\$source_file_property'('/no/such/file', resource, V), R = V"),
    ("f16", "'\$source_file_property'('/no/such/file', from_state, V), R = V"),
    ("f17", "'\$source_file_property'('/no/such/file', reloading, V), R = V"),
    ("f18", "ex('\$source_file_property'('/no/such/file', nope, _), R)"),
    ("f19", "( '\$source_file_property'('@FILE@', load_count, 2) -> R = yes ; R = no )"),
    ("f20", "( '\$source_file_property'('@FILE@', resource, true) -> R = yes ; R = no )"),
    ("f21", "'\$source_file_property'('@FILE@', number_of_clauses, V), V > 20, R = many"),
    # f22/f23: `loaded` of a file that is not known FAILS (swipl 10.1.20, c6087acb: `sf && sf->ltime != 0.0 ? unify : false`; 10.1.19 read through the NULL sf and died)
    (
        "f22",
        "( '\$source_file_property'('/no/such/file', loaded, V) -> R = V ; R = fails )"
    ),
    (
        "f23",
        "( '\$source_file_property'('/no/such/file', loaded, 0.0) -> R = yes ; R = no )"
    ),
    # ---- '$set_source_file'/3
    (
        "g01",
        "'\$set_source_file'('@FILE@', resource, true), '\$source_file_property'('@FILE@', resource, V), '\$set_source_file'('@FILE@', resource, false), '\$source_file_property'('@FILE@', resource, V2), R = V-V2"
    ),
    ("g02", "ex('\$set_source_file'('/no/such/file', resource, true), R)"),
    ("g03", "ex('\$set_source_file'('@FILE@', resource, maybe), R)"),
    ("g04", "ex('\$set_source_file'('@FILE@', load_count, 1), R)"),
    ("g05", "ex('\$set_source_file'(_, resource, true), R)"),
    ("g06", "ex('\$set_source_file'('@FILE@', _, true), R)"),
    ("g07", "ex('\$set_source_file'('/no/such/file', load_count, 1), R)"),
    ("g08", "ex('\$set_source_file'('@FILE@', resource, _), R)"),
    ("g09", "ex('\$set_source_file'(1, resource, true), R)"),
    (
        "g10",
        "'\$set_source_file'('@FILE@', resource, on), '\$source_file_property'('@FILE@', resource, V), '\$set_source_file'('@FILE@', resource, off), R = V"
    ),
    # ---- '$start_consult'/2, '$end_consult'/1, '$fixup_reconsult'/1 (each row its own file: a reconsult is test_reload_swipl.jl's)
    (
        "c01",
        "'\$start_consult'('/no/such/a', 0), '\$source_file_property'('/no/such/a', load_count, V), R = V"
    ),
    (
        "c02",
        "'\$start_consult'('/no/such/b', 1.5), findall(T, '\$time_source_file'('/no/such/b', T, _), L), R = L"
    ),
    (
        "c03",
        "'\$start_consult'('/no/such/c', 0), findall(T, '\$time_source_file'('/no/such/c', T, _), L), R = L"
    ),
    ("c04", "ex('\$start_consult'('/no/such/d', a), R)"),
    ("c05", "ex('\$start_consult'(_, 0), R)"),
    (
        "c06",
        "'\$start_consult'('/no/such/e', 5), findall(T, '\$time_source_file'('/no/such/e', T, _), L), R = L"
    ),
    ("c07", "( '\$end_consult'('/no/such/never') -> R = yes ; R = no )"),
    (
        "c08",
        "'\$start_consult'('/no/such/f', 0), ( '\$fixup_reconsult'('/no/such/f') -> R = yes ; R = no )"
    ),
    ("c09", "( '\$fixup_reconsult'('/no/such/never') -> R = yes ; R = no )"),
    (
        "c10",
        "'\$start_consult'('/no/such/g', 0), ( '\$end_consult'('/no/such/g') -> R = yes ; R = no )"
    ),
    ("c11", "ex('\$start_consult'(1, 0), R)"),
    ("c12", "ex('\$end_consult'(_), R)"),
    ("c13", "ex('\$fixup_reconsult'(1), R)"),
    (
        "c14",
        "'\$start_consult'('/no/such/h', 0), '\$source_file_property'('/no/such/h', loaded, V), ( float(V) -> R = flt ; R = V )"
    ),
    (
        "c15",
        "'\$start_consult'('/no/such/i', 0), findall(Ty, '\$time_source_file'('/no/such/i', _, Ty), L), R = L"
    ),
    (
        "c16",
        "'\$start_consult'('/no/such/j', 0), '\$source_file_property'('/no/such/j', number_of_clauses, V), R = V"
    ),
    # ---- '$start_aux'/2 and '$end_aux'/2 (pl-comp.c:5197; each row its own file; every $end_aux follows a $start_aux, as the loader does)
    ("a01", "'\$start_aux'('/no/such/a01', C), '\$end_aux'('/no/such/a01', C), R = C"),
    (
        "a02",
        "'\$start_aux'('/no/such/a02', _), '\$end_aux'('/no/such/a02', user:foo/1), '\$start_aux'('/no/such/a02', C), '\$end_aux'('/no/such/a02', C), R = C"
    ),
    # a06/a12 (an end_aux whose PI is no PI) are NOT rows: swipl leaves the error pending past the false return (it surfaces in a later
    # foreign call, "did not clear exception"); the kernel raises it at once.
    (
        "a03",
        "'\$start_aux'('/no/such/a03', _), '\$end_aux'('/no/such/a03', user:nothere/0), '\$start_aux'('/no/such/a03', C), '\$end_aux'('/no/such/a03', C), R = C"
    ),
    ("a04", "ex('\$start_aux'(_, _), R)"),
    ("a05", "ex('\$start_aux'(1, _), R)"),
    (
        "a07",
        "'\$start_aux'('/no/such/a07', _), '\$end_aux'('/no/such/a07', user:foo/1), '\$start_aux'('/no/such/a07', C), '\$end_aux'('/no/such/a07', []), '\$start_aux'('/no/such/a07', C2), '\$end_aux'('/no/such/a07', C2), R = C-C2"
    ),
    (
        "a08",
        "'\$start_aux'('/no/such/a08', _), '\$end_aux'('/no/such/a08', foo/1), '\$start_aux'('/no/such/a08', C), '\$end_aux'('/no/such/a08', C), R = C"
    ),
    (
        "a09",
        "'\$start_aux'('/no/such/a09', _), '\$end_aux'('/no/such/a09', []), ( '\$start_aux'('/no/such/a09', user:foo/1) -> R = yes ; R = no ), '\$end_aux'('/no/such/a09', [])"
    ),
    (
        "a10",
        "'\$start_aux'('/no/such/a10', _), ( '\$end_aux'('/no/such/a10', user:zork/7) -> R = yes ; R = no )"
    ),
    (
        "a11",
        "'\$start_aux'('/no/such/a11', _), '\$end_aux'('/no/such/a11', user:foo/1), '\$start_aux'('/no/such/a11', user:foo/1), '\$end_aux'('/no/such/a11', []), R = bound_ok"
    ),
    (
        "a13",
        "'\$start_aux'('/no/such/a13', _), '\$end_aux'('/no/such/a13', user:foo(_)), '\$start_aux'('/no/such/a13', C), '\$end_aux'('/no/such/a13', C), R = C"
    ),
    (
        "a14",
        "'\$start_aux'('/no/such/a14', _), '\$end_aux'('/no/such/a14', system:atom_length/2), '\$start_aux'('/no/such/a14', C), '\$end_aux'('/no/such/a14', C), R = C"
    ),
    # a15: visibleProcedure follows the default import (user:atom_length/2 -> system:atom_length/2; swipl 10.1.19)
    (
        "a15",
        "'\$start_aux'('/no/such/a15', _), '\$end_aux'('/no/such/a15', user:atom_length/2), '\$start_aux'('/no/such/a15', C), '\$end_aux'('/no/such/a15', C), R = C"
    ),
    # a16: a qualifier naming no module resolves like user (swipl 10.1.19 CREATES the module nomod, and so does the kernel's PL_strip_module)
    (
        "a16",
        "'\$start_aux'('/no/such/a16', _), '\$end_aux'('/no/such/a16', nomod:atom_length/2), '\$start_aux'('/no/such/a16', C), '\$end_aux'('/no/such/a16', C), R = C"
    ),
    # a17: `$start_aux` answers [] for a current predicate that is no longer defined: emptied and made static again (abolish/1 waits for R2; pl-proc.jl:29) (pl-comp.c:5205 isDefinedProcedure; swipl 10.1.19: [])
    (
        "a17",
        "assertz(a17p(1)), '\$start_aux'('/no/such/a17', _), '\$end_aux'('/no/such/a17', user:a17p/1), retract(a17p(1)), '\$set_predicate_attribute'(a17p(_), dynamic, false), '\$start_aux'('/no/such/a17', C), '\$end_aux'('/no/such/a17', C), R = C"
    ),
    # ---- '$clause_from_source'/4 (MISC2, pl-srcfile.c:1820): the clauses on the last line at or before Line (the program: foo(1) is line 2, foo(2) 3, bar(1) 4, baz 5)
    ("q01", "'\$clause_from_source'('@FILE@', '@FILE@', 3, L), length(L, N), R = N"),
    (
        "q02",
        "'\$clause_from_source'('@FILE@', '@FILE@', 4, [C]), '\$get_clause_attribute'(C, line_count, N), R = N"
    ),
    (
        "q03",
        "'\$clause_from_source'('@FILE@', '@FILE@', 3, [C]), '\$get_clause_attribute'(C, line_count, N), R = N"
    ),
    ("q04", "( '\$clause_from_source'('@FILE@', '@FILE@', 1, L) -> R = L ; R = fails )"),
    (
        "q05",
        "( '\$clause_from_source'('/no/such/q05', '/no/such/q05', 3, L) -> R = L ; R = fails )"
    ),
    (
        "q06",
        "( '\$clause_from_source'('@FILE@', '/no/such/q06', 3, L) -> R = L ; R = fails )"
    ),
    (
        "q07",
        "'\$start_consult'('/no/such/q07', 0), ( '\$clause_from_source'('@FILE@', '/no/such/q07', 3, L) -> R = L ; R = fails )"
    ),
    ("q08", "ex('\$clause_from_source'(_, '@FILE@', 3, _), R)"),
    ("q09", "ex('\$clause_from_source'('@FILE@', 1, 3, _), R)"),
    ("q10", "ex('\$clause_from_source'('@FILE@', '@FILE@', foo, _), R)"),
    ("q11", "ex('\$clause_from_source'('@FILE@', '@FILE@', _, _), R)"),
    (
        "q12",
        "( '\$clause_from_source'('@FILE@', '@FILE@', 3, [_, _]) -> R = yes ; R = no )"
    ),
    ("q13", "( '\$clause_from_source'('@FILE@', '@FILE@', 3, foo) -> R = yes ; R = no )"),
    (
        "q14",
        "'\$clause_from_source'('@FILE@', '@FILE@', 3, [C]), clause(H, _, C), functor(H, N, A), R = N/A"
    ),
    # l01: source_location/2 inside the directive at the program's end: the file and the 1-based line (pl-file.c:5805)
    ("l01", "sloc(F, L), ( F == '@FILE@' -> R = L-same ; R = L-F )"),
    # LAST: nothing follows (the program's last row)
    ("z01", "'\$source_file_predicates'('@FILE@', [user:H|_]), functor(H, N, A), R = N/A")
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


"The first `n` answers of the system predicate `name` on `args`, by `PL_next_solution` on ONE open query (a BOUNDED enumeration): `(count, first-arguments)`."
function kenum(
    gd::LK.PL_global_data{T}, ld, name::String, args::Vector{T}, n::Int
) where {T}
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
    firsts = T[]
    while length(firsts) < n
        rc = LK.PL_next_solution(gd, ld, qid)
        (rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST) || break
        push!(firsts, lk_answers(ld, a)[1])
        rc == LK.PL_S_LAST && break
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return length(firsts), firsts
end

# LB2-9 (pl-srcfile.c:655-699, `ForeignRedoInt(index+1)`): the redo of '$time_source_file'/3 resumes AFTER the answer it gave. With the context
# left at `index` a redo answers the SAME file again, forever: every `findall` over the predicate below spins, BEFORE any @test, and
# the mutation battery can only time out. This block runs FIRST, on the unbooted database (the booted copy lists the boot's files),
# asks for at most 3 answers of ONE open query, and stops the file by an exception if the enumeration is not [a, b].
# swipl 10.1.19: two files started, `findall(F, '$time_source_file'(F, _, _), L)` lists each once, in index order.
let
    ok, why = false, ""
    # a throw under a mutant must end as a FAILED test, not as a bare LoadError (= "does not load" = no verdict for the driver)
    try
        gd = LK.setupProlog(_TL)
        ld = LK.PL_local_data{_TL}(gd)
        fa, fb = _tls("/no/such/lb29a"), _tls("/no/such/lb29b")
        st1, _ = kcall(gd, ld, "\$start_consult", _TL[fa, lk_gnd(_TL, 0)])
        st2, _ = kcall(gd, ld, "\$start_consult", _TL[fb, lk_gnd(_TL, 0)])
        vs = _TL[mk_var(_TL, LK.fresh_var_keys!(1)) for _ in 1:3]
        n, firsts = kenum(gd, ld, "\$time_source_file", vs, 3)
        ok =
            st1 === :true && st2 === :true && n == 2 &&
            [sym_key(x) for x in firsts] == [sym_key(fa), sym_key(fb)]
    catch e
        why = "the enumeration threw: " * sprint(showerror, e)
    end
    # THE @test IS INSIDE A @testset: a failed @test OUTSIDE one throws FallbackTestSetException ("There was an error during
    # testing") in a fresh `julia file.jl` run, which the battery driver (tools/mutate_drive.py NOT_LOADED) judges as "does not
    # load" = no verdict (CI batteries MOD5b2 C3/C9 and LB2c LB2-5/9/22, MUTFIND4c); a failed testset ends the file with
    # TestSetException ("Some tests did not pass") = caught. The explicit throw stops the file under a harness that wraps it.
    @testset "first-block row: a throw is shown in the failure text" begin
        @test (ok, why) == (true, "")
    end
    ok || throw(Test.TestSetException(0, 1, 0, 0, Test.Result[]))
end

_swipl() = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")

@testset "the source-file predicates == live swipl, through a program" begin
    if _swipl() === nothing
        @info "SOURCE FILE DIFFERENTIAL NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
        @test length(_CASES) >= 96 && allunique(first.(_CASES)) && _CASES[end][1] == "z01"     # the table is whole
    else
        names = ["t_$(id)" for (id, _) in _CASES]
        f = joinpath(realpath(mktempdir()), "p.pl")
        text =
            _PROGRAM *
            join(["t_$(id)(R) :- ( $g -> true ).\n" for (id, g) in _CASES])
        write(f, replace(text, "@FILE@" => f))
        kl = kernel_lines(f, names)
        sw = swipl_lines(f, names)
        @test length(sw) == length(names) + 1 && sw[1] == "ok"
        @test length(kl) == length(sw)
        for (k, s) in zip(kl, sw)
            @test k == s
        end
        # not a vacuous agreement: each kind of answer is in swipl's own lines, and the order is the reverse one
        @test any(l -> startswith(l, "t_s01 ") && occursin(_codes("same"), l), sw)
        @test any(l -> startswith(l, "t_s02 ") && occursin(_codes("fails"), l), sw)            # not transparent
        @test any(l -> startswith(l, "t_f22 ") && occursin(_codes("fails"), l), sw)           # c6087acb: unknown file, `loaded` fails
        @test any(l -> startswith(l, "t_f23 ") && occursin(_codes("no"), l), sw)
        @test any(l -> startswith(l, "t_p01 ") && occursin(_codes("baz"), l), sw)
        p01 = first(filter(l -> startswith(l, "t_p01 "), sw))
        @test findfirst(_codes("baz"), p01) !== nothing &&
            findfirst(_codes("baz"), p01) < findfirst(_codes("foo"), p01) &&
            findfirst(_codes("bar"), p01) < findfirst(_codes("foo"), p01)               # [baz, bar, foo, d]: newest first
        # measured on swipl 10.1.20: domain f08 f18 g04; existence g02 g07; instantiation s07 p03 f10 f12 g05 g06 g08 c05 c12 a04 q08 q11;
        # type s08 s09 p04 f09 f11 g03 g09 c04 c11 c13 a05 q09 q10
        @test count(l -> occursin(_codes("domain_error"), l), sw) == 3
        @test count(l -> occursin(_codes("existence_error"), l), sw) == 2
        @test count(l -> occursin(_codes("instantiation_error"), l), sw) == 12
        @test count(l -> occursin(_codes("type_error"), l), sw) == 13
        @test any(
            l ->
                startswith(l, "t_t01 ") && occursin(_codes("user"), l) &&
                occursin(_codes("flt"), l),
            sw
        )
        @test any(l -> startswith(l, "t_l01 ") && occursin(_codes("same"), l), sw)           # source_location/2 inside the directive
        @test any(l -> startswith(l, "t_a17 ") && occursin("nil", l), sw)                   # [] for the abolished current predicate
        @test any(l -> startswith(l, "t_c02 ") && occursin("f1.5", l), sw)
        @test any(l -> startswith(l, "t_c03 ") && occursin("i0", l), sw)
        @test startswith(last(sw), "t_z01 ")
    end
end

# ---- white-box: what swipl cannot be asked, or shows only through the loader
function _loaded(src::String)
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    f = joinpath(realpath(mktempdir()), "w.pl")
    write(f, src)
    st, ball = LK.load_file!(gd, ld, f)
    @assert st === :ok
    return gd, ld, f
end

function _load_more!(gd, ld, src::String)
    f = joinpath(realpath(mktempdir()), "x.pl")
    write(f, src)
    st, _ = LK.load_file!(gd, ld, f)
    @assert st === :ok
    return f
end

_f(name, args...) = mk_expr(_TL, _TL[_tls(name), args...])
_v() = mk_var(_TL, LK.fresh_var_keys!(1))

@testset "the source file of a loaded file: counts, the module list, the highest index" begin
    gd, ld, f = _loaded("foo(1).\nfoo(2).\nbar(1).\n")
    sf = LK.lookupSourceFile(gd, _tls(f), false)
    @test sf !== nothing && sf.count == 1 && sf.number_of_clauses == 3 && sf.isfile
    @test !sf.system && !sf.from_state && !sf.resource                       # GD->bootsession is off: all three false
    # the database is the booted copy (LB4 b2): the boot's files hold the indexes before this file's (an empty one: 1)
    nboot = LK.highSourceFileIndex(LK.PL_global_data{_TL}())
    @test nboot >= 1 && sf.index == nboot
    @test LK.highSourceFileIndex(gd) == sf.index + 1 == nboot + 1
    @test LK.indexToSourceFile(gd, 0) === nothing && LK.indexToSourceFile(gd, nboot) === sf
    @test isempty(sf.modules)
    m1 = LK.lookupModule(gd, _tls("lb2_m1"))
    m2 = LK.lookupModule(gd, _tls("lb2_m2"))
    @test LK.addModuleSourceFile(sf, m1) && LK.addModuleSourceFile(sf, m2) &&
        LK.addModuleSourceFile(sf, m1)
    @test sf.modules == [m1, m2]                                              # at the END, once (pl-srcfile.c:465)
    LK.releaseSourceFile(sf)
    # a boot-session database makes the files it creates system / from_state / resource files
    gd2 = LK.PL_global_data{_TL}()
    gd2.bootsession = true
    sf2 = LK.lookupSourceFile(gd2, _tls("/b"), true)
    @test sf2.system && sf2.from_state && sf2.resource
end

# `loaded` of an unknown file: swipl 10.1.20 (c6087acb) fails too, rows f22/f23 compare it live; the line below keeps the structural check
@testset "'\$source_file_property'(+Unknown, loaded, -V) fails (rows f22/f23, c6087acb); the others answer their empty value" begin
    gd, ld, f = _loaded("foo(1).\n")
    for (prop, want) in (
        ("load_count", 0),
        ("number_of_clauses", 0),
        ("resource", "false"),
        ("from_state", "false"),
        ("reloading", "false")
    )
        st, ans = kcall(
            gd, ld, "\$source_file_property", _TL[_tls("/no/such"), _tls(prop), _v()]
        )
        # a count is an integer, a flag the atom true / false (PL_unify_bool)
        @test st === :true && (
            if want isa Integer
                lk_value(ans[3]) == want
            else
                sym_key(ans[3]) == sym_key(_tls(want))
            end
        )
    end
    st, _ = kcall(
        gd, ld, "\$source_file_property", _TL[_tls("/no/such"), _tls("loaded"), _v()]
    )
    @test st === :false
    st, ans = kcall(gd, ld, "\$source_file_property", _TL[_tls(f), _tls("loaded"), _v()])
    @test st === :true && lk_value(ans[3]) isa Float64 && lk_value(ans[3]) > 0
    st, ans = kcall(
        gd, ld, "\$source_file_property", _TL[_tls(f), _tls("load_count"), _v()]
    )
    @test st === :true && lk_value(ans[3]) == 1
end

@testset "'\$source_file_predicates'/2 answers the newest predicate first; '\$source_file'/2 resolves in `system` unless qualified" begin
    gd, ld, f = _loaded("foo(1).\nbar(1).\nbaz.\n")
    st, ans = kcall(gd, ld, "\$source_file_predicates", _TL[_tls(f), _v()])
    @test st === :true
    line = enc(ans[2])
    pos = [first(findfirst(_codes(n), line)) for n in ("baz", "bar", "foo")]
    @test pos == sort(pos) && allunique(pos)                                  # [user:baz, user:bar, user:foo]: the newest first
    q(m, h) = _f(":", _tls(m), h)
    st, ans = kcall(gd, ld, "\$source_file", _TL[q("user", _f("foo", _v())), _v()])
    @test st === :true && sym_key(ans[2]) == sym_key(_tls(f))
    st, _ = kcall(gd, ld, "\$source_file", _TL[_f("foo", _v()), _v()])
    @test st === :false                                                       # context `system`
    st, ans = kcall(gd, ld, "\$source_file", _TL[q("nomod", _f("foo", _v())), _v()])
    @test st === :true && sym_key(ans[2]) == sym_key(_tls(f))                 # an unknown module name is `user`
    @test LK.isCurrentModule(gd.modules, _tls("nomod")) === nothing           # and no module is created
    st, _ = kcall(gd, ld, "\$source_file", _TL[q("user", _f("qux", _v())), _v()])
    @test st === :false
end

@testset "'\$start_consult'/2 on a loaded file starts a reload, '\$end_consult'/1 ends it (PORT-D1)" begin
    # swipl 10.1.20: `'$start_consult'(F, 0)` on a loaded file succeeds; the clauses of foo/1 stay until the end, and `'$end_consult'(F)`
    # without a clause for foo/1 removes them (foo/1 is no longer defined).
    gd, ld, f = _loaded("foo(1).\n")
    st, _ = kcall(gd, ld, "\$start_consult", _TL[_tls(f), lk_gnd(_TL, 0)])
    @test st === :true
    sf = LK.lookupSourceFile(gd, _tls(f), false)::LK.SourceFile{_TL}
    @test sf.count == 2 && sf.reload !== nothing
    LK.releaseSourceFile(sf)
    st, _ = kcall(gd, ld, "\$end_consult", _TL[_tls(f)])
    @test st === :true
    @test sf.reload === nothing
    @test isempty(sf.procedures)                                              # foo/1 left the file's procedures
end

@testset "system mode (H5): access_level, the lock of a predicate defined in it, isStaticSystemProcedure" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    @test !LK.SYSTEM_MODE(ld)
    st, ans = kcall(gd, ld, "current_prolog_flag", _TL[_tls("access_level"), _v()])
    @test st === :true && sym_key(ans[2]) == sym_key(_tls("user"))
    # user mode: a static system procedure is found, and a new user predicate is not locked
    @test LK.isStaticSystemProcedure(gd, ld, sym_key(_tls("atom_length")), 2) !== nothing
    _load_more!(gd, ld, "lb2_u(1).\n")                      # a LOADED clause (pl-comp.c:4979 is inside `if ( loc )`: assertz does not lock)
    pu = LK.isCurrentProcedure(sym_key(_tls("lb2_u")), 1, LK.MODULE_user(gd))
    @test (pu.definition.flags & LK.P_LOCKED) == 0
    _load_more!(gd, ld, ":- dynamic lb2_e/1.\n")             # a predicate defined by a declaration alone (setAttrProcedureSource -> associateSource)
    pe = LK.isCurrentProcedure(sym_key(_tls("lb2_e")), 1, LK.MODULE_user(gd))
    @test (pe.definition.flags & LK.P_DYNAMIC) != 0 &&
        (pe.definition.flags & LK.P_LOCKED) == 0
    LK.setAccessLevel!(ld, LK.ACCESS_LEVEL_SYSTEM)
    @test LK.SYSTEM_MODE(ld)
    st, ans = kcall(gd, ld, "current_prolog_flag", _TL[_tls("access_level"), _v()])
    @test st === :true && sym_key(ans[2]) == sym_key(_tls("system"))
    @test LK.isStaticSystemProcedure(gd, ld, sym_key(_tls("atom_length")), 2) === nothing
    _load_more!(gd, ld, "lb2_s(1).\n")                      # a LOADED clause (pl-comp.c:4979 is inside `if ( loc )`: assertz does not lock)
    ps = LK.isCurrentProcedure(sym_key(_tls("lb2_s")), 1, LK.MODULE_user(gd))
    @test (ps.definition.flags & LK.P_LOCKED) != 0 &&
        (ps.definition.flags & LK.HIDE_CHILDS) != 0
    _load_more!(gd, ld, ":- dynamic lb2_d/1.\n")             # swipl 10.1.19: '\$get_predicate_attribute'(lb2_d(_), locked, 1) and hide_childs 1 (measured)
    pd = LK.isCurrentProcedure(sym_key(_tls("lb2_d")), 1, LK.MODULE_user(gd))
    @test (pd.definition.flags & LK.P_DYNAMIC) != 0 &&
        (pd.definition.flags & LK.P_LOCKED) != 0 &&
        (pd.definition.flags & LK.HIDE_CHILDS) != 0
    LK.setAccessLevel!(ld, LK.ACCESS_LEVEL_USER)
    @test !LK.SYSTEM_MODE(ld)
    st, ans = kcall(gd, ld, "current_prolog_flag", _TL[_tls("access_level"), _v()])
    @test st === :true && sym_key(ans[2]) == sym_key(_tls("user"))
end

# ---- releaseSourceFile destroys an unreferenced, empty file (S13DIVQLF; before it the kernel kept the record: audit D-0248).
# swipl 10.1.19 (live, 2026-10-29):  '$start_consult'('/no/such/d01', 0), '$end_consult'('/no/such/d01')  then
#   '$source_file_property'('/no/such/d01', load_count, V)  gives V = 0, and
#   findall(F, '$time_source_file'(F, _, _), L)  has no '/no/such/d01' (so `source_file/1` does not list it either).
@testset "an empty file consulted once leaves no record" begin
    gd = LK.PL_global_data{_TL}()  # a booted copy: releasing the file calls system:'$clear_source_admin'/1 (boot/init.pl)
    ld = LK.PL_local_data{_TL}(gd)
    f = _tls("/no/such/d01")
    st, _ = kcall(gd, ld, "\$start_consult", _TL[f, lk_gnd(_TL, 0)])
    @test st === :true
    st, ans = kcall(gd, ld, "\$source_file_property", _TL[f, _tls("load_count"), _v()])
    @test st === :true && lk_value(ans[3]) == 1                               # while it is being loaded
    st, _ = kcall(gd, ld, "\$end_consult", _TL[f])
    @test st === :true
    st, ans = kcall(gd, ld, "\$source_file_property", _TL[f, _tls("load_count"), _v()])
    @test st === :true && lk_value(ans[3]) == 0
    st, _ = kcall(gd, ld, "\$time_source_file", _TL[f, _v(), _v()])
    @test st === :false
end

# ---- white-box: the reference count stays balanced, and a file nothing has started (count 0) is not listed
@testset "the source-file predicates release the reference they take; a count-0 file is skipped" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    f = _tls("/no/such/r01")
    refs() = @atomic LK.lookupSourceFile_unlocked(gd, f, false).references
    st, _ = kcall(gd, ld, "\$start_consult", _TL[f, lk_gnd(_TL, 0)])
    @test st === :true && refs() == 1                                         # startConsult's reference only
    for (name, args) in (
        ("\$source_file_property", _TL[f, _tls("load_count"), _v()]),
        ("\$source_file_property", _TL[f, _tls("loaded"), _v()]),
        ("\$set_source_file", _TL[f, _tls("resource"), _tls("true")]),
        ("\$source_file_predicates", _TL[f, _v()]),
        ("\$fixup_reconsult", _TL[f])
    )
        st, _ = kcall(gd, ld, name, args)
        @test st === :true && refs() == 1
    end
    st, _ = kcall(gd, ld, "\$set_source_file", _TL[f, _tls("nope"), _tls("true")])
    @test st === :exception && refs() == 1
    st, _ = kcall(gd, ld, "\$end_consult", _TL[f])
    @test st === :true
    # endConsult's reference was the last one of an empty file: releaseSourceFile destroyed it (pl-srcfile.c:381-394)
    @test LK.lookupSourceFile_unlocked(gd, f, false) === nothing
    # a file that exists but has count 0 (looked up with create, never started) is neither listed nor asked for its predicates
    gd2 = LK.setupProlog(_TL)      # unbooted: the booted copy lists the boot's files, so '$time_source_file' succeeds there
    ld2 = LK.PL_local_data{_TL}(gd2)
    sf0 = LK.lookupSourceFile(gd2, _tls("/no/such/r02"), true)
    @test sf0.count == 0
    st, _ = kcall(gd2, ld2, "\$time_source_file", _TL[_v(), _v(), _v()])
    @test st === :false
    st, _ = kcall(gd2, ld2, "\$source_file_predicates", _TL[_tls("/no/such/r02"), _v()])
    @test st === :false
    st, _ = kcall(
        gd2, ld2, "\$source_file_property", _TL[_tls("/no/such/r02"), _tls("loaded"), _v()]
    )
    @test st === :false                                                       # pl-srcfile.c:726: ltime == 0.0 is false
    LK.releaseSourceFile(sf0)
end

# ---- releaseSourceFile, condition by condition (pl-srcfile.c:363-404)
_known(gd, name) = LK.lookupSourceFile_unlocked(gd, _tls(name), false)

@testset "releaseSourceFile destroys a file with no reference, no procedure, no module, no current procedure, that is no system file" begin
    gd = LK.PL_global_data{_TL}()                    # booted: system:'$clear_source_admin'/1 is defined
    ld = LK.PL_local_data{_TL}(gd)
    proc = LK.lookupProcedure(_tls("s13_rel"), 1, LK.MODULE_user(gd))
    mod = LK.lookupModule(gd, _tls("s13_relm"))
    name = "/no/such/s13_rel"
    fresh() = LK.lookupSourceFile(gd, _tls(name), true)                       # one reference
    n = something(                                                            # the first hole (the boot may have released files), else the next index
        findfirst(x -> x.magic != LK.SF_MAGIC, gd.files_array), LK.highSourceFileIndex(gd)
    )

    sf = fresh()
    @test (@atomic sf.references) == 1 && sf.index == n
    @test LK.releaseSourceFile(gd, ld, sf)
    @test _known(gd, name) === nothing && sf.magic == 0 &&
        LK.indexToSourceFile(gd, n) === nothing

    sf = fresh()
    @test sf.index == n                                                       # the hole is taken again (no_hole_before)
    LK.acquireSourceFile(sf)
    LK.releaseSourceFile(gd, ld, sf)
    @test _known(gd, name) === sf                                             # one reference left

    # each of the four conditions alone keeps it at a count of 0
    for (set!, clear!) in (
        (() -> (sf.system = true), () -> (sf.system = false)),
        (() -> (sf.current_procedure = proc), () -> (sf.current_procedure = nothing)),
        (() -> push!(sf.procedures, proc), () -> empty!(sf.procedures)),
        (() -> push!(sf.modules, mod), () -> empty!(sf.modules))
    )
        set!()
        @test LK.releaseSourceFile(gd, ld, sf)
        @test _known(gd, name) === sf && (@atomic sf.references) == 0
        clear!()
        LK.acquireSourceFile(sf)
    end

    # a task attached to no engine only counts; the next release that has one destroys the file
    LK.releaseSourceFile(gd, nothing, sf)
    @test _known(gd, name) === sf && (@atomic sf.references) == 0
    LK.acquireSourceFile(sf)
    LK.releaseSourceFile(gd, ld, sf)
    @test _known(gd, name) === nothing
end

# a logger that lets one message through: `@warn` in a loop that does not repair the count throws at its second message
struct _OneWarning <: Base.CoreLogging.AbstractLogger
    n::Ref{Int}
end
Base.CoreLogging.min_enabled_level(::_OneWarning) = Base.CoreLogging.Warn
Base.CoreLogging.shouldlog(::_OneWarning, args...) = true
Base.CoreLogging.catch_exceptions(::_OneWarning) = false
function Base.CoreLogging.handle_message(l::_OneWarning, args...; kwargs...)
    (l.n[] += 1) > 1 && error("a second warning for one count of 0")
    return nothing
end

# Before the testset below: without the repair its loop writes the message until the memory is gone; this one ends.
@testset "a count of 0 is repaired at once, without a local data too" begin
    gd, _, _ = _loaded("foo(1).\n")
    sf = LK.lookupSourceFile(gd, _tls("/no/such/s13_oops_once"), true)
    @atomic sf.references = UInt32(0)
    logger = _OneWarning(Ref(0))
    @test Base.CoreLogging.with_logger(() -> LK.releaseSourceFile(sf), logger)
    @test logger.n[] == 1
    @test (@atomic sf.references) == 0x3ffffff
end

@testset "the end of a source file calls system:'\$clear_source_admin'/1; a count of 0 is repaired with a message" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    name = "/no/such/s13_adm"
    row = _f(
        ":", _tls("system"), _f("\$load_context_module", _tls(name), _tls("user"), _v())
    )
    st, _ = kcall(gd, ld, "assertz", _TL[row])
    @test st === :true
    st, _ = kcall(gd, ld, "\$start_consult", _TL[_tls(name), lk_gnd(_TL, 0)])
    @test st === :true
    @test length(LK.query_answers(ld, row)) == 1
    st, _ = kcall(gd, ld, "\$end_consult", _TL[_tls(name)])
    @test st === :true
    @test isempty(LK.query_answers(ld, row))

    sf = LK.lookupSourceFile(gd, _tls("/no/such/s13_oops"), true)
    @atomic sf.references = UInt32(0)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    old = ld.IO_streams[LK.SNO_USER_ERROR + 1]
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = s
    ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    try
        LK.releaseSourceFile(gd, ld, sf)
    finally
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = old
        ld.S__iob[LK.SNO_USER_ERROR + 1] = old
    end
    LK.Sclose(s)
    @test String(bufp[][1:sizep[]]) ==
        "Oops: 0 references for source file /no/such/s13_oops\n"
    @test (@atomic sf.references) == 0x3ffffff                                # 0x4000000, then this reference
    @test _known(gd, "/no/such/s13_oops") === sf
end

# A leaked reference keeps an empty file alive (S13DIVQLF): the count is the same before and after each predicate that takes one.
@testset "'\$clause_from_source'/4, '\$flush_predicate'/1 and '\$flushed_predicate'/1 give back the references they take" begin
    gd, ld, f = _loaded("foo(1).\nfoo(2).\n")
    f2 = _load_more!(gd, ld, "bar(1).\n")
    refs(p) = @atomic _known(gd, p).references
    before = (refs(f), refs(f2))
    st, ans = kcall(
        gd, ld, "\$clause_from_source", _TL[_tls(f), _tls(f), lk_gnd(_TL, 2), _v()]
    )
    @test st === :true                                                        # foo(2)
    @test (refs(f), refs(f2)) == before
    st, _ = kcall(
        gd, ld, "\$clause_from_source", _TL[_tls(f), _tls(f2), lk_gnd(_TL, 1), _v()]
    )
    @test st === :false                                                       # no clause of `f` came from `f2`
    @test (refs(f), refs(f2)) == before

    st, _ = kcall(gd, ld, "\$set_source_location", _TL[_tls(f), lk_gnd(_TL, 1)])
    @test st === :true && LK.ReadingSource(ld)
    st, _ = kcall(gd, ld, "\$flush_predicate", _TL[_f("/", _tls("foo"), lk_gnd(_TL, 1))])
    @test st === :true && (refs(f), refs(f2)) == before
    st, _ = kcall(gd, ld, "\$flushed_predicate", _TL[_f("foo", _v())])
    @test st === :true && (refs(f), refs(f2)) == before
end

# ---- '$set_source_files'/1 (pl-srcfile.c:767-790; library(qsave)'s lock_files/1). EXPECTED VALUES from swipl 10.1.20 (queried 2026-12-22 with
# `swipl -q -f none -F none -g "consult('q.pl')" -t halt`): '$set_source_files'(nope) -> domain_error(source_property, nope); (_) -> instantiation_error;
# (1) -> type_error(atom, 1); ("system") -> type_error(atom, "system"); (f(x)) -> type_error(atom, f(x)); (user) -> domain_error(source_property, user);
# (from_state) and (system) succeed. On a consulted user file '$source_file_property'(F, from_state, V) is false before and true after the call
# (swipl answers [false,true] for from_state and [false,false] for resource: the call leaves `resource` alone). `system` is no property that
# '$source_file_property'/3 answers, so the kernel rows read the record's field.
@testset "'\$set_source_files'/1 (S13AX): from_state and system mark every file known at the call; any other atom is a domain error" begin
    function ball_formal(ball)
        @test sym_key(child(ball, 1)) == sym_key(_tls("error"))
        return enc(child(ball, 2))
    end
    gd, ld, f = _loaded("foo(1).\n")
    for (arg, want) in (
        (
            _tls("nope"),
            "c" * _codes("domain_error") * "/2(a" * _codes("source_property") * ",a" *
            _codes("nope") * ")"
        ),
        (
            _tls("user"),
            "c" * _codes("domain_error") * "/2(a" * _codes("source_property") * ",a" *
            _codes("user") * ")"
        ),
        (_v(), "a" * _codes("instantiation_error")),
        (lk_gnd(_TL, 1), "c" * _codes("type_error") * "/2(a" * _codes("atom") * ",i1)"),
        (
            lk_gnd(_TL, "system"),
            "c" * _codes("type_error") * "/2(a" * _codes("atom") * ",s" *
            _codes("system") * ")"
        ),
        (
            _f("f", _tls("x")),
            "c" * _codes("type_error") * "/2(a" * _codes("atom") * ",c" * _codes("f") *
            "/1(a" * _codes("x") * "))"
        )
    )
        st, ans = kcall(gd, ld, "\$set_source_files", _TL[arg])
        @test st === :exception && ball_formal(ans[1]) == want
    end
    # a refused call marks nothing
    sf = LK.lookupSourceFile_unlocked(gd, _tls(f), false)
    @test !sf.from_state && !sf.system && !sf.resource

    g = _tls("/no/such/sf2")
    st, _ = kcall(gd, ld, "\$start_consult", _TL[g, lk_gnd(_TL, 0)])
    @test st === :true
    sg = LK.lookupSourceFile_unlocked(gd, g, false)
    @test !sg.from_state && !sg.system && !sg.resource
    others = [x for x in gd.files_array if x.magic == LK.SF_MAGIC && x !== sf && x !== sg]
    sys0 = Bool[x.system for x in others]
    res0 = Bool[x.resource for x in others]
    st, ans = kcall(
        gd, ld, "\$source_file_property", _TL[_tls(f), _tls("from_state"), _v()]
    )
    @test st === :true && sym_key(ans[3]) == sym_key(_tls("false"))           # swipl: false before

    # from_state: every known file gets from_state; system and resource stay as they were (swipl: [false,true,false,false])
    st, _ = kcall(gd, ld, "\$set_source_files", _TL[_tls("from_state")])
    @test st === :true
    @test sf.from_state && sg.from_state && all(x -> x.from_state, others)
    @test !sf.system && !sg.system && Bool[x.system for x in others] == sys0
    @test !sf.resource && !sg.resource && Bool[x.resource for x in others] == res0
    st, ans = kcall(
        gd, ld, "\$source_file_property", _TL[_tls(f), _tls("from_state"), _v()]
    )
    @test st === :true && sym_key(ans[3]) == sym_key(_tls("true"))            # swipl: true after
    st, ans = kcall(gd, ld, "\$source_file_property", _TL[_tls(f), _tls("resource"), _v()])
    @test st === :true && sym_key(ans[3]) == sym_key(_tls("false"))

    # a file made after the call is not touched (the loop runs over the files that exist)
    h = _tls("/no/such/sf3")
    st, _ = kcall(gd, ld, "\$start_consult", _TL[h, lk_gnd(_TL, 0)])
    sh = LK.lookupSourceFile_unlocked(gd, h, false)
    @test st === :true && !sh.from_state && !sh.system

    # system: every known file gets system and from_state; resource stays
    st, _ = kcall(gd, ld, "\$set_source_files", _TL[_tls("system")])
    @test st === :true
    @test sf.system && sg.system && sh.system && all(x -> x.system, others)
    @test sf.from_state && sg.from_state && sh.from_state
    @test !sf.resource && !sg.resource && !sh.resource
    @test Bool[x.resource for x in others] == res0

    # the first and the last index of a database with no boot files: files 1 and 2 are both reached (the C loop is `for(i=1; i<n; i++)`)
    gd2 = LK.setupProlog(_TL)
    ld2 = LK.PL_local_data{_TL}(gd2)
    a, b = _tls("/no/such/sf4"), _tls("/no/such/sf5")
    for x in (a, b)
        st, _ = kcall(gd2, ld2, "\$start_consult", _TL[x, lk_gnd(_TL, 0)])
        @test st === :true
    end
    sa = LK.lookupSourceFile_unlocked(gd2, a, false)
    sb = LK.lookupSourceFile_unlocked(gd2, b, false)
    @test sa.index == 1 && sb.index == 2 && LK.highSourceFileIndex(gd2) == 3
    @test !sa.from_state && !sb.from_state
    st, _ = kcall(gd2, ld2, "\$set_source_files", _TL[_tls("from_state")])
    @test st === :true && sa.from_state && sb.from_state && !sa.system && !sb.system
    st, _ = kcall(gd2, ld2, "\$set_source_files", _TL[_tls("system")])
    @test st === :true && sa.system && sb.system
end
