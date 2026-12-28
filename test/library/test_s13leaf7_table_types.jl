# ORIGINAL: S13LEAF7 — white-box test of packages/table/table_types.jl (the records of library(table)).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — packages/table/table_types.jl, included by src/LogicKernel.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TAB7 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "table records [$(nameof(_TAB7))]" begin
    @test LK.MAXTABLES == 100                                   # order.c
    st = LK.table_statics{_TAB7}()
    @test isempty(st.tables) && isempty(st.queries)
    @test eltype(st.tables) == Union{Nothing, LK.tabletag{_TAB7}}
    @test eltype(st.queries) == Union{Nothing, LK.querytag{_TAB7}}
    @test LK.table_statics{_TAB7}().tables !== st.tables        # one registry per database
    ord = LK.ordtable{_TAB7}(0, nothing, zeros(Int32, 256))
    f = LK.fieldtag{_TAB7}(nothing, 0, 0, 0, 1, ord, 0)
    @test f.ord === ord && f.arg == 1
    # table.h tabletag: a file not opened has no mapping (`buffer` NULL) and no descriptor
    t = LK.tabletag{_TAB7}(32635373, nothing, 1, [f], -1, 10, 32, -1, nothing, UInt32(0),
        nothing, 0, 0, 0, false, C_NULL, -1, -1, C_NULL, C_NULL)
    @test (t.fields[1], t.buffer, t.fd, t.opened) === (f, Ptr{UInt8}(0), -1, false)
    q = LK.querytag{_TAB7}(t, 0, 0, 0,
        [LK.fieldquerytag{_TAB7}(0, UInt8[], 0.0, 0, 0, nothing, 0)])
    @test q.table === t && length(q.field) == 1
end
