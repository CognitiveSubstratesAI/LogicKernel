# UPSTREAM: swipl-devel packages/clib/process.c @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13CPROC (packages/clib/process.c): the foreign half of library(process): process_create/2, process_wait/3,
# process_kill/2, process_group_kill/2 and process_set_method/1, registered by `install_process` when
# `use_foreign_library(foreign(process))` runs through `call_shared_object_function/2` (src/pl-load.jl).
#
# DIVERGES (named once here, cited by the functions):
#   (1) this file is the POSIX half of process.c; the `__WINDOWS__` branches are process-win.jl, called behind `Sys.iswindows()`;
#   (2) the predicates use the `PL_FA_VARARGS` convention (`t0, ac, ctx`) where upstream registers flags 0;
#   (3) the library is reached by the static-extension route, not by a shared object;
#   (4) `do_create_process_fork` starts the child with `posix_spawn`: the kernel runs in a Julia process with several
#       threads, so no code of ours can run between fork and exec. What upstream's child does there is a spawn
#       attribute or a file action: `chdir` is `posix_spawn_file_actions_addchdir_np`, `setsid` is
#       `POSIX_SPAWN_SETSID`, the `dup2`s are `adddup2`; `adopt_ctty` opens the terminal on the standard input of a
#       new session, which makes it the controlling terminal (upstream: `setsid` and `TIOCSCTTY`; here the
#       descriptor is a new opening, and a terminal that cannot be opened fails the start); a child that upstream
#       ends with `perror` and `exit(1)` is `_failed_child`; `fork` and `vfork` are the same;
#       `blockSignal` and `restoreSignals` around the fork are `posix_spawn`'s own and its attribute's mask. Upstream
#       itself takes `posix_spawn` where `can_spawn` holds: there a program that cannot be started is an error of the call,
#       and no `_failed_child`;
#       `prctl(PR_SET_PDEATHSIG)` cannot be asked for from outside the child: upstream's list for systems without
#       it is used (`register_process`), which ends the children when the database halts, not when the host
#       process dies in another way;
#   (5) the child starts with an empty signal mask (Julia's threads block signals; a child would inherit that);
#   (6) without `env`/`environment` options the child gets the process environment, as upstream's fork route;
#   (7) a `detached(true)` child that nothing waits for is reaped by the next `process_create` (upstream: a double
#       fork leaves it to init);
#   (8) the constants of <fcntl.h>, <spawn.h>, <sys/wait.h> are glibc's values for Linux.
# Julia's runtime (libuv) waits only for the processes it started itself (`uv__wait_children` asks for the pid of each of its own
# handles), so it does not reap our children: `posix_spawn` starts them here and only `_waitpid` below collects them.
# NOT PORTED: `free_options` and `free_ecbuf`, which only free the strings and buffers of a `p_options`: Julia's collector does.

# PORT: process.c std_type as std_std
"The type of a standard stream of the child (`std_type`)."
const std_std = 0
const std_null = 1
const std_pipe = 2
const std_stream = 3

# PORT: process.c create_method as PCREATE_SPAWN
"How `process_create/3` starts the child (`create_method`)."
const PCREATE_SPAWN = 0
const PCREATE_VFORK = 1
const PCREATE_FORK = 2

# PORT: process.c create_process_method
# The method `process_set_method/1` chose.
const create_process_method = Ref{Int}(PCREATE_SPAWN)

# ORIGINAL (S13CPROC): the fire-and-forget children not yet reaped (DIVERGES (7)).
# Pids of `detached(true)` children that no one waits for.
const _PROCESS_DETACHED = Cint[]
# The lock of `_PROCESS_DETACHED`.
const _PROCESS_DETACHED_LOCK = ReentrantLock()

# PORT: process.c posix_process
# DIVERGES: `gd` names the database that started the child (upstream: one database per process, a list of its own).
"A child to end when its database halts (`posix_process`)."
struct posix_process
    pid::Cint
    gd::Ptr{Cvoid}
end

# PORT: process.c processes
# The running children that are not `detached(true)`.
const processes = posix_process[]
# The lock of `processes` (process.c `mutex`).
const _PROCESSES_LOCK = ReentrantLock()

const _PROC_WNOHANG = Cint(1)
const _PROC_EINTR = 4
const _PROC_EPERM = 1
const _PROC_X_OK = Cint(1)
const _PROC_O_DIRECTORY = Cint(os_number_ex(:O_DIRECTORY))
const _PROC_O_PATH = Cint(something(os_number(:O_PATH), os_number(:O_EXEC)))  # macOS: `O_SEARCH`
const _PROC_O_CLOEXEC = Cint(os_number_ex(:O_CLOEXEC))
const _PROC_O_RDONLY = Cint(0)
const _PROC_O_WRONLY = Cint(1)
const _PROC_SPAWN_SETSIGMASK = Cshort(0x08)
const _PROC_SPAWN_SETSID = Cshort(os_number_ex(:POSIX_SPAWN_SETSID))

# ── admin ─────────────────────────────────────────────────────────────────────────────────────────

# PORT: process.c p_stream
# DIVERGES: `term` 0 is "no term"; the two pipe ends are two fields.
"One standard stream of the child (`p_stream`)."
mutable struct p_stream
    term::Int                           # P in pipe(P)
    type::Int                           # std_std, std_null, std_pipe or std_stream
    encoding::IOENC
    fd0::Cint
    fd1::Cint
    cloexec::Bool
    h0::Ptr{Cvoid}                      # Windows: the `HANDLE fd[2]`
    h1::Ptr{Cvoid}
end
p_stream() = p_stream(0, std_std, ENC_UNKNOWN, Cint(-1), Cint(-1), false, C_NULL, C_NULL)

# PORT: process.c p_options
# DIVERGES: the C strings are byte vectors closed by a NUL; `envbuf` is the vector of `Name=Value` entries and
# `envp` is `nothing` (NULL) or the entries of the new environment; `window` is ignored off Windows.
"The options of one `process_create/3` call (`p_options`)."
mutable struct p_options{T}
    exe_name::Union{Nothing, T}
    exe::Vector{UInt8}
    argv::Vector{Vector{UInt8}}
    cwd::Union{Nothing, Vector{UInt8}}
    envbuf::Vector{Vector{UInt8}}
    envp::Union{Nothing, Vector{Vector{UInt8}}}
    pid::Int                            # term reference of process(PID), 0: none
    pipes::Int
    streams::Vector{p_stream}
    detached::Bool
    window::Union{Nothing, Bool}        # `nothing`: MAYBE
    priority::Int
    cmdline::Vector{UInt16}             # Windows: the command line, empty for NULL
end
function p_options{T}() where {T}
    return p_options{T}(
        nothing, UInt8[], Vector{UInt8}[], nothing, Vector{UInt8}[], nothing, 0, 0,
        [p_stream(), p_stream(), p_stream()], false, nothing, 255, UInt16[]
    )
end

# PORT: process.c fire_and_forget
"True when the child is started and never looked at again (process.c)."
function fire_and_forget(info::p_options{T})::Bool where {T}
    return info.detached && info.pid == 0 && info.pipes == 0
end

# ── environment parsing ───────────────────────────────────────────────────────────────────────────

# PORT: process.c get_echars_arg_ex
# DIVERGES: the two out-arguments are the result, a copy of the bytes; false is `nothing`.
# SYNC: 11.1.0 (packages-clib ed3593e: a 0 code is the kernel's error)
"The text of argument `i` of `from`, without a zero code, or `nothing` (process.c)."
function get_echars_arg_ex(
    ld::PL_local_data{T}, i::Int, from::term_t, arg::term_t
)::Union{Nothing, Vector{UInt8}} where {T}
    PL_get_arg(ld, i, from, arg) || return nothing
    r = PL_get_chars(ld, arg, UInt32(CVT_ATOMIC | CVT_EXCEPTION | REP_FN))
    r === nothing && return nothing
    return copy(r)
end

# ORIGINAL (S13CPROC): the length of the name of an entry, the part before `=`.
"The number of bytes of the entry `e` before its `=`, or -1 when it has none."
function _env_name_length(e::Vector{UInt8})::Int
    i = findfirst(==(UInt8('=')), e)
    return i === nothing ? -1 : i - 1
end

