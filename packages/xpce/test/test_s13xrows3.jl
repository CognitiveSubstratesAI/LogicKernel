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

@testset "S13XROWS3: the one row that the first hour of the day changes" begin
    at(h, m) = Libc.time(Libc.TmStruct(0, m, h, 2, 0, 127, 0, 0, -1))             # 2 January 2027, local time
    f(now; key="c(date,call(s,after,ok))", got="date-s-after-ok-false") =
        _xr_first_hour(key, got; now)
    @test f(at(0, 0)) && f(at(0, 49)) && f(at(1, 0) - 1) && f(at(1, 0) + 30)
    @test !f(at(1, 2)) && !f(at(12, 0)) && !f(at(23, 59))
    @test !f(at(0, 49); got="date-s-after-ok-ok(wrong)")
    @test !f(at(0, 49); key="c(date,call(s,after,more))")
end

@testset "S13XROWS3: what another C library may change, and what not" begin
    f(want, got; key="c(colour,call(g,distance,ok))", other=true) =
        _xr_libm_digit(key, want, got; other)
    want = "colour-g-distance-ok-ok(39.54600761616622)"
    @test f(want, "colour-g-distance-ok-ok(39.54600761616621)")
    @test !f(want, "colour-g-distance-ok-ok(39.54600761616621)"; other=false)      # the library of the record: exact
    @test !f(want, "colour-g-distance-ok-ok(39.546007617)")                        # more than the last digits
    @test f(
        "colour-g-distance-ok-ok(31.19482616861)",
        "colour-g-distance-ok-ok(31.194826168609914)"
    )      # Ubuntu 26.04 on GitHub
    @test !f(
        "colour-g-distance-ok-ok(31.19482616861)", "colour-g-distance-ok-ok(31.194826168)"
    )
    @test !f(want, "colour-g-distance-ok-false")
    @test !f(
        want,
        "colour-g-distance-ok-ok(39.54600761616621)";
        key="c(line,call(g,distance,ok))"
    )
    @test f("ok([1.5,2.5])", "ok([1.5000000000000002,2.5])"; key="g(colour_distance)")
    @test !f("ok([1.5,2.5])", "ok([1.5])"; key="g(colour_distance)")
end
