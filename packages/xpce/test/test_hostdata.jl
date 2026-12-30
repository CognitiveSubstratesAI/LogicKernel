# ORIGINAL: class host_data (packages/xpce/src/itf/hostdata.c). The expected values are read from hostdata.c, whose lines are named.
include("booted_streams.jl")

"A handle of the host (C: a `void *`)."
struct Handle <: X.HostPointer
    n::Int
end
data(n, flags=0) = X.CtoHostData(X.GD.ClassHostMethod, Handle(n), flags)

@testset "a host_data object (hostdata.c:42-60)" begin
    class = X.GD.ClassHostMethod
    first_ = X.cToPceHostData(Handle(7))                         # interface.c: realises the class
    @test X.classOfObject(first_) == class && class.super_class == X.GD.ClassHostData
    @test X.onFlag(first_, X.F_ANSWER)

    made = X.valInt(class.no_created)
    hd = data(8)
    @test X.valInt(class.no_created) == made + 1
    @test X.isHostData(hd) && X.onFlag(hd, X.F_NOTANY) && !X.onFlag(hd, X.F_CREATING) &&
        !X.onFlag(hd, X.F_ANSWER)
    @test X.getHostDataHandle(hd) == Handle(8)
    X.setHostDataHandle(hd, Handle(9))
    @test X.getHostDataHandle(hd) == Handle(9)
    # NULL for what is no host_data
    @test X.getHostDataHandle(X.GD.PCE) === nothing &&
        X.getHostDataHandle(int(3)) === nothing

    X.makeAnyHostData(hd)                                        # hostdata.c:100-103
    @test !X.onFlag(hd, X.F_NOTANY) && X.isHostData(hd)
end

@testset "freeing it (hostdata.c:78-97)" begin
    class = X.GD.ClassHostMethod
    freed() = X.valInt(class.no_freed)
    hd, n = data(1), freed()
    X.addRefObj(hd)
    @test X.freeHostData(hd) === false && freed() == n &&
        X.getHostDataHandle(hd) == Handle(1)
    X.delRefObj(hd)
    @test X.freeHostData(hd) === true && freed() == n + 1
    # one that is freed already is not counted again
    hd = data(2)
    X.setFlag(hd, X.F_FREED)
    @test X.freeHostData(hd) === true && freed() == n + 1
end

@testset "->initialise is an error (hostdata.c:113-124)" begin
    @test caught(
        () -> X.initialiseHostData(data(1), nothing), X.NAME_cannotCreateInstances
    ) ==
        (false, X.NAME_cannotCreateInstances)
end

@testset "<-print_name has room for 24 characters (hostdata.c:127-137)" begin
    # a record like data(3) at this address
    function at(address)
        hd = data(3)
        o = X.instance(hd.flags, UInt(0), UInt(address), X.slotcount(X.HostData))
        o.class = hd.class
        return X.HostData(o)
    end
    # PointerToInt: the address by 8
    @test chars(X.getPrintNameHostData(at(8 * 4321))) == "@4321/host_method"
    @test chars(X.getPrintNameHostData(at(8 * 1234567890123))) == "@1234567890123/host_meth"
end

@testset "the class tables (hostdata.c:145-207)" begin
    @test (length(X.var_host_data), length(X.send_host_data), length(X.get_host_data)) ==
        (1, 1, 1)
    @test X.rc_host_data === nothing && X.host_data_decls.term_arity == 1 &&
        X.host_data_termnames == [X.NAME_handle]
    @test X.host_method_decls.term_arity == X.ARGC_INHERIT
end
