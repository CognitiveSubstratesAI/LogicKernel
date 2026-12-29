# ORIGINAL: how a test starts a child process, with a time limit (S13MAINRED); no swipl-devel counterpart.
# A process a test starts, with a time limit. STANDING RULE: a child Julia of a test is started with
# "LOGICKERNEL_TERM" => "reference" and --code-coverage=none, unless the term type itself is what the test asks about: LogicKernel's
# precompiled code is the reference type's, and a child of another term type compiles the kernel anew (about 4 minutes in CI).

"""
Start `cmd` and wait for its end: the process and its process id (which an ended process has no more). A child that has not
ended after `seconds` is killed, and the error names the test `name`.
"""
function lk_run_child(
    name::String, cmd; seconds::Float64=600.0, stdin=devnull, stdout=devnull,
    stderr=Base.stderr
)::Tuple{Base.Process, Int32}
    p = run(pipeline(ignorestatus(cmd); stdin, stdout, stderr); wait=false)
    pid = getpid(p)
    if timedwait(() -> process_exited(p), seconds; pollint=0.5) !== :ok
        kill(p, Base.SIGKILL)
        wait(p)
        error("$name: the child process did not end in $seconds s and was killed")
    end
    wait(p)
    return p, pid
end

"The standard output of `cmd`, run by `lk_run_child`; a status other than 0 is an error that names the test `name`."
function lk_read_child(name::String, cmd; seconds::Float64=600.0, stdin=devnull)::String
    out = IOBuffer()
    p, _ = lk_run_child(name, cmd; seconds, stdin, stdout=out)
    success(p) || error(
        "$name: the child process ended with $(p.exitcode), signal $(p.termsignal)"
    )
    return String(take!(out))
end
