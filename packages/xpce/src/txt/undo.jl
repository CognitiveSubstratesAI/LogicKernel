# UPSTREAM: swipl-devel packages/xpce/src/txt/undo.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# TEXTBUFFER UNDO
#
# This module implements multi-action undo for textbuffers. Only three basic operations are defined on textbuffers: deleting,
# inserting and change. For any of these, a record is made that describes the change. For insertions, this just defines the place and
# the size. For deletions and changes the old text is stored as well. Undo simply implies to walk back this change and perform the
# inverse operations.
#
# The records are stored in an `undo buffer'. This buffer operates as a cycle. New records are appended to the end. If the buffer is
# full, old records are destroyed at the start, just until enough space is available to store the new record. The elements are linked
# in a double linked chain. The backward links are used to perform the incremental undo's, the forward links are used to destroy old
# undo records. The head and tail members point to the last inserted, resp. oldest cell in the chain. The free member points ahead of
# the head and describes where to allocate the next cell. The current describes the cell to be undone on the next ->undo message. While
# performing undos this pointer goes backwards in the list. On any other operation it is placed at the head of the list.
#
# Finally, the checkpoint member describes the head cell at the moment ->modified @off was send to the textbuffer the last time. If
# undoing hits this cell it will again mark the buffer as not modified.
#
# __Change forwarding__
#
# To accommodate LSP (Language Service Protocol), we need to be able to send incremental updates. An LSP change consists of
#
#   - A range, expressed as `start` and `end`, where positions are 0-based line and line position, where the line position is counted
#     in UTF-16 entities ...
#   - Length of the range in UTF-16 entities
#   - Replacement text
#
# This maps as follows to our three undo cell types:
#
#   - An _insert_ has the same `start` and `end` and a text to be inserted.
#   - A _delete_ uses the range to describe the deleted material, using no replacement text.
#   - A _change_ uses the range and the replacement text. Our replaces always replace with the same number of characters (Unicode code
#     points).
#
# We must generate a list of the above change descriptions for the changes that result from processing an event. At the end of the event
# markUndoTextBuffer() is called. While collecting the changes, undo cells are extended on adjacent changes, creating a new undo cell for
# a new series or if the next action is not adjacent or of different type. Thus, we can
#
#   - If we create a new undo cell, push the previous cell on the change list.
#   - On markUndoTextBuffer(), push the previous cell on the change list. if the change list is not empty, dispatch it.

# In Julia: a cell is a record of its own and holds its text; `address` is its place in the storage, in bytes from the start, with C's
# sizes, because these decide which old cells must go. C's three structs that begin with COMMON_CELL are one record, as C casts between them.

# PORT: undo.c MAX_CHANGESET_SIZE
const MAX_CHANGESET_SIZE = 10000

# PORT: undo.c UNDO_DELETE
const UNDO_DELETE = 0              # action types
# PORT: undo.c UNDO_INSERT
const UNDO_INSERT = 1
# PORT: undo.c UNDO_CHANGE
const UNDO_CHANGE = 2

# PORT: undo.c undo_cell
mutable struct undo_cell
    const address::Int
    previous::Union{Nothing, undo_cell}    # previous cell
    next::Union{Nothing, undo_cell}        # next in chain
    size::Int                              # size in chars
    marked::Bool                           # marked as interactive cell
    type::Int                              # type of action (UNDO_*)
    lpos::lsp_pos                          # LSP line/position notation
    var"where"::Int                        # start address of delete
    len::Int                               # number of characters deleted there
    # undo_delete and undo_change only
    iswide::Bool
    u16_len::Int                           # Maintain range length
    epos::lsp_pos                          # End position
    text::Union{Vector{charA}, Vector{charW}}    # by `iswide`: ISO Latin-1 text, wide character text
end
undo_cell(address::Int) = undo_cell(
    address, nothing, nothing, 0, false, 0, lsp_pos(0, 0), 0, 0, false, 0,
    lsp_pos(0, 0), charA[]
)
# PORT: undo.c UndoCell
const UndoCell = undo_cell
# PORT: undo.c undo_delete
const undo_delete = undo_cell
# PORT: undo.c UndoDelete
const UndoDelete = undo_delete
# PORT: undo.c undo_insert
const undo_insert = undo_cell
# PORT: undo.c UndoInsert
const UndoInsert = undo_insert
# PORT: undo.c undo_change
const undo_change = undo_cell
# PORT: undo.c UndoChange
const UndoChange = undo_change

