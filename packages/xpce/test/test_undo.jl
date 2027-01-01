# ORIGINAL: test of packages/xpce/src/txt/undo.jl. The expected values are read from undo.c (no xpce runs here).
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
buffer(s) = X.TextBuffer(new(:ClassTextBuffer, str(s)))
chars(o) = String(
    Char[
        Char(X.str_fetch(X.StringObj(o).data, i)) for
        i in 0:(X.StringObj(o).data.s_size - 1)
    ]
)
content(tb) = chars(X.getContentsTextBuffer(tb, X.DEFAULT, X.DEFAULT))
insert!!(tb, at, s) = X.insertTextBuffer(tb, int(at), str(s), int(1))
delete!!(tb, at, n) = X.deleteTextBuffer(tb, int(at), int(n))
text(c) = String(Char[Char(x) for x in c.text])
"A buffer whose first insert is one marked cell."
marked(s) = (tb=buffer(s); X.markUndoTextBuffer(tb); tb)

@testset "undo.c undoing" begin
    tb = marked("hello")
    ub = tb.undo_buffer
    @test ub.size == 10000 && ub.client == tb && ub.head.marked &&
        ub.lastmark === ub.head === ub.current
    @test (ub.head.where, ub.head.len, ub.head.type) == (0, 5, X.UNDO_INSERT)
    @test ub.checkpoint === X.NOCHECKPOINT                          # ->initialise sets <-modified without ->modified
    @test X.checkpointUndoTextBuffer(tb) && ub.checkpoint === ub.head
    insert!!(tb, 5, " world")
    @test ub.head.previous === ub.tail && ub.tail.next === ub.head && ub.current === ub.tail
    X.markUndoTextBuffer(tb)
    @test tb.modified == X.ON && ub.current === ub.head
    @test val(X.getUndoTextBuffer(tb)) == 5 && content(tb) == "hello"
    @test tb.modified == X.OFF && ub.undone                         # the checkpoint
    X.markUndoTextBuffer(tb)
    @test !ub.undone && ub.current !== ub.head                      # the next undo goes on
    @test val(X.getUndoTextBuffer(tb)) == 0 && content(tb) == ""
    @test X.getUndoTextBuffer(tb) === nothing && !X.undoTextBuffer(tb)
    @test X.resetUndoTextBuffer(tb) && tb.undo_buffer === nothing && !X.undoTextBuffer(tb)

    tb = marked("abcdef")
    delete!!(tb, 1, 2), X.markUndoTextBuffer(tb)
    @test content(tb) == "adef" && val(X.getUndoTextBuffer(tb)) == 3 &&
        content(tb) == "abcdef"
    tb = marked("abαdef")
    delete!!(tb, 1, 2)
    @test tb.undo_buffer.head.iswide && tb.undo_buffer.head.text == UInt32['b', 'α']
    X.markUndoTextBuffer(tb)
    @test X.undoTextBuffer(tb) && content(tb) == "abαdef"
end

@testset "undo.c cells grow" begin
    head(tb) = (h=tb.undo_buffer.head; (h.type, h.where, h.len))
    tb = buffer("hello")
    insert!!(tb, 5, "!!")
    @test head(tb) == (X.UNDO_INSERT, 0, 7) && tb.undo_buffer.head === tb.undo_buffer.tail
    tb = marked("hello")
    insert!!(tb, 5, "c"), insert!!(tb, 5, "b")
    @test content(tb) == "hellobc" && head(tb) == (X.UNDO_INSERT, 5, 1)    # not adjacent: 5 + 1 != 5
    tb = marked("hello")
    insert!!(tb, 5, "c"), insert!!(tb, 4, "b")
    @test head(tb) == (X.UNDO_INSERT, 5, 2)                         # C moves `where` only while LSP changes are collected
    tb = marked("hello")
    X.lspChangesTextBuffer(tb, X.ON)
    insert!!(tb, 5, "c"), insert!!(tb, 4, "b")
    @test head(tb) == (X.UNDO_INSERT, 4, 2)

    for (first_, second) in (((2, 1), (2, 1)), ((3, 1), (2, 1)))    # forward, backward
        tb = marked("abcdef")
        delete!!(tb, first_...), delete!!(tb, second...)
        h = tb.undo_buffer.head
        @test content(tb) == "abef" && text(h) == "cd" &&
            (h.where, h.len, h.u16_len) == (2, 2, 2)
        X.markUndoTextBuffer(tb)
        @test X.undoTextBuffer(tb) && content(tb) == "abcdef"
    end
    for order in ((1, 2), (2, 1))
        tb = marked("abcdef")
        foreach(i -> X.characterTextBuffer(tb, int(i), int('X')), order)
        h = tb.undo_buffer.head
        @test content(tb) == "aXXdef" && text(h) == "bc" &&
            (h.type, h.where, h.len) == (X.UNDO_CHANGE, 1, 2)
        @test h.u16_len == (order == (1, 2) ? 2 : 1)                # backward: C sets it to the last length
        X.markUndoTextBuffer(tb)
        @test val(X.getUndoTextBuffer(tb)) == 3 && content(tb) == "abcdef"
    end
