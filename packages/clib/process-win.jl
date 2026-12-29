# UPSTREAM: swipl-devel packages/clib/process.c @ 451560f033f4
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13PLAT: the `__WINDOWS__` arm of process.c (process.c:824-1615, 2618-2627, 2647-2656). process.jl calls these functions behind
# `Sys.iswindows()`. As in src/pl-nt.jl the C's logic stands over a record `w` of callables, so a test on any system runs it with
# callables that record the call; `PROCESS_WIN32`, behind `Sys.iswindows()`, has the ones that do call Windows.
# The numbers and layouts were read from the mingw-w64 headers named at each. NOT RUN on Windows.
# Differences from upstream: (1) `PL_malloc`, `PL_free` and "memory" errors have no code: the collector owns the buffers.
#   (2) A text is UTF-16 units without the NUL.

"`JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE` of <winnt.h>."
const JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE = UInt32(0x00002000)
"`JobObjectExtendedLimitInformation` of <winnt.h>."
const JOB_OBJECT_EXTENDED_LIMIT_CLASS = Cint(9)
"`sizeof(JOBOBJECT_EXTENDED_LIMIT_INFORMATION)` of <winnt.h>, 64 bits: 64 bytes of basic limits, 48 of counters, four sizes."
const SIZEOF_JOB_EXTENDED_LIMIT = 144
"The offset of `BasicLimitInformation.LimitFlags`: after two `LARGE_INTEGER`s."
const JOB_LIMIT_FLAGS_OFFSET = 16
"`CREATE_BREAKAWAY_FROM_JOB` of <winbase.h>."
const CREATE_BREAKAWAY_FROM_JOB = UInt32(0x01000000)
"`CREATE_UNICODE_ENVIRONMENT` of <winbase.h>."
const CREATE_UNICODE_ENVIRONMENT = UInt32(0x00000400)
"`ERROR_ACCESS_DENIED` of <winerror.h>."
const PROC_ERROR_ACCESS_DENIED = 5
"`_O_BINARY` of <fcntl.h>."
const PROC_O_BINARY = 0x8000
"`WAIT_TIMEOUT` of <winerror.h>."
const PROC_WAIT_TIMEOUT = 0x102
# PORT: process.c WP_TIMEOUT
"The answer of `wait_process_handle` when the time is over (process.c)."
const WP_TIMEOUT = 2

# ── the command line ──────────────────────────────────────────────────────────────────────────────
#
# SYNC 11.0.4: 74c5953. Upstream moves `is_batch_file`, `add_quoted_arg` and `batch_safe_arg` unchanged into win_cmdline.c, which process.c
# includes; they stay here until the pin moves.

# ORIGINAL (S13PLAT): `wchar_t` is 16 bits: `PL_get_wchars` of a Windows build answers UTF-16, ours code points.
"The code points `v`, up to the first 0, as UTF-16 units."
function _proc_units(v::Vector{UInt32})::Vector{UInt16}
    u = UInt16[]
    for c in v
        c == 0 && break
        if c < 0x10000
            push!(u, c % UInt16)
        else
            push!(u, (0xd7c0 + (c >> 10)) % UInt16, (0xdc00 | (c & 0x3ff)) % UInt16)
        end
    end
    return u
end
"The UTF-8 text `s`, up to the first NUL, as UTF-16 units."
function _proc_units(s::Vector{UInt8})::Vector{UInt16}
    n = findfirst(iszero, s)
    return transcode(UInt16, s[1:(n === nothing ? length(s) : n - 1)])
end

_wchr(s::String, c::UInt16)::Bool = c < 0x80 && Char(c) in s

# PORT: process.c is_batch_file
"Whether `exe` names a file `cmd.exe` runs, `.bat` or `.cmd` (process.c)."
function is_batch_file(exe::Vector{UInt16})::Bool
    n = length(exe)
    n > 4 || return false
    ext = exe[(n - 3):n]
    return _xos_wcsicmp(ext, _win32_w(".bat")) == 0 ||
           _xos_wcsicmp(ext, _win32_w(".cmd")) == 0
end

# `wbuf_add` and `wbuf_add_n` (11.1.0) append one unit, or `n` of them, to the growing buffer of the command line: `push!` on a vector.

