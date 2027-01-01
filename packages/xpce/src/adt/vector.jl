# UPSTREAM: swipl-devel packages/xpce/src/adt/vector.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class vector: an array of objects with a movable first index.

"C's `&v->elements[n]` as the `field` argument of `assignField`: the address of an `Any` that is no slot (`n` from 0)."
struct elementaddr <: Ref{PceAny}
    elements::Vector{PceAny}
    n::Int
end
Base.getindex(r::elementaddr)::PceAny = r.elements[r.n + 1]
Base.setindex!(r::elementaddr, v) = (r.elements[r.n + 1]=v; r)

"C's `v->elements` where it is read as an array: NULL is an array without elements."
@inline function elementsOf(v::PceVector)::Vector{PceAny}
    elements = v.elements
    return elements === nothing ? PceAny[] : elements
end

"C's `alloc(n * sizeof(Any))`: `n` elements, all @nil."
allocElements(n::Int)::Vector{PceAny} = fill!(Vector{PceAny}(undef, n), NIL)

# PORT: vector.c assignVector
@inline function assignVector(v::PceVector, n::Int, o::PceAny)::Nothing
    assignField(instance(v), elementaddr(elementsOf(v), n), o)
    return nothing
end
# PORT: vector.c indexVector
@inline indexVector(v::PceVector, e::PceInt)::Int = valInt(e) - valInt(v.offset) - 1
# PORT: vector.c validIndex
"C's macro fails for its caller: `validIndex(v, i) || return FAIL` (or `nothing`)."
@inline validIndex(v::PceVector, i::Int)::Bool = !(i < 0 || i >= valInt(v.size))

# PORT: vector.c initialiseVectorv
@pce function initialiseVectorv(
    v::PceVector, argc::Int, argv::AbstractVector{PceAny}
)::status
    v.offset = ZERO
    v.size = toInt(argc)
    v.allocated = v.size
    if argc > 0
        v.elements = allocElements(argc)

        for n in 0:(argc - 1)
            assignVector(v, n, argv[n + 1])
        end
    else
        v.elements = nothing
    end

    return SUCCEED
end

# PORT: vector.c cloneVector
@pce function cloneVector(v::PceVector, clone::PceVector)::status
    size = valInt(v.size)

    clonePceSlots(v, clone)
    clone.allocated = v.size
    clone.elements = allocElements(size)

    for n in 0:(size - 1)
        assignVector(clone, n, getClone2Object(elementsOf(v)[n + 1]))
    end

    return SUCCEED
end

# PORT: vector.c createVectorv
@pce function createVectorv(argc::Int, argv::AbstractVector{PceAny})::PceVector
    v::PceVector = alloc(structsize(PceVector))

    initHeaderObj(v, GD.ClassVector)
    v.offset = NIL
    v.size = NIL
    v.elements = nothing

    initialiseVectorv(v, argc, argv)
    createdObject(v, NAME_new)

    return v
end

# Load/store a vector on a file. Format:
#
# <vector>		::= {<element>}

# PORT: vector.c storeVector
@pce function storeVector(v::PceVector, file::FileObj)::status
    @TRY storeSlotsObject(v, file)
    n = 0
    while n < valInt(v.size)
        @TRY storeObject(elementsOf(v)[n + 1], file)
        n += 1
    end

    return SUCCEED
end

# PORT: vector.c loadVector
@pce function loadVector(v::PceVector, fd::IOSTREAM, def::ClassDef)::status
    loadSlotsObject(v, fd, def)
    size = valInt(v.size)
    v.allocated = v.size
    v.elements = allocElements(size)
    for n in 0:(size - 1)
        obj = loadObject(fd)
        @TRY obj !== nothing
        assignVector(v, n, obj)
    end

    return SUCCEED
end

# PORT: vector.c unlinkVector
@pce function unlinkVector(v::PceVector)::status
    if v.elements !== nothing
        return clearVector(v)
    end

    return SUCCEED
end

