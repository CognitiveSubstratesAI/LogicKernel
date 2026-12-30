# UPSTREAM: swipl-devel packages/clib/memfile.c @ ed3593ebb246
# UPSTREAM: swipl-devel packages/clib/error.c @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c)  2001-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13CMEMF (packages/clib/memfile.c): the foreign half of library(memory_file) (packages/clib/memfile.pl),
# registered by `install_memfile` when `use_foreign_library(foreign(memfile))` runs through
# `call_shared_object_function/2` (src/pl-load.jl). A memory file is a gap buffer; its stream is a stream over
# `Sfilterfunctions` whose record is the memory file itself (upstream: `Snew(m, flags, &memfile_functions)`).
#
# DIVERGES (named once here, cited by the functions):
#   (1) the mutex of a memory file is a `ReentrantLock`; `LOCK` and `UNLOCK` are `lock` and `unlock`; the code between
#       `get_memfile` and `release_memfile` is a `try` whose `finally` unlocks (upstream: the label `out`), because a
#       Julia function may throw there; `pthread_mutex_destroy` has nothing to do;
#   (2) the predicates use the `PL_FA_VARARGS` convention (`t0, ac, ctx`) where upstream registers flags 0;
#   (3) the library is reached by the static-extension route, not by a shared object;
#   (4) `PL_register_atom`/`PL_unregister_atom` take the atom table (`atoms`; upstream has one global table), kept in
#       the record, because a stream function has no local data;
#   (5) the `<memory_file>` blob's bytes are the memory file's number in `gd.memory_files`, big-endian (their
#       numbers are in the order of creation; upstream's blob is the C pointer and `compare_memfile_symbols`
#       compares addresses); the release of the blob empties that place, which is not used again;
#   (6) `check_memfile` and its `check_utf8_seq` are not ported: they are under `O_SECURE`, which nothing defines, and
#       `check_memfile(mf)` is `(void)0` without it;
#   (7) `clean_memory_file` leaves the sizes of a file whose data it dropped (`free_on_close`); there is no data
#       to read then, and a UTF-8 file's sizes and positions are refused by name (`_memfile_data`).

# PORT: memfile.c MEMFILE_MAGIC
"The magic number of a live memory file (memfile.c)."
const MEMFILE_MAGIC = 0x5624a6b3
# PORT: memfile.c MEMFILE_CMAGIC
"The magic number of a destroyed memory file (memfile.c)."
const MEMFILE_CMAGIC = 0x5624a6b7
# PORT: memfile.c NOSIZE as MEMFILE_NOSIZE
# DIVERGES: `(size_t)-1` is -1 of an `Int`.
"No size (memfile.c)."
const MEMFILE_NOSIZE = -1
# PORT: memfile.c V_CHARCOUNT
"`pos_cache.valid`: the character count is valid (memfile.c)."
const V_CHARCOUNT = UInt32(0x01)
# PORT: memfile.c OUTOFRANGE as MF_OUTOFRANGE
# DIVERGES: the answers of `mf_skip` and `skip_lines` are these three `Int`s (C: `OUTOFRANGE`, `FALSE`, `TRUE`).
"The memory file is too small (memfile.c)."
const MF_OUTOFRANGE = -1
const MF_FALSE = 0
const MF_TRUE = 1

# PORT: memfile.c pos_cache
# DIVERGES: `line_no` and `line_pos` (`V_LINENO`, `V_LINEPOS`) are never written or read and are left out.
"The cached position of a memory file: byte `byte_count` is character `char_count` (memfile.c)."
mutable struct pos_cache
    byte_count::Int
    char_count::Int
    valid::UInt32
end

# PORT: memfile.c memfile as clib_memfile
# DIVERGES: (1); `data` is a byte vector (empty for NULL, its length `end_`), `end` is `end_`; `atom` says
# whether the file was made from an atom (the bytes are a copy of the atom's); `mode` is a `Symbol`
# (`:none` for 0); `atom` is the atom word (0: none); (4) `atoms`. Named `clib_memfile`: `memfile` is pl-stream.c's.
"A memory file: a gap buffer with the stream open on it (memfile.c)."
mutable struct clib_memfile <: AbstractSfilter
    data::Vector{UInt8}                 # data of the file
    end_::Int                           # end of buffer
    gap_start::Int                      # insertion point
    gap_size::Int                       # insertion hole
    char_count::Int                     # size in characters
    const pcache::pos_cache             # cached position
    here::Int                           # read pointer
    stream::Union{Nothing, IOSTREAM}    # stream hanging onto it
    symbol::word                        # <memory_file>(%p): the blob's atom; 0: freed
    atom::word                          # created from atom
    mode::Symbol                        # current open mode
    const mutex::ReentrantLock          # our lock
    magic::UInt32                       # MEMFILE_MAGIC
    free_on_close::Bool                 # free if it is closed
    encoding::IOENC                     # encoding of the data
    atoms::Union{Nothing, atoms_t}      # (4) the table of `symbol` and `atom`
end

# ORIGINAL: `calloc(1, sizeof(*m))` and the fields `new_memory_file` and `atom_to_memory_file` set.
"A new empty memory file."
_new_clib_memfile()::clib_memfile = clib_memfile(
    UInt8[], 0, 0, 0, 0, pos_cache(0, 0, UInt32(0)), 0, nothing, word(0), word(0),
    :none,
    ReentrantLock(), MEMFILE_MAGIC, false, ENC_UTF8, nothing
)

# ── the blob ────────────────────────────────────────────────────────────────────────────────────

# ORIGINAL: upstream's `PL_blob_data(symbol, NULL, NULL)` of a memory-file blob: the number in its bytes, (5).
"The number of the memory file the blob bytes `b` hold."
function _memfile_serial(b::Vector{UInt8})::Int
    n = 0
    for i in 1:8
        n = (n << 8) | Int(b[i])
    end
    return n
end
"The memory file whose number the blob bytes `b` hold."
_memfile_of_bytes(gd::PL_global_data, b::Vector{UInt8})::clib_memfile =
    gd.memory_files[_memfile_serial(b)]::clib_memfile

# PORT: memfile.c acquire_memfile_symbol
# DIVERGES: (5): the file is the argument (upstream: `PL_blob_data` of the atom; here the blob holds the file's number).
"The `acquire` hook of the memory file blob: the file holds its symbol."
function acquire_memfile_symbol(mf::clib_memfile, symbol::word)::Nothing
    mf.symbol = symbol
    return nothing
end

# PORT: memfile.c release_memfile_symbol
# DIVERGES: (5) `free(m)` empties the file's place in `gd.memory_files`.
"The `release` hook of the memory-file blob: destroy the memory file; true (memfile.c)."
function release_memfile_symbol(ld::PL_local_data, aref::word)::Bool
    gd = _query_gd(ld)
    n = _memfile_serial(PL_blob_data(gd.atoms, aref)[1]::Vector{UInt8})
    mf = gd.memory_files[n]
    mf === nothing && return true
    destroy_memory_file(mf::clib_memfile)
    gd.memory_files[n] = nothing
    return true
