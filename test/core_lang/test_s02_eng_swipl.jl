# ORIGINAL: LK-ONLY — the engine predicates of S02-ENG (pl-thread.c at swipl-devel 18168e62: $engine_create/3, engine_destroy/1, engine_next/2, engine_post/2,3, engine_fetch/1, is_engine/1, interactor_post_answer, interactor_post_answer_nolock). The engines of this line are Julia tasks' slots, and the swipl oracle is not asked here: every expected value is written by hand from the C code (pl-thread.c:4097-4510 at the pin; each testset names the lines it reads), with a comment where the C source fixes the answer, and a comment where the row pins THIS line's own answer. NOTHING WAS RUN when this file was written: the expected values are read, not measured.
# allow-new-artifact: S02-ENG, the test of the engine predicates (pl-thread.c)
using Test, LogicKernel
const LK = LogicKernel

# test/core_lang/test_s02_eng_swipl.jl — what S02-ENG added, checked on the code (pin 18168e62):
#   * the registration of the seven predicates in `PL_predicates_from_thread` (all `PL_FA_VARARGS`);
#   * `$engine_create/3`: the handle (blob, or the alias), the options `alias(A)` and `stack_limit(Bytes)`, the errors, the counters;
#   * `engine_next/2` (`interactor_post_answer`): the statuses of the engine's query (answer, last answer, failure, exception), what follows;
#   * `engine_post/2,3` and `engine_fetch/1`: the package, the second post, the fetch with no package;
#   * `engine_destroy/1` (also on the engine itself) and the errors of an unknown handle;
#   * an engine that calls `engine_next/2`, `engine_post/2` on itself: the TH1 divergence (`permission_error(resume|post_to, engine, E)`);
#   * `statistics(engines, N)` and `statistics(engines_created, N)`.
# `engine_yield/1` is test_s13yld_swipl.jl's (S13YLD).
# NOT COVERED (owed): an engine that another
# thread runs (the lock then waits, as upstream's); the `inherit_from` option (scanned, not used, as upstream).
# No goal of an engine writes to the user output: the engine's local data does not copy the standard streams on this line.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

# a booted database, its engine attached to the calling task as the main thread, with an open foreign frame; `f(gd, ld)`, the slot empty after
function _with(f)
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    try
        return f(gd, ld)
    finally
        LK.TLD_set_LD(nothing)
    end
end

const _CTX = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
const _ECREATE = LK.pl_engine_create3_va
const _EDESTROY = LK.pl_engine_destroy1_va
const _NEXT = LK.pl_engine_next2_va
const _POST2 = LK.pl_engine_post2_va
const _POST3 = LK.pl_engine_post3_va
const _FETCH = LK.pl_engine_fetch1_va
const _ISENGINE = LK.pl_is_engine1_va

const _H = _rv(99)     # the engine's handle inside a goal that names itself
const _X = _rv(1)      # the template variable

# call the predicate `f` on `args` (a Prolog term of the term type: put with ONE PutVarMap, so a variable shared by two arguments stays shared; an Int: a
# term reference whose term is copied); `(succeeded, first argument's reference)`
function _call(ld, f, args...)
    n = length(args)
    t0 = LK.PL_new_term_refs(ld, n)
    pvm = LK.PutVarMap()
    for (i, a) in enumerate(args)
        if a isa Int
            LK.PL_put_term(ld, t0 + i - 1, a)
        else
            LK.putSlotValue!(ld, t0 + i, a, pvm)
        end
    end
    rc = f(ld, t0, n, _CTX)
    @assert rc == LK.FTRUE || rc == LK.FFALSE
    return rc == LK.FTRUE, t0
end

# a blob symbol has no text: `sym_text` refuses it (ArgumentError); the texts of a term's children, "<other>" for what has none
_stext(c) =
    LK.kind(c) === LK.SYM ?
    (
        try
            LK.sym_text(c)
        catch e
            e isa ArgumentError ? "<other>" : rethrow()
        end
    ) : "<other>"
_flat(f) =
    if LK.kind(f) === LK.SYM
        String[_stext(f)]
    else
        String[_stext(LK.child(f, i)) for i in 1:LK.nchildren(f)]
    end

