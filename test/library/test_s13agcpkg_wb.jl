# ORIGINAL: S13AGC — white-box: the atom references ssl4pl.c, crypto4pl.c (both at 5c57311a) and yaml4pl.c hold at the revisions of the
# target af9e2e7e, so the atom collector does not free what a connection, a hash stream or an emitter still uses.
# NOT RUN when written (edit-only).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _AP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh database: its global and local data."
function _ap_db()
    gd = LK.PL_global_data{_AP}()
    ld = LK.PL_local_data{_AP}(gd)
    ld.GD = gd
    return gd, ld
end

"The reference count of the atom of word `w`."
_ap_refs(ld, w)::Int = Int(
    LK.ATOM_REF_COUNT(@atomic LK.fetchAtomArray(ld.atoms, LK.indexAtom(w)).references)
)

"The atom word in term reference `t`."
_ap_word(ld, t) = LK._deref_loc(ld, -(t + 1))[2]

"A new `SSL_CTX`."
_ap_ctx() = ccall(
    (:SSL_CTX_new, LK.libssl), Ptr{Cvoid}, (Ptr{Cvoid},),
    ccall((:TLS_method, LK.libssl), Ptr{Cvoid}, ())
)

"A configuration with a context of its own, whose atom is the text atom `name`, held once by the caller."
function _ap_conf(gd, ld, name::Symbol)
    conf = LK.ssl_new(gd)
    conf.ctx = _ap_ctx()
    conf.atom = LK._registered_atom_word!(ld.atoms, ld.atom_symbols, lk_sym(_AP, name))
    return conf
end

"What the connection `s` keeps at the ex-data index `idx`."
_ap_ex(s, idx) = ccall(
    (:SSL_get_ex_data, LK.libssl), Ptr{Cvoid}, (Ptr{Cvoid}, Cint), s, idx
)

@testset "ssl4pl.c ssl_switch_config: a connection holds the configuration it uses ($LK_TERM_IMPL)" begin
    gd, ld = _ap_db()
    n = Ptr{Cvoid}(C_NULL)
    gd.ssl_orig_idx = ccall(                        # CRYPTO_EX_INDEX_SSL is 0
        (:CRYPTO_get_ex_new_index, LK.libcrypto), Cint,
        (Cint, Clong, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), 0, 0, n, n, n, n
    )
    @test gd.ssl_orig_idx > LK.SSL_IDX
    first_ = _ap_conf(gd, ld, :s13agc_conf_first)
    b = _ap_conf(gd, ld, :s13agc_conf_b)
    c = _ap_conf(gd, ld, :s13agc_conf_c)
    confs = (first_, b, c)
    refs() = map(x -> _ap_refs(ld, x.atom), confs)
    ccall(
        (:SSL_CTX_set_verify, LK.libssl), Cvoid, (Ptr{Cvoid}, Cint, Ptr{Cvoid}), c.ctx, 1, n
    )
    GC.@preserve confs begin
        instance = LK.ssl_instance_new(first_, nothing, nothing)
        s = ccall((:SSL_new, LK.libssl), Ptr{Cvoid}, (Ptr{Cvoid},), first_.ctx)
        instance.ssl = s
        instance.fatal_alert = true                 # nothing to shut down
        for idx in (LK.SSL_IDX, gd.ssl_orig_idx)
            ccall(
                (:SSL_set_ex_data, LK.libssl), Cint, (Ptr{Cvoid}, Cint, Ptr{Cvoid}), s, idx,
                pointer_from_objref(first_)
            )
        end
        LK.PL_register_atom(ld.atoms, first_.atom)  # what ssl_negotiate takes
        start = refs()

        LK.ssl_switch_config(s, first_)             # the one it has: nothing is done
        @test refs() == start
        LK.ssl_switch_config(s, b)
        @test refs() == start .+ (0, 1, 0)
        @test _ap_ex(s, LK.SSL_IDX) == pointer_from_objref(b)
        LK.ssl_switch_config(s, b)
        @test refs() == start .+ (0, 1, 0)
        LK.ssl_switch_config(s, c)                  # switched twice: b is given back, the first one is not
        @test refs() == start .+ (0, 0, 1)
        @test ccall((:SSL_get_SSL_CTX, LK.libssl), Ptr{Cvoid}, (Ptr{Cvoid},), s) == c.ctx
        @test ccall((:SSL_get_verify_mode, LK.libssl), Cint, (Ptr{Cvoid},), s) == 1

        @test LK.ssl_close(instance) == 0
        @test refs() == start .- (1, 0, 0)
    end
    for x in confs
        ccall((:SSL_CTX_free, LK.libssl), Cvoid, (Ptr{Cvoid},), x.ctx)
        x.ctx = n
    end
