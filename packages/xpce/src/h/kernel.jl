# UPSTREAM: swipl-devel packages/xpce/src/h/kernel.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# In upstream's order: limits, tagged numbers, flags, constants, the structs of the kernel's classes, declaration tables,
# variables and the macros that take code. `struct instance`, `Any`, `Int`, `NewClass` and `assign` are in h/objects.jl; the GLOBAL
# variables are in h/state.jl; what C needs for the compiler or the C library only (visibility, alloca, md.h) has no place here.

# PORT: kernel.h PCE_MAX_RECURSION
const PCE_MAX_RECURSION = 1000
# PORT: kernel.h METHOD_MAX_ARGS
const METHOD_MAX_ARGS = 16
# PORT: kernel.h FWD_PCE_MAX_ARGS
const FWD_PCE_MAX_ARGS = 10
# PORT: kernel.h SCAN_MAX_ARGS
const SCAN_MAX_ARGS = 32
# PORT: kernel.h PCE_MAX_INT
const PCE_MAX_INT = 1 << 51
# PORT: kernel.h PCE_MIN_INT
const PCE_MIN_INT = -PCE_MAX_INT
# PORT: kernel.h INT_MAX
const INT_MAX = Int(typemax(Int32))
# PORT: kernel.h INT_MIN
const INT_MIN = Int(typemin(Int32))
# PORT: kernel.h LINESIZE
const LINESIZE = 2048
# PORT: kernel.h FORMATSIZE
const FORMATSIZE = 10000
# PORT: kernel.h BROWSER_LINE_WIDTH
const BROWSER_LINE_WIDTH = 256
# PORT: kernel.h ATEXIT_FILO
const ATEXIT_FILO = 0x1
# PORT: kernel.h ATEXIT_FIFO
const ATEXIT_FIFO = 0x2
# PORT: kernel.h VA_PCE_MAX_ARGS
const VA_PCE_MAX_ARGS = 10
# PORT: kernel.h SAVEMAGIC
const SAVEMAGIC = "PCE version 4"
# PORT: kernel.h SAVEVERSION
const SAVEVERSION = 18

# PORT: kernel.h assert as pceassert
"""
C's `assert(expr)`: `pceAssert(0, "expr", file, line)` when it is false.
"""
macro pceassert(ex)
    file, line = string(__source__.file), __source__.line
    return :($(esc(ex)) ? nothing : (pceAssert(0, $(string(ex)), $file, $line); nothing))
end

# PORT: kernel.h CtoInt
@inline CtoInt(i::Integer) = toInt(i)
# PORT: kernel.h CtoName
CtoName(s::String) = Name(cToPceName(s)::instance)
# PORT: kernel.h CtoType
CtoType(s::String) = nameToType(CtoName(s))
# PORT: kernel.h WCtoType
WCtoType(s) = nameToType(WCToName(s, -1))
# PORT: kernel.h pp
pp(x) = pcePP(convert(PceAny, x))

# PORT: kernel.h status
const status = Bool
# PORT: kernel.h SendFunc
"SendMethod implementation: a C function pointer, called by `callSend`."
struct SendFunc <: AlienWord
    f::Function
end
# PORT: kernel.h GetFunc
"GetMethod implementation, called by `callGet`. C's `Func` is the same."
struct GetFunc <: AlienWord
    f::Function
end
const Func = Union{SendFunc, GetFunc}
# Both call their function through `Base.invokelatest`, as the kernel's `lookupBlob` does (src/pl-atom.jl; audit D-1706):
# a function held in a field is no runtime dispatch of the caller then (JET), and C's pointer reaches the function that is
# there now, whenever the caller was compiled. `invokelatest` answers `Any`: the declared result is asserted here.
@inline callSend(fp::SendFunc, args...)::Bool = Base.invokelatest(fp.f, args...)::Bool
@inline callGet(fp::GetFunc, args...)::PceAny = _get_result(
    Base.invokelatest(fp.f, args...)
)
"""
What a get method answered, as C's `Any`: most declare a view (`Point`, `Name`), some a C pointer (`SeekFunction`), whose record
it is then. The same as `convert(PceAny, v)`, by tests of the type: `v` comes from `invokelatest`, so a `convert` would be a
runtime dispatch.
"""
Base.@constprop :none Base.@nospecializeinfer function _get_result(@nospecialize(v))::PceAny
    v isa PceAny && return v
    v isa PcePtr && return getfield(v, :o)::instance
    return pointer_record(v::AlienWord)
end
"""
Call `f`, a function that a field, a static or a table holds, as C calls through a pointer: like `callSend`, with the methods of now
(audit D-1708). `R` is the result of the C declaration, `Nothing` for `void`. test/field_calls.jl lists every call.
"""
@inline callField(::Type{R}, f::Function, args...) where {R} =
    Base.invokelatest(f, args...)::R
@inline callField(::Type{PceAny}, f::Function, args...)::PceAny = _get_result(
    Base.invokelatest(f, args...)
)
_invoke_func(args...)::Bool = error("xpce: INVOKE_FUNC is a mark, not a function")
# PORT: kernel.h INVOKE_FUNC
const INVOKE_FUNC = SendFunc(_invoke_func)

"A row's function that a LATER file defines: `@later f` is `(args...) -> f(args...)`."
macro later(f)
    return :((args...) -> $(esc(f))(args...))
end

# PORT: kernel.h UXWIN
"The first argument on Unix, the second on Windows."
@inline UXWIN(unx, win) = Sys.iswindows() ? win : unx
# PORT: kernel.h UXWINMAC
@inline UXWINMAC(unx, win, mac) = Sys.isapple() ? mac : UXWIN(unx, win)

# ── tagged numbers ──────────────────────────────────────────────────────────────────────────────────────────

# PORT: kernel.h INT_MASK
const INT_MASK = UInt(1)
# PORT: kernel.h TAG_BITS
const TAG_BITS = 1
# PORT: kernel.h EQ
@inline EQ(a, b)::Bool = rawptr(a) === rawptr(b)
# PORT: kernel.h ARGC_UNKNOWN
const ARGC_UNKNOWN = -1
# PORT: kernel.h ARGC_INHERIT
const ARGC_INHERIT = -2
# PORT: kernel.h isFunction
@inline isFunction(obj)::Bool = isObject(obj) && onFlag(obj, F_ACTIVE)
# PORT: kernel.h isHostData
@inline isHostData(obj)::Bool = isObject(obj) && onFlag(obj, F_ISHOSTDATA)
# PORT: kernel.h max as maxPCE
@inline maxPCE(a, b) = a > b ? a : b
# PORT: kernel.h min as minPCE
@inline minPCE(a, b) = a < b ? a : b
# PORT: kernel.h toNum
@inline toNum(v::Real)::TaggedNum = TaggedNum(reinterpret(UInt, Float64(v)) | INT_MASK)
# PORT: kernel.h valNum
"C reads the bits, whatever `i` is: those of NULL and of an address are a number so near to 0 that `valInt` makes 0 of it."
@inline function valNum(i::PceAny)::Float64
    bits = if i isa TaggedNum
        i.u
    elseif i === nothing
        UInt(0)
    else
        i.address
    end
    return reinterpret(Float64, bits & ~INT_MASK)
end
# PORT: kernel.h valInt
@inline valInt(i::PceAny)::Int = unsafe_trunc(Int, valNum(i))
# PORT: kernel.h valFloor
@inline function valFloor(i::PceAny)::Int
    d = valNum(i)
    v = unsafe_trunc(Int, d)
    return d < Float64(v) ? v - 1 : v
