# ORIGINAL: white-box tests of packages/semweb (S13RDFMON): an rdf monitor goal that raises. The expected lines
# are from the C of rdf_db.c and query.c at the pin (273ae2b588c1): do_broadcast catches the exception and
# prints it with print_message(error, E), and the predicate goes on. No oracle answers these rows.
# m02, m03, m05, m10 and m11: commit_transaction, rdf_transaction and rdf_reset_db return with their query or
# transaction open when the broadcast fails, so no later reset of that database is permitted. Each of these rows is
# the last one of its engine.
# NOT RUN when written (edit-only): every expectation is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RDFMON = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _RDFMON_PL = joinpath(@__DIR__, "test_s13rdfmon_wb.pl")
const _RDFMON_WANT = [
    "m01 yes([s13rdfmon(assert)]-[a-b,c-d])",
    "m04 yes([s13rdfmon(transaction)]-[a-b])",
    "m06 yes([s13rdfmon(retract)]-[])",
    "m07 yes([s13rdfmon(update)]-[a-c])",
    "m08 yes([s13rdfmon(new_literal)]-[a-literal(x)])",
    "m09 yes([s13rdfmon(create_graph)])",
    "m02 yes([s13rdfmon(assert)]-[a-b]-permission_error(reset,rdf_db,default))",
]
"The rows that leave a query open: each in an engine of its own."
const _RDFMON_OPEN = [
    "m03 yes([s13rdfmon(transaction)]-[a-b]-permission_error(reset,rdf_db,default))",
    "m10 yes([s13rdfmon(retract)]-[]-permission_error(reset,rdf_db,default))",
    "m11 yes([s13rdfmon(update)]-[a-c]-permission_error(reset,rdf_db,default))",
    "m05 yes([s13rdfmon(reset)]-[a-b]-permission_error(reset,rdf_db,default)-[a-b])",
    "m12 yes([s13rdfmon(reset)])",
]

"The engine after the rows `wants`, all in one database, and the kernel's lines `NAME ANSWER`."
function _rdfmon_lines(::Type{T}, wants::Vector{String}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _RDFMON_PL)
    @test st === :ok && ball === nothing
    lines = String[]
    for want in wants
        name = String(first(split(want, ' ')))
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
    return ld, lines
end

@testset "S13RDFMON: a raising rdf monitor is printed and the predicate goes on as in C" begin
    cd(mktempdir()) do
        ld, got = _rdfmon_lines(_RDFMON, _RDFMON_WANT)
        got == _RDFMON_WANT || foreach(l -> println(stderr, "  kernel: ", l), got)
        @test got == _RDFMON_WANT
        # rdf_reset_db sets `resetting` first and leaves it set when it is refused (m02) or its event fails (m12)
        @test LK.rdf_current_db(ld).resetting
        for want in _RDFMON_OPEN
            ld, got = _rdfmon_lines(_RDFMON, [want])
            got == [want] || foreach(l -> println(stderr, "  kernel: ", l), got)
            @test got == [want]
            @test LK.rdf_current_db(ld).resetting
        end
    end
end
