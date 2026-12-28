# UPSTREAM: swipl-devel src/os/pl-glob.c @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2023, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# GLOB (pl-glob.c), LB2b: Unix wildcard matching (`wildcard_match/2,3`), `expand_file_name/2` and
# `directory_files/2`. The pattern is compiled into a vector of code points and control codes (the
# `matchcode` buffer of upstream, a `Vector{Int}` here) and matched by the same recursive matcher;
# strings are vectors of Unicode code points (upstream walks UTF-8 bytes with `PL_utf8_code_point`), read as
# 0 beyond their end (upstream reads the terminating NUL).
# Rows of pl-glob.c with no function of their own (LEFTROWS12): `free_expand_info`, `expand_entry`, `mb_add_path` work on the `glob_info`
# buffers (`files` indices into `strings`): `expand` keeps a `Vector{String}`; `mb_add_path`'s ANSI to UTF-8 conversion is `readdir`'s;
# `utf8_opendir` (the Windows branch of the directory open) is `readdir`.

# PORT: pl-glob.c CBASE as GLOB_CBASE
const GLOB_CBASE = 0x80000000
# PORT: pl-glob.c ANY as GLOB_ANY
const GLOB_ANY = GLOB_CBASE + 1
# PORT: pl-glob.c STAR as GLOB_STAR
const GLOB_STAR = GLOB_CBASE + 2
# PORT: pl-glob.c ALT as GLOB_ALT
const GLOB_ALT = GLOB_CBASE + 3
# PORT: pl-glob.c JMP as GLOB_JMP
const GLOB_JMP = GLOB_CBASE + 4
# PORT: pl-glob.c ANYOF as GLOB_ANYOF
const GLOB_ANYOF = GLOB_CBASE + 5
# PORT: pl-glob.c ANYRANGE as GLOB_ANYRANGE
const GLOB_ANYRANGE = GLOB_CBASE + 6
# PORT: pl-glob.c EXIT as GLOB_EXIT
const GLOB_EXIT = GLOB_CBASE + 7
# PORT: pl-glob.c NOCURL as GLOB_NOCURL
const GLOB_NOCURL = 0
# PORT: pl-glob.c CURL as GLOB_CURL
const GLOB_CURL = 1
# PORT: pl-glob.c M_IGNCASE
const M_IGNCASE = 0x01

# ORIGINAL (LB2b): the code points of `s` up to the first NUL, the C string upstream compiles and matches: the loop over
# `PL_utf8_code_point`, which answers a byte that starts no valid sequence as itself (a name of a directory in another encoding).
"The code points of the C string `s`, a byte outside UTF-8 as its own value."
function _glob_codes(s::String)::Vector{Int}
    b = codeunits(s)
    codes = Int[]
    i = 1
    while i <= length(b)
        i, c = utf8_get_char(b, i)
        c == 0 && break
        push!(codes, c)
    end
    return codes
end

# ORIGINAL (LB2b): the code point at the 1-based index `i`, 0 beyond the end (the NUL of the C string).
_glob_at(b::Vector{Int}, i::Int)::Int = (1 <= i <= length(b)) ? b[i] : 0

# ORIGINAL (LB2b): the byte at the 1-based index `i` of `b`, 0 beyond it (the NUL of the C string).
_glob_ubyte(b::Vector{UInt8}, i::Int)::UInt8 = (1 <= i <= length(b)) ? b[i] : 0x00

# PORT: pl-glob.c makeLowerW as _glob_lower
# (pl-ctype.h: `toLower` for an ASCII capital, else `PL_tolower`)
_glob_lower(c::Int)::Int =
    Int('A') <= c <= Int('Z') ? c + Int('a') - Int('A') : PL_tolower(c)

