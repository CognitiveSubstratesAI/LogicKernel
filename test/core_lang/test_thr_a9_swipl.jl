# ORIGINAL: LK-ONLY — the port masks, trace/0 and notrace, prolog_skip_level/2, portPrompt, clear_skip, put_frame_port, put_frame_message, the help texts and the safe stack walk of pl-trace.c (THR-A9). Expected values: `prolog_skip_level/2` rows come from swipl 10.1.20 (queried, scripts in the agent scratchpad t9/q.pl, q2.pl): `(X, X)` unifies the current level and succeeds; `(Old, very_deep)` / `(Old, redo_in_skip)` / `(Old, 5)` set it and give the old one as `very_deep`, `redo_in_skip` or the integer; `(_, foo)` is `type_error(integer, foo)`, `(_, -1)` `domain_error(not_less_than_zero, -1)`, `(_, 1.5)` `type_error(integer, 1.5)`, `(_, _)` `instantiation_error`, `(_, 99999999999999999999)` `representation_error(size_t)`; a level of 2^64-1 reads back as `very_deep`, 2^64-2 as `redo_in_skip`, 2^63 as -2^63 (the `size_t` taken as an `intptr_t`); `(7, 5)` against level `very_deep` fails. The tracer's help text is what swipl prints for the `h` command of the tracer (`printf 'h\nc\n' | swipl -q -f none -g "trace, atom_length(a,_), notrace"`). The rest is hand-written from pl-trace.c at the pin 18168e62 (each testset names its lines): the port and message terms cannot be queried from swipl.
# allow-new-artifact: THR-A9, the test of the port masks, trace/notrace/tracing, prolog_skip_level/2, portPrompt, clear_skip, put_frame_port, put_frame_message, helpTrace, helpInterrupt, PL_get_context, PL_step_context, frameAtLevel (pl-trace.c:429-450, 471-480, 971-1130, 1296-1320, 1636-1710, 2288-2340)
# test/core_lang/test_thr_a9_swipl.jl — what THR-A9 added, checked on the code (pin 18168e62):
#   * the port masks and `portPrompt`, `clear_skip`;
#   * `pl_trace`, `pl_notrace`, `pl_tracing` (the debugger status, not the printing: a bare database may not print messages) and `pl_prolog_skip_level2_va`;
#   * `put_frame_port` and `put_frame_message` (the terms `redo(PC)`, `exception(Ball)`, `frame(F, Choice, Port, PC)`);
#   * `_help_trace_text` (swipl's text, byte for byte), the interrupt help text, `helpTrace`/`helpInterrupt` only as far as they write nothing but their text;
#   * `PL_get_context`, `PL_step_context`, `frameAtLevel` over frames chained by hand.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-trace.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_sym(name::Symbol) = LK.mk_sym(_P, name)
_c(name::Symbol, args::_P...) = LK.mk_expr(_P, _P[_sym(name), args...])
_a(name::Symbol) = _sym(name)
# a value above the Int range is a BigInt (a UInt would not be a grounded value of every term type)
_i(n::Integer) = lk_gnd(_P, typemin(Int) <= n <= typemax(Int) ? Int(n) : BigInt(n))
_f(x::Float64) = lk_gnd(_P, x)
_v() = LK.mk_var(_P, LK.fresh_var_keys!(1))
_nil() = LK.mk_nil(_P)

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

# whether `f()` fails an assertion
function _asserts(f)::Bool
    try
        f()
    catch e
        return e isa AssertionError
    end
    return false
end

