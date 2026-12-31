# UPSTREAM: swipl-devel packages/xpce/src/txt/keybinding.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

mutable struct keybinding_state
    BindingTable::Union{Nothing, HashTable}          # name --> table: @key_bindings
    fmt::Union{Nothing, Name}                        # of reportStatusKeybinding()
    KeyBindingText_kb::Union{Nothing, KeyBinding}
    KeyBindingTextItem_kb::Union{Nothing, KeyBinding}
    KeyBindingTextItemView_kb::Union{Nothing, KeyBinding}
end
keybinding_state() = keybinding_state(nothing, nothing, nothing, nothing, nothing)
const S_keybinding = keybinding_state()

# PORT: keybinding.c initialiseKeyBinding
@pce function initialiseKeyBinding(
    kb::KeyBinding, name::Name, argc::Int, argv::AbstractVector{PceAny}
)::status
    initialiseRecogniser(kb)

    @assign kb bindings newObjectv(GD.ClassSheet, 0, PceAny[])
    @assign kb defaults newObjectv(GD.ClassChain, 0, PceAny[])

    resetKeyBinding(kb, NIL)
    obtainClassVariablesObject(kb)                     # actually, argument is a conflict!

    # SYNC: 11.1.0 xpce faa090908
    isDefault(name) && (name = Name(NIL))              # [name]*: @nil is anonymous
    if notNil(name)
        @assign kb name name
        appendHashTable(S_keybinding.BindingTable, name, kb)
        protectObject(kb)
    end

    i = 1
    while argc > 0
        appendChain(kb.defaults, argv[i])
        argc -= 1
        i += 1
    end

    if notNil(name) && argc == 0
        initPredefinedKeyBinding(kb)
    end

    return SUCCEED
end

# PORT: keybinding.c getLookupKeyBinding
@pce function getLookupKeyBinding(
    ctx::PceAny, name::Name, argc::Int, argv::AbstractVector{PceAny}
)::Union{Nothing, KeyBinding}
    kb = getMemberHashTable(S_keybinding.BindingTable, name)

    if kb !== nothing
        initialiseKeyBinding(kb, name, argc, argv) || return nothing

        return kb
    end

    return nothing
end

# PORT: keybinding.c getConvertKeyBinding
@pce function getConvertKeyBinding(ctx::PceAny, name::Name)::Union{Nothing, KeyBinding}
    kb = getMemberHashTable(S_keybinding.BindingTable, name)

    kb !== nothing && return kb

    return newObject(GD.ClassKeyBinding, name)
end

# PORT: keybinding.c receiverKeyBinding
@pce function receiverKeyBinding(kb::KeyBinding, receiver::PceAny)::status
    if getHyperedObject(kb, NAME_receiver, DEFAULT) != receiver
        freeHypersObject(kb, NAME_receiver, DEFAULT)
    end

    if notNil(receiver)
        newObject(GD.ClassHyper, kb, receiver, NAME_receiver, NAME_keyBinding)
    end

    return SUCCEED
end

# PORT: keybinding.c getReceiverKeyBinding
@pce function getReceiverKeyBinding(kb::KeyBinding)::PceAny
    return getHyperedObject(kb, NAME_receiver, DEFAULT)
end

# PORT: keybinding.c resetKeyBinding
@pce function resetKeyBinding(kb::KeyBinding, receiver::PceAny)::status
    if isDefault(receiver)
        receiver = NIL
    end

    receiverKeyBinding(kb, receiver)
    @assign kb prefix NAME_
    @assign kb argument DEFAULT

    return SUCCEED
end

# PORT: keybinding.c get_function_key_binding
@pce function get_function_key_binding(kb::KeyBinding, key::Name)::PceAny
    cmd = getValueSheet(kb.bindings, key)
    cmd !== nothing && return cmd

    @for_cell cell kb.defaults begin
        cmd = get_function_key_binding(cell.value, key)
        cmd !== nothing && return cmd
    end

    return nothing
end

# PORT: keybinding.c get_default_function_key_binding
@pce function get_default_function_key_binding(kb::KeyBinding, key::Name)::PceAny
    notNil(kb.default_function) && return kb.default_function

    @for_cell cell kb.defaults begin
        cmd = get_default_function_key_binding(cell.value, key)
        cmd !== nothing && return cmd
    end

    return nothing
end

# PORT: keybinding.c inserts_printable
# SYNC: 11.1.0 xpce 1660cc572
"""
True if kb inherits the table `insert`, which binds the printable characters to ->insert_self. Only such a table inserts the characters it
has no room for, those from 128 up. A table of shortcuts, such as that of `pane_frame ->shortcut`, sees every key and must leave these to
the window that has the focus.
"""
@pce function inserts_printable(kb::KeyBinding)::Bool
    kb.name == NAME_insert && return true
    @for_cell cell kb.defaults begin
        inserts_printable(cell.value) && return true
    end

    return false
end

# PORT: keybinding.c getFunctionKeyBinding
# SYNC: 11.1.0 xpce 1660cc572
@pce function getFunctionKeyBinding(kb::KeyBinding, id::EventId)::PceAny
    key::Name = characterName(id)

    cmd = get_function_key_binding(kb, key)
    if cmd !== nothing
        cmd == NAME_none && return nothing             # hides an inherited binding
        return cmd
    end
    # deal with UNICODE characters
    if key.data.s_size == 1
        c = Int(str_fetch(key.data, 0))

        c >= 128 && inserts_printable(kb) && return NAME_insertSelf
    end

    return get_default_function_key_binding(kb, key)
