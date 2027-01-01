# ORIGINAL: S13X00B's test of what class pce and class name do in a started xpce (packages/xpce/src/ker/self.c, name.c). It calls
# pceInitialise, so it needs every file of the port and SDL3; test_self.jl and test_name.jl do not. The expected values are worked out
# from the C. xpce objects hold no terms, so there is no term type to choose.
using Libdl
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
const GD = XPCE.GD

code(class) = X.Code(X.newObject(class))
new_name(s) = X.CtoName(s)
# <-mclock is SDL's clock; without the library a stand-in
Libdl.dlopen(X.libSDL3; throw_error=false) === nothing &&
    @eval X SDL_GetTicks() = time_ns() ÷ 1000000

@testset "pceInitialise" begin
    @test X.pceInitialise(0, nothing, nothing, 1, ["s13x00b"]) === true
    @test GD.XPCE_initialised && !GD.inBoot
    @test GD.PCEargc == 1 && GD.PCEargv == ["s13x00b"]
    @test X.S_name.builtins == length(X.builtin_names)

    p = GD.PCE
    @test X.pceInitialise(0, nothing, nothing, 0, String[]) === true      # done once
    @test GD.PCE == p && GD.PCEargc == 1
    @test X.classOfObject(p) == GD.ClassPce && X.isProtectedObj(p)
    @test X.findGlobal(X.NAME_pce) == p

    # there is one @pce
    X.catchErrorPce(p, X.NAME_cannotCreateInstances)
    second = X.Pce(X.alloc(X.structsize(X.Pce)))
    X.initHeaderObj(second, GD.ClassPce)
    @test X.initialisePce(second) === false
    @test GD.PCE == p
    X.catchPopPce(p)

    for o in (X.NIL, X.DEFAULT, X.instance(X.ON), X.instance(X.OFF))
        @test X.isAddress(o) && X.isProtectedObj(o)
    end

    # name, super class, size in bytes of the boot classes
    boot = [
        (GD.ClassChain, X.NAME_chain, GD.ClassObject, X.Chain),
        (GD.ClassProgramObject, X.NAME_programObject, GD.ClassObject, X.ProgramObject),
        (GD.ClassType, X.NAME_type, GD.ClassProgramObject, X.PceType),
        (GD.ClassSourceLocation, X.NAME_sourceLocation, GD.ClassObject, X.SourceLocation),
        (GD.ClassVector, X.NAME_vector, GD.ClassObject, X.PceVector),
        (GD.ClassHashTable, X.NAME_hashTable, GD.ClassObject, X.HashTable),
        (GD.ClassBehaviour, X.NAME_behaviour, GD.ClassProgramObject, X.Behaviour),
        (GD.ClassMethod, X.NAME_method, GD.ClassBehaviour, X.PceMethod),
        (GD.ClassSendMethod, X.NAME_sendMethod, GD.ClassMethod, X.SendMethod),
        (GD.ClassGetMethod, X.NAME_getMethod, GD.ClassMethod, X.GetMethod),
        (GD.ClassCharArray, X.NAME_charArray, GD.ClassObject, X.CharArray),
        (GD.ClassName, X.NAME_name, GD.ClassCharArray, X.Name),
        (GD.ClassString, X.NAME_string, GD.ClassCharArray, X.StringObj),
        (GD.ClassTuple, X.NAME_tuple, GD.ClassObject, X.PceTuple)
    ]
    for (class, name, super, T) in boot
        @test class.name == name
        @test class.super_class == super
        @test class.instance_size == X.toInt(X.structsize(T))
        @test class.realised == X.ON
    end

    @test X.strName(GD.name_procent_s) == "%s"
    @test X.strName(GD.name_cxx) == "C++"
    @test X.strName(GD.name_nil) == "[]"
    @test X.strName(GD.name_space) == " "
    for (table, name) in [
        (GD.ObjectConstraintTable, X.NAME_objectConstraintTable),
        (GD.ObjectAttributeTable, X.NAME_objectAttributeTable),
        (GD.ObjectSendMethodTable, X.NAME_objectSendMethodTable),
        (GD.ObjectGetMethodTable, X.NAME_objectGetMethodTable),
        (GD.ObjectRecogniserTable, X.NAME_objectRecogniserTable),
        (GD.ObjectHyperTable, X.NAME_objectHyperTable)
    ]
        @test X.findGlobal(name) == table && table.refer == X.NAME_value
    end
