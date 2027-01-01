# ORIGINAL: test of packages/xpce/src/sdl/sdlnscolour.jl. XPCE.jl includes the file on MacOS only; here it is put into XPCE on every
# system. The expected values are worked out from sdlnscolour.m. A table stands for AppKit: no message to Objective-C, no block and no
# notification has ever run.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
isdefined(X, :S_sdlnscolour) ||
    Base.include(X, joinpath(@__DIR__, "..", "src", "sdl", "sdlnscolour.jl"))

const APPKIT = Dict{String, X.ns_rgba}()
foreach(Base.delete_method, methods(X.ns_srgb))
Core.eval(X, :(ns_srgb(s::String) = get($APPKIT, s, nothing)))
c4(r, g, b, a=1.0) = X.ns_rgba(r, g, b, a)
"The colours `resolve_colours` gives, by name."
function resolved()
    seen = Dict{String, NTuple{4, Int}}()
    X.resolve_colours((n, r, g, b, a, t) -> (t[n] = (r, g, b, a)), seen)
    return seen
end

@testset "the tables (sdlnscolour.m:63-146)" begin
    @test length(X.ns_colours) == 51 && allunique(X.ns_colours)
    @test length(X.sys_colours_sdlnscolour) == 17
    @test [n for (n, s) in X.sys_colours_sdlnscolour if s === nothing] ==
        ["sys_dialog_background", "sys_tooltip_background"]
    @test all(s -> s === nothing || s in X.ns_colours, last.(X.sys_colours_sdlnscolour))
end

@testset "mac_colour_name (sdlnscolour.m:210-243)" begin
    @test X.mac_colour_name("labelColor", 100) == "mac_label"
    @test X.mac_colour_name("selectedContentBackgroundColor", 100) ==
        "mac_selected_content_background"
    @test X.mac_colour_name("Color", 100) == "mac__color"                      # nothing would be left
    @test X.mac_colour_name("labelColor", 10) == "mac_label" &&
        X.mac_colour_name("labelColor", 9) === nothing
    @test X.mac_colour_name("", 4) === nothing && X.mac_colour_name("", 5) == "mac_"
end

@testset "clamp01, same_colour, ns_colour_rgba" begin
    @test X.clamp01.([-0.5, 0.25, 1.5]) == [0.0, 0.25, 1.0]
    @test X.same_colour(c4(0.5, 0.5, 0.5), c4(0.51, 0.49, 0.5)) &&
        !X.same_colour(c4(0.5, 0.5, 0.5), c4(0.5, 0.5, 0.52))
    empty!(APPKIT)
    APPKIT["x"] = c4(1.0, 0.0, 0.5, 0.5)
    @test X.ns_colour_rgba("x", nothing) == c4(1.0, 0.0, 0.5, 0.5)
    @test X.ns_colour_rgba("x", c4(0.0, 0.5, 0.5)) == c4(0.5, 0.25, 0.5, 1.0)
    @test X.ns_colour_rgba("y", nothing) === nothing
end

@testset "resolve_colours (sdlnscolour.m:271-392)" begin
    empty!(APPKIT)
    APPKIT["textColor"] = c4(0.0, 0.0, 0.0)
    @test resolved() == Dict("mac_text" => (0, 0, 0, 255))                     # no window background, no sys_*

    APPKIT["windowBackgroundColor"] = c4(0.5, 0.5, 0.5)
    APPKIT["textBackgroundColor"] = c4(1.0, 1.0, 1.0)
    d = resolved()
    @test d["mac_window_background"] == d["sys_dialog_background"] ==
        d["sys_tooltip_background"] == (128, 128, 128, 255)
    @test d["sys_window_background"] == (255, 255, 255, 255) &&
        !haskey(d, "sys_inactive") && !haskey(d, "sys_link")

    # both backgrounds alike: a fill over it
    APPKIT["textBackgroundColor"] = c4(0.5, 0.5, 0.5)
    @test resolved()["sys_dialog_background"] == (128, 128, 128, 255)
    APPKIT["secondarySystemFillColor"] = c4(0.0, 0.0, 0.0, 0.5)
    @test resolved()["sys_dialog_background"] == (64, 64, 64, 255)
end

@testset "inactive text stays visible on a button (sdlnscolour.m:325-352)" begin
    empty!(APPKIT)
    dialog = c4(0.0, 0.0, 0.0)
    @test X.inactive_colour(dialog) === nothing
    APPKIT["disabledControlTextColor"] = c4(1.0, 1.0, 1.0, 0.25)
    @test X.inactive_colour(dialog) == c4(0.25, 0.25, 0.25)
    APPKIT["controlColor"] = c4(1.0, 1.0, 1.0, 0.25)                           # as the text: composed over the button instead
    @test X.inactive_colour(dialog) == c4(0.4375, 0.4375, 0.4375)
end

@testset "a block without captured variables (the block ABI)" begin
    @test X.block_words(UInt(0x1000), UInt(7), UInt(9)) == (7, 1 << 28, 9, 0x1020, 0, 32)
end
