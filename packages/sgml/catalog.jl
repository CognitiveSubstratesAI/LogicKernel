# UPSTREAM: swipl-devel packages/sgml/catalog.c @ 13697a6fbd5b
# UPSTREAM: swipl-devel packages/sgml/catalog.h @ 13697a6fbd5b
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2022, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13SG4 (packages/sgml/catalog.c, catalog.h): the SGML catalogue. Strings are `ichars` (sgmldefs.jl).
# Memory is Julia's (no `sgml_nomem`). `win` of a function is `__WINDOWS__`.
#
# `gripe` is parser.c's: the calls here pass `nothing` for the parser, as catalog.c passes NULL.
function gripe end

# PORT: catalog.h CAT_OTHER
const CAT_OTHER = 0      # token + parameter of find...
# PORT: catalog.h CAT_SYSTEM
const CAT_SYSTEM = 1     # token only
# PORT: catalog.h CAT_PUBLIC
const CAT_PUBLIC = 2     # token only
# PORT: catalog.h CAT_DOCTYPE
const CAT_DOCTYPE = 3    # token + parameter of find...
# PORT: catalog.h CAT_ENTITY
const CAT_ENTITY = 4     # token + parameter of find...
# PORT: catalog.h CAT_PENTITY
const CAT_PENTITY = 5    #         parameter of find... only
# PORT: catalog.h CAT_OVERRIDE
const CAT_OVERRIDE = 5   # token only
# PORT: catalog.h CAT_BASE
const CAT_BASE = 6       # token only
# PORT: catalog.h OVR_PUBLIC
const OVR_PUBLIC = CAT_OVERRIDE + CAT_PUBLIC
# PORT: catalog.h OVR_DOCTYPE
const OVR_DOCTYPE = CAT_OVERRIDE + CAT_DOCTYPE
# PORT: catalog.h OVR_ENTITY
const OVR_ENTITY = CAT_OVERRIDE + CAT_ENTITY

# PORT: catalog.h CTL_START
const CTL_START = 0
# PORT: catalog.h CTL_END
const CTL_END = 1

# PORT: catalog.c catalogue_item
mutable struct catalogue_item
    next::Union{Nothing, catalogue_item}
    kind::Int
    target::Vector{UInt32}
    replacement::Vector{UInt32}
end

# PORT: catalog.c _catalog_file as catalog_file
mutable struct catalog_file
    file::Vector{UInt32}
    next::Union{Nothing, catalog_file}
    loaded::Bool                                    # did we parse this file?
    first_item::Union{Nothing, catalogue_item}      # List of items in the file
    last_item::Union{Nothing, catalogue_item}
end

# catalog.c's statics `first_item`, `last_item`, `catalog`, `done` and `catalog_mutex`
const _SGML_FIRST_ITEM = Ref{Union{Nothing, catalogue_item}}(nothing)
const _SGML_LAST_ITEM = Ref{Union{Nothing, catalogue_item}}(nothing)
const _SGML_CATALOG = Ref{Union{Nothing, catalog_file}}(nothing)
const _SGML_CATALOG_DONE = Ref{Bool}(false)
const _SGML_CATALOG_MUTEX = ReentrantLock()
const _SGML_FILENAME_MAX = 4096                     # FILENAME_MAX of <stdio.h> (glibc)

# PORT: catalog.c isDirSep
@inline isDirSep(c::UInt32, win::Bool=Sys.iswindows())::Bool =
    c == UInt32('/') || (win && c == UInt32('\\'))

# PORT: catalog.c DIRSEPSTR
"The separator a directory name is joined with."
@inline DIRSEPSTR(win::Bool=Sys.iswindows())::UInt32 = UInt32(win ? '\\' : '/')

_sgml_lit(s::String)::Vector{UInt32} = UInt32[UInt32(c) for c in s]