# (a `wbuf` of the C is a `Vector{UInt16}`: its `wbuf_add` and `wbuf_add_n` are `push!` and `append!`)
# PORT: process.c add_quoted_arg
"Add the argument `s` to `b`, quoted by the rules of `CommandLineToArgvW` where it must be (process.c)."
function add_quoted_arg(b::Vector{UInt16}, s::Vector{UInt16}, batch::Bool)::Nothing
    len = length(s)
    q, bsl = UInt16('"'), UInt16('\\')
    if !(len == 0 || any(c -> _wchr(" \t\n\v\"", c) || (batch && _wchr("&|<>^()", c)), s))
        append!(b, s)
        return nothing
    end
    push!(b, q)
    i = 1
    while i <= len
        bs = 0
        while i <= len && s[i] == bsl
            bs += 1
            i += 1
        end
        if i > len                                      # backslashes before closing quote
            append!(b, fill(bsl, 2 * bs))
            break
        elseif s[i] == q                                # backslashes before a quote
            append!(b, fill(bsl, 2 * bs + 1))
        else
            append!(b, fill(bsl, bs))
        end
        push!(b, s[i])
        i += 1
    end
    push!(b, q)
    return nothing
end

# PORT: process.c batch_safe_arg
"Whether `cmd.exe` takes `s` as it is inside quotes (process.c)."
batch_safe_arg(s::Vector{UInt16})::Bool = !any(c -> _wchr("\"%!\r\n", c), s)

# PORT: process.c win_command_line
# DIVERGES: the arguments are read by the caller's `arity`; the line is the answer, empty (`*cline = NULL`) for arity 0, `nothing`
# after an error.
"The command line that runs `exe` with the arguments of `t` (process.c)."
function win_command_line(
    ld::PL_local_data{T}, t::term_t, arity::Int, exe::Vector{UInt16}
)::Union{Nothing, Vector{UInt16}} where {T}
    b = UInt16[]
    arity > 0 || return b
    arg = PL_new_term_ref(ld)
    batch = is_batch_file(exe)
    slash = batch ? nothing : findlast(==(UInt16('\\')), exe)      # cmd.exe runs the command line
    base = slash === nothing ? exe : exe[(slash + 1):end]
    quoted = any(c -> _wchr(" \t", c), base)            # argv[0]: quotes only
    quoted && push!(b, UInt16('"'))
    append!(b, base)
    quoted && push!(b, UInt16('"'))
    for i in 1:arity
        PL_get_arg(ld, i, t, arg) || return nothing
        text = PL_get_wchars(ld, arg, UInt32(CVT_ATOMIC | CVT_EXCEPTION), false)
        text === nothing && return nothing
        s = _proc_units(text)
        if batch && !batch_safe_arg(s)
            PL_domain_error(ld, "batch_file_argument", arg)
            return nothing
        end
        push!(b, UInt16(' '))
        add_quoted_arg(b, s, batch)
    end
    return b
end

# ORIGINAL (S13PLAT): the environment block of the `__WINDOWS__` lines of `parse_environment`: each entry closed by a NUL, one more
# at the end, two for an empty block.
"The block `CreateProcessW` takes for the entries `env`."
function win_environment_block(env::Vector{Vector{UInt8}})::Vector{UInt16}
    b = UInt16[]
    for e in env
        append!(b, _proc_units(e))
        push!(b, 0x0000)
    end
    push!(b, 0x0000)
    isempty(env) && push!(b, 0x0000)
    return b
end

# ORIGINAL (S13PLAT): the loop over `GetEnvironmentStringsW()`; the entries of `info.envbuf` are UTF-8 (`REP_FN`).
"The entries of the environment block `b`, each closed by a NUL, up to the empty one, as UTF-8."
function _win_environ_entries(b::Vector{UInt16})::Vector{Vector{UInt8}}
    out = Vector{UInt8}[]
    i = 1
    while i <= length(b) && b[i] != 0
        z = something(findnext(iszero, b, i), length(b) + 1)
        push!(out, transcode(UInt8, b[i:(z - 1)]))
        i = z + 1
    end
    return out
end

# ── the processes ─────────────────────────────────────────────────────────────────────────────────