# PORT: vector.c equalVector
@pce function equalVector(v1::PceVector, v2::PceVector)::status
    if classOfObject(v1) == classOfObject(v2) && v1.size == v2.size &&
        v1.offset == v2.offset
        e1 = elementsOf(v1)
        e2 = elementsOf(v2)

        for i in 1:valInt(v1.size)
            if e1[i] != e2[i]
                return FAIL
            end
        end

        return SUCCEED
    end

    return FAIL
end

# PORT: vector.c getLowIndexVector
@pce function getLowIndexVector(v::PceVector)::PceInt
    return add(v.offset, ONE)
end

# PORT: vector.c getHighIndexVector
@pce function getHighIndexVector(v::PceVector)::PceInt
    return add(v.size, v.offset)
end

# PORT: vector.c highIndexVector
@pce function highIndexVector(v::PceVector, high::PceInt)::status
    h = valInt(high)
    oh = valInt(v.offset) + valInt(v.size)

    if oh > h                                   # too long
        size = h - valInt(v.offset)
        if size > 0
            fillVector(v, NIL, inc(high), DEFAULT)          # dereference
            v.elements = elementsOf(v)[1:size]
            @assign v size toInt(size)
            @assign v allocated v.size

            return SUCCEED
        else
            return clearVector(v)
        end
    elseif oh < h                               # too, short
        return fillVector(v, NIL, toInt(oh + 1), inc(high))
    end

    return SUCCEED
end

# PORT: vector.c lowIndexVector
@pce function lowIndexVector(v::PceVector, low::PceInt)::status
    l = valInt(low)
    ol = valInt(v.offset) + 1

    if l > ol                                   # too long
        size = valInt(v.size) + valInt(v.offset) - l
        if size > 0
            fillVector(v, NIL, toInt(l), toInt(ol - 1))     # dereference
            v.elements = elementsOf(v)[(l - ol + 1):(l - ol + size)]
            @assign v size toInt(size)
            @assign v allocated v.size

            return SUCCEED
        else
            return clearVector(v)
        end
    elseif l < ol                               # too, short
        return fillVector(v, NIL, toInt(l), toInt(ol - 1))
    end

    return SUCCEED
end

# PORT: vector.c rangeVector
@pce function rangeVector(v::PceVector, low::PceInt, high::PceInt)::status
    if notDefault(low)
        lowIndexVector(v, low)
    end
    if notDefault(high)
        highIndexVector(v, high)
    end

    return SUCCEED
end

# PORT: vector.c clearVector
@pce function clearVector(v::PceVector)::status
    if v.elements !== nothing
        fillVector(v, NIL, DEFAULT, DEFAULT)

        v.elements = nothing
    end
    @assign v allocated ZERO
    @assign v size ZERO
    @assign v offset ZERO

    return SUCCEED
end

# PORT: vector.c getTailVector
@pce function getTailVector(v::PceVector)::PceAny
    if v.size != ZERO
        return elementsOf(v)[valInt(v.size)]
    end

    return nothing
end

# PORT: vector.c getHeadVector
@pce function getHeadVector(v::PceVector)::PceAny
    if v.size != ZERO
        return elementsOf(v)[1]
    end

    return nothing
end

# PORT: vector.c getCopyVector
@pce function getCopyVector(v::PceVector)::PceVector
    v2::PceVector = answerObjectv(classOfObject(v), valInt(v.size), elementsOf(v))

    @assign v2 offset v.offset

    return v2
end

# PORT: vector.c getSliceVector
"""
<-slice: a new vector holding the elements from start.  The part outside the range of the vector is left out.  The result is
indexed from 1.
"""
@pce function getSliceVector(v::PceVector, start::PceInt, length::PceInt)::PceVector
    low = valInt(v.offset) + 1
    high = valInt(v.offset) + valInt(v.size)
    from = valInt(start)
    to = isDefault(length) ? high : from + valInt(length) - 1

    if from < low
        from = low
    end
    if to > high
        to = high
    end

    n = to >= from ? to - from + 1 : 0

    return answerObjectv(
        classOfObject(v), n,
        n > 0 ? elementsOf(v)[(from - low + 1):(from - low + n)] : PceAny[]
    )
end

