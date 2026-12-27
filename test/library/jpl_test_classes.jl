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

const _JPL_PROBE = joinpath(@__DIR__, "..", "foreign", "jvm_attach_probe.jl")

"""
The lines `[jvm-probe] ...` that test/foreign/jvm_attach_probe.jl prints in a process of its own, `copied`: with
JULIA_COPY_STACKS=1. The last one holds `END` when the program came to its end; it is ended after `seconds`. What the process
wrote to its standard error is shown when it did not come to its end.
"""
function jpl_attach_probe(
    home::String; copied::Bool, seconds::Float64=120.0
)::Vector{String}
    libjvm = joinpath(home, "lib", "server", "libjvm.so")
    cmd = addenv(
        `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --threads=4,1 $_JPL_PROBE $libjvm`,
        "JULIA_COPY_STACKS" => (copied ? "1" : "0")
    )
    return mktempdir() do dir
        out, err = joinpath(dir, "out"), joinpath(dir, "err")
        p = run(
            pipeline(ignorestatus(cmd); stdin=devnull, stdout=out, stderr=err); wait=false
        )
        if timedwait(() -> process_exited(p), seconds) !== :ok
            kill(p, Base.SIGKILL)
            wait(p)
        end
        lines = filter(startswith("[jvm-probe] "), readlines(out))
        any(contains(" END "), lines) ||
            println(
                "[jvm-probe] copied=$copied did not end: ", last(read(err, String), 2000)
            )
        return lines
    end
end

"The answers of AttachCurrentThread in the probe's `lines` for the case `what`."
function jpl_attach_answers(lines::Vector{String}, what::String)::Vector{Int}
    out = Int[]
    for l in lines
        m = match(r"^\[jvm-probe\] case=(\w+) .*\brc=(-?\d+) ", l)
        m !== nothing && m[1] == what && push!(out, parse(Int, m[2]))
    end
    return out
end

"""
Whether the two runs of the probe show that Java refuses the stack of a Julia task: an attach from a task fails in `own`
(each task on a stack of its own), the root task's succeeds there, and every task's succeeds in `copied` (JULIA_COPY_STACKS=1,
the same calls on the thread's own stack). Runs that did not reach their cases show nothing: false.
"""
function jpl_task_stack_refused(own::Vector{String}, copied::Vector{String})::Bool
    tasks, copies = jpl_attach_answers(own, "task"), jpl_attach_answers(copied, "task")
    return any(!=(0), tasks) &&
           jpl_attach_answers(own, "root") == [0] &&
           !isempty(copies) &&
           all(==(0), copies)
end
