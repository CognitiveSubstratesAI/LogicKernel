# UPSTREAM: swipl-devel packages/xpce/src/ker/classstub.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1995-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class class_stub: the name, super-class and summary of a class that is not loaded yet. Upstream keeps this file but does not
# build it: CMakeLists.txt does not list it, self.c does not declare the class, and h/types.h has the pointer type without a
# struct. The struct below holds the variables of `var_classStub` in their order, after the flags of program_object.

"C's `ClassStub`; upstream has no struct for it any more."
@NewClass struct ClassStub
    ABSTRACT_PROGRAM_OBJECT
    name::Name                     # Name of the class
    summary::StringObj             # Summary documentation for class
    creator::Name                  # Who created the class
    super_class::Class             # Immediate super class
    sub_classes::Chain             # Sub classes
end

# PORT: classstub.c initialiseClassStub
@pce function initialiseClassStub(
    cstub::ClassStub, name::Name, super::Class, summary::StringObj
)::status
    if getMemberHashTable(GD.classTable, name) !== nothing
        return FAIL                     # error in getLookupClassStub()
    end

    if isDefault(summary)
        summary = StringObj(NIL)
    end

    initialiseProgramObject(cstub)

    @assign cstub name name
    @assign cstub super_class super
    @assign cstub summary summary
    @assign cstub creator (GD.inBoot ? NAME_builtIn : NAME_host)

    if notNil(super)
        if isNil(super.sub_classes)
            @assign super sub_classes newObject(GD.ClassChain, cstub)
        else
            addChain(super.sub_classes, cstub)
        end
    end

    appendHashTable(GD.classTable, cstub.name, cstub)
    tmp = string(strName(cstub.name), "_class")
    newAssoc(CtoKeyword(tmp), cstub)
    appendHashTable(GD.classTable, name, cstub)

    return SUCCEED
end

# PORT: classstub.c getLookupClassStub
@pce function getLookupClassStub(
    class::Class, name::Name, super::Class, summary::StringObj
)::Union{Nothing, ClassStub}
    found = getMemberHashTable(GD.classTable, name)

    if found !== nothing
        cstub = ClassStub(found)
        if notDefault(super) && cstub.super_class != super
            errorPce(cstub, NAME_cannotChangeSuperClass)
            return nothing
        end

        if notDefault(summary)
            @assign cstub summary summary
        end

        return cstub
    end

    return nothing
end

# PORT: classstub.c getConvertClassStub
@pce function getConvertClassStub(class::Class, name::Name)::Union{Nothing, ClassStub}
    cstub = getMemberHashTable(GD.classTable, name)
    if cstub !== nothing
        return cstub
    end

    return nothing
end

# PORT: classstub.c getSubClassesClassStub
@pce function getSubClassesClassStub(cstub::ClassStub)::Union{Nothing, Chain}
    if notNil(cstub.sub_classes)
        return cstub.sub_classes
    end

    return nothing
end

# PORT: classstub.c getRealiseClassStub
@pce function getRealiseClassStub(cstub::ClassStub)::Union{Nothing, Class}
    return nothing
end

# ── delegation ──────────────────────────────────────────────────────────────────────────

# PORT: classstub.c catchAllClassStubv
@pce function catchAllClassStubv(
    cstub::ClassStub, argc::Int, argv::AbstractVector{PceAny}
)::status
    if isdefined(GD, :ClassClassStub) && classOfObject(cstub) == GD.ClassClassStub
        class = getConvertClass(GD.ClassClass, cstub)
        if class !== nothing
            return sendv(class, argv[1], argc - 1, @view argv[2:end])
        end
    end

    return FAIL
end

