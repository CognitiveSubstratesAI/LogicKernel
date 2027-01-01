# ORIGINAL: test of packages/xpce/src/win/frame.jl. The expected values are worked out from frame.c (no xpce runs here).
include("booted_frames.jl")

"Gives the frame this area; the tests look at x and y after it."
sized(fr, w, h) = (X.setArea(fr.area, int(0), int(0), int(w), int(h)); fr)

@testset "make" begin                                      # frame.c initialiseFrame
    fr = a_frame()
    @test str(fr.label) == "Label" && str(fr.name) == "frame" && fr.kind == X.NAME_toplevel
    @test fr.status == X.NAME_unmapped && !X.createdFrame(fr) && fr.display == DISPLAY
    @test fr.can_delete == X.ON == fr.can_resize && fr.input_focus == X.OFF == fr.keep_alive
    @test isempty(values_of(fr.members)) && X.getTileFrame(fr) === nothing
    msg = X.getValueSheet(fr.wm_protocols, X.NAME_WM_DELETE_WINDOW)
    @test X.instanceOfObject(msg, X.GD.ClassMessage)
    @test X.deleteWmProtocolFrame(fr, X.NAME_WM_DELETE_WINDOW)
    @test X.getValueSheet(fr.wm_protocols, X.NAME_WM_DELETE_WINDOW) === nothing
end

@testset "area" begin                                      # frame.c setFrame to areaFrame
    fr = a_frame()
    @test X.setFrame(fr, X.DEFAULT, X.DEFAULT, int(0), int(40), X.DEFAULT)
    @test numbers(fr.area) == (0, 0, 1, 40) && fr.placed == X.OFF          # 0 is not liked
    @test X.positionFrame(fr, point(10, 20)) && fr.placed == X.ON
    @test X.sizeFrame(fr, size_(100, 40)) && numbers(fr.area) == (10, 20, 100, 40)
    @test X.centerFrame(fr, point(200, 100), X.DEFAULT) &&
        numbers(fr.area) == (150, 80, 100, 40)
    x, y = Ref(750), Ref(590)
    X.ensure_on_display(fr, DISPLAY, x, y)
    @test (x[], y[]) == (700, 560)
    x[], y[] = -5, -6
    X.ensure_on_display(fr, DISPLAY, x, y)
    @test (x[], y[]) == (0, 0)
end

@testset "geometry" begin                                  # frame.c getGeometryFrame
    fr = sized(a_frame(), 100, 40)
    place = Ref((10, 20))
    standin(
        :ws_frame_bb,
        (_, x, y, w, h) -> (x[]=place[][1]; y[]=place[][2]; w[]=100; h[]=60; true)
    )
    @test str(X.getGeometryFrame(fr)) == "100x40+10+20"
    place[] = (650, 20)                                    # over 2/3th
    @test str(X.getGeometryFrame(fr)) == "100x40-50+20"
    fr.can_resize = X.OFF
    fr.display = a_display(800, 600; number=2)
    place[] = (10, 500)
    @test str(X.getGeometryFrame(fr)) == "+10-40@2"
    standin(:ws_frame_bb, (_, x, y, w, h) -> false)
    @test X.getGeometryFrame(fr) === nothing
end

