# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdl.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2025, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

mutable struct sdl_state
    sdl_main_thread::Int
end
const S_sdl = sdl_state(0)

"""
PL_thread_self(): -1 on a thread without an engine (pl-thread.c:1753). Loaded without the kernel no thread has a number: 1, which says
that the display is taken.
"""
function sdl_thread_self()::Int
    @static if UNDER_KERNEL
        ld = GLOBAL_LD()
        return ld === nothing ? -1 : Int(PL_thread_self(ld))
    else
        return 1
    end
end

# PORT: sdl.c ws_initialise
"Initialize the backend with the given command-line arguments."
function ws_initialise(argc, argv)::Nothing
    realiseClass(GD.ClassImage)
    # CAIRO_HAS_SVG_SURFACE: the Cairo of our three systems has the SVG surface
    sendPCE(GD.PCE, NAME_feature, NAME_svg)
    @static if HAVE_SDL3_SOUND         # class sound loads MP3, ...
        sendPCE(GD.PCE, NAME_feature, NAME_soundDecoders)
    end
    return nothing
end

# PORT: sdl.c sdl_cleanup
# SYNC: 11.1.0 xpce 14f6df2df 03aa22fd6 42d2e6910
"""
Exit hook, run after the others. Our threads and SDL's (timers, audio) must have stopped before the SDL library goes, or they continue in
code that is no longer there.
"""
function sdl_cleanup(rval::Int)::Nothing
    stop_fd_watcher_thread()
    sdl_audio_halt()
    ws_destroy_animated_cursors()      # see sdlcursor.c
    SDL_Quit()
    return nothing
end

# PORT: sdl.c setPceThread
function setPceThread(app_name::String)::Bool
    if S_sdl.sdl_main_thread == 0
        S_sdl.sdl_main_thread = sdl_thread_self()
        @DEBUG NAME_thread Cprintf("SDL_Init() on thread %d\n", S_sdl.sdl_main_thread)

        SDL_SetAppMetadataProperty(SDL_PROP_APP_METADATA_NAME_STRING, app_name)
        SDL_SetAppMetadataProperty(SDL_PROP_APP_METADATA_VERSION_STRING, PCE_VERSION)
        SDL_SetAppMetadataProperty(
            SDL_PROP_APP_METADATA_IDENTIFIER_STRING, "org.swi_prolog.swipl-win"
        )
        SDL_SetAppMetadataProperty(
            SDL_PROP_APP_METADATA_CREATOR_STRING, "Jan Wielemaker, Anjo Anjewierden"
        )
        SDL_SetAppMetadataProperty(
            SDL_PROP_APP_METADATA_COPYRIGHT_STRING,
            "Copyright 1992-2025, University of Amsterdam, SWI-Prolog Solutions b.v"
        )
        SDL_SetAppMetadataProperty(
            SDL_PROP_APP_METADATA_URL_STRING, "https://www.swi-prolog.org"
        )
        SDL_SetAppMetadataProperty(SDL_PROP_APP_METADATA_TYPE_STRING, "application")

        SDL_SetHint(SDL_HINT_VIDEO_ALLOW_SCREENSAVER, "1")
        # xpce turns pen and touch input into mouse events itself, with the device and its data.  See CtoEvent().
        SDL_SetHint(SDL_HINT_PEN_MOUSE_EVENTS, "0")
        SDL_SetHint(SDL_HINT_PEN_TOUCH_EVENTS, "0")
        SDL_SetHint(SDL_HINT_TOUCH_MOUSE_EVENTS, "0")

        if !SDL_Init(SDL_INIT_EVENTS | SDL_INIT_VIDEO)
            why = CtoName(unsafe_string(SDL_GetError()))
            driver = _getenv_self("SDL_VIDEODRIVER")

            # Leave the thread unclaimed: we are not initialised, and saying that we are hands every display an object that is not
            # there.  It also allows a retry, e.g., after setting SDL_VIDEODRIVER.
            S_sdl.sdl_main_thread = 0
            return errorPce(
                NIL,
                NAME_sdlInitialize,
                why,
                CtoName(driver !== nothing ? driver : "<default>")
            )
        end
        GD.ChangedFrames = Chain(globalObject(NAME_changedFrames, GD.ClassChain))
        @static if Sys.isapple()
            ns_watch_system_colours()
        elseif Sys.iswindows()
            ws_watch_system_colours()
        end
        sdl_start_live_resize_watch()
        start_fd_watcher_thread()
        at_pce_exit(sdl_cleanup, ATEXIT_FILO)      # SYNC: 11.1.0 xpce 14f6df2df

        # Register the program's stdin as a drainable console iff it is a real terminal/console.  Used by ws_discard_input() when a
        # modal confirmer is up to drop keystrokes the user typed at the terminal.
        @static if Sys.iswindows()
            h = @ccall "kernel32".GetStdHandle((-10 % UInt32)::UInt32)::Ptr{Cvoid}        # STD_INPUT_HANDLE
            mode = Ref{UInt32}(0)
            if h != Ptr{Cvoid}(-1 % UInt) &&                                             # INVALID_HANDLE_VALUE
                (@ccall "kernel32".GetConsoleMode(h::Ptr{Cvoid}, mode::Ptr{UInt32})::Cint) !=
               0
                pceRegisterConsole(h, CON_DRAIN_WIN_CONSOLE)
            end
        else
            if (@ccall isatty(0::Cint)::Cint) != 0                                       # STDIN_FILENO
                pceRegisterConsole(waitable_t(0), CON_DRAIN_TCFLUSH)
            end
        end

        if !ws_init_displays()
            S_sdl.sdl_main_thread = 0
            return false
        end

        @assign GD.PCE window_system_version toInt(ws_version())
        @assign GD.PCE window_system_driver CtoName(ws_driver())
    end

    return true