# frames built by the primitives (as test_thr_a7_class_a_swipl.jl's `_hand`), BEFORE the foreign frame that holds the term references:
#   fr1: a frame of the user clause `thra9p` (level 1, no parent: a query's top frame in a real run), fr2: a frame of the same
#   predicate with no clause reference (level 2, parent fr1), frF: a frame of between/3 (foreign; level 3, parent fr2);
#   `ch` is a CHP_CLAUSE choice point of fr1.
function _hand(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    ld.GD = gd
    user = LK.MODULE_user(gd)
    head = LK.mk_sym(T, :thra9p)
    proc = LK.lookupProcedure(head, 0, user)
    cl = LK.compileClause(gd, ld, head, nothing, proc, user)
    cref = LK.ClauseRef{T}(nothing, LK.word(0), cl, nothing)
    fr1 = LK.pushFrame!(ld, ld.lTop)
    ld.frames[fr1].predicate = cl.predicate
    ld.frames[fr1].clause = cref
    ld.frames[fr1].parent = 0
    ld.frames[fr1].level = UInt32(1)
    ld.lTop = LK.argFrameP(ld.frames[fr1].base, Int(cl.variables))
    ch = LK.newChoice(ld, LK.CHP_CLAUSE, fr1)
    ld.choices[ch].value_clause.cref = cref
    fr2 = LK.pushFrame!(ld, ld.lTop)
    ld.frames[fr2].predicate = cl.predicate
    ld.frames[fr2].clause = nothing
    ld.frames[fr2].parent = fr1
    ld.frames[fr2].level = UInt32(2)
    ld.lTop = LK.argFrameP(ld.frames[fr2].base, 0)
    btw = LK.isCurrentProcedure(LK.sym_key(LK.mk_sym(T, :between)), 3, LK.MODULE_system(gd))
    fdef = btw.definition
    frF = LK.pushFrame!(ld, ld.lTop)
    ld.frames[frF].predicate = fdef
    ld.frames[frF].clause = nothing
    ld.frames[frF].parent = fr2
    ld.frames[frF].level = UInt32(3)
    ld.lTop = LK.argFrameP(ld.frames[frF].base, 3)
    LK.PL_open_foreign_frame(ld)
    return gd, ld, cl, (; fr1, fr2, frF, ch)
end

const _CTX = LK.foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)

# `prolog_skip_level(Old, New)` as the engine calls it: `(true or false, the Old answer or nothing)`; `new` is a term or a reference
function _psl(ld, old::_P, new::_P)
    t0 = LK.PL_new_term_refs(ld, 2)
    vm = LK.PutVarMap()           # ONE map for both slots: `(x, x)` is one variable, as a clause body's two arguments are
    LK.putSlotValue!(ld, t0 + 1, old, vm)
    LK.putSlotValue!(ld, t0 + 2, new, vm)
    rc = LK.pl_prolog_skip_level2_va(ld, t0, 2, _CTX)
    @assert rc == LK.FTRUE || rc == LK.FFALSE
    return rc == LK.FTRUE, lk_answer(ld, t0)
end

@testset "THR-A9 the port masks and portPrompt (pl-incl.h, pl-trace.c:429-443)" begin
    @test (LK.NO_PORT, LK.CALL_PORT, LK.EXIT_PORT) == (0, 1, 2)
    @test (LK.FAIL_PORT, LK.REDO_PORT) == (4, 8)
    @test (LK.UNIFY_PORT, LK.CUT_CALL_PORT) == (16, 64)
    @test (LK.CUT_EXIT_PORT, LK.EXCEPTION_PORT) == (128, 256)
    @test LK.CUT_PORT == 192
    @test LK.PORT_MASK == 511
    @test (LK.WFG_TRACING, LK.WFG_BACKTRACE, LK.WFG_CHOICE) == (0x2000, 0x4000, 0x8000)
    for (p, s) in (
        (LK.CALL_PORT, " Call:  "), (LK.REDO_PORT, " Redo:  "),
        (LK.FAIL_PORT, " Fail:  "), (LK.EXIT_PORT, " Exit:  "),
        (LK.UNIFY_PORT, " Unify: "),
        (LK.EXCEPTION_PORT, " Exception: "), (LK.CUT_CALL_PORT, " Cut call: "),
        (LK.CUT_EXIT_PORT, " Cut exit: "), (LK.NO_PORT, ""), (3, ""), (LK.CUT_PORT, "")
    )
        @test LK.portPrompt(p) == s
    end
