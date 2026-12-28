# UPSTREAM: swipl-devel src/pl-nt.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-ext.c @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1995-2024, University of Amsterdam
# COPYRIGHT: CWI, Amsterdam
# Also (pl-ext.c): Copyright (c)  1985-2024, University of Amsterdam, VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# The Windows side of pl-nt.c (S13WIN1): the callables src/pl-nt.jl takes as `w`, as calls of src/os/windows/win32_nt.jl, gathered by
# `nt_win32(ld)`; the process statics; the entry points without a seam (the names other files of a Windows build call); and the
# predicates, `BeginPredDefs(win)` (pl-nt.c:1533-1542) and the two rows of `foreigns` (pl-ext.c:102-105). All but `_nt_hkey` and
# `_nt_reg_value` is behind `Sys.iswindows()`.
# UNVERIFIED: written without a Windows machine.

# ORIGINAL (S13WIN1): the four roots `reg_open_key` (src/pl-nt.jl) names by symbols; a key that was opened is its own handle.
"The `HKEY` of a key of `reg_open_key`: a root by its name, or the handle itself."
function _nt_hkey(k::Symbol)::Ptr{Cvoid}
    k === :HKEY_CLASSES_ROOT && return HKEY_CLASSES_ROOT
    k === :HKEY_CURRENT_USER && return HKEY_CURRENT_USER
    k === :HKEY_LOCAL_MACHINE && return HKEY_LOCAL_MACHINE
    k === :HKEY_USERS && return HKEY_USERS
    throw(ArgumentError("no registry root $k"))
end
_nt_hkey(k::Ptr{Cvoid})::Ptr{Cvoid} = k

# ORIGINAL (S13WIN1): the member of `union { BYTE bytes[]; DWORD dword; wchar_t wstr[]; }` pl-nt.c reads for a value of `type`.
"The registry data `data` of `type` as `win_registry_get_value` reads it: the DWORD of a `REG_DWORD`, else the UTF-16 units."
_nt_reg_value(type::Int, data::Vector{UInt8}, len::Int)::Union{Int, Vector{UInt16}} =
    type == REG_DWORD ? Int(_win32_dword(data)) : _win32_units(data, len)