end

# PORT: sdl.c not_on_sdl_main_thread
function not_on_sdl_main_thread()::Nothing
    Cprintf("Put gdb breakpoint on %s for debugging\n", "not_on_sdl_main_thread")
end

# PORT: sdl.c ws_version
"The version of the SDL library we are running against: 10000*Major+100*Minor+Patch, compatible with pce<-version."
function ws_version()::Int
    v = Int(SDL_GetVersion())

    return SDL_VERSIONNUM_MAJOR(v) * 10000 + SDL_VERSIONNUM_MINOR(v) * 100 +
           SDL_VERSIONNUM_MICRO(v)
end

# PORT: sdl.c ws_driver
function ws_driver()::String
    ASSERT_SDL_MAIN()
    return unsafe_string(SDL_GetCurrentVideoDriver())
end

@static if !Sys.iswindows()
    # PORT: sdl.c ws_default_scrollbar_width
    "The default width of scrollbars."
    ws_default_scrollbar_width()::PceInt = toInt(16)
end

# PORT: sdl.c ws_user
"The current username, or NULL on failure."
function ws_user()::Union{Nothing, Name}
    @static if Sys.iswindows()
        buf = zeros(Cwchar_t, 256)
        len = Ref{UInt32}(length(buf))
        if (@ccall "advapi32".GetUserNameW(buf::Ptr{Cwchar_t}, len::Ptr{UInt32})::Cint) != 0
            return WCToName(buf, Int(len[]) - 1)
        end
        s = _getenv_self("USERNAME")
        return s !== nothing ? CtoName(s) : nothing
    else
        pw = Base.Libc.getpwuid(Base.Libc.getuid(), false)
        pw !== nothing && return MBToName(pw.username)
        s = _getenv_self("USER")
        return s !== nothing ? MBToName(s) : nothing
    end
end

# PORT: sdl.c ws_open_url
@pce function ws_open_url(url::PceString)::status
    u = stringToUTF8(url, nothing)
    return SDL_OpenURL(u)
