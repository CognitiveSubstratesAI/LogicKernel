# ORIGINAL: S13YLD's gate for the debugger's yield (pl-trace.c tracePort, PL_get_trace_context, PL_set_trace_action; pl-vmi.c the
# debug_* helpers and debug_resume). No swipl-devel counterpart as a file.
# The pinned lines are swipl 10.1.20's: a C program built with swipl-ld consults test_s13yld_debug.pl, opens `Goal(X)` with
# PL_Q_CATCH_EXCEPTION | PL_Q_EXT_STATUS | PL_Q_ALLOW_YIELD | PL_Q_TRACE_WITH_YIELD and, at every PL_S_YIELD_DEBUG, prints the port
# (argument 3 of PL_get_trace_context) and the frame's predicate_indicator, then answers PL_set_trace_action: the scenario's action at
# the scenario's yield, else continue. After the yields: `true V` / `last V` (the answer), `false`, or `exception F` (the formal of an
# error/2 ball). This file does the same through the kernel's functions.
# UNVERIFIED on the kernel: gate decides (the pinned lines are swipl's; no row has run on the kernel).
# TERM TYPES PER CHUNK: REFERENCE — the run loop over term references; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _YD = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _YD_PROGRAM = joinpath(@__DIR__, "test_s13yld_debug.pl")

_yd_text(ld, t)::String = String(copy(LK.PL_get_chars(ld, t, LK.CVT_WRITEQ)))

"`port name/arity` of the port the query yielded at, as the C program of the header prints it."
function _yd_port(gd, ld)::String
    msg = LK.PL_new_term_ref(ld)
    @assert LK.PL_get_trace_context(ld, msg)
    port = LK.PL_new_term_ref(ld)
    @assert LK.PL_get_arg(ld, 3, msg, port)
    av = LK.PL_new_term_refs(ld, 3)
    @assert LK.PL_get_arg(ld, 1, msg, av)
    @assert LK.PL_put_atom(ld, av + 1, LK.mk_sym(_YD, :predicate_indicator))
    attr = LK.isCurrentProcedure(
        sym_key(lk_sym(_YD, :prolog_frame_attribute)), 3, LK.MODULE_system(gd)
    )
    port_text = _yd_text(ld, port)
    @assert LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_NODEBUG, attr, av)
    return port_text * " " * _yd_text(ld, av + 2)
end

# The row marks the port that got the action with `<action>`; the action itself is the row's third field.
"The log of `goal(X)`, the action `action` at yield `at` (0: none), `continue` at every other."
function _yd_log(goal::String, at::Int, action::String)::Vector{String}
    gd = LK.PL_global_data{_YD}()
    ld = LK.PL_local_data{_YD}(gd)
    st, _ = LK.load_file!(gd, ld, _YD_PROGRAM)
    @assert st === :ok
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_YD, Symbol(goal))), 1, LK.MODULE_user(gd))
    @assert proc !== nothing
    a = LK.PL_new_term_ref(ld)
    flags =
        LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS | LK.PL_Q_ALLOW_YIELD |
        LK.PL_Q_TRACE_WITH_YIELD
    qid = LK.PL_open_query(gd, ld, nothing, flags, proc, a)
    log = String[]
    n = 0
    for _ in 1:60
        rc = Int(LK.PL_next_solution(gd, ld, qid))
        if rc == Int(LK.PL_S_YIELD_DEBUG)
            n += 1
            fid = LK.PL_open_foreign_frame(ld)
            what = n == at ? action : "continue"
            line = _yd_port(gd, ld)
            act = LK.PL_new_term_ref(ld)
            @assert LK.PL_put_atom(ld, act, LK.mk_sym(_YD, Symbol(what)))
            ok = LK.PL_set_trace_action(ld, act)
            push!(
                log, line * (what == "continue" ? "" : " <action>") * (ok ? "" : " refused")
            )
            LK.PL_close_foreign_frame(ld, fid)
            continue
        end
        if rc == Int(LK.PL_S_EXCEPTION)
            ex = LK.PL_exception(ld, qid)
            if LK.PL_is_functor(ld, ex, LK.mk_sym(_YD, :error), 2)
                formal = LK.PL_new_term_ref(ld)
                @assert LK.PL_get_arg(ld, 1, ex, formal)
                ex = formal
            end
            push!(log, "exception " * _yd_text(ld, ex))
            break
        end
        if rc == Int(LK.PL_S_FALSE)
            push!(log, "false")
            break
        end
        v = LK.PL_get_term_value(ld, a)
        @assert v !== nothing
        push!(log, (rc == Int(LK.PL_S_LAST) ? "last " : "true ") * string(v[2]))
        rc == Int(LK.PL_S_LAST) && break
    end
    LK.PL_close_query(ld, qid)
    return log