end

@testset "THR-A9 clear_skip (pl-trace.c:471-480)" begin
    gd, ld, cl, h = _hand(_P)
    f = ld.frames[h.fr2]
    for port in (LK.EXIT_PORT, LK.FAIL_PORT, LK.REDO_PORT, LK.EXCEPTION_PORT)
        f.flags |= LK.FR_SKIPPED
        ld.debugstatus_skiplevel = UInt(2)
        @test LK.clear_skip(ld, port, h.fr2, 7) == 7
        @test (f.flags & LK.FR_SKIPPED) == 0
        @test ld.debugstatus_skiplevel == LK.SKIP_VERY_DEEP
    end
    # a call, cut or unify port ends nothing
    cut_ports = (LK.CALL_PORT, LK.CUT_CALL_PORT, LK.CUT_EXIT_PORT)
    for port in (cut_ports..., LK.UNIFY_PORT, LK.CUT_PORT)
        f.flags |= LK.FR_SKIPPED
        ld.debugstatus_skiplevel = UInt(2)
        @test LK.clear_skip(ld, port, h.fr2, 9) == 9
        @test (f.flags & LK.FR_SKIPPED) != 0
        @test ld.debugstatus_skiplevel == UInt(2)
    end
    # another level than the frame's: nothing ends, and the other flags stay
    f.flags = LK.FR_SKIPPED | LK.FR_CAUGHT
    ld.debugstatus_skiplevel = UInt(3)
    @test LK.clear_skip(ld, LK.EXIT_PORT, h.fr2, 1) == 1
    @test f.flags == (LK.FR_SKIPPED | LK.FR_CAUGHT)
    @test ld.debugstatus_skiplevel == UInt(3)
    f.flags = LK.FR_SKIPPED | LK.FR_CAUGHT
    ld.debugstatus_skiplevel = UInt(2)
    @test LK.clear_skip(ld, LK.EXIT_PORT, h.fr2, 1) == 1
    @test f.flags == LK.FR_CAUGHT
end

@testset "THR-A9 pl_trace, pl_notrace, pl_tracing (pl-trace.c:2288-2300)" begin
    gd, ld, cl, h = _hand(_P)
    ld.debugstatus_tracing = false
    @test LK.pl_tracing(ld) == LK.FFALSE
    ld.debugstatus_tracing = true
    @test LK.pl_tracing(ld) == LK.FTRUE
    # the printing of the mode change may not work on a bare database: the status is what is read
    ld.debugstatus_tracing = false
    ld.debugstatus_debugging = false
    LK.pl_trace(ld)
    @test ld.debugstatus_tracing
    @test ld.debugstatus_debugging
    @test LK.pl_tracing(ld) == LK.FTRUE
    LK.pl_notrace(ld)
    @test !ld.debugstatus_tracing
    @test LK.pl_tracing(ld) == LK.FFALSE
    @test ld.debugstatus_debugging
end

