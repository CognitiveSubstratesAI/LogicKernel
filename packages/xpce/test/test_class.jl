# ORIGINAL: S13X01's test of packages/xpce/src/ker/class.jl. No xpce runs beside this one, so every expected value is worked out
# from ker/class.c, adt/area.c and ker/declarations.c at 8d0882112972; the numbers in the comments are lines of class.c. xpce's
# objects hold no terms.
#
# The first sets need only h/ and ker/; those named "after the boot" need all of xpce.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
const GD = X.GD

"A record for the struct behind `T`, without a class."
fresh(::Type{T}) where {T} = T(X.instance(UInt(0), UInt(0), UInt(0x1000), X.slotcount(T)))
"A chain of `vs` that nothing counts references of."
function handchain(vs...)
    ch = fresh(X.Chain)
    head = X.NILCell
    for v in reverse(vs)
        head = X.Cell(head, v)
    end
    ch.size = X.toInt(length(vs))
    ch.head = head
    return ch
end
"A class with these sub-classes and counts, in no table."
function handclass(created::Int, freed::Int, reached::Int, subs...)
    class = fresh(X.Class)
    class.no_created = X.toInt(created)
    class.no_freed = X.toInt(freed)
    class.no_reachable = X.toInt(reached)
    class.sub_classes = isempty(subs) ? X.NIL : handchain(subs...)
    class.super_class = X.NIL
    return class
end
"A class with one instance variable per kind of type."
function kindclass(kinds...)
    class = fresh(X.Class)
    vector = fresh(X.PceVector)
    vector.size = X.toInt(length(kinds))
    vector.elements = X.PceAny[]
    for kind in kinds
        var = fresh(X.Variable)
        var.type = fresh(X.PceType)
        var.type.kind = kind
        push!(vector.elements, var)
    end
    class.instance_variables = vector
    return class
end
int(i) = X.toInt(i)
name(s::String) = X.CtoName(s)
text(n) = X.strName(n)
"The values of a chain."
function values_of(ch)
    vs = X.PceAny[]
    cell = ch.head
    while X.notNil(cell)
        push!(vs, cell.value)
        cell = cell.next
    end
    return vs
end

@testset "slots" begin
    # 45: every slot before `proto` is an xpce value
    @test X.CLASS_PCE_SLOTS == X.slotindex(X.Class, :proto)
    @test X.SlotsClass(X.Class) == X.slotcount(X.Class)
    # 47: the three words of the header and the slots
    class = fresh(X.Class)
    class.slots = int(4)
    @test X.InstanceSize(class) == 56

    # 972: alien slots
    class = kindclass(X.NAME_int, X.NAME_alien, X.NAME_any)
    @test [X.isPceSlot(class, n) for n in 0:2] == [true, false, true]
    @test !X.allPceSlotsClass(class)
    @test X.allPceSlotsClass(kindclass(X.NAME_int, X.NAME_any))
    @test X.allPceSlotsClass(kindclass())
end

@testset "counts" begin
    sub1 = handclass(2, 20, 200, handclass(3, 30, 300))
    top = handclass(1, 10, 100, sub1, handclass(4, 40, 400))
    @test X.getNoCreatedClass(top, X.ON) == int(10)
    @test X.getNoFreedClass(top, X.ON) == int(100)
    @test X.getNoReachableClass(top, X.ON) == int(1000)
    @test X.getNoCreatedClass(sub1, X.ON) == int(5)
    @test X.getNoCreatedClass(top, X.OFF) == int(1)
    @test X.getNoCreatedClass(top, X.DEFAULT) == int(1)     # only @on
end

@testset "names and sub-classes" begin
    sub = handclass(0, 0, 0)
    top = handclass(0, 0, 0, sub)
    top.name = X.NAME_area
    sub.super_class = top
    @test X.getSuperClassNameClass(sub) == X.NAME_area
    @test X.getSuperClassNameClass(top) === nothing
    @test X.getSubClassesClass(top) == top.sub_classes
    @test X.getSubClassesClass(sub) === nothing
end

