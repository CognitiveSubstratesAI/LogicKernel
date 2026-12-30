# ORIGINAL: test of packages/xpce/src/adt/chain.jl. No xpce runs beside this one: every expected value is worked out from
# adt/chain.c at 8d0882112972. xpce's objects hold no terms.
#
# The sets "by hand" take a chain without a class that holds numbers, which have no
# references. The sets named "after the boot" need all of xpce.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
# booted before every set: an unbooted NIL is not protected, and a cell that drops it would count a reference on a chain without class
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

const ADDRESS = Ref(UInt(0x100000))
"A record for the struct behind `T` in fresh memory, without a class."
function fresh(::Type{T}) where {T}
    ADDRESS[] += 0x1000
    return T(X.instance(UInt(0), UInt(0), ADDRESS[], X.slotcount(T)))
end
int(i) = X.toInt(i)
function chain(vals::Int...)
    ch = fresh(X.Chain)
    X.initialiseChainv(ch, length(vals), X.PceAny[int(v) for v in vals])
    return ch
end
"The numbers in a chain, with a look at what must hold of every chain: `size`, `tail` and the end of the cells."
function elems(ch)
    r = Int[]
    last = X.NILCell
    c = X.Chain(ch).head
    while X.notNil(c)
        push!(r, X.valInt(c.value))
        last = c
        c = c.next
    end
    @test X.valInt(X.Chain(ch).size) == length(r)
    @test X.Chain(ch).tail === last
    return r
end
num(x) = x === nothing ? nothing : X.valInt(x)
curno(ch) = num(X.getCurrentNoChain(ch))

@testset "by hand: make, append, prepend, insert" begin
    ch = chain(1, 2, 3)
    @test elems(ch) == [1, 2, 3] && X.isNil(ch.current)
    @test elems(chain()) == [] && X.emptyChain(chain()) && !X.emptyChain(ch)
    @test X.prependChain(ch, int(0)) && X.appendChain(ch, int(4))
    @test elems(ch) == [0, 1, 2, 3, 4]
    @test X.addChain(ch, int(3)) && elems(ch) == [0, 1, 2, 3, 4]        # is a member
    @test X.addChain(ch, int(7)) && elems(ch) == [7, 0, 1, 2, 3, 4]     # else prepended

    # before the current cell; the new cell becomes the current one
    ch = chain(1, 2, 3)
    @test X.currentNoChain(ch, int(2)) && X.insertChain(ch, int(9))
    @test elems(ch) == [1, 9, 2, 3] && curno(ch) == 2
    # no current cell: at the end; the first cell current: at the start, and it stays current
    ch = chain(1, 2)
    @test X.insertChain(ch, int(8)) && elems(ch) == [1, 2, 8]
    X.currentNoChain(ch, int(1))
    @test X.insertChain(ch, int(7)) && elems(ch) == [7, 1, 2, 8] && curno(ch) == 2

    ch = chain(1, 2, 3)
    @test X.insertAfterChain(ch, int(9), int(2)) && elems(ch) == [1, 2, 9, 3]
    @test X.insertAfterChain(ch, int(8), int(3)) && elems(ch) == [1, 2, 9, 3, 8]
    @test X.insertAfterChain(ch, int(7), X.NIL) && elems(ch) == [7, 1, 2, 9, 3, 8]
    @test !X.insertAfterChain(ch, int(6), int(55)) && elems(ch) == [7, 1, 2, 9, 3, 8]

    ch = chain(1, 2, 3)
    @test X.insertBeforeChain(ch, int(9), int(2)) && elems(ch) == [1, 9, 2, 3]
    @test X.insertBeforeChain(ch, int(8), int(1)) && elems(ch) == [8, 1, 9, 2, 3]
    @test X.insertBeforeChain(ch, int(7), int(55)) && elems(ch) == [8, 1, 9, 2, 3, 7]
end