# PORT: pl-glob.c compile_pattern
# DIVERGES: `p` is the vector of code points of the pattern and `pos` the 1-based index of the next one;
# returns the index after the part compiled, or `nothing` after raising the syntax error. `Output` appends to
# `out`; `Here()` is `length(out)` and `CodeAt(o)` is `out[o + 1]`. The reserved-character check
# (a code point of `CBASE` or more) cannot arise: a code point is below 0x110000.
function compile_pattern(
    ld::PL_local_data, out::Vector{Int}, p::Vector{Int}, pos::Int, curl::Int, mflags::Int
)::Union{Nothing, Int}
    while true
        c = _glob_at(p, pos)
        pos += 1
        if c == 0
            pos -= 1
        elseif c == Int('\\')
            c2 = _glob_at(p, pos)
            pos += 1
            push!(out, c2 == 0 ? c : c2)
            c2 == 0 || continue
        elseif c == Int('?')
            push!(out, GLOB_ANY)
            continue
        elseif c == Int('*')
            push!(out, GLOB_STAR)
            continue
        elseif c == Int('[')
            push!(out, GLOB_ANYOF)
            mapsize_at = length(out)
            push!(out, 0)
            while true
                c = _glob_at(p, pos)
                pos += 1
                if c == 0
                    PL_syntax_error(ld, "Unmatched '['", nothing)
                    return nothing
                elseif c == Int('\\')
                    c2 = _glob_at(p, pos)
                    pos += 1
                    if c2 == 0
                        PL_syntax_error(ld, "Unmatched '['", nothing)
                        return nothing
                    end
                    push!(out, c2)
                elseif c == Int(']')
                    out[mapsize_at + 1] = length(out) - (mapsize_at + 1)
                    break
                else
                    ce = utf8_peek(p, pos, 1)
                    if utf8_peek(p, pos, 0) == Int('-') && ce != Int(']')
                        push!(out, GLOB_ANYRANGE)
                        push!(out, c)
                        push!(out, ce)
                        pos += 2
                    else
                        push!(out, c)
                    end
                end
            end
            continue
        elseif c == Int('{')
            aj = -1
            ai = 0
            while true
                push!(out, GLOB_ALT)
                ai = length(out)
                push!(out, 0)
                pos2 = compile_pattern(ld, out, p, pos, GLOB_CURL, mflags)
                pos2 === nothing && return nothing
                pos = pos2
                aj > 0 && (out[aj + 1] = length(out) - aj)
                if _glob_at(p, pos) == Int(',')
                    push!(out, GLOB_JMP)
                    aj = length(out)
                    push!(out, 0)
                    out[ai + 1] = length(out) - ai
                    push!(out, GLOB_ALT)
                    ai = length(out)
                    push!(out, 0)
                    pos += 1
                elseif _glob_at(p, pos) == Int('}')
                    pos += 1
                    break
                else
                    PL_syntax_error(ld, "Unmatched '{'", nothing)
                    return nothing
                end
            end
            continue
        else
            if (c == Int('}') || c == Int(',')) && curl == GLOB_CURL
                pos -= 1
                return pos
            end
            (mflags & M_IGNCASE) != 0 && (c = _glob_lower(c))
            push!(out, c)
            continue
        end
        push!(out, GLOB_EXIT)
        return pos
    end
end

# PORT: pl-glob.c compilePattern
# DIVERGES: returns the compiled pattern, or `nothing` after raising the syntax error.
"The compiled form of the wildcard pattern `p` (a vector of code points), or `nothing` (pl-glob.c)."
function compilePattern(
    ld::PL_local_data, p::Vector{Int}, flags::Int
)::Union{Nothing, Vector{Int}}
    out = initPattern()
    if compile_pattern(ld, out, p, 1, GLOB_NOCURL, flags) === nothing
        discardPattern(out)
        return nothing
    end
    return out
end

# PORT: pl-glob.c initPattern
# DIVERGES: returns the new, empty `compiled_pattern` (the `matchcode` buffer: a `Vector{Int}`) where upstream
# initialises the struct it is given.
"A new, empty compiled pattern (pl-glob.c)."
initPattern()::Vector{Int} = Int[]

# PORT: pl-glob.c discardPattern
# DIVERGES: empties the vector (upstream frees the buffer and initialises it again).
"Discard the code of the compiled pattern `cbuf`, leaving it empty (pl-glob.c)."
function discardPattern(cbuf::Vector{Int})::Nothing
    empty!(cbuf)
    return nothing
end

# PORT: pl-glob.c utf8_peek
# DIVERGES: the pattern `p` is the vector of code points and `pos` the 1-based index of the current one (upstream:
# the pointer `p` into the UTF-8 bytes, skipped `n` characters with `utf8_skip_char`): the code point `n`
# places after `pos`, 0 beyond the end (the NUL of the C string).
"The code point `n` characters after position `pos` of the pattern `p` (pl-glob.c)."
utf8_peek(p::Vector{Int}, pos::Int, n::Int)::Int = _glob_at(p, pos + n)