# PORT: process.c win_process
"A child `process_wait/2` can be asked about (process.c)."
struct win_process
    pid::Int
    handle::Ptr{Cvoid}
    job::Ptr{Cvoid}
    console::Union{Nothing, IOSTREAM}                   # terminal whose console it holds
end

# PORT: process.c processes as win_processes
# The children with a `process(PID)` of a Windows build, and the lock (`process_lock`).
const win_processes = win_process[]
const _WIN_PROCESSES_LOCK = ReentrantLock()
# PORT: process.c rootJob
# The job every child that is not detached is put into; NULL when it could not be made (process.c).
const rootJob = Ref{Ptr{Cvoid}}(C_NULL)

# PORT: process.c win_init
"Make the root job, whose processes end with this one (process.c)."
function win_init(w::NamedTuple)::Nothing
    rootJob[] = w.create_job_object()
    rootJob[] == C_NULL && return nothing               # Already in a job
    jeli = zeros(UInt8, SIZEOF_JOB_EXTENDED_LIMIT)
    jeli[(JOB_LIMIT_FLAGS_OFFSET + 1):(JOB_LIMIT_FLAGS_OFFSET + 4)] = reinterpret(
        UInt8, [JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE]
    )
    # This will fail (silently) if we dont have permission to manage processes
    w.set_information_job_object(rootJob[], JOB_OBJECT_EXTENDED_LIMIT_CLASS, jeli)
    return nothing
end

# PORT: process.c register_process as win_register_process
"Note the child `pid` (process.c)."
function win_register_process(
    pid::Int, h::Ptr{Cvoid}, job::Ptr{Cvoid}, console::Union{Nothing, IOSTREAM}
)::Nothing
    @lock _WIN_PROCESSES_LOCK pushfirst!(win_processes, win_process(pid, h, job, console))
    return nothing
end

"The record of the child `pid`, `nothing` when there is none."
_win_process(pid::Int)::Union{Nothing, win_process} = @lock _WIN_PROCESSES_LOCK begin
    k = findfirst(p -> p.pid == pid, win_processes)
    k === nothing ? nothing : win_processes[k]
end

# PORT: process.c unregister_process as win_unregister_process
"Forget the child `pid`, and give the terminal its console back (process.c)."
function win_unregister_process(pid::Int)::Bool
    wp = @lock _WIN_PROCESSES_LOCK begin
        k = findfirst(p -> p.pid == pid, win_processes)
        k === nothing ? nothing : popat!(win_processes, k)
    end
    wp === nothing && return false
    wp.console === nothing || Swinrelease_pseudoconsole(wp.console)
    return true
end

# PORT: process.c find_process_from_pid
"The handle of the child `pid`; C_NULL with an existence error where `pred` is given (process.c)."
function find_process_from_pid(
    ld::PL_local_data, pid::Int, pred::Union{Nothing, String}
)::Ptr{Cvoid}
    wp = _win_process(pid)
    wp === nothing || return wp.handle
    pred === nothing || _no_such_process(ld, pid)
    return C_NULL
end

# PORT: process.c find_job_from_pid
"The job of the child `pid`; C_NULL with an existence error where `pred` is given (process.c)."
function find_job_from_pid(
    ld::PL_local_data, pid::Int, pred::Union{Nothing, String}
)::Ptr{Cvoid}
    wp = _win_process(pid)
    wp === nothing || return wp.job
    pred === nothing || _no_such_process(ld, pid)
    return C_NULL
end

function _no_such_process(ld::PL_local_data, pid::Int)::Nothing
    ex = PL_new_term_ref(ld)
    PL_put_integer(ld, ex, pid) && PL_existence_error(ld, "process", ex)
    return nothing
end

