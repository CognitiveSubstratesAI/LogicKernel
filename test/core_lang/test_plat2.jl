# ORIGINAL: PLAT2's rows — the 42 names of pl-nt.c (the Windows runtime file) of swipl-devel 18168e629eab (the pin) that src/pl-nt.jl
# holds. The Win32 calls are stand-in callables (a `NamedTuple` `w` of closures that write into a log), so the logic around them runs
# on any host; the expected values are the C at the pin, hand-written: a Linux swipl 10.1.20 cannot be asked about any of them, so
# each testset names the pl-nt.c lines it follows (the convention of test_locgap1.jl). The numbers of the Windows SDK headers
# (SW_*, SE_ERR_*, ERROR_*, CSIDL_*, MUI_*, WAIT_*, MB_*, LANG_*) are NOT in the pin: each is written as a literal and marked
# UNVERIFIED where it is used.
# test/core_lang/test_plat2.jl — on every term type:
#   * the console and message names (hasConsole, win_input_ready, PlMessage, WinErrorNo, WinError), Pause_nt, ftruncate_nt, CpuTime_nt,
#     setOSPrologFlags_nt, findExecutable, findModulePath, get_showCmd, utf8towcs_buffer;
#   * the pseudo-console and process names (Swinpseudoconsole_attributes, Swinfree_pseudoconsole_attributes, inheritable_stream_handle,
#     win_exec, System_nt, pl_win_exec, win_shell, pl_win_module_file, PL_win_message_proc);
#   * the DLL names (load_library_search_flags, strip_win_prefix, win_add_dll_directory, win_remove_dll_directory, is_windows_abs_path,
#     PL_dlopen, PL_dlerror, PL_dlsym, PL_dlclose, win_process_modules);
#   * the folder and registry names (c99_snprintf, unify_csidl_path, win_folder, reg_open_key, win_registry_get_value, setStacksFromKey,
#     getDefaultsFromRegistry), PL_w32_running_under_wine, langid_num, win_get_user_preferred_ui_languages, _utf16_code_points,
#     PL_shell_failed_error.
# NOT HERE: CpuCount, have_console (only a Win32 call each: `setOSPrologFlags_nt` and `System_nt` take them as callables) and
# BeginPredDefs (UNAS1 holds the predicate table).
# Mutation-tested by tools/mutants/PLAT2.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

# ── helpers ──────────────────────────────────────────────────────────────────────────────────────
# a closure that answers the values of `vals` in order and raises when they are used up (a stand-in never loops on an empty queue)
function _nt_seq(vals)
    i = Ref(0)
    return function (args...)
        i[] += 1
        i[] > length(vals) && error("stand-in answers used up")
        return vals[i[]]
    end
end
# a stand-in that must not be called
_nt_never(name::String) = (args...) -> error("$name must not be called")

# the pending exception (nothing when none), read as its ball `error(Formal, Context)` and cleared
function _nt_ball(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    b = lk_answer(ld, ex)
    LK.PL_clear_exception(ld)
    return b
end
_nt_formal(b) = _rcanonical(child(b, 2))
# the message text of `context(_, Msg)`, or nothing when the context carries none
function _nt_msg(b)
    ctx = child(b, 3)
    kind(ctx) === EXPR || return nothing
    m = child(ctx, 3)
    return kind(m) === SYM ? String(lk_name(m)) : nothing
end
# a fresh term reference holding the atom `a`
function _nt_atom(ld, a)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, _rs(a))
    return t
end
# the atom a term reference holds, as text (nothing: not an atom)
function _nt_atom_text(ld, t)
    a = lk_answer(ld, t)
    return kind(a) === SYM ? String(lk_name(a)) : nothing
end

# ═════════════════════════════════════════════════════════════════════════════════════════════════
@testset "hasConsole (pl-nt.c:85-103)" begin
    # UNVERIFIED on the kernel: gate decides
    L = Any[]
    std = () -> (push!(L, :std); 7)
    mode = h -> (push!(L, (:mode, h)); true)
    # gui_app == false: "has been set explicitly", no Win32 call
    @test LK.hasConsole(
        false, _nt_never("get_std_handle"), _nt_never("get_console_mode")
    ) === true
    # gui_app set, no standard output handle: assume GUI, the mode is not asked
    @test LK.hasConsole(true, () -> nothing, _nt_never("get_console_mode")) === false
    # gui_app set, a handle: the answer of GetConsoleMode, which gets that handle
    @test LK.hasConsole(true, std, mode) === true
    @test L == Any[:std, (:mode, 7)]
    @test LK.hasConsole(true, () -> 7, h -> false) === false
end

@testset "win_input_ready (pl-nt.c:106-117)" begin
    # UNVERIFIED on the kernel: gate decides
    L = Any[]
    # no handle behind the stream: false, nothing is waited for
    @test LK.win_input_ready(:in, s -> nothing, _nt_never("wait"), _nt_never("events")) ===
        false
    # WaitForSingleObject(h, 0) != WAIT_OBJECT_0 (0, UNVERIFIED: winbase.h; 258 is WAIT_TIMEOUT): false, events not asked
    wait = (h, ms) -> (push!(L, (:wait, h, ms)); 258)
    @test LK.win_input_ready(:in, s -> 9, wait, _nt_never("events")) === false
    @test L == Any[(:wait, 9, 0)]
    # signalled: ready when the count is above 0
    @test LK.win_input_ready(:in, s -> 9, (h, ms) -> 0, h -> 3) === true
    @test LK.win_input_ready(:in, s -> 9, (h, ms) -> 0, h -> 0) === false
end

@testset "PlMessage (pl-nt.c:123-150)" begin
    # UNVERIFIED on the kernel: gate decides
    mk(; handle, mode, flag) = begin
        L = Any[]
        w = (
            get_std_handle=() -> handle, get_console_mode=h -> mode,
            write_error=s -> push!(L, (:err, s)),
            hwnd_flag=() -> flag,
            message_box=(h, t, c, f) -> push!(L, (:box, h, t, c, f))
        )
        (w, L)
    end
    # a console: "SWI-Prolog: ", the message, a newline, in this order on the error stream, no box
    w, L = mk(handle=7, mode=true, flag=nothing)
    @test LK.PlMessage(true, w, "boom %d") === nothing
    @test L == Any[(:err, "SWI-Prolog: "), (:err, "boom %d"), (:err, "\n")]
    w, L = mk(handle=nothing, mode=false, flag=nothing)
    @test LK.PlMessage(false, w, "x") === nothing                    # gui_app == false is a console
    @test L == Any[(:err, "SWI-Prolog: "), (:err, "x"), (:err, "\n")]
    # no console, no hwnd flag: a box owned by NULL (0), caption "SWI-Prolog", MB_OK | MB_TASKMODAL = 0x2000 (UNVERIFIED: winuser.h)
    w, L = mk(handle=nothing, mode=false, flag=nothing)
    @test LK.PlMessage(true, w, "boom") === nothing
    @test L == Any[(:box, 0, "boom", "SWI-Prolog", 0x2000)]
    # the hwnd flag 4242: the box is owned by it
    w, L = mk(handle=nothing, mode=false, flag=4242)
    LK.PlMessage(true, w, "boom")
    @test L == Any[(:box, 4242, "boom", "SWI-Prolog", 0x2000)]
end

@testset "WinErrorNo and WinError (pl-nt.c:158-199)" begin
    # UNVERIFIED on the kernel: gate decides
    # the language ids: LANG_ENGLISH/SUBLANG_ENGLISH_UK = 0x0809, LANG_NEUTRAL/SUBLANG_DEFAULT = 0x0400 (UNVERIFIED: winnt.h)
    UK, NEUTRAL = UInt16(0x0809), UInt16(0x0400)
    # the first try answers: the message, language UK, settled
    st = LK.WinErrorLang()
    @test (st.lang, st.lang_initialised) == (0, 0)
    calls = Any[]
    fm = (id, lang) -> (push!(calls, (id, lang)); "msg$id")
    @test LK.WinErrorNo(st, fm, 5) == "msg5"
    @test calls == Any[(5, UK)] && st.lang == UK && st.lang_initialised == 1
    # the first try fails and none has yet succeeded: retry in the neutral language, which is then kept
    st = LK.WinErrorLang()
    calls = Any[]
    fm2 = (id, lang) -> (push!(calls, (id, lang)); lang == UK ? nothing : "neutral")
    @test LK.WinErrorNo(st, fm2, 9) == "neutral"
    @test calls == Any[(9, UK), (9, NEUTRAL)] && st.lang == NEUTRAL &&
        st.lang_initialised == 1
    # both fail: "Unknown Windows error" after two tries, and the state is settled, so a later call makes ONE try
    st = LK.WinErrorLang()
    calls = Any[]
    fm3 = (id, lang) -> (push!(calls, (id, lang)); nothing)
    @test LK.WinErrorNo(st, fm3, 9) == "Unknown Windows error"
    @test length(calls) == 2
    @test LK.WinErrorNo(st, fm3, 9) == "Unknown Windows error"
    @test length(calls) == 3 && calls[3] == (9, NEUTRAL)
    # after a success in UK, a later failure makes one try only and the language stays UK
    st = LK.WinErrorLang()
    LK.WinErrorNo(st, (id, lang) -> "ok", 1)
    calls = Any[]
    @test LK.WinErrorNo(st, fm3, 2) == "Unknown Windows error"
    @test length(calls) == 1 && st.lang == UK
    # WinError passes GetLastError()'s id
    st = LK.WinErrorLang()
    calls = Any[]
    @test LK.WinError(st, (id, lang) -> (push!(calls, id); "m$id"), () -> 1234) == "m1234"
    @test calls == Any[1234]
end

@testset "Pause_nt (pl-nt.c:205-260)" begin
    # UNVERIFIED on the kernel: gate decides
    # the stand-ins write into `L`; `msg` and `sig` are the queues of MsgWaitForMultipleObjects / PL_handle_signals answers
    mk(; timer=99, msg=Int[], sig=Int[], pump=Bool[]) = begin
        L = Any[]
        mw = _nt_seq(msg)
        sg = _nt_seq(sig)
        pm = _nt_seq(pump)
        w = (
            switch_to_thread=() -> push!(L, :switch),
            create_waitable_timer=() -> timer,
            set_waitable_timer=(h, ft) -> push!(L, (:set, h, ft)),
            msg_wait=h -> (push!(L, (:wait, h)); mw(h)),
            pump_messages=() -> (push!(L, :pump); pm()),
            close_handle=h -> push!(L, (:close, h)),
            sleep_ms=ms -> push!(L, (:sleep, ms)),
            handle_signals=() -> (push!(L, :signals); sg())
        )
        (w, L)
    end
    # t <= 0: one switch of thread, no timer
    for t in (0.0, -1.0)
        w = (switch_to_thread=() -> :switched, create_waitable_timer=_nt_never("timer"))
        @test LK.Pause_nt(w, t) === true
    end
    w, L = mk(msg=[0])
    @test LK.Pause_nt(w, 0.0) === true && L == Any[:switch]           # one switch, the timer is not made, nothing waited for
    # a timer: the due time is -(t * 10_000_000) ticks
    w, L = mk(msg=[0])
    @test LK.Pause_nt(w, 1.5) === true
    @test L == Any[(:set, 99, -15000000), (:wait, 99), (:close, 99)]
    w, L = mk(msg=[0])
    LK.Pause_nt(w, 0.25)
    @test L[1] == (:set, 99, -2500000)
    # WAIT_OBJECT_0 + 1 (a message): pump once and handle signals once, then wait again
    w, L = mk(msg=[1, 0], sig=[0], pump=[true])
    @test LK.Pause_nt(w, 1.0) === true
    @test count(==(:pump), L) == 1 && count(==(:signals), L) == 1 && L[end] == (:close, 99)
    # the pump reports a pending exception: false, and NO CloseHandle (:232-233)
    w, L = mk(msg=[1], pump=[false])
    @test LK.Pause_nt(w, 1.0) === false
    @test !any(x -> x isa Tuple && x[1] == :close, L)
    # a negative answer of the signal handler: close the timer, then false
    w, L = mk(msg=[1], sig=[-1], pump=[true])
    @test LK.Pause_nt(w, 1.0) === false
    @test L[end] == (:close, 99)
    # -1 (WAIT_FAILED) or 258 (WAIT_TIMEOUT): leave the loop, true
    for rc in (-1, 258)
        w, L = mk(msg=[rc])
        @test LK.Pause_nt(w, 1.0) === true
        @test L[end] == (:close, 99)
    end
    # no timer (a pre-NT system): sleeps of 100 ms with the signals handled between, then the rest
    w, L = mk(timer=nothing, sig=[0, 0, 0, 0, 0])
    @test LK.Pause_nt(w, 0.0625) === true
    @test [x for x in L if x isa Tuple && x[1] == :sleep] == Any[(:sleep, 62)]
    w, L = mk(timer=nothing, sig=[0])
    @test LK.Pause_nt(w, 0.125) === true
    @test [x for x in L if x isa Tuple && x[1] == :sleep] ==
        Any[(:sleep, 100), (:sleep, 25)]
    w, L = mk(timer=nothing, sig=[0, 0, 0, 0, 0])
    @test LK.Pause_nt(w, 0.5) === true                                # exactly five rounds, no tail sleep
    @test [x for x in L if x isa Tuple && x[1] == :sleep] == fill((:sleep, 100), 5)
    # the signal handler answers -1 in the second round: false after two sleeps
    w, L = mk(timer=nothing, sig=[0, -1])
    @test LK.Pause_nt(w, 0.5) === false
    @test [x for x in L if x isa Tuple && x[1] == :sleep] == fill((:sleep, 100), 2)
