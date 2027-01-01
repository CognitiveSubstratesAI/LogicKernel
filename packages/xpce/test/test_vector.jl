# ORIGINAL: test of packages/xpce/src/adt/vector.jl. No xpce runs beside this one: every expected value is worked out from
# adt/vector.c at 8d0882112972. xpce's objects hold no terms.
#
# The sets "by hand" need h/, ker/object.jl and adt/vector.jl only: a vector without a class that holds numbers, which have no
# references. The sets named "after the boot" need all of xpce.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
# @nil is an object: the boot protects it (mkconstant), and an unprotected one stored in a vector counts a reference and reads the
# class of the vector, which one without a boot does not have. The sets "by hand" move and write @nil: it is protected here as after
# the boot (a later boot in this process writes its flags again).
X.setProtectedObj(X.NIL)

const ADDRESS = Ref(UInt(0x200000))
"A record for the struct behind `T` in fresh memory, without a class."
function fresh(::Type{T}) where {T}
    ADDRESS[] += 0x1000
    return T(X.instance(UInt(0), UInt(0), ADDRESS[], X.slotcount(T)))
end
int(i) = X.toInt(i)
num(x) =
    if x === nothing
        nothing
    elseif X.isNil(x)
        :nil
    else
        X.valInt(x)
    end
function vect(vals::Int...)
    v = fresh(X.PceVector)
    X.initialiseVectorv(v, length(vals), X.PceAny[int(i) for i in vals])
    return v
end
"The lowest index and the elements, @nil as `:nil`."
function elems(x)
    v = X.PceVector(x)
    n = X.valInt(v.size)
    return (num(X.getLowIndexVector(v)), [num(v.elements[i]) for i in 1:n])
end

@testset "by hand: set and get" begin
    v = vect(1, 2, 3)
    @test elems(v) == (1, [1, 2, 3]) && num(v.allocated) == 3 &&
        num(X.getHighIndexVector(v)) == 3
    @test num(X.getElementVector(v, int(2))) == 2
    @test X.getElementVector(v, int(0)) === nothing &&
        X.getElementVector(v, int(4)) === nothing
    # past the end: @nil between, twice the room or what is needed
    @test X.elementVector(v, int(5), int(9)) && elems(v) == (1, [1, 2, 3, :nil, 9])
    @test num(v.allocated) == 6
    @test X.elementVector(v, int(6), int(8)) && num(v.allocated) == 6 && num(v.size) == 6
    # before the start: the lowest index moves
    v = vect(1, 2)
    @test X.elementVector(v, int(-1), int(7)) && elems(v) == (-1, [7, :nil, 1, 2])
    @test num(X.getElementVector(v, int(-1))) == 7 &&
        num(X.getElementVector(v, int(2))) == 2
    @test num(X.getArgVector(v, int(1))) == 7 && X.getArgVector(v, int(5)) === nothing      # not by index
    @test num(X.getArityVector(v)) == 4
    @test num(X.getHeadVector(v)) == 7 && num(X.getTailVector(v)) == 2
    v = vect()
    @test v.elements === nothing && X.getHeadVector(v) === nothing &&
        X.getTailVector(v) === nothing
    @test X.elementVector(v, int(1), int(4)) && elems(v) == (1, [4])
end

@testset "by hand: fill, append, insert, shift, swap" begin
    v = vect()
    @test X.fillVector(v, int(7), int(2), int(4)) && elems(v) == (2, [7, 7, 7])
    @test X.fillVector(v, int(8), int(3), X.DEFAULT) && elems(v) == (2, [7, 8, 8])
    @test !X.fillVector(v, int(1), int(4), int(3)) && elems(v) == (2, [7, 8, 8])
    @test X.appendVector(v, 2, X.PceAny[int(1), int(2)]) && elems(v) == (2, [7, 8, 8, 1, 2])
    @test X.appendVector(v, 0, X.PceAny[]) && elems(v) == (2, [7, 8, 8, 1, 2])

    v = vect(1, 2, 3)
    @test X.insertVector(v, int(2), int(9)) && elems(v) == (1, [1, 9, 2, 3])
    @test X.insertVector(v, int(1), int(8)) && elems(v) == (1, [8, 1, 9, 2, 3])
    @test X.insertVector(v, int(7), int(4)) && elems(v) == (1, [8, 1, 9, 2, 3, :nil, 4])

    v = vect(1, 2, 3)
    @test X.shiftVector(v, int(1)) && elems(v) == (1, [:nil, 1, 2])
    @test X.shiftVector(v, int(-2)) && elems(v) == (1, [2, :nil, :nil])

    v = vect(1, 2, 3)
    @test X.swapVector(v, int(1), int(3)) && elems(v) == (1, [3, 2, 1])
    @test !X.swapVector(v, int(1), int(4)) && !X.swapVector(v, int(0), int(1)) &&
        elems(v) == (1, [3, 2, 1])
    @test num(X.getIndexVector(vect(5, 6, 5), int(5))) == 1 &&
        num(X.getRindexVector(vect(5, 6, 5), int(5))) == 3
    @test X.getIndexVector(v, int(9)) === nothing &&
        X.getRindexVector(v, int(9)) === nothing
    @test X.clearVector(v) && v.elements === nothing && elems(v) == (1, [])
end

