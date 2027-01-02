# UPSTREAM: swipl-devel src/os/pl-stream.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/os/SWI-Stream.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/os/pl-stream.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/os/pl-file.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/os/pl-utf8.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/os/pl-locale.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-mutex.h @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2026, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): re-cite only, no code change (cbf4e189..18168e62 compared, D-0447 Q1) — pl-stream.c: Sshare (87fc7589) is in src/os/pl-stream.jl; pl-file.c: set_eof_action, newline mode (cd67bb35, dfc1c55d, 4f259069) ported; shareStandardStream (87fc7589) is in src/os/pl-file.jl.
# THE STREAM LAYER (since R1c; decided by the user, 2026-10-07: the IOSTREAM subset the reader and
# the writer call, over a Julia IO, UTF-8, with memory streams and the position record): an
# `IOSTREAM` with upstream's buffer discipline — the undo area before the buffer that
# `Speekcode` and `Sungetc` push back into, `Snpgetc`'s fast path, `S__fillbuf`, `S__flushbuf` —
# the position record (`IOPOS`: byte, character, line, display column, as `Supdatepos` keeps it),
# the error flags, and three function sets: memory files (`Sopenmem`), strings (`Sopen_string`)
# and a Julia `IO` (`Sopen_julia_io`, in place of the OS file functions).
#
# DIVERGES, the representation: a C pointer into a buffer is an INDEX into the stream's byte vector
# `mem` (`buffer == 0` for upstream's NULL buffer); the function table is `functions`, an enum over
# the function sets, and `handle` their record, where upstream holds function pointers and a
# `void *`; the open set (`Sfilterfunctions`, STREAMX) takes its callbacks from an `AbstractSfilter` in `filter`, and
# `Sset_filter` links a filter to the stream it filters (`upstream`, `downstream`). A stream's lock is `mutex` and `locks`
# (`Slock`, `SLOCK`), its locale a snapshot in `locale` (`Ssetlocale`). Formatted output (`Svfprintf`, `Sfprintf` and the other
# functions of pl-stream.c's PRINTF section) is ported as of STREAM2-F, over a typed argument vector (`SvaArg`). Since R2's S1: the stream's `context` (an index into the
# database's table of the streams Prolog knows, 0: none) and `erased` (closed while a reference is
# held), reference counting (`Sacquire`, `Srelease`), `Sopen_file`, the BOM (`ScheckBOM`,
# `SwriteBOM`) and `Ssize`.

# PORT: SWI-Stream.h EOF
"End of file, as the character functions return it (SWI-Stream.h)."
const EOF = -1
# PORT: SWI-Stream.h SIO_BUFSIZE
"The default buffer size (SWI-Stream.h)."
const SIO_BUFSIZE = 4096
# PORT: SWI-Stream.h SIO_MAGIC
"An open stream's magic number (SWI-Stream.h)."
const SIO_MAGIC = 7212677
# PORT: SWI-Stream.h SIO_CMAGIC
"A closed stream's magic number (SWI-Stream.h)."
const SIO_CMAGIC = 42
# PORT: pl-stream.c UNDO_SIZE
"The push-back area before a stream's buffer: `ROUND(PL_MB_LEN_MAX, sizeof(wchar_t))` (pl-stream.c)."
const UNDO_SIZE = 16

# PORT: SWI-Stream.h SIO_FBUF
"Full buffering (SWI-Stream.h)."
const SIO_FBUF = UInt32(1) << 0
# PORT: SWI-Stream.h SIO_LBUF
"Line buffering (SWI-Stream.h)."
const SIO_LBUF = UInt32(1) << 1
# PORT: SWI-Stream.h SIO_NBUF
"No buffering (SWI-Stream.h)."
const SIO_NBUF = UInt32(1) << 2
# PORT: SWI-Stream.h SIO_FEOF
"End of file seen (SWI-Stream.h)."
const SIO_FEOF = UInt32(1) << 3
# PORT: SWI-Stream.h SIO_FERR
"An error occurred (SWI-Stream.h)."
const SIO_FERR = UInt32(1) << 4
# PORT: SWI-Stream.h SIO_USERBUF
"The buffer is the user's (SWI-Stream.h)."
const SIO_USERBUF = UInt32(1) << 5
# PORT: SWI-Stream.h SIO_INPUT
"An input stream (SWI-Stream.h)."
const SIO_INPUT = UInt32(1) << 6
# PORT: SWI-Stream.h SIO_OUTPUT
"An output stream (SWI-Stream.h)."
const SIO_OUTPUT = UInt32(1) << 7
# PORT: SWI-Stream.h SIO_NOLINENO
"The line number is void (SWI-Stream.h)."
const SIO_NOLINENO = UInt32(1) << 8
# PORT: SWI-Stream.h SIO_NOLINEPOS
"The line position is void (SWI-Stream.h)."
const SIO_NOLINEPOS = UInt32(1) << 9
# PORT: SWI-Stream.h SIO_FILE
"Stream flag: refers to an OS file (SWI-Stream.h)."
const SIO_FILE = UInt32(1) << 12
# PORT: SWI-Stream.h SIO_NOCLOSE
"Stream flag: do not close on abort (SWI-Stream.h)."
const SIO_NOCLOSE = UInt32(1) << 18
# PORT: SWI-Stream.h SIO_ISATTY
"Stream flag: the stream is a tty (SWI-Stream.h)."
const SIO_ISATTY = UInt32(1) << 21

# PORT: SWI-Stream.h SIO_STATIC
"The stream is in static memory (SWI-Stream.h)."
const SIO_STATIC = UInt32(1) << 10
# PORT: SWI-Stream.h SIO_RECORDPOS
"Maintain the position (SWI-Stream.h)."
const SIO_RECORDPOS = UInt32(1) << 11
# PORT: SWI-Stream.h SIO_NOERROR
"Ignore write errors (SWI-Stream.h): the stream property `write_errors(ignore)`."
const SIO_NOERROR = UInt32(1) << 13
# PORT: SWI-Stream.h SIO_NOFEOF
"Do not set `SIO_FEOF` (SWI-Stream.h)."
const SIO_NOFEOF = UInt32(1) << 14
# PORT: SWI-Stream.h SIO_TEXT
"Text-mode operation (SWI-Stream.h)."
const SIO_TEXT = UInt32(1) << 15
# PORT: SWI-Stream.h SIO_APPEND
"Opened in append mode (SWI-Stream.h)."
const SIO_APPEND = UInt32(1) << 19
# PORT: SWI-Stream.h SIO_UPDATE
"Opened in update mode (SWI-Stream.h)."
const SIO_UPDATE = UInt32(1) << 20
# PORT: SWI-Stream.h SIO_BOM
"A BOM was detected or written (SWI-Stream.h)."
const SIO_BOM = UInt32(1) << 30
# PORT: pl-stream.c SIO_STDIO
"The flags every standard stream has (pl-stream.c)."
const SIO_STDIO = SIO_FILE | SIO_STATIC | SIO_NOCLOSE | SIO_ISATTY | SIO_TEXT
# PORT: SWI-Stream.h SIO_FEOF2
"An attempt to read past the end of file (SWI-Stream.h)."
const SIO_FEOF2 = UInt32(1) << 16
# PORT: SWI-Stream.h SIO_FEOF2ERR
"Reading past the end of file is an error (`Sfpasteof`) (SWI-Stream.h)."
const SIO_FEOF2ERR = UInt32(1) << 17
# PORT: SWI-Stream.h SIO_CLOSING
"The stream is being closed (SWI-Stream.h)."
const SIO_CLOSING = UInt32(1) << 22
# PORT: SWI-Stream.h SIO_TRYLOCK
"Used by `PL_get_stream_from_blob` (SWI-Stream.h): the same bit as `SIO_CLOSING`."
const SIO_TRYLOCK = SIO_CLOSING
# PORT: SWI-Stream.h SIO_TIMEOUT
"A timeout occurred (SWI-Stream.h)."
const SIO_TIMEOUT = UInt32(1) << 23
# PORT: SWI-Stream.h SIO_NOMUTEX
"No multi-threaded access (SWI-Stream.h)."
const SIO_NOMUTEX = UInt32(1) << 24
# PORT: SWI-Stream.h SIO_WARN
"A warning is pending (SWI-Stream.h)."
const SIO_WARN = UInt32(1) << 26
# PORT: SWI-Stream.h SIO_RAW
"A terminal stream is in raw mode (SWI-Stream.h)."
const SIO_RAW = UInt32(1) << 27
# PORT: SWI-Stream.h SIO_REPXML
"An unrepresentable character is written as an XML entity (SWI-Stream.h)."
const SIO_REPXML = UInt32(1) << 28
# PORT: SWI-Stream.h SIO_REPPL
"An unrepresentable character is written as `\\x<hex>\\` (SWI-Stream.h)."
const SIO_REPPL = UInt32(1) << 29
# PORT: SWI-Stream.h SIO_REPPLU
"An unrepresentable character is written as `\\uXXXX` (SWI-Stream.h)."
const SIO_REPPLU = UInt32(1) << 31

# PORT: SWI-Stream.h SIO_NL_POSIX
"Newlines as `\\n` (SWI-Stream.h)."
const SIO_NL_POSIX = 0
# PORT: pl-stream.c CRLF_MAPPING
"Whether a new stream writes a newline as CR LF: on Windows only (pl-stream.c)."
const CRLF_MAPPING = Sys.iswindows()
# PORT: SWI-Stream.h SIO_NL_DOS
"Newlines as `\\r\\n` (SWI-Stream.h)."
const SIO_NL_DOS = 1
# PORT: SWI-Stream.h SIO_NL_DETECT
"Detect the newline mode (SWI-Stream.h)."
const SIO_NL_DETECT = 3

# PORT: SWI-Stream.h SIO_SEEK_SET
"Seek from the start (SWI-Stream.h)."
const SIO_SEEK_SET = 0
# PORT: SWI-Stream.h SIO_SEEK_CUR
"Seek from the current position (SWI-Stream.h)."
const SIO_SEEK_CUR = 1
# PORT: SWI-Stream.h SIO_SEEK_END
"Seek from the end (SWI-Stream.h)."
const SIO_SEEK_END = 2

# PORT: SWI-Stream.h SIO_GETSIZE
"`control` action: get the size of the underlying object; `arg` is a `Ref{Int64}` (SWI-Stream.h)."
const SIO_GETSIZE = 1
# PORT: SWI-Stream.h SIO_GETFILENO
"`control` action: get the underlying file (if any); `arg` is a `Ref{Int}` (SWI-Stream.h)."
const SIO_GETFILENO = 2
# PORT: SWI-Stream.h SIO_SETENCODING
"`control` action: modify the encoding of the stream; `arg` is a `Ref{IOENC}` holding the new one (SWI-Stream.h)."
const SIO_SETENCODING = 3
# PORT: SWI-Stream.h SIO_FLUSHOUTPUT
"`control` action: flush the output (SWI-Stream.h)."
const SIO_FLUSHOUTPUT = 4
# PORT: SWI-Stream.h SIO_LASTERROR
"`control` action: the string holding the last error; `arg` is a `Ref{Union{Nothing, String}}` (SWI-Stream.h)."
const SIO_LASTERROR = 5
# PORT: SWI-Stream.h SIO_GETPENDING
"`control` action: get the number of pending bytes; `arg` is a `Ref{Int}` (SWI-Stream.h)."
const SIO_GETPENDING = 7
# PORT: SWI-Stream.h SIO_GETREPOSITION
"`control` action: test if the stream is repositionable (SWI-Stream.h)."
const SIO_GETREPOSITION = 8

# ORIGINAL: what `S_control` answers for a function set that has no `control` function (upstream's NULL pointer, which
# every caller tests: `if (s->functions->control)`): a value no real control function returns.
"The answer of `S_control` for a stream whose function set has no `control` function."
const SCONTROL_NONE = Int(typemin(Int32))

# PORT: SWI-Stream.h SIO_CLOSE_TRYLOCK
"`Sgcclose` flag: fail if the stream cannot be locked (SWI-Stream.h)."
const SIO_CLOSE_TRYLOCK = 1
# PORT: SWI-Stream.h SIO_CLOSE_FORCE
"`Sgcclose` flag: close regardless of the lock (SWI-Stream.h)."
const SIO_CLOSE_FORCE = 2
# PORT: pl-stream.c SIO_CLOSE_GC
"`S__close` flag: the close is the garbage collector's, an error is not reported (pl-stream.c; internal)."
const SIO_CLOSE_GC = 4

# PORT: SWI-Stream.h IOENC
"A stream's character encoding (SWI-Stream.h)."
@enum IOENC::UInt8 begin
    ENC_UNKNOWN = 0
    ENC_OCTET
    ENC_ASCII
    ENC_ISO_LATIN_1
    ENC_ANSI
    ENC_UTF8
    ENC_UTF16BE
    ENC_UTF16LE
    ENC_WCHAR
end

# PORT: SWI-Stream.h Sunicode_atoms_t
"A stream's policy for unquoted atoms with non-ASCII text (SWI-Stream.h)."
@enum Sunicode_atoms_t::UInt8 begin
    S_UATOMS_ACCEPT = 0
    S_UATOMS_NFC
    S_UATOMS_ERROR
    S_UATOMS_REJECT
end

# PORT: SWI-Stream.h io_position as IOPOS
# DIVERGES: no `reserved` field.
"A stream's position: byte, character, line and display column (SWI-Stream.h `IOPOS`)."
mutable struct IOPOS
    byteno::Int64           # byte-position in file
    charno::Int64           # character position in file
    lineno::Int             # lineno in file
    linepos::Int            # position in line
    esc_state::Int          # ANSI escape sequence state
end
IOPOS() = IOPOS(0, 0, 0, 0, 0)

# PORT: SWI-Stream.h io_functions as IOFUNCTIONS
# DIVERGES: the function set's name, where upstream holds its function pointers; `S_read`,
# `S_write`, `S_seek64`, `S_close` and `S_control` dispatch on it. `Snullfunctions` is `nullFunctions` of pl-file.c (its four
# functions are `Sread_null`, `Swrite_null`, `Sseek_null` and `Sclose_null` there).
"Which function set a stream reads, writes, seeks and closes with (SWI-Stream.h `IOFUNCTIONS`)."
@enum IOFUNCTIONS::UInt8 begin
    Smemfunctions
    Sstringfunctions
    Siofunctions
    Sstderrfunctions       # pl-file.c's: write to the stream it copies and flush it (R2 TOP1b F)
    Snullfunctions         # pl-file.c's `nullFunctions` (open_null_stream/1): write is a no-op, read is end of file
    Sbufferfunctions       # pl-stream.c's: an output buffer that cannot grow (`Sopen_buffer`)
    Sfilterfunctions       # the functions an `AbstractSfilter` supplies (filter streams: zlib, hash, prolog streams; STREAMX)
end

# PORT: pl-stream.c memfile
# DIVERGES: `buffer` is a byte vector (`nothing` for NULL), `bufferp` and `sizep` references the
# caller passed, where upstream holds pointers to the caller's variables.
"A memory file's state (pl-stream.c `memfile`)."
mutable struct memfile
    here::Int                                          # `here' location
    size::Int                                          # size of buffer
    sizep::Union{Nothing, Base.RefValue{Int}}          # pointer to size
    allocated::Int                                     # allocated size
    buffer::Union{Nothing, Vector{UInt8}}              # allocated buffer
    bufferp::Base.RefValue{Union{Nothing, Vector{UInt8}}}  # Write-back location
    malloced::Bool                                     # malloc() maintained
    free_on_close::Bool                                # free allocated buffer on close
end

# ORIGINAL: the handle of `Siofunctions` — a Julia IO in place of the OS file descriptor: a file or
# a buffer, and since R1e's write/1 family a terminal or a pipe, what a process's stdin, stdout and
# stderr are (four concrete types: a call on the field splits, no dynamic dispatch).
"A Julia IO that a stream reads from or writes to (the handle of `Siofunctions`)."
mutable struct Sjulia_io
    io::Union{IOStream, IOBuffer, Base.TTY, Base.PipeEndpoint}
    close_io::Bool                                     # close the IO with the stream
    proc::Union{Nothing, Cint, Base.Process}           # the child of `Sopen_pipe` (`popen`): its pid, on Windows Julia's process
    may_block::Int8                                    # `S__may_block`: 0 a regular file, 1 not one, -1 not asked yet
end
Sjulia_io(
    io::Union{IOStream, IOBuffer, Base.TTY, Base.PipeEndpoint}, close_io::Bool,
    proc::Union{Nothing, Cint, Base.Process}=nothing
) = Sjulia_io(io, close_io, proc, Int8(-1))

# ORIGINAL (STREAMX): upstream's `io_functions` (SWI-Stream.h:181-188: six C function pointers that take the stream's `handle`) is
# open: the C packages (zlib4pl.c, hash_stream.c, prolog_stream.c) each bring their own. The kernel's sets are the closed enum
# `IOFUNCTIONS` and the record in `handle`; the open set is `Sfilterfunctions`, whose record is an `AbstractSfilter` that the stream
# holds in `IOSTREAM.filter` (a `Base.RefValue{AbstractSfilter}`, a concrete type: `field_type_ok`, test/static_analysis_gates.jl:131,
# allows a Union of at most four concrete types and `handle` already has four). An implementation defines the methods below on its own
# type, as a package defines its `IOFUNCTIONS`; a method it does not define is the NULL pointer. DIVERGES: the callbacks take the
# array and the index (`mem`, `from`) where C takes a `char *`; `control`'s `arg` is a typed `Ref`, never a `void *`.
"The record of a stream over the functions `Sfilterfunctions`: a filter (zlib, hash) or a stream the caller supplies the functions of."
abstract type AbstractSfilter end

# ORIGINAL: the record of a filter is an open set (each package adds its own), as upstream calls these through function
# pointers. `@max_methods 1` keeps the call on an `AbstractSfilter` one dynamic call: inference does not walk into the
# methods of one record type with its engine type left free.
Base.Experimental.@max_methods 1 function Sfilter_read end
Base.Experimental.@max_methods 1 function Sfilter_write end
Base.Experimental.@max_methods 1 function Sfilter_close end
Base.Experimental.@max_methods 1 function Sfilter_control end
Base.Experimental.@max_methods 1 function Sfilter_seek_slots end
Base.Experimental.@max_methods 1 function Sfilter_seek64 end

# PORT: SWI-Stream.h Sread_function as Sfilter_read
# (the default: a filter without a read function is never read)
"Read up to `size` bytes into `mem` at `from`: the count, 0 at end of file, -1 on error. Default -1."
Sfilter_read(::AbstractSfilter, ::Vector{UInt8}, ::Int, ::Int)::Int = -1

# PORT: SWI-Stream.h Swrite_function as Sfilter_write
# (the default: a filter without a write function is never written)
"Write the `size` bytes of `mem` from `from`: the count, -1 on error. Default -1."
Sfilter_write(::AbstractSfilter, ::Vector{UInt8}, ::Int, ::Int)::Int = -1

# PORT: SWI-Stream.h Sclose_function as Sfilter_close
# (the default: a NULL `close` closes nothing, as `S_close_wrapped` of `Sstderrfunctions`)
"Close the filter's context: 0, or -1 on error. Default 0."
Sfilter_close(::AbstractSfilter)::Int = 0

# The default of `Scontrol_function` (SWI-Stream.h; the marker is on `S_control` below): a NULL `control`.
"Control the filter (`op` is one of the `SIO_*` actions): 0 if handled, -1 if not; `SCONTROL_NONE` (the default) is a NULL `control`."
Sfilter_control(::AbstractSfilter, ::Int, _)::Int = SCONTROL_NONE

# ORIGINAL (S13FSEEK): upstream tests the two function pointers `seek` and `seek64` of a set each by itself; a filter says here
# which of them it has. A filter that has either defines `Sfilter_seek64`.
"The bit of `Sfilter_seek_slots` that says the functions have `seek`."
const SSLOT_SEEK = 1
"The bit of `Sfilter_seek_slots` that says the functions have `seek64`."
const SSLOT_SEEK64 = 2

# ORIGINAL (S13FSEEK): `functions->seek != NULL` and `functions->seek64 != NULL` (see above).
"Which seek functions the filter has: `SSLOT_SEEK`, `SSLOT_SEEK64`, both, or 0 (the default: both NULL)."
Sfilter_seek_slots(::AbstractSfilter)::Int = 0

# PORT: SWI-Stream.h Sseek64_function as Sfilter_seek64
# (one method stands for both slots: `long` is `int64_t` here, so `seek` and `seek64` take the same position.
# The default is a filter with neither)
# DIVERGES: upstream's function returns the position and leaves the reason of a failure in the global `errno`; here
# both are returned.
"Seek the filter to `pos` as `whence` (`SIO_SEEK_*`) says: the new position and 0, or -1 and the errno. Default -1 and ESPIPE."
Sfilter_seek64(::AbstractSfilter, ::Int64, ::Int)::Tuple{Int64, Int} = (Int64(-1), ESPIPE)

# ORIGINAL (R2 TOP1b E): `PL_local_data{T}` is defined AFTER this file (it holds `IOSTREAM`s); the abstract supertype is all
# this file can say of an engine. A wrapped stream names its engine by a number into a table the database owns
# (`PL_global_data.ld_table`). DIVERGES: upstream's callbacks find the engine of the running thread (pl-global.h `LD`).
"The supertype of `PL_local_data{T}` (src/pl-global.jl): the type a stream's registered local data is held under."
abstract type AbstractLocalData end

# ORIGINAL: every engine that wraps its streams adds here while others read from theirs, so each access takes `lock`, under
# which no other is taken; upstream's callbacks look nothing up. A copy of a database gets a table and a lock of its own.
"The table of registered local data (`PL_global_data.ld_table`): an entry is a wrapped stream's engine, `nothing` once free."
struct LDTable <: AbstractVector{Union{Nothing, AbstractLocalData}}
    entries::Vector{Union{Nothing, AbstractLocalData}}
    lock::ReentrantLock
end
LDTable() = LDTable(Union{Nothing, AbstractLocalData}[], ReentrantLock())
LDTable(entries::Vector) = LDTable(entries, ReentrantLock())
Base.size(t::LDTable) = @lock t.lock size(t.entries)
Base.getindex(t::LDTable, i::Int) = @lock t.lock t.entries[i]
function Base.setindex!(t::LDTable, ld::Union{Nothing, AbstractLocalData}, i::Int)::LDTable
    @lock t.lock (t.entries[i] = ld)
    return t
end
function Base.deepcopy_internal(t::LDTable, stay::IdDict)::LDTable
    haskey(stay, t) && return stay[t]::LDTable
    y = LDTable()
    stay[t] = y
    for x in @lock(t.lock, copy(t.entries))
        # a dynamic call, as in the copy of a `module_blocks` (src/pl-incl.jl)
        push!(
            y.entries,
            Base.invokelatest(
                Base.deepcopy_internal, x, stay
            )::Union{Nothing, AbstractLocalData}
        )
    end
    return y
end

# ORIGINAL: the C's lists of records linked by `next` that no lock guards (libedit4pl.c `el_clist`, pdt_console.c `consoles`): a thread
# that walks one while another links a record at its head or unlinks one stays on it. A vector whose elements move is not safe for
# that, so `items` is never changed once it is stored: a change makes a new one (under `lock`, a leaf), a walk keeps the one it began with.
"Records of a package, newest first, read without a lock while a thread adds or takes one out."
mutable struct shared_list <: AbstractVector{AbstractSfilter}
    @atomic items::Vector{AbstractSfilter}
    const lock::ReentrantLock
end
shared_list() = shared_list(AbstractSfilter[], ReentrantLock())
Base.size(l::shared_list) = size(@atomic :acquire l.items)
Base.getindex(l::shared_list, i::Int) = (@atomic :acquire l.items)[i]
Base.iterate(l::shared_list) = iterate(l, (@atomic(:acquire, l.items), 1))
function Base.iterate(::shared_list, state::Tuple{Vector{AbstractSfilter}, Int})
    items, i = state
    return i <= length(items) ? (items[i], (items, i + 1)) : nothing
end
function Base.pushfirst!(l::shared_list, x::AbstractSfilter)::shared_list
    @lock l.lock begin
        old = @atomic :acquire l.items
        @atomic :release l.items = AbstractSfilter[x; old]
    end
    return l
end
"Take the record `x` out of the list, if it is there."
function Base.delete!(l::shared_list, x::AbstractSfilter)::shared_list
    @lock l.lock begin
        old = @atomic :acquire l.items
        @atomic :release l.items = filter(y -> y !== x, old)
    end
    return l
end
function Base.empty!(l::shared_list)::shared_list
    @lock l.lock (@atomic :release l.items = AbstractSfilter[])
    return l
end
function Base.deepcopy_internal(l::shared_list, stay::IdDict)::shared_list
    haskey(stay, l) && return stay[l]::shared_list
    y = shared_list()
    stay[l] = y
    items = @atomic :acquire l.items
    # a dynamic call, as in the copy of a `module_blocks` (src/pl-incl.jl)
    @atomic :release y.items =
        Base.invokelatest(Base.deepcopy_internal, items, stay)::Vector{AbstractSfilter}
    return y
end

# ORIGINAL: the kernel's counterpart of upstream's `GET_LD` (the thread's `LD` is found by number, see the comment above).
"Register `ld` in the table `tbl` (the first free entry, else a new one): its number."
function registerLocalData!(tbl::LDTable, ld::AbstractLocalData)::Int
    @lock tbl.lock begin                                    # two engines that register get two numbers
        i = findfirst(isnothing, tbl.entries)
        if i === nothing
            push!(tbl.entries, ld)
            return length(tbl.entries)
        end
        tbl.entries[i] = ld
        return i
    end
end

"Free the entry `i` of the table `tbl` (the stream that held it was closed)."
function unregisterLocalData!(tbl::LDTable, i::Int)::Nothing
    @lock tbl.lock if 1 <= i <= length(tbl.entries)
        tbl.entries[i] = nothing
    end
    return nothing
end

# PORT: pl-file.c wrappedIO
# (swipl-devel cbf4e189, src/os/pl-file.c:5970-5977)
# DIVERGES: the wrapped stream keeps its own `handle` and `functions` (upstream replaces both with the record and a
# function block that holds the originals): the record is `IOSTREAM.wrapped`, the originals stay where they were, so
# nothing that reads `handle` or `functions` (`file_name`, `Ssize`, `isStringStream`) changes. `functions` is not a
# function block but `user_read`: whether the replacement of `read` is `Sread_user` (the one use, set_prolog_IO/3; the
# `write` replacement is never given). `wrapped_stream` is the stream whose `wrapped` this is (S_read and S_close
# have it). `ld` is the number of the registered local data (see `AbstractLocalData`), `table` the database's.
# The record with `user_read` false is also the port of `GD->os.iofunctions`, the block pl-os.c `ResetTty` gives the standard
# streams (`IOSTREAM.iofunctions`): its read is `Sread_terminal` for the engine that called `ResetTty`, held in a table of
# its own (no entry of `gd.ld_table`: the streams are that engine's and are not closed).
"What `wrapIO` records about a stream it wrapped (pl-file.c `wrappedIO`)."
mutable struct wrappedIO
    table::LDTable                      # PL_global_data.ld_table: where `ld` is looked up
    ld::Int                             # the registered local data of the engine the read prompts for
    user_read::Bool                     # functions.read == Sread_user
    saved_flags::UInt32                 # SIO_flags we must restore
end

# The pending exception of an IOSTREAM (pl-stream.c: its `record_t exception` field).
# `record_t` is `record{T}` (src/pl-incl.jl), defined after this file and parametrised by the term type: the stream holds
# it behind this supertype, and `StreamException{T}` (src/os/pl-file.jl, the one subtype) wraps the record.
"The pending exception of a stream (`IOSTREAM.exception`): upstream's `record_t`, whose one subtype is `StreamException{T}` (src/os/pl-file.jl)."
abstract type AbstractStreamException end

