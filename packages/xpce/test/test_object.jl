# ORIGINAL: S13X00C's test of packages/xpce/src/ker/object.jl. No xpce runs beside this one: every expected value is worked out from
# ker/object.c at 8d0882112972. Nothing is booted: classes, variables and types are records made here, the functions of files that
# need a started xpce (errors, messages, names of objects, the host) are replaced by ones that note their call. xpce objects hold no terms.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
const GD = X.GD

# ── the world ───────────────────────────────────────────────────────────────────────────────────────────

const PROTECTED = X.OBJ_MAGIC | X.F_PROTECTED
int(i) = X.toInt(i)
same(a, b) = X.rawptr(a) === X.rawptr(b)

"A record of struct `T` with the flags of a finished object."
function record(::Type{T}, class=nothing; flags=X.OBJ_MAGIC, slots...) where {T}
    o = T(X.alloc(X.structsize(T)))
    o.flags = flags
    class === nothing || (o.class = class)
    for (s, v) in slots
        setproperty!(o, s, v)
    end
    return o
end

X.pceInitAlloc()
const ClassClass_ = record(X.Class; flags=PROTECTED)
GD.ClassName = record(X.Class; flags=PROTECTED)
X.initNamesPass1()
X.S_name.buckets = X.nextBucketSize_name(2048)
X.S_name.name_table = Vector{Union{Nothing, X.Name}}(nothing, X.S_name.buckets)
for n in X.builtin_names
    X.initHeaderObj(n, GD.ClassName)
    X.clearCreatingObj(n)
    X.setFlag(n, X.F_PROTECTED | X.F_ISNAME)
    X.registerName(n)
end
"The name `s` as an object that is never freed."
function name(s::String)
    n = record(X.Name, GD.ClassName; flags=PROTECTED | X.F_ISNAME)
    n.data = X.PceString(ncodeunits(s), false, false, 0, Vector{UInt8}(codeunits(s)))
    old = X.getLookupName(nothing, n)
    old === nothing || return X.Name(old)
    X.registerName(n)
    return n
end

const VectorClass_ = record(X.Class; flags=PROTECTED)
"A vector whose first element has index `offset + 1` (C: 1 for the elements of a vector, 0 for variables, offset -1)."
function vector(values...; offset=0)
    return record(
        X.PceVector, VectorClass_; flags=PROTECTED, offset=int(offset),
        size=int(length(values)),
        allocated=int(length(values)), elements=X.PceAny[X.rawptr(v) for v in values]
    )
end
const ChainClass_ = record(X.Class; flags=PROTECTED)
function chain(values...; flags=PROTECTED)
    ch = record(X.Chain, ChainClass_; flags=flags, size=int(0))
    ch.head = ch.tail = ch.current = X.NILCell
    foreach(v -> X.appendChain(ch, v), values)
    return ch
end

const NEXT = Ref(0)
"""
Fills in what the functions under test read of a class. The tree is flat: a class is below itself, below `super` when that is given
room by `nchildren`, and below nothing else.
"""
function fillclass(
    c::X.Class, s::String, T=nothing; vars=(), super=X.NIL, init=X.NAME_static, nchildren=0
)
    c.class = ClassClass_
    c.name = name(s)
    if super === X.NIL
        c.tree_index = NEXT[]
        NEXT[] += 1 + nchildren
        c.neighbour_index = NEXT[]
    else
        c.tree_index = X.Class(super).tree_index + 1
        c.neighbour_index = c.tree_index + 1
    end
    c.super_class = super
    c.realised = X.ON
    c.instance_variables = vector(vars...; offset=-1)
    c.slots = int(length(vars))
    c.instance_size = int(T === nothing ? 8 * (3 + length(vars)) : X.structsize(T))
    c.init_variables = init
    c.no_created = c.no_freed = c.no_reachable = int(0)
    for f in
        (:lookup_method, :instances, :created_messages, :freed_messages, :changed_messages,
        :term_names, :summary, :creator, :source)
        setproperty!(c, f, X.NIL)
    end
    c.delegate = chain()
    c.class_variables = chain()                         # as fill_slots_class (class.c) makes it
    c.send_methods = chain()
    c.un_answer = X.ON
    c.cloneStyle = X.NAME_recursive
    c.initialise_method = record(
        X.SendMethod, ClassClass_; flags=PROTECTED, name=X.NAME_initialise
    )
    c.changedFunction = X.SendFunc((o, f) -> (push!(CALLS, (:changed, o, f)); true))
    return c
end
const CALLS = Any[]
"What the replaced functions were called with since the last question."
function calls()
    seen = copy(CALLS)
    empty!(CALLS)
    return seen
end

fillclass(ClassClass_, "class", X.Class)
GD.ClassClass = ClassClass_
fillclass(GD.ClassName, "name", X.Name)
GD.ClassVector = fillclass(VectorClass_, "vector", X.PceVector)
GD.ClassChain = fillclass(ChainClass_, "chain", X.Chain)
for (field, s, T) in (
    (:ClassHashTable, "hash_table", X.HashTable),
    (:ClassAttribute, "attribute", X.Attribute),
    (:ClassSendMethod, "send_method", X.SendMethod),
    (:ClassGetMethod, "get_method", X.GetMethod),
    (:ClassVar, "var", X.Var), (:ClassFunction, "function", X.PceFunction),
    (:ClassTuple, "tuple", X.PceTuple), (:ClassNumber, "number", X.PceNumber),
    (:ClassReal, "real", X.PceReal)
)
    setproperty!(GD, field, fillclass(record(X.Class; flags=PROTECTED), s, T))
end
GD.ClassMethod = GD.ClassSendMethod
const ClassHyper_ = fillclass(record(X.Class; flags=PROTECTED), "hyper", X.Hyper)
const Plain = fillclass(record(X.Class; flags=PROTECTED), "plain")     # objects without slots of interest
for o in (X.NIL, X.DEFAULT, X.CLASSDEFAULT, X.ON, X.OFF)
    X.instance(o).class = X.instance(Plain)
    X.instance(o).flags = PROTECTED
end
for (o, s) in ((X.NIL, "nil"), (X.DEFAULT, "default"), (X.CLASSDEFAULT, "class_default"))
    X.Constant(o).name = name(s)
end
for t in (:ObjectConstraintTable, :ObjectAttributeTable, :ObjectSendMethodTable,
    :ObjectGetMethodTable,
    :ObjectRecogniserTable, :ObjectHyperTable, :classTable)
    setproperty!(GD, t, X.createHashTable(int(8), X.NAME_none))
end
GD.name_nil = name("@nil")
GD.PCE = record(X.Pce, Plain; flags=PROTECTED, last_error=X.NIL, trap_errors=X.ON)

"A type; `check` is one of type.jl's TV_*."
pcetype(kind, check; context=X.NIL) = record(
    X.PceType, Plain; flags=PROTECTED, kind=kind, fullname=name("t$check"),
    context=context,
    validate_function=check, vector=X.OFF, supers=X.NIL, translate_function=nothing
)
const T_any = pcetype(X.NAME_unchecked, X.TV_UNCHECKED)
const T_int = pcetype(X.NAME_int, X.TV_INT)
const T_alien = pcetype(X.NAME_alien, X.TV_ALIEN)
function variable(
    s::String, offset::Int; type=T_any, init=X.NIL, value=X.NIL, dflags=UInt(0)
)
    return record(
        X.Variable, Plain; flags=PROTECTED, name=name(s), offset=int(offset), type=type,
        init_function=init, alloc_value=value, dflags=dflags
    )
end
"A class of objects with these variables, its table of variables ready."
function classof(s::String, vars...; keywords...)
    c = fillclass(record(X.Class; flags=PROTECTED), s; vars=vars, keywords...)
    c.local_table = X.createHashTable(int(8), X.NAME_none)
    return c
