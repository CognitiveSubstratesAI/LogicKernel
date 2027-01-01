# ORIGINAL: the headers of packages/xpce/src/h: every file loads, every struct has C's layout where the C compiler was asked
# (gcc on upstream's own headers at the pinned commit), and the macros do what the C text says. Values are worked out from the C.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
using .XPCE: XPCE

const X = XPCE
fresh(::Type{T}) where {T} = T(X.static_instance(X.slotcount(T)))
"A list of cells holding `vs`, and its chain."
function chain_of(vs...)
    ch = fresh(X.Chain)
    first = X.NILCell
    for v in reverse(vs)
        first = X.Cell(first, v)
    end
    ch.size = X.toInt(length(vs))
    ch.head = first
    return ch
end

X.@pce function void_function(a::X.PceAny, b::Int)::Nothing
    b
end
X.@pce function int_function(a::X.PceAny)::Int
    return 1
end

"Two functions behind pointers, replaced by `replaced_while_running`."
module Pointed
function accept end
function answer end
end
Pointed.accept(o) = false
Pointed.answer(o) = X.ONE
"""
What the pointers `send` and `get` to `Pointed`'s functions answer for `o` before and after their methods are replaced and one with two
arguments is added, with a plain call of the two afterwards: `(before, plain, after, added)`.
"""
function replaced_while_running(send::X.SendFunc, get::X.GetFunc, o::X.instance)
    before = (X.callSend(send, o), X.callGet(get, o))
    Core.eval(
        Pointed,
        quote
            accept(o) = true
            answer(o) = $(X.TWO)
            accept(o, i) = i === $(X.TWO)
            answer(o, i) = o
        end
    )
    plain = (Pointed.accept(o), Pointed.answer(o))
    after = (X.callSend(send, o), X.callGet(get, o))
    added = (X.callSend(send, o, X.TWO), X.callGet(get, o, X.TWO))
    return (before, plain, after, added)
end