# PORT: undo.c NOCHECKPOINT
const NOCHECKPOINT = undo_cell(-1)

# PORT: undo.c undo_buffer
mutable struct undo_buffer
    client::TextBuffer                     # so we know whom to talk to
    size::Int                              # size of buffer in chars
    changeset_size::Int                    # Total size of pending changes
    undone::Bool                           # last action was an undo
    aborted::Bool                          # sequence was too big, aborted
    current::Union{Nothing, UndoCell}      # current undo cell for undos
    checkpoint::Union{Nothing, UndoCell}   # non-modified checkpoint
    lastmark::Union{Nothing, UndoCell}     # last marked cell
    head::Union{Nothing, UndoCell}         # first cell
    tail::Union{Nothing, UndoCell}         # last cell
    free::Int                              # allocate next one here
    buffer::Union{Nothing, Int}            # buffer storage: the address 0
end
undo_buffer() = undo_buffer(
    TextBuffer(NIL), 0, 0, false, false, nothing, nothing, nothing, nothing, nothing, 0,
    nothing
)
# (text.h) typedef struct undo_buffer *UndoBuffer
const UndoBuffer = undo_buffer

# C's istbA() of this file has no user. Addresses are numbers here, so Distance() takes these.

# PORT: undo.c Round as Round_undo
@inline Round_undo(n::Int, r::Int)::Int = (n + r - 1) & ~(r - 1)
# PORT: undo.c AllocRound
@inline AllocRound(s::Int)::Int = Round_undo(s, 8)     # sizeof(UndoCell)
# PORT: undo.c Distance
@inline Distance(p1::Int, p2::Int)::Int = p1 - p2
# PORT: undo.c SizeAfter
@inline SizeAfter(ub::UndoBuffer, size::Int)::Bool = size <= ub.size - Distance(ub.free, 0)
# PORT: undo.c UndoDeleteSize
@inline UndoDeleteSize(len::Int)::Int = 72 + len       # offsetof(struct undo_delete, text)
# PORT: undo.c UndoChangeSize
@inline UndoChangeSize(len::Int)::Int = 72 + len
"C's `sizeof(struct undo_insert)`."
const sizeof_undo_insert = 56

# PORT: undo.c createUndoBuffer
@pce function createUndoBuffer(size::Int)::UndoBuffer
    ub = undo_buffer()

    ub.size = AllocRound(size)
    ub.buffer = 0
    ub.aborted = false
    ub.client = TextBuffer(NIL)
    resetUndoBuffer(ub)

    return ub
end

# PORT: undo.c resetUndoBuffer
@pce function resetUndoBuffer(ub::UndoBuffer)::Nothing
    ub.current = ub.lastmark = ub.head = ub.tail = nothing
    ub.checkpoint = NOCHECKPOINT
    ub.free = 0                                        # ub->buffer
end

# PORT: undo.c destroyUndoBuffer
@pce function destroyUndoBuffer(ub::UndoBuffer)::Nothing
    if ub.buffer !== nothing
        ub.buffer = nothing
    end
end

# PORT: undo.c getUndoTextBuffer
"Undo a command, returning the new caret position."
@pce function getUndoTextBuffer(tb::TextBuffer)::PceInt
    caret = -1

    if tb.undo_buffer !== nothing
        ub::UndoBuffer = tb.undo_buffer

        cell = ub.current
        cell === nothing && return nothing             # No further undo's

        while cell !== nothing
            @DEBUG NAME_undo Cprintf("Undo using cell %d: ", Distance(cell.address, 0))
            if cell.type == UNDO_DELETE
                d::UndoDelete = cell
                s = PceString()
                s.s_size = d.len
                s.s_iswide = d.iswide
                if d.iswide                            # one union in C, so the two are the same
                    s.s_textA = d.text
                else
                    s.s_textW = d.text
                end
                @DEBUG NAME_undo Cprintf("Undo delete at %ld, len=%ld\n", d.where, d.len)
                insert_textbuffer(tb, d.where, 1, s)
                caret = maxPCE(caret, d.where + d.len)
            elseif cell.type == UNDO_INSERT
                i::UndoInsert = cell
                @DEBUG NAME_undo Cprintf("Undo insert at %ld, len=%ld\n", i.where, i.len)
                delete_textbuffer(tb, i.where, i.len)
                caret = maxPCE(caret, i.where)
            elseif cell.type == UNDO_CHANGE
                c::UndoChange = cell
                s = PceString()
                s.s_size = c.len
                s.s_iswide = c.iswide
                if c.iswide
                    s.s_textA = c.text
                else
                    s.s_textW = c.text
                end
                @DEBUG NAME_undo Cprintf("Undo change at %ld, len=%ld\n", c.where, c.len)
                change_textbuffer(tb, c.where, s)
                caret = maxPCE(caret, c.where + c.len)
            end

            cell = cell.previous
            if cell === nothing || cell.marked == true
                ub.current = cell

                if cell === ub.checkpoint              # reached non-modified checkpoint
                    @DEBUG NAME_undo Cprintf("Reset modified to @off\n")
                    CmodifiedTextBuffer(tb, OFF)
                end

                changedTextBuffer(tb)
                ub.undone = true
                return toInt(caret)
            end
        end
    end

    return nothing
