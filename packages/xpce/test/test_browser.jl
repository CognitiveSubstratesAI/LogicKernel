# ORIGINAL: test of packages/xpce/src/win/browser.jl. The expected values are worked out from browser.c (no xpce runs here). The
# list_browser is a record and its functions only note what they are given.
include("booted_windows.jl")

for f in (
    :requestGeometryListBrowser, :selectionListBrowser, :selectedListBrowser,
    :scrollToListBrowser,
    :normaliseListBrowser, :typedListBrowser, :clearDict, :backgroundListBrowser
)
    note(f, true)
end
const LIST = record(X.ListBrowser, :ClassListBrowser)
LIST.dict = X.NIL
LIST.popup = X.NIL
function browser_of(lb)
    b = record(X.Browser, :ClassBrowser)
    b.list_browser = lb
    b.graphicals = b.fixed_graphicals = held(new(:ClassChain))
    b.frame = b.device = X.NIL
    return b
end

@testset "what the list_browser does" begin                # browser.c: the methods overruled
    b = browser_of(LIST)
    drawn()
    X.requestGeometryBrowser(b, int(1), int(2), int(3), int(4))
    X.selectionBrowser(b, int(5))
    X.selectedBrowser(b, int(6))
    X.scrollToBrowser(b, int(7))
    X.normaliseBrowser(b, int(8))
    X.clearBrowser(b)
    X.backgroundBrowser(b, X.NIL)
    @test drawn() == [
        (:requestGeometryListBrowser, LIST, int(1), int(2), int(3), int(4)),
        (:selectionListBrowser, LIST, int(5)), (:selectedListBrowser, LIST, int(6)),
        (:scrollToListBrowser, LIST, int(7)), (:normaliseListBrowser, LIST, int(8)),
        (:clearDict, X.NIL), (:backgroundListBrowser, LIST, X.NIL)
    ]
end

@testset "keys" begin                                      # browser.c typedBrowser: delegated, the window has them
    b = browser_of(LIST)
    drawn()
    @test X.typedBrowser(b, int('a'), X.DEFAULT) &&
        drawn() == [(:typedListBrowser, LIST, int('a'))]
    @test !X.typedBrowser(b, int('a'), X.ON) && isempty(drawn())
end

@testset "popup and contents" begin                        # browser.c popupBrowser, getContainsBrowser
    b = browser_of(LIST)
    p = popup("actions", "one")
    @test X.popupBrowser(b, p) && LIST.popup == p && X.getPopupBrowser(b) == p
    shown = held(X.Chain(new(:ClassChain, int(1))))
    standin(:getContainsListBrowser, lb -> shown)
    @test X.getContainsBrowser(b) == shown
    X.@assign b fixed_graphicals held(new(:ClassChain, int(2)))
    @test values_of(X.getContainsBrowser(b)) == [int(1), int(2)]
    standin(:getContainsListBrowser, lb -> nothing)
    @test values_of(X.getContainsBrowser(b)) == [int(2)]
end
