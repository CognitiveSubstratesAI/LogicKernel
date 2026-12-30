# UPSTREAM: swipl-devel src/os/pl-cstack.c @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: a port of the pin's src/os/pl-cstack.c, the fallback block, read from the pin (git show 18168e62) for this file
#
# CSTACK (pl-cstack.c), lane F: C-stack backtraces (libbacktrace, libunwind, execinfo, dbghelp), the fatal-signal handler and the
# C-stack size of a thread. The dbghelp block (`__WINDOWS__`, lines 439-797: `backtrace`, `win_save_backtrace`, the exception filter
# that `initBackTrace` sets) has no code here: Julia's runtime calls `SymInitialize` at its start and keeps the handler open (julia v1.13.5,
# src/stackwalk.c:616, jl_init_stackwalk), and a process "should not call it again unless it calls SymCleanup first" (the documentation of
# SymInitialize), which would take the symbols away from Julia's own traces; it also calls `SetUnhandledExceptionFilter` for its report
# (src/signals-win.c:652). The C frames of this process are Julia's, which the kernel cannot name as upstream does, so what is ported is the pin's FALLBACK block
# (`#ifndef BTRACE_DONE`, pl-cstack.c lines 925-1001), the code an upstream build without a backtrace library runs:
#   - save_backtrace / btrace_destroy / print_c_backtrace / initBackTrace do nothing, as upstream's fallbacks do;
#   - print_backtrace / print_backtrace_named print "C-stack dumps are not supported on this platform" (upstream's own text), collected
#     on the local data's messages (`_qlf_Sdprintf!`) as the kernel's other `Sdprintf`s are, so the refusal is visible, never silent;
#   - sigCrashHandler (the fatal-signal handler) is the `BTRACE_DONE` arm's: the report, the exit hooks, the end of the process;
#   - CStackSize asks the C library for the C stack of this thread (`getrlimit(RLIMIT_STACK)`, `pthread_getattr_np`).
# c_backtrace_clear/0 and c_backtrace_print/1 are registered only under `O_DEBUG && BTRACE_DONE` (BTRACE_PREDS) and
# `BeginPredDefs(cbtrace)` is empty at the pin otherwise: a release build, which is what the oracle is, has neither predicate, so the
# table `PL_predicates_from_cbtrace` (CSTACK1, below) is empty and holds neither.
# DIVERGES (file-wide): the message's `__FILE__:__LINE__` prefix is the pin's file and the line of the `Sdprintf` (os/pl-cstack.c:943 and :949);
# a C build prints its build-time path of the file, which the kernel has not.

"The fallback's message for `print_backtrace` (pl-cstack.c:943)."
# No upstream twin (a comment, not a header line): the text the fallback's `Sdprintf` formats (`"%s:%d C-stack dumps are not supported on this platform\n"`), the file and line
# being the pin's.
const _CSTACK_UNSUPPORTED_BACKTRACE = "os/pl-cstack.c:943 C-stack dumps are not supported on this platform\n"
"The fallback's message for `print_backtrace_named` (pl-cstack.c:949)."
const _CSTACK_UNSUPPORTED_BACKTRACE_NAMED = "os/pl-cstack.c:949 C-stack dumps are not supported on this platform\n"

# PORT: pl-cstack.c save_backtrace
# (the fallback: `return NULL`; a `btrace *` is `nothing`)
"A saved C backtrace of `why`: none, there is no C stack to unwind (the fallback returns NULL)."
function save_backtrace(why::String)::Nothing
    return nothing
end

# PORT: pl-cstack.c btrace_destroy
"Free a saved backtrace: the fallback's body is empty."
function btrace_destroy(bt::Nothing)::Nothing
    return nothing
end

# PORT: pl-cstack.c print_backtrace
"Print the last `last` saved backtraces: the fallback's message, collected on the local data."
function print_backtrace(ld::PL_local_data{T}, last::Int)::Nothing where {T}
    _qlf_Sdprintf!(ld, _CSTACK_UNSUPPORTED_BACKTRACE)
    return nothing
end

# PORT: pl-cstack.c print_backtrace_named
"Print the backtrace saved under `why`: the fallback's message, collected on the local data."
function print_backtrace_named(ld::PL_local_data{T}, why::String)::Nothing where {T}
    _qlf_Sdprintf!(ld, _CSTACK_UNSUPPORTED_BACKTRACE_NAMED)
    return nothing
end

# PORT: pl-cstack.c print_c_backtrace
"Save and print a C backtrace of `why`: the fallback's body is empty."
function print_c_backtrace(why::String)::Nothing
    return nothing
end

# PORT: pl-cstack.c initBackTrace
"Install the fatal-signal handlers: the fallback's body is empty."
function initBackTrace()::Nothing
    return nothing
end

# PORT: pl-cstack.c sigCrashHandler
# (swipl-devel 18168e629eab, src/os/pl-cstack.c:825-880: the `BTRACE_DONE` arm, which the oracle's build runs, not the fallback block
# the rest of this file ports)
# DIVERGES: (1) the database and the local data are arguments. (2) The `signal(.., SIG_DFL)` lines and `kill(pid, sig)` are made where the OS
# handlers are installed (`initOSSignals!`), as in `terminate_handler`; elsewhere the kill is the seam `_halt_exit!` with `128+sig`, the status a
# shell reports for a process killed by `sig`, and where the seam is off the call returns. The default action of `sig` itself is set right before
# the kill, and that of the memory fault is not set for another `sig`: Julia's threads stop at a collection by a memory fault its handler catches.
# (3) `alarm(10)` is sent only where the process really ends next (`gd.halt_exit`). (4) `c_stack_low` has no twin.
"The fatal-signal handler: report the signal and the context it came in, run the exit hooks with `128+sig`, then end the process as the signal would (pl-cstack.c)."
function sigCrashHandler(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sig::Int
)::Nothing where {T}
    os = gd.signals_handlers[SIGNAL_INDEX(sig)].os
    if os !== nothing && gd.halt_exit
        set_sighandler(os, SIGALRM, OSIG_DFL)               # signal(SIGALRM, SIG_DFL)
        set_sighandler(os, 6, OSIG_DFL)                     # signal(SIGABRT, SIG_DFL)
    end
    @static if Sys.isunix()
        gd.halt_exit && ccall(:alarm, Cuint, (Cuint,), 10)  # alarm(10): try to avoid deadlocks
    end

    Sdprintf(
        Serror(ld)::IOSTREAM, "\nERROR: Received fatal signal %d (%s)\n",
        sig, signal_name(sig)
    )
    save_backtrace("crash")
    printCrashContext(gd, ld, "crash")

    Sdprintf(Serror(ld)::IOSTREAM, "Running on_halt hooks with status %d\n", 128 + sig)
    run_on_halt!(ld, gd.os_exit_hooks, 128 + sig)

    Sdprintf(
        Serror(ld)::IOSTREAM, "Killing %d with default signal handlers\n",
        _signal_pid()
    )
    os !== nothing && gd.halt_exit && _os_kill_default(sig)
    _halt_exit!(gd, 128 + sig)                              # kill(pid, sig)
    return nothing