# PORT: catalog.c DirName as sgml_DirName
function sgml_DirName(f::ichars, win::Bool=Sys.iswindows())::Vector{UInt32}
    base = 0                                        # 0-based offset in `f`
    p = 0
    while sgml_at(f, p + 1) != 0
        isDirSep(sgml_at(f, p + 1), win) && sgml_at(f, p + 2) != 0 && (base = p)
        p += 1
    end
    if base == 0
        return isDirSep(sgml_at(f, 1), win) ? UInt32[DIRSEPSTR(win)] : _sgml_lit(".")
    end
    return UInt32[f[i] for i in 1:base]
end

# PORT: catalog.c is_absolute_path
# `win` is `__WINDOWS__`, where a drive letter and a colon start one too.
function is_absolute_path(name::ichars, win::Bool=Sys.iswindows())::Bool
    return isDirSep(sgml_at(name, 1), win) ||
           (win && _sgml_iswalpha(sgml_at(name, 1)) && sgml_at(name, 2) == UInt32(':'))
end

_sgml_iswalpha(c::UInt32)::Bool = ccall(:iswalpha, Cint, (Cuint,), c) != 0   # iswalpha(c)

# PORT: catalog.c is_url
function is_url(name::ichars)::Bool
    if _sgml_iswalpha(sgml_at(name, 1))
        i = 1
        while sgml_at(name, i) != 0 && _sgml_iswalpha(sgml_at(name, i))
            i += 1
        end
        if sgml_at(name, i) != 0 && sgml_at(name, i) == UInt32(':') &&
            sgml_at(name, i + 1) == UInt32('/') &&
            sgml_at(name, i + 2) == UInt32('/')
            return true
        end
    end
    return false
end

# PORT: catalog.c localpath
function localpath(
    ref::Union{Nothing, ichars}, name::ichars, win::Bool=Sys.iswindows()
)::Vector{UInt32}
    if ref === nothing || is_absolute_path(name, win)
        return Vector{UInt32}(@view name[1:istrlen(name)])      # istrdup(name), as the joined path without the NUL
    end
    buf = sgml_DirName(ref, win)
    push!(buf, DIRSEPSTR(win))
    append!(buf, @view name[1:istrlen(name)])
    return buf
end

# PORT: catalog.c register_catalog_file_unlocked
function register_catalog_file_unlocked(file::ichars, where_::Int)::Bool
    last = nothing
    cf = _SGML_CATALOG[]
    while cf !== nothing
        istreq(cf.file, file) && return true        # existing, move?
        last = cf
        cf = cf.next
    end

    cf = catalog_file(istrndup(file, istrlen(file)), nothing, false, nothing, nothing)

    if where_ == CTL_END
        if last === nothing
            _SGML_CATALOG[] = cf
        else
            last.next = cf
        end
    else
        cf.next = _SGML_CATALOG[]
        _SGML_CATALOG[] = cf
    end

    return true
end

# PORT: catalog.c wgetenv
# DIVERGES: a `wl` of `(size_t)-1` is refused (C goes on to `sgml_malloc(0)`), as in `wfopen`.
function wgetenv(name::String)::Union{Nothing, Vector{UInt32}}
    vs = ccall(:getenv, Ptr{UInt8}, (Cstring,), name)                              # vs = getenv(name)
    vs == C_NULL && return nothing
    wl = ccall(:mbstowcs, Csize_t, (Ptr{Cwchar_t}, Ptr{UInt8}, Csize_t), C_NULL, vs, 0)   # mbstowcs(NULL, vs, 0)
    (wl == 0 || wl == typemax(Csize_t)) && return nothing
    ws = zeros(Cwchar_t, wl + 1)
    ccall(:mbstowcs, Csize_t, (Ptr{Cwchar_t}, Ptr{UInt8}, Csize_t), ws, vs, wl + 1)       # mbstowcs(ws, vs, wl+1)
    return UInt32[ws[i] % UInt32 for i in 1:wl]
end