end
# PORT: kernel.h toInt
@inline toInt(i::Integer)::TaggedNum = toNum(Float64(i))
# PORT: kernel.h isInteger
@inline isInteger(i)::Bool = i isa TaggedNum
# PORT: kernel.h isNum
@inline isNum(i)::Bool = i isa TaggedNum
# C's incrInt(i), decrInt(i), addInt(i, j), subInt(i, j) assign to `i`: here `i = inc(i)`, `dec(i)`, `add(i, j)`, `sub(i, j)`.
# PORT: kernel.h maxInt
@inline maxInt(i, j)::TaggedNum = toInt(maxPCE(valInt(i), valInt(j)))
# PORT: kernel.h absInt
@inline absInt(i) = valInt(i) < 0 ? neg(i) : i
# PORT: kernel.h neg
@inline neg(i)::TaggedNum = toInt(-valInt(i))
# PORT: kernel.h add
@inline add(i, j)::TaggedNum = toInt(valInt(i) + valInt(j))
# PORT: kernel.h sub
@inline sub(i, j)::TaggedNum = toInt(valInt(i) - valInt(j))
# PORT: kernel.h div as divPCE
@inline divPCE(i, j)::TaggedNum = toInt(div(valInt(i), valInt(j)))
# PORT: kernel.h mul
@inline mul(i, j)::TaggedNum = toInt(valInt(i) * valInt(j))
# PORT: kernel.h avg
@inline avg(i, j)::TaggedNum = toInt(div(valInt(i) + valInt(j), 2))
# PORT: kernel.h mid
@inline mid(i, j)::TaggedNum = toInt(valInt(i) + div(valInt(j), 2))
# PORT: kernel.h dif
@inline dif(i, j)::TaggedNum = toInt(valInt(i) - div(valInt(j), 2))
# PORT: kernel.h inc
@inline inc(i)::TaggedNum = toInt(valInt(i) + 1)
# PORT: kernel.h dec
@inline dec(i)::TaggedNum = toInt(valInt(i) - 1)
# PORT: kernel.h ZERO
const ZERO = TaggedNum(UInt(1))
# PORT: kernel.h ONE
const ONE = toInt(1)
# PORT: kernel.h TWO
const TWO = toInt(2)

# ── debugging flags of program objects ──────────────────────────────────────────────────────────────────────────

# PORT: kernel.h makeDFlag
makeDFlag(n::Int)::UInt = UInt(1) << (n - 1 + TAG_BITS)
# PORT: kernel.h DFlags
@inline DFlags(obj)::UInt = ProgramObject(obj).dflags
# PORT: kernel.h setDFlag
@inline setDFlag(obj, mask::UInt) = setDFlagProgramObject(obj, mask)
# PORT: kernel.h clearDFlag
@inline clearDFlag(obj, mask::UInt) = clearDFlagProgramObject(obj, mask)
# PORT: kernel.h onDFlag
@inline onDFlag(obj, mask::UInt)::Bool = DFlags(obj) & mask != 0
# PORT: kernel.h offDFlag
@inline offDFlag(obj, mask::UInt)::Bool = !onDFlag(obj, mask)
# PORT: kernel.h D_TRACE_ENTER
const D_TRACE_ENTER = makeDFlag(1)    # Trace enter port of method
# PORT: kernel.h D_TRACE_EXIT
const D_TRACE_EXIT = makeDFlag(2)    # Trace exit port of method
# PORT: kernel.h D_TRACE_FAIL
const D_TRACE_FAIL = makeDFlag(3)    # Trace fail port of method
# PORT: kernel.h D_BREAK_ENTER
const D_BREAK_ENTER = makeDFlag(4)    # Break enter port of method
# PORT: kernel.h D_BREAK_EXIT
const D_BREAK_EXIT = makeDFlag(5)    # Break exit port of method
# PORT: kernel.h D_BREAK_FAIL
const D_BREAK_FAIL = makeDFlag(6)    # Break fail port of method
# PORT: kernel.h D_SYSTEM
const D_SYSTEM = makeDFlag(7)    # Generate system trace frame
# PORT: kernel.h D_SAVE_NORMAL
const D_SAVE_NORMAL = makeDFlag(8)    # Save normally
# PORT: kernel.h D_SAVE_NIL
const D_SAVE_NIL = makeDFlag(9)    # Save as NIL
# PORT: kernel.h D_CLONE_RECURSIVE
const D_CLONE_RECURSIVE = makeDFlag(10)    # Clone object recursively
# PORT: kernel.h D_CLONE_REFERENCE
const D_CLONE_REFERENCE = makeDFlag(11)    # Clone object reference
# PORT: kernel.h D_CLONE_NIL
const D_CLONE_NIL = makeDFlag(12)    # Cloned value is @nil
# PORT: kernel.h D_CLONE_VALUE
const D_CLONE_VALUE = makeDFlag(13)    # Clone the plain PCE value
# PORT: kernel.h D_CLONE_ALIEN
const D_CLONE_ALIEN = makeDFlag(14)    # Clone alien values
# PORT: kernel.h D_CLONE_REFCHAIN
const D_CLONE_REFCHAIN = makeDFlag(15)    # Value is a reference chain
# PORT: kernel.h D_ALIEN
const D_ALIEN = makeDFlag(16)    # Variable is alien
# PORT: kernel.h D_TYPENOWARN
const D_TYPENOWARN = makeDFlag(17)    # Methods: donot warn
# PORT: kernel.h DC_LAZY_GET
const DC_LAZY_GET = makeDFlag(18)    # bind get-behaviour lazy
# PORT: kernel.h DC_LAZY_SEND
const DC_LAZY_SEND = makeDFlag(19)    # bind send-behaviour lazy
# PORT: kernel.h D_CXX
const D_CXX = makeDFlag(20)    # C++ defined method/class
# PORT: kernel.h DCV_TEXTUAL
const DCV_TEXTUAL = makeDFlag(21)    # Default is textual
# PORT: kernel.h D_HOSTMETHOD
const D_HOSTMETHOD = makeDFlag(22)    # Implementation is in the host
# PORT: kernel.h D_SERVICE
const D_SERVICE = makeDFlag(23)    # Execute in `service' mode
# PORT: kernel.h D_TRACE
const D_TRACE = D_TRACE_ENTER | D_TRACE_EXIT | D_TRACE_FAIL
# PORT: kernel.h D_BREAK
const D_BREAK = D_BREAK_ENTER | D_BREAK_EXIT | D_BREAK_FAIL
# PORT: kernel.h D_SAVE
const D_SAVE = D_SAVE_NORMAL | D_SAVE_NIL
# PORT: kernel.h D_CLONE
const D_CLONE =
    D_CLONE_RECURSIVE | D_CLONE_REFERENCE | D_CLONE_NIL | D_CLONE_VALUE | D_CLONE_ALIEN |
    D_CLONE_REFCHAIN

# ── flags of the object header ──────────────────────────────────────────────────────────────────────────────

# PORT: kernel.h makeFlag
makeFlag(n::Int)::UInt = UInt(1) << (n - 1)
# PORT: kernel.h setFlag
@inline setFlag(obj, mask::UInt) = (o=instance(obj); o.flags |= mask; nothing)
# PORT: kernel.h clearFlag
@inline clearFlag(obj, mask::UInt) = (o=instance(obj); o.flags &= ~mask; nothing)
# PORT: kernel.h onFlag
@inline onFlag(obj, mask::UInt)::Bool = instance(obj).flags & mask != 0
# PORT: kernel.h offFlag
@inline offFlag(obj, mask::UInt)::Bool = !onFlag(obj, mask)
# PORT: kernel.h F_LOCKED
const F_LOCKED = makeFlag(1)
# PORT: kernel.h F_CREATING
const F_CREATING = makeFlag(2)
# PORT: kernel.h F_FREED
const F_FREED = makeFlag(3)
# PORT: kernel.h F_FREEING
const F_FREEING = makeFlag(4)
# PORT: kernel.h F_PROTECTED
const F_PROTECTED = makeFlag(5)
# PORT: kernel.h F_ANSWER
const F_ANSWER = makeFlag(6)
# PORT: kernel.h F_INSPECT
const F_INSPECT = makeFlag(7)
# PORT: kernel.h F_ACTIVE
const F_ACTIVE = makeFlag(8)    # Active object
# PORT: kernel.h F_CONSTRAINT
const F_CONSTRAINT = makeFlag(9)    # has constraints
# PORT: kernel.h F_ATTRIBUTE
const F_ATTRIBUTE = makeFlag(10)    # has attributes
# PORT: kernel.h F_SENDMETHOD
const F_SENDMETHOD = makeFlag(11)    # has send-methods
# PORT: kernel.h F_GETMETHOD
const F_GETMETHOD = makeFlag(12)    # has get-methods
# PORT: kernel.h F_HYPER
const F_HYPER = makeFlag(13)    # has hypers
# PORT: kernel.h F_RECOGNISER
const F_RECOGNISER = makeFlag(14)    # has recognisers
# PORT: kernel.h F_ASSOC
const F_ASSOC = makeFlag(15)    # has name-assoc
# PORT: kernel.h F_ITFNAME
const F_ITFNAME = makeFlag(16)    # Name known to itf table
# PORT: kernel.h F_SOLID
const F_SOLID = makeFlag(17)    # Solid graphical object
# PORT: kernel.h F_OBTAIN_CLASSVARS
const F_OBTAIN_CLASSVARS = makeFlag(18)    # obtainClassVariablesObject()
# PORT: kernel.h F_TEMPLATE_METHOD
const F_TEMPLATE_METHOD = makeFlag(19)    # method<-instantiate_template
# PORT: kernel.h F_ISBINDING
const F_ISBINDING = makeFlag(20)    # instanceOf(x, ClassBinding)
# PORT: kernel.h F_ISNAME
const F_ISNAME = makeFlag(21)    # instanceOf(x, ClassName)
# PORT: kernel.h F_ISREAL
const F_ISREAL = makeFlag(22)    # instanceOf(x, ClassReal)
# PORT: kernel.h F_ISHOSTDATA
const F_ISHOSTDATA = makeFlag(23)    # instanceOf(x, ClassHostData)
# PORT: kernel.h F_NOTANY
const F_NOTANY = makeFlag(24)    # Not acceptable to any/object
# PORT: kernel.h OBJ_MAGIC
const OBJ_MAGIC = UInt(0x14) << 25
# PORT: kernel.h OBJ_MAGIC_MASK
const OBJ_MAGIC_MASK = UInt(0x7e) << 25
# PORT: kernel.h hasObjectMagic
@inline hasObjectMagic(obj)::Bool = instance(obj).flags & OBJ_MAGIC_MASK == OBJ_MAGIC
# PORT: kernel.h initHeaderObj
function initHeaderObj(obj, cl)::Nothing
    o = instance(obj)
    cl === nothing || (o.class = instance(cl))         # the first type table is made before its class: NULL in C
    o.flags = F_CREATING | OBJ_MAGIC
    o.references = 0
    return nothing
