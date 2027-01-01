# ORIGINAL: S13X02's test of packages/xpce/src/ker/passing.jl. No xpce runs beside this one, so every expected value is
# worked out from ker/passing.c at 8d0882112972. xpce's objects hold no terms, so there is no term type to choose.
#
# The first sets need only h/, ker/passing.jl and ker/thread.jl; those named "after the boot" need all of xpce
# (ker/self.c: pceInitialise).
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
const GD = X.GD

int(i) = X.toInt(i)
current() = X.TheThreadData().current_goal

@testset "the lock without threads" begin
    @test !GD.XPCE_mt
    X.pceMTLock()
    @test X.S_passing.mutex.count == 0          # LOCK() does nothing
    X.pceMTUnlock()
    @test X.pceMTOwnsLock()                     # no owner: we claim it
    @test X.pceMTTryLock()
    @test X.pceMTUnlockAll() == 0
end

@testset "the lock with threads" begin
    mutex = X.S_passing.mutex
    other(f) = fetch(Threads.@spawn f())
    @test X.pceMTinit()
    try
        @test !X.pceMTOwnsLock()

        # recursive: counted per owner
        X.pceMTLock()
        X.pceMTLock()
        @test mutex.count == 2
        @test X.pceMTOwnsLock()
        @test !other(X.pceMTOwnsLock)
        @test !other(X.pceMTTryLock)
        @test X.pceMTTryLock()
        @test mutex.count == 3
        X.pceMTUnlock()

        # all counts at once around a callback
        @test X.pceMTUnlockAll() == 2
        @test !X.pceMTOwnsLock()
        @test other(() -> (r=X.pceMTTryLock(); X.pceMTUnlock(); r))
        X.pceMTRelock(2)
        @test mutex.count == 2

        # not while redrawing (209)
        X.setRedrawing(true)
        @test X.getRedrawing()
        @test X.pceMTUnlockAll() == 0
        @test mutex.count == 2
        X.setRedrawing(false)

        # another thread waits until the last unlock
        order = Symbol[]
        t = Threads.@spawn begin
            X.pceMTLock()
            push!(order, :other)
            X.pceMTUnlock()
        end
        X.pceMTUnlock()
        push!(order, :mine)
        X.pceMTUnlock()
        wait(t)
        @test order == [:mine, :other]

        X.pceMTRelock(0)                        # nothing was unlocked
        @test !X.pceMTOwnsLock()
        @test (@atomic mutex.owner) === nothing
    finally
        GD.XPCE_mt = false
    end
end

@testset "the first error of a goal stays" begin
    g = X.pce_goal()
    @test !X.pceSetErrorGoal(g, X.PCE_ERR_ARGTYPE, int(7))
    @test g.errcode == X.PCE_ERR_ARGTYPE
    @test g.errc1 == int(7)
    @test !X.pceSetErrorGoal(g, X.PCE_ERR_MISSING_ARGUMENT, int(1))
    @test g.errcode == X.PCE_ERR_ARGTYPE
    @test g.errc1 == int(7)

    g = X.pce_goal()
    @test !X.pceSetErrorGoal(g, X.PCE_ERR_TOO_MANY_ARGS)
    @test g.errcode == X.PCE_ERR_TOO_MANY_ARGS
    @test g.errc1 === nothing
end

@testset "the arguments of a goal" begin
    g = X.pce_goal()
    g.argc = X.PCE_GOAL_DIRECT_ARGS
    X.pceInitArgumentsGoal(g)
    @test g.argv == [nothing, nothing, nothing, nothing]
    @test g.flags == 0
    g.argc += 1
    X.pceInitArgumentsGoal(g)
    @test length(g.argv) == 5
    @test g.flags == X.PCE_GF_ALLOCATED

    # 497: 8 places, then twice as many
    g = X.pce_goal()
    sizes = Int[]
    for i in 1:17
        X.pceVaAddArgGoal(g, int(i))
        push!(sizes, g.va_allocated)
    end
    @test sizes == [fill(8, 8); fill(16, 8); 32]
    @test g.va_argc == 17
    @test g.va_argv[1:17] == [int(i) for i in 1:17]
    @test g.flags == X.PCE_GF_VA_ALLOCATED
end

@testset "the stack of goals" begin
    @test current() === nothing
    g1, g2 = X.pce_goal(), X.pce_goal()
    X.pcePushGoal(g1)
    X.pcePushGoal(g2)
    @test current() === g2
    @test g2.parent === g1
    X.pceFreeGoal(g1)                           # not the current goal: stays
    @test current() === g2
    X.pceFreeGoal(g2)
    @test current() === g1
    X.pceFreeGoal(g1)
    @test current() === nothing
end