if Sys.iswindows()
    # ORIGINAL (S13WIN1): the statics of pl-nt.c, one per process as upstream's are.
    "The statics `lang` and `lang_initialised` of `WinErrorNo` (pl-nt.c)."
    const NT_LANG = WinErrorLang()
    "The statics of the dlopen emulation (pl-nt.c)."
    const NT_DL = DlState()

    "`FormatMessage` for `WinErrorNo`: the message as text, or `nothing`."
    function nt_format_message(id::Int, lang::UInt16)::Union{Nothing, String}
        msg = win32_format_message_a(id, lang)
        return msg === nothing ? nothing : _win32_latin1(msg)
    end

    "The message of the last Windows error (pl-nt.c)."
    WinError()::String = WinError(NT_LANG, nt_format_message, win32_get_last_error)

    "The entry point `name` of kernel32, C_NULL when it has none."
    function nt_kernel32_address(name::String)::Ptr{Cvoid}
        kernel = win32_get_module_handle("kernel32.dll")
        return kernel === nothing ? C_NULL : win32_get_proc_address(kernel, name)
    end

    "The entry point `name` of the module `hmod`, or `nothing`."
    function nt_proc_address(hmod::Ptr{Cvoid}, name::String)::Union{Nothing, Ptr{Cvoid}}
        p = win32_get_proc_address(hmod, name)
        return p == C_NULL ? nothing : p
    end

    "`_xos_os_filenameW(name, buf, PATH_MAX)`."
    nt_os_filename_w(name::String)::Union{Nothing, Vector{UInt16}} =
        _xos_os_filenameW(XOS, xos_win32(), Vector{UInt8}(codeunits(name)), WIN_PATH_MAX)

    "`_xos_long_file_name_toA(name, buf, PATH_MAX)`."
    function nt_long_file_name(name::Vector{UInt16})::Union{Nothing, String}
        b = _xos_long_file_name_toA(XOS, xos_win32(), name, WIN_PATH_MAX)
        return b === nothing ? nothing : String(b)
    end

    "`_xos_canonical_filenameW(name, buf, PATH_MAX*2)`."
    function nt_canonical_filename(name::Vector{UInt16})::Union{Nothing, String}
        b = _xos_canonical_filenameW(XOS, name, 2 * WIN_PATH_MAX)
        return b === nothing ? nothing : String(b)
    end

    # ORIGINAL (S13WIN1): the calls of the registry functions of src/pl-nt.jl.
    "The Win32 calls of `reg_open_key`, `win_registry_get_value` and `getDefaultsFromRegistry` (pl-nt.c)."
    const NT_REGISTRY = (
        open_key=(key, name) -> win32_reg_open_key_w(_nt_hkey(key), _win32_w(name)),
        create_key=(key, name) -> win32_reg_create_key_w(_nt_hkey(key), _win32_w(name)),
        close_key=key -> win32_reg_close_key(_nt_hkey(key)),
        reg_query_value=(key, name, maxlen) -> begin
            r = win32_reg_query_value_w(_nt_hkey(key), name, maxlen)
            r === nothing ? nothing : (r[1], _nt_reg_value(r[1], r[2], r[3]), r[3])
        end,
        query_value=(key, name, len) -> begin
            rval, type, data, n = win32_reg_query_value_a(
                _nt_hkey(key), Vector{UInt8}(codeunits(name)), len
            )
            rval == 0 ? (type, _win32_dword(data), n) : nothing
        end
    )

    # ORIGINAL (S13WIN1): the calls of `findExecutable` and `findModulePath`.
    "The Win32 calls that find a module of the process (pl-nt.c)."
    const NT_MODULES = (
        get_module_handle=win32_get_module_handle,
        get_module_file_name=win32_get_module_file_name,
        long_file_name=nt_long_file_name,
        prolog_path=PrologPath_xos
    )

    # ORIGINAL (S13WIN1): the calls of `Pause_nt`. Without an engine `PL_exception(0)` and `PL_handle_signals()` answer 0 upstream.
    "The Win32 calls of `Pause` for the engine `ld`, or for a thread without one (pl-nt.c)."
    nt_pause_win32(ld::Union{Nothing, PL_local_data}) = (
        switch_to_thread=win32_switch_to_thread,
        create_waitable_timer=win32_create_waitable_timer,
        set_waitable_timer=win32_set_waitable_timer,
        msg_wait=win32_msg_wait,
        pump_messages=() ->
            win32_pump_messages(() -> ld !== nothing && PL_exception(ld, 0) != 0),
        close_handle=win32_close_handle,
        sleep_ms=win32_sleep_ms,
        handle_signals=() -> ld === nothing ? 0 : PL_handle_signals(ld)
    )

    # PORT: pl-nt.c have_console
    "Whether the process has a console window, so a child can share it (pl-nt.c)."
    have_console()::Bool = win32_get_console_window() != C_NULL

    # PORT: pl-nt.c CpuCount as CpuCount_nt
    "The number of processors (pl-nt.c)."
    CpuCount_nt()::Int = win32_number_of_processors()

    # ORIGINAL (S13WIN1): the calls of process creation (`win_exec`, `System`, `Swinpseudoconsole_attributes`).
    "The Win32 calls that start a process for the engine `ld` (pl-nt.c)."
    nt_process_win32(ld::PL_local_data) = (
        user_input=Suser_input(ld),
        user_output=Suser_output(ld),
        user_error=Suser_error(ld),
        swinhandle=Swinhandle,
        swinpseudoconsole=s -> begin
            hpc = Swinpseudoconsole(s)
            hpc == C_NULL ? nothing : hpc
        end,
        swinrelease_pseudoconsole=Swinrelease_pseudoconsole,
        have_console=have_console,
        flush=s -> s === nothing ? 0 : Sflush(s),
        set_handle_inherit=h -> win32_set_handle_information(
            h, WIN32_HANDLE_FLAG_INHERIT, WIN32_HANDLE_FLAG_INHERIT
        ),
        attribute_list_size=win32_attribute_list_size,
        malloc=PL_malloc,
        free=PL_free,
        init_attribute_list=win32_init_attribute_list,
        update_pseudoconsole=win32_update_pseudoconsole,
        delete_attribute_list=win32_delete_attribute_list,
        sizeof_startupinfo=WIN32_SIZEOF_STARTUPINFOW,
        sizeof_startupinfoex=WIN32_SIZEOF_STARTUPINFOEXW,
        create_process=win32_create_process,
        close_handle=win32_close_handle,
        set_console_ctrl_handler=add -> win32_set_console_ctrl_handler(C_NULL, add),
        msg_wait=win32_msg_wait,
        pump_messages=() -> win32_pump_messages(() -> false),     # `System` has no exception test in its loop
        get_exit_code=win32_get_exit_code,
        win_error=WinError,
        shell_failed=(command, msg) -> _shell_failed_text(ld, command, msg)
    )

    # ORIGINAL (S13WIN1): the callables of the predicates and of `PlMessage`; `PL_current_prolog_flag(ATOM_hwnd, PL_INTEGER, &hwndi)`.
    "The Win32 calls of pl-nt.c for the engine `ld`: every field src/pl-nt.jl reads from its `w`."
    function nt_win32(ld::PL_local_data{T}) where {T}
        hwnd_flag =
            () -> begin
                v = PL_current_prolog_flag(_query_gd(ld), mk_sym(T, :hwnd), :integer)
                v isa Int64 ? Int(v) : nothing
            end
        return merge(
            nt_pause_win32(ld),
            NT_MODULES,
            NT_REGISTRY,
            nt_process_win32(ld),
            (
                get_std_handle=() -> begin
                    h = win32_get_std_handle(WIN32_STD_OUTPUT_HANDLE)
                    h == NT_INVALID_HANDLE_VALUE ? nothing : h
                end,
                get_console_mode=h -> win32_get_console_mode(h) !== nothing,
                write_error=text -> Sfputs(text, Serror(ld)),
                hwnd_flag=hwnd_flag,
                message_box=win32_message_box,
                shell_execute=win32_shell_execute,
                os_filename_w=nt_os_filename_w,
                get_proc_address=nt_kernel32_address,
                add_dll_directory=win32_add_dll_directory,
                remove_dll_directory=win32_remove_dll_directory,
                load_library_ex=win32_load_library_ex,
                get_last_error=win32_get_last_error,
                win_error_no=id -> WinErrorNo(NT_LANG, nt_format_message, id),
                get_current_process=win32_get_current_process,
                enum_process_modules=win32_enum_process_modules,
                get_module_file_name_w=win32_get_module_file_name,
                canonical_filename=nt_canonical_filename,
                get_special_folder_path=win32_get_special_folder_path,
                ui_languages_size=win32_ui_languages_size,
                ui_languages=win32_ui_languages
            )
        )
    end

    # ── the entry points other files of a Windows build call ───────────────────

    # ORIGINAL (S13WIN1): `GD->os.gui_app`, 0 until an embedding sets it through `PL_action(PL_ACTION_GUIAPP, ...)` (pl-fli.c:5988).
    "Whether the process has a console (pl-nt.c)."
    hasConsole(ld::PL_local_data)::Bool = hasConsole(
        _query_gd(ld).os_gui_app != 0, nt_win32(ld).get_std_handle,
        h -> win32_get_console_mode(h) !== nothing
    )

    "Whether the console behind the stream `input` has input events pending (pl-nt.c)."
    win_input_ready(input::IOSTREAM)::Bool = win_input_ready(
        input,
        s -> begin
            h = Swinhandle(s)
            h == C_NULL ? nothing : h
        end,
        win32_wait_for_single_object, win32_console_input_events
    )

    "Show `msg` on standard error or, for a gui application, in a message box (pl-nt.c)."
    PlMessage(ld::PL_local_data, msg::String)::Nothing =
        PlMessage(_query_gd(ld).os_gui_app != 0, nt_win32(ld), msg)

    "Sleep `t` seconds, the messages of the thread served (pl-nt.c)."
    Pause_nt(ld::Union{Nothing, PL_local_data}, t::Float64)::Bool =
        Pause_nt(nt_pause_win32(ld), t)

    "Set the size of the open file `fileno`: `(0, 0)`, or -1 and the error number (pl-nt.c)."
    ftruncate_nt(fileno::Int, length::Int)::Tuple{Int, Int} =
        ftruncate_nt(crt_chsize_s, fileno, length)

    "The CPU seconds of the process (pl-nt.c)."
    CpuTime_nt(which::Int)::Float64 = CpuTime_nt(win32_get_process_times, which)

    "Set the flag `cpu_count` (pl-nt.c)."
    setOSPrologFlags_nt(gd::PL_global_data)::Nothing = setOSPrologFlags_nt(
        (name, value) -> setPrologFlag(gd, name, FT_INTEGER, Int(value)), CpuCount_nt
    )

    "The Prolog path of the executable, or of the module `module_` (pl-nt.c)."
    findExecutable_nt(module_::Union{Nothing, String})::Union{Nothing, String} =
        findExecutable(NT_MODULES, module_)

    "The Prolog path of the loaded module `module_` (pl-nt.c)."
    findModulePath(module_::String)::Union{Nothing, String} =
        findModulePath(NT_MODULES, module_)

    "Run `command` and wait for it: its exit code, -1 when it cannot be started (pl-nt.c)."
    System_nt(ld::PL_local_data, command::String)::Int =
        System_nt(nt_process_win32(ld), command)

    "Read the stack defaults of the registry into `defaults` (pl-nt.c)."
    getDefaultsFromRegistry(defaults::SystemDefaults)::Nothing =
        getDefaultsFromRegistry(NT_REGISTRY, defaults)

    "The version of Wine the process runs under, or `nothing` (pl-nt.c)."
    PL_w32_running_under_wine()::Union{Nothing, String} = PL_w32_running_under_wine(
        (
        get_module_handle=win32_get_module_handle,
        get_proc_address=(hmod, name) -> begin
            p = nt_proc_address(hmod, name)
            p === nothing ? nothing : () -> unsafe_string(ccall(p, Cstring, ()))
        end
    )
    )

    # ORIGINAL (S13WIN1): the calls of `PL_dlopen`.
    const NT_DLOPEN = (
        os_filename_w=nt_os_filename_w,
        get_proc_address=nt_kernel32_address,
        load_library_ex=win32_load_library_ex,
        win_error=WinError
    )

    # these four take the place of pl-load.jl's (upstream's EMULATE_DLOPEN); a NULL answer is `C_NULL`, as there
    "Load the library `file`; `C_NULL` when it cannot be (pl-nt.c)."
    PL_dlopen(file::String, flags::Int)::Ptr{Cvoid} =
        something(PL_dlopen(NT_DL, NT_DLOPEN, file, flags), C_NULL)
    "The message of the last `PL_dlopen` or `PL_dlsym` (pl-nt.c)."
    PL_dlerror()::String = PL_dlerror(NT_DL)
    "The address of `symbol` in the library `handle`; `C_NULL` when there is none (pl-nt.c)."
    PL_dlsym(handle::Ptr{Cvoid}, symbol::String)::Ptr{Cvoid} =
        something(PL_dlsym(NT_DL, nt_proc_address, WinError, handle, symbol), C_NULL)
    "Free the library `handle` (pl-nt.c)."
    PL_dlclose(handle::Ptr{Cvoid})::Int = PL_dlclose(win32_free_library, handle)

    # ── the predicates ─────────────────────────────────────────

    # PORT: pl-nt.c win_shell2 as pl_win_shell2_va
    # (PRED_IMPL("win_shell", 2, win_shell2, 0))
    "`win_shell(+Operation, +File)` (pl-nt.c)."
    function pl_win_shell2_va(
        ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
    )::foreign_t where {T}
        return win_shell(ld, nt_win32(ld), PL__t0, PL__t0 + 1, 0) ? FTRUE : FFALSE
    end

    # PORT: pl-nt.c win_shell3 as pl_win_shell3_va
    # (PRED_IMPL("win_shell", 3, win_shell3, 0))
    "`win_shell(+Operation, +File, +Show)` (pl-nt.c)."
    function pl_win_shell3_va(
        ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
    )::foreign_t where {T}
        return win_shell(ld, nt_win32(ld), PL__t0, PL__t0 + 1, PL__t0 + 2) ? FTRUE : FFALSE
    end

    "`win_registry_get_value(+Key, +Name, -Value)` (pl-nt.c)."
    function pl_win_registry_get_value3_va(
        ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
    )::foreign_t where {T}
        rc = win_registry_get_value(ld, NT_REGISTRY, PL__t0, PL__t0 + 1, PL__t0 + 2)
        return rc ? FTRUE : FFALSE
    end

    "`win_folder(?Name, -Path)` (pl-nt.c)."
    function pl_win_folder2_va(
        ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
    )::foreign_t where {T}
        w = (get_special_folder_path=win32_get_special_folder_path, win_error=WinError)
        call = PL_foreign_control(PL__ctx)
        state = call == FRG_REDO ? PL_foreign_context(PL__ctx) : 0
        return win_folder(ld, w, PL__t0, PL__t0 + 1, call, state)
    end

    "`win_add_dll_directory(+Dir, -Cookie)` (pl-nt.c)."
    function pl_win_add_dll_directory2_va(
        ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
    )::foreign_t where {T}
        rc = win_add_dll_directory(ld, NT_DL, nt_win32(ld), PL__t0, PL__t0 + 1)
        return rc ? FTRUE : FFALSE
    end

    "`win_remove_dll_directory(+Cookie)` (pl-nt.c)."
    function pl_win_remove_dll_directory1_va(
        ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
    )::foreign_t where {T}
        return win_remove_dll_directory(ld, NT_DL, nt_win32(ld), PL__t0) ? FTRUE : FFALSE
    end

    "`win_process_modules(-Modules)` (pl-nt.c)."
    function pl_win_process_modules1_va(
        ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
    )::foreign_t where {T}
        return win_process_modules(ld, nt_win32(ld), PL__t0) ? FTRUE : FFALSE
    end

    "`win_get_user_preferred_ui_languages(+Format, -Languages)` (pl-nt.c)."
    function pl_win_get_user_preferred_ui_languages2_va(
        ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
    )::foreign_t where {T}
        w = (ui_languages_size=win32_ui_languages_size, ui_languages=win32_ui_languages)
        rc = win_get_user_preferred_ui_languages(ld, w, PL__t0, PL__t0 + 1)
        return rc ? FTRUE : FFALSE
    end

    "`win_exec(+Command, +Show)` (pl-nt.c)."
    pl_win_exec(ld::PL_local_data{T}, cmd::term_t, how::term_t) where {T} =
        (pl_win_exec(ld, nt_process_win32(ld), cmd, how) ? FTRUE : FFALSE)::foreign_t

    "`win_module_file(+Module, -File)` (pl-nt.c)."
    pl_win_module_file(ld::PL_local_data{T}, module_::term_t, file::term_t) where {T} =
        (pl_win_module_file(ld, NT_MODULES, module_, file) ? FTRUE : FFALSE)::foreign_t

    # PORT: pl-nt.c BeginPredDefs as PL_predicates_from_win
    "The predicates of pl-nt.c (`BeginPredDefs(win)`)."
    const PL_predicates_from_win = (
        PL_extension("win_shell", 2, pl_win_shell2_va, PL_FA_VARARGS),
        PL_extension("win_shell", 3, pl_win_shell3_va, PL_FA_VARARGS),
        PL_extension(
            "win_registry_get_value", 3, pl_win_registry_get_value3_va, PL_FA_VARARGS
        ),
        PL_extension(
            "win_folder", 2, pl_win_folder2_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
        ),
        PL_extension(
            "win_add_dll_directory", 2, pl_win_add_dll_directory2_va, PL_FA_VARARGS
        ),
        PL_extension(
            "win_remove_dll_directory", 1, pl_win_remove_dll_directory1_va, PL_FA_VARARGS
        ),
        PL_extension("win_process_modules", 1, pl_win_process_modules1_va, PL_FA_VARARGS),
        PL_extension(
            "win_get_user_preferred_ui_languages", 2,
            pl_win_get_user_preferred_ui_languages2_va, PL_FA_VARARGS
        )
    )

    # ORIGINAL (S13WIN1): the rows of `foreigns` (src/pl-ext.jl) only a Windows build has (pl-ext.c:102-105).
    "The entries of `foreigns` a Windows build has (pl-ext.c)."
    const _WINDOWS_FOREIGNS = (
        PL_extension("win_exec", 2, pl_win_exec, 0x00),
        PL_extension("win_module_file", 2, pl_win_module_file, 0x00)
    )
else
    "The entries of `foreigns` a Windows build has (pl-ext.c): none here."
    const _WINDOWS_FOREIGNS = ()
end
