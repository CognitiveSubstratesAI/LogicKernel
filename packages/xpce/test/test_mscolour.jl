# ORIGINAL: test of packages/xpce/src/msw/mscolour.jl and msw/headers.jl. The expected values are read from mscolour.c, whose lines are
# named, and from the headers msw/headers.jl names: the sizes and offsets are computed from their text. Nothing here calls Windows: GetSysColor(), the registry and the hidden window have never run.
include("booted_items.jl")
include("msw_files.jl")
load_msw(X, "mscolour")

@testset "COLORREF is 0x00BBGGRR (wingdi.h)" begin
    @test X.RGB(1, 2, 3) === 0x00030201
    @test X.RGB(256, 0x1ff, -1) === 0x00ffff00
    c = X.RGB(96, 205, 255)
    @test (X.GetRValue(c), X.GetGValue(c), X.GetBValue(c)) == (96, 205, 255)
end

@testset "the structs of 64-bit Windows" begin
    layout(T) = (sizeof(T), Int[fieldoffset(T, i) for i in 1:fieldcount(T)])
    @test layout(X.HIGHCONTRASTW) == (16, [0, 4, 8])                                               # winuser.h:5543
    @test layout(X.WNDCLASSW) == (72, [0, 8, 16, 20, 24, 32, 40, 48, 56, 64])                      # winuser.h:931
    @test layout(X.SECURITY_ATTRIBUTES) == (24, [0, 8, 16])                                        # minwinbase.h:13
    @test layout(X.STARTUPINFOW) ==                                                                # processthreadsapi.h:72
        (104, [0, 8, 16, 24, 32, 36, 40, 44, 48, 52, 56, 60, 64, 66, 72, 80, 88, 96])
    @test layout(X.PROCESS_INFORMATION) == (24, [0, 8, 16, 20])                                    # processthreadsapi.h:96
    @test X.HKEY_CURRENT_USER == Ptr{Cvoid}(0xffffffff80000001)
end

@testset "window_colours (mscolour.c:56-117)" begin
    t = X.window_colours
    @test length(t) == 52 && allunique([c.name for c in t])
    @test count(c -> startswith(c.name, "sys_"), t) == 16
    # every sys_* name sdlcolour.c gives a fallback is defined here
    @test issetequal(
        [c.name for c in t if startswith(c.name, "sys_")], [c.name for c in X.sys_colours]
    )
    id = Dict(c.name => c.id for c in t)
    @test id["sys_window_background"] == 5 && id["sys_window_foreground"] == 8 &&
        id["sys_dialog_background"] == 15
    @test id["sys_button_pressed"] == 22 && id["sys_tooltip_background"] == 24 &&
        id["sys_link"] == 26
    @test id["win_scrollbar"] == 0 && id["win_desktop"] == id["win_background"] == 1 &&
        id["win_menubar"] == 30
    @test id["win_btnhilight"] == id["win_3dhighlight"] == 20 && id["win_menuhilight"] == 29
end

rgba(table, name) = X.valInt(X.getMemberHashTable(table, X.CtoKeyword(name)))

@testset "ws_system_colour, ws_dark_mode_colours (mscolour.c:120-129, 204-222)" begin
    cn = X.HashTable(X.newObject(X.GD.ClassHashTable))
    X.ws_system_colour(cn, "sys_link", X.RGB(1, 2, 3))
    @test rgba(cn, "sys_link") == Int(X.RGBA(1, 2, 3, 255))

    X.ws_dark_mode_colours(cn, X.RGB(0, 120, 212))
    @test rgba(cn, "sys_link") == Int(X.RGBA(96, 205, 255, 255))                 # a new value for the same name
    @test rgba(cn, "sys_window_background") == Int(X.RGBA(32, 32, 32, 255))
    @test rgba(cn, "sys_accent") == rgba(cn, "sys_selection_background") ==
        Int(X.RGBA(0, 120, 212, 255))
    @test rgba(cn, "sys_selection_foreground") == Int(X.RGBA(255, 255, 255, 255))
    @test X.valInt(cn.size) == 16

    X.ws_dark_mode_colours(cn, X.RGB(255, 200, 0))                               # y = 193.6: a light accent
    @test rgba(cn, "sys_selection_foreground") == Int(X.RGBA(0, 0, 0, 255))
end

@testset "which messages tell that the colours changed (mscolour.c:273-286)" begin
    set = push!(transcode(Cwchar_t, "ImmersiveColorSet"), Cwchar_t(0))
    longer = push!(transcode(Cwchar_t, "ImmersiveColorSets"), Cwchar_t(0))
    other = push!(transcode(Cwchar_t, "Policy"), Cwchar_t(0))
    changed(msg, v) =
        GC.@preserve v X.colours_changed_mscolour(UInt32(msg), Int(pointer(v)))
    @test X.colours_changed_mscolour(0x00000015, 0)
    @test !X.colours_changed_mscolour(0x0000001a, 0)
    @test changed(0x1a, set) && !changed(0x1a, longer) && !changed(0x1a, other)
    @test !changed(0x10, set)
end