# the formal part of the pending `error(Formal, Context)` as texts, the exception cleared; nothing: none pending
function _formal(ld)::Union{Nothing, Vector{String}}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    out = _flat(LK.child(lk_answer(ld, ex), 2))
    LK.PL_clear_exception(ld)
    return out
end
# the message of the context of the pending `error(_, context(_, Msg))`, "" when there is none (not cleared)
function _msg(ld)::String
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return ""
    e = lk_answer(ld, ex)
    LK.nchildren(e) >= 3 || return ""
    ctx = LK.child(e, 3)
    (LK.kind(ctx) !== LK.SYM && LK.nchildren(ctx) >= 3) || return ""
    m = LK.child(ctx, 3)
    return LK.kind(m) === LK.SYM ? _stext(m) : ""
end
# the pending exception as the ball's texts (a ball that is no error(_, _): `oops` is ["oops"]), the exception cleared
function _ball(ld)::Union{Nothing, Vector{String}}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    out = _flat(lk_answer(ld, ex))
    LK.PL_clear_exception(ld)
    return out
end

_goal_tg(goal::_R) = _rf("-", _X, goal)
_alias_opts(name::String) = _rlist(_rf("alias", _rs(name)))

# `\$engine_create(H, X-Goal, Opts)`: `(ok, reference of the handle)`
_new(ld, goal::_R, opts::_R=_rnil()) = _call(ld, _ECREATE, _H, _goal_tg(goal), opts)
# `engine_next(H, Answer)`: `(ok, reference of the answer)`
function _next(ld, h::Int)
    ok, t0 = _call(ld, _NEXT, h, _rv(5))
    return ok, t0 + 1
end
_th(gd, ld, h::Int) = LK.get_interactor(gd, ld, h, false)
_stat(ld, key::Symbol)::Int = (v=LK.number(); LK.swi_statistics(ld, key, v); Int(v.i))
_canon(ld, t::Int) = _rcanonical(lk_answer(ld, t))
_between() = _rf("between", _rg(1), _rg(3), _X)

@testset "S02-ENG r01 the seven predicates in PL_predicates_from_thread (pl-thread.c:4097-4510, the PRED_IMPL lines)" begin
    names = [(e.predicate_name, e.arity) for e in LK.PL_predicates_from_thread]
    for want in (
        ("\$engine_create", 3), ("engine_destroy", 1), ("engine_next", 2),
        ("engine_post", 2), ("engine_post", 3), ("engine_fetch", 1), ("is_engine", 1)
    )
        @test count(==(want), names) == 1
        e = LK.PL_predicates_from_thread[findfirst(==(want), names)]
        @test (e.flags & LK.PL_FA_VARARGS) != 0
    end
end

@testset "S02-ENG r01b thread_property(E, thread(T)) of an engine (pl-thread.c thread_thread_property)" begin
    _with() do gd, ld
        ok, h = _new(ld, _between())
        @test ok
        th = LK.get_interactor(gd, ld, h, true)
        t = LK.PL_new_term_ref(ld)
        # not running (interactor.thread NULL_ATOM): the property fails
        @test !LK.thread_thread_property(ld, th.info, t)
        @test LK.PL_exception(ld, 0) == 0
        # running in the main thread: its alias (the C's `alias ? alias : th->interactor.thread`)
        me = LK.create_thread_handle(gd, ld.thread_info)
        th.interactor_thread = me.symbol
        @test LK.thread_thread_property(ld, th.info, t)
        @test _canon(ld, t) == "main"
        # a thread that is no engine
        t2 = LK.PL_new_term_ref(ld)
        @test !LK.thread_thread_property(ld, ld.thread_info, t2)
        th.interactor_thread = nothing
    end
end

