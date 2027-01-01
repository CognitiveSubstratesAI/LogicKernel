# ORIGINAL: test of packages/xpce/src/sdl/sdlkdecolour.jl. The expected values are worked out from sdlkdecolour.c. The kdeglobals
# files are written into directories of their own; the three variables that name them are set around each call.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

@testset "names of colours (sdlkdecolour.c:151-209)" begin
    snake(s) = (out=UInt8[]; X.snake_case(out, 80, s) ? String(out) : nothing)
    @test snake("BackgroundNormal") == "background_normal"
    @test snake("activeBackground") == "active_background"
    @test snake("WM") == "wm" && snake("H2O") == "h2_o" && snake("") == ""
    @test X.snake_case(UInt8[], 5, "abcd") && !X.snake_case(UInt8[], 5, "abcde")   # room for the closing 0
    @test !X.snake_case(UInt8[], 5, "abcD")

    @test X.colour_name("General", "AccentColor", 80) == "kde_accent"
    @test X.colour_name("General", "AccentColor", 10) === nothing
    @test X.colour_name("General", "Name", 80) === nothing
    @test X.colour_name("Colors:View", "BackgroundNormal", 80) ==
        "kde_view_background_normal"
    @test X.colour_name("Colors:Header][Inactive", "BackgroundNormal", 80) ==
        "kde_header_inactive_background_normal"
    @test X.colour_name("WM", "activeBackground", 80) == "kde_wm_active_background"
    @test X.colour_name("KDE", "contrast", 80) === nothing
    @test X.colour_name("Colors:View", "x"^71, 80) === nothing                     # 9 + 70 and the 0 are 80
    @test X.colour_name("Colors:View", "x"^70, 80) == "kde_view_" * "x"^70
end

@testset "strip, parse_rgb (sdlkdecolour.c:210-237)" begin
    @test X.stripPCE(" \t a b\r\n") == "a b" && X.stripPCE(" \n") == "" &&
        X.stripPCE("x") == "x"
    @test X.parse_rgb("1,2,3") == (1, 2, 3, 255)
    @test X.parse_rgb("1 , 2,3 ,4 ") == (1, 2, 3, 4)
    @test X.parse_rgb("+1,02,3") == (1, 2, 3, 255)
    @test X.parse_rgb("255,255,255,255") == (255, 255, 255, 255)
    for bad in (
        "",
        "1,2",
        "1,2,3,",
        "1,2,3,x",
        "1,2,3,4,5",
        "1 2 3",
        "256,0,0",
        "0,0,0,256",
        "-1,0,0",
        "#010203"
    )
        @test X.parse_rgb(bad) === nothing
    end
    # %u keeps the low 32 bits of what strtoul() makes of the digits
    @test X.parse_rgb("-4294967295,0,0") == (1, 0, 0, 255)
    @test X.parse_rgb("18446744073709551616,0,0") === nothing
end

@testset "read_line as fgets() (sdlkdecolour.c:252)" begin
    io = IOBuffer("abcdef\n\0x\nz")
    @test [X.read_line(io, 4) for _ in 1:6] == ["abc", "def", "\n", "", "z", nothing]
end

"Writes `dir`/kdeglobals and answers `dir`."
function kdeglobals(dir, text)
    mkpath(dir)
    write(joinpath(dir, "kdeglobals"), text)
    return dir
end
"The colours in the order they are given."
function colours(; dirs, config="", home="/nonexistent")
    seen = Pair{String, Any}[]
    withenv("XDG_CONFIG_DIRS" => dirs, "XDG_CONFIG_HOME" => config, "HOME" => home) do
        X.kde_system_colours((n, r, g, b, a, c) -> push!(c, n => (r, g, b, a)), seen)
    end
    return seen
end

@testset "kde_system_colours (sdlkdecolour.c:239-390)" begin
    top = mktempdir()
    none = mkpath(joinpath(top, "none"))

    seen = colours(; dirs=none)
    d = Dict(seen)
    @test length(seen) == 15 + 13 + 3
    @test first.(seen)[1:2] == ["kde_view_background_normal", "kde_view_foreground_normal"]
    @test first.(seen)[(end - 2):end] == ["sys_accent", "sys_separator", "sys_shadow"]
    @test d["sys_window_background"] == (255, 255, 255, 255) &&
        d["sys_dialog_background"] == (239, 240, 241, 255)
    @test d["sys_button_pressed"] == (163, 212, 250, 255) &&
        d["sys_inactive"] == (112, 125, 138, 255)
    @test d["sys_accent"] == (61, 174, 233, 255)                       # the decoration of the focus
    @test d["sys_separator"] == (198, 200, 201, 255) &&
        d["sys_shadow"] == (157, 159, 161, 255)

    a = kdeglobals(
        joinpath(top, "a"),
        raw"""
# a comment
ButtonStyle=1,2,3
  [Colors:View]
BackgroundNormal = 1,2,3
ForegroundNormal[$e]=4,5,6
ForegroundLink[de]=7,8,9
ForegroundInactive[=7,8,9
no value
[Colors:Header][Inactive]
BackgroundNormal=10,20,30,40
[General][$i]
AccentColor= 11,12,13
ColorScheme=Breeze
[Colors:Window
BackgroundNormal=9,9,9
[WM]
activeBackground=300,0,0
"""
    )
    seen = colours(; dirs=none, config=a)
    d = Dict(seen)
    @test length(seen) == 15 + 2 + 13 + 3
    @test first.(seen)[16:17] == ["kde_header_inactive_background_normal", "kde_accent"]
    @test d["kde_view_background_normal"] == d["sys_window_background"] == (1, 2, 3, 255)
    @test d["sys_window_foreground"] == (4, 5, 6, 255)
    @test d["sys_link"] == (41, 128, 185, 255)                         # the value of another language
    @test d["kde_view_foreground_inactive"] == (112, 125, 138, 255)
    @test d["kde_header_inactive_background_normal"] == (10, 20, 30, 40)
    @test d["sys_accent"] == (11, 12, 13, 255)
    @test d["sys_dialog_background"] == (239, 240, 241, 255)           # its group has no ]

    # the first directory counts most, then the last; the user's directory more than all of them
    one(n) =
        "[Colors:View]\n" * join((
            "$k=$n,0,0\n" for
            k in ("BackgroundNormal", "ForegroundNormal", "ForegroundLink")[1:n]
        ))
    c1, c2, c3 = [kdeglobals(joinpath(top, "c$n"), one(n)) for n in 1:3]
    d = Dict(colours(; dirs="$c2:$c3", config=c1))
    @test [
        d[k][1] for k in ("sys_window_background", "sys_window_foreground", "sys_link")
    ] == [1, 2, 3]
    d = Dict(colours(; dirs="$c3:"))                                   # an empty name is no directory
    @test d["sys_window_background"][1] == 3
    # without XDG_CONFIG_HOME it is HOME/.config
    kdeglobals(joinpath(top, "home", ".config"), one(1))
    @test Dict(colours(; dirs=none, home=joinpath(top, "home")))["sys_window_background"] ==
        (1, 0, 0, 255)
end

@testset "a table is full (sdlkdecolour.c:129-143)" begin
    t = X.kde_table()
    foreach(i -> X.set_colour(t, "c$i", 1, 2, 3, 4), 1:513)
    @test length(t.colours) == 512 && X.lookup_colour(t, "c513") === nothing
    X.set_colour(t, "c1", 9, 8, 7, 6)
    c = X.lookup_colour(t, "c1")
    @test length(t.colours) == 512 && (c.r, c.g, c.b, c.a) == (9, 8, 7, 6)
end
