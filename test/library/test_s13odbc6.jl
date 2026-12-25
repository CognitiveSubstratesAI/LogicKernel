# ORIGINAL: S13ODBC6, the registrations of odbc4pl (packages/odbc/odbc_install.jl):
# `use_foreign_library` binds the predicates, those that call no driver answer, and a
# missing driver manager is a named error at the first call (swipl fails at load time
# there: DIVERGES (3) of odbc_install.jl). NOT RUN when written: gate decides.
#
# NOT TESTED here, because they need libodbc and an ODBC driver: odbc_connect/3,
# odbc_driver_connect/3, odbc_disconnect/1, odbc_current_connection/2,
# odbc_set_connection/2, odbc_get_connection/2, odbc_end_transaction/2, odbc_prepare/5,
# odbc_clone_statement/2, odbc_free_statement/1, odbc_execute/2,3, odbc_fetch/3,
# odbc_next_result_set/1, odbc_close_statement/1 on a statement, odbc_cancel_thread/1,
# odbc_query/2,3,4, odbc_current_table/2,3, odbc_table_column/3, odbc_type/3,
# odbc_data_source/2 with sources, odbc_table_primary_key/3, odbc_table_foreign_key/5
# (packages/odbc/test_odbc.pl).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE - built on the term layer; all types in CI and milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _ODBC6 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# one clause for each row: it succeeds exactly when the answer is the expected one
const _O6_PROGRAM = """
:- use_foreign_library(foreign(odbc4pl)).

bound(N/A) :- current_predicate(user:N/A).
t(t01) :- forall(member(P,
    [odbc_set_option/1, odbc_connect/3, odbc_disconnect/1, odbc_current_connections/3,
     odbc_set_connection/2, odbc_get_connection/2, odbc_end_transaction/2, odbc_prepare/5,
     odbc_clone_statement/2, odbc_free_statement/1, odbc_execute/3, odbc_fetch/3,
     odbc_next_result_set/1, odbc_close_statement/1, odbc_cancel_thread/1, odbc_query/4,
     odbc_tables/2, odbc_column/3, odbc_types/3, odbc_data_sources/1, '\$odbc_statistics'/1,
     odbc_debug/1, odbc_primary_key/3, odbc_foreign_key/4]), bound(P)).
t(t02) :- '\$odbc_statistics'(statements(C, F)), C == 0, F == 0.
t(t03) :- odbc_debug(0).
t(t04) :- catch(odbc_debug(x), error(type_error(integer, x), _), true).
t(t05) :- catch('\$odbc_statistics'(x), error(type_error(compound, x), _), true).
t(t06) :- catch('\$odbc_statistics'(x(_)),
    error(domain_error(odbc_statistics, x(_)), _), true).
no_manager :- catch(odbc_data_sources(_), error(shared_object(open, _), _), true).
"""

"The number of answers of `goal` (a name of arity `length(args)`) in `user`."
function _o6_count(ld, goal::Symbol, args::Vector{_ODBC6})
    g = if isempty(args)
        lk_sym(_ODBC6, goal)
    else
        LK.mk_expr(_ODBC6, _ODBC6[lk_sym(_ODBC6, goal), args...])
    end
    q = LK.mk_expr(_ODBC6, _ODBC6[lk_sym(_ODBC6, Symbol(":")), lk_sym(_ODBC6, :user), g])
    return count(Returns(true), LK.query_answers(ld, q))
end

@testset "odbc4pl registrations [$(nameof(_ODBC6))]" begin
    mktempdir() do dir
        file = joinpath(dir, "odbc6.pl")
        write(file, _O6_PROGRAM)
        gd = LK.PL_global_data{_ODBC6}()
        ld = LK.PL_local_data{_ODBC6}(gd)
        st, ball = LK.load_file!(gd, ld, file)
        @test st === :ok && ball === nothing
        @test length(LK.odbc4pl_extension) == 24
        @test length(gd.odbc_states) == 1
        for row in (:t01, :t02, :t03, :t04, :t05, :t06)
            @test (row, _o6_count(ld, :t, _ODBC6[lk_sym(_ODBC6, row)])) == (row, 1)
        end
        # DIVERGES (3): only where this machine has no driver manager
        if LK.PL_dlopen(LK.ODBC_LIBRARY, 2) == C_NULL
            @test _o6_count(ld, :no_manager, _ODBC6[]) == 1
        end
    end
end