@testset "S02-ENG r02 \$engine_create/3 (pl-thread.c:4097-4170)" begin
    _with() do gd, ld
        ts = gd.thread
        @test _stat(ld, :engines_created) == 0 && (@atomic ts.engines_finished) == 0
        ok, h = _new(ld, _between())
        @test ok && LK.PL_exception(ld, 0) == 0
        # no alias: unify_thread_id answers the handle's blob
        @test LK.is_blob(lk_answer(ld, h))
        th = LK.get_interactor(gd, ld, h, true)
        @test th isa LK.thread_handle
        info = th.info
        @test info.is_engine && info.thread_data isa LK.PL_local_data{_R}     # new->thread.info->is_engine = true
        @test info.thread_data !== ld
        @test th.flags & LK.TH_IS_INTERACTOR != 0                            # set(th, TH_IS_INTERACTOR)
        @test th.interactor_query != 0 && th.interactor_package === nothing  # PL_open_query(...), no package yet
        @test th.interactor_mutex isa ReentrantLock && !islocked(th.interactor_mutex)
        @test _stat(ld, :engines_created) == 1 && _stat(ld, :engines) == 1    # ATOMIC_INC(&GD->statistics.engines_created)
        @test LK.GLOBAL_LD() === ld                                           # PL_set_engine(me, NULL): the creator is current again
        # is_engine/1 of the handle: true; of an atom that names no engine: false and no error (get_interactor(.., false))
        @test _call(ld, _ISENGINE, h)[1]
        @test !_call(ld, _ISENGINE, _rs("nosuch"))[1] && LK.PL_exception(ld, 0) == 0

        # alias(Name): unify_thread_id answers the alias; the thread table knows the name
        ok, h2 = _new(ld, _between(), _alias_opts("eng"))
        @test ok && _canon(ld, h2) == "eng"
        th2 = LK.get_interactor(gd, ld, h2, true)
        @test th2.alias !== nothing &&
            LK.sym_key(th2.alias) == LK.sym_key(LK.mk_sym(_R, :eng))
        @test ts.thread_table[LK.sym_key(LK.mk_sym(_R, :eng))] == th2.info.symbol != 0
        @test _call(ld, _ISENGINE, _rs("eng"))[1]
        @test _stat(ld, :engines_created) == 2

        # a second engine with the alias: aliasThread raises permission_error(create, engine, eng) ("Alias name already taken"); the engine
        # is destroyed again (destroy_interactor), and it was counted as created first (the increment is above the alias call)
        live = count(i -> i !== nothing && i.is_engine, ts.infos)
        ok, _ = _new(ld, _between(), _alias_opts("eng"))
        @test !ok
        @test _formal(ld) == ["permission_error", "create", "engine", "eng"]
        @test _stat(ld, :engines_created) == 3 && (@atomic ts.engines_finished) == 1
        @test count(i -> i !== nothing && i.is_engine, ts.infos) == live
        @test LK.GLOBAL_LD() === ld

        # A1 bound to something that is not the new handle: unify_thread_id fails, no exception: PL_uninstantiation_error(A1)
        ok, _ = _call(ld, _ECREATE, _rs("foo"), _goal_tg(_between()), _rnil())
        @test !ok
        @test _formal(ld) == ["uninstantiation_error", "foo"]
        @test _stat(ld, :engines_created) == 4 && (@atomic ts.engines_finished) == 2

        # the options: stack_limit(Bytes) is kept as the engine's limit in positions (words): bytes / 8 (THIS line's rule, `new.stacks_limit = limit`);
        # without it the engine takes the creator's limit (attrs.stack_limit = LD->stacks.limit)
        ok, h3 = _new(ld, _between(), _rlist(_rf("stack_limit", _rg(8_000_000))))
        @test ok && _th(gd, ld, h3).info.thread_data.stacks_limit == 1_000_000
        @test th.info.thread_data.stacks_limit == ld.stacks_limit
    end
end

# swipl 10.1.20 asked: `:- thread_initialization(G)` runs G in every engine that engine_create/3 makes, before its goal.
@testset "S13DIVTHR3 an engine runs \$thread_init/0 when it is made (pl-thread.c:7003)" begin
    _with() do gd, ld
        @test LK.visibleProcedure(gd, _rs("\$thread_init"), 0, LK.MODULE_system(gd)) !==
            nothing
        # the goals are clauses of '$toplevel':'$at_thread_initialization'/1 (boot/toplevel.pl); one of that name in system is not read
        sdb = _RDB(gd, ld, LK.lookupModule(gd, _rs("\$toplevel")))
        goal = _rf(
            ":", _rs("system"), _rf("set_prolog_flag", _rs("occurs_check"), _rs("error"))
        )
        _radd!(sdb, _rf("\$at_thread_initialization", goal))
        @test ld.prolog_flag_occurs_check === LK.OCCURS_CHECK_FALSE
        ok, h = _new(ld, _between())
        @test ok && LK.GLOBAL_LD() === ld
        eld = _th(gd, ld, h).info.thread_data
        @test eld.prolog_flag_occurs_check === LK.OCCURS_CHECK_ERROR
        @test ld.prolog_flag_occurs_check === LK.OCCURS_CHECK_FALSE  # the creator's flag is its own
        ok, a = _next(ld, h)                                          # the engine still runs its goal
        @test ok && _canon(ld, a) == "1"
    end
