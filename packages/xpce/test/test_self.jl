# ORIGINAL: S13X00B's test of class pce (packages/xpce/src/ker/self.c) as far as it goes without a started xpce; the rest is in
# test_self_boot.jl. The rows of getVersionPce and wsVersionPart and the text of the class variable are the answers of upstream's own C
# at 8d0882112972, cut out of self.c and compiled with gcc (the evidence of the step). xpce objects hold no terms, so there is no term
# type to choose.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

"The built-in names in the table, so that CtoName finds them; `name` adds one."
function name(s::String)
    n = X.Name(X.alloc(X.structsize(X.Name)))
    X.initHeaderObj(n, X.GD.ClassName)
    n.data = X.PceString(ncodeunits(s), false, false, 0, Vector{UInt8}(codeunits(s)))
    (old = X.getLookupName(nothing, n)) === nothing || return old
    X.registerName(n)
    return n
end
function start()
    X.pceInitAlloc()
    X.GD.ClassName = X.Class(X.alloc(X.structsize(X.Class)))
    X.initNamesPass1()
    X.S_name.buckets = X.nextBucketSize_name(2048)
    X.S_name.name_table = Vector{Union{Nothing, X.Name}}(nothing, X.S_name.buckets)
    for n in X.builtin_names
        X.initHeaderObj(n, X.GD.ClassName)
        X.registerName(n)
    end
    return X.Pce(X.alloc(X.structsize(X.Pce)))
end
const pce = start()

@testset "getVersionPce" begin
    @test X.PCE_VERSION == "10.0.0"
    rows = [
        ("10.0.0", "10.0.0", 100000),
        ("10.0.3-5", "10.0.3", 100003),
        ("7.1", "7.1", -1),
        ("10.0.", "10.0", -1),
        ("x1", "", -1),
        ("10.0.3.4", "10.0.3", 100003),
        ("1..2", "1..2", -1),
        ("12", "12", -1),
        ("1.2.x", "1.2", -1)
    ]
    for (version, short, number) in rows
        pce.version = name(version)
        want = name(short)
        @test X.getVersionPce(pce, X.NAME_name) == want
        @test X.getVersionPce(pce, X.NAME_number) == X.toInt(number)
        @test X.getVersionPce(pce, X.NAME_string) == pce.version
        @test X.getVersionPce(pce, X.DEFAULT) == pce.version
    end
end

@testset "wsVersionPart" begin
    for (v, major, minor, patch) in [(30204, 3, 2, 4), (12003, 1, 20, 3), (7, 0, 0, 7)]
        pce.window_system_version = X.toInt(v)
        @test X.wsVersionPart(pce, 10000) == X.toInt(major)
        @test X.wsVersionPart(pce, 100) == X.toInt(minor)
        @test X.wsVersionPart(pce, 1) == X.toInt(patch)
    end
    pce.window_system_version = X.NIL
    @test [X.wsVersionPart(pce, d) for d in (10000, 100, 1)] == fill(X.toInt(0), 3)
end

@testset "limits, statistics" begin
    @test X.valInt(X.getMaxIntegerPce(pce)) == 2^51
    @test X.valInt(X.getMinIntegerPce(pce)) == -2^51

    n = X.valInt(X.getCoreUsagePce(pce))
    X.alloc(56)
    @test X.valInt(X.getCoreUsagePce(pce)) == n + 56
    X.S_alloc.wastedbytes = 12
    @test X.getWastedCorePce(pce) == X.toInt(12)
    X.S_alloc.wastedbytes = 0
    X.GD.deferredUnalloced = 3
    @test X.getDeferredUnallocedPce(pce) == X.toInt(3)
    X.GD.deferredUnalloced = 0

    if !Sys.iswindows()
        @test X.getFileDesCount() == @ccall getdtablesize()::Cint
        before = X.valInt(X.getFdPce(pce))
        @test 0 < before < X.getFileDesCount()
        open(@__FILE__) do _
            @test X.valInt(X.getFdPce(pce)) == before - 1
        end

        # ticks of the clock divided by 60, as a float
        ticks() = (t=zeros(Clong, 4); @ccall times(t::Ptr{Clong})::Clong; t)
        parts = [
            (X.NAME_user, t -> t[1]),
            (X.NAME_system, t -> t[2]),
            (X.DEFAULT, t -> t[1] + t[2])
        ]
        for (which, part) in parts
            low = part(ticks())
            f = X.valNum(X.getCpuTimePce(pce, which))
            high = part(ticks())
            @test Float32(low / 60) <= f <= Float32(high / 60)
            @test which == X.NAME_system || f > 0
        end
    end
end