# PORT: pl-glob.c match_pattern
# DIVERGES: `p` is the compiled pattern with the 1-based index `pi` of the next code, `s` the code points of
# the string with the 1-based index `si`; the jumps `p += *p` are relative to the cell, as in C.
function match_pattern(p::Vector{Int}, pi::Int, s::Vector{Int}, si::Int, flags::Int)::Bool
    while true
        c = p[pi]
        pi += 1
        if c == GLOB_EXIT
            return _glob_at(s, si) == 0
        elseif c == GLOB_ANY                                    # ?
            _glob_at(s, si) == 0 && return false
            si += 1
        elseif c == GLOB_ANYOF                                  # [...]
            sz = p[pi]
            pi += 1
            anyend = pi + sz
            c2 = _glob_at(s, si)
            si += 1
            (flags & M_IGNCASE) != 0 && (c2 = _glob_lower(c2))
            found = false
            while pi < anyend
                if p[pi] == GLOB_ANYRANGE
                    if c2 >= p[pi + 1] && c2 <= p[pi + 2]
                        found = true
                        break
                    end
                    pi += 3
                else
                    if p[pi] == c2
                        found = true
                        break
                    end
                    pi += 1
                end
            end
            found || return false
            pi = anyend
        elseif c == GLOB_STAR                                   # *
            while true
                match_pattern(p, pi, s, si, flags) && return true
                c2 = _glob_at(s, si)
                si += 1
                c2 == 0 && break
            end
            return false
        elseif c == GLOB_JMP                                    # { ... }
            pi += p[pi]
        elseif c == GLOB_ALT
            match_pattern(p, pi + 1, s, si, flags) && return true
            pi += p[pi]
        else                                                    # character
            c2 = _glob_at(s, si)
            si += 1
            (flags & M_IGNCASE) != 0 && (c2 = _glob_lower(c2))
            c == c2 || return false
        end
    end
end

# PORT: pl-glob.c matchPattern
"Does the compiled pattern match the string `s` (a vector of code points) (pl-glob.c)."
matchPattern(s::Vector{Int}, cbuf::Vector{Int}, flags::Int)::Bool =
    match_pattern(cbuf, 1, s, 1, flags)

# PORT: pl-glob.c wildcard_options
const wildcard_options = (PL_option_t(:case_sensitive, OPT_BOOL),)

# PORT: pl-glob.c wildcard_match
# DIVERGES: `options` is `nothing` for upstream's NULL.
"""
    wildcard_match(ld, pattern, string, options) -> Bool

Match the text of the term reference `string` against the wildcard pattern of `pattern` (`?`, `*`, `[a-z]`,
`{p1,p2}`, `\\` escapes), the option `case_sensitive(Bool)` of `options` (pl-glob.c).
"""
function wildcard_match(
    ld::PL_local_data{T}, pattern::term_t, string::term_t, options::Union{Nothing, term_t}
)::Bool where {T}
    mflags = 0
    case_sensitive = true
    if options !== nothing
        vals = PL_scan_options(ld, options, 0, "wildcard_option", wildcard_options)
        vals === nothing && return false
        case_sensitive = vals[1] !== false
    end
    case_sensitive || (mflags |= M_IGNCASE)
    p = PL_get_chars(ld, pattern, UInt32(CVT_ALL | REP_UTF8 | CVT_EXCEPTION))
    p === nothing && return false
    s = PL_get_chars(ld, string, UInt32(CVT_ALL | REP_UTF8 | CVT_EXCEPTION))
    s === nothing && return false
    buf = compilePattern(ld, _glob_codes(String(p)), mflags)
    buf === nothing && return false
    return matchPattern(_glob_codes(String(s)), buf, mflags)
end

# PORT: pl-glob.c wildcard_match as pl_wildcard_match2_va
# (PRED_IMPL("wildcard_match", 2, wildcard_match, 0))
"`wildcard_match(+Pattern, +String)`: String matches the wildcard Pattern (pl-glob.c)."
function pl_wildcard_match2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return wildcard_match(ld, PL__t0, PL__t0 + 1, nothing) ? FTRUE : FFALSE
end

