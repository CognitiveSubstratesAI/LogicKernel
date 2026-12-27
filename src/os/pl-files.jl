# UPSTREAM: swipl-devel src/os/pl-files.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/os/pl-files.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/os/pl-file.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/os/pl-file.h @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2023, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): re-cite only, no code change (cbf4e189..18168e62 compared, D-0447 Q1) — pl-file.c: set_eof_action, newline mode (cd67bb35, dfc1c55d, 4f259069) ported; shareStandardStream (87fc7589) is in src/os/pl-file.jl.
# FILES (pl-files.c), since Y1: the file name a term holds (`PL_get_file_name`) and delete_file/1; since LB2b
# the file helpers (LastModifiedFile, SizeFile, AccessFile, ExistsFile, ExistsDirectory, ReadLink, DeRefLink,
# SameFile, RenameFile, MarkExecutable) and, as the groups land, the predicates of upstream's table.
#
# LB2b: `PL_get_file_name` honours `PL_FILE_ABSOLUTE`, `PL_FILE_OSPATH`, `PL_FILE_EXIST`, `PL_FILE_READ`,
# `PL_FILE_WRITE`, `PL_FILE_EXECUTE` and the `file_name_variables` flag; `PL_FILE_SEARCH`, which calls
# `system:absolute_file_name/3` of init.pl, is called since R2 LB4; since W12-TMPFILES delete_file/1 first tries the
# registry of the temporary names (`DeleteTemporaryFile`, src/os/pl-os.jl), which tmp_file/2, tmp_directory/2 and `$tmp_file_stream`/4 fill.

# ORIGINAL (Y1): `PATH_MAX` (<limits.h>) on Linux.
"The longest file name `get_file_name` accepts, in bytes, the terminating NUL included (Linux)."
const PATH_MAX = 4096

# PORT: pl-file.c file_name_is_iri
# DIVERGES: lives here, where the file-name functions are (pl-file.jl holds the stream layer); the
# name is a `String`.
"""
    file_name_is_iri(path) -> Int

The length of the IRI scheme `path` starts with — two or more lower-case letters followed by `://`, 4 for
`http://` — and else 0 (pl-file.c).
"""
function file_name_is_iri(path::AbstractString)::Int
    b = codeunits(path)
    n = length(b)
    s = 1
    while s <= n && UInt8('a') <= b[s] <= UInt8('z')
        s += 1
    end
    if s - 1 >= 2 && s + 2 <= n && b[s] == UInt8(':') && b[s + 1] == UInt8('/') &&
        b[s + 2] == UInt8('/')
        return s - 1
    end
    return 0
end

# PORT: pl-files.h ACCESS_EXIST
"`AccessFile` mode: the file exists (pl-files.h, 0x0000)."
const ACCESS_EXIST = 0
# PORT: pl-files.h ACCESS_EXECUTE
"`AccessFile` mode bit: execute access (pl-files.h, 0x0001)."
const ACCESS_EXECUTE = 1
# PORT: pl-files.h ACCESS_READ
"`AccessFile` mode bit: read access (pl-files.h, 0x0002)."
const ACCESS_READ = 2
# PORT: pl-files.h ACCESS_WRITE
"`AccessFile` mode bit: write access (pl-files.h, 0x0004)."
const ACCESS_WRITE = 4
# PORT: pl-files.h ACCESS_FILE
"`AccessFile` mode bit, the IRI extension: a regular file (pl-files.h, 0x0008)."
const ACCESS_FILE = 8
# PORT: pl-files.h ACCESS_DIRECTORY
"`AccessFile` mode bit, the IRI extension: a directory (pl-files.h, 0x0010)."
const ACCESS_DIRECTORY = 16

# PORT: pl-file.h IRI_OPEN
"`iri_hook` operation (pl-file.h `iri_op`): `open(Mode, Options)`, answers a stream."
const IRI_OPEN = 0
# PORT: pl-file.h IRI_ACCESS
"`iri_hook` operation (pl-file.h `iri_op`): `access(Mode)`, answers a Boolean."
const IRI_ACCESS = 1
# PORT: pl-file.h IRI_SIZE
"`iri_hook` operation (pl-file.h `iri_op`): `size`, answers an integer."
const IRI_SIZE = 2
# PORT: pl-file.h IRI_TIME
"`iri_hook` operation (pl-file.h `iri_op`): `time`, answers a float."
const IRI_TIME = 3

# ORIGINAL (LB2b): `access(2)` modes of <unistd.h> on Linux.
const F_OK = 0
const X_OK = 1
const W_OK = 2
const R_OK = 4

# ORIGINAL (LB2b): `stat(2)` through libuv. `Base.stat` returns the status of a missing file (`ENOENT`,
# `ENOTDIR`, `EINVAL`) as a field and throws `Base.IOError` for the other errors; both come back here as the
# negative libuv status, which is the negated `errno`.
"""
    statfunc(path) -> StatStruct or Int

`stat(2)` of `path`: the status, or the negated `errno` of the failure (pl-files.c `statfunc`).
"""
function statfunc(path::String)::Union{Base.Filesystem.StatStruct, Int}
    st = try
        stat(path)
    catch e
        e isa Base.IOError || rethrow()
        return -os_uv_errno(e.code)
    end
    return st.ioerrno == 0 ? st : -os_uv_errno(st.ioerrno)
end

# PORT: pl-files.c LastModifiedFile
# DIVERGES: returns `(time, errno)`, `errno` 0 for success (upstream: a Bool and `*tp`); the time is Julia's
# `sec + nsec*1.0e-9` where upstream computes `sec + nsec/1.0e9` (representation only: a last-bit difference).
"The last modification time of `name` as a POSIX timestamp and an `errno` (0 = ok) (pl-files.c)."
function LastModifiedFile(name::String)::Tuple{Float64, Int}
    @static Sys.iswindows() && return _nt_modified(name)        # #ifdef O_XOS
    st = statfunc(OsPath(name))
    st isa Int && return (0.0, -st)
    return (st.mtime, 0)
end

# PORT: pl-files.c SizeFile
# DIVERGES: returns `(size, errno)`, `errno` 0 for success (upstream: the size, or -1).
"The size of the file `path` in bytes and an `errno` (0 = ok) (pl-files.c)."
function SizeFile(path::String)::Tuple{Int64, Int}
    @static Sys.iswindows() && return _nt_size(path)            # #if O_XOS
    st = statfunc(OsPath(path))
    st isa Int && return (Int64(-1), -st)
    return (st.size, 0)
end

# PORT: pl-files.c access_mode
"The `access(2)` mode of the `ACCESS_*` mode `mode` (pl-files.c)."
function access_mode(mode::Int)::Int
    mode == ACCESS_EXIST && return F_OK
    m = 0
    (mode & ACCESS_READ) != 0 && (m |= R_OK)
    (mode & ACCESS_WRITE) != 0 && (m |= W_OK)
    (mode & ACCESS_EXECUTE) != 0 && (m |= X_OK)
    return m
end

# PORT: pl-files.c AccessFile
"Can `path` be accessed in the `ACCESS_*` mode `mode` (pl-files.c)."
function AccessFile(path::String, mode::Int)::Bool
    @static Sys.iswindows() && return _nt_access(OsPath(path), access_mode(mode)) == 0
    return ccall((:access, LIBC), Cint, (Cstring, Cint), OsPath(path), access_mode(mode)) ==
           0
end

# PORT: pl-files.c AccessDirectory
"Can the directory `path` be accessed in the `ACCESS_*` mode `mode`: `AccessFile` off Windows (pl-files.c)."
function AccessDirectory(path::String, mode::Int)::Bool
    @static Sys.iswindows() && return _nt_access_dir(OsPath(path), access_mode(mode)) == 0
    return AccessFile(path, mode)
