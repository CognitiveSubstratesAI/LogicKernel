# ORIGINAL: test of packages/xpce/src/sdl/sdltray.jl. The expected values are worked out from sdltray.c.
include("booted_sdl.jl")
fakeable(
    :SDL_ClickTrayEntry, :SDL_CreateTray, :SDL_CreateTrayMenu, :SDL_CreateTraySubmenu,
    :SDL_DestroySurface, :SDL_DestroyTray,
    :SDL_GetTrayEntryLabel, :SDL_InsertTrayEntryAt, :SDL_PushEvent,
    :SDL_SetTrayEntryCallback, :SDL_SetTrayIcon,
    :pceImage2SDL_Surface, :sendPCE
)
const PUSHED = X.SDL_Event[]
const ENTRIES = Any[]
fake(:SDL_PushEvent, ev -> (push!(PUSHED, ev[]); true))
fake(:SDL_CreateTray, (icon, tip) -> Ptr{X.SDL_Tray}(1))
fake(:SDL_CreateTrayMenu, tray -> Ptr{X.SDL_TrayMenu}(100))
fake(:SDL_CreateTraySubmenu, e -> Ptr{X.SDL_TrayMenu}(100 + Int(e)))
fake(
    :SDL_InsertTrayEntryAt,
    function (menu, pos, label, flags)
        push!(ENTRIES, (Int(menu), label == C_NULL ? nothing : label, Int(flags)))
        return Ptr{X.SDL_TrayEntry}(length(ENTRIES))
    end
)
const CALLBACKS = Dict{Int, Ptr{Cvoid}}()
fake(:SDL_SetTrayEntryCallback, (e, f, data) -> (CALLBACKS[Int(e)]=data; nothing))
fakenote(:SDL_DestroyTray)
fakenote(:SDL_SetTrayIcon)
fakenote(:SDL_DestroySurface)
fake(:pceImage2SDL_Surface, image -> Ptr{X.SDL_Surface}(C_NULL))

function an_item(label; popup=X.NIL, active=X.ON, selected=X.OFF, end_group=X.OFF)
    mi = placed(X.MenuItem, :ClassMenuItem)
    mi.label, mi.value, mi.popup, mi.active, mi.selected, mi.end_group = name(label),
    name("value"), popup, active, selected,
    end_group
    return mi
end
function a_popup(items...; multiple=X.OFF)
    p = placed(X.PopupObj, :ClassPopup)
    p.members, p.multiple_selection, p.selected_item = new(:ClassChain), multiple, X.NIL
    foreach(mi -> X.appendChain(p.members, mi), items)
    return p
end
function a_tray(popup)
    t = placed(X.TrayIcon, :ClassTrayIcon)
    t.tooltip, t.popup = X.NIL, popup
    return t
end

@testset "labels (sdltray.c:69-82)" begin
    label(a, b, len=X.LABEL_LEN) = X.label_text_sdltray(a, b, len)
    @test label(name("a"), name("b")) == "a" && label(X.NIL, name("b")) == "b" &&
        label(X.NIL, int(1)) == "..."
    @test label(name(""), name("b")) == "..." && label(name("abcdef"), X.NIL, 4) == "abc"
    @test label(name("ab\0cd"), X.NIL) == "ab" && label(name("\0cd"), name("b")) == "..."
end

@testset "the menu and a click (sdltray.c:107-345)" begin
    inner = an_item("inner")
    sub = a_popup(inner)
    more = an_item("more"; popup=sub, active=X.OFF, end_group=X.ON)
    quit = an_item("quit"; selected=X.ON, end_group=X.ON)
    top = a_popup(more, quit; multiple=X.ON)
    t = a_tray(top)
    @test X.ws_create_tray(t)
    @test ENTRIES == [
        (100, "more", X.SDL_TRAYENTRY_SUBMENU | X.SDL_TRAYENTRY_DISABLED),
        (101, "inner", X.SDL_TRAYENTRY_BUTTON),
        (100, nothing, 0),                                         # no separator after the last item
        (100, "quit", X.SDL_TRAYENTRY_CHECKBOX | X.SDL_TRAYENTRY_CHECKED)
    ]
    entry = t.ws_ref.entries[1]
    @test entry.item == inner && entry.popups == [sub, top]        # that of the item first, top last

    references(o) = X.instance(o).references
    before = references(t)
    data = CALLBACKS[2]
    X.entry_clicked(data, entry.entry)
    @test references(t) == before + X.ONE_CODE_REF
    sent = Any[]
    fake(
        :sendPCE,
        (o, m, args...) ->
            (push!(sent, (o, m, args, top.selected_item, sub.selected_item)); true)
    )
    @test X.sdl_tray_event(pop!(PUSHED))
    @test only(sent) == (top, X.NAME_execute, (t,), sub, inner)
    @test top.selected_item == X.NIL && sub.selected_item == X.NIL &&
        references(t) == before
    @test !X.sdl_tray_event(user_event(X.MY_EVENT_MENU))

    fake(
        :SDL_GetTrayEntryLabel,
        e -> Int(e) == 2 ? Base.unsafe_convert(Cstring, "inner") : Cstring(C_NULL)
    )
    clicked = Int[]
    fake(:SDL_ClickTrayEntry, e -> (push!(clicked, Int(e)); nothing))
    @test X.ws_tray_test_click(t, name("inner")) && clicked == [2] &&
        !X.ws_tray_test_click(t, name("other"))
    @test !X.ws_tray_image(t)                                      # no surface
    drawn()
    X.ws_destroy_tray(t)
    @test t.ws_ref === nothing && first.(drawn()) == [:SDL_DestroyTray]
    X.entry_clicked(data, Ptr{X.SDL_TrayEntry}(2))                 # the entry is given back
    @test isempty(PUSHED) && !X.ws_tray_menu(t) && !X.ws_tray_tooltip(t)
end
