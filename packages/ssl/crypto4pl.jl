# UPSTREAM: swipl-devel packages/ssl/crypto4pl.c @ 5c57311a9f8c
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2025, SWI-Prolog Foundation
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/ssl C port (Phase 1)
#
# S13SSL1, S13SSL2 (hashing, streams, HKDF): the foreign library crypto4pl (library(crypto)): libcrypto
# (OpenSSL 3) through ccall. In the C's order: the random bytes, the hash contexts and streams, the PBKDF2
# and bcrypt password hashes (S13SSL4), HKDF, the signatures, RSA and the ciphers, and from S13SSL5 the modular inverse,
# primes, elliptic curves and `crypto_set_debug`, with their registrations.
#
# The differences from upstream, cited by number below:
# (1) the engine is an argument of everything that makes terms or raises errors.
# (2) the C statics (atoms, functors) do not exist: an atom or functor is made where it is used.
# (3) the payload of a `<crypto_hash_context>` blob is a number: the database keeps the context in
#     `PL_global_data.crypto_hash_contexts`, where the C copies the pointer. Each blob has a number of its own, so the
#     release of one blob does not free the context another blob or a stream still holds: the libcrypto objects are freed
#     by the finalizer of the context. A `<crypto_curve>` blob holds a number too (`PL_global_data.crypto_curves`);
#     its curve is freed by the blob's release.
# (4) there is no `magic` (the Julia type is the check). The `acquire` hook of a blob type gets the payload (a number,
#     see (3)) and not the database, so `acquire_hash_context` and `acquire_curve` are no hooks here: `unify_hash_context`
#     and `unify_curve` call them once the blob is made.
# (5) libcrypto is OpenSSL 3, so only the C's `USE_EVP_API` arms exist.

# No upstream twin: C's `PBKDF2_DIGEST_LEN`.
const PBKDF2_DIGEST_LEN = 64

# PORT: crypto4pl.c pl_crypto_n_random_bytes
# DIVERGES: (1).
"`crypto_n_random_bytes(+N, -Bytes)`: N random bytes of libcrypto as a list of codes (crypto4pl.c)."
function pl_crypto_n_random_bytes(
    ld::PL_local_data{T}, tn::term_t, tout::term_t
)::foreign_t where {T}
    len = PL_get_size_ex(ld, tn)
    len === nothing && return FFALSE
    len > typemax(Cint) &&
        return PL_domain_error(ld, "random_bytes_length", tn) ? FTRUE : FFALSE
    buffer = Libc.malloc((len != 0 ? len : 1) % Csize_t)
    if buffer == C_NULL
        PL_resource_error(ld, "memory")
        return FFALSE
    end
    if ccall((:RAND_bytes, libcrypto), Cint, (Ptr{UInt8}, Cint), buffer, len % Cint) != 1
        Libc.free(buffer)
        raise_ssl_error(ld, ERR_get_error())
        return FFALSE
    end
    bytes = copy(unsafe_wrap(Vector{UInt8}, Ptr{UInt8}(buffer), len))
    Libc.free(buffer)
    rc = PL_unify_chars(ld, tout, Int(PL_CODE_LIST) | Int(REP_ISO_LATIN_1), len, bytes)
    return rc ? FTRUE : FFALSE
end

#                  ******************************
#                  *           HASHING          *
#                  ******************************

# PORT: crypto4pl.c hash_context as crypto_hash_context
# DIVERGES: (4), (5). It is also the record of the hash stream over it (packages/clib/hash_stream.jl has the same shape):
# `parent_stream` and `hash_stream` are `nothing` where the C has NULL.
"The context of a running hash or HMAC, and of the filter stream that feeds it."
mutable struct crypto_hash_context <: AbstractSfilter
    encoding::Int                               # REP_UTF8 or REP_ISO_LATIN_1
    algorithm::Ptr{Cvoid}                       # const EVP_MD *
    parent_stream::Union{Nothing, IOSTREAM}     # original stream
    hash_stream::Union{Nothing, IOSTREAM}
    parent_encoding::IOENC
    close_parent::Bool
    ctx::Ptr{Cvoid}                             # EVP_MD_CTX *
    mac::Ptr{Cvoid}                             # EVP_MAC *
    mac_ctx::Ptr{Cvoid}                         # EVP_MAC_CTX *
    mac_key::Union{Nothing, Vector{UInt8}}
    atom::word                                  # atom_t of its blob
    atoms::Union{Nothing, atoms_t}              # the table of `atom`, for the stream's close
end

# ORIGINAL: the C's `malloc` and `memset` of a context, and the finalizer that stands for its release (3).
"A new context with every field zero."
function new_crypto_hash_context()::crypto_hash_context
    c = crypto_hash_context(
        0, C_NULL, nothing, nothing, ENC_UNKNOWN, false, C_NULL, C_NULL, C_NULL, nothing,
        word(0), nothing
    )
    return finalizer(free_crypto_hash_context, c)
end

# PORT: crypto4pl.c free_crypto_hash_context
# DIVERGES: (3); the pointers are cleared, so a second call frees nothing; the key is the garbage collector's.
"Free the libcrypto objects of `c` (crypto4pl.c)."
function free_crypto_hash_context(c::crypto_hash_context)::Nothing
    ccall((:EVP_MD_CTX_free, libcrypto), Cvoid, (Ptr{Cvoid},), c.ctx)
    ccall((:EVP_MAC_free, libcrypto), Cvoid, (Ptr{Cvoid},), c.mac)
    ccall((:EVP_MAC_CTX_free, libcrypto), Cvoid, (Ptr{Cvoid},), c.mac_ctx)
    c.ctx = C_NULL
    c.mac = C_NULL
    c.mac_ctx = C_NULL
    return nothing
end

# ORIGINAL: the tables of (3) belong to the database, so all threads add to them; the C's blobs hold pointers and share
# nothing. One lock guards both.
const crypto_handles_lock = ReentrantLock()

# ORIGINAL: see above.
"Add `x` to `table`: its number, which no other thread gets."
function crypto_handle_add!(
    table::Vector{Union{Nothing, AbstractSfilter}}, x::AbstractSfilter
)::Int
    return lock(crypto_handles_lock) do
        push!(table, x)
        length(table)
    end
end

# ORIGINAL: see above.
"What has number `n` in `table`, or `nothing` when it was released."
function crypto_handle(
    table::Vector{Union{Nothing, AbstractSfilter}}, n::Int
)::Union{Nothing, AbstractSfilter}
    return lock(crypto_handles_lock) do
        table[n]
    end
end

# ORIGINAL: see above.
"Empty place `n` of `table`: what it held."
function crypto_handle_release!(
    table::Vector{Union{Nothing, AbstractSfilter}}, n::Int
)::Union{Nothing, AbstractSfilter}
    return lock(crypto_handles_lock) do
        x = table[n]
        table[n] = nothing
        x
    end
end

# ORIGINAL: the read of the pointer in the blob's data (3).
"The number in the 8 bytes `b` of a `crypto_hash_context` blob."
function crypto_hash_blob_number(b::Vector{UInt8})::Int
    n = 0
    for i in 1:8
        n = (n << 8) | Int(b[i])
    end
    return n
end

# ORIGINAL: the same read for the hooks, which get the atom word.
"The number of the blob atom `aref`."
function crypto_hash_number_of_atom(gd::PL_global_data{T}, aref::word)::Int where {T}
    return crypto_hash_blob_number(PL_blob_data(gd.atoms, aref)[1]::Vector{UInt8})
end

# PORT: crypto4pl.c release_hash_context
# DIVERGES: (3): only the database's reference is dropped.
"The `release` hook (crypto4pl.c)."
function release_hash_context(ld::PL_local_data{T}, aref::word)::Bool where {T}
    gd = _query_gd(ld)
    n = crypto_hash_number_of_atom(gd, aref)
    ssl_deb(4, "Releasing PL_CRYPTO_HASH_CONTEXT $n\n", crypto_debug_level)
    crypto_handle_release!(gd.crypto_hash_contexts, n)
    return true
end

# PORT: crypto4pl.c acquire_hash_context
# DIVERGES: (4): the context is the argument.
"Note in `c` the atom of its blob (crypto4pl.c)."
function acquire_hash_context(c::crypto_hash_context, atoms::atoms_t, atom::word)::Nothing
    c.atom = atom
    c.atoms = atoms
    return nothing
end

# PORT: crypto4pl.c compare_hash_context
# DIVERGES: (3): the order of the numbers, where the C orders the addresses.
"The `compare` hook (crypto4pl.c)."
function compare_hash_context(ld::PL_local_data{T}, a::word, b::word)::Int where {T}
    gd = _query_gd(ld)
    return cmp(crypto_hash_number_of_atom(gd, a), crypto_hash_number_of_atom(gd, b))
end

# PORT: crypto4pl.c write_hash_context
# DIVERGES: (3): `%p` prints the number.
"The `write` hook: `<crypto_hash_context>(0x...)` (crypto4pl.c)."
function write_hash_context(
    ld::PL_local_data{T}, s::IOSTREAM, aref::word, flags::Int
)::Bool where {T}
    n = crypto_hash_number_of_atom(_query_gd(ld), aref)
    return Sfprintf(s, "<crypto_hash_context>(%p)", n) >= 0
end

# PORT: crypto4pl.c crypto_hash_context_type
# DIVERGES: (4).
"The blob type of a hash context (crypto4pl.c)."
const crypto_hash_context_type = PL_blob_t(
    UInt32(0), "crypto_hash_context", release_hash_context, compare_hash_context,
    write_hash_context, nothing, nothing, nothing
)

# PORT: crypto4pl.c unify_hash_context
# DIVERGES: (3).
"Unify `tcontext` with a blob for `context`; else free it and `uninstantiation_error` (crypto4pl.c)."
function unify_hash_context(
    ld::PL_local_data{T}, tcontext::term_t, context::crypto_hash_context
)::Bool where {T}
    gd = _query_gd(ld)
    n = crypto_handle_add!(gd.crypto_hash_contexts, context)
    bytes = collect(reinterpret(UInt8, UInt64[hton(UInt64(n))]))
    if PL_unify_blob(ld, tcontext, bytes, length(bytes), crypto_hash_context_type)
        acquire_hash_context(context, ld.atoms, _deref_loc(ld, -(tcontext + 1))[2])
        return true
    end

    crypto_handle_release!(gd.crypto_hash_contexts, n)
    free_crypto_hash_context(context)

    if PL_exception(ld, 0) == 0
        return PL_uninstantiation_error(ld, tcontext)
    end
    return false
end

# PORT: crypto4pl.c get_hash_context
# DIVERGES: (3); the context is returned, `nothing` for the C's `false`.
"The context of the blob in `tcontext`; else `type_error(crypto_hash_context, _)` (crypto4pl.c)."
function get_hash_context(
    ld::PL_local_data{T}, tcontext::term_t
)::Union{Nothing, crypto_hash_context} where {T}
    r = PL_get_blob(ld, tcontext)
    if r !== nothing && r[3] === crypto_hash_context_type
        c = crypto_handle(_query_gd(ld).crypto_hash_contexts, crypto_hash_blob_number(r[1]))
        c === nothing || return c::crypto_hash_context
    end
    PL_type_error(ld, "crypto_hash_context", tcontext)
    return nothing
end

# PORT: crypto4pl.c get_hash_algorithm as crypto_get_hash_algorithm
# DIVERGES: (2): the atom is given as its text; the table is a chain of tests; C_NULL for the C's `FALSE`.
"The `EVP_MD` the text `name` names, or `C_NULL` (crypto4pl.c)."
function crypto_get_hash_algorithm(name::String)::Ptr{Cvoid}
    name == "md5" && return ccall((:EVP_md5, libcrypto), Ptr{Cvoid}, ())
    name == "ripemd160" && return ccall((:EVP_ripemd160, libcrypto), Ptr{Cvoid}, ())
    name == "blake2s256" && return ccall((:EVP_blake2s256, libcrypto), Ptr{Cvoid}, ())
    name == "blake2b512" && return ccall((:EVP_blake2b512, libcrypto), Ptr{Cvoid}, ())
    name == "sha3_224" && return ccall((:EVP_sha3_224, libcrypto), Ptr{Cvoid}, ())
    name == "sha3_256" && return ccall((:EVP_sha3_256, libcrypto), Ptr{Cvoid}, ())
    name == "sha3_384" && return ccall((:EVP_sha3_384, libcrypto), Ptr{Cvoid}, ())
    name == "sha3_512" && return ccall((:EVP_sha3_512, libcrypto), Ptr{Cvoid}, ())
    name == "sha1" && return ccall((:EVP_sha1, libcrypto), Ptr{Cvoid}, ())
    name == "sha224" && return ccall((:EVP_sha224, libcrypto), Ptr{Cvoid}, ())
    name == "sha256" && return ccall((:EVP_sha256, libcrypto), Ptr{Cvoid}, ())
    name == "sha384" && return ccall((:EVP_sha384, libcrypto), Ptr{Cvoid}, ())
    name == "sha512" && return ccall((:EVP_sha512, libcrypto), Ptr{Cvoid}, ())
    return C_NULL
end

# PORT: crypto4pl.c get_text_representation
# DIVERGES: the representation is returned, `nothing` for the C's `false`.
"The representation flag of the encoding atom in `t`: `octet`, `utf8` or `text` (crypto4pl.c)."
function get_text_representation(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Int} where {T}
    a = PL_get_atom_ex(ld, t)
    a === nothing && return nothing
    name = _atom_name(a)
    name == "octet" && return Int(REP_ISO_LATIN_1)
    name == "utf8" && return Int(REP_UTF8)
    name == "text" && return Int(REP_MB)
    PL_domain_error(ld, "encoding", t)
    return nothing
end

# PORT: crypto4pl.c hash_options_spec
"The options of `'_crypto_context_new'/2` (crypto4pl.c)."
const hash_options_spec = (
    PL_option_t(:algorithm, OPT_TERM), PL_option_t(:hmac, OPT_TERM),
    PL_option_t(:close_parent, OPT_BOOL), PL_option_t(:encoding, OPT_TERM)
)

# PORT: crypto4pl.c hash_options
# DIVERGES: the C raises a second `domain_error` after a failed encoding. It has no effect: `PL_error` does not overrule a
# pending exception.
"Read the options into `result` (crypto4pl.c); `close_parent` is false unless given, as upstream's `memset` leaves it."
function hash_options(
    ld::PL_local_data{T}, options::term_t, result::crypto_hash_context
)::Bool where {T}
    result.encoding = Int(REP_UTF8)                                  # defaults
    result.algorithm = ccall((:EVP_sha256, libcrypto), Ptr{Cvoid}, ())
    vals = PL_scan_options(ld, options, 0, "hash_option", hash_options_spec)
    vals === nothing && return false
    algorithm, hmac, close_parent, encoding = vals[1], vals[2], vals[3], vals[4]
    close_parent === nothing || (result.close_parent = close_parent::Bool)
    if algorithm !== nothing
        a = PL_get_atom_ex(ld, algorithm::Int)
        a === nothing && return false
        result.algorithm = crypto_get_hash_algorithm(_atom_name(a))
        result.algorithm == C_NULL &&
            return PL_domain_error(ld, "algorithm", algorithm::Int)
    end
    if hmac !== nothing
        key = PL_get_nchars(
            ld, hmac::Int, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)
        )
        key === nothing && return false
        result.mac_key = key[2][1:key[1]]
    end
    if encoding !== nothing
        rep = get_text_representation(ld, encoding::Int)
        rep === nothing && return false
        result.encoding = rep == Int(REP_UTF8) ? Int(REP_UTF8) : Int(REP_ISO_LATIN_1)
    end
    return true
end

# ORIGINAL: OpenSSL's `OSSL_PARAM` (core.h).
struct OSSL_PARAM
    key::Ptr{UInt8}
    data_type::Cuint
    data::Ptr{Cvoid}
    data_size::Csize_t
    return_size::Csize_t
