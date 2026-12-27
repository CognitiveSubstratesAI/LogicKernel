# ORIGINAL: S13LV6's gate: a first variable (pl-vmi.c C_VAR, C_VAR_N, B_UNIFY_FIRSTVAR, T_TRIE_GEN2/3) is an unbound frame slot, no
# global cell, and pl-wam.c's protect_var names a slot. No swipl-devel counterpart as a file.
# The programs are test_s13lv6_swipl.pl, run as test_s13lv5_swipl.jl runs its own: fast/0 and slow/0, the expected answers swipl's,
# asked again live. The white box part holds the local reference to `_deref_loc`, `unify_gl` and a collection.
# UNVERIFIED on the kernel: gate decides.
# TERM TYPES PER CHUNK: REFERENCE - the run loop over words; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _L6 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _L6_PROGRAM = joinpath(@__DIR__, "test_s13lv6_swipl.pl")

# (row, swipl's answer, the same with vmi_builtin true and false)
const _L6_CASES = [
    ("t_cn1", "b(1,2,3)"),
    ("t_cn2", "v(x,y,z)"),
    ("t_cn3", "[7,7,7]"),
    ("t_cv1", "a"),
    ("t_cv2", "unbound"),
    ("t_cv3", "f(2)"),
    ("t_cv4", "[1,2]"),
    ("t_cv5", "undone"),
    ("t_cv6", "s"),
    ("t_cv7", "g(4,4)"),
    ("t_dt", "determinism_error(dt/1,det,nondet,property)"),
    ("t_gc1", "f(a)"),
    ("t_gc2", "undone"),
    ("t_gu", "[0,0]"),
    ("t_tb", "2"),
    ("t_tr1", "[1]"),
    ("t_tr2", "[1-1]"),
    ("t_tr3", "[1-2]"),
    ("t_tr4", "2"),
    ("t_tr5", "no"),
    ("t_tr6", "[k-v1]"),
    ("t_tr7", "[f(1,g(1,2),2)]"),
    ("t_uf1", "f(1,1)"),
    ("t_uf2", "[1,2]"),
    ("t_uf3", "undone"),
    ("t_uf4", "p(2,q)"),
    ("t_uf5", "[\"str\",1.5,12345678901234567890]"),
    ("t_uf6", "f(g(h(1)))")
]

_l6_text(ld, t)::String = String(copy(LK.PL_get_chars(ld, t, LK.CVT_WRITEQ)))
_l6_proc(gd, name, n) =
    LK.isCurrentProcedure(sym_key(lk_sym(_L6, Symbol(name))), n, LK.MODULE_user(gd))

"The answer of `name(R)` in the engine `gd`, `ld`."
function _l6_run(gd, ld, name::String)::String
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_ref(ld)
    flags = LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS
    qid = LK.PL_open_query(gd, ld, nothing, flags, _l6_proc(gd, name, 1), a)
    rc = Int(LK.PL_next_solution(gd, ld, qid))
    answer = if rc == Int(LK.PL_S_EXCEPTION)
        "exception " * _l6_text(ld, LK.PL_exception(ld, qid))
    elseif rc == Int(LK.PL_S_FALSE)
        "false"
    else
        _l6_text(ld, a)
    end
    LK.PL_close_query(ld, qid)
    LK.PL_discard_foreign_frame(ld, fid)
    return answer
end

@testset "unbound first variables, $mode" for mode in ("fast", "slow")
    gd = LK.PL_global_data{_L6}()
    ld = LK.PL_local_data{_L6}(gd)
    st, _ = LK.load_file!(gd, ld, _L6_PROGRAM)
    @test st === :ok
    none = LK.PL_new_term_ref(ld)
    @test LK.PL_call_predicate(
        gd, ld, nothing, LK.PL_Q_NODEBUG, _l6_proc(gd, mode, 0), none
    )
    @testset "$name" for (name, expected) in _L6_CASES
        @test _l6_run(gd, ld, name) == expected
    end
end

@testset "the expected answers are swipl's, $mode" for mode in ("fast", "slow")
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    @test !isempty(_L6_CASES)
    if swipl === nothing
        @info "S13LV6 LIVE CHECK NOT RUN: `swipl` is not on PATH here."
        continue
    end
    rows = join(first.(_L6_CASES), ",")
    goal =
        "consult('$(_L6_PROGRAM)'), $mode, forall(member(T, [$rows]), " *
        "( G =.. [T, R], ( call(G) -> true ; R = false ), format('~w ~q~n', [T, R]) )), halt"
    out = read(pipeline(`$swipl -q -f none -F none -g $goal`; stdin=devnull), String)
    theirs = [Tuple(String.(split(line, ' '; limit=2))) for line in split(strip(out), '\n')]
    @test theirs == _L6_CASES
end

"An engine with a foreign frame and two term references, the first an unbound slot."
function _l6_engine()
    ld = LK.PL_local_data{_L6}(LK.PL_global_data{_L6}())
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, 2)
    ld.slots[t + 1] = LK.word(0)
    return ld, t
end

@testset "_deref_loc: a reference to a slot is followed, twice too" begin
    ld, t = _l6_engine()
    ld.slots[t + 2] = LK.makeRefLok(t + 1)
    @test LK._deref_loc(ld, -(t + 2)) == (LK.DU_CELL, LK.word(0), -(t + 1))
    u = LK.PL_new_term_ref(ld)
    ld.slots[u + 1] = LK.makeRefLok(t + 2)
    @test LK._deref_loc(ld, -(u + 1)) == (LK.DU_CELL, LK.word(0), -(t + 1))
    g = LK.allocGlobalCells!(ld, 1)
    ld.gstack[g] = LK.word(0)
    ld.slots[t + 1] = LK.makeRefG(g)
    @test LK._deref_loc(ld, -(u + 1)) == (LK.DU_CELL, LK.word(0), g)
    ld.slots[t + 1] = LK._atom_word!(ld, lk_sym(_L6, :old))
    @test LK._deref_loc(ld, -(u + 1))[2] == ld.slots[t + 1]
end

@testset "unify_gl with protect_var: the slot is bound to the new cell, trailed" begin
    ld, t = _l6_engine()
    g = LK.allocGlobalCells!(ld, 1)
    top, n, l = ld.gTop, length(ld.trail), ld.lTop
    LK.unify_gl(ld, g, t, true)
    @test ld.gTop == top                            # no cell for the variable
    @test ld.gstack[g] == 0 && ld.slots[t + 1] == LK.makeRefG(g)
    @test ld.slots[l + 1] == LK.makeRefLok(t + 1)
    @test length(ld.trail) == n + 1
    @test (LK._trail_stack(ld.trail[end]), LK._trail_pos(ld.trail[end])) ==
        (LK.TRAIL_LOCAL, t + 1)
end

@testset "mark_local_variable: a slot named by a local reference is marked with it" begin
    ld, t = _l6_engine()
    ld.slots[t + 2] = LK.makeRefLok(t + 1)
    LK.mark_local_variable(ld, LK.gc_mark_counts(), -(t + 2))
    @test LK.is_marked(ld.slots[t + 1]) && LK.is_marked(ld.slots[t + 2])
end

@testset "_argp_fresh_var!: a slot is an internal error" begin
    ld, t = _l6_engine()
    a = LK.argp_t{_L6}(LK.ARGP_SLOT, t, ld.placeholder)
    @test_throws ErrorException LK._argp_fresh_var!(ld, a, t + 2)
    @test ld.slots[t + 1] == 0
end
