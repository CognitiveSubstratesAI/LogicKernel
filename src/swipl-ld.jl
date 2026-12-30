# UPSTREAM: swipl-devel src/swipl-ld.c @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  2010-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# SWIPL-LD (swipl-ld.c), TOOLS2 and LD1: the compiler and linker driver `swipl-ld`. TOOLS2 wrote its pieces that are
# string, path and option logic only: the file-name tests (`file_name_extension`, `replaceExtension`), the quoting
# of a name for the shell (`shell_quote`) and for a Prolog atom (`quoted_name`), the Windows path spelling
# (`os_path`), the text of the last OS error (`oserror`), the removal of the temporary files (`removeTempFiles`)
# and `xfree`. LD1 wrote the rest: the argument lists (`appendArgList`, `concatArgList`, `breakargs`, ...), the option
# parser (`parseOptions`, `dispatchFile`), the defaults (`fillDefaultOptions`), the query to Prolog
# (`getPrologOptions`), the compile and link command lines (`callprog`, `plld_compileFile`, `linkBaseExecutable`,
# `linkSharedObject`), the saved state (`createSavedState`, `createOutput`) and `main` (`plld_main`). The functions
# that C names like a function of another file (`error`, `usage`, `main`, `strdup`, `xmalloc`, ...) carry the prefix
# `plld_`.
#
# THE STATE (DIVERGES): the file-scope `static` variables of swipl-ld.c are the fields of `PlldState`, owned by the
# caller (the kernel refuses module-level mutable state: tools/lint_globals.jl); the compile-time `#define`s and
# `config.h` values are the fields of `PlldConfig`, whose defaults are the Linux values probed from the installed
# swipl-ld 10.1.20 (evidence/LD1/probe_*.txt). C's `exit(n)` is `throw(PlldExit(n))`, caught in `plld_main`, which answers
# the code. `PATH_MAX` buffers are unbounded; the buffers with a literal size in a `snprintf` (1024, 512) keep their
# size. `printf("%s", NULL)` prints `(null)`. The Windows, MSC, Cygwin, Apple, BeOS and FreeBSD branches are platform
# branches inside the written functions and are not written. `exportlibdirs` and `saveExportLib` (MSC-only in C; LEFT1) are
# written and called by nothing: their C callers are the MSC branches (`saveExportLib` has no caller in swipl-ld.c).
#
# SIGNALS (DIVERGES): Julia's runtime owns SIGINT and the memory-fault signal. `catchSignals` installs no handler: it has
# Julia throw `InterruptException` for SIGINT (`Base.exit_on_sigint(false)`), which `plld_main` gives to
# `caught_signal`; `_plld_system` ignores one while a command runs, as C's `system` does. A memory fault is Julia's.
#
# THE OUTPUT BUFFERS (DIVERGES): a C function that fills a caller's `char *` buffer and answers a pointer into it
# (`replaceExtension`, `shell_quote`, `os_path`, `quoted_name`) answers the new `String`; `shell_quote` and `os_path`
# answer the text where C answers the pointer to its end, which only the C caller's next append needs. C's fixed
# buffer size does not apply to a `String`, which grows. A C string is a Julia
# `String` taken by its bytes: `.`, `/`, `\`, quotes and the other special characters are ASCII, so a multi-byte
# character is passed through untouched; a NUL inside a `String` is not a C string and is not considered.
#
# THE COMPILE-TIME SWITCHES (DIVERGES): swipl-ld.c decides `HOST_OS_WINDOWS` and `HOST_TOOLCHAIN_MSC` when it is
# compiled; `shell_quote` takes the Windows choice as an argument, and `os_path` (which C compiles only for the MSC
# toolchain) is a function of its own. The file-scope variables `tmpfiles` and `verbose` that `removeTempFiles`
# reads are its arguments (the kernel refuses module-level mutable state: tools/lint_globals.jl), and stderr is the
# stream `io` it writes to.

# ORIGINAL (TOOLS2): swipl-ld.c's `UNQUOTED_PREFIX "\1"` and `UNQUOTED` (its first byte): an argument that starts with
# this byte is passed to the shell unquoted, the byte itself dropped.
"The byte that marks an argument to pass to the shell unquoted (swipl-ld.c `UNQUOTED`)."
const PLLD_UNQUOTED = 0x01

# PORT: swipl-ld.c oserror
"""
    oserror(errno) -> String

The message libc's `strerror` gives for the error number `errno` (swipl-ld.c, its `HAVE_STRERROR` branch). C reads
the global `errno`; the caller passes it (`Libc.errno()`).
"""
function oserror(errno::Int)::String
    return Base.Libc.strerror(errno)
end

# PORT: swipl-ld.c xfree
# DIVERGES: Julia's memory is garbage collected: there is nothing to free, `if ( mem ) free(mem)` is a no-op.
"Free `mem` if it is not NULL (swipl-ld.c): nothing to do for a garbage-collected value."
function xfree(mem)::Nothing
    return nothing
end

# PORT: swipl-ld.c file_name_extension
"""
    file_name_extension(in) -> Union{Nothing, String}

The extension of the file name `in`: the text after the last `.` that is not followed by a `/` or a backslash
(swipl-ld.c); `nothing` (C's NULL) when there is none. `"a."` has the extension `""`, `"dir.d/a"` has none.
"""
function file_name_extension(in::String)::Union{Nothing, String}
    bytes = codeunits(in)
    ext = 0
    for i in eachindex(bytes)
        if bytes[i] == UInt8('.')
            ext = i + 1
        elseif bytes[i] == UInt8('/') || bytes[i] == UInt8('\\')
            ext = 0
        end
    end

    return ext == 0 ? nothing : String(bytes[ext:end])
end

# PORT: swipl-ld.c replaceExtension
"""
    replaceExtension(base, ext) -> String

`base` with the extension of its last path component replaced by `ext`, or `.ext` added when it has none
(swipl-ld.c). A leading dot counts as the start of an extension: `".x"` becomes `".ext"`.
"""
function replaceExtension(base::String, ext::String)::String
    bytes = codeunits(base)
    e = 0
    for i in eachindex(bytes)
        if bytes[i] == UInt8('.')
            e = i
        elseif bytes[i] == UInt8('/') || bytes[i] == UInt8('\\')
            e = 0
        end
    end

    if e != 0
        buf = Vector{UInt8}(bytes[1:e])     # up to and with the last dot
    else
        buf = push!(Vector{UInt8}(bytes), UInt8('.'))
    end
    append!(buf, codeunits(ext))

    return String(buf)
end

# PORT: swipl-ld.c shell_quote
"""
    shell_quote(arg, windows) -> String

`arg` as the text to put on a shell command line (swipl-ld.c): in double quotes, with every double quote inside
preceded by a backslash, when it holds one of the characters `#`, `!`, `|`, `<`, `>`, `*`, `?`, dollar sign, single
quote or double quote; as it is otherwise. An argument that starts with `PLLD_UNQUOTED` is passed as it is, without
that byte and whatever it holds. With `windows` (swipl-ld.c's `HOST_OS_WINDOWS`) a dollar sign inside quotes is
escaped as well, as it is not special in the Windows shell. A backslash is never escaped.
"""
function shell_quote(arg::String, windows::Bool)::String
    needq = codeunits("#!|<>*?\$'\"")
    bytes = codeunits(arg)
    needquote = false

    if !isempty(bytes) && bytes[1] == PLLD_UNQUOTED
        return String(bytes[2:end])         # skip the not-quote marker
    end
    for b in bytes
        if b in needq
            needquote = true
            break
        end
    end

    if needquote
        to = UInt8[UInt8('"')]
        for b in bytes
            if b == UInt8('"') || (windows && b == UInt8('$'))
                push!(to, UInt8('\\'))
            end
            push!(to, b)
        end
        push!(to, UInt8('"'))

        return String(to)
    end

    return arg
end

# PORT: swipl-ld.c os_path
# (compiled only for HOST_TOOLCHAIN_MSC upstream; see the header)
"""
    os_path(in) -> String

`in` with every `/` written as a backslash, the Windows spelling of a path (swipl-ld.c).
"""
function os_path(in::String)::String
    bytes = collect(codeunits(in))
    for i in eachindex(bytes)
        if bytes[i] == UInt8('/')
            bytes[i] = UInt8('\\')
        end
    end

    return String(bytes)
end