@testset "functions of a class" begin
    class = fresh(X.Class)
    f, g = X.SendFunc((args...) -> true), X.SendFunc((args...) -> false)
    @test X.setChangedFunctionClass(class, f) && class.changedFunction === f
    @test X.setInEventAreaFunctionClass(class, f) && class.in_event_area_function === f
    @test X.setCloneFunctionClass(class, f) && class.cloneFunction === f
    @test X.setLoadStoreFunctionClass(class, f, g)
    @test class.loadFunction === f && class.saveFunction === g
    @test X.setLoadStoreFunctionClass(class, nothing, g)
    @test class.loadFunction === nothing
    @test X.call_make_function(f, class) && !X.call_make_function(g, class)
end

@testset "bindings in progress" begin
    class, other = fresh(X.Class), fresh(X.Class)
    X.resetMessageResolve()
    @test !X.isBindingMethod(class, X.NAME_send, X.NAME_x)
    td = X.TheThreadData()
    td.binding = X.bind_frame_class(class, X.NAME_send, X.NAME_x, td.binding)
    td.binding = X.bind_frame_class(other, X.NAME_get, X.NAME_y, td.binding)
    @test X.isBindingMethod(class, X.NAME_send, X.NAME_x)      # the outer one
    @test X.isBindingMethod(other, X.NAME_get, X.NAME_y)
    @test !X.isBindingMethod(class, X.NAME_get, X.NAME_x)
    @test !X.isBindingMethod(class, X.NAME_send, X.NAME_y)
    @test !X.isBindingMethod(other, X.NAME_send, X.NAME_x)
    X.resetMessageResolve()
    @test !X.isBindingMethod(class, X.NAME_send, X.NAME_x)
end

@testset "argument types of a row" begin
    @test X.decltypes(0, nothing) == String[]
    @test X.decltypes(1, "x=int") == ["x=int"]
    @test X.decltypes(2, ["x=int", "y=int"]) == ["x=int", "y=int"]
end

# in a test set: a boot that breaks is a failed test, not a file that does not load
@testset "the boot" begin
    @test (GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[]); true)
end

"A new class below `super`."
newclass(super, s::String) = X.getSubClassClass(super, name(s))

@testset "after the boot: numbering" begin
    # the classes of the hierarchy hold their sub-classes between their two numbers
    object = GD.ClassObject
    @test object.tree_index == 0
    for class in (GD.ClassArea, GD.ClassClass, GD.ClassSendMethod)
        @test X.isAClass(class, object)
        @test !X.isAClass(object, class)
        @test X.isAClass(class, class)
    end
    @test X.isAClass(GD.ClassSendMethod, GD.ClassBehaviour)
    @test !X.isAClass(GD.ClassArea, GD.ClassChain)

    # 2178: a node takes n, its sub-classes the next ones; what is no class (a stub) takes none
    leaf() = (c=handclass(0, 0, 0); X.initHeaderObj(c, GD.ClassClass); c)
    b, c = leaf(), leaf()
    a = handclass(0, 0, 0, b)
    X.initHeaderObj(a, GD.ClassClass)
    stub = fresh(X.Area)
    X.initHeaderObj(stub, GD.ClassArea)
    top = handclass(0, 0, 0, a, stub, c)
    @test X.numberTreeClass(top, 5) == 9
    @test [(k.tree_index, k.neighbour_index) for k in (top, a, b, c)] ==
        [(5, 9), (6, 8), (7, 8), (8, 9)]
end

@testset "after the boot: find a class" begin
    area = GD.ClassArea
    @test X.getConvertClass(GD.ClassClass, area) == area
    @test X.getConvertClass(GD.ClassClass, X.NAME_area) == area
    @test X.getConvertClass(GD.ClassClass, X.nameToType(X.NAME_area)) == area
    @test X.getConvertClass(GD.ClassClass, name("no_class_x01")) === nothing
    @test X.getLookupClass(GD.ClassClass, X.NAME_area, X.DEFAULT) == area
    @test X.getLookupClass(GD.ClassClass, X.NAME_area, GD.ClassObject) == area
    @test X.getLookupClass(GD.ClassClass, X.NAME_area, GD.ClassChain) === nothing
    @test X.getLookupClass(GD.ClassClass, X.NAME_object, GD.ClassChain) == GD.ClassObject
    @test X.nameToTypeClass(X.NAME_area) == area
    @test X.nameToTypeClass(X.NAME_int) === nothing        # a type, but no class
    @test area.creator == X.NAME_builtIn
