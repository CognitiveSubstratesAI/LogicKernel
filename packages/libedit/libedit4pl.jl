# UPSTREAM: swipl-devel packages/libedit/libedit4pl.c @ 5fef39cef071
# CLASS: code
# COPYRIGHT: Copyright (c)  2017-2026, VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# AUTHOR: Jan Wielemaker
# allow-new-artifact: packages/libedit C port (Phase 1), libedit4pl.c piece 1
#
# packages/libedit/libedit4pl.c (e61e7798bb28), registered by `install_libedit4pl`.
#
# DIVERGES (the whole file): upstream's CMakeLists.txt has `option(SYSTEM_LIBEDIT "Use OS version of libedit")`, OFF when the
# bundled fork is present (`libedit/CMakeLists.txt` exists; ON otherwise), and then builds that fork (libedit/, 26de7238728b)
# and links it statically. Here the SYSTEM library is called (`libedit.so.2`): upstream's `SYSTEM_LIBEDIT=ON` POSIX build. Every
# `el_*` and `history_*` function the C calls is exported by it, but not the fork's operations; the C's `#ifdef EL_x` branches
# for these six are the "not defined" ones (docs/divergence_audit.md has a row each): EL_WORDCHARS, EL_GETSZFN, EL_GETHANDLE,
# EL_WCWIDTH, EL_ERASELINE, EL_ATTRS. The `__WINDOWS__` branches: libedit4pl-win.jl; they need the fork, so on Windows
# `libedit` is its DLL, which nothing here builds: `el_find_library` raises where there is none.
# NOT PORTED, each because the build described above does not compile it:
#   * `epilog_wcwidth`: `#ifdef EL_WCWIDTH`, an operation of the bundled fork (it is the callback el_set() gets for it);
#   * `el_cursor_emulated`: `#ifndef HAVE_EL_CURSOR`; the system library has `el_cursor`;
#   * `open_memstream`, `ms_write`, `ms_seek`, `ms_close`: `#ifndef HAVE_OPEN_MEMSTREAM`, and then only with `funopen()` (a BSD without the
#     first); Linux and macOS have it, Windows has neither and so no el_history_encoded/2;
#   * `utf8_code_point`, `utf8_get_char` of this file, gone in 11.1.0: libedit4pl-win.jl calls the kernel's (src/os/pl-utf8.jl).

# ORIGINAL (S13EDIT1): the system library's soname. No public file list names a DLL of libedit: upstream links its own copy into
# libedit4pl statically (packages/libedit/libedit/CMakeLists.txt:6, `BUILD_SHARED_LIBS` is OFF), MSYS2 has no package and vcpkg's port
# builds it with autoconf. `"libedit"` is what a shared MinGW build of that copy gives; see `_libedit_library`.
const libedit = Sys.iswindows() ? "libedit" : os_library("libedit.so.2", "edit")

# ORIGINAL (S13PREP11): the named refusal where the library cannot be opened; asked on Windows only.
function _libedit_library(
    ld::PL_local_data{T}, what::String, lib::String=libedit
)::Nothing where {T}
    if Base.Libc.Libdl.dlopen(lib; throw_error=false) === nothing
        why = "S13PREP11: no $lib library (upstream builds its own copy of libedit on Windows)"
        throw(NotPortedError{T}(mk_sym(T, :libedit), what, why))
    end
    return nothing
end

# libedit/src/histedit.h EL_BIND
const EL_BIND = Cint(4)
# libedit/src/histedit.h EL_PREP_TERM
const EL_PREP_TERM = Cint(16)
# libedit/src/histedit.h EL_GETFP
const EL_GETFP = Cint(18)

# PORT: libedit4pl.c EL_CTX_MAGIC
const EL_CTX_MAGIC = 1329760607
# PORT: libedit4pl.c EL_BIND_MAX_ARGS
const EL_BIND_MAX_ARGS = 9
# PORT: libedit4pl.c MAX_LINE_TAIL
const MAX_LINE_TAIL = 512
# PORT: libedit4pl.c STR_OPTIONS as EL_STR_OPTIONS
const EL_STR_OPTIONS = CVT_ATOM | CVT_STRING | CVT_LIST | REP_MB | CVT_EXCEPTION

# PORT: libedit4pl.c electric_state as E_NONE
const E_NONE = 0
const E_WAIT = 1
const E_COMMAND = 2

# libedit/src/histedit.h HistEvent
struct HistEvent
    num::Cint
    str::Ptr{UInt8}
end

# PORT: libedit4pl.c command
# (`closure` is what `PL_record` returns)
mutable struct command{T}
    next::Union{Nothing, command{T}}
    name::T
    closure::record{T}
    _module::module_t{T}
end

# PORT: libedit4pl.c binding
mutable struct binding{T}
    next::Union{Nothing, binding{T}}
    ch::Int
    command::command{T}
end

# PORT: libedit4pl.c electric_state as el_electric
mutable struct el_electric
    timeout::Int
    move::Int
    state::Int
end

# PORT: libedit4pl.c el_context
# DIVERGES: no `next`: the list is `gd.el_clist`, newest first (upstream: the static `el_clist`); a subtype of `AbstractSfilter`
# so pl-global.jl, included before this file, can hold it. `move_cursor`, `pending_trail` are `#ifdef`s that are off.
mutable struct el_context{T} <: AbstractSfilter
    magic::Int
    fd::Int
    istream::Union{Nothing, IOSTREAM}
    ostream::Union{Nothing, IOSTREAM}
    estream::Union{Nothing, IOSTREAM}
    el::Ptr{Cvoid}                                      # EditLine *
    buffered::Union{Nothing, Vector{UInt8}}
    sig_no::Int
    ev::Base.RefValue{HistEvent}
    history::Ptr{Cvoid}                                 # History *
    prompt_raw::Union{Nothing, Vector{UInt8}}
    prompt::Union{Nothing, Vector{UInt8}}
    orig_functions::Union{Nothing, IOFUNCTIONS}
    functions::Union{Nothing, IOFUNCTIONS}
    commands::Union{Nothing, command{T}}
    bindings::Union{Nothing, binding{T}}
    reader::Int
    is_stdin::Bool
    bracketed_paste::Bool
    prompt_marks::Bool
    output_open::Bool
    prompt_cont::Bool
    dispatching::Int
    cols::Int
    rows::Int
    paint_lock::ReentrantLock
    line_hidden::Bool
    at_bol::Bool
    line_tail::Vector{UInt8}
    line_tail_len::Int
    line_tail_cols::Int
    line_tail_ok::Bool
    prompt_from_bol::Bool
    flags::UInt32
    histsize::Int
    electric::el_electric
    thrown::Vector{Exception}                           # a Julia exception a callback from C caught; `Sread_libedit` rethrows it
    addfn_strings::Vector{Vector{UInt8}}                # the names and help texts `el_addfn/4` handed to libedit
    pending_trail::UInt16                               # the low surrogate the next `read_char` answers (Windows)
end

# PORT: libedit4pl.c get_context
function get_context(
    gd::PL_global_data{T}, fd::Int
)::Union{Nothing, el_context{T}} where {T}
    for x in gd.el_clist
        c = x::el_context{T}
        c.fd == fd && return c
    end
    return nothing
end

# PORT: libedit4pl.c get_std_context
function get_std_context(gd::PL_global_data{T})::Union{Nothing, el_context{T}} where {T}
    for x in gd.el_clist
        c = x::el_context{T}
        c.is_stdin && return c
    end
    return nothing
end

# PORT: libedit4pl.c get_context_from_handle
function get_context_from_handle(
    gd::PL_global_data{T}, handle::Union{Nothing, memfile, IOSTREAM, Sjulia_io}
)::Union{Nothing, el_context{T}} where {T}
    for x in gd.el_clist
        c = x::el_context{T}
        s = c.istream
        s !== nothing && s.handle === handle && return c
    end
    return nothing
end

# PORT: libedit4pl.c get_context_from_ohandle
function get_context_from_ohandle(
    gd::PL_global_data{T}, handle::Union{Nothing, memfile, IOSTREAM, Sjulia_io}
)::Union{Nothing, el_context{T}} where {T}
    for x in gd.el_clist
        c = x::el_context{T}
        s = c.ostream
        s !== nothing && s.handle === handle && return c
        s = c.estream
        s !== nothing && s.handle === handle && return c
    end
    return nothing
end

# PORT: libedit4pl.c alloc_context
function alloc_context(gd::PL_global_data{T}, fd::Int)::el_context{T} where {T}
    c = el_context{T}(
        EL_CTX_MAGIC, fd, nothing, nothing, nothing, C_NULL, nothing, 0,
        Ref(HistEvent(0, C_NULL)), C_NULL, nothing, nothing, nothing, nothing,
        nothing, nothing, 0, false, false, false, false, false, 0, 0, 0,
        ReentrantLock(), false, true, zeros(UInt8, MAX_LINE_TAIL + 1), 0, 0, true,
        false, UInt32(0), 0, el_electric(0, 0, E_NONE), Exception[],
        Vector{UInt8}[], 0x0000
    )
    pushfirst!(gd.el_clist, c)
    return c
end

# PORT: libedit4pl.c el_write_terminal
function el_write_terminal(el::Ptr{Cvoid}, seq::String)::Nothing
    @static Sys.iswindows() && return el_write_terminal_nt(LIBEDIT_WIN32, el, seq)
    fout = Ref{Ptr{Cvoid}}(C_NULL)
    if @ccall(
        libedit.el_get(el::Ptr{Cvoid}, EL_GETFP::Cint; 1::Cint, fout::Ref{Ptr{Cvoid}})::Cint
    ) == 0
        @ccall fwrite(
            seq::Ptr{UInt8}, 1::Csize_t, sizeof(seq)::Csize_t, fout[]::Ptr{Cvoid}
        )::Csize_t
        @ccall fflush(fout[]::Ptr{Cvoid})::Cint
    end
    return nothing
end

# PORT: libedit4pl.c el_bracketed_paste
"Ask the terminal to bracket pasted text (`enable`) or to stop doing so."
function el_bracketed_paste(el::Ptr{Cvoid}, enable::Bool)::Nothing
    return el_write_terminal(el, enable ? "\e[?2004h" : "\e[?2004l")
end

# PORT: libedit4pl.c pl_is_wrapped as pl_is_wrapped1_va
"`el_wrapped(+Input)` (libedit4pl.c)."
function pl_is_wrapped1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    rc = false
    in = PL_get_stream(ld, PL__t0, SIO_INPUT)
    if in !== nothing
        fd = el_oshandle(ld, in)
        rc = fd >= 0 && get_context(_query_gd(ld), fd) !== nothing
        PL_release_stream_noerror(ld, in)
    end
    return rc ? FTRUE : FFALSE
end

# PORT: libedit4pl.c get_el_context
# DIVERGES: returns the context, or `nothing` with the error raised (upstream: a bool and an out parameter).
function get_el_context(
    ld::PL_local_data{T}, tin::term_t
)::Union{Nothing, el_context{T}} where {T}
    ctx_handle = -1                                     # OSNOHANDLE
    fno = PL_get_integer(ld, tin)
    if fno !== nothing
        ctx_handle = @static Sys.iswindows() ? el_handle_int(crt_get_osfhandle(fno)) : fno
    else
        in = PL_get_stream(ld, tin, SIO_INPUT | SIO_TRYLOCK)
        in === nothing && return nothing
        ctx_handle = el_oshandle(ld, in)
        PL_release_stream_noerror(ld, in)
    end
    if ctx_handle != -1
        ctx = get_context(_query_gd(ld), ctx_handle)
        ctx !== nothing && return ctx
    end
    PL_domain_error(ld, "libedit_input", tin)
    return nothing
end

# PORT: libedit4pl.c pl_unwrap as pl_unwrap1_va
# DIVERGES: the lock and the context are the collector's.
"`el_unwrap(+Input)` (libedit4pl.c)."
function pl_unwrap1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ctx = get_el_context(ld, PL__t0)
    ctx === nothing && return FFALSE
    delete!(_query_gd(ld).el_clist, ctx)                    # *cp = ctx->next

    ctx.magic = 0xbfbfbfbf
    ctx.bindings = nothing
    ctx.commands = nothing

    for s in (ctx.istream, ctx.ostream, ctx.estream)
        s !== nothing && el_restore_functions(s, ctx)
    end

    @ccall libedit.history_end(ctx.history::Ptr{Cvoid})::Cvoid
    el_bracketed_paste(ctx.el, false)
    @static if !Sys.iswindows()
        for i in 0:2
            fd = Ref{Ptr{Cvoid}}(C_NULL)
            if @ccall(
                libedit.el_get(
                    ctx.el::Ptr{Cvoid}, EL_GETFP::Cint; i::Cint, fd::Ref{Ptr{Cvoid}}
                )::Cint
            ) == 0
                @ccall fclose(fd[]::Ptr{Cvoid})::Cint
            end
        end
    end
    @ccall libedit.el_end(ctx.el::Ptr{Cvoid})::Cvoid
    update_always_signals(_query_gd(ld))

    return FTRUE
end

# PORT: libedit4pl.c pl_source as pl_source2_va
"`el_source(+Input, ?File)` (libedit4pl.c)."
function pl_source2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    file = PL__t0 + 1
    ctx = get_el_context(ld, PL__t0)
    ctx === nothing && return FFALSE
    if PL_is_variable(ld, file)
        @ccall libedit.el_source(ctx.el::Ptr{Cvoid}, C_NULL::Ptr{UInt8})::Cint
    else
        fname = PL_get_file_name(
            ld, file, Int(PL_FILE_OSPATH | PL_FILE_SEARCH | PL_FILE_READ)
        )
        fname === nothing && return FFALSE
        @ccall libedit.el_source(ctx.el::Ptr{Cvoid}, fname::Ptr{UInt8})::Cint
    end
    return FTRUE
end

