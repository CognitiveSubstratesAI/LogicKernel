# ORIGINAL: S13PKGACQ — the blob types of snapshot and crypto have no `acquire` hook: the C
# hooks (archive4pl.c ar_w_acquire_cb, bdb4pl.c acquire_dbenv/acquire_db, pcre4pl.c acquire_pcre, tipc.c
# acquire_tipc_symbol, snapshot.c acquire_snapshot, crypto4pl.c acquire_hash_context/acquire_curve) only store the atom,
# and the record's symbol is set where the blob is made. Where the record has no such field, that is pinned.
# NOT RUN when written (edit-only): every expectation on the kernel is UNVERIFIED: gate decides.
# Needs libarchive and libdb. The blobs are made by the clauses of test_s13swp5_blobw.pl.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _PKA = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _pka_engine()
    gd = LK.PL_global_data{_PKA}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_PKA}(gd)
    st, ball = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13swp5_blobw.pl"))
    @test st === :ok && ball === nothing
    return ld
end

# make one blob of `name` in `ld`
function _pka_make(ld, name::String)
    goal = LK.mk_expr(
        _PKA,
        _PKA[
            lk_sym(_PKA, :s13swp5_row), lk_sym(_PKA, Symbol(name)), lk_var(_PKA, UInt64(1))
        ]
    )
    q = LK.mk_expr(_PKA, _PKA[lk_sym(_PKA, Symbol(":")), lk_sym(_PKA, :user), goal])
    @test length(LK.query_answers(ld, q)) == 1
    return nothing
end

@testset "the record's symbol is set: archive [$(nameof(_PKA))]" begin
    ld = _pka_engine()
    cd(mktempdir()) do
        _pka_make(ld, "archive")
        @test map(ar -> LK.isAtomW(ar.symbol), collect(LK._query_gd(ld).archives)) == [true]
    end
end

@testset "the record's symbol is set: bdb_env and bdb [$(nameof(_PKA))]" begin
    ld = _pka_engine()
    cd(mktempdir()) do
        _pka_make(ld, "bdb_env")
        _pka_make(ld, "bdb")
        st = LK._query_gd(ld).bdb
        type(w) = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w)).type
        @test [type(e.symbol) for e in st.envs if e !== nothing] == [LK.dbenv_blob]
        @test [type(d.symbol) for d in st.dbs if d !== nothing] == [LK.db_blob]
    end
end

@testset "the record's symbol is set: snapshot [$(nameof(_PKA))]" begin
    ld = _pka_engine()
    _pka_make(ld, "snapshot")
    records = [ss for ss in LK.rdf_current_db(ld).snapshots.table if ss !== nothing]
    @test length(records) == 1
    ss = only(records)
    @test ss.symbol != 0
    @test LK._snapshot_id(ld, ss.symbol) == ss.id
end

@testset "no acquire hook" begin
    for t in (
        LK.pcre2_blob, LK.snap_blob, LK.crypto_hash_context_type, LK.crypto_curve_type
    )
        @test t.acquire === nothing
    end
    @test LK.archive_blob.acquire === LK.ar_w_acquire_cb
    @test LK.dbenv_blob.acquire === LK.acquire_dbenv
    @test LK.db_blob.acquire === LK.acquire_db
    @test hasfield(LK.crypto_hash_context, :atom)       # read by crypto4pl.c:602-676
end
