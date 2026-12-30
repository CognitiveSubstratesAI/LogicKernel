# ORIGINAL: S13X01's test of packages/xpce/src/ker/programobject.jl. No xpce runs beside this one, so every expected value is
# worked out from ker/programobject.c and the flags of h/kernel.h (466 to 506) at 8d0882112972. xpce's objects hold no terms.
# The set "after the boot" needs all of xpce.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
const GD = X.GD

"A record for the struct behind `T`, without a class."
fresh(::Type{T}) where {T} = T(X.instance(UInt(0), UInt(0), UInt(0x1000), X.slotcount(T)))

@testset "the flags word" begin
    po = fresh(X.ProgramObject)
    @test X.initialiseProgramObject(po)
    # makeDFlag(n) is bit n, above the tag bit: ZERO is 1, D_SYSTEM bit 7
    @test po.dflags == 0x81

    X.setDFlagProgramObject(po, X.D_SERVICE)
    @test po.dflags == 0x81 | UInt(1) << 23
    X.clearDFlagProgramObject(po, X.D_SYSTEM)
    @test po.dflags == 0x01 | UInt(1) << 23

    # an object loaded from a file of an old version
    var = fresh(X.Variable)
    var.name = X.NAME_name
    @test X.initialiseNewSlotProgramObject(po, var)
    @test po.dflags == 0x01 | UInt(1) << 23
    var.name = X.NAME_dflags
    @test X.initialiseNewSlotProgramObject(po, var)
    @test po.dflags == 0x01
end

@testset "ports" begin
    @test X.nameToTraceFlag(X.NAME_enter) == UInt(1) << 1
    @test X.nameToTraceFlag(X.NAME_exit) == UInt(1) << 2
    @test X.nameToTraceFlag(X.NAME_fail) == UInt(1) << 3
    @test X.nameToTraceFlag(X.NAME_full) == 0x0e
    @test X.nameToTraceFlag(X.DEFAULT) == 0x0e
    @test X.nameToBreakFlag(X.NAME_enter) == UInt(1) << 4
    @test X.nameToBreakFlag(X.NAME_exit) == UInt(1) << 5
    @test X.nameToBreakFlag(X.NAME_fail) == UInt(1) << 6
    @test X.nameToBreakFlag(X.NAME_full) == 0x70
    @test X.nameToBreakFlag(X.DEFAULT) == 0x70
end

@testset "clear and ask" begin
    po = fresh(X.ProgramObject)
    X.initialiseProgramObject(po)
    @test X.getSystemProgramObject(po) == X.ON
    @test X.systemProgramObject(po, X.OFF)
    @test X.getSystemProgramObject(po) == X.OFF
    @test X.systemProgramObject(po, X.ON)
    @test X.getSystemProgramObject(po) == X.ON

    X.setDFlag(po, X.D_TRACE | X.D_BREAK)
    @test X.traceProgramObject(po, X.NAME_exit, X.OFF)
    @test X.getTraceProgramObject(po, X.NAME_exit) == X.OFF
    @test X.getTraceProgramObject(po, X.NAME_enter) == X.ON
    @test X.getTraceProgramObject(po, X.DEFAULT) == X.ON        # one port is enough
    @test X.getBreakProgramObject(po, X.NAME_exit) == X.ON
    @test X.breakProgramObject(po, X.DEFAULT, X.OFF)
    @test X.getBreakProgramObject(po, X.DEFAULT) == X.OFF
    @test X.getTraceProgramObject(po, X.NAME_fail) == X.ON
end

@testset "declaration" begin
    decls = X.programObject_decls
    @test (decls.nvar, decls.nsend, decls.nget, decls.nclassvars) == (1, 5, 3, 0)
    @test decls.term_arity == 0
end

GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

@testset "after the boot: set a port" begin
    po = X.ProgramObject(X.newObject(GD.ClassProgramObject))
    X.debuggingPce(GD.PCE, X.OFF)
    @test X.traceProgramObject(po, X.NAME_enter, X.DEFAULT)     # everything but @off sets
    @test X.getTraceProgramObject(po, X.NAME_enter) == X.ON
    @test X.getTraceProgramObject(po, X.NAME_fail) == X.OFF
    @test GD.PCEdebugging                                       # and turns debugging on
    X.debuggingPce(GD.PCE, X.OFF)
    @test X.breakProgramObject(po, X.NAME_fail, X.ON)
    @test X.getBreakProgramObject(po, X.NAME_fail) == X.ON
    @test X.getBreakProgramObject(po, X.NAME_enter) == X.OFF
    @test GD.PCEdebugging
    X.debuggingPce(GD.PCE, X.OFF)
    @test !GD.PCEdebugging
end