# PORT: libedit4pl.c get_key
# DIVERGES: returns the key, or `nothing` for FALSE; `_el_c` reads the NUL the C string has past its end.
function get_key(s::Vector{UInt8})::Union{Nothing, Int}
    c0 = _el_c(s, 0)
    if c0 == UInt8('\\')
        c1 = _el_c(s, 1)
        c1 == UInt8('a') && return 0x07
        c1 == UInt8('b') && return 0x08
        c1 == UInt8('e') && return 27
        c1 == UInt8('f') && return 0x0c
        c1 == UInt8('n') && return 0x0a
        c1 == UInt8('r') && return 0x0d
        c1 == UInt8('t') && return 0x0d
        c1 == UInt8('v') && return 0x0b
        c2 = _el_c(s, 2)
        c3 = _el_c(s, 3)
        if _el_isoctal(c1) && _el_isoctal(c2) && _el_isoctal(c3)
            return (Int(c1 - 0x30) << 6) + (Int(c2 - 0x30) << 3) + Int(c3 - 0x30)
        end
        return nothing
    elseif c0 == UInt8('^')
        c1 = _el_c(s, 1)
        # (the C compares `char`, which is signed)
        (c1 % Int8 >= Int8('@') && _el_c(s, 2) % Int8 <= Int8('Z')) &&
            return Int(c1) - Int('@')
        return nothing
    elseif c0 == 0x00
        return nothing
    end
    return Int(c0)
end

# ORIGINAL (S13EDIT1): the byte at C offset `i`, the terminating NUL past the end.
_el_c(s::Vector{UInt8}, i::Int)::UInt8 = i < length(s) ? s[i + 1] : 0x00

# PORT: libedit4pl.c isoctal as _el_isoctal
_el_isoctal(c::UInt8)::Bool = UInt8('0') <= c <= UInt8('7')

# PORT: libedit4pl.c bind_command
# DIVERGES: no `PL_resource_error("memory")`: allocation failure is Julia's.
function bind_command(
    ld::PL_local_data{T}, ctx::el_context{T}, key::Vector{UInt8}, cmd::Vector{UInt8}
)::Bool where {T}
    p = key
    # Strip ESC prefix: either '^[' notation or raw ESC byte
    if _el_c(p, 0) == UInt8('^') && _el_c(p, 1) == UInt8('[')
        p = p[3:end]
    elseif _el_c(p, 0) == 0x1b && _el_c(p, 1) != 0x00
        p = p[2:end]
    end
    len = length(p)

    local k::Int
    if len == 0 || (len <= 2 && (len < 2 || p[1] == UInt8('^')))
        key_ = get_key(p)
        key_ === nothing && return true
        k = key_
    else
        k = Int(p[len])
    end

    # `PL_new_atom` gives an atom the caller does not hold (`_atom_word!` returns its lookup's reference), so upstream's two
    # `PL_unregister_atom(cname)` have nothing to give back here.
    cname = PL_new_atom(ld, cmd)
    c = ctx.commands
    while c !== nothing
        if compareStandard(c.name, cname, true) == CMP_EQUAL
            # libedit's keymap replaces on re-bind; mirror that here
            b = ctx.bindings
            while b !== nothing
                if b.ch == k
                    b.command = c
                    return true
                end
                b = b.next
            end
            ctx.bindings = binding{T}(ctx.bindings, k, c)
            break
        end
        c = c.next
    end
    return true
end

# PORT: libedit4pl.c pl_bind as pl_el_bind2_va
# (`pl_bind2_va` is socket.c's `tcp_bind/2`, packages/clib/socket.jl)
"`el_bind(+Input, +Args)` (libedit4pl.c)."
function pl_el_bind2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ctx = get_el_context(ld, PL__t0)
    ctx === nothing && return FFALSE
    av = String[]
    tail = PL_copy_term_ref(ld, PL__t0 + 1)
    head = PL_new_term_ref(ld)
    while PL_get_list_ex(ld, tail, head, tail)
        s = PL_get_chars(ld, head, UInt32(EL_STR_OPTIONS))
        s === nothing && return FFALSE
        push!(av, String(s))
        length(av) >= EL_BIND_MAX_ARGS &&
            return PL_representation_error(ld, "el_bind_arguments") ? FTRUE : FFALSE
    end
    PL_get_nil_ex(ld, tail) || return FFALSE

    el = ctx.el
    ac = length(av)
    if ac == 0
        @ccall libedit.el_set(el::Ptr{Cvoid}, EL_BIND::Cint; C_NULL::Ptr{UInt8})::Cint
    elseif ac == 1
        @ccall libedit.el_set(el::Ptr{Cvoid}, EL_BIND::Cint; av[1]::Ptr{UInt8},
            C_NULL::Ptr{UInt8})::Cint
    elseif ac == 2
        bind_command(ld, ctx, Vector{UInt8}(av[1]), Vector{UInt8}(av[2])) || return FFALSE
        @ccall libedit.el_set(el::Ptr{Cvoid}, EL_BIND::Cint; av[1]::Ptr{UInt8},
            av[2]::Ptr{UInt8}, C_NULL::Ptr{UInt8})::Cint
    elseif ac == 3
        @ccall libedit.el_set(el::Ptr{Cvoid}, EL_BIND::Cint; av[1]::Ptr{UInt8},
            av[2]::Ptr{UInt8}, av[3]::Ptr{UInt8}, C_NULL::Ptr{UInt8})::Cint
    elseif ac == 4
        @ccall libedit.el_set(el::Ptr{Cvoid}, EL_BIND::Cint; av[1]::Ptr{UInt8},
            av[2]::Ptr{UInt8}, av[3]::Ptr{UInt8}, av[4]::Ptr{UInt8},
            C_NULL::Ptr{UInt8})::Cint
    elseif ac == 5
        @ccall libedit.el_set(el::Ptr{Cvoid}, EL_BIND::Cint; av[1]::Ptr{UInt8},
            av[2]::Ptr{UInt8}, av[3]::Ptr{UInt8}, av[4]::Ptr{UInt8}, av[5]::Ptr{UInt8},
            C_NULL::Ptr{UInt8})::Cint
    elseif ac == 6
        @ccall libedit.el_set(el::Ptr{Cvoid}, EL_BIND::Cint; av[1]::Ptr{UInt8},
            av[2]::Ptr{UInt8}, av[3]::Ptr{UInt8}, av[4]::Ptr{UInt8}, av[5]::Ptr{UInt8},
            av[6]::Ptr{UInt8}, C_NULL::Ptr{UInt8})::Cint
    elseif ac == 7
        @ccall libedit.el_set(el::Ptr{Cvoid}, EL_BIND::Cint; av[1]::Ptr{UInt8},
            av[2]::Ptr{UInt8}, av[3]::Ptr{UInt8}, av[4]::Ptr{UInt8}, av[5]::Ptr{UInt8},
            av[6]::Ptr{UInt8}, av[7]::Ptr{UInt8}, C_NULL::Ptr{UInt8})::Cint
    else                                                # 8: the most the loop above lets through
        @ccall libedit.el_set(el::Ptr{Cvoid}, EL_BIND::Cint; av[1]::Ptr{UInt8},
            av[2]::Ptr{UInt8}, av[3]::Ptr{UInt8}, av[4]::Ptr{UInt8}, av[5]::Ptr{UInt8},
            av[6]::Ptr{UInt8}, av[7]::Ptr{UInt8}, av[8]::Ptr{UInt8},
            C_NULL::Ptr{UInt8})::Cint
    end
    return FTRUE
end

# ── the stream functions (libedit4pl.c LOW-LEVEL READ, WRITE, el_wrap) ──────────────────────────

# libedit/src/histedit.h EL_EDITOR
const EL_EDITOR = Cint(2)
# libedit/src/histedit.h EL_ADDFN
const EL_ADDFN = Cint(9)
# libedit/src/histedit.h EL_HIST
const EL_HIST = Cint(10)
# libedit/src/histedit.h EL_GETCFN
const EL_GETCFN = Cint(13)
# libedit/src/histedit.h EL_CLIENTDATA
const EL_CLIENTDATA = Cint(14)
# libedit/src/histedit.h EL_REFRESH
const EL_REFRESH = Cint(20)
# libedit/src/histedit.h EL_PROMPT_ESC
const EL_PROMPT_ESC = Cint(21)
# libedit/src/histedit.h H_SETSIZE
const H_SETSIZE = Cint(1)
# libedit/src/histedit.h H_SETUNIQUE
const H_SETUNIQUE = Cint(20)
# libedit/src/histedit.h CC_CURSOR
const CC_CURSOR = UInt8(5)
# PORT: libedit4pl.c EPILOG
const EPILOG = UInt32(0x400)
# PORT: libedit4pl.c PROMPT_LITERAL
const PROMPT_LITERAL = Cint(1)
# PORT: libedit4pl.c OSC133_ENTERED
const OSC133_ENTERED = "\e]133;C\e\\"
# PORT: libedit4pl.c OSC133_DONE
const OSC133_DONE = "\e]133;D\e\\"

# ORIGINAL (S13EDIT2): the values of the system headers the C includes (Linux): signal and errno numbers, fcntl and ioctl requests.
const EL_SIGINT = 2
const EL_SIGQUIT = 3
const EL_SIGUSR2 = 12
const EL_SIGALRM = 14
const EL_SIGTERM = 15
const EL_SIGTSTP = os_number_ex(:SIGTSTP)
const EL_SIGTTIN = 21
const EL_SIGTTOU = 22
const EL_SIGCONT = os_number_ex(:SIGCONT)
const EL_SIGWINCH = 28
const EL_EINTR = 4
const EL_EIO = 5
const EL_EAGAIN = os_number_ex(:EAGAIN)
const EL_EILSEQ = os_number_ex(:EILSEQ)
const EL_F_GETFL = Cint(3)
const EL_F_SETFL = Cint(4)
const EL_O_NDELAY = Cint(os_number_ex(:O_NONBLOCK))
const EL_FIONBIO = Culong(os_number_ex(:FIONBIO))
const EL_TIOCGWINSZ = Culong(os_number_ex(:TIOCGWINSZ))
const EL_MB_LEN_MAX = 16
# The empty C string the prompt callback answers without a prompt.
const EL_NO_PROMPT = UInt8[0]

# ORIGINAL (S13EDIT2): upstream copies `*in->functions`, sets `read` and `write` in the copy and points the three streams at it.
# Here the set is `Sfilterfunctions` and this record, one per stream, keeps the stream's own set and filter for the other functions.
# DIVERGES: `out` and `err` keep their own seek, close and control functions, where upstream gives them `in`'s.
"The functions of a stream `el_wrap/5` wrapped: libedit's read and write, the stream's own for the rest."
mutable struct el_stream{T} <: AbstractSfilter
    ctx::el_context{T}
    s::IOSTREAM
    orig_functions::IOFUNCTIONS
    orig_filter::Union{Nothing, Base.RefValue{AbstractSfilter}}
end

# ORIGINAL (S13EDIT2): the assignment `s->functions = &ctx->functions`; a stream passed twice (out and err) is wrapped once.
"Give `s` libedit's read and write functions."
function el_replace_functions(s::IOSTREAM, ctx::el_context{T})::Nothing where {T}
    f = s.filter
    s.functions == Sfilterfunctions && f !== nothing && f[] isa el_stream{T} &&
        return nothing
    es = el_stream{T}(ctx, s, s.functions, s.filter)
    s.filter = Ref{AbstractSfilter}(es)
    s.functions = Sfilterfunctions
    return nothing
end

# ORIGINAL (S13EDIT2): the assignment `s->functions = ctx->orig_functions`.
"Give `s` its own functions back where `ctx` replaced them."
function el_restore_functions(s::IOSTREAM, ctx::el_context{T})::Nothing where {T}
    f = s.filter
    (s.functions == Sfilterfunctions && f !== nothing) || return nothing
    es = f[]
    (es isa el_stream{T} && es.ctx === ctx) || return nothing
    s.functions = es.orig_functions
    s.filter = es.orig_filter
    return nothing
end

# ORIGINAL (S13EDIT2): the call through `ctx->orig_functions`.
"Run `f(s)` with the stream's own function set in place."
function el_with_orig(f::F, es::el_stream{T}) where {F, T}
    s = es.s
    functions = s.functions
    filter = s.filter
    s.functions = es.orig_functions
    s.filter = es.orig_filter
    try
        return f(s)
    finally
        s.functions = functions
        s.filter = filter
    end
end

# The `Sfilter_*` methods of `el_stream`: read and write are libedit's, the rest the stream's own.
Sfilter_read(es::el_stream{T}, mem::Vector{UInt8}, from::Int, size::Int) where {T} =
    Sread_libedit(es, mem, from, size)
