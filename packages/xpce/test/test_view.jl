# ORIGINAL: test of packages/xpce/src/win/view.jl. The expected values are worked out from view.c (no xpce runs here). While
# txt/editor.c is not ported the editor is a record and its functions only note what they are given.
include("booted_windows.jl")

const FORWARDED = (
    :clearEditor, :selectionEditor, :normaliseEditor, :scrollToEditor,
    :scrollVerticalEditor,
    :formatEditor, :backgroundEditor, :colourEditor
)
foreach(f -> note(f, true), FORWARDED)
const EDITOR = record(X.Editor, :ClassEditor)
EDITOR.font = FONT
function view_of(editor)
    v = record(X.View, :ClassView)
    v.editor, v.area, v.pen = editor, area(0, 0, 0, 0), X.ZERO
    v.tile = v.decoration = v.device = v.fixed_graphicals = X.NIL
    return v
end

@testset "size in characters" begin                        # view.c requestGeometryView: a font of 8 by 12 + 4
    v = view_of(EDITOR)
    @test X.requestGeometryView(v, int(1), int(2), int(10), int(3))
    @test numbers(v.area) == (1, 2, 80, 48)
    @test X.requestGeometryView(v, X.DEFAULT, X.DEFAULT, X.DEFAULT, int(2))
    @test numbers(v.area) == (1, 2, 80, 32)
end

@testset "what the editor does" begin                      # view.c:148- the methods overruled
    v = view_of(EDITOR)
    drawn()
    X.clearView(v)
    X.selectionView(v, int(1), int(2), X.NAME_active)
    X.normaliseView(v, int(3), int(4))
    X.scrollToView(v, int(5), int(6))
    X.scrollVerticalView(v, X.NAME_forwards, X.NAME_page, int(7))
    X.formatView(v, name("x"), 1, X.PceAny[int(8)])
    X.backgroundView(v, X.NIL)
    X.colourView(v, X.DEFAULT)
    @test drawn() == [
        (:clearEditor, EDITOR), (:selectionEditor, EDITOR, int(1), int(2), X.NAME_active),
        (:normaliseEditor, EDITOR, int(3), int(4)),
        (:scrollToEditor, EDITOR, int(5), int(6)),
        (:scrollVerticalEditor, EDITOR, X.NAME_forwards, X.NAME_page, int(7)),
        (:formatEditor, EDITOR, name("x"), 1, [int(8)]), (:backgroundEditor, EDITOR, X.NIL),
        (:colourEditor, EDITOR, X.DEFAULT)
    ]
end