# PORT: pl-glob.c wildcard_match as pl_wildcard_match3_va
# (PRED_IMPL("wildcard_match", 3, wildcard_match, 0))
"`wildcard_match(+Pattern, +String, +Options)`: as wildcard_match/2, option `case_sensitive(Bool)` (pl-glob.c)."
function pl_wildcard_match3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return wildcard_match(ld, PL__t0, PL__t0 + 1, PL__t0 + 2) ? FTRUE : FFALSE
end

# PORT: pl-glob.c isspecial as _glob_isspecial
"Is the byte `c` one of the wildcard characters `[`, `{`, `?`, `*` (pl-glob.c)."
_glob_isspecial(c::UInt8)::Bool =
    c == UInt8('[') || c == UInt8('{') || c == UInt8('?') || c == UInt8('*')

# PORT: pl-glob.c un_escape
# DIVERGES: returns the bytes of `b` from the 1-based `from` up to, not including, `to` as a `String`, a `\`
# before a wildcard or `\` removed; `from[1]` is read from the whole of `b`, 0 beyond it.
"The text of `b[from:to-1]` with the `\\` escapes of wildcard characters removed (pl-glob.c)."
function un_escape(b::Vector{UInt8}, from::Int, to::Int)::String
    out = UInt8[]
    while from < to
        if _glob_ubyte(b, from) == UInt8('\\') &&
            (
            _glob_isspecial(_glob_ubyte(b, from + 1)) ||
            _glob_ubyte(b, from + 1) == UInt8('\\')
        )
            from += 1
        end
        push!(out, _glob_ubyte(b, from))
        from += 1
    end
    return String(out)
end

# ORIGINAL (S13ENC2): the conversion upstream writes out where a UTF-8 name goes to the system (`PL_canonicalise_text`,
# then `PL_mb_text(&txt, REP_FN)`), answering the converted bytes as a `String`.
"The UTF-8 name `name` in the encoding `REP_FN` names, or `nothing` if the locale cannot hold it."
function _fn_string(name::String)::Union{Nothing, String}
    txt = PL_chars_t(Vector{UInt8}(codeunits(name)), ncodeunits(name), ENC_UTF8, false)
    (PL_canonicalise_text(txt) == 1 && PL_mb_text(txt, UInt32(REP_FN))) || return nothing
    return String(copy(txt.text))
end

# PORT: pl-glob.c utf8_exists_file
# DIVERGES: the converted name is a `String` holding the bytes. No `PL_STRINGS_MARK`/`RELEASE` and `PL_free_text` (Julia's
# GC owns the bytes).
"Does the file `name`, a UTF-8 name, exist (pl-glob.c)."
function utf8_exists_file(name::String)::Bool
    @static Sys.iswindows() && return _nt_access_dir(name, F_OK) == 0
    fn = _fn_string(name)
    return fn !== nothing && AccessFile(fn, ACCESS_EXIST)
end

# PORT: pl-glob.c glob_info
# DIVERGES: the `files` buffer (indices into `strings`) and the `strings` buffer are ONE vector of `String`s, so
# the index of an entry is its index in `files` (0-based in the functions below, as upstream's); the valid
# entries are the 0-based `[start, fend)`; `fend` is upstream's `end` (a Julia keyword).
"The state of `expand`: the names found, the pattern compiled last and the range of the valid entries (pl-glob.c)."
mutable struct glob_info
    files::Vector{String}               # files + strings
    pattern::Vector{Int}                # compiled_pattern
    start::Int                          # 1-st valid entry of files
    fend::Int                           # last valid entry of files
end

# PORT: pl-glob.c mb_add_path
# DIVERGES: `path` is a `String` holding the bytes of the name; the converted text is added as a UTF-8 `String`. A name the
# locale cannot convert is dropped. `PL_STRINGS_MARK`/`RELEASE` and `PL_free_text` need no code here (Julia's GC owns the
# bytes). On Windows `expand` calls `utf8_add_path` (the names of uxnt.c's `readdir` are UTF-8).
"Add the name `path`, a readdir name in the locale's multibyte encoding, to the names of `info`, as UTF-8 (pl-glob.c)."
function mb_add_path(path::String, info::glob_info)::Nothing
    txt = PL_chars_t(Vector{UInt8}(codeunits(path)), ncodeunits(path), ENC_ANSI, false)
    PL_canonicalise_text(txt) == 1 || return nothing            # txt.encoding = ENC_ANSI
    PL_mb_text(txt, REP_UTF8) || return nothing
    utf8_add_path(String(copy(txt.text)), info)                 # addMultipleBuffer(strings), addBuffer(files), end++
    return nothing
