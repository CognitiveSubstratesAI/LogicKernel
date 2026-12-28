# ORIGINAL: QQREAD's gate — quasi-quotations of pl-read.c (`read_qq_start`, `read_qq_resume`, `get_quasi_quotation`, `is_quasi_quotation_syntax`,
# `parse_quasi_quotations`, the `quasi_quotations(Q)` read option, `$qq_open/2`) against swipl 10.1.20 (the pin of pl-read.c is 18168e62).
# test/core_text/test_quasi_quotation_swipl.jl — `{|Syntax||Text|}` read by read_term/2,3 and read_term_from_atom/3:
#   * TWO PROGRAMS, each consulted by the kernel's loader, its cases `t_<id>(R)` run IN ORDER in one database (the machinery of
#     test_read_stream_swipl.jl: every answer line is swipl's, PINNED — swipl 10.1.20, LC_ALL=C, two byte-identical runs of the generator —
#     and with `swipl` on PATH the live answers are compared with the pins too):
#       - program A: no hook, no syntax defined. The `quasi_quotations(Q)` option collects `quasi_quotation(Syntax, Codes, VarNames, Result)`
#         (rows qo01-qo25); without the option every text is a syntax error, `unknown_quasi_quotation_syntax` first (qs01-qs14); unterminated
#         quotations (qs15-qs20) and a text opened by `[ |` (qs21);
#         `$qq_open/2`'s argument errors (qe01-qe07).
#       - program B: syntaxes up/4, cs/4, pos/4, vv/4 ... declared with `'$set_predicate_attribute'(…, quasi_quotation_syntax, true)` and a
#         `system:'$parse_quasi_quotations'/2` written as library(quasi_quotations) does (the kernel loads no library from its boot):
#         the hook is called with the quotations of the term, reads the text through `$qq_open/2` (rows qh01-qh24).
#   * qe07 and qk01 are swipl 11.1.0's (af9e2e7e): a plain integer is no address, type_error(address, I).
#     qh18 too: in `{|cs||}` no `|}` follows the `||`, so the text has no end.
#   * KERNEL-ONLY rows (qk01-qk04): a handle that names no read has no defined answer in swipl, so the kernel's answer is hand-written:
#     DIVERGES from upstream (src/pl-read.jl `_QQ_LIVE`): existence_error(read_context, Handle).
#     qk03: BOTH handles of a two-quotation read are dead after it; qk04: a handle whose length reaches the end of the read buffer (the
#     buffer's size is the kernel's FASTBUFFERSIZE, 256; swipl's differs).
#   * NOT TESTED against swipl: `{|x||}` WITH the option (no swipl answer is pinned; the
#     kernel gives the empty text); a clause whose head holds a quotation.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the reader, built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _QQ = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_qqs(x) = lk_sym(_QQ, Symbol(x))