end

@testset "ftruncate_nt (pl-nt.c:269-278)" begin
    # UNVERIFIED on the kernel: gate decides
    seen = Any[]
    @test LK.ftruncate_nt((fd, n) -> (push!(seen, (fd, n)); 0), 5, 100) == (0, 0)
    @test seen == Any[(5, 100)]
    @test LK.ftruncate_nt((fd, n) -> 22, 5, 100) == (-1, 22)          # errno = the error number
    @test LK.ftruncate_nt((fd, n) -> 1, 5, 100) == (-1, 1)
end

@testset "CpuTime_nt (pl-nt.c:290-317)" begin
    # UNVERIFIED on the kernel: gate decides
    # (kernel_high, kernel_low, user_high, user_low) = (1, 10_000_000, 2, 5_000_000):
    # user   = 2 * 429.4967296 + 5_000_000 * 1e-7 = 858.9934592 + 0.5 = 859.4934592
    # kernel = 1 * 429.4967296 + 10_000_000 * 1e-7 = 429.4967296 + 1.0 = 430.4967296
    times = () -> (1, 10_000_000, 2, 5_000_000)
    @test isapprox(LK.CpuTime_nt(times, LK.CPU_USER), 859.4934592; atol=1e-9)
    @test isapprox(LK.CpuTime_nt(times, LK.CPU_SYSTEM), 430.4967296; atol=1e-9)
    @test LK.CpuTime_nt(() -> nothing, LK.CPU_USER) == 0.0             # GetProcessTimes failed
    # DIVERGES row: the C asserts on a kind that is neither; the port answers 0.0
    @test LK.CpuTime_nt(times, 99) == 0.0
end

@testset "setOSPrologFlags_nt (pl-nt.c:330-336)" begin
    # UNVERIFIED on the kernel: gate decides
    L = Any[]
    LK.setOSPrologFlags_nt((n, v) -> push!(L, (n, v)), () -> 8)
    @test L == Any[("cpu_count", 8)]
    L = Any[]
    LK.setOSPrologFlags_nt((n, v) -> push!(L, (n, v)), () -> 8; msys2=true)
    @test L == Any[("cpu_count", 8), ("msys2", true)]
end

# the stand-ins of findExecutable / findModulePath: `handles` (module name -> handle), `names` (handle or nothing -> wide path)
function _nt_mod_w(; handles, names, long=true, ppath=true)
    L = Any[]
    w = (
        get_module_handle=n -> (push!(L, (:handle, n)); get(handles, n, nothing)),
        get_module_file_name=h -> (push!(L, (:file, h)); get(names, h, nothing)),
        long_file_name=p -> (push!(L, (:long, p)); long ? "L(" * p * ")" : nothing),
        prolog_path=p -> (push!(L, (:prolog, p)); ppath ? "P(" * p * ")" : nothing)
    )
    return w, L
end

@testset "findExecutable (pl-nt.c:344-375)" begin
    # UNVERIFIED on the kernel: gate decides
    names = Dict{Any, String}(1 => "W1", 2 => "W2", nothing => "WEXE")
    handles = Dict("swipl.dll" => 1, "libswipl.dll" => 2)
    # a loaded module: its file name through the long name and the Prolog path
    w, L = _nt_mod_w(handles=handles, names=names)
    @test LK.findExecutable(w, "swipl.dll") == "P(L(W1))"
    @test [x for x in L if x[1] == :handle] == Any[(:handle, "swipl.dll")]
    # an unknown module: libswipl.dll is looked up next, and its handle gives the file name
    w, L = _nt_mod_w(handles=handles, names=names)
    @test LK.findExecutable(w, "foo.dll") == "P(L(W2))"
    @test [x for x in L if x[1] == :handle] ==
        Any[(:handle, "foo.dll"), (:handle, "libswipl.dll")]
    @test (:file, 2) in L
    # no module: no lookup, the file name of the executable (hmod nothing)
    w, L = _nt_mod_w(handles=handles, names=names)
    @test LK.findExecutable(w, nothing) == "P(L(WEXE))"
    @test !any(x -> x[1] == :handle, L) && (:file, nothing) in L
    # both handles unknown: the file name is asked with nothing
    w, L = _nt_mod_w(handles=Dict{String, Int}(), names=names)
    @test LK.findExecutable(w, "foo.dll") == "P(L(WEXE))"
    @test (:file, nothing) in L
    # no file name: the Prolog path of the module name when one is given, else nothing
    w, L = _nt_mod_w(handles=Dict{String, Int}(), names=Dict{Any, String}())
    @test LK.findExecutable(w, "foo.dll") == "P(foo.dll)"
    w, L = _nt_mod_w(handles=Dict{String, Int}(), names=Dict{Any, String}())
    @test LK.findExecutable(w, nothing) === nothing
    # the long name fails: nothing, NOT the module-name fallback (:369)
    w, L = _nt_mod_w(handles=handles, names=names, long=false)
    @test LK.findExecutable(w, "swipl.dll") === nothing
    @test !any(x -> x[1] == :prolog, L)
end

@testset "findModulePath (pl-nt.c:377-396)" begin
    # UNVERIFIED on the kernel: gate decides
    names = Dict{Any, String}(1 => "W1")
    w, L = _nt_mod_w(handles=Dict("m.dll" => 1), names=names)
    @test LK.findModulePath(w, "m.dll") == "P(L(W1))"
    # an unknown module: nothing, no file-name call
    w, L = _nt_mod_w(handles=Dict{String, Int}(), names=names)
    @test LK.findModulePath(w, "m.dll") === nothing
    @test !any(x -> x[1] == :file, L)
    # a module with no file name, and a long name that fails: nothing
    w, L = _nt_mod_w(handles=Dict("m.dll" => 1), names=Dict{Any, String}())
    @test LK.findModulePath(w, "m.dll") === nothing
    w, L = _nt_mod_w(handles=Dict("m.dll" => 1), names=names, long=false)
    @test LK.findModulePath(w, "m.dll") === nothing
end

@testset "get_showCmd (pl-nt.c:408-447)" begin
    # UNVERIFIED on the kernel: gate decides
    db = _RDB()
    ld = db.ld
    # the absent argument (win_shell/2) is SW_SHOWNORMAL; the SW_* numbers are literals (UNVERIFIED: winuser.h)
    @test LK.get_showCmd(ld, 0) == 1
    table = (
        ("hide", 0), ("maximize", 3), ("minimize", 6), ("restore", 9), ("show", 5),
        ("showdefault", 10),
        ("showmaximized", 3), ("showminimized", 2), ("showminnoactive", 7), ("showna", 8),
        ("shownoactive", 4), ("shownormal", 1), ("normal", 1), ("iconic", 6)
    )
    for (name, n) in table
        @test LK.get_showCmd(ld, _nt_atom(ld, name)) == n
        @test _nt_ball(ld) === nothing
    end
    # an unknown name: nothing and domain_error(win_show, bogus)
    @test LK.get_showCmd(ld, _nt_atom(ld, "bogus")) === nothing
    b = _nt_ball(ld)
    @test b !== nothing && _nt_formal(b) == "domain_error(win_show,bogus)"
    # a name is matched whole, and case-sensitively
    @test LK.get_showCmd(ld, _nt_atom(ld, "Hide")) === nothing
    @test _nt_ball(ld) !== nothing
    # an integer and an unbound term: the text conversion raises its own error, no win_show domain error
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_integer(ld, t, 3)
    @test LK.get_showCmd(ld, t) === nothing
    b = _nt_ball(ld)
    @test b !== nothing && !occursin("win_show", _nt_formal(b))
    @test LK.get_showCmd(ld, LK.PL_new_term_ref(ld)) === nothing
    b = _nt_ball(ld)
    @test b !== nothing && !occursin("win_show", _nt_formal(b))
end

@testset "utf8towcs_buffer and the UTF-16 encoding (pl-nt.c:494-504)" begin
    # UNVERIFIED on the kernel: gate decides
    @test LK.utf8towcs_buffer("") == UInt16[0]
    @test LK.utf8towcs_buffer("ab") == UInt16[0x61, 0x62, 0]
    @test LK.utf8towcs_buffer("é") == UInt16[0xe9, 0]
    @test LK.utf8towcs_buffer("€") == UInt16[0x20ac, 0]
    @test LK.utf8towcs_buffer("￿") == UInt16[0xffff, 0]
    # above 0xFFFF a surrogate pair (the 2-byte wchar_t of Windows: pl-buffer.h:112-122)
    @test LK.utf8towcs_buffer("\U10000") == UInt16[0xd800, 0xdc00, 0]
    @test LK.utf8towcs_buffer("\U1f600") == UInt16[0xd83d, 0xde00, 0]
    @test LK.utf8towcs_buffer("\U10ffff") == UInt16[0xdbff, 0xdfff, 0]
end

# ═════════════════════════════════════════════════════════════════════════════════════════════════
# piece 2: the pseudo console, the process and the shell-failed error names
# the HANDLE values and the attribute list the mocks of the Windows calls hand out
_nt_h(n) = Ptr{Cvoid}(UInt(n))
const _NT_LIST = Ptr{Cvoid}(UInt(0x31))
const _NT_ATTRS = Ptr{Cvoid}(UInt(0x32))

