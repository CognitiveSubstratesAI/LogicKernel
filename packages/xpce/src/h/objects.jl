# ORIGINAL: how C's object memory is held in Julia: the record of every xpce object, the typed views that stand for C's
# struct pointers, the slot words that are no object, and the macros @ABSTRACT, @NewClass, @pce and @assign. C needs no code
# for this (struct layouts, casts, function pointers); the rules are packages/xpce/CONVENTION.md, sections 3 to 5.

"A slot word that is no `Any`: a number, a C pointer or an embedded struct (C reads it by the field's type)."
abstract type AlienWord end

"The word of a field of type `T` that is no `Any`. Immutable: storing makes a new one, so copied slots share nothing."
struct Alien{T} <: AlienWord
    v::T
end

"The number behind C's `Int` and `Num`: the bits of a double with the lowest one set (`toNum`, `valNum`)."
struct TaggedNum
    u::UInt
end

"""
    instance(flags, references, address, nslots)

C's `struct instance`, the one record of every object. `slots[i+1]` is C's `slots[i]`; `class` is set by `initHeaderObj`;
`address` stands for the C address (references as `@123`, hashing).
"""
mutable struct instance
    flags::UInt
    references::UInt
    const address::UInt
    const slots::Vector{Union{Nothing, TaggedNum, instance, AlienWord}}
    class::instance
    function instance(flags::UInt, references::UInt, address::UInt, nslots::Int)
        slots = Vector{Union{Nothing, TaggedNum, instance, AlienWord}}(nothing, nslots)
        return new(flags, references, address, slots)
    end
end
const Instance = instance

"C's `Any`: `nothing` is NULL."
const PceAny = Union{Nothing, TaggedNum, instance}
"C's `Int`, which is a typedef of `Any`: a parameter or field of this type often holds DEFAULT, NIL or a function."
const PceInt = PceAny
"C's `Num`, a typedef of `Any` too."
const Num = PceAny
const SlotWord = Union{Nothing, TaggedNum, instance, AlienWord}

"A C pointer to one of the structs `NewClass` declares: a view of the record, made by `T(x)` as C casts `(T)x`."
abstract type PcePtr end

(::Type{T})(p::PcePtr) where {T <: PcePtr} = T(getfield(p, :o))

# C casts a pointer without looking at it and the use that follows fails on NULL or on a tagged integer; a view is made of a
# record only, so ours fails at the cast, with the error of a method that is not there. These arms raise that error themselves,
# so that the analysis of the package reads them as C's casts and not as calls with no method.
@noinline no_method(f, @nospecialize(x)) = throw(MethodError(f, (x,)))

# One method for every kind: a header helper (`onFlag`, `classOfObject`, …) takes an object of no known type, and a call with more
# than two methods to choose from is a runtime dispatch there.
@inline instance(@nospecialize(x))::instance =
    if x isa instance
        x
    elseif x isa PcePtr
        getfield(x, :o)::instance
    else
        no_method(instance, x)
    end
(::Type{T})(x::Union{Nothing, TaggedNum}) where {T <: PcePtr} = no_method(T, x)

# An object reaches every class and through it every other object: Julia's own `show` would print all of xpce.
Base.show(io::IO, o::instance) = print(io, "instance(0x", string(o.address; base=16), ")")
Base.show(io::IO, p::PcePtr) =
    print(io, nameof(typeof(p)), "(0x", string(instance(p).address; base=16), ")")

# C converts between `Any` and the pointer types without a cast; Julia calls `convert` in the same places (typed locals,
# declared results, fields) and @pce adds the arguments.
Base.convert(::Type{T}, p::T) where {T <: PcePtr} = p
Base.convert(::Type{T}, p::PcePtr) where {T <: PcePtr} = T(getfield(p, :o))
Base.convert(::Type{T}, o::instance) where {T <: PcePtr} = T(o)
Base.convert(::Type{T}, x::Union{Nothing, TaggedNum}) where {T <: PcePtr} =
    no_conversion(T, x)
Base.convert(::Type{instance}, p::PcePtr) = getfield(p, :o)
Base.convert(::Type{Union{TaggedNum, instance}}, p::PcePtr) = getfield(p, :o)
Base.convert(::Type{PceAny}, p::PcePtr) = getfield(p, :o)

