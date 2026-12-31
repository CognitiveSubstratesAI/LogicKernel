# ORIGINAL: class host (packages/xpce/src/itf/host.c). The host's functions are notes of their calls; the expected values are read from
# host.c, whose lines are named.
include("booted_streams.jl")

const CALLS = Any[]
"What the host's functions answer, and the error they leave in @pce (`nothing`: none)."
const ANSWER = Ref{Any}(false)
const ERROR = Ref{Any}(nothing)
value(a) = X.isInteger(a) ? X.valInt(a) : a
code_refs(a) = X.isObject(a) ? X.codeRefsObject(a) : nothing
function called(kind)
    return function (h, selector, argc, argv)
        push!(
            CALLS,
            (
                kind,
                h,
                str(selector),
                [value(a) for a in argv[1:argc]],
                [code_refs(a) for a in argv[1:argc]]
            )
        )
        ERROR[] === nothing || X.@assign X.GD.PCE last_error ERROR[]
        return ANSWER[]
    end
end
X.GD.TheCallbackFunctions.hostSend = called(:send)
X.GD.TheCallbackFunctions.hostGet = called(:get)

host() = kept(X.Host(new(:ClassHost, name("s13x38"))))
point() = kept(X.Point(new(:ClassPoint, int(1), int(2))))
queued(h) = X.valInt(h.messages.size)

@testset "a new host (host.c:40-48)" begin
    h = host()
    @test h.system == name("s13x38") && h.callBack == X.ON && h.language == X.NAME_prolog
    @test X.instanceOfObject(h.messages, X.GD.ClassChain) && queued(h) == 0
end

@testset "@host (host.c:211-236)" begin
    @test X.HostObject() == X.GD.HOST && X.findGlobal(X.NAME_host) == X.GD.HOST
    @test X.GD.HOST.system == X.NAME_unknown && X.isProtectedObj(X.GD.HOST)
    @test X.GD.ClassHost.saveStyle == X.NAME_external
end

@testset "->call and <-call (host.c:51-86)" begin
    h, p = host(), point()
    for (call, kind, answer) in ((X.callHostv, :send, true), (X.getCallHostv, :get, p))
        empty!(CALLS)
        ANSWER[] = answer
        @test call(h, name("go"), 2, X.PceAny[int(7), p]) == answer
        # a code reference on every object while the host runs, none after it
        @test CALLS == [(kind, h, "go", [7, p], [nothing, 1])]
        @test X.codeRefsObject(p) == 0
    end
    ANSWER[] = false
    @test X.callHostv(h, name("go"), 0, X.PceAny[]) === false
    ANSWER[] = nothing
    @test X.getCallHostv(h, name("go"), 0, X.PceAny[]) === nothing
    # only the first argc arguments count
    empty!(CALLS)
    @test X.getCallHostv(h, name("go"), 1, X.PceAny[p, int(3)]) === nothing
    @test CALLS[1][4] == [p]
end

@testset "an argument the host frees keeps its code reference (host.c:63, 82)" begin
    for (call, field, no) in
        ((X.callHostv, :hostSend, false), (X.getCallHostv, :hostGet, nothing))
        f = getproperty(X.GD.TheCallbackFunctions, field)
        setproperty!(
            X.GD.TheCallbackFunctions,
            field,
            (h, s, argc, argv) -> (X.freeObject(argv[1]); no)
        )
        p = point()
        @test call(host(), name("go"), 1, X.PceAny[p]) === no
        @test X.isFreedObj(p) && X.codeRefsObject(p) == 1
        setproperty!(X.GD.TheCallbackFunctions, field, f)
    end
end

@testset "a method no class has goes to the host (host.c:89-126)" begin
    h, p = host(), point()
    empty!(CALLS)
    ANSWER[] = true
    @test X.sendPCE(h, name("s13x38_do"), int(1), p) === true
    ANSWER[] = int(42)
    @test X.valInt(X.getPCE(h, name("s13x38_ask"), int(2))) == 42
    @test [c[[1, 2, 3, 4]] for c in CALLS] ==
        [(:send, h, "s13x38_do", [1, p]), (:get, h, "s13x38_ask", [2])]

    # last_error no_behaviour is taken away when the host fails, no other error and no success is
    for (call, no, yes) in
        ((X.catchAllHostv, false, true), (X.getCatchAllHostv, nothing, p))
        for (error, answer, after) in (
            (X.NAME_noBehaviour, no, X.NIL), (X.NAME_openFile, no, X.NAME_openFile),
            (X.NAME_noBehaviour, yes, X.NAME_noBehaviour)
        )
            ERROR[], ANSWER[] = error, answer
            @test call(h, name("go"), 0, X.PceAny[]) == answer
            @test X.GD.PCE.last_error == after
        end
    end
    ERROR[] = nothing
end

# what dispatching does while getMessageHost waits: a message comes in
const WAITING = Ref{Any}(nothing)
const DISPATCHED = Ref(0)
standin(
    :dispatchDisplayManager,
    function (dm, fd, timeout)
        DISPATCHED[] += 1
        @test X.isDefault(fd) && X.isDefault(timeout)
        DISPATCHED[] == 2 && X.catchAllHostv(WAITING[], name("late"), 1, X.PceAny[int(5)])
        return true
    end
)

@testset "without call-back messages wait in a queue (host.c:99-108, 116-119, 129-152)" begin
    h, p = host(), point()
    X.@assign h callBack X.OFF
    empty!(CALLS)
    @test X.catchAllHostv(h, name("later"), 2, X.PceAny[int(7), p]) === true
    @test isempty(CALLS) && queued(h) == 1
    @test caught(
        () -> X.getCatchAllHostv(h, name("ask"), 0, X.PceAny[]), X.NAME_noCallBack
    ) == (nothing, X.NAME_noCallBack)
    @test isempty(CALLS)

    msg = X.getMessageHost(h)
    @test msg.receiver == h && msg.selector == name("later") && X.valInt(msg.arg_count) == 2
    @test [value(X.getArgMessage(msg, int(i))) for i in 3:4] == [7, p]
    @test queued(h) == 0 && h.callBack == X.OFF && DISPATCHED[] == 0
    @test X.codeRefsObject(msg) == 0 && X.onFlag(msg, X.F_ANSWER)

    # with an empty queue it dispatches until there is one; call-back is off meanwhile and as before after it
    X.@assign h callBack X.ON
    WAITING[] = h
    msg = X.getMessageHost(h)
    @test DISPATCHED[] == 2 && msg.selector == name("late") && value(msg.arguments) == 5
    @test h.callBack == X.ON && queued(h) == 0
end

@testset "the class table (host.c:160-218)" begin
    @test (length(X.var_host), length(X.send_host), length(X.get_host)) == (4, 3, 3) &&
        X.rc_host === nothing
    @test X.host_decls.term_arity == 1 && X.host_termnames == [X.NAME_system]
    @test X.T_sendCall_host == ["name|host_data", "unchecked ..."]
    @test X.T_name_any_XXX_host == ["name", "any|host_data ..."]
    @test X.T_name_unchecked_XXX_host == ["name", "unchecked ..."]
end
