# ORIGINAL: test of packages/xpce/src/unx/process.jl. Expected values are worked out from the C, whose lines are named; the children are
# /bin/sh. The watcher of sdl/ is a stand-in, so nothing here waits for a message. What upstream's tests/test_process_io.pl asks of a
# child that is Prolog itself needs an executable, which a test of this package has not. Lines are those of 11.0.4.
include("booted_items.jl")

const ORDER = Symbol[]
standin(:ws_watch_child_processes, fd -> (push!(ORDER, :watched); nothing))
standin(:inputStream, (s, fd) -> (push!(ORDER, :input); true))
standin(:ws_done_process, p -> (push!(ORDER, :done); nothing))

const CTYPE_CATEGORY = Sys.isapple() ? 2 : 0
setlocale(name) = ccall(:setlocale, Cstring, (Cint, Cstring), CTYPE_CATEGORY, name)

wide_name(s) = X.UTF8ToName(s)
"A process, protected by one reference."
function process(cmd, args...)
    p = X.Process(X.newObject(X.GD.ClassProcess, wide_name(cmd), wide_name.(args)...))
    X.addRefObj(p)
    return p
end
open_process(p) = X.openProcess(p, X.DEFAULT, 0, X.PceAny[])
"Everything `fd` gives until its end."
function all_of(fd)
    out = UInt8[]
    buf = zeros(UInt8, 256)
    while (n = @ccall read(fd::Cint, buf::Ptr{UInt8}, 256::Csize_t)::Cssize_t) > 0
        append!(out, buf[1:n])
    end
    return String(out)
end
"The error `open_process(p)` ends in, caught by @pce."
function open_error(p, id)
    pce = X.GD.PCE
    X.catchErrorPce(pce, id)
    r = open_process(p)
    X.catchPopPce(pce)
    return (r, pce.last_error)
end

@static if !Sys.iswindows()
    const OLD_LOCALE = unsafe_string(
        ccall(:setlocale, Cstring, (Cint, Ptr{Cchar}), CTYPE_CATEGORY, C_NULL)
    )

    @testset "process_argv: the encoding of file names (process.c:540-565)" begin
        @test setlocale("C.UTF-8") != C_NULL
        p = process("/bin/sh", "-c", "h\u00e9\u20ac", "")
        @test X.process_argv(p) == ["/bin/sh", "-c", "h\u00e9\u20ac", ""]
        # a narrow text comes back as its own bytes (i18n.c:191-205)
        @test X.process_argv(process("pr\u00e9")) == ["pr\xe9"]

        # a text the encoding has no form for (process.c:730-732)
        setlocale("C")
        @test X.process_argv(p) === nothing
        @test open_error(p, X.NAME_execError) == (false, X.NAME_execError)
        @test X.isNil(p.pid) && isempty(ORDER)
        setlocale("C.UTF-8")
    end

    @testset "the child gets a non-ASCII argument (test_process_io.pl non_ascii_argument)" begin
        p = process(
            "/bin/sh", "-c", "printf %s \"\$1\" | od -An -tx1", "sh", "h\u00e9\u20ac"
        )
        X.useTtyProcess(p, X.OFF)
        @test open_process(p) && p.status == X.NAME_running
        @test split(all_of(p.rdfd)) == ["68", "c3", "a9", "e2", "82", "ac"]
        @test ORDER == [:watched, :input]
        pid = X.valInt(p.pid)
        @test (@ccall waitpid(pid::Cint, C_NULL::Ptr{Cint}, 0::Cint)::Cint) == pid
        X.doneProcess(p)
        X.closeInputProcess(p)
    end

    # the last one: it takes the function that starts the child away
    @testset "SIGCHLD is watched before the child is made (process.c:574, 84a23e8f5)" begin
        empty!(ORDER)
        X.S_process.initialised = 0
        standin(:start_child_process, (args...) -> (push!(ORDER, :child); -1))
        p = process("/bin/sh")
        X.useTtyProcess(p, X.OFF)
        @test first(open_error(p, X.NAME_execError)) == false
        @test ORDER == [:watched, :child]
    end
    setlocale(OLD_LOCALE)
end

# C's handler of SIGCHLD writes to child_pipe whatever the process is doing (process.c child_changed): a wait in the window system is
# woken by that byte. Here this thread sits in C's poll() and runs no loop of Julia's.
Sys.iswindows() ||
    @testset "a child's end reaches child_pipe while this thread waits in C" begin
        X.setupProcesses()
        fd = X.S_process.child_pipe[1]
        buf = Vector{UInt8}(undef, 64)
        while X.read_unx(Int(fd), buf, 64) > 0
        end
        child = run(`sh -c "sleep 0.2"`; wait=false)
        pfd = Ref(X.pollfd(fd, X.POLLIN, 0))
        wait_on_pipe() =
            @ccall gc_safe = true poll(pfd::Ptr{X.pollfd}, 1::Culong, 10_000::Cint)::Cint
        n = wait_on_pipe()
        for _ in 1:10                   # SIGCHLD may interrupt this very poll(): EINTR, as in C
            n == -1 || break
            n = wait_on_pipe()
        end
        @test n == 1
        wait(child)
    end