end

# PORT: keybinding.c add_matching_bindings
@pce function add_matching_bindings(kb::KeyBinding, func::PceAny, ch::Chain)::Nothing
    @for_cell cell kb.bindings.attributes begin
        a = Attribute(cell.value)
        if a.value == func && !memberChain(ch, a.name)
            appendChain(ch, a.name)
        end
    end
    @for_cell cell kb.defaults begin
        add_matching_bindings(cell.value, func, ch)
    end
end

# PORT: keybinding.c getBindingKeyBinding
@pce function getBindingKeyBinding(kb::KeyBinding, func::PceAny)::Union{Nothing, Chain}
    ch::Chain = answerObject(GD.ClassChain)

    add_matching_bindings(kb, func, ch)
    return ch
end

# PORT: keybinding.c functionKeyBinding
@pce function functionKeyBinding(kb::KeyBinding, id::EventId, f::PceAny)::status
    return valueSheet(kb.bindings, id, f)
end

# ── EVENT PROCESSING ─────────────────────────────────────────────────────────────────────────────────────

# PORT: keybinding.c reportStatusKeybinding
@pce function reportStatusKeybinding(kb::KeyBinding, receiver::PceAny)::status
    S = S_keybinding

    if notDefault(kb.argument)
        if S.fmt === nothing
            S.fmt = CtoName("%d %s")
        end

        str = newObject(GD.ClassString, S.fmt, kb.argument, kb.prefix)
    else
        str = kb.prefix
    end
    sendPCE(receiver, NAME_report, NAME_status, GD.name_procent_s, str)
    doneObject(str)

    return SUCCEED
end

# PORT: keybinding.c eventKeyBinding
@pce function eventKeyBinding(kb::KeyBinding, ev::EventObj)::status
    if isAEvent(ev, NAME_keyboard) &&
        (isNil(kb.condition) || forwardReceiverCode(kb.condition, kb, ev))
        return sendPCE(kb, NAME_typed, ev, ev.receiver)
    end

    return FAIL
end

# PORT: keybinding.c RESET_COLUMN
const RESET_COLUMN = 1
# PORT: keybinding.c RESET_ARGUMENT
const RESET_ARGUMENT = 2
# PORT: keybinding.c RESET_STATUS
const RESET_STATUS = 4

# PORT: keybinding.c MAX_ARGS
const MAX_ARGS = 16

# PORT: keybinding.c cuaKeyAsPrefixKeyBinding
"`ev` is the `id` of ->typed as it came, so it may be a number: it is only passed on."
@pce function cuaKeyAsPrefixKeyBinding(
    kb::KeyBinding, ev::PceAny, receiver::Graphical
)::status
    if hasSendMethodObject(receiver, NAME_cuaKeyAsPrefix) &&
        sendPCE(receiver, NAME_cuaKeyAsPrefix, ev)
        return SUCCEED
    end

    return FAIL
end

# PORT: keybinding.c bound_sequence
"""
A key sequence is bound if some table binds it. After a prefix, the default function, e.g. insert_self, does not apply: the sequence
is undefined.
"""
@pce function bound_sequence(kb::KeyBinding, key::Name)::Bool
    cmd = get_function_key_binding(kb, key)

    return cmd !== nothing && cmd != NAME_none
end

