# ORIGINAL: test of packages/xpce/src/msw/msprocess.jl. The expected values are read from msprocess.c, whose lines are named. Nothing here
# calls Windows: CreatePipe(), CreateProcessW() and TerminateProcess() have never run, and openProcess() is not even defined elsewhere.
include("booted_items.jl")
include("msw_files.jl")
load_msw(X, "mswin", "win_cmdline", "msprocess")

process(cmd, args...) = X.Process(X.newObject(X.GD.ClassProcess, name(cmd), name.(args)...))

@testset "the environment block (msprocess.c:47-99)" begin
    p = process("prog")
    p.environment = X.NIL
    @test X.getEnvironmentSizeProcess(p) == 0 &&
        X.createWin32EnvironmentBlock(p) === nothing

    sheet = X.newObject(X.GD.ClassSheet)
    X.addRefObj(sheet)
    p.environment = sheet
    @test X.createWin32EnvironmentBlock(p) == [0x00] && X.getEnvironmentSizeProcess(p) == 1

    X.valueSheet(p.environment, name("A"), name("one"))
    X.valueSheet(p.environment, name("LONG"), name(""))
    block = X.createWin32EnvironmentBlock(p)
    @test String(copy(block)) == "A=one\0LONG=\0\0"
    @test X.getEnvironmentSizeProcess(p) == length(block)
end

wide(s) = transcode(Cwchar_t, s)
narrow(v) = transcode(String, v)

@testset "quoting (win_cmdline.c:94-165, 463ab338b)" begin
    function quoted(s; batch=false)
        b = X.wbuf()
        w = wide(s)
        X.add_quoted_arg(b, push!(copy(w), 0), length(w), batch)
        return narrow(b)
    end
    @test quoted("plain") == "plain" && quoted("a\\b\\") == "a\\b\\"
    @test quoted("") == "\"\""
    @test quoted("a b") == "\"a b\"" && quoted("a\tb") == "\"a\tb\""
    @test quoted("a \\b\\\\") == "\"a \\b\\\\\\\\\""                      # doubled before the closing quote only
    @test quoted("a\"b") == "\"a\\\"b\"" && quoted("a\\\"b") == "\"a\\\\\\\"b\""
    @test quoted("a&b") == "a&b" && quoted("a&b"; batch=true) == "\"a&b\""
    @test quoted("h\u00e9\u20ac") == "h\u00e9\u20ac"
    @test all(X.is_batch_file.(wide.(["x.bat", "c:\\X.CmD"])))
    @test !any(X.is_batch_file.(wide.([".bat", "x.exe", "bat", "x.bat "])))
    safe(s) = X.batch_safe_arg(wide(s), length(wide(s)))
    @test safe("a b&(c)") && safe("")
    @test !any(safe, ["\"", "50%", "a!", "a\rb", "a\nb", "a\0"])
end

@testset "the command (msprocess.c command_line, 463ab338b)" begin
    function line(p)
        b = X.wbuf()
        return X.command_line(p, b) ? narrow(b) : nothing
    end
    function line_error(p)
        X.catchErrorPce(X.GD.PCE, X.NAME_execError)
        r = line(p)
        X.catchPopPce(X.GD.PCE)
        return r === nothing && X.GD.PCE.last_error == X.NAME_execError
    end
    @test line(process("Prog")) == "Prog"
    @test line(process("c:/my dir/prog", "/c", "A b", "")) ==
        "\"c:\\my dir\\prog\" /c \"A b\" \"\""
    @test line(process("x.bat", "a&b")) == "x.bat \"a&b\""
    @test line(process("x.exe", "50%")) == "x.exe 50%"
    @test line_error(process("x.bat", "50%"))
    @test line_error(process("p"^X.PATH_MAX))
    accents = X.newObject(
        X.GD.ClassProcess, X.UTF8ToName("pr\u00e9"), X.UTF8ToName("\u20ac")
    )
    @test line(X.Process(accents)) == "pr\u00e9 \u20ac"
    @test narrow(X.os_file_nameW(name("a/b"), 4)) == "a\\b\0"
    @test X.os_file_nameW(name("a/b"), 3) === nothing
end

# The end of a process: C compiles these functions of sdl/sdlstream.c on Windows only. What asks the system for the exit status or ends a
# process (GetExitCodeProcess(), TerminateProcess()) has never run.
"A watch on the end of `p`. The main thread has its event, so that its removal wakes no watcher."
function watched(p)
    w = X.S_sdlinput.fd_meta[1]
    w.code = X.FD_READY_CHILD
    w.userdata = p
    @atomic w.state = X.WATCH_PROCESSING
    return w
end
function unwatched()
    w = X.S_sdlinput.fd_meta[1]
    w.userdata = nothing
    w.close_fd = false
    @atomic w.state = X.WATCH_FREE
end
"A process that runs, with this <-code; `rdfd` is no descriptor of ours and nothing reads it."
function running(code, rdfd)
    p = process("prog")
    X.addRefObj(p)
    p.status = X.NAME_running
    p.code = code
    p.rdfd = rdfd
    return p
end

@testset "a signal that is none of HUP, QUIT, KILL and TERM ends nothing (sdlstream.c ws_kill_process, a193944c8)" begin
    p = running(X.NIL, -1)
    seen = String[]
    old = X.GD.TheCallbackFunctions.vCprintf
    X.GD.TheCallbackFunctions.vCprintf = (fmt, args) -> (push!(seen, fmt); nothing)
    X.ws_kill_process(p, 9)                            # no watch: it has ended already
    @test isempty(seen)
    watched(p)
    X.ws_kill_process(p, 2)
    X.GD.TheCallbackFunctions.vCprintf = old
    unwatched()
    @test length(seen) == 1 && occursin("only supports INT, KILL", seen[1])
end

@testset "the end of a process and the end of its output (sdlstream.c process_terminated, a193944c8)" begin
    p = running(X.NAME_term, 1000)                     # killed, its output still open
    w = watched(p)
    X.ws_end_of_output_process(p)                      # it runs on after the end of its output
    @test p.status == X.NAME_running
    X.process_terminated(p, w)
    @test p.status == X.NAME_running && w.close_fd && (@atomic w.state) == X.WATCH_REMOVE
    p.rdfd = -1
    X.ws_end_of_output_process(p)
    @test p.status == X.NAME_killed && p.code == X.NAME_term
    X.ws_end_of_output_process(p)                      # reported once
    @test p.status == X.NAME_killed
    unwatched()

    p = running(X.NAME_kill, -1)                       # its output ended before
    X.process_terminated(p, watched(p))
    @test p.status == X.NAME_killed && p.code == X.NAME_kill
    unwatched()

    for code in (X.ZERO, X.NIL)                        # no exit status is 0
        p = running(code, -1)
        X.ws_end_of_output_process(p)
        @test p.status == X.NAME_exited && p.code == X.ZERO
    end
end