end
# PORT: kernel.h classOfObject
@inline classOfObject(obj)::Class = Class(instance(obj).class)
# PORT: kernel.h setProtectedObj
@inline setProtectedObj(obj) = setFlag(obj, F_PROTECTED)
# PORT: kernel.h clearProtectedObj
@inline clearProtectedObj(obj) = clearFlag(obj, F_PROTECTED)
# PORT: kernel.h isProtectedObj
@inline isProtectedObj(obj) = onFlag(obj, F_PROTECTED)
# PORT: kernel.h setCreatingObj
@inline setCreatingObj(obj) = setFlag(obj, F_CREATING)
# PORT: kernel.h clearCreatingObj
@inline clearCreatingObj(obj) = clearFlag(obj, F_CREATING)
# PORT: kernel.h isCreatingObj
@inline isCreatingObj(obj) = onFlag(obj, F_CREATING)
# PORT: kernel.h setAnswerObj
@inline setAnswerObj(obj) = setFlag(obj, F_ANSWER)
# PORT: kernel.h clearAnswerObj
@inline clearAnswerObj(obj) = clearFlag(obj, F_ANSWER)
# PORT: kernel.h isAnswerObj
@inline isAnswerObj(obj) = onFlag(obj, F_ANSWER)
# PORT: kernel.h lockObj
@inline lockObj(obj) = setFlag(obj, F_LOCKED)
# PORT: kernel.h unlockObj
@inline unlockObj(obj) = clearFlag(obj, F_LOCKED)
# PORT: kernel.h lockedObj
@inline lockedObj(obj) = onFlag(obj, F_LOCKED)
# PORT: kernel.h setFreedObj
@inline setFreedObj(obj) = setFlag(obj, F_FREED)
# PORT: kernel.h isFreedObj
@inline isFreedObj(obj) = onFlag(obj, F_FREED)
# PORT: kernel.h setFreeingObj
@inline setFreeingObj(obj) = setFlag(obj, F_FREEING)
# PORT: kernel.h isFreeingObj
@inline isFreeingObj(obj) = onFlag(obj, F_FREEING)
# PORT: kernel.h ONE_CODE_REF
const ONE_CODE_REF = UInt(1) << 20
# PORT: kernel.h refsObject
@inline refsObject(obj)::Int = Int(instance(obj).references % ONE_CODE_REF)
# PORT: kernel.h codeRefsObject
@inline codeRefsObject(obj)::Int = Int(div(instance(obj).references, ONE_CODE_REF))
# PORT: kernel.h noRefsObj
@inline noRefsObj(obj)::Bool = instance(obj).references == 0
# PORT: kernel.h addRefObj
@inline addRefObj(obj) = (instance(obj).references += 1; nothing)
# PORT: kernel.h delRefObj
@inline delRefObj(obj) = (instance(obj).references -= 1; nothing)
# PORT: kernel.h isVirginObj
@inline isVirginObj(o)::Bool =
    refsObject(o) == 0 && !onFlag(o, F_LOCKED | F_PROTECTED | F_ANSWER)
# PORT: kernel.h freeableObj
@inline freeableObj(o) = (isVirginObj(o) && freeObject(o); nothing)
# PORT: kernel.h checkDeferredUnalloc
@inline checkDeferredUnalloc(o) =
    (instance(o).references <= 0 && unreferencedObject(o); nothing)
# PORT: kernel.h GcProtect
macro GcProtect(o, g)
    return esc(:(addCodeReference($o); $g; delCodeReference($o)))
end

# ── @nil, @default, @on, @off ─────────────────────────────────────────────────────────────────────────────────────

"Addresses of C's static objects, below every address `alloc` gives."
mutable struct static_state
    top::UInt
end
const S_static = static_state(0x10000)
"A C object in static storage: `n` slot words, header and slots 0 until the boot fills them."
function static_instance(n::Int)::instance
    a = S_static.top
    S_static.top += UInt(8 * (3 + n))
    return instance(UInt(0), UInt(0), a, n)
end
"""
The records that stand for C pointers that are no objects where an `Any` is wanted (a function pointer answered by a get-method, a
host's handle as the key of a hash table): one per pointer, as C has one address, without object magic, the pointer in slot 0.
"""
const pointer_records = IdDict{AlienWord, instance}()
function pointer_record(@nospecialize(p::AlienWord))::instance
    known = get(pointer_records, p, nothing)
    known === nothing || return known::instance
    o = static_instance(1)
    o.slots[1] = p
    pointer_records[p] = o
    return o
end
const ConstantNil = static_instance(2)
const ConstantDefault = static_instance(2)
const ConstantClassDefault = static_instance(2)
const BoolOn = static_instance(2)
const BoolOff = static_instance(2)
# PORT: kernel.h NIL
const NIL = ConstantNil
# PORT: kernel.h DEFAULT
const DEFAULT = ConstantDefault
# PORT: kernel.h CLASSDEFAULT
const CLASSDEFAULT = ConstantClassDefault
# PORT: kernel.h isNil
@inline isNil(o)::Bool = rawptr(o) === NIL
@inline isNil(c::Cell)::Bool = c === NILCell
# PORT: kernel.h notNil
@inline notNil(o)::Bool = !isNil(o)
# PORT: kernel.h isDefault
@inline isDefault(o)::Bool = rawptr(o) === DEFAULT
# PORT: kernel.h notDefault
@inline notDefault(o)::Bool = !isDefault(o)
# PORT: kernel.h isClassDefault
@inline isClassDefault(o)::Bool = rawptr(o) === CLASSDEFAULT
# PORT: kernel.h notClassDefault
@inline notClassDefault(o)::Bool = !isClassDefault(o)
# PORT: kernel.h isOn
@inline isOn(val)::Bool = rawptr(val) === BoolOn
# PORT: kernel.h isOff
@inline isOff(val)::Bool = rawptr(val) === BoolOff
# PORT: kernel.h isBoolean
@inline isBoolean(val)::Bool = isOn(val) || isOff(val)
# PORT: kernel.h TrueOrFalse
@inline TrueOrFalse(b)::Bool = isOn(b)
# PORT: kernel.h isObject
@inline isObject(obj)::Bool = rawptr(obj) isa instance
# PORT: kernel.h nonObject
@inline nonObject(obj)::Bool = !isObject(obj)
# PORT: kernel.h validPceDatum
@inline validPceDatum(x)::Bool = isInteger(x) || isProperObject(x)
Base.convert(::Type{cell}, o::instance) =
    o === NIL ? NILCell : throw(ArgumentError("xpce: an object is no Cell"))
@inline function slotget(::Type{cell}, o::instance, i::Int)
    w = o.slots[i + 1]
    return w === NIL ? NILCell : w::cell
end

# PORT: kernel.h FAIL
const FAIL = false
# PORT: kernel.h SUCCEED
const SUCCEED = true
# PORT: kernel.h DONE
macro DONE(goal)
    return :($(esc(goal)) && return SUCCEED)
end
# PORT: kernel.h TRY
macro TRY(goal)
    return :($(esc(goal)) || return FAIL)
end
# PORT: kernel.h EXISTS
macro EXISTS(object)
    return :(isNil($(esc(object))) && return FAIL)
