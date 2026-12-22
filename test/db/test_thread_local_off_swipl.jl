# ORIGINAL: a differential of setThreadLocalDefinition (pl-proc.c:3790-3840) in the `O_ENGINES` build, the body the kernel has since THR-T15
# (audit D-0740 item 2, D-0716 item 7 Q1(a), Q2(a) wrote the first version of this file for the `#else` body; THR-T15 replaced the kernel's body).
# pl-proc.c (swipl-devel 18168e62) writes `setThreadLocalDefinition(def, val)` in two preprocessor branches:
#   `#ifdef O_ENGINES`  (pl-proc.c:3799-3828): a predicate that already has the attribute (or lacks it, for val false) answers true; static -> local is
#                       REFUSED while the predicate has clauses (`ERR_MODIFY_STATIC_PREDICATE`); local -> static is REFUSED with the context
#                       `predicate is thread-local`; else the per-thread vector, `P_DYNAMIC|P_TRANSACT|P_VOLATILE|P_THREAD_LOCAL`, `S_THREAD_LOCAL`;
#   `#else`             (pl-proc.c:3829-3838): `setDynamicDefinition(def, val)` and the flags, no refusal (not the kernel's body any more).
# The pinned swipl (10.1.20 at ~/.local/swipl-pin1-18168e62) is a THREADED build and takes the first body; so does the kernel now, so the rows tl13-tl19
# (the ones where the two bodies differed) are EXACT: the kernel's answer is the oracle's. `_TLO_SWIPL` is the oracle's answer per row (written by the
# driver below with `LC_ALL=C`, twice, byte-identical; the live check with `swipl` on PATH compares the oracle's answers with it).
#   * Rows tl01-tl12, tl20-tl24: declaring and using a thread-local predicate (assert, retract, retractall, clause, the properties `thread_local`, `dynamic`,
#     `volatile`, a module qualification, a repeated declaration, `dynamic` and `thread_local` in either order, a non-boolean value, `thread_local` false on a
#     predicate that has no clauses or is static).
#   * Rows tl13-tl19: `thread_local` on a predicate WITH clauses (dynamic and not thread-local, static, an erased clause still in the list): `permission_error(modify,
#     static_procedure, P)`; `thread_local` false on a thread-local predicate: the same error, still thread-local; on a dynamic predicate that is not thread-local:
#     true, still dynamic.
#   * Rows tl25-tl31 (THR-T15): TWO THREADS. A thread-local predicate has one clause list per thread. The main thread asserts a clause, a created thread asserts
#     its own and reads `clause/2` or `predicate_property(_, number_of_clauses(N))` of its own list; the main thread reads its own again; a retractall in the thread
#     leaves the main thread's clause; `'$local_definitions'/2` after the join lists main only. swipl 10.1.20: tl25 `r([2],true,[1])`, tl26 `r([],[1])`,
#     tl27 `r([],[1])`, tl28 `[main-1]`, tl29 `r(2,1)`, tl30 (two rules in the thread, one fact in main, `number_of_rules`) `r(2,0)`; tl31 (`size`: the thread's three more clauses make its predicate bigger than main's) `bigger`. Every one reads through `clause/2`, `predicate_property` or `'$local_definitions'`, never a VM call.
#   * `'$local_definitions'/2` is registered only under O_ENGINES (pl-proc.c:4426-4428); the kernel registers it since THR-T14, a call with an unbound head fails as the
#     oracle's does (tl20).
#   * Rows tl32-tl35 (THR-T15): the routed built-ins on ONE thread, read by `clause/2` only: retract/1 (tl32), erase/1 of a clause reference (tl33), retractall/1 (tl34),
#     nth_clause/3 with clause/3 (tl35); the answers are the clauses that are left, `[2]`, `[2]`, `[2]` and `tl35(2)-true`.
#   * VM-CALL ROWS: tl01, tl05, tl08, tl09, tl10, tl12, tl21, tl23 read the predicate by a call `tlNN(X)` from Prolog (findall/3 over it). Since THR-T18 the
#     `S_VIRGIN` branch of pl-vmi.c:3343-3349 is in src/pl-wam.jl (`P_THREAD_LOCAL`: `DEF = getLocalProcDefinition(DEF)`, set the frame's predicate and generation),
#     so the call reaches the calling thread's instance and the rows tl01 tl05 tl08 tl09 tl10 tl12 tl21 are exact. tl23 STAYS in `_TLO_VM_PENDING`
#     (kernel answer: the oracle's line OR the empty list): its `'$set_predicate_attribute'(tl23(_), dynamic, false)` clears `P_DYNAMIC` on the SHARED definition, so the
#     call takes the first arm of `S_VIRGIN` (`getProcDefinedDefinition`), not the new branch; whether `trapUndefined` leaves that definition for the instance is a
#     reading, not a measurement. tl07 (no clauses, the call fails) and tl11 (retractall, then empty) are exact.
#   * Rows tl36-tl37 (KILL1, survivors TL-M14 and TL-M17 of the THR-T15 battery), swipl 10.1.20: tl36 `nth_clause(_, N, Ref)` with a bound reference of the
#     second clause of a thread-local predicate answers `2` (pl-comp.c nth_clause walks `clause->predicate`, the thread's own instance, which is the definition
#     compileClause made the clause for: TL-M14 makes it for the shared one, whose list is empty); tl37 `dynamic` cleared on the shared definition after the
#     instance exists, then `assertz/1` and `predicate_property(_, dynamic)` answer `no` (assert_term reads the thread's instance at pl-comp.c:4972, which is
#     still dynamic; TL-M17 reads the shared one, finds it static and makes it dynamic again).
#   * Rows tl38-tl40 (S13BRK2), swipl 10.1.20: the supervisor S_THREAD_LOCAL (pl-vmi.c:3499). tl38 `'$fetch_vm'/4` reads `s_thread_local` before a call, after one
#     and after an assert; tl39 clauses added after the first call, called from two threads; tl40 `call/1`, a rule, and a call after retract/1.
#   * UNVERIFIED on the kernel (nothing was compiled when these rows were written, edit-only step): every kernel answer; the gate decides. The swipl lines are
#     written by swipl 10.1.20 (the rows tl25-tl31 by a driver run of the same text, `swipl -q` with `LC_ALL=C`, twice, byte-identical).
#   * CHECKLIST: when the gate shows tl23 exact, `_TLO_VM_PENDING` empties, the disjunction goes (`_tlo_expected` returns the oracle's line for every row), and the
#     `@test` that the pending rows are the ones whose kernel line differs is deleted.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — these built-ins ride the term layer through the FLI (unify, get, strip module)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TLO = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tlos(x) = lk_sym(_TLO, Symbol(x))