end

# (goal, the yield the action is given at (0: none), the action, swipl's log)
const _YD_CASES = [
    # S13LOOPT: the action of a resumed exception yield does not reach the next throw's first exception port
    (
        "t_go_two",
        0,
        "continue",
        [
            raw"exception(boo) throw/1",
            raw"exception(boo) t_e/0",
            raw"exception(bang) throw/1",
            raw"exception(bang) t_e2/0",
            raw"exception(bang) t_two/1",
            raw"exception bang"
        ]
    ),
    (
        "t_go",
        0,
        "continue",
        [
            raw"call t_top/1",
            raw"call t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"fail (>)/2",
            raw"redo(0) t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"exit (>)/2",
            raw"exit t_top/1",
            raw"exit t_go/1",
            raw"last 2"
        ]
    ),
    ("t_go", 1, "fail", [
        raw"call t_top/1 <action>",
        raw"false"
    ]),
    (
        "t_go",
        3,
        "fail",
        [
            raw"call t_top/1",
            raw"call t_p/1",
            raw"exit t_p/1 <action>",
            raw"fail t_top/1",
            raw"false"
        ]
    ),
    (
        "t_go",
        3,
        "retry",
        [
            raw"call t_top/1",
            raw"call t_p/1",
            raw"exit t_p/1 <action>",
            raw"call t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"fail (>)/2",
            raw"redo(0) t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"exit (>)/2",
            raw"exit t_top/1",
            raw"exit t_go/1",
            raw"last 2"
        ]
    ),
    (
        "t_go",
        2,
        "ignore",
        [
            raw"call t_top/1",
            raw"call t_p/1 <action>",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"exception(error(instantiation_error,context(system:(>)/2,_))) (>)/2",
            raw"exception(error(instantiation_error,context(system:(>)/2,_))) t_top/1",
            raw"exception instantiation_error"
        ]
    ),
    (
        "t_go",
        6,
        "ignore",
        [
            raw"call t_top/1",
            raw"call t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"fail (>)/2",
            raw"redo(0) t_p/1 <action>",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"exception(error(instantiation_error,context(system:(>)/2,_))) (>)/2",
            raw"exception(error(instantiation_error,context(system:(>)/2,_))) t_top/1",
            raw"exception instantiation_error"
        ]
    ),
    (
        "t_go",
        4,
        "ignore",
        [
            raw"call t_top/1",
            raw"call t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2 <action>",
            raw"exit (>)/2",
            raw"exit t_top/1",
            raw"exit t_go/1",
            raw"true 1",
            raw"redo(0) t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"exit (>)/2",
            raw"exit t_top/1",
            raw"exit t_go/1",
            raw"last 2"
        ]
    ),
    (
        "t_go",
        5,
        "fail",
        [
            raw"call t_top/1",
            raw"call t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"fail (>)/2 <action>",
            raw"redo(0) t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"exit (>)/2",
            raw"exit t_top/1",
            raw"exit t_go/1",
            raw"last 2"
        ]
    ),
    (
        "t_go",
        5,
        "retry",
        [
            raw"call t_top/1",
            raw"call t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"fail (>)/2 <action>",
            raw"call (>)/2",
            raw"fail (>)/2",
            raw"redo(0) t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"exit (>)/2",
            raw"exit t_top/1",
            raw"exit t_go/1",
            raw"last 2"
        ]
    ),
    (
        "t_go",
        6,
        "fail",
        [
            raw"call t_top/1",
            raw"call t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"fail (>)/2",
            raw"redo(0) t_p/1 <action>",
            raw"fail t_top/1",
            raw"false"
        ]
    ),
    (
        "t_go",
        6,
        "retry",
        [
            raw"call t_top/1",
            raw"call t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"fail (>)/2",
            raw"redo(0) t_p/1 <action>",
            raw"call t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"fail (>)/2",
            raw"redo(0) t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"exit (>)/2",
            raw"exit t_top/1",
            raw"exit t_go/1",
            raw"last 2"
        ]
    ),
    ("t_go", 1, "nodebug", [
        raw"call t_top/1 <action>",
        raw"last 2"
    ]),
    (
        "t_go",
        3,
        "nodebug",
        [
            raw"call t_top/1",
            raw"call t_p/1",
            raw"exit t_p/1 <action>",
            raw"true 2",
            raw"false"
        ]
    ),
    (
        "t_go",
        5,
        "nodebug",
        [
            raw"call t_top/1",
            raw"call t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"fail (>)/2 <action>",
            raw"true 2",
            raw"false"
        ]
    ),
    (
        "t_go",
        2,
        "abort",
        [
            raw"call t_top/1",
            raw"call t_p/1 <action>",
            raw"exception unwind(abort)"
        ]
    ),
    (
        "t_go",
        5,
        "abort",
        [
            raw"call t_top/1",
            raw"call t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"fail (>)/2 <action>",
            raw"exception unwind(abort)"
        ]
    ),
    (
        "t_go",
        6,
        "abort",
        [
            raw"call t_top/1",
            raw"call t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"fail (>)/2",
            raw"redo(0) t_p/1 <action>",
            raw"exception unwind(abort)"
        ]
    ),
    (
        "t_go_e",
        0,
        "continue",
        [
            raw"call t_catch/1",
            raw"call system:catch/3",
            raw"call t_e/0",
            raw"call throw/1",
            raw"exception(boo) throw/1",
            raw"exception(boo) t_e/0",
            raw"exit catch/3",
            raw"exit t_catch/1",
            raw"exit t_go_e/1",
            raw"last 7"
        ]
    ),
    (
        "t_go_e",
        3,
        "retry",
        [
            raw"call t_catch/1",
            raw"call system:catch/3",
            raw"call t_e/0 <action>",
            raw"call catch/3",
            raw"call t_e/0",
            raw"call throw/1",
            raw"exception(boo) throw/1",
            raw"exception(boo) t_e/0",
            raw"exit catch/3",
            raw"exit t_catch/1",
            raw"exit t_go_e/1",
            raw"last 7"
        ]
    ),
    (
        "t_go_e",
        3,
        "fail",
        [
            raw"call t_catch/1",
            raw"call system:catch/3",
            raw"call t_e/0 <action>",
            raw"fail t_catch/1",
            raw"false"
        ]
    ),
    (
        "t_go_e",
        3,
        "nodebug",
        [
            raw"call t_catch/1",
            raw"call system:catch/3",
            raw"call t_e/0 <action>",
            raw"true 7",
            raw"false"
        ]
    ),
    (
        "t_go_u",
        0,
        "continue",
        [
            raw"call t_top/1",
            raw"unify t_top/1",
            raw"call t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"fail (>)/2",
            raw"redo(0) t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"exit (>)/2",
            raw"exit t_top/1",
            raw"exit t_go_u/1",
            raw"last 2"
        ]
    ),
    (
        "t_go_u",
        3,
        "fail",
        [
            raw"call t_top/1",
            raw"unify t_top/1",
            raw"call t_p/1 <action>",
            raw"fail t_top/1",
            raw"false"
        ]
    ),
    (
        "t_go_x",
        0,
        "continue",
        [
            raw"call t_e/0",
            raw"call throw/1",
            raw"exception(boo) throw/1",
            raw"exception(boo) t_e/0",
            raw"exception boo"
        ]
    ),
    (
        "t_go_x",
        3,
        "retry",
        [
            raw"call t_e/0",
            raw"call throw/1",
            raw"exception(boo) throw/1 <action>",
            raw"call throw/1",
            raw"exception(boo) throw/1",
            raw"exception(boo) t_e/0",
            raw"exception boo"
        ]
    ),
    (
        "t_go_x",
        3,
        "fail",
        [
            raw"call t_e/0",
            raw"call throw/1",
            raw"exception(boo) throw/1 <action>",
            raw"exception(boo) t_e/0",
            raw"exception boo"
        ]
    ),
    (
        "t_go_x",
        3,
        "abort",
        [
            raw"call t_e/0",
            raw"call throw/1",
            raw"exception(boo) throw/1 <action>",
            raw"exception boo"
        ]
    ),
    (
        "t_go",
        1,
        "bogus",
        [
            raw"call t_top/1 <action>",
            raw"call t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"fail (>)/2",
            raw"redo(0) t_p/1",
            raw"exit t_p/1",
            raw"call (>)/2",
            raw"exit (>)/2",
            raw"exit t_top/1",
            raw"exit t_go/1",
            raw"last 2"
        ]
    ),
    # S13YLD-8: a redo port with a further clause behind it
    (
        "t_go_three",
        0,
        "continue",
        [
            raw"call t_three/1",
            raw"call t_q/1",
            raw"exit t_q/1",
            raw"call (>)/2",
            raw"fail (>)/2",
            raw"redo(0) t_q/1",
            raw"exit t_q/1",
            raw"call (>)/2",
            raw"fail (>)/2",
            raw"redo(0) t_q/1",
            raw"exit t_q/1",
            raw"call (>)/2",
            raw"exit (>)/2",
            raw"exit t_three/1",
            raw"exit t_go_three/1",
            raw"last 3"
        ]
    )
]

@testset "the debugger's yield: the ports and the actions, scenario by scenario, as swipl's" begin
    @test length(_YD_CASES) == 30
    for (goal, at, action, want) in _YD_CASES
        @testset "$goal: $action at yield $at" begin
            @test _yd_log(goal, at, action) == want
        end
    end
end