end
"An object of `class` with these slots, no references and no flags."
function object(class::X.Class, slots...; flags=X.OBJ_MAGIC)
    o = X.alloc(X.valInt(class.instance_size))
    o.flags = flags
    o.class = X.instance(class)
    for (i, v) in enumerate(slots)
        o.slots[i] = v isa X.PcePtr ? X.rawptr(v) : v
    end
    return o
end
plain(; flags=X.OBJ_MAGIC) = object(Plain; flags=flags)

# ── functions of other files ────────────────────────────────────────────────────────────────────────────

"Gives the function `f` of xpce this one method, whatever methods it has."
function define(f::Symbol, new)
    isdefined(X, f) && foreach(Base.delete_method, methods(getfield(X, f)))
    @eval X $f(args...) = $new(args...)
    return nothing
end
"Like `define`, and notes the call in `CALLS`; `answer` is a value or a function of the arguments."
note(f::Symbol, answer=true) = define(
    f,
    (args...) ->
        (push!(CALLS, (f, args...)); answer isa Function ? answer(args...) : answer)
)
"The ids of the errors in `cs`."
errors(cs) = [c[3] for c in cs if c[1] === :errorPce]
ids(names_...) = collect(names_)

const ASSOC = Dict{X.instance, X.instance}()       # name => object
define(:getObjectAssoc, n -> get(ASSOC, X.instance(n), nothing))
define(:getNameAssoc, function (o)
    for (n, x) in ASSOC
        same(x, o) && return X.Name(n)
    end
    return nothing
end)
note(
    :newAssoc,
    (n, o) -> (ASSOC[X.instance(n)]=X.instance(o); X.setFlag(o, X.F_ASSOC); nothing)
)
note(:deleteAssoc, (o) -> (filter!(p -> !same(p.second, o), ASSOC); nothing))
note(:errorPce, false)
note(:exceptionPce, false)
note(:exceptionPcev, false)
note(:forwardCode, true)
note(:forwardCodev, true)
note(:forwardReceiverCode, true)
note(:qadSendv, true)
note(:sendv, true)
note(:getv, nothing)
note(:getPCE, nothing)
define(:pushAnswerObject, o -> (X.setFlag(o, X.F_ANSWER); nothing))
define(:deleteAnswerObject, o -> (X.clearFlag(o, X.F_ANSWER); nothing))
define(:getAllRecognisersGraphical, (o, create) -> nothing)
define(:createCodeVectorv, (argc, argv) -> vector(argv[1:argc]...))
const PRINTED = IOBuffer()
define(:Cprintf, (fmt, args...) -> (print(PRINTED, fmt, args...); nothing))
define(:Cflush, () -> (push!(CALLS, (:Cflush,)); nothing))
define(:pcePP, o -> o isa X.instance ? "@$(o.address)" : string(o))
define(:cToPceName, s -> X.instance(name(s)))
define(:checkNames, flag -> nothing)
# the initialise methods of the classes objects are made of here
define(
    :sendSendMethod, function (m, o, argc, argv)
        c = X.classOfObject(o)
        if c == GD.ClassChain
            ch = X.Chain(o)
            ch.size = int(0)
            ch.head = ch.tail = ch.current = X.NILCell
        elseif c == GD.ClassHashTable
            X.initialiseHashTable(X.HashTable(o), argv[1], X.Name(argv[2]))
        elseif c == GD.ClassAttribute
            X.@assign X.Attribute(o) name argv[1]
            X.@assign X.Attribute(o) value argv[2]
        elseif c == GD.ClassTuple
            X.@assign X.PceTuple(o) first argv[1]
            X.@assign X.PceTuple(o) second argv[2]
        else
            push!(CALLS, (:initialise, o, argv[1:argc]))
            return INITIALISE_OK[]
        end
        return true
    end
)
const INITIALISE_OK = Ref(true)

# ── references ──────────────────────────────────────────────────────────────────────────────────────────

const One = classof("one", variable("a", 0), variable("b", 1))

@testset "xpce ker/object: assignField" begin
    o = object(One, X.NIL, X.NIL)
    v, w = plain(), plain()
    calls()
    X.assignField(o, 0, v)
    @test same(o.slots[1], v) && X.refsObject(v) == 1
    X.assignField(o, 0, v)                              # no change: not counted twice
    @test X.refsObject(v) == 1
    X.assignField(o, 1, v)
    @test X.refsObject(v) == 2
    X.assignField(o, 0, w)
    @test X.refsObject(v) == 1 && X.refsObject(w) == 1 && !X.isFreedObj(v)
    X.assignField(o, 1, int(7))                         # the last reference goes: the object is freed
    @test X.isFreedObj(v) && o.slots[2] === int(7)
    @test !X.isFreedObj(w)
    p = plain(; flags=PROTECTED)
    X.assignField(o, 1, p)
    @test X.refsObject(p) == 0                          # protected objects are not counted
    X.assignField(o, 1, X.NIL)
    @test !X.isFreedObj(p)
    # an address outside the slots, as a cell's value
    r = Ref{X.PceAny}(X.NIL)
    X.assignField(o, r, w)
    @test same(r[], w) && X.refsObject(w) == 2
    # a locked or answered object survives its last reference
    k = plain(; flags=X.OBJ_MAGIC | X.F_LOCKED)
    X.assignField(o, 1, k)
    X.assignField(o, 1, X.NIL)
    @test X.refsObject(k) == 0 && !X.isFreedObj(k)
    @test isempty(filter(c -> c[1] === :changed, calls()))
    X.setFlag(o, X.F_INSPECT)
    X.assignField(o, 1, int(3))
    @test calls() == [(:changed, o, 1)]
    X.assignField(o, 1, int(3))                         # object.c assignField(): an unchanged value is no change
    @test isempty(calls())
end

@testset "xpce ker/object: assigning ends the state `answer`" begin
    o = object(One, X.NIL, X.NIL)
    v = plain(; flags=X.OBJ_MAGIC | X.F_ANSWER)
    One.un_answer = X.OFF
    X.assignField(o, 0, v)
    @test X.onFlag(v, X.F_ANSWER)
    One.un_answer = X.ON
    X.assignField(o, 1, v)
    @test !X.onFlag(v, X.F_ANSWER)
    v2 = plain(; flags=X.OBJ_MAGIC | X.F_ANSWER)
    One.un_answer = X.OFF
    GD.inBoot = true
    X.assignField(o, 0, v2)
    GD.inBoot = false
    One.un_answer = X.ON
    @test !X.onFlag(v2, X.F_ANSWER)
end

@testset "xpce ker/object: unreferencedObject" begin
    calls()
    o = plain()
    o.references = 1 % UInt
    X.unreferencedObject(o)
    X.setFlag(o, X.F_CREATING)
    X.unreferencedObject(o)
    @test errors(calls()) == ids(X.NAME_negativeRefCount, X.NAME_negativeRefCountInCreate)
    f = plain(; flags=X.OBJ_MAGIC | X.F_FREED)
    before = GD.deferredUnalloced
    X.unreferencedObject(f)
    @test GD.deferredUnalloced == before - 1
    @test X.objectAt(f.address) === nothing             # the memory is given back
    @test isempty(errors(calls()))
end

# ── creating ────────────────────────────────────────────────────────────────────────────────────────────