@testset "members" begin                                   # frame.c appendFrame, AppendFrame, DeleteFrame, resizeFrame
    fr, w = sized(a_frame(), 100, 40), plain_window()
    @test X.appendFrame(fr, w) && values_of(fr.members) == [w] && w.frame == fr
    @test X.managerTile(w.tile) == X.instance(fr) && X.getTileFrame(fr) == w.tile
    @test X.getMemberFrame(fr, w.name) == w &&
        X.getMemberFrame(fr, name("none")) === nothing
    @test values_of(X.getMembersFrame(fr)) == [w]
    @test X.resizeFrame(fr) && numbers(w.area) == (4, 4, 92, 32)           # inside tile <-border_root
    x, y, iw, ih = Ref(0), Ref(0), Ref(0), Ref(0)
    @test X.innerAreaFrame(fr, x, y, iw, ih) && (x[], y[], iw[], ih[]) == (4, 4, 92, 32)
    # obtainClassVariablesObject() made colours of the names of booted_windows.jl
    @test X.gapColourFrame(fr).name == name("c_gap") &&
        X.borderColourFrame(fr).name == name("c_border")
    @test !X.DeleteFrame(fr, plain_window())
    @test X.deleteFrame(fr, w) && isempty(values_of(fr.members)) && X.isNil(w.frame)
    @test X.managerTile(w.tile) === nothing
    @test !X.innerAreaFrame(fr, x, y, iw, ih)
end

@testset "status" begin                                    # frame.c createFrame, fitFrame, statusFrame, unlinkFrame
    fr = a_frame()
    drawn()
    @test X.statusFrame(fr, X.NAME_open) && fr.status == X.NAME_window &&
        X.getShowFrame(fr) == X.ON
    @test drawn() == [(:ws_status_frame, fr, X.NAME_window)]
    @test numbers(fr.area) == (0, 0, 100, 100) && fr.fitting == X.OFF      # without a tile
    @test values_of(DISPLAY.frames) == [fr]
    @test X.statusFrame(fr, X.NAME_window) && isempty(drawn())
    @test X.closedFrame(fr, X.OFF) && X.getClosedFrame(fr) == X.ON &&
        X.getShowFrame(fr) == X.OFF
    @test X.showFrame(fr, X.OFF) && fr.status == X.NAME_hidden
    @test !X.kindFrame(fr, X.NAME_popup) && X.kindFrame(fr, X.NAME_toplevel)
    drawn()
    @test X.freeObject(fr) && isempty(values_of(DISPLAY.frames))
    @test drawn() == [(:ws_uncreate_frame, fr)]
end

@testset "transients" begin                                # frame.c transientForFrame, blockedByModalFrame
    fr, sub_ = a_frame(), a_frame("sub")
    @test X.transientForFrame(sub_, fr) && values_of(fr.transients) == [sub_]
    @test sub_.kind == X.NAME_transient && sub_.can_resize == X.OFF
    sub_.modal = X.NAME_transient
    @test X.blockedByModalFrame(fr) === nothing &&
        X.blockedByModalFrame(nothing) === nothing
    sub_.status = X.NAME_window
    @test X.blockedByModalFrame(fr) == sub_ && X.blockedByModalFrame(sub_) === nothing
    sub_.status = X.NAME_unmapped
    @test X.transientForFrame(sub_, X.NIL) && isempty(values_of(fr.transients))
    @test X.showLabelFrame(sub_, X.ON) && sub_.kind == X.NAME_toplevel
end

@testset "the next one to get the keyboard" begin          # frame.c getNextFocusFrame
    a, b, c = a_frame("a"), a_frame("b"), a_frame("c")
    app = an_application("focus")
    foreach(f -> X.appendApplication(app, f), (a, b, c))
    @test X.getNextFocusFrame(a) === nothing
    b.status = c.status = X.NAME_window
    b.kind = X.NAME_popup
    @test X.getNextFocusFrame(a) == c && X.getNextFocusFrame(c) === nothing
    b.status = c.status = X.NAME_unmapped
end

@testset "keyboard focus" begin                            # frame.c keyboardFocusFrame to releaseFocusFrame
    fr, w1, w2 = a_frame(), plain_window(), plain_window()
    @test X.getKeyboardFocusFrame(fr) === nothing
    X.appendFrame(fr, w1)
    @test X.getKeyboardFocusFrame(fr) == w1                # the only one
    X.appendFrame(fr, w2)
    @test X.getKeyboardFocusFrame(fr) === nothing
    @test X.keyboardFocusFrame(fr, w2) && X.getKeyboardFocusFrame(fr) == w2
    @test X.releaseFocusFrame(fr, w2) && X.getKeyboardFocusFrame(fr) === nothing
    w1.keyboard_focus = box(0, 0, 5, 5)
    @test X.getKeyboardFocusFrame(fr) == w1
