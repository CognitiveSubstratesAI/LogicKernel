# ORIGINAL: xpce without a host language: itf/stub.c and itf/console.c of packages/xpce. The expected values are read from
# those files, whose functions are named. NOT RUN when written (edit-only).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

"The value of `f()` and what it wrote on stdout."
function out(f)
    file = tempname()
    r = open(file, "w") do io
        redirect_stdout(io) do
            r = f()
            X.Stub__Cflush()
            r
        end
    end
    return (r, read(file, String))
end
"The value of `f()` while stdin gives the bytes of `text`."
function reading(f, text)
    file = tempname()
    write(file, text)
    return open(io -> redirect_stdin(f, io), file)
end
action(n, args...) = out(() -> X.Stub__HostActionv(n, args))

@testset "the actions of a host that has none (stub.c Stub__HostActionv)" begin
    unsupported(n, s) =
        (X.PCE_FAIL, "hostAction($n (=$s)) not supported for C++-interface\n")
    @test action(X.HOST_TRACE) == unsupported(1, "HOST_TRACE")
    @test action(X.HOST_BACKTRACE, 5) == unsupported(2, "HOST_BACKTRACE")
    @test action(X.HOST_BREAK) == unsupported(4, "HOST_BREAK")
    @test action(6) == unsupported(6, "<action (6)>")               # DIVERGES (pinned here): C has the action's name here
    # C's table of names has one row less than there are numbers: 9 has the name of 10
    @test action(X.HOST_RECOVER_FROM_FATAL_ERROR) == unsupported(9, "HOST_ATEXIT")
    @test X.HIGHEST_HOST_ACTION_NAME == 12

    handled = Ref(0)
    @test action(X.HOST_SIGNAL, 10, s -> handled[] += 1) == (X.PCE_SUCCEED, "")      # DIVERGES (pinned here): nothing is installed
    @test handled[] == 0
    @test action(X.HOST_CHECK_INTERRUPT) == (X.PCE_FAIL, "")
    for n in (X.HOST_QUERY, 5, X.HOST_CONSOLE, X.HOST_ENCODING, 99)
        @test action(n) == (X.PCE_FAIL, "Unknown action request from PCE: $n\n")
    end
end

@testset "HOST_HALT and HOST_ATEXIT end a process (stub.c Stub__HostActionv)" begin
    # stub.jl alone in a process of its own: only its constants and types around it
    numbers = (
        :PCE_SUCCEED, :PCE_FAIL, :HOST_TRACE, :HOST_BACKTRACE, :HOST_BREAK, :HOST_HALT,
        :HOST_SIGNAL, :HOST_ATEXIT, :HOST_CONSOLE,
        :HOST_RECOVER_FROM_FATAL_ERROR, :HOST_CHECK_INTERRUPT
    )
    head = join(["const $n = $(getfield(X, n))" for n in numbers], "\n")
    stub = joinpath(@__DIR__, "..", "src", "itf", "stub.jl")
    function child(calls)
        code = """
        module Stub
        macro pce(f)
            return esc(f)
        end
        $head
        const PceCValue, Name, PceAny, PceGoal = Int, String, Union{Nothing, Int}, Int
        include($(repr(stub)))
        end
        $calls
        print("not reached")
        """
        said = IOBuffer()
        p = run(
            pipeline(
                ignorestatus(`$(Base.julia_cmd()) --startup-file=no -e $code`); stdout=said
            )
        )
        return (p.exitcode, String(take!(said)))
    end
    @test child("Stub.Stub__HostActionv($(X.HOST_HALT), (3,))") == (3, "")
    @test child("Stub.Stub__HostActionv($(X.HOST_HALT), ())") == (1, "")    # DIVERGES (pinned here): C reads an argument nobody passed
    bye = "Stub.Stub__HostActionv($(X.HOST_ATEXIT), (() -> print(\"bye\"),)) == 1 || exit(9)"
    @test child("$bye; Stub.Stub__HostActionv($(X.HOST_HALT), (0,))") == (0, "bye")
end

@testset "queries and calls (stub.c Stub__HostQuery, HostSend, HostGet, HostCall)" begin
    v = X.PceCValue()
    @test out(() -> X.Stub__HostQuery(X.HOST_CONSOLE, v)) == (X.PCE_FAIL, "")
    @test out(() -> X.Stub__HostQuery(X.HOST_ENCODING, v)) ==
        (X.PCE_FAIL, "Unknown query from PCE: 13\n")
    X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
    none = X.PceAny[]
    @test out(() -> X.Stub__HostSend(X.NIL, X.CtoName("x"), 0, none)) ==
        (X.PCE_FAIL, "hostSend() not implemented.  See class `c'\n")
    @test out(() -> X.Stub__HostGet(X.NIL, X.CtoName("x"), 0, none)) ==
        (nothing, "hostGet() not implemented.  See class `c'\n")
    @test out(() -> X.Stub__HostCall(X.pce_goal())) ==
        (X.PCE_FAIL, "hostCall() not implemented\n")
end

@testset "the console is stdin and stdout (console.c)" begin
    @test out(() -> X.Stub__vCprintf("%s is %d%%\n", ("x", 40))) == (nothing, "x is 40%\n")
    # what printf(1) of the C library writes for them
    @test X.cformat("[%5d|%-5d|%05ld|%+d]", (42, 42, 42, 42)) == "[   42|42   |00042|+42]"
    @test X.cformat("0x%08x %x %lx", (255, -1, -1)) ==
        "0x000000ff ffffffff ffffffffffffffff"
    @test X.cformat("%g %.1f %f %e", (0.5, 2.25, 1, 1.0e10)) ==
        "0.5 2.2 1.000000 1.000000e+10"
    @test X.cformat("λ %*d %-*s| %.*f %c%c", (5, 7, 4, "ab", 2, 1.005, 65, 'b')) ==
        "λ     7 ab  | 1.00 Ab"
    @test X.cformat("%s", (nothing,)) == "(null)" &&
        X.cformat("100%% %Us", ()) == "100% %Us"
    @test out(() -> X.Stub__Cputchar(Int('a'))) == (Int('a'), "a")
    @test out(() -> X.Stub__Cputchar(0x141)) == (0x41, "A")         # putchar(): an unsigned char
    @test X.S_console.console_out !== nothing

    line(size) = begin
        buf = fill(0xff, 8)
        r = X.Stub__Cgetline(buf, size)
        if r === nothing
            nothing
        else
            (@test(r === buf); String(buf[1:(findfirst(iszero, buf) - 1)]))
        end
    end
    # fgets(): up to and with the newline, at most size - 1 bytes, NULL at the end
    @test reading(() -> [line(8), line(8), line(8)], "ab\ncd") == ["ab\n", "cd", nothing]
    @test reading(() -> [line(3), line(3), line(3)], "abcd\n") == ["ab", "cd", "\n"]
    @test reading(() -> [line(1), line(8)], "ab") == ["", "ab"]
    @test reading(() -> line(8), "") === nothing
end
