# ORIGINAL: (OVFCTX-1B) the ONE reader of an overflow ball's context for the tests; swipl-devel has no such test library.
# A shared library of the tests, run through them. Included after `term_under_test.jl`; generic in the term type
# (it needs one that holds Int64: the context's values are integers).
#
# An exported dict is the compound `dict(Tag, V1, K1, …, Vn, Kn)`, its head the reserved symbol `dict`
# (src/pl-dict.jl). The pairs come in the order of the kernel's key words, so they are read as a map.

"The seven fixed keys of a context raised with an environment frame, sorted."
const OVF_KEYS = [
    "choicepoints", "depth", "environments", "globalused", "localused", "stack_limit",
    "trailused"
]
"The six keys of a context raised with no environment frame: no `depth`."
const OVF_KEYS_NOFRAME = filter(!=("depth"), OVF_KEYS)

"The keys of the optional pair, whose value is a list of `frame(Level, Module:Goal, [])`."
const OVF_OPTIONAL = ["cycle", "non_terminating", "stack"]

"""
The list `l` of frames as `(level, module, goal)` each, or `nothing` unless it is a proper list of
`frame(Level, Module:Goal, [])`, `Level` an integer of 0 or more and `Module` a symbol.
"""
function ovf_frames(l)
    frames = Any[]
    while is_pair(l)
        f = child(l, 2)
        kind(f) === EXPR && nchildren(f) == 4 && string(lk_name(child(f, 1))) == "frame" ||
            return nothing
        level, qual = child(f, 2), child(f, 3)
        kind(level) === GND && lk_value(level) isa Int64 && lk_value(level) >= 0 ||
            return nothing
        kind(qual) === EXPR && nchildren(qual) == 3 &&
        string(lk_name(child(qual, 1))) == ":" && kind(child(qual, 2)) === SYM ||
            return nothing
        LogicKernel.is_nil(child(f, 4)) || return nothing
        push!(
            frames,
            (
                level=lk_value(level),
                mod=string(lk_name(child(qual, 2))),
                goal=child(qual, 3)
            )
        )
        l = child(l, 3)
    end
    return LogicKernel.is_nil(l) ? frames : nothing
end

"""
The dict `c`, a term of type `T`, as `(tag, values, optional)`, or `nothing` unless it is a dict whose tag and keys are symbols,
no key twice, whose fixed values are all integers of 0 or more, and which has at most one key of
`OVF_OPTIONAL`, its value a non-empty list read by `ovf_frames`: `optional` is `(key, frames)` or `nothing`. `environments` and `choicepoints` are COUNTS, as
swipl's are (the differential in test_overflow_context_swipl.jl). `T` is the caller's term type:
`typeof(c)` is a concrete node type on the alternative term implementations, which no constructor takes.
"""
function ovf_ctx(::Type{T}, c) where {T}
    kind(c) === EXPR && nchildren(c) >= 2 && iseven(nchildren(c)) || return nothing
    lk_eq(child(c, 1), LogicKernel.mk_reserved_symbol(T, :dict)) || return nothing
    tag = child(c, 2)
    kind(tag) === SYM || return nothing
    values = Dict{String, Int64}()
    optional = nothing
    for i in 3:2:(nchildren(c) - 1)
        v, k = child(c, i), child(c, i + 1)
        kind(k) === SYM || return nothing
        if string(lk_name(k)) in OVF_OPTIONAL
            frames = ovf_frames(v)
            optional === nothing && frames !== nothing && !isempty(frames) || return nothing
            optional = (key=string(lk_name(k)), frames=frames)
            continue
        end
        kind(v) === GND || return nothing
        n = lk_value(v)
        n isa Int64 && n >= 0 || return nothing
        name = string(lk_name(k))
        haskey(values, name) && return nothing
        values[name] = n
    end
    return (tag=string(lk_name(tag)), values=values, optional=optional)
end

"""
The context of the ball `b`, `error(resource_error(stack), Ctx)` read by `ovf_ctx`, or `nothing` for any
other ball.
"""
function ovf_ball(::Type{T}, b) where {T}
    kind(b) === EXPR && nchildren(b) == 3 || return nothing
    string(lk_name(child(b, 1))) == "error" || return nothing
    f = child(b, 2)
    kind(f) === EXPR && nchildren(f) == 2 || return nothing
    string(lk_name(child(f, 1))) == "resource_error" &&
    string(lk_name(child(f, 2))) == "stack" || return nothing
    return ovf_ctx(T, child(b, 3))
end

"""
Whether `b` is the stack overflow's ball, its context a `stack_overflow` dict of exactly the fixed keys
`keys`, with one optional key exactly when `keys` has `depth` (there is an environment frame).
"""
function ovf_is_ball(::Type{T}, b, keys::Vector{String})::Bool where {T}
    c = ovf_ball(T, b)
    return c !== nothing && c.tag == "stack_overflow" &&
           (c.optional !== nothing) == ("depth" in keys) &&
           sort!(collect(Base.keys(c.values))) == keys
end

"""
Whether `b` is the ball of an overflow raised OUTSIDE any query on `ld`: the six keys, no frame and no
choice point to count, and `stack_limit` the limit in KiB (8 bytes a position).
"""
function ovf_is_noframe_ball(b, ld::LogicKernel.PL_local_data{T})::Bool where {T}
    ovf_is_ball(T, b, OVF_KEYS_NOFRAME) || return false
    v = ovf_ball(T, b).values
    return v["environments"] == 0 && v["choicepoints"] == 0 &&
           v["stack_limit"] == 8 * ld.stacks_limit ÷ 1024
end

"""
Whether `b` is the ball of an overflow raised INSIDE a query on `ld`: the seven fixed keys and one optional, at least one frame and
one choice point (the query's own), and `stack_limit` the limit in KiB.
"""
function ovf_is_query_ball(b, ld::LogicKernel.PL_local_data{T})::Bool where {T}
    ovf_is_ball(T, b, OVF_KEYS) || return false
    v = ovf_ball(T, b).values
    return v["environments"] >= 1 && v["choicepoints"] >= 1 &&
           v["stack_limit"] == 8 * ld.stacks_limit ÷ 1024
end
