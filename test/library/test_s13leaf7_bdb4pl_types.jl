# ORIGINAL: S13LEAF7 — white-box test of packages/bdb/bdb4pl_types.jl. No terms: term-free.

using Test, LogicKernel
const LK = LogicKernel

@testset "bdb4pl records" begin
    @test (LK.D_TERM, LK.D_ATOM, LK.D_CBLOB, LK.D_CSTRING, LK.D_CLONG) == (0, 1, 2, 3, 4)   # bdb4pl.h dtype
    @test sizeof(LK.BdbDBT) == 40 && fieldoffset(LK.BdbDBT, 7) == 32                          # DBT of db.h 5.3, x86_64
    st = LK.bdb_state()
    @test isempty(st.dbs) && isempty(st.envs) && isempty(st.ctxs) &&
        isempty(st.transactions)
    e = st.default_env
    @test e.env == C_NULL && e.symbol == 0 && e.serial == 0 && e.flags == 0x0 &&
        e.thread == 0 && e.home === nothing
    @test LK.bdb_state().default_env !== e                                                    # one state per database
end
