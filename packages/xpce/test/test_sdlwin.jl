# ORIGINAL: test of packages/xpce/src/win/sdlwin.jl. The expected values are worked out from sdlwin.c (no xpce runs here).
include("booted_windows.jl")

note(:attachSdlLayer, true)
note(:detachSdlLayer, true)

@testset "layers" begin                                    # sdlwin.c
    sw = held(X.SdlWindow(new(:ClassSdlWindow, X.DEFAULT, size_(30, 40))))
    @test numbers(sw.area) == (0, 0, 30, 40) && isempty(values_of(sw.layers))
    layer = record(X.SdlLayer, :ClassSdlLayer)
    drawn()
    @test X.appendSdlWindow(sw, layer) && X.deleteSdlWindow(sw, layer)
    @test drawn() ==
        [(:attachSdlLayer, sw, sw.layers, layer), (:detachSdlLayer, sw, sw.layers, layer)]
    X.appendChain(sw.layers, layer)
    X.@assign layer device sw
    layers = held(sw.layers)
    @test X.unlinkSdlWindow(sw) && X.isNil(layer.device) && isempty(values_of(layers))
end
