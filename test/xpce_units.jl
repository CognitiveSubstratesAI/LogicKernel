# ORIGINAL: the test files of packages/xpce as units of CI's file groups — no swipl-devel counterpart.
# test/xpce_units.jl — test/runtests.jl includes it. A test of xpce replaces functions of xpce, and an xpce starts
# once in a process, so EACH FILE IS A PROCESS OF ITS OWN: packages/xpce/test/on_package.jl over the compiled package,
# LK_XPCE_PROCS of them at a time. They run after the group's other units.
#
# WHICH RUN HAS THEM: the runs that are sliced by term type and hand in a unit list (Evidence: its file groups run
# them, its other jobs only list them). Every other run (Pkg.test, a local suite, a mutation target, the unsharded
# `analysis` job) says in one line that it does not: about 200 processes that each start xpce do not fit into it.
#
# BY HAND: the reflection, object, call and goal rows of library(pce) against swipl (test_s13xrows_*) are about 13 minutes a
# file. Only the first file of each section is a unit (`lk_xpce_by_hand`); the others run by name on a build, with SDL3:
# `julia --project=. packages/xpce/test/on_package.jl s13xrows_objects_2_swipl`.
#
# WITHOUT COVERAGE: coverage turns the packages' compiled code off, and every process would compile the kernel again.
#
# WITH THE REAL SDL3: test/xpce_real.jl, by .github/workflows/xpce.yml (Ubuntu 24.04, where Evidence runs, has no package of it).
#
# SYSTEM LIBRARIES: the tests need no display (SDL's functions are stand-ins; the one test that starts SDL asks for a
# driver by name). What draws needs Cairo and Pango. A library that is missing is named once a run, and a test set
# that asserted nothing is named with its file: neither is silent.

"The libraries whose absence leaves a part of the tests out (their names are in packages/xpce/src/sdl/headers.jl)."
const LK_XPCE_LIBS = (:libcairo, :libpango, :libpangocairo)
"""
Those `label` needs: upstream's own tests (test_upstream_*.jl) and the rows beside the reference (test_s13xrows*.jl) load library(pce),
which starts SDL, so without SDL3 they are skipped whole.
"""
lk_xpce_libs(label::AbstractString)::Vector{Symbol} =
    if startswith(basename(label), r"test_(upstream_|s13xrows)")
        Symbol[LK_XPCE_LIBS..., :libSDL3, :libSDL3_image]
    else
        Symbol[LK_XPCE_LIBS...]
    end
"How many xpce processes run at a time: one takes about 1 GB, the largest 2 GB."
const LK_XPCE_PROCS = 4
"Seconds after which a file's process is ended: a file that waits for ever must not take the job with it."
const LK_XPCE_LIMIT = 2400

"The label under which a file group notes the compile of the package for the xpce processes (test/ci_resume.jl `lk_note`)."
const LK_XPCE_WARM = "packages/xpce: the package without coverage"

"""
The seconds the watch of a file group (test/ci_resume.jl `lk_status_watched`) gives the unit `label`: `limit`, but for a process of xpce more
than its own LK_XPCE_LIMIT. That one ends the one process; the watch would end the group's, with the other files that run beside it.
"""
lk_xpce_watch_limit(label::AbstractString, limit::Float64)::Float64 =
    if label == LK_XPCE_WARM || startswith(label, "../packages/xpce/test/")
        max(limit, LK_XPCE_LIMIT + 120.0)
    else
        limit
    end

"Whether this run has the xpce units (the header)."
lk_xpce_wanted()::Bool =
    !isempty(get(ENV, "LOGICKERNEL_TERM_ONLY", "")) &&
    !isempty(get(ENV, "LOGICKERNEL_UNITS_OUT", ""))

"Whether the system library xpce's constant `name` names loads here."
lk_xpce_loads(name::Symbol)::Bool =
    Base.Libc.Libdl.dlopen(
        getglobal(LogicKernel.XPCE, name)::String; throw_error=false
    ) !== nothing

"""
The term type whose Evidence file jobs run each of `files`: every type of `impls` but the first, shared by the files' costs. The first
type's jobs are the longest without xpce (step S13CIBAL), and with xpce they pass the job's time limit (step S13XJ2). The answer does not
depend on the file group, so every job lists the same types (tools/evidence_ci.py takes the list of one job for all). The files run on the
reference type in whichever job: their process has no LOGICKERNEL_TERM.
"""
function lk_xpce_terms(
    files::Vector{String}, costs::Dict{String, Float64}, impls
)::Dict{String, String}
    others = collect(impls)[2:end]
    k = lk_file_groups(files, length(others), costs)
    return Dict{String, String}(f => others[k[f]] for f in files)
end

"The files of `files` that the job of term type `term` and file group `k` of `n` runs, by `terms` (`lk_xpce_terms`)."
function lk_xpce_slice(
    files::Vector{String},
    terms::Dict{String, String},
    costs::Dict{String, Float64},
    term::AbstractString,
    k::Int,
    n::Int
)::Vector{String}
    mine = filter(f -> terms[f] == term, files)
    g = lk_file_groups(mine, n, costs)
    return filter(f -> g[f] == k, mine)