end

@testset "names the system gives" begin
    p = GD.PCE
    @test X.getHostnamePce(p) == new_name(gethostname())
    if !Sys.iswindows()
        me = Libc.getpwuid(@ccall getuid()::Cuint)
        for who in (X.DEFAULT, new_name(me.username))
            @test X.getUserInfoPce(p, X.NAME_gecos, who) == new_name(me.gecos)
            @test X.getUserInfoPce(p, X.NAME_home, who) == new_name(me.homedir)
            @test X.getUserInfoPce(p, X.NAME_shell, who) == new_name(me.shell)
        end
    end
end

@testset "@pce" begin
    p = GD.PCE
    @test X.strName(X.getPCE(p, X.NAME_version)) == "10.0.0"
    @test X.strName(p.machine) == X.PCE_MACHINE
    @test X.strName(p.operating_system) == X.PCE_OS
    @test p.window_system == X.NAME_sdl
    @test p.trap_errors == X.ON
    @test X.hasFeaturePce(p, X.NAME_process) && X.hasFeaturePce(p, X.NAME_socket)
    @test !X.hasFeaturePce(p, X.NAME_chain)
    @test X.featurePce(p, X.NAME_chain)
    @test X.hasFeaturePce(p, X.NAME_chain)

    X.setAppDataPce(p, "/tmp/s13x00b")
    @test X.strName(X.Directory(p.application_data).path) == "/tmp/s13x00b"

    @test X.count_subclasses(GD.ClassTuple) == X.ONE
    # itself, send_method and get_method
    @test X.count_subclasses(GD.ClassMethod) == X.toInt(3)
end

@testset "home" begin
    p = GD.PCE
    withenv("PCEHOME" => "/tmp/s13x00b_home") do
        X.sendPCE(p, X.NAME_home, X.DEFAULT)
        @test X.strName(X.getHomePce(p)) == "/tmp/s13x00b_home"
        # kept from now on
        ENV["PCEHOME"] = "/tmp/other"
        @test X.strName(X.getHomePce(p)) == "/tmp/s13x00b_home"
    end
    withenv("PCEHOME" => nothing) do
        X.sendPCE(p, X.NAME_home, X.DEFAULT)
        @test X.strName(X.getHomePce(p)) == "/usr/local/lib/xpce"
        # getenv fails: the object answers
        @test X.strName(X.getEnvironmentVariablePce(p, new_name("PCEHOME"))) ==
            "/usr/local/lib/xpce"
    end
end

@testset "errors expected by code" begin
    p = GD.PCE
    a, b = new_name("s13x00b_a"), new_name("s13x00b_b")
    @test !X.catchedErrorPce(p, a)
    p.last_error = X.NAME_chain
    @test X.catchErrorPce(p, a)
    @test X.isNil(p.last_error)
    @test X.catchedErrorPce(p, a) && !X.catchedErrorPce(p, b)
    @test X.catchErrorPce(p, X.newObject(GD.ClassChain, b))
    @test X.catchedErrorPce(p, a) && X.catchedErrorPce(p, b)
    @test X.catchPopPce(p)
    @test !X.catchedErrorPce(p, b)
    @test X.catchErrorPce(p, X.DEFAULT)
    @test X.catchedErrorPce(p, b)
    @test X.catchPopPce(p) && X.catchPopPce(p)
    @test !X.catchedErrorPce(p, a)
end