# PORT: swipl-ld.c quoted_name
"""
    quoted_name(name) -> String

`name` as a Prolog atom (swipl-ld.c): as it is when it starts with a lower case letter and holds only letters,
digits and `_`; otherwise in single quotes with every single quote doubled. A backslash is not escaped, and the
empty name is two single quotes. (The `ctype` tests are the C locale's: ASCII letters.)
"""
function quoted_name(name::String)::String
    bytes = codeunits(name)
    needquote = true

    if !isempty(bytes) && bytes[1] >= UInt8('a') && bytes[1] <= UInt8('z')
        needquote = false
        for i in 2:length(bytes)
            b = bytes[i]
            if !(
                (b >= UInt8('a') && b <= UInt8('z')) ||
                (b >= UInt8('A') && b <= UInt8('Z')) ||
                (b >= UInt8('0') && b <= UInt8('9')) ||
                b == UInt8('_')
            )
                needquote = true
                break
            end
        end
    end

    if !needquote
        return name
    end

    to = UInt8[UInt8('\'')]
    for b in bytes
        if b == UInt8('\'')
            push!(to, b)
        end
        push!(to, b)
    end
    push!(to, UInt8('\''))

    return String(to)
end

# ORIGINAL (S13CCENT): `remove(3) == 0`, through `Base.Filesystem.rm` (unlink(2), or rmdir(2) for a directory).
"`remove(3)` of `path`: true when it was removed, false when the system refused."
function _plld_remove(path::String)::Bool
    try
        Base.Filesystem.rm(path)
    catch e
        e isa Base.IOError || rethrow()
        return false
    end
    return true
end

# PORT: swipl-ld.c removeTempFiles
"""
    removeTempFiles(tmpfiles, verbose, io) -> Nothing

`remove(3)` each file of `tmpfiles`, in order (swipl-ld.c); a file that is gone or cannot be removed is skipped.
With `verbose`, each removal is reported on `io` as a tab, `rm `, the file name and a newline.
"""
function removeTempFiles(tmpfiles::Vector{String}, verbose::Bool, io::IO)::Nothing
    for file in tmpfiles
        if _plld_remove(file)
            if verbose
                print(io, "\trm ", file, "\n")
            end
        end
    end

    return nothing
end

# ═══════════════════════════════════════════════════════════════════════════════════════════════
# LD1: the driver itself — the argument lists, the option parser, the defaults, the Prolog query, the compile
# and link command lines, the saved state and `main`. Everything a C `static` variable holds is a field of
# `PlldState`; everything `config.h` and the compile-time `#define`s decide is a field of `PlldConfig`.
# ═══════════════════════════════════════════════════════════════════════════════════════════════

# ORIGINAL (LD1): C's `exit(n)`. A function of swipl-ld.c that ends the process (`error(true, ...)`, `usage`,
# `exit(0)` after `--version`) throws this; `plld_main` catches it and answers the code.
"The end of the driver's process (swipl-ld.c `exit(code)`), thrown and caught in `plld_main`."
struct PlldExit <: Exception
    code::Int
end

# ORIGINAL (LD1): the compile-time constants of swipl-ld.c on the Linux toolchain (the `#define`s of its head and
# `config.h`'s C_CC, C_CXX, SO_LD, SO_EXT, SO_LDFLAGS, SO_pic, C_PLLIB, C_LIBS, C_LDFLAGS, C_CFLAGS, PLBASE, PLARCH,
# O_PLMT, O_SHARED_KERNEL). The defaults are those of the installed swipl 10.1.20 (evidence/LD1/probe_*.txt);
# `plbase` is `nothing` (PLBASE and PLHOME both undefined): the install prefix is a build-time path.
"The compile-time constants of swipl-ld.c for the Linux toolchain."
Base.@kwdef struct PlldConfig
    prog_pl::String = "swipl"                        # DEF_PROG_PL
    prog_out::String = "a.out"                       # PROG_OUT
    prog_cc::String = "/usr/bin/cc"                  # PROG_CC = C_CC
    prog_cxx::String = "/usr/bin/c++"                # PROG_CXX = C_CXX
    prog_ld::String = "/usr/bin/cc"                  # PROG_LD = C_CC
    so_ld::String = "/usr/bin/cc"                    # SO_LD = PROG_LD
    so_ext::String = "so"                            # SO_EXT
    so_ldflags::String = "-shared"                   # SO_LDFLAGS
    so_pic::Union{Nothing, String} = "-fPIC"         # SO_pic
    so_PIC::Union{Nothing, String} = nothing         # SO_PIC (undefined on the probed build)
    ext_obj::String = "o"                            # EXT_OBJ
    opt_debug::String = "-g"                         # OPT_DEBUG
    c_pllib::String = "-lswipl"                      # C_PLLIB
    c_libs::String = ""                              # C_LIBS
    c_ldflags::String = ""                           # C_LDFLAGS
    c_cflags::String = "-fPIC -pthread"              # C_CFLAGS
    plbase::Union{Nothing, String} = nothing         # PLBASE / PLHOME
    plarch::String = "x86_64-linux"                  # PLARCH
    o_plmt::Bool = true                              # O_PLMT
    o_shared_kernel::Bool = true                     # O_SHARED_KERNEL
end

# ORIGINAL (LD1): swipl-ld.c's file-scope `static` variables, owned by the caller (tools/lint_globals.jl refuses
# module-level mutable state). An `arglist` is a `Vector{String}`. A `char *` that C leaves NULL is `nothing`. The
# `int` flags the parser only sets to true or false are `Bool`; `verbose`, `fake` and `nolink` are incremented
# (`verbose++`, `fake++`, `nolink++`) and stay `Int`. `io` is C's `stderr`. Each field's default is C's initialiser.
"The state of one run of the driver: swipl-ld.c's file-scope variables."
Base.@kwdef mutable struct PlldState{IOT}
    cfg::PlldConfig = PlldConfig()
    io::IOT = stderr
    tmpfiles::Vector{String} = String[]
    ofiles::Vector{String} = String[]
    cfiles::Vector{String} = String[]
    cppfiles::Vector{String} = String[]
    plfiles::Vector{String} = String[]
    qlfiles::Vector{String} = String[]
    coptions::Vector{String} = String[]
    cppoptions::Vector{String} = String[]
    ldoptions::Vector{String} = String[]
    ploptions::Vector{String} = String[]
    libs::Vector{String} = String[]
    lastlibs::Vector{String} = String[]
    libdirs::Vector{String} = String[]
    includedirs::Vector{String} = String[]
    pllib::Union{Nothing, String} = nothing
    pllibs::String = ""                                   # static char *pllibs = ""
    pllibdir::Union{Nothing, String} = nothing
    pl::Union{Nothing, String} = nothing
    cc::Union{Nothing, String} = nothing
    cxx::Union{Nothing, String} = nothing
    ld::Union{Nothing, String} = nothing
    plld::Union{Nothing, String} = nothing
    plbase::Union{Nothing, String} = nothing
    plarch::Union{Nothing, String} = nothing
    plexe::Union{Nothing, String} = nothing
    plgoal::Union{Nothing, String} = nothing
    pltoplevel::Union{Nothing, String} = nothing
    plinitfile::Union{Nothing, String} = nothing
    plclass::Union{Nothing, String} = nothing
    plsysinit::Union{Nothing, String} = nothing
    plgoal_specified::Bool = false
    pltoplevel_specified::Bool = false
    plinitfile_specified::Bool = false
    plsysinit_specified::Bool = false
    ctmp::Union{Nothing, String} = nothing
    pltmp::Union{Nothing, String} = nothing
    out::Union{Nothing, String} = nothing
    opt_o::Bool = false
    opt_E::Bool = false
    build_defaults::Bool = false
    nostate::Bool = true                                  # static int nostate = true
    nolink::Int = 0
    nolibswipl::Bool = false
    shared::Bool = false
    soext::Union{Nothing, String} = cfg.so_ext            # static char *soext = SO_EXT
    embed_shared::Bool = false
    verbose::Int = 1                                      # static int verbose = true
    fake::Int = 0
    show_version::Bool = false
end

# ORIGINAL (LD1): the stream is a type parameter so that every `print(st.io, ...)` is a static call (the runtime-dispatch
# analysis refuses an abstract `io::IO` field).
"A fresh `PlldState` on the stream `io` (swipl-ld.c's initial values are the field defaults)."
PlldState(cfg::PlldConfig, io::IO) = PlldState(; cfg=cfg, io=io)

