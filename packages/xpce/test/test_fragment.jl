# ORIGINAL: test of packages/xpce/src/txt/fragment.jl. The expected values are read from fragment.c and shift_fragments() (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
include(joinpath(@__DIR__, "ws_stand_ins.jl"))
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(Int(i))
val(x) = x === nothing ? nothing : X.valInt(x)
"A string object of any characters."
function str(s)
    p = X.PceString()
    X.str_set_utf8(p, s)
    return X.StringObj(X.StringToString(p))
end
"A buffer that the test holds: else it is freed with its last fragment, as in C."
function buffer(s)
    tb = X.TextBuffer(new(:ClassTextBuffer, str(s)))
    X.addCodeReference(tb)
    return tb
end
chars(o) = String(
    Char[
        Char(X.str_fetch(X.StringObj(o).data, i)) for
        i in 0:(X.StringObj(o).data.s_size - 1)
    ]
)
content(tb) = chars(X.getContentsTextBuffer(tb, X.DEFAULT, X.DEFAULT))
fragment(tb, s, l) = X.Fragment(new(:ClassFragment, tb, int(s), int(l), X.NAME_bold))
place(f) = (f.start, f.length)
starts(tb) = (
    r=Int[];
    f=tb.first_fragment;
    while X.notNil(f)
        push!(r, f.start)
        f = f.next
    end;
    r
)
back(tb) = (
    r=Int[];
    f=tb.last_fragment;
    while X.notNil(f)
        push!(r, f.start)
        f = f.prev
    end;
    r
)

@testset "fragment.c the list" begin
    tb = buffer("0123456789ab")
    f = fragment(tb, 5, 2)
    @test place(f) == (5, 2) && tb.first_fragment == f && tb.last_fragment == f &&
        f.style == X.NAME_bold
    small = fragment(tb, 1, 2)
    large = fragment(tb, 1, 4)
    @test starts(tb) == [1, 1, 5] && back(tb) == [5, 1, 1] &&
        tb.first_fragment.next == large == f.prev
    @test tb.first_fragment == small                                # from the start C compares with the followers only
    last_ = fragment(tb, 9, 99)
    @test place(last_) == (9, 3) && tb.last_fragment == last_       # normalised to the text
    fragment(tb, 0, 1), fragment(tb, 8, 1), fragment(tb, 2, 1)
    @test starts(tb) == [0, 1, 1, 2, 5, 8, 9] && back(tb) == reverse(starts(tb))
    @test X.startFragment(f, int(10), X.DEFAULT) && starts(tb) == [0, 1, 1, 2, 8, 9, 10] &&
        back(tb) == reverse(starts(tb))
    X.freeObject(small)
    X.freeObject(f)
    @test starts(tb) == [0, 1, 2, 8, 9] && tb.last_fragment == last_
    @test X.getNextFragment(last_, X.DEFAULT) === nothing &&
        X.getPreviousFragment(last_, X.DEFAULT).start == 8
    @test X.getNextFragment(tb.first_fragment, X.DEFAULT) == large
    @test val(X.getFindAllFragmentsTextBuffer(tb, X.DEFAULT).size) == 5
    @test X.clearTextBuffer(tb) && X.isNil(tb.first_fragment) && X.isNil(tb.last_fragment)

    tb = buffer("0123456789ab")                                     # the largest one first, from both ends of the list
    foreach(p -> fragment(tb, p...), ((0, 1), (3, 1), (9, 1), (3, 2), (8, 1), (8, 2)))
    list = Tuple{Int, Int}[]
    next = tb.first_fragment
    while X.notNil(next)
        push!(list, place(next))
        next = next.next
    end
    @test list == [(0, 1), (3, 2), (3, 1), (8, 2), (8, 1), (9, 1)] &&
        back(tb) == [9, 8, 8, 3, 3, 0]
end