end

# ORIGINAL (S13RULE1M): the `pid` of `sigCrashHandler`: `syscall(__NR_gettid)` where the build finds it (Linux), else `getpid()`.
"The number `sigCrashHandler` prints and signals: the thread id on Linux, else the process id."
_signal_pid()::Int = Sys.islinux() ? Int(gettid()) : Int(Base.Libc.getpid())

# ----- S13FOLD2: a signal that prints the Prolog stacks (audit D-1757) -----
# DIVERGES (the owner's answer): swipl-devel's scripts/swipl-bt attaches gdb to a running process and lets it call `PL_backtrace_string`. Here
# the process prints itself: `OS_SIGNAL_STACK` (src/pl-setup.jl) makes every thread print its number, its name and the text of
# `PL_backtrace` to stderr, and the process goes on. A thread prints when it next looks for signals (`handleSignals`), so one that is inside a long built-in
# or that Julia compiles for prints after it. The main thread in a wait prints at once, from another task and so without the goals' arguments
# (`PL_BT_SAFE`).
# scripts/swipl-bt writes its options to `/tmp/swipl-bt.<pid>` before it sends the signal. The file is read only when its owner is the
# user of this process; without it a thread prints ten goals with their arguments, the script's own defaults.

"The options of scripts/swipl-bt in `path`, which is removed: the thread (0: all), whether the threads are only listed, and the request."
function _read_backtrace_request(path::String)::Tuple{Int, Bool, backtrace_request}
    depth, flags, thread, list, out = 10, 0, 0, false, ""
    try
        st = lstat(path)
        if isfile(st) && st.uid == ccall(:geteuid, Cuint, ())
            for line in eachline(path)
                key, value = first(split(line, ' '; limit=2)),
                last(split(line, ' '; limit=2))
                key == "depth" && (depth = something(tryparse(Int, value), depth))
                key == "flags" && (flags = something(tryparse(Int, value), flags))
                key == "thread" && (thread = something(tryparse(Int, value), thread))
                key == "info" && (list = true)
                key == "out" && (out = String(value))
            end
            rm(path; force=true)
        end
    catch                                               # an unreadable file: the defaults
    end
    return thread, list, backtrace_request(depth, flags & (PL_BT_SAFE | PL_BT_USER), out)
end

# Upstream has one `Serror` for the process, and its lock keeps the text of one thread's `Sdprintf` whole. Here every engine has a
# stream of its own over file descriptor 2, so the threads' stacks are kept apart by `L_MISC`; the stream's lock, as in `Svdprintf`,
# collects the bytes of the unbuffered stream.
"Write `text` to stderr as one piece among the threads, and to the end of the file `out` unless that is empty."
function _write_backtrace(
    gd::PL_global_data, ld::PL_local_data, text::String, out::String
)::Nothing
    PL_LOCK(gd, L_MISC)
    try
        s = Serror(ld)
        if s !== nothing && Slock(s) == 0
            PutString(text, s)
            Sflush(s)
            Sunlock(s)
        end
        if !isempty(out)
            try
                open(io -> write(io, text), out, "a")
            catch                                       # no such directory: stderr has the text
            end
        end
    finally
        PL_UNLOCK(gd, L_MISC)
    end
    return nothing
end

"`Thread: 1 (main)`, as `printCrashContext` names a thread (pl-init.c)."
function _backtrace_thread_line(ld::PL_local_data{T}, tid::Int)::String where {T}
    alias = PL_get_thread_alias(ld, tid)
    return string(
        "Thread: ", tid, " (", alias === nothing ? "" : _message_text(alias::T), ")\n"
    )
end

"Serve `OS_SIGNAL_STACK` in the engine `ld`: ask every thread for its stack; with `waiting` (`ld` is in a wait) print that of `ld` at once."
function request_backtraces!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, waiting::Bool
)::Nothing where {T}
    thread, list, request = _read_backtrace_request(
        string("/tmp/swipl-bt.", Base.Libc.getpid())
    )
    found = false
    lines = ""
    for tid in 1:gd.thread.highest_id
        info = gd.thread.infos[tid]
        (info === nothing || !info.has_tid || !is_alive(info.status)) && continue
        (thread == 0 || thread == tid) || continue
        found = true
        if list
            lines = string(lines, _backtrace_thread_line(ld, tid))
            continue
        end
        @atomic info.backtrace_wanted = request
        if waiting && info === ld.thread_info
            # (inference barrier, docs/architecture.md "The recursive group")
            Base.invokelatest(print_requested_backtrace, gd, ld, true)::Nothing
        else
            PL_thread_raise(ld, tid, SIG_THREAD_SIGNAL)
        end
    end
    found || (lines = string("No thread ", thread, "\n"))
    isempty(lines) || _write_backtrace(gd, ld, lines, request.out)
    return nothing
end

"Print the stack of `ld`'s thread if it was asked for; `safe`: another task runs this, so no goal is written with its arguments."
function print_requested_backtrace(
    gd::PL_global_data{T}, ld::PL_local_data{T}, safe::Bool
)::Nothing where {T}
    info = ld.thread_info::PL_thread_info{T}
    request = @atomicswap info.backtrace_wanted = nothing
    request === nothing && return nothing
    flags = safe ? request.flags | PL_BT_SAFE : request.flags
    raised = ld.exception_term != 0
    olimit = ld.depth_info_limit
    ld.depth_info_limit = DEPTH_NO_LIMIT
    text = PL_backtrace_string(ld, request.depth, flags)
    ld.depth_info_limit = olimit
    !raised && ld.exception_term != 0 && PL_clear_exception(ld)
    _write_backtrace(
        gd, ld,
        string(_backtrace_thread_line(ld, info.pl_tid), text === nothing ? "" : text),
        request.out
    )
    return nothing
