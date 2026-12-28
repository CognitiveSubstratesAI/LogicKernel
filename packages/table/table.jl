# UPSTREAM: swipl-devel packages/table/table.c @ 377d072b7790
# UPSTREAM: swipl-devel packages/table/table.h @ 377d072b7790
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2025, University of Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13TAB2: external tables: all of table.c, in its order. The records are in table_types.jl, order tables in order.jl,
# the warnings in error.jl. The differences from upstream:
# (1) the file is mapped as upstream's HAVE_MMAP branch does, on Windows as its branch does; a read outside the mapping answers
#     the NUL; `char` is signed there, so a byte above 127 never equals a separator or the escape, kept here;
# (2) the handle of a table and the redo context of a query are indices into the lists of `table_statics`;
# (3) the foreign predicates are varargs with the engine as an argument;
# (4) the date `table_version/2` answers is the day Julia compiled this file (upstream: the C compiler's `__DATE__`).

# PORT: table.c BUILD_DATE as TABLE_BUILD_DATE
# DIVERGES: (4), as `COMPILED_AT` (src/os/pl-prologflag.jl); the prefix, since the kernel is one module.
"The day the table package was compiled, laid out as C's `__DATE__`: `Mmm dd yyyy`."
const TABLE_BUILD_DATE = Libc.strftime("%b %e %Y", time())

# PORT: table.h TABLE_VERSION
"The version of the table package."
const TABLE_VERSION = "1.2.3"

# PORT: table.h TABLE_MAGIC
"The magic number of a table."
const TABLE_MAGIC = 32635373

# PORT: table.h FIELD_ATOM
"Field type: atom."
const FIELD_ATOM = 0

# PORT: table.h FIELD_STRING
"Field type: string."
const FIELD_STRING = 1

# PORT: table.h FIELD_CODELIST
"Field type: list of codes."
const FIELD_CODELIST = 2

# PORT: table.h FIELD_INTEGER
"Field type: integer."
const FIELD_INTEGER = 3

# PORT: table.h FIELD_HEX
"Field type: hexadecimal integer."
const FIELD_HEX = 4

# PORT: table.h FIELD_FLOAT
"Field type: float."
const FIELD_FLOAT = 5

# PORT: table.h FIELD_SORTED
"Field flag: the field is sorted."
const FIELD_SORTED = 0x1

# PORT: table.h FIELD_UNIQUE
"Field flag: there is only one entry."
const FIELD_UNIQUE = 0x2

# PORT: table.h FIELD_DOWNCASE
"Field flag: downcase the input from the field."
const FIELD_DOWNCASE = 0x4

# PORT: table.h FIELD_MAPSPACETOUNDERSCORE
"Field flag: map a space to an underscore."
const FIELD_MAPSPACETOUNDERSCORE = 0x8

# PORT: table.h FIELD_ALLOWBADNUM
"Field flag: a bad number is read as an atom."
const FIELD_ALLOWBADNUM = 0x10

# PORT: table.h QUERY_DONTCARE
"Query flag: do not consider this field."
const QUERY_DONTCARE = 0x01

# PORT: table.h QUERY_EXACT
"Query flag: must match exactly."
const QUERY_EXACT = 0x02

# PORT: table.h QUERY_PREFIX
"Query flag: prefix match."
const QUERY_PREFIX = 0x04

# PORT: table.h QUERY_SUBSTRING
"Query flag: substring match."
const QUERY_SUBSTRING = 0x08

# PORT: table.h QUERY_MALLOCVAL
"Query flag: the value is a copy (upstream: malloc'ed)."
const QUERY_MALLOCVAL = 0x10

# PORT: table.h QUERY_READ
"Query flag: read this field."
const QUERY_READ = 0x20

# PORT: table.h TECH_LINEAR
"Search technique: linear."
const TECH_LINEAR = 0x1

# PORT: table.h TECH_BINARY
"Search technique: binary."
const TECH_BINARY = 0x2

# PORT: table.h TECH_UNIQUE
"Search technique: the key is unique."
const TECH_UNIQUE = 0x4

#                    ******************************
#                    *          CONSTANTS         *
#                    ******************************

# PORT: table.c isBlank as tbl_isBlank
# DIVERGES: the name (pl-ctype.c has an `isBlank` of its own).
"Whether the byte is a blank of a table."
tbl_isBlank(c::UInt8)::Bool = c == UInt8(' ') || c == UInt8('\t') || c == UInt8('\r')

# ORIGINAL (S13TAB2): upstream compares atoms with the `ATOM_*` statics of `init_constants`.
# By the text, as pl-tai.jl's `_atom_is`: `T` is the atom's own type, which need not be a term type.
"Whether the atom `a` is `name`."
_tbl_is(a::T, name::Symbol) where {T} =
    (!is_blob(a) && sym_text(a) == String(name))::Bool

# ORIGINAL (S13TAB2): upstream's `*(t->window + i)`; see DIVERGES (1).
"The byte at offset `i` of the window of `t`; NUL outside the file."
function _tab_byte(t::tabletag, i::Int)::UInt8
    t.buffer == C_NULL && return 0x00
    k = t.window + i
    0 <= k < t.size || return 0x00
    return unsafe_load(t.buffer, k + 1)
end

# ORIGINAL (S13TAB2): the value of a C `char` (signed).
"The byte at offset `i` of the window of `t` as C's signed `char`."
_tab_char(t::tabletag, i::Int)::Int = Int(reinterpret(Int8, _tab_byte(t, i)))

# ORIGINAL (S13TAB2): the bytes `[s, z)` of the window.
"A copy of the bytes from offset `s` up to `z` of the window of `t`."
_tab_slice(t::tabletag, s::Int, z::Int)::Vector{UInt8} =
    UInt8[_tab_byte(t, i) for i in s:(z - 1)]

#                    ******************************
#                    *            ERRORS          *
#                    ******************************

# ORIGINAL (S13TAB2): the body shared by the three reports below (upstream writes it three times).
"Raise `error(Formal(Expected, Actual), _)`."
function _tbl_raise(
    ld::PL_local_data{T}, formal::String, actual::term_t, expected::String
)::Bool where {T}
    ex = PL_new_term_ref(ld)
    PL_unify_term(
        _query_gd(ld), ld, ex,
        PL_FUNCTOR_CHARS, codeunits("error"), 2,
        PL_FUNCTOR_CHARS, codeunits(formal), 2,
        PL_CHARS, codeunits(expected),
        PL_TERM, actual,
        PL_VARIABLE
    ) || return false
    return PL_raise_exception(ld, ex)
end

# PORT: table.c domain_error as tbl_domain_error
# DIVERGES: the name (the kernel has one module).
"Raise a domain_error."
tbl_domain_error(ld::PL_local_data, actual::term_t, expected::String)::Bool =
    _tbl_raise(ld, "domain_error", actual, expected)

# PORT: table.c type_error as tbl_type_error
# DIVERGES: the name.
"Raise a type_error."
tbl_type_error(ld::PL_local_data, actual::term_t, expected::String)::Bool =
    _tbl_raise(ld, "type_error", actual, expected)

# PORT: table.c existence_error as tbl_existence_error
# DIVERGES: the name.
"Raise an existence_error."
tbl_existence_error(ld::PL_local_data, actual::term_t, expected::String)::Bool =
    _tbl_raise(ld, "existence_error", actual, expected)

# PORT: table.c format_error
"Raise the representation_error of a bad record."
function format_error(
    ld::PL_local_data{T}, pred::String, pos::Int, f::fieldtag{T}
)::Bool where {T}
    name = _term_atom_text(ld, f.name::T)
    return PL_representation_error(
        ld, "$pred: bad record, field $(f.index) ($name), char-index $pos"
    )
end

#                    ******************************
#                    *      HIGH-LEVEL GET-*      *
#                    ******************************

# PORT: table.c get_size_ex
# DIVERGES: answers the value, or `nothing` after raising.
"A non-negative size."
function get_size_ex(ld::PL_local_data, t::term_t)::Union{Nothing, Int}
    i = PL_get_int64(ld, t)
    if i !== nothing
        i < 0 && (tbl_domain_error(ld, t, "nonneg"); return nothing)
        return i
    end
    tbl_type_error(ld, t, "integer")
    return nothing
end

