# ORIGINAL: repairs found with swipl-devel's own test files (tests/library/test_profile.pl, tests/signals/test_bomb.pl).
# test/core_lang/test_s13up7.jl. Expected values: swipl 10.1.20 where a comment gives the goal, else the C at 18168e629eab with its line.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — white-box on the engine; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _U7 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh engine without a boot, with a foreign frame open."
function _u7_engine()
    gd = LK.setupProlog(_U7)
    ld = LK.PL_local_data{_U7}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

_u7_put!(ld, t) =
    (h=LK.PL_new_term_ref(ld); LK.putSlotValue!(ld, h + 1, t, LK.PutVarMap()); h)

"The compound of head `f` and the arguments `as`."
_u7_f(f, as...) = mk_expr(_U7, _U7[lk_sym(_U7, f), as...])

# pl-arith.c:1018-1026: every 1024 compounds `if ( is_signalled() ) { Word ogtop = gTop; if ( PL_handle_signals() < 0 ) goto error; if ( ogtop !=
# gTop ) { signalled = true; goto error; } }`, and at :1180 `if ( signalled ) goto retry;`.
@testset "is/2 on a large term serves a pending signal and starts again after a collection" begin
    _, ld = _u7_engine()
    t = lk_gnd(_U7, 1)
    for _ in 1:3000
        t = _u7_f(:+, lk_gnd(_U7, 1), t)
    end
    junk = _u7_put!(ld, _u7_f(:g, (lk_gnd(_U7, i) for i in 1:500)...))
    expr = _u7_put!(ld, t)
    LK.putSlotValue!(ld, junk + 1, lk_gnd(_U7, 0), LK.PutVarMap())     # the 500 cells below the expression are garbage
    n = LK.number()
    c0 = Int(ld.gc.stats.totals.collections)
    LK.raiseSignal(ld, LK.SIG_GC)
    top = ld.gTop
    @test LK.valueExpression(ld, expr, n)
    @test n.type === LK.V_INTEGER && n.i == 3001
    @test Int(ld.gc.stats.totals.collections) == c0 + 1
    @test !LK.pendingGcSignal(ld, LK.SIG_GC)
    @test ld.gTop < top                                                # the collection moved the expression
    @test isempty(ld.arith_cells)
end

# pl-fmt.c:459 end_sub_format: a string output of no byte is `state->buf` with size 0. swipl -g 'format("[~t~w~6|]~n",[""]),
# format("[~t~w~w~6|]~n",["","ab"]), format("[~t~@~6|]~n",[true])' prints [     ], [   ab], [     ].
@testset "a call-back of format/2 that writes nothing, between column stops" begin
    gd = LK.PL_global_data{_U7}()
    ld = LK.PL_local_data{_U7}(gd)
    for (fmt, args, out) in (
        ("[~t~w~6|]", (lk_gnd(_U7, ""),), "[     ]"),
        ("[~t~w~w~6|]", (lk_gnd(_U7, ""), lk_gnd(_U7, "ab")), "[   ab]"),
        ("[~t~@~6|]", (lk_sym(_U7, Symbol("true")),), "[     ]")
    )
        list = LK.mk_nil(_U7)
        for a in reverse(args)
            list = _u7_f(Symbol("[|]"), a, list)
        end
        x = lk_var(_U7, UInt64(1))
        goal = _u7_f(:format, _u7_f(:string, x), lk_gnd(_U7, fmt), list)
        want = _u7_f(:(=), x, lk_gnd(_U7, out))
        @test length(LK.query_answers(ld, _u7_f(Symbol(","), goal, want))) == 1
    end
end