# PORT: catalog.c init_catalog
function init_catalog()::Nothing
    lock(_SGML_CATALOG_MUTEX)
    try
        done = _SGML_CATALOG_DONE[]
        _SGML_CATALOG_DONE[] = true
        if !done
            path = wgetenv("SGML_CATALOG_FILES")
            path === nothing && return nothing
            from = 1
            while sgml_at(path, from) != 0
                rest = @view path[from:end]
                s = istrchr(rest, Int(':'))
                if s !== nothing
                    buf = path[from:(from + s - 2)]
                    from += s
                    isempty(buf) || register_catalog_file_unlocked(buf, CTL_START)   # skip empty entries
                else
                    register_catalog_file_unlocked(path[from:end], CTL_START)
                    break
                end
            end
        end
    finally
        unlock(_SGML_CATALOG_MUTEX)
    end
    return nothing
end

# PORT: catalog.c register_catalog_file
function register_catalog_file(file::ichars, where_::Int)::Bool
    init_catalog()

    lock(_SGML_CATALOG_MUTEX)
    try
        return register_catalog_file_unlocked(file, where_)
    finally
        unlock(_SGML_CATALOG_MUTEX)
    end
end

#	CATALOG FILE PARSING
#
# OVERRIDE YES/NO sets a flag, initially NO, stored as part of each entry: (PUBLIC|DOCTYPE|ENTITY)&YES
# matches whether or not the document gave a system identifier; &NO only if it gave none.
# catalogue = (PUBLIC pubid filename | SYSTEM sysid filename | DOCTYPE name filename |
#              ENTITY name filename | OVERRIDE YES | OVERRIDE NO | BASE filename | junk)*
# Keywords are matched ignoring case.

# PORT: catalog.c ci_streql
ci_streql(a::ichars, b::ichars)::Bool = istrcaseeq(a, b)

# Names may be matched heading case in XML.
# PORT: catalog.c cs_streql
cs_streql(a::ichars, b::ichars)::Bool = istreq(a, b)

const _SGML_EOF = -1                                # EOF of <stdio.h>

_sgml_getc(src::Ptr{Cvoid})::Int = Int(ccall(:fgetc, Cint, (Ptr{Cvoid},), src))   # getc(src)

# PORT: catalog.c scan_overflow
function scan_overflow(buflen::Int)::Int
    gripe(nothing, ERC_REPRESENTATION, "token length")
    return _SGML_EOF
end

# Any other word or any quoted string is reported as CAT_OTHER. When we are not looking for the
# beginning of an entry, the only positive outcome is CAT_OTHER.
# PORT: catalog.c scan
# The filled buffer is returned after the token code; it ends before its first NUL.
function scan(src::Ptr{Cvoid}, buflen::Int, kw_expected::Bool)::Tuple{Int, Vector{UInt32}}
    buffer = UInt32[]
    emax = buflen - 1                               # e = p + buflen - 1
    c = 0

    while true
        c = _sgml_getc(src)
        if c <= Int(' ')
            c < 0 && return (_SGML_EOF, buffer)
            continue
        end
        if c == Int('-')
            c = _sgml_getc(src)
            if c != Int('-')
                push!(buffer, UInt32('-'))
                break
            end
            while true
                c = _sgml_getc(src)
                c < 0 && return (_SGML_EOF, buffer)
                if c == Int('-')
                    c = _sgml_getc(src)
                    c < 0 && return (_SGML_EOF, buffer)
                    c == Int('-') && break
                end
            end
            continue
        end
        if c == Int('"') || c == Int('\'')
            q = c
            while true
                c = _sgml_getc(src)
                c < 0 && return (_SGML_EOF, buffer)
                if c == q
                    resize!(buffer, istrlen(buffer))
                    return (CAT_OTHER, buffer)
                end
                length(buffer) == emax && return (scan_overflow(buflen), buffer)
                push!(buffer, UInt32(c))
            end
        end
        break
    end
    # We reach here if there is an unquoted token. Don't try "PUBLIC--well/sortof--'foo' 'bar'", because
    # hyphens are allowed in unquoted words and so are slashes. An unquoted token ends at EOF, ', ",
    # or layout.
    while c > Int(' ') && c != Int('"') && c != Int('\'')
        length(buffer) == emax && return (scan_overflow(buflen), buffer)
        push!(buffer, UInt32(c))
        c = _sgml_getc(src)
    end
    resize!(buffer, istrlen(buffer))
    if kw_expected
        ci_streql(buffer, _sgml_lit("public")) && return (CAT_PUBLIC, buffer)
        ci_streql(buffer, _sgml_lit("system")) && return (CAT_SYSTEM, buffer)
        ci_streql(buffer, _sgml_lit("entity")) && return (CAT_ENTITY, buffer)
        ci_streql(buffer, _sgml_lit("doctype")) && return (CAT_DOCTYPE, buffer)
        ci_streql(buffer, _sgml_lit("override")) && return (CAT_OVERRIDE, buffer)
        ci_streql(buffer, _sgml_lit("base")) && return (CAT_BASE, buffer)
    end
    return (CAT_OTHER, buffer)
