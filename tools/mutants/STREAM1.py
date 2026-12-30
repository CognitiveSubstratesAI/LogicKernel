# ORIGINAL: STREAM1's mutant list — the close hooks of pl-stream.c (src/os/pl-stream.jl); no swipl-devel counterpart.
# tools/mutants/STREAM1.py — the mutation battery of STREAM1, run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as INIT17.py).
# NOTHING here has run on the kernel: each KILL names the testset of test/core_lang/test_stream1_swipl.jl EXPECTED to kill the mutant (state: evidence/STREAM1/handoff.md).
# Every `old` was checked (python3 -I text count) to occur EXACTLY once in its source file, ids unique, new != old, the TARGETS files present with @test.
# The `old` strings are in the repo's formatted style BEFORE `tools/warm.sh fmt`: RE-FIT any that fmt rewraps.
# TARGETS (audit D-0238): grep of src/, test/, tools/ for `Sclosehook`, `run_close_hooks`, `close_hook`, `close_hooks`, `Scleanup`, `STRYLOCK`, `unallocStream`:
# only test/core_lang/test_stream1_swipl.jl calls them (the manifest names them). The mutants of S__close and of the IOSTREAM constructor alter code
# every stream close passes, so they also list the two files that close memory and string streams (test_init12_swipl.jl, test_read_swipl.jl).
# EQUIVALENT / UNOBSERVABLE (not listed, with the code reason):
#   * unallocStream's `s.context == 0` as `<= 0`: a context is an index into the table, never negative.
#   * run_close_hooks's order when only ONE hook is registered: one element, one order.
#   * S__close's hooks before `S_close`: no hook of the tests looks at the handle.
STREAM1T = "test/core_lang/test_stream1_swipl.jl"
INIT12T = "test/core_lang/test_init12_swipl.jl"
READT = "test/core_lang/test_read_swipl.jl"
TARGETS = [STREAM1T, INIT12T, READT]
T = [STREAM1T]
WIDE = [STREAM1T, INIT12T, READT]
ST = "src/os/pl-stream.jl"


