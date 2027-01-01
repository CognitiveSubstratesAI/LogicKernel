# ORIGINAL: test of packages/xpce/src/sdl/sdlnsmenu.jl. XPCE.jl includes the file on MacOS only; here it is put into XPCE on every
# system. The expected values are read from sdlnsmenu.m. Nothing here sends a message to Objective-C: the three classes, the menus and
# the key equivalents have never run.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
for stem in ("sdlnscolour", "sdlnsmenu")
    isdefined(X, Symbol("S_", stem)) ||
        Base.include(X, joinpath(@__DIR__, "..", "src", "sdl", stem * ".jl"))
end

@testset "modifiers, there and back (sdlnsmenu.m, NSEvent.h)" begin
    @test X.ns_modifiers(0) === UInt(0)
    @test X.ns_modifiers(X.PCE_MOD_SHIFT) == 0x20000 &&
        X.ns_modifiers(X.PCE_MOD_CONTROL) == 0x40000
    @test X.ns_modifiers(X.PCE_MOD_OPTION) == 0x80000 &&
        X.ns_modifiers(X.PCE_MOD_COMMAND) == 0x100000
    @test all(m -> X.pce_modifiers(X.ns_modifiers(m)) == m, 0:15)
    @test X.pce_modifiers(UInt(0x10000)) == 0                                  # caps lock is none of them
end

@testset "what the runtime is told (objc.h, runtime.h, message.h)" begin
    @test X.objc_bool_type(:x86_64) == "c" && X.objc_bool_type(:aarch64) == "B"
    @test sizeof(X.objc_super) == 16 && fieldoffset(X.objc_super, 2) == 8 &&
        X.OBJC_ASSOCIATION_RETAIN == 0o1401
end

@testset "the title of an item (sdlnsmenu.m, populate_menu)" begin
    item(title, key, shortcut) = X.pce_menu_item(
        title, key, shortcut, 0, X.PCE_MI_NORMAL, true, false, false, nothing, nothing
    )
    @test X.item_title(item("Save", "", "")) == "Save"
    @test X.item_title(item("Save", "", "^X ^S")) == "Save   ^X ^S"
    @test X.item_title(item("Save", "s", "^X ^S")) == "Save"
end

@testset "without a menu bar nothing happens" begin
    S = X.S_sdlnsmenu
    @test S.main_menu == C_NULL && S.installed_mb === nothing && isempty(S.payloads)
    @test X.ns_menubar_owns_key("s", X.PCE_MOD_COMMAND) === false
    @test X.ns_menubar_install(nothing) === nothing &&
        X.ns_menubar_dirty(nothing) === nothing
    @test X.ns_menubar_forget(nothing) === nothing
end