end

# PORT: pl-files.c ExistsFile
"Is `path` a regular file (pl-files.c)."
function ExistsFile(path::String)::Bool
    @static Sys.iswindows() && return _nt_exists(path, _XOS_FILE)
    st = statfunc(OsPath(path))
    return !(st isa Int) && isfile(st)
end

# PORT: pl-files.c ExistsDirectory
"Is `path` a directory (pl-files.c)."
function ExistsDirectory(path::String)::Bool
    @static Sys.iswindows() && return _nt_exists(path, _XOS_DIR)
    st = statfunc(OsPath(path))
    return !(st isa Int) && isdir(st)
end

# PORT: pl-files.c ReadLink
# DIVERGES: returns the link text or `nothing` (upstream: `buf` or NULL). A link of `PATH_MAX-1` bytes or
# more is cut as upstream's buffer cuts it.
"The text of the symbolic link `f`, or `nothing` if `f` is not one (pl-files.c)."
function ReadLink(f::String)::Union{Nothing, String}
    @static Sys.iswindows() && return nothing                   # no HAVE_READLINK
    buf = Vector{UInt8}(undef, PATH_MAX)
    n = ccall(
        (:readlink, LIBC), Int, (Cstring, Ptr{UInt8}, Csize_t), f, buf,
        Csize_t(PATH_MAX - 1)
    )
    n > 0 || return nothing
    return String(buf[1:n])
end

# PORT: pl-files.c DeRefLink1
# DIVERGES: returns the new name or `nothing` (upstream: `lbuf` or NULL); no buffer, so no overflow.
"One step of dereferencing the symbolic link `f`: its target, canonical, or `nothing` if `f` is no link (pl-files.c)."
function DeRefLink1(f::String)::Union{Nothing, String}
    l = ReadLink(f)
    l === nothing && return nothing
    startswith(l, '/') && return l                              # absolute path
    q = findlast('/', f)
    dir = q === nothing ? "" : f[1:q]
    return canonicaliseFileName(dir * l)
end

# PORT: pl-files.c DeRefLink
# DIVERGES: `ld` is an argument and the result a `String` or `nothing`; the exception of a too long name
# cannot arise (`canonicaliseFileName` takes no buffer). The atoms `dereference` and `symlink` are symbols with no reference of their
# own (upstream takes them with `PL_new_atom` and unregisters them).
"""
    DeRefLink(ld, link) -> String or nothing

The final destination of the symbolic link `link`, canonical; `nothing` after `permission_error(dereference,
symlink, Link)` when more than 20 links were followed (pl-files.c).
"""
function DeRefLink(ld::PL_local_data{T}, link::String)::Union{Nothing, String} where {T}
    n = 20                                                      # avoid loop!
    while true
        f = DeRefLink1(link)
        f === nothing && break
        old = n                                                 # `&& n-- > 0`
        n -= 1
        link = f                                                # upstream's `f` is its `tmp`, the buffer `link` already names from the second step on: the 21st step is in `link` too
        old > 0 || break
    end
    if n > 0
        return link
    end
    t = PL_new_term_ref(ld)
    _unify_atom_chars(ld, t, link) && PL_error(             # PL_unify_chars(t, PL_ATOM|REP_FN, -1, link)
        ld, "", 0, "too many (>20) levels of symbolic links", ERR_PERMISSION,
        mk_sym(T, :dereference), mk_sym(T, :symlink), t
    )
    return nothing
end

# PORT: pl-files.c SameFile
# DIVERGES: `strcasecmp` is a comparison of ASCII letters (the C locale).
"Do `f1` and `f2` name the same file: equal names (case-folded unless `file_name_case_sensitive`), or one inode (pl-files.c)."
function SameFile(ld::PL_local_data, f1::String, f2::String)::Bool
    if truePrologFlag(ld, PLFLAG_FILE_CASE)
        f1 == f2 && return true
    else
        _ascii_lower(f1) == _ascii_lower(f2) && return true
    end
    @static Sys.iswindows() && return _nt_same_file(f1, f2)     # #ifdef O_XOS
    st1 = statfunc(OsPath(f1))
    st2 = statfunc(OsPath(f2))
    (st1 isa Int || st2 isa Int) && return false
    return st1.inode == st2.inode && st1.device == st2.device
end

# ORIGINAL (LB2b): the case folding of `strcasecmp(3)` in the C locale: ASCII letters only.
_ascii_lower(s::AbstractVector{UInt8})::Vector{UInt8} =
    [(UInt8('A') <= c <= UInt8('Z')) ? c + 0x20 : c for c in s]
_ascii_lower(s::String)::Vector{UInt8} = _ascii_lower(codeunits(s))

# PORT: pl-files.c add_option
# DIVERGES: `ld` is an argument; `val` is the atom and `f` the functor word of `FUNCTOR_access1`; the `PL_unify_term(head, PL_FUNCTOR, f,
# PL_ATOM, val)` is `PL_cons_functor` and `PL_unify`.
"Add the option `f(val)` to the open list `options` (pl-files.c `add_option`): `options` becomes the new tail."
function add_option(ld::PL_local_data{T}, options::term_t, f::word, val::T)::Bool where {T}
    head = PL_new_term_ref(ld)
    if PL_unify_list(ld, options, head, options)
        a = PL_new_term_ref(ld)
        c = PL_new_term_ref(ld)
        PL_put_atom(ld, a, val)
        PL_cons_functor(ld, c, f, a)
        if PL_unify(ld, head, c)
            PL_reset_term_refs(ld, head)
            return true
        end
    end
    return false
end

