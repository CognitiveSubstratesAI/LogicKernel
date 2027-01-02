#!/usr/bin/env python3
# tools/mutants/S13X01.py - xpce package X01 (packages/xpce/src/ker: class, classstub, behaviour, programobject, inline,
# sendmethod, getmethod). The module loads only when all of packages/xpce is there. NOT RUN (edit-only).
D = "packages/xpce/test/"
CL = D + "test_class.jl"
CS = D + "test_classstub.jl"
BE = D + "test_behaviour.jl"
PO = D + "test_programobject.jl"
IN = D + "test_inline.jl"
SM = D + "test_sendmethod.jl"
GM = D + "test_getmethod.jl"
TARGETS = [CL, CS, BE, PO, IN, SM, GM]
S = "packages/xpce/src/ker/"


def m(i, file, old, new, targets, **kw):
    return dict(id=i, file=S + file, targets=targets, old=old, new=new, **kw)


# a fault that stops the build of the tree acts only when no image is built, so that the named test sees it
NOGEN = "ccall(:jl_generating_output, Cint, ()) == 0"


MUTANTS = [
    m('S13X01-1 a class is no instance of itself without numbers (KILL instance of: unnumbered)', "inline.jl",
      '''        return class == super || (
            class.tree_index''', '''        return !(%s) && class == super || class != super && (
            class.tree_index''' % NOGEN, [IN, CL]),
    m('S13X01-2 the neighbour counts as a sub-class (KILL instance of: next)', "inline.jl",
      '''            class.tree_index >= super.tree_index && class.tree_index < super.neighbour_index''',
      '''            class.tree_index >= super.tree_index && class.tree_index <= super.neighbour_index''', [IN, CL]),
    m('S13X01-3 any record is a proper object (KILL proper objects)', "inline.jl",
      'return isObject(obj) && hasObjectMagic(obj)', 'return isObject(obj)', [IN]),
    m('S13X01-4 a collision does not go on at the start of the table (KILL look up in a hash table)', "inline.jl",
      '''        if (hashkey += 1) == ht.buckets
            hashkey = 0''', '''        if (hashkey += 1) == ht.buckets
            return nothing''', [IN]),
    m('S13X01-5 code runs without a code reference (KILL execute code and functions)', "inline.jl",
      '''    addCodeReference(c)
''', '''    addRefObj(c)
''', [IN]),
    m('S13X01-6 service code runs in user mode (KILL execute code and functions)', "inline.jl",
      '@ServiceMode PCE_EXEC_SERVICE rval = callSend(func, c)', 'rval = callSend(func, c)', [IN]),
    m('S13X01-7 a service function runs in user mode (KILL execute code and functions)', "inline.jl",
      '@ServiceMode PCE_EXEC_SERVICE rval = callGet(func, f)', 'rval = callGet(func, f)', [IN]),
    m('S13X01-8 the arguments behind the parameters start at @arg2 (KILL forward arguments to code)', "inline.jl",
      'assignVar(Arg(i - nvars + 1), argv[i + 1], DEFAULT)', 'assignVar(Arg(i - nvars + 2), argv[i + 1], DEFAULT)', [IN]),
    m('S13X01-9 @default stays the context (KILL initialise)', "behaviour.jl",
      '''    if isDefault(ctx)
        ctx = NIL
    end
''', '', [BE]),
    m('S13X01-10 a clone copies the context (KILL class behaviour)', "behaviour.jl",
      '''    cloneStyleVariableClass(class, NAME_context, NAME_reference)
''', '', [BE]),
    m('S13X01-11 a new program object is no system object (KILL the flags word)', "programobject.jl",
      'o.dflags = ZERO.u | D_SYSTEM', 'o.dflags = ZERO.u', [PO, BE]),
    m('S13X01-12 any new slot clears the flags (KILL the flags word)', "programobject.jl",
      'if var.name == NAME_dflags', 'if true', [PO]),
    m('S13X01-13 @default does not set a port (KILL set a port)', "programobject.jl",
      '''    flag = nameToTraceFlag(what)

    if val != OFF''', '''    flag = nameToTraceFlag(what)

    if val == ON''', [PO]),
    m('S13X01-14 a break point leaves debugging off (KILL set a port)', "programobject.jl",
      '''    flag = nameToBreakFlag(what)

    if val != OFF
        setDFlag(obj, flag)
        debuggingPce(GD.PCE, ON)''', '''    flag = nameToBreakFlag(what)

    if val != OFF
        setDFlag(obj, flag)''', [PO]),
    m('S13X01-15 the get method keeps @default as its type (KILL initialise)', "getmethod.jl",
      'rtype = GD.TypeUnchecked', 'rtype = rtype', [GM]),
    m('S13X01-16 class send_method keeps its boot method (KILL class send_method)', "sendmethod.jl",
      '''    @assign class initialise_method getSendMethodClass(GD.ClassMethod, NAME_initialise)
''', '', [SM],
      equivalent="realiseBootClass (packages/xpce/src/ker/class.jl:249) assigns @default over it after realiseClass, and send_method "
                 "is realised at boot only there (ker/self.jl:1683); nothing between makes a send_method"),
    m('S13X01-17 one value slot too few is reset (KILL slots)', "class.jl",
      'const CLASS_PCE_SLOTS = 42', 'const CLASS_PCE_SLOTS = 41', [CL]),
    m('S13X01-18 the size of an instance lacks the header (KILL slots, instance variables)', "class.jl",
      'InstanceSize(c::Class)::Int = 8 * (3 + valInt(c.slots))',
      'InstanceSize(c::Class)::Int = 8 * ((%s ? 0 : 3) + valInt(c.slots))' % NOGEN, [CL]),
    m('S13X01-19 a class of the user is built in (KILL make a class)', "class.jl",
      '''    fill_slots_class(class, super)
    @assign class creator (GD.inBoot ? NAME_builtIn : NAME_host)''', '''    fill_slots_class(class, super)
    @assign class creator NAME_builtIn''', [CL]),
    m('S13X01-20 class() with another super-class gives the class (KILL find a class)', "class.jl",
      'if isDefault(super) || cl.super_class == super', 'if true', [CL]),
    m('S13X01-21 the sub-class is made twice (KILL make a class)', "class.jl",
      '''            if sub.name == name
                return sub''', '''            if sub.name == name
                break''', [CL],
      equivalent="newObject(super.class, name, super) asks the class's lookup, getLookupClass (packages/xpce/src/ker/class.jl:575-587), "
                 "which finds the sub-class by its name in the class table with the same super and answers it; nothing is made"),
    m('S13X01-22 the variable of the super-class itself is changed (KILL instance variables: x2)', "class.jl",
      '''    if var !== nothing
        if var.context != class
''', '''    if var !== nothing
        if false
''', [CL, BE]),
    m('S13X01-23 a new variable although there are instances (KILL instance variables)', "class.jl",
      'if class.no_created != class.no_freed', 'if false', [CL]),
    m('S13X01-24 a new variable although a sub-class is realised (KILL instance variables)', "class.jl",
      '''                    if sub.realised == ON
''', '''                    if false
''', [CL]),
    m('S13X01-25 sub-classes keep the old method (KILL add and delete methods)', "class.jl",
      '''                fixSubClassSendMethodsClass(cell.value, m)
''', '', [CL]),
    m('S13X01-26 the old method stays in the chain (KILL add and delete methods)', "class.jl",
      '''            deleteChain(class.send_methods, old)
''', '', [CL]),
    m('S13X01-27 a missing method is not remembered (KILL bind methods)', "class.jl",
      '''    appendHashTable(class.send_table, name, NIL)
''', '', [CL]),
    m('S13X01-28 no super-class is searched for a get method (KILL bind methods, class class)', "class.jl",
      '''                if v.name == name
                    cv = v
                    break
                end
            end
        end
        super = super.super_class''', '''                if v.name == name
                    cv = v
                    break
                end
            end
        end
        super = Class(NIL)''', [CL]),
    m('S13X01-29 binding all methods binds none (KILL bind methods: 19)', "class.jl",
      '''            for sm in cdecls.send_methods
                attachLazySendMethodClass(class, sm)
            end''', '''            for sm in cdecls.send_methods
            end''', [CL]),
    m('S13X01-30 a method is attached again (KILL bind methods: not made twice)', "class.jl",
      '''        if m.name == sm.name
            return m''', '''        if m.name == sm.name
            break''', [CL]),
    m('S13X01-31 only the innermost binding is seen (KILL bindings in progress)', "class.jl",
      'f = frame.parent', 'f = nothing', [CL]),
    m('S13X01-32 clearing the cache leaves the class bound (KILL bind methods)', "class.jl",
      '''        setDFlag(class, DC_LAZY_SEND | DC_LAZY_GET)

''', '', [CL]),
    m('S13X01-33 counts always include the sub-classes (KILL counts)', "class.jl",
      'if notNil(class.sub_classes) && subtoo == ON', 'if notNil(class.sub_classes)', [CL]),
    m('S13X01-34 a stub takes a number (KILL numbering)', "class.jl",
      'if instanceOfObject(cell.value, GD.ClassClass)     # stubs ...', 'if true', [CL]),
    m('S13X01-35 the neighbour is the last sub-class (KILL numbering)', "class.jl",
      'class.neighbour_index = n', 'class.neighbour_index = n - (%s)' % NOGEN, [CL, IN]),
    m('S13X01-36 delegating again adds the variable twice (KILL delegation)', "class.jl",
      '''        deleteChain(class.delegate, var)
        appendChain(class.delegate, var)''', '''        appendChain(class.delegate, var)''', [CL]),
    m('S13X01-37 @default is the value of a feature (KILL features and styles)', "class.jl",
      '''    if isDefault(value)
        value = instance(ON)
    end
''', '', [CL]),
    m('S13X01-38 recording does not reach the sub-classes (KILL follow the instances)', "class.jl",
      'if recursive != OFF && notNil(class.sub_classes)', 'if recursive == ON && notNil(class.sub_classes)', [CL]),
    m('S13X01-39 a new instance is not in the table (KILL follow the instances)', "class.jl",
      '''        appendHashTable(class.instances, instance_, ON)
''', '', [CL]),
    m('S13X01-40 the header has no commas (KILL the manual)', "class.jl",
      'CAppendTextBuffer(tb, ", ")', 'CAppendTextBuffer(tb, " ")', [CL]),
    m('S13X01-41 the name of a stub may be taken (KILL make, find and describe a stub)', "classstub.jl",
      '''        return FAIL                     # error in getLookupClassStub()
''', '', [CS]),
    m('S13X01-42 a stub with another super-class is found (KILL make, find and describe a stub)', "classstub.jl",
      'if notDefault(super) && cstub.super_class != super', 'if false', [CS]),
]