end

# PORT: crypto4pl.c pl_crypto_hash_context_new
# DIVERGES: (1), (5); no `resource_error(memory)` (the garbage collector's).
"`'_crypto_context_new'(-Context, +Options)`: a new hash or HMAC context (crypto4pl.c)."
function pl_crypto_hash_context_new(
    ld::PL_local_data{T}, tcontext::term_t, options::term_t
)::foreign_t where {T}
    context = new_crypto_hash_context()
    hash_options(ld, options, context) || return FFALSE
    key = context.mac_key
    if key !== nothing
        context.mac = ccall(
            (:EVP_MAC_fetch, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid}, Cstring, Cstring),
            C_NULL, "HMAC", C_NULL
        )
        context.mac == C_NULL && return FFALSE
        context.mac_ctx = ccall(
            (:EVP_MAC_CTX_new, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), context.mac
        )
        context.mac_ctx == C_NULL && return FFALSE
        pname = Vector{UInt8}(codeunits("digest\0"))
        mdname = ccall(
            (:EVP_MD_get0_name, libcrypto), Ptr{UInt8}, (Ptr{Cvoid},), context.algorithm
        )
        GC.@preserve pname key begin
            params = OSSL_PARAM[
                ccall(
                    (:OSSL_PARAM_construct_utf8_string, libcrypto), OSSL_PARAM,
                    (Ptr{UInt8}, Ptr{UInt8}, Csize_t), pointer(pname), mdname, 0
                ),
                ccall((:OSSL_PARAM_construct_end, libcrypto), OSSL_PARAM, ())
            ]
            ok = ccall(
                (:EVP_MAC_init, libcrypto), Cint,
                (Ptr{Cvoid}, Ptr{UInt8}, Csize_t, Ptr{OSSL_PARAM}),
                context.mac_ctx, pointer(key), length(key), params
            )
        end
        ok == 0 && return FFALSE
    end
    if context.mac_ctx == C_NULL
        context.ctx = ccall((:EVP_MD_CTX_new, libcrypto), Ptr{Cvoid}, ())
        ccall(
            (:EVP_DigestInit_ex, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
            context.ctx, context.algorithm, C_NULL
        ) == 0 && return FFALSE
    end
    return unify_hash_context(ld, tcontext, context) ? FTRUE : FFALSE
end

# PORT: crypto4pl.c pl_crypto_hash_context_copy
# DIVERGES: (1), (5); `rc` is true in the `USE_EVP_API` arm whatever the digest copy answered, so it is not kept.
"`'_crypto_hash_context_copy'(+Context0, -Context)` (crypto4pl.c)."
function pl_crypto_hash_context_copy(
    ld::PL_local_data{T}, tin::term_t, tout::term_t
)::foreign_t where {T}
    cin = get_hash_context(ld, tin)
    cin === nothing && return FFALSE
    out = new_crypto_hash_context()
    out.encoding = cin.encoding
    out.algorithm = cin.algorithm
    key = cin.mac_key
    key === nothing || (out.mac_key = copy(key))
    rc = false                                          # no copy yet: neither a digest nor a MAC
    if cin.ctx != C_NULL
        out.ctx = ccall((:EVP_MD_CTX_new, libcrypto), Ptr{Cvoid}, ())
        ccall(
            (:EVP_DigestInit_ex, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
            out.ctx, out.algorithm, C_NULL
        ) == 0 && return FFALSE
        rc =
            ccall(
                (:EVP_MD_CTX_copy_ex, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}),
                out.ctx, cin.ctx
            ) != 0
    end
    out.mac = cin.mac
    if cin.mac != C_NULL
        ccall((:EVP_MAC_up_ref, libcrypto), Cint, (Ptr{Cvoid},), cin.mac)
        rc = true
    end
    if cin.mac_ctx != C_NULL
        out.mac_ctx = ccall(
            (:EVP_MAC_CTX_dup, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), cin.mac_ctx
        )
    end
    return unify_hash_context(ld, tout, out) && rc ? FTRUE : FFALSE
end

# PORT: crypto4pl.c hash_append as crypto_hash_append
# DIVERGES: (5); the data are `data[1:size]`.
"Add `size` bytes of `data` to the running hash; libcrypto's answer (crypto4pl.c)."
function crypto_hash_append(
    context::crypto_hash_context, data::Vector{UInt8}, size::Int
)::Int
    if context.mac_ctx != C_NULL
        return Int(
            ccall(
                (:EVP_MAC_update, libcrypto), Cint, (Ptr{Cvoid}, Ptr{UInt8}, Csize_t),
                context.mac_ctx, data, size
            )
        )
    end
    return Int(
        ccall(
            (:EVP_DigestUpdate, libcrypto), Cint, (Ptr{Cvoid}, Ptr{UInt8}, Csize_t),
            context.ctx, data, size
        )
    )
end

# PORT: crypto4pl.c pl_crypto_update_hash_context
# DIVERGES: (1).
"`'_crypto_update_hash_context'(+Data, +Context)` (crypto4pl.c)."
function pl_crypto_update_hash_context(
    ld::PL_local_data{T}, from::term_t, tcontext::term_t
)::foreign_t where {T}
    context = get_hash_context(ld, tcontext)
    context === nothing && return FFALSE
    r = PL_get_nchars(
        ld, from,
        UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION | context.encoding)
    )
    r === nothing && return FFALSE
    datalen, data = r
    return crypto_hash_append(context, data, datalen) != 0 ? FTRUE : FFALSE
end

# PORT: crypto4pl.c pl_crypto_hash_context_hash
# DIVERGES: (1), (5).
"`'_crypto_hash_context_hash'(+Context, -Codes)`: finish the context and give its digest (crypto4pl.c)."
function pl_crypto_hash_context_hash(
    ld::PL_local_data{T}, tcontext::term_t, hash::term_t
)::foreign_t where {T}
    context = get_hash_context(ld, tcontext)
    context === nothing && return FFALSE
    digest = zeros(UInt8, 64)                                       # EVP_MAX_MD_SIZE
    len = 0
    if context.mac_ctx != C_NULL
        outl = Ref{Csize_t}(0)
        ccall(
            (:EVP_MAC_final, libcrypto), Cint,
            (Ptr{Cvoid}, Ptr{UInt8}, Ref{Csize_t}, Csize_t),
            context.mac_ctx, digest, outl, 64
        )
        len = Int(outl[])
    else
        ulen = Ref{Cuint}(0)
        ccall(
            (:EVP_DigestFinal_ex, libcrypto), Cint, (Ptr{Cvoid}, Ptr{UInt8}, Ref{Cuint}),
            context.ctx, digest, ulen
        )
        len = Int(ulen[])
    end
    return PL_unify_list_ncodes(ld, hash, len, digest) ? FTRUE : FFALSE
end

#                  ******************************
#                  *     HASHES ON STREAMS      *
#                  ******************************

# PORT: crypto4pl.c hash_read as Sfilter_read
"Read from the original stream and hash what was read (crypto4pl.c)."
function Sfilter_read(
    ctx::crypto_hash_context, mem::Vector{UInt8}, from::Int, size::Int
)::Int
    buf = Vector{UInt8}(undef, size)
    rd = Sfread(buf, 1, size, ctx.parent_stream::IOSTREAM)
    if rd >= 0
        crypto_hash_append(ctx, buf, rd)
        copyto!(mem, from, buf, 1, rd)
    end
    return rd
end

# PORT: crypto4pl.c hash_write as Sfilter_write
"Hash the bytes and write them to the original stream (crypto4pl.c)."
function Sfilter_write(
    ctx::crypto_hash_context, mem::Vector{UInt8}, from::Int, size::Int
)::Int
    crypto_hash_append(ctx, mem[from:(from + size - 1)], size)
    written = Sfwrite(mem, from, 1, size, ctx.parent_stream::IOSTREAM)
    written == size || return -1                            # error on parent stream
    return size
end

# PORT: crypto4pl.c hash_control as Sfilter_control
"Allow a change of encoding; pass every other action to the original stream (crypto4pl.c)."
function Sfilter_control(ctx::crypto_hash_context, op::Int, arg)::Int
    op == SIO_SETENCODING && return 0                       # allow switching encoding
    rc = S_control(ctx.parent_stream::IOSTREAM, op, arg)
    return rc == SCONTROL_NONE ? -1 : rc
end

# PORT: crypto4pl.c hash_close as Sfilter_close
"Restore the original stream, and close it with `close_parent` (crypto4pl.c)."
function Sfilter_close(ctx::crypto_hash_context)::Int
    rc = 0
    s = ctx.parent_stream::IOSTREAM
    s.encoding = ctx.parent_encoding
    s.upstream === nothing || Sset_filter(s, nothing)
    ctx.close_parent && (rc = Sclose(s))
    ctx.parent_stream = nothing                             # context is owned by its blob
    ctx.hash_stream = nothing
    atoms = ctx.atoms
    atoms === nothing || PL_unregister_atom(atoms, ctx.atom)    # see pl_crypto_open_hash_stream
    return rc
end

# PORT: crypto4pl.c COPY_FLAGS as CRYPTO_COPY_FLAGS
"The flags a hash stream takes over from the original stream."
const CRYPTO_COPY_FLAGS =
    SIO_INPUT | SIO_OUTPUT | SIO_TEXT | SIO_REPXML | SIO_REPPL | SIO_RECORDPOS

# PORT: crypto4pl.c pl_crypto_open_hash_stream
# DIVERGES: (1). `Snew` does not fail.
"`'_crypto_open_hash_stream'(+OrgStream, -HashStream, +Context)`: a filter stream that hashes (crypto4pl.c)."
function pl_crypto_open_hash_stream(
    ld::PL_local_data{T}, org::term_t, new::term_t, tcontext::term_t
)::foreign_t where {T}
    context = get_hash_context(ld, tcontext)
    context === nothing && return FFALSE
    s = PL_get_stream_handle(ld, org)
    s === nothing && return FFALSE                          # Error
    context.parent_encoding = s.encoding
    context.parent_stream = s
    s2 = Snew(context, (s.flags & CRYPTO_COPY_FLAGS) | SIO_FBUF, Sfilterfunctions)
    s2.encoding = s.encoding
    s.encoding = ENC_OCTET
    context.hash_stream = s2
    if PL_unify_stream(ld, new, s2)
        Sset_filter(s, s2)
        PL_release_stream(ld, s)
        # Increase atom reference count so that the context is not GCd until this session is complete
        PL_register_atom(ld.atoms, context.atom)
        return FTRUE
    end
    close_parent = context.close_parent

    context.close_parent = false                            # Sfilter_close restores s and
    PL_register_atom(ld.atoms, context.atom)                # unregisters the context atom
    Sclose(s2)
    context.close_parent = close_parent
    PL_release_stream(ld, s)
    return PL_uninstantiation_error(ld, new) ? FTRUE : FFALSE
end

# PORT: crypto4pl.c pl_crypto_stream_hash_context
# DIVERGES: (1).
"`'_crypto_stream_hash_context'(+Stream, -Context)`: the context of a hash stream (crypto4pl.c)."
function pl_crypto_stream_hash_context(
    ld::PL_local_data{T}, stream::term_t, tcontext::term_t
)::foreign_t where {T}
    s = PL_get_stream_handle(ld, stream)
    s === nothing && return FFALSE
    f = s.filter
    ctx = s.functions == Sfilterfunctions && f !== nothing ? f[] : nothing
    if !(ctx isa crypto_hash_context)
        PL_release_stream(ld, s)
        PL_type_error(ld, "hash_stream", stream)
        return FFALSE
    end
    rc = PL_unify_atom(ld, tcontext, _atom_value(ld, ctx.atom))
    PL_release_stream(ld, s)
    return rc ? FTRUE : FFALSE
end

# PORT: crypto4pl.c PBKDF2_MAX_ITERATIONS
const PBKDF2_MAX_ITERATIONS = 1 << 24                       # about 4 sec on a 2025 machine
# PORT: crypto4pl.c BCRYPT_MAX_COST
const BCRYPT_MAX_COST = 18                                  # about 15 sec on a 2025 machine

# PORT: crypto4pl.c pl_crypto_password_hash_pbkdf2
# DIVERGES: (1).
"`'_crypto_password_hash_pbkdf2'(+Password, +SaltBytes, +Iterations, -Digest)`: PBKDF2 with SHA-512 (crypto4pl.c)."
function pl_crypto_password_hash_pbkdf2(
    ld::PL_local_data{T}, tpw::term_t, tsalt::term_t, titer::term_t, tdigest::term_t
)::foreign_t where {T}
    pw = PL_get_nchars(
        ld, tpw, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION | REP_UTF8)
    )
    pw === nothing && return FFALSE
    salt = PL_get_nchars(ld, tsalt, UInt32(CVT_LIST))
    salt === nothing && return FFALSE
    iter = PL_get_integer_ex(ld, titer)
    iter === nothing && return FFALSE
    pwlen, pwbytes = pw
    saltlen, saltbytes = salt
    if iter < 1 || iter > PBKDF2_MAX_ITERATIONS
        return PL_domain_error(ld, "pbkdf2_iterations", titer) ? FTRUE : FFALSE
    end
    if pwlen > typemax(Cint) || saltlen > typemax(Cint)
        return PL_representation_error(ld, "length") ? FTRUE : FFALSE
    end
    digest = zeros(UInt8, PBKDF2_DIGEST_LEN)
    md = ccall((:EVP_sha512, libcrypto), Ptr{Cvoid}, ())
    rc = ccall(
        (:PKCS5_PBKDF2_HMAC, libcrypto), Cint,
        (Ptr{UInt8}, Cint, Ptr{UInt8}, Cint, Cint, Ptr{Cvoid}, Cint, Ptr{UInt8}),
        pwbytes, pwlen % Cint, saltbytes, saltlen % Cint, iter % Cint, md,
        PBKDF2_DIGEST_LEN, digest
    )
    rc == 1 || return raise_ssl_error(ld, ERR_get_error()) ? FTRUE : FFALSE
    return PL_unify_list_ncodes(ld, tdigest, PBKDF2_DIGEST_LEN, digest) ? FTRUE : FFALSE
end

# ORIGINAL: C's `BCRYPT_DIGEST_LEN`.
const BCRYPT_DIGEST_LEN = 7 + 22 + 31 + 1

# PORT: crypto4pl.c pl_crypto_password_hash_bcrypt
# DIVERGES: (1).
"`'_crypto_password_hash_bcrypt'(+Password, +Setting, -Hash)`: bcrypt (crypto4pl.c)."
function pl_crypto_password_hash_bcrypt(
    ld::PL_local_data{T}, tpw::term_t, tsetting::term_t, tdigest::term_t
)::foreign_t where {T}
    flags = UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION | REP_UTF8)
    pw = PL_get_nchars(ld, tpw, flags)
    pw === nothing && return FFALSE
    setting = PL_get_nchars(ld, tsetting, flags)
    setting === nothing && return FFALSE
    pwlen, pwbytes = pw
    settinglen, settingbytes = setting
    if any(iszero, view(pwbytes, 1:pwlen))                  # bcrypt stops at the first NUL
        return PL_domain_error(ld, "bcrypt_password", tpw) ? FTRUE : FFALSE
    end
    digit = i -> UInt8('0') <= settingbytes[i] <= UInt8('9')
    if settinglen >= 7 && settingbytes[1] == UInt8('$') && settingbytes[2] == UInt8('2') &&
        settingbytes[4] == UInt8('$') && digit(5) && digit(6) &&
        (settingbytes[5] - 0x30) * 10 + (settingbytes[6] - 0x30) > BCRYPT_MAX_COST
        return PL_domain_error(ld, "bcrypt_cost", tsetting) ? FTRUE : FFALSE
    end
    ret = _crypt_blowfish_rn(pwbytes[1:pwlen], settingbytes[1:settinglen])
    ret === nothing &&
        return PL_domain_error(ld, "setting", tsetting) ? FTRUE : FFALSE
    rc = PL_unify_chars(
        ld, tdigest, PL_ATOM | Int(REP_UTF8), BCRYPT_DIGEST_LEN - 1, ret
    )
    return rc ? FTRUE : FFALSE