# The `void *closure` of a stream's `close_hook` (pl-stream.c `io_stream.closure`): upstream's pointer is any object; here
# it is an instance of a subtype of this abstract type (a caller's own struct), held in `IOSTREAM.closure` behind a
# `Base.RefValue` as `filter` and `exception` are (a concrete field type: `field_type_ok`).
"The closure of a stream's close hook (`IOSTREAM.closure`): a caller's struct, handed to `close_hook` when the stream closes."
abstract type AbstractCloseClosure end

# PORT: pl-locale.h PL_locale as PL_locale
# DIVERGES: a stream's locale is its three strings and the number of the locale object (`serial`, the index in
# `gd.locale.refs`; 0 for a locale without object), from which `stream_property/2` finds the object. `grouping` is
# upstream's `char*`: the group sizes, ended by 0 (`CHAR_MAX`: no more groups), `nothing` for NULL. It is the
# snapshot of a locale object (`PL_locale_rec`, src/pl-global.jl, defined after the stream and parametric) that a
# stream holds; upstream's stream shares the object. format/2 reads the object by its number (`_stream_locale`, src/os/pl-locale.jl), so
# the snapshot's own strings are read for a locale without object only. `references` is the reference
# count of the object itself, shared with it: a stream counts one reference on its locale, as upstream's does.
"The part of a `PL_locale` that format/2 reads: decimal point, thousands separator, grouping (pl-locale.h)."
struct PL_locale
    decimal_point::Union{Nothing, String}
    thousands_sep::Union{Nothing, String}
    grouping::Union{Nothing, Vector{Int}}
    serial::Int
    references::Threads.Atomic{Int}
end

# ORIGINAL: the count of the locales with no object behind them: nothing counts on it.
# The `references` of a `PL_locale` whose `serial` is 0.
const NO_LOCALE_REFERENCES = Threads.Atomic{Int}(0)

# ORIGINAL: a locale with no object behind it (format/2's own locales): serial 0.
PL_locale(
    decimal_point::Union{Nothing, String}, thousands_sep::Union{Nothing, String},
    grouping::Union{Nothing, Vector{Int}}
) = PL_locale(decimal_point, thousands_sep, grouping, 0, NO_LOCALE_REFERENCES)

# PORT: pl-mutex.h recursiveMutex
# DIVERGES: the pthread mutex is a `ReentrantLock`, already recursive: the `RECURSIVE_MUTEXES` form of the struct (the lock alone, no
# `owner` or `count`). The lock is not constant: `recursiveMutexInit` makes a new one. Declared here, before `IOSTREAM` (the
# field `mutex`); its operations are in src/pl-thread.jl.
"A recursive mutex (pl-mutex.h `recursiveMutex`): the lock."
mutable struct recursiveMutex
    lock::ReentrantLock
end
recursiveMutex() = recursiveMutex(ReentrantLock())

# PORT: SWI-Stream.h io_stream as IOSTREAM
# DIVERGES: see the file's header — the buffer pointers are indices into `mem`, `functions` names a
# function set (`filter` holds the callbacks of `Sfilterfunctions`, where upstream's `functions` and `handle` are
# the pointer table and the context); the struct holds fields for the parts that have code. `context` is upstream's `void
# *context` (pl-file.c's `stream_context`): an index into the database's stream table
# (`PL_global_data.stream_table`) instead of a pointer to a record, 0 for NULL.
# DIVERGES (S13AY): `ld` is the engine that registered the stream (`getStreamContext`), `nothing` for none: the close hook of
# pl-file.c (`freeStream`) reaches the engine through the thread-local GLOBAL_LD (`GET_LD`), which the kernel does not bind in an
# ordinary query (src/pl-thread.jl), so the stream carries it. Typed by the abstract supertype: this file is before `PL_local_data`.
"A stream (SWI-Stream.h `IOSTREAM`)."
mutable struct IOSTREAM
    mem::Vector{UInt8}                  # the memory `buffer`, `unbuffer`, `bufp`, `limitp` index
    bufp::Int                           # `here'
    limitp::Int                         # read/write limit
    buffer::Int                         # the buffer (0: none)
    unbuffer::Int                       # Sungetc buffer
    lastc::Int                          # last character written
    magic::Int                          # magic number SIO_MAGIC
    bufsize::Int                        # size of the buffer
    flags::UInt32                       # Status flags
    posbuf::IOPOS                       # location in file
    position::Union{Nothing, IOPOS}     # pointer to above
    handle::Union{Nothing, memfile, IOSTREAM, Sjulia_io}  # function's handle
    functions::IOFUNCTIONS              # open/close/read/write/seek
    encoding::IOENC                     # character encoding used
    const references::Threads.Atomic{Int}  # Reference-count
    newline::Int                        # Newline mode
    io_errno::Int                       # Save errno value
    message::Union{Nothing, String}     # error/warning message
    unicode_atoms::Sunicode_atoms_t     # per-stream atom-content policy
    context::Int                        # the stream's entry in the database's stream table (0: none)
    erased::Bool                        # closed while a reference is held
    encoding_errors::Bool               # Decoding errors raise an exception (10.1.21)
    wrapped::Union{Nothing, wrappedIO}  # what wrapIO() replaced the read of (pl-file.c: `handle` is the wrappedIO)
    timeout::Int                        # timeout (milliseconds) for read operations (-1: none): set by Sset_timeout, waited on by S__wait
    upstream::Union{Nothing, IOSTREAM}  # stream providing our input (the filter on this stream; SWI-Stream.h)
    downstream::Union{Nothing, IOSTREAM}  # stream providing our output (the stream this filter filters)
    tty_size::Int32                     # the console's size, `(cols<<16) + rows` (`Ssetttysize`)
    close_hook::Union{Nothing, Base.RefValue{Function}} # called with `closure` when the stream is closed (`run_close_hooks`)
    closure::Union{Nothing, Base.RefValue{AbstractCloseClosure}}  # the argument of `close_hook` (`nothing`: a NULL closure)
    filter::Union{Nothing, Base.RefValue{AbstractSfilter}}  # the functions and context of a `Sfilterfunctions` stream
    fileno::Int                         # the cached file number (`Sfileno`), -1: none
    exception::Union{Nothing, Base.RefValue{AbstractStreamException}}  # the recorded exception (`Sset_exception`)
    locks::Int                          # lock count (`S__lock`)
    ld::Union{Nothing, AbstractLocalData}  # the engine that registered the stream (`getStreamContext`), for the close hook `freeStream`
    locale::Union{Nothing, PL_locale}   # the stream's locale (`s->locale`; `nothing`: NULL), a snapshot, see PL_locale
    mbstate::Union{Nothing, Vector{UInt8}}  # ENC_ANSI conversion state (`s->mbstate`; `nothing`: NULL), the bytes of a `mbstate_t`
    tee::Union{Nothing, IOSTREAM}      # the stream that gets a copy of what `Sputcode`/`Sgetcode` move (`s->tee`; protocol/1)
    iofunctions::Union{Nothing, wrappedIO}  # `GD->os.iofunctions` where the stream's `functions` is that block (pl-os.c ResetTty): its read is `Sread_terminal`
    mutex::Union{Nothing, recursiveMutex}   # the stream's lock (`s->mutex`; `nothing`: NULL, a stream made with SIO_NOMUTEX)
    IOSTREAM() = new(
        UInt8[], 0, 0, 0, 0, EOF, 0, 0, UInt32(0), IOPOS(), nothing, nothing,
        Smemfunctions,
        ENC_UNKNOWN, Threads.Atomic{Int}(0), SIO_NL_POSIX, 0, nothing, S_UATOMS_ACCEPT,
        0, false, false,
        nothing,
        -1, nothing, nothing, Int32(0), nothing, nothing, nothing, -1, nothing, 0,
        nothing, nothing, nothing, nothing, nothing, nothing
    )
end

# ── the function sets ───────────────────────────────────────────────────────────────────────────
# What upstream's `(*s->functions->read)(s->handle, buf, size)` and the other calls through the
# table do: the function of the stream's set, on its handle. `from` is an index into `mem`.

"Read up to `size` bytes into `mem` at `from`: the count, 0 at end of file, -1 on error."
function S_read(s::IOSTREAM, mem::Vector{UInt8}, from::Int, size::Int)::Int
    w = s.wrapped
    (w !== nothing && w.user_read) || (w = s.iofunctions)   # else the terminal's read (pl-os.c ResetTty)
    if w !== nothing
        return Sread_user(w.table[w.ld], s, w, mem, from, size)::Int   # (the barrier: src/os/pl-file.jl `Sread_user`)
    end
    return S_read_wrapped(s, mem, from, size)
end

"Read as the stream's own function set does, the one a wrapper (pl-file.c `wrapIO`) calls as `wrapped_functions->read`."
function S_read_wrapped(s::IOSTREAM, mem::Vector{UInt8}, from::Int, size::Int)::Int
    h = s.handle
    s.functions == Smemfunctions && h isa memfile &&
        return Sread_memfile(h, mem, from, size)
    if s.functions == Siofunctions && h isa Sjulia_io
        h.io isa Base.TTY && return Sread_tty(h, mem, from, size, s)     # (`Sttyfunctions`)
        return Sread_julia_io(h, mem, from, size, s)
    end
    s.functions == Snullfunctions && return Sread_null(mem, from, size)
    s.functions == Sfilterfunctions && return Sread_filter(s, mem, from, size)
    return Sread_string(s, mem, from, size)
end

"Write the `size` bytes of `mem` from `from`: the count, -1 on error."
function S_write(s::IOSTREAM, mem::Vector{UInt8}, from::Int, size::Int)::Int
    h = s.handle
    s.functions == Smemfunctions && h isa memfile &&
        return Swrite_memfile(h, mem, from, size)
    if s.functions == Siofunctions && h isa Sjulia_io
        h.io isa Base.TTY && return Swrite_tty(h, mem, from, size, s)     # (`Sttyfunctions`)
        return Swrite_julia_io(h, mem, from, size, s)
    end
    s.functions == Sstderrfunctions && h isa IOSTREAM &&
        return Swrite_stderr(h, mem, from, size)
    s.functions == Snullfunctions && return Swrite_null(mem, from, size)
    s.functions == Sbufferfunctions && h === nothing &&
        return Swrite_buffer(h, mem, from, size)
    s.functions == Sfilterfunctions && return Swrite_filter(s, mem, from, size)
    return Swrite_string(s, mem, from, size)
end

"Close the stream's handle: 0, or -1 on error."
function S_close(s::IOSTREAM)::Int
    w = s.wrapped
    w === nothing || return closeWrappedIO(s, w)
    return S_close_wrapped(s)
end

"Close as the stream's own function set does, the one a wrapper (pl-file.c `closeWrappedIO`) calls as `wrapped_functions->close`."
function S_close_wrapped(s::IOSTREAM)::Int
    h = s.handle
    s.functions == Smemfunctions && h isa memfile && return Sclose_memfile(h)
    s.functions == Siofunctions && h isa Sjulia_io &&
        return if h.proc !== nothing
            Sclose_pipe(h)                                      # Spipefunctions.close
        elseif h.io isa Base.TTY
            Sclose_tty(h)
        else
            Sclose_julia_io(h)
        end
    s.functions == Sstderrfunctions && return 0                 # (`close` is NULL)
    s.functions == Snullfunctions && return Sclose_null()
    s.functions == Sbufferfunctions && return 0                 # (`close` is NULL)
    s.functions == Sfilterfunctions && return Sclose_filter(s)
    h isa IOSTREAM && return Sclose_string(h)
    return -1
end

# ORIGINAL (STREAMX): the three barrier functions below are where the open set's indirect call is, the kernel's counterpart of
# `(*s->functions->read)(s->handle, ...)`; the call is one runtime dispatch on the `AbstractSfilter` in `s.filter` (the JET
# gate's `JET_DISPATCH_ALLOWED`, test/static_analysis_manifest.jl).
"Read through the filter functions of `s` (`Sfilterfunctions`): the count, 0 at end of file, -1 on error."
function Sread_filter(s::IOSTREAM, mem::Vector{UInt8}, from::Int, size::Int)::Int
    f = s.filter
    f === nothing && return -1
    return Sfilter_read(f[], mem, from, size)::Int
end

"Write through the filter functions of `s` (`Sfilterfunctions`): the count, -1 on error."
function Swrite_filter(s::IOSTREAM, mem::Vector{UInt8}, from::Int, size::Int)::Int
    f = s.filter
    f === nothing && return -1
    # (inference barrier, docs/architecture.md "The recursive group")
    return Base.invokelatest(Sfilter_write, f[], mem, from, size)::Int
end

"Close the filter functions of `s` (`Sfilterfunctions`): 0, or -1 on error."
function Sclose_filter(s::IOSTREAM)::Int
    f = s.filter
    f === nothing && return 0
    return Sfilter_close(f[])::Int
end

"Seek through the filter functions of `s` (`Sfilterfunctions`): the new position and 0, or -1 and the errno."
function Sseek_filter(s::IOSTREAM, pos::Int64, whence::Int)::Tuple{Int64, Int}
    f = s.filter
    f === nothing && return (Int64(-1), ESPIPE)
    return Sfilter_seek64(f[], pos, whence)::Tuple{Int64, Int}
end

# ORIGINAL (S13FSEEK): the barrier of the pointer tests, as the four above are of the calls.
"The seek slots of the filter functions of `s` (`Sfilterfunctions`): see `Sfilter_seek_slots`."
function Sseek_slots_filter(s::IOSTREAM)::Int
    f = s.filter
    f === nothing && return 0
    return Sfilter_seek_slots(f[])::Int
end

# PORT: SWI-Stream.h Scontrol_function as S_control
# DIVERGES: upstream tests the function pointer at each call (`if (s->functions->control)`) and calls it with `s->handle`;
# here one function does both: `SCONTROL_NONE` says there is no control function (the string, stderr, null and buffer sets, a
# filter that defines none).
# `@nospecializeinfer`: the call is the one indirect call for every type of `arg`, as upstream's takes a `void *`.
# A wrapped stream's control function is `controlWrappedIO` (pl-file.c `wrapIO`), which answers 0 for a set without one. The variable
# `arg` stands for keeps its first value then (0, no message); upstream's callers read theirs without having set it.
"Call the control function of `s`'s function set with `op` (an `SIO_*` action) and `arg`: its result, or `SCONTROL_NONE`."
Base.@nospecializeinfer function S_control(
    s::IOSTREAM, op::Int, @nospecialize(arg)
)::Int
    if s.wrapped !== nothing
        rc = controlWrappedIO(S_control_wrapped, s, op, arg)
        return rc == SCONTROL_NONE ? 0 : rc             # `wrapped_functions->control` is NULL
    end
    return S_control_wrapped(s, op, arg)
end

"Control as the stream's own function set does, the one a wrapper (pl-file.c `controlWrappedIO`) calls as `wrapped_functions->control`."
Base.@nospecializeinfer function S_control_wrapped(
    s::IOSTREAM, op::Int, @nospecialize(arg)
)::Int
    if s.functions == Sfilterfunctions
        f = s.filter
        f === nothing || return Sfilter_control(f[], op, arg)::Int
        return SCONTROL_NONE
    end
    return S_control_builtin(s, op, arg isa Base.RefValue{Int64} ? arg : nothing)
end

# ORIGINAL: the `control` members of `Sfilefunctions` and `Sttyfunctions` (`Scontrol_file`), `Spipefunctions` (`Scontrol_pipe`) and
# `Smemfunctions` (`Scontrol_memfile`). `arg` is `nothing` for an action that carries no number (an encoding, a message): those
# functions do not look at it then.
"The control function of the kernel's own function sets: 0, -1, or `SCONTROL_NONE` for a set without one."
function S_control_builtin(
    s::IOSTREAM, op::Int, arg::Union{Nothing, Base.RefValue{Int64}}
)::Int
    h = s.handle
    a = arg === nothing ? Ref(Int64(0)) : arg
    if s.functions == Siofunctions && h isa Sjulia_io
        return h.proc === nothing ? Scontrol_file(h, op, a) : Scontrol_pipe(h, op, a)
    elseif s.functions == Smemfunctions && h isa memfile
        rc, errnum = Scontrol_memfile(h, op, a)
        rc == 0 || Base.Libc.errno(errnum)
        return rc
    end
    return SCONTROL_NONE
end

# ── buffers ─────────────────────────────────────────────────────────────────────────────────────

# PORT: pl-stream.c S__setbuf
# DIVERGES: `buffer` is the user's byte vector (`nothing`: allocate one), the indices of the new
# buffer follow from it.
"Give `s` a buffer of `size` bytes (0: `SIO_BUFSIZE`): the user's `buffer`, or a new one (pl-stream.c)."
function S__setbuf(s::IOSTREAM, buffer::Union{Nothing, Vector{UInt8}}, size::Int)::Int
    newflags = s.flags
    size == 0 && (size = SIO_BUFSIZE)
    if (s.flags & SIO_OUTPUT) != 0
        S__removebuf(s) < 0 && return -1
    end
    if buffer !== nothing
        newmem = buffer
        newunbuf = newbuf = 1
        newflags |= SIO_USERBUF
    else
        newmem = Vector{UInt8}(undef, size + UNDO_SIZE)
        newflags &= ~SIO_USERBUF
        newunbuf = 1
        newbuf = newunbuf + UNDO_SIZE
    end
    if (s.flags & SIO_INPUT) != 0
        buffered = s.limitp - s.bufp
        copy = buffered < size ? buffered : size
        if size < buffered                              # seek back over what does not fit
            newpos, errnum = S_seek64(s, Int64(size - buffered), SIO_SEEK_CUR)
            if newpos == -1 && (newflags & SIO_USERBUF) == 0
                S__seterror(s, errnum)
                return -1
            end
        end
        copy > 0 && copyto!(newmem, newbuf, s.mem, s.bufp, copy)
        S__removebuf(s)
        s.mem = newmem
        s.unbuffer = newunbuf
        s.bufp = s.buffer = newbuf
        s.limitp = s.buffer + copy
    else
        s.mem = newmem
        s.unbuffer = newunbuf
        s.bufp = s.buffer = newbuf
        s.limitp = s.buffer + size
    end
    s.bufsize = size
    s.flags = newflags
    return size
end

# PORT: pl-stream.c Ssetbuffer
"Give `s` a buffer of `size` bytes; a user buffer loses its `SIO_USERBUF` mark (pl-stream.c)."
function Ssetbuffer(s::IOSTREAM, buffer::Union{Nothing, Vector{UInt8}}, size::Int)::Nothing
    S__setbuf(s, buffer, size) != -1 && (s.flags &= ~SIO_USERBUF)
    return nothing
end

# PORT: pl-stream.c Ssetlocale
# DIVERGES: the locale is the snapshot `PL_locale` (see there); `acquireLocale` and `releaseLocale` are the two steps on the count
# it shares with its object. The last reference of an object with no blob and no alias is a stream's: nothing can reach the
# object then; the caller frees it (`free_stream_locale`, which needs the database). `new` the locale of `s` already: its strings are taken again, the count
# stays. The old locale is the return value (upstream's `old` out argument).
"Make `new` the locale of `s` (`nothing`: none); the old locale of `s` (pl-stream.c)."
function Ssetlocale(s::IOSTREAM, new::Union{Nothing, PL_locale})::Union{Nothing, PL_locale}
    old = s.locale
    s.locale = new
    if new !== nothing && new.serial != 0
        Threads.atomic_add!(new.references, 1)                  # acquireLocale(new)
    end
    if old !== nothing && old.serial != 0
        Threads.atomic_sub!(old.references, 1)                  # releaseLocale(lo)
    end
    return old
end

# PORT: pl-stream.c Ssetenc
# DIVERGES: the old encoding is not returned (`old` is NULL at the one caller).
"Set the encoding of `s`; ENC_OCTET clears SIO_TEXT, any other sets it; 0 (pl-stream.c)."
function Ssetenc(s::IOSTREAM, enc::IOENC)::Int
    enc == s.encoding && return 0
    rc = S_control(s, SIO_SETENCODING, Ref(enc))
    rc != SCONTROL_NONE && rc != 0 && return -1
    s.encoding = enc
    if enc == ENC_OCTET
        s.flags &= ~SIO_TEXT
    else
        s.flags |= SIO_TEXT
    end
    return 0
end

# PORT: pl-stream.c S__removebuf
"Drop `s`'s buffer, flushing an output stream's first (pl-stream.c)."
function S__removebuf(s::IOSTREAM)::Int
    if s.buffer != 0 && s.unbuffer != 0
        rval = 0
        (s.flags & SIO_OUTPUT) != 0 && S__flushbuf(s) < 0 && (rval = -1)
        s.bufp = s.limitp = s.buffer = s.unbuffer = 0
        (s.flags & SIO_USERBUF) == 0 && (s.mem = UInt8[])   # free(s->unbuffer)
        s.bufsize = 0
        return rval
    end
    return 0
end

# ── the read and write timeout (pl-stream.c TIMEOUT) ────────────────────────────────────────────

# `POLLOUT` (<poll.h>, Linux). `_PollFd` and `_POLLIN` are the kernel's one copy (src/pl-fli.jl), used at run time only:
# this file loads before it, so the `ccall` signature takes a `Ptr{Cvoid}`.
const _POLLOUT = Cshort(0x0004)

# ----- S13DIVSTR3: signals in a blocking call -----
# DIVERGES (for the block): upstream a signal interrupts the system call a thread waits in: the OS's own, or `SIG_ALERT`, which
# `alertThread` sends to the thread of `thread_signal/2`; the call fails with EINTR and pl-stream.c runs
# `PL_handle_signals()`. No OS signal reaches a waiting engine here (src/pl-setup.jl, S13SIGOS), so a wait is cut into slices of
# `S_SIGNAL_SLICE` ms and looks for a pending signal after each: a pending one is the EINTR. Only a call that has to wait is ended
# so: `poll(2)` says first whether it has to. A signal that came before the wait ends it too (upstream it is served at the next call port).
"The longest time, in milliseconds, that a waiting stream call does not look for signals."
const S_SIGNAL_SLICE = 10
"The answer of a wait that a signal ended: upstream's -1 with `errno` EINTR."
const S_SIGNALLED = -2

# ORIGINAL: the `GET_LD` of `PL_handle_signals(void)`: the engine in the task's slot. A task attached to none has no pending signals to handle
# (upstream reads a null `LD` there). A process may hold several databases: when the slot names an engine of another one than the stream's, the engine is the
# stream's database's (`S__calling_engine`, src/os/pl-file.jl).
"The engine of the calling task that uses `s`; `nothing` for a task attached to none."
function S__engine(s::Union{Nothing, IOSTREAM})::Union{Nothing, AbstractLocalData}
    ld = GLOBAL_LD()
    (ld === nothing || s === nothing) && return ld
    own = s.ld
    (own === nothing || own === ld) && return ld
    return Base.invokelatest(S__calling_engine, own, ld)::AbstractLocalData
end

# ORIGINAL: inference barriers, as `PL_thread_destroy_engine`'s: the engine's term type is not known in this file.
"Whether a signal is pending that the engine `ld` would serve now."
S__signalled(ld::AbstractLocalData)::Bool = Base.invokelatest(S__is_signalled, ld)::Bool

"`PL_handle_signals()` of the engine that uses `s`: negative when an exception is pending after it."
function S__handle_signals(s::Union{Nothing, IOSTREAM})::Int
    ld = S__engine(s)
    ld === nothing && return 0
    return Base.invokelatest(PL_handle_signals, ld)::Int
end

# ORIGINAL: what pl-stream.c writes at each of its EINTR sites but `Sread_file`'s:
# `if ( PL_handle_signals() < 0 ) { Sset_exception(s, PL_exception(0)); errno = EPLEXCEPTION; return -1; }`.
# The EINTR that was answered is not left in `errno`: a function that fails without naming a reason would be called for ever.
"Run the signals that interrupted a call on `s`: 0, or -1 with the exception recorded on `s` and `errno` EPLEXCEPTION."
function S__interrupted(s::IOSTREAM)::Int
    if S__handle_signals(s) >= 0
        Base.Libc.errno(0)
        return 0
    end
    ld = S__engine(s)
    ld === nothing || Base.invokelatest(S__record_exception, ld, s)
    Base.Libc.errno(EPLEXCEPTION)
    return -1
end

# ORIGINAL: `poll(2)` on one descriptor. Julia's event loop takes the bytes of a pipe or a terminal it reads out of the
# descriptor, so the IO is asked too. The call is `gc_safe` (it blocks and runs no Julia code): the other threads' garbage collector does
# not wait for it. The other tasks of the Julia thread run between two slices.
# `@nospecialize(ld)`, here, in the method below and in the closing functions: the callers hold the engine as `Union{Nothing, AbstractLocalData}` (this
# file is before `PL_local_data`) and the bodies hand it to calls that are dynamic already, so one compiled body serves every engine and
# the call names it (JET; as `_set_engine`, src/pl-thread.jl).
"Wait at most `timeout` ms (negative: for ever) for `events` on `fdnum`: 1 ready, 0 time is over, -1 an error (`errno`), `S_SIGNALLED`."
function S__poll(
    @nospecialize(ld::Union{Nothing, AbstractLocalData}), h::Union{Nothing, Sjulia_io},
    fdnum::Cint, events::Cshort, timeout::Int
)::Int
    return S__poll(
        ld, Union{Nothing, Sjulia_io}[h], [_PollFd(fdnum, events, Cshort(0))], timeout
    )
end

"Whether what `events` asks for is input that the Julia IO `h` holds already."
S__uv_holds(h::Union{Nothing, Sjulia_io}, events::Cshort)::Bool =
    h !== nothing && events == _POLLIN && S__uv_ready(h.io)

# ORIGINAL: `poll(2)` on several descriptors, as pl-file.c wait_for_input/3 calls it. A stream whose Julia IO holds what its descriptor
# no longer has gets POLLIN in its `revents`.
"As above for the descriptors `fds`, `hs` their Julia IOs (`nothing`: none): the number that is ready, their `revents` set."
function S__poll(
    @nospecialize(ld::Union{Nothing, AbstractLocalData}),
    hs::Vector{Union{Nothing, Sjulia_io}}, fds::Vector{F}, timeout::Int
)::Int where {F}
    start = time_ns()
    left = timeout
    while true
        slice = timeout < 0 ? S_SIGNAL_SLICE : min(left, S_SIGNAL_SLICE)
        any(i -> S__uv_holds(hs[i], fds[i].events), eachindex(hs)) && (slice = 0)
        rc = @static if Sys.iswindows()
            win_poll(fds, slice)
        else
            GC.@preserve fds @ccall gc_safe = true poll(
                pointer(fds)::Ptr{Cvoid}, length(fds)::Culong, Cint(slice)::Cint
            )::Cint
        end
        rc < 0 && Base.Libc.errno() != Base.Libc.EINTR && return -1
        ready = max(Int(rc), 0)
        for i in eachindex(hs)
            f = fds[i]
            if S__uv_holds(hs[i], f.events) && (rc < 0 || f.revents == 0)
                fds[i] = F(f.fd, f.events, _POLLIN)
                ready += 1
            end
        end
        ready > 0 && return ready
        timeout == 0 && return 0
        ld !== nothing && S__signalled(ld) && return S_SIGNALLED
        if timeout > 0
            left = timeout - Int((time_ns() - start) ÷ 1_000_000)
            left <= 0 && return 0
        end
        yield()
    end
end

"Whether a read of the Julia IO `io` answers at once: it holds bytes, or is at its end."
S__uv_ready(io::Union{Base.TTY, Base.PipeEndpoint})::Bool =
    bytesavailable(io) > 0 || !isreadable(io)
S__uv_ready(io::Union{IOStream, IOBuffer})::Bool = bytesavailable(io) > 0

"The Julia IO that `s`, or the stream its filters read from, is on; `nothing` for a stream on none."
function S__julia_io(s::IOSTREAM)::Union{Nothing, Sjulia_io}
    h = s.handle
    while h isa IOSTREAM
        h = h.handle
    end
    return h isa Sjulia_io ? h : nothing
end

"Whether a `read(2)` or a `write(2)` of `h` may have to wait: false for a regular file."
function S__may_block(h::Sjulia_io)::Bool
    if h.may_block < 0
        st = S__fstat(S__julia_fd(h))
        h.may_block = st !== nothing && isfile(st) ? Int8(0) : Int8(1)
    end
    return h.may_block != 0