@testset "THR-A9 prolog_skip_level/2 (pl-trace.c:2305-2340; swipl 10.1.20)" begin
    gd, ld, cl, h = _hand(_P)
    big = UInt(typemax(UInt))
    ld.debugstatus_skiplevel = LK.SKIP_VERY_DEEP
    # the old level, and (X, X) succeeds without a change
    x = _v()
    ok, ans = _psl(ld, x, x)
    @test ok && lk_eq(ans, _a(:very_deep))
    @test ld.debugstatus_skiplevel == LK.SKIP_VERY_DEEP
    ok, ans = _psl(ld, _v(), _i(5))
    @test ok && lk_eq(ans, _a(:very_deep))
    @test ld.debugstatus_skiplevel == UInt(5)
    ok, ans = _psl(ld, _v(), _a(:redo_in_skip))
    @test ok && lk_eq(ans, _i(5))
    @test ld.debugstatus_skiplevel == LK.SKIP_REDO_IN_SKIP
    ok, ans = _psl(ld, _v(), _a(:very_deep))
    @test ok && lk_eq(ans, _a(:redo_in_skip))
    @test ld.debugstatus_skiplevel == LK.SKIP_VERY_DEEP
    # the old level is unified: a wrong guess fails and changes nothing
    @test !_psl(ld, _i(7), _i(5))[1]
    @test ld.debugstatus_skiplevel == LK.SKIP_VERY_DEEP
    @test !_psl(ld, _a(:redo_in_skip), _i(5))[1]
    ld.debugstatus_skiplevel = LK.SKIP_REDO_IN_SKIP
    @test !_psl(ld, _a(:very_deep), _i(5))[1]
    @test ld.debugstatus_skiplevel == LK.SKIP_REDO_IN_SKIP
    ld.debugstatus_skiplevel = UInt(3)
    @test !_psl(ld, _i(7), _i(5))[1]
    @test ld.debugstatus_skiplevel == UInt(3)
    ld.debugstatus_skiplevel = UInt(0)
    ok, ans = _psl(ld, _i(0), _i(0))
    @test ok && lk_eq(ans, _i(0))
    ok, ans = _psl(ld, _i(0), _a(:redo_in_skip))
    @test ok && lk_eq(ans, _i(0))
    @test ld.debugstatus_skiplevel == LK.SKIP_REDO_IN_SKIP
    # the bounds: 2^64-1 is very_deep, 2^64-2 is redo_in_skip, 2^63 reads back as -2^63
    ld.debugstatus_skiplevel = UInt(0)
    @test _psl(ld, _v(), _i(big))[1]
    @test ld.debugstatus_skiplevel == LK.SKIP_VERY_DEEP
    @test _psl(ld, _v(), _i(big - 1))[1]
    @test ld.debugstatus_skiplevel == LK.SKIP_REDO_IN_SKIP
    @test _psl(ld, _v(), _i(UInt(1) << 63))[1]
    @test ld.debugstatus_skiplevel == UInt(1) << 63
    x = _v()
    ok, ans = _psl(ld, x, x)
    @test ok && lk_eq(ans, _i(typemin(Int)))
    # the errors (the level stays)
    ld.debugstatus_skiplevel = UInt(3)
    for (new, formal) in (
        (_a(:foo), ["type_error", "integer", "foo"]),
        (_i(-1), ["domain_error", "not_less_than_zero", "<other>"]),
        (_f(1.5), ["type_error", "integer", "<other>"]),
        (_c(:f, _a(:x)), ["type_error", "integer", "<other>"]),
        (_v(), ["instantiation_error"])
    )
        @test !_psl(ld, _v(), new)[1]
        @test _formal(ld) == formal
        @test ld.debugstatus_skiplevel == UInt(3)
    end
    @test !_psl(ld, _v(), _i(BigInt(2)^64))[1]
    @test _formal(ld) == ["representation_error", "<other>"]          # size_t(18446744073709551616), 10.1.21
    # (X, Y): two variables are no unification of a level: instantiation_error (swipl: the same)
    ld.debugstatus_skiplevel = LK.SKIP_VERY_DEEP
    @test !_psl(ld, _v(), _v())[1]
    @test _formal(ld) == ["instantiation_error"]
end

# the term a `put_frame_port` makes, `(ok, answer)`; `pc` is the position in the clause or nothing
function _pfp(ld, frame::Int, flags::Integer, pc)
    t = LK.PL_new_term_ref(ld)
    ok = LK.put_frame_port(ld, t, frame, Int(flags), pc)
    return ok, ok ? lk_answer(ld, t) : nothing
end