end

# ORIGINAL: OpenSSL's `EVP_PKEY_HKDF` (obj_mac.h `NID_hkdf`).
const EVP_PKEY_HKDF = 1036

# PORT: crypto4pl.c pl_crypto_data_hkdf
# DIVERGES: (1), (5) (HKDF is there, so no `ssl_missing`); the culprit of `domain_error(algorithm, _)` is
# the atom.
"`'_crypto_data_hkdf'(+Data, +SaltBytes, +Info, +Algorithm, +Encoding, +Length, -Bytes)`: HKDF (crypto4pl.c)."
function pl_crypto_data_hkdf(
    ld::PL_local_data{T}, tkey::term_t, tsalt::term_t, tinfo::term_t, talg::term_t,
    tencoding::term_t, toutlen::term_t, tout::term_t
)::foreign_t where {T}
    s = PL_get_nchars(ld, tsalt, UInt32(CVT_LIST))
    s === nothing && return FFALSE
    outlen = PL_get_size_ex(ld, toutlen)
    outlen === nothing && return FFALSE
    a_algorithm = PL_get_atom_ex(ld, talg)
    a_algorithm === nothing && return FFALSE
    rep = get_text_representation(ld, tencoding)
    rep === nothing && return FFALSE
    k = PL_get_nchars(
        ld, tkey, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION | rep)
    )
    k === nothing && return FFALSE
    i = PL_get_nchars(
        ld, tinfo, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)
    )
    i === nothing && return FFALSE
    alg = crypto_get_hash_algorithm(_atom_name(a_algorithm))
    alg == C_NULL &&
        return PL_domain_error(ld, "algorithm", talg) ? FTRUE : FFALSE
    saltlen, salt = s
    keylen, key = k
    infolen, info = i
    out = Ptr{UInt8}(Libc.malloc(outlen % Csize_t))
    if out == C_NULL
        PL_resource_error(ld, "memory")
        return FFALSE
    end
    olen = Ref{Csize_t}(outlen % Csize_t)
    pctx = ccall(
        (:EVP_PKEY_CTX_new_id, libcrypto), Ptr{Cvoid}, (Cint, Ptr{Cvoid}), EVP_PKEY_HKDF,
        C_NULL
    )
    ok =
        ccall((:EVP_PKEY_derive_init, libcrypto), Cint, (Ptr{Cvoid},), pctx) > 0 &&
        ccall(
            (:EVP_PKEY_CTX_set_hkdf_md, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), pctx,
            alg
        ) > 0 &&
        ccall(
            (:EVP_PKEY_CTX_set1_hkdf_salt, libcrypto), Cint,
            (Ptr{Cvoid}, Ptr{UInt8}, Cint), pctx, salt, saltlen % Cint
        ) > 0 &&
        ccall(
            (:EVP_PKEY_CTX_set1_hkdf_key, libcrypto), Cint,
            (Ptr{Cvoid}, Ptr{UInt8}, Cint), pctx, key, keylen % Cint
        ) > 0 &&
        ccall(
            (:EVP_PKEY_CTX_add1_hkdf_info, libcrypto), Cint,
            (Ptr{Cvoid}, Ptr{UInt8}, Cint), pctx, info, infolen % Cint
        ) > 0 &&
        ccall(
            (:EVP_PKEY_derive, libcrypto), Cint, (Ptr{Cvoid}, Ptr{UInt8}, Ref{Csize_t}),
            pctx, out, olen
        ) > 0
    ccall((:EVP_PKEY_CTX_free, libcrypto), Cvoid, (Ptr{Cvoid},), pctx)
    bytes = ok ? copy(unsafe_wrap(Vector{UInt8}, out, Int(olen[]))) : UInt8[]
    Libc.free(out)
    ok && return PL_unify_list_ncodes(ld, tout, length(bytes), bytes) ? FTRUE : FFALSE
    raise_ssl_error(ld, ERR_get_error())
    return FFALSE
end

#                  ******************************
#                  *       BIGNUMS & KEYS       *
#                  ******************************

# ORIGINAL: obj_mac.h `NID_X25519`, `NID_ED25519` (EVP_PKEY_X25519, EVP_PKEY_ED25519).
const EVP_PKEY_X25519 = 1034
const EVP_PKEY_ED25519 = 1087
# ORIGINAL: evp.h `EVP_PKEY_PUBLIC_KEY`, `EVP_PKEY_KEYPAIR`.
const EVP_PKEY_PUBLIC_KEY = 0x86
const EVP_PKEY_KEYPAIR = 0x87
# ORIGINAL: rsa.h (OpenSSL 3 has no `RSA_SSLV23_PADDING`).
const RSA_PKCS1_PADDING = 1
const RSA_NO_PADDING = 3
const RSA_PKCS1_OAEP_PADDING = 4
# PORT: crypto4pl.c RSA_MODE
const RSA_MODE = 0
# PORT: crypto4pl.c EVP_MODE
const EVP_MODE = 1
# PORT: crypto4pl.c CURVE25519_KEY_LEN
const CURVE25519_KEY_LEN = 32

# PORT: crypto4pl.c get_bn_arg
# DIVERGES: (1); the BIGNUM is returned (`C_NULL` for the text `-`), `nothing` where the C returns FALSE.
function get_bn_arg(
    ld::PL_local_data{T}, a::Int, t::term_t
)::Union{Nothing, Ptr{Cvoid}} where {T}
    arg = PL_new_term_ref(ld)
    arg == 0 && return nothing
    PL_get_arg(ld, a, t, arg) || return nothing
    hex = PL_get_chars(
        ld, arg, UInt32(CVT_ATOM | CVT_STRING | REP_ISO_LATIN_1 | CVT_EXCEPTION)
    )
    hex === nothing && return nothing
    bn = Ref{Ptr{Cvoid}}(C_NULL)
    if !(length(hex) >= 1 && hex[1] == UInt8('-') && (length(hex) == 1 || hex[2] == 0x00))
        text = push!(copy(hex), 0x00)
        ccall((:BN_hex2bn, libcrypto), Cint, (Ref{Ptr{Cvoid}}, Ptr{UInt8}), bn, text)
    end
    return bn[]
end

# ORIGINAL: `BN_free` of libcrypto (nothing for NULL).
BN_free(bn::Ptr{Cvoid})::Nothing = ccall((:BN_free, libcrypto), Cvoid, (Ptr{Cvoid},), bn)

# ORIGINAL: `OSSL_PARAM_BLD_push_BN` of libcrypto.
function OSSL_PARAM_BLD_push_BN(bld::Ptr{Cvoid}, key::String, bn::Ptr{Cvoid})::Bool
    return ccall(
        (:OSSL_PARAM_BLD_push_BN, libcrypto), Cint, (Ptr{Cvoid}, Cstring, Ptr{Cvoid}),
        bld, key, bn
    ) != 0
end

# ORIGINAL: the C's `EVP_PKEY_CTX_new_from_name(NULL, name, NULL)`, `EVP_PKEY_fromdata_init` and
# `EVP_PKEY_fromdata`: the key built from `params`, or `C_NULL` when either call fails.
function EVP_PKEY_fromdata_(
    ctx::Ptr{Cvoid}, selection::Int, params::Ptr{Cvoid}
)::Ptr{Cvoid}
    if ccall((:EVP_PKEY_fromdata_init, libcrypto), Cint, (Ptr{Cvoid},), ctx) <= 0
        return C_NULL
    end
    key = Ref{Ptr{Cvoid}}(C_NULL)
    if ccall(
        (:EVP_PKEY_fromdata, libcrypto), Cint,
        (Ptr{Cvoid}, Ref{Ptr{Cvoid}}, Cint, Ptr{Cvoid}), ctx, key, selection, params
    ) <= 0
        ccall((:EVP_PKEY_free, libcrypto), Cvoid, (Ptr{Cvoid},), key[])
        return C_NULL
    end
    return key[]
end

# PORT: crypto4pl.c recover_ec
# DIVERGES: (1), (5); the EVP_PKEY is returned, `nothing` where the C returns FALSE.
function recover_ec(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Ptr{Cvoid}} where {T}
    tcurve = PL_new_term_ref(ld)
    pubkey = PL_new_term_ref(ld)
    (tcurve != 0 && pubkey != 0) || return nothing
    PL_get_arg(ld, 3, t, tcurve) || return nothing
    curve = PL_get_chars(ld, tcurve, UInt32(CVT_ATOM | CVT_STRING | CVT_EXCEPTION))
    curve === nothing && return nothing
    PL_get_arg(ld, 2, t, pubkey) || return nothing
    codes = PL_get_nchars(
        ld, pubkey, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)
    )
    codes === nothing && return nothing
    codes_len, codes_bytes = codes
    privkey = get_bn_arg(ld, 1, t)
    privkey === nothing && return nothing

    params = C_NULL
    ctx = C_NULL
    key = C_NULL
    curve_text = push!(copy(curve), 0x00)
    bld = ccall((:OSSL_PARAM_BLD_new, libcrypto), Ptr{Cvoid}, ())
    if bld != C_NULL &&
        ccall(
            (:OSSL_PARAM_BLD_push_utf8_string, libcrypto), Cint,
            (Ptr{Cvoid}, Cstring, Ptr{UInt8}, Csize_t), bld, "group", curve_text, 0
        ) != 0 &&
        ccall(
            (:OSSL_PARAM_BLD_push_octet_string, libcrypto), Cint,
            (Ptr{Cvoid}, Cstring, Ptr{UInt8}, Csize_t), bld, "pub", codes_bytes, codes_len
        ) != 0 &&
        (privkey == C_NULL || OSSL_PARAM_BLD_push_BN(bld, "priv", privkey))
        params = ccall(
            (:OSSL_PARAM_BLD_to_param, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), bld
        )
        if params != C_NULL
            ctx = ccall(
                (:EVP_PKEY_CTX_new_from_name, libcrypto), Ptr{Cvoid},
                (Ptr{Cvoid}, Cstring, Ptr{Cvoid}), C_NULL, "EC", C_NULL
            )
            if ctx != C_NULL
                selection = privkey != C_NULL ? EVP_PKEY_KEYPAIR : EVP_PKEY_PUBLIC_KEY
                key = EVP_PKEY_fromdata_(ctx, Int(selection), params)
            end
        end
    end
    key == C_NULL && raise_ssl_error(ld, ERR_get_error())
    ccall((:EVP_PKEY_CTX_free, libcrypto), Cvoid, (Ptr{Cvoid},), ctx)
    ccall((:OSSL_PARAM_free, libcrypto), Cvoid, (Ptr{Cvoid},), params)
    ccall((:OSSL_PARAM_BLD_free, libcrypto), Cvoid, (Ptr{Cvoid},), bld)
    BN_free(privkey)
    return key == C_NULL ? nothing : key
end

# PORT: crypto4pl.c recover_rsa
# DIVERGES: (1), (5); the EVP_PKEY is returned, `nothing` where the C returns FALSE; what a failure leaves is freed
# once, and the BIGNUMs are freed when the call ends.
function recover_rsa(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Ptr{Cvoid}} where {T}
    bns = Ptr{Cvoid}[]                                      # n, e, d, p, q, dmp1, dmq1, iqmp
    for a in 1:8
        bn = get_bn_arg(ld, a, t)
        if bn === nothing
            foreach(BN_free, bns)
            return nothing
        end
        push!(bns, bn)
    end
    key = recover_rsa_params(ld, bns)
    foreach(BN_free, bns)
    return key
end

# ORIGINAL: the body of recover_rsa's `if` over the eight BIGNUMs.
function recover_rsa_params(
    ld::PL_local_data{T}, bns::Vector{Ptr{Cvoid}}
)::Union{Nothing, Ptr{Cvoid}} where {T}
    n, e, d, p, q, dmp1, dmq1, iqmp = bns
    ctx = ccall(
        (:EVP_PKEY_CTX_new_from_name, libcrypto), Ptr{Cvoid},
        (Ptr{Cvoid}, Cstring, Ptr{Cvoid}), C_NULL, "RSA", C_NULL
    )
    bld = ctx == C_NULL ? C_NULL : ccall((:OSSL_PARAM_BLD_new, libcrypto), Ptr{Cvoid}, ())
    if bld == C_NULL
        ccall((:EVP_PKEY_CTX_free, libcrypto), Cvoid, (Ptr{Cvoid},), ctx)
        raise_ssl_error(ld, ERR_get_error())
        return nothing
    end
    if !(
            OSSL_PARAM_BLD_push_BN(bld, "n", n) && OSSL_PARAM_BLD_push_BN(bld, "e", e) &&
            OSSL_PARAM_BLD_push_BN(bld, "d", d)
        ) ||
        (
            (p != C_NULL || q != C_NULL) &&
            !(
                OSSL_PARAM_BLD_push_BN(bld, "rsa-factor1", p) &&
                OSSL_PARAM_BLD_push_BN(bld, "rsa-factor2", q)
            )
        ) ||
        (
            (dmp1 != C_NULL || dmq1 != C_NULL || iqmp != C_NULL) &&
            !(
                OSSL_PARAM_BLD_push_BN(bld, "rsa-exponent1", dmp1) &&
                OSSL_PARAM_BLD_push_BN(bld, "rsa-exponent2", dmq1) &&
                OSSL_PARAM_BLD_push_BN(bld, "rsa-coefficient1", iqmp)
            )
        )
        ccall((:OSSL_PARAM_BLD_free, libcrypto), Cvoid, (Ptr{Cvoid},), bld)
        ccall((:EVP_PKEY_CTX_free, libcrypto), Cvoid, (Ptr{Cvoid},), ctx)
        raise_ssl_error(ld, ERR_get_error())
        return nothing
    end
    params = ccall((:OSSL_PARAM_BLD_to_param, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), bld)
    ccall((:OSSL_PARAM_BLD_free, libcrypto), Cvoid, (Ptr{Cvoid},), bld)
    if params == C_NULL
        ccall((:EVP_PKEY_CTX_free, libcrypto), Cvoid, (Ptr{Cvoid},), ctx)
        raise_ssl_error(ld, ERR_get_error())
        return nothing
    end
    key = EVP_PKEY_fromdata_(ctx, Int(EVP_PKEY_KEYPAIR), params)
    key == C_NULL && raise_ssl_error(ld, ERR_get_error())
    ccall((:EVP_PKEY_CTX_free, libcrypto), Cvoid, (Ptr{Cvoid},), ctx)
    ccall((:OSSL_PARAM_free, libcrypto), Cvoid, (Ptr{Cvoid},), params)
    return key == C_NULL ? nothing : key
end

# PORT: crypto4pl.c recover_private_key
# DIVERGES: (1).
function recover_private_key(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Ptr{Cvoid}} where {T}
    if PL_is_functor(ld, t, mk_sym(T, :private_key), 1)
        arg = PL_new_term_ref(ld)
        (arg != 0 && PL_get_arg(ld, 1, t, arg)) && return recover_rsa(ld, arg)
        return nothing
    end
    PL_type_error(ld, "private_key", t)
    return nothing
end

# PORT: crypto4pl.c recover_public_key
# DIVERGES: (1).
function recover_public_key(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Ptr{Cvoid}} where {T}
    if PL_is_functor(ld, t, mk_sym(T, :public_key), 1)
        arg = PL_new_term_ref(ld)
        (arg != 0 && PL_get_arg(ld, 1, t, arg)) && return recover_rsa(ld, arg)
        return nothing
    end
    PL_type_error(ld, "public_key", t)
    return nothing
end

#                  ******************************
#                  *     OPTION PROCESSING      *
#                  ******************************

