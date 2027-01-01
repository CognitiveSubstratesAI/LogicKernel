# ORIGINAL: stand-ins for the functions of packages/xpce/src/sdl that the text tests reach.

# sdltimer.c starts and stops a timer of SDL. The stand-in is there with and without the SDL library: a real timer (the blinking caret's, 500 ms)
# would call tm_callback in SDL's own thread and take references to the timer while a test counts, and nobody dispatches the events it pushes.
# The real one runs in upstream's own tests (test_upstream_*.jl); sdltimer.jl's rules are tested in test_sdltimer.jl.
foreach(Base.delete_method, methods(X.ws_status_timer))
@eval X ws_status_timer(tm, status) = nothing
