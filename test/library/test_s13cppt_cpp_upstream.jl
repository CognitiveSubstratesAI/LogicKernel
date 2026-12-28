# ORIGINAL: upstream's own test of packages/cpp's C++ interface, test_cpp.pl, byte for byte upstream's, run by test/library/pk_tests_runner.jl
# against packages/cpp/test_cpp.jl, and a few rows of our own (test_s13cppt_cpp_rows.pl).
# NOT RUN when written (edit-only, S13CPPT): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKCPP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _PKCPP_ROWS = joinpath(@__DIR__, "test_s13cppt_cpp_rows.pl")

@testset "packages/cpp/test_cpp.pl [$(nameof(_PKCPP))]" begin
    pk_run_test_file(_PKCPP, "cpp", "test_cpp.pl", :test_cpp)
end

@testset "packages/cpp test_cpp.cpp, rows of our own [$(nameof(_PKCPP))]" begin
    gd = LK.PL_global_data{_PKCPP}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_PKCPP}(gd)
    for f in (joinpath(_PK_PACKAGES, "cpp", "test_cpp.pl"), _PKCPP_ROWS)
        st, ball = LK.load_file!(gd, ld, f)
        @test st === :ok && ball === nothing
    end
    @testset "$row" for row in (
        :cppt_enum_order, :cppt_enum_ground_key, :cppt_enum_prune, :cppt_free_blob,
        :cppt_atom_term, :cppt_record_ext2, :cppt_malloc_free, :cppt_unify_atom_list_c,
        :cppt_modules
    )
        @test _pk_holds(ld, _PKCPP, lk_sym(_PKCPP, row))
    end
    # every choice point of enum_map_str_str/4 is gone, and with it its state and its reference on the map
    st = LK._test_cpp(ld)
    @test st.last_state > 0
    @test isempty(st.enum_states)
    maps = [
        b for b in values(LK.cpp_state(gd, LK.PlBlob_objects).objects) if b isa LK.MapStrStr
    ]
    @test !isempty(maps)
    @test all(m -> m.refcount == 0, maps)
end

# The answers are the facts and the rule of likes.pl, asked of swipl 10.1.20 (`happy(X)`, `likes(mary,Y)`); the lines around them are
# likes.cpp's own texts. No built `likes` program was found to ask.
@testset "packages/cpp/likes.cpp [$(nameof(_PKCPP))]" begin
    gd = LK.PL_global_data{_PKCPP}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_PKCPP}(gd)
    st, ball = LK.load_file!(gd, ld, joinpath(_PK_PACKAGES, "cpp", "likes.pl"))
    @test st === :ok && ball === nothing
    function answer(argv::String...)
        cout, cerr = IOBuffer(), IOBuffer()
        rc = LK.likes_main(ld, String[argv...], cout, cerr)
        return (rc, String(take!(cout)), String(take!(cerr)))
    end
    @test answer("-happy") ==
        (0, "Happy people:\n\tmary\n\tmary\n\tjohn\n\tsue\n\tpaul\n\tjane\n", "")
    @test answer("mary") == (
        0,
        "mary likes:\n\tjohn\n\tpotplants\n\tjane\n\tpaul\n\tHeartbreak High\n\tsunbathing\n",
        ""
    )
    @test answer("john", "mary") == (0, "yes\n", "")
    @test answer("mary", "sue") == (0, "no\n", "")
    @test answer() == (0, "Usage: likes x [y] or likes -happy\n", "")
end
