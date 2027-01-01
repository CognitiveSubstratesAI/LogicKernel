# UPSTREAM: swipl-devel packages/xpce/src/men/intitem.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1997-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# `Class ClassIntItem;` is GD.ClassIntItem (h/state.jl).

# PORT: intitem.c int_item as IntItem
@NewClass struct IntItem
    ABSTRACT_TEXTITEM
end

# PORT: intitem.c initialiseIntItem
@pce function initialiseIntItem(
    ii::IntItem, name::Name, selection::PceInt, msg::Code, low::PceInt, high::PceInt
)::status
    isDefault(name) && (name = NAME_integer)
    v0 = isDefault(selection) ? ZERO : selection

    initialiseTextItem(ii, name, v0, msg)
    styleTextItem(ii, NAME_stepper)

    rangeIntItem(ii, low, high)

    isDefault(selection) && sendPCE(ii, NAME_clear)

    return SUCCEED
end

# PORT: intitem.c width_text
@pce function width_text(f::FontObj, s::String)::Int
    ctmp = CtoScratchCharArray(s)
    w = getWidthFont(f, ctmp)

    doneScratchCharArray(ctmp)

    return valInt(w)
end

# PORT: intitem.c rangeIntItem
@pce function rangeIntItem(ii::IntItem, low::PceInt, high::PceInt)::status
    t::PceAny = nothing
    buf = ""
    b = valInt(getClassVariableValueObject(ii, NAME_border))

    obtainClassVariablesObject(ii)

    if isDefault(low)
        if isDefault(high)
            t = GD.TypeInt
            s1 = string(PCE_MIN_INT)
            s2 = string(PCE_MAX_INT)
        else
            s1 = string(PCE_MIN_INT)
            s2 = string(valInt(high))
            buf = string("..", valInt(high))
        end
    else
        if isDefault(high)
            s1 = string(valInt(low))
            s2 = string(PCE_MAX_INT)
            buf = string(valInt(low), "..")
        else
            s1 = string(valInt(low))
            s2 = string(valInt(high))
            buf = string(valInt(low), "..", valInt(high))
        end
    end

    t === nothing && (t = checkType(CtoName(buf), GD.TypeType, NIL))

    @assign ii type t
    @assign ii hor_stretch ZERO
    valueWidthTextItem(
        ii,
        toInt(
            max(width_text(ii.value_font, s1), width_text(ii.value_font, s2)) +
            2 * b + 5 +
            text_item_combo_width(ii)
        )
    )

    return SUCCEED
end

# PORT: intitem.c getLowIntItem
@pce function getLowIntItem(ii::IntItem)::PceInt
    t = ii.type

    if t.kind == NAME_intRange
        tup = PceTuple(t.context)
        isInteger(tup.first) && return tup.first
    end

    return toInt(PCE_MIN_INT)
end

# PORT: intitem.c getHighIntItem
@pce function getHighIntItem(ii::IntItem)::PceInt
    t = ii.type

    if t.kind == NAME_intRange
        tup = PceTuple(t.context)
        isInteger(tup.second) && return tup.second
    end

    return toInt(PCE_MAX_INT)
end

# ── EVENT HANDLING ────────────────────────────────────────────────────────────────────

# PORT: intitem.c typedIntItem
@pce function typedIntItem(ii::IntItem, id::EventId)::status
    save = getCopyCharArray(ii.value_text.string)
    rval = typedTextItem(ii, id)

    if rval &&
        checkType(ii.value_text.string, GD.TypeInt, NIL) === nothing &&
        getSizeCharArray(ii.value_text.string) != ZERO
        displayedValueTextItem(ii, save)
        return errorPce(ii, NAME_cannotConvertText, ii.value_text.string, ii.type)
    end

    doneObject(save)
    return rval
end

# PORT: intitem.c addIntItem
@pce function addIntItem(ii::IntItem, change::PceInt)::status
    if (ival = toInteger(ii.value_text.string)) !== nothing
        val = valInt(ival)
    else
        val = 0
    end
    val += valInt(change)
    (low = getLowIntItem(ii)) !== nothing && (val = max(val, valInt(low)))
    (high = getHighIntItem(ii)) !== nothing && (val = min(val, valInt(high)))
    ctmp = CtoScratchCharArray(string(val))
    displayedValueTextItem(ii, ctmp)
    doneScratchCharArray(ctmp)

    applyTextItem(ii, OFF)

    return SUCCEED
end

# PORT: intitem.c incrementIntItem
@pce function incrementIntItem(ii::IntItem, times::PceInt)::status
    return addIntItem(ii, isDefault(times) ? ONE : times)
end

# PORT: intitem.c decrementIntItem
@pce function decrementIntItem(ii::IntItem, times::PceInt)::status
    return addIntItem(ii, toInt(isDefault(times) ? -1 : -valInt(times)))
end

# PORT: intitem.c typeIntItem
@pce function typeIntItem(ii::IntItem, type::PceType)::status
    @assign ii type type

    while type.kind == NAME_alias
        type = PceType(type.context)
    end

    if type.kind == NAME_intRange
        t = PceTuple(type.context)
        rangeIntItem(ii, t.first, t.second)
    elseif type.kind == NAME_int
        rangeIntItem(ii, DEFAULT, DEFAULT)
    end

    return SUCCEED
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: intitem.c T_initialise as T_initialise_intitem
const T_initialise_intitem = [
    "name=[name]", "default=[function|int]", "message=[code]*", "low=[int]", "high=[int]"
]
# PORT: intitem.c T_range as T_range_intitem
const T_range_intitem = ["low=[int]", "high=[int]"]

# Instance Variables

# PORT: intitem.c var_int_item
const var_int_item = nothing

# Send Methods

# PORT: intitem.c send_int_item
const send_int_item = senddecl[
    SM(
        NAME_initialise, 5, T_initialise_intitem, initialiseIntItem,
        DEFAULT, "Create from name, selection and font"
    ),
    SM(NAME_range, 2, T_range_intitem, rangeIntItem, NAME_type, "Allowed range"),
    SM(
        NAME_typed, 1, "event|event_id", typedIntItem, NAME_event, "Process keyboard event"
    ),
    SM(
        NAME_increment, 1, "times=[int]", incrementIntItem,
        NAME_selection, "Increment the selection (by times)"
    ),
    SM(
        NAME_decrement, 1, "times=[int]", decrementIntItem,
        NAME_selection, "Decrement the selection (by times)"
    ),
    SM(NAME_type, 1, "type", typeIntItem, NAME_type, "Adjust ->low and ->high")
]

# Get Methods

# PORT: intitem.c get_int_item
const get_int_item = nothing

# Resources

# PORT: intitem.c rc_int_item
const rc_int_item = nothing

# Class Declaration

# PORT: intitem.c int_item_termnames
const int_item_termnames = [NAME_name, NAME_default, NAME_message]

# PORT: intitem.c int_item_decls
const int_item_decls = ClassDecl(
    var_int_item, send_int_item, get_int_item, rc_int_item, 3, int_item_termnames
)

# PORT: intitem.c makeClassIntItem
@pce function makeClassIntItem(class::Class)::status
    return declareClass(class, int_item_decls)
end
