# UPSTREAM: swipl-devel src/pl-global.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-incl.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-init.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/os/pl-locale.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-variant.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-rec.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/os/pl-file.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-gc.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-qlf.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/os/pl-os.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/os/pl-os.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-term.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-load.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-fli.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-trace.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-tabling.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-comp.c @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1997-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): structure only, d755bdc4 — pl-variant.c: cell-tag access behind pl-data.h macros, no change of value, order, error or side effect. Also re-cited: pl-incl.h: access-only (d755bdc4) ported; ATOM_RESERVE_BATCH is pl-incl.jl:460 (commit 5); the PLFLAG_EPILOG comma is no value. Also re-cited: pl-global.h: the tabling fields and LD->profile are in src/pl-global.jl; pl-file.c: set_eof_action, newline mode (cd67bb35, dfc1c55d, 4f259069) ported; shareStandardStream (87fc7589) is in src/os/pl-file.jl.
# THE GLOBAL AND THREAD-LOCAL DATA the clause database reads — the fields of SWI-Prolog's
# `struct PL_global_data` (GD) and `struct PL_local_data` (LD) that the ported code uses.
#
# DIVERGES (both structs): upstream has ONE GD per process and one LD per thread, reached through
# globals. The kernel allows no module-level mutable state (tools/lint_globals.jl), so a GD and an
# LD are VALUES the caller creates and passes wherever upstream reads `GD->` or `LD->`: one GD
# per database, over one term type `T`, and as upstream one LD per thread or engine. One process-wide counter is
# allowlisted (`_KERNEL_VAR_COUNTER`, tools/lint_globals.jl).

# PORT: pl-global.h source_location
# DIVERGES: the file is the atom (`nothing` for NULL_ATOM).
"Where a term starts: its source file and position (pl-global.h)."
mutable struct source_location{T}
    file::Union{Nothing, T}     # current source file
    position::IOPOS             # Line, line pos, char and byte
end

# `*d = *s`: upstream assigns the struct. `LD->read_source` and a read's `start_of_term` are one record each, written in place.
function copy_source_location!(
    d::source_location{T}, s::source_location{T}
)::source_location{T} where {T}
    d.file = s.file
    p, q = d.position, s.position
    p.byteno = q.byteno
    p.charno = q.charno
    p.lineno = q.lineno
    p.linepos = q.linepos
    p.esc_state = q.esc_state
    return d
end

# `source_location oldsrc = LD->read_source;`: the copy a caller keeps over a read and writes back with `copy_source_location!`.
copy_source_location(s::source_location{T}) where {T} =
    copy_source_location!(source_location{T}(nothing, IOPOS()), s)

# PORT: pl-global.h hook as event_hooks
# DIVERGES: GD's `event.hook` struct as a mutable struct of its own (a list is created at its first listener, as
# `get_event_list` does).
"The event lists of the database (pl-global.h `GD->event.hook`): `nothing` until a first listener (NULL)."
mutable struct event_hooks{T}
    onabort::Union{Nothing, event_list{T, definition{T}}}           # the `abort` event's listeners
    onerase::Union{Nothing, event_list{T, definition{T}}}           # erased clause or dbref
    onbreak::Union{Nothing, event_list{T, definition{T}}}           # breakpoint change
    onframefinish::Union{Nothing, event_list{T, definition{T}}}     # Debugged frame finished
    onthreadstart::Union{Nothing, event_list{T, definition{T}}}     # thread start hook
    onthreadexit::Union{Nothing, event_list{T, definition{T}}}      # thread exit hook
    onuntable::Union{Nothing, event_list{T, definition{T}}}         # Untable after reload
    const functions::Vector{event_function}                         # (the C functions the lists' callbacks name by index: `register_event_function`, TH1)
end
event_hooks{T}() where {T} =
    event_hooks{T}(
        nothing, nothing, nothing, nothing, nothing, nothing, nothing, event_function[]
    )

# PORT: pl-init.h pl_options_t
# (swipl-devel cbf4e189, src/pl-init.h:61-95; `GD->options`, filled by pl-init.c `initDefaultOptions` and
# `parseCommandLineOptions`, read by `$cmd_option_val/2`, pl-prims.c:6340-6440, and by the Prolog flags)
# DIVERGES (representation only): `opt_list` (a C linked list of strings, appended at the end) is a `Vector{String}`;
# `char *` is `Union{Nothing, String}` (`nothing` = NULL); sizes are `Int` (bytes).
# STRUCT TYPE ONLY: the field of `PL_global_data` that holds it is LB7's struct commit (evidence/LB7/plan.md).
"""
    pl_options_t(; kw...)

The command-line options (pl-init.h `pl_options_t`): the stack and table limits in bytes, the lists `goals` (`-g`),
`scriptFiles` (`-s`, `-l`), `search_paths` (`-p`) and `defines` (`-D`), the strings `topLevel` (`-t`), `initFile`
(`-f`), `systemInitFile` (`-F`), `config`, `pldoc_server`, `bootFrom` (`-x`), `compileOut` (`-o`), `saveclass`,
`on_error` and `on_warning`, and the switches. `xpce` is `-1` until `--pce`/`--no-pce` sets it.
"""
Base.@kwdef mutable struct pl_options_t
    stackLimit::Int = 0                          # size_t stackLimit: total stack limit
    tableSpace::Int = 0                          # size_t tableSpace
    sharedTableSpace::Int = 0                    # size_t sharedTableSpace (O_PLMT)
    goals::Vector{String} = String[]             # opt_list *goals: initialization goals (-g)
    topLevel::Union{Nothing, String} = nothing   # char *topLevel: toplevel goal (-t)
    initFile::Union{Nothing, String} = nothing   # char *initFile: -f initialisation file
    systemInitFile::Union{Nothing, String} = nothing   # char *systemInitFile: -F initialisation file
    config::Union{Nothing, String} = nothing     # char *config: show config info
    scriptFiles::Vector{String} = String[]       # opt_list *scriptFiles (-s, -l)
    search_paths::Vector{String} = String[]      # opt_list *search_paths (-p path)
    defines::Vector{String} = String[]           # opt_list *defines (-Dname=value)
    pldoc_server::Union{Nothing, String} = nothing   # char *pldoc_server (--pldoc=Server)
    bootFrom::Union{Nothing, String} = nothing   # char *bootFrom (-x file)
    compileOut::Union{Nothing, String} = nothing # char *compileOut: file to store compiler output (-o)
    saveclass::Union{Nothing, String} = nothing  # char *saveclass: type of saved state
    compile::Bool = false                        # -c source ...
    silent::Bool = false                         # -q: quiet operation
    traditional::Bool = false                    # --traditional: no version 7 exts
    nothreads::Bool = false                      # --no-threads
    nosignals::Bool = false                      # --no-signals
    win_app::Bool = false                        # --win-app: be Windows application (Windows only)
    on_error::Union{Nothing, String} = nothing   # --on-error
    on_warning::Union{Nothing, String} = nothing # --on-warning
    xpce::Int = -1                               # int xpce: --no-pce (-1 = not given)
    sigalert::Int = -1                           # GD->signals.sig_alert as --sigalert=N sets it (-1 = not given)
end

# PORT: pl-global.h cmdline as pl_cmdline_t
# (swipl-devel cbf4e189, src/pl-global.h, the `cmdline` member of `PL_global_data`: `os_argc`, `os_argv`, `appl_argc`,
# `appl_argv`, `packs`, `optimise`, `appl_malloc`)
# DIVERGES (representation only): the `argc`/`argv` pairs are `Vector{String}`; `appl_malloc` (whether `appl_argv` is to be freed) is left out.
"""
    pl_cmdline_t(; kw...)

`GD->cmdline`: the process's arguments (`os_argv`), the arguments left to the application after the options
(`appl_argv`, what the `argv` flag holds), and the switches `-O` (`optimise`) and `--no-packs` (`packs`).
"""
Base.@kwdef mutable struct pl_cmdline_t
    os_argv::Vector{String} = String[]           # os_argc, os_argv
    appl_argv::Vector{String} = String[]         # appl_argc, appl_argv
    packs::Bool = true                           # packs: attach packs (--no-packs)
    optimise::Bool = false                       # optimise: -O
end

# ORIGINAL (S13SIGOS): the state of the installed OS signal handlers, shared by every record of one handler table. Upstream needs none:
# its handler is `pl_signal_handler` and the old one is `saved_handler`. The design is at `set_sighandler` in src/pl-setup.jl.
"The installed OS signal handlers of a process: the libuv handles, the saved actions and the signals that arrived."
mutable struct os_signals_t
    @atomic arrived::UInt64             # bit sig-1: the signal arrived and is not yet raised in an engine
    @atomic unblock::UInt64             # bit sig-1: the signal is to be unblocked in thread 1
    unblocked::UInt64                   # bit sig-1: thread 1 had it blocked and it is unblocked now (thread 1 only)
    last_turn::UInt64                   # `time_ns()` of the last turn of the event loop taken by a running engine
    @atomic open::Bool                  # false after `closeOSSignals!`: the waiting task ends
    const wake::Threads.Event           # set by the libuv callback: a signal arrived
    const handles::Vector{Ptr{Cvoid}}   # per signal: its `uv_signal_t`, C_NULL for none
    const saved::Vector{Vector{UInt8}}  # per signal: the `struct sigaction` (Windows: the handler) before ours, empty for none
    const callbacks::Vector{Base.CFunction}     # Windows: the one handler `signal` was given, kept alive
end
os_signals_t() = os_signals_t(
    UInt64(0), UInt64(0), UInt64(0), UInt64(0), true, Threads.Event(true),
    fill(C_NULL, 64), [UInt8[] for _ in 1:64], Base.CFunction[]
)

# PORT: pl-incl.h sig_handler
# DIVERGES: `handler` is a TOKEN naming a handler function (the `SIGH_*` constants of src/pl-setup.jl; 0: none), where
# upstream holds a C function pointer: the kernel installs no OS handler and calls no C function, the token is what
# `$on_signal/4` reports as `'$foreign_function'(Token)`. `predicate` is the Prolog handler or `nothing` (NULL).
# `flags` and `saved_handler` are upstream's (`PLSIG_*`, src/pl-setup.jl; the saved OS handler is always 0 here).
"A signal's handler record (pl-incl.h `sig_handler`): `GD->signals.handlers[]`."
mutable struct sig_handler{T}
    saved_handler::Int                  # handler_t saved_handler: the OS handler before ours (0: none)
    handler::Int                        # handler_t handler: a handler token (0: none)
    predicate::Union{Nothing, Procedure{T}}   # predicate_t predicate: the Prolog handler
    flags::Int                          # unsigned int flags: PLSIG_*
    os::Union{Nothing, os_signals_t}    # Julia-only: the process's OS handlers (`initOSSignals!`), `nothing`: none is installed
end
sig_handler{T}() where {T} = sig_handler{T}(0, 0, nothing, 0, nothing)

# PORT: pl-global.h LD_MAGIC
"`PL_local_data.magic` of a valid local data (pl-global.h)."
const LD_MAGIC = UInt64(0x3cfd82b4)

# PORT: pl-locale.h LOCALE_MAGIC
"`PL_locale.magic` of a live locale (pl-locale.h)."
const LOCALE_MAGIC = 37838743

# PORT: pl-locale.h PL_locale as PL_locale_rec
# DIVERGES: named `PL_locale_rec` (src/os/pl-fmt.jl's `PL_locale` is the three-string view format/2 reads). `decimal_point`
# and `thousands_sep` are `String`s (upstream's `wchar_t *`); `grouping` is upstream's `char *` as the group sizes then a
# 0 (a `CHAR_MAX` entry: no more groups); `alias` and `symbol` are `nothing` for upstream's 0. `serial` has no upstream
# field: the number of the locale in `gd.locale.refs`, the payload of its blob (0 until the first blob is made), as the
# clause and record blobs of src/pl-dbref.jl; `refs` is that table, whose slot `free_locale` empties (upstream: `PL_free(l)`).
"A locale object: its alias, blob handle, reference count and the numeric conventions (pl-locale.h `PL_locale`)."
mutable struct PL_locale_rec{T}
    alias::Union{Nothing, T}                    # alias: named alias (if any)
    symbol::Union{Nothing, T}                   # symbol: blob handle
    magic::Int                                  # magic: LOCALE_MAGIC
    references::Threads.Atomic{Int}             # references: reference count (a stream shares it, `PL_locale`)
    decimal_point::String                       # decimal_point: radix character
    thousands_sep::String                       # thousands_sep: separator for digit groups left of the radix
    grouping::Vector{Int}                       # grouping: the group sizes, ended by 0
    serial::Int                                 # (the number in gd.locale.refs, the blob's payload)
    refs::Union{Nothing, module_blocks{Union{Nothing, PL_locale_rec{T}}}}   # (the table of that number, `nothing`: no number)
end

# PORT: pl-global.h locale as locale_state
# DIVERGES: `GD->locale.localeTable` is a vector of the aliased locales in creation order (upstream's hash table has no
# order the rows can rely on); `refs` has no upstream twin (the locales a locale blob names, by number). The current locale is the
# engine's: `ld.locale_current` (`LD->locale.current`, pl-global.h:906).
"The locale state of the database: the locale table and the system default (pl-global.h)."
mutable struct locale_state{T}
    const refs::module_blocks{Union{Nothing, PL_locale_rec{T}}}    # (the locales a locale blob names; `nothing`: freed)
    const table::Vector{PL_locale_rec{T}}       # locale.localeTable: name --> locale
    default_locale::Union{Nothing, PL_locale_rec{T}}    # locale.default_locale: system wide default
end
locale_state{T}() where {T} =
    locale_state{T}(
        module_blocks{Union{Nothing, PL_locale_rec{T}}}(), PL_locale_rec{T}[], nothing
    )

# PORT: pl-term.c entry as term_entry
# (defined here because the database's terminal state holds them)
# DIVERGES: `value` is `nothing`, the number or the atom, where upstream holds a word (0:
# none).
"One terminal capability: how it was read, its name and its value (pl-term.c `entry`)."
struct term_entry{T}
    type::T                                     # type of the entry
    name::T                                     # Name of the value
    value::Union{Nothing, Int, T}               # Value of the entry
end

# PORT: pl-global.h terminal as terminal_state
# DIVERGES: the buffers are Julia vectors and `_string_area_end` an offset into
# `_string_area`; the table is keyed by the word of the name's atom.
"The termcap buffers and the capabilities read (pl-global.h `terminal`; pl-term.c)."
mutable struct terminal_state{T}
    initialised::Int                            # STAT_START, STAT_OK, STAT_ERROR
    _string_area::Union{Nothing, Vector{UInt8}}
    _string_area_end::Int
    _buf_area::Union{Nothing, Vector{UInt8}}
    _capabilities::Union{Nothing, Dict{word, term_entry{T}}}
end
terminal_state{T}() where {T} = terminal_state{T}(0, nothing, 0, nothing, nothing)

# PORT: pl-incl.h on_halt as OnHalt
# DIVERGES (representation only; decided by the dispatcher for INIT3): upstream's `struct on_halt` (`function`, `argument`, `next`)
# without the link: a list is a `Vector{OnHalt}` in list order (the head, the most recent registration, first). `function_` is upstream's
# `halt_function`, `int (*)(int, void *)`, as a C function pointer (`Ptr{Cvoid}`, a `@cfunction` of a host or a C extension) that
# `run_on_halt!` calls through `ccall`; a Julia callable would need an abstractly typed field, which the type discipline refuses. The
# argument is the `void *`.
"A foreign function registered to run at halt (pl-init.c `struct on_halt`): the C function and its argument."
struct OnHalt
    function_::Ptr{Cvoid}
    argument::Ptr{Cvoid}
end

# PORT: pl-os.c canonical_dir
# DIVERGES: no `next` link (the chain of a bucket is the order of the `Vector` it sits in, newest first, as upstream's
# `createCanonicalDir` pushes at the head); `name` and `canonical` are `String`s, so upstream's pointer test
# `d->name != d->canonical` is a test of the texts (equal texts: nothing to copy); `device` and `inode` are Julia's
# `stat(path).device` and `.inode` (`UInt`), no `ccall`.
"One entry of `GD->os.dir_table` (pl-os.c): a directory name, its canonical name (symbolic links of its directory part resolved) and the device and inode it had when it was last verified."
mutable struct canonical_dir
    const name::String                          # name of directory
    const canonical::String                     # canonical name of directory
    device::UInt                                # device number
    inode::UInt                                 # inode number
end

# PORT: pl-load.c dl_entry
# DIVERGES: the shared objects' list is a vector in the database (`gd.dl`, below), where upstream links `dl_entry`s from the
# C globals `dl_head`/`dl_tail`: the kernel keeps no module-level mutable state (test/test_lint_globals.jl). `dlhandle` is
# `C_NULL` after `close_shared_object/1` (upstream: `NULL`); `file` is the atom of the file name.
"One shared object `open_shared_object/2,3` opened: Prolog's identifier, the `dlopen` handle, the file (pl-load.c)."
mutable struct dl_entry{T}
    id::Int                                                     # Prolog's identifier
    dlhandle::Ptr{Cvoid}                                        # DL libraries identifier
    file::T                                                     # Loaded filed (an atom)
end

# PORT: pl-load.c dl_plid as dl_state
# DIVERGES: see `dl_entry`; `vg` is `blocked_unload_shared_objects`' function-static `vg` (-1: not decided yet).
"The shared objects open: the last identifier given (`dl_plid`), the entries in the order opened, the unload decision `vg` (pl-load.c)."
mutable struct dl_state{T}
    plid::Int                                                   # next id to give, less one: `++dl_plid`
    const entries::module_blocks{dl_entry{T}}                          # loaded DL's, head to tail
    vg::Int                                                     # blocked_unload_shared_objects: -1 undecided, 0 false, 1 true
end
dl_state{T}() where {T} = dl_state{T}(0, module_blocks{dl_entry{T}}(), -1)

# PORT: pl-fli.c license as ForeignLicense
# DIVERGES (representation only): upstream's `static struct license` (`license_id`, `module_id`, `next`) without the link, the two `char *` as
# Strings (`store_string` copies them; the garbage collector frees); the list `pre_registered` is a `Vector{ForeignLicense}` in list order
# (the head, the latest registration, first), a field of the database (`foreign_pre_registered_licenses`: no module-level mutable state).
"A foreign library's license registered before the system is initialised (pl-fli.c `struct license`): the license id and the module's name."
struct ForeignLicense
    license_id::String
    module_id::String
end

# ORIGINAL (INIT17): glibc's `struct termios` on Linux (x86_64 and aarch64): four flag words, the line discipline, the 32 control characters and the two speeds;
# 60 bytes. A plain record: `==` is upstream's `memcmp`.
"The terminal settings of a descriptor (`struct termios`, Linux)."
struct termios_linux
    c_iflag::UInt32
    c_oflag::UInt32
    c_cflag::UInt32
    c_lflag::UInt32
    c_line::UInt8
    c_cc::NTuple{32, UInt8}
    c_ispeed::UInt32
    c_ospeed::UInt32
end
"The all-zero `Termios` (`memset(tio, 0, sizeof(*tio))`)."
termios_linux() = termios_linux(0, 0, 0, 0, 0, ntuple(_ -> 0x00, Val(32)), 0, 0)

# ORIGINAL (S13PLAT): <sys/termios.h> of macOS: `tcflag_t` and `speed_t` are `unsigned long`, `NCCS` is 20, there is no line discipline.
"The terminal settings of a descriptor (`struct termios`, macOS)."
struct termios_darwin
    c_iflag::UInt64
    c_oflag::UInt64
    c_cflag::UInt64
    c_lflag::UInt64
    c_cc::NTuple{20, UInt8}
    c_ispeed::UInt64
    c_ospeed::UInt64
end
termios_darwin() = termios_darwin(0, 0, 0, 0, ntuple(_ -> 0x00, Val(20)), 0, 0)

"The terminal settings of this system."
const Termios = Sys.isapple() ? termios_darwin : termios_linux

"The settings `r` with the output flags, the local flags and the control characters given (`PushTty`, pl-os.c)."
termios_raw(r::termios_linux, oflag, lflag, cc)::termios_linux =
    termios_linux(r.c_iflag, oflag, r.c_cflag, lflag, r.c_line, cc, r.c_ispeed, r.c_ospeed)
termios_raw(r::termios_darwin, oflag, lflag, cc)::termios_darwin =
    termios_darwin(r.c_iflag, oflag, r.c_cflag, lflag, cc, r.c_ispeed, r.c_ospeed)

# PORT: pl-os.h ttybuf
# DIVERGES: `state` is the saved settings as a value, `nothing` for upstream's NULL pointer.
"A saved terminal state (pl-os.h `ttybuf`): the terminal's settings (`nothing`: none saved) and Prolog's view of the mode."
mutable struct ttybuf
    state::Union{Nothing, Termios}                  # saved state
    mode::Int                                       # Prolog's view on mode
end
"A `ttybuf` with nothing saved, mode 0 (a zeroed C struct)."
ttybuf() = ttybuf(nothing, 0)

# ORIGINAL (INIT17): pl-file.c's `ttytab`, `ttymodified` and `ttyfileno` (-1), and `SetTtyState`'s static `MTOK_warned`.
"The terminal state of pl-file.c (`ttytab`, `ttymodified`, `ttyfileno`) and `SetTtyState`'s `MTOK_warned`."
mutable struct TtyGlobals
    tab::ttybuf
    modified::Bool
    fileno::Int
    warned::Bool
end
"No saved state, not modified, no descriptor, not warned."
TtyGlobals() = TtyGlobals(ttybuf(), false, -1, false)

# PORT: pl-global.h profile as gd_profile
# (`struct { struct PL_local_data *thread; } profile`; with pl-prof.c's file static `types`, the kernel having no module-level state)
# DIVERGES (representation only): `thread` is held as the `AbstractLocalData` of the thread (`PL_local_data` is defined after this record;
# the reader, src/pl-prof.jl, asserts the concrete type).
"Which thread is being profiled, and the registered profile types (pl-global.h `GD->profile`)."
mutable struct gd_profile
    thread::Union{Nothing, AbstractLocalData}                   # Thread being profiled
    const types::Vector{Union{Nothing, PL_prof_type_t}}         # (pl-prof.c `types[MAX_PROF_TYPES]`)
