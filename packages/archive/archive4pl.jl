# UPSTREAM: swipl-devel packages/archive/archive4pl.c @ b2895d7bb3e4
# CLASS: code
# COPYRIGHT: Copyright (c)  2012-2025, VU University Amsterdam
#
# S13ARCH: the foreign half of library(archive), registered by `install_archive4pl` when
# `use_foreign_library(foreign(archive4pl))` runs. libarchive is the system's `libarchive.so.13`.
# No code: `ar_status_str`, a debugging help inside `#if 0`.
#
# DIVERGES (named once here, cited by the functions):
#   (1) libarchive is bound at the first call, not linked: where it cannot be opened `archive_open_stream/4` is
#       refused by name (every other predicate needs the blob that call makes);
#   (2) the `<archive>` blob's bytes are the archive's number (`serial`) in `gd.archives`, big-endian, where upstream's are the
#       record itself. The table holds the record until the atom collector releases the blob: its address is lent to libarchive;
#   (3) a Julia exception may not cross the C frames of libarchive: the callbacks catch it and answer libarchive's error;
#   (4) the CMake probes (`HAVE_ARCHIVE_*`) are answered as libarchive 3.7 answers them: every one present.

# ORIGINAL (S13ARCH): (1), the name of the system library.
const LIBARCHIVE = os_library("libarchive.so.13", "archive")

# PORT: archive4pl.c ARCHIVE_MAGIC
const ARCHIVE_MAGIC = 348184378

# ORIGINAL (S13ARCH): the constants of `archive.h` and `archive_entry.h` this file uses.
const ARCHIVE_EOF = 1
const ARCHIVE_OK = 0
const ARCHIVE_RETRY = -10
const ARCHIVE_WARN = -20
const ARCHIVE_FAILED = -25
const ARCHIVE_FATAL = -30

# PORT: archive4pl.c ar_status as AR_VIRGIN
const AR_VIRGIN = 0
const AR_OPENED_ARCHIVE = 1
const AR_NEW_ENTRY = 2
const AR_OPENED_ENTRY = 3
const AR_CLOSED_ENTRY = 4
const AR_ERROR = 5

# PORT: archive4pl.c archive_wrapper
# DIVERGES: (2). `ld` is the engine of the running call, for the close callback (upstream's `LD`); `readbuf` holds the bytes the read
# callback lends to libarchive.
"The archive of an `<archive>` blob (archive4pl.c)."
mutable struct archive_wrapper{T} <: AbstractSfilter
    symbol::word                                    # Associated symbol
    data::Union{Nothing, IOSTREAM}                  # Underlying stream
    type::UInt32                                    # Types of formats/filters supported
    magic::Int                                      # magic code
    status::Int                                     # Current status
    close_parent::Bool                              # Close the parent handle
    closed_archive::Bool                            # Archive was closed with open entry
    archive::Ptr{Cvoid}                             # Actual archive handle
    entry::Ptr{Cvoid}                               # Current entry
    how::Char                                       # r/w mode ('r' or 'w')
    agc::Bool                                       # subject to AGC
    readbuf::Vector{UInt8}
    ld::PL_local_data{T}
    serial::Int                                     # the number in `gd.archives` (2)
end

# PORT: archive4pl.c archive_wrapper_init_value
"A wrapper as upstream initialises it (archive4pl.c)."
function archive_wrapper_init_value(ld::PL_local_data{T})::archive_wrapper{T} where {T}
    return archive_wrapper{T}(
        word(0), nothing, UInt32(0), ARCHIVE_MAGIC, AR_VIRGIN, false, false, C_NULL, C_NULL,
        ' ', false, UInt8[], ld, 0
    )
end

# PORT: archive4pl.c ar_set_status_error
"Set the status of `ar` to `AR_ERROR` and fail (archive4pl.c)."
function ar_set_status_error(ar::archive_wrapper, rc::Bool)::Bool
    ar.status = AR_ERROR
    return false
end

# PORT: archive4pl.c PL_existence_error3 as archive_existence_error3
"Raise `error(existence_error(Type, Object, In), _)` (archive4pl.c)."
function archive_existence_error3(
    ld::PL_local_data{T}, type::String, object::String, in::term_t
)::Bool where {T}
    a = PL_new_term_refs(ld, 5)
    ex, formal, t, o, v = a, a + 1, a + 2, a + 3, a + 4
    PL_unify_atom_chars(ld, t, Vector{UInt8}(type)) || return false
    PL_unify_atom_chars(ld, o, Vector{UInt8}(object)) || return false
    PL_cons_functor(ld, formal, _err_functor(ld, :existence_error, 3), t, o, in) ||
        return false
    PL_cons_functor(ld, ex, _err_functor(ld, :error, 2), formal, v) || return false
    return PL_raise_exception(ld, ex)
end

#                    ******************************
#                    *       SYMBOL WRAPPER       *
#                    ******************************

# PORT: archive4pl.c archive_free_handle
# DIVERGES: (1); `archive_*_free(NULL)` is a success, answered without the call.
"Free the libarchive handle of `ar` (archive4pl.c)."
function archive_free_handle(ar::archive_wrapper)::Int
    a = ar.archive
    a == C_NULL && return ARCHIVE_OK
    rc = if ar.how == 'r'
        Int(ccall((:archive_read_free, LIBARCHIVE), Cint, (Ptr{Cvoid},), a))
    else
        Int(ccall((:archive_write_free, LIBARCHIVE), Cint, (Ptr{Cvoid},), a))
    end
    ar.archive = C_NULL
    return rc
end

# ORIGINAL (S13ARCH): (2), the archive of the blob's bytes.
function _archive_of_bytes(
    gd::PL_global_data{T}, b::Vector{UInt8}
)::archive_wrapper{T} where {T}
    n = Int(ntoh(reinterpret(UInt64, b)[1]))
    return gd.archives[n]::archive_wrapper{T}
end

# PORT: archive4pl.c ar_w_acquire_cb
"Note the atom of a new archive blob (archive4pl.c)."
function ar_w_acquire_cb(ar::archive_wrapper, symbol::word)::Nothing
    ar.symbol = symbol
    return nothing
end

# PORT: archive4pl.c ar_w_release_cb
# DIVERGES: (2): the archive is found from the blob's number, and its place in `gd.archives` is emptied (upstream's record goes
# with the atom's bytes).
"Release the archive of a collected blob (archive4pl.c)."
function ar_w_release_cb(ld::PL_local_data{T}, aref::word)::Bool where {T}
    gd = _query_gd(ld)
    ar = _archive_of_bytes(gd, PL_blob_data(gd.atoms, aref)[1]::Vector{UInt8})
    @assert ar.magic == ARCHIVE_MAGIC
    ar.agc = true
    ar.ld = ld                                                  # LD, for `libarchive_close_cb`

    if ar.how == 'w' && ar.entry != C_NULL
        ccall((:archive_entry_free, LIBARCHIVE), Cvoid, (Ptr{Cvoid},), ar.entry)
        ar.entry = C_NULL
    end
    archive_free_handle(ar)
    gd.archives[ar.serial] = nothing

    return true
end

