# ORIGINAL: LK-ONLY — prolog_choice_attribute/3 and its helpers, the stack-space test of trace_if_space and the OS thread name (THR-A7). Expected values are written from swipl-devel 18168e62's pl-trace.c and pl-thread.c (each testset names its lines), with these answers taken from swipl 10.1.20 where it can be queried: `prolog_choice_attribute(a, type, _)` and `(f(x), type, _)` raise `type_error(choice, ...)`, `(1.5, type, _)` too; `(_, type, _)` and `(_, _, _)` raise `instantiation_error`; `(99999999, type, _)` and `(-1, type, _)` raise `existence_error(choice, N)`; the CHOICE is checked before the key (`(a, foo, _)` and `(a, 1, _)` are `type_error(choice, a)`, `(99999999, foo, _)` is `existence_error`); on a real choice point `(C, foo, _)` raises `domain_error(key, foo)`, `(C, 1, _)` and `(C, f(x), _)` and `(C, "type", _)` raise `type_error(atom, ...)`, `(C, _, _)` raises `instantiation_error`; `(C, type, clause)` and `(C, type, foo)` fail against the real type `catch`; `type` of a `repeat` redo choice is `foreign`; `(C, pc, _)` fails on a catch choice; `(C, frame, F)` and `(C, parent, P)` give integers; `(C, clause, _)` on a catch choice is a C assertion (`ch->type == CHP_CLAUSE`, pl-trace.c:2790: swipl stops with the failed assertion), pinned here as an `AssertionError`. The choice points of a goal are not reachable by their position in a test of the engine: the stack is built by the primitives (pushFrame!, newChoice, setJumpChoice!, as test_local_stack.jl), hand-written from the C. The OS thread's name is read from `/proc/thread-self/comm`.
# allow-new-artifact: THR-A7, the test of prolog_choice_attribute/3, trace_if_space and set_os_thread_name (pl-trace.c:138-190, 2163-2187, 2715-2800; pl-thread.c:2088-2124)
# test/core_lang/test_thr_a7_class_a_swipl.jl — what THR-A7 added, checked on the code (pin 18168e62):
#   * `PL_put_choice`, `PL_get_choice`, `valid_choice` (pl-trace.c:138-190) and the lookup of a position on the chain, `_choice_at`;
#   * `in_clause_jump`, `choice_type_atom` and `prolog_choice_attribute/3` (pl-trace.c:2715-2800): the keys parent, frame, type, pc, clause;
#   * `have_space_for_debugging`, `trace_if_space` (pl-trace.c:2163-2187) and `set_max_len`;
#   * `set_os_thread_name_from_charp` and `set_os_thread_name` (pl-thread.c:2088-2124): the 15-byte cut, the first NUL.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-trace.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_sym(name::Symbol) = LK.mk_sym(_P, name)
_c(name::Symbol, args::_P...) = LK.mk_expr(_P, _P[_sym(name), args...])
_a(name::Symbol) = _sym(name)
_i(n::Int) = lk_gnd(_P, n)
_f(x::Float64) = lk_gnd(_P, x)
_v() = LK.mk_var(_P, LK.fresh_var_keys!(1))

# a term reference holding the term `x`
function _ref(ld, x::_P)::Int
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, x)
    return t
end

# the formal part of the pending exception as texts, the exception cleared (nothing: none pending)
function _formal(ld)::Union{Nothing, Vector{String}}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    f = LK.child(lk_answer(ld, ex), 2)
    out = String[]
    if LK.kind(f) === LK.SYM
        push!(out, LK.sym_text(f))
    else
        for i in 1:LK.nchildren(f)
            c = LK.child(f, i)
            push!(out, LK.kind(c) === LK.SYM && !LK.is_blob(c) ? LK.sym_text(c) : "<other>")
        end
    end
    LK.PL_clear_exception(ld)
    return out
end

# whether `f()` fails an assertion whose message contains `needle`
function _asserts(f, needle::String)::Bool
    try
        f()
    catch e
        return e isa AssertionError && occursin(needle, e.msg)
    end
    return false
end