# PORT: vector.c fillVector
@pce function fillVector(v::PceVector, obj::PceAny, from::PceInt, to::PceInt)::status
    f = isDefault(from) ? valInt(getLowIndexVector(v)) : valInt(from)
    t = isDefault(to) ? valInt(getHighIndexVector(v)) : valInt(to)

    if t < f
        return FAIL
    end

    if v.size == ZERO
        size = t - f + 1

        @assign v offset toInt(f - 1)
        @assign v size toInt(size)
        @assign v allocated v.size
        v.elements = allocElements(size)
        for n in 0:(size - 1)
            if notNil(obj)
                assignVector(v, n, obj)
            end
        end
    else
        elementVector(v, toInt(f), obj)
        elementVector(v, toInt(t), obj)
        while (f += 1) < t
            elementVector(v, toInt(f), obj)
        end
    end

    return SUCCEED
end

# PORT: vector.c shiftVector
# DIVERGES: the positions are checked: more places than the vector has elements is a BoundsError.
@pce function shiftVector(v::PceVector, places::PceInt)::status
    n = valInt(v.size)
    s = valInt(places)
    elements = elementsOf(v)

    if s > 0
        for i in (n - s):(n - 1)
            assignVector(v, i, NIL)
        end
        i = n - 1
        while i >= s
            elements[i + 1] = elements[i - s + 1]
            i -= 1
        end
        while i >= 0
            elements[i + 1] = NIL
            i -= 1
        end
    else
        for i in 0:(-s - 1)
            assignVector(v, i, NIL)
        end
        i = 0
        while i < n + s
            elements[i + 1] = elements[i - s + 1]
            i += 1
        end
        while i < n
            elements[i + 1] = NIL
            i += 1
        end
    end

    return SUCCEED
end

# PORT: vector.c getElementVector
@pce function getElementVector(v::PceVector, e::PceInt)::PceAny
    n = indexVector(v, e)

    validIndex(v, n) || return nothing

    return elementsOf(v)[n + 1]
end

# PORT: vector.c elementVector
@pce function elementVector(v::PceVector, e::PceInt, obj::PceAny)::status
    n = indexVector(v, e)

    if n < 0
        nsize = valInt(v.size) - n
        newElements = allocElements(nsize)

        if v.elements !== nothing
            copyto!(newElements, -n + 1, elementsOf(v), 1, valInt(v.size))
        end
        v.elements = newElements
        assignVector(v, 0, obj)

        @assign v size toInt(nsize)
        @assign v allocated toInt(nsize)
        @assign v offset toInt(valInt(e) - 1)

        return SUCCEED
    end

    if n >= valInt(v.size)
        if n >= valInt(v.allocated)
            nalloc = maxPCE(valInt(v.allocated) * 2, n + 1)
            newElements = allocElements(nalloc)

            if v.elements !== nothing
                copyto!(newElements, 1, elementsOf(v), 1, valInt(v.size))
            end
            v.elements = newElements
            @assign v allocated toInt(nalloc)
        end
        for m in valInt(v.size):n
            elementsOf(v)[m + 1] = NIL
        end
        assignVector(v, n, obj)

        @assign v size toInt(n + 1)

        return SUCCEED
    end

    assignVector(v, n, obj)

    return SUCCEED
end

# PORT: vector.c appendVector
@pce function appendVector(v::PceVector, argc::Int, obj::AbstractVector{PceAny})::status
    if argc != 0
        start = valInt(v.size) + valInt(v.offset) + 1

        fillVector(v, NIL, toInt(start), toInt(start + argc - 1))
        for i in 1:argc
            elementVector(v, toInt(start), obj[i])
            start += 1
        end
    end

    return SUCCEED
end

# PORT: vector.c insertVector
@pce function insertVector(v::PceVector, where_::PceInt, obj::PceAny)::status
    size = valInt(v.size)
    offset = valInt(v.offset)

    if valInt(where_) <= offset + 1
        @assign v offset toInt(offset + 1)

        return elementVector(v, where_, obj)
    end
    if valInt(where_) > size + offset
        return elementVector(v, where_, obj)
    end

    elementVector(v, toInt(size + offset + 1), NIL)
    i = indexVector(v, where_)
    elements = elementsOf(v)
    p = valInt(v.size) - 1                      # index of the last element
    while p > i
        elements[p + 1] = elements[p]
        p -= 1
    end
    elements[i + 1] = NIL
    assignVector(v, i, obj)

    return SUCCEED
