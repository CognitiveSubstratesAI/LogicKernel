# ORIGINAL: test of packages/xpce/src/sdl/sdlcolour.jl and csscolours.jl. The expected values are read from sdlcolour.c and
# csscolours.c, whose lines are named. No desktop is asked for its colours: the variables that name one are taken away first.
using Test
delete!(ENV, "XDG_CURRENT_DESKTOP")
delete!(ENV, "KDE_FULL_SESSION")
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

name(s) = X.CtoKeyword(s)
rgb(s) = (v=X.getNamedRGB(name(s)); v === nothing ? nothing : X.valInt(v))
member(ht, s) = X.getMemberHashTable(ht, name(s))

@testset "colour names (csscolours.c:43-838)" begin
    @test length(X.x11_colours) == 753
    @test rgb("red") == 0xffff0000
    @test rgb("ghost_white") == 0xfff8f8ff
    @test rgb("ghostwhite") == 0xfff8f8ff
    @test rgb("Ghost White") == 0xfff8f8ff            # canonical_colour_name()
    @test rgb("light_green") == 0xff90ee90            # the last row
    @test rgb("no_such_colour") === nothing
    list = X.S_sdlcolour.CSSColourList
    @test X.valInt(list.size) == 753                  # the system colours are not in it
    @test X.strName(X.Name(list.head.value)) == "snow"
    @test X.LoadColourNames() == X.S_sdlcolour.ColourNames
end

@testset "canonical_colour_name (sdlcolour.c:285-309)" begin
    canon(s) = X.strName(X.canonical_colour_name(X.CtoName(s)))
    @test canon("Dark Slate GRAY") == "dark_slate_gray"
    @test canon("A"^99) == "a"^99
    @test canon("A"^100) == "A"^100                   # the buffer is full: as it was
    plain = X.CtoName("plain")
    @test X.canonical_colour_name(plain) == plain
end

@testset "system colours (sdlcolour.c:67-88, 158-222)" begin
    @test rgb("sys_dialog_background") == 0xffcccccc
    @test rgb("sys_accent") == 0xff1e90ff
    # white, 0.3 of the way to (30, 144, 255): 188, 222 and 255
    @test rgb("sys_text_selection_background") == 0xffbcdeff
    origins = X.S_sdlcolour.origins
    @test member(origins, "sys_accent") == X.NAME_xpce
    @test member(origins, "sys_text_selection_background") == X.NAME_tint
    @test X.valInt(origins.size) == 17
end

@testset "the desktop (sdlcolour.c:118-145)" begin
    if !Sys.iswindows() && !Sys.isapple()
        withenv("XDG_CURRENT_DESKTOP" => "ubuntu:GNOME") do
            @test X.xdg_current_desktop("GNOME") && X.xdg_current_desktop("gnome")
            @test !X.xdg_current_desktop("KDE") && !X.xdg_current_desktop("GNO")
            @test !X.running_kde()
        end
        withenv(() -> (@test X.running_kde()), "XDG_CURRENT_DESKTOP" => "KDE")
        withenv(() -> (@test X.running_kde()), "KDE_FULL_SESSION" => "TRUE")
        withenv(() -> (@test !X.running_kde()), "KDE_FULL_SESSION" => "1")
    end
end

@testset "add_system_colour: a name that is there keeps its value (sdlcolour.c:67-88)" begin
    names = X.LoadColourNames()
    X.add_system_colour(names, "sys_test_kept", UInt32(7))
    X.add_system_colour(names, "sys_test_kept", UInt32(8))
    @test X.valInt(member(names, "sys_test_kept")) == 7
end

@testset "ws_reload_system_colours (sdlcolour.c:233-254)" begin
    X.realiseClass(X.GD.ClassColour)     # makes ColourTable (colour.c), which the loop reads (sdlcolour.c:231)
    @test X.ws_reload_system_colours() == 0
    names = X.LoadColourNames()
    X.appendHashTable(names, name("sys_link"), X.toInt(1))
    @test X.ws_reload_system_colours() == 1
    @test rgb("sys_link") == 0xff0000ee
end

@testset "ws_named_colour, ws_pixel_to_colour (sdlcolour.c:258-283, 318-330)" begin
    c = X.Colour(X.newObject(X.GD.ClassColour, name("cyan4")))
    c.rgba = X.DEFAULT
    @test X.ws_named_colour(c)
    @test X.valInt(c.rgba) == 0xff008b8b
    old, c.name = c.name, name("no_such_colour")
    c.rgba = X.DEFAULT
    @test !X.ws_named_colour(c)
    @test X.valInt(c.rgba) == 0xff7f7f7f
    @test X.ws_named_colour(c)                        # it has a value now
    c.name = old
    made = X.ws_pixel_to_colour(0xff010203)
    @test X.valInt(made.rgba) == 0xff010203
    @test X.pceColour2SDL_Color(made) === X.SDL_Color(1, 2, 3, 255)
end
