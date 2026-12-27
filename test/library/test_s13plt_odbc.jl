# ORIGINAL: upstream's own tests of packages/odbc, the files byte for byte the pin's, run by test/library/pk_tests_runner.jl.
# NOT RUN when written (edit-only, S13ODPLT): every expectation on the kernel is UNVERIFIED: gate decides.
#
# The row runs where two things are there: the ODBC driver manager (ODBC_LIBRARY) and SWIPL_TEST_ODBC_DRIVER, the
# connection string upstream's test_odbc/0 reads (without it test_odbc/0 succeeds and runs no test). Where either is
# missing the row is skipped with its name (Broken, never a pass) and only the load of the file is checked.
#
# not run in CI: packages/odbc/test_odbc.pl: missing tool: an ODBC database driver with a data source (SWIPL_TEST_ODBC_DRIVER)

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKODBC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"Whether this machine has the ODBC driver manager."
_pkodbc_manager()::Bool = LK.PL_dlopen(LK.ODBC_LIBRARY, 2) != C_NULL

"Whether the connection string upstream's test_odbc/0 reads is given."
_pkodbc_driver()::Bool = !isempty(get(ENV, "SWIPL_TEST_ODBC_DRIVER", ""))

@testset "packages/odbc/test_odbc.pl [$(nameof(_PKODBC))]" begin
    manager, driver = _pkodbc_manager(), _pkodbc_driver()
    if manager && driver
        pk_run_test_file(_PKODBC, "odbc", "test_odbc.pl", :test_odbc)
    else
        dir = joinpath(_PK_PACKAGES, "odbc")
        cd(dir) do
            gd = LK.PL_global_data{_PKODBC}()
            gd.halt_exit = false
            ld = LK.PL_local_data{_PKODBC}(gd)
            st, ball = LK.load_file!(gd, ld, joinpath(dir, "test_odbc.pl"))
            @test st === :ok && ball === nothing
        end
        # a skip prints its expression, not a computed value: one literal for each thing that is missing
        if !manager
            @test_skip "NOT RUN: packages/odbc/test_odbc.pl, missing the ODBC driver manager libodbc.so.2"
        end
        if !driver
            @test_skip "NOT RUN: packages/odbc/test_odbc.pl, missing the connection string SWIPL_TEST_ODBC_DRIVER"
        end
    end
end