end
gd_profile() = gd_profile(nothing, new_prof_types())

# PORT: pl-global.h date as gd_date
# DIVERGES: a struct of its own; `tz_names` is pl-tai.c tz_name_as_atom's `static atom_t a[2]` (the names' text).
"`GD->date`: whether `tzset` ran, and the zone names `tz_name_as_atom` found first (pl-global.h, pl-tai.c)."
mutable struct gd_date
    tz_initialized::Bool                                        # time zone is initialized
    const tz_names::Vector{Union{Nothing, String}}              # standard, daylight saving: `nothing` until asked
end
gd_date() = gd_date(false, Union{Nothing, String}[nothing, nothing])

# PORT: pl-global.h PL_global_data
"""
    PL_global_data{T}()

The database-wide state (pl-global.h `struct PL_global_data`): the generation of the database,
the predicates with erased clauses, whether clause GC is running, the control functors the clause
compiler reads (pl-funct.c `registerControlFunctors`, the `CONTROL_F` flags of upstream's functor
table), registered once, when the database is created, as upstream registers them at start-up,
and the `user` module, whose procedure table holds the database's predicates. Field names are
upstream's, nesting flattened (`procedures.dirty` is `procedures_dirty`).
"""
mutable struct PL_global_data{T}
    @atomic _generation::gen_t                                  # generation of the database (`volatile gen_t`, pl-global.h:122:
    # Julia has no volatile; @atomic, acquire loads and release stores)
    procedures_dirty::Dict{Definition{T}, dirty_def_info{T}}    # procedures.dirty
    @atomic clauses_cgc_active::Bool                                    # clauses.cgc_active: CGC running
    clauses_cgc_space_factor::Int                               # clauses.cgc_space_factor: clause GC space factor, `\$cgc_params/6` (pl-setup.c:180; default 8)
    clauses_cgc_stack_factor::Float64                           # clauses.cgc_stack_factor: clause GC stack factor (pl-setup.c:181; default 0.03)
    clauses_cgc_clause_factor::Float64                          # clauses.cgc_clause_factor: clause GC clause factor (pl-setup.c:182; default 1.0)
    const functors_control::ControlFunctors                     # functors.array's CONTROL_F
    const modules::module_table{T}                              # tables.modules: the modules (creation order, by name)
    const modules_user::module_t{T}                             # modules.user: user module
    const modules_system::module_t{T}                           # modules.system: system module
    const subclause_names::SubClauseNames                       # (the ATOM_/FUNCTOR_ tables)
    const code_data::PL_code_data                               # PL_code_data (its supervisors)
    const procedures_dc_call_prolog0::Procedure{T}              # procedures.dc_call_prolog0
    procedures_equals2::Procedure{T}                            # procedures.equals2: =/2
    procedures_dcall1::Procedure{T}                             # procedures.dcall1: '<meta-call>'/1
    procedures_dgarbage_collect1::Procedure{T}                  # procedures.dgarbage_collect1: '$garbage_collect'/1, garbageCollect's node
    procedures_catch3::Procedure{T}                             # procedures.catch3: catch/3
    procedures_dwakeup1::Procedure{T}                           # procedures.dwakeup1: '$wakeup'/1 (AV3)
    procedures_arg3::Procedure{T}                               # procedures.arg3: arg/3 (ARGINL)
    procedures_is2::Procedure{T}                                # procedures.is2: is/2, A_ADD_FC's call with vmi_builtin false (VMIA1)
    procedures_strict_equal2::Procedure{T}                      # procedures.strict_equal2: ==/2, debug_eq_vv's (VMIA1)
    procedures_not_strict_equal2::Procedure{T}                  # procedures.not_strict_equal2: \==/2, debug_neq_vv's (VMIA1)
    const clauses_top_clause::Clause{T}                         # clauses.top_clause
    const clauses_top_cref::ClauseRef{T}                        # clauses.top_cref
    const atom_nil::T                                           # ATOM_nil, the `[]` term
    const atom_dot::T                                           # ATOM_dot, the `'[|]'` symbol
    const no_literals::Vector{T}                                # (a supervisor's literal table)
    const files_table::Dict{UInt64, SourceFile{T}}              # files.table: name → source file
    const files_array::module_blocks{SourceFile{T}}                    # files.array: index → source file
    files_no_hole_before::Int                                   # files.no_hole_before
    const stream_filenames::IdDict{IOSTREAM, T}                 # (pl-file.c's stream context)
    const stream_aliases::Dict{UInt64, IOSTREAM}                # streamAliases: user alias (sym_key) → stream
    const stream_alias_names::Dict{Int, Vector{T}}              # stream_context.alias_head: a stream's aliases, by IOSTREAM.context
    const stream_table::module_blocks{Union{Nothing, IOSTREAM}}        # streamContext: the streams Prolog knows; IOSTREAM.context indexes it, a closed stream's entry is `nothing`
    const stream_erased::Dict{Int, IOSTREAM}                    # closed streams a reference keeps (upstream: the blob's `IOSTREAM *`), by IOSTREAM.context
    const stream_context_flags::Dict{Int, Int}                  # stream_context.flags (IO_SEE, IO_TELL): a stream's flags, by IOSTREAM.context
    const atoms::atoms_t                                        # atoms: the atom table (L1b A)
    const atom_symbols::atom_symbols{T}                         # (each atom's symbol, L1b C6b)
    const functors::functors_t                                  # functors: the table (L1b B)
    const atom_dexpr::UInt64                                    # (`$expr`, a reserved atom: L1c)
    const functor_dot2::UInt64                                  # FUNCTOR_dot2: '[|]'/2's word
    const atom_nil_w::UInt64                                    # ATOM_nil's WORD (L1c-6)
    const prolog_flag::prolog_flag_table{T}                     # prolog_flag: the Prolog flags (R2 F1a)
    const clause_refs::module_blocks{Union{Nothing, Clause{T}}} # (pl-dbref.c: the clause a clause blob names, by its number in the payload; R2 D1)
    const clause_serials::IdDict{Clause{T}, Int}                # (a clause's number in `clause_refs`, read and written under its lock; R2 D1)
    bootsession::Bool                                           # bootsession: compiling the boot file (R2 LB2)
    const record_lists::Dict{word, RecordList{T}}               # recorded_db.record_lists: the key's word -> its record list (R2 D2)
    const record_lists_order::module_blocks{RecordList{T}}             # (the lists in the order they were made, the enumeration of recorded/3 and current_key/1; R2 D2)
    const record_names::KeyTable                                # (the keys of `record_lists` as `GD->recorded_db.record_lists` holds them, each with its place in `record_lists_order`; S13ORDER2)
    const record_refs::module_blocks{Union{Nothing, RecordRef{T}}}     # (pl-dbref.c: the record (`nothing`: released) a record blob names, by its number in the payload; R2 D2)
    halt_status::Int                                            # halt.status: code and flags of the halt in progress (HALT1)
    halt_thread::Int                                            # halt.thread: the initiating thread (HALT1)
    halt_cleaning::Int                                          # halt.cleaning: `CLN_*` (HALT1)
    halt_cancelled::Int                                         # halt.cancelled: times a halt was cancelled (HALT1)
    halt_exit::Bool                                             # (HALT1: the seam where upstream calls `exit(status)`: true, the real exit)
    const halt_exited::Vector{Int}                              # (HALT1: with the seam off, the statuses `exit` was called with)

    const event_hook::event_hooks{T}                            # event.hook: the event lists (R2 EV1)
    const closure_refs::module_blocks{Union{Nothing, closure{T}}}      # (pl-wrap.c: the closure (`nothing`: released) a closure blob names, by its number in the payload; TAB1-min)
    const tries::trie_table{trie{T}}                            # (pl-trie.c: the trie a trie blob names, by its number in the payload; TAB1 TR1)
    paths_CWDdir::String                                        # paths.CWDdir: the cached working directory, '/'-terminated ("" = none; paths.CWDlen is its byte length; R2 LB2b)
    procedures_print_message2::Procedure{T}                     # procedures.print_message2: print_message/2, printMessage's (R2 LB4 b2)
    procedures_reset3::Procedure{T}                             # procedures.reset3: reset/3 (R2 CONT1)
    procedures_dtbl_reset6::Procedure{T}                        # procedures.dtbl_reset6: '$tbl_reset'/6 (R2 CONT1)
    procedures_call_continuation1::Procedure{T}                 # procedures.call_continuation1: call_continuation/1 (R2 CONT1)
    procedures_dmeta_call1::Procedure{T}                        # procedures.dmeta_call1: '$meta_call'/1 (R2 CONT1)
    procedures_findall_loop4::Procedure{T}                      # procedures.findall_loop4: '$bags':findall_loop/4, looked up by findReset (R2 CONT1)
    procedures_trie_gen_compiled2::Procedure{T}                 # procedures.trie_gen_compiled2: system:trie_gen_compiled/2, set by initTries! (TR4)
    procedures_trie_gen_compiled3::Procedure{T}                 # procedures.trie_gen_compiled3: system:trie_gen_compiled/3, set by initTries! (TR4)
    const options::pl_options_t                                 # options: the command-line options, `$cmd_option_val/2`'s table (R2 LB7)
    const cmdline::pl_cmdline_t                                 # cmdline: the arguments and the -O/--no-packs switches (R2 LB7)
    defaults_home::Union{Nothing, String}                       # defaults.home: the home directory, `$cmd_option_val(home, _)` (R2 LB7; nothing = NULL)
    const ld_table::LDTable                                     # the local data a wrapped stream names by number (IOSTREAM.wrapped; src/os/pl-stream.jl, R2 TOP1b E; owner TH1)
    tabling_answer_delay_infos::name_table{Int, delay_info}     # (pl-tabling.c static `answer_delay_infos`: trie node id -> delay_info; TAB1 TB0)
    tabling_start_node_ids::Int                                 # (pl-tabling.c static `start_node_ids`: the last start-node id handed out, 0: none; TAB1 TB1)
    const undo_refs::module_blocks{Union{Nothing, record{T}}}          # (pl-undo.c: the record an undo blob names, by its number in the payload; TX1e); `nothing`: the blob was released
    const janus_records::Dict{Int, record{T}}                   # (janus.c py_record: the records Python `Term` objects hold, by number)
    procedures_drun_undo1::Procedure{T}                         # procedures.drun_undo1: '$syspreds':'$run_undo'/1, run_undo_hooks's (TX1e; set at its first call, as _PL_predicate does)
    const format_predicates::module_blocks{Tuple{Int, Procedure{T}}} # format.predicates (GD->format.predicates): directive character -> procedure, in insertion order (pl-fmt.c format_predicate/2; DIVERGES: upstream's hash table has no order)
    signals_handlers::Vector{sig_handler{T}}                    # signals.handlers: how Prolog receives signals, by `SIGNAL_INDEX` (Q10; initSignals! in src/pl-setup.jl)
    const locale::locale_state{T}                               # locale: the locale table and the default locale (pl-locale.c; CT1 LOCALE)
    procedures_exception_hook5::Procedure{T}                    # procedures.exception_hook5: prolog:prolog_exception_hook/5, exception_hook's
    procedures_tune_gc3::Procedure{T}                           # procedures.tune_gc3: prolog:tune_gc/3, call_tune_gc_hook's (pl-global.h:364 at 18168e62; ALLOC-FIX f)
    @atomic statistics_errors::Int                                      # statistics.errors: printed error messages ('$inc_message_count'/1)
    @atomic statistics_warnings::Int                                    # statistics.warnings: printed warning messages
    clauses_cgc_count::Int                                      # clauses.cgc_count: the clause GC runs `garbage_collect_clauses/0` made (MISC3; `statistics(cgc, N)`)
    clauses_cgc_reclaimed::Int                                  # clauses.cgc_reclaimed: the clauses those runs removed (`statistics(cgc_gained, N)`)
    clauses_cgc_time::Float64                                   # clauses.cgc_time: the CPU seconds they took (`statistics(cgc_time, T)`)
    const os_tmp_files::Dict{String, Int}                             # os.tmp_files: the temporary files handed out, by name: the `tmp_kind` (pl-os.c temporary_entry; W12-TMPFILES)
    @atomic os_temp_counter::Int                                # (pl-os.c static `temp_counter`: the last number in a temporary name, `ATOMIC_INC`; W12-TMPFILES)
    const os_dir_table::Vector{Vector{canonical_dir}}           # os.dir_table: the canonical directory cache of pl-os.c, `entries` (empty = size 0; `OS_DIR_TABLE_SIZE` buckets once the first entry is made; LEFTROWS7)
    const fastheap_refs::module_blocks{fastheap_term{T}}               # (the fast heap terms `$fast_record/2` hands out, by number: its pointer; pl-copyterm.c; FAST-RECORD)
    const flags_table::Dict{word, flag{T}}                      # flags.table: the key's word -> its `flag` (pl-flag.c get_flag/2, set_flag/2; FL1)
    const flags_order::module_blocks{word}                             # (the keys of `flags_table` in the order their flags were made; S13AZ)
    const flags_names::KeyTable                                 # (the keys of `flags_table` as `GD->flags.table` holds them: the enumeration of current_flag/1; S13ORDER2)
    thread_enabled::Bool                                        # thread.enabled: PL_LOCK takes a mutex only while true (pl-global.h; pl-thread.c enableThreads; TH1-B)
    statistics_threads_created::Int                             # statistics.threads_created: starts at 1, the main thread (pl-thread.c:952; TH1-B)
    statistics_threads_finished::Int                            # statistics.threads_finished: starts at 0 (pl-thread.c:953; TH1-B)
    statistics_thread_cputime::Float64                          # statistics.thread_cputime: total CPU time of the threads that ended (pl-global.h:165; S13THRC)
    statistics_user_cputime::Float64                            # statistics.user_cputime: the process's CPU time `statistics(process_cputime, T)` last read
    @atomic statistics_indexes_created::Int                     # statistics.indexes.created: clause indexes realised (pl-index.c)
    @atomic statistics_indexes_destroyed::Int                   # statistics.indexes.destroyed: realised indexes released (pl-index.c)
    const procps_entries::Vector{procps_entry}                  # (pl-thread.c static `procps_entries`: the /proc CPU-time cache)
    sem_synctime::Int                                           # (pl-thread.c static `sem_synctime`: the posts `Sync*CPU` made)
    will_exec::Bool                                             # (pl-thread.c static `will_exec`: the process will exec soon; O_ATFORK)
    const mutexes::Vector{counting_mutex}                       # _PL_mutexes[]: the L_* lock table, indexed by id + 1 (pl-thread.c:302; DIVERGES, TH1-B: one table per database)
    const thread::thread_state{T}                               # thread: the thread table: the records by id, the id counters, the alias table (pl-global.h; THR-T2)
    const comp_breakpoints::Vector{break_point{T}}              # comp.breakpoints: the break-points `$break_at/3` set, in the order set (pl-global.h; COMP4; DIVERGES: a vector, not a hash table)
    zip_serial::Int                                             # ORIGINAL: the last number a zipper blob got in `unify_zipper(ld, t, z)` (0: none); upstream's payload is the zipper's address, unique in the database's blobs
    const zippers::module_blocks{Union{Nothing, AbstractZipper}}       # ORIGINAL: the zippers (`nothing`: released) by number (`zip_serial` of each), the payload of a `<zipper>` blob: `get_zipper` finds a zipper by it (pl-zip.c `get_zipper`, ZIP1)
    const memory_files::module_blocks{Union{Nothing, AbstractSfilter}} # ORIGINAL (S13CMEMF): the memory files by number (`nothing`: released), the payload of a `<memory_file>` blob (packages/clib/memfile.c `malloc`s them)
    const archives::module_blocks{Union{Nothing, AbstractSfilter}} # ORIGINAL (S13ARCH): the archives by number (`nothing`: released), the payload of an `<archive>` blob (packages/archive/archive4pl.c)
    const yaml_emitters::IdDict{Vector{UInt8}, emitter_ref} # ORIGINAL (S13YAML2): the `emitter_ref` of each live emitter, by the bytes that hold its `yaml_emitter_t` (packages/yaml/yaml4pl.c)
    const yaml_emitters_lock::ReentrantLock                     # ORIGINAL (S13YAML2): held to read or change `yaml_emitters`; a leaf lock
    const pcre_regexes::module_blocks{Union{Nothing, re_data}}  # ORIGINAL (S13PCRE): the compiled patterns by number, the payload of a `regex` blob (packages/pcre)
    const crypto_hash_contexts::Vector{Union{Nothing, AbstractSfilter}} # ORIGINAL (S13SSL2): the hash contexts by number, the payload of a `<crypto_hash_context>` blob (packages/ssl/crypto4pl.c `malloc`s them)
    const atom_maps::Vector{Union{Nothing, AbstractSfilter}}    # ORIGINAL (S13RDF11): the atom maps by number, the N of `'$literal_map'(N)` (packages/semweb/atom_map.jl)
    const crypto_curves::Vector{Union{Nothing, AbstractSfilter}} # ORIGINAL (S13SSL5): the elliptic curves by number, the payload of a `<crypto_curve>` blob (packages/ssl/crypto4pl.c `malloc`s them)
    const ssl_contexts::Vector{AbstractSfilter}                 # ORIGINAL (S13SSL6): the root set of the live SSL configurations, one entry for each holder (packages/ssl/ssl4pl.c `malloc`s them)
    ssl_ctx_idx::Cint                                           # (ssl4pl.c static `ctx_idx`): the ex-data index of a configuration in its `SSL_CTX`; -1 until installed (S13SSL6)
    ssl_orig_idx::Cint                                          # (ssl4pl.c static `ssl_orig_idx`): the ex-data index of the first configuration in an `SSL`; -1 until installed
    ssl_system_root_store::Ptr{Cvoid}                           # (ssl4pl.c statics `system_root_store`, `_fetched`): the STACK_OF(X509), C_NULL until fetched (S13SSL7)
    const ssl_root_store_lock::ReentrantLock                    # (ssl4pl.c static `root_store_lock`) (S13SSL7)
    const rdf_dbs::Vector{AbstractSfilter}                      # ORIGINAL (S13RDF17): the RDF database, none or one (rdf_db.c static `RDF_DB`; packages/semweb/rdf_db_gc.jl)
    const turtle_parsers::module_blocks{Union{Nothing, AbstractSfilter}} # ORIGINAL (S13TTL3): the Turtle parsers by number, the payload of a `<turtle_parser>` blob (packages/semweb/turtle.c `malloc`s them)
    const bdb::bdb_state                                        # ORIGINAL (S13BDB): the statics of packages/bdb/bdb4pl.c
    const jpl::jpl_statics                                      # ORIGINAL (S13JPL1): the statics of packages/jpl/src/main/c/jpl.c
    const tex::tex_statics                                      # ORIGINAL (S13TEX1): the statics of packages/ltx2htm/tex.c
    const el_clist::shared_list                                 # (libedit4pl.c static `el_clist`: the el_context records, newest first; S13EDIT1)
    const pdt_consoles::shared_list                             # (pdt_console.c static `consoles`: the pdt_console records, newest first; S13PDT)
    const odbc_states::Vector{AbstractSfilter}                  # ORIGINAL (S13ODBC6): the statics of packages/odbc/odbc.c, none or one `odbc_state`
    const cpp_states::Vector{AbstractSfilter}                   # ORIGINAL (S13CPPX3): the statics of the C++ plugins and their blobs' objects (packages/cpp/SWI-cpp2.jl cpp_state)
    resources_DB::Union{Nothing, AbstractZipper}                # resources.DB: the program resource database, a zipper (pl-global.h:111; nothing = NULL; S13AS)
    resources_handle::Union{Nothing, T}                         # resources.handle: the symbol for DB, `$rc_handle/1` (pl-global.h:112; nothing = 0; S13AS)
    tabling_waiting::Vector{Union{Nothing, trie{T}}}            # tabling.waiting: thread id -> the shared table it waits for (index = tid; empty: upstream's NULL; DIVERGES, TABWAIT1)
    const tabling_cvar::Threads.Condition                       # tabling.cvar with tabling.mutex: its lock is the shared-table mutex (DIVERGES, TABWAIT1)
    const tabling_mutex::counting_mutex                         # tabling.mutex: the name and the counters of the lock in `tabling_cvar` (src/pl-tabling.jl LOCK_SHARED_TABLE)
    tabling_variant_table::Int                                  # tabling.variant_table: the shared variant table, its number in `tries` (0: NULL; S13EH)
    @atomic tabling_node_pool::Union{Nothing, alloc_pool}       # tabling.node_pool: node allocation pool of the shared tries (nothing: NULL; S13EH)
    tabling_start_nodes::Union{Nothing, Vector{Int}}            # tabling.start_nodes: start node cache of the shared tables, by `start_id` (nothing: NULL; S13EH)
    const tabling_idg_registry::idg_registry{idg_node{T}}       # tabling.idg_registry: IDG nodes of the shared tables; used under the shared-table mutex (S13EP)
    const char_conversion_table::Vector{Int}                    # pl-read.c `char_table[257]`: char_conversion/2's table, index -1 (EOF) .. 255 at slot c + 2 (READ2; a field of the database where upstream has a C static)
    initialised::Bool                                           # initialised: the system is initialised (pl-global.h; INIT2; false from setupProlog, true once PL_initialise_tail! reaches pl-init.c:1668)
    gmp_initialised::Bool                                       # gmp.initialised: `initGMP` ran (pl-global.h; GMPLIC1: the once-flag of its `PL_license`)
    const dl::dl_state{T}                                       # (pl-load.c's static `dl_plid`, `dl_head`/`dl_tail` and `blocked_unload_shared_objects`' `vg`: the shared objects open; LOADGAP1)
    const foreign_initialise_hooks::Vector{Function}            # foreign.initialise_head: the PL_initialise_hook() functions, oldest first (FLIGAP1; DIVERGES: a vector, not a linked list)
    foreign_dispatch_events::Ptr{Cvoid}                         # foreign.dispatch_events: the PL_dispatch_hook() function, `int (*)(IOSTREAM *)`, C_NULL for NULL (FLIGAP2)
    clauses_erased_size_last::Int                               # clauses.erased_size_last: the erased clauses' size after the last CGC (pl-global.h; S99-CGC: considerClauseGC)
    clauses_erased_size::Int                                    # clauses.erased_size: the bytes of the erased clauses still listed (pl-global.h; S13GCT8)
    clauses_erased::Int                                         # clauses.erased: the erased clauses still listed (pl-global.h)
    const clauses_lingering::Vector{ClauseRef{T}}               # clauses.lingering: unlinked clause references `gcClauseRefs` frees (pl-global.h; S13HOLD; DIVERGES: a vector, used under `clauses_lingering_lock`)
    const clauses_lingering_lock::ReentrantLock                 # (upstream compares and swaps `clauses.lingering`; S13HOLD4)
    clauses_dirty::Int                                          # clauses.dirty: the clauses of the predicates registered dirty (pl-global.h; S13GCT8)
    statistics_codes::Int                                       # statistics.codes: the VM code words of the clauses (pl-global.h; S13GCT8)
    statistics_clauses::Int                                     # statistics.clauses: the clauses compiled less the clauses freed (pl-global.h)
    vsysError_active::Int                                       # (pl-init.c vsysError's `static int active`: the errors being reported, 0 at start; INIT2)
    vfatalError_active::Int                                     # (pl-init.c vfatalError's `static int active`; INIT2)
    printCrashContext_running::Bool                             # (pl-init.c printCrashContext's `static bool running`; INIT2)
    const os_on_halt_list::Vector{OnHalt}                       # os.on_halt_list: the functions `PL_on_halt` registered, the most recent first (INIT3)
    const os_exit_hooks::Vector{OnHalt}                         # os.exit_hooks: the functions `PL_exit_hook` registered, run after the clean-up (INIT3)
    const foreign_pre_registered_licenses::Vector{ForeignLicense} # pl-fli.c `pre_registered`: the licenses registered before `initialised`, the latest first (INIT7)
    os_myhome::Union{Nothing, String}                           # os.myhome: the expansion of `~`, nothing for NULL (pl-global.h; S13DIVFLAG3)
    os_fred::Union{Nothing, Tuple{String, String}}              # os.fred, os.fredshome: the last expanded `~user` and its home (pl-global.h)
    debug_level::Int                                            # debug_level: the level `$debuglevel/2` and a `DBG_LEVEL` topic set (pl-global.h; S13DL)
    const debug_topics::BitSet                                  # debug_topics: the codes of the topics switched on (pl-global.h; S13DL; NULL: empty)
    debug_last_code::UInt32                                     # (pl-debug.c prolog_debug_topic_name's `static unsigned last_code`)
    debug_last_name::Union{Nothing, String}                     # (pl-debug.c prolog_debug_topic_name's `static const char *last_name`)
    http_debuglevel::Int                                        # (packages/http/http_stream.c `static int debuglevel`; S13H1)
    http_cgi_current_id::Int                                    # (packages/http/cgi_stream.c `static int64_t current_id`; S13H3)
    http_cgi_bytes_sent::Int                                    # (cgi_stream.c `static int64_t bytes_sent`; S13H3)
    const http_cgi_mutex::ReentrantLock                         # (cgi_stream.c `static pthread_mutex_t mutex`; S13H3)
    const terminal::terminal_state{T}                           # the termcap state
    const tries_stripes::trie_stripes                            # tries.stripes: the write locks of the concurrent tries and the IDG sets (pl-global.h:203; IDG1)
    const clause_index::clause_index_conf                       # clause_index: the ci_* parameters (pl-global.h:420-425)
    const os_tty::TtyGlobals                                    # (pl-file.c `ttytab`, `ttymodified`, `ttyfileno`; pl-os.c SetTtyState's `MTOK_warned`; S13EI)
    os_gui_app::Int                                             # os.gui_app: the application is a gui app (Win32; pl-global.h:327)
    procedures_heartbeat0::Procedure{T}                         # procedures.heartbeat0: prolog:heartbeat/0 (S13EI)
    const profile::gd_profile                                   # profile: the thread being profiled (pl-global.h; S13PROF1)
    const time_schedule::clib_schedule{T}                        # (time.c static `the_schedule` and its lock: library(time); S13CTIME)
    const order_tables::Vector{Union{Nothing, ordtable{T}}}     # (order.c static `tables[MAXTABLES]`: library(table); S13TAB)
    const table_handles::table_statics{T}                       # (table.c: the table and query addresses; library(table); S13TAB2)
    const trie_chunks::trie_chunk_list                          # trie_chunks: the node chunks of all tries, for the atom-GC (S13AGM2)
    paths_executable::Union{Nothing, String}                    # paths.executable: the file of the running program, set by initPaths (nothing = NULL; S13RULE1I)
    const op_names::op_name_set                                 # (pl-op.c static `op_names`: the names that are or were an operator; S13OPCHK)
    const date::gd_date                                         # date.tz_initialized, and pl-tai.c's zone name cache
