# UPSTREAM: swipl-devel packages/xpce/src/adt/chain.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class chain: a list of objects, single linked.
#
# (JW)	Class chain is not a truely object oriented class as its internal representation as cell is no class.  assign() is
# used such that reference counts to other objects are kept, most internal assignments are done with '='.

# PORT: chain.c ChangedChain
"`@ChangedChain ch op [ctx]`: tell the inspectors of `ch` about a change; the context is computed only when there are any."
macro ChangedChain(ch, op, ctx...)
    return esc(
        quote
            if onFlag($ch, F_INSPECT) && notNil(GD.ClassChain.changed_messages)
                changedObject($ch, $op, $(ctx...))
            end
        end
    )
end

"C's `&cell->value` as the `field` argument of `assignField`: the address of an `Any` that is no slot."
struct cellvalue <: Ref{PceAny}
    c::Cell
end
Base.getindex(r::cellvalue)::PceAny = r.c.value
Base.setindex!(r::cellvalue, v) = (r.c.value=v; r)

"The statics of this file: `cell` is the cell `IntToCell` found last, `chain` the address of its chain."
mutable struct chain_state
    cell::Cell
    chain::UInt
end
const S_chain = chain_state(NILCell, UInt(0))

"""
    IntToCell(ch, c)

C's `(Cell) IntToPointer(c)`: the cell with this number. It is looked for from the cell found last, so that a walk by
`<-next_cell` costs one step per call as in C.
"""
# DIVERGES: C reads whatever lies at the address; here a number that is no cell of `ch` gives `nothing` and the method fails.
function IntToCell(ch::Chain, c::PceInt)::Union{Nothing, Cell}
    n = valInt(c)
    chain = instance(ch).address
    start = S_chain.chain == chain ? S_chain.cell : NILCell
    for first in (start, ch.head)
        cell = first
        while notNil(cell)
            if PointerToCInt(cell) == n
                S_chain.cell = cell
                S_chain.chain = chain
                return cell
            end
            cell = cell.next
        end
    end
    return nothing
end

# PORT: chain.c newCell
@pce function newCell(ch::Chain, value::PceAny)::Cell
    c = Cell(NILCell, NIL)
    assignField(instance(ch), cellvalue(c), value)

    return c
end

# PORT: chain.c freeCell
@pce function freeCell(ch::Chain, cell::Cell)::Nothing
    assignField(instance(ch), cellvalue(cell), NIL)

    S_chain.cell === cell && (S_chain.cell = NILCell)
end

# PORT: chain.c previousCell
@pce function previousCell(ch::Chain, next::Cell)::Union{Nothing, Cell}
    @for_cell cell ch begin
        if cell.next == next
            return cell
        end
    end
    return nothing
end

# PORT: chain.c initialiseChainv
@pce function initialiseChainv(ch::Chain, argc::Int, argv::AbstractVector{PceAny})::status
    @assign ch size ZERO
    ch.current = ch.head = ch.tail = NILCell
    for i in 1:argc
        appendChain(ch, argv[i])
    end

    return SUCCEED
end

# PORT: chain.c getConvertChain
@pce function getConvertChain(ctx::PceAny, v::PceVector)::Chain
    ch::Chain = answerObject(GD.ClassChain)
    e = v.elements

    for i in 1:valInt(v.size)
        appendChain(ch, (e::Vector{PceAny})[i])
    end

    return ch
end

# Load/store a chain on a file. Format:
#
# <chain>		::= {<cell>} 'X'
#
# <cell>		::= 'e' <object>	(cell holding <object>)
#		  | 'E' <object>	(`current' cell holding <object>)

# PORT: chain.c storeChain
@pce function storeChain(ch::Chain, file::FileObj)::status
    @TRY storeSlotsObject(ch, file)
    @for_cell cell ch begin
        storeCharFile(file, Int(cell == ch.current ? 'E' : 'e'))
        @TRY storeObject(cell.value, file)
    end
    storeCharFile(file, Int('X'))

    return SUCCEED
end

# PORT: chain.c loadChain
@pce function loadChain(ch::Chain, fd::IOSTREAM, def::ClassDef)::status
    if GD.restoreVersion != 2
        @TRY loadSlotsObject(ch, fd, def)
    end

    current = ch.current = ch.head = ch.tail = NILCell
    @assign ch size ZERO

    while true
        c = Int(Sgetc(fd) % Int8)               # C: char c
        if c == Int('e') || c == Int('E')
            obj = loadObject(fd)
            @TRY obj !== nothing
            appendChain(ch, obj)
            if c == Int('E')
                current = ch.tail
            end
        elseif c == Int('X')
            ch.current = current
            return SUCCEED
        else
            errorPce(GD.LoadFile, NAME_illegalCharacter, toInt(c), toInt(Stell(fd)))
        end
    end
end

# PORT: chain.c unlinkChain
@pce function unlinkChain(ch::Chain)::status
    return clearChain(ch)
end

# PORT: chain.c cloneChain
@pce function cloneChain(ch::Chain, clone::Chain)::status
    clonePceSlots(ch, clone)
    clone.current = clone.head = clone.tail = NILCell

    @for_cell cell ch begin
        appendChain(clone, getClone2Object(cell.value))
        if ch.current == cell
            clone.current = clone.tail
        end
    end

    @assign clone size ch.size

    return SUCCEED
end

# PORT: chain.c clearChain
@pce function clearChain(ch::Chain)::status
    @for_cell p ch begin
        freeCell(ch, p)
    end
    ch.head = ch.tail = ch.current = NILCell
    @assign ch size ZERO
    @ChangedChain ch NAME_clear

    return SUCCEED
end

# PORT: chain.c truncateChain
@pce function truncateChain(ch::Chain, to::PceInt)::status
    n = valInt(to)
    i = 0

    if n <= 0
        return clearChain(ch)
    end

    @for_cell p ch begin
        if i == n - 1
            p.next = NILCell
            ch.tail = p
            @assign ch size to
            @ChangedChain ch NAME_truncate to
        elseif i >= n
            if ch.current == p
                ch.current = NILCell
            end

            freeCell(ch, p)
        end

        i += 1
    end

    return SUCCEED
