# ORIGINAL: S13LV2's gate: the VM's readers of a frame slot that is an unbound LOCAL variable (pl-vmi.c bvar_globalise, B_UNIFY_*,
# B_EQ_*, B_NEQ_*, B_ARG_*, debug_pred1, L_VAR; pl-wam.c m_qualify_argument, unify_gl, grow_trail_ptr). No swipl-devel counterpart
# as a file.
# WHITE BOX: the word 0 is written by hand into the arguments of the query's frame,
# after PL_open_query and before the first PL_next_solution. That is the frame swipl has when the clause is called with voids, so the
# answers are swipl 10.1.20's: `d(O) :- <name>(_, O)` over test_s13lv2_wb.pl, with the flag vmi_builtin true and false.
# UNVERIFIED on the kernel: gate decides.
# TERM TYPES PER CHUNK: REFERENCE - the run loop over words; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _L2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _L2_PROGRAM = joinpath(@__DIR__, "test_s13lv2_wb.pl")

_l2_text(ld, t)::String = String(copy(LK.PL_get_chars(ld, t, LK.CVT_WRITEQ)))
_l2_proc(gd, name, n) =
    LK.isCurrentProcedure(sym_key(lk_sym(_L2, Symbol(name))), n, LK.MODULE_user(gd))

"The answer of `name(_, …, O)` with its `nvoid` first arguments unbound frame slots, after calling `mode/0`."
function _l2_run(mode::String, name::String, nvoid::Int)::String
    gd = LK.PL_global_data{_L2}()
    ld = LK.PL_local_data{_L2}(gd)
    st, _ = LK.load_file!(gd, ld, _L2_PROGRAM)
    @assert st === :ok
    none = LK.PL_new_term_ref(ld)
    @assert LK.PL_call_predicate(
        gd, ld, nothing, LK.PL_Q_NODEBUG, _l2_proc(gd, mode, 0), none
    )
    a = LK.PL_new_term_refs(ld, nvoid + 1)
    flags = LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS
    qid = LK.PL_open_query(gd, ld, nothing, flags, _l2_proc(gd, name, nvoid + 1), a)
    base = ld.frames[ld.environment_frame].base
    for i in 0:(nvoid - 1)
        ld.slots[LK.argFrameP(base, i) + 1] = LK.word(0)      # setVar(argFrame(fr, i)), as B_VOID upstream
    end
    rc = Int(LK.PL_next_solution(gd, ld, qid))
    answer = if rc == Int(LK.PL_S_EXCEPTION)
        ex = LK.PL_exception(ld, qid)
        formal = LK.PL_new_term_ref(ld)
        @assert LK.PL_get_arg(ld, 1, ex, formal)
        "exception " * _l2_text(ld, formal)
    elseif rc == Int(LK.PL_S_FALSE)
        "false"
    else
        _l2_text(ld, a + nvoid)
    end
    LK.PL_close_query(ld, qid)
    return answer
end

# (predicate, its void arguments, swipl's answer, the same with vmi_builtin true and false)
const _L2_CASES = [
    ("b_var", 1, "1"),                                  # B_VAR0
    ("u_vc", 1, "a"),                                   # B_UNIFY_VC
    ("u_vv", 2, "1"),                                   # B_UNIFY_VV, two local variables
    ("u_vv2", 2, "1"),
    ("u_fv", 1, "1"),                                   # B_UNIFY_FV
    ("u_var", 1, "f(1)"),                               # B_UNIFY_VAR
    ("eq_vv", 2, "later"),                              # B_EQ_VV
    ("neq_vv", 2, "differ"),                            # B_NEQ_VV
    ("eq_vc", 1, "later"),                              # B_EQ_VC
    ("neq_vc", 1, "differ"),                            # B_NEQ_VC
    ("a_cf", 1, "exception instantiation_error"),       # B_ARG_CF
    ("a_vf", 1, "1-a"),                                 # B_ARG_VF, the index unbound
    ("a_vf2", 1, "exception instantiation_error"),      # B_ARG_VF, the compound unbound
    ("p_var", 1, "yes"),                                # I_VAR, debug_pred1
    ("p_nonvar", 1, "no"),
    ("und", 1, "2"),                                    # the slot's binding undone
    ("und2", 1, "3"),
    ("h_f", 1, "1"),                                    # H_FUNCTOR
    ("h_l", 1, "1"),                                    # H_LIST
    ("h_ff", 1, "1"),                                   # H_LIST_FF
    ("h_c", 1, "yes"),                                  # H_ATOM
    ("h_i", 1, "yes"),                                  # H_SMALLINT
    ("h_alt", 1, "nil"),                                # clause indexing on the unbound slot
    ("h_same", 2, "1"),                                 # H_VAR, two local variables
    ("mq", 1, "user:1")                                 # S_MQUAL
]

@testset "unbound slots read by the VM: $name, $mode" for mode in ("fast", "slow"),
    (name, nvoid, expected) in _L2_CASES

    @test _l2_run(mode, name, nvoid) == expected
end

@testset "L_VAR: a slot that is the variable is copied, the two stay apart, $mode" for mode in
                                                                                       (
    "fast", "slow"
)
    # swipl's answer for the same call with two void arguments: O is unbound, written `_<n>`
    @test startswith(_l2_run(mode, "l_var", 2), "_")
end

"An engine with a foreign frame, `n` unbound slots `t + 1` to `t + n` and one global cell, unbound."
function _l2_engine(n::Int)
    ld = LK.PL_local_data{_L2}(LK.PL_global_data{_L2}())
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, n)
    for k in 1:n
        ld.slots[t + k] = LK.word(0)
    end
    return ld, t, LK.allocGlobalCells!(ld, 1)
end

@testset "unify_gl: an unbound local variable is bound to the new cell, trailed" begin
    ld, t, g = _l2_engine(1)
    m = LK.Mark(ld)
    ld.gstack[g] = LK._atom_word!(ld, lk_sym(_L2, :old))
    top = ld.gTop
    LK.unify_gl(ld, g, t, false)
    @test ld.gstack[g] == 0 && ld.slots[t + 1] == LK.makeRefG(g)
    @test ld.gTop == top                                       # no cell of its own
    @test length(ld.trail) == m.trailtop + 1
    @test LK._trail_stack(ld.trail[end]) == LK.TRAIL_LOCAL &&
        LK._trail_pos(ld.trail[end]) == t + 1
    LK.Undo!(ld, m)
    @test ld.slots[t + 1] == 0
end

@testset "protect_var, then unify_gl: one variable" begin
    ld, t, g = _l2_engine(1)
    LK.unify_gl(ld, g, t, true)
    @test LK._deref_loc(ld, g) == LK._deref_loc(ld, -(t + 1))
    @test LK._deref_loc(ld, g)[1] == LK.DU_CELL && LK._deref_loc(ld, g)[3] > 0
end

@testset "grow_trail_ptr: a cell and a slot by their stack" begin
    ld, t, g = _l2_engine(1)
    n = length(ld.trail)
    @test LK.grow_trail_ptr(ld, g) && LK.grow_trail_ptr(ld, -(t + 1))
    @test [(LK._trail_stack(e), LK._trail_pos(e)) for e in ld.trail[(n + 1):end]] ==
        [(LK.TRAIL_GLOBAL, g), (LK.TRAIL_LOCAL, t + 1)]
end