end

# ── SEND TO SDL MAIN THREAD ─────────────────────────────────────────────────────────────────────────────

# PORT: sdl.c send_data_sync
mutable struct send_data_sync <: WsStruct
    receiver::PceAny
    selector::Name
    class::Union{Nothing, Class}
    status::Bool
    argc::Int
    argv::Vector{PceAny}
end

# PORT: sdl.c sdl_in_main_sync_sendv
function sdl_in_main_sync_sendv(udata::Ptr{Cvoid})::Cvoid
    data = record_of(udata)::send_data_sync
    data.status = vm_send(data.receiver, data.selector, data.class, data.argc, data.argv)
    return nothing
end

# PORT: sdl.c send_data_async
mutable struct send_data_async <: WsStruct
    receiver::PceAny
    selector::Name
    class::Union{Nothing, Class}
    status::Bool
    argc::Int
    argv::Vector{PceAny}
end

# PORT: sdl.c sdl_in_main_async_sendv
function sdl_in_main_async_sendv(udata::Ptr{Cvoid})::Cvoid
    data = record_of(udata)::send_data_async
    data.status = vm_send(data.receiver, data.selector, data.class, data.argc, data.argv)
    for i in 1:data.argc
        isObject(data.argv[i]) && delCodeReference(data.argv[i])
    end
    forget_record(data)                # ours: the table of record_pointer() holds it until here
    return nothing
end

# PORT: sdl.c sdl_sendv
@pce function sdl_sendv(
    receiver::PceAny, selector::Name, sync::Bool, class::Union{Nothing, Class}, argc::Int,
    argv::AbstractVector{PceAny}
)::status
    if SDL_IsMainThread()
        return vm_send(receiver, selector, class, argc, argv)
    elseif sync
        data = send_data_sync(receiver, selector, class, false, argc, argv)
        f = @cfunction(sdl_in_main_sync_sendv, Cvoid, (Ptr{Cvoid},))
        ran = SDL_RunOnMainThread(f, record_pointer(data), true)
        forget_record(data)
        ran || Cprintf("SDL_RunOnMainThread(): %s\n", unsafe_string(SDL_GetError()))
        return data.status
    else
        adata = send_data_async(
            receiver, selector, class, false, argc, PceAny[argv[i] for i in 1:argc]
        )
        for i in 1:argc
            isObject(adata.argv[i]) && addCodeReference(adata.argv[i])
        end
        rc = SDL_RunOnMainThread(
            @cfunction(sdl_in_main_async_sendv, Cvoid, (Ptr{Cvoid},)),
            record_pointer(adata),
            false
        )
        rc || Cprintf("SDL_RunOnMainThread(): %s\n", unsafe_string(SDL_GetError()))
        return rc
    end
end

# PORT: sdl.c sdl_send
"""
Send a message, executing it in the SDL main thread.  This is required for methods that call SDL functions that may only be
called in the main thread. `sync` defines whether the method is executed synchronously.
"""
@inline function sdl_send(receiver, selector, sync::Bool, args...)::Bool
    argv = vaArguments(args)

    return sdl_sendv(receiver, selector, sync, nothing, length(argv), argv)
end

# PORT: sdl.c wait_host
"""
Route a message through Prolog and from Prolog using in_pce_thread_sync/1.  This allows running a method in the SDL main thread
without locking xpce.

Prolog part is implemented by pce:sync_wait/2...  `sync` is not yet used. Must be `true`.
"""
function wait_host(sync::Bool, @nospecialize(args...))::Bool
    argv = vaArguments(args)

    old = callField(PceAny, GD.TheCallbackFunctions.setHostContext::Function, NAME_pce)
    rc = sendv(HostObject(), NAME_syncWait, length(argv), argv)
    callField(PceAny, GD.TheCallbackFunctions.setHostContext::Function, old)

    return rc
end