function Sfilter_write(
    es::el_stream{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    rc = Swrite_libedit(es, mem, from, size)
    # `Sunlock` writes an unbuffered Julia IO out only for `Siofunctions`
    h = es.s.handle
    if (es.s.flags & SIO_NBUF) != 0 && es.orig_functions == Siofunctions && h isa Sjulia_io
        Sflush_julia_io(h) < 0 && return -1
    end
    return rc
end
Sfilter_close(es::el_stream{T}) where {T} = el_with_orig(S_close_wrapped, es)::Int
function Sfilter_control(es::el_stream{T}, op::Int, arg)::Int where {T}
    s = es.s
    h = s.handle
    if op == SIO_FLUSHOUTPUT && es.orig_functions == Siofunctions && h isa Sjulia_io
        return Sflush_julia_io(h) < 0 ? -1 : 0
    end
    return el_with_orig(x -> S_control(x, op, arg), es)::Int
end

# ORIGINAL (S13EDIT2): `Soshandle`; the standard streams have their descriptor from `_std_fileno` (FILENO1), not `Sfileno`.
"The descriptor of `s`, or -1; on Windows its `HANDLE` as an integer."
function el_oshandle(ld::PL_local_data, s::IOSTREAM)::Int
    @static Sys.iswindows() && return el_handle_int(Swinhandle(s))
    fd = Sfileno(s)
    return fd >= 0 ? fd : _sys_fileno(ld, s)
end

# PORT: libedit4pl.c electric_end
"Restore the electric caret (libedit4pl.c `electric_end`), the libedit function `electric-end`."
function electric_end(el::Ptr{Cvoid}, ch::Cint)::UInt8
    try
        p = Ref{Ptr{Cvoid}}(C_NULL)
        @ccall libedit.el_get(el::Ptr{Cvoid}, EL_CLIENTDATA::Cint; p::Ref{Ptr{Cvoid}})::Cint
        ctx = unsafe_pointer_to_objref(p[])::el_context
        @ccall libedit.el_cursor(el::Ptr{Cvoid}, ctx.electric.move::Cint)::Cint
        ctx.electric.move = 0
    catch
        return CC_CURSOR                                # no exception may cross the C frames
    end
    return CC_CURSOR
end

# PORT: libedit4pl.c electric_init
function electric_init(el::Ptr{Cvoid})::Nothing
    fn = @cfunction(electric_end, UInt8, (Ptr{Cvoid}, Cint))
    @ccall libedit.el_set(
        el::Ptr{Cvoid}, EL_ADDFN::Cint;
        "electric-end"::Cstring, "Restore electric caret"::Cstring, fn::Ptr{Cvoid}
    )::Cint
    @ccall libedit.el_set(
        el::Ptr{Cvoid}, EL_BIND::Cint; "^[^A"::Cstring, "electric-end"::Cstring,
        C_NULL::Ptr{Cvoid}
    )::Cint
    return nothing
end

# PORT: libedit4pl.c read__fixio
"Make a non-blocking descriptor blocking after the read error `e`: 0 to retry, -1 not."
function read__fixio(fd::Int, e::Int)::Int
    if e == -1 || e == EL_EAGAIN
        flags = @ccall fcntl(fd::Cint, EL_F_GETFL::Cint; 0::Cint)::Cint
        flags == -1 && return -1
        r = @ccall fcntl(fd::Cint, EL_F_SETFL::Cint; (flags & ~EL_O_NDELAY)::Cint)::Cint
        r == -1 && return -1
        zero_ = Ref{Cint}(0)
        r = @ccall ioctl(fd::Cint, EL_FIONBIO::Culong; zero_::Ref{Cint})::Cint
        r == -1 && return -1
        return 0
    end
    return e == EL_EINTR ? 0 : -1
end

# ORIGINAL (S13EDIT2): the poll() of one descriptor for input.
# (`gc_safe`: it waits and runs no Julia code, so the other threads' garbage collector does not wait for it)
"Wait up to `timeout` milliseconds for input on `fd`; what `poll` answers: 0 without input, -1 for an error."
function el_poll(fd::Int, timeout::Int)::Int
    fds = Ref((Cint(fd), Cshort(1), Cshort(0)))         # struct pollfd: fd, POLLIN, revents
    r = @ccall gc_safe = true poll(
        fds::Ref{Tuple{Cint, Cshort, Cshort}}, 1::Culong, timeout::Cint
    )::Cint
    return Int(r)
end

# ORIGINAL (S13EDIT2): the milliseconds `do_read` waits before it gives the event loop a turn.
const EL_WAIT_SLICE = 100

# PORT: libedit4pl.c do_read
# DIVERGES: the wait is in slices of `EL_WAIT_SLICE`, since a signal does not end a waiting `read` itself. When a slice ends with
# a signal for libedit or for Prolog the answer is -1 with `EINTR`, as upstream's `read` gives when a signal arrives; without one
# the wait goes on, and nothing is painted meanwhile.
function do_read(
    ld::PL_local_data, ctx::el_context, fd::Int, buf::Ptr{UInt8}, size::Int
)::Int
    oreader = ctx.reader
    ctx.reader = PL_thread_self(ld)
    rc = -1
    while true
        if el_poll(fd, EL_WAIT_SLICE) > 0               # (-1: a signal cut the `poll` short; a `read` would wait)
            rc = Int(@ccall read(fd::Cint, buf::Ptr{UInt8}, size::Csize_t)::Cssize_t)
            break
        end
        uv_turn!()                           # libedit's signals are noted in a turn of the event loop,
        os_signals_turn!(ld, true)                      # and so are the kernel's
        if el_run_signals(_query_gd(ld), ld) || is_signalled(ld)
            Libc.errno(EL_EINTR)
            break
        end
    end
    ctx.reader = oreader
    return rc
end

# PORT: libedit4pl.c refresh
"Repaint the input line on a new line or from the margin."
function refresh(ctx::el_context)::Nothing
    nl = (ctx.line_hidden && !ctx.at_bol) ? "\r\n" : "\r"
    lock(ctx.paint_lock)
    try
        @static if Sys.iswindows()
            hErr = LIBEDIT_WIN32.get_handle(ctx.el, 2)
            @ccall libedit.el_resize(ctx.el::Ptr{Cvoid})::Cvoid
            if (ctx.flags & EPILOG) != 0
                LIBEDIT_WIN32.write_file(hErr, nl)
            else
                LIBEDIT_WIN32.write_console(hErr, _win32_w(nl))
            end
        else
            err = Ref{Ptr{Cvoid}}(C_NULL)
            @ccall libedit.el_get(
                ctx.el::Ptr{Cvoid}, EL_GETFP::Cint; 2::Cint, err::Ref{Ptr{Cvoid}}
            )::Cint
            @ccall libedit.el_resize(ctx.el::Ptr{Cvoid})::Cvoid
            @ccall fputs(nl::Cstring, err[]::Ptr{Cvoid})::Cint
        end
        @ccall libedit.el_set(ctx.el::Ptr{Cvoid}, EL_REFRESH::Cint)::Cint
        ctx.line_hidden = false
        ctx.at_bol = true
    finally
        unlock(ctx.paint_lock)
    end
    return nothing
end

# PORT: libedit4pl.c terminal_size_changed
"Record the terminal's size; true when it differs from a size recorded before."
function terminal_size_changed(ctx::el_context)::Bool
    @static if Sys.iswindows()
        size = el_epilog_size(ctx)
        size === nothing && return false
        cols, rows = size
    else
        in = Ref{Ptr{Cvoid}}(C_NULL)
        @ccall(
            libedit.el_get(
                ctx.el::Ptr{Cvoid}, EL_GETFP::Cint; 0::Cint, in::Ref{Ptr{Cvoid}}
            )::Cint
        ) != 0 &&
            return false
        fd = @ccall fileno(in[]::Ptr{Cvoid})::Cint
        ws = zeros(Cushort, 4)                          # struct winsize: rows, cols, xpixel, ypixel
        @ccall(ioctl(fd::Cint, EL_TIOCGWINSZ::Culong; ws::Ptr{Cushort})::Cint) != 0 &&
            return false
        cols = Int(reinterpret(Cshort, ws[2]))
        rows = Int(reinterpret(Cshort, ws[1]))
    end
    if cols > 0 && rows > 0 && (cols != ctx.cols || rows != ctx.rows)
        first = ctx.cols == 0
        ctx.cols = cols
        ctx.rows = rows
        return !first
    end
    return false
end

# PORT: libedit4pl.c check_terminal_size
function check_terminal_size(ctx::el_context)::Nothing
    winch = ctx.sig_no == EL_SIGWINCH
    winch && (ctx.sig_no = 0)                           # before the repaint, not after
    (terminal_size_changed(ctx) || winch) && refresh(ctx)
    return nothing
end

# PORT: libedit4pl.c wait_for_input
# (HAVE_POLL)
"Wait up to `timeout` milliseconds for input on libedit's input."
function wait_for_input(el::Ptr{Cvoid}, timeout::Int)::Bool
    @static Sys.iswindows() && return wait_for_input_nt(LIBEDIT_WIN32, el, timeout)
    in = Ref{Ptr{Cvoid}}(C_NULL)
    @ccall libedit.el_get(
        el::Ptr{Cvoid}, EL_GETFP::Cint; 0::Cint, in::Ref{Ptr{Cvoid}}
    )::Cint
    fd = @ccall fileno(in[]::Ptr{Cvoid})::Cint
    return el_poll(Int(fd), timeout) != 0
end

# PORT: libedit4pl.c electric_cursor_read_char
function electric_cursor_read_char(ctx::el_context, cp::Ptr{Cwchar_t})::Int
    if ctx.electric.move != 0
        if ctx.electric.state == E_WAIT                 # "^["
            ctx.electric.state = E_COMMAND
            wait_for_input(ctx.el, ctx.electric.timeout)
            unsafe_store!(cp, Cwchar_t(27))             # ESC
            return 1
        elseif ctx.electric.state == E_COMMAND
            ctx.electric.state = E_NONE
            unsafe_store!(cp, Cwchar_t(1))              # "^A"
            return 1
        end
    end
    return 0
end

# PORT: libedit4pl.c reclaim_tty
"Point libedit's descriptors at the terminal of Prolog's streams again after a child took it away."
function reclaim_tty(ld::PL_local_data, ctx::el_context)::Bool
    reclaimed = false
    for i in 1:3
        s = i == 1 ? ctx.istream : (i == 2 ? ctx.ostream : ctx.estream)
        s === nothing && continue
        fp = Ref{Ptr{Cvoid}}(C_NULL)
        r = @ccall libedit.el_get(
            ctx.el::Ptr{Cvoid}, EL_GETFP::Cint; (i - 1)::Cint, fp::Ref{Ptr{Cvoid}}
        )::Cint
        (r == 0 && fp[] != C_NULL) || continue
        ours = Int(@ccall fileno(fp[]::Ptr{Cvoid})::Cint)
        theirs = el_oshandle(ld, s)
        tio = zeros(UInt8, 256)                         # struct termios
        if ours >= 0 && theirs >= 0 &&
            @ccall(tcgetattr(ours::Cint, tio::Ptr{UInt8})::Cint) < 0 &&      # ours is gone ...
            @ccall(tcgetattr(theirs::Cint, tio::Ptr{UInt8})::Cint) == 0 &&   # ... and Prolog has a live one
            @ccall(dup2(theirs::Cint, ours::Cint)::Cint) >= 0
            @ccall clearerr(fp[]::Ptr{Cvoid})::Cvoid
            reclaimed = true
        end
    end
    return reclaimed
end

# ORIGINAL (S13EDIT2): the body of `read_char` for one term type; `read_char` is what C calls.
"Read one character for libedit, dispatching events and handling signals while waiting."
function _read_char(
    ld::PL_local_data{T}, ctx::el_context{T}, el::Ptr{Cvoid}, cp::Ptr{Cwchar_t}
)::Cint where {T}
    num_read = electric_cursor_read_char(ctx, cp)
    num_read > 0 && return Cint(num_read)

    tried = false
    reclaimed = false
    cbuf = zeros(UInt8, EL_MB_LEN_MAX + 1)
    cbp = 0
    save_errno = Libc.errno()
    istream = ctx.istream::IOSTREAM
    while true                                          # again:
        if (ctx.flags & EPILOG) == 0
            ctx.dispatching += 1
            rc = PL_dispatch(_query_gd(ld), ld, istream, PL_DISPATCH_WAIT)
            ctx.dispatching -= 1
            if !rc
                Sset_exception(ld, istream, PL_exception(ld, 0))
                unsafe_store!(cp, Cwchar_t(0))
                return Cint(-1)
            end
        end

        check_terminal_size(ctx)

        @static if Sys.iswindows()
            num = read_char_nt(ld, LIBEDIT_WIN32, ctx, el, cp)
            num == EL_READ_AGAIN && continue
            return Cint(num)
        end

        in = Ref{Ptr{Cvoid}}(C_NULL)
        @ccall libedit.el_get(
            el::Ptr{Cvoid}, EL_GETFP::Cint; 0::Cint, in::Ref{Ptr{Cvoid}}
        )::Cint
        fd = Int(@ccall fileno(in[]::Ptr{Cvoid})::Cint)
        again = false
        while true
            GC.@preserve cbuf begin
                num_read = do_read(ld, ctx, fd, pointer(cbuf) + cbp, 1)
            end
            num_read == -1 || break
            e = Int(Libc.errno())
            if ctx.sig_no == EL_SIGCONT
                @ccall libedit.el_set(el::Ptr{Cvoid}, EL_REFRESH::Cint)::Cint
                again = true
                break
            elseif ctx.sig_no == EL_SIGWINCH
                again = true
                break
            end
            ctx.dispatching += 1
            rc = PL_handle_signals(ld)
            ctx.dispatching -= 1
            if rc < 0
                Sset_exception(ld, istream, PL_exception(ld, 0))
                unsafe_store!(cp, Cwchar_t(0))
                return Cint(-1)
            end
            e == EL_EINTR && continue
            if e == EL_EIO && !reclaimed && reclaim_tty(ld, ctx)
                reclaimed = true                        # the terminal was revoked; we are back
                Libc.errno(save_errno)
                continue
            end
            if !tried && read__fixio(fd, e) == 0
                Libc.errno(save_errno)
                tried = true
            else
                Libc.errno(e)
                unsafe_store!(cp, Cwchar_t(0))
                return Cint(-1)
            end
        end
        again && continue

        check_terminal_size(ctx)                        # before libedit acts on the character

        if num_read == 0                                # EOF
            unsafe_store!(cp, Cwchar_t(0))
            return Cint(0)
        end

        incomplete = false
        while !incomplete
            cbp += 1
            mbs = Ref{UInt64}(0)                        # UTF-8 is stateless
            n = GC.@preserve cbuf @ccall mbrtowc(
                cp::Ptr{Cwchar_t}, cbuf::Ptr{UInt8}, cbp::Csize_t, mbs::Ref{UInt64}
            )::Csize_t
            if n == typemax(Csize_t)                    # (size_t)-1
                if cbp > 1
                    cbuf[1] = cbuf[cbp]                 # discard all bytes except the last one
                    cbp = 0
                else
                    cbp = 0                             # invalid byte, discard it
                    incomplete = true
                end
            elseif n == typemax(Csize_t) - 1            # (size_t)-2
                if cbp >= EL_MB_LEN_MAX
                    Libc.errno(EL_EILSEQ)
                    unsafe_store!(cp, Cwchar_t(0))
                    return Cint(-1)
                end
                incomplete = true                       # read another byte
            else
                return Cint(1)
            end
        end
    end
end

# PORT: libedit4pl.c read_char
# DIVERGES: a Julia exception is kept in `ctx.thrown` and -1 answered: none may cross libedit's frames; `Sread_libedit` rethrows it.
function read_char(el::Ptr{Cvoid}, cp::Ptr{Cwchar_t})::Cint
    p = Ref{Ptr{Cvoid}}(C_NULL)
    @ccall libedit.el_get(el::Ptr{Cvoid}, EL_CLIENTDATA::Cint; p::Ref{Ptr{Cvoid}})::Cint
    ctx = unsafe_pointer_to_objref(p[])::el_context
    try
        # A dynamic call: the callback does not know the term type of `ctx`, and a direct call would make inference go through the kernel without it.
        return Base.invokelatest(_read_char, GLOBAL_LD(), ctx, el, cp)::Cint
    catch e
        push!(
            ctx.thrown,
            e isa Exception ? e : ErrorException(Base.invokelatest(string, e)::String)
        )
        unsafe_store!(cp, Cwchar_t(0))
        return Cint(-1)
    end
end

# PORT: libedit4pl.c utf8_chars
# (the length of `in`'s first `len` bytes less its trailing continuation bytes)
function utf8_chars(in::Vector{UInt8}, len::Int)::Int
    e = len
    while e > 0 && ISUTF8_CB(Int(in[e]))
        e -= 1
    end
    return e
end

# PORT: libedit4pl.c send_one_buffer
function send_one_buffer(
    ctx::el_context, line::Vector{UInt8}, mem::Vector{UInt8}, from::Int, size::Int
)::Int
    linelen = length(line)
    if linelen <= size
        copyto!(mem, from, line, 1, linelen)
        ctx.buffered = nothing
        return linelen
    end
    slen = utf8_chars(line, size)
    copyto!(mem, from, line, 1, slen)
    ctx.buffered = line[(slen + 1):end]
    return slen
end

# PORT: libedit4pl.c Sread_libedit
"The read function of a stream `el_wrap/5` wrapped: one line from libedit."
function Sread_libedit(
    es::el_stream{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    ctx = es.ctx
    ld = GLOBAL_LD()::PL_local_data{T}
    istream = ctx.istream::IOSTREAM
    ttymode = PL_ttymode(ld, istream)

    old = ctx.buffered
    old === nothing || return send_one_buffer(ctx, old, mem, from, size)

    @static Sys.iswindows() || reclaim_tty(ld, ctx)     # a child may have taken the terminal down

    if ttymode == PL_RAWTTY || ttymode == PL_NOTTY      # get_single_char/1, -tty
        ctx.bracketed_paste && el_bracketed_paste(ctx.el, false)
        PL_write_prompt(_query_gd(ld), ld, ttymode == PL_NOTTY)
        if !PL_dispatch(_query_gd(ld), ld, istream, PL_DISPATCH_WAIT)
            Sset_exception(ld, istream, PL_exception(ld, 0))
            return -1
        end
        @static if Sys.iswindows()
            ttymode == PL_RAWTTY && return GC.@preserve mem Int(
                read_char(ctx.el, Ptr{Cwchar_t}(pointer(mem, from)))
            )
            rval = GC.@preserve mem LIBEDIT_WIN32.read_console(
                LIBEDIT_WIN32.get_handle(ctx.el, 0), pointer(mem, from), size
            )
        else
            # (S13ROWS11: the wait inside the `read` is `S__poll`'s: the other tasks run, and a signal is the read's EINTR)
            fd = el_oshandle(ld, istream)
            if fd >= 0 && S__poll(ld, nothing, Cint(fd), _POLLIN, -1) == S_SIGNALLED
                Libc.errno(EL_EINTR)
                return -1
            end
            rval = GC.@preserve mem Int(
                @ccall read(
                    fd::Cint, (pointer(mem, from))::Ptr{UInt8}, size::Csize_t
                )::Cssize_t
            )
        end
        rval > 0 && mem[from + rval - 1] == UInt8('\n') && PL_prompt_next(ld, istream)
        return rval
    end

    ostream = ctx.ostream
    ostream === nothing || Sflush(ostream)
    update_prompt(ld, ctx)
    ctx.prompt_from_bol && el_write_terminal(ctx.el, "\r")     # libedit paints over what the client put on the line
    if ctx.prompt_marks && ctx.output_open
        el_write_terminal(ctx.el, OSC133_DONE)          # the output of the line before this one is over
        ctx.output_open = false
    end
    len = Ref{Cint}(0)
    line = el_siggets(ld, ctx.el, len)
    if !isempty(ctx.thrown)
        e = first(ctx.thrown)
        empty!(ctx.thrown)
        throw(e)
    end
    line_tail_clear(ctx)                                # the line the user entered ended
    if ctx.prompt_marks
        el_write_terminal(ctx.el, OSC133_ENTERED)       # what follows is its output
        ctx.output_open = true
    end
    if line != C_NULL && len[] > 0
        bytes = unsafe_wrap(
            Vector{UInt8}, line, Int(@ccall strlen(line::Ptr{UInt8})::Csize_t)
        )
        return send_one_buffer(ctx, copy(bytes), mem, from, size)
    end
    return len[] == 0 ? 0 : -1
end

# PORT: libedit4pl.c enc_unit
# (`i` is the byte offset from `from`)
function enc_unit(mem::Vector{UInt8}, from::Int, i::Int, wide::Bool)::Int
    if wide
        wc = UInt32(0)
        for k in 0:(sizeof(Cwchar_t) - 1)
            wc |= UInt32(mem[from + i + k]) << (8 * k)
        end
        return Int(reinterpret(Int32, wc))
    end
    return Int(mem[from + i])
end

# PORT: libedit4pl.c note_output
"Track the unfinished output line in the `size` bytes of `mem` from `from`; true when they ended one."
function note_output(ctx::el_context, mem::Vector{UInt8}, from::Int, size::Int)::Bool
    ostream = ctx.ostream
    wide = ostream !== nothing && ostream.encoding == ENC_WCHAR
    enc = tail_encoding_of(ostream)
    step = wide ? sizeof(Cwchar_t) : 1
    bol = false
    i = 0
    while i + step <= size
        c = enc_unit(mem, from, i, wide)
        if c == 27                                      # ESC: skip the sequence
            line_tail_add(ctx, c, enc, false)
            i += step
            if i + step <= size && enc_unit(mem, from, i, wide) == Int('[')
                line_tail_add(ctx, Int('['), enc, false)
                i += step                               # CSI: parameters, then one final byte
                while i + step <= size
                    p = enc_unit(mem, from, i, wide)
                    (p < 0x20 || p > 0x3f) && break
                    line_tail_add(ctx, p, enc, false)
                    i += step
                end
            end
            i + step <= size && line_tail_add(ctx, enc_unit(mem, from, i, wide), enc, false)
        elseif c == Int('\n')
            bol = true
            line_tail_clear(ctx)
        elseif c == Int('\r')
            line_tail_clear(ctx)
        else
            bol = false
            line_tail_add(ctx, c, enc, true)
        end
        i += step
    end
    return bol
end

# PORT: libedit4pl.c el_debug
# (`message` is called only when the trace is on: the C formats behind the same test)
"Append the text `message()` to the file `SWIPL_LIBEDIT_DEBUG` names, if it names one."
function el_debug(message::F)::Nothing where {F <: Function}
    fname = get(ENV, "SWIPL_LIBEDIT_DEBUG", "")
    isempty(fname) && return nothing
    text = message()::String
    try
        open(fname, "a") do io
            write(io, text)
        end
    catch                                               # (the C ignores a failing fopen)
        return nothing
    end
    return nothing
end

# ORIGINAL (S13DIVEDIT3): the block of the C's `Swrite_libedit` that fills `tail` for its trace.
"The last units of the `rc` bytes written from `mem[from]`, with the control characters named."
function el_debug_tail(ctx::el_context, mem::Vector{UInt8}, from::Int, rc::Int)::String
    tail = IOBuffer()
    ostream = ctx.ostream
    wide = ostream !== nothing && ostream.encoding == ENC_WCHAR
    step = wide ? sizeof(Cwchar_t) : 1
    i = rc > 24 * step ? rc - 24 * step : 0
    i -= i % step
    while i + step <= rc && position(tail) < 64 - 6     # char tail[64]
        c = enc_unit(mem, from, i, wide)
        if c == 27
            write(tail, "<ESC>")
        elseif c == Int('\n')
            write(tail, "<NL>")
        elseif c == Int('\r')
            write(tail, "<CR>")
        elseif c >= 0x20 && c < 0x7f
            write(tail, c % UInt8)
        else
            write(tail, "<", string(c % UInt32; base=16, pad=4), ">")
        end
        i += step
    end
    return String(take!(tail))
end

# PORT: libedit4pl.c Swrite_libedit
# (no EL_ERASELINE in the system library: the line is not taken down)
"The write function of a stream `el_wrap/5` wrapped."
function Swrite_libedit(
    es::el_stream{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    ctx = es.ctx
    ld = GLOBAL_LD()::PL_local_data{T}
    self = PL_thread_self(ld)
    el_debug() do
        "Swrite: size=$size dispatching=$(ctx.dispatching) reader=$(ctx.reader) self=$self hidden=$(Int(ctx.line_hidden))\n"
    end
    if ctx.dispatching != 0 || (ctx.reader != 0 && ctx.reader != self)
        # someone writes while the line editor owns the screen
        lock(ctx.paint_lock)
        try
            wrote = el_with_orig(s -> S_write(s, mem, from, size), es)::Int
            wrote > 0 && (ctx.at_bol = note_output(ctx, mem, from, wrote))
            el_debug() do
                tail = el_debug_tail(ctx, mem, from, wrote)
                what = ctx.at_bol ? "EL_REFRESH" : "defer to the next key"
                "  took the line down, wrote rc=$wrote at_bol=$(Int(ctx.at_bol)) tail=\"$tail\" -> $what\n"
            end
            if ctx.at_bol && ctx.line_hidden
                @ccall libedit.el_set(ctx.el::Ptr{Cvoid}, EL_REFRESH::Cint)::Cint
                ctx.line_hidden = false
            else
                ctx.sig_no = EL_SIGWINCH                # restore the line on input
            end
            return wrote
        finally
            unlock(ctx.paint_lock)
        end
    end
    rc = el_with_orig(s -> S_write(s, mem, from, size), es)::Int
    rc > 0 && note_output(ctx, mem, from, rc)           # remember an unfinished line
    return rc
end

# PORT: libedit4pl.c prompt
"The prompt callback of libedit: the current prompt, NUL terminated."
function prompt(el::Ptr{Cvoid})::Ptr{UInt8}
    try
        p = Ref{Ptr{Cvoid}}(C_NULL)
        @ccall libedit.el_get(el::Ptr{Cvoid}, EL_CLIENTDATA::Cint; p::Ref{Ptr{Cvoid}})::Cint
        ctx = unsafe_pointer_to_objref(p[])::el_context
        v = ctx.prompt
        v === nothing || return pointer(v)              # `ctx` holds the vector
    catch
        return pointer(EL_NO_PROMPT)                    # no exception may cross the C frames
    end
    return pointer(EL_NO_PROMPT)
end

# PORT: libedit4pl.c el_wrap_options
const el_wrap_options = (
    PL_option_t(:pipes, OPT_BOOL), PL_option_t(:history, OPT_INT),
    PL_option_t(:alert_signo, OPT_INT)
)

# The EL_GETSZFN callback; here and not in libedit4pl-win.jl, for `@cfunction` below.
if Sys.iswindows()
    function terminal_get_size(el::Ptr{Cvoid}, cols::Ptr{Cint}, rows::Ptr{Cint})::Cint
        p = Ref{Ptr{Cvoid}}(C_NULL)
        @ccall libedit.el_get(
            el::Ptr{Cvoid}, EL_CLIENTDATA::Cint; p::Ref{Ptr{Cvoid}}
        )::Cint
        p[] == C_NULL && return Cint(-1)
        size = el_terminal_size(unsafe_pointer_to_objref(p[])::el_context)
        size === nothing && return Cint(-1)
        unsafe_store!(cols, Cint(size[1]))
        unsafe_store!(rows, Cint(size[2]))
        return Cint(0)
    end
end

# ORIGINAL (S13EDIT2): the part of `pl_wrap` that runs with the three streams held: from `if ( !get_context(fd_in) )` on.
"Open libedit on the descriptors and give the three streams its read and write functions."
function el_wrap_streams(
    ld::PL_local_data{T}, prog::String, in::IOSTREAM, out::IOSTREAM, err::IOSTREAM,
    fd_in::Int, fd_out::Int, fd_err::Int, el_flags::UInt32, histsize::Int
)::Nothing where {T}
    Sys.iswindows() && _libedit_library(ld, "el_wrap")
    gd = _query_gd(ld)
    ctx = alloc_context(gd, fd_in)
    @static if Sys.iswindows()
        in.encoding = ENC_UTF8
    else
        fd_in2 = @ccall dup(fd_in::Cint)::Cint
        fd_out2 = @ccall dup(fd_out::Cint)::Cint
        fd_err2 = @ccall dup(fd_err::Cint)::Cint

        fin = @ccall fdopen(fd_in2::Cint, "r"::Cstring)::Ptr{Cvoid}
        fout = @ccall fdopen(fd_out2::Cint, "w"::Cstring)::Ptr{Cvoid}
        ferr = @ccall fdopen(fd_err2::Cint, "w"::Cstring)::Ptr{Cvoid}

        @ccall setlinebuf(fin::Ptr{Cvoid})::Cvoid
        @ccall setlinebuf(fout::Ptr{Cvoid})::Cvoid
        @ccall setbuf(ferr::Ptr{Cvoid}, C_NULL::Ptr{UInt8})::Cvoid
        ctx.is_stdin = fd_in == 0
    end
    ctx.flags = el_flags
    ctx.bracketed_paste = false
    ctx.prompt_marks = true
    ctx.istream = in
    ctx.ostream = out
    ctx.estream = err

    ctx.history = @ccall libedit.history_init()::Ptr{Cvoid}
    ctx.histsize = histsize
    @ccall libedit.history(
        ctx.history::Ptr{Cvoid}, ctx.ev::Ref{HistEvent}; H_SETSIZE::Cint, histsize::Cint
    )::Cint
    @ccall libedit.history(
        ctx.history::Ptr{Cvoid}, ctx.ev::Ref{HistEvent}; H_SETUNIQUE::Cint, 1::Cint
    )::Cint

    @static if Sys.iswindows()
        ctx.el = @ccall libedit.el_init_handles(
            prog::Cstring, fd_in::Int, fd_out::Int, fd_err::Int, (el_flags % Int32)::Cint
        )::Ptr{Cvoid}
        sizef = @cfunction(terminal_get_size, Cint, (Ptr{Cvoid}, Ptr{Cint}, Ptr{Cint}))
        @ccall libedit.el_wset(
            ctx.el::Ptr{Cvoid}, EL_GETSZFN::Cint; sizef::Ptr{Cvoid}
        )::Cint
    else
        ctx.el = @ccall libedit.el_init(
            prog::Cstring, fin::Ptr{Cvoid}, fout::Ptr{Cvoid}, ferr::Ptr{Cvoid}
        )::Ptr{Cvoid}
    end

    getc = @cfunction(read_char, Cint, (Ptr{Cvoid}, Ptr{Cwchar_t}))
    @ccall libedit.el_wset(ctx.el::Ptr{Cvoid}, EL_GETCFN::Cint; getc::Ptr{Cvoid})::Cint
    promptf = @cfunction(prompt, Ptr{UInt8}, (Ptr{Cvoid},))
    @ccall libedit.el_set(
        ctx.el::Ptr{Cvoid}, EL_PROMPT_ESC::Cint; promptf::Ptr{Cvoid}, PROMPT_LITERAL::Cint
    )::Cint
    historyf = cglobal((:history, libedit))
    @ccall libedit.el_set(
        ctx.el::Ptr{Cvoid}, EL_HIST::Cint; historyf::Ptr{Cvoid}, ctx.history::Ptr{Cvoid}
    )::Cint
    @ccall libedit.el_set(ctx.el::Ptr{Cvoid}, EL_EDITOR::Cint; "emacs"::Cstring)::Cint
    client = pointer_from_objref(ctx)                   # `gd.el_clist` holds `ctx` until el_unwrap/1
    @ccall libedit.el_set(ctx.el::Ptr{Cvoid}, EL_CLIENTDATA::Cint; client::Ptr{Cvoid})::Cint
    electric_init(ctx.el)
    # el_init_handles() asked for the size before EL_GETSZFN and EL_CLIENTDATA were set: ask again
    @static if Sys.iswindows()
        terminal_size_changed(ctx) && @ccall libedit.el_resize(ctx.el::Ptr{Cvoid})::Cvoid
    end

    ctx.orig_functions = in.functions
    el_replace_functions(in, ctx)
    el_replace_functions(out, ctx)
    el_replace_functions(err, ctx)

    in.position = in.posbuf
    out.position = in.posbuf
    err.position = in.posbuf
    in.flags |= SIO_RECORDPOS
    out.flags |= SIO_RECORDPOS
    err.flags |= SIO_RECORDPOS

    update_always_signals(_query_gd(ld))
    return nothing
end

# ORIGINAL (S13PLAT2): `isatty(fd)`, which on Windows is `isconsole(fd)`.
"Whether the handle `fd` of `el_oshandle` is a terminal."
el_isatty(fd::Int)::Bool = @static if Sys.iswindows()
    isconsole(LIBEDIT_WIN32, Ptr{Cvoid}(fd))
else
    @ccall(isatty(fd::Cint)::Cint) != 0
end

# PORT: libedit4pl.c pl_wrap as pl_wrap5_va
"`el_wrap(+ProgName, +In, +Out, +Error, +Options)` (libedit4pl.c)."
function pl_wrap5_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    prog = PL_get_chars(ld, PL__t0, UInt32(EL_STR_OPTIONS))
    prog === nothing && return FFALSE
    vals = PL_scan_options(ld, PL__t0 + 4, 0, "el_wrap_options", el_wrap_options)
    vals === nothing && return FFALSE
    pipes = vals[1] === nothing ? false : (vals[1]::Bool)
    histsize = vals[2] === nothing ? 100 : (vals[2]::Int)
    el_flags = pipes ? EPILOG : UInt32(0)
    alert = vals[3] === nothing ? 0 : (vals[3]::Int)
    el_signals[1] = alert                                   # 0: no alert signal (SYNC: 11.1.3 9207684)

    rc = false
    in = PL_get_stream(ld, PL__t0 + 1, SIO_INPUT)
    out = in === nothing ? nothing : PL_get_stream(ld, PL__t0 + 2, SIO_OUTPUT)
    err = out === nothing ? nothing : PL_get_stream(ld, PL__t0 + 3, SIO_OUTPUT)
    if in !== nothing && out !== nothing && err !== nothing
        fd_in = el_oshandle(ld, in)
        fd_out = -1
        fd_err = -1
        if fd_in >= 0 && (pipes || el_isatty(fd_in))
            fd_out = el_oshandle(ld, out)
            fd_out >= 0 && (fd_err = el_oshandle(ld, err))
        end
        if fd_err >= 0 && get_context(_query_gd(ld), fd_in) === nothing
            el_wrap_streams(
                ld, String(prog), in, out, err, fd_in, fd_out, fd_err, el_flags, histsize
            )
            rc = true
        else
            PL_permission_error(ld, "el_wrap", "stream", PL__t0 + 1)     # not a terminal, or already wrapped
        end
    end

    in === nothing || PL_release_stream(ld, in)
    out === nothing || PL_release_stream(ld, out)
    err === nothing || PL_release_stream(ld, err)
    return rc ? FTRUE : FFALSE
end

# ── the line tail and the prompt (libedit4pl.c) ─────────────────────────────────────────────────

# PORT: libedit4pl.c tail_encoding as el_tail_encoding
@enum el_tail_encoding::UInt8 TAIL_UTF8 TAIL_CODE TAIL_ASCII

# PORT: libedit4pl.c OSC133_PROMPT
const OSC133_PROMPT = "\e]133;A\e\\"
# PORT: libedit4pl.c OSC133_PROMPT2
const OSC133_PROMPT2 = "\e]133;A;k=s\e\\"
# PORT: libedit4pl.c OSC133_INPUT
const OSC133_INPUT = "\e]133;B\e\\"

# PORT: libedit4pl.c tail_encoding_of
function tail_encoding_of(s::Union{Nothing, IOSTREAM})::el_tail_encoding
    enc = s === nothing ? ENC_ANSI : s.encoding
    enc == ENC_UTF8 && return TAIL_UTF8
    (enc == ENC_ISO_LATIN_1 || enc == ENC_OCTET || enc == ENC_WCHAR) && return TAIL_CODE
    return TAIL_ASCII                                   # ENC_ANSI and friends: a decoder we do not have
end

# PORT: libedit4pl.c line_tail_clear
function line_tail_clear(ctx::el_context)::Nothing
    ctx.line_tail_len = 0
    ctx.line_tail_cols = 0
    ctx.line_tail_ok = true
    return nothing
end

# PORT: libedit4pl.c line_tail_add
"Add the character `c` to the unfinished output line, as UTF-8; `visible` counts a column."
function line_tail_add(
    ctx::el_context, c::Int, enc::el_tail_encoding, visible::Bool
)::Nothing
    ctx.line_tail_ok || return nothing
    buf = (UInt8(0), UInt8(0), UInt8(0), UInt8(0))
    if enc == TAIL_UTF8 || (c >= 0 && c < 0x80)
        buf = (c % UInt8, 0x00, 0x00, 0x00)
        len = 1
    elseif enc == TAIL_ASCII || c < 0 || c > 0x10ffff || (c >= 0xd800 && c <= 0xdfff)
        ctx.line_tail_ok = false                        # we cannot name this character
        return nothing
    else                                                # TAIL_CODE: encode as UTF-8
        cont = (x::Int) -> (0x80 | (x & 0x3f)) % UInt8
        if c < 0x800
            buf = ((0xc0 | (c >> 6)) % UInt8, cont(c), 0x00, 0x00)
            len = 2
        elseif c < 0x10000
            buf = ((0xe0 | (c >> 12)) % UInt8, cont(c >> 6), cont(c), 0x00)
            len = 3
        else
            buf = ((0xf0 | (c >> 18)) % UInt8, cont(c >> 12), cont(c >> 6), cont(c))
            len = 4
        end
    end

    at = ctx.line_tail_len                              # read once: two threads may write
    if at + len > MAX_LINE_TAIL
        ctx.line_tail_ok = false
        return nothing
    end
    for i in 1:len
        ctx.line_tail[at + i] = buf[i]
    end
    ctx.line_tail[at + len + 1] = 0x00
    ctx.line_tail_len = at + len
    visible && (ctx.line_tail_cols += 1)
    return nothing
end

# PORT: libedit4pl.c adopted_line_tail
# (the bytes up to the first NUL, as the C string)
function adopted_line_tail(ctx::el_context)::Union{Nothing, Vector{UInt8}}
    (ctx.line_tail_ok && ctx.line_tail_len != 0) || return nothing
    ctx.cols > 0 && ctx.line_tail_cols >= ctx.cols && return nothing
    tail = ctx.line_tail[1:(ctx.line_tail_len)]
    z = findfirst(==(0x00), tail)
    return z === nothing ? tail : tail[1:(z - 1)]
end

# PORT: libedit4pl.c escape_length
"The length of the escape sequence that starts at `in[at]`, or 0."
function escape_length(in::Vector{UInt8}, at::Int)::Int
    _el_c(in, at - 1) == 0x1b || return 0
    s = at + 1
    c = _el_c(in, s - 1)
    if c == UInt8('[')                                  # CSI
        s += 1
        while _el_c(in, s - 1) >= 0x20 && _el_c(in, s - 1) <= 0x3f
            s += 1
        end
        c = _el_c(in, s - 1)
        return (c >= 0x40 && c <= 0x7e) ? s + 1 - at : 0
    elseif c == UInt8(']')                              # OSC
        s += 1
        while _el_c(in, s - 1) != 0x00
            c = _el_c(in, s - 1)
            c == 0x07 && return s + 1 - at
            c == 0x1b && _el_c(in, s) == UInt8('\\') && return s + 2 - at
            s += 1
        end
        return 0
    else
        while _el_c(in, s - 1) >= 0x20 && _el_c(in, s - 1) <= 0x2f     # intermediate bytes
            s += 1
        end
        return _el_c(in, s - 1) != 0x00 ? s + 1 - at : 0
    end
end

# PORT: libedit4pl.c prompt_with_literals
"`in` with its escape sequences delimited by `PROMPT_LITERAL`; NUL terminated."
function prompt_with_literals(in::Vector{UInt8})::Vector{UInt8}
    out = UInt8[]
    literal = false                                     # inside a delimited run
    mark = PROMPT_LITERAL % UInt8
    s = 1
    while s <= length(in)
        c = in[s]
        if c == mark || c == 0x02
            push!(out, mark)
            literal = !literal
            s += 1
            continue
        end
        esclen = literal ? 0 : escape_length(in, s)
        if esclen != 0
            if !isempty(out) && last(out) == mark
                pop!(out)                               # merge with the previous run
            else
                push!(out, mark)
            end
            while esclen != 0
                append!(out, view(in, s:(s + esclen - 1)))
                s += esclen
                esclen = escape_length(in, s)
            end
            push!(out, mark)
        else
            push!(out, c)
            s += 1
        end
    end
    push!(out, 0x00)
    return out
end

# PORT: libedit4pl.c marked_prompt
"The prompt between the OSC 133 marks, delimited for libedit; NUL terminated."
function marked_prompt(prompt_::Vector{UInt8}, continuation::Bool)::Vector{UInt8}
    a = continuation ? OSC133_PROMPT2 : OSC133_PROMPT
    marked = UInt8[]
    append!(marked, codeunits(a))
    append!(marked, prompt_)
    append!(marked, codeunits(OSC133_INPUT))
    return prompt_with_literals(marked)
end

# PORT: libedit4pl.c raw_prompt
"Prolog's prompt behind what the client put on the line, or `nothing`."
function raw_prompt(ld::PL_local_data, ctx::el_context)::Union{Nothing, Vector{UInt8}}
    pre = adopted_line_tail(ctx)
    np = PL_prompt_string(ld, ctx.istream::IOSTREAM)
    ctx.prompt_from_bol = pre !== nothing
    if pre === nothing
        return np === nothing ? nothing : Vector{UInt8}(codeunits(np))
    end
    np === nothing && return pre
    return append!(pre, codeunits(np))
end

# PORT: libedit4pl.c update_prompt
"Set `ctx.prompt`, what libedit draws, from the prompt of the next read."
function update_prompt(ld::PL_local_data, ctx::el_context)::Nothing
    cont = PL_prompt_is_continuation(ld, ctx.istream::IOSTREAM)
    # before `raw_prompt`: asking for the prompt uses the one of a first line up
    np = raw_prompt(ld, ctx)

    old = ctx.prompt_raw
    old !== nothing && np !== nothing && np == old && ctx.prompt_cont == cont &&
        return nothing

    ctx.prompt = nothing
    ctx.prompt_cont = cont
    if ctx.prompt_marks
        ctx.prompt = marked_prompt(np === nothing ? UInt8[] : np, cont)
    elseif np !== nothing
        ctx.prompt = prompt_with_literals(np)
    end
    ctx.prompt_raw = np
    return nothing
end

# PORT: libedit4pl.c el_error
"Raise `error(editline(Msg), _)`."
function el_error(ld::PL_local_data{T}, msg::String)::Bool where {T}
    text = PL_new_term_ref(ld)
    formal = PL_new_term_ref(ld)
    except = PL_new_term_ref(ld)
    swi = PL_new_term_ref(ld)
    PL_put_string_chars(ld, text, Vector{UInt8}(codeunits(msg))) || return false
    editline = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :editline)), 1)
    error2 = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :error)), 2)
    return PL_cons_functor(ld, formal, editline, text) &&
           PL_cons_functor(ld, except, error2, formal, swi) &&
           PL_raise_exception(ld, except)
