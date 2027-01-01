# ORIGINAL: S13X03's test of packages/xpce/src/ker/classvar.jl. No xpce runs beside this one, so every expected value is worked
# out from ker/classvar.c at 8d0882112972; the numbers in the comments are its lines. xpce's objects hold no terms.
#
# The first sets need only h/ and ker/classvar.jl; those named "after the boot" need all of xpce.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

"A record for the struct behind `T` in fresh memory, without a class."
fresh(::Type{T}) where {T} = T(X.instance(UInt(0), UInt(0), UInt(0x1000), X.slotcount(T)))
pcestring(s::String) =
    X.PceString(ncodeunits(s), false, false, 0, Vector{UInt8}(codeunits(s)))
"A name that is in no table."
function handname(s::String)
    n = fresh(X.Name)
    n.data = pcestring(s)
    return n
end
int(i) = X.toInt(i)

"A class with a name and a super-class, without the boot."
function handclass(name, super)
    c = fresh(X.Class)
    c.name = name
    c.super_class = super
    return c
end
line(s::String) = [Vector{UInt8}(codeunits(s)); 0x00]

@testset "class_match: 100 less the distance" begin
    # 1031: `ok` starts at 100 and loses one per level
    top = handclass(X.NAME_object, X.NIL)
    mid = handclass(X.NAME_visual, top)
    low = handclass(X.NAME_graphical, mid)
    @test X.class_match(low, X.NAME_graphical) == 100
    @test X.class_match(low, X.NAME_visual) == 99
    @test X.class_match(low, X.NAME_object) == 98
    @test X.class_match(mid, X.NAME_graphical) == 0
end

@testset "matchword: the word and white space after it" begin
    @test X.matchword(line("include foo\n"), 1, "include") == 8
    @test X.matchword(line("# include\tfoo\n"), 3, "include") == 10
    @test X.matchword(line("includes foo\n"), 1, "include") === nothing
    @test X.matchword(line("include"), 1, "include") === nothing        # NUL is no space
    @test X.matchword(line("inc foo\n"), 1, "include") === nothing
end

@testset "the characters of a field name are those of the C locale" begin
    @test all(c -> X.iscsym_classvar(UInt8(c)), "azAZ09_")
    @test !any(c -> X.iscsym_classvar(UInt8(c)), ".*: -")
    @test !X.iscsym_classvar(0xe9) && !X.isspace_classvar(0xa0)
    @test all(X.isspace_classvar, b" \t\n\v\f\r")
end

@testset "hasutf8" begin
    @test !X.hasutf8("plain")
    @test !X.hasutf8("")
    @test X.hasutf8("caf\u00e9")
end

@testset "the operators of the object parser and the declaration" begin
    @test length(X.operators) == 16
    @test (X.operators[14].name, X.operators[14].priority) == ("\\==", 700)
    @test count(o -> o.kind == X.NAME_fx, X.operators) == 2
    d = X.class_variable_decls
    @test (d.nvar, d.nsend, d.nget, d.nclassvars, d.term_arity) == (4, 2, 10, 0, 5)
end

# ── after the boot ──────────────────────────────────────────────────────────

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
const GD = X.GD
name(s::String) = X.CtoName(s)
"The text of a name or string."
text(x) = X.strName(x)

# itf/iostream.c Sopen_object() reads the file through a stream of the kernel
X.UNDER_KERNEL || @info "loaded without LogicKernel: the Defaults file is not tested"
X.UNDER_KERNEL && @testset "after the boot: a Defaults file" begin
    mktempdir() do dir
        sub = joinpath(dir, "sub")
        write(sub, "box.inc_x03: included\n")
        path = joinpath(dir, "Defaults")
        write(
            path,
            """
            ! a comment

            box.pen_x03: 3
            graphical.pen_x03:  4\t
            *.foo_x03: bar\\
             baz
            box.crlf_x03: v\r
            #include $sub
            box.bad_x03 ; 1
            """
        )
        file = X.newObject(GD.ClassFile, name(path), X.NAME_utf8)
        X.getDefault(GD.ClassBox, name("nothing_x03"), true)            # sets name_star
        @test X.loadDefaultsPce(GD.PCE, file)
        default(class, n, star) =
            (s = X.getDefault(class, name(n), star)) === nothing ? nothing : text(s)

        # the row of the nearest class wins (class_match)
        @test default(GD.ClassBox, "pen_x03", false) == "3"
        @test default(GD.ClassCircle, "pen_x03", false) == "4\t"        # only line ends are cut off
        @test default(GD.ClassObject, "pen_x03", false) === nothing
        # `*` counts only where the caller accepts it; a line that ends in `\` goes on, without its first character
        @test default(GD.ClassBox, "foo_x03", true) == "bar baz"
        @test default(GD.ClassBox, "foo_x03", false) === nothing
        @test default(GD.ClassBox, "crlf_x03", false) == "v"
        @test default(GD.ClassBox, "inc_x03", false) == "included"
        @test default(GD.ClassBox, "bad_x03", false) === nothing
    end
    # a file that is not there is passed over
    @test !X.load_defaults_from(nothing)
