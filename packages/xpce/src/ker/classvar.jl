# UPSTREAM: swipl-devel packages/xpce/src/ker/classvar.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2013, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: classvar.c NotObtained as classvar_state
"The changing statics of classvar.c."
mutable struct classvar_state
    NotObtained::Union{Nothing, Constant}           # value of a class variable not looked up yet
    p::PceAny                                       # TheObjectParser(), a Parser
    ClassVariableTable::Union{Nothing, ChainTable}  # what the Defaults files say
    name_star::Union{Nothing, Name}                 # '*'
    initialized::Bool                               # getDefault()
    classvar_state() = new(nothing, nothing, nothing, nothing, false)
end
const S_classvar = classvar_state()

# PORT: classvar.c initialiseClassVariable
@pce function initialiseClassVariable(
    cv::ClassVariable, context::Class, name::Name, def::PceAny, type::PceType,
    summary::StringObj
)::status
    initialiseProgramObject(cv)

    @assign cv name name
    @assign cv type type
    @assign cv cv_default def
    @assign cv value S_classvar.NotObtained
    @assign cv summary summary

    contextClassVariable(cv, context)

    return appendClassVariableClass(context, cv)
end

# PORT: classvar.c contextClassVariable
@pce function contextClassVariable(cv::ClassVariable, context::Class)::status
    if cv.context != context
        var::Union{Nothing, Variable} = getInstanceVariableClass(context, cv.name)

        @assign cv context context
        @assign cv value S_classvar.NotObtained

        if isDefault(cv.type)
            @assign cv type (var !== nothing ? var.type : GD.TypeAny)
        end
    end

    return SUCCEED
end

# PORT: classvar.c getSummaryClassVariable
"""
The summary, falling back to that of the instance variable with the same name, which the class variable typically provides
the default for.
"""
@pce function getSummaryClassVariable(cv::ClassVariable)::Union{Nothing, StringObj}
    instanceOfObject(cv.summary, GD.ClassString) && return cv.summary

    if isDefault(cv.summary) && instanceOfObject(cv.context, GD.ClassClass)
        var::Union{Nothing, Variable} = getInstanceVariableClass(cv.context, cv.name)
        if var !== nothing && instanceOfObject(var.summary, GD.ClassString)
            return var.summary
        end
    end

    return nothing
end

# ── STRING --> VALUE ────────────────────────────────────────────────────────

# PORT: classvar.c convertFunctionRequiresName
@pce function convertFunctionRequiresName(t::PceType)::status
    if t.kind == NAME_class
        cl::Class = t.context
        m::Union{Nothing, GetMethod} = getGetMethodClass(cl, NAME_convert)

        if m !== nothing && m.types.size == ONE
            at::PceType = (m.types.elements::Vector{PceAny})[1]

            if at == GD.TypeName || at.kind == NAME_nameOf
                return SUCCEED
            end
        end
    end

    return FAIL
end

# PORT: classvar.c TAGop
"An operator of the object parser."
struct TAGop
    name::String
    priority::Int
    kind::Name
end

# PORT: classvar.c operators
"The operators of the object parser; C ends the table with a NULL row, Julia with its length."
const operators = TAGop[
    TAGop("?", 150, NAME_yfx),
    TAGop(":=", 990, NAME_xfx),
    TAGop("@=", 990, NAME_xfx),
    TAGop("*", 400, NAME_yfx),
    TAGop("/", 400, NAME_yfx),
    TAGop("<", 700, NAME_xfx),
    TAGop("=", 700, NAME_xfx),
    TAGop("=<", 700, NAME_xfx),
    TAGop(">=", 700, NAME_xfx),
    TAGop("==", 700, NAME_xfx),
    TAGop(">", 700, NAME_xfx),
    TAGop("-", 500, NAME_yfx),
    TAGop("-", 500, NAME_fx),
    TAGop("\\==", 700, NAME_xfx),
    TAGop("+", 500, NAME_yfx),
    TAGop("+", 500, NAME_fx)
]

