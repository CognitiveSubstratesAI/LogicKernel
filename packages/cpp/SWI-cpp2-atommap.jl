# UPSTREAM: swipl-devel packages/cpp/SWI-cpp2-atommap.h @ 264f8d3b74d5
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2023, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# `AtomMap`: a map from atoms (alias names) to atoms or to recorded terms, behind a mutex. The naming is SWI-cpp2.jl's.

# SWI-cpp2-atommap.h `AtomMap`, the template of the two types below:
"A map from atoms to atoms or terms, with the names its permission error carries (SWI-cpp2-atommap.h)."
abstract type AtomMap{T} end

# PORT: SWI-cpp2-atommap.h AtomMap as AtomMap_PlAtom
# DIVERGES: the template's two instances are two types of one abstract type; the key is the word of the atom, as
# upstream's `atom_t`, so a map belongs to one database; `std::shared_mutex` is a `ReentrantLock` (a reader excludes
# a reader too).
"`AtomMap<PlAtom, PlAtom>`: the values are atoms (SWI-cpp2-atommap.h)."
struct AtomMap_PlAtom{T} <: AtomMap{T}
    lock_::ReentrantLock
    entries_::Dict{word, T}
    insert_op_::String
    insert_type_::String
end
AtomMap_PlAtom{T}(insert_op::String, insert_type::String) where {T} =
    AtomMap_PlAtom{T}(ReentrantLock(), Dict{word, T}(), insert_op, insert_type)

# PORT: SWI-cpp2-atommap.h AtomMap as AtomMap_PlTerm
"`AtomMap<PlTerm, PlRecord>`: the values are terms, kept as records (SWI-cpp2-atommap.h)."
struct AtomMap_PlTerm{T} <: AtomMap{T}
    lock_::ReentrantLock
    entries_::Dict{word, record{T}}
    insert_op_::String
    insert_type_::String
end
AtomMap_PlTerm{T}(insert_op::String, insert_type::String) where {T} =
    AtomMap_PlTerm{T}(ReentrantLock(), Dict{word, record{T}}(), insert_op, insert_type)

# PORT: SWI-cpp2-atommap.h ~AtomMap as AtomMap_clear
"Drop every entry of `m`, with its references (SWI-cpp2-atommap.h, the destructor)."
function AtomMap_clear(ld::PL_local_data{T}, m::AtomMap{T})::Nothing where {T}
    @lock m.lock_ for key in collect(keys(m.entries_))
        AtomMap_erase_entry(ld, m, key)
    end
    return nothing
end

# PORT: SWI-cpp2-atommap.h insert as AtomMap_insert
"Map `key` to `value`, an atom or a term by the kind of the map; another value there is a permission error (SWI-cpp2-atommap.h)."
function AtomMap_insert(
    ld::PL_local_data{T}, m::AtomMap{T}, key::T, value::Union{T, term_t}
)::Nothing where {T}
    @lock m.lock_ AtomMap_insert_inside_lock(ld, m, key, value)
    return nothing
end

# PORT: SWI-cpp2-atommap.h find as AtomMap_find
"The value of `key`: the atom or `nothing`, the term or the null term 0, by the kind of the map (SWI-cpp2-atommap.h)."
AtomMap_find(ld::PL_local_data{T}, m::AtomMap{T}, key::T) where {T} =
    @lock m.lock_ AtomMap_find_inside_lock(ld, m, key)

# PORT: SWI-cpp2-atommap.h erase as AtomMap_erase
"Remove the entry of `key`, if there is one (SWI-cpp2-atommap.h)."
function AtomMap_erase(ld::PL_local_data{T}, m::AtomMap{T}, key::T)::Nothing where {T}
    @lock m.lock_ AtomMap_erase_inside_lock(ld, m, key)
    return nothing
end

# PORT: SWI-cpp2-atommap.h size as AtomMap_size
# (also `size_inside_lock`, SWI-cpp2-atommap.h)
"The number of entries (SWI-cpp2-atommap.h)."
AtomMap_size(m::AtomMap)::Int = @lock m.lock_ length(m.entries_)

# PORT: SWI-cpp2-atommap.h find_inside_lock as AtomMap_find_inside_lock
"`AtomMap_find` under the lock: the stored atom, or a new reference to the recorded term (SWI-cpp2-atommap.h)."
AtomMap_find_inside_lock(ld::PL_local_data{T}, m::AtomMap_PlAtom{T}, key::T) where {T} =
    get(m.entries_, _atom_word!(ld, key), nothing)
