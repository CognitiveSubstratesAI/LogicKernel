# UPSTREAM: swipl-devel src/os/pl-file.c @ b610936f1d70
# UPSTREAM: swipl-devel src/os/pl-file.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-global.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-incl.h @ b610936f1d70
# UPSTREAM: swipl-devel src/os/pl-stream.c @ b610936f1d70
# UPSTREAM: swipl-devel src/os/SWI-Stream.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-privitf.c @ b610936f1d70
# UPSTREAM: swipl-devel src/os/pl-prologflag.c @ b610936f1d70
# UPSTREAM: swipl-devel src/SWI-Prolog.h @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): re-cite only, no code change (cbf4e189..18168e62 compared, D-0447 Q1) — pl-incl.h: access-only (d755bdc4) ported; ATOM_RESERVE_BATCH is pl-incl.jl:460 (commit 5); the PLFLAG_EPILOG comma is no value; pl-prologflag.c: flags validate_api and the tabling restraint flags ported, 1412ce49 ported. Also re-cited: pl-file.c: set_eof_action, newline mode (cd67bb35, dfc1c55d, 4f259069) ported; shareStandardStream (87fc7589) is in src/os/pl-file.jl; pl-global.h: the tabling fields and LD->profile are in src/pl-global.jl; pl-stream.c: Sshare (87fc7589) is in src/os/pl-stream.jl.
# THE STREAM TABLE, the part the loader needs (R1f): the file name an open stream reads, which
# upstream keeps in the stream's context (`getStreamContext(s)->filename`) and the reader puts in a
# term's source location and a syntax error's `file(…)`. Since R1e's write/1 family (decision 2a,
# user 2026-10-07: the current output a Julia IO the host sets, stdout by default, with the aliases
# `user_output` and `user_error`): THE STANDARD STREAMS — `user_input`, `user_output`, `user_error`
# over the process's stdin, stdout and stderr (`initIO`), `current_input`/`current_output` naming
# them (no see/tell), the host's `set_standard_stream!` — and looking up an output stream by alias
# (`getOutputStream`), with upstream's errors, and a stream's error state (`streamStatus`).
#
# Since R2's S1: STREAM BLOBS, USER ALIASES, `open/3,4` and `close/1,2`. A stream Prolog knows has an
# entry in the database's stream table (`getStreamContext`); an alias is an entry of the alias table
# (`aliasStream`); `open/3,4` (`openStream`) unifies its third argument with the stream's first
# alias or, without one, with a STREAM BLOB (`unify_stream_ref`): an atom of the non-text blob type
# `stream` (`stream_blob`, the BLOB commit's interface: `lookupBlob` + `_blob_term!`), whose payload is
# a `stream_ref` (the stream's number in the table), written `<stream>(0x…)`; `close/1,2`
# (`pl_close`) closes a stream by blob or alias; closing frees the stream's table entry and aliases
# (`freeStream`, which upstream runs as the close hook). NOT PORTED: the rest of the stream table —
# input streams for read/1, the
# current-stream predicates, `open_null_stream/1`, `see/tell`, `with_output_to/2` and the output
# redirection (O1); no atom/stream garbage collection (a blob is never
# freed: a closed stream's blob stays a blob, its stream gone from the table).

# PORT: pl-file.c fileNameStream
# Upstream's `getStreamContext` here makes the stream known to Prolog; each caller has a stream that is known by then (the reader uses
# `fileNameStreamLocked`, which makes none). The name is in the database's `stream_filenames`
# (src/pl-global.jl), upstream's in the stream's context; L_FILE as upstream, not taken again by a task that holds it.
"The name of the file `s` reads, or `nothing` (pl-file.c)."
function fileNameStream(gd::PL_global_data{T}, s::IOSTREAM)::Union{Nothing, T} where {T}
    taken = PL_LOCK_unheld(gd, L_FILE)              # pl-file.c:532
    try
        return get(gd.stream_filenames, s, nothing)::Union{Nothing, T}
    finally
        PL_UNLOCK_taken(gd, L_FILE, taken)          # pl-file.c:534
    end
end

# PORT: pl-file.c fileNameStreamLocked
# SYNC: 10.1.21
# DIVERGES: L_FILE is taken here too: upstream reads the stream's own context, which its caller's lock on the stream keeps, ours reads the
# database's `stream_filenames`, a table that other streams' names change meanwhile. The answer is the same.
"As `fileNameStream`, for a caller that holds the lock of `s`, e.g. the reader (pl-file.c)."
function fileNameStreamLocked(
    gd::PL_global_data{T}, s::IOSTREAM
)::Union{Nothing, T} where {T}
    return fileNameStream(gd, s)
end

# PORT: pl-file.c setFileNameStream_unlocked
# Representation: as `fileNameStream`; `nothing` is upstream's NULL_ATOM — it, or `''`, forgets the
# stream's name; `ld` is the argument (the atom counts). The caller has registered `name` and holds L_FILE.
"Record that `s` reads the file named `name`, the caller holding the lock (pl-file.c)."
function setFileNameStream_unlocked(
    ld::PL_local_data{T}, gd::PL_global_data{T}, s::IOSTREAM, name::Union{Nothing, T}
)::Nothing where {T}
    old = get(gd.stream_filenames, s, nothing)::Union{Nothing, T}
    if old !== nothing                              # if ( ctx->filename )
        PL_unregister_atom(ld, old)
        delete!(gd.stream_filenames, s)             # ctx->filename = NULL_ATOM
    end
    if name !== nothing && !_sym_is(name, Symbol(""))  # name != NULL_ATOM && name != ATOM_
        gd.stream_filenames[s] = name
    end
    return nothing
end

# PORT: pl-file.c setFileNameStream
# Representation: as `fileNameStream`; `nothing` is upstream's NULL_ATOM (`setFileNameStream_unlocked`);
# `ld` is the argument. The register is before the call (upstream: after it, under the lock), so that the new name
# holds its reference when the old one is dropped.
"Record that `s` reads the file named `name` (pl-file.c)."
function setFileNameStream(
    ld::PL_local_data{T}, gd::PL_global_data{T}, s::IOSTREAM, name::Union{Nothing, T}
)::Bool where {T}
    name === nothing || PL_register_atom(ld, name)
    PL_LOCK(gd, L_FILE)                             # pl-file.c:519
    try
        setFileNameStream_unlocked(ld, gd, s, name)
    finally
        PL_UNLOCK(gd, L_FILE)                       # pl-file.c:522
    end
    return true
end

# ── the standard streams (since R1e's write/1 family) ───────────────────────────────────────────

# PORT: pl-file.h SNO_USER_INPUT
"The index of `user_input` among the standard streams (pl-file.h)."
const SNO_USER_INPUT = 0
# PORT: pl-file.h SNO_USER_OUTPUT
"The index of `user_output` among the standard streams (pl-file.h)."
const SNO_USER_OUTPUT = 1
# PORT: pl-file.h SNO_USER_ERROR
"The index of `user_error` among the standard streams (pl-file.h)."
const SNO_USER_ERROR = 2
# PORT: pl-file.h SNO_CURRENT_INPUT
"The index of `current_input` among the standard streams (pl-file.h)."
const SNO_CURRENT_INPUT = 3
# PORT: pl-file.h SNO_CURRENT_OUTPUT
"The index of `current_output` among the standard streams (pl-file.h)."
const SNO_CURRENT_OUTPUT = 4
# PORT: pl-file.h SNO_PROTOCOL
"The index of `protocol` among the standard streams (pl-file.h)."
const SNO_PROTOCOL = 5

# PORT: pl-file.h ST_FALSE
"`stream_type_check` off (pl-file.h)."
const ST_FALSE = -1
# PORT: pl-file.h ST_LOOSE
"`stream_type_check` loose, the default: a text stream may be written as binary (pl-file.h)."
const ST_LOOSE = 0
# PORT: pl-file.h ST_TRUE
"`stream_type_check` strict (pl-file.h)."
const ST_TRUE = 1

# PORT: pl-file.c SH_ERRORS
"Stream lookup flag: raise an error on failure (pl-file.c)."
const SH_ERRORS = Int(0x01)
# PORT: pl-file.c SH_ALIAS
"Stream lookup flag: allow an alias (pl-file.c)."
const SH_ALIAS = Int(0x02)
# PORT: pl-file.c SH_UNLOCKED
"Stream lookup flag: do not lock the stream (pl-file.c)."
const SH_UNLOCKED = Int(0x04)
# PORT: pl-file.c SH_OUTPUT
"Stream lookup flag: an output stream is wanted (pl-file.c)."
const SH_OUTPUT = Int(0x08)
# PORT: pl-file.c SH_INPUT
"Stream lookup flag: an input stream is wanted (pl-file.c)."
const SH_INPUT = Int(0x10)
# PORT: pl-file.c SH_NOPAIR
"Stream lookup flag: do not allow a stream pair (pl-file.c)."
const SH_NOPAIR = Int(0x20)
# PORT: pl-file.c SH_TRYLOCK
"Stream lookup flag: fail if the stream cannot be locked (pl-file.c)."
const SH_TRYLOCK = Int(0x40)

# PORT: pl-file.c S_DONTCARE
"Stream type wanted: any (pl-file.c `s_type`)."
const S_DONTCARE = 0
# PORT: pl-file.c S_TEXT
"Stream type wanted: a text stream (pl-file.c `s_type`)."
const S_TEXT = 1
# PORT: pl-file.c S_BINARY
"Stream type wanted: a binary stream (pl-file.c `s_type`)."
const S_BINARY = 2

# PORT: pl-global.h Suser_input
"The `user_input` stream, or `nothing` (pl-global.h)."
Suser_input(ld::PL_local_data) = ld.IO_streams[SNO_USER_INPUT + 1]
# PORT: pl-global.h Suser_output
"The `user_output` stream, or `nothing` (pl-global.h)."
Suser_output(ld::PL_local_data) = ld.IO_streams[SNO_USER_OUTPUT + 1]
# PORT: pl-global.h Suser_error
"The `user_error` stream, or `nothing` (pl-global.h)."
Suser_error(ld::PL_local_data) = ld.IO_streams[SNO_USER_ERROR + 1]
# PORT: pl-global.h Scurin
"The current input stream, or `nothing` (pl-global.h)."
Scurin(ld::PL_local_data) = ld.IO_streams[SNO_CURRENT_INPUT + 1]
# PORT: pl-global.h Scurout
"The current output stream, or `nothing` (pl-global.h)."
Scurout(ld::PL_local_data) = ld.IO_streams[SNO_CURRENT_OUTPUT + 1]

# PORT-Q6: the stream layer's functions on the process's standard streams (pl-stream.c `S__iob`). Upstream's
# `Sinput`, `Soutput` and `Serror` are `&S__iob[0..2]`, one set per process; the kernel keeps them in the
# engine's `S__iob` (`initIO`), one vector for an engine and the threads it starts (`copyStandardStreams`); `process_stream` reads
# it. `user_input`, `user_output` and `user_error` are the same streams until `set_stream(S, alias(user_output))` and its kin
# bind another.
# So a message upstream writes to `Serror` (`Sdprintf`) does not follow `set_stream(S, alias(user_error))`: a host or a test that
# captures it replaces the process's stream (`set_standard_stream!`, or the element of `S__iob`).

# PORT: SWI-Stream.h Sinput
"The process's standard input stream, whatever `user_input` is bound to; `nothing` before `initIO` (SWI-Stream.h)."
Sinput(ld::PL_local_data)::Union{Nothing, IOSTREAM} = ld.S__iob[SNO_USER_INPUT + 1]
# PORT: SWI-Stream.h Soutput
"The process's standard output stream, whatever `user_output` is bound to; `nothing` before `initIO` (SWI-Stream.h)."
Soutput(ld::PL_local_data)::Union{Nothing, IOSTREAM} = ld.S__iob[SNO_USER_OUTPUT + 1]
# PORT: SWI-Stream.h Serror
"The process's standard error stream, whatever `user_error` is bound to; `nothing` before `initIO` (SWI-Stream.h)."
Serror(ld::PL_local_data)::Union{Nothing, IOSTREAM} = ld.S__iob[SNO_USER_ERROR + 1]

# ORIGINAL: upstream names the elements of `S__iob` by the macros `Sinput`, `Soutput` and `Serror`.
"The process's own stream for `SNO_USER_INPUT`, `SNO_USER_OUTPUT` or `SNO_USER_ERROR`, whatever that name is bound to now; `nothing` before `initIO`."
process_stream(ld::PL_local_data, i::Int)::Union{Nothing, IOSTREAM} = ld.S__iob[i + 1]

# PORT: pl-stream.c S__getiob
# (the three streams as a tuple, where upstream returns the address of the array `S__iob`)
"The process's own streams in the order of `S__iob`: input, output, error; `nothing` for one not there (pl-stream.c)."
S__getiob(ld::PL_local_data) = (
    process_stream(ld, SNO_USER_INPUT), process_stream(ld, SNO_USER_OUTPUT),
    process_stream(ld, SNO_USER_ERROR)
)

# PORT: pl-stream.c Sname
# (upstream defines it under `DEBUG_IO_LOCKS` only)
"The name of the process's own stream `s` — \"error\", \"input\", \"output\" — or \"?\" (pl-stream.c)."
function Sname(ld::PL_local_data, s::IOSTREAM)::String
    in, out, err = S__getiob(ld)
    s === err && return "error"
    s === in && return "input"
    s === out && return "output"
    return "?"
end

# PORT: pl-file.c standardStreams
# (a tuple of the atoms' texts)
"The names of the standard streams, by `SNO_*` index (pl-file.c)."
const standardStreams = (
    :user_input, :user_output, :user_error, :current_input, :current_output, :protocol
)

# PORT: pl-file.c standardStreamIndexFromName
"The `SNO_*` index of the standard stream named `name`, or -1 (pl-file.c)."
function standardStreamIndexFromName(ld::PL_local_data{T}, name::T)::Int where {T}
    for (i, a) in enumerate(standardStreams)
        sym_key(mk_sym(T, a)) == sym_key(name) && return i - 1
    end
    return -1
end

# PORT: pl-file.c standardStreamIndexFromStream
"The `SNO_*` index of the standard stream `s` is, or -1 (pl-file.c)."
function standardStreamIndexFromStream(ld::PL_local_data, s::IOSTREAM)::Int
    for i in 0:SNO_PROTOCOL
        ld.IO_streams[i + 1] === s && return i
    end
    return -1
end

# PORT: pl-stream.c SinitStreams as _std_stream
# DIVERGES: one stream at a time and per local data (`initIO`), not the loop over the process's `S__iob` once (`S__initialised`):
# `SIO_ISATTY` stays only on a terminal (upstream also swaps `Sttyfunctions` for `Sfilefunctions`: one function set here); the
# encoding is `Snew`'s (`initEncoding` of the engine `ld` at each call, not once);
# the mutex and the newline mode are `Snew`'s (`SIO_STDIO` has no `SIO_NOMUTEX`); no `_setmode`: a Julia IO is binary.
# A standard stream over `io` with `flags` (pl-stream.c `S__iob0`): `SIO_ISATTY` only on a terminal.
function _std_stream(
    ld::PL_local_data, io::Union{IOStream, IOBuffer, Base.TTY, Base.PipeEndpoint},
    flags::UInt32
)::IOSTREAM
    io isa Base.TTY || (flags &= ~SIO_ISATTY)
    s = Snew(ld, Sjulia_io(io, false), flags, Siofunctions)
    if (flags & SIO_STATIC) != 0                    # S__iob0: STDIO(n, f), `.fileno = n` (whatever descriptor `io` has)
        s.fileno = if (flags & SIO_INPUT) != 0
            0
        elseif (flags & SIO_NBUF) != 0
            2
        else
            1
        end
        s.posbuf.lineno = 0                         # what STDIO(n, f) does not name is 0: the lines count from 0 (`Snew`: from 1),
        s.unicode_atoms = S_UATOMS_ACCEPT           # and the flag `unicode_atoms` does not reach the standard streams
    end
    return s
end

# PORT: pl-stream.c S__iob0 as _std_io
# DIVERGES: the process's Julia IO `io` (Base.stdin, stdout or stderr) when it is one the stream layer
# holds (`Sjulia_io`); any other (a runner's wrapper) gives way to the OS file descriptor `fd` itself
# (`fdio`, not owned): upstream's standard stream `n` is file descriptor `n` whatever it is
# (cbf4e189 pl-stream.c:4479-4492, `STDIO(n, f)`: `.handle = (void *)(n)`).
"The IO standard stream `fd` (0, 1 or 2) reads or writes: `io`, or the file descriptor `fd` (pl-stream.c)."
function _std_io(io::IO, fd::Int)::Union{IOStream, IOBuffer, Base.TTY, Base.PipeEndpoint}
    io isa Union{IOStream, IOBuffer, Base.TTY, Base.PipeEndpoint} && return io
    return fdio(fd, false)
end

# PORT: pl-file.c initIO
# DIVERGES: per local data, when `PL_local_data{T}(gd)` makes it (the host may replace the streams,
# `set_standard_stream!`), where upstream opens them once for the process at start-up (setupProlog,
# pl-setup.c:173, which every thread's local data then references): `Sinput`, `Soutput` and `Serror` (pl-stream.c `S__iob0`'s flags: line-buffered input and output,
# an unbuffered error stream) over Julia's stdin, stdout and stderr (`_std_io`); the three share `Sinput`'s
# position record, as upstream. `ResetTty` gets the three streams (the slots are filled below); `ttytab` and `ttyfileno` are the database's (`gd.os_tty`), written by
# each local data's `initIO`. No protocol stream (`Sprotocol` stays NULL), no alias
# table (the aliases are `standardStreams`); the three streams are made known to Prolog
# (`getStreamContext`, pl-file.c initIO "add for enumeration"). `tty_control` is cleared as upstream does when stdin or stdout is no
# terminal (its `PL_set_prolog_flag` before `GD->io_initialised` is a plain `setPrologFlag`). DIVERGES: until `PL_initialise`
# (`gd.initialised`) the flag is SET from the two streams, not only cleared: the database is a copy of the booted template, whose
# boot process (no terminal) cleared it, where upstream's `initPrologFlags` defines it again in each process. After it, an engine
# made later leaves the flag alone (upstream runs `initIO` once).
"Open the standard streams of `ld` over the process's stdin, stdout and stderr (pl-file.c)."
function initIO(ld::PL_local_data)::Nothing
    sin = _std_stream(
        ld, _std_io(Base.stdin, 0), SIO_STDIO | SIO_LBUF | SIO_INPUT | SIO_NOFEOF
    )
    sout = _std_stream(
        ld, _std_io(Base.stdout, 1), SIO_STDIO | SIO_LBUF | SIO_OUTPUT | SIO_REPPLU
    )
    serr = _std_stream(
        ld, _std_io(Base.stderr, 2), SIO_STDIO | SIO_NBUF | SIO_OUTPUT | SIO_REPPLU
    )
    gd = _query_gd(ld)
    initDefaultsStreamsLocale(gd, sin, sout)        # pl-locale.c initLocale: the first two streams get the default locale
    if !gd.initialised
        istty = (sin.flags & SIO_ISATTY) != 0 && (sout.flags & SIO_ISATTY) != 0
        setPrologFlag(gd, "tty_control", FT_BOOL, istty, PLFLAG_TTY_CONTROL)
        if istty
            setPrologFlagMask!(ld, PLFLAG_TTY_CONTROL)
        else
            clearPrologFlagMask!(ld, PLFLAG_TTY_CONTROL)    # clear PLFLAG_TTY_CONTROL
        end
    end
    ResetTty(ld, sin, sout, serr)
    sin.position = sin.posbuf                       # position logging
    sout.position = sin.posbuf
    serr.position = sin.posbuf
    tty = gd.os_tty                                 # ttytab, ttymodified, ttyfileno
    PushTty(gd, ld, sin, tty.tab, TTY_SAVE)
    tty.modified = false
    tty.fileno = Sfileno(sin)

    ld.S__iob[SNO_USER_INPUT + 1] = sin             # Sinput
    ld.S__iob[SNO_USER_OUTPUT + 1] = sout           # Soutput
    ld.S__iob[SNO_USER_ERROR + 1] = serr            # Serror
    ld.IO_streams[SNO_USER_INPUT + 1] = sin         # Suser_input  = Sinput
    ld.IO_streams[SNO_USER_OUTPUT + 1] = sout       # Suser_output = Soutput
    ld.IO_streams[SNO_USER_ERROR + 1] = serr        # Suser_error  = Serror
    ld.IO_streams[SNO_CURRENT_INPUT + 1] = sin      # Scurin       = Sinput
    ld.IO_streams[SNO_CURRENT_OUTPUT + 1] = sout    # Scurout      = Soutput
    ld.IO_streams[SNO_PROTOCOL + 1] = nothing       # Sprotocol    = NULL
    referenceStandardStreams(ld)
    getStreamContext(ld, sin)                       # add for enumeration
    getStreamContext(ld, sout)
    getStreamContext(ld, serr)
    any(h -> h === _freeStream_hook, close_hooks) || Sclosehook(_freeStream_hook)  # Sclosehook(freeStream)
    ld.IO_initialised = true
    return nothing
end

# ORIGINAL: decision 2a's host interface — upstream's embedding code replaces `Suser_output` and its
# kin through `_PL_streams()`.
"""
    set_standard_stream!(ld, which, io) -> IOSTREAM

Make the standard stream `which` (`SNO_USER_INPUT`, `SNO_USER_OUTPUT` or `SNO_USER_ERROR`) of `ld` a
stream over the Julia IO `io` (a file, a buffer, a terminal or a pipe), with the standard stream's
buffering; `current_input` or `current_output` follows when it named the one replaced. The new stream
is also the one put back when the name is bound to a stream that closes (`S__iob`). The old stream is
flushed, never closed (the host owns its IO).
"""
function set_standard_stream!(
    ld::PL_local_data, which::Int,
    io::Union{IOStream, IOBuffer, Base.TTY, Base.PipeEndpoint}
)::IOSTREAM
    @assert which in (SNO_USER_INPUT, SNO_USER_OUTPUT, SNO_USER_ERROR)
    flags = if which == SNO_USER_INPUT
        SIO_STDIO | SIO_LBUF | SIO_INPUT | SIO_NOFEOF
    elseif which == SNO_USER_OUTPUT
        SIO_STDIO | SIO_LBUF | SIO_OUTPUT | SIO_REPPLU
    else
        SIO_STDIO | SIO_NBUF | SIO_OUTPUT | SIO_REPPLU
    end
    s = _std_stream(ld, io, flags)::IOSTREAM
    initStreamLocale(ld, s)              # pl-stream.c Snew: a new stream gets the current locale
    s.position = s.posbuf
    old = ld.IO_streams[which + 1]
    old === nothing || (old.flags & SIO_OUTPUT) == 0 || Sflush(old)
    setStandardStream(ld, which, s)
    ld.S__iob[which + 1] = s
    cur = which == SNO_USER_INPUT ? SNO_CURRENT_INPUT : SNO_CURRENT_OUTPUT
    if which != SNO_USER_ERROR && ld.IO_streams[cur + 1] === old
        setStandardStream(ld, cur, s)
    end
    return s
end

# ── errors (pl-file.c) ──────────────────────────────────────────────────────────────────────────

# PORT: pl-file.c no_stream
# Representation: the name is the atom's text (upstream: an `atom_t`), used when `t` is 0.
"Raise `existence_error(stream, T)` — `T` the term `t` holds, else `name` (pl-file.c); false."
function no_stream(ld::PL_local_data{T}, t::term_t, name::Symbol)::Bool where {T}
    t != 0 && return PL_error(ld, ERR_EXISTENCE, mk_sym(T, :stream), t)
    return symbol_no_stream(ld, mk_sym(T, name))
end

# PORT: pl-file.c not_a_stream
"Raise `domain_error(stream_or_alias, T)` (`stream` without `SH_ALIAS`) for term `t` (pl-file.c); false."
function not_a_stream(ld::PL_local_data{T}, t::term_t, flags::Int)::Bool where {T}
    PL_error(
        ld, ERR_DOMAIN, mk_sym(T, (flags & SH_ALIAS) != 0 ? :stream_or_alias : :stream), t
    )
    return false
end

# PORT: pl-file.c symbol_no_stream
"Raise `existence_error(stream, Symbol)` (pl-file.c); false."
function symbol_no_stream(ld::PL_local_data{T}, symbol::T)::Bool where {T}
    t = PL_new_term_ref(ld)
    setSlotValue!(ld, t + 1, symbol)                        # PL_put_atom(t, symbol)
    return no_stream(ld, t, :stream)
end

# PORT: pl-file.c symbol_not_a_stream
"Raise `domain_error(stream_or_alias, Symbol)` (pl-file.c); false."
function symbol_not_a_stream(ld::PL_local_data{T}, symbol::T)::Bool where {T}
    t = PL_new_term_ref(ld)
    setSlotValue!(ld, t + 1, symbol)                        # PL_put_atom(t, symbol)
    return not_a_stream(ld, t, SH_ALIAS)
end

# PORT: pl-file.c symbol_stream_wrong_mode
"Raise `permission_error(Action, stream, Symbol)`, 'requested stream has wrong mode' (pl-file.c); false."
function symbol_stream_wrong_mode(
    ld::PL_local_data{T}, symbol::T, action::Symbol
)::Bool where {T}
    t = PL_new_term_ref(ld)
    setSlotValue!(ld, t + 1, symbol)                        # PL_put_atom(t, symbol)
    return PL_error(
        ld, "", 0, "requested stream has wrong mode", ERR_PERMISSION, mk_sym(T, action),
        mk_sym(T, :stream), t
    )
end

# ── handles (pl-file.c) ─────────────────────────────────────────────────────────────────────────

# PORT: pl-file.c check_stream_mode
"Whether `s` has the mode `flags` asks for (`SH_INPUT`, `SH_OUTPUT`); if not, the error (pl-file.c)."
function check_stream_mode(
    ld::PL_local_data{T}, a::T, s::IOSTREAM, flags::Int
)::Bool where {T}
    action = if (flags & (SH_INPUT | SH_OUTPUT)) == SH_INPUT && (s.flags & SIO_INPUT) == 0
        :read
    elseif (flags & (SH_INPUT | SH_OUTPUT)) == SH_OUTPUT && (s.flags & SIO_OUTPUT) == 0
        :write
    else
        :none
    end

    if action !== :none
        (flags & SH_ERRORS) != 0 && return symbol_stream_wrong_mode(ld, a, action)
        return false
    end

    return true
end

# PORT: pl-file.c get_stream_handle
# DIVERGES: a stream blob's payload names the stream by its number in the database's stream table (see
# the file's header); a blob of a stream closed meanwhile is no stream (`existence_error`), its entry
# being gone from the table (upstream: `s->erased`). A pair (both `read` and `write`) selects its
# output stream for `SH_OUTPUT`, its input stream for `SH_INPUT`, else (`SH_NOPAIR`) the flag
# `error_ambiguous_stream_pair` decides between `type_error(stream, Pair)` and a warning message and the
# input stream; no `assert` on the reference counts. The alias table is the standard streams' names and the user aliases; returns the
# stream, locked (`getStream`; `tryGetStream` for `SH_TRYLOCK`; unlocked for `SH_UNLOCKED`), or `nothing`. A standard name whose stream is NULL is
# `existence_error(stream, Name)`: upstream's `goto noent` since its fix cd76c1a
# (docs/upstream_reports.md #13), and what the kernel did before it.
"The stream the blob or atom `a` names, as `flags` (`SH_*`) ask, or `nothing` with the error raised (pl-file.c)."
function get_stream_handle(
    ld::PL_local_data{T}, a::T, flags::Int
)::Union{Nothing, IOSTREAM} where {T}
    gd = _query_gd(ld)
    ref = _stream_ref_of(ld, a)
    if ref !== nothing                              # type == &stream_blob
        local sn::Int
        if ref.read != 0
            if ref.write != 0
                if (flags & SH_OUTPUT) != 0
                    sn = ref.write
                elseif (flags & SH_INPUT) != 0
                    sn = ref.read
                elseif (flags & SH_NOPAIR) != 0
                    if truePrologFlag(ld, PLFLAG_ERROR_AMBIGUOUS_STREAM_PAIR)
                        symbol_stream_pair_not_allowed(ld, a)   # the error, false
                        return nothing
                    else
                        t = PL_new_term_ref(ld)
                        setSlotValue!(ld, t + 1, a)             # PL_put_atom(t, a)
                        printMessage(
                            ld, :warning, _message_term(ld, :ambiguous_stream_pair, t)
                        ) || return nothing
                        sn = ref.read
                    end
                else
                    sn = ref.read
                end
            else
                sn = ref.read
            end
        else
            sn = ref.write
        end
        s = _stream_of(gd, sn)
        if s === nothing || s.erased                # if ( s->erased ) goto noent
            (flags & SH_ERRORS) != 0 && symbol_no_stream(ld, a)
            return nothing
        end

        check_stream_mode(ld, a, s, flags) || return nothing
        if (flags & SH_UNLOCKED) != 0
            return s
        elseif (flags & SH_TRYLOCK) != 0
            return tryGetStream(s)                  # no exception
        end
        locked = getStream(s)
        locked === nothing && symbol_no_stream(ld, a)
        return locked
    end

    if kind(a) === SYM
        n = standardStreamIndexFromName(ld, a)      # lookupHTableWP(streamAliases, a)
        if n >= 0
            stream = ld.IO_streams[n + 1]           # LD->IO.streams[n]
            if stream !== nothing && stream.magic == SIO_CMAGIC     # closed by another thread
                taken = PL_LOCK_unheld(gd, L_FILE)
                try
                    stream = restoreStandardStream(ld, n)
                finally
                    PL_UNLOCK_taken(gd, L_FILE, taken)
                end
            end
        else
            # Representation: the alias table is a `Dict`, so the SH_UNLOCKED reader takes L_FILE too (upstream's table needs none)
            taken = PL_LOCK_unheld(gd, L_FILE)
            try
                stream = get(gd.stream_aliases, sym_key(a), nothing)
            finally
                PL_UNLOCK_taken(gd, L_FILE, taken)
            end
        end
        if stream !== nothing
            if (flags & SH_UNLOCKED) != 0
                if stream.magic == SIO_MAGIC
                    check_stream_mode(ld, a, stream, flags) || return nothing
                    return stream
                end
            elseif (flags & SH_TRYLOCK) != 0
                locked = tryGetStream(stream)
                locked === nothing && return nothing        # no exception
                check_stream_mode(ld, a, locked, flags) || return nothing
                return locked
            else
                locked = getStream(stream)
                if locked !== nothing
                    check_stream_mode(ld, a, locked, flags) || return nothing
                    return locked
                end
            end
        end
    end

    (flags & SH_ERRORS) != 0 && symbol_no_stream(ld, a)     # noent:
    return nothing
end

# PORT: pl-file.c PL_get_stream_from_blob
# Representation: the stream or `nothing` is the result (upstream: a `bool` and `IOSTREAM **s`); `flags` are the `SIO_*` the
# FLI takes.
"The stream the blob or atom `a` names, as the `SIO_*` `flags` ask, or `nothing` with the error raised (pl-file.c)."
function PL_get_stream_from_blob(
    ld::PL_local_data{T}, a::T, flags::UInt32
)::Union{Nothing, IOSTREAM} where {T}
    myflags = SH_ERRORS | SH_ALIAS

    (flags & SIO_INPUT) != 0 && (myflags |= SH_INPUT)
    (flags & SIO_OUTPUT) != 0 && (myflags |= SH_OUTPUT)
    (flags & SIO_TRYLOCK) != 0 && (myflags |= SH_TRYLOCK)
    (flags & SIO_NOERROR) != 0 && (myflags &= ~SH_ERRORS)
    (flags & (SIO_INPUT | SIO_OUTPUT)) == 0 && (myflags |= SH_NOPAIR)

    return get_stream_handle(ld, a, myflags)
end

# PORT: pl-file.c PL_get_stream
# Representation: the stream or `nothing` is the result (upstream: a `bool` and `IOSTREAM **s`); `flags` are the `SIO_*` the
# FLI takes (as `PL_get_stream_from_blob`).
"The stream the term `t` names, as the `SIO_*` `flags` ask, or `nothing` with the error raised (pl-file.c)."
function PL_get_stream(
    ld::PL_local_data{T}, t::term_t, flags::UInt32
)::Union{Nothing, IOSTREAM} where {T}
    a = PL_get_atom(ld, t)
    if a === nothing
        not_a_stream(ld, t, Int(flags))
        return nothing
    end

    return PL_get_stream_from_blob(ld, a, flags)
end

# PORT: pl-file.c checkStreamType
# Representation: returns the error's type (`binary_stream`, `text_stream`), or `nothing` when `s` is of
# the type wanted, where upstream returns a Boolean and writes the type through `error`.
"Whether `s` is a stream of the type `text` asks for: `nothing`, or the error's type (pl-file.c)."
function checkStreamType(ld::PL_local_data, text::Int, s::IOSTREAM)::Union{Nothing, Symbol}
    (text == S_DONTCARE || ld.IO_stream_type_check == ST_FALSE) && return nothing   # no checking

    text == S_TEXT && (s.flags & SIO_TEXT) != 0 && return nothing                     # ok?
    text == S_BINARY && (s.flags & SIO_TEXT) == 0 && return nothing
    if ld.IO_stream_type_check == ST_LOOSE                                            # no
        text == S_TEXT && return nothing
        (s.encoding == ENC_ISO_LATIN_1 || s.encoding == ENC_OCTET) && return nothing
    end

    return text == S_TEXT ? :binary_stream : :text_stream
end

# PORT: pl-file.c getOutputStream
# Representation: returns the stream (locked: the caller's `releaseStream` releases it) or `nothing`.
"""
The output stream term reference `t` names — 0: the current output; `user`: `user_output`; else an
alias — of the type `text` asks for, or `nothing` with upstream's error raised (pl-file.c).
"""
function getOutputStream(
    ld::PL_local_data{T}, t::term_t, text::Int
)::Union{Nothing, IOSTREAM} where {T}
    if t == 0
        s = getStream(Scurout(ld))
        if s === nothing
            no_stream(ld, t, :current_output)
            return nothing
        end
    else
        a = PL_get_atom(ld, t)
        if a === nothing
            not_a_stream(ld, t, SH_ALIAS)
            return nothing
        end

        if isTextAtom(a) && sym_key(a) == sym_key(mk_sym(T, :user))
            s = getStream(Suser_output(ld))
            if s === nothing
                no_stream(ld, t, :user)
                return nothing
            end
        else
            s = get_stream_handle(ld, a, SH_ERRORS | SH_ALIAS | SH_OUTPUT)
            s === nothing && return nothing
        end
    end

    tp = if (s.flags & SIO_OUTPUT) == 0                 # ok:
        :stream
    else
        checkStreamType(ld, text, s)
    end
    tp === nothing && return s
    releaseStream(s) || return nothing

    if t == 0
        t = PL_new_term_ref(ld)
        setSlotValue!(ld, t + 1, mk_sym(T, :current_output))    # PL_put_atom(t, ATOM_current_output)
    end
    PL_error(ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :output), mk_sym(T, tp), t)

    return nothing
end

# PORT: pl-file.c getTextOutputStream
"The text output stream term reference `t` names (0: the current output), or `nothing` (pl-file.c)."
getTextOutputStream(ld::PL_local_data{T}, t::term_t) where {T} =
    getOutputStream(ld, t, S_TEXT)

# PORT: pl-file.c getBinaryOutputStream
"The binary output stream term reference `t` names (0: the current output), or `nothing` (pl-file.c)."
getBinaryOutputStream(ld::PL_local_data{T}, t::term_t) where {T} =
    getOutputStream(ld, t, S_BINARY)

