# ORIGINAL: white-box rows for mutants of SFILT2, S13CSOCK2, S13SOCKGC, S13DIVPROF1, S13DIVSEM4, S13RDF15, S13RDF5 and S13BDB (tools/mutants):
# no swipl-devel counterpart. test/core_lang/test_s13mut17.jl: no file is loaded and no peer, database file or environment is
# opened, so that a row is decided in seconds, also under a fault that makes a program wait or read a closed handle. No Prolog text
# reaches these states, so the expected values are the C's, with its line: swipl-devel 18168e629eab, packages/clib 1bf95202,
# packages/semweb 273ae2b5, packages/bdb 94ebd059.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _M17 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh engine without a boot: `(gd, ld)` with the foreign frame open."
function _m17_engine()
    gd = LK.setupProlog(_M17)
    ld = LK.PL_local_data{_M17}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"A term reference holding `t`."
function _m17_ref(ld, t::_M17)
    r = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, r + 1, t, LK.PutVarMap())
    return r
end

"`Sset_exception` with `ex` on a new stream while `pending` is pending: whether it is still pending after it."
function _m17_kept(ld, ex, pending)::Bool
    LK.PL_raise_exception(ld, pending)
    @test LK.PL_exception(ld, 0) != 0
    s = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0), "w")
    @test LK.Sset_exception(ld, s, ex) == 0
    @test s.exception !== nothing
    kept = LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    return kept
end

# pl-stream.c:1891-1907: the pending exception is compared by `==` (compareStandard(..., true)), not by the standard order. Two blobs
# whose type's `compare` answers 0 are equal in that order (pl-prims.c:1672-1677) and are not `==`.
@testset "Sset_exception compares by ==, not by the standard order (SFILT2-X12)" begin
    gd, ld = _m17_engine()
    ty = LK.PL_blob_t(
        LK.PL_BLOB_UNIQUE, "s13mut17", nothing, (l, a, b) -> 0, nothing, nothing, nothing,
        nothing
    )
    a = LK.PL_new_blob(ld, UInt8[1], 1, ty)
    b = LK.PL_new_blob(ld, UInt8[2], 1, ty)
    ra, rb, ra2 = _m17_ref(ld, a), _m17_ref(ld, b), _m17_ref(ld, a)
    order = LK.compareStandard_cells(ld, -(ra + 1), -(rb + 1), false)
    @test order == LK.CMP_EQUAL                     # equal in the order, two atoms all the same
    @test _m17_kept(ld, ra, rb)
    @test !_m17_kept(ld, ra, ra2)                   # the same atom: cleared, reportStreamError raises it again
end

# The case of audit D-1745 item 2. It does not tell the two comparisons apart: the first walk (compare_fast) answers equal for two equal
# rational trees in either mode, and the walk that can find no order starts only after an answer that is not equal (pl-prims.c:2126-2135).
@testset "Sset_exception clears an equal rational tree with incomparable=error (SFILT2-X12, control)" begin
    gd, ld = _m17_engine()
    f = LK.PL_new_functor(ld, lk_sym(_M17, :s13m17_f), 2)
    function tree(tag)                              # X = s13m17_f(X, tag)
        x, h = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
        @test LK.PL_put_variable(ld, x)
        @test LK.PL_cons_functor(ld, h, f, x, _m17_ref(ld, lk_sym(_M17, tag)))
        @test LK.PL_unify(ld, x, h)
        return h
    end
    ld.prolog_flag_incomparable_error = true
    @test !_m17_kept(ld, tree(:a), tree(:a))
    @test _m17_kept(ld, tree(:a), tree(:b))
end

# nonblockio.c:1198: `memcpy(&addr4->sin_addr, &((struct sockaddr_in*)res->ai_addr)->sin_addr, ...)`. 0.0.0.0 reaches the loopback as well,
# so a connection does not show a lost address; the name is a numeric one, which no resolver is asked for.
@testset "a named host's address is in the sockaddr (SK-A8)" begin
    _, ld = _m17_engine()
    s = LK.plsocket(0, Cint(-1), 0, LK.AF_INET, nothing, nothing, LK.word(0), nothing)
    host = mk_expr(
        _M17, _M17[lk_sym(_M17, :(:)), lk_sym(_M17, Symbol("127.1.2.3")), lk_gnd(_M17, 258)]
    )
    storage = fill(0xff, 16)
    @test LK.nbio_get_sockaddr(ld, s, _m17_ref(ld, host), storage, nothing)
    @test storage[3:8] == UInt8[1, 2, 127, 1, 2, 3]     # the port in network order, the address
    @test storage[9:16] == zeros(UInt8, 8)
end

