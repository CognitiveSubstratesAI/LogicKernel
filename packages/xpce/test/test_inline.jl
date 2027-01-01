# ORIGINAL: S13X01's test of packages/xpce/src/ker/inline.jl. No xpce runs beside this one, so every expected value is worked
# out from ker/inline.c and h/kernel.h at 8d0882112972. xpce's objects hold no terms.
#
# The first sets need only h/, ker/inline.jl, ker/thread.jl and ker/object.jl; those named "after the boot" need all of xpce.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
const GD = X.GD

"A record for the struct behind `T` at `address`, without a class."
function fresh(::Type{T}, address::Integer=0x1000) where {T}
    return T(X.instance(UInt(0), UInt(0), UInt(address), X.slotcount(T)))
end
"A class that is in no table, with its place in the numbering of the hierarchy."
function handclass(tree_index::Int, neighbour_index::Int)
    class = fresh(X.Class)
    class.tree_index = tree_index
    class.neighbour_index = neighbour_index
    return class
end
"An object of `class`."
function made(::Type{T}, class) where {T}
    o = fresh(T)
    X.initHeaderObj(o, class)
    return o
end
int(i) = X.toInt(i)

@testset "instance of" begin
    # the sub-classes of a class are numbered tree_index + 1 up to neighbour_index - 1
    super = handclass(1, 4)
    sub = handclass(3, 4)
    next = handclass(4, 5)
    before = handclass(0, 9)
    for f in (X.instanceOfObject, X.objectIsInstanceOf)
        @test f(made(X.Area, super), super)
        @test f(made(X.Area, sub), super)
        @test !f(made(X.Area, next), super)
        @test !f(made(X.Area, before), super)
        @test !f(made(X.Area, super), sub)
    end
    # a class without numbers yet is an instance's class by identity only
    unnumbered = handclass(0, 0)
    @test X.instanceOfObject(made(X.Area, unnumbered), unnumbered)
    @test !X.instanceOfObject(int(3), super)
    @test !X.instanceOfObject(nothing, super)
end

@testset "proper objects" begin
    a = fresh(X.Area)
    @test !X.isProperObject(a)                  # no OBJ_MAGIC in the flags
    X.initHeaderObj(a, handclass(0, 0))
    @test X.isProperObject(a)
    @test !X.isProperObject(int(1))
    @test !X.isProperObject(nothing)
end

@testset "look up in a hash table" begin
    # hashKey(): (address >> 2) & (buckets - 1), so these four keys belong in the last of 4 buckets
    k1, k2, k3, k4 = (fresh(X.Area, a) for a in (0x0c, 0x1c, 0x2c, 0x3c))
    ht = fresh(X.HashTable)
    ht.buckets = 4
    ht.symbols = [X.symbol(nothing, nothing) for _ in 1:4]
    @test X.getMemberHashTable(ht, k1) === nothing

    ht.symbols[4] = X.symbol(k1, int(1))
    @test X.getMemberHashTable(ht, k1) === int(1)
    @test X.getMemberHashTable(ht, k2) === nothing
    # a collision goes on at the start of the table
    ht.symbols[1] = X.symbol(k2, int(2))
    ht.symbols[2] = X.symbol(k3, int(3))
    @test X.getMemberHashTable(ht, k2) === int(2)
    @test X.getMemberHashTable(ht, k3) === int(3)
    @test X.getMemberHashTable(ht, k4) === nothing
end

@testset "references from code" begin
    a = made(X.Area, handclass(0, 0))
    X.addRefObj(a)
    X.addCodeReference(a)
    X.addCodeReference(a)
    @test X.codeRefsObject(a) == 2
    @test X.refsObject(a) == 1
    X.delCodeReference(a)
    @test X.codeRefsObject(a) == 1
    X.delCodeReference(a)
    @test X.instance(a).references == 1
end

@testset "execute code and functions" begin
    seen = Tuple{Int, Int}[]
    mode() = X.TheThreadData().service_mode
    note(o) = push!(seen, (X.codeRefsObject(o), mode()))
    class = handclass(0, 0)
    class.send_function = X.SendFunc(c -> (note(c); true))
    class.get_function = X.GetFunc(f -> (note(f); int(7)))
    user = X.TheThreadData().service_mode = X.PCE_EXEC_USER

    c = made(X.Code, class)
    @test X.executeCode(c)
    @test seen == [(1, X.PCE_EXEC_USER)]        # one code reference while it runs
    @test X.codeRefsObject(c) == 0
    c.dflags = X.D_SERVICE
    @test X.executeCode(c)
    @test seen[2] == (1, X.PCE_EXEC_SERVICE)
    @test mode() == user

    empty!(seen)
    f = made(X.PceFunction, class)
    @test X.getExecuteFunction(f) === int(7)
    f.dflags = X.D_SERVICE
    @test X.getExecuteFunction(f) === int(7)
    @test seen == [(1, X.PCE_EXEC_USER), (1, X.PCE_EXEC_SERVICE)]
    @test mode() == user

    class.send_function = X.SendFunc(c -> false)
    @test !X.executeCode(c)

    # only an object with F_ACTIVE is a function
    @test X.expandCodeArgument(int(3)) === int(3)
    @test X.expandCodeArgument(f) == f
    X.setFlag(f, X.F_ACTIVE)
    @test X.expandCodeArgument(f) === int(7)
end

# in a test set: a boot that breaks is a failed test, not a file that does not load
@testset "the boot" begin
    @test (GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[]); true)
end

@testset "after the boot: forward arguments to code" begin
    seen = Vector{X.PceAny}[]
    class = X.getSubClassClass(GD.ClassBlock, X.CtoName("block_x01"))
    b = X.Block(X.newObject(class))
    arg(i) = X.getValueVar(GD.ARG[i])                          # kernel.h:1387: a var has no value of its own
    outside = arg(1)

    class.send_function = X.SendFunc(_ -> (push!(seen, [arg(1), arg(2)]); true))
    @test X.isNil(b.parameters)
    @test X.forwardBlockv(b, 2, X.PceAny[int(1), int(2)])
    @test seen[1] == [int(1), int(2)]
    @test arg(1) == outside                     # popVarEnvironment()

    # the parameters take the first arguments, @arg1 ... the rest
    v = X.Var(X.newObject(GD.ClassVar))
    p = X.Block(X.newObject(class, v))
    class.send_function = X.SendFunc(_ -> (push!(seen, [X.getValueVar(v), arg(1)]); true))
    @test X.forwardBlockv(p, 2, X.PceAny[int(5), int(6)])
    @test seen[2] == [int(5), int(6)]

    # forwardCodev() sends only class block itself there: a sub-class gets @arg1 ...
    @test X.forwardCodev(p, 1, X.PceAny[int(8)])
    @test seen[3][2] == int(8)
end

@testset "after the boot: checked values" begin
    @test X.checkType(int(3), GD.TypeInt, X.NIL) === int(3)
    @test X.checkType(X.NAME_x, GD.TypeInt, X.NIL) === nothing
    @test X.checkSelector(X.NAME_append) == X.NAME_append
    @test X.checkSelector(X.newObject(GD.ClassString, X.CtoName("append"))) == X.NAME_append
end
