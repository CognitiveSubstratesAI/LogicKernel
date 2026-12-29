# UPSTREAM: swipl-devel packages/clib/hash_stream.c @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c)  2007-2015, University of Amsterdam,
# COPYRIGHT: VU University Amsterdam
#
# S13CCRY: the foreign half of library(hash_stream): `open_hash_stream/3` and `stream_hash/2`, a filter stream that
# hashes what passes through it, registered by `install_hashstream` when `use_foreign_library(foreign(hashstream))`
# runs. MD5 is packages/clib/md5.jl; SHA-1 and SHA-2 are called by their C names (`clib_sha1_ctx`, `sha1_begin`,
# `sha1_hash`, `sha1_end`, `sha2_ctx`, `sha2_begin`, `sha2_hash`, `sha2_end`: packages/clib/sha.jl).
#
# DIVERGES (named once here, cited by the functions):
#   (1) the context is the `AbstractSfilter` of the stream (src/os/pl-stream.jl) and `hash_functions` its methods;
#       the union `state` is the context's type parameter;
#   (2) varargs registration on the static-extension route (see files.jl (2), (5));
#   (3) the atoms `md5`..`sha512` are compared by name where they are used, not cached by the installer.

# PORT: hash_stream.c hash_algorithm
# DIVERGES: the members are `HASH_ALGORITHM_*`: sha4pl.c has an `enum` of its own with the same names (sha.jl).
@enum hash_algorithm::UInt8 begin
    HASH_ALGORITHM_MD5
    HASH_ALGORITHM_SHA1
    HASH_ALGORITHM_SHA224
    HASH_ALGORITHM_SHA256
    HASH_ALGORITHM_SHA384
    HASH_ALGORITHM_SHA512
end

# PORT: hash_stream.c hash_context
# DIVERGES: (1).
"The context of a hash stream: the original stream and the state of the running hash."
mutable struct hash_context{S} <: AbstractSfilter
    stream::IOSTREAM                            # original stream
    hash_stream::Union{Nothing, IOSTREAM}       # stream I'm handle of
    parent_encoding::IOENC                      # original encoding
    close_parent::Bool                          # close parent stream
    algorithm::hash_algorithm
    digest_size::Int
    state::S
end

# PORT: hash_stream.c unify_digest as hash_unify_digest
"Unify `t` with the atom of the hexadecimal digits of the first `len` bytes of `digest` (hash_stream.c)."
function hash_unify_digest(
    ld::PL_local_data{T}, t::term_t, digest::Vector{UInt8}, len::Int
)::Bool where {T}
    if len * 2 <= 256
        hex_output = Vector{UInt8}(undef, len * 2)
        hexd = codeunits("0123456789abcdef")
        for di in 1:len
            hex_output[2 * di - 1] = hexd[((digest[di] >> 4) & 0x0f) + 1]
            hex_output[2 * di] = hexd[(digest[di] & 0x0f) + 1]
        end
        return PL_unify_atom_nchars(ld, t, len * 2, hex_output)
    end
    PL_representation_error(ld, "digest_length")
    return false
end

# PORT: hash_stream.c alloc_hash_context
# DIVERGES: (1) the fields that upstream assigns after `memset` are arguments.
"A new context over the stream `s` (hash_stream.c)."
function alloc_hash_context(
    s::IOSTREAM, close_parent::Bool, algorithm::hash_algorithm, digest_size::Int, state::S
)::hash_context{S} where {S}
    return hash_context{S}(
        s, nothing, s.encoding, close_parent, algorithm, digest_size, state
    )
end

# PORT: hash_stream.c free_hash_context
# DIVERGES: `PL_free` is the garbage collector's.
"Unlink the filter from the original stream (hash_stream.c)."
function free_hash_context(ctx::hash_context)::Nothing
    ctx.stream.upstream === nothing || Sset_filter(ctx.stream, nothing)
    return nothing
end

