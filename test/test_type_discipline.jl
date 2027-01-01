# ORIGINAL: no-Any and concrete-field gates; no swipl-devel counterpart.
# test/test_type_discipline.jl — no `Any` in src, no abstractly typed struct field. Runs EVERYWHERE
# (no external tools needed), so CI's plain test job enforces it too. Each rule is first run on a
# fixture that plants the defect, so a gate that sees nothing cannot pass by default.
using Test, LogicKernel

include(joinpath(@__DIR__, "static_analysis_gates.jl"))
include(joinpath(@__DIR__, "thread_reasons.jl"))

# Fixtures are built from STRINGS: the defects they plant must not be code in this file.
const _TD_ANY_FIXTURE = """
\"\"\"A docstring that says Any is fine to mention.\"\"\"
k(x) = x
f(x::Any) = x                 # flagged (line 3)
const V = Vector{Any}()       # flagged (line 4)
g(x) = x                      # Any in a comment is not code
h(x) = Base.Any               # flagged, qualified (line 6)
"""

const _TD_FIELD_FIXTURE = """
module TDFieldFixture
struct Bad1; a::Any; end
struct Bad2; b::Real; end
struct Bad3; c::Vector; end
struct Bad4; d::Union{Int, Float64, String, Symbol, Char}; end
struct Good; e::Int; f::Union{Nothing, Int}; g::Vector{Int}; h::Union{Int, Float64, String}; end
struct Param{T}; x::T; y::Vector{T}; z::Union{Nothing, T}; end
end
"""

const _TD_UNCHECKED_FIXTURE = """
\"\"\"Mentions @inbounds and unsafe_load in a docstring: not code.\"\"\"
f(v, i) = @inbounds v[i]                          # line 2
g(p) = unsafe_load(p)                             # line 3
h(v) = (Base.@propagate_inbounds; v)              # line 4
k(x) = x  # @inbounds in a comment
m(d, s, n) = unsafe_copyto!(d, s, n)              # line 6
c() = ccall(:jl_gc_collect, Cvoid, ())            # line 7
"""

# The payload rule's fixture (S13PAYLOAD): lines 1, 5, 7, 9 and 11 are flagged.
const _TD_PAYLOAD_FIXTURE = """
const A = lk_term_type(Union{Int64, Float64, String})
const B = lk_term_type(Union{BigInt, Int64, Float64, String, Rational{BigInt}})
# payload: a value of no Prolog type
const C = lk_term_type(Union{Int64, Bool})
const D = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}, Bool})
const E = lk_term_type(Union{Int64, Bool})    # payload: a value of no Prolog type
const F = lk_term_type(Union{Int64, Bool})
# payload:
const G = lk_term_type(Union{Int64, Bool})
f() = begin
    T = lk_term_type(P)
    "lk_term_type(Union{Int64})"
end
lk_term_type(::Type{G}) where {G} = G         # lk_term_type(Union{Int64})
"""

# The term-type rule's fixture (R1c): three methods build terms on a `T` bound only by term
# arguments (a bare `T`, a `Union`, a `Tuple`); four bind it exactly or build nothing.
const _TD_TERMTYPE_FIXTURE = """
bad1(a::T) where {T} = mk_sym(T, :x)
bad2(a::Union{Nothing, T}, b::Int)::Int where {T} = (T[]; 1)
good1(ld::PL_local_data{T}, a::T) where {T} = mk_sym(T, :x)
good2(::Type{T}, a::T) where {T} = mk_sym(T, :x)
good3(a::T) where {T} = sym_key(a)
function bad3(op::Tuple{T, Int})::T where {T}
    return mk_nil(T)
end
good4(v::Vector{T}, a::T)::T where {T} = mk_expr(T, T[a])
"""

# The one-thread rule's fixture (S13RULE1E): a phrase in a comment line, one that two lines share, one in a docstring, one behind
# code; two lines that hold no phrase of the rule.
const _TD_THREAD_FIXTURE = """
# no lock is taken: the kernel has one engine
f(x) = x
# the list is read without a barrier, as there is no
#   other thread that could write it
g(x) = x
"The table of a build without threads."
h(x) = x                      # nothing to lock
k(x) = x                      # another thread waits here
m(x) = x                      # there is no engine in hand
"""

# The later-step rule's fixture (S13RULE1F): each phrase once, the last one shared by two lines; line 7 and the lines after 9 hold none.
const _TD_WAITING_FIXTURE = """
# the test is a later step
# its callers wait for AV2
"The collector comes with G1."
# the walk is not ported yet
f(x) = x                      # refused until TB6
# NOT STARTED: the hook
# the caller waits for the lock, until the owner gives it back
# the flag is left for
#   F8 to set
g(x) = x                      # a clause that is not there yet; one more step
"""

