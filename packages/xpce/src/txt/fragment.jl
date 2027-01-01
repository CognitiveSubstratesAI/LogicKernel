# UPSTREAM: swipl-devel packages/xpce/src/txt/fragment.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# C's O_STATISTICS is 0: `mis` and dumpMisFragment() are not compiled. setFragment() stands in `#if 0`.

# PORT: fragment.c normalize_tb
@inline normalize_tb(tb::TextBuffer, index::Int)::Int =
    if index < 0
        0
    elseif index > tb.size
        tb.size
    else
        index
    end

# PORT: fragment.c initialiseFragment
@pce function initialiseFragment(
    f::Fragment, tb::TextBuffer, s::PceInt, l::PceInt, style::Name
)::status
    @assign f textbuffer tb
    @assign f style style
    f.start = valInt(s)
    f.length = valInt(l)
    f.attributes = 0

    normaliseFragment(f)
    link_fragment(f)

    ChangedFragmentListTextBuffer(f.textbuffer)
    ChangedRegionTextBuffer(f.textbuffer, toInt(f.start), toInt(f.start + f.length))

    return SUCCEED
end

# PORT: fragment.c unlinkFragment
@pce function unlinkFragment(f::Fragment)::status
    if notNil(f.textbuffer)
        unlink_fragment(f)
        ChangedFragmentListTextBuffer(f.textbuffer)
        ChangedRegionTextBuffer(f.textbuffer, toInt(f.start), toInt(f.start + f.length))
        @assign f textbuffer NIL
    end

    return SUCCEED
end

# PORT: fragment.c storeFragment
@pce function storeFragment(f::Fragment, file::FileObj)::status
    if !storeSlotsObject(f, file) || !storeWordFile(file, f.start) ||
        !storeWordFile(file, f.length)
        return FAIL
    end

    return SUCCEED
end

