# UPSTREAM: swipl-devel packages/xpce/src/msw/mscolour.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1995-2013, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# XPCE.jl includes the file on Windows only; it loads on every system. Written, not verified on the system itself.
# The C types of the functions called are those of the headers msw/headers.jl names: SystemParametersInfoW() winuser.h:5636,
# RegGetValueW() winreg.h:415, GetSysColor() winuser.h:3852, DefWindowProcW() winuser.h:2143, GetModuleHandleW()
# libloaderapi.h:167, RegisterClassW() winuser.h:2150, CreateWindowExW() winuser.h:2204.

"The static of ws_watch_system_colours()."
mutable struct mscolour_state
    done::Bool
end
const S_mscolour = mscolour_state(false)

# PORT: mscolour.c system_colour
struct system_colour
    name::String
    id::Int
end

# Windows system colors as obtained from GetSysColor().
#
# Updated with new colors at Jul 23, 2005 using MSVC 6.0 documentation

# PORT: mscolour.c window_colours
const window_colours = system_colour[
    # The common sys_* names (see load_system_colours() in sdlcolour.c)
    system_colour("sys_window_background", COLOR_WINDOW),
    system_colour("sys_window_foreground", COLOR_WINDOWTEXT),
    system_colour("sys_dialog_background", COLOR_BTNFACE),
    system_colour("sys_dialog_foreground", COLOR_BTNTEXT),
    system_colour("sys_button_background", COLOR_BTNFACE),
    system_colour("sys_button_foreground", COLOR_BTNTEXT),
    system_colour("sys_button_pressed", COLOR_3DLIGHT),
    system_colour("sys_selection_background", COLOR_HIGHLIGHT),
    system_colour("sys_selection_foreground", COLOR_HIGHLIGHTTEXT),
    system_colour("sys_tooltip_background", COLOR_INFOBK),
    system_colour("sys_tooltip_foreground", COLOR_INFOTEXT),
    system_colour("sys_inactive", COLOR_GRAYTEXT),
    system_colour("sys_link", COLOR_HOTLIGHT),
    system_colour("sys_accent", COLOR_HIGHLIGHT),
    system_colour("sys_separator", COLOR_BTNSHADOW),
    system_colour("sys_shadow", COLOR_BTNSHADOW),
    system_colour("win_3ddkshadow", COLOR_3DDKSHADOW),
    system_colour("win_3dface", COLOR_3DFACE),
    system_colour("win_3dhighlight", COLOR_3DHIGHLIGHT),
    system_colour("win_3dhilight", COLOR_3DHILIGHT),
    system_colour("win_3dlight", COLOR_3DLIGHT),
    system_colour("win_3dshadow", COLOR_3DSHADOW),
    system_colour("win_activeborder", COLOR_ACTIVEBORDER),
    system_colour("win_activecaption", COLOR_ACTIVECAPTION),
    system_colour("win_appworkspace", COLOR_APPWORKSPACE),
    system_colour("win_background", COLOR_BACKGROUND),
    system_colour("win_btnface", COLOR_BTNFACE),
    system_colour("win_btnhighlight", COLOR_BTNHIGHLIGHT),
    system_colour("win_btnhilight", COLOR_BTNHILIGHT),
    system_colour("win_btnshadow", COLOR_BTNSHADOW),
    system_colour("win_btntext", COLOR_BTNTEXT),
    system_colour("win_captiontext", COLOR_CAPTIONTEXT),
    system_colour("win_desktop", COLOR_DESKTOP),
    system_colour("win_gradientactivecaption", COLOR_GRADIENTACTIVECAPTION),
    system_colour("win_gradientinactivecaption", COLOR_GRADIENTINACTIVECAPTION),
    system_colour("win_graytext", COLOR_GRAYTEXT),
    system_colour("win_highlight", COLOR_HIGHLIGHT),
    system_colour("win_highlighttext", COLOR_HIGHLIGHTTEXT),
    system_colour("win_hotlight", COLOR_HOTLIGHT),
    system_colour("win_inactiveborder", COLOR_INACTIVEBORDER),
    system_colour("win_inactivecaption", COLOR_INACTIVECAPTION),
    system_colour("win_inactivecaptiontext", COLOR_INACTIVECAPTIONTEXT),
    system_colour("win_infobk", COLOR_INFOBK),
    system_colour("win_infotext", COLOR_INFOTEXT),
    system_colour("win_menu", COLOR_MENU),
    system_colour("win_menubar", COLOR_MENUBAR),
    system_colour("win_menuhilight", COLOR_MENUHILIGHT),
    system_colour("win_menutext", COLOR_MENUTEXT),
    system_colour("win_scrollbar", COLOR_SCROLLBAR),
    system_colour("win_window", COLOR_WINDOW),
    system_colour("win_windowframe", COLOR_WINDOWFRAME),
    system_colour("win_windowtext", COLOR_WINDOWTEXT)
]

