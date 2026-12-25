# ORIGINAL: white-box rows for two calls S13JOINCK repaired that no other test reaches; swipl shows neither from Prolog.
# test/library/test_s13mutl_wb.jl
#   * UNVERIFIED on the kernel: written without a Julia run, the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _MUTL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "stream_range: freeing a context erases its onclose record (stream_range.c)" begin
    gd = LK.PL_global_data{_MUTL}()
    ld = LK.PL_local_data{_MUTL}(gd)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom(ld, t, LK.mk_sym(_MUTL, :s13mutl_onclose))
    s = LK.Sopen_string(ld, UInt8[], 0, "r")
    @test LK.getStream(s) === s                         # the context holds its stream as PL_get_stream answers it: locked
    ctx = LK.alloc_range_context(gd, ld, s)
    ctx.onclose = LK.PL_record(ld, t)
    LK.free_range_context(ld, ctx)
    @test ctx.onclose === nothing
end

@testset "libedit: a history event becomes Num-String at the tail (libedit4pl.c append_ev)" begin
    gd = LK.PL_global_data{_MUTL}()
    ld = LK.PL_local_data{_MUTL}(gd)
    list = LK.PL_new_term_ref(ld)
    tail = LK.PL_copy_term_ref(ld, list)
    head = LK.PL_new_term_ref(ld)
    text = "s13mutl"
    GC.@preserve text begin
        @test LK.append_ev(ld, tail, head, LK.HistEvent(Cint(3), pointer(text)))
    end
    name, arity = LK.PL_get_name_arity(ld, head)
    @test lk_eq(name, LK.mk_sym(_MUTL, :-)) && arity == 2
end

# test_s13mutl_rdf.out is /usr/local/bin/swipl 10.1.12 (its semweb library) on test_s13mutl_rdf.pl, one process per row (all
# rows in one process give the same lines); no line of it is our output.
@testset "rdf_db: sub property changes, reachability, branch factors, indexes (rdf_db.c)" begin
    gd = LK.PL_global_data{_MUTL}()
    ld = LK.PL_local_data{_MUTL}(gd)
    st, ball = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13mutl_rdf.pl"))
    @test st === :ok && ball === nothing
    want = readlines(joinpath(@__DIR__, "test_s13mutl_rdf.out"))
    @test length(want) == 29
    goal = LK.mk_expr(
        _MUTL, _MUTL[lk_sym(_MUTL, :t), lk_var(_MUTL, UInt64(1)), lk_var(_MUTL, UInt64(2))]
    )
    q = LK.mk_expr(_MUTL, _MUTL[lk_sym(_MUTL, Symbol(":")), lk_sym(_MUTL, :user), goal])
    got = String[]
    for a in LK.query_answers(ld, q)
        row = LK.child(a, 3)
        push!(got, LK.sym_text(LK.child(row, 2)) * " " * LK.sym_text(LK.child(row, 3)))
    end
    got == want || println(stderr, "  kernel: ", got, "\n  want:   ", want)
    @test got == want
end