@testset "Swinpseudoconsole_attributes and Swinfree_pseudoconsole_attributes (pl-nt.c:540-566)" begin
    # UNVERIFIED on the kernel: gate decides
    mk(; malloc_ok=true, init_ok=true, update_ok=true) = begin
        L = Any[]
        w = (
            attribute_list_size=() -> (push!(L, :size); 64),
            malloc=n -> (push!(L, (:malloc, n)); malloc_ok ? _NT_LIST : C_NULL),
            init_attribute_list=(l, n) -> (push!(L, (:init, l, n)); init_ok),
            update_pseudoconsole=(l, h) -> (push!(L, (:update, l, h)); update_ok),
            free=l -> push!(L, (:free, l)),
            delete_attribute_list=l -> push!(L, (:delete, l))
        )
        (w, L)
    end
    # all three succeed: the list, the size of the first call handed to malloc and init, nothing freed (:540-557)
    w, L = mk()
    @test LK.Swinpseudoconsole_attributes(w, :hpc) === _NT_LIST
    @test L == Any[:size, (:malloc, 64), (:init, _NT_LIST, 64), (:update, _NT_LIST, :hpc)]
    # malloc fails: nothing, init is not called
    w, L = mk(malloc_ok=false)
    @test LK.Swinpseudoconsole_attributes(w, :hpc) == C_NULL
    @test L == Any[:size, (:malloc, 64)]
    # init fails: the list is freed, update is not called
    w, L = mk(init_ok=false)
    @test LK.Swinpseudoconsole_attributes(w, :hpc) == C_NULL
    @test L == Any[:size, (:malloc, 64), (:init, _NT_LIST, 64), (:free, _NT_LIST)]
    # update fails: the list is freed
    w, L = mk(update_ok=false)
    @test LK.Swinpseudoconsole_attributes(w, :hpc) == C_NULL
    @test L[end] == (:free, _NT_LIST) && count(x -> x isa Tuple && x[1] == :free, L) == 1
    # the free: no list is no call; a list is deleted, then freed (:560-566)
    w, L = mk()
    @test LK.Swinfree_pseudoconsole_attributes(w, C_NULL) === nothing
    @test L == Any[]
    @test LK.Swinfree_pseudoconsole_attributes(w, _NT_LIST) === nothing
    @test L == Any[(:delete, _NT_LIST), (:free, _NT_LIST)]
end

@testset "inheritable_stream_handle (pl-nt.c:569-580)" begin
    # UNVERIFIED on the kernel: gate decides
    mk(; handle, set_ok=true) = begin
        L = Any[]
        w = (
            swinhandle=s -> (push!(L, (:handle, s)); handle),
            set_handle_inherit=h -> (push!(L, (:set, h)); set_ok)
        )
        (w, L)
    end
    # no stream: nothing, no handle asked
    w, L = mk(handle=_nt_h(5))
    @test LK.inheritable_stream_handle(w, nothing) == C_NULL && L == Any[]
    # no handle behind the stream
    w, L = mk(handle=C_NULL)
    @test LK.inheritable_stream_handle(w, :s) == C_NULL
    @test L == Any[(:handle, :s)]
    # INVALID_HANDLE_VALUE (-1): nothing, the flag is not set
    w, L = mk(handle=Ptr{Cvoid}(typemax(UInt)))
    @test LK.inheritable_stream_handle(w, :s) == C_NULL
    @test !any(x -> x[1] == :set, L)
    # SetHandleInformation fails: nothing
    w, L = mk(handle=_nt_h(5), set_ok=false)
    @test LK.inheritable_stream_handle(w, :s) == C_NULL
    @test L == Any[(:handle, :s), (:set, _nt_h(5))]
    # all well: the handle
    w, L = mk(handle=_nt_h(5))
    @test LK.inheritable_stream_handle(w, :s) == _nt_h(5)
end

# the entry points `GetProcAddress` answers
const _NT_ADD = Ptr{Cvoid}(UInt(0x41))
const _NT_REMOVE = Ptr{Cvoid}(UInt(0x42))
const _NT_PROC = Ptr{Cvoid}(UInt(0x43))

# a CreateProcessW stand-in's record: the command, the inherit flag, the creation flags and the members of the startup info
_nt_snap(wcmd, inherit, flags, st) = (
    wcmd=copy(wcmd), inherit=inherit, flags=flags, cb=st.cb, dwFlags=st.dwFlags,
    show=st.wShowWindow, hin=st.hStdInput, hout=st.hStdOutput, herr=st.hStdError,
    attrs=st.lpAttributeList
)

@testset "win_exec (pl-nt.c:451-491)" begin
    # UNVERIFIED on the kernel: gate decides
    mk(; ok=true, failed=false) = begin
        L = Any[]
        w = (
            sizeof_startupinfo=68,                                     # a stand-in for sizeof(STARTUPINFOW)
            create_process=(wcmd, inherit, flags, st) -> begin
                push!(L, (:create, _nt_snap(wcmd, inherit, flags, st)))
                ok ? (:hProcess, :hThread) : nothing
            end,
            close_handle=h -> push!(L, (:close, h)),
            win_error=() -> "the last error",
            shell_failed=(cmd, msg) -> (push!(L, (:failed, cmd, msg)); failed)
        )
        (w, L)
    end
    cmd = UInt16[0x6c, 0x73]                                             # "ls"
    w, L = mk()
    @test LK.win_exec(w, cmd, 5) === true
    @test L[1][1] == :create
    s = L[1][2]
    # the command with a 0 appended, no inheritance, no creation flag, the size and the show command of the startup info
    @test s.wcmd == UInt16[0x6c, 0x73, 0] && s.inherit === false && s.flags == 0
    @test s.cb == 68 && s.show == 5 && s.dwFlags == 0
    @test length(cmd) == 2                                               # the caller's vector is not extended
    # the process handle is closed, then the thread handle
    @test L[2:end] == Any[(:close, :hProcess), (:close, :hThread)]
    # CreateProcessW fails: the shell-failed error with the command WITHOUT the NUL and WinError()'s text; no handle closed
    for rv in (false, true)
        w, L = mk(ok=false, failed=rv)
        @test LK.win_exec(w, cmd, 5) === rv
        @test L[2] == (:failed, cmd, "the last error") && length(L) == 2
    end
end

# the stand-ins of System_nt (a `NamedTuple` of closures) and its log
function _nt_sys(;
    hpc=nothing, attrs_ok=true, console=false,
    handles=Dict(:in => _nt_h(11), :out => _nt_h(12), :err => _nt_h(13)),
    create_ok=true, msg=[0], exit_code=3
)
    L = Any[]
    mw = _nt_seq(msg)
    w = (
        user_input=:in, user_output=:out, user_error=:err,
        swinpseudoconsole=s -> (push!(L, (:pty, s)); hpc),
        swinrelease_pseudoconsole=s -> push!(L, (:release, s)),
        have_console=() -> (push!(L, :have_console); console),
        flush=s -> push!(L, (:flush, s)),
        swinhandle=s -> (push!(L, (:handle, s)); get(handles, s, C_NULL)),
        set_handle_inherit=h -> (push!(L, (:inherit, h)); true),
        attribute_list_size=() -> 64,
        malloc=n -> attrs_ok ? _NT_ATTRS : C_NULL,
        free=l -> push!(L, (:free, l)),
        init_attribute_list=(l, n) -> true,
        update_pseudoconsole=(l, h) -> true,
        delete_attribute_list=l -> push!(L, (:delete, l)),
        sizeof_startupinfo=68, sizeof_startupinfoex=112,
        create_process=(wcmd, inherit, flags, st) -> begin
            push!(L, (:create, _nt_snap(wcmd, inherit, flags, st)))
            create_ok ? (:hProcess, :hThread) : nothing
        end,
        close_handle=h -> push!(L, (:close, h)),
        set_console_ctrl_handler=add -> push!(L, (:ctrl, add)),
        msg_wait=h -> (push!(L, (:wait, h)); mw(h)),
        pump_messages=() -> push!(L, :pump),
        get_exit_code=h -> (push!(L, (:code, h)); exit_code),
        win_error=() -> "the last error",
        shell_failed=(cmd, m) -> (push!(L, (:failed, cmd, m)); false)
    )
    return w, L
end
_nt_create(L) = L[findfirst(x -> x isa Tuple && x[1] == :create, L)][2]

@testset "System_nt (pl-nt.c:582-710)" begin
    # UNVERIFIED on the kernel: gate decides
    # CREATE_NO_WINDOW 0x08000000, STARTF_USESTDHANDLES 0x100, EXTENDED_STARTUPINFO_PRESENT 0x80000 (UNVERIFIED: winbase.h)
    # row 1: no pseudo console, no console: the three handles, a hidden window; create, close thread, wait, exit code, close process
    w, L = _nt_sys()
    @test LK.System_nt(w, "ls") == 3
    s = _nt_create(L)
    @test s.wcmd == UInt16[0x6c, 0x73, 0] && s.inherit === true && s.flags == 0x08000000
    @test s.dwFlags == 0x100 &&
        (s.hin, s.hout, s.herr) == (_nt_h(11), _nt_h(12), _nt_h(13)) && s.cb == 68
    @test [x for x in L if !(x isa Tuple && x[1] in (:pty, :handle, :inherit, :create))] ==
        Any[
        :have_console,
        (:close, :hThread),
        (:wait, :hProcess),
        (:code, :hProcess),
        (:close, :hProcess)
    ]
    @test L[findfirst(x -> x isa Tuple && x[1] == :create, L) + 1] == (:close, :hThread)
    # row 2: a console to share: creation flags 0, ^C handler on after the thread handle is closed, off after the exit code
    w, L = _nt_sys(console=true)
    @test LK.System_nt(w, "ls") == 3
    @test _nt_create(L).flags == 0
    after = L[findfirst(x -> x isa Tuple && x[1] == :create, L):end]
    @test after == Any[
        after[1],
        (:close, :hThread),
        (:ctrl, true),
        (:wait, :hProcess),
        (:code, :hProcess),
        (:ctrl, false),
        (:close, :hProcess)
    ]
    # row 3: a message in the queue is pumped and the wait goes on
    w, L = _nt_sys(msg=[1, 1, 0])
    @test LK.System_nt(w, "ls") == 3
    @test count(==(:pump), L) == 2 && count(x -> x isa Tuple && x[1] == :wait, L) == 3
    # row 4: WAIT_FAILED (-1) leaves the loop; no exit code answers -1
    w, L = _nt_sys(msg=[-1], exit_code=nothing)
    @test LK.System_nt(w, "ls") == -1
    @test count(==(:pump), L) == 0
    # row 5: a handle that is missing: no inheritance, no flag, and the later streams are not asked
    w, L = _nt_sys(handles=Dict(:in => _nt_h(11), :err => _nt_h(13)))                 # no output handle
    @test LK.System_nt(w, "ls") == 3
    s = _nt_create(L)
    @test s.inherit === false && s.dwFlags == 0
    @test [x for x in L if x isa Tuple && x[1] == :handle] ==
        Any[(:handle, :in), (:handle, :out)]
    w, L = _nt_sys(handles=Dict(:out => _nt_h(12), :err => _nt_h(13)))                # no input handle: neither of the others is asked
    LK.System_nt(w, "ls")
    @test [x for x in L if x isa Tuple && x[1] == :handle] == Any[(:handle, :in)]
    @test _nt_create(L).inherit === false
    w, L = _nt_sys(
        handles=Dict(
            :in => _nt_h(11), :out => _nt_h(12), :err => Ptr{Cvoid}(typemax(UInt))
        )
    )     # an invalid error handle
    LK.System_nt(w, "ls")
    @test _nt_create(L).inherit === false && _nt_create(L).dwFlags == 0
    @test [x for x in L if x isa Tuple && x[1] == :inherit] ==
        Any[(:inherit, _nt_h(11)), (:inherit, _nt_h(12))]
    # row 6: CreateProcessW fails: -1, the shell-failed error once with the command text and WinError(); no close, wait or ctrl
    w, L = _nt_sys(create_ok=false, console=true)
    @test LK.System_nt(w, "ls -l") == -1
    @test count(x -> x isa Tuple && x[1] == :failed, L) == 1 &&
        (:failed, "ls -l", "the last error") in L
    @test !any(x -> x isa Tuple && x[1] in (:close, :wait, :ctrl), L)
    # row 7: a pseudo console: the attribute list in the startup info, the extended size and flag, inheritance; the streams are
    # flushed (output, then error) before the process is made; the handles and the console are not asked
    w, L = _nt_sys(hpc=:hpc)
    @test LK.System_nt(w, "ls") == 3
    s = _nt_create(L)
    @test s.attrs == _NT_ATTRS && s.cb == 112 && s.flags == 0x80000 && s.inherit === true &&
        s.dwFlags == 0
    ic = findfirst(x -> x isa Tuple && x[1] == :create, L)
    @test findfirst(==((:flush, :out)), L) < findfirst(==((:flush, :err)), L) < ic
    @test !any(x -> x == :have_console || (x isa Tuple && x[1] in (:handle, :ctrl)), L)
    # after the wait: the list is deleted and freed, then the pseudo console of the input is released
    @test L[(end - 2):end] == Any[(:delete, _NT_ATTRS), (:free, _NT_ATTRS), (:release, :in)]
    # row 8: the attribute list cannot be made: the pseudo console is released once, before the process is made, and the handle
    # branch follows, with the console asked for (both answers)
    for con in (true, false)
        w, L = _nt_sys(hpc=:hpc, attrs_ok=false, console=con)
        @test LK.System_nt(w, "ls") == 3
        @test count(==((:release, :in)), L) == 1
        @test findfirst(==((:release, :in)), L) <
            findfirst(x -> x isa Tuple && x[1] == :create, L)
        s = _nt_create(L)
        @test s.inherit === true && s.dwFlags == 0x100 &&
            s.flags == (con ? 0 : 0x08000000) && s.cb == 68
        @test !any(x -> x isa Tuple && x[1] in (:delete, :free), L)
    end
    # row 9: a pseudo console and CreateProcessW fails: -1, and the list is still deleted, freed and the console released
    w, L = _nt_sys(hpc=:hpc, create_ok=false)
    @test LK.System_nt(w, "ls") == -1
    @test L[(end - 2):end] == Any[(:delete, _NT_ATTRS), (:free, _NT_ATTRS), (:release, :in)]