end

# PORT: memfile.c compare_memfile_symbols
# DIVERGES: (5) the numbers stand for the addresses.
"Order two memory-file blobs: -1, 0 or 1 (memfile.c)."
function compare_memfile_symbols(ld::PL_local_data{T}, a::word, b::word)::Int where {T}
    gd = _query_gd(ld)
    na = _memfile_serial(PL_blob_data(gd.atoms, a)[1]::Vector{UInt8})
    nb = _memfile_serial(PL_blob_data(gd.atoms, b)[1]::Vector{UInt8})
    return cmp(na, nb)
end

# PORT: memfile.c write_memfile_symbol
# DIVERGES: (5) the `%p` of upstream's pointer is the memory file's number.
"Write the memory-file blob `aref` as `<memory_file>(0x...)` (memfile.c)."
function write_memfile_symbol(
    ld::PL_local_data{T}, s::IOSTREAM, aref::word, flags::Int
)::Bool where {T}
    gd = _query_gd(ld)
    n = _memfile_serial(PL_blob_data(gd.atoms, aref)[1]::Vector{UInt8})
    Sfprintf(s, "<memory_file>(%p)", n)
    return true
end

# PORT: memfile.c memfile_blob
"The blob type of a memory file (memfile.c `memfile_blob`)."
const memfile_blob = PL_blob_t(
    PL_BLOB_NOCOPY, "memory_file", release_memfile_symbol, compare_memfile_symbols,
    write_memfile_symbol,
    acquire_memfile_symbol, nothing, nothing
)

# PORT: memfile.c unify_memfile
# DIVERGES: (5) the file gets its number here.
"Unify `handle` with a new blob of the memory file `mf` (memfile.c)."
function unify_memfile(
    ld::PL_local_data{T}, handle::term_t, mf::clib_memfile
)::Bool where {T}
    gd = _query_gd(ld)
    serial = registry_add!(gd.memory_files, mf)     # its own number: other threads add too
    bytes = collect(reinterpret(UInt8, UInt64[hton(UInt64(serial))]))
    mf.atoms = gd.atoms
    a = PL_new_blob(ld, bytes, length(bytes), memfile_blob, mf)     # PL_unify_blob: lookupBlob
    rc = PL_unify_atom(ld, handle, a)
    PL_unregister_atom(ld, a)                                   # PL_unify_blob: the reference of lookupBlob
    rc && return true
    PL_is_variable(ld, handle) || return PL_uninstantiation_error(ld, handle)
    return false                                                # (resource) error
end

# PORT: memfile.c get_memfile
# DIVERGES: (1); returns the memory file, or `nothing` after the error.
"The memory file `handle` holds, locked: `release_memfile` unlocks it; else raise the error and `nothing` (memfile.c)."
function get_memfile(
    ld::PL_local_data{T}, handle::term_t
)::Union{Nothing, clib_memfile} where {T}
    r = PL_get_blob(ld, handle)
    if r !== nothing && r[3] === memfile_blob
        mf = _memfile_of_bytes(_query_gd(ld), r[1])
        @assert mf.magic == MEMFILE_MAGIC
        lock(mf.mutex)                                          # LOCK(mf)
        mf.symbol != 0 && return mf
        unlock(mf.mutex)                                        # UNLOCK(mf)
        PL_permission_error(ld, "access", "freed_memory_file", handle)
        return nothing
    end
    PL_type_error(ld, "memory_file", handle)
    return nothing
end

# PORT: memfile.c release_memfile
# DIVERGES: (1).
"Unlock the memory file `get_memfile` answered (memfile.c)."
function release_memfile(mf::clib_memfile)::Nothing
    unlock(mf.mutex)                                            # UNLOCK(mf)
    return nothing
end

# PORT: memfile.c empty_memory_file
"Make `m` an empty UTF-8 memory file (memfile.c)."
function empty_memory_file(m::clib_memfile)::Nothing
    m.encoding = ENC_UTF8
    m.data = UInt8[]
    m.end_ = 0
    m.gap_start = 0
    m.gap_size = 0
    m.char_count = MEMFILE_NOSIZE
    m.pcache.valid = 0
    m.here = 0
    return nothing
end

# PORT: memfile.c new_memory_file as pl_new_memory_file_1_va
# DIVERGES: (2); no allocation fails (`resource_error(memory)`); (1).
"`new_memory_file(-Handle)` (memfile.c)."
function pl_new_memory_file_1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    m = _new_clib_memfile()
    unify_memfile(ld, PL__t0, m) && return true
    destroy_memory_file(m)
    return false
end

# PORT: memfile.c clean_memory_file
# DIVERGES: (4).
"Close the stream of `m` and drop its data (memfile.c)."
function clean_memory_file(m::clib_memfile)::Nothing
    s = m.stream
    if s !== nothing
        Sclose(s)
        m.stream = nothing
    end
    if m.atom != 0                                              # PL_unregister_atom(m->atom)
        PL_unregister_atom(m.atoms::atoms_t, m.atom)
        m.atom = word(0)
    end
    m.data = UInt8[]
    return nothing
end

# ORIGINAL: the refusal of (7).
"Refuse to read the data of `m` when `free_on_close` dropped it, (7)."
function _memfile_data(ld::PL_local_data{T}, m::clib_memfile)::Nothing where {T}
    length(m.data) < m.end_ && throw(
        NotPortedError{T}(
            mk_sym(T, :memory_file), "a memory file whose data free_on_close dropped",
            "S13CMEMF: clean_memory_file dropped the data and left the sizes (memfile.c)"
        )
    )
    return nothing
end

# PORT: memfile.c destroy_memory_file
"Clean `m` and mark it destroyed (memfile.c)."
function destroy_memory_file(m::clib_memfile)::Bool
    clean_memory_file(m)
    m.magic = MEMFILE_CMAGIC
    return true
end

# PORT: memfile.c free_memory_file as pl_free_memory_file_1_va
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: (2).
"`free_memory_file(+Handle)` (memfile.c)."
function pl_free_memory_file_1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    m = get_memfile(ld, PL__t0)
    m === nothing && return false
    try
        clean_memory_file(m)                                    # Sfilter_close needs m.symbol
        m.symbol = word(0)
        return true
    finally
        release_memfile(m)
    end
end

# ── the stream functions ────────────────────────────────────────────────────────────────────────