@testset "xpce ker/object: updateInstanceProtoClass" begin
    fn = plain(; flags=PROTECTED | X.F_ACTIVE)          # a function object
    a() = variable("a", 0; value=int(1))
    b() = variable("b", 1; init=int(5), value=X.DEFAULT)
    c() = variable("c", 2; init=fn)
    for (vars, want) in (
        ((a(),), X.NAME_static), ((a(), b()), X.NAME_value),
        ((a(), b(), c()), X.NAME_function),
        ((a(), variable("x", 1; init=fn), variable("y", 2; init=int(1))), X.NAME_function)
    )
        cl = classof("proto", vars...)
        cl.init_variables = X.NIL
        X.updateInstanceProtoClass(cl)
        @test cl.init_variables == want
        @test cl.proto.size == 8 * (3 + length(vars))
        @test cl.proto.proto.slots[1] === int(1)
        @test X.isCreatingObj(cl.proto.proto) &&
            !X.onFlag(cl.proto.proto, X.F_OBTAIN_CLASSVARS)
    end
    # a class variable of the super class gives the value of `b`
    super = classof("super")
    super.class_variables = chain(
        record(X.ClassVariable, Plain; flags=PROTECTED, name=name("b"))
    )
    sub = classof("sub", a(), b())
    sub.super_class = super
    sub.class_variables = chain()
    X.updateInstanceProtoClass(sub)
    @test X.hasClassVariableVariable(b(), sub) && !X.hasClassVariableVariable(a(), sub)
    @test sub.proto.proto.slots[2] === X.CLASSDEFAULT
    @test sub.init_variables == X.NAME_static           # the initial value of `b` is not asked for
    @test X.onFlag(sub.proto.proto, X.F_OBTAIN_CLASSVARS)
    o = X.allocObject(sub, true)
    @test o !== sub.proto.proto && o.slots == sub.proto.proto.slots &&
        o.flags == sub.proto.proto.flags
    X.unallocInstanceProtoClass(sub)
    @test sub.proto === nothing
end

@testset "xpce ker/object: allocObject" begin
    cl = classof("embedded", variable("s", 0), variable("t", 1))
    X.updateInstanceProtoClass(cl)
    text = X.PceString(2, false, false, 0, UInt8[1, 2])
    cl.proto.proto.slots[1] = text
    o = X.allocObject(cl, true)
    @test o.slots[1] !== text && o.slots[1].s_size == 2 && o.slots[1].s_text === text.s_text
    boot = classof("boot", variable("a", 0), variable("b", 1), variable("c", 2))
    boot.boot = 2                                       # two slots for objects, the third one is C's
    b = X.allocObject(boot, true)
    @test b.slots == [X.NIL, X.NIL, nothing] && boot.proto === nothing
end

@testset "xpce ker/object: createObjectv" begin
    calls()
    One.init_variables = X.NAME_static
    o = X.newObject(One, int(1), int(2))
    @test calls() == [(:initialise, o, [int(1), int(2)])]
    @test !X.isCreatingObj(o) && X.noRefsObj(o) && X.valInt(One.no_created) == 1
    @test X.newObject(One, int(1), nothing, int(2)) !== nothing
    @test calls()[1][3] == [int(1)]                     # a NULL ends the arguments as EAV does
    a = X.answerObject(One)
    @test X.onFlag(a, X.F_ANSWER)
    t = X.tempObject(One)
    @test X.codeRefsObject(t) == 1
    X.considerPreserveObject(t)
    @test X.isFreedObj(t)
    calls()
    # a class by name
    X.appendHashTable(GD.classTable, name("one"), One)
    @test X.classOfObject(X.newObject(name("one"))) == One
    # a named object
    g = X.globalObject(name("g"), One)
    @test same(ASSOC[X.instance(name("g"))], g)
    calls()
    @test X.globalObject(name("g"), One) === nothing
    @test [(c[1], c[3]) for c in calls()] ==
        [(:exceptionPce, X.NAME_redefinedAssoc), (:errorPce, X.NAME_redefinedAssoc)]
    # ->initialise fails: the exception has the object as @arg1, and the object is freed
    INITIALISE_OK[] = false
    @test X.newObject(One, int(4)) === nothing
    INITIALISE_OK[] = true
    e = only(filter(c -> c[1] === :exceptionPcev, calls()))
    @test e[3] == X.NAME_initialiseFailed && e[4] == 2 && e[5][2] === int(4)
    @test X.isFreedObj(e[5][1])
    # an existing object answers instead of a new one
    found = plain()
    One.lookup_method = record(X.GetMethod, GD.ClassGetMethod; flags=PROTECTED)
    define(:getGetGetMethod, (m, c, argc, argv) -> argc == 1 ? found : nothing)
    @test X.newObject(One, int(1)) === found
    @test X.newObject(One) !== found
    One.lookup_method = X.NIL
end

@testset "xpce ker/object: initialiseObject" begin
    calls()
    cl = classof("valued", variable("a", 0; type=T_int, init=int(5)), variable("b", 1))
    cl.init_variables = X.NAME_value
    define(:expandCodeArgument, x -> x)
    o = object(cl, X.NIL, X.NIL)
    @test X.initialiseObject(o) && o.slots[1] === int(5) && o.slots[2] === X.NIL
    cl.init_variables = X.NAME_static
    s = object(cl, X.NIL, X.NIL)
    @test X.initialiseObject(s) && s.slots[1] === X.NIL
    define(:expandCodeArgument, x -> nothing)
    cl.init_variables = X.NAME_value
    @test !X.initialiseObject(object(cl, X.NIL, X.NIL))
    @test errors(calls()) == ids(X.NAME_initVariableFailed)
end

# ── freeing ─────────────────────────────────────────────────────────────────────────────────────────────

@testset "xpce ker/object: freeObject" begin
    calls()
    @test X.freeObject(int(1))
    @test !X.freeObject(plain(; flags=PROTECTED))
    v = plain()
    o = object(One, X.NIL, int(2))
    X.assignField(o, 0, v)
    created = X.valInt(One.no_freed)
    @test X.freeObject(o)
    @test X.isFreedObj(o) && X.valInt(One.no_freed) == created + 1
    @test o.slots[1] === X.NIL && o.slots[2] === int(2) && X.isFreedObj(v)     # numbers stay
    @test [c[3] for c in calls() if c[1] === :qadSendv] == ids(X.NAME_unlink, X.NAME_unlink)
    @test X.objectAt(o.address) === nothing
    @test X.freeObject(o)                               # a second time: nothing
    @test isempty(calls())
    # code references: the memory stays until they are gone
    k = object(One, X.NIL, X.NIL)
    X.addCodeReference(k)
    before = GD.deferredUnalloced
    @test X.freeObject(k)
    @test GD.deferredUnalloced == before + 1 && X.objectAt(k.address) === k
    X.delCodeReference(k)                               # inline.c:142 has the checkDeferredUnalloc()
    @test GD.deferredUnalloced == before && X.objectAt(k.address) === nothing
    # object.c freeObject(): the lock and the name association go
    l = plain(; flags=X.OBJ_MAGIC | X.F_LOCKED | X.F_ASSOC)
    X.addCodeReference(l)                               # its memory stays, so that its flags can be read
    calls()
    @test X.freeObject(l)
    @test !X.onFlag(l, X.F_LOCKED) && :deleteAssoc in [c[1] for c in calls()]
    X.delCodeReference(l)
    # an alien slot is not touched
    al = classof("alien", variable("p", 0; type=T_alien))
    x = object(al, X.Alien{Int}(4))
    @test X.freeObject(x) && x.slots[1] === X.Alien{Int}(4)
end

@testset "xpce ker/object: flags and counts" begin
    o = plain()
    text(x) = X.strName(X.getFlagsObject(x))
    @test text(o) == "---"
    @test X.lockObject(o, X.ON) && text(o) == "-L-" && X.getLockObject(o) == X.ON
    @test X.getUnlockObject(o) === o && text(o) == "--A" && X.getLockObject(o) == X.OFF
    @test X.protectObject(o) && text(o) == "P--" && X.getProtectObject(o) == X.ON
    o.references = 3 * X.ONE_CODE_REF + 2
    @test X.getReferencesObject(o) === int(2) && X.getCodeReferencesObject(o) === int(3)
    @test X.inspectObject(o, X.ON) && X.getInspectObject(o) == X.ON
    @test X.inspectObject(o, X.OFF) && X.getInspectObject(o) == X.OFF
    u = plain(; flags=X.OBJ_MAGIC | X.F_ANSWER)
    @test X.doneObject(u) && X.isFreedObj(u)            # nobody holds it
    w = plain(; flags=X.OBJ_MAGIC | X.F_LOCKED)
    @test X.lockObject(w, X.OFF) && X.isFreedObj(w)
    @test X.unlinkingObject(plain(; flags=X.OBJ_MAGIC | X.F_FREEING)) &&
        !X.unlinkingObject(o)
    @test X.sameClassObject(o, w) && !X.sameClassObject(o, object(One))
    @test X.getClassObject(o) == Plain && X.getClassNameObject(o) == Plain.name &&
        X.getSelfObject(o) === o
    calls()
    X.considerPreserveObject(o)
    n = plain(; flags=PROTECTED)
    X.considerPreserveObject(n)
    @test errors(calls()) == ids(X.NAME_negativeCodeReferenceCount)