@testset "THR-A9 put_frame_port (pl-trace.c:1033-1090)" begin
    gd, ld, cl, h = _hand(_P)
    pc = LK.Code(cl, 3)
    for (flags, name) in (
        (LK.NO_PORT, :none), (LK.CALL_PORT, :call), (LK.EXIT_PORT, :exit),
        (LK.FAIL_PORT, :fail), (LK.UNIFY_PORT, :unify),
        (LK.WFG_BACKTRACE, :backtrace), (LK.WFG_CHOICE, :choice),
        (LK.CALL_PORT | LK.WFG_TRACING, :call)
    )
        ok, ans = _pfp(ld, h.fr1, flags, pc)
        @test ok && lk_eq(ans, _a(name))
    end
    # a port with a PC: the offset in the clause of the frame (a `Code` indexes from 1)
    for (flags, name) in (
        (LK.REDO_PORT, :redo), (LK.CUT_CALL_PORT, :cut_call),
        (LK.CUT_EXIT_PORT, :cut_exit)
    )
        ok, ans = _pfp(ld, h.fr1, flags, pc)
        @test ok && lk_eq(ans, _c(name, _i(2)))
        ok, ans = _pfp(ld, h.fr1, flags, LK.Code(cl, 1))
        @test ok && lk_eq(ans, _c(name, _i(0)))
        # no PC, a foreign frame and a frame without a clause: 0
        ok, ans = _pfp(ld, h.fr1, flags, nothing)
        @test ok && lk_eq(ans, _c(name, _i(0)))
        ok, ans = _pfp(ld, h.frF, flags, pc)
        @test ok && lk_eq(ans, _c(name, _i(0)))
        ok, ans = _pfp(ld, h.fr2, flags, pc)
        @test ok && lk_eq(ans, _c(name, _i(0)))
        # a PC at position 0 is NULL
        ok, ans = _pfp(ld, h.fr1, flags, LK.Code(cl, 0))
        @test ok && lk_eq(ans, _c(name, _i(0)))
    end
    # a foreign frame that carries a clause reference: still 0 (the P_FOREIGN test, not only the missing clause)
    ld.frames[h.frF].clause = ld.frames[h.fr1].clause
    ok, ans = _pfp(ld, h.frF, LK.REDO_PORT, pc)
    @test ok && lk_eq(ans, _c(:redo, _i(0)))
    ld.frames[h.frF].clause = nothing
    # the exception port carries the pending exception
    pending = ld.exception_pending
    ld.exception_pending = _ref(ld, _c(:foo, _i(1)))
    ok, ans = _pfp(ld, h.fr1, LK.EXCEPTION_PORT, pc)
    @test ok && lk_eq(ans, _c(:exception, _c(:foo, _i(1))))
    ld.exception_pending = pending
    # a flag word that is no port is the C assertion
    @test _asserts(() -> _pfp(ld, h.fr1, LK.CALL_PORT | LK.EXIT_PORT, pc))
    @test _asserts(() -> _pfp(ld, h.fr1, LK.WFG_BACKTRACE | LK.CALL_PORT, pc))
end