end
# DIVERGES: `atoms` is upstream's `GD->atoms` as a struct of its own (src/pl-atom.jl), one table per
# database, built first as upstream's `initAtoms` runs first; `functors` likewise `GD->functors` with
# pl-funct.c's `functorDefTable` (src/pl-funct.jl), built after it. `atom_symbols` has no upstream
# field: each atom's interface symbol, which upstream's atom record holds as its name
# (src/pl-atom.jl `atom_symbols`, L1b C6b), shared by every engine made for the database.
# Since R2 F1a: `prolog_flag`, `GD->prolog_flag` (the table of src/pl-incl.jl, filled by `initPrologFlags!`).
# `subclause_names` has no upstream field — upstream's compiler reads its `ATOM_*` and
# `FUNCTOR_*` constants (src/pl-funct.jl); like the control functors, the kernel registers them once
# per database. The module table (`tables.modules`, a `module_table`: src/pl-incl.jl) holds the
# `system` and `user` modules, created with the database as upstream's initModules creates them at
# start-up (pl-modul.c), `user`'s super module `system`, which the built-ins are registered in
# (`initBuildIns!`, src/pl-ext.jl): a call from `user` reaches a built-in through `autoImport`
# (src/pl-proc.jl), as decided since Q-A. The shared
# supervisors are the database's (`PL_code_data`, src/pl-incl.jl). `$c_call_prolog/0`, the top
# frame's predicate, is created as `setBuiltinPredicateProperties` creates it (no clauses, flags 0,
# `SUPERVISOR(virgin)`), in the `system` module's table. `initVM` builds the top clause, and then
# the built-ins are registered — upstream registers them first (setup:158, then 160); neither reads
# the other. `procedures_equals2`, `procedures_dcall1` (since V9e-2), `procedures_dgarbage_collect1` (S13DIVGC), `procedures_catch3` (since V9f), `procedures_dwakeup1` (since AV3), `procedures_arg3` (since ARGINL) and `procedures_is2`, `procedures_strict_equal2`, `procedures_not_strict_equal2` (since VMIA1) are set where upstream sets them, by `setBuiltinPredicateProperties!`
# at the end of `initBuildIns!`, once `=/2` is registered (until then it holds `$c_call_prolog/0`,
# which nothing reads it as). `atom_nil` and
# `atom_dot` are the terms the VM writes for `[]` and a list cell's head, built once — upstream's are
# constants; `no_literals` is the literal table a supervisor's code has (none). Since R1f the source
# files (`files.table`, keyed by the name's `sym_key`; `files.array`, a vector — no hole is ever
# made, as no source file is destroyed: no unload), created with the database where upstream makes
# the table at the first lookup; and `stream_filenames`, the file name of an open stream, which
# upstream keeps in the stream's context (pl-file.c `streamContext`, the stream table) — the
# loader registers the stream it opens. Since R2's S1 the stream table has landed: `stream_table`
# (`streamContext`: the streams Prolog knows, `IOSTREAM.context` their index), `stream_aliases`
# (`streamAliases`: the user aliases) and `stream_alias_names` (each stream's `alias_head`).
# FILE6 adds `stream_context_flags` (`stream_context.flags`: `IO_SEE`, `IO_TELL`, pl-file.c's see/1 and tell/1).
# Since R2's D1: `clause_refs` and `clause_serials`, the clauses a clause blob names (pl-dbref.c: upstream's blob
# holds the `Clause` pointer, here its number in `clause_refs`, `clause_serials` its inverse); the clause blob type is
# registered where pl-setup.c:146 calls `initDBRef`. Since R2's LB2: `bootsession`, `GD->bootsession` (pl-global.h), false
# unless a boot compilation sets it (`lookupSourceFile` marks a file `system`, `from_state` and `resource` while it is on).
# Since R2's D2: `record_lists` (`GD->recorded_db.record_lists`, a hash table by the key's word, initRecords in pl-rec.c),
# `record_lists_order` (its entries in creation order: upstream enumerates the table, we cannot, see src/pl-rec.jl) and
# `record_refs` (the records a `record` blob names, as `clause_refs`). The constructor that fills them is
# src/pl-setup.jl's `setupProlog`.
# Since COMP4: `comp_breakpoints`, `GD->comp.breakpoints` (pl-global.h), appended LAST: the break table of src/pl-comp.jl (`setBreak`,
# `clearBreak`, `'$current_break'/2`); empty until the first `'$break_at'/3`.
# Since TAB1-min: `closure_refs` (the closures a `closure` blob names, as `clause_refs`; pl-wrap.c keeps the `struct closure`
# in the blob's payload, src/pl-wrap.jl).
# Since TAB1 TR1: `tries` (the tries a `trie` blob names, as `closure_refs`; pl-trie.c `trie_symbol` makes the blob with the
# `struct trie` as its data, here the trie's number in `tries` is the 8-byte payload, src/pl-trie.jl).
# Since IDG1: `tries_stripes`, `GD->tries.stripes` (pl-global.h:203, the 256 write locks the IDG sets take in `lock_set`, src/pl-idgset.jl), appended LAST.
# Since CT1 LOCALE: `locale`, `GD->locale` (pl-global.h:482-484: the locale table and the default locale;
# `LD->locale.current` is `ld.locale_current`), appended LAST; filled by `initLocale!` (src/os/pl-locale.jl).
# Since R2's LB2b: `paths_CWDdir`, `GD->paths.CWDdir` (pl-global.h), the working directory `PL_cwd` caches and `ChDir` sets (src/os/pl-os.jl).
# Since R2's LB7: `options` and `cmdline`, `GD->options` and `GD->cmdline` (pl-global.h, the records above), and `defaults_home`,
# `GD->defaults.home` (`systemDefaults.home`, pl-init.c); the other members of `GD->defaults` are build constants (pl-init.c `initDefaults`).
# Since Q10: `signals_handlers` (`GD->signals.handlers`, the handler records `$on_signal/4` reads and writes), filled by `setupProlog` (src/pl-setup.jl).
# Since LEFTROWS7: `os_dir_table` (`GD->os.dir_table`, the cache `canonicaliseDir` fills and `canonicalisePath` reads, src/os/pl-os.jl); a booted
# template's entries are copied with it (every use verifies the entry against the file system, pl-os.c `verify_entry`).
# Since W12-TMPFILES: `os_tmp_files` (`GD->os.tmp_files`, the names `TemporaryFile` handed out; `DeleteTemporaryFile`, `RemoveTemporaryFiles`,
# src/os/pl-os.jl; its callers tmp_file/2, `$tmp_file_stream`/4) and `os_temp_counter`, pl-os.c's `static int temp_counter`
# (one per database here: the kernel keeps no module-level mutable state).
# Since INIT7: `foreign_pre_registered_licenses` (pl-fli.c's `static struct license *pre_registered`), appended LAST.
# Since INIT3: `os_on_halt_list` and `os_exit_hooks`, `GD->os.on_halt_list` and `GD->os.exit_hooks` (pl-global.h:331-332), appended LAST. `GD->os.halting`, which
# `register_halt` tests, is written nowhere in the pin (pl-init.c:1868 is its only mention), so it is always false and has no field.
# Since S13DQ: `terminal`, `GD->terminal` (pl-global.h), appended LAST: empty until the
# first `tty_get_capability/3` or `tty_goto/2` (src/pl-term.jl).

# PORT: pl-incl.h cleanup_status as CLN_NORMAL
# DIVERGES: the enum's values as `Int` constants (`halt_cleaning` is an `Int`), pl-incl.h:1054-1060.
"`GD->halt.cleaning`: normal mode (pl-incl.h)."
const CLN_NORMAL = 0
"`GD->halt.cleaning`: the Prolog hooks (`at_halt/1`) run (pl-incl.h)."
const CLN_PROLOG = 1
"`GD->halt.cleaning`: the foreign hooks run (pl-incl.h)."
const CLN_FOREIGN = 2
"`GD->halt.cleaning`: cleaning the I/O (pl-incl.h)."
const CLN_IO = 3
"`GD->halt.cleaning`: unloading the shared objects (pl-incl.h)."
const CLN_SHARED = 4
"`GD->halt.cleaning`: the remaining data (pl-incl.h)."
const CLN_DATA = 5
"`GD->halt.cleaning`: the final cleanup handlers (pl-incl.h)."
const CLN_ATEXIT = 6

# ORIGINAL (HALT1): upstream calls `exit(status)` in `PL_halt` and in `PL_abort_process`; a library cannot
# end its host's process unasked, so the global data holds the call as a seam, `halt_exit`: true (the default),
# `_halt_exit!` ends the process with `status`; false, it records `status` in `halt_exited` and returns, and
# `PL_halt` then returns false where upstream never returns. A caller that embeds the kernel (a test) sets
# `gd.halt_exit = false`. (A Boolean and a vector, not a function field: no abstractly typed field.)
# DIVERGES (S13HALTW): the exit after a clean-up (`haltProlog` leaves `halt_cleaning` at `CLN_ATEXIT`) first waits, at most
# `EXIT_TASK_WAIT` seconds, for the thread tasks still at work (`_await_thread_tasks`, src/pl-thread.jl, which has the reason). A
# program without threads never enters the wait. The other callers end the process at once, as their C does: before the threads exist, or
# where the state cannot be trusted.
"The process exit `PL_halt` ends with (upstream's `exit(status)`): ends the Julia process with `status`, or records it (`gd.halt_exit` false)."
function _halt_exit!(gd::PL_global_data, status::Int)::Nothing
    if gd.halt_exit
        ts = gd.thread
        if gd.halt_cleaning == CLN_ATEXIT && (ts.highest_id > 1 || ts.gc_starting)
            _await_thread_tasks(gd, EXIT_TASK_WAIT)
        end
        _exit_forget_threads!(gd)                       # S13HALT2: waited for, or an end that must not wait
        exit(status)
    end
    push!(gd.halt_exited, status)
    return nothing
end

# ORIGINAL (R2 LB4 b2-1; loader_boot.md LD4, audit LQ2 (a)): a new database is a COPY of the database booted once per
# process and term type (`PL_global_data_from_template`, src/gd_template.jl; the build is `boot_global_data`), where
# upstream loads its saved state into the one `GD` of the process (pl-init.c:1648-1660, `loadWicFromStream`).
# ORIGINAL: upstream compares with the words `ATOM_nil` and `FUNCTOR_dot2`; code that holds an interface term asks the database which symbols
# those are: with `--traditional` they are the text atom `'[]'` and `'.'`/2. In the default mode the term type answers (`is_nil`, `is_pair`).
# The mode is read from the constant `atom_nil`, not from `gd.options.traditional`: that option is set only AFTER the boot files are compiled
# (`boot_global_data`, `_traditional_syntax!`), and the compiler asks these two during that boot.
"Whether the term `t` is the empty list of the database `gd` (`ATOM_nil`)."
@inline function _is_nil(gd::PL_global_data{T}, t::T)::Bool where {T}
    is_reserved_symbol(gd.atom_nil) && return is_nil(t)
    return kind(t) === SYM && sym_key(t) == sym_key(gd.atom_nil)
end

# ORIGINAL: as `_is_nil`. A user's text atom `'[|]'` (`mk_text_blob`) is another atom than ATOM_dot, so a compound it heads has another
# functor than FUNCTOR_dot2; `is_pair` reads the head's name, which the two share, so the head is asked here.
"Whether the term `t` is a list cell of the database `gd` (`FUNCTOR_dot2`)."
@inline function _is_pair(gd::PL_global_data{T}, t::T)::Bool where {T}
    is_reserved_symbol(gd.atom_nil) && return is_pair(t) && !is_text_blob(child(t, 1))
    (kind(t) === EXPR && nchildren(t) == 3) || return false
    h = child(t, 1)
    return kind(h) === SYM && sym_key(h) == sym_key(gd.atom_dot)
end

"A new database of term type `T`: the booted template's copy (boot/init.pl and the files of boot/load.pl loaded)."
PL_global_data{T}() where {T} = PL_global_data_from_template(T)

# (swipl-devel cbf4e189 pl-incl.h:2969-2970)
# PORT: pl-incl.h ACCESS_LEVEL_USER
"The `access_level` value of the default user view (pl-incl.h)."
const ACCESS_LEVEL_USER = 0
# PORT: pl-incl.h ACCESS_LEVEL_SYSTEM
"The `access_level` value of low-level access (pl-incl.h)."
const ACCESS_LEVEL_SYSTEM = 1

# PORT: pl-incl.h MODULE_user
"The user module of the database whose global data is `gd` (pl-incl.h `MODULE_user`)."
MODULE_user(gd::PL_global_data{T}) where {T} = gd.modules_user

# PORT: pl-incl.h MODULE_system
"The system module of the database whose global data is `gd`, where built-ins live (pl-incl.h `MODULE_system`)."
MODULE_system(gd::PL_global_data{T}) where {T} = gd.modules_system

# ── the kernel's variable keys ───────────────────────────────────────────────────────────────────
# DIVERGES: SWI's fresh variables are new cells on the global stack, unique by address. Interface
# variables are keys, so the kernel takes its own from the top half of the key space (callers own
# the bottom half — see `var_key`), from ONE PROCESS-WIDE counter: an answer retained from one
# `PL_local_data` and passed into another can carry a kernel key, which a per-instance counter
# would issue again (user, 2026-10-03). Module-level state, allowlisted in tools/lint_globals.jl:
# a monotonic source of fresh ids cannot carry behaviour from one caller to another.
# the next free kernel variable key (see `fresh_var_keys!`) — a comment, not a docstring: a docstring
# on a constant keeps a second binding to the value, which the global-state lint rightly flags
const _KERNEL_VAR_COUNTER = Threads.Atomic{UInt64}(KERNEL_VAR_BASE)

"""
    fresh_var_keys!(n) -> UInt64

Reserve `n` kernel variable keys, never issued before in this process: they are
`first, first + 1, …, first + n - 1`. Thread-safe.
"""
function fresh_var_keys!(n::Int)::UInt64
    first = Threads.atomic_add!(_KERNEL_VAR_COUNTER, UInt64(n))
    @assert first >= KERNEL_VAR_BASE && first + UInt64(n) > first "kernel variable keys exhausted"
    return first
end

# PORT: pl-variant.c node as vt_node
# (the `_cells` entries of src/pl-variant.jl use it and `vt_pairs`, as fields of the local data)
# DIVERGES: `bp` a LOCATION (src/pl-prims.jl `_deref_loc`: a global position, `-i` for slot `i`).
"A numbered variable or compound of one `=@=` walk on cells (pl-variant.c `node`)."
struct vt_node
    bp::Int                         # the location of the cell it numbers
    orig::word                      # the cell's word (upstream: saved, as the cell is overwritten)
    a::Int                          # variant at left (`node_variant`)
    b::Int                          # link to an isomorphic node (`node_isom`)
end

# PORT: pl-file.c input_context
# DIVERGES: a struct on a vector (`PL_local_data.input_context_stack`, the last pushed at the end), where
# upstream links each to its `previous`; the file is its atom, `nothing` for NULL_ATOM (R2 LB3).
"A saved input context (pl-file.c `struct input_context`): the input stream and the source location before a `see`."
struct input_context{T}
    stream::Union{Nothing, IOSTREAM}        # pushed input stream
    type::T                                 # Type of input
    term_file::Union{Nothing, T}            # old term_file
    term_line::Int                          # old term_line
end

# PORT: pl-variant.c argPairs as vt_pairs
# DIVERGES: on LOCATIONS: `left`/`right` the next argument pair's, 0 for the sentinel `isomorphic`
# pushes (upstream's NULL); the work pushed aside on `stack` as `(left, right, arg, arity)`. Reused by
# the local data: one allocation-free walk after the first.
"The agenda of argument pairs of one `=@=` walk on cells (pl-variant.c `argPairs`)."
mutable struct vt_pairs
    left::Int                       # current work: the left argument's location
    right::Int                      # … the right one's
    arg::Int                        # the next argument (0-based)
    arity::Int                      # the number of arguments
    stack::Vector{NTuple{4, Int}}
end

# PORT: pl-global.h statistics as ld_statistics
# DIVERGES: only `PL_local_data.statistics` (the per-thread counters); `GD->statistics` has no struct here:
# its `user_cputime` (the process's CPU time statistics/2 last read) is `PL_global_data`'s `statistics_user_cputime`, and its counts
# of atoms, functors, predicates, clauses, modules and codes are read from the tables (src/pl-prims.jl
# `swi_statistics`). `GD->statistics.errors|warnings`, which statistics/2 reads, are `PL_global_data`'s
# `statistics_errors` and `statistics_warnings`. The field types are upstream's, `int` as `Int` and `uint64_t`
# as `Int64`. `start_time` is the creation of the local data (`WallTime()`, src/os/pl-os.jl).
"The counters of `statistics/2` that belong to one thread (pl-global.h `LD->statistics`, Y1)."
mutable struct ld_statistics
    inferences::Int64                                           # inferences in this thread
    last_cputime::Int64                                         # milliseconds last CPU time
    last_systime::Int64                                         # milliseconds last SYSTEM time
    last_real_time::Int64                                       # Last Real Time (seconds since Epoch)
    start_time::Float64                                         # When Thread was started
    last_walltime::Float64                                      # Last Wall time (m-secs since start)
    user_cputime::Float64                                       # User saved CPU time
    system_cputime::Float64                                     # Kernel saved CPU time
    errors::Int                                                 # Printed error messages
    warnings::Int                                               # Printed warning messages