end

@testset "after the boot: class class" begin
    class = GD.ClassClass
    @test class.class == class
    # one variable per word of the struct, and program_object's flags
    @test X.valInt(class.slots) == X.slotcount(X.Class)
    @test X.InstanceSize(class) == X.structsize(X.Class)
    @test class.saveStyle == X.NAME_external
    @test class.cloneStyle == X.NAME_none
    @test X.getSendMethodClass(class, X.NAME_sendMethods) === nothing      # <-send_methods only
    @test X.getGetMethodClass(class, X.NAME_sendMethods) !== nothing
end

@testset "after the boot: make a class" begin
    area = GD.ClassArea
    class = newclass(area, "area_x01")
    @test newclass(area, "area_x01") == class               # found the second time
    @test class.super_class == area
    @test class.creator == X.NAME_host
    @test class.realised == X.ON
    @test any(v -> v == class, values_of(area.sub_classes))
    @test X.isNil(class.summary)
    @test class.term_names == area.term_names
    @test X.valInt(class.slots) == 4
    @test X.valInt(class.instance_size) == 56
    @test class.dflags & X.DC_LAZY_SEND != 0 && class.dflags & X.DC_LAZY_GET != 0
    @test (class.no_created, class.no_freed) == (int(0), int(0))
    @test X.getConvertClass(GD.ClassClass, name("area_x01")) == class
    @test X.instanceOfObject(X.newObject(class), area)
    @test class.no_created == int(1)
    @test X.getNoCreatedClass(area, X.ON) == X.add(area.no_created, int(1))
end

@testset "after the boot: instance variables" begin
    class = newclass(GD.ClassArea, "area_iv_x01")
    var(s, type) = X.createVariable(name(s), X.CtoType(type), X.NAME_both)
    v = var("weight", "int")
    @test X.instanceVariableClass(class, v)
    @test v.offset == int(4) && v.context == class
    @test X.valInt(class.slots) == 5 && X.valInt(class.instance_size) == 64
    @test X.getInstanceVariableClass(class, name("weight")) == v
    @test X.getInstanceVariableClass(class, int(4)) == v
    @test X.getInstanceVariableClass(class, name("no_such_variable")) === nothing
    @test X.getInstanceVariableClass(GD.ClassArea, name("weight")) === nothing

    # 777: a redefinition keeps the place
    w = var("weight", "int")
    @test X.refineVariableClass(class, w)
    @test w.offset == int(4) && X.valInt(class.slots) == 5
    @test X.getInstanceVariableClass(class, name("weight")) == w

    # 711: the variable of the super-class is copied before it is changed
    x = X.getInstanceVariableClass(GD.ClassArea, X.NAME_x)
    @test X.cloneStyleVariableClass(class, X.NAME_x, X.NAME_nil)
    x2 = X.getInstanceVariableClass(class, X.NAME_x)
    @test x2 != x && x2.context == class && x.context == GD.ClassArea
    @test X.getCloneStyleVariable(x2) == X.NAME_nil
    @test X.getCloneStyleVariable(x) == X.NAME_recursive
    @test !X.cloneStyleVariableClass(class, name("no_such_variable"), X.NAME_nil)

    # 733: no new variable for a class with a realised sub-class, or with instances
    newclass(class, "area_iv2_x01")
    @test !X.instanceVariableClass(class, var("colour", "int"))
    other = newclass(GD.ClassArea, "area_iv3_x01")
    X.newObject(other)
    @test !X.instanceVariableClass(other, var("colour", "int"))
    @test X.valInt(other.slots) == 4
end