# PORT: memfile.c read_memfile as Sfilter_read
"Read up to `size` bytes from the memory file into `mem` at `from` (memfile.c)."
function Sfilter_read(m::clib_memfile, mem::Vector{UInt8}, from::Int, size::Int)::Int
    done = 0
    if m.here < m.gap_start
        before_gap = m.gap_start - m.here
        if size <= before_gap
            copyto!(mem, from, m.data, m.here + 1, size)
            m.here += size
            return size
        end
        copyto!(mem, from, m.data, m.here + 1, before_gap)
        m.here += before_gap
        done = before_gap
    end

    left = size - done                                  # we are now after the gap
    start = m.here + m.gap_size
    avail = m.end_ - start
    if avail < left
        left = avail
        size = done + avail
    end
    m.here += left
    copyto!(mem, from + done, m.data, start + 1, left)
    return size
end

# PORT: memfile.c memfile_nextsize
"The buffer size for `needed` bytes (memfile.c)."
function memfile_nextsize(needed::Int)::Int
    size = 512
    while size < needed
        size *= 2
    end
    return size
end

# PORT: memfile.c ensure_gap_size
# DIVERGES: an allocation that fails throws in Julia, so the answer is always 0.
"Make the gap of `m` at least `size` bytes: 0 (memfile.c)."
function ensure_gap_size(m::clib_memfile, size::Int)::Int
    if m.gap_size < size
        nextsize = memfile_nextsize(m.end_ + (size - m.gap_size))
        after_gap = m.end_ - (m.gap_start + m.gap_size)
        resize!(m.data, nextsize)
        copyto!(m.data, nextsize - after_gap + 1, m.data, m.end_ - after_gap + 1, after_gap)
        m.gap_size += nextsize - m.end_
        m.end_ = nextsize
    end
    return 0
end

# PORT: memfile.c move_gap_to
"Move the gap of `m` to byte `to` (memfile.c)."
function move_gap_to(m::clib_memfile, to::Int)::Nothing
    @assert to <= m.end_ - m.gap_size
    if to != m.gap_start
        if to > m.gap_start                             # move forwards
            copyto!(
                m.data, m.gap_start + 1, m.data, m.gap_start + m.gap_size + 1,
                to - m.gap_start
            )
        else                                            # move backwards
            copyto!(m.data, to + m.gap_size + 1, m.data, to + 1, m.gap_start - to)
        end
        m.gap_start = to
    end
    return nothing
end

# PORT: memfile.c write_memfile
# DIVERGES: the bytes are `size` bytes of `buf` from index `from`.
"Write `size` bytes at the gap of `m`, over the following ones in mode `update` (memfile.c)."
function write_memfile(m::clib_memfile, buf::Vector{UInt8}, from::Int, size::Int)::Int
    if size > 0
        m.char_count = MEMFILE_NOSIZE                   # TBD: Dynamically update?
        m.gap_start < m.pcache.byte_count && (m.pcache.valid = 0)
        if m.mode === :update
            start = m.gap_start + m.gap_size
            after = m.end_ - start
            if size > after
                rc = ensure_gap_size(m, size - after)
                rc != 0 && return rc
                m.gap_size -= size - after
            end
            copyto!(m.data, m.gap_start + 1, buf, from, size)
            m.gap_start += size
        else
            rc = ensure_gap_size(m, size)
            rc != 0 && return rc
            copyto!(m.data, m.gap_start + 1, buf, from, size)
            m.gap_start += size
            m.gap_size -= size
        end
    end
    return size
end

# PORT: memfile.c write_memfile as Sfilter_write
"The write function of a memory-file stream (memfile.c)."
Sfilter_write(m::clib_memfile, mem::Vector{UInt8}, from::Int, size::Int)::Int =
    write_memfile(
        m, mem, from, size
    )

# PORT: memfile.c seek64_memfile
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: `errno` is the caller's (`Sfilter_seek64` reports EINVAL).
"Seek in the memory file: the new byte position, or -1 (memfile.c)."
function seek64_memfile(m::clib_memfile, offset::Int64, whence::Int)::Int64
    if whence == SIO_SEEK_SET
    elseif whence == SIO_SEEK_CUR
        offset += m.here
    elseif whence == SIO_SEEK_END
        offset += m.end_ - m.gap_size
    else
        return Int64(-1)
    end
    (offset < 0 || offset > m.end_ - m.gap_size) && return Int64(-1)
    s = m.stream::IOSTREAM
    if (s.flags & SIO_INPUT) != 0                       # reading
        m.here = offset
    else
        move_gap_to(m, Int(offset))
    end
    return offset
end

# PORT: memfile.c seek_memfile
"Seek in the memory file with a `long` offset: the new position, or -1 (memfile.c)."
seek_memfile(m::clib_memfile, offset::Clong, whence::Int)::Clong =
    Clong(seek64_memfile(m, Int64(offset), whence))

# ORIGINAL (S13FSEEK): the two seek entries of `memfile_functions`, `seek_memfile` and `seek64_memfile`.
"A memory-file stream has both seek functions (memfile.c `memfile_functions`)."
Sfilter_seek_slots(::clib_memfile)::Int = SSLOT_SEEK | SSLOT_SEEK64

# ORIGINAL (S13FSEEK): the call through the `seek64` pointer, and the `errno` `seek64_memfile` leaves.
"The seek of a memory-file stream: `seek64_memfile` and the `errno` it sets (memfile.c)."
function Sfilter_seek64(m::clib_memfile, pos::Int64, whence::Int)::Tuple{Int64, Int}
    r = seek64_memfile(m, pos, whence)
    return (r, r < 0 ? EINVAL : 0)
end

# PORT: memfile.c close_memfile as Sfilter_close
# DIVERGES: (4); a stream `open_memory_file4` could not unify, which counted no reference, gives none back.
"Closing the stream of a memory file: its reference on the blob goes (memfile.c)."
function Sfilter_close(m::clib_memfile)::Int
    counted = m.stream !== nothing
    m.stream = nothing
    m.mode = :none
    m.free_on_close && clean_memory_file(m)
    atoms = m.atoms
    counted && atoms !== nothing && PL_unregister_atom(atoms, m.symbol)
    return 0
end

# ── opening ─────────────────────────────────────────────────────────────────────────────────────

# PORT: error.c pl_error as memfile_permission_error
# The id `ERR_PERMISSION` of packages/clib/error.c, `permission_error(Op, ObjType, Obj)`.
"`pl_error(pred, arity, msg, ERR_PERMISSION, obj, op, objtype)` of packages/clib/error.c."
function memfile_permission_error(
    ld::PL_local_data{T}, pred::String, arity::Int, msg::String, obj::term_t, op::String,
    objtype::String
)::Bool where {T}
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return false
    except = PL_new_term_ref(ld)
    formal = PL_new_term_ref(ld)
    swi = PL_new_term_ref(ld)
    PL_cons_functor(
        ld, formal, _err_functor(ld, :permission_error, 3),
        _err_atom(ld, mk_sym(T, Symbol(op))), _err_atom(ld, mk_sym(T, Symbol(objtype))), obj
    )
    return _clib_raise(ld, fid, except, formal, swi, pred, arity, msg)