end

@testset "_utf16_code_points (the UTF-16 reader of PLAT4)" begin
    # UNVERIFIED on the kernel: gate decides
    cp = LK._utf16_code_points
    @test cp(UInt16[0x61, 0, 0x62], -1) == UInt32[0x61]                  # n == -1 stops at the NUL
    @test cp(UInt16[0x61, 0x62], -1) == UInt32[0x61, 0x62]               # and without a NUL takes all
    @test cp(UInt16[0x61], 5) == UInt32[0x61]                            # n is clamped to the length
    @test cp(UInt16[0x61, 0x62, 0x63], 2) == UInt32[0x61, 0x62]
    @test cp(UInt16[0xd83d, 0xde00], 2) == UInt32[0x1f600]               # a pair is one code point
    @test cp(UInt16[0xd83d, 0xde00], 1) == UInt32[0xd83d]                # a lead at the boundary stays alone
    @test cp(UInt16[0xd83d], 1) == UInt32[0xd83d]                        # a lone lead
    @test cp(UInt16[0xd83d, 0x41], 2) == UInt32[0xd83d, 0x41]            # a lead and a non-trail
    @test cp(UInt16[0xde00], 1) == UInt32[0xde00]                        # a lone trail
    @test cp(UInt16[0xd7ff], 1) == UInt32[0xd7ff]                        # just below the lead range
    @test cp(UInt16[0xdc00, 0xdc00], 2) == UInt32[0xdc00, 0xdc00]        # 0xdc00 is not a lead
    @test cp(UInt16[0xd800, 0xdc00], 2) == UInt32[0x10000]               # the first pair
    @test cp(UInt16[0xdbff, 0xdfff], 2) == UInt32[0x10ffff]              # the last pair
    @test cp(UInt16[0xdbff, 0xe000], 2) == UInt32[0xdbff, 0xe000]        # 0xe000 is not a trail
    @test cp(UInt16[0xd800, 0xdbff], 2) == UInt32[0xd800, 0xdbff]        # a lead is not a trail
    @test cp(UInt16[0x41, 0xd83d, 0xde00, 0x42], -1) == UInt32[0x41, 0x1f600, 0x42]
    @test cp(UInt16[], -1) == UInt32[]
end

@testset "PL_shell_failed_error and _shell_failed_text (pl-error.c:714-721)" begin
    # UNVERIFIED on the kernel: gate decides
    db = _RDB()
    ld = db.ld
    # `error(shell(execute, Cmd), context(_, Msg))`, and the function answers false
    @test LK.PL_shell_failed_error(ld, "boom", _nt_atom(ld, "ls -l")) === false
    b = _nt_ball(ld)
    @test b !== nothing && _nt_formal(b) == "shell(execute,'ls -l')" && _nt_msg(b) == "boom"
    # no message: the ball carries no context message
    @test LK.PL_shell_failed_error(ld, "", _nt_atom(ld, "ls")) === false
    b = _nt_ball(ld)
    @test b !== nothing && _nt_formal(b) == "shell(execute,ls)" && _nt_msg(b) === nothing
    # a second raise over a pending ball is refused: the first ball stays
    LK.PL_shell_failed_error(ld, "one", _nt_atom(ld, "a"))
    @test LK.PL_shell_failed_error(ld, "two", _nt_atom(ld, "b")) === false
    b = _nt_ball(ld)
    @test _nt_formal(b) == "shell(execute,a)" && _nt_msg(b) == "one"
    # _shell_failed_text: the atom of the command text
    @test LK._shell_failed_text(ld, "ls -l", "boom") === false
    b = _nt_ball(ld)
    @test _nt_formal(b) == "shell(execute,'ls -l')" && _nt_msg(b) == "boom"
end

# ═════════════════════════════════════════════════════════════════════════════════════════════════
# piece 3: the show, shell and message names, the search flags, the prefix and path names, the DLL directory names
_nt_w(s::String) = LK.utf8towcs_buffer(s)                              # UTF-16 units and the NUL

# the stand-ins of win_exec for pl_win_exec (`shell_failed` is made inside)
function _nt_exec_w(; ok=true)
    L = Any[]
    w = (
        sizeof_startupinfo=68,
        create_process=(wcmd, inherit, flags, st) -> begin
            push!(L, (:create, _nt_snap(wcmd, inherit, flags, st)))
            ok ? (:hProcess, :hThread) : nothing
        end,
        close_handle=h -> push!(L, (:close, h)),
        win_error=() -> "the last error"
    )
    return w, L
end

@testset "pl_win_exec (pl-nt.c:713-724)" begin
    # UNVERIFIED on the kernel: gate decides
    db = _RDB()
    ld = db.ld
    w, L = _nt_exec_w()
    # an atom command and 'show': started with the text as UTF-16 and one NUL, the show command 5 (SW_SHOW, UNVERIFIED)
    @test LK.pl_win_exec(ld, w, _nt_atom(ld, "notepad"), _nt_atom(ld, "show")) === true
    @test L[1][2].wcmd == _nt_w("notepad") && L[1][2].show == 5
    @test _nt_ball(ld) === nothing
    # a command beyond the Basic Multilingual Plane and above Latin-1: UTF-16 units
    w, L = _nt_exec_w()
    LK.pl_win_exec(ld, w, _nt_atom(ld, "\u00e9\u20ac"), _nt_atom(ld, "hide"))
    @test L[1][2].wcmd == UInt16[0xe9, 0x20ac, 0] && L[1][2].show == 0
    w, L = _nt_exec_w()
    LK.pl_win_exec(ld, w, _nt_atom(ld, "\U1f600"), _nt_atom(ld, "hide"))
    @test L[1][2].wcmd == UInt16[0xd83d, 0xde00, 0]
    # an unknown show name: false, domain_error(win_show, bogus), no process made
    w, L = _nt_exec_w()
    @test LK.pl_win_exec(ld, w, _nt_atom(ld, "notepad"), _nt_atom(ld, "bogus")) === false
    b = _nt_ball(ld)
    @test b !== nothing && _nt_formal(b) == "domain_error(win_show,bogus)" && isempty(L)
    # an unbound command is checked first: its own error, not the show error
    @test LK.pl_win_exec(ld, w, LK.PL_new_term_ref(ld), _nt_atom(ld, "bogus")) === false
    b = _nt_ball(ld)
    @test b !== nothing && !occursin("win_show", _nt_formal(b)) && isempty(L)
    # CreateProcessW fails: false, shell(execute, notepad) with WinError()'s text
    w, L = _nt_exec_w(ok=false)
    @test LK.pl_win_exec(ld, w, _nt_atom(ld, "notepad"), _nt_atom(ld, "show")) === false
    b = _nt_ball(ld)
    @test b !== nothing && _nt_formal(b) == "shell(execute,notepad)" &&
        _nt_msg(b) == "the last error"
end

@testset "win_shell (pl-nt.c:751-776, the rows 731-748)" begin
    # UNVERIFIED on the kernel: gate decides (the numbers of ShellExecute's answers are of shellapi.h)
    db = _RDB()
    ld = db.ld
    mk(answer) = begin
        L = Any[]
        w = (shell_execute=(o, f, h) -> (push!(L, (o, f, h)); answer),)
        (w, L)
    end
    # win_shell/2 (how == 0): SW_SHOWNORMAL = 1; operation and file as UTF-16 and a NUL; 33 and above: success, no error
    w, L = mk(33)
    @test LK.win_shell(ld, w, _nt_atom(ld, "open"), _nt_atom(ld, "doc"), 0) === true
    @test L == Any[(_nt_w("open"), _nt_w("doc"), 1)] && _nt_ball(ld) === nothing
    # a show name: 'hide' is 0
    w, L = mk(42)
    LK.win_shell(ld, w, _nt_atom(ld, "open"), _nt_atom(ld, "doc"), _nt_atom(ld, "hide"))
    @test L[1][3] == 0
    # 32 (SE_ERR_DLLNOTFOUND): false and shell(execute, doc) with the row's message
    rows = (
        (0, "Out of memory or resources"), (2, "File not found"), (3, "path not found"),
        (11, "Invalid .EXE"),
        (5, "Access denied"), (27, "Incomplete association"), (30, "DDE server busy"),
        (29, "DDE transaction failed"),
        (28, "DDE request timed out"), (32, "DLL not found"), (31, "No association"),
        (8, "Not enough memory"),
        (26, "Sharing violation")
    )
    for (n, text) in rows
        w, L = mk(n)
        @test LK.win_shell(ld, w, _nt_atom(ld, "open"), _nt_atom(ld, "doc"), 0) === false
        b = _nt_ball(ld)
        @test b !== nothing && _nt_formal(b) == "shell(execute,doc)" && _nt_msg(b) == text
    end
    # an answer with no row (1): the error with NO message and the function STILL answers true (the C returns succeed after
    # the second PL_error)
    w, L = mk(1)
    @test LK.win_shell(ld, w, _nt_atom(ld, "open"), _nt_atom(ld, "doc"), 0) === true
    b = _nt_ball(ld)
    @test b !== nothing && _nt_formal(b) == "shell(execute,doc)" && _nt_msg(b) === nothing
    # the first row of a number wins: 2 is "File not found", not the later "File not found (FNF)" row
    w, L = mk(2)
    LK.win_shell(ld, w, _nt_atom(ld, "open"), _nt_atom(ld, "doc"), 0)
    @test _nt_msg(_nt_ball(ld)) == "File not found"
    # unbound operation, unbound file, an unknown show name: false, ShellExecute is not called
    w = (shell_execute=_nt_never("shell_execute"),)
    @test LK.win_shell(ld, w, LK.PL_new_term_ref(ld), _nt_atom(ld, "doc"), 0) === false
    @test _nt_ball(ld) !== nothing
    @test LK.win_shell(ld, w, _nt_atom(ld, "open"), LK.PL_new_term_ref(ld), 0) === false
    @test _nt_ball(ld) !== nothing
    @test LK.win_shell(
        ld, w, _nt_atom(ld, "open"), _nt_atom(ld, "doc"), _nt_atom(ld, "bogus")
    ) === false
    @test _nt_formal(_nt_ball(ld)) == "domain_error(win_show,bogus)"
end