const PLLD_ERRMSG_ERROR = "error"
const PLLD_ERRMSG_WARNING = "warning"
const PLLD_ERRMSG_INFO = ""

# ORIGINAL (LD1): C's `printf("%s", NULL)` (glibc prints `(null)`).
_plld_cs(x::Union{Nothing, String})::String = x === nothing ? "(null)" : x

# ORIGINAL (LD1): `snprintf(buf, size, ...)` stores at most `size - 1` bytes.
function _plld_clip(s::String, size::Int)::String
    b = codeunits(s)
    return length(b) < size ? s : String(b[1:(size - 1)])
end

# ORIGINAL (LD1): C's `isspace()` in the C locale.
_plld_isspace(c::UInt8)::Bool = c == 0x20 || (0x09 <= c <= 0x0d)

# ORIGINAL (LD1): the method of tools2's `removeTempFiles` (swipl-ld.c) that reads the file-scope `tmpfiles` and
# `verbose` and stderr from the state.
"Remove the temporary files of the run (swipl-ld.c)."
removeTempFiles(st::PlldState)::Nothing =
    removeTempFiles(st.tmpfiles, st.verbose != 0, st.io)

# PORT: swipl-ld.c error as plld_error
# DIVERGES: C's `printf`-style text arguments are the already formatted `text`; `exit(1)` is `throw(PlldExit(1))`;
# `plld` and the stream are the state's.
"""
    plld_error(st, do_exit, severity, text)

Print `plld: severity: text` (or `plld: text` for an empty `severity`) and a newline on the state's stream; with
`do_exit` remove the temporary files and end the run (swipl-ld.c).
"""
function plld_error(
    st::PlldState, do_exit::Bool, severity::Union{Nothing, String}, text::String
)::Nothing
    if severity !== nothing && !isempty(severity)
        print(st.io, _plld_cs(st.plld), ": ", severity, ": ")
    else
        print(st.io, _plld_cs(st.plld), ": ")
    end
    print(st.io, text, "\n")
    if do_exit
        removeTempFiles(st)
        throw(PlldExit(1))
    end

    return nothing
end

# PORT: swipl-ld.c caught_signal
"The handler of SIGINT and the memory-fault signal: end the run with `caught signnal` (swipl-ld.c; the spelling is upstream's)."
function caught_signal(st::PlldState, sig::Int)::Nothing
    plld_error(st, true, PLLD_ERRMSG_ERROR, "caught signnal")

    return nothing
end

# ORIGINAL (LD1): a text Prolog did not give (`appendArgList(&ldoptions, pllib)` with no `PLLIB`): swipl-ld answers
# `caught signnal` (probe_17). The same answer here: the state's handler `caught_signal(st, 11)`.
function _plld_cstr(st::PlldState, s::Union{Nothing, String})::String
    if s === nothing
        caught_signal(st, 11)
    end

    return s::String
end

# PORT: swipl-ld.c xmalloc as plld_xmalloc
# DIVERGES: a block is a `Vector{UInt8}`; a failed allocation is Julia's OutOfMemoryError or ArgumentError, caught and
# reported as `error(true, ...)` does; the byte count is printed where the C format names `%zu`.
"Allocate `bytes` bytes; `nothing` (NULL) for zero bytes; end the run when the allocation fails (swipl-ld.c)."
function plld_xmalloc(st::PlldState, bytes::Int)::Union{Nothing, Vector{UInt8}}
    bytes == 0 && return nothing
    mem = try
        Vector{UInt8}(undef, bytes)
    catch e
        (e isa OutOfMemoryError || e isa ArgumentError) ? nothing : rethrow()
    end
    mem === nothing || return mem
    plld_error(st, true, PLLD_ERRMSG_ERROR, string("Could not allocate ", bytes, " bytes"))

    return nothing
end

# PORT: swipl-ld.c xrealloc as plld_xrealloc
# DIVERGES: as `plld_xmalloc`; the block is resized in place (`resize!` keeps the contents up to the smaller size).
"Resize `old` to `bytes` bytes: `nothing` for zero (freeing `old`), a new block for `old === nothing` (swipl-ld.c)."
function plld_xrealloc(
    st::PlldState, old::Union{Nothing, Vector{UInt8}}, bytes::Int
)::Union{Nothing, Vector{UInt8}}
    if bytes == 0
        xfree(old)

        return nothing
    end
    mem = try
        old === nothing ? Vector{UInt8}(undef, bytes) : resize!(old, bytes)
    catch e
        (e isa OutOfMemoryError || e isa ArgumentError) ? nothing : rethrow()
    end
    mem === nothing || return mem
    plld_error(st, true, PLLD_ERRMSG_ERROR, string("Could nnot allocate ", bytes, " bytes"))

    return nothing
end

# PORT: swipl-ld.c strdup as plld_strdup
# DIVERGES: a Julia `String` is immutable: its copy is the value itself.
"Copy of the string `in` (swipl-ld.c)."
plld_strdup(in::String)::String = in

# PORT: swipl-ld.c strndup as plld_strndup
# DIVERGES: the first `len` bytes of `in` as a `String`; `len` beyond the string is C's out-of-bounds read, here a
# BoundsError.
"The first `len` bytes of `in` as a new string (swipl-ld.c)."
function plld_strndup(in::AbstractString, len::Int)::String
    len <= 0 && return ""

    return String(codeunits(in)[1:len])
end

# PORT: swipl-ld.c appendArgList
# DIVERGES: an `arglist` is a `Vector{String}`.
"Append `arg` to the list, unless it is empty (swipl-ld.c)."
function appendArgList(list::Vector{String}, arg::String)::Nothing
    if !isempty(arg)
        push!(list, arg)
    end

    return nothing
end

# PORT: swipl-ld.c prependArgList
"Put `arg` first in the list; an empty `arg` is stored as well (swipl-ld.c)."
function prependArgList(list::Vector{String}, arg::String)::Nothing
    pushfirst!(list, arg)

    return nothing
end

# PORT: swipl-ld.c concatArgList
# DIVERGES: C builds each argument in a 1024-byte buffer after the marker byte (`snprintf(buf+1, sizeof buf-1, ...)`
# keeps 1022 bytes of it): kept.
"""
    concatArgList(to, prefix, from)

Append each entry of `from` to `to` as the unquoted-marker byte, `prefix` and the entry; an entry that holds a blank
is put in double quotes after the prefix (swipl-ld.c).
"""
function concatArgList(to::Vector{String}, prefix::String, from::Vector{String})::Nothing
    for item in from
        s = ' ' in item ? string(prefix, '"', item, '"') : string(prefix, item)
        appendArgList(to, string(Char(PLLD_UNQUOTED), _plld_clip(s, 1023)))
    end

    return nothing
end

# PORT: swipl-ld.c breakargs
# DIVERGES: the arguments are the answered vector (C fills a caller's `char *argv[256]` and answers the count).
"""
    breakargs(line) -> Vector{String}

Split `line` at white space; an argument that starts with a double quote and has a closing one is what lies between
the quotes (it may be empty); a quote without its closing quote starts an ordinary argument (swipl-ld.c).
"""
function breakargs(line::String)::Vector{String}
    b = codeunits(line)
    n = length(b)
    i = 1
    argv = String[]
    while i <= n
        while i <= n && _plld_isspace(b[i])
            i += 1
        end

        if i <= n && b[i] == UInt8('"')             # Windows-95 quoted arguments
            start = i + 1
            e = start
            while e <= n && b[e] != UInt8('"')
                e += 1
            end
            if e <= n
                push!(argv, plld_strndup(SubString(line, start), e - start))
                i = e + 1
                continue
            end
        end

        if i <= n
            start = i
            while i <= n && !_plld_isspace(b[i])
                i += 1
            end
            push!(argv, plld_strndup(SubString(line, start), i - start))
        end
    end

    return argv
end

# PORT: swipl-ld.c addOptionString
"Parse the options of the text `s` as if they were on the command line (swipl-ld.c)."
function addOptionString(st::PlldState, s::String)::Nothing
    parseOptions(st, breakargs(s))

    return nothing
end

