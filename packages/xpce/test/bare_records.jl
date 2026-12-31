# ORIGINAL: what the tests of packages/xpce share: xpce's module, objects as bare records with just the slots a function
# reads (nothing of xpce is booted), and a way to replace a function of another file by one that notes its arguments.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))

const X = XPCE

"A record of struct `T`: protected, so `@assign` keeps no counts on it and never frees it. Its slots are 0 (C's NULL)."
function bare(T, class=nothing; slots...)
    o = T(X.instance(X.OBJ_MAGIC | X.F_PROTECTED, UInt(0), UInt(0), X.slotcount(T)))
    class === nothing || (o.class = class)
    for (s, v) in slots
        setproperty!(o, s, v)
    end
    return o
end

"A class at one place of the class tree: `a` is below `b` when b.tree_index <= a.tree_index < b.neighbour_index."
bareclass(tree_index, neighbour_index) =
    bare(X.Class; tree_index=tree_index, neighbour_index=neighbour_index)

const Other_ = bareclass(900, 901)
for o in (X.NIL, X.DEFAULT, X.ON, X.OFF)
    X.instance(o).class = X.instance(Other_)
    X.instance(o).flags = X.OBJ_MAGIC | X.F_PROTECTED
end

"Gives the function `name` of xpce this one method, whatever methods it has."
function define_function(name::Symbol, f)
    isdefined(X, name) && foreach(Base.delete_method, methods(getfield(X, name)))
    @eval X $name(args...) = $f(args...)
    return nothing
end
# ker/object.c: store the word (without the counts), and the test of the class tree
define_function(:assignField, (o, i, v) -> (o.slots[i + 1]=X.rawptr(v); true))
define_function(
    :instanceOfObject,
    function (o, class)
        X.isObject(o) || return false
        return class.tree_index <= X.classOfObject(o).tree_index < class.neighbour_index
    end
)

int(i) = X.toInt(i)
point(x, y) = bare(X.Point, Other_; x=int(x), y=int(y))
size_(w, h) = bare(X.Size, Other_; w=int(w), h=int(h))
area(x, y, w, h) = bare(X.Area, Other_; x=int(x), y=int(y), w=int(w), h=int(h))
"The four numbers of an area."
numbers(a) = (X.valInt(a.x), X.valInt(a.y), X.valInt(a.w), X.valInt(a.h))

"A chain with these values."
function chain(values...; class=Other_)
    cells = X.NILCell
    last = X.NILCell
    for v in reverse(values)
        cells = X.cell(cells, X.rawptr(v))
        last === X.NILCell && (last = cells)
    end
    return bare(
        X.Chain, class; size=int(length(values)), head=cells, tail=last, current=X.NILCell
    )
end
"A vector with these values, the first one at index 1."
vector(values...) = bare(
    X.PceVector, Other_;
    offset=int(0), size=int(length(values)), allocated=int(length(values)),
    elements=X.PceAny[X.rawptr(v) for v in values]
)

"What the replaced functions were called with, in order: the name and the arguments."
const CALLS = Any[]
"The calls since the last question."
function calls()
    seen = copy(CALLS)
    empty!(CALLS)
    return seen
end

"""
Replaces the function `name` of xpce, whatever methods it has, by one that notes the call and gives `answer`: a value, or a
function of the arguments. Only between testsets: a running testset does not see new methods.
"""
function replace_function(name::Symbol, answer=true)
    return define_function(name, function (args...)
        push!(CALLS, (name, args...))
        return answer isa Function ? answer(args...) : answer
    end)
end