# The ALLOWLIST of unchecked constructs in src/ (user, 2026-10-04): `"file construct" => (count,
# reason)`. A new one fails the rule until it is listed here with a measured reason; a listed one
# that is gone fails it too — so the list cannot go stale.
const _TD_UNCHECKED_ALLOWED = Dict(
    "pl-inline.jl unsafe_modify!" => (
        4,
        "ATOMIC_ADD/SUB/OR/AND (pl-inline.h): the pointer is `_field_ptr`'s, which refuses at compile time a field that is " *
        "not an integer stored in a mutable object; the object is kept alive by `GC.@preserve`"
    ),
    "pl-inline.jl unsafe_replace!" => (
        2,
        "COMPARE_AND_SWAP_UINT and COMPARE_AND_SWAP_UINT64 (pl-inline.h): the same pointer under the same `GC.@preserve`"
    ),
    "pl-termhash.jl @inbounds" => (
        1,
        "sha1_hf!: the SHA-1 message schedule; `w` is the 16-word `wbuf` and every index is " *
        "`& 15` or below 16 (pl-termhash.c `hf`)"
    ),
    "pl-termhash.jl unsafe_copyto!" => (
        1,
        "_sha1_memcpy!: upstream's memcpy into `wbuf`'s bytes (4 ns against 15 ns, measured); " *
        "its byte range is CHECKED first, so it cannot write outside `wbuf` or read outside `data`"
    ),
    "pl-prims.jl ccall" => (
        1,
        "pl_collation_key2_va (pl-prims.c collation_key): the C library's wcsxfrm, as upstream calls it; it is " *
        "handed a NUL-ended Vector{Cwchar_t} copy of the text and an output Vector{Cwchar_t} of the length it is " *
        "told (`buflen`), writes at most that many wide characters and returns a size_t that is compared with " *
        "`buflen` before any read (the buffer grows when it is not smaller, as upstream's loop)"
    ),
    "pl-arith.jl ccall" => (
        20,
        "the C library's libm (arith-b; arith-c adds sinh, cosh, tanh, asinh, acosh, atanh, erf, " *
        "log10, lgamma): sin, cos, tan, asin, acos, atan, atan2, exp, log, sqrt, pow… as swipl calls them (Julia's own differ from glibc in the last digit and throw where " *
        "C gives a NaN); each passes and returns Float64 values only — no pointer, no buffer"
    ),
    "pl-gmp.jl ccall" => (
        2,
        "AR1 (pl-gmp.c, pl-arith.c): the C library's fegetround and fesetround of <fenv.h>, as upstream calls them " *
        "(Base.Rounding's raw functions reach the same libm through calls AllocCheck reports as allocating); " *
        "each passes at most one Cint and returns a Cint, no pointer, no buffer"
    ),
    "pl-termhash.jl unsafe_convert" => (
        1,
        "_sym_text_murmur: the interned Symbol's name pointer, as sym_first_byte does (default_term.jl), held by " *
        "GC.@preserve: term_hash hashes an atom's text without building the String of sym_text (no allocation)"
    ),
    "pl-read.jl ccall" => (
        1,
        "_text_atom: Julia's own jl_symbol_n, which Symbol(::AbstractVector{UInt8}) calls too, on `len` bytes of the read buffer; the " *
        "range is CHECKED first (checkbounds) and the buffer is held by GC.@preserve during the call; it returns a Symbol, no pointer"
    ),
    "pl-termhash.jl ccall" => (
        1,
        "_sym_text_murmur: strlen of that Symbol's NUL-terminated name, the length every later read is bounded by " *
        "(`_byte_at`); it is handed the pointer of a Symbol that GC.@preserve holds, and returns a size_t"
    ),
    "pl-termhash.jl unsafe_load" => (
        1,
        "_byte_at: the one raw read of the streaming text hashes (_text_murmur, _bytes_murmur), guarded by its own " *
        "`i <= n` range (0x00 past the end), n being the text's ncodeunits or its Symbol name's strlen"
    ),
    "default_term.jl unsafe_convert" => (
        1,
        "sym_first_byte (D-0140): the interned Symbol's name pointer (jl_symbol_name), as upstream's " *
        "stringAtom(a)[0]; a Symbol is never freed and held by GC.@preserve — the +2 allocations per " *
        "findall/3 the String of sym_text cost (A-0091 item 4)"
    ),
    "default_term.jl unsafe_load" => (
        2,
        "sym_first_byte: reads byte 1 of that name, which is NUL-terminated, so the empty atom reads 0x00 " *
        "and the read never passes the name's end" *
        ". sym_first_byte also reads byte 2, only after byte 1 was C0 (the character 0 is stored C0 80), so inside the name"
    ),
    "os/pl-os.jl @ccall" => (
        3,
        "setRandom: GetTickCount, no argument, a number back; behind `Sys.iswindows()`. " *
        "_pause_clock (ORIGINAL, S13SLEEP): uv_thread_create with a Ref for the id, a C function made by @cfunction and the " *
        "address of a mutable record that a global holds for as long as the thread runs, and uv_thread_detach of that id"
    ),
    "os/pl-os.jl ccall" => (
        23,
        "CpuCount: sysconf(_SC_NPROCESSORS_ONLN), an integer in, an integer out. " *
        "(On Windows srand and rand, integers only.) " *
        "S13DIVFLAG3: getrlimit (FreeMemory: RLIMIT_DATA in, a Ref of the two UInt64s of `struct rlimit` the call fills, an Int32 out). " *
        "Y1: pl-os.c's three C-library calls, as upstream makes them: clock_gettime (CpuTime, WallTime, " *
        "ThreadCPUTime: the nanosecond clocks Julia does not give), setenv and unsetenv (the errno " *
        "setenv/2 and unsetenv/1 report, EINVAL for an empty name or one with `=`); each is handed " *
        "Cstring arguments (Julia's conversion refuses a NUL, the callers cut the name at one) or a " *
        "Ref the call fills with two Int64s, and returns an Int32; W5c (D-0752 (1)): getpwnam, called by " *
        "_getpwnam_dir (src/os/pl-os.jl:378; its only caller, itself called only by expandVars) exactly as " *
        "pl-os.c:1582 calls it (`getpwnam(user)`, expandVars's `~user` branch); it is handed a Cstring of a word takeWord cut " *
        "(letters and `_`) and returns a pointer that is compared with C_NULL before any read (NULL = " *
        "\"no such user\", pinned by rows t5, t6, t9, t10, t12, t13 of test/files/test_expand_user_swipl.pl); " *
        "INIT16: srandom (setRandom: an unsigned int in, nothing out) and " *
        "random (_c_random, the one site of _PL_Random's four draws: no argument, a Clong out), as pl-os.c calls them; " *
        "INIT17: the twelve terminal calls of pl-os.c, one wrapper each (`_c_isatty` .. `_c_close`): isatty, tcgetsid, getsid, setsid, " *
        "ioctl (TIOCSCTTY), fcntl (F_DUPFD_CLOEXEC, F_GETFD, F_SETFD), tcgetattr and tcsetattr (a `Ref{Termios}` of the 60-byte glibc record), " *
        "ttyname_r (a PATH_MAX byte Vector and its length), dup2, open (a Cstring) and close; integers in, an Int32 out, the buffers owned by the Julia caller; " *
        "S13EI: cfmakeraw (`_c_cfmakeraw`, PushTty's TTY_RAW): a `Ref{Termios}` the call rewrites, nothing out"
    ),
    "pl-atom.jl unsafe_convert" => (
        1,
        "_bucket_word (pl-atom.c:939 and :1804 `acquire_atom_bucket(table+v)`): the address of bucket `v` of the table's " *
        "AtomicMemory as an identity word; compared (pl-atom.c:1302), never followed; the table is referenced by the caller"
    ),
    "pl-gc.jl ccall" => (
        2,
        "_membarrier (ORIGINAL, no C line): membarrier(2) through syscall(2), register then private expedited, only on Linux " *
        "x86_64 and aarch64; integers only, each result tested; Base has no public call"
    ),
    "pl-gcdriver.jl unsafe_load" => (
        1,
        "_scan_word (pl-gc.c markAtomsOn*Stack, `*current`): one monotonic load of a word of a Vector{word} under GC.@preserve; " *
        "every caller's index is at most the vector's length read under `scan_lock`; Base has no atomic read of a Vector"
    ),
    "pl-setup.jl unsafe_load" => (
        1,
        "_os_signal_cb (ORIGINAL): the pointer set_sighandler stored behind the `uv_signal_t`, inside the malloc'ed " *
        "size + sizeof(Ptr) bytes; libuv calls it only for a started, not yet closed handle"
    ),
    "pl-setup.jl unsafe_pointer_to_objref" => (
        1,
        "_os_signal_cb (ORIGINAL): the `os_signals_t` of that pointer, a mutable object held by `gd.signals_handlers[].os` and " *
        "by the signal task; `closeOSSignals!` closes every handle before it drops the records"
    ),
    "pl-setup.jl unsafe_store!" => (
        2,
        "set_sighandler (ORIGINAL): `handle->data` = NULL at offset 0 and the `os_signals_t` pointer at offset " *
        "`uv_handle_size`, both inside the malloc'ed block, which is tested for NULL"
    ),
    "pl-setup.jl unsafe_convert" => (
        1,
        "_set_sighandler_nt (ORIGINAL): the C pointer of the closure `@cfunction` that `os.callbacks` holds as long as the record lives; " *
        "behind `Sys.iswindows()`"
    ),
    "pl-main.jl @ccall" => (
        1,
        "io_loop_elsewhere (ORIGINAL, S13IOTHR): `usleep` of 500 microseconds, an integer in; `gc_safe`, so a collection does not wait for it"
    ),
    "pl-main.jl ccall" => (
        1,
        "start_io_thread (ORIGINAL, S13IOTHR): `jl_generating_output()` of Julia's runtime, no argument, returns an integer"
    ),
    "pl-setup.jl ccall" => (
        34,
        "_os_kill_default (the end of sigCrashHandler, os/pl-cstack.c): signal(sig, SIG_DFL) and kill(pid, sig), integers and a NULL. " *
        "_set_sighandler_nt: signal of the C runtime (Windows), a number and a function pointer. The number of signal(2) in set_sighandler " *
        "is counted with sigaction's. " *
        "INIT18: the libc calls of pl-setup.c's signal-mask group, as upstream makes them: sigfillset, sigemptyset, sigaddset, sigdelset, " *
        "sigismember (a `Ref{SigSet}` of the 128-byte glibc sigset_t and a signal number; Int32 out), pthread_sigmask (upstream's " *
        "`sigprocmask` under O_PLMT: four sites, one for each of the set/old arguments being NULL or a `Ref{SigSet}`; the NULL is a literal " *
        "C_NULL of type Ptr{Cvoid}; the result is an errno value, read by nobody, as in upstream) and sigaction (set_sighandler: two " *
        "`Ref{SigAction}` of the 152-byte glibc struct, the old one filled by the call and read only after a 0 result); the Julia caller owns every buffer" *
        ". dispatch_signal: upstream's `(*sh->handler)(sig)`, the C function pointer a host or C extension installed, handed one Cint" *
        ". terminate_handler: `kill(getpid(), sig)` (pl-setup.c:739), two integers; Base's `kill` takes a child `Process` only. " *
        "set_sighandler (pl-setup.c:643-665): `sigaction` twice (a 256-byte vector for the 152-byte glibc struct; the save is " *
        "read only after a 0 result, the restore's result is not read) and `signal` with SIG_DFL or SIG_IGN, the only two " *
        "values its callers leave. ORIGINAL, the libuv and mask half: `uv_handle_size` of UV_SIGNAL (16), an integer; " *
        "`uv_signal_init` and `uv_signal_start` on a malloc'ed handle of that size, both NULL and the init result tested, under " *
        "the iolock; `uv_close` of a handle taken out of `os.handles` first, freed by libc `free` in the callback; " *
        "uv_turn! (S13IOTHR): `getenv` of one literal name, the result only compared with NULL; `jl_process_events` without it, else `jl_iolock_begin`, `jl_global_event_loop`, `uv_run` with UV_RUN_NOWAIT on that loop and `jl_iolock_end`; `sigemptyset`, `sigaddset`, `pthread_sigmask`, `sigismember` on two 128-byte vectors " *
        "(sigset_t) with `sig` in 1:31. _uv_hrtime (ORIGINAL): `uv_hrtime()`, the clock of `time_ns`; takes nothing, returns an integer"
    ),
    "os/pl-os.jl unsafe_load" => (
        1,
        "W5c (D-0752 (1)): _getpwnam_dir reads `pwent->pw_dir`, the pointer at byte offset `off` of the passwd " *
        "record getpwnam returned (src/os/pl-os.jl:380; pl-os.c:1598), only after that result was checked non-NULL, and the " *
        "offset comes from _passwd_dir_offset, which answers 32 on Linux 64-bit, 20 on " *
        "Linux 32-bit and 48 on macOS 64-bit, each from the platform's <pwd.h> (on Linux 64-bit: name 0, passwd 8, " *
        "uid 16, gid 20, gecos 24, dir 32, shell 40) and `nothing` elsewhere, where expandVars refuses by " *
        "name; its only caller is expandVars (through _getpwnam_dir)"
    ),
    "os/pl-os.jl unsafe_string" => (
        1,
        "W5c (D-0752 (1)): _getpwnam_dir copies the NUL-terminated pw_dir string of a non-NULL getpwnam " *
        "result at once (src/os/pl-os.jl:381; pl-os.c:1598 store_string(pwent->pw_dir)), before any later libc call can reuse " *
        "libc's static passwd buffer; its only caller is expandVars (through _getpwnam_dir)"
    ),
    "os/pl-string.jl ccall" => (
        3,
        "GATE-SL6: int_mbscoll (pl-string.c int_mbscoll): libc's mbsrtowcs (twice) and wcscoll, as upstream calls them. " *
        "Each input is copied into a NUL-terminated vector first (`c1`, `c2` of `_c_strlen + 1` bytes, held by GC.@preserve " *
        "across both calls), mbsrtowcs is given the wide buffer's own length (`l + 1` entries) and a zeroed 16-byte " *
        "mbstate_t, so it cannot write past either; wcscoll reads the two buffers, which mbsrtowcs ended with a NUL, " *
        "and an invalid sequence returns before that read (-2 or 2)"
    ),
    "os/pl-files.jl ccall" => (
        10,
        "Y1: RemoveFile, remove(3) as upstream's pl-files.c calls it (it deletes a file or an empty " *
        "directory, and the errno delete_file/1 reports); LB2b: the other C-library calls of pl-files.c " *
        "as upstream makes them: access (AccessFile), readlink (ReadLink), rename (RenameFile), umask " *
        "and chmod (MarkExecutable), rmdir and mkdir (delete_directory/1, make_directory/1), getuid " *
        "(\$my_file/1), write (the line \$my_file/1 prints to fd 2 as perror does); each is handed a Cstring of a name the caller checked for NULs and PATH_MAX " *
        "(readlink also a buffer of PATH_MAX bytes it fills and reads only up to the returned length) " *
        "or an integer mode, and returns an Int32, an Int or an unsigned; write is handed the " *
        "message String with its byte length"
    ),
    "os/pl-cstack.jl @ccall" => (
        2,
        "the macOS arm of a2l_socketpair (pl-cstack.c:1339-1348): fcntl (F_SETFD, FD_CLOEXEC) and setsockopt (SO_NOSIGPIPE, an int in a Ref) on " *
        "the two descriptors this file made itself; behind `Sys.isapple()`"
    ),
    "os/pl-cstack.jl ccall" => (
        11,
        "geteuid(2) (_read_backtrace_request, S13FOLD2: no argument, a number back; it stands there because /tmp is shared, so the options file of scripts/swipl-bt is read only when its owner is the user this process runs as, and Base.Libc.geteuid is neither exported nor declared public); CSTACK1b: socketpair(2) (a2l_socketpair, the pair upstream's a2l_start talks to its addr2line server over; two fixed ints and a " *
        "2-element Cint vector it fills) and close(2) (_cstack_close_fd, the child's end of that pair after the spawn; a descriptor this " *
        "file made itself, closed once), as pl-cstack.c calls them; alarm(2) in sigCrashHandler; CStackSize's getrlimit(2) (a 2-element " *
        "UInt64 vector it fills), pthread_self, pthread_getattr_np, pthread_attr_getstack and pthread_attr_destroy (a 128 byte " *
        "pthread_attr_t buffer, two Refs), destroyed only after a successful get; llvm.frameaddress, which reads no memory; " *
        "jl_active_task_stack (_task_stack_room): the running task in, four pointers out into four Refs, none of them followed"
    ),
    "pl-fli.jl ccall" => (
        4,
        "_poll_input_ready (pl-fli.c input_on_stream): poll(2) on one `_PollFd` in a " *
        "`Ref`, a count of 1, a timeout of 0, as " *
        "upstream calls it; the answer is an Int32 and the record is not read after the call. PL_dispatch (pl-fli.c): " *
        "upstream's two calls `(*GD->foreign.dispatch_events)(in)` (pl-fli.c:5748, :5753), `int (*)(IOSTREAM *)`: the C function pointer " *
        "PL_dispatch_hook stored (never C_NULL at the call), handed the IOSTREAM object as `Ref{IOSTREAM}` (rooted by " *
        "ccall) and returning a Cint that is not read" *
        ". _agc_may_free: `(*GD->atoms.gc_hook)(a->atom)` (pl-atom.c:1237), the `int (*)(atom_t)` PL_agc_hook stored, tested for " *
        "C_NULL, handed the atom word as a UInt64"
    ),
    "pl-init.jl ccall" => (
        1,
        "run_on_halt! (INIT3; pl-init.c run_on_halt): upstream's call `(*h->function)(rval, h->argument)` of a registered " *
        "`halt_function`, `int (*)(int, void *)`: the C function pointer a host or a C extension gave to PL_on_halt or " *
        "PL_exit_hook (a Julia callable would need an abstractly typed field); it is handed one Cint (the status) and the " *
        "opaque `void *` the registrant gave, and returns a Cint; the pointer is only ever the one `register_halt` stored"
    ),
    "pl-prof.jl ccall" => (
        31,
        "S13PROF1 (pl-prof.c). The functions of a foreign profile type (SWI-Prolog.h PL_prof_type_t), C function pointers a host or a C " *
        "extension registered, called as upstream calls them: `unify`, `get`, `release` (only when not NULL) and `activate`. " *
        "The clocks: clock_gettime(2) into a `Ref` of two Int64, LLVM's readcyclecounter (__rdtsc) and libjulia's jl_cpuid into a " *
        "`Ref` of four Int32. The sampling timer: sem_init on the engine's `Libc.malloc`ed sem_t, timer_create with a `Ref` " *
        "sigevent whose function is libc's sem_post, timer_settime with a `Ref` itimerspec, timer_delete and sem_trywait; the " *
        "return codes of timer_create and timer_settime are checked. Behind `Sys.iswindows()` the nine calls of upstream's arm (the " *
        "performance counter and QueryThreadCycleTime into Refs, timeSetEvent and timeKillEvent, an event of this file's own and its " *
        "wait); behind `Sys.isapple()` the ten of a libdispatch timer whose handler is libdispatch's own dispatch_semaphore_signal"
    ),
    "pl-sys.jl ccall" => (
        2,
        "_libc_setlocale (CT1a): the C library's setlocale(3) for setlocale/3, as pl-ctype.c calls it, once " *
        "to query (a NULL locale) and once to set; it is handed an integer category and a Cstring (Julia's " *
        "conversion refuses a NUL) or NULL, and returns a pointer that the caller reads at once"
    ),
    "pl-sys.jl unsafe_string" => (
        1,
        "_libc_setlocale (CT1a): copies the NUL-terminated name setlocale(3) answers, at once and only " *
        "when the answer is not NULL; libc's static buffer is read before any other call can overwrite it"
    ),
    "os/pl-spawn.jl @ccall" => (
        1,
        "S13SHELL: waitpid (_waitpid), as upstream calls it: a pid and options in, a `Ref{Cint}` the call fills, an Int32 out"
    ),
    "os/pl-spawn.jl ccall" => (
        15,
        "S13SHELL: the posix_spawn family. The file actions, the attributes and the signal set are zeroed Vector{UInt64}s of 1024, 1024 and 128 bytes " *
        "(glibc's records take 80, 336 and 128), made by the init call before any other and handed whole; posix_spawn itself gets NUL-ended byte " *
        "vectors and two NULL-ended pointer vectors, all held by GC.@preserve, and a `Ref{Cint}` for the pid. pipe and pipe2 fill a Vector{Cint} of 2; " *
        "strlen reads an entry of `environ`, compared with NULL first; ttyname_r gets a 4096-byte vector and its length"
    ),
    "os/pl-spawn.jl unsafe_load" => (
        3,
        "S13SHELL: `environ` of the C library, twice the variable and once its entries, in order up to the closing NULL"
    ),
    "os/pl-spawn.jl unsafe_wrap" => (
        1,
        "S13CPROC: _process_environ: the `strlen` bytes of an entry of `environ`, copied at once, not owned"
    ),
    "pl-wam.jl @inbounds" => (
        4,
        "S13POOL: pushFrame!, pushChoice!, pushFliFrame!, pushQuery!: the store into record `n` of a pool right after `n > length(pool) && " *
        "_more_records!`, which makes the pool at least `n` long: that test is the bounds check, so a push has one length test as before"
    ),
    "os/pl-stream.jl ccall" => (
        4,
        "ansi_wcrtomb and ansi_mbrtowc (ENC_ANSI): wcrtomb(3) into the caller's buffer `b` and mbrtowc(3) of one byte in a `Ref`, each with the caller's state vector; the (size_t)-1 answer is read as an error. " *
        "_set_errno: `__errno_location` (Linux) and `__error` (macOS), no argument, the address of the calling thread's errno"
    ),
    "os/pl-stream.jl unsafe_store!" => (
        2,
        "_set_errno: C's `errno = e`, one Cint at the address the C library gives for the calling thread (one arm per system)"
    ),
    "os/pl-ctype-pred.jl ccall" => (
        2,
        "pl_iswctype2_va (pl-ctype.c iswctype, `#if 0` upstream, not registered): libc's wctype(3) and iswctype(3), as " *
        "upstream calls them; wctype is handed the Cstring of the class name `_ctype_chars` answered (Julia's conversion " *
        "refuses a NUL) and returns an unsigned long compared with 0 before it is used, iswctype is handed a code " *
        "point as an unsigned int and that class value, and returns an int; no pointer is passed, no buffer written"
    ),
    "os/pl-file.jl ccall" => (
        3,
        "mbsnrtowcs (pl-file.c, the fallback where libc has none): libc's mbrtowc(3), as upstream calls it, handed the " *
        "one-element `c` Ref, `us` (inside the `nms` bytes the caller keeps alive; `es - us` bounds each call) and the " *
        "16-byte mbstate_t vector `ps`, and its (size_t)-1 and -2 answers are tested before `us` advances" *
        ". The buffered wide read: mbsnrtowcs with a NULL destination counts the characters of the preserved `buf` (n bytes), and mbrtowc converts them one by one, each bounded by `es - us`"
    ),
    "os/pl-file.jl @ccall" => (
        1,
        "pl_set_end_of_stream1_va (pl-file.c set_end_of_stream): ftruncate(2) of the stream's descriptor to its position, two " *
        "integers and no pointer; an answer other than 0 raises the error of errno"
    ),
    "os/pl-stream.jl @ccall" => (
        9,
        "S__poll (the waits of pl-stream.c and wait_for_input/3 of pl-file.c): poll(2) on the `_PollFd` vector `fds` " *
        "(GC.@preserve) with its length as the count and a slice of the timeout in milliseconds; `@ccall gc_safe = true` so " *
        "that a collection is not held up while it waits; the answer is an Int32, EINTR retried" *
        ". Files by descriptor: read(2) and write(2), through `@crt_ccall` and so not in the count, on the preserved `buf` with a " *
        "size inside it, both gc_safe, -1 read with errno; jl_lseek of integers only; open(2) of the Cstring `path` (Julia's conversion refuses a NUL)" *
        ". The file lock of open/4 (pl-file.c): fcntl(2) F_SETLK or F_SETLKW with the preserved `buf` (the struct flock), gc_safe while it waits, EINTR retried" *
        ". The open of a FIFO (S__open_fifo, S__fifo_has_writer): open(2) of the Cstring `path` without waiting, pipe2(2) into a " *
        "`Vector{Cint}` of two, tee(2) of two descriptors, one byte and a flag, close(2) of the pipe's ends and, after an error, of the file"
    ),
    "pl-term.jl ccall" => (
        6,
        "the six termcap calls of pl-term.c into libtinfo, the library the pinned libswipl links (Julia has no termcap): " *
        "tgetent (initTerm, pl-term.c:169; a MAX_TERMBUF byte vector under GC.@preserve and a Cstring), tgetnum " *
        "(lookupEntry, pl-term.c:221; a Cstring), tgetflag (pl-term.c:226; a Cstring), tgetstr (pl-term.c:231, in " *
        "_term_tgetstr; a Cstring and a Ref to a pointer into the preserved `_string_area`), tgoto (tty_goto, " *
        "pl-term.c:300; a Cstring and two ints, NULL tested) and tputs (tty_goto and tty_put, pl-term.c:304 and :319, " *
        "one helper _term_tputs; a 0-terminated preserved byte vector, an int and an @cfunction)"
    ),
    "pl-term.jl unsafe_string" => (
        2,
        "copies of NUL-terminated strings libtinfo owns, at once and only when the pointer is not NULL: what tgetstr " *
        "answered, for PL_new_atom (pl-term.c:232), and what tgoto answered, compared with OOPS and written by tputs " *
        "(pl-term.c:301 and :304)"
    ),
    "pl-term.jl @ccall" => (
        1,
        "tty_size (pl-term.c:427): ioctl(fd, TIOCGWINSZ, &ws), the `struct winsize` a Ref of four UInt16 the call " *
        "fills; a result other than 0 raises the system error with errno (Julia's displaysize asks stdout, not the " *
        "descriptor of user_input)"
    ),
    "swipl-ld.jl ccall" => (
        3,
        "the calls of swipl-ld.c on a raw `int` descriptor, for which Base has no public call with the C's answer: " *
        "read and write in copy_fd (swipl-ld.c:1577 and :1582; an 8192 byte buffer, the count returned and errno on " *
        "failure, the write repeated after a short count) and fchmod in createOutput (swipl-ld.c:1660; Base's chmod " *
        "takes a path, not the descriptor of the file that is open)"
    ),
    "wrap-gcc.jl ccall" => (
        1,
        "_wrapgcc_kill_self, `kill(getpid(), WTERMSIG(status))` (wrap-gcc.c:91): a foreign call because Base's `kill` " *
        "takes a child `Process` only, with no method that signals the process itself; two ints, no pointer"
    ),
    "pl-alloc.jl ccall" => (
        7,
        "_malloc_numeric_property and set_malloc: tcmalloc's reader and writer of a numeric property, found with dlsym as " *
        "upstream's weak imports, called only when found (a NUL-terminated name; a size_t to fill, or a size_t); " *
        "initPTMalloc: glibc's mallinfo2(3), no argument, a struct of ten sizes, found with dlsym as upstream's " *
        "weak import; the rest is pl-alloc.c's temporary memory: the page size (sysconf(_SC_PAGESIZE), as upstream), mmap in " *
        "tmp_malloc (NULL address, a size rounded to pages; MAP_FAILED tested before any write) and munmap in " *
        "tmp_realloc (the whole pages past the new size) and tmp_free (the start and the size the header holds)"
    ),
    "pl-alloc.jl unsafe_load" => (
        6,
        "tmp_malloc_size, tmp_realloc and tmp_free read the block's header as upstream reads `map_region`: the size " *
        "and the mmapped flag, 16 bytes below the pointer `tmp_malloc` returned; the callers hand back only such a " *
        "pointer (C_NULL is tested first)"
    ),
    "pl-alloc.jl unsafe_store!" => (
        4,
        "tmp_malloc and tmp_realloc write that header (size, mmapped flag) into the block malloc, realloc or mmap " *
        "just returned, only when it is not NULL; the block holds the request plus the 16 header bytes"
    ),
    "pl-alloc.jl unsafe_copyto!" => (
        2,
        "tmp_realloc: upstream's two memcpy calls into a new larger block; the count is the old block's size less the " *
        "header (cut to the request in the malloc-to-mmap case), within both blocks"
    ),
    "pl-load.jl ccall" => (
        5,
        "pl-load.c as upstream calls libc: dlopen (a Cstring and the flags), dlerror, dlsym (a handle and a Cstring), " *
        "dlclose, and the call of the function `dlsym` found, `(*ef)()` of pl_call_shared_object_function, only when " *
        "the address is not NULL (that it is a function is the caller's word, as in upstream)"
    ),
    "pl-load.jl unsafe_load" => (
        1,
        "_dlerror_keep: the bytes of the NUL-terminated message dlerror(3) answers, up to its NUL, only when it is not NULL"
    ),
    "pl-gmp.jl unsafe_rational" => (
        4,
        "mpq_set_d, mpq_addsub, mpq_mul and mpq_div: the pair comes from mpq_canonicalize one line before (gcd " *
        "removed, denominator positive, a zero denominator raises), so the Rational is canonical without the second " *
        "gcd of the checked constructor, as bf_gmp.c normalizes once; no memory access"
    ),
    "os/windows/win32.jl ccall" => (
        12,
        "the Win32 API as the Windows headers declare it, one call per function, behind `Sys.iswindows()`: a text goes in as a NUL-ended " *
        "vector, a result comes back in a vector of the size the call is told or in a Ref, and its length is read within that vector"
    ),
    "pl-nt.jl unsafe_trunc" => (
        2,
        "Pause_nt: the C casts `(LONGLONG)(t * 10000000.0)` and `(DWORD)(t * 1000.0)` of pl-nt.c's Pause, which " *
        "convert without a check; `t` is above 0 there; no memory access"
    ),
    "os/pl-tai.jl ccall" => (
        7,
        "(Windows: _tzset without arguments) TAI1: the six libc calls of pl-tai.c and pl-os.c, as upstream makes them, for the host's local time " *
        "and zone (Julia has no wrapper for them): localtime_r (PL_localtime_r), mktime (_c_mktime), strftime " *
        "(_c_strftime, a 256 byte buffer the call fills, read up to its NUL), asctime_r (_c_asctime_r, a 64 byte " *
        "buffer, 26 are written), mbstowcs (_c_mbstowcs, an `Int32` buffer of max + 1 and a NUL-terminated copy " *
        "of the text) and tzset (do_tzset); each is handed a `Ref{CTm}` (the glibc layout), a Cstring or a " *
        "Julia vector that outlives the call, and returns an integer, or a pointer the caller reads at once"
    ),
    "os/pl-tai.jl unsafe_load" => (
        2,
        "tz_offset and tz_name (pl-tai.c): the C library's variables `timezone` (a `long`) and `tzname` (two " *
        "`char *`), read through `cglobal` after `tzset` as upstream reads them (HAVE_VAR_TIMEZONE); " *
        "`tzname` is read at index 1 or 2 only (`dst` is cut to 0 or 1), the array's two entries"
    ),
    "os/pl-tai.jl unsafe_string" => (
        1,
        "tz_name (pl-tai.c): copies the NUL-terminated zone name `tzname[dst]` points to, at once and " *
        "only when the pointer is not NULL; libc's static string is read before any other call can change it"
    ),
    "os/pl-glob.jl ccall" => (
        5,
        "S13DIVFLAG3 _readdir_names: opendir(3), readdir(3) (each also by its name for a 64-bit inode on macOS) and closedir(3), as pl-glob.c calls them (Julia's readdir sorts and leaves " *
        "`.` and `..` out); a Cstring in (a NUL is refused), the DIR handle compared with C_NULL, handed to readdir until it answers " *
        "NULL, then closed once; nothing between the calls yields to another task"
    ),
    "os/pl-glob.jl unsafe_string" => (
        1,
        "_readdir_names: copies `d_name`, the NUL-terminated string at byte 19 of the 64-bit Linux `struct dirent` (21 on macOS) readdir(3) " *
        "answered, at once and only when that pointer is not NULL, before the next readdir can reuse the record"
    ),
    "os/pl-locale.jl ccall" => (
        5,
        "CT1 LOCALE: the C library's locale calls of pl-locale.c, as upstream makes them, to read the " *
        "LC_NUMERIC conventions of a named locale without changing the process's locale (fill_locale_from_name): " *
        "newlocale (a mask and a Cstring, Julia's conversion refuses a NUL), uselocale twice (set the " *
        "thread's locale, put the old one back) and freelocale, each handed that handle, and localeconv " *
        "(_read_lconv), which takes nothing and returns the pointer to libc's `struct lconv`, read at once"
    ),
    "pl-thread.jl ccall" => (
        13,
        "_exit_note_threads! (ORIGINAL, S13HALT2): `jl_generating_output()` of Julia's runtime, no argument, returns an integer. " *
        "set_os_thread_name_from_charp on macOS: pthread_setname_np with the name alone, NUL-ended. " *
        "_timer_stop (ORIGINAL): `jl_close_uv`, the call of Base's own `close(::Timer)`, on a timer whose handle is not NULL and that is " *
        "still open, both tested under the iolock; Julia frees the handle. " *
        "ThreadCPUTime: lseek(2) (pl-thread.c:7699) on the descriptor the /proc entry keeps open, integers only, the result not " *
        "read, as upstream; Base has no public seek on a raw descriptor. " *
        "gettid (pl-thread.c `_syscall0(pid_t, gettid)`): syscall(__NR_gettid), as upstream's `info->pid = gettid()` in set_system_thread_id " *
        "reads the OS id of the calling thread for `thread_property(T, system_thread_id(Id))`; one integer in, an integer out. " *
        "pl_thread_setconcurrency2_va (pl-thread.c thread_setconcurrency/2): pthread_getconcurrency() (takes nothing, returns the " *
        "level) and pthread_setconcurrency(level) (one integer), the two calls upstream makes, the level a checked Prolog integer. " *
        "set_os_thread_name_from_charp (pl-thread.c set_os_thread_name_from_charp): pthread_self() (takes nothing, returns the " *
        "thread handle) and pthread_setname_np(handle, name), the two calls upstream makes, the name a NUL-terminated byte vector " *
        "of at most 15 bytes. " *
        "pl_thread_affinity3_va (pl-thread.c thread_affinity/3): sched_getaffinity(tid, 128, buf) and sched_setaffinity(tid, 128, buf), the two calls " *
        "upstream makes, each handed an integer thread id, the size 128 and a 128-byte Julia vector (cpu_set_t) that outlives the call" *
        ". The /proc CPU-time cache: read(2) of at most `length(buffer) - 1` bytes into the caller's vector (_procps_read); SyncUserCPU: perror(3) of a literal when clock_gettime fails. thread_affinity/3 counts two calls (get and set)"
    ),
    "os/pl-locale.jl unsafe_load" => (
        3,
        "_read_lconv: the first three fields of libc's `struct lconv` (decimal_point, thousands_sep, grouping: " *
        "three `char *`, the first fields of the struct by the C standard), read through the pointer " *
        "localeconv answers while the thread's locale is still the one asked for; never past index 3"
    ),
    "os/pl-locale.jl unsafe_string" => (
        1,
        "_c_string_bytes: copies one NUL-terminated string of that `struct lconv` into a Julia vector, at " *
        "once and only when the pointer is not NULL (a NULL gives no bytes), as pl-locale.c's strdup does"
    ),
    "minizip/unzip.jl unsafe_load" => (
        1,
        "unzReadCurrentFile's stored (method 0) branch, unzip.c's byte-copy loop: reads `uDoCopy` bytes from the " *
        "`next_in` of the entry's z_stream, with uDoCopy = min(avail_in, avail_out) taken one line before, so it " *
        "stays inside the compressed-data buffer `read_buffer` that avail_in counts"
    ),
    "minizip/unzip.jl unsafe_store!" => (
        9,
        "unzip.c's z_stream stores through the offsets of src/zlib4pl.jl: the five fields zeroed at the " *
        "inflater's start (total_out, zalloc, zfree, opaque, next_in), avail_in zeroed twice, and in the " *
        "stored-data copy loop the write of `uDoCopy` bytes into `next_out` (uDoCopy <= avail_out) and " *
        "total_out; the record is the 112-byte block z_stream_alloc made, every offset below its size"
    ),
    "minizip/zip.jl unsafe_load" => (
        2,
        "zip.c's stored-data branch of zipWriteInFileInZip copies `copy_this` (<= avail_in and <= avail_out) " *
        "bytes out of `next_in`, and the DATA_TYPE read of the ASCII test is one Cint of the z_stream " *
        "block z_stream_alloc made (offset Z_STREAM_OFF_DATA_TYPE, below its size)"
    ),
    "minizip/zip.jl unsafe_store!" => (
        10,
        "zip.c's z_stream stores through the offsets of src/zlib4pl.jl: total_in, total_out and data_type " *
        "set at the deflater's start, zalloc, zfree and opaque nulled, total_in zeroed again, and in the " *
        "stored-data copy loop the write of `copy_this` bytes into `next_out` (copy_this <= avail_out) and " *
        "the two totals; the record is the block z_stream_alloc made, every offset below its size"
    ),
    "pl-zip.jl ccall" => (
        4,
        "ZIP1-MAP, pl-zip.c map_file and unmap_file: libc's open (a Cstring and an int flag), mmap (NULL " *
        "address, a size, PROT_READ, MAP_SHARED, a descriptor, offset 0: it answers MAP_FAILED on a failure, " *
        "tested by map_file before any read), close, and munmap (given only the start and length of a mapping " *
        "map_file made); each returns an int or a pointer, none writes through an argument"
    ),
    "pl-zip.jl unsafe_wrap" => (
        1,
        "S13AS, `_zip_mapped_bytes`: a vector over the mapping zip_open_archive made with map_file (start, and a length " *
        "stop - start from the same mapped_file record), read only until unmap_file; no write goes through it, and the " *
        "mapping is not freed by Julia"
    ),
    "zlib4pl.jl ccall" => (
        11,
        "libz (Zlib_jll) as zlib4pl.c calls it: zlibVersion, inflateInit_, inflateInit2_, inflateGetHeader, " *
        "inflate, inflateEnd, deflateInit_, deflateInit2_, deflate, deflateEnd and crc32; each is handed a " *
        "pointer to a z_stream block z_stream_alloc made (zeroed, the 112 bytes of sizeof(z_stream)) or a " *
        "byte buffer and the count the caller checked, and the version/size pair libz verifies itself"
    ),
    "zlib4pl.jl unsafe_load" => (
        12,
        "the z_stream and gz_header field readers (next_in, avail_in, total_in, next_out, avail_out, total_out, " *
        "adler, msg; done, os, xflags, time): one aligned field at a fixed offset of a block z_stream_alloc " *
        "or gz_header_alloc made (offsets below sizeof), as zlib4pl.c reads the C struct's members"
    ),
    "zlib4pl.jl unsafe_store!" => (
        4,
        "the z_stream field writers (next_in, avail_in, next_out, avail_out): one aligned field at a fixed " *
        "offset of a block z_stream_alloc made (offsets below sizeof(z_stream)), as zlib4pl.c's sync_stream " *
        "and zread/zwrite store the C struct's members"
    ),
    "zlib4pl.jl unsafe_string" => (
        2,
        "z_stream_msg copies zlib's NUL-terminated error message, only when the `msg` pointer is not NULL, " *
        "and zlib_version copies the NUL-terminated static string zlibVersion() answers; both at once"
    ),
    "mkvmi.jl ccall" => (
        1,
        "remove_file (mkvmi.c): remove(3), as upstream calls it, handed the path as a Cstring and returning a Cint"
    ),
    "pl-prims.jl unsafe_convert" => (
        2,
        "compareAtoms (NUL-ATOM-1): the name pointer of each of the two Symbols, both held by GC.@preserve"
    ),
    "pl-prims.jl unsafe_load" => (
        2,
        "compareAtoms (NUL-ATOM-1): the two NUL-terminated names read byte by byte up to the first difference; the loop " *
        "ends at the terminating 0, so no read passes a name's end"
    ),
    "os/windows/pl-os-win.jl ccall" => (
        2,
        "xos_wtempnam: `_wtempnam` of two NUL-ended vectors, and `wcslen` of the string it allocated, which is freed " *
        "after the copy"
    ),
    "os/windows/pl-os-win.jl unsafe_wrap" => (
        1,
        "xos_wtempnam: that string as a vector of the length `wcslen` gave, copied before `free`"
    ),
    "os/windows/pl-stream-win.jl @ccall" => (
        1,
        "WSAPoll of a `Vector` of poll records with its own length as the count, the thread marked as waiting; behind " *
        "`Sys.iswindows()`"
    ),
    "os/windows/pl-thread-win.jl @ccall" => (
        5,
        "SetThreadDescription with GetCurrentThread, a NUL-ended text; PostThreadMessageW and OpenThread, numbers only; GetThreadTimes into four `FILETIME`s of a preserved vector; " *
        "behind `Sys.iswindows()`"
    ),
    "os/windows/uxnt-win.jl @ccall" => (
        2,
        "`_read` and `_write` of the C runtime: the caller's buffer and its length as the count, the thread marked as " *
        "waiting"
    ),
    "os/windows/uxnt-win.jl ccall" => (
        37,
        "the Win32 and C runtime calls of pl-nt's uxnt.c, one per function: a name goes in as a NUL-ended vector, a " *
        "result comes back in a vector of the size the call is told or in a Ref; behind `Sys.iswindows()`"
    ),
    "os/windows/win32_nt.jl @ccall" => (
        7,
        "GetTimeZoneInformation into a vector of the struct's 172 bytes; the four calls that wait, with the thread marked as waiting: WaitForSingleObject, MsgWaitForMultipleObjects (a vector " *
        "of handles with its length), Sleep and MessageBoxA (NUL-ended texts); LockFileEx (it waits too) and UnlockFileEx with a zeroed " *
        "vector of an OVERLAPPED's bytes; behind `Sys.iswindows()`"
    ),
    "os/windows/win32_nt.jl unsafe_load" => (
        1,
        "win32_timezone_seconds: the C runtime's `_timezone`, a 32-bit `long`, read once through the address dlsym gave and " *
        "only when it gave one; behind `Sys.iswindows()`"
    ),
    "pl-inline.jl unsafe_load" => (
        1,
        "LOAD_SEQ_CST (pl-inline.h): one sequentially consistent load of an integer field of a mutable object under GC.@preserve; " *
        "_field_ptr refuses a field that is not stored inline as an integer"
    ),
    "os/pl-prologflag.jl ccall" => (
        1,
        "_running_program (ORIGINAL): libuv's uv_exepath with a buffer of PATH_MAX bytes and its size in a Ref; the text is read up " *
        "to its 0 byte, only after a 0 result"
    ),
    "os/windows/win32_nt.jl ccall" => (
        43,
        "the Win32 API as the Windows headers declare it, one call per function: a text goes in as a NUL-ended vector, a " *
        "result comes back in a vector of the size the call is told or in a Ref; behind `Sys.iswindows()`"
    ),
    "pl-arith.jl @ccall" => (
        2,
        "seed_from_crypt_context: CryptAcquireContextA with a Ref for the provider, CryptGenRandom into a vector of 128 " *
        "bytes with 128 as the count; behind `Sys.iswindows()`"
    ),
    "pl-dde-win.jl ccall" => (
        15,
        "the DDE functions of user32 pl-dde.c calls, one per method of `dde_win32_api`: strings as NUL-ended vectors, " *
        "results as numbers or in a Ref; behind `Sys.iswindows()`"
    ),
    "pl-dde-win.jl unsafe_wrap" => (
        1,
        "DdeAccessData: the data block as a vector of the length the call wrote, copied before DdeUnaccessData ends the " *
        "access"
    ),
    "os/windows/pl-ntconsole-win.jl ccall" => (
        5,
        "the console functions of kernel32 pl-ntconsole.c calls, one per method of `win32_console_api`: preserved vectors " *
        "with their length, counts in a Ref; behind `Sys.iswindows()`"
    ),
    "os/windows/pl-ntconsole-win.jl @ccall" => (
        1,
        "ReadConsoleW, GC-safe because it waits for the user: a vector with its length, the count in a Ref; behind " *
        "`Sys.iswindows()`"
    ),
    "os/pl-fmt.jl @ccall" => (
        7,
        "~Ng of a big integer or a rational (pl-fmt.c formatFloat): libgmp's mpf_init2 (twice), mpf_set_z, mpf_set_q, gmp_snprintf and " *
        "mpf_clear, as upstream calls them. The mpf is a Julia object passed by Ref, initialised before and cleared after its one use; " *
        "gmp_snprintf gets the buffer with its length and one NUL-ended format, and its count is read before the buffer is used. " *
        "_fmt_c_snprintf_float: snprintf of one double with the buffer, its length and a NUL-ended format, tried again with the length it answers"
    ),
    "os/pl-apple.jl @ccall" => (
        6,
        "the CoreFoundation calls of pl-apple.c: objects CFLocaleCopyCurrent made and CFRelease gives back once, and a preserved vector with " *
        "its length; behind `Sys.isapple()`"
    ),
    "pl-nt-win.jl ccall" => (
        1,
        "PL_w32_running_under_wine: wine_get_version at the address GetProcAddress gave: no argument, a C string back"
    ),
    "pl-nt-win.jl unsafe_string" => (
        1,
        "that C string, static text of the DLL, copied; behind `Sys.iswindows()`"
    ),
    "pl-thread.jl @ccall" => (
        5,
        "ThreadCPUTime on macOS: pthread_self with pthread_mach_thread_np, numbers, and thread_info into a vector of the size the call is " *
        "told. gettid of the other systems: GetCurrentThreadId (Windows), pthread_threadid_np into a Ref (macOS), the calling " *
        "thread's own number"
    ),
    "pl-zip.jl @ccall" => (
        5,
        "map_file and unmap_file on Windows: CreateFileW of a NUL-ended vector, GetFileSize, CreateFileMappingW, " *
        "MapViewOfFile of the whole file, UnmapViewOfFile of that same address"
    )
)