end

# ── signal handling (libedit4pl.c) ──────────────────────────────────────────────────────────────

# DIVERGES (the signal handling, the C's `O_SIGNALS`): a Julia function cannot be a `sigaction` handler, so the three tables'
# signals are taken by libuv handles of `el_signal_state` (pl-setup.jl `set_sighandler`), and `el_sighandler` runs when the read
# loop takes a turn of the event loop (`el_run_signals`: a wait slice of `do_read`, and the end of `el_siggets`), not inside the
# interrupted code. So a signal is served up to one slice late; `SIGTSTP` stops the process then. A signal that Julia keeps
# (`OS_SIGNALS_LEFT`, among them SIGUSR2, Prolog's alert signal) gets no handler. The contexts are those of one database
# (`gd.el_clist`), where upstream's `el_clist` is the process's.

# PORT: libedit4pl.c sigstate as el_signal_state
# DIVERGES: `signo` is the element of a table; `prepared` is a live handle of this record and `old_state` its saved action, both
# by signal number, so a signal of two tables (SIGCONT) has one state: they are never prepared at the same time.
const el_signal_state = os_signals_t()

# PORT: libedit4pl.c always_signals
const always_signals = [EL_SIGWINCH]
# PORT: libedit4pl.c always_signals_prepared
const always_signals_prepared = Ref(false)
# PORT: libedit4pl.c el_signals
# the first one is the alert signal (`el_wrap/5` `alert_signo`), 0 for none (SYNC: 11.1.3 9207684)
const el_signals = [
    0, EL_SIGINT, EL_SIGTSTP, EL_SIGCONT, EL_SIGTTOU, EL_SIGTTIN, EL_SIGALRM,
    EL_SIGTERM,
    EL_SIGQUIT
]
# PORT: libedit4pl.c cont_signals
const cont_signals = [EL_SIGCONT]