end

# ── the structs ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: kernel.h ABSTRACT_PROGRAM_OBJECT
@ABSTRACT struct ABSTRACT_PROGRAM_OBJECT
    dflags::UInt                   # Debugging flags
end

# PORT: kernel.h ABSTRACT_RECOGNISER
@ABSTRACT struct ABSTRACT_RECOGNISER
    active::BoolObj                # Does accept events?
end

# PORT: kernel.h ABSTRACT_CODE
@ABSTRACT struct ABSTRACT_CODE
    ABSTRACT_PROGRAM_OBJECT
end

# PORT: kernel.h ABSTRACT_FUNCTION
@ABSTRACT struct ABSTRACT_FUNCTION
    ABSTRACT_CODE
end

# PORT: kernel.h ABSTRACT_BINARY_EXPRESSION
@ABSTRACT struct ABSTRACT_BINARY_EXPRESSION
    ABSTRACT_FUNCTION
    left::PceAny                   # Left-hand side
    right::PceAny                  # Right-hand side
end

# PORT: kernel.h ABSTRACT_BINARY_CONDITION
@ABSTRACT struct ABSTRACT_BINARY_CONDITION
    ABSTRACT_CODE
    left::PceAny                   # Left-hand side
    right::PceAny                  # Right-hand side
end

# PORT: kernel.h ABSTRACT_VISUAL
@ABSTRACT struct ABSTRACT_VISUAL
end

# PORT: kernel.h object as PceObject
@NewClass struct PceObject
end

# PORT: kernel.h program_object as ProgramObject
@NewClass struct ProgramObject
    ABSTRACT_PROGRAM_OBJECT
end

# PORT: kernel.h vmi as Vmi
@NewClass struct Vmi
    ABSTRACT_PROGRAM_OBJECT
    name::Name                     # Name of vmi
end

# PORT: kernel.h area as Area
@NewClass struct Area
    x::PceInt                      # position and dimension
    y::PceInt
    w::PceInt
    h::PceInt
end

# PORT: kernel.h atable as Atable
@NewClass struct Atable
    keys::PceVector                # bool vector stating key fields
    names::PceVector               # parameter names of the entries
    tables::PceVector              # hash tables
end

# PORT: kernel.h transform as Transform
@NewClass struct Transform
    xx::Num                        # 2x3 affine matrix:
    xy::Num                        # [ xx xy tx ]
    yx::Num                        # [ yx yy ty ]
    yy::Num                        # mapping (x,y) ->
    tx::Num                        # (xx*x+xy*y+tx,
    ty::Num                        # yx*x+yy*y+ty)
end

# PORT: kernel.h tuple as PceTuple
@NewClass struct PceTuple
    first::PceAny                  # first of tuple
    second::PceAny                 # second element of tuple
end

# PORT: kernel.h ABSTRACT_BEHAVIOUR
@ABSTRACT struct ABSTRACT_BEHAVIOUR
    ABSTRACT_PROGRAM_OBJECT
    name::Name                     # Name of the behaviour
    context::PceAny                # Object or class I belong too
end

# PORT: kernel.h ABSTRACT_VARIABLE
@ABSTRACT struct ABSTRACT_VARIABLE
    ABSTRACT_BEHAVIOUR
    group::Name                    # Conceptual group
    access::Name                   # whether send/get may be used
    type::PceType                  # type of contents
    offset::PceInt                 # offset from base (from 0)
    summary::StringObj             # Summary for variable
    init_function::PceAny          # Function to initialise
    alloc_value::PceAny            # Allocate value of variable
end

# PORT: kernel.h ABSTRACT_METHOD
@ABSTRACT struct ABSTRACT_METHOD
    ABSTRACT_BEHAVIOUR
    group::Name                    # Conceptual group
    types::PceVector               # type checking codes
    summary::StringObj             # Summary of this method
    source::SourceLocation         # Location of def in sources
    message::Code                  # message implementing method
end

# PORT: kernel.h behaviour as Behaviour
@NewClass struct Behaviour
    ABSTRACT_BEHAVIOUR
end

# PORT: kernel.h method as PceMethod
@NewClass struct PceMethod
    ABSTRACT_METHOD
    var"function"::Union{Nothing, SendFunc, GetFunc} # C-function implementing method: one word for both kinds, as C's
end

# PORT: kernel.h send_method as SendMethod
@NewClass struct SendMethod
    ABSTRACT_METHOD
    var"function"::Union{Nothing, SendFunc} # C-function implementing method
end

# PORT: kernel.h get_method as GetMethod
@NewClass struct GetMethod
    ABSTRACT_METHOD
    var"function"::Union{Nothing, GetFunc} # C-function implementing method
    return_type::PceType           # Type of returned value
end

# PORT: kernel.h variable as Variable
@NewClass struct Variable
    ABSTRACT_VARIABLE
end

# PORT: kernel.h attribute as Attribute
@NewClass struct Attribute
    ABSTRACT_PROGRAM_OBJECT
    name::PceAny                   # name of the attribute
    value::PceAny                  # value for the attribute
end

# PORT: kernel.h class_variable as ClassVariable
@NewClass struct ClassVariable
    ABSTRACT_BEHAVIOUR
    type::PceType                  # Type of this variable
    value::PceAny                  # Value of the variable
    cv_default::PceAny             # Default value
    summary::StringObj             # Short documentation
end

# PORT: kernel.h binding as Binding
@NewClass struct Binding
    name::Name                     # name of the binding
    value::PceAny                  # Value of the binding
end

# PORT: kernel.h error as Error
@NewClass struct Error
    id::Name                       # Id of the error
    format::Name                   # Format of the error message
    kind::Name                     # {message,warning,error}
    feedback::Name                 # {inform,print}
end

# PORT: kernel.h chain as Chain
@NewClass struct Chain
    size::PceInt                   # # elements in the chain
    head::Cell                     # first element
    tail::Cell                     # last element
    current::Cell                  # current element
end

# PORT: kernel.h class as Class
@NewClass struct Class
    ABSTRACT_PROGRAM_OBJECT
    name::Name                     # (2) name for this class
    summary::StringObj             # Summary of the class
    creator::Name                  # Created from where?
    super_class::Class             # (abstract) super-class
    sub_classes::Chain             # list of sub-classes
    instance_variables::PceVector  # (7) local variables
    send_methods::Chain            # send methods for this class
    get_methods::Chain             # get methods for this class
    term_names::PceVector          # get method to obtain arguments
    delegate::Chain                # variables I delegate to
    class_variables::Chain         # Class variables of this class
    cloneStyle::Name               # style of clone method
    saveStyle::Name                # special save method
    features::Sheet                # installed features
    no_created::PceInt             # how many were created
    no_freed::PceInt               # how many were freed
    no_reachable::PceInt           # reached by last ->_check
    solid::BoolObj                 # graphicals: OFF by default
    selection_style::Name          # graphicals: feedback selected
    handles::Chain                 # graphicals only: connection pts
    instance_size::PceInt          # Instance size in bytes
    slots::PceInt                  # # instance variables
    source::SourceLocation         # Source location
    changed_messages::Chain        # Trap instance changes
    created_messages::Chain        # Trap instance creation
    freed_messages::Chain          # Trap instance destruction
    un_answer::BoolObj             # Decide on slot assignment
    make_class_message::Code       # Message to build the class
    initialise_method::SendMethod  # Initialise instance
    send_catch_all::SendMethod     # Catch failed sends
    get_catch_all::GetMethod       # Catch failed gets
    convert_method::GetMethod      # Convert to this type
    lookup_method::GetMethod       # Reusable object-lookup
    resolve_method_message::Code   # Lazy definition of methods
    send_table::HashTable          # hash-table of send methods
    get_table::HashTable           # hash-table of get methods
    local_table::HashTable         # hash-table of instance variables
    class_variable_table::HashTable # hash-table of class-variables
    instances::HashTable           # hash-table holding the instances
    realised::BoolObj              # Class has been realised?
    init_variables::Name           # How to initialise slots
    proto::Union{Nothing, instance_proto} # Prototype instance
    tree_index::Int                # Index in depth-first tree
    neighbour_index::Int           # Index of my neighbour
    get_function::Union{Nothing, GetFunc} # `Get' on Code objects
    send_function::Union{Nothing, SendFunc} # `Send' on Code objects
    saveFunction::Union{Nothing, SendFunc} # function handling saveFile
    loadFunction::Union{Nothing, SendFunc} # function handling loadFile
    cloneFunction::Union{Nothing, SendFunc} # function to clone object
    redrawFunction::Union{Nothing, SendFunc} # redraw a graphical
    changedFunction::Union{Nothing, SendFunc} # Trap instance changes
    in_event_area_function::Union{Nothing, SendFunc} # Test if event is in area
    make_class_function::Union{Nothing, SendFunc} # makeClass function pointer
    boot::Int                      # When booting: #pce-slots; else 0
    c_declarations::Union{Nothing, classdecl} # Non-object declarations
