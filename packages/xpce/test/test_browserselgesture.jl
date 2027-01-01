# ORIGINAL: evt/browserselgesture.c: selecting in a list_browser, and its scroll bar that gets its events first. Expected
# values are worked out from the C.
include("bare_events.jl")

const List_ = bareclass(35, 36)
const Browser_ = bareclass(37, 38)
X.GD.ClassListBrowser = List_
X.GD.ClassBrowser = Browser_
X.GD.ClassModifier = bareclass(39, 40)
const OVER = Ref{Any}(X.NIL)                                 # what the pointer is over
define_function(:insideEvent, (ev, gr) -> OVER[] == gr)
const ITEM = Ref{Any}(nothing)
define_function(:getDictItemListBrowser, (lb, ev) -> ITEM[])
define_function(:getCopyChain, c -> chain(X.Chain(c).head.value; class=Chain_))
replace_function(:forwardListBrowser)

const bar = bare(X.ScrollBar, Graphical_)
const list = bare(
    X.ListBrowser, List_;
    scroll_bar=bar, selection=X.NIL, multiple_selection=X.OFF, open_message=X.NIL
)
const item = bare(X.DictItem, Other_)
select(; slots...) =
    gesture(X.BrowserSelectGesture; saved_selection=X.NIL, scrolling=X.OFF, slots...)
on_list(id; buttons=X.BUTTON_ms_left) = event(id; buttons=buttons, on=list)

@testset "initialise and verify" begin
    g = select(; button=X.NAME_right, scrolling=X.ON)
    plain = g.modifier
    NEW[] = (class, args...) -> bare(X.Modifier, Other_)
    calls()
    @test X.initialiseBrowserSelectGesture(g) && g.button == X.NAME_left &&
        g.scrolling == X.OFF
    @test first(calls()) ==
        (:newObject, X.GD.ClassModifier, X.DEFAULT, X.DEFAULT, X.NAME_up)
    @test g.modifier != plain
    @test X.verifyBrowserSelectGesture(g, on_list(X.NAME_msLeftDown))
    @test !X.verifyBrowserSelectGesture(g, event(X.NAME_msLeftDown))
    around = bare(X.Browser, Browser_; list_browser=list)
    @test X.get_list_browser(event(X.NAME_msLeftDown; on=around)) == list
end

@testset "events" begin
    g = select()
    down, move, up = on_list(X.NAME_msLeftDown),
    on_list(X.NAME_msLeftDrag),
    on_list(X.NAME_msLeftUp)
    calls()
    OVER[] = bar
    @test X.eventBrowserSelectGesture(g, down) && g.scrolling == X.ON
    OVER[] = X.NIL                                             # the bar keeps them until the release
    @test X.eventBrowserSelectGesture(g, move) && g.scrolling == X.ON
    @test X.eventBrowserSelectGesture(g, up) && g.scrolling == X.OFF
    @test said() == [(bar, X.NAME_event, e) for e in (down, move, up)]
    @test !X.eventBrowserSelectGesture(g, move) && isempty(calls())

    @test X.eventBrowserSelectGesture(g, down) && g.status == X.NAME_active &&
        length(said()) == 3
    for id in (X.NAME_locMove, X.NAME_wheel)
        e = on_list(id)
        @test X.eventBrowserSelectGesture(g, e) && said() == [(g, X.NAME_drag, e)]
    end
    @test !X.eventBrowserSelectGesture(g, on_list(X.NAME_areaEnter)) && isempty(said())
end

@testset "what is selected" begin
    g = select()
    change(buttons=0) = (
        calls();
        X.selectBrowserSelectGesture(g, on_list(X.NAME_msLeftDown; buttons=buttons))
    )
    @test !change() && isempty(calls())                        # no item there
    ITEM[] = item
    @test change(X.BUTTON_shift) &&
        said() == [(list, X.NAME_changeSelection, X.NAME_set, item)]
    list.multiple_selection = X.ON
    toggle = Sys.isapple() ? X.BUTTON_gui : X.BUTTON_control
    for (b, how) in (
        (0, :NAME_set),
        (X.BUTTON_shift, :NAME_extend),
        (toggle, :NAME_toggle),
        (X.BUTTON_meta, :NAME_set)
    )
        @test change(b) &&
            said() == [(list, X.NAME_changeSelection, getfield(X, how), item)]
    end
    @test change(toggle | X.BUTTON_shift) && only(said())[3] == X.NAME_extend
    @test X.dragBrowserSelectGesture(g, on_list(X.NAME_locMove; buttons=0)) &&
        only(said())[3] == X.NAME_set
end

@testset "press and release" begin
    g = select()
    down, up = on_list(X.NAME_msLeftDown; buttons=0), on_list(X.NAME_msLeftUp; buttons=0)
    list.selection = item
    calls()
    @test X.initiateBrowserSelectGesture(g, down) && g.saved_selection == item &&
        length(said()) == 1
    list.selection = chain(item; class=Chain_)
    ITEM[] = nothing
    @test X.initiateBrowserSelectGesture(g, down) &&
        said() == [(list, X.NAME_changeSelection, X.NAME_clear)]
    @test g.saved_selection != list.selection &&
        X.Chain(g.saved_selection).head.value == item   # a copy
    @test !X.initiateBrowserSelectGesture(g, event(X.NAME_msLeftDown)) && isempty(said())

    old = g.saved_selection
    OVER[] = X.NIL
    @test X.terminateBrowserSelectGesture(g, up)               # released outside: as it was
    @test calls() == [(:sendPCE, list, X.NAME_changeSelection, X.NAME_cancel, old)]
    @test X.isNil(g.saved_selection)
    OVER[] = list
    CLICK[] = X.NAME_double
    @test X.terminateBrowserSelectGesture(g, up) &&
        calls() == [(:forwardListBrowser, list, X.NAME_select)]
    list.open_message = bare(X.Code, Other_)
    @test X.terminateBrowserSelectGesture(g, up) &&
        calls() == [(:forwardListBrowser, list, X.NAME_open)]
    CLICK[] = X.NAME_single
    @test X.terminateBrowserSelectGesture(g, up) &&
        calls() == [(:forwardListBrowser, list, X.NAME_select)]
end