# PORT: mscolour.c ws_system_colour
@pce function ws_system_colour(ColourNames::HashTable, name::String, rgb::COLORREF)::Nothing
    r = GetRValue(rgb)
    g = GetGValue(rgb)
    b = GetBValue(rgb)

    rgba = RGBA(r, g, b, 255)
    appendHashTable(ColourNames, CtoKeyword(name), toInt(Int(rgba)))
    return nothing
end

# Windows dark mode does not change the colours returned by GetSysColor(): these remain the light colours unless the user selects a
# contrast theme.  If the user selected dark mode for applications and no contrast theme is active, we define the sys_* colours from
# the palette below, which follows the Windows 11 dark appearance.  The win_* names keep the values from GetSysColor().

# PORT: mscolour.c dark_colour
struct dark_colour
    name::String
    rgb::COLORREF
end
# PORT: mscolour.c dark_colours
const dark_colours = dark_colour[
    dark_colour("sys_window_background", RGB(32, 32, 32)),
    dark_colour("sys_window_foreground", RGB(255, 255, 255)),
    dark_colour("sys_dialog_background", RGB(43, 43, 43)),
    dark_colour("sys_dialog_foreground", RGB(255, 255, 255)),
    dark_colour("sys_button_background", RGB(55, 55, 55)),
    dark_colour("sys_button_foreground", RGB(255, 255, 255)),
    dark_colour("sys_button_pressed", RGB(69, 69, 69)),
    dark_colour("sys_tooltip_background", RGB(43, 43, 43)),
    dark_colour("sys_tooltip_foreground", RGB(255, 255, 255)),
    dark_colour("sys_inactive", RGB(138, 138, 138)),
    dark_colour("sys_link", RGB(96, 205, 255)),
    dark_colour("sys_separator", RGB(69, 69, 69)),
    dark_colour("sys_shadow", RGB(16, 16, 16))
]

# PORT: mscolour.c high_contrast
function high_contrast()::Bool
    hc = Ref(HIGHCONTRASTW(sizeof(HIGHCONTRASTW), 0, C_NULL))

    return (@ccall "user32".SystemParametersInfoW(
        SPI_GETHIGHCONTRAST::UInt32, sizeof(HIGHCONTRASTW)::UInt32, hc::Ptr{HIGHCONTRASTW},
        0::UInt32
    )::Cint) != 0 && hc[].dwFlags & HCF_HIGHCONTRASTON != 0
end

# PORT: mscolour.c reg_dword
@pce function reg_dword(key::String, name::String, value::Ref{UInt32})::Bool
    size = Ref{UInt32}(sizeof(UInt32))

    return (@ccall "advapi32".RegGetValueW(
        HKEY_CURRENT_USER::Ptr{Cvoid}, key::Cwstring, name::Cwstring,
        RRF_RT_REG_DWORD::UInt32,
        C_NULL::Ptr{UInt32}, value::Ptr{UInt32}, size::Ptr{UInt32}
    )::Int32) == 0                       # ERROR_SUCCESS
end

# PORT: mscolour.c dark_mode
function dark_mode()::Bool
    light = Ref{UInt32}(0)

    return reg_dword(
               "Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize",
               "AppsUseLightTheme", light
           ) &&
           light[] == 0 &&
           !high_contrast()
end

# The accent colour as selected in Personalization/Colors.  It is stored as 0xAABBGGRR, so the low 24 bits are a COLORREF.  Default to
# the Windows default blue.

# PORT: mscolour.c accent_colour
function accent_colour()::COLORREF
    abgr = Ref{UInt32}(0)

    if reg_dword("Software\\Microsoft\\Windows\\DWM", "AccentColor", abgr)
        return abgr[] & 0xffffff
    end

    return RGB(0, 120, 212)
end

# ORIGINAL: the expression C writes twice: how light a colour is, 0.0 to 255.0.
luminance_mscolour(rgb::COLORREF)::Float64 =
    0.299 * GetRValue(rgb) + 0.587 * GetGValue(rgb) + 0.114 * GetBValue(rgb)

# PORT: mscolour.c ws_dark_mode_colours
"`accent` is an argument here (C: a local variable), so that the rest needs no registry."
@pce function ws_dark_mode_colours(ColourNames::HashTable, accent::COLORREF)::Nothing
    y = luminance_mscolour(accent)

    for dc in dark_colours
        ws_system_colour(ColourNames, dc.name, dc.rgb)
    end

    ws_system_colour(ColourNames, "sys_accent", accent)
    ws_system_colour(ColourNames, "sys_selection_background", accent)
    ws_system_colour(
        ColourNames, "sys_selection_foreground",
        y < 160.0 ? RGB(255, 255, 255) : RGB(0, 0, 0)
    )
    return nothing