# PORT: swipl-ld.c appendOptions
# DIVERGES: C's `tmp[1024]` is not a limit here. The empty `from` has no separator byte: nothing
# is appended.
"""
    appendOptions(args, from)

Append the pieces of `from` to `args`: its first byte is the separator, the rest is split at it and empty pieces are
dropped (swipl-ld.c).
"""
function appendOptions(args::Vector{String}, from::String)::Nothing
    b = codeunits(from)
    n = length(b)
    n == 0 && return nothing
    sep = b[1]
    i = 2
    while i <= n
        f = i
        while i <= n && b[i] != sep
            i += 1
        end
        if i > f
            appendArgList(args, String(b[f:(i - 1)]))
        end
        if i <= n && b[i] == sep
            i += 1
        end
    end

    return nothing
end

# PORT: swipl-ld.c ensureOption
"Append `opt` to the list unless the list holds it already (swipl-ld.c)."
function ensureOption(args::Vector{String}, opt::String)::Nothing
    for a in args
        a == opt && return nothing
    end
    appendArgList(args, opt)

    return nothing
end

# PORT: swipl-ld.c copyArgList
"A copy of the list (swipl-ld.c)."
copyArgList(in::Vector{String})::Vector{String} = copy(in)

# PORT: swipl-ld.c freeArgList
# DIVERGES: Julia's memory is garbage collected: nothing to free.
"Free the list and its entries (swipl-ld.c): nothing to do for a garbage-collected value."
function freeArgList(l::Vector{String})::Nothing
    return nothing
end

# PORT: swipl-ld.c dispatchFile
# DIVERGES: the table `extdefs` is built from the state's lists on each call. C's second branch (a file with the
# shared-object extension) tests `d->list` after the loop, where `d` is the table's terminating entry: its list is
# NULL, so the `-nostate` adjustment of that branch never runs; kept.
"""
    dispatchFile(st, name) -> Bool

Put the file `name` on the list its extension names (`o`, `a`, `c`, `cpp`, `cxx`, `cc`, `C`, `pl`, `qlf`; a file of
the shared-object extension goes to the libraries) and answer true; false when the extension is none of them. A Prolog
or Quick Load File switches the driver to making a state, with the warning `-nostate ignored` when it asked for none
(swipl-ld.c).
"""
function dispatchFile(st::PlldState, name::String)::Bool
    ext = file_name_extension(name)
    if ext !== nothing
        extdefs = (
            (st.cfg.ext_obj, st.ofiles),
            ("a", st.libs),
            ("c", st.cfiles),
            ("cpp", st.cppfiles),
            ("cxx", st.cppfiles),
            ("cc", st.cppfiles),
            ("C", st.cppfiles),
            ("pl", st.plfiles),
            ("qlf", st.qlfiles)
        )
        for (e, list) in extdefs
            if e == ext
                if list === st.plfiles || list === st.qlfiles
                    if st.nostate
                        plld_error(st, false, PLLD_ERRMSG_WARNING, "-nostate ignored")
                    end
                    st.nostate = false
                end
                appendArgList(list, name)

                return true
            end
        end
        if st.soext !== nothing && st.soext == ext
            appendArgList(st.libs, name)

            return true
        end
    end

    return false
end

const PLLD_USAGE_1 = "SWI-Prolog linker utility\nswipl-ld comes with ABSOLUTELY NO WARRANTY. This is free software,\nand you are welcome to redistribute it under certain conditions.\nPlease visit http://www.swi-prolog.org for details.\n\nusage: "
const PLLD_USAGE_2 = " -help\n       "
const PLLD_USAGE_3 = " [options] inputfile ...\n       "
const PLLD_USAGE_4 = " -shared -o out inputfile ...\n\noptions:\n       -o out           define output file\n\n       -v               verbose\n       -f               fake (do not run any commands)\n       -g               Compile/link for debugging\n       --version        for GCC: run gcc --version\n\n       -pl prolog       Prolog to use\n       -ld linker       link editor to use\n       -cc compiler     compiler for C source files\n       -c++ compiler    compiler for C++ source files\n\n       -c               only compile C/C++ files, do not link\n       -S               emit assembler, do not link\n       -E               only run preprocessor, do not link\n       -build-defaults  use default parameters, don't ask Prolog\n       -nostate         just relink the kernel\n       -state           add a Prolog saved state\n       -nolibswipl      do not link with -lswipl\n       -shared          create target for small load_foreign_library/2\n       -SHARED          create target for large load_foreign_library/2\n       -embed-shared    embed Prolog in a shared object/DLL\n       -fpic            compile small position-independent code\n       -fPIC            compile large position-independent code\n\n       -pl-options,...  Add options for Prolog\n       -ld-options,...  Add options for linker\n       -cc-options,...  Add options for C/C++-compiler\n       -F base          Load\tswi(base.rc)\n       -goal goal       (Prolog) entry point\n       -toplevel goal   (Prolog) abort toplevel goal\n       -initfile file   (Prolog) profile file to load\n       -class class     {runtime,kernel,development}\n\n       -O*              Optimization passed to compiler\n       -Wl,*            Options passed to linker\n       -W*              Warning options passed to compiler\n\n       -Dmacro          Define macro (C/C++)\n       -Umacro          Undefine macro (C/C++)\n       -Iincludedir     Include directory (C/C++)\n       -Llibdir         Library directory (C/C++ link)\n       -llib            library (C/C++)\n"

# PORT: swipl-ld.c usage as plld_usage
# DIVERGES: `exit(1)` is `throw(PlldExit(1))`; the Windows lines (`-dll`) are not part of the Linux text.
"Print the usage text on the state's stream and end the run with code 1 (swipl-ld.c)."
function plld_usage(st::PlldState)::Nothing
    p = _plld_cs(st.plld)
    print(
        st.io, PLLD_USAGE_1, p, PLLD_USAGE_2, p, PLLD_USAGE_3, p, PLLD_USAGE_4
    )
    throw(PlldExit(1))
end

