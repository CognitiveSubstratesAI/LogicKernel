# ORIGINAL: gra/cursor.c, named cursors and cursors from an image. Expected values are worked out from the C.
include("bare_records.jl")

const Cursor_ = bareclass(10, 11)
const Animation_ = bareclass(12, 13)
const Image_ = bareclass(14, 15)
X.GD.ClassAnimation = Animation_
X.GD.ClassPoint = Other_
X.GD.CursorTable = bare(X.HashTable, Other_)

const KIND = Ref{Any}(nothing)
const SUMMARY = Ref{Any}(nothing)
replace_function(:errorPce, false)
replace_function(:ws_cursor_font_index, name -> name == X.NAME_arrow ? int(0) : nothing)
replace_function(:ws_cursor_kind, name -> KIND[])
replace_function(:ws_cursor_summary, name -> SUMMARY[])
const TEXT = bare(X.CharArray, Other_)
replace_function(:CtoString, s -> TEXT)
define_function(:getAppendName, (name, suffix) -> suffix)
define_function(:protectObject, o -> true)
replace_function(:newAssoc)
replace_function(:appendHashTable)
define_function(:newObject, (class, args...) -> point(0, 0))
define_function(:copyPoint, (p, q) -> (p.x=q.x; p.y=q.y; true))
define_function(
    :getElementVector, (v, i) -> begin
        n = X.valInt(i)
        n <= X.valInt(v.size) ? v.elements[n] : nothing
    end
)

at(p) = (X.valInt(p.x), X.valInt(p.y))
image(hot) = bare(X.Image, Image_; hot_spot=hot)

@testset "a named cursor" begin
    c = bare(X.CursorObj, Cursor_)
    @test !X.initialiseCursor(c, X.NAME_box, X.DEFAULT, X.DEFAULT)
    @test last(calls()) == (:errorPce, X.NAME_noNamedCursor, X.NAME_box)

    @test X.initialiseCursor(c, X.NAME_arrow, X.DEFAULT, X.DEFAULT)
    @test c.name == X.NAME_arrow && c.kind == X.NAME_x11 && X.isNil(c.summary)
    seen = calls()
    @test seen[end - 1] == (:newAssoc, X.NAME_Cursor, c)
    @test seen[end] == (:appendHashTable, X.GD.CursorTable, X.NAME_arrow, c)

    KIND[] = X.NAME_system
    SUMMARY[] = "four"
    @test X.initialiseCursor(c, X.NAME_arrow, X.DEFAULT, X.DEFAULT)
    @test c.kind == X.NAME_system && c.summary == TEXT
    @test (:CtoString, "four") in calls()
end

@testset "a cursor from an image" begin
    calls()
    c = bare(X.CursorObj, Cursor_)
    i = image(point(3, 4))
    @test X.initialiseCursor(c, X.NIL, i, X.DEFAULT)
    @test c.kind == X.NAME_image && c.image == i && at(c.hot_spot) == (3, 4)
    @test c.hot_spot != i.hot_spot                             # a copy
    @test isempty(calls())                                     # no name: not in the table

    @test X.initialiseCursor(c, X.NIL, image(X.NIL), X.DEFAULT) && at(c.hot_spot) == (0, 0)
    hot = point(7, 8)
    @test X.initialiseCursor(c, X.NIL, i, hot) && c.hot_spot == hot

    a = bare(X.Animation, Animation_; frames=vector(image(point(5, 6)), i))
    @test X.initialiseCursor(c, X.NIL, a, X.DEFAULT)
    @test c.kind == X.NAME_animation && c.image == a && at(c.hot_spot) == (5, 6)
    empty = bare(X.Animation, Animation_; frames=vector())
    @test !X.initialiseCursor(c, X.NIL, empty, X.DEFAULT)
    @test calls() == [(:errorPce, X.instance(empty), X.NAME_noData)]
end