end

# ORIGINAL (S13CIFIX24): `read(2)` of a descriptor that is open for writing only answers EBADF without a wait, as `write(2)` of one open for
# reading only. A program gets there by reading from `current_output` where that is a pipe (`Sread_terminal` of `Soutput`).
"Whether the descriptor `fdnum` is open the other way only than `events` (`_POLLIN` or `_POLLOUT`) asks for."
function S__other_way(fdnum::Cint, events::Cshort)::Bool
    mode = _c_fcntl(fdnum, F_GETFL, 0) & 3                  # O_ACCMODE; 3 also where fcntl fails
    other = events == _POLLIN ? Base.Filesystem.JL_O_WRONLY : Base.Filesystem.JL_O_RDONLY
    return mode == Int(other)
end

# ORIGINAL: the wait inside a `read(2)` or `write(2)` that blocks, which a signal ends. On a descriptor that somebody else made
# non-blocking the call does not wait (EWOULDBLOCK); Julia makes those of its own pipes and terminals so, and waits itself.
"Wait until `read(2)` or `write(2)` on the descriptor `fdnum` of `h` does not block: 0, or -1 with `errno` EINTR for a signal."
function S__await_fd(
    h::Sjulia_io, fdnum::Cint, events::Cshort, s::Union{Nothing, IOSTREAM}
)::Int
    @static Sys.iswindows() && return 0                     # `WSAPoll` knows sockets only: the call waits, as upstream's
    S__may_block(h) || return 0
    S__poll(nothing, h, fdnum, events, 0) == 0 || return 0  # (an error is the call's own to report)
    S__other_way(fdnum, events) && return 0                 # EBADF at once; poll(2) would never report the event
    h.io isa IOStream &&
        (_c_fcntl(fdnum, F_GETFL, 0) & Int(Base.Filesystem.JL_O_NONBLOCK)) != 0 && return 0
    S__poll(S__engine(s), h, fdnum, events, -1) == S_SIGNALLED || return 0
    Base.Libc.errno(Base.Libc.EINTR)
    return -1
end

# ORIGINAL: the wait inside a `read(2)` on a pipe or a terminal. Julia's event loop reads those, and `eof(io)` cannot be ended by a
# signal: this is its wait (Julia's base/stream.jl `wait_readnb`), with the clock (src/os/pl-os.jl) waking it for each slice. As there, the
# reading stops again when no other task waits, so that what was not asked for stays in the descriptor (a child reads it).
"Wait until the pipe or terminal `io` has bytes or is at its end: 0, or -1 with `errno` EINTR for a signal."
function S__await_uv(
    io::Union{Base.TTY, Base.PipeEndpoint}, s::Union{Nothing, IOSTREAM}
)::Int
    S__uv_ready(io) && return 0
    ld = S__engine(s)
    ld === nothing && return 0                              # no signals: `eof(io)` waits
    signalled = false
    try
        while !signalled && !S__uv_ready(io)
            Base.start_reading(io)
            lock(io.cond)
            try
                if !S__uv_ready(io)
                    id = _clock_arm(io.cond, S_SIGNAL_SLICE / 1000)     # not a `Timer`: see src/os/pl-os.jl
                    try
                        wait(io.cond)
                    finally
                        _clock_disarm(id)
                    end
                end
            finally
                unlock(io.cond)
            end
            signalled = !S__uv_ready(io) && S__signalled(ld)
        end
    finally
        Base.iolock_begin()
        lock(io.cond)
        idle = isempty(io.cond)
        unlock(io.cond)
        idle && Base.stop_reading(io)
        Base.iolock_end()
    end
    signalled || return 0
    Base.Libc.errno(Base.Libc.EINTR)
    return -1
end

# PORT: pl-stream.c S__wait
# DIVERGES: the descriptor is the Julia IO's where upstream's is `Sfileno(s)`. Bytes Julia already holds for the IO are
# data available (they are no longer in the descriptor), and a terminal or a pipe that Julia has closed answers "ready",
# its read giving the end of file. A buffer stream (`Sopen_buffer`) does not wait: upstream's `memset` leaves its
# `fileno` 0, so upstream polls descriptor 0. `poll(2)` is `S__poll`, whose `S_SIGNALLED` is the EINTR.
"Wait at most `s.timeout` milliseconds until `s` can be read (or written): 0, or -1 with `s`'s error set (pl-stream.c)."
function S__wait(s::IOSTREAM)::Int
    s.functions == Sbufferfunctions && return 0
    @static Sys.iswindows() && return S__wait_nt(s)
    h = s.handle
    if h isa IOSTREAM && s.functions == Sstderrfunctions
        h = h.handle
    end
    fdnum = Cint(-1)
    jio::Union{Nothing, Sjulia_io} = nothing
    if h isa Sjulia_io
        io = h.io
        if !(io isa IOBuffer)
            isopen(io) || return 0
            (s.flags & SIO_INPUT) != 0 && bytesavailable(io) > 0 && return 0
            rawfd::RawFD = io isa IOStream ? Base.fd(io) : Base._fd(io)
            fdnum = Base.cconvert(Cint, rawfd)
            fdnum < 0 && return 0               # the pipe is closing: the read answers
            jio = h
        end
    else
        fdnum = Cint(Sfileno(s))
    end

    if fdnum < 0                                # INVALID_SOCKET
        Base.Libc.errno(EPERM)                  # no permission to select
        Sseterr(s, SIO_FERR, "not a socket")
        return -1
    end

    events = (s.flags & SIO_INPUT) != 0 ? _POLLIN : _POLLOUT
    ld = S__engine(s)
    rc = S__poll(ld, jio, fdnum, events, s.timeout)
    while rc == S_SIGNALLED                     # rc < 0 && errno == EINTR
        S__interrupted(s) < 0 && return -1
        rc = S__poll(ld, jio, fdnum, events, s.timeout)
    end

    if rc == 0
        Sseterr(s, SIO_TIMEOUT | SIO_FERR, nothing)
        return -1
    end

    return 0                                    # ok, data available
end

# PORT: pl-stream.c S__flushbuf
"Write out `s`'s buffer: the bytes written, or -1 on error (pl-stream.c)."
function S__flushbuf(s::IOSTREAM)::Int
    if s.magic != SIO_MAGIC
        Base.Libc.errno(EINVAL)
        return -1
    end
    SLOCK(s)
    from = s.buffer
    to = s.bufp
    while from < to
        size = to - from
        s.flags &= ~SIO_TIMEOUT
        s.timeout >= 0 && S__wait(s) < 0 && break               # goto partial
        n = S_write(s, s.mem, from, size)
        while n < 0 && Base.Libc.errno() == Base.Libc.EINTR
            if S__interrupted(s) < 0
                SUNLOCK(s)
                return -1
            end
            n = S_write(s, s.mem, from, size)               # goto retry
        end
        if n > 0                            # wrote some
            from += n
        elseif n < 0                        # error
            S__seterror(s)
            SUNLOCK(s)
            return -1
        else                                # wrote nothing?
            break
        end
    end
    if to == from                           # full flush
        rc = s.bufp - s.buffer
        s.bufp = s.buffer
    else                                    # partial flush
        left = to - from
        rc = from - s.buffer
        copyto!(s.mem, s.buffer, s.mem, from, left)
        s.bufp = s.buffer + left
    end
    SUNLOCK(s)
    return rc
end

# PORT: pl-stream.c S__flushbufc
# DIVERGES: a byte of an unbuffered stream is written out of the Julia IO's own buffer at once (`Sflush_julia_io`), so that
# a device that refuses it fails here, as upstream's `write()` does.
"Flush `s`'s full buffer and add byte `c`: `c`, or -1 on error (pl-stream.c)."
function S__flushbufc(c::Int, s::IOSTREAM)::Int
    if s.buffer != 0
        if S__flushbuf(s) <= 0              # == 0: no progress!?
            c = -1
        else
            s.mem[s.bufp] = c % UInt8
            s.bufp += 1
        end
    else
        if (s.flags & SIO_NBUF) != 0
            one = UInt8[c % UInt8]
            h = s.handle
            if S_write(s, one, 1, 1) != 1 ||
                (s.functions == Siofunctions && h isa Sjulia_io && Sflush_julia_io(h) < 0)
                S__seterror(s)
                c = -1
            end
        else
            if S__setbuf(s, nothing, 0) == -1
                c = -1
            else
                s.mem[s.bufp] = c % UInt8
                s.bufp += 1
            end
        end
    end
    return c
end

# PORT: pl-stream.c S__fillbuf
"Refill `s`'s buffer and return its first byte, or -1 at end of file or on error (pl-stream.c)."
function S__fillbuf(s::IOSTREAM)::Int
    if s.magic != SIO_MAGIC
        Base.Libc.errno(EINVAL)
        return -1
    end
    if (s.flags & (SIO_FEOF | SIO_FERR)) != 0          # reading past eof
        if (s.flags & SIO_FEOF2ERR) != 0
            Sseterr(s, SIO_FEOF2 | SIO_FERR, nothing)
        else
            s.flags |= SIO_FEOF2
        end
        return -1
    end
    s.flags &= ~SIO_TIMEOUT
    if s.timeout >= 0 && s.downstream === nothing
        rc = S__wait(s)
        rc < 0 && return rc
    end
    if (s.flags & SIO_NBUF) != 0
        chr = UInt8[0x00]
        n = S_read(s, chr, 1, 1)
        while n < 0 && Base.Libc.errno() == Base.Libc.EINTR
            S__interrupted(s) < 0 && return -1
            n = S_read(s, chr, 1, 1)                        # goto again
        end
        if n == 1
            return Int(chr[1])
        elseif n == 0
            (s.flags & SIO_NOFEOF) == 0 && (s.flags |= SIO_FEOF)
            return -1
        else
            S__seterror(s)
            return -1
        end
    else
        if s.buffer == 0
            S__setbuf(s, nothing, 0) == -1 && return -1
            s.bufp = s.limitp = s.buffer
            len = s.bufsize
        elseif s.bufp < s.limitp
            len = s.limitp - s.bufp
            if len == s.bufsize
                c = Int(s.mem[s.bufp])
                s.bufp += 1
                return c
            end
            copyto!(s.mem, s.buffer, s.mem, s.bufp, s.limitp - s.bufp)
            s.bufp = s.buffer
            s.limitp = s.bufp + len
            len = s.bufsize - len
        else
            s.bufp = s.limitp = s.buffer
            len = s.bufsize
        end
        n = S_read(s, s.mem, s.limitp, len)
        while n < 0 && Sferror(s) == 0 && Base.Libc.errno() == Base.Libc.EINTR
            S__interrupted(s) < 0 && return -1
            n = S_read(s, s.mem, s.limitp, len)             # goto again2
        end
        if n > 0
            s.limitp += n
            c = Int(s.mem[s.bufp])
            s.bufp += 1
            return c
        elseif n == 0
            (s.flags & SIO_NOFEOF) == 0 && (s.flags |= SIO_FEOF)
            return -1
        else
            Sferror(s) != 0 && return -1
            Base.Libc.errno() == EAGAIN && (s.bufp = s.limitp = s.buffer)   # EWOULDBLOCK
            S__seterror(s)
            return -1
        end
    end
end

# PORT: SWI-Stream.h Snpgetc
"The next byte of `s`, without updating the position (SWI-Stream.h)."
@inline function Snpgetc(s::IOSTREAM)::Int
    if s.bufp < s.limitp
        c = Int(s.mem[s.bufp])
        s.bufp += 1
        return c
    end
    return S__fillbuf(s)
end

# ── positions ───────────────────────────────────────────────────────────────────────────────────

# PORT: pl-stream.c ANSI_ESC
"The escape character (pl-stream.c)."
const ANSI_ESC = Int(0x1b)
# PORT: pl-stream.c ANSI_BEL
"The bell character (pl-stream.c)."
const ANSI_BEL = Int(0x07)
# PORT: pl-stream.c IOPOS_ESC_NONE
"Not in an escape sequence (pl-stream.c)."
const IOPOS_ESC_NONE = 0
# PORT: pl-stream.c IOPOS_ESC_ESC
"Seen ESC (pl-stream.c)."
const IOPOS_ESC_ESC = 1
# PORT: pl-stream.c IOPOS_ESC_CSI
"Seen ESC [ (pl-stream.c)."
const IOPOS_ESC_CSI = 2
# PORT: pl-stream.c IOPOS_ESC_OSC
"Seen ESC ] (pl-stream.c)."
const IOPOS_ESC_OSC = 3
# PORT: pl-stream.c IOPOS_ESC_OSC_ESC
"Seen ESC inside OSC (pl-stream.c)."
const IOPOS_ESC_OSC_ESC = 4
# PORT: pl-stream.c IOPOS_ESC_SHIFT
"The escape state's bits (pl-stream.c)."
const IOPOS_ESC_SHIFT = 3
# PORT: pl-stream.c IOPOS_ESC_MASK
"The escape state's mask (pl-stream.c)."
const IOPOS_ESC_MASK = (1 << IOPOS_ESC_SHIFT) - 1
# PORT: pl-stream.c IOPOS_ESC_MAX
"The longest escape sequence followed (pl-stream.c)."
const IOPOS_ESC_MAX = 256

# PORT: pl-stream.c Supdateesc
"Follow `c` through an ANSI escape sequence: true if it belongs to one (pl-stream.c)."
function Supdateesc(p::IOPOS, c::Int)::Bool
    state = p.esc_state & IOPOS_ESC_MASK
    if state == IOPOS_ESC_NONE
        c != ANSI_ESC && return false
        p.esc_state = IOPOS_ESC_ESC | (1 << IOPOS_ESC_SHIFT)
        return true
    end
    len = p.esc_state >> IOPOS_ESC_SHIFT
    abort = len >= IOPOS_ESC_MAX
    if !abort
        if state == IOPOS_ESC_ESC
            if c == Int('[')
                state = IOPOS_ESC_CSI
            elseif c == Int(']')
                state = IOPOS_ESC_OSC
            elseif c >= 0x20 && c <= 0x2f
                # intermediate byte
            elseif c >= 0x20
                state = IOPOS_ESC_NONE          # final byte
            else
                abort = true
            end
        elseif state == IOPOS_ESC_CSI
            if c >= 0x20 && c <= 0x3f
                # parameter/intermediate byte
            elseif c >= 0x40 && c <= 0x7e
                state = IOPOS_ESC_NONE          # final byte
            else
                abort = true
            end
        elseif state == IOPOS_ESC_OSC
            if c == ANSI_BEL
                state = IOPOS_ESC_NONE
            elseif c == ANSI_ESC
                state = IOPOS_ESC_OSC_ESC
            elseif c < 0x20
                abort = true
            end
        elseif state == IOPOS_ESC_OSC_ESC
            if c == Int('\\')                   # ST
                state = IOPOS_ESC_NONE
            else
                abort = true
            end
        end
    end
    if abort
        p.esc_state = 0
        return Supdateesc(p, c)                 # c may start a new sequence
    end
    p.esc_state = state != 0 ? (state | ((len + 1) << IOPOS_ESC_SHIFT)) : 0
    return true
end

# PORT: pl-stream.c Supdatepos
"Advance the position over character `c`: true if the line position is reliable again (pl-stream.c)."
function Supdatepos(p::IOPOS, c::Int)::Bool
    if c >= Int(' ') && c < 0x7f && p.esc_state == 0
        p.linepos += 1                          # speedup the 99% case a bit
        return false
    end
    Supdateesc(p, c) && return false
    if c == Int('\n')
        p.lineno += 1
        p.linepos = 0
        return true
    elseif c == Int('\r')
        p.linepos = 0
        return true                             # linepos is reliable again
    elseif c == Int('\b')
        p.linepos > 0 && (p.linepos -= 1)
    elseif c == Int('\t')
        p.linepos = (p.linepos | 7) + 1         # next multiple of 8
    else
        w = PL_wcwidth(c)                       # -1 if not printable
        w > 0 && (p.linepos += w)
    end
    return false
end

# PORT: pl-stream.c Sresetesc
"Discard a partly seen escape sequence (pl-stream.c)."
Sresetesc(p::IOPOS)::Nothing = (p.esc_state=0; nothing)

# PORT: pl-stream.c update_linepos
"Advance `s`'s line position over `c` (pl-stream.c)."
function update_linepos(s::IOSTREAM, c::Int)::Nothing
    p = s.position
    p === nothing && return nothing
    Supdatepos(p, c) && (s.flags &= ~SIO_NOLINEPOS)
    return nothing
end

# PORT: pl-stream.c S__fupdatefilepos_getc
"Advance `s`'s position over byte `c` read (pl-stream.c)."
function S__fupdatefilepos_getc(s::IOSTREAM, c::Int)::Int
    p = s.position
    if c != EOF && p !== nothing
        update_linepos(s, c)
        p.byteno += 1
        p.charno += 1
    end
    return c
end

# PORT: SWI-Stream.h S__updatefilepos_getc
"Advance `s`'s position over byte `c` read, if it keeps one (SWI-Stream.h)."
@inline S__updatefilepos_getc(s::IOSTREAM, c::Int)::Int =
    s.position !== nothing ? S__fupdatefilepos_getc(s, c) : c

# PORT: pl-stream.c S__updatefilepos
"Advance `s`'s character position over `c` (pl-stream.c)."
function S__updatefilepos(s::IOSTREAM, c::Int)::Int
    p = s.position
    if p !== nothing && c != EOF
        update_linepos(s, c)
        p.charno += 1
    end
    return c
end

# PORT: SWI-Stream.h Sgetc
"The next byte of `s` (SWI-Stream.h)."
Sgetc(s::IOSTREAM)::Int = S__updatefilepos_getc(s, Snpgetc(s))

# PORT: pl-stream.c Sfgetc
"`Sgetc` in function form (pl-stream.c)."
Sfgetc(s::IOSTREAM)::Int = Sgetc(s)

# PORT: pl-stream.c get_byte
"The next byte of `s`, counting it in the byte position (pl-stream.c)."
function get_byte(s::IOSTREAM)::Int
    c = Snpgetc(s)
    p = s.position
    p !== nothing && c != EOF && (p.byteno += 1)
    return c
end

# PORT: pl-stream.c put_byte
"Write byte `c` to `s`: `c`, or -1 on error (pl-stream.c)."
function put_byte(c::Int, s::IOSTREAM)::Int
    c &= 0xff
    if s.bufp < s.limitp
        s.mem[s.bufp] = c % UInt8
        s.bufp += 1
    else
        if S__flushbufc(c, s) < 0
            s.lastc = EOF
            return -1
        end
    end
    p = s.position
    p !== nothing && (p.byteno += 1)
    return c
end

# PORT: pl-stream.c Sputc
"Write byte `c` to `s`: `c`, or -1 on error (pl-stream.c)."
function Sputc(c::Int, s::IOSTREAM)::Int
    c &= 0xff
    put_byte(c, s) < 0 && return -1
    s.lastc = c
    if c == Int('\n') && (s.flags & SIO_LBUF) != 0
        S__flushbuf(s) < 0 && return -1
    end
    return S__updatefilepos(s, c)
end

# PORT: pl-stream.c unget_byte
"Push byte `c` back onto `s`, its position moved back (pl-stream.c)."
function unget_byte(c::Int, s::IOSTREAM)::Nothing
    p = s.position
    s.bufp -= 1
    s.mem[s.bufp] = c % UInt8
    if p !== nothing
        p.charno -= 1                           # FIXME: not correct
        p.byteno -= 1
        c == Int('\n') && (p.lineno -= 1)
        Sresetesc(p)
        s.flags |= SIO_NOLINEPOS
    end
    return nothing
end

# PORT: pl-stream.c Sungetc
"Push byte `c` back onto `s`: `c`, or -1 if there is no room (pl-stream.c)."
function Sungetc(c::Int, s::IOSTREAM)::Int
    if s.bufp > s.unbuffer
        unget_byte(c, s)
        return c
    end
    return -1
end

# PORT: pl-stream.c Spending
# DIVERGES: the control function is a filter's (`S_control`, `SIO_GETPENDING`, a `Ref{Int}`); no other function set has one.
"The number of bytes pending on `s`: the buffered ones, else what the control function says (pl-stream.c)."
function Spending(s::IOSTREAM)::Int
    s.bufp < s.limitp && return s.limitp - s.bufp
    pending = Ref(0)
    S_control(s, SIO_GETPENDING, pending) == 0 && return pending[]
    return 0
end

# PORT: pl-stream.c S__fileno
# DIVERGES: upstream's `SIO_FILE` stream is its handle (the OS descriptor); here a Julia IO, asked for its own.
"The file number of `s`: its handle's, or what its control function reports, or -1 (pl-stream.c)."
function S__fileno(s::IOSTREAM)::Int
    if s.magic == SIO_MAGIC
        h = s.handle
        s.functions == Siofunctions && h isa Sjulia_io && return S__julia_fd(h)
        if s.functions == Sfilterfunctions      # (no other set answers SIO_GETFILENO)
            n = Ref(0)
            S_control(s, SIO_GETFILENO, n) == 0 && return n[]
        end
    end
    Base.Libc.errno(EINVAL)
    return -1
end

# PORT: pl-stream.c Sfileno
"The cached file number of `s`: >= 0, or -1 (pl-stream.c)."
function Sfileno(s::IOSTREAM)::Int
    if s.magic != SIO_MAGIC
        Base.Libc.errno(EINVAL)
        return -1
    end
    s.fileno >= 0 && return s.fileno
    return -1
end

# ── characters ──────────────────────────────────────────────────────────────────────────────────

# PORT: pl-stream.c reperror
"An unrepresentable character `c`: its escape if `s` asks for one, else an error (pl-stream.c)."
function reperror(c::Int, s::IOSTREAM)::Int
    if c >= 0 && (s.flags & (SIO_REPXML | SIO_REPPL | SIO_REPPLU)) != 0
        if (s.flags & SIO_REPPL) != 0
            buf = string("\\x", uppercase(string(c; base=16)), "\\")
        elseif (s.flags & SIO_REPPLU) != 0
            buf = if c <= 0xffff
                string("\\u", uppercase(string(c; base=16, pad=4)))
            else
                string("\\U", uppercase(string(c; base=16, pad=8)))
            end
        else
            buf = string("&#", c, ";")
        end
        for q in codeunits(buf)                 # The escape is ASCII, but we must encode it
            put_code(Int(q), s) < 0 && return -1
        end
        return c
    end
    Sseterr(s, SIO_FERR, "Encoding cannot represent character")
    return -1
end

# PORT: pl-stream.c put_utf16
# DIVERGES: none; `be` is unused, as upstream's (the byte order is read from `s.encoding`).
"Write `c` as one UTF-16 unit, or as a surrogate pair above 0xffff: 0, or -1 on error (pl-stream.c)."
function put_utf16(c::Int, s::IOSTREAM, be::Bool)::Int
    if c > 0xffff
        c1, c2 = utf16_encode(c)
        if put_usc2(c1, s, s.encoding == ENC_UTF16BE) < 0 ||
            put_usc2(c2, s, s.encoding == ENC_UTF16BE) < 0
            return -1
        end
    elseif IS_UTF16_SURROGATE(c)
        reperror(c, s) < 0 && return -1
    else
        put_usc2(c, s, s.encoding == ENC_UTF16BE) < 0 && return -1
    end
    return 0
end

# PORT: pl-utf8.h PL_MB_LEN_MAX
"The longest multibyte sequence of a character (pl-utf8.h `PL_MB_LEN_MAX`)."
const PL_MB_LEN_MAX = 16

# ORIGINAL (PORT-F3): the size of the zeroed byte vector that stands for a C `mbstate_t`.
# DIVERGES: Julia does not know `sizeof(mbstate_t)` (8 bytes on glibc); the vector is 64 bytes, so a larger libc type fits.
"The bytes reserved for a `mbstate_t` (opaque to Julia)."
const MBSTATE_BYTES = 64

# ORIGINAL (PORT-F3): whether the process LC_CTYPE was taken from the environment, once.
# Whether `ansi_locale_init` has run (the process locale is shared by every kernel instance).
const _ANSI_LOCALE_READY = Ref(false)

# ORIGINAL (PORT-F3): the counterpart of pl-ctype.c `init_locale`'s `setlocale(LC_CTYPE, "")`, run at the first ENC_ANSI use.
# `init_locale()` runs before the first engine of the process is made, as upstream's start-up does (`process_encoding`,
# src/os/pl-ctype-pred.jl), and leaves nothing to do here; this serves a conversion in a process that has made no engine yet.
"Take the process LC_CTYPE from the environment, once, before the first ENC_ANSI conversion."
function ansi_locale_init()::Nothing
    if !_ANSI_LOCALE_READY[]
        _ANSI_LOCALE_READY[] = true
        _libc_setlocale(LC_CTYPE, "")
    end
    return nothing
end

# ORIGINAL (PORT-F3): libc's `wcrtomb(b, (wchar_t)c, state)` through `ccall`; `wchar_t` is a 32-bit int on Linux.
"The bytes of the multibyte sequence of `c` under the process LC_CTYPE, written to `b`: their count, or -1 (`(size_t)-1`)."
function ansi_wcrtomb(
    c::Int, state::Vector{UInt8}, b::Union{Vector{UInt8}, Ptr{UInt8}}
)::Int
    n = ccall(
        (:wcrtomb, LIBC), Csize_t, (Ptr{UInt8}, Cint, Ptr{UInt8}), b, c % Cint, state
    )
    return n == typemax(Csize_t) ? -1 : Int(n)
end

# ORIGINAL (PORT-F3): libc's `mbrtowc(&wc, b, 1, state)` of one byte through `ccall`.
"`mbrtowc` of the one byte `b`: its result (-1: `(size_t)-1`, -2: incomplete) and the wide character (when the result is 0 or 1)."
function ansi_mbrtowc(b::UInt8, state::Vector{UInt8})::Tuple{Int, Int}
    wc = Ref{Cwchar_t}(0)
    rc = ccall(
        (:mbrtowc, LIBC), Csize_t, (Ptr{Cwchar_t}, Ptr{UInt8}, Csize_t, Ptr{UInt8}),
        wc, Ref(b), Csize_t(1), state
    )
    return (rc % Int, Int(wc[]))
end

# PORT: pl-stream.c put_code
# DIVERGES: ENC_WCHAR is `sizeof(wchar_t) == 4` native (little endian) bytes; ENC_ANSI converts through libc's `wcrtomb`
# under the process LC_CTYPE (`ansi_locale_init`), the `mbstate_t` a byte vector in the stream (`mbstate`), freed by the GC.
"Write character `c` to `s` in its encoding: `c`, or -1 on error (pl-stream.c)."
function put_code(c::Int, s::IOSTREAM)::Int
    IS_UTF16_SURROGATE(c) && return reperror(c, s)
    enc = s.encoding
    if enc == ENC_OCTET || enc == ENC_ISO_LATIN_1
        if c >= 256
            reperror(c, s) < 0 && return -1
        else
            put_byte(c, s) < 0 && return -1
        end
    elseif enc == ENC_ASCII
        if c >= 128
            reperror(c, s) < 0 && return -1
        else
            put_byte(c, s) < 0 && return -1
        end
    elseif enc == ENC_ANSI
        ansi_locale_init()
        st = s.mbstate
        if st === nothing
            st = zeros(UInt8, MBSTATE_BYTES)
            s.mbstate = st
        end
        b = zeros(UInt8, PL_MB_LEN_MAX)
        n = ansi_wcrtomb(c, st, b)
        if n < 0
            reperror(c, s) < 0 && return -1
        else
            for i in 1:n
                put_byte(Int(b[i]), s) < 0 && return -1
            end
        end
    elseif enc == ENC_UTF8
        if c < 128
            put_byte(c, s) < 0 && return -1
        else
            buf = UInt8[]
            utf8_put_char(buf, c)
            for b in buf
                put_byte(Int(b), s) < 0 && return -1
            end
        end
    elseif enc == ENC_UTF16BE
        put_utf16(c, s, true) < 0 && return -1
    elseif enc == ENC_UTF16LE
        put_utf16(c, s, false) < 0 && return -1
    elseif enc == ENC_WCHAR
        for b in reinterpret(UInt8, [c % Int32])        # pl_wchar_t chr = c; its bytes in memory order
            put_byte(Int(b), s) < 0 && return -1
        end
    else                                        # ENC_UNKNOWN: every other IOENC is handled above
        return -1
    end
    s.lastc = c
    if c == Int('\n') && (s.flags & SIO_LBUF) != 0
        S__flushbuf(s) < 0 && return -1
    end
    return S__updatefilepos(s, c)