@testset "calling the function of a method" begin
    g = X.pce_goal()
    g.receiver = int(100)
    g.argc = 2
    g.argv = X.PceAny[int(1), int(2)]
    seen = Ref{Any}(nothing)
    get = X.GetFunc((args...) -> (seen[]=args; int(length(args))))
    send = X.SendFunc((args...) -> (seen[]=args; true))

    @test X.callGetGoal(g, get) == int(3)
    @test seen[] == (int(100), int(1), int(2))
    @test X.callSendGoal(g, send)
    @test seen[] == (int(100), int(1), int(2))

    # a type for further arguments: their number and their vector come last
    g.va_type = X.PceType(
        X.instance(UInt(0), UInt(0), UInt(0x1000), X.slotcount(X.PceType))
    )
    g.va_argc = 1
    g.va_argv = X.PceAny[int(9), nothing]
    @test X.callGetGoal(g, get) == int(5)
    @test seen[] == (int(100), int(1), int(2), 1, g.va_argv)
    @test X.callSendGoal(g, send)
    @test seen[] == (int(100), int(1), int(2), 1, g.va_argv)

    # the largest numbers of arguments: GetFunc11, SendFunc13
    g.va_type = nothing
    g.argc = 11
    g.argv = X.PceAny[int(i) for i in 1:11]
    @test X.callGetGoal(g, get) == int(12)
    g.argc = 13
    g.argv = X.PceAny[int(i) for i in 1:13]
    @test X.callSendGoal(g, send)
end

@testset "NULL ends variable arguments" begin
    @test X.vaArguments((int(1), int(2))) == [int(1), int(2)]
    @test X.vaArguments((int(1), nothing, int(2))) == [int(1)]
    @test isempty(X.vaArguments(()))
end

# ── after the boot ───────────────────────────────────────────────────────────────────────────────────────────────

GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

name(s::String) = X.CtoName(s)
point(x, y) = X.newObject(GD.ClassPoint, int(x), int(y))
xy(p) = (X.valInt(X.getPCE(p, X.NAME_x)), X.valInt(X.getPCE(p, X.NAME_y)))

@testset "after the boot: send and get" begin
    p = point(3, 4)
    @test xy(p) == (3, 4)                       # implemented by a variable
    @test X.sendPCE(p, X.NAME_x, name("7"))     # converted by the type of the variable
    @test xy(p) == (7, 4)
    @test X.sendPCE(p, X.NAME_offset, int(1), int(2))   # by a method
    @test xy(p) == (8, 6)
    q = X.getPCE(p, X.NAME_plus, point(1, 1))
    @test xy(q) == (9, 7)
    @test xy(p) == (8, 6)
    @test current() === nothing

    ch = X.newObject(GD.ClassChain)
    @test X.sendPCE(ch, X.NAME_append, int(1))
    @test X.sendPCE(ch, X.NAME_append, p)
    @test X.getPCE(ch, X.NAME_size) == int(2)
    @test X.getPCE(ch, X.NAME_nth1, name("2")) == p
    @test X.getPCE(ch, X.NAME_nth1, int(3)) === nothing

    # the same without the search for a named argument and the frame
    @test X.qadGetv(ch, X.NAME_nth1, 1, X.PceAny[int(1)]) == int(1)
    @test X.qadGetv(ch, X.NAME_size, 0, X.PceAny[]) == int(2)
    @test X.qadSendv(ch, X.NAME_append, 1, X.PceAny[int(5)])
    @test X.getPCE(ch, X.NAME_size) == int(3)
end

@testset "after the boot: named and missing arguments" begin
    p = point(3, 4)
    named(n, v) = X.newObject(GD.ClassBinding, name(n), int(v))
    @test X.sendPCE(p, X.NAME_initialise, named("y", 9))    # x is @default: 0
    @test xy(p) == (0, 9)
    @test X.sendPCE(p, X.NAME_initialise, named("y", 1), named("x", 2))
    @test xy(p) == (2, 1)
    @test X.sendPCE(p, X.NAME_initialise)
    @test xy(p) == (0, 0)
end