end

# PORT: chain.c getSizeChain
@pce function getSizeChain(ch::Chain)::PceInt
    return ch.size
end

# PORT: chain.c prependChain
@pce function prependChain(ch::Chain, obj::PceAny)::status
    cell = newCell(ch, obj)

    if isNil(ch.head)
        ch.head = ch.tail = cell
    else
        cell.next = ch.head
        ch.head = cell
    end

    @assign ch size inc(ch.size)
    @ChangedChain ch NAME_insert ONE

    return SUCCEED
end

# PORT: chain.c appendChain
@pce function appendChain(ch::Chain, obj::PceAny)::status
    cell = newCell(ch, obj)

    if isNil(ch.head)
        ch.head = ch.tail = cell
    else
        ch.tail.next = cell
        ch.tail = cell
    end

    @assign ch size inc(ch.size)
    @ChangedChain ch NAME_insert getSizeChain(ch)

    return SUCCEED
end

# PORT: chain.c addChain
@pce function addChain(ch::Chain, obj::PceAny)::status
    if !memberChain(ch, obj)
        return prependChain(ch, obj)
    end

    return SUCCEED
end

# PORT: chain.c insertChain
@pce function insertChain(ch::Chain, obj::PceAny)::status
    current = ch.current

    if current == ch.head
        return prependChain(ch, obj)
    end
    if isNil(current)
        return appendChain(ch, obj)
    end

    cell = newCell(ch, obj)
    prev::Cell = previousCell(ch, current)
    prev.next = cell
    cell.next = current
    ch.current = cell

    @assign ch size inc(ch.size)
    @ChangedChain ch NAME_insert getCellIndexChain(ch, cell)

    return SUCCEED
end

# PORT: chain.c insertAfterChain
@pce function insertAfterChain(ch::Chain, obj::PceAny, obj2::PceAny)::status
    i = 1

    if isNil(obj2)
        return prependChain(ch, obj)
    end

    @for_cell cell ch begin
        if cell.value == obj2
            if ch.tail == cell
                return appendChain(ch, obj)
            else
                c2 = newCell(ch, obj)

                c2.next = cell.next
                cell.next = c2
                @assign ch size inc(ch.size)
                @ChangedChain ch NAME_insert toInt(i + 1)

                return SUCCEED
            end
        end

        i += 1
    end

    return FAIL
end

# PORT: chain.c insertBeforeChain
@pce function insertBeforeChain(ch::Chain, obj::PceAny, obj2::PceAny)::status
    i = 1
    prev = NILCell

    @for_cell cell ch begin
        if cell.value == obj2
            if isNil(prev)
                return prependChain(ch, obj)
            else
                c2 = newCell(ch, obj)

                c2.next = prev.next
                prev.next = c2
                @assign ch size inc(ch.size)
                @ChangedChain ch NAME_insert toInt(i)

                return SUCCEED
            end
        end

        prev = cell
        i += 1
    end

    return appendChain(ch, obj)
end

# PORT: chain.c findCellChain
@pce function findCellChain(
    ch::Chain, obj::PceAny, idx::Union{Nothing, Ref{Int}}
)::Union{Nothing, Cell}
    i = 1

    @for_cell cell ch begin
        if cell.value == obj
            if idx !== nothing
                idx[] = i
            end
            return cell
        end
        i += 1
    end

    return nothing
end

# PORT: chain.c swapChain
@pce function swapChain(ch::Chain, obj1::PceAny, obj2::PceAny)::status
    i1, i2 = Ref(0), Ref(0)

    c1 = findCellChain(ch, obj1, i1)
    c1 === nothing && return FAIL
    c2 = findCellChain(ch, obj2, i2)
    c2 === nothing && return FAIL

    c2.value = obj1
    c1.value = obj2

    @ChangedChain ch NAME_cell toInt(i1[])
    @ChangedChain ch NAME_cell toInt(i2[])

    return SUCCEED
end

# PORT: chain.c deleteHeadChain
@pce function deleteHeadChain(ch::Chain)::status
    @EXISTS ch.head

    return deleteCellChain(ch, ch.head)
end

# PORT: chain.c deleteTailChain
@pce function deleteTailChain(ch::Chain)::status
    @EXISTS ch.tail

    return deleteCellChain(ch, ch.tail)
end

# PORT: chain.c deleteChain
@pce function deleteChain(ch::Chain, obj::PceAny)::status
    @EXISTS ch.head

    if notNil(ch.current) && ch.current.value == obj
        ch.current = NILCell
    end

    if ch.head == ch.tail
        head = ch.head

        if head.value != obj
            return FAIL
        end
        ch.head = ch.tail = NILCell
        freeCell(ch, head)
        @assign ch size ZERO
        @ChangedChain ch NAME_clear
        return SUCCEED
    end

    if ch.head.value == obj
        head = ch.head

        ch.head = head.next
        freeCell(ch, head)
        @assign ch size dec(ch.size)
        @ChangedChain ch NAME_delete ONE
        return SUCCEED
    end

    p = ch.head
    cell = p.next
    i = 2
    while notNil(cell)
        if cell.value == obj
            p.next = cell.next
            if cell == ch.tail
                ch.tail = p
            end
            freeCell(ch, cell)
            @assign ch size dec(ch.size)
            @ChangedChain ch NAME_delete toInt(i)
            return SUCCEED
        end
        p = cell
        cell = cell.next
        i += 1
    end

    return FAIL
end

# PORT: chain.c deleteCurrentChain
@pce function deleteCurrentChain(ch::Chain)::status
    if notNil(ch.current)
        return deleteCellChain(ch, ch.current)
    end

    return SUCCEED
end

