# ORIGINAL (OVFCTX-1B): the ONE reader of an overflow ball's context for the tests.
# A shared library of the tests, run through them. Included after `term_under_test.jl`; generic in the term type
# (it needs one that holds Int64: the context's values are integers).
#
# An exported dict is the compound `dict(Tag, V1, K1, …, Vn, Kn)`, its head the reserved symbol `dict`
# (src/pl-dict.jl). The pairs come in the order of the kernel's key words, so they are read as a map.

"The seven keys of a context raised with an environment frame, sorted."
const OVF_KEYS = [
    "choicepoints", "depth", "environments", "globalused", "localused", "stack_limit",
    "trailused"
]
"The six keys of a context raised with no environment frame: no `depth`."
const OVF_KEYS_NOFRAME = filter(!=("depth"), OVF_KEYS)

"""
The dict `c` as `(tag, values)`, or `nothing` unless it is a dict whose tag and keys are symbols, no key
twice, and whose values are all integers of 0 or more. `environments` and `choicepoints` are COUNTS, as
swipl's are (the differential in test_overflow_context_swipl.jl).
"""
function ovf_ctx(c)
    kind(c) === EXPR && nchildren(c) >= 2 && iseven(nchildren(c)) || return nothing
    lk_eq(child(c, 1), LogicKernel.mk_reserved_symbol(typeof(c), :dict)) || return nothing
    tag = child(c, 2)
    kind(tag) === SYM || return nothing
    values = Dict{String, Int64}()
    for i in 3:2:(nchildren(c) - 1)
        v, k = child(c, i), child(c, i + 1)
        kind(k) === SYM && kind(v) === GND || return nothing
        n = lk_value(v)
        n isa Int64 && n >= 0 || return nothing
        name = string(lk_name(k))
        haskey(values, name) && return nothing
        values[name] = n
    end
    return (tag=string(lk_name(tag)), values=values)
end

"""
The context of the ball `b`, `error(resource_error(stack), Ctx)` read by `ovf_ctx`, or `nothing` for any
other ball.
"""
function ovf_ball(b)
    kind(b) === EXPR && nchildren(b) == 3 || return nothing
    string(lk_name(child(b, 1))) == "error" || return nothing
    f = child(b, 2)
    kind(f) === EXPR && nchildren(f) == 2 || return nothing
    string(lk_name(child(f, 1))) == "resource_error" &&
        string(lk_name(child(f, 2))) == "stack" || return nothing
    return ovf_ctx(child(b, 3))
end

"Whether `b` is the stack overflow's ball, its context a `stack_overflow` dict of exactly the keys `keys`."
function ovf_is_ball(b, keys::Vector{String})::Bool
    c = ovf_ball(b)
    return c !== nothing && c.tag == "stack_overflow" &&
           sort!(collect(Base.keys(c.values))) == keys
end

"""
Whether `b` is the ball of an overflow raised OUTSIDE any query on `ld`: the six keys, no frame and no
choice point to count, and `stack_limit` the limit in KiB (8 bytes a position).
"""
function ovf_is_noframe_ball(b, ld)::Bool
    ovf_is_ball(b, OVF_KEYS_NOFRAME) || return false
    v = ovf_ball(b).values
    return v["environments"] == 0 && v["choicepoints"] == 0 &&
           v["stack_limit"] == 8 * ld.stacks_limit ÷ 1024
end

"""
Whether `b` is the ball of an overflow raised INSIDE a query on `ld`: the seven keys, at least one frame and
one choice point (the query's own), and `stack_limit` the limit in KiB.
"""
function ovf_is_query_ball(b, ld)::Bool
    ovf_is_ball(b, OVF_KEYS) || return false
    v = ovf_ball(b).values
    return v["environments"] >= 1 && v["choicepoints"] >= 1 &&
           v["stack_limit"] == 8 * ld.stacks_limit ÷ 1024
end
