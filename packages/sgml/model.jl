# UPSTREAM: swipl-devel packages/sgml/model.c @ 13697a6fbd5b
# UPSTREAM: swipl-devel packages/sgml/model.h @ 13697a6fbd5b
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2011, University of Amsterdam
#
# S13SG1 (packages/sgml/model.c, model.h): the finite state engine that validates the content of an element. The
# records are in model_h.jl. A content model `a&b&...` is expanded lazily, one level when a state is first read.
#
# DIVERGES (named once here):
#   (1) memory is the garbage collector's: `free_state_engine` frees nothing, so the functions it walks the states with,
#       `do_free_state_engine`, `free_expander` and `free_model_list`, have nothing to do;
#   (2) `dtd_element **` result arrays are vectors, whose length is the C's count;
#   (3) the C's `visited` set is `sgml_visited` (src/pl-prims.jl holds `visited`).

# ORIGINAL (S13LEAFM2): the values of a C `dtd_element *` that is not NULL (`CDATA_ELEMENT`: model_h.jl).
const dtd_element_ref = Union{dtd_element, cdata_element}

# PORT: model.c MAX_VISITED
const MAX_VISITED = 256

# PORT: model.c _visited as sgml_visited
# DIVERGES: `size` is the length of `states`.
mutable struct sgml_visited
    states::Vector{dtd_state}           # The set
    sgml_visited() = new(dtd_state[])
end

# PORT: model.c visit
function visit(state::dtd_state, visited::sgml_visited)::Bool
    for s in visited.states
        s === state && return false
    end
    if length(visited.states) >= MAX_VISITED
        write(Core.stderr, "Reached MAX_VISITED!\n")
        return false
    end
    push!(visited.states, state)
    return true
end

# PORT: model.c do_make_dtd_transition
function do_make_dtd_transition(here::dtd_state, e::Union{Nothing, dtd_element_ref},
    visited::sgml_visited)::Union{Nothing, dtd_state}
    tset = state_transitions(here)
    t = tset
    while t !== nothing
        t.element === e && return t.state
        t = t.next
    end
    t = tset
    while t !== nothing
        to = t.state::dtd_state
        if t.element === nothing && visit(to, visited)
            new_state = do_make_dtd_transition(to, e, visited)
            new_state === nothing || return new_state
        end
        t = t.next
    end
    return nothing
end

# PORT: model.c make_dtd_transition
"The state reached from `here` on the element `e`, or `nothing` if `e` is not allowed (model.c)."
function make_dtd_transition(here::Union{Nothing, dtd_state},
    e::Union{Nothing, dtd_element_ref})::Union{Nothing, dtd_state}
    visited = sgml_visited()
    here === nothing && return nothing          # from nowhere to nowhere
    return do_make_dtd_transition(here, e, visited)
end

# PORT: model.c find_same_state
function find_same_state(
    final::Union{Nothing, dtd_state}, here::Union{Nothing, dtd_state}, visited::sgml_visited
)::Bool
    final === here && return true               # an EMPTY element has neither: NULL == NULL
    t = state_transitions(here)
    while t !== nothing
        to = t.state::dtd_state
        if t.element === nothing && visit(to, visited)
            find_same_state(final, to, visited) && return true
        end
        t = t.next
    end
    return false
end

# PORT: model.c same_state
"Whether `final` is `here` or is reached from it over equivalence links only (model.c)."
function same_state(
    final::Union{Nothing, dtd_state}, here::Union{Nothing, dtd_state}
)::Bool
    visited = sgml_visited()
    return find_same_state(final, here, visited)
end

# PORT: model.c do_state_allows_for
function do_state_allows_for(
    here::dtd_state, allow::Vector{dtd_element_ref}, max::Int, visited::sgml_visited
)::Nothing
    t = state_transitions(here)
    while t !== nothing
        e = t.element
        if e === nothing
            to = t.state::dtd_state
            visit(to, visited) && do_state_allows_for(to, allow, max, visited)
        elseif !any(a -> a === e, allow)
            length(allow) >= max && return nothing
            push!(allow, e)
        end
        t = t.next
    end
    return nothing
end

# PORT: model.c state_allows_for
"Fill `allow` with the elements allowed in `state`, at most `max`, and return their number (model.c)."
function state_allows_for(
    state::Union{Nothing, dtd_state}, allow::Vector{dtd_element_ref}, max::Int
)::Int
    visited = sgml_visited()
    empty!(allow)
    state === nothing || do_state_allows_for(state, allow, max, visited)
    return length(allow)
end

# PORT: model.c do_find_omitted_path
function do_find_omitted_path(state::Union{Nothing, dtd_state}, e::dtd_element_ref,
    path::Vector{dtd_element},
    visited::sgml_visited)::Bool
    tset = state_transitions(state)
    pathlen = length(path)
    t = tset
    while t !== nothing
        via = t.element
        via === e && return true
        if via isa dtd_element                  # t->element && t->element != CDATA_ELEMENT
            def = via.structure
            if def !== nothing && def.omit_open && pathlen < MAXOMITTED &&
                visit(t.state::dtd_state, visited)
                initial = make_state_engine(via)
                push!(path, via)
                do_find_omitted_path(initial, e, path, visited) && return true
                resize!(path, pathlen)
            end
        end
        t = t.next
    end
    t = tset
    while t !== nothing
        if t.element === nothing && visit(t.state::dtd_state, visited)
            do_find_omitted_path(t.state, e, path, visited) && return true
        end
        t = t.next
    end
    return false
