# UPSTREAM: swipl-devel packages/xpce/src/evt/modifier.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

mutable struct modifier_state
    ModifierTable::HashTable
    modifier_state() = new()
end
const S_modifier = modifier_state()

# PORT: modifier.c initialiseModifier
@pce function initialiseModifier(
    m::Modifier, shift::Name, ctrl::Name, meta::Name, gui::Name
)::status
    @assign m shift shift
    @assign m control ctrl
    @assign m meta meta
    @assign m gui gui

    return SUCCEED
end

# PORT: modifier.c getConvertModifier
@pce function getConvertModifier(class::Class, name::Name)::Union{Nothing, Modifier}
    m = getMemberHashTable(S_modifier.ModifierTable, name)

    if m !== nothing
        return Modifier(m)
    else
        s = name.data
        size = s.s_size
        shift = NAME_up
        control = NAME_up
        meta = NAME_up
        gui = NAME_up

        for i in 0:(size - 1)
            c = lowercase(Char(str_fetch(s, i)))

            if c == 's'
                shift = NAME_down
            elseif c == 'c'
                control = NAME_down
            elseif c == 'm'
                meta = NAME_down
            elseif c == 'g'
                gui = NAME_down
            else
                return nothing
            end
        end

        m = Modifier(answerObject(GD.ClassModifier, shift, control, meta, gui))
        protectObject(m)
        appendHashTable(S_modifier.ModifierTable, name, m)

        return m
    end
end

# ── class declaration ─────────────────────────────────

# PORT: modifier.c T_initialise as T_initialise_modifier
const T_initialise_modifier = [
    "shift=[{up,down}]", "control=[{up,down}]", "meta=[{up,down}]", "gui=[{up,down}]"
]

# PORT: modifier.c var_modifier
const var_modifier = vardecl[
    IV(NAME_shift, "[{up,down}]", IV_BOTH, NAME_modifier, "Condition on shift"),
    IV(NAME_control, "[{up,down}]", IV_BOTH, NAME_modifier, "Condition on control"),
    IV(NAME_meta, "[{up,down}]", IV_BOTH, NAME_modifier, "Condition on meta"),
    IV(
        NAME_gui, "[{up,down}]", IV_BOTH,
        NAME_modifier, "Condition on gui key (Windows key/Apple Command key)"
    )
]

# PORT: modifier.c send_modifier
const send_modifier = senddecl[
    SM(
    NAME_initialise, 4, T_initialise_modifier, initialiseModifier,
    DEFAULT, "Create from shift, control, meta and gui"
),
]

# PORT: modifier.c get_modifier
const get_modifier = getdecl[
    GM(
    NAME_convert, 1, "modifier", "name", getConvertModifier,
    NAME_conversion, "Convert name, consisting of {s|m|c}"
),
]

# PORT: modifier.c rc_modifier
const rc_modifier = nothing

# PORT: modifier.c modifier_termnames
const modifier_termnames = Name[NAME_shift, NAME_control, NAME_meta, NAME_gui]

# PORT: modifier.c modifier_decls
const modifier_decls = ClassDecl(
    var_modifier, send_modifier, get_modifier, rc_modifier, 4, modifier_termnames
)

# PORT: modifier.c makeClassModifier
@pce function makeClassModifier(class::Class)::status
    declareClass(class, modifier_decls)

    GD.MODIFIER_shift = globalObject(
        NAME_ModifierShift, GD.ClassModifier, NAME_down, NAME_up, NAME_up
    )
    GD.MODIFIER_control = globalObject(
        NAME_ModifierControl, GD.ClassModifier, NAME_up, NAME_down, NAME_up
    )
    GD.MODIFIER_allup = globalObject(
        NAME_ModifierAllUp, GD.ClassModifier, NAME_up, NAME_up, NAME_up
    )
    S_modifier.ModifierTable = globalObject(NAME_modifiers, GD.ClassHashTable)

    return SUCCEED
end