end

# PORT: vector.c sortVector
@pce function sortVector(v::PceVector, code::Code, from::PceInt, to::PceInt)::status
    f = valInt(v.offset) + 1
    t = f + valInt(v.size) - 1

    if notDefault(from) && valInt(from) > f
        f = valInt(from)
    end
    if notDefault(to) && valInt(to) > t
        t = valInt(to)
    end
    if t <= f
        return SUCCEED
    end

    n = t - f + 1
    f -= valInt(v.offset) + 1

    # make reentrant
    old = isdefined(GD, :qsortCompareCode) ? GD.qsortCompareCode : nothing
    GD.qsortCompareCode = code

    # C's qsort: see sortChain
    sort!(
        view(elementsOf(v), (f + 1):(f + n));
        alg=MergeSort,
        lt=(a, b) -> qsortCompareObjects(b, a) > 0
    )

    old === nothing || (GD.qsortCompareCode = old)

    return SUCCEED
end

# PORT: vector.c swapVector
@pce function swapVector(v::PceVector, e1::PceInt, e2::PceInt)::status
    n1 = indexVector(v, e1)
    n2 = indexVector(v, e2)

    validIndex(v, n1) || return FAIL
    validIndex(v, n2) || return FAIL

    elements = elementsOf(v)
    tmp = elements[n1 + 1]                      # do not use assign() here: tmp
    elements[n1 + 1] = elements[n2 + 1]         # might drop out in that case (JW)
    elements[n2 + 1] = tmp

    return SUCCEED
end

# PORT: vector.c BOUNDS as BOUNDS_vector
"C's macro assigns to its first argument: `v = BOUNDS_vector(v, l, m)`."
@inline BOUNDS_vector(v::Int, l::Int, m::Int)::Int =
    if v < l
        l
    elseif v > m
        m
    else
        v
    end

# PORT: vector.c get_range
@pce function get_range(
    v::PceVector, from::PceInt, to::PceInt, f::Ref{Int}, t::Ref{Int}
)::status
    low = valInt(getLowIndexVector(v))
    high = valInt(getHighIndexVector(v))

    if low > high
        return FAIL                             # empty vector
    end

    if isDefault(to)
        if isDefault(from)
            f[] = low
            t[] = high
        else                                    # from, @default
            i = valInt(from)

            if i > high
                return FAIL
            end
            if i < low
                i = low
            end
            f[] = i
            t[] = high
        end
    else
        if isDefault(from)                      # @default, to
            i = valInt(to)

            if low > i
                return FAIL
            end
            if i > high
                i = high
            end
            t[] = i
            f[] = low
        else                                    # from, to
            f[] = BOUNDS_vector(valInt(from), low, high)
            t[] = BOUNDS_vector(valInt(to), low, high)
        end
    end

    return SUCCEED
end

# PORT: vector.c forVector
@pce function forVector(
    v::PceVector, code::Code, from::PceInt, to::PceInt, some::Bool
)::status
    rf, rt = Ref(0), Ref(0)

    if get_range(v, from, to, rf, rt)
        f, t = rf[], rt[]
        step = t >= f ? 1 : -1
        offset = valInt(v.offset)

        while f != t + step
            av = PceAny[elementsOf(v)[f - offset], toInt(f)]
            if !(forwardCodev(code, 2, av) || some)
                return FAIL
            end
            f += step
        end
    end

    return SUCCEED
end

# PORT: vector.c forAllVector
@pce function forAllVector(v::PceVector, code::Code, from::PceInt, to::PceInt)::status
    return forVector(v, code, from, to, false)
end

# PORT: vector.c forSomeVector
@pce function forSomeVector(v::PceVector, code::Code, from::PceInt, to::PceInt)::status
    return forVector(v, code, from, to, true)
end