# PORT: classvar.c TheObjectParser
@pce function TheObjectParser()::Parser
    p = S_classvar.p
    p === nothing || return p

    st::SyntaxTable = newObject(GD.ClassSyntaxTable)
    t::Tokeniser = newObject(GD.ClassTokeniser, st)

    p = Parser(globalObject(NAME_objectParser, GD.ClassParser, t))
    S_classvar.p = p

    sendPCE(
        p, NAME_active, CtoName("@"),
        newObject(
            GD.ClassObtain, GD.PCE, NAME_objectFromReference,
            newObject(GD.ClassObtain, GD.RECEIVER, NAME_token)
        )
    )
    sendPCE(
        p, NAME_active, CtoName("["),
        newObject(
            GD.ClassObtain, GD.RECEIVER, NAME_list, CtoName("]"), CtoName(","), NAME_chain
        )
    )
    sendPCE(
        p, NAME_sendMethod,
        newObject(
            GD.ClassSendMethod, NAME_syntaxError, newObject(GD.ClassVector, NAME_charArray),
            newObject(GD.ClassOr), CtoString("Just fail on syntax-error")
        )
    )

    for o in operators
        sendPCE(
            p, NAME_operator,
            newObject(GD.ClassOperator, CtoName(o.name), toInt(o.priority), o.kind)
        )
    end

    return p
end

# PORT: classvar.c getConvertStringClassVariable
@pce function getConvertStringClassVariable(cv::ClassVariable, value::CharArray)::PceAny
    if cv.type.fullname == NAME_geometry
        return checkType(value, cv.type, cv.context)
    end

    val::PceAny = nothing
    if value.data.s_size > 0 && str_fetch(value.data, 0) == UInt32('#')     # #RRGGBB, etc.: a colour
        val = checkType(value, cv.type, cv.context)
        val === nothing || return val
    end

    val = qadGetv(TheObjectParser(), NAME_parse, 1, PceAny[value])
    val === nothing || return checkType(val, cv.type, cv.context)

    if GD.syntax.uppercase && specialisedType(cv.type, GD.TypeName)
        val = CtoKeyword(strName(value))
        return checkType(val, cv.type, cv.context)
    end

    if specialisedType(cv.type, GD.TypeCharArray) || value.data.s_size == 0     # empty atom
        return checkType(value, cv.type, cv.context)
    end

    if GD.syntax.uppercase &&
        (specialisedType(cv.type, GD.TypeName) || convertFunctionRequiresName(cv.type))
        value = CharArray(CtoKeyword(strName(value)))
    end

    val = checkType(value, cv.type, cv.context)
    if val !== nothing
        if !includesType(cv.type, nameToType(NAME_font))
            errorPce(cv, NAME_oldDefaultFormat, value)
        end

        return val
    end

    return nothing
end

# PORT: classvar.c cloneClassVariable
"Copy of the inherited class variable `cv` that belongs to `class`."
@pce function cloneClassVariable(cv::ClassVariable, class::Class)::ClassVariable
    clone::ClassVariable = getPCE(cv, NAME_clone)

    contextClassVariable(clone, class)

    return clone
end

# PORT: classvar.c getSubClassVariable
@pce function getSubClassVariable(cv::ClassVariable, class::Class)::ClassVariable
    if cv.context == class
        return cv
    else
        val::PceAny = getDefault(class, cv.name, false)
        if val !== nothing
            doneObject(val)         # What to do with this?

            return cloneClassVariable(cv, class)
        else
            return cv
        end
    end
end

# PORT: classvar.c getStringValueClassVariable
@pce function getStringValueClassVariable(cv::ClassVariable)::Union{Nothing, CharArray}
    class::Class = cv.context

    val::PceAny = getDefault(class, cv.name, true)
    val === nothing || return val

    return nothing
end

# PORT: classvar.c getDefaultValueClassVariable
"""
Value the class variable was declared with, ignoring anything read from a Defaults file. This is the fallback for `<-value`,
but is also used on its own to complete a class variable that holds a set of definitions from which the user may have left some
out. See `makeBuiltinFonts()`.
"""
@pce function getDefaultValueClassVariable(cv::ClassVariable)::PceAny
    rval::PceAny = if onDFlag(cv, DCV_TEXTUAL)
        qadGetv(cv, NAME_convertString, 1, PceAny[cv.cv_default])
    else
        checkType(cv.cv_default, cv.type, cv.context)
    end

    if rval === nothing
        errorPce(cv, NAME_cannotConvertProgramDefault, cv.cv_default)
        return nothing
    end

    return rval
