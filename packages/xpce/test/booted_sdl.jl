# ORIGINAL: what the tests of display.c, sdldisplay.c, sdlwindow.c, sdlframe.c and sdltimer.c share: booted_items.jl, records
# for windows, frames and displays, and in place of the SDL functions they reach ones that note their arguments. The SDL
# library itself is not needed; Cairo is.
include("booted_items.jl")
standin(:ASSERT_SDL_MAIN, () -> nothing)

"What the functions of `fakeable` do now."
const FAKES = Dict{Symbol, Any}()
"""
A test set is one statement: what it defines with `standin` is not seen by its own later lines. A function named here, before the
test sets, looks up what it does at every call, so `fake` works at once. Until then it is the function of the port.
"""
function fakeable(fs::Symbol...)
    world = Base.get_world_counter()
    for f in fs
        old = isdefined(X, f) ? getfield(X, f) : nothing
        FAKES[f] = (args...) -> Base.invoke_in_world(world, old, args...)
        standin(f, (args...) -> Base.invokelatest(FAKES[f], args...))
    end
    return nothing
end
fake(f::Symbol, body) =
    (haskey(FAKES, f) || error(f, " is not fakeable"); FAKES[f]=body; nothing)
fakenote(f::Symbol, answer=nothing) =
    fake(f, (args...) -> (push!(DRAWN, (f, map(plain, args)...)); answer))
fakeable(:TheDisplayManager)

"A record like the one of `record`, with an address of its own, so that a C pointer to it leads back."
function placed(T, class::Symbol)
    o = X.alloc(X.structsize(T))
    o.flags = X.OBJ_MAGIC | X.F_PROTECTED
    o.class = X.instance(getproperty(X.GD, class))
    return T(o)
end
area(x, y, w, h) = X.Area(new(:ClassArea, int(x), int(y), int(w), int(h)))
function a_display(x, y, w, h; id=nothing, number=X.DEFAULT, primary=X.DEFAULT)
    d = placed(X.DisplayObj, :ClassDisplay)
    d.name = name("display")
    d.number, d.primary, d.removed = number, primary, X.OFF
    d.area = area(x, y, w, h)
    d.work_area = area(x, y, w, h)
    d.frames = new(:ClassChain)
    d.busy_locks = int(0)
    if id !== nothing
        d.ws_ref = X.ws_display()
        d.ws_ref.id = id
    end
    return d
end
"A frame on the display `d`; `win` is the number that stands for its SDL window."
function a_frame(d, x, y, w, h; win=nothing, id=0)
    fr = placed(X.FrameObj, :ClassFrame)
    fr.area = area(x, y, w, h)
    fr.display = d
    fr.members = new(:ClassChain)
    fr.label = name("Label")
    fr.kind, fr.status = X.NAME_toplevel, X.NAME_window
    fr.transient_for = X.NIL
    fr.can_resize, fr.placed = X.ON, X.OFF
    X.appendChain(d.frames, fr)
    if win !== nothing
        f = X.sdl_frame(fr, true)
        f.ws_window = Ptr{X.SDL_Window}(win)
        f.ws_id = id
    end
    return fr
end
function a_window(x, y, w, h; T=X.PceWindow, class=:ClassWindow, frame=X.NIL)
    sw = placed(T, class)
    sw.area = area(x, y, w, h)
    sw.frame, sw.parent, sw.device, sw.subwindows = frame, X.NIL, X.NIL, X.NIL
    sw.opacity = int(1)
    return sw
end
"A window of this many device pixels with a backing nobody looks into."
function backed(w, h)
    sw = a_window(0, 0, w, h)
    wsw = X.ws_window()
    wsw.backing = Ptr{X.cairo_surface_t}(16)
    wsw.w, wsw.h = w, h
    sw.ws_ref = wsw
    return sw, wsw
end
"A display manager with these displays, which TheDisplayManager() answers from now on."
function managing(displays...)
    dm = placed(X.DisplayManager, :ClassDisplayManager)
    dm.members = new(:ClassChain)
    foreach(d -> X.appendChain(dm.members, d), displays)
    fake(:TheDisplayManager, () -> dm)
    return dm
end
function elements(ch)
    all_ = Any[]
    c = X.Chain(ch).head
    while X.notNil(c)
        push!(all_, c.value)
        c = c.next
    end
    return all_
end
rect(r) = (Int(r.x), Int(r.y), Int(r.w), Int(r.h))
frect(r) = (r.x, r.y, r.w, r.h)
user_event(type, ptr=C_NULL) = X.event_of(X.SDL_UserEvent(type, 0, 0, 0, 0, ptr, C_NULL))