end

# PORT: pl-glob.c utf8_add_path
"Add the name `path` to the names of `info` (pl-glob.c)."
function utf8_add_path(path::String, info::glob_info)::Nothing
    push!(info.files, path)
    info.fend += 1
    return nothing
end

# PORT: pl-glob.c expand_str
# DIVERGES: `at` is the 0-based index of the entry (upstream: an offset into the `strings` buffer).
"The name at index `at` (pl-glob.c)."
expand_str(info::glob_info, at::Int)::String = info.files[at + 1]

# PORT: pl-glob.c expand_entry
"The name of the entry `idx` of `info` (pl-glob.c)."
expand_entry(info::glob_info, idx::Int)::String = expand_str(info, idx)

# PORT: pl-glob.c free_expand_info
"Release the names and the pattern of `info` (pl-glob.c)."
function free_expand_info(info::glob_info)::Nothing
    empty!(info.files)
    discardPattern(info.pattern)
    return nothing
end

# ORIGINAL (S13DIVFLAG3): `opendir(3)`, the `readdir(3)` loop and `closedir(3)`, which `utf8_opendir` and directory_files/2 write out. Julia's
# `readdir` is libuv's `scandir`: it sorts the names and leaves `.` and `..` out, upstream answers the order of the directory.
# `d_name` is at byte 19 of a 64-bit Linux `struct dirent` (`d_ino`, `d_off`, `d_reclen`, `d_type`), at byte 21 of macOS' (<sys/dirent.h>
# __DARWIN_STRUCT_DIRENTRY has `d_namlen` too), whose `opendir` and `readdir` of a 64-bit inode are `...$INODE64` on x86_64 (<dirent.h>,
# <sys/cdefs.h> __DARWIN_SUF_64_BIT_INO_T). On Windows they are uxnt.c's.
const _DIRENT_NAME = Sys.isapple() ? 21 : 19
@static if Sys.isapple() && Sys.ARCH === :x86_64
    _libc_opendir(name::String)::Ptr{Cvoid} =
        ccall((:var"opendir$INODE64", LIBC), Ptr{Cvoid}, (Cstring,), name)
    _libc_readdir(d::Ptr{Cvoid})::Ptr{UInt8} =
        ccall((:var"readdir$INODE64", LIBC), Ptr{UInt8}, (Ptr{Cvoid},), d)
else
    _libc_opendir(name::String)::Ptr{Cvoid} =
        ccall((:opendir, LIBC), Ptr{Cvoid}, (Cstring,), name)
    _libc_readdir(d::Ptr{Cvoid})::Ptr{UInt8} =
        ccall((:readdir, LIBC), Ptr{UInt8}, (Ptr{Cvoid},), d)
end
"The names in the directory `name` (its bytes as the system takes them) in the order `readdir(3)` gives, or `errno` when it cannot be opened."
function _readdir_names(name::String)::Union{Int, Vector{String}}
    @static Sys.iswindows() && return _nt_readdir_names(name)
    d = _libc_opendir(name)
    d == C_NULL && return Int(Base.Libc.errno())
    names = String[]
    while true
        e = _libc_readdir(d)
        e == C_NULL && break
        push!(names, unsafe_string(e + _DIRENT_NAME))
    end
    ccall((:closedir, LIBC), Cint, (Ptr{Cvoid},), d)
    return names
end

# PORT: pl-glob.c utf8_opendir
# DIVERGES: `opendir` and the `readdir` loop are one call: returns the names of the directory `name`, or `nothing`
# when it cannot be opened; `name` is UTF-8 and is converted to `REP_FN` for the call: UTF-8 itself on Windows.
"The entries of the directory `name`, a UTF-8 name, or `nothing` if it cannot be opened (pl-glob.c)."
function utf8_opendir(name::String)::Union{Nothing, Vector{String}}
    fn = _fn_string(name)
    fn === nothing && return nothing
    names = _readdir_names(fn)
    return names isa Int ? nothing : names