# PORT: swipl-ld.c parseOptions
# DIVERGES: C walks `argc`/`argv` and moves both for an option's value; here `i` is the index. `usage()` throws.
"""
    parseOptions(st, argv)

Parse the options and files of `argv` into the state (swipl-ld.c): an option that takes a value and has none ends the
run with the usage text; an option it does not know is a warning.
"""
function parseOptions(st::PlldState, argv::Vector{String})::Nothing
    cfg = st.cfg
    n = length(argv)
    i = 1
    while i <= n
        opt = argv[i]
        if dispatchFile(st, opt)
            i += 1
            continue
        end

        if opt == "-help" || opt == "--help"
            plld_usage(st)
        elseif opt == "-v"
            st.verbose += 1
        elseif opt == "--version"
            appendArgList(st.coptions, opt)
            appendArgList(st.cppoptions, opt)
            st.show_version = true
        elseif opt == "-f"
            st.fake += 1
        elseif opt == "-c"
            st.nolink += 1
        elseif opt == "-S"
            st.nolink += 1
            appendArgList(st.coptions, opt)
            appendArgList(st.cppoptions, opt)
        elseif opt == "-E"
            st.nolink += 1
            st.opt_E = true
            appendArgList(st.coptions, opt)
            appendArgList(st.cppoptions, opt)
        elseif opt == "-g"
            appendArgList(st.coptions, cfg.opt_debug)
            appendArgList(st.cppoptions, cfg.opt_debug)
            appendArgList(st.ldoptions, cfg.opt_debug)
        elseif startswith(opt, "-pg")
            appendArgList(st.coptions, opt)
            appendArgList(st.cppoptions, opt)
        elseif opt == "-g3"
            appendArgList(st.coptions, opt)
            appendArgList(st.cppoptions, opt)
        elseif startswith(opt, "gdwarf-")
            appendArgList(st.coptions, opt)
            appendArgList(st.cppoptions, opt)
        elseif startswith(opt, "-O")
            appendArgList(st.coptions, opt)
            appendArgList(st.cppoptions, opt)
        elseif startswith(opt, "-Wl,")
            appendArgList(st.ldoptions, opt)
        elseif startswith(opt, "-W")
            appendArgList(st.coptions, opt)
            appendArgList(st.cppoptions, opt)
        elseif opt == "-build-defaults"
            st.build_defaults = true
        elseif opt == "-nostate"
            st.nostate = true
        elseif opt == "-state"
            st.nostate = false
        elseif opt == "-nolibswipl"
            st.nolibswipl = true
        elseif opt == "-dll" || opt == "-embed-shared"
            st.embed_shared = true
            if cfg.so_pic !== nothing
                appendArgList(st.coptions, cfg.so_pic)
                appendArgList(st.cppoptions, cfg.so_pic)
            end
        elseif opt == "-shared"
            st.shared = true
            if !st.nostate
                plld_error(st, false, PLLD_ERRMSG_WARNING, "-state ignored")
            end
            st.nostate = true
            if cfg.so_pic !== nothing
                appendArgList(st.coptions, cfg.so_pic)
                appendArgList(st.cppoptions, cfg.so_pic)
            end
        elseif opt == "-SHARED"
            st.shared = true
            if !st.nostate
                plld_error(st, false, PLLD_ERRMSG_WARNING, "-state ignored")
            end
            st.nostate = true
            if cfg.so_PIC !== nothing
                appendArgList(st.coptions, cfg.so_PIC)
                appendArgList(st.cppoptions, cfg.so_PIC)
            elseif cfg.so_pic !== nothing
                appendArgList(st.coptions, cfg.so_pic)
                appendArgList(st.cppoptions, cfg.so_pic)
            end
        elseif opt == "-fpic"
            if cfg.so_pic !== nothing
                appendArgList(st.coptions, cfg.so_pic)
                appendArgList(st.cppoptions, cfg.so_pic)
            end
        elseif opt == "-fPIC"
            if cfg.so_PIC !== nothing
                appendArgList(st.coptions, cfg.so_PIC)
                appendArgList(st.cppoptions, cfg.so_PIC)
            end
        elseif opt == "-o"
            if i < n
                st.out = argv[i + 1]
                st.opt_o = true
                i += 1
            else
                plld_usage(st)
            end
        elseif opt == "-goal"
            if i < n
                st.plgoal = argv[i + 1]
                i += 1
                st.plgoal_specified = true
            else
                plld_usage(st)
            end
        elseif opt == "-toplevel"
            if i < n
                st.pltoplevel = argv[i + 1]
                i += 1
                st.pltoplevel_specified = true
            else
                plld_usage(st)
            end
        elseif opt == "-initfile"
            if i < n
                st.plinitfile = argv[i + 1]
                i += 1
                st.plinitfile_specified = true
            else
                plld_usage(st)
            end
        elseif opt == "-F"
            if i < n
                st.plsysinit = argv[i + 1]
                i += 1
                st.plsysinit_specified = true
            else
                plld_usage(st)
            end
        elseif opt == "-class"
            if i < n
                st.plclass = argv[i + 1]
                if st.plclass != "runtime" && st.plclass != "kernel" &&
                    st.plclass != "development"
                    plld_usage(st)
                end
                i += 1
            else
                plld_usage(st)
            end
        elseif opt == "-pl"
            if i < n
                st.pl = argv[i + 1]
                i += 1
            else
                plld_usage(st)
            end
        elseif opt == "-cc"
            if i < n
                st.cc = argv[i + 1]
                i += 1
            else
                plld_usage(st)
            end
        elseif opt == "-c++"
            if i < n
                st.cxx = argv[i + 1]
                i += 1
            else
                plld_usage(st)
            end
        elseif opt == "-ld"
            if i < n
                st.ld = argv[i + 1]
                i += 1
            else
                plld_usage(st)
            end
        elseif startswith(opt, "-cc-options")
            appendOptions(st.coptions, opt[(1 + ncodeunits("-cc-options")):end])
            appendOptions(st.cppoptions, opt[(1 + ncodeunits("-cc-options")):end])
        elseif startswith(opt, "-ld-options")
            appendOptions(st.ldoptions, opt[(1 + ncodeunits("-ld-options")):end])
        elseif startswith(opt, "-pl-options")
            appendOptions(st.ploptions, opt[(1 + ncodeunits("-pl-options")):end])
        elseif startswith(opt, "-I")
            appendArgList(st.includedirs, opt[3:end])
        elseif startswith(opt, "-D")
            appendArgList(st.coptions, opt)
            appendArgList(st.cppoptions, opt)
        elseif startswith(opt, "-U")
            appendArgList(st.coptions, opt)
            appendArgList(st.cppoptions, opt)
        elseif startswith(opt, "-L")
            appendArgList(st.libdirs, opt[3:end])
        elseif opt == "-lccmalloc"
            appendArgList(st.lastlibs, opt)
        elseif startswith(opt, "-l")
            appendArgList(st.libs, opt)
        else
            plld_error(st, false, PLLD_ERRMSG_WARNING, string("Unknown option: ", opt))
        end
        i += 1
    end

    return nothing
end

# PORT: swipl-ld.c defaultProgram
# DIVERGES: C stores through a `char **`; here the answer is the slot's new value: `store` when set, else `def`.
"The value of the program slot `store`, `def` when it is not set (swipl-ld.c)."
function defaultProgram(store::Union{Nothing, String}, def::String)::String
    return store === nothing ? plld_strdup(def) : store
end

# PORT: swipl-ld.c defaultPath
# DIVERGES: as `defaultProgram`.
"The value of the path slot `store`; when it is not set `def` without its terminating slashes (one is kept) (swipl-ld.c)."
function defaultPath(store::Union{Nothing, String}, def::String)::String
    store === nothing || return store
    b = codeunits(def)
    e = length(b)
    while e > 1 && b[e] == UInt8('/')           # strip terminating /'s
        e -= 1
    end

    return String(b[1:e])
end

# PORT: swipl-ld.c tmpPath
# DIVERGES: as `defaultProgram`; the process id is `Libc.getpid()`.
"The value of the slot `store`; when it is not set `base` followed by the process id (swipl-ld.c)."
function tmpPath(store::Union{Nothing, String}, base::String)::String
    store === nothing || return store

    return string(base, Libc.getpid())
end

# PORT: swipl-ld.c setLibDir
# DIVERGES: only the `-Wl,-rpath=` form (the Linux one; the Apple form is a platform branch).
"Make `libdir` the library directory of Prolog: a `-L` directory and the run path of the target (swipl-ld.c)."
function setLibDir(st::PlldState, libdir::String)::Nothing
    st.pllibdir = plld_strdup(libdir)
    appendArgList(st.libdirs, libdir)
    appendArgList(st.ldoptions, string("-Wl,-rpath=", libdir))

    return nothing
end

# PORT: swipl-ld.c fillDefaultOptions
# DIVERGES: the Windows, MSC and Cygwin branches are platform branches, not written; `error(true, ...)` throws.
"""
    fillDefaultOptions(st)

Fill what the command line and Prolog left open: compilers, linker (the C++ compiler when C++ files are compiled with
the C compiler's name), temporary and output names, the saved state's goal, toplevel and files, the library and include
directories and the `_SWIPL_HOME` definition (swipl-ld.c).
"""
function fillDefaultOptions(st::PlldState)::Nothing
    cfg = st.cfg
    defcxx = cfg.prog_cxx

    st.cc = defaultProgram(st.cc, cfg.prog_cc)
    if st.cc == "gcc"                           # TBD: MINGW
        defcxx = "g++"
    end
    st.cxx = defaultProgram(st.cxx, defcxx)

    if st.ld === nothing                        # not specified
        st.ld = st.shared ? cfg.so_ld : cfg.prog_ld
        if !isempty(st.cppfiles) && st.ld == st.cc
            st.ld = st.cxx
        end
    end

    st.ctmp = tmpPath(st.ctmp, "ctmp-")
    st.pltmp = tmpPath(st.pltmp, "pltmp-")
    if st.shared && st.out === nothing && st.nolink == 0
        plld_error(
            st, true, PLLD_ERRMSG_ERROR, "\"-o out\" required for linking shared object"
        )
    end
    st.out = defaultPath(st.out, cfg.prog_out)

    st.plgoal = defaultProgram(st.plgoal, "version")
    st.pltoplevel = defaultProgram(st.pltoplevel, "prolog")
    st.plinitfile = defaultProgram(st.plinitfile, "none")
    st.plsysinit = defaultProgram(st.plsysinit, "none")

    if st.pllibdir === nothing
        prependArgList(
            st.libdirs,
            _plld_clip(string(_plld_cs(st.plbase), "/lib/", _plld_cs(st.plarch)), 1024)
        )
    end
    prependArgList(
        st.includedirs, _plld_clip(string(_plld_cs(st.plbase), "/include"), 1024)
    )
    tmp = _plld_clip(string("-D_SWIPL_HOME=", _plld_cs(st.plbase)), 1024)
    ensureOption(st.coptions, tmp)
    ensureOption(st.cppoptions, tmp)

    return nothing