# PORT: crypto4pl.c get_padding
# DIVERGES: (1), (5); the padding is returned, `nothing` where the C returns FALSE.
function get_padding(
    ld::PL_local_data{T}, t::term_t, mode::Int
)::Union{Nothing, Int} where {T}
    a = PL_get_atom_ex(ld, t)
    a === nothing && return nothing
    name = _atom_name(a)
    name == "pkcs1" && mode == RSA_MODE && return RSA_PKCS1_PADDING
    name == "pkcs1_oaep" && mode == RSA_MODE && return RSA_PKCS1_OAEP_PADDING
    name == "none" && mode == RSA_MODE && return RSA_NO_PADDING
    name == "none" && mode == EVP_MODE && return 0
    name == "block" && mode == EVP_MODE && return 1
    PL_domain_error(ld, "padding", t)
    return nothing
end

# PORT: crypto4pl.c get_enc_text
# DIVERGES: (1); the length and the bytes are returned.
function get_enc_text(
    ld::PL_local_data{T}, text::term_t, enc::term_t
)::Union{Nothing, Tuple{Int, Vector{UInt8}}} where {T}
    rep = get_text_representation(ld, enc)
    rep === nothing && return nothing
    return PL_get_nchars(
        ld, text, UInt32(rep | CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)
    )
end

# PORT: crypto4pl.c crypt_options
const crypt_options = (PL_option_t(:encoding, OPT_TERM), PL_option_t(:padding, OPT_TERM))

# PORT: crypto4pl.c parse_options
# DIVERGES: (1); `rep` and `padding` come in with the C's initial values and are returned; `nothing` is the C's NULL
# pointer and, as a result, FALSE.
function parse_options(
    ld::PL_local_data{T}, options_t::term_t, mode::Int, rep::Int,
    padding::Union{Nothing, Int}
)::Union{Nothing, Tuple{Int, Union{Nothing, Int}}} where {T}
    if PL_is_atom(ld, options_t)                            # Is really an encoding
        r = get_text_representation(ld, options_t)
        r === nothing && return nothing
        rep = r
    else
        vals = PL_scan_options(ld, options_t, 0, "crypt_option", crypt_options)
        vals === nothing && return nothing
        encoding, pad = vals
        if encoding !== nothing
            r = get_text_representation(ld, encoding::Int)
            r === nothing && return nothing
            rep = r
        end
        if pad !== nothing && padding !== nothing
            p = get_padding(ld, pad::Int, mode)
            p === nothing && return nothing
            padding = p
        end
    end
    return (rep, padding)
end

#                  ******************************
#                  *        RAW 25519 KEYS      *
#                  ******************************

# PORT: crypto4pl.c get_octets_ex
# DIVERGES: (1); the bytes are returned.
function get_octets_ex(
    ld::PL_local_data{T}, t::term_t, expected::Int
)::Union{Nothing, Vector{UInt8}} where {T}
    data = PL_get_nchars(ld, t, UInt32(CVT_LIST | CVT_EXCEPTION | REP_ISO_LATIN_1))
    data === nothing && return nothing
    len, bytes = data
    if len != expected
        PL_domain_error(ld, "bytes($expected)", t)
        return nothing
    end
    return bytes[1:len]
end

# PORT: crypto4pl.c raw_key
# DIVERGES: (1); Create an EVP_PKEY from a raw private or public key; `nothing` after raising an exception.
function raw_key(
    ld::PL_local_data{T}, type::Int, Key::term_t, private::Bool
)::Union{Nothing, Ptr{Cvoid}} where {T}
    octets = get_octets_ex(ld, Key, CURVE25519_KEY_LEN)
    octets === nothing && return nothing
    pkey = if private
        ccall(
            (:EVP_PKEY_new_raw_private_key, libcrypto), Ptr{Cvoid},
            (Cint, Ptr{Cvoid}, Ptr{UInt8}, Csize_t), type, C_NULL, octets,
            CURVE25519_KEY_LEN
        )
    else
        ccall(
            (:EVP_PKEY_new_raw_public_key, libcrypto), Ptr{Cvoid},
            (Cint, Ptr{Cvoid}, Ptr{UInt8}, Csize_t), type, C_NULL, octets,
            CURVE25519_KEY_LEN
        )
    end
    if pkey == C_NULL
        raise_ssl_error(ld, ERR_get_error())
        return nothing
    end
    return pkey
end

#                  ******************************
#                  *      ECDSA SIGN/VERIFY     *
#                  ******************************

# ORIGINAL: the `..._free` calls of libcrypto (nothing for NULL).
function EVP_PKEY_free(key::Ptr{Cvoid})::Nothing
    return ccall((:EVP_PKEY_free, libcrypto), Cvoid, (Ptr{Cvoid},), key)
end
function EVP_PKEY_CTX_free(ctx::Ptr{Cvoid})::Nothing
    return ccall((:EVP_PKEY_CTX_free, libcrypto), Cvoid, (Ptr{Cvoid},), ctx)
end
function EVP_MD_CTX_free(ctx::Ptr{Cvoid})::Nothing
    return ccall((:EVP_MD_CTX_free, libcrypto), Cvoid, (Ptr{Cvoid},), ctx)
end

# ORIGINAL: `EVP_PKEY_CTX_new(key, NULL)` of libcrypto.
function EVP_PKEY_CTX_new(key::Ptr{Cvoid})::Ptr{Cvoid}
    return ccall(
        (:EVP_PKEY_CTX_new, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid}, Ptr{Cvoid}), key, C_NULL
    )
end

# ORIGINAL: `EVP_PKEY_sign` of libcrypto (`signature` empty for the C's NULL: only the length is asked).
function EVP_PKEY_sign(
    ctx::Ptr{Cvoid}, signature::Vector{UInt8}, len::Ref{Csize_t}, data::Vector{UInt8},
    data_len::Int
)::Cint
    GC.@preserve signature begin
        out = isempty(signature) ? Ptr{UInt8}(C_NULL) : pointer(signature)
        return ccall(
            (:EVP_PKEY_sign, libcrypto), Cint,
            (Ptr{Cvoid}, Ptr{UInt8}, Ref{Csize_t}, Ptr{UInt8}, Csize_t),
            ctx, out, len, data, data_len
        )
    end
end

# PORT: crypto4pl.c pl_ecdsa_sign
# DIVERGES: (1), (5); the key is freed when the data cannot be read.
"`'_crypto_ecdsa_sign'(+PrivateKey, +Data, +Encoding, -Signature)`: ECDSA signature in hexadecimal (crypto4pl.c)."
function pl_ecdsa_sign(
    ld::PL_local_data{T}, Private::term_t, Data::term_t, Enc::term_t, Signature::term_t
)::foreign_t where {T}
    key = recover_ec(ld, Private)
    key === nothing && return FFALSE
    d = get_enc_text(ld, Data, Enc)
    if d === nothing
        EVP_PKEY_free(key)
        return FFALSE
    end
    data_len, data = d

    signature = UInt8[]
    signature_len = Ref{Csize_t}(0)
    sign_ctx = EVP_PKEY_CTX_new(key)
    ok =
        sign_ctx != C_NULL &&
        ccall((:EVP_PKEY_sign_init, libcrypto), Cint, (Ptr{Cvoid},), sign_ctx) > 0 &&
        EVP_PKEY_sign(sign_ctx, signature, signature_len, data, data_len) > 0
    if ok
        signature = zeros(UInt8, signature_len[])
        ok = EVP_PKEY_sign(sign_ctx, signature, signature_len, data, data_len) > 0
    end
    EVP_PKEY_CTX_free(sign_ctx)
    EVP_PKEY_free(key)
    if !ok
        raise_ssl_error(ld, ERR_get_error())
        return FFALSE
    end
    rc = unify_bytes_hex(ld, Signature, Int(signature_len[]), signature)
    return rc ? FTRUE : FFALSE
end

# PORT: crypto4pl.c pl_ecdsa_verify
# DIVERGES: (1), (5); the key is freed on each way out.
"`'_crypto_ecdsa_verify'(+PublicKey, +Data, +Encoding, +SignatureBytes)`: verify an ECDSA signature (crypto4pl.c)."
function pl_ecdsa_verify(
    ld::PL_local_data{T}, Public::term_t, Data::term_t, Enc::term_t, Signature::term_t
)::foreign_t where {T}
    key = recover_ec(ld, Public)
    key === nothing && return FFALSE
    d = get_enc_text(ld, Data, Enc)
    s = if d === nothing
        nothing
    else
        PL_get_nchars(ld, Signature, UInt32(REP_ISO_LATIN_1 | CVT_LIST | CVT_EXCEPTION))
    end
    if d === nothing || s === nothing
        EVP_PKEY_free(key)
        return FFALSE
    end
    data_len, data = d
    signature_len, signature = s

    copy_ = Ref{Ptr{UInt8}}(C_NULL)
    sig = GC.@preserve signature begin
        copy_[] = pointer(signature)
        ccall(
            (:d2i_ECDSA_SIG, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid}, Ref{Ptr{UInt8}}, Clong),
            C_NULL, copy_, signature_len
        )
    end
    if sig == C_NULL
        EVP_PKEY_free(key)
        return FFALSE
    end

    verify_ctx = EVP_PKEY_CTX_new(key)
    ccall((:EVP_PKEY_verify_init, libcrypto), Cint, (Ptr{Cvoid},), verify_ctx)
    rc = ccall(
        (:EVP_PKEY_verify, libcrypto), Cint,
        (Ptr{Cvoid}, Ptr{UInt8}, Csize_t, Ptr{UInt8}, Csize_t),
        verify_ctx, signature, signature_len, data, data_len
    )
    EVP_PKEY_CTX_free(verify_ctx)
    EVP_PKEY_free(key)
    ccall((:ECDSA_SIG_free, libcrypto), Cvoid, (Ptr{Cvoid},), sig)

    (rc == 0 || rc == 1) && return rc == 1 ? FTRUE : FFALSE
    raise_ssl_error(ld, ERR_get_error())
    return FFALSE
end

#                  ******************************
#                  *     ED25519 AND X25519     *
#                  ******************************

# Ed25519 (RFC 8032) and X25519 (RFC 7748) use OpenSSL's _raw_ key API. Keys, curve points and signatures are
# exchanged with Prolog as lists of bytes; crypto.pl relates these to the hexadecimal representation using
# hex_bytes/2.

# PORT: crypto4pl.c ED25519_SIG_LEN
const ED25519_SIG_LEN = 64

# PORT: crypto4pl.c pl_ed25519_seed_public_key
# DIVERGES: (1), (5).
"`'_crypto_ed25519_seed_public_key'(+SeedBytes, -PublicBytes)`: the public key of a seed (crypto4pl.c)."
function pl_ed25519_seed_public_key(
    ld::PL_local_data{T}, Seed::term_t, Public::term_t
)::foreign_t where {T}
    pkey = raw_key(ld, EVP_PKEY_ED25519, Seed, true)
    pkey === nothing && return FFALSE
    pub = zeros(UInt8, CURVE25519_KEY_LEN)
    public_len = Ref{Csize_t}(CURVE25519_KEY_LEN)
    rc = ccall(
        (:EVP_PKEY_get_raw_public_key, libcrypto), Cint,
        (Ptr{Cvoid}, Ptr{UInt8}, Ref{Csize_t}), pkey, pub, public_len
    )
    EVP_PKEY_free(pkey)
    if rc == 0
        raise_ssl_error(ld, ERR_get_error())
        return FFALSE
    end
    return PL_unify_list_ncodes(ld, Public, Int(public_len[]), pub) ? FTRUE : FFALSE
end