# PORT: process.c wait_process_handle
# DIVERGES: answers `(state, code)`: `state` is what the C returns (0 after an error, 1, or `WP_TIMEOUT`), `code` its `*rc`.
"Wait at most `timeout` milliseconds for the end of `process`, running the message loop meanwhile (process.c)."
function wait_process_handle(
    ld::PL_local_data, w::NamedTuple, process::Ptr{Cvoid}, timeout::UInt32
)::Tuple{Int, Int}
    while true
        wc = w.msg_wait(process, timeout)
        if wc == WAIT_OBJECT_0
            rc = w.get_exit_code(process)
            rc === nothing && w.win_error(ld, "GetExitCodeProcess")
            w.close_handle(process)
            return rc === nothing ? (0, 0) : (1, rc)
        elseif wc == WAIT_OBJECT_0 + 1
            # PeekMessage, TranslateMessage, DispatchMessage; false when a signal handler raised
            w.pump_messages(() -> PL_handle_signals(ld) < 0) || return (0, 0)
        elseif wc == PROC_WAIT_TIMEOUT
            return (WP_TIMEOUT, 0)
        else
            w.win_error(ld, "WaitForSingleObject")
            w.close_handle(process)
            return (0, 0)
        end
    end
end

"Put `exit(Code)` in `t`."
function _put_exit(ld::PL_local_data, t::term_t, rc::Int)::Bool
    n = PL_new_term_ref(ld)
    return PL_put_integer(ld, n, rc) &&
           PL_cons_functor(ld, t, _err_functor(ld, :exit, 1), n)
end

# PORT: process.c wait_for_pid as win_wait_for_pid
"Unify `code` with `exit(Code)` of the child `pid`, or `timeout` (process.c)."
function win_wait_for_pid(
    ld::PL_local_data{T}, w::NamedTuple, pid::Int, code::term_t, has_timeout::Bool,
    timeout::Float64
)::Bool where {T}
    h = find_process_from_pid(ld, pid, "process_wait")
    h == C_NULL && return false
    msecs = has_timeout ? unsafe_trunc(UInt32, timeout * 1000.0) : typemax(UInt32)     # INFINITE
    wc, rc = wait_process_handle(ld, w, h, msecs)
    wc == 0 && return false
    wc == WP_TIMEOUT && return PL_unify_atom(ld, code, mk_sym(T, :timeout))
    win_unregister_process(pid)
    t = PL_new_term_ref(ld)
    return _put_exit(ld, t, rc) && PL_unify(ld, code, t)
end

# PORT: process.c win_wait_success
"Wait for `process`; an exit code but 0 is `process_error(Exe, exit(Code))` (process.c)."
function win_wait_success(
    ld::PL_local_data{T}, w::NamedTuple, exe::T, process::Ptr{Cvoid}
)::Bool where {T}
    state, rc = wait_process_handle(ld, w, process, typemax(UInt32))
    state == 0 && return false
    rc == 0 && return true
    ex, n, code, pe = (PL_new_term_ref(ld) for _ in 1:4)
    if _put_exit(ld, code, rc) && PL_put_atom(ld, n, exe) &&
        PL_cons_functor(ld, pe, _err_functor(ld, :process_error, 2), n, code) &&
        PL_cons_functor(ld, ex, _err_functor(ld, :error, 2), pe, PL_new_term_ref(ld))
        return PL_raise_exception(ld, ex)
    end
    return false
end

# PORT: process.c create_pipes as win_create_pipes
"Make the pipes `info` asks for (process.c)."
function win_create_pipes(
    ld::PL_local_data{T}, w::NamedTuple, info::p_options{T}
)::Bool where {T}
    for i in 1:3
        s = info.streams[i]
        (s.term != 0 && s.type == std_pipe) || continue
        out = info.streams[2]
        if i == 3 && out.term != 0 && PL_compare(ld, out.term, s.term) == 0
            s.h0, s.h1 = out.h0, out.h1
        else
            p = w.create_pipe(1 << 13)                  # the child must inherit these handles
            p === nothing && return w.win_error(ld, "CreatePipe")
            s.h0, s.h1 = p
        end
    end
    return true
end

# PORT: process.c open_null_stream
"An inheritable handle on the device `nul` (process.c)."
open_null_stream(w::NamedTuple, access::UInt32)::Ptr{Cvoid} = w.open_nul(access)

# PORT: process.c console_app
"Whether the standard output is a console (process.c)."
function console_app(w::NamedTuple)::Bool
    h = w.get_std_handle(WIN32_STD_OUTPUT_HANDLE)
    return h != Ptr{Cvoid}(typemax(UInt)) && w.get_console_mode(h) !== nothing
end

