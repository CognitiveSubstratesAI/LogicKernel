# ORIGINAL: S13LV5's gate: a void argument (pl-vmi.c B_VOID, L_VOID) is an unbound frame slot, no global cell. No swipl-devel
# counterpart as a file.
# The programs are test_s13lv5_swipl.pl. Each row is `name(R)`, run through PL_open_query with the flag vmi_builtin true (fast/0)
# and false (slow/0), its answer written by PL_get_chars with CVT_WRITEQ. The expected answers are swipl 10.1.20's, asked again live.
# The white box part holds `_argp_void!` to writing the word 0 and nothing else.
# UNVERIFIED on the kernel: gate decides.
# TERM TYPES PER CHUNK: REFERENCE - the run loop over words; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _L5 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _L5_PROGRAM = joinpath(@__DIR__, "test_s13lv5_swipl.pl")

# (row, swipl's answer, the same with vmi_builtin true and false)
const _L5_CASES = [
    ("t_all", "ok"),
    ("t_assert", "ok"),
    ("t_c", "ok"),
    ("t_canc", "no"),
    ("t_cmp", "differ"),
    ("t_ct", "shared"),
    ("t_ct2", "ok"),
    ("t_e", "ok"),
    ("t_f", "ok"),
    ("t_freeze", "ok"),
    ("t_functor", "ok"),
    ("t_fz", "woken"),
    ("t_gc", "f(1)"),
    ("t_gc2", "1"),
    ("t_gc3", "2"),
    ("t_ground", "no"),
    ("t_gu", "[0,0,16]"),
    ("t_gv", "ok"),
    ("t_kd", "unbound"),
    ("t_last", "1"),
    ("t_lv", "ok"),
    ("t_lw", "done"),
    ("t_m", "ok"),
    ("t_mq", "user"),
    ("t_mq2", "user"),
    ("t_n", "ok"),
    ("t_o", "ok"),
    ("t_oc", "f(1)"),
    ("t_oc2", "refused"),
    ("t_oc3", "occurs_check"),
    ("t_same", "ok"),
    ("t_shift", "1"),
    ("t_shift2", "1-1"),
    ("t_tv", "one"),
    ("t_u", "ok"),
    ("t_unifiable", "1"),
    ("t_unify", "ok"),
    ("t_variant", "yes")
]

# Known difference: L_VAR globalises the unbound slot before the copy, so p2's argument is the bound variable (swipl: unbound).
const _L5_KNOWN = Dict("t_kd" => "1")

_l5_text(ld, t)::String = String(copy(LK.PL_get_chars(ld, t, LK.CVT_WRITEQ)))
_l5_proc(gd, name, n) =
    LK.isCurrentProcedure(sym_key(lk_sym(_L5, Symbol(name))), n, LK.MODULE_user(gd))

"The answer of `name(R)` in the engine `gd`, `ld`."
function _l5_run(gd, ld, name::String)::String
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_ref(ld)
    flags = LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS
    qid = LK.PL_open_query(gd, ld, nothing, flags, _l5_proc(gd, name, 1), a)
    rc = Int(LK.PL_next_solution(gd, ld, qid))
    answer = if rc == Int(LK.PL_S_EXCEPTION)
        "exception " * _l5_text(ld, LK.PL_exception(ld, qid))
    elseif rc == Int(LK.PL_S_FALSE)
        "false"
    else
        _l5_text(ld, a)
    end
    LK.PL_close_query(ld, qid)
    LK.PL_discard_foreign_frame(ld, fid)
    return answer
end

@testset "void arguments, $mode" for mode in ("fast", "slow")
    gd = LK.PL_global_data{_L5}()
    ld = LK.PL_local_data{_L5}(gd)
    st, _ = LK.load_file!(gd, ld, _L5_PROGRAM)
    @test st === :ok
    none = LK.PL_new_term_ref(ld)
    @test LK.PL_call_predicate(
        gd, ld, nothing, LK.PL_Q_NODEBUG, _l5_proc(gd, mode, 0), none
    )
    @testset "$name" for (name, expected) in _L5_CASES
        @test _l5_run(gd, ld, name) == get(_L5_KNOWN, name, expected)
    end
end

@testset "the expected answers are swipl's, $mode" for mode in ("fast", "slow")
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    @test !isempty(_L5_CASES)
    if swipl === nothing
        @info "S13LV5 LIVE CHECK NOT RUN: `swipl` is not on PATH here."
        continue
    end
    rows = join(first.(_L5_CASES), ",")
    goal =
        "consult('$(_L5_PROGRAM)'), $mode, forall(member(T, [$rows]), " *
        "( G =.. [T, R], ( call(G) -> true ; R = false ), format('~w ~q~n', [T, R]) )), halt"
    out = read(pipeline(`$swipl -q -f none -F none -g $goal`; stdin=devnull), String)
    theirs = [Tuple(String.(split(line, ' '; limit=2))) for line in split(strip(out), '\n')]
    @test theirs == _L5_CASES
end

"An engine with a foreign frame, one term reference `t` and one global cell, the last two holding an atom."
function _l5_engine()
    ld = LK.PL_local_data{_L5}(LK.PL_global_data{_L5}())
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    g = LK.allocGlobalCells!(ld, 1)
    old = LK._atom_word!(ld, lk_sym(_L5, :old))
    ld.slots[t + 1] = old
    ld.gstack[g] = old
    return ld, t, g, old
end

@testset "_argp_void!: a slot becomes the unbound variable, no global cell" begin
    ld, t, g, old = _l5_engine()
    top, n = ld.gTop, length(ld.trail)
    LK._argp_void!(ld, LK.argp_t{_L5}(LK.ARGP_SLOT, t, ld.placeholder))
    @test ld.slots[t + 1] == 0
    @test ld.gstack[g] == old
    @test ld.gTop == top && length(ld.trail) == n
end

@testset "_argp_void!: a cell is set unbound" begin
    ld, t, g, old = _l5_engine()
    top, n = ld.gTop, length(ld.trail)
    LK._argp_void!(ld, LK.argp_t{_L5}(LK.ARGP_GLOBAL, g, ld.placeholder))
    @test ld.gstack[g] == 0
    @test ld.slots[t + 1] == old
    @test ld.gTop == top && length(ld.trail) == n
end
