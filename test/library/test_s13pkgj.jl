# ORIGINAL: S13PKGJ. The rows of s13pkgj_rows.pl: upstream's fixes in the package files that need something newer.
using LogicKernel
using Test
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _PKGJ = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _pkgj_rows(::Type{T}, names::Vector{Symbol}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, joinpath(@__DIR__, "s13pkgj_rows.pl"))
    @test st === :ok && ball === nothing
    for name in names
        goal = LK.mk_expr(T, T[lk_sym(T, :row), lk_sym(T, name)])
        n = 0
        for _ in LK.query_answers(ld, goal)
            n += 1
            break
        end
        n == 1 || println("S13PKGJ row without an answer: ", name)
        @test n == 1
    end
end

@testset "S13PKGJ: upstream's fixes in the package files" begin
    _pkgj_rows(
        _PKGJ,
        [
            :ip_class_classes,
            :tcp_connect_address_refused,
            :tcp_connect_filter_needs_a_host,
            :http_peer_global_peer_not_trusted,
            :http_peer_local_peer_trusted,
            :http_peer_ip6_peer,
            :safe_goal_module_given,
            :epilog_dropped_code_other_module,
            :pengine_goal_sandboxed_in_its_module,
            :editline_alert_signo_passed,
            :ssl_always_check_subject_declared
        ]
    )
end