# PORT: pl-files.c get_file_name
# DIVERGES: the name is a `String` holding the bytes (`REP_FN`, or ISO Latin-1 when `flags` names a `REP_*`,
# as upstream's `chflags`) or `nothing` where upstream
# writes `char *` and returns a Bool. `PL_FILE_SEARCH` (R2 LB4): `system:absolute_file_name/3` is looked up at each call
# where upstream caches it in `GD->procedures.absolute_file_name3` (no extra field in the database); the database is
# `ld.GD`. `OsPath` is the identity on Unix.
"""
    get_file_name(ld, n, flags) -> String or nothing

The file name the term reference `n` holds — an atom, a string or a code or character list —, or `nothing`
after raising `type_error` (unless `PL_FILE_NOERRORS`), `domain_error(file_name, N)` for a name with a
NUL, or `representation_error(max_path_length)` (pl-files.c). With `PL_FILE_SEARCH` the name is
what `absolute_file_name(N, Name, Options)` answers, `Options` the `access(_)` of the flags.
"""
function get_file_name(
    ld::PL_local_data{T}, n::term_t, flags::Int
)::Union{Nothing, String} where {T}
    if (flags & PL_FILE_SEARCH) != 0
        fid = PL_open_foreign_frame(ld)
        fid == 0 && return nothing                              # return false
        gd = _query_gd(ld)
        pred = lookupProcedure(                                 # PL_predicate("absolute_file_name", 3, "system")
            mk_sym(T, :absolute_file_name), 3, MODULE_system(gd)
        )
        av = PL_new_term_refs(ld, 3)
        options = PL_copy_term_ref(ld, av + 2)
        rc = true
        cflags =
            (flags & PL_FILE_NOERRORS) != 0 ? PL_Q_CATCH_EXCEPTION : PL_Q_PASS_EXCEPTION
        PL_put_term(ld, av, n)

        f = _err_functor(ld, :access, 1)                        # FUNCTOR_access1
        if rc && (flags & PL_FILE_EXIST) != 0
            rc = add_option(ld, options, f, mk_sym(T, :exist))
        end
        if rc && (flags & PL_FILE_READ) != 0
            rc = add_option(ld, options, f, mk_sym(T, :read))
        end
        if rc && (flags & PL_FILE_WRITE) != 0
            rc = add_option(ld, options, f, mk_sym(T, :write))
        end
        if rc && (flags & PL_FILE_EXECUTE) != 0
            rc = add_option(ld, options, f, mk_sym(T, :execute))
        end

        rc && (rc = PL_unify_nil(ld, options))
        rc && (rc = PL_call_predicate(gd, ld, nothing, cflags, pred, av))
        found = nothing
        if rc                                                   # PL_get_nchars(av+1, &len, namep, CVT_ATOMIC|BUF_STACK|REP_FN)
            nchars = PL_get_nchars(ld, av + 1, UInt32(CVT_ATOMIC | REP_FN))
            if nchars === nothing
                rc = false
            else
                found = String(copy(nchars[2]))
            end
        end
        if rc && 0x00 in codeunits(found::String)               # strlen(*namep) != len: goto code0
            (flags & PL_FILE_NOERRORS) != 0 && return nothing   # SYNC: 10.1.21
            PL_error(
                ld, ERR_REPRESENTATION_CULPRIT, mk_sym(T, :nul_terminated_string), av + 1
            )
            return nothing
        end

        PL_discard_foreign_frame(ld, fid)
        return rc ? found : nothing
    end
    chflags = CVT_ATOM | CVT_STRING | CVT_LIST                  # CVT_FILENAME
    (flags & (REP_UTF8 | REP_MB)) == 0 && (chflags |= REP_FN)
    (flags & PL_FILE_NOERRORS) == 0 && (chflags |= CVT_EXCEPTION)
    nchars = PL_get_nchars(ld, n, UInt32(chflags))              # PL_get_nchars(n, &len, &name, …)
    nchars === nothing && return nothing
    name = String(copy(nchars[2]))
    if 0x00 in codeunits(name)                                  # strlen(name) != len
        (flags & PL_FILE_NOERRORS) != 0 && return nothing       # SYNC: 10.1.21
        PL_error(ld, ERR_REPRESENTATION_CULPRIT, mk_sym(T, :nul_terminated_string), n)
        return nothing
    end
    if ncodeunits(name) >= PATH_MAX
        PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_length))
        return nothing
    end
    if truePrologFlag(ld, PLFLAG_FILEVARS)
        name = expandVars(ld, name)
        name === nothing && return nothing
    end
    if (flags & PL_FILE_NOERRORS) == 0
        op = nothing
        if (flags & (PL_FILE_READ | PL_FILE_WRITE | PL_FILE_EXECUTE | PL_FILE_EXIST)) !=
           0 &&
            !AccessFile(name, ACCESS_EXIST)
            PL_error(ld, ERR_EXISTENCE, mk_sym(T, :file), n)
            return nothing
        end
        (flags & PL_FILE_READ) != 0 && !AccessFile(name, ACCESS_READ) && (op = :read)
        op === nothing && (flags & PL_FILE_WRITE) != 0 && !AccessFile(name, ACCESS_WRITE) &&
            (op = :write)
        op === nothing && (flags & PL_FILE_EXECUTE) != 0 &&
            !AccessFile(name, ACCESS_EXECUTE) && (op = :execute)
        if op !== nothing
            PL_error(ld, "", 0, "", ERR_PERMISSION, mk_sym(T, op), mk_sym(T, :file), n)
            return nothing
        end
    end
    if (flags & PL_FILE_ABSOLUTE) != 0
        name = AbsoluteFile(ld, name)
        name === nothing && return nothing
    end
    return name
end

# PORT: pl-files.c PL_get_file_name
# DIVERGES: returns the name, or `nothing` (see `get_file_name`); `PL_FILE_OSPATH` applies `OsPath`, the
# identity on Unix.
"The file name the term reference `n` holds, or `nothing` after raising an error (pl-files.c)."
function PL_get_file_name(ld::PL_local_data{T}, n::term_t, flags::Int) where {T}
    name = get_file_name(ld, n, flags)
    name === nothing && return nothing
    (flags & PL_FILE_OSPATH) != 0 && (name = OsPath(name))
    return name
end

# PORT: pl-files.c PL_get_file_nameW
# DIVERGES: returns the name as a NUL-terminated `Vector{Cwchar_t}` (upstream writes the `wchar_t *` of a `BUF_STACK` buffer through
# `namep` and returns a Bool), or `nothing` after raising an error (see `get_file_name`). As upstream: `REP_UTF8` makes
# `get_file_name` read the name as ISO Latin-1 (a wider character is `representation_error(encoding)`), and those bytes are
# then read as UTF-8, a byte that starts no sequence being the character itself.
"The file name the term reference `n` holds as wide characters, the last one 0, or `nothing` after raising an error (pl-files.c)."
function PL_get_file_nameW(
    ld::PL_local_data{T}, n::term_t, flags::Int
)::Union{Nothing, Vector{Cwchar_t}} where {T}
    name = get_file_name(ld, n, flags | Int(REP_UTF8))  # so the name is read as ISO Latin-1
    name === nothing && return nothing
    (flags & PL_FILE_OSPATH) != 0 && (name = OsPath(name))
    bytes = codeunits(name)
    b = Cwchar_t[]                                      # b = findBuffer(BUF_STACK)
    i = 1
    while i <= length(bytes)                            # for(s = name; *s; )
        _, i, chr = _PL__utf8_code_point(bytes, i, 0)   # PL_utf8_code_point(&s, NULL, &chr)
        push!(b, Cwchar_t(chr))                         # addWcharBuffer(b, chr)
    end
    push!(b, Cwchar_t(0))                               # addWcharBuffer(b, 0)
    return b
end

# PORT: pl-files.c RemoveFile
# DIVERGES: returns 0 on success and else the `errno` of the failure (upstream: a Bool, `errno` read by
# the caller); `remove(3)` is `ccall`ed, as upstream's HAVE_REMOVE branch (it deletes an empty directory
# too).
"Remove the file `path` from the file system: 0, or the `errno` of the failure (pl-files.c)."
function RemoveFile(path::String)::Int
    @static Sys.iswindows() && return _nt_remove(path)
    rc = ccall((:remove, LIBC), Cint, (Cstring,), path)
    return rc == 0 ? 0 : Int(Base.Libc.errno())
end

# PORT: pl-files.c RenameFile
# DIVERGES: returns 0 on success and else the `errno` of the failure (upstream: a Bool); `rename(2)` is `ccall`ed,
# as upstream's HAVE_RENAME branch.
"Rename the file `old` to `new`: 0, or the `errno` of the failure (pl-files.c)."
function RenameFile(old::String, new::String)::Int
    @static Sys.iswindows() && return _nt_rename(OsPath(old), OsPath(new))
    rc = ccall((:rename, LIBC), Cint, (Cstring, Cstring), OsPath(old), OsPath(new))
    return rc == 0 ? 0 : Int(Base.Libc.errno())
end

# ORIGINAL (LB2b): `umask(2)`, which sets the mask and returns the old one.
_umask(mask::Integer)::Cuint = ccall((:umask, LIBC), Cuint, (Cuint,), mask % Cuint)

