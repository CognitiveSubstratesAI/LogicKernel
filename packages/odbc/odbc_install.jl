# UPSTREAM: swipl-devel packages/odbc/odbc.c @ 86c46b486439
# CLASS: code
# COPYRIGHT: Copyright (c)  2002-2025, University of Amsterdam,
#            VU University Amsterdam, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/odbc C port (Phase 1)
#
# S13ODBC6: the registrations of the foreign library odbc4pl (install_odbc4pl).
# The differences from upstream:
# (1) every predicate is registered as a varargs function, which finds the `odbc_state` of
#     the database.
# (2) `install_odbc4pl` makes the state where the C initialises the context lock; the
#     atoms and functors the C makes here are made where they are used.
# (3) libodbc is not linked: loading the library succeeds without a driver manager, and
#     the first call that needs libodbc raises `error(shared_object(open, Message), _)`.
# (4) nothing unloads a static extension, so the kernel does not call `uninstall_odbc`.

# No upstream twin: the address of the C's static variables, `GD->` being an argument here.
"The `odbc_state` of the database `ld` runs in; `install_odbc4pl` made it."
function odbc_current_state(ld::PL_local_data{T})::odbc_state{T} where {T}
    return _query_gd(ld).odbc_states[1]::odbc_state{T}
end

# ORIGINAL: the varargs entry of `odbc_set_option/1`; (1).
"`odbc_set_option/1` (odbc.c)."
function pl_odbc_set_option1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_odbc_set_option(ld, odbc_current_state(ld), PL__t0) ? FTRUE : FFALSE
end

# ORIGINAL: the varargs entry of `odbc_connect/3`; (1).
"`odbc_connect/3` (odbc.c)."
function pl_odbc_connect3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return if pl_odbc_connect(
        ld, odbc_current_state(ld), PL__t0, PL__t0 + 1, PL__t0 + 2
    )
        FTRUE
    else
        FFALSE
    end
end

# ORIGINAL: the varargs entry of `odbc_disconnect/1`; (1).
"`odbc_disconnect/1` (odbc.c)."
function pl_odbc_disconnect1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_odbc_disconnect(ld, odbc_current_state(ld), PL__t0) ? FTRUE : FFALSE
end

# ORIGINAL: the varargs entry of `odbc_current_connections/3`; (1).
"`odbc_current_connections/3` (odbc.c)."
function odbc_current_connections3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return if odbc_current_connections(
        ld, odbc_current_state(ld), PL__t0, PL__t0 + 1, PL__t0 + 2
    )
        FTRUE
    else
        FFALSE
    end
end

# ORIGINAL: the varargs entry of `odbc_set_connection/2`; (1).
"`odbc_set_connection/2` (odbc.c)."
function pl_odbc_set_connection2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return if pl_odbc_set_connection(
        ld, odbc_current_state(ld), PL__t0, PL__t0 + 1
    )
        FTRUE
    else
        FFALSE
    end
end

# ORIGINAL: the varargs entry of `odbc_get_connection/2`; (1).
"`odbc_get_connection/2` (odbc.c)."
function odbc_get_connection2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return odbc_get_connection(ld, odbc_current_state(ld), PL__t0, PL__t0 + 1, PL__ctx)
end

# ORIGINAL: the varargs entry of `odbc_end_transaction/2`; (1).
"`odbc_end_transaction/2` (odbc.c)."
function odbc_end_transaction2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return if odbc_end_transaction(
        ld, odbc_current_state(ld), PL__t0, PL__t0 + 1
    )
        FTRUE
    else
        FFALSE
    end
end

# ORIGINAL: the varargs entry of `odbc_prepare/5`; (1).
"`odbc_prepare/5` (odbc.c)."
function odbc_prepare5_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return if odbc_prepare(
        ld, odbc_current_state(ld), PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__t0 + 4
    )
        FTRUE
    else
        FFALSE
    end
end

# ORIGINAL: the varargs entry of `odbc_clone_statement/2`; (1).
"`odbc_clone_statement/2` (odbc.c)."
function odbc_clone_statement2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return if odbc_clone_statement(
        ld, odbc_current_state(ld), PL__t0, PL__t0 + 1
    )
        FTRUE
    else
        FFALSE
    end