end
ld_statistics() = ld_statistics(0, 0, 0, 0, WallTime(), 0.0, 0.0, 0.0, 0, 0)

# ---- the records of one stack collection (G1-GC; moved here from pl-gcmark.jl, pl-gcwalk.jl, pl-gctrail.jl and
#      pl-gcsweep.jl by ALLOC-FIX d, audit D-0971 (4), so `ld_gc` can hold one of each) ----
"""
    gc_mark_counts()

The counters of one mark phase (upstream's `LD->gc.*` / `total_marked` / `needs_relocation`
statistics): `total_marked` (cells marked on the global stack; a local start cell nets 0),
`needs_relocation` (references to relocate; consumed by G1-5), `local_marked` (marked local cells),
`trailcells_deleted` (trail entries zeroed by early reset), `vword_referrers` (kernel-only: the part of
`needs_relocation` that names a value-table entry, which no relocation chain holds).
"""
mutable struct gc_mark_counts
    total_marked::Int
    needs_relocation::Int
    local_marked::Int
    trailcells_deleted::Int
    vword_referrers::Int
    gc_mark_counts() = new(0, 0, 0, 0, 0)
end

# PORT: pl-gc.c vm_state
# DIVERGES: the registers are POSITIONS (a slot position, a frame base; 0 = NULL), not pointers; an ARGP
# in write mode on the global stack is stored as 0 (marking never reads it at `adepth > 0`). G1-2 builds
# this at the safe point (get_vmi_state); `frame`/`choice` are indexes into ld.frames/ld.choices (0 = none).
"""
    vm_state()

The state of the VM at the safe point (pin `vm_state`): the frame and choicepoint being run, the program
counter (`pc`, an index into the frame's clause codes), the start of the VMI (`pc_start_vmi`), `argp` and
`argp0` (positions), `adepth`, `lSave`/`lNext` (positions), the `new_args` count, the number of UWRITE
argument-stack entries (`uwrite_count`), `save_argp`, `in_body` and `global_argp` (a term is being written on the global stack).
"""
mutable struct vm_state
    frame::Int
    choice::Int
    pc::Int
    pc_start_vmi::Int
    argp::Int
    argp0::Int
    adepth::Int
    lSave::Int
    lNext::Int
    new_args::Int
    uwrite_count::Int
    save_argp::Bool
    in_body::Bool
    global_argp::Bool                               # Writing a term on the global stack
    vm_state() = new(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, false, false, false)
end

# PORT: pl-gc.c mark_state
# DIVERGES: `flictx` is the index of the innermost foreign frame to mark, `reset_entry` the trail index
# early reset has reached (upstream: pointers into the foreign-frame and trail chains).
mutable struct mark_state
    vm::vm_state
    flictx::Int
    reset_entry::Int
    mark_state(vm::vm_state) = new(vm, 0, 0)
end

# PORT: pl-gc.c walk_state as gc_walk_state
# DIVERGES: `GCM_ACTIVE`/`GCM_CHOICE` and the bit vectors `active`/`clear` belong to the ACTIVE walk of
# pl-gc.jl (`walk_state`), so there are no bit vectors here and `clear_choice_mark`/`mark_choice_mark`
# (which act under `GCM_CHOICE` only) are no-ops of this walk; `c0` (debug output) is not carried.
# `frame` is an index, `base` its position, `envtop` and `ARGP` are POSITIONS of the local stack, `arity`
# is `frame->predicate->functor->arity` (for `I_CALLCLEANUP` and the others).
"The state of one `walk_and_mark_gc` (pl-gc.c `walk_state`, the stack collector's fields)."
mutable struct gc_walk_state
    frame::Int                  # LocalFrame frame: processing node (index)
    base::Int                   # the frame's position
    arity::Int                  # frame->predicate->functor->arity
    flags::Int                  # general flags (GCM_*)
    envtop::Int                 # Word envtop: just above environment (position)
    unmarked::Int               # size_t unmarked: left when marking alt clauses
    ARGP::Int                   # Word ARGP: head unify instructions (position)
    adepth::Int                 # int adepth: ARGP nesting
end

"""
    gc_trail_state()

The bookkeeping of the trail across one collection: `top` the index of the sentinel word (upstream
`tTop`), `tagged` whether the entries are in the tagged form, and the counters `values` (value entries
seen by `tag_trail`), `zeroed` (deleted entries `compact_trail` removed), `kept` (entries it kept) and
`chains` (relocation chains it unwound).
"""
mutable struct gc_trail_state
    top::Int
    tagged::Bool
    values::Int
    zeroed::Int
    kept::Int
    chains::Int
    gc_trail_state() = new(0, false, 0, 0, 0, 0)
end

# ---- the counters of one sweep (upstream's `relocation_chains`, `relocation_cells`, `alien_relocations`,
#      `marks_swept` and `relocated_cells` globals of the collector) ----
mutable struct gc_sweep_counts
    relocation_chains::Int
    relocation_cells::Int
    alien_relocations::Int
    marks_swept::Int
    relocated_cells::Int
    const box_index::Vector{Int}    # kernel-only: the new numbers of the entries above `old_boxes` (`gc_renumber_boxes!`), empty: none has moved
    gc_sweep_counts() = new(0, 0, 0, 0, 0, Int[])
end

# PORT: pl-global.h gc as gc_remembered
# (pl-global.h:1016-1021 at V10.1.21, the anonymous struct `remembered`)
# DIVERGES: a cell is its position; `size` is the length of the vector.
"The remembered set of a thread: the old global cells written without a trail entry (pl-global.h `LD->gc.remembered`)."
mutable struct gc_remembered
    addrs::Vector{Int}                              # Old cells written without trail
    count::Int                                      # #used
    overflow::Bool                                  # Too many: next GC is major
    gc_remembered() = new(Int[], 0, false)
end

# ORIGINAL (INIT18): glibc's `sigset_t` (1024 bits), a plain record laid out as C does (the layout testset of test_init18_swipl asserts the size).
"The set of signals (`sigset_t`, glibc Linux)."
struct sigset_linux
    bits::NTuple{16, UInt64}
end
"The empty set (all bits zero, as `sigemptyset`)."
sigset_linux() = sigset_linux(ntuple(_ -> UInt64(0), Val(16)))  # `Val`: the length is in the type
"The set of signals (`sigset_t` of macOS: a `__uint32_t`, <sys/_types.h>)."
struct sigset_darwin
    bits::NTuple{1, UInt32}
end
sigset_darwin() = sigset_darwin((UInt32(0),))
"The set of signals of this system."
const SigSet = Sys.isapple() ? sigset_darwin : sigset_linux

# ── the records of pl-rec.c's two walks, before PL_local_data, which keeps one of each (S13HOT2) ──

# PORT: pl-rec.c compile_info
# DIVERGES: `vars` holds the variable cells' positions; an attributed variable's is two entries, its
# saved word (`reinterpret`ed) under its NEGATED position (upstream: the word under `mkAttVarP(p)`, the
# pointer's low bit set); `values` the indirects (see the file
# header); `marks` is upstream's `LD->cycle.lstack` of `cycle_mark` (the functor cell's position and
# its word); `econtext` holds atom WORDS. `external` is upstream's (RECB): `addFloat`, `addAtom` and `addFunctor` write the external
# form (`compile_external_record` sets it). The six-argument constructor leaves `error` `ENONE`, `econtext` two zero
# words, `external` and `lock` false.
"The state of one `compile_term_to_heap` (pl-rec.c `compile_info`)."
mutable struct compile_info{T}
    const code::Vector{UInt8}               # code buffer
    const vars::Vector{Int}                 # variable cells (positions; an attvar's: word, -position)
    const values::Vector{T}                 # (the indirects, see the file header)
    const marks::Vector{Tuple{Int, word}}   # (LD->cycle.lstack: functor cell, its word)
    size::Int                               # size on global stack
    nvars::Int                              # # variables
    error::Int                              # cerror: `ENONE` or `EFAST_SERIALIZE`
    econtext::NTuple{2, word}               # atoms to give the error context (2 entries; a tuple: no array per record, D-0245's allocation pin)
    external::Bool                          # Allow for external storage
    lock::Bool                              # lock compiled atoms
end

# PORT: pl-rec.c copy_info
# DIVERGES: `data` an index into the record's code; `vars` the variable cells' positions, 0 for not
# met yet; `version_map` (RECB) is upstream's, `nothing` for `NULL`, else indexed by the opcode PLUS ONE; `dicts` (SYNC: 10.1.21, the
# offsets of the dicts of an external record, upstream `TmpBuffer`, `nothing` for `NULL`) is the last field. NOT KEPT: `base` (the code's
# first byte is index 1), `avars`, `vars_buf` (no `avars`: no attributed variable's value is stored apart; the vector is
# the buffer). The four- and five-argument constructors leave `version_map` (and `dicts`) `nothing`.
"The state of one `copy_record` (pl-rec.c `copy_info`)."
mutable struct copy_info
    data::Int                           # the next byte of the code
    const vars::Vector{Int}             # variable cells (0: not met)
    gbase::Int                          # base of term on global stack
    gstore::Int                         # current storage location
    version_map::Union{Nothing, NTuple{18, Int}}    # map of the opcodes of an older record version
    dicts::Union{Nothing, Vector{Int}}  # offsets of dicts (external records)
end

# ── the compiler's records, before PL_local_data, which keeps one comp_buffers (S13BENCHW) ──────
# PORT: pl-comp.c vardef as VarDef
# DIVERGES: what the analysis needs of upstream's record — the slot, the occurrence count, the
# flags and the name. A variable is found by its `var_key` in `compileInfo.vardefs` where upstream
# overwrites the variable's cell with a reference to the record, so there is no `address` or
# `saved`: the variable of a slot is rebuilt from its key (`analyse_variables!`). `arg_value`, the
# term moved, is kept in `compileInfo.arg_value` by the argument's slot (this record has no term
# type); `arg_pos` identifies the `=/2` goal moved (see `annotate_unify!`). `name` is the atom's
# name as a `Symbol` (`nothing`: upstream's 0).
# DIVERGES: (pl-comp.c resetVars) upstream's `resetVars()` undoes the analysis' marks, `*vd->address = vd->saved` for
# the `filledVars` records, giving the variables their cells back; this record has no `address` or `saved` and the
# analysis writes nothing into the term, so there is nothing to restore (the call sites say so: `getTargetModule!`).
"The analysis of one variable of a clause (pl-comp.c `vardef`)."
mutable struct VarDef
    index::Int          # slot assigned by the analysis
    offset::Int         # offset in environment frame
    times::Int          # occurrences
    flags::UInt32       # VD_*
    arg_pos::Int        # the ordinal of the =/2 goal moved into the head (VD_ARGUMENT)
    name::Union{Nothing, Symbol}    # name (if available)
    an_node::Int        # Branch node (see an_node); 10.1.21
    an_last::Int        # Last node it was seen in (10.1.21)
end

# PORT: pl-comp.c an_node
# (10.1.21) Branch-local slot sharing. The body is seen as a tree of branch nodes. Node 0 is the clause. Each alternative of a
# disjunction ((A;B), (C->T;E), (C*->T;E)) is a node whose parent is the node holding the disjunction. A variable whose occurrences are all in
# the same branch node (other than the clause) is "branch-local". Branch-local variables of different alternatives of the same disjunction can
# share a slot because alternatives never run concurrently: the next alternative starts only after the previous one has no more solutions.
# Different disjunctions in the same node use disjoint slots: backtracking into an earlier disjunction may resume code that reads its
# variables. Branch-local variables are given the slots from `clause.shared_base`. The decompiler uses this to create a new variable for
# such slots when it enters an alternative (see `decompileBodyIter!`).
# DIVERGES: nodes and disjunctions are numbered as upstream (0-based, node 0 the clause; `ci.an_nodes[n + 1]`), the sizes are `Int` where
# upstream's are `clsize_t`; the `tmp_buffer`s are Vectors (no MEMORY_OVERFLOW).
"A node of the branch tree of a clause body (pl-comp.c `an_node`)."
mutable struct an_node
    parent::Int         # Node holding the disjunction
    disj::Int           # Disjunction I am an alternative of
    own::Int            # # branch-local variables
    acc::Int            # Size of nested disjunctions
    size::Int           # own + acc
    own_next::Int       # Next slot for own variables
    disj_next::Int      # Next slot for nested disjunctions
    slots::Int          # Offset in ci.an_slots (0-based; 10.1.21)
    nslots::Int         # # slots used in the subtree (10.1.21)
end
an_node(parent::Int, disj::Int) = an_node(parent, disj, 0, 0, 0, 0, 0, 0, 0)

# ORIGINAL (S13CELLCOMP): the compiler reads its term through the term interface, and the term is either a `T` or, for a clause or a goal
# on the stacks, this: a `Word` of upstream's `compileClause`, `compileBody` and `compileArgument`, dereferenced (`_deref_loc`). It holds
# the engine `ld` (its type `L` is `PL_local_data{T}`, which is defined below: `comp_cell`), for the interface asks a term alone. The
# interface's functions for it are in src/pl-comp.jl.
"A term on the stacks of the engine `ld` as the compiler reads it: what `_deref_loc` says of its location."
struct cell_term{T, L}
    ld::L
    kind::UInt8         # DU_CELL, DU_WORD, DU_VALUE or DU_ATTVAR; CT_LOCAL is added in a goal clause (`islocal`)
    w::word             # the word (0: an unbound variable)
    p::Int              # the position of its cell (0: a slot holds the word)
end

# PORT: pl-comp.c an_disj
"A disjunction of the branch tree of a clause body (pl-comp.c `an_disj`)."
mutable struct an_disj{N}
    parent::Int         # Node holding the disjunction
    first::Int          # First alternative node
    second::Int         # Second alternative node (10.1.21)
    size::Int           # Max size of the alternatives
    start::Int          # First slot
    placed::Bool        # start is assigned
    term::N             # The (A;B) term (10.1.21; upstream's `Word term`, here the compound itself, found by `_an_ref_key`)
end
an_disj{N}(parent::Int, term::N) where {N} = an_disj{N}(parent, 0, 0, 0, 0, false, term)

# PORT: pl-comp.c an_occ
"An occurrence of a variable in a branch node (pl-comp.c `an_occ`; 10.1.21)."
struct an_occ
    node::Int           # Node the variable appears in
    vd::VarDef          # The variable
end

# ── the compiler's view of a clause on the cells (L1f f3a, audit D-0044) ─────────────────────────────
# ORIGINAL: a VALUE made of the cells, for the readers that take one; the compiler did until it read the cells themselves (`cell_term`,
# S13CELLCOMP), and has it now for the terms of its warnings only. `export_cells` makes that value
# straight from the cells. ONE `cell_export` per clause: the same unbound cell is the same
# variable across head, body and `$variable_names`, each a fresh kernel key (`fresh_var_keys!`: no stamp,
# no cell, no binding); `cells` maps it back, so what the compiler hands back to Prolog (its warnings,
# whose variables `$variable_names` names) is the clause's own cells (`import_cells!`). A compound met
# twice is exported once (`done`); a value has no identity, so a CYCLE has no value — the callers test
# `is_acyclic_cells` first (representation_error(cyclic_term), as upstream's analysis raises), and the
# export throws on one.
"One clause's export from the cells (L1f f3a): its variables both ways, its compounds once."
struct cell_export{T}
    vars::Dict{Int, T}                  # an unbound cell's position → its variable
    cells::Dict{UInt64, Int}            # … the variable's key → the cell's position
    done::Dict{Int, T}                  # a compound's functor position → its value
    attvars::Set{UInt64}                # the keys of the variables whose cell is an attributed variable
    stack::Vector{Tuple{Int, Vector{T}}}    # `export_cells`' walk: (functor position, children so far)
    on_path::Set{Int}                       # … the compounds being exported
end
cell_export{T}() where {T} = cell_export{T}(
    Dict{Int, T}(), Dict{UInt64, Int}(), Dict{Int, T}(), Set{UInt64}(),
    Tuple{Int, Vector{T}}[], Set{Int}()
)

# PORT: pl-comp.c av_frame
# DIVERGES: `base`/`off`/`next` stand for `head_next`, a pointer into the arguments; `obv` is
# whether a branch buffer existed when the frame was pushed (upstream keeps the pointer); no
# `depth_before_entry` (the depth is the number of frames, see `analyseVariables2!`).
"A compound whose arguments the analysis is walking (pl-comp.c `av_frame`)."
struct av_frame{N}
    kind::Int               # AV_ARG_LOOP, AV_SUBCLAUSE_LOOP, AV_SEMI_AFTER_LEFT, …RIGHT, AV_NOT_AFTER
    base::N                 # the compound (the enclosing term `f` for SEMI/NOT)
    off::Int                # child index of its argument 0 (see `_comp_shape`)
    next::Int               # next argument (0-based)
    argn_next::Int          # argn to pass for the next iteration
    remaining::Int          # args still to process (incl. current)
    control::Bool           # control flag to pass down
    obv::Bool               # a previous ci->branch_vars existed (SEMI/NOT)
    start_vars::Int         # entries when frame was pushed (SEMI/NOT)
    at_branch_vars::Int     # entries after left branch (SEMI only)
end

# PORT: pl-comp.c ca_frame
"A resume point of `compileArgument!` (pl-comp.c `ca_frame`)."
struct ca_frame{N}
    kind::Int           # CA_MIDDLE or CA_LAST_POP
    where_::Int         # args' where flag (A_ARG set)
    isright::Bool       # isright from OLD where
    args_base::N        # for CA_MIDDLE: the compound
    off::Int            # for CA_MIDDLE: child index of args[0] (see `_comp_shape`)
    next_idx::Int       # for CA_MIDDLE: next arg index
    last_idx::Int       # for CA_MIDDLE: arity-1
end

# ORIGINAL (S13BENCHW): the buffers of one compilation. Upstream's `compileClause` has a `compileInfo` on the C stack whose buffers
# (`initBuffer`) have their space inside it, and `LD->comp.vardefs` stays with the thread: a clause compiles without the allocator.
# Here they are one record the local data keeps. `_take_comp_buffers!` takes it out, so a compilation inside a compilation makes its
# own (the C stack's rule), and `_give_comp_buffers!` empties it and puts it back.
"The containers of a `compileInfo` whose term is an `N`, and the cell export, kept between compilations."
struct comp_buffers{T, N}
    codes::Vector{code}
    vardefs::Dict{UInt64, VarDef}
    used_var::BitVector
    literals::Vector{T}
    procedures::Vector{Procedure{T}}
    arg_value::Dict{Int, N}
    an_nodes::Vector{an_node}
    an_disjs::Vector{an_disj{N}}
    an_occs::Vector{an_occ}
    an_slots::Vector{Int}
    an_index::Dict{UInt64, Tuple{Int, Int}}
    held_atoms::Vector{word}
    held_functors::Vector{word}
    procs::Vector{Procedure{T}}
    ex::cell_export{T}
    av_stack::Vector{av_frame{N}}           # (upstream: the analysis' stack of `av_frame`s, on the C stack)
    ca_stack::Vector{ca_frame{N}}           # (`compileArgument`'s stack of `ca_frame`s)
    shared_vds::Vector{VarDef}              # the branch-local variables of the clause, in slot order
    slot_key::Vector{UInt64}                # the records by slot (upstream walks `LD->comp.vardefs` in slot order)
    slot_used::BitVector
end
comp_buffers{T, N}() where {T, N} = comp_buffers{T, N}(
    code[], Dict{UInt64, VarDef}(), falses(0), T[], Procedure{T}[], Dict{Int, N}(),
    an_node[an_node(-1, -1)],                               # node 0 (the clause): `analyseVariables2!` called alone sees it
    an_disj{N}[], an_occ[], Int[], Dict{UInt64, Tuple{Int, Int}}(), word[], word[],
    Procedure{T}[],
    cell_export{T}(), av_frame{N}[], ca_frame{N}[], VarDef[], UInt64[], falses(0)
)
"The buffers of a compilation from a term of type `T`."
comp_buffers{T}() where {T} = comp_buffers{T, T}()