# PORT: crypto4pl.c pl_ed25519_sign
# DIVERGES: (1), (5).
"`'_crypto_ed25519_sign'(+SeedBytes, +Data, +Encoding, -SignatureBytes)`: Ed25519 signature (crypto4pl.c)."
function pl_ed25519_sign(
    ld::PL_local_data{T}, Seed::term_t, Data::term_t, Enc::term_t, Signature::term_t
)::foreign_t where {T}
    pkey = raw_key(ld, EVP_PKEY_ED25519, Seed, true)
    pkey === nothing && return FFALSE
    d = get_enc_text(ld, Data, Enc)
    if d === nothing
        EVP_PKEY_free(pkey)
        return FFALSE
    end
    data_len, data = d
    signature = zeros(UInt8, ED25519_SIG_LEN)
    signature_len = Ref{Csize_t}(ED25519_SIG_LEN)
    # Ed25519 requires the one-shot EVP_DigestSign() with a NULL digest
    ctx = ccall((:EVP_MD_CTX_new, libcrypto), Ptr{Cvoid}, ())
    if ctx == C_NULL ||
        ccall(
            (:EVP_DigestSignInit, libcrypto), Cint,
            (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
            ctx, C_NULL, C_NULL, C_NULL, pkey
        ) <= 0 ||
        ccall(
            (:EVP_DigestSign, libcrypto), Cint,
            (Ptr{Cvoid}, Ptr{UInt8}, Ref{Csize_t}, Ptr{UInt8}, Csize_t),
            ctx, signature, signature_len, data, data_len
        ) <= 0
        EVP_MD_CTX_free(ctx)
        EVP_PKEY_free(pkey)
        raise_ssl_error(ld, ERR_get_error())
        return FFALSE
    end
    EVP_MD_CTX_free(ctx)
    EVP_PKEY_free(pkey)
    rc = PL_unify_list_ncodes(ld, Signature, Int(signature_len[]), signature)
    return rc ? FTRUE : FFALSE
end

# PORT: crypto4pl.c pl_ed25519_verify
# DIVERGES: (1), (5).
"`'_crypto_ed25519_verify'(+PublicBytes, +Data, +Encoding, +SignatureBytes)`: verify an Ed25519 signature (crypto4pl.c)."
function pl_ed25519_verify(
    ld::PL_local_data{T}, Public::term_t, Data::term_t, Enc::term_t, Signature::term_t
)::foreign_t where {T}
    pkey = raw_key(ld, EVP_PKEY_ED25519, Public, false)
    pkey === nothing && return FFALSE
    d = get_enc_text(ld, Data, Enc)
    signature = d === nothing ? nothing : get_octets_ex(ld, Signature, ED25519_SIG_LEN)
    if d === nothing || signature === nothing
        EVP_PKEY_free(pkey)
        return FFALSE
    end
    data_len, data = d
    ctx = ccall((:EVP_MD_CTX_new, libcrypto), Ptr{Cvoid}, ())
    if ctx == C_NULL ||
        ccall(
        (:EVP_DigestVerifyInit, libcrypto), Cint,
        (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
        ctx, C_NULL, C_NULL, C_NULL, pkey
    ) <= 0
        EVP_MD_CTX_free(ctx)
        EVP_PKEY_free(pkey)
        raise_ssl_error(ld, ERR_get_error())
        return FFALSE
    end
    rc = ccall(
        (:EVP_DigestVerify, libcrypto), Cint,
        (Ptr{Cvoid}, Ptr{UInt8}, Csize_t, Ptr{UInt8}, Csize_t),
        ctx, signature, ED25519_SIG_LEN, data, data_len
    )
    EVP_MD_CTX_free(ctx)
    EVP_PKEY_free(pkey)

    rc == 1 && return FTRUE
    if rc == 0 # invalid signature
        ccall((:ERR_clear_error, libcrypto), Cvoid, ())
        return FFALSE
    end
    raise_ssl_error(ld, ERR_get_error())
    return FFALSE
end

# PORT: crypto4pl.c pl_curve25519_scalar_mult
# DIVERGES: (1), (5).
"`'_crypto_curve25519_scalar_mult'(+ScalarBytes, +PointBytes, -ResultBytes)`: X25519 (crypto4pl.c)."
function pl_curve25519_scalar_mult(
    ld::PL_local_data{T}, Scalar::term_t, Point::term_t, Result::term_t
)::foreign_t where {T}
    pkey = raw_key(ld, EVP_PKEY_X25519, Scalar, true)
    pkey === nothing && return FFALSE
    peer = raw_key(ld, EVP_PKEY_X25519, Point, false)
    if peer === nothing
        EVP_PKEY_free(pkey)
        return FFALSE
    end
    result = zeros(UInt8, CURVE25519_KEY_LEN)
    result_len = Ref{Csize_t}(CURVE25519_KEY_LEN)

    ctx = EVP_PKEY_CTX_new(pkey)
    if ctx == C_NULL ||
        ccall((:EVP_PKEY_derive_init, libcrypto), Cint, (Ptr{Cvoid},), ctx) <= 0 ||
        ccall(
            (:EVP_PKEY_derive_set_peer, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), ctx,
            peer
        ) <= 0
        EVP_PKEY_CTX_free(ctx)
        EVP_PKEY_free(peer)
        EVP_PKEY_free(pkey)
        raise_ssl_error(ld, ERR_get_error())
        return FFALSE
    end

    # Fails if Point has small order, i.e., if the result is all zeroes
    rc = ccall(
        (:EVP_PKEY_derive, libcrypto), Cint, (Ptr{Cvoid}, Ptr{UInt8}, Ref{Csize_t}),
        ctx, result, result_len
    )
    EVP_PKEY_CTX_free(ctx)
    EVP_PKEY_free(peer)
    EVP_PKEY_free(pkey)

    if rc <= 0
        ccall((:ERR_clear_error, libcrypto), Cvoid, ())
        return FFALSE
    end
    return PL_unify_list_ncodes(ld, Result, Int(result_len[]), result) ? FTRUE : FFALSE
end

#                  ******************************
#                  *     RSA ENCRYPT/DECRYPT    *
#                  ******************************

# ORIGINAL: `EVP_PKEY_get_size` of libcrypto.
function EVP_PKEY_get_size(key::Ptr{Cvoid})::Int
    return Int(ccall((:EVP_PKEY_get_size, libcrypto), Cint, (Ptr{Cvoid},), key))
end

# ORIGINAL: `EVP_PKEY_CTX_set_rsa_padding` of libcrypto.
function EVP_PKEY_CTX_set_rsa_padding(ctx::Ptr{Cvoid}, padding::Int)::Cint
    return ccall(
        (:EVP_PKEY_CTX_set_rsa_padding, libcrypto), Cint, (Ptr{Cvoid}, Cint), ctx, padding
    )
end

# PORT: crypto4pl.c pl_rsa_private_decrypt
# DIVERGES: (1), (5); the context and the key are freed once on each way out, and the output buffer is a vector.
"`rsa_private_decrypt(+PrivateKey, +CipherText, -PlainText, +Options)` (crypto4pl.c)."
function pl_rsa_private_decrypt(
    ld::PL_local_data{T}, privateKey_t::term_t, cipher_t::term_t, plain_t::term_t,
    options_t::term_t
)::foreign_t where {T}
    opts = parse_options(ld, options_t, RSA_MODE, Int(REP_UTF8), RSA_PKCS1_PADDING)
    opts === nothing && return FFALSE
    rep, padding = opts
    s = PL_get_nchars(
        ld, cipher_t, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)
    )
    s === nothing && return FFALSE
    cipher_length, cipher = s
    key = recover_private_key(ld, privateKey_t)
    key === nothing && return FFALSE
    outsize = Ref{Csize_t}(EVP_PKEY_get_size(key))
    ssl_deb(1, "Output size is going to be $(outsize[])", crypto_debug_level)
    plain = zeros(UInt8, outsize[])
    ssl_deb(1, "Allocated $(outsize[]) bytes for plaintext", crypto_debug_level)
    ctx = EVP_PKEY_CTX_new(key)
    ok =
        ctx != C_NULL &&
        ccall((:EVP_PKEY_decrypt_init, libcrypto), Cint, (Ptr{Cvoid},), ctx) > 0 &&
        EVP_PKEY_CTX_set_rsa_padding(ctx, padding::Int) > 0
    if ok &&
        ccall(
        (:EVP_PKEY_decrypt, libcrypto), Cint,
        (Ptr{Cvoid}, Ptr{UInt8}, Ref{Csize_t}, Ptr{UInt8}, Csize_t),
        ctx, plain, outsize, cipher, cipher_length
    ) <= 0
        ssl_deb(1, "Failure to decrypt!", crypto_debug_level)
        ok = false
    end
    EVP_PKEY_CTX_free(ctx)
    if !ok
        EVP_PKEY_free(key)
        raise_ssl_error(ld, ERR_get_error())
        return FFALSE
    end
    ssl_deb(1, "decrypted bytes: $(outsize[])", crypto_debug_level)
    ssl_deb(1, "Freeing RSA", crypto_debug_level)
    EVP_PKEY_free(key)
    ssl_deb(1, "Assembling plaintext", crypto_debug_level)
    rc = PL_unify_chars(
        ld, plain_t, rep | PL_STRING, Int(outsize[]), plain
    )
    ssl_deb(1, "Freeing plaintext", crypto_debug_level)
    ssl_deb(1, "Done", crypto_debug_level)
    return rc ? FTRUE : FFALSE
end

# PORT: crypto4pl.c pl_rsa_public_decrypt
# DIVERGES: (1), (5); the context and the key are freed once on each way out, and the output buffer is a vector.
"`rsa_public_decrypt(+PublicKey, +CipherText, -PlainText, +Options)` (crypto4pl.c)."
function pl_rsa_public_decrypt(
    ld::PL_local_data{T}, publicKey_t::term_t, cipher_t::term_t, plain_t::term_t,
    options_t::term_t
)::foreign_t where {T}
    opts = parse_options(ld, options_t, RSA_MODE, Int(REP_UTF8), RSA_PKCS1_PADDING)
    opts === nothing && return FFALSE
    rep, padding = opts
    s = PL_get_nchars(
        ld, cipher_t, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)
    )
    s === nothing && return FFALSE
    cipher_length, cipher = s
    key = recover_public_key(ld, publicKey_t)
    key === nothing && return FFALSE
    outsize = Ref{Csize_t}(EVP_PKEY_get_size(key))
    ssl_deb(1, "Output size is going to be $(outsize[])", crypto_debug_level)
    plain = zeros(UInt8, outsize[])
    ssl_deb(1, "Allocated $(outsize[]) bytes for plaintext", crypto_debug_level)
    ctx = EVP_PKEY_CTX_new(key)
    ok =
        ctx != C_NULL &&
        ccall((:EVP_PKEY_verify_recover_init, libcrypto), Cint, (Ptr{Cvoid},), ctx) > 0 &&
        EVP_PKEY_CTX_set_rsa_padding(ctx, padding::Int) > 0
    if ok &&
        ccall(
        (:EVP_PKEY_verify_recover, libcrypto), Cint,
        (Ptr{Cvoid}, Ptr{UInt8}, Ref{Csize_t}, Ptr{UInt8}, Csize_t),
        ctx, plain, outsize, cipher, cipher_length
    ) <= 0
        ssl_deb(1, "Failure to decrypt!", crypto_debug_level)
        ok = false
    end
    EVP_PKEY_CTX_free(ctx)
    if !ok
        EVP_PKEY_free(key)
        raise_ssl_error(ld, ERR_get_error())
        return FFALSE
    end
    ssl_deb(1, "decrypted bytes: $(outsize[])", crypto_debug_level)
    ssl_deb(1, "Freeing RSA", crypto_debug_level)
    EVP_PKEY_free(key)
    ssl_deb(1, "Assembling plaintext", crypto_debug_level)
    rc = PL_unify_chars(
        ld, plain_t, rep | PL_STRING, Int(outsize[]), plain
    )
    ssl_deb(1, "Freeing plaintext", crypto_debug_level)
    ssl_deb(1, "Done", crypto_debug_level)
    return rc ? FTRUE : FFALSE
end

# PORT: crypto4pl.c pl_rsa_public_encrypt
# DIVERGES: (1), (5); the context and the key are freed once on each way out, and the output buffer is a vector.
"`rsa_public_encrypt(+PublicKey, +PlainText, -CipherText, +Options)` (crypto4pl.c)."
function pl_rsa_public_encrypt(
    ld::PL_local_data{T}, publicKey_t::term_t, plain_t::term_t, cipher_t::term_t,
    options_t::term_t
)::foreign_t where {T}
    opts = parse_options(ld, options_t, RSA_MODE, Int(REP_UTF8), RSA_PKCS1_PADDING)
    opts === nothing && return FFALSE
    rep, padding = opts
    ssl_deb(1, "Generating terms", crypto_debug_level)
    ssl_deb(1, "Collecting plaintext", crypto_debug_level)
    s = PL_get_nchars(
        ld, plain_t, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION | rep)
    )
    s === nothing && return FFALSE
    plain_length, plain = s
    key = recover_public_key(ld, publicKey_t)
    key === nothing && return FFALSE
    outsize = Ref{Csize_t}(EVP_PKEY_get_size(key))
    ssl_deb(1, "Output size is going to be $(outsize[])\n", crypto_debug_level)
    cipher = zeros(UInt8, outsize[])
    ssl_deb(1, "Allocated $(outsize[]) bytes for ciphertext\n", crypto_debug_level)
    ctx = EVP_PKEY_CTX_new(key)
    ok =
        ctx != C_NULL &&
        ccall((:EVP_PKEY_encrypt_init, libcrypto), Cint, (Ptr{Cvoid},), ctx) > 0 &&
        EVP_PKEY_CTX_set_rsa_padding(ctx, padding::Int) > 0
    if ok &&
        ccall(
        (:EVP_PKEY_encrypt, libcrypto), Cint,
        (Ptr{Cvoid}, Ptr{UInt8}, Ref{Csize_t}, Ptr{UInt8}, Csize_t),
        ctx, cipher, outsize, plain, plain_length
    ) <= 0
        ssl_deb(1, "Failure to encrypt!", crypto_debug_level)
        ok = false
    end
    EVP_PKEY_CTX_free(ctx)
    if !ok
        EVP_PKEY_free(key)
        raise_ssl_error(ld, ERR_get_error())
        return FFALSE
    end
    ssl_deb(1, "encrypted bytes: $(outsize[])\n", crypto_debug_level)
    ssl_deb(1, "Freeing RSA", crypto_debug_level)
    EVP_PKEY_free(key)
    ssl_deb(1, "Assembling plaintext", crypto_debug_level)
    rc = PL_unify_chars(
        ld, cipher_t, PL_STRING | Int(REP_ISO_LATIN_1), Int(outsize[]), cipher
    )
    ssl_deb(1, "Freeing plaintext", crypto_debug_level)
    ssl_deb(1, "Done", crypto_debug_level)
    return rc ? FTRUE : FFALSE
end

# PORT: crypto4pl.c pl_rsa_private_encrypt
# DIVERGES: (1), (5); the context and the key are freed once on each way out, and the output buffer is a vector.
"`rsa_private_encrypt(+PrivateKey, +PlainText, -CipherText, +Options)` (crypto4pl.c)."
function pl_rsa_private_encrypt(
    ld::PL_local_data{T}, privateKey_t::term_t, plain_t::term_t, cipher_t::term_t,
    options_t::term_t
)::foreign_t where {T}
    opts = parse_options(ld, options_t, RSA_MODE, Int(REP_UTF8), RSA_PKCS1_PADDING)
    opts === nothing && return FFALSE
    rep, padding = opts
    s = PL_get_nchars(
        ld, plain_t, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION | rep)
    )
    s === nothing && return FFALSE
    plain_length, plain = s
    key = recover_private_key(ld, privateKey_t)
    key === nothing && return FFALSE
    outsize = Ref{Csize_t}(EVP_PKEY_get_size(key))
    ssl_deb(1, "Output size is going to be $(outsize[])", crypto_debug_level)
    cipher = zeros(UInt8, outsize[])
    ssl_deb(1, "Allocated $(outsize[]) bytes for ciphertext", crypto_debug_level)
    ctx = EVP_PKEY_CTX_new(key)
    ok =
        ctx != C_NULL &&
        ccall((:EVP_PKEY_sign_init, libcrypto), Cint, (Ptr{Cvoid},), ctx) > 0 &&
        EVP_PKEY_CTX_set_rsa_padding(ctx, padding::Int) > 0
    if ok &&
        ccall(
        (:EVP_PKEY_sign, libcrypto), Cint,
        (Ptr{Cvoid}, Ptr{UInt8}, Ref{Csize_t}, Ptr{UInt8}, Csize_t),
        ctx, cipher, outsize, plain, plain_length
    ) <= 0
        ssl_deb(1, "Failure to encrypt!", crypto_debug_level)
        ok = false
    end
    EVP_PKEY_CTX_free(ctx)
    if !ok
        EVP_PKEY_free(key)
        raise_ssl_error(ld, ERR_get_error())
        return FFALSE
    end
    ssl_deb(1, "encrypted bytes: $(outsize[])", crypto_debug_level)
    ssl_deb(1, "Freeing RSA", crypto_debug_level)
    EVP_PKEY_free(key)
    ssl_deb(1, "Assembling plaintext", crypto_debug_level)
    rc = PL_unify_chars(
        ld, cipher_t, PL_STRING | Int(REP_ISO_LATIN_1), Int(outsize[]), cipher
    )
    ssl_deb(1, "Freeing cipher", crypto_debug_level)
    ssl_deb(1, "Done", crypto_debug_level)
    return rc ? FTRUE : FFALSE
end

