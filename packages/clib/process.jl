# UPSTREAM: swipl-devel packages/clib/process.c @ 1bf95202fc6b
# CLASS: code
# COPYRIGHT: Copyright (c)  2008-2026, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13CPROC (packages/clib/process.c): the foreign half of library(process): process_create/2, process_wait/3,
# process_kill/2, process_group_kill/2 and process_set_method/1, registered by `install_process` when
# `use_foreign_library(foreign(process))` runs through `'$activate_static_extension'/1` (src/pl-load.jl).
#
# DIVERGES (named once here, cited by the functions):
#   (1) Linux only: the Windows branches and the `!HAVE_PRCTL` process list are not ported;
#   (2) the predicates use the `PL_FA_VARARGS` convention (`t0, ac, ctx`) where upstream registers flags 0;
#   (3) the library is reached by the static-extension route, not by a shared object;
#   (4) every child is started by `posix_spawn`: the kernel runs in a Julia process with several threads, so
#       `do_create_process_fork` (fork and vfork) is not ported. Where upstream takes that route: `cwd` is
#       `posix_spawn_file_actions_addchdir_np`; `priority` is set by the parent after the spawn (upstream: by the
#       child before `exec`); `detached(true)` is `POSIX_SPAWN_SETSID` (a new session and process group, on every
#       create method); no `PR_SET_PDEATHSIG` is set; `process_set_method(fork|vfork)` is accepted and the child
#       is still spawned, so a failed start raises where a forked child would exit with status 1; a child that
#       must adopt its terminal is refused by name;
#   (5) the child starts with an empty signal mask (Julia's threads block signals; a child would inherit that);
#   (6) without `env`/`environment` options the child gets the process environment (upstream's spawn route passes
#       NULL, its fork route calls `execv`);
#   (7) a `detached(true)` child that nothing waits for is reaped by the next `process_create` (upstream: a double
#       fork leaves it to init);
#   (8) the constants of <fcntl.h>, <spawn.h>, <sys/wait.h> are glibc's values for Linux.
# Julia's runtime (libuv) waits only for the processes it started itself, so `waitpid` on our pids is not taken.

# PORT: process.c std_type
"The type of a standard stream of the child (`std_type`)."
const std_std = 0
const std_null = 1
const std_pipe = 2
const std_stream = 3

# PORT: process.c create_method
"How `process_create/3` starts the child (`create_method`)."
const PCREATE_SPAWN = 0
const PCREATE_VFORK = 1
const PCREATE_FORK = 2

# PORT: process.c create_process_method
"The method `process_set_method/1` chose."
const create_process_method = Ref{Int}(PCREATE_SPAWN)

# ORIGINAL (S13CPROC): the fire-and-forget children not yet reaped (DIVERGES (7)).
"Pids of `detached(true)` children that no one waits for."
const _PROCESS_DETACHED = Cint[]
"The lock of `_PROCESS_DETACHED`."
const _PROCESS_DETACHED_LOCK = ReentrantLock()

const _PROC_WNOHANG = Cint(1)
const _PROC_EINTR = 4
const _PROC_EPERM = 1
const _PROC_F_SETFD = Cint(2)
const _PROC_FD_CLOEXEC = Cint(1)
const _PROC_O_CLOEXEC = Cint(0x80000)
const _PROC_O_RDONLY = Cint(0)
const _PROC_O_WRONLY = Cint(1)
const _PROC_SPAWN_SETSIGMASK = Cshort(0x08)
const _PROC_SPAWN_SETSID = Cshort(0x80)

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
end
p_stream() = p_stream(0, std_std, ENC_UNKNOWN, Cint(-1), Cint(-1), false)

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
    window::Bool
    priority::Int