# PORT: pl-global.h gc as ld_gc
# DIVERGES: `LD->gc` is `{inferences, status, [marked_attvars], active, stats}`; here also the parameters of the four stacks (the kernel's stacks are
# not structs: `global_policy`, `trail_policy`, `local_policy`, `argument_policy`, set by `allocStacks!`; the argument stack's `def_spare`) and `sig_pending`, the
# bitmask that is `LD->signal.pending` (`raiseSignal`, src/pl-wam.jl; `pendingGcSignal`, src/pl-gc.jl). `marked_attvars`
# (O_CALL_RESIDUE) is left to G1-3's mark phase.
"The stack collector's state of one thread (pl-global.h `LD->gc`, G1-GC G1-1)."
mutable struct ld_gc
    inferences::Int64                                           # inferences at the last collection
    status::pl_gc_status_t                                      # blocked, active
    active::Int                                                 # gc/0 is running (`LD->gc.active`)
    stats::gc_stats                                             # the collections' statistics
    global_policy::gc_stack_policy                              # ORIGINAL: `LD->stacks.global`'s policy
    trail_policy::gc_stack_policy                               # ORIGINAL: `LD->stacks.trail`'s policy
    local_policy::gc_stack_policy                               # ORIGINAL: `LD->stacks.local`'s policy
    argument_policy::gc_stack_policy                            # ORIGINAL: `LD->stacks.argument`'s policy
    argument_def_spare::Int                                     # ORIGINAL: `LD->stacks.argument.def_spare`, in positions
    @atomic sig_pending::UInt64                                 # signal.pending: the pending signals, bit `SIGMASK_MASK(sig)` (one word); other threads set bits (`PL_thread_raise`)
    @atomic sig_forced::Int                                     # signal.forced: the signal a second PL_w32thread_raise forces, else 0
    # ORIGINAL (ALLOC-FIX d, audit D-0971 (4)): the records of ONE collection, kept here and RESET at each use, so a
    # collection allocates nothing. Upstream keeps the counters in `LD->gc` (pl-gc.c:132-151 at the pin 18168e62:
    # `_total_marked`, `_needs_relocation`, `_local_marked`, `_trailcells_deleted`, `_relocation_*`, ...); `vm_state`,
    # `mark_state` and `walk_state` are C stack locals of garbageCollect, mark_stacks and mark_environments. A collection
    # never nests (`blockGC`); a PARENT query's VM state (the walk into the parent of a nested query) is a FRESH object, as
    # it is live together with `vm`.
    vm::vm_state                                                # the safe point's VM state (gc_get_vmi_state, get_vmi_state of `ld.query`)
    mark::mark_state                                            # mark_stacks's state
    walk::gc_walk_state                                         # the walk of mark_environments / mark_alt_clauses
    mark_counts::gc_mark_counts                                 # garbageCollect's mark counters
    sweep_counts::gc_sweep_counts                               # garbageCollect's sweep counters
    trail_state::gc_trail_state                                 # gc_trail_begin!'s state
    # The generational collector (V10.1.21, src/pl-gc.jl `gen_remember`). A position is `old` when it is at or below a height.
    young_base::Int                                             # During GC: top of the part that is not collected (0: all is)
    old_boxes::Int                                              # kernel-only, during GC: the value-table entries boxed at or below `young_base`
    remembered::gc_remembered                                   # Old cells written without trail
    gen_roots::Vector{Int}                                      # Old cells that act as roots (`addrs`; its length is `count`)
    major_live::Int                                             # Cells alive after last major GC
    minor_count::Int                                            # #minor GCs since last major
    force_major::Bool                                           # Next GC must be a major one
    trace::gc_trace_queue                                       # Pending trace_gc messages
    const saved_sigmask::Base.RefValue{SigSet}                  # LD->gc.saved_sigmask: the mask before the collection
    const shift_sigmask::Base.RefValue{SigSet}                  # ORIGINAL: grow_stacks' C stack local `mask` (a shift may run inside a collection)
    const all_sigmask::Base.RefValue{SigSet}                    # ORIGINAL: the memo of allSignalMask (pl-setup.c), only read once made
end
function ld_gc()
    vm = vm_state()
    all_sigmask = Ref(SigSet())
    allSignalMask(all_sigmask)
    return ld_gc(
        0,
        pl_gc_status_t(),
        0,
        gc_stats(),
        gc_stack_policy(true),
        gc_stack_policy(true),
        gc_stack_policy(false, LOCAL_MARGIN),
        gc_stack_policy(false),
        0,
        UInt64(0),
        0,
        vm,
        mark_state(vm),
        gc_walk_state(0, 0, 0, 0, 0, 0, 0, 0),
        gc_mark_counts(),
        gc_sweep_counts(),
        gc_trail_state(),
        0,                                      # young_base
        0,                                      # old_boxes
        gc_remembered(),
        Int[],                                  # gen_roots
        0, 0, false,                            # major_live, minor_count, force_major
        gc_trace_queue(),
        Ref(SigSet()),
        Ref(SigSet()),
        all_sigmask
    )
end

# PORT: pl-global.h tabling as tbl_restraint
# DIVERGES: the anonymous `LD->tabling.restraint` struct is its own type; a `size_t` is an `Int` (`(size_t)-1`, no limit, is -1).
# The defaults are upstream's `initTabling` (pl-tabling.c:12696-12706): `error` for the five actions, no limit for the five
# sizes; the kernel builds the LD per database, so they are the constructor's values (src/pl-tabling.jl `initTabling!`).
"The tabling restraints of one thread (pl-global.h `LD->tabling.restraint`): the five limits and their actions."
mutable struct tbl_restraint{T}
    max_table_subgoal_size_action::T
    max_table_subgoal_size::Int
    max_table_answer_size_action::T
    max_table_answer_size::Int
    max_answers_for_subgoal_action::T
    max_answers_for_subgoal::Int
    max_incomplete_subgoals_action::T
    max_incomplete_subgoals::Int
    max_scc_subgoals_action::T
    max_scc_subgoals::Int
end
function tbl_restraint{T}() where {T}
    err = mk_sym(T, :error)
    return tbl_restraint{T}(err, -1, err, -1, err, -1, err, -1, err, -1)
end

# PORT: pl-global.h tabling as tbl_free_objects
# DIVERGES: the freed objects of each `TBL_FREE_*` kind are a typed vector (upstream links them through their first word and
# counts them in `count[]`, which is the vector's length): not observable.
"The freed tabling objects one thread keeps for reuse (pl-global.h `LD->tabling.free_objects`; pl-tabling.c `tbl_alloc`)."
mutable struct tbl_free_objects{T}
    component::Vector{tbl_component{T}}                         # list[TBL_FREE_COMPONENT]
    worklist_set::Vector{worklist_set{tbl_worklist{T}}}         # list[TBL_FREE_WORKLIST_SET]
    worklist::Vector{tbl_worklist{T}}                           # list[TBL_FREE_WORKLIST]
    cluster::Vector{cluster{T}}                                 # list[TBL_FREE_CLUSTER]
    closed::Bool                                                # Thread is terminating
end
tbl_free_objects{T}() where {T} = tbl_free_objects{T}(
    tbl_component{T}[], worklist_set{tbl_worklist{T}}[], tbl_worklist{T}[],
    cluster{T}[], false
)

# PORT: pl-tabling.c tbl_handle_slot
# SYNC: 11.1.0 fddce0916
# DIVERGES: `object` holds the object or, in a free slot, the next free slot + 1 upstream; the latter is `next` here.
"A slot of the handles of a thread (pl-tabling.c): the object, and `serial<<1|kind` or `TBL_HANDLE_FREE`."
struct tbl_handle_slot{T}
    object::Union{Nothing, tbl_worklist{T}, tbl_component{T}}   # Object, `nothing` if free
    next::Int                                                   # next free slot + 1 if free
    check::UInt64                                               # serial<<1|kind, or TBL_HANDLE_FREE
end

# PORT: pl-global.h handles as tbl_handles
# SYNC: 11.1.0 fddce0916
# DIVERGES: `size` and `top` are the vector's: its length is `top`.
"The Prolog handles of a thread's worklists and components (pl-global.h `LD->tabling.handles`; see src/pl-tabling.jl)."
mutable struct tbl_handles{T} <: AbstractTblHandles
    slots::Vector{tbl_handle_slot{T}}                           # Handle index --> object
    free::Int                                                   # First free slot + 1, or 0
    live::Int                                                   # # slots in use
    serial::UInt64                                              # Serial of the last handle
end
tbl_handles{T}() where {T} = tbl_handles{T}(tbl_handle_slot{T}[], 0, 0, UInt64(0))

# PORT: pl-global.h tabling as ld_tabling
# DIVERGES: the fields of the shared tables are the database's, as upstream's `GD->tabling` (`gd.tabling_*`). `idg_registry`: `nothing` is
# NULL. `start_nodes` (`node_array`) is a nullable `Vector{Int}` of node ids by `start_id` (no blocks: only the thread that owns this record reads or grows it; the shared tables' is `gd.tabling_start_nodes`). `variant_table`
# is the index of the variant trie in the database's trie table (0: none). `flags` holds the `TF_*` bits,
# `delay_list` and `idg_current` are term references (0: none). `node_pool` is the pool `table_space` sets (`nothing`: NULL).
"The tabling state of one thread (pl-global.h `LD->tabling`)."
mutable struct ld_tabling{T}
    component::Union{Nothing, tbl_component{T}}                 # active component
    saved_status::Union{Nothing, tbl_status{T}}                 # Hidden components (break, ...)
    fresh_component::Union{Nothing, tbl_component{T}}           # Created, leader not running (SYNC: 11.1.3 c7d9ef55e)
    incomplete_tables::Int                                      # # tables in created_worklists
    active_components::Int                                      # # components with SCC_ACTIVE
    variant_table::Int                                          # Variant --> table (a trie index; 0: none)
    node_pool::Union{Nothing, alloc_pool}                       # Node allocation pool for tries
    start_nodes::Union{Nothing, Vector{Int}}                    # Predicate start nodes in it (a node_array: node ids by start_id, 0: none; TB1)
    idg_registry::Union{Nothing, idg_registry{idg_node{T}}}     # IDG nodes of private tables (TB6; nothing: NULL)
    dyn_orphan_events::Int                                      # Dynamic nodes that lost a dependent
    concurrent_idg_nodes::Int                                   # Private IDG nodes with shared children
    has_scheduling_component::Bool                              # A leader was created
    in_answer_completion::Bool                                  # Running answer completion
    in_assert_propagation::Int32                                # Running propagate_assert/1 (a count)
    flags::UInt32                                               # Global flags (TF_*)
    delay_list::Int                                             # Global delay list (a term_t; 0: none)
    idg_current::Int                                            # Current node in IDG (a term_t; 0: none)
    free_objects::tbl_free_objects{T}                           # Freed objects (TBL_FREE_*)
    restraint::tbl_restraint{T}                                 # the restraints
    handles::tbl_handles{T}                                     # Prolog handles (see src/pl-tabling.jl)
    # DIVERGES (TAB1 TB2): the states of `'$tbl_wkl_work'/6` (upstream: `allocForeignState`, its address the REDO_PTR context)
    # are records of this pool, the index the context (as between/3's `between_states`).
    wkl_states::foreign_state_pool{wkl_step_state{T}}           # ('$tbl_wkl_work'/6's REDO_PTR states)
    # DIVERGES (TAB1 TB6): the states of `'$idg_edge'/3` and `'$idg_false_edge'/3` (upstream: `allocForeignState`, its
    # address the REDO_PTR context) are records of this pool, the index the context (as TB2's `wkl_states`).
    idg_edge_states::foreign_state_pool{idg_edge_state{T}}      # (idg_edge_gen's REDO_PTR states)
    # DIVERGES (TAB1 TB7): the monotonic dependency `idg_mdep *` that '$idg_edge'/3 hands to Prolog (PL_unify_pointer) and
    # '$idg_mono_empty_queue'/2 takes back (PL_get_pointer_ex) is an integer reference here, never a Julia address: a stale
    # reference finds nothing.  `mdep_ref_serial` is the last reference given out.
    mdep_by_ref::Dict{Int, idg_mdep{T, idg_node{T}}}            # reference -> dependency
    mdep_ref_of::IdDict{idg_mdep{T, idg_node{T}}, Int}          # dependency -> reference
    mdep_ref_serial::Int
end
ld_tabling{T}() where {T} = ld_tabling{T}(
    nothing, nothing, nothing, 0, 0, 0, nothing, nothing, nothing, 0, 0, false, false,
    Int32(0),
    UInt32(0),
    0, 0,
    tbl_free_objects{T}(), tbl_restraint{T}(),
    tbl_handles{T}(),
    foreign_state_pool{wkl_step_state{T}}(), foreign_state_pool{idg_edge_state{T}}(),
    Dict{Int, idg_mdep{T, idg_node{T}}}(), IdDict{idg_mdep{T, idg_node{T}}, Int}(), 0
)

"A queued `thread_signal/2` goal of a thread: the next one, the goal's module and record, and whether it is blocked (pl-thread.c `struct _thread_sig`)."
mutable struct thread_sig{T}
    next::Union{Nothing, thread_sig{T}}                         # Next in queue
    module_::Int                                                # Module for running goal (an index into the database's table; 0: none)
    goal::Union{Nothing, record{T}}                             # Goal to run (nothing: the goal was erased)
    blocked::Bool                                               # Signal is blocked
end

# ── the state of the writer and the reader: the structs, the XR table, the label states (pl-qlf.c:235-293, 1327-1360, 2423-2445, 2757-2778, 3277-3283) ──
# QLF2: the types the state-file functions below take, and the functions that set them up and take them down. A `Table` made here has no
# `free_symbol` hook that reaches the atom table: a hook takes the key and the value only, so `destroyXR` releases the entries of the
# identifier map itself (the three-argument `freeMapping`).

# PORT: pl-qlf.c freeMapping
# (pl-qlf.c:4379-4386)
# DIVERGES: two methods: the table's hook has no atom table, so it does nothing, and `destroyXR`, the one place that destroys the table,
# calls the three-argument method for every entry before it.
"The `free_symbol` hook of the identifier map of a state (pl-qlf.c); its entries are released by `destroyXR`."
function freeMapping(name::UInt64, value::UInt64)::Nothing
    return nothing
end

"Release one entry (`name` -> `value`) of the identifier map of a state: the references on its two atoms (pl-qlf.c)."
function freeMapping(atoms::atoms_t, name::UInt64, value::UInt64)::Nothing
    isAtomW(name) && PL_unregister_atom(atoms, name)        # if ( isAtom(id_from) )
    isAtomW(value) && PL_unregister_atom(atoms, value)      # if ( isAtom(id_to) )
    return nothing
end

# PORT: pl-qlf.c source_mark as source_mark
# DIVERGES: `file_index` is a `long`, an `Int`; `next` is `nothing` for NULL.
"One recorded location of a source in the state file being written (pl-qlf.c `struct source_mark`)."
mutable struct source_mark
    file_index::Int                                 # long
    next::Union{Nothing, source_mark}
end

# PORT: pl-qlf.c XR_BLOCKS
"The number of doubling blocks of a loaded state's XR table (pl-qlf.c)."
const XR_BLOCKS = 32

# ORIGINAL (QLFB): the pointers an XR entry holds are the four kinds of `savedXRPointer`'s callers: a blob type, a module, a procedure and a
# source file (the writer's `_xr_ptr2word` calls); the union names them, so the table needs no `Any`.
"The objects a pointer word of the XR table stands for: a blob type, a module, a procedure or a source file."
const XRPointer = Union{PL_blob_t, module_t, procedure, sourceFile}

# PORT: pl-qlf.c xr_table as xr_table
# DIVERGES: a block is a `Vector{UInt64}` (`nothing`: NULL); upstream's block `idx` is a pointer biased by its size so `blocks[idx][id]`
# indexes it with the id itself. Here the three first blocks (`INIT_DYN_ARRAY`) are the one `preallocated` vector (ids 1..7 at 1..7), and
# the block `idx >= 3` holds the ids `1<<idx` up to `(2<<idx) - 1` at the places 1 up (`lookupXrId`).
"The external references of a state being loaded (pl-qlf.c `struct xr_table`): a doubling dynamic array of words."
mutable struct xr_table
    id::UInt32                                      # next id to give out
    previous::Union{Nothing, xr_table}              # stack
    blocks::Vector{Union{Nothing, Vector{UInt64}}}  # main table
    preallocated::Vector{UInt64}                    # word preallocated[7]
    pointers::Dict{UInt64, XRPointer}               # ORIGINAL (QLFB): the objects the pointer words stand for (`_xr_ptr2word`)
end

# ORIGINAL (QLF2): the state upstream's `pushXrIdTable` makes (`memset` 0, `t->id = 0`, `INIT_DYN_ARRAY(t)`, `t->previous = state->XR`),
# without the link to the state: the caller sets `state.XR`.
"A new, empty XR table above `previous` (pl-qlf.c `pushXrIdTable`'s initialisation)."
function xr_table(previous::Union{Nothing, xr_table})::xr_table
    pre = zeros(UInt64, 7)
    blocks = Union{Nothing, Vector{UInt64}}[nothing for _ in 1:XR_BLOCKS]
    blocks[1] = pre
    blocks[2] = pre
    blocks[3] = pre
    return xr_table(UInt32(0), previous, blocks, pre, Dict{UInt64, XRPointer}())
end

# PORT: pl-qlf.c path_translated as path_translated
"One translated path of a moved state (pl-qlf.c `struct path_translated`): the atom it was saved as and the one it is loaded as."
mutable struct path_translated{T}
    next::Union{Nothing, path_translated{T}}
    from::T
    to::T
end

# PORT: pl-qlf.c qlf_state as qlf_state
# DIVERGES: the directories are `String`s; `translated` and `previous` are `nothing` for NULL.
"The state of loading one state file (pl-qlf.c `struct qlf_state`): the directories it was saved in and is loaded from, and its translations."
mutable struct qlf_state{T}
    save_dir::String                                # Directory saved
    load_dir::String                                # Directory loading
    has_moved::Bool                                 # Paths must be translated
    translated::Union{Nothing, path_translated{T}}  # Translated paths
    previous::Union{Nothing, qlf_state{T}}          # previous saved state (reentrance)
end

# PORT: pl-qlf.c wic_state as wic_state
# DIVERGES: the three file names are `String`s and the stream an `IOSTREAM` (`nothing`: NULL); `currentPred` and `currentSource` are a
# `Definition` and a `SourceFile`; `savedXRTable` and `idMap` are tables without hooks (see above) and with `freeMapping`, so the hook
# is part of the type; `errors.invalid_wide_chars` is the flat field `invalid_wide_chars`; the C `int` flags are `Int` and `Bool`.
"The state of writing or reading one state file (pl-qlf.c `struct wic_state`)."
mutable struct wic_state{T}
    wicFile::Union{Nothing, String}                 # name of output file
    mkWicFile::Union{Nothing, String}               # Wic file under construction
    wicFd::Union{Nothing, IOSTREAM}                 # file descriptor of wic file

    currentPred::Union{Nothing, Definition{T}}      # current procedure
    currentSource::Union{Nothing, SourceFile{T}}    # current source file

    idMap::Union{Nothing, Table{Nothing, typeof(freeMapping)}}      # mapped identifiers
    savedXRTable::Union{Nothing, Table{Nothing, Nothing}}           # saved XR entries
    savedXRTableId::Int                             # next id to hand out

    source_mark_head::Union{Nothing, source_mark}   # Locations of sources
    source_mark_tail::Union{Nothing, source_mark}
    has_source_marks::Bool

    saved_version::Int                              # Version saved
    obfuscate::Int                                  # Obfuscate source
    load_nesting::Int                               # Nesting level of loadPart()
    load_state::Union{Nothing, qlf_state{T}}        # current load-state

    XR::Union{Nothing, xr_table}                    # external references
    read_error::Bool                                # distinguish a failed read from a null XR (SYNC 11.1.4: abf0a5006)

    invalid_wide_chars::Int                         # errors.invalid_wide_chars: Cannot represent due to UCS-2

    parent::Union{Nothing, wic_state{T}}            # parent state
end

# ORIGINAL (QLF2): upstream declares a `wic_state` as a zeroed local (`wic_state state; memset(&state, 0, sizeof(state))`) or `PL_malloc`s one.
"A `wic_state` with every field zero or NULL."
function wic_state{T}() where {T}
    return wic_state{T}(
        nothing, nothing, nothing, nothing, nothing, nothing, nothing, 0,
        nothing, nothing, false, 0, 0, 0, nothing, nothing, false, 0, nothing
    )
end

# ORIGINAL (QLFB): a state that names the file it reads (`qlfInfo`'s `wic_state state; state.wicFile = file`).
"A `wic_state` with every field zero or NULL but `wicFile`, the name of the file read."
function wic_state{T}(file::String) where {T}
    state = wic_state{T}()
    state.wicFile = file
    return state
end

# PORT: pl-trace.c TRACE_FIND_NONE
"`find_data.type`: no search specification yet (pl-trace.c:66)."
const TRACE_FIND_NONE = 0
# PORT: pl-trace.c TRACE_FIND_ANY
"`find_data.type`: any goal satisfies the search (pl-trace.c:67)."
const TRACE_FIND_ANY = 1
# PORT: pl-trace.c TRACE_FIND_NAME
"`find_data.type`: a goal whose predicate has the given name (pl-trace.c:68)."
const TRACE_FIND_NAME = 2
# PORT: pl-trace.c TRACE_FIND_TERM
"`find_data.type`: a goal that unifies with the recorded term (pl-trace.c:69)."
const TRACE_FIND_TERM = 3

# PORT: pl-trace.c find_data
# DIVERGES: upstream's `union goal` (an atom, or a functor and a record) is three fields, each `nothing` where upstream's union does not
# hold it; the functor is `(name, arity)` as `PL_get_functor` returns it (the kernel has no functor handle); `Record` is the kernel's
# `record{T}`. The struct is made when `setupFind` first needs it (`allocHeapOrHalt`) and lives in `PL_local_data.trace_find`.
"The tracer's `/` search specification (pl-trace.c `find_data`): the ports to find, whether it is searching, and the goal."
mutable struct find_data{T}
    port::Int                                           # Port to find
    searching::Bool                                     # Currently searching?
    type::Int                                           # TRACE_FIND_*
    name::Union{Nothing, T}                             # goal.name: name of the goal to find (TRACE_FIND_NAME)
    functor::Union{Nothing, Tuple{T, Int}}              # goal.term.functor: functor of the goal (TRACE_FIND_TERM)
    term::Union{Nothing, record{T}}                     # goal.term.term: goal to find (TRACE_FIND_TERM)
end
function find_data{T}() where {T}
    return find_data{T}(0, false, TRACE_FIND_NONE, nothing, nothing, nothing)
end

# ORIGINAL: libcrypto keeps its error queue in the OS thread, and a pthread of the C has one of its own. A Prolog thread is
# a Julia task here (R5 (a)): it shares its OS thread with others and may move, so the engine keeps its errors itself
# whenever other code may run (packages/ssl/cryptolib.jl `ssl_own_errors`).
"The errors of libcrypto that belong to an engine while they are not in the queue of an OS thread."
mutable struct ssl_error_queue
    live::Bool                                          # the queue of the OS thread is this engine's now
    const errors::Vector{Culong}                        # the packed codes, oldest first; empty while `live`
end
ssl_error_queue() = ssl_error_queue(false, Culong[])