_qq_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
"A term as the driver's `enc/1` writes it: `V<i>` by first occurrence, atoms and functors by their codes."
function _qq_enc(t::_QQ, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        is_blob(t) && return "stream"           # the stream blobs of a permission_error / existence_error
        return is_nil(t) ? "nil" : "a" * _qq_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _qq_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _qq_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_qq_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

# the swipl side: the driver of test_at_body_swipl.jl (consult, then every answer of each t_<id>/1, `enc`oded)
const _QQ_DRIVER = raw"""
enc(T) :- enc(T, [], _).
enc(V, S0, S) :- var(V), !, ( vidx(S0, V, 0, I) -> S = S0 ; length(S0, I), append(S0, [V], S) ), format("V~w", [I]).
enc(T, S, S) :- blob(T, stream), !, write(stream).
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
function _qq_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _QQ_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        withenv("LC_ALL" => "C") do
            read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
        end
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end


"The kernel's lines for `names` after consulting `path`, as the driver writes swipl's. A Julia exception out of a row is its line: `jlerr <type> <what>`."
function _qq_kernel(path::String, names::Vector{String})
    gd = LK.PL_global_data{_QQ}()
    ld = LK.PL_local_data{_QQ}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * _qq_enc(ball::_QQ)]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_qqs(name)), 1, LK.MODULE_user(gd))
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        sols = String[]
        rld = LK.PL_local_data{_QQ}(gd)        # a fresh engine per row: a Julia exception leaves no frame behind
        try
            fid = LK.PL_open_foreign_frame(rld)
            a = LK.PL_new_term_refs(rld, 1)
            LK.putSlotValue!(rld, a + 1, mk_var(_QQ, LK.fresh_var_keys!(1)), LK.PutVarMap())
            qid = LK.PL_open_query(
                gd, rld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
            )
            n = 0
            while (n += 1) <= 50
                rc = LK.PL_next_solution(gd, rld, qid)
                if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                    push!(
                        sols,
                        _qq_enc(
                            mk_expr(_QQ, _QQ[_qqs(name), lk_answers(rld, (a:a)...)...])
                        )
                    )
                    rc == LK.PL_S_LAST && break
                elseif rc == LK.PL_S_EXCEPTION
                    push!(sols, "exception")
                    break
                else
                    break
                end
            end
            LK.PL_close_query(rld, qid)
            LK.PL_close_foreign_frame(rld, fid)
        catch e
            sols = [
                "jlerr $(nameof(typeof(e)))" * (e isa LK.NotPortedError ? " $(e.what)" : "")
            ]
        end
        push!(out, "$name" * join(" " .* sols))
    end
    return out
end


const _QQ_PROG_A = raw"""
qq_str(Text, S) :- open_string(Text, S).
"""

const _QQ_PROG_B = raw"""
qq_str(Text, S) :- open_string(Text, S).
:- '$set_predicate_attribute'(user:up/4, quasi_quotation_syntax, true).
:- '$set_predicate_attribute'(user:cs/4, quasi_quotation_syntax, true).
:- '$set_predicate_attribute'(user:pos/4, quasi_quotation_syntax, true).
:- '$set_predicate_attribute'(user:nope/4, quasi_quotation_syntax, true).
:- '$set_predicate_attribute'(user:boom/4, quasi_quotation_syntax, true).
:- '$set_predicate_attribute'(user:vv/4, quasi_quotation_syntax, true).
:- '$set_predicate_attribute'(user:keep/4, quasi_quotation_syntax, true).
plain(_, _, _, _).
codes(S, L) :- get_code(S, C), ( C == -1 -> L = [] ; L = [C|T], codes(S, T) ).
up(Content, Args, _, got(T, Args)) :- '$qq_open'(Content, S), read_term(S, T, []), close(S).
cs(Content, _, _, R) :- '$qq_open'(Content, S), codes(S, R), close(S).
pos(Content, _, _, L-LP) :- '$qq_open'(Content, S), line_count(S, L), line_position(S, LP), close(S).
nope(_, _, _, _) :- fail.
boom(_, _, _, _) :- throw(oops).
vv(_, _, Vars, g(V)) :- Vars = [_=V|_].
keep(Content, _, _, Content).
system:'$parse_quasi_quotations'([], _).
system:'$parse_quasi_quotations'([quasi_quotation(Syn, C, V, R)|T], M) :-
    Syn =.. [N|A], call(M:N, C, A, V, R), system:'$parse_quasi_quotations'(T, M).
:- dynamic r1/1, r2/1, r3/1.
:- assertz(r1({|pos||x|})).
:- assertz(r2(f(a,
  {|pos||
 xy|}, b))).
:- assertz(r3({|up||
  a(1).|})).
:- '$set_predicate_attribute'(user:forge2/4, quasi_quotation_syntax, true).
:- '$set_predicate_attribute'(user:outs/4, quasi_quotation_syntax, true).
forge2(Content, [St, Ln], _, N) :-
    Content = '$quasi_quotation'(H, _, _), '$qq_open'('$quasi_quotation'(H, St, Ln), S), codes(S, L), close(S), length(L, N).
inputs(N) :- findall(S, stream_property(S, input), L), length(L, N).
outs(Content, [Out], _, F-N) :-
    inputs(N0), catch('$qq_open'(Content, Out), error(F, _), true), inputs(N1), N is N1 - N0.
:- dynamic kept/1.
:- '$set_predicate_attribute'(user:keep2/4, quasi_quotation_syntax, true).
keep2(Content, _, _, kept) :- assertz(kept(Content)).
:- multifile prolog:comment_hook/4.
prolog:comment_hook(_, _, _, _) :- kept(Q), '$qq_open'(Q, S), codes(S, L), close(S), retractall(kept(_)), assertz(kept(L)).
in_hook(T, L) :-
    qq_str('% c\nx({|keep2||abc|}).', S), read_clause(S, T, [process_comment(true)]), close(S), kept(L), retractall(kept(_)).
:- '$set_predicate_attribute'(user:forge/4, quasi_quotation_syntax, true).
forge(Content, _, _, N) :-
    Content = '$quasi_quotation'(H, _, _), '$qq_open'('$quasi_quotation'(H, 0, 256), S), codes(S, L), close(S), length(L, N).
"""

# (id, wrapper, goal): wrapper 'b' keeps the whole ball (`raised(E)`), 'f' only its formal term (`raised(Formal)`); `R` is the answer
const _QQ_CASES_A = [
    (
        "qo01",
        'b',
        raw"""read_term_from_atom('{|x||ab|}', T, [quasi_quotations(Q)]), R = T-Q"""
    ),
    (
        "qo02",
        'b',
        raw"""read_term_from_atom('{|x|||}', T, [quasi_quotations(Q)]), R = T-Q"""
    ),
    (
        "qo03",
        'b',
        raw"""atom_codes(A, [123,124,120,124,124,233,8364,124,125]), read_term_from_atom(A, T, [quasi_quotations(Q)]), R = T-Q"""
    ),
    (
        "qo04",
        'b',
        raw"""read_term_from_atom('f({|x||a|}, {|y||b|})', T, [quasi_quotations(Q)]), R = T-Q"""
    ),
    (
        "qo05",
        'b',
        raw"""read_term_from_atom('f(X,{|x||a|},Y)', T, [quasi_quotations(Q), variable_names(Vs)]), R = T-Q-Vs"""
    ),
    (
        "qo06",
        'b',
        raw"""read_term_from_atom('{|x(1,Y)||ab|}', T, [quasi_quotations(Q), variable_names(Vs)]), R = T-Q-Vs"""
    ),
    (
        "qo07",
        'b',
        raw"""read_term_from_atom('{|user:x||ab|}', T, [quasi_quotations(Q)]), R = T-Q"""
    ),
    (
        "qo08",
        'b',
        raw"""read_term_from_atom('{|x||a|b||c|}', T, [quasi_quotations(Q)]), R = T-Q"""
    ),
    (
        "qo09",
        'b',
        raw"""atom_codes(A, [123,124,120,124,124,97,125,10,98,124,125]), read_term_from_atom(A, T, [quasi_quotations(Q)]), R = T-Q"""
    ),
    (
        "qo10",
        'b',
        raw"""qq_str('f(X,{|x||a|}).', S), read_term(S, T, [quasi_quotations(Q), variable_names(Vs)]), R = T-Q-Vs"""
    ),
    (
        "qo11",
        'b',
        raw"""read_term_from_atom('f({|x||ab|})', T, [quasi_quotations(Q), subterm_positions(P)]), R = T-Q-P"""
    ),
    (
        "qo12",
        'b',
        raw"""read_term_from_atom('{|x(1,Y)||ab|}', T, [quasi_quotations(Q), subterm_positions(P)]), R = T-Q-P"""
    ),
    (
        "qo13",
        'b',
        raw"""read_term_from_atom('{|user:x||ab|}', T, [quasi_quotations(Q), subterm_positions(P)]), R = T-Q-P"""
    ),
    (
        "qo14",
        'b',
        raw"""qq_str('a. {|x||b|}.', S), read_term(S, T1, [quasi_quotations(Q1)]), read_term(S, T2, [quasi_quotations(Q2)]), R = T1-Q1-T2-Q2"""
    ),
    (
        "qo15",
        'b',
        raw"""read_term_from_atom('f(a)', T, [quasi_quotations(Q)]), R = T-Q"""
    ),
    (
        "qo16",
        'b',
        raw"""( read_term_from_atom('{|x||ab|}', T, [quasi_quotations([])]) -> R = yes ; R = no )"""
    ),
    (
        "qo17",
        'b',
        raw"""read_term_from_atom('f(X,{|x||a|})', T, [quasi_quotations(Q), singletons(S)]), R = T-Q-S"""
    ),
    (
        "qo18",
        'b',
        raw"""read_term_from_atom('{|1||a|}', T, [quasi_quotations(Q)]), R = T-Q"""
    ),
    (
        "qo19",
        'b',
        raw"""read_term_from_atom('{|X||a|}', T, [quasi_quotations(Q)]), R = T-Q"""
    ),
    (
        "qo20",
        'b',
        raw"""read_term_from_atom('f(a)', T, [quasi_quotations(Q), quasi_quotations(Q2)]), R = T-Q-Q2"""
    ),
    (
        "qo21",
        'b',
        raw"""read_term_from_atom('{|x||a}b|}', T, [quasi_quotations(Q)]), R = T-Q"""
    ),
    (
        "qo22",
        'b',
        raw"""read_term_from_atom('{|x||a}|b|}', T, [quasi_quotations(Q)]), R = T-Q"""
    ),
    (
        "qo23",
        'b',
        raw"""( read_term_from_atom('{|x||a|}', T, [quasi_quotations([A|foo])]) -> R = yes ; R = no )"""
    ),
    (
        "qo24",
        'b',
        raw"""( read_term_from_atom('{|x||a|}', T, [quasi_quotations([A,B])]) -> R = yes ; R = no )"""
    ),
    (
        "qo25",
        'b',
        raw"""read_term_from_atom('{|x||a|}', T, [quasi_quotations([A|Tl])]), R = T-A-Tl"""
    ),
    (
        "qs01",
        'b',
        raw"""read_term_from_atom('{|a}', T, []), R = T"""
    ),
    (
        "qs02",
        'b',
        raw"""read_term_from_atom('{|x||y|}', T, []), R = T"""
    ),
    (
        "qs03",
        'b',
        raw"""read_term_from_atom('f({|x||y|})', T, []), R = T"""
    ),
    (
        "qs04",
        'b',
        raw"""read_term_from_atom('{|x||}', T, []), R = T"""
    ),
    (
        "qs05",
        'b',
        raw"""read_term_from_atom('{|x||y}', T, []), R = T"""
    ),
    (
        "qs06",
        'b',
        raw"""read_term_from_atom('{|1||y|}', T, []), R = T"""
    ),
    (
        "qs07",
        'b',
        raw"""read_term_from_atom('{|X||y|}', T, []), R = T"""
    ),
    (
        "qs08",
        'b',
        raw"""read_term_from_atom('{|x(1)||y|}', T, []), R = T"""
    ),
    (
        "qs09",
        'b',
        raw"""read_term_from_atom('{|x|y|}', T, []), R = T"""
    ),
    (
        "qs10",
        'b',
        raw"""read_term_from_atom('{|user:x||y|}', T, []), R = T"""
    ),
    (
        "qs11",
        'b',
        raw"""read_term_from_atom('a||b', T, []), R = T"""
    ),
    (
        "qs12",
        'b',
        raw"""read_term_from_atom('{|x||{|y||z|}|}', T, []), R = T"""
    ),
    (
        "qs13",
        'b',
        raw"""qq_str('{|x||y|}.', S), read_term(S, T, []), R = T"""
    ),
    (
        "qs14",
        'b',
        raw"""qq_str('{|x||y}', S), read_term(S, T, []), R = T"""
    ),
    (
        "qs15",
        'b',
        raw"""read_term_from_atom('{|up||text', T, []), R = T"""
    ),
    (
        "qs16",
        'b',
        raw"""read_term_from_atom('{|up||text|', T, [quasi_quotations(Q)]), R = T-Q"""
    ),
    (
        "qs17",
        'b',
        raw"""read_term_from_atom('{|up||', T, [quasi_quotations(Q)]), R = T-Q"""
    ),
    (
        "qs18",
        'b',
        raw"""qq_str('{|up||text', S), read_term(S, T, [quasi_quotations(Q)]), R = T-Q"""
    ),
    (
        "qs19",
        'b',
        raw"""read_term_from_atom('{|x[|abc', T, [quasi_quotations(Q)]), R = T-Q"""
    ),
    (
        "qs20",
        'b',
        raw"""read_term_from_atom('{|x[|', T, [quasi_quotations(Q)]), R = T-Q"""
    ),
    (
        "qs21",
        'b',
        raw"""read_term_from_atom('{|x [ |abc|}', T, [quasi_quotations(Q)]), R = T-Q"""
    ),
    (
        "qe01",
        'f',
        raw"""'$qq_open'(a, S), R = S"""
    ),
    (
        "qe02",
        'f',
        raw"""'$qq_open'(_, S), R = S"""
    ),
    (
        "qe03",
        'f',
        raw"""'$qq_open'('$quasi_quotation'(1,2), S), R = S"""
    ),
    (
        "qe04",
        'f',
        raw"""'$qq_open'('$quasi_quotation'(a,0,0), S), R = S"""
    ),
    (
        "qe05",
        'f',
        raw"""'$qq_open'('$quasi_quotation'(_,0,0), S), R = S"""
    ),
    (
        "qe06",
        'f',
        raw"""'$qq_open'('$quasi_quotation'(1.5,0,0), S), R = S"""
    ),
    (
        "qe07",
        'f',
        raw"""'$qq_open'('$quasi_quotation'(1,a,0), S), R = S"""
    )
]

const _QQ_CASES_B = [
    (
        "qh01",
        'b',
        raw"""read_term_from_atom('{|up||a(1).|}', T, []), R = T"""
    ),
    (
        "qh02",
        'b',
        raw"""read_term_from_atom('{|up(x,y)||b(2).|}', T, []), R = T"""
    ),
    (
        "qh03",
        'b',
        raw"""read_term_from_atom('f({|up||a(1).|}, {|up||c.|})', T, []), R = T"""
    ),
    (
        "qh04",
        'b',
        raw"""read_term_from_atom('{|up||a(1).|} + {|up||b.|}', T, []), R = T"""
    ),
    (
        "qh05",
        'b',
        raw"""read_term_from_atom('{|up||a(.|}', T, []), R = T"""
    ),
    (
        "qh06",
        'b',
        raw"""atom_codes(A, [123,124,117,112,124,124,10,32,32,97,40,46,124,125]), read_term_from_atom(A, T, []), R = T"""
    ),
    (
        "qh07",
        'b',
        raw"""( read_term_from_atom('{|nope||x|}', T, []) -> R = yes ; R = no )"""
    ),
    (
        "qh08",
        'b',
        raw"""read_term_from_atom('{|boom||x|}', T, []), R = T"""
    ),
    (
        "qh09",
        'b',
        raw"""read_term_from_atom('{|plain||y|}', T, []), R = T"""
    ),
    (
        "qh10",
        'b',
        raw"""read_term_from_atom('f(X,{|vv||a|})', T, [singletons(S)]), R = T-S"""
    ),
    (
        "qh11",
        'b',
        raw"""read_term_from_atom('f(X,{|up||a(1).|})', T, [singletons(S)]), R = T-S"""
    ),
    (
        "qh12",
        'b',
        raw"""read_term_from_atom('f(X,{|vv||a|})', T, [variable_names(Vs)]), R = T-Vs"""
    ),
    (
        "qh13",
        'b',
        raw"""atom_codes(A, [123,124,117,112,124,124,233,46,124,125]), read_term_from_atom(A, T, []), R = T"""
    ),
    (
        "qh14",
        'b',
        raw"""read_term_from_atom('{|cs||ab|}', T, []), R = T"""
    ),
    (
        "qh15",
        'b',
        raw"""read_term_from_atom('{|cs|||}', T, []), R = T"""
    ),
    (
        "qh16",
        'b',
        raw"""atom_codes(A, [123,124,99,115,124,124,233,8364,124,125]), read_term_from_atom(A, T, []), R = T"""
    ),
    (
        "qh17",
        'b',
        raw"""read_term_from_atom('{|cs||a|b|}', T, []), R = T"""
    ),
    (
        "qh18",
        'f',
        raw"""read_term_from_atom('{|cs||}', T, []), R = T"""
    ),
    (
        "qh19",
        'b',
        raw"""qq_str('f({|cs||xy|}).', S), read_term(S, T, []), R = T"""
    ),
    (
        "qh20",
        'b',
        raw"""r1(R)"""
    ),
    (
        "qh21",
        'b',
        raw"""r2(R)"""
    ),
    (
        "qh22",
        'b',
        raw"""r3(R)"""
    ),
    (
        "qh23",
        'b',
        raw"""read_term_from_atom('{|cs||a}b|}', T, []), R = T"""
    ),
    (
        "qh24",
        'b',
        raw"""read_term_from_atom('{|cs||a}|b|}', T, []), R = T"""
    ),
    # a forged range inside the buffer; the stream `$qq_open/2` leaves when its second argument is bound; the comment hook of
    # read_clause/3 runs before the read data is freed: a quotation kept by its syntax is still open there
    ("qh25", 'b', raw"""read_term_from_atom('{|forge2(2,3)||ab|}', T, []), R = T"""),
    ("qh26", 'b', raw"""read_term_from_atom('{|outs(foo)||ab|}', T, []), R = T"""),
    ("qh27", 'b', raw"""in_hook(T, L), R = T-L""")
]

# KERNEL-ONLY rows of program B: (id, wrapper, goal, the kernel's exact line); swipl is not asked
const _QQ_KNOWN_B = [
    (
        "qk01",
        'f',
        raw"""'$qq_open'('$quasi_quotation'(999,0,0), S), R = S""",
        "t_qk01 c[116,95,113,107,48,49]/1(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[97,100,100,114,101,115,115],i999)))"
    ),
    (
        "qk02",
        'b',
        raw"""read_term_from_atom('{|keep||ab|}', T, []), catch('$qq_open'(T, _), error(existence_error(read_context, '$quasi_quotation'(_, B, L)), _), R = gone(B, L))""",
        "t_qk02 c[116,95,113,107,48,50]/1(c[103,111,110,101]/2(i8,i2))"
    ),
    (
        # BOTH handles of one read end with it (mutant QQ-E2: a handle made per quotation leaves the first one live): `f(` is 2
        # characters, the first text starts at 2 + 8 (`{|keep||`) = 10, the second at 2 + 12 (`{|keep||ab|}`) + 2 (`, `) + 8 = 24
        "qk03",
        'b',
        raw"""read_term_from_atom('f({|keep||ab|}, {|keep||cd|})', T, []), T = f(H1, H2), catch('$qq_open'(H1, _), error(existence_error(read_context, '$quasi_quotation'(_, B1, L1)), _), R1 = gone(B1, L1)), catch('$qq_open'(H2, _), error(existence_error(read_context, '$quasi_quotation'(_, B2, L2)), _), R2 = gone(B2, L2)), R = R1-R2""",
        "t_qk03 c[116,95,113,107,48,51]/1(c[45]/2(c[103,111,110,101]/2(i10,i2),c[103,111,110,101]/2(i24,i2)))"
    ),
    (
        # a forged length that reaches the buffer's last byte opens (mutant QQ-O3: the copy takes one byte past the length, out of the
        # buffer): the hook `forge` opens `(Handle, 0, 256)` and counts the codes of the stream, FASTBUFFERSIZE = 256 bytes, all ASCII
        "qk04",
        'b',
        raw"""read_term_from_atom('{|forge||ab|}', T, []), R = T""",
        "t_qk04 c[116,95,113,107,48,52]/1(i256)"
    ),
    (
        # a forged range that leaves the buffer ends where the buffer ends: upstream reads the memory behind it (`$qq_open/2`)
        "qk05",
        'b',
        raw"""read_term_from_atom('{|forge2(0,257)||ab|}', T, []), R = T""",
        "t_qk05 c[116,95,113,107,48,53]/1(i256)"
    ),
    (
        "qk06",
        'b',
        raw"""read_term_from_atom('{|forge2(1000,9223372036854775807)||ab|}', T, []), R = T""",
        "t_qk06 c[116,95,113,107,48,54]/1(i0)"
    ),
    (
        "qk07",
        'b',
        raw"""term_to_atom(T, '{|keep||ab|}'), catch('$qq_open'(T, _), error(existence_error(read_context, '$quasi_quotation'(_, B, L)), _), R = gone(B, L))""",
        "t_qk07 c[116,95,113,107,48,55]/1(c[103,111,110,101]/2(i8,i2))"
    ),
    (
        "qk08",
        'b',
        raw"""qq_str('{|keep||ab|}.', S), read(S, T), close(S), catch('$qq_open'(T, _), error(existence_error(read_context, '$quasi_quotation'(_, B, L)), _), R = gone(B, L))""",
        "t_qk08 c[116,95,113,107,48,56]/1(c[103,111,110,101]/2(i8,i2))"
    )
]

# swipl 10.1.20's lines (the driver's output: `ok`, then one line per case)
const _QQ_PIN_A = [
    "ok",
    "t_qo01 c[116,95,113,111,48,49]/1(c[45]/2(V0,c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(a[120],c[91,124,93]/2(i97,c[91,124,93]/2(i98,nil)),nil,V0),nil)))",
    "t_qo02 c[116,95,113,111,48,50]/1(c[45]/2(V0,c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(a[120],nil,nil,V0),nil)))",
    "t_qo03 c[116,95,113,111,48,51]/1(c[45]/2(V0,c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(a[120],c[91,124,93]/2(i233,c[91,124,93]/2(i8364,nil)),nil,V0),nil)))",
    "t_qo04 c[116,95,113,111,48,52]/1(c[45]/2(c[102]/2(V0,V1),c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(a[120],c[91,124,93]/2(i97,nil),nil,V0),c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(a[121],c[91,124,93]/2(i98,nil),nil,V1),nil))))",
    "t_qo05 c[116,95,113,111,48,53]/1(c[45]/2(c[45]/2(c[102]/3(V0,V1,V2),c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(a[120],c[91,124,93]/2(i97,nil),c[91,124,93]/2(c[61]/2(a[88],V0),c[91,124,93]/2(c[61]/2(a[89],V2),nil)),V1),nil)),c[91,124,93]/2(c[61]/2(a[88],V0),c[91,124,93]/2(c[61]/2(a[89],V2),nil))))",
    "t_qo06 c[116,95,113,111,48,54]/1(c[45]/2(c[45]/2(V0,c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(c[120]/2(i1,V1),c[91,124,93]/2(i97,c[91,124,93]/2(i98,nil)),c[91,124,93]/2(c[61]/2(a[89],V1),nil),V0),nil)),c[91,124,93]/2(c[61]/2(a[89],V1),nil)))",
    "t_qo07 c[116,95,113,111,48,55]/1(c[45]/2(V0,c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(c[58]/2(a[117,115,101,114],a[120]),c[91,124,93]/2(i97,c[91,124,93]/2(i98,nil)),nil,V0),nil)))",
    "t_qo08 c[116,95,113,111,48,56]/1(c[45]/2(V0,c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(a[120],c[91,124,93]/2(i97,c[91,124,93]/2(i124,c[91,124,93]/2(i98,c[91,124,93]/2(i124,c[91,124,93]/2(i124,c[91,124,93]/2(i99,nil)))))),nil,V0),nil)))",
    "t_qo09 c[116,95,113,111,48,57]/1(c[45]/2(V0,c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(a[120],c[91,124,93]/2(i97,c[91,124,93]/2(i125,c[91,124,93]/2(i10,c[91,124,93]/2(i98,nil)))),nil,V0),nil)))",
    "t_qo10 c[116,95,113,111,49,48]/1(c[45]/2(c[45]/2(c[102]/2(V0,V1),c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(a[120],c[91,124,93]/2(i97,nil),c[91,124,93]/2(c[61]/2(a[88],V0),nil),V1),nil)),c[91,124,93]/2(c[61]/2(a[88],V0),nil)))",
    "t_qo11 c[116,95,113,111,49,49]/1(c[45]/2(c[45]/2(c[102]/1(V0),c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(a[120],c[91,124,93]/2(i97,c[91,124,93]/2(i98,nil)),nil,V0),nil)),c[116,101,114,109,95,112,111,115,105,116,105,111,110]/5(i0,i12,i0,i1,c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110,95,112,111,115,105,116,105,111,110]/5(i2,i11,a[120],c[45]/2(i4,i5),c[45]/2(i7,i9)),nil))))",
    "t_qo12 c[116,95,113,111,49,50]/1(c[45]/2(c[45]/2(V0,c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(c[120]/2(i1,V1),c[91,124,93]/2(i97,c[91,124,93]/2(i98,nil)),c[91,124,93]/2(c[61]/2(a[89],V1),nil),V0),nil)),c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110,95,112,111,115,105,116,105,111,110]/5(i0,i14,c[120]/2(i1,V1),c[116,101,114,109,95,112,111,115,105,116,105,111,110]/5(i2,i8,i2,i3,c[91,124,93]/2(c[45]/2(i4,i5),c[91,124,93]/2(c[45]/2(i6,i7),nil))),c[45]/2(i10,i12))))",
    "t_qo13 c[116,95,113,111,49,51]/1(c[45]/2(c[45]/2(V0,c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(c[58]/2(a[117,115,101,114],a[120]),c[91,124,93]/2(i97,c[91,124,93]/2(i98,nil)),nil,V0),nil)),c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110,95,112,111,115,105,116,105,111,110]/5(i0,i14,c[58]/2(a[117,115,101,114],a[120]),c[116,101,114,109,95,112,111,115,105,116,105,111,110]/5(i2,i8,i6,i7,c[91,124,93]/2(c[45]/2(i2,i6),c[91,124,93]/2(c[45]/2(i7,i8),nil))),c[45]/2(i10,i12))))",
    "t_qo14 c[116,95,113,111,49,52]/1(c[45]/2(c[45]/2(c[45]/2(a[97],nil),V0),c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(a[120],c[91,124,93]/2(i98,nil),nil,V0),nil)))",
    "t_qo15 c[116,95,113,111,49,53]/1(c[45]/2(c[102]/1(a[97]),nil))",
    "t_qo16 c[116,95,113,111,49,54]/1(a[110,111])",
    "t_qo17 c[116,95,113,111,49,55]/1(c[45]/2(c[45]/2(c[102]/2(V0,V1),c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(a[120],c[91,124,93]/2(i97,nil),c[91,124,93]/2(c[61]/2(a[88],V0),nil),V1),nil)),c[91,124,93]/2(c[61]/2(a[88],V0),nil)))",
    "t_qo18 c[116,95,113,111,49,56]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(c[105,110,118,97,108,105,100,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110,95,115,121,110,116,97,120]/1(i1)),c[115,116,114,105,110,103]/2(s[123,124,49,124,124,97,124,125,32,46,32],i2))))",
    "t_qo19 c[116,95,113,111,49,57]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(c[105,110,118,97,108,105,100,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110,95,115,121,110,116,97,120]/1(V0)),c[115,116,114,105,110,103]/2(s[123,124,88,124,124,97,124,125,32,46,32],i2))))",
    "t_qo20 c[116,95,113,111,50,48]/1(c[45]/2(c[45]/2(c[102]/1(a[97]),V0),nil))",
    "t_qo21 c[116,95,113,111,50,49]/1(c[45]/2(V0,c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(a[120],c[91,124,93]/2(i97,c[91,124,93]/2(i125,c[91,124,93]/2(i98,nil))),nil,V0),nil)))",
    "t_qo22 c[116,95,113,111,50,50]/1(c[45]/2(V0,c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(a[120],c[91,124,93]/2(i97,c[91,124,93]/2(i125,c[91,124,93]/2(i124,c[91,124,93]/2(i98,nil)))),nil,V0),nil)))",
    "t_qo23 c[116,95,113,111,50,51]/1(a[110,111])",
    "t_qo24 c[116,95,113,111,50,52]/1(a[110,111])",
    "t_qo25 c[116,95,113,111,50,53]/1(c[45]/2(c[45]/2(V0,c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(a[120],c[91,124,93]/2(i97,nil),nil,V0)),nil))",
    "t_qs01 c[116,95,113,115,48,49]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(a[99,97,110,110,111,116,95,115,116,97,114,116,95,116,101,114,109]),c[115,116,114,105,110,103]/2(s[123,124,97,125,32,46,32],i2))))",
    "t_qs02 c[116,95,113,115,48,50]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(c[117,110,107,110,111,119,110,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110,95,115,121,110,116,97,120]/2(a[120],a[117,115,101,114])),c[115,116,114,105,110,103]/2(s[123,124,120,124,124,121,124,125,32,46,32],i2))))",
    "t_qs03 c[116,95,113,115,48,51]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(c[117,110,107,110,111,119,110,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110,95,115,121,110,116,97,120]/2(a[120],a[117,115,101,114])),c[115,116,114,105,110,103]/2(s[102,40,123,124,120,124,124,121,124,125,41,32,46,32],i4))))",
    "t_qs04 c[116,95,113,115,48,52]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(c[117,110,107,110,111,119,110,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110,95,115,121,110,116,97,120]/2(a[120],a[117,115,101,114])),c[115,116,114,105,110,103]/2(s[123,124,120,124,124,125,32,46,32],i2))))",
    "t_qs05 c[116,95,113,115,48,53]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(a[101,110,100,95,111,102,95,102,105,108,101,95,105,110,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]),c[115,116,114,105,110,103]/2(s[123,124,120,124,124,121,125],i6))))",
    "t_qs06 c[116,95,113,115,48,54]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(c[105,110,118,97,108,105,100,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110,95,115,121,110,116,97,120]/1(i1)),c[115,116,114,105,110,103]/2(s[123,124,49,124,124,121,124,125,32,46,32],i2))))",
    "t_qs07 c[116,95,113,115,48,55]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(c[105,110,118,97,108,105,100,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110,95,115,121,110,116,97,120]/1(V0)),c[115,116,114,105,110,103]/2(s[123,124,88,124,124,121,124,125,32,46,32],i2))))",
    "t_qs08 c[116,95,113,115,48,56]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(c[117,110,107,110,111,119,110,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110,95,115,121,110,116,97,120]/2(c[120]/1(i1),a[117,115,101,114])),c[115,116,114,105,110,103]/2(s[123,124,120,40,49,41,124,124,121,124,125,32,46,32],i5))))",
    "t_qs09 c[116,95,113,115,48,57]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(a[100,111,117,98,108,101,95,98,97,114,95,101,120,112,101,99,116,101,100]),c[115,116,114,105,110,103]/2(s[123,124,120,124,121,124,125,32,46,32],i2))))",
    "t_qs10 c[116,95,113,115,49,48]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(c[117,110,107,110,111,119,110,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110,95,115,121,110,116,97,120]/2(c[58]/2(a[117,115,101,114],a[120]),a[117,115,101,114])),c[115,116,114,105,110,103]/2(s[123,124,117,115,101,114,58,120,124,124,121,124,125,32,46,32],i7))))",
    "t_qs11 c[116,95,113,115,49,49]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(a[101,110,100,95,111,102,95,102,105,108,101,95,105,110,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]),c[115,116,114,105,110,103]/2(s[97,124,124,98],i3))))",
    "t_qs12 c[116,95,113,115,49,50]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(c[117,110,107,110,111,119,110,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110,95,115,121,110,116,97,120]/2(a[120],a[117,115,101,114])),c[115,116,114,105,110,103]/2(s[123,124,120,124,124,123,124,121,124,124,122,124,125,124,125,32,46,32],i2))))",
    "t_qs13 c[116,95,113,115,49,51]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(c[117,110,107,110,111,119,110,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110,95,115,121,110,116,97,120]/2(a[120],a[117,115,101,114])),c[115,116,114,101,97,109]/4(stream,i1,i3,i2))))",
    "t_qs14 c[116,95,113,115,49,52]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(a[101,110,100,95,111,102,95,102,105,108,101,95,105,110,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]),c[115,116,114,101,97,109]/4(stream,i1,i7,i6))))",
    "t_qs15 c[116,95,113,115,49,53]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(a[101,110,100,95,111,102,95,102,105,108,101,95,105,110,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]),c[115,116,114,105,110,103]/2(s[123,124,117,112,124,124,116,101,120,116],i9))))",
    "t_qs16 c[116,95,113,115,49,54]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(a[101,110,100,95,111,102,95,102,105,108,101,95,105,110,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]),c[115,116,114,105,110,103]/2(s[123,124,117,112,124,124,116,101,120,116,124],i10))))",
    "t_qs17 c[116,95,113,115,49,55]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(a[101,110,100,95,111,102,95,102,105,108,101,95,105,110,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]),c[115,116,114,105,110,103]/2(s[123,124,117,112,124,124],i5))))",
    "t_qs18 c[116,95,113,115,49,56]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(a[101,110,100,95,111,102,95,102,105,108,101,95,105,110,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]),c[115,116,114,101,97,109]/4(stream,i1,i10,i9))))",
    "t_qs19 c[116,95,113,115,49,57]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(a[101,110,100,95,111,102,95,102,105,108,101,95,105,110,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]),c[115,116,114,105,110,103]/2(s[123,124,120,91,124,97,98,99,32,46,32],i2))))",
    "t_qs20 c[116,95,113,115,50,48]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(a[101,110,100,95,111,102,95,102,105,108,101,95,105,110,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]),c[115,116,114,105,110,103]/2(s[123,124,120,91,124,32,46,32],i2))))",
    "t_qs21 c[116,95,113,115,50,49]/1(c[45]/2(V0,c[91,124,93]/2(c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4(a[120],c[91,124,93]/2(i97,c[91,124,93]/2(i98,c[91,124,93]/2(i99,nil))),nil,V0),nil)))",
    "t_qe01 c[116,95,113,101,48,49]/1(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[114,101,97,100,95,99,111,110,116,101,120,116],a[97])))",
    "t_qe02 c[116,95,113,101,48,50]/1(c[114,97,105,115,101,100]/1(a[105,110,115,116,97,110,116,105,97,116,105,111,110,95,101,114,114,111,114]))",
    "t_qe03 c[116,95,113,101,48,51]/1(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[114,101,97,100,95,99,111,110,116,101,120,116],c[36,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/2(i1,i2))))",
    "t_qe04 c[116,95,113,101,48,52]/1(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[97,100,100,114,101,115,115],a[97])))",
    "t_qe05 c[116,95,113,101,48,53]/1(c[114,97,105,115,101,100]/1(a[105,110,115,116,97,110,116,105,97,116,105,111,110,95,101,114,114,111,114]))",
    "t_qe06 c[116,95,113,101,48,54]/1(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[97,100,100,114,101,115,115],f1.5)))",
    "t_qe07 c[116,95,113,101,48,55]/1(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[97,100,100,114,101,115,115],i1)))"
]

const _QQ_PIN_B = [
    "ok",
    "t_qh01 c[116,95,113,104,48,49]/1(c[103,111,116]/2(c[97]/1(i1),nil))",
    "t_qh02 c[116,95,113,104,48,50]/1(c[103,111,116]/2(c[98]/1(i2),c[91,124,93]/2(a[120],c[91,124,93]/2(a[121],nil))))",
    "t_qh03 c[116,95,113,104,48,51]/1(c[102]/2(c[103,111,116]/2(c[97]/1(i1),nil),c[103,111,116]/2(a[99],nil)))",
    "t_qh04 c[116,95,113,104,48,52]/1(c[43]/2(c[103,111,116]/2(c[97]/1(i1),nil),c[103,111,116]/2(a[98],nil)))",
    "t_qh05 c[116,95,113,104,48,53]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(a[101,110,100,95,111,102,95,99,108,97,117,115,101]),c[115,116,114,101,97,109]/4(stream,i1,i2,i1))))",
    "t_qh06 c[116,95,113,104,48,54]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(a[101,110,100,95,111,102,95,99,108,97,117,115,101]),c[115,116,114,101,97,109]/4(stream,i2,i4,i4))))",
    "t_qh07 c[116,95,113,104,48,55]/1(a[110,111])",
    "t_qh08 c[116,95,113,104,48,56]/1(c[114,97,105,115,101,100]/1(a[111,111,112,115]))",
    "t_qh09 c[116,95,113,104,48,57]/1(c[114,97,105,115,101,100]/1(c[101,114,114,111,114]/2(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(c[117,110,107,110,111,119,110,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110,95,115,121,110,116,97,120]/2(a[112,108,97,105,110],a[117,115,101,114])),c[115,116,114,105,110,103]/2(s[123,124,112,108,97,105,110,124,124,121,124,125,32,46,32],i6))))",
    "t_qh10 c[116,95,113,104,49,48]/1(c[45]/2(c[102]/2(V0,c[103]/1(V0)),nil))",
    "t_qh11 c[116,95,113,104,49,49]/1(c[45]/2(c[102]/2(V0,c[103,111,116]/2(c[97]/1(i1),nil)),c[91,124,93]/2(c[61]/2(a[88],V0),nil)))",
    "t_qh12 c[116,95,113,104,49,50]/1(c[45]/2(c[102]/2(V0,c[103]/1(V0)),c[91,124,93]/2(c[61]/2(a[88],V0),nil)))",
    "t_qh13 c[116,95,113,104,49,51]/1(c[103,111,116]/2(a[233],nil))",
    "t_qh14 c[116,95,113,104,49,52]/1(c[91,124,93]/2(i97,c[91,124,93]/2(i98,nil)))",
    "t_qh15 c[116,95,113,104,49,53]/1(nil)",
    "t_qh16 c[116,95,113,104,49,54]/1(c[91,124,93]/2(i233,c[91,124,93]/2(i8364,nil)))",
    "t_qh17 c[116,95,113,104,49,55]/1(c[91,124,93]/2(i97,c[91,124,93]/2(i124,c[91,124,93]/2(i98,nil))))",
    "t_qh18 c[116,95,113,104,49,56]/1(c[114,97,105,115,101,100]/1(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(a[101,110,100,95,111,102,95,102,105,108,101,95,105,110,95,113,117,97,115,105,95,113,117,111,116,97,116,105,111,110])))",
    "t_qh19 c[116,95,113,104,49,57]/1(c[102]/1(c[91,124,93]/2(i120,c[91,124,93]/2(i121,nil))))",
    "t_qh20 c[116,95,113,104,50,48]/1(c[45]/2(i22,i21))",
    "t_qh21 c[116,95,113,104,50,49]/1(c[102]/3(a[97],c[45]/2(i24,i8),a[98]))",
    "t_qh22 c[116,95,113,104,50,50]/1(c[103,111,116]/2(c[97]/1(i1),nil))",
    "t_qh23 c[116,95,113,104,50,51]/1(c[91,124,93]/2(i97,c[91,124,93]/2(i125,c[91,124,93]/2(i98,nil))))",
    "t_qh24 c[116,95,113,104,50,52]/1(c[91,124,93]/2(i97,c[91,124,93]/2(i125,c[91,124,93]/2(i124,c[91,124,93]/2(i98,nil)))))",
    "t_qh25 c[116,95,113,104,50,53]/1(i3)",
    "t_qh26 c[116,95,113,104,50,54]/1(c[45]/2(c[117,110,105,110,115,116,97,110,116,105,97,116,105,111,110,95,101,114,114,111,114]/1(a[102,111,111]),i1))",
    "t_qh27 c[116,95,113,104,50,55]/1(c[45]/2(c[120]/1(a[107,101,112,116]),c[91,124,93]/2(i97,c[91,124,93]/2(i98,c[91,124,93]/2(i99,nil)))))"
]

function _qq_clause(id::String, kind::Char, goal::String)::String
    kind == 'b' && return "t_$(id)(R) :- catch(($goal), E, R = raised(E)).\n"
    return "t_$(id)(R) :- catch(($goal), error(F, _), R = raised(F)).\n"
end

"The program and the cases as one file (in `dir`; the program FIRST, so its line numbers are the generator's); the case predicates' names, the kernel-only rows last."
function _qq_file(dir::String, fname::String, prog::String, cases, known)
    rows = vcat([(i, k, g) for (i, k, g) in cases], [(i, k, g) for (i, k, g, _) in known])
    f = joinpath(dir, fname)
    write(f, prog * join([_qq_clause(i, k, g) for (i, k, g) in rows]))
    return f, ["t_$i" for (i, _, _) in rows]
end

_qq_byname(lines::Vector{String})::Dict{String, String} =
    Dict{String, String}(first(split(l, ' '; limit=2)) => l for l in lines[2:end])

const _QQ_PIN_AD = _qq_byname(_QQ_PIN_A)
const _QQ_PIN_BD = _qq_byname(_QQ_PIN_B)
const _QQ_KERNEL = Dict{Symbol, Dict{String, String}}()

"The kernel's lines of program `which` (`:a`, `:b`) by case name, `\"load\"` the consult's line; computed once."
function _qq_kernel_lines(which::Symbol)::Dict{String, String}
    return get!(_QQ_KERNEL, which) do
        prog, cases, known = if which === :a
            (_QQ_PROG_A, _QQ_CASES_A, Tuple{String, Char, String, String}[])
        else
            (_QQ_PROG_B, _QQ_CASES_B, _QQ_KNOWN_B)
        end
        mktempdir() do dir
            f, names = _qq_file(dir, "qq_$which.pl", prog, cases, known)
            lines = _qq_kernel(f, names)
            d = _qq_byname(lines)
            d["load"] = lines[1]
            d
        end
    end
end

"The kernel's line equals swipl's pin for every row of `ids` in program `which`."
function _qq_check(which::Symbol, ids)
    kl = _qq_kernel_lines(which)
    pins = which === :a ? _QQ_PIN_AD : _QQ_PIN_BD
    @test !isempty(ids)
    for id in ids
        n = "t_$id"
        p = get(pins, n, "")
        @test !isempty(p)
        k = get(kl, n, "$n MISSING")
        k == p || println(stderr, "  ours  ", k, "\n  swipl ", p)
        @test k == p
    end
end

@testset "program A and program B are consulted by the kernel" begin
    @test _qq_kernel_lines(:a)["load"] == "ok"
    @test _qq_kernel_lines(:b)["load"] == "ok"
    @test _QQ_PIN_A[1] == "ok" && _QQ_PIN_B[1] == "ok"
end

@testset "quasi_quotations(Q): the quotation is collected, its text as a code list" begin
    # swipl 10.1.20: `{|x||ab|}` gives T = Result, Q = [quasi_quotation(x, [97,98], [], T)]: the syntax is not looked up, no hook is called
    _qq_check(:a, ["qo01", "qo02", "qo03", "qo04", "qo07", "qo08", "qo09"])
end

@testset "quasi_quotations(Q): variable names, a stream, two reads" begin
    _qq_check(:a, ["qo05", "qo06", "qo10", "qo14"])
end

@testset "quasi_quotations(Q) with subterm_positions(P): quasi_quotation_position/5" begin
    _qq_check(:a, ["qo11", "qo12", "qo13"])
end

@testset "quasi_quotations(Q): no quotation gives [], a bound option fails, a non-callable syntax is invalid" begin
    _qq_check(:a, ["qo15", "qo16", "qo18", "qo19", "qo20"])
end

@testset "quasi_quotations(Q): a `}` inside the text without a `|` before it does not end the text" begin
    # swipl 10.1.20: only `|}` ends the text, so `{|x||a}b|}` has the text `a}b`; the hook's `\$qq_open/2` text is the same (qh23, qh24)
    _qq_check(:a, ["qo21", "qo22"])
    _qq_check(:b, ["qh23", "qh24"])
end

@testset "quasi_quotations(Q): a list that does not end with the quotations read fails the read" begin
    # swipl 10.1.20: `[A|foo]` and `[A,B]` take one quotation and leave a tail that is no `[]`: the read fails (qo23, qo24);
    # an open tail `[A|Tl]` ends as `[]` (qo25)
    _qq_check(:a, ["qo23", "qo24", "qo25"])
end

@testset "singletons(S): a variable put into a quotation's result is not a singleton" begin
    # `f(X,{|vv||a|})`: the hook binds the result to g(X), so X is used twice: S = [] (is_singleton's scan of the quotations)
    _qq_check(:a, ["qo17"])
    _qq_check(:b, ["qh10", "qh11", "qh12"])
end

@testset "no option: unknown or invalid syntax, double bar, unterminated text" begin
    _qq_check(
        :a,
        [
            "qs01",
            "qs02",
            "qs03",
            "qs04",
            "qs05",
            "qs06",
            "qs07",
            "qs08",
            "qs09",
            "qs10",
            "qs11",
            "qs12",
            "qs13",
            "qs14"
        ]
    )
end

# The raw reader triggers only on `||` (src/pl-read.jl `raw_read2`); the tokenizer also gives the bar token for `[|`, so the
# parser's own end-of-text branch (`get_quasi_quotation`) is reached by qs19 and qs20 and by no `||` text.
@testset "unterminated quasi quotation: end_of_file_in_quasi_quotation from the raw reader and from the parser" begin
    _qq_check(:a, ["qs15", "qs16", "qs17", "qs18", "qs19", "qs20", "qs21"])
    # the raw reader alone, on the text after the second `|` of `||`: no parser runs
    for (text, ends) in (("text", false), ("text|", false), ("", false), ("text|}", true))
        gd = LK.PL_global_data{_QQ}()
        ld = LK.PL_local_data{_QQ}(gd)
        bytes = Vector{UInt8}(codeunits(text))
        s = LK.Sopen_string(bytes, length(bytes), "r")
        s.encoding = LK.ENC_UTF8
        rd = LK.init_read_data(gd, ld, s)
        LK.clearBuffer(rd)
        @test LK.raw_read_quasi_quotation(Int('|'), rd) == ends
        @test rd.has_exception == !ends
        if !ends
            ex = lk_answer(ld, rd.exception)
            @test string(lk_name(child(child(ex, 2), 2))) ==
                "end_of_file_in_quasi_quotation"
        end
        LK.Sclose(s)
    end
end

@testset "\$qq_open/2: a term that is no read context, an address that is no address" begin
    _qq_check(:a, ["qe01", "qe02", "qe03", "qe04", "qe05", "qe06", "qe07"])
end

@testset "the hook: `\$parse_quasi_quotations/2` is called with the quotations, its result is the quotation's term" begin
    _qq_check(:b, ["qh01", "qh02", "qh03", "qh04"])
end

@testset "the hook: a syntax error inside the quotation, a failing hook, a hook that raises, a syntax without the attribute" begin
    _qq_check(:b, ["qh05", "qh06", "qh07", "qh08", "qh09"])
end

@testset "\$qq_open/2 opens the text as UTF-8: exactly the characters between `||` and `|}`" begin
    _qq_check(:b, ["qh13", "qh14", "qh15", "qh16", "qh17", "qh18", "qh19"])
end

@testset "\$qq_open/2: the stream's position is that of the text in the source" begin
    _qq_check(:b, ["qh20", "qh21", "qh22"])
end

@testset "\$qq_open/2: a forged range, a bound second argument, a quotation opened from the comment hook" begin
    _qq_check(:b, ["qh25", "qh26", "qh27"])
end

@testset "kernel-only rows: a handle that names no read context (DIVERGES from upstream, see the header)" begin
    kl = _qq_kernel_lines(:b)
    @test !isempty(_QQ_KNOWN_B)
    for (id, _, _, pin) in _QQ_KNOWN_B
        k = get(kl, "t_$id", "t_$id MISSING")
        k == pin || println(stderr, "  ours  ", k, "\n  known ", pin)
        @test k == pin
    end
end

@testset "the pins are not vacuous" begin
    q = "c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110]/4("      # quasi_quotation/4
    @test count(l -> occursin(q, l), _QQ_PIN_A) >= 15
    @test count(l -> occursin("c[114,97,105,115,101,100]", l), _QQ_PIN_A) >= 20    # raised(...)
    @test count(l -> occursin("c[103,111,116]/2(", l), _QQ_PIN_B) >= 6             # got/2: the hook's result
    @test count(l -> occursin("c[114,97,105,115,101,100]", l), _QQ_PIN_B) >= 5
    @test count(
        l -> occursin(
            "c[113,117,97,115,105,95,113,117,111,116,97,116,105,111,110,95,112,111,115,105,116,105,111,110]/5(",
            l
        ),
        _QQ_PIN_A
    ) >= 3
    @test length(_QQ_PIN_A) == length(_QQ_CASES_A) + 1
    @test length(_QQ_PIN_B) == length(_QQ_CASES_B) + 1
end

const _QQ_QE07 = only(filter(startswith("t_qe07 "), _QQ_PIN_A))
const _QQ_QE07_OLD = replace(
    _QQ_QE07,
    "a[97,100,100,114,101,115,115],i1" => "a[105,110,116,101,103,101,114],a[97]"
)
# qh18 as 10.1.20 answers it: the `|` of the `||` ends the text, whose length is then -1: domain_error(not_less_than_zero, -1)
const _QQ_QH18 = only(filter(startswith("t_qh18 "), _QQ_PIN_B))
const _QQ_QH18_OLD = "t_qh18 c[116,95,113,104,49,56]/1(c[114,97,105,115,101,100]/1(c[100,111,109,97,105,110,95,101,114,114,111,114]/2(a[110,111,116,95,108,101,115,115,95,116,104,97,110,95,122,101,114,111],i-1)))"
@testset "the pins are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    @test length(_QQ_PIN_A) + length(_QQ_PIN_B) > 40
    if swipl === nothing
        @info "QQREAD LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        mktempdir() do dir
            for (which, prog, cases, known, pins) in (
                (
                    :a,
                    _QQ_PROG_A,
                    _QQ_CASES_A,
                    Tuple{String, Char, String, String}[],
                    _QQ_PIN_A
                ),
                (:b, _QQ_PROG_B, _QQ_CASES_B, _QQ_KNOWN_B, _QQ_PIN_B)
            )
                f, names = _qq_file(dir, "live_$which.pl", prog, cases, known)
                live = _qq_swipl_lines(f, names[1:length(cases)])
                # qe07: 11.1.0 (0bf03c7fb) refuses the plain integer 1 as the address; 10.1.20 takes it and refuses the start `a`
                live = replace.(live, _QQ_QE07_OLD => _QQ_QE07, _QQ_QH18_OLD => _QQ_QH18)
                @test live == pins
            end
        end
    end
end