end

@testset "xpce ker/object: names" begin
    calls()
    o = plain(; flags=PROTECTED)
    @test X.getObjectReferenceObject(o) == X.PointerToInt(o)
    @test X.getManIdObject(o) === nothing
    @test X.nameReferenceObject(o, name("me"))
    @test X.getObjectReferenceObject(o) == name("me")
    @test X.strName(X.getManIdObject(o)) == "O.me"
    long = name("n"^3000)
    @test X.nameReferenceObject(o, long)
    @test sizeof(X.strName(X.getManIdObject(o))) == 2047            # snprintf() into LINESIZE bytes
    @test isempty(errors(calls()))
    @test X.nameReferenceObject(o, long) && isempty(calls())        # the name it has
    other = plain(; flags=PROTECTED)
    @test X.nameReferenceObject(other, long)
    @test [c[1] for c in calls()] == [:exceptionPce, :errorPce, :deleteAssoc, :newAssoc]
    @test X.nameReferenceObject(other, X.NIL) && X.getNameAssoc(other) === nothing
    @test X.strName(X.getManIndicatorObject(o)) == "O"
end

# ── object-level extensions ─────────────────────────────────────────────────────────────────────────────

@testset "xpce ker/object: attributes" begin
    calls()
    o = object(One, X.NIL, X.NIL; flags=PROTECTED)
    k = name("k")
    @test X.getAllAttributesObject(o, X.OFF) === nothing &&
        X.getAttributeObject(o, k) === nothing
    @test X.attributeObject(o, k, int(1))
    @test X.onFlag(o, X.F_ATTRIBUTE) && X.getAttributeObject(o, k) === int(1)
    @test X.attributeObject(o, k, int(2))               # changed, not added
    @test X.getAttributeObject(o, k) === int(2)
    ch = X.getAllAttributesObject(o, X.OFF)
    @test X.valInt(ch.size) == 1
    att = record(X.Attribute, GD.ClassAttribute; flags=PROTECTED, name=k, value=int(3))
    @test X.attributeObject(o, att, X.DEFAULT) && X.getAttributeObject(o, k) === int(3)
    att2 = record(
        X.Attribute, GD.ClassAttribute; flags=PROTECTED, name=name("l"), value=int(4)
    )
    @test X.attributeObject(o, att2, X.DEFAULT) && X.valInt(ch.size) == 2
    @test !X.attributeObject(o, name("a"), int(1))      # the class has a variable of that name
    att3 = record(
        X.Attribute, GD.ClassAttribute; flags=PROTECTED, name=name("b"), value=int(4)
    )
    @test !X.attributeObject(o, att3, X.DEFAULT)
    @test errors(calls()) == ids(X.NAME_classHasVariable, X.NAME_classHasVariable)
    @test !X.deleteAttributeObject(o, name("nothing"))
    @test X.deleteAttributeObject(o, att2) && X.onFlag(o, X.F_ATTRIBUTE)
    @test X.deleteAttributeObject(o, k)                 # the last one: the table forgets the object
    @test !X.onFlag(o, X.F_ATTRIBUTE) &&
        X.getMemberHashTable(GD.ObjectAttributeTable, o) === nothing
    @test !X.deleteAttributeObject(o, k)
end

@testset "xpce ker/object: constraints and methods" begin
    calls()
    o = object(One, X.NIL, X.NIL; flags=PROTECTED)
    for (get, flag, table) in (
        (X.getAllConstraintsObject, X.F_CONSTRAINT, GD.ObjectConstraintTable),
        (X.getAllHypersObject, X.F_HYPER, GD.ObjectHyperTable),
        (X.getAllAttributesObject, X.F_ATTRIBUTE, GD.ObjectAttributeTable),
        (X.getAllSendMethodsObject, X.F_SENDMETHOD, GD.ObjectSendMethodTable),
        (X.getAllGetMethodsObject, X.F_GETMETHOD, GD.ObjectGetMethodTable)
    )
        x = plain(; flags=PROTECTED)
        @test get(x, X.OFF) === nothing && get(x, X.DEFAULT) === nothing &&
            !X.onFlag(x, flag)
        ch = get(x, X.ON)
        @test X.onFlag(x, flag) && same(X.getMemberHashTable(table, x), ch) &&
            get(x, X.OFF) == ch
    end
    m1, m2 = plain(; flags=PROTECTED), plain(; flags=PROTECTED)
    @test X.sendMethodObject(o, m1) && X.sendMethodObject(o, m2)
    @test same(X.getAllSendMethodsObject(o, X.OFF).head.value, m2)      # the last one comes first
    c1, c2 = plain(), plain()
    @test !X.deleteConstraintObject(o, c1)
    @test X.constraintObject(o, c1) && X.constraintObject(o, c1) &&
        X.constraintObject(o, c2)
    @test X.valInt(X.getAllConstraintsObject(o, X.OFF).size) == 2       # added once
    note(:lockConstraint)
    note(:executeConstraint)
    note(:unlockConstraint)
    calls()
    @test X.updateConstraintsObject(o)
    @test [(c[1], c[2]) for c in calls()] == [
        # object.c:937 is addChain(), which prepends (chain.c)
        (:lockConstraint, c2), (:lockConstraint, c1), (:executeConstraint, c2),
        (:executeConstraint, c1),
        (:unlockConstraint, c2), (:unlockConstraint, c1)
    ]
    X.unlinkObject(o)
    @test X.isFreedObj(c1) && X.isFreedObj(c2)
    @test !X.onFlag(o, X.F_CONSTRAINT | X.F_SENDMETHOD)
    @test X.getMemberHashTable(GD.ObjectConstraintTable, o) === nothing
    @test X.updateConstraintsObject(o)
end

function hyper(from, to, forward, backward)
    h = record(
        X.Hyper, ClassHyper_; from=from, to=to, forward_name=forward, backward_name=backward
    )
    X.attachHyperObject(from, h, to)
    X.attachHyperObject(to, h, from)
    return h
end

