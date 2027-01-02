# ORIGINAL: test of packages/xpce/src/sdl/sdlcursor.jl. SDL's functions are replaced by ones that note their call, so no window
# system is needed; the ids and texts are read from the tables of the C (sdlcursor.c:50-128).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

const SEEN = Any[]
seen() = (s=copy(SEEN); empty!(SEEN); s)
const DEFAULT_CURSOR = Ptr{X.SDL_Cursor}(UInt(0x1000))
"C's pointer of the cursor SDL would make for an id."
made(id) = Ptr{X.SDL_Cursor}(UInt(0x2000 + id))
@eval X begin
    SDL_IsMainThread() = true
    SDL_SetCursor(cursor) = (push!($SEEN, :set => cursor); true)
    SDL_ShowCursor() = (push!($SEEN, :show); true)
    SDL_HideCursor() = (push!($SEEN, :hide); true)
    SDL_GetDefaultCursor() = $DEFAULT_CURSOR
    SDL_CreateSystemCursor(id) = (push!($SEEN, :create => Int(id)); $made(id))
    SDL_DestroyCursor(cursor) = (push!($SEEN, :destroy => cursor); nothing)
end
foreach(Base.delete_method, methods(X.CurrentDisplay))
@eval X CurrentDisplay(args...) = nothing
# the pointer is in none of our windows
foreach(Base.delete_method, methods(X.ws_pointer_window))
@eval X ws_pointer_window() = nothing

name(s) = X.CtoName(s)
# makeClassCursor() calls ws_init_cursor_font() (cursor.c:211) when the class is realised; @cursor_names is made only once
X.realiseClass(X.GD.ClassCursor)

@testset "predefined cursors (sdlcursor.c:228-337)" begin
    index(s) = X.valInt(X.ws_cursor_font_index(name(s)))
    @test index("cross") == index("plus") == index("crosshair") ==
        X.SDL_SYSTEM_CURSOR_CROSSHAIR
    @test index("none") == -1
    @test index("sw_resize") == X.SDL_SYSTEM_CURSOR_SW_RESIZE
    @test index("no_such_cursor") == X.SDL_SYSTEM_CURSOR_DEFAULT
    @test X.ws_cursor_kind(name("watch")) == X.NAME_x11
    @test X.ws_cursor_kind(name("wait")) == X.NAME_standard
    # old Defaults files have it (11.0.4: 1c31d9584)
    @test X.ws_cursor_kind(name("win_wait")) == X.NAME_x11 &&
        index("win_wait") == index("wait")
    @test X.ws_cursor_kind(name("no_such_cursor")) === nothing
    @test X.ws_cursor_summary(name("wait")) == "Busy"
    @test X.ws_cursor_summary(name("watch")) == "Busy"    # of the standard cursor with its id
    @test X.ws_cursor_summary(name("bottom_side")) == "Resize at the bottom"
    @test X.ws_cursor_summary(name("no_such_cursor")) === nothing
    @test length(X.x11_cursors) == 24 && length(X.sdl_cursors) == 21
end

@testset "an animated cursor (sdlcursor.c:297-351)" begin
    foreach(Base.delete_method, methods(X.pceImage2SDL_Surface))
    @eval X begin
        pceImage2SDL_Surface(image) = Ptr{SDL_Surface}(UInt(0x300))
        SDL_DestroySurface(s) = (push!($SEEN, :free); nothing)
        SDL_CreateAnimatedCursor(frames, n, x, y) =
            (
                push!($SEEN, (:animated, Int(n), [Int(f.duration) for f in frames], x, y));
                $made(1)
            )
        SDL_CreateColorCursor(s, x, y) = (push!($SEEN, (:colour, x, y)); $made(2))
    end
    record(T) = (
        o=X.alloc(X.structsize(T));
        o.flags=X.OBJ_MAGIC;
        o.class=X.instance(X.GD.ClassObject);
        T(o)
    )
    a, c = record(X.Animation), record(X.CursorObj)
    a.frames = X.newObject(X.GD.ClassVector, X.ON, X.OFF, X.ON)        # what the frames are does not matter here
    a.delays = X.newObject(X.GD.ClassVector, X.toInt(10), X.toInt(20), X.DEFAULT)
    c.hot_spot = X.newObject(X.GD.ClassPoint, X.toInt(3), X.toInt(4))
    seen()
    X.S_versions.sdl = 3004000
    @test Base.invokelatest(X.animated_cursor, c, a) == made(1)
    @test seen() == [(:animated, 3, [100, 20, 100], 3, 4), :free, :free, :free]
    # they are destroyed before SDL_Quit() (xpce 42d2e6910)
    c2 = record(X.CursorObj)
    for (cursor, n) in ((c, 1), (c2, 2))
        cursor.ws_ref = X.WsPointer{X.SDL_Cursor}(made(n))
        X.register_animated_cursor(cursor)
    end
    X.ws_destroy_cursor(c, nothing)
    @test seen() == [:destroy => made(1)] && X.S_sdlcursor.animated_cursors == [c2]
    X.ws_destroy_animated_cursors()
    @test seen() == [:destroy => made(2)] && c2.ws_ref === nothing &&
        isempty(X.S_sdlcursor.animated_cursors)
    X.S_versions.sdl = 3002010                                         # no animated cursors: the first frame
    @test Base.invokelatest(X.animated_cursor, c, a) == made(2)
    @test seen() == [(:colour, 3, 4), :free]
    X.register_animated_cursor(c)                                      # an ordinary cursor
    @test isempty(X.S_sdlcursor.animated_cursors)
    a.frames = X.newObject(X.GD.ClassVector)
    @test Base.invokelatest(X.animated_cursor, c, a) == C_NULL && isempty(seen())
    X.S_versions.sdl = 0                                               # ask the library again
end

@testset "the cursor of the application (sdlcursor.c:171-221, 397-430)" begin
    cursor(s) = X.CursorObj(X.newObject(X.GD.ClassCursor, name(s)))
    wait, none = cursor("wait"), cursor("none")
    id = Int(X.SDL_SYSTEM_CURSOR_WAIT)
    seen()
    X.ws_set_cursor(wait)
    @test seen() == [:create => id, :set => made(id), :show]
    X.ws_set_cursor(wait)              # it has its cursor now
    @test seen() == [:set => made(id), :show]
    # ws_create_cursor() makes none for a cursor that has one (C 420)
    @test X.ws_create_cursor(wait, nothing) && isempty(seen())
    for c in (nothing, X.NIL, X.DEFAULT)
        X.ws_set_cursor(c)
        @test seen() == [:set => DEFAULT_CURSOR, :show]
    end
    X.ws_set_cursor(none)
    @test seen() == [:hide]
    @test X.ws_create_cursor(none, nothing) && none.ws_ref === nothing && isempty(seen())

    @test !X.ws_busy_cursor()
    X.ws_set_busy_cursor(X.NIL)        # not busy: nothing to restore
    @test isempty(seen())
    X.ws_set_busy_cursor(wait)
    @test X.ws_busy_cursor() && seen() == [:set => made(id), :show]
    X.ws_set_busy_cursor(none)         # has no cursor of SDL: stays as it is
    @test X.ws_busy_cursor() && isempty(seen())
    X.ws_set_busy_cursor(nothing)
    @test !X.ws_busy_cursor() && seen() == [:set => DEFAULT_CURSOR, :show]

    X.ws_destroy_cursor(wait, nothing)
    @test seen() == [:destroy => made(id)] && wait.ws_ref === nothing
    X.ws_destroy_cursor(wait, nothing)
    @test isempty(seen())
end