@testset "type discipline" begin
    @testset "a method that builds terms binds T from the term type, not from a term (R1c)" begin
        hits = term_type_from_term_arg_uses(joinpath(pkgdir(LogicKernel), "src"))
        isempty(hits) || foreach(
            h -> println(stderr, "  T bound only by a term argument: src/", h), hits
        )
        @test isempty(hits)
        fx = mktempdir() do d
            write(joinpath(d, "fixture.jl"), _TD_TERMTYPE_FIXTURE)
            term_type_from_term_arg_uses(d)
        end
        @test fx == ["fixture.jl:1 bad1", "fixture.jl:2 bad2", "fixture.jl:6 bad3"]
    end

    @testset "a test file runs on the usual payload or says why not (S13PAYLOAD)" begin
        hits = unreasoned_payloads(@__DIR__)
        isempty(hits) || foreach(
            h -> println(stderr, "  a payload without `# payload: <reason>`: test/", h),
            hits
        )
        @test isempty(hits)
        # a file whose other payload gives its reason: the scan sees it when reasons are not read
        @test "core_lang/test_compare_swipl.jl" in
            first.(split.(unreasoned_payloads(@__DIR__; reasons=false), ':'))
        fx = mktempdir() do d
            write(joinpath(d, "fixture.jl"), _TD_PAYLOAD_FIXTURE)
            unreasoned_payloads(d), unreasoned_payloads(d; reasons=false)
        end
        @test fx[1] == ["fixture.jl:$n" for n in (1, 5, 7, 9, 11)]
        @test fx[2] == ["fixture.jl:$n" for n in (1, 4, 5, 6, 7, 9, 11)]
    end

    @testset "a comment that gives one thread as its reason is listed with its verdict (S13RULE1E)" begin
        root = pkgdir(LogicKernel)
        beyond = thread_reasons_beyond(root, THREAD_REASONS)
        isempty(beyond) || foreach(h -> println(stderr, "  one-thread reason: ", h), beyond)
        @test isempty(beyond)
        @test length(thread_reasons(root)) >= length(THREAD_REASONS) > 0            # both sides are there
        @test all(r -> haskey(THREAD_REASON_VERDICTS, r[3]), THREAD_REASONS)
        @test all(r -> length(r[4]) > 15, THREAD_REASONS)                           # every row says why
    end

    @testset "fixture: the one-thread rule fails a new comment, a removed one and a doubled one" begin
        mktempdir() do d
            mkpath(joinpath(d, "src", "os"))
            write(joinpath(d, "src", "os", "fx.jl"), _TD_THREAD_FIXTURE)
            f = "src/os/fx.jl"
            row(file, excerpt) =
                (file, excerpt, "holds", "a planted comment of the fixture")
            all4 = [
                row(f, "the kernel has one engine"),
                row(f, "as there is no other thread that could"),
                row(f, "a build without threads"),
                row(f, "# nothing to lock")
            ]
            beyond(rows) = thread_reasons_beyond(d, rows, ("src",))
            @test thread_reasons(d, ("src",)) == [
                "$f:1: one engine", "$f:3: no other thread", "$f:6: without threads",
                "$f:7: nothing to lock"
            ]
            @test beyond(all4) == String[]
            @test beyond(all4[2:4]) == ["$f:1: one engine"]                         # a comment on no list
            @test beyond(vcat(all4, [row(f, "one engine that is gone")])) ==
                ["$f: listed, but found 0 times: one engine that is gone"]
            @test beyond(vcat(all4, [row("src/gone.jl", "one engine")])) ==
                ["src/gone.jl: listed, but there is no such file: one engine"]
            @test beyond(vcat(all4, [row(f, "another thread waits")])) ==
                ["$f: listed, but it holds no phrase of the rule: another thread waits"]
            # an excerpt that ends inside the phrase does not cover it
            cut = "one engine f(x) = x the list is read without a barrier, as there is no other threa"
            @test beyond(vcat([row(f, cut)], all4[3:4])) == ["$f:3: no other thread"]
            write(joinpath(d, "src", "os", "fx.jl"), _TD_THREAD_FIXTURE^2)
            @test "$f: listed, but found 2 times: the kernel has one engine" in beyond(all4)
        end
    end

    @testset "a comment that leaves code for a later step is listed with its verdict (S13RULE1F)" begin
        root = pkgdir(LogicKernel)
        beyond = thread_reasons_beyond(root, WAITING_REASONS; phrase=WAITING_STEP)
        isempty(beyond) || foreach(h -> println(stderr, "  waits for a step: ", h), beyond)
        @test isempty(beyond)
        @test length(thread_reasons(root; phrase=WAITING_STEP)) >= length(WAITING_REASONS) >
            0
        @test all(r -> haskey(WAITING_VERDICTS, r[3]) && length(r[4]) > 15, WAITING_REASONS)
    end

    @testset "fixture: the rule on later steps finds each phrase, and no other wait" begin
        mktempdir() do d
            mkpath(joinpath(d, "src"))
            write(joinpath(d, "src", "fx.jl"), _TD_WAITING_FIXTURE)
            found(rows) = thread_reasons_beyond(d, rows, ("src",); phrase=WAITING_STEP)
            all7 = [
                "src/fx.jl:1: a later step", "src/fx.jl:2: wait for AV2",
                "src/fx.jl:3: comes with G1",
                "src/fx.jl:4: not ported yet", "src/fx.jl:5: until TB6",
                "src/fx.jl:6: NOT STARTED",
                "src/fx.jl:8: left for F8"
            ]
            @test found(NTuple{4, String}[]) == all7
            row = (
                "src/fx.jl",
                "the test is a later step",
                "open",
                "a planted comment of the fixture"
            )
            @test found([row]) == all7[2:7]
            @test found([
                row, ("src/fx.jl", "waits for the lock", "other", "holds no phrase")
            ]) ==
                vcat(
                [
                    "src/fx.jl: listed, but it holds no phrase of the rule: waits for the lock"
                ],
                all7[2:7]
            )
        end
    end

    @testset "no Any in LogicKernel's src beyond the allowlist" begin
        hits = any_uses_beyond(joinpath(pkgdir(LogicKernel), "src"))
        isempty(hits) || foreach(h -> println(stderr, "  Any at src/", h), hits)
        @test isempty(hits)
        @test all(v -> length(v[2]) == v[1], values(ANY_ALLOWED))           # a reason per site
        @test all(v -> all(r -> length(r) > 20, v[2]), values(ANY_ALLOWED)) # every reason says why
    end

    @testset "fixture: the Any allowlist fails a new site, a removed one and an unlisted file" begin
        mktempdir() do d
            write(joinpath(d, "fx.jl"), _TD_ANY_FIXTURE)
            listed(n) = Dict("fx.jl" => (n, fill("a planted site of the fixture", n)))
            @test any_uses_beyond(d, listed(3)) == String[]
            @test any_uses_beyond(d, listed(2)) == ["fx.jl: 3 uses, the allowlist says 2"]
            @test any_uses_beyond(d, listed(4)) == ["fx.jl: 3 uses, the allowlist says 4"]
            @test any_uses_beyond(d, Dict{String, Tuple{Int, Vector{String}}}()) ==
                ["fx.jl:3", "fx.jl:4", "fx.jl:6"]
            gone = Dict("gone.jl" => (1, ["a listed file that is no longer there"]))
            @test any_uses_beyond(d, merge(listed(3), gone)) ==
                ["gone.jl: 0 uses, the allowlist says 1"]
        end
    end

    @testset "no abstractly typed struct field in LogicKernel beyond the named allowlist" begin
        bad = abstract_fields_beyond(LogicKernel)
        isempty(bad) || foreach(b -> println(stderr, "  ", b), bad)
        @test isempty(bad)
        # both sides non-empty, through the one extractor: the tree has exactly the listed fields
        found = nonconcrete_fields(LogicKernel)
        @test length(found) == 28
        @test sort!([first(split(f, "::")) for f in found]) ==
            sort!(collect(keys(ABSTRACT_FIELD_ALLOWED)))
        @test sort!(collect(keys(ABSTRACT_FIELD_ALLOWED))) == [
            "IOSTREAM.ld", "PL_blob_t.acquire", "PL_blob_t.compare", "PL_blob_t.load",
            "PL_blob_t.release", "PL_blob_t.save", "PL_blob_t.write",
            "PL_global_data.resources_DB", "PL_local_data.thread_messages",
            "PL_thread_attr.cancel", "PL_thread_info.cancel", "PL_thread_info.discarded",
            "PL_thread_info.thread_data", "code_gc_sync.functor_atoms", "defer_cell.mem",
            "gd_profile.thread", "jpl_key_value.e", "jpl_native_state_t.ldmain",
            "linger_list.object", "qprop_enum.q", "rdf_db.search_states",
            "sweep_state_t.ld", "swipl_module_state_t.ldmain", "tbl_component.owner",
            "thread_dcell.ld", "thread_state.gced_threads", "thread_state.main_messages",
            "worklist.owner"
        ]
        @test all(
            v -> length(v[1]) > 5 && length(v[2]) > 20, values(ABSTRACT_FIELD_ALLOWED)
        )  # a type and a cycle each
        @test isempty(ANY_ALLOWED)                                              # `Any` stays unlisted
    end

    @testset "no unchecked memory access in src beyond the allowlist" begin
        found = Dict{String, Int}()
        for u in unchecked_uses(joinpath(pkgdir(LogicKernel), "src"))
            file_line, construct = split(u, ' '; limit=2)
            k = first(split(file_line, ':')) * " " * construct
            found[k] = get(found, k, 0) + 1
        end
        want = Dict(k => v[1] for (k, v) in _TD_UNCHECKED_ALLOWED)
        for k in sort!(collect(union(keys(found), keys(want))))
            n, listed = get(found, k, 0), get(want, k, 0)
            n == listed || println(
                stderr, "  unchecked access: ", k, ": ", n,
                " uses, the allowlist says ", listed
            )
        end
        @test found == want
        @test all(v -> length(v[2]) > 20, values(_TD_UNCHECKED_ALLOWED))   # every entry says why
    end

    @testset "the allowlisted unsafe_copyto! checks its own range" begin
        ctx, data = LogicKernel.sha1_ctx(), collect(UInt8(1):UInt8(80))
        @test LogicKernel._sha1_memcpy!(ctx, 60, data, 0, 4) === nothing      # exactly to the end
        @test_throws BoundsError LogicKernel._sha1_memcpy!(ctx, 60, data, 0, 8) # past wbuf
        @test_throws BoundsError LogicKernel._sha1_memcpy!(ctx, 0, data, 76, 8) # past data
        @test_throws BoundsError LogicKernel._sha1_memcpy!(ctx, -1, data, 0, 4)
    end

    @testset "fixture: the unchecked scan finds exactly the planted uses" begin
        mktempdir() do d
            write(joinpath(d, "fx.jl"), _TD_UNCHECKED_FIXTURE)
            @test unchecked_uses(d) == [
                "fx.jl:2 @inbounds", "fx.jl:3 unsafe_load", "fx.jl:4 @propagate_inbounds",
                "fx.jl:6 unsafe_copyto!", "fx.jl:7 ccall"
            ]
        end
    end

    @testset "fixture: the Any scan finds exactly the planted uses" begin
        mktempdir() do d
            write(joinpath(d, "fx.jl"), _TD_ANY_FIXTURE)
            @test any_uses(d) == ["fx.jl:3", "fx.jl:4", "fx.jl:6"]
        end
    end

    @testset "fixture: the field check finds exactly the planted fields" begin
        fx = Base.include_string(Module(:TDHost), _TD_FIELD_FIXTURE)
        @test nonconcrete_fields(fx) == [
            "Bad1.a::Any", "Bad2.b::Real", "Bad3.c::Vector",
            "Bad4.d::Union{Char, Float64, Int64, String, Symbol}"
        ]
    end

    @testset "fixture: the abstract-field allowlist fails a fifth field, a stale entry and a changed type" begin
        fx = Base.include_string(Module(:TDHost2), _TD_FIELD_FIXTURE)
        ty4 = "Union{Char, Float64, Int64, String, Symbol}"
        all4 = Dict(
            "Bad1.a" => ("Any", "a planted abstract field of the fixture"),
            "Bad2.b" => ("Real", "a planted abstract field of the fixture"),
            "Bad3.c" => ("Vector", "a planted abstract field of the fixture"),
            "Bad4.d" => (ty4, "a planted wide union of the fixture")
        )
        @test nonconcrete_fields(fx) != String[]                       # the extractor's side is non-empty
        @test abstract_fields_beyond(fx, all4) == String[]
        # a fifth, unlisted abstract field: the same fixture with one entry taken off the list
        @test abstract_fields_beyond(fx, delete!(copy(all4), "Bad4.d")) ==
            ["abstract field: Bad4.d::" * ty4]
        @test abstract_fields_beyond(fx, Dict{String, Tuple{String, String}}()) == [
            "abstract field: Bad1.a::Any", "abstract field: Bad2.b::Real",
            "abstract field: Bad3.c::Vector", "abstract field: Bad4.d::" * ty4
        ]
        # a stale entry: the field is gone (Bad9.z), or is no longer abstract (Good.e::Int)
        gone = merge(
            all4, Dict("Bad9.z" => ("Any", "a listed field that is no longer there"))
        )
        @test abstract_fields_beyond(fx, gone) ==
            ["Bad9.z: listed, but not an abstract field of the module"]
        conc = merge(
            all4, Dict("Good.e" => ("Int64", "a listed field that is now concrete"))
        )
        @test abstract_fields_beyond(fx, conc) ==
            ["Good.e: listed, but not an abstract field of the module"]
        # a listed field whose declared type changed
        chg = merge(
            all4, Dict("Bad2.b" => ("Number", "a planted abstract field of the fixture"))
        )
        @test abstract_fields_beyond(fx, chg) ==
            ["Bad2.b: declared Real, the allowlist says Number"]
    end