@testset "pl_win_module_file (pl-nt.c:791-803)" begin
    # UNVERIFIED on the kernel: gate decides
    db = _RDB()
    ld = db.ld
    mk(; ppath=true) = (
        get_module_handle=n -> 1,
        get_module_file_name=h ->
            _nt_w(raw"C:\Program Files\swipl\bin\swipl.exe")[1:(end - 1)],
        long_file_name=p -> String(transcode(String, p)),
        prolog_path=p -> ppath ? replace(p, '\\' => '/') : nothing
    )
    f = LK.PL_new_term_ref(ld)
    @test LK.pl_win_module_file(ld, mk(), _nt_atom(ld, "swipl.exe"), f) === true
    @test _nt_atom_text(ld, f) == "C:/Program Files/swipl/bin/swipl.exe"
    # no Prolog path: false, the file term stays unbound
    f = LK.PL_new_term_ref(ld)
    @test LK.pl_win_module_file(ld, mk(ppath=false), _nt_atom(ld, "swipl.exe"), f) === false
    @test kind(lk_answer(ld, f)) === VAR
    # the file term bound to another atom: false
    @test LK.pl_win_module_file(
        ld, mk(), _nt_atom(ld, "swipl.exe"), _nt_atom(ld, "other")
    ) === false
    @test _nt_ball(ld) === nothing
    # an unbound module: false and an exception
    @test LK.pl_win_module_file(
        ld, mk(), LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    ) === false
    @test _nt_ball(ld) !== nothing
end

@testset "PL_win_message_proc (pl-nt.c:809-825)" begin
    # UNVERIFIED on the kernel: gate decides
    # PL_MSG_EXCEPTION_RAISED = -1, PL_MSG_IGNORED = 0, PL_MSG_HANDLED = 1 (SWI-Prolog.h:1528-1530)
    n = Ref(0)
    sig(v) = () -> (n[] += 1; v)
    # the signal message to no window, with no wParam and lParam: the signals are handled
    @test LK.PL_win_message_proc(sig(0), 5000, nothing, 5000, 0, 0) == 1
    @test LK.PL_win_message_proc(sig(-1), 5000, nothing, 5000, 0, 0) == -1
    @test n[] == 2
    # each deviation is ignored and the signals are not handled
    n[] = 0
    @test LK.PL_win_message_proc(sig(0), 5000, 1, 5000, 0, 0) == 0
    @test LK.PL_win_message_proc(sig(0), 5000, nothing, 5001, 0, 0) == 0
    @test LK.PL_win_message_proc(sig(0), 5000, nothing, 5000, 1, 0) == 0
    @test LK.PL_win_message_proc(sig(0), 5000, nothing, 5000, 0, 1) == 0
    @test n[] == 0
end

@testset "load_library_search_flags (pl-nt.c:856-878)" begin
    # UNVERIFIED on the kernel: gate decides
    # LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR 0x100 | LOAD_LIBRARY_SEARCH_DEFAULT_DIRS 0x1000 (pl-nt.c:844, 847)
    mk(found) = begin
        L = String[]
        (n -> (push!(L, n); n in found ? _NT_PROC : C_NULL), L)
    end
    st = LK.DlState()
    gp, L = mk(["AddDllDirectory", "RemoveDllDirectory"])
    @test LK.load_library_search_flags(st, gp) == 0x1100
    @test L == ["AddDllDirectory", "RemoveDllDirectory"]
    # decided once: no further lookup
    @test LK.load_library_search_flags(st, gp) == 0x1100
    @test length(L) == 2
    # AddDllDirectory without RemoveDllDirectory: 0, and the decision stands
    st = LK.DlState()
    gp, L = mk(["AddDllDirectory"])
    @test LK.load_library_search_flags(st, gp) == 0
    @test L == ["AddDllDirectory", "RemoveDllDirectory"]
    @test LK.load_library_search_flags(st, gp) == 0
    @test length(L) == 2
    # no AddDllDirectory: 0, RemoveDllDirectory is not looked up (the && of the C)
    st = LK.DlState()
    gp, L = mk(["RemoveDllDirectory"])
    @test LK.load_library_search_flags(st, gp) == 0
    @test L == ["AddDllDirectory"]
end

@testset "strip_win_prefix and _wcsncmp_eq (pl-nt.c:886-896)" begin
    # UNVERIFIED on the kernel: gate decides
    # the index returned is the 1-based position of upstream's pointer: buf, buf + 4, buf + 6 are 1, 5, 7
    b = _nt_w(raw"\\?\UNC\host\share")
    @test LK.strip_win_prefix(b) == 7
    @test b[7:end] == _nt_w(raw"\\host\share")                           # the `C` of UNC was overwritten by a backslash
    b = _nt_w(raw"\\?\C:\dir")
    @test LK.strip_win_prefix(b) == 5 && b[5:end] == _nt_w(raw"C:\dir")
    b = _nt_w(raw"C:\dir")
    @test LK.strip_win_prefix(b) == 1
    @test LK.strip_win_prefix(_nt_w(raw"\\?\UNC")) == 5                  # too short for the UNC prefix
    @test LK.strip_win_prefix(_nt_w(raw"\\?\UNCx")) == 5                 # not followed by a backslash
    @test LK.strip_win_prefix(_nt_w(raw"\\server")) == 1
    @test LK.strip_win_prefix(_nt_w("\\\\?\\")) == 5
    # the prefix test: the whole literal is compared
    @test LK._wcsncmp_eq(_nt_w("\\\\?\\"), "\\\\?\\") === true
    @test LK._wcsncmp_eq(UInt16[0x5c, 0x5c, 0x3f], "\\\\?\\") === false  # a buffer shorter than the literal
    @test LK._wcsncmp_eq(_nt_w(raw"\\?x"), "\\\\?\\") === false          # the last character differs
    @test LK._wcsncmp_eq(_nt_w(raw"\\?\abc"), "\\\\?\\") === true        # a longer buffer
end

@testset "is_windows_abs_path (pl-nt.c:952-960)" begin
    # UNVERIFIED on the kernel: gate decides
    abs = LK.is_windows_abs_path
    for p in (raw"C:\x", "c:", "a:", "z:", "A:", "Z:", raw"\\h")
        @test abs(_nt_w(p)) === true
    end
    for p in ("1:", "@:", "[:", "\u00e9:", raw"\x", "/x/y", "C", "")
        @test abs(_nt_w(p)) === false
    end
    @test abs(UInt16[0x43]) === false                                    # no NUL at the end: the read past it is 0
end

# the stand-ins of win_add_dll_directory
function _nt_dll_w(; dirw=d -> LK.utf8towcs_buffer(d), addf=:record, errno=2, answer=4242)
    L = Any[]
    record = p -> (push!(L, (:add, copy(p))); answer)
    af = addf === :record ? record : addf
    w = (
        os_filename_w=d -> (push!(L, (:osw, d)); dirw(d)),
        get_proc_address=n -> (
            push!(L, (:proc, n));
            if n == "AddDllDirectory"
                _NT_ADD
            elseif n == "RemoveDllDirectory"
                _NT_REMOVE
            else
                C_NULL
            end
        ),
        add_dll_directory=(f, p) -> (@assert(f == _NT_ADD); af(p)),
        get_last_error=() -> errno,
        win_error_no=id -> (push!(L, (:errno_text, id)); "text$id")
    )
    return w, L
end

@testset "win_add_dll_directory (pl-nt.c:899-932)" begin
    # UNVERIFIED on the kernel: gate decides (ERROR_FILE_NOT_FOUND 2, ERROR_INVALID_PARAMETER 87: winerror.h)
    db = _RDB()
    ld = db.ld
    # the cookie 4242 unified with A2; AddDllDirectory gets the wide path WITH its NUL
    w, L = _nt_dll_w()
    A2 = LK.PL_new_term_ref(ld)
    @test LK.win_add_dll_directory(ld, LK.DlState(), w, _nt_atom(ld, "c:/dll"), A2) === true
    @test lk_value(lk_answer(ld, A2)) == 4242
    @test (:add, _nt_w("c:/dll")) in L
    # a `\\?\` prefix is stripped before the call (from index 5), the UNC form from index 7
    w, L = _nt_dll_w()
    LK.win_add_dll_directory(
        ld, LK.DlState(), w, _nt_atom(ld, raw"\\?\C:\dll"), LK.PL_new_term_ref(ld)
    )
    @test (:add, _nt_w(raw"C:\dll")) in L
    w, L = _nt_dll_w()
    LK.win_add_dll_directory(
        ld, LK.DlState(), w, _nt_atom(ld, raw"\\?\UNC\h\s"), LK.PL_new_term_ref(ld)
    )
    @test (:add, _nt_w(raw"\\h\s")) in L
    # a path that cannot be converted: false, representation_error(file_name), the entry points are not asked
    w, L = _nt_dll_w(dirw=d -> nothing)
    @test LK.win_add_dll_directory(
        ld, LK.DlState(), w, _nt_atom(ld, "c:/dll"), LK.PL_new_term_ref(ld)
    ) === false
    b = _nt_ball(ld)
    @test b !== nothing && _nt_formal(b) == "representation_error(file_name)"
    @test !any(x -> x[1] == :proc, L)
    # AddDllDirectory is not in kernel32 (the flags are 0): false, no exception
    w = (
        os_filename_w=d -> _nt_w(d), get_proc_address=n -> C_NULL,
        get_last_error=_nt_never("get_last_error"),
        win_error_no=_nt_never("win_error_no")
    )
    @test LK.win_add_dll_directory(
        ld, LK.DlState(), w, _nt_atom(ld, "c:/dll"), LK.PL_new_term_ref(ld)
    ) === false
    @test _nt_ball(ld) === nothing
    # AddDllDirectory fails: the two usual Windows errors have their own errors
    w, L = _nt_dll_w(addf=p -> nothing, errno=2)
    @test LK.win_add_dll_directory(
        ld, LK.DlState(), w, _nt_atom(ld, "c:/dll"), LK.PL_new_term_ref(ld)
    ) === false
    @test _nt_formal(_nt_ball(ld)) == "existence_error(directory,'c:/dll')"
    w, L = _nt_dll_w(addf=p -> nothing, errno=87)
    LK.win_add_dll_directory(
        ld, LK.DlState(), w, _nt_atom(ld, "c:/dll"), LK.PL_new_term_ref(ld)
    )
    @test _nt_formal(_nt_ball(ld)) == "domain_error(absolute_file_name,'c:/dll')"
    # any other number: a system error with WinErrorNo's text, which was asked for that number
    w, L = _nt_dll_w(addf=p -> nothing, errno=5)
    @test LK.win_add_dll_directory(
        ld, LK.DlState(), w, _nt_atom(ld, "c:/dll"), LK.PL_new_term_ref(ld)
    ) === false
    b = _nt_ball(ld)
    @test b !== nothing && _nt_formal(b) == "system_error" && _nt_msg(b) == "text5"
    @test (:errno_text, 5) in L
    # an unbound directory: false
    w, L = _nt_dll_w()
    @test LK.win_add_dll_directory(
        ld, LK.DlState(), w, LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    ) === false
    _nt_ball(ld)
    # A2 bound to another integer: false (the unification fails), no exception
    w, L = _nt_dll_w()
    A2 = LK.PL_new_term_ref(ld)
    LK.PL_put_integer(ld, A2, 7)
    @test LK.win_add_dll_directory(ld, LK.DlState(), w, _nt_atom(ld, "c:/dll"), A2) ===
        false
    @test _nt_ball(ld) === nothing
end

