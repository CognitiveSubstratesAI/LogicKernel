# ORIGINAL: an end for a test file that waits for ever (a planted fault of the mutation batteries: a thread that never acts, and a
# row that waits for it). Upstream's test runner has the same need and gives a test a time limit of its own.

# The watchdog's own thread: `PROGRAM_FILE` is the watched file, `seconds` comes in the pointer's place.
function _lk_deadline_thread(seconds::Ptr{Cvoid})::Cvoid
    left = Cuint(UInt(seconds))
    while left > 0                                      # a signal ends sleep(3) early: it answers the seconds left
        left = @ccall gc_safe = true sleep(left::Cuint)::Cuint
    end
    Core.println(
        "Error During Test at ",
        PROGRAM_FILE,
        ":1: the file had not ended after ",
        Int(UInt(seconds)),
        " s (a row waits for ever)"
    )
    ccall(:_exit, Cvoid, (Cint,), 1)
    return nothing
end

"""
For the file `file` run by itself (`julia <file>`, as the mutation batteries run a target): end the process with a failed test
when it has not ended `seconds` after this call. A file included by the suite is not watched, nor is one on Windows. The wait is
a C call on a thread of its own, outside Julia's pools: it ends though the test's own thread loops or waits. A task of the
`:interactive` pool cannot do this: with one interactive thread that is the thread of the main task, which then waits with it.
"""
function lk_file_deadline(file::String; seconds::Int=1400)::Nothing
    abspath(PROGRAM_FILE) == abspath(file) || return nothing
    Sys.iswindows() && return nothing
    tid = Ref{UInt}(0)
    entry = @cfunction(_lk_deadline_thread, Cvoid, (Ptr{Cvoid},))
    rc = @ccall uv_thread_create(
        tid::Ptr{UInt}, entry::Ptr{Cvoid}, Ptr{Cvoid}(UInt(seconds))::Ptr{Cvoid}
    )::Cint
    rc == 0 || Base.uv_error("uv_thread_create", rc)
    @ccall uv_thread_detach(tid::Ptr{UInt})::Cint
    return nothing
end