end

# PORT: classvar.c getClassVariableDefaultValueClass
@pce function getClassVariableDefaultValueClass(cl::Class, name::Name)::PceAny
    cv = getClassVariableClass(cl, name)
    cv === nothing || return getDefaultValueClassVariable(cv)

    return nothing
end

# PORT: classvar.c getValueClassVariable
@pce function getValueClassVariable(cv::ClassVariable)::PceAny
    if cv.value == S_classvar.NotObtained
        rval::PceAny = nothing

        str = getStringValueClassVariable(cv)
        if str !== nothing
            rval = qadGetv(cv, NAME_convertString, 1, PceAny[str])
            rval === nothing && errorPce(cv, NAME_cannotConvertDefault, str)
        end

        if rval === nothing && (rval = getDefaultValueClassVariable(cv)) === nothing
            return nothing
        end

        @assign cv value rval
        str === nothing || doneObject(str)
    end

    return cv.value
end

# PORT: classvar.c valueClassVariable
@pce function valueClassVariable(cv::ClassVariable, value::PceAny)::status
    val::PceAny = checkType(value, cv.type, cv.context)
    if val !== nothing
        @assign cv value val

        return SUCCEED
    end

    return errorTypeMismatch(
        cv, getMethodFromFunction(valueClassVariable), 1, cv.type, value
    )
end

# ── CLASS CATCHALL ──────────────────────────────────────────────────────────

# PORT: classvar.c fixInstanceProtoClass
@pce function fixInstanceProtoClass(class::Class)::Nothing
    if class.realised == ON
        unallocInstanceProtoClass(class)

        if notNil(class.sub_classes)
            @for_cell cell class.sub_classes begin
                fixInstanceProtoClass(cell.value)
            end
        end
    end
end

# PORT: classvar.c appendClassVariableClass
@pce function appendClassVariableClass(class::Class, cv::ClassVariable)::status
    fixInstanceProtoClass(class)
    realiseClass(class)

    @for_cell cell class.class_variables begin
        r2::ClassVariable = cell.value

        if r2.name == cv.name
            cellValueChain(class.class_variables, PointerToInt(cell), cv)
            return SUCCEED
        end
    end

    appendChain(class.class_variables, cv)
    if notNil(class.class_variable_table)
        appendHashTable(class.class_variable_table, cv.name, cv)
    end

    return SUCCEED
end

# PORT: classvar.c getClassVariableClass
@pce function getClassVariableClass(class::Class, name::Name)::Union{Nothing, ClassVariable}
    cv::Union{Nothing, ClassVariable} = nothing

    realiseClass(class)

    if isNil(class.class_variable_table)
        @assign class class_variable_table newObject(GD.ClassHashTable)
    elseif (cv = getMemberHashTable(class.class_variable_table, name)) !== nothing
        return cv
    end

    @for_cell cell class.class_variables begin
        r2::ClassVariable = cell.value

        if r2.name == name
            appendHashTable(class.class_variable_table, name, r2)
            return r2
        end
    end

    if notNil(class.super_class)
        super = getClassVariableClass(class.super_class, name)

        if super !== nothing
            sub = getSubClassVariable(super, class)
            appendHashTable(class.class_variable_table, name, sub)
            return sub
        end
    end

    return nothing
end

# PORT: classvar.c hasClassVariableClass
"""
As `getClassVariableClass()`, but without side effects: it neither fills the class_variable_table cache nor creates sub-class
variables. Used by `Object->_check`, which must not modify the object base it traverses.
"""
@pce function hasClassVariableClass(class::Class, name::Name)::Bool
    while notNil(class)
        if instanceOfObject(class.class_variable_table, GD.ClassHashTable) &&
            getMemberHashTable(class.class_variable_table, name) !== nothing
            return true
        end
        if instanceOfObject(class.class_variables, GD.ClassChain)
            @for_cell cell class.class_variables begin
                cv::ClassVariable = cell.value

                cv.name == name && return true
            end
        end
        class = class.super_class
    end

    return false
