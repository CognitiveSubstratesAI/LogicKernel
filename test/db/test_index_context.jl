# ORIGINAL: the re-entrance guard of the shared index_context (src/pl-index.jl); upstream declares a fresh context on the C stack per call and needs none.
# test/db/test_index_context.jl — the local data keeps ONE scratch `index_context` for
# `firstClause!`/`nextClause!` (allocation-free enumeration). That is safe only while neither is
# re-entered mid-call; the guard makes a violation loud.
include(joinpath(@__DIR__, "index_testlib.jl"))

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _IC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_ics(n) = lk_sym(_IC, Symbol(n))
_icg(v) = lk_gnd(_IC, v)
_ice(f, xs...) = mk_expr(_IC, _IC[_ics(f), xs...])

@testset "the shared index_context: re-entrance fails loudly" begin
    db = IxDB{_IC}()
    p = ix_pred(_IC, :p, 1; dynamic=true, db=db)
    foreach(i -> ix_assertz!(p, _ice(:p, _icg(i))), 1:20)
    goal = _ice(:p, lk_var(_IC, UInt64(1)))
    @test length(ix_call(p, goal)) == 20                    # a whole enumeration…
    @test !db.ld.index_ctx.active                           # …leaves the context free
    # provoke it: a search "in progress" when another one starts
    db.ld.index_ctx.active = true
    chp = LK.ClauseChoice{_IC}(nothing, LK.word(0))
    gen = LK.global_generation(db.gd)
    ix_with_argv(db.ld, goal) do argv                       # the goal's arguments on the cells
        @test_throws AssertionError LK.firstClause!(db.ld, argv, gen, p.def, chp)
        @test_throws AssertionError LK.nextClause!(db.ld, chp, argv, gen, p.def)
        db.ld.index_ctx.active = false
        @test LK.firstClause!(db.ld, argv, gen, p.def, chp) !== nothing   # free again: works
    end
    @test !db.ld.index_ctx.active                           # and is released on return
end
