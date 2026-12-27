# UPSTREAM: swipl-devel packages/semweb/error.c @ 273ae2b588c1
# UPSTREAM: swipl-devel packages/semweb/error.h @ 273ae2b588c1
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2020, VU University Amsterdam
#
# S13RDF2: the errors of the RDF database, its argument readers and the cache of expanded `alias:local` names.
# init_errors has no counterpart: a functor is made where it is used.

# PORT: error.c permission_error as rdf_permission_error
"Raise `error(permission_error(op, type, obj), context(_, msg))` (error.c)."
function rdf_permission_error(
    ld::PL_local_data{T},
    op::Symbol,
    type::Symbol,
    obj::Symbol,
    msg::Union{Nothing, String}
)::Bool where {T}
    ex = PL_new_term_ref(ld)
    ctx = PL_new_term_ref(ld)
    formal = PL_new_term_ref(ld)
    (ex == 0 || ctx == 0 || formal == 0) && return false
    if msg !== nothing
        PL_cons_functor(
            ld, ctx, _err_functor(ld, :context, 2), PL_new_term_ref(ld),
            _err_atom(ld, mk_sym(T, Symbol(msg)))
        ) || return false
    end
    PL_cons_functor(
        ld, formal, _err_functor(ld, :permission_error, 3),
        _err_atom(ld, mk_sym(T, op)), _err_atom(ld, mk_sym(T, type)),
        _err_atom(ld, mk_sym(T, obj))
    ) || return false
    PL_cons_functor(ld, ex, _err_functor(ld, :error, 2), formal, ctx) || return false
    return PL_raise_exception(ld, ex)
end

# PORT: error.c is_literal
"Whether `t` is a term `literal(_)` (error.c)."
is_literal(ld::PL_local_data{T}, t::term_t) where {T} =
    PL_is_functor(ld, t, mk_sym(T, :literal), 1)

# PORT: error.c cached_expansion
"The IRI cached for `alias:loc`, or 0 (error.c)."
function cached_expansion(caches::prefix_caches, alias::word, loc::word)::word
    for c in caches.cache
        gen0 = @atomic c.generation
        uri = @atomic c.uri
        if (@atomic c.loc) == loc && (@atomic c.alias) == alias &&
            gen0 == (@atomic c.generation)
            return uri
        end
    end
    return word(0)
end

# ORIGINAL: the lines cache_expansion and flush_prefix_cache share: they empty an entry they have locked.
"Empty the locked entry `c`; its old `(loc, uri)`."
function _clear_prefix_cache(c::prefix_cache)::Tuple{word, word}
    old = ((@atomic c.loc), (@atomic c.uri))
    @atomic c.loc = 0
    @atomic c.alias = 0
    @atomic c.uri = 0
    @atomic c.generation += 1
    return old
end

# ORIGINAL: C's `PL_unregister_atom(a)` of an atom that may be 0.
"Give up a reference on the atom `a`, unless it is 0."
function _rdf_unregister(ld::PL_local_data, a::word)::Nothing
    a == 0 || PL_unregister_atom(ld.atoms, a, ld)
    return nothing
end

# PORT: error.c cache_expansion
"Remember that `alias:loc` is `uri`, in the next entry no other thread has locked (error.c)."
function cache_expansion(
    ld::PL_local_data, caches::prefix_caches, alias::word, loc::word, uri::word
)::Nothing
    i = (@atomic caches.cache_ptr += 1) % PREFIX_EXPAND_ENTRIES
    while true
        c = caches.cache[i + 1]
        if (@atomicreplace c.locked UInt32(0) => UInt32(1)).success
            olocal, ouri = _clear_prefix_cache(c)
            @atomic c.uri = uri
            @atomic c.alias = alias
            @atomic c.loc = loc
            PL_register_atom(ld.atoms, loc)
            PL_register_atom(ld.atoms, uri)
            _rdf_unregister(ld, olocal)
            _rdf_unregister(ld, ouri)
            @atomic c.locked = UInt32(0)
            return nothing
        end
        i = (i + 1) % PREFIX_EXPAND_ENTRIES
    end
end