end

@testset "S02-ENG r03 engine_next/2 runs the query to its answers (pl-thread.c:4293-4433)" begin
    _with() do gd, ld
        ts = gd.thread
        ok, h = _new(ld, _between())
        @test ok
        th = _th(gd, ld, h)
        # PL_S_TRUE: an answer, the engine stays: the query is open, the task has its own engine again, the mutex is free
        ok, a = _next(ld, h)
        @test ok && _canon(ld, a) == "1"
        @test th.interactor_query != 0 && th.info !== nothing &&
            (@atomic ts.engines_finished) == 0
        @test th.interactor_thread === nothing                        # th->interactor.thread = NULL_ATOM at the end of the call
        @test LK.GLOBAL_LD() === ld && !islocked(th.interactor_mutex)
        ok, a = _next(ld, h)
        @test ok && _canon(ld, a) == "2" && th.interactor_query != 0
        # PL_S_LAST: the last answer (between/3 leaves no choice point at its upper bound): the query is closed, the engine done (done_interactor),
        # the flag TH_INTERACTOR_NOMORE is set and the handle stays valid for one more engine_next/2
        ok, a = _next(ld, h)
        @test ok && _canon(ld, a) == "3"
        @test th.interactor_query == 0 && th.info === nothing
        @test th.flags & LK.TH_INTERACTOR_NOMORE != 0 &&
            th.flags & LK.TH_INTERACTOR_DONE != 0
        @test (@atomic ts.engines_finished) == 1 && _stat(ld, :engines) == 0
        @test LK.GLOBAL_LD() === ld && !islocked(th.interactor_mutex)
        @test _call(ld, _ISENGINE, h)[1]                              # "or one whose last answer is still to be taken"
        # after the last answer: query == 0 and NOMORE: the flag is cleared, DONE set, the call fails with no error
        ok, _ = _next(ld, h)
        @test !ok && LK.PL_exception(ld, 0) == 0
        @test th.flags & LK.TH_INTERACTOR_NOMORE == 0 &&
            th.flags & LK.TH_INTERACTOR_DONE != 0
        # then there is no engine left: existence_error(engine, E)
        ok, _ = _next(ld, h)
        @test !ok
        @test _formal(ld) == ["existence_error", "engine", "<other>"]
        @test (@atomic ts.engines_finished) == 1

        # a goal that fails: PL_S_FALSE: the call fails, the engine is done (counted once), the next call is the existence error
        ok, hf = _new(ld, _rs("fail"))
        @test ok
        thf = _th(gd, ld, hf)
        ok, _ = _next(ld, hf)
        @test !ok && LK.PL_exception(ld, 0) == 0
        @test thf.interactor_query == 0 && thf.info === nothing &&
            (@atomic ts.engines_finished) == 2
        @test LK.GLOBAL_LD() === ld
        ok, _ = _next(ld, hf)
        @test !ok && _formal(ld) == ["existence_error", "engine", "<other>"]

        # a goal that throws: PL_S_EXCEPTION: the ball is raised in the CALLER (PL_raise_exception), the engine is done
        ok, he = _new(ld, _rf("throw", _rs("oops")))
        @test ok
        the = _th(gd, ld, he)
        ok, _ = _next(ld, he)
        @test !ok
        @test _ball(ld) == ["oops"]
        @test the.interactor_query == 0 && the.info === nothing &&
            (@atomic ts.engines_finished) == 3
        @test LK.GLOBAL_LD() === ld && !islocked(the.interactor_mutex)

        # an answer on the first call and nothing else: X = a is deterministic: PL_S_LAST at once
        ok, hl = _new(ld, _rf("=", _X, _rs("a")))
        ok, a = _next(ld, hl)
        @test ok && _canon(ld, a) == "a"
        @test _th(gd, ld, hl).flags & LK.TH_INTERACTOR_NOMORE != 0

        # a handle that names nothing, or is no atom: the errors of get_interactor(.., true)
        ok, _ = _call(ld, _NEXT, _rs("nosuch"), _rv(5))
        @test !ok && _formal(ld) == ["existence_error", "engine", "nosuch"]
        ok, _ = _call(ld, _NEXT, _rg(7), _rv(5))
        @test !ok && _formal(ld) == ["type_error", "engine", "<other>"]
    end
