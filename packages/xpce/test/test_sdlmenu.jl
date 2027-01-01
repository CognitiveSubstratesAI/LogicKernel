# ORIGINAL: test of packages/xpce/src/sdl/sdlmenu.jl. The expected values are worked out from sdlmenu.c.
include("booted_sdl.jl")
fakeable(
    :SDL_IsMainThread, :SDL_ShowMessageBox, :hasInputFocusDialogItem, :r_dash, :r_fill,
    :r_polygon, :r_pop_group_with_alpha,
    :r_push_group, :r_smooth_box, :wayland_driver
)
Base.include(X, joinpath(@__DIR__, "..", "src", "sdl", "sdlmenu.jl"))      # booted_items.jl replaces two of its functions
foreach(fakenote, (:r_dash, :r_fill, :r_pop_group_with_alpha, :r_push_group, :r_smooth_box))
fake(
    :r_polygon,
    (pts, n, close) ->
        (push!(DRAWN, (:r_polygon, [(p.x, p.y) for p in pts], n, close)); nothing)
)
polygons(d) = [x[2] for x in d if x[1] == :r_polygon]

@testset "entry_chevron (sdlmenu.c:76-90)" begin
    X.entry_chevron(0, 0, 20, 10, 8, true)
    X.entry_chevron(0, 0, 20, 10, 8, false)
    @test polygons(drawn()) == [[(6, 3), (10, 7), (14, 3)], [(6, 7), (10, 3), (14, 7)]]
end

@testset "ws_entry_field (sdlmenu.c:123-165)" begin
    gr = record(X.Graphical, :ClassGraphical)
    gr.active = X.ON
    fake(:hasInputFocusDialogItem, gr -> true)
    @test X.ws_entry_field(gr, 1, 2, 100, 20, 14, X.TEXTFIELD_EDITABLE | X.TEXTFIELD_COMBO)
    seen = drawn()
    box = only(d for d in seen if d[1] == :r_smooth_box)
    @test box[2:6] == (1, 2, 100, 20, X.FIELD_RADIUS) && box[7] == X.S_sdlmenu.c_field
    @test X.strName(X.Colour(X.S_sdlmenu.c_accent).name) == "ui_accent" &&
        X.S_sdlmenu.c_separator === nothing
    @test (:r_thickness, 2) in seen && !any(d -> d[1] == :r_push_group, seen)
    @test only(polygons(seen))[2][2] > only(polygons(seen))[1][2]              # points down
    gr.active = X.OFF
    @test X.ws_entry_field(
        gr, 1, 2, 100, 20, 14, X.TEXTFIELD_STEPPER | X.TEXTFIELD_DECREMENT
    )
    seen = drawn()
    @test only(d for d in seen if d[1] == :r_smooth_box)[7] == X.NIL
    @test (:r_pop_group_with_alpha, X.INACTIVE_ALPHA) in seen && (:r_thickness, 2) ∉ seen
    @test only(d for d in seen if d[1] == :r_fill)[2:5] == (87, 12, 12, 8) &&
        length(polygons(seen)) == 2
end

@testset "ws_message_box (sdlmenu.c:265-331)" begin
    boxes = Any[]
    answer = Ref((true, X.MBX_OK))
    fake(:SDL_IsMainThread, () -> false)
    fake(
        :SDL_ShowMessageBox,
        function (data, buttonid)
            d = data[]
            labels = [unsafe_string(unsafe_load(d.buttons, i).text) for i in 1:d.numbuttons]
            push!(
                boxes, (unsafe_string(d.title), unsafe_string(d.message), d.flags, labels)
            )
            answer[][1] && (buttonid[] = answer[][2])
            return answer[][1]
        end
    )
    left = X.SDL_MESSAGEBOX_BUTTONS_LEFT_TO_RIGHT
    text = X.UTF8ToCharArray("Héllo", false)
    # i18n.c:365: beyond ISO Latin-1 the text is wide, one element for each character
    wide = X.CharArray(X.UTF8ToCharArray("a€😀é", false)).data
    @test !X.isstrA(wide) && wide.s_size == 4 &&
        [X.str_fetch(wide, i) for i in 0:3] == [0x61, 0x20AC, 0x1F600, 0xE9]
    @test X.ws_message_box(X.NIL, X.DEFAULT, text, X.MBX_INFORM) == X.MBX_OK
    @test pop!(boxes) ==
        ("SWI-Prolog", "Héllo", left | X.SDL_MESSAGEBOX_INFORMATION, ["OK"])
    answer[] = (true, X.MBX_CANCEL)
    @test X.ws_message_box(X.NIL, X.CtoString("T"), text, X.MBX_CONFIRM) == X.MBX_CANCEL
    @test pop!(boxes) == ("T", "Héllo", left | X.SDL_MESSAGEBOX_WARNING, ["OK", "Cancel"])
    answer[] = (false, 0)
    @test X.ws_message_box(X.NIL, X.DEFAULT, text, X.MBX_ERROR) == X.MBX_NOTHANDLED
    # sdlmenu.c:245, 246: SDL_strdup() ends at the first zero character
    empty!(boxes)
    X.ws_message_box(X.NIL, X.CtoString("T\0U"), X.CtoString("ab\0cd"), X.MBX_INFORM)
    @test only(boxes)[1:2] == ("T", "ab")
end
