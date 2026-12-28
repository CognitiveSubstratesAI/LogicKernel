# ORIGINAL: a LIVE differential of '$leash'/2, '$visible'/2, '$debuglevel'/2 (pl-trace.c), '$notrace'/1 (pl-pro.c:392-410) and
# prolog_debug/1, prolog_nodebug/1 (pl-debug.c) against swipl (S13DL). Every row puts back what it changed. The pins are
# swipl's answer lines; with `swipl` on PATH the live answers are compared with them too.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — these built-ins ride the term layer through the FLI (unify, get)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _DP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_dps(::Type{T}, x) where {T} = lk_sym(T, Symbol(x))

_dp_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
"A term as the driver's `enc/1` writes it: `V<i>` by first occurrence, atoms and functors by their codes."
function _dp_enc(t::T, seen::Vector{UInt64}=UInt64[])::String where {T}
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _dp_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _dp_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _dp_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_dp_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

# the swipl side: test_bootpred3_swipl.jl's driver (consult, then every answer of each t_<id>/1, `enc`oded)
const _DP_DRIVER = raw"""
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
function _dp_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _DP_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

const _DP_PROGRAM = raw"""
dp_m(a).
dp_m(b).
"""

const _DP_CASES = [
    ("dp01", raw"'$leash'(O0, 3), '$leash'(A, 5), '$leash'(B, O0), R = A-B"),
    ("dp02", raw"'$visible'(O0, 7), '$visible'(A, -1), '$visible'(B, O0), R = A-B"),
    (
        "dp03",
        raw"'$debuglevel'(O0, 4), '$debuglevel'(A, -2), '$debuglevel'(B, O0), R = O0-A-B"
    ),
    (
        "dp04",
        raw"'$leash'(O0, 3), '$visible'(V0, 9), '$leash'(A, O0), '$visible'(B, V0), R = A-B"
    ),
    ("dp05", raw"catch('$leash'(_, a), error(E, _), true), R = E"),
    ("dp06", raw"catch('$visible'(_, _), error(E, _), true), R = E"),
    ("dp07", raw"catch('$debuglevel'(_, 1.0), error(E, _), true), R = E"),
    ("dp08", raw"catch('$leash'(_, 2147483648), error(E, _), true), R = E"),
    ("dp09", raw"'$leash'(O0, 3), catch('$leash'(_, a), _, true), '$leash'(A, O0), R = A"),
    (
        "dp10",
        raw"'$leash'(O0, 3), ( '$leash'(99, 5) -> X = yes ; X = no ), '$leash'(A, O0), R = X-A"
    ),
    ("dp11", raw"'$debuglevel'(_, 0), prolog_debug('5'), '$debuglevel'(L, 0), R = L"),
    ("dp12", raw"'$debuglevel'(_, 0), prolog_debug(' -3'), '$debuglevel'(L, 0), R = L"),
    ("dp13", raw"'$debuglevel'(_, 0), prolog_debug(\"+4\"), '$debuglevel'(L, 0), R = L"),
    (
        "dp14",
        raw"'$debuglevel'(_, 0), prolog_debug('4294967301'), '$debuglevel'(L, 0), R = L"
    ),
    (
        "dp15",
        raw"'$debuglevel'(_, 0), prolog_debug('99999999999999999999'), '$debuglevel'(L, 0), R = L"
    ),
    (
        "dp16",
        raw"'$debuglevel'(_, 0), prolog_debug('DBG_LEVEL3'), '$debuglevel'(L, 0), R = L"
    ),
    (
        "dp17",
        raw"'$debuglevel'(_, 0), prolog_debug('dbg_level*'), '$debuglevel'(L, 0), R = L"
    ),
    ("dp18", raw"'$debuglevel'(_, 0), prolog_nodebug('2'), '$debuglevel'(L, 0), R = L"),
    (
        "dp19",
        raw"'$debuglevel'(_, 0), prolog_nodebug('DBG_LEVEL4'), '$debuglevel'(L, 0), R = L"
    ),
    (
        "dp20",
        raw"'$debuglevel'(_, 0), prolog_debug('^DBG_LEVEL6'), '$debuglevel'(L, 0), R = L"
    ),
    (
        "dp21",
        raw"prolog_debug('MSG_CUT'), prolog_nodebug(msg_cut), prolog_debug(\"Msg_Cu*\"), prolog_nodebug('^MSG_CUT'), prolog_nodebug('MSG_CUT'), R = ok"
    ),
    ("dp22", raw"catch(prolog_debug(foo), error(E, _), true), R = E"),
    ("dp23", raw"catch(prolog_debug(''), error(E, _), true), R = E"),
    ("dp24", raw"catch(prolog_debug('^'), error(E, _), true), R = E"),
    ("dp25", raw"catch(prolog_debug('5 '), error(E, _), true), R = E"),
    ("dp26", raw"catch(prolog_nodebug('MSG_nope*'), error(E, _), true), R = E"),
    ("dp27", raw"catch(prolog_debug('MSG_CU'), error(E, _), true), R = E"),
    ("dp28", raw"catch(prolog_debug(1), error(E, _), true), R = E"),
    ("dp29", raw"catch(prolog_nodebug(_), error(E, _), true), R = E"),
    ("dp30", raw"catch(prolog_debug(f(x)), error(E, _), true), R = E"),
    ("dp31", raw"'$notrace'(true), R = ok"),
    ("dp32", raw"( '$notrace'(fail) -> R = yes ; R = no )"),
    ("dp33", raw"catch('$notrace'(throw(x)), B, true), R = B"),
    ("dp34", raw"findall(X, '$notrace'(dp_m(X)), R)"),
    ("dp35", raw"catch('$notrace'(3), error(E, _), true), R = E"),
    ("dp36", raw"catch('$notrace'(_), error(E, _), true), R = E"),
    (
        "dp37",
        raw"prolog_skip_level(O0, 5), '$notrace'(prolog_skip_level(_, 7)), prolog_skip_level(A, O0), R = A"
    ),
    (
        "dp38",
        raw"prolog_skip_level(O0, 5), catch('$notrace'((prolog_skip_level(_, 7), throw(y))), y, true), prolog_skip_level(A, O0), R = A"
    ),
    (
        "dp39",
        raw"prolog_skip_level(O0, 5), ( '$notrace'((prolog_skip_level(_, 7), fail)) -> true ; true ), prolog_skip_level(A, O0), R = A"
    ),
    (
        "dp40",
        raw"'$notrace'(F0, S0), '$notrace'('$restore_trace'(1, -1)), '$notrace'(F, _), '$restore_trace'(F0, S0), R = F"
    ),
    (
        "dp41",
        raw"'$notrace'(F0, S0), '$notrace'('$restore_trace'(2, -1)), '$notrace'(F, _), '$restore_trace'(F0, S0), R = F"
    ),
    ("dp42", raw"'$leash'(L, L), '$visible'(V, V), R = L-V")
]

# swipl's answer lines
const _DP_PINNED = [
    "ok",
    "t_dp01 c[116,95,100,112,48,49]/1(c[45]/2(i3,i5))",
    "t_dp02 c[116,95,100,112,48,50]/1(c[45]/2(i7,i-1))",
    "t_dp03 c[116,95,100,112,48,51]/1(c[45]/2(c[45]/2(i0,i4),i-2))",
    "t_dp04 c[116,95,100,112,48,52]/1(c[45]/2(i3,i9))",
    "t_dp05 c[116,95,100,112,48,53]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[105,110,116,101,103,101,114],a[97]))",
    "t_dp06 c[116,95,100,112,48,54]/1(a[105,110,115,116,97,110,116,105,97,116,105,111,110,95,101,114,114,111,114])",
    "t_dp07 c[116,95,100,112,48,55]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[105,110,116,101,103,101,114],f1.0))",
    "t_dp08 c[116,95,100,112,48,56]/1(c[114,101,112,114,101,115,101,110,116,97,116,105,111,110,95,101,114,114,111,114]/1(c[105,110,116]/1(i2147483648)))",
    "t_dp09 c[116,95,100,112,48,57]/1(i3)",
    "t_dp10 c[116,95,100,112,49,48]/1(c[45]/2(a[110,111],i3))",
    "t_dp11 c[116,95,100,112,49,49]/1(i5)",
    "t_dp12 c[116,95,100,112,49,50]/1(i-3)",
    "t_dp13 c[116,95,100,112,49,51]/1(i4)",
    "t_dp14 c[116,95,100,112,49,52]/1(i5)",
    "t_dp15 c[116,95,100,112,49,53]/1(i-1)",
    "t_dp16 c[116,95,100,112,49,54]/1(i3)",
    "t_dp17 c[116,95,100,112,49,55]/1(i9)",
    "t_dp18 c[116,95,100,112,49,56]/1(i2)",
    "t_dp19 c[116,95,100,112,49,57]/1(i4)",
    "t_dp20 c[116,95,100,112,50,48]/1(i6)",
    "t_dp21 c[116,95,100,112,50,49]/1(a[111,107])",
    "t_dp22 c[116,95,100,112,50,50]/1(c[100,111,109,97,105,110,95,101,114,114,111,114]/2(a[100,101,98,117,103,95,116,111,112,105,99],a[102,111,111]))",
    "t_dp23 c[116,95,100,112,50,51]/1(c[100,111,109,97,105,110,95,101,114,114,111,114]/2(a[100,101,98,117,103,95,116,111,112,105,99],a[]))",
    "t_dp24 c[116,95,100,112,50,52]/1(c[100,111,109,97,105,110,95,101,114,114,111,114]/2(a[100,101,98,117,103,95,116,111,112,105,99],a[94]))",
    "t_dp25 c[116,95,100,112,50,53]/1(c[100,111,109,97,105,110,95,101,114,114,111,114]/2(a[100,101,98,117,103,95,116,111,112,105,99],a[53,32]))",
    "t_dp26 c[116,95,100,112,50,54]/1(c[100,111,109,97,105,110,95,101,114,114,111,114]/2(a[100,101,98,117,103,95,116,111,112,105,99],a[77,83,71,95,110,111,112,101,42]))",
    "t_dp27 c[116,95,100,112,50,55]/1(c[100,111,109,97,105,110,95,101,114,114,111,114]/2(a[100,101,98,117,103,95,116,111,112,105,99],a[77,83,71,95,67,85]))",
    "t_dp28 c[116,95,100,112,50,56]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[115,116,114,105,110,103],i1))",
    "t_dp29 c[116,95,100,112,50,57]/1(a[105,110,115,116,97,110,116,105,97,116,105,111,110,95,101,114,114,111,114])",
    "t_dp30 c[116,95,100,112,51,48]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[115,116,114,105,110,103],c[102]/1(a[120])))",
    "t_dp31 c[116,95,100,112,51,49]/1(a[111,107])",
    "t_dp32 c[116,95,100,112,51,50]/1(a[110,111])",
    "t_dp33 c[116,95,100,112,51,51]/1(a[120])",
    "t_dp34 c[116,95,100,112,51,52]/1(c[91,124,93]/2(a[97],nil))",
    "t_dp35 c[116,95,100,112,51,53]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[99,97,108,108,97,98,108,101],i3))",
    "t_dp36 c[116,95,100,112,51,54]/1(a[105,110,115,116,97,110,116,105,97,116,105,111,110,95,101,114,114,111,114])",
    "t_dp37 c[116,95,100,112,51,55]/1(i5)",
    "t_dp38 c[116,95,100,112,51,56]/1(i5)",
    "t_dp39 c[116,95,100,112,51,57]/1(i5)",
    "t_dp40 c[116,95,100,112,52,48]/1(i12)",
    "t_dp41 c[116,95,100,112,52,49]/1(i12)",
    "t_dp42 c[116,95,100,112,52,50]/1(c[45]/2(i335,i335))"
]

"The program file and the names of the rows' predicates."
function _dp_file()
    names = ["t_" * first(c) for c in _DP_CASES]
    text = _DP_PROGRAM
    for (id, body) in _DP_CASES
        text *=
            "t_$id(SsuR) :- catch(c_$id(SsuR), error(SsuE, _), SsuR = raised(SsuE)).\n" *
            "c_$id(R) :- $body.\n"
    end
    f = joinpath(mktempdir(), "debugpreds.pl")
    write(f, text)
    return f, names
end

"The kernel's lines for `names` after consulting `path`, as the driver writes swipl's; the database, for the white-box tests."
function _dp_kernel(::Type{T}, path::String, names::Vector{String}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * _dp_enc(ball::T)]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_dps(T, name)), 1, LK.MODULE_user(gd))
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        sols = String[]
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        LK.putSlotValue!(ld, a + 1, mk_var(T, LK.fresh_var_keys!(1)), LK.PutVarMap())
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        n = 0
        while (n += 1) <= 50
            rc = LK.PL_next_solution(gd, ld, qid)
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(
                    sols,
                    _dp_enc(mk_expr(T, T[_dps(T, name), lk_answers(ld, (a:a)...)...]))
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
    return out, gd, ld
end

@testset "the debugger and debug-topic predicates answer as swipl's (dp01-dp42)" begin
    f, names = _dp_file()
    kl, _, _ = _dp_kernel(_DP, f, names)
    @test length(kl) == length(_DP_PINNED)
    for (k, p) in zip(kl, _DP_PINNED)
        k == p || println(stderr, "  ours  ", k, "\n  swipl ", p)
        @test k == p
    end
end

@testset "the pins are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    @test length(_DP_PINNED) == length(_DP_CASES) + 1
    if swipl === nothing
        @info "DP LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        f, names = _dp_file()
        @test _dp_swipl_lines(f, names) == _DP_PINNED
    end
end

# swipl's thread answers (thread_create/3 over '$leash'(L,L), '$visible'(V,V)): 335 and 335, as its main thread's.
@testset "the masks of a fresh engine and of one made from it (swipl: 335 and 335)" begin
    gd = LK.PL_global_data{_DP}()
    ld = LK.PL_local_data{_DP}(gd)
    @test ld.debugstatus_leashing == 335
    @test ld.debugstatus_visible == 335
    @test gd.debug_level == 0
    @test isempty(gd.debug_topics)
end

# White box, hand-written from pl-debug.c:266-326: swipl has no predicate that reads the topics back. The codes are
# pl-debug.h's, as the table `_DEBUG_TOPICS` has them.
@testset "the topics prolog_debug_topic sets and clears (pl-debug.c)" begin
    gd = LK.PL_global_data{_DP}()
    code(n) = only(c for (c, m) in LK._DEBUG_TOPICS if m == n)
    @test LK.prolog_debug_topic(gd, "msg_cut", true)             # the case is not compared
    @test gd.debug_topics == BitSet([code("MSG_CUT")])
    @test LK.prolog_debug_topic(gd, "MSG_CUT", false)
    @test isempty(gd.debug_topics)
    @test !LK.prolog_debug_topic(gd, "MSG_CU", true)             # a whole name, without `*`
    @test !LK.prolog_debug_topic(gd, "", true)
    @test isempty(gd.debug_topics)
    cgc = [c for (c, n) in LK._DEBUG_TOPICS if startswith(n, "MSG_CGC")]
    @test length(cgc) > 1
    @test LK.prolog_debug_topic(gd, "MSG_CGC*", true)            # every topic of the prefix
    @test gd.debug_topics == BitSet(cgc)
    @test LK.prolog_debug_topic(gd, "^MSG_CGC*", true)           # `^` turns the flag round
    @test isempty(gd.debug_topics)
    @test LK.prolog_debug_topic(gd, "^MSG_CUT", false)
    @test gd.debug_topics == BitSet([code("MSG_CUT")])
    @test gd.debug_level == 0                                    # no topic of these is a level
    @test LK.prolog_debug_topic(gd, "*", false)                  # `*` alone: every topic; the levels end at 9
    @test isempty(gd.debug_topics)
    @test gd.debug_level == 9
    @test LK.get_next_debug_topic("DBG_LEVEL0", nothing) == 1
    @test LK.get_next_debug_topic("DBG_LEVEL0", 1) === nothing
end

# White box, hand-written from pl-debug.c:416-426: the predicates reach the database's topics (no predicate reads them).
@testset "prolog_debug/1 and prolog_nodebug/1 set and clear the database's topics" begin
    f = joinpath(mktempdir(), "topics.pl")
    write(
        f,
        "t_on(R) :- prolog_debug('MSG_CUT'), R = ok.\n" *
        "t_off(R) :- prolog_debug('MSG_CUT'), prolog_nodebug('MSG_CUT'), R = ok.\n"
    )
    out, gd, _ = _dp_kernel(_DP, f, ["t_on"])
    @test length(out) == 2 && out[2] != "t_on"
    @test length(gd.debug_topics) == 1
    out, gd, _ = _dp_kernel(_DP, f, ["t_off"])
    @test length(out) == 2 && out[2] != "t_off"
    @test isempty(gd.debug_topics)
end

# White box, hand-written from pl-wam.c:3077-3078 and the restore: a PL_Q_NODEBUG query runs in the normal run mode and
# puts the run-mode bits back. swipl's own goals cannot read the bits apart from the debug flag.
@testset "'\$notrace'/1 puts the run-mode bits back (PL_Q_NODEBUG)" begin
    f = joinpath(mktempdir(), "runmode.pl")
    write(f, "t_rm(R) :- '\$notrace'(true), R = ok.\n")
    gd = LK.PL_global_data{_DP}()
    ld = LK.PL_local_data{_DP}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    LK.clearPrologRunMode!(ld, LK.RUN_MODE_NORMAL)
    proc = LK.isCurrentProcedure(sym_key(_dps(_DP, "t_rm")), 1, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    qid = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_NORMAL, proc, a)
    @test LK.PL_next_solution(gd, ld, qid) != 0
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    @test ld.prolog_flag_mask & LK.RUN_MODE_NORMAL == 0
end