# PORT: hash_stream.c hash_append
# DIVERGES: the data are `data[1:size]`; the `switch` on the algorithm is the dispatch on the state's type.
"Add `size` bytes of `data` to the running hash (hash_stream.c)."
function hash_append(ctx::hash_context, data::Vector{UInt8}, size::Int)::Nothing
    state = ctx.state
    if state isa md5_state_t
        md5_append(state, data, size)
    elseif ctx.algorithm == HASH_ALGORITHM_SHA1
        sha1_hash(data, size, state)
    else
        sha2_hash(data, size, state)
    end
    return nothing
end

# PORT: hash_stream.c hash_read as Sfilter_read
"Read from the original stream and hash what was read (hash_stream.c)."
function Sfilter_read(ctx::hash_context, mem::Vector{UInt8}, from::Int, size::Int)::Int
    buf = Vector{UInt8}(undef, size)
    rd = Sfread(buf, 1, size, ctx.stream)
    if rd >= 0
        hash_append(ctx, buf, rd)
        copyto!(mem, from, buf, 1, rd)
    end
    return rd
end

# PORT: hash_stream.c hash_write as Sfilter_write
# SYNC: 10.1.21 (packages-clib 5ff56f1)
"Hash the bytes and write them to the original stream (hash_stream.c)."
function Sfilter_write(ctx::hash_context, mem::Vector{UInt8}, from::Int, size::Int)::Int
    written = 0
    hash_append(ctx, mem[from:(from + size - 1)], size)
    while written < size
        wr = Sfwrite(mem, from + written, 1, size - written, ctx.stream)
        wr > 0 || return -1
        written += wr
    end
    return size
end

# PORT: hash_stream.c hash_control as Sfilter_control
"Allow a change of encoding; pass every other action to the original stream (hash_stream.c)."
function Sfilter_control(ctx::hash_context, op::Int, arg)::Int
    op == SIO_SETENCODING && return 0                       # allow switching encoding
    rc = S_control(ctx.stream, op, arg)
    # SYNC: 10.1.21 (packages-clib 5ff56f1): the flush of a stream without a control function is no error
    rc == SCONTROL_NONE && return op == SIO_FLUSHOUTPUT ? 0 : -1
    return rc
end

# PORT: hash_stream.c hash_close as Sfilter_close
"Restore the original stream, and close it with `close_parent` (hash_stream.c)."
function Sfilter_close(ctx::hash_context)::Int
    rc = 0
    ctx.stream.encoding = ctx.parent_encoding
    ctx.stream.upstream === nothing || Sset_filter(ctx.stream, nothing)
    ctx.close_parent && (rc = Sclose(ctx.stream))
    free_hash_context(ctx)
    return rc
end

# PORT: hash_stream.c get_hash_algorithm
# DIVERGES: returns the algorithm, or `nothing` with the error raised; (3).
"The algorithm the atom `t` names, or `nothing` (hash_stream.c)."
function get_hash_algorithm(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, hash_algorithm} where {T}
    a = PL_get_atom_ex(ld, t)
    a === nothing && return nothing
    name = _atom_name(a)
    name == "md5" && return HASH_ALGORITHM_MD5
    name == "sha1" && return HASH_ALGORITHM_SHA1
    name == "sha224" && return HASH_ALGORITHM_SHA224
    name == "sha256" && return HASH_ALGORITHM_SHA256
    name == "sha384" && return HASH_ALGORITHM_SHA384
    name == "sha512" && return HASH_ALGORITHM_SHA512
    PL_domain_error(ld, "algorithm", t)
    return nothing
end

# PORT: hash_stream.c digest_size as hash_digest_size
# DIVERGES: the sizes are the values of `SHA1_DIGEST_SIZE`..`SHA512_DIGEST_SIZE` (sha1.h, sha2.h).
"The number of bytes of the digest of `algorithm` (hash_stream.c)."
function hash_digest_size(algorithm::hash_algorithm)::Int
    algorithm == HASH_ALGORITHM_MD5 && return 16
    algorithm == HASH_ALGORITHM_SHA1 && return 20
    algorithm == HASH_ALGORITHM_SHA224 && return 28
    algorithm == HASH_ALGORITHM_SHA256 && return 32
    algorithm == HASH_ALGORITHM_SHA384 && return 48
    return 64
