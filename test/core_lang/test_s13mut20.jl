# ORIGINAL: white-box rows for mutants of S13LV2, S13LOOP, S13LOOP2 and SFILT2 (tools/mutants): no swipl-devel counterpart.
# test/core_lang/test_s13mut20.jl: no database is booted. The body unifications of pl-vmi.c with `LD->slow_unify` set, on frame slots that are
# unbound LOCAL variables. set_prolog_flag(vmi_builtin, false), which test_s13lv2_wb.jl uses, does not set that field, here or upstream: only
# updateAlerted does (pl-wam.c:216-220), which set_prolog_flag(occurs_check, _) and tracing call.
# Expected values: swipl 10.1.20 for the answers; the C at 18168e629eab for the cells.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — the run loop over words; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _M20 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# `nop` first, so that nothing moves into the head; two solutions of `alt` keep the frame of a k_* clause after its exit.
const _M20_PROGRAM = """
nop.
alt.
alt.
t_var(X, O) :- nop, X = f(Z), Z = 1, O = X.
t_fv(X, O) :- nop, Y = X, Y = 1, O = X.
t_vf(X, O) :- nop, X = Y, Y = 1, O = X.
t_vv(X, Y, O) :- nop, X = Y, X = 1, O = Y.
t_vv2(X, Y, O) :- nop, X = Y, Y = 1, O = X.
t_vc(X, O) :- nop, X = a, O = X.
k_var(X) :- nop, X = f(_), alt, nop.
k_fv(X) :- nop, Y = X, alt, nop(Y).
k_vv(X, Y) :- nop, X = Y, alt, nop.
k_vc(X) :- nop, X = a, alt, nop.
nop(_).
"""

_m20_atom(name) = lk_sym(_M20, Symbol(name))

"Call `goal`, no arguments, in module `user`: the text true, false or exception, or ended for an exception of the kernel itself."
function _m20_call(gd, ld, goal::String)::String
    flags = LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS
    proc = LK.isCurrentProcedure(sym_key(_m20_atom(goal)), 0, LK.MODULE_user(gd))
    try
        qid = LK.PL_open_query(gd, ld, nothing, flags, proc, LK.PL_new_term_ref(ld))
        rc = Int(LK.PL_next_solution(gd, ld, qid))
        LK.PL_close_query(ld, qid)
        rc == Int(LK.PL_S_EXCEPTION) && return "exception"
        return rc == Int(LK.PL_S_FALSE) ? "false" : "true"
    catch
        return "ended"
    end
end

"Add `name :- body` to `user`, compiled here: no file is loaded."
function _m20_clause!(gd, ld, name::String, body)
    proc = LK.lookupProcedure(_m20_atom(name), 0, LK.MODULE_user(gd))
    clause = LK.compileClause(
        gd, ld, _m20_atom(name), body, proc, LK.MODULE_user(gd)
    )
    @assert LK.assertProcedure!(gd, ld, proc, clause, LK.CL_END) !== nothing
    return nothing
end

# pl-vmi.c S_VIRGIN (:3327-3341): an undefined predicate that a super module defines is linked to that definition, then
# `VMH_GOTO(depart_or_retry_continue)` runs it. A supervisor that goes on instead meets the I_EXIT after S_VIRGIN: the call succeeds and nothing ran, also
# each such call of a boot or of a load, so there is neither here. swipl 10.1.20: t_imp fails, t_imp2 succeeds.
@testset "a call through an import runs the predicate (S13LOOP-2)" begin
    gd = LK.setupProlog(_M20)
    ld = LK.PL_local_data{_M20}(gd)
    LK.PL_open_foreign_frame(ld)
    imported(name) = mk_expr(
        _M20, _M20[_m20_atom(":"), _m20_atom("s13m20m"), _m20_atom(name)]
    )
    _m20_clause!(gd, ld, "s13m20_none", _m20_atom("fail"))
    _m20_clause!(gd, ld, "s13m20_one", nothing)
    _m20_clause!(gd, ld, "t_imp", imported("s13m20_none"))
    _m20_clause!(gd, ld, "t_imp2", imported("s13m20_one"))
    @test _m20_call(gd, ld, "t_imp") == "false"
    @test _m20_call(gd, ld, "t_imp2") == "true"