end

# ORIGINAL (LD1): the `sscanf(buf, "%[^=]=%[^;\n]", name, value) == 2` of getPrologOptions: the name is the one or
# more bytes before the first `=`, the value the one or more bytes after it up to a `;` or newline; `nothing` when
# either is empty or there is no `=`.
function _plld_scan_variable(buf::String)::Union{Nothing, Tuple{String, String}}
    b = codeunits(buf)
    eq = findfirst(==(UInt8('=')), b)
    (eq === nothing || eq == 1) && return nothing
    e = eq + 1
    while e <= length(b) && b[e] != UInt8(';') && b[e] != UInt8('\n')
        e += 1
    end
    e == eq + 1 && return nothing

    return (String(b[1:(eq - 1)]), String(b[(eq + 1):(e - 1)]))
end

# ORIGINAL (LD1): the quote handling of getPrologOptions: a value that starts with a double quote is the text up to
# the next double quote (or the end) without its trailing white space; any other value is as it is.
function _plld_unquote_value(value::String)::String
    b = codeunits(value)
    if !isempty(b) && b[1] == UInt8('"')
        e = 2
        while e <= length(b) && b[e] != UInt8('"')
            e += 1
        end
        while e > 2 && _plld_isspace(b[e - 1])
            e -= 1
        end

        return String(b[2:(e - 1)])
    end

    return value
end

# PORT: swipl-ld.c getPrologOptions
# DIVERGES: `popen(3)` is `/bin/sh -c` read through a pipe; a line is read whole (C's `fgets` buffer holds 1023
# bytes); `error(true, ...)` throws; the `_THREAD_SAFE` (FreeBSD) definitions are a platform branch, not written.
"""
    getPrologOptions(st)

Run `pl --dump-runtime-variables` and take the compiler, home, architecture, libraries, flags, shared-object
extension and thread support from its `NAME="value";` lines (swipl-ld.c); a line it cannot parse is a warning; then
set the path of the Prolog executable.
"""
function getPrologOptions(st::PlldState)::Nothing
    cfg = st.cfg
    cmd = _plld_clip(string(_plld_cs(st.pl), " --dump-runtime-variables"), 512)

    if st.verbose != 0
        print(st.io, "\teval `", cmd, "`\n")
    end

    fd = try
        open(Cmd(["/bin/sh", "-c", cmd]), "r")
    catch e
        e isa Base.IOError || rethrow()
        plld_error(
            st, true, PLLD_ERRMSG_ERROR,
            string("failed to run ", cmd, ": ", oserror(Int(-e.code)))
        )
        nothing
    end
    fd === nothing && return nothing

    while !eof(fd)
        buf = readline(fd; keep=true)
        nv = _plld_scan_variable(buf)
        if nv !== nothing
            name, value = nv
            v = _plld_unquote_value(value)
            if name == "CC"
                st.cc = defaultProgram(st.cc, v)
            elseif name == "PLBASE"
                st.plbase = defaultPath(st.plbase, v)
            elseif name == "PLARCH"
                st.plarch = defaultPath(st.plarch, v)
            elseif name == "PLLIBS"                 # Always required.
                st.pllibs = plld_strdup(v)
            elseif name == "PLLIBDIR"
                setLibDir(st, v)
            elseif name == "PLLIB"
                st.pllib = defaultProgram(st.pllib, v)
            elseif name == "PLLDFLAGS"
                appendArgList(st.ldoptions, v)
            elseif name == "PLCFLAGS"
                appendArgList(st.coptions, v)
                appendArgList(st.cppoptions, v)
            elseif name == "PLSOEXT"
                st.soext = plld_strdup(v)
            elseif name == "PLTHREADS" && v == "yes"
                ensureOption(st.coptions, "-D_REENTRANT")
                ensureOption(st.cppoptions, "-D_REENTRANT")
            else
                continue
            end

            if st.verbose != 0
                print(st.io, "\t\t", name, "=\"", v, "\"\n")
            end
        else
            plld_error(
                st, false, PLLD_ERRMSG_WARNING, string("Unparsed Prolog option: ", buf)
            )
        end
    end

    wait(fd)

    buf = string(_plld_cs(st.plbase), "/bin/", _plld_cs(st.plarch), "/", cfg.prog_pl)
    st.plexe = defaultPath(st.plexe, buf)

    return nothing
end

# ORIGINAL (LD1): C's `system(cmd)`: the command text runs in `/bin/sh -c`; the answer is the wait status (the exit
# code times 256, or the signal number).
# `system(3)` ignores SIGINT in the caller while the command runs: an `InterruptException` in the wait is dropped and the
# wait goes on; the command, in the same process group, gets a terminal's SIGINT itself.
function _plld_system(st::PlldState, cmd::String)::Int
    flush(st.io)
    p = run(
        ignorestatus(Cmd(["/bin/sh", "-c", cmd])), RawFD(0), RawFD(1), RawFD(2); wait=false
    )
    while true
        try
            wait(p)
            break
        catch e
            e isa InterruptException || rethrow()
        end
    end

    return p.termsignal != 0 ? Int(p.termsignal) : Int(p.exitcode) << 8
end

# PORT: swipl-ld.c callprog
# DIVERGES: the command is built in a `String` (C's `cmd[10240]` is a fixed buffer); `error(true, ...)` throws.
"""
    callprog(st, ld, args)

Run `ld` with `args`, each shell-quoted, through the shell; unless `fake`. With `verbose` the command is shown. A
status other than 0 ends the run with `return code N from: command` (swipl-ld.c).
"""
function callprog(st::PlldState, ld::String, args::Vector{String})::Nothing
    cmd = IOBuffer()
    print(cmd, ld)
    for a in args
        print(cmd, ' ', shell_quote(a, false))
    end
    text = String(take!(cmd))

    if st.verbose != 0
        print(st.io, "\t", text, "\n")
    end

    if st.fake == 0
        status = _plld_system(st, text)
        if status != 0
            plld_error(
                st, true, PLLD_ERRMSG_ERROR, string("return code ", status, " from: ", text)
            )
        end
    end

    return nothing
end

# PORT: swipl-ld.c compileFile as plld_compileFile
# DIVERGES: C's `ofile[PATH_MAX]` is not a limit here.
"""
    plld_compileFile(st, compiler, options, cfile)

Compile `cfile` with `compiler` and a copy of `options`: `-c` (not with `-E`), `-D__SWI_PROLOG__`,
`-D__SWI_EMBEDDED__` (not when making a shared object), the include directories, `-o` and the object file (the output
name with `-c -o`, else the file's name with the extension `o`), then the file; the object file is put on the object
list and, when linking, on the temporary files (swipl-ld.c).
"""
function plld_compileFile(
    st::PlldState, compiler::String, options::Vector{String}, cfile::String
)::Nothing
    args = copyArgList(options)

    if st.opt_o && st.nolink != 0
        ofile = st.out::String
    else
        ofile = cfile
        ext = file_name_extension(ofile)
        if ext !== nothing
            ofile = string(
                String(codeunits(ofile)[1:(ncodeunits(ofile) - ncodeunits(ext))]),
                st.cfg.ext_obj
            )
        end
    end

    if !st.opt_E
        prependArgList(args, "-c")
    end
    appendArgList(args, "-D__SWI_PROLOG__")
    if !st.shared
        appendArgList(args, "-D__SWI_EMBEDDED__")
    end
    concatArgList(args, "-I", st.includedirs)

    if st.opt_o || !st.opt_E
        appendArgList(args, "-o")
        appendArgList(args, ofile)
    end
    appendArgList(args, cfile)

    callprog(st, compiler, args)
    appendArgList(st.ofiles, ofile)
    if st.nolink == 0
        appendArgList(st.tmpfiles, ofile)
    end
    freeArgList(args)

    return nothing
end

# PORT: swipl-ld.c compileObjectFiles
"Compile the C files with the C compiler and the C++ files with the C++ compiler (swipl-ld.c)."
function compileObjectFiles(st::PlldState)::Nothing
    for f in copy(st.cfiles)
        plld_compileFile(st, st.cc::String, st.coptions, f)
    end
    for f in copy(st.cppfiles)
        plld_compileFile(st, st.cxx::String, st.cppoptions, f)
    end

    return nothing
end