# PORT: process.c on_terminal
"Whether the child gets the terminal of the window it is started from: a stream left alone, not detached, no window of its own (process.c)."
function on_terminal(info::p_options)::Bool
    (info.detached || info.window === true) && return false
    return any(s -> s.type == std_std, info.streams)
end

# PORT: process.c Sopen_handle
# DIVERGES: upstream gives the stream a copy of `Sfilefunctions` without the two seek functions; here a seek on it fails in the
# system, a pipe having no position. A handle the C library takes no file number for answers `nothing` (upstream would read NULL).
"A stream on the pipe handle `h` (process.c)."
Sopen_handle(w::NamedTuple, h::Ptr{Cvoid}, mode::String)::Union{Nothing, IOSTREAM} =
    first(w.swin_open_handle(h, mode))

"The handle the child gets for stream `i` of `info` (1 to 3): the `switch` do_create_process has three times (process.c)."
function _win_child_handle(
    w::NamedTuple, info::p_options, i::Int, console::Bool
)::Ptr{Cvoid}
    s = info.streams[i]
    mine, theirs = i == 1 ? (s.h1, s.h0) : (s.h0, s.h1)
    if s.type == std_stream
        w.set_handle_information(theirs, WIN32_HANDLE_FLAG_INHERIT, UInt32(1))
        return theirs
    elseif s.type == std_pipe
        w.set_handle_information(mine, WIN32_HANDLE_FLAG_INHERIT, UInt32(0))
        return theirs
    elseif s.type == std_null
        return open_null_stream(
            w, i == 1 ? XOS_GENERIC_READ % UInt32 : XOS_GENERIC_WRITE % UInt32
        )
    end
    # NULL leaves it to the pseudo console
    console && return C_NULL
    return w.get_std_handle(
        (WIN32_STD_INPUT_HANDLE, WIN32_STD_OUTPUT_HANDLE, WIN32_STD_ERROR_HANDLE)[i]
    )
end

# The three blocks that unify the parent's ends of the pipes; `open(i, h, mode)` makes the stream.
function _win_unify_pipes(
    ld::PL_local_data, w::NamedTuple, info::p_options, open::F
)::Bool where {F}
    st = info.streams
    rc = true
    for i in 1:3
        s = st[i]
        s.type == std_pipe || continue
        i == 3 && st[2].term != 0 && PL_compare(ld, st[2].term, s.term) == 0 && continue
        mine, theirs = i == 1 ? (s.h1, s.h0) : (s.h0, s.h1)
        w.close_handle(theirs)
        stream = rc ? open(i, mine, i == 1 ? "w" : "r") : nothing
        if stream === nothing
            w.close_handle(mine)
        else
            rc = PL_unify_stream(ld, s.term, stream)
        end
    end
    return rc
end

# SYNC 11.0.4: 4501cd6 (`win_create_process` of process.c, new there).
# DIVERGES: `w.create_process` is `CreateProcessW`, as below; `w.last_error()` is `GetLastError()`.
"""
Start the child. `CREATE_BREAKAWAY_FROM_JOB` is refused with `ERROR_ACCESS_DENIED` when this process runs in a job that does not allow
breaking away, as some shells and terminals make it: the child then stays in that job (process.c, 11.0.4).
"""
function win_create_process(
    w::NamedTuple, exe::Vector{UInt16}, line::Vector{UInt16}, flags::UInt32,
    env::Union{Nothing, Vector{UInt16}}, cwd::Union{Nothing, Vector{UInt16}},
    si::StartupInfoW
)::Union{Nothing, Tuple{Ptr{Cvoid}, Ptr{Cvoid}, Int}}
    while true
        pi = w.create_process(exe, line, flags, env, cwd, si)
        pi === nothing || return pi
        if (flags & CREATE_BREAKAWAY_FROM_JOB) != 0 &&
            w.last_error() == PROC_ERROR_ACCESS_DENIED
            flags &= ~CREATE_BREAKAWAY_FROM_JOB
            continue
        end
        return nothing
    end
end