# PORT: process.c already_in_env
# DIVERGES: `env` is the vector of entries, of which the first `count` are tested.
"Whether one of the first `count` entries of `env` has the name of `e` (process.c)."
function already_in_env(env::Vector{Vector{UInt8}}, count::Int, e::Vector{UInt8})::Bool
    len = _env_name_length(e)
    len < 0 && return false
    for i in 1:count
        o = env[i]
        _env_name_length(o) == len && view(o, 1:len) == view(e, 1:len) && return true
    end
    return false
end

# ORIGINAL (S13CPROC): the C's `extern char **environ`.
"A copy of the entries of the process environment."
function _process_environ()::Vector{Vector{UInt8}}
    @static if Sys.iswindows()                          # GetEnvironmentStringsW
        return _win_environ()
    end
    out = Vector{UInt8}[]
    e = unsafe_load(cglobal(:environ, Ptr{Ptr{UInt8}}))
    e == C_NULL && return out
    i = 1
    while true
        p = unsafe_load(e, i)
        p == C_NULL && break
        n = Int(ccall(:strlen, Csize_t, (Ptr{UInt8},), p))
        push!(out, unsafe_wrap(Array, p, n; own=false)[1:n])
        i += 1
    end
    return out
end

# PORT: process.c add_ecbuf
# DIVERGES: `data` is one whole `Name=Value` entry, a vector of its own, where upstream adds its parts and a NUL to one block.
"Add an entry to the environment buffer (process.c)."
function add_ecbuf(b::Vector{Vector{UInt8}}, data::Vector{UInt8})::Bool
    push!(b, data)
    return true
end

# PORT: process.c parse_environment
# DIVERGES: the entries are vectors (no NUL-separated buffer, no pointers into it).
"Read `env(List)` (`pass` false) or `environment(List)` (`pass` true) into `info` (process.c)."
function parse_environment(
    ld::PL_local_data{T}, t::term_t, info::p_options{T}, pass::Bool
)::Bool where {T}
    tail = PL_copy_term_ref(ld, t)
    head = PL_new_term_ref(ld)
    tmp = PL_new_term_ref(ld)
    eb = info.envbuf
    count = 0
    isempty(eb) || return PL_error(
        ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :redefine), mk_sym(T, :environment), t
    )
    while PL_get_list(ld, tail, head, tail)
        PL_is_functor(ld, head, mk_sym(T, :(=)), 2) ||
            return PL_type_error(ld, "environment_variable", head)
        s = get_echars_arg_ex(ld, 1, head, tmp)
        s === nothing && return false
        v = get_echars_arg_ex(ld, 2, head, tmp)
        v === nothing && return false
        add_ecbuf(eb, vcat(s, UInt8('='), v))
        count += 1
    end
    PL_get_nil_ex(ld, tail) || return false
    pass && count == 0 && return true                   # environment([]) is a no-op
    if pass
        count0 = count
        for e in _process_environ()
            already_in_env(eb, count0, e) || add_ecbuf(eb, e)
        end
    end
    info.envp = eb
    return true
end

# ── options ───────────────────────────────────────────────────────────────────────────────────────

# ORIGINAL (S13CPROC): the C compares atoms with its `ATOM_*` handles.
# By the text, as pl-tai.jl's `_atom_is`: `T` is the atom's own type, which need not be a term type.
"Whether the atom `a` is `name`."
_proc_atom_is(a::T, name::Symbol) where {T} =
    (!is_blob(a) && sym_text(a) == String(name))::Bool

# PORT: process.c get_type
# DIVERGES: the out-argument is the result; false is `nothing`.
"The encoding `type(text)` or `type(binary)` names (process.c)."
function get_type(ld::PL_local_data{T}, head::term_t)::Union{Nothing, IOENC} where {T}
    a = PL_get_atom_ex(ld, head)
    a === nothing && return nothing
    _proc_atom_is(a, :text) && return ENC_ANSI
    _proc_atom_is(a, :binary) && return ENC_OCTET
    PL_domain_error(ld, "stream_type", head)
    return nothing
end

# PORT: process.c get_encoding
# DIVERGES: as get_type.
"The encoding `encoding(Name)` names (process.c)."
function get_encoding(ld::PL_local_data{T}, head::term_t)::Union{Nothing, IOENC} where {T}
    a = PL_get_atom_ex(ld, head)
    a === nothing && return nothing
    e = PL_atom_to_encoding(a)
    e != ENC_UNKNOWN && return e
    PL_domain_error(ld, "encoding", head)
    return nothing
end

# ORIGINAL (S13CPROC): upstream's `Sfileno(s)`; the kernel's file streams hold a Julia IO and no cached number
# (src/os/pl-stream.jl), so the descriptor is taken from the IO, and Julia's own output buffer is flushed first.
"The descriptor of the stream `s`, or -1."
function _process_fileno(ld::PL_local_data{T}, s::IOSTREAM)::Int where {T}
    fd = Sfileno(s)
    fd >= 0 && return fd
    h = s.handle
    if h isa Sjulia_io
        io = h.io
        if io isa IOStream
            (s.flags & SIO_OUTPUT) != 0 && flush(io)
            return Int(Base.cconvert(Cint, Base.fd(io)))
        elseif io isa Base.TTY || io isa Base.PipeEndpoint
            return Int(Base.cconvert(Cint, Base._fd(io)))
        end
    end
    return _std_fileno(ld, s)
end

# PORT: process.c get_stream
# DIVERGES: the compared terms start at the first stream that has one (upstream compares the term reference 0 of a
# stream that is not a pipe).
"Read the specification `t` of the child's stream `which` (1: stdin) into `stream` (process.c)."
function get_stream(
    ld::PL_local_data{T}, t::term_t, info::p_options{T}, stream::p_stream, which::Int
)::Bool where {T}
    a = PL_get_atom(ld, t)
    if a !== nothing
        if _proc_atom_is(a, :null)
            stream.type = std_null
            return true
        elseif _proc_atom_is(a, :std)
            stream.type = std_std
            return true
        end
        return PL_domain_error(ld, "process_stream", t)
    end
    pipe = mk_sym(T, :pipe)
    if PL_is_functor(ld, t, pipe, 1) || PL_is_functor(ld, t, pipe, 2)
        stream.term = PL_new_term_ref(ld)
        stream.encoding = ENC_ANSI
        PL_get_arg(ld, 1, t, stream.term) || return false
        if !PL_is_variable(ld, stream.term)
            found = false
            for i in 1:info.pipes
                other = info.streams[i].term
                if other != 0 && PL_compare(ld, other, t) == 0
                    found = true
                    break
                end
            end
            found || return PL_uninstantiation_error(ld, stream.term)
        end
        if PL_is_functor(ld, t, pipe, 2)
            tail = PL_new_term_ref(ld)
            head = PL_new_term_ref(ld)
            PL_get_arg(ld, 2, t, tail) || return false
            while PL_get_list_ex(ld, tail, head, tail)
                if PL_is_functor(ld, head, mk_sym(T, :type), 1)
                    PL_get_arg(ld, 1, head, head) || return false
                    e = get_type(ld, head)
                    e === nothing && return false
                    stream.encoding = e
                elseif PL_is_functor(ld, head, mk_sym(T, :encoding), 1)
                    PL_get_arg(ld, 1, head, head) || return false
                    e = get_encoding(ld, head)
                    e === nothing && return false
                    stream.encoding = e
                else
                    return PL_domain_error(ld, "pipe_option", head)
                end
            end
            PL_get_nil_ex(ld, tail) || return false
        end
        stream.type = std_pipe
        info.pipes += 1
        return true
    elseif PL_is_functor(ld, t, mk_sym(T, :stream), 1)
        stream.term = PL_new_term_ref(ld)
        PL_get_arg(ld, 1, t, stream.term) || return false
        s = PL_get_stream(ld, stream.term, which == 1 ? SIO_INPUT : SIO_OUTPUT)
        s === nothing && return false
        @static if Sys.iswindows()
            h = Swinhandle(s)
            h == C_NULL && return PL_domain_error(ld, "file_stream", stream.term)
            stream.type = std_stream
            stream.h0 = stream.h1 = h
            return true
        end
        fd = _process_fileno(ld, s)                          # no release here (process.c)
        fd >= 0 || return PL_domain_error(ld, "file_stream", stream.term)
        stream.type = std_stream
        stream.fd0 = stream.fd1 = Cint(fd)
        return true
    end
    return PL_type_error(ld, "process_stream", t)
end