end

# PORT: pl-stream.c Sputcode
"Write character `c` to `s`, a newline as `\\r\\n` in DOS mode: `c`, or -1 on error (pl-stream.c)."
function Sputcode(c::Int, s::IOSTREAM)::Int
    c < 0 && return reperror(c, s)
    t = s.tee
    t !== nothing && t.magic == SIO_MAGIC && Sputcode(c, t)
    if c == Int('\n') && (s.flags & SIO_TEXT) != 0 && s.newline == SIO_NL_DOS &&
        s.lastc != Int('\r')
        put_code(Int('\r'), s) < 0 && return -1
    end
    return put_code(c, s)
end

# PORT: pl-stream.c Scanrepresent
# DIVERGES: ENC_ANSI asks libc's `wcrtomb` under the process LC_CTYPE (`ansi_locale_init`); upstream's `assert(0)` for
# ENC_UNKNOWN is a -1.
"0 if `s`'s encoding can represent `c`, else -1 (pl-stream.c)."
function Scanrepresent(c::Int, s::IOSTREAM)::Int
    enc = s.encoding
    if enc == ENC_OCTET || enc == ENC_ISO_LATIN_1
        return c <= 0xff ? 0 : -1
    elseif enc == ENC_ASCII
        return c < 0x7f ? 0 : -1
    elseif enc == ENC_UTF16BE || enc == ENC_UTF16LE
        return IS_UTF16_SURROGATE(c) ? -1 : 0      # SIZEOF_WCHAR_T > 2
    elseif enc == ENC_ANSI
        ansi_locale_init()
        n = ansi_wcrtomb(c, zeros(UInt8, MBSTATE_BYTES), zeros(UInt8, PL_MB_LEN_MAX))
        return n >= 0 ? 0 : -1
    elseif enc == ENC_WCHAR || enc == ENC_UTF8
        return 0
    end
    return -1                                   # ENC_UNKNOWN (upstream: `assert(0)`)
end

# ORIGINAL: the `case ENC_WCHAR:` arm of pl-stream.c Sgetcode as a function of its own, so that `c` is assigned on every path
# the C reaches `out:` by (its `goto out` is a `return` of `c`).
"The `ENC_WCHAR` arm of `Sgetcode`: four bytes read as a host-order `wchar_t`, -1 at end of file, `UTF8_MALFORMED_REPLACEMENT` after a short one or for no code point."
function get_wchar_code(s::IOSTREAM)::Int
    chr = Vector{UInt8}(undef, 4)
    for n in 1:4
        c1 = get_byte(s)
        if c1 == EOF
            if n == 1
                return -1
            end
            Sseterr(s, SIO_WARN, "EOF in UCS character")
            return UTF8_MALFORMED_REPLACEMENT
        end
        chr[n] = c1 % UInt8                     # *p++ = (char)c1
    end
    c = Int(reinterpret(Int32, chr)[1])
    if !VALID_CODE_POINT(c)
        Sseterr(s, SIO_WARN, "Illegal UCS character")
        return UTF8_MALFORMED_REPLACEMENT
    end
    return c
end

# ORIGINAL (PORT-F3): the `case ENC_ANSI:` block of pl-stream.c `Sgetcode`: bytes are fed one by one to `mbrtowc`, which keeps
# the partial sequence in the stream's `mbstate`; `mberr:` answers the replacement character.
"The next character of an ENC_ANSI stream: -1 at end of file (also inside a sequence), U+FFFD for a bad sequence."
function get_ansi_code(s::IOSTREAM)::Int
    ansi_locale_init()
    st = s.mbstate
    if st === nothing
        st = zeros(UInt8, MBSTATE_BYTES)
        s.mbstate = st
    end
    while true
        c = get_byte(s)
        # upstream's `n` is never counted up, so EOF inside a sequence is the end of file too (no "EOF in multibyte Sequence")
        c == EOF && return c
        rc, wc = ansi_mbrtowc(c % UInt8, st)
        (rc == 1 || rc == 0) && return wc
        if rc == -1
            Sseterr(s, SIO_WARN, "Illegal multibyte Sequence")
            break                                       # goto mberr
        end                                             # else -2: incomplete
    end
    return UTF8_MALFORMED_REPLACEMENT
end

# PORT: pl-stream.c Sgetcode
# SYNC: 10.1.21 (the checks of ENC_ASCII, ENC_UTF8 and ENC_WCHAR)
# DIVERGES: ENC_ANSI asks libc's `mbrtowc` under the process LC_CTYPE (`ansi_locale_init`); ENC_WCHAR is `sizeof(wchar_t) == 4`
# native (little endian) bytes; upstream's `assert(0)` for another encoding is an `error`.
"The next character of `s` in its encoding, or -1 at end of file (pl-stream.c)."
function Sgetcode(s::IOSTREAM)::Int
    while true                                  # retry:
        enc = s.encoding
        if enc == ENC_OCTET || enc == ENC_ISO_LATIN_1
            c = get_byte(s)
        elseif enc == ENC_ASCII
            c = get_byte(s)
            c >= 128 && Sseterr(s, SIO_WARN, "non-ASCII character")
        elseif enc == ENC_UTF8
            c = get_byte(s)
            if c != EOF && (c & 0x80) != 0
                extra = UTF8_FBN(c)
                if extra < 1 || extra > 3               # only up to UNICODE_MAX
                    Sseterr(s, SIO_WARN, "Illegal UTF-8 start")
                    c = UTF8_MALFORMED_REPLACEMENT
                else
                    bytes = extra
                    code = UTF8_FBV(c, extra)
                    malformed = false
                    while extra > 0
                        c2 = get_byte(s)
                        if c2 == EOF || !ISUTF8_CB(c2)
                            Sseterr(s, SIO_WARN, "Illegal UTF-8 continuation")
                            c = UTF8_MALFORMED_REPLACEMENT
                            c2 != EOF && Sungetc(c2, s)
                            malformed = true
                            break
                        end
                        code = (code << 6) + (c2 & 0x3f)
                        extra -= 1
                    end
                    if !malformed
                        if code < utf8_min_code[bytes + 1] || code > UNICODE_MAX
                            Sseterr(s, SIO_WARN, "Illegal UTF-8 sequence")
                            c = UTF8_MALFORMED_REPLACEMENT
                        elseif IS_UTF16_SURROGATE(code)
                            Sseterr(s, SIO_WARN, "UTF-8 surrogate code point")
                            c = UTF8_MALFORMED_REPLACEMENT
                        else
                            c = code
                        end
                    end
                end
            end
        elseif enc == ENC_UTF16BE
            c = get_utf16(s, true)
        elseif enc == ENC_UTF16LE
            c = get_utf16(s, false)
        elseif enc == ENC_WCHAR
            c = get_wchar_code(s)
        elseif enc == ENC_ANSI
            c = get_ansi_code(s)
        else
            error("Sgetcode: unknown encoding $enc")    # assert(0)
        end
        # out:
        if c == Int('\r') && (s.flags & SIO_TEXT) != 0
            if s.newline == SIO_NL_DETECT
                s.newline = SIO_NL_DOS
                continue
            elseif s.newline == SIO_NL_DOS
                continue
            end
        end
        t = s.tee
        t !== nothing && t.magic == SIO_MAGIC && c != -1 && Sputcode(c, t)
        return S__updatefilepos(s, c)
    end
end

# PORT: pl-stream.c Speekcode
"The next character of `s`, left unread, or -1 at end of file (pl-stream.c)."
function Speekcode(s::IOSTREAM)::Int
    safe = -1
    if s.buffer == 0
        if (s.flags & SIO_NBUF) != 0
            Base.Libc.errno(EINVAL)
            return -1
        end
        S__setbuf(s, nothing, 0) == -1 && return -1
    end
    (s.flags & SIO_FEOF) != 0 && return -1
    if s.bufp + UNDO_SIZE > s.limitp && (s.flags & SIO_USERBUF) == 0
        safe = s.limitp - s.bufp
        copyto!(s.mem, s.buffer - safe, s.mem, s.bufp, safe)
    end
    start = s.bufp
    if s.position !== nothing
        psave = s.position
        s.position = nothing
        c = Sgetcode(s)
        s.position = psave
    else
        c = Sgetcode(s)
    end
    Sferror(s) != 0 && return -1
    s.flags &= ~(SIO_FEOF | SIO_FEOF2)
    if s.bufp > start
        s.bufp = start
    elseif c != -1
        @assert safe != -1
        s.bufp = s.buffer - safe
    end
    return c
end

# ── errors ──────────────────────────────────────────────────────────────────────────────────────

# PORT: pl-stream.c Sfeof
"Is `s` at its end: true, false, or -1 for an unbuffered stream (pl-stream.c)."
function Sfeof(s::IOSTREAM)::Int
    (s.flags & SIO_FEOF) != 0 && return 1
    s.bufp < s.limitp && return 0
    if (s.flags & SIO_NBUF) != 0
        Base.Libc.errno(EINVAL)
        return -1
    end
    S__fillbuf(s) == -1 && return 1
    s.bufp -= 1
    return 0
end

# PORT: pl-stream.c S__seterror
# DIVERGES: only a filter's control function knows `SIO_LASTERROR` (upstream's own sets answer -1 to it). `errno` is the C library's
# (`Libc.errno()`), as upstream: the function set that failed left its reason there (`S__io_errno` for one that a Julia IO
# throws). A caller that has the errno in a local (the seeks) passes it.
"Mark `s` as in error with `errnum` (`errno`) as its `io_errno`, unless it is in error already (pl-stream.c)."
function S__seterror(s::IOSTREAM, errnum::Int=Int(Base.Libc.errno()))::Int
    (s.flags & SIO_FERR) != 0 && return 0       # error already set
    s.io_errno = errnum
    if (s.flags & SIO_CLOSING) == 0 && s.functions == Sfilterfunctions   # s->handle is not already invalid
        msg = Ref{Union{Nothing, String}}(nothing)
        if S_control(s, SIO_LASTERROR, msg) == 0
            Sseterr(s, SIO_FERR, msg[])
            return 0
        end
    end
    Sseterr(s, SIO_FERR, nothing)
    return 0
end

# ORIGINAL (S13CIFIX6): C's `errno = e`, a store at the address the C library gives for the calling thread. `Base.Libc.errno(e)` is the same
# store inside a function of Julia's runtime (`jl_set_errno`), which AllocCheck reports as one that may allocate because its list does not name
# it; that form stays for the systems whose name for the address is not one of these two.
"Set the calling thread's `errno` to `e`."
function _set_errno(e::Cint)::Nothing
    @static if Sys.islinux()
        unsafe_store!(ccall(:__errno_location, Ptr{Cint}, ()), e)
    elseif Sys.isapple()
        unsafe_store!(ccall(:__error, Ptr{Cint}, ()), e)
    else
        Base.Libc.errno(e)
    end
    return nothing
end

# PORT: pl-stream.c Sferror
"1 if `s` is in error, 0 if not, -1 if it is not a stream (pl-stream.c)."
function Sferror(s::IOSTREAM)::Int
    s.magic == SIO_MAGIC && return (s.flags & SIO_FERR) != 0 ? 1 : 0
    _set_errno(Base.Libc.EINVAL)
    return -1
end

# PORT: pl-stream.c Sfpasteof
"1 if `s` was read past its end and that is an error, else 0; -1 if not a stream (pl-stream.c)."
function Sfpasteof(s::IOSTREAM)::Int
    s.magic == SIO_MAGIC &&
        return (s.flags & (SIO_FEOF2ERR | SIO_FEOF2)) == (SIO_FEOF2ERR | SIO_FEOF2) ? 1 : 0
    _set_errno(Base.Libc.EINVAL)
    return -1
end

# The functions below that drop a stream's record take the engine as their last argument: upstream's `PL_erase` and
# `PL_record` work on globals. `nothing` (a caller with no engine at hand) drops the record and keeps its atom references.
# ORIGINAL: `PL_erase(s->exception)` as seen from this file, which knows neither `record{T}` nor the local data: the method
# for `StreamException{T}` is in src/os/pl-file.jl.
"Give back what the record of a stream exception holds (nothing for a record that holds nothing)."
erase_stream_exception!(::AbstractLocalData, ::AbstractStreamException)::Nothing = nothing

# ORIGINAL: the `if ( s->exception ) { PL_erase(s->exception); s->exception = NULL; }` that pl-stream.c writes twice
# (`Sset_exception`, `unallocStream`).
"Erase and drop the recorded exception of `s`, if it has one."
function S__erase_exception(
    s::IOSTREAM, @nospecialize(ld::Union{Nothing, AbstractLocalData})
)::Nothing
    e = s.exception
    if e !== nothing
        # A dynamic call: neither type has its term type here, and a direct one infers `PL_erase` without it.
        ld === nothing || Base.invokelatest(erase_stream_exception!, ld, e[])
        s.exception = nothing
    end
    return nothing
end

# PORT: pl-stream.c SIO_ERROR_FLAGS
"The flags `Sclearerr` clears (pl-stream.c)."
const SIO_ERROR_FLAGS = SIO_FEOF | SIO_WARN | SIO_FERR | SIO_FEOF2 | SIO_TIMEOUT

# PORT: pl-stream.c Sclearerr
"Clear `s`'s error state, and that of every stream it filters (`downstream`) (pl-stream.c)."
function Sclearerr(s::IOSTREAM, ld::Union{Nothing, AbstractLocalData}=nothing)::Nothing
    us::Union{Nothing, IOSTREAM} = s
    while us !== nothing && us.magic == SIO_MAGIC
        us.flags &= ~SIO_ERROR_FLAGS
        us.io_errno = 0
        Sseterr(us, UInt32(0), nothing)
        Sset_exception(us, nothing, ld)
        us = us.downstream
    end
    return nothing
end

# The core of `Sset_exception` (pl-stream.c; the marker is on the wrapper `Sset_exception(ld, s, ex)` in src/os/pl-file.jl):
# the exception is a `StreamException{T}` already recorded (`record_t` of upstream's `term_t`: the recording and the
# clearing of an equal pending exception are the wrapper's); `ex === nothing` is upstream's `ex == 0`. Only `s` takes it:
# upstream's `for(; s; s = s->upstream)` returns at the end of its first round, so the filters on `s` keep their state and
# its `PL_duplicate_record` is never reached.
"Record `ex` as the pending exception of `s` and set `SIO_FERR`, or with `nothing` drop it and clear `SIO_FERR` and `SIO_WARN`: 0, -1 on a closed stream (pl-stream.c)."
function Sset_exception(
    s::IOSTREAM, ex::Union{Nothing, AbstractStreamException},
    ld::Union{Nothing, AbstractLocalData}=nothing
)::Int
    if s.magic == SIO_MAGIC
        nflags = if ex !== nothing
            ((s.flags & ~SIO_WARN) | SIO_FERR)
        else
            (s.flags & ~(SIO_FERR | SIO_WARN))
        end
        S__erase_exception(s, ld)
        ex === nothing || (s.exception = Ref{AbstractStreamException}(ex))
        s.flags = nflags
        return 0
    end
    Base.Libc.errno(Base.Libc.EINVAL)
    return -1
end

# PORT: pl-stream.c Sseterr
"Set the error flags (`SIO_WARN`, `SIO_FERR`) and message of `s` and of every filter on it (`upstream`) (pl-stream.c)."
function Sseterr(s::IOSTREAM, flags::UInt32, message::Union{Nothing, String})::Int
    us::Union{Nothing, IOSTREAM} = s
    while us !== nothing && us.magic == SIO_MAGIC
        us.flags = (us.flags & ~(SIO_WARN | SIO_FERR)) | flags
        us.message = message
        (us.flags & SIO_WARN) != 0 && @assert us.message !== nothing
        us = us.upstream
    end
    us === nothing && return 0
    Base.Libc.errno(Base.Libc.EINVAL)
    return -1
end

# PORT: pl-stream.c Sflush
"Write out `s`'s buffered output: 0, or -1 on error (pl-stream.c)."
function Sflush(s::IOSTREAM)::Int
    if s.buffer != 0 && (s.flags & SIO_OUTPUT) != 0
        S__flushbuf(s) < 0 && return -1
        # ORIGINAL: upstream's `S__flushbuf` hands the bytes to `write(2)`, which `fstat` sees at once; a Julia IO holds them in
        # its own buffer until it is flushed (as `Sunlock` does), or `Ssize` of a flushed file reads 0 (row d187).
        h = s.handle
        if s.functions == Siofunctions && h isa Sjulia_io && Sflush_julia_io(h) < 0
            S__seterror(s)
            return -1
        end
        rc = S_control(s, SIO_FLUSHOUTPUT, nothing)
        rc != SCONTROL_NONE && rc < 0 && return -1
    end
    return 0
end

# PORT: pl-stream.c SLOCK
"Lock the mutex of `s`, when it has one (pl-stream.c)."
function SLOCK(s::IOSTREAM)::Nothing
    m = s.mutex
    m === nothing || recursiveMutexLock(m)
    return nothing
end

# PORT: pl-stream.c SUNLOCK
"Release one level of the mutex of `s`, when it has one (pl-stream.c)."
function SUNLOCK(s::IOSTREAM)::Nothing
    m = s.mutex
    m === nothing || recursiveMutexUnlock(m)
    return nothing
end

# ORIGINAL: the write-out step of `Sunlock`, also used by the callers that hold no lock.
# A locked unbuffered stream has a temporary buffer (`S__lock`); `S__removebuf` writes it to the handle, and a Julia IO holds
# the bytes in its own buffer until `Sflush_julia_io` writes them out here; a failure is the stream's error (`S__seterror`) and -1.
"Write out an unbuffered output stream: 0, or -1 if that failed."
function S__writeout(s::IOSTREAM)::Int
    rval = 0
    if (s.flags & (SIO_NBUF | SIO_OUTPUT)) == (SIO_NBUF | SIO_OUTPUT)
        rval = S__removebuf(s)
        h = s.handle
        if s.functions == Siofunctions && h isa Sjulia_io && Sflush_julia_io(h) < 0
            S__seterror(s)
            rval = -1
        end
    end
    return rval
end

# PORT: pl-stream.c Sunlock
"Release `s`, locked by `Slock` or `StryLock`; the last release writes out an unbuffered output stream: 0, or -1 (pl-stream.c)."
function Sunlock(s::IOSTREAM)::Int
    rval = 0
    @assert s.locks > 0 "Sunlock of a stream that is not locked"
    s.locks -= 1
    s.locks == 0 && (rval = S__writeout(s))
    unalloc = Sunreference_free(s)
    SUNLOCK(s)
    unalloc && unallocStream(s)
    return rval
end

# ── creating and closing ────────────────────────────────────────────────────────────────────────

# PORT: pl-stream.c Snew
# DIVERGES: a standard stream (`SIO_STATIC`) keeps its descriptor's `FD_CLOEXEC` and its `SIO_ISATTY`: upstream's three are static
# records that `Snew` does not make (`_std_stream`, src/os/pl-file.jl). No `initStreamLocale` (it needs the engine: the stream's creators with an engine at hand call it, src/os/pl-locale.jl).
"A new stream over `handle` with `functions`, its flags `flags` (pl-stream.c)."
function Snew(
    handle::Union{Nothing, memfile, IOSTREAM, Sjulia_io}, flags::UInt32,
    functions::IOFUNCTIONS
)::IOSTREAM
    s = IOSTREAM()
    s.magic = SIO_MAGIC
    s.lastc = EOF
    s.flags = flags
    s.handle = handle
    s.functions = functions
    s.posbuf.lineno = 1
    if (flags & SIO_TEXT) != 0
        s.encoding = initEncoding()
        s.unicode_atoms = initUnicodeAtoms()
    else
        s.encoding = ENC_OCTET
    end
    CRLF_MAPPING && (s.newline = SIO_NL_DOS)
    (flags & SIO_RECORDPOS) != 0 && (s.position = s.posbuf)
    (flags & SIO_NOMUTEX) == 0 && (s.mutex = recursiveMutex())
    s.fileno = S__fileno(s)
    s.fileno >= 0 && (flags & SIO_STATIC) == 0 && _Snew_fileno!(s)
    return s
end

# ORIGINAL (S13PLAT6): the block of `Snew` for a stream on a descriptor (pl-stream.c:3595-3612).
"`SIO_ISATTY` for a terminal, on Windows a console; child processes do not inherit the descriptor of `s` (pl-stream.c)."
function _Snew_fileno!(s::IOSTREAM)::Nothing
    @static if Sys.iswindows()
        win32_get_console_mode(Swinhandle(s)) === nothing || (s.flags |= SIO_ISATTY)    # win_isconsole(s)
        win_set_cloexec(s.fileno, true)
    else
        _c_isatty(s.fileno) && (s.flags |= SIO_ISATTY)
        _c_fcntl(s.fileno, F_SETFD, FD_CLOEXEC)
    end
    return nothing
end

# A further method of `Snew` (the marker is on the first). DIVERGES: the engine `ld` is an
# argument, where upstream's `initEncoding`/`initUnicodeAtoms` take `LD` from the thread: the
# kernel passes the engine that runs. Typed by the supertype (this file is
# before `PL_local_data`), as the stream's registered local data is.
"`Snew` for the engine `ld`: a text stream takes `ld`'s encoding and `unicode_atoms` flag."
function Snew(
    ld::AbstractLocalData, handle::Union{Nothing, memfile, IOSTREAM, Sjulia_io},
    flags::UInt32, functions::IOFUNCTIONS
)::IOSTREAM
    s = Snew(handle, flags, functions)
    if (flags & SIO_TEXT) != 0
        e = ld::PL_local_data
        s.encoding = initEncoding(e)
        s.unicode_atoms = initUnicodeAtoms(e)
    end
    # pl-stream.c Snew: a new stream gets the current locale. Upstream's three standard streams are static records that `Snew` does not make:
    # initDefaultsStreamsLocale gives the first two the default locale, the error stream has none until set_locale/1.
    (flags & SIO_STATIC) == 0 && initStreamLocale(ld::PL_local_data, s)
    return s
end

# PORT: pl-stream.c close_hook as close_hooks
# DIVERGES: the hook is a Julia function of the stream; upstream's is a C function pointer, kept in a linked list
# (`close_hooks`) whose head is the hook registered last: here a vector, the newest first.
# The hooks `Sclosehook` registered, newest first; each is called with the stream a close finishes (pl-stream.c). A line comment, not a
# docstring: a docstring on a mutable constant leaves a `#N#val` binding that tools/lint_globals.jl reports and its allowlist cannot name.
const close_hooks = Function[]

# PORT: pl-stream.c Sclosehook
# DIVERGES: `hook` is a Julia function of one argument, the stream; no allocation fails (upstream answers -1 when `malloc`
# does not give the list cell).
"Register `hook`, to be called with every stream closed from now on: 0 (pl-stream.c)."
function Sclosehook(hook::Function)::Int
    pushfirst!(close_hooks, hook)
    return 0
end

# PORT: pl-stream.c run_close_hooks
# DIVERGES: a hook is called through `Base.invokelatest` (the list holds functions of any type, a call of an element is a
# dynamic dispatch the static analysis would report, upstream's is a call through a pointer); the stream's own hook
# `close_hook` is called with its `closure` first and cleared, as upstream does. A hook that registers another one does not see
# its own registration run for the stream being closed (upstream conses at the head of the list, which the walk has passed):
# the walk counts from the end of the vector, which a registration at its front does not move. (DIVERGES: `close_hook` and
# `closure` are held behind a `Base.RefValue`, `closure` is an `AbstractCloseClosure`, a NULL closure is `nothing`).
"Run the close hook of `s` and then every registered hook (pl-stream.c)."
function run_close_hooks(s::IOSTREAM)::Nothing
    hook = s.close_hook
    if hook !== nothing
        c = s.closure
        Base.invokelatest(hook[], c === nothing ? nothing : c[])
        s.close_hook = nothing
    end
    left = length(close_hooks)                  # for(p=close_hooks; p; p = p->next), counted from the list's end
    while left > 0
        Base.invokelatest(close_hooks[end - left + 1], s)
        left = min(left - 1, length(close_hooks))
    end
    return nothing
end

# A second method of `Snew` (the marker is on the first): the functions are the `AbstractSfilter` `impl` (the context and the
# callbacks together, where upstream gives a context and a table), `functions` must be `Sfilterfunctions`; the stream has no `handle`.
"A new stream over the filter functions `impl` (a `Snew(ctx, flags, &myfunctions)` of a package such as zlib4pl.c) (pl-stream.c)."
function Snew(impl::AbstractSfilter, flags::UInt32, functions::IOFUNCTIONS)::IOSTREAM
    @assert functions == Sfilterfunctions
    s = Snew(nothing, flags, functions)
    s.filter = Ref{AbstractSfilter}(impl)
    s.fileno = S__fileno(s)
    s.fileno >= 0 && _Snew_fileno!(s)           # a socket's (the block `Snew` runs before the filter is set)
    return s
end

# PORT: pl-stream.c Sset_filter
# DIVERGES: `unallocStream` frees nothing (Julia's
# GC owns the stream), `Srelease` only says whether it would have.
"""
Link `filter` to `parent` in a pipeline, or unlink the one on `parent` if `filter` is `nothing`: 0, or -1 (pl-stream.c).
If `parent` is an output stream: application -> filter -> parent; if it is an input stream: parent -> filter -> application.
The filter is referenced, so it is not freed, even if it is closed.
"""
function Sset_filter(
    parent::IOSTREAM, filter::Union{Nothing, IOSTREAM},
    ld::Union{Nothing, AbstractLocalData}=nothing
)::Int
    if parent.magic != SIO_MAGIC
        Base.Libc.errno(EINVAL)
        return -1
    end
    if filter !== nothing                                       # set filter
        if filter.magic != SIO_MAGIC
            Base.Libc.errno(EINVAL)
            return -1
        end
        Sreference(filter)
        Sreference(parent)
        @assert parent.upstream === nothing && filter.downstream === nothing
        parent.upstream = filter
        filter.downstream = parent
        filter.timeout = parent.timeout
    else                                                        # clear filter
        f = parent.upstream
        if f !== nothing
            @assert f.downstream === parent
            f.downstream = nothing
            parent.upstream = nothing
            Srelease(f, ld)                                     # unallocStream() if erased and unreferenced
            Srelease(parent, ld)
        end
    end
    return 0
end

# PORT: pl-stream.c S__mark_closed
# SYNC: 10.1.21
"Add `SIO_REF_CLOSED` to the references of `s`: the old value (pl-stream.c). See `Sunreference_free`."
S__mark_closed(s::IOSTREAM)::Int = Threads.atomic_or!(s.references, SIO_REF_CLOSED)