end

@testset "S02-ENG r04 engine_post/2,3 and engine_fetch/1 (pl-thread.c:4437-4502)" begin
    _with() do gd, ld
        # engine_post/2 records the term; the engine's engine_fetch/1 takes it and clears the package (th->interactor.package = 0)
        ok, h = _new(ld, _rf("engine_fetch", _X))
        @test ok
        th = _th(gd, ld, h)
        @test th.interactor_package === nothing
        @test _call(ld, _POST2, h, _rf("hello", _rg(1)))[1]
        @test th.interactor_package !== nothing && !islocked(th.interactor_mutex)
        # a second post while the first is not fetched: permission_error(post_to, engine, E); the first package stays
        first_pkg = th.interactor_package
        ok, _ = _call(ld, _POST2, h, _rs("again"))
        @test !ok && _formal(ld) == ["permission_error", "post_to", "engine", "<other>"]
        @test th.interactor_package === first_pkg && !islocked(th.interactor_mutex)
        # engine_post/3 (the package is the same pending one) raises the same error at the top of interactor_post_answer_nolock, the engine untouched
        ok, _ = _call(ld, _POST3, h, _rs("again"), _rv(5))
        @test !ok && _formal(ld) == ["permission_error", "post_to", "engine", "<other>"]
        @test th.interactor_query != 0 && th.interactor_package === first_pkg
        # engine_next/2 runs engine_fetch/1: X is hello(1), the goal exits at once (PL_S_LAST); the package is taken
        ok, a = _next(ld, h)
        @test ok && _canon(ld, a) == "hello(1)"
        @test th.interactor_package === nothing && th.interactor_query == 0

        # engine_post/3: post and resume in one call
        ok, h2 = _new(ld, _rf("engine_fetch", _X))
        @test ok
        ok, t0 = _call(ld, _POST3, h2, _rf("foo", _rg(2)), _rv(5))
        @test ok && _canon(ld, t0 + 2) == "foo(2)"
        th2 = _th(gd, ld, h2)
        @test th2.interactor_package === nothing && !islocked(th2.interactor_mutex)
        @test LK.GLOBAL_LD() === ld

        # engine_fetch/1 with no package: error(existence_error(term, delivery, Id), context(_, 'Use engine_post/2,3')) (pl-thread.c:4495-4500),
        # raised in the engine and passed to the caller of engine_next/2
        ok, h3 = _new(ld, _rf("engine_fetch", _X))
        @test ok
        ok, _ = _next(ld, h3)
        @test !ok
        @test _msg(ld) == "Use engine_post/2,3"
        # the third argument is the engine's handle (unify_thread_id(exv+1, info)): its blob, not an unbound variable
        @test LK.is_blob(LK.child(LK.child(lk_answer(ld, LK.PL_exception(ld, 0)), 2), 4))
        @test _formal(ld) == ["existence_error", "term", "delivery", "<other>"]
        # engine_fetch/1 in the main thread (no engine): the same error
        ok, _ = _call(ld, _FETCH, _rv(5))
        @test !ok
        f = _formal(ld)
        @test f !== nothing && f[1:3] == ["existence_error", "term", "delivery"]
        # an unknown handle: the error of get_interactor(.., true), before anything is recorded
        ok, _ = _call(ld, _POST2, _rs("nosuch"), _rs("x"))
        @test !ok && _formal(ld) == ["existence_error", "engine", "nosuch"]
    end
end