end

# ORIGINAL: the varargs entry of `odbc_free_statement/1`; (1).
"`odbc_free_statement/1` (odbc.c)."
function odbc_free_statement1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return odbc_free_statement(ld, odbc_current_state(ld), PL__t0) ? FTRUE : FFALSE
end

# ORIGINAL: the varargs entry of `odbc_execute/3`; (1).
"`odbc_execute/3` (odbc.c)."
function odbc_execute3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return odbc_execute(ld, odbc_current_state(ld), PL__t0, PL__t0 + 1, PL__t0 + 2, PL__ctx)
end

# ORIGINAL: the varargs entry of `odbc_fetch/3`; (1).
"`odbc_fetch/3` (odbc.c)."
function odbc_fetch3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return if odbc_fetch(
        ld, odbc_current_state(ld), PL__t0, PL__t0 + 1, PL__t0 + 2
    )
        FTRUE
    else
        FFALSE
    end
end

# ORIGINAL: the varargs entry of `odbc_next_result_set/1`; (1).
"`odbc_next_result_set/1` (odbc.c)."
function odbc_next_result_set1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return if odbc_next_result_set(
        ld, odbc_current_state(ld), PL__t0, PL__ctx
    )
        FTRUE
    else
        FFALSE
    end
end

# ORIGINAL: the varargs entry of `odbc_close_statement/1`; (1).
"`odbc_close_statement/1` (odbc.c)."
function odbc_close_statement1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return odbc_close_statement(ld, odbc_current_state(ld), PL__t0) ? FTRUE : FFALSE
end

# ORIGINAL: the varargs entry of `odbc_cancel_thread/1`; (1).
"`odbc_cancel_thread/1` (odbc.c)."
function odbc_cancel_thread1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return odbc_cancel_thread(ld, odbc_current_state(ld), PL__t0) ? FTRUE : FFALSE
end

# ORIGINAL: the varargs entry of `odbc_query/4`; (1).
"`odbc_query/4` (odbc.c)."
function pl_odbc_query4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_odbc_query(
        ld, odbc_current_state(ld), PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__ctx
    )
end

# ORIGINAL: the varargs entry of `odbc_tables/2`; (1).
"`odbc_tables/2` (odbc.c)."
function odbc_tables2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return odbc_tables(ld, odbc_current_state(ld), PL__t0, PL__t0 + 1, PL__ctx)
end

# ORIGINAL: the varargs entry of `odbc_column/3`; (1).
"`odbc_column/3` (odbc.c)."
function pl_odbc_column3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_odbc_column(
        ld, odbc_current_state(ld), PL__t0, PL__t0 + 1, PL__t0 + 2, PL__ctx
    )
end

# ORIGINAL: the varargs entry of `odbc_types/3`; (1).
"`odbc_types/3` (odbc.c)."
function odbc_types3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return odbc_types(ld, odbc_current_state(ld), PL__t0, PL__t0 + 1, PL__t0 + 2, PL__ctx)
end

# ORIGINAL: the varargs entry of `odbc_data_sources/1`; (1).
"`odbc_data_sources/1` (odbc.c)."
function odbc_data_sources1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return odbc_data_sources(ld, odbc_current_state(ld), PL__t0) ? FTRUE : FFALSE
end

# ORIGINAL: the varargs entry of `$odbc_statistics/1`; (1).
"`\$odbc_statistics/1` (odbc.c)."
function odbc_statistics1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return odbc_statistics_1(ld, odbc_current_state(ld), PL__t0) ? FTRUE : FFALSE
end

# ORIGINAL: the varargs entry of `odbc_debug/1`; (1).
"`odbc_debug/1` (odbc.c)."
function odbc_debug1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return odbc_debug(ld, odbc_current_state(ld), PL__t0) ? FTRUE : FFALSE
end

# ORIGINAL: the varargs entry of `odbc_primary_key/3`; (1).
"`odbc_primary_key/3` (odbc.c)."
function odbc_primary_key3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return odbc_primary_key(
        ld, odbc_current_state(ld), PL__t0, PL__t0 + 1, PL__t0 + 2, PL__ctx
    )