def m(id, old, new, targets=T, file=ST):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # ---- STRYLOCK ----
    m("STREAM1-L1 STRYLOCK refuses (KILL 'STRYLOCK': === true)",
      "    return !(m !== nothing && recursiveMutexTryLock(m) == EBUSY)\n", "    return false\n"),
    m("STREAM1-L2 STRYLOCK looks at the stream (KILL 'STRYLOCK': a closed stream)",
      "    return !(m !== nothing && recursiveMutexTryLock(m) == EBUSY)\n", "    return s.magic == SIO_MAGIC\n"),
    # ---- unallocStream ----
    m("STREAM1-U1 unallocStream warns for a stream without context (KILL 'unallocStream': isempty(take!(io)))",
      "    if s.context != 0 && !s.context_closed      # see getStreamContext()", "    if s.context == 0 && !s.context_closed      # see getStreamContext()"),
    m("STREAM1-U2 unallocStream never warns (KILL 'unallocStream': the warning text)",
      "    if s.context != 0 && !s.context_closed      # see getStreamContext()", "    if false      # see getStreamContext()"),
    m("STREAM1-U3 unallocStream answers false for every stream (KILL 'unallocStream': === true)",
      "return (s.flags & SIO_STATIC) == 0\nend\nunallocStream(", "return false\nend\nunallocStream("),
    m("STREAM1-U4 unallocStream words the warning differently (KILL 'unallocStream': the text)",
      "stream $(_stream_address(s)) has context??", "stream $(_stream_address(s)) has no context"),
    m("STREAM1-U5 unallocStream clears the context (KILL 'unallocStream': context == 3)",
      "    S__erase_exception(s, ld)\n    return (s.flags", "    S__erase_exception(s, ld)\n    s.context = 0\n    return (s.flags"),
    m("STREAM1-U6 unallocStream writes nothing (KILL 'unallocStream': the text)",
      "        print(err, \"WARNING: unallocStream(): stream $(_stream_address(s)) has context??\\n\")\n", "        nothing\n"),
    # ---- Sclosehook ----
    m("STREAM1-H1 Sclosehook registers nothing (KILL 'Sclosehook, run_close_hooks, S__close': length(close_hooks) == 1)",
      "    pushfirst!(close_hooks, hook)\n    return 0", "    return 0"),
    m("STREAM1-H2 Sclosehook registers at the end (KILL 'Sclosehook, run_close_hooks, S__close': [:h2, :h1])",
      "    pushfirst!(close_hooks, hook)\n    return 0", "    push!(close_hooks, hook)\n    return 0"),
    m("STREAM1-H3 Sclosehook answers -1 (KILL 'Sclosehook, run_close_hooks, S__close': == 0)",
      "    pushfirst!(close_hooks, hook)\n    return 0", "    pushfirst!(close_hooks, hook)\n    return -1"),
    m("STREAM1-H4 Sclosehook registers twice (KILL 'Sclosehook, run_close_hooks, S__close': length == 1)",
      "    pushfirst!(close_hooks, hook)\n    return 0", "    pushfirst!(close_hooks, hook)\n    pushfirst!(close_hooks, hook)\n    return 0"),
    # ---- run_close_hooks ----
    m("STREAM1-R1 the own hook is not called (KILL 'the stream's own close hook': [:own, :registered])",
      "        Base.invokelatest(hook[], c === nothing ? nothing : c[])\n", "        nothing\n"),
    m("STREAM1-R2 the own hook stays (KILL 'the stream's own close hook': close_hook === nothing, the run twice)",
      "        s.close_hook = nothing\n    end\n", "    end\n"),
    m("STREAM1-R3 the own hook is only called when there is none (KILL 'the stream's own close hook')",
      "    if hook !== nothing\n        c = s.closure", "    if hook === nothing\n        c = s.closure"),
    m("STREAM1-R4 the list runs oldest first (KILL 'Sclosehook, run_close_hooks, S__close': [:h2, :h1])",
      "close_hooks[end - left + 1]", "close_hooks[left]"),
    m("STREAM1-R5 the oldest hook is skipped (KILL 'Sclosehook, run_close_hooks, S__close': [:h2, :h1])",
      "    while left > 0\n        Base.invokelatest(close_hooks", "    while left > 1\n        Base.invokelatest(close_hooks"),
    m("STREAM1-R6 the newest hook is skipped (KILL 'Sclosehook, run_close_hooks, S__close': [:h2, :h1])",
      "    left = length(close_hooks)    ", "    left = length(close_hooks) - 1    "),
    m("STREAM1-R8 every hook is called with the oldest one's index (KILL 'Sclosehook, run_close_hooks, S__close': [:h2, :h1])",
      "close_hooks[end - left + 1]", "close_hooks[end]"),
    m("STREAM1-R9 the list hooks are called without the stream (KILL 'Sclosehook, run_close_hooks, S__close': log[1][2] === s)",
      "close_hooks[end - left + 1], s)", "close_hooks[end - left + 1], nothing)"),
    m("STREAM1-R10 the list runs before the own hook (KILL 'the stream's own close hook': [:own, :registered])",
      "    hook = s.close_hook\n    if hook !== nothing\n", "    foreach(h -> Base.invokelatest(h, s), close_hooks)\n    hook = s.close_hook\n    if hook !== nothing\n"),
    m("STREAM1-R11 run_close_hooks closes the stream (KILL 'the stream's own close hook': u.magic == SIO_MAGIC)",
      "        left = min(left - 1, length(close_hooks))\n    end\n",
      "        left = min(left - 1, length(close_hooks))\n    end\n    s.magic = SIO_CMAGIC\n"),
    # ---- Scleanup ----
    m("STREAM1-C1 Scleanup forgets nothing (KILL 'Scleanup': isempty(close_hooks))",
      "    empty!(close_hooks)\n    return nothing", "    return nothing"),
    m("STREAM1-C2 Scleanup forgets the oldest hook only (KILL 'Scleanup': isempty, nothing is called)",
      "    empty!(close_hooks)\n    return nothing", "    isempty(close_hooks) || pop!(close_hooks)\n    return nothing"),
    # ---- S__close ----
    m("STREAM1-S1 S__close runs no hooks (KILL 'Sclosehook, run_close_hooks, S__close': length(log) == 1)",
      "    run_close_hooks(s)                          # deletes Prolog registration\n", "", WIDE),
    m("STREAM1-S2 S__close runs the hooks after marking the stream closed (KILL 'Sclosehook, run_close_hooks, S__close': log[1][3] == SIO_MAGIC)",
      "    run_close_hooks(s)                          # deletes Prolog registration\n    s.magic = SIO_CMAGIC\n",
      "    s.magic = SIO_CMAGIC\n    run_close_hooks(s)                          # deletes Prolog registration\n", WIDE),
    m("STREAM1-S3 S__close runs the hooks for an already closed stream (KILL 'Sclosehook, run_close_hooks, S__close': Sclose(t) == -1, isempty(log))",
      ("    if s.magic != SIO_MAGIC                     # already closed!?\n"
       "        Base.Libc.errno(EINVAL)                 # also deals with erased streams\n"),
      ("    if s.magic != SIO_MAGIC                     # already closed!?\n"
       "        Base.Libc.errno(EINVAL)                 # also deals with erased streams\n"
       "        run_close_hooks(s)\n"), WIDE),
    m("STREAM1-S4 a new stream has a close hook (KILL 'the stream's own close hook': close_hook === nothing)",
      "-1, nothing, nothing, Int32(0), nothing,", "-1, nothing, nothing, Int32(0), Ref{Function}(_ -> nothing),", WIDE),
]
