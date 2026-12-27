# ORIGINAL: PLAT20 — rows of the Windows names of pl-main.c at the pin (swipl-devel 18168e629eab): `consoleHandlerRoutine` (89-98),
# `claim_control_c` (110-115) and `wmain` (141-169), in src/pl-main-win.jl. The expected values are the C at the pin, hand-written: the
# functions exist only in a Windows build and run on Windows's console and entry, so swipl 10.1.20 (Linux) cannot be asked about them;
# each testset names the lines it follows. The exceptions are the exit status and the standard output of `wmain`'s runs: they are the
# rows of evidence/MAINGAP1/main_rows.out (swipl 10.1.20, `swipl -f none -F none <args>`, LC_ALL=C), the same that test_maingap1.jl keeps
# for `main`, because `wmain` is `main` with a wide argument vector (the `HAVE_WMAIN` branch of the same function).
# test/core_lang/test_plat20.jl — NOT RUN when written (edit-only lane). The Win32 calls are the injected callables of a NamedTuple `w`
# (src/pl-main-win.jl header); here each callable records its call into a log, so a call the C makes is a row the test can read:
#   * consoleHandlerRoutine: CTRL_C_EVENT raises SIGINT on the recorded thread and answers true; any other event answers false and
#     raises nothing; the thread id is read when the event comes, not when the handler was made;
#   * claim_control_c: the thread id is taken from `GetCurrentThreadId`, then the handler is removed (`false`), then added (`true`), the
#     one handler both times, and the handler it registered answers a control event as `consoleHandlerRoutine` does;
#   * wmain: the claim before the initialisation (150) and after it (162); no second claim where the initialisation ends the run (a
#     halt inside it, an option refused) because the C never gets to 162; an epilog build (`SWIPL_EPILOG`: `O_CTRLC` undefined) makes
#     no claim and sets the `epilog` flag; the wide argument vector reaches `PL_winitialise!` (two characters stay two characters).
# UNVERIFIED (values of the Windows SDK, written from memory of <wincon.h> and the CRT's <signal.h>, not read from the headers):
# CTRL_C_EVENT 0, CTRL_BREAK_EVENT 1, CTRL_CLOSE_EVENT 2, CTRL_LOGOFF_EVENT 5, CTRL_SHUTDOWN_EVENT 6, SIGINT 2. The kernel's own copies
# are `W32_CTRL_C_EVENT` and `W32_SIGINT`; this file writes the numbers again, so a wrong copy in the source fails a row only where
# the SDK's value differs from the one written here: that is the check on the source, the SDK is the check on both.
# UNVERIFIED on the kernel: nothing here was run; the call counts of the `wmain` rows assume that `-t halt` runs inside `PL_toplevel` (after
# the second claim) and `-g halt(3)` ends inside `PL_initialise!`, as test_maingap1.jl's rows of `main` say; the gate decides.
# Mutation-tested by tools/mutants/PLAT20.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the term layer: src/pl-main-win.jl (wmain) over the engine, as test_maingap1.jl's `main` rows
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P20 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"""
A seam whose callables record into `log`: `(:tid,)` for `GetCurrentThreadId` (it answers `tid[]`), `(:set, handler, add)` for
`SetConsoleCtrlHandler` (it answers true), `(:raise, thread_id, sig)` for `PL_w32thread_raise`.
"""
function _p20_seam(log::Vector{Any}, tid::Ref{Int})
    return (
        get_current_thread_id=() -> (push!(log, (:tid,)); tid[]),
        set_console_ctrl_handler_routine=(h, add) -> (push!(log, (:set, h, add)); true),
        w32thread_raise=(t, s) -> (push!(log, (:raise, t, s)); nothing)
    )
end

@testset "PLAT20 the state: main_thread_id starts at 0 (pl-main.c:80, a static)" begin
    st = LK.console_ctrl_state()
    @test st.main_thread_id == 0
    @test st.main_thread_id isa UInt32                    # DWORD
    st.main_thread_id = 9
    @test LK.console_ctrl_state().main_thread_id == 0     # two states are two statics: nothing is shared
    @test LK.console_ctrl_state(UInt32(5)).main_thread_id == 5
end

@testset "PLAT20 the SDK values the source uses are the ones written from the headers (UNVERIFIED, see the file header)" begin
    @test LK.W32_CTRL_C_EVENT == 0
    @test LK.W32_SIGINT == 2
end