end

# The strings can represent names (taken verbatim), system identifiers (ditto), or public identifiers
# (squished). Public identifiers aren't allowed to have characters that aren't in ASCII.
# PORT: catalog.c squish
function squish(pubid::Vector{UInt32})::Nothing
    d = 0                                           # characters written
    w = true
    for i in 1:istrlen(pubid)
        c = pubid[i]
        if c <= UInt32(' ')
            if !w
                d += 1
                pubid[d] = UInt32(' ')
                w = true
            end
        else
            d += 1
            pubid[d] = c
            w = false
        end
    end
    w && d != 0 && (d -= 1)
    resize!(pubid, d)
    return nothing
end

# We represent a catalogue internally by a list of (CAT_xxx, string, string) triples.
# PORT: catalog.c load_one_catalogue
function load_one_catalogue(file::catalog_file)::Nothing
    src = wfopen(file.file, "r")
    if src == C_NULL
        gripe(nothing, ERC_NO_CATALOGUE, file.file)
        return nothing
    end
    bufsize = 2 * _SGML_FILENAME_MAX                # `buflen`, the characters of `buffer`

    # `base` up to `p`: the directory of the catalogue, or what BASE said
    p = istrlen(file.file)
    while p != 0 && !isDirSep(file.file[p])
        p -= 1
    end
    base = file.file[1:p]
    override = 0

    try
        while true
            t, buffer = scan(src, bufsize, true)
            if t == CAT_BASE
                t2, buffer = scan(src, bufsize, false)
                t2 == _SGML_EOF && break
                base = buffer
                isempty(base) || isDirSep(base[end]) || push!(base, UInt32('/'))
            elseif t == CAT_OVERRIDE
                t2, buffer = scan(src, bufsize, false)
                t2 == _SGML_EOF && break
                override =
                    _sgml_towlower(sgml_at(buffer, 1)) == UInt32('y') ? CAT_OVERRIDE : 0
            elseif t == CAT_PUBLIC || t == CAT_SYSTEM || t == CAT_ENTITY || t == CAT_DOCTYPE
                t2, target = scan(src, bufsize, false)
                t2 == _SGML_EOF && break
                t == CAT_PUBLIC && squish(target)
                kind = t == CAT_SYSTEM ? t : t + override

                t3, buffer = scan(src, bufsize, false)
                t3 == _SGML_EOF && break

                replacement =
                    is_absolute_path(buffer) || isempty(base) ? buffer : vcat(base, buffer)
                this_item = catalogue_item(nothing, kind, target, replacement)

                last_item = file.last_item
                if file.first_item === nothing || last_item === nothing
                    file.first_item = this_item
                else
                    last_item.next = this_item
                end

                file.last_item = this_item
            elseif t == _SGML_EOF
                break
            end
        end
    finally
        ccall(:fclose, Cint, (Ptr{Cvoid},), src)                                   # fclose(src)
    end
    return nothing
end