# PORT: swipl-ld.c exportlibdirs
# DIVERGES: C compiles it only for HOST_TOOLCHAIN_MSC and calls it from the MSC branches of linkBaseExecutable and
# linkSharedObject, which are not written: nothing here calls it. C's `tmp[10240]` is not a limit here; `putenv(strdup(tmp))`
# is `ENV["LIB"] = value`.
"""
    exportlibdirs(st)

Put the library directories on the `LIB` environment variable of the MSC linker (swipl-ld.c): each `-L` directory in
Windows spelling (`os_path`) and a `;` after it, then the old value of `LIB` when there is one; with `verbose` the new
setting is shown as a tab and `LIB=` and the value on the stream.
"""
function exportlibdirs(st::PlldState)::Nothing
    buf = IOBuffer()
    for dir in st.libdirs
        print(buf, os_path(dir), ';')
    end
    old = get(ENV, "LIB", nothing)
    if old !== nothing
        print(buf, old)
    end
    value = String(take!(buf))

    if st.verbose != 0
        print(st.io, "\tLIB=", value, "\n")
    end

    ENV["LIB"] = value

    return nothing
end

# PORT: swipl-ld.c linkBaseExecutable
# DIVERGES: the MSC branches (and the `/out:` form) are platform branches, not written.
"""
    linkBaseExecutable(st)

Link the executable: the output name as `-o`, the object files, the `-L` directories, the Prolog library (and its
required libraries) unless `-nolibswipl`, the libraries and the last libraries; with `-embed-shared` a shared
object is linked instead (swipl-ld.c).
"""
function linkBaseExecutable(st::PlldState)::Nothing
    cout = st.out::String

    if st.embed_shared
        linkSharedObject(st)

        return nothing
    end

    prependArgList(st.ldoptions, cout)
    prependArgList(st.ldoptions, "-o")                  # -o ctmp
    concatArgList(st.ldoptions, "", st.ofiles)          # object files
    concatArgList(st.ldoptions, "-L", st.libdirs)       # library directories
    if !st.nolibswipl
        appendArgList(st.ldoptions, _plld_cstr(st, st.pllib))   # -lswipl
        addOptionString(st, st.pllibs)
    end
    concatArgList(st.ldoptions, "", st.libs)            # libraries
    concatArgList(st.ldoptions, "", st.lastlibs)        # libraries

    callprog(st, st.ld::String, st.ldoptions)

    return nothing
end

# PORT: swipl-ld.c linkSharedObject
# DIVERGES: the MSC, Cygwin and BeOS branches are platform branches, not written; SO_FORMAT_LDFLAGS is not defined on the
# probed build.
"""
    linkSharedObject(st)

Link a shared object: the output name (given the shared-object extension when it has none) as `-o`, the shared-object
flag, the object files, the `-L` directories, the libraries, the Prolog library unless `-nolibswipl` (when the kernel is
shared) and the last libraries (swipl-ld.c).
"""
function linkSharedObject(st::PlldState)::Nothing
    cfg = st.cfg
    out = st.out::String

    if st.soext === nothing
        st.soext = cfg.so_ext
    end

    if file_name_extension(out) !== nothing
        soout = out
    else
        soout = replaceExtension(out, st.soext::String)
    end

    prependArgList(st.ldoptions, cfg.so_ldflags)
    prependArgList(st.ldoptions, soout)
    prependArgList(st.ldoptions, "-o")                  # -o ctmp
    concatArgList(st.ldoptions, "", st.ofiles)          # object files
    concatArgList(st.ldoptions, "-L", st.libdirs)       # library directories
    concatArgList(st.ldoptions, "", st.libs)            # libraries
    if !cfg.o_shared_kernel || !st.nolibswipl
        appendArgList(st.ldoptions, _plld_cstr(st, st.pllib))   # -lswipl
    end
    concatArgList(st.ldoptions, "", st.lastlibs)        # libraries

    callprog(st, st.ld::String, st.ldoptions)

    return nothing
end

# PORT: swipl-ld.c put_pl_option
# DIVERGES: the answer is the text `name=value` (C appends to a buffer and answers the pointer to its end).
"The Prolog option `name=value`, the value quoted as an atom when it needs it (swipl-ld.c)."
function put_pl_option(name::String, value::String)::String
    return string(name, "=", quoted_name(value))
end

# PORT: swipl-ld.c createSavedState
# DIVERGES: C builds the goal in a `buf[1024]` without a limit check; kept without a limit. No comma separates the
# last Prolog file from the first Quick Load File (C writes it only for an index above 0 within each list).
"""
    createSavedState(st)

Run Prolog to consult the Prolog and Quick Load Files and `qsave_program/2` the state to the temporary file
(`goal`, `toplevel`, `init_file` and, if given, `class`); the temporary file goes on the list to remove (swipl-ld.c).
"""
function createSavedState(st::PlldState)::Nothing
    pltmp = st.pltmp::String
    buf = IOBuffer()

    print(buf, "consult([")
    for (n, f) in enumerate(st.plfiles)
        n > 1 && print(buf, ',')
        print(buf, quoted_name(f))
    end
    for (n, f) in enumerate(st.qlfiles)
        n > 1 && print(buf, ',')
        print(buf, quoted_name(f))
    end
    print(buf, "]),qsave_program(")
    print(buf, quoted_name(pltmp))
    print(buf, ",[")
    print(buf, put_pl_option("goal", st.plgoal::String))
    print(buf, ',')
    print(buf, put_pl_option("toplevel", st.pltoplevel::String))
    print(buf, ',')
    print(buf, put_pl_option("init_file", st.plinitfile::String))
    plclass = st.plclass
    if plclass !== nothing
        print(buf, ',')
        print(buf, put_pl_option("class", plclass))
    end
    print(buf, "])")

    appendArgList(st.ploptions, "-f")
    appendArgList(st.ploptions, "none")
    appendArgList(st.ploptions, "-F")
    appendArgList(st.ploptions, st.plsysinit::String)
    appendArgList(st.ploptions, "-g")
    appendArgList(st.ploptions, "true")
    appendArgList(st.ploptions, "-t")
    appendArgList(st.ploptions, String(take!(buf)))
    appendArgList(st.tmpfiles, pltmp)

    callprog(st, st.pl::String, st.ploptions)

    return nothing
end

# PORT: swipl-ld.c copy_fd
# DIVERGES: `error(true, ...)` throws. As upstream, a partial `write` is followed by a write from the start of the buffer.
"""
    copy_fd(st, i, o)

Copy the file descriptor `i` to `o` in blocks of 8192 bytes; a failed read or write ends the run with the OS error
(swipl-ld.c).
"""
function copy_fd(st::PlldState, i::Cint, o::Cint)::Nothing
    buf = Vector{UInt8}(undef, 8192)
    n = 0
    while true
        n = Int(ccall((:read, LIBC), Cssize_t, (Cint, Ptr{UInt8}, Csize_t), i, buf, 8192))
        n > 0 || break
        while n > 0
            n2 = Int(
                ccall((:write, LIBC), Cssize_t, (Cint, Ptr{UInt8}, Csize_t), o, buf, n)
            )
            if n2 > 0
                n -= n2
            else
                plld_error(
                    st, true, PLLD_ERRMSG_ERROR,
                    string("write failed: ", oserror(Int(Libc.errno())))
                )
            end
        end
    end

    if n < 0
        plld_error(
            st, true, PLLD_ERRMSG_ERROR, string("read failed: ", oserror(Int(Libc.errno())))
        )
    end

    return nothing
end

# ORIGINAL (LD1): the descriptor number of an open file (the RawFD's number, as src/os/pl-files.jl's `Sfdopen` call takes it).
_plld_fd(f::Base.Filesystem.File)::Cint = Base.cconvert(Cint, f.handle)

# ORIGINAL (LD1): `open(2)` of swipl-ld.c's createOutput: the file, or the errno.
function _plld_open(
    path::String, flags::Integer, mode::Integer
)::Union{Base.Filesystem.File, Int}
    return try
        Base.Filesystem.open(path, flags, mode)
    catch e
        e isa Base.IOError || rethrow()
        Int(-e.code)
    end
end

