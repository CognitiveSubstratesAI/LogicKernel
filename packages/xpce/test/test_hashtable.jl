# ORIGINAL: test of packages/xpce/src/adt/hashtable.jl. No xpce runs beside this one: every expected value is worked out from
# adt/hashtable.c at 8d0882112972. xpce's objects hold no terms.
#
# The sets "by hand" need h/, ker/object.jl, ker/inline.jl and adt/hashtable.jl only: a table without a class that keeps no
# references. The sets named "after the boot" need all of xpce.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

const ADDRESS = Ref(UInt(0x300000))
"A record for the struct behind `T` in fresh memory, without a class."
function fresh(::Type{T}) where {T}
    ADDRESS[] += 0x1000
    return T(X.instance(UInt(0), UInt(0), ADDRESS[], X.slotcount(T)))
end
int(i) = X.toInt(i)
num(x) = x === nothing ? nothing : X.valInt(x)
function table(buckets::Int, refer=X.NAME_none)
    ht = fresh(X.HashTable)
    X.initialiseHashTable(ht, int(buckets), refer)
    return ht
end
member(ht, k) = num(X.getMemberHashTable(ht, k))
"An object at `address`, which hashes to `address >> 2`."
at(address) = X.instance(UInt(0), UInt(0), UInt(address), 0)

@testset "by hand: number of buckets" begin
    @test [X.nextBucketSize_hashtable(n) for n in (0, 2, 3, 4, 5, 8, 9)] ==
        [2, 2, 4, 4, 8, 8, 16]
    ht = table(5)
    @test num(X.getBucketsHashTable(ht)) == 8 && length(ht.symbols) == 8 &&
        X.emptyHashTable(ht)
    ht = fresh(X.HashTable)
    @test X.initialiseHashTable(ht, X.DEFAULT, X.DEFAULT) && ht.buckets == 8 &&
        ht.refer == X.NAME_both

    # the table grows before the symbol that would fill it: 4 * size + 5 > 3 * buckets
    ht = table(5)
    for i in 1:5
        @test X.appendHashTable(ht, int(i), int(10i)) && ht.buckets == 8
    end
    @test X.appendHashTable(ht, int(6), int(60)) && ht.buckets == 16 && num(ht.size) == 6
    @test [member(ht, int(i)) for i in 1:7] == [10, 20, 30, 40, 50, 60, nothing]
    # ->buckets: never fewer than 4/3 of the symbols, and the symbols are put in again, which may make it grow
    @test X.deleteHashTable(ht, int(6)) && X.deleteHashTable(ht, int(5)) &&
        X.deleteHashTable(ht, int(4))
    @test X.bucketsHashTable(ht, int(2)) && ht.buckets == 8 && num(ht.size) == 3
    @test ht.refer == X.NAME_none &&
        [member(ht, int(i)) for i in 1:4] == [10, 20, 30, nothing]
end

@testset "by hand: append and delete" begin
    # small numbers all hash to 0: their symbols lie side by side
    ht = table(5)
    for i in 1:3
        X.appendHashTable(ht, int(i), int(10i))
    end
    @test X.appendHashTable(ht, int(2), int(21)) && num(ht.size) == 3 &&
        member(ht, int(2)) == 21
    @test X.deleteHashTable(ht, int(1)) && !X.deleteHashTable(ht, int(1)) &&
        num(ht.size) == 2
    @test member(ht, int(1)) === nothing && member(ht, int(2)) == 21 &&
        member(ht, int(3)) == 30
    @test [s.name === nothing for s in ht.symbols] ==
        [false, false, true, true, true, true, true, true]
    @test !X.emptyHashTable(ht) && X.memberHashTable(ht, int(3)) &&
        !X.memberHashTable(ht, int(4))
    @test X.clearHashTable(ht) && X.emptyHashTable(ht) &&
        all(s -> s.name === nothing, ht.symbols)

    # a run of symbols over the end of the table: hash 6, 6, 7 and 0 in the buckets 6, 7, 0 and 1
    a, b, c, d = at(6 << 2), at((8 + 6) << 2), at(7 << 2), at(8 << 2)
    ht = table(5)
    for (i, k) in enumerate((a, b, c, d))
        X.appendHashTable(ht, k, int(i))
    end
    where_(k) = findfirst(s -> s.name === k, ht.symbols) - 1
    @test (where_(a), where_(b), where_(c), where_(d)) == (6, 7, 0, 1)
    @test X.deleteHashTable(ht, a)
    @test (where_(b), where_(c), where_(d)) == (6, 7, 0) && ht.symbols[2].name === nothing
    @test [member(ht, k) for k in (a, b, c, d)] == [nothing, 2, 3, 4]
    # a symbol that lies where its hash says does not move
    @test X.deleteHashTable(ht, b) && (where_(c), where_(d)) == (7, 0) &&
        ht.symbols[7].name === nothing
    @test X.checkMemberHashTable(ht, d, int(4)) == 0
end

@testset "tables" begin
    @test length(X.hashTable_decls.variables) == 4
    @test length(X.hashTable_decls.send_methods) == 13 &&
        length(X.hashTable_decls.get_methods) == 4
    @test X.hashTable_decls.term_arity == 1 &&
        X.hashTable_decls.term_names == [X.NAME_buckets]
end

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)

@testset "after the boot: references" begin
    for (refer, name, value) in (
        (X.NAME_both, 1, 1), (X.NAME_name, 1, 0), (X.NAME_value, 0, 1), (X.NAME_none, 0, 0)
    )
        k, v = new(:ClassPoint), new(:ClassPoint)
        X.lockObj(k), X.lockObj(v)
        ht = X.HashTable(new(:ClassHashTable, X.DEFAULT, refer))
        X.appendHashTable(ht, k, v)
        @test X.refsObject(k) == name && X.refsObject(v) == value
        X.appendHashTable(ht, k, v)
        X.bucketsHashTable(ht, int(20))
        @test ht.buckets == 32 && X.refsObject(k) == name && X.refsObject(v) == value
        X.deleteHashTable(ht, k)
        @test X.refsObject(k) == 0 && X.refsObject(v) == 0
        X.appendHashTable(ht, k, v)
        X.clearHashTable(ht)
        @test X.refsObject(k) == 0 && X.refsObject(v) == 0
    end
end

@testset "after the boot: code" begin
    ht = X.createHashTable(int(4), X.NAME_both)
    @test X.classOfObject(ht) == X.GD.ClassHashTable
    X.appendHashTable(ht, int(1), int(10))
    yes, no = new(:ClassAnd), new(:ClassOr)
    for safe in (X.ON, X.OFF)
        @test X.forAllHashTable(ht, yes, safe) && !X.forAllHashTable(ht, no, safe)
        @test X.forSomeHashTable(ht, no, safe)
    end
    @test num(X.getFindKeyHashTable(ht, yes)) == 1 &&
        num(X.getFindValueHashTable(ht, yes)) == 10
    @test X.getFindKeyHashTable(ht, no) === nothing &&
        X.getFindValueHashTable(ht, no) === nothing
    @test X.infoHashTable(ht)
end