# PORT: chain.c deleteCellChain
@pce function deleteCellChain(ch::Chain, cell::Cell)::status
    i::PceInt = ONE

    if cell == ch.head && ch.head == ch.tail
        head = ch.head

        ch.head = ch.tail = ch.current = NILCell
        freeCell(ch, head)
        @ChangedChain ch NAME_clear
        @assign ch size ZERO

        return SUCCEED
    end

    if cell == ch.head
        ch.head = cell.next
    else
        if notNil(GD.ClassChain.changed_messages)
            i = getCellIndexChain(ch, cell)
        end
        prev::Cell = previousCell(ch, cell)
        prev.next = cell.next
        if cell == ch.tail
            ch.tail = prev
        end
    end
    if cell == ch.current
        ch.current = NILCell
    end
    freeCell(ch, cell)
    @assign ch size dec(ch.size)
    @ChangedChain ch NAME_delete i

    return SUCCEED
end

# PORT: chain.c deleteAllChain
@pce function deleteAllChain(ch::Chain, obj::PceAny)::status
    while deleteChain(ch, obj)
        # can be more efficient
    end

    return SUCCEED
end

# PORT: chain.c memberChain
@pce function memberChain(ch::Chain, obj::PceAny)::status
    @for_cell cell ch begin
        if cell.value == obj
            return SUCCEED
        end
    end
    return FAIL
end

# PORT: chain.c currentChain
@pce function currentChain(ch::Chain, obj::PceAny)::status
    if isNil(obj)
        ch.current = NILCell
        return SUCCEED
    else
        @for_cell cell ch begin
            if cell.value == obj
                ch.current = cell
                return SUCCEED
            end
        end
        return FAIL
    end
end

# PORT: chain.c currentNoChain
@pce function currentNoChain(ch::Chain, index::PceInt)::status
    i = valInt(index)

    if i == 0
        ch.current = NILCell
        return SUCCEED
    end

    @for_cell cell ch begin
        i -= 1
        if i < 1
            ch.current = cell
            return SUCCEED
        end
    end
    return FAIL
end

# PORT: chain.c getCurrentNoChain
@pce function getCurrentNoChain(ch::Chain)::PceInt
    if isNil(ch.current)
        return nothing
    end

    n = 1
    cell = ch.head
    while cell != ch.current
        n += 1
        cell = cell.next
    end

    return toInt(n)
end

# PORT: chain.c getCurrentChain
@pce function getCurrentChain(ch::Chain)::PceAny
    isNil(ch.current) && return nothing
    return ch.current.value
end

# PORT: chain.c getNextChain
@pce function getNextChain(ch::Chain, val::PceAny)::PceAny
    if isDefault(val)                           # old code
        isNil(ch.current) && return nothing
        result = ch.current.value
        ch.current = ch.current.next

        return result
    else
        @for_cell cell ch begin
            if cell.value == val
                if notNil(cell.next)
                    return cell.next.value
                end
                break
            end
        end

        return nothing
    end
end

# PORT: chain.c getPreviousChain
@pce function getPreviousChain(ch::Chain, val::PceAny)::PceAny
    prev::Union{Nothing, Cell} = nothing

    @for_cell cell ch begin
        if cell.value == val
            if prev !== nothing
                return prev.value
            end
            return nothing
        end

        prev = cell
    end

    return nothing
end

# PORT: chain.c forAllChain
@pce function forAllChain(ch::Chain, code::Code, safe::BoolObj)::status
    i = 1
    av = PceAny[nothing, nothing]

    if safe == OFF
        @for_cell cell ch begin
            av[1] = cell.value
            av[2] = toInt(i)
            i += 1
            if !forwardCodev(code, 2, av)
                return FAIL
            end
        end
    else
        @for_chain ch obj begin
            av[1] = obj
            av[2] = toInt(i)
            i += 1
            if !forwardCodev(code, 2, av)
                return FAIL
            end
        end
    end

    return SUCCEED
end

# PORT: chain.c forSomeChain
@pce function forSomeChain(ch::Chain, code::Code, safe::BoolObj)::status
    av = PceAny[nothing, nothing]
    i = 1

    if safe == OFF
        @for_cell cell ch begin
            av[1] = cell.value
            av[2] = toInt(i)
            i += 1

            forwardCodev(code, 2, av)
        end
    else
        @for_chain ch obj begin
            av[1] = obj
            av[2] = toInt(i)
            i += 1

            forwardCodev(code, 2, av)
        end
    end

    return SUCCEED
end

# PORT: chain.c getFindChain
@pce function getFindChain(ch::Chain, code::Code)::PceAny
    av = PceAny[nothing, nothing]
    i = 1

    @for_cell cell ch begin
        av[1] = cell.value
        av[2] = toInt(i)
        i += 1

        if forwardCodev(code, 2, av)
            return cell.value
        end
    end

    return nothing
end

# PORT: chain.c getFindAllChain
@pce function getFindAllChain(ch::Chain, code::Code)::Chain
    result::Chain = answerObject(GD.ClassChain)
    av = PceAny[nothing, nothing]
    i = 1

    @for_cell cell ch begin
        av[1] = cell.value
        av[2] = toInt(i)
        i += 1

        if forwardCodev(code, 2, av)
            appendChain(result, cell.value)
        end
    end

    return result
end

# PORT: chain.c getMapChain
@pce function getMapChain(ch::Chain, f::PceFunction)::Chain
    result::Chain = answerObject(GD.ClassChain)
    av = PceAny[nothing, nothing]
    i = 1

    @for_cell cell ch begin
        av[1] = cell.value
        av[2] = toInt(i)
        i += 1
        rval = getForwardFunctionv(f, 2, av)
        if rval !== nothing
            appendChain(result, rval)
        end
    end

    return result
end

# PORT: chain.c findChain
@pce function findChain(ch::Chain, code::Code)::status
    av = PceAny[nothing, nothing]
    i = 1

    @for_cell cell ch begin
        av[1] = cell.value
        av[2] = toInt(i)
        i += 1

        if forwardCodev(code, 2, av)
            ch.current = cell
            return SUCCEED
        end
    end
    return FAIL