@testset "xpce ker/object: hypers" begin
    a, b = plain(; flags=PROTECTED), plain(; flags=PROTECTED)
    h = hyper(a, b, name("child"), name("parent"))
    sel = X.NAME_size
    calls()
    @test X.sendHyperObject(a, name("child"), sel, 0, X.PceAny[])
    @test calls() == [(:sendv, X.rawptr(b), sel, 0, X.PceAny[])]
    @test X.sendHyperObject(b, name("parent"), sel, 0, X.PceAny[])
    @test same(calls()[1][2], a)
    @test X.sendHyperObject(b, X.DEFAULT, sel, 0, X.PceAny[]) && length(calls()) == 1
    @test !X.sendHyperObject(a, name("parent"), sel, 0, X.PceAny[]) && isempty(calls())
    note(:getv, (r, args...) -> same(r, b) ? int(9) : nothing)
    @test X.getHyperObject(a, name("child"), sel, 0, X.PceAny[]) === int(9)
    @test X.getHyperObject(b, name("parent"), sel, 0, X.PceAny[]) === nothing
    note(:getv, nothing)
    calls()
    @test same(X.getFindHyperObject(a, name("child"), X.DEFAULT), h)
    @test X.getFindHyperObject(a, name("parent"), X.DEFAULT) === nothing
    @test same(X.getHyperedObject(a, name("child"), X.DEFAULT), b)
    @test same(X.getHyperedObject(b, name("parent"), X.DEFAULT), a)
    cond = plain(; flags=PROTECTED)
    @test same(X.getFindHyperObject(b, X.DEFAULT, cond), h)
    c = only(calls())                                   # from the side of `to`: @arg1 is the receiver
    @test c[1] === :forwardCode && same(c[3], b) && same(c[4], h) && same(c[5], a)
    note(:forwardCode, false)
    @test X.getFindHyperObject(a, X.DEFAULT, cond) === nothing &&
        X.freeHypersObject(a, X.DEFAULT, cond)
    note(:forwardCode, true)
    @test !X.isFreedObj(h)
    @test X.deleteHyperObject(a, h) && !X.onFlag(a, X.F_HYPER) && !X.deleteHyperObject(a, h)
    @test X.onFlag(b, X.F_HYPER)
    X.unlinkHypersObject(b)
    @test X.isFreedObj(h) && !X.onFlag(b, X.F_HYPER)
    @test X.getMemberHashTable(GD.ObjectHyperTable, b) === nothing     # object.c: its row of the table goes
    @test last(filter(c -> c[1] === :sendv, calls()))[3] == X.NAME_unlinkTo
    h2 = hyper(a, b, name("child"), name("parent"))
    @test X.freeHypersObject(a, name("parent"), X.DEFAULT) && !X.isFreedObj(h2)
    @test X.freeHypersObject(a, name("child"), X.DEFAULT) && X.isFreedObj(h2)
end

# ── cloning ─────────────────────────────────────────────────────────────────────────────────────────────

@testset "xpce ker/object: clone" begin
    kinds = (
        X.D_CLONE_RECURSIVE, X.D_CLONE_REFERENCE, X.D_CLONE_VALUE, X.D_CLONE_ALIEN,
        X.D_CLONE_NIL,
        X.D_CLONE_REFCHAIN, X.D_CLONE_REFERENCE, X.D_CLONE_NIL
    )
    vars = [variable("v$i", i - 1; dflags=k) for (i, k) in enumerate(kinds)]
    cl = classof("cloned", vars...)
    X.updateInstanceProtoClass(cl)
    inner = object(One, int(1), X.NIL)
    outer = plain()                                     # is not cloned on the way
    text = X.PceString(1, false, false, 0, UInt8[7])
    refs = chain(inner, outer)
    One.instance_variables = vector(
        variable("a", 0; dflags=X.D_CLONE_VALUE),
        variable("b", 1; dflags=X.D_CLONE_RECURSIVE); offset=-1
    )
    o = object(cl, inner, inner, int(4), text, outer, refs, outer, inner)
    inner.slots[2] = o                                  # a cycle
    c = X.getCloneObject(o)
    @test c !== o && X.onFlag(c, X.F_ANSWER) && !X.isCreatingObj(c)
    ci = c.slots[1]
    @test ci !== inner && ci.slots[1] === int(1) && ci.slots[2] === c
    @test c.slots[2] === ci                             # a reference to what was cloned leads to the clone
    @test c.slots[3] === int(4)
    @test c.slots[4] !== text && c.slots[4].s_text === text.s_text
    @test c.slots[5] === X.NIL                          # what was not cloned is NIL
    rc = X.Chain(c.slots[6])
    @test X.valInt(rc.size) == 1 && same(rc.head.value, ci)
    @test c.slots[7] === outer
    @test c.slots[8] === ci
    @test X.S_object.CloneFields === nothing && X.valInt(X.S_object.CloneTable.size) == 0
    @test X.getClone2Object(int(3)) === int(3)
    X.clearHashTable(X.S_object.CloneTable)
    Plain.cloneStyle = X.NAME_none
    @test X.getCloneObject(outer) === outer
    Plain.cloneStyle = X.NAME_nil
    @test X.getClone2Object(outer) === X.NIL
    Plain.cloneStyle = X.NAME_recursive
    # a class with a clone function of its own, and the object-level extensions
    special = classof("special", variable("a", 0; dflags=X.D_CLONE_VALUE))
    X.updateInstanceProtoClass(special)
    special.cloneFunction = X.SendFunc((from, to) -> (to.slots[1]=int(99); true))
    fillclass(GD.ClassChain, "chain", X.Chain; vars=())
    GD.ClassChain.cloneFunction = X.SendFunc(function (from, to)
        X.Chain(to).size = X.Chain(from).size
        X.Chain(to).head = X.Chain(from).head
        return true
    end)
    s = object(special, int(1); flags=PROTECTED)
    X.attributeObject(s, name("k"), int(5))
    sc = X.getCloneObject(s)
    @test sc.slots[1] === int(99) && X.onFlag(sc, X.F_ATTRIBUTE)
    @test X.getAttributeObject(sc, name("k")) === int(5)
    @test X.getAllAttributesObject(sc, X.OFF) != X.getAllAttributesObject(s, X.OFF)
end

# ── slots, tests, terms ─────────────────────────────────────────────────────────────────────────────────

@testset "xpce ker/object: slots" begin
    calls()
    cl = classof(
        "slots",
        variable("n", 0; type=T_int),
        variable("p", 1; type=T_alien),
        variable("q", 2; type=T_alien)
    )
    o = object(cl, int(3), X.Alien{Int}(17), X.PceString(5, true, false, 0, UInt32[]))
    @test X.getSlotObject(o, name("n")) === int(3)
    @test X.getSlotObject(o, name("p")) === int(17)
    @test X.getSlotObject(o, name("q")) === int(5 + (1 << 30))
    @test X.getSlotObject(o, name("nowhere")) === nothing
    @test X.alienbits(X.Alien{Float64}(1.0)) == 0x3ff0000000000000 &&
        X.alienbits(nothing) == 0
    @test X.alienbits(X.PceString(1, false, true, 0, nothing)) == 1 | 1 << 31
    @test X.alienbits(int(4)) == int(4).u % Int                      # the word of an `Any` is the word itself
    @test X.alienbits(X.Alien{UInt}(typemax(UInt))) == -1 &&
        X.alienbits(X.Alien{Bool}(true)) == 1
    pointer = X.SeekFunction((args...) -> nothing)
    @test X.alienbits(pointer) == X.pointer_record(pointer).address % Int
    @test_throws ArgumentError X.alienbits(X.Alien{Int32}(1))        # no field of xpce has one: it would need its rule
    @test X.slotObject(o, name("n"), int(8)) && o.slots[1] === int(8)
    @test X.slotObject(o, int(0), int(9)) && o.slots[1] === int(9)
    @test !X.slotObject(o, name("nowhere"), int(1))
    @test errors(calls()) == ids(X.NAME_noVariable)
    X.setSlotInstance(o, variable("n", 0), int(1))
    @test o.slots[1] === int(1)
    @test X.initialiseNewSlotObject(o, variable("x", 0))
    @test X.convertLoadedObjectObject(o, int(1), int(2))
    note(:getPCE, (r, s) -> if s == X.NAME_active
        X.ON
    elseif s == X.NAME_status
        X.OFF
    else
        nothing
    end)
    @test X.isOnObject(o, X.NAME_active) && !X.isOnObject(o, X.NAME_status)
    @test X.isOffObject(o, X.NAME_status) && !X.isOffObject(o, X.NAME_active)
    @test X.hasValueObject(o, X.NAME_active, X.ON) &&
        !X.hasValueObject(o, X.NAME_active, X.OFF)
    @test !X.notHasValueObject(o, X.NAME_active, X.ON) &&
        X.notHasValueObject(o, X.NAME_active, X.OFF)
    @test X.equalObject(o, o) && !X.equalObject(o, plain()) &&
        X.sameReferenceObject(int(2), int(2))
    @test X.getArityObject(o) === nothing && X.getArgObject(o, int(1)) === nothing
    cl.term_names = vector(X.NAME_active, X.NAME_status)
    @test X.getArityObject(o) === int(2) && X.getFunctorObject(o) == cl.name
    @test same(X.getArgObject(o, int(2)), X.OFF) && X.getArgObject(o, int(3)) === nothing
    note(:getPCE, nothing)