end
function p_options{T}() where {T}
    return p_options{T}(
        nothing, UInt8[], Vector{UInt8}[], nothing, Vector{UInt8}[], nothing, 0, 0,
        [p_stream(), p_stream(), p_stream()], false, false, 255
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
"The text of argument `i` of `from`, without a zero code, or `nothing` (process.c)."
function get_echars_arg_ex(
    ld::PL_local_data{T}, i::Int, from::term_t, arg::term_t
)::Union{Nothing, Vector{UInt8}} where {T}
    PL_get_arg(ld, i, from, arg) || return nothing
    r = PL_get_nchars(ld, arg, UInt32(CVT_ATOMIC | CVT_EXCEPTION | REP_FN))
    r === nothing && return nothing
    if 0x00 in r[2]
        PL_domain_error(ld, "text_non_zero_code", arg)
        return nothing
    end
    return copy(r[2])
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
        push!(eb, vcat(s, UInt8('='), v))
        count += 1
    end
    PL_get_nil_ex(ld, tail) || return false
    pass && count == 0 && return true                   # environment([]) is a no-op
    if pass
        count0 = count
        for e in _process_environ()
            already_in_env(eb, count0, e) || push!(eb, e)
        end
    end
    info.envp = eb
    return true
end

# ── options ───────────────────────────────────────────────────────────────────────────────────────

# ORIGINAL (S13CPROC): the C compares atoms with its `ATOM_*` handles.
"Whether the atom `a` is `name`."
_proc_atom_is(a::T, name::Symbol) where {T} = sym_key(a) == sym_key(mk_sym(T, name))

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
# DIVERGES: the stream of `stream(S)` is released once its descriptor is known (upstream does not release it).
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
        fd = _process_fileno(ld, s)
        PL_release_stream(ld, s)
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
        info.cwd = copy(cwd)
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
# DIVERGES: `exe_name` is the atom itself (no `PL_register_atom`: Julia's garbage collector keeps it).
"The child that the pipes of a `process_create/3` without `process(PID)` wait for (`process_context`)."
mutable struct process_context{T}
    magic::Int
    pid::Cint
    open_mask::Int
    pipes::Vector{Cint}
    exe_name::T
end

# PORT: process.c Sprocessfunctions as Sprocess_pipe
# DIVERGES: upstream's handle is the context pointer with the pipe number in its low bits; here a record holding
# both, with the engine that `Sclose_process` raises in. The descriptor functions are `Sfilefunctions`' system calls.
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
function Sfilter_read(
    p::Sprocess_pipe{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    fd = process_fd(p)
    # read(fd, buf, size)
    return GC.@preserve mem Int(
        @ccall gc_safe = true read(
            fd::Cint, pointer(mem, from)::Ptr{UInt8}, size::Csize_t
        )::Cssize_t
    )
end

# PORT: process.c Swrite_process as Sfilter_write
function Sfilter_write(
    p::Sprocess_pipe{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    fd = process_fd(p)
    # write(fd, buf, size)
    return GC.@preserve mem Int(
        @ccall gc_safe = true write(
            fd::Cint, pointer(mem, from)::Ptr{UInt8}, size::Csize_t
        )::Cssize_t
    )
end

# PORT: process.c Sclose_process as Sfilter_close
"Close the pipe; the last one waits for the child (process.c)."
function Sfilter_close(p::Sprocess_pipe{T})::Int where {T}
    fd = process_fd(p)
    if fd >= 0
        pc = p.pc
        rc = Int(ccall((:close, LIBC), Cint, (Cint,), fd))     # close(fd)
        pc.open_mask &= ~(1 << p.which)
        if pc.open_mask == 0
            return wait_for_process(p.ld, pc) ? 0 : -1
        end
        return rc
    end
    return -1
end

# PORT: process.c Scontrol_process as Sfilter_control
# DIVERGES: the other actions of `Sfilefunctions.control` are left to the stream layer's default.
function Sfilter_control(p::Sprocess_pipe{T}, action::Int, arg)::Int where {T}
    if action == SIO_GETFILENO && arg isa Base.RefValue{Int}
        arg[] = Int(process_fd(p))
        return 0
    end
    return SCONTROL_NONE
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

# PORT: process.c create_pipes
# DIVERGES: `pipe2` is used (no `pipe`/`fcntl` fallback); the `Sdprintf` of an unexpected error is left out.
"Make the pipes of the `pipe(S)` streams (process.c)."
function create_pipes(ld::PL_local_data{T}, info::p_options{T})::Bool where {T}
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
                return PL_resource_error(ld, "open_files")
            end
        elseif s.term != 0 && s.type == std_stream
            # fcntl(s->fd[0], F_SETFD, FD_CLOEXEC)
            r = @ccall fcntl(s.fd0::Cint, _PROC_F_SETFD::Cint; _PROC_FD_CLOEXEC::Cint)::Cint
            r == 0 && (s.cloexec = true)
        end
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
"`waitpid` of `pid`."
function _waitpid(pid::Cint, options::Cint)::Tuple{Int, Int, Int}
    status = Ref{Cint}(0)
    # waitpid(pid, &status, options)
    r = @ccall gc_safe = true waitpid(pid::Cint, status::Ref{Cint}, options::Cint)::Cint
    err = r == -1 ? Int(Libc.errno()) : 0
    return (Int(r), Int(status[]), err)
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
    if has_timeout && timeout == 0.0
        p2, status, err = _waitpid(pid, _PROC_WNOHANG)
        p2 == pid && return unify_exit_status(ld, code, status)
        p2 == 0 && return PL_unify_atom(ld, code, mk_sym(T, :timeout))
        return _waitpid_error(ld, pid, err)
    end
    while true
        p2, status, err = _waitpid(pid, Cint(0))
        p2 == pid && return unify_exit_status(ld, code, status)
        if p2 == -1 && err == _PROC_EINTR
            PL_handle_signals(ld) < 0 && return false
        else
            return _waitpid_error(ld, pid, err)
        end
    end
end

# PORT: process.c wait_success
# DIVERGES: a `waitpid` failure other than EINTR raises as in `wait_for_pid`.
"Wait for the child `pid`; a status other than `exit(0)` raises `process_error(Name, Status)` (process.c)."
function wait_success(ld::PL_local_data{T}, name::T, pid::Cint)::Bool where {T}
    while true
        p2, status, err = _waitpid(pid, Cint(0))
        if p2 == pid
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
# DIVERGES: no `PL_unregister_atom`/`PL_free` (the garbage collector frees the context).
"Wait for the child of `pc` (process.c)."
function wait_for_process(ld::PL_local_data{T}, pc::process_context{T})::Bool where {T}
    pc.magic = 0
    return wait_success(ld, pc.exe_name, pc.pid)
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
# DIVERGES: no `register_process` (Linux has `prctl`); the pipes of a child waited for are opened by
# `open_process_pipe`, which cannot fail; a failed stderr unification fails the predicate in both branches' order.
"Open the parent's ends of the pipes, then unify the pid or wait for the child (process.c)."
function process_parent_side(
    ld::PL_local_data{T}, info::p_options{T}, pid::Cint
)::Bool where {T}
    rc = true
    in_, out, err = info.streams[1], info.streams[2], info.streams[3]
    if info.pipes > 0 && info.pid == 0
        pc = process_context{T}(PROCESS_MAGIC, pid, 0, zeros(Cint, 3), info.exe_name::T)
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

# PORT: process.c child_stdin_fd
"The descriptor that becomes the child's stdin, or -1 (process.c)."
function child_stdin_fd(info::p_options{T})::Cint where {T}
    t = info.streams[1].type
    (t == std_pipe || t == std_stream) && return info.streams[1].fd0
    t == std_std && return Cint(0)                      # Sfileno(Suser_input)
    return Cint(-1)
end

# PORT: process.c needs_ctty
"Whether the child would have to adopt its terminal (process.c)."
function needs_ctty(info::p_options{T})::Bool where {T}
    info.detached && return false
    fd = child_stdin_fd(info)
    return fd >= 0 && ccall((:isatty, LIBC), Cint, (Cint,), fd) != 0 &&
           ccall((:tcgetsid, LIBC), Cint, (Cint,), fd) !=
           ccall((:getsid, LIBC), Cint, (Cint,), 0)
end

# ORIGINAL (S13CPROC): the C's `posix_spawn_file_actions_add*` calls of one standard stream.
"Add to the file actions `fa` what gives the child its descriptor `n` (0..2)."
function _spawn_stream!(fa::Vector{UInt64}, p::p_stream, n::Int)::Nothing
    if p.type == std_pipe || p.type == std_stream
        mine = n == 0 ? p.fd0 : p.fd1
        other = n == 0 ? p.fd1 : p.fd0
        # posix_spawn_file_actions_adddup2(&file_actions, info->streams[n].fd[..], n)
        ccall((:posix_spawn_file_actions_adddup2, LIBC), Cint, (Ptr{UInt64}, Cint, Cint),
            fa, mine, n)
        if !p.cloexec
            # posix_spawn_file_actions_addclose(&file_actions, info->streams[n].fd[..])
            ccall((:posix_spawn_file_actions_addclose, LIBC), Cint, (Ptr{UInt64}, Cint),
                fa, other)
        end
    elseif p.type == std_null
        # posix_spawn_file_actions_addopen(&file_actions, n, "/dev/null", O_RDONLY|O_WRONLY, 0)
        ccall((:posix_spawn_file_actions_addopen, LIBC), Cint,
            (Ptr{UInt64}, Cint, Cstring, Cint, Cuint),
            fa, n, "/dev/null", n == 0 ? _PROC_O_RDONLY : _PROC_O_WRONLY, 0)
    end
    return nothing
end

# ORIGINAL (S13CPROC): a C `char **`: the pointers into `v`, closed by NULL.
"The argument vector of the NUL-closed byte vectors `v`; `v` must be preserved while it is used."
function _cstrings(v::Vector{Vector{UInt8}})::Vector{Ptr{UInt8}}
    p = Ptr{UInt8}[pointer(s) for s in v]
    push!(p, Ptr{UInt8}(0))
    return p
end

# PORT: process.c do_create_process
# DIVERGES: (4) the only route; (5) (6); the error number is `posix_spawn`'s result (upstream reads `errno`).
"Start the child with `posix_spawn` and open the parent side (process.c)."
function do_create_process(ld::PL_local_data{T}, info::p_options{T})::Bool where {T}
    forget = fire_and_forget(info)
    # upstream's test for `do_create_process_fork`
    forked = forget || info.cwd !== nothing || create_process_method[] != PCREATE_SPAWN
    if !forget && needs_ctty(info)
        throw(
            NotPortedError{T}(
                mk_sym(T, :process_create), "adopt_ctty (process.c do_create_process_fork)",
                "S13CPROC: a child that must adopt its terminal needs a fork before exec"
            )
        )
    end
    fa = zeros(UInt64, 128)                             # posix_spawn_file_actions_t
    attr = zeros(UInt64, 128)                           # posix_spawnattr_t
    mask = zeros(UInt64, 16)                            # sigset_t
    ccall((:posix_spawn_file_actions_init, LIBC), Cint, (Ptr{UInt64},), fa)
    ccall((:posix_spawnattr_init, LIBC), Cint, (Ptr{UInt64},), attr)
    flags = _PROC_SPAWN_SETSIGMASK
    info.detached && (flags |= _PROC_SPAWN_SETSID)      # posix_spawnattr_setpgroup(&attr, 0)
    ccall((:sigemptyset, LIBC), Cint, (Ptr{UInt64},), mask)
    ccall((:posix_spawnattr_setsigmask, LIBC), Cint, (Ptr{UInt64}, Ptr{UInt64}), attr, mask)
    ccall((:posix_spawnattr_setflags, LIBC), Cint, (Ptr{UInt64}, Cshort), attr, flags)
    cwd = info.cwd
    if cwd !== nothing
        dir = String(copy(cwd))
        # posix_spawn_file_actions_addchdir_np(&file_actions, info->cwd)
        ccall((:posix_spawn_file_actions_addchdir_np, LIBC), Cint, (Ptr{UInt64}, Cstring),
            fa, dir)
    end
    for n in 0:2
        _spawn_stream!(fa, info.streams[n + 1], n)
    end
    envp = info.envp
    env = envp === nothing ? Vector{UInt8}[] : Vector{UInt8}[vcat(e, 0x00) for e in envp]
    argv = info.argv
    pid = Ref{Cint}(0)
    # with no `env` option the child gets `environ` (DIVERGES (6))
    environ = unsafe_load(cglobal(:environ, Ptr{Ptr{UInt8}}))
    rc = GC.@preserve argv env begin
        av = _cstrings(argv)
        ev = _cstrings(env)
        GC.@preserve ev begin
            envarg = envp === nothing ? environ : pointer(ev)
            # posix_spawn(&pid, info->exe, &file_actions, &attr, info->argv, info->envp)
            ccall((:posix_spawn, LIBC), Cint,
                (Ref{Cint}, Ptr{UInt8}, Ptr{UInt64}, Ptr{UInt64}, Ptr{Ptr{UInt8}},
                    Ptr{Ptr{UInt8}}),
                pid, argv[1], fa, attr, av, envarg)
        end
    end
    ccall((:posix_spawn_file_actions_destroy, LIBC), Cint, (Ptr{UInt64},), fa)
    ccall((:posix_spawnattr_destroy, LIBC), Cint, (Ptr{UInt64},), attr)
    if rc == 0
        if forked && info.priority != 255
            # setpriority(PRIO_PROCESS, pid, info->priority)
            ccall((:setpriority, LIBC), Cint, (Cint, Cuint, Cint), 0, pid[], info.priority)
        end
        if forget
            lock(_PROCESS_DETACHED_LOCK) do
                push!(_PROCESS_DETACHED, pid[])
            end
            return true
        end
        return process_parent_side(ld, info, pid[])
    end
    exe = PL_new_term_ref(ld)
    PL_put_atom_chars(ld, exe, info.exe[1:(end - 1)])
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

# PORT: process.c process_create as pl_process_create2_va
# (PL_register_foreign("process_create", 2, process_create, 0))
# DIVERGES: (2) varargs; (7); no `ensure_stack_resources` (term references grow on demand); no `free_options`.
"`process_create(+Command, +Options)` (process.c)."
function pl_process_create2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    exe, options = PL__t0, PL__t0 + 1
    info = p_options{T}()                               # info.priority = 255: zero is valid
    _reap_detached()
    get_exe(ld, exe, info) || return FFALSE
    parse_options(ld, options, info) || return FFALSE
    create_pipes(ld, info) || return FFALSE
    return do_create_process(ld, info) ? FTRUE : FFALSE
end

# PORT: process.c get_pid
# DIVERGES: the out-argument is the result; false is `nothing`.
"The pid `pid` holds, or `nothing` with the error raised (process.c)."
function get_pid(ld::PL_local_data{T}, pid::term_t)::Union{Nothing, Cint} where {T}
    n = PL_get_integer_ex(ld, pid)
    n === nothing && return nothing
    if !(typemin(Cint) <= n <= typemax(Cint))
        PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :int))
        return nothing
    end
    if n < 0
        PL_domain_error(ld, "not_less_than_zero", pid)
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

# PORT: process.c install_process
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
    for (k, e) in enumerate(clib_process_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_PROCESS_FIRST + k, e.flags)
    end
    return nothing
end