@testset "by hand: range" begin
    # highIndexVector and lowIndexVector as they are written: a higher end is filled up to inc(high), and cutting the start
    # keeps the offset
    v = vect(1, 2, 3)
    @test X.rangeVector(v, X.DEFAULT, int(2)) && elems(v) == (1, [1, 2]) &&
        num(v.allocated) == 2
    @test X.rangeVector(v, X.DEFAULT, int(4)) && elems(v) == (1, [1, 2, :nil, :nil, :nil])
    @test X.rangeVector(v, X.DEFAULT, int(0)) && elems(v) == (1, [])
    v = vect(1, 2, 3, 4)
    @test X.rangeVector(v, int(3), X.DEFAULT) && elems(v) == (1, [3])
    v = vect(1, 2)
    @test X.rangeVector(v, int(-1), X.DEFAULT) && elems(v) == (-1, [:nil, :nil, 1, 2])
end

@testset "by hand: get_range" begin
    range(v, from, to) =
        (f=Ref(0); t=Ref(0); X.get_range(v, from, to, f, t) ? (f[], t[]) : nothing)
    v = vect(1, 2, 3, 4, 5)
    D = X.DEFAULT
    @test range(v, D, D) == (1, 5) && range(v, int(3), D) == (3, 5) &&
        range(v, int(-2), D) == (1, 5)
    @test range(v, int(6), D) === nothing && range(v, D, int(0)) === nothing
    @test range(v, D, int(9)) == (1, 5) && range(v, D, int(2)) == (1, 2)
    @test range(v, int(9), int(-3)) == (5, 1) && range(v, int(2), int(4)) == (2, 4)
    @test range(vect(), D, D) === nothing
end

@testset "tables" begin
    @test length(X.vector_decls.variables) == 4
    @test length(X.vector_decls.send_methods) == 14 &&
        length(X.vector_decls.get_methods) == 13
    @test X.vector_decls.term_arity == X.ARGC_UNKNOWN
end

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
newvect(vals::Int...) = X.PceVector(new(:ClassVector, (int(i) for i in vals)...))

@testset "after the boot: new vectors" begin
    v = newvect(1, 2, 3)
    @test elems(v) == (1, [1, 2, 3])
    c = X.getCopyVector(v)
    @test c != v && elems(c) == (1, [1, 2, 3]) && X.equalVector(v, c) &&
        !X.equalVector(v, newvect(1, 2))
    @test !X.equalVector(v, newvect(1, 2, 4))
    X.elementVector(v, int(-1), int(7))
    @test elems(X.getCopyVector(v)) == (-1, [7, :nil, 1, 2, 3])         # with its offset
    # <-slice counts from the vector's own first index; the result starts at 1
    @test elems(X.getSliceVector(v, int(-1), int(3))) == (1, [7, :nil, 1])
    @test elems(X.getSliceVector(v, int(-9), int(10))) == (1, [7, :nil])     # -9 to 0
    @test elems(X.getSliceVector(v, int(2), X.DEFAULT)) == (1, [2, 3])
    @test elems(X.getSliceVector(v, int(4), X.DEFAULT)) == (1, [])
    v = X.createVectorv(2, X.PceAny[int(1), int(2)])
    @test elems(v) == (1, [1, 2]) && X.classOfObject(v) == X.GD.ClassVector
end

@testset "after the boot: references" begin
    a = new(:ClassPoint)
    X.lockObj(a)
    v = X.PceVector(new(:ClassVector, a, a))
    @test X.refsObject(a) == 2
    @test X.elementVector(v, int(1), int(3)) && X.refsObject(a) == 1
    @test X.elementVector(v, int(8), a) && X.refsObject(a) == 2         # with new memory for the elements
    @test X.shiftVector(v, int(-2)) && X.refsObject(a) == 1             # the one shifted out
    @test X.clearVector(v) && X.refsObject(a) == 0
end

@testset "after the boot: code" begin
    v = newvect(1, 2, 3, 4)
    yes, no = new(:ClassAnd), new(:ClassOr)
    @test X.forAllVector(v, yes, X.DEFAULT, X.DEFAULT) &&
        !X.forAllVector(v, no, X.DEFAULT, X.DEFAULT)
    @test X.forSomeVector(v, no, X.DEFAULT, X.DEFAULT) &&
        X.forAllVector(newvect(), no, X.DEFAULT, X.DEFAULT)
    @test num(X.getFindVector(v, yes, int(3), int(1))) == 3 &&
        X.getFindVector(v, no, X.DEFAULT, X.DEFAULT) === nothing
    found = X.getFindAllVector(v, yes, int(3), int(1))                  # downwards
    @test [num(X.getNth1Chain(found, int(i))) for i in 1:X.valInt(found.size)] == [3, 2, 1]
    # a code that always fails says "larger": the elements from the second on are turned round (see test_chain.jl)
    @test X.sortVector(v, no, int(2), X.DEFAULT) && elems(v) == (1, [1, 4, 3, 2])
end

@testset "after the boot: code gets the elements as arguments" begin
    v = newvect(1, 2, 3)
    yes = X.Code(new(:ClassAnd))
    forward(xs...) = X.forwardVectorCodev(yes, length(xs), X.PceAny[xs...])
    v_ = X.instance(v)
    @test forward(int(9), v_) && forward(int(9), v_, int(3))
    @test forward(int(9), int(8), v_, int(4))            # more than there are: one argument less
    # C reads before and behind the elements
    @test_throws BoundsError forward(int(9), v_, int(-1))
    @test_throws BoundsError X.shiftVector(v, int(4))
end