# PORT: pl-stream.c S__close
# DIVERGES: the engine a failure is reported in is the argument `ld` (upstream: the calling thread's
# GLOBAL_LD), by default the engine that registered the stream, and without one nothing is reported; `reportStreamError` is
# called through `Base.invokelatest` (src/os/pl-file.jl, included later); the stream is marked closed and
# `erased` (SYNC: 10.1.21, `S__mark_closed`; of `unallocStream` only the erase of the recorded exception is made, at its place, with
# `ld`; the hook of pl-file.c, `freeStream`, runs in `run_close_hooks` as upstream's does, for a stream an engine registered
# (`IOSTREAM.ld`); the kernel's closers call `freeStream` again, which is idempotent).
"Close `s`: 0, or -1 on error (pl-stream.c)."
function S__close(
    s::IOSTREAM, flags::Int, @nospecialize(ld::Union{Nothing, AbstractLocalData}=s.ld)
)::Int
    rval = 0
    if s.magic != SIO_MAGIC                     # already closed!?
        Base.Libc.errno(EINVAL)                 # also deals with erased streams
        s.io_errno = EINVAL
        return -1
    end
    (s.flags & SIO_CLOSING) != 0 && return rval # recursive
    if s.upstream !== nothing                   # a filter sits on this stream: it closes it
        Sseterr(s, SIO_FERR, "Locked by upstream filter")
        ld === nothing || Base.invokelatest(reportStreamError, ld, s)
        # Sunlock(s) of the caller's getStream; a `Sclose` of a stream nobody holds only writes out
        s.locks > 0 ? Sunlock(s) : S__writeout(s)
        return -1
    end

    if (flags & (SIO_CLOSE_TRYLOCK | SIO_CLOSE_FORCE)) != 0
        if !STRYLOCK(s)
            if (flags & SIO_CLOSE_FORCE) == 0
                Base.Libc.errno(Base.Libc.EDEADLK)
                return -1
            end
            s.mutex = nothing
        end
    else
        SLOCK(s)
    end

    s.flags |= SIO_CLOSING
    rval = S__removebuf(s)
    @static if Sys.iswindows()
        h = s.handle
        if (s.flags & SIO_ADVLOCK) != 0 && h isa Sjulia_io
            win_unlock_fd(S__julia_fd(h))
            s.flags &= ~SIO_ADVLOCK
        end
    end
    if S_close(s) < 0
        S__seterror(s)
        rval = -1
    end
    while s.locks > 0                           # remove buffer-locks
        rc = Sunlock(s)
        rval == 0 && (rval = rc)
    end
    # before the hooks, so an alias still names `s`; cannot throw error from AGC
    if rval < 0 && (flags & SIO_CLOSE_GC) == 0 && ld !== nothing
        Base.invokelatest(reportStreamError, ld, s)
    end
    run_close_hooks(s)                          # deletes Prolog registration
    s.magic = SIO_CMAGIC
    SUNLOCK(s)

    # `free(s->message)` is the collector's
    old = Ssetlocale(s, nothing)                # if ( s->locale ) releaseLocale(s->locale)
    if old !== nothing && ld !== nothing
        Base.invokelatest(free_stream_locale, ld, old)      # (the object: src/os/pl-locale.jl)
    end
    s.erased = true
    if SIO_REF_COUNT(S__mark_closed(s)) == 0
        s.mutex = nothing                       # unallocStream(s): recursiveMutexDelete(s->mutex)
        S__erase_exception(s, ld)               # unallocStream(): Julia's GC frees the rest
    end
    return rval
end

# PORT: pl-stream.c STRYLOCK
"Try to lock the mutex of `s`: false when another task holds it, true when it is taken or `s` has none (pl-stream.c)."
function STRYLOCK(s::IOSTREAM)::Bool
    m = s.mutex
    return !(m !== nothing && recursiveMutexTryLock(m) == EBUSY)
end

# ── close hooks (pl-stream.c) ───────────────────────────────────────────────────────────────────

# PORT: pl-stream.c Scleanup
# DIVERGES: the registered hooks only: the three standard streams are per local data here (`initIO`,
# src/os/pl-file.jl) and are made again by it; their locale, multibyte state and mutex go with the stream records.
# No caller: the list is the process's, not a database's, so `PL_cleanup` (src/pl-init.jl) leaves it to the other databases.
"Forget the registered close hooks (pl-stream.c)."
function Scleanup()::Nothing
    empty!(close_hooks)
    return nothing
end

# PORT: pl-stream.c Sclose
"Close `s`, a failure reported in the engine `ld` (by default the calling thread's): 0, or -1 on error (pl-stream.c)."
Sclose(
    s::IOSTREAM, @nospecialize(ld::Union{Nothing, AbstractLocalData}=_closing_ld(s.ld))
)::Int = S__close(s, 0, ld)

# ORIGINAL (S13ARCH): upstream's `LD` in `Sclose`: the engine of the calling thread, found from the engine that registered the
# stream (a filter's close hook closes its parent without an engine).
_closing_ld(::Nothing)::Nothing = nothing
function _closing_ld(@nospecialize(ld::AbstractLocalData))::AbstractLocalData
    # A dynamic call: this file does not know the term type, and a direct call would make inference go through the kernel without it.
    return Base.invokelatest(_callback_ld_of, ld)::AbstractLocalData
end

# PORT: pl-stream.c Sgcclose
"Close `s` as the garbage collector does, `flags` as `S__close` takes them: 0, or -1 on error (pl-stream.c)."
Sgcclose(
    s::IOSTREAM, flags::Int, ld::Union{Nothing, AbstractLocalData}=nothing
)::Int = S__close(s, SIO_CLOSE_GC | flags, ld)

# PORT: pl-stream.c S__lock
"Count a lock on `s`, whose mutex the caller holds; an unbuffered output stream gets a `TMPBUFSIZE` buffer at the first: 0, or -1 (the mutex released) for an erased stream or no buffer (pl-stream.c)."
function S__lock(s::IOSTREAM)::Int
    if s.erased
        SUNLOCK(s)
        return -1
    end
    if s.locks == 0
        if (s.flags & (SIO_NBUF | SIO_OUTPUT)) == (SIO_NBUF | SIO_OUTPUT) &&
            S__setbuf(s, nothing, TMPBUFSIZE) == -1
            SUNLOCK(s)
            return -1
        end
    end
    s.locks += 1
    Sreference(s)
    return 0
end

# PORT: pl-stream.c Slock
"Lock `s`: 0, or -1 if it is erased or an unbuffered output stream gets no temporary buffer (pl-stream.c)."
function Slock(s::IOSTREAM)::Int
    SLOCK(s)
    return S__lock(s)
end

# PORT: pl-stream.c StryLock
"Lock `s` if it is free: 0, or -1 if it is held, erased or gets no temporary buffer (pl-stream.c)."
function StryLock(s::IOSTREAM)::Int
    STRYLOCK(s) || return -1
    return S__lock(s)
end

# PORT: pl-stream.c unallocStream
# DIVERGES: nothing is freed (Julia's GC owns the stream and its mutex, which is dropped) but the recorded exception, erased when the
# engine `ld` is given: the result says
# whether upstream would have freed it (not a `SIO_STATIC` stream); the warning that the stream still has a Prolog
# `context` is written to `err` (upstream: `Sdprintf`, to `Serror`).
"Release `s` after its close: `true` unless it is a static stream; a stream still held by Prolog is warned of (pl-stream.c)."
function unallocStream(
    s::IOSTREAM, err::Union{IOStream, IOBuffer, Base.TTY, Base.PipeEndpoint},
    ld::Union{Nothing, AbstractLocalData}=nothing
)::Bool
    s.mutex = nothing                           # recursiveMutexDelete(s->mutex); PL_free(s->mutex)
    s.context != 0 && print(err, "WARNING: unallocStream(): stream has context??\n")
    S__erase_exception(s, ld)
    return (s.flags & SIO_STATIC) == 0
end
unallocStream(s::IOSTREAM)::Bool = unallocStream(s, _std_io(Base.stderr, 2))

# ORIGINAL: pl-stream.c's `Sreference` macro (pl-stream.h): `ATOMIC_INC(&(s)->references)`.
"Count one more reference to `s` (SWI-Stream.h)."
Sreference(s::IOSTREAM)::Int = Threads.atomic_add!(s.references, 1) + 1

# ORIGINAL: pl-stream.c's `Sunreference` macro (pl-stream.h): `ATOMIC_DEC(&(s)->references)`, the count after it.
"Count one reference to `s` less: the references left (SWI-Stream.h)."
Sunreference(s::IOSTREAM)::Int = Threads.atomic_sub!(s.references, 1) - 1

# PORT: pl-stream.h SIO_REF_CLOSED
# SYNC: 10.1.21
"Bit of a stream's references: `S__close` is done with it (pl-stream.h)."
const SIO_REF_CLOSED = 0x40000000 % Int

# PORT: pl-stream.h SIO_REF_COUNT
# SYNC: 10.1.21
"The count in the references `r` of a stream, without `SIO_REF_CLOSED` (pl-stream.h)."
SIO_REF_COUNT(r::Int)::Int = r & ~SIO_REF_CLOSED

# PORT: pl-stream.h Sunreference_free
# SYNC: 10.1.21
"""
Count one reference to `s` less; true if `s` is closed and that was the last (pl-stream.h). Exactly one of `S__close` and the last `Sunreference`
finds this state: the one that does must run `unallocStream`.
"""
Sunreference_free(s::IOSTREAM)::Bool = Sunreference(s) == SIO_REF_CLOSED

# PORT: pl-stream.c Sacquire
"Take a reference to `s`, which keeps a closed stream from being freed (pl-stream.c)."
function Sacquire(s::IOSTREAM)::IOSTREAM
    Sreference(s)
    return s
end

# PORT: pl-stream.c Srelease
# DIVERGES: of `unallocStream` only the erase of the recorded exception is made (Julia's GC owns the stream): the result says
# whether it would have run.
"Release a reference to `s`; true if `s` was erased and this was the last (pl-stream.c)."
function Srelease(s::IOSTREAM, ld::Union{Nothing, AbstractLocalData}=nothing)::Bool
    Sunreference_free(s) || return false
    S__erase_exception(s, ld)                   # unallocStream()
    return true
end

# PORT: pl-stream.c Sshare
"Give `s`, made without a mutex (`SIO_NOMUTEX`), one, held as often as `s` is locked, so that several threads may use it: 0 (pl-stream.c)."
function Sshare(s::IOSTREAM)::Int
    if s.mutex === nothing
        m = recursiveMutex()
        for _ in 1:(s.locks)
            recursiveMutexLock(m)
        end
        s.mutex = m
        s.flags &= ~SIO_NOMUTEX
    end
    return 0
end

# ── string I/O (pl-stream.c) ────────────────────────────────────────────────────────────────────

# PORT: pl-stream.c Sfgets
# DIVERGES: `buf` is a byte vector filled from index 1 (upstream's `char *`); the result is `buf`, or `nothing` where
# upstream answers NULL.
"Read bytes of `s` into `buf`, up to and including a newline, `n` at most: `buf`, or `nothing` at end of file with no byte read (pl-stream.c)."
function Sfgets(buf::Vector{UInt8}, n::Int, s::IOSTREAM)::Union{Nothing, Vector{UInt8}}
    q = 1
    while n > 0
        n -= 1
        c = Sgetc(s)
        if c == EOF
            buf[q] = 0x00
            return q == 1 ? nothing : buf
        else
            buf[q] = c % UInt8
            q += 1
            if c == Int('\n')
                n > 0 && (buf[q] = 0x00)
                return buf
            end
        end
    end
    return buf
end

# PORT: pl-stream.c Sfputs
# DIVERGES: the C string is a byte vector, read up to its first 0x00 or its end (a vector carries its length and need not
# hold a 0x00); a second method takes a `String` and writes its UTF-8 bytes, for a caller with a literal.
"Write the bytes of the C string `q` to `s`, each as a character: 0, or -1 (EOF) on error (pl-stream.c)."
function Sfputs(q::AbstractVector{UInt8}, s::IOSTREAM)::Int
    for b in q
        b == 0x00 && break
        Sputcode(Int(b), s) < 0 && return EOF
    end
    return 0
end
Sfputs(q::String, s::IOSTREAM)::Int = Sfputs(codeunits(q), s)

# ── seek (pl-stream.c) ──────────────────────────────────────────────────────────────────────────

# DIVERGES: Linux's values, as `ENOENT` and `EINVAL` below.
# (a comment, not a docstring, for each constant)
const EBADF = 9
const ESPIPE = 29

# PORT: pl-stream.c Sunit_size
# DIVERGES: `sizeof(wchar_t)` is 4 (Linux); every member of `IOENC` is covered, so the `default:` with its
# `assert(0)` is unwritten.
"The size in bytes of one unit of the stream's encoding (pl-stream.c)."
function Sunit_size(s::IOSTREAM)::Int
    enc = s.encoding
    (enc == ENC_UTF16BE || enc == ENC_UTF16LE) && return 2
    enc == ENC_WCHAR && return 4
    return 1
end

# ORIGINAL: upstream tests the function pointers `seek` and `seek64`: `S_has_seek` is "either of them", `S_has_seek_member`
# is `seek` alone (pl-file.c getRepositionableStream and `Ssize` ask only for that one). The sets of this file that seek have
# both; a filter says which it has (`Sfilter_seek_slots`). The memory functions and a Julia IO have one
# (upstream's `Sfilefunctions` and `Sttyfunctions` seek with `lseek`, which fails with ESPIPE on a pipe or a
# terminal); the string and stderr functions have none; `nullFunctions` has one (`Sseek_null`).
# PORT: pl-stream.c Spipefunctions as S_has_seek
# (`{Sread_pipe, Swrite_pipe, (Sseek_function)0, Sclose_pipe, Scontrol_pipe}`, pl-stream.c:4028-4034): a
# `popen` stream (`Sjulia_io.proc`) has no seek function, so `Stell64` answers -1 EINVAL where it records no position, `Sseek64` skips
# its buffer shortcut, and pl-file.c getRepositionableStream refuses it (rows d321, d341 of test_lane_d_swipl.jl).
"Whether the stream's function set can seek: it has `seek` or `seek64`."
function S_has_seek(s::IOSTREAM)::Bool
    s.functions == Sfilterfunctions && return Sseek_slots_filter(s) != 0
    return S_has_seek_builtin(s)
end

# ORIGINAL (S13FSEEK): `s->functions->seek != NULL` (see `S_has_seek`).
"Whether the stream's function set has `seek` (a set with `seek64` alone answers false)."
function S_has_seek_member(s::IOSTREAM)::Bool
    s.functions == Sfilterfunctions &&
        return (Sseek_slots_filter(s) & SSLOT_SEEK) != 0
    return S_has_seek_builtin(s)
end

# ORIGINAL (S13FSEEK): the sets of the closed enum, whose two seek pointers are NULL together or neither.
"Whether one of the kernel's own function sets can seek."
function S_has_seek_builtin(s::IOSTREAM)::Bool
    s.functions == Smemfunctions && return true
    s.functions == Snullfunctions && return true
    h = s.handle
    return s.functions == Siofunctions && h isa Sjulia_io && h.proc === nothing
end

# PORT: pl-stream.c Sseek_file64 as Sseek_julia_io
# DIVERGES: a file (`IOStream`) is seeked by `lseek(fd, pos, whence)`, as upstream; bytes that Julia had read ahead before the
# stream was made on the IO are taken off a relative seek and dropped (Julia's `seek`). A buffer (`IOBuffer`), which Julia's
# `seek` clamps without a word, is bounds-checked: a position before its start or after its end is EINVAL. A terminal or a
# pipe is ESPIPE, as `lseek` says; a closed IO is EBADF. Where `lseek` leaves the reason in `errno`, it is returned with
# the position.
"Seek the Julia IO `h` holds to `pos` as `whence` says: the new position and 0, or -1 and the errno."
function Sseek_julia_io(h::Sjulia_io, pos::Int64, whence::Int)::Tuple{Int64, Int}
    io = h.io
    if io isa IOStream
        fdnum = S__iofd(io)
        fdnum < 0 && return (Int64(-1), EBADF)
        held = Int64(bytesavailable(io))
        whence == SIO_SEEK_CUR && (pos -= held)
        rc = Int64(@ccall jl_lseek(fdnum::Cint, pos::Int64, whence::Cint)::Int64)
        rc == -1 && return (Int64(-1), Int(Base.Libc.errno()))
        held > 0 && seek(io, rc)
        return (rc, 0)
    elseif io isa IOBuffer
        isopen(io) || return (Int64(-1), EBADF)
        here = Int64(position(io))
        seekend(io)
        size = Int64(position(io))
        seek(io, here)
        if whence == SIO_SEEK_SET
            target = pos
        elseif whence == SIO_SEEK_CUR
            target = here + pos
        elseif whence == SIO_SEEK_END
            target = size + pos
        else
            return (Int64(-1), EINVAL)
        end
        0 <= target <= size || return (Int64(-1), EINVAL)
        target == here || seek(io, target)
        return (target, 0)
    end
    return (Int64(-1), ESPIPE)                          # a terminal or a pipe
end

# ORIGINAL: `(*s->functions->seek64)(s->handle, pos, whence)`: the function set's seek on its handle, and what it
# leaves in `errno` (`Sseek_memfile64`: EINVAL for each of its failures; `Sseek_julia_io`: see there). A set whose
# seek is NULL is ESPIPE.
"Seek `s`'s handle to `pos` as `whence` (`SIO_SEEK_*`) says: the new position and 0, or -1 and the errno."
function S_seek64(s::IOSTREAM, pos::Int64, whence::Int)::Tuple{Int64, Int}
    h = s.handle
    if s.functions == Smemfunctions && h isa memfile
        r = Sseek_memfile64(h, pos, whence)
        return (r, r < 0 ? EINVAL : 0)
    end
    if s.functions == Siofunctions && h isa Sjulia_io
        return Sseek_julia_io(h, pos, whence)
    end
    if s.functions == Snullfunctions
        r = Sseek_null(pos, whence)
        return (r, r < 0 ? EINVAL : 0)
    end
    s.functions == Sfilterfunctions && return Sseek_filter(s, pos, whence)
    return (Int64(-1), ESPIPE)
end

# ORIGINAL: the label `update:` of `Sseek64`: the stream is repositioned to `pos`.
"Record that `s` now stands at byte `pos`: off its end, its line number and column marked unknown (pl-stream.c `update:`)."
function S__seek_update(s::IOSTREAM, pos::Int64)::Nothing
    s.flags &= ~(SIO_FEOF | SIO_FEOF2)                  # not on eof of file anymore
    p = s.position
    if p !== nothing
        s.flags |= (SIO_NOLINENO | SIO_NOLINEPOS)       # no update this
        Sresetesc(p)
        p.byteno = pos
        p.charno = div(pos, Sunit_size(s))              # compatibility
    end
    return nothing
end

# PORT: pl-stream.c Sseek64 as Sseek64_errno
# DIVERGES: upstream leaves the reason of a failure in the global `errno`, which pl-file.c's seek/4 reads; here it
# is a local, passed to `S__seterror` and returned beside the result (0 on success). The `goto update` is
# `S__seek_update`. A function set has one seek, so the branch for the 32-bit `seek`, with its `LONG_MAX` test and
# `EINVAL`, is unwritten. `nbufp` is an index into `mem`.
"""
Re-position the stream to byte `pos` (`whence`): 0 and 0, or -1 and the errno (pl-stream.c). First tries to move the
read pointer in the buffer; else flushes, drops the buffer and asks the function set.
"""
function Sseek64_errno(s::IOSTREAM, pos::Int64, whence::Int)::Tuple{Int, Int}
    if (s.flags & SIO_INPUT) != 0 && s.limitp > s.buffer # something there
        now = Stell64(s)
        if now != -1
            nbufp = Int64(-1)
            if whence == SIO_SEEK_CUR
                nbufp = s.bufp + pos
                newpos = now + pos
            elseif whence == SIO_SEEK_SET
                nbufp = s.bufp + (pos - now)
                newpos = pos
            else
                newpos = Int64(-1)                      # should not happen
            end
            if nbufp >= s.buffer && nbufp < s.limitp
                s.bufp = Int(nbufp)
                S__seek_update(s, newpos)
                return (0, 0)
            end
        end
    end

    if !S_has_seek(s)
        S__seterror(s, ESPIPE)
        return (-1, ESPIPE)
    end

    Sflush(s)

    s.bufp = s.buffer
    (s.flags & SIO_INPUT) != 0 && (s.limitp = s.buffer)

    if whence == SIO_SEEK_CUR
        pos += Stell64(s)
        whence = SIO_SEEK_SET
    end

    newpos, errnum = S_seek64(s, pos, whence)

    if newpos < 0
        S__seterror(s, errnum)
        return (-1, errnum)
    end

    S__seek_update(s, newpos)
    return (0, 0)
end

# ORIGINAL: `Sseek64`'s own result, for a caller that does not read `errno` (see `Sseek64_errno`).
"Re-position the stream to byte `pos` (`whence`): 0, or -1 (pl-stream.c `Sseek64`)."
Sseek64(s::IOSTREAM, pos::Int64, whence::Int)::Int = first(Sseek64_errno(s, pos, whence))

# PORT: pl-stream.c Sseek
"`Sseek64` with a `long` position (pl-stream.c)."
Sseek(s::IOSTREAM, pos::Int, whence::Int)::Int = Sseek64(s, Int64(pos), whence)

# PORT: pl-stream.c Stell64
# DIVERGES: as `Sseek64_errno`, the `EINVAL` is passed to `S__seterror`; one seek per function set.
"The current position in the file in bytes, or -1 (pl-stream.c)."
function Stell64(s::IOSTREAM)::Int64
    p = s.position
    p !== nothing && return p.byteno
    if S_has_seek(s)
        pos = first(S_seek64(s, Int64(0), SIO_SEEK_CUR))
        if s.buffer != 0                                # open
            off = Int64(s.bufp - s.buffer)
            (s.flags & SIO_INPUT) != 0 && (off -= s.limitp - s.buffer)
            pos += off
        end
        return pos
    end
    S__seterror(s, EINVAL)
    return Int64(-1)
end

# PORT: pl-stream.c Stell
# DIVERGES: as `Stell64`, the `EINVAL` is passed to `S__seterror`.
"`Stell64` as a `long`: -1 if the position is not (pl-stream.c)."
function Stell(s::IOSTREAM)::Int
    pos = Stell64(s)
    pos == -1 && return -1
    pos <= typemax(Clong) && return Int(pos)
    S__seterror(s, EINVAL)
    return -1
end

# PORT: pl-stream.c Ssize
# DIVERGES: a set without a seek function sets `ESPIPE` as upstream.
"The size of the data object `s` reads or writes, or -1 (pl-stream.c)."
function Ssize(s::IOSTREAM)::Int64
    size = Ref(Int64(0))
    S_control(s, SIO_GETSIZE, size) == 0 && return size[]
    if S_has_seek_member(s)                             # `if ( s->functions->seek )`
        here = Stell64(s)
        local enddata::Int64
        if Sseek64(s, Int64(0), SIO_SEEK_END) == 0
            enddata = Stell64(s)
        else
            enddata = Int64(-1)
        end
        Sseek64(s, here, SIO_SEEK_SET)

        return enddata
    end

    S__seterror(s, ESPIPE)
    return Int64(-1)
end

# ── fread, fwrite (pl-stream.c) ─────────────────────────────────────────────────────────────────

# PORT: pl-stream.c Sfread
# DIVERGES: `data` is a byte vector filled from index 1 (upstream's `void *`); `size` and `elms` are `Int` (upstream's
# `size_t`).
"Read `elms` elements of `size` bytes from `s` into `data`: the number of whole elements read (pl-stream.c)."
function Sfread(data::Vector{UInt8}, size::Int, elms::Int, s::IOSTREAM)::Int
    chars = size * elms
    bi = 1                                      # `buf`: the next index of `data`
    if s.position !== nothing
        while chars > 0
            c = Sgetc(s)
            c == EOF && break
            data[bi] = c % UInt8
            bi += 1
            chars -= 1
        end
    else
        while chars > 0
            if s.bufp < s.limitp
                avail = s.limitp - s.bufp
                if chars <= avail
                    copyto!(data, bi, s.mem, s.bufp, chars)
                    s.bufp += chars
                    return elms
                else
                    copyto!(data, bi, s.mem, s.bufp, avail)
                    chars -= avail
                    bi += avail
                    s.bufp += avail
                end
            end
            c = S__fillbuf(s)
            c == EOF && break
            data[bi] = c % UInt8
            bi += 1
            chars -= 1
        end
    end
    return (size * elms - chars) ÷ size
end

# PORT: pl-stream.c Sfwrite
# DIVERGES: `data` is a byte vector (upstream's `void *`); the method with `from` reads it from that index, for a caller
# that has a position in a buffer (upstream passes a pointer into it), and the form without reads from index 1; `size`
# and `elms` are `Int` (upstream's `size_t`).
"Write `elms` elements of `size` bytes of `data` from index `from` to `s`: the number of whole elements written (pl-stream.c)."
function Sfwrite(data::Vector{UInt8}, from::Int, size::Int, elms::Int, s::IOSTREAM)::Int
    chars = size * elms
    bi = from                                   # `buf`: the next index of `data`
    while chars > 0
        Sputc(Int(data[bi]), s) < 0 && break
        bi += 1
        chars -= 1
    end
    return (size * elms - chars) ÷ size
end
Sfwrite(data::Vector{UInt8}, size::Int, elms::Int, s::IOSTREAM)::Int =
    Sfwrite(data, 1, size, elms, s)

# ── pending input (pl-stream.c) ─────────────────────────────────────────────────────────────────

# PORT: SWI-Stream.h SIO_RP_BLOCK
"`Sread_pending` flag: wait for new input if nothing is buffered (SWI-Stream.h)."
const SIO_RP_BLOCK = 1
# PORT: SWI-Stream.h SIO_RP_NOPOS
"`Sread_pending` flag: do not update the position (SWI-Stream.h)."
const SIO_RP_NOPOS = 2

# PORT: pl-stream.c Sread_pending
# DIVERGES: `buf` is a byte vector filled from index 1 (upstream's `char *`).
"Read what is buffered on `s` (at most `limit` bytes) into `buf`; with `SIO_RP_BLOCK` fill the buffer first if it is empty: the count, 0 at end of file, -1 on error (pl-stream.c)."
function Sread_pending(s::IOSTREAM, buf::Vector{UInt8}, limit::Int, flags::Int)::Int
    done = 0
    if s.bufp >= s.limitp && (flags & SIO_RP_BLOCK) != 0
        c = S__fillbuf(s)
        if c < 0
            (s.flags & SIO_FEOF) != 0 && Sfpasteof(s) != 1 && return 0
            return c
        end
        buf[1] = c % UInt8
        limit -= 1
        done = 1
    end
    n = s.limitp - s.bufp
    n > limit && (n = limit)
    copyto!(buf, done + 1, s.mem, s.bufp, n)
    p = s.position
    if p !== nothing && (flags & SIO_RP_NOPOS) == 0
        for f in 1:(done + n)
            update_linepos(s, Int(buf[f]))
            p.charno += 1
        end
    end
    s.bufp += n
    return done + n
end

# PORT: pl-stream.c bomdefs
"The byte order marks `ScheckBOM` recognises: the encoding they announce and their bytes (pl-stream.c)."
const bomdefs = (
    (ENC_UTF8, (0xef, 0xbb, 0xbf)),
    (ENC_UTF16BE, (0xfe, 0xff)),
    (ENC_UTF16LE, (0xff, 0xfe))
)

# PORT: pl-stream.c ScheckBOM
"Detect a byte order mark at the start of the input stream `s`, switch to its encoding and skip it: 0, or -1 (pl-stream.c)."
function ScheckBOM(s::IOSTREAM)::Int
    if (s.flags & SIO_NBUF) != 0
        Base.Libc.errno(EINVAL)
        return -1
    end
    while true
        avail = s.limitp - s.bufp
        for (enc, bom) in bomdefs
            n = length(bom)
            if avail >= n && all(i -> s.mem[s.bufp + i - 1] == bom[i], 1:n)
                s.encoding = enc
                s.bufp += n
                s.flags |= SIO_BOM
                s.position !== nothing && (s.position.byteno += n)
                return 0
            end
        end
        avail >= 4 && return 0                              # longest BOM
        if S__fillbuf(s) == -1
            s.flags &= ~SIO_FEOF
            return 0                                        # empty stream
        end
        s.bufp -= 1
    end
end

# PORT: pl-stream.c SwriteBOM
"Write a byte order mark if `s`'s encoding has one: 0, or -1 on error (pl-stream.c)."
function SwriteBOM(s::IOSTREAM)::Int
    enc = s.encoding
    if enc == ENC_UTF8 || enc == ENC_UTF16LE || enc == ENC_UTF16BE
        if Sputcode(Int(0xfeff), s) != -1
            s.flags |= SIO_BOM
            return 0
        end
        return -1
    end
    return 0
end

# ── memory files ────────────────────────────────────────────────────────────────────────────────