# PORT: libedit4pl.c prepare_signals
# DIVERGES: see above; a number outside the classic signals 1..31 is left alone.
function prepare_signals(s::Vector{Int})::Nothing
    for sig in s
        if 1 <= sig <= 31 && el_signal_state.handles[sig] == C_NULL
            set_sighandler(el_signal_state, sig, OSIG_PL)
        end
    end
    return nothing
end

# PORT: libedit4pl.c restore_signals
# DIVERGES: a signal never prepared is left alone, where upstream writes its zeroed `old_state` (SIG_DFL).
function restore_signals(s::Vector{Int})::Nothing
    for sig in s
        1 <= sig <= 31 && set_sighandler(el_signal_state, sig, OSIG_SAVED)
    end
    return nothing
end

# ORIGINAL (S13EDSIG): upstream's `func = s->old_state.sa_handler` and its call. A function is not called here: the action is
# back in place (`restore_signals`), so the signal is sent again. Where the kernel's own handler holds the signal, libuv has
# already given it to that handler.
"Run the action signal `sig` had before `prepare_signals`, `old` its saved `struct sigaction`."
function el_old_handler(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sig::Int, old::Vector{UInt8}
)::Nothing where {T}
    isempty(old) && return nothing                      # never prepared
    os = gd.signals_handlers[1].os
    (os !== nothing && os.handles[sig] != C_NULL) && return nothing
    func = GC.@preserve old unsafe_load(Ptr{UInt}(pointer(old)))
    if func == 0                                        # SIG_DFL
        PL_raise(ld, sig)                               # was: kill(getpid(), sig)
    elseif func != 1                                    # not SIG_IGN
        ccall(:kill, Cint, (Cint, Cint), Libc.getpid(), sig)
    end
    return nothing
