# ORIGINAL: S13X00B's test of xpce's names (packages/xpce/src/ker/name.c). The numbers and the tables are the answers of upstream's own
# C at 8d0882112972, the built-in names at 5d3ebfc0075c: a driver compiles nextBucketSize, stringHashValue, insertName, deleteName, rehashNames, getLookupName,
# StringToName's search and GetBenchName with gcc and prints them (driver and output are the evidence of the step). What needs a
# started xpce is in test_self_boot.jl. xpce objects hold no terms, so there is no term type to choose.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
const S = XPCE.S_name

"A name with the bytes of `s` that is not in the table."
function name(s::String)
    n = X.Name(X.alloc(X.structsize(X.Name)))
    isdefined(X.GD, :ClassName) && X.initHeaderObj(n, X.GD.ClassName)
    n.data = X.PceString(ncodeunits(s), false, false, 0, Vector{UInt8}(codeunits(s)))
    return n
end
"A wide text."
wide(s::String) = X.PceString(length(s), true, false, 0, UInt32[UInt32(c) for c in s])
narrow(s::String) = name(s).data

"An empty table of `n` buckets."
function fresh(n::Int)
    S.buckets = n
    S.names = 0
    S.name_table = Vector{Union{Nothing, X.Name}}(nothing, n)
    return nothing
end
"The filled buckets, from 0."
table() = [i - 1 => X.strName(n) for (i, n) in enumerate(S.name_table) if n !== nothing]
"One number for a table of built-in names, as the driver computes it."
function checksum()
    ids = IdDict(X.instance(n) => i for (i, n) in enumerate(X.builtin_names))
    sum = UInt64(0)
    for (i, n) in enumerate(S.name_table)
        n === nothing || (sum = (sum * 31 + (i - 1) * ids[X.instance(n)]) % 1000000007)
    end
    return Int(sum)
end

@testset "nextBucketSize" begin
    rows = [
        1 => 3, 2 => 5, 3 => 7, 7 => 17, 8 => 17, 11 => 23,
        2048 => 4099, 4099 => 8209, 8209 => 16421
    ]
    for (n, next) in rows
        @test X.nextBucketSize_name(n) == next
    end
end

@testset "stringHashValue" begin
    texts = [
        "", "a", "b", "A", "name", "append", "char_array", "initialise", "\xe9t\xe9",
        "a_rather_long_name_with_many_characters"
    ]
    rows = [
        2048 => [0, 0, 32, 1024, 416, 1792, 866, 1840, 512, 1198],
        4099 => [0, 0, 32, 1280, 350, 3806, 3464, 904, 308, 454],
        7 => [0, 0, 4, 2, 4, 2, 3, 4, 6, 5]
    ]
    for (n, values) in rows
        fresh(n)
        @test [X.stringHashValue(narrow(t)) for t in texts] == values
    end

    # a wide text is hashed by its bytes
    fresh(4099)
    @test X.stringHashValue(wide("\u20acab")) == 3375
    @test X.stringHashValue(wide("ab")) == 1640
    # a text that starts inside its vector
    inside = X.PceString(4, false, false, 2, Vector{UInt8}("x-name!"))
    @test X.stringHashValue(inside) == 350
    inside = X.PceString(2, true, false, 1, UInt32['x', 'a', 'b', 'c'])
    @test X.stringHashValue(inside) == 1640

    @test X.getHashValueName(name("name")) == X.toInt(350)
    @test X.GetBucketsName(name("name")) == X.toInt(4099)
end

