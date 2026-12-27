# ORIGINAL: S13DT (audit D-1619) — `statistics(erased_clauses, E)` after a retracted clause
# and two clause GCs. SYNC: 10.1.21: [1,0,0] against the settled count, after the retract and
# after each collection: a clause erased in the current generation is garbage (pl-proc.c
# ddi_is_garbage: `cl->generation.erased > start`). 10.1.20 answered [1,1,1]. The value is read
# from the C of 10.1.21; swipl is asked again where the one on PATH is 10.1.21 or later.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _EC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
"The `swipl` on PATH when it is 10.1.21 or later, else `nothing`."
function _ec_swipl()
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" && return nothing
    exe = Sys.which("swipl")
    exe === nothing && return nothing
    g = "current_prolog_flag(version,V), write(V)"
    v = read(pipeline(`$exe -f none -F none -q -g $g -t halt`; stdin=devnull), String)
    return parse(Int, strip(v)) >= 100121 ? exe : nothing
end
const _EC_SWIPL = _ec_swipl()
# `settle` moves the database generation past every earlier erasure and collects twice
const _EC_PL = """
:- dynamic ef/1, eh/1.
est(E) :- statistics(erased_clauses, E).
settle :- assertz(eh(1)), garbage_collect_clauses, assertz(eh(2)), garbage_collect_clauses.
t(R) :-
    settle, est(E0),
    assertz(ef(1)), assertz(ef(2)), once(retract(ef(1))), est(E1),
    garbage_collect_clauses, est(E2),
    garbage_collect_clauses, est(E3),
    D1 is E1-E0, D2 is E2-E0, D3 is E3-E0,
    R = d(D1, D2, D3).
"""

@testset "S13DT: a retracted clause after two clause GCs" begin
    mktempdir() do dir
        f = joinpath(dir, "erased.pl")
        write(f, _EC_PL)
        gd = LK.PL_global_data{_EC}()
        ld = LK.PL_local_data{_EC}(gd)
        st, ball = LK.load_file!(gd, ld, f)
        @test st === :ok && ball === nothing
        t = LK.mk_expr(_EC, _EC[lk_sym(_EC, :t), lk_var(_EC, UInt64(1))])
        goal = LK.mk_expr(_EC, _EC[lk_sym(_EC, Symbol(":")), lk_sym(_EC, :user), t])
        got = Vector{Int}[]
        for a in LK.query_answers(ld, goal)
            r = LK.child(LK.child(a, 3), 2)
            push!(got, Int[Int(lk_value(LK.child(r, i))) for i in 2:4])
        end
        @test got == [[1, 0, 0]]
        if _EC_SWIPL === nothing
            @test_skip "no swipl of 10.1.21 or later on PATH"
        else
            g = "consult('$f'), t(R), writeq(R), nl"
            cmd = `$(_EC_SWIPL) -f none -F none -q -g $g -t halt`
            @test chomp(read(pipeline(cmd; stdin=devnull), String)) == "d(1,0,0)"
        end
    end
end
