# UPSTREAM: swipl-devel packages/sgml/model.h @ 8161f403ecdb
# UPSTREAM: swipl-devel packages/sgml/model.c @ 8161f403ecdb
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2011, University of Amsterdam
#
# S13SG1: the records of the content-model state machine (packages/sgml/model.h and the private structs of
# model.c). They come before dtd.jl because `dtd_edef` points at a state.
#
# DIVERGES (the file): Julia cannot declare mutually recursive struct types, so each record takes the types it points back
# to as parameters (`E` the element, `S` the state, `M` the model); dtd.jl gives the concrete aliases under the
# C names. A C pointer is `Union{Nothing, X}`, `NULL` is `nothing`. A constructor without arguments is the
# `sgml_calloc` of the C: every field zero.

# PORT: model.h CDATA_ELEMENT as cdata_element
# DIVERGES: the C's `(dtd_element *)1`, an address that is compared and never followed, is the one value of a type of its own
# without fields: `CDATA_ELEMENT` is no element and cannot be written to.
struct cdata_element end
const CDATA_ELEMENT = cdata_element()

# PORT: model.c _state_transition as state_transition_of
"One transition of the state engine (model.c `transition`)."
mutable struct state_transition_of{E, S}
    element::Union{Nothing, E, cdata_element}                   # element on transition
    state::Union{Nothing, S}                                    # state to go to
    next::Union{Nothing, state_transition_of{E, S}}             # next possible transition
    state_transition_of{E, S}() where {E, S} = new{E, S}(nothing, nothing, nothing)
end

# PORT: model.c _dtd_model_list as dtd_model_list_of
"A list (set) of models (model.c `dtd_model_list`)."
mutable struct dtd_model_list_of{M}
    model::Union{Nothing, M}
    next::Union{Nothing, dtd_model_list_of{M}}
    dtd_model_list_of{M}() where {M} = new{M}(nothing, nothing)
end

# PORT: model.c expand_type as EX_AND
const EX_AND = 0                        # expand (a&b&...)

# PORT: model.c _state_expander as expander_of
# DIVERGES: the one-member union `kind.and.set` is the field `kind_and_set`.
"A lazy expansion of a state (model.c `expander`)."
mutable struct expander_of{S, M}
    target::Union{Nothing, S}                                   # Target state to expand to
    type::Int                                                   # EX_*
    kind_and_set::Union{Nothing, dtd_model_list_of{M}}          # Models we should still see
    expander_of{S, M}() where {S, M} = new{S, M}(nothing, EX_AND, nothing)
end

# PORT: model.h _dtd_state as dtd_state_of
"A state of the content-model engine (model.h `dtd_state`)."
mutable struct dtd_state_of{E, M}
    transitions::Union{Nothing, state_transition_of{E, dtd_state_of{E, M}}}
    expander::Union{Nothing, expander_of{dtd_state_of{E, M}, M}}
    dtd_state_of{E, M}() where {E, M} = new{E, M}(nothing, nothing)
end

# PORT: model.h MAXOMITTED
const MAXOMITTED = 32
