# ORIGINAL: rows of the unbound local variable steps (LV3 to LV6) that no other test file checks: a variable in a slot held
# over a deeper frame, a choice point, setarg/3, b_setval/2, findall/3, a thrown ball and the record database. No swipl-devel
# counterpart as a file.
# The programs are test_s13lvt_swipl.pl. Each row is `name(R)`, run through PL_open_query with the flag vmi_builtin true (fast/0)
# and false (slow/0), its answer written by PL_get_chars with CVT_WRITEQ. The expected answers are swipl 10.1.20's, asked again live.
# UNVERIFIED on the kernel: gate decides.
# TERM TYPES PER CHUNK: REFERENCE - the run loop over words; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LVT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _LVT_PROGRAM = joinpath(@__DIR__, "test_s13lvt_swipl.pl")

# (row, swipl's answer, the same with vmi_builtin true and false)
# the number beside a row is the mutant of tools/mutants/S13LVT.py that breaks it
const _LVT_CASES = [
    ("t_vg", "[f(1)-1,f(2)-2]"),    # 1
    ("t_dp", "a-b"),                # 2
    ("t_uv", "1-2"),                # 3
    ("t_gz", "f(a,b)-1"),           # 4
    ("t_sa", "b-f(b)"),             # 5
    ("t_bs", "f(7)"),               # 6
    ("t_fa", "[1,2]"),              # 6
    ("t_th", "ok"),                 # 6
    ("t_rc", "ok")                  # 6
]

_lvt_text(ld, t)::String = String(copy(LK.PL_get_chars(ld, t, LK.CVT_WRITEQ)))
_lvt_proc(gd, name, n) =
    LK.isCurrentProcedure(sym_key(lk_sym(_LVT, Symbol(name))), n, LK.MODULE_user(gd))

"The answer of `name(R)` in the engine `gd`, `ld`."
function _lvt_run(gd, ld, name::String)::String
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_ref(ld)
    flags = LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS
    qid = LK.PL_open_query(gd, ld, nothing, flags, _lvt_proc(gd, name, 1), a)
    rc = Int(LK.PL_next_solution(gd, ld, qid))
    answer = if rc == Int(LK.PL_S_EXCEPTION)
        "exception " * _lvt_text(ld, LK.PL_exception(ld, qid))
    elseif rc == Int(LK.PL_S_FALSE)
        "false"
    else
        _lvt_text(ld, a)
    end
    LK.PL_close_query(ld, qid)
    LK.PL_discard_foreign_frame(ld, fid)
    return answer
end

@testset "local variables over frames, choices and library predicates, $mode" for mode in (
    "fast", "slow"
)
    gd = LK.PL_global_data{_LVT}()
    ld = LK.PL_local_data{_LVT}(gd)
    st, _ = LK.load_file!(gd, ld, _LVT_PROGRAM)
    @test st === :ok
    none = LK.PL_new_term_ref(ld)
    @test LK.PL_call_predicate(
        gd, ld, nothing, LK.PL_Q_NODEBUG, _lvt_proc(gd, mode, 0), none
    )
    @testset "$name" for (name, expected) in _LVT_CASES
        @test _lvt_run(gd, ld, name) == expected
    end
end

@testset "the expected answers are swipl's, $mode" for mode in ("fast", "slow")
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    @test length(_LVT_CASES) == 9
    if swipl === nothing
        @info "S13LVT LIVE CHECK NOT RUN: `swipl` is not on PATH here."
        continue
    end
    rows = join(first.(_LVT_CASES), ",")
    goal =
        "consult('$(_LVT_PROGRAM)'), $mode, forall(member(T, [$rows]), " *
        "( G =.. [T, R], ( call(G) -> true ; R = false ), format('~w ~q~n', [T, R]) )), halt"
    out = read(pipeline(`$swipl -q -f none -F none -g $goal`; stdin=devnull), String)
    theirs = [Tuple(String.(split(line, ' '; limit=2))) for line in split(strip(out), '\n')]
    @test theirs == _LVT_CASES
end