# PORT: error.c flush_prefix_cache
"Empty the cache, after a prefix has changed (error.c)."
function flush_prefix_cache(ld::PL_local_data, caches::prefix_caches)::Nothing
    for c in caches.cache
        while !(@atomicreplace c.locked UInt32(0) => UInt32(1)).success
            ccall(:jl_cpu_pause, Cvoid, ())                     # spin lock
        end
        olocal, ouri = _clear_prefix_cache(c)
        _rdf_unregister(ld, olocal)
        _rdf_unregister(ld, ouri)
        @atomic c.locked = UInt32(0)
    end
    return nothing
end

# PORT: error.h get_atom_or_var_ex
# DIVERGES: returns the atom word, 0 for a variable, or `nothing` where C returns false, where C writes `*a`.
"The atom `t` holds, 0 for a variable; else raises `type_error(atom, t)` (error.h)."
function get_atom_or_var_ex(ld::PL_local_data{T}, t::term_t)::Union{Nothing, word} where {T}
    a = PL_get_atom(ld, t)
    a === nothing || return _atom_word!(ld, a)
    PL_is_variable(ld, t) && return word(0)
    PL_type_error(ld, "atom", t)
    return nothing
end

# PORT: error.h get_bool_arg_ex
# DIVERGES: returns the Boolean, or `nothing` where C returns false, where C writes `*val`.
"The Boolean argument `a` of `t`; raises a type error if there is none (error.h)."
function get_bool_arg_ex(
    ld::PL_local_data{T}, a::Int, t::term_t
)::Union{Nothing, Bool} where {T}
    arg = PL_new_term_ref(ld)
    if !PL_get_arg(ld, a, t, arg)
        PL_type_error(ld, "compound", t)
        return nothing
    end
    return PL_get_bool_ex(ld, arg)
end

# PORT: error.c get_prefixed_iri
# DIVERGES: returns the atom word, or `nothing` where C returns false, where C writes `*ap`.
"The IRI of a term `alias:local`, from the cache or by expanding its prefix (error.c)."
function get_prefixed_iri(
    ld::PL_local_data{T}, db::rdf_db, t::term_t
)::Union{Nothing, word} where {T}
    if PL_is_functor(ld, t, mk_sym(T, Symbol(":")), 2)
        a = PL_new_term_ref(ld)

        PL_get_arg(ld, 1, t, a)
        x = PL_get_atom(ld, a)
        x === nothing && return nothing
        alias = _atom_word!(ld, x)
        PL_get_arg(ld, 2, t, a)
        y = PL_get_atom(ld, a)
        y === nothing && return nothing
        loc = _atom_word!(ld, y)

        uri = cached_expansion(db.prefix_caches, alias, loc)
        uri != 0 && return uri

        uri = expand_prefix(ld, db, alias, loc)
        if uri != 0
            cache_expansion(ld, db.prefix_caches, alias, loc, uri)
            return uri
        end
    end

    return nothing
end

# PORT: error.h get_iri_ex
# DIVERGES: returns the atom word, or `nothing` where C returns false, where C writes `*a`.
"The IRI `t` holds, as an atom or as `alias:local`; else raises `type_error(iri, t)` (error.h)."
function get_iri_ex(
    ld::PL_local_data{T}, db::rdf_db, t::term_t
)::Union{Nothing, word} where {T}
    a = PL_get_atom(ld, t)
    a === nothing || return _atom_word!(ld, a)
    uri = get_prefixed_iri(ld, db, t)
    uri === nothing || return uri
    PL_type_error(ld, "iri", t)
    return nothing
end

# PORT: error.h get_resource_or_var_ex
# DIVERGES: returns the atom word, 0 for a variable, or `nothing` where C returns false, where C writes `*a`.
"The resource `t` holds, 0 for a variable; `nothing` for a literal, else a type error (error.h)."
function get_resource_or_var_ex(
    ld::PL_local_data{T}, db::rdf_db, t::term_t
)::Union{Nothing, word} where {T}
    a = PL_get_atom(ld, t)
    a === nothing || return _atom_word!(ld, a)
    PL_is_variable(ld, t) && return word(0)
    uri = get_prefixed_iri(ld, db, t)
    uri === nothing || return uri
    is_literal(ld, t) && return nothing                         # fail on rdf(literal(_), ...)
    PL_type_error(ld, "atom", t)
    return nothing
end
