# ORIGINAL: test of packages/xpce/src/fmt/layoutmgr.jl. The expected values are worked out from layoutmgr.c (no xpce runs here).
include("booted_boxes.jl")

manager() = held(X.LayoutManager(new(:ClassLayoutManager)))

@testset "attach and detach" begin                         # layoutmgr.c attach-, detach-, unlinkLayoutManager
    mgr, dev = manager(), device()
    @test X.isNil(mgr.device) && X.isNil(mgr.request_compute)
    @test X.detachLayoutManager(mgr) && X.unlinkLayoutManager(mgr)
    @test X.layoutManagerDevice(dev, mgr) && mgr.device == dev && dev.layout_manager == mgr
    other = manager()
    @test X.layoutManagerDevice(dev, other) && X.isNil(mgr.device) && other.device == dev
    @test X.unlinkLayoutManager(other) && X.isNil(dev.layout_manager)
end

@testset "a request" begin                                 # layoutmgr.c requestComputeLayoutManager
    mgr, dev = manager(), device()
    @test X.requestComputeLayoutManager(X.NIL, X.DEFAULT)  # nothing to ask
    X.layoutManagerDevice(dev, mgr)
    X.@assign dev request_compute X.NIL
    @test X.requestComputeLayoutManager(mgr, X.DEFAULT)
    @test mgr.request_compute == X.ON && X.notNil(dev.request_compute)
    X.@assign mgr request_compute X.NAME_computing         # @default asks for nothing new, another value does
    @test X.requestComputeLayoutManager(mgr, X.DEFAULT) &&
        mgr.request_compute == X.NAME_computing
    @test X.requestComputeLayoutManager(mgr, X.ON) && mgr.request_compute == X.ON
end

@testset "compute" begin                                   # layoutmgr.c computeLayoutManager, ComputeLayoutManager
    mgr = manager()
    X.@assign mgr request_compute X.ON
    @test X.ComputeLayoutManager(mgr) && X.isNil(mgr.request_compute)
    @test X.ComputeLayoutManager(mgr) && X.isNil(mgr.request_compute)
end