# PORT: pl-file.c getInputStream
# Representation: returns the stream (locked: the caller's `releaseStream` releases it) or `nothing`.
"""
The input stream term reference `t` names — 0: the current input; `user`: `user_input`; else an
alias — of the type `text` asks for, or `nothing` with upstream's error raised (pl-file.c).
"""
function getInputStream(
    ld::PL_local_data{T}, t::term_t, text::Int
)::Union{Nothing, IOSTREAM} where {T}
    if t == 0
        s = getStream(Scurin(ld))
        if s === nothing
            no_stream(ld, t, :current_input)
            return nothing
        end
    else
        a = PL_get_atom(ld, t)
        if a === nothing
            not_a_stream(ld, t, SH_ALIAS)
            return nothing
        end

        if isTextAtom(a) && sym_key(a) == sym_key(mk_sym(T, :user))
            s = getStream(Suser_input(ld))
            if s === nothing
                no_stream(ld, t, :user)
                return nothing
            end
        else
            s = get_stream_handle(ld, a, SH_ERRORS | SH_ALIAS | SH_INPUT)
            s === nothing && return nothing
        end
    end

    tp = if (s.flags & SIO_INPUT) == 0                  # ok:
        :stream
    else
        checkStreamType(ld, text, s)
    end
    tp === nothing && return s
    releaseStream(s) || return nothing

    if t == 0
        t = PL_new_term_ref(ld)
        setSlotValue!(ld, t + 1, mk_sym(T, :current_input))     # PL_put_atom(t, ATOM_current_input)
    end
    PL_error(ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :input), mk_sym(T, tp), t)

    return nothing
end

# PORT: pl-file.c getTextInputStream
"The text input stream term reference `t` names (0: the current input), or `nothing` (pl-file.c)."
getTextInputStream(ld::PL_local_data{T}, t::term_t) where {T} =
    getInputStream(ld, t, S_TEXT)

# PORT: pl-file.c getBinaryInputStream
"The binary input stream term reference `t` names (0: the current input), or `nothing` (pl-file.c)."
getBinaryInputStream(ld::PL_local_data{T}, t::term_t) where {T} =
    getInputStream(ld, t, S_BINARY)

# PORT: pl-file.c PL_unify_stream_or_alias
# `unify_stream_ref` makes the blob (see the file's header).
"Unify term reference `t` with the alias of the stream `s`, else with its blob (pl-file.c)."
function PL_unify_stream_or_alias(
    ld::PL_local_data{T}, t::term_t, s::IOSTREAM
)::Bool where {T}
    i = standardStreamIndexFromStream(ld, s)
    (i >= 0 && i < 3) && return PL_unify_atom(ld, t, mk_sym(T, standardStreams[i + 1]))

    gd = _query_gd(ld)
    # Representation: the look at `alias_head` before the lock (pl-file.c:1049) is under it here: the names are a `Dict`'s
    taken = PL_LOCK_unheld(gd, L_FILE)              # pl-file.c:1050
    try
        names = s.context != 0 ? get(gd.stream_alias_names, s.context, nothing) : nothing
        if names !== nothing && !isempty(names)     # (ctx=getExistingStreamContext(s)) && ctx->alias_head
            return PL_unify_atom(ld, t, names[1])
        end
        return unify_stream_ref(ld, t, s)
    finally
        PL_UNLOCK_taken(gd, L_FILE, taken)          # pl-file.c:1055
    end
end

# PORT: pl-file.c closed_stream_error
# SYNC 11.0.4: 964abee0d
# DIVERGES: the blob's data is the stream's number, so a closed stream that never had one gets it here, under L_FILE, as `freeStream` leaves
# it: no entry in the table (#1051), and in `stream_erased` until the last reference to the blob goes.
"Raise `existence_error(stream, S)` for the closed stream `s` (pl-file.c); false."
function closed_stream_error(ld::PL_local_data, s::IOSTREAM)::Bool
    gd = _query_gd(ld)
    PL_LOCK(gd, L_FILE)
    try
        if s.context == 0
            s.context = registry_add!(gd.stream_table, s)
            gd.stream_table[s.context] = nothing
            gd.stream_erased[s.context] = s
        end
    finally
        PL_UNLOCK(gd, L_FILE)
    end
    t = PL_new_term_ref(ld)
    unify_stream_ref(ld, t, s) || return false
    return no_stream(ld, t, :stream)
end

# PORT: pl-file.c register_stream
# SYNC 11.0.4: 964abee0d
# DIVERGES: a closed stream keeps its number (`IOSTREAM.context`), so the first test reads `context_closed` too. The close hook runs `freeStream`
# only for a stream that an engine registered (`_freeStream_hook`): a stream closed while we register it is seen by the second test, which
# takes the entry out again (the hook sets `context_closed`, then reads `ld`; we set `ld`, then read `context_closed`).
"""
Make `s` known to Prolog by giving it a context (pl-file.c). `freeStream` removes the context while holding L_FILE. Creating the first context under
the same lock prevents a closing stream from acquiring a context that close can no longer delete (#1051). Returns false if the stream is closed.
"""
function register_stream(ld::PL_local_data, s::IOSTREAM)::Bool
    closed = false

    if getExistingStreamContext(s) == 0 || s.context_closed
        gd = _query_gd(ld)
        PL_LOCK(gd, L_FILE)
        try
            closed = stream_is_closed(s)
            if !closed
                ctx = getStreamContext(ld, s)
                Threads.atomic_fence()
                if s.context_closed
                    gd.stream_table[ctx] = nothing
                    closed = true
                end
            end
        finally
            PL_UNLOCK(gd, L_FILE)
        end
    end

    return !closed
end

# PORT: pl-file.c PL_unify_stream
# SYNC 11.0.4: 964abee0d
"Unify term reference `t` with the blob of the stream `s`, which Prolog then knows; an existence error if `s` is closed (pl-file.c)."
function PL_unify_stream(ld::PL_local_data, t::term_t, s::IOSTREAM)::Bool
    if PL_is_variable(ld, t) && !register_stream(ld, s)
        return closed_stream_error(ld, s)
    end

    return unify_stream_ref(ld, t, s)
end

# The exception a stream records (pl-stream.c: the `record_t exception` field of an IOSTREAM).
"The exception a stream records (`IOSTREAM.exception`): the record of the ball `Sset_exception` was given (pl-stream.c)."
struct StreamException{T} <: AbstractStreamException
    record::record{T}
end

# ORIGINAL: the `PL_erase(s->exception)` of pl-stream.c for the record a `StreamException{T}` wraps.
"Erase the record of a stream exception: its atom references are given back."
erase_stream_exception!(ld::PL_local_data{T}, ex::StreamException{T}) where {T} =
    PL_erase(ld, ex.record)

# PORT: pl-stream.c Sset_exception
# Representation: the recording is made here, the flags and the field are `Sset_exception(s, ex)` of src/os/pl-stream.jl (the first include,
# which knows neither `record{T}` nor the local data); a zero `ex` is upstream's, a stream of a wrong magic answers -1 as there. The
# pending exception is compared by `compareStandard_cells` with `eq = true` (upstream's `compareStandard(..., true) == CMPEX_EQUAL`).
"Record the exception `ex` references on `s` (SIO_FERR set), or with `ex == 0` drop it; an equal pending exception is cleared, reportStreamError raises it again (pl-stream.c)."
function Sset_exception(ld::PL_local_data{T}, s::IOSTREAM, ex::term_t)::Int where {T}
    (s.magic == SIO_MAGIC && ex != 0) || return Sset_exception(s, nothing, ld)
    r = PL_record(ld, ex)
    pending = PL_exception(ld, 0)
    if pending != 0 &&
        compareStandard_cells(ld, -(ex + 1), -(pending + 1), true) == CMPEX_EQUAL
        PL_clear_exception(ld)
    end
    return Sset_exception(s, StreamException{T}(r), ld)
end

# ORIGINAL: the parts of the signal block of src/os/pl-stream.jl (`S__engine`, `S__signalled`, `S__interrupted`) that need the engine's type.
"The engine of the calling task for a stream that `own` registered: `me`, the engine in the task's slot, when it is of the same database, else that database's main engine, `own` before that is known."
function S__calling_engine(
    own::PL_local_data{T}, me::AbstractLocalData
)::AbstractLocalData where {T}
    gd = own.GD
    gd === nothing && return me
    main = _database_ld(gd)                         # `me`, when it is one of `gd`
    return main === nothing ? own : main
end

"Whether a signal is pending that `ld` would serve now (not in a critical region); the OS signals that came are raised first."
function S__is_signalled(ld::PL_local_data)::Bool
    os_signals_turn!(ld, true)
    return is_signalled_unblocked(ld)
end

"Record the pending exception on `s`: pl-stream.c's `Sset_exception(s, PL_exception(0))`."
S__record_exception(ld::PL_local_data, s::IOSTREAM)::Int =
    Sset_exception(ld, s, PL_exception(ld, 0))

# PORT: pl-file.c isConsoleStream
# (upstream defines the function for `__WINDOWS__`; every other platform has `#define isConsoleStream(s) false`)
"Whether `s` is a console stream whose errors are ignored: on Windows `user_output` and `user_error`, elsewhere none (pl-file.c)."
function isConsoleStream(ld::PL_local_data, s::IOSTREAM)::Bool
    Sys.iswindows() || return false
    i = standardStreamIndexFromStream(ld, s)
    return i >= 1 && i < 3                          # only output streams
end

# PORT: pl-file.c reportStreamError
# Representation: the text of `MSG_ERRNO` is made here (`OsError` of `io_errno`, or of the C library's `errno` when that is 0): this
# form of `PL_error` takes no errno. The engine is an argument, so `!HAS_LD` is always false.
"Raise the error, or print the warning, that the error state of `s` records (pl-file.c)."
function reportStreamError(ld::PL_local_data{T}, s::IOSTREAM)::Bool where {T}
    (_query_gd(ld).halt_cleaning >= CLN_IO || isConsoleStream(ld, s)) && return true

    if (s.flags & (SIO_FERR | SIO_WARN)) != 0
        stream = PL_new_term_ref(ld)
        PL_unify_stream_or_alias(ld, stream, s) || return false

        if (s.flags & SIO_FERR) != 0
            ld.exception_term != 0 && return false

            exr = s.exception
            if exr !== nothing
                ld.exception_processing = true      # allow using spare stack
                fid = PL_open_foreign_frame(ld)
                fid == 0 && return false
                ex = PL_new_term_ref(ld)
                rc = PL_recorded(ld, (exr[]::StreamException{T}).record, ex)
                PL_erase(ld, (exr[]::StreamException{T}).record)    # PL_erase(s->exception)
                s.exception = nothing
                rc && (rc = PL_raise_exception(ld, ex))
                Sclearerr(s, ld)
                PL_close_foreign_frame(ld, fid)
                return rc
            end

            if (s.flags & SIO_INPUT) != 0
                if Sfpasteof(s) != 0
                    return PL_error(
                        ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :input),
                        mk_sym(T, :past_end_of_stream), stream
                    )
                elseif (s.flags & SIO_TIMEOUT) != 0
                    PL_error(ld, "", 0, "", ERR_TIMEOUT, mk_sym(T, :read), stream)
                    Sclearerr(s, ld)
                    return false
                end
                op = :read
            else
                if (s.flags & SIO_TIMEOUT) != 0
                    PL_error(ld, "", 0, "", ERR_TIMEOUT, mk_sym(T, :write), stream)
                    Sclearerr(s, ld)
                    return false
                end
                op = :write
            end

            m = s.message
            if m !== nothing
                msg = m
            else                                    # msg = MSG_ERRNO
                errnum = s.io_errno != 0 ? s.io_errno : Int(Base.Libc.errno())
                if errnum == EPLEXCEPTION           # PL_error(): the signal's exception stands
                    Sclearerr(s, ld)
                    return false
                end
                msg = OsError(errnum)
            end
            PL_error(ld, "", 0, msg, ERR_STREAM_OP, mk_sym(T, op), stream)
            Sclearerr(s, ld)

            return false
        elseif s.encoding_errors && (s.flags & SIO_INPUT) != 0      # encoding_errors(error)
            if ld.exception_term == 0                               # keep e.g. the reader's error
                culprit = PL_new_term_ref(ld)
                PL_unify_term(
                    _query_gd(ld), ld, culprit, PL_FUNCTOR, _err_functor(ld, :encoding, 1),
                    PL_CHARS, codeunits(something(s.message, ""))
                ) && PL_syntax_error_term(ld, culprit, s)
            end
            Sseterr(s, UInt32(0), nothing)

            return false
        else
            rc = printMessage(                      # PL_FUNCTOR_CHARS, "io_warning", 2,
                ld, :warning,                       #   PL_TERM, stream, PL_CHARS, s->message
                _message_term(
                    ld, :io_warning, stream,
                    _err_atom(ld, mk_sym(T, Symbol(something(s.message, ""))))
                )
            )
            Sseterr(s, UInt32(0), nothing)

            return rc
        end
    end

    return true
end

# PORT: pl-file.c releaseStream
"Release `s`: false if that failed, as `Sunlock` (pl-file.c)."
function releaseStream(s::IOSTREAM)::Bool
    s.magic == SIO_MAGIC && return Sunlock(s) == 0
    return true
end

# PORT: pl-file.c tryGetStream
# (`s` is `nothing` for upstream's NULL)
"Lock the stream `s` if it is open and free, without waiting, and return it, else `nothing` (pl-file.c)."
function tryGetStream(s::Union{Nothing, IOSTREAM})::Union{Nothing, IOSTREAM}
    if s !== nothing && s.magic == SIO_MAGIC && StryLock(s) == 0
        if s.magic == SIO_CMAGIC
            Sunlock(s)
            return nothing
        end
        return s
    end

    return nothing
end

# PORT: SWI-Prolog.h REP_FN
# Representation: placed here, by `file_name_to_atom`, not in src/SWI-Prolog.jl; `__WINDOWS__` is `Sys.iswindows()`.
"The representation of a file name: UTF-8 on Windows, else the locale's multibyte (SWI-Prolog.h)."
const REP_FN = Sys.iswindows() ? REP_UTF8 : REP_MB

# PORT: pl-file.c file_name_to_atom
# Representation: `fn` is the filename's bytes without a NUL (upstream `const char *`), so `strlen` is its `length`;
# `PL_free_text` frees nothing (the text is not on the C heap), and the atom is returned as its word (`atom_t`).
"The atom of the 8-bit filename `fn`, in the encoding `REP_FN` names; 0 if it cannot be decoded (pl-file.c)."
function file_name_to_atom(ld::PL_local_data, fn::Vector{UInt8})::UInt64
    enc = if (REP_FN & REP_UTF8) != 0
        ENC_UTF8
    else
        ((REP_FN & REP_MB) != 0 ? ENC_ANSI : ENC_ISO_LATIN_1)
    end
    text = PL_chars_t(fn, length(fn), enc, false)

    return textToAtom(ld.atoms, text, ld)
end

# PORT: pl-file.c streamStatus
"Whether `s` is free of errors and its release succeeds; an error recorded on it is raised (pl-file.c)."
function streamStatus(ld::PL_local_data, s::IOSTREAM)::Bool
    if (s.flags & (SIO_FERR | SIO_WARN)) != 0
        ret = reportStreamError(ld, s)
        return releaseStream(s) && ret
    end
    return releaseStream(s)
end

# PORT: pl-file.c atom_to_encoding_errors_ex
# SYNC: 10.1.21
"""
Set the stream property `encoding_errors(Mode)` of `s` (pl-file.c). With `error`, `reportStreamError` raises
`error(syntax_error(encoding(Message)), _)` for input that cannot be decoded, rather than printing a warning.
"""
function atom_to_encoding_errors_ex(ld::PL_local_data{T}, a::T, s::IOSTREAM)::Bool where {T}
    if _sym_is(a, :error)
        s.encoding_errors = true
    elseif _sym_is(a, :warning)
        s.encoding_errors = false
    else
        t = PL_new_term_ref(ld)
        setSlotValue!(ld, t + 1, a)                         # PL_put_atom(t, a)
        return PL_domain_error(ld, "encoding_errors", t)
    end

    return true
end

# PORT: pl-file.c PL_release_stream_noerror
"Release `s`, a failed release leaving no exception pending; always true (pl-file.c)."
function PL_release_stream_noerror(ld::PL_local_data, s::IOSTREAM)::Bool
    releaseStream(s) || PL_clear_exception(ld)
    return true
end

# PORT: pl-file.c closeFiles
# Representation: `newTableEnumPP(streamContext)` is a copy of the live entries of `PL_global_data.stream_table`, taken first
# (a stream closed meanwhile is skipped by `tryGetStream`), as `$streams_properties` below; `exception_term` is
# `PL_exception(ld, 0)`; `printMessage` takes the message term (`close_on_abort(Stream)` is built with `_message_term`
# where upstream's `PL_FUNCTOR` argument list builds it).
"Close all streams (`all`), or all that are not `SIO_NOCLOSE`, reporting but ignoring errors (pl-file.c)."
function closeFiles(ld::PL_local_data, all::Bool)::Nothing
    gd = _query_gd(ld)
    streams = IOSTREAM[s for s in gd.stream_table if s !== nothing]

    for s in streams
        if all || (s.flags & SIO_NOCLOSE) == 0
            s2 = tryGetStream(s)

            if s2 !== nothing
                if !all
                    t = PL_new_term_ref(ld)

                    PL_unify_stream_or_alias(ld, t, s2)
                    if !printMessage(
                        ld, :informational, _message_term(ld, :close_on_abort, t)
                    )
                        PL_clear_exception(ld)
                    end
                    PL_reset_term_refs(ld, t)
                end

                if !closeStream(ld, s2)
                    ex = PL_exception(ld, 0)
                    if ex != 0
                        printMessage(ld, :warning, ex)      # rc is not checked
                        PL_clear_exception(ld)
                    end
                end
            end
        end
    end
    return nothing
end

# PORT: pl-file.c dieIO
# DIVERGES: `GD->io_initialised` is the local data's `IO_initialised` (initIO sets it per local data), the tables are the
# database's (`stream_aliases`, `stream_table` with the aliases' names and the file names behind it) and the context a standard
# stream gives back (`freeHeap(s->context, ...)`) is its table number, set to 0 (upstream's NULL). `PL_cleanup` (src/pl-init.jl) calls it where the
# process ends or the memory is reclaimed; else it only flushes the two output streams, because `PL_halt` returns the database to `CLN_NORMAL`
# where the seam `gd.halt_exit` is off and a test that embeds the kernel halts again over the same streams.
"Close all streams and drop the stream and alias tables, the standard streams only flushed (pl-file.c)."
function dieIO(ld::PL_local_data)::Nothing
    if ld.IO_initialised
        gd = _query_gd(ld)
        ld.IO_initialised = false

        noprotocol(ld)
        closeFiles(ld, true)

        empty!(gd.stream_aliases)                   # destroyHTableWP(streamAliases)
        for s in S__getiob(ld)                      # S__iob[0..2]
            if s !== nothing && s.context != 0
                delete!(gd.stream_alias_names, s.context)
                delete!(gd.stream_filenames, s)
                s.context = 0                       # freeHeap(s->context, sizeof(stream_context)); s->context = NULL
            end
        end
        empty!(gd.stream_table)                     # destroyHTablePP(streamContext)
        empty!(gd.stream_erased)                    # (the numbers start again: no closed stream, name or flag keeps one)
        empty!(gd.stream_alias_names)
        empty!(gd.stream_context_flags)

        tty = gd.os_tty
        sin = process_stream(ld, SNO_USER_INPUT)    # Sinput
        if sin !== nothing && tty.modified && tty.fileno == Sfileno(sin)
            PopTty(gd, ld, sin, tty.tab, true)
        end
        tty.tab = ttybuf()                          # freeHeap(ttytab.state, 0); memset(&ttytab, 0, sizeof(ttytab))
        tty.modified = false
        tty.fileno = -1
    end
    return nothing
end

# PORT: pl-file.c mbsnrtowcs
# Representation: upstream compiles it only where libc has no `mbsnrtowcs` (`#ifndef HAVE_MBSNRTOWCS`); the kernel calls libc's
# `mbrtowc` as upstream does. `dest` is `nothing` (upstream asserts `dest == NULL`: "incomplete implementation"), `src` the
# reference to the `char *` it advances, `ps` the bytes of the `mbstate_t` (16, as `int_mbscoll`). The caller keeps the bytes `src`
# points into alive. The `DEBUG(1, ...)` message of the bad sequence is not written. No caller: `read_pending_input`'s ENC_ANSI
# case, the one upstream caller, calls glibc's `mbsnrtowcs` (upstream's HAVE_MBSNRTOWCS build does).
"Count the wide characters in the `nms` bytes at `src[]`, advancing `src[]` over them: `typemax(Csize_t)` for a bad sequence (pl-file.c)."
function mbsnrtowcs(
    ::Nothing, src::Base.RefValue{Ptr{UInt8}}, nms::Int, len::Int, ps::Vector{UInt8}
)::Csize_t
    c = Ref{Cwchar_t}(0)
    us = src[]
    es = us + nms
    count = Csize_t(0)

    while us < es
        skip = ccall(
            :mbrtowc, Csize_t, (Ptr{Cwchar_t}, Ptr{UInt8}, Csize_t, Ptr{UInt8}),
            c, us, Csize_t(es - us), ps
        )

        if skip == typemax(Csize_t)                 # (size_t)-1: error
            return skip
        end
        if skip == typemax(Csize_t) - 1             # (size_t)-2: incomplete
            src[] = us
            return count
        end

        count += 1
        us += skip
    end

    src[] = us
    return count
end

# ── stream blobs (pl-file.c), since R2's S1 ─────────────────────────────────────────────────────

# PORT: pl-file.c stream_ref
# DIVERGES: `read` and `write` are the NUMBERS of the streams in the database's stream table
# (`getStreamContext`; 0 for NULL), where upstream holds the `IOSTREAM *`s: a Julia stream is no
# pointer. A pair has both set (`stream_pair/3`).
# SYNC: 11.1.0. Upstream's blob data is now the `IOSTREAM` or the `stream_pair` itself, told apart by the magic number at the same offset
# (`is_stream_pair_data`), and `data_stream_ref`, `blob_stream_ref` make the two pointers of it; here the two numbers ARE the data, so
# these three have no code. `get_stream_ref` (the same, for an atom that may be no stream) is `_stream_ref_of` below.
"The data of a stream blob (pl-file.c `stream_ref`): the streams it reads and writes, by table number (0: none)."
struct stream_ref
    read::Int
    write::Int
end

# ORIGINAL: the payload bytes of a `stream_ref` (upstream stores the struct's memory).
"The 16 bytes of `ref`: `read` then `write`, little-endian."
_stream_ref_bytes(ref::stream_ref)::Vector{UInt8} =
    collect(reinterpret(UInt8, Int64[ref.read, ref.write]))

# ORIGINAL: the stream blob of `ref` as a term of type `T`: `PL_unify_blob`'s `lookupBlob` (unique by
# payload: one atom per `ref`) and the blob term of its atom word (`_blob_term!`). The caller has the reference
# `lookupBlob` took and drops it (`PL_unregister_atom`) once the term is where it goes, as `PL_unify_blob` does.
"The blob term of type `T` that is the stream blob of `ref`."
function _stream_blob_term(ld::PL_local_data{T}, ref::stream_ref)::T where {T}
    bytes = _stream_ref_bytes(ref)
    w, _ = lookupBlob(ld.atoms, bytes, length(bytes), stream_blob, ld, ld)
    return _blob_term!(ld.atoms, ld.atom_symbols, T, w)
end

# PORT: pl-file.c get_stream_ref as _stream_ref_of
# DIVERGES: the `stream_ref` is returned (`nothing`: `a` is no stream blob); it is read from the blob's bytes (see `stream_ref`).
"The `stream_ref` of the stream blob `a`, or `nothing` (pl-file.c: `type == &stream_blob`)."
function _stream_ref_of(ld::PL_local_data{T}, a::T)::Union{Nothing, stream_ref} where {T}
    is_blob(a) || return nothing
    at = atomValue(ld.atoms, blob_handle(a))
    at.type === stream_blob || return nothing
    v = reinterpret(Int64, at.name[1:16])
    return stream_ref(Int(v[1]), Int(v[2]))
end

# ORIGINAL: the stream numbered `serial` in the table, or `nothing` (closed, or no such stream).
"The stream the table's entry `serial` holds, or `nothing`."
function _stream_of(gd::PL_global_data, serial::Int)::Union{Nothing, IOSTREAM}
    return 1 <= serial <= length(gd.stream_table) ? gd.stream_table[serial] : nothing
end

# ORIGINAL: the `IOSTREAM *` a `stream_ref` holds (`acquire_stream_ref`, `release_stream_ref`): the table's entry, or, once
# `freeStream` has emptied it, the closed stream a reference keeps (`PL_global_data.stream_erased`).
"The stream a stream blob's number `serial` stands for, closed ones included, or `nothing`."
function _blob_stream(gd::PL_global_data, serial::Int)::Union{Nothing, IOSTREAM}
    s = _stream_of(gd, serial)
    s === nothing || return s
    # Representation: upstream's blob holds the pointer; ours looks it up in a `Dict` that `freeStream` writes under L_FILE
    taken = PL_LOCK_unheld(gd, L_FILE)
    try
        return get(gd.stream_erased, serial, nothing)
    finally
        PL_UNLOCK_taken(gd, L_FILE, taken)
    end
end

# ORIGINAL (S13DICTLK): drop the entry of a closed stream whose last reference goes; L_FILE is not held across the close
# (`gc_close_stream` reaches `freeStream`, which takes it).
"Forget the closed stream number `serial`."
function _forget_erased(gd::PL_global_data, serial::Int)::Nothing
    taken = PL_LOCK_unheld(gd, L_FILE)
    try
        delete!(gd.stream_erased, serial)
    finally
        PL_UNLOCK_taken(gd, L_FILE, taken)
    end
    return nothing
end

# ORIGINAL: the `%p` of `write_stream_ref`/`save_stream_ref`: a stream's table number in hex with `0x`.
"The table number `n` as `0x…` hex (the `%p` of pl-file.c's stream blob callbacks)."
_stream_ref_hex(n::Int)::String = "0x" * string(n; base=16)

# PORT: pl-file.c write_stream_ref
# DIVERGES: the body of the `write` slot of `stream_blob`, taking the `stream_ref`; the
# `%p` of each stream is its number in the table (`stream_ref`), in hex with `0x` as `%p` prints; `s` is the output stream
# (`Sfprintf` is `Sfputs`); `aref`'s payload is `ref`; `flags` is unused, as upstream.
"Write the stream blob `ref` as `<stream>(0x…)` or `<stream>(0x…,0x…)` to `s` (pl-file.c `write_stream_ref`); true."
function write_stream_ref(s::IOSTREAM, ref::stream_ref, flags::Int)::Bool
    text = if ref.read != 0 && ref.write != 0
        "<stream>(" * _stream_ref_hex(ref.read) * "," * _stream_ref_hex(ref.write) * ")"
    elseif ref.read != 0
        "<stream>(" * _stream_ref_hex(ref.read) * ")"
    else
        "<stream>(" * _stream_ref_hex(ref.write) * ")"
    end
    Sfputs(Vector{UInt8}(codeunits(text)), s)
    return true
end

# PORT: pl-file.c acquire_stream_ref
# Representation: the database and the `stream_ref` are the arguments (the slot below reads `ref` from the atom); the streams are
# found by their table numbers (`_blob_stream`); a number with no stream is skipped.
"Take a reference on each stream the blob `ref` holds (pl-file.c `acquire_stream_ref`)."
function acquire_stream_ref(gd::PL_global_data, ref::stream_ref)::Nothing
    if ref.read != 0
        s = _blob_stream(gd, ref.read)
        s === nothing || Sacquire(s)
    end
    if ref.write != 0
        s = _blob_stream(gd, ref.write)
        s === nothing || Sacquire(s)
    end
    return nothing
end

# ORIGINAL: `write_stream_ref`'s text for the AGC warning of `gc_close_stream` (pl-file.c's `write_stream_ref(Serror, aref, 0)`):
# `<stream>(0x…)` or `<stream>(0x…,0x…)`, the numbers in the table as the `%p`s.
"The text `<stream>(0x…)` of the stream blob `ref`."
function _stream_ref_text(ref::stream_ref)::String
    ref.read != 0 && ref.write != 0 &&
        return "<stream>(0x" * string(ref.read; base=16) * ",0x" *
               string(ref.write; base=16) * ")"
    return "<stream>(0x" * string(ref.read != 0 ? ref.read : ref.write; base=16) * ")"
end

# PORT: pl-file.c gc_close_stream
# DIVERGES: `aref` is the blob's `stream_ref` `ref`; called by `release_stream`; SYNC: 10.1.21 (a closed stream is `release_stream`'s); `Sgcclose` is
# `S__close` (see it); the warning is written to `Serror(ld)` by `Sfputs` where upstream's `Sdprintf`
# and `write_stream_ref` print; `&PL_local_data` is `ld`.
"Close the open stream `s` of the unreferenced stream blob `ref` unless it is closed, closing or standard, when the flag `agc_close_streams` is set (pl-file.c)."
function gc_close_stream(ld::PL_local_data, ref::stream_ref, s::IOSTREAM)::Nothing
    if s.magic == SIO_MAGIC && (s.flags & SIO_CLOSING) == 0
        doit = truePrologFlag(ld, PLFLAG_AGC_CLOSE_STREAMS)

        doit = doit && standardStreamIndexFromStream(ld, s) < 0

        if doit
            rc = Sgcclose(s, SIO_CLOSE_TRYLOCK, ld)

            serr = Serror(ld)
            if serr !== nothing && s !== serr
                Slock(serr)
                msg = if rc == 0
                    "WARNING: AGC: closed "
                else
                    "WARNING: AGC: failed to close (locked) "
                end
                Sfputs(msg * _stream_ref_text(ref) * "\n", serr)
                Sunlock(serr)
            end
        end
    end
    return nothing
end

# PORT: pl-file.c save_stream_ref
# DIVERGES: the body of the `save` slot of `stream_blob`, taking the `stream_ref`; `fd` is unused, as upstream; `%p` is the table number (hex, `0x`).
"Refuse to save the stream blob `ref`: a warning, and false (pl-file.c `save_stream_ref`)."
function save_stream_ref(
    gd::PL_global_data{T}, ld::PL_local_data{T}, ref::stream_ref
)::Bool where {T}
    return PL_warningX(
        gd, ld,
        "Cannot save reference to <stream>(" * _stream_ref_hex(ref.read) * "," *
        _stream_ref_hex(ref.write) * ")"
    )
end

# PORT: pl-file.c load_stream_ref
# Representation: the local data is an argument (`PL_new_atom` needs the table); `fd` is not read.
"The atom a loaded stream blob becomes: `<saved-stream-ref>` (pl-file.c `load_stream_ref`)."
function load_stream_ref(ld::PL_local_data, fd::IOSTREAM)::word
    return lookupAtom(_query_gd(ld).atoms, Vector{UInt8}(codeunits("<saved-stream-ref>")))   # PL_new_atom
end

# PORT: pl-file.c would_gc_close
# SYNC: 10.1.21
# DIVERGES: the stream is its table number (`_stream_of`), 0 for none; `LD` is the argument.
"""
Whether releasing our reference to the stream `serial` would make `gc_close_stream` close it (pl-file.c). Closing calls the close function of the
stream, which may call Prolog.
"""
function would_gc_close(ld::PL_local_data, serial::Int)::Bool
    serial == 0 && return false
    s = _stream_of(_query_gd(ld), serial)           # a stream that left the table is closed: no L_FILE for it here

    return s !== nothing && SIO_REF_COUNT(s.references[]) == 1 &&
           !s.erased && s.magic == SIO_MAGIC && (s.flags & SIO_CLOSING) == 0 &&
           truePrologFlag(ld, PLFLAG_AGC_CLOSE_STREAMS) &&
           standardStreamIndexFromStream(ld, s) < 0
end

# PORT: pl-file.c release_stream
# SYNC: 10.1.21
# DIVERGES: `aref` is the blob's `stream_ref` `ref`, `serial` the table number of `s` in it; of `unallocStream` only the erase of the recorded
# exception is made (Julia's GC owns the stream), and the closed stream leaves `stream_erased`.
"""
Drop the reference of the stream blob `ref` to `s` (pl-file.c). If it is the last reference to an open stream we may close it. We keep our reference
while doing so: a concurrent close by another thread then cannot free the stream under us. Whoever drops the last reference to a closed stream frees
it (`Sunreference_free`).
"""
function release_stream(
    ld::PL_local_data, ref::stream_ref, serial::Int, s::IOSTREAM
)::Nothing
    if SIO_REF_COUNT(s.references[]) == 1
        gc_close_stream(ld, ref, s)
    end
    if Sunreference_free(s)
        _forget_erased(_query_gd(ld), serial)
        S__erase_exception(s, ld)                   # unallocStream(s)
    end
    return nothing
end

# PORT: pl-file.c unlink_stream_pair
# SYNC: 10.1.21
# DIVERGES: a pair has no record to unlink (its payload is the two numbers). What L_FILE guards here is `stream_erased`, where a closed stream is
# found: the reference to such a stream is dropped here, under the lock, so that `release_stream` does not wait for L_FILE for it. The answer is the
# two streams still in the table, or `nothing` where upstream answers false.
"""
The open streams of the stream blob `ref`, which is being released; the references to its closed ones are dropped (pl-file.c). We may run with
L_REHASH_ATOMS held, while `stream_property/2` holds L_FILE while creating stream handles. So we only try L_FILE and refuse the release if it is busy.
"""
function unlink_stream_pair(
    ld::PL_local_data, ref::stream_ref
)::Union{Nothing, Tuple{Union{Nothing, IOSTREAM}, Union{Nothing, IOSTREAM}}}
    gd = _query_gd(ld)
    pair = ref.read != 0 && ref.write != 0
    r = _stream_of(gd, ref.read)
    w = _stream_of(gd, ref.write)
    if pair || (ref.read != 0 && r === nothing) || (ref.write != 0 && w === nothing)
        PL_TRYLOCK(gd, L_FILE) || return nothing
        try
            r = _stream_of(gd, ref.read)            # freeStream moves a stream to stream_erased under L_FILE
            w = _stream_of(gd, ref.write)
            r === nothing && _release_erased(ld, gd, ref.read)
            w === nothing && _release_erased(ld, gd, ref.write)
        finally
            PL_UNLOCK(gd, L_FILE)
        end
    end
    return (r, w)
end

# ORIGINAL: `release_stream` for a stream that has left the table: it is closed, so nothing is left to close. L_FILE is held.
"Drop a stream blob's reference to the closed stream number `serial`, if there is one."
function _release_erased(ld::PL_local_data, gd::PL_global_data, serial::Int)::Nothing
    s = get(gd.stream_erased, serial, nothing)
    if s !== nothing && Sunreference_free(s)
        delete!(gd.stream_erased, serial)
        S__erase_exception(s, ld)                   # unallocStream(s): the last reference
    end
    return nothing
end

# PORT: pl-file.c release_stream_ref
# Representation: the body of the `release` slot of `stream_blob`; `aref` is the blob's `stream_ref` `ref`, its streams found by their table
# numbers (a closed stream has left the table and is found in `stream_erased` until its last reference goes: `unlink_stream_pair`;
# if another holder drops that one by `Srelease`, the entry stays until the database's cleanup); `ld` is `&PL_local_data` of `gc_close_stream`.
# SYNC: 10.1.21
"""
Release the references the stream blob `ref` holds, closing a stream left unreferenced (pl-file.c). A thread's sweep of its local atoms must not
call Prolog, so there the answer is false if an open stream would be closed: the sweep then promotes the handle, and the atom collector closes the stream.
"""
function release_stream_ref(ld::PL_local_data, ref::stream_ref)::Bool
    if ld.atoms_local.sweeping &&
        (would_gc_close(ld, ref.read) || would_gc_close(ld, ref.write))
        return false
    end

    streams = unlink_stream_pair(ld, ref)
    streams === nothing && return false
    r, w = streams

    r === nothing || release_stream(ld, ref, ref.read, r)
    w === nothing || release_stream(ld, ref, ref.write, w)

    return true
end

# ORIGINAL: `write_stream_ref` and `save_stream_ref` in the form of the `write` and `save` slots of `PL_blob_t`; the
# `stream_ref` is read from the payload of the atom word, as `_stream_ref_of` does.
"The `write` slot of `stream_blob`."
function write_stream_ref(ld::PL_local_data, s::IOSTREAM, aref::word, flags::Int)::Bool
    v = reinterpret(Int64, atomValue(ld.atoms, aref).name[1:16])
    return write_stream_ref(s, stream_ref(Int(v[1]), Int(v[2])), flags)
end

"The `save` slot of `stream_blob`."
function save_stream_ref(ld::PL_local_data, aref::word, fd::IOSTREAM)::Bool
    v = reinterpret(Int64, atomValue(ld.atoms, aref).name[1:16])
    return save_stream_ref(_query_gd(ld), ld, stream_ref(Int(v[1]), Int(v[2])))
end