# a local stack of choice points built by the primitives (test_local_stack.jl), BEFORE the foreign frame that holds the term references
# (every choice point lies below `lTop`): a frame `fr1` of the user clause `thra7p`, then on it
#   top (CHP_TOP), clause (CHP_CLAUSE, its clause reference set), dbg (CHP_DEBUG), jump (CHP_JUMP resuming at code word 1),
#   catch (CHP_CATCH); a frame `fr2` of the same predicate with no clause reference and the jump `noclause`; the frame `frF` of
#   between/3 (a non-deterministic foreign predicate) with the jump `redo` at its `I_FREDO` word (5); and `bad`, a jump of `fr1`
#   that the tests move (its `value_pc`), which starts one past the end of the clause's code.
function _hand(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    ld.GD = gd
    user = LK.MODULE_user(gd)
    head = LK.mk_sym(T, :thra7p)
    proc = LK.lookupProcedure(head, 0, user)
    cl = LK.compileClause(gd, ld, head, nothing, proc, user)
    cref = LK.ClauseRef{T}(nothing, LK.word(0), cl, nothing)
    fr1 = LK.pushFrame!(ld, ld.lTop)
    ld.frames[fr1].predicate = cl.predicate
    ld.frames[fr1].clause = cref
    ld.lTop = LK.argFrameP(ld.frames[fr1].base, Int(cl.variables))
    top = LK.newChoice(ld, LK.CHP_TOP, fr1)
    clause = LK.newChoice(ld, LK.CHP_CLAUSE, fr1)
    ld.choices[clause].value_clause.cref = cref
    dbg = LK.newChoice(ld, LK.CHP_DEBUG, fr1)
    jump = LK.newChoice(ld, LK.CHP_JUMP, fr1)
    LK.setJumpChoice!(ld, jump, 1)
    catchc = LK.newChoice(ld, LK.CHP_CATCH, fr1)
    fr2 = LK.pushFrame!(ld, ld.lTop)
    ld.frames[fr2].predicate = cl.predicate
    ld.frames[fr2].clause = nothing
    ld.lTop = LK.argFrameP(ld.frames[fr2].base, 0)
    noclause = LK.newChoice(ld, LK.CHP_JUMP, fr2)
    LK.setJumpChoice!(ld, noclause, 1)
    btw = LK.isCurrentProcedure(LK.sym_key(LK.mk_sym(T, :between)), 3, LK.MODULE_system(gd))
    fdef = btw.definition
    frF = LK.pushFrame!(ld, ld.lTop)
    ld.frames[frF].predicate = fdef
    ld.frames[frF].clause = nothing
    ld.lTop = LK.argFrameP(ld.frames[frF].base, 3)
    redo = LK.newChoice(ld, LK.CHP_JUMP, frF)
    LK.setJumpChoice!(ld, redo, length(fdef.codes))
    bad = LK.newChoice(ld, LK.CHP_JUMP, fr1)
    LK.setJumpChoice!(ld, bad, length(cl.codes) + 1)
    LK.PL_open_foreign_frame(ld)
    chs = (;
        top, clause, dbg, jump, catchc, noclause, redo, bad, fr1, fr2, frF
    )
    return gd, ld, cl, fdef, chs
end

# the position of choice point `ch`
_pos(ld, ch::Int)::Int = ld.choices[ch].base

const _CTX = LK.foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)
# `prolog_choice_attribute(Choice, Key, V)` as the engine calls it: `(true or false, the V reference)`
function _pca(ld, choice::_P, key::_P)
    t0 = LK.PL_new_term_refs(ld, 3)
    LK.putSlotValue!(ld, t0 + 1, choice)
    LK.putSlotValue!(ld, t0 + 2, key)
    LK.putSlotValue!(ld, t0 + 3, _v())
    rc = LK.pl_prolog_choice_attribute3_va(ld, t0, 3, _CTX)
    @assert rc == LK.FTRUE || rc == LK.FFALSE
    return rc == LK.FTRUE, t0 + 2
end

# the answer of the attribute `key` of the choice point `ch`: `(ok, the value)`
function _attr(ld, ch::Int, key::Symbol)
    ok, t = _pca(ld, _i(_pos(ld, ch)), _a(key))
    return ok, ok ? lk_answer(ld, t) : nothing
end