@testset "THR-A9 put_frame_message (pl-trace.c:1093-1126)" begin
    gd, ld, cl, h = _hand(_P)
    pc = LK.Code(cl, 3)
    pos(fr) = ld.frames[fr].base
    function msg(frame, bfr, pc, flags)
        t = LK.PL_new_term_ref(ld)
        ok = LK.put_frame_message(ld, t, frame, bfr, pc, flags)
        return ok, ok ? lk_answer(ld, t) : nothing
    end
    cp = ld.choices[h.ch].base
    ok, ans = msg(h.fr1, h.ch, pc, LK.REDO_PORT)
    @test ok && lk_eq(ans, _c(:frame, _i(pos(h.fr1)), _i(cp), _c(:redo, _i(2)), _i(2)))
    ok, ans = msg(h.fr1, 0, pc, LK.CALL_PORT)
    @test ok && lk_eq(ans, _c(:frame, _i(pos(h.fr1)), _a(:none), _a(:call), _i(2)))
    # no PC: []
    ok, ans = msg(h.fr1, h.ch, nothing, LK.EXIT_PORT)
    @test ok && lk_eq(ans, _c(:frame, _i(pos(h.fr1)), _i(cp), _a(:exit), _nil()))
    # a PC at position 0 is NULL: []
    ok, ans = msg(h.fr1, h.ch, LK.Code(cl, 0), LK.CALL_PORT)
    @test ok && lk_eq(ans, _c(:frame, _i(pos(h.fr1)), _i(cp), _a(:call), _nil()))
    # a frame without a clause: []
    ok, ans = msg(h.fr2, h.ch, pc, LK.FAIL_PORT)
    @test ok && lk_eq(ans, _c(:frame, _i(pos(h.fr2)), _i(cp), _a(:fail), _nil()))
    # a foreign frame: foreign, whatever the PC
    ok, ans = msg(h.frF, h.ch, pc, LK.CALL_PORT)
    @test ok && lk_eq(ans, _c(:frame, _i(pos(h.frF)), _i(cp), _a(:call), _a(:foreign)))
    ok, ans = msg(h.frF, h.ch, nothing, LK.UNIFY_PORT)
    @test ok && lk_eq(ans, _c(:frame, _i(pos(h.frF)), _i(cp), _a(:unify), _a(:foreign)))
end

@testset "THR-A9 put_frame_message: no room for its four references answers false (pl-trace.c:1093-1126)" begin
    # pl-trace.c put_frame_message starts with `if ( !(av = PL_new_term_refs(4)) ) return false` (pl-fli.c:450-476: the
    # reference is 0 when ensureLocalSpace fails). The local stack is full and its limit is the stack's own size (the limit
    # formula of growStacks, src/pl-gc.jl, with the global stack and the trail as they are), as in
    # test_local_stack.jl's PL_new_term_ref row; the overflow is raised and the answer is false. The mutant A9-M92 goes on with
    # the reference 0 and answers true or raises.
    gd, ld, cl, h = _hand(_P)
    pc = LK.Code(cl, 3)
    t = LK.PL_new_term_ref(ld)
    others = ld.gTop + ld.global_spare + length(ld.trail) + ld.trail_spare
    ld.stacks_limit = ld.lMax + ld.local_spare + others
    ld.lTop = ld.lMax
    # the overflow's context counts the choice points from ld.BFR (pl-alloc.c choice_points, src/pl-alloc.jl:80-93), a chain that
    # ends with no query left is not tested for (as upstream): the hand-made choice point `h.ch` has no parent and no query
    # holds it, so the count would not end. The message is made for `h.ch`, which is passed by number, not through BFR.
    ld.BFR = 0
    ok = LK.put_frame_message(ld, t, h.fr1, h.ch, pc, LK.CALL_PORT)
    @test ok === false
    @test ld.exception_term != 0 && ld.outofstack === :local   # the false came from the overflow, raised once
end

@testset "THR-A9 the help texts (pl-trace.c:900-960, 1915-1925; swipl 10.1.20)" begin
    gd, ld, cl, h = _hand(_P)
    # what swipl prints for the tracer's `h` command, byte for byte
    swipl_help = string(
        "Trace commands:\n",
        "+                 set spy point         | -              clear spy point\n",
        "/c|e|r|f|u|a goal find goal at port     | .              repeat find\n",
        "a                 abort to toplevel     | A              alternatives\n",
        "b                 break (new toplevel)  | c (ret, space) creep to next port\n",
        "[depth] d         depth for printing    | e              exit Prolog\n",
        "f                 make goal fail        | [depth] g      backtrace (-N from top)\n",
        "h (?)             help                  | i              ignore current goal\n",
        "l                 leap to spy point     | L              list current goal\n",
        "[level] r         retry goal [at level] | s              skip over\n",
        "[level] S         save goal [at level]  | u              up (complete goal)\n",
        "p                 print goals           | w              (quoted) write goals\n",
        "m                 exception details     | C              toggle show context\n"
    )
    @test LK._help_trace_text() == swipl_help
    @test length(LK._TRACE_COMMANDS) == 24
    @test LK._HELP_INTERRUPT_TEXT == string(
        "Options:\n",
        "a:           abort         b:           break\n",
        "c:           continue      e:           exit\n",
        "g:           goals         s:           C-backtrace\n",
        "t:           trace         p:\t\t  Show PID\n",
        "h (?):       help\n"
    )
    # the writers write to user_error: they return nothing and leave the stream usable
    @test LK.helpTrace(ld) === nothing
    @test LK.helpInterrupt(ld) === nothing