@testset "S02-ENG r05 engine_destroy/1 (pl-thread.c:4233-4247)" begin
    _with() do gd, ld
        ts = gd.thread
        ok, h = _new(ld, _between(), _alias_opts("eng"))
        @test ok
        th = _th(gd, ld, h)
        key = LK.sym_key(LK.mk_sym(_R, :eng))
        @test haskey(ts.thread_table, key)
        @test _call(ld, _EDESTROY, h)[1]
        # destroy_interactor: the query closed, the record gone, the engine counted, the alias free; the mutex stays
        # until the handle is collected (the C of 10.1.21), and is free
        @test th.interactor_query == 0 && th.info === nothing &&
            !islocked(th.interactor_mutex)
        @test (@atomic ts.engines_finished) == 1 && _stat(ld, :engines) == 0
        @test !haskey(ts.thread_table, key)
        @test LK.GLOBAL_LD() === ld
        # the engine no longer exists: is_engine/1 false; destroying it again raises existence_error(engine, E)
        @test !_call(ld, _ISENGINE, h)[1]
        # (the engine was made with the alias `eng`, so its handle is that text atom: the culprit E is `eng`, a text, not a blob)
        ok, _ = _call(ld, _EDESTROY, h)
        @test !ok && _formal(ld) == ["existence_error", "engine", "eng"]
        # the alias can be taken again
        ok, _ = _new(ld, _between(), _alias_opts("eng"))
        @test ok
        # type error of a term that is no atom
        ok, _ = _call(ld, _EDESTROY, _rg(3))
        @test !ok && _formal(ld) == ["type_error", "engine", "<other>"]

        # an engine that destroys ITSELF: `th->info == LD->thread.info`: permission_error(destroy, engine, E), before the lock is taken
        ok, hs = _new(
            ld,
            _rf("catch", _rf("engine_destroy", _H), _rf("error", _X, _rv(2)), _rs("true"))
        )
        @test ok
        ok, a = _next(ld, hs)
        @test ok
        @test _flat(lk_answer(ld, a)) ==
            ["permission_error", "destroy", "engine", "<other>"]
        ths = _th(gd, ld, hs)
        @test ths.flags & LK.TH_INTERACTOR_NOMORE != 0                  # the goal went on and exited (catch/3 recovered): the engine is done
        @test LK.GLOBAL_LD() === ld
    end
end

@testset "S02-ENG r06 an engine that resumes or posts to itself: TH1, permission_error instead of waiting (the block's DIVERGES (2))" begin
    _with() do gd, ld
        ts = gd.thread
        # engine_next/2 inside the engine of the same handle: the calling task holds the engine's mutex (engine_next/2 above it took it);
        # upstream's simpleMutexLock waits for ever, this line raises permission_error(resume, engine, E)
        ok, h = _new(
            ld,
            _rf(
                "catch",
                _rf("engine_next", _H, _rv(2)),
                _rf("error", _X, _rv(3)),
                _rs("true")
            )
        )
        @test ok
        ok, a = _next(ld, h)
        @test ok
        @test _flat(lk_answer(ld, a)) == ["permission_error", "resume", "engine", "<other>"]
        @test !islocked(_th(gd, ld, h).interactor_mutex)
        # engine_post/2 inside the engine: permission_error(post_to, engine, E) (the lock is the same)
        ok, h2 = _new(
            ld,
            _rf(
                "catch",
                _rf("engine_post", _H, _rs("x")),
                _rf("error", _X, _rv(3)),
                _rs("true")
            )
        )
        @test ok
        ok, a = _next(ld, h2)
        @test ok
        @test _flat(lk_answer(ld, a)) ==
            ["permission_error", "post_to", "engine", "<other>"]
        th2 = _th(gd, ld, h2)
        @test th2.interactor_package === nothing                        # nothing was recorded
        @test !islocked(th2.interactor_mutex)
        # engine_post/3 inside the engine: permission_error(resume, engine, E) (interactor_post_answer takes the lock first)
        ok, h3 = _new(
            ld,
            _rf(
                "catch",
                _rf("engine_post", _H, _rs("x"), _rv(2)),
                _rf("error", _X, _rv(3)),
                _rs("true")
            )
        )
        @test ok
        ok, a = _next(ld, h3)
        @test ok
        @test _flat(lk_answer(ld, a)) == ["permission_error", "resume", "engine", "<other>"]
        # an engine resumed from another engine: the inner engine's mutex is not held by the task, it runs and the outer engine's slot is back
        ok, hb = _new(ld, _rf("=", _X, _rs("inner")))
        @test ok
        ok, ho = _new(ld, _rf("engine_next", lk_answer(ld, hb), _X))
        @test ok
        ok, a = _next(ld, ho)
        @test ok && _canon(ld, a) == "inner"
        @test _th(gd, ld, hb).flags & LK.TH_INTERACTOR_NOMORE != 0
        @test !islocked(_th(gd, ld, hb).interactor_mutex) &&
            !islocked(_th(gd, ld, ho).interactor_mutex)
        @test LK.GLOBAL_LD() === ld
    end