@testset "THR-A7 PL_put_choice, PL_get_choice, valid_choice (pl-trace.c:138-190)" begin
    gd, ld, cl, fdef, h = _hand(_P)
    t = LK.PL_new_term_ref(ld)
    # PL_put_choice: the position, or `none` for no choice point
    @test LK.PL_put_choice(ld, t, h.clause)
    @test lk_eq(lk_answer(ld, t), _i(_pos(ld, h.clause)))
    @test LK.PL_put_choice(ld, t, 0)
    @test lk_eq(lk_answer(ld, t), _a(:none))
    @test LK.PL_put_choice(ld, t, h.redo)
    @test lk_eq(lk_answer(ld, t), _i(_pos(ld, h.redo)))
    # the positions rise with the chain
    all = (h.top, h.clause, h.dbg, h.jump, h.catchc, h.noclause, h.redo, h.bad)
    @test issorted([_pos(ld, c) for c in all]) && allunique([_pos(ld, c) for c in all])
    # _choice_at: a position on the chain is its record, any other is none
    for c in all
        @test LK._choice_at(ld, _pos(ld, c)) == c
        @test LK._choice_at(ld, _pos(ld, c) + 1) == 0
        @test LK._choice_at(ld, _pos(ld, c) - 1) == 0
    end
    @test LK._choice_at(ld, -1) == 0
    @test LK._choice_at(ld, ld.lTop) == 0
    @test LK._choice_at(ld, ld.lTop + 100) == 0
    # PL_get_choice: a position gives (true, record); no choice point existence_error; no integer type_error
    for c in all
        r = LK.PL_new_term_ref(ld)
        LK.putSlotValue!(ld, r + 1, _i(_pos(ld, c)))
        @test LK.PL_get_choice(ld, r) == (true, c)
        @test _formal(ld) === nothing
    end
    for (x, formal) in (
        (_i(_pos(ld, h.clause) + 1), ["existence_error", "choice", "<other>"]),
        (_i(-1), ["existence_error", "choice", "<other>"]),
        (_i(ld.lTop), ["existence_error", "choice", "<other>"]),
        (_a(:a), ["type_error", "choice", "a"]),
        (_f(1.5), ["type_error", "choice", "<other>"]),
        (_c(:f, _a(:x)), ["type_error", "choice", "<other>"]),
        (_v(), ["instantiation_error"])
    )
        r = _ref(ld, x)
        @test LK.PL_get_choice(ld, r) == (false, 0)
        @test _formal(ld) == formal
    end
    # valid_choice: a live frame below `lTop`
    for c in all
        @test LK.valid_choice(ld, c)
    end
    c = h.clause
    saved = ld.choices[c].frame
    ld.choices[c].frame = 0                              # no frame
    @test !LK.valid_choice(ld, c)
    ld.choices[c].frame = ld.nframes + 1                 # a frame that is not live
    @test !LK.valid_choice(ld, c)
    ld.choices[c].frame = saved
    @test LK.valid_choice(ld, c)
    top = ld.lTop
    ld.lTop = ld.frames[h.fr1].base                      # the frame is not below `lTop`
    @test !LK.valid_choice(ld, c)
    ld.lTop = ld.frames[h.fr1].base + 1
    @test LK.valid_choice(ld, c)
    ld.lTop = top
    # PL_get_choice refuses a position whose frame is not valid: existence_error
    ld.choices[c].frame = 0
    r = _ref(ld, _i(_pos(ld, c)))
    @test LK.PL_get_choice(ld, r) == (false, 0)
    @test _formal(ld) == ["existence_error", "choice", "<other>"]
    ld.choices[c].frame = saved
end