_tlo_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
"A term as the driver's `enc/1` writes it: `V<i>` by first occurrence, atoms and functors by their codes."
function _tlo_enc(t::_TLO, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _tlo_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _tlo_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _tlo_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_tlo_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

# the expected answers, written as the driver's `enc/1` writes them
_ea(s::String) = "a" * _tlo_codes(s)
_ei(n::Integer) = "i$n"
_ec(name::String, args::String...) =
    "c" * _tlo_codes(name) * "/$(length(args))(" * join(args, ",") * ")"
_el(xs::String...) = foldr((x, acc) -> _ec("[|]", x, acc), xs; init="nil")
_epi(name::String, arity::Integer) = _ec("/", _ea(name), _ei(arity))
_eraised(formal::String) = _ec("raised", formal)
_eperm_static(name::String, arity::Integer) =
    _ec("permission_error", _ea("modify"), _ea("static_procedure"), _epi(name, arity))
_eline(id::String, answer::String) = "t_$id " * _ec("t_$id", answer)

const _TLO_DRIVER = raw"""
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
    catch(findnsols(50, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
fz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)).
"""

function _tlo_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _TLO_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(
            pipeline(addenv(`swipl -q $f`, "LC_ALL" => "C"); stdin=devnull, stderr=devnull),
            String
        )
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

# the program: tl14/1 and tl24/1 are static predicates with a clause; every other predicate is declared by its own row (no state is shared between rows).
# wb_s/1 (static, one clause), wb_d/1 (dynamic, one clause) and wb_n/1 (dynamic, no clause) are for the white-box testset (no row asks them).
const _TLO_PROGRAM = raw"""
tl14(1).
tl24(1).
wb_s(1).
:- dynamic wb_d/1.
wb_d(1).
:- dynamic wb_n/1.
"""

const _TLO_CASES = [
    (
        "tl01",
        raw"thread_local(tl01/1), assertz(tl01(1)), assertz(tl01(2)), findall(X, tl01(X), R)"
    ),
    (
        "tl02",
        raw"thread_local(tl02/1), ( predicate_property(tl02(_), thread_local) -> R = yes ; R = no )"
    ),
    (
        "tl03",
        raw"thread_local(tl03/1), ( predicate_property(tl03(_), dynamic) -> R = yes ; R = no )"
    ),
    (
        "tl04",
        raw"thread_local(tl04/1), ( predicate_property(tl04(_), volatile) -> R = yes ; R = no )"
    ),
    (
        "tl05",
        raw"thread_local(tl05/1), assertz(tl05(1)), assertz(tl05(2)), retract(tl05(1)), findall(X, tl05(X), R)"
    ),
    ("tl06", raw"thread_local(tl06/1), assertz(tl06(7)), clause(tl06(X), true), R = X"),
    ("tl07", raw"thread_local(tl07/1), ( tl07(_) -> R = yes ; R = no )"),
    (
        "tl08",
        raw"thread_local(tl08/1), thread_local(tl08/1), assertz(tl08(1)), thread_local(tl08/1), findall(X, tl08(X), R)"
    ),
    (
        "tl09",
        raw"thread_local(tl09/1), dynamic(tl09/1), assertz(tl09(1)), findall(X, tl09(X), R)"
    ),
    (
        "tl10",
        raw"dynamic(tl10/1), thread_local(tl10/1), assertz(tl10(1)), findall(X, tl10(X), R)"
    ),
    (
        "tl11",
        raw"thread_local(tl11/1), assertz(tl11(1)), retractall(tl11(_)), findall(X, tl11(X), R)"
    ),
    ("tl12", raw"thread_local(tm:tl12/1), assertz(tm:tl12(1)), findall(X, tm:tl12(X), R)"),
    (
        "tl13",
        raw"dynamic(tl13/1), assertz(tl13(1)), thread_local(tl13/1), findall(X, tl13(X), R)"
    ),
    ("tl14", raw"thread_local(tl14/1), assertz(tl14(2)), findall(X, tl14(X), R)"),
    (
        "tl15",
        raw"assertz(tl15(1)), retract(tl15(1)), thread_local(tl15/1), assertz(tl15(2)), findall(X, tl15(X), R)"
    ),
    (
        "tl16",
        raw"'$set_predicate_attribute'(tl16(_), thread_local, true), '$set_predicate_attribute'(tl16(_), thread_local, false), ( '$get_predicate_attribute'(tl16(_), thread_local, 1) -> R = yes ; R = no )"
    ),
    (
        "tl17",
        raw"dynamic(tl17/1), assertz(tl17(1)), '$set_predicate_attribute'(tl17(_), thread_local, false), ( '$get_predicate_attribute'(tl17(_), dynamic, 1) -> R = yes ; R = no )"
    ),
    (
        "tl18",
        raw"dynamic(tl18/1), assertz(tl18(1)), '$set_predicate_attribute'(tl18(_), thread_local, false), assertz(tl18(2)), findall(X, tl18(X), R)"
    ),
    (
        "tl19",
        raw"thread_local(tl19/1), assertz(tl19(1)), '$set_predicate_attribute'(tl19(_), thread_local, false), findall(X, tl19(X), R)"
    ),
    ("tl20", raw"'$local_definitions'(_, _), R = yes"),
    (
        "tl21",
        raw"'$set_predicate_attribute'(tl21(_), thread_local, 1), assertz(tl21(1)), findall(X, tl21(X), R)"
    ),
    ("tl22", raw"'$set_predicate_attribute'(tl22(_), thread_local, false), R = ok"),
    (
        "tl23",
        raw"thread_local(tl23/1), assertz(tl23(1)), '$set_predicate_attribute'(tl23(_), dynamic, false), '$set_predicate_attribute'(tl23(_), thread_local, true), assertz(tl23(2)), findall(X, tl23(X), R)"
    ),
    (
        "tl24",
        raw"'$set_predicate_attribute'(tl24(_), thread_local, false), findall(X, tl24(X), R)"
    ),
    (
        "tl25",
        raw"thread_local(tl25/1), assertz(tl25(1)), thread_self(Me), thread_create((assertz(tl25(2)), findall(X, clause(tl25(X), true), L), thread_send_message(Me, got(L))), Id, []), thread_get_message(got(Lt)), thread_join(Id, St), findall(X, clause(tl25(X), true), Lm), R = r(Lt, St, Lm)"
    ),
    (
        "tl26",
        raw"thread_local(tl26/1), assertz(tl26(1)), thread_self(Me), thread_create((findall(X, clause(tl26(X), true), L), thread_send_message(Me, got(L))), Id, []), thread_get_message(got(Lt)), thread_join(Id, _), findall(X, clause(tl26(X), true), Lm), R = r(Lt, Lm)"
    ),
    (
        "tl27",
        raw"thread_local(tl27/1), assertz(tl27(1)), thread_self(Me), thread_create((assertz(tl27(5)), retractall(tl27(_)), findall(X, clause(tl27(X), true), L), thread_send_message(Me, got(L))), Id, []), thread_get_message(got(Lt)), thread_join(Id, _), findall(X, clause(tl27(X), true), Lm), R = r(Lt, Lm)"
    ),
    (
        "tl28",
        raw"thread_local(tl28/1), assertz(tl28(1)), thread_self(Me), thread_create((assertz(tl28(2)), thread_send_message(Me, got)), Id, []), thread_get_message(got), thread_join(Id, _), '$local_definitions'(tl28(_), R)"
    ),
    (
        "tl29",
        raw"thread_local(tl29/1), assertz(tl29(1)), thread_self(Me), thread_create((assertz(tl29(2)), assertz(tl29(3)), predicate_property(tl29(_), number_of_clauses(Nt)), thread_send_message(Me, got(Nt))), Id, []), thread_get_message(got(Nt1)), thread_join(Id, _), predicate_property(tl29(_), number_of_clauses(Nm)), R = r(Nt1, Nm)"
    ),
    (
        "tl30",
        raw"thread_local(tl30/1), assertz(tl30(1)), thread_self(Me), thread_create((assertz((tl30(X) :- X > 0)), assertz((tl30(X) :- X < 0)), predicate_property(tl30(_), number_of_rules(Nt)), thread_send_message(Me, got(Nt))), Id, []), thread_get_message(got(Nt1)), thread_join(Id, _), predicate_property(tl30(_), number_of_rules(Nm)), R = r(Nt1, Nm)"
    ),
    (
        "tl31",
        raw"thread_local(tl31/1), assertz(tl31(1)), thread_self(Me), thread_create((assertz(tl31(2)), assertz(tl31(3)), assertz(tl31(4)), predicate_property(tl31(_), size(St)), thread_send_message(Me, got(St))), Id, []), thread_get_message(got(St1)), thread_join(Id, _), predicate_property(tl31(_), size(Sm)), ( St1 > Sm -> R = bigger ; R = not_bigger )"
    ),
    (
        "tl32",
        raw"thread_local(tl32/1), assertz(tl32(1)), assertz(tl32(2)), retract(tl32(1)), findall(X, clause(tl32(X), true), R)"
    ),
    (
        "tl33",
        raw"thread_local(tl33/1), assertz(tl33(1), Ref), assertz(tl33(2)), erase(Ref), findall(X, clause(tl33(X), true), R)"
    ),
    (
        "tl34",
        raw"thread_local(tl34/1), assertz(tl34(1)), assertz(tl34(2)), retractall(tl34(1)), findall(X, clause(tl34(X), true), R)"
    ),
    (
        "tl35",
        raw"thread_local(tl35/1), assertz(tl35(1)), assertz(tl35(2)), nth_clause(tl35(_), 2, Ref), clause(H, B, Ref), R = H-B"
    ),
    (
        "tl36",
        raw"thread_local(tl36/1), assertz(tl36(1)), assertz(tl36(2), Ref), assertz(tl36(3)), nth_clause(_, N, Ref), R = N"
    ),
    (
        "tl37",
        raw"thread_local(tl37/1), assertz(tl37(1)), '$set_predicate_attribute'(tl37(_), dynamic, false), assertz(tl37(2)), ( predicate_property(tl37(_), dynamic) -> R = yes ; R = no )"
    ),
    (
        "tl38",
        raw"thread_local(tl38/1), '$fetch_vm'(tl38/1, 0, N0, V0), ( tl38(_) -> C = yes ; C = no ), '$fetch_vm'(tl38/1, 0, N1, V1), assertz(tl38(1)), findall(X, tl38(X), L), '$fetch_vm'(tl38/1, 0, N2, V2), R = r(N0-V0, C, N1-V1, L, N2-V2)"
    ),
    (
        "tl39",
        raw"thread_local(tl39/1), \+ tl39(_), assertz(tl39(1)), findall(X, tl39(X), L1), assertz(tl39(2)), thread_self(Me), thread_create((findall(X, tl39(X), A), assertz(tl39(9)), findall(X, tl39(X), B), assertz(tl39(10)), findall(X, tl39(X), C), thread_send_message(Me, got(A, B, C))), Id, []), thread_get_message(got(A1, B1, C1)), thread_join(Id, _), findall(X, tl39(X), L2), R = r(L1, A1, B1, C1, L2)"
    ),
    (
        "tl40",
        raw"thread_local(tl40/1), assertz(tl40(1)), assertz(tl40(2)), G = tl40(Y), findall(Y, call(G), L1), assertz((tl40(X) :- X = 3)), findall(X, (tl40(X), X > 1), L2), retract(tl40(1)), findall(X, tl40(X), L3), '$fetch_vm'(tl40/1, 0, _, V), R = r(L1, L2, L3, V)"
    )
]

const _TLO_SWIPL = [
    "ok",
    "t_tl01 c[116,95,116,108,48,49]/1(c[91,124,93]/2(i1,c[91,124,93]/2(i2,nil)))",
    "t_tl02 c[116,95,116,108,48,50]/1(a[121,101,115])",
    "t_tl03 c[116,95,116,108,48,51]/1(a[121,101,115])",
    "t_tl04 c[116,95,116,108,48,52]/1(a[121,101,115])",
    "t_tl05 c[116,95,116,108,48,53]/1(c[91,124,93]/2(i2,nil))",
    "t_tl06 c[116,95,116,108,48,54]/1(i7)",
    "t_tl07 c[116,95,116,108,48,55]/1(a[110,111])",
    "t_tl08 c[116,95,116,108,48,56]/1(c[91,124,93]/2(i1,nil))",
    "t_tl09 c[116,95,116,108,48,57]/1(c[91,124,93]/2(i1,nil))",
    "t_tl10 c[116,95,116,108,49,48]/1(c[91,124,93]/2(i1,nil))",
    "t_tl11 c[116,95,116,108,49,49]/1(nil)",
    "t_tl12 c[116,95,116,108,49,50]/1(c[91,124,93]/2(i1,nil))",
    "t_tl13 c[116,95,116,108,49,51]/1(c[114,97,105,115,101,100]/1(c[112,101,114,109,105,115,115,105,111,110,95,101,114,114,111,114]/3(a[109,111,100,105,102,121],a[115,116,97,116,105,99,95,112,114,111,99,101,100,117,114,101],c[47]/2(a[116,108,49,51],i1))))",
    "t_tl14 c[116,95,116,108,49,52]/1(c[114,97,105,115,101,100]/1(c[112,101,114,109,105,115,115,105,111,110,95,101,114,114,111,114]/3(a[109,111,100,105,102,121],a[115,116,97,116,105,99,95,112,114,111,99,101,100,117,114,101],c[47]/2(a[116,108,49,52],i1))))",
    "t_tl15 c[116,95,116,108,49,53]/1(c[114,97,105,115,101,100]/1(c[112,101,114,109,105,115,115,105,111,110,95,101,114,114,111,114]/3(a[109,111,100,105,102,121],a[115,116,97,116,105,99,95,112,114,111,99,101,100,117,114,101],c[47]/2(a[116,108,49,53],i1))))",
    "t_tl16 c[116,95,116,108,49,54]/1(c[114,97,105,115,101,100]/1(c[112,101,114,109,105,115,115,105,111,110,95,101,114,114,111,114]/3(a[109,111,100,105,102,121],a[115,116,97,116,105,99,95,112,114,111,99,101,100,117,114,101],c[47]/2(a[116,108,49,54],i1))))",
    "t_tl17 c[116,95,116,108,49,55]/1(a[121,101,115])",
    "t_tl18 c[116,95,116,108,49,56]/1(c[91,124,93]/2(i1,c[91,124,93]/2(i2,nil)))",
    "t_tl19 c[116,95,116,108,49,57]/1(c[114,97,105,115,101,100]/1(c[112,101,114,109,105,115,115,105,111,110,95,101,114,114,111,114]/3(a[109,111,100,105,102,121],a[115,116,97,116,105,99,95,112,114,111,99,101,100,117,114,101],c[47]/2(a[116,108,49,57],i1))))",
    "t_tl20",
    "t_tl21 c[116,95,116,108,50,49]/1(c[91,124,93]/2(i1,nil))",
    "t_tl22 c[116,95,116,108,50,50]/1(a[111,107])",
    "t_tl23 c[116,95,116,108,50,51]/1(c[91,124,93]/2(i1,c[91,124,93]/2(i2,nil)))",
    "t_tl24 c[116,95,116,108,50,52]/1(c[91,124,93]/2(i1,nil))",
    "t_tl25 c[116,95,116,108,50,53]/1(c[114]/3(c[91,124,93]/2(i2,nil),a[116,114,117,101],c[91,124,93]/2(i1,nil)))",
    "t_tl26 c[116,95,116,108,50,54]/1(c[114]/2(nil,c[91,124,93]/2(i1,nil)))",
    "t_tl27 c[116,95,116,108,50,55]/1(c[114]/2(nil,c[91,124,93]/2(i1,nil)))",
    "t_tl28 c[116,95,116,108,50,56]/1(c[91,124,93]/2(c[45]/2(a[109,97,105,110],i1),nil))",
    "t_tl29 c[116,95,116,108,50,57]/1(c[114]/2(i2,i1))",
    "t_tl30 c[116,95,116,108,51,48]/1(c[114]/2(i2,i0))",
    "t_tl31 c[116,95,116,108,51,49]/1(a[98,105,103,103,101,114])",
    "t_tl32 c[116,95,116,108,51,50]/1(c[91,124,93]/2(i2,nil))",
    "t_tl33 c[116,95,116,108,51,51]/1(c[91,124,93]/2(i2,nil))",
    "t_tl34 c[116,95,116,108,51,52]/1(c[91,124,93]/2(i2,nil))",
    "t_tl35 c[116,95,116,108,51,53]/1(c[45]/2(c[116,108,51,53]/1(i2),a[116,114,117,101]))",
    "t_tl36 c[116,95,116,108,51,54]/1(i2)",
    "t_tl37 c[116,95,116,108,51,55]/1(a[110,111])",
    "t_tl38 c[116,95,116,108,51,56]/1(c[114]/5(c[45]/2(i1,a[115,95,116,104,114,101,97,100,95,108,111,99,97,108]),a[110,111],c[45]/2(i1,a[115,95,116,104,114,101,97,100,95,108,111,99,97,108]),c[91,124,93]/2(i1,nil),c[45]/2(i1,a[115,95,116,104,114,101,97,100,95,108,111,99,97,108])))",
    "t_tl39 c[116,95,116,108,51,57]/1(c[114]/5(c[91,124,93]/2(i1,nil),nil,c[91,124,93]/2(i9,nil),c[91,124,93]/2(i9,c[91,124,93]/2(i10,nil)),c[91,124,93]/2(i1,c[91,124,93]/2(i2,nil))))",
    "t_tl40 c[116,95,116,108,52,48]/1(c[114]/4(c[91,124,93]/2(i1,c[91,124,93]/2(i2,nil)),c[91,124,93]/2(i2,c[91,124,93]/2(i3,nil)),c[91,124,93]/2(i2,c[91,124,93]/2(i3,nil)),a[115,95,116,104,114,101,97,100,95,108,111,99,97,108]))"
]


# the rows whose oracle answer comes from a VM call `tlNN(X)` of a thread-local predicate (findall/3 over it) and that stay pinned since THR-T18 landed the `S_VIRGIN`
# branch of pl-vmi.c:3343-3349 (src/pl-wam.jl): tl23 only (see the VM-CALL ROWS note in the header)
const _TLO_VM_PENDING = ["tl23"]

_tlo_id(l::AbstractString)::String = String(match(r"^t_(tl\d+)", l).captures[1])

"The lines the kernel may answer for row `id`: the oracle's, and for a pending row also the shared definition's empty list."
function _tlo_accept(id::String)::Vector{String}
    line = only(filter(l -> l == "t_$id" || startswith(l, "t_$id "), _TLO_SWIPL))
    id in _TLO_VM_PENDING || return [line]
    return [line, _eline(id, "nil")]
end

function _tlo_file()::Tuple{String, Vector{String}}
    names = ["t_$(id)" for (id, _) in _TLO_CASES]
    text =
        _TLO_PROGRAM * join([
            "t_$(id)(R) :- catch(($g), error(SsuE, _), R = raised(SsuE)).\n" for
            (id, g) in _TLO_CASES
        ])
    f = joinpath(mktempdir(), "tlo.pl")
    write(f, text)
    return f, names
end

"A fresh kernel with the file consulted: `(gd, ld, first line of the driver's output)`."
function _tlo_load(path::String)
    gd = LK.PL_global_data{_TLO}()
    ld = LK.PL_local_data{_TLO}(gd)
    ld.GD = gd                                          # the engine is the main thread of this database (the rows tl25-tl29 create threads)
    LK.TLD_set_LD(ld)
    st, ball = LK.load_file!(gd, ld, path)
    return gd, ld, (st === :ok ? "ok" : "exc " * _tlo_enc(ball::_TLO))
end

"The driver's line for `pred/1` (every answer, at most 50)."
function _tlo_ask(gd, ld, pred::String)::String
    proc = LK.isCurrentProcedure(sym_key(_tlos(pred)), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "$pred undefined"
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_TLO, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    n = 0
    while (n += 1) <= 50
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            push!(
                sols,
                _tlo_enc(mk_expr(_TLO, _TLO[_tlos(pred), lk_answers(ld, (a:a)...)...]))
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
    return pred * join(" " .* sols)
end

@testset "thread_local in the ENGINES build: the kernel's answers are the oracle's (the VM-call rows may still read the shared definition)" begin
    f, names = _tlo_file()
    gd, ld, st = _tlo_load(f)
    kl = String[st]
    for name in names
        push!(kl, _tlo_ask(gd, ld, name))
    end
    @test length(kl) == length(_TLO_SWIPL)
    @test kl[1] == _TLO_SWIPL[1] == "ok"
    for k in kl[2:end]
        id = _tlo_id(k)
        k in _tlo_accept(id) ||
            println(stderr, "  ours   ", k, "\n  oracle ", _tlo_accept(id)[1])
        @test k in _tlo_accept(id)
    end
end

@testset "the kernel agrees with the oracle: rows tl13-tl19 and the two-thread rows are exact; only the VM-call rows are pending" begin
    @test length(_TLO_SWIPL) == length(_TLO_CASES) + 1
    for (id, _) in _TLO_CASES
        @test length(_tlo_accept(id)) == (id in _TLO_VM_PENDING ? 2 : 1)
    end
    for id in [
        "tl13",
        "tl14",
        "tl15",
        "tl16",
        "tl17",
        "tl18",
        "tl19",
        "tl25",
        "tl26",
        "tl27",
        "tl28",
        "tl29",
        "tl30",
        "tl31",
        "tl32",
        "tl33",
        "tl34",
        "tl35",
        "tl36",
        "tl37",
        "tl38",
        "tl39",
        "tl40"
    ]
        @test !(id in _TLO_VM_PENDING)                  # exact: no disjunction
    end
    for id in _TLO_VM_PENDING
        @test any(c -> c[1] == id, _TLO_CASES)
    end
    for id in ("tl07", "tl11")                          # the controls that agree by coincidence (no clause visible to the call)
        @test !(id in _TLO_VM_PENDING)
    end
end

"The formal of the pending exception as the driver's `enc/1` writes it, or `none`; the exception is cleared."
function _tlo_formal(ld)::String
    ld.exception_term == 0 && return "none"
    ball = only(lk_answers(ld, ld.exception_term))
    s = _tlo_enc(child(ball, 2))                       # error(Formal, Context)
    LK.PL_clear_exception(ld)
    return s
end

@testset "setThreadLocalDefinition!: the O_ENGINES body called directly (pl-proc.c:3799-3828)" begin
    f, names = _tlo_file()
    gd, ld, st = _tlo_load(f)
    @test st == "ok"
    both = LK.P_DYNAMIC | LK.P_TRANSACT
    tl = LK.P_VOLATILE | LK.P_THREAD_LOCAL
    function _def(name)
        p = LK.isCurrentProcedure(sym_key(_tlos(name)), 1, LK.MODULE_user(gd))
        @test p !== nothing
        return p.definition
    end
    sd, dd, nd = _def("wb_s"), _def("wb_d"), _def("wb_n")
    @test (sd.flags & (both | tl)) == 0 && sd.local_ === nothing &&
        sd.impl_clauses.first_clause !== nothing
    @test (dd.flags & both) == both && (dd.flags & tl) == 0 &&
        dd.impl_clauses.first_clause !== nothing
    @test (nd.flags & both) == both && (nd.flags & tl) == 0 &&
        nd.impl_clauses.first_clause === nothing
    # static with a clause: refused
    fl = sd.flags
    @test LK.setThreadLocalDefinition!(ld, sd, true) === false
    @test _tlo_formal(ld) == _eperm_static("wb_s", 1)
    @test sd.flags == fl && sd.local_ === nothing
    # dynamic with a clause: refused
    fl = dd.flags
    @test LK.setThreadLocalDefinition!(ld, dd, true) === false
    @test _tlo_formal(ld) == _eperm_static("wb_d", 1)
    @test dd.flags == fl && dd.local_ === nothing
    # dynamic without a clause: accepted, the vector is made, the four bits are set
    @test LK.setThreadLocalDefinition!(ld, nd, true) === true
    @test ld.exception_term == 0
    @test nd.local_ !== nothing
    @test (nd.flags & (both | tl)) == (both | tl)
    # def->codes = SUPERVISOR(thread_local): the shared block, which stays when the thread has made its instance
    @test nd.codes === nd.code_data.thread_local && isempty(nd.codes_crefs)
    @test nd.codes == LK.code[LK.S_THREAD_LOCAL, LK.I_EXIT]
    @test LK.getLocalProcDefinition(gd, ld, nd).codes === nd.code_data.dynamic
    @test nd.codes === nd.code_data.thread_local
    # a predicate that is not dynamic and has no clause (flags 0): every one of the four bits comes from this call alone. `nd` above is
    # dynamic already, so it holds P_DYNAMIC|P_TRANSACT before the call: a body that leaves P_TRANSACT out (TL-M7, `P_DYNAMIC | P_VOLATILE |
    # P_THREAD_LOCAL`) keeps `nd` passing and fails this row (pl-proc.c:3799-3828, set(def, P_DYNAMIC|P_TRANSACT|P_VOLATILE|P_THREAD_LOCAL))
    fd = LK.lookupProcedure(_tlos("wb_fresh"), 1, LK.MODULE_user(gd)).definition
    @test (fd.flags & (both | tl)) == 0 && fd.local_ === nothing &&
        fd.impl_clauses.first_clause === nothing
    @test LK.setThreadLocalDefinition!(ld, fd, true) === true
    @test fd.local_ !== nothing && (fd.flags & LK.P_TRANSACT) != 0
    @test (fd.flags & (both | tl)) == (both | tl)
    # again: early true, the same vector
    v = nd.local_
    fl = nd.flags
    @test LK.setThreadLocalDefinition!(ld, nd, true) === true
    @test nd.local_ === v && nd.flags == fl
    # thread-local --> static: refused with the context `predicate is thread-local`
    @test LK.setThreadLocalDefinition!(ld, nd, false) === false
    @test _tlo_formal(ld) == _eperm_static("wb_n", 1)
    @test nd.local_ === v && nd.flags == fl
    # false on a predicate that is not thread-local: early true, no change
    fl = dd.flags
    @test LK.setThreadLocalDefinition!(ld, dd, false) === true
    @test dd.flags == fl && ld.exception_term == 0
    fl = sd.flags
    @test LK.setAttrDefinition(ld, sd, LK.P_THREAD_LOCAL, false) === true
    @test sd.flags == fl && ld.exception_term == 0
    # through setAttrDefinition: the same body
    @test LK.setAttrDefinition(ld, sd, LK.P_THREAD_LOCAL, true) === false
    @test _tlo_formal(ld) == _eperm_static("wb_s", 1)
end

@testset "the oracle's lines are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    @test length(_TLO_SWIPL) == length(_TLO_CASES) + 1
    if swipl === nothing
        @info "TH1AA LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        f, names = _tlo_file()
        @test _tlo_swipl_lines(f, names) == _TLO_SWIPL
    end
end