@testset "PLAT20 consoleHandlerRoutine (pl-main.c:89-98)" begin
    # CTRL_C_EVENT (92-94): PL_w32thread_raise(main_thread_id, SIGINT); return true
    log = Any[]
    w = _p20_seam(log, Ref(1))
    st = LK.console_ctrl_state(UInt32(4242))
    @test LK.consoleHandlerRoutine(w, st, 0) === true
    @test log == Any[(:raise, 4242, 2)]
    @test log[1][2] isa UInt32                            # the DWORD the state holds, as it was recorded

    # the thread id is read when the event comes (93 reads the static at the call), so a later claim is followed
    st.main_thread_id = UInt32(77)
    @test LK.consoleHandlerRoutine(w, st, 0) === true
    @test log[end] == (:raise, 77, 2)
    @test length(log) == 2

    # a fresh static (0) is what the first event after no claim would raise on
    log0 = Any[]
    @test LK.consoleHandlerRoutine(_p20_seam(log0, Ref(1)), LK.console_ctrl_state(), 0) ===
        true
    @test log0 == Any[(:raise, 0, 2)]

    # every other event (97: return false): nothing is raised, the next handler is called by Windows
    # (UNVERIFIED SDK values: BREAK 1, CLOSE 2, LOGOFF 5, SHUTDOWN 6; 99 is no event)
    for id in (1, 2, 5, 6, 99)
        logn = Any[]
        @test LK.consoleHandlerRoutine(
            _p20_seam(logn, Ref(1)), LK.console_ctrl_state(UInt32(4242)), id
        ) === false
        @test isempty(logn)
    end

    # the id is a DWORD: an unsigned value of the same number takes the same branch
    log3 = Any[]
    @test LK.consoleHandlerRoutine(_p20_seam(log3, Ref(1)), st, UInt32(0)) === true
    @test log3 == Any[(:raise, 77, 2)]
    @test LK.consoleHandlerRoutine(_p20_seam(log3, Ref(1)), st, UInt32(1)) === false
    @test length(log3) == 1
end

@testset "PLAT20 claim_control_c (pl-main.c:110-115)" begin
    log = Any[]
    tid = Ref(1234)
    w = _p20_seam(log, tid)
    st = LK.console_ctrl_state()
    @test LK.claim_control_c(w, st) === nothing           # void
    # 112: main_thread_id = GetCurrentThreadId()
    @test st.main_thread_id == 1234
    # 112-114 in this order: the thread id, the handler removed (false), the handler added (true)
    @test length(log) == 3
    @test log[1] == (:tid,)
    @test log[2][1] == :set && log[2][3] === false
    @test log[3][1] == :set && log[3][3] === true
    # one handler, both times (the function address consoleHandlerRoutine of 113 and 114)
    @test log[2][2] == log[3][2]
    h = log[3][2]
    @test h isa LK.console_ctrl_handler
    @test h == LK.console_ctrl_handler(w, st)             # equal to a handler made from the same seam and state: the seam can find it
    @test !(h == LK.console_ctrl_handler(w, LK.console_ctrl_state()))   # another state is another handler
    # the registered handler is `consoleHandlerRoutine` over this state: CTRL_C raises SIGINT on the recorded thread (93)
    empty!(log)
    @test h(0) === true
    @test log == Any[(:raise, 1234, 2)]
    empty!(log)
    @test h(1) === false
    @test isempty(log)

    # a second claim (the one after PL_initialise, 162) takes the then-current thread id and registers again, off then on
    empty!(log)
    tid[] = 555
    LK.claim_control_c(w, st)
    @test st.main_thread_id == 555
    @test [x[1] for x in log] == [:tid, :set, :set]
    @test [x[3] for x in log[2:3]] == [false, true]
    @test log[2][2] == h                                  # the same handler as the first claim made: the seam removes what it had added

    # the thread id is a DWORD
    @test st.main_thread_id isa UInt32
end

# the standard rows of swipl 10.1.20 (evidence/MAINGAP1/main_rows.out; `swipl -f none -F none <args>`, LC_ALL=C): (args, exit status, stdout)
const _P20_ROWS = Tuple{Vector{String}, Int, String}[
    (["-t", "halt"], 0, ""),
    (["-g", "halt(3)"], 3, ""),
    (["-g", "true", "-t", "halt"], 0, ""),
    (["-g", "fail", "-t", "halt"], 1, ""),
    (["-g", "write(hello),nl", "-t", "halt"], 0, "hello\n"),
    (["-t", "true"], 0, ""),
    (["-t", "fail"], 1, ""),
    (["-t", "halt(4)"], 4, ""),
    (["--no-such-option-x"], 1, ""),
    (["--on-error=bogus"], 1, "")
]

