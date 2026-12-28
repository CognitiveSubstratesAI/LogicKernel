# ORIGINAL: a differential of what swipl 10.1.21 changed in boot/ and library/ (vendor/swipl-devel at V10.1.21, a2e497d51)
# test/library/test_s13syncb_swipl.jl — one program (test_s13syncb_swipl.pl: rows t(Name, Line), each row printing its own
# answer), the kernel's lines compared with test_s13syncb_swipl.out. The .out was written by swipl 10.1.21-86-gaf9e2e7e, whose
# text of every predicate the rows call is V10.1.21's. 10.1.21; the installed swipl is 10.1.20 and answers 39 of the 50 rows
# with its own text or with the existence error of a predicate that is new, so it is not asked.
# NOT RUN on the kernel when written (edit-only, S13SYNCB): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SYB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SYB_PL = joinpath(@__DIR__, "test_s13syncb_swipl.pl")
const _SYB_OUT = joinpath(@__DIR__, "test_s13syncb_swipl.out")
const _SYB_NROWS = 50
const _SYB_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _SYB_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 50, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

"The kernel's lines `NAME ANSWER` of the rows."
function _syb_kernel(::Type{T})::Vector{String} where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _SYB_PL)
    @test st === :ok && ball === nothing
    lines = String[]
    for i in 1:_SYB_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
        n = 0
        for a in LK.query_answers(ld, q)
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal. A line of a printed text holds its newlines escaped."
function _syb_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  got:  ", g, "\n  want: ", w)
    end
    @test got == want
end

"Whether swipl is 10.1.21 or later."
function _syb_swipl_is_target()::Bool
    goal = "current_prolog_flag(version, V), V >= 100121 -> true ; halt(3)"
    cmd = `$(_SYB_SWIPL) -f none -q -g $goal -t halt`
    return success(pipeline(cmd; stdin=devnull, stdout=devnull, stderr=devnull))
end

@testset "S13SYNCB: boot/ and library/ of 10.1.21 == swipl's answers (the .out), through a program" begin
    want = readlines(_SYB_OUT)
    # non-vacuity: every row answered, successes, failures and errors among them
    @test length(want) == _SYB_NROWS && !any(endswith("NOROW"), want)
    @test count(contains(" yes("), want) == 41 && count(endswith(" no"), want) == 6
    @test count(contains(" ex("), want) == 3
    cd(mktempdir()) do
        _syb_same(_syb_kernel(_SYB), want)
    end
end

@testset "S13SYNCB oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    @test length(readlines(_SYB_OUT)) == _SYB_NROWS
    if _SYB_SWIPL === nothing
        @test_skip "swipl not on PATH (10.1.21: test_s13syncb_swipl.out)"
    elseif !_syb_swipl_is_target()
        @test_skip "swipl is older than 10.1.21 (10.1.21: test_s13syncb_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _SYB_DRIVER)
        cd(mktempdir()) do
            cmd = `$(_SYB_SWIPL) -f none -q -g main -t halt $drv -- $(_SYB_PL)`
            text = read(pipeline(cmd; stdin=devnull, stderr=devnull), String)
            _syb_same(String.(split(chomp(text), '\n')), readlines(_SYB_OUT))
        end
    end
end