"The `acquire` slot of `stream_blob`: `acquire_stream_ref` of the `stream_ref` the atom word holds."
function acquire_stream_ref(ld::PL_local_data, aref::word)::Nothing
    v = reinterpret(Int64, atomValue(ld.atoms, aref).name[1:16])
    return acquire_stream_ref(_query_gd(ld), stream_ref(Int(v[1]), Int(v[2])))
end

"The `release` slot of `stream_blob`: `release_stream_ref` of the `stream_ref` the atom word holds."
function release_stream_ref(ld::PL_local_data, aref::word)::Bool
    v = reinterpret(Int64, atomValue(ld.atoms, aref).name[1:16])
    return release_stream_ref(ld, stream_ref(Int(v[1]), Int(v[2])))
end

# PORT: pl-file.c compare_stream_ref
# SYNC: 10.1.21
# DIVERGES: a stream is its number in the table, so the order is that of the creation of the streams, 0 (none) first; the calling form is
# `_blob_compare`'s (src/pl-prims.jl): two atom words.
"The order of two stream handles: by the input stream, then by the output stream (pl-file.c)."
function compare_stream_ref(ld::PL_local_data, a::word, b::word)::Int
    ra = reinterpret(Int64, view(atomValue(ld.atoms, a).name, 1:16))
    rb = reinterpret(Int64, view(atomValue(ld.atoms, b).name, 1:16))

    ra[1] != rb[1] && return ra[1] < rb[1] ? -1 : 1
    ra[2] != rb[2] && return ra[2] < rb[2] ? -1 : 1
    return 0
end

# PORT: pl-file.c stream_blob
# Representation: the atom collector calls the slot `release` (`_agc_may_free`, src/pl-fli.jl). A stream whose blob lives is marked `erased` when closed (`S__close`, src/os/pl-stream.jl), which closing does not wait
# for: `freeStream` empties its table entry and keeps the stream in `stream_erased`, where the release of its blob finds it (`_blob_stream`).
# SYNC: 10.1.21 (`PL_BLOB_LOCAL`). DIVERGES: no `PL_BLOB_NOCOPY`: the payload is two numbers, compared as bytes.
"The blob type of a stream (pl-file.c `stream_blob`): unique by payload, non-text, named `stream`."
const stream_blob = PL_blob_t(
    PL_BLOB_UNIQUE | PL_BLOB_LOCAL,
    "stream",
    release_stream_ref,
    compare_stream_ref,
    write_stream_ref,
    acquire_stream_ref,
    save_stream_ref,
    load_stream_ref
)

# PORT: pl-file.c getStreamContext
# Representation: the context is the stream's entry in the database's table (`PL_global_data.stream_table`;
# `IOSTREAM.context` its index), where upstream allocates a `stream_context` (aliases, file name,
# flags) and keeps the table `streamContext`; the aliases are `stream_alias_names`, the file name
# `stream_filenames` (src/os/pl-file.jl `fileNameStream`). The table is a `module_blocks`, which readers walk without a lock while
# another thread adds (upstream: a lock-free `TablePP`); its lock stands for `COMPARE_AND_SWAP_PTR(&s->context, NULL, ctx)`.
"Make the stream `s` known to Prolog: its number in the table (pl-file.c)."
function getStreamContext(gd::PL_global_data, s::IOSTREAM)::Int
    if s.context == 0                               # if ( !s->context )
        table = gd.stream_table
        lock(table.lock)
        try
            if s.context == 0
                s.context = registry_add!(table, s)     # addNewHTablePP(streamContext, s, ctx)
            end
        finally
            unlock(table.lock)
        end
    end
    return s.context
end

# ORIGINAL (S13AY): `getStreamContext` of an engine: the stream remembers the engine that registered it, which the close hook
# (`_freeStream_hook`) needs where upstream's `freeStream` reads the thread-local GLOBAL_LD (`GET_LD`).
"Make the stream `s` known to Prolog, by the engine `ld`: its number in the table (pl-file.c)."
function getStreamContext(ld::PL_local_data, s::IOSTREAM)::Int
    s.ld === nothing && (s.ld = ld)
    if s.context == 0 && (s.magic != SIO_MAGIC || s.erased || s.context_closed)
        # SYNC 11.0.4: 244c67ec1, 964abee0d: after Sclose() ran freeStream(), a new context is never removed
        serr = Serror(ld)
        serr === nothing || Sdprintf(
            serr,
            "WARNING: created stream context for closed stream $(_stream_address(s)).  " *
            "Please report at:\n" *
            "WARNING:   https://github.com/SWI-Prolog/swipl-devel/issues\n"
        )
        save_backtrace("getStreamContext")
        print_backtrace_named(ld, "getStreamContext")
    end
    return getStreamContext(_query_gd(ld), s)
end

# PORT: pl-file.c getExistingStreamContext
# Representation: the context is the stream's number in the table (see `getStreamContext`), 0 upstream's NULL: the stream
# is not known to Prolog.
"The number of the stream's entry in the table, 0 if `s` is not known to Prolog (pl-file.c)."
getExistingStreamContext(s::IOSTREAM)::Int = s.context

# PORT: pl-file.c stream_is_closed
# SYNC 11.0.4: 964abee0d
"Whether `s` is closed, or being closed and no longer known to Prolog (pl-file.c)."
stream_is_closed(s::IOSTREAM)::Bool = s.magic != SIO_MAGIC || s.erased || s.context_closed

# ORIGINAL: `ctx->alias_tail == NULL` of a list that is not empty, kept with the context's flags. `unaliasStream` sets `alias_tail` to NULL
# when it removes the last name, whatever is left before it; the next `aliasStream` then begins the list anew. The names that were left
# still name the stream (`streamAliases`), but no longer show in its properties and outlive its close: as upstream (measured).
"The bit of `stream_context_flags` that says: the last alias was removed, `alias_tail` is NULL."
const ALIAS_NO_TAIL = Int(0x100)

# PORT: pl-file.c aliasStream
# Representation: the alias table is keyed by the atom's `sym_key`, its names by the stream's context.
# As upstream, the caller holds L_FILE.
"Make `name` an alias of `s`, taking it from the stream that has it (pl-file.c)."
function aliasStream(
    ld::PL_local_data{T}, gd::PL_global_data{T}, s::IOSTREAM, name::T
)::Nothing where {T}
    sp = get(gd.stream_aliases, sym_key(name), nothing)
    sp === nothing || unaliasStream(ld, gd, sp, name)   # ensure name is free (error?)

    ctx = getStreamContext(gd, s)
    gd.stream_aliases[sym_key(name)] = s            # addNewHTableWP(streamAliases, name, s)
    PL_register_atom(ld, name)
    Sacquire(s)
    names = get!(Vector{T}, gd.stream_alias_names, ctx)
    flags = get(gd.stream_context_flags, ctx, 0)
    if (flags & ALIAS_NO_TAIL) != 0                 # ctx->alias_head = ctx->alias_tail = a
        empty!(names)
        gd.stream_context_flags[ctx] = flags & ~ALIAS_NO_TAIL
    end
    push!(names, name)
    return nothing
end

# PORT: pl-file.c unaliasStream
# Representation: as `aliasStream`; `nothing` for upstream's NULL_ATOM (all the aliases of `s`).
"Remove the alias `name` of `s`, else all its aliases (pl-file.c)."
function unaliasStream(
    ld::PL_local_data{T}, gd::PL_global_data{T}, s::IOSTREAM, name::Union{Nothing, T}
)::Nothing where {T}
    names = s.context != 0 ? get(gd.stream_alias_names, s.context, nothing) : nothing
    if name !== nothing
        key = sym_key(name)
        if haskey(gd.stream_aliases, key)
            delete!(gd.stream_aliases, key)
            if names !== nothing
                i = findfirst(a -> sym_key(a) == key, names)
                if i !== nothing
                    if i == length(names)           # if ( tmp == ctx->alias_tail ) ctx->alias_tail = NULL
                        gd.stream_context_flags[s.context] =
                            get(gd.stream_context_flags, s.context, 0) | ALIAS_NO_TAIL
                    end
                    deleteat!(names, i)
                end
            end
            PL_unregister_atom(ld, name)
            Srelease(s, ld)
        end
    elseif names !== nothing                        # delete them all
        for a in names
            if haskey(gd.stream_aliases, sym_key(a))
                delete!(gd.stream_aliases, sym_key(a))
                PL_unregister_atom(ld, a)
                Srelease(s, ld)
            end
        end
        empty!(names)
    end
    return nothing
end

# PORT: pl-file.c referenceStandardStreams
"Take a reference to each standard stream of `ld` that is set (pl-file.c)."
function referenceStandardStreams(ld::PL_local_data)::Nothing
    for i in 0:(length(standardStreams) - 1)
        s = ld.IO_streams[i + 1]
        s === nothing || Sacquire(s)
    end
    return nothing
end

# PORT: pl-file.c unreferenceStandardStreams
"Release the reference `referenceStandardStreams` took to each standard stream of `ld` (pl-file.c)."
function unreferenceStandardStreams(ld::PL_local_data)::Nothing
    for i in 0:(length(standardStreams) - 1)
        s = ld.IO_streams[i + 1]
        s === nothing || Srelease(s, ld)
    end
    return nothing
end

# PORT: pl-file.c restoreStandardStream
# DIVERGES: a process stream that is itself closed (a host may; upstream's is static and stays, closed) is made again over
# stdin, stdout or stderr (here, or by `freeStream` when the close hook runs).
"Put a standard stream back as standard stream number `i` after its stream was closed (pl-file.c)."
function restoreStandardStream(ld::PL_local_data, i::Int)::Union{Nothing, IOSTREAM}
    k = if i == SNO_USER_INPUT || i == SNO_CURRENT_INPUT
        SNO_USER_INPUT                                      # Sinput
    elseif i == SNO_USER_OUTPUT || i == SNO_CURRENT_OUTPUT
        SNO_USER_OUTPUT                                     # Soutput
    elseif i == SNO_USER_ERROR
        SNO_USER_ERROR                                      # Serror
    else
        return nothing                                      # SNO_PROTOCOL
    end
    s = process_stream(ld, k)
    if s === nothing || s.magic != SIO_MAGIC
        s = _new_process_stream(ld, k)
        ld.S__iob[k + 1] = s
    end
    setStandardStream(ld, i, s)
    return s
end

# ORIGINAL: the element `k` of upstream's `S__iob0`, made again.
"A new standard stream for `SNO_USER_INPUT`, `SNO_USER_OUTPUT` or `SNO_USER_ERROR` over the process's stdin, stdout or stderr."
function _new_process_stream(ld::PL_local_data, k::Int)::IOSTREAM
    s = if k == SNO_USER_INPUT
        _std_stream(
            ld, _std_io(Base.stdin, 0), SIO_STDIO | SIO_LBUF | SIO_INPUT | SIO_NOFEOF
        )
    elseif k == SNO_USER_OUTPUT
        _std_stream(
            ld, _std_io(Base.stdout, 1), SIO_STDIO | SIO_LBUF | SIO_OUTPUT | SIO_REPPLU
        )
    else
        _std_stream(
            ld, _std_io(Base.stderr, 2), SIO_STDIO | SIO_NBUF | SIO_OUTPUT | SIO_REPPLU
        )
    end
    s.position = s.posbuf
    return s
end

# PORT: pl-file.h SNO_MAX
"The highest index among the standard streams (pl-file.h)."
const SNO_MAX = 5

# PORT: pl-file.c shareStandardStream
# (the process's `Sinput`, `Soutput` and `Serror` are `ldold`'s, `process_stream`; a stream without a mutex is one `Snew` made
# with `SIO_NOMUTEX`, `Sshare` gives it one and clears the flag)
"The stream a new thread gets for standard stream number `i` of `ldold`, whose stream is `s`; `owner`: the caller is the thread of `ldold` (pl-file.c)."
function shareStandardStream(
    ldold::PL_local_data, s::Union{Nothing, IOSTREAM}, i::Int, owner::Bool
)::Union{Nothing, IOSTREAM}
    if s !== nothing && s.mutex === nothing && !(owner && Sshare(s) == 0)  # s && !s->mutex && ...
        if i == SNO_USER_INPUT || i == SNO_CURRENT_INPUT
            return process_stream(ldold, SNO_USER_INPUT)    # Sinput
        elseif i == SNO_USER_OUTPUT || i == SNO_CURRENT_OUTPUT
            return process_stream(ldold, SNO_USER_OUTPUT)   # Soutput
        elseif i == SNO_USER_ERROR
            return process_stream(ldold, SNO_USER_ERROR)    # Serror
        else
            return nothing
        end
    end

    return s
end

# PORT: pl-file.c copyStandardStreams
# DIVERGES: `ld` is the argument for upstream's `GET_LD` (`owner` is whether it is `ldold`); `flags` is the thread's
# `PL_THREAD_*` attribute flags; `ldnew.IO.stream_type_check` is `ldnew.IO_stream_type_check`. The tail's `Sacquire`s are guarded
# against a `nothing` user stream (upstream dereferences NULL there). Under a second thread: `ldold`'s streams are read, so the
# caller must be that thread or `ldold` must be quiescent, as in C; under GC: references only.
"Give `ldnew` the standard streams of `ldold`, as `flags` (`PL_THREAD_*`) say, `ld` being the caller's local data (pl-file.c)."
function copyStandardStreams(
    ld::PL_local_data, ldnew::PL_local_data, ldold::PL_local_data, flags::Int
)::Nothing
    owner = ld === ldold
    ldnew.S__iob = ldold.S__iob                             # one S__iob for the process
    ldnew.IO_stream_type_check = ldold.IO_stream_type_check
    upto = (flags & PL_THREAD_CUR_STREAMS) != 0 ? SNO_MAX : SNO_USER_ERROR

    for i in 0:upto
        s = shareStandardStream(ldold, ldold.IO_streams[i + 1], i, owner)
        s !== nothing && Sacquire(s)
        ldnew.IO_streams[i + 1] = s
    end

    if upto == SNO_USER_ERROR
        scurin = Suser_input(ldnew)
        scurout = Suser_output(ldnew)
        ldnew.IO_streams[SNO_CURRENT_INPUT + 1] = scurin        # Scurin = Suser_input
        ldnew.IO_streams[SNO_CURRENT_OUTPUT + 1] = scurout      # Scurout = Suser_output
        scurin !== nothing && Sacquire(scurin)
        scurout !== nothing && Sacquire(scurout)
    end
    return nothing
end

# PORT: pl-file.c freeStream
# DIVERGES: upstream registers it as the stream layer's close hook (`Sclosehook`), run by every `Sclose()`: `initIO`
# registers `_freeStream_hook` for the engine in `IOSTREAM.ld` (S13AY). The kernel's closers still call it right after
# (`closeStream`, `do_close`, `openStream`'s failures): the second run finds nothing to forget. L_FILE is held as upstream holds it.
"Forget the stream `s`: its aliases, its entry in the table and its file name; a standard stream that was `s` is put back (pl-file.c)."
function freeStream(ld::PL_local_data, s::IOSTREAM)::Nothing
    gd = _query_gd(ld)
    PL_LOCK(gd, L_FILE)                             # pl-file.c:441
    try
        s.context_closed = true                         # SYNC 11.0.4: 964abee0d
        unaliasStream(ld, gd, s, nothing)

        if s.context != 0
            gd.stream_table[s.context] = nothing        # deleteHTablePP(streamContext, s)
            if SIO_REF_COUNT(s.references[]) > 0
                gd.stream_erased[s.context] = s         # a stream blob still points at it
            else
                delete!(gd.stream_erased, s.context)    # (the closer's second run: the last reference went in between)
            end
            delete!(gd.stream_alias_names, s.context)
            delete!(gd.stream_context_flags, s.context) # ctx->flags
        end
        name = get(gd.stream_filenames, s, nothing)     # ctx->filename
        if name !== nothing
            PL_unregister_atom(ld, name)
            delete!(gd.stream_filenames, s)
            source = ld.read_source.file
            if source !== nothing && sym_key(source) == sym_key(name)
                ld.read_source.file = nothing           # source_file_name = NULL_ATOM: TBD: pop?
                ld.read_source.position.lineno = -1     # source_line_no = -1
            end
        end
        s.ld = nothing                                  # (the registration is gone: the close hook has nothing to run for)
        k = findfirst(x -> x === s, ld.S__iob)
        k === nothing || (ld.S__iob[k] = _new_process_stream(ld, k - 1))    # (a process stream a host closed: made again)

        for i in 0:SNO_PROTOCOL                         # if we are a standard stream
            if ld.IO_streams[i + 1] === s               # reassociate with standard I/O
                if i == SNO_CURRENT_INPUT
                    setStandardStream(ld, i, Suser_input(ld))
                elseif i == SNO_CURRENT_OUTPUT
                    setStandardStream(ld, i, Suser_output(ld))
                elseif i == SNO_PROTOCOL
                    setStandardStream(ld, i, nothing)
                else
                    restoreStandardStream(ld, i)
                end
            end
        end
    finally
        PL_UNLOCK(gd, L_FILE)                       # pl-file.c:497
    end
    return nothing
end

# Upstream: `Sclosehook(freeStream)` in initIO (pl-file.c).
# DIVERGES: the hook is registered once for the process (`initIO` checks `close_hooks`), where upstream's initIO runs once; it
# runs `freeStream` of the engine the stream holds (`IOSTREAM.ld`), none for a stream no engine registered (upstream's hook
# reads GLOBAL_LD, which is NULL in a thread with no engine, and its `freeStream` then skips the standard streams only). The call
# is through `Base.invokelatest`: the engine's term type is known only from the stream's field (as `run_close_hooks`).
"The close hook of pl-file.c: forget the stream in the engine that registered it (`freeStream`)."
function _freeStream_hook(s::IOSTREAM)::Nothing
    s.context_closed = true                         # also without an engine; the fence: see `register_stream`
    Threads.atomic_fence()
    ld = s.ld
    ld === nothing || Base.invokelatest(freeStream, ld, s)
    return nothing
end

# PORT: pl-file.c getStream
"Lock the stream `s` and return it if it is open, else `nothing`; `releaseStream` releases it (pl-file.c)."
function getStream(s::IOSTREAM)::Union{Nothing, IOSTREAM}
    if s.magic == SIO_MAGIC && Slock(s) == 0
        if s.magic == SIO_CMAGIC
            Sunlock(s)
            return nothing
        end
        return s
    end
    return nothing
end
# (the C `s &&` test of a NULL stream: `nothing`, a standard stream that is not set)
getStream(::Nothing)::Nothing = nothing

# PORT: pl-file.c PL_acquire_stream
"`getStream` for a foreign caller: the locked stream, or `nothing` (pl-file.c)."
PL_acquire_stream(s::Union{Nothing, IOSTREAM})::Union{Nothing, IOSTREAM} = getStream(s)

# PORT: pl-file.c _PL_streams
# Representation: the vector of the engine's standard streams (`Suser_input` first, by `SNO_*` + 1), where upstream returns
# the address of `Suser_input`, the head of that array; `ld` is the engine (upstream's `GET_LD`, which can be NULL:
# then NULL), so there is no NULL case.
"The standard streams of `ld`, `Suser_input` first (pl-file.c)."
_PL_streams(ld::PL_local_data)::Vector{Union{Nothing, IOSTREAM}} = ld.IO_streams

# PORT: pl-file.c _PL_stream
# Representation: `which` is a `SNO_*` index, as upstream's, checked by Julia's bounds (upstream: unchecked); `ld` is the
# engine, so there is no NULL-engine case.
"The standard stream number `which` (`SNO_*`) of `ld`, or `nothing` (pl-file.c)."
_PL_stream(ld::PL_local_data, which::Int)::Union{Nothing, IOSTREAM} =
    ld.IO_streams[which + 1]

# PORT: pl-file.c stream_pair as pl_stream_pair3_va
# (PRED_IMPL("stream_pair", 3, stream_pair, 0)) — pl-file.c:1266-1330 (pin 18168e62)
# Representation: the pair's blob holds the streams' table numbers (`stream_ref`), its references taken by
# `acquire_stream_ref` when the blob is made. A blob is unique
# by payload, so the same two streams give the same pair.
"`stream_pair(?Pair, ?Read, ?Write)`: split a pair into its streams, or make a pair of two (pl-file.c)."
function pl_stream_pair3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2

    if !PL_is_variable(ld, A1)
        a = PL_get_atom(ld, A1)
        ref = a === nothing ? nothing : _stream_ref_of(ld, a)
        gd = _query_gd(ld)
        if ref !== nothing                                  # type == &stream_blob
            rc = true
            rs = ref.read != 0 ? _stream_of(gd, ref.read) : nothing
            if rs !== nothing && !rs.erased
                rc = rc && PL_unify_stream_or_alias(ld, A2, rs)
            end
            ws = ref.write != 0 ? _stream_of(gd, ref.write) : nothing
            if ws !== nothing && !ws.erased
                rc = rc && PL_unify_stream_or_alias(ld, A3, ws)
            end
            return rc ? FTRUE : FFALSE
        else
            if a !== nothing
                s = get_stream_handle(ld, a, SH_ERRORS | SH_ALIAS | SH_UNLOCKED)
                if s !== nothing
                    rc = if (s.flags & SIO_INPUT) != 0
                        PL_unify_stream_or_alias(ld, A2, s)
                    else
                        PL_unify_stream_or_alias(ld, A3, s)
                    end
                    return rc ? FTRUE : FFALSE
                end
            end

            rc = PL_error(ld, "", 0, "", ERR_TYPE, mk_sym(T, :stream_pair), A1)
            return rc ? FTRUE : FFALSE
        end
    end

    in = getInputStream(ld, A2, S_DONTCARE)
    in === nothing && return FFALSE
    out = getOutputStream(ld, A3, S_DONTCARE)
    if out === nothing
        releaseStream(in)
        return FFALSE
    end
    pair = stream_ref(getStreamContext(ld, in), getStreamContext(ld, out))
    blob = _stream_blob_term(ld, pair)
    rc = PL_unify_atom(ld, A1, blob)                    # PL_unify_blob(A1, &ref, sizeof(ref), &stream_blob)
    PL_unregister_atom(ld, blob)                        # PL_unify_blob: lookupBlob's reference
    rc = releaseStream(in) && rc
    rc = releaseStream(out) && rc
    return rc ? FTRUE : FFALSE
end

# PORT: pl-file.c unify_stream_ref
"Unify term reference `t` with the blob of the stream `s` (pl-file.c)."
function unify_stream_ref(ld::PL_local_data{T}, t::term_t, s::IOSTREAM)::Bool where {T}
    # A bound `t` cannot be the reference of a stream that Prolog does not know yet, and `PL_unify_blob` makes no stream context: the
    # stream stays unknown, `stream_property/2` does not list it (11.0.4; 11.1.0's `PL_unify_stream` registers it first).
    if !PL_is_variable(ld, t) && getExistingStreamContext(s) == 0
        return PL_error(ld, "", 0, "stream-argument", ERR_UNINSTANTIATION, 0, t)
    end
    ctx = getStreamContext(ld, s)
    ref = (s.flags & SIO_INPUT) != 0 ? stream_ref(ctx, 0) : stream_ref(0, ctx)
    a = _stream_blob_term(ld, ref)
    rval = PL_unify_atom(ld, t, a)                               # PL_unify_blob(t, &ref, …)
    PL_unregister_atom(ld, a)                                    # PL_unify_blob: lookupBlob's reference

    if !rval && !PL_is_variable(ld, t)
        return PL_error(ld, "", 0, "stream-argument", ERR_UNINSTANTIATION, 0, t)
    end
    return rval
end

# ── open/3,4 (pl-file.c) ────────────────────────────────────────────────────────────────────────

# ORIGINAL: whether the atom `a` is the text atom `name` (by its text: no term is built, so no term type
# is taken from the argument).
_sym_is(a, name::Symbol)::Bool =
    kind(a) === SYM && !is_reserved_symbol(a) && !is_blob(a) &&
    _sym_of_text(sym_text(a)) === name

# PORT: pl-file.c encoding_names
# The names are symbols, in upstream's order, the aliases last; `PL_atom_to_encoding` reads
# the table, `PL_encoding_to_atom` reads it backwards (S2a: the stream property `encoding/1`).
const encoding_names = (
    (:octet, ENC_OCTET), (:ascii, ENC_ASCII), (:iso_latin_1, ENC_ISO_LATIN_1),
    (:text, ENC_ANSI), (:utf8, ENC_UTF8), (:utf16be, ENC_UTF16BE),
    (:utf16le, ENC_UTF16LE), (:wchar_t, ENC_WCHAR),
    (Symbol("ISO-8859-1"), ENC_ISO_LATIN_1), (Symbol("UTF-8"), ENC_UTF8),
    (:unicode_be, ENC_UTF16BE), (:unicode_le, ENC_UTF16LE),
    (Symbol("UTF-16BE"), ENC_UTF16BE), (Symbol("UTF-16LE"), ENC_UTF16LE)
)

# PORT: pl-file.c PL_atom_to_encoding
"The encoding the atom `a` names, or `ENC_UNKNOWN` (pl-file.c)."
function PL_atom_to_encoding(a::T)::IOENC where {T}
    (kind(a) === SYM && !is_reserved_symbol(a) && !is_blob(a)) || return ENC_UNKNOWN
    name = _sym_of_text(sym_text(a))
    for (n, enc) in encoding_names
        n === name && return enc
    end
    return ENC_UNKNOWN
end

# PORT: pl-file.c bad_encoding
"Raise `domain_error(encoding, Name)` with the message `msg` (empty: none); false (pl-file.c)."
function bad_encoding(ld::PL_local_data{T}, msg::String, name::T)::Bool where {T}
    t = PL_new_term_ref(ld)
    PL_put_atom(ld, t, name)
    return PL_error(ld, "", 0, msg, ERR_DOMAIN, mk_sym(T, :encoding), t)
end

# PORT: pl-file.c stream_encoding_options
# Representation: returns `(encoding, bom)` or `nothing` with the error raised, where upstream writes them
# through `enc` and `bom`; `bom` is -1 (not given), 0 or 1.
"The encoding and the BOM policy an `open/4` with these `type` and `encoding` options gives (pl-file.c)."
function stream_encoding_options(
    ld::PL_local_data{T}, type::T, encoding::Union{Nothing, T}, bom::Int
)::Union{Nothing, Tuple{IOENC, Int}} where {T}
    if encoding !== nothing
        enc = PL_atom_to_encoding(encoding)
        if enc == ENC_UNKNOWN
            bad_encoding(ld, "", encoding)
            return nothing
        end
        if _sym_is(type, :binary) && enc != ENC_OCTET
            bad_encoding(ld, "type(binary) implies encoding(octet)", encoding)
            return nothing
        end
        if enc == ENC_OCTET || enc == ENC_ASCII || enc == ENC_ISO_LATIN_1 ||
            enc == ENC_WCHAR
            bom = 0         # explicitly specified: do not switch to Unicode
        end
        return (enc, bom)
    elseif _sym_is(type, :binary)
        return (ENC_OCTET, 0)
    elseif _sym_is(type, :text)
        return (ld.encoding, bom)                   # LD->encoding
    end
    ex = PL_new_term_ref(ld)
    PL_cons_functor(ld, ex, _err_functor(ld, :type, 1), _err_atom(ld, type))
    PL_domain_error(ld, "stream_option", ex)
    return nothing
end

# PORT: pl-file.c set_eof_action
"Set the end-of-file action of `s` from the atom `action`, else raise `domain_error(eof_action, A)` (pl-file.c)."
function set_eof_action(ld::PL_local_data{T}, s::IOSTREAM, action::T)::Bool where {T}
    if _sym_is(action, :eof_code)
        s.flags &= ~(SIO_NOFEOF | SIO_FEOF2ERR)
    elseif _sym_is(action, :reset)
        s.flags &= ~SIO_FEOF2ERR
        s.flags |= SIO_NOFEOF
    elseif _sym_is(action, :error)
        s.flags &= ~SIO_NOFEOF
        s.flags |= SIO_FEOF2ERR
    else
        t = PL_new_term_ref(ld)
        PL_put_atom(ld, t, action)
        return PL_domain_error(ld, "eof_action", t)
    end
    return true
end

# PORT: pl-file.c set_buffering
"Set the buffering of `s` from the atom `b`, else raise `domain_error(buffer, B)` (pl-file.c)."
function set_buffering(ld::PL_local_data{T}, s::IOSTREAM, b::T)::Bool where {T}
    abuf = SIO_FBUF | SIO_LBUF | SIO_NBUF                   # SIO_ABUF
    if _sym_is(b, :full)
        s.flags &= ~abuf
        s.flags |= SIO_FBUF
    elseif _sym_is(b, :line)
        s.flags &= ~abuf
        s.flags |= SIO_LBUF
    elseif _sym_is(b, Symbol("false"))       # (`:false` is the Bool)
        Sflush(s)
        s.flags &= ~abuf
        s.flags |= SIO_NBUF
    else
        t = PL_new_term_ref(ld)
        PL_put_atom(ld, t, b)
        return PL_domain_error(ld, "buffer", t)
    end
    return true
end

# PORT: pl-file.c open4_options
# Representation: the value of `locale` (`O_LOCALE`) is the term, checked by `PL_scan_options`; `openStream` calls `getLocaleEx` on it.
const open4_options = (
    PL_option_t(:type, OPT_ATOM),
    PL_option_t(:reposition, OPT_BOOL),
    PL_option_t(:alias, OPT_ATOM),
    PL_option_t(:eof_action, OPT_ATOM),
    PL_option_t(:close_on_abort, OPT_BOOL),
    PL_option_t(:buffer, OPT_ATOM),
    PL_option_t(:lock, OPT_ATOM),
    PL_option_t(:wait, OPT_BOOL),
    PL_option_t(:encoding, OPT_ATOM),
    PL_option_t(:newline, OPT_ATOM),
    PL_option_t(:bom, OPT_BOOL),
    PL_option_t(:create, OPT_TERM),
    PL_option_t(:locale, OPT_LOCALE),
    PL_option_t(:unicode_atoms, OPT_ATOM),
    PL_option_t(:encoding_errors, OPT_ATOM)
)

# ORIGINAL: an option value that is an atom, else `nothing`.
function _opt_atom(::Type{T}, v)::Union{Nothing, T} where {T}
    return v isa T ? v : nothing
end

# PORT: pl-file.c newline_domain_error
# The pin cbf4e189 plus upstream fix cd67bb35e (BP2, a named backport): the culprit of the domain error is a term
# reference holding the atom.
"Raise `domain_error(newline, Val)` with the message `msg` (empty: none) — the culprit a term reference holding the atom; false (pl-file.c)."
function newline_domain_error(ld::PL_local_data{T}, val::T, msg::String)::Bool where {T}
    t = PL_new_term_ref(ld)
    PL_put_atom(ld, t, val)
    return PL_error(ld, "", 0, msg, ERR_DOMAIN, mk_sym(T, :newline), t)
end

# PORT: pl-file.c atom_to_newline_mode
# The pin cbf4e189 plus upstream fix cd67bb35e (BP2, a named backport): the culprit is a term reference.
# Representation: returns the mode (`SIO_NL_POSIX`, `SIO_NL_DOS`, `SIO_NL_DETECT`) or `nothing` with the error
# raised, where upstream writes `*mode` and returns a bool.
"The newline mode the atom `val` names for a stream with the flags `flags` (`SIO_INPUT` or `SIO_OUTPUT`), or `nothing` after raising the error (pl-file.c)."
function atom_to_newline_mode(
    ld::PL_local_data{T}, val::T, flags::UInt32
)::Union{Nothing, Int} where {T}
    if _sym_is(val, :posix)
        return SIO_NL_POSIX
    elseif _sym_is(val, :dos)
        return SIO_NL_DOS
    elseif _sym_is(val, :detect)
        if (flags & SIO_INPUT) == 0
            newline_domain_error(ld, val, "detect only allowed for input streams")
            return nothing
        end
        return SIO_NL_DETECT
    end
    newline_domain_error(ld, val, "")
    return nothing
end

# ORIGINAL: `file_name_to_atom(path)` as a term of type `T`: `path` holds the bytes `REP_FN` names.
"The atom of the 8-bit filename `path`, or `nothing` if it cannot be decoded."
function _file_name_atom(::Type{T}, path::String)::Union{Nothing, T} where {T}
    isascii(path) && return mk_sym(T, Symbol(path))
    enc = (REP_FN & REP_UTF8) != 0 ? ENC_UTF8 : ENC_ANSI
    txt = PL_chars_t(Vector{UInt8}(codeunits(path)), ncodeunits(path), enc, false)
    PL_canonicalise_text(txt) == 1 || return nothing
    return _atom_from_text(T, _text_string(txt))
end

