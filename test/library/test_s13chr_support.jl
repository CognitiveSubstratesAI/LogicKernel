# ORIGINAL: the foreign library chr_support (packages/chr/chr_support.jl); the cases are test_s13chr_support.pl's.
# Upstream builds no such library: no static extension names it, and the test binds it with `install_chr_support`.
# NOT RUN when written (edit-only, S13CHR): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _CHRSUP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/chr/chr_support [$(nameof(_CHRSUP))]" begin
    T = _CHRSUP
    gd = LK.PL_global_data{T}()
    gd.halt_exit = false
    ld = LK.PL_local_data{T}(gd)
    @test !("chr_support" in [n for (n, _) in LK.static_extensions])
    LK.install_chr_support(gd, ld, LK.MODULE_user(gd))
    st, ball = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13chr_support.pl"))
    @test st === :ok && ball === nothing
    for name in (
        :t_no_such_library,
        :t_directive_succeeds,
        :t_member,
        :t_member_var,
        :t_member_identical_only,
        :t_member_absent,
        :t_member_partial,
        :t_lookup_pair,
        :t_lookup_pair_other_key,
        :t_lookup_list,
        :t_lookup_list_absent,
        :t_lookup_empty_bucket,
        :t_lookup_values_clash,
        :t_lookup_no_capacity,
        :t_lookup_no_hash
    )
        @testset "$name" begin
            @test _pk_holds(ld, T, lk_sym(T, name))
        end
    end
end