# PORT: crypto4pl.c get_digest_type
# DIVERGES: (1); the NID is returned, `nothing` where the C returns FALSE.
function get_digest_type(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    a = PL_get_atom_ex(ld, t)
    a === nothing && return nothing
    name = _atom_name(a)
    name == "sha1" && return NID_sha1
    name == "sha224" && return NID_sha224
    name == "sha256" && return NID_sha256
    name == "sha384" && return NID_sha384
    name == "sha512" && return NID_sha512
    PL_domain_error(ld, "digest_type", t)
    return nothing
end

# ORIGINAL: obj_mac.h.
const NID_sha1 = 64
const NID_sha256 = 672
const NID_sha384 = 673
const NID_sha512 = 674
const NID_sha224 = 675

# ORIGINAL: the C's `EVP_PKEY_CTX_new`, `EVP_PKEY_sign_init_ex` or `EVP_PKEY_verify_init_ex` with the parameter
# `digest` = the name of `type`.
function rsa_digest_context(key::Ptr{Cvoid}, type::Int, verify::Bool)::Ptr{Cvoid}
    pname = Vector{UInt8}(codeunits("digest\0"))
    mdname = ccall((:OBJ_nid2ln, libcrypto), Ptr{UInt8}, (Cint,), type)
    ctx = EVP_PKEY_CTX_new(key)
    GC.@preserve pname begin
        params = OSSL_PARAM[
            ccall(
                (:OSSL_PARAM_construct_utf8_string, libcrypto), OSSL_PARAM,
                (Ptr{UInt8}, Ptr{UInt8}, Csize_t), pointer(pname), mdname, 0
            ),
            ccall((:OSSL_PARAM_construct_end, libcrypto), OSSL_PARAM, ())
        ]
        if verify
            ccall(
                (:EVP_PKEY_verify_init_ex, libcrypto), Cint,
                (Ptr{Cvoid}, Ptr{OSSL_PARAM}), ctx, params
            )
        else
            ccall(
                (:EVP_PKEY_sign_init_ex, libcrypto), Cint,
                (Ptr{Cvoid}, Ptr{OSSL_PARAM}), ctx, params
            )
        end
    end
    return ctx
end

# PORT: crypto4pl.c pl_rsa_sign
# DIVERGES: (1), (5); the key is freed when the digest type is refused.
"`rsa_sign(+PrivateKey, +Type, +Encoding, +Data, -Signature)`: RSA signature in hexadecimal (crypto4pl.c)."
function pl_rsa_sign(
    ld::PL_local_data{T}, Private::term_t, Type::term_t, Enc::term_t, Data::term_t,
    Signature::term_t
)::foreign_t where {T}
    d = get_enc_text(ld, Data, Enc)
    d === nothing && return FFALSE
    key = recover_private_key(ld, Private)
    key === nothing && return FFALSE
    type = get_digest_type(ld, Type)
    if type === nothing
        EVP_PKEY_free(key)
        return FFALSE
    end
    data_len, data = d
    signature_len = Ref{Csize_t}(EVP_PKEY_get_size(key))
    signature = zeros(UInt8, signature_len[])
    sign_ctx = rsa_digest_context(key, type, false)
    rc = ccall(
        (:EVP_PKEY_sign, libcrypto), Cint,
        (Ptr{Cvoid}, Ptr{UInt8}, Ref{Csize_t}, Ptr{UInt8}, Csize_t),
        sign_ctx, signature, signature_len, data, data_len
    )
    EVP_PKEY_CTX_free(sign_ctx)
    EVP_PKEY_free(key)
    if rc != 1
        raise_ssl_error(ld, ERR_get_error())
        return FFALSE
    end
    ok = unify_bytes_hex(ld, Signature, Int(signature_len[]), signature)
    return ok ? FTRUE : FFALSE
end

# PORT: crypto4pl.c pl_rsa_verify
# DIVERGES: (1), (5); the key is freed on each way out.
"`rsa_verify(+PublicKey, +Type, +Encoding, +Data, +SignatureBytes)`: verify an RSA signature (crypto4pl.c)."
function pl_rsa_verify(
    ld::PL_local_data{T}, Public::term_t, Type::term_t, Enc::term_t, Data::term_t,
    Signature::term_t
)::foreign_t where {T}
    d = get_enc_text(ld, Data, Enc)
    d === nothing && return FFALSE
    key = recover_public_key(ld, Public)
    key === nothing && return FFALSE
    type = get_digest_type(ld, Type)
    s = if type === nothing
        nothing
    else
        PL_get_nchars(ld, Signature, UInt32(REP_ISO_LATIN_1 | CVT_LIST | CVT_EXCEPTION))
    end
    if type === nothing || s === nothing
        EVP_PKEY_free(key)
        return FFALSE
    end
    data_len, data = d
    signature_len, signature = s
    verify_ctx = rsa_digest_context(key, type, true)
    rc = ccall(
        (:EVP_PKEY_verify, libcrypto), Cint,
        (Ptr{Cvoid}, Ptr{UInt8}, Csize_t, Ptr{UInt8}, Csize_t),
        verify_ctx, signature, signature_len, data, data_len
    )
    EVP_PKEY_CTX_free(verify_ctx)
    EVP_PKEY_free(key)
    (rc == 0 || rc == 1) && return rc == 1 ? FTRUE : FFALSE
    raise_ssl_error(ld, ERR_get_error())
    return FFALSE
end

#                  ******************************
#                  *           CIPHERS          *
#                  ******************************

# ORIGINAL: evp.h `EVP_CTRL_AEAD_SET_IVLEN`, `EVP_CTRL_AEAD_GET_TAG`, `EVP_CTRL_AEAD_SET_TAG`, `EVP_MAX_BLOCK_LENGTH`,
# `EVP_CIPH_VARIABLE_LENGTH`, `EVP_CIPH_FLAG_AEAD_CIPHER`; limits.h `INT_MAX`.
const EVP_CTRL_AEAD_SET_IVLEN = Int(0x9)
const EVP_CTRL_AEAD_GET_TAG = Int(0x10)
const EVP_CTRL_AEAD_SET_TAG = Int(0x11)
const EVP_MAX_BLOCK_LENGTH = 32
const EVP_CIPH_VARIABLE_LENGTH = Int(0x8)
const EVP_CIPH_FLAG_AEAD_CIPHER = Int(0x200000)
# PORT: crypto4pl.c MAX_AUTHLEN
const MAX_AUTHLEN = 256

# ORIGINAL: `EVP_CIPHER_CTX_free` of libcrypto.
function EVP_CIPHER_CTX_free(ctx::Ptr{Cvoid})::Nothing
    return ccall((:EVP_CIPHER_CTX_free, libcrypto), Cvoid, (Ptr{Cvoid},), ctx)
end

# ORIGINAL: `EVP_get_cipherbyname` of the C string `name`.
function EVP_get_cipherbyname(name::Vector{UInt8})::Ptr{Cvoid}
    text = push!(copy(name), 0x00)
    return ccall((:EVP_get_cipherbyname, libcrypto), Ptr{Cvoid}, (Ptr{UInt8},), text)
end

# ORIGINAL: `EVP_CipherInit_ex(ctx, cipher, NULL, key, iv, enc)` and `EVP_CIPHER_CTX_ctrl` of libcrypto.
function EVP_CipherInit_ex(
    ctx::Ptr{Cvoid}, cipher::Ptr{Cvoid}, key::Union{Ptr{Cvoid}, Vector{UInt8}},
    iv::Union{Ptr{Cvoid}, Vector{UInt8}}, enc::Int
)::Cint
    return ccall(
        (:EVP_CipherInit_ex, libcrypto), Cint,
        (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{UInt8}, Ptr{UInt8}, Cint),
        ctx, cipher, C_NULL, key, iv, enc
    )
end
function EVP_CIPHER_CTX_ctrl(
    ctx::Ptr{Cvoid}, type::Int, arg::Int, ptr::Union{Ptr{Cvoid}, Vector{UInt8}}
)::Cint
    return ccall(
        (:EVP_CIPHER_CTX_ctrl, libcrypto), Cint, (Ptr{Cvoid}, Cint, Cint, Ptr{UInt8}),
        ctx, type, arg, ptr
    )
end

# ORIGINAL: `EVP_CIPHER_flags(cipher) & flag` of libcrypto.
function EVP_CIPHER_has_flag(cipher::Ptr{Cvoid}, flag::Int)::Bool
    flags = ccall((:EVP_CIPHER_get_flags, libcrypto), Culong, (Ptr{Cvoid},), cipher)
    return (flags & (flag % Culong)) != 0
end

# PORT: crypto4pl.c init_cipher
# DIVERGES: (1).
"""
Initialise `ctx` for `cipher` with the key and the IV of `key_t` and `iv_t`. The key must have the key length of the
cipher unless the cipher supports variable key lengths. The IV must have the IV length of the cipher, except for AEAD
ciphers, where the IV length is set. The IV is ignored for ciphers that do not use one (crypto4pl.c).
"""
function init_cipher(
    ld::PL_local_data{T}, ctx::Ptr{Cvoid}, cipher::Ptr{Cvoid}, key_t::term_t, iv_t::term_t,
    enc::Int
)::Bool where {T}
    cvt_flags = UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)
    k = PL_get_nchars(ld, key_t, cvt_flags)
    k === nothing && return false
    v = PL_get_nchars(ld, iv_t, cvt_flags)
    v === nothing && return false
    keylen, key = k
    ivlen, iv = v

    if EVP_CipherInit_ex(ctx, cipher, C_NULL, C_NULL, enc) != 1
        return raise_ssl_error(ld, ERR_get_error())
    end

    if keylen !=
        ccall((:EVP_CIPHER_CTX_get_key_length, libcrypto), Cint, (Ptr{Cvoid},), ctx)
        if !EVP_CIPHER_has_flag(cipher, EVP_CIPH_VARIABLE_LENGTH) ||
            keylen > typemax(Cint) ||
            ccall(
                (:EVP_CIPHER_CTX_set_key_length, libcrypto), Cint, (Ptr{Cvoid}, Cint), ctx,
                keylen
            ) != 1
            return PL_domain_error(ld, "cipher_key_length", key_t)
        end
    end

    civlen = ccall((:EVP_CIPHER_CTX_get_iv_length, libcrypto), Cint, (Ptr{Cvoid},), ctx)
    if civlen != 0 && ivlen != civlen
        if !EVP_CIPHER_has_flag(cipher, EVP_CIPH_FLAG_AEAD_CIPHER) || ivlen == 0 ||
            ivlen > typemax(Cint) ||
            EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_AEAD_SET_IVLEN, ivlen, C_NULL) != 1
            return PL_domain_error(ld, "cipher_iv_length", iv_t)
        end
    end

    if EVP_CipherInit_ex(ctx, C_NULL, key, civlen == 0 ? C_NULL : iv, enc) != 1
        return raise_ssl_error(ld, ERR_get_error())
    end

    return true
end

# PORT: crypto4pl.c raise_decrypt_failed
# DIVERGES: (1).
"""
Raise the same error for all failures to finalize decryption (bad padding, bad authentication tag) such that the error
does not reveal the reason (crypto4pl.c).
"""
function raise_decrypt_failed(ld::PL_local_data{T})::Bool where {T}
    ccall((:ERR_clear_error, libcrypto), Cvoid, ())
    ex = PL_new_term_ref(ld)
    return ex != 0 &&
           PL_unify_termv(
               _query_gd(ld), ld, ex,
               (PL_FUNCTOR_CHARS, codeunits("error"), 2,
                   PL_FUNCTOR_CHARS, codeunits("ssl_error"), 4,
                   PL_CHARS, codeunits("decrypt"),
                   PL_CHARS, codeunits("crypto"),
                   PL_CHARS, codeunits("crypto_data_decrypt"),
                   PL_CHARS, codeunits("decryption failed"),
                   PL_VARIABLE)
           ) &&
           PL_raise_exception(ld, ex)
end

# PORT: crypto4pl.c is_aead_cipher
is_aead_cipher(cipher::Ptr{Cvoid})::Bool =
    EVP_CIPHER_has_flag(cipher, EVP_CIPH_FLAG_AEAD_CIPHER)

# ORIGINAL: the block `term_t ex; ... PL_existence_error("option", ex)` that both cipher predicates have.
"Raise `existence_error(option, tag)`."
function crypto_no_tag_error(ld::PL_local_data{T})::foreign_t where {T}
    ex = PL_new_term_ref(ld)
    rc =
        ex != 0 && PL_put_atom_chars(ld, ex, codeunits("tag")) &&
        PL_existence_error(ld, "option", ex)
    return rc ? FTRUE : FFALSE
end

# PORT: crypto4pl.c pl_crypto_data_decrypt
# DIVERGES: (1); the context is freed on one way out, after the body in `crypto_decrypt_with`.
"`'_crypto_data_decrypt'(+CipherText, +Algorithm, +Key, +IV, +TagBytes, -PlainText, +Options)` (crypto4pl.c)."
function pl_crypto_data_decrypt(
    ld::PL_local_data{T}, ciphertext_t::term_t, algorithm_t::term_t, key_t::term_t,
    iv_t::term_t, authtag_t::term_t, plaintext_t::term_t, options_t::term_t
)::foreign_t where {T}
    cvt_flags = UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)
    opts = parse_options(ld, options_t, EVP_MODE, Int(REP_UTF8), 1)
    opts === nothing && return FFALSE
    rep, padding = opts
    s = PL_get_nchars(ld, ciphertext_t, cvt_flags)
    s === nothing && return FFALSE
    cipher_length, ciphertext = s
    algorithm = PL_get_chars(ld, algorithm_t, cvt_flags)
    algorithm === nothing && return FFALSE
    cipher_length > typemax(Cint) &&
        return PL_representation_error(ld, "cipher_length") ? FTRUE : FFALSE
    cipher = EVP_get_cipherbyname(algorithm)
    cipher == C_NULL &&
        return PL_domain_error(ld, "cipher", algorithm_t) ? FTRUE : FFALSE
    tag = PL_get_nchars(ld, authtag_t, UInt32(CVT_LIST | CVT_EXCEPTION))
    tag === nothing && return FFALSE
    is_aead_cipher(cipher) && tag[1] == 0 && return crypto_no_tag_error(ld)
    ctx = ccall((:EVP_CIPHER_CTX_new, libcrypto), Ptr{Cvoid}, ())
    ctx == C_NULL && return PL_resource_error(ld, "memory") ? FTRUE : FFALSE
    rc = crypto_decrypt_with(
        ld, ctx, cipher, key_t, iv_t, tag, ciphertext, cipher_length, plaintext_t, rep,
        padding::Int
    )
    EVP_CIPHER_CTX_free(ctx)
    return rc ? FTRUE : FFALSE
end

# ORIGINAL: `pl_crypto_data_decrypt` from `init_cipher` to the label `out:`.
function crypto_decrypt_with(
    ld::PL_local_data{T}, ctx::Ptr{Cvoid}, cipher::Ptr{Cvoid}, key_t::term_t, iv_t::term_t,
    tag::Tuple{Int, Vector{UInt8}}, ciphertext::Vector{UInt8}, cipher_length::Int,
    plaintext_t::term_t, rep::Int, padding::Int
)::Bool where {T}
    authlen, authtag = tag
    init_cipher(ld, ctx, cipher, key_t, iv_t, 0) || return false

    if authlen > 0
        if authlen > typemax(Cint) ||
            EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_AEAD_SET_TAG, authlen, authtag) == 0
            return raise_ssl_error(ld, ERR_get_error())
        end
    end

    ccall((:EVP_CIPHER_CTX_set_padding, libcrypto), Cint, (Ptr{Cvoid}, Cint), ctx, padding)
    block = ccall((:EVP_CIPHER_get_block_size, libcrypto), Cint, (Ptr{Cvoid},), cipher)
    plaintext = zeros(UInt8, cipher_length + block)
    plain_length = Ref{Cint}(0)
    if ccall(
        (:EVP_DecryptUpdate, libcrypto), Cint,
        (Ptr{Cvoid}, Ptr{UInt8}, Ref{Cint}, Ptr{UInt8}, Cint),
        ctx, plaintext, plain_length, ciphertext, cipher_length
    ) == 1
        last_chunk = Ref{Cint}(0)
        rc = GC.@preserve plaintext ccall(
            (:EVP_DecryptFinal_ex, libcrypto), Cint, (Ptr{Cvoid}, Ptr{UInt8}, Ref{Cint}),
            ctx, pointer(plaintext) + plain_length[], last_chunk
        )
        rc != 1 && return raise_decrypt_failed(ld)

        return PL_unify_chars(
            ld, plaintext_t, rep | PL_STRING, Int(plain_length[] + last_chunk[]), plaintext
        )
    end
    return raise_ssl_error(ld, ERR_get_error())
end

# PORT: crypto4pl.c pl_crypto_data_encrypt
# DIVERGES: (1); the context is freed on one way out, after the body in `crypto_encrypt_with`.
"`'_crypto_data_encrypt'(+PlainText, +Algorithm, +Key, +IV, +TagLength, -TagBytes, -CipherText, +Options)` (crypto4pl.c)."
function pl_crypto_data_encrypt(
    ld::PL_local_data{T}, plaintext_t::term_t, algorithm_t::term_t, key_t::term_t,
    iv_t::term_t, authlen_t::term_t, authtag_t::term_t, ciphertext_t::term_t,
    options_t::term_t
)::foreign_t where {T}
    cvt_flags = UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)
    opts = parse_options(ld, options_t, EVP_MODE, Int(REP_UTF8), 1)
    opts === nothing && return FFALSE
    rep, padding = opts
    authlen = PL_get_integer_ex(ld, authlen_t)
    authlen === nothing && return FFALSE
    authlen > MAX_AUTHLEN &&
        return PL_domain_error(ld, "tag_length", authlen_t) ? FTRUE : FFALSE
    s = PL_get_nchars(ld, plaintext_t, cvt_flags | UInt32(rep))
    s === nothing && return FFALSE
    plain_length, plaintext = s
    algorithm = PL_get_chars(ld, algorithm_t, cvt_flags)
    algorithm === nothing && return FFALSE
    plain_length > typemax(Cint) - EVP_MAX_BLOCK_LENGTH &&
        return PL_representation_error(ld, "plain_length") ? FTRUE : FFALSE
    cipher = EVP_get_cipherbyname(algorithm)
    cipher == C_NULL &&
        return PL_domain_error(ld, "cipher", algorithm_t) ? FTRUE : FFALSE
    is_aead_cipher(cipher) && authlen < 0 && return crypto_no_tag_error(ld)
    ctx = ccall((:EVP_CIPHER_CTX_new, libcrypto), Ptr{Cvoid}, ())
    ctx == C_NULL && return PL_resource_error(ld, "memory") ? FTRUE : FFALSE
    rc = crypto_encrypt_with(
        ld, ctx, cipher, key_t, iv_t, authlen, authtag_t, plaintext, plain_length,
        ciphertext_t,
        padding::Int
    )
    EVP_CIPHER_CTX_free(ctx)
    return rc ? FTRUE : FFALSE