function AtomMap_find_inside_lock(
    ld::PL_local_data{T}, m::AtomMap_PlTerm{T}, key::T
)::term_t where {T}
    r = get(m.entries_, _atom_word!(ld, key), nothing)
    return r === nothing ? 0 : PlRecord_term(ld, r)
end

# PORT: SWI-cpp2-atommap.h insert_inside_lock as AtomMap_insert_inside_lock
"`AtomMap_insert` under the lock (SWI-cpp2-atommap.h)."
function AtomMap_insert_inside_lock(
    ld::PL_local_data{T}, m::AtomMap{T}, key::T, value::Union{T, term_t}
)::Nothing where {T}
    lookup = AtomMap_find_inside_lock(ld, m, key)
    if _atommap_is_null(lookup)
        stored_value = AtomMap_register_value(ld, m, value)
        PL_register_atom(ld, key)
        m.entries_[_atom_word!(ld, key)] = stored_value
    elseif !_atommap_equal(ld, m, lookup, value)
        throw(PlPermissionError(ld, m.insert_op_, m.insert_type_, PlTerm_atom_t(ld, key)))
    end
    return nothing
end

# ORIGINAL (S13CPPX3): `is_null()` and `operator !=` of the two value types, a `PlAtom` and a `PlTerm`
# (SWI-cpp2.h: `PlTerm::operator ==(const PlTerm&)` is `PL_compare() == 0`).
_atommap_is_null(v)::Bool = v === nothing || v === 0
_atommap_equal(ld::PL_local_data{T}, ::AtomMap_PlAtom{T}, a::T, b::T) where {T} =
    _atom_word!(ld, a) == _atom_word!(ld, b)        # PlAtom::operator ==: C_ == v.C_
_atommap_equal(ld::PL_local_data{T}, ::AtomMap_PlTerm{T}, a::term_t, b::term_t) where {T} =
    PL_compare(ld, a, b) == 0

# PORT: SWI-cpp2-atommap.h erase_inside_lock as AtomMap_erase_inside_lock
"`AtomMap_erase` under the lock (SWI-cpp2-atommap.h)."
function AtomMap_erase_inside_lock(
    ld::PL_local_data{T}, m::AtomMap{T}, key::T
)::Nothing where {T}
    w = _atom_word!(ld, key)
    haskey(m.entries_, w) && AtomMap_erase_entry(ld, m, w)
    return nothing
end

# PORT: SWI-cpp2-atommap.h erase_inside_lock as AtomMap_erase_entry
"Remove the entry of the atom word `key` and drop its references (SWI-cpp2-atommap.h, the form with an iterator)."
function AtomMap_erase_entry(
    ld::PL_local_data{T}, m::AtomMap{T}, key::word
)::Nothing where {T}
    PL_unregister_atom(ld.atoms, key, ld)
    AtomMap_unregister_stored_value(ld, m, m.entries_[key])
    delete!(m.entries_, key)
    return nothing
end

# PORT: SWI-cpp2-atommap.h register_value as AtomMap_register_value
"The form in which `value` is stored: the atom with a reference more, or the term recorded (SWI-cpp2-atommap.h)."
function AtomMap_register_value(
    ld::PL_local_data{T}, ::AtomMap_PlAtom{T}, value::T
)::T where {T}
    PL_register_atom(ld, value)
    return value
end
AtomMap_register_value(ld::PL_local_data{T}, ::AtomMap_PlTerm{T}, value::term_t) where {T} =
    PlTerm_record(ld, value)

# PORT: SWI-cpp2-atommap.h unregister_stored_value as AtomMap_unregister_stored_value
"Drop the reference to a stored atom, or free the stored record (SWI-cpp2-atommap.h)."
AtomMap_unregister_stored_value(
    ld::PL_local_data{T}, ::AtomMap_PlAtom{T}, stored_value::T
) where {T} =
    PL_unregister_atom(ld, stored_value)
function AtomMap_unregister_stored_value(
    ld::PL_local_data{T}, ::AtomMap_PlTerm{T}, stored_value::record{T}
)::Nothing where {T}
    PL_erase(ld, stored_value)
    return nothing
end