# PORT: archive4pl.c ar_w_compare_cb
# DIVERGES: (2): by the order in which the archives were opened, where upstream compares the addresses.
"Order two archive blobs (archive4pl.c)."
function ar_w_compare_cb(ld::PL_local_data{T}, a::word, b::word)::Int where {T}
    gd = _query_gd(ld)
    na = ntoh(reinterpret(UInt64, PL_blob_data(gd.atoms, a)[1]::Vector{UInt8})[1])
    nb = ntoh(reinterpret(UInt64, PL_blob_data(gd.atoms, b)[1]::Vector{UInt8})[1])
    return if na > nb
        1
    elseif na < nb
        -1
    else
        0
    end
end

# PORT: archive4pl.c ar_w_write_cb
# DIVERGES: (2): the number of the archive is printed for `%p`.
"Write `<archive>(N)` (archive4pl.c)."
function ar_w_write_cb(
    ld::PL_local_data{T}, s::IOSTREAM, aref::word, flags::Int
)::Bool where {T}
    gd = _query_gd(ld)
    ar = _archive_of_bytes(gd, PL_blob_data(gd.atoms, aref)[1]::Vector{UInt8})
    Sfprintf(s, "<archive>(%p)", ar.serial)
    return true
end

# PORT: archive4pl.c archive_blob
"The blob type of an archive (archive4pl.c `archive_blob`)."
const archive_blob = PL_blob_t(
    UInt32(0), "archive", ar_w_release_cb, ar_w_compare_cb, ar_w_write_cb, ar_w_acquire_cb,
    nothing, nothing
)

# ORIGINAL (S13ARCH): (2), the `PL_unify_blob` of `archive_open_stream`, with the number the record gets first.
"Unify `handle` with a new blob of the archive `ar`."
function unify_archive(
    ld::PL_local_data{T}, handle::term_t, ar::archive_wrapper{T}
)::Bool where {T}
    gd = _query_gd(ld)
    ar.serial = registry_add!(gd.archives, ar)      # its own number: other threads add too
    bytes = collect(reinterpret(UInt8, UInt64[hton(UInt64(ar.serial))]))
    return PL_unify_blob(ld, handle, bytes, length(bytes), archive_blob, ar)
end

# PORT: archive4pl.c get_archive
# DIVERGES: returns the archive, or `nothing` after the error.
"The archive `t` holds; else raise the error and `nothing` (archive4pl.c)."
function get_archive(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, archive_wrapper{T}} where {T}
    r = PL_get_blob(ld, t)
    if r !== nothing && r[3] === archive_blob
        ar = _archive_of_bytes(_query_gd(ld), r[1])
        @assert ar.magic == ARCHIVE_MAGIC

        ar.ld = ld                                              # LD, for `libarchive_close_cb`
        ar.symbol != 0 && return ar

        ar_set_status_error(ar, PL_permission_error(ld, "access", "closed_archive", t))
        return nothing
    end

    PL_type_error(ld, "archive", t)
    return nothing
end

#                    ******************************
#                    *          CALLBACKS         *
#                    ******************************

# PORT: archive4pl.c libarchive_open_cb
"Nothing to open (archive4pl.c)."
function libarchive_open_cb(a::Ptr{Cvoid}, cdata::Ptr{Cvoid})::Cint
    return Cint(ARCHIVE_OK)
end

# PORT: archive4pl.c libarchive_close_cb
# DIVERGES: (3).
"Release, and close when asked, the underlying stream (archive4pl.c)."
function libarchive_close_cb(a::Ptr{Cvoid}, cdata::Ptr{Cvoid})::Cint
    ar = unsafe_pointer_to_objref(cdata)::archive_wrapper
    try
        data = ar.data
        data === nothing && return Cint(ARCHIVE_OK)
        # A dynamic call: the callback does not know the term type of `ar`, and a direct call would make inference go through the kernel without it.
        Base.invokelatest(PL_release_stream, ar.ld, data)::Bool
        if ar.close_parent && ar.archive != C_NULL
            if Base.invokelatest(
                Sgcclose, data, ar.agc ? SIO_CLOSE_FORCE : 0, ar.ld
            )::Int != 0
                ccall(
                    (:archive_set_error, LIBARCHIVE), Cvoid, (Ptr{Cvoid}, Cint, Cstring...),
                    ar.archive, Libc.errno(), "Close failed"
                )
                ar.data = nothing
                return Cint(ARCHIVE_FATAL)
            end
            ar.data = nothing
        end
    catch
        return Cint(ARCHIVE_FATAL)
    end

    return Cint(ARCHIVE_OK)                                     # TBD: close_parent
end

# PORT: archive4pl.c libarchive_read_cb
# DIVERGES: (3); the buffered bytes are moved to `readbuf`, which is what libarchive is lent.
"Hand libarchive what the underlying stream has buffered (archive4pl.c)."
function libarchive_read_cb(
    a::Ptr{Cvoid}, cdata::Ptr{Cvoid}, buffer::Ptr{Ptr{UInt8}}
)::Cssize_t
    ar = unsafe_pointer_to_objref(cdata)::archive_wrapper
    try
        data = ar.data::IOSTREAM
        if Sfeof(data) != 0
            Sferror(data) != 0 && return Cssize_t(-1)
            return Cssize_t(0)
        end
        n = Int(data.limitp - data.bufp)
        length(ar.readbuf) < n && resize!(ar.readbuf, n)
        copyto!(ar.readbuf, 1, data.mem, data.bufp, n)
        unsafe_store!(buffer, pointer(ar.readbuf))
        data.bufp = data.limitp
        # the byte position moves, and it alone: libarchive_skip_cb and libarchive_seek_cb count from it
        p = data.position
        p !== nothing && (p.byteno += n)
        return Cssize_t(n)
    catch
        return Cssize_t(-1)
    end
end

# PORT: archive4pl.c libarchive_write_cb
# DIVERGES: (3); the bytes are copied out of libarchive's buffer.
"Write what libarchive produced to the underlying stream (archive4pl.c)."
function libarchive_write_cb(
    a::Ptr{Cvoid}, cdata::Ptr{Cvoid}, buffer::Ptr{UInt8}, n::Csize_t
)::Cssize_t
    ar = unsafe_pointer_to_objref(cdata)::archive_wrapper
    try
        len = Int(n)
        bytes = Vector{UInt8}(undef, len)
        GC.@preserve bytes unsafe_copyto!(pointer(bytes), buffer, len)
        return Cssize_t(Sfwrite(bytes, 1, 1, len, ar.data::IOSTREAM))
    catch
        return Cssize_t(-1)
    end
end

# PORT: archive4pl.c libarchive_skip_cb
# DIVERGES: (3).
"Skip forward in the underlying stream when it can seek (archive4pl.c)."
function libarchive_skip_cb(a::Ptr{Cvoid}, cdata::Ptr{Cvoid}, request::Int64)::Int64
    ar = unsafe_pointer_to_objref(cdata)::archive_wrapper
    try
        data = ar.data::IOSTREAM
        Sseek64_errno(data, request, SIO_SEEK_CUR)[1] == 0 && return request
        Sclearerr(data)                                         # TODO: why is this?
    catch
        return Int64(0)
    end

    return Int64(0)                                             # cannot skip; library will read
end