end

# PORT: kernel.h type as PceType
@NewClass struct PceType
    ABSTRACT_PROGRAM_OBJECT
    kind::Name                     # Kind of type
    fullname::Name                 # Logical name of the type
    argument_name::Name            # Name of the argument
    supers::Chain                  # Super-types
    context::PceAny                # Context argument for functions
    vector::BoolObj                # Method: vector of these
    validate_function::Int         # Function to check the type
    translate_function::Union{Nothing, GetFunc} # Function to convert the type
end

# PORT: kernel.h constraint as Constraint
@NewClass struct Constraint
    from::PceAny                   # 'From' object of constraint
    to::PceAny                     # 'To' object of constraint
    relation::Relation             # relation they have
    locked::Name                   # locked fro further messages?
end

# PORT: kernel.h date as Date
@NewClass struct Date
    date::Int                      # Unix view of time (C: a union with the slot word)
end

# PORT: kernel.h dict as PceDict
@NewClass struct PceDict
    browser::PceAny                # browser showing contents
    members::Chain                 # list of dict_items
    table::HashTable               # hash table for associative lookup
    sort_by::Code                  # Sort cirterium
end

# PORT: kernel.h dictitem as DictItem
@NewClass struct DictItem
    ABSTRACT_VISUAL
    key::PceAny                    # key (often same as label)
    label::CharArray               # label displayed in browser
    object::PceAny                 # associated object (often a sheet)
    style::Name                    # Display style
    index::PceInt                  # index number (0 upwards)
    dict::PceDict                  # dict object in which item resides
end

# PORT: kernel.h divide as Divide
@NewClass struct Divide
    ABSTRACT_BINARY_EXPRESSION
end

# PORT: kernel.h equation as Equation
@NewClass struct Equation
    ABSTRACT_BINARY_CONDITION
end

# PORT: kernel.h binary_expression as BinaryExpression
@NewClass struct BinaryExpression
    ABSTRACT_BINARY_EXPRESSION
end

# PORT: kernel.h unary_expression as UnaryExpression
@NewClass struct UnaryExpression
    ABSTRACT_FUNCTION
    argument::PceAny               # The operand
end

# PORT: kernel.h binary_condition as BinaryCondition
@NewClass struct BinaryCondition
    ABSTRACT_BINARY_CONDITION
end

# PORT: kernel.h handle as Handle
@NewClass struct Handle
    xPosition::PceAny              # X position of handle
    yPosition::PceAny              # Y position of handle
    kind::Name                     # Kind of handle
    name::Name                     # Logical nam of connection
end

# PORT: kernel.h modifier as Modifier
@NewClass struct Modifier
    shift::Name                    # {up,down,@default}
    control::Name                  # {up,down,@default}
    meta::Name                     # {up,down,@default}
    gui::Name                      # {up,down,@default}
end

# PORT: kernel.h ABSTRACT_GESTURE
@ABSTRACT struct ABSTRACT_GESTURE
    ABSTRACT_RECOGNISER
    button::Name                   # {left,middle,right}
    modifier::Modifier             # shift-control-meta
    condition::Code                # Additional conditions
    status::Name                   # {inactive, ...}
    cursor::PceAny                 # Cursor while acitive
    drag_scroll::Name              # Scroll when dragging out
    drag_scroll_timer::PceTimer    # Associated timer
    drag_scroll_event::EventObj    # Last event for drag-scroll
end

# PORT: kernel.h gesture as Gesture
@NewClass struct Gesture
    ABSTRACT_GESTURE
end

# PORT: kernel.h handler as Handler
@NewClass struct Handler
    ABSTRACT_RECOGNISER
    event::Name                    # type of event handled by handler
    message::Code                  # message associated with handler
    region::RegionObj              # region of the receiver
end

# PORT: kernel.h handlergroup as HandlerGroup
@NewClass struct HandlerGroup
    ABSTRACT_RECOGNISER
    members::Chain                 # Handlers of the group
end

# PORT: kernel.h ABSTRACT_HASH_TABLE
@ABSTRACT struct ABSTRACT_HASH_TABLE
    refer::Name                    # Maintain references
    size::PceInt                   # # symbols in table
    buckets::Int                   # # buckets in symbol-array
    symbols::Union{Nothing, Vector{symbol}}        # Symbol-array
end

# PORT: kernel.h hash_table as HashTable
@NewClass struct HashTable
    ABSTRACT_HASH_TABLE
end

# PORT: kernel.h chain_table as ChainTable
@NewClass struct ChainTable
    ABSTRACT_HASH_TABLE
end

# PORT: kernel.h hyper as Hyper
@NewClass struct Hyper
    ABSTRACT_PROGRAM_OBJECT
    from::PceAny                   # first linked object
    to::PceAny                     # second linked object
    forward_name::Name             # name of the link from <-from
    backward_name::Name            # name of the link from <-to
end

# PORT: kernel.h identity as Identity
@NewClass struct Identity
    from::Name                     # selector of 'from' object
    to::Name                       # selector of 'to' object
end

# PORT: kernel.h minus as Minus
@NewClass struct Minus
    ABSTRACT_BINARY_EXPRESSION
end

# PORT: kernel.h ABSTRACT_SOURCE_SINK
@ABSTRACT struct ABSTRACT_SOURCE_SINK
    encoding::Name                 # used encoding
end

# PORT: kernel.h ABSTRACT_CHAR_ARRAY
@ABSTRACT struct ABSTRACT_CHAR_ARRAY
    data::PceString                # the represented data
end

# PORT: kernel.h char_array as CharArray
@NewClass struct CharArray
    ABSTRACT_CHAR_ARRAY
end

# PORT: kernel.h name as Name
@NewClass struct Name
    ABSTRACT_CHAR_ARRAY
end

# PORT: kernel.h string as StringObj
@NewClass struct StringObj
    ABSTRACT_CHAR_ARRAY
end

# PORT: kernel.h source_sink as SourceSink
@NewClass struct SourceSink
    ABSTRACT_SOURCE_SINK
end

# PORT: kernel.h number as PceNumber
@NewClass struct PceNumber
    value::Int                     # value of the number
end

# PORT: kernel.h pce as Pce
@NewClass struct Pce
    debugging::BoolObj             # debugging? (watching spy points)
    trap_errors::BoolObj           # Trap tracer on errors
    last_error::Name               # Last error occurred
    catched_errors::Chain          # Stack of catched error-id's
    catch_error_signals::BoolObj   # Catch Unix signals
    exit_messages::Chain           # Called on exit
    exception_handlers::Sheet      # exception-name --> code
    home::Name                     # Home directory
    defaults::SourceSink           # Location to load defaults from
    user_defaults::SourceSink      # ... and the user's, or @nil
    application_data::Directory    # User application data
    version::Name                  # Version number of PCE
    machine::Name                  # Architecture
    operating_system::Name         # Name of operating system
    window_system::Name            # x11, windows or sdl
    window_system_version::PceInt  # 10000*Major+100*Minor+Patch
    window_system_driver::Name     # Backend driver
    features::Chain                # Installed features
end

# PORT: kernel.h plus as Plus
@NewClass struct Plus
    ABSTRACT_BINARY_EXPRESSION
end

# PORT: kernel.h ABSTRACT_POINT
@ABSTRACT struct ABSTRACT_POINT
    x::PceInt                      # the x- and y-coordinates
    y::PceInt
end

# PORT: kernel.h point as Point
@NewClass struct Point
    ABSTRACT_POINT
end

# PORT: kernel.h ABSTRACT_HOST
@ABSTRACT struct ABSTRACT_HOST
    language::Name                 # Prolog, Lisp, ...
    system::Name                   # host system we are connected to
    callBack::BoolObj              # if @on can be called directly
    messages::Chain                # messages waiting in queue
end

# PORT: kernel.h host as Host
@NewClass struct Host
    ABSTRACT_HOST
end

# PORT: kernel.h host_data as HostData
@NewClass struct HostData
    handle::hostHandle             # the host handle
end

# PORT: kernel.h real as PceReal
@NewClass struct PceReal
    value::Float64                 # can store in one slot (C: REAL_IN_ONE)
