# ORIGINAL: test of packages/xpce/src/sdl/sdlmenubar.jl. The expected values are worked out from sdlmenubar.c, which is for
# MacOS only, and from the inline functions of sdlmenubar.h for the other systems.
include("booted_sdl.jl")

if Sys.isapple()
    @testset "parse_accelerator (sdlmenubar.c:270-460)" begin
        function parsed(s)
            key, mods = Ref(""), Ref(UInt32(0))
            return X.parse_accelerator(s, key, 32, mods) ? (key[], Int(mods[])) : key[]
        end
        cmd, shift, ctrl = Int(X.PCE_MOD_COMMAND),
        Int(X.PCE_MOD_SHIFT),
        Int(X.PCE_MOD_CONTROL)
        @test parsed("Shift-Ctrl-M") == ("m", cmd | shift) && parsed("⌘M") == ("m", cmd)
        @test parsed("Ctrl-Cmd-<cursor_left>") == ("\uf702", cmd | ctrl)
        @test parsed("F5") == ("\uf708", 0) && parsed("<f12>") == ("\uf70f", 0)
        @test parsed("Cmd-RET") == ("\r", cmd) && parsed("Alt-.") == "" && parsed("a") == ""
        @test parsed("\\ex") == "" && parsed("^X ^S") == "" && parsed("<other>") == ""
    end
else
    @testset "no native menu bar (sdlmenubar.h)" begin
        ev = user_event(X.MY_EVENT_MENU)
        @test !X.ws_menubar_event(ev) && !X.ws_menubar_key_equivalent(ev) &&
            !isdefined(X, :parse_accelerator)
    end
end