end

# PORT: error.c pl_error as memfile_domain_error
# The id `ERR_DOMAIN` of packages/clib/error.c, `domain_error(Expected, Actual)`.
"`pl_error(pred, arity, NULL, ERR_DOMAIN, actual, expected)` of packages/clib/error.c."
function memfile_domain_error(
    ld::PL_local_data{T}, pred::String, arity::Int, actual::term_t, expected::String
)::Bool where {T}
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return false
    except = PL_new_term_ref(ld)
    formal = PL_new_term_ref(ld)
    swi = PL_new_term_ref(ld)
    PL_cons_functor(
        ld, formal, _err_functor(ld, :domain_error, 2),
        _err_atom(ld, mk_sym(T, Symbol(expected))), actual
    )
    return _clib_raise(ld, fid, except, formal, swi, pred, arity, "")
end

# PORT: memfile.c alreadyOpen
"The permission error of an operation on an open memory file (memfile.c)."
alreadyOpen(ld::PL_local_data{T}, handle::term_t, op::String) where {T} =
    memfile_permission_error(
        ld, "", 0, "already open", handle, op, "memory_file"
    )

# PORT: memfile.c encoding_names as memfile_encoding_names
# DIVERGES: upstream's `ENC_UNICODE_BE` and `ENC_UNICODE_LE` are the kernel's `ENC_UTF16BE` and `ENC_UTF16LE`.
"The encoding atoms of library(memory_file) (memfile.c)."
const memfile_encoding_names = (
    (:unknown, ENC_UNKNOWN), (:octet, ENC_OCTET), (:ascii, ENC_ASCII),
    (:iso_latin_1, ENC_ISO_LATIN_1), (:text, ENC_ANSI), (:utf8, ENC_UTF8),
    (:unicode_be, ENC_UTF16BE), (:unicode_le, ENC_UTF16LE), (:wchar_t, ENC_WCHAR)
)

# PORT: memfile.c atom_to_encoding
"The encoding the atom named `a` stands for, `ENC_UNKNOWN` for none (memfile.c)."
function atom_to_encoding(a::String)::IOENC
    for (name, code) in memfile_encoding_names
        a == String(name) && return code
    end
    return ENC_UNKNOWN
end

# PORT: memfile.c get_encoding as mf_get_encoding
# DIVERGES: returns the encoding, or `nothing` after the error.
"The encoding `t` names, or `nothing` after `domain_error` or `type_error` (memfile.c)."
function mf_get_encoding(ld::PL_local_data{T}, t::term_t)::Union{Nothing, IOENC} where {T}
    en = PL_get_atom(ld, t)
    if en !== nothing
        encoding = atom_to_encoding(_atom_name(en))
        if encoding == ENC_UNKNOWN
            PL_domain_error(ld, "encoding", t)
            return nothing
        end
        return encoding
    end
    PL_type_error(ld, "encoding", t)
    return nothing
end

# PORT: memfile.c mf_option_specs
"The options of `open_memory_file/4` (memfile.c)."
const mf_option_specs = (
    PL_option_t(:encoding, OPT_TERM), PL_option_t(:free_on_close, OPT_BOOL)
)

# PORT: memfile.c open_memory_file4 as pl_open_memory_file_4_va
# DIVERGES: (1), (2); `Snew` does not fail (`ERR_ERRNO`); the C `goto out` are returns.
"`open_memory_file(+Handle, +Mode, -Stream, +Options)` (memfile.c)."
function pl_open_memory_file_4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return open_memory_file4(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3)
end

# PORT: memfile.c open_memory_file4
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# (the body; `options` 0 is `open_memory_file/3`)
"Open the stream of a memory file (memfile.c)."
function open_memory_file4(
    ld::PL_local_data{T}, handle::term_t, mode::term_t, stream::term_t, options::term_t
)::Bool where {T}
    m = get_memfile(ld, handle)
    m === nothing && return false
    try
        flags = SIO_FBUF | SIO_RECORDPOS                # locked: may be freed by another thread
        free_on_close = false

        m.stream === nothing || return alreadyOpen(ld, handle, "open")
        a = PL_get_atom(ld, mode)
        a === nothing && return pl_error(
            ld, CLIB_ERR_ARGTYPE, 2, mode, "io_mode"; pred="open_memory_file", arity=3
        )
        iom = _sym_of_text(_atom_name(a))               # a text with the character 0 is a domain error below

        encoding = m.encoding

        if options != 0
            values = PL_scan_options(
                ld, options, 0, "memory_file_option", mf_option_specs
            )
            values === nothing && return false
            enc = values[1]
            foc = values[2]
            foc isa Bool && (free_on_close = foc)
            if enc isa Int
                e = mf_get_encoding(ld, enc)
                e === nothing && return false
                encoding = e
            end
        end

        if iom === :write || iom === :append || iom === :update || iom === :insert
            flags |= SIO_OUTPUT
            m.atom != 0 && return memfile_permission_error(
                ld, "open_memory_file", 3, "read only", handle, "modify", "memory_file"
            )
            if iom === :write
                empty_memory_file(m)
                m.encoding = encoding
            else
                m.encoding == encoding || return memfile_permission_error(
                    ld, "open_memory_file", 3, "inconsistent encoding", handle,
                    String(iom),
                    "memory_file"
                )
                move_gap_to(m, iom === :append ? m.end_ - m.gap_size : 0)
            end
        elseif iom === :read
            flags |= SIO_INPUT
            m.free_on_close = free_on_close
            m.here = 0
        else
            return memfile_domain_error(ld, "open_memory_file", 3, mode, "io_mode")
        end

        encoding != ENC_OCTET && (flags |= SIO_TEXT)

        fd = Snew(m, UInt32(flags), Sfilterfunctions)
        initStreamLocale(ld, fd)                    # pl-stream.c Snew

        rc = PL_unify_stream(ld, stream, fd)
        if rc
            fd.encoding = encoding
            fd.newline = SIO_NL_POSIX
            m.stream = fd
            m.mode = iom
            PL_register_atom(ld.atoms, m.symbol)
        else
            Sclose(fd, ld)
        end
        return rc
    finally
        release_memfile(m)
    end
end

# PORT: memfile.c open_memory_file as pl_open_memory_file_3_va
# DIVERGES: (2).
"`open_memory_file(+Handle, +Mode, -Stream)` (memfile.c)."
function pl_open_memory_file_3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return open_memory_file4(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, 0)
end

# ── sizes and positions ─────────────────────────────────────────────────────────────────────────