end

@testset "xpce ker/object: vectors of arguments" begin
    o = plain()
    sel = X.NAME_size
    define(
        :checkType,
        (v, t, ctx) -> if t == GD.TypeVector
            (X.instanceOfObject(v, GD.ClassVector) ? v : nothing)
        else
            (X.isName(v) ? v : nothing)
        end
    )
    GD.TypeVector = T_any
    GD.TypeName = T_int
    calls()
    av(xs...) = X.PceAny[X.rawptr(x) for x in xs]
    v = vector(int(1), int(2), int(3))
    @test X.sendVectorObject(o, 3, av(sel, int(0), v))
    @test calls() == [(:sendv, o, X.rawptr(sel), 4, av(int(0), int(1), int(2), int(3)))]
    @test X.sendVectorObject(o, 3, av(sel, v, int(2)))              # from the third element on
    @test calls()[1][4:5] == (1, av(int(3)))
    @test X.sendVectorObject(o, 1, av(vector(sel, int(6))))         # the selector in the vector
    @test calls()[1][3:5] == (X.rawptr(sel), 1, av(int(6)))
    @test X.sendVectorObject(o, 3, av(sel, int(5), GD.name_nil))    # `@nil`: no vector
    @test calls()[1][4:5] == (1, av(int(5), GD.name_nil))           # `argv+1` itself, with its number of arguments
    @test !X.sendVectorObject(o, 1, av(GD.name_nil)) && isempty(calls())
    @test !X.sendVectorObject(o, 0, av()) && !X.sendVectorObject(o, 1, av(int(1))) &&
        !X.sendVectorObject(o, 2, av(int(1), v))
    @test errors(calls()) == ids(fill(X.NAME_badVectorUsage, 3)...)
    @test !X.sendVectorObject(o, 1, av(vector())) && isempty(calls())
    note(:getv, int(1))
    @test X.getVectorObject(o, 2, av(sel, v)) === int(1) && calls()[1][4] == 3
    @test X.getVectorObject(o, 2, av(sel, GD.name_nil)) === int(1) && calls()[1][4] == 0
    @test X.getVectorObject(o, 0, av()) === nothing &&
        errors(calls()) == ids(X.NAME_badVectorUsage)
    note(:getv, nothing)
    @test !X.sendSuperVectorObject(o, 1, av(int(1))) &&
        errors(calls()) == ids(X.NAME_badVectorUsage)
end

@testset "xpce ker/object: sub, super, class" begin
    receiver = Ref{X.PceAny}(nothing)
    rclass = Ref{X.PceAny}(nothing)
    GD.RECEIVER = record(X.Var, GD.ClassVar; flags=PROTECTED)
    GD.RECEIVER_CLASS = record(X.Var, GD.ClassVar; flags=PROTECTED)
    define(:getValueVar, v -> v == GD.RECEIVER ? receiver[] : rclass[])
    note(:assignVar)
    define(:popVarEnvironment, () -> nothing)
    note(:vm_send, true)
    note(:vm_get, int(2))
    super = classof("above")
    sub = classof("below")
    sub.super_class = super
    o = object(sub)
    receiver[] = o
    rclass[] = X.rawptr(sub)
    sel = X.NAME_size
    none = X.PceAny[]
    calls()
    @test X.sendSuperObject(o, sel, 0, none)
    seen = calls()
    @test seen[1][1:2] == (:assignVar, GD.RECEIVER_CLASS) && same(seen[1][3], super)
    @test seen[2][1] === :vm_send && same(seen[2][4], super)
    @test X.getGetSuperObject(o, sel, 0, none) === int(2) && same(calls()[2][4], super)
    @test X.sendClassObject(o, sel, 0, none) && same(calls()[2][4], sub)
    @test X.getGetClassObject(o, sel, 0, none) === int(2) && same(calls()[2][4], sub)
    @test X.sendSubObject(o, sel, 0, none) && calls()[1][1] === :sendv
    @test X.getGetSubObject(o, sel, 0, none) === nothing && calls()[1][1] === :getv
    rclass[] = X.rawptr(super)                          # there is nothing above
    @test !X.sendSuperObject(o, sel, 0, none) &&
        X.getGetSuperObject(o, sel, 0, none) === nothing
    @test isempty(calls())
    receiver[] = plain()                                # not for another object
    for f in (X.sendSuperObject, X.sendSubObject, X.sendClassObject)
        @test !f(o, sel, 0, none)
    end
    for f in (X.getGetSuperObject, X.getGetSubObject, X.getGetClassObject)
        @test f(o, sel, 0, none) === nothing
    end
    @test errors(calls()) == ids(fill(X.NAME_mustBeToReceiver, 6)...)
end

# ── changes, class variables, conversion ────────────────────────────────────────────────────────────────

@testset "xpce ker/object: changed messages" begin
    cl = classof("watched", variable("a", 0), variable("b", 1))
    msg = plain(; flags=PROTECTED)
    o = object(cl, X.NIL, X.NIL)
    calls()
    @test X.changedObject(o, int(1)) && isempty(calls())
    cl.changed_messages = chain(msg)
    @test X.changedObject(o, int(1)) && isempty(calls())            # not inspected
    X.setFlag(o, X.F_INSPECT)
    @test X.changedObject(o, int(1), int(2))
    @test calls() == [(:forwardCodev, msg, 3, X.PceAny[o, int(1), int(2)])]
    @test X.changedFieldObject(o, 1)
    c = only(calls())
    @test c[1] === :forwardCode && same(c[3], o) && c[4] == name("b")
    @test X.changedFieldObject(o, Ref{X.PceAny}(X.NIL)) && isempty(calls())
    @test GD.changedLevel == 0
    GD.changedLevel = 1                                 # a message that changes the object again
    @test X.changedObject(o) && X.changedFieldObject(o, 0)
    GD.changedLevel = 0
    seen = calls()
    @test errors(seen) == ids(X.NAME_changedLoop, X.NAME_changedLoop) && length(seen) == 2
    X.setFlag(o, X.F_FREEING)
    @test X.changedObject(o) && X.changedFieldObject(o, 0) && isempty(calls())
end

@testset "xpce ker/object: obtainClassVariablesObject" begin
    calls()
    cl = classof(
        "defaults", variable("a", 0), variable("b", 1; type=T_int), variable("c", 2)
    )
    values = Dict("a" => int(1), "b" => X.rawptr(X.NIL))
    define(:getClassVariableValueClass, (c, n) -> get(values, X.strName(n), nothing))
    define(:checkType, (v, t, ctx) -> t == T_int && !X.isInteger(v) ? nothing : v)
    o = object(cl, X.CLASSDEFAULT, int(5), int(6))
    @test X.obtainClassVariablesObject(o) && o.slots[1] === X.CLASSDEFAULT      # the flag asks for it
    X.setFlag(o, X.F_OBTAIN_CLASSVARS)
    @test X.obtainClassVariablesObject(o)
    @test o.slots[1:3] == [int(1), int(5), int(6)] && !X.onFlag(o, X.F_OBTAIN_CLASSVARS)
    bad = object(
        cl,
        X.CLASSDEFAULT,
        X.CLASSDEFAULT,
        X.CLASSDEFAULT;
        flags=X.OBJ_MAGIC | X.F_OBTAIN_CLASSVARS
    )
    @test !X.obtainClassVariablesObject(bad) && bad.slots[1] === int(1)
    @test errors(calls()) == ids(X.NAME_incompatibleResource, X.NAME_noClassVariable)
    @test X.getClassVariableValueObject(int(1), name("a")) === nothing
    @test X.getClassVariableValueObject(o, name("a")) === int(1)