end

"An engine without a boot with the clauses of `program` in `user`."
function _m20_load(program::String)
    gd = LK.PL_global_data{_M20}()
    ld = LK.PL_local_data{_M20}(gd)
    file = joinpath(mktempdir(), "s13mut20.pl")
    write(file, program)
    st, _ = LK.load_file!(gd, ld, file)
    @assert st === :ok
    return gd, ld
end

"Call `name` with `nvoid` unbound frame slots, then `nout` fresh variables, `slow_unify` set to `slow`: `(ld, qid, base, out)`, the query open after its first solution."
function _m20_solve(name::String, nvoid::Int, nout::Int, slow::Bool)
    gd, ld = _m20_load(_M20_PROGRAM)
    if slow
        LK.clearPrologFlagMask!(ld, LK.PLFLAG_VMI_BUILTIN)
        LK.updateAlerted(ld)
    end
    @test ld.slow_unify == slow
    args = LK.PL_new_term_refs(ld, nvoid + nout)
    proc = LK.isCurrentProcedure(
        sym_key(_m20_atom(name)), nvoid + nout, LK.MODULE_user(gd)
    )
    flags = LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS
    qid = LK.PL_open_query(gd, ld, nothing, flags, proc, args)
    base = ld.frames[ld.environment_frame].base
    for i in 0:(nvoid - 1)
        ld.slots[LK.argFrameP(base, i) + 1] = LK.word(0)   # setVar(argFrame(fr, i)), as B_VOID upstream
    end
    rc = Int(LK.PL_next_solution(gd, ld, qid))
    @test rc == Int(nout == 0 ? LK.PL_S_TRUE : LK.PL_S_LAST)
    return ld, qid, base, args + nvoid
end

"The text of the answer, the last argument of `name`."
function _m20_answer(name::String, nvoid::Int, slow::Bool)::String
    ld, qid, _, out = _m20_solve(name, nvoid, 1, slow)
    text = String(copy(LK.PL_get_chars(ld, out, LK.CVT_WRITEQ)))
    LK.PL_close_query(ld, qid)
    return text
end

"The global cell that argument `i` of the frame at `base` refers to, 0 when the slot is not a reference to one."
function _m20_cell(ld, base, i::Int)::Int
    w = ld.slots[LK.argFrameP(base, i) + 1]
    return LK.isRef(w) && LK.storage(w) != LK.STG_LOCAL ? Int(LK.unRef(w)) : 0
end

# (row, predicate, its void arguments, swipl's answer: the same with occurs_check false and true)
const _M20_CASES = [
    ("S13LV2-U1", "t_var", 1, "f(1)"),
    ("S13LV2-U2", "t_fv", 1, "1"),
    ("S13LV2-U2", "t_vf", 1, "1"),
    ("S13LV2-U3", "t_vv", 2, "1"),
    ("S13LV2-U4", "t_vv2", 2, "1"),
    ("S13LV2-U5", "t_vc", 1, "a")
]

@testset "an unbound slot is unified: $name, slow $slow ($row)" for slow in (false, true),
    (row, name, nvoid, expected) in _M20_CASES

    @test _m20_answer(name, nvoid, slow) == expected
end

# pl-vmi.c globaliseVar: `Word __v = gTop++; setVar(*__v); Trail(p, makeRefG(__v))`, then `*ARGP++ = *k`: the slot and the argument of =/2 refer to one
# global cell, and =/2 binds that cell, not the slot.
@testset "slow B_UNIFY_VAR: the slot refers to the cell that got the compound (S13LV2-U1)" begin
    ld, qid, base, _ = _m20_solve("k_var", 1, 0, true)
    x = _m20_cell(ld, base, 0)
    @test x != 0 && LK._is_gcompound(ld.gstack[x])
    LK.PL_close_query(ld, qid)
end