@testset "xpce h/" begin
    @testset "xpce h/: load and layout" begin
        views = [getfield(X, n) for n in names(X; all=true) if isdefined(X, n)]
        views = [T for T in views if T isa DataType && T <: X.PcePtr && isconcretetype(T)]
        # a struct of a C file (classstub.c, save.c, nameref.c, ...) is declared outside h/
        inh = Set{Symbol}()
        for file in readdir(joinpath(@__DIR__, "..", "src", "h"); join=true),
            m in eachmatch(r"^@NewClass struct (\w+)"m, read(file, String))

            push!(inh, Symbol(m[1]))
        end
        views = [T for T in unique(views) if nameof(T) in inh]
        # NewClass(...) in h/*.h (kernel, graphics, text, unix, layout, lang, syntax), and pceITFSymbol, which is a view here
        @test length(views) == 205 + 1
        # word offsets and sizes, printed by gcc with offsetof and sizeof: (offset, sizeof) / 8 - 3
        @test X.slotindex(X.Class, :instances) == 39
        @test X.slotindex(X.Class, :c_declarations) == 55 && X.slotcount(X.Class) == 56
        @test X.slotcount(X.PceReal) == 1
        @test X.slotindex(X.PceMethod, :source) == 6
        @test X.slotindex(X.PceMethod, :function) == 8
        @test X.slotcount(X.StringObj) == 2                 # ABSTRACT_CHAR_ARRAY is the string itself
        @test X.structsize(X.Area) == 56
        @test X.slotindex(X.TextImage, :end) isa Int
        @test X.slotindex(X.Bezier, :end) == X.slotindex(X.Bezier, :start) + 1
        @test_throws ArgumentError X.slotindex(X.Area, :nofield)
    end

    @testset "xpce h/objects: records and views" begin
        a = fresh(X.Area)
        o = X.instance(a)
        @test X.instance(o) === o                           # `(Instance)(obj)` of an instance
        @test a.x === nothing
        a.x = X.toInt(3)
        @test X.valInt(a.x) == 3 && o.slots[1] === X.toInt(3)
        @test a == o && o == a && X.EQ(a, o) && a != fresh(X.Area)
        X.initHeaderObj(a, fresh(X.Class))
        @test o.flags == X.F_CREATING | X.OBJ_MAGIC && o.references == 0
        @test X.hasObjectMagic(a) && X.isCreatingObj(a) && !X.isFreedObj(a)
        X.addRefObj(a)
        @test X.refsObject(a) == 1 && X.codeRefsObject(a) == 0 && !X.noRefsObj(a) &&
            !X.isVirginObj(a)
        o.references = 2 * X.ONE_CODE_REF + 5
        @test X.refsObject(a) == 5 && X.codeRefsObject(a) == 2
    end

    @testset "xpce h/: pointers that are no objects" begin
        f(args...) = nothing
        p = X.SeekFunction(f)
        o = convert(X.PceAny, p)
        @test o isa X.instance && !X.hasObjectMagic(o)
        @test convert(X.PceAny, X.SeekFunction(f)) === o    # one record per pointer, as C has one address
        @test X.SeekFunction(o) === p && convert(X.SeekFunction, o) === p
        @test convert(X.PceAny, X.ScanFunction(f)) !== o
        # one word for the function of a method, whatever its kind
        m = fresh(X.SendMethod)
        m.function = X.SendFunc(f)
        @test X.PceMethod(m).function === X.SendFunc(f)
        g = fresh(X.GetMethod)
        X.PceMethod(g).function = X.GetFunc(f)
        @test g.function === X.GetFunc(f)
        # fields that hold a number too
        w = fresh(X.Message)
        w.arguments = X.toInt(4)
        @test w.arguments === X.toInt(4)
        e = fresh(X.Elevation)
        e.name = X.toInt(3)
        @test e.name === X.toInt(3)
        @test X.UXWIN("2", "0") == (Sys.iswindows() ? "0" : "2")
        @test X.UXWINMAC(1, 2, 3) == (
            if Sys.isapple()
                3
            elseif Sys.iswindows()
                2
            else
                1
            end
        )
        @test X.EOF == -1 && Int(X.ENC_UTF8) == 5 && Int(X.ENC_WCHAR) == 8     # pl-stream.h
        @test X.GD.LoadFile === nothing
        order = collect(X.SOURCES)
        at(file) = findfirst(==(file), order)
        @test at("prg/tokeniser.jl") < at("prg/parser.jl")
        @test at("sdl/headers.jl") < at("gra/font.jl")
        @test allunique(order)
    end

    @testset "xpce h/kernel: tagged numbers" begin
        @test X.ZERO === X.TaggedNum(UInt(1)) && X.valInt(X.ZERO) == 0
        @test X.toInt(0) === X.ZERO
        for i in (1, -1, 7, -12345, X.PCE_MAX_INT, X.PCE_MIN_INT)
            @test X.valInt(X.toInt(i)) == i
        end
        @test X.valInt(X.toNum(2.75)) == 2 && X.valInt(X.toNum(-2.75)) == -2       # C's cast cuts
        @test X.valInt(nothing) == 0 && X.valNum(nothing) == 0.0                  # kernel.h:398: the bits of NULL
        @test X.valInt(X.NIL) == 0 && 0 < X.valNum(X.NIL) < 1e-300               # and of an address
        @test X.valFloor(X.toNum(-2.75)) == -3 && X.valFloor(X.toNum(2.75)) == 2 &&
            X.valFloor(X.toInt(-2)) == -2
        @test X.toNum(3) === X.toInt(3)
        @test X.valInt(X.divPCE(X.toInt(-7), X.TWO)) == -3
        @test X.valInt(X.avg(X.toInt(3), X.toInt(4))) == 3
        @test X.valInt(X.mid(X.toInt(10), X.toInt(5))) == 12 &&
            X.valInt(X.dif(X.toInt(10), X.toInt(5))) == 8
        @test X.valInt(X.absInt(X.toInt(-4))) == 4 && X.valInt(X.maxInt(X.ONE, X.TWO)) == 2
        @test X.isInteger(X.ONE) && !X.isInteger(X.NIL) && !X.isInteger(nothing)
        @test X.isObject(X.NIL) && !X.isObject(X.ONE) && !X.isObject(nothing)
    end

    @testset "xpce h/kernel: constants and flags" begin
        @test X.isNil(X.NIL) && !X.isNil(X.DEFAULT) && X.isDefault(X.DEFAULT) &&
            X.isClassDefault(X.CLASSDEFAULT)
        @test X.isOn(X.ON) && X.isOff(X.OFF) && X.isBoolean(X.OFF) && !X.isBoolean(X.NIL)
        @test X.TrueOrFalse(X.ON) && !X.TrueOrFalse(X.OFF)
        @test X.D_TRACE_ENTER == 2 && X.D_SERVICE == 1 << 23                         # TAG_BITS is 1
        @test X.F_LOCKED == 1 && X.F_NOTANY == 1 << 23
        @test X.OBJ_MAGIC & X.F_NOTANY == 0
        n = X.BUILTIN_NAME("abc")
        pop!(X.builtin_names)
        @test X.strName(n) == "" && length(n.data.s_textA) == 3                     # initNamesPass1 (ker/name.c) sets the size
        n.data.s_size = 3
        @test X.strName(n) == "abc" && X.str_len(n.data) == 3
        @test X.unboundedKey(X.TWO) == X.TWO.u >> 1
        @test X.unboundedKey(n) == X.instance(n).address >> 2
        @test 0 <= X.hashKey(n, 8) < 8
        @test X.PointerToCInt(n) == div(X.instance(n).address, 8)
    end

    @testset "xpce h/kernel: declaration rows" begin
        f = (args...) -> true
        d = X.ClassDecl(
            X.vardecl[X.IV(X.NAME_x, "int", X.IV_BOTH, X.NAME_position, "X")],
            X.senddecl[X.SM(X.NAME_initialise, 1, "int", f, X.DEFAULT, "Create")],
            X.getdecl[X.GM(X.NAME_x, 0, "int", nothing, (o) -> X.ONE, nothing, "Get")],
            X.classvardecl[X.RC(X.NAME_x, X.RC_REFINE, "1", nothing)],
            1,
            [X.NAME_x]
        )
        @test (d.nvar, d.nsend, d.nget, d.nclassvars, d.term_arity) == (1, 1, 1, 1, 1)
        @test d.variables[1].flags == 3 && d.variables[1].context === nothing
        @test X.callSend(d.send_methods[1].function, 1) &&
            X.isDefault(d.send_methods[1].group)
        @test X.callGet(d.get_methods[1].function, 1) === X.ONE
        @test d.class_variables[1].type isa X.rc_refine
        @test X.RC(X.instance(fresh(X.RC))) isa X.RC                                 # the row and the class pointer have one name
        @test X.ClassDecl(nothing, nothing, nothing, nothing, X.ARGC_UNKNOWN, nothing).nsend ==
            0
    end

    @testset "xpce h/kernel: loops" begin
        ch = chain_of(X.toInt(1), X.toInt(2), X.toInt(3))
        seen = Int[]
        c = X.NILCell
        X.@for_cell c ch begin
            X.valInt(c.value) == 2 && continue              # C's `for` steps on `continue`
            push!(seen, X.valInt(c.value))
        end
        @test seen == [1, 3] && c === X.NILCell
        c2 = X.NILCell
        empty!(seen)
        X.@for_cell c ch begin
            X.@for_cell c2 ch begin
                push!(seen, 10 * X.valInt(c.value) + X.valInt(c2.value))
            end
        end
        @test seen == [11, 12, 13, 21, 22, 23, 31, 32, 33]
        X.@for_cell c ch begin
            X.valInt(c.value) == 2 && break
        end
        @test X.valInt(c.value) == 2
        X.@for_cell c ch begin                               # the body may take the cell out
            c.next = X.NILCell
        end
        @test c === X.NILCell && ch.head.next === X.NILCell
        @test X.PointerToCInt(ch.head) == X.PointerToCInt(ch.head) !=
            X.PointerToCInt(X.NILCell)
        @test X.valInt(X.PointerToInt(ch.head)) == X.PointerToCInt(ch.head)
        v = fresh(X.PceVector)
        v.offset, v.size = X.toInt(4), X.TWO
        v.elements = X.PceAny[X.ONE, X.TWO]
        pairs = Tuple{Int, Int}[]
        x = nothing
        X.@for_vector_i v x i begin
            X.@for_vector_i v x j begin
                push!(pairs, (i, j))
            end
        end
        @test pairs == [(5, 5), (5, 6), (6, 5), (6, 6)]
        from, to = X.PceAny[X.ONE, X.TWO, X.NIL], X.PceAny[nothing, nothing, nothing]
        X.copyArgs(2, from, to)
        @test to[1] === X.ONE && to[2] === X.TWO && to[3] === nothing
    end

    @testset "xpce h/kernel: areas" begin
        @test X.OrientationArea(1, 1) == X.NAME_northWest &&
            X.OrientationArea(-1, 0) == X.NAME_northEast
        @test X.OrientationArea(0, -1) == X.NAME_southWest &&
            X.OrientationArea(-1, -1) == X.NAME_southEast
        @test X.NormaliseArea(10, 10, -5, 3) == (6, 10, 5, 3)
        @test X.OrientateArea(10, 10, 5, 3, X.NAME_southEast) == (14, 12, -5, -3)
        @test X.OrientateArea(10, 10, -5, 3, X.NAME_northWest) == (6, 10, 5, 3)
    end

    @testset "xpce h/str, arith, syntax, utf8, charwidth" begin
        s = X.PceString(3, false, false, 1, UInt8[0x7a, 0x61, 0x62, 0x63])
        @test X.str_fetchA(s, 0) == 0x61 && X.str_len(s) == 3 && X.isstrA(s) &&
            X.str_datasize(s) == 3
        X.str_storeA(s, 1, 0x141)
        @test X.str_fetchA(s, 1) == 0x41
        t = X.assignString(X.PceString(), s)
        @test X.str_fetchA(t, 1) == 0x41 && t.s_size == 3
        v = X.numeric_value()
        v.value.f = 1.0
        @test v.value.i == 0x3ff0000000000000 && v.type == X.NV_INTEGER
        v.value.i = 5
        @test v.value.i == 5
        @test X.Is8char(255) && !X.Is8char(256) && !X.Is8char(-1) && !X.Is8char(0x3b1)
        @test X.LC == 1 && X.XD == 0x8000 && X.AN == 0x1f
        tab = fresh(X.SyntaxTable)
        tab.table = zeros(UInt16, 256)
        tab.context = zeros(UInt8, 256)
        tab.table[0x61 + 1] = X.LC
        tab.table[0x25 + 1] = X.CS
        @test X.tislower(tab, 0x61) && !X.tislower(tab, 0x62) && !X.tislower(tab, 0x161)
        @test X.tiscommentstart(tab, 0x25) && !X.tiscommentstart1(tab, 0x25)
        @test X.UTF8_FBN(0x41) == 0 && X.UTF8_FBN(0xc3) == 1 && X.UTF8_FBN(0x80) == -1
        @test X.UTF8_FBN(0xe2) == 2 && X.UTF8_FBN(0xf0) == 3 &&
            X.UTF8_FBN(0xf8) == X.UTF8_FBN(0xfc) == -1
        # one character and the next position, as Prolog's decoder has them (xpce fcee90dfa)
        get(bytes...) = X.utf8_get_char(UInt8[bytes...], 1)
        @test get(0x41) == (0x41, 2) && get(0xc3, 0xa9) == (0xe9, 3) &&
            get(0xe2, 0x82, 0xac) == (0x20ac, 4)
        @test get(0xf0, 0x9f, 0x98, 0x80) == (0x1f600, 5) &&
            get(0xf4, 0x8f, 0xbf, 0xbf) == (0x10ffff, 5)
        @test get(0xc0, 0xaf) == (0xc0, 2) && get(0xe0, 0x80, 0xaf) == (0xe0, 2) &&
            get(0xf0, 0x80, 0x80, 0xaf) == (0xf0, 2)
        @test get(0xf4, 0x90, 0x80, 0x80) == (0xf4, 2) &&
            get(0xf8, 0x88, 0x80, 0x80, 0x80) == (0xf8, 2)
        @test get(0xe2, 0x82) == (0xe2, 2) && get(0xe2, 0x82, 0x41) == (0xe2, 2) &&
            get(0x80) == (0x80, 2)
        @test get(0xed, 0xa0, 0x80) == (0xfffd, 4)
        @test X.utf16_encode(0x1F600) == (0xD83D, 0xDE00) &&
            X.utf16_decode(0xD83D, 0xDE00) == 0x1F600
        # wide text: a unit of 2 bytes (wchar_t on Windows, utf8.h:109-150) holds U+1F600 as a pair, one of 4 bytes holds it whole
        for (T, units) in
            ((UInt16, [0xD83D, 0xDE00]), (UInt32, [0x1F600, 0]), (Int32, [0x1F600, 0]))
            out = zeros(T, 4)
            next = X.put_wchar(out, 1, 0x1F600)
            @test out[1:2] == units && next == (T === UInt16 ? 3 : 2)
            @test X.put_wchar(out, next, 0xE9) == next + 1 && out[next] == 0xE9
            @test X.get_wchar(out, 1) == (0x1F600, next) &&
                X.get_wchar(out, next) == (0xE9, next + 1)
        end
        @test X.utf16_put_char(zeros(UInt16, 2), 1, 0xFFFF) == 2 &&
            X.utf16_put_char(zeros(UInt16, 2), 1, 0x10000) == 3
        # a lead without its trail stays as it is: before another character, and at the end of the text
        @test X.get_wchar(UInt16[0xD83D, 0x41], 1) == (0xD83D, 2) &&
            X.get_wchar(UInt16[0xD83D], 1) == (0xD83D, 2)
        @test X.get_wchar(UInt32[0xD83D, 0xDE00], 1) == (0xD83D, 2)
        # utf8.c:105, the bytes of the first `len` characters: 1 + 2 + 3 + 4
        @test X.pce_utf8_enclenW(UInt32[0x41, 0xE9, 0x20AC, 0x1F600], 4) == 10
        @test X.pce_utf8_enclenW(UInt32[0x41, 0xE9, 0x20AC, 0x1F600], 3) == 6
        @test !X.VALID_CODE_POINT(0xD800) && X.VALID_CODE_POINT(0x10FFFF) &&
            !X.VALID_CODE_POINT(0x110000)
        @test X.uchar_display_width(0x300) == 0 && X.uchar_display_width(0x4E00) == 2
    end

    @testset "xpce h/objects: both methods of @pce name the definition's file" begin
        for f in (void_function, int_function)
            ms = methods(f)
            @test length(ms) == 2 && all(m -> basename(string(m.file)) == "test_h.jl", ms)
        end
        @test void_function(X.ONE, 0x01) === nothing && int_function(X.ONE) == 1
    end

    # C's pointer is an address: a call through it reaches what is there now (audit D-1706). The caller below replaces the two
    # functions while it runs, so its own world stays the one before: a plain call goes on reaching the old methods.
    @testset "xpce h/kernel: a call through a pointer reaches a later method" begin
        o = X.instance(fresh(X.Area))
        send, get = X.SendFunc(Pointed.accept), X.GetFunc(Pointed.answer)
        @test Pointed.accept(o) === false && Pointed.answer(o) === X.ONE    # the old methods, compiled
        before, plain, after, added = replaced_while_running(send, get, o)
        @test before === (false, X.ONE)
        @test plain === (false, X.ONE)                      # the control: the caller's world did not move
        @test after === (true, X.TWO)
        @test added === (true, o)                           # a function that had no method for these arguments
    end

    @testset "xpce h/kernel: the result of a call through a pointer" begin
        o = X.instance(fresh(X.Area))
        got(v) = X.callGet(X.GetFunc(() -> v))
        @test got(nothing) === nothing && got(X.ONE) === X.ONE && got(o) === o
        @test got(X.Area(o)) === o                          # a view answers its record
        f(args...) = nothing
        p = X.SeekFunction(f)
        @test got(p) === convert(X.PceAny, p) && X.SeekFunction(got(p)) === p
        @test_throws TypeError got("text")                  # no C pointer
        @test X.callSend(X.SendFunc(() -> true)) === true
        @test_throws TypeError X.callSend(X.SendFunc(() -> 1))      # a status is a Bool
    end

    # what @pce and C's functions with `...` do with an argument: the conversions C writes no cast for, and no other
    @testset "xpce h/objects: the conversion of an argument" begin
        o = X.instance(fresh(X.Area))
        area = X.Area(o)
        any = X.PceAny
        @test X.argument(any, o) === o && X.argument(any, nothing) === nothing
        @test X.argument(any, X.ONE) === X.ONE
        @test X.argument(any, area) === o                   # a view hands its record
        p = X.SeekFunction((args...) -> nothing)
        @test X.argument(any, p) === X.pointer_record(p)    # a pointer that is no object
        @test_throws MethodError X.argument(any, "text")
        @test X.argument(X.Area, area) === area
        @test X.argument(X.Area, o) === area                # the cast from `Any`
        @test X.argument(X.Area, X.Size(o)) === area        # and from another pointer type
        @test_throws MethodError X.argument(X.Area, X.ONE)
        @test_throws MethodError X.argument(X.Area, nothing)
        @test X.argument(Union{Nothing, X.Area}, nothing) === nothing
        @test X.argument(Union{Nothing, X.Area}, o) === area
        r = Ref{Int}(3)
        @test X.argument(Ref{Int}, r) === r
        @test_throws MethodError X.argument(Ref{Int}, 3)    # a result has a place, not a value
        @test X.argument(Int, 0x03) === 3
        @test_throws MethodError X.argument(Int, "text")
        V = AbstractVector{any}                             # C's `const Any argv[]`
        argv = any[X.ONE]
        @test X.argument(V, argv) === argv
        @test X.argument(V, view(argv, 1:1)) == argv
        @test_throws MethodError X.argument(V, [area])      # an array of another element type
        @test_throws MethodError X.argument(V, view([area], 1:1))   # nor a view of one
    end

    @testset "xpce h/text and state" begin
        @test X.text_event(X.TXT_FRAGMENT_CHAR, nothing, 65).character == 65
        @test X.assignChar(X.text_char(), X.text_char()).type == X.CHAR_ASCII
        @test !isdefined(X.GD, :ClassArea) && X.GD.changedLevel == 0 && isempty(X.GD.ARG)
    end
end
