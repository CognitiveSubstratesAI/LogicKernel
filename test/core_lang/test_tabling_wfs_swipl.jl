# ORIGINAL: a LIVE differential of the well-founded semantics of pl-tabling.c (TAB1 TB4; audit D-0477) against swipl at the pin
# (swipl-devel 18168e62, 10.1.20): the global delay list (`'$tbl_delay_list'/1`, `'$tbl_set_delay_list'/1`,
# `'$tbl_add_global_delays'/2`, pl-tabling.c:1593-1740), the worklist negation (`'$tbl_wkl_negative'/1`, `'$tbl_wkl_is_false'/1`,
# :5374-5403), the answer completion predicates (`'$tbl_force_truth_value'/3`, `'$tbl_set_answer_completed'/1`,
# `'$tbl_is_answer_completed'/1`), `'$tbl_answer_update_dl'/2` (:7229-7256) and library(wfs) on undefined answers
# (`call_delays/2`, `answer_residual/2`, `call_residual_program/2`). Groups: wf0x/wf1x = the predicates on their own (the delay list,
# the type errors), wf2x/wf3x = a WFS program (`wp :- tnot(wq). wq :- tnot(wp).`, `wr :- tnot(wr).`, a positive delay `wv :- wp.`).
#   * Cases `t_<id>(R)` run in order in ONE database, each wrapped in `catch(Goal, error(SsuE, _), R = raised(SsuE))`; the driver is
#     test_tabling_variant_swipl.jl's (TB1; `enc`oded answers). The program is the same text on both sides (real tabling: the rows
#     from wf20 on need the whole TAB1 stack, TB1 to TB5).
#   * Every answer line is swipl's, PINNED (swipl 10.1.20, two byte-identical runs); with `swipl` on PATH the live answers are
#     compared with the pins too. A trie blob is never printed: wf32 projects the delay `ATrie+Data` to same/diff and int (swipl's
#     data of a ground answer is the node's address, the kernel's the node id: docs/architecture.md "TAB1 TB4").
#   * TB4K-a additions (audit D-0635): wf30 reads three tables (r(no,yes,yes): both branches of `'$tbl_is_answer_completed'`), wf33 reads
#     the delay list INSIDE the findall (per answer), wf34/wf35/wf36 = `answer_residual` of `wz :- tnot(wp), tnot(wq).` (two delays in one
#     set), `wm :- tnot(wp). wm :- tnot(wq).` (two sets) and `wd :- tnot(wp). wd :- tnot(wp).` (equal sets collapse); wf40-wf45 run in two
#     databases of their own (the compiled clause's T_DELAY after a forced truth value, and with NULL node operands); the white-box
#     row of TB4-S5 is its own file, test_tabling_s5_guard.jl. wf45 is the one hand-written expectation (swipl cannot be asked).
#   * TERM TYPES: the file takes its term type from `lk_term_type` (term_under_test.jl); the gate runs it on all three term types.
#   * UNVERIFIED on the kernel (nothing was compiled when these rows were written): every kernel answer; the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — these built-ins ride the term layer through the FLI (unify, get, the delay list)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _WF = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_wfs(x) = lk_sym(_WF, Symbol(x))

