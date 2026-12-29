# ORIGINAL: (S13ATREF2) white-box: the atom references the foreign libraries take and drop, as their C does.
# NOT RUN when written (edit-only).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _AR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh database: its global and local data."
function _ar_db()
    gd = LK.PL_global_data{_AR}()
    ld = LK.PL_local_data{_AR}(gd)
    ld.GD = gd
    return gd, ld
end

"The reference count of the atom of symbol `a` (the engine's own lookup has given its reference back)."
function _ar_count(ld, a)::UInt32
    p = LK.fetchAtomArray(ld.atoms, LK.indexAtom(LK._atom_word!(ld, a)))
    return LK.ATOM_REF_COUNT(@atomic p.references)
end

@testset "http_chunked.c: a trailer holds its atoms ($LK_TERM_IMPL)" begin
    _, ld = _ar_db()
    k = lk_sym(_AR, :atref2_trailer_key)
    v = lk_sym(_AR, :atref2_trailer_value)
    ck, cv = _ar_count(ld, k), _ar_count(ld, v)
    md = LK.alloc_chunked_metadata(_AR)
    LK.PL_register_atom(ld, k)                      # what http_chunked_add_trailer takes
    LK.PL_register_atom(ld, v)
    md.trailer = md.trailer_tail = LK.chunked_trailer{_AR}(nothing, k, v)
    LK.free_chunked_metadata(ld, md)
    @test md.trailer === nothing
    @test (_ar_count(ld, k), _ar_count(ld, v)) == (ck, cv)
end

@testset "ssl4pl.c ssl_close drops the configuration's reference ($LK_TERM_IMPL)" begin
    gd, ld = _ar_db()
    a = lk_sym(_AR, :atref2_ssl_config)
    conf = LK.ssl_new(gd)
    conf.atom = LK._atom_word!(ld, a)
    c = _ar_count(ld, a)
    LK.PL_register_atom(ld, a)                      # what ssl_negotiate takes
    instance = LK.ssl_instance_new(conf, nothing, nothing)
    instance.fatal_alert = true                     # no SSL connection to shut down
    @test LK.ssl_close(instance) == 0
    @test _ar_count(ld, a) == c
end

@testset "ssl4pl.c ssl_switch_config holds the new configuration's atom ($LK_TERM_IMPL)" begin
    gd, ld = _ar_db()
    @test LK.ssl_lib_init(gd) == 0
    new_ctx() = ccall(
        (:SSL_CTX_new, LK.libssl), Ptr{Cvoid}, (Ptr{Cvoid},),
        ccall((:TLS_method, LK.libssl), Ptr{Cvoid}, ())
    )
    names = (:atref2_switch_a, :atref2_switch_b, :atref2_switch_c)
    syms = map(n -> lk_sym(_AR, n), names)
    confs = map(syms) do s
        conf = LK.ssl_new(gd)
        conf.atom = LK._atom_word!(ld, s)
        conf.ctx = new_ctx()
        conf
    end
    counts() = map(s -> _ar_count(ld, s), syms)
    c = counts()
    LK.PL_register_atom(ld, syms[1])                # what ssl_negotiate takes
    instance = LK.ssl_instance_new(confs[1], nothing, nothing)
    instance.fatal_alert = true                     # no SSL connection to shut down
    ssl = ccall((:SSL_new, LK.libssl), Ptr{Cvoid}, (Ptr{Cvoid},), confs[1].ctx)
    instance.ssl = ssl
    GC.@preserve confs begin
        for idx in (LK.SSL_IDX, gd.ssl_orig_idx)    # what ssl_ssl_bio does
            ccall(
                (:SSL_set_ex_data, LK.libssl), Cint, (Ptr{Cvoid}, Cint, Ptr{Cvoid}), ssl,
                idx, pointer_from_objref(confs[1])
            )
        end
        LK.ssl_switch_config(ssl, confs[1])                         # the same: nothing
        @test counts() == (c[1] + 1, c[2], c[3])
        LK.ssl_switch_config(ssl, confs[2])
        @test counts() == (c[1] + 1, c[2] + 1, c[3])
        LK.ssl_switch_config(ssl, confs[3])                         # switched twice
        @test counts() == (c[1] + 1, c[2], c[3] + 1)
        @test LK.ssl_ex_config(typeof(confs[1]), ssl, LK.SSL_IDX) === confs[3]
        @test LK.ssl_ex_config(typeof(confs[1]), ssl, gd.ssl_orig_idx) === confs[1]
        @test LK.ssl_close(instance) == 0
        @test counts() == c
    end
end

@testset "crypto4pl.c: a hash stream holds its context's atom ($LK_TERM_IMPL)" begin
    gd, ld = _ar_db()
    c = LK.new_crypto_hash_context()
    tc = LK.PL_new_term_ref(ld)
    @test LK.unify_hash_context(ld, tc, c)
    @test c.atom == LK._deref_loc(ld, -(tc + 1))[2]                 # acquire_hash_context
    p = LK.fetchAtomArray(ld.atoms, LK.indexAtom(c.atom))
    refs = LK.ATOM_REF_COUNT(@atomic p.references)
    sink = LK.Sopenmem(
        Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0), "w"
    )
    org = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_stream(ld, org, sink)
    new = LK.PL_new_term_ref(ld)
    @test LK.pl_crypto_open_hash_stream(ld, org, new, tc) == LK.FTRUE
    @test LK.ATOM_REF_COUNT(@atomic p.references) == refs + 1
    @test LK.Sclose(c.hash_stream) == 0                             # hash_close drops it
    @test LK.ATOM_REF_COUNT(@atomic p.references) == refs
    @test c.parent_stream === nothing && c.hash_stream === nothing
