# UPSTREAM: swipl-devel src/pl-term.c @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# TERMINAL CONTROL (pl-term.c): the termcap hooks `tty_get_capability/3`, `tty_goto/2`,
# `tty_put/2` and `tty_size/2`. The pinned build has HAVE_TGETENT (with <curses.h> and
# <term.h>), so the termcap branch is the one ported; its library is the one libswipl links,
# libtinfo, reached by `ccall` as libc is (a system library, no package dependency).
# The `#else` of HAVE_TGETENT has an empty `resetTerm` and an empty `cleanupTerm`: no code.
#
# DIVERGES (the design changes, all of them):
#   * A Windows build has no `tgetent`: its one predicate is the console `tty_size`. It does
#     not look for plterm.dll (`getModuleFunction`), the window of an older swipl-win.exe:
#     the port has no such program, so the C finds no module there.
#   * `tputs` calls its character function from C: the function only collects the bytes of
#     the call, and `tputc` writes them to `user_output` once `tputs` has returned (no Julia
#     IO runs below a C frame, and no engine passes through C).
#   * The buffers upstream `malloc`s are Julia vectors: no `PL_no_memory` path, and
#     `cleanupTerm` frees nothing by hand.

# No upstream twin: the library the pinned libswipl links for the termcap calls (`ldd`).
"The terminal library: termcap's `tgetent` and friends."
const LIBTINFO = os_library("libtinfo.so.6", "ncurses")

# PORT: pl-term.c MAX_TERMBUF
"The size of the termcap buffers (pl-term.c `MAX_TERMBUF`)."
const MAX_TERMBUF = 1024                        # Conforming manual

# PORT: pl-term.c STAT_START
"`GD->terminal.initialised`: not tried yet (pl-term.c `STAT_START`)."
const STAT_START = 0                            # must be false
# PORT: pl-term.c STAT_OK
"`GD->terminal.initialised`: the terminal description is loaded (pl-term.c `STAT_OK`)."
const STAT_OK = 1
# PORT: pl-term.c STAT_ERROR
"`GD->terminal.initialised`: loading it failed (pl-term.c `STAT_ERROR`)."
const STAT_ERROR = 2

# ORIGINAL: <sys/ioctl.h>'s request number (src/os/pl-osnum.jl).
"`ioctl` request: the window size of a terminal."
const TIOCGWINSZ = os_number_ex(:TIOCGWINSZ)

# ORIGINAL: the key of the byte vector of one `tputs` call in the task's local storage.
const _TPUTS_BYTES = :logickernel_tputs

# PORT: pl-term.c cleanupTerm
# DIVERGES: the database is an argument; the entries and buffers are Julia's to free.
"Forget the capability table and the terminal description of `gd` (pl-term.c)."
function cleanupTerm(gd::PL_global_data{T})::Nothing where {T}
    t = gd.terminal
    t._capabilities = nothing
    t._buf_area = nothing
    t._string_area = nothing
    t._string_area_end = 0
    t.initialised = STAT_START
    return nothing
end

