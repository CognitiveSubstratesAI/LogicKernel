# ORIGINAL: PLAT2's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/PLAT2.py - the mutation battery of the 42 names of pl-nt.c (the Windows runtime file) written in src/pl-nt.jl.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant
# no test can tell from the original. The id's own text after the first word says which testset of test/core_lang/test_plat2.jl
# is EXPECTED to fail: nothing was compiled or run, EVERY kill claim here is UNVERIFIED until the mutants push runs it.
# TARGETS (audit D-0238): src/pl-nt.jl has no caller in the kernel (src/pl-load.jl only names the dlopen functions in a comment;
# test/static_analysis_manifest.jl does not call them), so the one test that reaches the file is test_plat2.jl.
# NOT MUTATED (a mutant there would be a loop that does not end, or the test double of the loop answers a fixed script): the loops
# of `win_process_modules`, `WinErrorNo`, `Pause_nt` (the timer wait and `while msecs >= 100`), `System_nt` (the wait loop),
# `reg_open_key` (the component scanner) and `win_folder` (`while n < length(FOLDER_IDS)`); the constant `WAIT_OBJECT_0` (the loops
# compare against it); the comparison `lpcbNeeded > cb` of `win_process_modules`; no row counts a variable down to zero.
# NOT MUTATED (a test hole, reported): the bound `msecs > 0` of `Pause_nt` (no test has msecs == 1); the loop condition of
# `win_get_user_preferred_ui_languages` (`buf[s] != 0`); a row of the draft that counted zero occurrences is dropped.
# NOT MUTATED either: `CpuCount`, `have_console`, `BeginPredDefs` (PLATFORM, no code).
# Table rows (FOLDER_IDS, SHOW_TYPES) change the name AND the number of one row at a time: a test that reads the row sees either.
# The second `personal` row of FOLDER_IDS is NOT declared equivalent: test_plat2.jl walks every row of the table by redo.
T = ["test/core_lang/test_plat2.jl"]
TARGETS = T                                    # the baseline's (mutate_ci.py plan reads TARGETS)
N = "src/pl-nt.jl"