@testset "THR-A7 in_clause_jump (pl-trace.c:2715-2735)" begin
    gd, ld, cl, fdef, h = _hand(_P)
    n = length(cl.codes)
    @test n >= 1
    # a jump inside its clause's code: the 0-based offset (value_pc is 1-based)
    @test LK.in_clause_jump(ld, h.jump) == 0
    LK.setJumpChoice!(ld, h.bad, n)
    @test LK.in_clause_jump(ld, h.bad) == n - 1
    LK.setJumpChoice!(ld, h.bad, 1)
    @test LK.in_clause_jump(ld, h.bad) == 0
    # outside the code: -1
    LK.setJumpChoice!(ld, h.bad, n + 1)
    @test LK.in_clause_jump(ld, h.bad) == -1
    LK.setJumpChoice!(ld, h.bad, 0)
    @test LK.in_clause_jump(ld, h.bad) == -1
    LK.setJumpChoice!(ld, h.bad, -3)
    @test LK.in_clause_jump(ld, h.bad) == -1
    # no clause reference on the frame; a foreign predicate; not a jump (whatever its position says); no frame
    for c in (h.top, h.clause, h.dbg, h.catchc)
        LK.setJumpChoice!(ld, c, 1)
        @test LK.in_clause_jump(ld, c) == -1
        LK.setJumpChoice!(ld, c, 0)
    end
    @test LK.in_clause_jump(ld, h.noclause) == -1
    @test LK.in_clause_jump(ld, h.redo) == -1
    for c in (h.top, h.clause, h.dbg, h.catchc)
        @test LK.in_clause_jump(ld, c) == -1
    end
    LK.setJumpChoice!(ld, h.jump, 1)
    @test LK.in_clause_jump(ld, h.jump) == 0
    saved = ld.choices[h.jump].frame
    ld.choices[h.jump].frame = 0
    @test LK.in_clause_jump(ld, h.jump) == -1
    ld.choices[h.jump].frame = saved
    # the clause reference without a clause
    cr = ld.frames[h.fr1].clause
    ld.frames[h.fr1].clause = LK.ClauseRef{_P}(nothing, LK.word(0), nothing, nothing)
    @test LK.in_clause_jump(ld, h.jump) == -1
    ld.frames[h.fr1].clause = cr
    @test LK.in_clause_jump(ld, h.jump) == 0
    # a frame with no predicate
    pr = ld.frames[h.fr1].predicate
    ld.frames[h.fr1].predicate = nothing
    @test LK.in_clause_jump(ld, h.jump) == -1
    ld.frames[h.fr1].predicate = pr
    @test LK.in_clause_jump(ld, h.jump) == 0
    # a foreign predicate's frame holding a clause reference is still no jump inside a clause
    @test (fdef.flags & LK.P_FOREIGN) != 0
    ld.frames[h.fr1].predicate = fdef
    @test LK.in_clause_jump(ld, h.jump) == -1
    ld.frames[h.fr1].predicate = pr
end

@testset "THR-A7 choice_type_atom (pl-trace.c:2740-2760)" begin
    gd, ld, cl, fdef, h = _hand(_P)
    @test lk_eq(LK.choice_type_atom(ld, h.top), _a(:top))
    @test lk_eq(LK.choice_type_atom(ld, h.clause), _a(:clause))
    @test lk_eq(LK.choice_type_atom(ld, h.dbg), _a(:debug))
    @test lk_eq(LK.choice_type_atom(ld, h.jump), _a(:jump))
    @test lk_eq(LK.choice_type_atom(ld, h.catchc), _a(:catch))
    # a jump outside its clause: the I_FREDO of a foreign predicate is `foreign`
    @test fdef.codes[5] == LK.I_FREDO && ld.choices[h.redo].value_pc == 5
    @test lk_eq(LK.choice_type_atom(ld, h.redo), _a(:foreign))
    # ... anything else is upstream's assert(0)
    @test _asserts(() -> LK.choice_type_atom(ld, h.bad), "choice_type_atom")
    @test _asserts(() -> LK.choice_type_atom(ld, h.noclause), "choice_type_atom")
    LK.setJumpChoice!(ld, h.redo, 1)                     # not the I_FREDO word
    @test _asserts(() -> LK.choice_type_atom(ld, h.redo), "choice_type_atom")
    LK.setJumpChoice!(ld, h.redo, 0)
    @test _asserts(() -> LK.choice_type_atom(ld, h.redo), "choice_type_atom")
    LK.setJumpChoice!(ld, h.redo, length(fdef.codes) + 1)
    @test _asserts(() -> LK.choice_type_atom(ld, h.redo), "choice_type_atom")
    LK.setJumpChoice!(ld, h.redo, 5)
    @test lk_eq(LK.choice_type_atom(ld, h.redo), _a(:foreign))
    # a jump inside its clause stays `jump` whatever the predicate is
    LK.setJumpChoice!(ld, h.bad, 1)
    @test lk_eq(LK.choice_type_atom(ld, h.bad), _a(:jump))
end

@testset "THR-A7 prolog_choice_attribute/3: the errors (pl-trace.c:2762-2800)" begin
    gd, ld, cl, fdef, h = _hand(_P)
    pos = _pos(ld, h.catchc)
    ie = ["instantiation_error"]
    tc(x) = ["type_error", "choice", x]
    rows = (
        # the choice first (swipl: the key is not read before it)
        (_a(:a), _a(:type), tc("a")),
        (_a(:a), _a(:foo), tc("a")),
        (_a(:a), _i(1), tc("a")),
        (_v(), _a(:type), ie),
        (_v(), _v(), ie),
        (_i(99999999), _a(:type), ["existence_error", "choice", "<other>"]),
        (_i(99999999), _a(:foo), ["existence_error", "choice", "<other>"]),
        (_i(-1), _a(:type), ["existence_error", "choice", "<other>"]),
        (_i(pos + 1), _a(:type), ["existence_error", "choice", "<other>"]),
        (_f(1.5), _a(:type), tc("<other>")),
        (_c(:f, _a(:x)), _a(:type), tc("<other>")),
        # the key of a real choice point
        (_i(pos), _a(:foo), ["domain_error", "key", "foo"]),
        (_i(pos), _a(:pcc), ["domain_error", "key", "pcc"]),
        (_i(pos), _a(:Type), ["domain_error", "key", "Type"]),
        (_i(pos), _i(1), ["type_error", "atom", "<other>"]),
        (_i(pos), _c(:f, _a(:x)), ["type_error", "atom", "<other>"]),
        (_i(pos), _v(), ie)
    )
    for (i, (chc, key, formal)) in enumerate(rows)
        ok, t = _pca(ld, chc, key)
        @test !ok
        @test _formal(ld) == formal
    end