# PORT: table.c get_offset_ex
# DIVERGES: as `get_size_ex`.
"A non-negative offset."
function get_offset_ex(ld::PL_local_data, t::term_t)::Union{Nothing, Int}
    i = PL_get_int64(ld, t)
    if i !== nothing
        i < 0 && (tbl_domain_error(ld, t, "nonneg"); return nothing)
        return i
    end
    tbl_type_error(ld, t, "integer")
    return nothing
end

# PORT: table.c get_table_ex
# DIVERGES: (2); an integer that names no table is an existence_error (upstream reads that address).
"The table the handle names, or `nothing` after raising."
function get_table_ex(
    ld::PL_local_data{T}, handle::term_t
)::Union{Nothing, tabletag{T}} where {T}
    l = PL_get_int64(ld, handle)
    if l !== nothing
        st = _query_gd(ld).table_handles
        t = lock(st.lock) do
            1 <= l <= length(st.tables) ? st.tables[l] : nothing
        end
        t !== nothing && t.magic == TABLE_MAGIC && return t
        tbl_existence_error(ld, handle, "table")
        return nothing
    end
    tbl_type_error(ld, handle, "table")
    return nothing
end

# PORT: table.c get_type
# DIVERGES: answers the type, or `nothing`.
"The field type the atom names."
function get_type(typename::T)::Union{Nothing, Int} where {T}
    _tbl_is(typename, :atom) && return FIELD_ATOM
    _tbl_is(typename, :string) && return FIELD_STRING
    _tbl_is(typename, :code_list) && return FIELD_CODELIST
    _tbl_is(typename, :integer) && return FIELD_INTEGER
    _tbl_is(typename, :hexadecimal) && return FIELD_HEX
    _tbl_is(typename, :float) && return FIELD_FLOAT
    return nothing
end

# PORT: table.c get_field_flag
"Set the option `name` (with the argument `arg`, 0: none) of the field."
function get_field_flag(
    ld::PL_local_data{T}, name::T, arg::term_t, field::fieldtag{T}
)::Bool where {T}
    if _tbl_is(name, :sorted)
        field.flags |= FIELD_SORTED
        if arg != 0
            tab = PL_get_atom(ld, arg)
            tab === nothing && return false
            field.ord = findOrdTable(_query_gd(ld), tab)
            field.ord === nothing && return false
        end
    elseif _tbl_is(name, :unique) && arg == 0
        field.flags |= FIELD_UNIQUE
    elseif _tbl_is(name, :downcase) && arg == 0
        field.flags |= FIELD_DOWNCASE
    elseif _tbl_is(name, :syntax) && arg == 0
        field.flags |= FIELD_ALLOWBADNUM
    elseif _tbl_is(name, :map_space_to_underscore) && arg == 0
        field.flags |= FIELD_MAPSPACETOUNDERSCORE
    elseif _tbl_is(name, :width) && arg != 0
        w = PL_get_integer(ld, arg)
        w === nothing && return false
        field.width = w
    elseif _tbl_is(name, :arg) && arg != 0
        a = PL_get_integer(ld, arg)
        a === nothing && return false
        field.arg = a
    elseif _tbl_is(name, :skip) && arg == 0
        field.arg = 0
    else
        return false
    end
    return true
end

# PORT: table.c default_escape_table
"Make the default escape table of `t`."
function default_escape_table(t::tabletag)::Bool
    tab = UInt8[UInt8(i) for i in 0:255]
    if t.escape == Int('\\')
        tab[Int('b') + 1] = UInt8('\b')
        tab[Int('e') + 1] = 0x1b
        tab[Int('n') + 1] = UInt8('\n')
        tab[Int('r') + 1] = UInt8('\r')
        tab[Int('t') + 1] = UInt8('\t')
    end
    t.escape_table = tab
    return true
end

# `get_char` of table.c is the same as order.c's and is that function (order.jl).

# PORT: table.c pl_new_table as pl_new_table4_va
# DIVERGES: (2), (3); no limit of MAXFIELDS columns (upstream writes past its array).
"`new_table(+File, +Columns, +Options, -Handle)`."
function pl_new_table4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    file = PL__t0
    columns = PL__t0 + 1
    options = PL__t0 + 2
    handle = PL__t0 + 3
    fields = fieldtag{T}[]
    defarg = 1
    tail = PL_copy_term_ref(ld, columns)
    head = PL_new_term_ref(ld)
    arg = PL_new_term_ref(ld)
    table = tabletag{T}(
        0, nothing, 0, fields, -1, 0, 0, -1, nothing, REP_ISO_LATIN_1, nothing, 0, 0, 0,
        false, C_NULL, 0, -1, C_NULL, C_NULL
    )
    table.file = PL_get_atom(ld, file)
    table.file === nothing &&
        return if error_func(ld, TABLE_ERR_INSTANTIATION, "open_table/4", 1, file)
            FTRUE
        else
            FFALSE
        end

    colerr =
        () ->
            if error_func(ld, TABLE_ERR_INSTANTIATION, "new_table/4", 2, columns)
                FTRUE
            else
                FFALSE
            end
    opterr =
        () ->
            if error_func(ld, TABLE_ERR_INSTANTIATION, "new_table/4", 3, options)
                FTRUE
            else
                FFALSE
            end

    while PL_get_list(ld, tail, head, tail)
        na = PL_get_name_arity(ld, head)
        na === nothing && return colerr()
        name, arity = na
        (arity < 1 || arity > 2 || !PL_get_arg(ld, 1, head, arg)) && return colerr()
        typename = PL_get_atom(ld, arg)
        typename === nothing && return colerr()
        type = get_type(typename)
        type === nothing && return colerr()

        f = fieldtag{T}(name, length(fields), type, 0, defarg, nothing, 0)
        push!(fields, f)
        if arity == 2
            fid = PL_open_foreign_frame(ld)
            tail2 = PL_new_term_ref(ld)
            head2 = PL_new_term_ref(ld)
            arg2 = PL_new_term_ref(ld)
            _PL_get_arg(ld, 2, head, tail2)
            while PL_get_list(ld, tail2, head2, tail2)
                oa = PL_get_name_arity(ld, head2)
                oa === nothing && return colerr()
                a, optarity = oa
                if optarity == 1
                    _PL_get_arg(ld, 1, head2, arg2)
                    get_field_flag(ld, a, arg2, f) || return colerr()
                else
                    get_field_flag(ld, a, 0, f) || return colerr()
                end
            end
            PL_get_nil(ld, tail2) || return colerr()
            (f.flags & FIELD_SORTED) != 0 && (table.keyfield = f.index)
            PL_close_foreign_frame(ld, fid)
        end
        f.arg > 0 && (defarg = f.arg + 1)
    end
    PL_get_nil(ld, tail) || return colerr()

    table.record_sep = Int('\n')
    table.field_sep = Int(' ')
    PL_put_term(ld, tail, options) || return FFALSE
    while PL_get_list(ld, tail, head, tail)
        na = PL_get_name_arity(ld, head)
        na === nothing && return opterr()
        name, arity = na
        if _tbl_is(name, :escape) && arity == 2
            head2 = PL_new_term_ref(ld)
            tail2 = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, head, arg)
            esc = PL_get_integer(ld, arg)
            esc === nothing && return opterr()
            table.escape = esc
            default_escape_table(table) || return FFALSE
            _PL_get_arg(ld, 2, head, tail2)
            while PL_get_list(ld, tail2, head2, tail2)
                pa = PL_get_name_arity(ld, head2)
                (pa === nothing || !_tbl_is(pa[1], Symbol("=")) || pa[2] != 2) &&
                    return opterr()
                PL_get_arg(ld, 1, head2, arg) || return opterr()
                from = get_char(ld, arg)
                from === nothing && return opterr()
                PL_get_arg(ld, 2, head2, arg) || return opterr()
                to = get_char(ld, arg)
                to === nothing && return opterr()
                (table.escape_table::Vector{UInt8})[Int(from) + 1] = to
            end
            PL_get_nil(ld, tail2) && continue
            return opterr()
        end

        arity != 1 && return opterr()
        _PL_get_arg(ld, 1, head, arg)
        if _tbl_is(name, :record_separator)
            v = PL_get_integer(ld, arg)
            v === nothing && return opterr()
            table.record_sep = v
        elseif _tbl_is(name, :field_separator)
            v = PL_get_integer(ld, arg)
            v === nothing && return opterr()
            table.field_sep = v
        elseif _tbl_is(name, :functor)
            fn = PL_get_name_arity(ld, arg)         # SYNC: 10.1.21 (packages-table 61ff314); C's PL_new_functor() of it
            fn === nothing && return opterr()
            table.record_name, table.record_arity = fn
        elseif _tbl_is(name, :encoding)
            enc = PL_get_atom_ex(ld, arg)
            enc === nothing && return opterr()
            if _tbl_is(enc, :iso_latin_1)
                table.encoding = REP_ISO_LATIN_1
            elseif _tbl_is(enc, :utf8)
                table.encoding = REP_UTF8
            elseif _tbl_is(enc, :native)
                table.encoding = REP_MB
            else
                PL_domain_error(ld, "encoding", arg)
                return opterr()
            end
        else
            return opterr()
        end
    end
    PL_get_nil(ld, tail) || return opterr()

    table.nfields = length(fields)
    if table.record_name === nothing
        maxarg = 0
        for f in fields
            maxarg = max(maxarg, f.arg)
        end
        table.record_name = mk_sym(T, :record)
        table.record_arity = maxarg
    end

    table.magic = TABLE_MAGIC
    table.size = -1
    table.buffer = C_NULL
    table.window = 0
    table.fd = -1

    st = _query_gd(ld).table_handles
    id = lock(st.lock) do
        push!(st.tables, table)
        length(st.tables)
    end
    return PL_unify_integer(ld, handle, id) ? FTRUE : FFALSE
