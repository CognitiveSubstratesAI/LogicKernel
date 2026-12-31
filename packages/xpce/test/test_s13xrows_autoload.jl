# ORIGINAL: xpce's library predicates are autoloaded (packages/xpce/CMakeLists.txt xpce-predicate-index), as swipl 11.1.0 with xpce does.
# A module that imports only library(pce) calls chain_list/2 of library(pce_util); without prolog/lib/INDEX.pl it is unknown.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel

include(joinpath(@__DIR__, "upstream_tests.jl"))     # LK, UP_T, UP_DRIVER, up_missing, _pk_holds

@testset "S13XROWS autoload: chain_list/2 through library(pce)" begin
    missing_ = up_missing()
    if !isempty(missing_)
        @info "rows of xpce skipped: not on this system: $(join(missing_, ", "))"
        @test_skip isempty(missing_)
    else
        mktempdir() do tmp
            withenv("SDL_VIDEODRIVER" => "dummy", "XDG_CONFIG_HOME" => tmp) do
                gd = LK.PL_global_data{UP_T}()
                gd.halt_exit = false
                ld = LK.PL_local_data{UP_T}(gd)
                m = joinpath(tmp, "s13x_al.pl")
                write(
                    m,
                    """
           :- module(s13x_al, []).
           :- use_module(library(pce)).
           s13x_al :- new(C, chain(a, b)), chain_list(C, L), L == [a, b].
           """
                )
                driver = joinpath(tmp, "s13x_al_driver.pl")
                write(driver, UP_DRIVER * """
                :- use_module('$m', []).
                s13x_autoload :- s13x_al:s13x_al.
                """)
                st, ball = LK.load_file!(gd, ld, driver)
                @test st === :ok && ball === nothing
                @test _pk_holds(ld, UP_T, lk_sym(UP_T, :s13x_autoload))
            end
        end
    end
end