@testset "win_remove_dll_directory (pl-nt.c:935-949)" begin
    # UNVERIFIED on the kernel: gate decides
    db = _RDB()
    ld = db.ld
    mkst(p) = (st=LK.DlState(); st.f_RemoveDllDirectory=p; st)
    # `RemoveDllDirectory` through the entry point the state holds; the stand-in answers `ok`
    rm(ok) = (
        win_error=() -> "the last error",
        remove_dll_directory=(f, c) -> (@assert(f == _NT_REMOVE); push!(seen, c); ok)
    )
    # a pointer integer, as `win_add_dll_directory` answers it: since 11.1.0 a plain integer is no pointer (pl-fli.c PL_get_pointer)
    cookie() = (t=LK.PL_new_term_ref(ld); LK.PL_put_pointer(ld, t, 4242); t)
    seen = Any[]
    @test LK.win_remove_dll_directory(ld, mkst(_NT_REMOVE), rm(true), cookie()) === true
    @test seen == Any[4242]
    # RemoveDllDirectory fails: false and a system error with WinError()'s text
    @test LK.win_remove_dll_directory(ld, mkst(_NT_REMOVE), rm(false), cookie()) === false
    b = _nt_ball(ld)
    @test b !== nothing && _nt_formal(b) == "system_error" && _nt_msg(b) == "the last error"
    # no entry point: false, no exception
    @test LK.win_remove_dll_directory(ld, mkst(C_NULL), rm(true), cookie()) === false
    @test _nt_ball(ld) === nothing
    # a cookie that is no pointer, a plain integer too: false and the type error of the conversion (pl-error.c PL_get_pointer_ex)
    int = LK.PL_new_term_ref(ld)
    LK.PL_put_integer(ld, int, 4242)
    for (t, text) in ((_nt_atom(ld, "x"), "x"), (int, "4242"))
        @test LK.win_remove_dll_directory(ld, mkst(_NT_REMOVE), rm(true), t) === false
        b = _nt_ball(ld)
        @test b !== nothing && _nt_formal(b) == "type_error(address,$text)"
    end
    @test seen == Any[4242, 4242]                               # the two cookies above only
end

# ═════════════════════════════════════════════════════════════════════════════════════════════════
# piece 4: the dlopen emulation, win_process_modules, c99_snprintf
# a list term of atoms (`open`: with an unbound tail, `[a|_]`), and the items of a list answer (nothing: not a proper list)
function _nt_list(ld, xs::String...; open::Bool=false)
    l = LK.PL_new_term_ref(ld)
    open || LK.PL_unify_nil(ld, l)
    for x in reverse(xs)
        n = LK.PL_new_term_ref(ld)
        LK.PL_cons_list(ld, n, _nt_atom(ld, x), l)
        l = n
    end
    return l
end
function _nt_items(ld, t)
    a = lk_answer(ld, t)
    out = Any[]
    while kind(a) === EXPR && nchildren(a) == 3
        h = child(a, 2)
        push!(out, kind(h) === SYM ? String(lk_name(h)) : lk_value(h))
        a = child(a, 3)
    end
    return _rcanonical(a) == "[]" ? out : nothing
end

# the stand-ins of PL_dlopen
function _nt_dlopen_w(;
    osw=d -> LK.utf8towcs_buffer(replace(d, '/' => '\\')), loaded=:handle, flags_ok=true
)
    L = Any[]
    w = (
        os_filename_w=d -> (push!(L, (:osw, d)); osw(d)),
        get_proc_address=n -> (push!(L, (:proc, n)); flags_ok ? _NT_PROC : C_NULL),
        load_library_ex=(p, f) ->
            (push!(L, (:load, copy(p), f)); loaded === :handle ? :hLib : nothing),
        win_error=() -> "the last error"
    )
    return w, L
end
_nt_loads(L) = [x for x in L if x[1] == :load]

@testset "PL_dlopen, PL_dlerror, PL_dlsym, PL_dlclose (pl-nt.c:962-1035)" begin
    # UNVERIFIED on the kernel: gate decides
    # LoadLibraryExW's flags are 0x1100 (LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_DEFAULT_DIRS, pl-nt.c:844, 847)
    st = LK.DlState()
    @test LK.PL_dlerror(st) == ""                                        # a fresh state
    # an absolute path: converted, loaded with the search flags; the handle comes back and the message is "No Error"
    w, L = _nt_dlopen_w()
    @test LK.PL_dlopen(st, w, "C:/lib/x.dll", 0) === :hLib
    @test _nt_loads(L) == Any[(:load, _nt_w(raw"C:\lib\x.dll"), 0x1100)]
    @test LK.PL_dlerror(st) == "No Error"
    # the `\\?\` prefix of the converted copy is stripped; the UNC form becomes `\\host\...`
    w, L = _nt_dlopen_w(osw=d -> _nt_w(raw"\\?\C:\x"))
    LK.PL_dlopen(LK.DlState(), w, "C:/x", 0)
    @test _nt_loads(L) == Any[(:load, _nt_w(raw"C:\x"), 0x1100)]
    w, L = _nt_dlopen_w(osw=d -> _nt_w(raw"\\?\UNC\h\s\x.dll"))
    LK.PL_dlopen(LK.DlState(), w, "//h/s/x.dll", 0)
    @test _nt_loads(L) == Any[(:load, _nt_w(raw"\\h\s\x.dll"), 0x1100)]
    # a relative path with a separator: no search flags, kernel32 is not asked
    w, L = _nt_dlopen_w()
    LK.PL_dlopen(LK.DlState(), w, "lib/x.dll", 0)
    @test _nt_loads(L) == Any[(:load, _nt_w(raw"lib\x.dll"), 0)] &&
        !any(x -> x[1] == :proc, L)
    # a bare name: widened here, os_filename_w is not called, flags 0; a code point above 0xFFFF is a surrogate pair
    w, L = _nt_dlopen_w()
    LK.PL_dlopen(LK.DlState(), w, "libfoo.dll", 0)
    @test _nt_loads(L) == Any[(:load, _nt_w("libfoo.dll"), 0)] && !any(x -> x[1] == :osw, L)
    w, L = _nt_dlopen_w()
    LK.PL_dlopen(LK.DlState(), w, "\U1f600.dll", 0)
    @test _nt_loads(L)[1][2][1:3] == UInt16[0xd83d, 0xde00, 0x2e] &&
        _nt_loads(L)[1][2][end] == 0
    # a path that cannot be converted: "Name too long", nothing loaded
    st = LK.DlState()
    w, L = _nt_dlopen_w(osw=d -> nothing)
    @test LK.PL_dlopen(st, w, "C:/x", 0) === nothing
    @test st.dlmsg == "Name too long" && isempty(_nt_loads(L))
    # a bare name: 32765 characters load, 32766 do not (WIN_PATH_MAX 32768, src/config/wincfg.h:60; the bound `w+2 >= e` of PL_dlopen, `e` one less than the size)
    w, L = _nt_dlopen_w()
    @test LK.PL_dlopen(LK.DlState(), w, "a"^32765, 0) === :hLib
    st = LK.DlState()
    w, L = _nt_dlopen_w()
    @test LK.PL_dlopen(st, w, "a"^32766, 0) === nothing
    @test st.dlmsg == "Name too long" && isempty(_nt_loads(L))
    # LoadLibraryExW fails: nothing, the message is WinError()'s
    st = LK.DlState()
    w, L = _nt_dlopen_w(loaded=:none)
    @test LK.PL_dlopen(st, w, "libfoo.dll", 0) === nothing
    @test LK.PL_dlerror(st) == "the last error"
    # the RTLD flags argument is not read
    w, L = _nt_dlopen_w()
    LK.PL_dlopen(LK.DlState(), w, "C:/x", 99)
    @test _nt_loads(L)[1][3] == 0x1100
    # PL_dlsym: the address and "No Error", or nothing and WinError()'s text; the handle and the symbol are passed
    st = LK.DlState()
    seen = Any[]
    gp = (h, s) -> (push!(seen, (h, s)); s == "f" ? :addr : nothing)
    @test LK.PL_dlsym(st, gp, () -> "the last error", :hLib, "f") === :addr
    @test st.dlmsg == "No Error" && seen == Any[(:hLib, "f")]
    @test LK.PL_dlsym(st, gp, () -> "the last error", :hLib, "g") === nothing
    @test st.dlmsg == "the last error" && LK.PL_dlerror(st) == "the last error"
    # PL_dlclose: FreeLibrary gets the handle; the answer is 0 whatever it answered
    freed = Any[]
    @test LK.PL_dlclose(h -> (push!(freed, h); true), :hLib) == 0
    @test LK.PL_dlclose(h -> false, :hLib) == 0
    @test freed == Any[:hLib]
end

# the stand-ins of win_process_modules: `mods` the handles, `needed` the bytes, `names` (handle -> wide name or nothing)
function _nt_proc_w(; mods=[1, 2, 3], needed=24,
    names=Dict(1 => "Ma", 2 => "Mb", 3 => "Mc"), canonical=true, ppath=true,
    script=nothing)
    L = Any[]
    answers = script === nothing ? nothing : _nt_seq(script)
    w = (
        get_current_process=() -> :hProc,
        enum_process_modules=(p, cb) -> (
            push!(L, (:enum, p, cb));
            script === nothing ? (mods, needed) : answers(p, cb)
        ),
        get_module_file_name_w=h ->
            (nm=get(names, h, nothing); nm === nothing ? nothing : UInt16.(collect(nm))),
        canonical_filename=wn -> canonical ? String(transcode(String, wn)) : nothing,
        prolog_path=p -> ppath ? "P(" * p * ")" : nothing
    )
    return w, L
end

@testset "win_process_modules (pl-nt.c:1040-1095)" begin
    # UNVERIFIED on the kernel: gate decides (HMODULE_SIZE is 8 on a 64-bit Windows; the first buffer is 100 handles: 800 bytes)
    db = _RDB()
    ld = db.ld
    # 3 modules (24 bytes) in a vector of 4: only the first 3 are listed; the first call has cb = 800
    w, L = _nt_proc_w(mods=[1, 2, 3, 4])
    A1 = LK.PL_new_term_ref(ld)
    @test LK.win_process_modules(ld, w, A1) === true
    @test _nt_items(ld, A1) == Any["P(Ma)", "P(Mb)", "P(Mc)"]
    @test L == Any[(:enum, :hProc, 800)]
    # the buffer was too small: the call is repeated with the bytes needed
    w, L = _nt_proc_w(script=[([1, 2, 3], 1600), ([1, 2, 3], 16)])
    A1 = LK.PL_new_term_ref(ld)
    @test LK.win_process_modules(ld, w, A1) === true
    @test [x[3] for x in L] == [800, 1600] && _nt_items(ld, A1) == Any["P(Ma)", "P(Mb)"]
    # the call fails once: repeated with the same size, then answers
    w, L = _nt_proc_w(script=[nothing, ([1], 8)])
    A1 = LK.PL_new_term_ref(ld)
    @test LK.win_process_modules(ld, w, A1) === true
    @test [x[3] for x in L] == [800, 800] && _nt_items(ld, A1) == Any["P(Ma)"]
    # a module with no name is skipped
    w, L = _nt_proc_w(names=Dict(1 => "Ma", 3 => "Mc"))
    A1 = LK.PL_new_term_ref(ld)
    @test LK.win_process_modules(ld, w, A1) === true
    @test _nt_items(ld, A1) == Any["P(Ma)", "P(Mc)"]
    # no module: the empty list
    w, L = _nt_proc_w(mods=Int[], needed=0)
    A1 = LK.PL_new_term_ref(ld)
    @test LK.win_process_modules(ld, w, A1) === true
    @test _nt_items(ld, A1) == Any[]
    # a name that cannot be converted: false and representation_error(max_path_length)
    for (canonical, ppath) in ((false, true), (true, false))
        w, L = _nt_proc_w(canonical=canonical, ppath=ppath)
        @test LK.win_process_modules(ld, w, LK.PL_new_term_ref(ld)) === false
        b = _nt_ball(ld)
        @test b !== nothing && _nt_formal(b) == "representation_error(max_path_length)"
    end
    # A1 bound to an atom: the list unification fails, no exception; a wrong head fails too
    w, L = _nt_proc_w()
    @test LK.win_process_modules(ld, w, _nt_atom(ld, "x")) === false
    @test _nt_ball(ld) === nothing
    @test LK.win_process_modules(ld, w, _nt_list(ld, "wrong"; open=true)) === false
    @test _nt_ball(ld) === nothing
end