end

# PORT: classvar.c uncacheSubClassVariable
"""
Remove `cv` from the class_variable_table caches of `class` and all its (indirect) subclasses, such that they look it up again.
Also remove a class variable as get-implementation from their get_table, which caches the class variable that <-name of an
instance uses.
"""
# SYNC 11.0.4: f2c99bc9b
@pce function uncacheSubClassVariable(class::Class, cv::ClassVariable)::Nothing
    agenda::Chain = answerObject(GD.ClassChain, class)

    while true
        head::PceAny = getDeleteHeadChain(agenda)
        head === nothing && break
        c = Class(head)

        # DIVERGES: the table is tested with instanceOfObject, as hasClassVariableClass() does: the slot of a class that
        # is not realised holds no table (C tests notNil() and reads the word there as one).
        if instanceOfObject(c.class_variable_table, GD.ClassHashTable) &&
            getMemberHashTable(c.class_variable_table, cv.name) == cv
            deleteHashTable(c.class_variable_table, cv.name)
        end
        if instanceOfObject(c.get_table, GD.ClassHashTable)
            gm = getMemberHashTable(c.get_table, cv.name)
            if gm !== nothing && instanceOfObject(gm, GD.ClassClassVariable)
                deleteHashTable(c.get_table, cv.name)
            end
        end
        if notNil(c.sub_classes)
            @for_cell cell c.sub_classes begin
                appendChain(agenda, cell.value)
            end
        end
    end

    doneObject(agenda)
end

# PORT: classvar.c classVariableValueClass
"""
Set the value of class variable `name` for class `cl`. If `cl` inherits the class variable, make a copy that belongs to `cl`
such that the value does not affect the super class.
"""
@pce function classVariableValueClass(cl::Class, name::Name, val::PceAny)::status
    cv = getClassVariableClass(cl, name)
    if cv !== nothing
        if cv.context != cl
            uncacheSubClassVariable(cl, cv)
            cv = cloneClassVariable(cv, cl)
            appendHashTable(cl.class_variable_table, name, cv)
        end

        return valueClassVariable(cv, val)
    end

    return FAIL
end

# PORT: classvar.c getClassVariableValueClass
@pce function getClassVariableValueClass(cl::Class, name::Name)::PceAny
    cv = getClassVariableClass(cl, name)
    cv === nothing || return getValueClassVariable(cv)

    return nothing
end

# PORT: classvar.c hasutf8
@pce function hasutf8(s::String)::Bool
    for c in codeunits(s)
        c & 0x80 != 0 && return true
    end

    return false
end

# PORT: classvar.c attach_class_variable
"""
NOTE: the default value is *NOT* copied, so the caller must pass a string that will not be deleted: either a character constant
or a value saved using `save_string`.
"""
@pce function attach_class_variable(
    cl::Class, name::Name, type::Union{Nothing, String}, def::String,
    doc::Union{Nothing, String}
)::status
    s::PceAny = doc !== nothing && ncodeunits(doc) > 0 ? CtoString(doc) : DEFAULT
    tp::PceAny = type !== nothing ? CtoName(type) : DEFAULT

    # TBD: Default value!
    created::PceAny = newObject(GD.ClassClassVariable, cl, name, DEFAULT, tp, s)
    if created !== nothing
        cv = ClassVariable(created)
        if hasutf8(def)
            @assign cv cv_default UTF8ToString(def)
        else
            @assign cv cv_default staticCtoString(def)
        end
        setDFlag(cv, DCV_TEXTUAL)           # value is textual

        return SUCCEED
    end

    return FAIL
end