end

# PORT: chain.c mergeChain
@pce function mergeChain(ch::Chain, ch2::Chain)::status
    tail = ch.tail

    @for_cell cell ch2 begin
        appendChain(ch, cell.value)
        if cell == tail                         # @ch ->merge @ch
            break
        end
    end

    return SUCCEED
end

# PORT: chain.c unionChain
@pce function unionChain(ch::Chain, ch2::Chain)::status
    @for_cell cell ch2 begin
        if !memberChain(ch, cell.value)
            appendChain(ch, cell.value)
        end
    end
    return SUCCEED
end

# PORT: chain.c intersectionChain
@pce function intersectionChain(ch::Chain, ch2::Chain)::status
    @for_cell cell ch begin
        if !memberChain(ch2, cell.value)
            deleteCellChain(ch, cell)
        end
    end
    return SUCCEED
end

# PORT: chain.c subtractChain
@pce function subtractChain(ch::Chain, ch2::Chain)::status
    @for_cell cell ch begin
        if memberChain(ch2, cell.value)
            deleteCellChain(ch, cell)
        end
    end
    return SUCCEED
end

# PORT: chain.c replaceChain
@pce function replaceChain(ch::Chain, obj1::PceAny, obj2::PceAny)::status
    @for_cell cell ch begin
        if cell.value == obj1
            cellValueChain(ch, PointerToInt(cell), obj2)
        end
    end

    return SUCCEED
end

# PORT: chain.c intersectsChain
@pce function intersectsChain(ch::Chain, ch2::Chain)::status
    @for_cell cell ch begin
        if memberChain(ch2, cell.value)
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: chain.c equalChain
@pce function equalChain(ch::Chain, ch2::Chain)::status
    if !instanceOfObject(ch2, GD.ClassChain)
        return FAIL
    end

    c1 = ch.head
    c2 = ch2.head
    while notNil(c1) && notNil(c2)
        if c1.value != c2.value
            return FAIL
        end
        c1 = c1.next
        c2 = c2.next
    end

    if c1 == c2                                 # should both be NIL
        return SUCCEED
    end

    return FAIL
end

# PORT: chain.c emptyChain
@pce function emptyChain(ch::Chain)::status
    if isNil(ch) || isNil(ch.head)
        return SUCCEED
    end

    return FAIL
end

# PORT: chain.c getCopyChain
@pce function getCopyChain(ch::Chain)::Chain
    if notNil(ch)
        r::Chain = answerObject(classOfObject(ch))          # Same class

        @for_cell cell ch begin
            appendChain(r, cell.value)
        end

        return r
    end

    return NIL
end

# PORT: chain.c getMergeChain
@pce function getMergeChain(ch::Chain, ch2::Chain)::Chain
    r::Chain = answerObject(GD.ClassChain)

    @for_cell cell ch begin
        appendChain(r, cell.value)
    end
    @for_cell cell ch2 begin
        appendChain(r, cell.value)
    end

    return r
end

# PORT: chain.c getUnionChain
@pce function getUnionChain(ch::Chain, ch2::Chain)::Chain
    r::Chain = answerObject(classOfObject(ch))

    @for_cell cell ch begin
        if memberChain(r, cell.value) == FAIL
            appendChain(r, cell.value)
        end
    end

    @for_cell cell ch2 begin
        if memberChain(r, cell.value) == FAIL
            appendChain(r, cell.value)
        end
    end

    return r
end

# PORT: chain.c forwardCompareCode
@pce function forwardCompareCode(c::Code, o1::PceAny, o2::PceAny)::Int
    argv = PceAny[o1, o2]

    if isFunction(c)
        r::PceAny = nothing

        @withArgs 2 argv begin
            r = getExecuteFunction(c)
        end

        if equalName(r, NAME_smaller) || (isInteger(r) && valInt(r) < 0)
            return -1
        elseif r == NAME_equal || r == ZERO
            return 0
        else
            return 1
        end
    else
        rc = FAIL

        @withArgs 2 argv begin
            rc = executeCode(c)
        end

        return rc ? -1 : 1
    end
end

# PORT: chain.c qsortCompareObjects
"C is given the addresses of two array elements; here the two objects."
@pce function qsortCompareObjects(o1::PceAny, o2::PceAny)::Int
    rval = forwardCompareCode(GD.qsortCompareCode, o1, o2)

    @DEBUG NAME_sort Cprintf("compare %s %s --> %d\n", pp(o1), pp(o2), rval)

    return GD.qsortReverse != 0 ? -rval : rval
end

# C's qsort (glibc: a merge sort that takes the right element only when `compare(left, right) > 0`) is `sort!` with MergeSort
# and this order: the same result also for a `compare` that calls equal elements smaller or larger.

# PORT: chain.c sortChain
@pce function sortChain(ch::Chain, msg::Code, unique::BoolObj)::status
    if isDefault(msg)
        return sortNamesChain(ch, unique)
    else
        size = valInt(ch.size)
        buf = PceAny[]
        sizehint!(buf, size)
        # make reentrant
        old = isdefined(GD, :qsortCompareCode) ? GD.qsortCompareCode : nothing

        GD.qsortCompareCode = msg

        @for_cell cell ch begin
            v = cell.value
            push!(buf, v)
            if isObject(v)
                addRefObj(v)
            end
        end
        sort!(buf; alg=MergeSort, lt=(a, b) -> qsortCompareObjects(b, a) > 0)
        clearChain(ch)
        for i in 1:size
            if unique != ON || i == 1 || qsortCompareObjects(buf[i - 1], buf[i]) != 0
                appendChain(ch, buf[i])
            end
        end
        for i in 1:size
            if isObject(buf[i])
                delRefObj(buf[i])
                freeableObj(buf[i])
            end
        end

        old === nothing || (GD.qsortCompareCode = old)
        return SUCCEED
    end
