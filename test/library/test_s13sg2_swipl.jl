# ORIGINAL: a differential of the foreign predicates of packages/sgml/quote.c (packages/sgml/quote.jl) against swipl
# test/library/test_s13sg2_swipl.jl — XML quoting, the XML name and character class tests and iri_xml_namespace/2,3,
# loaded by use_foreign_library(foreign(sgml2pl)) in one small module, through ONE program (test_s13sg2_swipl.pl: rows
# t(Name, Line), each row printing its own answer), the kernel's lines compared with test_s13sg2_swipl.out, written from
# swipl 10.1.20.
# NOT RUN when written (edit-only, S13SG4): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SG2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SG2_PL = joinpath(@__DIR__, "test_s13sg2_swipl.pl")
const _SG2_OUT = joinpath(@__DIR__, "test_s13sg2_swipl.out")
const _SG2_NROWS = 35
const _SG2_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _SG2_DRIVER = raw"""
main :- set_stream(user_output, encoding(utf8)), current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 35, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

"Load the program into a fresh database: its engine."
function _sg2_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _SG2_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_sg2_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _sg2_kernel(::Type{T}) where {T}
    ld = _sg2_load(T)
    lines = String[]
    for i in 1:_SG2_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _sg2_qualified(T, :s13sg2_rows, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _sg2_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13SG2: quote.c's predicates == swipl's answers (the .out), through a program" begin
    want = readlines(_SG2_OUT)
    # non-vacuity: every row answered, successes, failures and errors among them
    @test length(want) == _SG2_NROWS && !any(endswith("NOROW"), want)
    @test count(contains(" yes("), want) == 17 && count(endswith(" no"), want) == 9
    @test count(contains(" ex("), want) == 9
    _sg2_same(_sg2_kernel(_SG2), want)
end

@testset "S13SG2 oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    @test length(readlines(_SG2_OUT)) == _SG2_NROWS
    if _SG2_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13sg2_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _SG2_DRIVER)
        cmd = `$(_SG2_SWIPL) -f none -q -g main -t halt $drv -- $(_SG2_PL)`
        live = String.(
            split(chomp(read(pipeline(cmd; stdin=devnull, stderr=devnull), String)), '\n')
        )
        _sg2_same(live, readlines(_SG2_OUT))
    end
end