# PORT: pl-stream.c S__memfile_nextsize
"The size a memory file grows to, to hold `needed` bytes: 512, doubled (pl-stream.c)."
function S__memfile_nextsize(needed::Int)::Int
    size = 512
    while size < needed
        size *= 2
    end
    return size
end

# PORT: pl-stream.c Swrite_memfile
"Append the `size` bytes of `buf` from `from` to the memory file (pl-stream.c)."
function Swrite_memfile(mf::memfile, buf::Vector{UInt8}, from::Int, size::Int)::Int
    if mf.here + size + 1 >= mf.allocated
        ns = S__memfile_nextsize(mf.here + size + 1)
        old = mf.buffer
        if mf.allocated == 0 || !mf.malloced
            nb = zeros(UInt8, ns)
            if !mf.malloced
                old !== nothing && copyto!(nb, 1, old, 1, min(mf.allocated, length(old)))
                mf.malloced = true
            end
        else
            nb = zeros(UInt8, ns)               # realloc()
            old !== nothing && copyto!(nb, 1, old, 1, length(old))
        end
        mf.allocated = ns
        mf.bufferp[] = mf.buffer = nb
    end
    b = mf.buffer::Vector{UInt8}
    copyto!(b, mf.here + 1, buf, from, size)
    mf.here += size
    if mf.here > mf.size
        mf.size = mf.here
        sp = mf.sizep
        sp !== nothing && (sp[] = mf.size)      # make externally known
        b[mf.size + 1] = 0x00
    end
    return size
end

# PORT: pl-stream.c Sread_memfile
"Read up to `size` bytes of the memory file into `buf` at `from` (pl-stream.c)."
function Sread_memfile(mf::memfile, buf::Vector{UInt8}, from::Int, size::Int)::Int
    if size + mf.here > mf.size
        size = mf.here > mf.size ? 0 : mf.size - mf.here
    end
    b = mf.buffer
    size > 0 && b !== nothing && copyto!(buf, from, b, mf.here + 1, size)
    mf.here += size
    return size
end

# PORT: pl-stream.c Sseek_memfile64
"Move the memory file's position (pl-stream.c)."
function Sseek_memfile64(mf::memfile, offset::Int64, whence::Int)::Int64
    if whence == SIO_SEEK_SET
    elseif whence == SIO_SEEK_CUR
        offset += mf.here
    elseif whence == SIO_SEEK_END
        offset = mf.size - offset
    else
        Base.Libc.errno(EINVAL)
        return -1
    end
    if offset < 0 || offset > mf.size
        Base.Libc.errno(EINVAL)
        return -1
    end
    mf.here = Int(offset)
    return offset
end

# PORT: pl-stream.c Sclose_memfile
"Close the memory file (pl-stream.c)."
function Sclose_memfile(mf::memfile)::Int
    mf.free_on_close && (mf.buffer = nothing)
    return 0
end

# PORT: pl-stream.c Sopenmem
# DIVERGES: `bufp` and `sizep` are references (a `nothing` buffer for NULL; `nothing` for no size
# reference); the buffer read in mode "r" is `bufp[]`.
"""
A stream on memory (pl-stream.c): mode `"r"` reads the `sizep[]` bytes of `bufp[]` (all of them up
to a 0 byte if `sizep` is `nothing` or -1); mode `"w"` writes into a buffer that grows, `bufp[]`
and `sizep[]` updated as it does.
"""
function Sopenmem(
    bufp::Base.RefValue{Union{Nothing, Vector{UInt8}}},
    sizep::Union{Nothing, Base.RefValue{Int}}, mode::String
)::Union{Nothing, IOSTREAM}
    flags = SIO_FBUF | SIO_RECORDPOS | SIO_NOMUTEX | SIO_TEXT
    mf = memfile(0, 0, nothing, 0, bufp[], bufp, false, false)
    i = 1
    m = codeunits(mode)
    while i <= length(m)
        c = Char(m[i])
        if c == 'r'
            flags |= SIO_INPUT
            b = mf.buffer
            if sizep === nothing || sizep[] == -1
                z = b === nothing ? nothing : findfirst(==(0x00), b)
                size = if b === nothing
                    0
                elseif z === nothing
                    length(b)
                else
                    z - 1
                end
            else
                size = sizep[]
            end
            mf.size = size
            mf.allocated = size + 1
        elseif c == 'w'
            flags |= SIO_OUTPUT
            mf.size = 0
            mf.allocated = sizep !== nothing ? sizep[] : 0
            (mf.buffer === nothing || (i < length(m) && Char(m[i + 1]) == 'a')) &&
                (mf.malloced = true)
            b = mf.buffer
            b !== nothing && !isempty(b) && (b[1] = 0x00)
            sizep !== nothing && (sizep[] = mf.size)
        elseif c == 'b'
            flags &= ~SIO_TEXT
        elseif c == 'F'
            mf.free_on_close = true
        else
            Base.Libc.errno(EINVAL)
            return nothing
        end
        i += 1
    end
    mf.sizep = sizep
    mf.here = 0
    s = Snew(mf, flags, Smemfunctions)
    s.newline = SIO_NL_POSIX
    return s
end

# A further method of `Sopenmem` (the marker is on the first).
# DIVERGES: the engine is an argument, as in `Snew`'s method with `ld`.
"`Sopenmem` for the engine `ld`: a text stream takes its encoding and `unicode_atoms` flag."
function Sopenmem(
    ld::AbstractLocalData, bufp::Base.RefValue{Union{Nothing, Vector{UInt8}}},
    sizep::Union{Nothing, Base.RefValue{Int}}, mode::String
)::Union{Nothing, IOSTREAM}
    s = Sopenmem(bufp, sizep, mode)
    s === nothing && return nothing
    if (s.flags & SIO_TEXT) != 0
        e = ld::PL_local_data
        s.encoding = initEncoding(e)
        s.unicode_atoms = initUnicodeAtoms(e)
    end
    initStreamLocale(ld::PL_local_data, s)          # pl-stream.c Snew, which Sopenmem calls
    return s
end

# ── strings ─────────────────────────────────────────────────────────────────────────────────────

# PORT: pl-stream.c Sread_string
"A string stream has nothing more to read (pl-stream.c)."
Sread_string(::IOSTREAM, ::Vector{UInt8}, ::Int, ::Int)::Int = 0          # signal EOF

# PORT: pl-stream.c Swrite_string
"A string stream cannot grow (pl-stream.c)."
function Swrite_string(::IOSTREAM, ::Vector{UInt8}, ::Int, ::Int)::Int
    Base.Libc.errno(Base.Libc.ENOSPC)           # signal error
    return -1
end

# PORT: pl-stream.c Sclose_string
"Close a string stream, an output one 0-terminated (pl-stream.c)."
function Sclose_string(s::IOSTREAM)::Int
    if (s.flags & SIO_OUTPUT) != 0
        if s.bufp < s.limitp
            s.mem[s.bufp] = 0x00
            s.bufp += 1
            return 0
        end
        Base.Libc.errno(Base.Libc.ENOSPC)       # signal error
        return -1
    end
    return 0                                    # input string
end

# PORT: pl-stream.c Sopen_string
# DIVERGES: no static stream argument (`s`); `size` -1 reads up to the first 0 byte; Julia's GC
# owns the stream; `fileno` is -1 (none), where upstream's `memset` leaves the number 0 of the standard input.
"""
A stream on the user's byte vector `buf` (pl-stream.c): mode `"r"` reads its first `size` bytes,
`"w"` writes into it; ISO Latin-1, as upstream opens it (`Sopen_text` sets the text's encoding).
"""
function Sopen_string(buf::Vector{UInt8}, size::Int, mode::String)::Union{Nothing, IOSTREAM}
    flags = SIO_FBUF | SIO_USERBUF
    s = IOSTREAM()
    s.lastc = 0                                 # memset(s, 0, sizeof(IOSTREAM))
    s.mem = buf
    s.buffer = 1
    s.bufp = 1
    s.unbuffer = 1
    s.handle = s                                # for Sclose_string()
    s.functions = Sstringfunctions
    s.encoding = ENC_ISO_LATIN_1
    s.unicode_atoms = initUnicodeAtoms()
    m = isempty(mode) ? ' ' : first(mode)
    if m == 'r'
        if size == -1
            z = findfirst(==(0x00), buf)
            size = z === nothing ? length(buf) : z - 1
        end
        flags |= SIO_INPUT
    elseif m == 'w'
        flags |= SIO_OUTPUT
    else
        Base.Libc.errno(EINVAL)
        return nothing
    end
    s.flags = flags
    s.limitp = 1 + size
    s.magic = SIO_MAGIC
    return s
end

# A further method of `Sopen_string` (the marker is on the first).
# DIVERGES: the engine is an argument, as in `Snew`'s method with `ld`.
"`Sopen_string` for the engine `ld`: the stream takes `ld`'s `unicode_atoms` flag."
function Sopen_string(
    ld::AbstractLocalData, buf::Vector{UInt8}, size::Int, mode::String
)::Union{Nothing, IOSTREAM}
    s = Sopen_string(buf, size, mode)
    s === nothing && return nothing
    s.unicode_atoms = initUnicodeAtoms(ld::PL_local_data)
    return s
end

# ── a Julia IO (ORIGINAL: in place of the OS file functions) ────────────────────────────────────

# ORIGINAL: what is `(int)(intptr_t)handle` upstream. `Base.fd` has a method for a file only (Julia 1.13.4); a terminal or a pipe
# is asked through `Base._fd`, which answers an invalid descriptor (-1) for an IO that was closed.
"The file descriptor of the Julia IO `h` holds, or -1: a buffer or a closed IO has none."
function S__julia_fd(h::Sjulia_io)::Int
    io = h.io
    io isa IOBuffer && return -1
    io isa IOStream && return Int(S__iofd(io))
    @static Sys.iswindows() && return -1        # a console or a pipe of libuv is a HANDLE, which has no file number
    rawfd::RawFD = Base._fd(io)
    return Int(Base.cconvert(Cint, rawfd))      # RawFD is a primitive type (Julia 1.13): its number is not a field
end

# ORIGINAL: the C's `fstat(fd, &buf)`.
"What `fstat(2)` says of the descriptor `fd`, or `nothing`."
function S__fstat(fd::Int)::Union{Nothing, Base.Filesystem.StatStruct}
    fd >= 0 || return nothing
    st = try
        stat(RawFD(fd))
    catch e
        e isa Base.IOError || rethrow()
        return nothing
    end
    return st.ioerrno == 0 ? st : nothing
end

# PORT: SWI-Stream.h EPLEXCEPTION
"The `errno` that says \"there is a Prolog exception\": `PL_handle_signals` failed in the system call's place (SWI-Stream.h)."
const EPLEXCEPTION = 1001

# ORIGINAL: a failed `read(2)`, `write(2)` or `close(2)` leaves its reason in `errno`; a Julia IO throws it: a file a
# `SystemError` (its `errnum`), a pipe or a terminal a `Base.IOError` whose code is libuv's, `-errno` on this platform
# (`UV_EOF` and its like, below -4000, are no errno), or 0 for "stream is closed or unusable". That one, the `ArgumentError`
# and the `EOFError` of a closed IO are a call on a closed descriptor: EBADF.
"The `errno` of the failed system call that the exception `e` of a Julia IO reports."
function S__io_errno(e::Union{SystemError, Base.IOError, ArgumentError, EOFError})::Int
    e isa SystemError && return Int(e.errnum)
    if e isa Base.IOError
        code = os_uv_errno(e.code)
        0 < code < 4000 && return code
    end
    return EBADF
end

# ORIGINAL: the descriptor that is the `handle` itself upstream; `Base.fd` of a closed file is not asked for.
"The file descriptor of the file `io`, or -1 when it was closed."
function S__iofd(io::IOStream)::Cint
    isopen(io) || return Cint(-1)
    rawfd::RawFD = Base.fd(io)
    return Base.cconvert(Cint, rawfd)
end

# ORIGINAL (S13PLAT6): the size and the answer of `read` and `write`: `size_t` and `ssize_t`, on Windows `unsigned int` and `int`.
const _crt_size_t = Sys.iswindows() ? Cuint : Csize_t
const _crt_ssize_t = Sys.iswindows() ? Cint : Cssize_t

# PORT: pl-stream.c Sread_file as Sread_julia_io
# DIVERGES: from a Julia IO, where upstream reads a file descriptor. A file (`IOStream`) is read by `read(2)` on its
# descriptor, as upstream (a directory answers EISDIR); the bytes Julia had read ahead before the stream was made on the IO
# come first. The call is `gc_safe`: it may block (a FIFO), and the other threads' garbage collector does not wait for it. A
# pipe or a terminal belongs to Julia's event loop: it is waited on there, and answers what it has once the first byte is
# there, as `read(2)` does (the read timeout of `S__fillbuf` depends on it). `s` is the stream that reads, which leads to the
# engine whose signals end the wait (`S__engine`). The pipe of a child (`h.proc`) is a descriptor like the others, on Windows
# Julia's; its EINTR is the caller's, as in `Sread_pipe`, so the stream can be read again after a signal's exception.
"Read up to `size` bytes of the IO into `buf` at `from`: the count, 0 at its end, -1 on error (`errno` set)."
function Sread_julia_io(
    h::Sjulia_io, buf::Vector{UInt8}, from::Int, size::Int,
    s::Union{Nothing, IOSTREAM}=nothing
)::Int
    size <= 0 && return 0
    checkbounds(buf, from:(from + size - 1))
    io = h.io
    if io isa IOStream
        fdnum = S__iofd(io)
        if fdnum < 0
            Base.Libc.errno(EBADF)
            return -1
        end
        held = min(Int(bytesavailable(io)), size)
        if held > 0
            for i in 0:(held - 1)
                buf[from + i] = read(io, UInt8)
            end
            return held
        end
        while true
            bytes = _crt_ssize_t(-1)
            if S__await_fd(h, fdnum, _POLLIN, s) == 0
                bytes = GC.@preserve buf @crt_ccall gc_safe = true read(
                    fdnum::Cint, pointer(buf, from)::Ptr{Cvoid}, size::_crt_size_t
                )::_crt_ssize_t
            end
            (bytes == -1 && Base.Libc.errno() == Base.Libc.EINTR) || return Int(bytes)
            h.proc === nothing || return -1                 # Sread_pipe: S__fillbuf answers the EINTR
            if S__handle_signals(s) < 0
                Base.Libc.errno(EPLEXCEPTION)
                return -1
            end
        end
    end
    if io isa Union{Base.TTY, Base.PipeEndpoint}
        if io.status == Base.StatusOpen && !isreadable(io)  # opened for writing only: read(2) answers EBADF, Julia's start_reading throws
            Base.Libc.errno(EBADF)
            return -1
        end
        while S__await_uv(io, s) < 0                        # errno == EINTR
            h.proc === nothing || return -1
            if S__handle_signals(s) < 0
                Base.Libc.errno(EPLEXCEPTION)
                return -1
            end
        end
    end
    try
        eof(io) && return 0
        n = min(max(bytesavailable(io), 1), size)
        return Int(readbytes!(io, view(buf, from:(from + n - 1)), n))
    catch e
        e isa Union{Base.IOError, ArgumentError, EOFError} || rethrow()
        Base.Libc.errno(S__io_errno(e))
        return -1
    end
end

# ORIGINAL (S13ROWS11): Linux says POLLOUT for a pipe when a page of it is free: its PIPE_BUF.
"The bytes that a pipe which `poll(2)` calls writable takes without a wait."
const S_PIPE_ROOM = 4096

"The bytes of `size` to give one `write(2)` on the descriptor `fdnum` of `h`: all, or what a pipe takes without a wait."
function S__write_step(h::Sjulia_io, fdnum::Cint, size::Int)::Int
    (Sys.iswindows() || size <= S_PIPE_ROOM || !S__may_block(h)) && return size
    (_c_fcntl(fdnum, F_GETFL, 0) & Int(Base.Filesystem.JL_O_NONBLOCK)) != 0 && return size  # (it does not wait)
    return S_PIPE_ROOM
end

# PORT: pl-stream.c Swrite_file as Swrite_julia_io
# DIVERGES: to a Julia IO, where upstream writes a file descriptor. A file (`IOStream`) is written by `write(2)` on its
# descriptor, as upstream, so a device that refuses the bytes fails at once; what Julia code wrote to the IO itself goes
# first (`flush`). The other IOs are written by Julia: one that throws (closed, a broken pipe) is a write error, -1 with the
# `errno` it reports. A signal of the engine that `s` leads to ends the wait for a full pipe, -1 with EINTR; the bytes after
# the first `S_PIPE_ROOM` go in steps with a wait before each, so the other tasks and the garbage collector run. That wait a signal
# does not end: upstream's write(2) gives a short count then, and the write of the rest waits on (swipl 11.1.0, row big_fifo).
"Write the `size` bytes of `buf` from `from` to the IO: the count, or -1 on error (`errno` set)."
function Swrite_julia_io(
    h::Sjulia_io, buf::Vector{UInt8}, from::Int, size::Int,
    s::Union{Nothing, IOSTREAM}=nothing
)::Int
    size <= 0 && return 0
    checkbounds(buf, from:(from + size - 1))
    io = h.io
    if !(io isa IOBuffer)
        outfd = Cint(S__julia_fd(h))
        outfd >= 0 && S__await_fd(h, outfd, _POLLOUT, s) < 0 && return -1
    end
    try
        if io isa IOStream
            fdnum = S__iofd(io)
            if fdnum < 0
                Base.Libc.errno(EBADF)
                return -1
            end
            flush(io)
            step = S__write_step(h, fdnum, size)
            done = 0
            while true
                n = min(size - done, step)
                bytes = GC.@preserve buf Int(
                    @crt_ccall gc_safe = true write(
                        fdnum::Cint, pointer(buf, from + done)::Ptr{Cvoid}, n::_crt_size_t
                    )::_crt_ssize_t
                )
                bytes < 0 && return done > 0 ? done : -1    # (the next write reports the error)
                done += bytes
                (done >= size || bytes < n) && return done
                S__poll(nothing, h, fdnum, _POLLOUT, -1)
            end
        end
        return Int(write(io, view(buf, from:(from + size - 1))))
    catch e
        e isa Union{SystemError, Base.IOError, ArgumentError, EOFError} || rethrow()
        Base.Libc.errno(S__io_errno(e))
        return -1
    end
end

# ORIGINAL: what upstream's unbuffered `write()` does at once, for a Julia IO that buffers (a terminal or a pipe; a file
# holds nothing, `Swrite_julia_io`): the write-out `Sunlock` asks for. A failed `flush` of a Julia IO drops the bytes it
# could not write, as upstream's `S__removebuf` does at the failure, so a later `close` answers 0 (row pt29).
"Write out what the IO holds: 0, or -1 on error (`errno` set)."
function Sflush_julia_io(h::Sjulia_io)::Int
    io = h.io
    try
        flush(io)
        return 0
    catch e
        e isa Union{Base.IOError, SystemError, ArgumentError, EOFError} || rethrow()
        Base.Libc.errno(S__io_errno(e))
        return -1
    end
end

# PORT: pl-stream.c Sclose_file as Sclose_julia_io
# DIVERGES: closes the Julia IO only if the stream owns it; a failure of that close is -1 with its `errno`, as upstream's
# `close()` failing: `S__close` makes it the stream's error and the closer raises it.
"Close the IO if the stream owns it: 0, or -1 on error (`errno` set)."
function Sclose_julia_io(h::Sjulia_io)::Int
    if h.close_io
        try
            close(h.io)
        catch e
            e isa Union{Base.IOError, SystemError, ArgumentError, EOFError} || rethrow()
            Base.Libc.errno(S__io_errno(e))
            return -1
        end
    end
    return 0
end

# PORT: pl-stream.c Sopen_file as Sopen_julia_io
# DIVERGES: a stream on an open Julia IO (a file or a buffer), UTF-8 text, the position recorded,
# where upstream opens a file by name with mode and options.
"A text stream on `io`: mode `\"r\"` or `\"w\"`; closing it closes `io` if `close_io`."
function Sopen_julia_io(
    io::Union{IOStream, IOBuffer, Base.TTY, Base.PipeEndpoint}, mode::String, close_io::Bool
)::Union{Nothing, IOSTREAM}
    flags = SIO_FBUF | SIO_RECORDPOS | SIO_NOMUTEX | SIO_TEXT
    if mode == "r"
        flags |= SIO_INPUT
    elseif mode == "w"
        flags |= SIO_OUTPUT
    else
        return nothing
    end
    s = Snew(Sjulia_io(io, close_io), flags, Siofunctions)
    s.newline = SIO_NL_POSIX
    return s
end

# ── pipes (pl-stream.c Sopen_pipe), lane D ──────────────────────────────────────────────────────

# Sopen_pipe with its callbacks Sread_pipe, Swrite_pipe, Sclose_pipe, Scontrol_pipe and `Spipefunctions`: pl-stream.c:3967-4072 (pin 18168e62); the callbacks carry their own PORT markers below.
# ORIGINAL (S13SHELL): `popen(3)` of glibc: `/bin/sh -c command`, one end of a pipe its descriptor 0 (`w`) or 1 (`r`), the
# other descriptors those of the process.
"Start the child of a pipe stream: the parent's end of the pipe, the child's pid and 0, or the error number."
function S__popen(command::String, mode::Char)::Tuple{Cint, Cint, Int}
    rd, wr, err = _pipe_cloexec()
    err == 0 || return (Cint(-1), Cint(0), err)
    mine, theirs, target = mode == 'r' ? (rd, wr, 1) : (wr, rd, 0)
    fa = _file_actions()
    rc = dup_to(fa, theirs, target)
    attr = _spawnattr()
    argv = Vector{UInt8}[_cbytes("sh"), _cbytes("-c"), _cbytes(command)]
    pid = Ref{Cint}(0)
    rc == 0 && (rc = _posix_spawn(pid, _cbytes("/bin/sh"), fa, attr, argv, nothing))
    _file_actions_destroy(fa)
    _spawnattr_destroy(attr)
    close_ok(theirs)
    rc == 0 && return (mine, pid[], 0)
    close_ok(mine)
    return (Cint(-1), Cint(0), Int(rc))
end

# PORT: pl-stream.c Sopen_pipe
# DIVERGES: `popen` is `S__popen` (`posix_spawn`), the parent's end a `Sjulia_io` of `Siofunctions` on the descriptor, so a read
# or write of it is that of any other descriptor (`Sjulia_io.proc` is `pclose`'s child); no seek function (a pipe: `S_has_seek` is
# false, so `Sseek64` sets ESPIPE). On Windows the child is Julia's. The type string: upstream's `popen` takes `type[0]` (`r` or
# `w`: another first character is EINVAL here as `popen` gives), and its `assert(0)` on a character other than `r`, `w`, `b` is
# EINVAL here. A command with a NUL is EINVAL (upstream's C string ends there). Returns `(stream, errno)` as `Sopen_file` does.
"Open a `/bin/sh -c command` child as a stream: `type` is `r` or `w`, then `b` for binary; the stream and 0, or `nothing` and the errno (pl-stream.c)."
function Sopen_pipe(command::String, type::String)::Tuple{Union{Nothing, IOSTREAM}, Int}
    isempty(type) && return (nothing, EINVAL)
    mode = type[1]
    (mode == 'r' || mode == 'w') || return (nothing, EINVAL)
    flags = SIO_RECORDPOS | SIO_FBUF | SIO_TEXT
    for c in type
        if c == 'r'
            flags |= SIO_INPUT
        elseif c == 'w'
            flags |= SIO_OUTPUT
        elseif c == 'b'
            flags &= ~SIO_TEXT
        else
            return (nothing, EINVAL)
        end
    end

    '\0' in command && return (nothing, EINVAL)
    @static if Sys.iswindows()
        proc = try
            cmd = Cmd(["/bin/sh", "-c", command])
            mode == 'r' ? open(cmd, "r", devnull) : open(cmd, "w", RawFD(1))
        catch e
            e isa Base.IOError || rethrow()
            return (nothing, os_uv_errno(e.code))
        end
        io = mode == 'r' ? proc.out : proc.in
        io isa Base.PipeEndpoint ||
            error("Sopen_pipe: the child's pipe end is a ", typeof(io))
        return (Snew(Sjulia_io(io, true, proc), flags, Siofunctions), 0)
    else
        fd, pid, err = S__popen(command, mode)
        err == 0 || return (nothing, err)
        file = Base.fdio("<pipe $fd>", fd, true)
        return (Snew(Sjulia_io(file, true, pid), flags, Siofunctions), 0)
    end
end

# ── files (pl-stream.c Sopen_file), since R2's S1 ───────────────────────────────────────────────

# DIVERGES: Linux's values, as src/pl-error.jl's (EAGAIN, EACCES, ENFILE, EMFILE, EROFS, EPIPE,
# ENAMETOOLONG, ENOTEMPTY, ELOOP: Y1); upstream uses the C library's names. The three this file adds
# (`EPERM` moved here from src/pl-error.jl: `Scontrol_memfile` uses it and this file is included first).
# (a comment, not a docstring, for each constant)
const ENOENT = 2
const EINVAL = 22
const EPERM = 1

# PORT: SWI-Stream.h SIO_ADVLOCK
"The file is locked with an advisory lock (SWI-Stream.h): set by `Sopen_file`'s lock option; closing the descriptor releases the lock."
const SIO_ADVLOCK = UInt32(1) << 25

# DIVERGES: `fcntl(2)`'s commands and lock types are `os_number`'s (src/os/pl-osnum.jl: Linux and macOS), where upstream uses the
# C library's names; `_fcntl_locks_available` says whether this build can issue them.
# Upstream's other branches of `Sopen_file` (`!FCNTL_LOCKS`): `LockFileEx` on Windows is `_win_lock_file`
# (src/os/windows/pl-stream-win.jl); a build that is not 64-bit little-endian Linux or macOS takes the final EINVAL branch.
# (a comment, not a docstring, for each constant)
const F_RDLCK = os_number_ex(:F_RDLCK)
const F_WRLCK = os_number_ex(:F_WRLCK)
const F_SETLK = os_number_ex(:F_SETLK)
const F_SETLKW = os_number_ex(:F_SETLKW)
const F_GETFL = Cint(3)                                     # (the command `_c_fcntl` takes, src/os/pl-os.jl)

# ORIGINAL: the C's `FCNTL_LOCKS` (a configure test): 64-bit little-endian Linux and macOS, whose `struct flock` is
# `os_flock`'s four 64-bit words.
"True where `Sopen_file`'s lock option can use `fcntl` record locks (the C's `FCNTL_LOCKS`)."
function _fcntl_locks_available()::Bool
    return (Sys.islinux() || Sys.isapple()) && Sys.WORD_SIZE == 64 &&
           ENDIAN_BOM == 0x04030201
end

# PORT: pl-stream.c Sopen_file as _fcntl_lock_file
# DIVERGES: the `FCNTL_LOCKS` block of `Sopen_file`: the `struct flock` is zeroed (`memset`, so `l_whence` is `SEEK_SET`,
# 0, and the range the whole file), `l_type` `F_RDLCK` for a read lock and `F_WRLCK` for a write lock, then
# `fcntl(fd, wait ? F_SETLKW : F_SETLK, &buf)`. Returns 0, or the errno of the failed call; EPLEXCEPTION where upstream returns NULL after
# `PL_handle_signals() < 0`. The call is `gc_safe`: `F_SETLKW` blocks, and the other threads' garbage collector does not wait
# for it. It is not cut into slices (see `S__poll`): only the kernel's own wait finds a deadlock (EDEADLK), so a signal is served when the lock is there.
"Lock the whole file on `io`'s descriptor, a write lock if `wrlock`, waiting for it if `wait`: 0, or the errno (pl-stream.c)."
function _fcntl_lock_file(io::IOStream, wrlock::Bool, wait::Bool)::Int
    buf = os_flock(wrlock ? F_WRLCK : F_RDLCK)              # memset(&buf, 0, sizeof(buf)); buf.l_type = ...
    cmd = Cint(wait ? F_SETLKW : F_SETLK)
    fd = Base.cconvert(Cint, Base.fd(io))
    while true
        rc = GC.@preserve buf @ccall gc_safe = true fcntl(
            fd::Cint, cmd::Cint; pointer(buf)::Ptr{Int64}
        )::Cint
        rc == 0 && return 0
        err = Int(Base.Libc.errno())
        err == Base.Libc.EINTR || return err
        S__handle_signals(nothing) < 0 && return EPLEXCEPTION
    end