# PORT: pl-global.h local as clauses_local
# SYNC: 10.1.21
# DIVERGES: `lingering` is a vector of the references, not a list through their keys; its element type is the parameter `R`.
"The local clause GC of an engine (pl-global.h, `LD->clauses.local`)."
mutable struct clauses_local{R}
    erased::Int                                         # Erased in thread-local predicates
    threshold::Int                                      # Run local clause GC at erased
    active::Bool                                        # Local clause GC is running
    collections::Int                                    # # local clause GC calls
    reclaimed::Int                                      # # clauses reclaimed
    const lingering::Vector{R}                          # Unlinked clause references
end
clauses_local{R}() where {R} = clauses_local{R}(0, 0, false, 0, 0, R[])

# PORT: pl-global.h PL_local_data
# DIVERGES: `index_ctx` is scratch upstream declares on the C stack in each firstClause/nextClause.
# Since L1f (f3) every variable is a cell on `gstack`, the global stack (`gTop`), bound by overwriting
# it, as upstream's; `mark_bar` is upstream's. Since L1b stage D the trail holds upstream's ENTRY WORDS
# (pl-data.h's `TAG_TRAILADDR`/`TAG_TRAILVAL` in bit 0; src/pl-inline.jl `_trail_addr`): an address
# entry names a cell by position and stack, `(pos << 3) | (stack << 1)`; a value entry
# `tagTrailPtr(gpos)` names the old value saved at global position `gpos`, above its address entry. Since L1b stage C2 the global stack holds WORDS (pl-data.h): an unbound
# cell is 0 (`setVar`), a bound one a value-table word, `consPtr(i, TAG_COMPOUND|STG_RESERVED)`,
# naming entry `i` of `vtable` — the VALUE TABLE, transitional (the workspace's L1_plan §5 L1b),
# which holds every bound value until its kind has a word form (atoms and small integers: stage C3;
# floats, big numbers, strings: C4; compounds: L1c). Each entry is pinned by a BOX, a word of its own
# on the global stack (`vbox`), so when `Undo` lowers `gTop` the table is truncated with it: an
# entry never outlives the stack it shadows. Since stage C3 an atom is its own word (`TAG_ATOM`),
# and since L1d step 4 a small integer (`consInt`, `TAG_INTEGER|STG_INLINE`; until then it stayed a
# table entry), off the table. An engine's atom words name atoms in its
# DATABASE's table (`atoms` is `GD->atoms`, the database the engine is made for: since L1b, before
# C6b, every engine has one — two engines on one database share their atom words, as clause code
# carrying words needs). An atom word's symbol is read from the DATABASE's store (`atom_symbols`,
# the same object as `GD`'s; since L1b C6b — user, 2026-10-15: no per-engine cache, as every SWI engine
# reads the one atom record); `atom_words` is the engine's cache of the other direction, a symbol's
# atom word, so a symbol's text is looked up once per engine (correct whatever it holds: one atom
# per text, so a miss finds the same word in the table). `trail` is `stacks.trail` (its
# length is `tTop`), its entries (above). A cyclic link or
# a visited mark overwrites a functor cell, as upstream's; the stacks that restore them are
# upstream's (`cycle_cells` with the saved words: `cycle.lstack`; `occurs_cells`: `var_occurs_in`'s
# `visited`). The agendas and the `visited` stacks are scratch upstream keeps on
# the C stack; kept here, and emptied entry by entry, a warm unification allocates nothing.
# `stacks.local` is the cells `slots` and the pools of frame, choice-point and foreign-frame records
# (src/pl-incl.jl § the local stack; since L1b stage C5 a cell is a WORD — src/pl-inline.jl
# `SLOT_VALUE`: a reference to a global cell, an atom, a compound, a tagged integer, a value-table
# word, or `SLOT_VALUE`, the value in the cell's own entry of `slot_values` — audit D-0024's side
# value, an indirect in a slot older than the innermost foreign frame); its
# `top` and `max` and LD's `environment`, `choicepoints` and
# `foreign_environment` are named by the macros upstream's code reads them through — `lTop`, `lMax`,
# `environment_frame`, `BFR` and `fli_context` — and the last three are pool indices (0 = NULL).
# `stacks.limit` is the local stack's alone, in positions: there is no global or trail stack to
# share it with. `query` is a query-frame index (0 = NULL). The argument stack `astack` holds
# `argstack_entry`s (upstream: `Word*`). Since L1c a compound is built IN PLACE on the global stack,
# as upstream's (the write-mode builder of decision 2 is gone); `functors` is the database's
# `GD->functors` (`$expr` and `FUNCTOR_dot2` copied from it), and `cold_imports` counts the terms
# copied onto the stack (`_compound_word!`) and the fresh cells a write gives its variables: no
# upstream field, the writers' meter. The `exception.*`
# fields are term references (`term_t`), allocated by `emptyStacks` as upstream allocates them.
# The local stack's `spare` and `def_spare` are `stacks.local`'s, in positions (since V5d); the global
# stack's and the trail's since L1f f1b (audit D-0042): reserves counted in the one limit (`_stacks_in_use`). `outofstack` is upstream's `LD->outofstack`: the stack we are out of, by the name the stack code uses
# (`:local`, `:global`; `nothing` is NULL; G1-C, dispatcher decision 2, where it was a flag for the local stack). `unusable` has no upstream field: a second overflow of the
# local stack before the first is recovered from marks the engine broken, where upstream ends the
# process (`outOfStack`, src/pl-alloc.jl; user, 2026-10-07).
# `GD` is the database of the query `PL_open_query` opened last (since V9c): upstream's code reaches
# the global data as a process global (`GD`), and a built-in here receives LD alone (`t0, ac, ctx`),
# so one that changes the database (`assertz/1`) reads it through this field; `nothing` until a
# query is opened. Since R1f: `read_source` (the start of the term read last), the style checks
# (`_debugstatus.styleCheck`, pl-init.c's default), `modules.source` (a module index: `user`), and
# `messages` — no upstream field: what upstream's `Sdprintf` writes to `Serror` is also kept there as
# `(kind, message)` (src/pl-qlf.jl; printMessage calls print_message/2 since LB4 b2). Since R1e's write/1 family:
# (The `variable_names` term reference, there since R1g, went in LB4 b2: `$variable_names` is the global variable
# boot/init.pl:1949 sets, src/pl-gvar.jl, which the compiler reads, `get_variable_names`.) `IO_streams` — upstream's `IO.streams`, the standard streams indexed by `SNO_*` (+1), opened over
# the process's stdin, stdout and stderr when the engine is made (`initIO`, src/os/pl-file.jl), or set
# by the host (`set_standard_stream!`; decision 2a), `IO_initialised` from then on; `IO_stream_type_check` (the `stream_type_check`
# flag), `IO_portray_nesting` (since group F, D-0123: the depth of nested `callPortray` calls, src/pl-write.jl), `var_names_numbervars_frame` (the foreign frame `BEGIN_NUMBERVARS` opens, 0: none) and two
# flags as swipl 10.1.16 has them: `unknown_option` (`ignore`), `write_attributes` (`ignore`).
# Since R2 F1b the Boolean flags the compiler, the VM and write read are bits of `prolog_flag_mask` (`truePrologFlag`),
# and the `determinism_error` flag is read from the flag table (`determinism_error_flag`), as upstream.
# Since V9g-b: `bags`, upstream's `bags` (a `findall_state`: the stack of findall/3's bags, the
# innermost last — src/pl-bag.jl), and `bags_mutex`, that state's `mutex`.
# Since NF1: `between_states`, the pool of between/3's states (`foreign_state_pool`, pl-incl.jl):
# upstream `malloc`s them (`allocForeignState`). Since NF2: `retract_contexts` and `clause_contexts`,
# the pools of retract/1's and clause/2's states, and `retract_ctxbuf`, retract/1's first-call buffer
# (upstream's `ctxbuf`, on the C stack: no Prolog runs during the call, so one record serves).
# Since NF3: `op_enums`, the pool of current_op/3's and `$local_op/3`'s states (`op_enum`, pl-incl.jl).
# Since AV1: three of upstream's `attvar` fields — `head` and `tail`, the wakeup list's term references
# (`emptyStacks!` makes them, with PERMANENT cells as the exception's: audit D-0122 Q1 (a)), and
# `attvars`, the chain of attributed variables (`register_attvar`, `reclaim_attvars`) as a global
# position, 0 for NULL. Since AV9 `call_residue_vars_count` (call_residue_vars/2's nesting:
# `trail_new_attvar`, src/pl-attvar.jl). `gc_attvars`, the collector's reference to the newest attvar link, is no field: `save_grefs` makes it for the length of a collection (src/pl-gcmark.jl, DIVERGES there).
# Since R2 F1a: `prolog_flag_mask` (`LD->prolog_flag.mask`, a copy of the database's) and `prolog_flag_enums`,
# the pool of current_prolog_flag/2's states.
# Since R2 CONT1: the five `procedures_*` fields `reset3`, `dtbl_reset6`, `call_continuation1`, `dmeta_call1` (set by
# `setBuiltinPredicateProperties!`, pl-ext.c) and `findall_loop4` (set by pl-cont.c `findReset`'s `_PL_predicate`).
# Since MOD6: `module_enums`, the pool of `'$current_module'/2`'s states.
# Since R2 G1: `gvar_nb_vars` and `gvar_grefs`, upstream's `LD->gvar.nb_vars` (the
# global variables: atom word -> value word) and `.grefs` (how many hold a value on the global stack, which
# `_release_frozen!` then keeps), and `gvar_enums`, the pool of nb_current/2's states (src/pl-gvar.jl). Since R2 D2: `recorded_states`, the pool of recorded/2,3's states
# (`recorded_state`, pl-incl.jl).
# Since lane F (pl-prof.c): `profile` (`LD->profile`: the profiler state; src/pl-incl.jl `ld_profile`), placed after `statistics` as pl-global.h does.
# Since lane F (pl-coverage.c): `coverage` (`LD->coverage`: `data`, `active`; src/pl-incl.jl `ld_coverage`).
# Since VMIC1: `slow_unify` (`LD->slow_unify`, after `alerted` as pl-global.h:521 has it): set by `updateAlerted` (src/pl-wam.jl), read
# by the body unification instructions (`_slow_unify`).
# Since R2 PR1: `cur_pred_enums` and `cur_enums`, the pools of `'$c_current_predicate'/2`'s and `current_predicate/1`'s states
# (`cur_pred_enum`, `cur_enum`, pl-incl.jl). Since R2 O1B: `IO_output_stack` (`LD->IO.output_stack`: the output context stack
# of `with_output_to/2` and `format/3`'s redirect, src/os/pl-file.jl).
# Since R2 S2a: `prompt_current`, `prompt_first`, `prompt_first_used` (`LD->prompt`: prompt/2, prompt1/1; src/os/pl-file.jl).
# Since R2 LB5b: `prompt_next` (`LD->prompt.next`): set at start-up by `ResetTty` (pl-os.c, from `initIO`) and by the readers
# `Sread_user` and `Sread_terminal` after a line, cleared by `PL_write_prompt`.
# Since TAB1 TB0: `tabling` (`LD->tabling`, `ld_tabling` above: the private tabling state, the restraints, the freed objects), and
# `table_flags_compile_threshold`, `table_flags_drop_intermediate` (`LD->table_flags`, nesting flattened), appended last.
# Since R2 TOP1b A: `break_level` (`LD->break_level`, pl-setup.c:199: -1 outside a toplevel; `currentBreakLevel`, src/pl-pro.jl), appended last.
# Since TR2: `trie_gens`, the pool of trie_gen/2,3's states (`trie_gen_state`, pl-incl.jl; upstream keeps them on the C stack, then `allocForeignState`), appended last;
# `trie_gen_force_epoch` (ORIGINAL, a test switch; a module-level `Ref` would be shared state, which the lint refuses), appended after it.
# Since G1-GC G1-2: `gc_force` (ORIGINAL, pl-vmi.c:238 FAKE_GC's model: every `ALLOW_GC` safe point runs `considerGC`) and `gc_safe_hits` (ORIGINAL: the
# site names at which it fired while forced; docs/g1gc_safe_points.md), appended last.
# Since G1-GC G1-1: `gc` (`LD->gc`: `ld_gc`, the statistics, the stacks' policies, the pending-signal bits) and `shift_status` (`LD->shift_status`,
# `pl_shift_status_t`, pl-incl.jl), appended after G1-2's two.
# Since FLI-API16: `fli_SP_state` (`LD->fli.SP_state`, pl-global.h; `SP_set_state`, `SP_get_state`: src/pl-fli.jl), placed after `bags`: upstream's `fli` struct follows `bags` (pl-global.h:820-830), so the positional constructor `_bare_local_data` has its entry there.
# Since R2 F1c: `debugstatus_skiplevel`, `debugstatus_tracing`, `debugstatus_debugging`, `debugstatus_showContext` (`LD->_debugstatus`, pl-incl.h
# `pl_debugstatus_t`; the flags `debug`, `debugger_show_context`: src/os/pl-prologflag.jl, `debugmode`, `tracemode`: src/pl-trace.jl).
# Since WAM2D: `debugstatus_suspendTrace` (`debugstatus.suspendTrace`, after `showContext`: upstream's order; `styleCheck` sits
# earlier, `leashing`/`visible` are the tracer's), the count `suspendTrace` (src/pl-trace.jl) raises in `PL_open_query` for a PL_Q_NODEBUG query and lowers when it closes;
# b_throw offers a ball to `prolog:prolog_exception_hook/5` only while it is 0 (pl-vmi.c:5021).
# (the input context stack is LB3's `input_context_stack`, which `'\$push_input_context'/1` shares; src/os/pl-file.jl).
# Since R2 AUTOLOAD1 A2: `autoload_nesting` and `autoload_loop`, upstream's `LD->autoload.nesting` (a chain of `struct
# definition_chain`, pl-incl.h:1780, the innermost first; here a vector, the innermost LAST, as `input_context_stack`) and
# `LD->autoload.loop` (pl-global.h:897-899): the predicates the autoloader is loading, and the one it found itself looping on
# (src/pl-proc.jl `autoLoader`, `test_autoload_loop`). Upstream sets both to NULL in `resetProlog` (pl-pro.c:89-90); since R2 TOP1
# `resetProlog` (src/pl-pro.jl) empties the vector and sets the loop mark to `nothing`, and `query_loop` calls it before every run
# (this A2 DIVERGES is resolved); a new local data starts empty.
# Since R2 LB6a: `reload_nesting`, upstream's `LD->reload.nesting` (pl-global.h:892-894), appended last: how deeply reconsult is nested, written by
# `startReconsultFile` (src/pl-srcfile.jl). Since S13DIVQLF3 `reload_generation`, `LD->reload.generation`, after it: the thread that reloads a file sees
# the file's clauses come and go one by one, every other thread the old ones until `endReconsult`.
# Since THR-T1: `critical` (`LD->critical`, pl-global.h:522; `startCritical`/`endCritical`, src/pl-setup.jl, `is_signalled_unblocked`,
# src/pl-inline.jl), `thread_alert_type` and `thread_alert_cond` (`LD->thread.alert.type` and `.obj`, pl-global.h:883, pl-thread.h:217-222;
# `alertThread`, src/pl-thread.jl) and `thread_sig_head`, `thread_sig_tail` (`LD->thread.sig_head`/`sig_tail`, pl-global.h:873-874: the
# queued `thread_signal/2` goals, `thread_sig` above), appended last. Only the owning thread writes `critical` (a plain count); the alert
# fields are written by the owner and read by the thread that alerts it, under L_ALERT as upstream's.
# `thread_sig` (pl-thread.c:3624-3630) is defined here because the local data holds its queue.
# Since TRACE1C: `debugstatus_retryFrame` (`LD->_debugstatus.retryFrame`, pl-incl.h:3023), appended last: 0 (none); `traceAction`'s `r` sets it
# to the frame (an index into `ld.frames`, upstream's `consTermRef(fr)`), `resetTracer` and a new thread's local data have it 0.
# Since TRACE1B: `trace_find` (`LD->trace.find`, pl-global.h), appended last: `nothing` (upstream NULL), the `/` search of the tracer (`find_data`, above;
# `setupFind`, `keep_searching`, `canUnifyTermWithGoal`: src/pl-trace.jl).
# Since TRACE1A: `thread_exit_requested` (`LD->thread.exit_requested`, pl-global.h), appended last: 0; `exitFromDebugger` (src/pl-trace.jl) sets it to `EXIT_REQ_THREAD`.
# Since THR-T14: `thread_local_definitions` (`LD->thread.local_definitions`, pl-global.h), appended last: `nothing`, the chain of the definitions the thread localised (`registerLocalDefinition`, `cleanupLocalDefinitions`, src/pl-thread.jl).
# Since THR-T4: `thread_messages` (`LD->thread.messages`, pl-global.h), appended last: `nothing` until a thread's own queue is made (thread create, R5).
# Since THR-A26: `thread_waiting_for` (`LD->thread.waiting_for`, pl-global.h:882, a `thread_wait_for`: `nothing` until `thread_wait/2` or `thread_update/2`
# makes it, `ensure_waiting_for`), appended last.
# Since THR-T2: `thread_info` (`LD->thread.info`, pl-global.h:872), appended last, and `PL_global_data.thread` (`GD->thread`, the thread table,
# `thread_state`, src/pl-incl.jl). A new local data names the main thread's record, `gd.thread.infos[1]`, which `initPrologThreads!`
# makes with the database; `alloc_thread` (src/pl-thread.jl) makes a record and a local data of its own. DIVERGES: every local data
# made by `PL_local_data{T}(gd)` names the same record (upstream: one local data per thread), so two engines of one database are both
# thread 1 until `alloc_thread` makes the second; the record names the first that `_set_main_engine!` (src/pl-thread.jl) enters, and that is
# the main engine from then on; until then it is the one made last, in the slot of the task that made it (`_TLD_set_main!`, S13MAINLD), and
# `gd.thread.host_engines` knows them all (S13GCLIFT3).
"""
    PL_local_data{T}(gd)

The thread-local state (pl-global.h `struct PL_local_data`): the predicates ongoing enumerations
reference, at the generation each started in — so clause GC keeps what they can still see — and
the state of unification: the bindings, the trail that undoes them back to a [`mark`](@ref), the
`occurs_check` flag, and the records the unifier keeps while it walks; and the local stack — its
cells, its frames, choice points and foreign frames, and the registers that point into it. A new
one has upstream's initial local stack, emptied as `emptyStacks` leaves it: one foreign frame at
its base, and the three standard streams open (`initIO`, as upstream's start-up leaves them). It is made for the database `gd`: its atom words name atoms in `gd.atoms` (`GD->atoms`).
"""
mutable struct PL_local_data{T} <: AbstractLocalData
    const predicate_references::definition_refs{T}              # Referenced predicates
    const scan_lock::ReentrantLock                              # thread.scan_lock: held to read the stacks of this engine from another
    trail::Vector{UInt64}                                       # stacks.trail: its entries (L1b D)
    gstack::Vector{UInt64}                                      # stacks.global: its WORDS (L1b C2)
    gTop::Int                                                   # stacks.global.top
    vtable::Vector{T}                                           # (the value table, L1b: see above)
    vbox::Vector{Int}                                           # … each entry's box on the stack
    vblob::Vector{Int}                                          # … and the cells of its blob beyond that box (`globalBlob`)
    gblob::Int                                                  # their sum: cells upstream has below gTop and the vector has not
    atoms::atoms_t                                              # GD->atoms: its database's (L1b C3)
    atom_words::Dict{UInt64, UInt64}                            # (a CACHE of GD's lookupAtom)
    atom_symbols::atom_symbols{T}                               # GD's: an atom's symbol (C6b)
    functors::functors_t                                        # GD->functors: its database's
    atom_dexpr::UInt64                                          # GD's `$expr` (L1c)
    functor_dot2::UInt64                                        # GD's FUNCTOR_dot2 (L1c)
    atom_nil_w::UInt64                                          # GD's ATOM_nil word (L1c-6)
    int_word_keys::Bool                                         # (a small integer keys by its word: L1d step 4)
    cold_imports::Int                                           # (terms copied onto the stack)
    mark_bar::Int                                               # mark_bar
    gen_bar::Int                                                # gen_bar: the old generation is the positions 1:gen_bar
    prolog_flag_occurs_check::occurs_check_t                    # prolog_flag.occurs_check
    prolog_flag_incomparable_error::Bool                        # prolog_flag.incomparable_error: flag incomparable=error (CHEAPROWS4)
    arith_f_flags::UInt32                                       # arith.f.flags (V6c)
    arith_max_rational_size::UInt64                             # arith.rat.max_rational_size ((size_t)-1: unlimited; AR1-D)
    arith_max_rational_size_action::T                           # arith.rat.max_rational_size_action (`error` | `float`)
    gmp_max_integer_size::UInt64                                # gmp.max_integer_size ((size_t)-1: unlimited; checked by gmp_check_number)
    arith_numbers::Vector{number}                               # (the numbers' C stack, pooled)
    arith_top::Int                                              # (how many of them are in use)
    arith_cells::Vector{Int}                                    # evalExpression_cells' term_stack (L1d)
    ucell_agenda::cell_agendaLR                                 # do_unify_cells' (L1c-4)
    ccell_agenda::cell_agendaLR                                 # compare's on cells (L1d)
    ocell_agenda::cell_agendaLR                                 # var_occurs_in_cells' (L1d)
    occurs_cells::Vector{Int}                                   # … its visited functor cells (FIRST_MASK)
    acell_agenda::cell_agendaLR                                 # ph_acyclic_unmark_cells' (L1d)
    acyclic_chains::Vector{NTuple{3, Int}}                      # ph_acyclic_mark_cells' chains (head, tail, p)
    cycle_cells::Vector{Int}                                    # … its cycle.lstack: linked functor cells
    cycle_saved::Vector{word}                                   # … their functor words (Q2: restored as saved)
    walk_agenda::cell_agenda                                    # the walks on cells' agenda (L1d step 5)
    tv_seen::Vector{Bool}                                       # … a variable cell's visited mark, by position
    cycle_vstack::Vector{Int}                                   # cycle.vstack: the cells visitedWord marked
    cp_vmarks::Vector{UInt8}                                    # copy_term's variable-cell marks, by position (L1d step 6)
    cp_lstack::Vector{Int}                                      # … the cells it forwarded (TrailCyclic)
    cp_stack::Vector{Int}                                       # … mark_for_copy's segstack
    cp_agenda::cell_agendaLRD                                   # … copy_term's agenda (term_agendaLRD)
    vt_ids::Vector{Int32}                                       # =@='s node numbers, by position (L1d step 8a)
    vt_nodes::Vector{vt_node}                                   # … its node buffer (VARIANT_BUFFER)
    vt_agenda::vt_pairs                                         # … its argPairs
    random_state::Vector{UInt32}                                # LD->arith.random: GMP's Mersenne twister, mt[624] then mti (empty: not initialised; arith-c)
    frozen_bar::Int                                             # LD->frozen_bar: the frozen part of the global stack (0: none; e5)
    index_ctx::index_context{T}                                 # firstClause/nextClause scratch
    slots::Vector{word}                                         # stacks.local: the cells' WORDS
    slot_values::Vector{T}                                      # … a SLOT_VALUE cell's value (C5)
    lTop::Int                                                   # stacks.local.top
    lMax::Int                                                   # stacks.local.max
    stacks_limit::Int                                           # stacks.limit
    stacks_limit_rest::Int                                      # … its bytes past whole words, 0..7
    local_spare::Int                                            # stacks.local.spare
    local_def_spare::Int                                        # stacks.local.def_spare
    global_spare::Int                                           # stacks.global.spare (L1f f1b)
    global_def_spare::Int                                       # stacks.global.def_spare
    trail_spare::Int                                            # stacks.trail.spare
    trail_def_spare::Int                                        # stacks.trail.def_spare
    frames::Vector{localFrame{T}}                               # the frame records
    nframes::Int                                                # … live: frames[1:nframes]
    choices::Vector{choice{T}}                                  # the choice-point records
    nchoices::Int                                               # … choices[1:nchoices]: the live ones and those C_SOFTCUT unlinked
    fliframes::Vector{fliFrame}                                 # the foreign-frame records
    nfliframes::Int                                             # … live: fliframes[1:nfliframes]
    environment_frame::Int                                      # environment: current frame
    BFR::Int                                                    # choicepoints: choice-point chain
    fli_context::Int                                            # foreign_environment
    null_code::Code{T}                                          # a NULL `Code` (no clause)
    queries::Vector{queryFrame{T}}                              # the query-frame records
    nqueries::Int                                               # … live: queries[1:nqueries]
    query::Int                                                  # query: the innermost open one
    astack::Vector{argstack_entry{T}}                           # stacks.argument
    aTop::Int                                                   # … its top (entries in use)
    exception_term::Int                                         # exception.term (0: none)
    exception_bin::Int                                          # exception.bin
    exception_printed::Int                                      # exception.printed
    exception_tmp::Int                                          # exception.tmp
    exception_pending::Int                                      # exception.pending
    trim_dummy::Int                                             # trim.dummy
    exception_cells::Int                                        # (bin's PERMANENT cell; printed's +1, pending's +3: L1c)
    attvar_head::Int                                            # attvar.head: the wakeup list (AV1; Q1, D-0122)
    attvar_tail::Int                                            # attvar.tail: its tail
    attvar_attvars::Int                                         # attvar.attvars: the newest link cell (0: NULL)
    attvar_call_residue_vars_count::Int                         # attvar.call_residue_vars_count (AV9)
    @atomic alerted::Int32                                      # alerted: ALERT_* (ALERT_WAKEUP, AV3; the two limit bits, P3)
    # (THR-LS1c) `@atomic` where upstream's is a plain `int` (pl-global.h:520) that `updateAlerted` and `raiseSignal` swap with
    # COMPARE_AND_SWAP_INT: Julia swaps only a field declared `@atomic` (DIVERGES, forced). Every access names its order: `:monotonic`
    # for upstream's plain reads and the owner's `|=`/`&= ~` (a load and a store, upstream's plain read-modify-write), the swap seq_cst.
    slow_unify::Bool                                            # slow_unify: do not use inline unification (updateAlerted; VMIC1)
    depth_info_limit::UInt                                      # depth_info.limit (P3): DEPTH_NO_LIMIT when none
    depth_info_reached::UInt                                    # depth_info.reached
    trace_yield_port::Int                                       # trace.yield.port: the port `debug_yield` yielded at (NO_PORT: 0)
    trace_yield_resume_action::Int                              # trace.yield.resume_action: restart after a yield (PL_TRACE_ACTION_NONE: 0; S13YLD)
    trace_yield_nodebug::Bool                                   # trace.yield.nodebug: leave debug mode at the resume
    trace_yield_redo_is_jump::Bool                              # trace.yield.redo.is_jump
    trace_yield_redo_chp::ClauseChoice{T}                       # trace.yield.redo.chp
    trace_yield_exception_catchfr_ref::Int                      # trace.yield.exception.catchfr_ref (a frame's index, 0 = none)
    trace_yield_exception_outofstack::Union{Nothing, Symbol}    # trace.yield.exception.outofstack
    trace_yield_exception_start_tracer::Bool                    # trace.yield.exception.start_tracer
    inference_limit_limit::Int                                  # inference_limit.limit (LD, P3): INFERENCE_NO_LIMIT when none
    tmp_h::Int                                                  # tmp.h: the first of TMP_PTR_SIZE consecutive references
    tmp_top::Int                                                # tmp.top
    tmp_cells::Int                                              # (tmp.h[0]'s PERMANENT cell; tmp.h[i]'s +i, as exception_cells)
    exception_processing::Bool                                  # exception.processing
    exception_in_hook::Bool                                     # exception.in_hook (WAMGAP2): `exception_hook` is running
    exception_fr_rewritten::Int                                 # exception.fr_rewritten (WAMGAP2): the catching frame (an index) whose ball it rewrote last (0: none)
    const fli::fli_buffers                                      # fli.string_buffers, fli._discardable_buffer (pl-buffer.c; S13EI)
    yield_frequency::Int                                        # yield.frequency: call prolog:heartbeat/0 every this many * 16 inferences (0: never; S13EI)
    yield_fired::UInt64                                         # yield.fired: the inference count (low 4 bits cleared) of the last heartbeat
    outofstack::Union{Nothing, Symbol}                          # outofstack: the Stack we are out of (nothing: NULL)
    unusable::Bool                                              # (after a second overflow)
    trim_stack_requested::Bool                                  # trim_stack_requested (G1-A): perform a trim-stack
    fast_condition::Int                                         # fast_condition (0: NULL; an index)
    sort_culprit::Vector{Int}                                   # (pl_nat_sort's `Word culprit[2]` while `incomparable` is `arbitrary`: read-only, never written then)
    sort_err::Base.RefValue{Int}                                # (pl_nat_sort's `cmpex_t err` then: stays CMPEX_EQUAL)
    chp_scratch::ClauseChoice{T}                                # (a C-stack clause_choice)
    placeholder::T                                              # (argp_t's unread term)
    GD::Union{Nothing, PL_global_data{T}}                       # (the database the engine is made for; L1c)
    read_source::source_location{T}                             # read_source: file, line, …
    spare_reads::Vector{AbstractReadData{T}}                    # read data that ended, kept for the next read (pl-read.jl)
    debugstatus_styleCheck::Int                                 # _debugstatus.styleCheck
    modules_source::Int                                         # modules.source (an index)
    modules_typein::Int                                         # modules.typein (an index)
    messages::Vector{Tuple{Symbol, T}}                          # (the collected Sdprintf text and terms, src/pl-qlf.jl)
    IO_streams::Vector{Union{Nothing, IOSTREAM}}                # IO.streams[SNO_*]
    S__iob::Vector{Union{Nothing, IOSTREAM}}                    # pl-stream.c S__iob: Sinput, Soutput, Serror (shared by the engine's threads)
    IO_initialised::Bool                                        # GD->io_initialised (per LD)
    IO_stream_type_check::Int                                   # IO.stream_type_check
    IO_portray_nesting::Int                                     # IO.portray_nesting
    var_names_numbervars_frame::Int                             # var_names.numbervars_frame
    prolog_flag_unknown_option::Int                             # prolog_flag.unknown_option
    prolog_flag_write_attributes::Int                           # prolog_flag.write_attributes
    encoding::IOENC                                             # encoding: the default of new streams (OS2: setEncoding)
    unicode_atoms::Sunicode_atoms_t                             # unicode_atoms: the mode of atoms read (OS2: setUnicodeAtoms)
    bags::Vector{findall_bag{T}}                                # bags: findall/3's (pl-bag.c)
    bags_mutex::counting_mutex                                  # bags->mutex: atom GC scanning synchronization (pl-bag.c)
    fli_SP_state::Int                                           # fli.SP_state: the Quintus/SICStus state `SP_set_state` stores (FLI-API16)
    between_states::foreign_state_pool{between_state}           # (between/3's REDO_PTR states, NF1)
    retract_contexts::foreign_state_pool{retract_context{T}}    # (retract/1's REDO_PTR states, NF2)
    retract_ctxbuf::retract_context{T}                          # (retract/1's C-stack `ctxbuf`)
    clause_contexts::foreign_state_pool{ClauseChoice{T}}        # (clause/2's REDO_PTR states, NF2)
    op_enums::foreign_state_pool{op_enum{T}}                    # (current_op/3's and $local_op/3's REDO_PTR states, NF3)
    prolog_flag_mask::UInt64                                    # prolog_flag.mask: the bits truePrologFlag reads (R2 F1a)
    prolog_flag_table::Union{Nothing, prolog_flag_table{T}}     # prolog_flag.table: the thread's own flags, nothing for NULL (S13DIVFLAG)
    locale_current::Union{Nothing, PL_locale_rec{T}}            # locale.current: the thread's current locale (pl-global.h:906; S13DIVFLAG2)
    os_rand_initialised::Bool                                   # os.rand_initialised: have we initialised random? (pl-global.h:781; S13DIVFLAG3)
    prolog_flag_enums::foreign_state_pool{prolog_flag_enum}     # (current_prolog_flag/2's REDO_PTR states, R2 F1a)
    statistics::ld_statistics                                   # statistics: inferences, clocks (Y1)
    profile::ld_profile{T}                                      # profile: the profiler's state and call tree (lane F, PROF1; pl-global.h puts it after statistics and gmp)
    prolog_flag_access_level::Int                               # prolog_flag.access_level: ACCESS_LEVEL_USER or _SYSTEM (R2 LB2)
    module_enums::foreign_state_pool{module_enum}               # ('\$current_module'/2's REDO_PTR states, MOD6)
    table_enums::foreign_state_pool{table_walk}                 # (the REDO_PTR states that are a `TableEnum`: current_flag/1; S13ORDER2)
    gvar_nb_vars::Dict{UInt64, UInt64}                          # gvar.nb_vars: atom word -> value word (R2 G1)
    gvar_grefs::Int                                             # gvar.grefs: the values on the global stack
    gvar_enums::foreign_state_pool{gvar_enum}                   # (nb_current/2's REDO_PTR states, R2 G1)
    queue_enums::foreign_state_pool{qprop_enum}                 # (message_queue_property/2's REDO_PTR states)
    recorded_states::foreign_state_pool{recorded_state{T}}      # (recorded/2,3's REDO_PTR states, R2 D2)
    cur_pred_enums::foreign_state_pool{cur_pred_enum}           # ('$c_current_predicate'/2's REDO_PTR states, R2 PR1)
    cur_enums::foreign_state_pool{cur_enum{T}}                  # (current_predicate/1's REDO_PTR states, R2 PR1)
    uniname_iters::foreign_state_pool{uniname_iter}             # (unicode_name/2's REDO_PTR states, S13UNI)
    input_context_stack::Vector{input_context{T}}               # input_context_stack: see/seen's (R2 LB3)
    qlf_write_state::Union{Nothing, wic_state{T}}               # qlf.write_state: the state file being written (nothing: NULL, as at the boot; QLFB11)
    qlf_read_state::Union{Nothing, wic_state{T}}                # qlf.read_state: the state file a blob `load` hook reads (nothing: none)
    IO_output_stack::Vector{IOSTREAM}                           # IO.output_stack: the streams current_output was before each redirect (R2 O1B)
    prompt_current::T                                           # prompt.current: prompt/2's atom (R2 S2a)
    prompt_first::Union{Nothing, T}                             # prompt.first: prompt1/1's atom (R2 S2a)
    prompt_first_used::Bool                                     # prompt.first_used
    debugstatus_skiplevel::UInt                                 # _debugstatus.skiplevel (SKIP_VERY_DEEP: typemax(UInt); R2 F1c)
    debugstatus_tracing::Bool                                   # _debugstatus.tracing
    debugstatus_debugging::Bool                                 # _debugstatus.debugging
    debugstatus_showContext::Bool                               # _debugstatus.showContext
    debugstatus_leashing::Int                                   # _debugstatus.leashing: the ports we are leashing (LEFTROWS: initTracer)
    debugstatus_visible::Int                                    # _debugstatus.visible: the ports that are visible (LEFTROWS: initTracer)
    debugstatus_suspendTrace::Int                               # _debugstatus.suspendTrace: tracing is suspended now when > 0 (LEFTROWS: suspendTrace)

    event_buffered::Union{Nothing, Vector{delayed_event{T}}}    # event.buffered: the delayed events (R2 EV1; nothing: NULL)
    event_delay_nesting::Int                                    # event.delay_nesting: how deeply is delay nested?
    event_hook_onthreadexit::Union{Nothing, event_list{T, definition{T}}}  # event.hook.onthreadexit: this thread's exit hook
    prompt_next::Bool                                           # prompt.next: the next read from user_input prompts (R2 LB5b)
    autoload_nesting::Vector{definition{T}}                     # autoload.nesting: the autoloader's chain, the innermost last (R2 AUTOLOAD1 A2)
    autoload_loop::Union{Nothing, definition{T}}                # autoload.loop: we are looping on this def (nothing: NULL)
    in_print_message::Int                                       # in_print_message: inside printMessage() (R2 LB4 b2)
    reload_nesting::Int                                         # reload.nesting: how deeply is reconsult nested
    reload_generation::gen_t                                    # reload.generation: the generation this thread reloads at, GEN_INVALID (0) outside a reload (S13DIVQLF3)
    break_level::Int                                            # break_level: the toplevel's nesting, -1 outside one (R2 TOP1b)
    tabling::ld_tabling{T}                                      # tabling: the tabling state of this thread (TAB1 TB0)
    table_flags_compile_threshold::Int                          # table_flags.compile_threshold: flag table_compile_threshold
    table_flags_drop_intermediate::Int                          # table_flags.drop_intermediate: flag table_drop_intermediate
    trie_gens::foreign_state_pool{trie_gen_state{T}}            # (trie_gen/2,3's REDO_PTR states, TR2)
    trie_gen_force_epoch::Bool                                  # ORIGINAL test switch: check_epoch! starts a new epoch at every call (TR2)
    transaction::ld_transaction{T}                              # transaction: the transaction state of this thread (TX1a)
    transaction_enums::foreign_state_pool{tr_enum{T}}           # (current_transaction/1's REDO_PTR states, TX1d)
    undo_list::Int                                              # undo.undo_list: the position of the undo list's cell, the first global cell (TX1e)
    undo_scheduled::Vector{UInt64}                              # undo.scheduled: the undo blobs waiting to run (empty: upstream's NULL buffer; TX1e)
    undo_running::Int                                           # undo.running: undo goals are running (TX1e)
    coverage::ld_coverage{T}                                    # coverage: the data and the active count; '$cov_data'/3's states (lane F)
    gc_force::Bool                                              # ORIGINAL (FAKE_GC's model, pl-vmi.c:238): every ALLOW_GC safe point runs the hook (G1-2)
    gc_safe_hits::Vector{Symbol}                                # ORIGINAL: the sites at which the hook fired while `gc_force` (G1-2)
    gc::ld_gc                                                   # gc: the stack collector's state (G1-1)
    comp_buffers::Union{Nothing, comp_buffers{T, cell_term{T, PL_local_data{T}}}}               # ORIGINAL: the compiler's kept buffers (nothing: none, or in use; S13BENCHW)
    rec_buffers::Union{Nothing, compile_info{T}}                # ORIGINAL: compileTermToHeap's kept buffers (nothing: none, or in use; S13HOT2)
    rec_copy::Union{Nothing, copy_info}                         # ORIGINAL: copyRecordToGlobal's kept state (the same rule; S13HOT2)
    no_values::Vector{T}                                        # ORIGINAL: the `values` of a record with no indirect; never written (S13HOT2)
    shift_status::pl_shift_status_t                             # shift_status: the shifter's counters (G1-1)
    trail_size::Int                                             # ORIGINAL stacks.trail's size in entries, MODELLED: the trail vector has no capacity; `_growTrail!`'s shift count and `grow_stacks!` read it (G1, D-0966; G1-D)
    global_size::Int                                            # ORIGINAL stacks.global's size in words, MODELLED: the size `grow_stacks` last asked the allocator for (`gsize`), the vector grows on demand (G1-D)
    critical::Int                                               # critical: signals are not handled while non-zero (startCritical; THR-T1)
    thread_alert_type::Int                                      # thread.alert.type: what the thread waits on (0: nothing; ALERT_QUEUE_RD/WR; THR-T1)
    thread_alert_cond::Union{Nothing, Threads.Condition}        # thread.alert.obj: the condition it waits on (nothing: none; DIVERGES: not the queue; THR-T1)
    thread_sig_head::Union{Nothing, thread_sig{T}}              # thread.sig_head: the first queued thread signal (nothing: none; THR-T1)
    thread_sig_tail::Union{Nothing, thread_sig{T}}              # thread.sig_tail: the last queued thread signal (THR-T1)
    thread_info::PL_thread_info{T}                              # thread.info: the record of the thread this local data belongs to (main thread's until a thread is made; THR-T2)
    thread_messages::Union{Nothing, AbstractMessageQueue}       # thread.messages: the thread's own queue (nothing until a thread's queue is made: R5; THR-T4)
    thread_waiting_for::Union{Nothing, thread_wait_for{T}}      # thread.waiting_for: the thread_wait/2 data (nothing until made: `ensure_waiting_for`; THR-A26)
    thread_local_definitions::Union{Nothing, definition_chain{definition{T}}}   # thread.local_definitions: the chain of the definitions this thread localised (THR-T14)
    thread_exit_requested::Int                                  # thread.exit_requested: 0, EXIT_REQ_PROCESS or EXIT_REQ_THREAD (TRACE1A: `exitFromDebugger`)
    trace_find::Union{Nothing, find_data{T}}                    # trace.find: the tracer's `/` search (nothing: NULL; TRACE1B)
    debugstatus_retryFrame::Int                                 # _debugstatus.retryFrame: the frame (an index) the tracer's `r` asked to retry, 0 = none (TRACE1C: `traceAction`)
    fli_unwind_hooks::Vector{Function}                          # fli (pl-fli.c:5451-5452): the PL_abort_hook() functions, oldest first (FLIGAP1; DIVERGES: a vector, not a linked list)
    clauses_erased_skipped::Int64                               # clauses.erased_skipped: # erased clauses skipped by a clause search (pl-global.h; S99-CGC)
    clauses_cgc_inferences::Int64                               # clauses.cgc_inferences: inferences at the last CGC consideration (pl-global.h; S99-CGC)
    signal_current::Int                                         # signal.current: the signal a handler runs for, 0 = none (pl-global.h; S13SIG2: `dispatch_signal`)
    signal_is_sync::Bool                                        # signal.is_sync: that signal is handled synchronously (pl-global.h; S13SIG2)
    thread_creator::Union{Nothing, PL_thread_info{T}}           # thread.creator: the record of the thread that made this one (S13THX)
    child_cputime::Float64                                      # thread.child_cputime: CPU time of completed children (pl-global.h:884; S13THRC)
    child_inferences::Int64                                     # thread.child_inferences: inferences of joined children (S13THX)
    @atomic atoms_unregistering::UInt64                         # atoms.unregistering: See PL_unregister_atom(), 0 = none (S13AGC1); its owner writes, the collector reads
    @atomic volatile_functor::UInt64                            # atoms.volatile_functor: See lookupVolatileFunctor(), 0 = none (SYNC: 10.1.21)
    # SYNC: 11.1.0 77c3148da ff01f74d8: the hazards of module and procedure GC; their owner writes, the collector reads
    @atomic hazard::Union{Nothing, module_t{T}}                 # modules.hazard: See resolveVolatileModule()
    @atomic volatile_procedure::Union{Nothing, Procedure{T}}    # atoms.volatile_procedure: See resolveVolatileProcedure()
    @atomic functor_hide::UInt32                                # atoms.functor_hide: See startHideFunctors(); odd while functors are hidden (SYNC: 10.1.21)
    atom_words_generation::Int                                  # `atoms.freed_generation` when `atom_words` was last emptied (S13AGM3)
    atoms_gc_active::Bool                                       # atoms.gc_active: Thread is running atom-gc (S13G1A)
    const atoms_reserved::atoms_reserved                        # atoms.reserved: See reserveAtom() (S13RESATOM)
    const atoms_local::atoms_local                              # atoms.local: See "THREAD-LOCAL BLOBS" of pl-atom.jl (SYNC: 10.1.21)
    const clauses_local::clauses_local{ClauseRef{T}}                          # clauses.local: See localClauseGC() (SYNC: 10.1.21)
    @atomic magic::UInt64                                       # magic: LD_MAGIC while the engine is valid, 0 before its thread starts and once it ends (S13THRC; atomic: other threads read it)
    read_terms::Vector{Tuple{Int, Vector{UInt64}}}              # the term stacks of the reads that run, innermost last, each with its read's `exception` term reference (S13AGM6: `register_term_stack!`)
    const ssl_errors::ssl_error_queue                           # libcrypto's error queue of this engine while other code runs on its OS thread (S13THIN12: `ssl_own_errors`)
    last_turn::UInt64                                           # ORIGINAL (S13HALT2): `_uv_hrtime()` when the engine last let another task have its Julia thread (`thread_turn_due`)