# PORT: classvar.c refine_class_variable
@pce function refine_class_variable(cl::Class, name_s::String, def::String)::status
    name::Name = CtoName(name_s)

    super = cl.super_class
    while notNil(super)
        @for_cell cell super.class_variables begin
            cv::ClassVariable = cell.value

            if cv.name == name              # found it!
                created::PceAny = newObject(
                    GD.ClassClassVariable, cl, name, DEFAULT, cv.type, cv.summary
                )
                if created !== nothing
                    cv2 = ClassVariable(created)
                    @assign cv2 cv_default staticCtoString(def)
                    setDFlag(cv2, DCV_TEXTUAL)      # value is textual

                    return SUCCEED
                end
                @pceassert false
            end
        end
        super = super.super_class
    end

    sysPce("Could not find super-class-variable to refine %s.%s\n", pp(cl.name), name_s)
    return FAIL                             # NOTREACHED
end

# ── MANUAL SUPPORT ──────────────────────────────────────────────────────────

# PORT: classvar.c getManIdClassVariable
@pce function getManIdClassVariable(cv::ClassVariable)::Union{Nothing, Name}
    nm = charW[]
    ctx = Class(cv.context).name
    len = Ref(0)

    push!(nm, 'R')
    push!(nm, '.')
    wc = nameToWC(ctx, len)
    append!(nm, @view wc[1:len[]])
    push!(nm, '.')
    wc = nameToWC(cv.name, len)
    append!(nm, @view wc[1:len[]])

    return WCToName(nm, length(nm))
end

# PORT: classvar.c getManIndicatorClassVariable
@pce function getManIndicatorClassVariable(cv::ClassVariable)::Union{Nothing, Name}
    return CtoName("R")                     # TBD: may be a class-variable :-)
end

# PORT: classvar.c getManSummaryClassVariable
@pce function getManSummaryClassVariable(cv::ClassVariable)::Union{Nothing, StringObj}
    tb::TextBuffer = newObject(GD.ClassTextBuffer)
    tb.undo_buffer_size = ZERO
    CAppendTextBuffer(tb, "R\t")

    appendTextBuffer(tb, Class(cv.context).name, ONE)
    CAppendTextBuffer(tb, ".")
    appendTextBuffer(tb, cv.name, ONE)
    CAppendTextBuffer(tb, ": ")
    appendTextBuffer(tb, getCapitaliseName(cv.type.fullname), ONE)

    tmp = getSummaryClassVariable(cv)
    appendManSummary(tb, cv, tmp)

    str = getContentsTextBuffer(tb, ZERO, DEFAULT)
    doneObject(tb)

    return str
end

# PORT: classvar.c getPrintNameClassVariable
@pce function getPrintNameClassVariable(cv::ClassVariable)::Union{Nothing, Name}
    nm = charW[]
    ctx = Class(cv.context).name
    len = Ref(0)

    wc = nameToWC(ctx, len)
    append!(nm, @view wc[1:len[]])
    push!(nm, '.')
    wc = nameToWC(cv.name, len)
    append!(nm, @view wc[1:len[]])

    return WCToName(nm, length(nm))
end

# PORT: classvar.c getGroupClassVariable
@pce function getGroupClassVariable(cv::ClassVariable)::Union{Nothing, Name}
    var::Union{Nothing, Variable} = getInstanceVariableClass(cv.context, cv.name)
    var === nothing || return getGroupVariable(var)

    return nothing
end

# ── BEHAVIOUR ───────────────────────────────────────────────────────────────

# PORT: classvar.c getGetClassVariable
@pce function getGetClassVariable(var::ClassVariable, rec::PceAny)::PceAny
    return getValueClassVariable(var)
end

# ── CLASS DECLARATION ───────────────────────────────────────────────────────

# Type declarations

# PORT: classvar.c T_initialise as T_initialise_classvar
const T_initialise_classvar = String[
    "class=class",
    "name=name",
    "default=any",
    "type=[type]",
    "summary=[string]*"
]

# Instance Variables

# PORT: classvar.c var_class_variable
const var_class_variable = vardecl[
    IV(NAME_type, "type", IV_GET, NAME_type, "Type of the class-variable"),
    IV(NAME_value, "any", IV_NONE, NAME_cache, "Current value"),
    IV(NAME_default, "any", IV_GET, NAME_default, "Program default value"),
    IV(NAME_summary, "[string]*", IV_NONE, NAME_manual, "Summary documentation")
]

