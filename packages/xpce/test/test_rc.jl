# ORIGINAL: class resource (packages/xpce/src/itf/rc.c). The expected values are read from rc.c, whose lines are named.
include("booted_streams.jl")

const T = X.GD.TheCallbackFunctions
resource(args...) = kept(X.RC(new(:ClassRC, args...)))

@testset "a new resource (rc.c:38-53)" begin
    rc = resource(name("icon"))
    @test rc.name == name("icon") && X.isDefault(rc.rc_class) && X.isNil(rc.context)
    # the context is the host's; class host makes the object HOST (host.c:224), which rc.c:47 passes
    X.realiseClass(X.GD.ClassHost)
    asked = Any[]
    T.getHostContext = receiver -> (push!(asked, receiver); X.instance(X.NAME_user))
    rc = resource(name("icon"), name("image"))
    @test rc.rc_class == name("image") && rc.context == X.NAME_user && asked == [X.GD.HOST]
    T.getHostContext = nothing
end

@testset "<-convert (rc.c:56-59)" begin
    rc = X.getConvertRC(X.GD.ClassRC, name("icon"))
    @test X.classOfObject(rc) == X.GD.ClassRC && rc.name == name("icon") &&
        X.onFlag(rc, X.F_ANSWER)
end

@testset "->exists and ->access (rc.c:66-91)" begin
    rc = resource(name("icon"))
    opened = LK.IOSTREAM[]
    modes = String[]
    T.rc_open =
        (nm, class, mode) ->
            (push!(modes, mode); push!(opened, memory("icon")); opened[end])
    @test X.existsRC(rc) === true && modes == ["rbr"] && map(closed, opened) == [true]
    @test X.accessRC(rc, X.NAME_read) === true && map(closed, opened) == [true, true]
    for mode in (X.NAME_write, X.NAME_append, X.NAME_execute)
        @test X.accessRC(rc, mode) === false
    end
    @test length(modes) == 2

    # one that is not there: the error is caught, and catching ends
    T.rc_open = (nm, class, mode) -> nothing
    depth() = X.valInt(X.GD.PCE.catched_errors.size)
    before = depth()
    @test X.existsRC(rc) === false && X.GD.PCE.last_error == X.NAME_openFile &&
        depth() == before
    @test X.accessRC(rc, X.NAME_read) === false && length(opened) == 2
    T.rc_open = nothing
end

@testset "the class table (rc.c:97-151)" begin
    @test (length(X.var_rc), length(X.send_rc), length(X.get_rc)) == (3, 3, 1) &&
        X.rc_rc === nothing
    @test X.rc_decls.term_arity == 2 && X.rc_termnames == [X.NAME_name, X.NAME_class]
    @test X.T_initialise_rc == ["name=name", "class=[name]"]
end