# PORT: keybinding.c typedKeyBinding
@pce function typedKeyBinding(kb::KeyBinding, id::PceAny, receiver::Graphical)::status
    crec = getReceiverKeyBinding(kb)
    argv = PceAny[]                                    # at most MAX_ARGS
    reset = 0
    rval::status = FAIL
    ev::PceAny = id
    clearstatus = notDefault(kb.argument) || kb.prefix != NAME_

    if notDefault(receiver)
        if receiver != crec
            resetKeyBinding(kb, receiver)
        end
    elseif crec !== nothing
        receiver = Graphical(crec)
    else
        errorPce(kb, NAME_noReceiver)
    end

    key::Name = getAppendName(kb.prefix, characterName(id))
    @DEBUG NAME_keyBinding writef("%O: Key = %s\n", kb, key)
    if instanceOfObject(id, GD.ClassEvent)
        id = EventObj(id).id
    end

    cmd::PceAny = nothing
    if kb.status == NAME_quotedInsert
        cmd = NAME_insertQuoted
        reset |= RESET_STATUS
    elseif kb.prefix != NAME_ && !bound_sequence(kb, key)
        label = getPCE(kb, NAME_keyLabel, key)

        resetKeyBinding(kb, receiver)                  # <prefix> <unbound key>
        @assign kb saved_column NIL
        @assign kb status NIL
        sendPCE(
            receiver, NAME_report, NAME_warning, CtoName("%s is undefined"),
            label !== nothing ? label : key
        )
        return SUCCEED
    else
        cmd = getPCE(kb, NAME_function, key)
    end

    if cmd !== nothing
        if isName(cmd)
            push!(argv, id)
            push!(argv, receiver)
            push!(argv, cmd)
            cmdi = length(argv)

            if cmd == NAME_prefix                      # Prefix (multikey)
                @assign kb prefix key
                rval = SUCCEED
            elseif cmd == NAME_prefixOrCopy            # \\C-c: See above
                if cuaKeyAsPrefixKeyBinding(kb, ev, receiver)
                    cmd = NAME_prefix
                    @assign kb prefix key
                else
                    cmd = NAME_copy
                end
                argv[cmdi] = cmd
                rval = SUCCEED
            elseif cmd == NAME_prefixOrCut             # \\C-x: See above
                if cuaKeyAsPrefixKeyBinding(kb, ev, receiver)
                    cmd = NAME_prefix
                    @assign kb prefix key
                else
                    cmd = NAME_cut
                end
                argv[cmdi] = cmd
                rval = SUCCEED
            elseif cmd == NAME_keyboardQuit
                resetKeyBinding(kb, receiver)
                rval = SUCCEED
            elseif cmd == NAME_nextLine ||
                cmd == NAME_previousLine ||
                cmd == NAME_cursorUp ||
                cmd == NAME_cursorDown
                rec = Ref{PceAny}(nothing)
                impl = resolveSendMethodObject(receiver, nothing, cmd, rec)

                push!(argv, kb.argument)

                if impl !== nothing && instanceOfObject(impl, GD.ClassSendMethod)
                    argt = getArgumentTypeMethod(impl, toInt(2))

                    if argt !== nothing && includesType(argt, GD.TypeInt)
                        if isNil(kb.saved_column) &&
                            hasGetMethodObject(receiver, NAME_upDownColumn)
                            @assign kb saved_column getPCE(receiver, NAME_upDownColumn)
                        end
                        push!(argv, kb.saved_column)
                    end
                end

                reset |= RESET_ARGUMENT
                # Universal argument specification
            elseif cmd == NAME_digitArgument && isInteger(id)
                if valInt(id) == Int('-') && isDefault(kb.argument)
                    @assign kb argument toInt(-1)
                else
                    chr = valInt(id) - Int('0')

                    if chr >= 0 && chr <= 9
                        if isDefault(kb.argument)
                            @assign kb argument toInt(chr)
                        else
                            @assign kb argument toInt(valInt(kb.argument) * 10 + chr)
                        end
                    end
                end
                rval = SUCCEED
            elseif cmd == NAME_universalArgument
                if isDefault(kb.argument)
                    @assign kb argument toInt(4)
                    @assign kb status NAME_universalArgument
                else
                    @assign kb argument toInt(valInt(kb.argument) * 4)
                end
                rval = SUCCEED
            elseif notDefault(kb.argument) &&
                isInteger(id) &&
                valInt(id) <= 0xff &&
                Int('0') <= valInt(id) <= Int('9')     # isdigit()
                if kb.status == NAME_universalArgument
                    @assign kb argument toInt(valInt(id) - Int('0'))
                    @assign kb status NIL
                else
                    @assign kb argument toInt(
                        valInt(kb.argument) * 10 + valInt(id) - Int('0')
                    )
                end
                cmd = NAME_universalArgument
                argv[cmdi] = cmd
                rval = SUCCEED
            elseif cmd == NAME_quotedInsert
                @assign kb status NAME_quotedInsert
            else
                reset |= (RESET_ARGUMENT | RESET_COLUMN)
            end

            if clearstatus
                sendPCE(receiver, NAME_report, NAME_status, NAME_)
            end
            rval = sendv(kb, NAME_fillArgumentsAndExecute, length(argv), argv)
        elseif instanceOfObject(cmd, GD.ClassCode)
            if clearstatus
                sendPCE(receiver, NAME_report, NAME_status, NAME_)
            end
            rval = forwardReceiverCode(cmd, receiver, kb.argument, id)
        end
    else
        reset = (RESET_COLUMN | RESET_ARGUMENT | RESET_STATUS)
    end

    if reset & RESET_COLUMN != 0
        @assign kb saved_column NIL
    end
    if reset & RESET_ARGUMENT != 0
        @assign kb argument DEFAULT
    end
    if reset & RESET_STATUS != 0
        @assign kb status NIL
    end

    if cmd != NAME_prefix
        @assign kb prefix NAME_
    end

    if notDefault(kb.argument) || kb.prefix != NAME_
        reportStatusKeybinding(kb, receiver)
    end

    return rval
end