"""
    argument(T, x)

The conversion `@pce` and the functions with C's `...` make of an argument: that of `convert(T, x)`, by tests of the type of `x`. A
function that is not a part of its caller (a call within a recursion) is compiled for an `x` of any type, where `convert` would be
a runtime dispatch.
"""
@inline argument(::Type{T}, @nospecialize(x)) where {T} = x isa T ? x : cast_argument(T, x)
@inline cast_argument(::Type{T}, @nospecialize(x)) where {T} = convert(T, x)::T
# C's `const Any argv[]` is a `Vector{PceAny}` or a view of one: an array of another element type is no argument. Within a recursion
# the inference knows no more of a vector than `Array`: the first arm gives it the concrete type. No arm converts: the inference
# does not take the arms before from the type of `x`, so a `convert` in the last one would be a dispatch for a plain `Array`.
@inline argument(::Type{AbstractVector{PceAny}}, @nospecialize(x)) =
    if x isa Vector{PceAny}
        x
    elseif x isa AbstractVector{PceAny}
        x
    else
        no_conversion(AbstractVector{PceAny}, x)
    end
# C's `T *` for a result: nothing else than a reference to a `T` can take it
@inline cast_argument(::Type{Ref{T}}, @nospecialize(x)) where {T} = no_conversion(Ref{T}, x)
# The methods for a field or argument that may be NULL take the union itself: `Type{Union{Nothing, T}} where {T}` would leave
# `T` without a value for `Type{Nothing}`.
@inline cast_argument(::Type{U}, @nospecialize(x)) where {U >: Nothing} =
    cast_argument(Base.nonnothingtype(U), x)
@inline cast_argument(::Type{PceAny}, @nospecialize(x))::PceAny =
    if x isa PcePtr
        getfield(x, :o)::instance
    elseif x isa AlienWord
        pointer_record(x)
    else
        no_conversion(PceAny, x)
    end
@inline cast_argument(::Type{T}, @nospecialize(x)) where {T <: PcePtr} =
    if x isa instance
        T(x)
    elseif x isa PcePtr
        T(getfield(x, :o)::instance)
    else
        no_conversion(T, x)
    end
@noinline no_conversion(T::Type, @nospecialize(x)) = throw(MethodError(convert, (T, x)))

"The word itself of an `Any` or a view."
@inline rawptr(x::PceAny)::PceAny = x
@inline rawptr(p::PcePtr)::instance = getfield(p, :o)

# `==` between pointers is C's: the same address, whatever the two static types are.
Base.:(==)(a::PcePtr, b::PcePtr) = getfield(a, :o) === getfield(b, :o)
Base.:(==)(a::PcePtr, b::PceAny) = getfield(a, :o) === b
Base.:(==)(a::PceAny, b::PcePtr) = a === getfield(b, :o)

# ── the words of a slot, by the field's declared type ───────────────────────────────────────────────────────────────

"Whether a field of type `T` holds the struct itself (C: `string data;`), so that a fresh object has one."
embedded(::Type) = false

# C reads a slot's word as the field's type and does not look; ours asserts it. The test and the error are written out: the
# analysis reads a `w::T` of a word of another kind as a fault of the program
@inline wordof(::Type{T}, w) where {T} = w isa T ? w : word_of_another_type(T, w)
@noinline word_of_another_type(T, @nospecialize(w)) = throw(TypeError(:typeassert, T, w))

@inline slotword(::Type{T}, w) where {T <: PcePtr} = T(wordof(instance, w))
@inline slotword(::Type{T}, w) where {T <: AlienWord} = wordof(T, w)
@inline slotword(::Type{T}, w) where {T} = wordof(Alien{T}, w).v

@inline slotget(::Type{PceAny}, o::instance, i::Int) = o.slots[i + 1]::PceAny
# a field of a pointer type reads as `nothing` when the word is NULL, as C's does; using it then throws
@inline function slotget(::Type{T}, o::instance, i::Int) where {T <: PcePtr}
    w = o.slots[i + 1]
    return w === nothing ? nothing : T(wordof(instance, w))
end
@inline function slotget(::Type{U}, o::instance, i::Int) where {U >: Nothing}
    w = o.slots[i + 1]
    return w === nothing ? nothing : slotword(Base.nonnothingtype(U), w)
end
@inline function slotget(::Type{T}, o::instance, i::Int) where {T <: AlienWord}
    w = o.slots[i + 1]
    # the words of an embedded struct before it is filled: 0, or the NIL allocObject() (object.c) writes in the first
    # `class->boot` words, for a name or string made during the boot the header of `data`
    if embedded(T) && !(w isa T)
        w = T()
        o.slots[i + 1] = w
    end
    return wordof(T, w)
end
@inline function slotget(::Type{T}, o::instance, i::Int) where {T}
    w = o.slots[i + 1]
    return w === nothing ? zero(T) : wordof(Alien{T}, w).v       # the word 0 of a fresh object