end

# ORIGINAL: the varargs entry of `odbc_foreign_key/4`; (1).
"`odbc_foreign_key/4` (odbc.c)."
function odbc_foreign_key4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return odbc_foreign_key(
        ld, odbc_current_state(ld), PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__ctx
    )
end

# ORIGINAL: the DET and NDET lines of install_odbc4pl as a table, in the C's order.
"The predicates of odbc4pl."
const odbc4pl_extension = (
    PL_extension("odbc_set_option", 1, pl_odbc_set_option1_va, PL_FA_VARARGS),
    PL_extension("odbc_connect", 3, pl_odbc_connect3_va, PL_FA_VARARGS),
    PL_extension("odbc_disconnect", 1, pl_odbc_disconnect1_va, PL_FA_VARARGS),
    PL_extension(
        "odbc_current_connections",
        3,
        odbc_current_connections3_va,
        PL_FA_VARARGS
    ),
    PL_extension("odbc_set_connection", 2, pl_odbc_set_connection2_va, PL_FA_VARARGS),
    PL_extension(
        "odbc_get_connection",
        2,
        odbc_get_connection2_va,
        PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("odbc_end_transaction", 2, odbc_end_transaction2_va, PL_FA_VARARGS),
    PL_extension("odbc_prepare", 5, odbc_prepare5_va, PL_FA_VARARGS),
    PL_extension("odbc_clone_statement", 2, odbc_clone_statement2_va, PL_FA_VARARGS),
    PL_extension("odbc_free_statement", 1, odbc_free_statement1_va, PL_FA_VARARGS),
    PL_extension(
        "odbc_execute", 3, odbc_execute3_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("odbc_fetch", 3, odbc_fetch3_va, PL_FA_VARARGS),
    PL_extension("odbc_next_result_set", 1, odbc_next_result_set1_va, PL_FA_VARARGS),
    PL_extension("odbc_close_statement", 1, odbc_close_statement1_va, PL_FA_VARARGS),
    PL_extension("odbc_cancel_thread", 1, odbc_cancel_thread1_va, PL_FA_VARARGS),
    PL_extension(
        "odbc_query",
        4,
        pl_odbc_query4_va,
        PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("odbc_tables", 2, odbc_tables2_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS),
    PL_extension(
        "odbc_column", 3, pl_odbc_column3_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("odbc_types", 3, odbc_types3_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS),
    PL_extension("odbc_data_sources", 1, odbc_data_sources1_va, PL_FA_VARARGS),
    PL_extension("\$odbc_statistics", 1, odbc_statistics1_va, PL_FA_VARARGS),
    PL_extension("odbc_debug", 1, odbc_debug1_va, PL_FA_VARARGS),
    PL_extension(
        "odbc_primary_key", 3, odbc_primary_key3_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension(
        "odbc_foreign_key", 4, odbc_foreign_key4_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    )
)

# PORT: odbc.c install_odbc4pl
# DIVERGES: (2); the install function gets the database, the engine and the module
# (src/pl-load.jl).
"Make the database's `odbc_state` and register the predicates of odbc4pl in `m`."
function install_odbc4pl(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    isempty(gd.odbc_states) && push!(gd.odbc_states, odbc_state{T}())
    for (k, e) in enumerate(odbc4pl_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_ODBC4PL_FIRST + k, e.flags
        )
    end
    return nothing
end

# PORT: odbc.c uninstall_odbc
# DIVERGES: the engine (for the error of a missing libodbc) and the state are arguments; an environment that exists was made
# by libodbc, so `SQLFreeEnv` is found there. (upstream: TBD, make sure the library is not in use)
"Free the ODBC environment (odbc.c)."
function uninstall_odbc(ld::PL_local_data{T}, st::odbc_state{T})::Nothing where {T}
    lock(st.mutex)
    try
        if st.henv != C_NULL
            fn = odbc_symbol(ld, st, "SQLFreeEnv")
            fn === nothing || @ccall gc_safe = true $fn(st.henv::SQLHANDLE)::SQLRETURN
            st.henv = C_NULL
        end
    finally
        unlock(st.mutex)
    end
    return nothing
end