end

# PORT: table.c MAP_NORESERVE as TABLE_MAP_NORESERVE
# DIVERGES: <sys/mman.h>'s value on Linux and macOS, 0 on a system that has none (table.c's own definition).
"`MAP_NORESERVE` (<sys/mman.h>): reserve no swap space for the mapping."
const TABLE_MAP_NORESERVE = Cint(
    if Sys.islinux()
        0x4000
    elseif Sys.isapple()
        0x40
    else
        0
    end
)

# ORIGINAL (S13DIVEDIT): upstream's `mmap(NULL, size, PROT_READ, MAP_SHARED|MAP_NORESERVE, fd, 0)`; the constants are
# src/pl-zip.jl's.
"Map `size` bytes of the file `fd` for reading: the address, or `MAP_FAILED`."
_tab_mmap(size::Int, fd::Int)::Ptr{UInt8} =
    ccall(
        (:mmap, LIBC), Ptr{UInt8}, (Ptr{Cvoid}, Csize_t, Cint, Cint, Cint, Int64),
        C_NULL, size, MAPFILE_PROT_READ, MAPFILE_MAP_SHARED | TABLE_MAP_NORESERVE, fd, 0
    )

# ORIGINAL (S13DIVEDIT): the label `errio` of `open_table`.
"Undo a half done `open_table` and report the errno."
function _open_table_errio(ld::PL_local_data, table::tabletag)::Bool
    table.buffer != C_NULL && _mapfile_munmap(table.buffer, table.size)
    table.fd >= 0 && _mapfile_close(table.fd)
    errno = Int(Libc.errno())
    table.buffer = C_NULL
    table.window = 0
    table.fd = -1
    return error_func(ld, TABLE_ERR_IO, "open_table/1", errno, nothing)
end

@static if Sys.iswindows()
    # ORIGINAL (S13PLAT4): the `__WINDOWS__` arm of `open_table` (table.c:652-709), and its label `errio`. `CreateFile` and
    # `CreateFileMapping` are the ANSI functions, as the C calls them. As there, only a handle of 0 is an error of `CreateFile`; the
    # size is the low half of the file's (`nFileSizeLow`, at byte 36 of the 52 of BY_HANDLE_FILE_INFORMATION, <fileapi.h>:36-47).
    "Map the file of `table` for reading; false with the warning when a call fails."
    function _open_table_nt(ld::PL_local_data{T}, table::tabletag{T})::Bool where {T}
        name = _win32_z(_zip_cstr(copy(PL_atom_chars(ld, table.file::T))))
        table.hfile = ccall(                            # GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL
            (:CreateFileA, "kernel32"), stdcall, Ptr{Cvoid},
            (Ptr{UInt8}, UInt32, UInt32, Ptr{Cvoid}, UInt32, UInt32, Ptr{Cvoid}),
            name, 0x80000000, 0x1, C_NULL, 3, 0x80, C_NULL
        )
        table.hfile == C_NULL && return _open_table_errio_nt(ld, table)
        info = zeros(UInt8, 52)
        ccall(
            (:GetFileInformationByHandle, "kernel32"), stdcall, Cint,
            (Ptr{Cvoid}, Ptr{UInt8}), table.hfile, info
        ) == 0 && return _open_table_errio_nt(ld, table)

        table.size = Int(_win32_dword(info[37:40]))
        if table.size > 0
            table.hmap = ccall(                         # PAGE_READONLY
                (:CreateFileMappingA, "kernel32"), stdcall, Ptr{Cvoid},
                (Ptr{Cvoid}, Ptr{Cvoid}, UInt32, UInt32, UInt32, Ptr{UInt8}),
                table.hfile, C_NULL, 0x02, 0, table.size, C_NULL
            )
            table.hmap == C_NULL && return _open_table_errio_nt(ld, table)
            table.buffer = ccall(                       # FILE_MAP_READ
                (:MapViewOfFile, "kernel32"), stdcall, Ptr{UInt8},
                (Ptr{Cvoid}, UInt32, UInt32, UInt32, UInt), table.hmap, 0x0004, 0, 0, 0
            )
            table.buffer == C_NULL && return _open_table_errio_nt(ld, table)
        end

        table.window = 0
        table.window_size = table.size
        table.opened = true
        return true
    end

    "Undo a half done `_open_table_nt` and report the last error."
    function _open_table_errio_nt(ld::PL_local_data, table::tabletag)::Bool
        id = win32_get_last_error()
        table.hmap != C_NULL && win32_close_handle(table.hmap)
        table.hfile != C_NULL && win32_close_handle(table.hfile)
        table.buffer = C_NULL
        table.window = 0
        table.hfile = C_NULL
        table.hmap = C_NULL
        return error_func(ld, TABLE_ERR_IO, "open_table/1", id, nothing)
    end
end

# PORT: table.c open_table
# DIVERGES: (1); `goto errio` is `_open_table_errio`; the system calls are the wrappers of src/pl-zip.jl, and so is
# `_zip_cstr` (the file name is a `char *`, which ends at its first NUL).
"Map the file of the table, if it is not open."
function open_table(ld::PL_local_data{T}, table::tabletag{T})::Bool where {T}
    if !table.opened
        @static if Sys.iswindows()
            return _open_table_nt(ld, table)
        end
        table.fd = _mapfile_open(String(_zip_cstr(copy(PL_atom_chars(ld, table.file::T)))))
        table.fd < 0 && return _open_table_errio(ld, table)
        size = _mapfile_fstat(table.fd)
        size < 0 && return _open_table_errio(ld, table)

        table.size = size
        if table.size > 0
            table.buffer = _tab_mmap(table.size, table.fd)
            table.buffer == MAP_FAILED && return _open_table_errio(ld, table)
        end
        _mapfile_close(table.fd)
        table.fd = -1

        table.window = 0
        table.window_size = table.size
        table.opened = true
    end
    return true
end

# PORT: table.c pl_table_window as pl_table_window3_va
"`table_window(+Handle, +Start, +Size)`."
function pl_table_window3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    table = get_table_ex(ld, PL__t0)
    table === nothing && return FFALSE
    from = get_size_ex(ld, PL__t0 + 1)
    from === nothing && return FFALSE
    wsize = get_size_ex(ld, PL__t0 + 2)
    wsize === nothing && return FFALSE

    table.size >= 0 && from > table.size && (from = table.size)
    table.window = from
    table.size >= 0 && wsize > table.size - from && (wsize = table.size - from)
    table.window_size = wsize
    return FTRUE
end