end

# PORT: pl-cstack.c addr2line
# DIVERGES: upstream's `bool addr2line(void *addr, char *buf, size_t size)` fills `buf` with
# the `addr2line(1)` or `dladdr` description of a C function's address and answers whether
# it did. A foreign function of the kernel is a Julia function: it has no C address, no
# shared object and no symbol table, so `dladdr` has nothing to describe. The answer is
# that of a build without `HAVE_DLADDR` (`return false`): `nothing`, where upstream's true
# comes with the text.
"The `addr2line` text of the C function at `addr`: `nothing` here (pl-cstack.c)."
function addr2line(addr::Integer)::Union{Nothing, String}
    return nothing
end

# ---- CSTACK1: the pure logic of the build-dependent blocks (execinfo store, c_stack_info, addr2line line parser) --------------------
# The fallback block above is the kernel's configuration (`BTRACE_DONE` undefined). Under `BTRACE_DONE` upstream keeps the last
# `SAVE_TRACES` labelled backtraces in a ring (`struct btrace`, per thread on `LD->btrace_store`). The ring's bookkeeping, the text a
# saved trace prints, the per-thread `c_stack_info` and the parsers of addr2line(1)'s/atos(1)'s answers are pure logic; they are ported
# BELOW as free-standing functions, NOT wired into `save_backtrace`/`print_backtrace` above (those keep the fallback's behaviour, which
# `test_cstack.jl` and `test_htable.jl` pin). What has no Julia twin (the libunwind and dbghelp layouts, `win_save_backtrace`, the
# fork/socketpair/popen machinery of `addr2line2`) is classified in evidence/CSTACK1/table.md.

"How many backtraces the ring keeps (pl-cstack.c: `SAVE_TRACES`)."
const SAVE_TRACES = 10

# ORIGINAL: `struct btrace` of the execinfo block (pl-cstack.c:243-249), the layout of a glibc build (the oracle's). Slots are numbered
# from 0 as in C, the vectors are 1-based: slot `i` is element `i+1`. A NULL `retaddr[i]` is an empty vector, a NULL `why[i]` is `nothing`.
"The ring of the last `SAVE_TRACES` saved backtraces: frames, label and size of each, the next slot to fill, and whether it is shared on `LD`."
mutable struct btrace
    retaddr::Vector{Vector{UInt64}}
    why::Vector{Union{Nothing, String}}
    sizes::Vector{Int}
    current::Int
    shared::Bool
end

"A zeroed ring (upstream: `malloc` then `memset(s, 0, sizeof(*s))`)."
function btrace()
    return btrace(
        [UInt64[] for _ in 1:SAVE_TRACES],
        Union{Nothing, String}[nothing for _ in 1:SAVE_TRACES],
        zeros(Int, SAVE_TRACES),
        0,
        false
    )
end

# ORIGINAL: `LD->btrace_store`. PL_local_data has no such field (adding one needs every constructor site, and nothing else reads it), so
# the one field this file touches is a holder of its own; `nothing` in place of the holder stands for `!HAS_LD`.
"The local data's `btrace_store` (pl-cstack.c: `LD->btrace_store`)."
mutable struct btrace_store_ref
    store::Union{Nothing, btrace}
end

"An empty holder (a thread that has saved no backtrace)."
btrace_store_ref() = btrace_store_ref(nothing)

# PORT: pl-cstack.c get_trace_store
# DIVERGES: `HAS_LD` is `ld !== nothing` (the holder of `LD->btrace_store`); a `malloc` that fails (NULL) cannot fail here.
"The thread's ring, made shared on first use; without local data a fresh unshared ring if `create`, else `nothing`."
function get_trace_store(
    ld::Union{Nothing, btrace_store_ref}, create::Bool
)::Union{Nothing, btrace}
    if ld !== nothing
        if ld.store === nothing
            s = btrace()
            s.shared = true
            ld.store = s
        end
        return ld.store
    elseif create
        return btrace()
    end
    return nothing
end

# PORT: pl-cstack.c next_btrace_id
# DIVERGES: upstream's `COMPARE_AND_SWAP` loop (the ring is touched from a signal handler) is one step: a Julia task has no signal
# handler interrupting it, so the compare-and-swap cannot fail.
"The slot to fill now (0 to `SAVE_TRACES`-1); `bt.current` becomes the slot after it, wrapping to 0."
function next_btrace_id(bt::btrace)::Int
    current = bt.current
    next = current + 1
    if next == SAVE_TRACES
        next = 0
    end
    bt.current = next
    return current
end

# ORIGINAL: the body of the execinfo `save_backtrace` (pl-cstack.c:324-342) behind `get_trace_store`, split out because `save_backtrace`
# above keeps the fallback's body. `frames` is `backtrace(array, 100)`'s result (at most 100 are kept); returns the slot used.
"Store `frames` and the label `why` in the next slot of the ring; returns the slot."
function _btrace_save!(bt::btrace, why::String, frames::Vector{UInt64})::Int
    current = next_btrace_id(bt)
    n = min(length(frames), 100)
    bt.sizes[current + 1] = n
    bt.retaddr[current + 1] = frames[1:n]
    bt.why[current + 1] = why
    return current
end

"`%p` of glibc's printf: `(nil)` for 0, else `0x` and the lower-case hex digits."
function _cstack_fmt_ptr(addr::UInt64)::String
    return addr == 0 ? "(nil)" : string("0x", string(addr; base=16))
end

# ORIGINAL: the default `addr2line` of `print_trace` and its caller: `addr2line` above (the false branch of upstream's `addr2line`,
# pl-cstack.c:1494-1509 with no `dladdr` answer): the kernel's frames are Julia's, there is no object file to ask. `print_trace`
# takes another function for the found branch.
"No answer for a C return address: what `addr2line` answers here."
_cstack_no_addr2line(addr::UInt64)::Union{Nothing, String} = addr2line(addr)