end

# PORT: kernel.h recogniser as Recogniser
@NewClass struct Recogniser
    ABSTRACT_RECOGNISER
end

# PORT: kernel.h region as RegionObj
@NewClass struct RegionObj
    x::PceAny                      # describe x of region
    y::PceAny                      # describe y of region
    w::PceAny                      # describe w of region
    h::PceAny                      # describe h of region
end

# PORT: kernel.h relation as Relation
@NewClass struct Relation
end

# PORT: kernel.h size as Size
@NewClass struct Size
    w::PceInt                      # width and height
    h::PceInt
end

# PORT: kernel.h ABSTRACT_SHEET
@ABSTRACT struct ABSTRACT_SHEET
    attributes::Chain              # list of attributes
end

# PORT: kernel.h sheet as Sheet
@NewClass struct Sheet
    ABSTRACT_SHEET
end

# PORT: kernel.h source_location as SourceLocation
@NewClass struct SourceLocation
    file_name::Name                # Name of the file
    line_no::PceInt                # Line of the source location
    line_pos::PceInt               # Position in line
    length::PceInt                 # Length of range
end

# PORT: kernel.h spatial as Spatial
@NewClass struct Spatial
    xFrom::Equation                # X reference point of from
    yFrom::Equation                # Y reference point of from
    xTo::Equation                  # X reference point of to
    yTo::Equation                  # Y reference point of to
    wTo::Equation                  # W of to
    hTo::Equation                  # H of to
end

# PORT: kernel.h times as Times
@NewClass struct Times
    ABSTRACT_BINARY_EXPRESSION
end

# PORT: kernel.h ABSTRACT_VECTOR
@ABSTRACT struct ABSTRACT_VECTOR
    offset::PceInt                 # index of element 0 of array
    size::PceInt                   # number of valid entries
    allocated::PceInt              # # allocated cells
    elements::Union{Nothing, Vector{PceAny}}       # array of elements
end

# PORT: kernel.h vector as PceVector
@NewClass struct PceVector
    ABSTRACT_VECTOR
end

# PORT: kernel.h visual as VisualObj
@NewClass struct VisualObj
    ABSTRACT_VISUAL
end

# PORT: kernel.h ABSTRACT_CONSTANT
@ABSTRACT struct ABSTRACT_CONSTANT
    name::Name                     # Name of the constant
    summary::StringObj             # Summary description
end

# PORT: kernel.h constant as Constant
@NewClass struct Constant
    ABSTRACT_CONSTANT
end

# PORT: kernel.h boolean as BoolObj
@NewClass struct BoolObj
    ABSTRACT_CONSTANT
end

# PORT: kernel.h code as Code
@NewClass struct Code
    ABSTRACT_CODE
end

# PORT: kernel.h function as PceFunction
@NewClass struct PceFunction
    ABSTRACT_FUNCTION
end

# PORT: kernel.h quote_function as QuoteFunction
@NewClass struct QuoteFunction
    var"function"::PceFunction     # the function quoted
end

# PORT: kernel.h ABSTRACT_AND
@ABSTRACT struct ABSTRACT_AND
    ABSTRACT_CODE
    members::Chain                 # members of the and
end

# PORT: kernel.h and as And
@NewClass struct And
    ABSTRACT_AND
end

# PORT: kernel.h assignment as Assignment
@NewClass struct Assignment
    ABSTRACT_CODE
    var::Var                       # Variable to bind
    value::PceAny                  # Value (or function)
    scope::Name                    # Local or global binding
end

# PORT: kernel.h var as Var
@NewClass struct Var
    ABSTRACT_FUNCTION
    name::Name                     # Name of the variable
    type::PceType                  # Type of the variable
    global_value::PceAny           # Initial or global value
end

# PORT: kernel.h obtain as Obtain
@NewClass struct Obtain
    ABSTRACT_FUNCTION
    receiver::PceAny               # receiver of the message
    selector::Name                 # selector of the message
    arguments::PceVector           # argument vector of the message
    context::PceAny                # Host context
end

# PORT: kernel.h create_obj as Create
@NewClass struct Create
    ABSTRACT_FUNCTION
    c_class::Class                 # Class to create instance from
    arguments::PceVector           # Initialisation arguments
end

# PORT: kernel.h message as Message
@NewClass struct Message
    ABSTRACT_CODE
    receiver::PceAny               # receiver of the message
    selector::Name                 # selector of the message
    arg_count::PceInt              # number of arguments
    arguments::PceAny              # argument vector of the message (type "code_vector|any|function*")
    context::PceAny                # Host context
end

# PORT: kernel.h block as Block
@NewClass struct Block
    ABSTRACT_AND
    parameters::PceVector          # formal-parameter-list
end

# PORT: kernel.h if_obj as If
@NewClass struct If
    ABSTRACT_CODE
    condition::Code                # codition of the `if'
    then_branch::Code              # if condition succeeds
    else_branch::Code              # if condition fails
end

# PORT: kernel.h while_obj as While
@NewClass struct While
    ABSTRACT_CODE
    condition::Code                # condition of the `while'
    body::Code                     # body of the `while'
end

# PORT: kernel.h equal as Equal
@NewClass struct Equal
    ABSTRACT_CODE
    left::PceAny
    right::PceAny
end

# PORT: kernel.h non_equal as NonEqual
@NewClass struct NonEqual
    ABSTRACT_CODE
    left::PceAny
    right::PceAny
end

# PORT: kernel.h or as Or
@NewClass struct Or
    ABSTRACT_CODE
    members::Chain                 # members of the or
end

# PORT: kernel.h not as Not
@NewClass struct Not
    ABSTRACT_CODE
    argument::Code                 # Its argument
end

# PORT: kernel.h progn as Progn
@NewClass struct Progn
    ABSTRACT_FUNCTION
    members::Chain                 # statements
end

# PORT: kernel.h when as When
@NewClass struct When
    ABSTRACT_FUNCTION
    condition::Code                # codition of the `when'
    then_branch::PceAny            # value if condition succeeds (type "any|function")
    else_branch::PceAny            # value if condition fails
end

# PORT: kernel.h ON
const ON = BoolObj(BoolOn)
# PORT: kernel.h OFF
const OFF = BoolObj(BoolOff)

# PORT: kernel.h symbol
mutable struct symbol
    name::PceAny
    value::PceAny
end

# PORT: kernel.h LocalString
"C's macro declares its first argument: `s = LocalString(iswide, size)`."
LocalString(iswide::Bool, size::Int)::PceString =
    fstr_inithdr(
        PceString(), iswide, iswide ? zeros(charW, size) : zeros(charA, size), size
    )

# ── class declarations ─────────────────────────────────────────────────────────────────────────────────────

# PORT: kernel.h instance_proto
mutable struct instance_proto
    size::Int                      # Size of the prototype (bytes)
    proto::instance
end
# PORT: kernel.h _vardecl as vardecl
struct vardecl
    name::Name
    type::Union{Nothing, String}
    flags::Int                     # IV_<flag> bitwise or
    context::Union{Nothing, SendFunc}
    group::PceAny
    summary::Union{Nothing, String}
end
"The `types` of a method row: none, one type or one per argument (C: `void *`)."
const DeclTypes = Union{Nothing, String, Vector{String}}
# PORT: kernel.h _senddecl as senddecl
struct senddecl
    name::Name
    arity::Int
    types::DeclTypes
    var"function"::Union{Nothing, SendFunc}
    group::PceAny
    summary::Union{Nothing, String}
end
# PORT: kernel.h _getdecl as getdecl
struct getdecl
    name::Name
    arity::Int
    rtype::Union{Nothing, String}
    types::DeclTypes
    var"function"::Union{Nothing, GetFunc}
    group::PceAny
    summary::Union{Nothing, String}
end
"C's `(char *)(-1)`, the type RC_REFINE of a class variable row."
struct rc_refine end
# PORT: kernel.h _classvardecl as classvardecl
struct classvardecl
    name::Name
    type::Union{Nothing, String, rc_refine}
    value::Union{Nothing, String}
    summary::Union{Nothing, String}
end
# PORT: kernel.h _classdecl as classdecl
"C keeps the four counts beside the arrays; here they are `length` of the vectors, read by the same names."
struct classdecl
    variables::Vector{vardecl}
    send_methods::Vector{senddecl}
    get_methods::Vector{getdecl}
    class_variables::Vector{classvardecl}
    term_arity::Int                # Arity of term description
    term_names::Vector{Name}       # Array of term-names
    source_file::String            # Name of the source-file