end

# PORT: libedit4pl.c el_sighandler
# DIVERGES: see above; the database and the engine are arguments.
"libedit's handler of signal `sig` (libedit4pl.c `el_sighandler`)."
function el_sighandler(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sig::Int
)::Nothing where {T}
    for c in gd.el_clist
        (c::el_context{T}).sig_no = sig
    end

    if sig == EL_SIGWINCH
        return nothing
    elseif sig == EL_SIGCONT
        ctx = get_std_context(gd)
        ctx === nothing || el_prep_term(ctx.el, true)
        restore_signals(cont_signals)
        prepare_signals(el_signals)
        return nothing
    elseif sig == EL_SIGTSTP
        restore_signals(el_signals)
        prepare_signals(cont_signals)
        ctx = get_std_context(gd)
        ctx === nothing || el_prep_term(ctx.el, false)
        ccall(:kill, Cint, (Cint, Cint), Libc.getpid(), sig)
        return nothing
    elseif sig == EL_SIGINT
        ctx = get_std_context(gd)
        if ctx !== nothing
            err = Ref{Ptr{Cvoid}}(C_NULL)
            size = @ccall libedit.el_cursor(ctx.el::Ptr{Cvoid}, 10000::Cint)::Cint
            @ccall libedit.el_deletestr(ctx.el::Ptr{Cvoid}, size::Cint)::Cvoid
            @ccall libedit.el_get(
                ctx.el::Ptr{Cvoid}, EL_GETFP::Cint; 2::Cint, err::Ref{Ptr{Cvoid}}
            )::Cint
            @ccall fputs("^C\n"::Cstring, err[]::Ptr{Cvoid})::Cint
        end
    end
    sig == el_signals[1] && return nothing              # the Prolog alert signal

    old = 1 <= sig <= 31 ? el_signal_state.saved[sig] : UInt8[]
    restore_signals(el_signals)
    ctx = get_std_context(gd)
    ctx === nothing || el_prep_term(ctx.el, false)

    sig in el_signals && el_old_handler(gd, ld, sig, old)

    ctx = get_std_context(gd)
    ctx === nothing || el_prep_term(ctx.el, true)
    prepare_signals(el_signals)
    return nothing
end

# ORIGINAL (S13EDSIG): `el_set(el, EL_PREP_TERM, flag)`
function el_prep_term(el::Ptr{Cvoid}, flag::Bool)::Nothing
    @ccall libedit.el_set(el::Ptr{Cvoid}, EL_PREP_TERM::Cint; Cint(flag)::Cint)::Cint
    return nothing
end

# ORIGINAL (S13EDSIG): the place where the OS calls the handler upstream: the signals that arrived since the last look.
"Run `el_sighandler` for each signal that arrived for libedit; true when there was one."
function el_run_signals(gd::PL_global_data{T}, ld::PL_local_data{T})::Bool where {T}
    (@atomic el_signal_state.arrived) == 0 && return false
    bits = @atomicswap el_signal_state.arrived = UInt64(0)
    for sig in 1:31
        (bits & (UInt64(1) << (sig - 1))) == 0 || el_sighandler(gd, ld, sig)
    end
    return bits != 0
end

# ORIGINAL (S13EDSIG): `restore_signals(el_signals)` of `el_siggets`, after the signals of this read are served.
"Take the signals of libedit that still wait for a turn of the event loop, then give their actions back."
function el_leave_signals(gd::PL_global_data{T}, ld::PL_local_data{T})::Nothing where {T}
    uv_turn!()
    el_run_signals(gd, ld)
    restore_signals(el_signals)
    return nothing
end

# PORT: libedit4pl.c el_siggets
"Read one line with libedit: the line (not to be freed) or NULL, its length in `count`."
function el_siggets(ld::PL_local_data, el::Ptr{Cvoid}, count::Ref{Cint})::Ptr{UInt8}
    p = Ref{Ptr{Cvoid}}(C_NULL)
    @ccall libedit.el_get(el::Ptr{Cvoid}, EL_CLIENTDATA::Cint; p::Ref{Ptr{Cvoid}})::Cint
    ctx = unsafe_pointer_to_objref(p[])::el_context
    # enable bracketed paste again in case a subprocess or a single character read disabled it
    ctx.bracketed_paste && el_bracketed_paste(el, true)
    ctx.is_stdin ||
        return @ccall libedit.el_gets(el::Ptr{Cvoid}, count::Ref{Cint})::Ptr{UInt8}
    prepare_signals(el_signals)
    line = @ccall libedit.el_gets(el::Ptr{Cvoid}, count::Ref{Cint})::Ptr{UInt8}
    el_leave_signals(_query_gd(ld), ld)
    return line
end

# PORT: libedit4pl.c update_always_signals
function update_always_signals(gd::PL_global_data)::Nothing
    if !isempty(gd.el_clist) && !always_signals_prepared[]
        prepare_signals(always_signals)
        always_signals_prepared[] = true
    elseif isempty(gd.el_clist) && always_signals_prepared[]
        restore_signals(always_signals)
        always_signals_prepared[] = false
    end
    return nothing
end

# ── functions written in Prolog (libedit4pl.c) ──────────────────────────────────────────────────
# libedit/src/histedit.h CC_NORM
const CC_NORM = UInt8(0)
# libedit/src/histedit.h CC_NEWLINE
const CC_NEWLINE = UInt8(1)
# libedit/src/histedit.h CC_EOF
const CC_EOF = UInt8(2)
# libedit/src/histedit.h CC_ARGHACK
const CC_ARGHACK = UInt8(3)
# libedit/src/histedit.h CC_REFRESH
const CC_REFRESH = UInt8(4)
# libedit/src/histedit.h CC_ERROR
const CC_ERROR = UInt8(6)
# libedit/src/histedit.h CC_FATAL
const CC_FATAL = UInt8(7)
# libedit/src/histedit.h CC_REDISPLAY
const CC_REDISPLAY = UInt8(8)
# libedit/src/histedit.h CC_REFRESH_BEEP
const CC_REFRESH_BEEP = UInt8(9)

# PORT: libedit4pl.c el_cursor_cp_delta
"Code points to `wchar_t` units: the same number where `wchar_t` is 32 bits (the C's other branch is Windows')."
el_cursor_cp_delta(el::Ptr{Cvoid}, cp_delta::Int)::Int = cp_delta

# PORT: libedit4pl.c continue_code
"The `CC_*` code of an editor function's answer; `CC_ERROR` for anything else."
function continue_code(ld::PL_local_data{T}, t::term_t)::UInt8 where {T}
    a = PL_get_atom(ld, t)
    a === nothing && return CC_ERROR
    _sym_is(a, :norm) && return CC_NORM
    _sym_is(a, :newline) && return CC_NEWLINE
    _sym_is(a, :eof) && return CC_EOF
    _sym_is(a, :arghack) && return CC_ARGHACK
    _sym_is(a, :refresh) && return CC_REFRESH
    _sym_is(a, :refresh_beep) && return CC_REFRESH_BEEP
    _sym_is(a, :cursor) && return CC_CURSOR
    _sym_is(a, :redisplay) && return CC_REDISPLAY
    _sym_is(a, :fatal) && return CC_FATAL
    return CC_ERROR
end

# ORIGINAL (S13EDIT3): the body of the C's loop for the binding that matched.
"Call the Prolog closure of `b` for the key `ch`; the `CC_*` code it answers."
function el_call_binding(
    ld::PL_local_data{T}, ctx::el_context{T}, b::binding{T}, ch::Int
)::UInt8 where {T}
    gd = _query_gd(ld)
    pred_call4 = PL_predicate(ld, "call", 4, "system")
    rc = CC_ERROR
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return rc
    av = PL_new_term_refs(ld, 4)
    if av != 0 && PL_recorded(ld, b.command.closure, av) &&
        PL_unify_stream(ld, av + 1, ctx.istream::IOSTREAM) &&
        PL_put_integer(ld, av + 2, ch) &&
        PL_call_predicate(gd, ld, b.command._module, PL_Q_NODEBUG, pred_call4, av)
        if PL_is_functor(ld, av + 3, mk_sym(T, :electric), 3)
            if PL_get_arg(ld, 1, av + 3, av) && PL_get_arg(ld, 2, av + 3, av + 1) &&
                PL_get_arg(ld, 3, av + 3, av + 3)
                move = PL_get_integer(ld, av)
                timeout = move === nothing ? nothing : PL_get_integer(ld, av + 1)
                if move !== nothing && timeout !== nothing
                    wmove = el_cursor_cp_delta(ctx.el, Int(move))
                    @ccall libedit.el_cursor(ctx.el::Ptr{Cvoid}, wmove::Cint)::Cint
                    ctx.electric.timeout = Int(timeout)
                    ctx.electric.move = -wmove
                    ctx.electric.state = E_WAIT
                end
            end
        end
        rc = continue_code(ld, av + 3)
    end
    PL_close_foreign_frame(ld, fid)
    return rc
end

# ORIGINAL (S13EDIT3): the search of `ctx->bindings` in the C's `prolog_function`, behind the callback's type barrier.
"Run every binding of the key `ch`; the code of the last one run, `CC_ERROR` without one."
function el_dispatch_binding(ctx::el_context{T}, ch::Int)::UInt8 where {T}
    rc = CC_ERROR
    try
        ld = GLOBAL_LD()::PL_local_data{T}
        b = ctx.bindings
        while b !== nothing
            b.ch == ch && (rc = el_call_binding(ld, ctx, b, ch))
            b = b.next
        end
    catch err
        # no exception may cross the C frames
        push!(
            ctx.thrown,
            if err isa Exception
                err
            else
                ErrorException(Base.invokelatest(string, err)::String)
            end
        )
    end
    return rc
end

# PORT: libedit4pl.c prolog_function
"The libedit function behind every `el_addfn/4` name."
function prolog_function(el::Ptr{Cvoid}, ch::Cint)::UInt8
    p = Ref{Ptr{Cvoid}}(C_NULL)
    @ccall libedit.el_get(el::Ptr{Cvoid}, EL_CLIENTDATA::Cint; p::Ref{Ptr{Cvoid}})::Cint
    ctx = unsafe_pointer_to_objref(p[])::el_context
    # A dynamic call: the callback does not know the term type of `ctx`, and a direct call would make inference go through the kernel without it.
    return Base.invokelatest(el_dispatch_binding, ctx, Int(ch))::UInt8
end

# PORT: libedit4pl.c pl_addfn as pl_el_addfn4_va
# DIVERGES: no `PL_resource_error("memory")`: allocation failure is Julia's. The name and help bytes are kept in the context:
# C gets pointers into them.
"`el_addfn(+Input, +Name, +Help, :Goal)` (libedit4pl.c)."
function pl_el_addfn4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ctx = get_el_context(ld, PL__t0)
    ctx === nothing && return FFALSE
    name = PL_get_chars(ld, PL__t0 + 1, UInt32(EL_STR_OPTIONS))
    name === nothing && return FFALSE
    help = PL_get_chars(ld, PL__t0 + 2, UInt32(EL_STR_OPTIONS))
    help === nothing && return FFALSE
    goal = PL__t0 + 3
    gd = _query_gd(ld)
    ok, m = PL_strip_module(gd, ld, goal, 0, goal)
    ok || return FFALSE
    PL_is_callable(ld, goal) ||
        return PL_type_error(ld, "callable", goal) ? FTRUE : FFALSE
    ctx.commands = command{T}(
        ctx.commands, PL_new_atom(ld, name), PL_record(ld, goal), gd.modules[m]
    )
    cname = push!(copy(name), 0x00)
    chelp = push!(copy(help), 0x00)
    push!(ctx.addfn_strings, cname, chelp)
    fn = @cfunction(prolog_function, UInt8, (Ptr{Cvoid}, Cint))
    @ccall libedit.el_set(
        ctx.el::Ptr{Cvoid}, EL_ADDFN::Cint; cname::Ptr{UInt8}, chelp::Ptr{UInt8},
        fn::Ptr{Cvoid}
    )::Cint
    return FTRUE