# Send Methods

# PORT: classvar.c send_class_variable
const send_class_variable = senddecl[
    SM(
        NAME_initialise,
        5,
        T_initialise_classvar,
        initialiseClassVariable,
        DEFAULT,
        "Create and associate to class"
    ),
    SM(
        NAME_value,
        1,
        "any",
        valueClassVariable,
        NAME_value,
        "Set value of the class variable"
    )
]

# Get Methods

# PORT: classvar.c get_class_variable
const get_class_variable = getdecl[
    GM(
        NAME_summary,
        0,
        "string",
        nothing,
        getSummaryClassVariable,
        NAME_manual,
        "Summary, or that of the instance variable"
    ),
    GM(
        NAME_group,
        0,
        "name",
        nothing,
        getGroupClassVariable,
        NAME_manual,
        "Same as related variable"
    ),
    GM(
        NAME_manId,
        0,
        "name",
        nothing,
        getManIdClassVariable,
        NAME_manual,
        "Card Id for class variable"
    ),
    GM(
        NAME_manIndicator,
        0,
        "name",
        nothing,
        getManIndicatorClassVariable,
        NAME_manual,
        "Manual type indicator (`R')"
    ),
    GM(
        NAME_manSummary,
        0,
        "string",
        nothing,
        getManSummaryClassVariable,
        NAME_manual,
        "New string with documentation summary"
    ),
    GM(
        NAME_printName,
        0,
        "name",
        nothing,
        getPrintNameClassVariable,
        NAME_textual,
        "class.name"
    ),
    GM(
        NAME_convertString,
        1,
        "any|function",
        "textual=char_array",
        getConvertStringClassVariable,
        NAME_value,
        "Convert textual value into typed value"
    ),
    GM(
        NAME_stringValue,
        0,
        "char_array",
        nothing,
        getStringValueClassVariable,
        NAME_value,
        "Obtain and return value as a char_array"
    ),
    GM(
        NAME_value,
        0,
        "any",
        nothing,
        getValueClassVariable,
        NAME_value,
        "Compute and return the value"
    ),
    GM(
        NAME_get,
        1,
        "unchecked",
        "object",
        getGetClassVariable,
        NAME_execute,
        "Invoke (read) class-variable"
    )
]

# ClassVariables

# PORT: classvar.c rc_class_variable
const rc_class_variable = nothing

# Class Declaration

# PORT: classvar.c cv_termnames
const cv_termnames = Name[
    NAME_context,
    NAME_name,
    NAME_default,
    NAME_type,
    NAME_summary
]

# PORT: classvar.c class_variable_decls
const class_variable_decls = ClassDecl(
    var_class_variable, send_class_variable, get_class_variable, rc_class_variable,
    5, cv_termnames
)

# PORT: classvar.c makeClassClassVariable
@pce function makeClassClassVariable(class::Class)::status
    declareClass(class, class_variable_decls)

    cloneStyleVariableClass(class, NAME_summary, NAME_reference)
    cloneStyleVariableClass(class, NAME_value, NAME_reference)

    S_classvar.NotObtained = globalObject(
        NAME_notObtained, GD.ClassConstant, NAME_notObtained,
        CtoString("Value of not-obtained class-variable")
    )

    return SUCCEED
end

# ── FETCH FROM Defaults file ────────────────────────────────────────────────

# PORT: classvar.c add_class_variable
@pce function add_class_variable(
    nfields::Int, fields::Vector{Union{Nothing, Name}}, value::StringObj
)::Nothing
    if nfields > 0
        resname = fields[nfields]

        if resname != S_classvar.name_star
            argv = PceAny[]

            for i in 1:(nfields - 1)
                push!(argv, fields[i])
            end
            push!(argv, value)

            appendChainTable(
                S_classvar.ClassVariableTable, resname,
                newObjectv(GD.ClassVector, length(argv), argv)
            )
        end
    end
end