end
function Base.getproperty(d::classdecl, s::Symbol)
    s === :nvar && return length(getfield(d, :variables))
    s === :nsend && return length(getfield(d, :send_methods))
    s === :nget && return length(getfield(d, :get_methods))
    s === :nclassvars && return length(getfield(d, :class_variables))
    return getfield(d, s)
end
_decls(::Type{T}, v::Union{Nothing, Vector}) where {T} =
    v === nothing ? T[] : convert(Vector{T}, v)
# PORT: kernel.h ClassDecl
macro ClassDecl(vs, ss, gs, rs, ta, tn)
    file = string(__source__.file)
    return :(ClassDecl(
        $(esc(vs)), $(esc(ss)), $(esc(gs)), $(esc(rs)), $(esc(ta)), $(esc(tn)), $file
    ))
end
"`ClassDecl(vars, sends, gets, classvars, term_arity, term_names)`; an empty table is `nothing`."
ClassDecl(vs, ss, gs, rs, ta::Int, tn, file::String="") = classdecl(
    _decls(vardecl, vs), _decls(senddecl, ss), _decls(getdecl, gs),
    _decls(classvardecl, rs),
    ta, _decls(Name, tn), file
)

# PORT: kernel.h IV_NONE
const IV_NONE = 0x00               # No access, nothing
# PORT: kernel.h IV_GET
const IV_GET = 0x01
# PORT: kernel.h IV_SEND
const IV_SEND = 0x02
# PORT: kernel.h IV_BOTH
const IV_BOTH = IV_GET | IV_SEND
# PORT: kernel.h IV_SUPER
const IV_SUPER = 0x04
# PORT: kernel.h IV_STORE
const IV_STORE = 0x08
# PORT: kernel.h IV_FETCH
const IV_FETCH = 0x10
# PORT: kernel.h IV_REDEFINE
const IV_REDEFINE = 0x20
# PORT: kernel.h RC_REFINE
const RC_REFINE = rc_refine()

_sendfunc(::Nothing) = nothing
_sendfunc(f::SendFunc) = f
_sendfunc(f::Function) = SendFunc(f)
_getfunc(::Nothing) = nothing
_getfunc(f::GetFunc) = f
_getfunc(f::Function) = GetFunc(f)
# PORT: kernel.h SM
SM(n, a, t, f, g, s) = senddecl(n, a, t, _sendfunc(f), g, s)
# PORT: kernel.h GM
GM(n, a, r, t, f, g, s) = getdecl(n, a, r, t, _getfunc(f), g, s)
# PORT: kernel.h RC as classvarRC
"C has the macro `RC` and the class pointer `RC` (unix.h): `RC(n, t, d, s)` is a method of the type, added in h/unix.jl."
classvarRC(n, t, d, s) = classvardecl(n, t, d, s)
# PORT: kernel.h IV
IV(n, t, f, g, s) = vardecl(n, t, f, nothing, g, s)
# PORT: kernel.h SV
SV(n, t, f, c, g, s) = vardecl(n, t, f, _sendfunc(c), g, s)

# PORT: kernel.h class_definition
struct class_definition
    name::Name
    super::PceAny                  # Name of the super-class
    makefunction::SendFunc         # Built the class
    var"global"::Union{Nothing, Symbol}    # The field of `GD` that holds the class (C: pointer to the variable)
    summary::Union{Nothing, String}
end

# ── C's <math.h> ────────────────────────────────────────────────────────────────────────────────────────────
# ORIGINAL: xpce's C calls the functions of glibc's libm; Julia's own differ from them in the last digit of some results. The kernel's
# arithmetic calls the same library (src/pl-arith.jl, LIBM).

using ..LogicKernel: LIBM

c_sin(x::Real)::Float64 = ccall((:sin, LIBM), Float64, (Float64,), x)
c_cos(x::Real)::Float64 = ccall((:cos, LIBM), Float64, (Float64,), x)
c_tan(x::Real)::Float64 = ccall((:tan, LIBM), Float64, (Float64,), x)
c_asin(x::Real)::Float64 = ccall((:asin, LIBM), Float64, (Float64,), x)
c_acos(x::Real)::Float64 = ccall((:acos, LIBM), Float64, (Float64,), x)
c_exp(x::Real)::Float64 = ccall((:exp, LIBM), Float64, (Float64,), x)
c_log(x::Real)::Float64 = ccall((:log, LIBM), Float64, (Float64,), x)
c_cbrt(x::Real)::Float64 = ccall((:cbrt, LIBM), Float64, (Float64,), x)
c_atan2(y::Real, x::Real)::Float64 =
    ccall((:atan2, LIBM), Float64, (Float64, Float64), y, x)
c_pow(x::Real, y::Real)::Float64 = ccall((:pow, LIBM), Float64, (Float64, Float64), x, y)
c_hypot(x::Real, y::Real)::Float64 =
    ccall((:hypot, LIBM), Float64, (Float64, Float64), x, y)
c_hypotf(x::Real, y::Real)::Float32 =
    ccall((:hypotf, LIBM), Float32, (Float32, Float32), x, y)

# ── names ─────────────────────────────────────────────────────────────────────────────────────────────────

"C's `struct name builtin_names[]`, filled by h/names.jl; `initNamesPass1` and `initNamesPass2` complete the objects."
const builtin_names = Name[]
"One built-in name in static storage (name.c: BUILTIN_NAME), its text is Latin-1 without a terminating NUL."
function BUILTIN_NAME(s::String)::Name
    n = Name(static_instance(slotcount(Name)))
    n.data = PceString(0, false, false, 0, Vector{charA}(codeunits(s)))
    push!(builtin_names, n)
    return n
end
# PORT: kernel.h isName
@inline isName(name)::Bool = isObject(name) && onFlag(name, F_ISNAME)
# PORT: kernel.h notName
@inline notName(name)::Bool = !isName(name)
# PORT: kernel.h equalName
@inline equalName(a, b)::Bool = EQ(a, b)
# PORT: kernel.h strName
"The bytes of a narrow name as a `String` (C: `char *`), not converted to UTF-8."
function strName(s)::String
    d = Name(s).data
    return String(d.s_textA[(d.offset + 1):(d.offset + d.s_size)])
end
"C's cast `(Name)ca` of a `CharArray` that may be NULL."
_castname(ca)::Union{Nothing, Name} = ca === nothing ? nothing : Name(instance(ca))
# PORT: kernel.h getAppendName
getAppendName(n, s) = _castname(getAppendCharArray(n, s))
# PORT: kernel.h getSubName
getSubName(n, f, t) = _castname(getSubCharArray(n, f, t))

# ── variables of code objects ───────────────────────────────────────────────────────────────────────────────

# PORT: kernel.h Arg
@inline Arg(i::Int)::Var = GD.ARG[i]
# PORT: kernel.h setVar
@inline setVar(v, val) = (Var(v).value=val; nothing)
# PORT: kernel.h var_binding
mutable struct var_binding
    variable::Union{Nothing, Var}
    value::PceAny
end
var_binding() = var_binding(nothing, nothing)
# PORT: kernel.h BINDINGBLOCKSIZE
const BINDINGBLOCKSIZE = 8
# PORT: kernel.h var_extension
mutable struct var_extension
    allocated::Int
    bindings::Vector{var_binding}  # `allocated` of them; index i is C's bindings[i-1]
end
# PORT: kernel.h var_environment
mutable struct var_environment
    parent::Union{Nothing, var_environment}
    size::Int
    const bindings::Vector{var_binding}
    extension::Union{Nothing, var_extension}
end
var_environment(parent) =
    var_environment(parent, 0, [var_binding() for _ in 1:BINDINGBLOCKSIZE], nothing)
# PORT: kernel.h withLocalVars
macro withLocalVars(code)
    return quote
        local td = TheThreadData()
        td.var_environment = var_environment(td.var_environment)
        $(esc(code))
        popVarEnvironment()
    end
end
"The binding of `av[1:ac]` to @arg1 …, the first half of C's macro `withArgs`."
function pushArgs(ac::Int, av::AbstractVector)::Nothing
    td = TheThreadData()
    env = var_environment(td.var_environment)
    td.var_environment = env
    if ac <= BINDINGBLOCKSIZE
        for i in 1:ac
            v = convert(PceAny, av[i])
            b = env.bindings[i]
            b.variable = GD.ARG[i]
            b.value = v
            isObject(v) && addCodeReference(v)
        end
        env.size = ac
    else
        for i in 1:ac
            assignVar(Arg(i), av[i], DEFAULT)
        end
    end
    return nothing