# PORT: memfile.c get_size_mf
# DIVERGES: returns the size, or `nothing` where upstream answers false; upstream's `assert(0)` for an encoding
# without a size (`text`) is `__assert_fail`, then nothing (the `return FALSE`).
"The number of characters of `m` read as `encoding` (memfile.c)."
function get_size_mf(
    ld::PL_local_data{T}, m::clib_memfile, encoding::IOENC
)::Union{Nothing, Int} where {T}
    m.char_count != MEMFILE_NOSIZE && encoding == m.encoding && return m.char_count
    size = m.end_ - m.gap_size
    if encoding == ENC_ISO_LATIN_1 || encoding == ENC_OCTET || encoding == ENC_ASCII
    elseif encoding == ENC_UTF16BE || encoding == ENC_UTF16LE
        size ÷= 2
    elseif encoding == ENC_WCHAR
        size ÷= sizeof(UInt32)
    elseif encoding == ENC_UTF8
        gap_end = m.gap_start + m.gap_size              # sequences are not broken over the gap
        # (7): with no bytes on either side of the gap nothing is read
        (m.gap_start > 0 || m.end_ > gap_end) && _memfile_data(ld, m)
        size = PL_utf8_strlen(m.data, m.gap_start)
        size += PL_utf8_strlen(view(m.data, (gap_end + 1):(m.end_)), m.end_ - gap_end)
    else                                                # assert(0); return FALSE
        gd = ld.GD::PL_global_data{T}
        __assert_fail(
            gd, ld, "0", "memfile.c", UInt32(753), "get_size_mf",
            (l, bt) -> printCrashContext(gd, l, bt)
        )
        return nothing
    end
    encoding == m.encoding && (m.char_count = size)
    return size
end

# PORT: memfile.c size_memory_file
# (the body; `encoding` 0 is `size_memory_file/2`)
"The size of a memory file (memfile.c)."
function size_memory_file(
    ld::PL_local_data{T}, handle::term_t, sizeh::term_t, encoding::term_t
)::Bool where {T}
    m = get_memfile(ld, handle)
    m === nothing && return false
    try
        m.stream !== nothing && m.atom == 0 && return alreadyOpen(ld, handle, "size")
        size_enc = m.encoding
        if encoding != 0
            e = mf_get_encoding(ld, encoding)
            e === nothing && return false
            size_enc = e
        end
        size = get_size_mf(ld, m, size_enc)
        return size !== nothing && PL_unify_int64(ld, sizeh, size)
    finally
        release_memfile(m)
    end
end

# PORT: memfile.c size_memory_file2 as pl_size_memory_file_2_va
# DIVERGES: (2).
"`size_memory_file(+Handle, -Size)` (memfile.c)."
function pl_size_memory_file_2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return size_memory_file(ld, PL__t0, PL__t0 + 1, 0)
end

# PORT: memfile.c size_memory_file3 as pl_size_memory_file_3_va
# DIVERGES: (2).
"`size_memory_file(+Handle, -Size, +Encoding)` (memfile.c)."
function pl_size_memory_file_3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return size_memory_file(ld, PL__t0, PL__t0 + 1, PL__t0 + 2)
end

# PORT: memfile.c utf8_position as pl_utf8_position_memory_file_3_va
# DIVERGES: (2).
"`utf8_position_memory_file(+MF, -Here, -Size)` (memfile.c)."
function pl_utf8_position_memory_file_3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    handle, here, size = PL__t0, PL__t0 + 1, PL__t0 + 2
    m = get_memfile(ld, handle)
    m === nothing && return false
    try
        m.encoding == ENC_UTF8 || return memfile_permission_error(
            ld, "", 0, "no UTF-8 encoding", handle, "utf8_position", "memory_file"
        )
        PL_unify_integer(ld, size, m.end_ - m.gap_size) || return false
        s = m.stream
        s === nothing && return PL_unify_integer(ld, here, 0)
        op = s.position
        s.position = nothing
        p = Stell(s)
        s.position = op
        return PL_unify_integer(ld, here, Int(p))
    finally
        release_memfile(m)
    end
end