end

@testset "drag a gap" begin                                # frame.c tileResizeEvent
    a, b = held(X.TileObj(new(:ClassTile, box(0, 0, 100, 50)))),
    held(X.TileObj(new(:ClassTile, box(0, 0, 60, 80))))
    X.leftTile(a, b, X.ON)
    top = X.getRootTile(a)
    X.enforceTile(top, X.ON)
    fr, w = a_frame(), plain_window()
    w.tile = a
    X.appendChain(fr.members, w)
    function at(id, x)
        e = event(id; x=x, y=20)
        e.window = e.frame = fr
        return e
    end
    drawn()
    @test !X.tileResizeEvent(at(X.NAME_locMove, 50)) && isempty(drawn())
    @test X.tileResizeEvent(at(X.NAME_locMove, 101)) && X.isNil(X.S_frame.resizingTile)
    @test drawn() == [(:ws_frame_cursor, fr, name("c_hor"))]
    @test !X.tileResizeEvent(at(X.NAME_msLeftDrag, 74))
    @test X.tileResizeEvent(at(X.NAME_msLeftDown, 101)) && X.S_frame.resizingTile == a
    @test X.tileResizeEvent(at(X.NAME_msLeftDrag, 74)) && numbers(a.area) == (4, 4, 70, 72)
    @test a.horStretch == int(0)
    @test X.tileResizeEvent(at(X.NAME_msLeftUp, 74)) && a.horStretch == int(92)     # ->rebalance
    @test X.isNil(X.S_frame.resizingTile)
end

const BROKEN = "broken"
@testset "file dialogue" begin                             # frame.c getFileFilters, open_file_callback
    fr = a_frame()
    ctx = X.open_file_context(fr, false)
    ext = new(:ClassChain, name("pl"), name("prolog"))
    filters = held(
        new(:ClassChain,
            new(:ClassTuple, name("Prolog"), ext), new(:ClassTuple, name("All"), name("*"))
        )
    )
    @test X.getFileFilters(filters, ctx) && ctx.nfilters == 2
    @test [(f.name, f.pattern) for f in ctx.filters[1:2]] ==
        [("Prolog", "pl;prolog"), ("All", "*")]
    @test X.getFileFilters(X.DEFAULT, ctx) && ctx.nfilters == 0
    @test !X.getFileFilters(held(new(:ClassChain, name("no tuple"))), ctx)
    answer_(files) = (X.open_file_callback(ctx, files, 0); fr.return_value)
    drawn()
    @test answer_([""]) == X.OFF == answer_(String[]) && length(noted("sdl_alert")) == 2
    @test str(answer_(["/tmp/a", "/tmp/b"])) == "/tmp/a"
    ctx.allow_many = true
    @test str.(values_of(answer_(["/tmp/a", "/tmp/b"]))) == ["/tmp/a", "/tmp/b"]
    standin(:SDL_GetError, () -> Base.unsafe_convert(Cstring, BROKEN))
    @test str(answer_(nothing)) == "broken" &&
        X.instanceOfObject(fr.return_value, X.GD.ClassString)
end

# The dialog of the desktop: it notes what it is given and answers through the C pointer, as SDL does, before anybody waits.
const DIALOG = Any[]
const ANSWERED = Ref{Any}(nothing)
const CHOSEN = Ref{Any}(String[])                          # what the user chose; `nothing`: an error
text_at(p) = p == C_NULL ? nothing : unsafe_string(p)
function dialog(kind, callback, udata, window, filters, n, def, many)
    shown = [text_at(unsafe_load(Ptr{Cstring}(filters), i)) for i in 1:(2n)]
    push!(DIALOG, (kind, window, shown, def isa String ? def : nothing, many))
    files = CHOSEN[]
    list = if files === nothing
        Cstring[]
    else
        [[Base.unsafe_convert(Cstring, s) for s in files]; Cstring(C_NULL)]
    end
    GC.@preserve files list ccall(
        callback, Cvoid, (Ptr{Cvoid}, Ptr{Cstring}, Cint), udata,
        files === nothing ? C_NULL : pointer(list), 0
    )
    ANSWERED[] = X.record_of(udata).frame.return_value
    X.addRefObj(ANSWERED[])
    return nothing