# PORT: pl-file.c openStream
# DIVERGES: returns the stream, or `nothing` with the error raised; the file is opened by Julia
# (`Sopen_file`), a failure's error from its errno (`ERR_FILE_OPERATION`); `pipe(Command)` is `Sopen_pipe` (lane D: a
# `/bin/sh -c` child). An IRI whose hook fails has no
# errno (upstream prints whatever `errno` was left): 0 here, so only the message's text differs (pinned in
# test/core_lang/test_s13ruled2_wb.jl).
# `encoding(text)` is ENC_ANSI (libc's `mbrtowc`/`wcrtomb`).
# The `lock(Lock)` and `wait(Bool)` options are `Sopen_file`'s `l`/`L` letters (pl-stream.jl: `fcntl` record locks).
# `locale`'s default is the `encoding` flag's (`LD->encoding`).
"Open the file `file` as `mode` and `options` say (pl-file.c); the stream, or `nothing` after raising the error."
function openStream(
    ld::PL_local_data{T}, file::term_t, mode::term_t, options::term_t
)::Union{Nothing, IOSTREAM} where {T}
    gd = _query_gd(ld)
    type = mk_sym(T, :text)
    reposition = true
    alias = nothing
    eof_action = mk_sym(T, :eof_code)
    buffer = mk_sym(T, :full)
    lock = mk_sym(T, :none)
    wait = true
    newline = nothing
    encoding = nothing
    close_on_abort = true
    bom = -1
    create = 0
    unicode_atoms_opt = nothing
    encoding_errors_opt = nothing
    locale::Union{Nothing, PL_locale} = nothing            # PL_locale *locale = NULL (the snapshot the stream holds)

    if options != 0
        vals = PL_scan_options(ld, options, 0, "stream_option", open4_options)
        vals === nothing && return nothing
        v = _opt_atom(T, vals[1])
        v === nothing || (type = v)
        b2 = vals[2]
        b2 isa Bool && (reposition = b2)
        alias = _opt_atom(T, vals[3])
        v = _opt_atom(T, vals[4])
        v === nothing || (eof_action = v)
        b5 = vals[5]
        b5 isa Bool && (close_on_abort = b5)
        v = _opt_atom(T, vals[6])
        v === nothing || (buffer = v)
        v = _opt_atom(T, vals[7])
        v === nothing || (lock = v)
        b8 = vals[8]
        b8 isa Bool && (wait = b8)
        encoding = _opt_atom(T, vals[9])
        newline = _opt_atom(T, vals[10])
        b11 = vals[11]
        b11 isa Bool && (bom = b11 ? 1 : 0)
        i12 = vals[12]
        i12 isa Int && (create = i12)
        t13 = vals[13]
        if t13 isa Int                                          # OPT_LOCALE: PL_scan_options takes the locale
            l = getLocaleEx(gd, ld, t13)
            l === nothing && return nothing
            locale = _locale_snapshot(gd, l)
            releaseLocale(l)                                    # acquired by PL_scan_options()
        end
        unicode_atoms_opt = _opt_atom(T, vals[14])
        encoding_errors_opt = _opt_atom(T, vals[15])
    end

    mname = PL_get_atom_ex(ld, mode)                            # MODE
    mname === nothing && return nothing
    how = Char[]
    if _sym_is(mname, :write)
        push!(how, 'w')
    elseif _sym_is(mname, :append)
        push!(how, 'a')
    elseif _sym_is(mname, :update)
        push!(how, 'u')
    elseif _sym_is(mname, :read)
        push!(how, 'r')
    else
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :io_mode), mode)
        return nothing
    end
    if create != 0
        tail = PL_copy_term_ref(ld, create)
        head = PL_new_term_ref(ld)
        cmode = 0
        n = 0
        while PL_get_list(ld, tail, head, tail)
            a = PL_get_atom_ex(ld, head)
            a === nothing && return nothing
            if _sym_is(a, :read)
                cmode |= 0o444
            elseif _sym_is(a, :write)
                cmode |= 0o666
            elseif _sym_is(a, :execute)
                cmode |= 0o111
            elseif _sym_is(a, :default)
                cmode |= 0o666
            elseif _sym_is(a, :all)
                cmode |= 0o777
            end

            n += 1
            if n == 10 && PL_skip_list(ld, tail)[1] != PL_LIST
                PL_error(ld, ERR_TYPE, mk_sym(T, :list), create)
                return nothing
            end
        end
        PL_get_nil_ex(ld, tail) || return nothing
        push!(how, 'm')
        push!(how, Char('0' + ((cmode >> 6) & 7)))
        push!(how, Char('0' + ((cmode >> 3) & 7)))
        push!(how, Char('0' + (cmode & 7)))
    end

    ebom = stream_encoding_options(ld, type, encoding, bom)
    ebom === nothing && return nothing
    enc, bom = ebom
    fnewline = -1
    if newline !== nothing && !_sym_is(type, :binary)
        nm = atom_to_newline_mode(ld, newline, how[1] == 'r' ? SIO_INPUT : SIO_OUTPUT)
        nm === nothing && return nothing
        fnewline = nm
    end

    bom == -1 && (bom = _sym_is(mname, :read) ? 1 : 0)
    _sym_is(type, :binary) && push!(how, 'b')

    if !_sym_is(lock, :none)                                    # File locking
        push!(how, wait ? 'l' : 'L')
        if _sym_is(lock, :read) || _sym_is(lock, :shared)
            push!(how, 'r')
        elseif _sym_is(lock, :write) || _sym_is(lock, :exclusive)
            push!(how, 'w')
        else
            l = PL_new_term_ref(ld)
            PL_put_atom(ld, l, lock)
            PL_error(ld, ERR_DOMAIN, mk_sym(T, :lock), l)
            return nothing
        end
    end

    aliased = false
    if alias !== nothing
        # Representation: upstream reads its lock-free table without L_FILE (pl-file.c:4315-4317); ours is a `Dict`
        taken = PL_LOCK_unheld(gd, L_FILE)
        try
            aliased = haskey(gd.stream_aliases, sym_key(alias))
        finally
            PL_UNLOCK_taken(gd, L_FILE, taken)
        end
    end
    if alias !== nothing && (standardStreamIndexFromName(ld, alias) >= 0 || aliased)
        aliast = PL_new_term_ref(ld)
        PL_cons_functor(ld, aliast, _err_functor(ld, :alias, 1), _err_atom(ld, alias))
        PL_error(
            ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :open), mk_sym(T, :source_sink), aliast
        )
        return nothing
    end

    local s::Union{Nothing, IOSTREAM}
    if PL_is_functor(ld, file, mk_sym(T, :pipe), 1)             # FILE
        PL_clear_exception(ld)
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, file, a)
        cmd = PL_get_chars(ld, a, UInt32(CVT_ATOM | CVT_STRING | REP_FN))
        if cmd === nothing
            PL_error(ld, ERR_TYPE, mk_sym(T, :atom), a)
            return nothing
        end
        s, errno = Sopen_pipe(String(copy(cmd)), String(how))
        if s === nothing
            PL_error(
                ld, "", 0, Base.Libc.strerror(errno), ERR_FILE_OPERATION, mk_sym(T, :open),
                mk_sym(T, :source_sink), file, errno
            )
            return nothing
        end
    else
        path = PL_get_file_name(ld, file, 0)
        path === nothing && return nothing
        errno = 0
        if file_name_is_iri(path) != 0
            s = iri_hook(ld, path, IRI_OPEN, 0, mname, options)::Union{Nothing, IOSTREAM}
        else
            s, errno = Sopen_file(path, String(how))
        end
        if s === nothing
            if PL_exception(ld, 0) == 0                         # error:
                PL_error(
                    ld, "", 0, Base.Libc.strerror(errno), ERR_FILE_OPERATION,
                    mk_sym(T, :open), mk_sym(T, :source_sink), file, errno
                )
            end
            return nothing
        end
        fname = _file_name_atom(T, path)                             # file_name_to_atom(path)
        fname === nothing || PL_register_atom(ld, fname)                                 # (the reference upstream's new atom carries)
        # Representation: upstream's open stream is not yet shared and takes no lock (pl-file.c:4368); the names are one `Dict`
        PL_LOCK(gd, L_FILE)
        try
            setFileNameStream_unlocked(ld, gd, s, fname)
        finally
            PL_UNLOCK(gd, L_FILE)
        end
    end
    initStreamLocale(ld, s)                                         # pl-stream.c Snew

    s.encoding = enc
    # ORIGINAL: `Snew`'s `initUnicodeAtoms` answers from the calling task's engine; the engine that runs is `ld` here, so its
    # flag is taken as `Snew` takes it upstream.
    (s.flags & SIO_TEXT) != 0 && (s.unicode_atoms = ld.unicode_atoms)
    fnewline == -1 || (s.newline = fnewline & 0x3)
    locale === nothing || Ssetlocale(s, locale)
    close_on_abort || (s.flags |= SIO_NOCLOSE)

    if how[1] == 'r'
        if !set_eof_action(ld, s, eof_action)
            Sclose(s, ld)
            freeStream(ld, s)
            return nothing
        end
    elseif !_sym_is(buffer, :full) && !set_buffering(ld, s, buffer)
        Sclose(s, ld)
        freeStream(ld, s)
        return nothing
    end

    if alias !== nothing
        getStreamContext(ld, s)                                 # the engine that registers the stream (S13AY)
        PL_LOCK(gd, L_FILE)                                     # pl-file.c:4399-4401
        try
            aliasStream(ld, gd, s, alias)
        finally
            PL_UNLOCK(gd, L_FILE)
        end
    end
    reposition || (s.position = nothing)

    if bom != 0
        bom_ok = true
        if _sym_is(mname, :read)
            bom_ok = ScheckBOM(s) >= 0
        elseif _sym_is(mname, :write) ||
            ((_sym_is(mname, :append) || _sym_is(mname, :update)) && Ssize(s) == 0)
            bom_ok = SwriteBOM(s) >= 0
        end
        if !bom_ok                                              # bom_error:
            streamStatus(ld, getStream(s)::IOSTREAM)
            Sclose(s, ld)
            freeStream(ld, s)
            return nothing
        end
    end

    if unicode_atoms_opt !== nothing
        mode = atom_to_unicode_atoms_ex(ld, unicode_atoms_opt, true)
        if mode === nothing
            Sclose(s, ld)
            freeStream(ld, s)
            return nothing
        end
        s.unicode_atoms = mode
    end
    if encoding_errors_opt !== nothing &&
        !atom_to_encoding_errors_ex(ld, encoding_errors_opt, s)
        Sclose(s, ld)
        freeStream(ld, s)
        return nothing
    end

    return s
end

# PORT: pl-file.c open as pl_open4_va
# (PRED_IMPL("open", 4, open4, PL_FA_ISO))
function pl_open4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    s = openStream(ld, A1, A2, A4)
    s === nothing && return FFALSE
    return PL_unify_stream_or_alias(ld, A3, s) ? FTRUE : FFALSE
end

# PORT: pl-file.c open3 as pl_open3_va
# (PRED_IMPL("open", 3, open3, PL_FA_ISO))
function pl_open3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    s = openStream(ld, A1, A2, 0)
    s === nothing && return FFALSE
    return PL_unify_stream_or_alias(ld, A3, s) ? FTRUE : FFALSE
end

# ── close/1,2 (pl-file.c) ───────────────────────────────────────────────────────────────────────

# The process's own standard streams (`Sinput`, `Soutput`, `Serror`, pl-stream.c `S__iob0`) as the tests of
# `closeStream` and `do_close` (pl-file.c:1503-1521, 4668-4690) take them: NOT the streams `user_input`,
# `user_output` and `user_error` are bound to now (a file stream under `set_stream(S, alias(user_input))` is
# no `Sinput`), but the streams `initIO` and `set_standard_stream!` make, which are the
# only streams carrying `SIO_STATIC` (static: not allocated by `Snew` for an `open/3`).
# ORIGINAL: upstream's `Sinput` is one process-wide object compared by address; a host replaces ours
# (`set_standard_stream!`) and owns the IO of the replaced one too, so the test is the stream's `SIO_STATIC` flag and
# its direction, which only the standard streams carry.
"Whether `s` is the process's standard input, upstream's `Sinput` (pl-file.c)."
isSinput(s::IOSTREAM)::Bool =
    (s.flags & (SIO_STATIC | SIO_INPUT)) == (SIO_STATIC | SIO_INPUT)
"Whether `s` is the process's standard output or error, upstream's `Soutput` or `Serror` (pl-file.c)."
isSoutputOrSerror(s::IOSTREAM)::Bool =
    (s.flags & (SIO_STATIC | SIO_OUTPUT)) == (SIO_STATIC | SIO_OUTPUT)

# PORT: pl-file.c closeStream
# (pl-file.c:1503-1521, faithful: `s == Sinput`; `s == Soutput || s == Serror`; else flush and `Sclose`)
# DIVERGES: `Sclose` is given the engine to report its failure in (upstream: GLOBAL_LD); `freeStream` runs again after
# `Sclose` (upstream: the close hook only).
"Close the stream `s` at the Prolog level: never a standard stream, which is only flushed (pl-file.c)."
function closeStream(ld::PL_local_data, s::IOSTREAM)::Bool
    if isSinput(s)
        Sclearerr(s, ld)
        return releaseStream(s)
    elseif isSoutputOrSerror(s)
        Sflush(s) < 0 && return streamStatus(ld, s)
        return releaseStream(s)
    end

    if Sferror(s) == 0 && Sflush(s) < 0
        rc = reportStreamError(ld, s)
        Sclose(s, ld)
        freeStream(ld, s)
        return rc
    end
    rc = Sclose(s, ld)
    freeStream(ld, s)
    return rc == 0
end

# PORT: pl-file.c do_close
# (`s` is `nothing` for upstream's NULL)
"Close `s`; with `force`, ignoring errors, and succeeding on no stream (pl-file.c)."
function do_close(
    ld::PL_local_data, s::Union{Nothing, IOSTREAM}, force::Bool
)::Bool
    if force
        s === nothing && return true
        if isSinput(s)
            Sclearerr(s, ld)
        elseif isSoutputOrSerror(s)
            Sflush(s)
            Sclearerr(s, ld)
        else
            Sflush(s)
            Sclose(s, ld) < 0 && PL_clear_exception(ld)
            freeStream(ld, s)
        end
        return true
    elseif s !== nothing
        return closeStream(ld, s)
    end
    return false
end

# PORT: pl-file.c pl_close
# DIVERGES: a stream the blob's number no longer names in the table is upstream's `erased` stream (a pair's closed
# half is skipped, as there); no `assert` on the reference counts.
"Close the stream (blob or alias) term reference `stream` holds (pl-file.c)."
function pl_close(ld::PL_local_data{T}, stream::term_t, force::Bool)::Bool where {T}
    a = PL_get_atom(ld, stream)
    a === nothing && return not_a_stream(ld, stream, SH_ALIAS)

    gd = _query_gd(ld)
    ref = _stream_ref_of(ld, a)
    if ref !== nothing                                          # close(Stream[pair], ...)
        rc = true
        if ref.read != 0 && ref.write != 0
            ws = _stream_of(gd, ref.write)
            if ws !== nothing && !ws.erased
                rc = do_close(ld, getStream(ws), force)
            end
            rs = _stream_of(gd, ref.read)
            if rs !== nothing && !rs.erased
                rc = do_close(ld, getStream(rs), force) && rc
            end
        else
            s = _stream_of(gd, ref.read != 0 ? ref.read : ref.write)
            rc = do_close(ld, s === nothing ? nothing : getStream(s), force)
        end

        if !rc && ld.exception_term == 0
            rc = PL_error(
                ld, "", 0, "already closed", ERR_EXISTENCE, mk_sym(T, :stream), stream
            )
        end
        return rc
    end

    s = get_stream_handle(ld, a, SH_ERRORS | SH_ALIAS)          # close(Alias, ...)
    s === nothing && return false
    return do_close(ld, s, force)
end

# PORT: pl-file.c close as pl_close1_va
# (PRED_IMPL("close", 1, close, PL_FA_ISO))
function pl_close1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_close(ld, PL__t0, false) ? FTRUE : FFALSE
end

# PORT: pl-file.c close2_options
const close2_options = (PL_option_t(:force, OPT_BOOL),)

# PORT: pl-file.c close2 as pl_close2_va
# (PRED_IMPL("close", 2, close2, PL_FA_ISO))
function pl_close2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    vals = PL_scan_options(ld, A2, 0, "close_option", close2_options)
    vals === nothing && return FFALSE
    force = vals[1] === true
    return pl_close(ld, A1, force) ? FTRUE : FFALSE
end

# PORT: pl-file.c source_location as pl_source_location2_va
# (PRED_IMPL("source_location", 2, source_location, 0)) — swipl-devel cbf4e189, src/os/pl-file.c:5805-5814
# Representation: `source_file_name` is `ld.read_source.file` (the atom, `nothing` for NULL_ATOM), `source_line_no`
# its `position.lineno` (pl-global.h:927-928).
"`source_location(-File, -Line)` (pl-file.c): where the term read last starts, while a file is being read."
function pl_source_location2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    if ReadingSource(ld) &&
        PL_unify_atom(ld, A1, ld.read_source.file::T) &&
        PL_unify_integer(ld, A2, ld.read_source.position.lineno)
        return FTRUE
    end
    return FFALSE
end

# PORT: pl-file.c set_source_location as pl_set_source_location2_va
# (PRED_IMPL("$set_source_location", 2, set_source_location, 0)) — pl-file.c:5817-5822
"`'\$set_source_location'(+File, +Line)` (pl-file.c): set the file and line `source_location/2` answers."
function pl_set_source_location2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    a = PL_get_atom_ex(ld, A1)
    a === nothing && return FFALSE
    ld.read_source.file = a                         # &source_file_name: set also if the line is no integer
    n = PL_get_integer_ex(ld, A2)
    n === nothing && return FFALSE
    ld.read_source.position.lineno = n              # &source_line_no
    return FTRUE
end

# ── TEMPORARY I/O: the input context, see and seen (R2 LB3: the boot loop's `pl_see`/`pl_seen`) ─────

# PORT: pl-file.c push_input_context
# (swipl-devel cbf4e189, src/os/pl-file.c:1583-1598)
# (the contexts are a vector, `ld.input_context_stack`, not cells linked by `previous`)
# SYNC: 11.1.0 cd05fcd06: the current input is reference counted (see `setStandardStream`). So is the stream an input context saves: it may be
# closed before the context is popped. `pop_input_context` then restores user_input.
"Save the current input stream and source location as a context of `type` (pl-file.c)."
function push_input_context(ld::PL_local_data{T}, type::T)::Bool where {T}
    PL_register_atom(ld, type)

    s = Scurin(ld)
    s === nothing || Sacquire(s)
    c = input_context{T}(
        s,                                          # c->stream    = Scurin
        type,                                       # c->type      = type
        ld.read_source.file,                        # c->term_file = source_file_name
        ld.read_source.position.lineno              # c->term_line = source_line_no
    )
    push!(ld.input_context_stack, c)                # c->previous = input_context_stack; input_context_stack = c
    return true
end

# PORT: pl-file.c pop_input_context
# (swipl-devel cbf4e189, src/os/pl-file.c:1601-1619)
"Restore the input stream and source location the last `push_input_context` saved; false when none is saved (pl-file.c)."
function pop_input_context(ld::PL_local_data{T})::Bool where {T}
    if !isempty(ld.input_context_stack)
        c = pop!(ld.input_context_stack)
        s = c.stream
        setStandardStream(
            ld, SNO_CURRENT_INPUT,
            s !== nothing && s.magic == SIO_MAGIC ? s : Suser_input(ld)
        )
        s === nothing || Srelease(s, ld)
        ld.read_source.file = c.term_file                   # source_file_name = c->term_file
        ld.read_source.position.lineno = c.term_line        # source_line_no   = c->term_line
        PL_unregister_atom(ld, c.type)
        return true
    else
        setStandardStream(ld, SNO_CURRENT_INPUT, process_stream(ld, SNO_USER_INPUT))    # Sinput
        return false
    end
end

# PORT: pl-file.c IO_TELL
"The stream-context flag of a stream opened by tell/1 (pl-file.c)."
const IO_TELL = Int(0x001)
# PORT: pl-file.c IO_SEE
"The stream-context flag of a stream opened by see/1 (pl-file.c)."
const IO_SEE = Int(0x002)

# ORIGINAL: upstream's `set(getStreamContext(s), flag)`; the flags are `PL_global_data.stream_context_flags`, by the
# stream's context number (upstream: `stream_context.flags`).
"Set the stream-context flag `flag` of `s`, making the stream known first (pl-file.c `set(getStreamContext(s), flag)`)."
function setStreamContextFlag(gd::PL_global_data, s::IOSTREAM, flag::Int)::Nothing
    ctx = getStreamContext(gd, s)
    # Representation: upstream sets a bit of the stream's own context under L_SEETELL, which `pl_see` and `do_tell` hold here too; the flags are
    # one `Dict`, which `freeStream` writes under L_FILE
    taken = PL_LOCK_unheld(gd, L_FILE)
    try
        gd.stream_context_flags[ctx] = get(gd.stream_context_flags, ctx, 0) | flag
    finally
        PL_UNLOCK_taken(gd, L_FILE, taken)
    end
    return nothing
end

# ORIGINAL (S13DICTLK): `ctx->flags`, read from the `Dict` under L_FILE (upstream reads the context's field).
"The stream-context flags of the stream number `ctx`."
function _stream_context_flags(gd::PL_global_data, ctx::Int)::Int
    taken = PL_LOCK_unheld(gd, L_FILE)
    try
        return get(gd.stream_context_flags, ctx, 0)
    finally
        PL_UNLOCK_taken(gd, L_FILE, taken)
    end
end

# PORT: pl-file.c findStreamFromFile
# (swipl-devel 18168e62, src/os/pl-file.c:4465-4485)
# Representation: `newTableEnumPP(streamContext)` is the live entries of `PL_global_data.stream_table`, in the order the
# streams got their context (upstream: hash-table order, the same stream whichever order when one stream carries
# the file name and the flag); `ctx->filename == name` is `fileNameStream` and `ison(ctx, flags)` a read of
# `stream_context_flags` (under L_FILE, `_stream_context_flags`); under GC nothing outlives the call (the result is a reference).
"The stream that carries the file name `name` and one of the context flags `flags` (`IO_SEE`, `IO_TELL`), or `nothing` (pl-file.c)."
function findStreamFromFile(
    gd::PL_global_data{T}, name::T, flags::Int
)::Union{Nothing, IOSTREAM} where {T}
    for s in gd.stream_table
        s === nothing && continue
        fn = fileNameStream(gd, s)
        if fn !== nothing && sym_key(fn) == sym_key(name) &&
            (_stream_context_flags(gd, s.context) & flags) != 0
            return s
        end
    end
    return nothing
end

# PORT: pl-file.c pl_see
# (swipl-devel cbf4e189, src/os/pl-file.c:4446-4485)
# Representation: `findStreamFromFile(gd, a, IO_SEE)` and `setStreamContextFlag` stand for `findStreamFromFile(a, IO_SEE)` and
# `set(getStreamContext(s), IO_SEE)` (see them). L_SEETELL is taken unless this task holds it: `openStream` can run a Prolog
# hook (`iri_hook`), which may call `see/1` or `tell/1` itself.
"Make the stream alias, `user` or the file the atom `f` names the current input, opening the file for reading (pl-file.c)."
function pl_see(ld::PL_local_data{T}, f::term_t)::Bool where {T}
    gd = _query_gd(ld)
    a = PL_get_atom_ex(ld, f)
    a === nothing && return false

    taken = PL_LOCK_unheld(gd, L_SEETELL)           # pl-file.c:4498
    try
        s = get_stream_handle(ld, a, SH_ALIAS | SH_UNLOCKED)
        if s !== nothing
            setStandardStream(ld, SNO_CURRENT_INPUT, s)
            return true
        end
        if sym_key(a) == sym_key(mk_sym(T, :user))      # a == ATOM_user
            setStandardStream(ld, SNO_CURRENT_INPUT, Suser_input(ld))
            return true
        end
        s = findStreamFromFile(gd, a, IO_SEE)
        if s !== nothing
            setStandardStream(ld, SNO_CURRENT_INPUT, s)
            return true
        end

        mode = PL_new_term_ref(ld)
        PL_put_atom(ld, mode, mk_sym(T, :read))         # PL_put_atom(mode, ATOM_read)
        s = openStream(ld, f, mode, 0)
        s === nothing && return false

        setStreamContextFlag(gd, s, IO_SEE)             # set(getStreamContext(s), IO_SEE)
        push_input_context(ld, mk_sym(T, :see))         # push_input_context(ATOM_see)
        setStandardStream(ld, SNO_CURRENT_INPUT, s)
        return true
    finally
        PL_UNLOCK_taken(gd, L_SEETELL, taken)       # pl-file.c:4515, 4524
    end
end

# PORT: pl-file.c pl_seen
# (swipl-devel cbf4e189, src/os/pl-file.c:4487-4501)
"Close the current input stream, unless it is one that ignores end of file, and restore the input context before it (pl-file.c)."
function pl_seen(ld::PL_local_data{T})::Bool where {T}
    cur = Scurin(ld)
    s = cur === nothing ? nothing : getStream(cur)  # getStream(Scurin)

    pop_input_context(ld)

    s !== nothing && (s.flags & SIO_NOFEOF) != 0 && return true

    s !== nothing && return closeStream(ld, s)

    return symbol_no_stream(ld, mk_sym(T, :current_input))
end

# PORT: pl-file.c see as pl_see1_va
# (PRED_IMPL("see", 1, see, 0)) — pl-file.c:4546-4549 (pin 18168e62)
"`see(+SrcDest)`: make a stream, alias, `user` or the file named the current input (pl-file.c)."
function pl_see1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_see(ld, PL__t0) ? FTRUE : FFALSE
end

# PORT: pl-file.c seen as pl_seen0_va
# (PRED_IMPL("seen", 0, seen, 0)) — pl-file.c:4552-4555 (pin 18168e62)
"`seen`: close the current input and restore the one before the `see/1` (pl-file.c)."
function pl_seen0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_seen(ld) ? FTRUE : FFALSE
end

# PORT: pl-file.c seeing as pl_seeing1_va
# (PRED_IMPL("seeing", 1, seeing, 0)) — pl-file.c:4558-4566 (pin 18168e62)
"`seeing(-SrcDest)`: `user` for the user's input, else the current input stream (pl-file.c)."
function pl_seeing1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    cur = Scurin(ld)::IOSTREAM
    if cur === Suser_input(ld)                      # Scurin == Suser_input
        return PL_unify_atom(ld, PL__t0, mk_sym(T, :user)) ? FTRUE : FFALSE
    end
    return PL_unify_stream(ld, PL__t0, cur) ? FTRUE : FFALSE
end

# PORT: pl-file.c do_tell
# (swipl-devel 18168e62, src/os/pl-file.c:4572-4609)
# Representation: `m` is the open mode atom (`ATOM_write` or `ATOM_append`); `findStreamFromFile(gd, a, IO_TELL)` and
# `setStreamContextFlag` as `pl_see`, and L_SEETELL as there.
"Make a stream, alias, `user` or the file `f` names the current output, opening the file in mode `m` (pl-file.c)."
function do_tell(ld::PL_local_data{T}, f::term_t, m::T)::Bool where {T}
    gd = _query_gd(ld)
    a = PL_get_atom_ex(ld, f)
    a === nothing && return false

    taken = PL_LOCK_unheld(gd, L_SEETELL)           # pl-file.c:4581
    try
        s = get_stream_handle(ld, a, SH_UNLOCKED)
        if s !== nothing
            setStandardStream(ld, SNO_CURRENT_OUTPUT, s)
            return true
        end
        if sym_key(a) == sym_key(mk_sym(T, :user))      # a == ATOM_user
            setStandardStream(ld, SNO_CURRENT_OUTPUT, Suser_output(ld))
            return true
        end
        s = findStreamFromFile(gd, a, IO_TELL)
        if s !== nothing
            setStandardStream(ld, SNO_CURRENT_OUTPUT, s)
            return true
        end

        mode = PL_new_term_ref(ld)
        PL_put_atom(ld, mode, m)                        # PL_put_atom(mode, m)
        s = openStream(ld, f, mode, 0)
        s === nothing && return false

        setStreamContextFlag(gd, s, IO_TELL)            # set(getStreamContext(s), IO_TELL)
        pushOutputContext(ld, s)
        return true
    finally
        PL_UNLOCK_taken(gd, L_SEETELL, taken)       # pl-file.c:4598, 4606
    end
end

# PORT: pl-file.c tell as pl_tell1_va
# (PRED_IMPL("tell", 1, tell, 0)) — pl-file.c:4611-4614 (pin 18168e62)
"`tell(+SrcDest)`: make a stream, alias, `user` or the file named the current output, opened for writing (pl-file.c)."
function pl_tell1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return do_tell(ld, PL__t0, mk_sym(T, :write)) ? FTRUE : FFALSE
end

# PORT: pl-file.c append as pl_append1_va
# (PRED_IMPL("append", 1, append, 0)) — pl-file.c:4616-4619 (pin 18168e62)
"`append(+File)`: as `tell/1`, the file opened for appending (pl-file.c)."
function pl_append1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return do_tell(ld, PL__t0, mk_sym(T, :append)) ? FTRUE : FFALSE
end

# PORT: pl-file.c telling as pl_telling1_va
# (PRED_IMPL("telling", 1, telling, 0)) — pl-file.c:4621-4629 (pin 18168e62)
"`telling(-SrcDest)`: `user` for the user's output, else the current output stream (pl-file.c)."
function pl_telling1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    cur = Scurout(ld)::IOSTREAM
    if cur === Suser_output(ld)                     # Scurout == Suser_output
        return PL_unify_atom(ld, PL__t0, mk_sym(T, :user)) ? FTRUE : FFALSE
    end
    return PL_unify_stream(ld, PL__t0, cur) ? FTRUE : FFALSE
end

# PORT: pl-file.c told as pl_told0_va
# (PRED_IMPL("told", 0, told, 0)) — pl-file.c:4631-4645 (pin 18168e62)
# Representation: the `symbol_no_stream` branch is reached when `getStream(Scurout)` finds none (a closed current output).
"`told`: close the current output and restore the one before the `tell/1` (pl-file.c)."
function pl_told0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    cur = Scurout(ld)
    s = cur === nothing ? nothing : getStream(cur)  # getStream(Scurout)

    popOutputContext(ld)

    s !== nothing && (s.flags & SIO_NOFEOF) != 0 && return FTRUE

    s !== nothing && return closeStream(ld, s) ? FTRUE : FFALSE

    return symbol_no_stream(ld, mk_sym(T, :current_output)) ? FTRUE : FFALSE
end

# ── prompts (pl-file.c) ─────────────────────────────────────────────────────────────────────────

# PORT: pl-file.c prompt as pl_prompt2_va
# (PRED_IMPL("prompt", 2, prompt, 0)) — swipl-devel cbf4e189, src/os/pl-file.c:3735-3763
# (`LD->prompt.current` is `ld.prompt_current`, set in the local data's constructor, never NULL; upstream's `initIO` sets it, pl-file.c:536)
"`prompt(-Old, +New)`: unify `Old` with the prompt of the terminal read and set it to `New` (pl-file.c)."
function pl_prompt2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    PL_unify_atom(ld, A1, ld.prompt_current) || return FFALSE
    rc = PL_compare(ld, A1, A2)
    rc == CMP_EQUAL && return FTRUE
    rc == CMP_ERROR && return FFALSE

    a = PL_get_atom_ex(ld, A2)
    a === nothing && return FFALSE
    PL_unregister_atom(ld, ld.prompt_current)
    ld.prompt_current = a
    PL_register_atom(ld, a)
    return FTRUE
end

# PORT: pl-file.c prompt1
"Set the prompt for the first line of the next read to `prompt` (pl-file.c `prompt1(atom_t)`)."
function prompt1(ld::PL_local_data{T}, prompt::T)::Nothing where {T}
    if ld.prompt_first === nothing || sym_key(ld.prompt_first::T) != sym_key(prompt)
        ld.prompt_first === nothing || PL_unregister_atom(ld, ld.prompt_first::T)
        ld.prompt_first = prompt
        PL_register_atom(ld, prompt)
    end
    ld.prompt_first_used = false
    return nothing
end

# PORT: pl-file.c prompt1 as pl_prompt1_1_va
# (PRED_IMPL("prompt1", 1, prompt1, 0)) — pl-file.c:3778-3794
"`prompt1(+Prompt)`: the prompt of the first line of the next read; unbound `Prompt` unifies with the current one (pl-file.c)."
function pl_prompt1_1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    a = PL_get_atom(ld, A1)
    if a !== nothing
        prompt1(ld, a)
    elseif PL_is_variable(ld, A1)
        ld.prompt_first === nothing && return FFALSE
        return PL_unify_atom(ld, A1, ld.prompt_first::T) ? FTRUE : FFALSE
    else
        txt = PL_get_text(ld, A1, CVT_ALL | CVT_EXCEPTION)
        txt === nothing && return FFALSE
        rc = PL_canonicalise_text(txt)                       # prompt1(textToAtom(&txt))
        rc == 1 || return text_error(ld, rc) ? FTRUE : FFALSE
        prompt1(ld, _atom_from_text(T, _text_string(txt)))
    end
    return FTRUE
end

# PORT: pl-file.c validUserStreams
# (a slot that holds no stream counts as in error: the C would read through NULL)
"True if the three user streams are not in an error mode (pl-file.c)."
function validUserStreams(ld::PL_local_data)::Bool
    for s in (Suser_input(ld), Suser_output(ld), Suser_error(ld))
        (s === nothing || Sferror(s) != 0) && return false
    end
    return true
end

# PORT: pl-file.c PrologPrompt
# (`nothing` is upstream's 0, the empty prompt)
"The prompt for the next read from `user_input`: `prompt1/1`'s once, else `prompt/2`'s at the start of a line, else `nothing` (pl-file.c)."
function PrologPrompt(ld::PL_local_data{T})::Union{Nothing, T} where {T}
    if !ld.prompt_first_used && ld.prompt_first !== nothing
        ld.prompt_first_used = true

        return ld.prompt_first::T
    end

    in = Suser_input(ld)
    if in !== nothing && in.position !== nothing && (in.position::IOPOS).linepos == 0
        return ld.prompt_current
    end

    return nothing                                      # ""
end

# PORT: pl-file.c PL_write_prompt
# (the database is an argument: `writeAtomToStream` takes it)
"Write the prompt to `user_output` where `dowrite`, flush it, and clear `prompt.next` (pl-file.c)."
function PL_write_prompt(
    gd::PL_global_data{T}, ld::PL_local_data{T}, dowrite::Bool
)::Nothing where {T}
    uo = Suser_output(ld)
    s = uo === nothing ? nothing : getStream(uo)

    if s !== nothing
        if dowrite
            a = PrologPrompt(ld)

            a === nothing || writeAtomToStream(gd, ld, s, a)
        end

        Sflush(s)
        releaseStream(s)
    end

    ld.prompt_next = false

    return nothing
end

# ── the input context stack: the predicates (pl-file.c, "TEMPORARY I/O"); `push_input_context` and
# `pop_input_context` are LB3's (above), the stack is `ld.input_context_stack` ─────────────────────────────────

# PORT: pl-file.c $push_input_context as pl_push_input_context1_va
# (PRED_IMPL("$push_input_context", 1, push_input_context, 0)) — pl-file.c:1623-1632
function pl_push_input_context1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    type = PL_get_atom_ex(ld, PL__t0)
    type === nothing && return FFALSE
    return push_input_context(ld, type) ? FTRUE : FFALSE
end

# PORT: pl-file.c $pop_input_context as pl_pop_input_context0_va
# (PRED_IMPL("$pop_input_context", 0, pop_input_context, 0)) — pl-file.c:1635-1639
function pl_pop_input_context0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pop_input_context(ld) ? FTRUE : FFALSE
end

# PORT: pl-file.c $input_context as pl_input_context1_va
# (PRED_IMPL("$input_context", 1, input_context, 0)) — pl-file.c:1647-1672
"`'\$input_context'(-List)`: the list of `input(Type, File, Line, Stream)` terms of the input context stack, the top first (pl-file.c)."
function pl_input_context1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    tail = PL_copy_term_ref(ld, A1)
    head = PL_new_term_ref(ld)
    stream = PL_new_term_ref(ld)
    arg = PL_new_term_ref(ld)
    for c in Iterators.reverse(ld.input_context_stack)
        file = c.term_file === nothing ? mk_sym(T, :-) : c.term_file::T
        line = c.term_file === nothing ? 0 : c.term_line
        PL_put_variable(ld, stream)
        PL_unify_stream_or_alias(ld, stream, c.stream::IOSTREAM) || return FFALSE   # never NULL: the streams are open from the engine's creation
        PL_unify_list(ld, tail, head, tail) || return FFALSE
        PL_unify_functor(ld, head, mk_sym(T, :input), 4) || return FFALSE
        (
            _PL_get_arg(ld, 1, head, arg) && PL_unify_atom(ld, arg, c.type) &&
            _PL_get_arg(ld, 2, head, arg) && PL_unify_atom(ld, arg, file) &&
            _PL_get_arg(ld, 3, head, arg) && PL_unify_integer(ld, arg, line) &&
            PL_unify_arg(ld, 4, head, stream)
        ) || return FFALSE
    end
    return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
end

# ── flush, is_stream, $alias_stream (pl-file.c) ─────────────────────────────────────────────────

# PORT: pl-file.c ttyflush as pl_ttyflush0_va
# (PRED_IMPL("ttyflush", 0, ttyflush, 0)) — pl-file.c:3690-3702
"`ttyflush`: flush `user_output` (pl-file.c)."
function pl_ttyflush0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s = getStream(Suser_output(ld))
    if s !== nothing
        Sflush(s)
        return streamStatus(ld, s) ? FTRUE : FFALSE
    end
    return symbol_no_stream(ld, mk_sym(T, :user_output)) ? FTRUE : FFALSE
end

# PORT: pl-file.c is_stream as pl_is_stream1_va
# (PRED_IMPL("is_stream", 1, is_stream, 0)) — pl-file.c:5476-5487
"`is_stream(@Term)`: true if `Term` is a stream handle or the alias of an open stream (pl-file.c)."
function pl_is_stream1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    a = PL_get_atom(ld, PL__t0)
    a === nothing && return FFALSE
    return get_stream_handle(ld, a, SH_UNLOCKED) === nothing ? FFALSE : FTRUE
end

# PORT: pl-file.c $alias_stream as pl_dalias_stream2_va
# (PRED_IMPL("\$alias_stream", 2, dalias_stream, 0)) — pl-file.c:5457-5473
"`'\$alias_stream'(+Alias, -Stream)`: the stream blob the alias names (pl-file.c)."
function pl_dalias_stream2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    a = PL_get_atom_ex(ld, A1)
    a === nothing && return FFALSE
    s = get_stream_handle(ld, a, SH_UNLOCKED)
    s === nothing && return FFALSE
    s.context != 0 || return FFALSE
    return unify_stream_ref(ld, A2, s) ? FTRUE : FFALSE
end

# PORT: pl-file.c flush_output
"Flush the output stream term reference `out` names (0: the current output) (pl-file.c)."
function flush_output(ld::PL_local_data, out::term_t)::Bool
    s = getOutputStream(ld, out, S_DONTCARE)
    if s !== nothing
        Sflush(s)
        return streamStatus(ld, s)
    end
    return false
end

# PORT: pl-file.c flush_output1 as pl_flush_output1_va
# (PRED_IMPL("flush_output", 1, flush_output1, PL_FA_ISO)) — pl-file.c:5516-5521
"`flush_output(+Stream)` (pl-file.c)."
function pl_flush_output1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return flush_output(ld, PL__t0) ? FTRUE : FFALSE
end

# PORT: pl-file.c flush_output as pl_flush_output0_va
# (PRED_IMPL("flush_output", 0, flush_output, PL_FA_ISO)) — pl-file.c:5550-5555
"`flush_output` (pl-file.c): flush the current output."
function pl_flush_output0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return flush_output(ld, 0) ? FTRUE : FFALSE
end