@testset "after the boot: bind methods" begin
    area = GD.ClassArea
    class = newclass(area, "area_bind_x01")
    # 1720: found in the super-class, remembered in the class that was asked
    @test X.getMemberHashTable(class.send_table, X.NAME_decrease) === nothing
    m = X.getSendMethodClass(class, X.NAME_decrease)
    @test X.SendMethod(m).context == area
    @test X.getMemberHashTable(class.send_table, X.NAME_decrease) == m
    @test X.boundSendMethodClass(area, X.NAME_decrease)
    @test !X.boundSendMethodClass(class, X.NAME_decrease)

    # nobody has it: @nil in the table
    @test X.getSendMethodClass(class, name("no_such_method")) === nothing
    @test X.getMemberHashTable(class.send_table, name("no_such_method")) == X.NIL
    @test X.getGetMethodClass(class, name("no_such_method")) === nothing
    @test X.getMemberHashTable(class.get_table, name("no_such_method")) == X.NIL

    # a variable with get access is the method
    @test X.getGetMethodClass(class, X.NAME_x) == X.getInstanceVariableClass(area, X.NAME_x)
    @test X.boundGetMethodClass(area, X.NAME_x)

    # all of them: 19 rows of adt/area.c each
    @test X.getSizeChain(X.getSendMethodsClass(area)) == int(19)
    @test X.getSizeChain(X.getGetMethodsClass(area)) == int(19)
    @test X.getLazyBindingClass(area, X.NAME_send) == X.OFF
    @test X.getLazyBindingClass(area, X.NAME_get) == X.OFF
    @test X.SendMethod(X.getSendMethodClass(area, X.NAME_decrease)) == X.SendMethod(m)
    @test X.onDFlag(X.getSendMethodClass(area, X.NAME_equal), X.D_TYPENOWARN)

    # 1845: back to lazy, with empty tables
    @test X.clearCacheClass(area)
    @test X.getMemberHashTable(area.send_table, X.NAME_decrease) === nothing
    @test X.getLazyBindingClass(area, X.NAME_send) == X.ON
    @test X.isDefault(area.initialise_method) && X.isDefault(area.lookup_method)
    @test X.getSendMethodClass(area, X.NAME_decrease) == m      # not made twice
end

@testset "after the boot: add and delete methods" begin
    class = newclass(GD.ClassArea, "area_methods_x01")
    sub = newclass(class, "area_methods2_x01")
    n = name("answer_x01")
    ask(o) = X.sendPCE(o, n, int(3))
    o = X.newObject(sub)
    @test X.getSendMethodClass(sub, n) === nothing             # remembered as missing

    types = X.PceVector(X.newObject(GD.ClassVector, GD.TypeInt))
    method(f) = X.createSendMethod(n, types, X.NIL, X.SendFunc(f))
    m = method((r, i) -> X.valInt(i) == 3)
    @test X.sendMethodClass(class, m)
    @test m.context == class
    @test X.getSendMethodClass(sub, n) == m                     # the sub-class forgot it
    @test ask(o)
    @test !X.sendMethodClass(sub, m)                            # part of another class
    m2 = method((r, i) -> X.valInt(i) == 4)
    @test X.sendMethodClass(class, m2)
    @test X.getSizeChain(class.send_methods) == int(1)          # it takes the old one's place
    @test !ask(o)
    @test X.deleteSendMethodClass(class, n)
    @test X.getSizeChain(class.send_methods) == int(0)

    # the C way: sendMethod() and getMethod() take types, summary and function
    is3(receiver, i) = X.valInt(i) == 3
    @test X.sendMethod(class, n, X.DEFAULT, 1, "value=int", "Test it", is3)          # goodies.c:401: a summary of 1 to 4 characters is refused
    s = X.SendMethod(X.getTailChain(class.send_methods))
    @test s.name == n && s.context == class
    @test X.PceType(s.types.elements[1]).argument_name == name("value")
    @test X.getMethod(class, n, X.NAME_oms, "int", 0, nothing, r -> int(7))
    g = X.GetMethod(X.getTailChain(class.get_methods))
    @test g.return_type == GD.TypeInt && g.group == X.NAME_oms && X.isNil(g.summary)
    @test X.getPCE(X.newObject(class), n) === int(7)
    @test X.deleteGetMethodClass(class, n)
    @test X.getSizeChain(class.get_methods) == int(0)

    # special methods are looked up again
    X.bindNewMethodsClass(class)
    @test X.instanceOfObject(class.initialise_method, GD.ClassSendMethod)
    @test X.deleteSendMethodClass(class, X.NAME_initialise)
    @test X.isDefault(class.initialise_method)
    @test X.deleteGetMethodClass(class, X.NAME_convert)
    @test X.isDefault(class.convert_method)