# PORT: archive4pl.c libarchive_seek_cb
# DIVERGES: (3).
"Seek in the underlying stream (archive4pl.c)."
function libarchive_seek_cb(
    a::Ptr{Cvoid}, cdata::Ptr{Cvoid}, request::Int64, whence::Cint
)::Int64
    ar = unsafe_pointer_to_objref(cdata)::archive_wrapper
    # SEEK_SET, SEEK_CUR, SEEK_END of the C library
    s_whence = if whence == 0
        SIO_SEEK_SET
    elseif whence == 1
        SIO_SEEK_CUR
    else
        SIO_SEEK_END
    end
    try
        data = ar.data::IOSTREAM
        Sseek64_errno(data, request, s_whence)[1] == 0 && return Int64(Stell64(data))
        Sclearerr(data)                                         # JW: TODO: why is this?
    catch
        return Int64(ARCHIVE_FATAL)
    end

    return Int64(ARCHIVE_FATAL)
end

#                    ******************************
#                    *           PROLOG           *
#                    ******************************

# PORT: archive4pl.c archive_error_code
# SYNC: 10.1.21 eb12b2e
"Raise `error(archive_error(Eno, S), _)` (archive4pl.c)."
function archive_error_code(
    ld::PL_local_data{T}, eno::Int, s::Vector{UInt8}
)::Bool where {T}
    a = PL_new_term_refs(ld, 5)
    ex, formal, n, msg, v = a, a + 1, a + 2, a + 3, a + 4
    PL_unify_integer(ld, n, eno) || return false
    PL_unify_atom_chars(ld, msg, s) || return false
    PL_cons_functor(ld, formal, _err_functor(ld, :archive_error, 2), n, msg) || return false
    PL_cons_functor(ld, ex, _err_functor(ld, :error, 2), formal, v) || return false
    return PL_raise_exception(ld, ex)
end

# PORT: archive4pl.c archive_error
# SYNC: 10.1.21 eb12b2e
"Raise `error(archive_error(Code, Message), _)` from the state of `ar` (archive4pl.c)."
function archive_error(
    ld::PL_local_data{T}, ar::archive_wrapper{T}, rc::Int
)::Bool where {T}
    eno = 0
    p = Ptr{UInt8}(C_NULL)
    if ar.archive != C_NULL
        eno = Int(ccall((:archive_errno, LIBARCHIVE), Cint, (Ptr{Cvoid},), ar.archive))
        p = ccall(
            (:archive_error_string, LIBARCHIVE), Ptr{UInt8}, (Ptr{Cvoid},), ar.archive
        )
    end

    eno == 0 && (eno = rc)
    s = if p != C_NULL
        Vector{UInt8}(unsafe_string(p))
    else
        Vector{UInt8}(
            if rc == ARCHIVE_EOF
                "eof"
            elseif rc == ARCHIVE_OK
                "ok"
            elseif rc == ARCHIVE_RETRY
                "retry"
            elseif rc == ARCHIVE_WARN
                "warn"
            elseif rc == ARCHIVE_FAILED
                "failed"
            elseif rc == ARCHIVE_FATAL
                "fatal"
            else
                "unknown"
            end
        )
    end

    return archive_error_code(ld, eno, s)
end

# PORT: archive4pl.c FILTER_ALL
const FILTER_ALL = UInt32(0x0000ffff)
# PORT: archive4pl.c FILTER_BZIP2
const FILTER_BZIP2 = UInt32(0x00000001)
# PORT: archive4pl.c FILTER_COMPRESS
const FILTER_COMPRESS = UInt32(0x00000002)
# PORT: archive4pl.c FILTER_GZIP
const FILTER_GZIP = UInt32(0x00000004)
# PORT: archive4pl.c FILTER_GRZIP
const FILTER_GRZIP = UInt32(0x00000008)
# PORT: archive4pl.c FILTER_LRZIP
const FILTER_LRZIP = UInt32(0x00000010)
# PORT: archive4pl.c FILTER_LZIP
const FILTER_LZIP = UInt32(0x00000020)
# PORT: archive4pl.c FILTER_LZMA
const FILTER_LZMA = UInt32(0x00000040)
# PORT: archive4pl.c FILTER_LZOP
const FILTER_LZOP = UInt32(0x00000080)
# PORT: archive4pl.c FILTER_NONE
const FILTER_NONE = UInt32(0x00000100)
# PORT: archive4pl.c FILTER_RPM
const FILTER_RPM = UInt32(0x00000200)
# PORT: archive4pl.c FILTER_UU
const FILTER_UU = UInt32(0x00000400)
# PORT: archive4pl.c FILTER_XZ
const FILTER_XZ = UInt32(0x00000800)
# PORT: archive4pl.c FILTER_MASK
const FILTER_MASK = UInt32(0x0000ffff)

# PORT: archive4pl.c FORMAT_7ZIP
const FORMAT_7ZIP = UInt32(0x00010000)
# PORT: archive4pl.c FORMAT_AR
const FORMAT_AR = UInt32(0x00020000)
# PORT: archive4pl.c FORMAT_CAB
const FORMAT_CAB = UInt32(0x00040000)
# PORT: archive4pl.c FORMAT_CPIO
const FORMAT_CPIO = UInt32(0x00080000)
# PORT: archive4pl.c FORMAT_EMPTY
const FORMAT_EMPTY = UInt32(0x00100000)
# PORT: archive4pl.c FORMAT_GNUTAR
const FORMAT_GNUTAR = UInt32(0x00200000)
# PORT: archive4pl.c FORMAT_ISO9660
const FORMAT_ISO9660 = UInt32(0x00400000)
# PORT: archive4pl.c FORMAT_LHA
const FORMAT_LHA = UInt32(0x00800000)
# PORT: archive4pl.c FORMAT_MTREE
const FORMAT_MTREE = UInt32(0x01000000)
# PORT: archive4pl.c FORMAT_RAR
const FORMAT_RAR = UInt32(0x02000000)
# PORT: archive4pl.c FORMAT_RAW
const FORMAT_RAW = UInt32(0x04000000)
# PORT: archive4pl.c FORMAT_TAR
const FORMAT_TAR = UInt32(0x08000000)
# PORT: archive4pl.c FORMAT_XAR
const FORMAT_XAR = UInt32(0x10000000)
# PORT: archive4pl.c FORMAT_ZIP
const FORMAT_ZIP = UInt32(0x20000000)
# PORT: archive4pl.c FORMAT_MASK
const FORMAT_MASK = 0xffff0000 % UInt32
# PORT: archive4pl.c FORMAT_ALL
const FORMAT_ALL = FORMAT_MASK & ~(FORMAT_RAW | FORMAT_MTREE)

# ORIGINAL (S13ARCH): the filter names of `add_filter`'s chain, in its order.
const archive_filter_names = (
    ("bzip2", FILTER_BZIP2), ("compress", FILTER_COMPRESS), ("gzip", FILTER_GZIP),
    ("grzip", FILTER_GRZIP), ("lrzip", FILTER_LRZIP), ("lzip", FILTER_LZIP),
    ("lzma", FILTER_LZMA), ("lzop", FILTER_LZOP), ("none", FILTER_NONE),
    ("rpm", FILTER_RPM), ("uu", FILTER_UU), ("xz", FILTER_XZ)
)

