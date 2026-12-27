# UPSTREAM: swipl-devel packages/semweb/rdf_db.c @ 273ae2b588c1
# CLASS: code
# COPYRIGHT: Copyright (c)  2003-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#                          VU University Amsterdam
#                          CWI, Amsterdam
#
# S13RDF27: the last predicates of rdf_db.c (snapshot release, label matching, comparison, blank nodes,
# version) and the registration (install_rdf_db, register_resource_predicates of resource.c).
# rdf_debug, rdf_print_predicate_cloud and rdf_checks_literal_references are in debug.jl.
# init_errors and the MKFUNCTOR/atom block have no counterpart: a functor or atom is made where it is used.
# The registered names of rdf_gc_info_, rdf_statistics_, rdf_set and the others of the C's ranges 3985-4445 and
# 9064-9500 are defined in their own files.

# PORT: rdf_db.c rdf_delete_snapshot
"`rdf_delete_snapshot(+Snapshot)` (rdf_db.c)."
function rdf_delete_snapshot(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    t = PL__t0
    db = rdf_current_db(ld)
    rc, ss = get_snapshot(ld, db, t)

    if rc == 1
        free_snapshot(db, ss::snapshot) && return FTRUE
        rc = -1
    end

    if rc == -1
        PL_existence_error(ld, "rdf_snapshot", t)
        return FFALSE
    end

    PL_type_error(ld, "rdf_snapshot", t)
    return FFALSE
end

# PORT: rdf_db.c get_text_ex
# DIVERGES: returns the text or `nothing`, where C fills `*txt` and answers false; the text is a copy.
"The text of the atom or string `term`; `nothing` after raising (rdf_db.c)."
function get_text_ex(ld::PL_local_data, term::term_t)::Union{Nothing, rdf_text}
    narrow = PL_get_nchars(ld, term, CVT_ATOM | CVT_STRING)
    narrow === nothing || return rdf_text(narrow[2][1:narrow[1]], false, narrow[1])
    wide = PL_get_wchars(ld, term, CVT_ATOM | CVT_STRING | CVT_EXCEPTION)
    wide === nothing && return nothing
    return rdf_text(collect(reinterpret(UInt8, htol.(wide))), true, length(wide))
end

# PORT: rdf_db.c match_label
# The test of `exact` is a statement of its own, so the chain that follows raises for it.
"`rdf_match_label(+How, +Search, +Label)` (rdf_db.c)."
function match_label(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    how = PL__t0
    a = PL_get_atom_ex(ld, how)
    a === nothing && return FFALSE
    f = get_text_ex(ld, PL__t0 + 1)
    f === nothing && return FFALSE
    l = get_text_ex(ld, PL__t0 + 2)
    l === nothing && return FFALSE

    h = _atom_word!(ld, a)
    type = 0x00
    if h == _atom_word!(ld, mk_sym(T, :exact))
        type = STR_MATCH_ICASE
    end
    if h == _atom_word!(ld, mk_sym(T, :icase))
        type = STR_MATCH_ICASE
    elseif h == _atom_word!(ld, mk_sym(T, :substring))
        type = STR_MATCH_SUBSTRING
    elseif h == _atom_word!(ld, mk_sym(T, :word))
        type = STR_MATCH_WORD
    elseif h == _atom_word!(ld, mk_sym(T, :prefix))
        type = STR_MATCH_PREFIX
    elseif h == _atom_word!(ld, mk_sym(T, :like))
        type = STR_MATCH_LIKE
    else
        PL_domain_error(ld, "search_method", how)
        return FFALSE
    end

    return match_text(ld, type, f, l) ? FTRUE : FFALSE
end

# PORT: rdf_db.c lang_matches
"`lang_matches(+Lang, +Pattern)` (rdf_db.c)."
function lang_matches(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    l = PL_get_atom_ex(ld, PL__t0)
    l === nothing && return FFALSE
    p = PL_get_atom_ex(ld, PL__t0 + 1)
    p === nothing && return FFALSE

    return atom_lang_matches(ld, _atom_word!(ld, l), _atom_word!(ld, p)) ? FTRUE : FFALSE
end

# PORT: rdf_db.c rdf_compare
"`rdf_compare(-Dif, +Object1, +Object2)` (rdf_db.c)."
function rdf_compare(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    dif = PL__t0
    db = rdf_current_db(ld)
    ta = triple()
    tb = triple()
    rc = false

    if get_object(ld, db, PL__t0 + 1, ta) && get_object(ld, db, PL__t0 + 2, tb)
        if ta.object_is_literal && tb.object_is_literal
            lex = literal_ex(ta.object_literal::literal, rdf_atom_info(word(0)))
            prepare_literal_ex(lex)
            d = compare_literals(ld, lex, tb.object_literal::literal)
        elseif !ta.object_is_literal && !tb.object_is_literal
            d = cmp_atoms(ld, ta.object_resource, tb.object_resource)
        else
            d = ta.object_is_literal ? -1 : 1
        end

        ad = if d < 0
            Symbol("<")
        elseif d > 0
            Symbol(">")
        else
            Symbol("=")
        end
        rc = PL_unify_atom(ld, dif, mk_sym(T, ad))
    end

    free_unallocated_triple(ld, db, ta)
    free_unallocated_triple(ld, db, tb)

    return rc ? FTRUE : FFALSE
end

# PORT: rdf_db.c rdf_is_bnode
"`rdf_is_bnode(+Id)`: an atom that starts `_:` or `__` (rdf_db.c)."
function rdf_is_bnode(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s = PL_get_nchars(ld, PL__t0, CVT_ATOM)
    if s !== nothing && s[1] >= 2 && s[2][1] == UInt8('_') &&
        (s[2][2] == UInt8(':') || s[2][2] == UInt8('_'))
        return FTRUE
    end

    return FFALSE
end

# PORT: rdf_db.c rdf_version
"`rdf_version(-Version)` (rdf_db.c)."
function rdf_version(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return PL_unify_integer(ld, PL__t0, RDF_VERSION) ? FTRUE : FFALSE
end

# ORIGINAL: the varargs forms of the four predicates rdf_db.c registers with one argument per term: an extension's entry is
# called with the varargs convention (`_fcall_va`, src/pl-ext.jl), whatever its C registration says.
"`rdf_assert/3` called with the varargs convention."
rdf_assert3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
) where {T} = rdf_assert3(ld, PL__t0, PL__t0 + 1, PL__t0 + 2)

"`rdf_assert/4` called with the varargs convention."
rdf_assert4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
) where {T} = rdf_assert4(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3)

"`rdf_transaction/3` called with the varargs convention."
rdf_transaction3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
) where {T} = rdf_transaction(ld, PL__t0, PL__t0 + 1, PL__t0 + 2)

"`rdf_active_transactions_/1` called with the varargs convention."
rdf_active_transactions1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
) where {T} = rdf_active_transactions(ld, PL__t0)

"The registration table of install_rdf_db (rdf_db.c) and register_resource_predicates (resource.c), in the C's order."
const rdf_db_extension = (
    register_resource_predicates...,
    # install_rdf_db (rdf_db.c)
    PL_extension("rdf_version", 1, rdf_version, PL_FA_VARARGS),
    PL_extension("rdf_assert", 3, rdf_assert3_va, PL_FA_VARARGS),
    PL_extension("rdf_assert", 4, rdf_assert4_va, PL_FA_VARARGS),
    PL_extension("rdf_update", 4, rdf_update, PL_FA_VARARGS),
    PL_extension("rdf_update", 5, rdf_update5, PL_FA_VARARGS),
    PL_extension("rdf_retractall", 3, rdf_retractall3, PL_FA_VARARGS),
    PL_extension("rdf_retractall", 4, rdf_retractall4, PL_FA_VARARGS),
    PL_extension("rdf", 3, rdf3, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS),
    PL_extension("rdf", 4, rdf4, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS),
    PL_extension("rdf_has", 4, rdf_has4, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS),
    PL_extension("rdf_has", 3, rdf_has3, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS),
    PL_extension("rdf_gc_", 0, rdf_gc, PL_FA_VARARGS),
    PL_extension("rdf_add_gc_time", 1, rdf_add_gc_time, PL_FA_VARARGS),
    PL_extension("rdf_gc_info_", 1, rdf_gc_info, PL_FA_VARARGS),
    PL_extension(
        "rdf_statistics_", 1, rdf_statistics, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("rdf_set", 1, rdf_set, PL_FA_VARARGS),
    PL_extension("rdf_update_duplicates", 0, rdf_update_duplicates, PL_FA_VARARGS),
    PL_extension("rdf_warm_indexes", 1, rdf_warm_indexes, PL_FA_VARARGS),
    PL_extension("rdf_generation", 1, rdf_generation, PL_FA_VARARGS),
    PL_extension("rdf_snapshot", 1, rdf_snapshot, PL_FA_VARARGS),
    PL_extension("rdf_delete_snapshot", 1, rdf_delete_snapshot, PL_FA_VARARGS),
    PL_extension("rdf_match_label", 3, match_label, PL_FA_VARARGS),
    PL_extension("rdf_save_db_", 3, rdf_save_db, PL_FA_VARARGS),
    PL_extension("rdf_load_db_", 3, rdf_load_db, PL_FA_VARARGS),
    PL_extension(
        "rdf_reachable", 3, rdf_reachable3, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension(
        "rdf_reachable", 5, rdf_reachable5, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("rdf_reset_db_", 0, rdf_reset_db, PL_FA_VARARGS),
    PL_extension("rdf_set_predicate", 2, rdf_set_predicate, PL_FA_VARARGS),
    PL_extension(
        "rdf_predicate_property_", 2, rdf_predicate_property,
        PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension(
        "rdf_current_predicate", 1, rdf_current_predicate,
        PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension(
        "rdf_current_literal", 1, rdf_current_literal,
        PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("rdf_graph_", 2, rdf_graph, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS),
    PL_extension("rdf_create_graph", 1, rdf_create_graph, PL_FA_VARARGS),
    PL_extension("rdf_destroy_graph", 1, rdf_destroy_graph, PL_FA_VARARGS),
    PL_extension("rdf_set_graph_source", 3, rdf_set_graph_source, PL_FA_VARARGS),
    PL_extension("rdf_graph_source_", 3, rdf_graph_source, PL_FA_VARARGS),
    PL_extension("rdf_estimate_complexity", 4, rdf_estimate_complexity, PL_FA_VARARGS),
    PL_extension(
        "rdf_transaction", 3, rdf_transaction3_va, PL_FA_VARARGS | PL_FA_TRANSPARENT
    ),
    PL_extension(
        "rdf_active_transactions_", 1, rdf_active_transactions1_va, PL_FA_VARARGS
    ),
    PL_extension("rdf_monitor_", 2, rdf_monitor, PL_FA_VARARGS | PL_FA_TRANSPARENT),
    PL_extension("rdf_empty_prefix_cache", 0, pl_empty_prefix_table, PL_FA_VARARGS),
    PL_extension("rdf_is_bnode", 1, rdf_is_bnode, PL_FA_VARARGS),
    PL_extension("rdf_md5", 2, rdf_md5, PL_FA_VARARGS),
    PL_extension("rdf_graph_modified_", 3, rdf_graph_modified_, PL_FA_VARARGS),
    PL_extension("rdf_graph_clear_modified_", 1, rdf_graph_clear_modified_, PL_FA_VARARGS),
    PL_extension("rdf_atom_md5", 3, rdf_atom_md5, PL_FA_VARARGS),
    PL_extension("rdf_debug", 1, rdf_debug, PL_FA_VARARGS),
    PL_extension("rdf_print_predicate_cloud", 2, rdf_print_predicate_cloud, PL_FA_VARARGS),
    PL_extension(
        "rdf_checks_literal_references", 1, rdf_checks_literal_references, PL_FA_VARARGS
    ),
    PL_extension("lang_matches", 2, lang_matches, PL_FA_VARARGS),
    PL_extension("rdf_compare", 3, rdf_compare, PL_FA_VARARGS)
)

# PORT: rdf_db.c install_rdf_db
# DIVERGES: binds each predicate into `m` at `_EXT_RDF_DB_FIRST + k` (src/pl-ext.jl), rdf_resource/1 of
# register_resource_predicates first. The lock and the flags are constants; `keys` is rdf_statistics' own.
"Register the predicates of rdf_db.c, resource.c and atom_map.c in the module `m` (rdf_db.c `install_rdf_db`)."
function install_rdf_db(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    check_index_tables()
    for (k, e) in enumerate(rdf_db_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_RDF_DB_FIRST + k, e.flags
        )
    end
    install_atom_map(gd, ld, m)
    return nothing
end