# PORT: process.c do_create_process as win_do_create_process
# DIVERGES: `w.create_process(exe, line, flags, env, cwd, startup)` is `CreateProcessW` and answers `(process, thread, pid)` or
# `nothing`; the three equal `switch`es are `_win_child_handle`. A pipe that cannot be
# unified counts for all three streams (upstream does not keep the answer of the second in the first block).
"Start the child `info` describes: its streams, its job, and the wait for it (process.c)."
function win_do_create_process(
    ld::PL_local_data{T}, w::NamedTuple, info::p_options{T}
)::Bool where {T}
    si = StartupInfoW()
    si.cb = WIN32_SIZEOF_STARTUPINFOW
    flags = UInt32(0)
    console = nothing                                   # terminal we hold the console of
    attrs = C_NULL
    if on_terminal(info)
        input = w.user_stream(ld, 0)
        hpc = Swinpseudoconsole(input)
        if hpc != C_NULL
            attrs = Swinpseudoconsole_attributes(w, hpc)
            if attrs != C_NULL
                console = input
                si.lpAttributeList = attrs
                si.cb = WIN32_SIZEOF_STARTUPINFOEXW
                # Only EXTENDED_STARTUPINFO_PRESENT: CREATE_NO_WINDOW asks for a console of the child's own
                flags = EXTENDED_STARTUPINFO_PRESENT
                Sflush(w.user_stream(ld, 1))            # or it lands after the child's
                Sflush(w.user_stream(ld, 2))
            else
                Swinrelease_pseudoconsole(input)
            end
        end
    end
    if console === nothing
        window = info.window
        if window === nothing                           # MAYBE
            console_app(w) || (flags |= CREATE_NO_WINDOW)
        elseif !window
            flags |= CREATE_NO_WINDOW
        end
    end
    info.detached && (flags |= CREATE_BREAKAWAY_FROM_JOB)
    env = info.envp
    env === nothing || (flags |= CREATE_UNICODE_ENVIRONMENT)

    si.dwFlags = STARTF_USESTDHANDLES
    held = console !== nothing
    si.hStdInput = _win_child_handle(w, info, 1, held)
    si.hStdOutput = _win_child_handle(w, info, 2, held)
    si.hStdError = _win_child_handle(w, info, 3, held)
    # Nothing to hand over: let the console hand the child all three
    if held && all(s -> s.type == std_std, info.streams)
        si.dwFlags &= ~STARTF_USESTDHANDLES
    end

    cwd = info.cwd
    pi = win_create_process(                            # SYNC 11.0.4: 4501cd6
        w, _proc_units(info.exe), info.cmdline, flags,
        env === nothing ? nothing : win_environment_block(env),
        cwd === nothing ? nothing : _proc_units(cwd), si
    )
    Swinfree_pseudoconsole_attributes(w, attrs)
    if pi === nothing
        console === nothing || Swinrelease_pseudoconsole(console)
        return w.win_error(ld, "CreateProcess")
    end
    process, thread, pid = pi
    exe = info.exe_name::T
    w.close_handle(thread)
    if info.pipes > 0 && info.pid == 0
        # handed back in win_wait_for_process()
        pc = process_context{T}(PROCESS_MAGIC, 0, 0, zeros(Cint, 3), exe, process, console)
        PL_register_atom(ld, exe)
        return _win_unify_pipes(
            ld,
            w,
            info,
            (i, h, _) -> begin
                fd = w.open_osfhandle(h, PROC_O_BINARY)     # the lines of open_process_pipe
                i == 1 ? (info.streams[i].fd1 = fd) : (info.streams[i].fd0 = fd)
                open_process_pipe(ld, pc, info, i - 1, i == 1 ? 1 : 0)
            end
        )
    elseif info.pipes > 0
        if !_win_unify_pipes(ld, w, info, (_, h, mode) -> Sopen_handle(w, h, mode))
            Sdprintf(Serror(ld)::IOSTREAM, "FATAL ERROR: create_process/3\n")
            PL_halt(_query_gd(ld), ld, 1)
        end
    end
    job = info.detached ? w.create_job_object() : rootJob[]
    w.assign_process_to_job(job, process)
    if info.pid != 0                                    # handed back in unregister_process()
        win_register_process(pid, process, job, console)
        return PL_unify_integer(ld, info.pid, pid)
    end
    if fire_and_forget(info)                            # let the process go its own way
        w.close_handle(process)
        job == C_NULL || w.close_handle(job)
        console === nothing || Swinrelease_pseudoconsole(console)
        return true
    end
    rc = win_wait_success(ld, w, exe, process)
    console === nothing || Swinrelease_pseudoconsole(console)
    return rc