# PORT: table.c pl_get_table_attribute as pl_get_table_attribute3_va
"`get_table_attribute(+Handle, +Name, -Value)`."
function pl_get_table_attribute3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    name = PL__t0 + 1
    value = PL__t0 + 2
    table = get_table_ex(ld, PL__t0)
    table === nothing && return FFALSE

    na = PL_get_name_arity(ld, name)
    if na !== nothing
        n, arity = na
        _tbl_is(n, :file) && arity == 0 &&
            return PL_unify_atom(ld, value, table.file::T) ? FTRUE : FFALSE
        if _tbl_is(n, :field) && arity == 1
            a = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, name, a)
            i = PL_get_integer(ld, a)
            if i !== nothing
                1 <= i <= table.nfields &&
                    return unify_field_info(ld, value, table.fields[i]) ? FTRUE : FFALSE
                return FFALSE
            end
        else
            _tbl_is(n, :field_separator) && arity == 0 &&
                return PL_unify_integer(ld, value, table.field_sep) ? FTRUE : FFALSE
            _tbl_is(n, :record_separator) && arity == 0 &&
                return PL_unify_integer(ld, value, table.record_sep) ? FTRUE : FFALSE
            _tbl_is(n, :field_count) && arity == 0 &&
                return PL_unify_integer(ld, value, table.nfields) ? FTRUE : FFALSE
            if _tbl_is(n, :key_field) && arity == 0
                table.keyfield >= 0 &&
                    return PL_unify_integer(ld, value, table.keyfield + 1) ? FTRUE : FFALSE
                return FFALSE
            end
            open_table(ld, table) || return FFALSE
            _tbl_is(n, :size) && arity == 0 &&
                return PL_unify_integer(ld, value, table.size) ? FTRUE : FFALSE
            if _tbl_is(n, :window) && arity == 0
                return if PL_unify_term(
                    _query_gd(ld), ld, value,
                    PL_FUNCTOR, PL_new_functor(ld, mk_sym(T, :-), 2),
                    PL_INT, table.window,
                    PL_INT, table.window_size
                )
                    FTRUE
                else
                    FFALSE
                end
            end
        end
    end
    return if error_func(ld, TABLE_ERR_INSTANTIATION, "get_table_attribute/3", 2, name)
        FTRUE
    else
        FFALSE
    end
end

# PORT: table.c unify_field_info
"Unify `t` with `Name(Type)` or `Name(Type, Options)`."
function unify_field_info(
    ld::PL_local_data{T}, t::term_t, field::fieldtag{T}
)::Bool where {T}
    gd = _query_gd(ld)
    flags = PL_new_term_ref(ld)
    head = PL_new_term_ref(ld)
    tail = PL_copy_term_ref(ld, flags)
    options = 0
    local type::Symbol
    if field.type == FIELD_ATOM
        type = :atom
    elseif field.type == FIELD_STRING
        type = :string
    elseif field.type == FIELD_CODELIST
        type = :code_list
    elseif field.type == FIELD_INTEGER
        type = :integer
    elseif field.type == FIELD_HEX
        type = :hexadecimal
    else
        type = :float
    end

    for (flag, opt) in (
        (FIELD_UNIQUE, :unique), (FIELD_DOWNCASE, :downcase), (FIELD_ALLOWBADNUM, :syntax),
        (FIELD_MAPSPACETOUNDERSCORE, :map_space_to_underscore)
    )
        if (field.flags & flag) != 0
            (
                PL_unify_list(ld, tail, head, tail) &&
                PL_unify_atom(ld, head, mk_sym(T, opt))
            ) || return false
            options += 1
        end
    end
    if (field.flags & FIELD_SORTED) != 0
        PL_unify_list(ld, tail, head, tail) || return false
        ord = field.ord
        if ord !== nothing
            PL_unify_term(
                gd, ld, head, PL_FUNCTOR, PL_new_functor(ld, mk_sym(T, :sorted), 1),
                PL_ATOM, ord.name::T
            ) || return false
        else
            PL_unify_atom(ld, head, mk_sym(T, :sorted)) || return false
        end
        options += 1
    end
    # as the C: these two unify `head` without a new list cell, so a field with an earlier option fails here
    if field.width > 0
        PL_unify_term(
            gd, ld, head, PL_FUNCTOR, PL_new_functor(ld, mk_sym(T, :width), 1), PL_INT,
            field.width
        ) || return false
        options += 1
    end
    if field.arg > 0
        PL_unify_term(
            gd, ld, head, PL_FUNCTOR, PL_new_functor(ld, mk_sym(T, :arg), 1), PL_INT,
            field.arg
        ) || return false
        options += 1
    end

    if options > 0
        return PL_unify_nil(ld, tail) &&
               PL_unify_term(
            gd, ld, t, PL_FUNCTOR, PL_new_functor(ld, field.name::T, 2),
            PL_ATOM, mk_sym(T, type), PL_TERM, flags
        )
    end
    return PL_unify_term(
        gd, ld, t, PL_FUNCTOR, PL_new_functor(ld, field.name::T, 1), PL_ATOM,
        mk_sym(T, type)
    )
end

# PORT: table.c pl_open_table as pl_open_table1_va
"`open_table(+Handle)`."
function pl_open_table1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    table = get_table_ex(ld, PL__t0)
    table === nothing && return FFALSE
    return open_table(ld, table) ? FTRUE : FFALSE
end

# ORIGINAL (S13TAB2): the body of `pl_close_table`, which `pl_free_table` calls too.
"Unmap the file of the table."
function _close_table(ld::PL_local_data, handle::term_t)::Bool
    table = get_table_ex(ld, handle)
    table === nothing && return false
    if table.buffer != C_NULL
        @static if Sys.iswindows()
            ccall(
                (:UnmapViewOfFile, "kernel32"), stdcall, Cint, (Ptr{UInt8},), table.buffer
            )
            table.hmap != C_NULL && win32_close_handle(table.hmap)
            table.hfile != C_NULL && win32_close_handle(table.hfile)
            table.hfile = C_NULL
            table.hmap = C_NULL
        else
            _mapfile_munmap(table.buffer, table.size)
            table.fd >= 0 && _mapfile_close(table.fd)
        end
        table.fd = -1

        table.size = -1
        table.buffer = C_NULL
        table.window = 0
        table.opened = false
    end
    return true
end

# PORT: table.c pl_close_table as pl_close_table1_va
"`close_table(+Handle)`."
function pl_close_table1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return _close_table(ld, PL__t0) ? FTRUE : FFALSE
end

# PORT: table.c pl_free_table as pl_free_table1_va
# DIVERGES: (2); the slot stays empty, so a freed handle is refused.
"`free_table(+Handle)`."
function pl_free_table1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    _close_table(ld, PL__t0) || return FFALSE
    table = get_table_ex(ld, PL__t0)
    table === nothing && return FFALSE
    table.magic = 0                                     # so it won't be recognised
    l = PL_get_int64(ld, PL__t0)::Int
    st = _query_gd(ld).table_handles
    lock(st.lock) do
        st.tables[l] = nothing
    end
    return FTRUE
end

#                    ******************************
#                    *         POSITIONING        *
#                    ******************************

# PORT: table.c find_next_record
"The start of the next non-empty record; `start` if it is the start of one."
function find_next_record(t::tabletag, start::Int)::Int
    s = start
    e = t.window_size
    er = t.record_sep
    if !(start <= 0) && _tab_char(t, s - 1) != er
        while _tab_char(t, s) != er && s < e
            s += 1
        end
    end
    while _tab_char(t, s) == er && s < e
        s += 1
    end
    return s
end

# PORT: table.c find_start_of_record
"The start of the record at `start`, or -1 outside the window."
function find_start_of_record(t::tabletag, start::Int)::Int
    er = t.record_sep
    (start < 0 || start >= t.window_size) && return -1
    start == t.window_size && start > 0 && (start -= 1)
    s = start
    if _tab_char(t, s) == er
        e = t.window_size
        while _tab_char(t, s) == er && s < e
            s += 1
        end
        return s
    else
        while s > 0 && _tab_char(t, s - 1) != er
            s -= 1
        end
        return s
    end
end

# PORT: table.c previous_record
"The start of the record before `start`, or -1."
function previous_record(t::tabletag, start::Int)::Int
    er = t.record_sep
    (start < 0 || start > t.window_size) && return -1
    s = start - 1
    while s >= 0 && _tab_char(t, s) == er
        s -= 1
    end
    return find_start_of_record(t, s)
end

# PORT: table.c pl_previous_record as pl_previous_record3_va
"`table_previous_record(+Handle, +Here, -Previous)`."
function pl_previous_record3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    t = get_table_ex(ld, PL__t0)
    t === nothing && return FFALSE
    start = get_offset_ex(ld, PL__t0 + 1)
    start === nothing && return FFALSE
    open_table(ld, t) || return FFALSE
    start <= 0 && return FFALSE
    start = previous_record(t, start)
    start < 0 && return FFALSE
    return PL_unify_integer(ld, PL__t0 + 2, start) ? FTRUE : FFALSE