# ORIGINAL (S13ARCH): the format names of `add_format`'s chain, in its order.
const archive_format_names = (
    ("7zip", FORMAT_7ZIP), ("ar", FORMAT_AR), ("cab", FORMAT_CAB), ("cpio", FORMAT_CPIO),
    ("empty", FORMAT_EMPTY), ("gnutar", FORMAT_GNUTAR), ("iso9660", FORMAT_ISO9660),
    ("lha", FORMAT_LHA), ("mtree", FORMAT_MTREE), ("rar", FORMAT_RAR), ("raw", FORMAT_RAW),
    ("tar", FORMAT_TAR), ("xar", FORMAT_XAR), ("zip", FORMAT_ZIP)
)

# ORIGINAL (S13ARCH): `PL_get_atom_ex` answering the text the atom comparisons of the C test.
"The text of the atom `t`, or `nothing` with the type error raised."
function archive_get_atom_text(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, String} where {T}
    a = PL_get_atom_ex(ld, t)
    a === nothing && return nothing
    return _term_atom_text(ld, a)
end

# PORT: archive4pl.c enable_type
"Ask libarchive for a type; drop its bit when that fails (archive4pl.c)."
function enable_type(
    handle::Ptr{Cvoid}, ar::archive_wrapper, type::UInt32, f::String
)::Nothing
    if (ar.type & type) != 0
        fn = PL_dlsym(handle, f)
        if fn == C_NULL || ccall(fn, Cint, (Ptr{Cvoid},), ar.archive) != ARCHIVE_OK
            ar.type &= ~type
        end
    end
    return nothing
end

# PORT: archive4pl.c add_filter
"Add the filter the atom `arg` names (archive4pl.c)."
function add_filter(
    ld::PL_local_data{T}, ar::archive_wrapper{T}, arg::term_t
)::Bool where {T}
    c = archive_get_atom_text(ld, arg)
    c === nothing && return false
    if ar.how == 'w' && (ar.type & FILTER_MASK) != 0
        return ar_set_status_error(ar, PL_permission_error(ld, "set", "filter", arg))
    end
    if c == "all"
        ar.how == 'w' &&
            return ar_set_status_error(ar, PL_domain_error(ld, "write_filter", arg))
        ar.type |= FILTER_ALL
        return true
    end
    for (name, bit) in archive_filter_names
        if c == name
            ar.type |= bit
            return true
        end
    end
    return ar_set_status_error(ar, PL_domain_error(ld, "filter", arg))
end

# PORT: archive4pl.c add_format
"Add the format the atom `arg` names (archive4pl.c)."
function add_format(
    ld::PL_local_data{T}, ar::archive_wrapper{T}, arg::term_t
)::Bool where {T}
    f = archive_get_atom_text(ld, arg)
    f === nothing && return false
    if ar.how == 'w' && (ar.type & FORMAT_MASK) != 0
        return ar_set_status_error(ar, PL_permission_error(ld, "set", "format", arg))
    end
    if f == "all"
        ar.how == 'w' &&
            return ar_set_status_error(ar, PL_domain_error(ld, "write_format", arg))
        ar.type |= FORMAT_ALL
        return true
    end
    for (name, bit) in archive_format_names
        if f == name
            ar.type |= bit
            return true
        end
    end
    return ar_set_status_error(ar, PL_domain_error(ld, "format", arg))
end

# PORT: archive4pl.c scan_type_list
"Apply `add` to each element of the list `list` (archive4pl.c)."
function scan_type_list(
    ld::PL_local_data{T}, ar::archive_wrapper{T}, list::term_t, add::F
)::Bool where {T, F}
    tail = PL_copy_term_ref(ld, list)
    head = PL_new_term_ref(ld)

    while PL_get_list_ex(ld, tail, head, tail)
        add(ld, ar, head) || return false
    end

    return PL_get_nil_ex(ld, tail)
end

# PORT: archive4pl.c archive_open_options
const archive_open_options = (
    PL_option_t(:filters, OPT_TERM), PL_option_t(:formats, OPT_TERM),
    PL_option_t(:close_parent, OPT_BOOL)
)

# ORIGINAL (S13ARCH): the `archive_read_support_filter_*` block of `archive_open_stream`, in its order.
const archive_read_filters = (
    (FILTER_BZIP2, "bzip2"), (FILTER_COMPRESS, "compress"), (FILTER_GZIP, "gzip"),
    (FILTER_GRZIP, "grzip"), (FILTER_LRZIP, "lrzip"), (FILTER_LZIP, "lzip"),
    (FILTER_LZMA, "lzma"), (FILTER_LZOP, "lzop"), (FILTER_NONE, "none"),
    (FILTER_RPM, "rpm"), (FILTER_UU, "uu"), (FILTER_XZ, "xz")
)

# ORIGINAL (S13ARCH): the `archive_read_support_format_*` block of `archive_open_stream`, in its order.
const archive_read_formats = (
    (FORMAT_7ZIP, "7zip"), (FORMAT_AR, "ar"), (FORMAT_CAB, "cab"), (FORMAT_CPIO, "cpio"),
    (FORMAT_EMPTY, "empty"), (FORMAT_GNUTAR, "gnutar"), (FORMAT_ISO9660, "iso9660"),
    (FORMAT_LHA, "lha"), (FORMAT_MTREE, "mtree"), (FORMAT_RAR, "rar"), (FORMAT_RAW, "raw"),
    (FORMAT_TAR, "tar"), (FORMAT_XAR, "xar"), (FORMAT_ZIP, "zip")
)

# ORIGINAL (S13ARCH): (1), the handle of libarchive, refused by name where there is none.
"The handle of libarchive; `NotPortedError` when it cannot be opened."
function archive_library(ld::PL_local_data{T})::Ptr{Cvoid} where {T}
    handle = PL_dlopen(LIBARCHIVE, 2)                           # RTLD_NOW
    handle == C_NULL && throw(
        NotPortedError{T}(
            mk_sym(T, :archive_open_stream), "archive_open_stream/4 (archive4pl.c)",
            "S13ARCH: the system's libarchive cannot be opened"
        )
    )
    return handle
end

