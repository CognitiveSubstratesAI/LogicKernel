# ORIGINAL: S13RELP, the hooks of the blob types of packages/, each called through its slot (the atom collector does
# not run here, so no program reaches `release`). The C's hooks: archive4pl.c `ar_w_acquire_cb`, `ar_w_release_cb`, `ar_w_compare_cb`;
# tipc.c `release_tipc_symbol`; yaml4pl.c `release_emitter`, `acquire_emitter`.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S13RP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"An engine."
function _s13rp_engine(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    return gd, LK.PL_local_data{T}(gd)
end

"A new `<archive>` blob over a new wrapper opened `how`: the wrapper and the atom."
function _s13rp_archive(gd, ld, how::Char)
    ar = LK.archive_wrapper_init_value(ld)
    ar.serial = LK.registry_add!(gd.archives, ar)
    bytes = collect(reinterpret(UInt8, UInt64[hton(UInt64(ar.serial))]))
    ar.how = how
    # as `unify_archive`: the `acquire` hook gets the record
    w = first(LK.lookupBlob(gd.atoms, bytes, length(bytes), LK.archive_blob, ar, ld))
    return ar, w
end

@testset "archive: release and compare slots ($(_S13RP))" begin
    gd, ld = _s13rp_engine(_S13RP)
    r, wr = _s13rp_archive(gd, ld, 'r')
    r.archive = ccall((:archive_read_new, LK.LIBARCHIVE), Ptr{Cvoid}, ())
    w, ww = _s13rp_archive(gd, ld, 'w')
    w.archive = ccall((:archive_write_new, LK.LIBARCHIVE), Ptr{Cvoid}, ())
    w.entry = ccall((:archive_entry_new, LK.LIBARCHIVE), Ptr{Cvoid}, ())

    @test r.symbol == wr && w.symbol == ww                      # recorded by `acquire` (archive4pl.c:273)

    compare = LK.archive_blob.compare
    @test compare(ld, wr, ww) == -1
    @test compare(ld, ww, wr) == 1
    @test compare(ld, wr, wr) == 0

    release = LK.archive_blob.release
    @test release(ld, wr)
    @test r.agc && r.archive == C_NULL
    @test !w.agc && w.archive != C_NULL && w.entry != C_NULL    # only the blob's own archive
    @test release(ld, ww)
    @test w.agc && w.archive == C_NULL && w.entry == C_NULL

end

@testset "tipc: release slot ($(_S13RP))" begin
    gd, ld = _s13rp_engine(_S13RP)
    function blob(s)                                            # the `acquire` hook gets the record
        s.atoms = gd.atoms
        bytes = Vector{UInt8}(reinterpret(UInt8, [s.id]))
        return first(LK.lookupBlob(gd.atoms, bytes, 8, LK.tipc_blob, s, ld))
    end
    shut = LK.allocSocket(Cint(-1), Cint(30))                   # AF_TIPC, no descriptor: closed
    live = LK.allocSocket(Cint(1000000), Cint(30))              # never used as a descriptor
    release = LK.tipc_blob.release
    @test release(ld, blob(shut))
    @test !haskey(LK.NBIO_SOCKETS, shut.id)
    @test release(ld, blob(live))
    @test haskey(LK.NBIO_SOCKETS, live.id)                      # an open socket is not freed
    @test live.symbol == 0                                      # it only loses its symbol
    live.socket = Cint(-1)
    LK.freeSocket(live)
    @test !haskey(LK.NBIO_SOCKETS, live.id)
end

@testset "yaml emitter: acquire and release slots ($(_S13RP))" begin
    gd, ld = _s13rp_engine(_S13RP)
    emitter = zeros(UInt8, LK.YAML_EMITTER_SIZE)
    @test LK.yaml_emitter_initialize(Ptr{Cvoid}(pointer(emitter))) != 0
    @test any(!iszero, emitter)
    ref = LK.emitter_ref(emitter, LK.word(0), nothing, Exception[])
    LK.yaml_emitter_add!(gd, ref)                 # as `yaml_emitter_create`: the release looks it up
    w = first(LK.lookupBlob(gd.atoms, emitter, length(emitter), LK.emitter_blob))
    @test LK.emitter_blob.acquire(emitter, w) === nothing
    @test LK.emitter_blob.release(ld, w)
    @test all(iszero, emitter)                                  # `yaml_emitter_delete` clears the struct
    @test isempty(gd.yaml_emitters)                             # and the record goes with it
end

@testset "bdb: the acquire slots note the atom in the record ($(_S13RP))" begin
    # bdb4pl.c `acquire_dbenv`, `acquire_db`
    dbenv = LK.dbenvh(C_NULL, LK.word(0), 0, UInt32(0), 0, nothing)
    @test LK.dbenv_blob.acquire(dbenv, LK.word(0x1205)) === nothing
    @test dbenv.symbol == LK.word(0x1205)
    db = LK.dbh(C_NULL, LK.word(0), 0, UInt32(0), LK.D_TERM, LK.D_TERM, dbenv, C_NULL)
    @test LK.db_blob.acquire(db, LK.word(0x1285)) === nothing
    @test db.symbol == LK.word(0x1285)
end

@testset "the acquire slots left empty ($(_S13RP))" begin
    # upstream's hooks record the atom in the struct; ours is found by number, which a hook with no local data cannot
    # do (snapshot: recorded where the blob is made), or the record holds no atom (pcre, crypto)
    for type in
        (LK.pcre2_blob, LK.snap_blob, LK.crypto_hash_context_type, LK.crypto_curve_type)
        @test type.acquire === nothing
    end
end