# nonblockio.c:1631-1660: closing the output shuts the connection for writing while the input stays open: the peer reads the end of file.
@testset "closing the output shuts the connection for writing (SK-T2)" begin
    fds = zeros(Cint, 2)
    @test @ccall(socketpair(1::Cint, 1::Cint, 0::Cint, fds::Ptr{Cint})::Cint) == 0
    byte = zeros(UInt8, 1)
    peer() = @ccall recv(
        fds[2]::Cint, byte::Ptr{UInt8}, 1::Csize_t, LK.MSG_DONTWAIT::Cint
    )::Cssize_t
    try
        both = LK.PLSOCK_INSTREAM | LK.PLSOCK_OUTSTREAM
        s = LK.plsocket(0, fds[1], both, LK.AF_UNIX, nothing, nothing, LK.word(0), nothing)
        @test peer() == -1                          # nothing to read, no end: EAGAIN
        @test LK.nbio_close_output(s) == 0
        @test s.socket == fds[1] && s.flags == LK.PLSOCK_INSTREAM
        @test peer() == 0                           # the end of file
    finally
        foreach(fd -> @ccall(close(fd::Cint)::Cint), fds)
    end
end

# nonblockio.c:1067-1088: TCP_INSTREAM and TCP_OUTSTREAM register the socket's symbol. No stream is closed here: with a reference missing
# the closing takes one that is not the stream's.
@testset "a stream of a socket takes a reference on its blob (SOCKGC-4)" begin
    gd, ld = _m17_engine()
    w = LK._uncounted_atom_word!(gd.atoms, gd.atom_symbols, lk_sym(_M17, :s13m17_socket))
    refs() = Int(LK.ATOM_REF_COUNT((@atomic LK.atomValue(gd.atoms, w).references)))
    s = LK.plsocket(0, Cint(-1), 0, LK.AF_INET, nothing, nothing, LK.word(0), nothing)
    LK.nbio_set_symbol(s, gd.atoms, w)
    stream() = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0), "w")
    c0 = refs()
    @test LK.nbio_setopt_stream(s, stream(), true) == 0
    @test refs() == c0 + 1
    @test LK.nbio_setopt_stream(s, stream(), false) == 0
    @test refs() == c0 + 2
    @test s.flags == LK.PLSOCK_INSTREAM | LK.PLSOCK_OUTSTREAM
end

# pl-prof.c:1270-1276: `if ( c < 0 ) return c;` ends the walk over the siblings. The procedure has two nodes, the first one raises: a walk
# that goes on adds the second one's answer to the -1.
@testset "sumProfile ends at the exception of the first child (DF-5)" begin
    gd = LK.PL_global_data{_M17}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_M17}(gd)
    ld.GD = gd
    LK._set_main_engine!(gd, ld)
    LK.PL_open_foreign_frame(ld)
    def(name) = LK.lookupProcedure(lk_sym(_M17, name), 1, LK.MODULE_user(gd)).definition
    pf, pg, ph = def(:s13m17_pf), def(:s13m17_pg), def(:s13m17_ph)
    @test [LK.profCall(ld, d) for d in (pf, ph, pg)] == [1, 2, 3]
    LK.profResumeParent(ld, 1)
    @test LK.profCall(ld, pg) == 4                  # pg twice: under pf, and under pf's other child ph
    root = LK.prof_node_at(ld, 1)
    @test LK.sumProfile(ld, root, pg, LK.node_sum{_M17}(), 0) == 2
    t = LK.PL_new_term_refs(ld, 2)
    LK.putSlotValue!(ld, t + 1, lk_sym(_M17, :main), LK.PutVarMap())
    ball = mk_expr(_M17, _M17[lk_sym(_M17, :throw), lk_sym(_M17, :s13sig)])
    LK.putSlotValue!(ld, t + 2, ball, LK.PutVarMap())
    ctx = LK.foreign_context{_M17}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.pl_thread_signal2_va(ld, t, 2, ctx) == LK.FTRUE
    sum = LK.node_sum{_M17}()
    @test LK.sumProfile(ld, root, pg, sum, 0) == -1
    @test sum.calls == 0
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
end

# rdf_db.c:4616-4625 by_inverse, and :6668-6690: the index of the swapped pattern. With the subject's index an inverse search on the subject
# reads the chain of the subject for a pattern that has none.
@testset "an inverse search on the subject uses the object's index (DIVSEM4-1)" begin
    @test collect(LK.by_inverse) == [
        LK.BY_NONE, LK.BY_O, LK.BY_P, LK.BY_PO, LK.BY_S, LK.BY_SO, LK.BY_SP, LK.BY_SPO
    ]
    t = LK.triple()
    t.subject_id = LK.atom_id(3)
    t.indexed = LK.BY_S
    @test LK.inverse_partial_triple(t)
    @test t.indexed == LK.BY_O && t.inversed
    @test t.subject_id == 0 && t.object_resource == LK.ID_ATOM(LK.atom_id(3))