# PORT: keybinding.c fillArgumentsAndExecuteKeyBinding
@pce function fillArgumentsAndExecuteKeyBinding(
    kb::KeyBinding, id::EventId, receiver::PceAny, cmd::Name, ac::Int,
    av::AbstractVector{PceAny}
)::status
    t = getPCE(receiver, NAME_sendMethod, cmd)
    if t === nothing && cmd == NAME_insertQuoted
        cmd = NAME_insertSelf
        t = getPCE(receiver, NAME_sendMethod, cmd)
    end
    if t !== nothing
        impl = PceTuple(t).second
        doneObject(t)
    else
        impl = nothing
    end

    @DEBUG NAME_keyBinding Cprintf("%s: impl of %s is %s\n", pp(kb), pp(cmd), pp(impl))

    if impl !== nothing
        theargv = PceAny[receiver, cmd]                # C's argv is &theargv[2]
        argc = 0

        while argc < ac
            push!(theargv, av[argc + 1])
            argc += 1
        end

        while (type = getPCE(impl, NAME_argumentType, toInt(argc + 1))) !== nothing &&
              argc < MAX_ARGS
            if includesType(type, toType(NAME_eventId)) ||
                (includesType(type, toType(NAME_char)) && isInteger(id))
                push!(theargv, id)
                argc += 1
            elseif includesType(type, toType(NAME_int)) && notDefault(kb.argument)
                push!(theargv, kb.argument)
                argc += 1
            elseif includesType(type, toType(NAME_default))
                push!(theargv, DEFAULT)
                argc += 1
            elseif hasGetMethodObject(receiver, NAME_interactiveArgument)
                val = getPCE(receiver, NAME_interactiveArgument, impl, toInt(argc + 1))
                if val !== nothing
                    val = checkType(val, type, receiver)
                    if val !== nothing
                        push!(theargv, val)
                        argc += 1
                    else
                        return errorPce(kb, NAME_noArgument, toInt(argc + 1), impl)
                    end
                else
                    return FAIL
                end
            else
                return errorPce(kb, NAME_noArgument, toInt(argc + 1), impl)
            end
        end

        return sendv(kb, NAME_execute, argc + 2, theargv)
    else
        if cmd != NAME_digitArgument &&
            cmd != NAME_universalArgument &&
            cmd != NAME_keyboardQuit &&
            cmd != NAME_quotedInsert &&
            cmd != NAME_prefix
            errorPce(receiver, NAME_noTextBehaviour, cmd)
        else
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: keybinding.c executeKeyBinding
@pce function executeKeyBinding(
    kb::KeyBinding, receiver::PceAny, cmd::Name, argc::Int, argv::AbstractVector{PceAny}
)::status
    return sendv(receiver, cmd, argc, argv)
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────────────────────────

# Type declarations

# PORT: keybinding.c T_typed as T_typed_keybinding
const T_typed_keybinding = ["id=event|event_id", "for=[object]"]
# PORT: keybinding.c T_fillArgumentsAndExecute as T_fillArgumentsAndExecute_keybinding
const T_fillArgumentsAndExecute_keybinding = [
    "id=event_id", "receiver=object", "selector=name", "arguments=any ..."
]
# PORT: keybinding.c T_function as T_function_keybinding
const T_function_keybinding = ["key=name|event_id", "action=name|code"]
# PORT: keybinding.c T_initialise as T_initialise_keybinding
const T_initialise_keybinding = ["name=[name]*", "super=key_binding ..."]
# PORT: keybinding.c T_lookup as T_lookup_keybinding
const T_lookup_keybinding = ["name", "key_binding ..."]
# PORT: keybinding.c T_execute as T_execute_keybinding
const T_execute_keybinding = ["receiver=object", "selector=name", "arguments=any ..."]

# Instance Variables

# PORT: keybinding.c var_keyBinding
const var_keyBinding = vardecl[
    IV(NAME_name, "name*", IV_GET,
        NAME_name, "Name of this binding-table"),
    IV(NAME_bindings, "sheet", IV_GET,
        NAME_binding, "Sheet mappings keys to functions"),
    IV(NAME_defaults, "chain", IV_BOTH,
        NAME_default, "Chain with key_bindings to inherit from"),
    IV(NAME_defaultFunction, "name|code*", IV_BOTH,
        NAME_binding, "Default function to perform"),
    IV(NAME_prefix, "name", IV_GET,
        NAME_event, "Currently parsed prefix"),
    IV(NAME_argument, "[int]", IV_GET,
        NAME_argument, "Universal (numerical) argument"),
    IV(NAME_status, "{universal_argument,quoted_insert}*", IV_NONE,
        NAME_event, "Internal flag"),
    IV(NAME_savedColumn, "int*", IV_GET,
        NAME_caret, "Saved {next_line,previous_line} column"),
    IV(NAME_condition, "code*", IV_BOTH,
        NAME_event, "Activation condition")
]

# Send Methods

# PORT: keybinding.c send_keyBinding
const send_keyBinding = senddecl[
    SM(NAME_initialise, 2, T_initialise_keybinding, initialiseKeyBinding,
        DEFAULT, "Create named binding-table with defaults"),
    SM(NAME_reset, 1, "[graphical]*", resetKeyBinding,
        NAME_abort, "Reset <-receiver and <-prefix"),
    SM(NAME_function, 2, T_function_keybinding, functionKeyBinding,
        NAME_binding, "Append function association (`none' hides inherited)"),
    SM(NAME_receiver, 1, "graphical*", receiverKeyBinding,
        NAME_client, "Client of the key_binding object"),
    SM(NAME_event, 1, "event", eventKeyBinding,
        NAME_event, "Process keyboard event"),
    SM(NAME_execute, 3, T_execute_keybinding, executeKeyBinding,
        NAME_event, "Invoke `selector' on `receiver' with args"),
    SM(NAME_fillArgumentsAndExecute, 4, T_fillArgumentsAndExecute_keybinding,
        fillArgumentsAndExecuteKeyBinding,
        NAME_event, "Collect additional arguments and ->execute"),
    SM(NAME_typed, 2, T_typed_keybinding, typedKeyBinding,
        NAME_event, "Process event-id (of keyboard event)"),
    SM(NAME_bindResources, 1, "[name]", @later(bindResourcesKeyBinding),
        NAME_preferences, "Apply preferences from class-variables"),
    SM(NAME_applyPreferences, 0, nothing, @later(applyPreferencesKeyBinding),
        NAME_preferences, "Apply user preferences")
]

# Get Methods