end
# PORT: kernel.h withArgs
macro withArgs(ac, av, code)
    return quote
        pushArgs($(esc(ac)), $(esc(av)))
        $(esc(code))
        popVarEnvironment()
    end
end
# PORT: kernel.h withReceiver
macro withReceiver(r, c, code)
    return quote
        @withLocalVars begin
            assignVar(GD.RECEIVER, $(esc(r)), NAME_local)
            assignVar(GD.RECEIVER_CLASS, $(esc(c)), NAME_local)
            $(esc(code))
        end
    end
end

# PORT: kernel.h AnswerMark
const AnswerMark = Int
# PORT: kernel.h to_cell
mutable struct to_cell
    above::Union{Nothing, to_cell} # Towards the top, or NULL
    next::Union{Nothing, to_cell}  # Next of the stack
    value::PceAny                  # Object there
    index::AnswerMark              # Index of the mark
end
# PORT: kernel.h answer_table
mutable struct answer_table
    cells::Vector{Union{Nothing, to_cell}}
    size::Int
    count::Int
end
# PORT: kernel.h markAnswerStack
@inline markAnswerStack()::AnswerMark = TheThreadData().answer_stack.index
# PORT: kernel.h rewindAnswerStack
@inline rewindAnswerStack(mark::AnswerMark, obj) = (
    mark != TheThreadData().answer_stack.index && _rewindAnswerStack(mark, obj); nothing
)

# ── pointers as integers ────────────────────────────────────────────────────────────────────────────────────

# PORT: kernel.h longToPointer
"The object at C's address `i * sizeof(void *)`, `nothing` where no object is."
longToPointer(i::Int)::Union{Nothing, instance} = objectAt((i * 8) % UInt)
# PORT: kernel.h IntToPointer
IntToPointer(i)::Union{Nothing, instance} = longToPointer(valInt(i))
# PORT: kernel.h PointerToCInt
PointerToCInt(p)::UInt = div(instance(p).address, 8)
"A cell has no address of its own: Julia's, which does not move. The way back is `IntToCell` (adt/chain.jl)."
PointerToCInt(p::cell)::UInt = div(UInt(pointer_from_objref(p)), 8)
# PORT: kernel.h PointerToInt
PointerToInt(p)::TaggedNum = toInt(PointerToCInt(p))

# PORT: kernel.h CTE_OK
const CTE_OK = 0                   # CheckType success
# PORT: kernel.h CTE_OBTAINER_FAILED
const CTE_OBTAINER_FAILED = 1      # Obtainer failed

# ── loops ──────────────────────────────────────────────────────────────────────────────────────────────────

"C's array of the chain's values with a code reference on every object, the first half of `for_chain`."
function chainArray(ch)::Vector{PceAny}
    array = PceAny[]
    c = Chain(ch).head
    while notNil(c)
        v = c.value
        push!(array, v)
        isObject(v) && addCodeReference(v)
        c = c.next
    end
    return array
end
# PORT: kernel.h copyArgs
@inline function copyArgs(n::Int, f::AbstractVector, t::AbstractVector)::Nothing
    for i in 1:n
        t[i] = f[i]
    end
    return nothing
end
# PORT: kernel.h for_chain
macro for_chain(ch, val, code)
    v, X = gensym(:_v), @__MODULE__
    return esc(
        quote
            for $v in $X.chainArray($ch)
                $val = $v
                if $X.nonObject($val) || !$X.isFreedObj($val)
                    $code
                end
                $X.isObject($val) && $X.delCodeReference($val)
            end
        end
    )
end
# PORT: kernel.h for_vector
macro for_vector(v, val, code)
    iv, X = gensym(:_iv), @__MODULE__
    return esc(quote
        for $iv in 1:$X.valInt($v.size)
            $val = ($v.elements::Vector{$X.PceAny})[$iv]
            $code
        end
    end)
end
# PORT: kernel.h for_vector_i
macro for_vector_i(v, val, i, code)
    iv, offv, X = gensym(:_iv), gensym(:_offv), @__MODULE__   # hidden names of this loop alone, as in C's block
    return esc(quote
        local $offv = $X.valInt($v.offset) + 1
        for $iv in 1:$X.valInt($v.size)
            local $i = $iv - 1 + $offv
            $val = ($v.elements::Vector{$X.PceAny})[$iv]
            $code
        end
    end)
end
# PORT: kernel.h for_hash_table
macro for_hash_table(ht, var, code)
    iht, X = gensym(:_iht), @__MODULE__
    return esc(quote
        for $iht in 1:($ht.buckets)
            local $var = ($ht.symbols::Vector{$X.symbol})[$iht]
            if $var.name !== nothing
                $code
            end
        end
    end)
end
# PORT: kernel.h for_cell
"`@for_cell c ch begin … end`: the body may remove `c`; `continue` goes on with the next cell, and `c` is NIL after a full walk."
macro for_cell(c, ch, code)
    q, X = gensym(:_q), @__MODULE__                # q: read before the body, C's `Cell _q` of this loop alone
    return esc(quote
        local $q = $ch.head
        while true
            $c = $q
            $X.notNil($c) || break
            $q = $c.next
            $code
        end
    end)
end

# PORT: kernel.h LEFTHAND
LEFTHAND(e) = BinaryExpression(e).left
# PORT: kernel.h RIGHTHAND
RIGHTHAND(e) = BinaryExpression(e).right
# PORT: kernel.h OrientationArea
OrientationArea(w::Int, h::Int)::Name =
    if w >= 0
        (h >= 0 ? NAME_northWest : NAME_southWest)
    else
        (h >= 0 ? NAME_northEast : NAME_southEast)
    end
# PORT: kernel.h OrientateArea
"C's macro assigns to its arguments: `x, y, w, h = OrientateArea(x, y, w, h, d)`."
function OrientateArea(x::Int, y::Int, w::Int, h::Int, d)::NTuple{4, Int}
    if equalName(d, NAME_northWest)
        w < 0 && ((x, w) = (x + w + 1, -w))
        h < 0 && ((y, h) = (y + h + 1, -h))
    elseif equalName(d, NAME_southWest)
        w < 0 && ((x, w) = (x + w + 1, -w))
        h > 0 && ((y, h) = (y + h - 1, -h))
    elseif equalName(d, NAME_northEast)
        w > 0 && ((x, w) = (x + w - 1, -w))
        h < 0 && ((y, h) = (y + h + 1, -h))
    elseif equalName(d, NAME_southEast)
        w > 0 && ((x, w) = (x + w - 1, -w))
        h > 0 && ((y, h) = (y + h - 1, -h))
    end
    return (x, y, w, h)
end
# PORT: kernel.h NormaliseArea
"`x, y, w, h = NormaliseArea(x, y, w, h)`."
function NormaliseArea(
    x::T, y::T, w::T, h::T
)::NTuple{4, T} where {T <: Union{Int, Float64}}
    w < 0 && ((x, w) = (x + w + 1, -w))
    h < 0 && ((y, h) = (y + h + 1, -h))
    return (x, y, w, h)
end

# ── debugging, calling ───────────────────────────────────────────────────────────────────────────────────────

# PORT: kernel.h DEBUGGING
@inline DEBUGGING(subject)::Bool = GD.PCEdebugging && pceDebugging(subject)
# PORT: kernel.h DEBUG
macro DEBUG(subject, goal)
    return :(DEBUGGING($(esc(subject))) && ($(esc(goal)); nothing))
end
# PORT: kernel.h DEBUG_BOOT
macro DEBUG_BOOT(goal)
    return :(GD.PCEdebugBoot && ($(esc(goal)); nothing))
end
# PORT: kernel.h sendv
@inline sendv(rec, sel, ac::Int, av)::Bool = vm_send(rec, sel, nothing, ac, av)
# PORT: kernel.h getv
@inline getv(rec, sel, ac::Int, av)::PceAny = vm_get(rec, sel, nothing, ac, av)
# PORT: kernel.h FixSendFunctionClass
@inline FixSendFunctionClass(cl, m) =
    (cl.send_function === nothing && fixSendFunctionClass(cl, m); nothing)
# PORT: kernel.h FixGetFunctionClass
@inline FixGetFunctionClass(cl, m) =
    (cl.get_function === nothing && fixGetFunctionClass(cl, m); nothing)
# PORT: kernel.h unboundedKey
@inline unboundedKey(x::TaggedNum)::UInt = x.u >> 1
@inline unboundedKey(x::Union{instance, PcePtr})::UInt = instance(x).address >> 2
# PORT: kernel.h hashKey
@inline hashKey(name, buckets::Int)::Int = Int(unboundedKey(name) & UInt(buckets - 1))