# PORT: pl-files.c MarkExecutable
# DIVERGES: `ld` is an argument; the `errno` of the failed call is read here and handed to `PL_error`.
"""
    MarkExecutable(ld, name) -> Bool

Set the execute bits of the file `name` that the process mask allows; `false` after raising the error of a
failed `stat(2)` or `chmod(2)` (pl-files.c).
"""
function MarkExecutable(ld::PL_local_data{T}, name::String)::Bool where {T}
    @static Sys.iswindows() && return true                      # && !defined(__WINDOWS__)
    um = _umask(0o777)
    _umask(um)
    st = statfunc(name)
    if st isa Int
        file = PL_new_term_ref(ld)
        PL_put_atom_chars(ld, file, codeunits(name))        # the atom of the bytes, as upstream
        return PL_error(
            ld, "", 0, MSG_ERRNO, ERR_FILE_OPERATION, mk_sym(T, :stat), mk_sym(T, :file),
            file,
            -st
        )
    end
    mode = st.mode
    (mode & 0o111) == (~um & 0o111) && return true
    mode |= 0o111 & ~um
    if ccall((:chmod, LIBC), Cint, (Cstring, Cuint), name, mode % Cuint) == -1
        errno = Int(Base.Libc.errno())
        file = PL_new_term_ref(ld)
        PL_put_atom_chars(ld, file, codeunits(name))        # the atom of the bytes, as upstream
        return PL_error(
            ld, "", 0, MSG_ERRNO, ERR_FILE_OPERATION, mk_sym(T, :chmod), mk_sym(T, :file),
            file,
            errno
        )
    end
    return true
end

# PORT: pl-file.c call_iri_hook
# DIVERGES: (1) the database and the local data are arguments; `GD->procedures.iri_hook4` is a field that is not in the struct: the
# procedure `'$iri':iri_hook/4` is looked up on each call (`PL_predicate("iri_hook", 4, "$iri")` is `lookupProcedure` in `lookupModule`'s
# module, as `propagateAutoload` does). (2) `va_list` is the integer `md` (the `ACCESS_*` mode of `IRI_ACCESS`; unused by the other
# operations) and, for `IRI_OPEN`, the mode atom `mode` (`[]` for the other operations) and the reference `options` (0: `[]`); the answer is the value, or `nothing` where
# upstream answers false: a `Float64` (`IRI_TIME`), an `Int` (`IRI_SIZE`), a `Bool` (`IRI_ACCESS`), an `IOSTREAM` (`IRI_OPEN`, locked by
# `PL_get_stream`). (3) Where the process end of `sysError` returns the answer is `nothing`.
# (4) `PL_unify_term(argv+2, PL_FUNCTOR, FUNCTOR_access1, PL_ATOM, mode)` is `PL_unify_functor` and `PL_unify_atom` of the argument.
"The answer of `'\$iri':iri_hook(Scheme, IRI, Action, Answer)` for the operation `op` on the four references `argv`…, or `nothing` (pl-file.c)."
function call_iri_hook(
    gd::PL_global_data{T}, ld::PL_local_data{T}, argv::term_t, op::Int, md::Int,
    mode::T, options::term_t
)::Union{Nothing, Float64, Int, Bool, IOSTREAM} where {T}
    pred = lookupProcedure(
        mk_sym(T, :iri_hook), 4, lookupModule(gd, mk_sym(T, Symbol("\$iri")))
    )
    if hasClausesDefinition(gd, pred.definition) === nothing
        sysError(gd, ld, "IRI scheme handler not yet installed")
        return nothing                                                  # return false
    end

    if op == IRI_OPEN
        if options == 0
            options = PL_new_term_ref(ld)
            PL_put_nil(ld, options)
        end
        open2 = PL_new_term_ref(ld)
        args = PL_new_term_refs(ld, 2)
        (
            PL_put_atom(ld, args, mode) && PL_put_term(ld, args + 1, options) &&
            PL_cons_functor(ld, open2, _err_functor(ld, :open, 2), args, args + 1) &&
            PL_unify(ld, argv + 2, open2)
        ) || return nothing
    elseif op == IRI_ACCESS
        access = if md == ACCESS_WRITE
            :write
        elseif md == ACCESS_READ
            :read
        elseif md == ACCESS_EXECUTE
            :execute
        elseif md == ACCESS_EXIST
            :exist
        elseif md == ACCESS_FILE
            :file
        elseif md == ACCESS_DIRECTORY
            :directory
        else
            error("call_iri_hook: unknown access mode $md")             # assert(0); return false
        end
        arg = PL_new_term_ref(ld)
        (
            PL_unify_functor(ld, argv + 2, mk_sym(T, :access), 1) &&
            _PL_get_arg(ld, 1, argv + 2, arg) && PL_unify_atom(ld, arg, mk_sym(T, access))
        ) || return nothing
    elseif op == IRI_TIME
        PL_put_atom(ld, argv + 2, mk_sym(T, :time)) || return nothing
    elseif op == IRI_SIZE
        PL_put_atom(ld, argv + 2, mk_sym(T, :size)) || return nothing
    else
        error("call_iri_hook: unknown operation $op")                  # assert(0); return false
    end

    PL_call_predicate(gd, ld, nothing, PL_Q_PASS_EXCEPTION, pred, argv) || return nothing
    if op == IRI_OPEN
        return PL_get_stream(ld, argv + 3, SIO_INPUT | SIO_OUTPUT)
    elseif op == IRI_ACCESS
        return PL_get_bool_ex(ld, argv + 3)
    elseif op == IRI_TIME
        return PL_get_float_ex(ld, argv + 3)
    else
        return PL_get_int64_ex(ld, argv + 3)
    end
end

# PORT: pl-file.c iri_hook_va
# DIVERGES: as `call_iri_hook` (`va_list` is `md`, `mode` and `options`). `PL_put_atom_nchars(argv+0, escheme-url, url)` is `PL_put_atom` of the text before the
# first `:` (the scheme: `file_name_is_iri` has checked it is lower-case ASCII letters); `PL_unify_chars(argv+1, PL_STRING|REP_FN, -1, url)`
# decodes the name's bytes as `REP_FN` names them.
"The answer of the hook of the IRI `url` (scheme, string and action as `'\$iri':iri_hook/4` takes them) for the operation `op`, or `nothing` (pl-file.c)."
function iri_hook_va(
    ld::PL_local_data{T}, url::String, op::Int, md::Int, mode::T, options::term_t
)::Union{Nothing, Float64, Int, Bool, IOSTREAM} where {T}
    gd = ld.GD::PL_global_data{T}
    colon = findfirst(==(UInt8(':')), codeunits(url))::Int         # escheme = strchr(url, ':')
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return nothing
    rc::Union{Nothing, Float64, Int, Bool, IOSTREAM} = nothing
    try
        argv = PL_new_term_refs(ld, 4)
        if argv != 0 &&
            PL_put_atom(
                ld, argv, mk_sym(T, _sym_of_text(String(codeunits(url)[1:(colon - 1)])))
            ) &&
            PL_unify_chars(ld, argv + 1, PL_STRING | Int(REP_FN), -1, codeunits(url))
            rc = call_iri_hook(gd, ld, argv, op, md, mode, options)
        end
    finally
        PL_close_foreign_frame(ld, fid)                            # (upstream's sysError ends the process)
    end
    return rc
end

# PORT: pl-file.c iri_hook
# DIVERGES: as `iri_hook_va`: `md` is the `ACCESS_*` mode of `IRI_ACCESS` (0 for the others), `mode` and `options` those of `IRI_OPEN`; the
# answer is the value or `nothing`.
"Call the Prolog hook `'\$iri':iri_hook/4` of the IRI `url` for `op` (an `IRI_*`): its answer, or `nothing` (pl-file.c)."
iri_hook(
    ld::PL_local_data{T}, url::String, op::Int, md::Int=0, mode::T=mk_nil(T),
    options::term_t=term_t(0)
) where {T} = iri_hook_va(ld, url, op, md, mode, options)