@testset "insertName, deleteName, rehashNames" begin
    fresh(11)
    a, b, c, d, e, f = name.(["a", "b", "c", "d", "e", "f"])
    foreach(X.insertName, (a, b, c, d, e, f))
    @test table() == [0 => "a", 6 => "f", 7 => "e", 8 => "d", 9 => "c", 10 => "b"]
    @test S.names == 6
    X.deleteName(b)
    @test table() == [0 => "a", 6 => "f", 7 => "e", 8 => "d", 9 => "c"]
    @test S.names == 5
    X.deleteName(a)
    @test table() == [6 => "f", 7 => "e", 8 => "d", 9 => "c"]
    X.insertName(a)
    X.insertName(b)
    X.insertName(name("g"))
    @test table() == [0 => "a", 5 => "g", 6 => "f", 7 => "e", 8 => "d", 9 => "c", 10 => "b"]
    @test S.names == 7 && S.buckets == 11
    # 5*7 > 3*11: the next one makes a larger table first
    X.insertName(name("h"))
    @test S.buckets == 23 && S.names == 8 && length(S.name_table) == 23
    @test table() ==
        [
        0 => "a", 4 => "d", 8 => "g", 9 => "b", 13 => "e", 17 => "h", 18 => "c", 22 => "f"
    ]

    # collisions that go round the end of the table
    fresh(7)
    ad, ak, ar, av = name.(["ad", "ak", "ar", "av"])
    foreach(X.insertName, (ad, ak, ar, av))
    @test table() == [0 => "ar", 1 => "av", 5 => "ad", 6 => "ak"]
    X.deleteName(ad)
    @test table() == [0 => "av", 5 => "ak", 6 => "ar"]
    X.deleteName(ak)
    @test table() == [0 => "av", 5 => "ar"]

    # names behind the hole that stay: the home of `bl` is 6, then those of `bn` and `bp` are 0 and 1
    fresh(7)
    foreach(X.insertName, name.(["bc", "be", "bl"]))
    @test table() == [0 => "bl", 5 => "bc", 6 => "be"]
    X.deleteName(S.name_table[6])
    @test table() == [0 => "bl", 6 => "be"]
    fresh(7)
    foreach(X.insertName, name.(["bc", "be", "bn", "bp"]))
    @test table() == [0 => "bn", 1 => "bp", 5 => "bc", 6 => "be"]
    X.deleteName(S.name_table[6])
    @test table() == [0 => "bn", 1 => "bp", 6 => "be"]
end

@testset "lookups" begin
    fresh(7)
    foreach(X.insertName, name.(["ad", "ak", "ar", "av"]))
    # text => what is found, steps past other names
    rows = [
        ("ad", true, 0), ("ak", true, 1), ("ar", true, 2), ("av", true, 1), ("al", false, 0)
    ]
    for (t, found, steps) in rows
        S.shifted = S.str_eq_failed = 0
        n = X.getLookupName(nothing, name(t))
        @test (n !== nothing) == found
        @test S.shifted == steps
        if found
            @test X.strName(n) == t
            @test X.StringToName(narrow(t)) == n
            @test S.str_eq_failed == steps
            # a wide text of narrow characters is the same name
            @test X.StringToName(wide(t)) == n
        end
    end
    failed = [X.GetBenchName(name("x"), X.toInt(i)) for i in 0:5]
    @test failed == X.toInt.([0, 2, 3, 3, 4, 6])

    n = name("x")
    @test X.strName(X.getBucketValueName(n, X.toInt(5))) == "ad"
    @test X.getBucketValueName(n, X.toInt(2)) === nothing
    @test X.getBucketValueName(n, X.toInt(6)) !== nothing
    @test X.getBucketValueName(n, X.toInt(7)) === nothing

    # a character above 255: the text stays wide
    w = X.Name(X.alloc(X.structsize(X.Name)))
    w.data = wide("\u20aca")
    fresh(4099)
    X.insertName(w)
    @test X.StringToName(wide("\u20aca")) == w
    @test X._canonical(wide("\u20aca")) === nothing
    c = X._canonical(wide("\u00ffa"))
    @test X.isstrA(c) && c.s_textA == UInt8[0xff, 0x61] && c.s_size == 2
    @test X._canonical(wide("\u0100")) === nothing
end