# PORT: keybinding.c get_keyBinding
const get_keyBinding = getdecl[
    GM(NAME_receiver, 0, "graphical", nothing, getReceiverKeyBinding,
        NAME_client, "Client of the key_binding object"),
    GM(NAME_convert, 1, "key_binding", "name", getConvertKeyBinding,
        NAME_conversion, "Lookup existing table or create new named table"),
    GM(NAME_binding, 1, "chain", "function=name|code", getBindingKeyBinding,
        NAME_meta, "Find key-bindings from function"),
    GM(NAME_function, 1, "name|code", "event|name|event_id", getFunctionKeyBinding,
        NAME_meta, "Get function for given event-id"),
    GM(NAME_lookup, 2, "key_binding", T_lookup_keybinding, getLookupKeyBinding,
        NAME_oms, "Lookup existing table")
]

# Resources

# PORT: keybinding.c rc_keyBinding
const rc_keyBinding = classvardecl[
    RC(NAME_insert, "chain", "[]", "Bind printable to ->insert_self"),
    RC(NAME_argument, "chain", "[]", "C-u and M-digit binding"),
    RC(NAME_emacsSpecial, "chain", "[]", "argument, prefix, quote and quit"),
    RC(NAME_emacsCaretBasics, "chain", "[]", "Basic caret movement"),
    RC(NAME_emacsPage, "chain", "[]", "Moving by pages"),
    RC(NAME_emacsEditBasics, "chain", "[]", "Basic emacs editing commands"),
    RC(NAME_emacsViewBasics, "chain", "[]", "Basic emacs browse commands"),
    RC(NAME_emacsBasics, "chain", "[]", "All emacs basic commands"),
    RC(NAME_editor, "chain", "[]", "Default editor binding"),
    RC(NAME_text, "chain", "[]", "Default text binding"),
    RC(NAME_textItem, "chain", "[]", "Default text_item binding"),
    RC(NAME_textItemView, "chain", "[]", "Default non-editible text_item"),
    RC(NAME_listBrowser, "chain", "[]", "Default list_browser binding")
]

# Class Declaration

# PORT: keybinding.c keyBinding_termnames
const keyBinding_termnames = [NAME_name]

# PORT: keybinding.c keyBinding_decls
const keyBinding_decls = ClassDecl(
    var_keyBinding, send_keyBinding, get_keyBinding, rc_keyBinding, 1, keyBinding_termnames
)

# PORT: keybinding.c makeClassKeyBinding
@pce function makeClassKeyBinding(class::Class)::status
    declareClass(class, keyBinding_decls)

    S_keybinding.BindingTable = globalObject(NAME_keyBindings, GD.ClassHashTable)

    return SUCCEED
end

# ── TABLES ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: keybinding.c initInsertKeyBinding
@pce function initInsertKeyBinding(kb::KeyBinding)::status
    functionKeyBinding(kb, characterName(toInt(Int('\t'))), NAME_insertSelf)
    functionKeyBinding(kb, characterName(toInt(Int('\n'))), NAME_newline)
    functionKeyBinding(kb, characterName(toInt(Int('\r'))), NAME_newline)

    for i in Int(' '):(DEL - 1)
        functionKeyBinding(kb, characterName(toInt(i)), NAME_insertSelf)
    end

    return SUCCEED
end

# PORT: keybinding.c initArgumentKeyBinding
@pce function initArgumentKeyBinding(kb::KeyBinding)::status
    for digit in '0':'9'
        functionKeyBinding(kb, CtoName("\\e" * digit), NAME_digitArgument)
    end

    functionKeyBinding(kb, CtoName("\\e-"), NAME_digitArgument)
    functionKeyBinding(kb, characterName(toInt(Control(Int('u')))), NAME_universalArgument)

    return SUCCEED
end

# PORT: keybinding.c SUPER
const SUPER = -1
# PORT: keybinding.c DEFAULT_FUNCTION
const DEFAULT_FUNCTION = -2

# PORT: keybinding.c kbDef
"A row of a table; C ends a table with a NULL row, here its length does. `key` is a text, `SUPER` or `DEFAULT_FUNCTION`."
struct kbDef
    key::Union{String, Int}
    var"function"::Name
end

# PORT: keybinding.c emacs_special
const emacs_special = kbDef[
    kbDef(SUPER, NAME_argument),
    kbDef("\\C-c", NAME_prefixOrCopy),
    kbDef("\\C-g", NAME_keyboardQuit),
    kbDef("\\C-q", NAME_quotedInsert),
    kbDef("\\C-x", NAME_prefixOrCut),
    kbDef("\\e", NAME_prefix)
]

# PORT: keybinding.c emacs_caret_basics
const emacs_caret_basics = kbDef[
    kbDef("\\C-a", NAME_beginningOfLine),
    kbDef("\\C-b", NAME_backwardChar),
    kbDef("\\C-e", NAME_endOfLine),
    kbDef("\\C-f", NAME_forwardChar),
    kbDef("\\C-n", NAME_nextLine),
    kbDef("\\C-p", NAME_previousLine),
    kbDef("\\eb", NAME_backwardWord),
    kbDef("\\ef", NAME_forwardWord),
    kbDef("<cursor_up>", NAME_previousLine),
    kbDef("<cursor_down>", NAME_nextLine),
    kbDef("<cursor_right>", NAME_forwardChar),
    kbDef("<cursor_left>", NAME_backwardChar),
    kbDef("<cursor_home>", NAME_beginningOfLine),
    kbDef("<end>", NAME_endOfLine)
]