end

# ORIGINAL (S13ROWS11): the wait inside the `open(2)` of a FIFO, which a signal ends (EINTR). The FIFO is opened without waiting, which its
# other end sees as the blocking open it replaces. A writer without a reader is refused (ENXIO) and asks again after a pause. A reader gets
# its descriptor at once and asks it for a writer: `poll(2)` answers for bytes and for a writer that came and left, `tee(2)`, which
# takes no byte out, says EAGAIN for one that is there and has written nothing, 0 for none. Then the descriptor blocks again.
"Whether `path` is a FIFO whose open for `op` is waited for by `S__open_fifo`."
function S__is_fifo(path::String, op::Char)::Bool
    (Sys.iswindows() || (op == 'r' && !Sys.islinux())) && return false
    try
        return isfifo(path)
    catch e
        e isa Base.IOError || rethrow()                     # (`open(2)` reports it)
        return false
    end
end

"Whether the FIFO open for reading on `fd` has, or had, a writer; `scratch` is the writing end of a pipe."
function S__fifo_has_writer(fd::Cint, scratch::Cint)::Bool
    S__poll(nothing, nothing, fd, _POLLIN, 0) == 0 || return true
    n = @ccall tee(fd::Cint, scratch::Cint, 1::Csize_t, 2::Cuint)::Cssize_t     # SPLICE_F_NONBLOCK
    return n != 0
end

"Let the other tasks run for a slice of the wait: false, with `errno` EINTR, when a signal is pending."
function S__fifo_pause()::Bool
    if S__poll(S__engine(nothing), nothing, Cint(-1), Cshort(0), S_SIGNAL_SLICE) ==
        S_SIGNALLED
        Base.Libc.errno(Base.Libc.EINTR)
        return false
    end
    yield()
    return true
end

"`open(2)` of the FIFO `path`, waiting for its other end: the descriptor, or -1 with `errno`; EINTR when a signal is pending."
function S__open_fifo(path::String, oflags::Int, mode::Int)::Cint
    nonblock = Int(Base.Filesystem.JL_O_NONBLOCK)
    writer = (oflags & Int(Base.Filesystem.JL_O_WRONLY)) != 0
    fd = Cint(-1)
    while true
        fd = @ccall open(path::Cstring, (oflags | nonblock)::Cint; mode::Cuint)::Cint
        fd >= 0 && break
        (writer && Base.Libc.errno() == Base.Libc.ENXIO) || return Cint(-1)
        S__fifo_pause() || return Cint(-1)
    end
    if !writer
        ends = Cint[-1, -1]
        err = 0
        cloexec = Int(Base.Filesystem.JL_O_CLOEXEC)
        if (@ccall pipe2(ends::Ptr{Cint}, cloexec::Cint)::Cint) != 0
            err = Int(Base.Libc.errno())
        else
            while !S__fifo_has_writer(fd, ends[2])
                S__fifo_pause() || (err=Int(Base.Libc.errno()); break)
            end
            foreach(e -> @ccall(close(e::Cint)::Cint), ends)
        end
        if err > 0
            @ccall close(fd::Cint)::Cint
            Base.Libc.errno(err)
            return Cint(-1)
        end
    end
    _c_fcntl(fd, F_SETFL, _c_fcntl(fd, F_GETFL, 0) & ~nonblock)
    return fd
end

# PORT: pl-stream.c Sopen_file as S__openfd
# DIVERGES: the `switch(op)` of `Sopen_file` with its four `open(2)` calls; the descriptor is Julia's (`Base.fdio`, an
# `IOStream` that owns it) and is opened with `O_CLOEXEC`, as Julia opens every file (upstream's is inherited by a child).
# `O_BINARY` and `O_LARGEFILE` are 0 on 64-bit Linux. The open of a FIFO waits for its other end: `S__open_fifo`; where that has no
# answer (a reader outside Linux) the call waits itself, `gc_safe`.
"`open(2)` of `path` for `op` (`w`, `a`, `u` or `r`), a new file with `mode` less the umask: the file, or the errno."
function S__openfd(path::String, op::Char, mode::Int)::Union{IOStream, Int}
    oflags = Int(Base.Filesystem.JL_O_CLOEXEC)
    if op == 'w'
        oflags |=
            Base.Filesystem.JL_O_WRONLY | Base.Filesystem.JL_O_CREAT |
            Base.Filesystem.JL_O_TRUNC
    elseif op == 'a'
        oflags |=
            Base.Filesystem.JL_O_WRONLY | Base.Filesystem.JL_O_CREAT |
            Base.Filesystem.JL_O_APPEND
    elseif op == 'u'
        oflags |= Base.Filesystem.JL_O_WRONLY | Base.Filesystem.JL_O_CREAT
    else
        oflags |= Base.Filesystem.JL_O_RDONLY
    end
    fdnum = if S__is_fifo(path, op)
        S__open_fifo(path, oflags, mode)
    else
        @ccall gc_safe = true open(path::Cstring, oflags::Cint; mode::Cuint)::Cint
    end
    fdnum < 0 && return Int(Base.Libc.errno())
    return Base.fdio(string("<file ", path, ">"), fdnum, true)
end

# PORT: pl-stream.c Sopen_file
# DIVERGES: returns `(stream, errno)` — the stream, or `nothing` and the errno that upstream leaves
# in `errno`; the handle is an `IOStream` on the descriptor (`S__openfd`);
# upstream's advisory locks (`l`, `L`) are `fcntl` record locks through `_fcntl_lock_file` where
# `_fcntl_locks_available`, else the C's final no-locking branch (the file is closed again, EINVAL). `how`: `r`, `w`, `a`
# or `u`, then `b` (binary), `r` (no position), `l` or `L` and `r` or `w` (a read or write lock; `L`: fail instead of
# waiting), `m` and three octal digits (the mode of a new file).
"Open the file `path` as `how` says: the stream and 0, or `nothing` and the errno (pl-stream.c)."
function Sopen_file(path::String, how::String)::Tuple{Union{Nothing, IOSTREAM}, Int}
    isempty(how) && return (nothing, EINVAL)
    op = how[1]
    flags = SIO_FILE | SIO_TEXT | SIO_RECORDPOS | SIO_FBUF
    enc = ENC_UNKNOWN
    lock = 0                                                # lnone = 0, lread = 1, lwrite = 2
    wait = true
    mode = Int(0o666)
    i = 2
    while i <= lastindex(how)
        c = how[i]
        if c == 'b'                                         # binary
            flags &= ~SIO_TEXT
            enc = ENC_OCTET
        elseif c == 'r'                                     # no record
            flags &= ~SIO_RECORDPOS
        elseif c == 'l' || c == 'L'                         # lock r: read, w: write
            c == 'L' && (wait = false)
            i += 1
            lc = i <= lastindex(how) ? how[i] : '\0'
            if lc == 'r'
                lock = 1
            elseif lc == 'w'
                lock = 2
            else
                return (nothing, EINVAL)
            end
        elseif c == 'm'
            ok, m = i + 3 <= lastindex(how) ? get_mode(how[(i + 1):end]) : (false, 0)
            ok || return (nothing, EINVAL)
            mode = m
            i += 3
        else
            return (nothing, EINVAL)
        end
        i += 1
    end

    if op == 'w'
        flags |= SIO_OUTPUT
    elseif op == 'a'
        flags |= SIO_OUTPUT | SIO_APPEND
    elseif op == 'u'
        flags |= SIO_OUTPUT | SIO_UPDATE
    elseif op == 'r'
        flags |= SIO_INPUT
    else
        return (nothing, EINVAL)
    end

    io = S__openfd(path, op, mode)
    io isa Int && return (nothing, io)
    if lock != 0
        err = EINVAL                                        # a system without fcntl's locks: close and EINVAL
        @static if Sys.iswindows()
            err = win_lock_fd(Int(S__iofd(io)), lock == 2, wait)
        else
            _fcntl_locks_available() && (err = _fcntl_lock_file(io, lock == 2, wait))
        end
        if err != 0
            try
                close(io)
            catch e
                e isa Union{SystemError, Base.IOError} || rethrow()
            end
            return (nothing, err)
        end
    end
    s = Snew(Sjulia_io(io, true), flags, Siofunctions)
    enc != ENC_UNKNOWN && (s.encoding = enc)
    lock != 0 && (s.flags |= SIO_ADVLOCK)
    return (s, 0)
end

# PORT: pl-stream.c Sfdopen
# DIVERGES: returns `(stream, errno)` as `Sopen_file` does; the descriptor is the Julia IO's (`Base.fdio`, which owns it: the
# stream closes it, as upstream's `Sclose` of a file stream does); a text stream's encoding is `Snew`'s (UTF-8).
"A stream on the open file descriptor `fd`, `type` `r` or `w` and `b` for a binary stream: the stream and 0, or `nothing` and the errno (pl-stream.c)."
function Sfdopen(fd::Int, type::String)::Tuple{Union{Nothing, IOSTREAM}, Int}
    flags = SIO_FILE | SIO_RECORDPOS | SIO_FBUF
    fd < 0 && return (nothing, EINVAL)
    @static if !Sys.iswindows()                 # #if defined(HAVE_FCNTL) && defined(F_GETFL)
        _c_fcntl(fd, F_GETFL, 0) == -1 && return (nothing, Int(Base.Libc.errno()))
    end
    c = isempty(type) ? '\0' : type[1]
    if c == 'r'
        flags |= SIO_INPUT
    elseif c == 'w'
        flags |= SIO_OUTPUT
    else
        return (nothing, EINVAL)
    end
    (length(type) < 2 || type[2] != 'b') && (flags |= SIO_TEXT)
    s = Snew(Sjulia_io(Base.fdio("<fd $fd>", fd, true), true), flags, Siofunctions)
    s.fileno = fd                               # upstream's SIO_FILE handle is the descriptor (`S__fileno`)
    return (s, 0)
end

# ── STREAM2: the memory file's remaining functions (pl-stream.c) ────────────────────────────────

# PORT: pl-stream.c Sfree
# DIVERGES: Julia's garbage collector owns every buffer: there is nothing to free, the reference is dropped.
"Free a buffer a stream function allocated: nothing to do, the buffer is Julia's (pl-stream.c)."
function Sfree(ptr::Union{Nothing, Vector{UInt8}})::Nothing
    return nothing
end

# PORT: pl-stream.c Sseek_memfile
# DIVERGES: `long` is `Clong` (64 bits on Linux).
"Move the memory file's position through the 64-bit seek; a result `long` cannot hold restores the position (pl-stream.c)."
function Sseek_memfile(mf::memfile, offset::Int64, whence::Int)::Int64
    old = mf.here
    rval = Sseek_memfile64(mf, offset, whence)
    rc = Int64(rval % Clong)
    if rval == rc
        return rc
    else
        mf.here = old
        Base.Libc.errno(EINVAL)
        return -1
    end
end

# PORT: pl-stream.c Scontrol_memfile
# DIVERGES: the result is `(rc, errno)` (upstream leaves the reason in `errno`); `arg` is a reference to what upstream's
# pointer receives (an `int64_t *` for SIO_GETSIZE, an `int *` for SIO_GETREPOSITION, `true` as 1) and is a reference
# for every action, unused by the others.
"The memory file's `control` function: `(0, 0)` or `(-1, errno)` (pl-stream.c)."
function Scontrol_memfile(
    mf::memfile, action::Int, arg::Base.RefValue{Int64}
)::Tuple{Int, Int}
    if action == SIO_SETENCODING
        return (-1, EPERM)
    elseif action == SIO_FLUSHOUTPUT
        return (0, 0)
    elseif action == SIO_GETSIZE
        arg[] = Int64(mf.here)
        return (0, 0)
    elseif action == SIO_GETREPOSITION
        arg[] = 1                               # true
        return (0, 0)
    else
        return (-1, EINVAL)
    end
end

# ── STREAM2: buffer streams (pl-stream.c): an output stream on a fixed buffer ───────────────────

# PORT: pl-stream.c Swrite_buffer
# DIVERGES: `handle` is `nothing` (upstream ignores it), the bytes are `buf[from:from + size - 1]`.
"A buffer stream cannot grow: every write beyond its buffer fails (pl-stream.c)."
function Swrite_buffer(
    handle::Nothing, buf::Vector{UInt8}, from::Int, size::Int
)::Int
    return -1
end

# PORT: pl-stream.c Sopen_buffer
# DIVERGES: no static stream argument (`s`): the stream is made here, Julia's GC owns it; `buf` is a byte vector, the
# stream's `bufp`, `limitp` and `buffer` indices into it (1-based, `limitp` is `&buf[size-1]`); `memset(s, 0)` is the
# fields' zero (`lastc`, `timeout` included, where the constructor starts them at EOF and -1).
"An output stream that writes into the first `size` bytes of `buf`, the last one kept for `Sclose_buffer`'s 0 byte (pl-stream.c)."
function Sopen_buffer(buf::Vector{UInt8}, size::Int)::IOSTREAM
    s = IOSTREAM()
    s.lastc = 0
    s.timeout = 0
    s.mem = buf
    s.bufp = 1
    s.limitp = size
    s.buffer = 1
    s.flags = SIO_FBUF | SIO_OUTPUT
    s.functions = Sbufferfunctions
    s.encoding = ENC_UTF8
    s.magic = SIO_MAGIC
    return s
end

# PORT: pl-stream.c Sclose_buffer
"Terminate the text written to a buffer stream with a 0 byte (pl-stream.c)."
function Sclose_buffer(s::IOSTREAM)::Nothing
    s.mem[s.bufp] = 0x00
    s.bufp += 1
    return nothing
end

# ── STREAM2: timeouts and the console's size (pl-stream.c) ──────────────────────────────────────

# PORT: pl-stream.c Sset_timeout
# (the filter chain is walked through `upstream`, then through `downstream`; a closed stream ends the walk with the failure)
"Set the read timeout (milliseconds, -1: none) of `s` and of every stream filtering it or filtered by it: 0, or -1 (pl-stream.c)."
function Sset_timeout(s::IOSTREAM, tmo::Int)::Int
    us::Union{Nothing, IOSTREAM} = s
    while us !== nothing
        if us.magic != SIO_MAGIC
            Base.Libc.errno(EINVAL)
            return -1
        end
        us.timeout = tmo
        us = us.upstream
    end
    us = s
    while us !== nothing
        if us.magic != SIO_MAGIC
            Base.Libc.errno(EINVAL)
            return -1
        end
        us.timeout = tmo
        us = us.downstream
    end
    return 0
end

# PORT: pl-stream.c Ssetttysize
"Record the console size of `s`: `(cols << 16) + rows`; 0, or -1 for a stream that is not open (pl-stream.c)."
function Ssetttysize(s::IOSTREAM, cols::Int16, rows::Int16)::Int
    if s.magic != SIO_MAGIC
        Base.Libc.errno(EINVAL)
        return -1
    end
    s.tty_size = (Int32(cols) << 16) + Int32(rows)
    return 0
end

# PORT: pl-stream.c Sgetttysize
# DIVERGES: the result is `(rc, cols, rows)` where upstream writes `*cols` and `*rows` (both 0 on failure, where
# upstream leaves them alone).
"The console size recorded in `s`: `(0, cols, rows)`, or `(-1, 0, 0)` for a stream that is not open (pl-stream.c)."
function Sgetttysize(s::IOSTREAM)::Tuple{Int, Int16, Int16}
    if s.magic != SIO_MAGIC
        Base.Libc.errno(EINVAL)
        return (-1, Int16(0), Int16(0))
    end
    return (0, (s.tty_size >> 16) % Int16, (s.tty_size & 0xffff) % Int16)
end

# ── STREAM2: UCS-2 units and words (pl-stream.c) ────────────────────────────────────────────────

# PORT: pl-stream.c put_usc2
"Write the 16-bit unit `c` as two bytes, the high one first if `be`: 0, or -1 on error (pl-stream.c)."
function put_usc2(c::Int, s::IOSTREAM, be::Bool)::Int
    if be
        if put_byte(c >> 8, s) < 0 || put_byte(c & 0xff, s) < 0
            return -1
        end
    else
        if put_byte(c & 0xff, s) < 0 || put_byte(c >> 8, s) < 0
            return -1
        end
    end
    return 0
end

# PORT: pl-stream.c get_ucs2
"Read a 16-bit unit as two bytes, the high one first if `be`: the unit, -1 at end of file, the replacement character for a lone byte (pl-stream.c)."
function get_ucs2(s::IOSTREAM, be::Bool)::Int
    c1 = get_byte(s)
    c1 == EOF && return -1
    c2 = get_byte(s)
    if c2 == EOF
        Sseterr(s, SIO_WARN, "EOF in unicode character")
        return UTF8_MALFORMED_REPLACEMENT
    else
        if be
            return (c1 << 8) + c2
        else
            return (c2 << 8) + c1
        end
    end
end

# PORT: pl-stream.c Sputw
# DIVERGES: `int` is `Int32`; its bytes are written in the host's order, as upstream's pointer walk over the `int` does.
"Write the four bytes of the word `w` to `s` as the host holds them: `w`, or -1 on error (pl-stream.c)."
function Sputw(w::Int32, s::IOSTREAM)::Int32
    q = reinterpret(UInt8, [w])
    for n in 1:4
        Sputc(Int(q[n]), s) < 0 && return Int32(-1)
    end
    return w
end

# PORT: pl-stream.c get_utf16
"Read one UTF-16 unit, or a surrogate pair: the code point, -1 at end of file, the replacement character for a damaged pair (pl-stream.c)."
function get_utf16(s::IOSTREAM, be::Bool)::Int
    c = get_ucs2(s, be)
    if IS_UTF16_LEAD(c)
        c2 = get_ucs2(s, be)
        if c2 == EOF
            Sseterr(s, SIO_WARN, "EOF in unicode character")
            return UTF8_MALFORMED_REPLACEMENT
        elseif !IS_UTF16_TRAIL(c2)
            Sseterr(s, SIO_WARN, "Illegal UTF-16 continuation")
            return UTF8_MALFORMED_REPLACEMENT
        else
            return utf16_decode(c, c2)
        end
    elseif IS_UTF16_TRAIL(c)
        Sseterr(s, SIO_WARN, "Lone UTF-16 trail surrogate")
        return UTF8_MALFORMED_REPLACEMENT
    else
        return c
    end
end

# PORT: pl-stream.c Sgetw
# DIVERGES: `int` is `Int32`; the four bytes are put into the word in the host's order, as upstream's pointer walk does.
"Read the four bytes of a word from `s`: the word, or -1 at end of file or on error (pl-stream.c)."
function Sgetw(s::IOSTREAM)::Int32
    q = Vector{UInt8}(undef, 4)
    for n in 1:4
        c = Sgetc(s)
        c < 0 && return Int32(-1)
        q[n] = c % UInt8
    end
    return reinterpret(Int32, q)[1]
end

# ── STREAM2: the standard streams' helpers and the mode of a new file (pl-stream.c) ─────────────

# PORT: SWI-Stream.h SIO_LINESIZE
"The default size of the buffer `Sgets` reads a line into (SWI-Stream.h)."
const SIO_LINESIZE = 1024

# PORT: pl-stream.c Slinesize
# DIVERGES: a reference to the integer (upstream's global `int`), so `Sgets` reads what it holds.
# The size of the buffer `Sgets` reads a line into (pl-stream.c). A line comment, not a docstring (see `close_hooks`).
const Slinesize = Ref{Int}(SIO_LINESIZE)

# PORT: pl-stream.c Sgets
# DIVERGES: the process-global `Sinput` is the argument `sinput` (the kernel's standard streams belong to an engine,
# src/os/pl-file.jl); `buf` is a byte vector of `Slinesize[]` bytes at least, as for `Sfgets`.
"Read a line of `sinput` into `buf`, its newline replaced by a 0 byte: `buf`, or `nothing` at end of file (pl-stream.c)."
function Sgets(buf::Vector{UInt8}, sinput::IOSTREAM)::Union{Nothing, Vector{UInt8}}
    s = Sfgets(buf, Slinesize[], sinput)
    if s !== nothing                            # delete trailing \n
        for q in 1:Slinesize[]
            if s[q] == UInt8('\n')
                s[q] = 0x00
                break
            end
        end
    end
    return s
end

# PORT: pl-stream.c Sputs
# DIVERGES: the process-global `Soutput` is the argument `soutput` (see `Sgets`); `q` is a byte vector read to its
# first 0 byte, or a `String`, as `Sfputs` takes it.
"Write the C string `q` to `soutput`: 0, or -1 (EOF) on error (pl-stream.c)."
function Sputs(
    q::Q, soutput::IOSTREAM
)::Int where {Q <: Union{AbstractVector{UInt8}, String}}
    return Sfputs(q, soutput)
end

# PORT: pl-stream.c Sreset
# DIVERGES: the process-global `Sinput`, `Soutput` and `Serror` are the arguments (see `Sgets`), `nothing` for a
# NULL one.
"Empty the buffers of the standard streams that are open: input is dropped, output too, unwritten (pl-stream.c)."
function Sreset(
    sinput::Union{Nothing, IOSTREAM}, soutput::Union{Nothing, IOSTREAM},
    serror::Union{Nothing, IOSTREAM}
)::Nothing
    s = sinput
    if s !== nothing && s.magic == SIO_MAGIC
        s.bufp = s.limitp = s.buffer
    end
    s = soutput
    if s !== nothing && s.magic == SIO_MAGIC
        s.bufp = s.buffer
    end
    s = serror
    if s !== nothing && s.magic == SIO_MAGIC
        s.bufp = s.buffer
    end
    return nothing
end

# PORT: pl-stream.c get_mode
# DIVERGES: the result is `(ok, mode)` where upstream writes `*mp` (0 on failure, where upstream leaves it alone); `s`
# is a `String`, read by its first character at each of the three steps because the C loop does not advance `s`
# (the three digits of `mOOO` are not read apart: the same character is read three times).
"The octal mode `OOO` of a file's open mode `mOOO`: `(true, mode)`, or `(false, 0)` (pl-stream.c)."
function get_mode(s::String)::Tuple{Bool, Int}
    m = 0
    c = isempty(s) ? '\0' : s[1]
    for n in 0:2
        if '0' <= c <= '7'
            m = (m << 3) + Int(c) - Int('0')
        else
            return (false, 0)
        end
    end
    return (true, m)
end

# ── STREAM2: the tty and pipe function sets over a Julia IO, and the 32-bit file seek (pl-stream.c) ──

# PORT: pl-stream.c Sseek_file
# DIVERGES: seeks the Julia IO `Sseek_julia_io` does (see there) and answers `(position, errno)`, where upstream leaves
# the reason in `errno`; `long` is `Clong`, so a position beyond `LONG_MAX` cannot occur on Linux, the test is kept.
"The 32-bit seek of a file handle: the new position and 0, or -1 and the errno (pl-stream.c)."
function Sseek_file(h::Sjulia_io, pos::Int64, whence::Int)::Tuple{Int64, Int}
    rc, errnum = Sseek_julia_io(h, pos, whence)
    rc > typemax(Clong) && return (Int64(-1), EINVAL)
    return (rc, errnum)
end

# PORT: pl-stream.c Sread_tty
# DIVERGES: upstream's `Sttyfunctions` are of the three standard streams on a terminal; here `S_read` takes this function for a `Base.TTY`,
# which no other stream has. The read of a closed Julia IO is a closed descriptor's (EBADF, `S__io_errno`).
"Read from a terminal; a terminal that was closed under the stream reads as the end of file (pl-stream.c)."
function Sread_tty(
    h::Sjulia_io, buf::Vector{UInt8}, from::Int, size::Int,
    s::Union{Nothing, IOSTREAM}=nothing
)::Int
    bytes = Sread_julia_io(h, buf, from, size, s)
    if bytes < 0 && Base.Libc.errno() == EBADF
        Base.Libc.errno(0)
        return 0
    end
    return bytes
end

# PORT: pl-stream.c Swrite_tty
# DIVERGES: as `Sread_tty`.
"Write to a terminal; a terminal that was closed under the stream takes every byte (pl-stream.c)."
function Swrite_tty(
    h::Sjulia_io, buf::Vector{UInt8}, from::Int, size::Int,
    s::Union{Nothing, IOSTREAM}=nothing
)::Int
    bytes = Swrite_julia_io(h, buf, from, size, s)
    if bytes == -1 && Base.Libc.errno() == EBADF
        Base.Libc.errno(0)
        return size
    end
    return bytes
end

# PORT: pl-stream.c Sclose_tty
# DIVERGES: closing a closed Julia IO is a no-op that answers 0, where `close()` of a closed descriptor is EBADF, mapped to 0 here.
"Close a terminal; one that was closed under the stream closes without an error (pl-stream.c)."
function Sclose_tty(h::Sjulia_io)::Int
    rc = Sclose_julia_io(h)
    if rc == -1 && Base.Libc.errno() == EBADF
        Base.Libc.errno(0)
        return 0
    end
    return rc
end

# PORT: pl-stream.c Sclose_pipe
# DIVERGES: `pclose` is the close of the Julia IO and the wait for its child (`Sjulia_io.proc`: `waitpid`, again while it is
# interrupted, as glibc's); what either says is ignored, as upstream ignores `pclose`'s result: a close that fails is no error of
# the stream.
"Close a pipe and wait for its child: 0 (pl-stream.c)."
function Sclose_pipe(h::Sjulia_io)::Int
    try
        close(h.io)
    catch e
        e isa Union{Base.IOError, SystemError, ArgumentError, EOFError} || rethrow()
    end
    proc = h.proc
    if proc isa Cint                                        # pclose(): the exit status is not looked at, as upstream
        _waitpid(proc, Cint(0))
    elseif proc isa Base.Process
        wait(proc)
    end
    return 0
end

# PORT: pl-stream.c Scontrol_pipe
# DIVERGES: `arg` is a reference to what upstream's `int *` receives, a reference for every action; the descriptor is
# the Julia IO's (`fd`); an in-memory buffer or a closed IO has none: the answer is -1 and `arg` is not written, where
# upstream's `fileno(fp)` of a stream without a descriptor stores -1 and answers 0 (`S__fileno` reads -1 either way).
"A pipe's `control` function: 0, or -1 for an action it does not know (pl-stream.c)."
function Scontrol_pipe(h::Sjulia_io, action::Int, arg::Base.RefValue{Int64})::Int
    if action == SIO_GETFILENO
        fdnum = S__julia_fd(h)
        fdnum < 0 && return -1
        arg[] = fdnum
        return 0
    elseif action == SIO_FLUSHOUTPUT || action == SIO_SETENCODING
        return 0
    else
        return -1
    end
end

# ── STREAM2-D: the other half of the pipe functions, the file control function, the IRI open (pl-stream.c) ──

# PORT: pl-stream.c Sread_pipe
# DIVERGES: reads the Julia IO, where upstream reads the descriptor of the `FILE` of `popen`: it waits for the first byte
# (or the end of the IO: 0) and then takes what is there, up to `size` (`Sread_julia_io`); an IO that was closed is a read of
# a closed descriptor (EBADF), -1 (the tty's read answers the end of file, `Sread_tty`).
"Read what a pipe holds, at most `size` bytes into `buf` at `from`: the count, 0 at its end, -1 on error (pl-stream.c)."
function Sread_pipe(h::Sjulia_io, buf::Vector{UInt8}, from::Int, size::Int)::Int
    if !isopen(h.io)
        Base.Libc.errno(EBADF)
        return -1
    end
    return Sread_julia_io(h, buf, from, size)
end

# PORT: pl-stream.c Swrite_pipe
# DIVERGES: writes to the Julia IO (see `Sread_pipe`); an IO that was closed is a write to a closed descriptor (EBADF),
# -1 (the tty's write takes every byte, `Swrite_tty`).
"Write the `size` bytes of `buf` from `from` to a pipe: the count, or -1 on error (pl-stream.c)."
function Swrite_pipe(h::Sjulia_io, buf::Vector{UInt8}, from::Int, size::Int)::Int
    if !isopen(h.io)
        Base.Libc.errno(EBADF)
        return -1
    end
    return Swrite_julia_io(h, buf, from, size)