end

@testset "xpce ker/object: getConvertObject" begin
    texts = Dict{Any, String}()
    define(:toCharp, x -> get(texts, x, nothing))
    define(:iswalnum, c -> 0 <= c < 128 && isletter(Char(c)) || 48 <= c <= 57)
    define(:CtoKeyword, s -> name(s))
    foo = plain(; flags=PROTECTED)
    ASSOC[X.instance(name("foo"))] = foo
    ASSOC[X.instance(name("f_1"))] = foo
    ASSOC[X.instance(name("1"))] = foo
    ask(s) = (x=plain(); texts[x]=s; X.getConvertObject(X.NIL, x))
    for s in ("@foo", "  @ foo", "\t@foo", "@f_1", "@foo\0rest")
        @test ask(s) === foo
    end
    for s in ("foo", "", " ", "@foo ", "@foo bar", "@1", "@bar", "@f\u00e9", "@")
        @test ask(s) === nothing
    end
    @test X.getConvertObject(X.NIL, plain()) === nothing
end

# ── ->_check, the walk ──────────────────────────────────────────────────────────────────────────────────

@testset "xpce ker/object: check_object" begin
    cl = classof(
        "checked",
        variable("n", 0; type=T_int),
        variable("o", 1),
        variable("p", 2; type=T_alien)
    )
    nodone = X.HashTable(X.NIL)
    check(o, rec=X.OFF, done=nodone) = X.check_object(o, rec, done, 0, nothing)
    calls()
    good = object(cl, int(1), X.NIL, X.Alien{Int}(1))
    @test check(good) == 0 && isempty(calls())
    @test check(object(cl, X.NIL, X.NIL)) == 1 &&
        errors(calls()) == ids(X.NAME_badSlotValue)
    dead = plain(; flags=X.OBJ_MAGIC | X.F_FREED)
    @test check(object(cl, int(1), dead)) == 1 &&
        errors(calls()) == ids(X.NAME_freedSlotValue)
    @test check(int(1)) == 1 && errors(calls()) == ids(X.NAME_noProperObject)
    @test check(nothing, X.ON, X.createHashTable(int(8), X.NAME_none)) == 1
    @test errors(calls()) == ids(X.NAME_noProperObject)
    @test check(object(cl, int(1), X.NIL; flags=X.OBJ_MAGIC | X.F_CREATING)) == 1
    @test errors(calls()) == ids(X.NAME_creating)
    @test check(object(cl, int(1), X.NIL; flags=X.OBJ_MAGIC | X.F_OBTAIN_CLASSVARS)) == 0
    @test errors(calls()) == ids(X.NAME_classVariablesNotObtained)      # told, not counted
    # the errors of what it holds, once each, also in a cycle
    done() = X.createHashTable(int(16), X.NAME_none)
    inner = object(cl, X.NIL, X.NIL)
    outer = object(cl, int(1), inner)
    inner.slots[2] = outer
    @test check(outer) == 0
    @test check(outer, X.ON, done()) == 1 && errors(calls()) == ids(X.NAME_badSlotValue)
    noobject = plain(; flags=UInt(0))                   # no object magic
    @test check(object(cl, int(1), noobject), X.ON, done()) == 1
    @test errors(calls()) == ids(X.NAME_badSlotValue)
    # chains, vectors, tables
    @test check(chain(int(1), dead)) == 1
    c = only(calls())
    @test c[3] == X.NAME_freedCellValue && c[4] === int(2)              # cells are counted from 1
    @test check(chain(noobject), X.ON, done()) == 1 &&
        errors(calls()) == ids(X.NAME_badCellCalue)
    @test check(vector(int(1), dead)) == 1
    c = only(calls())
    @test c[3] == X.NAME_freedElementValue && c[4] === int(1)           # elements from 0
    @test check(vector(noobject), X.ON, done()) == 1 &&
        errors(calls()) == ids(X.NAME_badElementValue)
    ht = done()
    X.appendHashTable(ht, dead, int(1))
    X.appendHashTable(ht, int(1), dead)
    @test check(ht) == 2
    @test sort([c[3].data.s_size for c in calls()]) ==
        sort([length("freed_key_value"), length("freed_value_value")])
    ht2 = done()
    X.appendHashTable(ht2, noobject, noobject)
    @test check(ht2, X.ON, done()) == 2
    @test errors(calls()) == ids(X.NAME_badKeyValue, X.NAME_badValueValue)
    ht3 = done()
    ht3.size = int(13)                                  # 13 * 4 > 3 * 16
    @test check(ht3) == 1 && errors(calls()) == ids(X.NAME_tooFewBuckets)
    ht3.size = int(12)
    @test check(ht3) == 0
end

@testset "xpce ker/object: the path to an error" begin
    parent = X.check_path(nothing, plain(), X.NAME_size, X.CP_SLOT)
    at(kind, slot) = X.check_path(parent, plain(), slot, kind)
    out(path) = (take!(PRINTED); X.print_check_path(path); String(take!(PRINTED)))
    @test out(nothing) == "" && out(parent) == ""       # the object ->_check was called for has no path
    @test occursin(" <-%ssize", out(at(X.CP_NONE, X.NIL)))
    @test occursin("[%ld]4", out(at(X.CP_INDEX, int(4))))
    @test occursin("{%s", out(at(X.CP_KEY, int(4))))
    X.S_object.check_silent = true
    @test out(at(X.CP_INDEX, int(4))) == ""
    X.S_object.check_silent = false
    take!(PRINTED)
    X.print_check_state(plain(; flags=X.OBJ_MAGIC | X.F_LOCKED | X.F_ANSWER))
    @test endswith(String(take!(PRINTED)), "00, locked, answer")        # both counts are 0
end

@testset "xpce ker/object: CheckObject" begin
    note(:catchErrorPce)
    note(:catchPopPce)
    calls()
    cl = classof("top", variable("n", 0; type=T_int))
    bad = object(cl, X.NIL)
    @test !X.CheckObject(bad, X.OFF, X.DEFAULT, X.DEFAULT)
    @test X.CheckObject(object(cl, int(1)), X.OFF, X.DEFAULT, X.DEFAULT)
    calls()
    @test X.CheckObject(bad, X.OFF, X.DEFAULT, X.ON)                    # silent: always succeeds
    @test [c[1] for c in calls()] == [:catchErrorPce, :errorPce, :catchPopPce]
    @test !X.S_object.check_silent
    cl.no_reachable = int(5)
    X.appendHashTable(GD.classTable, cl.name, cl)
    checked = X.createHashTable(int(8), X.NAME_none)
    @test X.CheckObject(object(cl, int(1)), X.DEFAULT, checked, X.OFF)
    @test cl.no_reachable === int(1) && X.valInt(checked.size) == 1 &&
        !X.isFreedObj(checked)
    c = only(calls())
    @test c[3] == X.NAME_checkedObjects && c[4] === int(1)
end