end

# ORIGINAL: `pl_crypto_data_encrypt` from `init_cipher` to the label `out:`.
function crypto_encrypt_with(
    ld::PL_local_data{T}, ctx::Ptr{Cvoid}, cipher::Ptr{Cvoid}, key_t::term_t, iv_t::term_t,
    authlen::Int, authtag_t::term_t, plaintext::Vector{UInt8}, plain_length::Int,
    ciphertext_t::term_t, padding::Int
)::Bool where {T}
    init_cipher(ld, ctx, cipher, key_t, iv_t, 1) || return false
    ccall((:EVP_CIPHER_CTX_set_padding, libcrypto), Cint, (Ptr{Cvoid}, Cint), ctx, padding)
    block = ccall((:EVP_CIPHER_get_block_size, libcrypto), Cint, (Ptr{Cvoid},), cipher)
    ciphertext = zeros(UInt8, plain_length + block)
    cipher_length = Ref{Cint}(0)
    if ccall(
        (:EVP_EncryptUpdate, libcrypto), Cint,
        (Ptr{Cvoid}, Ptr{UInt8}, Ref{Cint}, Ptr{UInt8}, Cint),
        ctx, ciphertext, cipher_length, plaintext, plain_length
    ) == 1
        last_chunk = Ref{Cint}(0)
        rc = GC.@preserve ciphertext ccall(
            (:EVP_EncryptFinal_ex, libcrypto), Cint, (Ptr{Cvoid}, Ptr{UInt8}, Ref{Cint}),
            ctx, pointer(ciphertext) + cipher_length[], last_chunk
        )
        rc == 0 && return raise_ssl_error(ld, ERR_get_error())

        if authlen >= 0
            authtag = zeros(UInt8, MAX_AUTHLEN)
            if EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_AEAD_GET_TAG, authlen, authtag) == 0
                return raise_ssl_error(ld, ERR_get_error())
            end

            PL_unify_list_ncodes(ld, authtag_t, authlen, authtag) || return false
        end

        return PL_unify_chars(
            ld, ciphertext_t, PL_STRING | Int(REP_ISO_LATIN_1),
            Int(cipher_length[] + last_chunk[]), ciphertext
        )
    end
    return raise_ssl_error(ld, ERR_get_error())
end

# ORIGINAL: `OPENSSL_free` of a `BN_bn2hex` answer, and the C's `PL_unify_chars` of it: the bytes of the hexadecimal
# digits, `nothing` where libcrypto gives NULL.
function crypto_bn2hex(bn::Ptr{Cvoid})::Union{Nothing, Vector{UInt8}}
    hex = ccall((:BN_bn2hex, libcrypto), Ptr{UInt8}, (Ptr{Cvoid},), bn)
    hex == C_NULL && return nothing
    bytes = c_string_bytes(hex)
    OPENSSL_free(hex)
    return bytes
end

# ORIGINAL: the `PL_unify_chars` call these predicates share.
function crypto_unify_hex(
    ld::PL_local_data{T}, t::term_t, hex::Vector{UInt8}
)::Bool where {T}
    return PL_unify_chars(
        ld, t, Int(PL_STRING) | Int(REP_ISO_LATIN_1), length(hex), hex
    )
end

# PORT: crypto4pl.c pl_crypto_modular_inverse
# DIVERGES: (1); a number given as the text `-` (no BIGNUM) takes the error arm.
"`'_crypto_modular_inverse'(+X, +M, -Hex)`: the inverse of X modulo M as a hexadecimal string (crypto4pl.c)."
function pl_crypto_modular_inverse(
    ld::PL_local_data{T}, tx::term_t, tm::term_t, tout::term_t
)::foreign_t where {T}
    hex = nothing
    ctx = C_NULL
    r = C_NULL
    x = get_bn_arg(ld, 1, tx)
    m = x === nothing ? nothing : get_bn_arg(ld, 1, tm)
    if x !== nothing && m !== nothing && x != C_NULL && m != C_NULL
        ctx = ccall((:BN_CTX_new, libcrypto), Ptr{Cvoid}, ())
        if ctx != C_NULL
            r = ccall(
                (:BN_mod_inverse, libcrypto), Ptr{Cvoid},
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), C_NULL, x, m, ctx
            )
            r == C_NULL || (hex = crypto_bn2hex(r))
        end
    end
    rc = hex !== nothing && crypto_unify_hex(ld, tout, hex)

    x === nothing || BN_free(x)
    m === nothing || BN_free(m)
    BN_free(r)
    ccall((:BN_CTX_free, libcrypto), Cvoid, (Ptr{Cvoid},), ctx)

    if hex === nothing
        raise_ssl_error(ld, ERR_get_error())
        return FFALSE
    end
    return rc ? FTRUE : FFALSE
end

#                  *******************
#                  *      PRIMES      *
#                  ********************

# PORT: crypto4pl.c bn_gencb
# DIVERGES: (1). libcrypto calls it without an engine, so it takes `GLOBAL_LD()`; a Julia exception is printed, stops the
# search and does not cross the C frames.
"Allow interrupting prime generation and testing, e.g. by call_with_time_limit/2 (crypto4pl.c)."
function bn_gencb(p::Cint, n::Cint, cb::Ptr{Cvoid})::Cint
    try
        ld = GLOBAL_LD()
        ld === nothing && return Cint(1)
        # A dynamic call: the callback does not know the term type of the engine.
        return (Base.invokelatest(PL_handle_signals, ld)::Int) < 0 ? Cint(0) : Cint(1)
    catch e
        text = Base.invokelatest(sprint, showerror, e)::String
        ssl_deb(0, "bn_gencb: $text\n", crypto_debug_level)
        return Cint(0)
    end
end

# ORIGINAL: `BN_GENCB_new()` and `BN_GENCB_set(gcb, bn_gencb, NULL)` of libcrypto.
"A `BN_GENCB` that calls `bn_gencb`, or NULL."
function crypto_new_gencb()::Ptr{Cvoid}
    gcb = ccall((:BN_GENCB_new, libcrypto), Ptr{Cvoid}, ())
    gcb == C_NULL || ccall(
        (:BN_GENCB_set, libcrypto), Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), gcb,
        @cfunction(bn_gencb, Cint, (Cint, Cint, Ptr{Cvoid})), C_NULL
    )
    return gcb
end

# PORT: crypto4pl.c pl_crypto_generate_prime
# DIVERGES: (1).
"`'_crypto_generate_prime'(+Bits, -Hex, +Safe, +Options)`: a random prime of `Bits` bits (crypto4pl.c)."
function pl_crypto_generate_prime(
    ld::PL_local_data{T}, tbits::term_t, tprime::term_t, tsafe::term_t,
    toptions::term_t
)::foreign_t where {T}
    bits = PL_get_integer_ex(ld, tbits)
    bits === nothing && return FFALSE
    safe = PL_get_bool_ex(ld, tsafe)
    safe === nothing && return FFALSE

    hex = nothing
    ssl_err = false
    gcb = Ptr{Cvoid}(C_NULL)
    prime = ccall((:BN_new, libcrypto), Ptr{Cvoid}, ())
    prime == C_NULL || (gcb = crypto_new_gencb())
    if gcb != C_NULL &&
        ccall(
        (:BN_generate_prime_ex, libcrypto), Cint,
        (Ptr{Cvoid}, Cint, Cint, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
        prime, bits % Cint, safe % Cint, C_NULL, C_NULL, gcb
    ) != 0
        hex = crypto_bn2hex(prime)
    end
    rc = hex !== nothing && crypto_unify_hex(ld, tprime, hex)
    if hex === nothing && PL_exception(ld, 0) == 0
        ssl_err = true
    end
    BN_free(prime)
    ccall((:BN_GENCB_free, libcrypto), Cvoid, (Ptr{Cvoid},), gcb)

    if ssl_err
        raise_ssl_error(ld, ERR_get_error())
        return FFALSE
    end
    return rc ? FTRUE : FFALSE
end

# PORT: crypto4pl.c pl_crypto_is_prime
# DIVERGES: (1), (5): libcrypto 3 has `BN_check_prime`, so only that arm exists; the number of checks is read and not used.
"`'_crypto_is_prime'(+Prime, +Checks)`: true when `Prime` is a prime (crypto4pl.c)."
function pl_crypto_is_prime(
    ld::PL_local_data{T}, tprime::term_t, tnchecks::term_t
)::foreign_t where {T}
    nchecks = PL_get_integer_ex(ld, tnchecks)
    nchecks === nothing && return FFALSE

    ret = Cint(-1)
    prime = nothing
    ctx = Ptr{Cvoid}(C_NULL)
    gcb = crypto_new_gencb()
    gcb == C_NULL || (ctx = ccall((:BN_CTX_new, libcrypto), Ptr{Cvoid}, ()))
    if ctx != C_NULL
        prime = get_bn_arg(ld, 1, tprime)
        if prime !== nothing && prime != C_NULL
            ret = ccall(
                (:BN_check_prime, libcrypto), Cint,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}), prime, ctx, gcb
            )
        end
    end
    prime === nothing || BN_free(prime)
    ccall((:BN_CTX_free, libcrypto), Cvoid, (Ptr{Cvoid},), ctx)
    ccall((:BN_GENCB_free, libcrypto), Cvoid, (Ptr{Cvoid},), gcb)

    if ret == -1
        PL_exception(ld, 0) != 0 && return FFALSE
        raise_ssl_error(ld, ERR_get_error())
        return FFALSE
    end
    return ret != 0 ? FTRUE : FFALSE
end

#                 *******************************
#                 *        ELLIPTIC CURVES       *
#                 *******************************

# PORT: crypto4pl.c PL_CRYPTO_CURVE
# DIVERGES: (3), (4): no `magic`.
"A named elliptic curve with its `BN_CTX` (crypto4pl.c `PL_CRYPTO_CURVE`)."
mutable struct PL_CRYPTO_CURVE <: AbstractSfilter
    group::Ptr{Cvoid}                           # EC_GROUP *
    ctx::Ptr{Cvoid}                             # BN_CTX *
    atom::word                                  # atom_t of its blob
end

# PORT: crypto4pl.c free_crypto_curve
"Free the libcrypto objects of `c` (crypto4pl.c)."
function free_crypto_curve(c::PL_CRYPTO_CURVE)::Bool
    ccall((:BN_CTX_free, libcrypto), Cvoid, (Ptr{Cvoid},), c.ctx)
    ccall((:EC_GROUP_free, libcrypto), Cvoid, (Ptr{Cvoid},), c.group)
    c.ctx = C_NULL
    c.group = C_NULL
    return true
end

# ORIGINAL: the read of the pointer in the blob's data (3).
"The number of the curve blob atom `aref`."
function crypto_curve_number_of_atom(gd::PL_global_data{T}, aref::word)::Int where {T}
    return crypto_hash_blob_number(PL_blob_data(gd.atoms, aref)[1]::Vector{UInt8})
end

# PORT: crypto4pl.c acquire_curve
# DIVERGES: (4): the curve is the argument.
"Note in `c` the atom of its blob (crypto4pl.c)."
function acquire_curve(c::PL_CRYPTO_CURVE, atom::word)::Nothing
    c.atom = atom
    return nothing
end

# PORT: crypto4pl.c release_curve
# DIVERGES: (3): a curve already freed (its blob did not unify) is left alone.
"The `release` hook (crypto4pl.c)."
function release_curve(ld::PL_local_data{T}, aref::word)::Bool where {T}
    gd = _query_gd(ld)
    n = crypto_curve_number_of_atom(gd, aref)
    ssl_deb(4, "Releasing PL_CRYPTO_CURVE $n\n", crypto_debug_level)
    c = crypto_handle_release!(gd.crypto_curves, n)
    c === nothing || free_crypto_curve(c::PL_CRYPTO_CURVE)
    return true
end

# PORT: crypto4pl.c compare_curve
# DIVERGES: (3): the order of the numbers, where the C orders the addresses.
"The `compare` hook (crypto4pl.c)."
function compare_curve(ld::PL_local_data{T}, a::word, b::word)::Int where {T}
    gd = _query_gd(ld)
    return cmp(
        crypto_curve_number_of_atom(gd, a), crypto_curve_number_of_atom(gd, b)
    )
end

# PORT: crypto4pl.c write_curve
# DIVERGES: (3): `%p` prints the number.
"The `write` hook: `<crypto_curve>(Name, 0x...)` (crypto4pl.c)."
function write_curve(
    ld::PL_local_data{T}, s::IOSTREAM, aref::word, flags::Int
)::Bool where {T}
    gd = _query_gd(ld)
    n = crypto_curve_number_of_atom(gd, aref)
    c = crypto_handle(gd.crypto_curves, n)::PL_CRYPTO_CURVE
    nid = ccall((:EC_GROUP_get_curve_name, libcrypto), Cint, (Ptr{Cvoid},), c.group)
    name = c_string_bytes(
        ccall((:OBJ_nid2sn, libcrypto), Ptr{UInt8}, (Cint,), nid)
    )
    return Sfprintf(s, "<crypto_curve>(%s, %p)", String(name), n) >= 0
end

# PORT: crypto4pl.c crypto_curve_type
# DIVERGES: (4).
"The blob type of a curve (crypto4pl.c)."
const crypto_curve_type = PL_blob_t(
    UInt32(0), "crypto_curve", release_curve, compare_curve,
    write_curve, nothing, nothing, nothing
)

# PORT: crypto4pl.c unify_curve
# DIVERGES: (3).
"Unify `tcurve` with a blob for `curve`; else free it and `uninstantiation_error` (crypto4pl.c)."
function unify_curve(
    ld::PL_local_data{T}, tcurve::term_t, curve::PL_CRYPTO_CURVE
)::Bool where {T}
    gd = _query_gd(ld)
    n = crypto_handle_add!(gd.crypto_curves, curve)
    bytes = collect(reinterpret(UInt8, UInt64[hton(UInt64(n))]))
    if PL_unify_blob(ld, tcurve, bytes, length(bytes), crypto_curve_type)
        acquire_curve(curve, _deref_loc(ld, -(tcurve + 1))[2])
        return true
    end

    crypto_handle_release!(gd.crypto_curves, n)
    free_crypto_curve(curve)

    if PL_exception(ld, 0) == 0
        return PL_uninstantiation_error(ld, tcurve)
    end
    return false
end

# PORT: crypto4pl.c get_curve
# DIVERGES: (3); the curve is returned, `nothing` for the C's `false`.
"The curve of the blob in `tcurve`; else `type_error(crypto_curve, _)` (crypto4pl.c)."
function get_curve(
    ld::PL_local_data{T}, tcurve::term_t
)::Union{Nothing, PL_CRYPTO_CURVE} where {T}
    r = PL_get_blob(ld, tcurve)
    if r !== nothing && r[3] === crypto_curve_type
        c = crypto_handle(_query_gd(ld).crypto_curves, crypto_hash_blob_number(r[1]))
        c === nothing || return c::PL_CRYPTO_CURVE
    end
    PL_type_error(ld, "crypto_curve", tcurve)
    return nothing
end