end

# PORT: table.c pl_start_of_record as pl_start_of_record4_va
"`table_start_of_record(+Handle, +From, +To, -Start)`, nondeterministic."
function pl_start_of_record4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ctl = PL_foreign_control(PL__ctx)
    local f::Int
    if ctl == FRG_FIRST_CALL
        v = get_size_ex(ld, PL__t0 + 1)
        v === nothing && return FFALSE
        f = v
    elseif ctl == FRG_REDO
        f = Int(PL_foreign_context(PL__ctx))
    else
        return FTRUE
    end

    table = get_table_ex(ld, PL__t0)
    table === nothing && return FFALSE
    t = get_offset_ex(ld, PL__t0 + 2)
    t === nothing && return FFALSE
    open_table(ld, table) || return FFALSE

    # find end of search
    stop = (t < 0 || t > table.window_size) ? table.window_size : t
    # find start of search
    start = f <= 0 ? 0 : f
    start > stop && return FFALSE
    er = table.record_sep
    if !(start == 0 || _tab_char(table, start - 1) == er)
        while _tab_char(table, start) != er && start < stop
            start += 1
        end
        start >= stop && return FFALSE
    end
    while _tab_char(table, start) == er && start < stop
        start += 1
    end

    n = start
    PL_unify_integer(ld, PL__t0 + 3, n) && return PL_retry(n + 1)
    return FFALSE
end

#                    ******************************
#                    *       READING RECORDS      *
#                    ******************************

# PORT: table.c field_boundaries
# DIVERGES: answers `(sf, zf, next)`, or `nothing` for the C `FALSE`.
"The bytes of the field `f` of the record at `start`, and where the next field starts."
function field_boundaries(
    t::tabletag{T}, f::fieldtag{T}, start::Int
)::Union{Nothing, NTuple{3, Int}} where {T}
    s = start
    e = t.window_size
    local z::Int
    ef = t.field_sep
    er = t.record_sep

    if f.width > 0                                      # fixed-width field
        z = s + f.width
        z > e && return nothing
        return (s, z, z)
    end
    if ef == Int(' ')
        while tbl_isBlank(_tab_byte(t, s))              # skip leading blanks
            s >= e && return nothing
            s += 1
        end
        z = s + 1                                       # record to next blank
        while !tbl_isBlank(_tab_byte(t, z)) && _tab_char(t, z) != er
            z >= e && return nothing
            z += 1
        end
    else
        z = s
        while _tab_char(t, z) != ef && _tab_char(t, z) != er
            z >= e && return nothing
            z += 1
        end
        if _tab_char(t, z) == er && er == Int('\n') && _tab_byte(t, z - 1) == UInt8('\r')
            return (s, z - 1, z + 1)
        end
    end
    return (s, z, z + 1)
end

# PORT: table.c digitval
"The value of the digit `chr` in `base`, or -1."
function digitval(chr::UInt8, base::Int)::Int
    UInt8('0') <= chr <= UInt8('9') && return Int(chr - UInt8('0'))
    if base == 16
        UInt8('a') <= chr <= UInt8('f') && return Int(chr) + 10 - Int('a')
        UInt8('A') <= chr <= UInt8('F') && return Int(chr) + 10 - Int('A')
    end
    return -1
end

# PORT: table.c tab_memcpy
# DIVERGES: answers the copy up to its first NUL (the callers' `strlen`); the escaped character indexes the table as an
# unsigned byte; with no escape a byte 0xff is kept in a downcased field (upstream reads a table it has not made).
"Copy `len` bytes at offset `from`, applying the escape table, downcase and the space mapping of `flags`."
function tab_memcpy(table::tabletag, flags::Int, from::Int, len::Int)::Vector{UInt8}
    to = UInt8[]
    i = len
    p = from
    esc = table.escape_table
    if (flags & FIELD_DOWNCASE) != 0 || table.escape >= 0
        down = (flags & FIELD_DOWNCASE) != 0
        while i > 0
            i -= 1
            c = _tab_byte(table, p)
            if esc !== nothing && Int(reinterpret(Int8, c)) == table.escape && i > 0
                p += 1
                c = esc[Int(_tab_byte(table, p)) + 1]
                i -= 1
            end
            if down
                c = ccall(:tolower, Cint, (Cint,), Cint(reinterpret(Int8, c))) % UInt8
            end
            push!(to, c)
            p += 1
        end
    else
        append!(to, _tab_slice(table, from, from + len))
    end
    n = findfirst(==(0x00), to)
    n !== nothing && resize!(to, n - 1)
    if (flags & FIELD_MAPSPACETOUNDERSCORE) != 0
        replace!(to, UInt8(' ') => UInt8('_'))
    end
    return to
end

# PORT: table.c unify_field_text
# DIVERGES: the field is the offset `s` and the length `len` in the window.
"Unify `arg` with the text of a field, as an atom, string or code list."
function unify_field_text(
    ld::PL_local_data, t::tabletag, flags::Int, type::Int, arg::term_t, s::Int, len::Int
)::Bool
    chflags = Int(t.encoding)
    local tmp::Vector{UInt8}
    if (flags & (FIELD_DOWNCASE | FIELD_MAPSPACETOUNDERSCORE)) != 0 || t.escape >= 0
        tmp = tab_memcpy(t, flags, s, len)
    else
        tmp = _tab_slice(t, s, s + len)
    end
    if type == FIELD_ATOM
        chflags |= Int(PL_ATOM)
    elseif type == FIELD_STRING
        chflags |= Int(PL_STRING)
    elseif type == FIELD_CODELIST
        chflags |= Int(PL_CODE_LIST)
    end
    return PL_unify_chars(ld, arg, chflags, length(tmp), tmp)
end

# ORIGINAL (S13DIVEDIT): <ctype.h>'s `isspace` in the C locale: the blanks `strtod` skips.
"Whether the byte is white space."
_tab_isspace(c::UInt8)::Bool = c == UInt8(' ') || UInt8('\t') <= c <= UInt8('\r')

# ORIGINAL (S13TAB2): C's `strtod(s, &e)` on the window. It reads up to a byte that ends the number: a blank after its
# text or a NUL; when the mapping holds none after `s`, the number is read from a copy of the last bytes with a NUL.
"The number at offset `s` of the window and the offset where its text ends."
function _tab_strtod(t::tabletag, s::Int)::Tuple{Float64, Int}
    (t.buffer == C_NULL || !(0 <= t.window + s < t.size)) && return (0.0, s)
    n = t.size - t.window                               # the bytes of the mapping from the window on
    e = s
    while e < n && _tab_isspace(_tab_byte(t, e))
        e += 1
    end
    while e < n && !_tab_isspace(_tab_byte(t, e)) && _tab_byte(t, e) != 0x00
        e += 1
    end
    stop = Ref{Ptr{UInt8}}(C_NULL)
    if e < n
        p = t.buffer + t.window + s
        x = ccall(:strtod, Cdouble, (Ptr{UInt8}, Ref{Ptr{UInt8}}), p, stop)
        return (x, s + Int(stop[] - p))
    end
    b = _tab_slice(t, s, n)
    push!(b, 0x00)
    GC.@preserve b begin
        p = pointer(b)
        x = ccall(:strtod, Cdouble, (Ptr{UInt8}, Ref{Ptr{UInt8}}), p, stop)
        return (x, s + Int(stop[] - p))
    end
end