@testset "by hand: delete, truncate, clear" begin
    ch = chain(1, 2, 1, 3)
    X.currentNoChain(ch, int(2))
    @test X.deleteChain(ch, int(1)) && elems(ch) == [2, 1, 3] && curno(ch) == 1     # the first one only
    @test X.deleteChain(ch, int(2)) && elems(ch) == [1, 3] && X.isNil(ch.current)
    @test X.deleteChain(ch, int(3)) && elems(ch) == [1]
    @test !X.deleteChain(ch, int(3)) && X.deleteChain(ch, int(1)) && elems(ch) == []
    @test !X.deleteChain(ch, int(1))

    ch = chain(5, 1, 5, 5, 2)
    @test X.deleteAllChain(ch, int(5)) && elems(ch) == [1, 2]

    ch = chain(1, 2, 3, 4, 5)
    X.currentNoChain(ch, int(4))
    @test X.truncateChain(ch, int(3)) && elems(ch) == [1, 2, 3] && X.isNil(ch.current)
    @test X.truncateChain(ch, int(9)) && elems(ch) == [1, 2, 3]
    @test X.truncateChain(ch, int(0)) && elems(ch) == []

    ch = chain(4, 5)
    @test num(X.getDeleteHeadChain(ch)) == 4 && elems(ch) == [5]
    @test X.clearChain(ch) && elems(ch) == [] && X.getDeleteHeadChain(ch) === nothing
end

@testset "by hand: the current cell, next and previous" begin
    ch = chain(4, 5, 6)
    @test X.getCurrentChain(ch) === nothing && curno(ch) === nothing
    @test !X.currentChain(ch, int(7)) && X.currentChain(ch, int(5)) && curno(ch) == 2
    @test num(X.getCurrentChain(ch)) == 5
    # without an argument: the current value, and one step on
    @test num(X.getNextChain(ch, X.DEFAULT)) == 5 && num(X.getNextChain(ch, X.DEFAULT)) == 6
    @test X.getNextChain(ch, X.DEFAULT) === nothing
    @test num(X.getNextChain(ch, int(4))) == 5 && X.getNextChain(ch, int(6)) === nothing
    @test num(X.getPreviousChain(ch, int(6))) == 5 &&
        X.getPreviousChain(ch, int(4)) === nothing
    @test X.currentNoChain(ch, int(3)) && curno(ch) == 3 && !X.currentNoChain(ch, int(4))
    @test X.currentNoChain(ch, int(0)) && curno(ch) === nothing
    @test X.currentChain(ch, X.NIL) && X.isNil(ch.current)
end

@testset "by hand: order" begin
    ch = chain(1, 2, 3, 4)
    @test X.moveAfterChain(ch, int(1), int(3)) && elems(ch) == [2, 3, 1, 4]
    @test X.moveAfterChain(ch, int(4), int(1)) && elems(ch) == [2, 3, 1, 4]        # already there
    @test X.moveAfterChain(ch, int(2), int(4)) && elems(ch) == [3, 1, 4, 2]
    @test X.moveAfterChain(ch, int(4), X.DEFAULT) && elems(ch) == [4, 3, 1, 2]      # to the head
    @test !X.moveAfterChain(ch, int(4), int(4)) && !X.moveAfterChain(ch, int(4), int(9))
    @test X.beforeChain(ch, int(3), int(2)) && !X.beforeChain(ch, int(2), int(3))
    @test X.afterChain(ch, int(2), int(3)) && !X.afterChain(ch, int(3), int(2))
end