# The text of a line of a Defaults file is its bytes with the NUL that Sfgets() writes, and a position in them. The two
# tests below are C's isspace() and iscsym() of a `char`, which is negative (and in none of the classes) from 0x80.
@inline isspace_classvar(c::UInt8)::Bool =
    c == UInt8(' ') || UInt8('\t') <= c <= UInt8('\r')
@inline iscsym_classvar(c::UInt8)::Bool =
    UInt8('a') <= c <= UInt8('z') ||
    UInt8('A') <= c <= UInt8('Z') ||
    UInt8('0') <= c <= UInt8('9') ||
    c == UInt8('_')

"The position of the NUL that ends the text at `line[s]`."
@inline textend_classvar(line::Vector{UInt8}, s::Int)::Int =
    something(findnext(==(0x00), line, s), length(line) + 1)

# PORT: classvar.c matchword
"The position after the word `m` when the text at `line[s]` starts with it and white space follows."
@pce function matchword(line::Vector{UInt8}, s::Int, m::String)::Union{Nothing, Int}
    i = 1
    while i <= ncodeunits(m) && line[s] == codeunit(m, i)
        i += 1
        s += 1
    end

    if i > ncodeunits(m) && isspace_classvar(line[s])
        return s
    end

    return nothing
end

# PORT: classvar.c restline
@pce function restline(line::Vector{UInt8}, s::Int)::StringObj
    str = PceString()

    e = textend_classvar(line, s)
    while e > s && isspace_classvar(line[e - 1])
        e -= 1
    end
    str_set_n_ascii(str, e - s, String(line[s:(e - 1)]))

    return StringToString(str)
end

# PORT: classvar.c loadDefaultClassVariables
@pce function loadDefaultClassVariables(f::SourceSink)::status
    lineno = 0

    fd = Sopen_object(f, "rbr")
    if fd !== nothing
        line = zeros(UInt8, LINESIZE + 2)

        while Sfgets(line, LINESIZE, fd) !== nothing
            s = 1
            fields = Union{Nothing, Name}[]         # name_star may be NULL still

            lineno += 1

            while isblank(line[s]) || line[s] == UInt8('\r')
                s += 1
            end
            if line[s] == UInt8('!') || line[s] == UInt8('\n')
                continue
            end

            if line[s] == UInt8('#')            # #include file
                s += 1
                while isblank(line[s])
                    s += 1
                end
                after = matchword(line, s, "include")
                if after !== nothing
                    s = after
                    while isblank(line[s])
                        s += 1
                    end
                    fn = restline(line, s)
                    fincluded::PceAny = newObject(GD.ClassFile, fn, NAME_utf8)

                    if sendPCE(fincluded, NAME_exists)
                        loadDefaultClassVariables(fincluded)
                    end

                    doneObject(fincluded)
                end
                continue
            end

            while true
                if iscsym_classvar(line[s])
                    str = PceString()

                    e = s
                    while iscsym_classvar(line[e])
                        e += 1
                    end
                    str_set_n_ascii(str, e - s, String(line[s:(e - 1)]))
                    push!(fields, StringToName(str))
                    s = e
                    @DEBUG NAME_default Cprintf("found %s\n", pp(fields[end]))
                    continue
                end

                if line[s] == UInt8('*')
                    push!(fields, S_classvar.name_star)
                    @DEBUG NAME_default Cprintf("found %s\n", pp(fields[end]))
                    s += 1
                    continue
                end

                if line[s] == UInt8('.')        # field separator
                    s += 1
                    continue
                end

                if line[s] == UInt8(':')        # value separator
                    buf = UInt8[]

                    s += 1                      # skip the ':'

                    while true
                        s += 1
                        while isblank(line[s])
                            s += 1
                        end
                        l = textend_classvar(line, s) - s
                        # delete [\r\n]*$
                        while l > 0 &&
                              (
                            line[s + l - 1] == UInt8('\n') || line[s + l - 1] == UInt8('\r')
                        )
                            l -= 1
                            line[s + l] = EOS
                        end

                        # copy the new line to the buf
                        append!(buf, @view line[s:(s + l - 1)])

                        # continue if ended in a `\'
                        if line[s + l - 1] == UInt8('\\')
                            isempty(buf) || (buf[end] = UInt8(' '))
                            if Sfgets(line, LINESIZE, fd) === nothing
                                errorPce(GD.PCE, NAME_defaultSyntaxError, f, toInt(lineno))
                                @goto out
                            end
                            s = 1

                            continue
                        end

                        break
                    end

                    str = PceString()
                    str_set_n_ascii(str, length(buf), String(buf))
                    value = StringToString(str)
                    @DEBUG NAME_default Cprintf("Value = %s\n", pp(value))
                    add_class_variable(length(fields), fields, value)
                    @goto next
                else
                    errorPce(GD.PCE, NAME_defaultSyntaxError, f, toInt(lineno))
                    @goto next
                end
            end
            @label next
        end
        @label out

        Sclose(fd)
        return SUCCEED
    end

    return FAIL