# PORT: fragment.c loadFragment
@pce function loadFragment(f::Fragment, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(f, fd, def)
    if GD.restoreVersion >= 10
        f.start = loadWord(fd)
        f.length = loadWord(fd)
    end

    return SUCCEED
end

# PORT: fragment.c convertOldSlotFragment
@pce function convertOldSlotFragment(f::Fragment, name::Name, value::PceAny)::status
    if GD.restoreVersion < 10
        if name == NAME_start
            f.start = valInt(value)
            return SUCCEED
        elseif name == NAME_length
            f.length = valInt(value)
            return SUCCEED
        end
    end

    return FAIL
end

# ── LINK/UNLINK/PLACE ────────────────────────────────────────────────────────────────────────────────────

# PORT: fragment.c unlink_fragment
"Unlink the fragment from the double linked chain in of fragments of the textbuffer."
@pce function unlink_fragment(f::Fragment)::status
    next = f.next

    if notNil(f.next)
        @assign f.next prev f.prev
        @assign f next NIL
    else
        @assign f.textbuffer last_fragment f.prev
    end

    if notNil(f.prev)
        @assign f.prev next next
        @assign f prev NIL
    else
        @assign f.textbuffer first_fragment next
    end

    return SUCCEED
end

# PORT: fragment.c link_fragment
"""
Link a fragment in the double-linked fragment list. Fragments are ordered to their start-index to speedup repaint management. If the
start index is equal, the largest fragment is first to ensure optimal `nesting'.
"""
@pce function link_fragment(f::Fragment)::status
    tb = f.textbuffer

    b = tb.first_fragment
    if notNil(b)
        if f.start > tb.last_fragment.start
            b = tb.last_fragment                       # at the end

            @assign b next f
            @assign f prev b
            @assign tb last_fragment f

            return SUCCEED
        end
        if f.start < b.start
            @assign f next b                           # at the start
            @assign b prev f
            @assign tb first_fragment f

            return SUCCEED
        end

        if tb.last_fragment.start - f.start < f.start - b.start
            b = tb.last_fragment
            while notNil(b)
                if b.start > f.start || (b.start == f.start && b.length < f.length)
                    b = b.prev                         # f must be before b
                    continue
                end

                @assign f next b.next
                @assign f prev b
                if notNil(b.next)
                    @assign b next f
                    @assign f.next prev f
                else
                    @assign tb last_fragment f
                    @assign b next f
                end

                return SUCCEED
            end

            b = tb.first_fragment
            @assign f next b                           # at the start
            @assign b prev f
            @assign tb first_fragment f
        else
            while notNil(b.next)
                if b.next.start < f.start ||
                    (b.next.start == f.start && b.next.length > f.length)
                    b = b.next
                    continue
                end

                @assign f next b.next                  # somewere in the middle
                @assign f prev b
                @assign b next f
                @assign f.next prev f

                return SUCCEED
            end

            @assign b next f                           # at the end (should not happen)
            @assign f prev b
            @assign tb last_fragment f
        end

        return SUCCEED
    end

    @assign tb first_fragment f                        # the only one
    @assign tb last_fragment f

    return SUCCEED
end

# PORT: fragment.c relink_fragment
@pce function relink_fragment(f::Fragment)::status
    if (notNil(f.prev) && f.prev.start > f.start) ||
        (notNil(f.next) && f.next.start < f.start)
        addCodeReference(f)                            # should not drop out!
        unlink_fragment(f)
        link_fragment(f)
        ChangedFragmentListTextBuffer(f.textbuffer)
        delCodeReference(f)
    end

    return SUCCEED
end

# ── NORMALISATION ────────────────────────────────────────────────────────────────────────────────────────

# PORT: fragment.c normaliseFragment
@pce function normaliseFragment(f::Fragment)::status
    tb = f.textbuffer

    f.start = normalize_tb(tb, f.start)
    f.length = normalize_tb(tb, f.start + f.length) - f.start

    return SUCCEED
end

# ── ATTRIBUTES ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: fragment.c includeFragment
@pce function includeFragment(f::Fragment, what::Name, val::BoolObj)::status
    mask = if what == NAME_start
        FRAG_INCLUDES_START
    elseif what == NAME_end
        FRAG_INCLUDES_END
    else
        FRAG_INCLUDES_START | FRAG_INCLUDES_END
    end

    if val == OFF
        f.attributes &= ~Int(mask)
    else
        f.attributes |= Int(mask)
    end

    return SUCCEED
end

# PORT: fragment.c doesIncludeFragment
@pce function doesIncludeFragment(f::Fragment, what::Name)::status
    if what == NAME_start
        rval = f.attributes & FRAG_INCLUDES_START
    else
        rval = f.attributes & FRAG_INCLUDES_END
    end

    return rval != 0 ? SUCCEED : FAIL
end

# ── METHODS ──────────────────────────────────────────────────────────────────────────────────────────────

# (C has a setFragment() under `#if 0`)

# PORT: fragment.c startFragment
@pce function startFragment(f::Fragment, start::PceInt, moveend::BoolObj)::status
    if valInt(start) != f.start
        oldstart = f.start

        f.start = valInt(start)
        if moveend == OFF
            f.length -= f.start - oldstart
            chend = f.start
        else
            chend = f.start + f.length
        end

        normaliseFragment(f)
        relink_fragment(f)
        ChangedRegionTextBuffer(f.textbuffer, toInt(oldstart), toInt(chend))
    end

    return SUCCEED
end

# PORT: fragment.c lengthFragment
@pce function lengthFragment(f::Fragment, length::PceInt)::status
    if valInt(length) != f.length
        oldl = f.length

        f.length = valInt(length)
        normaliseFragment(f)
        ChangedRegionTextBuffer(
            f.textbuffer, toInt(f.start + oldl), toInt(f.start + f.length)
        )
    end

    return SUCCEED
end

# PORT: fragment.c endFragment
@pce function endFragment(f::Fragment, end_::PceInt)::status
    len = toInt(valInt(end_) - f.start)

    return lengthFragment(f, len)
end

# PORT: fragment.c getStartFragment
@pce function getStartFragment(f::Fragment)::PceInt
    return toInt(f.start)
end

# PORT: fragment.c getLengthFragment
@pce function getLengthFragment(f::Fragment)::PceInt
    return toInt(f.length)
end

# PORT: fragment.c getEndFragment
@pce function getEndFragment(f::Fragment)::PceInt
    return toInt(f.start + f.length)
end

# PORT: fragment.c getNextFragment
@pce function getNextFragment(f::Fragment, cond::Code)::Union{Nothing, Fragment}
    n = f.next

    if notDefault(cond)
        while notNil(n) && !forwardCodev(cond, 1, PceAny[n])
            n = n.next
        end
    end

    notNil(n) && return n

    return nothing
end

# PORT: fragment.c getPreviousFragment
@pce function getPreviousFragment(f::Fragment, cond::Code)::Union{Nothing, Fragment}
    n = f.prev

    if notDefault(cond)
        while notNil(n) && !forwardCodev(cond, 1, PceAny[n])
            n = n.prev
        end
    end

    notNil(n) && return n

    return nothing
end

# PORT: fragment.c styleFragment
@pce function styleFragment(f::Fragment, s::Name)::status
    if s != f.style
        @assign f style s
        ChangedRegionTextBuffer(f.textbuffer, toInt(f.start), toInt(f.start + f.length))
    end

    return SUCCEED
end

# PORT: fragment.c OVERLAPS
@inline OVERLAPS(f::Fragment, i::Int)::Bool = i >= f.start && i < f.start + f.length

# PORT: fragment.c overlapFragment
@pce function overlapFragment(f::Fragment, obj::PceAny)::status
    if isInteger(obj)
        OVERLAPS(f, valInt(obj)) && return SUCCEED
    elseif instanceOfObject(obj, GD.ClassFragment)
        f2 = Fragment(obj)

        if maxPCE(f.start, f2.start) < minPCE(f.start + f.length, f2.start + f2.length)
            return SUCCEED
        end
    else                                               # if ( instanceOfObject(obj, ClassPoint) )
        p = Point(obj)
        x = valInt(p.x)
        y = valInt(p.y)

        if maxPCE(f.start, x) < minPCE(f.start + f.length, y)
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: fragment.c getStringFragment
@pce function getStringFragment(f::Fragment)::Union{Nothing, StringObj}
    len = f.length
    i = f.start
    tb = f.textbuffer
    s = PceString()

    str_sub_text_buffer(tb, s, i, len)

    return StringToString(s)
end

# PORT: fragment.c getSubFragment
@pce function getSubFragment(
    f::Fragment, start::PceInt, end_::PceInt
)::Union{Nothing, StringObj}
    x = valInt(start)
    tb = f.textbuffer
    s = PceString()

    y = isDefault(end_) ? f.length : valInt(end_)
    if x < 0 || y > f.length || x > y
        return nothing
    end
    i = f.start + x
    len = y - x

    str_sub_text_buffer(tb, s, i, len)

    return StringToString(s)
end

# PORT: fragment.c stringFragment
@pce function stringFragment(f::Fragment, ca::CharArray)::status
    tb = f.textbuffer
    start = f.start
    len = f.length
    calen = ca.data.s_size

    insertTextBuffer(tb, toInt(start), ca, ONE)
    startFragment(f, toInt(start), OFF)                # TBD
    lengthFragment(f, toInt(calen))
    deleteTextBuffer(tb, toInt(start + calen), toInt(len))

    return SUCCEED
end

# PORT: fragment.c insertFragment
@pce function insertFragment(f::Fragment, idx::PceInt, txt::CharArray)::status
    where_ = isDefault(idx) ? f.length : valInt(idx)
    l = f.length
    start = f.start

    if where_ < 0
        where_ = 0
    elseif where_ > l
        where_ = l
    end

    insertTextBuffer(f.textbuffer, toInt(start + where_), txt, ONE)
    f.start = start                                    # moves otherwise!
    f.length = l + valInt(getSizeCharArray(txt))

    return SUCCEED
end

# PORT: fragment.c deleteFragment
@pce function deleteFragment(f::Fragment, from::PceInt, len::PceInt)::status
    s = valInt(from)
    size = f.length
    e = (isDefault(len) ? size : valInt(len)) + s - 1

    s < 0 && (s = 0)
    s >= size && return SUCCEED
    e < s && return SUCCEED
    e >= size && (e = size - 1)

    d = e - s + 1

    deleteTextBuffer(f.textbuffer, toInt(s + f.start), toInt(d))
    f.length = size - d

    return SUCCEED
end

# ── VISUAL ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: fragment.c getContainedInFragment
@pce function getContainedInFragment(f::Fragment)::PceAny
    tb = f.textbuffer

    if tb !== nothing && notNil(tb) && notNil(tb.editors) && !emptyChain(tb.editors)
        return getHeadChain(tb.editors)
    end

    return nothing
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────────────────────────

# Type declarations

# PORT: fragment.c T_insert as T_insert_fragment
const T_insert_fragment = ["[int]", "char_array"]
# PORT: fragment.c T_delete as T_delete_fragment
const T_delete_fragment = ["from=int", "length=[int]"]
# PORT: fragment.c T_start as T_start_fragment
const T_start_fragment = ["int", "move_end=[bool]"]
# PORT: fragment.c T_convertOldSlot as T_convertOldSlot_fragment
const T_convertOldSlot_fragment = ["name", "any"]
# PORT: fragment.c T_sub as T_sub_fragment
const T_sub_fragment = ["start=int", "end=[int]"]
# PORT: fragment.c T_initialise as T_initialise_fragment
const T_initialise_fragment = [
    "text=text_buffer", "start=int", "length=int", "style=[name]"
]
# PORT: fragment.c T_include as T_include_fragment
const T_include_fragment = ["what=[{start,end,both}]", "include=[bool]"]

# Instance Variables

# PORT: fragment.c var_fragment
const var_fragment = vardecl[
    IV(NAME_textBuffer, "text_buffer", IV_GET,
        NAME_whole, "Text_buffer I'm a range of"),
    IV(NAME_next, "fragment*", IV_NONE,
        NAME_list, "Next in double-linked chain"),
    IV(NAME_previous, "fragment*", IV_NONE,
        NAME_list, "Previous in double-linked chain"),
    SV(NAME_style, "[name]", IV_GET | IV_STORE, styleFragment,
        NAME_appearance, "Visual feedback: name of style in editor"),
    IV(NAME_start, "alien:long", IV_NONE,
        NAME_dimension, "Start index (0-based)"),
    IV(NAME_length, "alien:long", IV_NONE,
        NAME_dimension, "Length in characters"),
    IV(NAME_attributes, "alien:long", IV_NONE,
        NAME_internal, "Various packed attributes")
]

# Send Methods

# PORT: fragment.c send_fragment
const send_fragment = senddecl[
    SM(NAME_initialise, 4, T_initialise_fragment, initialiseFragment,
        DEFAULT, "Create from text_buffer, start, length, style"),
    SM(NAME_unlink, 0, nothing, unlinkFragment,
        DEFAULT, "Unlink from the text_buffer"),
    SM(NAME_overlap, 1, "int|fragment|point", overlapFragment,
        NAME_compare, "Test if overlap with argument"),
    SM(NAME_convertOldSlot, 2, T_convertOldSlot_fragment, convertOldSlotFragment,
        NAME_compatibility, "Convert start and length slots"),
    SM(NAME_delete, 2, T_delete_fragment, deleteFragment,
        NAME_contents, "Delete range of characters"),
    SM(NAME_insert, 2, T_insert_fragment, insertFragment,
        NAME_contents, "Insert text at location [append]"),
    SM(NAME_string, 1, "char_array", stringFragment,
        NAME_contents, "Replace text by argument"),
    SM(NAME_end, 1, "int", endFragment,
        NAME_dimension, "End (changes <-length)"),
    SM(NAME_length, 1, "int", lengthFragment,
        NAME_dimension, "Length in characters"),
    SM(NAME_start, 2, T_start_fragment, startFragment,
        NAME_dimension, "Start index (0-based)"),
    SM(NAME_doesInclude, 1, "what={start,end}", doesIncludeFragment,
        NAME_update, "Test whether start or end is included"),
    SM(NAME_include, 2, T_include_fragment, includeFragment,
        NAME_update, "Define whether start and end are included"),
    SM(NAME_emptied, 0, nothing, succeedObject,
        NAME_virtual, "Called if text is killed/deleted")
]

# Get Methods

# PORT: fragment.c get_fragment
const get_fragment = getdecl[
    GM(NAME_containedIn, 0, "editor", nothing, getContainedInFragment,
        DEFAULT, "editor object I'm contained in"),
    GM(NAME_string, 0, "string", nothing, getStringFragment,
        NAME_contents, "New string with contents"),
    GM(NAME_sub, 2, "string", T_sub_fragment, getSubFragment,
        NAME_contents, "New string with contents in range"),
    GM(NAME_end, 0, "int", nothing, getEndFragment,
        NAME_dimension, "End (<-start + <-length) of fragment"),
    GM(NAME_length, 0, "int", nothing, getLengthFragment,
        NAME_dimension, "Length in characters"),
    GM(NAME_start, 0, "int", nothing, getStartFragment,
        NAME_dimension, "Start index (0-based)"),
    GM(NAME_next, 1, "fragment", "condition=[code]", getNextFragment,
        NAME_list, "Next in list for which condition is true"),
    GM(NAME_previous, 1, "fragment", "condition=[code]", getPreviousFragment,
        NAME_list, "Previous in list for which condition is true")
]

# Resources

# PORT: fragment.c rc_fragment
const rc_fragment = nothing

# Class Declaration

# PORT: fragment.c fragment_termnames
const fragment_termnames = [NAME_textBuffer, NAME_start, NAME_length, NAME_style]

# PORT: fragment.c fragment_decls
const fragment_decls = ClassDecl(
    var_fragment, send_fragment, get_fragment, rc_fragment, 4, fragment_termnames
)

# PORT: fragment.c makeClassFragment
@pce function makeClassFragment(class::Class)::status
    declareClass(class, fragment_decls)
    setLoadStoreFunctionClass(class, SendFunc(loadFragment), SendFunc(storeFragment))

    return SUCCEED
end