@testset "c99_snprintf (pl-nt.c:1125-1140)" begin
    # UNVERIFIED on the kernel: gate decides
    # a stand-in of Microsoft's _vsnprintf: at most `n` characters, a NUL only when fewer than `n` were written, -1 on overflow
    ns = Int[]
    vs = (buf, n, fmt) -> begin
        push!(ns, n)
        len = length(fmt)
        for i in 1:min(len, n)
            buf[i] = UInt8(fmt[i])
        end
        len < n && (buf[len + 1] = 0x00)
        len > n ? -1 : len
    end
    mkbuf() = fill(0xff, 8)
    # 3 characters: the answer 3, the NUL follows; the byte after stays as it was
    b = mkbuf()
    @test LK.c99_snprintf(vs, b, 8, "abc") == 3
    @test b[4] == 0x00 && b[5] == 0xff && b[8] == 0xff && ns == [7]
    # 6 characters: 6 and the NUL at 7
    b = mkbuf()
    @test LK.c99_snprintf(vs, b, 8, "abcdef") == 6
    @test b[7] == 0x00 && b[8] == 0xff
    # 7 characters (count - 1: no NUL written by the C library): the answer is count and the last byte is 0
    b = mkbuf()
    @test LK.c99_snprintf(vs, b, 8, "abcdefg") == 8
    @test b[8] == 0x00 && b[7] == UInt8('g')
    # 10 characters: the library answers -1; the answer is count, the last byte 0
    b = mkbuf()
    @test LK.c99_snprintf(vs, b, 8, "abcdefghij") == 8
    @test b[8] == 0x00
    @test all(==(7), ns)                                                 # vsnprintf is always called with count - 1
end

# ═════════════════════════════════════════════════════════════════════════════════════════════════
# piece 5: folders, the registry, Wine, langid_num, the UI languages
@testset "unify_csidl_path (pl-nt.c:1195-1210)" begin
    # UNVERIFIED on the kernel: gate decides
    db = _RDB()
    ld = db.ld
    L = Any[]
    # the path with backslashes made slashes, up to the first NUL (the garbage after it, with a backslash, is not read)
    buf = vcat(_nt_w(raw"C:\Users\me"), UInt16[0x5c, 0x41])
    w = (
        get_special_folder_path=c -> (push!(L, c); copy(buf)),
        win_error=() -> "the last error"
    )
    t = LK.PL_new_term_ref(ld)
    @test LK.unify_csidl_path(ld, w, t, 26) === true
    @test _nt_atom_text(ld, t) == "C:/Users/me" && L == Any[26]
    # a surrogate pair is one code point
    w = (get_special_folder_path=c -> UInt16[0xd83d, 0xde00, 0], win_error=() -> "x")
    t = LK.PL_new_term_ref(ld)
    @test LK.unify_csidl_path(ld, w, t, 1) === true && _nt_atom_text(ld, t) == "\U1f600"
    # no path: false and a system error with WinError()'s text
    w = (get_special_folder_path=c -> nothing, win_error=() -> "the last error")
    @test LK.unify_csidl_path(ld, w, LK.PL_new_term_ref(ld), 1) === false
    b = _nt_ball(ld)
    @test b !== nothing && _nt_formal(b) == "system_error" && _nt_msg(b) == "the last error"
    # the term bound to another atom: false, no exception
    w = (get_special_folder_path=c -> _nt_w(raw"C:\a"), win_error=() -> "x")
    @test LK.unify_csidl_path(ld, w, _nt_atom(ld, "other"), 1) === false
    @test _nt_ball(ld) === nothing
end

@testset "win_folder (pl-nt.c:1213-1266)" begin
    # UNVERIFIED on the kernel: gate decides (the CSIDL numbers are those of shlobj.h; the table is in the C order)
    folders = (
        ("common_altstartup", 0x1e), ("altstartup", 0x1d), ("appdata", 0x1a),
        ("common_appdata", 0x23), ("local_appdata", 0x1c),
        ("controls", 3), ("cookies", 0x21), ("desktop", 0),
        ("common_desktopdirectory", 0x19), ("desktopdirectory", 0x10),
        ("common_favorites", 0x1f), ("favorites", 6), ("fonts", 0x14), ("history", 0x22),
        ("internet_cache", 0x20),
        ("internet", 1), ("drives", 0x11), ("personal", 5), ("network", 0x12),
        ("nethood", 0x13), ("personal", 5),
        ("printers", 4), ("printhood", 0x1b), ("common_programs", 0x17), ("programs", 2),
        ("recent", 8), ("bitbucket", 0xa),
        ("sendto", 9), ("common_startmenu", 0x16), ("startmenu", 0xb),
        ("common_startup", 0x18), ("startup", 7),
        ("templates", 0x15)
    )
    @test length(folders) == 33
    db = _RDB()
    ld = db.ld
    # the stand-in path of a folder is `C:\f<csidl>`; `failing` are the csidl numbers with no path
    mk(; failing=Int[]) = begin
        L = Any[]
        w = (
            get_special_folder_path=c ->
                (push!(L, c); c in failing ? nothing : _nt_w("C:\\f$c")),
            win_error=() -> "the last error"
        )
        (w, L)
    end
    # a named folder: its csidl and the path with slashes, FTRUE
    for (name, csidl) in folders
        w, L = mk()
        A2 = LK.PL_new_term_ref(ld)
        @test LK.win_folder(ld, w, _nt_atom(ld, name), A2, LK.FRG_FIRST_CALL, 0) == LK.FTRUE
        @test L == Any[csidl] && _nt_atom_text(ld, A2) == "C:/f$csidl"
    end
    # an unknown name: FFALSE, domain_error(win_folder, nosuch), the path function is not called
    w, L = mk()
    @test LK.win_folder(
        ld, w, _nt_atom(ld, "nosuch"), LK.PL_new_term_ref(ld), LK.FRG_FIRST_CALL, 0
    ) == LK.FFALSE
    b = _nt_ball(ld)
    @test b !== nothing && _nt_formal(b) == "domain_error(win_folder,nosuch)" && isempty(L)
    # an integer name: FFALSE and the conversion's exception
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_integer(ld, t, 3)
    @test LK.win_folder(ld, w, t, LK.PL_new_term_ref(ld), LK.FRG_FIRST_CALL, 0) == LK.FFALSE
    @test _nt_ball(ld) !== nothing && isempty(L)
    # the folder has no path: FFALSE and a system error
    w, L = mk(failing=[0x1d])
    @test LK.win_folder(
        ld, w, _nt_atom(ld, "altstartup"), LK.PL_new_term_ref(ld), LK.FRG_FIRST_CALL, 0
    ) == LK.FFALSE
    @test _nt_formal(_nt_ball(ld)) == "system_error"
    # an unbound name enumerates: the first call answers the first folder and retries from index 0
    w, L = mk()
    A1, A2 = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.win_folder(ld, w, A1, A2, LK.FRG_FIRST_CALL, 0) == LK.PL_retry(0)
    @test _nt_atom_text(ld, A1) == "common_altstartup" && _nt_atom_text(ld, A2) == "C:/f30"
    # a redo with state n - 1 answers folder n (0-based) and retries from n; every index of the table
    for n in 1:32
        A1, A2 = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
        @test LK.win_folder(ld, w, A1, A2, LK.FRG_REDO, n - 1) == LK.PL_retry(n)
        @test _nt_atom_text(ld, A1) == folders[n + 1][1] &&
            _nt_atom_text(ld, A2) == "C:/f$(folders[n + 1][2])"
    end
    # after the last folder: FFALSE
    @test LK.win_folder(
        ld, w, LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld), LK.FRG_REDO, 32
    ) == LK.FFALSE
    # a folder without a path is skipped: index 1 answers, and no exception stays pending
    w, L = mk(failing=[0x1e])
    A1, A2 = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.win_folder(ld, w, A1, A2, LK.FRG_FIRST_CALL, 0) == LK.PL_retry(1)
    @test _nt_atom_text(ld, A1) == "altstartup" && _nt_ball(ld) === nothing
    # no folder has a path: FFALSE, the name stays unbound, no exception
    w, L = mk(failing=[f[2] for f in folders])
    A1 = LK.PL_new_term_ref(ld)
    @test LK.win_folder(ld, w, A1, LK.PL_new_term_ref(ld), LK.FRG_FIRST_CALL, 0) ==
        LK.FFALSE
    @test kind(lk_answer(ld, A1)) === VAR && _nt_ball(ld) === nothing
    # the call at the cut: FTRUE, nothing asked
    w = (
        get_special_folder_path=_nt_never("get_special_folder_path"),
        win_error=_nt_never("win_error")
    )
    @test LK.win_folder(
        ld, w, LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld), LK.FRG_CUTTED, 5
    ) == LK.FTRUE
    # the path term bound to another atom: FFALSE
    w, L = mk()
    @test LK.win_folder(
        ld, w, _nt_atom(ld, "desktop"), _nt_atom(ld, "other"), LK.FRG_FIRST_CALL, 0
    ) == LK.FFALSE
end

# the stand-ins of the registry names: `exists(key, name)` says which subkeys are there; a key is `(parent, name)`
function _nt_reg_w(; exists=(k, n) -> true, create_ok=true, query=nothing)
    L = Any[]
    w = (
        open_key=(k, n) -> (push!(L, (:open, k, n)); exists(k, n) ? (k, n) : nothing),
        create_key=(k, n) -> (push!(L, (:create, k, n)); create_ok ? (k, n) : nothing),
        close_key=k -> push!(L, (:close, k)),
        reg_query_value=(k, n, m) ->
            (push!(L, (:query, k, n, m)); query === nothing ? nothing : query()),
        query_value=(k, n, len) ->
            (push!(L, (:qv, n, len)); query === nothing ? nothing : query(k, n, len))
    )
    return w, L
end
const _NT_HKCU, _NT_HKLM = :HKEY_CURRENT_USER, :HKEY_LOCAL_MACHINE

@testset "reg_open_key (pl-nt.c:1276-1327)" begin
    # UNVERIFIED on the kernel: gate decides
    # the empty path and a root alone: that root and no call
    w, L = _nt_reg_w()
    @test LK.reg_open_key(w, "", false) === _NT_HKCU && isempty(L)
    for r in (:HKEY_CLASSES_ROOT, :HKEY_CURRENT_USER, :HKEY_LOCAL_MACHINE, :HKEY_USERS)
        @test LK.reg_open_key(w, String(r), false) === r
    end
    @test isempty(L)
    # two components: each key opened, the parent closed after the child is opened
    k1 = (_NT_HKCU, "Software")
    @test LK.reg_open_key(w, "Software/SWI", false) == (k1, "SWI")
    @test L == Any[
        (:open, _NT_HKCU, "Software"), (:close, _NT_HKCU), (:open, k1, "SWI"), (:close, k1)
    ]
    # backslashes separate too; the last root named wins; roots are case-sensitive names
    w, L = _nt_reg_w()
    @test LK.reg_open_key(w, raw"HKEY_USERS\HKEY_LOCAL_MACHINE", false) === _NT_HKLM &&
        isempty(L)
    @test LK.reg_open_key(w, raw"a\b", false) == ((_NT_HKCU, "a"), "b")
    w, L = _nt_reg_w()
    LK.reg_open_key(w, "hkey_users", false)
    @test L[1] == (:open, _NT_HKCU, "hkey_users")
    # a missing key without `create`: nothing, ONE open, no close
    w, L = _nt_reg_w(exists=(k, n) -> false)
    @test LK.reg_open_key(w, "a/b", false) === nothing
    @test L == Any[(:open, _NT_HKCU, "a")]
    # a missing key with `create`: created, the parent closed, the new key used
    w, L = _nt_reg_w(exists=(k, n) -> false)
    @test LK.reg_open_key(w, "a", true) == (_NT_HKCU, "a")
    @test L == Any[(:open, _NT_HKCU, "a"), (:create, _NT_HKCU, "a"), (:close, _NT_HKCU)]
    # the creation fails: nothing, and the parent is still closed
    w, L = _nt_reg_w(exists=(k, n) -> false, create_ok=false)
    @test LK.reg_open_key(w, "a", true) === nothing
    @test L == Any[(:open, _NT_HKCU, "a"), (:create, _NT_HKCU, "a"), (:close, _NT_HKCU)]
    # a trailing separator ends the path: one component; a doubled separator makes an empty component
    w, L = _nt_reg_w()
    LK.reg_open_key(w, "a/", false)
    @test [x for x in L if x[1] == :open] == Any[(:open, _NT_HKCU, "a")]
    w, L = _nt_reg_w()
    LK.reg_open_key(w, "a//b", false)
    @test [x[3] for x in L if x[1] == :open] == ["a", "", "b"]
