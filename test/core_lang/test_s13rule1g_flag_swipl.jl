# ORIGINAL: S13R1110H — the access of the Prolog flag `open_shared_object` (row S13RULE1G-7): it is read-only, as swipl 11.1.0's
# (af9e2e7e): it cannot be set and stays `true`; no swipl-devel counterpart.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _R1F = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _R1F_SWIPL =
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")

const _R1F_PROGRAM = """
t(L) :-
    catch((set_prolog_flag(open_shared_object, false), E = set), error(E, _), true),
    current_prolog_flag(open_shared_object, V),
    format(atom(L), "~q", [E-V]).
"""
const _R1F_WANT = "permission_error(modify,flag,open_shared_object)-true"

@testset "S13RULE1G: the flag open_shared_object is read-only, as swipl's [$(nameof(_R1F))]" begin
    path = joinpath(mktempdir(), "flag.pl")
    write(path, _R1F_PROGRAM)
    gd = LK.PL_global_data{_R1F}()
    ld = LK.PL_local_data{_R1F}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    @test st === :ok && ball === nothing
    g = LK.mk_expr(_R1F, _R1F[lk_sym(_R1F, :t), lk_var(_R1F, UInt64(1))])
    q = LK.mk_expr(_R1F, _R1F[lk_sym(_R1F, Symbol(":")), lk_sym(_R1F, :user), g])
    got = [LK.sym_text(LK.child(LK.child(a, 3), 2)) for a in LK.query_answers(ld, q)]
    @test got == [_R1F_WANT]
    if _R1F_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: the expected text above)"
    else
        goal = "consult('$path'), t(L), write(L), halt"
        cmd = `$(_R1F_SWIPL) -q -f none -F none -g $goal -t 'halt(1)'`
        @test read(pipeline(cmd; stdin=devnull), String) == _R1F_WANT
    end
end