# PORT: keybinding.c emacs_edit_basics
const emacs_edit_basics = kbDef[
    kbDef(SUPER, NAME_insert),
    kbDef("BS", NAME_cutOrBackwardDeleteChar),
    kbDef("\\C-d", NAME_deleteChar),
    kbDef("DEL", NAME_cutOrDeleteChar),
    kbDef("\\C-t", NAME_transposeChars),
    kbDef("\\C-k", NAME_killLine),
    kbDef("\\C-o", NAME_openLine),
    kbDef("\\ed", NAME_killWord),
    kbDef("\\eBS", NAME_backwardKillWord),
    kbDef("\\e\\C-h", NAME_backwardKillWord)  # TBD: better abstraction
]

# PORT: keybinding.c emacs_basics
const emacs_basics = kbDef[
    kbDef(SUPER, NAME_emacsSpecial),
    kbDef(SUPER, NAME_emacsCaretBasics),
    kbDef(SUPER, NAME_emacsEditBasics)
]

# PORT: keybinding.c emacs_view_basics
const emacs_view_basics = kbDef[
    kbDef(SUPER, NAME_emacsSpecial),
    kbDef(SUPER, NAME_emacsCaretBasics)
]

# PORT: keybinding.c text
const text = kbDef[
    kbDef(SUPER, NAME_emacsBasics),
    # Shift with a caret key extends the selection
    kbDef("\\S-<cursor_left>", NAME_backwardChar),
    kbDef("\\S-<cursor_right>", NAME_forwardChar),
    kbDef("\\S-<cursor_home>", NAME_beginningOfLine),
    kbDef("\\S-<end>", NAME_endOfLine),
    kbDef("\\S-<cursor_up>", NAME_previousLine),
    kbDef("\\S-<cursor_down>", NAME_nextLine),
    kbDef("\\C-u", NAME_clear),
    kbDef("\\C-c", NAME_copy),
    kbDef("\\C-v", NAME_paste),
    kbDef("\\C-y", NAME_paste),
    kbDef("<cut>", NAME_cut),
    kbDef("<copy>", NAME_copy),
    kbDef("<paste>", NAME_paste)
]

# PORT: keybinding.c text_item
const text_item = kbDef[
    kbDef(SUPER, NAME_emacsBasics),
    # Shift with a caret key extends the selection
    kbDef("\\S-<cursor_left>", NAME_backwardChar),
    kbDef("\\S-<cursor_right>", NAME_forwardChar),
    kbDef("\\S-<cursor_home>", NAME_beginningOfLine),
    kbDef("\\S-<end>", NAME_endOfLine),
    kbDef("\\C-c", NAME_copy),
    kbDef("\\C-v", NAME_paste),
    kbDef("\\C-y", NAME_paste),
    kbDef("<cut>", NAME_cut),
    kbDef("<copy>", NAME_copy),
    kbDef("<paste>", NAME_paste),
    kbDef("\\C-u", NAME_clear),
    kbDef("\\C-g", NAME_keyboardQuit),
    kbDef("RET", NAME_enter),
    kbDef("LFD", NAME_enter),
    kbDef("TAB", NAME_next),
    kbDef("\\S-TAB", NAME_previous),
    kbDef("SPC", NAME_complete)
]

# PORT: keybinding.c text_item_view
const text_item_view = kbDef[
    kbDef(SUPER, NAME_emacsViewBasics),
    kbDef("\\S-<cursor_left>", NAME_backwardChar),
    kbDef("\\S-<cursor_right>", NAME_forwardChar),
    kbDef("\\S-<cursor_home>", NAME_beginningOfLine),
    kbDef("\\S-<end>", NAME_endOfLine),
    kbDef("\\C-c", NAME_copy),
    kbDef("TAB", NAME_next),
    kbDef("\\S-TAB", NAME_previous)
]

# PORT: keybinding.c list_browser
const list_browser = kbDef[
    kbDef(SUPER, NAME_insert),
    kbDef(SUPER, NAME_emacsPage),
    kbDef("\\C-g", NAME_keyboardQuit),
    kbDef("\\e", NAME_keyboardQuit),
    kbDef("RET", NAME_enter),
    kbDef("LFD", NAME_enter),
    kbDef("BS", NAME_backwardDeleteChar),
    kbDef("DEL", NAME_backwardDeleteChar),
    kbDef("TAB", NAME_extendPrefixOrNext),
    kbDef("\\S-TAB", NAME_previous),
    kbDef("\\C-w", NAME_extendToCurrent),
    kbDef("\\C-s", NAME_repeatSearch),
    kbDef("\\C-n", NAME_nextLine),
    kbDef("<cursor_down>", NAME_nextLine),
    kbDef("\\C-p", NAME_previousLine),
    kbDef("<cursor_up>", NAME_previousLine)
    # kbDef(DEFAULT_FUNCTION, NAME_alert),
]

# PORT: keybinding.c emacs_page
const emacs_page = kbDef[
    kbDef("\\C-v", NAME_scrollUp),
    kbDef("\\ev", NAME_scrollDown),
    kbDef("\\C-l", NAME_recenter),
    kbDef("<page_up>", NAME_scrollDown),
    kbDef("<page_down>", NAME_scrollUp)
]