end

@inline slotset!(::Type{PceAny}, o::instance, i::Int, v) = (
    o.slots[i + 1]=rawptr(v); nothing
)
@inline slotset!(::Type{T}, o::instance, i::Int, v) where {T <: PcePtr} = (
    o.slots[i + 1]=rawptr(v); nothing
)
@inline function slotset!(::Type{U}, o::instance, i::Int, v) where {U >: Nothing}
    v === nothing ? (o.slots[i + 1] = nothing) : slotset!(Base.nonnothingtype(U), o, i, v)
    return nothing
end
@inline slotset!(::Type{T}, o::instance, i::Int, v) where {T <: AlienWord} = (
    o.slots[i + 1]=convert(T, v); nothing
)
@inline slotset!(::Type{T}, o::instance, i::Int, v) where {T} = (
    o.slots[i + 1]=Alien{T}(convert(T, v)); nothing
)

# `@assign` on a pointer that is NULL: `instance` above has failed already; the analysis reads the two arguments apart
slotindex(::Type{Nothing}, s::Symbol) = throw(MethodError(slotindex, (Nothing, s)))

@noinline noslot(T::Type, s::Symbol) = throw(
    ArgumentError("xpce: struct $T has no field $s")
)

"The fields of the header every struct has (C: OBJECT_HEADER), and `slots`."
@inline function headerget(o::instance, s::Symbol, T::Type)
    s === :class && return Class(o.class)
    s === :flags && return o.flags
    s === :references && return o.references
    s === :slots && return o.slots
    return noslot(T, s)
end
@inline function headerset!(o::instance, s::Symbol, v, T::Type)
    s === :class && return (o.class=instance(v); nothing)
    s === :flags && return (o.flags=v; nothing)
    s === :references && return (o.references=v; nothing)
    return noslot(T, s)
end

"Word number (C's index into `slots`) of field `s` of the struct behind the view `T`."
function slotindex end

"Number of slot words of the struct behind a view (C: `(sizeof(struct x) - sizeof(struct object)) / sizeof(Any)`)."
function slotcount end
"C's `sizeof(struct x)`: the three words of the header and the slots."
structsize(::Type{T}) where {T <: PcePtr} = 8 * (3 + slotcount(T))

# ── @ABSTRACT, @NewClass ─────────────────────────────────────────────────────────────────────────────────────

"The type of a field as it is written in a struct."
const FieldType = Union{Symbol, Expr}
"The field lists of the ABSTRACT_* macros, by name (read while the h/ files load)."
const ABSTRACT_FIELDS = Dict{Symbol, Vector{Pair{Symbol, FieldType}}}()
"Field types that take more than one word, by the name they are declared with."
const FIELD_WORDS = Dict{Symbol, Int}(:PceString => 2)

function _structfields(def::Expr)::Tuple{Symbol, Vector{Pair{Symbol, FieldType}}}
    def.head === :struct && def.args[2] isa Symbol ||
        error("want `struct Name … end`, got $def")
    fields = Pair{Symbol, FieldType}[]
    for a in (def.args[3]::Expr).args
        if a isa LineNumberNode
            continue
        elseif a isa Symbol
            append!(fields, ABSTRACT_FIELDS[a])
        elseif a isa Expr && a.head === :(::) && a.args[1] isa Symbol
            push!(fields, a.args[1]::Symbol => a.args[2]::FieldType)
        else
            error("struct $(def.args[2]): not a field: $a")
        end
    end
    return (def.args[2], fields)
end

"""
    @ABSTRACT struct ABSTRACT_X
        ABSTRACT_Y
        field::Type
    end

C's `#define ABSTRACT_X …`: a list of fields, taken into a later struct by its bare name.
"""
macro ABSTRACT(def)
    name, fields = _structfields(def)
    ABSTRACT_FIELDS[name] = fields
    return nothing
end