end

# PORT: pl-stream.c Scontrol_file
# DIVERGES: `arg` is a reference to what upstream's pointer receives (an `int64_t *` for SIO_GETSIZE, an `int *` for
# SIO_GETFILENO), a reference for every action; the handle is a Julia IO, whose descriptor `S__julia_fd` finds (a buffer or a
# closed IO has none: -1).
"A file's `control` function: 0, or -1 for an action it does not know or a size or descriptor it cannot give (pl-stream.c)."
function Scontrol_file(h::Sjulia_io, action::Int, arg::Base.RefValue{Int64})::Int
    if action == SIO_GETSIZE
        st = S__fstat(S__julia_fd(h))
        st === nothing && return -1
        arg[] = Int64(filesize(st))
        return 0
    elseif action == SIO_SETENCODING || action == SIO_FLUSHOUTPUT
        return 0
    elseif action == SIO_GETFILENO
        return Scontrol_pipe(h, action, arg)
    else
        return -1
    end
end

# PORT: pl-stream.c Sopen_iri_or_file
# DIVERGES: returns `(stream, errno)` as `Sopen_file` does; `iri_hook` is the function `(path, mname)` that opens the IRI
# `path` for `mname` (`:read` or `:write`) and answers the stream or `nothing` (upstream's hook answers false, `errno` is
# then left as 0 here); it is called through `Base.invokelatest` (a function of any type). The form `Sopen_iri_or_file(ld, path,
# how)` (src/os/pl-files.jl, where `PL_local_data` is known) is upstream's own: it passes `iri_hook(path, IRI_OPEN, mname, 0, &s)` of the engine `ld` (upstream: `GET_LD`).
"Open `path` as `how` says: through `iri_hook` if it is an IRI, else `Sopen_file`; the stream and 0, or `nothing` and the errno (pl-stream.c)."
function Sopen_iri_or_file(
    path::String, how::String, iri_hook::Function
)::Tuple{Union{Nothing, IOSTREAM}, Int}
    if file_name_is_iri(path) != 0
        mname = !isempty(how) && how[1] == 'r' ? :read : :write
        s = Base.invokelatest(iri_hook, path, mname)::Union{Nothing, IOSTREAM}
        s === nothing && return (nothing, 0)
        for m in chop(how; head=1, tail=0)
            if m == 'b'
                s.flags &= ~SIO_TEXT
                s.encoding = ENC_OCTET
                s.newline = SIO_NL_POSIX
            elseif m == 'r'
                s.flags &= ~SIO_RECORDPOS
                s.position = nothing
            end
        end
        return (s, 0)
    end
    return Sopen_file(path, how)
end

# ── STREAM2-F: formatted output (pl-stream.c, section PRINTF) ───────────────────────────────────
# DIVERGES, the whole section: C's variable argument list (`...`, `va_list`) is a `Vector{SvaArg}` consumed from the front
# (the caller's vector is not changed: a `va_list` passed on is a copy); a conversion that finds the vector empty or an
# argument of another kind throws an `ArgumentError` (upstream: undefined behaviour). The format `fm` is a byte vector read
# to its first 0 byte (or its end), or a `String` (its UTF-8 bytes). `char` is signed as on x86-64: a format byte >= 0x80
# reaches `Sputcode` negative and the call fails with -1 (upstream does the same; a non-ASCII literal belongs in a `%Us` argument).
# The process-global `Soutput` and `Serror` are the arguments
# `soutput` and `serror` (see `Sgets`). No code: `Svfscanf` (`#if 0`). `%As` is pl-write.c's `writeAtomText` (src/pl-write.jl).
# No code: pl-stream.c's `print_trace` (`DEBUG_IO_LOCKS`, which no build file defines), and pl-stream.h's `dbgfd`, `dbgflush`, `Sreference_`,
# `Sunreference_`, `S__created` and `S__destroyed` (`O_DEBUG_STREAM_REFERENCES`, likewise), which log each reference to a stream in the file
# `SWIPL_DEBUG_IOREF` names. Without that macro `Sreference` and `Sunreference` only count.

# ORIGINAL: pl-stream.c's `va_arg` kinds as the arguments of the Julia functions: an integer (`Int64`, or `UInt64` for a
# pointer or a `size_t`), a `double`, a `char *` (`nothing` is NULL; a `String` or the bytes of a C string), a `wchar_t *` (`Vector{Int32}`).
"One argument of a C variable argument list, as `Svfprintf` consumes it."
const SvaArg = Union{Nothing, Int64, UInt64, Float64, String, Vector{UInt8}, Vector{Int32}}

# PORT: pl-stream.c TMPBUFSIZE
"The temporary buffer of `Svfprintf` for an unbuffered stream (pl-stream.c)."
const TMPBUFSIZE = 256

# ORIGINAL: pl-stream.c's `A_LEFT`/`A_RIGHT` defines of Svfprintf (`A_RIGHT` is taken by pl-comp.c's constant of that name).
const _SVF_A_LEFT = 0
const _SVF_A_RIGHT = 1

# PORT: pl-stream.c INT_INT
"`int_type`: the C type of an integer conversion: `int` (`%d`) (pl-stream.c)."
const INT_INT = 0
# PORT: pl-stream.c INT_LONG
"`int_type`: `long` (`%ld`) (pl-stream.c)."
const INT_LONG = 1
# PORT: pl-stream.c INT_LONG_LONG
"`int_type`: `long long` (`%lld`) (pl-stream.c)."
const INT_LONG_LONG = 2
# PORT: pl-stream.c INT_SIZE_T
"`int_type`: `size_t` (`%zd`) (pl-stream.c)."
const INT_SIZE_T = 3
# PORT: pl-stream.c INT_PTRDIFF_T
"`int_type`: `ptrdiff_t` (`%td`) (pl-stream.c)."
const INT_PTRDIFF_T = 4

# ORIGINAL: `va_arg(args, T)` of Svfprintf: the argument at index `ai` of `args`, the conversion `conv` named in the error.
function _sva_next(args::Vector{SvaArg}, ai::Int, conv::Int)::SvaArg
    ai <= length(args) ||
        throw(
            ArgumentError("Svfprintf: no argument left for the conversion `$(Char(conv))'")
        )
    return args[ai]
end

# ORIGINAL: `va_arg(args, int)`, `va_arg(args, long)`, `va_arg(args, int64_t)`, `va_arg(args, size_t)`: an integer, `UInt64` as its bits.
function _sva_int(args::Vector{SvaArg}, ai::Int, conv::Int)::Int64
    x = _sva_next(args, ai, conv)
    x isa Int64 && return x
    x isa UInt64 && return x % Int64
    throw(ArgumentError("Svfprintf: the conversion `$(Char(conv))' wants an integer"))
end

# ORIGINAL: `va_arg(args, double)`: a `Float64`.
function _sva_double(args::Vector{SvaArg}, ai::Int, conv::Int)::Float64
    x = _sva_next(args, ai, conv)
    x isa Float64 && return x
    throw(ArgumentError("Svfprintf: the conversion `$(Char(conv))' wants a Float64"))
end

# ORIGINAL: `va_arg(args, char *)` / `va_arg(args, wchar_t *)`: `nothing` (NULL), a `Vector{Int32}` for `%Ws`, else bytes (a `String`'s UTF-8 bytes).
function _sva_cstr(
    args::Vector{SvaArg}, ai::Int, enc::IOENC
)::Union{Nothing, Vector{UInt8}, Vector{Int32}}
    x = _sva_next(args, ai, Int('s'))
    x === nothing && return nothing
    if enc == ENC_WCHAR
        x isa Vector{Int32} && return x
        x isa String && return Int32[Int32(codepoint(c)) for c in x]
    else
        x isa Vector{UInt8} && return x
        x isa String && return Vector{UInt8}(codeunits(x))
    end
    throw(ArgumentError("Svfprintf: the conversion `s' wants text of the encoding $enc"))
end

# PORT: pl-utf8.h text_next_char
# DIVERGES: `b` and `i` in place of `const char **s`: the result is `(the index after the character, the character)`; the
# encodings that cannot represent all code points answer -1 without moving, as upstream (its callers never pass them: the
# loop would not end). `ENC_WCHAR` is the method on a `Vector{Int32}`, the wide characters one element each, which is
# `get_wchar` where `sizeof(wchar_t)` is 4 (the `SIZEOF_WCHAR_T == 2` branch, UTF-16 pairs, is Windows'); a byte vector in
# `ENC_WCHAR`, or wide characters in another encoding, answer -1 too. Past the end of `b` a byte is read as 0, as `_byte`.
"The character at index `i` of the bytes `b` in `enc` (`ENC_ANSI` is ISO Latin-1 here) and the index after it (pl-utf8.h)."
function text_next_char(b::AbstractVector{UInt8}, i::Int, enc::IOENC)::Tuple{Int, Int}
    if enc == ENC_ANSI || enc == ENC_ISO_LATIN_1
        return (i + 1, _byte(b, i))
    elseif enc == ENC_UTF8
        _, next, cp = _PL__utf8_code_point(b, i, 0)
        return (next, cp)
    end
    return (i, -1)
end
"The `ENC_WCHAR` case of `text_next_char`: the wide character at index `i` of `w` and the index after it (pl-utf8.h)."
function text_next_char(w::AbstractVector{Int32}, i::Int, enc::IOENC)::Tuple{Int, Int}
    enc == ENC_WCHAR || return (i, -1)
    return (i + 1, Int(w[i]))
end

# ORIGINAL: `Svfprintf`'s `OUTFS` loops (they call `text_next_char`), here for a whole byte vector at once: UTF-8 is read by
# `utf8_get_char`, which decodes as the `PL_utf8_code_point` of `text_next_char` does (`_PL__utf8_get_char` calls `_PL__utf8_code_point`).
# The encodings that cannot represent all code points (anything but ANSI, ISO Latin-1, UTF-8, WCHAR) never reach it. ENC_ANSI is
# a byte as a character, as upstream.
"The character codes of the bytes `b` in the encoding `enc` (pl-stream.c)."
function _svf_text_chars(b::Vector{UInt8}, enc::IOENC)::Vector{Int}
    out = Int[]
    if enc == ENC_UTF8
        i = 1
        while i <= length(b)
            i, c = utf8_get_char(b, i)
            push!(out, c)
        end
    else
        for x in b
            push!(out, Int(x))
        end
    end
    return out
end

# ORIGINAL: the `SNPRINTF3` of the integer conversions of Svfprintf (`%d %i %o %u %x %X`, `%#` for `modified`): C's `snprintf` of
# `v` as the `int_type` `islong` says, without width or precision (the field is aligned by the caller).
function _svf_int(conv::Int, islong::Int, modified::Bool, v::Int64)::Vector{UInt8}
    if conv == Int('d') || conv == Int('i')
        sv = islong == INT_INT ? Int64(v % Int32) : v
        return Vector{UInt8}(codeunits(string(sv)))
    end
    u = islong == INT_INT ? UInt64(v % UInt32) : v % UInt64
    if conv == Int('u')
        return Vector{UInt8}(codeunits(string(u)))
    elseif conv == Int('o')
        d = string(u; base=8)
        return Vector{UInt8}(codeunits((modified && u != 0 ? "0" : "") * d))
    end
    d = string(u; base=16)
    if conv == Int('X')
        d = uppercase(d)
    end
    pre = modified && u != 0 ? (conv == Int('X') ? "0X" : "0x") : ""
    return Vector{UInt8}(codeunits(pre * d))
end

# ORIGINAL: the `SNPRINTF3`/`SNPRINTF4` of the floating point conversions of Svfprintf (`%f %e %E %g %G`): `pl-fmt.jl`'s
# `_fmt_c_printf_float` (C's `snprintf` of one `double`); `modified` (the `#` flag) keeps the decimal point, and `%#g`
# its trailing zeros.
function _svf_float(
    conv::Int, modified::Bool, has_prec::Bool, prec::Int, v::Float64
)::Vector{UInt8}
    p = has_prec && prec >= 0 ? prec : 6
    str = _fmt_c_printf_float(v, conv, p, modified)
    if modified && isfinite(v) && !occursin('.', str)
        ei = findfirst(c -> c == 'e' || c == 'E', str)
        str = ei === nothing ? str * "." : str[1:(ei - 1)] * "." * str[ei:end]
    end
    return Vector{UInt8}(codeunits(str))
end

# PORT: pl-stream.c Svfprintf
# DIVERGES: see the section above (the argument list, the format). The `OUTCHR`, `OUTFS`, `SNPRINTF3/4` and
# `valdigit` macros are inlined, the sub-formatted field is a byte vector (`fbuf`) decoded with the encoding of the
# conversion (`%c` is UTF-8, numbers ANSI), the field of `%s` a decoded vector; the width of a right aligned field is
# what upstream counts (`%c`: the UTF-8 bytes; `%s`: bytes for ANSI, characters for UTF-8, elements for WCHAR; `%Ls`: upstream
# asserts, as the `@assert` here). Upstream's `fs_malloced` (a field larger than 100 bytes) has no code here. `%As` is
# `writeAtomText` (src/pl-write.jl; its precision is in elements, `%WAs` takes a `Vector{Int32}`).
# As upstream, an error leaves the stream's temporary buffer in place.
"Write the format `fm` with the arguments `args` to `s`: the number of characters written, or -1 on error (pl-stream.c)."
function Svfprintf(s::IOSTREAM, fm::Vector{UInt8}, args::Vector{SvaArg})::Int
    printed = 0
    nz = findfirst(==(0x00), fm)
    n = nz === nothing ? length(fm) : nz - 1
    ai = 1
    tmpbuf = false

    SLOCK(s)
    if s.buffer == 0 && (s.flags & SIO_NBUF) != 0
        S__setbuf(s, Vector{UInt8}(undef, TMPBUFSIZE), TMPBUFSIZE)
        tmpbuf = true
    end

    i = 1
    while i <= n
        c0 = Int(fm[i])
        if c0 == Int('%')
            i += 1
            if i <= n && fm[i] == UInt8('%')
                printed += 1
                Sputcode(Int('%'), s) < 0 && return (SUNLOCK(s); -1)
                i += 1
                continue
            end
            align = _SVF_A_RIGHT
            modified = false
            has_arg1 = false
            has_arg2 = false
            arg1 = 0
            arg2 = 0
            islong = 0
            pad = Int(' ')
            enc = ENC_ANSI
            chars = Int[]                   # the field, as the characters OUTFS writes
            fw = 0                          # the width a right aligned field counts
            lat1 = false                    # an ISO Latin-1 `%s`: upstream's `assert(0)` of the width

            while i <= n
                f = Int(fm[i])
                if f == Int('+')
                    align = _SVF_A_RIGHT
                elseif f == Int('-')
                    align = _SVF_A_LEFT
                elseif f == Int('0')
                    pad = Int('0')
                elseif f == Int(' ')
                    pad = Int(' ')
                elseif f == Int('#')
                    modified = true
                else
                    break
                end
                i += 1
            end

            if i <= n && fm[i] == UInt8('*')
                has_arg1 = true
                i += 1
                arg1 = Int(_sva_int(args, ai, Int('*')) % Int32)
                ai += 1
            elseif i <= n && UInt8('0') <= fm[i] <= UInt8('9')
                fm[i] == UInt8('0') && (pad = Int('0'))
                arg1 = Int(fm[i]) - Int('0')
                has_arg1 = true
                i += 1
                while i <= n && UInt8('0') <= fm[i] <= UInt8('9')
                    arg1 = arg1 * 10 + (Int(fm[i]) - Int('0'))
                    i += 1
                end
            end
            if i <= n && fm[i] == UInt8('.')
                has_arg2 = true
                i += 1
                if i <= n && fm[i] == UInt8('*')
                    arg2 = Int(_sva_int(args, ai, Int('*')) % Int32)
                    ai += 1
                    i += 1
                else
                    arg2 = 0
                    while i <= n && UInt8('0') <= fm[i] <= UInt8('9')
                        arg2 = arg2 * 10 + (Int(fm[i]) - Int('0'))
                        i += 1
                    end
                end
            end

            if i <= n && fm[i] == UInt8('l')
                islong = INT_LONG
                i += 1
            end
            f = i <= n ? Int(fm[i]) : 0
            if f == Int('l')
                islong = INT_LONG_LONG
                i += 1
            elseif f == Int('z')
                islong = INT_SIZE_T
                i += 1
            elseif f == Int('t')
                islong = INT_PTRDIFF_T
                i += 1
            elseif f == Int('L')
                enc = ENC_ISO_LATIN_1
                i += 1
            elseif f == Int('U')
                enc = ENC_UTF8
                i += 1
            elseif f == Int('W')
                enc = ENC_WCHAR
                i += 1
            end

            conv = i <= n ? Int(fm[i]) : 0
            # %As, %UAs, ...: the string as a Prolog atom (pl-write.c writeAtomText); the precision is its length in elements,
            # and it writes to `s` itself, so the field width does not apply (the `continue` skips the field code below)
            if conv == Int('A') && i < n && fm[i + 1] == UInt8('s')
                atext = _sva_cstr(args, ai, enc)
                ai += 1
                alen = -1
                if atext === nothing
                    atext = Vector{UInt8}(codeunits("(null)"))
                    enc = ENC_ISO_LATIN_1
                elseif has_arg2 && arg2 >= 0
                    alen = arg2
                end
                an = writeAtomText(s, atext, alen, enc)
                an < 0 && return (SUNLOCK(s); -1)
                printed += an
                i += 2
                continue
            end

            if conv == Int('c')
                cv = Int(_sva_int(args, ai, conv) % Int32)
                ai += 1
                bytes = UInt8[]
                utf8_put_char(bytes, cv)
                enc = ENC_UTF8
                chars = _svf_text_chars(bytes, enc)
                fw = length(bytes)
            elseif conv == Int('p')
                pv = _sva_int(args, ai, conv) % UInt64
                ai += 1
                bytes = Vector{UInt8}(codeunits("0x" * string(pv; base=16)))
                chars = _svf_text_chars(bytes, enc)
                fw = length(bytes)
            elseif conv == Int('d') || conv == Int('i') || conv == Int('o') ||
                conv == Int('u') ||
                conv == Int('x') || conv == Int('X')
                iv = _sva_int(args, ai, conv)
                ai += 1
                bytes = _svf_int(conv, islong, modified, iv)
                chars = _svf_text_chars(bytes, enc)
                fw = length(bytes)
            elseif conv == Int('f') || conv == Int('e') || conv == Int('E') ||
                conv == Int('g') ||
                conv == Int('G')
                dv = _sva_double(args, ai, conv)
                ai += 1
                bytes = _svf_float(conv, modified, has_arg2, arg2, dv)
                chars = _svf_text_chars(bytes, enc)
                fw = length(bytes)
            elseif conv == Int('s')
                txt = _sva_cstr(args, ai, enc)
                ai += 1
                if txt === nothing
                    txt = Vector{UInt8}(codeunits("(null)"))
                    enc = ENC_ISO_LATIN_1
                end
                if txt isa Vector{Int32}
                    z = findfirst(==(Int32(0)), txt)
                    nel = z === nothing ? length(txt) : z - 1
                    chars = Int[Int(txt[k]) for k in 1:nel]
                    fw = nel
                else
                    z = findfirst(==(0x00), txt)
                    nb = z === nothing ? length(txt) : z - 1
                    sb = txt[1:nb]
                    chars = _svf_text_chars(sb, enc)
                    if enc == ENC_ANSI
                        fw = nb
                    elseif enc == ENC_UTF8
                        fw = utf8_strlen(sb, 1, nb)
                    else
                        lat1 = true
                    end
                end
            end

            if has_arg1
                if align == _SVF_A_LEFT
                    for ch in chars
                        printed += 1
                        Sputcode(ch, s) < 0 && return (SUNLOCK(s); -1)
                    end
                    w = length(chars)
                    while w < arg1
                        printed += 1
                        Sputcode(pad, s) < 0 && return (SUNLOCK(s); -1)
                        w += 1
                    end
                else
                    lat1 &&
                        @assert false "Svfprintf: right aligned %Ls (upstream: assert(0))"
                    if fw < arg1
                        w = arg1 - fw
                        while w > 0
                            printed += 1
                            Sputcode(pad, s) < 0 && return (SUNLOCK(s); -1)
                            w -= 1
                        end
                    end
                    for ch in chars
                        printed += 1
                        Sputcode(ch, s) < 0 && return (SUNLOCK(s); -1)
                    end
                end
            else
                for ch in chars
                    printed += 1
                    Sputcode(ch, s) < 0 && return (SUNLOCK(s); -1)
                end
            end
            i += 1
        elseif c0 == Int('\\') && i < n
            printed += 1
            Sputcode(Int(fm[i + 1] % Int8), s) < 0 && return (SUNLOCK(s); -1)
            i += 2
        else
            printed += 1
            Sputcode(Int(fm[i] % Int8), s) < 0 && return (SUNLOCK(s); -1)
            i += 1
        end
    end

    if tmpbuf
        S__removebuf(s) < 0 && return (SUNLOCK(s); -1)
    end
    SUNLOCK(s)
    return printed
end
Svfprintf(s::IOSTREAM, fm::String, args::Vector{SvaArg})::Int =
    Svfprintf(s, Vector{UInt8}(codeunits(fm)), args)

# PORT: pl-stream.c Sfprintf
# DIVERGES: the arguments are the trailing `args` (see the section above).
"Write the format `fm` with `args` to `s`: the characters written, or -1 (pl-stream.c)."
function Sfprintf(s::IOSTREAM, fm::Union{String, Vector{UInt8}}, args::SvaArg...)::Int
    return Svfprintf(s, fm, SvaArg[args...])
end

# PORT: pl-stream.c SfprintfX
# DIVERGES: as `Sfprintf` (upstream differs only in its header's "check format" attribute).
"`Sfprintf` without the format check (pl-stream.c)."
function SfprintfX(s::IOSTREAM, fm::Union{String, Vector{UInt8}}, args::SvaArg...)::Int
    return Svfprintf(s, fm, SvaArg[args...])
end

# PORT: pl-stream.c Sprintf
# DIVERGES: the process-global `Soutput` is the argument `soutput` (see `Sgets`).
"Write the format `fm` with `args` to `soutput`: the characters written, or -1 (pl-stream.c)."
function Sprintf(soutput::IOSTREAM, fm::Union{String, Vector{UInt8}}, args::SvaArg...)::Int
    return Svfprintf(soutput, fm, SvaArg[args...])
end

# PORT: pl-stream.c Svprintf
# DIVERGES: the process-global `Soutput` is the argument `soutput` (see `Sgets`); `args` is the `va_list`.
"`Sprintf` with the argument list as one vector (pl-stream.c)."
function Svprintf(
    soutput::IOSTREAM, fm::Union{String, Vector{UInt8}}, args::Vector{SvaArg}
)::Int
    return Svfprintf(soutput, fm, args)
end

# PORT: pl-stream.c Svsprintf
# DIVERGES: the buffer is the stream's memory and its length is the limit (upstream: `limitp = ~0`, no limit, an overflow
# writes past the buffer): a result longer than `length(buf) - 1` bytes fails with -1; the 0 byte is written at the end only
# if the result is not -1.
"Write the format `fm` with `args` into `buf`, 0-terminated: the characters written, or -1 (pl-stream.c)."
function Svsprintf(
    buf::Vector{UInt8}, fm::Union{String, Vector{UInt8}}, args::Vector{SvaArg}
)::Int
    s = Sopen_buffer(buf, length(buf))
    rval = Svfprintf(s, fm, args)
    rval >= 0 && (s.mem[s.bufp] = 0x00)
    return rval
end

# PORT: pl-stream.c Ssprintf
"Write the format `fm` with `args` into `buf`, 0-terminated: the characters written, or -1 (pl-stream.c)."
function Ssprintf(
    buf::Vector{UInt8}, fm::Union{String, Vector{UInt8}}, args::SvaArg...
)::Int
    return Svsprintf(buf, fm, SvaArg[args...])
end

# PORT: pl-stream.c Svsnprintf
# DIVERGES: `Sopen_buffer` and `Sclose_buffer` make and end the stream of `buf`'s first `size` bytes, as the section's note on `Svsprintf`.
"Write at most `size - 1` bytes of the format `fm` with `args` into `buf`, 0-terminated: the characters written, or -1 (pl-stream.c)."
function Svsnprintf(
    buf::Vector{UInt8}, size::Int, fm::Union{String, Vector{UInt8}}, args::Vector{SvaArg}
)::Int
    s = Sopen_buffer(buf, size)
    rval = Svfprintf(s, fm, args)
    Sclose_buffer(s)
    return rval
end

# PORT: pl-stream.c Ssnprintf
"Write at most `size - 1` bytes of the format `fm` with `args` into `buf`, 0-terminated (pl-stream.c)."
function Ssnprintf(
    buf::Vector{UInt8}, size::Int, fm::Union{String, Vector{UInt8}}, args::SvaArg...
)::Int
    return Svsnprintf(buf, size, fm, SvaArg[args...])
end

# PORT: pl-stream.c SsnprintfX
# DIVERGES: as `Ssnprintf` (upstream differs only in its header's "check format" attribute).
"`Ssnprintf` without the format check (pl-stream.c)."
function SsnprintfX(
    buf::Vector{UInt8}, size::Int, fm::Union{String, Vector{UInt8}}, args::SvaArg...
)::Int
    return Svsnprintf(buf, size, fm, SvaArg[args...])
end

# PORT: pl-stream.c Svdprintf
# DIVERGES: the process-global `Serror` is the argument `serror` (see `Sgets`); `Sunlock` at the
# end writes out an unbuffered output stream's bytes; the Windows debugger output is not.
"Write the format `fm` with `args` to `serror` and flush it: the characters written, or -1 (pl-stream.c)."
function Svdprintf(
    serror::IOSTREAM, fm::Union{String, Vector{UInt8}}, args::Vector{SvaArg}
)::Int
    Slock(serror) < 0 && return -1
    rval = Svfprintf(serror, fm, args)
    Sflush(serror) != 0 && (rval = -1)
    Sunlock(serror)
    return rval
end

# PORT: pl-stream.c Sdprintf
# DIVERGES: the process-global `Serror` is the argument `serror` (see `Sgets`).
"Write the format `fm` with `args` to `serror` and flush it (pl-stream.c)."
function Sdprintf(serror::IOSTREAM, fm::Union{String, Vector{UInt8}}, args::SvaArg...)::Int
    return Svdprintf(serror, fm, SvaArg[args...])
end

# PORT: pl-stream.c SdprintfX
# DIVERGES: as `Sdprintf` (upstream differs only in its header's "check format" attribute).
"`Sdprintf` without the format check (pl-stream.c)."
function SdprintfX(serror::IOSTREAM, fm::Union{String, Vector{UInt8}}, args::SvaArg...)::Int
    return Svdprintf(serror, fm, SvaArg[args...])
end

# PORT: pl-stream.c Sdprintf_ex
# DIVERGES: the process-global `Serror` is the argument `serror` (see `Sgets`); upstream defines it under `O_DEBUG` only (and then
# redefines `Sdprintf` as a macro that calls it with the file and line): a function here, called with the channel (`nothing`: none),
# the file and the line by the caller. The channel and the file are ASCII (indexed as bytes).
"`Sdprintf` of the arguments after the format, preceded by `[channel] file:line: ` when `serror` is at the start of a line (pl-stream.c)."
function Sdprintf_ex(
    serror::IOSTREAM, channel::Union{Nothing, String}, file::String, line::Int,
    fm::Union{String, Vector{UInt8}}, args::SvaArg...
)::Int
    if serror.position !== nothing && serror.position.linepos == 0 && channel !== nothing
        logfmt = "[%s] %s:%d: "
        if startswith(channel, "DBG_LEVEL")
            channel = channel[10:end]
            logfmt = "<%s> %s:%d: "
        end
        startswith(file, "../") && (file = file[4:end])
        Sdprintf(serror, logfmt, channel, file, line)
    end
    return Svdprintf(serror, fm, SvaArg[args...])
end