# PORT: vector.c getFindVector
@pce function getFindVector(v::PceVector, code::Code, from::PceInt, to::PceInt)::PceAny
    rf, rt = Ref(0), Ref(0)

    if get_range(v, from, to, rf, rt)
        f, t = rf[], rt[]
        step = t >= f ? 1 : -1
        offset = valInt(v.offset)

        while f != t + step
            av = PceAny[elementsOf(v)[f - offset], toInt(f)]
            if forwardCodev(code, 2, av)
                return av[1]
            end
            f += step
        end
    end

    return nothing
end

# PORT: vector.c getFindAllVector
@pce function getFindAllVector(v::PceVector, code::Code, from::PceInt, to::PceInt)::Chain
    result::Chain = answerObject(GD.ClassChain)
    rf, rt = Ref(0), Ref(0)

    if get_range(v, from, to, rf, rt)
        f, t = rf[], rt[]
        step = t >= f ? 1 : -1
        offset = valInt(v.offset)

        while f != t + step
            av = PceAny[elementsOf(v)[f - offset], toInt(f)]
            if forwardCodev(code, 2, av)
                appendChain(result, av[1])
            end
            f += step
        end
    end

    return result
end

# PORT: vector.c getIndexVector
@pce function getIndexVector(v::PceVector, obj::PceAny)::PceInt
    size = valInt(v.size)

    for n in 0:(size - 1)
        if elementsOf(v)[n + 1] == obj
            return toInt(n + valInt(v.offset) + 1)
        end
    end

    return nothing
end

# PORT: vector.c getRindexVector
@pce function getRindexVector(v::PceVector, obj::PceAny)::PceInt
    size = valInt(v.size)

    for n in (size - 1):-1:0
        if elementsOf(v)[n + 1] == obj
            return toInt(n + valInt(v.offset) + 1)
        end
    end

    return nothing
end

#		 *******************************
#		 *      TERM REPRESENTATION    *
#		 *******************************

# PORT: vector.c getArgVector
@pce function getArgVector(v::PceVector, arg::PceInt)::PceAny
    n = valInt(arg) - 1

    validIndex(v, n) || return nothing

    return elementsOf(v)[n + 1]
end

# PORT: vector.c getArityVector
@pce function getArityVector(v::PceVector)::PceInt
    return v.size
end

# PORT: vector.c changedVector
"`field` is C's `Any *`: the number of a slot or the address of an element."
@pce function changedVector(v::PceVector, field::Union{Int, Ref{PceAny}})::status
    if onFlag(v, F_INSPECT)
        class = classOfObject(v)

        if notNil(class.changed_messages)
            index = field isa elementaddr && field.elements === v.elements ? field.n : -1

            if index >= 0 && index < valInt(v.size)
                return changedObject(v, toName(toInt(index)))
            end

            return changedFieldObject(v, field)
        end
    end

    return SUCCEED
end

#		 *******************************
#		 *	 CLASS DECLARATION     *
#		 *******************************

# PORT: vector.c T_element as T_element_vector
const T_element_vector = String["index=int", "value=any"]

# PORT: vector.c T_swap as T_swap_vector
const T_swap_vector = String["index_1=int", "index_2=int"]

# PORT: vector.c T_fill as T_fill_vector
const T_fill_vector = String["value=any", "from=[int]", "to=[int]"]

# PORT: vector.c T_slice as T_slice_vector
const T_slice_vector = String["start=int", "length=[0..]"]

# PORT: vector.c T_range as T_range_vector
const T_range_vector = String["from=[int]", "to=[int]"]

# PORT: vector.c T_sort as T_sort_vector
const T_sort_vector = String["compare=code", "from=[int]", "to=[int]"]

# PORT: vector.c T_enum as T_enum_vector
const T_enum_vector = String["code=code", "from=[int]", "to=[int]"]

# PORT: vector.c var_vector
const var_vector = vardecl[
    IV(NAME_offset, "int", IV_GET,
        NAME_range, "Offset relative to 1-based"),
    IV(NAME_size, "0..", IV_GET,
        NAME_range, "Number of elements"),
    IV(NAME_allocated, "0..", IV_GET,
        NAME_internal, "Allocated size of array"),
    IV(NAME_elements, "alien:Any *", IV_NONE,
        NAME_storage, "The elements themselves")
]

