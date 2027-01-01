# ORIGINAL: test of packages/xpce/src/fmt/layoutitf.jl. The expected values are worked out from layoutitf.c (no xpce runs here).
include("booted_boxes.jl")

interface(gr) = held(X.LayoutInterface(new(:ClassLayoutInterface, gr)))

@testset "make" begin                                      # layoutitf.c initialiseLayoutInterface, getConvertLayoutInterface
    b = box(0, 0, 30, 20)
    itf = interface(b)
    @test itf.image == b && b.layout_interface == itf
    @test X.getConvertLayoutInterface(X.NIL, b) === nothing
end

@testset "unlink" begin                                    # layoutitf.c unlinkLayoutInterface
    b = box(0, 0, 30, 20)
    itf = interface(b)
    @test X.unlinkLayoutInterface(itf) && X.isNil(b.layout_interface)
    itf.image = X.NIL
    @test X.unlinkLayoutInterface(itf)
end

@testset "the area changes" begin                          # layoutitf.c changedAreaLayoutInterface
    itf = interface(box(0, 0, 30, 20))
    @test X.isNil(itf.layout_manager) && X.changedAreaLayoutInterface(itf)
    tab = held(X.Table(new(:ClassTable)))
    X.@assign itf layout_manager tab
    X.@assign tab request_compute X.NIL
    @test X.changedAreaLayoutInterface(itf) && tab.request_compute == X.ON
    X.@assign tab request_compute X.NAME_computing         # the manager itself moves it
    @test X.changedAreaLayoutInterface(itf) && tab.request_compute == X.NAME_computing
    X.@assign itf layout_manager X.NIL
    X.@assign tab request_compute X.NIL
end