@testset "the built-in names" begin
    X.pceInitAlloc()
    X.GD.ClassName = X.Class(X.alloc(X.structsize(X.Class)))
    first_name, last_name = X.builtin_names[1], X.builtin_names[end]
    @test length(X.builtin_names) == 2817
    @test !X.isAddress(last_name)
    X.initNamesPass1()
    @test all(X.isAddress, X.builtin_names)
    @test X.objectAt(X.instance(last_name).address) === X.instance(last_name)
    @test all(n -> n.data.s_size == length(n.data.s_textA), X.builtin_names)
    @test X.strName(X.NAME_initialise) == "initialise" && X.isstrA(X.NAME_initialise.data)

    fresh(X.nextBucketSize_name(2048))
    for n in X.builtin_names
        X.initHeaderObj(n, X.GD.ClassName)
        @test X.registerName(n) === true
    end
    @test S.names == 2817 && S.buckets == 8209
    @test checksum() == 358204089
    @test X.isName(X.NAME_name) && X.isProtectedObj(X.NAME_name)
    S.shifted = 5
    X.checkNames(false)
    @test S.shifted == 738

    @test X.CtoName("name") == X.NAME_name
    @test X.CtoName("_class_name") == X.NAME_ClassName

    # the array of C has `builtins` elements
    S.builtins = 0
    @test !X.isBuiltInName(first_name)
    S.builtins = 2817
    @test X.isBuiltInName(first_name) && X.isBuiltInName(last_name)
    @test !X.isBuiltInName(name("name"))
    S.builtins = 2816
    @test !X.isBuiltInName(last_name)
    S.builtins = 2817

    # ValueName: another text for the same object
    n = name("s13x00b old")
    X.registerName(n)
    val = name("s13x00b new")
    @test X.ValueName(n, val) === true
    @test X.strName(n) == "s13x00b new"
    @test n.data.s_text !== val.data.s_text
    @test X.getLookupName(nothing, val) == n
    @test X.getLookupName(nothing, name("s13x00b old")) === nothing
    @test S.names == 2818
    @test X.ValueName(n, name("s13x00b new")) === true
    @test S.names == 2818
    X.deleteName(n)
    @test checksum() == 358204089

    for i in 1:700:2817
        X.deleteName(X.builtin_names[i])
    end
    @test S.names == 2812
    @test checksum() == 105684558
    for i in 1:700:2817
        X.registerName(X.builtin_names[i])
    end
end

@testset "methods" begin
    n = name("name")
    @test X.getCopyName(n) == n
    @test X.getModifyName(n, name("chain")) == X.NAME_chain

    # syntaxName leaves a name with a capital, a `%` or a `.` alone
    for t in ["fooBar", "%s", "a.b"]
        m = name(t)
        X.registerName(m)
        @test X.syntaxName(m, X.NAME_uppercase, X.DEFAULT) === true
        @test X.strName(m) == t
    end

    # CtoKeyword
    upper, lower = name("FOO-B1"), name("foo_b1")
    X.registerName(upper)
    X.registerName(lower)
    syntax = X.GD.syntax
    saved = (syntax.uppercase, syntax.word_separator)
    syntax.word_separator = Int('-')
    syntax.uppercase = true
    @test X.CtoKeyword("foo_b1") == upper
    syntax.uppercase = false
    @test X.CtoKeyword("foo_b1") == lower
    syntax.uppercase, syntax.word_separator = saved
end

@testset "class declaration" begin
    d = X.name_decls
    @test (d.nvar, d.nsend, d.nget, d.nclassvars, d.term_arity) == (0, 6, 8, 0, 1)
    @test d.term_names == [X.NAME_value]
    group(r) = X.isDefault(r.group) ? "default" : X.strName(r.group)
    sends = [(X.strName(r.name), r.arity, r.types, group(r)) for r in d.send_methods]
    @test sends == [
        ("initialise", 1, "text=char_array", "default"),
        ("unlink", 0, nothing, "default"),
        ("equal", 1, "any", "compare"),
        ("_value", 1, "char_array", "internal"),
        ("syntax", 2, ["{uppercase}", "char"], "internal"),
        ("register", 0, nothing, "oms")
    ]
    gets = [(X.strName(r.name), r.arity, r.rtype, r.types) for r in d.get_methods]
    @test gets == [
        ("copy", 0, "name", nothing),
        ("modify", 1, "name", "char_array"),
        ("convert", 1, "name", "any"),
        ("lookup", 1, "name", "char_array"),
        ("_bench", 1, "int", "int"),
        ("_buckets", 0, "int", nothing),
        ("bucket_value", 1, "name", "0.."),
        ("hash_value", 0, "int", nothing)
    ]
    # the functions behind the rows
    n = name("name")
    @test X.callGet(d.get_methods[1].function, n) == X.rawptr(n)
    @test X.callGet(d.get_methods[6].function, n) == X.toInt(S.buckets)
end