end

# PORT: undo.c undoTextBuffer
@pce function undoTextBuffer(tb::TextBuffer)::status
    return getUndoTextBuffer(tb) !== nothing ? SUCCEED : FAIL
end

# PORT: undo.c getUndoBufferTextBuffer
@pce function getUndoBufferTextBuffer(tb::TextBuffer)::Union{Nothing, UndoBuffer}
    tb.undo_buffer !== nothing && return tb.undo_buffer

    if isDefault(tb.undo_buffer_size)
        @assign tb undo_buffer_size getClassVariableValueObject(tb, NAME_undoBufferSize)
    end

    if tb.undo_buffer_size != ZERO
        tb.undo_buffer = createUndoBuffer(valInt(tb.undo_buffer_size))
        tb.undo_buffer.client = tb
    end

    return tb.undo_buffer
end

# PORT: undo.c undoBufferSizeTextBuffer
@pce function undoBufferSizeTextBuffer(tb::TextBuffer, size::PceInt)::status
    if tb.undo_buffer_size != size
        if tb.undo_buffer !== nothing
            destroyUndoBuffer(tb.undo_buffer)
            tb.undo_buffer = nothing
        end

        @assign tb undo_buffer_size size
    end

    return SUCCEED
end

# PORT: undo.c markUndoTextBuffer
@pce function markUndoTextBuffer(tb::TextBuffer)::status
    ub = getUndoBufferTextBuffer(tb)
    if ub !== nothing
        @DEBUG NAME_undo Cprintf("markUndoTextBuffer(%s)\n", pp(tb))

        pushLspChanges(ub)
        if ub.head !== nothing
            ub.head.marked = true
            ub.lastmark = ub.head
        end

        if ub.undone == false
            ub.current = ub.head
        end

        ub.undone = false
        ub.aborted = false
    end

    return SUCCEED
end

# PORT: undo.c resetUndoTextBuffer
@pce function resetUndoTextBuffer(tb::TextBuffer)::status
    if tb.undo_buffer !== nothing
        destroyUndoBuffer(tb.undo_buffer)
        tb.undo_buffer = nothing
    end

    return SUCCEED
end

# PORT: undo.c checkpointUndoTextBuffer
@pce function checkpointUndoTextBuffer(tb::TextBuffer)::status
    ub = getUndoBufferTextBuffer(tb)
    if ub !== nothing
        ub.checkpoint = ub.head
    end

    return SUCCEED
end

# PORT: undo.c destroy_oldest_undo
@pce function destroy_oldest_undo(ub::UndoBuffer)::Nothing
    if ub.tail !== nothing
        ub.tail.marked = false
    end

    while ub.tail !== nothing && ub.tail.marked == false
        if ub.tail === ub.current
            ub.current = nothing
        end
        if ub.tail === ub.checkpoint
            ub.checkpoint = NOCHECKPOINT
        end
        if ub.tail === ub.head
            resetUndoBuffer(ub)
            return nothing
        end
        if ub.tail.next !== nothing
            ub.tail.next.previous = nothing
        end
        ub.tail = ub.tail.next
    end

    if ub.tail === nothing
        resetUndoBuffer(ub)
    end
end

# ── ALLOCATION ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: undo.c Between
@pce function Between(ub::UndoBuffer, new_::Int, old::Int)::Int
    new_ > old && return Distance(new_, old)

    return ub.size - Distance(old, new_)
end