end

@testset "crypto4pl.c hash_close gives the context's atom back ($LK_TERM_IMPL)" begin
    _, ld = _ap_db()
    c = LK.new_crypto_hash_context()
    tc = LK.PL_new_term_ref(ld)
    @test LK.unify_hash_context(ld, tc, c)
    # one reference of the test's own: at a count of 0 a dropped reference only prints a message
    LK.PL_register_atom(ld.atoms, c.atom)
    refs = _ap_refs(ld, c.atom)
    @test refs == 1
    sink = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0), "w")
    encoding = sink.encoding
    org = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_stream(ld, org, sink)

    # the hash stream cannot be unified: closed again, no reference stays
    bound = LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom(ld, bound, lk_sym(_AP, :s13agc_bound))
    @test LK.pl_crypto_open_hash_stream(ld, org, bound, tc) == LK.FFALSE
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    @test _ap_refs(ld, c.atom) == refs
    @test c.parent_stream === nothing && c.hash_stream === nothing &&
        sink.encoding == encoding

    new = LK.PL_new_term_ref(ld)
    @test LK.pl_crypto_open_hash_stream(ld, org, new, tc) == LK.FTRUE
    @test _ap_refs(ld, c.atom) == refs + 1
    @test LK.Sclose(c.hash_stream, ld) == 0
    @test _ap_refs(ld, c.atom) == refs
    @test c.parent_stream === nothing && sink.encoding == encoding
end

@testset "yaml4pl.c: an emitter holds the atom of its stream, and locks the stream only while it emits ($LK_TERM_IMPL)" begin
    gd, ld = _ap_db()
    ctx = LK.control_t{_AP}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    sink = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0), "w")
    t = LK.PL_new_term_refs(ld, 3)
    @test LK.PL_unify_stream(ld, t + 1, sink)
    @test LK.PL_put_nil(ld, t + 2)
    w = _ap_word(ld, t + 1)
    refs, locks = _ap_refs(ld, w), sink.locks

    @test LK.pl_yaml_emitter_create3_va(ld, t, 3, ctx) == LK.FTRUE
    @test _ap_refs(ld, w) == refs + 1
    @test sink.locks == locks
    h = only(values(gd.yaml_emitters))
    @test h.stream == w && h.fd === nothing

    e = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_put_term(ld, e, t)
    @test LK.PL_put_atom(ld, e + 1, lk_sym(_AP, :stream_start))
    @test LK.pl_yaml_emit_event2_va(ld, e, 2, ctx) == LK.FTRUE
    @test h.fd === nothing && sink.locks == locks

    h.fd = sink                                 # as when a handler calls back
    @test LK.pl_yaml_emit_event2_va(ld, e, 2, ctx) == LK.FFALSE
    @test LK.PL_exception(ld, 0) != 0               # permission_error(emit, yaml_emitter, E)
    LK.PL_clear_exception(ld)
    @test h.fd === sink
    h.fd = nothing

    @test LK.emitter_blob.release(ld, _ap_word(ld, t))
    @test _ap_refs(ld, w) == refs && isempty(gd.yaml_emitters)

    # a failure of the options takes no reference
    f = LK.PL_new_term_refs(ld, 3)
    @test LK.PL_put_term(ld, f + 1, t + 1)
    @test LK.PL_put_atom(ld, f + 2, lk_sym(_AP, :s13agc_no_list))
    @test LK.pl_yaml_emitter_create3_va(ld, f, 3, ctx) == LK.FFALSE
    LK.PL_clear_exception(ld)
    @test _ap_refs(ld, w) == refs && isempty(gd.yaml_emitters)
end