end
standin(
    :SDL_ShowOpenFileDialog,
    (cb, u, w, f, n, def, many) -> dialog(:open, cb, u, w, f, n, def, many)
)
standin(
    :SDL_ShowSaveFileDialog,
    (cb, u, w, f, n, def) -> dialog(:save, cb, u, w, f, n, def, false)
)
standin(
    :SDL_ShowOpenFolderDialog,
    (cb, u, w, def, many) -> dialog(:folder, cb, u, w, C_NULL, 0, def, many)
)
# C's getWaitConfirmFrame() empties <-return_value and waits: here the answer is there by then
standin(:SDL_IsMainThread, () -> true)
standin(:SdlWaitConfirmFrame, fr -> (X.@assign fr return_value ANSWERED[]; true))
standin(:sdl_frame, (fr, create) -> fr.ws_ref)

@testset "the three dialogues" begin                       # frame.c 2050-2168
    fr = a_frame()
    files = held(new(:ClassChain, new(:ClassTuple, name("Prolog"), name("pl"))))
    empty!(DIALOG)
    fr.ws_ref = nothing
    @test X.getOpenFileFrame(fr, X.DEFAULT, X.DEFAULT, X.OFF) === nothing && isempty(DIALOG)      # no window: no dialogue
    f = X.ws_frame()
    fr.ws_ref = f
    @test X.getSaveFileFrame(fr, X.DEFAULT, X.DEFAULT) === nothing && isempty(DIALOG)             # one that is not made yet
    window = Ptr{X.SDL_Window}(48)
    f.ws_window = window
    CHOSEN[] = ["/tmp/é", "/tmp/b"]
    wide(o) = String([
        Char(X.str_fetch(X.CharArray(o).data, i)) for
        i in 0:(X.CharArray(o).data.s_size - 1)
    ])
    @test wide(X.getOpenFileFrame(fr, files, name("/home"), X.OFF)) == "/tmp/é"
    @test pop!(DIALOG) == (:open, window, ["Prolog", "pl"], "/home", false)
    @test wide.(values_of(X.getOpenFileFrame(fr, X.DEFAULT, X.DEFAULT, X.ON))) ==
        ["/tmp/é", "/tmp/b"]
    @test pop!(DIALOG) == (:open, window, [], nothing, true)
    @test wide(X.getSaveFileFrame(fr, files, X.DEFAULT)) == "/tmp/é"
    @test pop!(DIALOG) == (:save, window, ["Prolog", "pl"], nothing, false)
    @test wide(X.getOpenDirectoryFrame(fr, name("/"))) == "/tmp/é"
    @test pop!(DIALOG) == (:folder, window, [], "/", false)
    CHOSEN[] = String[]                                                                           # cancelled
    @test X.getOpenFileFrame(fr, files, X.DEFAULT, X.OFF) === nothing &&
        X.getOpenDirectoryFrame(fr, X.DEFAULT) === nothing
    CHOSEN[] = nothing
    X.catchErrorPce(X.GD.PCE, X.NAME_SDLFileDialog)
    @test X.getSaveFileFrame(fr, files, X.DEFAULT) === nothing &&
        X.GD.PCE.last_error == X.NAME_SDLFileDialog
    X.catchPopPce(X.GD.PCE)
    @test isempty(X.S_handed.records)                                                             # no context is kept
    fr.ws_ref = nothing
end