# PORT: pl-file.c Swrite_null
# Representation: no `handle` (it is NULL in `nullFunctions`, the stream's `Snullfunctions`); `buf` is `mem` from `from`.
"The write of `nullFunctions`: everything is taken, nothing is kept (pl-file.c)."
Swrite_null(mem::Vector{UInt8}, from::Int, size::Int)::Int = size

# PORT: pl-file.c Sread_null
# Representation: as `Swrite_null`.
"The read of `nullFunctions`: end of file (pl-file.c)."
Sread_null(mem::Vector{UInt8}, from::Int, size::Int)::Int = 0

# PORT: pl-file.c Sseek_null
# Representation: no `handle`; `S_seek64` takes the errno of a failure, which upstream leaves in the global `errno`: it is
# `EINVAL` here (swipl 10.1.20 answers `seek(S, 0, eof, P)` on a null stream with `domain_error(position, 0)`).
"The seek of `nullFunctions`: `SIO_SEEK_SET` moves to `offset`, every other whence fails with -1 (pl-file.c)."
function Sseek_null(offset::Int64, whence::Int)::Int64
    if whence == SIO_SEEK_SET
        return offset
    end                         # SIO_SEEK_CUR, SIO_SEEK_END and the default
    return Int64(-1)
end

# PORT: pl-file.c Sclose_null
# Representation: no `handle`.
"The close of `nullFunctions`: nothing to release (pl-file.c)."
Sclose_null()::Int = 0

# PORT: pl-file.c open_null_stream as pl_open_null_stream1_va
# (PRED_IMPL("open_null_stream", 1, open_null_stream, 0)) — pl-file.c:4700-4712
# Representation: `nullFunctions` is the function set name `Snullfunctions` (see `IOFUNCTIONS`); `Snew` cannot fail.
"`open_null_stream(-Stream)` (pl-file.c): an output stream that discards what is written to it."
function pl_open_null_stream1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    sflags = SIO_NBUF | SIO_RECORDPOS | SIO_OUTPUT | SIO_TEXT
    s = Snew(nothing, sflags, Snullfunctions)

    initStreamLocale(ld, s)                          # pl-stream.c Snew
    s.unicode_atoms = ld.unicode_atoms
    s.encoding = ENC_UTF8
    return PL_unify_stream_or_alias(ld, A1, s) ? FTRUE : FFALSE
end

# ── set_input/1, set_output/1, current_input/1, current_output/1, line_count/2, line_position/2, tab/1,2 (pl-file.c) ──

# PORT: pl-file.c set_input as pl_set_input1_va
# (PRED_IMPL("set_input", 1, set_input, PL_FA_ISO)) — pl-file.c:5709-5720 (pin 18168e62)
# `setStandardStream` takes
# the reference the standard stream keeps. Under a second thread: `ld` is the calling thread's engine, as `GET_LD`; under GC: the old current
# input is released by `setStandardStream`, nothing else is allocated.
"`set_input(+Stream)`: make `Stream` the current input (pl-file.c)."
function pl_set_input1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s = getInputStream(ld, PL__t0, S_DONTCARE)
    if s !== nothing
        setStandardStream(ld, SNO_CURRENT_INPUT, s)
        releaseStream(s)
        return FTRUE
    end
    return FFALSE
end

# PORT: pl-file.c set_output as pl_set_output1_va
# (PRED_IMPL("set_output", 1, set_output, PL_FA_ISO)) — pl-file.c:5724-5735 (pin 18168e62)
"`set_output(+Stream)`: make `Stream` the current output (pl-file.c)."
function pl_set_output1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s = getOutputStream(ld, PL__t0, S_DONTCARE)
    if s !== nothing
        setStandardStream(ld, SNO_CURRENT_OUTPUT, s)
        releaseStream(s)
        return FTRUE
    end
    return FFALSE
end