# PORT: table.c read_field
# DIVERGES: answers `nothing` for the C `FALSE`, else the start of the next field; `arg` 0 skips.
"Read the field `f` of the record at `start` into `arg`."
function read_field(
    ld::PL_local_data{T}, t::tabletag{T}, f::fieldtag{T}, start::Int, arg::term_t
)::Union{Nothing, Int} where {T}
    b = field_boundaries(t, f, start)
    b === nothing && return nothing
    s, z, next = b
    arg == 0 && return next                             # just skipping

    type = f.type
    if type == FIELD_HEX || type == FIELD_INTEGER
        base = type == FIELD_HEX ? 16 : 10
        l = 0
        digits = 0
        for a in s:(z - 1)
            code = digitval(_tab_byte(t, a), base)
            if code >= 0
                digits += 1
                l = l * base + code
            elseif !tbl_isBlank(_tab_byte(t, a))
                if (f.flags & FIELD_ALLOWBADNUM) != 0
                    return if unify_field_text(ld, t, f.flags, FIELD_ATOM, arg, s, z - s)
                        next
                    else
                        nothing
                    end
                end
                format_error(ld, "read_record", s, f)
                return nothing
            end
        end
        if digits == 0
            (f.flags & FIELD_ALLOWBADNUM) != 0 &&
                return if unify_field_text(ld, t, f.flags, FIELD_ATOM, arg, s, z - s)
                    next
                else
                    nothing
                end
            format_error(ld, "read_record", s, f)
            return nothing
        end
        return PL_unify_integer(ld, arg, l) ? next : nothing
    elseif type == FIELD_FLOAT
        g, e = _tab_strtod(t, s)
        while e < z && tbl_isBlank(_tab_byte(t, e))
            e += 1
        end
        if z == e
            return PL_unify_float(ld, arg, g) ? next : nothing
        elseif (f.flags & FIELD_ALLOWBADNUM) != 0
            return if unify_field_text(ld, t, f.flags, FIELD_ATOM, arg, s, z - s)
                next
            else
                nothing
            end
        end
        format_error(ld, "read_record", s, f)
        return nothing
    end
    return unify_field_text(ld, t, f.flags, type, arg, s, z - s) ? next : nothing
end

# PORT: table.c read_record
# DIVERGES: answers `nothing` for the C `FALSE`, else the start of the next record.
"Unify `record` with the record at `start`."
function read_record(
    ld::PL_local_data{T}, t::tabletag{T}, start::Int, record::term_t
)::Union{Nothing, Int} where {T}
    arg = PL_new_term_ref(ld)
    open_table(ld, t) || return nothing                 # just make sure
    PL_unify_functor(ld, record, t.record_name::T, t.record_arity) || return nothing

    for f in t.fields
        if f.arg > 0
            PL_get_arg(ld, f.arg, record, arg) || return nothing
            next = read_field(ld, t, f, start, arg)
        else
            next = read_field(ld, t, f, start, 0)
        end
        next === nothing && return nothing
        start = next
    end
    return find_next_record(t, start)
end

# PORT: table.c pl_read_record as pl_read_record4_va
"`read_table_record(+Handle, +From, -To, -Record)`."
function pl_read_record4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    table = get_table_ex(ld, PL__t0)
    table === nothing && return FFALSE
    start = get_offset_ex(ld, PL__t0 + 1)
    start === nothing && return FFALSE
    open_table(ld, table) || return FFALSE
    start = find_start_of_record(table, start)
    start < 0 && return FFALSE
    stop = read_record(ld, table, start, PL__t0 + 3)
    stop !== nothing && return PL_unify_integer(ld, PL__t0 + 2, stop) ? FTRUE : FFALSE
    return FFALSE
end

# PORT: table.c pl_read_record_data as pl_read_record_data4_va
"`read_table_record_data(+Handle, +From, -To, -String)`."
function pl_read_record_data4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    table = get_table_ex(ld, PL__t0)
    table === nothing && return FFALSE
    start = get_offset_ex(ld, PL__t0 + 1)
    start === nothing && return FFALSE
    open_table(ld, table) || return FFALSE
    start = find_start_of_record(table, start)
    start < 0 && return FFALSE
    stop = find_next_record(table, start + 1)
    (stop <= start || !PL_unify_integer(ld, PL__t0 + 2, stop)) && return FFALSE
    len = stop - start - 1
    return if PL_unify_string_nchars(
        ld, PL__t0 + 3, len, _tab_slice(table, start, start + len)
    )
        FTRUE
    else
        FFALSE
    end
end

# PORT: table.c pl_read_fields as pl_read_fields4_va
"`read_table_fields(+Handle, +From, -To, +Fields)`."
function pl_read_fields4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    fields = PL__t0 + 3
    tail = PL_copy_term_ref(ld, fields)
    head = PL_new_term_ref(ld)

    table = get_table_ex(ld, PL__t0)
    table === nothing && return FFALSE
    start = get_offset_ex(ld, PL__t0 + 1)
    start === nothing && return FFALSE
    open_table(ld, table) || return FFALSE
    start = find_start_of_record(table, start)
    start < 0 && return FFALSE
    argv = zeros(Int, table.nfields)
    ferr =
        () ->
            if error_func(ld, TABLE_ERR_INSTANTIATION, "read_fields/4", 4, fields)
                FTRUE
            else
                FFALSE
            end

    while PL_get_list(ld, tail, head, tail)
        na = PL_get_name_arity(ld, head)
        (na === nothing || na[2] != 1) && return ferr()
        a = na[1]
        i = findfirst(f -> sym_key(f.name::T) == sym_key(a), table.fields)
        i === nothing && return ferr()                  # no such record
        argv[i] = PL_new_term_ref(ld)
        PL_get_arg(ld, 1, head, argv[i]) || return FFALSE
    end
    PL_get_nil(ld, tail) || return ferr()

    for (i, f) in enumerate(table.fields)
        next = read_field(ld, table, f, start, argv[i])
        next === nothing && return FFALSE
        start = next
    end

    return PL_unify_integer(ld, PL__t0 + 2, find_next_record(table, start)) ? FTRUE : FFALSE
end

#                    ******************************
#                    *            SEARCH          *
#                    ******************************

# PORT: table.c MR_BIND
"match flag: bind results."
const MR_BIND = Int(0x01)

# PORT: table.c MR_KEY_ONLY
"match flag: only compare the key (= sorted) field."
const MR_KEY_ONLY = Int(0x02)

# PORT: table.c MATCH_ERROR
"Prolog (resource) error."
const MATCH_ERROR = -3

# PORT: table.c MATCH_NORECORD
"Bad record."
const MATCH_NORECORD = -2

# PORT: table.c MATCH_LT
"<"
const MATCH_LT = -1

# PORT: table.c MATCH_EQ
"=="
const MATCH_EQ = 0

# PORT: table.c MATCH_GT
">"
const MATCH_GT = 1

# PORT: table.c MATCH_NE
"!="
const MATCH_NE = 2

# ORIGINAL (S13TAB2): C's `strncmp(a, b + offset, n)`, answering -1, 0 or 1.
"Compare at most `n` bytes of the two C strings."
function _tab_strncmp(a::Vector{UInt8}, b::Vector{UInt8}, n::Int, offset::Int=0)::Int
    i = 1
    while i <= n
        x = _ord_byte(a, i)
        y = _ord_byte(b, i + offset)
        x != y && return x < y ? -1 : 1
        x == 0x00 && return 0
        i += 1
    end
    return 0
end

