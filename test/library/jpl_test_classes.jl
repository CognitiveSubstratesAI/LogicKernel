# ORIGINAL: the Java classes the tests of packages/jpl load, built with the JDK's own `javac` and `jar` from the vendored
# sources (upstream builds them with CMake: src/test/java/CMakeLists.txt). Included after `using LogicKernel` as `LK`.
# A process holds one Java VM and its class path is fixed when the VM starts, so every file that starts it takes the class
# path made here: jpl.jar and the test classes together.

const _JPL_JAVA = joinpath(@__DIR__, "..", "..", "packages", "jpl", "src")
const _JPL_CLASSPATH = Ref{String}("")

"The JDK: `JAVA_HOME`, then `java` on `PATH`; without one an error that names `who` and what is missing."
function jpl_test_jdk(who::String)::String
    home, missing_part = LK.jpl_probe_jdk(get(ENV, "JAVA_HOME", nothing), Sys.which("java"))
    home === nothing && error("$who: refused, no $missing_part")
    return home
end

"Compile every `.java` file below `sources` into the folder `classes`, with `classpath` for what they import."
function _jpl_javac(
    home::String, sources::String, classes::String, classpath::String
)::Nothing
    javac = joinpath(home, "bin", "javac")
    isfile(javac) || error("jpl_test_classes: no bin/javac in the JDK")
    files = String[]
    for (root, _, names) in walkdir(sources), name in names
        endswith(name, ".java") && push!(files, joinpath(root, name))
    end
    run(`$javac -nowarn -d $classes -cp $classpath $files`)
    return nothing
end

"""
The class path `jpl.jar:testclasses`, built once per include in a folder that lives until the process ends (the VM reads
its classes from it for as long as it runs).
"""
function jpl_test_classpath(home::String)::String
    isempty(_JPL_CLASSPATH[]) || return _JPL_CLASSPATH[]
    jarp = joinpath(home, "bin", "jar")
    isfile(jarp) || error("jpl_test_classes: no bin/jar in the JDK")
    dir = mktempdir()
    classes = mkpath(joinpath(dir, "classes"))
    _jpl_javac(home, joinpath(_JPL_JAVA, "main", "java"), classes, classes)
    jar = joinpath(dir, "jpl.jar")
    run(`$jarp cf $jar -C $classes .`)
    tests = mkpath(joinpath(dir, "testclasses"))
    _jpl_javac(home, joinpath(_JPL_JAVA, "test", "java"), tests, jar)
    _JPL_CLASSPATH[] = string(jar, ":", tests)
    return _JPL_CLASSPATH[]
end
