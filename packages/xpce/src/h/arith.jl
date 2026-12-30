# UPSTREAM: swipl-devel packages/xpce/src/h/arith.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: arith.h NV_ERROR
const NV_ERROR = -1
# PORT: arith.h NV_INTEGER
const NV_INTEGER = 0
# PORT: arith.h NV_DOUBLE
const NV_DOUBLE = 1
"C's `union { intptr_t i; double f; }`: `i` and `f` read and write the same 64 bits."
mutable struct numeric_union
    bits::UInt
end
@inline Base.getproperty(u::numeric_union, s::Symbol) =
    if s === :i
        reinterpret(Int, getfield(u, :bits))
    elseif s === :f
        reinterpret(Float64, getfield(u, :bits))
    else
        getfield(u, s)
    end
@inline function Base.setproperty!(u::numeric_union, s::Symbol, v)
    w = if s === :i
        reinterpret(UInt, Int(v))
    elseif s === :f
        reinterpret(UInt, Float64(v))
    else
        UInt(v)
    end
    setfield!(u, :bits, w)
    return v
end
# PORT: arith.h numeric_value
mutable struct numeric_value
    type::Int                      # NV_INTEGER or NV_DOUBLE
    const value::numeric_union
end
numeric_value() = numeric_value(NV_INTEGER, numeric_union(UInt(0)))