# PORT: process.c process_options
"The options of `process_create/3`, in upstream's order."
const process_options = (
    PL_option_t(:stdin, OPT_TERM),
    PL_option_t(:stdout, OPT_TERM),
    PL_option_t(:stderr, OPT_TERM),
    PL_option_t(:process, OPT_TERM),
    PL_option_t(:detached, OPT_BOOL),
    PL_option_t(:cwd, OPT_TERM),
    PL_option_t(:window, OPT_BOOL),
    PL_option_t(:env, OPT_TERM),
    PL_option_t(:environment, OPT_TERM),
    PL_option_t(:priority, OPT_INT)
)

# PORT: process.c parse_options
"Read the option list of `process_create/3` into `info` (process.c)."
function parse_options(
    ld::PL_local_data{T}, options::term_t, info::p_options{T}
)::Bool where {T}
    values = PL_scan_options(
        ld, options, OPT_UNKNOWN_ERROR, "process_option", process_options
    )
    values === nothing && return false
    stdin_t, stdout_t, stderr_t, process_t = values[1], values[2], values[3], values[4]
    detached, cwd_t, window = values[5], values[6], values[7]
    env_t, environment_t, priority = values[8], values[9], values[10]
    detached isa Bool && (info.detached = detached)
    window isa Bool && (info.window = window)
    priority isa Int && (info.priority = priority)
    for (i, t) in ((1, stdin_t), (2, stdout_t), (3, stderr_t))
        if t isa Int
            get_stream(ld, t, info, info.streams[i], i) || return false
        end
    end
    process_t isa Int && (info.pid = PL_copy_term_ref(ld, process_t))
    if cwd_t isa Int
        cwd = PL_get_chars(
            ld, cwd_t, UInt32(CVT_ATOM | CVT_STRING | CVT_EXCEPTION | REP_FN)
        )
        cwd === nothing && return false
        info.cwd = vcat(cwd, 0x00)
    end
    env_t isa Int && !parse_environment(ld, env_t, info, false) && return false
    environment_t isa Int && !parse_environment(ld, environment_t, info, true) &&
        return false
    if info.priority != 255 && (info.priority < -20 || info.priority > 19)
        t = PL_new_term_ref(ld)
        return PL_unify_integer(ld, t, info.priority) &&
               PL_domain_error(ld, "priority_option", t)
    end
    return true
end

# PORT: process.c get_exe
# SYNC: 11.1.0 (packages-clib ed3593e)
"Take the program and its arguments from the compound `exe` (process.c)."
function get_exe(ld::PL_local_data{T}, exe::term_t, info::p_options{T})::Bool where {T}
    arg = PL_new_term_ref(ld)
    na = PL_get_name_arity(ld, exe)
    na === nothing && return PL_type_error(ld, "callable", exe)
    name, arity = na
    info.exe_name = name
    PL_put_atom(ld, arg, name)
    s = PL_get_chars(ld, arg, UInt32(CVT_ATOM | CVT_EXCEPTION | REP_FN))
    s === nothing && return false
    info.exe = vcat(s, 0x00)
    info.argv = Vector{UInt8}[info.exe]
    @static if Sys.iswindows()
        line = win_command_line(ld, exe, arity, _proc_units(info.exe))
        line === nothing && return false
        info.cmdline = line
        return true
    end
    for i in 1:arity
        PL_get_arg(ld, i, exe, arg) || return false
        a = PL_get_chars(ld, arg, UInt32(CVT_ATOMIC | CVT_EXCEPTION | REP_FN))
        a === nothing && return false
        push!(info.argv, vcat(a, 0x00))
    end
    return true
end

# ── process streams ───────────────────────────────────────────────────────────────────────────────

# PORT: process.c PROCESS_MAGIC
"The magic number of a live `process_context`."
const PROCESS_MAGIC = 0x29498001

# PORT: process.c process_context
# DIVERGES: `exe_name` is the atom itself; the context holds one reference on it until the child is waited for.
"The child that the pipes of a `process_create/3` without `process(PID)` wait for (`process_context`)."
mutable struct process_context{T}
    magic::Int
    pid::Cint
    open_mask::Int
    pipes::Vector{Cint}
    exe_name::T
    handle::Ptr{Cvoid}                  # Windows: the process
    console::Union{Nothing, IOSTREAM}   # Windows: the terminal whose console it holds
end

# PORT: process.c Sprocessfunctions as Sprocess_pipe
# DIVERGES: upstream's handle is the context pointer with the pipe number in its low bits; here a record holding
# both, with the engine that opened the pipes, from which `_callback_ld` finds that of the calling thread. The descriptor
# functions are `Sfilefunctions`' system calls (src/os/pl-stream.c Sread_file, Swrite_file, Sclose_file, Scontrol_file).
"One of the pipes of a `process_context`, as the functions of a stream."
struct Sprocess_pipe{T} <: AbstractSfilter
    pc::process_context{T}
    which::Int                          # 0: stdin, 1: stdout, 2: stderr
    ld::PL_local_data{T}
end

# PORT: process.c process_fd
# DIVERGES: the context is `p.pc`.
"The descriptor of the pipe `p`, or -1."
function process_fd(p::Sprocess_pipe{T})::Cint where {T}
    p.pc.magic == PROCESS_MAGIC && return p.pc.pipes[p.which + 1]
    return Cint(-1)
end

