# UPSTREAM: swipl-devel packages/xpce/src/ker/gc.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# The AnswerStack holds objects that have been created, but that nobody has claimed yet. It is a per-thread stack of cells.
# Each cell links down (next) and up (above), and a pointer hash table maps the object to its cell, so deleteAnswerObject()
# unlinks a cell without scanning the stack.
#
# Cell indices increase towards the top. They come from a counter rather than from the top cell, so a cell pushed after a
# mark has a higher index than the mark, also if the cell that was on top when the mark was taken has been deleted since.
#
# A slot of the table is C's number, from 0; -1 is C's `(size_t)-1`.

# PORT: gc.c answer_hash
@inline function answer_hash(obj::PceAny, size::Int)::Int
    k = instance(obj).address >> 3

    k ⊻= k >> 15
    k *= UInt(0x2c1b3c6d)
    k ⊻= k >> 12

    return Int(k & UInt(size - 1))
end

# PORT: gc.c answer_table_resize
function answer_table_resize(t::answer_table, size::Int)::Nothing
    old = t.cells
    osize = t.size

    t.cells = Vector{Union{Nothing, to_cell}}(nothing, size)
    t.size = size

    for i in 0:(osize - 1)
        c = old[i + 1]

        if c !== nothing
            j = answer_hash(c.value, size)

            while t.cells[j + 1] !== nothing
                j = (j + 1) & (size - 1)
            end
            t.cells[j + 1] = c
        end
    end
    return nothing
end

# PORT: gc.c answer_table_add
function answer_table_add(t::answer_table, c::to_cell)::Nothing
    if (t.count + 1) * 2 > t.size
        answer_table_resize(t, t.size != 0 ? t.size * 2 : 64)
    end

    i = answer_hash(c.value, t.size)
    while t.cells[i + 1] !== nothing
        i = (i + 1) & (t.size - 1)
    end
    t.cells[i + 1] = c
    t.count += 1
    return nothing
end

# PORT: gc.c answer_table_slot
function answer_table_slot(t::answer_table, obj::PceAny)::Int
    if t.size != 0
        i = answer_hash(obj, t.size)

        while (c = t.cells[i + 1]) !== nothing
            if c.value === obj
                return i
            end
            i = (i + 1) & (t.size - 1)
        end
    end

    return -1
end

# PORT: gc.c answer_table_delete_slot
"Delete slot `i`, moving later cells of the probe sequence back so that lookups need no tombstones."
function answer_table_delete_slot(t::answer_table, i::Int)::Nothing
    mask = t.size - 1
    j = i

    while true
        j = (j + 1) & mask
        c = t.cells[j + 1]
        if c === nothing
            break
        end
        h = answer_hash(c.value, t.size)
        if i <= j ? (i < h && h <= j) : (i < h || h <= j)
            continue               # c cannot move to i
        end
        t.cells[i + 1] = c
        i = j
    end

    t.cells[i + 1] = nothing
    t.count -= 1
    return nothing
end

# PORT: gc.c answer_table_remove
function answer_table_remove(t::answer_table, obj::PceAny)::Union{Nothing, to_cell}
    i = answer_table_slot(t, obj)

    if i != -1
        c = t.cells[i + 1]

        answer_table_delete_slot(t, i)
        return c
    end

    return nothing
end

# PORT: gc.c unlink_answer_cell
function unlink_answer_cell(td::thread_data, c::to_cell)::Nothing
    above = c.above
    next = c.next::to_cell         # the base cell is never unlinked
    if above !== nothing
        above.next = next
    else
        td.answer_stack = next
    end
    next.above = above
    return nothing
end

# PORT: gc.c pushAnswerObject
@pce function pushAnswerObject(obj::PceAny)::Nothing
    if isVirginObj(obj)
        td = TheThreadData()

        setAnswerObj(obj)
        td.answer_high += 1
        c = to_cell(nothing, td.answer_stack, obj, td.answer_high)
        td.answer_stack.above = c
        td.answer_stack = c
        answer_table_add(td.answer_table, c)
    end
end

# PORT: gc.c deleteAnswerObject
@pce function deleteAnswerObject(obj::PceAny)::Nothing
    if isAnswerObj(obj)
        td = TheThreadData()

        c = answer_table_remove(td.answer_table, obj)
        if c !== nothing
            unlink_answer_cell(td, c)
        end
        clearAnswerObj(obj)
    end
