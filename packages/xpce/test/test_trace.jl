# ORIGINAL: S13X02's test of packages/xpce/src/ker/trace.jl. No xpce runs beside this one, so every expected value is worked
# out from ker/trace.c, and how an object prints from do_pp() of ker/conversion.c, at 8d0882112972. xpce's objects hold no
# terms.
#
# The first set needs only h/, ker/trace.jl and ker/thread.jl; the others need all of xpce (ker/self.c: pceInitialise).
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
const GD = X.GD

@testset "without the boot" begin
    @test X.wordNumber("12") == 12
    @test X.wordNumber("7x3") == 7
    @test !X.isProperGoal(nothing)
    @test X.levelGoal(nothing) == 0

    td = X.TheThreadData()
    td.current_goal = X.pce_goal()
    td.service_mode = X.PCE_EXEC_SERVICE
    @test !X.pceDebugging(X.NAME_x)             # never in service mode
    X.initDebugger()
    @test td.current_goal === nothing
    @test td.service_mode == X.PCE_EXEC_USER
end

# ── after the boot ───────────────────────────────────────────────────────────────────────────────────────────────

GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

int(i) = X.toInt(i)
const host = GD.TheCallbackFunctions

"What `f` prints through the host's character output."
function printed(f)
    out = Char[]
    old = host.Cputchar
    host.Cputchar = c -> (push!(out, Char(c)); c)
    try
        f()
    finally
        host.Cputchar = old
    end
    return String(out)
end

"A goal `chain ->append` with its type and an empty argument, on the stack of goals."
function appendgoal(ch)
    g = X.pce_goal()
    g.flags = X.PCE_GF_SEND
    g.receiver = ch
    g.selector = X.NAME_append
    @test X.pceResolveImplementation(g)
    X.pceInitArgumentsGoal(g)
    return g
end

@testset "printing goals" begin
    ch = X.newObject(GD.ClassChain)
    @test printed(() -> X.writeGoal(nothing)) == "<bad goal-frame>"
    @test printed(() -> X.pceBackTrace(nothing, 0)) == "\t<No goal>\n"
    @test printed(X.writeErrorGoal) == "\t<No exception goal>\n"

    g1 = appendgoal(ch)
    out = printed(() -> X.writeGoal(g1))
    @test occursin(r"^M <pce>\(0x[0-9a-f]+,chain\) ->append\(\(nil\)\)$", out)
    @test X.pcePushArgument(g1, int(5))
    out = printed(() -> X.writeGoal(g1))
    @test occursin(r"^M <pce>\(0x[0-9a-f]+,chain\) ->append\(5\)$", out)

    g2 = appendgoal(ch)
    @test X.levelGoal(g2) == 2
    lines = split(printed(() -> X.pceBackTrace(nothing, 0)), '\n')
    @test length(lines) == 3
    @test startswith(lines[1], "\t[ 2] M <pce>(")
    @test startswith(lines[2], "\t[ 1] M <pce>(")
    @test lines[3] == ""
    @test count('\n', printed(() -> X.pceBackTrace(g2, 1))) == 1    # as deep as asked for

    g1.flags |= X.PCE_GF_EXCEPTION
    @test endswith(printed(X.writeErrorGoal), "->append(5)")

    g1.flags |= X.PCE_GF_HOSTARGS
    @test host.writeGoalArgs === nothing
    @test endswith(printed(() -> X.writeGoal(g1)), "->append(<host goal-frame>)")

    X.pceFreeGoal(g2)
    X.pceFreeGoal(g1)
    # DIVERGES (pinned here): C refuses the goal of a function that has returned, by its stack address
    @test X.isProperGoal(g1)
end

@testset "the enter, exit and fail ports" begin
    ch = X.newObject(GD.ClassChain)
    append = X.getSendMethodClass(GD.ClassChain, X.NAME_append)
    nth1 = X.getGetMethodClass(GD.ClassChain, X.NAME_nth1)
    function traced(f, m, flags)
        try
            GD.PCEdebugging = true
            X.setDFlag(m, flags)
            return printed(f)
        finally
            X.clearDFlag(m, flags)
            GD.PCEdebugging = false
        end
    end

    out = traced(append, X.D_TRACE_ENTER) do
        X.sendPCE(ch, X.NAME_append, int(5))
    end
    @test occursin(r"^\[1\] enter M <pce>\(0x[0-9a-f]+,chain\) ->append\(5\)\n$", out)
    out = traced(append, X.D_TRACE_EXIT) do
        X.sendPCE(ch, X.NAME_append, int(6))
    end
    @test occursin(r"^\[1\] exit M <pce>\(0x[0-9a-f]+,chain\) ->append\(6\)\n$", out)
    out = traced(append, X.D_TRACE_FAIL) do
        X.sendPCE(ch, X.NAME_append, int(7))
    end
    @test out == ""

    # a get goal prints its result
    out = traced(nth1, X.D_TRACE_EXIT) do
        X.getPCE(ch, X.NAME_nth1, int(2))
    end
    @test occursin(r"^\[1\] exit M <pce>\(0x[0-9a-f]+,chain\) <-nth1\(2\) --> 6\n$", out)
    out = traced(nth1, X.D_TRACE_FAIL) do
        X.getPCE(ch, X.NAME_nth1, int(9))
    end
    @test occursin(r"^\[1\] fail M <pce>\(0x[0-9a-f]+,chain\) <-nth1\(9\)\n$", out)
end

@testset "the prompt at a break point" begin
    ch = X.newObject(GD.ClassChain)
    g = appendgoal(ch)
    @test X.pcePushArgument(g, int(5))

    # the output of `breakGoal` when the user types `lines`
    function session(lines...)
        input = collect(String, lines)
        old = host.Cgetline
        host.Cgetline = function (line, size)
            s = codeunits(popfirst!(input))
            line[1:length(s)] = s
            line[length(s) + 1] = 0
            return line
        end
        try
            return printed(() -> X.breakGoal(g))
        finally
            host.Cgetline = old
            @test isempty(input)
        end
    end

    @test session("") == " ? "                  # an empty line goes on
    @test session("c") == " ? "
    out = session("z", "c")
    @test startswith(out, " ? Unknown option. (? for help)\n[1] M <pce>(")
    @test endswith(out, "->append(5) ? ")
    out = session("?", "c")
    @test occursin(
        "\nXPCE Tracer options:\n a\t\tabort\t\tAbort to host-language toplevel\n", out
    )
    @test occursin("\n ? (h)\t\thelp\t\tPrint this text\n\n[1] M <pce>(", out)
    @test occursin("\t[ 1] M <pce>(", session("g 1", "c"))
    @test occursin("No such error: no_such_error\n", session("ei no_such_error", "c"))

    # `e` sets the kind of an error by its second letter, a warning without one
    e = X.Error(X.getConvertError(GD.ClassError, X.NAME_noBehaviour))
    kind = e.kind
    @test occursin("to ->kind \"ignored\"\n", session("ei no_behaviour", "c"))
    @test e.kind == X.NAME_ignored
    @test occursin("to ->kind \"warning\"\n", session("e no_behaviour", "c"))
    @test e.kind == X.NAME_warning
    X.@assign e kind kind

    X.pceFreeGoal(g)
end