end

# PORT: chain.c scell
struct scell
    name::CharArray                             # name of object
    object::PceAny                              # the object
end

# PORT: chain.c compare_names
@pce function compare_names(s1::scell, s2::scell)::Int
    return str_cmp(s1.name.data, s2.name.data)
end

# PORT: chain.c sortNamesChain
@pce function sortNamesChain(ch::Chain, unique::BoolObj)::status
    size = valInt(ch.size)
    buf = scell[]
    sizehint!(buf, size)
    m = markAnswerStack()

    @for_cell cell ch begin
        object = cell.value
        if isObject(object)
            addRefObj(object)
        end
        name::CharArray = if instanceOfObject(object, GD.ClassCharArray)
            object
        else
            getv(object, NAME_printName, 0, PceAny[])
        end
        push!(buf, scell(name, object))
    end
    sort!(buf; alg=MergeSort, lt=(a, b) -> compare_names(b, a) > 0)
    clearChain(ch)
    for i in 1:size
        if unique != ON || i == 1 || compare_names(buf[i - 1], buf[i]) != 0
            appendChain(ch, buf[i].object)
        end
    end
    for i in 1:size
        if isObject(buf[i].object)
            delRefObj(buf[i].object)
            freeableObj(buf[i].object)
        end
    end

    rewindAnswerStack(m, NIL)

    return SUCCEED
end

# PORT: chain.c getCompleteNameChain
@pce function getCompleteNameChain(
    ch::Chain, prefix::CharArray, map::PceFunction, ignore_case::BoolObj
)::Union{Nothing, PceTuple}
    matches::Chain = NIL
    common = LocalString(prefix.data.s_iswide, LINESIZE)

    @for_cell cell ch begin
        obj = cell.value
        prt = PceString()
        # get printable representation
        rval = if isNil(map)
            toStringPCE(obj, prt)
        elseif isDefault(map)
            toStringPCE(getv(obj, NAME_printName, 0, PceAny[]), prt)
        else
            toStringPCE(getForwardFunctionv(map, 1, PceAny[obj]), prt)
        end

        if rval
            if (
                (ignore_case == ON && str_icase_prefix(prt, prefix.data)) ||
                (ignore_case != ON && str_prefix(prt, prefix.data))
            ) && prt.s_size < LINESIZE          # hit
                if isNil(matches)
                    matches = answerObject(GD.ClassChain, obj)
                    str_cpy(common, prt)
                else
                    if ignore_case == ON
                        common.s_size = str_icase_common_length(prt, common)
                    else
                        common.s_size = str_common_length(prt, common)
                    end

                    appendChain(matches, obj)
                end
            end
        else
            errorPce(obj, NAME_noPrintName)
            return nothing
        end
    end

    if notNil(matches)
        str_pad(common)
        return answerObject(GD.ClassTuple, matches, StringToString(common))
    else
        return nothing
    end
end

# PORT: chain.c getIntersectionChain
@pce function getIntersectionChain(ch::Chain, ch2::Chain)::Chain
    r::Chain = answerObject(classOfObject(ch))

    @for_cell cell ch begin
        if memberChain(ch2, cell.value) != FAIL
            appendChain(r, cell.value)
        end
    end

    return r
end

# PORT: chain.c getHeadChain
@pce function getHeadChain(ch::Chain)::PceAny
    isNil(ch.head) && return nothing

    return ch.head.value
end

# PORT: chain.c getDeleteHeadChain
@pce function getDeleteHeadChain(ch::Chain)::PceAny
    isNil(ch.head) && return nothing
    result = ch.head.value
    if isObject(result) && !isProtectedObj(result)
        if isFreedObj(result)
            deleteHeadChain(ch)
            errorPce(ch, NAME_freedObject, result)
            return nothing
        end
        addCodeReference(result)
        deleteHeadChain(ch)
        delCodeReference(result)
        pushAnswerObject(result)
    else
        deleteHeadChain(ch)
    end

    return result
end

# PORT: chain.c getTailChain
@pce function getTailChain(ch::Chain)::PceAny
    isNil(ch.tail) && return nothing

    return ch.tail.value
end

# PORT: chain.c getSubChain
@pce function getSubChain(ch::Chain, start::PceInt, end_::PceInt)::Chain
    r::Chain = answerObject(classOfObject(ch))
    i = 0

    if isDefault(end_)
        end_ = ch.size
    end
    f = valInt(start)
    t = valInt(end_)

    @for_cell cell ch begin
        if i >= f
            if i >= t
                break
            end

            appendChain(r, cell.value)
        end

        i += 1
    end

    return r
end

# PORT: chain.c getSliceChain
"<-slice: a new chain holding the elements from the 1-based start.  The part outside the chain is left out."
@pce function getSliceChain(ch::Chain, start::PceInt, length::PceInt)::Chain
    from = valInt(start)
    to = isDefault(length) ? valInt(ch.size) : from + valInt(length) - 1
    r::Chain = answerObject(classOfObject(ch))
    i = 1

    @for_cell cell ch begin
        if i > to
            break
        end
        if i >= from
            appendChain(r, cell.value)
        end
        i += 1
    end

    return r
end

# PORT: chain.c uniqueChain
@pce function uniqueChain(ch::Chain)::status
    cell = ch.head
    while notNil(cell)
        cell2 = cell.next
        while notNil(cell2)
            next = cell2.next

            if cell2.value == cell.value
                deleteCellChain(ch, cell2)
            end
            cell2 = next
        end
        cell = cell.next
    end
    return SUCCEED
end

# PORT: chain.c moveBeforeChain
@pce function moveBeforeChain(ch::Chain, obj1::PceAny, obj2::PceAny)::status
    if obj1 == obj2
        return FAIL
    end

    @TRY currentChain(ch, obj2)
    cell = ch.current
    addCodeReference(obj1)
    if !deleteChain(ch, obj1)
        delCodeReference(obj1)
        return FAIL
    end
    ch.current = cell
    insertChain(ch, obj1)
    delCodeReference(obj1)

    return SUCCEED