# PORT: pl-term.c initTerm
# DIVERGES: the database is `ld`'s; `string_area_end` is the offset in `_string_area`.
"Load the description of the terminal `TERM` once; false after a failure, raised at the
first call only (pl-term.c)."
function initTerm(ld::PL_local_data{T})::Bool where {T}
    t = _query_gd(ld).terminal
    if t.initialised == STAT_START
        t._capabilities === nothing && (t._capabilities = Dict{word, term_entry{T}}())
        t.initialised = STAT_ERROR
        term = Getenv("TERM", 100)                      # char term[100]
        if term === nothing
            env = PL_new_term_ref(ld)
            PL_put_atom(ld, env, mk_sym(T, :TERM))
            PL_error(ld, ERR_EXISTENCE, mk_sym(T, :environment), env)
            return false                                # goto out
        end
        buf = t._buf_area
        buf === nothing && (buf = t._buf_area = zeros(UInt8, MAX_TERMBUF))
        t._string_area === nothing && (t._string_area = zeros(UInt8, MAX_TERMBUF))
        t._string_area_end = 0
        rc = GC.@preserve buf ccall(
            (:tgetent, LIBTINFO), Cint, (Ptr{UInt8}, Cstring), pointer(buf), term
        )
        if rc == -1
            db = PL_new_term_ref(ld)
            PL_put_atom(ld, db, mk_sym(T, :termcap))
            PL_error(
                ld, "", 0, "tgetent() cannot read database", ERR_PERMISSION,
                mk_sym(T, :file), mk_sym(T, :read), db
            )
            return false
        elseif rc != 1
            name = PL_new_term_ref(ld)
            PL_put_atom_chars(ld, name, Vector{UInt8}(term))
            PL_error(ld, ERR_EXISTENCE, mk_sym(T, :terminal), name)
            return false
        end
        t.initialised = STAT_OK
    end
    return t.initialised == STAT_OK
end

# ORIGINAL: C's reading of an atom's bytes as a string: they end at the first 0.
"The bytes of the atom `a` up to the first 0, as a `String`."
function _term_atom_text(ld::PL_local_data{T}, a::T)::String where {T}
    bytes = PL_atom_chars(ld, a)
    z = findfirst(==(0x00), bytes)
    return String(bytes[1:(z === nothing ? length(bytes) : z - 1)])
end

# PORT: pl-term.c lookupEntry
# DIVERGES: the value is `nothing`, the number or the atom, where upstream holds a word (0:
# none).
"The capability `name`, read as `type` and remembered by its name; `nothing` with no
terminal or a wrong type (pl-term.c)."
function lookupEntry(
    ld::PL_local_data{T}, name::T, type::T
)::Union{Nothing, term_entry{T}} where {T}
    gd = _query_gd(ld)
    t = gd.terminal
    key = _atom_word!(ld, name)
    PL_LOCK(gd, L_TERM)
    try
        caps = t._capabilities
        if caps !== nothing
            found = get(caps, key, nothing)
            found === nothing || return found
        end
        initTerm(ld) || return nothing
        caps = t._capabilities::Dict{word, term_entry{T}}
        type_w = _atom_word!(ld, type)
        value::Union{Nothing, Int, T} = nothing
        if type_w == _atom_word!(ld, mk_sym(T, :number))
            cap = _term_atom_text(ld, name)
            n = Int(ccall((:tgetnum, LIBTINFO), Cint, (Cstring,), cap))
            n != -1 && (value = n)
        elseif type_w == _atom_word!(ld, mk_sym(T, :bool))
            cap = _term_atom_text(ld, name)
            b = Int(ccall((:tgetflag, LIBTINFO), Cint, (Cstring,), cap))
            b != -1 && (value = mk_sym(T, b != 0 ? :on : :off))
        elseif type_w == _atom_word!(ld, mk_sym(T, :string))
            value = _term_tgetstr(ld, _term_atom_text(ld, name))
        else
            obj = PL_new_term_ref(ld)
            PL_put_atom(ld, obj, type)
            PL_domain_error(ld, "termcap_type", obj)
            return nothing
        end
        e = term_entry{T}(type, name, value)
        caps[key] = e
        return e
    finally
        PL_UNLOCK(gd, L_TERM)
    end
end

# ORIGINAL: the `tgetstr` arm of `lookupEntry`: the call and `PL_new_atom` of what it
# answers. The entry keeps the reference that upstream's `PL_new_atom` answers with; here the lookup's reference is the
# engine's, so the entry's is taken by `PL_register_atom`. As upstream, `cleanupTerm` does not give it back, and the name
# of the entry (the key of the table) is not counted.
"The atom of the string capability `name`, `nothing` when the terminal has none."
function _term_tgetstr(ld::PL_local_data{T}, name::String)::Union{Nothing, T} where {T}
    t = _query_gd(ld).terminal
    area = t._string_area::Vector{UInt8}
    GC.@preserve area begin
        base = pointer(area)
        area_end = Ref{Ptr{UInt8}}(base + t._string_area_end)
        s = ccall(
            (:tgetstr, LIBTINFO), Ptr{UInt8}, (Cstring, Ref{Ptr{UInt8}}), name, area_end
        )
        t._string_area_end = Int(area_end[] - base)
        s == C_NULL && return nothing
        a = PL_new_atom(ld, Vector{UInt8}(unsafe_string(s)))
        PL_register_atom(ld, a)                                     # locked: ok
        return a
    end