end

@testset "win_registry_get_value (pl-nt.c:1331-1373)" begin
    # UNVERIFIED on the kernel: gate decides (REG_SZ 1, REG_DWORD 4: winnt.h)
    db = _RDB()
    ld = db.ld
    key = (_NT_HKCU, "y")
    hello = vcat(_nt_w("hello"))                                        # "hello" and its NUL: 6 units
    runq(q; kn="y", name="v", value=LK.PL_new_term_ref(ld)) = begin
        w, L = _nt_reg_w(query=q)
        r = LK.win_registry_get_value(ld, w, _nt_atom(ld, kn), _nt_atom(ld, name), value)
        (r, L, value)
    end
    # a string: the length comes from the byte count (12 bytes: 6 units, 5 without the NUL); the name is handed on as UTF-16 and
    # the NUL, with the room 1024; the key is closed once, with the key that was opened
    r, L, v = runq(() -> (1, hello, 12))
    @test r === true && _nt_atom_text(ld, v) == "hello"
    @test (:query, key, _nt_w("v"), 1024) in L
    @test count(==((:close, key)), L) == 1 && L[end] == (:close, key)
    # the length is taken from the byte count, not from the NUL: 8 bytes are 4 units, 3 without the last
    r, L, v = runq(() -> (1, hello, 8))
    @test r === true && _nt_atom_text(ld, v) == "hel"
    # a DWORD, whole 32 bits
    r, L, v = runq(() -> (4, UInt32(0xffffffff), 4))
    @test r === true && lk_value(lk_answer(ld, v)) == 4294967295
    r, L, v = runq(() -> (4, UInt32(42), 4))
    @test r === true && lk_value(lk_answer(ld, v)) == 42
    # another type: false, the value unbound, the key closed
    r, L, v = runq(() -> (3, UInt32(1), 4))
    @test r === false && kind(lk_answer(ld, v)) === VAR && (:close, key) in L
    # the query fails: false, and the key is NOT closed (the C closes it inside the success branch only)
    r, L, v = runq(() -> nothing)
    @test r === false && !((:close, key) in L)
    # a key that cannot be opened: existence_error(key, Key), the query is not made
    w, L = _nt_reg_w(exists=(k, n) -> false, query=() -> (1, hello, 12))
    @test LK.win_registry_get_value(
        ld, w, _nt_atom(ld, "HKEY_X/y"), _nt_atom(ld, "v"), LK.PL_new_term_ref(ld)
    ) === false
    b = _nt_ball(ld)
    @test b !== nothing && _nt_formal(b) == "existence_error(key,'HKEY_X/y')" &&
        !any(x -> x[1] == :query, L)
    # an unbound name: false, and no exception (the C's conversion flags carry no CVT_EXCEPTION)
    w, L = _nt_reg_w(query=() -> (1, hello, 12))
    @test LK.win_registry_get_value(
        ld, w, _nt_atom(ld, "y"), LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    ) === false
    @test _nt_ball(ld) === nothing
    # the value bound to another atom: false
    r, L, v = runq(() -> (1, hello, 12); value=_nt_atom(ld, "other"))
    @test r === false
end

@testset "setStacksFromKey and getDefaultsFromRegistry (pl-nt.c:1393-1427)" begin
    # UNVERIFIED on the kernel: gate decides
    # both values DWORD: both fields set; the first query has room 128, the second the length the first answered (4)
    d = LK.SystemDefaults()
    asked = Any[]
    q =
        (k, n, len) -> (
            push!(asked, (n, len));
            n == "stackLimit" ? (4, UInt32(100), 4) : (4, UInt32(200), 4)
        )
    LK.setStacksFromKey((query_value=q,), :key, d)
    @test (d.stack_limit, d.table_space) == (100, 200)
    @test asked == Any[("stackLimit", 128), ("tableSpace", 4)]
    # a value of another type leaves its field, and a failing first query leaves the room at 128
    d = LK.SystemDefaults()
    asked = Any[]
    q2 =
        (k, n, len) ->
            (push!(asked, (n, len)); n == "stackLimit" ? nothing : (1, UInt32(5), 8))
    LK.setStacksFromKey((query_value=q2,), :key, d)
    @test (d.stack_limit, d.table_space) == (0, 0) &&
        asked == Any[("stackLimit", 128), ("tableSpace", 128)]
    d = LK.SystemDefaults()
    LK.setStacksFromKey(
        (
            query_value=(k, n, len) ->
                n == "stackLimit" ? (1, UInt32(5), 8) : (4, UInt32(9), 4),
        ),
        :key,
        d
    )
    @test (d.stack_limit, d.table_space) == (0, 9)
    # getDefaultsFromRegistry: the machine key, then the user key; a later value wins, an absent one leaves the earlier
    root(k) = k isa Symbol ? k : root(k[1])
    answers = Dict(
        (_NT_HKLM, "stackLimit") => (4, UInt32(100), 4),
        (_NT_HKLM, "tableSpace") => (4, UInt32(7), 4),
        (_NT_HKCU, "stackLimit") => (4, UInt32(200), 4)
    )
    q3 = (k, n, len) -> get(answers, (root(k), n), nothing)
    pk(r) = (((r, "Software"), "SWI"), "Prolog")
    w, L = _nt_reg_w(query=q3)
    d = LK.SystemDefaults()
    LK.getDefaultsFromRegistry(w, d)
    @test (d.stack_limit, d.table_space) == (200, 7)
    @test (:close, pk(_NT_HKLM)) in L && (:close, pk(_NT_HKCU)) in L
    @test findfirst(==((:close, pk(_NT_HKLM))), L) <
        findfirst(x -> x == (:open, (_NT_HKCU, "Software"), "SWI"), L)
    # the machine key missing: only the user key is read
    w, L = _nt_reg_w(exists=(k, n) -> root(k) != _NT_HKLM, query=q3)
    d = LK.SystemDefaults()
    LK.getDefaultsFromRegistry(w, d)
    @test (d.stack_limit, d.table_space) == (200, 0)
    # neither key there: the defaults stay 0
    w, L = _nt_reg_w(exists=(k, n) -> false, query=q3)
    d = LK.SystemDefaults()
    LK.getDefaultsFromRegistry(w, d)
    @test (d.stack_limit, d.table_space) == (0, 0)
end

@testset "PL_w32_running_under_wine (pl-nt.c:1430-1443)" begin
    # UNVERIFIED on the kernel: gate decides
    L = Any[]
    mk(; ntdll=:hntdll, proc=() -> "9.0") = (
        get_module_handle=n -> (push!(L, (:module, n)); ntdll),
        get_proc_address=(h, n) -> (push!(L, (:proc, h, n)); proc)
    )
    @test LK.PL_w32_running_under_wine(mk()) == "9.0"
    @test L == Any[(:module, "ntdll.dll"), (:proc, :hntdll, "wine_get_version")]
    empty!(L)
    @test LK.PL_w32_running_under_wine(mk(ntdll=nothing)) === nothing &&
        L == Any[(:module, "ntdll.dll")]
    @test LK.PL_w32_running_under_wine(mk(proc=nothing)) === nothing
end

@testset "langid_num (pl-nt.c:1451-1468)" begin
    # UNVERIFIED on the kernel: gate decides
    @test LK.langid_num(_nt_w("0409")) == 1033
    @test LK.langid_num(_nt_w("FfAa")) == 65450                          # 0xffaa, both cases
    @test LK.langid_num(UInt16[0x30, 0x34, 0, 0x5a, 0x5a]) == 4          # stops at the NUL
    @test LK.langid_num(_nt_w("")) == 0 && LK.langid_num(UInt16[]) == 0
    for (c, v) in (("0", 0), ("9", 9), ("A", 10), ("F", 15), ("a", 10), ("f", 15))
        @test LK.langid_num(_nt_w(c)) == v
    end
    # DIVERGES row: the C asserts on a character that is no hexadecimal digit; the port raises an ArgumentError (the characters
    # next to the ranges: '/', ':', '@', 'G', '`', 'g')
    for c in ("/", ":", "@", "G", "`", "g")
        @test_throws ArgumentError LK.langid_num(_nt_w(c))
    end
    @test LK.langid_num(_nt_w("FFFFFFFF")) == -1                          # the int is 32 bits
end

@testset "win_get_user_preferred_ui_languages (pl-nt.c:1471-1523)" begin
    # UNVERIFIED on the kernel: gate decides (MUI_LANGUAGE_ID 0x4, MUI_LANGUAGE_NAME 0x8: winnls.h)
    db = _RDB()
    ld = db.ld
    mk(; size=22, buf=nothing) = begin
        L = Any[]
        w = (
            ui_languages_size=f -> (push!(L, (:size, f)); size),
            ui_languages=(f, sz) -> (push!(L, (:langs, f, sz)); buf)
        )
        (w, L)
    end
    ids = vcat(_nt_w("0409"), _nt_w("0407"), UInt16[0])
    names = vcat(_nt_w("en-US"), _nt_w("de-DE"), UInt16[0])
    # `id`: the flag 4 for both calls, the size of the first handed to the second; the numbers of the hexadecimal strings
    w, L = mk(buf=ids)
    A2 = LK.PL_new_term_ref(ld)
    @test LK.win_get_user_preferred_ui_languages(ld, w, _nt_atom(ld, "id"), A2) === true
    @test _nt_items(ld, A2) == Any[1033, 1031] && L == Any[(:size, 4), (:langs, 4, 22)]
    # `name`: the flag 8 and the names as atoms
    w, L = mk(buf=names)
    A2 = LK.PL_new_term_ref(ld)
    @test LK.win_get_user_preferred_ui_languages(ld, w, _nt_atom(ld, "name"), A2) === true
    @test _nt_items(ld, A2) == Any["en-US", "de-DE"] &&
        L == Any[(:size, 8), (:langs, 8, 22)]
    # another atom: domain_error(format, foo); another kind of term: type_error(atom, 3)
    w, L = mk(buf=ids)
    @test LK.win_get_user_preferred_ui_languages(
        ld, w, _nt_atom(ld, "foo"), LK.PL_new_term_ref(ld)
    ) === false
    @test _nt_formal(_nt_ball(ld)) == "domain_error(format,foo)" && isempty(L)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_integer(ld, t, 3)
    @test LK.win_get_user_preferred_ui_languages(ld, w, t, LK.PL_new_term_ref(ld)) === false
    @test _nt_formal(_nt_ball(ld)) == "type_error(atom,3)" && isempty(L)
    # the size or the buffer cannot be had: false
    w, L = mk(size=nothing, buf=ids)
    @test LK.win_get_user_preferred_ui_languages(
        ld, w, _nt_atom(ld, "id"), LK.PL_new_term_ref(ld)
    ) === false
    @test L == Any[(:size, 4)]
    w, L = mk(buf=nothing)
    @test LK.win_get_user_preferred_ui_languages(
        ld, w, _nt_atom(ld, "id"), LK.PL_new_term_ref(ld)
    ) === false
    # no language: the empty list
    w, L = mk(buf=UInt16[0])
    A2 = LK.PL_new_term_ref(ld)
    @test LK.win_get_user_preferred_ui_languages(ld, w, _nt_atom(ld, "id"), A2) === true
    @test _nt_items(ld, A2) == Any[]
    # the list term bound to another list: false
    w, L = mk(buf=ids)
    @test LK.win_get_user_preferred_ui_languages(
        ld, w, _nt_atom(ld, "name"), _nt_list(ld, "x")
    ) === false
    @test _nt_ball(ld) === nothing
end