end

# PORT: chain.c moveAfterChain
@pce function moveAfterChain(ch::Chain, obj1::PceAny, obj2::PceAny)::status
    is_obj = isObject(obj1)

    if notDefault(obj2) && notNil(obj2)
        if obj1 == obj2 || !currentChain(ch, obj2)
            return FAIL
        end
        cell = ch.current.next
        if notNil(cell) && cell.value == obj1
            return SUCCEED                      # already true
        end
    else
        if obj1 == getHeadChain(ch)
            return SUCCEED
        end
        cell = ch.head
    end

    if is_obj
        addCodeReference(obj1)
    end

    if deleteChain(ch, obj1)
        ch.current = cell
        insertChain(ch, obj1)

        rval = SUCCEED
    else
        rval = FAIL
    end

    if is_obj
        delCodeReference(obj1)
    end

    return rval
end

# PORT: chain.c beforeChain
@pce function beforeChain(ch::Chain, obj1::PceAny, obj2::PceAny)::status
    i1 = 0
    i2 = 0
    i = 1

    @for_cell cell ch begin
        if cell.value == obj1
            i1 = i
        end
        if cell.value == obj2
            i2 = i
        end

        if i1 != 0 && i2 != 0
            return i1 < i2 ? SUCCEED : FAIL
        end

        i += 1
    end

    return errorPce(NAME_noMember, i1 == 0 ? obj1 : obj2)
end

# PORT: chain.c afterChain
@pce function afterChain(ch::Chain, obj1::PceAny, obj2::PceAny)::status
    i1 = 0
    i2 = 0
    i = 1

    @for_cell cell ch begin
        if cell.value == obj1
            i1 = i
        end
        if cell.value == obj2
            i2 = i
        end

        if i1 != 0 && i2 != 0
            return i1 > i2 ? SUCCEED : FAIL
        end

        i += 1
    end

    return errorPce(NAME_noMember, i1 == 0 ? obj1 : obj2)
end

# PORT: chain.c getNth1Chain
@pce function getNth1Chain(ch::Chain, index::PceInt)::PceAny
    n = valInt(index)

    @for_cell cell ch begin
        n -= 1
        if n == 0
            return cell.value
        end
    end

    return nothing
end

# PORT: chain.c nth1Chain
@pce function nth1Chain(ch::Chain, index::PceInt, value::PceAny)::status
    n = valInt(index)

    @for_cell cell ch begin
        n -= 1
        if n == 0
            return cellValueChain(ch, PointerToInt(cell), value)
        end
    end

    return FAIL
end

# PORT: chain.c getNth0Chain
@pce function getNth0Chain(ch::Chain, index::PceInt)::PceAny
    n = valInt(index)

    @for_cell cell ch begin
        if n == 0
            return cell.value
        end
        n -= 1
    end

    return nothing
end

# PORT: chain.c nth0Chain
@pce function nth0Chain(ch::Chain, index::PceInt, value::PceAny)::status
    n = valInt(index)

    @for_cell cell ch begin
        if n == 0
            return cellValueChain(ch, PointerToInt(cell), value)
        end
        n -= 1
    end

    return FAIL
end

# PORT: chain.c getHeadCellChain
@pce function getHeadCellChain(ch::Chain)::PceInt
    if notNil(ch.head)
        return PointerToInt(ch.head)
    end
    return nothing
end

# PORT: chain.c getNextCellChain
@pce function getNextCellChain(ch::Chain, c::PceInt)::PceInt
    cell = IntToCell(ch, c)
    cell === nothing && return nothing

    if notNil(cell.next)
        return PointerToInt(cell.next)
    end

    return nothing
end

# PORT: chain.c getCellValueChain
@pce function getCellValueChain(ch::Chain, c::PceInt)::PceAny
    cell = IntToCell(ch, c)
    cell === nothing && return nothing

    return cell.value
end

# PORT: chain.c cellValueChain
@pce function cellValueChain(ch::Chain, c::PceInt, obj::PceAny)::status
    cell = IntToCell(ch, c)
    cell === nothing && return FAIL

    if cell.value != obj
        assignField(instance(ch), cellvalue(cell), obj)
        @ChangedChain ch NAME_cell getCellIndexChain(ch, cell)
    end

    return SUCCEED
end

# PORT: chain.c getNth0CellChain
@pce function getNth0CellChain(ch::Chain, index::PceInt)::Union{Nothing, Cell}
    n = valInt(index)

    @for_cell cell ch begin
        if n == 0
            return cell
        end
        n -= 1
    end

    return nothing
end

# PORT: chain.c getCellIndexChain
@pce function getCellIndexChain(ch::Chain, c::Cell)::PceInt
    i = 1

    @for_cell cell ch begin
        if cell == c
            return toInt(i)
        end
        i += 1
    end

    return nothing
end

# PORT: chain.c getIndexChain
@pce function getIndexChain(ch::Chain, obj::PceAny)::PceInt
    n = 0

    @for_cell cell ch begin
        n += 1
        if cell.value == obj
            return toInt(n)
        end
    end

    return nothing
end

# PORT: chain.c getArityChain
@pce function getArityChain(ch::Chain)::PceInt
    return getSizeChain(ch)
end

# PORT: chain.c getArgChain
@pce function getArgChain(ch::Chain, arg::PceInt)::PceAny
    return getNth1Chain(ch, arg)
end

# Trapping changes to chains.
#
# The following elementary changes to a chain are recognised and forwarded:
#      NAME_insert, Index:	Element is inserted at cell <Index>
#      NAME_delete, Index:	Element at index <Index> is deleted
#      NAME_cell,   Index:	Element at index <Index> changed value
#      NAME_clear:		Chain has been cleared

# PORT: chain.c changedChain
"`field` is C's `Any *`: the number of a slot or the address of a cell's value."
@pce function changedChain(ch::Chain, field::Union{Int, Ref{PceAny}})::status
    return SUCCEED