# The engine's form of `Sopen_iri_or_file` (src/os/pl-stream.jl holds the other and the port's notes): that file loads before `PL_local_data`.
function Sopen_iri_or_file(
    ld::PL_local_data{T}, path::String, how::String
)::Tuple{Union{Nothing, IOSTREAM}, Int} where {T}
    return Sopen_iri_or_file(
        path, how,
        (p::String, mname::Symbol) ->
            iri_hook(ld, p, IRI_OPEN, 0, mk_sym(T, mname))::Union{Nothing, IOSTREAM}
    )
end

# ORIGINAL (LB2b): `sym_key` equality of an atom with the atom named `name`, for `PL_get_atom`'s result.
_is_atom_named(a, ::Type{T}, name::Symbol) where {T} =
    sym_key(a) == sym_key(mk_sym(T, name))

# ORIGINAL (LB2b): unify the term `t` with the atom whose text is `s` (`PL_unify_chars(t, PL_ATOM|REP_FN, -1, s)`).
_unify_atom_chars(ld::PL_local_data{T}, t::term_t, s::String) where {T} =
    PL_unify_chars(ld, t, PL_ATOM | Int(REP_FN), -1, codeunits(s))

# PORT: pl-files.c time_file as pl_time_file2_va
# (PRED_IMPL("time_file", 2, time_file, 0))
"`time_file(+File, -Time)`: the modification time of the file as a float; `existence_error` etc. by `errno` (pl-files.c)."
function pl_time_file2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    fn = PL_get_file_name(ld, A1, 0)
    fn === nothing && return FFALSE
    if file_name_is_iri(fn) != 0
        t = iri_hook(ld, fn, IRI_TIME)
        t === nothing && return FFALSE
        return PL_unify_float(ld, A2, t::Float64) ? FTRUE : FFALSE
    end
    time, errno = LastModifiedFile(fn)
    errno == 0 && return PL_unify_float(ld, A2, time) ? FTRUE : FFALSE
    rc = PL_error(
        ld, "", 0, "", ERR_FILE_OPERATION, mk_sym(T, :time), mk_sym(T, :file), A1, errno
    )
    return rc ? FTRUE : FFALSE
end

# PORT: pl-files.c size_file as pl_size_file2_va
# (PRED_IMPL("size_file", 2, size_file, 0))
"`size_file(+File, -Size)`: the size of the file in bytes (pl-files.c)."
function pl_size_file2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    n = PL_get_file_name(ld, A1, 0)
    n === nothing && return FFALSE
    if file_name_is_iri(n) != 0
        sz = iri_hook(ld, n, IRI_SIZE)
        sz === nothing && return FFALSE
        return PL_unify_int64(ld, A2, sz::Int) ? FTRUE : FFALSE
    end
    size, errno = SizeFile(n)
    if size < 0
        rc = PL_error(
            ld, "size_file", 2, MSG_ERRNO, ERR_FILE_OPERATION, mk_sym(T, :size),
            mk_sym(T, :file), A1,
            errno
        )
        return rc ? FTRUE : FFALSE
    end
    return PL_unify_int64(ld, A2, Int(size)) ? FTRUE : FFALSE
end

# PORT: pl-files.c access_file as pl_access_file2_va
# (PRED_IMPL("access_file", 2, access_file, 0))
"`access_file(+File, +Mode)`: the file can be accessed in `Mode` (pl-files.c)."
function pl_access_file2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    name, mode = PL__t0, PL__t0 + 1
    m = PL_get_atom(ld, mode)
    if m === nothing
        PL_error(ld, "access_file", 2, "", ERR_TYPE, mk_sym(T, :atom), mode)
        return FFALSE
    end
    n = PL_get_file_name(ld, name, 0)
    n === nothing && return FFALSE
    _is_atom_named(m, T, :none) && return FTRUE
    md = if _is_atom_named(m, T, :write) || _is_atom_named(m, T, :append)
        ACCESS_WRITE
    elseif _is_atom_named(m, T, :read)
        ACCESS_READ
    elseif _is_atom_named(m, T, :execute) || _is_atom_named(m, T, :search)
        ACCESS_EXECUTE
    elseif _is_atom_named(m, T, :exist)
        ACCESS_EXIST
    else
        PL_error(ld, "access_file", 2, "", ERR_DOMAIN, mk_sym(T, :io_mode), mode)
        return FFALSE
    end
    if file_name_is_iri(n) != 0
        rc = iri_hook(ld, n, IRI_ACCESS, md)
        rc === nothing && return FFALSE
        return rc::Bool ? FTRUE : FFALSE
    end
    AccessFile(n, md) && return FTRUE
    if md == ACCESS_WRITE && !AccessFile(n, ACCESS_EXIST)
        dir = DirName(n)
        if dir === nothing
            PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_length))
            return FFALSE
        end
        if !isempty(dir)
            ExistsDirectory(dir) || return FFALSE
        end
        AccessDirectory(isempty(dir) ? "." : dir, md) && return FTRUE
    end
    return FFALSE
end

# PORT: pl-files.c read_link as pl_read_link3_va
# (PRED_IMPL("read_link", 3, read_link, 0))
"`read_link(+File, -Link, -Target)`: the text of the symbolic link and its final destination (pl-files.c)."
function pl_read_link3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    file, link, to = PL__t0, PL__t0 + 1, PL__t0 + 2
    n = PL_get_file_name(ld, file, 0)
    n === nothing && return FFALSE
    l = ReadLink(n)
    l === nothing && return FFALSE
    _unify_atom_chars(ld, link, l) || return FFALSE
    t = DeRefLink(ld, n)
    t === nothing && return FFALSE
    return _unify_atom_chars(ld, to, t) ? FTRUE : FFALSE
end

# PORT: pl-files.c exists_file as pl_exists_file1_va
# (PRED_IMPL("exists_file", 1, exists_file, 0))
"`exists_file(+File)`: the file exists and is a regular file (pl-files.c)."
function pl_exists_file1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    n = PL_get_file_name(ld, PL__t0, 0)
    n === nothing && return FFALSE
    if file_name_is_iri(n) != 0
        rc = iri_hook(ld, n, IRI_ACCESS, ACCESS_FILE)
        rc === nothing && return FFALSE
        return rc::Bool ? FTRUE : FFALSE
    end
    return ExistsFile(n) ? FTRUE : FFALSE
end

# PORT: pl-files.c exists_directory as pl_exists_directory1_va
# (PRED_IMPL("exists_directory", 1, exists_directory, 0))
"`exists_directory(+Dir)`: the directory exists (pl-files.c)."
function pl_exists_directory1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    n = PL_get_file_name(ld, PL__t0, 0)
    n === nothing && return FFALSE
    if file_name_is_iri(n) != 0
        rc = iri_hook(ld, n, IRI_ACCESS, ACCESS_DIRECTORY)
        rc === nothing && return FFALSE
        return rc::Bool ? FTRUE : FFALSE
    end
    return ExistsDirectory(n) ? FTRUE : FFALSE
end

# PORT: pl-files.c is_absolute_file_name as pl_is_absolute_file_name1_va
# (PRED_IMPL("is_absolute_file_name", 1, is_absolute_file_name, 0))
"`is_absolute_file_name(+File)`: the name is absolute or an IRI (pl-files.c)."
function pl_is_absolute_file_name1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    n = PL_get_file_name(ld, PL__t0, 0)
    n === nothing && return FFALSE
    return (IsAbsolutePath(n) || file_name_is_iri(n) != 0) ? FTRUE : FFALSE
end