end

# PORT: pl-term.c tty_get_capability as pl_tty_get_capability3_va
# (PRED_IMPL("tty_get_capability", 3, tty_get_capability, 0))
"`tty_get_capability(+Name, +Type, -Value)`: a capability of the terminal; fails when it has
none (pl-term.c)."
function pl_tty_get_capability3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    n = PL_get_atom_ex(ld, PL__t0)
    n === nothing && return FFALSE
    t = PL_get_atom_ex(ld, PL__t0 + 1)
    t === nothing && return FFALSE
    e = lookupEntry(ld, n, t)
    e === nothing && return FFALSE
    v = e.value
    v === nothing && return FFALSE
    value = PL__t0 + 2
    rc = v isa Int ? PL_unify_integer(ld, value, v) : PL_unify_atom(ld, value, v)
    return rc ? FTRUE : FFALSE
end

# PORT: pl-term.c tputc
"Write the character `chr` to `user_output` (pl-term.c)."
function tputc(ld::PL_local_data, chr::Int)::Int
    s = Suser_output(ld)
    s === nothing && return -1
    return Sputc(chr, s)
end

# ORIGINAL: the function `tputs` calls from C (see the header's DIVERGES).
"Keep the byte `chr` of the running `tputs` call."
function _tputc_collect(chr::Cint)::Cint
    push!(task_local_storage(_TPUTS_BYTES)::Vector{UInt8}, chr % UInt8)
    return chr
end

# ORIGINAL: `tputs(s, affcnt, tputc)`; `s` ends in a 0 byte.
"Run `tputs` on `s` and write what it gives with `tputc`."
function _term_tputs(ld::PL_local_data, s::Vector{UInt8}, affcnt::Int)::Nothing
    out = UInt8[]
    task_local_storage(_TPUTS_BYTES, out) do
        putc = @cfunction(_tputc_collect, Cint, (Cint,))
        GC.@preserve s ccall(
            (:tputs, LIBTINFO), Cint, (Ptr{UInt8}, Cint, Ptr{Cvoid}),
            pointer(s), affcnt % Cint, putc
        )
    end
    for c in out
        tputc(ld, Int(c))
    end
    return nothing
end

# PORT: pl-term.c tty_goto as pl_tty_goto2_va
# (PRED_IMPL("tty_goto", 2, tty_goto, 0))
# DIVERGES: a NULL of `tgoto` fails as "OOPS" does; a capability cached as a number counts
# as none.
"`tty_goto(+X, +Y)`: move the cursor, by the terminal's `cm` capability (pl-term.c)."
function pl_tty_goto2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ix = PL_get_integer_ex(ld, PL__t0)
    ix === nothing && return FFALSE
    iy = PL_get_integer_ex(ld, PL__t0 + 1)
    iy === nothing && return FFALSE
    e = lookupEntry(ld, mk_sym(T, :cm), mk_sym(T, :string))
    v = e === nothing ? nothing : e.value
    if v === nothing || v isa Int
        obj = PL_new_term_ref(ld)
        PL_put_atom(ld, obj, mk_sym(T, :cm))
        PL_error(                               # (an error of initTerm is not overruled)
            ld, "tty_goto", 2, "", ERR_EXISTENCE, mk_sym(T, :terminal_capability), obj
        )
        return FFALSE
    end
    cap = _term_atom_text(ld, v)
    p = ccall((:tgoto, LIBTINFO), Ptr{UInt8}, (Cstring, Cint, Cint), cap, ix, iy)
    p == C_NULL && return FFALSE
    s = unsafe_string(p)
    s == "OOPS" && return FFALSE
    _term_tputs(ld, push!(Vector{UInt8}(s), 0x00), 1)
    return FTRUE