end

# PORT: hash_stream.c COPY_FLAGS as HASH_COPY_FLAGS
"The flags a hash stream takes over from the original stream."
const HASH_COPY_FLAGS =
    SIO_INPUT | SIO_OUTPUT | SIO_TEXT | SIO_REPXML | SIO_REPPL | SIO_RECORDPOS

# PORT: hash_stream.c hash_stream_options
"The options of `open_hash_stream/3` (hash_stream.c)."
const hash_stream_options = (
    PL_option_t(:algorithm, OPT_TERM), PL_option_t(:close_parent, OPT_BOOL)
)

# ORIGINAL (S13CCRY): the tail of `pl_stream_hash_open`, from `Snew` on, as a function of its own so that the state's
# type is one type in each call.
"Put the filter of `ctx` over the stream `s` and unify it with `new`."
function hash_open_filter(
    ld::PL_local_data{T}, new::term_t, ctx::hash_context, s::IOSTREAM
)::Bool where {T}
    s2 = Snew(ctx, (s.flags & HASH_COPY_FLAGS) | SIO_FBUF, Sfilterfunctions)
    s2.encoding = s.encoding
    ctx.parent_encoding = s.encoding
    s.encoding = ENC_OCTET
    ctx.hash_stream = s2
    if PL_unify_stream(ld, new, s2)
        Sset_filter(s, s2)
        return true                             # the caller releases `s`
    end
    ctx.close_parent = false                    # restores s and frees ctx
    Sclose(s2)
    return PL_uninstantiation_error(ld, new)
end

# PORT: hash_stream.c pl_stream_hash_open as pl_stream_hash_open3_va
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# (PL_register_foreign("open_hash_stream", 3, pl_stream_hash_open, 0))
# DIVERGES: (2) varargs; `Snew` does not fail for want of memory.
"`open_hash_stream(+OrgStream, -HashStream, +Options)` (hash_stream.c)."
function pl_stream_hash_open3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    org = PL__t0
    new = PL__t0 + 1
    options = PL__t0 + 2

    vals = PL_scan_options(ld, options, 0, "hash_option", hash_stream_options)
    vals === nothing && return FFALSE
    algorithm = HASH_ALGORITHM_SHA1
    if vals[1] !== nothing
        a = get_hash_algorithm(ld, vals[1]::Int)
        a === nothing && return FFALSE
        algorithm = a
    end
    close_parent = vals[2] === nothing ? true : vals[2]::Bool

    s = PL_get_stream_handle(ld, org)
    s === nothing && return FFALSE                          # Error

    size = hash_digest_size(algorithm)
    ok = if algorithm == HASH_ALGORITHM_MD5
        state = md5_state_t()
        md5_init(state)
        ctx = alloc_hash_context(s, close_parent, algorithm, size, state)
        hash_open_filter(ld, new, ctx, s)
    elseif algorithm == HASH_ALGORITHM_SHA1
        state1 = clib_sha1_ctx()
        sha1_begin(state1)
        ctx1 = alloc_hash_context(s, close_parent, algorithm, size, state1)
        hash_open_filter(ld, new, ctx1, s)
    else
        state2 = sha2_ctx()
        sha2_begin(size, state2)
        ctx2 = alloc_hash_context(s, close_parent, algorithm, size, state2)
        hash_open_filter(ld, new, ctx2, s)
    end
    PL_release_stream(ld, s)
    return ok ? FTRUE : FFALSE
end

# ORIGINAL (S13CCRY): C's assignment of the struct (`copy = *ctx`) for the states, which hold vectors here.
"A copy of the state of a running hash."
function hash_state_copy(s::md5_state_t)::md5_state_t
    c = md5_state_t()
    copyto!(c.count, s.count)
    copyto!(c.abcd, s.abcd)
    copyto!(c.buf, s.buf)
    return c