end

# PORT: process.c wait_for_process as win_wait_for_process
"Wait for the child of `pc` when its last pipe is closed (process.c)."
function win_wait_for_process(
    ld::PL_local_data{T}, w::NamedTuple, pc::process_context{T}
)::Bool where {T}
    pc.magic = 0
    rc = win_wait_success(ld, w, pc.exe_name, pc.handle)
    pc.console === nothing || Swinrelease_pseudoconsole(pc.console)      # the terminal takes it back
    PL_unregister_atom(ld, pc.exe_name)
    return rc
end

# PORT: process.c process_kill as win_process_kill
"End the child `pid` with exit code 255 (process.c)."
function win_process_kill(ld::PL_local_data, w::NamedTuple, pid::Int)::Bool
    h = find_process_from_pid(ld, pid, "process_kill")
    h == C_NULL && return false
    w.terminate_process(h, 255) && return true
    return w.win_error(ld, "TerminateProcess")
end

# PORT: process.c process_group_kill as win_process_group_kill
# DIVERGES: upstream goes on after the existence error of `find_job_from_pid` and answers true with it pending; here that is false.
"End the job of the child `pid`, and this process when it is the root job (process.c)."
function win_process_group_kill(ld::PL_local_data, w::NamedTuple, pid::Int)::Bool
    job = find_job_from_pid(ld, pid, "process_group_kill")
    job == C_NULL && return false
    w.terminate_job(job, 255)
    # For consistency, if you try to kill the process group of the root process then exit.
    job == rootJob[] && w.exit(255)
    return true
end