end

# rdf_db.c:1930-1936 update_valid: a lifespan ends earlier only by a change of its own kind of generation.
@testset "a lifespan is ended by a change of its own kind (RDF15-8)" begin
    max, tbase = LK.RDF_GEN_MAX, LK.RDF_GEN_TBASE
    function died(d, change)
        v = LK.lifespan(LK.gen_t(1), LK.gen_t(d))
        LK.update_valid(v, LK.gen_t(change))
        return v.died
    end
    @test died(tbase + 9, 5) == tbase + 9           # a transaction's lifespan, a change outside one
    @test died(tbase + 9, max) == tbase + 9
    @test died(tbase + 9, tbase + 5) == tbase + 5   # both in a transaction
    @test died(9, 5) == 5                           # both outside
    @test died(5, 9) == 5
end

# rdf_db.c:1281-1284 rewind_triple_walker: `tw->current = NULL`, so the walk starts at the head of the chain, also when it stood in its middle.
@testset "a rewound walk starts at the head of the chain (RDF6-11)" begin
    _, ld = _m17_engine()
    db = LK.new_db()
    ic = LK.index_col[LK.BY_S + 1]
    h = db.hash[ic + 1]
    h.created = true
    t1, t2, t3 = LK.triple(), LK.triple(), LK.triple()
    foreach(t -> LK.register_triple(db, t), (t1, t2, t3))
    @atomic LK.triple_hash_bucket(h, 5).head = (@atomic t1.id)
    @atomic t1.tp_next[ic + 1] = (@atomic t2.id)
    @atomic t2.tp_next[ic + 1] = (@atomic t3.id)
    tw = LK.triple_walker(0, 0, 0, nothing, nothing, nothing)
    LK.init_triple_literal_walker(ld, tw, db, LK.triple(), LK.BY_S, 5)
    @test LK.next_triple(tw) === t1                 # the walk stands before t2
    LK.rewind_triple_walker(tw)
    @test [LK.next_triple(tw) for _ in 1:4] == [t1, t2, t3, nothing]
end

"A database record of the environment `env`; the handles are numbers that are never followed."
_m17_db(db::Int, env, dbenv::Int) =
    LK.dbh(Ptr{Cvoid}(db), true, 0, UInt32(0), 0, 0, env, Ptr{Cvoid}(dbenv))
_m17_env() = LK.dbenvh(C_NULL, true, 0, UInt32(0), 0, nothing)

# DB_ENV->close() closes the databases of the environment in libdb 5.3: their handles are gone (packages/bdb/bdb4pl.jl `_bdb_drop_dbs`; the
# C keeps the pointer). The program row reads such a handle, which ends the process.
@testset "the handles of a closed environment are dropped, no others (BDB-1)" begin
    st, env = LK.bdb_state(), _m17_env()
    mine, other = _m17_db(16, env, 32), _m17_db(48, _m17_env(), 64)
    push!(st.dbs, mine, nothing, other)
    @test LK._bdb_drop_dbs(st, env, Ptr{Cvoid}(32)) === nothing
    @test mine.db == C_NULL
    @test other.db == Ptr{Cvoid}(48)
end

# bdb4pl.c:325-345 get_db with the DIVERGES of packages/bdb/bdb4pl.jl: a closed database is an error for every caller but bdb_close/1. The
# program rows would hand the NULL to libdb.
@testset "a closed database is answered to bdb_close/1 alone (BDB-2)" begin
    _, ld = _m17_engine()
    p = _m17_db(0, _m17_env(), 0)
    t = LK.PL_new_term_ref(ld)
    @test LK.unify_db(ld, t, p)
    @test LK.get_db(ld, t, false) === p
    @test LK.PL_exception(ld, 0) == 0
    @test LK.get_db(ld, t) === nothing
    @test LK.PL_exception(ld, 0) != 0               # permission_error(access, closed_bdb, _)
    LK.PL_clear_exception(ld)
end

# bdb4pl.c:1790-1795: DB_VERSION_MAJOR*10000 + DB_VERSION_MINOR*100 + DB_VERSION_PATCH, of db.h 5.3.28
@testset "bdb_version/1 has the minor and the patch level (BDB-8)" begin
    _, ld = _m17_engine()
    t = LK.PL_new_term_ref(ld)
    @test LK.pl_bdb_version(ld, t) == LK.FTRUE
    @test LK.PL_get_integer(ld, t) == 50328
end