end

# ── options, the line and single keys (libedit4pl.c) ────────────────────────────────────────────
# libedit/src/histedit.h EL_EDITMODE
const EL_EDITMODE = Cint(11)

# libedit/src/histedit.h LineInfo
struct LineInfo
    buffer::Ptr{UInt8}
    cursor::Ptr{UInt8}
    lastchar::Ptr{UInt8}
end

# PORT: libedit4pl.c pl_set as pl_el_set2_va
# DIVERGES: upstream's SYSTEM_LIBEDIT build compiles the `#ifdef EL_WORDCHARS` and `EL_ATTRS` options out, as here (the
# system library has neither operation), so `wordchars/1` and `attrs/2` end in the last `return false`.
"`el_set(+Input, +Option)` (libedit4pl.c)."
function pl_el_set2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    option = PL__t0 + 1
    ctx = get_el_context(ld, PL__t0)
    ctx === nothing && return FFALSE
    na = PL_get_name_arity(ld, option)
    na === nothing && return PL_type_error(ld, "compound", option) ? FTRUE : FFALSE
    name, arity = na
    a = PL_new_term_ref(ld)
    if arity == 1 && _sym_is(name, :bracketed_paste)
        PL_get_arg(ld, 1, option, a) || return FFALSE
        v = PL_get_bool_ex(ld, a)
        v === nothing && return FFALSE
        if ctx.bracketed_paste != v
            ctx.bracketed_paste = v
            el_bracketed_paste(ctx.el, v)
        end
        return FTRUE
    elseif arity == 1 && _sym_is(name, :prompt_marks)
        PL_get_arg(ld, 1, option, a) || return FFALSE
        v = PL_get_bool_ex(ld, a)
        v === nothing && return FFALSE
        if ctx.prompt_marks != v
            ctx.prompt_marks = v
            ctx.prompt = nothing                        # the marks live in the prompt,
            ctx.prompt_raw = nothing                    # so build it again
        end
        return FTRUE
    end
    return FFALSE
end

# PORT: libedit4pl.c pl_get as pl_el_get2_va
"`el_get(+Input, ?Property)` (libedit4pl.c)."
function pl_el_get2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    option = PL__t0 + 1
    ctx = get_el_context(ld, PL__t0)
    ctx === nothing && return FFALSE
    na = PL_get_name_arity(ld, option)
    na === nothing && return PL_type_error(ld, "compound", option) ? FTRUE : FFALSE
    name, arity = na

    if arity == 1 && _sym_is(name, :editor)
        ed = Ref{Ptr{Cwchar_t}}(C_NULL)
        a = PL_new_term_ref(ld)
        r = @ccall libedit.el_wget(
            ctx.el::Ptr{Cvoid}, EL_EDITOR::Cint; ed::Ref{Ptr{Cwchar_t}}
        )::Cint
        (r != 0 || ed[] == C_NULL) && return FFALSE
        w = UInt32[]
        i = 1
        while (c = unsafe_load(ed[], i)) != 0
            push!(w, c % UInt32)
            i += 1
        end
        return if PL_get_arg(ld, 1, option, a) &&
            PL_unify_wchars(ld, a, Int(PL_ATOM), length(w), w)
            FTRUE
        else
            FFALSE
        end
    end

    if arity == 1 && _sym_is(name, :bracketed_paste)
        a = PL_new_term_ref(ld)
        return if PL_get_arg(ld, 1, option, a) && PL_unify_bool(ld, a, ctx.bracketed_paste)
            FTRUE
        else
            FFALSE
        end
    end

    if arity == 1 && _sym_is(name, :prompt_marks)
        a = PL_new_term_ref(ld)
        return if PL_get_arg(ld, 1, option, a) && PL_unify_bool(ld, a, ctx.prompt_marks)
            FTRUE
        else
            FFALSE
        end
    end

    return PL_domain_error(ld, "editline_property", option) ? FTRUE : FFALSE
end

# PORT: libedit4pl.c pl_cursor as pl_el_cursor2_va
"`el_cursor(+Input, +Move)` (libedit4pl.c)."
function pl_el_cursor2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    amount = PL_get_integer_ex(ld, PL__t0 + 1)
    amount === nothing && return FFALSE
    ctx = get_el_context(ld, PL__t0)
    ctx === nothing && return FFALSE
    delta = el_cursor_cp_delta(ctx.el, amount)
    @ccall libedit.el_cursor(ctx.el::Ptr{Cvoid}, delta::Cint)::Cint
    return FTRUE
end

# PORT: libedit4pl.c pl_line as pl_el_line2_va
"`el_line(+Input, -Line)` (libedit4pl.c)."
function pl_el_line2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ctx = get_el_context(ld, PL__t0)
    ctx === nothing && return FFALSE
    li = unsafe_load(@ccall libedit.el_line(ctx.el::Ptr{Cvoid})::Ptr{LineInfo})
    # libedit's bytes are the locale's multibyte text (the C's `REP_EL` on POSIX)
    s_before = unsafe_wrap(Array, li.buffer, Int(li.cursor - li.buffer))
    s_after = unsafe_wrap(Array, li.cursor, Int(li.lastchar - li.cursor))
    before = PL_new_term_ref(ld)
    after = PL_new_term_ref(ld)
    t = PL_new_term_ref(ld)
    line2 = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :line)), 2)
    flags = Int(PL_STRING) | Int(REP_MB)
    return if PL_unify_chars(ld, before, flags, length(s_before), copy(s_before)) &&
        PL_unify_chars(ld, after, flags, length(s_after), copy(s_after)) &&
        PL_cons_functor(ld, t, line2, before, after) &&
        PL_unify(ld, PL__t0 + 1, t)
        FTRUE
    else
        FFALSE
    end
end

# PORT: libedit4pl.c pl_insertstr as pl_el_insertstr2_va
"`el_insertstr(+Input, +Text)` (libedit4pl.c)."
function pl_el_insertstr2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s = PL_get_chars(ld, PL__t0 + 1, UInt32(EL_STR_OPTIONS))
    s === nothing && return FFALSE
    ctx = get_el_context(ld, PL__t0)
    ctx === nothing && return FFALSE
    cs = push!(copy(s), 0x00)
    @ccall libedit.el_insertstr(ctx.el::Ptr{Cvoid}, cs::Ptr{UInt8})::Cint
    return FTRUE
end

# PORT: libedit4pl.c pl_deletestr as pl_el_deletestr2_va
"`el_deletestr(+Input, +Count)` (libedit4pl.c)."
function pl_el_deletestr2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    amount = PL_get_integer_ex(ld, PL__t0 + 1)
    amount === nothing && return FFALSE
    ctx = get_el_context(ld, PL__t0)
    ctx === nothing && return FFALSE
    @ccall libedit.el_deletestr(ctx.el::Ptr{Cvoid}, amount::Cint)::Cvoid
    return FTRUE
end

# PORT: libedit4pl.c pl_getc as pl_el_getc2_va
# (the UTF-16 pair of a 16-bit `wchar_t` is Windows'); a Julia exception from the read callback is rethrown, as by `Sread_libedit`
"`el_getc(+Input, -Code)` (libedit4pl.c)."
function pl_el_getc2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    c = PL__t0 + 1
    ctx = get_el_context(ld, PL__t0)
    ctx === nothing && return FFALSE
    wc = Ref{Cwchar_t}(0)
    rc = @ccall libedit.el_wgetc(ctx.el::Ptr{Cvoid}, wc::Ref{Cwchar_t})::Cint
    if !isempty(ctx.thrown)
        e = first(ctx.thrown)
        empty!(ctx.thrown)
        throw(e)
    end
    rc == 1 && return PL_unify_integer(ld, c, Int(wc[])) ? FTRUE : FFALSE
    rc == 0 || Sdprintf(Serror(ld)::IOSTREAM, "el_getc(): I/O error\n")
    return PL_unify_integer(ld, c, -1) ? FTRUE : FFALSE
end

# PORT: libedit4pl.c pl_push as pl_el_push2_va
"`el_push(+Input, +Char)` (libedit4pl.c)."
function pl_el_push2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ic = PL_get_char_ex(ld, PL__t0 + 1, false)
    ic === nothing && return FFALSE
    ctx = get_el_context(ld, PL__t0)
    ctx === nothing && return FFALSE
    wc = Cwchar_t[ic % Cwchar_t, 0]
    @ccall libedit.el_wpush(ctx.el::Ptr{Cvoid}, wc::Ptr{Cwchar_t})::Cvoid
    return FTRUE
end

# PORT: libedit4pl.c pl_editmode as pl_el_editmode2_va
"`el_editmode(+Input, +Bool)` (libedit4pl.c)."
function pl_el_editmode2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    m = PL_get_bool_ex(ld, PL__t0 + 1)
    m === nothing && return FFALSE
    ctx = get_el_context(ld, PL__t0)
    ctx === nothing && return FFALSE
    @ccall libedit.el_set(ctx.el::Ptr{Cvoid}, EL_EDITMODE::Cint; Cint(m)::Cint)::Cint
    return FTRUE
end

# ── history (libedit4pl.c) ──────────────────────────────────────────────────────────────────────
# libedit/src/histedit.h H_FIRST
const H_FIRST = Cint(3)
# libedit/src/histedit.h H_LAST
const H_LAST = Cint(4)
# libedit/src/histedit.h H_PREV
const H_PREV = Cint(5)
# libedit/src/histedit.h H_NEXT
const H_NEXT = Cint(6)
# libedit/src/histedit.h H_SET
const H_SET = Cint(7)
# libedit/src/histedit.h H_CURR
const H_CURR = Cint(8)
# libedit/src/histedit.h H_ENTER
const H_ENTER = Cint(10)
# libedit/src/histedit.h H_NEXT_STR
const H_NEXT_STR = Cint(13)
# libedit/src/histedit.h H_PREV_STR
const H_PREV_STR = Cint(14)
# libedit/src/histedit.h H_LOAD
const H_LOAD = Cint(17)
# libedit/src/histedit.h H_SAVE
const H_SAVE = Cint(18)
# libedit/src/histedit.h H_CLEAR
const H_CLEAR = Cint(19)
# libedit/src/histedit.h H_SAVE_FP
const H_SAVE_FP = Cint(26)
# libedit/src/histedit.h LIBEDIT_MAJOR
const LIBEDIT_MAJOR = 2
# libedit/src/histedit.h LIBEDIT_MINOR
const LIBEDIT_MINOR = 11

# ORIGINAL (S13EDIT3): the C's `history(h, &ev, op)` without and with an integer argument.
el_history_op(h::Ptr{Cvoid}, ev::Base.RefValue{HistEvent}, op::Cint)::Cint =
    @ccall libedit.history(h::Ptr{Cvoid}, ev::Ref{HistEvent}; op::Cint)::Cint
el_history_int(h::Ptr{Cvoid}, ev::Base.RefValue{HistEvent}, op::Cint, i::Int)::Cint =
    @ccall libedit.history(h::Ptr{Cvoid}, ev::Ref{HistEvent}; op::Cint, i::Cint)::Cint

# ORIGINAL (S13EDIT3): the C's `history(h, &ev, op, s)`; `s` without its NUL.
function el_history_str(
    h::Ptr{Cvoid}, ev::Base.RefValue{HistEvent}, op::Cint, s::Vector{UInt8}
)::Cint
    cs = push!(copy(s), 0x00)
    return @ccall libedit.history(h::Ptr{Cvoid}, ev::Ref{HistEvent}; op::Cint,
        cs::Ptr{UInt8})::Cint
end

# ORIGINAL (S13EDIT3): the bytes of `ev.str`, which libedit owns.
el_event_str(ev::HistEvent)::Vector{UInt8} = Vector{UInt8}(codeunits(unsafe_string(ev.str)))

# PORT: libedit4pl.c pl_add_history as pl_el_add_history2_va
"`el_add_history(+Input, +Line)` (libedit4pl.c)."
function pl_el_add_history2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    line = PL_get_chars(ld, PL__t0 + 1, UInt32(EL_STR_OPTIONS))
    line === nothing && return FFALSE
    ctx = get_el_context(ld, PL__t0)
    ctx === nothing && return FFALSE
    el_history_str(ctx.history, ctx.ev, H_ENTER, line)
    return FTRUE
end

# PORT: libedit4pl.c pl_write_history as pl_el_write_history2_va
"`el_write_history(+Input, +File)` (libedit4pl.c)."
function pl_el_write_history2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ctx = get_el_context(ld, PL__t0)
    ctx === nothing && return FFALSE
    fname = PL_get_file_name(
        ld, PL__t0 + 1, Int(PL_FILE_OSPATH | PL_FILE_SEARCH | PL_FILE_WRITE)
    )
    fname === nothing && return FFALSE
    el_history_str(ctx.history, ctx.ev, H_SAVE, Vector{UInt8}(codeunits(fname)))
    return FTRUE
end

# PORT: libedit4pl.c pl_read_history as pl_el_read_history2_va
"`el_read_history(+Input, +File)` (libedit4pl.c)."
function pl_el_read_history2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ctx = get_el_context(ld, PL__t0)
    ctx === nothing && return FFALSE
    fname = PL_get_file_name(
        ld, PL__t0 + 1,
        Int(PL_FILE_OSPATH | PL_FILE_SEARCH | PL_FILE_READ | PL_FILE_NOERRORS)
    )
    fname === nothing && return FFALSE
    if el_history_str(ctx.history, ctx.ev, H_LOAD, Vector{UInt8}(codeunits(fname))) < 0
        msg = ctx.ev[].str
        return el_error(ld, msg == C_NULL ? "" : unsafe_string(msg)) ? FTRUE : FFALSE
    end
    return FTRUE