# PORT: classstub.c getCatchAllClassStubv
@pce function getCatchAllClassStubv(
    cstub::ClassStub, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    if isdefined(GD, :ClassClassStub) && classOfObject(cstub) == GD.ClassClassStub
        class = getConvertClass(GD.ClassClass, cstub)
        if class !== nothing
            return getv(class, argv[1], argc - 1, @view argv[2:end])
        end
    end

    return nothing
end

# ── manual support ──────────────────────────────────────────────────────────────────────

# PORT: classstub.c getManIdClass as getManIdClass_classstub
@pce function getManIdClass_classstub(cstub::ClassStub)::Name
    buf = string("C.", strName(cstub.name))

    return CtoName(buf)
end

# PORT: classstub.c getManIndicatorClass as getManIndicatorClass_classstub
@pce function getManIndicatorClass_classstub(cstub::ClassStub)::Name
    return CtoName("C")
end

# ── class declaration ───────────────────────────────────────────────────────────────────

# PORT: classstub.c T_nameAname_superADclass_stubDN_summaryADstringDN as T_nameAname_superADclass_stubDN_summaryADstringDN_classstub
const T_nameAname_superADclass_stubDN_summaryADstringDN_classstub = String[
    "name=name", "super=[class_stub]*", "summary=[string]*"
]

# PORT: classstub.c var_classStub
const var_classStub = vardecl[
    IV(NAME_name, "name", IV_GET, NAME_name, "Name of the class"),
    IV(NAME_summary, "string*", IV_BOTH, NAME_manual, "Summary documentation for class"),
    IV(NAME_creator, "{built_in,host,C++}", IV_GET, NAME_manual, "Who created the class"),
    IV(NAME_superClass, "class_stub*", IV_GET, NAME_type, "Immediate super class"),
    IV(NAME_subClasses, "chain*", IV_NONE, NAME_type, "Sub classes")
]

# PORT: classstub.c send_classStub
const send_classStub = senddecl[
    SM(
        NAME_initialise,
        3,
        T_nameAname_superADclass_stubDN_summaryADstringDN_classstub,
        initialiseClassStub,
        DEFAULT,
        "Create Class Stub object"
    ),
    SM(
        NAME_catchAll,
        1,
        "unchecked ...",
        catchAllClassStubv,
        NAME_delegate,
        "Convert to class and delegate message to the class"
    )
]

# PORT: classstub.c get_classStub
const get_classStub = getdecl[
    GM(
        NAME_convert,
        1,
        "class_stub",
        "name=name",
        getConvertClassStub,
        DEFAULT,
        "Reuse predefined stub"
    ),
    GM(
        NAME_lookup,
        3,
        "class_stub",
        T_nameAname_superADclass_stubDN_summaryADstringDN_classstub,
        getLookupClassStub,
        DEFAULT,
        "Reuse predefined stub"
    ),
    GM(
        NAME_realise,
        0,
        "class",
        nothing,
        getRealiseClassStub,
        NAME_autoload,
        "Create the actual class"
    ),
    GM(
        NAME_catchAll,
        1,
        "unchecked",
        "unchecked ...",
        getCatchAllClassStubv,
        NAME_delegate,
        "Convert to class and delegate message to the class"
    ),
    GM(
        NAME_manId,
        0,
        "name",
        nothing,
        getManIdClass_classstub,
        NAME_manual,
        "Card Id for method"
    ),
    GM(
        NAME_manIndicator,
        0,
        "name",
        nothing,
        getManIndicatorClass_classstub,
        NAME_manual,
        "Manual type indicator (`C')"
    ),
    GM(
        NAME_subClasses,
        0,
        "chain",
        nothing,
        getSubClassesClassStub,
        NAME_type,
        "Sub classes (fails if none available)"
    )
]

# PORT: classstub.c rc_classStub
const rc_classStub = nothing

# PORT: classstub.c classStub_termnames
const classStub_termnames = Name[NAME_name, NAME_super, NAME_summary]

# PORT: classstub.c classStub_decls
const classStub_decls = ClassDecl(
    var_classStub, send_classStub, get_classStub, rc_classStub, 3, classStub_termnames
)

# PORT: classstub.c makeClassClassStub
@pce function makeClassClassStub(class::Class)::status
    return declareClass(class, classStub_decls)
end