# PORT: pl-cstack.c print_trace
# DIVERGES: `Sdprintf` is `_qlf_Sdprintf!` (one collected message per call); `addr2line` is a keyword (upstream's global function): it
# returns the frame's description or `nothing`; the default has no answer, so each frame prints the `???` branch.
"Print the trace in slot `me` of `bt`: its label and one line per frame, or `No stack trace`."
function print_trace(
    ld::PL_local_data{T}, bt::btrace, me::Int; addr2line::F=_cstack_no_addr2line
)::Nothing where {T, F}
    why = bt.why[me + 1]
    if why !== nothing
        _qlf_Sdprintf!(ld, "C-stack trace labeled \"$(why)\":\n")
        for i in 0:(bt.sizes[me + 1] - 1)
            addr = bt.retaddr[me + 1][i + 1]
            buf = addr2line(addr)
            if buf !== nothing
                _qlf_Sdprintf!(ld, "  [$(i)] $(buf) [$(_cstack_fmt_ptr(addr))]\n")
            else
                _qlf_Sdprintf!(ld, "  [$(i)] ??? [$(_cstack_fmt_ptr(addr))]\n")
            end
        end
    else
        _qlf_Sdprintf!(ld, "No stack trace\n")
    end
    return nothing
end

# PORT: pl-cstack.c bstore_print_backtrace_named
# DIVERGES: none beyond `print_trace`'s. The scan is upstream's: from the newest slot (`current-1`) down, wrapping, until `--me` meets
# `current-1` again (an un-normalised comparison, which still visits every slot once).
"Print the newest trace labelled `why`; none: the message `No backtrace named <why>`. `bt === nothing` prints nothing."
function bstore_print_backtrace_named(
    ld::PL_local_data{T}, bt::Union{Nothing, btrace}, why::String;
    addr2line::F=_cstack_no_addr2line
)::Nothing where {T, F}
    if bt !== nothing
        me = bt.current - 1
        while true
            if me < 0
                me += SAVE_TRACES
            end
            w = bt.why[me + 1]
            if w !== nothing && w == why
                print_trace(ld, bt, me; addr2line=addr2line)
                return nothing
            end
            me -= 1
            if me == bt.current - 1
                _qlf_Sdprintf!(ld, "No backtrace named $(why)\n")
                break
            end
        end
    end
    return nothing
end

# ORIGINAL: `struct c_stack_info` (pl-cstack.h:39-43); `base` is the address as a `UInt64`.
"The C stack of a thread: `initialised`, its `base` address and its `size`."
mutable struct c_stack_info
    initialised::Bool
    base::UInt64
    size::UInt64
end

"A zeroed `c_stack_info` (upstream: `malloc` then `memset(cinfo, 0, sizeof(*cinfo))`)."
c_stack_info() = c_stack_info(false, 0, 0)

# ORIGINAL: stands for the pthread key `c_stack_key` (pl-cstack.c:1010): the key of the task's local storage.
const _C_STACK_KEY = :lk_c_stack_info

# PORT: pl-cstack.c c_stack_create_key
# DIVERGES: `pthread_key_create(&c_stack_key, free)` makes the key; the task-local storage needs none (its key is `_C_STACK_KEY`) and
# its value is freed by the garbage collector, so the body is empty.
"Create the key of the per-thread `c_stack_info`: nothing to do for the task-local storage."
function c_stack_create_key()::Nothing
    return nothing
end

# PORT: pl-cstack.c thread_c_stack_info
# DIVERGES: `pthread_setspecific`/`pthread_getspecific` are `task_local_storage` (a task, not an OS thread, owns the entry);
# `pthread_once` is the (empty) `c_stack_create_key()`; `outOfCore()` on a failed `malloc` cannot happen.
"Set (`cinfo` given) or get the task's `c_stack_info`, making a zeroed one the first time."
function thread_c_stack_info(cinfo::Union{Nothing, c_stack_info})::c_stack_info
    c_stack_create_key()
    if cinfo !== nothing
        task_local_storage(_C_STACK_KEY, cinfo)
        return cinfo
    end
    existing = get(task_local_storage(), _C_STACK_KEY, nothing)
    if existing isa c_stack_info
        return existing
    end
    fresh = c_stack_info()
    task_local_storage(_C_STACK_KEY, fresh)
    return fresh
end

# PORT: pl-cstack.c round_pages as _cstack_round_pages
# (pl-cstack.c's `static round_pages`, a twin of pl-thread.c's, which wip/thra3 ports as `round_pages(::Integer)::Int`; this one
# keeps a private name and `size_t` wrapping so that the two ports do not share a method table: unify when thra3 lands.)
# `sysconf(_SC_PAGESIZE)` is `Sys.PAGESIZE` (the fallback 8192 for a failing `sysconf` cannot happen); `ROUND(n, psize)` is pl-incl.h:621's
# `(n + psize - 1) & ~(psize - 1)`.
"`n` rounded up to a multiple of the page size."
function _cstack_round_pages(n::UInt64)::UInt64
    psize = UInt64(Sys.PAGESIZE)
    return (n + (psize - 1)) & ~(psize - 1)
end

# PORT: pl-cstack.c c_stack_base
# DIVERGES: upstream takes the address of its own local variable (`(size_t)&cinfo`) as the top of the stack; a Julia task has no such
# address, so the caller passes it as `local_addr`. `base` wraps as the `size_t` subtraction does.
"Derive `cinfo.base` from the stack top (`local_addr` rounded up to a page) and `cinfo.size`, if the size is known and the base is not."
function c_stack_base(cinfo::c_stack_info, local_addr::UInt64)::Nothing
    if cinfo.base == 0 && cinfo.size != 0
        top = _cstack_round_pages(local_addr)
        cinfo.base = top - cinfo.size
    end
    return nothing
end

const _RLIMIT_STACK = Cint(3)          # <sys/resource.h> RLIMIT_STACK (Linux, the BSDs)
const _RLIM_INFINITY = typemax(UInt64)  # <sys/resource.h> RLIM_INFINITY (glibc, a 64-bit rlim_t)