# PORT: swipl-ld.c saveExportLib
# DIVERGES: C compiles it only for HOST_TOOLCHAIN_MSC and nothing in swipl-ld.c calls it; nothing here does. `error(true, ...)`
# throws; a `ctmp` or `out` that is not set goes through `_plld_cstr`.
"""
    saveExportLib(st)

Rename the export library the MSC linker wrote next to the temporary file (`ctmp` with the extension `lib`) to `out` with
the extension `lib` (swipl-ld.c). With `verbose` the `ren` command is shown; with `fake` nothing is renamed; a failed
`rename(2)` ends the run with `Could not rename export lib OLD to NEW: reason`.
"""
function saveExportLib(st::PlldState)::Nothing
    ilib = replaceExtension(_plld_cstr(st, st.ctmp), "lib")
    olib = replaceExtension(_plld_cstr(st, st.out), "lib")

    if st.verbose != 0
        print(st.io, "\tren \"", ilib, "\" \"", olib, "\"\n")
    end

    if st.fake == 0
        try
            Base.Filesystem.rename(ilib, olib)          # rename(2)
        catch e
            e isa Base.IOError || rethrow()
            plld_error(
                st, true, PLLD_ERRMSG_ERROR,
                string(
                    "Could not rename export lib ",
                    ilib,
                    " to ",
                    olib,
                    ": ",
                    oserror(Int(-e.code))
                )
            )
        end
    end

    return nothing
end

# PORT: swipl-ld.c createOutput
# DIVERGES: `error(true, ...)` throws; `fchmod` (the HAVE_FCHMOD branch) is the one written.
"""
    createOutput(st)

Append the saved state to the executable and make it executable: open `out` for writing at its end, copy the state's
temporary file to it and `fchmod` to 0777 without the umask. With `verbose` the `cat` and `chmod` commands are shown;
with `fake` nothing is done (swipl-ld.c).
"""
function createOutput(st::PlldState)::Nothing
    out = st.out::String
    pltmp = st.pltmp::String
    ofile = nothing

    if st.verbose != 0
        print(st.io, "\tcat ", pltmp, " >> ", out, "\n")
    end

    ofd = Cint(-1)
    if st.fake == 0
        r = _plld_open(out, Base.Filesystem.JL_O_WRONLY, 0o666)
        if r isa Int
            plld_error(
                st,
                true,
                PLLD_ERRMSG_ERROR,
                string("Could not open ", out, ": ", oserror(r))
            )
            return nothing
        end
        ofile = r
        ofd = _plld_fd(ofile)
        try
            Base.seekend(ofile)                         # lseek(ofd, 0, SEEK_END)
        catch e
            e isa SystemError || rethrow()
            plld_error(
                st, true, PLLD_ERRMSG_ERROR,
                string("Could not seek to end of ", out, ": ", oserror(Int(e.errnum)))
            )
        end
        r = _plld_open(pltmp, Base.Filesystem.JL_O_RDONLY, 0)
        if r isa Int
            close(ofile)
            _plld_remove(out)
            plld_error(
                st,
                true,
                PLLD_ERRMSG_ERROR,
                string("Could not open ", pltmp, ": ", oserror(r))
            )
            return nothing
        end
        copy_fd(st, _plld_fd(r), ofd)
        close(r)
    end

    mask = _umask(0o777)
    _umask(mask)
    mode = Cuint(0o777) & ~Cuint(mask)

    if st.verbose != 0
        print(st.io, "\tchmod ", string(mode; base=8, pad=3), " ", out, "\n")
    end

    if st.fake == 0
        if ccall((:fchmod, LIBC), Cint, (Cint, Cuint), ofd, mode) != 0
            plld_error(
                st, true, PLLD_ERRMSG_ERROR,
                string("Could not make ", out, " executable: ", oserror(Int(Libc.errno())))
            )
        end
    end

    if ofile isa Base.Filesystem.File
        close(ofile)
    end

    return nothing
end

# PORT: swipl-ld.c catchSignals
# DIVERGES: no C handler: SIGINT becomes an `InterruptException` (`plld_main` calls `caught_signal` for it), the
# memory-fault signal stays Julia's. The setting is the process's, as C's `signal` is.
"Have SIGINT reach `caught_signal` (swipl-ld.c): Julia is told to throw it as an `InterruptException`."
function catchSignals(st::PlldState)::Nothing
    Base.exit_on_sigint(false)
    return nothing
end

# PORT: swipl-ld.c main as plld_main
# DIVERGES: `argv` holds the program name first as C's does; the answer is the exit code (an `exit(n)` is a
# `PlldExit`); `putenv("PLLD=true")` sets `ENV["PLLD"]`.
"""
    plld_main(st, argv) -> Int

Run the driver on `argv` (the program's name, then the arguments): `-v` alone (after an optional `-pl x`) runs the
C compiler with it; otherwise parse the options, take the defaults from the build or from Prolog, compile the files and
link the executable or the shared object (with a saved state when asked for), remove the temporary files and warn about
the options that only a saved state uses (swipl-ld.c).
"""
function plld_main(st::PlldState, argv::Vector{String})::Int
    cfg = st.cfg
    try
        st.plld = argv[1]
        args = argv[2:end]
        argc = length(args)

        catchSignals(st)

        if argc == 0
            plld_error(st, true, PLLD_ERRMSG_ERROR, "No input files")
        end

        ENV["PLLD"] = "true"                    # for subprograms

        st.verbose = 0

        special = (argc > 2 && args[1] == "-pl") ? 2 : 0
        # swipl-ld [-pl x] -v: verbose
        if argc - special == 1 && args[special + 1] == "-v"
            coptions = String[]
            for i in (special + 1):argc
                appendArgList(coptions, args[i])
            end
            callprog(st, cfg.prog_cc, coptions)

            return 0
        end

        parseOptions(st, args)
        st.pl = defaultProgram(st.pl, cfg.prog_pl)

        if st.build_defaults
            if !st.nostate
                plld_error(st, false, PLLD_ERRMSG_WARNING, "-state ignored")
            end
            st.nostate = true                   # not needed and Prolog won't run
            st.cc = defaultProgram(st.cc, cfg.prog_cc)
            if cfg.plbase !== nothing
                st.plbase = defaultPath(st.plbase, cfg.plbase)
            end
            st.plarch = defaultPath(st.plarch, cfg.plarch)
            st.pllib = defaultProgram(st.pllib, cfg.c_pllib)
            addOptionString(st, cfg.c_libs)
            appendArgList(st.ldoptions, cfg.c_ldflags)
            appendArgList(st.coptions, cfg.c_cflags)
            appendArgList(st.cppoptions, cfg.c_cflags)
            st.soext = plld_strdup(cfg.so_ext)
            if cfg.o_plmt
                ensureOption(st.coptions, "-D_REENTRANT")
                ensureOption(st.cppoptions, "-D_REENTRANT")
            end
        else
            getPrologOptions(st)
        end

        fillDefaultOptions(st)

        if st.show_version
            callprog(st, st.cc::String, st.coptions)

            return 0
        end

        compileObjectFiles(st)

        made_saved_state = false
        if st.nolink == 0
            if st.shared
                linkSharedObject(st)
            else
                linkBaseExecutable(st)

                if !st.nostate
                    createSavedState(st)
                    made_saved_state = true
                    createOutput(st)
                end
            end
        end

        removeTempFiles(st)

        if !made_saved_state
            warned = false
            if st.plgoal_specified
                warned = true
                plld_error(
                    st, false, PLLD_ERRMSG_WARNING,
                    string("option '-goal ", st.plgoal, "' ignored")
                )
            end
            if st.pltoplevel_specified
                warned = true
                plld_error(
                    st, false, PLLD_ERRMSG_WARNING,
                    string("option '-toplevel ", st.pltoplevel, "' ignored")
                )
            end
            if st.plinitfile_specified
                warned = true
                plld_error(
                    st, false, PLLD_ERRMSG_WARNING,
                    string("option '-initfile ", st.plinitfile, "' ignored")
                )
            end
            if st.plsysinit_specified
                warned = true
                plld_error(
                    st, false, PLLD_ERRMSG_WARNING,
                    string("option '-F ", st.plsysinit, "' ignored")
                )
            end
            if warned
                plld_error(
                    st, false, PLLD_ERRMSG_INFO,
                    "Options that are only meaningful for a saved state: -goal -toplevel -initfile -F"
                )
            end
        end

        return 0
    catch e
        if e isa InterruptException
            try
                caught_signal(st, 2)            # SIGINT: removes the temporary files and ends the run
            catch exit
                exit isa PlldExit || rethrow()
                return exit.code
            end
        end
        e isa PlldExit || rethrow()

        return e.code
    end
end
