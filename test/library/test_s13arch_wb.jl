# ORIGINAL: S13ARCH — the records of packages/bdb/bdb4pl.jl read from bdb4pl.c (db.h is not installed where this was written, so
# no row of the C), and the engine in which `Sclose` of a parent stream reports, on every term type.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — blobs and engines: src/pl-atom.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S13AR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _s13ar_new()
    gd = LK.PL_global_data{_S13AR}()
    ld = LK.PL_local_data{_S13AR}(gd)
    ld.GD = gd
    return gd, ld
end

_s13ar_env() = LK.dbenvh(C_NULL, LK.word(0), 0, UInt32(0), 0, nothing)
_s13ar_db(env) =
    LK.dbh(C_NULL, LK.word(0), 0, UInt32(0), LK.D_TERM, LK.D_TERM, env, C_NULL)

@testset "bdb: acquire_dbenv and acquire_db note the atom of the blob" begin
    gd, ld = _s13ar_new()
    env = _s13ar_env()
    t = LK.PL_new_term_ref(ld)
    @test LK.unify_dbenv(ld, t, env)
    @test env.serial == 1 && env.symbol != 0
    @test LK.fetchAtomArray(gd.atoms, LK.indexAtom(env.symbol)).type === LK.dbenv_blob
    @test LK.get_dbenv(ld, t) === env

    db = _s13ar_db(env)
    u = LK.PL_new_term_ref(ld)
    @test LK.unify_db(ld, u, db)
    @test db.serial == 1 && db.symbol != 0
    @test LK.fetchAtomArray(gd.atoms, LK.indexAtom(db.symbol)).type === LK.db_blob
    @test LK.get_db(ld, u, false) === db
    w = db.symbol
    @test LK.unify_db(ld, u, db) && db.symbol == w && db.serial == 1    # one object, one atom
end

@testset "bdb: every open choice point has a slot, and a freed one is used again" begin
    gd, ld = _s13ar_new()
    db = _s13ar_db(_s13ar_env())
    ctx() = LK.dbget_ctx(db, C_NULL, LK._bdb_dbt(), LK._bdb_dbt(), LK._bdb_dbt(), 0)
    a, b, c = ctx(), ctx(), ctx()
    @test LK._bdb_ctx_index(ld, a) == 1 && LK._bdb_ctx_index(ld, b) == 2
    @test LK._bdb_ctx_index(ld, a) == 1                                 # a redo keeps its address
    LK._bdb_ctx_free(ld, a)
    @test a.index == 0 && gd.bdb.ctxs[1] === nothing && gd.bdb.ctxs[2] === b
    @test LK._bdb_ctx_index(ld, c) == 1 && length(gd.bdb.ctxs) == 2
end

@testset "bdb: a thread's transaction stack is its own" begin
    gd, ld = _s13ar_new()
    @test LK.current_transaction(ld) == C_NULL
    stack = LK.my_tr_stack(ld)
    push!(stack, LK.bdb_transaction_rec(Ptr{Cvoid}(16), gd.bdb.default_env))
    @test LK.my_tr_stack(ld) === stack && LK.current_transaction(ld) == Ptr{Cvoid}(16)
    empty!(stack)
    @test LK.current_transaction(ld) == C_NULL
end

@testset "Sclose without an engine reports in the calling thread's" begin
    gd, ld = _s13ar_new()
    @test LK._closing_ld(nothing) === nothing
    @test LK._closing_ld(ld) === LK._callback_ld(gd, ld)
    other = LK.PL_local_data{_S13AR}(gd)                                # the engine that opened the stream
    other.GD = gd
    got = fetch(
        Task() do
            LK.TLD_set_LD(ld)                                           # the calling thread's engine
            return LK._closing_ld(other)
        end |> schedule
    )
    @test got === ld
end

@testset "nbio_*: a closed socket is refused before any call, errno EINVAL and no error" begin
    gd, ld = _s13ar_new()
    s = LK.nbio_socket(ld, LK.AF_INET, LK.SOCK_STREAM, Cint(0))
    @test s !== nothing
    @test LK.nbio_closesocket(ld, s) == 0
    buf = zeros(UInt8, 16)
    len = Ref{Cuint}(16)
    calls = (
        () -> LK.nbio_get_flags(s), () -> LK.nbio_setopt_dispatch(s, true),
        () -> LK.nbio_fcntl(ld, s, Cint(1), Cint(0)), () -> LK.nbio_bind(ld, s, buf),
        () -> LK.nbio_connect(ld, s, buf), () -> LK.nbio_listen(ld, s, 1),
        () -> LK.nbio_read(ld, s, buf, 1, 4), () -> LK.nbio_write(ld, s, buf, 1, 4),
        () -> LK.nbio_recvfrom(ld, s, buf, zeros(UInt8, 16), len),
        () -> LK.nbio_sendto(ld, s, buf, zeros(UInt8, 16))
    )
    for f in calls
        Libc.errno(0)
        @test f() == -1 && Libc.errno() == LK.EINVAL
        @test LK.PL_exception(ld, 0) == 0
    end
    @test LK.nbio_accept(ld, s, buf) === nothing
end