end

# PORT: model.c find_omitted_path
"""
The elements whose opening tags are omitted before `e` can be accepted in `state`: fills `path` and returns their
number, -1 if there is no such path (model.c).
"""
function find_omitted_path(
    state::Union{Nothing, dtd_state}, e::dtd_element_ref, path::Vector{dtd_element}
)::Int
    visited = sgml_visited()
    empty!(path)
    if state !== nothing && do_find_omitted_path(state, e, path, visited)
        return length(path)
    end
    return -1
end

# PORT: model.c new_dtd_state
new_dtd_state()::dtd_state = dtd_state()

# PORT: model.c link
function link(from::dtd_state, to::dtd_state, e::Union{Nothing, dtd_element_ref})::Nothing
    t = transition()
    t.state = to
    t.element = e
    t.next = from.transitions
    from.transitions = t
    return nothing
end

# ── expansion ─────────────────────────────────────────────────────────────────────────────────────

# PORT: model.c add_model_list
# DIVERGES: the C takes the address of the list head; here the new head is returned.
function add_model_list(list::Union{Nothing, dtd_model_list}, m::dtd_model)::dtd_model_list
    l = dtd_model_list()
    l.model = m
    list === nothing && return l
    last = list
    while true
        next = last.next
        next === nothing && break
        last = next
    end
    last.next = l
    return list
end

# PORT: model.c state_transitions
# DIVERGES: the state `nothing` has no transitions.
function state_transitions(state::Union{Nothing, dtd_state})::Union{Nothing, transition}
    state === nothing && return nothing
    ex = state.expander
    if state.transitions === nothing && ex !== nothing
        if ex.type == EX_AND
            left = ex.kind_and_set
            target = ex.target::dtd_state
            if left === nothing                 # empty AND (should not happen)
                link(state, target, nothing)
            elseif left.next === nothing        # only one left
                translate_model(left.model::dtd_model, state, target)
            else
                while left !== nothing
                    tmp = new_dtd_state()
                    nex = expander()
                    translate_model(left.model::dtd_model, state, tmp)
                    tmp.expander = nex
                    nex.target = target
                    nex.type = EX_AND
                    l = ex.kind_and_set
                    while l !== nothing
                        l === left ||
                            (
                                nex.kind_and_set = add_model_list(
                                    nex.kind_and_set, l.model::dtd_model
                                )
                            )
                        l = l.next
                    end
                    left = left.next
                end
            end
        end
    end
    return state.transitions
end

# ── translation ───────────────────────────────────────────────────────────────────────────────────

# PORT: model.c translate_one
function translate_one(m::dtd_model, from::dtd_state, to::dtd_state)::Nothing
    if m.type == MT_ELEMENT
        link(from, to, m.content_element::dtd_element)
    elseif m.type == MT_SEQ                     # a,b,...
        sub = m.content_group::dtd_model
        while true
            next = sub.next
            next === nothing && break
            tmp = new_dtd_state()
            translate_model(sub, from, tmp)
            from = tmp
            sub = next
        end
        translate_model(sub, from, to)
    elseif m.type == MT_AND                     # a&b&...
        ex = expander()
        ex.target = to
        ex.type = EX_AND
        sub_and = m.content_group
        while sub_and !== nothing
            ex.kind_and_set = add_model_list(ex.kind_and_set, sub_and)
            sub_and = sub_and.next
        end
        from.expander = ex
    elseif m.type == MT_OR                      # a|b|...
        sub_or = m.content_group
        while sub_or !== nothing
            translate_model(sub_or, from, to)
            sub_or = sub_or.next
        end
    elseif m.type == MT_PCDATA || m.type == MT_UNDEF
        throw(AssertionError("translate_one: assert(0)"))
    end
    return nothing
end

# PORT: model.c translate_model
function translate_model(m::dtd_model, from::dtd_state, to::dtd_state)::Nothing
    if m.type == MT_PCDATA
        link(from, from, CDATA_ELEMENT)
        link(from, to, nothing)
        return nothing
    end
    if m.cardinality == MC_OPT                  # ?
        link(from, to, nothing)
        translate_one(m, from, to)
    elseif m.cardinality == MC_ONE
        translate_one(m, from, to)
    elseif m.cardinality == MC_REP              # *
        translate_one(m, from, from)
        link(from, to, nothing)
    elseif m.cardinality == MC_PLUS             # +
        translate_one(m, from, to)
        translate_one(m, to, to)
    end
    return nothing
end

# PORT: model.c make_state_engine
"The initial state of the engine of `e`, made on first use; `nothing` if `e` has none (model.c)."
function make_state_engine(e::dtd_element)::Union{Nothing, dtd_state}
    def = e.structure
    def === nothing && return nothing
    if def.initial_state === nothing
        content = def.content
        if content !== nothing
            initial = new_dtd_state()
            final = new_dtd_state()
            def.initial_state = initial
            def.final_state = final
            translate_model(content, initial, final)
        elseif def.type == C_CDATA || def.type == C_RCDATA
            initial = new_dtd_state()
            final = new_dtd_state()
            def.initial_state = initial
            def.final_state = final
            link(initial, initial, CDATA_ELEMENT)
            link(initial, final, nothing)
        else
            return nothing
        end
    end
    return def.initial_state
end

# PORT: model.c free_state_engine
# DIVERGES: see (1); the walk of `do_free_state_engine`, `free_expander` and `free_model_list` is not ported.
free_state_engine(state::Union{Nothing, dtd_state})::Nothing = nothing