"""
    @NewClass struct Area
        x::PceInt
        …
    end

C's `NewClass(area) … End;` with the typedef of its pointer: the view `Area`, `area.x` and `area.x = v` as C reads and
writes `area->x`, `slotindex(Area, :x)`. Types of fields may be defined later in the file.
"""
macro NewClass(def)
    name, fields = _structfields(def)
    gets, sets, idxs = Expr[], Expr[], Expr[]
    word = 0
    for (f, T) in fields
        q = QuoteNode(f)
        push!(gets, :(s === $q && return slotget($T, o, $word)))
        push!(sets, :(s === $q && return slotset!($T, o, $word, v)))
        push!(idxs, :(s === $q && return $word))
        word += T isa Symbol ? get(FIELD_WORDS, T, 1) : 1
    end
    props = Expr(:tuple, (QuoteNode(f[1]) for f in fields)...)
    return esc(
        quote
            Core.@__doc__ struct $name <: PcePtr
                o::instance
                $name(o::instance) = new(o)
            end
            @inline function Base.getproperty(p::$name, s::Symbol)
                o = getfield(p, :o)
                $(gets...)
                return headerget(o, s, $name)
            end
            @inline function Base.setproperty!(p::$name, s::Symbol, v)
                o = getfield(p, :o)
                $(sets...)
                return headerset!(o, s, v, $name)
            end
            Base.propertynames(::$name) = $props
            @inline function slotindex(::Type{$name}, s::Symbol)::Int
                $(idxs...)
                return noslot($name, s)
            end
            slotcount(::Type{$name})::Int = $word
        end
    )
end

# ── @pce, @assign ──────────────────────────────────────────────────────────────────────────────────────

"""
Is the type `decl`, as the module `m` has it, of an argument of `@pce` a union of values (`Any` under each of its names), or a tuple of them (C's `va_list`)? A union with a function,
an array or a reference is none: those are abstract types, and what the function does with one is compiled for the type it gets.
"""
union_type(m::Module, decl::Symbol)::Bool =
    decl === :Tuple || (isdefined(m, decl) && getfield(m, decl) === PceAny)
union_type(::Module, decl::Expr)::Bool =
    decl.head === :curly && decl.args[1] === :Union &&
    all(t -> t isa Symbol && t !== :Function, decl.args)

"""
    @pce function moveArea(a::Area, x::PceInt)::status … end

A C function: the method for exactly these types and one that converts its arguments first, so a caller passes `Any`s and
pointers of any type as in C. A result type `Nothing` (C's `void`) needs no `return nothing` at the end. Both methods name the
file and line of the definition (`__source__`), not this macro's: a back trace and test/static_analysis_xpce.jl read them.

C compiles a function once, for the types it declares, and so does this: an argument declared as a union of values (`union_type`)
is not specialised, neither when it is compiled nor when its types are inferred. Else a call with a few `PceAny`s, each a union of
three kinds, has no method it can name and is a runtime dispatch, and a recursion through other kinds each time is not inferred.
The constants of a call are not followed into the function: the inference gives up a recursion it enters that way.
The second method is a part of its caller, which knows the types it converts from; see `argument` for where it is not.
"""
macro pce(def)
    def isa Expr && def.head === :function ||
        error("@pce wants `function f(…)::T … end`")
    sig, body = def.args
    sig isa Expr && sig.head === :(::) || error("@pce: declare the result type")
    call, R = sig.args
    f = call.args[1]
    names = Symbol[]
    unions = Symbol[]
    conv = Expr[]
    for a in call.args[2:end]
        a isa Expr && a.head === :(::) && length(a.args) == 2 ||
            error("@pce $f: declare every argument as `name::Type`, got `$a`")
        n, T = a.args
        push!(names, n)
        union_type(__module__, T::Union{Symbol, Expr}) && push!(unions, n)
        push!(conv, :($(GlobalRef(@__MODULE__, :argument))($T, $n)::$T))
    end
    R in (:Nothing, :Cvoid) &&
        (body = Expr(:block, __source__, body, :(return nothing)))
    isempty(unions) ||
        (
            body = Expr(
                :block,
                Expr(:meta, :nospecialize, unions...),
                Expr(:meta, :nospecializeinfer),
                body
            )
        )
    body = Expr(:block, __source__, Expr(:meta, :no_constprop), body)
    main = Expr(:function, sig, body)
    main = Expr(:macrocall, GlobalRef(Core, Symbol("@__doc__")), __source__, main)
    isempty(names) && return esc(main)
    metas = (
        Expr(:meta, :inline),
        Expr(:meta, :no_constprop),
        Expr(:meta, :nospecialize, names...)
    )
    second = Expr(
        :(=), :($f($(names...))), Expr(:block, __source__, metas..., :($f($(conv...))))
    )
    return esc(Expr(:block, main, second))
end

"""
    @assign o field v

C's `assign(o, field, v)`: store in a slot that holds an `Any` and keep the reference counts (`assignField`).
"""
macro assign(o, s::Symbol, v)
    return quote
        local p = $(esc(o))
        assignField(
            instance(p), slotindex(typeof(p), $(QuoteNode(s))), convert(PceAny, $(esc(v)))
        )
    end
end