end

@testset "THR-A7 prolog_choice_attribute/3: the keys on a built stack" begin
    gd, ld, cl, fdef, h = _hand(_P)
    pos(c) = _pos(ld, c)
    # type
    for (c, ty) in (
        (h.top, :top), (h.clause, :clause), (h.dbg, :debug), (h.jump, :jump),
        (h.catchc, :catch), (h.redo, :foreign)
    )
        ok, v = _attr(ld, c, :type)
        @test ok && lk_eq(v, _a(ty))
        @test _formal(ld) === nothing
    end
    # a given value that differs fails, one that agrees succeeds
    for (given, expect) in ((_a(:catch), true), (_a(:clause), false), (_a(:foo), false))
        t0 = LK.PL_new_term_refs(ld, 3)
        LK.putSlotValue!(ld, t0 + 1, _i(pos(h.catchc)))
        LK.putSlotValue!(ld, t0 + 2, _a(:type))
        LK.putSlotValue!(ld, t0 + 3, given)
        rc = LK.pl_prolog_choice_attribute3_va(ld, t0, 3, _CTX)
        @test (rc == LK.FTRUE) == expect
        @test _formal(ld) === nothing
    end
    # frame: the position of the frame
    for (c, fr) in (
        (h.top, h.fr1), (h.clause, h.fr1), (h.jump, h.fr1), (h.catchc, h.fr1),
        (h.noclause, h.fr2), (h.redo, h.frF)
    )
        ok, v = _attr(ld, c, :frame)
        @test ok && lk_eq(v, _i(ld.frames[fr].base))
    end
    @test ld.frames[h.fr1].base < ld.frames[h.fr2].base < ld.frames[h.frF].base
    # pc: the offset of a jump inside its clause; a clause, top, catch, debug choice and a foreign redo have none
    ok, v = _attr(ld, h.jump, :pc)
    @test ok && lk_eq(v, _i(0))
    LK.setJumpChoice!(ld, h.bad, length(cl.codes))
    ok, v = _attr(ld, h.bad, :pc)
    @test ok && lk_eq(v, _i(length(cl.codes) - 1))
    for c in (h.top, h.clause, h.dbg, h.catchc, h.redo, h.noclause)
        ok, v = _attr(ld, c, :pc)
        @test !ok
        @test _formal(ld) === nothing
    end
    # parent: the next older choice point, a debug choice point skipped, none at the root
    ok, v = _attr(ld, h.top, :parent)
    @test !ok && _formal(ld) === nothing
    for (c, par) in (
        (h.clause, h.top), (h.dbg, h.clause), (h.jump, h.clause),     # dbg is skipped
        (h.catchc, h.jump), (h.noclause, h.catchc), (h.redo, h.noclause), (h.bad, h.redo)
    )
        ok, v = _attr(ld, c, :parent)
        @test ok && lk_eq(v, _i(pos(par)))
    end
    # clause: the reference of the clause of a clause choice point
    ok, v = _attr(ld, h.clause, :clause)
    @test ok && lk_eq(v, LK.lookup_clref(gd, cl))
    @test _formal(ld) === nothing
    #   ... none with no clause reference
    saved = ld.choices[h.clause].value_clause.cref
    ld.choices[h.clause].value_clause.cref = nothing
    ok, v = _attr(ld, h.clause, :clause)
    @test !ok && _formal(ld) === nothing
    ld.choices[h.clause].value_clause.cref = LK.ClauseRef{_P}(
        nothing, LK.word(0), nothing, nothing
    )
    ok, v = _attr(ld, h.clause, :clause)
    @test !ok && _formal(ld) === nothing
    ld.choices[h.clause].value_clause.cref = saved
    ok, v = _attr(ld, h.clause, :clause)
    @test ok
    #   ... any other type is upstream's assertion (swipl stops on it)
    for c in (h.top, h.catchc, h.jump)
        @test _asserts(() -> _attr(ld, c, :clause), "CHP_CLAUSE")
    end
    # an unregistered pc/frame/type on a text that only looks like a key
    ok, t = _pca(ld, _i(pos(h.clause)), _a(:parent2))
    @test !ok && _formal(ld) == ["domain_error", "key", "parent2"]