end

#		 *******************************
#		 *	 CLASS DECLARATION     *
#		 *******************************

# PORT: chain.c T_actionAcode_safeADboolD as T_actionAcode_safeADboolD_chain
const T_actionAcode_safeADboolD_chain = String["action=code", "safe=[bool]"]

# PORT: chain.c T_cellValue as T_cellValue_chain
const T_cellValue_chain = String["cell_reference=int", "value=any"]

# PORT: chain.c T_firstAany_secondAany as T_firstAany_secondAany_chain
const T_firstAany_secondAany_chain = String["first=any", "second=any"]

# PORT: chain.c T_indexAint_valueAany as T_indexAint_valueAany_chain
const T_indexAint_valueAany_chain = String["index=int", "value=any"]

# PORT: chain.c T_replace as T_replace_chain
const T_replace_chain = String["old=any", "new=any"]

# PORT: chain.c T_completeName as T_completeName_chain
const T_completeName_chain = String[
    "prefix=char_array", "extract_name=[function]*", "ignore_case=[bool]"
]

# PORT: chain.c T_moveAfter as T_moveAfter_chain
const T_moveAfter_chain = String["value=any", "after=[any]"]

# PORT: chain.c T_insertAfter as T_insertAfter_chain
const T_insertAfter_chain = String["value=any", "after=any*"]

# PORT: chain.c T_insertBefore as T_insertBefore_chain
const T_insertBefore_chain = String["value=any", "before=any"]

# PORT: chain.c T_moveBefore as T_moveBefore_chain
const T_moveBefore_chain = String["value=any", "before=any"]

# PORT: chain.c T_swap as T_swap_chain
const T_swap_chain = String["value_1=any", "value_2=any"]

# PORT: chain.c T_sort as T_sort_chain
const T_sort_chain = String["compare=[code|function]", "unique=[bool]"]

# PORT: chain.c T_slice as T_slice_chain
const T_slice_chain = String["start=int", "length=[0..]"]

# PORT: chain.c T_gsub as T_gsub_chain
const T_gsub_chain = String["start=int", "end=[int]"]

# PORT: chain.c var_chain
const var_chain = vardecl[
    IV(NAME_size, "int", IV_GET,
        NAME_cardinality, "Number of elements"),
    IV(NAME_head, "alien:Cell", IV_NONE,
        NAME_internal, "Pointer to first cell"),
    IV(NAME_tail, "alien:Cell", IV_NONE,
        NAME_internal, "Pointer to last cell"),
    IV(NAME_current, "alien:Cell", IV_NONE,
        NAME_internal, "Pointer to current cell")
]

# PORT: chain.c send_chain
const send_chain = senddecl[
    SM(NAME_initialise, 1, "member=any ...", initialiseChainv,
        DEFAULT, "Create a chain with initial elements"),
    SM(NAME_unlink, 0, nothing, unlinkChain,
        DEFAULT, "Clear the chain"),
    SM(NAME_empty, 0, nothing, emptyChain,
        NAME_cardinality, "Test if chain has no elements"),
    SM(NAME_cellValue, 2, T_cellValue_chain, cellValueChain,
        NAME_cell, "Change value of cell"),
    SM(NAME_equal, 1, "chain", equalChain,
        NAME_compare, "Test if both chains have the same objects"),
    SM(NAME_current, 1, "value=any*", currentChain,
        NAME_current, "Make cell with `value' the current cell"),
    SM(NAME_currentNo, 1, "index=int", currentNoChain,
        NAME_current, "Set current cell to nth-1 (0: no current)"),
    SM(NAME_deleteCurrent, 0, nothing, deleteCurrentChain,
        NAME_current, "Delete current cell"),
    SM(NAME_find, 1, "test=code", findChain,
        NAME_current, "Set current to first cell accepted by code"),
    SM(NAME_insert, 1, "value=any", insertChain,
        NAME_current, "Insert argument before current"),
    SM(NAME_nth0, 2, T_indexAint_valueAany_chain, nth0Chain,
        NAME_index, "Change content of nth (0-based) cell"),
    SM(NAME_nth1, 2, T_indexAint_valueAany_chain, nth1Chain,
        NAME_index, "Change content of nth (1-based) cell"),
    SM(NAME_forAll, 2, T_actionAcode_safeADboolD_chain, forAllChain,
        NAME_iterate, "Run code on all elements, demand acceptance ([safe])"),
    SM(NAME_forSome, 2, T_actionAcode_safeADboolD_chain, forSomeChain,
        NAME_iterate, "Run code on all elements ([safe])"),
    SM(NAME_Append, 1, "value=any|function", appendChain,
        NAME_list, "Append argument to chain (not expanding obtainers)"),
    SM(NAME_append, 1, "value=any", appendChain,
        NAME_list, "Append argument to chain"),
    SM(NAME_clear, 0, nothing, clearChain,
        NAME_list, "Remove all elements from chain"),
    SM(NAME_truncate, 1, "keep=0..", truncateChain,
        NAME_list, "Keep the first N elements"),
    SM(NAME_delete, 1, "value=any", deleteChain,
        NAME_list, "Delete first occurrence of argument"),
    SM(NAME_deleteAll, 1, "value=any", deleteAllChain,
        NAME_list, "Delete all occurrences of argument"),
    SM(NAME_deleteHead, 0, nothing, deleteHeadChain,
        NAME_list, "Delete first element"),
    SM(NAME_deleteTail, 0, nothing, deleteTailChain,
        NAME_list, "Delete last element"),
    SM(NAME_insertAfter, 2, T_insertAfter_chain, insertAfterChain,
        NAME_list, "Insert first after second object (@nil: prepend)"),
    SM(NAME_insertBefore, 2, T_insertBefore_chain, insertBeforeChain,
        NAME_list, "Insert first before second object"),
    SM(NAME_merge, 1, "chain", mergeChain,
        NAME_list, "Append all elements from argument"),
    SM(NAME_prepend, 1, "value=any", prependChain,
        NAME_list, "Add argument as first element"),
    SM(NAME_replace, 2, T_replace_chain, replaceChain,
        NAME_list, "Replace all occurrences"),
    SM(NAME_after, 2, T_firstAany_secondAany_chain, afterChain,
        NAME_order, "Test if first argument is after second"),
    SM(NAME_before, 2, T_firstAany_secondAany_chain, beforeChain,
        NAME_order, "Test if first argument is before second"),
    SM(NAME_moveAfter, 2, T_moveAfter_chain, moveAfterChain,
        NAME_order, "Move 1st object just after second"),
    SM(NAME_moveBefore, 2, T_moveBefore_chain, moveBeforeChain,
        NAME_order, "Move 1st object just before second"),
    SM(NAME_sort, 2, T_sort_chain, sortChain,
        NAME_order, "Sort according to code (or name)"),
    SM(NAME_swap, 2, T_swap_chain, swapChain,
        NAME_order, "Swap position of arguments"),
    SM(NAME_add, 1, "value=any", addChain,
        NAME_set, "Prepend object if not already ->member"),
    SM(NAME_intersection, 1, "chain", intersectionChain,
        NAME_set, "Delete elements not in argument"),
    SM(NAME_intersects, 1, "chain", intersectsChain,
        NAME_set, "Test if both chains have a common member"),
    SM(NAME_member, 1, "value=any", memberChain,
        NAME_set, "Test if argument is an element"),
    SM(NAME_subtract, 1, "chain", subtractChain,
        NAME_set, "Delete all elements in argument"),
    SM(NAME_union, 1, "chain", unionChain,
        NAME_set, "Append only new elements from argument"),
    SM(NAME_unique, 0, nothing, uniqueChain,
        NAME_set, "Remove all duplicates from chain")
]