end

# PORT: pl-glob.c expand
# DIVERGES: returns the list of names found, or `nothing` after raising the syntax error of the pattern or when a signal handler
# raised; the `glob_info` is built here and its valid entries returned.
"""
    expand(ld, pattern) -> Vector{String} or nothing

The files that match the wildcard `pattern`, directory segment by directory segment, unsorted (pl-glob.c).
"""
function expand(ld::PL_local_data, pattern::String)::Union{Nothing, Vector{String}}
    mflags = truePrologFlag(ld, PLFLAG_FILE_CASE) ? 0 : Int(M_IGNCASE)
    pat = Vector{UInt8}(codeunits(pattern))
    info = glob_info(String[], initPattern(), 0, 0)
    utf8_add_path("", info)
    pos = 1
    while true
        s = pos
        head = pos
        while true
            c = _glob_ubyte(pat, s)
            s += 1
            if c == 0x00
                if s > pos                                      # something left and expanded
                    prefix = un_escape(pat, pos, s - 1)
                    prefix_len = ncodeunits(prefix)
                    last = info.fend
                    while info.start < last
                        entry = expand_entry(info, info.start)
                        plen = ncodeunits(entry)
                        if plen + prefix_len + 2 <= PATH_MAX
                            path = entry
                            if !isempty(prefix) && plen > 0 &&
                                codeunits(path)[plen] != UInt8('/')
                                path *= "/"
                            end
                            path *= prefix
                            if last == 1 || utf8_exists_file(path)
                                utf8_add_path(path, info)
                            end
                        end
                        info.start += 1
                    end
                end
                found = info.files[(info.start + 1):info.fend]
                free_expand_info(info)
                return found
            elseif c == UInt8('[') || c == UInt8('{') || c == UInt8('?') || c == UInt8('*')
                break                                           # meta characters: expand
            elseif c == UInt8('\\') && _glob_isspecial(_glob_ubyte(pat, s))
                s += 1
            elseif c == UInt8('/')
                head = s
            end
        end
        tail = s
        while _glob_ubyte(pat, tail) != 0x00 && _glob_ubyte(pat, tail) != UInt8('/')
            tail += 1
        end
        #  ..../meta*path/....
        #       ^        ^
        #     head     tail
        prefix = un_escape(pat, pos, head)
        patbuf = un_escape(pat, head, tail)
        prefix_len = ncodeunits(prefix)
        discardPattern(info.pattern)
        cp = compilePattern(ld, _glob_codes(patbuf), mflags)
        if cp === nothing                                       # syntax error
            free_expand_info(info)
            return nothing
        end
        info.pattern = cp
        dot = startswith(patbuf, '.')                           # do dots as well
        last = info.fend
        while info.start < last
            current = expand_entry(info, info.start)
            clen = ncodeunits(current)
            info.start += 1
            clen + prefix_len + 1 > PATH_MAX && continue
            path = current * prefix
            names = utf8_opendir(isempty(path) ? "." : OsPath(path))
            names === nothing && continue
            if !isempty(path) && codeunits(path)[end] != UInt8('/')
                path *= "/"
            end
            for name in names
                if (dot || codeunits(name)[1] != UInt8('.')) &&
                    matchPattern(_glob_codes(name), info.pattern, mflags)
                    if ncodeunits(path) + ncodeunits(name) + 1 < PATH_MAX
                        @static if Sys.iswindows()
                            utf8_add_path(path * name, info)            # readdir() emulation emits UTF-8
                        else
                            mb_add_path(path * name, info)
                        end
                    end
                end
                if PL_handle_signals(ld) < 0
                    free_expand_info(info)
                    return nothing
                end
            end
        end
        pos = tail
        _glob_ubyte(pat, pos) == UInt8('/') && (pos += 1)
    end
end

# PORT: pl-glob.c utf8casecmp
# DIVERGES: compares the code points of two `String`s.
"Compare two names ignoring case: negative, zero or positive (pl-glob.c)."
function utf8casecmp(s1::String, s2::String)::Int
    a = _glob_codes(s1)
    b = _glob_codes(s2)
    i = 1
    while i <= length(a) && i <= length(b)
        c1 = _glob_lower(a[i])
        c2 = _glob_lower(b[i])
        c1 != c2 && return c1 - c2
        i += 1
    end
    return (i <= length(a) && i <= length(b)) ? 0 : (i <= length(a) ? 1 : -1)