"A wide argument vector: each argument as a `Vector{UInt16}` (a `wchar_t` is 16 bits on Windows)."
_p20_wide(args::Vector{String}) = Vector{UInt16}[transcode(UInt16, a) for a in args]

"""
A run of `wmain` on `args` (the words after `swipl -f none -F none`) with the exit seam off and the three standard streams in buffers:
`(answer, statuses recorded by the seam, standard output, the calls of the Win32 seam, the state)`.
"""
function _p20_run(args::Vector{String}; epilog::Bool=false, tid::Int=7777)
    gd = LK.PL_global_data{_P20}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_P20}(gd)
    bufs = (IOBuffer(), IOBuffer(), IOBuffer())
    LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, bufs[1])
    uo = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, bufs[2])
    ue = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, bufs[3])
    log = Any[]
    st = LK.console_ctrl_state()
    w = _p20_seam(log, Ref(tid))
    wargv = _p20_wide(String["swipl", "-f", "none", "-F", "none", args...])
    r = LK.wmain(w, st, gd, ld, wargv; epilog=epilog)
    LK.Sflush(uo)
    LK.Sflush(ue)
    return r, copy(gd.halt_exited), String(take!(bufs[2])), log, st
end

"The kernel's `main` on the same arguments and a fresh database: `(answer, statuses, standard output)`; the narrow form of `_p20_run`."
function _p20_run_main(args::Vector{String}; epilog::Bool=false)
    gd = LK.PL_global_data{_P20}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_P20}(gd)
    bufs = (IOBuffer(), IOBuffer(), IOBuffer())
    LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, bufs[1])
    uo = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, bufs[2])
    ue = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, bufs[3])
    r = LK.main(gd, ld, String["swipl", "-f", "none", "-F", "none", args...]; epilog=epilog)
    LK.Sflush(uo)
    LK.Sflush(ue)
    return r, copy(gd.halt_exited), String(take!(bufs[2]))
end

@testset "PLAT20 wmain (pl-main.c:141-169) against swipl 10.1.20 ($(LK_TERM_IMPL))" begin
    @test !isempty(_P20_ROWS)
    for (args, status, out) in _P20_ROWS
        @testset "swipl -f none -F none $(join(args, ' '))" begin
            r, exited, o, log, st = _p20_run(args)
            # the status and the output are those of swipl, as `main`'s (the same sequence with the wide arguments)
            @test r == status
            @test !isempty(exited)
            @test first(exited) == status
            @test o == out
            # 150: the claim before the initialisation happened, whatever the run does next (the first three calls)
            @test length(log) >= 3
            @test [x[1] for x in log[1:3]] == [:tid, :set, :set]
            @test st.main_thread_id == 7777
            # the narrow `main` answers the same on the same arguments
            @test (r, exited, o) == _p20_run_main(args)
        end
    end
end

@testset "PLAT20 wmain: the claim after PL_initialise (pl-main.c:161-163) happens where the run reaches it" begin
    # `-t halt`: PL_initialise succeeds, the second claim (162) runs, then PL_toplevel runs `halt` (165-166): two claims
    r, exited, _, log, _ = _p20_run(["-t", "halt"])
    @test r == 0
    @test exited == [0]
    @test [x[1] for x in log] == [:tid, :set, :set, :tid, :set, :set]
    @test [x[3] for x in log if x[1] == :set] == [false, true, false, true]
    @test log[2][2] == log[3][2] == log[5][2] == log[6][2]   # the one handler throughout

    # `-t true`: the toplevel returns true: PL_toplevel() ? 0 : 1 is 0 (165), PL_halt(0) (166); the two claims all the same
    r, exited, _, log, _ = _p20_run(["-t", "true"])
    @test r == 0
    @test exited == [0]
    @test length(log) == 6

    # `-t fail`: the toplevel fails, status 1 (165); the claim of 162 came before it
    r, exited, _, log, _ = _p20_run(["-t", "fail"])
    @test r == 1
    @test exited == [1]
    @test length(log) == 6

    # `-g halt(3)`: the halt ends the process inside PL_initialise (158), so 161-163 and 165 are never reached: one claim only
    r, exited, _, log, _ = _p20_run(["-g", "halt(3)"])
    @test r == 3
    @test exited == [3]
    @test [x[1] for x in log] == [:tid, :set, :set]

    # a command line PL_initialise refuses (`--on-error=bogus`, status 1 and the usage on stderr in swipl 10.1.20): 158-159 PL_halt(1),
    # one halt (the seam returned where `exit` does not), one claim, the answer 1
    r, exited, _, log, _ = _p20_run(["--on-error=bogus"])
    @test r == 1
    @test exited == [1]
    @test [x[1] for x in log] == [:tid, :set, :set]