# PORT: keybinding.c editor
const editor = kbDef[
    kbDef(SUPER, NAME_emacsBasics),
    kbDef(SUPER, NAME_emacsPage),
    kbDef("\\C-\\S-a", NAME_beginningOfLine),
    kbDef("\\C-\\S-b", NAME_backwardChar),
    kbDef("\\C-\\S-e", NAME_endOfLine),
    kbDef("\\C-\\S-f", NAME_forwardChar),
    kbDef("\\C-\\S-n", NAME_nextLine),
    kbDef("\\C-\\S-p", NAME_previousLine),
    # The cursor commands detect their action based
    # on the event buttons.   That is how it was.
    # It is probably cleaner to create 4 different
    # methods that decide on how much the cursor moves
    # as well as whether or not the selection is extended.
    kbDef("<cursor_up>", NAME_cursorUp),
    kbDef("<cursor_down>", NAME_cursorDown),
    kbDef("<cursor_right>", NAME_cursorRight),
    kbDef("<cursor_left>", NAME_cursorLeft),
    kbDef("<end>", NAME_cursorEnd),
    kbDef("<cursor_home>", NAME_cursorHome),
    kbDef("<page_up>", NAME_cursorPageUp),
    kbDef("<page_down>", NAME_cursorPageDown),
    kbDef("\\C-<cursor_up>", NAME_cursorUp),
    kbDef("\\C-<cursor_down>", NAME_cursorDown),
    kbDef("\\C-<cursor_right>", NAME_cursorRight),
    kbDef("\\C-<cursor_left>", NAME_cursorLeft),
    kbDef("\\C-<end>", NAME_cursorEnd),
    kbDef("\\C-<cursor_home>", NAME_cursorHome),
    kbDef("\\C-<page_up>", NAME_cursorPageUp),
    kbDef("\\C-<page_down>", NAME_cursorPageDown),
    kbDef("\\S-<cursor_up>", NAME_cursorUp),
    kbDef("\\S-<cursor_down>", NAME_cursorDown),
    kbDef("\\S-<cursor_right>", NAME_cursorRight),
    kbDef("\\S-<cursor_left>", NAME_cursorLeft),
    kbDef("\\S-<end>", NAME_cursorEnd),
    kbDef("\\S-<cursor_home>", NAME_cursorHome),
    kbDef("\\S-<page_up>", NAME_cursorPageUp),
    kbDef("\\S-<page_down>", NAME_cursorPageDown),
    kbDef("\\C-\\S-<cursor_up>", NAME_cursorUp),
    kbDef("\\C-\\S-<cursor_down>", NAME_cursorDown),
    kbDef("\\C-\\S-<cursor_right>", NAME_cursorRight),
    kbDef("\\C-\\S-<cursor_left>", NAME_cursorLeft),
    kbDef("\\C-\\S-<end>", NAME_cursorEnd),
    kbDef("\\C-\\S-<cursor_home>", NAME_cursorHome),
    kbDef("\\C-\\S-<page_up>", NAME_cursorPageUp),
    kbDef("\\C-\\S-<page_down>", NAME_cursorPageDown),
    kbDef("\\C-TAB", NAME_focusNext),
    kbDef("\\S-TAB", NAME_focusPrevious),
    kbDef("\\C-\\S-TAB", NAME_focusPrevious),
    kbDef("\\C-SPC", NAME_setMark),
    kbDef("LFD", NAME_newlineAndIndent),
    kbDef("\\C-j", NAME_newlineAndIndent),
    kbDef("\\C-r", NAME_isearchBackward),
    kbDef("\\C-s", NAME_isearchForward),
    kbDef("<f3>", NAME_isearchForward),
    kbDef("\\C-w", NAME_killOrGrabRegion),
    kbDef("\\C-y", NAME_yank),
    kbDef("\\C-_", NAME_undo),
    kbDef("\\C-z", NAME_undo),
    kbDef("\\e\\C-b", NAME_backwardTerm),
    kbDef("\\e\\C-f", NAME_forwardTerm),
    kbDef("\\e\\C-k", NAME_killTerm),
    kbDef("\\e\\C-t", NAME_transposeTerms),
    kbDef("\\eSPC", NAME_justOneSpace),
    kbDef("\\ea", NAME_backwardSentence),
    kbDef("\\ec", NAME_capitaliseWord),
    kbDef("\\ed", NAME_killWord),
    kbDef("\\ee", NAME_forwardSentence),
    kbDef("\\eg", NAME_fillRegion),
    kbDef("\\ek", NAME_killSentence),
    kbDef("\\el", NAME_downcaseWord),
    kbDef("\\eq", NAME_fillParagraph),
    kbDef("\\et", NAME_transposeWord),
    kbDef("\\eu", NAME_upcaseWord),
    kbDef("\\e[", NAME_backwardParagraph),
    kbDef("\\e]", NAME_forwardParagraph),
    kbDef("\\e<", NAME_pointToTopOfFile),
    kbDef("\\e>", NAME_pointToBottomOfFile),
    kbDef("\\e/", NAME_dabbrevExpand),
    kbDef("\\eDEL", NAME_backwardKillWord),
    # The keys a keyboard that has them sends in their own right, rather
    # than as the chord some other keyboard needs.  See keycode_to_name()
    # in src/sdl/sdlevent.c.
    kbDef("<cut>", NAME_cut),
    kbDef("<copy>", NAME_copy),
    kbDef("<paste>", NAME_paste),
    kbDef("\\C-x\\C-x", NAME_exchangePointAndMark),
    kbDef("\\C-xh", NAME_markWholeBuffer),
    kbDef("\\C-x\\C-o", NAME_deleteBlankLines),
    kbDef("\\C-x\\C-t", NAME_transposeLines),
    kbDef("\\C-x\\C-l", NAME_downcaseRegion),
    kbDef("\\C-x\\C-u", NAME_upcaseRegion),
    kbDef("\\C-x\\C-s", NAME_saveBuffer),
    kbDef("\\C-xu", NAME_undo),
    kbDef(DEFAULT_FUNCTION, NAME_undefined)
]