end

@testset "undo.c the storage" begin
    @test X.AllocRound(1) == 8 && X.AllocRound(8) == 8 && X.UndoDeleteSize(1) == 73 &&
        X.UndoChangeSize(0) == 72
    tb = marked("hello")
    ub = tb.undo_buffer
    @test (ub.head.address, ub.head.size, ub.free) == (0, 56, 56)
    delete!!(tb, 0, 1)
    @test (ub.head.address, ub.head.size, ub.free) == (56, 80, 136)
    delete!!(tb, 0, 4)
    @test (ub.head.address, ub.head.size, ub.free) == (56, 80, 136) && ub.head.len == 5

    full() = begin
        ub = X.createUndoBuffer(200)
        ub.client = buffer("")
        cells = map(1:3) do _                                       # each marked, as markUndoTextBuffer() does
            c = X.new_undo_cell(ub, 56)
            c.marked = true
            ub.lastmark = c
        end
        (ub, cells)
    end
    ub, c = full()
    @test [x.address for x in c] == [0, 56, 112] && ub.free == 168 && ub.tail === c[1] &&
        ub.head === c[3]
    @test X.Between(ub, 168, 112) == 56 && X.Between(ub, 0, 112) == 88
    ub.current = ub.checkpoint = c[1]
    d = X.new_undo_cell(ub, 56)                                     # no room at the end: over the oldest
    @test d.address == 0 && d.previous === c[3] && ub.tail === c[2] &&
        c[2].previous === nothing
    @test ub.current === nothing && ub.checkpoint === X.NOCHECKPOINT && ub.free == 56
    @test X.resize_undo_cell(ub, d, 40) && ub.free == 40
    @test X.resize_undo_cell(ub, d, 80) && ub.tail === c[3] && ub.free == 80
    ub, c = full()
    # the new size has to fit behind the cell, not only what is added: 32 bytes are left there
    @test !X.resize_undo_cell(ub, c[3], 40) && ub.head === c[3] && ub.free == 168 &&
        c[3].size == 56
    @test X.resize_undo_cell(ub, c[3], 32) && ub.free == 144 && c[3].size == 32
    ub = X.createUndoBuffer(200)                                    # no mark after the first cell: the sequence is too big
    ub.client = buffer("")
    @test X.new_undo_cell(ub, 56) !== nothing && X.new_undo_cell(ub, 56).address == 56 &&
        !ub.aborted
    @test X.new_undo_cell(ub, 56) === nothing && ub.aborted &&
        ub.head === ub.lastmark === nothing && ub.free == 0

    tb = buffer("0123456789")
    @test X.undoBufferSizeTextBuffer(tb, int(100)) && tb.undo_buffer === nothing
    delete!!(tb, 0, 2)                                              # 80 of 104 bytes: more than half
    ub = tb.undo_buffer
    @test ub.size == 104 && ub.aborted && ub.head === nothing && content(tb) == "23456789"
    insert!!(tb, 0, "x")
    @test ub.head === nothing && X.markUndoTextBuffer(tb) && !ub.aborted
    @test X.undoBufferSizeTextBuffer(tb, int(0)) && insert!!(tb, 0, "y") &&
        tb.undo_buffer === nothing
end

@testset "undo.c LSP changes" begin
    range(c) = Tuple(
        val(getproperty(c, f)) for
        f in (:start_line, :start_position, :end_line, :end_position, :length)
    )
    function changes(tb)
        X.markUndoTextBuffer(tb)
        ch = X.getLspChangesTextBuffer(tb, X.DEFAULT)
        ch === nothing && return nothing
        return [X.TextChange(X.getNth1Chain(ch, int(i))) for i in 1:val(ch.size)]
    end
    tb = marked("ab\ncd")
    X.lspChangesTextBuffer(tb, X.ON)
    @test changes(tb) === nothing
    insert!!(tb, 4, "x")
    c, = changes(tb)
    @test range(c) == (1, 1, 1, 1, 0) && chars(c.replacement) == "x"
    @test val(X.getSizeTextChange(c)) == 72 + 40 + 1 && X.isDefault(tb.lsp_changes)
    delete!!(tb, 0, 3)
    c, = changes(tb)
    @test range(c) == (0, 0, 1, 0, 3) && X.isNil(c.replacement) &&
        val(X.getSizeTextChange(c)) == 72
    X.characterTextBuffer(tb, int(1), int('y')), insert!!(tb, 0, "😀")
    two = changes(tb)
    @test length(two) == 2 && range(two[1]) == (0, 1, 0, 2, 1) &&
        chars(two[1].replacement) == "y"
    @test range(two[2]) == (0, 0, 0, 0, 0) && chars(two[2].replacement) == "😀"
    insert!!(tb, 0, "z"^10001)
    @test X.isDefault(tb.lsp_changes)
    X.markUndoTextBuffer(tb)
    @test X.isNil(tb.lsp_changes)                                   # too much: given up
end