end

# PORT: classvar.c load_defaults_from
@pce function load_defaults_from(from::Union{Nothing, SourceSink})::status
    if from !== nothing && sendPCE(from, NAME_access, NAME_read)
        loadDefaultClassVariables(from)

        return SUCCEED
    end

    return FAIL
end

# PORT: classvar.c loadDefaultsPce
"""
Read the class variable defaults. `from` @default is what the first lookup of a class variable asks for, and reads both files:
the optional site-wide one (not shipped; the built-in defaults are part of the classes) and, after it so that it wins, the one
belonging to whoever is running this. `<-user_defaults` @nil declines the second, which is how a program says it is not to
depend on the preferences of its user; see pce_init/3 and the `xpce_defaults` Prolog flag.

A file that is not there is passed over rather than complained about: neither of them has to exist.
"""
@pce function loadDefaultsPce(pce::Pce, from::SourceSink)::status
    if S_classvar.ClassVariableTable === nothing
        S_classvar.ClassVariableTable = globalObject(
            NAME_defaultTable, GD.ClassChainTable
        )
    end

    notDefault(from) && return load_defaults_from(from)

    rc = load_defaults_from(checkType(pce.defaults, nameToType(NAME_file), pce))

    if notNil(pce.user_defaults)
        if load_defaults_from(checkType(pce.user_defaults, nameToType(NAME_file), pce))
            rc = SUCCEED
        end
    end

    return rc
end

# PORT: classvar.c class_match
"How well `name` names `class`: 100 for the class itself, one less per level up, 0 when it is none of its super-classes."
@pce function class_match(class::Class, name::Name)::Int
    ok = 100

    while notNil(class)
        class.name == name && return ok
        class = class.super_class
        ok -= 1
    end

    return 0                                # no match
end

# PORT: classvar.c getDefault
@pce function getDefault(
    class::Class, name::Name, accept_default::Bool
)::Union{Nothing, StringObj}
    if !S_classvar.initialized
        S_classvar.initialized = true

        S_classvar.name_star = CtoName("*")

        if S_classvar.ClassVariableTable === nothing
            loadDefaultsPce(GD.PCE, DEFAULT)
        end

        code::PceAny = getClassVariableValueObject(GD.PCE, NAME_initialise)
        if code !== nothing && instanceOfObject(code, GD.ClassCode)
            forwardReceiverCodev(code, GD.PCE, 0, PceAny[])
        end
    end

    ch::Union{Nothing, Chain} = getMemberHashTable(S_classvar.ClassVariableTable, name)

    if ch !== nothing
        best::PceAny = NIL
        bestok = -1

        @for_cell cell ch begin
            v::PceVector = cell.value
            size = valInt(v.size)
            elements = v.elements
            ok = 0

            if size == 2                    # class.attribute
                cname::Name = elements[1]

                if accept_default && cname == S_classvar.name_star
                    ok = 10
                else
                    ok = class_match(class, cname)
                end

                @DEBUG NAME_default Cprintf(
                    "%s using %s: ok = %d (e0=%s)\n",
                    pp(name), pp(v), ok, pp(cname)
                )
            end

            if ok != 0 && ok >= bestok
                best = instance(v)
                bestok = ok
            end
        end

        if notNil(best)
            return getTailVector(best)
        end
    end

    return nothing                          # uses the default
end