@testset "debugging, exceptions" begin
    p = GD.PCE
    s = new_name("s13x00b_subject")
    @test !X.debuggingSubjectPce(p, s)
    @test X.debugSubjectPce(p, s)
    @test GD.PCEdebugging && X.debuggingSubjectPce(p, s)
    @test X.debuggingPce(p, X.OFF)
    @test !GD.PCEdebugging && !X.debuggingSubjectPce(p, s)
    @test X.debuggingPce(p, X.ON) && X.debuggingSubjectPce(p, s)
    @test X.nodebugSubjectPce(p, s) && !X.debuggingSubjectPce(p, s)
    X.debuggingPce(p, X.OFF)
    @test X.trapErrorsPce(p, X.OFF) && p.trap_errors == X.OFF
    X.trapErrorsPce(p, X.ON)

    @test !X.exceptionPce(p, s, X.ONE)
    X.valueSheet(p.exception_handlers, s, code(GD.ClassAnd))    # an empty `and' succeeds
    @test X.exceptionPce(p, s, X.ONE)
    X.valueSheet(p.exception_handlers, s, code(GD.ClassOr))     # an empty `or' fails
    @test !X.exceptionPce(p, s, X.ONE)
end

@testset "objects, classes, references" begin
    p = GD.PCE
    pt = X.getInstancePcev(p, GD.ClassPoint, 2, X.PceAny[X.toInt(3), X.toInt(4)])
    @test X.Point(pt).x == X.toInt(3) && X.Point(pt).y == X.toInt(4)
    @test X.getConvertPce(p, new_name("5"), GD.TypeInt) == X.toInt(5)

    old, new = new_name("s13x00b_old"), new_name("s13x00b_new")
    X.newAssoc(old, pt)
    @test X.getObjectFromReferencePce(p, old) == pt
    @test X.renameReferencePce(p, old, new)
    @test X.getObjectFromReferencePce(p, new) == pt
    @test X.getObjectFromReferencePce(p, old) === nothing

    name, msg = new_name("s13x00b_class"), code(GD.ClassAnd)
    # the answers upstream gives, self.c:1076
    @test X.defineClassPce(p, name, X.NAME_point, X.DEFAULT, msg)
    @test X.getMemberHashTable(GD.classTable, name) === nothing
    class = X.Class(
        X.defineClass(name, X.NAME_point, X.DEFAULT, X.SendFunc(X.makeClassUsingCode))
    )
    class.make_class_message = msg
    @test X.defineClassPce(p, name, X.NAME_point, X.DEFAULT, msg)           # realised is @off now: it exists
    @test class.super_class == GD.ClassPoint && class.make_class_message == msg
    @test X.makeClassUsingCode(class)
    @test !X.makeClassUsingCode(GD.ClassPoint)

    c = X.getUnresolvedTypesPce(p).head
    while X.notNil(c)
        @test X.PceType(c.value).kind == X.NAME_class
        c = c.next
    end

    text = X.getDatePce(p)
    @test text.data.s_size == 24
    @test X.valInt(X.getMclockPce(p)) >= 0
end

@testset "names" begin
    p = GD.PCE
    count = X.S_name.names
    n = new_name("s13x00b fresh")
    @test X.S_name.names == count + 1
    @test X.isName(n) && X.isProtectedObj(n) && X.classOfObject(n) == GD.ClassName
    @test new_name("s13x00b fresh") == n && X.S_name.names == count + 1
    @test X.getConvertName(X.NIL, X.CtoString("s13x00b fresh")) == n
    X.checkNames(false)

    @test X.strName(X.getDeleteSuffixName(new_name("main.c"), new_name(".c"))) == "main"
    @test X.getDeleteSuffixName(new_name("main.c"), new_name(".h")) === nothing

    @test X.forNamePce(p, code(GD.ClassAnd))
    @test !X.forNamePce(p, code(GD.ClassOr))

    m = new_name("s13x00b_to_upper")
    @test X.syntaxName(m, X.NAME_uppercase, X.toInt(Int('-')))
    @test X.strName(m) == "S13X00B-TO-UPPER"
    @test new_name("S13X00B-TO-UPPER") == m
    k = new_name("s13x00b_keep")
    @test X.syntaxName(k, X.NAME_uppercase, X.DEFAULT)
    @test X.strName(k) == "S13X00B_KEEP"