# PORT: keybinding.c terminal
const terminal = kbDef[
    kbDef("<end>", NAME_cursorEnd),
    kbDef("<cursor_home>", NAME_cursorHome),
    kbDef("<page_up>", NAME_cursorPageUp),
    kbDef("<page_down>", NAME_cursorPageDown),
    kbDef("\\C-c", NAME_copyOrInterrupt),
    kbDef("\\C-v", NAME_paste),
    kbDef("\\C-v", NAME_paste),
    # The clipboard keys are the window's own: there is no sequence to
    # send a client for them, and ^C is the interrupt here.
    kbDef("<cut>", NAME_cut),
    kbDef("<copy>", NAME_copy),
    kbDef("<paste>", NAME_paste),
    kbDef("\\C-\\S-a", NAME_selectAll),
    kbDef("\\C-\\S-f", NAME_isearchBackward),
    # Only while a selection says what to look for; without one they fail
    # and the key means to the client what it always meant -- ^R is the
    # line editor's own history search.
    kbDef("\\C-s", NAME_isearchSelectionForward),
    kbDef("\\C-r", NAME_isearchSelectionBackward)
]

# PORT: keybinding.c bindResourcesKeyBinding
@pce function bindResourcesKeyBinding(kb::KeyBinding, name::Name)::status
    if isDefault(name)
        name = kb.name
    end
    isName(name) || return SUCCEED

    ch = getClassVariableValueObject(kb, name)

    if instanceOfObject(ch, GD.ClassChain)
        @for_cell cell Chain(ch) begin
            if instanceOfObject(cell.value, GD.ClassBinding)
                b = Binding(cell.value)

                if isName(b.name) && isName(b.value)
                    functionKeyBinding(kb, b.name, b.value)
                end
            end
        end
    end

    return SUCCEED
end

# PORT: keybinding.c applyPreferencesKeyBinding
@pce function applyPreferencesKeyBinding(kb::KeyBinding)::status
    return bindResourcesKeyBinding(kb, kb.name)
end

# PORT: keybinding.c initPredefinedKeyBinding
@pce function initPredefinedKeyBinding(kb::KeyBinding)::status
    kb.name == NAME_insert && return initInsertKeyBinding(kb)
    kb.name == NAME_argument && return initArgumentKeyBinding(kb)

    if kb.name == NAME_emacsSpecial
        table = emacs_special
    elseif kb.name == NAME_emacsCaretBasics
        table = emacs_caret_basics
    elseif kb.name == NAME_emacsPage
        table = emacs_page
    elseif kb.name == NAME_emacsEditBasics
        table = emacs_edit_basics
    elseif kb.name == NAME_emacsBasics
        table = emacs_basics
    elseif kb.name == NAME_emacsViewBasics
        table = emacs_view_basics
    elseif kb.name == NAME_editor
        table = editor
    elseif kb.name == NAME_terminal
        table = terminal
    elseif kb.name == NAME_text
        table = text
    elseif kb.name == NAME_textItem
        table = text_item
    elseif kb.name == NAME_textItemView
        table = text_item_view
    elseif kb.name == NAME_listBrowser
        table = list_browser
    else
        return SUCCEED
    end

    for row in table
        key = row.key
        if key === SUPER
            kb2 = newObject(GD.ClassKeyBinding, row.function)

            if kb2 !== nothing
                appendChain(kb.defaults, kb2)
            else
                errorPce(kb, NAME_noKeyBinding, row.function)
            end
        elseif key === DEFAULT_FUNCTION
            @assign kb default_function row.function
        else
            functionKeyBinding(
                kb, startswith(key, '\\') ? CtoName(key) : CtoKeyword(key), row.function
            )
        end
    end

    return sendPCE(kb, NAME_applyPreferences)
end

# ── C-USED TABLES ────────────────────────────────────────────────────────────────────────────────────────

# PORT: keybinding.c KeyBindingText
@pce function KeyBindingText()::Union{Nothing, KeyBinding}
    S = S_keybinding

    if S.KeyBindingText_kb === nothing
        S.KeyBindingText_kb = globalObject(NIL, GD.ClassKeyBinding, NAME_text)
    end

    return S.KeyBindingText_kb
end

# PORT: keybinding.c KeyBindingTextItem
@pce function KeyBindingTextItem()::Union{Nothing, KeyBinding}
    S = S_keybinding

    if S.KeyBindingTextItem_kb === nothing
        S.KeyBindingTextItem_kb = globalObject(NIL, GD.ClassKeyBinding, NAME_textItem)
    end

    return S.KeyBindingTextItem_kb
end

# PORT: keybinding.c KeyBindingTextItemView
@pce function KeyBindingTextItemView()::Union{Nothing, KeyBinding}
    S = S_keybinding

    if S.KeyBindingTextItemView_kb === nothing
        S.KeyBindingTextItemView_kb = globalObject(
            NIL, GD.ClassKeyBinding, NAME_textItemView
        )
    end

    return S.KeyBindingTextItemView_kb
end