@testset "after the boot: goals that fail" begin
    p = point(3, 4)
    @test !X.sendPCE(p, X.NAME_x, name("seven"))            # PCE_ERR_ARGTYPE
    @test !X.sendPCE(p, X.NAME_x, int(1), int(2))           # PCE_ERR_TOO_MANY_ARGS
    @test !X.sendPCE(p, X.NAME_x)                           # PCE_ERR_MISSING_ARGUMENT
    @test !X.sendPCE(p, name("no_such_method"), int(1))     # PCE_ERR_NO_BEHAVIOUR
    @test X.getPCE(p, name("no_such_method")) === nothing
    @test xy(p) == (3, 4)
    @test current() === nothing

    # the goal itself: which error, and that nothing is left on the stack
    function goal(flags, sel)
        g = X.pce_goal()
        g.flags = flags
        g.receiver = p
        g.selector = sel
        return g
    end
    g = goal(X.PCE_GF_SEND, X.NAME_x)
    @test X.pceResolveImplementation(g)
    @test g.argc == 1
    @test g.types == [GD.TypeInt]
    X.pceInitArgumentsGoal(g)
    @test !X.pcePushArgument(g, name("seven"))
    @test (g.errcode, g.errc1) == (X.PCE_ERR_ARGTYPE, X.instance(name("seven")))
    X.pceFreeGoal(g)

    g = goal(X.PCE_GF_SEND, X.NAME_initialise)
    @test X.pceResolveImplementation(g)
    X.pceInitArgumentsGoal(g)
    type = Ref{Union{Nothing, X.PceType}}(nothing)
    ai = Ref{Int}(0)
    @test X.pceGetArgumentTypeGoal(g, nothing, type, ai)
    @test (ai[], g.argn) == (0, 1)
    @test X.pceGetArgumentTypeGoal(g, name("x"), type, ai)
    @test (ai[], g.argn) == (0, -1)
    @test !X.pceGetArgumentTypeGoal(g, nothing, type, ai)
    @test g.errcode == X.PCE_ERR_ANONARG_AFTER_NAMED
    X.pceFreeGoal(g)
    @test current() === nothing
end

@testset "after the boot: the implementation of a message" begin
    p = point(3, 4)
    receiver = Ref{X.PceAny}(nothing)
    impl = X.resolveSendMethodObject(p, nothing, X.NAME_x, receiver)
    @test X.instanceOfObject(impl, GD.ClassObjOfVariable)
    @test receiver[] == p
    impl = X.resolveGetMethodObject(p, nothing, X.NAME_plus, receiver)
    @test X.instanceOfObject(impl, GD.ClassGetMethod)
    @test X.resolveSendMethodObject(p, nothing, name("no_such_method"), receiver) ===
        nothing
end

# S13XJET: three calls that had no method. The answers are swipl-devel's (11.1.0 af9e2e7e, asked with xpce).
@testset "a function object with further arguments, a method with and without a value" begin
    # send(O, send_method, send_method(say, vector(name, 'any ...'), and)), send(O, say, a, b, c): true
    o = X.newObject(GD.ClassObject)
    types = X.newObject(GD.ClassVector, name("name"), name("any ..."))
    say = X.newObject(GD.ClassSendMethod, name("say"), types, X.newObject(GD.ClassAnd))
    @test X.sendPCE(o, X.NAME_sendMethod, say)
    @test X.sendPCE(o, name("say"), name("a"), name("b"), name("c"))
    # send(O, get_method, get_method(first, any, vector(name, 'any ...'), @arg1)), get(O, first, a, b, c, W): W = a
    first_ = X.newObject(GD.ClassGetMethod, name("first"), name("any"), types, GD.ARG[1])
    @test X.sendPCE(o, X.NAME_getMethod, first_)
    @test X.getPCE(o, name("first"), name("a"), name("b"), name("c")) == name("a")
end

@testset "a directory is made and a file copied: the octal modes" begin
    mktempdir() do dir
        # send(directory(S), make): the directory exists
        d = X.newObject(GD.ClassDirectory, name(joinpath(dir, "sub")))
        @test X.sendPCE(d, X.NAME_make)
        @test isdir(joinpath(dir, "sub"))
        # send(file(B), copy, file(A)): B has A's text; send(file(A), backup): A~ exists
        write(joinpath(dir, "a"), "text")
        from = X.newObject(GD.ClassFile, name(joinpath(dir, "a")))
        to = X.newObject(GD.ClassFile, name(joinpath(dir, "b")))
        @test X.sendPCE(to, X.NAME_copy, from)
        @test read(joinpath(dir, "b"), String) == "text"
        @test X.sendPCE(from, X.NAME_backup)
        @test read(joinpath(dir, "a~"), String) == "text"
    end
end

@testset "a saved chain keeps the hyper between two of its points" begin
    mktempdir() do dir
        # hyper(P, Q, one, two), send(chain(P, Q), save_in_file, F), get(file(F), object, C): P'<-hypered(one) is Q'
        c = X.newObject(GD.ClassChain)
        p, q = point(1, 2), point(3, 4)
        @test X.sendPCE(c, X.NAME_append, p) && X.sendPCE(c, X.NAME_append, q)
        X.newObject(GD.ClassHyper, p, q, name("one"), name("two"))
        saved = name(joinpath(dir, "saved"))
        @test X.sendPCE(c, X.NAME_saveInFile, saved)
        loaded = X.getPCE(X.newObject(GD.ClassFile, saved), X.NAME_object)
        p2, q2 = X.getPCE(loaded, X.NAME_head), X.getPCE(loaded, X.NAME_tail)
        @test X.getPCE(p2, X.NAME_hypered, name("one")) == q2
        @test xy(p2) == (1, 2)
    end
end