# PORT: undo.c new_undo_cell
"Allocate a new undo size with the requested size in bytes."
@pce function new_undo_cell(ub::UndoBuffer, size::Int)::Union{Nothing, UndoCell}
    ub.aborted && return nothing

    size = AllocRound(size)
    if size > ub.size ÷ 2                              # Too big: destroy all
        errorPce(ub.client, NAME_undoOverflow)

        ub.aborted = true
        resetUndoBuffer(ub)
        return nothing
    end

    pushLspChanges(ub)

    while true
        ub.head === nothing && break                   # Empty: new cell is head & tail

        if ub.tail.address < ub.free
            SizeAfter(ub, size) && break
            ub.free = 0                                # ub->buffer
        elseif size <= Distance(ub.tail.address, ub.free)
            break
        end

        destroy_oldest_undo(ub)
    end

    if ub.lastmark !== nothing && Between(ub, ub.free, ub.lastmark.address) >= ub.size ÷ 2
        errorPce(ub.client, NAME_undoOverflow)

        ub.aborted = true
        resetUndoBuffer(ub)
        return nothing
    end

    new_ = undo_cell(ub.free)
    new_.size = size
    new_.marked = false
    new_.next = nothing
    new_.previous = ub.head
    if ub.head === nothing                             # empty
        ub.tail = new_
        ub.lastmark = new_
    else
        ub.head.next = new_
    end
    ub.head = new_
    ub.free = new_.address + size

    @DEBUG NAME_undo Cprintf("Cell at %d size=%d: ", Distance(new_.address, 0), new_.size)
    return new_
end

# PORT: undo.c resize_undo_cell
"Resize the current undo-cell to be at least <size> characters."
@pce function resize_undo_cell(ub::UndoBuffer, cell::UndoCell, size::Int)::Bool
    size = AllocRound(size)
    @pceassert cell === ub.head
    cell.size == size && return true

    while ub.tail !== nothing &&
          ub.tail.address > cell.address &&
          size > Distance(ub.tail.address, cell.address) &&
          ub.head !== nothing
        destroy_oldest_undo(ub)
    end

    if ub.head !== nothing && (
        (
            ub.tail.address > cell.address && size < Distance(ub.tail.address, cell.address)
        ) ||
        (ub.tail.address <= cell.address && SizeAfter(ub, size))
    )
        cell.size = size
        ub.free = cell.address + size
        @DEBUG NAME_undo Cprintf(
            "Resized cell at %d size=%d\n", Distance(cell.address, 0), cell.size
        )
        return true
    end

    @DEBUG NAME_undo if ub.head === nothing
        Cprintf("**** UNDO buffer overflow ****\n")
    else
        Cprintf("**** UNDO buffer circle ****\n")
    end

    return false
end

# PORT: undo.c get_string_undo_cell
@pce function get_string_undo_cell(
    tb::TextBuffer, where_::Int, len::Int
)::Union{Nothing, StringObj}
    gap_start = tb.gap_start
    repl = getContentsTextBuffer(tb, toInt(where_), toInt(len))
    room_text_buffer(tb, gap_start, 0)
    return repl
end

# PORT: undo.c get_text_change_undo_cell
@pce function get_text_change_undo_cell(
    tb::TextBuffer, c::UndoCell
)::Union{Nothing, TextChange}
    if c.type == UNDO_DELETE
        return newObject(
            GD.ClassTextChange,
            toInt(c.lpos.line), toInt(c.lpos.pos),
            toInt(c.epos.line), toInt(c.epos.pos),
            toInt(c.u16_len)
        )
    elseif c.type == UNDO_INSERT
        c.len > MAX_CHANGESET_SIZE && return nothing
        repl = get_string_undo_cell(tb, c.where, c.len)
        return newObject(
            GD.ClassTextChange,
            toInt(c.lpos.line), toInt(c.lpos.pos),
            DEFAULT, DEFAULT, DEFAULT, repl
        )
    elseif c.type == UNDO_CHANGE
        c.len > MAX_CHANGESET_SIZE && return nothing
        repl = get_string_undo_cell(tb, c.where, c.len)
        return newObject(
            GD.ClassTextChange,
            toInt(c.lpos.line), toInt(c.lpos.pos),
            toInt(c.epos.line), toInt(c.epos.pos),
            toInt(c.u16_len), repl
        )
    else
        @pceassert false
        return nothing
    end
end