@testset "xpce ker/object: references" begin
    cl = classof(
        "holder", variable("a", 0), variable("p", 1; type=T_alien), variable("b", 2)
    )
    target = plain()
    ch = chain(int(1), target)
    v = vector(target)
    ht = X.createHashTable(int(8), X.NAME_none)
    X.appendHashTable(ht, target, int(2))
    o = object(cl, ch, X.Alien{Int}(1), v)
    seen = Any[]
    walk(x, rec) = X.for_slot_reference_object(
        x, rec,
        rec == X.ON ? X.createHashTable(int(8), X.NAME_none) : X.HashTable(X.NIL),
        (h, k, w, val, c) -> push!(seen, (h, k, w, val)), X.Code(o)
    )
    @test walk(o, X.OFF)
    @test [(s[2], s[3]) for s in seen] ==
        [(X.NAME_slot, name("a")), (X.NAME_slot, name("b"))]
    empty!(seen)
    @test walk(o, X.ON)
    @test (X.instance(ch), X.NAME_cell, int(2), target) in seen         # cells from 1
    @test (X.instance(v), X.NAME_element, int(0), target) in seen       # elements from 0
    empty!(seen)
    @test walk(ht, X.OFF)
    @test [(s[2], s[3], s[4]) for s in seen] ==
        [(X.NAME_key, target, int(2)), (X.NAME_name, int(2), target)]
    calls()
    @test !walk(int(1), X.OFF) && errors(calls()) == ids(X.NAME_noProperObject)
    msg = plain(; flags=PROTECTED)
    @test X.forSlotReferenceObject(ht, msg, X.OFF)
    c = only(calls())                                   # the row of a table once
    @test c[1] === :forwardCode && same(c[2], msg) && c[4] == X.NAME_key
    # five entries for each holder
    targets, result = X.createHashTable(int(8), X.NAME_none),
    X.createHashTable(int(8), X.NAME_none)
    X.appendHashTable(targets, target, X.ON)
    @test X.findHoldersObject(o, targets, result, X.DEFAULT, X.DEFAULT)
    @test X.valInt(result.size) == 10
    got = [X.getMemberHashTable(result, int(i)) for i in 0:9]
    @test X.PceAny[X.instance(ch), X.instance(X.NAME_cell), int(2), target, X.BoolOn] ==
        got[1:5]
    @test X.PceAny[X.instance(v), X.instance(X.NAME_element), int(0), target, X.BoolOn] ==
        got[6:10]
    instances = X.createHashTable(int(8), X.NAME_none)
    X.appendHashTable(instances, ht, X.ON)
    @test X.findHoldersObject(plain(), targets, result, X.OFF, chain(instances))
    @test X.valInt(result.size) == 15 && X.getMemberHashTable(result, int(12)) === X.NIL     # no place for a key
    # a number is found where it is stored, also in a `number` object (xpce 55f02b420)
    seven = record(X.PceNumber, GD.ClassNumber; flags=PROTECTED)
    seven.value = 7
    @test X.target_of(seven) === int(7) && X.target_of(int(7)) === int(7) &&
        X.target_of(target) == target
    targets, result = X.createHashTable(int(8), X.NAME_none),
    X.createHashTable(int(8), X.NAME_none)
    X.appendHashTable(targets, int(7), X.ON)
    ch, v = chain(int(1), int(7)), vector(seven)
    @test X.findHoldersObject(
        object(cl, ch, X.Alien{Int}(1), v), targets, result, X.DEFAULT, X.DEFAULT
    )
    got = [X.getMemberHashTable(result, int(i)) for i in 0:9]
    @test X.valInt(result.size) == 10
    @test X.PceAny[X.instance(ch), X.instance(X.NAME_cell), int(2), int(7), X.BoolOn] ==
        got[1:5]
    @test X.PceAny[X.instance(v), X.instance(X.NAME_element), int(0), int(7), X.BoolOn] ==
        got[6:10]
end

# ── errors and reports ──────────────────────────────────────────────────────────────────────────────────

@testset "xpce ker/object: errorObjectv" begin
    note(:catchedErrorPce, false)
    o = plain()
    err(kind, feedback) = record(
        X.Error, Plain; flags=PROTECTED, id=name("oops"), kind=kind, feedback=feedback
    )
    goal(flags=0) =
        (g=X.pce_goal(); g.implementation=plain(); g.receiver=plain(); g.flags=flags; g)
    td = X.TheThreadData()
    args = X.PceAny[int(1)]
    calls()
    @test !X.errorObjectv(o, err(X.NAME_ignored, X.NAME_report), 1, args) &&
        isempty(calls())
    outer, caller, current = goal(X.PCE_GF_CATCH), goal(), goal()
    current.parent = caller
    caller.parent = outer
    td.current_goal = current
    e = err(X.NAME_error, X.NAME_report)
    @test !X.errorObjectv(o, e, 1, args)
    @test GD.PCE.last_error == name("oops")
    @test caller.flags == X.PCE_GF_EXCEPTION && caller.errcode == X.PCE_ERR_ERROR &&
        same(caller.errc1, e)
    @test X.PceVector(caller.errc2).elements == X.PceAny[o, int(1)]
    @test current.flags == 0 && outer.flags == X.PCE_GF_CATCH
    c = last(calls())
    @test c[1] === :sendv && c[3] == X.NAME_display && c[4] == 2
    # the host wants to catch it: it is not displayed
    @test !X.errorObjectv(o, err(X.NAME_warning, X.NAME_throw), 1, args)
    @test outer.flags == X.PCE_GF_CATCH | X.PCE_GF_THROW &&
        outer.errc1 == X.instance(name("oops"))
    @test !any(c -> c[1] === :sendv, calls())
    # caught by xpce itself: silent, but not a fatal one
    note(:catchedErrorPce, true)
    X.errorObjectv(o, err(X.NAME_error, X.NAME_report), 1, args)
    @test !any(c -> c[1] === :sendv, calls())
    X.errorObjectv(o, err(X.NAME_fatal, X.NAME_throw), 1, args)
    @test any(c -> c[1] === :sendv, calls())
    td.current_goal = nothing
end

@testset "xpce ker/object: reports" begin
    o = plain()
    out = Any[]
    define(:str_writefv, (s, fmt, argc, argv) -> true)
    define(:StringToTempString, s -> plain())
    define(:str_unalloc, s -> nothing)
    define(:formatPcev, (p, fmt, ac, av) -> (push!(out, (X.strName(fmt), ac, av[1])); true))
    define(:CurrentDisplay, x -> X.NIL)
    calls()
    for (kind, text) in (
        (X.NAME_progress, "[PCE: %I%s ... "), (X.NAME_done, "%I%s]\n"),
        (X.NAME_error, "[PCE: %s: %s]\n")
    )
        empty!(out)
        @test X.printReportObject(o, kind, X.DEFAULT, 0, X.PceAny[])
        @test out == [(text, 2, X.instance(kind))]
        @test count(c -> c[1] === :Cflush, calls()) == (kind == X.NAME_progress)
    end
    # without <-report_to: @pce, or the display when errors are not trapped
    @test X.reportObject(o, X.NAME_error, name("f"), 1, X.PceAny[int(1)])
    c = last(calls())
    @test c[1] === :sendv && same(c[2], GD.PCE) && c[3] == X.NAME_report && c[4] == 3 &&
        c[5][3] === int(1)
    empty!(out)
    GD.PCE.trap_errors = X.OFF
    @test X.reportObject(o, X.NAME_error, name("f"), 0, X.PceAny[]) && length(out) == 1
    GD.PCE.trap_errors = X.ON
    @test X.reportObject(GD.PCE, X.NAME_error, name("f"), 0, X.PceAny[]) && length(out) == 2
    to = plain()
    note(:getPCE, to)
    @test X.reportObject(o, X.NAME_error, name("f"), 0, X.PceAny[]) &&
        last(calls())[2] === to
end

@testset "xpce ker/object: the tables" begin
    d = X.object_decls
    @test (d.nvar, d.nsend, d.nget, d.nclassvars) == (0, 47, 46, 0) && d.term_arity == 0
    for row in Iterators.flatten((d.send_methods, d.get_methods))
        if row.types isa Vector
            (@test length(row.types) == row.arity)
        else
            (@test row.arity == (row.types !== nothing))
        end
        @test getfield(row, :function) !== nothing
    end
    row(rows, n) = only(filter(r -> r.name == n, rows))
    @test row(d.send_methods, X.NAME_report).types == X.T_report == X.T_report_object
    @test row(d.get_methods, X.NAME_functor).rtype == "name"
    @test row(d.send_methods, X.NAME_free).function.f === X.freeObject
    @test X.succeedObject(int(1), int(2)) && !X.failObject(int(1)) &&
        !X.virtualObject(int(1))
    @test X.getFailObject(int(1)) === nothing &&
        X.getVirtualObject2(int(1), int(2), int(3)) === nothing
end