# ORIGINAL (S13ARCH): the `ar->how == 'r'` arm of `archive_open_stream`, a function of its own.
"Set up the read side of `ar` and open it (archive4pl.c)."
function archive_open_read(
    ld::PL_local_data{T}, ar::archive_wrapper{T}, handle::Ptr{Cvoid}
)::Bool where {T}
    ar.archive = ccall((:archive_read_new, LIBARCHIVE), Ptr{Cvoid}, ())
    ar.archive == C_NULL &&
        return ar_set_status_error(ar, PL_resource_error(ld, "memory"))

    if (ar.type & FILTER_ALL) == FILTER_ALL
        ccall(
            (:archive_read_support_filter_all, LIBARCHIVE), Cint, (Ptr{Cvoid},), ar.archive
        )
    else
        for (bit, name) in archive_read_filters
            enable_type(handle, ar, bit, "archive_read_support_filter_" * name)
        end
    end

    if (ar.type & FORMAT_ALL) == FORMAT_ALL
        ccall(
            (:archive_read_support_format_all, LIBARCHIVE), Cint, (Ptr{Cvoid},), ar.archive
        )
        enable_type(handle, ar, FORMAT_RAW, "archive_read_support_format_raw")
    else
        for (bit, name) in archive_read_formats
            enable_type(handle, ar, bit, "archive_read_support_format_" * name)
        end
    end

    a = ar.archive
    cdata = pointer_from_objref(ar)                             # rooted in gd.archives
    ccall(
        (:archive_read_set_callback_data, LIBARCHIVE), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), a,
        cdata
    )
    ccall(
        (:archive_read_set_open_callback, LIBARCHIVE), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), a,
        @cfunction(libarchive_open_cb, Cint, (Ptr{Cvoid}, Ptr{Cvoid}))
    )
    ccall(
        (:archive_read_set_read_callback, LIBARCHIVE), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), a,
        @cfunction(libarchive_read_cb, Cssize_t, (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Ptr{UInt8}}))
    )
    ccall(
        (:archive_read_set_skip_callback, LIBARCHIVE), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), a,
        @cfunction(libarchive_skip_cb, Int64, (Ptr{Cvoid}, Ptr{Cvoid}, Int64))
    )
    ccall(
        (:archive_read_set_seek_callback, LIBARCHIVE), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), a,
        @cfunction(libarchive_seek_cb, Int64, (Ptr{Cvoid}, Ptr{Cvoid}, Int64, Cint))
    )
    ccall(
        (:archive_read_set_close_callback, LIBARCHIVE), Cint, (Ptr{Cvoid}, Ptr{Cvoid}), a,
        @cfunction(libarchive_close_cb, Cint, (Ptr{Cvoid}, Ptr{Cvoid}))
    )

    rc = Int(ccall((:archive_read_open1, LIBARCHIVE), Cint, (Ptr{Cvoid},), a))
    if rc == ARCHIVE_OK
        ar.status = AR_OPENED_ARCHIVE
        return true
    end
    return archive_error(ld, ar, rc)
end