end

# PORT: libedit4pl.c append_ev
"Add `Num-String` for the event `ev` to the list at `tail`."
function append_ev(
    ld::PL_local_data{T}, tail::term_t, head::term_t, ev::HistEvent
)::Bool where {T}
    PL_unify_list(ld, tail, head, tail) || return false
    PL_unify_functor(ld, head, mk_sym(T, :-), 2) || return false
    a = PL_new_term_ref(ld)
    PL_get_arg(ld, 1, head, a) && PL_unify_integer(ld, a, Int(ev.num)) || return false
    s = el_event_str(ev)
    return PL_get_arg(ld, 2, head, a) &&
           PL_unify_chars(ld, a, Int(PL_STRING) | Int(REP_UTF8), length(s), s)
end

# PORT: libedit4pl.c pl_history_events as pl_el_history_events2_va
"`el_history_events(+Input, -Events)` (libedit4pl.c)."
function pl_el_history_events2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ctx = get_el_context(ld, PL__t0)
    ctx === nothing && return FFALSE
    ev = Ref(HistEvent(0, C_NULL))
    curr = 0
    rc = false
    tail = PL_copy_term_ref(ld, PL__t0 + 1)
    head = PL_new_term_ref(ld)
    el_history_op(ctx.history, ev, H_CURR) == 0 && (curr = Int(ev[].num))
    ok = true
    if el_history_op(ctx.history, ev, H_FIRST) == 0
        ok = append_ev(ld, tail, head, ev[])
    end
    while ok && el_history_op(ctx.history, ev, H_NEXT) == 0
        ok = append_ev(ld, tail, head, ev[])
    end
    ok && (rc = PL_unify_nil(ld, tail))
    el_history_int(ctx.history, ev, H_SET, curr)
    return rc ? FTRUE : FFALSE
end

# PORT: libedit4pl.c get_int_arg as el_get_int_arg
"Argument `i` of `t` as a C `int`, or `nothing` (libedit4pl.c)."
function el_get_int_arg(
    ld::PL_local_data{T}, i::Int, t::term_t
)::Union{Nothing, Int} where {T}
    a = PL_new_term_ref(ld)
    PL_get_arg(ld, i, t, a) || return nothing
    return PL_get_integer_ex(ld, a)
end

# PORT: libedit4pl.c get_bool_arg as el_get_bool_arg
# (`get_bool_arg` is ssl4pl.c's, packages/ssl/ssl4pl.jl, with the same signature)
"Argument `i` of `t` as a boolean, or `nothing` (libedit4pl.c)."
function el_get_bool_arg(
    ld::PL_local_data{T}, i::Int, t::term_t
)::Union{Nothing, Bool} where {T}
    a = PL_new_term_ref(ld)
    PL_get_arg(ld, i, t, a) || return nothing
    return PL_get_bool_ex(ld, a)
end

# PORT: libedit4pl.c get_str_arg
"Argument `i` of `t` as text, or `nothing` (libedit4pl.c)."
function get_str_arg(
    ld::PL_local_data{T}, i::Int, t::term_t
)::Union{Nothing, Vector{UInt8}} where {T}
    a = PL_new_term_ref(ld)
    PL_get_arg(ld, i, t, a) || return nothing
    return PL_get_chars(ld, a, UInt32(EL_STR_OPTIONS))
end

# PORT: libedit4pl.c unify_int_arg as el_unify_int_arg
"Unify argument `i` of `t` with `v` (libedit4pl.c)."
function el_unify_int_arg(ld::PL_local_data{T}, i::Int, t::term_t, v::Int)::Bool where {T}
    a = PL_new_term_ref(ld)
    return PL_get_arg(ld, i, t, a) && PL_unify_integer(ld, a, v)
end

# PORT: libedit4pl.c unify_str_arg
"Unify argument `i` of `t` with the string of the locale's bytes `s` (libedit4pl.c)."
function unify_str_arg(
    ld::PL_local_data{T}, i::Int, t::term_t, s::Vector{UInt8}
)::Bool where {T}
    a = PL_new_term_ref(ld)
    return PL_get_arg(ld, i, t, a) &&
           PL_unify_chars(ld, a, Int(PL_STRING) | Int(REP_MB), length(s), s)
end

# PORT: libedit4pl.c q0_action
# DIVERGES: returns the code, or `nothing`; no `q0_events` table with cached atoms: the names are compared.
function q0_action(key::T)::Union{Nothing, Cint} where {T}
    _sym_is(key, :first) && return H_FIRST
    _sym_is(key, :last) && return H_LAST
    _sym_is(key, :prev) && return H_PREV
    _sym_is(key, :next) && return H_NEXT
    _sym_is(key, :curr) && return H_CURR
    return nothing
end

# PORT: libedit4pl.c pl_history as pl_el_history2_va
"`el_history(+Input, ?Action)` (libedit4pl.c)."
function pl_el_history2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    option = PL__t0 + 1
    ctx = get_el_context(ld, PL__t0)
    ctx === nothing && return FFALSE
    na = PL_get_name_arity(ld, option)
    na === nothing && return PL_type_error(ld, "callable", option) ? FTRUE : FFALSE
    name, arity = na
    h = ctx.history
    ev = Ref(HistEvent(0, C_NULL))
    code = q0_action(name)
    rc = Cint(0)
    if _sym_is(name, :setsize) && arity == 1
        s = el_get_int_arg(ld, 1, option)
        s === nothing && return FFALSE
        rc = el_history_int(h, ev, H_SETSIZE, s)
        rc == 0 && (ctx.histsize = s)
    elseif arity == 1 && _sym_is(name, :getsize)
        a = PL_new_term_ref(ld)
        return if PL_get_arg(ld, 1, option, a) && PL_unify_integer(ld, a, ctx.histsize)
            FTRUE
        else
            FFALSE
        end
    elseif arity == 2 && code !== nothing
        el_history_op(h, ev, code) == 0 || return FFALSE
        return if el_unify_int_arg(ld, 1, option, Int(ev[].num)) &&
            unify_str_arg(ld, 2, option, el_event_str(ev[]))
            FTRUE
        else
            FFALSE
        end
    elseif arity == 3 && (_sym_is(name, :prev_str) || _sym_is(name, :next_str))
        s = get_str_arg(ld, 1, option)
        s === nothing && return FFALSE
        op = _sym_is(name, :prev_str) ? H_PREV_STR : H_NEXT_STR
        el_history_str(h, ev, op, s) == 0 || return FFALSE
        return if el_unify_int_arg(ld, 2, option, Int(ev[].num)) &&
            unify_str_arg(ld, 3, option, el_event_str(ev[]))
            FTRUE
        else
            FFALSE
        end
    elseif arity == 2 && _sym_is(name, :event)
        found = false
        i = el_get_int_arg(ld, 1, option)
        i === nothing && return FFALSE
        if el_history_op(h, ev, H_CURR) == 0
            curr = Int(ev[].num)
            if el_history_int(h, ev, H_SET, i) == 0 && el_history_op(h, ev, H_CURR) == 0
                found = unify_str_arg(ld, 2, option, el_event_str(ev[]))
            end
            el_history_int(h, ev, H_SET, curr)
        end
        return found ? FTRUE : FFALSE
    elseif arity == 1 && _sym_is(name, :set)
        i = el_get_int_arg(ld, 1, option)
        i === nothing && return FFALSE
        rc = el_history_int(h, ev, H_SET, i)
    elseif _sym_is(name, :clear) && arity == 0
        rc = el_history_op(h, ev, H_CLEAR)
    elseif _sym_is(name, :setunique) && arity == 1
        u = el_get_bool_arg(ld, 1, option)
        u === nothing && return FFALSE
        rc = el_history_int(h, ev, H_SETUNIQUE, Int(u))
    else
        return PL_domain_error(ld, "history_action", option) ? FTRUE : FFALSE
    end
    return rc == 0 ? FTRUE : FFALSE                      # What exception?
end

# PORT: libedit4pl.c el_history_encoded as pl_el_history_encoded2_va
# (compiled where the C library has `open_memstream` or `funopen`: not on Windows, see `libedit4pl_extension`)
"`el_history_encoded(+Raw, -Encoded)`: `Raw` as a line of a history file (libedit4pl.c)."
function pl_el_history_encoded2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    rs = PL_get_chars(ld, PL__t0, UInt32(EL_STR_OPTIONS))
    rs === nothing && return FFALSE
    hist = @ccall libedit.history_init()::Ptr{Cvoid}
    ev = Ref(HistEvent(0, C_NULL))
    es = Ref{Ptr{UInt8}}(C_NULL)
    len = Ref{Csize_t}(0)
    rc = false
    el_history_int(hist, ev, H_SETSIZE, 1)
    el_history_str(hist, ev, H_ENTER, rs)
    GC.@preserve es len begin                           # written by the stream until `fclose`
        fd = @ccall open_memstream(es::Ref{Ptr{UInt8}}, len::Ref{Csize_t})::Ptr{Cvoid}
        @ccall libedit.history(hist::Ptr{Cvoid}, ev::Ref{HistEvent}; H_SAVE_FP::Cint,
            fd::Ptr{Cvoid})::Cint
        @ccall fclose(fd::Ptr{Cvoid})::Cint
    end
    if es[] != C_NULL
        s = @ccall strchr(es[]::Ptr{UInt8}, Cint('\n')::Cint)::Ptr{UInt8}   # Skip magic
        if s != C_NULL
            s += 1
            n = Int(len[]) - Int(s - es[])
            bytes = copy(unsafe_wrap(Array, s, n))
            rc = PL_unify_chars(ld, PL__t0 + 1, Int(PL_STRING) | Int(REP_MB), n, bytes)
        end
    end
    Libc.free(es[])
    @ccall libedit.history_end(hist::Ptr{Cvoid})::Cvoid
    return rc ? FTRUE : FFALSE
end

# PORT: libedit4pl.c el_version as pl_el_version1_va
"`el_version(-Version)`: the version of libedit's interface (libedit4pl.c)."
function pl_el_version1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return if PL_unify_integer(ld, PL__t0, LIBEDIT_MAJOR * 10000 + LIBEDIT_MINOR * 100)
        FTRUE
    else
        FFALSE
    end
end

# ── registration (libedit4pl.c) ─────────────────────────────────────────────────────────────────
# DIVERGES: a table of the static-extension route (see `install_unix`), registered as varargs.
"libedit4pl.c's registration table (`install_libedit4pl`'s `PL_register_foreign` calls)."
const libedit4pl_extension = (
    PL_extension("el_wrap", 5, pl_wrap5_va, PL_FA_VARARGS),
    PL_extension("el_wrapped", 1, pl_is_wrapped1_va, PL_FA_VARARGS),
    PL_extension("el_unwrap", 1, pl_unwrap1_va, PL_FA_VARARGS),
    PL_extension("el_source", 2, pl_source2_va, PL_FA_VARARGS),
    PL_extension("el_addfn", 4, pl_el_addfn4_va, PL_FA_VARARGS),
    PL_extension("el_bind", 2, pl_el_bind2_va, PL_FA_VARARGS),
    PL_extension("el_set", 2, pl_el_set2_va, PL_FA_VARARGS),
    PL_extension("el_get", 2, pl_el_get2_va, PL_FA_VARARGS),
    PL_extension("el_cursor", 2, pl_el_cursor2_va, PL_FA_VARARGS),
    PL_extension("el_line", 2, pl_el_line2_va, PL_FA_VARARGS),
    PL_extension("el_insertstr", 2, pl_el_insertstr2_va, PL_FA_VARARGS),
    PL_extension("el_deletestr", 2, pl_el_deletestr2_va, PL_FA_VARARGS),
    PL_extension("el_add_history", 2, pl_el_add_history2_va, PL_FA_VARARGS),
    PL_extension("el_write_history", 2, pl_el_write_history2_va, PL_FA_VARARGS),
    PL_extension("el_read_history", 2, pl_el_read_history2_va, PL_FA_VARARGS),
    PL_extension("el_history_events", 2, pl_el_history_events2_va, PL_FA_VARARGS),
    PL_extension("el_history", 2, pl_el_history2_va, PL_FA_VARARGS),
    PL_extension("el_getc", 2, pl_el_getc2_va, PL_FA_VARARGS),
    PL_extension("el_push", 2, pl_el_push2_va, PL_FA_VARARGS),
    PL_extension("el_editmode", 2, pl_el_editmode2_va, PL_FA_VARARGS),
    PL_extension("el_version", 1, pl_el_version1_va, PL_FA_VARARGS),
    # HAVE_EL_HISTORY_ENCODED: only where the C library has open_memstream() (or funopen()), and Windows' has neither
    (
        if Sys.iswindows()
            ()
        else
            (
                PL_extension(
                    "el_history_encoded", 2, pl_el_history_encoded2_va, PL_FA_VARARGS
                ),
            )
        end
    )...
)

# ORIGINAL (S13EDIT4): the look for the system library, which upstream's build links.
# DIVERGES: upstream's `libedit4pl` object cannot be opened without its library; here the module is part of the kernel, so the
# library is looked for when `install_libedit4pl` runs, once, and its absence raises `shared_object(open, Msg)` naming it.
"Whether the shared library `name` loads; if not, raise `error(shared_object(open, Msg), _)`, `Msg` naming it."
function el_find_library(ld::PL_local_data{T}, name::String)::Bool where {T}
    PL_dlopen(name, RTLD_NOW) == C_NULL || return true
    PL_shared_object_op_error(
        ld, :open, "library(editline) needs the system library $name: $(PL_dlerror())"
    )
    return false
end

# PORT: libedit4pl.c install_libedit4pl
# DIVERGES: the atoms and functors the C makes here are built where they are used. Nothing is registered when the system
# library is missing (`el_find_library`).
"Register `library(editline)`'s foreign predicates in `m` (libedit4pl.c)."
function install_libedit4pl(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    el_find_library(ld, libedit) || return nothing
    for (k, e) in enumerate(libedit4pl_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_LIBEDIT4PL_FIRST + k, e.flags
        )
    end
    return nothing
end