# packages/clib/time.c: the scheduler is a thread of the system, so an alarm reaches a goal that calls no predicate. swipl answers yes to the
# same program (2^26 leaves; the limit ends numbervars/4 at the next 32768 cells, pl-prims.c:3293).
const _U7_TIME = raw"""
:- use_module(library(time)).
bomb(0, L, L) :- !.
bomb(N, L, T) :- T = +(X, X), M is N-1, bomb(M, L, X).
limit(G, R) :- catch(call_with_time_limit(0.05, G), E, true), ( E == time_limit_exceeded -> R = yes ; R = no(E) ).
row(numbervars, R) :- bomb(26, 1, X), limit(numbervars(X, 0, _, [singletons(true)]), R).
row(singletons, R) :- bomb(26, 1, X), limit(term_singletons(X, _), R).
row(is, R) :- bomb(26, 1, X), limit(_ is X, R).
row(assertz, R) :- bomb(26, 1, X), limit(assertz(u7_fact(X)), R).
"""
@testset "call_with_time_limit/2 ends one long built-in" begin
    gd = LK.PL_global_data{_U7}()
    ld = LK.PL_local_data{_U7}(gd)
    file = joinpath(mktempdir(), "u7_time.pl")
    write(file, _U7_TIME)
    st, ball = LK.load_file!(gd, ld, file)
    @test st === :ok && ball === nothing
    @testset "$name" for name in (:numbervars, :singletons, :is, :assertz)
        goal = _u7_f(:row, lk_sym(_U7, name), lk_sym(_U7, :yes))
        @test length(LK.query_answers(ld, _u7_f(Symbol(":"), lk_sym(_U7, :user), goal))) ==
            1
    end
    @test (@atomic gd.time_schedule.scheduler_running)
    LK.cleanup(gd, ld)                                                 # joins the thread
    @test !(@atomic gd.time_schedule.scheduler_running)
end

# pl-incl.h struct localFrame, choice, fliFrame, queryFrame: in the C a header is written over the words an earlier frame left at its place, so
# markAtomsOnLocalStack (pl-gc.c) does not see them.
@testset "an atom left under the header of a live $kind is collected by its own engine" for (
    kind, size
) in (
    ("frame", LK.SIZEOF_LOCALFRAME), ("choice point", LK.SIZEOF_CHOICE),
    ("foreign frame", LK.SIZEOF_FLIFRAME), ("query", LK.SIZEOF_QUERYFRAME)
)
    gd, ld = _u7_engine()
    proc = LK.lookupProcedure(lk_sym(_U7, Symbol("true")), 0, LK.MODULE_system(gd))
    q = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_NORMAL, proc, 0)
    @assert q != 0
    # the first frame and choice point of a query lie inside its own header (struct queryFrame), so each kind gets one above it
    if kind == "frame"
        LK.pushFrame!(ld, ld.lTop)
        ld.lTop += LK.SIZEOF_LOCALFRAME
    elseif kind == "choice point"
        LK.newChoice(ld, LK.CHP_DEBUG, ld.nframes)
    end
    LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_ref(ld)
    base = if kind == "frame"
        ld.frames[ld.nframes].base
    elseif kind == "choice point"
        ld.choices[ld.nchoices].base
    elseif kind == "foreign frame"
        ld.fliframes[ld.nfliframes].base
    else
        ld.queries[ld.nqueries].base
    end
    for i in 1:length(ld.slots)                 # no atom but the ones put here
        i > ld.lTop && (ld.slots[i] = LK.word(0))
    end
    a = LK.lookupAtom(ld.atoms, codeunits("s13up7 left word"))
    for i in (base + 1, base + size)
        ld.slots[i] = a
    end
    ld.slots[h + 1] = a                         # a term reference is no header: it stays
    LK.pl_garbage_collect_atoms(gd, ld)           # its own stack: `clear_header_cells!`
    @test ld.slots[base + 1] == LK.word(0)
    @test ld.slots[base + size] == LK.word(0)
    @test ld.slots[h + 1] == a
end

# tests/tabling/test_answer_discard.pl, atom_keep_reeval: `atom_count(borrow_, N), assertion(N == 0)` after the tables are gone; swipl has 0.
@testset "garbage_collect_atoms/0 keeps no atom for a word above lTop" begin
    _, ld = _u7_engine()
    a = LK.lookupAtom(ld.atoms, codeunits("s13up7 dead word"))
    n = ld.lTop + LK.AGC_LOCAL_MARGIN
    @assert n <= length(ld.slots)
    h = LK.PL_new_term_ref(ld)
    for i in (h + 1, ld.lTop + 1, n)
        ld.slots[i] = a
    end
    @test LK.pl_garbage_collect_atoms0(ld) == LK.FTRUE
    @test ld.slots[ld.lTop + 1] == LK.word(0)
    @test ld.slots[n] == LK.word(0)
    @test ld.slots[h + 1] == a                  # the predicate's own cells stay
end