# ORIGINAL: the `pthread_getattr_np` calls of `CStackSize`, which `_note_c_stack_floor!` makes too. For the first thread glibc takes the
# low end from `/proc/self/maps`: the limit of the process, or the end of the next mapping below when that is nearer.
"The low end and the size of the C stack of the thread that runs the task; two zeros when they are not known."
function _pthread_stack()::Tuple{UInt64, UInt64}
    @static if Sys.islinux()
        attr = zeros(UInt64, 16)                            # pthread_attr_t: 56 bytes (x86_64), 64 (aarch64)
        self = ccall(:pthread_self, Culong, ())
        if ccall(:pthread_getattr_np, Cint, (Culong, Ptr{UInt64}), self, attr) == 0
            base = Ref{UInt64}(0)
            size = Ref{Csize_t}(0)
            ccall(
                :pthread_attr_getstack,
                Cint,
                (Ptr{UInt64}, Ref{UInt64}, Ref{Csize_t}),
                attr,
                base,
                size
            )
            ccall(:pthread_attr_destroy, Cint, (Ptr{UInt64},), attr)
            return (base[], UInt64(size[]))
        end
    end
    return (UInt64(0), UInt64(0))
end

# PORT: pl-cstack.c CStackSize
# DIVERGES: (1) `info->c_stack` is not a member of `PL_thread_info` (no OS thread identity is kept): the record is the task's, through
# `thread_c_stack_info`, which is what upstream stores in that member. (2) `&cinfo`, the address of a local, is the frame address
# (`llvm.frameaddress`). (3) `info->tid` does not exist: the other threads' arm asks `pthread_self()`, the OS thread the task runs on
# now, so the figures are that thread's stack and not the task's own. The answer of a build without O_PLMT (NULL) has no arm: the
# kernel is the threaded build.
"The C stack of this thread (pl-cstack.c): `getrlimit(RLIMIT_STACK)` for thread 1, the pthread attributes for the others."
function CStackSize(ld::PL_local_data{T})::c_stack_info where {T}
    info = ld.thread_info
    cinfo = thread_c_stack_info(nothing)
    if !cinfo.initialised
        cinfo = thread_c_stack_info(cinfo)
        if cinfo.size != 0 && cinfo.base == 0
            c_stack_base(cinfo, _cstack_local_address())
        elseif info.pl_tid == 1
            @static if !Sys.iswindows()                     # HAVE_GETRLIMIT
                rlim = UInt64[0, 0]                         # struct rlimit {rlim_cur, rlim_max}
                if ccall(:getrlimit, Cint, (Cint, Ptr{UInt64}), _RLIMIT_STACK, rlim) == 0 &&
                    rlim[1] != _RLIM_INFINITY && rlim[1] != 0
                    cinfo.size = rlim[1]
                    c_stack_base(cinfo, _cstack_local_address())
                end
            end
        else
            @static if Sys.islinux()                        # HAVE_PTHREAD_GETATTR_NP
                base, size = _pthread_stack()
                if size != 0
                    cinfo.base = base
                    cinfo.size = size
                end
            end
        end
        cinfo.initialised = true
    end
    return cinfo
end

# ORIGINAL: what `(char*)&cinfo - (char*)cinfo->base` of `stack_avail` (pl-thread.c:9275) is for a Julia task. A task runs on a stack of
# its own, and the runtime knows where it is: `jl_active_task_stack` (julia_gcext.h:142; JuliaLang/julia v1.13.5, src/task.c:356-404).
#   * `total_start` is the lowest address of the stack: `stkbuf` (:372); for the first thread's root task `stkbuf` lies 3000000 bytes too
#     low (:1582) and the call adds them again (:380-381), so it is the real limit of the process stack there; with copied stacks
#     (JULIA_COPY_STACKS) it is `stackbase - stacksize` of the OS thread (:368).
#   * `active_start` is `jl_get_frame_addr()` when the task is the current one (:400-403): the frame of the call itself.
#   * all four are 0 for a task that is not started or has no stack (:360-364, :393-398). The running task is started: the root task by
#     jl_init_root_task (:1604), a spawned one before its function is entered.
# The call allocates nothing, takes no lock and is no safepoint (JL_NOTSAFEPOINT), so it is safe on the root task and on a spawned one.
"The bytes between the running frame and the low end of the task's stack; the largest `UInt` when the runtime does not know the stack."
function _task_stack_room()::UInt
    here = Ref{Ptr{UInt8}}(C_NULL)
    active_end = Ref{Ptr{UInt8}}(C_NULL)
    base = Ref{Ptr{UInt8}}(C_NULL)
    total_end = Ref{Ptr{UInt8}}(C_NULL)
    task = current_task()
    GC.@preserve task ccall(
        :jl_active_task_stack,
        Cvoid,
        (Ptr{Cvoid}, Ref{Ptr{UInt8}}, Ref{Ptr{UInt8}}, Ref{Ptr{UInt8}}, Ref{Ptr{UInt8}}),
        pointer_from_objref(task),                          # jl_task_t *
        here,
        active_end,
        base,
        total_end
    )
    base[] == C_NULL && return typemax(UInt)
    @assert here[] > base[]                                 # stack grows down
    low = max(UInt(base[]), _c_stack_floor())
    return UInt(here[]) > low ? UInt(here[]) - low : UInt(0)
end

# ORIGINAL (S13R1110E): the key of the task's local storage that holds the low end `_note_c_stack_floor!` found.
const _C_STACK_FLOOR_KEY = :lk_c_stack_floor

"The low end of the running task's stack that `_note_c_stack_floor!` noted; 0 without a note."
function _c_stack_floor()::UInt
    floor = get(task_local_storage(), _C_STACK_FLOOR_KEY, nothing)
    return floor isa UInt ? floor : UInt(0)
end

# ORIGINAL (S13R1110E): a library of the process may shorten the stack of the first thread behind the runtime's back. The Java VM does, on
# Linux, when that thread starts it or is attached to it (`os::pd_create_stack_guard_pages`, src/hotspot/os/linux/os_linux.cpp): it unmaps
# what lies more than `-Xss` below the top and puts pages without access there. `jl_active_task_stack` goes on to tell the limit the process
# started with. The note is the task's, not the database's: every database of the process whose engine runs on this stack needs it. A
# task on a stack of its own is not touched: the thread's stack does not hold its frame, and nothing is noted.
"Note where the C stack of the running thread really ends, for `_task_stack_room`; to be called after a library may have shortened it."
function _note_c_stack_floor!()::Nothing
    base, size = _pthread_stack()
    here = _cstack_local_address()
    if base < here && here - base < size
        task_local_storage(_C_STACK_FLOOR_KEY, UInt(base))
    end
    return nothing