end

@testset "bench, reset, exit messages" begin
    p = GD.PCE
    msg = X.newObject(GD.ClassMessage, p, X.NAME_feature, new_name("s13x00b_bench"))
    size() = X.valInt(p.features.size)
    rows = [
        (X.NAME_forward, 3), (X.NAME_execute, 3), (X.NAME_send, 3), (X.NAME_qad, 3),
        (X.NAME_chain, 0)
    ]
    for (how, calls) in rows
        n = size()
        @test X.benchPce(p, msg, X.toInt(3), how)
        @test size() == n + calls
    end

    GD.changedLevel = 4
    X.catchErrorPce(p, X.DEFAULT)
    X.debuggingPce(p, X.ON)
    @test X.resetPce(p)
    @test GD.changedLevel == 0 && !GD.PCEdebugging && p.catched_errors.size == X.ZERO

    n = size()
    @test X.exitMessagePce(p, X.newObject(GD.ClassMessage, p, X.NAME_feature, X.Arg(1)))
    X.callExitMessagesPce(17, p)
    @test size() == n + 1 && X.hasFeaturePce(p, X.toInt(17))
    X.callExitMessagesPce(18, p)            # only the first call runs them
    @test size() == n + 1
end

# last: it changes the names of the whole system
@testset "syntaxPce" begin
    p = GD.PCE
    flags = X.char_flags
    # The expectation is read from C, not compared with a live swipl+xpce. self.c:932 `TRY(forNamePce(pce, msg))` sends ->syntax to every name;
    # name.c:413 `if ( (existing = getLookupName(classOfObject(n), val)) )`, and an existing name that is not `n` is nameAlreadyExists
    # (name.c:414-415). "tab" and "TAB" are both names of xpce (find_names.c:152-154 keeps a name of capitals as it is), so converting "tab"
    # fails, forNamePce() ends there and nothing of self.c:936-939 is done.
    @test X.strName(X.NAME_tab) == "tab" && X.strName(X.NAME_TAB) == "TAB"
    X.catchErrorPce(p, X.NAME_nameAlreadyExists)
    @test !X.syntaxPce(p, X.NAME_uppercase, X.toInt(Int('-')))
    @test p.last_error == X.NAME_nameAlreadyExists
    X.catchPopPce(p)
    @test !GD.syntax.uppercase && GD.syntax.word_separator == Int('_')
    # one name; the conversion above may have been there before
    @test X.syntaxName(X.NAME_trapErrors, X.NAME_uppercase, X.toInt(Int('-')))
    @test X.strName(X.NAME_trapErrors) == "TRAP-ERRORS"
    GD.syntax.uppercase, GD.syntax.word_separator = true, Int('-')          # what self.c:936-939 would set
    @test X.CtoKeyword("trap_errors") == X.NAME_trapErrors
end

# The test above stops at the clash of "tab" and "TAB", as C does. With no name to convert ->syntax gets to its last lines.
@testset "syntaxPce moves the word separator (self.c:936-939)" begin
    p = GD.PCE
    flags = X.char_flags
    saved = (GD.syntax.word_separator, GD.syntax.uppercase, flags[Int('_') + 1],
        flags[Int('-') + 1], X.S_name.name_table)
    GD.syntax.word_separator, GD.syntax.uppercase = Int('_'), false
    flags[Int('_') + 1], flags[Int('-') + 1] = X.WS, X.PU
    X.S_name.name_table = fill!(similar(saved[5]), nothing)
    done = X.syntaxPce(p, X.NAME_uppercase, X.toInt(Int('-')))
    X.S_name.name_table = saved[5]
    @test done
    @test flags[Int('_') + 1] == X.PU && flags[Int('-') + 1] == X.WS
    @test GD.syntax.word_separator == Int('-') && GD.syntax.uppercase
    GD.syntax.word_separator, GD.syntax.uppercase = saved[1], saved[2]
    flags[Int('_') + 1], flags[Int('-') + 1] = saved[3], saved[4]
end