@testset "goal depth" begin
    saved = X.TheThreadData().max_goal_depth
    @test X.maxGoalDepthPce(pce, X.toInt(7)) === true
    @test X.getMaxGoalDepthPce(pce) == X.toInt(7)
    @test X.maxGoalDepthPce(pce, X.NIL) === true
    @test X.TheThreadData().max_goal_depth == X.NO_MAX_GOAL_DEPTH
    @test X.isNil(X.getMaxGoalDepthPce(pce))
    X.maxGoalDepthPce(pce, X.toInt(7))
    X.maxGoalDepthPce(pce, X.DEFAULT)
    @test X.isNil(X.getMaxGoalDepthPce(pce))
    X.TheThreadData().max_goal_depth = saved
end

@testset "the environment" begin
    @test X.vareq("PCEHOME", "PCEHOME") && !X.vareq("PCEHOM", "PCEHOME")
    @test X.vareq("pcehome", "PCEHOME") == Sys.iswindows()
    withenv("S13X00B" => "chain", "S13X00B_NOT" => nothing) do
        @test X.getEnvironmentVariablePce(pce, name("S13X00B")) == X.NAME_chain
        @test X.getEnvironmentVariablePce(pce, name("S13X00B_NOT")) === nothing
    end
    @test X.getPidPce(pce) == X.toInt(getpid())
    # <-hostname, and the other fields of <-user_info, make new names: test_self_boot.jl

    if !Sys.iswindows()
        uid = @ccall getuid()::Cuint
        me = Libc.getpwuid(uid)
        user = name(me.username)
        for who in (X.DEFAULT, user)
            @test X.getUserInfoPce(pce, X.NAME_name, who) == user
            @test X.getUserInfoPce(pce, X.NAME_userId, who) == X.toInt(uid)
            @test X.getUserInfoPce(pce, X.NAME_groupId, who) == X.toInt(me.gid)
        end
        @test X.getUserInfoPce(pce, X.NAME_name, name("s13x00b no such user")) === nothing
        @test X.getUserInfoPce(pce, X.NAME_chain, user) === nothing
    end
end

@testset "constants and simple methods" begin
    @test X.failPce(pce) === false
    @test X.succeedPce(pce) === true
    @test X.getIsRuntimeSystemPce(pce) == X.OFF
    saved = X.GD.XPCE_mt
    X.GD.XPCE_mt = true
    @test X.getMultiThreadingPce(pce) == X.ON
    X.GD.XPCE_mt = false
    @test X.getMultiThreadingPce(pce) == X.OFF
    X.GD.XPCE_mt = saved
    @test X.getObjectFromReferencePce(pce, X.toInt(1)) === nothing

    X.S_alloc.allocBase = typemax(UInt)
    X.protectConstant(X.ON)
    o = X.instance(X.ON)
    @test o.flags == X.F_PROTECTED | X.OBJ_MAGIC
    @test X.S_alloc.allocBase == o.address
    @test X.objectAt(o.address) === o
end

@testset "class declaration" begin
    d = X.pce_decls
    # upstream's 34 send methods (self.c send_pce[])
    @test (d.nvar, d.nsend, d.nget, d.nclassvars, d.term_arity) == (18, 34, 27, 1, 1)
    @test d.term_names == [X.NAME_version]
    # the instance variables are the fields of `struct pce`, in its order
    fields = [
        "debugging", "trap_errors", "last_error", "catched_errors", "catch_error_signals",
        "exit_messages", "exception_handlers", "home", "defaults", "user_defaults",
        "application_data", "version", "machine", "operating_system", "window_system",
        "window_system_version", "window_system_driver", "features"
    ]
    @test [X.strName(v.name) for v in d.variables] == fields
    @test collect(String.(propertynames(pce))) == fields
    @test [v.flags for v in d.variables] ==
        [9, 9, 3, 1, 9, 1, 1, 2, 3, 3, 3, 0, 1, 1, 1, 1, 1, 1]
    @test [i for (i, v) in enumerate(d.variables) if v.context !== nothing] == [1, 2, 5]

    # every row's number of types is its arity
    for r in [d.send_methods; d.get_methods]
        n = if r.types === nothing
            0
        elseif r.types isa String
            1
        else
            length(r.types)
        end
        @test r.arity == n
    end
    @test [X.strName(r.name) for r in d.send_methods][[1, 2, 13, 14, 15, 29, 30, 34]] == [
        "initialise", "syntax", "debugging_subject", "crash", "catch_error", "write_ln",
        "writeln",
        "load_defaults"
    ]
    @test d.send_methods[29].function.f === d.send_methods[30].function.f === X.writeLnPcev
    @test [X.strName(r.name) for r in d.get_methods][[1, 2, 13, 26, 27]] ==
        ["home", "convert", "object_from_reference", "version", "multi_threading"]
    @test d.get_methods[27].summary === nothing

    if !Sys.iswindows()
        text = d.class_variables[1].value
        @test ncodeunits(text) == 512
        sum = foldl((s, b) -> (s * 31 + b) % 1000000007, codeunits(text); init=0)
        @test sum == 309071298
    end
end