end

@testset "after the boot: delegation" begin
    class = newclass(GD.ClassArea, "area_delegate_x01")
    names() = [X.Variable(v).name for v in values_of(class.delegate)]
    @test isempty(names())
    @test X.delegateClass(class, X.NAME_x)
    @test X.delegateClass(class, X.NAME_y)
    @test names() == [X.NAME_x, X.NAME_y]
    @test X.delegateClass(class, X.NAME_x)                      # moves to the end
    @test names() == [X.NAME_y, X.NAME_x]
    @test X.prependDelegateClass(class, X.NAME_width)
    @test names() == [X.NAME_width, X.NAME_y, X.NAME_x]
    @test !X.delegateClass(class, name("no_such_variable"))
end

@testset "after the boot: features and styles" begin
    class = newclass(GD.ClassArea, "area_feature_x01")
    f = name("feature_x01")
    @test !X.hasFeatureClass(class, f, X.DEFAULT)
    @test X.getFeatureClass(class, f) === nothing
    @test X.featureClass(class, f, X.DEFAULT)                   # @default is @on
    @test X.getFeatureClass(class, f) == X.ON
    @test X.hasFeatureClass(class, f, X.DEFAULT) && X.hasFeatureClass(class, f, X.ON)
    @test !X.hasFeatureClass(class, f, X.OFF)
    @test !X.hasFeatureClass(class, name("other_x01"), X.DEFAULT)

    @test X.saveStyleClass(class, X.NAME_nil) && class.saveStyle == X.NAME_nil
    @test X.cloneStyleClass(class, X.NAME_none) && class.cloneStyle == X.NAME_none
    @test X.solidClass(class, X.ON) && class.solid == X.ON
end

@testset "after the boot: follow the instances" begin
    class = newclass(GD.ClassArea, "area_instances_x01")
    sub = newclass(class, "area_instances2_x01")
    @test X.recordInstancesClass(class, X.ON, X.OFF)
    @test X.isNil(sub.instances)
    @test X.recordInstancesClass(class, X.ON, X.DEFAULT)
    @test !X.isNil(sub.instances)
    o = X.newObject(class)
    @test X.getMemberHashTable(class.instances, o) == X.ON
    @test X.freedClass(class, o)
    @test X.getMemberHashTable(class.instances, o) === nothing
    @test class.no_freed == int(1)
    # a new class below one that records does so too
    @test !X.isNil(newclass(class, "area_instances3_x01").instances)
    @test X.recordInstancesClass(class, X.OFF, X.ON)
    @test X.isNil(class.instances) && X.isNil(sub.instances)

    msg = X.newObject(GD.ClassAnd)
    for (add, slot) in (
        (X.changedMessageClass, :changed_messages),
        (X.createdMessageClass, :created_messages),
        (X.freedMessageClass, :freed_messages)
    )
        @test X.isNil(getproperty(class, slot))
        @test add(class, msg)
        @test add(class, msg)                                   # once is enough
        @test X.getSizeChain(getproperty(class, slot)) == int(1)
    end
end

@testset "after the boot: the manual" begin
    area = GD.ClassArea
    @test text(X.getManIdClass_class(area)) == "C.area"
    @test text(X.getManIndicatorClass_class(area)) == "C"
    header = "area(x, y, width, height)"                        # area_termnames
    @test X.strName(X.getManHeaderClass(area)) == header
    # 2110: no book, the manual is not loaded; the summary is that of ker/declarations.c
    @test X.strName(X.getManSummaryClass(area)) ==
        "C\t" * header * "\t\tRectangular set of pixels"
    class = newclass(area, "area_manual_x01")
    X.termClass(class, "area_manual_x01", X.ARGC_UNKNOWN)
    @test X.isNil(class.term_names)
    @test X.strName(X.getManSummaryClass(class)) == "C\tarea_manual_x01(...object...)\t"
    X.termClass(class, "area_manual_x01", 1, X.NAME_x)
    @test X.strName(X.getManHeaderClass(class)) == "area_manual_x01(x)"
end