# PORT: undo.c pushLspChanges
"""
Push a change to the changeset. This cancels collecting changeset data if the collective size of the changes exceeds
`MAX_CHANGESET_SIZE`.
"""
@pce function pushLspChanges(ub::UndoBuffer)::Nothing
    tb = ub.client

    if !isNil(tb.lsp_changes)
        uc = ub.head
        if uc !== nothing && !uc.marked
            tc = get_text_change_undo_cell(tb, uc)
            if tc !== nothing
                sz = valInt(getSizeTextChange(tc))
                if isDefault(tb.lsp_changes)
                    @assign tb lsp_changes newObject(GD.ClassChain, tc)
                    ub.changeset_size = sz
                else
                    appendChain(tb.lsp_changes, tc)
                    ub.changeset_size += sz
                end
                if ub.changeset_size > MAX_CHANGESET_SIZE
                    @assign tb lsp_changes NIL
                end
            else
                @assign tb lsp_changes NIL
            end
        end
    end
end

# PORT: undo.c init_lsp_pos
@pce function init_lsp_pos(tb::TextBuffer, c::UndoCell)::Nothing
    if tb.lsp_changes != NIL
        c.lpos.line = 0
        c.lpos.pos = 0
        update_lsp_pos_text_buffer(tb, 0, c.where, c.lpos)
    end
end

# PORT: undo.c move_lsp_pos
@pce function move_lsp_pos(tb::TextBuffer, c::UndoCell, to::Int)::Nothing
    if tb.lsp_changes != NIL
        update_lsp_pos_text_buffer(tb, c.where, to, c.lpos)
        c.where = to
    end
end

# PORT: undo.c register_insert_textbuffer
"Called _before_ the text is inserted. (`len` is a `size_t` in C, so `len > 0` is `len != 0`.)"
@pce function register_insert_textbuffer(tb::TextBuffer, where_::Int, len::Int)::Nothing
    ub = len != 0 ? getUndoBufferTextBuffer(tb) : nothing
    if ub !== nothing
        i = ub.head

        if i !== nothing && i.type == UNDO_INSERT && i.marked == false
            if i.where + i.len == where_
                i.len += len
                @DEBUG NAME_undo Cprintf(
                    "Insert at %zd right-grown %zd bytes\n", i.where, i.len
                )
                return nothing
            elseif where_ + len == i.where
                i.len += len
                move_lsp_pos(tb, i, where_)
                @DEBUG NAME_undo Cprintf(
                    "Insert at %zd left-grown %zd bytes\n", i.where, i.len
                )
                return nothing
            end
        end

        i = new_undo_cell(ub, sizeof_undo_insert)
        i === nothing && return nothing
        i.type = UNDO_INSERT
        i.where = where_
        i.len = len
        init_lsp_pos(tb, i)
        @DEBUG NAME_undo Cprintf("New Insert at %ld, %ld bytes\n", i.where, i.len)
    end
end

# PORT: undo.c copy_undo_del
@pce function copy_undo_del(
    tb::TextBuffer, from::Int, len::Int, udc::UndoDelete, offset::Int
)::Nothing
    if udc.iswide
        W = udc.text::Vector{charW}
        for i in 0:(len - 1)
            W[offset + i + 1] = fetch_textbuffer(tb, from + i) % charW
        end
    else
        A = udc.text::Vector{charA}
        for i in 0:(len - 1)
            A[offset + i + 1] = fetch_textbuffer(tb, from + i) % charA
        end
    end
end