end

@testset "after the boot: attach, inherit and set" begin
    n = name("x03_attached")
    @test X.attach_class_variable(GD.ClassGraphical, n, "int", "7", "A test variable")
    @test X.getClassVariableValueClass(GD.ClassGraphical, n) == int(7)
    @test X.hasClassVariableClass(GD.ClassBox, n)
    @test !X.hasClassVariableClass(GD.ClassObject, n)

    # inherited: the class variable of the super-class itself
    @test X.getClassVariableClass(GD.ClassBox, n) ==
        X.getClassVariableClass(GD.ClassGraphical, n)
    # setting it for the sub-class makes a copy, the super-class keeps its value
    @test X.classVariableValueClass(GD.ClassBox, n, int(9))
    @test X.getClassVariableValueClass(GD.ClassBox, n) == int(9)
    @test X.getClassVariableValueClass(GD.ClassGraphical, n) == int(7)
    @test X.getClassVariableClass(GD.ClassBox, n).context == GD.ClassBox
    # the default ignores what was set
    @test X.getClassVariableDefaultValueClass(GD.ClassBox, n) == int(7)

    cv = X.getClassVariableClass(GD.ClassGraphical, n)
    @test text(X.getPrintNameClassVariable(cv)) == "graphical.x03_attached"
    @test text(X.getManIdClassVariable(cv)) == "R.graphical.x03_attached"
    @test text(X.getSummaryClassVariable(cv)) == "A test variable"

    @test X.refine_class_variable(GD.ClassCircle, "x03_attached", "8")
    @test X.getClassVariableValueClass(GD.ClassCircle, n) == int(8)
end

# test_class_variable.pl getter_runtime and getter_runtime_subclass of 11.0.4 (f2c99bc9b), over classes of xpce
@testset "after the boot: a class variable as <-name of an instance" begin
    n = name("x04_getter")
    getter(class) = X.getResolveGetMethodClass(class, n)
    getter_value(class) = X.getValueClassVariable(X.ClassVariable(getter(class)))
    @test X.attach_class_variable(GD.ClassGraphical, n, "int", "7", "A test variable")
    @test getter_value(GD.ClassFigure) == int(7)            # caches graphical's in figure
    @test getter_value(GD.ClassDevice) == int(7)
    @test X.getMemberHashTable(GD.ClassFigure.get_table, n) !== nothing
    @test X.classVariableValueClass(GD.ClassDevice, n, int(9))
    # classvar.c uncacheSubClassVariable() also takes the getter out of the get_table of every subclass
    @test X.getMemberHashTable(GD.ClassFigure.get_table, n) === nothing
    @test getter_value(GD.ClassDevice) == int(9) &&
        getter_value(GD.ClassGraphical) == int(7)
    @test X.ClassVariable(getter(GD.ClassDevice)).context == GD.ClassDevice
    @test getter_value(GD.ClassFigure) == int(9)
    @test getter_value(GD.ClassBox) == int(7)
end

# classvar.c:462 uncacheSubClassVariable() walks every subclass, also one defineClass() made and nothing has realised
@testset "after the boot: a subclass that is not realised has no table" begin
    n = name("x05_getter")
    lazy = X.defineClass(name("x05_lazy"), name("device"), X.DEFAULT, nothing)
    @test X.attach_class_variable(GD.ClassGraphical, n, "int", "7", "A test variable")
    @test lazy.realised == X.OFF
    @test X.classVariableValueClass(GD.ClassDevice, n, int(9))
    @test X.getClassVariableValueClass(GD.ClassDevice, n) == int(9)
    @test lazy.realised == X.OFF
end

# file.c expandFileName(): a name that cannot be expanded is an error; xpce answers "Cannot expand: Unknown user"
@testset "after the boot: a file name of an unknown user" begin
    @test GD.PCE.last_error != X.NAME_cannotExpand
    X.catchErrorPce(GD.PCE, X.NAME_cannotExpand)
    @test X.expandFileName(name("~nosuchuser_xyz/a")) === nothing
    X.catchPopPce(GD.PCE)
    @test GD.PCE.last_error == X.NAME_cannotExpand
end

@testset "after the boot: text becomes a value" begin
    n = name("x03_any")
    @test X.attach_class_variable(GD.ClassBox, n, "any", "size(3,4)", nothing)
    v = X.getClassVariableValueClass(GD.ClassBox, n)
    @test X.instanceOfObject(v, GD.ClassSize)
    @test X.Size(v).w == int(3)
end

# classvar.c:345: the error names the method behind valueClassVariable(); the value stays
@testset "after the boot: a value of another type is an error" begin
    n = name("x03_attached")
    cv = X.getClassVariableClass(GD.ClassGraphical, n)
    old = cv.value
    X.catchErrorPce(GD.PCE, X.NAME_unexpectedType)
    @test !X.valueClassVariable(cv, name("no_number")) && cv.value == old
    X.catchPopPce(GD.PCE)
end