end

# THE CONDITION SLOT ON A TERM TYPE WITH NO `Int64` PAYLOAD (D-0231; V9d decision 3): C_IFTHENELSE,
# C_IFTHEN, C_FASTCOND, C_SOFTIF and C_SOFTCUT keep a choice point's position in a frame slot. It
# was written as `mk_gnd(T, ::Int64)`, a `MethodError` on such a type (AV3-W4 found it through
# findall/3 under MOD2), so every if-then-else failed there. The rows run each writer on the fixture
# type `Term{Union{BigInt, Float64, String}}` (an integer is a `BigInt`, AV3-W4's), built as terms
# and compiled: the type reads no integer from text. Expected: swipl 10.1.19, probed 2026-10-29
# (the same goals from text; the fixture type itself cannot be given to swipl): 1, 2, 1, 1, 1, 1, 1.
"Clause `td_t(X) :- body(X)` compiled on term type `T`; run it; return `X`'s term and the opcodes."
function _td_cond_row(::Type{T}, body::Function) where {T}
    LK = LogicKernel
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    user = LK.MODULE_user(gd)
    k = LK.fresh_var_keys!(4)
    X, Y = mk_var(T, k), mk_var(T, k + UInt64(1))
    h = mk_expr(T, T[mk_sym(T, :td_t), X])
    pr = LK.lookupProcedure(mk_sym(T, :td_t), 1, user)
    cl = LK.compileClause(gd, ld, h, body(X, Y), pr, user)
    LK.assertDefinition!(gd, pr.definition, cl, LK.CL_END)
    ops = Symbol[]
    pc = LK.Code(cl, 1)
    while pc.pc <= length(cl.codes)
        push!(ops, LK.codeTable(LK.decode(pc)).name)
        pc = LK.stepPC(pc)
    end
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(T, k + UInt64(2)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, pr, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    ans = LK.export_cells(ld, LK.cell_export{T}(), -(a + 1))
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return rc, ans, ops
end

@testset "the condition slot holds a position on a term type with no Int64 payload (D-0231)" begin
    TB = LogicKernel.Term{Union{BigInt, Float64, String}}
    @test !LogicKernel._holds_payload(TB, Int64)
    s(x) = mk_sym(TB, Symbol(x))
    c(f, xs...) = mk_expr(TB, TB[s(f), xs...])
    i(n) = mk_gnd(TB, big(n))
    rows = [
        ("( true -> X = 1 ; X = 2 )", :C_IFTHENELSE, 1,
            (X, Y) -> c(";", c("->", s("true"), c("=", X, i(1))), c("=", X, i(2)))),
        ("( fail -> X = 1 ; X = 2 )", :C_IFTHENELSE, 2,
            (X, Y) -> c(";", c("->", s("fail"), c("=", X, i(1))), c("=", X, i(2)))),
        ("( true -> X = 1 )", :C_IFTHEN, 1, (X, Y) -> c("->", s("true"), c("=", X, i(1)))),
        ("Y = a, ( atom(Y) -> X = 1 ; X = 2 )", :C_FASTCOND, 1,
            (X, Y) -> c(",", c("=", Y, s("a")),
                c(";", c("->", c("atom", Y), c("=", X, i(1))), c("=", X, i(2))))),
        ("( true *-> X = 1 ; X = 2 )", :C_SOFTIF, 1,
            (X, Y) -> c(";", c("*->", s("true"), c("=", X, i(1))), c("=", X, i(2)))),
        (
            "\\+ fail, X = 1",
            :C_NOT,
            1,
            (X, Y) -> c(",", c("\\+", s("fail")), c("=", X, i(1)))
        ),
        ("freeze(V, X = 1), V = a", :I_CALL, 1,
            (X, Y) -> c(",", c("freeze", Y, c("=", X, i(1))), c("=", Y, s("a"))))
    ]
    for (goal, op, want, body) in rows
        rc, ans, ops = _td_cond_row(TB, body)
        ok = rc in (LogicKernel.PL_S_TRUE, LogicKernel.PL_S_LAST)
        @test (goal, op in ops, ok) == (goal, true, true)
        @test (goal, kind(ans) === GND && LogicKernel.gnd_value(ans) == want) ==
            (goal, true)
    end
end

# AN INTEGER BEYOND `Int64` ON THE SAME FIXTURE TYPE (LB4 b2, `_untagged_int` in src/pl-fli.jl): there
# every integer is a value-table word, so arg/3's position (get_arg_integer_ex) and sort/4's key
# (get_key_arg_ex) read a small one through `_untagged_int`, which must answer `nothing` for one outside
# `Int64`'s range; the reader then takes upstream's large-integer branch. Expected: swipl 10.1.19, probed
# 2026-11-03: `arg(1180591620717411303424, f(a), X)` fails, `sort(1180591620717411303424, @<, [f(a)], L)`
# fails. A `1` beside each is the positive control (X = a; L = [f(a)]).
@testset "arg/3 and sort/4 on a term type with no Int64 payload: an integer beyond Int64 (LB4 b2)" begin
    TB = LogicKernel.Term{Union{BigInt, Float64, String}}
    s(x) = mk_sym(TB, Symbol(x))
    c(f, xs...) = mk_expr(TB, TB[s(f), xs...])
    i(n) = mk_gnd(TB, big(n))
    l(xs...) = foldr((x, t) -> c("[|]", x, t), xs; init=LogicKernel.mk_nil(TB))   # `[]`, not the atom '[]'
    big70 = big(2)^70
    rows = [
        ("arg(2^70, f(a), X)", false, (X, Y) -> c("arg", i(big70), c("f", s("a")), X)),
        (
            "sort(2^70, @<, [f(a)], X)",
            false,
            (X, Y) -> c("sort", i(big70), s("@<"), l(c("f", s("a"))), X)
        ),
        ("arg(1, f(a), X)", true, (X, Y) -> c("arg", i(1), c("f", s("a")), X)),
        (
            "sort(1, @<, [f(a)], X)",
            true,
            (X, Y) -> c("sort", i(1), s("@<"), l(c("f", s("a"))), X)
        )
    ]
    for (goal, want, body) in rows
        rc, _, _ = _td_cond_row(TB, body)
        ok = rc in (LogicKernel.PL_S_TRUE, LogicKernel.PL_S_LAST)
        @test (goal, ok, rc == LogicKernel.PL_S_FALSE) == (goal, want, !want)
    end
    rc, ans, _ = _td_cond_row(TB, (X, Y) -> c("arg", i(1), c("f", s("a")), X))
    @test (rc in (LogicKernel.PL_S_TRUE, LogicKernel.PL_S_LAST), ans == s("a")) ==
        (true, true)
end

# THE MANIFEST'S LIVE-METHOD FILTER (test/static_analysis_gates.jl `_current_method`; measured
# 2026-10-14): a method Revise DELETED — the old signature of a re-signed function — is not live; a
# live one is, and so is each method of an ambiguous pair (the gate must still check those).
module _TDCurrent
f(x::Int) = 1
g(x::Integer, y::Int) = 1
g(x::Int, y::Integer) = 2
end
@testset "the manifest's live-method filter: a deleted method is not live" begin
    old = only(methods(_TDCurrent.f))
    @test _current_method(old)
    Base.delete_method(old)                     # what Revise does when a signature changes
    Core.eval(_TDCurrent, :(f(x::Int, y::Int) = 2))
    @test !_current_method(old)
    @test _current_method(only(methods(_TDCurrent.f)))
    @test all(_current_method, methods(_TDCurrent.g))
end