# PORT: undo.c register_delete_textbuffer
"Called before the text is actually being deleted."
@pce function register_delete_textbuffer(tb::TextBuffer, where_::Int, len::Int)::Nothing
    need_wide = false

    for i in where_:(where_ + len - 1)
        c = fetch_textbuffer(tb, i) % UInt32           # wint_t

        tisendsline(tb.syntax, c) && (tb.lines -= 1)
        c > 0xff && (need_wide = true)
    end

    ub = len != 0 ? getUndoBufferTextBuffer(tb) : nothing
    if ub !== nothing
        udc = ub.head

        if udc !== nothing &&
            udc.type == UNDO_DELETE &&
            udc.marked == false &&
            tb.buffer.s_iswide == udc.iswide
            if where_ == udc.where                     # forward delete
                cell_size = len + udc.len
                udc.iswide && (cell_size *= sizeof(charW))

                if resize_undo_cell(ub, udc, UndoDeleteSize(cell_size))
                    resize!(udc.text, udc.len + len)
                    copy_undo_del(tb, where_, len, udc, udc.len)
                    udc.len += len
                    udc.u16_len += u16_range_length(tb, where_, len)
                    update_lsp_pos_text_buffer(
                        tb, udc.where + udc.len, where_ + len, udc.epos
                    )
                    @DEBUG NAME_undo Cprintf(
                        "Delete at %ld grown forward %ld bytes\n", udc.where, udc.len
                    )
                end
                return nothing
            end

            if where_ + len == udc.where               # backward delete
                cell_size = len + udc.len
                udc.iswide && (cell_size *= sizeof(charW))

                if resize_undo_cell(ub, udc, UndoDeleteSize(cell_size))
                    resize!(udc.text, udc.len + len)
                    copyto!(udc.text, len + 1, udc.text, 1, udc.len)
                    copy_undo_del(tb, where_, len, udc, 0)
                    update_lsp_pos_text_buffer(tb, udc.where, where_, udc.lpos)
                    udc.len += len
                    udc.where -= len
                    udc.u16_len += u16_range_length(tb, where_, len)
                    @DEBUG NAME_undo Cprintf(
                        "Delete at %ld grown backward %ld bytes\n", udc.where, udc.len
                    )
                end
                return nothing
            end
        end

        cell_size = need_wide ? len * sizeof(charW) : len
        udc = new_undo_cell(ub, UndoDeleteSize(cell_size))
        udc === nothing && return nothing
        udc.type = UNDO_DELETE
        udc.where = where_
        udc.len = len
        udc.iswide = need_wide
        udc.text = need_wide ? zeros(charW, len) : zeros(charA, len)
        udc.u16_len = u16_range_length(tb, where_, len)
        copy_undo_del(tb, where_, len, udc, 0)
        init_lsp_pos(tb, udc)
        udc.epos = lsp_pos(udc.lpos.line, udc.lpos.pos)
        update_lsp_pos_text_buffer(tb, where_, where_ + len, udc.epos)

        @DEBUG NAME_undo Cprintf("New delete at %ld, %ld bytes\n", udc.where, udc.len)
    end
end

# PORT: undo.c copy_undo_chg
@pce function copy_undo_chg(
    tb::TextBuffer, from::Int, len::Int, uc::UndoChange, offset::Int
)::Nothing
    if uc.iswide
        W = uc.text::Vector{charW}
        for i in 0:(len - 1)
            W[offset + i + 1] = fetch_textbuffer(tb, from + i) % charW
        end
    else
        A = uc.text::Vector{charA}
        for i in 0:(len - 1)
            A[offset + i + 1] = fetch_textbuffer(tb, from + i) % charA
        end
    end
end

# PORT: undo.c register_change_textbuffer
@pce function register_change_textbuffer(tb::TextBuffer, where_::Int, len::Int)::Nothing
    need_wide = false

    for i in where_:(where_ + len - 1)
        c = fetch_textbuffer(tb, i) % UInt32           # wint_t

        c > 0xff && (need_wide = true)
    end

    ub = len != 0 ? getUndoBufferTextBuffer(tb) : nothing
    if ub !== nothing
        uc = ub.head

        if uc !== nothing &&
            uc.type == UNDO_CHANGE &&
            uc.marked == false &&
            tb.buffer.s_iswide == uc.iswide
            if where_ == uc.where + uc.len             # forward change
                cell_size = len + uc.len
                uc.iswide && (cell_size *= sizeof(charW))

                if resize_undo_cell(ub, uc, UndoChangeSize(cell_size))
                    resize!(uc.text, uc.len + len)
                    uc.u16_len += u16_range_length(tb, where_, len)
                    update_lsp_pos_text_buffer(tb, where_, where_ + len, uc.epos)
                    copy_undo_chg(tb, where_, len, uc, uc.len)
                    uc.len += len
                    @DEBUG NAME_undo Cprintf(
                        "Change at %ld grown forward to %ld bytes\n", uc.where, uc.len
                    )
                end
                return nothing
            end

            if where_ + len == uc.where                # backward change
                cell_size = len + uc.len
                uc.iswide && (cell_size *= sizeof(charW))

                if resize_undo_cell(ub, uc, UndoChangeSize(cell_size))
                    resize!(uc.text, uc.len + len)
                    copyto!(uc.text, len + 1, uc.text, 1, uc.len)
                    copy_undo_chg(tb, where_, len, uc, 0)
                    update_lsp_pos_text_buffer(tb, uc.where, where_, uc.lpos)
                    uc.len += len
                    uc.where -= len
                    uc.u16_len = u16_range_length(tb, where_, len)
                    @DEBUG NAME_undo Cprintf(
                        "Change at %ld grown backward to %ld bytes\n", uc.where, uc.len
                    )
                end
                return nothing
            end
        end

        cell_size = need_wide ? len * sizeof(charW) : len
        uc = new_undo_cell(ub, UndoChangeSize(cell_size))
        uc === nothing && return nothing
        uc.type = UNDO_CHANGE
        uc.where = where_
        uc.len = len
        uc.iswide = need_wide
        uc.text = need_wide ? zeros(charW, len) : zeros(charA, len)
        uc.u16_len = u16_range_length(tb, where_, len)
        init_lsp_pos(tb, uc)
        uc.epos = lsp_pos(uc.lpos.line, uc.lpos.pos)
        update_lsp_pos_text_buffer(tb, where_, where_ + len, uc.epos)
        copy_undo_chg(tb, where_, len, uc, 0)
        @DEBUG NAME_undo Cprintf("New change at %ld, %ld bytes\n", uc.where, uc.len)
    end