end

# ORIGINAL: stands for upstream's `(size_t)&cinfo`: an address on the C stack the caller runs on.
"An address of the running C stack: the frame address."
function _cstack_local_address()::UInt64
    return UInt64(
        UInt(ccall("llvm.frameaddress.p0", llvmcall, Ptr{Cvoid}, (Int32,), Int32(0)))
    )
end

# PORT: pl-cstack.c add_str
# DIVERGES: the description under construction is a byte vector `out` (upstream: `char **op` into a buffer ending at `ebuf`); `ebuf` is
# the capacity (upstream: the buffer's size minus one), so `o+len >= ebuf` is `length(out)+len >= ebuf`.
"Append `s` to `out` unless it does not fit (`length(out) + length(s) >= ebuf`); false then, `out` unchanged."
function add_str(out::Vector{UInt8}, ebuf::Int, s::AbstractString)::Bool
    len = ncodeunits(s)
    if length(out) + len >= ebuf
        return false
    end
    append!(out, codeunits(s))
    return true
end

# PORT: pl-cstack.c read_line
# DIVERGES: `FILE *fd` is an `IO`; the line is returned (`buf`'s content) with the flag instead of being written to `buf`. A NUL byte
# in the line ends the C string there (`buf[len]` is the terminator and the later `strlen` stops at the first NUL).
"Read one line of `fd`, keeping at most `size`-1 bytes and discarding the rest; `(true, line)` if it ended with a newline or is not empty."
function read_line(fd::IO, size::Int)::Tuple{Bool, String}
    buf = UInt8[]
    len = 0
    newline = false
    while !eof(fd)
        c = read(fd, UInt8)
        if c == UInt8('\n')
            newline = true
            break
        end
        if len + 1 < size
            push!(buf, c)
            len += 1
        end
    end
    nul = findfirst(==(0x00), buf)
    if nul !== nothing
        resize!(buf, nul - 1)
    end
    return (newline || len > 0, String(buf))
end

# PORT: pl-cstack.c copy_field
# DIVERGES: `s` is a string and `i` the 1-based byte index of upstream's `const char *s`; the result is the index of the first byte not
# copied (`ncodeunits(s) + 1` at the end). `out` and `ebuf` are as in `add_str`.
"Copy bytes of `s` from `i` into `out` up to the end, a NUL, a byte of `stop` or `ebuf`; returns the index of the first byte not copied."
function copy_field(s::String, i::Int, stop::String, out::Vector{UInt8}, ebuf::Int)::Int
    cu = codeunits(s)
    st = codeunits(stop)
    n = length(cu)
    while i <= n && cu[i] != 0x00 && !(cu[i] in st)
        if length(out) >= ebuf
            break
        end
        push!(out, cu[i])
        i += 1
    end
    return i
end

# PORT: pl-cstack.c read_addr2line
# DIVERGES: `FILE *fd` is an `IO` and the description is returned with the flag (see `read_line`); `size` is the buffer size of upstream's
# `buf`, whose last byte is the terminator (`ebuf = size-1`).
"Read addr2line(1)'s two lines (function, `file:line`) into `func()` or `func() at file:line` (no ` at ` for `??:0`); false at no line."
function read_addr2line(fd::IO, size::Int)::Tuple{Bool, String}
    ok, func = read_line(fd, 256)
    if !ok
        return (false, "")
    end
    ok, loc = read_line(fd, 1024)
    if !ok
        return (false, "")
    end
    out = UInt8[]
    ebuf = size - 1
    add_str(out, ebuf, func) && add_str(out, ebuf, "()") && !startswith(loc, '?') &&
        add_str(out, ebuf, " at ") &&
        add_str(out, ebuf, loc)
    return (!isempty(out), String(out))
end

# read_addr2line, second method (one marker per C name: the marker is the one above).
# This method DIVERGES: it is the `__APPLE__` definition of the same C name (one per platform): selected by a `Val{:atos}` first argument, as the kernel
# has both platforms' behaviour in one build; otherwise as `read_addr2line` above (atos(1) emits one line per address).
"Read atos(1)'s line `func (in lib) (file:line)` into `func()` or `func() at file:line`; false at no line."
function read_addr2line(::Val{:atos}, fd::IO, size::Int)::Tuple{Bool, String}
    ok, line = read_line(fd, 1024)
    if !ok
        return (false, "")
    end
    cu = codeunits(line)
    out = UInt8[]
    ebuf = size - 1
    i = copy_field(line, 1, " ", out, ebuf)
    if i <= length(cu) && cu[i] == UInt8(' ') && add_str(out, ebuf, "()")
        p1 = findnext(==(UInt8('(')), cu, i)
        p2 = p1 === nothing ? nothing : findnext(==(UInt8('(')), cu, p1 + 1)
        if p2 !== nothing && add_str(out, ebuf, " at ")
            copy_field(line, p2 + 1, ")", out, ebuf)
        end
    end
    return (!isempty(out), String(out))
end

# ---- CSTACK1b: the registration table and addr2line(1) on an object file (popen, and the server over a socketpair) ---------------------
# The behaviour of pl-cstack.c's ADDR2LINE block (lines 1100-1480): `addr2line2` asks a long-lived `addr2line -fe <object>` process
# (one per object file, four at most, over a socketpair), and falls back to `popen("addr2line -fe \"<object>\" <addr>")`. Both return
# upstream's description (`func()` or `func() at file:line`, via `read_addr2line` above). On macOS the
# program is `atos -o <object> --fullPath`. Upstream's `static a2l_servers[]`/`a2l_next`/`a2l_mutex` are PROCESS-WIDE state; the lint of module-level
# mutable state (tools/lint_globals.jl) refuses that, so they live in an `a2l_state` the caller owns and passes (DIVERGES, forced).