# PORT: memfile.c atom_to_memory_file as pl_atom_to_memory_file_2_va
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: (1), (2), (4); the bytes and wide characters are copies (upstream borrows the atom's); no
# allocation fails.
"`atom_to_memory_file(+Atom, -Handle)`: a read-only memory file of the atom's text (memfile.c)."
function pl_atom_to_memory_file_2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    atom, handle = PL__t0, PL__t0 + 1
    a = PL_get_atom(ld, atom)
    a === nothing && return PL_type_error(ld, "atom", atom)
    aw = _atom_word!(ld, a)
    type = PL_blob_data(ld, aw)[3]
    (type !== nothing && (type.flags & PL_BLOB_TEXT) != 0) ||
        return PL_type_error(ld, "atom", atom)
    m = _new_clib_memfile()
    m.atom = aw
    m.atoms = ld.atoms
    PL_register_atom(ld.atoms, m.atom)                          # PL_register_atom(m->atom)

    r = PL_atom_nchars(ld, a)
    if r !== nothing
        len, bytes = r
        m.data = bytes[1:len]
        m.char_count = len
        m.encoding = ENC_ISO_LATIN_1
    else
        w = PL_atom_wchars(ld, a)
        if w !== nothing
            n, chars = w
            m.data = Vector{UInt8}(reinterpret(UInt8, chars[1:n]))
            m.char_count = n
            m.encoding = ENC_WCHAR
        end
    end
    m.end_ = length(m.data)
    m.gap_start = m.end_

    unify_memfile(ld, handle, m) && return true
    destroy_memory_file(m)
    return false
end

# ── direct exchange ─────────────────────────────────────────────────────────────────────────────

# PORT: memfile.c can_modify_memory_file
"True when `mf` may be changed; else raise the permission error (memfile.c)."
function can_modify_memory_file(
    ld::PL_local_data{T}, handle::term_t, mf::clib_memfile
)::Bool where {T}
    mf.atom != 0 && return memfile_permission_error(
        ld, "", 0, "read only", handle, "modify", "memory_file"
    )
    mf.stream === nothing || return alreadyOpen(ld, handle, "modify")
    return true
end

# PORT: memfile.c utf8_skip_char as memfile_utf8_skip_char
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: `i` and `e` are 0-based byte offsets into `data`.
"The offset past the UTF-8 character at offset `i` as Prolog decodes it, not past `e` (memfile.c)."
function memfile_utf8_skip_char(data::Vector{UInt8}, i::Int, e::Int)::Int
    data[i + 1] < 0x80 && return i + 1
    return _PL__utf8_code_point(data, i + 1, e + 1)[2] - 1          # PL_utf8_code_point(&in, e, &cp)
end

# PORT: memfile.c mf_skip
# DIVERGES: returns `(code, end)`; a negative `chars` (a `size_t` that wrapped) and one past the file are
# `OUTOFRANGE` before any arithmetic.
"Skip `chars` characters forward from byte `from`: `(MF_TRUE | MF_FALSE | MF_OUTOFRANGE, byte)` (memfile.c)."
function mf_skip(
    ld::PL_local_data{T}, mf::clib_memfile, encoding::IOENC, from::Int, chars::Int
)::Tuple{Int, Int} where {T}
    limit = mf.end_ - mf.gap_size
    if encoding == ENC_OCTET || encoding == ENC_ASCII || encoding == ENC_ISO_LATIN_1
        0 <= chars <= limit || return (MF_OUTOFRANGE, limit)
        to = from + chars
    elseif encoding == ENC_UTF8
        _memfile_data(ld, mf)
        chars < 0 && return (MF_OUTOFRANGE, limit)
        chars0 = from == 0 ? chars : MEMFILE_NOSIZE

        if from == 0 && (mf.pcache.valid & V_CHARCOUNT) != 0 &&
            chars >= mf.pcache.char_count
            from = mf.pcache.byte_count
            chars -= mf.pcache.char_count
        end

        if from < mf.gap_start
            start = s = from
            e = mf.gap_start
            while chars > 0 && s < e
                chars -= 1
                s = memfile_utf8_skip_char(mf.data, s, e)
            end
            from += s - start
            chars == 0 && return _mf_skip_utf8_out(mf, from, chars0)
        end

        start = s = mf.gap_size + from
        e = mf.end_
        while chars > 0 && s < e
            chars -= 1
            s = memfile_utf8_skip_char(mf.data, s, e)
        end
        from += s - start
        chars == 0 && return _mf_skip_utf8_out(mf, from, chars0)
        return (MF_OUTOFRANGE, limit)
    elseif encoding == ENC_UTF16BE || encoding == ENC_UTF16LE
        0 <= chars <= limit || return (MF_OUTOFRANGE, limit)
        to = from + 2 * chars
    elseif encoding == ENC_WCHAR
        0 <= chars <= limit || return (MF_OUTOFRANGE, limit)
        to = from + sizeof(UInt32) * chars
    else
        PL_representation_error(ld, "encoding")
        return (MF_FALSE, 0)
    end

    to > limit && return (MF_OUTOFRANGE, limit)
    return (MF_TRUE, to)
end

# ORIGINAL: the label `utf8_out` of `mf_skip`.
"Cache the position (when the skip started at byte 0) and answer it."
function _mf_skip_utf8_out(mf::clib_memfile, from::Int, chars0::Int)::Tuple{Int, Int}
    if chars0 != MEMFILE_NOSIZE
        mf.pcache.char_count = chars0
        mf.pcache.byte_count = from
        mf.pcache.valid |= V_CHARCOUNT
    end
    return (MF_TRUE, from)
end

# PORT: memfile.c get_offset
# DIVERGES: returns the byte offset, or `nothing` after an error.
"The byte offset of the character offset `where_` holds (memfile.c)."
function get_offset(
    ld::PL_local_data{T}, where_::term_t, mf::clib_memfile, encoding::IOENC
)::Union{Nothing, Int} where {T}
    p = PL_get_size_ex(ld, where_)
    p === nothing && return nothing
    rc, pos = mf_skip(ld, mf, encoding, 0, p)
    rc == MF_TRUE && return pos
    rc == MF_OUTOFRANGE && PL_domain_error(ld, "offset", where_)
    return nothing
end

# PORT: memfile.c insert_memory_file as pl_insert_memory_file_3_va
# DIVERGES: (1), (2).
"`insert_memory_file(+MF, +Offset, +Data)` (memfile.c)."
function pl_insert_memory_file_3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    handle, where_, data = PL__t0, PL__t0 + 1, PL__t0 + 2
    m = get_memfile(ld, handle)
    m === nothing && return false
    try
        flags = UInt32(CVT_ALL | CVT_WRITEQ | CVT_EXCEPTION)

        can_modify_memory_file(ld, handle, m) || return false
        pos = get_offset(ld, where_, m, m.encoding)
        pos === nothing && return false
        move_gap_to(m, pos)

        enc = m.encoding
        if enc == ENC_OCTET || enc == ENC_ASCII || enc == ENC_ISO_LATIN_1 ||
            enc == ENC_ANSI || enc == ENC_UTF8
            rep = if enc == ENC_UTF8
                REP_UTF8
            elseif enc == ENC_ANSI
                REP_MB
            else
                REP_ISO_LATIN_1
            end
            r = PL_get_nchars(ld, data, flags | UInt32(rep))
            r === nothing && return false
            len, buf = r
            write_memfile(m, buf, 1, len) < 0 && return PL_resource_error(ld, "memory")
            return true
        elseif enc == ENC_WCHAR
            chars = PL_get_wchars(ld, data, flags)
            chars === nothing && return false
            bytes = Vector{UInt8}(reinterpret(UInt8, chars))
            write_memfile(m, bytes, 1, length(bytes)) < 0 &&
                return PL_resource_error(ld, "memory")
            return true
        end
        return PL_representation_error(ld, "encoding")
    finally
        release_memfile(m)
    end
end

# PORT: memfile.c delete_memory_file as pl_delete_memory_file_3_va
# DIVERGES: (1), (2).
"`delete_memory_file(+MF, +Offset, +Length)`: a length past the end deletes to the end (memfile.c)."
function pl_delete_memory_file_3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    handle, where_, len = PL__t0, PL__t0 + 1, PL__t0 + 2
    m = get_memfile(ld, handle)
    m === nothing && return false
    try
        can_modify_memory_file(ld, handle, m) || return false
        pos = get_offset(ld, where_, m, m.encoding)
        pos === nothing && return false
        l = PL_get_size_ex(ld, len)
        l === nothing && return false
        rc, e = mf_skip(ld, m, m.encoding, pos, l)
        rc == MF_FALSE && return false

        if e > pos
            pos < m.pcache.byte_count && (m.pcache.valid = 0)
            move_gap_to(m, pos)
            m.gap_size += e - pos
            m.char_count = MEMFILE_NOSIZE
        end
        return true
    finally
        release_memfile(m)
    end
end

# PORT: memfile.c mf_to_text
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: `encoding` 0 is the file's, and `atom` is then the culprit of the domain error; `from` and `len` are
# `MEMFILE_NOSIZE` for the whole.
"Unify `atom` with the text of a part of the memory file (memfile.c)."
function mf_to_text(
    ld::PL_local_data{T}, handle::term_t, m::clib_memfile, from::Int, len::Int,
    atom::term_t,
    encoding::term_t, flags::Int
)::Bool where {T}
    s = m.stream
    s !== nothing && (s.flags & SIO_OUTPUT) != 0 &&
        return alreadyOpen(ld, handle, "to_atom")

    enc = m.encoding
    if encoding != 0
        x = mf_get_encoding(ld, encoding)
        x === nothing && return false
        enc = x
    end

    start = 0
    if from != MEMFILE_NOSIZE
        rc, start = mf_skip(ld, m, enc, 0, from)
        rc == MF_TRUE || return false
    end
    e = m.end_ - m.gap_size
    if len != MEMFILE_NOSIZE
        rc, e = mf_skip(ld, m, enc, start, len)
        rc == MF_TRUE || return false
    end

    # `m->data` is NULL; the data of an empty atom is not
    isempty(m.data) && m.atom == 0 &&
        return PL_unify_chars(ld, atom, flags, 0, UInt8[])

    n = e - start
    at = start
    if e <= m.gap_start                                         # start and e are logical
    elseif start >= m.gap_start
        at = start + m.gap_size
    else
        move_gap_to(m, e)
    end
    data = view(m.data, (at + 1):(at + n))

    if enc == ENC_ISO_LATIN_1 || enc == ENC_OCTET
        return PL_unify_chars(ld, atom, flags, n, data)
    elseif enc == ENC_WCHAR
        k = n ÷ sizeof(UInt32)
        wide = Vector{UInt32}(
            reinterpret(UInt32, m.data[(at + 1):(at + k * sizeof(UInt32))])
        )
        return PL_unify_wchars(ld, atom, flags, k, wide)
    elseif enc == ENC_UTF8
        return PL_unify_chars(ld, atom, flags | Int(REP_UTF8), n, data)
    end
    return PL_domain_error(ld, "encoding", encoding != 0 ? encoding : atom)
end

# PORT: memfile.c memory_file_to_text
"The whole memory file as text of kind `flags` (memfile.c)."
function memory_file_to_text(
    ld::PL_local_data{T}, handle::term_t, text::term_t, encoding::term_t, flags::Int
)::Bool where {T}
    mf = get_memfile(ld, handle)
    mf === nothing && return false
    try
        return mf_to_text(
            ld, handle, mf, MEMFILE_NOSIZE, MEMFILE_NOSIZE, text, encoding, flags
        )
    finally
        release_memfile(mf)
    end
end

# PORT: memfile.c memory_file_to_atom2 as pl_memory_file_to_atom_2_va
# DIVERGES: (2).
"`memory_file_to_atom(+Handle, -Atom)` (memfile.c)."
function pl_memory_file_to_atom_2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return memory_file_to_text(ld, PL__t0, PL__t0 + 1, 0, Int(PL_ATOM))
end

# PORT: memfile.c memory_file_to_atom3 as pl_memory_file_to_atom_3_va
# DIVERGES: (2).
"`memory_file_to_atom(+Handle, -Atom, +Encoding)` (memfile.c)."
function pl_memory_file_to_atom_3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return memory_file_to_text(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, Int(PL_ATOM))
end

# PORT: memfile.c memory_file_to_codes2 as pl_memory_file_to_codes_2_va
# DIVERGES: (2).
"`memory_file_to_codes(+Handle, -Codes)` (memfile.c)."
function pl_memory_file_to_codes_2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return memory_file_to_text(ld, PL__t0, PL__t0 + 1, 0, Int(PL_CODE_LIST))
end

# PORT: memfile.c memory_file_to_codes3 as pl_memory_file_to_codes_3_va
# DIVERGES: (2).
"`memory_file_to_codes(+Handle, -Codes, +Encoding)` (memfile.c)."
function pl_memory_file_to_codes_3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return memory_file_to_text(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, Int(PL_CODE_LIST))
end

# PORT: memfile.c memory_file_to_string2 as pl_memory_file_to_string_2_va
# DIVERGES: (2).
"`memory_file_to_string(+Handle, -String)` (memfile.c)."
function pl_memory_file_to_string_2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return memory_file_to_text(ld, PL__t0, PL__t0 + 1, 0, Int(PL_STRING))
end

# PORT: memfile.c memory_file_to_string3 as pl_memory_file_to_string_3_va
# DIVERGES: (2).
"`memory_file_to_string(+Handle, -String, +Encoding)` (memfile.c)."
function pl_memory_file_to_string_3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return memory_file_to_text(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, Int(PL_STRING))
end

# PORT: memfile.c get_size_or_var
# DIVERGES: returns the size (`MEMFILE_NOSIZE` for a variable), or `nothing` after the error.
"The size `t` holds, or `MEMFILE_NOSIZE` for a variable (memfile.c)."
function get_size_or_var(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    PL_is_variable(ld, t) && return MEMFILE_NOSIZE
    return PL_get_size_ex(ld, t)
end

# PORT: memfile.c memory_file_substring as pl_memory_file_substring_5_va
# DIVERGES: (1), (2).
"`memory_file_substring(+Handle, ?Before, ?Length, ?After, -String)` (memfile.c)."
function pl_memory_file_substring_5_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    handle, before, len, after, string = PL__t0,
    PL__t0 + 1, PL__t0 + 2, PL__t0 + 3,
    PL__t0 + 4
    mf = get_memfile(ld, handle)
    mf === nothing && return false
    try
        b = get_size_or_var(ld, before)
        b === nothing && return false
        l = get_size_or_var(ld, len)
        l === nothing && return false
        a = get_size_or_var(ld, after)
        a === nothing && return false
        size = get_size_mf(ld, mf, mf.encoding)
        size === nothing && return false

        if b != MEMFILE_NOSIZE && l != MEMFILE_NOSIZE
            return mf_to_text(ld, handle, mf, b, l, string, 0, Int(PL_STRING)) &&
                   PL_unify_int64(ld, after, size - (b + l))
        elseif b != MEMFILE_NOSIZE && a != MEMFILE_NOSIZE
            return mf_to_text(
                ld, handle, mf, b, size - (b + a), string, 0, Int(PL_STRING)
            ) && PL_unify_int64(ld, len, size - (b + a))
        elseif l != MEMFILE_NOSIZE && a != MEMFILE_NOSIZE
            return mf_to_text(
                ld, handle, mf, size - (l + a), l, string, 0, Int(PL_STRING)
            ) && PL_unify_int64(ld, before, size - (l + a))
        end
        return PL_instantiation_error(ld, b != MEMFILE_NOSIZE ? before : len)
    finally
        release_memfile(mf)
    end
end

# PORT: memfile.c skip_lines
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: returns `(code, start, chcount)`; positions are 0-based byte offsets into `data`; the label
# `after_gap` is the second turn of the loop.
"Skip `lines` lines from byte `from`: the byte offset of the next line and the characters passed (memfile.c)."
function skip_lines(
    ld::PL_local_data{T}, mf::clib_memfile, from::Int, lines::Int
)::Tuple{Int, Int, Int} where {T}
    lines == 0 && return (MF_TRUE, from, 0)
    _memfile_data(ld, mf)
    chcount = 0
    enc = mf.encoding

    while true
        first_part = from < mf.gap_start
        start = s = first_part ? from : mf.gap_size + from
        e = first_part ? mf.gap_start : mf.end_

        if enc == ENC_OCTET || enc == ENC_ASCII || enc == ENC_ISO_LATIN_1
            while s < e
                c = mf.data[s + 1]
                s += 1
                if c == UInt8('\n')
                    lines -= 1
                    lines == 0 && return (
                        MF_TRUE, from + (s - start), chcount + (s - start)
                    )
                end
            end
            chcount += e - start
        elseif enc == ENC_UTF8
            while s < e
                chcount += 1
                if mf.data[s + 1] == UInt8('\n')
                    lines -= 1
                    lines == 0 && return (MF_TRUE, from + (s - start) + 1, chcount)
                end
                s = memfile_utf8_skip_char(mf.data, s, e)
            end
        elseif enc == ENC_WCHAR
            n = max(0, (e - s) ÷ sizeof(UInt32))
            k = 0
            while k < n
                c = mf.data[(s + 4k + 1):(s + 4k + 4)]
                k += 1
                if reinterpret(UInt32, c)[1] == UInt32('\n')
                    lines -= 1
                    lines == 0 &&
                        return (MF_TRUE, from + k * sizeof(UInt32), chcount + k)
                end
            end
            chcount += n
        else
            PL_representation_error(ld, "encoding")
            return (MF_FALSE, 0, 0)
        end

        first_part || break
        from = mf.gap_start
    end

    return (MF_OUTOFRANGE, mf.end_ - mf.gap_size, chcount)
end

# PORT: memfile.c memory_file_line_position as pl_memory_file_line_position_4_va
# DIVERGES: (1), (2).
"`memory_file_line_position(+MF, ?Line, ?LinePos, ?Offset)` (memfile.c)."
function pl_memory_file_line_position_4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    handle, line, linepos, offset = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    mf = get_memfile(ld, handle)
    mf === nothing && return false
    try
        l = get_size_or_var(ld, line)
        l === nothing && return false
        lp = get_size_or_var(ld, linepos)
        lp === nothing && return false
        o = get_size_or_var(ld, offset)
        o === nothing && return false

        if l != MEMFILE_NOSIZE && lp != MEMFILE_NOSIZE
            l == 0 && return PL_domain_error(ld, "not_less_than_one", line)
            l -= 1
            rc, lstart, chcount = skip_lines(ld, mf, 0, l)
            rc == MF_TRUE || return false
            rc, _, linelen = skip_lines(ld, mf, lstart, 1)
            rc == MF_FALSE && return false
            (lp < linelen || (lp == linelen && rc == MF_OUTOFRANGE)) || return false
            return PL_unify_int64(ld, offset, chcount + lp)
        elseif o != MEMFILE_NOSIZE
            chcount = 0
            lstart = 0
            line_count = 1
            while true
                rc, lstart, linelen = skip_lines(ld, mf, lstart, 1)
                rc == MF_FALSE && return false
                if chcount + linelen > o || (chcount + linelen == o && rc == MF_OUTOFRANGE)
                    return PL_unify_int64(ld, line, line_count) &&
                           PL_unify_int64(ld, linepos, o - chcount)
                end
                line_count += 1
                chcount += linelen
                (chcount < o && rc == MF_TRUE) || break
            end
            return false
        end
        return PL_instantiation_error(ld, offset)
    finally
        release_memfile(mf)
    end
end

# ── install ─────────────────────────────────────────────────────────────────────────────────────

# PORT: memfile.c install_memfile as clib_memfile_extension
# (the registration table, in upstream's order)
# DIVERGES: (2), (3): its entries sit in `_FOREIGN_VA` after those of unix.c (src/pl-ext.jl).
"memfile.c's registration table (`install_memfile`'s `PL_register_foreign` calls)."
const clib_memfile_extension = (
    PL_extension("new_memory_file", 1, pl_new_memory_file_1_va, PL_FA_VARARGS),
    PL_extension("free_memory_file", 1, pl_free_memory_file_1_va, PL_FA_VARARGS),
    PL_extension("size_memory_file", 2, pl_size_memory_file_2_va, PL_FA_VARARGS),
    PL_extension("size_memory_file", 3, pl_size_memory_file_3_va, PL_FA_VARARGS),
    PL_extension("open_memory_file", 3, pl_open_memory_file_3_va, PL_FA_VARARGS),
    PL_extension("open_memory_file", 4, pl_open_memory_file_4_va, PL_FA_VARARGS),
    PL_extension("atom_to_memory_file", 2, pl_atom_to_memory_file_2_va, PL_FA_VARARGS),
    PL_extension("memory_file_to_atom", 2, pl_memory_file_to_atom_2_va, PL_FA_VARARGS),
    PL_extension("memory_file_to_codes", 2, pl_memory_file_to_codes_2_va, PL_FA_VARARGS),
    PL_extension("memory_file_to_string", 2, pl_memory_file_to_string_2_va, PL_FA_VARARGS),
    PL_extension("memory_file_to_atom", 3, pl_memory_file_to_atom_3_va, PL_FA_VARARGS),
    PL_extension("memory_file_to_codes", 3, pl_memory_file_to_codes_3_va, PL_FA_VARARGS),
    PL_extension("memory_file_to_string", 3, pl_memory_file_to_string_3_va, PL_FA_VARARGS),
    PL_extension(
        "utf8_position_memory_file", 3, pl_utf8_position_memory_file_3_va, PL_FA_VARARGS
    ),
    PL_extension("insert_memory_file", 3, pl_insert_memory_file_3_va, PL_FA_VARARGS),
    PL_extension("delete_memory_file", 3, pl_delete_memory_file_3_va, PL_FA_VARARGS),
    PL_extension("memory_file_substring", 5, pl_memory_file_substring_5_va, PL_FA_VARARGS),
    PL_extension(
        "memory_file_line_position", 4, pl_memory_file_line_position_4_va, PL_FA_VARARGS
    )
)

# PORT: memfile.c install_memfile
# DIVERGES: (3) each predicate is bound into `m` with the dispatch index its entry has in `_FOREIGN_VA`
# (`_EXT_MEMFILE_FIRST + k`), by `bindForeign!` (src/pl-fli.jl).
"Register the predicates of library(memory_file) in the module `m` (memfile.c `install_memfile`)."
function install_memfile(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    PL_register_blob_type(gd.atoms, memfile_blob)
    for (k, e) in enumerate(clib_memfile_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_MEMFILE_FIRST + k, e.flags
        )
    end
    return nothing
end