@testset "fragment.c text moves" begin
    after(at, n) = (
        tb=buffer("0123456789ab");
        f=fragment(tb, 4, 4);
        X.deleteTextBuffer(tb, int(at), int(n));
        place(f)
    )
    @test after(1, 2) == (2, 4) && after(2, 4) == (2, 2) && after(5, 2) == (4, 2)
    @test after(3, 6) == (3, 0) && after(6, 4) == (4, 2) && after(9, 2) == (4, 4) &&
        after(8, 2) == (4, 4)
    grown(at, what...) = begin
        tb = buffer("0123456789ab")
        f = fragment(tb, 4, 4)
        foreach(w -> X.includeFragment(f, w, X.ON), what)
        X.insertTextBuffer(tb, int(at), str("xy"), int(1))
        place(f)
    end
    @test grown(3) == (6, 4) && grown(4) == (6, 4) && grown(5) == (4, 6) &&
        grown(8) == (4, 4)
    @test grown(4, X.NAME_start) == (4, 6) && grown(8, X.NAME_end) == (4, 6) &&
        grown(8, X.NAME_start) == (4, 4)
    tb = buffer("0123456789ab")
    f = fragment(tb, 4, 4)
    X.appendTextBuffer(tb, str("cd"), X.DEFAULT)
    @test place(f) == (4, 4)
    @test X.includeFragment(f, X.DEFAULT, X.DEFAULT) && f.attributes == 3 &&
        X.doesIncludeFragment(f, X.NAME_end)
    @test X.includeFragment(f, X.NAME_end, X.OFF) && f.attributes == 1 &&
        !X.doesIncludeFragment(f, X.NAME_end)
    @test X.doesIncludeFragment(f, X.NAME_start)
end

@testset "fragment.c methods" begin
    tb = buffer("0123456789ab")
    f = fragment(tb, 4, 4)
    @test val(X.getStartFragment(f)) == 4 && val(X.getLengthFragment(f)) == 4 &&
        val(X.getEndFragment(f)) == 8
    @test chars(X.getStringFragment(f)) == "4567" &&
        chars(X.getSubFragment(f, int(1), int(3))) == "56"
    @test chars(X.getSubFragment(f, int(1), X.DEFAULT)) == "567"
    @test X.getSubFragment(f, int(3), int(1)) === X.getSubFragment(f, int(0), int(5)) ===
        X.getSubFragment(f, int(-1), int(1)) === nothing
    @test X.overlapFragment(f, int(4)) && X.overlapFragment(f, int(7)) &&
        !X.overlapFragment(f, int(8)) && !X.overlapFragment(f, int(3))
    @test X.overlapFragment(f, fragment(tb, 7, 3)) &&
        !X.overlapFragment(f, fragment(tb, 8, 3))
    @test X.overlapFragment(f, new(:ClassPoint, int(0), int(5))) &&
        !X.overlapFragment(f, new(:ClassPoint, int(0), int(4)))
    @test X.startFragment(f, int(6), X.OFF) && place(f) == (6, 2) &&
        X.startFragment(f, int(5), X.ON) && place(f) == (5, 2)
    @test X.endFragment(f, int(9)) && place(f) == (5, 4) && X.lengthFragment(f, int(99)) &&
        place(f) == (5, 7)
    @test X.styleFragment(f, X.NAME_italic) && f.style == X.NAME_italic

    tb = buffer("0123456789")
    f = fragment(tb, 2, 3)
    @test X.stringFragment(f, str("ABCDE")) && content(tb) == "01ABCDE56789" &&
        place(f) == (2, 5)
    @test X.insertFragment(f, int(1), str("xy")) && content(tb) == "01AxyBCDE56789" &&
        place(f) == (2, 7)
    @test X.insertFragment(f, X.DEFAULT, str("!")) &&
        chars(X.getStringFragment(f)) == "AxyBCDE!" && place(f) == (2, 8)
    @test X.insertFragment(f, int(-5), str("<")) && place(f) == (2, 9) &&
        content(tb) == "01<AxyBCDE!56789"
    @test X.deleteFragment(f, int(1), int(3)) && content(tb) == "01<BCDE!56789" &&
        place(f) == (2, 6)
    @test X.deleteFragment(f, int(4), X.DEFAULT) && content(tb) == "01<BCD56789" &&
        place(f) == (2, 4)
    @test X.deleteFragment(f, int(9), int(1)) && X.deleteFragment(f, int(1), int(0)) &&
        place(f) == (2, 4)
    @test X.getContainedInFragment(f) === nothing
end