end

# ORIGINAL: see `thread_state.host_engines`. The entries of engines that are gone are dropped here too: a host that never collects atoms
# must not fill the list.
"Enter `ld`, which the host made for `gd`, in the list of such engines."
function _note_host_engine!(gd::PL_global_data{T}, ld::PL_local_data{T})::Nothing where {T}
    ts = gd.thread
    lock(ts.gced_lock)
    try
        filter!(w -> w.value !== nothing, ts.host_engines)
        push!(ts.host_engines, WeakRef(ld))
    finally
        unlock(ts.gced_lock)
    end
    return nothing
end

# ORIGINAL: see `thread_state.host_engines`. The answer holds the engines: none goes while the caller works on them.
"The engines the host made for `gd` that still exist, oldest first; the entries of the others are dropped."
function _host_engines(gd::PL_global_data{T})::Vector{PL_local_data{T}} where {T}
    ts = gd.thread
    engines = PL_local_data{T}[]
    lock(ts.gced_lock)
    try
        for w in ts.host_engines
            e = w.value                             # read once: Julia's GC may clear it
            e === nothing || push!(engines, e::PL_local_data{T})
        end
        filter!(w -> w.value !== nothing, ts.host_engines)
    finally
        unlock(ts.gced_lock)
    end
    return engines
