# ORIGINAL: test of packages/xpce/src/sdl/sdltimer.jl. The expected values are worked out from sdltimer.c.
include("booted_sdl.jl")
fakeable(
    :SDL_AddTimer, :SDL_PushEvent, :SDL_RemoveTimer, :executeTimer, :releaseTimer
)

const PUSHED = X.SDL_Event[]
fake(:SDL_PushEvent, ev -> (push!(PUSHED, ev[]); true))
fakenote(:SDL_AddTimer, UInt32(7))
fakenote(:SDL_RemoveTimer, true)
fakenote(:executeTimer, true)
fakenote(:releaseTimer)

function a_timer(status)
    tm = placed(X.PceTimer, :ClassTimer)
    tm.interval, tm.status, tm.service, tm.sdl_timer = X.toNum(0.2504), status, X.OFF, X.NIL
    return tm
end
references(tm) = X.instance(tm).references

@testset "tm_callback (sdltimer.c:41-59)" begin
    tm = a_timer(X.NAME_repeat)
    p = X.object_pointer(tm)
    before = references(tm)
    @test X.tm_callback(p, UInt32(7), UInt32(250)) == 250
    @test X.event_type(only(PUSHED)) == X.MY_EVENT_TIMER
    @test X.event_as(X.SDL_UserEvent, PUSHED[1]).data1 == p && references(tm) != before
    @test X.sdl_timer_event(pop!(PUSHED)) && references(tm) == before
    @test drawn() == [(:executeTimer, tm)] && tm.status == X.NAME_repeat
    tm.status = X.NAME_once
    @test X.tm_callback(p, UInt32(7), UInt32(250)) == 0
    @test X.sdl_timer_event(pop!(PUSHED))
    @test tm.status == X.NAME_idle && drawn() == [(:executeTimer, tm), (:releaseTimer, tm)]
    X.tm_callback(p, UInt32(7), UInt32(250))
    @test X.sdl_timer_event(pop!(PUSHED)) && isempty(drawn()) && references(tm) == before      # stopped in between
    X.setFlag(tm, X.F_FREEING)
    @test X.tm_callback(p, UInt32(7), UInt32(250)) == 0 && isempty(PUSHED)
    @test X.tm_callback(Ptr{Cvoid}(3), UInt32(7), UInt32(250)) == 0       # no object there
    @test !X.sdl_timer_event(user_event(X.MY_EVENT_ALERT))
end

@testset "ws_status_timer (sdltimer.c:92-119)" begin
    tm = a_timer(X.NAME_idle)
    X.ws_status_timer(tm, X.NAME_idle)
    @test isempty(drawn())
    X.ws_status_timer(tm, X.NAME_repeat)
    seen = only(drawn())
    @test seen[1:2] == (:SDL_AddTimer, 250) && seen[4] == X.object_pointer(tm) &&
        tm.sdl_timer == int(7)
    X.ws_status_timer(tm, X.NAME_once)
    @test first.(drawn()) == [:SDL_RemoveTimer, :SDL_AddTimer]
    X.ws_status_timer(tm, X.NAME_idle)
    @test drawn() == [(:SDL_RemoveTimer, 7)] && X.isNil(tm.sdl_timer)
end