# To look up a DTD: find_in_catalogue(CAT_DOCTYPE, name, pubid, sysid, ci); if it cannot otherwise be
# found and name is not NULL, "name.dtd" is returned. A parameter entity (CAT_PENTITY; the name may begin
# with a % but need not) gives "name.pen", an ordinary entity (CAT_ENTITY) "name.ent". For CAT_OTHER,
# NULL is returned if it cannot be found. For SGML name matching (DOCTYPE, ENTITY) ignores case (ci);
# XML heeds it. A search without a name is converted to CAT_OTHER.
# PORT: catalog.c find_in_catalogue
function find_in_catalogue(
    kind::Int,
    name::Union{Nothing, ichars},
    pubid::Union{Nothing, ichars},
    sysid::Union{Nothing, ichars},
    ci::Bool
)::Union{Nothing, ichars}
    penlen = _SGML_FILENAME_MAX            # sizeof(penname)/sizeof(ichar)

    init_catalog()

    if name === nothing
        kind = CAT_OTHER
    elseif kind == CAT_PENTITY
        if sgml_at(name, 1) != UInt32('%')
            name = vcat(UInt32('%'), @view name[1:istrlen(name)])
        end
    elseif kind == CAT_ENTITY
        if sgml_at(name, 1) == UInt32('%')
            kind = CAT_PENTITY
        end
    elseif kind != CAT_OTHER && kind != CAT_DOCTYPE
        return nothing
    end

    result::Union{Nothing, Vector{UInt32}} = nothing
    catfile = _SGML_CATALOG[]
    while true
        if catfile !== nothing
            if !catfile.loaded
                load_one_catalogue(catfile)
                catfile.loaded = true
            end
            item = catfile.first_item
        else
            item = _SGML_FIRST_ITEM[]
        end

        while item !== nothing
            k = item.kind
            if k == CAT_PUBLIC || k == OVR_PUBLIC
                if !(k == CAT_PUBLIC && sysid !== nothing)
                    pubid !== nothing && result === nothing &&
                        cs_streql(pubid, item.target) &&
                        (result = item.replacement)
                end
            elseif k == CAT_SYSTEM
                sysid !== nothing && cs_streql(sysid, item.target) &&
                    return item.replacement
            elseif k == CAT_DOCTYPE || k == OVR_DOCTYPE
                if !(k == CAT_DOCTYPE && sysid !== nothing)
                    name !== nothing && kind == CAT_DOCTYPE && result === nothing &&
                        (
                            ci ? ci_streql(name, item.target) : cs_streql(name, item.target)
                        ) &&
                        (result = item.replacement)
                end
            elseif k == CAT_ENTITY || k == OVR_ENTITY
                if !(k == CAT_ENTITY && sysid !== nothing)
                    name !== nothing && kind >= CAT_ENTITY && result === nothing &&
                        (
                            ci ? ci_streql(name, item.target) : cs_streql(name, item.target)
                        ) &&
                        (result = item.replacement)
                end
            end
            item = item.next
        end

        catfile === nothing && break
        catfile = catfile.next
    end
    result !== nothing && return result
    sysid !== nothing && return sysid
    (name === nothing || kind == CAT_OTHER || kind == CAT_DOCTYPE) && return nothing

    n = istrlen(name)
    if n + 4 + 1 > penlen
        gripe(nothing, ERC_REPRESENTATION, "entity name")
        return nothing
    end

    target = istrndup(name, n)
    item_kind = kind

    local penname::Vector{UInt32}
    if kind == CAT_PENTITY
        item_kind = CAT_ENTITY
        penname = vcat(target[2:end], _sgml_lit(".pen"))
    elseif kind == CAT_ENTITY
        penname = vcat(target, _sgml_lit(".ent"))
    else
        error("find_in_catalogue: unexpected kind")  # catalog.c:709; CAT_DOCTYPE returned above
    end

    item = catalogue_item(nothing, item_kind, target, penname)
    last_item = _SGML_LAST_ITEM[]
    if _SGML_FIRST_ITEM[] === nothing || last_item === nothing
        _SGML_FIRST_ITEM[] = item
    else
        last_item.next = item
    end
    _SGML_LAST_ITEM[] = item

    return item.replacement
end