end

# ── TEXT CHANGE ──────────────────────────────────────────────────────────────────────────────────────────

# PORT: undo.c initialiseTextChange
@pce function initialiseTextChange(
    tc::TextChange, sl::PceInt, sp::PceInt, el::PceInt, ep::PceInt, len::PceInt,
    repl::StringObj
)::status
    isDefault(el) && (el = sl)
    isDefault(ep) && (ep = sp)
    isDefault(len) && (len = ZERO)
    isDefault(repl) && (repl = StringObj(NIL))

    @assign tc start_line sl
    @assign tc start_position sp
    @assign tc end_line el
    @assign tc end_position ep
    @assign tc length len
    @assign tc replacement repl

    return SUCCEED
end

# PORT: undo.c getSizeTextChange
@pce function getSizeTextChange(tc::TextChange)::PceInt
    sz = structsize(TextChange)
    if notNil(tc.replacement)
        s = tc.replacement
        sz += structsize(StringObj)
        sz += s.data.s_size * (s.data.s_iswide ? sizeof(charW) : sizeof(charA))
    end

    return toInt(sz)
end

# PORT: undo.c T_initialise as T_initialise_undo
const T_initialise_undo = [
    "start_line=int", "start_position=int", "end_line=[int]", "end_position=[int]",
    "length=[int]", "replacement=[string*]"
]

# PORT: undo.c var_text_change
const var_text_change = vardecl[
    IV(NAME_startLine, "int", IV_GET,
        NAME_range, "0-based line where change starts"),
    IV(NAME_startPosition, "int", IV_GET,
        NAME_range, "0-based line position in UTF-16 units"),
    IV(NAME_endLine, "int", IV_GET,
        NAME_range, "0-based line where change ends"),
    IV(NAME_endPosition, "int", IV_GET,
        NAME_range, "0-based line position in UTF-16 units"),
    IV(NAME_length, "int", IV_GET,
        NAME_range, "Length of region in UTF-16 units"),
    IV(NAME_replacement, "string*", IV_GET,
        NAME_range, "Text used to replace the region")
]

# PORT: undo.c send_text_change
const send_text_change = senddecl[
    SM(NAME_initialise, 6, T_initialise_undo, initialiseTextChange,
    DEFAULT, "Create text_change from range and replacement"),
]

# PORT: undo.c get_text_change
const get_text_change = getdecl[
    GM(NAME_size, 0, "int", nothing, getSizeTextChange,
    NAME_memory, "Size in bytes for this change"),
]

# PORT: undo.c rc_text_change
const rc_text_change = nothing

# PORT: undo.c text_change_termnames
const text_change_termnames = [
    NAME_startLine, NAME_startPosition, NAME_endLine, NAME_endPosition, NAME_replacement
]

# PORT: undo.c text_change_decls
const text_change_decls = ClassDecl(
    var_text_change, send_text_change, get_text_change, rc_text_change, 5,
    text_change_termnames
)

# PORT: undo.c makeClassTextChange
@pce function makeClassTextChange(class::Class)::status
    declareClass(class, text_change_decls)
    return SUCCEED
end