# PORT: pl-files.c same_file as pl_same_file2_va
# (PRED_IMPL("same_file", 2, same_file, 0))
"`same_file(+File1, +File2)`: the two names denote the same file (pl-files.c)."
function pl_same_file2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    n1 = PL_get_file_name(ld, PL__t0, 0)
    n1 === nothing && return FFALSE
    n2 = PL_get_file_name(ld, PL__t0 + 1, 0)
    n2 === nothing && return FFALSE
    return SameFile(ld, n1, n2) ? FTRUE : FFALSE
end

# PORT: pl-files.c file_base_name as pl_file_base_name2_va
# (PRED_IMPL("file_base_name", 2, file_base_name, 0))
"`file_base_name(+Path, -Base)`: the last component of the path (pl-files.c)."
function pl_file_base_name2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    bytes = PL_get_chars(ld, PL__t0, UInt32(CVT_ALL | REP_FN | CVT_EXCEPTION))
    bytes === nothing && return FFALSE
    b = BaseName(String(copy(bytes)))
    if b === nothing
        PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_length))
        return FFALSE
    end
    return _unify_atom_chars(ld, PL__t0 + 1, b) ? FTRUE : FFALSE
end

# PORT: pl-files.c file_directory_name as pl_file_directory_name2_va
# (PRED_IMPL("file_directory_name", 2, file_directory_name, 0))
"`file_directory_name(+Path, -Dir)`: the directory part of the path (pl-files.c)."
function pl_file_directory_name2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    bytes = PL_get_chars(ld, PL__t0, UInt32(CVT_ALL | REP_FN | CVT_EXCEPTION))
    bytes === nothing && return FFALSE
    d = DirName(String(copy(bytes)))
    if d === nothing
        PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_length))
        return FFALSE
    end
    return _unify_atom_chars(ld, PL__t0 + 1, d) ? FTRUE : FFALSE
end

# PORT: pl-files.c delete_file as pl_delete_file1_va
# (PRED_IMPL("delete_file", 1, delete_file, 0))
"""
`delete_file(+File)`: remove the file; `existence_error(file, File)` when it cannot be (`permission_error`
for an access error; the context holds `strerror(errno)`) (pl-files.c). A temporary name `tmp_file/2` made is deleted
through the registry first (`DeleteTemporaryFile`).
"""
function pl_delete_file1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    aname = PL_get_atom(ld, A1)                                     # PL_get_atom(A1, &aname)
    aname !== nothing && kind(aname) === SYM && !is_reserved_symbol(aname) &&
        !is_blob(aname) &&
        DeleteTemporaryFile(_query_gd(ld), sym_text(aname)) && return FTRUE
    n = PL_get_file_name(ld, A1, 0)
    n === nothing && return FFALSE
    errno = RemoveFile(n)
    errno == 0 && return FTRUE
    rc = PL_error(
        ld, "", 0, MSG_ERRNO, ERR_FILE_OPERATION, mk_sym(T, :delete), mk_sym(T, :file), A1,
        errno
    )
    return rc ? FTRUE : FFALSE
end

# PORT: pl-files.c tmp_file as pl_tmp_file2_va
# (PRED_IMPL("tmp_file", 2, tmp_file, 0))
# DIVERGES: the base is read as ISO Latin-1, as upstream (a wider character is `representation_error(encoding)`), but the
# name is built of the same characters as a Julia `String`, not of the Latin-1 bytes: a lone byte from 0x80 is no character
# of a UTF-8 locale for `ansi_mbrtowc`, so the atom could not be made. The file on disk has the UTF-8 bytes of the name.
# DIVERGES: the failure's errno comes from `TemporaryFile`.
"`tmp_file(+Base, -Name)`: a new temporary file name `<tmp_dir>/swipl_<Base>_<pid>_<n>`, registered for removal at halt (pl-files.c)."
function pl_tmp_file2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    base, name = PL__t0, PL__t0 + 1
    n = PL_get_chars(ld, base, UInt32(CVT_ALL | CVT_EXCEPTION))
    n === nothing && return FFALSE
    r = TemporaryFile(ld, String(map(Char, n)), "", false)
    r isa Int || return _unify_atom_chars(ld, name, r[1]) ? FTRUE : FFALSE
    rc = PL_error(
        ld, "", 0, MSG_ERRNO, ERR_FILE_OPERATION, mk_sym(T, :create),
        mk_sym(T, :temporary_file), base, r
    )
    return rc ? FTRUE : FFALSE
end

# PORT: pl-files.c tmp_directory as pl_tmp_directory2_va
# SYNC: 10.1.21
# (PRED_IMPL("tmp_directory", 2, tmp_directory, 0))
# DIVERGES: as `pl_tmp_file2_va`; the failure's errno comes from `TemporaryDirectory`.
"`tmp_directory(+Base, -Dir)`: create a directory `<tmp_dir>/swipl_<Base>_<pid>_<n>` of the current user, registered for removal at halt (pl-files.c)."
function pl_tmp_directory2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    n = PL_get_chars(ld, A1, UInt32(CVT_ALL | CVT_EXCEPTION))
    n === nothing && return FFALSE
    dn = TemporaryDirectory(ld, String(map(Char, n)))
    dn isa Int || return _unify_atom_chars(ld, A2, dn) ? FTRUE : FFALSE
    rc = PL_error(
        ld, "", 0, MSG_ERRNO, ERR_FILE_OPERATION, mk_sym(T, :create),
        mk_sym(T, :temporary_directory), A1, dn
    )
    return rc ? FTRUE : FFALSE
end

# PORT: pl-files.c tmp_file_stream as pl_tmp_file_stream4_va
# (PRED_IMPL("$tmp_file_stream", 4, tmp_file_stream, 0))
# DIVERGES: the extension is read as ISO Latin-1 and used as `tmp_file/2` uses its base (see there). Where `Sfdopen` fails upstream passes the NULL stream on (`Ssetenc(NULL, ..)`); here the file is closed and
# `ERR_FILE_OPERATION` is raised with the errno of the failure.
"`'\$tmp_file_stream'(+Ext, +Encoding, -File, -Stream)`: create a temporary file `<tmp_dir>/swipl_<pid>_<n>.<Ext>` and open it for writing (pl-files.c)."
function pl_tmp_file_stream4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    bytes = PL_get_chars(ld, A1, UInt32(CVT_ATOM | CVT_STRING | CVT_EXCEPTION))     # PL_get_chars(A1, &ext, ..)
    bytes === nothing && return FFALSE
    ext = String(map(Char, bytes))
    encoding = PL_get_atom_ex(ld, A2)
    encoding === nothing && return FFALSE
    enc = PL_atom_to_encoding(encoding)
    mode = "w"
    if enc == ENC_UNKNOWN
        if _is_atom_named(encoding, T, :binary)
            enc = ENC_OCTET
            mode = "wb"
        else
            PL_error(ld, "", 0, "", ERR_DOMAIN, mk_sym(T, :encoding), A2)
            return FFALSE
        end
    end

    r = TemporaryFile(ld, "", ext, true)
    if r isa Int
        rc = PL_error(
            ld, "", 0, MSG_ERRNO, ERR_FILE_OPERATION, mk_sym(T, :create),
            mk_sym(T, :temporary_file), A1, r
        )
        return rc ? FTRUE : FFALSE
    end
    fn, file = r
    file = file::Base.Filesystem.File
    if !_unify_atom_chars(ld, A3, fn)
        close(file)                                                 # close(fd)
        PL_error(ld, "", 0, "", ERR_UNINSTANTIATION, 3, A3)
        return FFALSE
    end
    s, errno = Sfdopen(Int(Base.cconvert(Cint, file.handle)), mode)    # the RawFD's descriptor number
    if s === nothing
        close(file)
        rc = PL_error(
            ld, "", 0, MSG_ERRNO, ERR_FILE_OPERATION, mk_sym(T, :create),
            mk_sym(T, :temporary_file), A1, errno
        )
        return rc ? FTRUE : FFALSE
    end
    (s.flags & SIO_TEXT) != 0 && (s.unicode_atoms = ld.unicode_atoms)
    Ssetenc(s, enc)
    return PL_unify_stream(ld, A4, s) ? FTRUE : FFALSE
