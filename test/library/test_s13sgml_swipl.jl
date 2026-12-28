# ORIGINAL: a differential of library(sgml) (packages/sgml/sgml.pl over sgml2pl.c, parser.c) against swipl 11.1.0
# test/library/test_s13sgml_swipl.jl — one program (test_s13sgml_swipl.pl: rows t(Name, Line), each row printing its own
# answer), the kernel's lines compared with test_s13sgml_swipl.out, written from swipl. The program reaches the library
# through the `home` flag's tree (tools/build_home.jl: library/ext/sgml -> packages/sgml of this tree). Rows that need
# library(http/http_open) are left out. Parser messages go to standard error and are not compared. The last testset is
# ours: a freed parser leaves no handle.
# NOT RUN on the kernel when written (edit-only, S13SGT): every expectation on the kernel is UNVERIFIED: gate decides.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SGT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SGT_PL = joinpath(@__DIR__, "test_s13sgml_swipl.pl")
const _SGT_OUT = joinpath(@__DIR__, "test_s13sgml_swipl.out")
const _SGT_LIBRARY = normpath(joinpath(@__DIR__, "..", "..", "packages", "sgml", "sgml.pl"))
const _SGT_NROWS = 48

"Load the program into a fresh database: its engine."
function _sgt_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _SGT_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_sgt_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _sgt_kernel(::Type{T}, ld) where {T}
    lines = String[]
    for i in 1:_SGT_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _sgt_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"The files `module_property(sgml, file(F))` answers."
function _sgt_library_files(::Type{T}, ld)::Vector{String} where {T}
    file = LK.mk_expr(T, T[lk_sym(T, :file), lk_var(T, UInt64(1))])
    g = LK.mk_expr(T, T[lk_sym(T, :module_property), lk_sym(T, :sgml), file])
    return String[
        LK.sym_text(LK.child(LK.child(LK.child(a, 3), 3), 2)) for
        a in LK.query_answers(ld, _sgt_qualified(T, :user, g))
    ]
end

"Print the lines that differ, whole, then require the two equal."
function _sgt_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13SGT: library(sgml) == swipl's answers (the .out), through a program" begin
    want = readlines(_SGT_OUT)
    # non-vacuity: every row answered, successes, a failure and errors among them
    @test length(want) == _SGT_NROWS
    @test count(contains(" yes("), want) == 41 && count(endswith(" no"), want) == 1
    @test count(contains(" ex("), want) == 6
    ld = _sgt_load(_SGT)
    # the library under test is this tree's
    @test map(realpath, _sgt_library_files(_SGT, ld)) == [realpath(_SGT_LIBRARY)]
    _sgt_same(_sgt_kernel(_SGT, ld), want)
end

@testset "S13SGT: free_dtd_parser forgets the handle of the parser" begin
    gd = LK.PL_global_data{_SGT}()
    ld = LK.PL_local_data{_SGT}(gd)
    p = LK.new_dtd_parser(LK.parser_data{_SGT}, nothing)
    t = LK.new_term_ref(ld)
    @test LK.unify_parser(gd, ld, t, p)
    # only new_sgml_parser/2 registers a parser: the handle of another one is not a live parser
    @test LK.get_parser(gd, ld, t) === nothing
    LK.PL_clear_exception(ld)
    @test !LK.live_parser(p, false)
    @test LK.register_parser(p) && LK.live_parser(p, false)
    @test LK.get_parser(gd, ld, t) === p
    @test LK.live_parser(p, true) && !LK.live_parser(p, true)
    @test LK.register_parser(p)
    h = LK._sgml_address(p)
    d = p.dtd
    dref = LK.new_term_ref(ld)
    @test LK.unify_dtd(gd, ld, dref, d)
    @test haskey(LK._SGML_PARSERS, h) && haskey(LK._SGML_DTDS, LK._sgml_address(d))
    LK.free_dtd_parser(p)
    @test !haskey(LK._SGML_PARSERS, h)
    @test !haskey(LK._SGML_DTDS, LK._sgml_address(d))
    @test LK.get_parser(gd, ld, t) === nothing
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
end