end

"Whether the test file `name` of packages/xpce is run by hand only (the header): a section of the S13XROWS rows past its first file."
lk_xpce_by_hand(name::AbstractString)::Bool = occursin(
    r"^test_s13xrows_(reflect|objects|calls|goals)_([2-9]|[1-9][0-9]+)_swipl\.jl$", name
)

"The test files of packages/xpce that are units, relative to `testdir` as every unit is."
function lk_xpce_files(testdir::AbstractString)::Vector{String}
    dir = joinpath("..", "packages", "xpce", "test")
    names = filter(readdir(joinpath(testdir, dir))) do f
        startswith(f, "test_") && endswith(f, ".jl") && !lk_xpce_by_hand(f)
    end
    return sort!([replace(joinpath(dir, f), '\\' => '/') for f in names])
end

"The name on_package.jl takes the file `label` by: `area` for `…/test_area.jl`."
lk_xpce_stem(label::AbstractString)::String =
    String(chopsuffix(chopprefix(basename(label), "test_"), ".jl"))

"`(passed, broken, inert test sets)` from the file on_package.jl wrote; nothing when it wrote none."
function lk_xpce_counts(
    path::AbstractString
)::Union{Nothing, Tuple{Int, Int, Vector{String}}}
    isfile(path) || return nothing
    lines = readlines(path)
    isempty(lines) && return nothing
    f = split(lines[1], '\t')
    length(f) == 2 || return nothing
    return (parse(Int, f[1]), parse(Int, f[2]), lines[2:end])
end

"The lines of a failed file's output that say what failed; each is printed with the two after it, wherever it stands."
const LK_XPCE_TELLING = r"^DIFF |Test Failed at|Error During Test at"

"What is printed of a failed file's output: all of it, or its two ends, how much is left out, and what that part says of a failure."
function lk_xpce_excerpt(text::AbstractString; most::Int=1500)::String
    lines = split(chomp(text), '\n')
    length(lines) <= 2most && return String(text)
    middle = lines[(most + 1):(end - most)]
    told = falses(length(middle))
    for (i, line) in enumerate(middle)
        occursin(LK_XPCE_TELLING, line) && (told[i:min(i + 2, end)] .= true)
    end
    cut = "  ... $(length(middle)) lines left out$(any(told) ? ", of them:" : "") ..."
    return join(vcat(lines[1:most], cut, middle[told], lines[(end - most + 1):end]), '\n')
end

"""
Run `child(label, counts, log)::Int` (it returns the exit status) for each of `labels`, `procs` at a time, `start` and `done` told of
each. Returns `(label, status, counts, seconds, output)` in the order of `labels`.
"""
function lk_xpce_run(
    child::F,
    labels::Vector{String};
    procs::Int=LK_XPCE_PROCS,
    start=identity,
    done=identity
) where {F}
    dir = mktempdir()
    return asyncmap(collect(enumerate(labels)); ntasks=procs) do (i, label)
        counts, log = joinpath(dir, "$i.counts"), joinpath(dir, "$i.log")
        start(label)
        t0 = time_ns()
        status = child(label, counts, log)
        secs = (time_ns() - t0) / 1e9
        done(label)
        text = isfile(log) ? read(log, String) : ""
        (; label, status, counts=lk_xpce_counts(counts), secs, text)
    end
end

"Run `cmd` with its output in `log`, for at most `limit` seconds; its exit status, 128 + the signal when one ended it."
function lk_xpce_status(cmd::Cmd, log::AbstractString; limit::Real=LK_XPCE_LIMIT)::Int
    return open(log, "w") do io
        p = run(
            pipeline(ignorestatus(cmd); stdin=devnull, stdout=io, stderr=io); wait=false
        )
        timer = Timer(limit) do _
            process_running(p) || return nothing
            println(io, "\n  ENDED after ", limit, " s (test/xpce_units.jl LK_XPCE_LIMIT)")
            kill(p, Base.SIGKILL)
        end
        wait(p)
        close(timer)
        p.termsignal != 0 ? 128 + p.termsignal : Int(p.exitcode)
    end
end

"The Julia of an xpce process: this one's project, the kernel's compiled code, no coverage."
lk_xpce_julia()::Cmd = `$(joinpath(Sys.BINDIR, Base.julia_exename())) --project=$(Base.active_project()) --startup-file=no --code-coverage=none --threads=2,1 --heap-size-hint=4G`

"One file of packages/xpce in a process of its own."
function lk_xpce_child(label::String, counts::String, log::String)::Int
    driver = joinpath(@__DIR__, "..", "packages", "xpce", "test", "on_package.jl")
    cmd = addenv(
        `$(lk_xpce_julia()) $driver`,
        "LOGICKERNEL_XPCE_TEST" => lk_xpce_stem(label),
        "LOGICKERNEL_XPCE_COUNTS" => counts
    )
    return lk_xpce_status(cmd, log)
end
