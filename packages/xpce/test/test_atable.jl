# ORIGINAL: test of packages/xpce/src/adt/atable.jl. No xpce runs beside this one: every expected value is worked out from
# adt/atable.c at 8d0882112972. xpce's objects hold no terms.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

int(i) = X.toInt(i)

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)

vect(args...) = X.PceVector(new(:ClassVector, args...))
members(ch) = sort!([
    X.valInt(X.PceVector(X.getNth1Chain(ch, int(i))).elements[1]) for
    i in 1:X.valInt(ch.size)
])

@testset "after the boot: a table with a unique, a key and a plain column" begin
    names = vect(X.NAME_x, X.NAME_y, X.NAME_width)
    keys_ = vect(X.NAME_unique, X.NAME_key, X.NIL)
    t = X.Atable(X.newObject(X.NAME_relationTable, names, keys_))
    @test X.instanceOfObject(t.tables.elements[1], X.GD.ClassHashTable)
    @test X.instanceOfObject(t.tables.elements[2], X.GD.ClassChainTable) &&
        X.isNil(t.tables.elements[3])
    @test X.find_table(t, X.NAME_y) == t.tables.elements[2]
    @test X.isNil(X.find_table(t, X.NAME_width)) && X.isNil(X.find_table(t, X.NAME_height))

    r1, r2, r3 = vect(int(1), int(2), int(3)),
    vect(int(4), int(2), int(5)),
    vect(int(7), int(8), int(5))
    @test X.appendAtable(t, r1) && X.appendAtable(t, r2) && X.appendAtable(t, r3)
    @test members(X.getMembersATable(t)) == [1, 4, 7]
    @test X.getVectorsAtable(t, X.NAME_x, int(4)) == r2 &&
        X.getVectorsAtable(t, X.NAME_x, int(5)) === nothing
    @test members(X.Chain(X.getVectorsAtable(t, X.NAME_y, int(2)))) == [1, 4]
    @test X.getVectorsAtable(t, X.NAME_width, int(5)) === nothing                      # no table for that column

    D = X.DEFAULT
    ht, val = Ref{Union{Nothing, X.HashTable}}(nothing), Ref{X.PceAny}(nothing)
    @test X.best_hashtable(t, vect(int(1), int(2), D), ht, val) == X.NAME_unique
    @test ht[] == t.tables.elements[1] && X.valInt(val[]) == 1
    @test X.best_hashtable(t, vect(D, int(2), int(3)), ht, val) == X.NAME_key
    @test ht[] == t.tables.elements[2] && X.valInt(val[]) == 2
    @test X.best_hashtable(t, vect(D, D, int(3)), ht, val) == X.NAME_none
    @test ht[] == t.tables.elements[1] && X.isDefault(val[])

    @test members(X.getMatchATable(t, vect(int(1), D, D))) == [1]
    @test X.getMatchATable(t, vect(int(1), int(9), D)) === nothing                     # the vector for 1 does not match
    @test members(X.getMatchATable(t, vect(D, int(2), D))) == [1, 4]
    @test members(X.getMatchATable(t, vect(D, int(2), int(5)))) == [4]
    @test X.getMatchATable(t, vect(D, int(3), D)) === nothing
    @test members(X.getMatchATable(t, vect(D, D, int(5)))) == [4, 7]

    # ->delete of a hash_table takes one argument and gets two here (atable.c:132), so passing.c:577 refuses it: only the
    # chain_table of a `key` column loses the vector
    @test X.deleteAtable(t, r2) && members(X.getMembersATable(t)) == [1, 4, 7]
    @test members(X.Chain(X.getVectorsAtable(t, X.NAME_y, int(2)))) == [1]
    @test X.clearAtable(t) && X.valInt(X.getMembersATable(t).size) == 0
end

@testset "after the boot: no unique column, no table, vectors" begin
    t = X.newObject(X.NAME_relationTable, vect(X.NAME_x, X.NAME_y), vect(X.NIL, X.NAME_key))
    @test X.appendAtable(t, vect(int(1), int(2))) && X.appendAtable(t, vect(int(3), int(2)))
    @test X.appendAtable(t, vect(int(5), int(6)))
    @test members(X.getMembersATable(t)) == [1, 3, 5]
    @test members(X.getMatchATable(t, vect(int(3), X.DEFAULT))) == [3]
    t = X.newObject(X.NAME_relationTable, vect(X.NAME_x), vect(X.NIL))
    @test X.getMembersATable(t) === nothing
    @test X.matchingVectors(vect(X.DEFAULT, int(2)), vect(int(1), int(2)))
    @test !X.matchingVectors(vect(X.DEFAULT, int(2)), vect(int(1), int(3)))
    @test !X.matchingVectors(vect(int(1)), vect(int(1), int(2)))
    d = X.atable_decls
    @test (d.nvar, d.nsend, d.nget, d.term_arity) == (3, 5, 3, 2) &&
        d.term_names == [X.NAME_names, X.NAME_keys]
end