# PORT: pl-file.c is_stream_blob
# (the stream table's entry for the atom decides, `_stream_ref_of`: only a stream blob has one)
"Whether the term reference `t` holds a stream blob (pl-file.c `is_stream_blob`)."
function is_stream_blob(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    a = PL_get_atom(ld, t)
    a === nothing && return false
    return _stream_ref_of(ld, a) !== nothing
end

# PORT: pl-file.c current_io
# SYNC 11.0.4: 964abee0d
# DIVERGES: `cur` is `nothing` when the current stream is unset; for a variable `t` upstream dereferences NULL, here `existence_error`.
"""
Unify `t` with the stream `cur`, or test a bound `t` (a stream blob or alias) against it (pl-file.c). The current stream may be inherited from
another thread that closed it. Report this as the alias `name`, as format/1, etc.
"""
function current_io(
    ld::PL_local_data{T}, t::term_t, cur::Union{Nothing, IOSTREAM}, name::Symbol
)::Bool where {T}
    if PL_is_variable(ld, t)
        cur === nothing && return no_stream(ld, 0, name)
        register_stream(ld, cur) || return symbol_no_stream(ld, mk_sym(T, name))
        return unify_stream_ref(ld, t, cur)
    else
        is_stream_blob(ld, t) || return not_a_stream(ld, t, 0)
        s = term_stream_handle(ld, t, SH_ALIAS | SH_UNLOCKED)
        s === nothing && return false
        return s === cur
    end
end

# PORT: pl-file.c current_input as pl_current_input1_va
# (PRED_IMPL("current_input", 1, current_input, PL_FA_ISO)) — pl-file.c:5727-5731
"`current_input(-Stream)`: the current input stream (pl-file.c)."
function pl_current_input1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return current_io(ld, PL__t0, Scurin(ld), :current_input) ? FTRUE : FFALSE
end

# PORT: pl-file.c current_output as pl_current_output1_va
# (PRED_IMPL("current_output", 1, current_output, PL_FA_ISO)) — pl-file.c:5734-5738
"`current_output(-Stream)`: the current output stream (pl-file.c)."
function pl_current_output1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return current_io(ld, PL__t0, Scurout(ld), :current_output) ? FTRUE : FFALSE
end

# PORT: pl-file.c PL_current_input
"The current input of `ld` if it is open, else `nothing` (pl-file.c)."
PL_current_input(ld::PL_local_data)::Union{Nothing, IOSTREAM} = getStream(Scurin(ld))

# PORT: pl-file.c PL_current_output
"The current output of `ld` if it is open, else `nothing` (pl-file.c)."
PL_current_output(ld::PL_local_data)::Union{Nothing, IOSTREAM} = getStream(Scurout(ld))

# PORT: pl-file.c getStreamWithPosition
# Representation: returns the stream or `nothing` (upstream: `bool` and `IOSTREAM **sp`).
"The stream `stream` names if it records a position, else `permission_error(property, position, Stream)` (pl-file.c)."
function getStreamWithPosition(
    ld::PL_local_data{T}, stream::term_t
)::Union{Nothing, IOSTREAM} where {T}
    s = PL_get_stream(ld, stream, UInt32(0))
    s === nothing && return nothing
    if s.position === nothing
        _PL_permission_error(ld, :property, :position, stream)     # non-ISO
        releaseStream(s)
        return nothing
    end
    return s
end

# PORT: pl-file.c line_count as pl_line_count2_va
# (PRED_IMPL("line_count", 2, line_count, 0)) — pl-file.c:5773-5785
"`line_count(+Stream, -Count)`: the line number of `Stream` (pl-file.c)."
function pl_line_count2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s = getStreamWithPosition(ld, PL__t0)
    s === nothing && return FFALSE
    n = (s.position::IOPOS).lineno
    releaseStream(s)
    return PL_unify_integer(ld, PL__t0 + 1, n) ? FTRUE : FFALSE
end

# PORT: pl-file.c line_position as pl_line_position2_va
# (PRED_IMPL("line_position", 2, line_position, 0)) — pl-file.c:5789-5801
"`line_position(+Stream, -Position)`: the column of `Stream` (pl-file.c)."
function pl_line_position2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s = getStreamWithPosition(ld, PL__t0)
    s === nothing && return FFALSE
    n = (s.position::IOPOS).linepos
    releaseStream(s)
    return PL_unify_integer(ld, PL__t0 + 1, n) ? FTRUE : FFALSE
end

# PORT: pl-file.c byte_count as pl_byte_count2_va
# (PRED_IMPL("byte_count", 2, byte_count, 0)) — pl-file.c:5782-5795 (pin 18168e62)
# `getStreamWithPosition` has
# made sure `position` is set.
"`byte_count(+Stream, -Count)`: the byte position of `Stream` (pl-file.c)."
function pl_byte_count2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s = getStreamWithPosition(ld, PL__t0)
    s === nothing && return FFALSE
    n = (s.position::IOPOS).byteno
    releaseStream(s)
    return PL_unify_integer(ld, PL__t0 + 1, n) ? FTRUE : FFALSE
end

# PORT: pl-file.c character_count as pl_character_count2_va
# (PRED_IMPL("character_count", 2, character_count, 0)) — pl-file.c:5798-5811 (pin 18168e62)
"`character_count(+Stream, -Count)`: the character position of `Stream` (pl-file.c)."
function pl_character_count2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s = getStreamWithPosition(ld, PL__t0)
    s === nothing && return FFALSE
    n = (s.position::IOPOS).charno
    releaseStream(s)
    return PL_unify_integer(ld, PL__t0 + 1, n) ? FTRUE : FFALSE
end

# PORT: pl-file.c tab
"Write `spaces` (an integer expression) space characters to the text output stream `out` names (pl-file.c)."
function tab(ld::PL_local_data, out::term_t, spaces::term_t)::Bool
    s = getTextOutputStream(ld, out)
    s === nothing && return false
    count = PL_eval_expression_to_int64_ex(ld, spaces)
    count === nothing && return false

    while count > 0
        count -= 1
        Sputcode(Int(' '), s) < 0 && break
    end

    return streamStatus(ld, s)
end

# PORT: pl-file.c tab2 as pl_tab2_va
# (PRED_IMPL("tab", 2, tab2, 0)) — pl-file.c:3837-3841
"`tab(+Stream, +Amount)`: write `Amount` spaces to `Stream` (pl-file.c)."
function pl_tab2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return tab(ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE
end

# PORT: pl-file.c tab1 as pl_tab1_va
# (PRED_IMPL("tab", 1, tab1, 0)) — pl-file.c:3844-3848
"`tab(+Amount)`: write `Amount` spaces to the current output (pl-file.c)."
function pl_tab1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return tab(ld, 0, PL__t0) ? FTRUE : FFALSE
end

# ── set_stream_position/2, seek/4, set_end_of_stream/1 (pl-file.c) ──────────────────────────────

# PORT: pl-file.c getRepositionableStream
# Representation: returns the stream or `nothing` (upstream: `bool` and `IOSTREAM **sp`); "has a `seek` function" is
# `S_has_seek_member` (a function set is a name, not a table of pointers).
"The stream `stream` names (an atom), if it records a position and can seek, else `permission_error(reposition, stream, S)`."
function getRepositionableStream(
    ld::PL_local_data{T}, stream::term_t
)::Union{Nothing, IOSTREAM} where {T}
    a = PL_get_atom(ld, stream)
    if a === nothing
        not_a_stream(ld, stream, SH_ALIAS)
        return nothing
    end
    s = get_stream_handle(ld, a, SH_ERRORS)
    s === nothing && return nothing
    if s.position === nothing || !S_has_seek_member(s)
        _PL_permission_error(ld, :reposition, :stream, stream)
        releaseStream(s)
        return nothing
    end
    return s
end

# PORT: pl-file.c set_stream_position as pl_set_stream_position2_va
# (PRED_IMPL("set_stream_position", 2, set_stream_position, PL_FA_ISO))
# Representation: the errno of a failed seek comes back from `Sseek64_errno` (upstream: the global `errno`).
# As upstream, a failed seek leaves the stream's error flag set and the stream locked (no `releaseStream` on that path).
"`set_stream_position(+Stream, +Pos)`: re-position `Stream` to `'\$stream_position'(Char, Line, LinePos, Byte)` (pl-file.c)."
function pl_set_stream_position2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    stream, pos = PL__t0, PL__t0 + 1
    a = PL_new_term_ref(ld)

    s = getRepositionableStream(ld, stream)
    s === nothing && return FFALSE

    charno = lineno = linepos = byteno = nothing
    if PL_is_functor(ld, pos, mk_sym(T, Symbol("\$stream_position")), 4) &&
        _PL_get_arg(ld, 1, pos, a)
        charno = PL_get_int64(ld, a)
        _PL_get_arg(ld, 2, pos, a) && (lineno = PL_get_long(ld, a))
        _PL_get_arg(ld, 3, pos, a) && (linepos = PL_get_long(ld, a))
        _PL_get_arg(ld, 4, pos, a) && (byteno = PL_get_int64(ld, a))
    end
    if charno === nothing || lineno === nothing || linepos === nothing ||
        byteno === nothing
        releaseStream(s)
        PL_error(
            ld, "stream_position", 3, "", ERR_DOMAIN, mk_sym(T, :stream_position), pos
        )
        return FFALSE
    end

    rc, errnum = Sseek64_errno(s, Int64(byteno), SIO_SEEK_SET)
    if rc != 0
        PL_error(
            ld, "", 0, Base.Libc.strerror(errnum), ERR_FILE_OPERATION,
            mk_sym(T, :reposition), mk_sym(T, :stream), stream, errnum
        )
        return FFALSE
    end

    p = s.position::IOPOS
    p.byteno = byteno
    p.charno = charno
    p.lineno = Int(lineno % Cint)                       # (int)lineno
    p.linepos = Int(linepos % Cint)                     # (int)linepos
    Sresetesc(p)
    releaseStream(s)

    return FTRUE
end

# PORT: pl-file.c seek as pl_seek4_va
# (PRED_IMPL("seek", 4, seek, 0))
# Representation: the errno of a failed seek comes back from `Sseek64_errno` (upstream: the global `errno`), and the
# permission error's message is `strerror` of it (the sentinel `MSG_ERRNO` is only understood by
# `ERR_FILE_OPERATION` and `ERR_SYSCALL`).
"`seek(+Stream, +Offset, +Method, -NewLocation)`: move `Stream`'s position (`bof`, `current`, `eof`), in units of its encoding (pl-file.c)."
function pl_seek4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    stream, offset, method, newloc = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3

    m = PL_get_atom_ex(ld, method)
    m === nothing && return FFALSE

    if _sym_is(m, :bof)
        whence = SIO_SEEK_SET
    elseif _sym_is(m, :current)
        whence = SIO_SEEK_CUR
    elseif _sym_is(m, :eof)
        whence = SIO_SEEK_END
    else
        PL_error(ld, "seek", 4, "", ERR_DOMAIN, mk_sym(T, :seek_method), method)
        return FFALSE
    end

    off = PL_get_int64(ld, offset)
    if off === nothing
        PL_error(ld, "seek", 4, "", ERR_DOMAIN, mk_sym(T, :integer), offset)
        return FFALSE
    end

    s = PL_get_stream_handle(ld, stream)
    s === nothing && return FFALSE

    unit = Sunit_size(s)

    off *= unit
    rc, errnum = Sseek64_errno(s, Int64(off), whence)
    if rc < 0
        if errnum == EINVAL
            PL_error(
                ld, "seek", 4, "offset out of range", ERR_DOMAIN, mk_sym(T, :position),
                offset
            )
        else
            PL_error(
                ld, "seek", 4, Base.Libc.strerror(errnum), ERR_PERMISSION,
                mk_sym(T, :reposition), mk_sym(T, :stream), stream
            )
        end
        Sclearerr(s, ld)
        releaseStream(s)
        return FFALSE
    end

    new = div(Stell64(s), unit)
    releaseStream(s)

    return PL_unify_int64(ld, newloc, Int(new)) ? FTRUE : FFALSE
end

# PORT: pl-file.c set_end_of_stream as pl_set_end_of_stream1_va
# (PRED_IMPL("set_end_of_stream", 1, set_end_of_stream, 0))
"`set_end_of_stream(+Stream)`: truncate the file of the output stream `Stream` at its current position (pl-file.c)."
function pl_set_end_of_stream1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    s = PL_get_stream(ld, A1, SIO_OUTPUT)
    s === nothing && return FFALSE

    fileno = Sfileno(s)
    if fileno >= 0
        @static if Sys.iswindows()
            rc, errnum = ftruncate_nt(fileno, Int(Stell64(s)))
        else
            rc = @ccall ftruncate(fileno::Cint, Stell64(s)::Int64)::Cint
            errnum = Int(Base.Libc.errno())
        end
        rc == 0 || PL_error(
            ld, "", 0, MSG_ERRNO, ERR_FILE_OPERATION, mk_sym(T, :set_end_of_stream),
            mk_sym(T, :stream), A1, errnum
        )
        releaseStream(s)
        return rc == 0 ? FTRUE : FFALSE
    end
    PL_error(
        ld, "", 0, "not a file", ERR_PERMISSION, mk_sym(T, :set_end_of_stream),
        mk_sym(T, :stream), A1
    )
    releaseStream(s)
    return FFALSE
end

# ── at_end_of_stream/0,1, get_code/1,2, put_code/1,2 (pl-file.c) ────────────────────────────────

# PORT: pl-file.c at_end_of_stream
"Whether the input stream `stream` names (0: the current input) is at its end; an unbuffered stream is a permission error (pl-file.c)."
function at_end_of_stream(ld::PL_local_data{T}, stream::term_t)::Bool where {T}
    s = getInputStream(ld, stream, S_DONTCARE)
    s === nothing && return false                   # exception

    rval = Sfeof(s)

    if rval < 0
        PL_error(
            ld, "", 0, "not-buffered stream", ERR_PERMISSION, mk_sym(T, :end_of_stream),
            mk_sym(T, :stream), stream
        )
        rval = 0
    end

    rval != 0 && Sferror(s) != 0 && return streamStatus(ld, s)     # due to error
    releaseStream(s)

    return rval != 0
end

# PORT: pl-file.c at_end_of_stream as pl_at_end_of_stream1_va
# (PRED_IMPL("at_end_of_stream", 1, at_end_of_stream, PL_FA_ISO)) — pl-file.c:5850-5853
"`at_end_of_stream(+Stream)`: true if `Stream` is at its end (pl-file.c)."
function pl_at_end_of_stream1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return at_end_of_stream(ld, PL__t0) ? FTRUE : FFALSE
end

# PORT: pl-file.c at_end_of_stream0 as pl_at_end_of_stream0_va
# (PRED_IMPL("at_end_of_stream", 0, at_end_of_stream0, PL_FA_ISO)) — pl-file.c:5856-5859
"`at_end_of_stream`: true if the current input is at its end (pl-file.c)."
function pl_at_end_of_stream0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return at_end_of_stream(ld, 0) ? FTRUE : FFALSE
end

# PORT: pl-file.c get_code2
function get_code2(ld::PL_local_data{T}, in::term_t, chr::term_t)::Bool where {T}
    s = getTextInputStream(ld, in)
    if s !== nothing
        c = Sgetcode(s)

        streamStatus(ld, s) || return false         # I/O error

        PL_unify_integer(ld, chr, c) && return true

        PL_get_char(ld, chr, true)                  # set type-error
    end
    return false
end

# PORT: pl-file.c get_code as pl_get_code2_va
# (PRED_IMPL("get_code", 2, get_code2, 0)) — pl-file.c:3641-3645
"`get_code(+Stream, -Code)`: read the next character code of `Stream`; -1 at its end (pl-file.c)."
function pl_get_code2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return get_code2(ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE
end

# PORT: pl-file.c get_code1 as pl_get_code1_va
# (PRED_IMPL("get_code", 1, get_code1, 0)) — pl-file.c:3648-3652
"`get_code(-Code)`: read the next character code of the current input (pl-file.c)."
function pl_get_code1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return get_code2(ld, 0, PL__t0) ? FTRUE : FFALSE
end

# ── protocol (pl-file.c): noprotocol/0, protocolling/1 ──────────────────────────────────────────

# PORT: pl-file.c noprotocol
# Representation: `newTableEnumPP(streamContext)` is the live entries of `PL_global_data.stream_table`.
"Stop protocolling: take the `tee`s of the protocol stream away, close it and clear `Sprotocol`; always true (pl-file.c)."
function noprotocol(ld::PL_local_data)::Bool
    p = ld.IO_streams[SNO_PROTOCOL + 1]                 # Sprotocol
    if p !== nothing
        s = getStream(p)
        if s !== nothing
            for q in _query_gd(ld).stream_table
                q !== nothing && q.tee === s && (q.tee = nothing)
            end
            closeStream(ld, s)
            ld.IO_streams[SNO_PROTOCOL + 1] = nothing   # Sprotocol = NULL
        end
    end
    return true
end

# PORT: pl-file.c noprotocol as pl_noprotocol0_va
# (PRED_IMPL("noprotocol", 0, noprotocol, 0)) — pl-file.c:2128-2130.
"`noprotocol`: stop protocolling (pl-file.c)."
function pl_noprotocol0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return noprotocol(ld) ? FTRUE : FFALSE
end

# PORT: pl-file.c protocolling as pl_protocolling1_va
# (PRED_IMPL("protocolling", 1, protocolling, 0)) — pl-file.c:3759-3774.
"`protocolling(-File)`: the file the protocol is written to (its name, else the stream's alias or blob); fails when no protocol is on (pl-file.c)."
function pl_protocolling1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s = ld.IO_streams[SNO_PROTOCOL + 1]
    if s !== nothing
        a = fileNameStream(_query_gd(ld), s)
        if a !== nothing
            return PL_unify_atom(ld, PL__t0, a) ? FTRUE : FFALSE
        else
            return PL_unify_stream_or_alias(ld, PL__t0, s) ? FTRUE : FFALSE
        end
    end
    return FFALSE
end

# PORT: pl-file.c openProtocol
"`protocol`'s and `protocola`'s common body: open `f` and make the standard streams copy to it (pl-file.c)."
function openProtocol(ld::PL_local_data{T}, f::term_t, appnd::Bool)::Bool where {T}
    mode = PL_new_term_ref(ld)

    noprotocol(ld)

    PL_put_atom(ld, mode, mk_sym(T, appnd ? :append : :write))
    s = openStream(ld, f, mode, 0)
    if s !== nothing
        s.flags |= SIO_NOCLOSE                          # stays open when a goal is given up early

        ld.IO_streams[SNO_PROTOCOL + 1] = s             # Sprotocol
        for u in (Suser_input(ld), Suser_output(ld), Suser_error(ld))
            u === nothing || (u.tee = s)
        end

        return true
    end

    return false
end

# PORT: pl-file.c protocol as pl_protocol1_va
# (PRED_IMPL("protocol", 1, protocol, 0)) — pl-file.c:3746-3750 (pin 18168e62)
"`protocol(+File)`: copy the terminal interaction to `File` (pl-file.c)."
function pl_protocol1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return openProtocol(ld, PL__t0, false) ? FTRUE : FFALSE
end

# PORT: pl-file.c protocola as pl_protocola1_va
# (PRED_IMPL("protocola", 1, protocola, 0)) — pl-file.c:3752-3756 (pin 18168e62)
"`protocola(+File)`: `protocol/1`, appending to `File` (pl-file.c)."
function pl_protocola1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return openProtocol(ld, PL__t0, true) ? FTRUE : FFALSE
end

# ── byte input (pl-file.c): get_byte/1,2 ────────────────────────────────────────────────────────

# PORT: pl-file.c get_byte2
"Read the next byte of the binary input stream `in` names (0: the current input) and unify it with `chr`; -1 at its end (pl-file.c)."
function get_byte2(ld::PL_local_data{T}, in::term_t, chr::term_t)::Bool where {T}
    s = getBinaryInputStream(ld, in)
    if s !== nothing
        c = Sgetc(s)

        PL_unify_integer(ld, chr, c) && return streamStatus(ld, s)

        Sferror(s) != 0 && return streamStatus(ld, s)

        PL_get_char(ld, chr, true)                  # set type-error
    end
    return false
end

# PORT: pl-file.c get_byte as pl_get_byte2_va
# (PRED_IMPL("get_byte", 2, get_byte2, 0); the table entry has PL_FA_ISO)
"`get_byte(+Stream, -Byte)`: read the next byte of the binary stream `Stream`; -1 at its end (pl-file.c)."
function pl_get_byte2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return get_byte2(ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE
end

# PORT: pl-file.c get_byte1 as pl_get_byte1_va
# (PRED_IMPL("get_byte", 1, get_byte1, 0); the table entry has PL_FA_ISO)
"`get_byte(-Byte)`: read the next byte of the current input (pl-file.c)."
function pl_get_byte1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return get_byte2(ld, 0, PL__t0) ? FTRUE : FFALSE
end

# PORT: pl-file.c put_code
# (the form with `ld` first is not pl-stream.jl's `put_code(c, s)`)
"Write the character code `chr` to the text output stream `stream` names (0: the current output) (pl-file.c)."
function put_code(ld::PL_local_data, stream::term_t, chr::term_t)::Bool
    c = PL_get_char(ld, chr, false)
    c === nothing && return false
    s = getTextOutputStream(ld, stream)
    s === nothing && return false

    Sputcode(c, s)

    return streamStatus(ld, s)
end

# PORT: pl-file.c put_code2 as pl_put_code2_va
# (PRED_IMPL("put_code", 2, put_code2, 0)) — pl-file.c:3447-3451
"`put_code(+Stream, +Code)`: write the character `Code` to `Stream` (pl-file.c)."
function pl_put_code2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return put_code(ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE
end

# PORT: pl-file.c put_code1 as pl_put_code1_va
# (PRED_IMPL("put_code", 1, put_code1, 0)) — pl-file.c:3455-3459
"`put_code(+Code)`: write the character `Code` to the current output (pl-file.c)."
function pl_put_code1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return put_code(ld, 0, PL__t0) ? FTRUE : FFALSE
end

# PORT: pl-file.c put as pl_put2_va
# (PRED_IMPL("put", 2, put2, 0)) — pl-file.c:3505
"`put(+Stream, +Code)`: write the character `Code` to `Stream`, as `put_code/2` (pl-file.c)."
function pl_put2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return put_code(ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE
end

# PORT: pl-file.c put1 as pl_put1_va
# (PRED_IMPL("put", 1, put1, 0)) — pl-file.c:3513
"`put(+Code)`: write the character `Code` to the current output, as `put_code/1` (pl-file.c)."
function pl_put1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return put_code(ld, 0, PL__t0) ? FTRUE : FFALSE
end

# ── byte output (pl-file.c): put_byte/1,2 ───────────────────────────────────────────────────────

# PORT: pl-file.c put_byte
# (the form with `ld` first is not pl-stream.jl's `put_byte(c, s)`)
"Write the byte `byte` to the binary output stream `stream` names (0: the current output) (pl-file.c)."
function put_byte(ld::PL_local_data{T}, stream::term_t, byte::term_t)::Bool where {T}
    c = PL_get_integer(ld, byte)
    if c === nothing || c < 0 || c > 255
        PL_error(ld, ERR_TYPE, mk_sym(T, :byte), byte)
        return false
    end
    s = getBinaryOutputStream(ld, stream)
    s === nothing && return false

    Sputc(c, s)

    return streamStatus(ld, s)
end

# PORT: pl-file.c put_byte2 as pl_put_byte2_va
# (PRED_IMPL("put_byte", 2, put_byte2, 0); the table entry has PL_FA_ISO)
"`put_byte(+Stream, +Byte)`: write a byte to the binary stream `Stream` (pl-file.c)."
function pl_put_byte2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return put_byte(ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE
end

# PORT: pl-file.c put_byte1 as pl_put_byte1_va
# (PRED_IMPL("put_byte", 1, put_byte1, 0); the table entry has PL_FA_ISO)
"`put_byte(+Byte)`: write a byte to the current output (pl-file.c)."
function pl_put_byte1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return put_byte(ld, 0, PL__t0) ? FTRUE : FFALSE
end

# ── character input (pl-file.c): get_char/1,2, peek_char/1,2, peek_code/1,2, skip/2, get_single_char/1 ──

# PORT: pl-privitf.c PL_unify_char
# (`how` is `:char`, `:code` or `:byte`: `PL_CHAR`, `PL_CODE`, `PL_BYTE`)
# Kept in os/pl-file.jl.
"Unify the term reference `chr` with the character `c` as `how` asks; a bound `chr` is compared (pl-privitf.c)."
function PL_unify_char(
    ld::PL_local_data{T}, chr::term_t, c::Int, how::Symbol
)::Bool where {T}
    if PL_is_variable(ld, chr)
        how === :char && return PL_unify_atom(ld, chr, codeToAtom(T, c))
        return PL_unify_integer(ld, chr, c)
    end
    c2 = PL_get_char(ld, chr, true)
    c2 === nothing && return false
    return c == c2
end

# PORT: pl-file.c get_char2
function get_char2(ld::PL_local_data{T}, in::term_t, chr::term_t)::Bool where {T}
    s = getTextInputStream(ld, in)
    if s !== nothing
        c = Sgetcode(s)

        streamStatus(ld, s) || return false         # I/O error

        PL_unify_atom(ld, chr, codeToAtom(T, c)) && return true     # (c == -1: ATOM_end_of_file)

        PL_get_char(ld, chr, true)                  # set type-error
    end
    return false
end

# PORT: pl-file.c get_char as pl_get_char2_va
# (PRED_IMPL("get_char", 2, get_char2, 0); the table entry has PL_FA_ISO) — pl-file.c:3676-3680
"`get_char(+Stream, -Char)`: read the next character of `Stream`; `end_of_file` at its end (pl-file.c)."
function pl_get_char2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return get_char2(ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE
end

# PORT: pl-file.c get_char1 as pl_get_char1_va
# (PRED_IMPL("get_char", 1, get_char1, 0); the table entry has PL_FA_ISO) — swipl-devel 18168e62, src/os/pl-file.c:3725-3728
"`get_char(-Char)`: read the next character of the current input; `end_of_file` at its end (pl-file.c)."
function pl_get_char1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return get_char2(ld, 0, PL__t0) ? FTRUE : FFALSE
end

# PORT: pl-file.c peek
# `pos = s->posbuf` copies the struct upstream; `IOPOS` is a mutable object
# that `s.position` refers to, so its fields are saved and written back into the same object.
"Peek the next character or byte of the input stream `stream` names and unify it with `chr` as `how` asks (pl-file.c)."
function peek(
    ld::PL_local_data{T}, stream::term_t, chr::term_t, how::Symbol
)::Bool where {T}
    s = getInputStream(ld, stream, how === :byte ? S_BINARY : S_TEXT)
    s === nothing && return false
    if (s.flags & SIO_NBUF) != 0 || (s.bufsize != 0 && s.bufsize < UNDO_SIZE)   # PL_MB_LEN_MAX
        releaseStream(s)
        return PL_error(
            ld, "", 0, "stream is unbuffered", ERR_PERMISSION,
            mk_sym(T, :peek), mk_sym(T, :stream), stream
        )
    end
    c = if how === :byte
        p = s.posbuf                                    # IOPOS pos = s->posbuf
        byteno, charno, lineno = p.byteno, p.charno, p.lineno
        linepos, esc_state = p.linepos, p.esc_state
        b = Sgetc(s)
        b != EOF && Sungetc(b, s)
        p.byteno, p.charno, p.lineno = byteno, charno, lineno   # s->posbuf = pos
        p.linepos, p.esc_state = linepos, esc_state
        b
    else
        Speekcode(s)
    end
    Sferror(s) != 0 && return streamStatus(ld, s)
    releaseStream(s)
    return PL_unify_char(ld, chr, c, how)
end

# PORT: pl-file.c peek_code as pl_peek_code2_va
# (PRED_IMPL("peek_code", 2, peek_code2, 0); the table entry has PL_FA_ISO) — swipl-devel 18168e62, src/os/pl-file.c:5982-5985
"`peek_code(+Stream, -Code)`: the next character code of `Stream` without reading it; -1 at its end (pl-file.c)."
function pl_peek_code2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return peek(ld, PL__t0, PL__t0 + 1, :code) ? FTRUE : FFALSE
end

# PORT: pl-file.c peek_code1 as pl_peek_code1_va
# (PRED_IMPL("peek_code", 1, peek_code1, 0); the table entry has PL_FA_ISO) — swipl-devel 18168e62, src/os/pl-file.c:5989-5992
"`peek_code(-Code)`: the next character code of the current input without reading it (pl-file.c)."
function pl_peek_code1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return peek(ld, 0, PL__t0, :code) ? FTRUE : FFALSE
end

# PORT: pl-file.c peek_char as pl_peek_char2_va
# (PRED_IMPL("peek_char", 2, peek_char2, 0); the table entry has PL_FA_ISO) — pl-file.c:5954-5958
"`peek_char(+Stream, -Char)`: the next character of `Stream` without reading it (pl-file.c)."
function pl_peek_char2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return peek(ld, PL__t0, PL__t0 + 1, :char) ? FTRUE : FFALSE
end

# PORT: pl-file.c peek_char1 as pl_peek_char1_va
# (PRED_IMPL("peek_char", 1, peek_char1, 0); the table entry has PL_FA_ISO) — swipl-devel 18168e62, src/os/pl-file.c:6003-6006
"`peek_char(-Char)`: the next character of the current input without reading it (pl-file.c)."
function pl_peek_char1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return peek(ld, 0, PL__t0, :char) ? FTRUE : FFALSE
end

# PORT: pl-file.c peek_byte as pl_peek_byte2_va
# (PRED_IMPL("peek_byte", 2, peek_byte2, 0); the table entry has PL_FA_ISO)
"`peek_byte(+Stream, -Byte)`: the next byte of the binary stream `Stream` without reading it (pl-file.c)."
function pl_peek_byte2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return peek(ld, PL__t0, PL__t0 + 1, :byte) ? FTRUE : FFALSE
end

# PORT: pl-file.c peek_byte1 as pl_peek_byte1_va
# (PRED_IMPL("peek_byte", 1, peek_byte1, 0); the table entry has PL_FA_ISO)
"`peek_byte(-Byte)`: the next byte of the current input without reading it (pl-file.c)."
function pl_peek_byte1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return peek(ld, 0, PL__t0, :byte) ? FTRUE : FFALSE
end

# PORT: pl-file.c skip
function skip(ld::PL_local_data, in::term_t, chr::term_t)::Bool
    c = PL_get_char(ld, chr, false)
    c === nothing && return false
    s = getTextInputStream(ld, in)
    s === nothing && return false

    while true
        r = Sgetcode(s)
        (r == c || r == EOF) && break
    end

    return streamStatus(ld, s)
end

# PORT: pl-file.c skip2 as pl_skip2_va
# (PRED_IMPL("skip", 2, skip2, 0)) — pl-file.c:3549-3553
"`skip(+Stream, +Code)`: read `Stream` up to and including `Code` (pl-file.c)."
function pl_skip2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return skip(ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE
end

# PORT: pl-file.c skip1 as pl_skip1_va
# (PRED_IMPL("skip", 1, skip1, 0)) — pl-file.c:3582-3587 (pin 18168e62)
"`skip(+Code)`: read the current input up to and including `Code` (pl-file.c)."
function pl_skip1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return skip(ld, 0, PL__t0) ? FTRUE : FFALSE
end

# PORT: pl-file.c fill_buffer as pl_fill_buffer1_va
# (PRED_IMPL("fill_buffer", 1, fill_buffer, 0)) — pl-file.c:5905-5929 (pin 18168e62)
"`fill_buffer(+Stream)`: read the next block into the buffer of the input stream `Stream`, leaving it unread (pl-file.c)."
function pl_fill_buffer1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    stream = PL__t0
    s = getInputStream(ld, stream, S_DONTCARE)
    s === nothing && return FFALSE

    if (s.flags & SIO_NBUF) != 0
        PL_release_stream(ld, s) || return FFALSE
        return _PL_permission_error(ld, :fill_buffer, :stream, stream) ? FTRUE : FFALSE
    end

    if (s.flags & SIO_FEOF) == 0
        if S__fillbuf(s) < 0
            return PL_release_stream(ld, s) ? FTRUE : FFALSE
        end
        s.bufp -= 1
    end
    return PL_release_stream(ld, s) ? FTRUE : FFALSE
end

# PORT: pl-file.c peek_string as pl_peek_string3_va
# (PRED_IMPL("peek_string", 3, peek_string, 0)) — pl-file.c:3373-3436 (pin 18168e62)
# Representation: `text.text.t = s->bufp` is the bytes `s.mem[bufp:limitp-1]` (a copy: `PL_chars_t` owns its bytes), `PL_STRINGS_MARK`/
# `PL_free_text` are not needed (Julia's GC owns the text); `PL_unify_text_range(A3, &text, 0, len, PL_STRING)` and
# `PL_unify_text(A3, 0, &text, PL_STRING)` are the ports of pl-text.c.
# DIVERGES: `PL_unify_text_range` takes a canonical text only, which `PL_canonicalise_text` does not leave after decoding UTF-16:
# the text is canonicalised once more before it, so a surrogate pair is `representation_error(code_point)` as it is after a read
# to the end. swipl has no answer for a UTF-16 stream that holds `Len` characters or more (no oracle row).
"`peek_string(+Stream, +Len, -String)`: the next `Len` characters (or all that is left) of `Stream` as a string, unread (pl-file.c)."
function pl_peek_string3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    len = PL_get_size_ex(ld, A2)
    len === nothing && return FFALSE

    s = getInputStream(ld, A1, S_DONTCARE)
    s === nothing && return FFALSE

    while true
        if s.limitp > s.bufp
            text = PL_chars_t(
                s.mem[s.bufp:(s.limitp - 1)], s.limitp - s.bufp, s.encoding, false
            )

            if !PL_canonicalise_text_ex(ld, text)
                releaseStream(s)
                return FFALSE
            end
            if text.length >= len
                rc =
                    PL_canonicalise_text_ex(ld, text) &&
                    PL_unify_text_range(ld, A3, text, 0, len, PL_STRING)
                releaseStream(s)
                return rc ? FTRUE : FFALSE
            end
        end

        if s.limitp - s.bufp == s.bufsize
            Ssetbuffer(s, nothing, s.bufsize * 2)
        end

        if S__fillbuf(s) < 0
            if Sferror(s) != 0
                return streamStatus(ld, s) ? FTRUE : FFALSE
            end
            s.flags &= ~SIO_FEOF

            text = PL_chars_t(
                s.mem[s.bufp:(s.limitp - 1)], s.limitp - s.bufp, s.encoding, false
            )
            rc =
                PL_canonicalise_text_ex(ld, text) &&
                PL_unify_text(ld, A3, 0, text, PL_STRING)
            releaseStream(s)
            return rc ? FTRUE : FFALSE
        end
        s.bufp -= 1
    end
end

# PORT: pl-file.c copy_stream_data
# (swipl-devel 18168e62, src/os/pl-file.c:6289-6335)
# (`len` is 0 for no length, as upstream's callers pass it)
"Copy all the data, or the next `len` characters, of the input stream `in` names to the output stream `out` names (pl-file.c)."
function copy_stream_data(ld::PL_local_data, in::term_t, out::term_t, len::term_t)::Bool
    i = getInputStream(ld, in, S_DONTCARE)
    i === nothing && return false
    o = getOutputStream(ld, out, S_DONTCARE)
    if o === nothing
        releaseStream(i)
        return false
    end
    count = 0

    if len == 0
        while (c = Sgetcode(i)) != EOF
            count += 1
            if count % 4096 == 0 && PL_handle_signals(ld) < 0
                releaseStream(i)
                releaseStream(o)
                return false
            end
            if Sputcode(c, o) < 0
                releaseStream(i)
                return streamStatus(ld, o)
            end
        end
    else
        n = PL_get_int64_ex(ld, len)
        n === nothing && return false

        while true
            more = n > 0                            # n-- > 0
            n -= 1
            more || break
            c = Sgetcode(i)
            c == EOF && break
            count += 1
            if count % 4096 == 0 && PL_handle_signals(ld) < 0
                releaseStream(i)
                releaseStream(o)
                return false
            end
            Sputcode(c, o) < 0 && break
        end
    end

    rc = streamStatus(ld, o)
    rc = streamStatus(ld, i) && rc

    return rc
end

# PORT: pl-file.c copy_stream_data3 as pl_copy_stream_data3_va
# (PRED_IMPL("copy_stream_data", 3, copy_stream_data3, 0)) — pl-file.c:6337-6341 (pin 18168e62)
"`copy_stream_data(+StreamIn, +StreamOut, +Len)`: copy `Len` characters from `StreamIn` to `StreamOut` (pl-file.c)."
function pl_copy_stream_data3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return copy_stream_data(ld, PL__t0, PL__t0 + 1, PL__t0 + 2) ? FTRUE : FFALSE
end

# PORT: pl-file.c copy_stream_data2 as pl_copy_stream_data2_va
# (PRED_IMPL("copy_stream_data", 2, copy_stream_data2, 0)) — pl-file.c:6343-6347 (pin 18168e62)
"`copy_stream_data(+StreamIn, +StreamOut)`: copy all data of `StreamIn` to `StreamOut` (pl-file.c)."
function pl_copy_stream_data2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return copy_stream_data(ld, PL__t0, PL__t0 + 1, 0) ? FTRUE : FFALSE
end

# PORT: pl-file.c get_nonblank
"Read the next non-blank character code of the input stream `in` names (0: the current input) and unify it with `chr`; -1 at its end (pl-file.c)."
function get_nonblank(ld::PL_local_data, in::term_t, chr::term_t)::Bool
    s = getTextInputStream(ld, in)
    if s !== nothing
        while true
            c = Sgetcode(s)

            if c == EOF
                PL_unify_integer(ld, chr, -1) || return false
                return streamStatus(ld, s)
            end

            if !isBlankW(c)
                releaseStream(s)
                return PL_unify_integer(ld, chr, c)
            end
        end
    end

    return false
end

# PORT: pl-file.c get as pl_get2_va
# (PRED_IMPL("get", 2, get2, 0)) — pl-file.c:3731-3735.
"`get(+Stream, -Code)`: read the next non-blank character code of `Stream`; -1 at its end (pl-file.c)."
function pl_get2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return get_nonblank(ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE
end

# PORT: pl-file.c get1 as pl_get1_va
# (PRED_IMPL("get", 1, get1, 0)) — pl-file.c:3723-3727.
"`get(-Code)`: read the next non-blank character code of the current input (pl-file.c)."
function pl_get1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return get_nonblank(ld, 0, PL__t0) ? FTRUE : FFALSE
end

# PORT: pl-file.c re_buffer
# Representation: `from` is the byte vector `src` read from the index `fromi` (upstream: `const char *`); `buffer`, `bufp` and
# `limitp` are indices into `s.mem`, `memmove` is `copyto!` on the one vector (it moves overlapping ranges as `memmove`).
# As upstream, the unread bytes are moved to the start of the buffer and then replaced: the limit is `bufp + len`.
"Refill the buffer of the input stream `s` with the `len` bytes of `src` from `fromi` (pl-file.c)."
function re_buffer(s::IOSTREAM, src::Vector{UInt8}, fromi::Int, len::Int)::Nothing
    if s.bufp < s.limitp
        size = s.limitp - s.bufp

        copyto!(s.mem, s.buffer, s.mem, s.bufp, size)
        s.bufp = s.buffer
        s.limitp = s.bufp + size
    else
        s.bufp = s.limitp = s.buffer
    end

    copyto!(s.mem, s.bufp, src, fromi, len)
    s.limitp = s.bufp + len
    return nothing
end

# PORT: pl-file.c skip_cr
"Whether a carriage return before a newline is to be skipped on the text stream `s`: DOS mode, which a detecting stream takes (pl-file.c)."
function skip_cr(s::IOSTREAM)::Bool
    if (s.flags & SIO_TEXT) != 0
        if s.newline == SIO_NL_DETECT
            s.newline = SIO_NL_DOS
            return true
        elseif s.newline == SIO_NL_DOS
            return true
        end
    end
    return false
end

# PORT: pl-file.c get_ucs2
# Representation: `us` is the byte vector read from the 1-based index `i` (upstream: `const char *`); `be` is a `Bool`.
"The UCS-2 code unit in the two bytes of `us` at `i`: big endian when `be`, else little endian (pl-file.c)."
function get_ucs2(us::Vector{UInt8}, i::Int, be::Bool)::Int
    if be
        return (Int(us[i]) << 8) + Int(us[i + 1])
    else
        return (Int(us[i + 1]) << 8) + Int(us[i])
    end
end

# PORT: pl-file.c Sgetcode_intr
# DIVERGES: `errno` is cleared before the read and taken right after it: Julia's runtime makes system calls of its own on the
# same thread, and an `EINTR` one of them left would repeat the read at the end of the file for ever.
"One character of `s`, its error state cleared; read again when a signal interrupted it (`signals`: once that is handled) (pl-file.c)."
function Sgetcode_intr(ld::PL_local_data, s::IOSTREAM, signals::Bool)::Int
    newline = s.newline
    Sys.iswindows() && (s.newline = SIO_NL_POSIX)   # avoid blocking \r
    while true
        Base.Libc.errno(0)
        c = Sgetcode(s)
        err = Base.Libc.errno()
        Sclearerr(s, ld)
        again =
            c == -1 && err == Base.Libc.EINTR && (!signals || PL_handle_signals(ld) >= 0)
        if !again
            Sys.iswindows() && (s.newline = newline)
            return c
        end
    end
end

# PORT: pl-file.c getSingleChar
# DIVERGES: the terminal modes are `PushTty`/`PopTty`'s (src/os/pl-os.jl: over Julia's terminal there is no descriptor, so only the stream's
# mode moves and the answer stays line-buffered).
"Read one character from `stream` without echo (pl-file.c): -1 at the end of the file or for ^D and ^Z."
function getSingleChar(ld::PL_local_data, stream::IOSTREAM, signals::Bool)::Int
    suspendTrace(ld, true)                          # suspendTrace(true)
    Slock(stream)
    Sflush(stream)
    gd = _query_gd(ld)
    buf = ttybuf()
    PushTty(gd, ld, stream, buf, TTY_RAW)           # just donot prompt

    if !truePrologFlag(ld, PLFLAG_TTY_CONTROL)
        c2 = Sgetcode_intr(ld, stream, signals)
        while c2 == Int(' ') || c2 == Int('\t')     # skip blanks
            c2 = Sgetcode_intr(ld, stream, signals)
        end
        c = c2
        while c2 != EOF && c2 != Int('\n')          # read upto newline
            c2 = Sgetcode_intr(ld, stream, signals)
        end
    else
        if stream.position !== nothing
            p = stream.position
            oldpos = IOPOS(p.byteno, p.charno, p.lineno, p.linepos, p.esc_state)   # IOPOS oldpos = *stream->position
            c = Sgetcode_intr(ld, stream, signals)
            p.byteno, p.charno, p.lineno, p.linepos, p.esc_state = oldpos.byteno,
            oldpos.charno, oldpos.lineno, oldpos.linepos,
            oldpos.esc_state
        else
            c = Sgetcode_intr(ld, stream, signals)
        end
    end

    (c == 4 || c == 26) && (c = -1)                 # should ask the terminal!

    PopTty(gd, ld, stream, buf, true)
    suspendTrace(ld, false)                         # suspendTrace(false)
    Sunlock(stream)
    return c
end

# PORT: pl-file.c get_single_char as pl_get_single_char1_va
# (PRED_IMPL("get_single_char", 1, get_single_char, 0)) — pl-file.c:3557-3580
"`get_single_char(-Code)`: one character from `user_input` without waiting for a newline; -1 at the end (pl-file.c)."
function pl_get_single_char1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s = getStream(Suser_input(ld))
    s === nothing && return symbol_no_stream(ld, mk_sym(T, :user_input)) ? FTRUE : FFALSE

    c = getSingleChar(ld, s, true)
    if c == EOF
        if PL_exception(ld, 0) != 0
            releaseStream(s)
            return FFALSE
        end
        PL_unify_integer(ld, PL__t0, -1)
        return streamStatus(ld, s) ? FTRUE : FFALSE
    end

    releaseStream(s)

    return PL_unify_integer(ld, PL__t0, c) ? FTRUE : FFALSE
end

# ── wait_for_input/3 (pl-file.c WAITING FOR INPUT) ──

# PORT: pl-file.c fdentry
"One entry of `wait_for_input/3`'s map: the descriptor and the term reference of the list element it came from (pl-file.c)."
struct fdentry
    fd::Int                             # SOCKET fd
    stream::term_t
end

# PORT: pl-file.c wait_for_input as pl_wait_for_input3_va
# (PRED_IMPL("wait_for_input", 3, wait_for_input, 0)) — pl-file.c:2752-2940, the `HAVE_POLL` branch
# On Windows `Swinsock(s)` names the descriptor and `WSAPoll` waits, as upstream; `WaitPollFd` and the `WAIT_*` numbers are this system's
# (src/os/windows/pl-stream-win.jl).
# (the `select()` branch is for a system with neither `poll` nor `WSAPoll`: none the kernel runs on; the map and `pollfd` arrays are Julia
# vectors; `poll(2)` is `S__poll` (src/os/pl-stream.jl), whose `S_SIGNALLED` is the EINTR and which also sees the bytes Julia took out of a
# descriptor.) As upstream, `goto out` after the poll returns `rc`, the number of descriptors that are ready or -1: with one ready the
# predicate succeeds although the list of the ready ones does not unify, with more its answer is no foreign return value.
"`wait_for_input(+ListOfStreams, -ReadyList, +TimeOut)`: the elements of the list that have input pending, waiting `TimeOut` seconds (pl-file.c)."
function pl_wait_for_input3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    head = PL_new_term_ref(ld)
    streams = PL_copy_term_ref(ld, A1)
    available = PL_copy_term_ref(ld, A2)
    ahead = PL_new_term_ref(ld)
    from_buffer = 0

    timeout = A3

    ltype, _ = PL_skip_list(ld, A1)
    if ltype == PL_LIST
        # ok
    elseif ltype == PL_PARTIAL_LIST
        PL_error(ld, ERR_INSTANTIATION)                         # PL_instantiation_error(A1)
        return FFALSE
    else
        PL_type_error(ld, "list", A1)
        return FFALSE
    end

    map = fdentry[]
    poll_map = WaitPollFd[]
    ios = Union{Nothing, Sjulia_io}[]

    while PL_get_list(ld, streams, head, streams)
        ifd = PL_get_integer(ld, head)
        io = nothing
        if ifd !== nothing
            fd = ifd
        else
            s = PL_get_stream(ld, head, SIO_INPUT)
            s === nothing && return FFALSE

            fd = @static Sys.iswindows() ? Swinsock(s) : Sfileno(s)
            if fd == WAIT_INVALID_SOCKET
                releaseStream(s)
                PL_domain_error(ld, "waitable_stream", head)
                return FFALSE
            end
            # check for input in buffer
            if Spending(s) > 0
                if !PL_unify_list(ld, available, ahead, available) ||
                    !PL_unify(ld, ahead, head)
                    releaseStream(s)
                    return FFALSE
                end
                from_buffer += 1
            end

            io = S__julia_io(s)
            releaseStream(s)                                    # dubious, but what else?
        end

        push!(map, fdentry(fd, PL_copy_term_ref(ld, head)))
        push!(poll_map, WaitPollFd(fd, WAIT_POLLIN, Cshort(0)))  # ADD_FD(nfds)
        push!(ios, io)
    end
    nfds = length(map)

    if from_buffer > 0
        return PL_unify_nil(ld, available) ? FTRUE : FFALSE
    end

    a = PL_get_atom(ld, timeout)
    if a !== nothing && _sym_is(a, :infinite)
        to = -1
    elseif PL_is_integer(ld, timeout)
        i = PL_get_integer(ld, timeout)
        if i !== nothing
            if i <= 0
                to = 0
            elseif Int64(i) * 1000 <= Int64(typemax(Int32))
                to = i * 1000
            else
                PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :timeout))
                return FFALSE
            end
        else
            PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :timeout))
            return FFALSE
        end
    else
        tm = PL_get_float_ex(ld, timeout)
        tm === nothing && return FFALSE
        if tm > 0.0
            if tm * 1000.0 <= Float64(typemax(Int32))
                to = trunc(Int, tm * 1000.0)
            else
                PL_domain_error(ld, "timeout", timeout)
                return FFALSE
            end
        else
            to = 0
        end
    end

    rc = S__poll(ld, ios, poll_map, to)
    errnum = rc == -1 ? Int(Base.Libc.errno()) : 0
    while rc == S_SIGNALLED                                     # rc == -1 && errno == EINTR
        PL_handle_signals(ld) < 0 && return reinterpret(foreign_t, -1)      # goto out: exception
        rc = S__poll(ld, ios, poll_map, to)
        errnum = rc == -1 ? Int(Base.Libc.errno()) : 0
    end

    if rc == -1
        PL_error(
            ld, "wait_for_input", 3, MSG_ERRNO, ERR_FILE_OPERATION, mk_sym(T, :poll),
            mk_sym(T, :stream), A1, errnum
        )
        return reinterpret(foreign_t, rc)                       # goto out
    elseif rc != 0                                              # something happened -> check fds
        for i in 1:nfds
            if (poll_map[i].revents & WAIT_EVENTS) != 0     # IS_SETFD(i)
                if !PL_unify_list(ld, available, ahead, available) ||
                    !PL_unify(ld, ahead, map[i].stream)
                    return reinterpret(foreign_t, rc)           # goto out
                end
            end
        end
    end                                                         # rc == 0: timeout

    return PL_unify_nil(ld, available) ? FTRUE : FFALSE
end

# ── $stream_property/2, $stream_properties/2, $streams_properties/2 (pl-file.c STREAM-PROPERTY) ──

# PORT: pl-file.c PL_encoding_to_atom
# (`nothing` is upstream's NULL_ATOM, for `ENC_UNKNOWN`)
"The atom naming the encoding `enc`, or `nothing` (pl-file.c)."
function PL_encoding_to_atom(::Type{T}, enc::IOENC)::Union{Nothing, T} where {T}
    for (n, e) in encoding_names
        e == enc && return mk_sym(T, n)
    end
    return nothing
end

# PORT: pl-prologflag.c unicode_atoms_to_atom
# (`nothing` is upstream's NULL_ATOM; lives here with its one caller, `stream_unicode_atoms_prop`)
"The atom naming the unicode_atoms mode `m` (pl-prologflag.c)."
function unicode_atoms_to_atom(::Type{T}, m::Sunicode_atoms_t)::Union{Nothing, T} where {T}
    m == S_UATOMS_ACCEPT && return mk_sym(T, :accept)
    m == S_UATOMS_NFC && return mk_sym(T, :nfc)
    m == S_UATOMS_ERROR && return mk_sym(T, :error)
    m == S_UATOMS_REJECT && return mk_sym(T, :reject)
    return nothing
end

# PORT: pl-file.c term_stream_handle
"The stream the term `t` names, as `flags` (`SH_*`) ask, or `nothing` with the error raised (pl-file.c)."
function term_stream_handle(
    ld::PL_local_data{T}, t::term_t, flags::Int
)::Union{Nothing, IOSTREAM} where {T}
    a = PL_get_atom(ld, t)
    if a === nothing
        not_a_stream(ld, t, flags)
        return nothing
    end
    return get_stream_handle(ld, a, flags)
end

# PORT: pl-file.c PL_get_stream_handle
# Representation: returns the stream, or `nothing` with the error raised, where upstream writes `*s` and returns a bool; the stream comes
# locked (the caller's `releaseStream` releases it).
"The stream the term `t` names (a blob or an alias, no pair), or `nothing` with the error raised (pl-file.c)."
PL_get_stream_handle(ld::PL_local_data, t::term_t)::Union{Nothing, IOSTREAM} =
    term_stream_handle(ld, t, SH_ERRORS | SH_ALIAS | SH_NOPAIR)

# ORIGINAL: pl-fli.c `PL_put_functor`, which the Julia FLI has not: a fresh variable, then `PL_unify_functor`.
"Put the compound `name/arity` of fresh arguments into the term reference `t` (pl-fli.c `PL_put_functor`)."
function _put_functor(
    ld::PL_local_data{T}, t::term_t, name::Symbol, arity::Int
)::Bool where {T}
    PL_put_variable(ld, t)
    return PL_unify_functor(ld, t, mk_sym(T, name), arity)
end

# ORIGINAL: unify the term `t` with the atom whose text is `name`.
function _unify_sym(ld::PL_local_data{T}, t::term_t, name::Symbol)::Bool where {T}
    return PL_unify_atom(ld, t, mk_sym(T, name))
end

# PORT: pl-file.c stream_file_name_propery
# Representation: the name is the database's `stream_filenames` (see `fileNameStream`).
"`file_name(Name)` of `s`, or of the first stream it filters (`downstream`) that has one (pl-file.c)."
function stream_file_name_propery(
    ld::PL_local_data{T}, s::IOSTREAM, prop::term_t
)::Bool where {T}
    us::Union{Nothing, IOSTREAM} = s
    while us !== nothing && us.magic == SIO_MAGIC
        if us.context != 0
            name = fileNameStream(_query_gd(ld), us)
            name === nothing || return PL_unify_atom(ld, prop, name)
        end
        us = us.downstream
    end
    return false
end

# PORT: pl-file.c stream_mode_property
"`mode(Mode)` of `s` (pl-file.c)."
function stream_mode_property(ld::PL_local_data, s::IOSTREAM, prop::term_t)::Bool
    if (s.flags & SIO_INPUT) != 0
        mode = :read
    elseif (s.flags & SIO_APPEND) != 0
        mode = :append
    elseif (s.flags & SIO_UPDATE) != 0
        mode = :update
    else
        mode = :write
    end
    return _unify_sym(ld, prop, mode)
end

# PORT: pl-file.c stream_input_prop
"`input` holds for an input stream (pl-file.c)."
stream_input_prop(ld::PL_local_data, s::IOSTREAM)::Bool = (s.flags & SIO_INPUT) != 0

# PORT: pl-file.c stream_output_prop
"`output` holds for an output stream (pl-file.c)."
stream_output_prop(ld::PL_local_data, s::IOSTREAM)::Bool = (s.flags & SIO_OUTPUT) != 0

# PORT: pl-file.c stream_alias_prop
# Incomplete upstream as well: should be non-deterministic if the stream has multiple aliases.
"`alias(Alias)` of `s`: with a bound atom, whether it is an alias; else the standard name or the first alias (pl-file.c)."
function stream_alias_prop(ld::PL_local_data{T}, s::IOSTREAM, prop::term_t)::Bool where {T}
    (s.magic != SIO_MAGIC || s.context == 0) && return false
    # Representation: the names are copied under L_FILE and read from the copy (upstream's `stream_property/2` holds L_FILE
    # around the whole call, pl-file.c:5318-5334)
    gd = _query_gd(ld)
    taken = PL_LOCK_unheld(gd, L_FILE)
    local names::Union{Nothing, Vector{T}}
    try
        live = get(gd.stream_alias_names, s.context, nothing)
        names = live === nothing ? nothing : copy(live)
    finally
        PL_UNLOCK_taken(gd, L_FILE, taken)
    end

    name = PL_get_atom(ld, prop)
    if name !== nothing
        if names !== nothing
            for a in names
                sym_key(a) == sym_key(name) && return true
            end
        end
        i = standardStreamIndexFromName(ld, name)
        return i >= 0 && i < 6 && s === ld.IO_streams[i + 1]
    end

    i = standardStreamIndexFromStream(ld, s)
    i >= 0 && i < 3 && return _unify_sym(ld, prop, standardStreams[i + 1])
    names !== nothing && !isempty(names) && return PL_unify_atom(ld, prop, names[1])

    return false
end

# PORT: pl-file.c stream_position_prop
"`position(Pos)` of `s`: `'\$stream_position'(Char, Line, LinePos, Byte)` (pl-file.c)."
function stream_position_prop(
    ld::PL_local_data{T}, s::IOSTREAM, prop::term_t
)::Bool where {T}
    if s.magic == SIO_MAGIC && s.position !== nothing
        pos = s.position::IOPOS
        a = PL_new_term_ref(ld)
        PL_unify_functor(ld, prop, mk_sym(T, Symbol("\$stream_position")), 4) ||
            return false
        rc = (
            _PL_get_arg(ld, 1, prop, a) && PL_unify_int64(ld, a, pos.charno) &&
            _PL_get_arg(ld, 2, prop, a) && PL_unify_int64(ld, a, pos.lineno) &&
            _PL_get_arg(ld, 3, prop, a) && PL_unify_int64(ld, a, pos.linepos) &&
            _PL_get_arg(ld, 4, prop, a) && PL_unify_int64(ld, a, pos.byteno)
        )
        PL_reset_term_refs(ld, a)
        return rc
    end
    return false
end

# PORT: pl-file.c stream_end_of_stream_prop
"`end_of_stream(E)` of an input stream: `not`, `at` or `past` (pl-file.c)."
function stream_end_of_stream_prop(ld::PL_local_data, s::IOSTREAM, prop::term_t)::Bool
    if s.magic == SIO_MAGIC && (s.flags & SIO_INPUT) != 0
        if (s.flags & SIO_FEOF2) != 0
            val = :past
        elseif (s.flags & SIO_FEOF) != 0
            val = :at
        else
            val = :not
        end
        return _unify_sym(ld, prop, val)
    end
    return false
end

# PORT: pl-file.c stream_error_prop
"`error(Bool)` of `s`: whether the stream is in error (pl-file.c)."
function stream_error_prop(ld::PL_local_data, s::IOSTREAM, prop::term_t)::Bool
    s.magic == SIO_MAGIC && return PL_unify_bool(ld, prop, Sferror(s) == 1)
    return false
end

# PORT: pl-file.c stream_eof_action_prop
"`eof_action(Action)` of `s` (pl-file.c)."
function stream_eof_action_prop(ld::PL_local_data, s::IOSTREAM, prop::term_t)::Bool
    if (s.flags & SIO_NOFEOF) != 0
        val = :reset
    elseif (s.flags & SIO_FEOF2ERR) != 0
        val = :error
    else
        val = :eof_code
    end
    return _unify_sym(ld, prop, val)
end

# PORT: pl-file.c stream_reposition_prop
"`reposition(Bool)` of `s`: whether it can be repositioned (pl-file.c)."
function stream_reposition_prop(ld::PL_local_data, s::IOSTREAM, prop::term_t)::Bool
    if s.magic == SIO_MAGIC && S_has_seek(s)        # s->functions->seek || s->functions->seek64
        r = Ref(Int64(0))
        S_control(s, SIO_GETREPOSITION, r) == 0 && return PL_unify_bool(ld, prop, r[] != 0)

        st = S__fstat(Sfileno(s))
        val = st !== nothing && isfile(st)          # S_ISREG(buf.st_mode)
    else
        val = false
    end
    return PL_unify_bool(ld, prop, val)
end

# PORT: pl-file.c stream_close_on_abort_prop
"`close_on_abort(Bool)` of `s` (pl-file.c)."
stream_close_on_abort_prop(ld::PL_local_data, s::IOSTREAM, prop::term_t)::Bool =
    PL_unify_bool_ex(ld, prop, (s.flags & SIO_NOCLOSE) == 0)

# PORT: pl-file.c stream_type_prop
"`type(Type)` of `s`: `text` or `binary` (pl-file.c)."
stream_type_prop(ld::PL_local_data, s::IOSTREAM, prop::term_t)::Bool =
    _unify_sym(ld, prop, (s.flags & SIO_TEXT) != 0 ? :text : :binary)

# ORIGINAL: `Sfileno(s)` under the name the callers of the time without a cached descriptor use (FILENO1).
"The file descriptor of `s`, or -1 (`Sfileno`, pl-stream.c)."
_std_fileno(::PL_local_data, s::IOSTREAM)::Int = Sfileno(s)

# PORT: pl-file.c stream_file_no_prop
"`file_no(Fd)` of `s`: its file descriptor, no answer for a stream without one (pl-file.c)."
function stream_file_no_prop(ld::PL_local_data, s::IOSTREAM, prop::term_t)::Bool
    fd = Sfileno(s)
    fd >= 0 && return PL_unify_integer(ld, prop, fd)
    return false
end

# PORT: pl-file.c stream_tty_prop
"`tty(true)` when `s` is a terminal (pl-file.c)."
function stream_tty_prop(ld::PL_local_data, s::IOSTREAM, prop::term_t)::Bool
    (s.flags & SIO_ISATTY) != 0 && return PL_unify_bool_ex(ld, prop, true)
    return false
end

# PORT: pl-file.c stream_bom_prop
"`bom(true)` when a byte order mark was detected or written (pl-file.c)."
function stream_bom_prop(ld::PL_local_data, s::IOSTREAM, prop::term_t)::Bool
    (s.flags & SIO_BOM) != 0 && return PL_unify_bool_ex(ld, prop, true)
    return false
end

# PORT: pl-file.c stream_newline_prop
"`newline(Mode)` of `s`: `posix` or `dos` (pl-file.c)."
function stream_newline_prop(ld::PL_local_data, s::IOSTREAM, prop::term_t)::Bool
    (s.newline == SIO_NL_POSIX || s.newline == SIO_NL_DETECT) &&
        return _unify_sym(ld, prop, :posix)
    s.newline == SIO_NL_DOS && return _unify_sym(ld, prop, :dos)
    return false
end

# PORT: pl-file.c stream_encoding_prop
"`encoding(Enc)` of `s` (pl-file.c)."
function stream_encoding_prop(
    ld::PL_local_data{T}, s::IOSTREAM, prop::term_t
)::Bool where {T}
    ename = PL_encoding_to_atom(T, s.encoding)
    ename === nothing || return PL_unify_atom(ld, prop, ename)
    return false
end

# PORT: pl-file.c stream_unicode_atoms_prop
"`unicode_atoms(Mode)` of `s` (pl-file.c)."
function stream_unicode_atoms_prop(
    ld::PL_local_data{T}, s::IOSTREAM, prop::term_t
)::Bool where {T}
    a = unicode_atoms_to_atom(T, s.unicode_atoms)
    a === nothing || return PL_unify_atom(ld, prop, a)
    return false
end

# PORT: pl-file.c stream_encoding_errors_prop
# SYNC: 10.1.21
"`encoding_errors(Mode)` of the input stream `s`: `error` or `warning` (pl-file.c)."
function stream_encoding_errors_prop(
    ld::PL_local_data, s::IOSTREAM, prop::term_t
)::Bool
    (s.flags & SIO_INPUT) == 0 && return false

    return _unify_sym(ld, prop, s.encoding_errors ? :error : :warning)
end

# PORT: pl-file.c stream_locale_prop
# Representation: `s.locale` holds the object's number (`PL_locale.serial`, src/os/pl-stream.jl), where upstream's
# `s->locale` is the object; a stream whose locale has none (0) has no property.
"`locale(Locale)` of `s`: its alias, else its blob (pl-file.c)."
function stream_locale_prop(ld::PL_local_data{T}, s::IOSTREAM, prop::term_t)::Bool where {T}
    l = s.locale
    (l === nothing || l.serial == 0) && return false
    gd = _query_gd(ld)
    ref = gd.locale.refs[l.serial]
    return ref !== nothing && unifyLocale(gd, ld, prop, ref, true)
end

# PORT: pl-file.c stream_reperror_prop
"`representation_errors(Mode)` of `s`: `xml`, `prolog`, `unicode` or `error` (pl-file.c)."
function stream_reperror_prop(ld::PL_local_data, s::IOSTREAM, prop::term_t)::Bool
    if (s.flags & SIO_REPXML) != 0
        a = :xml
    elseif (s.flags & SIO_REPPL) != 0
        a = :prolog
    elseif (s.flags & SIO_REPPLU) != 0
        a = :unicode
    else
        a = :error
    end
    return _unify_sym(ld, prop, a)
end

# PORT: pl-file.c stream_writeerror_prop
"`write_errors(Mode)` of `s`: `ignore` or `error` (pl-file.c)."
stream_writeerror_prop(ld::PL_local_data, s::IOSTREAM, prop::term_t)::Bool =
    _unify_sym(ld, prop, (s.flags & SIO_NOERROR) != 0 ? :ignore : :error)

# PORT: pl-file.c stream_buffer_prop
"`buffer(Mode)` of `s`: `full`, `line` or `false` (pl-file.c)."
function stream_buffer_prop(ld::PL_local_data, s::IOSTREAM, prop::term_t)::Bool
    if (s.flags & SIO_FBUF) != 0
        b = :full
    elseif (s.flags & SIO_LBUF) != 0
        b = :line
    else                                            # if ( s->flags & SIO_NBUF )
        b = Symbol("false")
    end
    return _unify_sym(ld, prop, b)
end

# PORT: pl-file.c stream_buffer_size_prop
"`buffer_size(Size)` of a buffered stream (pl-file.c)."
function stream_buffer_size_prop(ld::PL_local_data, s::IOSTREAM, prop::term_t)::Bool
    (s.flags & SIO_NBUF) != 0 && return false
    size = s.bufsize == 0 ? SIO_BUFSIZE : s.bufsize
    return PL_unify_integer(ld, prop, size)
end

# PORT: pl-file.c stream_timeout_prop
"`timeout(Time)` of `s`: the seconds as a float, or `infinite` (pl-file.c)."
function stream_timeout_prop(ld::PL_local_data, s::IOSTREAM, prop::term_t)::Bool
    s.timeout == -1 && return _unify_sym(ld, prop, :infinite)
    return PL_unify_float(ld, prop, Float64(s.timeout) / 1000.0)
end

# PORT: pl-file.c stream_nlink_prop
"`nlink(Count)` of `s`: the number of names its file has (pl-file.c)."
function stream_nlink_prop(ld::PL_local_data, s::IOSTREAM, prop::term_t)::Bool
    st = S__fstat(Sfileno(s))
    st === nothing && return false
    return PL_unify_integer(ld, prop, Int64(st.nlink))
end

# PORT: pl-file.c stream_close_on_exec_prop
"`close_on_exec(Bool)` of `s` (pl-file.c)."
function stream_close_on_exec_prop(ld::PL_local_data, s::IOSTREAM, prop::term_t)::Bool
    fd = Sfileno(s)
    fd < 0 && return false
    @static if Sys.iswindows()
        cloexec = win_get_cloexec(fd)
        return cloexec !== nothing && PL_unify_bool_ex(ld, prop, cloexec)
    end
    fd_flags = _c_fcntl(fd, F_GETFD, 0)
    fd_flags == -1 && return false
    return PL_unify_bool_ex(ld, prop, (fd_flags & FD_CLOEXEC) != 0)
end

# PORT: pl-file.c sprop
# Representation: upstream's `functor` is the name and arity; its `function`/`function0` pointers are not held (a
# field of an abstract function type is no concrete field): `_call_stream_property` picks the function by the
# name, in the order of `sprop_list`.
"A stream property: its name and arity (pl-file.c `sprop`)."
struct sprop
    name::Symbol
    arity::Int
end

# PORT: pl-file.c sprop_list
"The stream properties, in upstream's order (pl-file.c)."
const sprop_list = (
    sprop(:file_name, 1),
    sprop(:mode, 1),
    sprop(:input, 0),
    sprop(:output, 0),
    sprop(:alias, 1),
    sprop(:position, 1),
    sprop(:end_of_stream, 1),
    sprop(:error, 1),
    sprop(:eof_action, 1),
    sprop(:reposition, 1),
    sprop(:type, 1),
    sprop(:file_no, 1),
    sprop(:buffer, 1),
    sprop(:buffer_size, 1),
    sprop(:close_on_abort, 1),
    sprop(:tty, 1),
    sprop(:encoding, 1),
    sprop(:unicode_atoms, 1),
    sprop(:encoding_errors, 1),
    sprop(:locale, 1),
    sprop(:bom, 1),
    sprop(:newline, 1),
    sprop(:representation_errors, 1),
    sprop(:write_errors, 1),
    sprop(:timeout, 1),
    sprop(:nlink, 1),
    sprop(:close_on_exec, 1)
)

# PORT: pl-file.c get_stream_property_def
"The property definition of the functor of term `t`, or `nothing` (pl-file.c)."
function get_stream_property_def(ld::PL_local_data, t::term_t)::Union{Nothing, sprop}
    f = PL_get_functor(ld, t)
    f === nothing && return nothing
    name, arity = f
    (kind(name) === SYM && !is_reserved_symbol(name) && !is_blob(name)) || return nothing
    nm = _sym_of_text(sym_text(name))
    for p in sprop_list
        p.name === nm && p.arity == arity && return p
    end
    return nothing
end

# ORIGINAL: upstream's `switch(arityFunctor(p->functor))` that calls the property's function: the arity-0
# function on `s`, the arity-1 function on `s` and `a1`, the argument of the property term.
function _call_stream_property(
    ld::PL_local_data, s::IOSTREAM, p::sprop, a1::term_t
)::Bool
    n = p.name
    n === :file_name && return stream_file_name_propery(ld, s, a1)::Bool
    n === :mode && return stream_mode_property(ld, s, a1)::Bool
    n === :input && return stream_input_prop(ld, s)::Bool
    n === :output && return stream_output_prop(ld, s)::Bool
    n === :alias && return stream_alias_prop(ld, s, a1)::Bool
    n === :position && return stream_position_prop(ld, s, a1)::Bool
    n === :end_of_stream && return stream_end_of_stream_prop(ld, s, a1)::Bool
    n === :error && return stream_error_prop(ld, s, a1)::Bool
    n === :eof_action && return stream_eof_action_prop(ld, s, a1)::Bool
    n === :reposition && return stream_reposition_prop(ld, s, a1)::Bool
    n === :type && return stream_type_prop(ld, s, a1)::Bool
    n === :file_no && return stream_file_no_prop(ld, s, a1)::Bool
    n === :buffer && return stream_buffer_prop(ld, s, a1)::Bool
    n === :buffer_size && return stream_buffer_size_prop(ld, s, a1)::Bool
    n === :close_on_abort && return stream_close_on_abort_prop(ld, s, a1)::Bool
    n === :tty && return stream_tty_prop(ld, s, a1)::Bool
    n === :encoding && return stream_encoding_prop(ld, s, a1)::Bool
    n === :unicode_atoms && return stream_unicode_atoms_prop(ld, s, a1)::Bool
    n === :encoding_errors && return stream_encoding_errors_prop(ld, s, a1)::Bool
    n === :locale && return stream_locale_prop(ld, s, a1)::Bool
    n === :bom && return stream_bom_prop(ld, s, a1)::Bool
    n === :newline && return stream_newline_prop(ld, s, a1)::Bool
    n === :representation_errors && return stream_reperror_prop(ld, s, a1)::Bool
    n === :write_errors && return stream_writeerror_prop(ld, s, a1)::Bool
    n === :timeout && return stream_timeout_prop(ld, s, a1)::Bool
    n === :nlink && return stream_nlink_prop(ld, s, a1)::Bool
    n === :close_on_exec && return stream_close_on_exec_prop(ld, s, a1)::Bool
    return false
end

# PORT: pl-file.c $stream_property as pl_dstream_property2_va
# (PRED_IMPL("\$stream_property", 2, dstream_property, 0)) — pl-file.c:5265-5300
# DIVERGES: L_FILE is not held around the call: `stream_alias_prop` and `fileNameStream` take it for the tables they read, and a stream
# another thread closes meanwhile stays an object (Julia's GC).
"`'\$stream_property'(+Stream, +Property)`: the property of the stream, the property's argument unified (pl-file.c)."
function pl_dstream_property2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    p = get_stream_property_def(ld, A2)
    p === nothing && return FFALSE
    s = term_stream_handle(ld, A1, SH_ERRORS | SH_UNLOCKED)
    s === nothing && return FFALSE
    a1 = PL_new_term_ref(ld)
    p.arity == 0 || _PL_get_arg(ld, 1, A2, a1)
    return _call_stream_property(ld, s, p, a1) ? FTRUE : FFALSE
end

# PORT: pl-file.c unify_stream_property_list
"Unify `plist` with the list of the properties `s` has (pl-file.c)."
function unify_stream_property_list(
    ld::PL_local_data{T}, s::IOSTREAM, plist::term_t
)::Bool where {T}
    tail = PL_copy_term_ref(ld, plist)
    head = PL_new_term_ref(ld)
    prop = PL_new_term_ref(ld)
    rc = true

    for p in sprop_list
        rc = _put_functor(ld, prop, p.name, p.arity)
        rc || break

        a1 = PL_new_term_ref(ld)
        p.arity == 0 || _PL_get_arg(ld, 1, prop, a1)
        rc = _call_stream_property(ld, s, p, a1)
        if rc
            rc = PL_unify_list(ld, tail, head, tail) && PL_unify(ld, head, prop)
            rc || break
        else
            PL_exception(ld, 0) != 0 && break
            rc = true
        end
    end

    rc = rc && PL_unify_nil(ld, tail)
    PL_reset_term_refs(ld, tail)

    return rc
end

# PORT: pl-file.c $stream_properties as pl_dstream_properties2_va
# (PRED_IMPL("\$stream_properties", 2, dstream_properties, 0)) — pl-file.c:5344-5356
# DIVERGES: L_FILE is not held around the call, as in `$stream_property`.
"`'\$stream_properties'(+Stream, -PropertyList)` (pl-file.c)."
function pl_dstream_properties2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    s = term_stream_handle(ld, A1, SH_ERRORS | SH_UNLOCKED)
    s === nothing && return FFALSE
    return unify_stream_property_list(ld, s, A2) ? FTRUE : FFALSE
end

# PORT: pl-file.c unify_stream_property
"Put the property `p` of `s` into the term reference `t` (pl-file.c)."
function unify_stream_property(
    ld::PL_local_data, s::IOSTREAM, p::sprop, t::term_t
)::Bool
    _put_functor(ld, t, p.name, p.arity) || return false
    a1 = PL_new_term_ref(ld)
    p.arity == 0 || _PL_get_arg(ld, 1, t, a1)
    rc = _call_stream_property(ld, s, p, a1)
    PL_reset_term_refs(ld, a1)
    return rc
end

# PORT: pl-file.c $streams_properties as pl_dstreams_properties2_va
# (PRED_IMPL("\$streams_properties", 2, dstreams_properties, 0)) — pl-file.c:5387-5455
# DIVERGES: `newTableEnumPP(streamContext)` is the live entries of `PL_global_data.stream_table`, in the order the
# streams got their context (upstream: hash-table order; pinned in test/core_lang/test_s13ruled2_wb.jl); the table is copied first, the enumeration then sees no
# stream made or freed meanwhile; L_FILE is not held, as in `$stream_property`; `can_unify` is `can_unify_cells` on the argument locations.
"`'\$streams_properties'(?Property, -Pairs)`: `Stream-Property` of each stream having it, or `Stream-PropertyList` for an unbound Property (pl-file.c)."
function pl_dstreams_properties2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    rc = false
    tail = PL_copy_term_ref(ld, A2)
    head = PL_new_term_ref(ld)
    streams = IOSTREAM[s for s in _query_gd(ld).stream_table if s !== nothing]

    p = get_stream_property_def(ld, A1)
    if p !== nothing
        st = PL_new_term_ref(ld)
        pt = PL_new_term_ref(ld)
        ex = PL_new_term_ref(ld)

        for s in streams
            Sacquire(s)
            rc =
                s.magic == SIO_MAGIC && s.context != 0 &&
                unify_stream_property(ld, s, p, pt)
            Srelease(s, ld) && (rc = false)
            rc = (
                rc &&
                can_unify_cells(ld, -(A1 + 1), -(pt + 1), ex) &&
                PL_unify_list(ld, tail, head, tail) &&
                PL_unify_functor(ld, head, mk_sym(T, :-), 2) &&
                _PL_get_arg(ld, 1, head, st) &&
                unify_stream_ref(ld, st, s) &&
                PL_unify_arg(ld, 2, head, pt)
            )
            if !rc && (!PL_is_variable(ld, ex) || PL_exception(ld, 0) != 0)
                break
            end
        end
        if !PL_is_variable(ld, ex)
            rc = PL_raise_exception(ld, ex)
        else
            rc = PL_exception(ld, 0) == 0 && PL_unify_nil(ld, tail)
        end
    elseif PL_is_variable(ld, A1)
        st = PL_new_term_ref(ld)
        pl = PL_new_term_ref(ld)

        rc = true
        for s in streams
            rc = (
                s.context != 0 &&
                PL_unify_list(ld, tail, head, tail) &&
                PL_unify_functor(ld, head, mk_sym(T, :-), 2) &&
                _PL_get_arg(ld, 1, head, st) &&
                unify_stream_ref(ld, st, s) &&
                _PL_get_arg(ld, 2, head, pl) &&
                unify_stream_property_list(ld, s, pl)
            )
            rc || break
        end
        rc = PL_exception(ld, 0) == 0 && PL_unify_nil(ld, tail)
    end

    return rc ? FTRUE : FFALSE
end

# ── set_stream/2 (pl-file.c STREAM ATTRIBUTES) ───────────────────────────────────────────────────

# ORIGINAL: pl-error.c `PL_permission_error(operation, type, culprit)`, which the Julia error module has not.
"Raise `permission_error(Operation, Type, Culprit)`; false (pl-error.c `PL_permission_error`)."
function _PL_permission_error(
    ld::PL_local_data{T}, operation::Symbol, type::Symbol, culprit::term_t
)::Bool where {T}
    return PL_error(
        ld, "", 0, "", ERR_PERMISSION, mk_sym(T, operation), mk_sym(T, type), culprit
    )
end

# PORT: pl-file.c setCloseOnExec
"Set the close-on-exec flag of `s` to `val`; `stream` is the user's term, the culprit of the error (pl-file.c)."
function setCloseOnExec(
    ld::PL_local_data, s::IOSTREAM, stream::term_t, val::Bool
)::Bool
    fd = Sfileno(s)
    fd < 0 && return _PL_permission_error(ld, :close_on_exec, :stream, stream)

    @static if Sys.iswindows()
        win_set_cloexec(fd, val) && return true
        err = Int(Base.Libc.errno())
        return PL_error(ld, "", 0, MSG_ERRNO, ERR_SYSCALL, "SetHandleInformation", err)
    end
    fd_flags = _c_fcntl(fd, F_GETFD, 0)
    fd_flags == -1 &&
        return PL_error(ld, "", 0, MSG_ERRNO, ERR_SYSCALL, "fcntl", Int(Base.Libc.errno()))
    fd_flags = val ? fd_flags | FD_CLOEXEC : fd_flags & ~FD_CLOEXEC
    _c_fcntl(fd, F_SETFD, fd_flags) == -1 &&
        return PL_error(ld, "", 0, MSG_ERRNO, ERR_SYSCALL, "fcntl", Int(Base.Libc.errno()))

    return true
end

# PORT: pl-file.c set_stream
# DIVERGES: `locale(L)`: the stream takes a snapshot of the locale (see `PL_locale`), so `Ssetlocale` cannot fail; as upstream, the
# reference `getLocaleEx` acquired is not released.
"Set the attribute `aname` of the stream `s` to the term `a`; `stream` is the user's term (pl-file.c)."
function set_stream(
    ld::PL_local_data{T}, s::IOSTREAM, stream::term_t, aname::Symbol, a::term_t
)::Bool where {T}
    gd = _query_gd(ld)
    if aname === :alias                             # alias(name)
        alias = PL_get_atom_ex(ld, a)
        alias === nothing && return false

        i = standardStreamIndexFromName(ld, alias)
        if i >= 0
            setStandardStream(ld, i, s)
            i == 0 && (ld.prompt_next = true)       # changed Sinput: prompt! (pl-file.c:2224-2225)
            return true
        end

        closed = false
        PL_LOCK(gd, L_FILE)                         # pl-file.c:2271-2273
        try
            closed = stream_is_closed(s)            # SYNC 11.0.4: 964abee0d
            if !closed
                getStreamContext(ld, s)             # the engine that registers the stream (S13AY)
                aliasStream(ld, gd, s, alias)
            end
        finally
            PL_UNLOCK(gd, L_FILE)
        end
        closed && return no_stream(ld, stream, :stream)
        return true
    elseif aname === :buffer                        # buffer(Buffering)
        b = PL_get_atom_ex(ld, a)
        b === nothing && return false
        return set_buffering(ld, s, b)
    elseif aname === :buffer_size
        size = PL_get_integer_ex(ld, a)
        size === nothing && return false
        size < 1 && return PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_one), a)
        Ssetbuffer(s, nothing, size)
        return true
    elseif aname === :eof_action                    # eof_action(Action)
        action = PL_get_atom_ex(ld, a)
        action === nothing && return false
        return set_eof_action(ld, s, action)
    elseif aname === :type                          # type(Type)
        type = PL_get_atom_ex(ld, a)
        type === nothing && return false
        if _sym_is(type, :text)
            if (s.flags & SIO_TEXT) == 0 && Ssetenc(s, ld.encoding) != 0    # LD->encoding
                return _PL_permission_error(ld, :encoding, :stream, stream)
            end
            s.flags |= SIO_TEXT
        elseif _sym_is(type, :binary)
            if (s.flags & SIO_TEXT) != 0 && Ssetenc(s, ENC_OCTET) != 0
                return _PL_permission_error(ld, :encoding, :stream, stream)
            end
            s.flags &= ~SIO_TEXT
        else
            return PL_error(ld, "set_stream", 2, "", ERR_DOMAIN, mk_sym(T, :type), a)
        end
        return true
    elseif aname === :close_on_abort                # close_on_abort(Bool)
        close = PL_get_stdbool_ex(ld, a)
        close === nothing && return false
        if close
            s.flags &= ~SIO_NOCLOSE
        else
            s.flags |= SIO_NOCLOSE
        end
        return true
    elseif aname === :record_position
        rec = PL_get_stdbool_ex(ld, a)
        rec === nothing && return false
        if rec
            pb = s.posbuf                           # memset(&s->posbuf, 0, …); lineno = 1
            pb.byteno, pb.charno, pb.lineno, pb.linepos, pb.esc_state = 0, 0, 1, 0, 0
            s.position = pb
        else
            s.position = nothing
        end
        return true
    elseif aname === :line_position
        lpos = PL_get_integer_ex(ld, a)
        lpos === nothing && return false
        pos = s.position
        if pos !== nothing
            pos.linepos = lpos
            Sresetesc(pos)
        else
            return _PL_permission_error(ld, :line_position, :stream, stream)
        end
        return true
    elseif aname === :file_name                     # file_name(Atom)
        fn = PL_get_text_as_atom(ld, a, CVT_ATOM | CVT_STRING | CVT_EXCEPTION)
        fn === nothing && return false
        setFileNameStream(ld, gd, s, fn)
        return true
    elseif aname === :timeout
        v = PL_get_atom(ld, a)
        tmo = -1
        if !(v !== nothing && _sym_is(v, :infinite))
            f = PL_get_float_ex(ld, a)
            f === nothing && return false
            ms = f * 1000.0
            # `(int)(f*1000.0)`: a value no int holds (or a NaN) converts to INT_MIN on the upstream build, so 0
            tmo = -2147483649.0 < ms < 2147483648.0 ? trunc(Int, ms) : 0
            tmo < 0 && (tmo = 0)
        end
        Sset_timeout(s, tmo) == 0 && return true
        return _PL_permission_error(ld, :timeout, :stream, stream)
    elseif aname === :tty                           # tty(bool)
        val = PL_get_stdbool_ex(ld, a)
        val === nothing && return false
        if val
            s.flags |= SIO_ISATTY
        else
            s.flags &= ~SIO_ISATTY
        end
        return true
    elseif aname === :encoding                      # encoding(atom)
        val = PL_get_atom_ex(ld, a)
        val === nothing && return false
        if _sym_is(val, :bom)
            s2 = getStream(s)
            if s2 !== nothing
                if ScheckBOM(s2) == 0
                    releaseStream(s2)
                    return (s2.flags & SIO_BOM) != 0
                end
                return streamStatus(ld, s2)
            end
            return streamStatus(ld, s)
        end
        enc = PL_atom_to_encoding(val)
        if enc == ENC_UNKNOWN
            bad_encoding(ld, "", val)
            return false
        end

        Ssetenc(s, enc) == 0 && return true

        return _PL_permission_error(ld, :encoding, :stream, stream)
    elseif aname === :unicode_atoms
        val = PL_get_atom_ex(ld, a)
        val === nothing && return false
        mode = atom_to_unicode_atoms_ex(ld, val, true)
        mode === nothing && return false
        s.unicode_atoms = mode
        return true
    elseif aname === :locale                        # locale(Locale)
        val = getLocaleEx(gd, ld, a)
        val === nothing && return false
        free_stream_locale(ld, Ssetlocale(s, _locale_snapshot(gd, val)))    # == 0 always: the permission_error branch is not reached
        return true
    elseif aname === :encoding_errors
        val = PL_get_atom_ex(ld, a)
        val === nothing && return false
        atom_to_encoding_errors_ex(ld, val, s) || return false

        return true
    elseif aname === :representation_errors
        val = PL_get_atom_ex(ld, a)
        val === nothing && return false

        s.flags &= ~(SIO_REPXML | SIO_REPPL | SIO_REPPLU)

        if _sym_is(val, :error)
        elseif _sym_is(val, :xml)
            s.flags |= SIO_REPXML
        elseif _sym_is(val, :prolog)
            s.flags |= SIO_REPPL
        elseif _sym_is(val, :unicode)
            s.flags |= SIO_REPPLU
        else
            return PL_error(ld, ERR_DOMAIN, mk_sym(T, :representation_errors), a)
        end
        return true
    elseif aname === :write_errors
        val = PL_get_atom_ex(ld, a)
        val === nothing && return false

        if _sym_is(val, :error)
            s.flags &= ~SIO_NOERROR
        elseif _sym_is(val, :ignore)
            s.flags |= SIO_NOERROR
        else
            return PL_domain_error(ld, "write_errors", a)
        end
        return true
    elseif aname === :newline
        val = PL_get_atom_ex(ld, a)
        val === nothing && return false

        mode = atom_to_newline_mode(ld, val, s.flags)
        mode === nothing && return false
        s.newline = mode & 0x3
        return true
    elseif aname === :close_on_exec                 # close_on_exec(bool)
        val = PL_get_stdbool_ex(ld, a)
        val === nothing && return false

        return setCloseOnExec(ld, s, stream, val)
    end
    return false                                    # assert(0)
end

# PORT: pl-file.c SS_READ
"`set_stream/2` attribute applies to the input side of a stream (pl-file.c)."
const SS_READ = 0x01
# PORT: pl-file.c SS_WRITE
"`set_stream/2` attribute applies to the output side of a stream (pl-file.c)."
const SS_WRITE = 0x02
# PORT: pl-file.c SS_BOTH
"`set_stream/2` attribute applies to both sides of a stream (pl-file.c)."
const SS_BOTH = SS_READ | SS_WRITE
# PORT: pl-file.c SS_NOPAIR
"`set_stream/2` attribute is not allowed on a stream pair (pl-file.c)."
const SS_NOPAIR = 0x04
# PORT: pl-file.c SS_EITHER
"`set_stream/2` attribute applies to either side of a stream (pl-file.c)."
const SS_EITHER = SS_BOTH | SS_NOPAIR
# PORT: pl-file.c SS_NOLOCK
"`set_stream/2` attribute is set without locking the stream (pl-file.c)."
const SS_NOLOCK = 0x08

# PORT: pl-file.c ss_info
# (a tuple of attribute name and flags)
"The attributes `set_stream/2` knows, with their `SS_*` flags (pl-file.c)."
const ss_info = (
    (:alias, SS_EITHER | SS_NOLOCK),
    (:buffer, SS_BOTH),
    (:buffer_size, SS_BOTH),
    (:eof_action, SS_READ),
    (:type, SS_BOTH),
    (:close_on_abort, SS_BOTH),
    (:record_position, SS_BOTH),
    (:line_position, SS_EITHER),
    (:file_name, SS_BOTH),
    (:timeout, SS_BOTH),
    (:tty, SS_BOTH),
    (:encoding, SS_BOTH),
    (:unicode_atoms, SS_READ),
    (:encoding_errors, SS_READ),
    (:locale, SS_BOTH),
    (:representation_errors, SS_WRITE),
    (:write_errors, SS_WRITE),
    (:newline, SS_BOTH),
    (:close_on_exec, SS_BOTH)
)

# PORT: pl-file.c prop_get_stream
# Representation: `s` is the stream of the table's entry `serial` (`nothing`: closed).
"The stream `s` if it is open, else `nothing` after raising `existence_error(stream, Blob)` (pl-file.c)."
function prop_get_stream(
    ld::PL_local_data{T}, blob::T, s::Union{Nothing, IOSTREAM}, lock::Bool
)::Union{Nothing, IOSTREAM} where {T}
    if lock
        s2 = getStream(s)
        s2 === nothing && symbol_no_stream(ld, blob)
        return s2
    end
    (s !== nothing && s.magic == SIO_MAGIC) && return s
    symbol_no_stream(ld, blob)
    return nothing
end

# PORT: pl-file.c set_stream as pl_set_stream2_va
# (PRED_IMPL("set_stream", 2, set_stream, 0)) — pl-file.c:2520-2594
# Representation: `PL_get_stream_handle` is `term_stream_handle(SH_ERRORS|SH_ALIAS)` (reached for no blob: a pair is split
# above, by the attribute's `SS_NOPAIR`, so `SH_NOPAIR` is moot).
"`set_stream(+Stream, +Attribute)`: set the attribute of the stream (pl-file.c)."
function pl_set_stream2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    aval = PL_new_term_ref(ld)

    stream = A1
    attr = A2

    na = PL_get_name_arity(ld, attr)
    local flags::Int
    local aname::Symbol
    if na !== nothing && na[2] == 1
        nm = na[1]
        (kind(nm) === SYM && !is_reserved_symbol(nm) && !is_blob(nm)) ||
            return PL_domain_error(ld, "stream_attribute", attr) ? FTRUE : FFALSE
        name = _sym_of_text(sym_text(nm))
        i = findfirst(info -> info[1] === name, ss_info)
        i === nothing &&
            return PL_domain_error(ld, "stream_attribute", attr) ? FTRUE : FFALSE
        aname, flags = ss_info[i]
    else
        return PL_type_error(ld, "stream_attribute", attr) ? FTRUE : FFALSE
    end

    _PL_get_arg(ld, 1, attr, aval)

    sblob = PL_get_atom(ld, stream)
    sblob === nothing && return not_a_stream(ld, stream, SH_ALIAS) ? FTRUE : FFALSE

    gd = _query_gd(ld)
    ref = _stream_ref_of(ld, sblob)
    if ref !== nothing                              # got a stream handle
        if ref.read != 0 && ref.write != 0 && (flags & SS_NOPAIR) != 0    # stream pair
            return symbol_stream_pair_not_allowed(ld, sblob) ? FTRUE : FFALSE
        end

        rc = true
        lock = (flags & SS_NOLOCK) == 0
        if ref.read != 0 && (flags & SS_READ) != 0
            s = prop_get_stream(ld, sblob, _stream_of(gd, ref.read), lock)
            s === nothing && return FFALSE
            rc = set_stream(ld, s, stream, aname, aval)
            lock && releaseStream(s)
        end
        if rc && ref.write != 0 && (flags & SS_WRITE) != 0
            s = prop_get_stream(ld, sblob, _stream_of(gd, ref.write), lock)
            s === nothing && return FFALSE
            rc = set_stream(ld, s, stream, aname, aval)
            lock && releaseStream(s)
        end
    else
        s = PL_get_stream_handle(ld, stream)
        rc = false
        if s !== nothing
            rc = set_stream(ld, s, stream, aname, aval)
            releaseStream(s)
        end
    end

    return rc ? FTRUE : FFALSE
end

# PORT: pl-file.c symbol_stream_pair_not_allowed
"Raise `type_error(stream, Symbol)`, 'operation is ambiguous on a stream pair' (pl-file.c); false."
function symbol_stream_pair_not_allowed(ld::PL_local_data{T}, symbol::T)::Bool where {T}
    t = PL_new_term_ref(ld)
    setSlotValue!(ld, t + 1, symbol)                        # PL_put_atom(t, symbol)
    return PL_error(
        ld, "", 0, "operation is ambiguous on a stream pair", ERR_TYPE, mk_sym(T, :stream),
        t
    )
end

# PORT: pl-file.c set_prolog_IO as pl_set_prolog_IO3_va
# (PRED_IMPL("set_prolog_IO", 3, set_prolog_IO, 0)) — pl-file.c:6125-6167
# Representation: `LD->IO.streams[0]` is `Suser_input`; the wrap is `wrapIO(gd, ld, in, true)` (`Sread_user`, see there).
"`set_prolog_IO(+In, +Out, +Error)`: make the three streams the user streams, `In` read with a prompt (pl-file.c)."
function pl_set_prolog_IO3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    io = getIOStreams(ld, PL__t0, PL__t0 + 1, PL__t0 + 2)
    io === nothing && return FFALSE
    in, out, error = io
    gd = _query_gd(ld)

    try
        wrapin = Suser_input(ld) !== in

        PL_LOCK(gd, L_FILE)
        try
            setStandardStream(ld, SNO_USER_OUTPUT, out)
            setStandardStream(ld, SNO_USER_ERROR, error)
            setStandardStream(ld, SNO_CURRENT_OUTPUT, out)

            if wrapin
                setStandardStream(ld, SNO_CURRENT_INPUT, in)
                setStandardStream(ld, SNO_USER_INPUT, in)
                wrapIO(gd, ld, in, true)
                ld.prompt_next = true
            end

            posbuf = (Suser_input(ld)::IOSTREAM).posbuf
            for i in SNO_USER_INPUT:SNO_USER_ERROR
                st = ld.IO_streams[i + 1]::IOSTREAM
                st.position = posbuf
                st.flags |= SIO_RECORDPOS
            end
        finally
            PL_UNLOCK(gd, L_FILE)
        end

        return FTRUE
    finally                                                  # out:
        releaseStream(in)
        releaseStream(out)
        releaseStream(error)
    end
end

"The descriptor of `s`, or -1 (`Sfileno`, pl-stream.c)."
function _sys_fileno(ld::PL_local_data, s::IOSTREAM)::Int
    s.functions == Sstderrfunctions && return -1            # the copy of getIOStreams: no control function
    return _std_fileno(ld, s)
end

"Whether `s` is the process's standard output: `s == Soutput` (pl-file.c)."
_is_Soutput(ld::PL_local_data, s::IOSTREAM)::Bool = s === Soutput(ld)

"Whether `s` is the process's standard error: `s == Serror` (pl-file.c)."
_is_Serror(ld::PL_local_data, s::IOSTREAM)::Bool = s === Serror(ld)

# PORT: pl-file.c sys_io_stream
# (pl-file.c:6215-6223 at the pin:
#     static int
#     sys_io_stream(IOSTREAM *s, IOSTREAM *ref, term_t t)
#     { int fd = Sfileno(s);
#
#       if ( s != ref && fd < 0 )
#         return PL_domain_error("file_stream", t),-1;
#
#       return fd;
#     }
# )
# Representation: `ref` is the answer to `s == ref`. The copy `getIOStreams` makes for an error stream equal to the
# output has no descriptor (`Sstderrfunctions` has no `control`), as upstream.
"The descriptor of `s` for `set_system_IO/3`, or -1 after `domain_error(file_stream, t)` for a stream with none that is not `ref` (pl-file.c)."
function sys_io_stream(
    ld::PL_local_data, s::IOSTREAM, ref::Bool, t::term_t
)::Int
    fd = _sys_fileno(ld, s)                                 # int fd = Sfileno(s)
    if !ref && fd < 0                                       # s != ref && fd < 0
        PL_domain_error(ld, "file_stream", t)
        return -1                                           # return PL_domain_error(...),-1
    end
    return fd
end

# ORIGINAL (S13JETPKG): the part of `set_system_IO/3` between the lookup of the streams and the label `out:`, a function of its own.
"Move the descriptors 0, 1 and 2 to those of the streams with `dup2(old, new)`; false when a stream has none."
function _set_system_fds(
    ld::PL_local_data, in::IOSTREAM, out::IOSTREAM, error::IOSTREAM, A1::term_t, A2::term_t,
    A3::term_t, dup2::F
)::Bool where {F}
    fd_in = sys_io_stream(ld, in, in === Sinput(ld), A1)
    fd_in < 0 && return false
    fd_out = sys_io_stream(ld, out, _is_Soutput(ld, out), A2)
    fd_out < 0 && return false
    fd_error = sys_io_stream(ld, error, _is_Serror(ld, error), A3)
    fd_error < 0 && return false

    gd = _query_gd(ld)
    PL_LOCK(gd, L_FILE)
    try
        in === Sinput(ld) || dup2(fd_in, 0)             # if ( in != Sinput ) dup2(fd_in, 0)   /* stdin */
        _is_Soutput(ld, out) || dup2(fd_out, 1)         # if ( out != Soutput ) dup2(fd_out, 1)   /* stdout */
        _is_Serror(ld, error) || dup2(fd_error, 2)      # if ( error != Serror ) dup2(fd_error, 2)   /* stderr */
    finally
        PL_UNLOCK(gd, L_FILE)
    end
    return true
end

# ORIGINAL: the body of `set_system_IO/3` with the descriptor copy as an argument: `dup2` is `_c_dup2` (the `dup2(2)` of libc, which moves the
# process's own descriptors 0, 1 and 2); a test passes a recorder instead and no descriptor of the test process moves.
"The body of `set_system_IO/3` (pl-file.c): true after the descriptors moved with `dup2(old, new)`, false after an error or a failed stream lookup."
function _set_system_IO(
    ld::PL_local_data, A1::term_t, A2::term_t, A3::term_t, dup2::F
)::Bool where {F}
    io = getIOStreams(ld, A1, A2, A3)
    io === nothing && return false                          # goto out
    in, out, error = io

    rc = try
        _set_system_fds(ld, in, out, error, A1, A2, A3, dup2)
    finally                                                 # out:
        releaseStream(in)
        releaseStream(out)
        releaseStream(error)                                # (also when it is `out` under another name: locked twice)
    end
    return rc
end

# PORT: pl-file.c set_system_IO as pl_set_system_IO3_va
# (PRED_IMPL("set_system_IO", 3, set_system_IO, 0), pl-file.c:6225-6259 at the pin; `set_system_IO(+In, +Out, +Error)`: the three streams of
# the process, 0, 1 and 2, are made the descriptors of the streams named, as `set_prolog_IO/3` does for the three user streams)
# DIVERGES: a Julia terminal or pipe on 0, 1 or 2 keeps the descriptor Julia gave it. The `getIOStreams` flags (output
# line buffered, error unbuffered) are set as for `set_prolog_IO/3`, before the checks, as upstream's.
"`set_system_IO(+In, +Out, +Error)`: the process's descriptors 0, 1 and 2 follow the three streams (pl-file.c)."
function pl_set_system_IO3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return _set_system_IO(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, _c_dup2) ? FTRUE : FFALSE
end

# `pl_set_prolog_IO3_va` stands before the table (a `const` tuple names it); `getIOStreams` and `wrapIO` are looked up at the call.

# PORT: pl-file.c size_stream
# Representation: `PL_release_stream` is `streamStatus`; the error is `permission_error(reposition, stream, A1)` (`_PL_permission_error`).
# registered in `PL_predicates_from_file`.
"`'\$size_stream'(+Stream, -Size)`: the size of the data object of `Stream`; a permission error if it has none (pl-file.c)."
function size_stream(ld::PL_local_data{T}, A1::term_t, A2::term_t)::Bool where {T}
    s = PL_get_stream_handle(ld, A1)
    s === nothing && return false
    sz = Ssize(s)
    streamStatus(ld, s) || return false

    sz >= 0 && return PL_unify_int64(ld, A2, sz)

    return _PL_permission_error(ld, :reposition, :stream, A1)
end

# PORT: pl-file.c $size_stream as pl_size_stream2_va
# (PRED_IMPL("\$size_stream", 2, size_stream, 0)) — pl-file.c:6435-6451. Registered in `PL_predicates_from_file`.
function pl_size_stream2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return size_stream(ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE
end

# PORT: pl-file.c MAX_PENDING
"The most bytes `read_pending_codes/3` and `read_pending_chars/3` take from the buffer at once (pl-file.c)."
const MAX_PENDING = SIO_BUFSIZE

# ORIGINAL: pl-file.c's `allocList`, `addSmallIntList`, `addCharList`, `unifyDiffList` build the list on the global stack
# in place, with a hole for the tail; the codes are collected, then `PL_unify_text` (ENC_WCHAR units) builds the list ending
# in a fresh tail term, which is unified with `tail`.
"Unify `list` with the list of the code points `codes` (as codes, or one-character atoms if `chars`), whose end unifies with `tail`."
function unify_diff_list(
    ld::PL_local_data{T}, list::term_t, tail::term_t, codes::Vector{Int}, chars::Bool
)::Bool where {T}
    bytes = Vector{UInt8}(undef, 4 * length(codes))
    for (k, c) in enumerate(codes)
        u = UInt32(c)
        bytes[4k - 3] = UInt8(u & 0xff)
        bytes[4k - 2] = UInt8((u >> 8) & 0xff)
        bytes[4k - 1] = UInt8((u >> 16) & 0xff)
        bytes[4k] = UInt8((u >> 24) & 0xff)
    end
    text = PL_chars_t(bytes, length(codes), ENC_WCHAR, true)
    hole = PL_new_term_ref(ld)
    hole == 0 && return false
    PL_unify_text(ld, list, hole, text, chars ? PL_CHAR_LIST : PL_CODE_LIST) || return false
    return PL_unify(ld, tail, hole)
end

# PORT: pl-file.c utf8_incomplete
# SYNC: 10.1.21
# Representation: `us` and `es` are indexes into `b`, `es` the one after the last byte.
"Is the UTF-8 sequence at `us` the valid start of a character that is incomplete because the data ends before `es` (pl-file.c)?"
function utf8_incomplete(b::Vector{UInt8}, us::Int, es::Int)::Bool
    ex = UTF8_FBN(Int(b[us]))

    (ex < 1 || ex > 3 || us + ex + 1 <= es) && return false
    us += 1
    while us < es
        ISUTF8_CB(Int(b[us])) || return false
        us += 1
    end

    return true
end

# PORT: pl-file.c read_pending_input
# SYNC: 10.1.21 (the UTF-8 input that cannot be decoded: U+FFFD and a warning for each byte)
# Representation: the pending bytes are copied to a `Vector{UInt8}`; the list is built by `unify_diff_list`; `ENC_ANSI` asks libc under
# the process LC_CTYPE (`ansi_locale_init`).
"The pending input of a stream as the difference list `list`-`tail` of codes or chars (pl-file.c)."
function read_pending_input(
    ld::PL_local_data{T}, input::term_t, list::term_t, tail::term_t, chars::Bool
)::Bool where {T}
    s = getInputStream(ld, input, S_DONTCARE)
    s === nothing && return false

    buf = Vector{UInt8}(undef, MAX_PENDING)
    off0 = Stell64(s)

    if Sferror(s) != 0
        return streamStatus(ld, s)
    end

    n = Sread_pending(s, buf, MAX_PENDING, SIO_RP_NOPOS)
    n < 0 && return streamStatus(ld, s)                   # should not happen
    if n == 0                                             # end-of-file
        return streamStatus(ld, s) && PL_unify(ld, list, tail) && PL_unify_nil(ld, list)
    end
    p = s.position
    pos0 = if p === nothing
        IOPOS()
    else
        IOPOS(p.byteno, p.charno, p.lineno, p.linepos, p.esc_state)
    end

    codes = Int[]
    failed = false
    enc = s.encoding

    if enc == ENC_OCTET || enc == ENC_ISO_LATIN_1 || enc == ENC_ASCII
        for i in 1:n
            c = Int(buf[i])

            c == Int('\r') && skip_cr(s) && continue

            p !== nothing && S__fupdatefilepos_getc(s, c)

            push!(codes, c)
        end
        p !== nothing && (p.byteno = pos0.byteno + n)
    elseif enc == ENC_ANSI
        ansi_locale_init()
        st = s.mbstate
        if st === nothing
            st = zeros(UInt8, MBSTATE_BYTES)
            s.mbstate = st
        end
        s0 = copy(st)
        es = n + 1
        count = GC.@preserve buf begin
            src = Ref{Ptr{UInt8}}(pointer(buf))
            ccall(
                (:mbsnrtowcs, LIBC), Csize_t,
                (Ptr{Cwchar_t}, Ref{Ptr{UInt8}}, Csize_t, Csize_t, Ptr{UInt8}),
                C_NULL, src, Csize_t(n), Csize_t(0), s0
            )
        end
        if count == typemax(Csize_t)
            Sseterr(s, SIO_WARN, "Illegal multibyte Sequence")
            failed = true
        else
            us = 1
            wc = Ref{Cwchar_t}(0)
            for _ in 1:Int(count)
                us += GC.@preserve buf Int(
                    ccall(
                        (:mbrtowc, LIBC), Csize_t,
                        (Ptr{Cwchar_t}, Ptr{UInt8}, Csize_t, Ptr{UInt8}),
                        wc, pointer(buf, us), Csize_t(es - us), st
                    )
                )
                c = Int(wc[])
                c == Int('\r') && skip_cr(s) && continue
                p !== nothing && S__fupdatefilepos_getc(s, c)

                push!(codes, c)
            end
            p !== nothing && (p.byteno = pos0.byteno + us - 1)

            re_buffer(s, buf, us, es - us)
        end
    elseif enc == ENC_UTF8
        us = 1
        es = n + 1
        count = 0

        while us < es
            # wait for the remainder
            utf8_incomplete(buf, us, es) && (s.flags & SIO_FEOF) == 0 && break
            _, us, _ = _PL__utf8_code_point(buf, us, es)
            count += 1
        end

        us = 1
        for _ in 1:count
            len, us, c = _PL__utf8_code_point(buf, us, es)
            if len < 0
                Sseterr(s, SIO_WARN, "Illegal UTF-8 sequence")
                c = UTF8_MALFORMED_REPLACEMENT
            end
            c == Int('\r') && skip_cr(s) && continue
            p !== nothing && S__fupdatefilepos_getc(s, c)

            push!(codes, c)
        end
        p !== nothing && (p.byteno = pos0.byteno + (us - 1))

        re_buffer(s, buf, us, es - us)
    elseif enc == ENC_UTF16BE || enc == ENC_UTF16LE
        be = enc == ENC_UTF16BE
        count = 0
        us = 1
        es = n + 1
        done = 0

        while us + 2 <= es && !failed
            c = get_ucs2(buf, us, be)
            us += 2
            if IS_UTF16_LEAD(c)
                if us + 2 <= es
                    c2 = get_ucs2(buf, us, be)

                    if IS_UTF16_TRAIL(c2)
                        count += 1
                        us += 2
                    else
                        Sseterr(s, SIO_WARN, "Illegal UTF-16 surrogate pair")
                        failed = true
                    end
                end
            else
                count += 1
            end
        end

        if !failed
            us = 1
            for _ in 1:count
                c = get_ucs2(buf, us, be)
                us += 2
                done += 2
                c == Int('\r') && skip_cr(s) && continue

                if IS_UTF16_LEAD(c)
                    c2 = get_ucs2(buf, us, be)

                    done += 2
                    us += 2
                    c = utf16_decode(c, c2)
                end

                p !== nothing && S__fupdatefilepos_getc(s, c)

                push!(codes, c)
            end

            p !== nothing && (p.byteno = pos0.byteno + done)
            re_buffer(s, buf, 1 + done, n - done)
        end
    elseif enc == ENC_WCHAR
        count = n ÷ 4

        for i in 1:count
            c =
                Int(buf[4i - 3]) | (Int(buf[4i - 2]) << 8) | (Int(buf[4i - 1]) << 16) |
                (Int(buf[4i]) << 24)

            c == Int('\r') && skip_cr(s) && continue
            p !== nothing && S__fupdatefilepos_getc(s, c)

            push!(codes, c)
        end

        done = count * 4
        p !== nothing && (p.byteno = pos0.byteno + done)
        re_buffer(s, buf, 1 + done, n - done)
    else                                                  # ENC_UNKNOWN
        error("read_pending_input: unknown encoding $enc")      # assert(0)
    end

    if !failed && unify_diff_list(ld, list, tail, codes, chars)
        releaseStream(s)
        return true
    end

    Sseek64(s, off0, SIO_SEEK_SET)                        # TBD: error?
    if p !== nothing
        p.byteno = pos0.byteno
        p.charno = pos0.charno
        p.lineno = pos0.lineno
        p.linepos = pos0.linepos
        p.esc_state = pos0.esc_state
    end
    releaseStream(s)
    return false
end

# PORT: pl-file.c read_pending_codes as pl_read_pending_codes3_va
# (PRED_IMPL("read_pending_codes", 3, read_pending_codes, 0)) — pl-file.c:3351-3356 (pin 18168e62)
"`read_pending_codes(+StreamIn, -Codes, ?Tail)`: the codes pending in the buffer of `StreamIn`, as a difference list (pl-file.c)."
function pl_read_pending_codes3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return read_pending_input(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, false) ? FTRUE : FFALSE
end

# PORT: pl-file.c read_pending_chars as pl_read_pending_chars3_va
# (PRED_IMPL("read_pending_chars", 3, read_pending_chars, 0)) — pl-file.c:3358-3363 (pin 18168e62)
"`read_pending_chars(+StreamIn, -Chars, ?Tail)`: the characters pending in the buffer of `StreamIn`, as a difference list (pl-file.c)."
function pl_read_pending_chars3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return read_pending_input(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, true) ? FTRUE : FFALSE
end


# PORT: pl-file.c BeginPredDefs as PL_predicates_from_file
# (with the two of `PL_predicates_from_redirect` below all 87 entries of upstream's table, in its order, with its flags; `PRED_DEF` ors in
# `PL_FA_VARARGS`)
"pl-file.c's registration table (`BeginPredDefs(file)`)."
const PL_predicates_from_file = (
    PL_extension("open", 4, pl_open4_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("open", 3, pl_open3_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("close", 1, pl_close1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("close", 2, pl_close2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("set_input", 1, pl_set_input1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("set_output", 1, pl_set_output1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("current_input", 1, pl_current_input1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("current_output", 1, pl_current_output1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("get_code", 2, pl_get_code2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("get_code", 1, pl_get_code1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("get_char", 2, pl_get_char2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("get_char", 1, pl_get_char1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("get_byte", 2, pl_get_byte2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("get_byte", 1, pl_get_byte1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("peek_code", 2, pl_peek_code2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("peek_code", 1, pl_peek_code1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("peek_char", 2, pl_peek_char2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("peek_char", 1, pl_peek_char1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("peek_byte", 2, pl_peek_byte2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("peek_byte", 1, pl_peek_byte1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("peek_string", 3, pl_peek_string3_va, PL_FA_VARARGS),
    PL_extension("put_byte", 2, pl_put_byte2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("put_byte", 1, pl_put_byte1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("put_code", 2, pl_put_code2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("put_code", 1, pl_put_code1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("put_char", 2, pl_put_code2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("put_char", 1, pl_put_code1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("flush_output", 0, pl_flush_output0_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("flush_output", 1, pl_flush_output1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("at_end_of_stream", 1, pl_at_end_of_stream1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("at_end_of_stream", 0, pl_at_end_of_stream0_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("fill_buffer", 1, pl_fill_buffer1_va, PL_FA_VARARGS),
    PL_extension(
        "set_stream_position", 2, pl_set_stream_position2_va, PL_FA_ISO | PL_FA_VARARGS
    ),
    PL_extension("\$stream_property", 2, pl_dstream_property2_va, PL_FA_VARARGS),
    PL_extension("\$stream_properties", 2, pl_dstream_properties2_va, PL_FA_VARARGS),
    PL_extension("\$streams_properties", 2, pl_dstreams_properties2_va, PL_FA_VARARGS),
    PL_extension("\$alias_stream", 2, pl_dalias_stream2_va, PL_FA_VARARGS),
    PL_extension("see", 1, pl_see1_va, PL_FA_VARARGS),
    PL_extension("seen", 0, pl_seen0_va, PL_FA_VARARGS),
    PL_extension("seeing", 1, pl_seeing1_va, PL_FA_VARARGS),
    PL_extension("tell", 1, pl_tell1_va, PL_FA_VARARGS),
    PL_extension("append", 1, pl_append1_va, PL_FA_VARARGS),
    PL_extension("told", 0, pl_told0_va, PL_FA_VARARGS),
    PL_extension("telling", 1, pl_telling1_va, PL_FA_VARARGS),
    PL_extension("put", 2, pl_put2_va, PL_FA_VARARGS),
    PL_extension("put", 1, pl_put1_va, PL_FA_VARARGS),
    PL_extension("skip", 1, pl_skip1_va, PL_FA_VARARGS),
    PL_extension("skip", 2, pl_skip2_va, PL_FA_VARARGS),
    PL_extension("get", 1, pl_get1_va, PL_FA_VARARGS),
    PL_extension("get", 2, pl_get2_va, PL_FA_VARARGS),
    PL_extension("get0", 2, pl_get_code2_va, PL_FA_VARARGS),
    PL_extension("get0", 1, pl_get_code1_va, PL_FA_VARARGS),
    PL_extension("ttyflush", 0, pl_ttyflush0_va, PL_FA_VARARGS),
    PL_extension("prompt", 2, pl_prompt2_va, PL_FA_VARARGS),
    PL_extension("tab", 2, pl_tab2_va, PL_FA_VARARGS),
    PL_extension("tab", 1, pl_tab1_va, PL_FA_VARARGS),
    PL_extension("byte_count", 2, pl_byte_count2_va, PL_FA_VARARGS),
    PL_extension("character_count", 2, pl_character_count2_va, PL_FA_VARARGS),
    PL_extension("line_count", 2, pl_line_count2_va, PL_FA_VARARGS),
    PL_extension("line_position", 2, pl_line_position2_va, PL_FA_VARARGS),
    PL_extension("open_null_stream", 1, pl_open_null_stream1_va, PL_FA_VARARGS),
    PL_extension("is_stream", 1, pl_is_stream1_va, PL_FA_VARARGS),
    PL_extension("set_stream", 2, pl_set_stream2_va, PL_FA_VARARGS),
    PL_extension("set_prolog_IO", 3, pl_set_prolog_IO3_va, PL_FA_VARARGS),
    PL_extension("set_system_IO", 3, pl_set_system_IO3_va, PL_FA_VARARGS),
    PL_extension("protocol", 1, pl_protocol1_va, PL_FA_VARARGS),
    PL_extension("protocola", 1, pl_protocola1_va, PL_FA_VARARGS),
    PL_extension("noprotocol", 0, pl_noprotocol0_va, PL_FA_VARARGS),
    PL_extension("protocolling", 1, pl_protocolling1_va, PL_FA_VARARGS),
    PL_extension("prompt1", 1, pl_prompt1_1_va, PL_FA_VARARGS),
    PL_extension("seek", 4, pl_seek4_va, PL_FA_VARARGS),
    PL_extension("wait_for_input", 3, pl_wait_for_input3_va, PL_FA_VARARGS),
    PL_extension("get_single_char", 1, pl_get_single_char1_va, PL_FA_VARARGS),
    PL_extension("read_pending_codes", 3, pl_read_pending_codes3_va, PL_FA_VARARGS),
    PL_extension("read_pending_chars", 3, pl_read_pending_chars3_va, PL_FA_VARARGS),
    PL_extension("source_location", 2, pl_source_location2_va, PL_FA_VARARGS),
    PL_extension("\$set_source_location", 2, pl_set_source_location2_va, PL_FA_VARARGS),
    PL_extension("copy_stream_data", 3, pl_copy_stream_data3_va, PL_FA_VARARGS),
    PL_extension("copy_stream_data", 2, pl_copy_stream_data2_va, PL_FA_VARARGS),
    PL_extension("stream_pair", 3, pl_stream_pair3_va, PL_FA_VARARGS),
    PL_extension("set_end_of_stream", 1, pl_set_end_of_stream1_va, PL_FA_VARARGS),
    PL_extension("\$push_input_context", 1, pl_push_input_context1_va, PL_FA_VARARGS),
    PL_extension("\$pop_input_context", 0, pl_pop_input_context0_va, PL_FA_VARARGS),
    PL_extension("\$input_context", 1, pl_input_context1_va, PL_FA_VARARGS),
    PL_extension("\$size_stream", 2, pl_size_stream2_va, PL_FA_VARARGS)
)

#
# THE OUTPUT REDIRECT of pl-file.c (R2's O1B): the output context stack (`pushOutputContext`,
# `popOutputContext`), the `redir_context` of pl-incl.h and its three functions
# (`setupOutputRedirect`, `closeOutputRedirect`, `discardOutputRedirect`) that `format/3` and
# `with_output_to/2` share, `with_output_to/2` itself, and `tellString`/`toldString`, the redirect of
# the current output to a memory stream that `format/2`'s column handling (`pending`, pl-fmt.c) and
# `~@` use. The sinks are the target of `with_output_to/2` and `format/3`: a stream (or alias, `user`,
# the current output) or one of `atom(A)`, `string(S)`, `codes(C)`, `codes(C, T)`, `chars(C)`,
# `chars(C, T)`.

# PORT: pl-file.c setStandardStream
"Make `s` standard stream number `i` of `ld`, taking a reference to it and releasing the old one (pl-file.c)."
function setStandardStream(ld::PL_local_data, i::Int, s::Union{Nothing, IOSTREAM})::Nothing
    old = ld.IO_streams[i + 1]
    if old !== s
        s !== nothing && Sacquire(s)
        ld.IO_streams[i + 1] = s
        old !== nothing && Srelease(old, ld)
    end
    return nothing
end

# ── INTERACTION: wrapping the stream `set_prolog_IO/3` reads from (R2 TOP1b E) ───────────────────────────────────
# `wrapIO` replaces the read of a stream by `Sread_user`, which prompts as `Sread_terminal` does but without the tty
# test (pl-file.c:5959-6045). The record is `IOSTREAM.wrapped` (src/os/pl-stream.jl `wrappedIO`); `S_read` and
# `S_close` look at it first. Representation: upstream's `GET_LD` in `Sread_user` is the thread's `LD`; the stream
# holds the number of its engine in `gd.ld_table` (`registerLocalData!`) and `S_read` looks it up there, the engine's term
# type being known only from the entry (`Sread_user`'s method on `PL_local_data{T}`).

# PORT: pl-file.c WRAP_CLEAR_FLAGS
# (swipl-devel cbf4e189, src/os/pl-file.c:5967)
"The flags `wrapIO` clears on the stream it wraps and `closeWrappedIO` restores (pl-file.c)."
const WRAP_CLEAR_FLAGS = SIO_FILE

# ORIGINAL (audit D-0462): an inference barrier at `S_read`'s one call of `Sread_user`, whose argument is the registry
# entry (`Union{Nothing, AbstractLocalData}`). Upstream's callee is a function pointer unknown at compile time
# (`(*wio->wrapped_functions->read)(...)`, swipl-devel 18168e62 src/os/pl-file.c:6039); here the abstract call matches
# TWO methods (the one on `PL_local_data{T}` and the fallback on the union), more than `@max_methods 1` allows, so
# inference gives up on the call and does not infer `Sread_user`'s body with the term type free. The call stays the one
# runtime dispatch it was (`JET_DISPATCH_ALLOWED`); the body is analysed per term type by its own manifest entries.
Base.Experimental.@max_methods 1 function Sread_user end

# PORT: pl-file.c Sread_user
# (swipl-devel cbf4e189, src/os/pl-file.c:5987-6007)
# Representation: `handle` is the record `wio` and `buf` is `mem` from `from`, `Sttymode(wio->wrapped_stream)` has the stream
# `s` (what `S_read` was called on); `wrapped_functions->read` is `S_read_wrapped` (the stream's own function set, or the
# record's next wrapper's: a stream is wrapped once, see `wrapIO`); `Suser_output`/`Suser_input` are the engine's. Where the
# wrapped functions are `ResetTty`'s, upstream's call reaches `Sread_terminal` with the record as handle, not `Sinput->handle`,
# so it only reads: `S_read_wrapped`. This method is also the one entry of the inference barrier above: `S_read` sends the read
# of a stream with `iofunctions` here (`wio.user_read` false) and it goes on to `Sread_terminal`.
"Read for a wrapped stream: prompt as the toplevel does, read, map ^D to end-of-file, re-arm the prompt after a line (pl-file.c)."
function Sread_user(
    ld::PL_local_data{T}, s::IOSTREAM, wio::wrappedIO, mem::Vector{UInt8}, from::Int,
    size::Int
)::Int where {T}
    gd = ld.GD::PL_global_data{T}                       # (`wrapIO` records it)
    wio.user_read || return Sread_terminal(gd, ld, s, mem, from, size)  # (`functions->read` of `ResetTty`'s block)
    if ld.prompt_next && Sttymode(s) != TTY_RAW
        PL_write_prompt(gd, ld, true)
    else
        uo = Suser_output(ld)
        uo === nothing || Sflush(uo)
    end

    rc = S_read_wrapped(s, mem, from, size)
    if rc == 0                                          # end-of-file
        ui = Suser_input(ld)
        ui === nothing || Sclearerr(ui, ld)
        ld.prompt_next = true
    elseif rc == 1 && mem[from] == 0x04
        rc = 0                                          # Map ^D to end-of-file
    elseif rc > 0 && mem[from + rc - 1] == UInt8('\n')
        ld.prompt_next = true
    end

    return rc
end

# (the local data was freed meanwhile: no engine to prompt for, a read error). The argument is the union, not `Nothing`
# alone: a second method under the abstract call is the barrier above; a `PL_local_data{T}` takes the method above (more
# specific), so only `nothing` reaches this one at run time.
Sread_user(
    ::Union{Nothing, AbstractLocalData}, ::IOSTREAM, ::wrappedIO, ::Vector{UInt8}, ::Int,
    ::Int
)::Int = -1

# PORT: pl-file.c closeWrappedIO
# (swipl-devel cbf4e189, src/os/pl-file.c:6010-6027)
# Representation: `handle`/`functions` were never replaced (see `wrappedIO`), so the restore is `wrapped = nothing` and the
# flags; the record's entry in `gd.ld_table` is freed; `PL_free(wio)` is Julia's GC.
"Close a wrapped stream: its own close, then the wrapper goes and the flags it cleared come back (pl-file.c)."
function closeWrappedIO(s::IOSTREAM, wio::wrappedIO)::Int
    rval = S_close_wrapped(s)

    s.wrapped = nothing
    s.flags &= ~WRAP_CLEAR_FLAGS
    s.flags |= wio.saved_flags
    unregisterLocalData!(wio.table, wio.ld)

    return rval
end

# PORT: pl-file.c controlWrappedIO
# (swipl-devel 18168e629eab, src/os/pl-file.c:6030-6044)
# Representation: `wio->wrapped_functions->control` and `wio->wrapped_handle` are arguments, the wrapped stream's `control` function
# (`nothing` for NULL) and its handle. The caller is `S_control` (src/os/pl-stream.jl), the call through `s->functions->control`: it passes
# `S_control_wrapped` and the stream, which keeps its handle (see `wrappedIO`). `action` and `arg` are passed on as they are (`arg` is
# upstream's `void *`, not specialised on).
"""
    controlWrappedIO(control, wrapped_handle, action, arg) -> Int

Pass the control request `action` with `arg` on to the wrapped stream's `control` function on its own handle; 0 when it has none (pl-file.c).
"""
Base.@nospecializeinfer function controlWrappedIO(
    control::F, wrapped_handle::H, action::Int, @nospecialize(arg)
)::Int where {F, H}
    if control !== nothing
        rval = control(wrapped_handle, action, arg)::Int
    else
        rval = 0
    end

    return rval
end

# PORT: pl-file.c wrapIO
# (swipl-devel cbf4e189, src/os/pl-file.c:6047-6068)
# DIVERGES: the database `gd` is an argument (the table the engine is registered in); `read` is whether the replacement is
# `Sread_user` (the only one given) and `write` is not a parameter (always NULL); a stream wrapped twice keeps its one
# record: the earlier engine is unregistered, the new one is registered in its place, and `user_read` stays set if either
# call asked for it; the engine records its database in `ld.GD` if it has none (`PL_open_query` does it for a query).
"Wrap `s` for `ld`: clear `WRAP_CLEAR_FLAGS`, remember them, and read with `Sread_user` (pl-file.c)."
function wrapIO(
    gd::PL_global_data{T}, ld::PL_local_data{T}, s::IOSTREAM, read::Bool
)::Nothing where {T}
    ld.GD === nothing && (ld.GD = gd)
    old = s.wrapped
    if old !== nothing
        unregisterLocalData!(old.table, old.ld)
        old.table = gd.ld_table
        old.ld = registerLocalData!(gd.ld_table, ld)
        old.user_read |= read
        return nothing
    end

    saved = s.flags & WRAP_CLEAR_FLAGS
    s.flags &= ~WRAP_CLEAR_FLAGS
    s.wrapped = wrappedIO(gd.ld_table, registerLocalData!(gd.ld_table, ld), read, saved)
    return nothing
end

# PORT: pl-file.c Swrite_stderr
# (swipl-devel cbf4e189, src/os/pl-file.c:6071-6079)
# Representation: `buf` is `mem` from `from`, so the call is `Sfwrite`'s method with a start index.
"Write to the stream `org` the error stream copies, and flush it (pl-file.c): the count, or -1."
function Swrite_stderr(org::IOSTREAM, mem::Vector{UInt8}, from::Int, size::Int)::Int
    rc = Sfwrite(mem, from, 1, size, org)

    return (rc > 0 && Sflush(org) == 0) ? rc : -1
end

# NOT PORTED as a table: `Sstderrfunctions` (pl-file.c:6081-6090) is the enum member of that name, `S_write` and `S_close`
# dispatch on it (no `read`, `seek`, `control`: a stream made over it is an output).

# PORT: pl-file.c getIOStreams
# (swipl-devel cbf4e189, src/os/pl-file.c:6093-6122)
# Representation: the streams are the result (upstream: three out parameters and `bool`), `nothing` with the error raised, so
# the streams already got are released here on failure (upstream: its two callers release what was written);
# `SIO_ABUF` is `SIO_FBUF|SIO_LBUF|SIO_NBUF`.
"The input, output and error streams `set_prolog_IO/3` names; a separate error stream if Out == Error (pl-file.c)."
function getIOStreams(
    ld::PL_local_data{T}, tin::term_t, tout::term_t, terror::term_t
)::Union{Nothing, Tuple{IOSTREAM, IOSTREAM, IOSTREAM}} where {T}
    in = PL_get_stream(ld, tin, SIO_INPUT)
    in === nothing && return nothing

    out = PL_get_stream(ld, tout, SIO_OUTPUT)
    if out === nothing
        releaseStream(in)
        return nothing
    end

    local error::IOSTREAM
    rc = PL_compare(ld, tout, terror)
    if rc == CMP_ERROR
        releaseStream(in)
        releaseStream(out)
        return nothing
    end
    if rc == CMP_EQUAL         # ==
        err = getStream(Snew(ld, out, out.flags & ~WRAP_CLEAR_FLAGS, Sstderrfunctions))
        if err === nothing
            releaseStream(in)
            releaseStream(out)
            return nothing
        end
        error = err
    else
        e = PL_get_stream(ld, terror, SIO_OUTPUT)
        if e === nothing
            releaseStream(in)
            releaseStream(out)
            return nothing
        end
        error = e
    end

    out.flags &= ~(SIO_FBUF | SIO_LBUF | SIO_NBUF)       # output: line buffered
    out.flags |= SIO_LBUF

    error.flags &= ~(SIO_FBUF | SIO_LBUF | SIO_NBUF)     # disable buffering
    error.flags |= SIO_NBUF

    return (in, out, error)
end

# PORT: pl-file.c readLine
# Representation: `buffer` is a Vector of the bytes read so far which the line is appended to (upstream: a `char *` it writes at `strlen`,
# ended with EOS: here nothing is appended for it); `(char)c` is `c % UInt8`. Its only caller upstream is the tracer.
"Read a line from `in` into `buffer` with the editing keys, echoing to `out`; false at the end of the file (pl-file.c)."
function readLine(
    ld::PL_local_data, in::IOSTREAM, out::IOSTREAM, buffer::Vector{UInt8}
)::Bool
    gd = _query_gd(ld)
    tbuf = ttybuf()

    Slock(in)
    Slock(out)

    PushTty(gd, ld, in, tbuf, TTY_RAW)              # just donot prompt

    while true                                      # buf = &buffer[strlen(buffer)]: the end of `buffer`
        Sflush(out)

        c = Sgetcode_intr(ld, in, false)
        if c == Int('\n') || c == Int('\r') || c == EOF
            PopTty(gd, ld, in, tbuf, true)
            Sunlock(in)
            Sunlock(out)
            return c != EOF
        elseif c == Int('\b') || c == 127           # DEL
            if truePrologFlag(ld, PLFLAG_TTY_CONTROL) && length(buffer) > 0      # buf > buffer
                Sfputs(UInt8[0x08, 0x20, 0x08], out)    # "\b \b"
                pop!(buffer)
                continue
            end
        end

        truePrologFlag(ld, PLFLAG_TTY_CONTROL) && Sputcode(c, out)
        push!(buffer, c % UInt8)
    end
end

# PORT: pl-file.c pushOutputContext
# Representation: the context stack is a Vector of the streams (upstream: a linked list of
# `struct output_context`, `LD->IO.output_stack`).
"Make `s` the current output; the old current output waits on the output context stack (pl-file.c)."
function pushOutputContext(ld::PL_local_data, s::IOSTREAM)::Nothing
    cur = Scurout(ld)::IOSTREAM
    push!(ld.IO_output_stack, cur)                  # c->stream = Scurout
    Sacquire(cur)
    setStandardStream(ld, SNO_CURRENT_OUTPUT, s)
    return nothing
end

# PORT: pl-file.c popOutputContext
"Restore the current output the last `pushOutputContext` saved; without one, or when that one was closed, it is the process's output (pl-file.c)."
function popOutputContext(ld::PL_local_data)::Nothing
    if !isempty(ld.IO_output_stack)
        c = pop!(ld.IO_output_stack)
        s = c
        if s.magic != SIO_MAGIC
            err = Serror(ld)
            err === nothing || Sdprintf(
                err, "[%d] current_output closed; set to user_output\n",
                PL_thread_self(ld)
            )
            s = process_stream(ld, SNO_USER_OUTPUT)         # Soutput
        end
        setStandardStream(ld, SNO_CURRENT_OUTPUT, s)
        Srelease(c, ld)
    else
        setStandardStream(ld, SNO_CURRENT_OUTPUT, process_stream(ld, SNO_USER_OUTPUT))
    end
    return nothing
end

# PORT: pl-incl.h REDIR_MAGIC
"The magic of a live `redir_context` (pl-incl.h)."
const REDIR_MAGIC = 0x23a9bef3

# PORT: pl-incl.h redir_context
# Representation: no `buffer[1024]`: the memory file grows from empty (as `atom_to_term`'s); `data` and `size`
# are references, the memory stream's buffer and its length in bytes.
"The state of a redirect of the output (pl-incl.h): its stream, its target and the memory it writes."
mutable struct redir_context
    magic::Int                                              # REDIR_MAGIC
    stream::Union{Nothing, IOSTREAM}                        # temporary output
    is_stream::Bool                                         # redirect to stream
    redirected::Bool                                        # output is redirected
    term::term_t                                            # redirect target
    out_format::Int                                         # output type (PL_ATOM, PL_STRING, PL_CODE_LIST, PL_CHAR_LIST)
    out_arity::Int                                          # 2 for difference-list versions
    size::Base.RefValue{Int}                                # size of the data written
    data::Base.RefValue{Union{Nothing, Vector{UInt8}}}      # data written
end
redir_context() = redir_context(
    0, nothing, false, false, 0, 0, 0, Ref(0),
    Ref{Union{Nothing, Vector{UInt8}}}(nothing)
)

# PORT: pl-file.c setupOutputRedirect
# Representation: `Sopenmem` starts from no buffer (`redir_context` has none).
"""
    setupOutputRedirect(ld, to, ctx, redir) -> Bool

Prepare the redirect of the output to `to` (pl-file.c): 0 the current output, a stream, an alias or
`user`, or one of `atom(A)`, `string(S)`, `codes(C[, T])`, `chars(C[, T])`, for which a memory stream is
opened. With `redir` it is made the current output. False with the error raised.
"""
function setupOutputRedirect(
    ld::PL_local_data{T}, to::term_t, ctx::redir_context, redir::Bool
)::Bool where {T}
    ctx.term = to
    ctx.redirected = redir

    a = to == 0 ? nothing : PL_get_atom(ld, to)         # the alias or stream handle `to` holds
    if to == 0
        cur = Scurout(ld)
        s = cur === nothing ? nothing : getStream(cur)
        s === nothing && return no_stream(ld, to, :current_output)
        ctx.stream = s
        ctx.is_stream = true
    elseif a !== nothing
        if isTextAtom(a) && sym_key(a) == sym_key(mk_sym(T, :user))
            uo = Suser_output(ld)
            s = uo === nothing ? nothing : getStream(uo)
            s === nothing && return no_stream(ld, to, :user)
            ctx.stream = s
            ctx.is_stream = true
        else
            s = get_stream_handle(ld, a, SH_OUTPUT | SH_ERRORS)
            s === nothing && return false
            ctx.stream = s
            if (s.flags & SIO_OUTPUT) == 0
                releaseStream(s)
                return PL_error(
                    ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :output), mk_sym(T, :stream),
                    to
                )
            end
            ctx.is_stream = true
        end
    else
        if PL_is_functor(ld, to, mk_sym(T, :codes), 2)
            ctx.out_format = PL_CODE_LIST
            ctx.out_arity = 2
        elseif PL_is_functor(ld, to, mk_sym(T, :codes), 1)
            ctx.out_format = PL_CODE_LIST
            ctx.out_arity = 1
        elseif PL_is_functor(ld, to, mk_sym(T, :chars), 2)
            ctx.out_format = PL_CHAR_LIST
            ctx.out_arity = 2
        elseif PL_is_functor(ld, to, mk_sym(T, :chars), 1)
            ctx.out_format = PL_CHAR_LIST
            ctx.out_arity = 1
        elseif PL_is_functor(ld, to, mk_sym(T, :string), 1)
            ctx.out_format = PL_STRING
            ctx.out_arity = 1
        elseif PL_is_functor(ld, to, mk_sym(T, :atom), 1)
            ctx.out_format = PL_ATOM
            ctx.out_arity = 1
        else
            return PL_error(ld, ERR_TYPE, mk_sym(T, :output), to)
        end

        ctx.is_stream = false
        ctx.data[] = nothing
        ctx.size[] = 0
        stream = Sopenmem(ld, ctx.data, ctx.size, "w")
        stream === nothing && error("setupOutputRedirect: Sopenmem")
        initStreamLocale(ld, stream)         # pl-stream.c Snew
        stream.encoding = ENC_WCHAR
        ctx.stream = stream
    end

    ctx.magic = REDIR_MAGIC

    redir && pushOutputContext(ld, ctx.stream::IOSTREAM)

    return true
end

# PORT: pl-file.c closeOutputRedirect
# Representation: the bytes of the memory file are copied to a vector of wide characters (upstream: a cast); `freeStream` runs after
# `Sclose` for a stream that Prolog got to know (`current_output(S)`), as it is run for upstream's close hook.
"""
    closeOutputRedirect(ld, ctx) -> Bool

End the redirect `ctx`, restoring the current output; a memory sink is unified with what was written
(pl-file.c). False when that fails.
"""
function closeOutputRedirect(ld::PL_local_data{T}, ctx::redir_context)::Bool where {T}
    rval = true
    ctx.magic != REDIR_MAGIC && return rval             # already done
    ctx.magic = 0

    ctx.redirected && popOutputContext(ld)

    s = ctx.stream::IOSTREAM
    if ctx.is_stream
        rval = streamStatus(ld, s)
    else
        out = PL_new_term_ref(ld)

        if Sclose(s, ld) == 0
            s.context != 0 && freeStream(ld, s)
            _PL_get_arg(ld, 1, ctx.term, out)
            if ctx.out_arity == 2
                diff = PL_new_term_ref(ld)
                _PL_get_arg(ld, 2, ctx.term, diff)
                tail = PL_new_term_ref(ld)
            else
                diff = tail = 0
            end

            b = ctx.data[]
            len = ctx.size[] ÷ 4                            # ctx->size/sizeof(wchar_t)
            wide = b === nothing ? UInt32[] : collect(reinterpret(UInt32, b[1:(4 * len)]))
            rval = PL_unify_wchars_diff(ld, out, tail, ctx.out_format, len, wide)
            if rval && tail != 0
                rval = PL_unify(ld, tail, diff)
            end
        else
            s.context != 0 && freeStream(ld, s)
            rval = false
        end
    end

    return rval
end

# PORT: pl-file.c discardOutputRedirect
"""
    discardOutputRedirect(ld, ctx)

End the redirect `ctx` because its implementation failed or raised (pl-file.c): the current output is
restored, a memory stream closed and its text dropped. The stream error state of a stream sink is
checked, as an error there makes the continuation meaningless.
"""
function discardOutputRedirect(ld::PL_local_data, ctx::redir_context)::Nothing
    ctx.magic != REDIR_MAGIC && return nothing          # already done

    ctx.magic = 0

    ctx.redirected && popOutputContext(ld)

    s = ctx.stream::IOSTREAM
    if ctx.is_stream
        streamStatus(ld, s)
    else
        closeStream(ld, s)
        ctx.data[] = nothing
    end
    return nothing
end

# PORT: pl-file.c with_output_to as pl_with_output_to2_va
# (PRED_IMPL("with_output_to", 2, with_output_to, PL_FA_TRANSPARENT))
"""
`with_output_to(+Sink, :Goal)`: run `Goal` once, the current output redirected to `Sink`; when it
succeeds, `Sink` is unified with what it wrote; failure and exceptions discard the output (pl-file.c).
"""
function pl_with_output_to2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    outctx = redir_context()

    if setupOutputRedirect(ld, A1, outctx, true)
        ex = Ref(0)

        rval = callProlog(_query_gd(ld), ld, 0, A2, PL_Q_CATCH_EXCEPTION, ex)
        if rval
            return closeOutputRedirect(ld, outctx) ? FTRUE : FFALSE
        end
        discardOutputRedirect(ld, outctx)
        if ex[] != 0
            PL_raise_exception(ld, ex[])
            return FFALSE
        end
    end

    return FFALSE
end

# PORT: pl-file.c with_tty_raw as pl_with_tty_raw1_va
# (PRED_IMPL("with_tty_raw", 1, with_tty_raw, PL_FA_TRANSPARENT)) — pl-file.c:1988-2012 (pin 18168e62)
# (`PushTty`/`PopTty`: src/os/pl-os.jl, where over Julia's terminal only the stream's mode moves)
"`with_tty_raw(:Goal)`: call `Goal` once with `user_input` in raw mode when it is a terminal (pl-file.c)."
function pl_with_tty_raw1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    stream = getStream(Suser_input(ld))
    if stream === nothing
        return symbol_no_stream(ld, mk_sym(T, :user_input)) ? FTRUE : FFALSE
    end
    sin = process_stream(ld, SNO_USER_INPUT)            # Sinput
    save = sin !== nothing && (sin.flags & SIO_ISATTY) != 0

    Sflush(stream)
    gd = _query_gd(ld)
    buf = ttybuf()
    save && PushTty(gd, ld, stream, buf, TTY_RAW)

    rval = callProlog(gd, ld, 0, PL__t0, PL_Q_PASS_EXCEPTION)

    save && PopTty(gd, ld, stream, buf, true)
    releaseStream(stream)
    return rval ? FTRUE : FFALSE
end

# PORT: pl-file.c tellString
"""
    tellString(ld, bufp, sizep, enc) -> Bool

Redirect the current output to a memory stream in encoding `enc`; what it writes is in `bufp[]` and
`sizep[]` (bytes) once flushed. `toldString` ends it (pl-file.c).
"""
function tellString(
    ld::PL_local_data, bufp::Base.RefValue{Union{Nothing, Vector{UInt8}}},
    sizep::Base.RefValue{Int}, enc::IOENC
)::Bool
    stream = Sopenmem(ld, bufp, sizep, "w")
    stream === nothing && error("tellString: Sopenmem")
    initStreamLocale(ld, stream)                     # pl-stream.c Snew
    stream.encoding = enc
    pushOutputContext(ld, stream)

    return true
end

# PORT: pl-file.c toldString
"End the redirect `tellString` began: restore the current output and close the memory stream (pl-file.c)."
function toldString(ld::PL_local_data)::Bool
    cur = Scurout(ld)
    s = cur === nothing ? nothing : getStream(cur)
    s === nothing && return true

    if s.functions == Smemfunctions
        popOutputContext(ld)
        closeStream(ld, s)
    else
        releaseStream(s)
    end

    return true
end

# PORT: pl-file.c BeginPredDefs as PL_predicates_from_redirect
# Representation: a table of its own (the entry belongs to `BeginPredDefs(file)`, upstream's order
# file:6381), as the predicate needs `callProlog`, which loads after pl-file.jl.
"pl-file.c's registration table for the redirect: `with_output_to/2`."
const PL_predicates_from_redirect = (
    PL_extension(
        "with_output_to", 2, pl_with_output_to2_va, PL_FA_VARARGS | PL_FA_TRANSPARENT
    ),
    PL_extension(
        "with_tty_raw", 1, pl_with_tty_raw1_va, PL_FA_VARARGS | PL_FA_TRANSPARENT
    )
)