# PORT: process.c Sread_process as Sfilter_read
# DIVERGES: for a signal handler that raises, upstream sets `errno` to EPLEXCEPTION; here the exception is pending.
function Sfilter_read(
    p::Sprocess_pipe{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    fd = process_fd(p)
    ld = _callback_ld(_query_gd(p.ld), p.ld)
    while true
        # (the wait is `S__poll`'s, as `nbio_ready` of nonblockio.jl: the other tasks run, and a signal ends it)
        bytes = -1
        if fd >= 0 && S__poll(ld, nothing, fd, _POLLIN, -1) == S_SIGNALLED
            Libc.errno(_PROC_EINTR)
        else
            # bytes = read(fd, buf, size)
            bytes = GC.@preserve mem Int(
                @ccall gc_safe = true read(
                    fd::Cint, pointer(mem, from)::Ptr{UInt8}, size::Csize_t
                )::Cssize_t
            )
        end
        if bytes == -1 && Libc.errno() == _PROC_EINTR
            PL_handle_signals(ld) < 0 && return -1
            continue
        end
        return bytes
    end
end

# PORT: process.c Swrite_process as Sfilter_write
# DIVERGES: a write waits for room as `Sfilter_read` waits for bytes, and gives the pipe at most 4096 bytes (PIPE_BUF, what a pipe that has
# room takes without a wait); the caller (`S__flushbuf`) writes the rest, as after any short write(2).
function Sfilter_write(
    p::Sprocess_pipe{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    fd = process_fd(p)
    ld = _callback_ld(_query_gd(p.ld), p.ld)
    while true
        bytes = -1
        if fd >= 0 && S__poll(ld, nothing, fd, _POLLOUT, -1) == S_SIGNALLED
            Libc.errno(_PROC_EINTR)
        else
            # bytes = write(fd, buf, size)
            bytes = GC.@preserve mem Int(
                @ccall gc_safe = true write(
                    fd::Cint, pointer(mem, from)::Ptr{UInt8}, min(size, 4096)::Csize_t
                )::Cssize_t
            )
        end
        if bytes == -1 && Libc.errno() == _PROC_EINTR
            if PL_handle_signals(ld) < 0
                Libc.errno(EPLEXCEPTION)
                return -1
            end
            continue
        end
        return bytes
    end
end

# PORT: process.c Sclose_process as Sfilter_close
"Close the pipe; the last one waits for the child (process.c)."
function Sfilter_close(p::Sprocess_pipe{T})::Int where {T}
    fd = process_fd(p)
    if fd >= 0
        pc = p.pc
        rc = close_ok(fd)
        pc.open_mask &= ~(1 << p.which)
        if pc.open_mask == 0
            return wait_for_process(_callback_ld(_query_gd(p.ld), p.ld), pc) ? 0 : -1
        end
        return rc
    end
    return -1
end

# PORT: process.c Scontrol_process as Sfilter_control
function Sfilter_control(p::Sprocess_pipe{T}, action::Int, arg)::Int where {T}
    fd = process_fd(p)
    if action == SIO_GETFILENO && arg isa Base.RefValue{Int}
        arg[] = Int(fd)
        return 0
    elseif action == SIO_GETSIZE && arg isa Base.RefValue{Int}
        fd >= 0 || return -1                                    # fstat(fd, &buf)
        arg[] = Int(filesize(RawFD(fd)))
        return 0
    elseif action == SIO_SETENCODING || action == SIO_FLUSHOUTPUT
        return 0
    end
    return -1
end

# PORT: process.c open_process_pipe
"The stream of the parent's end `fdn` of the pipe of the child's stream `which` (0..2) (process.c)."
function open_process_pipe(
    ld::PL_local_data{T}, pc::process_context{T}, info::p_options{T}, which::Int, fdn::Int
)::IOSTREAM where {T}
    p = info.streams[which + 1]
    pc.open_mask |= (1 << which)
    pc.pipes[which + 1] = fdn == 0 ? p.fd0 : p.fd1
    flags = SIO_RECORDPOS | SIO_FBUF
    p.encoding != ENC_OCTET && (flags |= SIO_TEXT)
    flags |= which == 0 ? SIO_OUTPUT : SIO_INPUT
    s = Snew(Sprocess_pipe{T}(pc, which, ld), flags, Sfilterfunctions)
    s.encoding = p.encoding
    return s
end

# ── OS stuff ──────────────────────────────────────────────────────────────────────────────────────

# PORT: process.c kill_all_processes
# Before posix_init, whose `@cfunction` takes its address when posix_init is defined.
# DIVERGES: the children of the database `arg` only, and those that still are children: one that `wait/2` of
# library(unix) has reaped is not in the list's care any more. The host process goes on, so `_reap_detached` reaps them.
"Send SIGTERM to the children of the database that halts (process.c)."
function kill_all_processes(rc::Cint, arg::Ptr{Cvoid})::Cint
    lock(_PROCESSES_LOCK)
    try
        for pp in processes
            pp.gd == arg || continue
            _waitpid(pp.pid, _PROC_WNOHANG)[1] == 0 || continue
            ccall((:kill, LIBC), Cint, (Cint, Cint), pp.pid, Base.SIGTERM)  # kill(pp->pid, SIGTERM)
            lock(_PROCESS_DETACHED_LOCK)
            push!(_PROCESS_DETACHED, pp.pid)
            unlock(_PROCESS_DETACHED_LOCK)
        end
        filter!(pp -> pp.gd != arg, processes)
    finally
        unlock(_PROCESSES_LOCK)
    end
    return Cint(0)
end

# PORT: process.c posix_init
# DIVERGES: made by the first `register_process` of the database (upstream: by the installer), so that a copy of a
# database that has loaded the library gets a hook of its own. A database that Julia collected without a halt has left its
# children in the list; a new database may have its address, and they are not the new one's.
"Have the children of `gd` ended when it halts (process.c)."
function posix_init(gd::PL_global_data)::Nothing
    key = pointer_from_objref(gd)
    any(h -> h.argument == key, gd.os_exit_hooks) && return nothing
    filter!(pp -> pp.gd != key, processes)          # the caller holds the lock
    PL_exit_hook(gd, @cfunction(kill_all_processes, Cint, (Cint, Ptr{Cvoid})), key)
    return nothing
end

# PORT: process.c register_process
"Remember the child `pid` of the database `gd` (process.c)."
function register_process(gd::PL_global_data, pid::Cint)::Nothing
    lock(_PROCESSES_LOCK)
    try
        posix_init(gd)
        push!(processes, posix_process(pid, pointer_from_objref(gd)))
    finally
        unlock(_PROCESSES_LOCK)
    end
    return nothing
end

# PORT: process.c unregister_process
"Forget the child `pid`, which has been waited for; false when it is not in the list (process.c)."
function unregister_process(pid::Cint)::Bool
    lock(_PROCESSES_LOCK)
    try
        i = findfirst(pp -> pp.pid == pid, processes)
        i === nothing && return false
        deleteat!(processes, i)
        return true
    finally
        unlock(_PROCESSES_LOCK)
    end
end

# PORT: process.c ctty_child
# DIVERGES: the list is a vector (`ctty_children`), its mutex a lock.
"""
A child that made our terminal its own (see `adopt_ctty`) and the `PL_save_ctty` state to repair it with once it is gone. On BSD systems,
MacOS among them, the terminal is revoked when such a child exits. Reaping it is our first chance to notice, and the caller is about to
write to that terminal (process.c).
"""
struct ctty_child
    pid::Cint
    ctty::Vector{ctty_state}                            # from PL_save_ctty()
end

# PORT: process.c ctty_children
# The children that have our terminal (a comment: a docstring would keep a second binding to the value).
const ctty_children = ctty_child[]
# PORT: process.c ctty_mutex
# The lock of `ctty_children` (`CTTY_LOCK`); a comment, as above.
const ctty_mutex = ReentrantLock()

# PORT: process.c register_ctty_child
"Remember that the child `pid` has our terminal, whose state is `ctty` (process.c)."
function register_ctty_child(pid::Cint, ctty::Union{Nothing, Vector{ctty_state}})::Nothing
    ctty === nothing && return nothing
    lock(ctty_mutex)
    try
        pushfirst!(ctty_children, ctty_child(pid, ctty))
    finally
        unlock(ctty_mutex)
    end
    return nothing
end

# PORT: process.c process_reaped
"Called after `waitpid` reported `pid` as gone: forget it, and repair the terminal it had (process.c)."
function process_reaped(pid::Cint)::Nothing
    ctty = nothing

    unregister_process(pid)

    lock(ctty_mutex)
    try
        i = findfirst(cc -> cc.pid == pid, ctty_children)
        if i !== nothing
            ctty = ctty_children[i].ctty
            deleteat!(ctty_children, i)
        end
    finally
        unlock(ctty_mutex)
    end

    ctty === nothing || PL_restore_ctty(ctty)
    return nothing
end

# PORT: process.c create_pipes
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: `pipe2` is used (no `pipe`/`fcntl` fallback).
"Make the pipes of the `pipe(S)` streams (process.c)."
function create_pipes(ld::PL_local_data{T}, info::p_options{T})::Bool where {T}
    @static if Sys.iswindows()
        return win_create_pipes(ld, PROCESS_WIN32, info)
    end
    for i in 1:3
        s = info.streams[i]
        if s.term != 0 && s.type == std_pipe
            out = info.streams[2]
            if i == 3 && out.term != 0 && PL_compare(ld, out.term, s.term) == 0
                s.fd0 = out.fd0
                s.fd1 = out.fd1
            else
                fd = zeros(Cint, 2)
                # pipe2(s->fd, O_CLOEXEC)
                if ccall((:pipe2, LIBC), Cint, (Ptr{Cint}, Cint), fd, _PROC_O_CLOEXEC) == 0
                    s.cloexec = true
                    s.fd0 = fd[1]
                    s.fd1 = fd[2]
                    continue
                end
                err = Libc.errno()
                if err != Libc.EMFILE
                    Sdprintf(
                        Serror(ld)::IOSTREAM, "pipe(): unexpected error: %s\n",
                        Libc.strerror(err)
                    )
                end
                return PL_resource_error(ld, "open_files")
            end
        end                                             # std_stream: do not modify the user's fd
    end
    return true
end

# PORT: process.c unify_exit_status
# DIVERGES: a status that is neither an exit nor a signal answers false (upstream asserts).
"Unify `code` with `exit(N)` or `killed(N)` of the status of `waitpid` (process.c)."
function unify_exit_status(ld::PL_local_data{T}, code::term_t, status::Int)::Bool where {T}
    sig = status & 0x7f
    if sig == 0
        return _unify_status(ld, code, :exit, (status >> 8) & 0xff)
    elseif sig != 0x7f
        return _unify_status(ld, code, :killed, sig)
    end
    return false
end

# ORIGINAL (S13CPROC): `waitpid(pid, &status, options)`: the result, the status and the errno.
# A call that would wait asks again after 1 ms, then up to `S_SIGNAL_SLICE` ms (S13STUCK): `waitpid(2)` that blocks holds the Julia thread, which
# the other Prolog threads need, and no OS signal ends it. A signal pending for `ld` is its EINTR. The pause is `Pause`'s wait on the clock
# thread (S13IOWAIT), not `sleep`, whose `Timer` does not fire while thread 1 is inside a C call.
"`waitpid` of `pid`; `ld` is the engine whose signals end the wait."
function _waitpid(
    pid::Cint, options::Cint, ld::Union{Nothing, PL_local_data}=nothing
)::Tuple{Int, Int, Int}
    status = Ref{Cint}(0)
    pause = 1
    cond::Union{Nothing, Threads.Condition} = nothing        # made at the first pause
    while true
        # waitpid(pid, &status, options)
        r = @ccall waitpid(
            pid::Cint, status::Ref{Cint}, (options | _PROC_WNOHANG)::Cint
        )::Cint
        r == -1 && return (-1, Int(status[]), Int(Libc.errno()))
        (r != 0 || (options & _PROC_WNOHANG) != 0) && return (Int(r), Int(status[]), 0)
        ld !== nothing && S__signalled(ld) && return (-1, 0, Int(_PROC_EINTR))
        c = cond === nothing ? Threads.Condition() : cond
        cond = c
        lock(c)
        try
            _pause_wait(c, pause / 1000)
        finally
            unlock(c)
        end
        pause = min(2 * pause, S_SIGNAL_SLICE)
    end
end

# ORIGINAL (S13CPROC): the `error:` label of `wait_for_pid`.
"Raise the error of a failed `waitpid`."
function _waitpid_error(ld::PL_local_data{T}, pid::Cint, err::Int)::Bool where {T}
    t = PL_new_term_ref(ld)
    return PL_unify_integer(ld, t, Int(pid)) &&
           pl_error(ld, CLIB_ERR_ERRNO, err, "wait", "process", t)
end

# PORT: process.c wait_for_pid
# DIVERGES: the wait options are the two arguments `has_timeout` and `timeout` (a timeout other than 0 is ignored,
# as upstream).
"Wait for `pid` and unify `code` with its status, or `timeout` (process.c)."
function wait_for_pid(
    ld::PL_local_data{T}, pid::Cint, code::term_t, has_timeout::Bool, timeout::Float64
)::Bool where {T}
    @static if Sys.iswindows()
        return win_wait_for_pid(ld, PROCESS_WIN32, Int(pid), code, has_timeout, timeout)
    end
    if has_timeout && timeout == 0.0
        p2, status, err = _waitpid(pid, _PROC_WNOHANG)
        if p2 == pid
            process_reaped(pid)
            return unify_exit_status(ld, code, status)
        end
        p2 == 0 && return PL_unify_atom(ld, code, mk_sym(T, :timeout))
        return _waitpid_error(ld, pid, err)
    end
    while true
        p2, status, err = _waitpid(pid, Cint(0), ld)
        if p2 == pid
            process_reaped(pid)
            return unify_exit_status(ld, code, status)
        end
        if p2 == -1 && err == _PROC_EINTR
            PL_handle_signals(ld) < 0 && return false
        else
            return _waitpid_error(ld, pid, err)
        end
    end
end

# PORT: process.c wait_success
# SYNC: 10.1.21 (packages-clib 5ff56f1)
"Wait for the child `pid`; a status other than `exit(0)` raises `process_error(Name, Status)` (process.c)."
function wait_success(ld::PL_local_data{T}, name::T, pid::Cint)::Bool where {T}
    while true
        p2, status, err = _waitpid(pid, Cint(0), ld)
        if p2 == pid
            process_reaped(pid)
            status & 0x7f == 0 && (status >> 8) & 0xff == 0 && return true
            code = PL_new_term_ref(ld)
            ex = PL_new_term_ref(ld)
            n = PL_new_term_ref(ld)
            pe = PL_new_term_ref(ld)
            if unify_exit_status(ld, code, status) && PL_put_atom(ld, n, name) &&
                PL_cons_functor(ld, pe, _err_functor(ld, :process_error, 2), n, code) &&
                PL_cons_functor(
                    ld, ex, _err_functor(ld, :error, 2), pe, PL_new_term_ref(ld)
                )
                return PL_raise_exception(ld, ex)
            end
            return false
        end
        if p2 == -1 && err == _PROC_EINTR
            PL_handle_signals(ld) < 0 && return false
        else
            return _waitpid_error(ld, pid, err)
        end
    end
end

# PORT: process.c wait_for_process
# DIVERGES: no `PL_free` (the garbage collector frees the context).
"Wait for the child of `pc` (process.c)."
function wait_for_process(ld::PL_local_data{T}, pc::process_context{T})::Bool where {T}
    @static if Sys.iswindows()
        return win_wait_for_process(ld, PROCESS_WIN32, pc)
    end
    pc.magic = 0
    rc = wait_success(ld, pc.exe_name, pc.pid)
    PL_unregister_atom(ld, pc.exe_name)                         # PL_unregister_atom(pc->exe_name)
    return rc
end

# PORT: process.c close_ok
"`close(fd)`, again while it is interrupted (process.c)."
function close_ok(fd::Cint)::Int
    while true
        rc = ccall((:close, LIBC), Cint, (Cint,), fd)          # close(fd)
        (rc == -1 && Libc.errno() == _PROC_EINTR) || return Int(rc)
    end
end

# PORT: process.c p_fdopen
"A file stream on the end `fdn` of the pipe of the child's stream `which` (0..2) (process.c)."
function p_fdopen(
    info::p_options{T}, which::Int, fdn::Int, mode::String
)::Union{Nothing, IOSTREAM} where {T}
    p = info.streams[which + 1]
    m = p.encoding == ENC_OCTET ? mode * "b" : mode
    s, _ = Sfdopen(Int(fdn == 0 ? p.fd0 : p.fd1), m)
    s === nothing || (s.encoding = p.encoding)
    return s
end

# ORIGINAL (S13CPROC): whether stderr shares stdout's pipe.
"Whether the child's stderr has a pipe of its own."
function _own_stderr(ld::PL_local_data{T}, info::p_options{T})::Bool where {T}
    out, err = info.streams[2].term, info.streams[3].term
    return info.streams[3].type == std_pipe && (out == 0 || PL_compare(ld, out, err) != 0)
end

# PORT: process.c process_parent_side
# DIVERGES: `register_process` before the pipes, for every child that is not detached: it stands for the
# `prctl(PR_SET_PDEATHSIG)` of the child (4); the pipes of a child waited for are opened by
# `open_process_pipe`, which cannot fail; a failed stderr unification fails the predicate in both branches' order.
"Open the parent's ends of the pipes, then unify the pid or wait for the child (process.c)."
function process_parent_side(
    ld::PL_local_data{T}, info::p_options{T}, pid::Cint
)::Bool where {T}
    rc = true
    info.detached || register_process(_query_gd(ld), pid)
    in_, out, err = info.streams[1], info.streams[2], info.streams[3]
    if info.pipes > 0 && info.pid == 0
        pc = process_context{T}(
            PROCESS_MAGIC, pid, 0, zeros(Cint, 3), info.exe_name::T, C_NULL, nothing
        )
        PL_register_atom(ld, pc.exe_name)                       # PL_register_atom(pc->exe_name)
        if in_.type == std_pipe
            close_ok(in_.fd0)
            rc = PL_unify_stream(ld, in_.term, open_process_pipe(ld, pc, info, 0, 1))
        end
        if out.type == std_pipe
            close_ok(out.fd1)
            if rc
                rc = PL_unify_stream(ld, out.term, open_process_pipe(ld, pc, info, 1, 0))
            else
                close_ok(out.fd0)
            end
        end
        if _own_stderr(ld, info)
            close_ok(err.fd1)
            if rc
                rc = PL_unify_stream(ld, err.term, open_process_pipe(ld, pc, info, 2, 0))
            else
                close_ok(err.fd0)
            end
        end
        return rc
    elseif info.pipes > 0
        if in_.type == std_pipe
            close_ok(in_.fd0)
            s = p_fdopen(info, 0, 1, "w")
            if s !== nothing
                rc = PL_unify_stream(ld, in_.term, s)
            else
                close_ok(in_.fd1)
            end
        end
        if out.type == std_pipe
            close_ok(out.fd1)
            s = rc ? p_fdopen(info, 1, 0, "r") : nothing
            if s !== nothing
                rc = PL_unify_stream(ld, out.term, s)
            else
                close_ok(out.fd0)
            end
        end
        if _own_stderr(ld, info)
            close_ok(err.fd1)
            s = rc ? p_fdopen(info, 2, 0, "r") : nothing
            if s !== nothing
                PL_unify_stream(ld, err.term, s)
            else
                close_ok(err.fd0)
            end
        end
    end
    info.pid != 0 && return PL_unify_integer(ld, info.pid, Int(pid))
    return wait_success(ld, info.exe_name::T, pid)
end

# ORIGINAL (S13DIVCLIB): `Sfileno(Suser_input)`, `Sfileno(Suser_output)`, `Sfileno(Suser_error)`.
"The descriptor of the user stream `n` (0..2) of the engine, or -1."
function _user_fileno(ld::PL_local_data{T}, n::Int)::Int where {T}
    s = if n == 0
        Suser_input(ld)
    elseif n == 1
        Suser_output(ld)
    else
        Suser_error(ld)
    end
    s isa IOSTREAM || return -1
    return _process_fileno(ld, s)
end

# PORT: process.c child_stdin_fd
# DIVERGES: a user input without a descriptor leaves the child the descriptor 0 of the process (upstream: -1, and its
# child then looks at its descriptor 0 itself).
"The descriptor that becomes the child's stdin, or -1 (process.c)."
function child_stdin_fd(ld::PL_local_data{T}, info::p_options{T})::Cint where {T}
    t = info.streams[1].type
    (t == std_pipe || t == std_stream) && return info.streams[1].fd0
    t == std_std && return Cint(max(_user_fileno(ld, 0), 0))
    return Cint(-1)
end

# PORT: process.c needs_ctty
# Asked in the parent, also because we must then be ready to repair the terminal after the child is gone (see `process_reaped`).
"Whether the child would have to adopt its terminal (process.c)."
function needs_ctty(ld::PL_local_data{T}, info::p_options{T})::Bool where {T}
    info.detached && return false
    fd = child_stdin_fd(ld, info)
    return fd >= 0 && ccall((:isatty, LIBC), Cint, (Cint,), fd) != 0 &&
           ccall((:tcgetsid, LIBC), Cint, (Cint,), fd) !=
           ccall((:getsid, LIBC), Cint, (Cint,), 0)
end

const _PROC_O_RDWR = Cint(2)

# PORT: process.c adopt_ctty
# DIVERGES: (4) a file action after the streams: the child, a session leader by `POSIX_SPAWN_SETSID`, opens the
# terminal `path` without `O_NOCTTY`, which is Linux's other way of `ioctl(0, TIOCSCTTY, 0)`.
"Make the terminal `path`, the child's standard input, its controlling terminal (process.c)."
function adopt_ctty(fa::Vector{UInt64}, path::Vector{UInt8})::Nothing
    GC.@preserve path begin
        ccall((:posix_spawn_file_actions_addopen, LIBC), Cint,
            (Ptr{UInt64}, Cint, Ptr{UInt8}, Cint, Cuint),
            fa, 0, pointer(path), _PROC_O_RDWR, 0)
    end
    return nothing
end

# ORIGINAL (S13PKGREF): the name of the terminal of `fd`, closed by NUL; `nothing` when it has none.
"The path of the terminal that `fd` is open on, or `nothing`."
function _ttyname(fd::Cint)::Union{Nothing, Vector{UInt8}}
    buf = zeros(UInt8, 4096)
    rc = ccall((:ttyname_r, LIBC), Cint, (Cint, Ptr{UInt8}, Csize_t), fd, buf, length(buf))
    rc == 0 || return nothing
    return buf[1:(findfirst(==(0x00), buf)::Int)]
end

# PORT: process.c dup_to
# The child's `dup2` is a file action; glibc's child clears close-on-exec where `fd` is `target`, which upstream does by
# hand (`fcntl(fd, F_SETFD, 0)`).
"Give the child the descriptor `fd` as `target`; 0, or the error number (process.c)."
function dup_to(fa::Vector{UInt64}, fd::Cint, target::Int)::Cint
    return ccall((:posix_spawn_file_actions_adddup2, LIBC), Cint,
        (Ptr{UInt64}, Cint, Cint), fa, fd, target)
end

# PORT: process.c spawn_std_stream as _spawn_stream!
# SYNC: 11.1.0. Here it is also the `switch` on the type of one standard stream in the child of `do_create_process_fork` (4).
# DIVERGES: a descriptor that is at its target already gets an `adddup2` too, where upstream makes none: glibc's child then clears its
# close-on-exec flag, which is what `dup_to` does in upstream's fork child.
"Add to the file actions `fa` what gives the child its descriptor `n` (0..2); 0, or the error number (process.c `spawn_std_stream`)."
function _spawn_stream!(
    ld::PL_local_data{T}, fa::Vector{UInt64}, p::p_stream, n::Int
)::Cint where {T}
    rc = Cint(0)
    if p.type == std_pipe || p.type == std_stream
        mine = n == 0 ? p.fd0 : p.fd1
        other = n == 0 ? p.fd1 : p.fd0
        # posix_spawn_file_actions_adddup2(&file_actions, info->streams[n].fd[..], n)
        rc = dup_to(fa, mine, n)
        if rc == 0 && p.type == std_pipe && !p.cloexec
            # posix_spawn_file_actions_addclose(&file_actions, info->streams[n].fd[..])
            rc = ccall((:posix_spawn_file_actions_addclose, LIBC), Cint,
                (Ptr{UInt64}, Cint), fa, other)
        end
    elseif p.type == std_null
        # posix_spawn_file_actions_addopen(&file_actions, n, "/dev/null", O_RDONLY|O_WRONLY, 0)
        rc = ccall((:posix_spawn_file_actions_addopen, LIBC), Cint,
            (Ptr{UInt64}, Cint, Cstring, Cint, Cuint),
            fa, n, "/dev/null", n == 0 ? _PROC_O_RDONLY : _PROC_O_WRONLY, 0)
    elseif p.type == std_std
        # int fd = Sfileno(Suser_input|Suser_output|Suser_error); dup2(fd, n)
        fd = _user_fileno(ld, n)
        if fd >= 0 && fd != n
            rc = ccall((:posix_spawn_file_actions_adddup2, LIBC), Cint,
                (Ptr{UInt64}, Cint, Cint), fa, fd, n)
        end
    end
    return rc
end

# ORIGINAL (SYNCV): the two loops over the streams, in the child of `do_create_process_fork` and in `do_create_process`.
"Add to the file actions `fa` the child's three standard streams; then the descriptors of the user's streams are closed in it. 0, or the first error number."
function _spawn_streams!(
    ld::PL_local_data{T}, fa::Vector{UInt64}, info::p_options{T}
)::Cint where {T}
    for n in 0:2                                        # for(int i=0; rc == 0 && i<3; i++)
        rc = _spawn_stream!(ld, fa, info.streams[n + 1], n)
        rc == 0 || return rc
    end
    done = Cint[]
    for p in info.streams                               # close user stream(S) fds
        if p.type == std_stream && p.fd0 > 2 && !(p.fd0 in done)
            push!(done, p.fd0)
            # posix_spawn_file_actions_addclose(&file_actions, fd)
            rc = ccall((:posix_spawn_file_actions_addclose, LIBC), Cint,
                (Ptr{UInt64}, Cint), fa, p.fd0)
            rc == 0 || return rc
        end
    end
    return Cint(0)
end

# ORIGINAL (S13CPROC): a C `char **`: the pointers into `v`, closed by NULL.
"The argument vector of the NUL-closed byte vectors `v`; `v` must be preserved while it is used."
function _cstrings(v::Vector{Vector{UInt8}})::Vector{Ptr{UInt8}}
    p = Ptr{UInt8}[pointer(s) for s in v]
    push!(p, Ptr{UInt8}(0))
    return p
end

# ORIGINAL (S13DIVCLIB): what `chdir(dir)` answers, asked without changing the directory of the process.
"The `errno` of a `chdir` to `dir` (closed by a NUL), 0 when it can be done."
function _chdir_errno(dir::Vector{UInt8})::Int
    GC.@preserve dir begin
        # access(dir, X_OK)
        ccall((:access, LIBC), Cint, (Ptr{UInt8}, Cint), pointer(dir), _PROC_X_OK) == 0 ||
            return Int(Libc.errno())
        flags = _PROC_O_PATH | _PROC_O_DIRECTORY | _PROC_O_CLOEXEC
        fd = ccall((:open, LIBC), Cint, (Ptr{UInt8}, Cint), pointer(dir), flags)
        fd >= 0 || return Int(Libc.errno())
        close_ok(fd)
    end
    return 0
end

# ORIGINAL (S13DIVCLIB): the child of upstream whose `chdir` or `execve` fails: it prints `perror(name)` on its standard
# error and ends with `exit(1)`, so the call succeeds and the status is `exit(1)`. `posix_spawn` tells the parent and
# leaves no child: /bin/sh takes its place. A failed `chdir` comes before the `dup2`s: that message goes to the standard error
# of the process.
"Start the child that says why `info`'s program did not start; the result of `posix_spawn`, its pid in `pid`."
function _failed_child(
    ld::PL_local_data{T}, info::p_options{T}, err::Int, attr::Vector{UInt64}, pid::Ref{Cint}
)::Int where {T}
    fa = zeros(UInt64, 128)                             # posix_spawn_file_actions_t
    ccall((:posix_spawn_file_actions_init, LIBC), Cint, (Ptr{UInt64},), fa)
    name = info.exe
    cwd = info.cwd
    nodir = cwd === nothing ? 0 : _chdir_errno(cwd)
    if cwd !== nothing && nodir != 0
        name, err = cwd, nodir                          # perror(info->cwd)
    else
        _spawn_streams!(ld, fa, info)
    end
    argv = Vector{UInt8}[
        [codeunits("sh"); 0x00], [codeunits("-c"); 0x00],
        [codeunits("printf '%s: %s\\n' \"\$1\" \"\$2\" >&2; exit 1"); 0x00],
        [codeunits("sh"); 0x00], name, [codeunits(Libc.strerror(err)); 0x00]
    ]
    environ = unsafe_load(cglobal(:environ, Ptr{Ptr{UInt8}}))
    rc = GC.@preserve argv begin
        # posix_spawn(&pid, "/bin/sh", &file_actions, &attr, argv, environ)
        ccall((:posix_spawn, LIBC), Cint,
            (
                Ref{Cint},
                Cstring,
                Ptr{UInt64},
                Ptr{UInt64},
                Ptr{Ptr{UInt8}},
                Ptr{Ptr{UInt8}}
            ),
            pid, "/bin/sh", fa, attr, _cstrings(argv), environ)
    end
    ccall((:posix_spawn_file_actions_destroy, LIBC), Cint, (Ptr{UInt64},), fa)
    return Int(rc)
end

# PORT: process.c can_spawn
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: the engine is an argument. (A child that is not detached needs PR_SET_PDEATHSIG, and so `fork`; a pipe that
# has its target's descriptor already keeps close-on-exec with upstream's file actions, so it needs `fork` too.)
"Does upstream start this child with `posix_spawn` (process.c)?"
function can_spawn(ld::PL_local_data{T}, info::p_options{T})::Bool where {T}
    if info.cwd !== nothing || needs_ctty(ld, info) || info.priority != 255 ||
        create_process_method[] != PCREATE_SPAWN
        return false
    end
    info.detached || return false                       # HAVE_PRCTL
    for i in 0:2
        s = info.streams[i + 1]
        s.type == std_pipe && (i == 0 ? s.fd0 : s.fd1) == i && return false
    end
    return true
end

# PORT: process.c do_create_process
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: (4) `do_create_process_fork` is both; the method PCREATE_SPAWN tells it that upstream spawns.
"Start the child and open the parent side (process.c)."
function do_create_process(ld::PL_local_data{T}, info::p_options{T})::Bool where {T}
    @static if Sys.iswindows()
        return win_do_create_process(ld, PROCESS_WIN32, info)
    end
    fire_and_forget(info) &&                            # needs the double fork
        return do_create_process_fork(ld, info, PCREATE_FORK)
    can_spawn(ld, info) && return do_create_process_fork(ld, info, PCREATE_SPAWN)
    method = create_process_method[]
    return do_create_process_fork(ld, info, method == PCREATE_SPAWN ? PCREATE_FORK : method)
end

# PORT: process.c do_create_process_fork
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: (4), (5), (6), (7): `posix_spawn`, whatever the `method`; its result is the error number (upstream reads the
# `errno` of `fork`). `priority(N)` has no effect, as in swipl 10.1.20: process.c does not include <sys/resource.h>, so
# its `setpriority` is not compiled. The child's end of a pipe is closed in it (upstream leaves it a second descriptor).
"Start the child with `posix_spawn` and open the parent side (process.c)."
function do_create_process_fork(
    ld::PL_local_data{T}, info::p_options{T}, method::Int
)::Bool where {T}
    adopts = needs_ctty(ld, info)
    ctty_saved = adopts ? PL_save_ctty(ld) : nothing    # void *ctty (SYNC: 11.1.0, packages-clib 999ab26)
    ctty = adopts ? _ttyname(child_stdin_fd(ld, info)) : nothing
    fa = zeros(UInt64, 128)                             # posix_spawn_file_actions_t
    attr = zeros(UInt64, 128)                           # posix_spawnattr_t
    mask = zeros(UInt64, 16)                            # sigset_t
    ccall((:posix_spawn_file_actions_init, LIBC), Cint, (Ptr{UInt64},), fa)
    ccall((:posix_spawnattr_init, LIBC), Cint, (Ptr{UInt64},), attr)
    flags = _PROC_SPAWN_SETSIGMASK
    info.detached && (flags |= _PROC_SPAWN_SETSID)      # posix_spawnattr_setpgroup(&attr, 0)
    ctty === nothing || (flags |= _PROC_SPAWN_SETSID)   # adopt_ctty: setsid()
    ccall((:sigemptyset, LIBC), Cint, (Ptr{UInt64},), mask)
    ccall((:posix_spawnattr_setsigmask, LIBC), Cint, (Ptr{UInt64}, Ptr{UInt64}), attr, mask)
    ccall((:posix_spawnattr_setflags, LIBC), Cint, (Ptr{UInt64}, Cshort), attr, flags)
    cwd = info.cwd
    if cwd !== nothing
        # posix_spawn_file_actions_addchdir_np(&file_actions, info->cwd)
        ccall((:posix_spawn_file_actions_addchdir_np, LIBC), Cint,
            (Ptr{UInt64}, Ptr{UInt8}), fa, cwd)
    end
    arc = _spawn_streams!(ld, fa, info)                 # rc of upstream's file actions: not 0, no child is started
    ctty === nothing || adopt_ctty(fa, ctty)
    envp = info.envp
    env = envp === nothing ? Vector{UInt8}[] : Vector{UInt8}[vcat(e, 0x00) for e in envp]
    argv = info.argv
    exe_path = info.exe                                 # not argv[0], the name the child is given
    pid = Ref{Cint}(0)
    # with no `env` option the child gets `environ` (DIVERGES (6))
    environ = unsafe_load(cglobal(:environ, Ptr{Ptr{UInt8}}))
    rc = if arc != 0
        arc
    else
        GC.@preserve argv exe_path env begin
            av = _cstrings(argv)
            ev = _cstrings(env)
            GC.@preserve ev begin
                envarg = envp === nothing ? environ : pointer(ev)
                # posix_spawn(&pid, info->exe, &file_actions, &attr, info->argv, info->envp)
                ccall((:posix_spawn, LIBC), Cint,
                    (Ref{Cint}, Ptr{UInt8}, Ptr{UInt64}, Ptr{UInt64}, Ptr{Ptr{UInt8}},
                        Ptr{Ptr{UInt8}}),
                    pid, exe_path, fa, attr, av, envarg)
            end
        end
    end
    if method != PCREATE_SPAWN && rc != 0 && rc != ENOMEM && rc != EAGAIN && arc == 0    # not fork(2)'s: chdir or execve failed
        _failed_child(ld, info, Int(rc), attr, pid) == 0 && (rc = Cint(0))
    end
    ccall((:posix_spawn_file_actions_destroy, LIBC), Cint, (Ptr{UInt64},), fa)
    ccall((:posix_spawnattr_destroy, LIBC), Cint, (Ptr{UInt64},), attr)
    if rc == 0
        register_ctty_child(pid[], ctty_saved)          # (fire_and_forget is detached: no terminal)
        if fire_and_forget(info)
            lock(_PROCESS_DETACHED_LOCK) do
                push!(_PROCESS_DETACHED, pid[])
            end
            return true
        end
        return process_parent_side(ld, info, pid[])
    end
    exe = PL_new_term_ref(ld)
    PL_put_atom_chars(ld, exe, info.exe[1:(end - 1)])
    PL_restore_ctty(ctty_saved)                         # just releases it
    return pl_error(ld, CLIB_ERR_ERRNO, Int(rc), "fork", "process", exe)
end

# ORIGINAL (S13CPROC): DIVERGES (7).
"Reap the `detached(true)` children that have ended."
function _reap_detached()::Nothing
    lock(_PROCESS_DETACHED_LOCK) do
        filter!(p -> _waitpid(p, _PROC_WNOHANG)[1] == 0, _PROCESS_DETACHED)
    end
    return nothing
end

# ── the predicates ────────────────────────────────────────────────────────────────────────────────

# PORT: process.c ensure_stack_resources
"Whether the stacks have room for `count` more list cells; false with the error raised (process.c)."
function ensure_stack_resources(ld::PL_local_data{T}, count::Int)::Bool where {T}
    fid = PL_open_foreign_frame(ld)
    list = PL_new_term_ref(ld)
    tail = PL_copy_term_ref(ld, list)
    while count > 0
        count -= 1
        head = PL_new_term_ref(ld)
        if !PL_unify_list(ld, tail, head, tail)
            PL_close_foreign_frame(ld, fid)
            return false
        end
    end
    PL_discard_foreign_frame(ld, fid)
    return true
end

# PORT: process.c process_create as pl_process_create2_va
# (PL_register_foreign("process_create", 2, process_create, 0))
# DIVERGES: (2) varargs; (7); no `free_options`.
"`process_create(+Command, +Options)` (process.c)."
function pl_process_create2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    exe, options = PL__t0, PL__t0 + 1
    ensure_stack_resources(ld, 10) || return FFALSE     # max 3 stream structures
    info = p_options{T}()                               # info.priority = 255: zero is valid
    _reap_detached()
    get_exe(ld, exe, info) || return FFALSE
    parse_options(ld, options, info) || return FFALSE
    create_pipes(ld, info) || return FFALSE
    return do_create_process(ld, info) ? FTRUE : FFALSE
end

# PORT: process.c get_pid
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: the out-argument is the result; false is `nothing`.
"The pid `pid` holds, or `nothing` with the error raised (process.c)."
function get_pid(ld::PL_local_data{T}, pid::term_t)::Union{Nothing, Cint} where {T}
    n = PL_get_integer_ex(ld, pid)
    n === nothing && return nothing
    if !(typemin(Cint) <= n <= typemax(Cint))
        int_range_error(ld, pid, mk_sym(T, :int), false)    # SYNC: 10.1.21
        return nothing
    end
    if n <= 0                                           # 0 and -1 are process groups
        PL_domain_error(ld, "not_less_than_one", pid)
        return nothing
    end
    return Cint(n)
end

# PORT: process.c process_wait_options
"The options of `process_wait/3`."
const process_wait_options = (
    PL_option_t(:timeout, OPT_TERM), PL_option_t(:release, OPT_TERM)
)

# PORT: process.c process_wait as pl_process_wait3_va
# (PL_register_foreign("process_wait", 3, process_wait, 0))
# DIVERGES: (2) varargs.
"`process_wait(+PID, -Status, +Options)` (process.c)."
function pl_process_wait3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    pid, code, options = PL__t0, PL__t0 + 1, PL__t0 + 2
    p = get_pid(ld, pid)
    p === nothing && return FFALSE
    values = PL_scan_options(
        ld, options, OPT_UNKNOWN_ERROR, "process_wait_option", process_wait_options
    )
    values === nothing && return FFALSE
    timeout_t, release_t = values[1], values[2]
    has_timeout = false
    timeout = 0.0
    if timeout_t isa Int
        a = PL_get_atom(ld, timeout_t)
        if !(a !== nothing && _proc_atom_is(a, :infinite))
            f = PL_get_float(ld, timeout_t)
            if f === nothing
                return PL_type_error(ld, "timeout", timeout_t) ? FTRUE : FFALSE
            end
            timeout = f
            has_timeout = true
        end
    end
    if release_t isa Int
        r = PL_get_bool_ex(ld, release_t)
        r === nothing && return FFALSE
        r || return PL_domain_error(ld, "true", release_t) ? FTRUE : FFALSE
    end
    return wait_for_pid(ld, p, code, has_timeout, timeout) ? FTRUE : FFALSE
end

# PORT: process.c process_kill_posix
"`kill(pid, sig)` with the errors of `process_kill` (process.c)."
function process_kill_posix(
    ld::PL_local_data{T}, pid_term::term_t, pid::Cint, sig::Int
)::Bool where {T}
    # kill(pid, sig)
    ccall((:kill, LIBC), Cint, (Cint, Cint), pid, sig) == 0 && return true
    err = Int(Libc.errno())
    if err == _PROC_EPERM
        return PL_error(
            ld, "process_kill", 2, "", ERR_PERMISSION, mk_sym(T, :kill),
            mk_sym(T, :process),
            pid_term
        )
    elseif err == CLIB_ESRCH
        return PL_error(
            ld, "process_kill", 2, "", ERR_EXISTENCE, mk_sym(T, :process), pid_term
        )
    end
    return pl_error(
        ld, CLIB_ERR_ERRNO, err, "kill", "process", pid_term; pred="process_kill", arity=2
    )
end

# PORT: process.c process_kill as pl_process_kill2_va
# (PL_register_foreign("process_kill", 2, process_kill, 0))
# DIVERGES: (2) varargs.
"`process_kill(+PID, +Signal)` (process.c)."
function pl_process_kill2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    pid, signal = PL__t0, PL__t0 + 1
    p = get_pid(ld, pid)
    p === nothing && return FFALSE
    sig = PL_get_signum_ex(ld, signal)
    sig === nothing && return FFALSE
    @static if Sys.iswindows()
        return win_process_kill(ld, PROCESS_WIN32, Int(p)) ? FTRUE : FFALSE
    end
    return process_kill_posix(ld, pid, p, sig) ? FTRUE : FFALSE
end

# PORT: process.c process_group_kill as pl_process_group_kill2_va
# (PL_register_foreign("process_group_kill", 2, process_group_kill, 0))
# DIVERGES: (2) varargs.
"`process_group_kill(+PID, +Signal)` (process.c)."
function pl_process_group_kill2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    pid, signal = PL__t0, PL__t0 + 1
    p = get_pid(ld, pid)
    p === nothing && return FFALSE
    sig = PL_get_signum_ex(ld, signal)
    sig === nothing && return FFALSE
    @static if Sys.iswindows()
        return win_process_group_kill(ld, PROCESS_WIN32, Int(p)) ? FTRUE : FFALSE
    end
    return process_kill_posix(ld, pid, -p, sig) ? FTRUE : FFALSE
end

# PORT: process.c process_set_method as pl_process_set_method1_va
# (PL_register_foreign("process_set_method", 1, process_set_method, 0))
# DIVERGES: (2) varargs; (4) `fork` and `vfork` are recorded, the child is still spawned.
"`process_set_method(+Method)` (process.c)."
function pl_process_set_method1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    how = PL__t0
    s = PL_get_chars(ld, how, UInt32(CVT_ATOM | CVT_EXCEPTION))
    s === nothing && return FFALSE
    m = String(copy(s))
    if m == "fork"
        create_process_method[] = PCREATE_FORK
    elseif m == "vfork"
        create_process_method[] = PCREATE_VFORK
    elseif m == "spawn"
        create_process_method[] = PCREATE_SPAWN
    else
        return PL_domain_error(ld, "process_create_method", how) ? FTRUE : FFALSE
    end
    return FTRUE
end

# PORT: process.c install_process as clib_process_extension
# (the registration table, in upstream's order)
# DIVERGES: (2) varargs; (3) as `clib_unix_extension`.
"process.c's registration table (`install_process`'s `PL_register_foreign` calls)."
const clib_process_extension = (
    PL_extension("process_create", 2, pl_process_create2_va, PL_FA_VARARGS),
    PL_extension("process_wait", 3, pl_process_wait3_va, PL_FA_VARARGS),
    PL_extension("process_kill", 2, pl_process_kill2_va, PL_FA_VARARGS),
    PL_extension("process_group_kill", 2, pl_process_group_kill2_va, PL_FA_VARARGS),
    PL_extension("process_set_method", 1, pl_process_set_method1_va, PL_FA_VARARGS)
)

# PORT: process.c install_process
# DIVERGES: the install function gets the database, the engine and the module (src/pl-load.jl).
"Register process.c's predicates in `m`."
function install_process(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    @static if Sys.iswindows()
        win_init(PROCESS_WIN32)
    end
    for (k, e) in enumerate(clib_process_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_PROCESS_FIRST + k, e.flags)
    end
    return nothing
end