end

@testset "snowball.c: the cache holds the language atom ($LK_TERM_IMPL)" begin
    gd, ld = _ar_db()
    lang = lk_sym(_AR, :english)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_atom_chars(ld, t, codeunits("english"))
    refs = _ar_count(ld, lang)
    @test LK.get_lang_stemmer(ld, t) !== nothing
    @test _ar_count(ld, lang) == refs + 1
    @test LK.get_lang_stemmer(ld, t) !== nothing            # cached: no second reference
    @test _ar_count(ld, lang) == refs + 1
    LK.stem_destroy_cache(gd, ld, nothing)
    @test _ar_count(ld, lang) == refs
end

@testset "archive4pl.c: an entry stream holds the archive's atom ($LK_TERM_IMPL)" begin
    _, ld = _ar_db()
    ar = LK.archive_wrapper_init_value(ld)
    t = LK.PL_new_term_ref(ld)
    @test LK.unify_archive(ld, t, ar)
    p = LK.fetchAtomArray(ld.atoms, LK.indexAtom(ar.symbol))
    refs = LK.ATOM_REF_COUNT(@atomic p.references)
    LK.PL_register_atom(ld.atoms, ar.symbol)          # what archive_open_entry takes
    ar.status = LK.AR_OPENED_ENTRY
    @test LK.Sfilter_close(ar) == 0
    @test ar.status == LK.AR_CLOSED_ENTRY
    @test LK.ATOM_REF_COUNT(@atomic p.references) == refs
end

# DIVERGES (pinned): the port keeps one reference on the archive for each entry stream it has made
@testset "archive4pl.c: archive_open_entry and the archive's atom ($LK_TERM_IMPL)" begin
    _, ld = _ar_db()
    ctx = LK.foreign_context{_AR}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    for bound in (false, true)
        ar = LK.archive_wrapper_init_value(ld)
        ar.how = 'r'
        t = LK.PL_new_term_refs(ld, 2)
        @test LK.unify_archive(ld, t, ar)
        LK.PL_register_atom(ld.atoms, ar.symbol)            # a holder besides the entry stream
        ar.status = LK.AR_NEW_ENTRY
        p = LK.fetchAtomArray(ld.atoms, LK.indexAtom(ar.symbol))
        refs = LK.ATOM_REF_COUNT(@atomic p.references)
        bound && @test LK.PL_unify_atom_chars(ld, t + 1, codeunits("atref2_bound"))
        rc = LK.pl_archive_open_entry2_va(ld, t, 2, ctx)
        if bound
            @test rc == LK.FFALSE && LK.PL_exception(ld, 0) != 0    # uninstantiation_error
            LK.PL_clear_exception(ld)
        else
            @test rc == LK.FTRUE && ar.status == LK.AR_OPENED_ENTRY
            @test LK.ATOM_REF_COUNT(@atomic p.references) == refs + 1
            @test LK.Sfilter_close(ar) == 0
        end
        @test ar.status == LK.AR_CLOSED_ENTRY
        @test LK.ATOM_REF_COUNT(@atomic p.references) == refs
        LK.PL_unregister_atom(ld.atoms, ar.symbol, ld)
    end
end

@testset "archive4pl.c: a collected archive blob frees its record ($LK_TERM_IMPL)" begin
    gd, ld = _ar_db()
    fid = LK.PL_open_foreign_frame(ld)
    ar = LK.archive_wrapper_init_value(ld)
    @test LK.unify_archive(ld, LK.PL_new_term_ref(ld), ar)
    @test LK.isAtomW(ar.symbol) && gd.archives[ar.serial] === ar
    @atomic ld.atoms_unregistering = 0
    @test LK.pl_garbage_collect_atoms(gd, ld) === true
    @test gd.archives[ar.serial] === ar && !ar.agc          # the term holds it
    LK.PL_discard_foreign_frame(ld, fid)
    @atomic ld.atoms_unregistering = 0
    @test LK.pl_garbage_collect_atoms(gd, ld) === true
    @test gd.archives[ar.serial] === nothing && ar.agc
    br = LK.archive_wrapper_init_value(ld)
    @test LK.unify_archive(ld, LK.PL_new_term_ref(ld), br)
    @test br.serial != ar.serial                            # a number is given out once
end

@testset "pcre4pl.c acquire_pcre notes the blob's atom ($LK_TERM_IMPL)" begin
    re = LK.re_init_data("a")
    LK.acquire_pcre(re, LK.word(1234))
    @test re.symbol == 1234
    @test LK.re_copy_for_match(re).symbol == 1234
end

@testset "memfile.c compare_memfile_symbols orders by age ($LK_TERM_IMPL)" begin
    _, ld = _ar_db()
    words = LK.word[]
    for _ in 1:2
        h = LK.PL_new_term_ref(ld)
        ctx = LK.control_t{_AR}(0, UInt(0), nothing)
        @test LK.pl_new_memory_file_1_va(ld, h, 1, ctx) == true
        push!(words, LK._deref_loc(ld, -(h + 1))[2])
    end
    @test LK.compare_memfile_symbols(ld, words[1], words[2]) == -1
    @test LK.compare_memfile_symbols(ld, words[2], words[1]) == 1
    @test LK.compare_memfile_symbols(ld, words[1], words[1]) == 0
end