end

# ORIGINAL (LB2b): `rmdir(2)`.
function _rmdir(path::String)::Int
    @static Sys.iswindows() && return _nt_rmdir(path)
    return ccall((:rmdir, LIBC), Cint, (Cstring,), path) == 0 ? 0 : Int(Base.Libc.errno())
end

# ORIGINAL (LB2b): `mkdir(2)`.
function _mkdir(path::String, mode::Integer)::Int
    @static Sys.iswindows() && return _nt_mkdir(path, mode)
    ccall((:mkdir, LIBC), Cint, (Cstring, Cuint), path, mode % Cuint) == 0 && return 0
    return Int(Base.Libc.errno())
end

# PORT: pl-files.c delete_directory as pl_delete_directory1_va
# SYNC: 10.1.21
# (PRED_IMPL("delete_directory", 1, delete_directory, 0))
"`delete_directory(+Dir)`: remove an empty directory (pl-files.c)."
function pl_delete_directory1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    n = PL_get_file_name(ld, A1, 0)
    n === nothing && return FFALSE
    errno = _rmdir(n)
    if errno == 0
        aname = PL_get_atom(ld, A1)                                 # PL_get_atom(A1, &aname)
        aname !== nothing && kind(aname) === SYM && !is_reserved_symbol(aname) &&
            !is_blob(aname) &&
            ForgetTemporaryDirectory(_query_gd(ld), sym_text(aname))
        return FTRUE
    end
    rc = PL_error(
        ld, "", 0, MSG_ERRNO, ERR_FILE_OPERATION, mk_sym(T, :delete), mk_sym(T, :directory),
        A1,
        errno
    )
    return rc ? FTRUE : FFALSE
end

# PORT: pl-files.c make_directory as pl_make_directory1_va
# (PRED_IMPL("make_directory", 1, make_directory, 0))
"The directory-creating predicate of `mkdir(2)`, mode 0777 (pl-files.c)."
function pl_make_directory1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    n = PL_get_file_name(ld, A1, 0)
    n === nothing && return FFALSE
    errno = _mkdir(n, 0o777)
    errno == 0 && return FTRUE
    rc = PL_error(
        ld, "", 0, MSG_ERRNO, ERR_FILE_OPERATION, mk_sym(T, :create), mk_sym(T, :directory),
        A1,
        errno
    )
    return rc ? FTRUE : FFALSE
end

# PORT: pl-files.c rename_file as pl_rename_file2_va
# (PRED_IMPL("rename_file", 2, rename_file, 0))
"`rename_file(+Old, +New)`: rename a file; with `file_errors` `fail` a failure just fails (pl-files.c)."
function pl_rename_file2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    old, new = PL__t0, PL__t0 + 1
    o = PL_get_file_name(ld, old, 0)
    o === nothing && return FFALSE
    n = PL_get_file_name(ld, new, 0)
    n === nothing && return FFALSE
    if SameFile(ld, o, n)
        if truePrologFlag(ld, PLFLAG_FILEERRORS)
            PL_error(
                ld, "rename_file", 2, "same file", ERR_PERMISSION, mk_sym(T, :rename),
                mk_sym(T, :file), old
            )
        end
        return FFALSE
    end
    errno = RenameFile(o, n)
    errno == 0 && return FTRUE
    if truePrologFlag(ld, PLFLAG_FILEERRORS)
        rc = PL_error(
            ld, "rename_file", 2, MSG_ERRNO, ERR_FILE_OPERATION, mk_sym(T, :rename),
            mk_sym(T, :file), old, errno
        )
        return rc ? FTRUE : FFALSE
    end
    return FFALSE
end

# PORT: pl-files.c absolute_file_name as pl_absolute_file_name2_va
# (PRED_IMPL("$absolute_file_name", 2, absolute_file_name, 0))
"`'\$absolute_file_name'(+Name, -Abs)`: the canonical absolute name (pl-files.c)."
function pl_absolute_file_name2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    n = PL_get_file_name(ld, PL__t0, 0)
    n === nothing && return FFALSE
    n = AbsoluteFile(ld, n)
    n === nothing && return FFALSE
    return _unify_atom_chars(ld, PL__t0 + 1, n) ? FTRUE : FFALSE
end

# PORT: pl-files.c cwd as pl_cwd1_va
# (PRED_IMPL("$cwd", 1, cwd, 0))
"`'\$cwd'(-Dir)`: the working directory, ending in `/` (pl-files.c)."
function pl_cwd1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    wd = PL_cwd(ld)
    wd === nothing && return FFALSE
    return _unify_atom_chars(ld, PL__t0, wd) ? FTRUE : FFALSE
end

# PORT: pl-files.c chdir as pl_chdir1_va
# (PRED_IMPL("$chdir", 1, chdir, 0))
# DIVERGES: when `ChDir` could not make the name absolute (-1) its error is the one raised and the predicate
# fails; upstream raises `ERR_FILE_OPERATION` over the stale `errno`.
"`'\$chdir'(+Dir)`: change the working directory (pl-files.c)."
function pl_chdir1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    n = PL_get_file_name(ld, A1, 0)
    n === nothing && return FFALSE
    errno = ChDir(ld, n)
    errno == 0 && return FTRUE
    if errno > 0 && truePrologFlag(ld, PLFLAG_FILEERRORS)
        rc = PL_error(
            ld, "", 0, "", ERR_FILE_OPERATION, mk_sym(T, :chdir), mk_sym(T, :directory), A1,
            errno
        )
        return rc ? FTRUE : FFALSE
    end
    return FFALSE
end

# ORIGINAL (LB2b): the byte at the 0-based index `i` of the `n` bytes of a file name, 0 beyond the end (C reads the NUL at `name + strlen(name)`).
_fname_at(b::Base.CodeUnits{UInt8, String}, n::Int, i::Int)::UInt8 = i < n ? b[i + 1] : 0x00

# PORT: pl-files.c has_extension
"Does the file name `name` end in the extension `ext` (a leading `.` of `ext` already removed) (pl-files.c)."
function has_extension(ld::PL_local_data, name::String, ext::String)::Bool
    isempty(ext) && return true
    b = codeunits(name)
    n = length(b)
    s = n
    while _fname_at(b, n, s) != UInt8('.') && _fname_at(b, n, s) != UInt8('/') && s > 0
        s -= 1
    end
    if _fname_at(b, n, s) == UInt8('.') && s > 0 && _fname_at(b, n, s - 1) != UInt8('/')
        e = codeunits(ext)
        e = (!isempty(e) && e[1] == UInt8('.')) ? e[2:end] : e
        rest = b[(s + 2):n]
        truePrologFlag(ld, PLFLAG_FILE_CASE) && return rest == e
        return _ascii_lower(rest) == _ascii_lower(e)
    end
    return false
end

# PORT: pl-files.c name_too_long
"Raise `representation_error(max_path_length)`; false, as `PL_error` returns (pl-files.c `name_too_long`)."
function name_too_long(ld::PL_local_data{T})::Bool where {T}
    return PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_length))
end