end
function hash_state_copy(s::clib_sha1_ctx)::clib_sha1_ctx
    c = clib_sha1_ctx()
    c.count = s.count
    copyto!(c.hash, s.hash)
    copyto!(c.wbuf, s.wbuf)
    return c
end
function hash_state_copy(s::sha2_ctx)::sha2_ctx
    c = sha2_ctx()
    c.sha2_len = s.sha2_len
    c.ctx256.count = s.ctx256.count
    copyto!(c.ctx256.hash, s.ctx256.hash)
    copyto!(c.ctx256.wbuf, s.ctx256.wbuf)
    c.ctx512.count = s.ctx512.count
    copyto!(c.ctx512.hash, s.ctx512.hash)
    copyto!(c.ctx512.wbuf, s.ctx512.wbuf)
    return c
end

# ORIGINAL (S13CCRY): the `switch` of `pl_stream_hash` on the algorithm, behind the barrier of the filter's type.
# SYNC: 10.1.21 (packages-clib 5ff56f1): a copy of the state is finished, so that the stream can go on.
"Finish a copy of the hash of `ctx` into `hval`."
function hash_finish(ctx::hash_context, hval::Vector{UInt8})::Nothing
    state = ctx.state
    if state isa md5_state_t
        copyto!(hval, md5_finish(hash_state_copy(state)))
    elseif state isa clib_sha1_ctx                      # HASH_ALGORITHM_SHA1: the state was made for the algorithm
        copyto!(hval, sha1_end(hash_state_copy(state)))
    else
        copyto!(hval, sha2_end(hash_state_copy(state::sha2_ctx)))
    end
    return nothing
end

# PORT: hash_stream.c pl_stream_hash as pl_stream_hash2_va
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# (PL_register_foreign("stream_hash", 2, pl_stream_hash, 0))
# DIVERGES: (2) varargs.
"`stream_hash(+HashStream, -Hash)`: the digest of what passed through the stream (hash_stream.c)."
function pl_stream_hash2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    stream = PL__t0
    hash = PL__t0 + 1

    s = PL_get_stream_handle(ld, stream)
    s === nothing && return FFALSE
    if Sferror(s) != 0 || ((s.flags & SIO_OUTPUT) != 0 && Sflush(s) < 0)
        PL_release_stream(ld, s)                            # raises the error if any
        return FFALSE
    end

    f = s.filter
    ctx = s.functions == Sfilterfunctions && f !== nothing ? f[] : nothing
    if !(
        ctx isa hash_context{md5_state_t} || ctx isa hash_context{clib_sha1_ctx} ||
        ctx isa hash_context{sha2_ctx}
    )                                                       # s->functions != &hash_functions
        PL_release_stream(ld, s)
        PL_domain_error(ld, "hash_stream", stream)
        return FFALSE
    end

    hval = Vector{UInt8}(undef, 64)                         # SHA2_MAX_DIGEST_SIZE
    hash_finish(ctx, hval)
    rc = hash_unify_digest(ld, hash, hval, ctx.digest_size)

    PL_release_stream(ld, s)
    return rc ? FTRUE : FFALSE
end

# PORT: hash_stream.c install_hashstream as clib_hashstream_extension
# (PL_register_foreign("open_hash_stream", 3, pl_stream_hash_open, 0) and "stream_hash", 2)
"hash_stream.c's registration table (`install_hashstream`'s `PL_register_foreign` calls)."
const clib_hashstream_extension = (
    PL_extension("open_hash_stream", 3, pl_stream_hash_open3_va, PL_FA_VARARGS),
    PL_extension("stream_hash", 2, pl_stream_hash2_va, PL_FA_VARARGS)
)

# PORT: hash_stream.c install_hashstream
# DIVERGES: (2) binds each predicate into `m` at `_EXT_HASHSTREAM_FIRST + k` (src/pl-ext.jl); (3).
"Register the predicates of library(hash_stream) in the module `m` (hash_stream.c `install_hashstream`)."
function install_hashstream(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(clib_hashstream_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_HASHSTREAM_FIRST + k, e.flags
        )
    end
    return nothing
end
