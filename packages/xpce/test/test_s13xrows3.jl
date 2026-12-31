# ORIGINAL: S13XROWS3's repairs: the rows of xpce (s13xrows_common.jl, expected values from swipl 11.1.0) that differed.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13xrows_common.jl"))

@testset "S13XROWS3: the repaired rows == swipl" begin
    _xr_check("test_s13xrows3")
end

@testset "S13XROWS3: what counts as a memory word and what does not" begin
    f = _xr_memory_word
    cache = "editor-slot(isearch_cache,ok(address))"
    @test f(cache, "editor-slot(isearch_cache,ok(178576))")
    @test f(
        "list_browser-slot(selection_before,ok(0))",
        "list_browser-slot(selection_before,ok(65536))"
    )
    @test !f(cache, "editor-slot(isearch_cache,ok(@(nil)))")
    @test !f(cache, "editor-slot(fragment_cache,ok(1))")
    @test !f(cache, "JULIA BoundsError")
    @test !f("list_browser-slot(caret,ok(0))", "list_browser-slot(caret,ok(5))")
    @test !f("chain-get(x,ok(address))", "chain-get(x,ok(5))")
    g = _xr_behind_object
    row = "c(popup,call(s,show_pullright_menu,wrong))"
    @test g(row, "JULIA BoundsError attempt to access")
    @test !g(row, "popup-s-show_pullright_menu-wrong-ok(sent)")
    @test !g(
        "c(popup,call(s,show_pullright_menu,ok))", "JULIA BoundsError attempt to access"
    )
end