if Sys.iswindows()
    "The entries of the environment of this process."
    function _win_environ()::Vector{Vector{UInt8}}
        p = @ccall "kernel32".GetEnvironmentStringsW()::Ptr{UInt16}
        p == C_NULL && return Vector{UInt8}[]
        n = 1
        while !(unsafe_load(p, n) == 0 && unsafe_load(p, n + 1) == 0)
            n += 1
        end
        b = UInt16[unsafe_load(p, i) for i in 1:(n + 1)]
        @ccall "kernel32".FreeEnvironmentStringsW(p::Ptr{UInt16})::WIN_BOOL
        return _win_environ_entries(b)
    end

    "`MsgWaitForMultipleObjects(1, &h, false, timeout, QS_ALLINPUT)`."
    function _proc_msg_wait(h::Ptr{Cvoid}, timeout::UInt32)::Int
        hs = Ref(h)
        return Int(
            @ccall gc_safe = true "user32".MsgWaitForMultipleObjects(
                1::UInt32, hs::Ref{Ptr{Cvoid}}, 0::WIN_BOOL, timeout::UInt32,
                WIN32_QS_ALLINPUT::UInt32
            )::UInt32
        )
    end

    "The bytes of a `SECURITY_ATTRIBUTES` (<minwinbase.h>: 24 bytes) that lets the child inherit the handle."
    _proc_inherit()::Vector{UInt64} = UInt64[24, 0, 1]

    "`CreatePipe(&r, &w, &sa, size)` with inheritable ends, `nothing` when it fails."
    function _proc_create_pipe(size::Int)::Union{Nothing, NTuple{2, Ptr{Cvoid}}}
        r, wr = Ref{Ptr{Cvoid}}(C_NULL), Ref{Ptr{Cvoid}}(C_NULL)
        rc = @ccall "kernel32".CreatePipe(
            r::Ref{Ptr{Cvoid}}, wr::Ref{Ptr{Cvoid}}, _proc_inherit()::Ptr{UInt64},
            size::UInt32
        )::WIN_BOOL
        return rc == 0 ? nothing : (r[], wr[])
    end

    "`CreateFile(\"nul\", access, FILE_SHARE_READ|FILE_SHARE_WRITE, &sa, OPEN_EXISTING, 0, NULL)`."
    _proc_open_nul(access::UInt32)::Ptr{Cvoid} = @ccall "kernel32".CreateFileW(
        _win32_z(_win32_w("nul"))::Ptr{UInt16}, access::UInt32,
        XOS_FILE_SHARE_RW::UInt32,
        _proc_inherit()::Ptr{UInt64}, XOS_OPEN_EXISTING::UInt32, 0::UInt32,
        C_NULL::Ptr{Cvoid}
    )::Ptr{Cvoid}

    _proc_ptr(::Nothing) = Ptr{UInt16}(C_NULL)
    _proc_ptr(v::Vector{UInt16}) = pointer(v)

    "`CreateProcessW` with inherited handles: `(process, thread, pid)`, or `nothing`."
    function _proc_create_process(
        exe::Vector{UInt16}, line::Vector{UInt16}, flags::UInt32,
        env::Union{Nothing, Vector{UInt16}}, cwd::Union{Nothing, Vector{UInt16}},
        si::StartupInfoW
    )::Union{Nothing, Tuple{Ptr{Cvoid}, Ptr{Cvoid}, Int}}
        zexe = _win32_z(exe)
        zline = isempty(line) ? nothing : _win32_z(line)
        zcwd = cwd === nothing ? nothing : _win32_z(cwd)
        s = Ref(_win32_startupinfo(si))
        info = Ref(WIN32_PROCESS_INFORMATION(C_NULL, C_NULL, 0, 0))
        rc = GC.@preserve zline zcwd env @ccall "kernel32".CreateProcessW(
            zexe::Ptr{UInt16}, _proc_ptr(zline)::Ptr{UInt16}, C_NULL::Ptr{Cvoid},
            C_NULL::Ptr{Cvoid}, 1::WIN_BOOL, flags::UInt32, _proc_ptr(env)::Ptr{UInt16},
            _proc_ptr(zcwd)::Ptr{UInt16}, s::Ref{WIN32_STARTUPINFOEXW},
            info::Ref{WIN32_PROCESS_INFORMATION}
        )::WIN_BOOL
        rc == 0 && return nothing
        return (info[].hProcess, info[].hThread, Int(info[].dwProcessId))
    end

    "The calls of Windows the functions above make."
    const PROCESS_WIN32 = (
        create_job_object=() -> (@ccall "kernel32".CreateJobObjectW(
            C_NULL::Ptr{Cvoid}, C_NULL::Ptr{UInt16}
        )::Ptr{Cvoid}),
        set_information_job_object=(job, class, info) ->
            (@ccall "kernel32".SetInformationJobObject(
                job::Ptr{Cvoid}, class::Cint, info::Ptr{UInt8}, length(info)::UInt32
            )::WIN_BOOL) != 0,
        assign_process_to_job=(job, h) ->
            (@ccall "kernel32".AssignProcessToJobObject(
                job::Ptr{Cvoid}, h::Ptr{Cvoid}
            )::WIN_BOOL) != 0,
        terminate_process=(h, code) ->
            (@ccall "kernel32".TerminateProcess(
                h::Ptr{Cvoid}, code::UInt32
            )::WIN_BOOL) != 0,
        terminate_job=(job, code) ->
            (@ccall "kernel32".TerminateJobObject(
                job::Ptr{Cvoid}, code::UInt32
            )::WIN_BOOL) != 0,
        exit=exit,
        msg_wait=_proc_msg_wait,
        pump_messages=win32_pump_messages,
        get_exit_code=win32_get_exit_code,
        close_handle=win32_close_handle,
        get_std_handle=win32_get_std_handle,
        get_console_mode=win32_get_console_mode,
        set_handle_information=win32_set_handle_information,
        create_pipe=_proc_create_pipe,
        open_nul=_proc_open_nul,
        create_process=_proc_create_process,
        last_error=win32_get_last_error,
        open_osfhandle=(h, flags) -> Cint(Swin_open_osfhandle(h, flags)),
        swin_open_handle=Swin_open_handle,
        user_stream=(ld, n) -> (Suser_input, Suser_output, Suser_error)[n + 1](ld),
        win_error=win_error,
        attribute_list_size=win32_attribute_list_size,
        malloc=PL_malloc,
        free=PL_free,
        init_attribute_list=win32_init_attribute_list,
        update_pseudoconsole=win32_update_pseudoconsole,
        delete_attribute_list=win32_delete_attribute_list
    )
end