_wf_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
"A term as the driver's `enc/1` writes it: `V<i>` by first occurrence, atoms and functors by their codes."
function _wf_enc(t::_WF, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _wf_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _wf_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _wf_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_wf_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _WF_DRIVER = raw"""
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

function _wf_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _WF_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(
            pipeline(addenv(`swipl -q $f`, "LC_ALL" => "C"); stdin=devnull, stderr=devnull),
            String
        )
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

"The program text with the cases of `cases` appended."
_wf_text(program::String, cases) =
    program * join([
        "t_$(id)(R) :- catch(($g), error(SsuE, _), R = raised(SsuE)).\n" for
        (id, g) in cases
    ])

"A kernel with the program consulted: `(gd, ld, first line of the driver's output)`."
function _wf_load(program::String, cases=_WF_CASES)
    f = joinpath(mktempdir(), "tabling_wfs.pl")
    write(f, _wf_text(program, cases))
    gd = LK.PL_global_data{_WF}()
    ld = LK.PL_local_data{_WF}(gd)
    st, ball = LK.load_file!(gd, ld, f)
    return gd, ld, (st === :ok ? "ok" : "exc " * _wf_enc(ball::_WF))
end

"The driver's line for `pred/1` (every answer, at most 50)."
function _wf_ask(gd, ld, pred::String)::String
    proc = LK.isCurrentProcedure(sym_key(_wfs(pred)), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "$pred undefined"
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_WF, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    n = 0
    while (n += 1) <= 50
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            push!(sols, _wf_enc(mk_expr(_WF, _WF[_wfs(pred), lk_answers(ld, (a:a)...)...])))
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

const _WF_PROGRAM = raw"""
:- use_module(library(wfs)).
tm_yn(G, R) :- ( call(G) -> R = yes ; R = no ).
:- table wp/0, wq/0, wr/0, ws/1, wu/0, wv/0, wz/0, wm/0, wd/0.
wp :- tnot(wq).
wq :- tnot(wp).
wr :- tnot(wr).
ws(X) :- member(X, [1, 2]), tnot(wu).
wu :- fail.
wv :- wp.
wz :- tnot(wp), tnot(wq).
wm :- tnot(wp).
wm :- tnot(wq).
wd :- tnot(wp).
wd :- tnot(wp).
"""

const _WF_CASES = [
    ("wf01", raw"'$tbl_delay_list'(L), R = L"),
    (
        "wf02",
        raw"'$tbl_set_delay_list'([x]), '$tbl_delay_list'(L), '$tbl_set_delay_list'([]), R = L"
    ),
    ("wf03", raw"'$tbl_add_global_delays'([a], D), R = D"),
    (
        "wf04",
        raw"'$tbl_set_delay_list'([g]), '$tbl_add_global_delays'([a], D), '$tbl_set_delay_list'([]), R = D"
    ),
    ("wf05", raw"'$tbl_add_global_delays'([], D), R = D"),
    ("wf06", raw"'$tbl_wkl_negative'(foo), R = ok"),
    ("wf07", raw"'$tbl_wkl_is_false'(foo), R = ok"),
    ("wf08", raw"'$tbl_is_answer_completed'(foo), R = ok"),
    ("wf09", raw"'$tbl_set_answer_completed'(foo), R = ok"),
    ("wf10", raw"'$tbl_force_truth_value'(foo, true, C), R = C"),
    ("wf11", raw"'$tbl_answer_update_dl'(foo, _), R = ok"),
    ("wf20", raw"call_delays(wp, D), R = D"),
    ("wf21", raw"call_delays(wq, D), R = D"),
    ("wf22", raw"call_delays(wr, D), R = D"),
    ("wf23", raw"findall(X-D, call_delays(ws(X), D), L), R = L"),
    ("wf24", raw"call_delays(wv, D), R = D"),
    ("wf25", raw"tm_yn(wp, R)"),
    ("wf26", raw"tm_yn(wu, R)"),
    ("wf27", raw"findall(B, answer_residual(wp, B), L), R = L"),
    ("wf28", raw"call_residual_program(wv, P0), msort(P0, P), R = P"),
    ("wf29", raw"tm_yn(call_delays(wp, true), R)"),
    (
        "wf30",
        raw"'$tbl_existing_variant_table'(0, user:wp, T, _, _), tm_yn('$tbl_is_answer_completed'(T), R1), '$tbl_existing_variant_table'(0, user:wu, T2, _, _), tm_yn('$tbl_is_answer_completed'(T2), R2), '$tbl_existing_variant_table'(0, user:ws(_), T3, _, _), tm_yn('$tbl_is_answer_completed'(T3), R3), R = r(R1, R2, R3)"
    ),
    (
        "wf31",
        raw"'$tbl_existing_variant_table'(0, user:wv, T, _, _), findall(S, '$tbl_answer_update_dl'(T, S), L), '$tbl_delay_list'(DL), R = r(L, DL)"
    ),
    (
        "wf32",
        raw"'$tbl_existing_variant_table'(0, user:wv, T, _, _), '$tbl_answer_update_dl'(T, S), '$tbl_delay_list'([A+D]), ( A == T -> X = same ; X = diff ), ( integer(D) -> Y = int ; Y = D ), R = r(S, X, Y)"
    ),
    (
        "wf33",
        raw"'$tbl_existing_variant_table'(0, user:ws(_), T, _, _), findall(S-DL, ('$tbl_answer_update_dl'(T, S), '$tbl_delay_list'(DL)), L0), msort(L0, L), R = L"
    ),
    ("wf34", raw"call_delays(wz, _), findall(B, answer_residual(wz, B), L), R = L"),
    ("wf35", raw"call_delays(wm, _), findall(B, answer_residual(wm, B), L), R = L"),
    ("wf36", raw"call_delays(wd, _), findall(B, answer_residual(wd, B), L), R = L")
]

const _WF_PINNED = [
    "ok",
    "t_wf01 c[116,95,119,102,48,49]/1(nil)",
    "t_wf02 c[116,95,119,102,48,50]/1(c[91,124,93]/2(a[120],nil))",
    "t_wf03 c[116,95,119,102,48,51]/1(c[91,124,93]/2(a[97],nil))",
    "t_wf04 c[116,95,119,102,48,52]/1(c[91,124,93]/2(a[103],c[91,124,93]/2(a[97],nil)))",
    "t_wf05 c[116,95,119,102,48,53]/1(nil)",
    "t_wf06 c[116,95,119,102,48,54]/1(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[119,111,114,107,108,105,115,116],a[102,111,111])))",
    "t_wf07 c[116,95,119,102,48,55]/1(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[119,111,114,107,108,105,115,116],a[102,111,111])))",
    "t_wf08 c[116,95,119,102,48,56]/1(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[116,114,105,101],a[102,111,111])))",
    "t_wf09 c[116,95,119,102,48,57]/1(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[116,114,105,101],a[102,111,111])))",
    "t_wf10 c[116,95,119,102,49,48]/1(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[97,100,100,114,101,115,115],a[102,111,111])))",
    "t_wf11 c[116,95,119,102,49,49]/1(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[116,114,105,101],a[102,111,111])))",
    "t_wf20 c[116,95,119,102,50,48]/1(a[119,112])",
    "t_wf21 c[116,95,119,102,50,49]/1(a[119,113])",
    "t_wf22 c[116,95,119,102,50,50]/1(a[119,114])",
    "t_wf23 c[116,95,119,102,50,51]/1(c[91,124,93]/2(c[45]/2(i1,a[116,114,117,101]),c[91,124,93]/2(c[45]/2(i2,a[116,114,117,101]),nil)))",
    "t_wf24 c[116,95,119,102,50,52]/1(a[119,118])",
    "t_wf25 c[116,95,119,102,50,53]/1(a[121,101,115])",
    "t_wf26 c[116,95,119,102,50,54]/1(a[110,111])",
    "t_wf27 c[116,95,119,102,50,55]/1(c[91,124,93]/2(c[116,110,111,116]/1(a[119,113]),nil))",
    "t_wf28 c[116,95,119,102,50,56]/1(c[91,124,93]/2(c[58,45]/2(a[119,112],c[116,110,111,116]/1(a[119,113])),c[91,124,93]/2(c[58,45]/2(a[119,113],c[116,110,111,116]/1(a[119,112])),c[91,124,93]/2(c[58,45]/2(a[119,118],a[119,112]),nil))))",
    "t_wf29 c[116,95,119,102,50,57]/1(a[110,111])",
    "t_wf30 c[116,95,119,102,51,48]/1(c[114]/3(a[110,111],a[121,101,115],a[121,101,115]))",
    "t_wf31 c[116,95,119,102,51,49]/1(c[114]/2(c[91,124,93]/2(a[114,101,116],nil),nil))",
    "t_wf32 c[116,95,119,102,51,50]/1(c[114]/3(a[114,101,116],a[115,97,109,101],a[105,110,116]))",
    "t_wf33 c[116,95,119,102,51,51]/1(c[91,124,93]/2(c[45]/2(c[114,101,116]/1(i1),nil),c[91,124,93]/2(c[45]/2(c[114,101,116]/1(i2),nil),nil)))",
    "t_wf34 c[116,95,119,102,51,52]/1(c[91,124,93]/2(c[44]/2(c[116,110,111,116]/1(a[119,113]),c[116,110,111,116]/1(a[119,112])),nil))",
    "t_wf35 c[116,95,119,102,51,53]/1(c[91,124,93]/2(c[59]/2(c[116,110,111,116]/1(a[119,113]),c[116,110,111,116]/1(a[119,112])),nil))",
    "t_wf36 c[116,95,119,102,51,54]/1(c[91,124,93]/2(c[116,110,111,116]/1(a[119,112]),nil))"
]

# ---- the compiled clause's T_DELAY (pl-vmi.c:6225-6249 at the pin): the rows wf40-wf45, run in two databases of their own ----
# `compile_trie_node` (pl-trie.c:5008-5010) adds a T_DELAY for an answer that is conditional when the trie is compiled; the clause is
# NOT discarded when the answer later becomes unconditional (pl-vmi.c:6211-6223, the note (*)), nor does an answer without a delay info
# push anything. Rows on the program `_WF_PROGRAM` never see either: its answers are unconditional (no T_DELAY at all) or conditional
# for good (the guard `TN_DELAYINFO` never fails).
#   database 1 (`_WF_FORCED_*`): xa is undefined and compiled (wf40: T_DELAY with the node); `'$tbl_force_truth_value'/3` then makes
#   its answer true (wf41: Count = 2: xa itself, and xb removed by the propagation) WITHOUT touching the clause: wf42/wf43 call it
#   through the same clause and read `true` and the empty delay list (kills TB4-T1, the guard that skips the dropped delay info).
#   database 2 (`_WF_UNDEF_*`): ya is undefined and compiled (wf44); the white-box testset below then does what trie_discard_clause
#   does to a clause that is still running, set_trie_clause_general_undefined (pl-trie.c:5173): every T_DELAY node operand becomes
#   NULL; wf45 reads the global delay list after the call: `[[]+0]` (pl-vmi.c: atrie = ATOM_nil; pl-tabling.c delay_to_data: a NULL
#   answer is consInt(0)). swipl cannot be asked wf45 (that function is internal): its expectation is the C text, the one hand-written pin.
const _WF_FORCED_PROGRAM = raw"""
:- use_module(library(wfs)).
:- table xa/0, xb/0.
xa :- tnot(xb).
xb :- tnot(xa).
"""

const _WF_FORCED_CASES = [
    ("wf40", raw"call_delays(xa, D1), call_delays(xa, D2), R = r(D1, D2)"),
    (
        "wf41",
        raw"'$tbl_existing_variant_table'(0, user:xa, T, _, Sk), '$trie_gen_node'(T, Sk, Leaf), '$tbl_force_truth_value'(Leaf, true, C), R = C"
    ),
    ("wf42", raw"call_delays(xa, D), R = D"),
    (
        "wf43",
        raw"'$tbl_set_delay_list'([]), xa, '$tbl_delay_list'(DL), '$tbl_set_delay_list'([]), R = DL"
    )
]

const _WF_UNDEF_PROGRAM = raw"""
:- use_module(library(wfs)).
:- table ya/0, yb/0.
ya :- tnot(yb).
yb :- tnot(ya).
"""

const _WF_UNDEF_CASES = [
    ("wf44", raw"call_delays(ya, D1), call_delays(ya, D2), R = r(D1, D2)"),
    (
        "wf45",
        raw"'$tbl_set_delay_list'([]), ya, '$tbl_delay_list'(DL), '$tbl_set_delay_list'([]), R = DL"
    )
]

const _WF_FORCED_PINNED = [
    "ok",
    "t_wf40 c[116,95,119,102,52,48]/1(c[114]/2(a[120,97],a[120,97]))",
    "t_wf41 c[116,95,119,102,52,49]/1(i2)",
    "t_wf42 c[116,95,119,102,52,50]/1(a[116,114,117,101])",
    "t_wf43 c[116,95,119,102,52,51]/1(nil)"
]
# wf45 has no swipl pin (see above): it is written by hand in the T_DELAY testset
const _WF_UNDEF_PINNED = [
    "ok", "t_wf44 c[116,95,119,102,52,52]/1(c[114]/2(a[121,97],a[121,97]))"
]

"The tries of `gd` whose compiled clause holds a `T_DELAY` with a node operand (pl-trie.c `trie_clause_refers_to_nodes`)."
_wf_delay_tries(gd) = [
    tr for tr in (LK.trie_entry(gd.tries, i) for i in eachindex(gd.tries)) if
    tr !== nothing && LK.trie_clause_refers_to_nodes(gd, tr)
]

"The driver's answer line for the case `id` with the encoded answer `body`."
_wf_line(id::String, body::String) = "t_$id c" * _wf_codes("t_$id") * "/1(" * body * ")"

# TB4-S5's white-box row is test_tabling_s5_guard.jl (its own file, run first by the mutant's TARGETS: a failing testset in THIS file
# would not stop it, the including testset only fails at its end).

@testset "WFS and the delay list as swipl's (wf0, wf1, wf2, wf3)" begin
    gd, ld, st = _wf_load(_WF_PROGRAM)
    @test st == "ok"
    @test ld.tabling.delay_list != 0                          # init_delay_list at emptyStacks! (pl-setup.c:1558)
    kl = String[st]
    for (id, _) in _WF_CASES
        push!(kl, _wf_ask(gd, ld, "t_$id"))
    end
    @test length(kl) == length(_WF_PINNED)
    for (k, p) in zip(kl, _WF_PINNED)
        k == p || println(stderr, "  ours  ", k, "\n  swipl ", p)
        @test k == p
    end
end

@testset "the compiled clause's T_DELAY (wf40-wf45: TB4-T1, TB4-T4)" begin
    # database 1: xa is conditional when its trie is compiled; forced true afterwards, the clause still runs and must push nothing
    gd, ld, st = _wf_load(_WF_FORCED_PROGRAM, _WF_FORCED_CASES)
    @test st == "ok"
    @test _wf_ask(gd, ld, "t_wf40") == _WF_FORCED_PINNED[2]
    @test !isempty(_wf_delay_tries(gd))                       # reach: the compiled clause holds a T_DELAY with its node
    @test _wf_ask(gd, ld, "t_wf41") == _WF_FORCED_PINNED[3]   # the answer is forced true: Count = 2
    @test !isempty(_wf_delay_tries(gd))                       # the force leaves the compiled clause alive
    @test _wf_ask(gd, ld, "t_wf42") == _WF_FORCED_PINNED[4]   # call_delays through that clause: `true`
    @test _wf_ask(gd, ld, "t_wf43") == _WF_FORCED_PINNED[5]   # the delay list stays empty
    @test _WF_FORCED_PINNED[2] != _WF_FORCED_PINNED[4]        # non-vacuous: undefined before, true after

    # database 2: ya is conditional and compiled; the clause's T_DELAY node operands are then made NULL, which is what
    # trie_discard_clause does to a clause that is still running (set_trie_clause_general_undefined, pl-trie.c:5173)
    gd2, ld2, st2 = _wf_load(_WF_UNDEF_PROGRAM, _WF_UNDEF_CASES)
    @test st2 == "ok"
    @test _wf_ask(gd2, ld2, "t_wf44") == _WF_UNDEF_PINNED[2]
    trs = _wf_delay_tries(gd2)
    @test !isempty(trs)
    for tr in trs
        LK.set_trie_clause_general_undefined(gd, tr.clause_cref.clause)
    end
    @test isempty(_wf_delay_tries(gd2))
    # wf45 is the one HAND-WRITTEN expectation of this file: swipl cannot be asked (the state needs the internal discard of a
    # running clause). It is `[[]+0]`: pl-vmi.c:6240-6248 pushes `atrie = ATOM_nil` for a NULL node operand, and delay_to_data
    # (pl-tabling.c:1660) turns a NULL answer into the integer 0.
    @test _wf_ask(gd2, ld2, "t_wf45") ==
        _wf_line("wf45", "c[91,124,93]/2(c[43]/2(nil,i0),nil)")
end

# ---- T_DELAY under an outer foreign frame, across a collection (FIX-REEVAL-1; tabling/test_reeval_wfs.pl test 6 at 88b83b5e) ----
# `t_delay!` made its term references with `fli_context` still the outer foreign frame: they landed above the live environment
# frames and stretched that frame's `size` over them, so a collection counted the environments' variable slots as term references
# (`GC: sweep_stacks: local_marked = 15`). wf46: ya's compiled clause pushes its delay (the second call goes through the clause),
# `garbage_collect` follows, the answer is the length of the delay list (swipl's, 1). The white-box rows: no foreign frame's size
# changed across the call, and no environment frame lies inside a foreign frame's references.
const _WF_GC_CASES = [
    (
    "wf46",
    raw"call_delays(ya, _), '$tbl_set_delay_list'([]), ya, garbage_collect, '$tbl_delay_list'(DL), '$tbl_set_delay_list'([]), length(DL, N), R = N"
)
]

"The foreign-frame chain from the innermost one: `(base, size)` of each."
function _wf_fli_chain(ld)
    out = Tuple{Int, Int}[]
    fr = ld.fli_context
    while fr != 0
        f = ld.fliframes[fr]
        push!(out, (f.base, f.size))
        fr = f.parent
    end
    return out
end

"`(foreign frame base, environment frame base)` for every environment frame inside a foreign frame's term references."
function _wf_env_in_fli(ld)
    bad = Tuple{Int, Int}[]
    fr = ld.fli_context
    while fr != 0
        f = ld.fliframes[fr]
        env = ld.environment_frame
        while env != 0
            b = ld.frames[env].base
            f.base < b < f.base + LK.SIZEOF_FLIFRAME + f.size && push!(bad, (f.base, b))
            env = ld.frames[env].parent
        end
        fr = f.parent
    end
    return bad
end

"`pred/1` asked once under an outer foreign frame: `(first answer line, chain before, chain after, environments inside)`."
function _wf_ask_chain(gd, ld, pred::String)
    proc = LK.isCurrentProcedure(sym_key(_wfs(pred)), 1, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_WF, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    before = _wf_fli_chain(ld)
    rc = LK.PL_next_solution(gd, ld, qid)
    line = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        pred * " " * _wf_enc(mk_expr(_WF, _WF[_wfs(pred), lk_answers(ld, (a:a)...)...]))
    else
        "rc=$rc"
    end
    after = _wf_fli_chain(ld)
    bad = _wf_env_in_fli(ld)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return line, before, after, bad
end

@testset "T_DELAY confines its term references to a foreign frame, across a collection (wf46)" begin
    gd, ld, st = _wf_load(_WF_UNDEF_PROGRAM, _WF_GC_CASES)
    @test st == "ok"
    line, before, after, bad = _wf_ask_chain(gd, ld, "t_wf46")
    @test line == _wf_line("wf46", "i1")                      # the call completed (no `local_marked` error), one delay on the list
    @test !isempty(_wf_delay_tries(gd))                       # reach: after the call ya's trie is compiled, its clause holds a T_DELAY
    @test length(before) >= 2                                 # the outer foreign frames the query runs under
    # PL_next_solution opened the query's own foreign frame: it holds no references (T_DELAY made its refs in it before the fix:
    # `size` > 0), and the frames below it are as they were
    k = length(after) - length(before)
    @test k >= 1 && after[(k + 1):end] == before
    @test all(f -> f[2] == 0, after[1:k])                     # no foreign frame grew over the call
    @test isempty(bad)                                        # no environment frame inside a foreign frame's references
end

@testset "the WFS rows are not vacuous" begin
    @test _WF_PINNED[1] == "ok"
    @test length(_WF_PINNED) == length(_WF_CASES) + 1
    for pre in ("wf0", "wf1", "wf2", "wf3")
        ids = [id for (id, _) in _WF_CASES if startswith(id, pre)]
        @test !isempty(ids)
        @test length([l for l in _WF_PINNED if any(id -> startswith(l, "t_$id "), ids)]) ==
            length(ids)
    end
    ans(id) = split(only(filter(l -> startswith(l, "t_$id "), _WF_PINNED)), " "; limit=2)[2]
    @test ans("wf01") != ans("wf02")          # the empty delay list, then one set
    @test ans("wf03") != ans("wf04")          # Delays0 alone, then the global list in front of it
    @test ans("wf20") != ans("wf23")          # an undefined answer has its delay, an unconditional one `true`
    @test ans("wf25") != ans("wf26")          # undefined succeeds, false fails
    @test ans("wf31") != ans("wf33")          # a conditional answer extends the delay list, unconditional ones do not
    @test ans("wf34") != ans("wf35")          # two delays in one set (`,`), two sets (`;`)
    @test ans("wf35") != ans("wf36")          # two different sets, two equal sets that collapse into one
    @test ans("wf30") != ans("wf29")          # three tables read (`r(no,yes,yes)`), not the single `no`
    @test length(_WF_FORCED_PINNED) == length(_WF_FORCED_CASES) + 1
    @test length(_WF_UNDEF_PINNED) == 2       # wf44 only: wf45 is hand-written in its own testset
end

@testset "the WFS pins are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "TB4 LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
        # without swipl the pins are all there is: the load line `ok`, then one `t_<id> answer` line per case, in order
        @test _WF_PINNED[1] == "ok"
        @test [first(split(l, " ")) for l in _WF_PINNED[2:end]] ==
            ["t_$id" for (id, _) in _WF_CASES]
    else
        f = joinpath(mktempdir(), "wf_swipl.pl")
        write(f, _wf_text(_WF_PROGRAM, _WF_CASES))
        @test _wf_swipl_lines(f, ["t_$id" for (id, _) in _WF_CASES]) == _WF_PINNED
    end
end

@testset "the T_DELAY pins are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "TB4 T_DELAY LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
        @test _WF_FORCED_PINNED[1] == "ok"
        @test [first(split(l, " ")) for l in _WF_FORCED_PINNED[2:end]] ==
            ["t_$id" for (id, _) in _WF_FORCED_CASES]
        @test _WF_UNDEF_PINNED[1] == "ok"
        @test [first(split(l, " ")) for l in _WF_UNDEF_PINNED[2:end]] == ["t_wf44"]
    else
        f = joinpath(mktempdir(), "wf_forced_swipl.pl")
        write(f, _wf_text(_WF_FORCED_PROGRAM, _WF_FORCED_CASES))
        @test _wf_swipl_lines(f, ["t_$id" for (id, _) in _WF_FORCED_CASES]) ==
            _WF_FORCED_PINNED
        # the undefined program: wf44 only, wf45 needs the internal discard of a running clause
        f2 = joinpath(mktempdir(), "wf_undef_swipl.pl")
        write(f2, _wf_text(_WF_UNDEF_PROGRAM, _WF_UNDEF_CASES))
        @test _wf_swipl_lines(f2, ["t_wf44"]) == _WF_UNDEF_PINNED
        f3 = joinpath(mktempdir(), "wf_gc_swipl.pl")
        write(f3, _wf_text(_WF_UNDEF_PROGRAM, _WF_GC_CASES))
        @test _wf_swipl_lines(f3, ["t_wf46"]) == ["ok", _wf_line("wf46", "i1")]
    end
end