# pl-vmi.c B_UNIFY_FV: globaliseVar(v), then globaliseFirstVar(f): the first variable's cell is the newer one and refers to the other
# (pl-prims.c unify_simple_ptrs, "always point downwards").
@testset "slow B_UNIFY_FV: the slot refers to a global cell that stays unbound (S13LV2-U2)" begin
    ld, qid, base, _ = _m20_solve("k_fv", 1, 0, true)
    x = _m20_cell(ld, base, 0)
    y = _m20_cell(ld, base, 1)
    @test x != 0 && LK.isVar(ld.gstack[x])
    @test y > x && ld.gstack[y] == LK.makeRefG(x)
    LK.PL_close_query(ld, qid)
end

# pl-vmi.c B_UNIFY_VV: globaliseVar(v1), globaliseVar(v2): the second cell is the newer one
@testset "slow B_UNIFY_VV: both slots refer to global cells, the second cell to the first (S13LV2-U3, -U4)" begin
    ld, qid, base, _ = _m20_solve("k_vv", 2, 0, true)
    x = _m20_cell(ld, base, 0)
    y = _m20_cell(ld, base, 1)
    @test x != 0 && LK.isVar(ld.gstack[x])
    @test y > x && ld.gstack[y] == LK.makeRefG(x)
    LK.PL_close_query(ld, qid)
end

@testset "slow B_UNIFY_VC: the slot refers to the cell that got the constant (S13LV2-U5)" begin
    ld, qid, base, _ = _m20_solve("k_vc", 1, 0, true)
    x = _m20_cell(ld, base, 0)
    @test x != 0 && ld.gstack[x] == LK._atom_word!(ld, _m20_atom("a"))
    LK.PL_close_query(ld, qid)
end

# pl-vmi.c I_RESET (:5768-5798): '$tbl_reset'/6 on call_continuation(List) with an element call(Goal), the goal of a reset/3 or catch/3 inside the
# suspended goal: push_continuation_list gives NULL and no exception, and call_continuation/1 is called on the list. The clauses are boot/init.pl's.
# swipl 10.1.20, '$tbl_reset'(call_continuation([call(G)]), b, _, x, _, _): fails for a G that fails, after running it.
@testset "a tabled goal resumed with call(Goal) calls it (S13LOOP2-5)" begin
    gd, ld = _m20_load(raw"""
:- dynamic(s13m20_seen/0).
s13m20_tbl_reset(_Goal, _Ball, _Cont, _WorkList, _Skeleton, _Delays) :- '$reset'.
s13m20_cc([TB|_]) :- '$call_continuation'(TB).
s13m20_goal :- assertz(s13m20_seen), fail.
t_res :- s13m20_tbl_reset(call_continuation([call(s13m20_goal)]), b, _, x, _, _).
""")
    proc(name, n) =
        LK.isCurrentProcedure(sym_key(_m20_atom(name)), n, LK.MODULE_user(gd))
    gd.procedures_dtbl_reset6 = proc("s13m20_tbl_reset", 6)
    gd.procedures_call_continuation1 = proc("s13m20_cc", 1)
    @test _m20_call(gd, ld, "t_res") == "false"
    @test _m20_call(gd, ld, "s13m20_seen") == "true"
end

# pl-stream.c Sset_exception (:1873-1911): with `ex == 0` the record is dropped and SIO_FERR and SIO_WARN are cleared. PL_record of the reference 0 is a
# misuse of the API, which ends the process when `validate_api` is set: here that end is recorded and raises, and is an answer (-2).
@testset "Sset_exception(s, 0) drops the recorded exception (SFILT2-X11)" begin
    gd = LK.setupProlog(_M20)
    ld = LK.PL_local_data{_M20}(gd)
    gd.halt_exit = false
    LK.PL_open_foreign_frame(ld)
    ex = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, ex + 1, _m20_atom("s13m20_ball"), LK.PutVarMap())
    s = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0), "w")
    @test LK.Sset_exception(ld, s, ex) == 0
    @test s.exception !== nothing && (s.flags & LK.SIO_FERR) != 0
    rc = try
        LK.Sset_exception(ld, s, 0)
    catch
        -2
    end
    @test rc == 0
    @test s.exception === nothing
    @test (s.flags & (LK.SIO_FERR | LK.SIO_WARN)) == 0
end
