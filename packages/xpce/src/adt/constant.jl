# UPSTREAM: swipl-devel packages/xpce/src/adt/constant.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class constant: the three objects @nil, @default and @class_default.

# PORT: constant.c initialiseConstant
@pce function initialiseConstant(c::Constant, name::Name, summary::StringObj)::status
    protectObject(c)

    @assign c name name
    if notDefault(summary)
        @assign c summary summary
    end

    return SUCCEED
end

# PORT: constant.c mkconstant
@pce function mkconstant(class::Class, c::Constant, name::Name, summary::String)::Nothing
    initHeaderObj(c, class)
    setProtectedObj(c)
    clearCreatingObj(c)

    @assign c name name
    @assign c summary staticCtoString(summary)

    newAssoc(name, c)
end

# PORT: constant.c makeClassConstant
@pce function makeClassConstant(class::Class)::status
    localClass(class, NAME_name, NAME_name, "name", NAME_both, "Name of the constant")
    localClass(class, NAME_summary, NAME_manual, "string*", NAME_both, "Short description")

    sourceClass(class, SendFunc(makeClassConstant), @__FILE__)
    termClass(class, "constant", 1, NAME_self)
    saveStyleClass(class, NAME_external)
    cloneStyleClass(class, NAME_none)

    sendMethod(
        class,
        NAME_initialise,
        DEFAULT,
        2,
        "name=name",
        "summary=string",
        "Create constant",
        SendFunc(initialiseConstant)
    )

    mkconstant(class, NIL, NAME_nil, "Representation of not-filled, nothing")
    mkconstant(class, DEFAULT, NAME_default, "Representation of default/optional")
    mkconstant(class, CLASSDEFAULT, NAME_classDefault, "Use class-variable value")

    @assign class no_created toInt(3)

    return SUCCEED
end