# PORT: table.c match_field
# DIVERGES: answers `(result, next)`.
"Match the field `f` of the record at `start` against its query."
function match_field(
    ld::PL_local_data{T}, t::tabletag{T}, f::fieldtag{T}, q::fieldquerytag{T}, start::Int,
    bind::Bool
)::Tuple{Int, Int} where {T}
    b = field_boundaries(t, f, start)
    b === nothing && return (MATCH_NORECORD, start)
    a, z, next = b
    (((q.flags & QUERY_DONTCARE) != 0 && !bind) || q.flags == QUERY_DONTCARE) &&
        return (MATCH_EQ, next)

    type = f.type
    if type == FIELD_ATOM || type == FIELD_STRING || type == FIELD_CODELIST
        len = z - a
        tmp = tab_memcpy(t, f.flags, a, len)
        if (q.flags & QUERY_READ) != 0
            ok = if type == FIELD_ATOM
                PL_unify_atom_chars(ld, q.term, tmp)
            elseif type == FIELD_STRING
                PL_unify_string_chars(ld, q.term, tmp)
            else
                PL_unify_list_chars(ld, q.term, tmp)
            end
            return (ok ? MATCH_EQ : MATCH_ERROR, next)
        end
        ord = q.ord
        if (q.flags & QUERY_EXACT) != 0
            ord !== nothing && return (compare_strings(q.s, tmp, typemax(Int), ord), next)
            return (_tab_strncmp(q.s, tmp, typemax(Int)), next)
        elseif (q.flags & QUERY_PREFIX) != 0
            ord !== nothing && return (compare_strings(q.s, tmp, q.length, ord), next)
            return (_tab_strncmp(q.s, tmp, q.length), next)
        elseif (q.flags & QUERY_SUBSTRING) != 0         # Use Boyle Moore
            ls = q.length
            for i in 0:(len - ls)
                r = if ord !== nothing
                    compare_strings(q.s, tmp, ls, ord, i + 1)
                else
                    _tab_strncmp(q.s, tmp, ls, i)
                end
                r == 0 && return (MATCH_EQ, next)
            end
            return (MATCH_NE, next)
        end
    end
    if type == FIELD_HEX || type == FIELD_INTEGER
        base = type == FIELD_HEX ? 16 : 10
        l = 0
        digits = 0
        while a < z
            code = digitval(_tab_byte(t, a), base)
            if code >= 0
                digits += 1
                l = l * base + code
            elseif !tbl_isBlank(_tab_byte(t, a))
                (f.flags & FIELD_ALLOWBADNUM) != 0 && return (MATCH_NE, next)
                format_error(ld, "match_record", a, f)
                return (MATCH_NORECORD, next)
            end
            a += 1
        end
        if digits == 0
            (f.flags & FIELD_ALLOWBADNUM) != 0 && return (MATCH_NE, next)
            format_error(ld, "match_record", a, f)          # no return: the value is 0, as upstream
        end
        if (q.flags & QUERY_READ) != 0
            return (PL_unify_integer(ld, q.term, l) ? MATCH_EQ : MATCH_ERROR, next)
        end
        return (
            if q.i == l
                MATCH_EQ
            elseif q.i < l
                MATCH_LT
            else
                MATCH_GT
            end,
            next
        )
    elseif type == FIELD_FLOAT
        x, e = _tab_strtod(t, a)
        while e < z && tbl_isBlank(_tab_byte(t, e))
            e += 1
        end
        if z != e
            (f.flags & FIELD_ALLOWBADNUM) != 0 && return (MATCH_NE, next)
            format_error(ld, "match_record", a, f)
            return (MATCH_NORECORD, next)
        end
        if (q.flags & QUERY_READ) != 0
            return (PL_unify_float(ld, q.term, x) ? MATCH_EQ : MATCH_ERROR, next)
        end
        return (
            if q.f == x
                MATCH_EQ
            elseif q.f < x
                MATCH_LT
            else
                MATCH_GT
            end,
            next
        )
    end
    return (MATCH_NORECORD, next)
end

# PORT: table.c match_record
# DIVERGES: answers `(result, next record)`.
"Match the record at `start` against the query."
function match_record(
    ld::PL_local_data{T}, q::querytag{T}, start::Int, flags::Int
)::Tuple{Int, Int} where {T}
    rval = MATCH_EQ
    t = q.table
    orgstart = start

    for (f, qf) in zip(t.fields, q.field)
        (flags & MR_KEY_ONLY) != 0 && (f.flags & FIELD_SORTED) == 0 && continue
        match, start = match_field(ld, t, f, qf, start, (flags & MR_BIND) != 0)
        if match == MATCH_NORECORD || match == MATCH_ERROR
            rval = match
            break
        elseif match != MATCH_EQ
            if rval == MATCH_EQ || (f.flags & FIELD_SORTED) != 0
                rval = match
            end
        end
    end

    start <= orgstart && (start = orgstart + 1)         # avoid being trapped!
    return (rval, find_next_record(t, start))
end

# PORT: table.c execute_binary_search
"The offset of the first matching record of a sorted table, -1 if there is none."
function execute_binary_search(ld::PL_local_data{T}, q::querytag{T})::Int where {T}
    t = q.table
    low = 0
    high = t.window_size
    here = find_start_of_record(t, div(low + high, 2))

    while true
        match, next = match_record(ld, q, here, MR_KEY_ONLY)
        if match == MATCH_ERROR
            return -1
        elseif match == MATCH_NORECORD
            here >= t.window_size && return 0           # upstream's `return FALSE`
            here = next
            continue
        elseif match == MATCH_LT
            high = here
            mid = div(low + high, 2)
            rc = find_start_of_record(t, mid)
            while rc == here && mid > low
                mid -= 1
                rc = find_start_of_record(t, mid)
            end
            here = rc
        elseif match == MATCH_GT
            low = here
            here = find_start_of_record(t, div(low + high, 2))
        elseif match == MATCH_EQ
            if (t.fields[t.keyfield + 1].flags & FIELD_UNIQUE) != 0
                q.technique |= TECH_UNIQUE
                return here
            else
                first = here
                prev = here
                while prev > 0                          # find the first
                    prev = previous_record(t, prev)
                    m, _ = match_record(ld, q, prev, MR_KEY_ONLY)
                    if m == MATCH_EQ
                        first = prev
                        continue
                    elseif m == MATCH_ERROR
                        return -1
                    end
                    break
                end
                return first
            end
        else
            return -1
        end
        if low == here
            while here <= high && here < t.window_size
                m, next = match_record(ld, q, here, MR_KEY_ONLY)
                m == MATCH_EQ && return here
                m == MATCH_ERROR && return -1
                here = next
            end
            return -1
        end
    end
end

# PORT: table.c rebind_query_vars
"Refill the term references of the variable fields for a redo of `in_table/3`."
function rebind_query_vars(
    ld::PL_local_data{T}, q::querytag{T}, from::term_t
)::Bool where {T}
    if q.nvars > 0
        tail = PL_copy_term_ref(ld, from)
        head = PL_new_term_ref(ld)
        arg = PL_new_term_ref(ld)
        varsleft = q.nvars

        while PL_get_list(ld, tail, head, tail)
            PL_get_arg(ld, 1, head, arg) || return false
            if PL_is_variable(ld, arg)
                na = PL_get_name_arity(ld, head)
                na === nothing && return false
                name = na[1]
                i = findfirst(f -> sym_key(f.name::T) == sym_key(name), q.table.fields)
                if i !== nothing
                    q.field[i].term = PL_copy_term_ref(ld, arg)
                    varsleft -= 1
                    varsleft == 0 && return true
                end
            end
        end
    end
    return true
end

# PORT: table.c make_query
# DIVERGES: a field named twice after it has a value or is read is refused with the warning of `in_table/3`.
"The query of the field list `from`, or `nothing`."
function make_query(
    ld::PL_local_data{T}, t::tabletag{T}, from::term_t
)::Union{Nothing, querytag{T}} where {T}
    gd = _query_gd(ld)
    fields = fieldquerytag{T}[
        fieldquerytag{T}(0, UInt8[], 0.0, 0, 0, nothing, QUERY_DONTCARE) for
        _ in 1:t.nfields
    ]
    q = querytag{T}(t, 0, 0, 0, fields)
    tail = PL_copy_term_ref(ld, from)
    head = PL_new_term_ref(ld)
    arg = PL_new_term_ref(ld)

    while PL_get_list(ld, tail, head, tail)
        na = PL_get_name_arity(ld, head)
        na === nothing && return nothing
        name, arity = na
        (arity < 1 || arity > 2) && return nothing
        _PL_get_arg(ld, 1, head, arg)
        i = findfirst(f -> sym_key(f.name::T) == sym_key(name), t.fields)
        i === nothing && return nothing
        qf = q.field[i]

        if PL_is_variable(ld, arg)
            qf.flags |= QUERY_READ
            qf.term = PL_copy_term_ref(ld, arg)
            q.nvars += 1
            continue
        end

        qf.flags &= ~QUERY_DONTCARE
        qf.flags == 0 || return nothing                 # upstream: assert()
        type = t.fields[i].type
        if type == FIELD_ATOM || type == FIELD_STRING || type == FIELD_CODELIST
            s = PL_get_atom_chars(ld, arg)
            if s === nothing
                s = PL_get_chars(ld, arg, CVT_ALL)
                s === nothing && return nothing
                qf.flags |= QUERY_MALLOCVAL
            end
            qf.s = s[1:(_c_strlen(s))]
            qf.length = length(qf.s)
        elseif type == FIELD_HEX || type == FIELD_INTEGER
            v = PL_get_long(ld, arg)
            v === nothing && return nothing
            qf.i = v
        elseif type == FIELD_FLOAT
            d = PL_get_float(ld, arg)
            d === nothing && return nothing
            qf.f = d
        end

        qf.ord = t.fields[i].ord
        if arity == 1
            qf.flags |= QUERY_EXACT                     # default
        else
            _PL_get_arg(ld, 2, head, arg)
            oa = PL_get_name_arity(ld, arg)
            (oa === nothing || oa[2] > 1) && return nothing
            opt = oa[1]
            if _tbl_is(opt, :prefix)
                qf.flags |= QUERY_PREFIX
            elseif _tbl_is(opt, :substring)
                qf.flags |= QUERY_SUBSTRING
            elseif _tbl_is(opt, Symbol("="))
                qf.flags |= QUERY_EXACT
            else
                return nothing
            end
            if PL_get_arg(ld, 1, arg, arg)
                tab = PL_get_atom(ld, arg)
                tab === nothing && return nothing
                if !_tbl_is(tab, :exact)
                    qf.ord = findOrdTable(gd, tab)
                    qf.ord === nothing && return nothing
                end
            end
        end
    end
    PL_get_nil(ld, tail) || return nothing

    if t.keyfield >= 0 &&
        (
            q.field[t.keyfield + 1].flags == QUERY_EXACT ||
            q.field[t.keyfield + 1].flags == QUERY_PREFIX
        ) &&
        q.field[t.keyfield + 1].ord === t.fields[t.keyfield + 1].ord
        q.technique |= TECH_BINARY
    else
        q.technique |= TECH_LINEAR
    end
    return q