end

@testset "THR-A7 have_space_for_debugging, trace_if_space, set_max_len" begin
    gd, ld, cl, fdef, h = _hand(_P)
    # the default stack limit leaves room
    @test LK.have_space_for_debugging(ld)
    ld.gTop += 7                                        # something on the global stack
    used = sum(w -> LK._used_stack(ld, w), (:local, :global, :trail))
    @test used > 0
    # the room is 100000 words (800000 bytes) beyond what is in use: a limit of exactly that is no room, one word more is
    ld.stacks_limit = used ÷ 8 + 100000
    @test !LK.have_space_for_debugging(ld)
    ld.stacks_limit = used ÷ 8 + 100001
    @test LK.have_space_for_debugging(ld)
    ld.stacks_limit = used ÷ 8 + 99999
    @test !LK.have_space_for_debugging(ld)
    ld.stacks_limit = 100000
    @test !LK.have_space_for_debugging(ld)
    # trace_if_space: with room, tracing mode (and the skip level of tracemode); without, nothing is changed
    ld.stacks_limit = LK.STACK_LIMIT_DEFAULT
    ld.debugstatus_debugging = true                     # debug and trace modes on:
    #                                                     tracemode sends no message
    ld.debugstatus_tracing = true
    ld.debugstatus_skiplevel = UInt(0)
    @test LK.trace_if_space(ld)
    @test ld.debugstatus_tracing
    @test ld.debugstatus_skiplevel == LK.SKIP_VERY_DEEP
    ld.debugstatus_skiplevel = UInt(0)
    ld.stacks_limit = 100000
    @test !LK.trace_if_space(ld)
    @test ld.debugstatus_skiplevel == UInt(0)
    @test ld.debugstatus_tracing
    ld.debugstatus_tracing = false
    ld.debugstatus_debugging = false
    @test !LK.trace_if_space(ld)
    @test !ld.debugstatus_tracing && !ld.debugstatus_debugging
    # set_max_len (over `_grow_width`): the larger of the old maximum and the length in bytes
    @test LK._grow_width(3, "ab") == 3
    @test LK._grow_width(3, "abcd") == 4
    @test LK._grow_width(3, "abc") == 3
    @test LK._grow_width(0, "") == 0
    @test LK._grow_width(0, "é") == 2                   # two bytes, one character
    @test LK._grow_width(5, "é") == 5
end

@testset "THR-A7 set_os_thread_name, set_os_thread_name_from_charp" begin
    comm() = chomp(read("/proc/thread-self/comm", String))
    old = comm()
    try
        @test LK.set_os_thread_name_from_charp("lk7name")
        @test comm() == "lk7name"
        # the text is cut to 15 bytes (strncpy(name, s, 15))
        long = "x" * "y"^20
        @test LK.set_os_thread_name_from_charp(long)
        @test comm() == long[1:15]
        @test LK.set_os_thread_name_from_charp("a"^15)
        @test comm() == "a"^15
        @test LK.set_os_thread_name_from_charp("b"^16)
        @test comm() == "b"^15
        @test LK.set_os_thread_name_from_charp("c"^14)
        @test comm() == "c"^14
        # ... and at its first NUL
        @test LK.set_os_thread_name_from_charp("abc\0def")
        @test comm() == "abc"
        @test LK.set_os_thread_name_from_charp("\0abc")
        @test comm() == ""
        @test LK.set_os_thread_name_from_charp("")
        @test comm() == ""
        # a text of more than 15 bytes with a NUL inside it
        @test LK.set_os_thread_name_from_charp("de\0" * "f"^20)
        @test comm() == "de"
        # an atom's text
        @test LK.set_os_thread_name(_sym(:alias7))
        @test comm() == "alias7"
        @test LK.set_os_thread_name(_sym(Symbol("w" * "z"^20)))
        @test comm() == "w" * "z"^14
    finally
        LK.set_os_thread_name_from_charp(old)
    end
    @test comm() == old
end