# ORIGINAL (S13ARCH): the `ar->how == 'w'` arm of `archive_open_stream`, a function of its own.
"Set up the write side of `ar` and open it (archive4pl.c)."
function archive_open_write(
    ld::PL_local_data{T}, ar::archive_wrapper{T}, handle::Ptr{Cvoid}, options::term_t
)::Bool where {T}
    ar.archive = ccall((:archive_write_new, LIBARCHIVE), Ptr{Cvoid}, ())
    ar.archive == C_NULL &&
        return ar_set_status_error(ar, PL_resource_error(ld, "memory"))
    a = ar.archive
    # Prevent libarchive from padding the last block to 10240 bytes. Some decompressors,
    # notably Oracle's jar decompressor, fail when presented with this
    ccall(
        (:archive_write_set_bytes_in_last_block, LIBARCHIVE), Cint, (Ptr{Cvoid}, Cint), a, 1
    )

    format = if (ar.type & FORMAT_7ZIP) != 0
        "7zip"
    elseif (ar.type & FORMAT_CPIO) != 0
        "cpio"
    elseif (ar.type & FORMAT_GNUTAR) != 0
        "gnutar"
    elseif (ar.type & FORMAT_ISO9660) != 0
        "iso9660"
    elseif (ar.type & FORMAT_XAR) != 0
        "xar"
    elseif (ar.type & FORMAT_ZIP) != 0
        "zip"
    else
        return ar_set_status_error(
            ar, archive_existence_error3(ld, "option", "format", options)
        )
    end
    ccall(PL_dlsym(handle, "archive_write_set_format_" * format), Cint, (Ptr{Cvoid},), a)

    filter = if (ar.type & FILTER_BZIP2) != 0
        "bzip2"
    elseif (ar.type & FILTER_COMPRESS) != 0
        "none"
    elseif (ar.type & FILTER_GZIP) != 0
        "gzip"
    elseif (ar.type & FILTER_GRZIP) != 0
        "grzip"
    elseif (ar.type & FILTER_LRZIP) != 0
        "lrzip"
    elseif (ar.type & FILTER_LZMA) != 0
        "lzma"
    elseif (ar.type & FILTER_LZMA) != 0                         # the C tests FILTER_LZMA here
        "lzop"
    elseif (ar.type & FILTER_XZ) != 0
        "xz"
    else
        "none"
    end
    ccall(PL_dlsym(handle, "archive_write_add_filter_" * filter), Cint, (Ptr{Cvoid},), a)

    rc = Int(
        ccall(
            (:archive_write_open, LIBARCHIVE), Cint,
            (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
            a, pointer_from_objref(ar),                         # rooted in gd.archives
            @cfunction(libarchive_open_cb, Cint, (Ptr{Cvoid}, Ptr{Cvoid})),
            @cfunction(
                libarchive_write_cb, Cssize_t, (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{UInt8}, Csize_t)
            ),
            @cfunction(libarchive_close_cb, Cint, (Ptr{Cvoid}, Ptr{Cvoid}))
        )
    )
    if rc == ARCHIVE_OK
        ar.status = AR_OPENED_ARCHIVE
        return true
    end
    return archive_error(ld, ar, rc)
end

# PORT: archive4pl.c archive_open_stream as pl_archive_open_stream4_va
# (PL_register_foreign("$archive_open_stream", 4, archive_open_stream, 0))
# DIVERGES: (1), (2).
"`\$archive_open_stream(+Stream, +Mode, -Archive, +Options)` (archive4pl.c)."
function pl_archive_open_stream4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    data = PL__t0
    mode = PL__t0 + 1
    handle = PL__t0 + 2
    options = PL__t0 + 3
    # If you make any changes here, also change archive_close()

    lib = archive_library(ld)
    ar = archive_wrapper_init_value(ld)
    unify_archive(ld, handle, ar) || return FFALSE

    mname = archive_get_atom_text(ld, mode)
    mname === nothing && return FFALSE
    flags = UInt32(0)
    if mname == "write"
        ar.how = 'w'
        flags = UInt32(SIO_OUTPUT)
    elseif mname == "read"
        ar.how = 'r'
        flags = UInt32(SIO_INPUT)
    else
        ar_set_status_error(ar, PL_domain_error(ld, "io_mode", mode))
        return FFALSE
    end

    stream = PL_get_stream(ld, data, flags)
    stream === nothing && return FFALSE
    ar.data = stream

    vals = PL_scan_options(ld, options, 0, "archive_option", archive_open_options)
    if vals === nothing
        ar_set_status_error(ar, false)
        return FFALSE
    end
    vals[3] === nothing || (ar.close_parent = vals[3]::Bool)
    if vals[1] !== nothing
        scan_type_list(ld, ar, vals[1]::Int, add_filter) || return FFALSE
    end
    if vals[2] !== nothing
        scan_type_list(ld, ar, vals[2]::Int, add_format) || return FFALSE
    end

    if ar.how == 'r'
        (ar.type & FILTER_ALL) == 0 && (ar.type |= FILTER_ALL)
        (ar.type & FORMAT_MASK) == 0 && (ar.type |= FORMAT_ALL)
        return archive_open_read(ld, ar, lib) ? FTRUE : FFALSE
    end
    return archive_open_write(ld, ar, lib, options) ? FTRUE : FFALSE
end

# ORIGINAL (S13ARCH): the constants of `archive_entry.h` for the file types.
const AE_IFMT = 0o170000
const AE_IFREG = 0o100000
const AE_IFLNK = 0o120000
const AE_IFSOCK = 0o140000
const AE_IFCHR = 0o020000
const AE_IFBLK = 0o060000
const AE_IFDIR = 0o040000
const AE_IFIFO = 0o010000

# ORIGINAL (S13ARCH): the two `switch`es on the file type, one table.
const archive_filetypes = (
    ("file", AE_IFREG), ("link", AE_IFLNK), ("socket", AE_IFSOCK),
    ("character_device", AE_IFCHR), ("block_device", AE_IFBLK),
    ("directory", AE_IFDIR), ("fifo", AE_IFIFO)
)

# PORT: archive4pl.c archive_property as pl_archive_property3_va
# (PL_register_foreign("archive_property", 3, archive_property, 0))
"`archive_property(+Archive, +Property, -Value)`: the filters of the archive (archive4pl.c)."
function pl_archive_property3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ar = get_archive(ld, PL__t0)
    ar === nothing && return FFALSE
    pn = archive_get_atom_text(ld, PL__t0 + 1)
    pn === nothing && return FFALSE
    value = PL__t0 + 2

    if pn == "filter"
        fcount = Int(
            ccall((:archive_filter_count, LIBARCHIVE), Cint, (Ptr{Cvoid},), ar.archive)
        )
        tail = PL_copy_term_ref(ld, value)
        head = PL_new_term_ref(ld)

        for i in 0:(fcount - 1)
            p = ccall(
                (:archive_filter_name, LIBARCHIVE), Ptr{UInt8}, (Ptr{Cvoid}, Cint),
                ar.archive, i
            )
            p == C_NULL && continue
            s = unsafe_string(p)
            s == "none" && continue

            PL_unify_list(ld, tail, head, tail) || return FFALSE
            PL_unify_atom_chars(ld, head, Vector{UInt8}(s)) || return FFALSE
        end
        return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
    end

    return FFALSE
end

# ORIGINAL (S13ARCH): a `const wchar_t *` of libarchive as the wide characters it holds.
"The code points at `p`, up to its terminating zero."
function archive_wstring(p::Ptr{UInt32})::Vector{UInt32}
    s = UInt32[]
    i = 1
    while true
        c = unsafe_load(p, i)
        c == 0 && return s
        push!(s, c)
        i += 1
    end
end

# ORIGINAL (S13ARCH): the `ar->how == 'w'` arm of `archive_next_header`, a function of its own.
"Start a new entry of an archive being written (archive4pl.c)."
function archive_new_entry(
    ld::PL_local_data{T}, ar::archive_wrapper{T}, archive::term_t, name::term_t
)::Bool where {T}
    ar.status == AR_OPENED_ENTRY && return ar_set_status_error(
        ar, PL_permission_error(ld, "next_header", "archive", archive)
    )
    s = PL_get_atom_chars(ld, name)                             # PL_get_atom_chars(name, &pathname)
    s === nothing && return ar_set_status_error(ar, PL_type_error(ld, "atom", name))
    pathname = String(s[1:_c_strlen(s)])

    if ar.entry != C_NULL
        ccall((:archive_entry_clear, LIBARCHIVE), Ptr{Cvoid}, (Ptr{Cvoid},), ar.entry)
    else
        ar.entry = ccall((:archive_entry_new, LIBARCHIVE), Ptr{Cvoid}, ())
    end
    e = ar.entry
    e == C_NULL && return ar_set_status_error(ar, PL_resource_error(ld, "memory"))
    ccall(
        (:archive_entry_set_pathname, LIBARCHIVE), Cvoid, (Ptr{Cvoid}, Cstring), e, pathname
    )
    # libarchive-3.1.2 does not tolerate an empty size with zip. Later versions may though - it
    # is fixed in git as of Dec 2013. For now, set the other entries to a sensible default
    ccall((:archive_entry_unset_size, LIBARCHIVE), Cvoid, (Ptr{Cvoid},), e)
    ccall(
        (:archive_entry_set_filetype, LIBARCHIVE), Cvoid, (Ptr{Cvoid}, Cuint), e, AE_IFREG
    )
    ccall((:archive_entry_set_perm, LIBARCHIVE), Cvoid, (Ptr{Cvoid}, Cuint), e, 0o644)
    ar.status = AR_NEW_ENTRY
    return true
end

# PORT: archive4pl.c archive_next_header as pl_archive_next_header2_va
# (PL_register_foreign("archive_next_header", 2, archive_next_header, 0))
# SYNC: 10.1.21 eb12b2e: a name that is not valid in the locale is given as its bytes, an entry without a name is passed over.
"`archive_next_header(+Archive, ?Name)`: move to the next entry (archive4pl.c)."
function pl_archive_next_header2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    archive = PL__t0
    name = PL__t0 + 1

    ar = get_archive(ld, archive)
    ar === nothing && return FFALSE
    ar.how == 'w' && return archive_new_entry(ld, ar, archive, name) ? FTRUE : FFALSE

    if ar.status == AR_NEW_ENTRY
        rc = Int(
            ccall((:archive_read_data_skip, LIBARCHIVE), Cint, (Ptr{Cvoid},), ar.archive)
        )
        rc != ARCHIVE_OK && return archive_error(ld, ar, rc) ? FTRUE : FFALSE
    elseif ar.status == AR_OPENED_ENTRY
        ar_set_status_error(ar, PL_permission_error(ld, "next_header", "archive", archive))
        return FFALSE
    end

    entry = Ref{Ptr{Cvoid}}(ar.entry)
    while true
        rc = Int(
            ccall(
                (:archive_read_next_header, LIBARCHIVE), Cint,
                (Ptr{Cvoid}, Ref{Ptr{Cvoid}}), ar.archive, entry
            )
        )
        ar.entry = entry[]
        rc == ARCHIVE_OK || break
        p = ccall(
            (:archive_entry_pathname_w, LIBARCHIVE), Ptr{UInt32}, (Ptr{Cvoid},), ar.entry
        )
        ok = false                                              # no name
        if p != C_NULL
            w = archive_wstring(p)
            ok = PL_unify_wchars(ld, name, PL_ATOM, length(w), w)
        else
            b = ccall(
                (:archive_entry_pathname, LIBARCHIVE), Ptr{UInt8}, (Ptr{Cvoid},), ar.entry
            )
            if b != C_NULL                                      # not in locale: bytes
                bname = Vector{UInt8}(unsafe_string(b))
                ok = PL_unify_chars(ld, name, PL_ATOM, length(bname), bname)
            end
        end

        if ok
            ar.status = AR_NEW_ENTRY
            return FTRUE
        end
        ld.exception_term != 0 && return FFALSE                 # PL_exception(0)
    end

    rc == ARCHIVE_EOF && return FFALSE                          # simply at the end

    return archive_error(ld, ar, rc) ? FTRUE : FFALSE
end

# PORT: archive4pl.c archive_close as pl_archive_close1_va
# (PL_register_foreign("archive_close", 1, archive_close, 0))
# SYNC: 10.1.21 eb12b2e: the archive is gone also when the close fails.
"`archive_close(+Archive)` (archive4pl.c)."
function pl_archive_close1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ar = get_archive(ld, PL__t0)
    ar === nothing && return FFALSE

    if ar.status == AR_OPENED_ENTRY
        ar.closed_archive = true
        return FTRUE
    end

    rc = archive_free_handle(ar)                                # frees ar.archive
    eno = Int(Libc.errno())
    ar.entry = C_NULL
    ar.archive = C_NULL
    ar.symbol = 0
    rc == ARCHIVE_OK && return FTRUE

    msg = Vector{UInt8}("close failed")
    return archive_error_code(ld, eno != 0 ? eno : rc, msg) ? FTRUE : FFALSE
end

#                    ******************************
#                    *           HEADERS          *
#                    ******************************

# ORIGINAL (S13ARCH): the opening tests the two header predicates share.
"The archive, the property's name and a reference to its argument; `nothing` after the error."
function archive_header_field(
    ld::PL_local_data{T}, archive::term_t, field::term_t
)::Union{Nothing, Tuple{archive_wrapper{T}, String, term_t}} where {T}
    ar = get_archive(ld, archive)
    ar === nothing && return nothing

    fd = PL_get_functor(ld, field)
    if fd === nothing
        ar_set_status_error(ar, PL_type_error(ld, "compound", field))
        return nothing
    end
    if ar.status != AR_NEW_ENTRY
        ar_set_status_error(
            ar, PL_permission_error(ld, "access", "archive_entry", archive)
        )
        return nothing
    end
    arg = PL_new_term_ref(ld)
    fd[2] == 1 || return (ar, "", arg)
    _PL_get_arg(ld, 1, field, arg)
    return (ar, _term_atom_text(ld, fd[1]), arg)
end

# PORT: archive4pl.c archive_header_prop_ as pl_archive_header_prop2_va
# (PL_register_foreign("archive_header_prop_", 2, archive_header_prop_, 0))
"`archive_header_prop_(+Archive, ?Field)`: one property of the current entry (archive4pl.c)."
function pl_archive_header_prop2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    field = PL__t0 + 1
    h = archive_header_field(ld, PL__t0, field)
    h === nothing && return FFALSE
    ar, prop, arg = h
    e = ar.entry

    if prop == "filetype"
        type = Int(ccall((:archive_entry_filetype, LIBARCHIVE), Cuint, (Ptr{Cvoid},), e))
        for (name, bits) in archive_filetypes
            (type & AE_IFMT) == bits || continue
            return PL_unify_atom(ld, arg, mk_sym(T, Symbol(name))) ? FTRUE : FFALSE
        end
        return PL_unify_integer(ld, arg, type & AE_IFMT) ? FTRUE : FFALSE
    elseif prop == "mtime"
        stamp = ccall((:archive_entry_mtime, LIBARCHIVE), Int64, (Ptr{Cvoid},), e)
        return PL_unify_float(ld, arg, Float64(stamp)) ? FTRUE : FFALSE
    elseif prop == "size"
        size = ccall((:archive_entry_size, LIBARCHIVE), Int64, (Ptr{Cvoid},), e)
        return PL_unify_int64(ld, arg, Int(size)) ? FTRUE : FFALSE
    elseif prop == "link_target"
        type = Int(ccall((:archive_entry_filetype, LIBARCHIVE), Cuint, (Ptr{Cvoid},), e))
        target = Ptr{UInt32}(C_NULL)
        if (type & AE_IFMT) == AE_IFLNK
            target = ccall(
                (:archive_entry_symlink_w, LIBARCHIVE), Ptr{UInt32}, (Ptr{Cvoid},), e
            )
        end
        target == C_NULL && return FFALSE
        w = archive_wstring(target)
        return PL_unify_wchars(ld, arg, PL_ATOM, length(w), w) ? FTRUE : FFALSE
    elseif prop == "permissions"
        perm = ccall((:archive_entry_perm, LIBARCHIVE), Cuint, (Ptr{Cvoid},), e)
        return PL_unify_integer(ld, arg, Int(perm)) ? FTRUE : FFALSE
    elseif prop == "format"
        p = ccall((:archive_format_name, LIBARCHIVE), Ptr{UInt8}, (Ptr{Cvoid},), ar.archive)
        if p != C_NULL
            s = Vector{UInt8}(unsafe_string(p))
            # C: `char lwr[50]`, the closing NUL included
            lwr = UInt8[
                0x41 <= c <= 0x5a ? c + 0x20 : c for c in view(s, 1:min(length(s), 49))
            ]
            return PL_unify_atom_chars(ld, arg, lwr) ? FTRUE : FFALSE
        end
    end

    ar_set_status_error(ar, PL_domain_error(ld, "archive_header_property", field))
    return FFALSE
end

# PORT: archive4pl.c archive_set_header_property as pl_archive_set_header_property2_va
# (PL_register_foreign("archive_set_header_property", 2, archive_set_header_property, 0))
"`archive_set_header_property(+Archive, +Field)`: set a property of the entry to write (archive4pl.c)."
function pl_archive_set_header_property2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    archive = PL__t0
    field = PL__t0 + 1
    h = archive_header_field(ld, archive, field)
    h === nothing && return FFALSE
    ar, prop, arg = h
    if ar.how != 'w'
        ar_set_status_error(ar, PL_permission_error(ld, "write", "archive_entry", archive))
        return FFALSE
    end
    e = ar.entry

    if prop == "filetype"
        a = PL_get_atom(ld, arg)
        if a === nothing
            ar_set_status_error(ar, PL_type_error(ld, "atom", arg))
            return FFALSE
        end
        name = _term_atom_text(ld, a)
        for (n, bits) in archive_filetypes
            n == name || continue
            ccall(
                (:archive_entry_set_filetype, LIBARCHIVE), Cvoid, (Ptr{Cvoid}, Cuint), e,
                bits
            )
            return FTRUE
        end
        ar_set_status_error(ar, PL_domain_error(ld, "filetype", arg))
        return FFALSE
    elseif prop == "mtime"
        mtime = PL_get_float(ld, arg)
        if mtime === nothing
            ar_set_status_error(ar, PL_type_error(ld, "float", arg))
            return FFALSE
        end
        ccall(
            (:archive_entry_set_mtime, LIBARCHIVE), Cvoid, (Ptr{Cvoid}, Int64, Clong), e,
            unsafe_trunc(Int64, mtime), 0
        )
        return FTRUE
    elseif prop == "size"
        size = PL_get_int64(ld, arg)
        if size === nothing
            ar_set_status_error(ar, PL_type_error(ld, "size", arg))
            return FFALSE
        end
        ccall((:archive_entry_set_size, LIBARCHIVE), Cvoid, (Ptr{Cvoid}, Int64), e, size)
        return FTRUE
    elseif prop == "link_target"
        atom = PL_get_atom(ld, arg)
        if atom === nothing
            ar_set_status_error(ar, PL_type_error(ld, "atom", arg))
            return FFALSE
        end
        w = PL_atom_wchars(ld, atom)
        if w === nothing                                        # an atom without text: NULL
            ccall(
                (:archive_entry_copy_symlink_w, LIBARCHIVE), Cvoid,
                (Ptr{Cvoid}, Ptr{UInt32}),
                e, C_NULL
            )
        else
            link = push!(copy(w[2]), UInt32(0))
            ccall(
                (:archive_entry_copy_symlink_w, LIBARCHIVE), Cvoid,
                (Ptr{Cvoid}, Ptr{UInt32}),
                e, link
            )
        end
        ccall(
            (:archive_entry_set_filetype, LIBARCHIVE), Cvoid, (Ptr{Cvoid}, Cuint), e,
            AE_IFLNK
        )
        return FTRUE
    end

    ar_set_status_error(ar, PL_domain_error(ld, "archive_header_property", field))
    return FFALSE
end

#                    ******************************
#                    *        READ MEMBERS        *
#                    ******************************

# PORT: archive4pl.c ar_entry_read_cb as Sfilter_read
"Read the data of the current entry (archive4pl.c)."
function Sfilter_read(ar::archive_wrapper, mem::Vector{UInt8}, from::Int, size::Int)::Int
    GC.@preserve mem begin
        return Int(
            ccall(
                (:archive_read_data, LIBARCHIVE), Cssize_t,
                (Ptr{Cvoid}, Ptr{UInt8}, Csize_t),
                ar.archive, pointer(mem, from), size
            )
        )
    end
end

# PORT: archive4pl.c ar_entry_write_cb as Sfilter_write
"Write data of the current entry (archive4pl.c)."
function Sfilter_write(ar::archive_wrapper, mem::Vector{UInt8}, from::Int, size::Int)::Int
    written = GC.@preserve mem Int(
        ccall(
            (:archive_write_data, LIBARCHIVE), Cssize_t, (Ptr{Cvoid}, Ptr{UInt8}, Csize_t),
            ar.archive, pointer(mem, from), size
        )
    )
    # In older version of libarchive (at least until 3.1.12), archive_write_data returns 0 for
    # some formats if the file size is not set. It does not set archive_errno(), unfortunately.
    # We turn this into an IO error here by returning -1
    if written == 0 && size > 0
        Libc.errno(28)                                         # ENOSPC
        return -1
    end
    return written
end

# PORT: archive4pl.c ar_entry_close_cb as Sfilter_close
# DIVERGES: the engine of the calling thread is found and noted first (upstream's `LD`).
"Close the entry stream, and the archive when it was closed meanwhile (archive4pl.c)."
function Sfilter_close(ar::archive_wrapper{T})::Int where {T}
    ar.ld = _callback_ld(_query_gd(ar.ld), ar.ld)
    if ar.closed_archive
        if ar.archive != C_NULL
            if archive_free_handle(ar) == ARCHIVE_OK
                ar.entry = C_NULL
                ar.archive = C_NULL
                ar.symbol = word(0)
            else
                return -1
            end
        end
    end
    if ar.status == AR_OPENED_ENTRY
        PL_unregister_atom(ar.ld.atoms, ar.symbol, ar.ld)
        ar.status = AR_CLOSED_ENTRY
    end
    return 0
end

# PORT: archive4pl.c ar_entry_control_cb as Sfilter_control
# SYNC: 10.1.21 eb12b2e: no size without an entry or when the entry has none.
"Encoding, size and flush of an entry stream (archive4pl.c)."
function Sfilter_control(ar::archive_wrapper, op::Int, arg)::Int
    if op == SIO_SETENCODING
        return 0                                                # allow switching encoding
    elseif op == SIO_GETSIZE
        ar.entry == C_NULL && return -1
        ccall((:archive_entry_size_is_set, LIBARCHIVE), Cint, (Ptr{Cvoid},), ar.entry) ==
        0 &&
            return -1
        (arg::Base.RefValue{Int64})[] = ccall(
            (:archive_entry_size, LIBARCHIVE), Int64, (Ptr{Cvoid},), ar.entry
        )
        return 0
    elseif op == SIO_FLUSHOUTPUT
        return 0
    end
    return -1
end

# PORT: archive4pl.c archive_open_entry as pl_archive_open_entry2_va
# (PL_register_foreign("archive_open_entry", 2, archive_open_entry, 0))
# SYNC: 10.1.21 eb12b2e: reading needs an entry that `archive_next_header/2` gave.
# DIVERGES: `Snew` does not fail for want of memory. The port keeps one reference on the archive for each entry stream it has
# made, from the stream's making to its close; the C differs.
"`archive_open_entry(+Archive, -Stream)`: a stream on the current entry (archive4pl.c)."
function pl_archive_open_entry2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    archive = PL__t0
    stream = PL__t0 + 1

    # If you make changes here, be sure to also change ar_entry_close()

    ar = get_archive(ld, archive)
    ar === nothing && return FFALSE
    direction = SIO_INPUT
    if ar.how == 'r'
        ar.status != AR_NEW_ENTRY &&
            return if PL_permission_error(ld, "access", "archive_entry", archive)
                FTRUE
            else
                FFALSE
            end
    else
        # First we must finalize the header before trying to write the data
        if ar.status != AR_NEW_ENTRY
            ar_set_status_error(
                ar, PL_permission_error(ld, "access", "archive_entry", archive)
            )
            return FFALSE
        end
        ccall(
            (:archive_write_header, LIBARCHIVE), Cint, (Ptr{Cvoid}, Ptr{Cvoid}),
            ar.archive, ar.entry
        )
        ccall((:archive_entry_free, LIBARCHIVE), Cvoid, (Ptr{Cvoid},), ar.entry)
        ar.entry = C_NULL
        direction = SIO_OUTPUT                                  # a handle for the data
    end
    entry_data = Snew(ar, UInt32(direction | SIO_RECORDPOS), Sfilterfunctions)
    ar.status = AR_OPENED_ENTRY
    PL_register_atom(ld.atoms, ar.symbol)       # We may no longer reference the archive itself
    PL_unify_stream(ld, stream, entry_data) && return FTRUE
    Sclose(entry_data, ld)                      # Sfilter_close gives the reference back
    return FFALSE
end

#                    ******************************
#                    *           INSTALL          *
#                    ******************************

# PORT: archive4pl.c install_archive4pl as archive4pl_extension
# DIVERGES: the atoms and functors are compared by their text, so none is made here.
"archive4pl.c's registration table (`install_archive4pl`'s `PL_register_foreign` calls)."
const archive4pl_extension = (
    PL_extension("\$archive_open_stream", 4, pl_archive_open_stream4_va, PL_FA_VARARGS),
    PL_extension("archive_property", 3, pl_archive_property3_va, PL_FA_VARARGS),
    PL_extension("archive_close", 1, pl_archive_close1_va, PL_FA_VARARGS),
    PL_extension("archive_next_header", 2, pl_archive_next_header2_va, PL_FA_VARARGS),
    PL_extension("archive_header_prop_", 2, pl_archive_header_prop2_va, PL_FA_VARARGS),
    PL_extension(
        "archive_set_header_property", 2, pl_archive_set_header_property2_va,
        PL_FA_VARARGS
    ),
    PL_extension("archive_open_entry", 2, pl_archive_open_entry2_va, PL_FA_VARARGS)
)

# PORT: archive4pl.c install_archive4pl
# DIVERGES: the registration runs when `use_foreign_library(foreign(archive4pl))` finds the static extension
# (src/pl-load.jl).
"Register the predicates of library(archive) in the module `m` (archive4pl.c `install_archive4pl`)."
function install_archive4pl(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    PL_register_blob_type(gd.atoms, archive_blob)
    for (k, e) in enumerate(archive4pl_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_ARCHIVE4PL_FIRST + k, e.flags
        )
    end
    return nothing
end