# PORT: pl-cstack.c BeginPredDefs as PL_predicates_from_cbtrace
# DIVERGES: it is not in `_PRED_TABLES` (src/pl-ext.jl; upstream's `REG_PLIST(cbtrace)`, pl-ext.c:563): registering an empty table does
# nothing, and listing it would change the dispatch indices' type for no behaviour.
# The table is a comment-documented constant, not a docstring (the global-state lint). Empty: `c_backtrace_clear/0` and
# `c_backtrace_print/1` (pl-cstack.c:891-914) exist only under `O_DEBUG && BTRACE_DONE` (BTRACE_PREDS), and the oracle (swipl 10.1.20, a
# release build) answers `no` to `predicate_property(c_backtrace_print(_), defined)` (evidence/CSTACK1/probe_cbtrace.pl).
const PL_predicates_from_cbtrace = ()

# the number of object files the server keeps a process for (pl-cstack.c:1291 `A2L_SERVERS`) and the longest popen command (`MAXCMD`)
const A2L_SERVERS = 4
const MAXCMD = 1024

# ORIGINAL: `ADDR2LINE_CMD` (pl-cstack.c:1125-1137): the command `addr2line_popen` runs; `%s` is quoted, `%p` is the glibc form (a 0 is
# `0x0` on macOS).
"The shell command that looks up one address of an object file (upstream: `ADDR2LINE_CMD`; `darwin`: the one of `__APPLE__`)."
function _cstack_addr2line_cmd(
    fname::String, offset::UInt64, darwin::Bool=Sys.isapple()
)::String
    if darwin
        return string("atos -o \"", fname, "\" --fullPath 0x", string(offset; base=16))
    end
    return string("addr2line -fe \"", fname, "\" ", _cstack_fmt_ptr(offset))
end

# ORIGINAL (S13PLAT3): `ADDR2LINE_EXEC(fname)` (pl-cstack.c:1125-1137).
"The program and arguments of the address server for the object file `fname`."
_cstack_addr2line_exec(fname::String, darwin::Bool=Sys.isapple())::Cmd =
    darwin ? `atos -o $fname --fullPath` : `addr2line -fe $fname`

# ORIGINAL (S13PLAT3): `read_addr2line` as this system's build defines it.
"Read the answer of the address program of this system."
function _cstack_read_answer(fd::IO, size::Int)::Tuple{Bool, String}
    @static Sys.isapple() && return read_addr2line(Val(:atos), fd, size)
    return read_addr2line(fd, size)
end

# ORIGINAL: `close(2)` of a descriptor this file made itself (the socketpair's); Base has no call for an integer descriptor.
function _cstack_close_fd(fd::Int32)::Nothing
    ccall(:close, Cint, (Cint,), fd)
    return nothing
end

# PORT: pl-cstack.c addr2line_popen
# DIVERGES: `popen(cmd, "r")` is a `sh -c` process read through `open(cmd, "r")`; the description is returned with the flag (see
# `read_addr2line`). `pclose` is the `close` and the `wait`.
"Run addr2line(1) once for `offset` in `fname`; `(true, description)` if it printed a function name."
function addr2line_popen(fname::String, offset::UInt64, size::Int)::Tuple{Bool, String}
    cmd = _cstack_addr2line_cmd(fname, offset)
    len = ncodeunits(cmd)
    if len > 0 && len < MAXCMD
        fd = try
            open(Cmd(String["sh", "-c", cmd]), "r")
        catch e
            e isa Base.IOError || rethrow()
            nothing
        end
        if fd !== nothing
            rc, desc = _cstack_read_answer(fd, size)
            close(fd)
            wait(fd)
            return (rc, desc)
        end
    end
    return (false, "")
end

# ORIGINAL: `struct a2l_server` (pl-cstack.c:1297-1303). `in` is `FILE *in` (the read end of the socketpair, which `fclose` also closes), `fd` our end of it,
# `proc` the child (upstream keeps only its pid; Julia needs the handle to wait for it).
"One addr2line(1) server: the object file it serves, its process id, the process that started it, our end of the socketpair and the child."
mutable struct a2l_server
    fname::Union{Nothing, String}
    pid::Int32
    owner::Int32
    fd::Int32
    in::Union{Nothing, Base.PipeEndpoint}
    proc::Union{Nothing, Base.Process}
end

"An unused slot (upstream: a zeroed `static` array element)."
a2l_server() = a2l_server(nothing, 0, 0, -1, nothing, nothing)

# ORIGINAL: upstream's `static a2l_servers[A2L_SERVERS]`, `a2l_next` and `a2l_mutex` (pl-cstack.c:1305-1310), as one value the caller owns.
"The four server slots, the next one to replace (0-based, as `a2l_next`) and the lock `addr2line_server` takes with a try-lock."
mutable struct a2l_state
    servers::Vector{a2l_server}
    next::Int
    lock::Threads.SpinLock
end

"A state with every slot unused."
a2l_state() = a2l_state([a2l_server() for _ in 1:A2L_SERVERS], 0, Threads.SpinLock())

# PORT: pl-cstack.c a2l_stop
# DIVERGES: `fclose(s->in)` (which also closes the fd) is `close` of the endpoint; `waitpid(s->pid, NULL, 0)` is `wait` of the child.
"Stop a server: forget its file name, close our end (the server exits on EOF) and, if we started it, wait for it."
function a2l_stop(s::a2l_server)::Nothing
    if s.fname !== nothing
        s.fname = nothing
        inp = s.in
        if inp !== nothing
            close(inp)
        end
        s.in = nothing
        proc = s.proc
        if s.owner == Base.Libc.getpid() && proc !== nothing
            wait(proc)
        end
        s.proc = nothing
    end
    return nothing
end

# PORT: pl-cstack.c a2l_socketpair
# DIVERGES: the pair is returned with the flag instead of through `int sv[2]`. AF_UNIX and SOCK_STREAM are 1 on Linux and macOS; macOS has
# no SOCK_CLOEXEC, and its SO_NOSIGPIPE is 0x1022 (<sys/socket.h>).
"A connected pair of stream sockets that do not leak into other processes: `(true, sv0, sv1)`, `(false, 0, 0)` on failure."
function a2l_socketpair()::Tuple{Bool, Int32, Int32}
    sv = Cint[0, 0]
    type = Sys.isapple() ? 1 : 1 | 0x80000
    if ccall(:socketpair, Cint, (Cint, Cint, Cint, Ptr{Cint}), 1, type, 0, sv) != 0
        return (false, 0, 0)
    end
    @static if Sys.isapple()
        for fd in sv                            # fcntl(sv[i], F_SETFD, FD_CLOEXEC)
            @ccall fcntl(fd::Cint, 2::Cint; 1::Cint)::Cint
        end
        @ccall setsockopt(                      # SOL_SOCKET, SO_NOSIGPIPE
            sv[1]::Cint, 0xffff::Cint, 0x1022::Cint, Ref{Cint}(1)::Ref{Cint},
            sizeof(Cint)::UInt32
        )::Cint
    end
    return (true, sv[1], sv[2])