end

@testset "THR-A9 PL_get_context, PL_step_context, frameAtLevel (pl-trace.c:1296)" begin
    gd, ld, cl, h = _hand(_P)
    mk() = LK.pl_context_t{_P}(nothing, 0, 0, nothing)
    # PL_get_context: no query: the environment frame, no PC
    ld.environment_frame = h.frF
    c = mk()
    @test LK.PL_get_context(ld, c, 0)
    @test c.ld === ld && c.qf == 0 && c.fr == h.frF && c.pc === nothing
    # the walk: frF -> fr2 -> fr1, the PC of each step is the frame's program pointer
    ld.frames[h.frF].programPointer = LK.Code(cl, 4)
    ld.frames[h.fr2].programPointer = LK.Code(cl, 2)
    # `frameAtLevel` below loops over `PL_step_context` until it answers false: a step that does not move (or never ends) would
    # make it wait for ever, so the walk's own answers are kept in `walk_ok` and the `frameAtLevel` rows run only when they hold
    r1 = LK.PL_step_context(ld, c)
    @test r1
    s1 = c.fr == h.fr2 && c.pc == LK.Code(cl, 4)
    @test s1
    r2 = LK.PL_step_context(ld, c)
    @test r2
    s2 = c.fr == h.fr1 && c.pc == LK.Code(cl, 2)
    @test s2
    # a frame past lTop is no frame on the stack: the walk ends where it is
    c2 = mk()
    c2.fr = h.fr2
    top = ld.lTop
    ld.lTop = ld.frames[h.fr2].base
    r3 = LK.PL_step_context(ld, c2)
    @test !r3
    @test c2.fr == h.fr2
    ld.lTop = top
    # a frame past the live ones is no frame
    c4 = mk()
    c4.fr = ld.nframes + 1
    r4 = LK.PL_step_context(ld, c4)
    @test !r4
    # no frame: nothing to step, false
    c3 = mk()
    r5 = LK.PL_step_context(ld, c3)
    @test !r5
    walk_ok = r1 && s1 && r2 && s2 && !r3 && !r4 && !r5
    if walk_ok
        # frameAtLevel: level 0 is the frame given; a level on the walk its frame; no such level 0
        @test LK.frameAtLevel(ld, h.fr1, 0, false) == h.fr1
        @test LK.frameAtLevel(ld, 0, 0, false) == 0
        @test LK.frameAtLevel(ld, h.fr1, 3, false) == h.frF
        @test LK.frameAtLevel(ld, h.fr1, 2, false) == h.fr2
        @test LK.frameAtLevel(ld, h.fr2, 1, false) == h.fr1
        # a walk that ends at fr1 (a query's top frame) must not reach `queryOfFrame` (no query here): fr1 is made the last frame on the
        # stack by lowering `lTop` to its base, so `PL_step_context` stops there
        ld.environment_frame = h.fr1
        top = ld.lTop
        ld.lTop = ld.frames[h.fr1].base
        @test LK.frameAtLevel(ld, h.fr1, 5, false) == 0
        @test LK.frameAtLevel(ld, h.fr1, 1, false) == h.fr1
        ld.lTop = top
        ld.environment_frame = h.fr2
        @test LK.frameAtLevel(ld, h.frF, 2, false) == h.fr2
        ld.environment_frame = 0
        @test LK.frameAtLevel(ld, h.fr1, 1, false) == 0
    end
end