def p(i, old, new, equivalent=None):
    d = dict(id=i, file=N, targets=T, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


# ── constants and tables ───────────────────────────────────────────────────────────────────────
def const(name, old_val, new_val, kill, tag=""):
    line = "const %s = %s\n" % (name, old_val)
    return p("PLAT2-const-%s%s (KILL %s)" % (name.lower().replace("_", "-"), tag, kill), line, "const %s = %s\n" % (name, new_val))


SHOW = "get_showCmd, the show table"
CONSTS = [
    const("WIN_PATH_MAX", "32768", "32767", "PL_dlopen: the bound of a bare name", "-down"),
    const("WIN_PATH_MAX", "32768", "32769", "PL_dlopen: the bound of a bare name", "-up"),
    const("SW_HIDE", "0", "1", SHOW),
    const("SW_MAXIMIZE", "3", "14", SHOW),
    const("NT_INVALID_HANDLE_VALUE", "Ptr{Cvoid}(typemax(UInt))", "C_NULL", "inheritable_stream_handle: the invalid handle"),
    const("MB_TASKMODAL", "0x00002000", "0x00004000", "PlMessage: the message box flags"),
    const("CREATE_NO_WINDOW", "UInt32(0x08000000)", "UInt32(0x00000000)", "System_nt: the process flags"),
    const("EXTENDED_STARTUPINFO_PRESENT", "UInt32(0x00080000)", "UInt32(0x00000000)", "System_nt: the pseudo console flags"),
    const("STARTF_USESTDHANDLES", "UInt32(0x00000100)", "UInt32(0x00000000)", "System_nt: the standard handles flag"),
    const("LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR", "UInt32(0x00000100)", "UInt32(0x00000200)", "load_library_search_flags"),
    const("LOAD_LIBRARY_SEARCH_DEFAULT_DIRS", "UInt32(0x00001000)", "UInt32(0x00002000)", "load_library_search_flags"),
    const("REG_SZ", "1", "2", "win_registry_get_value: the string type"),
    const("REG_DWORD", "4", "3", "win_registry_get_value, setStacksFromKey: the DWORD type"),
    const("LANGID_ENGLISH_UK", "UInt16(0x0809)", "UInt16(0x0409)", "WinErrorNo: the first language"),
    const("LANGID_NEUTRAL_DEFAULT", "UInt16(0x0400)", "UInt16(0x0000)", "WinErrorNo: the neutral language"),
    const("ERROR_FILE_NOT_FOUND", "2", "40", "win_add_dll_directory, win_shell: the error numbers"),
    const("MUI_LANGUAGE_ID", "UInt32(0x4)", "UInt32(0x8)", "win_get_user_preferred_ui_languages: the id flag"),
    const("HMODULE_SIZE", "8", "4", "win_process_modules: the module count"),
    const("MAXREGSTRLEN", "1024", "512", "win_registry_get_value: the room of the query"),
    const("PL_MSG_EXCEPTION_RAISED", "-1", "-2", "PL_win_message_proc: the answers"),
    const("PL_MSG_HANDLED", "1", "3", "PL_win_message_proc: the answers"),
]

# SHELL_ERRORS: the text of each row; a row whose number an earlier row repeats is reached by no answer
FNF_WHY = (
    "src/pl-nt.jl:SHELL_ERRORS (pl-nt.c:%d): %s is %d, the number of %s whose row comes first and wins `win_shell`'s search, "
    "so no answer reaches this row and no test can read its text"
)
SE_ROWS = [
    ('(0, "Out of memory or resources")', '(0, "Out of memory or resource")', None),
    ('(ERROR_FILE_NOT_FOUND, "File not found")', '(ERROR_FILE_NOT_FOUND, "File not foun")', None),
    ('(ERROR_PATH_NOT_FOUND, "path not found")', '(ERROR_PATH_NOT_FOUND, "Path not found")', None),
    ('(ERROR_BAD_FORMAT, "Invalid .EXE")', '(ERROR_BAD_FORMAT, "Invalid .EXE ")', None),
    ('(SE_ERR_ACCESSDENIED, "Access denied")', '(SE_ERR_ACCESSDENIED, "Access denied.")', None),
    ('(SE_ERR_ASSOCINCOMPLETE, "Incomplete association")', '(SE_ERR_ASSOCINCOMPLETE, "Incomplete association.")', None),
    ('(SE_ERR_DDEBUSY, "DDE server busy")', '(SE_ERR_DDEBUSY, "DDE server busy.")', None),
    ('(SE_ERR_DDEFAIL, "DDE transaction failed")', '(SE_ERR_DDEFAIL, "DDE transaction failed.")', None),
    ('(SE_ERR_DDETIMEOUT, "DDE request timed out")', '(SE_ERR_DDETIMEOUT, "DDE request timed out.")', None),
    ('(SE_ERR_DLLNOTFOUND, "DLL not found")', '(SE_ERR_DLLNOTFOUND, "DLL not found.")', None),
    ('(SE_ERR_FNF, "File not found (FNF)")', '(SE_ERR_FNF, "File not found (FNF).")',
     FNF_WHY % (742, "SE_ERR_FNF", 2, "ERROR_FILE_NOT_FOUND")),
    ('(SE_ERR_NOASSOC, "No association")', '(SE_ERR_NOASSOC, "No association.")', None),
    ('(SE_ERR_OOM, "Not enough memory")', '(SE_ERR_OOM, "Not enough memory.")', None),
    ('(SE_ERR_PNF, "Path not found (PNF)")', '(SE_ERR_PNF, "Path not found (PNF).")',
     FNF_WHY % (745, "SE_ERR_PNF", 3, "ERROR_PATH_NOT_FOUND")),
    ('(SE_ERR_SHARE, "Sharing violation")', '(SE_ERR_SHARE, "Sharing violation.")', None),
]
SHELL_ROWS = [
    p("PLAT2-shell-row-%02d (KILL win_shell: the message of row %d of SHELL_ERRORS)" % (k + 1, k + 1), old, new, eq)
    for k, (old, new, eq) in enumerate(SE_ROWS)
]
SHELL_ROWS.append(
    p("PLAT2-shell-rows-fnf-first (KILL win_shell: the first row of a number wins, ERROR_FILE_NOT_FOUND before SE_ERR_FNF)",
      '    (ERROR_FILE_NOT_FOUND, "File not found"),\n',
      '    (SE_ERR_FNF, "File not found (FNF)"),\n    (ERROR_FILE_NOT_FOUND, "File not found"),\n')
)

# FOLDER_IDS: one row at a time, the number and the name changed (the two `personal` rows by their neighbours)
FOLDERS = [
    ("0x1e", "common_altstartup"), ("0x1d", "altstartup"), ("0x1a", "appdata"), ("0x23", "common_appdata"),
    ("0x1c", "local_appdata"), ("0x03", "controls"), ("0x21", "cookies"), ("0x00", "desktop"),
    ("0x19", "common_desktopdirectory"), ("0x10", "desktopdirectory"), ("0x1f", "common_favorites"),
    ("0x06", "favorites"), ("0x14", "fonts"), ("0x22", "history"), ("0x20", "internet_cache"), ("0x01", "internet"),
    ("0x11", "drives"), ("0x05", "personal"), ("0x12", "network"), ("0x13", "nethood"), ("0x05", "personal"),
    ("0x04", "printers"), ("0x1b", "printhood"), ("0x17", "common_programs"), ("0x02", "programs"), ("0x08", "recent"),
    ("0x0a", "bitbucket"), ("0x09", "sendto"), ("0x16", "common_startmenu"), ("0x0b", "startmenu"),
    ("0x18", "common_startup"), ("0x07", "startup"), ("0x15", "templates"),
]
FOLDER_ROWS = []
for k, (num, name) in enumerate(FOLDERS):
    last = k == len(FOLDERS) - 1
    comma = "" if last else ","
    row = '    (%s, "%s")%s\n' % (num, name, comma)
    bad = '    (0x3f, "%s_x")%s\n' % (name, comma)
    if name == "personal":
        before = '    (%s, "%s"),\n' % FOLDERS[k - 1]
        after = '    (%s, "%s"),\n' % FOLDERS[k + 1]
        old, new = before + row + after, before + bad + after
    else:
        old, new = row, bad
    FOLDER_ROWS.append(p("PLAT2-folder-row-%02d (KILL win_folder: row %d of FOLDER_IDS, %s)" % (k + 1, k + 1, name), old, new))

SHOW_PAIRS = [
    ("hide", "SW_HIDE"), ("maximize", "SW_MAXIMIZE"), ("minimize", "SW_MINIMIZE"), ("restore", "SW_RESTORE"),
    ("show", "SW_SHOW"), ("showdefault", "SW_SHOWDEFAULT"), ("showmaximized", "SW_SHOWMAXIMIZED"),
    ("showminimized", "SW_SHOWMINIMIZED"), ("showminnoactive", "SW_SHOWMINNOACTIVE"), ("showna", "SW_SHOWNA"),
    ("shownoactive", "SW_SHOWNOACTIVATE"), ("shownormal", "SW_SHOWNORMAL"), ("normal", "SW_SHOWNORMAL"),
    ("iconic", "SW_MINIMIZE"),
]
SHOW_ROWS = [
    p("PLAT2-show-%s (KILL get_showCmd: the row of %s)" % (n, n), '("%s", %s)' % (n, c),
      '("%sx", %s)' % (n, "SW_HIDE" if c != "SW_HIDE" else "SW_SHOW"))
    for n, c in SHOW_PAIRS
]


# ── the names ────────────────────────────────────────────────────────────────────────────────
def names():
    return [
        # hasConsole
        p("PLAT2-hasconsole-gui-explicit (KILL hasConsole: gui_app == false says a console)",
          "gui_app == false && return true", "gui_app == true && return true"),
        p("PLAT2-hasconsole-handle-flip (KILL hasConsole: a handle was found)",
          "if h !== nothing && get_console_mode(h)", "if h === nothing && get_console_mode(h)"),
        p("PLAT2-hasconsole-or (KILL hasConsole: a handle AND a console mode)",
          "if h !== nothing && get_console_mode(h)", "if h !== nothing || get_console_mode(h)"),
        # win_input_ready
        p("PLAT2-inputready-no-handle (KILL win_input_ready: no handle, not ready)",
          "hConsole === nothing && return false", "hConsole === nothing && return true"),
        p("PLAT2-inputready-wait-flip (KILL win_input_ready: the wait answered WAIT_OBJECT_0)",
          "wait_for_single_object(hConsole, 0) == WAIT_OBJECT_0", "wait_for_single_object(hConsole, 0) != WAIT_OBJECT_0"),
        p("PLAT2-inputready-count-gt1 (KILL win_input_ready: one event is ready)",
          "return console_input_events(hConsole) > 0", "return console_input_events(hConsole) > 1"),
        p("PLAT2-inputready-not-signalled (KILL win_input_ready: not signalled, not ready)",
          "    end\n    return false\nend\n\n# PORT: pl-nt.c PlMessage", "    end\n    return true\nend\n\n# PORT: pl-nt.c PlMessage"),
        # PlMessage
        p("PLAT2-plmessage-console-flip (KILL PlMessage: console or box)",
          "if hasConsole(gui_app, w.get_std_handle, w.get_console_mode)", "if !hasConsole(gui_app, w.get_std_handle, w.get_console_mode)"),
        p("PLAT2-plmessage-prefix (KILL PlMessage: the prefix on standard error)",
          'w.write_error("SWI-Prolog: ")', 'w.write_error("SWI-Prolog:")'),
        p("PLAT2-plmessage-hwnd-default (KILL PlMessage: no hwnd flag is window 0)",
          "hwnd = hwndi === nothing ? 0 : hwndi", "hwnd = hwndi === nothing ? 1 : hwndi"),
        p("PLAT2-plmessage-title (KILL PlMessage: the box title)",
          'w.message_box(hwnd, msg, "SWI-Prolog", MB_OK | MB_TASKMODAL)', 'w.message_box(hwnd, msg, "swipl", MB_OK | MB_TASKMODAL)'),
        p("PLAT2-plmessage-flags-and (KILL PlMessage: MB_OK | MB_TASKMODAL)",
          'w.message_box(hwnd, msg, "SWI-Prolog", MB_OK | MB_TASKMODAL)', 'w.message_box(hwnd, msg, "SWI-Prolog", MB_OK & MB_TASKMODAL)'),
        # WinErrorNo, WinError (the retry loop itself is not mutated)
        p("PLAT2-winerrorno-first-lang (KILL WinErrorNo: the first try is English)",
          "st.lang_initialised == 0 && (st.lang = LANGID_ENGLISH_UK)", "st.lang_initialised == 0 && (st.lang = LANGID_NEUTRAL_DEFAULT)"),
        p("PLAT2-winerrorno-success-not-settled (KILL WinErrorNo: a success settles the language)",
          "            st.lang_initialised = 1\n            return msg", "            return msg"),
        p("PLAT2-winerrorno-second-lang (KILL WinErrorNo: the second try is neutral)",
          "st.lang = LANGID_NEUTRAL_DEFAULT\n                st.lang_initialised = 1", "st.lang = LANGID_ENGLISH_UK\n                st.lang_initialised = 1"),
        p("PLAT2-winerrorno-unknown-text (KILL WinErrorNo: the text when both tries fail)",
          'return "Unknown Windows error"', 'return "Unknown error"'),
        p("PLAT2-winerror-id (KILL WinError: the id is GetLastError's)",
          "id = get_last_error()", "id = get_last_error() + 1"),
        # Pause_nt (the two wait loops are not mutated)
        p("PLAT2-pause-zero (KILL Pause_nt: t <= 0 is a switch of thread)",
          "if t <= 0.0\n        w.switch_to_thread()", "if t < 0.0\n        w.switch_to_thread()"),
        p("PLAT2-pause-timer-flip (KILL Pause_nt: a timer was made)",
          "    h = w.create_waitable_timer()\n    if h !== nothing", "    h = w.create_waitable_timer()\n    if h === nothing"),
        p("PLAT2-pause-ticks-sign (KILL Pause_nt: a relative due time is negative)",
          "ft = -unsafe_trunc(Int64, t * 10000000.0)", "ft = unsafe_trunc(Int64, t * 10000000.0)"),
        p("PLAT2-pause-pump-fail (KILL Pause_nt: an exception in the message pump stops the wait)",
          "w.pump_messages() || return false", "w.pump_messages() && return false"),
        p("PLAT2-pause-signal-bound (KILL Pause_nt: a negative answer of the signals stops the wait)",
          "                if w.handle_signals() < 0\n", "                if w.handle_signals() <= 0\n"),
        p("PLAT2-pause-timer-not-closed-on-signal (KILL Pause_nt: the timer is closed when the signals fail)",
          "                    w.close_handle(h)\n                    return false", "                    return false"),
        p("PLAT2-pause-msecs-scale (KILL Pause_nt: milliseconds)",
          "msecs = unsafe_trunc(UInt32, t * 1000.0)", "msecs = unsafe_trunc(UInt32, t * 100.0)"),
        p("PLAT2-pause-sleep-slice (KILL Pause_nt: slices of 100 ms)",
          "w.sleep_ms(100)", "w.sleep_ms(10)"),
        p("PLAT2-pause-rest-value (KILL Pause_nt: the rest is what is left)",
          "msecs > 0 && w.sleep_ms(msecs)", "msecs > 0 && w.sleep_ms(msecs + UInt32(1))"),
        # ftruncate_nt
        p("PLAT2-ftruncate-success (KILL ftruncate_nt: success is (0, 0))",
          "e == 0 && return (0, 0)", "e == 0 && return (0, 1)"),
        p("PLAT2-ftruncate-flip (KILL ftruncate_nt: zero is success)",
          "e == 0 && return (0, 0)", "e != 0 && return (0, 0)"),
        p("PLAT2-ftruncate-errno (KILL ftruncate_nt: the error number is e)",
          "return (-1, e)", "return (-1, 0)"),
        # CpuTime_nt
        p("PLAT2-cputime-flip (KILL CpuTime_nt: times that cannot be had are 0.0)",
          "if times !== nothing", "if times === nothing"),
        p("PLAT2-cputime-user (KILL CpuTime_nt: CPU_USER reads the user time)",
          "hi, lo = user_hi, user_lo", "hi, lo = kernel_hi, kernel_lo"),
        p("PLAT2-cputime-system (KILL CpuTime_nt: CPU_SYSTEM reads the kernel time)",
          "hi, lo = kernel_hi, kernel_lo", "hi, lo = user_hi, user_lo"),
        p("PLAT2-cputime-high-scale (KILL CpuTime_nt: the high word is 2^32 ticks)",
          "(4294967296.0 * 1.0 * 0.0000001)", "(4294967295.0 * 1.0 * 0.0000001)"),
        p("PLAT2-cputime-low-scale (KILL CpuTime_nt: a tick is 100 nanoseconds)",
          "t += Float64(lo) * (1.0 * 0.0000001)", "t += Float64(lo) * (1.0 * 0.000001)"),
        # setOSPrologFlags_nt
        p("PLAT2-osflags-cpu-name (KILL setOSPrologFlags_nt: the flag cpu_count)",
          'set_flag("cpu_count", cpu_count())', 'set_flag("cpu_counts", cpu_count())'),
        p("PLAT2-osflags-msys2-flip (KILL setOSPrologFlags_nt: msys2 only when built for it)",
          "    if msys2\n", "    if !msys2\n"),
        p("PLAT2-osflags-msys2-value (KILL setOSPrologFlags_nt: msys2 is true)",
          'set_flag("msys2", true)', 'set_flag("msys2", false)'),
        # findExecutable, findModulePath
        p("PLAT2-findexe-module-flip (KILL findExecutable: a module is looked up)",
          "    if module_ !== nothing\n        hmod = w.get_module_handle(module_)", "    if module_ === nothing\n        hmod = w.get_module_handle(module_)"),
        p("PLAT2-findexe-fallback-name (KILL findExecutable: libswipl.dll is the fallback)",
          'hmod = w.get_module_handle("libswipl.dll")', 'hmod = w.get_module_handle("libswipl")'),
        p("PLAT2-findexe-no-module (KILL findExecutable: no module is the executable, handle nothing)",
          "    else\n        hmod = nothing\n", '    else\n        hmod = w.get_module_handle("libswipl.dll")\n'),
        p("PLAT2-findexe-file-name (KILL findExecutable: the file name of that handle)",
          "\n    wbuf = w.get_module_file_name(hmod)\n", "\n    wbuf = w.get_module_file_name(nothing)\n"),
        p("PLAT2-findexe-long-fail (KILL findExecutable: a path that cannot be made long is no answer)",
          "p0 === nothing && return nothing", "p0 !== nothing && return nothing"),
        p("PLAT2-findexe-module-fallback-path (KILL findExecutable: the Prolog path of the module name)",
          "return w.prolog_path(module_)", "return module_"),
        p("PLAT2-findmod-handle-flip (KILL findModulePath: a module that is loaded)",
          "    if hmod !== nothing\n        wbuf", "    if hmod === nothing\n        wbuf"),
        p("PLAT2-findmod-name-flip (KILL findModulePath: a file name was had)",
          "\n        if wbuf !== nothing\n", "\n        if wbuf === nothing\n"),
        p("PLAT2-findmod-long-flip (KILL findModulePath: a long path was had)",
          "osp !== nothing && return w.prolog_path(osp)", "osp === nothing && return w.prolog_path(osp)"),
        # get_showCmd
        p("PLAT2-showcmd-absent (KILL get_showCmd: the absent argument is SW_SHOWNORMAL)",
          "show == 0 && return SW_SHOWNORMAL", "show == 0 && return SW_SHOW"),
        p("PLAT2-showcmd-exception (KILL get_showCmd: a non-atom raises)",
          "bytes = PL_get_chars(ld, show, CVT_ATOM | CVT_EXCEPTION)", "bytes = PL_get_chars(ld, show, CVT_ATOM)"),
        p("PLAT2-showcmd-no-text (KILL get_showCmd: no text is no command)",
          "bytes === nothing && return nothing\n    s = String(map(Char, bytes))\n", "bytes !== nothing && return nothing\n    s = \"\"\n"),
        p("PLAT2-showcmd-domain (KILL get_showCmd: the domain of the error)",
          "PL_error(ld, ERR_DOMAIN, mk_sym(T, :win_show), show)", "PL_error(ld, ERR_DOMAIN, mk_sym(T, :win_shows), show)"),
        # utf8towcs_buffer, _addWcharBuffer!
        p("PLAT2-utf8towcs-nul (KILL utf8towcs_buffer: the terminating 0)", "push!(b, 0)", "push!(b, 1)"),
        p("PLAT2-addwchar-bound (KILL _addWcharBuffer!: U+FFFF is one unit)", "if c > 0xffff", "if c >= 0xffff"),
        p("PLAT2-addwchar-lead (KILL _addWcharBuffer!: the lead surrogate)", "(c >> 10) + 0xd7c0", "(c >> 10) + 0xd7bf"),
        p("PLAT2-addwchar-trail (KILL _addWcharBuffer!: the trail surrogate)", "(c & 0x3ff) + 0xdc00", "(c & 0x3ff) + 0xdc01"),
        p("PLAT2-addwchar-trail-mask (KILL _addWcharBuffer!: the trail mask)", "(c & 0x3ff) + 0xdc00", "(c & 0x7ff) + 0xdc00"),
        # pseudo console attributes
        p("PLAT2-pcattr-size (KILL Swinpseudoconsole_attributes: the size is that of the list)",
          "list = w.malloc(size)", "list = w.malloc(size + 1)"),
        p("PLAT2-pcattr-nomem (KILL Swinpseudoconsole_attributes: no memory is no list)",
          "list == C_NULL && return C_NULL", "list != C_NULL && return C_NULL"),
        p("PLAT2-pcattr-no-update (KILL Swinpseudoconsole_attributes: the console is attached)",
          "w.init_attribute_list(list, size) && w.update_pseudoconsole(list, hpcon)", "w.init_attribute_list(list, size)"),
        p("PLAT2-pcattr-free (KILL Swinpseudoconsole_attributes: a failed list is freed)",
          "    w.free(list)\n    return C_NULL", "    return C_NULL"),
        p("PLAT2-pcfree-flip (KILL Swinfree_pseudoconsole_attributes: no list is nothing to free)",
          "if attributes != C_NULL", "if attributes == C_NULL"),
        p("PLAT2-pcfree-delete (KILL Swinfree_pseudoconsole_attributes: the list is deleted)",
          "w.delete_attribute_list(attributes)", "nothing"),
        # inheritable_stream_handle
        p("PLAT2-inherit-stream-flip (KILL inheritable_stream_handle: no stream, no handle)",
          "    if s !== nothing\n        h = w.swinhandle(s)", "    if s === nothing\n        h = w.swinhandle(s)"),
        p("PLAT2-inherit-handle-flip (KILL inheritable_stream_handle: a stream with a handle)",
          "if h != C_NULL && h != NT_INVALID_HANDLE_VALUE && w.set_handle_inherit(h)",
          "if h == C_NULL && h != NT_INVALID_HANDLE_VALUE && w.set_handle_inherit(h)"),
        p("PLAT2-inherit-invalid (KILL inheritable_stream_handle: NT_INVALID_HANDLE_VALUE is no handle)",
          "if h != C_NULL && h != NT_INVALID_HANDLE_VALUE && w.set_handle_inherit(h)",
          "if h != C_NULL && h == NT_INVALID_HANDLE_VALUE && w.set_handle_inherit(h)"),
        p("PLAT2-inherit-no-set (KILL inheritable_stream_handle: the handle is made inheritable)",
          "if h != C_NULL && h != NT_INVALID_HANDLE_VALUE && w.set_handle_inherit(h)",
          "if h != C_NULL && h != NT_INVALID_HANDLE_VALUE"),
        # win_exec
        p("PLAT2-winexec-size (KILL win_exec: cb is the size of STARTUPINFO)",
          "startup.cb = w.sizeof_startupinfo", "startup.cb = 0"),
        p("PLAT2-winexec-show (KILL win_exec: wShowWindow is the show command)",
          "startup.wShowWindow = show", "startup.wShowWindow = 0"),
        p("PLAT2-winexec-nul (KILL win_exec: the command is 0-terminated)",
          "wcmd = UInt16[cmd; UInt16(0)]", "wcmd = cmd"),
        p("PLAT2-winexec-inherit (KILL win_exec: handles are not inherited)",
          "info = w.create_process(wcmd, false, UInt32(0), startup)", "info = w.create_process(wcmd, true, UInt32(0), startup)"),
        p("PLAT2-winexec-process-handle (KILL win_exec: the process handle is closed)",
          "w.close_handle(info[1])  ", "nothing  "),
        p("PLAT2-winexec-error-text (KILL win_exec: the Windows error message)",
          "return w.shell_failed(cmd, w.win_error())", 'return w.shell_failed(cmd, "")'),
        p("PLAT2-winexec-error-result (KILL win_exec: a failure is the answer of shell_failed)",
          "return w.shell_failed(cmd, w.win_error())", "w.shell_failed(cmd, w.win_error())\n        return true"),
        # System_nt (the wait loop is not mutated)
        p("PLAT2-system-console-or (KILL System_nt: share a console only without a pseudo console)",
          "console = hpc === nothing && w.have_console()", "console = hpc === nothing || w.have_console()"),
        p("PLAT2-system-flags-swap (KILL System_nt: no console means CREATE_NO_WINDOW)",
          "    flags = console ? UInt32(0) : CREATE_NO_WINDOW      # share our console / we have none to share",
          "    flags = console ? CREATE_NO_WINDOW : UInt32(0)      # share our console / we have none to share"),
        p("PLAT2-system-cb (KILL System_nt: cb is the size of STARTUPINFO)",
          "    sinfo.cb = w.sizeof_startupinfo\n", "    sinfo.cb = 0\n"),
        p("PLAT2-system-attrs-flip (KILL System_nt: a list that could be made)",
          "        if attrs != C_NULL\n", "        if attrs == C_NULL\n"),
        p("PLAT2-system-flags-ex (KILL System_nt: EXTENDED_STARTUPINFO_PRESENT)",
          "flags = EXTENDED_STARTUPINFO_PRESENT\n            inherit = true", "flags = UInt32(0)\n            inherit = true"),
        p("PLAT2-system-flush-out (KILL System_nt: user_output is flushed)",
          "            w.flush(w.user_output)", "            nothing"),
        p("PLAT2-system-release-on-fail (KILL System_nt: a failed list releases the pseudo console)",
          "            w.swinrelease_pseudoconsole(w.user_input)\n            hpc = nothing", "            hpc = nothing"),
        p("PLAT2-system-streams-flip (KILL System_nt: the streams are inherited without a pseudo console)",
          "    if hpc === nothing\n        hin = inheritable_stream_handle", "    if hpc !== nothing\n        hin = inheritable_stream_handle"),
        p("PLAT2-system-hout-chain (KILL System_nt: no output handle without an input handle)",
          "hout = hin == C_NULL ? C_NULL : inheritable_stream_handle(w, w.user_output)",
          "hout = inheritable_stream_handle(w, w.user_output)"),
        p("PLAT2-system-ctrl-on (KILL System_nt: ^C belongs to the child on a shared console)",
          "console && w.set_console_ctrl_handler(true)", "!console && w.set_console_ctrl_handler(true)"),
        p("PLAT2-system-ctrl-off (KILL System_nt: ^C is handed back)",
          "console && w.set_console_ctrl_handler(false)", "console && w.set_console_ctrl_handler(true)"),
        p("PLAT2-system-exit-flip (KILL System_nt: no exit code is -1)",
          "shell_rval = code !== nothing ? code : -1", "shell_rval = code === nothing ? code : -1"),
        p("PLAT2-system-start-fail (KILL System_nt: a command that does not start is -1)",
          "        shell_rval = -1\n", "        shell_rval = 0\n"),
        # _utf16_code_points
        p("PLAT2-cps-nul-mode (KILL _utf16_code_points: n == -1 reads up to the NUL)",
          "    if n == -1\n", "    if n == -2\n"),
        p("PLAT2-cps-lead-low (KILL _utf16_code_points: 0xd800 is a lead)",
          "c >= 0xd800 && c <= 0xdbff", "c > 0xd800 && c <= 0xdbff"),
        p("PLAT2-cps-lead-last (KILL _utf16_code_points: a lead that ends the text stands alone)",
          "i < n &&", "i <= n &&"),
        p("PLAT2-cps-trail-low (KILL _utf16_code_points: 0xdc00 is a trail)",
          "units[i + 1] >= 0xdc00 && units[i + 1] <= 0xdfff", "units[i + 1] > 0xdc00 && units[i + 1] <= 0xdfff"),
        p("PLAT2-cps-pair-shift (KILL _utf16_code_points: the lead is shifted by 10)",
          "((UInt32(c) - 0xd800) << 10)", "((UInt32(c) - 0xd800) << 9)"),
        p("PLAT2-cps-pair-base (KILL _utf16_code_points: the plane offset 0x10000)",
          "(trail - 0xdc00) + 0x10000", "(trail - 0xdc00) + 0x1000"),
        # PL_shell_failed_error, _shell_failed_text, pl_win_exec
        p("PLAT2-shellfail-open (KILL PL_shell_failed_error: no error context, no error)",
          "    h === nothing && return false\n    caller, fid, except, formal, swi = h",
          "    h !== nothing && return false\n    caller, fid, except, formal, swi = h"),
        p("PLAT2-shellfail-args (KILL PL_shell_failed_error: execute, then the command)",
          "_err_atom(ld, mk_sym(T, :execute)), cmd", "cmd, _err_atom(ld, mk_sym(T, :execute))"),
        p("PLAT2-shellfail-message (KILL PL_shell_failed_error: the message of the context)",
          'swi, "", 0, msg)', 'swi, "", 0, "")'),
        p("PLAT2-plwinexec-text-fail (KILL pl_win_exec: no text, no start)",
          "    txt === nothing && return false\n    s = utf8towcs_buffer", "    txt !== nothing && return false\n    s = utf8towcs_buffer"),
        p("PLAT2-plwinexec-show-fail (KILL pl_win_exec: a bad show name starts nothing)",
          "    h = get_showCmd(ld, how)\n    h === nothing && return false\n    shell_failed",
          "    h = get_showCmd(ld, how)\n    h !== nothing && return false\n    shell_failed"),
        p("PLAT2-plwinexec-message (KILL pl_win_exec: the Windows message of the error)",
          "_shell_failed_text(ld, transcode(String, c), m)", '_shell_failed_text(ld, transcode(String, c), "")'),
        p("PLAT2-plwinexec-show (KILL pl_win_exec: the show command goes to win_exec)",
          "return win_exec(merge(w, (shell_failed=shell_failed,)), s, h)",
          "return win_exec(merge(w, (shell_failed=shell_failed,)), s, 0)"),
        # win_shell
        p("PLAT2-winshell-op-fail (KILL win_shell: an operation that is no text)",
          "otxt === nothing && return false", "otxt !== nothing && return false"),
        p("PLAT2-winshell-args-swapped (KILL win_shell: the operation, then the file)",
          "utf8towcs_buffer(text_string(otxt)), utf8towcs_buffer(text_string(ftxt)), h",
          "utf8towcs_buffer(text_string(ftxt)), utf8towcs_buffer(text_string(otxt)), h"),
        p("PLAT2-winshell-show-arg (KILL win_shell: the show command)",
          "utf8towcs_buffer(text_string(otxt)), utf8towcs_buffer(text_string(ftxt)), h",
          "utf8towcs_buffer(text_string(otxt)), utf8towcs_buffer(text_string(ftxt)), 0"),
        p("PLAT2-winshell-bound-lt (KILL win_shell: 32 is an error)", "if instance <= 32", "if instance < 32"),
        p("PLAT2-winshell-bound-33 (KILL win_shell: 33 is a success)", "if instance <= 32", "if instance <= 33"),
        p("PLAT2-winshell-row-flip (KILL win_shell: the row with that number)", "if eno == instance", "if eno != instance"),
        p("PLAT2-winshell-no-row (KILL win_shell: an answer with no row raises with no message)",
          '        PL_shell_failed_error(ld, "", file)\n', "        nothing\n"),
        # pl_win_module_file
        p("PLAT2-modulefile-text-fail (KILL pl_win_module_file: no text, no file)",
          "    bytes === nothing && return false\n    f = findExecutable", "    bytes !== nothing && return false\n    f = findExecutable"),
        p("PLAT2-modulefile-flip (KILL pl_win_module_file: a path was found)",
          "    if f !== nothing\n        return PL_unify_chars", "    if f === nothing\n        return PL_unify_chars"),
        p("PLAT2-modulefile-utf8 (KILL pl_win_module_file: the path is UTF-8)",
          "PL_ATOM | Int(REP_UTF8), -1, codeunits(f))", "PL_ATOM, -1, codeunits(f))"),
        # PL_win_message_proc
        p("PLAT2-msgproc-hwnd (KILL PL_win_message_proc: no window handle)",
          "if hwnd === nothing &&", "if hwnd !== nothing &&"),
        p("PLAT2-msgproc-message (KILL PL_win_message_proc: the WM_SIGNALLED message)",
          "message == wm_signalled &&", "message != wm_signalled &&"),
        p("PLAT2-msgproc-wparam (KILL PL_win_message_proc: wParam is 0)",
          "wParam == 0 &&", "wParam != 0 &&"),
        p("PLAT2-msgproc-signals (KILL PL_win_message_proc: a negative answer is an exception)",
          "handle_signals() < 0 && return PL_MSG_EXCEPTION_RAISED", "handle_signals() <= 0 && return PL_MSG_EXCEPTION_RAISED"),
        p("PLAT2-msgproc-handled (KILL PL_win_message_proc: a handled message)",
          "        return PL_MSG_HANDLED\n", "        return PL_MSG_IGNORED\n"),
        # DlState, load_library_search_flags
        p("PLAT2-searchflags-done (KILL load_library_search_flags: decided once)",
          "    if !st.done\n", "    if st.done\n"),
        p("PLAT2-searchflags-add-name (KILL load_library_search_flags: AddDllDirectory)",
          'get_proc_address("AddDllDirectory")', 'get_proc_address("AddDllDirectoryW")'),
        p("PLAT2-searchflags-remove-name (KILL load_library_search_flags: RemoveDllDirectory)",
          'get_proc_address("RemoveDllDirectory")', 'get_proc_address("RemoveDllDirectoryW")'),
        p("PLAT2-searchflags-or (KILL load_library_search_flags: both entry points)",
          '(st.f_AddDllDirectoryW = get_proc_address("AddDllDirectory")) != C_NULL &&',
          '(st.f_AddDllDirectoryW = get_proc_address("AddDllDirectory")) != C_NULL ||'),
        p("PLAT2-searchflags-done-set (KILL load_library_search_flags: done is recorded)",
          "        st.done = true", "        st.done = false"),
        # strip_win_prefix, _wcsncmp_eq
        p("PLAT2-strip-unc-literal (KILL strip_win_prefix: the UNC prefix)",
          r'_wcsncmp_eq(buf, "\\\\?\\UNC\\")', r'_wcsncmp_eq(buf, "\\\\?\\UNC")'),
        p("PLAT2-strip-unc-start (KILL strip_win_prefix: the UNC path starts at 7)",
          "return 7 ", "return 8 "),
        p("PLAT2-strip-long-start (KILL strip_win_prefix: the long path starts at 5)",
          r'_wcsncmp_eq(buf, "\\\\?\\") && return 5', r'_wcsncmp_eq(buf, "\\\\?\\") && return 4'),
        p("PLAT2-strip-none (KILL strip_win_prefix: no prefix starts at 1)",
          "    return 1\nend", "    return 2\nend"),
        p("PLAT2-wcsncmp-short (KILL _wcsncmp_eq: a short buffer reads as NUL)",
          "bi = i <= length(buf) ? buf[i] : UInt16(0)", "bi = i < length(buf) ? buf[i] : UInt16(0)"),
        p("PLAT2-wcsncmp-compare (KILL _wcsncmp_eq: every unit equals)",
          "bi == UInt16(c) || return false", "bi == UInt16(c) && return false"),
        # win_add_dll_directory
        p("PLAT2-adddll-no-wide (KILL win_add_dll_directory: a name with no wide form)",
          'dirw === nothing && return PL_representation_error(ld, "file_name")',
          'dirw !== nothing && return PL_representation_error(ld, "file_name")'),
        p("PLAT2-adddll-flags-flip (KILL win_add_dll_directory: a system with the search flags)",
          "if load_library_search_flags(st, w.get_proc_address) != 0", "if load_library_search_flags(st, w.get_proc_address) == 0"),
        p("PLAT2-adddll-start (KILL win_add_dll_directory: the prefix is stripped)",
          "start = strip_win_prefix(dirw)", "start = 1"),
        p("PLAT2-adddll-cookie-flip (KILL win_add_dll_directory: a cookie is the answer)",
          '            if cookie !== nothing\n                return PL_unify_pointer', '            if cookie === nothing\n                return PL_unify_pointer'),
        p("PLAT2-adddll-cookie (KILL win_add_dll_directory: the cookie is unified)",
          'PL_unify_pointer(ld, A2, Int(cookie))', 'PL_unify_pointer(ld, A2, Int(cookie) + 1)'),
        p("PLAT2-adddll-notfound (KILL win_add_dll_directory: ERROR_FILE_NOT_FOUND is existence_error)",
          "if eno == ERROR_FILE_NOT_FOUND", "if eno == ERROR_PATH_NOT_FOUND"),
        p("PLAT2-adddll-invalid (KILL win_add_dll_directory: ERROR_INVALID_PARAMETER is domain_error)",
          "elseif eno == ERROR_INVALID_PARAMETER", "elseif eno == ERROR_BAD_FORMAT"),
        p("PLAT2-adddll-system-id (KILL win_add_dll_directory: the message of that error number)",
          "w.win_error_no(eno)", "w.win_error_no(0)"),
        # win_remove_dll_directory
        p("PLAT2-removedll-entry-flip (KILL win_remove_dll_directory: the entry point is there)",
          "if st.f_RemoveDllDirectory != C_NULL", "if st.f_RemoveDllDirectory == C_NULL"),
        p("PLAT2-removedll-result (KILL win_remove_dll_directory: a true answer succeeds)",
          "w.remove_dll_directory(st.f_RemoveDllDirectory, icookie) && return true",
          "!w.remove_dll_directory(st.f_RemoveDllDirectory, icookie) && return true"),
        p("PLAT2-removedll-error-text (KILL win_remove_dll_directory: the Windows message)",
          'w.win_error(), ERR_SYSCALL, "RemoveDllDirectory()", 0', '"", ERR_SYSCALL, "RemoveDllDirectory()", 0'),
        # is_windows_abs_path
        p("PLAT2-abspath-colon (KILL is_windows_abs_path: the colon)",
          "_wide_at(path, 2) == UInt16(':')", "_wide_at(path, 2) == UInt16(';')"),
        p("PLAT2-abspath-ascii (KILL is_windows_abs_path: the drive letter is below 0x80)",
          "_wide_at(path, 1) < 0x80", "_wide_at(path, 1) <= 0x80"),
        p("PLAT2-abspath-letter (KILL is_windows_abs_path: the drive is a letter)",
          " &&\n        isletter(Char(_wide_at(path, 1)))", ""),
        p("PLAT2-abspath-unc-second (KILL is_windows_abs_path: the second backslash)",
          r"_wide_at(path, 1) == UInt16('\\') && _wide_at(path, 2) == UInt16('\\')", r"_wide_at(path, 1) == UInt16('\\') && _wide_at(path, 3) == UInt16('\\')"),
        # PL_dlopen
        p("PLAT2-dlopen-flags-init (KILL PL_dlopen: no flags for a relative name)",
          "    llflags = UInt32(0)\n", "    llflags = UInt32(1)\n"),
        p("PLAT2-dlopen-separator-and (KILL PL_dlopen: a slash or a backslash)",
          "if '/' in file || '\\\\' in file", "if '/' in file && '\\\\' in file"),
        p("PLAT2-dlopen-no-wide (KILL PL_dlopen: a path with no wide form)",
          "        if wfile === nothing\n", "        if wfile !== nothing\n"),
        p("PLAT2-dlopen-prefix (KILL PL_dlopen: the prefix is stripped)",
          "load_path = wfile[strip_win_prefix(wfile):end]", "load_path = wfile"),
        p("PLAT2-dlopen-bound-gt (KILL PL_dlopen: the room of a bare name)",
          "if length(buf) + 2 >= WIN_PATH_MAX - 1", "if length(buf) + 2 > WIN_PATH_MAX - 1"),
        p("PLAT2-dlopen-bound-minus2 (KILL PL_dlopen: the room of a bare name)",
          "if length(buf) + 2 >= WIN_PATH_MAX - 1", "if length(buf) + 2 >= WIN_PATH_MAX - 2"),
        p("PLAT2-dlopen-abs-flip (KILL PL_dlopen: the search flags only for an absolute path)",
          "if is_windows_abs_path(load_path)", "if !is_windows_abs_path(load_path)"),
        p("PLAT2-dlopen-load-flags (KILL PL_dlopen: the flags go to LoadLibraryExW)",
          "h = w.load_library_ex(load_path, llflags)", "h = w.load_library_ex(load_path, UInt32(0))"),
        p("PLAT2-dlopen-ok-flip (KILL PL_dlopen: a handle is the answer)",
          '    if h !== nothing\n        st.dlmsg = "No Error"', '    if h === nothing\n        st.dlmsg = "No Error"'),
        # PL_dlerror, PL_dlsym, PL_dlclose
        p("PLAT2-dlerror (KILL PL_dlerror: the last message)", "PL_dlerror(st::DlState)::String = st.dlmsg", 'PL_dlerror(st::DlState)::String = ""'),
        p("PLAT2-dlsym-flip (KILL PL_dlsym: an address is the answer)",
          '    if addr !== nothing\n        st.dlmsg = "No Error"', '    if addr === nothing\n        st.dlmsg = "No Error"'),
        p("PLAT2-dlsym-error-message (KILL PL_dlsym: the Windows message of a failure)",
          "    st.dlmsg = win_error()", '    st.dlmsg = ""'),
        p("PLAT2-dlclose-call (KILL PL_dlclose: the library is freed)", "    free_library(handle)\n", "    nothing\n"),
        # win_process_modules (no loop condition, no `cb` comparison)
        p("PLAT2-procmod-first-size (KILL win_process_modules: the first buffer holds 100 handles)",
          "cb = 100 * HMODULE_SIZE", "cb = 99 * HMODULE_SIZE"),
        p("PLAT2-procmod-grow (KILL win_process_modules: the buffer is made as large as needed)",
          "                cb = lpcbNeeded ", "                cb = lpcbNeeded + HMODULE_SIZE "),
        p("PLAT2-procmod-count (KILL win_process_modules: needed / sizeof(HMODULE) modules)",
          "for i in 1:(lpcbNeeded ÷ HMODULE_SIZE)", "for i in 1:(lpcbNeeded ÷ HMODULE_SIZE - 1)"),
        p("PLAT2-procmod-name-flip (KILL win_process_modules: a module with no name is skipped)",
          "                    if name !== nothing\n", "                    if name === nothing\n"),
        p("PLAT2-procmod-canonical-fail (KILL win_process_modules: a name that cannot be made canonical)",
          "pname = name_utf8 === nothing ? nothing : w.prolog_path(name_utf8)", 'pname = name_utf8 === nothing ? "" : w.prolog_path(name_utf8)'),
        p("PLAT2-procmod-unify-or (KILL win_process_modules: the list cell AND the atom)",
          "if !PL_unify_list(ld, tail, head, tail) ||", "if !PL_unify_list(ld, tail, head, tail) &&"),
        p("PLAT2-procmod-representation (KILL win_process_modules: representation_error(max_path_length))",
          'PL_representation_error(ld, "max_path_length")', 'PL_representation_error(ld, "max_path")'),
        # c99_snprintf
        p("PLAT2-snprintf-room (KILL c99_snprintf: one less than count)",
          "ret = vsnprintf(buffer, count - 1, fmt, args...)", "ret = vsnprintf(buffer, count, fmt, args...)"),
        p("PLAT2-snprintf-negative (KILL c99_snprintf: a negative answer overflows)",
          "if ret < 0 || ret >= count - 1", "if ret <= 0 || ret >= count - 1"),
        p("PLAT2-snprintf-full (KILL c99_snprintf: count - 1 characters overflow)",
          "if ret < 0 || ret >= count - 1", "if ret < 0 || ret > count - 1"),
        p("PLAT2-snprintf-answer (KILL c99_snprintf: the answer on overflow is count)",
          "        ret = count\n", "        ret = count - 1\n"),
        p("PLAT2-snprintf-nul (KILL c99_snprintf: the last byte is 0)",
          "buffer[count] = 0x00", "buffer[count - 1] = 0x00"),
        # unify_csidl_path
        p("PLAT2-csidl-arg (KILL unify_csidl_path: the folder asked for)",
          "buf = w.get_special_folder_path(csidl)", "buf = w.get_special_folder_path(csidl + 1)"),
        p("PLAT2-csidl-flip (KILL unify_csidl_path: a path was had)",
          "    if buf !== nothing\n        for i in eachindex(buf)", "    if buf === nothing\n        for i in eachindex(buf)"),
        p("PLAT2-csidl-stop-at-nul (KILL unify_csidl_path: the conversion stops at the NUL)",
          "            buf[i] == 0 && break\n", "            buf[i] == 0 && continue\n",
          "src/pl-nt.jl:unify_csidl_path (pl-nt.c:1202): the text unified is read up to the first NUL (`_utf16_code_points(buf, -1)`), "
          "so converting the units after it changes nothing a caller can see"),
        p("PLAT2-csidl-slash (KILL unify_csidl_path: backslash becomes slash)",
          "buf[i] = UInt16('/')", "buf[i] = UInt16('_')"),
        p("PLAT2-csidl-text (KILL unify_csidl_path: the path up to its NUL)",
          "_utf16_code_points(buf, -1))", "_utf16_code_points(buf, 1))"),
        p("PLAT2-csidl-error-text (KILL unify_csidl_path: the Windows message)",
          'w.win_error(), ERR_SYSCALL, "SHGetSpecialFolderPath", 0', '"", ERR_SYSCALL, "SHGetSpecialFolderPath", 0'),
        # win_folder (the generating loop is not mutated)
        p("PLAT2-folder-first-n (KILL win_folder: the first call starts at row 0)",
          "    n = 0\n    if call == FRG_FIRST_CALL", "    n = 1\n    if call == FRG_FIRST_CALL"),
        p("PLAT2-folder-var-flip (KILL win_folder: an unbound name enumerates)",
          "if PL_is_variable(ld, A1)", "if !PL_is_variable(ld, A1)"),
        p("PLAT2-folder-name-fail (KILL win_folder: no text, no folder)",
          "bytes === nothing && return FFALSE", "bytes !== nothing && return FFALSE"),
        p("PLAT2-folder-domain (KILL win_folder: domain_error(win_folder, Name))",
          "mk_sym(T, :win_folder), A1)", "mk_sym(T, :win_folders), A1)"),
        p("PLAT2-folder-redo-flip (KILL win_folder: a redo continues)", "elseif call == FRG_REDO", "elseif call == FRG_CUTTED"),
        p("PLAT2-folder-redo-index (KILL win_folder: a redo continues after the last row)", "n = state + 1", "n = state"),
        p("PLAT2-folder-cut (KILL win_folder: the cut succeeds)",
          "        return FTRUE                                    # default: succeed", "        return FFALSE                                   # default: succeed"),
        p("PLAT2-folder-exception-kept (KILL win_folder: the exception of a skipped row does not stay)",
          "            PL_clear_exception(ld)\n        end\n        PL_rewind_foreign_frame(ld, fid)",
          "            nothing\n        end\n        PL_rewind_foreign_frame(ld, fid)"),
        # reg_open_key (the scanner loops are not mutated)
        p("PLAT2-reg-start-root (KILL reg_open_key: the start is HKEY_CURRENT_USER)",
          "    key = :HKEY_CURRENT_USER\n    chars = collect(which)", "    key = :HKEY_LOCAL_MACHINE\n    chars = collect(which)"),
        p("PLAT2-reg-classes-key (KILL reg_open_key: HKEY_CLASSES_ROOT is that root)",
          "            key = :HKEY_CLASSES_ROOT\n", "            key = :HKEY_USERS\n"),
        p("PLAT2-reg-machine-key (KILL reg_open_key: HKEY_LOCAL_MACHINE is that root)",
          "            key = :HKEY_LOCAL_MACHINE\n            continue", "            key = :HKEY_CURRENT_USER\n            continue"),
        p("PLAT2-reg-open-close (KILL reg_open_key: the parent is closed after the child is opened)",
          "            w.close_key(key)\n            key = tmp", "            key = tmp"),
        p("PLAT2-reg-create-flag (KILL reg_open_key: a missing key without create is nothing)",
          "create || return nothing", "create && return nothing"),
        p("PLAT2-reg-create-close (KILL reg_open_key: the parent is closed after a creation)",
          "        w.close_key(key)\n        if tmp !== nothing\n            key = tmp", "        if tmp !== nothing\n            key = tmp"),
        p("PLAT2-reg-create-fail (KILL reg_open_key: a creation that fails is nothing)",
          "        else\n            return nothing\n        end\n    end\n\n    return key", "        else\n            return key\n        end\n    end\n\n    return key"),
        p("PLAT2-reg-result (KILL reg_open_key: the key at the end)",
          "    end\n\n    return key\nend", "    end\n\n    return nothing\nend"),
        # win_registry_get_value
        p("PLAT2-regget-key-fail (KILL win_registry_get_value: no key text, no value)",
          "ktxt === nothing && return false", "ktxt !== nothing && return false"),
        p("PLAT2-regget-name-flags (KILL win_registry_get_value: the name carries no CVT_EXCEPTION, as pl-nt.c:1350)",
          "ntxt = PL_get_text(ld, Name, CVT_ATOM | CVT_ATOM)", "ntxt = PL_get_text(ld, Name, CVT_ATOM | CVT_EXCEPTION)"),
        p("PLAT2-regget-name (KILL win_registry_get_value: the name is handed on as UTF-16)",
          "name = utf8towcs_buffer(text_string(ntxt))", 'name = utf8towcs_buffer(text_string(ntxt) * "x")'),
        p("PLAT2-regget-no-key (KILL win_registry_get_value: existence_error(key, Key))",
          'key === nothing && return PL_existence_error(ld, "key", Key)', 'key !== nothing && return PL_existence_error(ld, "key", Key)'),
        p("PLAT2-regget-string-length (KILL win_registry_get_value: len / sizeof(wchar_t) - 1 units)",
          "len ÷ 2 - 1", "len ÷ 2"),
        p("PLAT2-regget-dword-signed (KILL win_registry_get_value: the DWORD is unsigned)",
          "PL_unify_integer(ld, Value, Int(data))", "PL_unify_integer(ld, Value, Int(reinterpret(Int32, data)))"),
        p("PLAT2-regget-other-result (KILL win_registry_get_value: another type fails)",
          '$(rtype)"\n            )\n            return false', '$(rtype)"\n            )\n            return true'),
        # setStacksFromKey, getDefaultsFromRegistry
        p("PLAT2-stacks-room (KILL setStacksFromKey: the first room is 128 bytes)",
          "    len = 128 ", "    len = 64 "),
        p("PLAT2-stacks-name (KILL setStacksFromKey: the value stackLimit)",
          '("stackLimit", :stack_limit)', '("stackLimits", :stack_limit)'),
        p("PLAT2-stacks-len (KILL setStacksFromKey: the length of the last answer is the room of the next)",
          "            len = r[3]\n", "            len = len\n"),
        p("PLAT2-stacks-type (KILL setStacksFromKey: only a DWORD is taken)",
          "if r[1] == REG_DWORD\n", "if r[1] == REG_SZ\n"),
        p("PLAT2-defaults-machine-path (KILL getDefaultsFromRegistry: the machine key)",
          '"HKEY_LOCAL_MACHINE/Software/SWI/Prolog"', '"HKEY_LOCAL_MACHINE/Software/SWI/Prologs"'),
        p("PLAT2-defaults-user-path (KILL getDefaultsFromRegistry: the user key)",
          '"HKEY_CURRENT_USER/Software/SWI/Prolog"', '"HKEY_CURRENT_USER/Software/SWI/Prologs"'),
        p("PLAT2-defaults-machine-close (KILL getDefaultsFromRegistry: the machine key is closed)",
          "        setStacksFromKey(w, key, defaults)\n        w.close_key(key)\n    end\n    key = reg_open_key(w, \"HKEY_CURRENT_USER",
          "        setStacksFromKey(w, key, defaults)\n    end\n    key = reg_open_key(w, \"HKEY_CURRENT_USER"),
        # PL_w32_running_under_wine
        p("PLAT2-wine-module (KILL PL_w32_running_under_wine: ntdll.dll)",
          'w.get_module_handle("ntdll.dll")', 'w.get_module_handle("ntdll")'),
        p("PLAT2-wine-no-module (KILL PL_w32_running_under_wine: no ntdll, no Wine)",
          "if hntdll === nothing", "if hntdll !== nothing"),
        p("PLAT2-wine-entry (KILL PL_w32_running_under_wine: wine_get_version)",
          'w.get_proc_address(hntdll, "wine_get_version")', 'w.get_proc_address(hntdll, "wine_version")'),
        # langid_num
        p("PLAT2-langid-start (KILL langid_num: the sum starts at 0)", "v = Int32(0)", "v = Int32(1)"),
        p("PLAT2-langid-stop (KILL langid_num: the NUL ends the string)", "c == 0 && break", "c == 0 && continue"),
        p("PLAT2-langid-shift (KILL langid_num: one digit is 4 bits)", "v = v << 4", "v = v << 3"),
        p("PLAT2-langid-upper-f (KILL langid_num: the letter F)", "c <= UInt16('F')", "c < UInt16('F')"),
        p("PLAT2-langid-lower-a (KILL langid_num: the letter a)", "c >= UInt16('a')", "c > UInt16('a')"),
        p("PLAT2-langid-width (KILL langid_num: the int is 32 bits)", "return Int(v)", "return Int(reinterpret(UInt32, v))"),
        # win_get_user_preferred_ui_languages
        p("PLAT2-uilang-atom-flip (KILL win_get_user_preferred_ui_languages: a term that is an atom)",
          "if a !== nothing && isTextAtom(a)", "if a === nothing && isTextAtom(a)"),
        p("PLAT2-uilang-id-flag (KILL win_get_user_preferred_ui_languages: id asks MUI_LANGUAGE_ID)",
          "flags = MUI_LANGUAGE_ID", "flags = MUI_LANGUAGE_NAME"),
        p("PLAT2-uilang-name-flag (KILL win_get_user_preferred_ui_languages: name asks MUI_LANGUAGE_NAME)",
          "flags = MUI_LANGUAGE_NAME\n        else", "flags = MUI_LANGUAGE_ID\n        else"),
        p("PLAT2-uilang-domain (KILL win_get_user_preferred_ui_languages: domain_error(format, Format))",
          'PL_domain_error(ld, "format", A1)', 'PL_domain_error(ld, "formats", A1)'),
        p("PLAT2-uilang-size-fail (KILL win_get_user_preferred_ui_languages: no size, no languages)",
          "sz === nothing && return false", "sz !== nothing && return false"),
        p("PLAT2-uilang-id-value (KILL win_get_user_preferred_ui_languages: an id is langid_num)",
          "rc = PL_unify_integer(ld, head, langid_num(str))", "rc = PL_unify_integer(ld, head, langid_num(str) + 1)"),
    ]


# The cut (256 rows at most per battery): the 16 SHELL rows, 33 FOLDER rows and 14 SHOW rows above are all generated, and the lists
# below keep one row of each KIND (a text row of SHELL_ERRORS, the shape of a FOLDER_IDS row, a SHOW_TYPES row); the numbering of
# the ids is the generator's. The two rows that pl-nt.c can not reach (11 and 14) are kept, as `equivalent=`.
SHELL_ROWS = [r for k, r in enumerate(SHELL_ROWS) if k in (0, 1, 2, 4, 7, 9, 10, 13, 15)]
FOLDER_ROWS = [r for k, r in enumerate(FOLDER_ROWS) if k in (0, 7, 11, 17, 20, 32)]
SHOW_ROWS = [r for k, r in enumerate(SHOW_ROWS) if k in (0, 4, 12, 13)]

MUTANTS = CONSTS + SHELL_ROWS + FOLDER_ROWS + SHOW_ROWS + names()