end

# PORT: pl-cstack.c a2l_start
# DIVERGES: `fork`, `dup2(sv[1], 0/1)` and `execlp("addr2line", ...)` are one `run(...; wait=false)` with the socket as the child's standard
# input and output (Julia spawns without a fork; a failed exec raises an IOError here where upstream's child `_exit(1)`s, so both
# end with no server and the caller falls back to `popen`); `fdopen(sv[0], "r")` is `PipeEndpoint(sv[0])`, which reads and writes.
"Start addr2line(1) for `fname` in slot `s`: the slot, or `nothing` if no socketpair or no process."
function a2l_start(s::a2l_server, fname::String)::Union{Nothing, a2l_server}
    ok, s0, s1 = a2l_socketpair()
    if !ok
        return nothing
    end
    proc = try
        run(
            pipeline(_cstack_addr2line_exec(fname); stdin=RawFD(s1), stdout=RawFD(s1));
            wait=false
        )
    catch e
        e isa Base.IOError || rethrow()
        nothing
    end
    _cstack_close_fd(s1)
    if proc === nothing
        _cstack_close_fd(s0)
        return nothing
    end
    s.in = Base.PipeEndpoint(RawFD(s0))
    s.fname = fname
    s.fd = s0
    s.pid = try
        Base.Libc.getpid(proc)             # ESRCH if the child has already exited: upstream's pid is then a zombie's, still a number
    catch e
        e isa Base.IOError || rethrow()
        Int32(0)
    end
    s.proc = proc
    s.owner = Base.Libc.getpid()
    return s
end

# PORT: pl-cstack.c a2l_find
"The server of `fname`: the one already started by this process, else the next slot in turn (its old server stopped) newly started."
function a2l_find(st::a2l_state, fname::String)::Union{Nothing, a2l_server}
    me = Base.Libc.getpid()
    for i in 1:A2L_SERVERS
        s = st.servers[i]
        if s.fname !== nothing
            if s.owner != me
                a2l_stop(s)
            elseif s.fname == fname
                return s
            end
        end
    end
    s = st.servers[st.next + 1]
    st.next = (st.next + 1) % A2L_SERVERS
    a2l_stop(s)
    return a2l_start(s, fname)
end

# ORIGINAL: the errors a write to, or a read from, a server whose process died can raise (upstream reads `errno`/`ferror`/`feof`).
_cstack_a2l_io_error(e)::Bool = e isa Base.IOError || e isa EOFError || e isa ArgumentError

# ORIGINAL: `ferror(s->in) || feof(s->in)` (pl-cstack.c:1436): two flags the earlier reads left, no read. Here they are the pipe's read error
# and its status after libuv saw the end of the stream (`eof` would wait for input on a live connection).
"True when a read of the connection `inp` has met its end or an error; it does not read."
function _cstack_a2l_eof(inp::Base.PipeEndpoint)::Bool
    inp.readerror === nothing || return true                    # ferror
    st = inp.status
    ended = st == Base.StatusEOF || st == Base.StatusClosing || st == Base.StatusClosed
    return ended && bytesavailable(inp) == 0                    # feof
end

# PORT: pl-cstack.c a2l_query
# DIVERGES: `send(MSG_NOSIGNAL)` in a loop over short writes (and `EINTR`) is one `write`: libuv ignores SIGPIPE and raises an error on a
# dead peer, which is the `-1`; the description is returned with the code.
"Ask server `s` about `offset`: `(1, description)`, `(0, \"\")` if it has no information, `(-1, \"\")` if the connection is broken."
function a2l_query(s::a2l_server, offset::UInt64, size::Int)::Tuple{Int, String}
    inp = s.in
    if inp === nothing
        return (-1, "")
    end
    req = string(_cstack_fmt_ptr(offset), "\n")
    try
        write(inp, req)
    catch e
        _cstack_a2l_io_error(e) || rethrow()
        return (-1, "")
    end
    ok, desc = try
        _cstack_read_answer(inp, size)
    catch e
        _cstack_a2l_io_error(e) || rethrow()
        return (-1, "")                       # ferror(s->in)
    end
    if ok
        return (1, desc)
    end
    return (_cstack_a2l_eof(inp) ? -1 : 0, "")
end

# PORT: pl-cstack.c addr2line_server
# DIVERGES: `pthread_mutex_trylock(&a2l_mutex)` is `trylock(st.lock)`; the description is returned with the code.
"The server's answer for `offset` in `fname`: `(1, d)`, `(0, \"\")`, or `(-1, \"\")` when the server is not available (busy, no process, broken)."
function addr2line_server(
    st::a2l_state, fname::String, offset::UInt64, size::Int
)::Tuple{Int, String}
    if !trylock(st.lock)
        return (-1, "")                       # busy or called recursively from the fatal-signal handler
    end
    rc = -1
    desc = ""
    try
        s = a2l_find(st, fname)
        if s !== nothing
            rc, desc = a2l_query(s, offset, size)
            if rc < 0
                a2l_stop(s)                   # process died; restart next time
            end
        end
    finally
        unlock(st.lock)
    end
    return (rc, desc)
end

# PORT: pl-cstack.c addr2line2
# DIVERGES: the state `st` is passed (see the section header); the description is returned with the flag.
"The description of `offset` in object file `fname`: from the server if it is available, else from a single `addr2line` run."
function addr2line2(
    st::a2l_state, fname::String, offset::UInt64, size::Int
)::Tuple{Bool, String}
    rc, desc = addr2line_server(st, fname, offset, size)
    if rc >= 0
        return (rc != 0, desc)
    end
    return addr2line_popen(fname, offset, size)
end