@testset "by hand: index and cell numbers" begin
    ch = chain(4, 5, 6)
    @test num(X.getNth1Chain(ch, int(1))) == 4 && num(X.getNth0Chain(ch, int(1))) == 5
    @test X.getNth1Chain(ch, int(0)) === nothing && X.getNth0Chain(ch, int(3)) === nothing
    @test X.nth1Chain(ch, int(1), int(7)) && X.nth0Chain(ch, int(1), int(8)) &&
        elems(ch) == [7, 8, 6]
    @test !X.nth1Chain(ch, int(4), int(1)) && !X.nth0Chain(ch, int(3), int(1))
    @test num(X.getIndexChain(ch, int(6))) == 3 && X.getIndexChain(ch, int(9)) === nothing
    @test num(X.getArityChain(ch)) == 3 && num(X.getArgChain(ch, int(3))) == 6
    @test X.getNth0CellChain(ch, int(2)) === ch.tail &&
        X.getNth0CellChain(ch, int(3)) === nothing
    @test X.previousCell(ch, ch.head.next) === ch.head &&
        X.previousCell(ch, ch.head) === nothing

    # a walk by the numbers of the cells
    c = X.getHeadCellChain(ch)
    seen = Int[]
    while c !== nothing
        push!(seen, num(X.getCellValueChain(ch, c)))
        c = X.getNextCellChain(ch, c)
    end
    @test seen == [7, 8, 6]
    @test X.getHeadCellChain(chain()) === nothing
    c = X.getNextCellChain(ch, X.getHeadCellChain(ch))
    @test X.cellValueChain(ch, c, int(1)) && elems(ch) == [7, 1, 6]
    # DIVERGES (pinned here): C reads the memory at a number that is no cell; here the method fails
    X.deleteChain(ch, int(1))
    @test X.getCellValueChain(ch, c) === nothing && X.getNextCellChain(ch, c) === nothing
    @test !X.cellValueChain(ch, c, int(1)) && elems(ch) == [7, 6]
    @test X.getCellValueChain(ch, X.getHeadCellChain(chain(3))) === nothing
end

@testset "tables" begin
    @test length(X.chain_decls.variables) == 4
    @test length(X.chain_decls.send_methods) == 40 &&
        length(X.chain_decls.get_methods) == 26
    @test X.chain_decls.term_arity == X.ARGC_UNKNOWN
end

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
function newchain(vals...)                                       # newObject() takes VA_PCE_MAX_ARGS at most (object.c:507)
    av = X.PceAny[v isa Int ? int(v) : X.instance(v) for v in vals]
    return X.Chain(X.newObjectv(X.GD.ClassChain, length(av), av))
end

@testset "after the boot: sets and cells" begin
    # deleteCellChain looks at ClassChain
    ch = chain(1, 2, 3)
    @test X.deleteTailChain(ch) && elems(ch) == [1, 2] && X.deleteHeadChain(ch) &&
        elems(ch) == [2]
    @test X.deleteHeadChain(ch) && elems(ch) == [] && !X.deleteHeadChain(ch) &&
        !X.deleteTailChain(ch)
    ch = chain(1, 2, 3)
    @test X.deleteCurrentChain(ch) && elems(ch) == [1, 2, 3]                        # no current cell
    X.currentChain(ch, int(3))
    @test X.deleteCurrentChain(ch) && elems(ch) == [1, 2] && X.isNil(ch.current)

    ch = chain(1, 2, 3, 4)
    @test X.memberChain(ch, int(4)) && !X.memberChain(ch, int(5))
    @test X.intersectionChain(ch, chain(4, 2, 9)) && elems(ch) == [2, 4]
    @test X.unionChain(ch, chain(4, 5, 6)) && elems(ch) == [2, 4, 5, 6]
    @test X.subtractChain(ch, chain(2, 6)) && elems(ch) == [4, 5]
    @test X.intersectsChain(ch, chain(9, 5)) && !X.intersectsChain(ch, chain(9))
    @test X.mergeChain(ch, ch) && elems(ch) == [4, 5, 4, 5]             # stops at the old tail
    @test X.replaceChain(ch, int(4), int(7)) && elems(ch) == [7, 5, 7, 5]
    @test X.uniqueChain(ch) && elems(ch) == [7, 5]
    @test X.swapChain(ch, int(5), int(7)) && elems(ch) == [5, 7] &&
        !X.swapChain(ch, int(5), int(1))