end

# PORT: table.c unique_match
"Whether a given field of the query is unique."
function unique_match(q::querytag)::Bool
    for (qf, f) in zip(q.field, q.table.fields)
        (qf.flags & QUERY_DONTCARE) == 0 && (f.flags & FIELD_UNIQUE) != 0 && return true
    end
    return false
end

# ORIGINAL (S13TAB2): the queries in progress; see DIVERGES (2). `free_query` is below.
"Keep the query `q` and answer its index (at `k`, if it has one)."
function _save_query(ld::PL_local_data{T}, q::querytag{T}, k::Int)::Int where {T}
    k > 0 && return k
    st = _query_gd(ld).table_handles
    return lock(st.lock) do
        i = findfirst(isnothing, st.queries)
        if i === nothing
            push!(st.queries, q)
            return length(st.queries)
        end
        st.queries[i] = q
        return i
    end
end

# PORT: table.c free_query
# DIVERGES: (2); forgets the query kept at `k` (0: none).
"Forget a query."
function free_query(ld::PL_local_data, k::Int)::Nothing
    k > 0 || return nothing
    st = _query_gd(ld).table_handles
    lock(st.lock) do
        st.queries[k] = nothing
    end
    return nothing
end

# ORIGINAL (S13TAB2): upstream's `free_query(q); return rv;`.
"Forget the query kept at `k` and answer `rv`."
function _in_table_done(ld::PL_local_data, k::Int, rv::foreign_t)::foreign_t
    free_query(ld, k)
    return rv
end

# PORT: table.c pl_in_table as pl_in_table3_va
"`in_table(+Handle, +Fields, -RecordId)`, nondeterministic."
function pl_in_table3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    handle = PL__t0
    spec = PL__t0 + 1
    record = PL__t0 + 2
    ctl = PL_foreign_control(PL__ctx)
    local q::querytag{T}
    k = 0

    if ctl == FRG_FIRST_CALL
        t = get_table_ex(ld, handle)
        t === nothing && return FFALSE
        open_table(ld, t) || return FFALSE
        made = make_query(ld, t, spec)
        made === nothing &&
            return if error_func(ld, TABLE_ERR_INSTANTIATION, "in_table/3", 2, handle)
                FTRUE
            else
                FFALSE
            end
        q = made
        PL_is_variable(ld, record) ||
            return if error_func(ld, TABLE_ERR_INSTANTIATION, "in_table/3", 3, record)
                FTRUE
            else
                FFALSE
            end
        if (q.technique & TECH_BINARY) != 0
            q.offset = execute_binary_search(ld, q)
            q.offset == -1 && return FFALSE
        end
    elseif ctl == FRG_REDO
        k = PL_foreign_context_address(PL__ctx)
        st = _query_gd(ld).table_handles
        q = (@lock st.lock st.queries[k])::querytag{T}      # `queries` may grow in another thread
        rebind_query_vars(ld, q, spec)
    else
        free_query(ld, PL_foreign_context_address(PL__ctx))
        return FTRUE
    end

    if (q.technique & TECH_BINARY) != 0
        if (q.technique & TECH_UNIQUE) != 0
            rc, next = match_record(ld, q, q.offset, MR_BIND)
            if rc == MATCH_EQ
                PL_unify_integer(ld, record, q.offset) ||
                    return _in_table_done(ld, k, FFALSE)
                unique_match(q) && return _in_table_done(ld, k, FTRUE)
                q.offset = next
                return PL_retry_address(_save_query(ld, q, k))
            end
        else
            while true
                rc, next = match_record(ld, q, q.offset, 0)
                if rc == MATCH_EQ
                    bound, next = match_record(ld, q, q.offset, MR_BIND)
                    (bound == MATCH_ERROR || !PL_unify_integer(ld, record, q.offset)) &&
                        return _in_table_done(ld, k, FFALSE)
                    unique_match(q) && return _in_table_done(ld, k, FTRUE)
                    q.offset = next
                    return PL_retry_address(_save_query(ld, q, k))
                elseif rc == MATCH_ERROR
                    return _in_table_done(ld, k, FFALSE)
                end
                q.offset = next
                key, next = match_record(ld, q, q.offset, MR_KEY_ONLY)
                key == MATCH_EQ || break
            end
        end
        return _in_table_done(ld, k, FFALSE)
    end

    while q.offset < q.table.window_size
        rc, next = match_record(ld, q, q.offset, 0)
        if rc == MATCH_EQ
            _, next = match_record(ld, q, q.offset, MR_BIND)
            PL_unify_integer(ld, record, q.offset) || return _in_table_done(ld, k, FFALSE)
            unique_match(q) && return _in_table_done(ld, k, FTRUE)
            q.offset = next
            return PL_retry_address(_save_query(ld, q, k))
        end
        q.offset = next
    end
    return _in_table_done(ld, k, FFALSE)
end

#                    ******************************
#                    *            VERSION         *
#                    ******************************

# PORT: table.c pl_table_version as pl_table_version2_va
# DIVERGES: (4).
"`table_version(-Version, -Date)`."
function pl_table_version2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    PL_unify_atom_chars(ld, PL__t0, Vector{UInt8}(TABLE_VERSION)) &&
        PL_unify_atom_chars(ld, PL__t0 + 1, Vector{UInt8}(TABLE_BUILD_DATE)) &&
        return FTRUE
    return FFALSE
end

#                    ******************************
#                    *         INSTALLATION       *
#                    ******************************

# ORIGINAL (S13TAB2): the `PL_register_foreign` calls of `install_table`, as the table src/pl-ext.jl binds.
"The predicates `install_table` registers."
const table_extension = (
    PL_extension("table_version", 2, pl_table_version2_va, PL_FA_VARARGS),
    PL_extension("new_table", 4, pl_new_table4_va, PL_FA_VARARGS),
    PL_extension("open_table", 1, pl_open_table1_va, PL_FA_VARARGS),
    PL_extension("close_table", 1, pl_close_table1_va, PL_FA_VARARGS),
    PL_extension("free_table", 1, pl_free_table1_va, PL_FA_VARARGS),
    PL_extension("table_window", 3, pl_table_window3_va, PL_FA_VARARGS),
    PL_extension("read_table_record", 4, pl_read_record4_va, PL_FA_VARARGS),
    PL_extension("read_table_record_data", 4, pl_read_record_data4_va, PL_FA_VARARGS),
    PL_extension("read_table_fields", 4, pl_read_fields4_va, PL_FA_VARARGS),
    PL_extension("get_table_attribute", 3, pl_get_table_attribute3_va, PL_FA_VARARGS),
    PL_extension("table_previous_record", 3, pl_previous_record3_va, PL_FA_VARARGS),
    PL_extension(
        "table_start_of_record", 4, pl_start_of_record4_va,
        PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("in_table", 3, pl_in_table3_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS)
)

# PORT: table.c install_table
# (table.c's `install` only calls it)
# DIVERGES: binds each predicate into `m` at `_EXT_TABLE_FIRST + k` (src/pl-ext.jl).
"Register the predicates of library(table) in the module `m` (table.c `install_table`)."
function install_table(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    install_order(gd, ld, m)

    for (k, e) in enumerate(table_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_TABLE_FIRST + k, e.flags)
    end
    return nothing
end
