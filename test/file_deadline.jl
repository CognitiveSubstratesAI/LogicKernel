# ORIGINAL: an end for a test file that waits for ever (a planted fault of the mutation batteries: a thread that never acts, and a
# row that waits for it). Upstream's test runner has the same need and gives a test a time limit of its own.

"""
For the file `file` run by itself (`julia <file>`, as the mutation batteries run a target): end the process with a failed test
when it has not ended after `seconds`. A file included by the suite is not watched, nor is one on Windows. The wait runs on the
interactive thread in a C call, so it ends though the test's own thread loops or waits; a process without such a thread is not
watched. 1400 s is under the 1500 s a battery gives a target, and over what a file needs when the package is compiled without its
workload, as the batteries compile it (test_thr_b1_swipl.jl took more than 900 s so).
"""
function lk_file_deadline(file::String; seconds::Int=1400)::Nothing
    abspath(PROGRAM_FILE) == abspath(file) || return nothing
    (Sys.iswindows() || Threads.nthreads(:interactive) == 0) && return nothing
    Threads.@spawn :interactive begin
        @ccall gc_safe = true sleep(seconds::Cuint)::Cuint
        Core.println(
            "Error During Test at ",
            file,
            ":1: the file had not ended after ",
            seconds,
            " s (a row waits for ever)"
        )
        ccall(:_exit, Cvoid, (Cint,), 1)
    end
    return nothing
end