# PORT: vector.c send_vector
const send_vector = senddecl[
    SM(NAME_initialise, 1, "element=any ...", initialiseVectorv,
        DEFAULT, "Create vector with elements at 1, ..."),
    SM(NAME_unlink, 0, nothing, unlinkVector,
        DEFAULT, "Deallocates -elements"),
    SM(NAME_equal, 1, "vector", equalVector,
        NAME_compare, "Test if both vectors contain the same objects"),
    SM(NAME_element, 2, T_element_vector, elementVector,
        NAME_element, "Set specified element"),
    SM(NAME_insert, 2, T_element_vector, insertVector,
        NAME_element, "Insert at location, shifting higher elements"),
    SM(NAME_fill, 3, T_fill_vector, fillVector,
        NAME_element, "Fill index range with one value"),
    SM(NAME_forAll, 3, T_enum_vector, forAllVector,
        NAME_iterate, "Run code on all elements; demand acceptance"),
    SM(NAME_forSome, 3, T_enum_vector, forSomeVector,
        NAME_iterate, "Run code on all elements"),
    SM(NAME_append, 1, "value=any ...", appendVector,
        NAME_list, "Append element at <-high_index+1"),
    SM(NAME_sort, 3, T_sort_vector, sortVector,
        NAME_order, "Sort according to code exit status"),
    SM(NAME_swap, 2, T_swap_vector, swapVector,
        NAME_order, "Swap two elements"),
    SM(NAME_shift, 1, "places=int", shiftVector,
        NAME_range, "Shift contents by n places"),
    SM(NAME_clear, 0, nothing, clearVector,
        NAME_range, "Delete all elements"),
    SM(NAME_range, 2, T_range_vector, rangeVector,
        NAME_range, "Determine range")
]

# PORT: vector.c get_vector
const get_vector = getdecl[
    GM(NAME_Arg, 1, "any", "int", getArgVector,
        DEFAULT, "Get argument for term"),
    GM(NAME_Arity, 0, "int", nothing, getArityVector,
        DEFAULT, "Get arity for term"),
    GM(NAME_copy, 0, "vector", nothing, getCopyVector,
        NAME_copy, "Create a copy of a vector"),
    GM(NAME_slice, 2, "vector", T_slice_vector, getSliceVector,
        NAME_copy, "New vector with length elements from index start"),
    GM(NAME_element, 1, "any", "index=int", getElementVector,
        NAME_element, "Get element at index"),
    GM(NAME_head, 0, "any", nothing, getHeadVector,
        NAME_element, "First element (as class chain)"),
    GM(NAME_tail, 0, "any", nothing, getTailVector,
        NAME_element, "Last element (as class chain)"),
    GM(NAME_highIndex, 0, "int", nothing, getHighIndexVector,
        NAME_range, "Get highest valid index"),
    GM(NAME_lowIndex, 0, "int", nothing, getLowIndexVector,
        NAME_range, "Get lowest valid index"),
    GM(NAME_find, 3, "unchecked", T_enum_vector, getFindVector,
        NAME_search, "First element accepted by code"),
    GM(NAME_findAll, 3, "unchecked", T_enum_vector, getFindAllVector,
        NAME_search, "Chain of elements accepted by code"),
    GM(NAME_index, 1, "int", "any", getIndexVector,
        NAME_search, "Get first index holding argument"),
    GM(NAME_rindex, 1, "int", "any", getRindexVector,
        NAME_search, "Get last index holding argument")
]

# PORT: vector.c rc_vector
const rc_vector = nothing

# PORT: vector.c vector_decls
const vector_decls = @ClassDecl var_vector send_vector get_vector rc_vector ARGC_UNKNOWN nothing

# PORT: vector.c makeClassVector
@pce function makeClassVector(class::Class)::status
    declareClass(class, vector_decls)

    setLoadStoreFunctionClass(class, SendFunc(loadVector), SendFunc(storeVector))
    setCloneFunctionClass(class, SendFunc(cloneVector))
    setChangedFunctionClass(class, SendFunc(changedVector))

    return SUCCEED
end
