# ORIGINAL: test of packages/xpce/src/men/menubar.jl. The expected values are read from menubar.c (no xpce runs here).
include("booted_menus.jl")

function bar(names...)
    mb = held(X.MenuBar(new(:ClassMenuBar, name("bar"))))
    foreach(n -> X.appendMenuBar(mb, popup(n, "one", "two"), X.DEFAULT, X.DEFAULT), names)
    return mb
end
buttons(mb) = map(X.Button, values_of(mb.buttons))
popups(mb) = map(X.PopupObj, values_of(mb.members))
order(mb) = [str(p.name) for p in popups(mb)]

@testset "append" begin                                    # menubar.c:627 appendMenuBar
    mb = bar("file", "edit")
    @test order(mb) == ["file", "edit"]
    @test [str(b.label) for b in buttons(mb)] == ["File", "Edit"]
    @test buttons(mb)[1].popup == popups(mb)[1] && popups(mb)[1].context == mb
    @test X.appendMenuBar(mb, popups(mb)[1], X.DEFAULT, X.DEFAULT) && length(order(mb)) == 2
    @test X.appendMenuBar(mb, popup("help"), X.NAME_right, X.DEFAULT) &&
        buttons(mb)[3].alignment == X.NAME_right
    @test X.appendMenuBar(mb, popup("view"), X.DEFAULT, X.DEFAULT) # left of help
    @test X.appendMenuBar(mb, popup("find"), X.DEFAULT, name("edit"))
    @test order(mb) == ["file", "find", "edit", "view", "help"]
    @test [b.popup for b in buttons(mb)] == popups(mb)     # both chains in one order
end

@testset "size" begin                                      # menubar.c:167 computeButtonMenuBar, 550 geometryMenuBar
    mb = bar("file", "edit")
    X.appendMenuBar(mb, popup("help"), X.NAME_right, X.DEFAULT)
    # 4 * 8 and 2 * 8 around it, 16 + 4 high, 10 between the buttons
    @test X.computeMenuBar(mb) && numbers(mb.area)[3:4] == (3 * 48 + 2 * 10, 20)
    @test [X.valInt(b.area.x) for b in buttons(mb)] == [0, 58, 116]
    @test X.geometryMenuBar(mb, X.ZERO, X.ZERO, int(200), X.DEFAULT)
    @test [X.valInt(b.area.x) for b in buttons(mb)] == [0, 58, 152] &&
        numbers(mb.area) == (0, 0, 200, 20)
    @test X.getHorStretchMenuBar(mb) == X.ZERO && X.getNativeMenuBar(mb) == X.OFF
    at(x, y) = X.getPopupFromEventMenuBar(mb, event(X.NAME_msLeftDown; x=x, y=y))
    @test at(60, 5) == popups(mb)[2] && at(152, 0) == popups(mb)[3]
    @test at(52, 5) === nothing && at(5, 20) === nothing && at(5, -1) === nothing
end

@testset "members" begin                                   # menubar.c:683 getMemberMenuBar, 701 deleteMenuBar
    mb = bar("file", "edit", "view")
    edit = popups(mb)[2]
    @test X.getMemberMenuBar(mb, name("edit")) == edit
    @test X.getMemberMenuBar(mb, edit) == edit
    @test X.getMemberMenuBar(mb, name("none")) === nothing &&
        X.getMemberMenuBar(mb, popup("edit")) === nothing
    @test X.currentMenuBar(mb, edit) && mb.current == edit
    @test X.deleteMenuBar(mb, edit) && X.isNil(mb.current) && X.isNil(edit.context)
    @test order(mb) == ["file", "view"] && length(buttons(mb)) == 2
    @test X.clearMenuBar(mb) && isempty(order(mb)) && isempty(buttons(mb))
    mb = bar("file", "edit")                               # it lets go of its popups (xpce 8abab2a5c)
    file, edit = map(held, popups(mb))
    X.currentMenuBar(mb, edit)
    file.context = mb
    @test edit.context == mb
    @test X.clearMenuBar(mb) && X.isNil(mb.current) && X.isNil(edit.context) &&
        X.isNil(file.context)
end

@testset "active" begin                                    # menubar.c:728 activeMemberMenuBar, 785 allOffMenuBar
    mb = bar("file", "edit")
    X.computeMenuBar(mb)
    file, edit = popups(mb)
    @test X.activeMemberMenuBar(mb, file, X.OFF) && file.active == X.OFF
    @test edit.active == X.ON
    @test X.allActiveMenuBar(mb, X.OFF) && edit.active == X.OFF
    @test X.allOffMenuBar(mb, file) && member(file, 1).active == X.OFF &&
        member(edit, 1).active == X.ON
    @test X.allOnMenuBar(mb, file) && member(file, 2).active == X.ON
    X.@assign mb active X.OFF
    @test !X.keyMenuBar(mb, name("<f10>")) && !X.eventMenuBar(mb, event(X.NAME_msLeftDown))
end

@testset "the current popup" begin                         # menubar.c:791 currentMenuBar
    mb = bar("file", "edit")
    file, edit = popups(mb)
    X.@assign mb button X.NAME_middle
    @test X.currentMenuBar(mb, file) && file.button == X.NAME_middle
    @test X.currentMenuBar(mb, edit) && X.isNil(file.context) && edit.context == mb
    X.attributeObject(mb, X.NAME_Stayup, X.ON)
    @test X.resetMenuBar(mb) && X.isNil(mb.current) &&
        X.getAttributeObject(mb, X.NAME_Stayup) === nothing
end

@testset "the menu bar of a popup" begin                   # menu.c:2672 getMenuBarMenu, 2704 assignAcceletatorsMenu
    mb = bar("file")
    file = popups(mb)[1]
    sub, lone = popup("sub", "deep"), popup("lone", "one")
    X.popupMenuItem(member(file, 1), sub)
    @test X.getMenuBarMenu(file) == mb && X.getMenuBarMenu(sub) == mb
    @test X.getMenuBarMenu(lone) === nothing
end

@testset "draw a button" begin                             # menubar.c:56 RedrawAreaButtonMenuBar
    mb = bar("file")
    X.computeMenuBar(mb)
    b = buttons(mb)[1]
    X.@assign b look name("win")
    text = (:str_label, "File", 0, FONT, 0, 0, 48, 20, X.NAME_center, X.NAME_center, 0)
    drawn()
    @test X.RedrawAreaButtonMenuBar(b, mb.area, false) && drawn() == [text]
    X.@assign b status X.NAME_preview
    X.RedrawAreaButtonMenuBar(b, mb.area, false)
    @test drawn() == [
        (:r_fill, 0, 0, 48, 20, c("selected_bg")), (:r_colour, c("selected_fg")), text,
        (:r_colour, OLD)
    ]
end