# PORT: pl-files.c file_name_extension as pl_file_name_extension3_va
# (PRED_IMPL("file_name_extension", 3, file_name_extension, 0))
# DIVERGES: the C `char *` scans are 0-based byte offsets into the name's UTF-8 bytes.
"`file_name_extension(?Base, ?Ext, ?Full)`: split or join a file name and its extension (pl-files.c)."
function pl_file_name_extension3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    base, ext, full = PL__t0, PL__t0 + 1, PL__t0 + 2
    if !PL_is_variable(ld, full)
        fb = PL_get_chars(ld, full, UInt32(CVT_ALL | CVT_EXCEPTION | REP_FN))
        if fb !== nothing
            f = codeunits(String(copy(fb)))
            n = length(f)
            s = n                                       # ?base, ?ext, +full
            while _fname_at(f, n, s) != UInt8('.') && _fname_at(f, n, s) != UInt8('/') &&
                  s > 0
                s -= 1
            end
            if _fname_at(f, n, s) == UInt8('.')
                after = f[(s + 2):n]
                eb = PL_get_chars(ld, ext, UInt32(CVT_ALL | REP_FN))
                if eb !== nothing
                    e = codeunits(String(copy(eb)))
                    (!isempty(e) && e[1] == UInt8('.')) && (e = e[2:end])
                    same =
                        if truePrologFlag(ld, PLFLAG_FILE_CASE)
                            after == e
                        else
                            _ascii_lower(after) == _ascii_lower(e)
                        end
                    same || return FFALSE
                else
                    _unify_atom_chars(ld, ext, String(copy(after))) || return FFALSE
                end
                return _unify_atom_chars(ld, base, String(f[1:s])) ? FTRUE : FFALSE
            end
            if _unify_atom_chars(ld, ext, "") && PL_unify(ld, full, base)
                return FTRUE
            end
        end
        return FFALSE
    end
    bb = PL_get_chars(ld, base, UInt32(CVT_ALL | REP_FN | CVT_EXCEPTION))
    bb === nothing && return FFALSE
    eb = PL_get_chars(ld, ext, UInt32(CVT_ALL | REP_FN | CVT_EXCEPTION))
    eb === nothing && return FFALSE
    b = String(copy(bb))::String
    dotted = String(copy(eb))::String
    e = startswith(dotted, '.') ? dotted[2:end] : dotted    # +Base, +Extension, -Full
    (has_extension(ld, b, e) || isempty(e)) &&
        return PL_unify(ld, base, full) ? FTRUE : FFALSE
    if ncodeunits(b) + 1 + ncodeunits(e) + 1 > PATH_MAX
        return name_too_long(ld) ? FTRUE : FFALSE
    end
    return _unify_atom_chars(ld, full, b * "." * e) ? FTRUE : FFALSE
end

# PORT: pl-files.c prolog_to_os_filename as pl_prolog_to_os_filename2_va
# (PRED_IMPL("prolog_to_os_filename", 2, prolog_to_os_filename, 0))
# On Windows the `O_XOS` branch, `prolog_to_os_filename_xos` (src/os/windows/pl-files-win.jl); on Unix the two names are one.
"`prolog_to_os_filename(?Prolog, ?OS)`: the identity on Unix (pl-files.c)."
function pl_prolog_to_os_filename2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    @static if Sys.iswindows()
        rc = prolog_to_os_filename_xos(ld, XOS, xos_win32(), PL__t0, PL__t0 + 1)
        return rc ? FTRUE : FFALSE
    end
    return PL_unify(ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE
end

# PORT: pl-files.c mark_executable as pl_mark_executable1_va
# (PRED_IMPL("$mark_executable", 1, mark_executable, 0))
"`'\$mark_executable'(+File)`: set the execute bits the process mask allows (pl-files.c)."
function pl_mark_executable1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    name = PL_get_file_name(ld, PL__t0, 0)
    if name === nothing
        PL_error(ld, "", 0, "", ERR_DOMAIN, mk_sym(T, :source_sink), PL__t0)
        return FFALSE
    end
    return MarkExecutable(ld, name) ? FTRUE : FFALSE
end

# PORT: pl-files.c my_file as pl_my_file1_va
# (PRED_IMPL("$my_file", 1, my_file, 0))
# DIVERGES: `perror(3)` of a failed `stat(2)` writes `Name: strerror` to the standard error stream.
"""
    '\$my_file'(+Path)

True if Path exists and is owned by the user of the process (pl-files.c).
"""
function pl_my_file1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    n = PL_get_file_name(ld, PL__t0, 0)
    (n === nothing || file_name_is_iri(n) != 0) && return FFALSE
    @static Sys.iswindows() && return FTRUE             # no HAVE_GETUID
    st = statfunc(OsPath(n))
    if st isa Int
        msg = string(OsPath(n), ": ", Base.Libc.strerror(-st), "\n")      # perror(tmp): the errno is the stat's, not libc's
        ccall((:write, LIBC), Int, (Cint, Ptr{UInt8}, Csize_t), 2, msg, sizeof(msg))
        return FFALSE
    end
    st.uid != ccall((:getuid, LIBC), Cuint, ()) && return FFALSE
    return FTRUE
end

# PORT: pl-files.c BeginPredDefs as PL_predicates_from_files
# DIVERGES: all twenty-four entries of upstream's table (the two tmp_file entries are ported since W12-TMPFILES, tmp_directory/2 is 10.1.21's).
"pl-files.c's registration table (`BeginPredDefs(files)`): the ported entries."
const PL_predicates_from_files = (
    PL_extension("\$cwd", 1, pl_cwd1_va, PL_FA_VARARGS),
    PL_extension("\$chdir", 1, pl_chdir1_va, PL_FA_VARARGS),
    PL_extension("access_file", 2, pl_access_file2_va, PL_FA_VARARGS),
    PL_extension("time_file", 2, pl_time_file2_va, PL_FA_VARARGS),
    PL_extension("size_file", 2, pl_size_file2_va, PL_FA_VARARGS),
    PL_extension("read_link", 3, pl_read_link3_va, PL_FA_VARARGS),
    PL_extension("exists_file", 1, pl_exists_file1_va, PL_FA_VARARGS),
    PL_extension("exists_directory", 1, pl_exists_directory1_va, PL_FA_VARARGS),
    PL_extension("tmp_file", 2, pl_tmp_file2_va, PL_FA_VARARGS),
    PL_extension("tmp_directory", 2, pl_tmp_directory2_va, PL_FA_VARARGS),
    PL_extension("\$tmp_file_stream", 4, pl_tmp_file_stream4_va, PL_FA_VARARGS),
    PL_extension("delete_file", 1, pl_delete_file1_va, PL_FA_VARARGS),
    PL_extension("delete_directory", 1, pl_delete_directory1_va, PL_FA_VARARGS),
    PL_extension("make_directory", 1, pl_make_directory1_va, PL_FA_VARARGS),
    PL_extension("same_file", 2, pl_same_file2_va, PL_FA_VARARGS),
    PL_extension("rename_file", 2, pl_rename_file2_va, PL_FA_VARARGS),
    PL_extension("is_absolute_file_name", 1, pl_is_absolute_file_name1_va, PL_FA_VARARGS),
    PL_extension("file_base_name", 2, pl_file_base_name2_va, PL_FA_VARARGS),
    PL_extension("file_directory_name", 2, pl_file_directory_name2_va, PL_FA_VARARGS),
    PL_extension("file_name_extension", 3, pl_file_name_extension3_va, PL_FA_VARARGS),
    PL_extension("prolog_to_os_filename", 2, pl_prolog_to_os_filename2_va, PL_FA_VARARGS),
    PL_extension("\$mark_executable", 1, pl_mark_executable1_va, PL_FA_VARARGS),
    PL_extension("\$absolute_file_name", 2, pl_absolute_file_name2_va, PL_FA_VARARGS),
    PL_extension("\$my_file", 1, pl_my_file1_va, PL_FA_VARARGS)
)