# PORT: crypto4pl.c pl_crypto_name_curve
# DIVERGES: (1), (3), (5): the curve is a Julia object, so there is no `malloc` to fail.
"`crypto_name_curve(+Name, -Curve)`: the curve called `Name` (crypto4pl.c)."
function pl_crypto_name_curve(
    ld::PL_local_data{T}, tname::term_t, tcurve::term_t
)::foreign_t where {T}
    name = PL_get_chars(ld, tname, UInt32(CVT_ATOM | CVT_STRING | CVT_EXCEPTION))
    name === nothing && return FFALSE

    curve = PL_CRYPTO_CURVE(C_NULL, C_NULL, word(0))
    text = push!(copy(name), 0x00)
    nid = ccall((:OBJ_sn2nid, libcrypto), Cint, (Ptr{UInt8},), text)
    curve.group = ccall((:EC_GROUP_new_by_curve_name, libcrypto), Ptr{Cvoid}, (Cint,), nid)
    if curve.group != C_NULL
        curve.ctx = ccall((:BN_CTX_new, libcrypto), Ptr{Cvoid}, ())
    end
    if curve.group != C_NULL && curve.ctx != C_NULL
        return unify_curve(ld, tcurve, curve) ? FTRUE : FFALSE
    end
    free_crypto_curve(curve)
    raise_ssl_error(ld, ERR_get_error())
    return FFALSE
end

# PORT: crypto4pl.c pl_crypto_curve_order
# DIVERGES: (1), (5).
"`'_crypto_curve_order'(+Curve, -Hex)`: the order of the curve's group (crypto4pl.c)."
function pl_crypto_curve_order(
    ld::PL_local_data{T}, tcurve::term_t, torder::term_t
)::foreign_t where {T}
    curve = get_curve(ld, tcurve)
    curve === nothing && return FFALSE

    hex = nothing
    order = ccall((:BN_new, libcrypto), Ptr{Cvoid}, ())
    if order != C_NULL &&
        ccall(
        (:EC_GROUP_get_order, libcrypto), Cint, (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
        curve.group, order, curve.ctx
    ) != 0
        hex = crypto_bn2hex(order)
    end
    rc = hex !== nothing && crypto_unify_hex(ld, torder, hex)
    BN_free(order)

    if hex === nothing
        raise_ssl_error(ld, ERR_get_error())
        return FFALSE
    end
    return rc ? FTRUE : FFALSE
end

# ORIGINAL: `EC_POINT_get_affine_coordinates` of libcrypto.
function crypto_affine_coordinates(
    curve::PL_CRYPTO_CURVE, point::Ptr{Cvoid}, x::Ptr{Cvoid}, y::Ptr{Cvoid}
)::Bool
    return ccall(
        (:EC_POINT_get_affine_coordinates, libcrypto), Cint,
        (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
        curve.group, point, x, y, curve.ctx
    ) != 0
end

# PORT: crypto4pl.c pl_crypto_curve_generator
# DIVERGES: (1), (5).
"`'_crypto_curve_generator'(+Curve, -XHex, -YHex)`: the generator of the curve (crypto4pl.c)."
function pl_crypto_curve_generator(
    ld::PL_local_data{T}, tcurve::term_t, tx::term_t, ty::term_t
)::foreign_t where {T}
    curve = get_curve(ld, tcurve)
    curve === nothing && return FFALSE

    xhex = nothing
    yhex = nothing
    x = ccall((:BN_new, libcrypto), Ptr{Cvoid}, ())
    y = ccall((:BN_new, libcrypto), Ptr{Cvoid}, ())
    if x != C_NULL && y != C_NULL
        g = ccall(
            (:EC_GROUP_get0_generator, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), curve.group
        )
        if crypto_affine_coordinates(curve, g, x, y)
            xhex = crypto_bn2hex(x)
            xhex === nothing || (yhex = crypto_bn2hex(y))
        end
    end
    rc = false
    if xhex !== nothing && yhex !== nothing
        rc = crypto_unify_hex(ld, tx, xhex) && crypto_unify_hex(ld, ty, yhex)
    end
    BN_free(x)
    BN_free(y)

    if yhex === nothing
        raise_ssl_error(ld, ERR_get_error())
        return FFALSE
    end
    return rc ? FTRUE : FFALSE
end

# PORT: crypto4pl.c pl_crypto_curve_scalar_mult
# DIVERGES: (1), (5); a number given as the text `-` (no BIGNUM) takes the error arm.
"`'_crypto_curve_scalar_mult'(+Curve, +S, +X, +Y, -AHex, -BHex)`: the point `S` times (X,Y) (crypto4pl.c)."
function pl_crypto_curve_scalar_mult(
    ld::PL_local_data{T}, tcurve::term_t, ts::term_t, tx::term_t, ty::term_t,
    ta::term_t, tb::term_t
)::foreign_t where {T}
    curve = get_curve(ld, tcurve)
    curve === nothing && return FFALSE

    ahex = nothing
    bhex = nothing
    q = C_NULL
    r = C_NULL
    a = C_NULL
    b = C_NULL
    s = get_bn_arg(ld, 1, ts)
    x = s === nothing ? nothing : get_bn_arg(ld, 1, tx)
    y = x === nothing ? nothing : get_bn_arg(ld, 1, ty)
    if s !== nothing && x !== nothing && y !== nothing &&
        s != C_NULL && x != C_NULL && y != C_NULL
        q = ccall((:EC_POINT_new, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), curve.group)
        if q != C_NULL &&
            ccall(
            (:EC_POINT_set_affine_coordinates, libcrypto), Cint,
            (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
            curve.group, q, x, y, curve.ctx
        ) != 0
            r = ccall((:EC_POINT_new, libcrypto), Ptr{Cvoid}, (Ptr{Cvoid},), curve.group)
            if r != C_NULL &&
                ccall(
                (:EC_POINT_mul, libcrypto), Cint,
                (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
                curve.group, r, C_NULL, q, s, curve.ctx
            ) != 0
                a = ccall((:BN_new, libcrypto), Ptr{Cvoid}, ())
                b = ccall((:BN_new, libcrypto), Ptr{Cvoid}, ())
                if a != C_NULL && b != C_NULL && crypto_affine_coordinates(curve, r, a, b)
                    ahex = crypto_bn2hex(a)
                    ahex === nothing || (bhex = crypto_bn2hex(b))
                end
            end
        end
    end
    rc = false
    if ahex !== nothing && bhex !== nothing
        rc = crypto_unify_hex(ld, ta, ahex) && crypto_unify_hex(ld, tb, bhex)
    end

    BN_free(a)
    BN_free(b)
    s === nothing || BN_free(s)
    x === nothing || BN_free(x)
    y === nothing || BN_free(y)
    ccall((:EC_POINT_free, libcrypto), Cvoid, (Ptr{Cvoid},), q)
    ccall((:EC_POINT_free, libcrypto), Cvoid, (Ptr{Cvoid},), r)

    if bhex === nothing
        raise_ssl_error(ld, ERR_get_error())
        return FFALSE
    end
    return rc ? FTRUE : FFALSE
end

# PORT: crypto4pl.c crypto_lib_init
"One-time library initialization: nothing (OpenSSL needs no hooks for threads)."
crypto_lib_init()::Bool = true

# PORT: crypto4pl.c crypto_lib_exit
"One-time library exit calls: nothing."
crypto_lib_exit()::Int = 0

# PORT: crypto4pl.c crypto_set_debug
# DIVERGES: (1).
"`crypto_set_debug(+Level)`: set the debug level of the library (crypto4pl.c)."
function crypto_set_debug(ld::PL_local_data{T}, level::term_t)::foreign_t where {T}
    l = PL_get_integer_ex(ld, level)
    l === nothing && return FFALSE
    ssl_set_debug(l, crypto_debug_level)
    return FTRUE
end

#                  ******************************
#                  *         REGISTRATION       *
#                  ******************************

# ORIGINAL: the foreign frames of `crypto_n_random_bytes/2` and `'_crypto_password_hash_pbkdf2'/4`.
function pl_crypto_n_random_bytes2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_crypto_n_random_bytes(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: see above.
function pl_crypto_hash_context_new2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_crypto_hash_context_new(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: see above.
function pl_crypto_update_hash_context2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_crypto_update_hash_context(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: see above.
function pl_crypto_hash_context_copy2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_crypto_hash_context_copy(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: see above.
function pl_crypto_hash_context_hash2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_crypto_hash_context_hash(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: see above.
function pl_crypto_open_hash_stream3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_crypto_open_hash_stream(ld, PL__t0, PL__t0 + 1, PL__t0 + 2)
    end
end

# ORIGINAL: see above.
function pl_crypto_stream_hash_context2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_crypto_stream_hash_context(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: see above.
function pl_crypto_password_hash_pbkdf24_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_crypto_password_hash_pbkdf2(
            ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
        )
    end
end

# ORIGINAL: see above.
function pl_crypto_password_hash_bcrypt3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_crypto_password_hash_bcrypt(ld, PL__t0, PL__t0 + 1, PL__t0 + 2)
    end
end

# ORIGINAL: see above.
function pl_crypto_data_hkdf7_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_crypto_data_hkdf(
            ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__t0 + 4, PL__t0 + 5,
            PL__t0 + 6
        )
    end
end

# ORIGINAL: see above.
function pl_ecdsa_sign4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_ecdsa_sign(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3)
    end
end

# ORIGINAL: see above.
function pl_ecdsa_verify4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_ecdsa_verify(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3)
    end
end

# ORIGINAL: see above.
function pl_ed25519_seed_public_key2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_ed25519_seed_public_key(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: see above.
function pl_ed25519_sign4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_ed25519_sign(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3)
    end
end

# ORIGINAL: see above.
function pl_ed25519_verify4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_ed25519_verify(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3)
    end
end

# ORIGINAL: see above.
function pl_curve25519_scalar_mult3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_curve25519_scalar_mult(ld, PL__t0, PL__t0 + 1, PL__t0 + 2)
    end
end

# ORIGINAL: see above.
function pl_rsa_private_decrypt4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_rsa_private_decrypt(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3)
    end
end

# ORIGINAL: see above.
function pl_rsa_private_encrypt4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_rsa_private_encrypt(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3)
    end
end

# ORIGINAL: see above.
function pl_rsa_public_decrypt4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_rsa_public_decrypt(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3)
    end
end

# ORIGINAL: see above.
function pl_rsa_public_encrypt4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_rsa_public_encrypt(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3)
    end
end

# ORIGINAL: see above.
function pl_rsa_sign5_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_rsa_sign(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__t0 + 4)
    end
end

# ORIGINAL: see above.
function pl_rsa_verify5_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_rsa_verify(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__t0 + 4)
    end
end

# ORIGINAL: see above.
function pl_crypto_data_decrypt7_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_crypto_data_decrypt(
            ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__t0 + 4, PL__t0 + 5,
            PL__t0 + 6
        )
    end
end

# ORIGINAL: see above.
function pl_crypto_data_encrypt8_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_crypto_data_encrypt(
            ld,
            PL__t0,
            PL__t0 + 1,
            PL__t0 + 2,
            PL__t0 + 3,
            PL__t0 + 4,
            PL__t0 + 5,
            PL__t0 + 6,
            PL__t0 + 7
        )
    end
end

# ORIGINAL: see above.
function pl_crypto_modular_inverse3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_crypto_modular_inverse(ld, PL__t0, PL__t0 + 1, PL__t0 + 2)
    end
end

# ORIGINAL: see above.
function pl_crypto_generate_prime4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_crypto_generate_prime(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3)
    end
end

# ORIGINAL: see above.
function pl_crypto_is_prime2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_crypto_is_prime(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: see above.
function pl_crypto_name_curve2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_crypto_name_curve(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: see above.
function pl_crypto_curve_order2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_crypto_curve_order(ld, PL__t0, PL__t0 + 1)
    end
end

# ORIGINAL: see above.
function pl_crypto_curve_generator3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_crypto_curve_generator(ld, PL__t0, PL__t0 + 1, PL__t0 + 2)
    end
end

# ORIGINAL: see above.
function pl_crypto_curve_scalar_mult6_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        pl_crypto_curve_scalar_mult(
            ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__t0 + 4, PL__t0 + 5
        )
    end
end

# ORIGINAL: see above.
function crypto_set_debug1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return ssl_own_errors(ld.ssl_errors) do
        crypto_set_debug(ld, PL__t0)
    end
end

# PORT: crypto4pl.c install_crypto4pl as crypto4pl_extension
# (PL_register_foreign of the ported predicates, flags 0)
"crypto4pl.c's registration table."
const crypto4pl_extension = (
    PL_extension("crypto_n_random_bytes", 2, pl_crypto_n_random_bytes2_va, PL_FA_VARARGS),
    PL_extension("_crypto_context_new", 2, pl_crypto_hash_context_new2_va, PL_FA_VARARGS),
    PL_extension(
        "_crypto_update_hash_context", 2, pl_crypto_update_hash_context2_va, PL_FA_VARARGS
    ),
    PL_extension(
        "_crypto_hash_context_copy", 2, pl_crypto_hash_context_copy2_va, PL_FA_VARARGS
    ),
    PL_extension(
        "_crypto_hash_context_hash", 2, pl_crypto_hash_context_hash2_va, PL_FA_VARARGS
    ),
    PL_extension(
        "_crypto_open_hash_stream", 3, pl_crypto_open_hash_stream3_va, PL_FA_VARARGS
    ),
    PL_extension(
        "_crypto_stream_hash_context", 2, pl_crypto_stream_hash_context2_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "_crypto_password_hash_pbkdf2", 4, pl_crypto_password_hash_pbkdf24_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "_crypto_password_hash_bcrypt", 3, pl_crypto_password_hash_bcrypt3_va,
        PL_FA_VARARGS
    ),
    PL_extension("_crypto_data_hkdf", 7, pl_crypto_data_hkdf7_va, PL_FA_VARARGS),
    PL_extension(
        "_crypto_ecdsa_sign", 4, pl_ecdsa_sign4_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "_crypto_ecdsa_verify", 4, pl_ecdsa_verify4_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "_crypto_ed25519_seed_public_key", 2, pl_ed25519_seed_public_key2_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "_crypto_ed25519_sign", 4, pl_ed25519_sign4_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "_crypto_ed25519_verify", 4, pl_ed25519_verify4_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "_crypto_curve25519_scalar_mult", 3, pl_curve25519_scalar_mult3_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "rsa_private_decrypt", 4, pl_rsa_private_decrypt4_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "rsa_private_encrypt", 4, pl_rsa_private_encrypt4_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "rsa_public_decrypt", 4, pl_rsa_public_decrypt4_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "rsa_public_encrypt", 4, pl_rsa_public_encrypt4_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "rsa_sign", 5, pl_rsa_sign5_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "rsa_verify", 5, pl_rsa_verify5_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "_crypto_data_decrypt", 7, pl_crypto_data_decrypt7_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "_crypto_data_encrypt", 8, pl_crypto_data_encrypt8_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "_crypto_modular_inverse", 3, pl_crypto_modular_inverse3_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "_crypto_generate_prime", 4, pl_crypto_generate_prime4_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "_crypto_is_prime", 2, pl_crypto_is_prime2_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "crypto_name_curve", 2, pl_crypto_name_curve2_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "_crypto_curve_order", 2, pl_crypto_curve_order2_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "_crypto_curve_generator", 3, pl_crypto_curve_generator3_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "_crypto_curve_scalar_mult", 6, pl_crypto_curve_scalar_mult6_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "crypto_set_debug", 1, crypto_set_debug1_va,
        PL_FA_VARARGS
    )
)

# PORT: crypto4pl.c install_crypto4pl
"Register the blob types and the predicates of crypto4pl.c in the module `m` (crypto4pl.c `install_crypto4pl`)."
function install_crypto4pl(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    ssl_library(ld, libcrypto) || return nothing
    PL_register_blob_type(gd.atoms, crypto_hash_context_type)
    PL_register_blob_type(gd.atoms, crypto_curve_type)
    for (k, e) in enumerate(crypto4pl_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_CRYPTO4PL_FIRST + k, e.flags
        )
    end
    crypto_lib_init()
    return nothing
end

# PORT: crypto4pl.c uninstall_crypto4pl
"One-time exit calls of the library."
function uninstall_crypto4pl()::Nothing
    crypto_lib_exit()
    return nothing
end