end

# ORIGINAL: <winuser.h>
GetSysColor(id::Int)::COLORREF = @ccall "user32".GetSysColor(id::Cint)::UInt32

# PORT: mscolour.c ws_system_colours
@pce function ws_system_colours(ColourNames::HashTable)::Nothing
    for sc in window_colours
        rgb = GetSysColor(sc.id)

        ws_system_colour(ColourNames, sc.name, rgb)
    end

    dark_mode() && ws_dark_mode_colours(ColourNames, accent_colour())
    return nothing
end

# PORT: mscolour.c ws_dark_system_colours
"""
True if the window background of the system colours is dark.  This is the case for contrast themes such as "Night sky", which do not
set the dark mode reported by SDL_GetSystemTheme().
"""
ws_dark_system_colours()::Bool = luminance_mscolour(GetSysColor(COLOR_WINDOW)) < 128.0

# SDL reports switching between light and dark using SDL_EVENT_SYSTEM_THEME_CHANGED, but only if the light/dark setting changed.
# Windows announces a new contrast theme by broadcasting WM_SYSCOLORCHANGE and a new accent colour by broadcasting WM_SETTINGCHANGE
# for "ImmersiveColorSet" to all top level windows.  SDL ignores these, so we create a hidden top level window that receives them and
# reports them using SDL_EVENT_SYSTEM_THEME_CHANGED, which reloads the system colours.  This must run in the SDL main thread, such that
# SDL's event loop dispatches the messages for our window.

# ORIGINAL: `wcscmp((const wchar_t*)p, s) == 0`, for an ASCII `s`.
function wcseq_mscolour(p::Ptr{Cwchar_t}, s::String)::Bool
    for i in 1:ncodeunits(s)
        unsafe_load(p, i) == codeunit(s, i) || return false
    end
    return unsafe_load(p, ncodeunits(s) + 1) == 0
end

# ORIGINAL: the condition of sys_colour_wnd_proc(): does the message say that the colours changed?
colours_changed_mscolour(msg::UInt32, lParam::Int)::Bool =
    msg == WM_SYSCOLORCHANGE ||
    (
        msg == WM_SETTINGCHANGE && lParam != 0 &&
        wcseq_mscolour(Ptr{Cwchar_t}(lParam % UInt), "ImmersiveColorSet")
    )

# PORT: mscolour.c sys_colour_wnd_proc
function sys_colour_wnd_proc(hwnd::Ptr{Cvoid}, msg::UInt32, wParam::UInt, lParam::Int)::Int
    if colours_changed_mscolour(msg, lParam)
        SDL_PushEvent(
            Ref(
                event_of(
                    SDL_UserEvent(
                        SDL_EVENT_SYSTEM_THEME_CHANGED, 0, SDL_GetTicksNS(), 0, 0, C_NULL,
                        C_NULL
                    )
                )
            )
        )
        return 0
    end

    return @ccall "user32".DefWindowProcW(
        hwnd::Ptr{Cvoid}, msg::UInt32, wParam::UInt, lParam::Int
    )::Int
end

# PORT: mscolour.c ws_watch_system_colours
function ws_watch_system_colours()::Nothing
    instance_ = @ccall "kernel32".GetModuleHandleW(C_NULL::Ptr{Cwchar_t})::Ptr{Cvoid}

    S_mscolour.done && return nothing
    S_mscolour.done = true

    class = push!(transcode(Cwchar_t, "XPCE_SysColourWatcher"), Cwchar_t(0))
    GC.@preserve class begin
        wc = Ref(
            WNDCLASSW(
                0, @cfunction(sys_colour_wnd_proc, Int, (Ptr{Cvoid}, UInt32, UInt, Int)), 0,
                0,
                instance_, C_NULL, C_NULL, C_NULL, C_NULL, pointer(class)
            )
        )
        (@ccall "user32".RegisterClassW(wc::Ptr{WNDCLASSW})::UInt16) == 0 && return nothing

        # Not HWND_MESSAGE: message-only windows do not receive broadcasts
        @ccall "user32".CreateWindowExW(
            WS_EX_TOOLWINDOW::UInt32, class::Ptr{Cwchar_t}, ""::Cwstring, WS_POPUP::UInt32,
            0::Cint, 0::Cint, 0::Cint, 0::Cint, C_NULL::Ptr{Cvoid}, C_NULL::Ptr{Cvoid},
            instance_::Ptr{Cvoid},
            C_NULL::Ptr{Cvoid}
        )::Ptr{Cvoid}
    end
    return nothing
end