end

# PORT: pl-glob.c compareBagEntries
# DIVERGES: compares two names where upstream compares the entries (indices into the `strings` buffer) of `LD->glob_info`; `strcmp` is
# the byte order of `cmp(::String, ::String)`, the sign of the answer as `strcmp`'s.
"Compare two names `expand` found: bytewise when `file_name_case_handling` is case sensitive, else ignoring case (pl-glob.c)."
function compareBagEntries(ld::PL_local_data, s1::String, s2::String)::Int
    if truePrologFlag(ld, PLFLAG_FILE_CASE)
        return cmp(s1, s2)
    end
    return utf8casecmp(s1, s2)
end

# PORT: pl-glob.c sort_expand
# DIVERGES: sorts the vector of names (upstream sorts the entries `start` to `end` of the `files` buffer, with `qsort` and
# `compareBagEntries`) and answers the sorted vector.
"Sort the names `expand` found, by `compareBagEntries` (pl-glob.c)."
function sort_expand(ld::PL_local_data, files::Vector{String})::Vector{String}
    return sort(files; lt=(a, b) -> compareBagEntries(ld, a, b) < 0)
end

# PORT: pl-glob.c expand_file_name as pl_expand_file_name2_va
# (PRED_IMPL("expand_file_name", 2, expand_file_name, 0))
"`expand_file_name(+Wildcard, -List)`: the sorted list of files matching the pattern, variables expanded (pl-glob.c)."
function pl_expand_file_name2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    bytes = PL_get_chars(ld, PL__t0, UInt32(CVT_ALL | REP_UTF8 | CVT_EXCEPTION))
    bytes === nothing && return FFALSE
    s = String(copy(bytes))
    if ncodeunits(s) > PATH_MAX - 1
        PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_length))
        return FFALSE
    end
    spec = expandVars(ld, s)
    spec === nothing && return FFALSE
    found = expand(ld, spec)
    found === nothing && return FFALSE
    l = PL_copy_term_ref(ld, PL__t0 + 1)
    head = PL_new_term_ref(ld)
    for e in sort_expand(ld, found)
        PL_unify_list(ld, l, head, l) || return FFALSE
        PL_unify_chars(ld, head, PL_ATOM | Int(REP_UTF8), -1, codeunits(e)) ||
            return FFALSE
    end
    return PL_unify_nil(ld, l) ? FTRUE : FFALSE
end

# PORT: pl-glob.c directory_files as pl_directory_files2_va
# (PRED_IMPL("directory_files", 2, directory_files, 0))
# DIVERGES: the names are read before the list is made (`_readdir_names`).
"`directory_files(+Dir, -Files)`: the entries of the directory as a list of atoms (pl-glob.c)."
function pl_directory_files2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    dname = PL_get_file_name(ld, A1, Int(PL_FILE_READ | PL_FILE_OSPATH))
    dname === nothing && return FFALSE
    names = _readdir_names(dname)
    if names isa Int
        rc = PL_error(
            ld, "", 0, MSG_ERRNO, ERR_FILE_OPERATION, mk_sym(T, :open),
            mk_sym(T, :directory),
            A1, names
        )
        return rc ? FTRUE : FFALSE
    end
    tail = PL_copy_term_ref(ld, A2)
    head = PL_new_term_ref(ld)
    for e in names
        PL_put_variable(ld, head)
        PL_handle_signals(ld) < 0 && return FFALSE
        PL_unify_list(ld, tail, head, tail) || return FFALSE
        _unify_atom_chars(ld, head, e) || return FFALSE
    end
    return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
end

# PORT: pl-glob.c BeginPredDefs as PL_predicates_from_glob
"pl-glob.c's registration table (`BeginPredDefs(glob)`)."
const PL_predicates_from_glob = (
    PL_extension("expand_file_name", 2, pl_expand_file_name2_va, PL_FA_VARARGS),
    PL_extension("wildcard_match", 2, pl_wildcard_match2_va, PL_FA_VARARGS),
    PL_extension("wildcard_match", 3, pl_wildcard_match3_va, PL_FA_VARARGS),
    PL_extension("directory_files", 2, pl_directory_files2_va, PL_FA_VARARGS)
)