end

# `encoding` is `initCharTypes`'s (setupProlog, pl-setup.c:118), the locale's; the engine that boots a template passes
# UTF-8 (`boot_global_data`): the boot files are UTF-8 text, and what is built from them does not depend on the locale.
function PL_local_data{T}(
    gd::PL_global_data{T}, encoding::IOENC=process_encoding()
) where {T}
    ld = _bare_local_data(gd)
    ld.encoding = encoding  # initEncoding: before the streams are opened
    _TLD_set_main!(gd, ld)  # initPrologThreads (pl-thread.c:1022): the task that makes the engine of thread 1 is the main thread
    _note_host_engine!(gd, ld)      # its stacks are made: an atom collection may read them from now on
    initTracer(ld)          # setupProlog (pl-setup.c:170): leashing and visible ports; before initIO, as in the C
    dl = gd.locale.default_locale   # initLocale (pl-setup.c:176): LD->locale.current = acquireLocale(def)
    dl === nothing || (ld.locale_current = acquireLocale(dl))
    initIO(ld)              # Suser_input, Suser_output, Suser_error, Scurin, Scurout: open when the engine exists (pl-file.c initIO)
    return ld
end

# ORIGINAL: `PL_local_data{T}(gd)` without `initIO`: the engine `setupProlog` makes for its own use (a record for a flag)
# while the database is not yet a template; they open no stream, so the template's stream table stays
# empty (src/gd_template.jl `_copy_stream_free`). Every other engine is made by `PL_local_data{T}(gd)`.
function _bare_local_data(gd::PL_global_data{T}) where {T}
    e = mk_expr(T, T[])                         # any term: the idle placeholders' (index context, …)
    ld = PL_local_data{T}(
        definition_refs{T}(), ReentrantLock(), UInt64[],            # predicate_references, scan_lock, trail
        UInt64[], 0, T[], Int[], Int[], 0,                          # gstack, gTop, vtable, vbox, vblob, gblob
        gd.atoms, Dict{UInt64, UInt64}(), gd.atom_symbols,       # GD->atoms: the database's
        gd.functors, gd.atom_dexpr, gd.functor_dot2, gd.atom_nil_w,   # GD->functors (L1c); ATOM_nil (L1c-6)
        _int_word_keys(T),                      # int_word_keys (L1d step 4)
        0,                                      # cold_imports: no import yet
        0,                                      # mark_bar: gTop, set by emptyStacks!
        0,                                      # gen_bar: gTop, set by emptyStacks!
        OCCURS_CHECK_FALSE,
        false,                                  # prolog_flag.incomparable_error: the flag's default is `arbitrary`
        UInt32(0x0081),                         # FLT_ROUND_NEAREST|FLT_UNDERFLOW (initArith)
        typemax(UInt64), mk_sym(T, :error),     # max_rational_size, its action (initArith: unlimited, ATOM_error)
        typemax(UInt64),                        # gmp.max_integer_size (unlimited)
        number[], 0, Int[],
        cell_agendaLR(0, 0, 0, 0, NTuple{4, Int}[]),               # do_unify_cells (L1c-4)
        cell_agendaLR(0, 0, 0, 0, NTuple{4, Int}[]),               # compare on cells (L1d)
        cell_agendaLR(0, 0, 0, 0, NTuple{4, Int}[]), Int[],        # the occurs check on cells (L1d)
        cell_agendaLR(0, 0, 0, 0, NTuple{4, Int}[]), NTuple{3, Int}[],   # is_acyclic on cells (L1d)
        Int[], word[],                                             # (the cycle links' cells and words)
        cell_agenda(0, 0, NTuple{2, Int}[]), Bool[], Int[],      # the walks on cells (L1d step 5)
        UInt8[], Int[], Int[], cell_agendaLRD(0, 0, 0, 0, 0, NTuple{5, Int}[]),   # copy_term on cells (L1d step 6)
        Int32[], vt_node[], vt_pairs(0, 0, 0, 0, NTuple{4, Int}[]),        # =@= on cells (L1d step 8a)
        UInt32[],                                                  # random/1's state: gmp_randstate_t (arith-c)
        0,                                                         # frozen_bar (e5)
        # idle until a search resets it (`_index_context!`): any predicate will do
        index_context{T}(
            gen_t(0),
            Definition{T}(
                UInt64(0), 0, ClauseList{T}(), UInt64(0), e, code[], ClauseRef{T}[],
                PL_code_data(
                    code[], code[], code[], code[], code[], code[], code[], code[], code[],
                    code[], ReentrantLock()
                ), 0, 0,
                0
            ),
            nothing,
            0,
            _TOP_POSITION,
            false,
            GEN_INVALID,
            nothing,
            gd.clause_index
        ),
        word[], T[], 0, 0, STACK_LIMIT_DEFAULT, 0, 0, 0, 0, 0, 0, 0, localFrame{T}[], 0,
        choice{T}[], 0,
        fliFrame[],
        0,
        0, 0,
        0, Code{T}(code[], T[], 0),
        queryFrame{T}[], 0, 0,
        Vector{argstack_entry{T}}(undef, 64), 0,
        0, 0, 0, 0, 0, 0, 0,
        0, 0, 0,                                # attvar: head, tail (set by emptyStacks!), attvars: none
        0,                                      # attvar.call_residue_vars_count (AV9)
        Int32(0),                               # alerted: nothing
        # slow_unify: `updateAlerted`'s value for the copied flag mask and occurs_check false (pl-thread.c:7002 runs it on a new engine)
        (gd.prolog_flag.mask & prologFlagMask(PLFLAG_VMI_BUILTIN)) == 0,
        DEPTH_NO_LIMIT, 0,                      # depth_info: limit (pl-setup.c: DEPTH_NO_LIMIT), reached
        0,                                      # trace.yield.port: NO_PORT
        0, false,                               # trace.yield: resume_action (PL_TRACE_ACTION_NONE), nodebug
        false, ClauseChoice{T}(nothing, word(0)),   # trace.yield.redo: is_jump, chp
        0, nothing, false,                      # trace.yield.exception: catchfr_ref, outofstack, start_tracer
        INFERENCE_NO_LIMIT,                     # inference_limit.limit (pl-setup.c: INFERENCE_NO_LIMIT)
        0, 0, 0,                                # tmp: set by emptyStacks!
        false, false, 0,                        # exception.processing, in_hook, fr_rewritten
        newFliBuffers(),                        # fli: no string buffer made
        0, UInt64(0),                           # yield: frequency 0 (no heartbeat), fired
        nothing, false, false, 0,               # outofstack, unusable, trim_stack_requested, fast_condition
        Int[0, 0], Ref(0),                      # sort_culprit, sort_err (CMPEX_EQUAL = 0)
        ClauseChoice{T}(nothing, word(0)), e,
        gd,                                     # GD: the engine's database (PL_open_query sets it again)
        source_location{T}(nothing, IOPOS()),
        AbstractReadData{T}[],                  # spare_reads: none
        SINGLETON_CHECK | SEMSINGLETON_CHECK | DISCONTIGUOUS_STYLE | NOEFFECT_CHECK,  # pl-init.c:1663
        2,                                      # modules.source: user (the module table's 2nd)
        2,                                      # modules.typein: user (the module table's 2nd)
        Tuple{Symbol, T}[],
        Union{Nothing, IOSTREAM}[nothing, nothing, nothing, nothing, nothing, nothing],
        Union{Nothing, IOSTREAM}[nothing, nothing, nothing],    # S__iob: `initIO` fills it
        false,                                  # IO_initialised: `initIO` sets it (`PL_local_data{T}(gd)`)
        0,                                      # stream_type_check: loose (ST_LOOSE)
        0,                                      # portray_nesting: no portray call running
        0,                                      # no numbervars frame
        0x2,                                    # unknown_option: ignore (OPT_UNKNOWN_IGNORE)
        0x040,                                  # write_attributes: ignore (PL_WRT_ATTVAR_IGNORE)
        ENC_UTF8,                               # encoding: `PL_local_data{T}(gd)` or `copy_local_data` sets it (pl-ctype.c initEncoding)
        S_UATOMS_ACCEPT,                        # unicode_atoms: the flag's default `accept`
        findall_bag{T}[],                       # bags: none (pl-bag.c: `LD->bags` is NULL)
        counting_mutex("findall_bags"),         # bags->mutex (pl-bag.c simpleMutexInit)
        0,                                      # fli.SP_state: 0 (pl-global.c: zero; FLI-API16)
        foreign_state_pool{between_state}(),    # between/3's states: none
        foreign_state_pool{retract_context{T}}(),   # retract/1's states: none
        retract_context{T}(),                   # retract/1's first-call buffer
        foreign_state_pool{ClauseChoice{T}}(),  # clause/2's states: none
        foreign_state_pool{op_enum{T}}(),       # current_op/3's states: none
        gd.prolog_flag.mask,                    # prolog_flag.mask: the database's (pl-thread.c copies the creating thread's)
        nothing,                                # prolog_flag.table: NULL, made by register_local_flag
        nothing,                                # locale.current: NULL, set by PL_local_data{T}(gd) or copy_local_data!
        false,                                  # os.rand_initialised: the generator is not seeded (pl-os.c _PL_Random)
        foreign_state_pool{prolog_flag_enum}(),  # current_prolog_flag/2's states: none
        ld_statistics(),                        # statistics: no inference yet, started now (Y1)
        ld_profile{T}(),                        # profile: inactive, no node (pl-global.c: zero)
        ACCESS_LEVEL_USER,                      # access_level: `user` (pl-init.c:1666 sets it after the boot; swipl starts `system`, LB3's path)
        foreign_state_pool{module_enum}(),      # '$current_module'/2's states: none
        foreign_state_pool{table_walk}(),       # current_flag/1's states: none (S13ORDER2)
        Dict{UInt64, UInt64}(),                 # gvar.nb_vars: no global variable (pl-gvar.c: NULL)
        0,                                      # gvar.grefs: none
        foreign_state_pool{gvar_enum}(),        # nb_current/2's states: none
        foreign_state_pool{qprop_enum}(),       # message_queue_property/2's states: none
        foreign_state_pool{recorded_state{T}}(), # recorded/2,3's states: none
        foreign_state_pool{cur_pred_enum}(),    # '$c_current_predicate'/2's states: none
        foreign_state_pool{cur_enum{T}}(),      # current_predicate/1's states: none
        foreign_state_pool{uniname_iter}(),     # unicode_name/2's states: none
        input_context{T}[],                     # input_context_stack: empty (NULL)
        nothing,                                # qlf.write_state: NULL (a state file is written only after `$qlf_open`/`$open_wic`)
        nothing,                                # qlf.read_state: NULL (set by `getBlob` around a `load` hook)
        IOSTREAM[],                             # output_stack: no redirect (R2 O1B)
        mk_sym(T, Symbol("|: ")),               # prompt.current: ATOM_prompt (pl-file.c:536, initIO)
        nothing,                                # prompt.first: NULL_ATOM
        false,                                  # prompt.first_used
        UInt(0),                                # debugstatus.skiplevel: resetTracer (pl-trace.c:1888)
        false,                                  # debugstatus.tracing
        false,                                  # debugstatus.debugging
        false,                                  # debugstatus.showContext: zero (static LD)
        0,                                      # debugstatus.leashing: zero (static LD; initTracer or copy_local_data! sets it)
        0,                                      # debugstatus.visible: zero (static LD; as leashing)
        0,                                      # debugstatus.suspendTrace: zero (static LD; resetTracer sets it)
        nothing,                                # event.buffered: NULL
        0,                                      # event.delay_nesting
        nothing,                                # event.hook.onthreadexit: no listener yet (R2 EV1)
        false,                                  # prompt.next: false (pl-global.c: zero; set by set_stream's alias(user_input), R2 LB5b)
        definition{T}[],                        # autoload.nesting: NULL (R2 AUTOLOAD1 A2)
        nothing,                                # autoload.loop: NULL
        0,                                      # in_print_message: not inside printMessage() (pl-pro.c:82)
        0,                                      # reload.nesting
        GEN_INVALID,                            # reload.generation: this thread reloads no file
        -1,                                     # break_level: no toplevel runs (pl-setup.c:199)
        ld_tabling{T}(),                        # tabling: no component, no pool; the restraints at initTabling's defaults (TAB1 TB0)
        TABLE_COMPILE_THRESHOLD,                # table_flags.compile_threshold (pl-prologflag.c:2587)
        0,                                      # table_flags.drop_intermediate (pl-prologflag.c:2589)
        foreign_state_pool{trie_gen_state{T}}(), # trie_gen/2,3's states: none (TR2)
        false,                                  # trie_gen_force_epoch: off (TR2)
        ld_transaction{T}(),                    # transaction: none; gen_base GEN_INFINITE (pl-setup.c:204; TX1a)
        foreign_state_pool{tr_enum{T}}(),       # current_transaction/1's states: none (TX1d)
        0,                                      # undo.undo_list: set by emptyStacks! (TX1e)
        UInt64[],                               # undo.scheduled: none (TX1e)
        0,                                      # undo.running: no undo goal runs (TX1e)
        ld_coverage{T}(),                       # coverage: no data, not active (pl-global.c: zero)
        false,                                  # gc_force: off (G1-2)
        Symbol[],                               # gc_safe_hits: none (G1-2)
        ld_gc(),                                # gc: nothing collected, policies at init_stack's (G1-1)
        nothing,                                # comp_buffers: made at the first compilation
        nothing,                                # rec_buffers: made at the first record
        nothing,                                # rec_copy: made at the first copy of a record
        T[],                                    # no_values
        pl_shift_status_t(),                    # shift_status: nothing shifted (G1-1)
        0,                                      # trail_size: set by allocStacks! (G1, D-0966)
        0,                                      # global_size: set by allocStacks! (G1-D)
        0,                                      # critical: zero (pl-setup.c:109; THR-T1)
        0,                                      # thread.alert.type: nothing (THR-T1)
        nothing,                                # thread.alert.obj: none (THR-T1)
        nothing,                                # thread.sig_head: no queued signal (THR-T1)
        nothing,                                # thread.sig_tail (THR-T1)
        gd.thread.infos[1]::PL_thread_info{T},  # thread.info: the main thread's record (`initPrologThreads!`, made with the database; THR-T2)
        nothing,                                # thread.messages: none yet (THR-T4: `get_message_queue_unlocked` reads it; the creators are R5's)
        nothing,                                # thread.waiting_for: none yet (THR-A26: `ensure_waiting_for` makes it)
        nothing,                                # thread.local_definitions: none yet (THR-T14: `registerLocalDefinition` pushes)
        0,                                      # thread.exit_requested: not requested (TRACE1A; pl-global.c: zero)
        nothing,                                # trace.find: no search specification yet (TRACE1B; pl-global.c: zero)
        0,                                      # _debugstatus.retryFrame: no frame to retry (TRACE1C; pl-global.c: zero)
        Function[],                             # fli (pl-fli.c:5451): no unwind hook (FLIGAP1)
        0,                                      # clauses.erased_skipped: no erased clause skipped yet (S99-CGC)
        0,                                      # clauses.cgc_inferences: no consideration yet (S99-CGC)
        0,                                      # signal.current: no signal is being handled (S13SIG2; pl-global.c: zero)
        false,                                  # signal.is_sync (S13SIG2; pl-global.c: zero)
        nothing,                                # thread.creator: none (S13THX)
        0.0,                                    # thread.child_cputime: no joined child (S13THRC)
        0,                                      # thread.child_inferences: no joined child (S13THX)
        UInt64(0),                              # atoms.unregistering: none (S13AGC1)
        UInt64(0),                              # atoms.volatile_functor: none (SYNC: 10.1.21)
        nothing,                                # modules.hazard: none (SYNC: 11.1.0 77c3148da)
        nothing,                                # atoms.volatile_procedure: none (SYNC: 11.1.0 ff01f74d8)
        UInt32(0),                              # atoms.functor_hide: nothing is hidden (SYNC: 10.1.21)
        (@atomic gd.atoms.freed_generation),    # atom_words_generation: the cache is empty (S13AGM3)
        false,                                  # atoms.gc_active: no collection runs when the table is made
        atoms_reserved(),                       # atoms.reserved: no slot reserved (S13RESATOM; pl-global.c: zero)
        atoms_local(),                          # atoms.local: no chunk, no local atom (SYNC: 10.1.21)
        clauses_local{ClauseRef{T}}(),          # clauses.local: nothing erased, no threshold yet (SYNC: 10.1.21)
        LD_MAGIC,                               # magic: valid (setupProlog); `alloc_thread` clears it (S13THRC)
        Tuple{Int, Vector{UInt64}}[],           # read_terms: no read runs (S13AGM6)
        ssl_error_queue(),                      # ssl_errors: no error, and no OS thread's queue is this engine's (S13THIN12)
        UInt64(0)                               # last_turn: none yet, so the first is due at once (S13HALT2)
    )
    allocStacks!(ld)                            # the initial local stack, its spare reserved
    emptyStacks!(ld)
    initTabling!(ld)                            # the restraints at their defaults (pl-tabling.c initTabling; TAB1 TB0)
    return ld
end

# ORIGINAL (R2 LB4 b2, the printing trap): a compact `show` for the database and the engine, NOT a port
# (upstream's structs have no printer). Julia's default `show` walks every reachable field, and a booted
# database reaches the boot files' whole graph: a failing `@test` whose value reached one printed it for
# over an hour (test_load and test_qlf, 2026-11-02). These print a few scalar fields and follow no
# reference; nothing reads their text, so no behaviour changes. The same for `procedure`, `definition`
# and `sourceFile` (src/pl-incl.jl).
function Base.show(io::IO, gd::PL_global_data{T}) where {T}
    print(io, "PL_global_data{", T, "}(modules=", length(gd.modules.modules))
    print(
        io,
        ", files=",
        length(gd.files_array),
        ", generation=",
        (@atomic :acquire gd._generation)
    )
    print(io, ", bootsession=", gd.bootsession, ")")
    return nothing
end

# ORIGINAL (R2 LB4 b2): see `show(::IO, ::PL_global_data)` above.
function Base.show(io::IO, ld::PL_local_data{T}) where {T}
    print(io, "PL_local_data{", T, "}(gTop=", ld.gTop, ", lTop=", ld.lTop)
    print(io, ", trail=", length(ld.trail), ")")
    return nothing
end

# PORT: pl-incl.h SYSTEM_MODE
# (pl-incl.h:2973)
# DIVERGES: a function of the local data.
"Whether the engine is in system mode: `LD->prolog_flag.access_level == ACCESS_LEVEL_SYSTEM` (pl-incl.h)."
SYSTEM_MODE(ld::PL_local_data{T}) where {T} =
    ld.prolog_flag_access_level == ACCESS_LEVEL_SYSTEM

# setAccessLevel (swipl-devel pl-init.c; called at pl-init.c:1614, :1666 and by pl-prologflag.c setAccessLevelFromAtom :707) is
# `setAccessLevel` of src/pl-pro.jl, which answers the old level; this form answers nothing, for the callers that do not use it.
"Set the engine's access level (`setAccessLevel(level)`)."
function setAccessLevel!(ld::PL_local_data{T}, level::Int) where {T}
    ld.prolog_flag_access_level = level
    return nothing
end

# setup:1600 `minlocal = 4*SIZEOF_WORD K`: the local stack a thread starts with, here in positions.
"The positions of a new local stack (pl-setup.c `allocStacks`'s `minlocal`, in words)."
const LOCAL_INITIAL = 4096

# setup:1599/1605 `minglobal = 8*SIZEOF_WORD K`, `iglobal = nextStackSizeAbove(minglobal-1)`: 64 KB, here in words.
"The words of a new global stack (pl-setup.c `allocStacks`'s `iglobal`): a growth past it is a shift (G1)."
const GLOBAL_INITIAL = 8192

# setup:1601/1604 `mintrail = 4*SIZEOF_WORD K`, `itrail = nextStackSizeAbove(mintrail-1)`: 32 KB, here in entries.
"The entries of a new trail (pl-setup.c `allocStacks`'s `itrail`): the modelled `trail_size` starts here (G1)."
const TRAIL_INITIAL = 4096

# ORIGINAL: the sum of the three sizes above. `allocStacks` makes them whatever the limit is (pl-setup.c:1597-1639), and only a growth looks
# at the limit (pl-gc.c `grow_stacks`), so a thread with a smaller `stack_limit` runs in them.
"The words the three stacks of a new thread hold, which no `stack_limit` takes away (pl-setup.c `allocStacks`)."
const STACKS_INITIAL = LOCAL_INITIAL + GLOBAL_INITIAL + TRAIL_INITIAL

# The `stack_limit` flag's default, 1 GiB (swipl 10.1.16: `1073741824`), here in positions.
"The default `stacks_limit`, in positions: `stack_limit`'s default of 1 GiB, in words."
const STACK_LIMIT_DEFAULT = (1 << 30) ÷ 8