end

@testset "S02-ENG r07 statistics(engines, N) and statistics(engines_created, N) (pl-prims.c:6246-6252, the counters of pl-thread.c)" begin
    @test Base.isfieldatomic(LK.thread_state{_R}, :engines_created) &&
        Base.isfieldatomic(LK.thread_state{_R}, :engines_finished)     # ATOMIC_INC: any thread makes and ends engines
    _with() do gd, ld
        ts = gd.thread
        @test _stat(ld, :engines) == 0 && _stat(ld, :engines_created) == 0
        ok, h1 = _new(ld, _between())
        ok, h2 = _new(ld, _rf("=", _X, _rs("a")), _alias_opts("eng"))
        @test _stat(ld, :engines_created) == 2 && _stat(ld, :engines) == 2
        # an engine that fails to get its alias is created and finished: created + 1, engines unchanged
        ok, _ = _new(ld, _between(), _alias_opts("eng"))
        @test !ok
        LK.PL_clear_exception(ld)
        @test _stat(ld, :engines_created) == 3 && _stat(ld, :engines) == 2 &&
            (@atomic ts.engines_finished) == 1
        # engine_destroy/1: engines - 1, created as it was
        @test _call(ld, _EDESTROY, h1)[1]
        @test _stat(ld, :engines_created) == 3 && _stat(ld, :engines) == 1
        # an engine that gives its last answer is finished: engines - 1
        @test _next(ld, h2)[1]
        @test _stat(ld, :engines_created) == 3 && _stat(ld, :engines) == 0 &&
            (@atomic ts.engines_finished) == 3
    end
end

@testset "S02-ENG r08 interactor_post_answer clears interactor.thread once the call is over (pl-thread.c:4402-4423)" begin
    # Row for ENG-M48. r03 reads `th.interactor_thread === nothing` too, but the main thread of a fresh database has no handle
    # (`info.symbol == 0`), so `thread_symbol(ld)` is `nothing` and a call that forgets to clear the field passes it. A handle for the
    # main thread's record gives `thread_symbol` a value: the field is set on entry (`th->interactor.thread = thread_symbol(LD)`) and
    # reset at the end (`th->interactor.thread = NULL_ATOM`, pl-thread.c:4415-4416).
    _with() do gd, ld
        mh = LK.create_thread_handle(gd, ld.thread_info)
        sym = LK.thread_symbol(ld)
        @test sym !== nothing && mh.symbol !== nothing              # the row is not vacuous: the caller has a symbol
        ok, h = _new(ld, _between())
        @test ok
        th = _th(gd, ld, h)
        @test th.interactor_thread === nothing                        # not set before a call
        ok, a = _next(ld, h)                                          # PL_S_TRUE
        @test ok && _canon(ld, a) == "1"
        @test th.interactor_thread === nothing
        ok, a = _next(ld, h)
        @test ok && _canon(ld, a) == "2"
        @test th.interactor_thread === nothing
        ok, a = _next(ld, h)                                          # PL_S_LAST
        @test ok && _canon(ld, a) == "3"
        @test th.interactor_thread === nothing
        # a goal that throws: the field is cleared on the exception path as well (the call returns, not unwinds)
        ok, he = _new(ld, _rf("throw", _rs("oops")))
        @test ok
        the = _th(gd, ld, he)
        ok, _ = _next(ld, he)
        @test !ok
        @test _ball(ld) == ["oops"]
        @test the.interactor_thread === nothing
        # engine_post/3 takes the same path
        ok, hp = _new(ld, _rf("engine_fetch", _X))
        @test ok
        thp = _th(gd, ld, hp)
        ok, t0 = _call(ld, _POST3, hp, _rf("foo", _rg(2)), _rv(5))
        @test ok && _canon(ld, t0 + 2) == "foo(2)"
        @test thp.interactor_thread === nothing
    end
end