end

@testset "PLAT20 wmain: the handler a run registered raises SIGINT on the thread that ran it (150, 162)" begin
    r, _, _, log, st = _p20_run(["-t", "halt"]; tid=31337)
    @test r == 0
    @test st.main_thread_id == 31337
    h = log[end][2]                                       # the handler of the last claim
    @test h isa LK.console_ctrl_handler
    empty!(log)
    @test h(0) === true
    @test log == Any[(:raise, 31337, 2)]
end

# pl-main.c:155-157 (`#if SWIPL_EPILOG`): the epilog flag is set before PL_initialise; and 49-57: O_CTRLC is defined only when the build is
# not an epilog one, so an epilog build makes no claim at all (149-151, 161-163 are compiled out). swipl itself has no `epilog` flag (`n`).
@testset "PLAT20 wmain: an epilog build sets the epilog flag and makes no claim (pl-main.c:53-57, 149-163)" begin
    goal = "(current_prolog_flag(epilog,true)->write(y);write(n)),nl"
    r, exited, o, log, st = _p20_run(["-g", goal, "-t", "halt"]; epilog=true)
    @test o == "y\n"
    @test r == 0
    @test exited == [0]
    @test isempty(log)                                    # no GetCurrentThreadId, no SetConsoleCtrlHandler
    @test st.main_thread_id == 0                          # the static was never written
    @test (r, exited, o) == _p20_run_main(["-g", goal, "-t", "halt"]; epilog=true)

    # the same goal in the non-epilog build: swipl 10.1.20 prints `n` (evidence/MAINGAP1/main_rows.out), and the claims are made
    r, exited, o, log, st = _p20_run(["-g", goal, "-t", "halt"]; epilog=false)
    @test o == "n\n"
    @test r == 0
    @test length(log) == 6
    @test st.main_thread_id == 7777

    # a halt inside the initialisation, epilog build: still no claim, and the status is the goal's
    r, exited, _, log, _ = _p20_run(["-g", "halt(3)"]; epilog=true)
    @test r == 3
    @test isempty(log)
end

# `wmain` hands PL_winitialise the wide argv (143-144): each wide argument is read as characters, so a goal that mentions two
# characters outside ASCII still sees two characters (the conversion to UTF-8 bytes is PL_winitialise's, src/pl-init.jl `_winit_argv`).
@testset "PLAT20 wmain: the wide argument vector is read as characters (pl-main.c:143-144 PL_winitialise)" begin
    # U+20AC (the euro sign) and U+00E9: one `wchar_t` each; 3 and 2 UTF-8 bytes, but atom_length counts characters
    goal = "atom_length('€é', N), write(N), nl"
    r, exited, o, _, _ = _p20_run(["-g", goal, "-t", "halt"])
    @test r == 0
    @test o == "2\n"
    # PLAT20-wmain-init-truncates-wide-chars: the count alone does not see it (two units cut to two bytes are still two characters);
    # the codes do. pl-init.c:1418-1450 writes each `wchar_t` of 0x7f and above with `utf8_put_char`, so the codes are U+20AC and
    # U+00E9 = [8364,233]; the mutant passes the low byte of each unit, and 8364 (low byte 0xAC) does not come back.
    r, exited, o, _, _ = _p20_run(["-g", "atom_codes('€é', L), write(L), nl", "-t", "halt"])
    @test r == 0
    @test o == "[8364,233]\n"
    # a vector of 16-bit units written out by hand for ASCII words (the code of each character), `swipl -f none -F none -t halt`
    gd = LK.PL_global_data{_P20}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_P20}(gd)
    bufs = (IOBuffer(), IOBuffer(), IOBuffer())
    LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, bufs[1])
    uo = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, bufs[2])
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, bufs[3])
    log = Any[]
    wargv = Vector{UInt16}[
        UInt16[0x73, 0x77, 0x69, 0x70, 0x6c],                    # swipl
        UInt16[0x2d, 0x66], UInt16[0x6e, 0x6f, 0x6e, 0x65],      # -f none
        UInt16[0x2d, 0x46], UInt16[0x6e, 0x6f, 0x6e, 0x65],      # -F none
        UInt16[0x2d, 0x74], UInt16[0x68, 0x61, 0x6c, 0x74]       # -t halt
    ]
    @test LK.wmain(_p20_seam(log, Ref(1)), LK.console_ctrl_state(), gd, ld, wargv) == 0
    @test gd.halt_exited == [0]
    @test length(log) == 6
end