end

@testset "after the boot: new chains" begin
    ch = newchain(1, 2, 3, 4)
    @test elems(X.getSubChain(ch, int(1), int(3))) == [2, 3]            # from start up to, not with, end
    @test elems(X.getSubChain(ch, int(2), X.DEFAULT)) == [3, 4]
    @test elems(X.getSliceChain(ch, int(2), int(2))) == [2, 3]          # from the 1-based start
    @test elems(X.getSliceChain(ch, int(3), X.DEFAULT)) == [3, 4]
    @test elems(X.getSliceChain(ch, int(0), int(2))) == [1]             # what is outside is left out
    @test elems(X.getCopyChain(ch)) == [1, 2, 3, 4] && X.isNil(X.getCopyChain(X.NIL))
    @test elems(X.getMergeChain(ch, newchain(4, 5))) == [1, 2, 3, 4, 4, 5]
    @test elems(X.getUnionChain(newchain(1, 1, 2), newchain(2, 3))) == [1, 2, 3]
    @test elems(X.getIntersectionChain(ch, newchain(3, 1))) == [1, 3]
    @test X.equalChain(ch, X.getCopyChain(ch)) && !X.equalChain(ch, newchain(1, 2, 3))
    @test !X.equalChain(ch, X.NAME_x)
    @test elems(X.getConvertChain(X.NIL, new(:ClassVector, int(5), int(6)))) == [5, 6]
end

@testset "after the boot: references" begin
    a, b = new(:ClassPoint), new(:ClassPoint)
    X.lockObj(a), X.lockObj(b)
    ch = newchain(a, b, a)
    @test X.refsObject(a) == 2 && X.refsObject(b) == 1
    @test X.moveBeforeChain(ch, b, a) && ch.head.value === b
    @test X.refsObject(b) == 1 && X.codeRefsObject(b) == 0
    @test !X.moveBeforeChain(ch, b, b)
    @test X.cellValueChain(ch, X.getHeadCellChain(ch), a) && X.refsObject(a) == 3 &&
        X.refsObject(b) == 0
    @test X.clearChain(ch) && X.refsObject(a) == 0
end

@testset "after the boot: sort" begin
    ch = newchain(X.CtoName("c"), X.CtoName("a"), X.CtoName("b"), X.CtoName("a"))
    names(ch) = [X.getNth1Chain(ch, int(i)) for i in 1:X.valInt(ch.size)]
    @test X.sortChain(ch, X.DEFAULT, X.OFF)
    @test names(ch) == [X.CtoName(s) for s in ("a", "a", "b", "c")]
    @test X.sortChain(ch, X.DEFAULT, X.ON) &&
        names(ch) == [X.CtoName(s) for s in ("a", "b", "c")]

    # a code that always succeeds says "smaller": a merge sort leaves the order; one that always fails says "larger", and a
    # merge sort that takes the right element when compare(left, right) > 0 turns it round
    for n in (3, 40)
        ch = newchain(1:n...)
        @test X.sortChain(ch, new(:ClassAnd), X.OFF) && elems(ch) == 1:n
        @test X.sortChain(ch, new(:ClassOr), X.ON) && elems(ch) == n:-1:1
    end
end

@testset "after the boot: complete_name" begin
    ch = newchain(
        X.CtoName("append"), X.CtoName("apply"), X.CtoName("Apple"), X.CtoName("box")
    )
    t = X.getCompleteNameChain(ch, X.CtoName("ap"), X.NIL, X.OFF)
    @test X.valInt(X.Chain(t.first).size) == 2 &&
        X.equalCharArray(t.second, X.CtoName("app"), X.OFF)
    t = X.getCompleteNameChain(ch, X.CtoName("app"), X.NIL, X.ON)
    @test X.valInt(X.Chain(t.first).size) == 3
    @test X.getCompleteNameChain(ch, X.CtoName("zz"), X.NIL, X.OFF) === nothing
end
