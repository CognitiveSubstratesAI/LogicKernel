# ORIGINAL: upstream's own tests of packages/archive, the files byte for byte the pin's, run by test/library/pk_tests_runner.jl.
# NOT RUN when written (edit-only, S13PLT): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKARCHIVE = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# The file archives three files of the installed system (test_archive.pl:197): `swi('include/SWI-Prolog.h')`, `library('archive.pl')` and
# `swi('boot.prc')`. swipl's home holds all three. This kernel's (tools/build_home.jl) has no C header, because there is no C interface, and no
# boot.prc, because it boots from boot/init.pl. Any two files of these names do: only the library file is read back.
"Put the two files into `home` and answer the Prolog file that makes `home` the first directory of the search path `swi`."
function _pkarchive_home(home::String)::String
    write(joinpath(mkpath(joinpath(home, "include")), "SWI-Prolog.h"), "/* header */\n")
    write(joinpath(home, "boot.prc"), "boot\n")
    prelude = joinpath(home, "swi_home.pl")
    write(
        prelude,
        """
        :- multifile user:file_search_path/2.
        :- dynamic user:file_search_path/2.
        :- asserta(user:file_search_path(swi, '$home')).
        """
    )
    return prelude
end

@testset "packages/archive/test_archive.pl [$(nameof(_PKARCHIVE))]" begin
    mktempdir() do home
        prelude = _pkarchive_home(realpath(home))
        pk_run_test_file(
            _PKARCHIVE, "archive", "test_archive.pl", :test_archive; prelude=[prelude]
        )
    end
end