end

# PORT: pl-term.c pl_tty_put as pl_tty_put2_va
# (PRED_IMPL("tty_put", 2, pl_tty_put, 0))
"`tty_put(+Atom, +AffectedLines)`: write a control sequence through `tputs` (pl-term.c)."
function pl_tty_put2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s = PL_get_chars(ld, PL__t0, UInt32(CVT_ALL | CVT_EXCEPTION))
    s === nothing && return FFALSE
    n = PL_get_integer_ex(ld, PL__t0 + 1)
    n === nothing && return FFALSE
    _term_tputs(ld, push!(copy(s), 0x00), n)
    return FTRUE
end

@static if Sys.iswindows()
    # the `__WINDOWS__` arm of pl-term.c `tty_size` (:344-379)
    "The size of the console or the one recorded in `user_output` (pl-term.c)."
    function _tty_size_nt(ld::PL_local_data, r::term_t, c::term_t)::Bool
        s = Suser_output(ld)
        size = win32_console_size(s)                    # First, try console app
        if size === nothing
            s === nothing && return notImplemented(ld, "tty_size", 2)
            rc, scols, srows = Sgetttysize(s)
            rc == 0 && srows > 0 && scols > 0 || return notImplemented(ld, "tty_size", 2)
            size = (Int(scols), Int(srows))
        end
        return PL_unify_integer(ld, r, size[2]) && PL_unify_integer(ld, c, size[1])
    end
end

# PORT: pl-term.c tty_size as pl_tty_size2_va
# (PRED_IMPL("tty_size", 2, tty_size, 0), the `TIOCGWINSZ` branch: Linux defines no
# `TIOCGSIZE`)
"`tty_size(-Rows, -Columns)`: the size of the terminal of `user_input` (pl-term.c)."
function pl_tty_size2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    @static if Sys.iswindows()
        return _tty_size_nt(ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE
    end
    sin = Suser_input(ld)
    fd = sin === nothing ? -1 : Sfileno(sin)
    fd < 0 && (fd = 0)
    ws = Ref{NTuple{4, UInt16}}((0x0000, 0x0000, 0x0000, 0x0000))     # struct winsize
    iorval = @ccall ioctl(fd::Cint, TIOCGWINSZ::Culong; ws::Ref{NTuple{4, UInt16}})::Cint
    if iorval != 0
        errno = Int(Base.Libc.errno())
        PL_error(ld, "tty_size", 2, MSG_ERRNO, ERR_SYSCALL, "ioctl", errno)
        return FFALSE
    end
    rows, cols = Int(ws[][1]), Int(ws[][2])
    rc = PL_unify_integer(ld, PL__t0, rows) && PL_unify_integer(ld, PL__t0 + 1, cols)
    return rc ? FTRUE : FFALSE
end

# PORT: pl-term.c BeginPredDefs as PL_predicates_from_term
"pl-term.c's registration table (`BeginPredDefs(term)`), in upstream's order."
const PL_predicates_from_term = @static if Sys.iswindows()    # no HAVE_TGETENT
    (PL_extension("tty_size", 2, pl_tty_size2_va, PL_FA_VARARGS),)
else
    (
        PL_extension("tty_get_capability", 3, pl_tty_get_capability3_va, PL_FA_VARARGS),
        PL_extension("tty_goto", 2, pl_tty_goto2_va, PL_FA_VARARGS),
        PL_extension("tty_put", 2, pl_tty_put2_va, PL_FA_VARARGS),
        PL_extension("tty_size", 2, pl_tty_size2_va, PL_FA_VARARGS)
    )
end