# PORT: chain.c get_chain
const get_chain = getdecl[
    GM(NAME_cellValue, 1, "any", "cell_reference=int", getCellValueChain,
        NAME_cell, "Value for cell-reference"),
    GM(NAME_headCell, 0, "int", nothing, getHeadCellChain,
        NAME_cell, "Reference (int) to first cell"),
    GM(NAME_nextCell, 1, "cell_reference=int", "cell_reference=int", getNextCellChain,
        NAME_cell, "Reference to next cell at reference"),
    GM(NAME_completeName, 3, "tuple", T_completeName_chain, getCompleteNameChain,
        NAME_completion, "New tuple with matches and common prefix"),
    GM(NAME_copy, 0, "chain", nothing, getCopyChain,
        NAME_copy, "New chain with same elements"),
    GM(NAME_convert, 1, "chain", "vector", getConvertChain,
        DEFAULT, "Convert array to linked list"),
    GM(NAME_current, 0, "any", nothing, getCurrentChain,
        NAME_current, "Value for the current cell"),
    GM(NAME_currentNo, 0, "int", nothing, getCurrentNoChain,
        NAME_current, "Index number of current cell (1-based)"),
    GM(NAME_index, 1, "index=int", "value=any", getIndexChain,
        NAME_index, "Index (1-based) at which argument is"),
    GM(NAME_next, 1, "any", "[any]", getNextChain,
        NAME_index, "Element after given value"),
    GM(NAME_nth0, 1, "value=any", "index=int", getNth0Chain,
        NAME_index, "Element at 0-based index"),
    GM(NAME_nth1, 1, "value=any", "index=int", getNth1Chain,
        NAME_index, "Element at 1-based index"),
    GM(NAME_previous, 1, "any", "[any]", getPreviousChain,
        NAME_index, "Element before given value"),
    GM(NAME_find, 1, "any", "test=code", getFindChain,
        NAME_iterate, "First element accepted by code"),
    GM(NAME_findAll, 1, "chain", "test=code", getFindAllChain,
        NAME_iterate, "New chain with elements accepted by code"),
    GM(NAME_map, 1, "chain", "function", getMapChain,
        NAME_iterate, "New chain with result of applying function"),
    GM(NAME_deleteHead, 0, "any", nothing, getDeleteHeadChain,
        NAME_list, "First element and delete it"),
    GM(NAME_head, 0, "any", nothing, getHeadChain,
        NAME_list, "First element"),
    GM(NAME_merge, 1, "chain", "chain", getMergeChain,
        NAME_list, "New chain holding concatenation"),
    GM(NAME_tail, 0, "value=any", nothing, getTailChain,
        NAME_list, "Last element"),
    GM(NAME_intersection, 1, "chain", "chain", getIntersectionChain,
        NAME_set, "New chain holding common elements"),
    GM(NAME_union, 1, "chain", "chain", getUnionChain,
        NAME_set, "New chain with union of elements"),
    GM(NAME_Arg, 1, "any", "index=int", getArgChain,
        NAME_term, "Nth-1 argument for object description"),
    GM(NAME_Arity, 0, "int", nothing, getArityChain,
        NAME_term, "Number of arguments for object description"),
    GM(NAME_sub, 2, "chain", T_gsub_chain, getSubChain,
        NAME_list, "Get sub-chain from 0-based start and end"),
    GM(NAME_slice, 2, "chain", T_slice_chain, getSliceChain,
        NAME_list, "New chain with length elements from 1-based start")
]

# PORT: chain.c rc_chain
const rc_chain = nothing

# PORT: chain.c chain_decls
const chain_decls = @ClassDecl var_chain send_chain get_chain rc_chain ARGC_UNKNOWN nothing

# PORT: chain.c makeClassChain
@pce function makeClassChain(class::Class)::status
    declareClass(class, chain_decls)

    setLoadStoreFunctionClass(class, SendFunc(loadChain), SendFunc(storeChain))
    setCloneFunctionClass(class, SendFunc(cloneChain))
    setChangedFunctionClass(class, SendFunc(changedChain))

    return SUCCEED
end