end

# PORT: gc.c _rewindAnswerStack
"""
Drop all cells above the mark and free their objects if nobody claimed them. `obj` is preserved: it stays an answer object,
on top of the stack.

Cells are popped one at a time from the top, so this is reentrant: if freeing an object deletes other cells or pushes new
ones, the loop simply sees the stack as it is now. Objects pushed above the mark while we free are reclaimed as well.

NOTE: `F_ANSWER` must be cleared for every cell we drop, not only when we also free the object. An object that acquired a
reference while it was on the stack survives the rewind, but its cell is gone: leaving the flag set makes `isVirginObj`
false forever, so `freeableObj` can never reclaim it once the last reference disappears.
"""
@pce function _rewindAnswerStack(mark::AnswerMark, obj::PceAny)::Nothing
    td = TheThreadData()
    index = mark
    preserve = false

    if td.answer_stack.index <= index
        return nothing
    end

    if isObject(obj) && isAnswerObj(obj)
        i = answer_table_slot(td.answer_table, obj)

        if i != -1
            c = td.answer_table.cells[i + 1]::to_cell
            if c.index > index
                answer_table_delete_slot(td.answer_table, i)
                unlink_answer_cell(td, c)
                clearAnswerObj(obj)
                addCodeReference(obj)              # freeing the others may not free it
                preserve = true
            end
        end
    end

    while td.answer_stack.index > index
        c = td.answer_stack
        o = c.value

        answer_table_remove(td.answer_table, o)
        unlink_answer_cell(td, c)
        clearAnswerObj(o)          # the cell is dropped

        if noRefsObj(o) && !onFlag(o, F_LOCKED | F_PROTECTED)
            freeObject(o)
        end
    end
    td.answer_high = index

    if preserve
        instance(obj).references -= ONE_CODE_REF
        if isFreedObj(obj)
            checkDeferredUnalloc(obj)
        else
            pushAnswerObject(obj)
        end
    end
end

# PORT: gc.c rewindAnswerStackToBase
"""
Called at the host boundary, where no goal is running. Nothing on the C stack can then hold an object that nobody claimed,
so anything left on the AnswerStack was created outside a mark/rewind pair and would never be reclaimed. Use `debugpce(gc)`
to list these objects.
"""
@pce function rewindAnswerStackToBase()::Nothing
    td = TheThreadData()

    if td.answer_stack !== td.answer_stack_base_cell
        mark = td.answer_stack_base_cell.index

        if DEBUGGING(NAME_gc)
            Cprintf("Reclaiming %zd unclaimed answer objects:\n", td.answer_table.count)
            c = td.answer_stack
            while c !== td.answer_stack_base_cell
                Cprintf("\t%s\n", pp(c.value))
                c = c.next::to_cell
            end
        end

        _rewindAnswerStack(mark, NIL)
    end
end

# PORT: gc.c initAnswerStack
@pce function initAnswerStack()::Nothing
    td = TheThreadData()

    td.answer_stack = td.answer_stack_base_cell
    td.answer_stack.index = 1
    td.answer_stack.value = nothing
    td.answer_stack.next = nothing
    td.answer_stack.above = nothing
    td.answer_high = 1
end

# PORT: gc.c clearAnswerStack
"Drop all cells without touching the objects. The table remains allocated."
function clearAnswerStack(td::thread_data, clear_flags::Bool)::Nothing
    c = td.answer_stack
    while c !== td.answer_stack_base_cell
        n = c.next::to_cell
        if clear_flags
            clearAnswerObj(c.value)
        end
        c = n
    end

    fill!(td.answer_table.cells, nothing)
    td.answer_table.count = 0

    initAnswerStack()
    return nothing
end

# PORT: gc.c resetAnswerStack
@pce function resetAnswerStack()::Nothing
    clearAnswerStack(TheThreadData(), true)
end

# PORT: gc.c destroyAnswerStack
"Called when the thread exits. The objects may be gone already."
@pce function destroyAnswerStack()::Nothing
    td = TheThreadData()

    clearAnswerStack(td, false)
    if td.answer_table.size != 0   # C: the table is allocated
        td.answer_table.cells = Vector{Union{Nothing, to_cell}}(nothing, 0)
        td.answer_table.size = 0
    end
end

# PORT: gc.c countAnswerStack
@pce function countAnswerStack()::PceInt
    return toInt(TheThreadData().answer_table.count)
end
