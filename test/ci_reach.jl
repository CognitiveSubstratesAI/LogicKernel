# ORIGINAL: which test files a CI job runs (audit D-1705 item 3, S13SLOT16) — no swipl-devel counterpart.
# test/ci_reach.jl — every test file of the repository is run by a job of CI, or says in the file itself why not:
#
#   # not run in CI: missing tool: <what is missing>             (or `missing library: …`, `platform: …`; "slow" is no reason)
#
# An upstream test file is byte for byte the pin's, so its line stands in the Julia test file of its package, with its path:
#
#   # not run in CI: packages/odbc/test_odbc.pl: missing tool: …
#
# THE TEST FILES are the `test_*.jl` below test/ (as test/runtests.jl finds them), the scripts `test_*.sh` and `test_*.py` of
# tools/ and evidence/, and upstream's `test_*.pl` and `tests.pl` below packages/ whose module exports a `test…` predicate of no
# or one argument, or nothing at all (another module is a library of tests, a file without a module is data of a test).
# THE JOBS are read from CI.yml and evidence.yml: the two workflows every gate runs. A job that skips a `gate/` branch counts for
# nothing, and neither does ci-compile.yml, which runs on `ci/` branches only. A file is REACHED when
#   * test/: for every term type it runs on, a file-group job has its group (test/ci_slices.jl: the same assignment, the same cost
#     table) in its matrix, as many Julia threads as the file asks for, and a swipl if it asks for one. A program the runner image
#     does not have must be named in a reason of the file;
#   * tools/, evidence/: a workflow step, or a script that is reached itself, runs it;
#   * packages/: a reached file of test/ runs it by its path (`pk_run_test_file(T, "pkg", "file.pl", …)`, a `joinpath`, or a row of
#     s13plpk_upstream.pl that calls its test predicate), and has no skipped row `NOT RUN: <path>`.
#
# test/test_gate_split.jl asks that no file is unreached without a reason. `julia test/ci_reach.jl [ROOT]` prints the
# unreached files as a table (file, reason) and exits 1 when one has no reason.

if !(@isdefined lk_file_groups)
    include("ci_slices.jl")
end
if !(@isdefined lk_test_files)
    include("term_scope.jl")
end

"The programs a job's runner has: the image's (ubuntu-24.04), and `swipl` where the job builds the oracle."
const LK_CI_PROGRAMS = (
    "addr2line", "cc", "getconf", "git", "java", "localedef", "openssl", "sh", "ssh-keygen",
    "swipl"
)

"The workflows every gate branch runs."
const LK_GATE_WORKFLOWS = ("CI.yml", "evidence.yml")

"A CI job that runs a file group: its Julia threads, the groups of its matrix (of `of`), its term types (none: every one), its cost table, whether it has swipl."
struct LKFileJob
    name::String
    threads::Int
    groups::Vector{Int}
    of::Int
    terms::Vector{String}
    costs::String
    swipl::Bool
end

"`text` without its comment lines."
lk_uncommented(text::AbstractString)::String = replace(text, r"^[ \t]*[#%].*$"m => "")

"The jobs of a workflow's text, `(name, text)`, comment lines out; a job that does not run on a `gate/` branch is left out."
function lk_workflow_jobs(yml::AbstractString)::Vector{Tuple{String, String}}
    out = Tuple{String, String}[]
    at = findfirst(r"^jobs:[ \t]*$"m, yml)
    at === nothing && return out
    for block in split(lk_uncommented(SubString(yml, last(at) + 1)), r"^  (?=[\w-]+:\s*$)"m)
        m = match(r"^([\w-]+):", block)
        m === nothing && continue
        occursin(r"^    if:.*!startsWith\(github\.ref_name, 'gate/'\)"m, block) && continue
        push!(out, (String(m[1]), String(block)))
    end
    return out
end

"The items of the matrix row `key: [a, b]` of a job's text; none without one."
function lk_matrix_row(job::AbstractString, key::AbstractString)::Vector{String}
    m = match(Regex("^\\s+$key: \\[([^\\]]*)\\]", "m"), job)
    return m === nothing ? String[] : String.(strip.(split(m[1], ',')))
end

"The file-group jobs of the workflow `file` with the text `yml`."
function lk_file_jobs(file::AbstractString, yml::AbstractString)::Vector{LKFileJob}
    out = LKFileJob[]
    for (name, job) in lk_workflow_jobs(yml)
        g = match(r"^\s+LOGICKERNEL_FILE_GROUP: (.*?)/(\d+)[ \t]*(?:#.*)?$"m, job)
        g === nothing && continue
        t = match(r"^\s+JULIA_NUM_THREADS: '(\d+)'"m, job)
        c = match(r"^\s+LOGICKERNEL_COSTS_TABLE: (\S+)"m, job)
        groups = occursin("matrix.group", g[1]) ? lk_matrix_row(job, "group") : [g[1]]
        terms =
            occursin("LOGICKERNEL_TERM_ONLY:", job) ? lk_matrix_row(job, "term") : String[]
        push!(
            out,
            LKFileJob(
                "$file:$name", t === nothing ? 1 : parse(Int, t[1]), parse.(Int, groups),
                parse(Int, g[2]), terms, c === nothing ? "unit_costs.tsv" : String(c[1]),
                occursin("uses: ./.github/actions/oracle", job)
            )
        )
    end
    return out
end

"The text of the test file `path` and of the files beside it that it includes by name."
function lk_with_includes(path::AbstractString)::String
    text = read(path, String)
    for m in eachmatch(r"^\s*include\((?:joinpath\(@__DIR__, )?\"([\w.-]+)\"\)"m, text)
        beside = joinpath(dirname(path), m[1])
        isfile(beside) && (text *= "\n" * read(beside, String))
    end
    return text
end

"The Julia threads the code of a test file asks for: the most that a row is skipped without."
function lk_threads_asked(code::AbstractString)::Int
    n = 1
    for m in eachmatch(r"pk_enough_threads\((\d+)|Threads\.nthreads\(\) >= (\d+)", code)
        n = max(n, parse(Int, something(m[1], m[2])))
    end
    occursin(r"Threads\.nthreads\(\) (?:==|>) 1\b", code) && (n = max(n, 2))
    return n
end

"The programs the code of a test file looks for on PATH."
lk_programs_asked(code::AbstractString)::Vector{String} =
    unique!(String[m[1] for m in eachmatch(r"Sys\.which\(\"([^\"]+)\"\)", code)])

"The reasons of a file's text, `path => reason` (`\"\"`: the file itself). A reason of no known kind is left out: it is none."
function lk_ci_reasons(text::AbstractString)::Dict{String, String}
    out = Dict{String, String}()
    for m in eachmatch(r"^# not run in CI: (?:(\w[\w.-]*/\S+): )?(.*)$"m, text)
        occursin(r"^(?:missing tool|missing library|platform): \S", m[2]) || continue
        out[something(m[1], "")] = String(m[2])
    end
    return out
end

"The upstream test files below `root`/packages, relative to `root`."
function lk_package_tests(root::AbstractString)::Vector{String}
    out = String[]
    for (dir, _, files) in walkdir(joinpath(root, "packages")), f in files
        occursin(r"^(?:test_.*|tests)\.pl$", f) || continue
        text = replace(read(joinpath(dir, f), String), r"%.*" => "")
        m = match(r":-\s*module\(\s*[^,]+,\s*\[(.*?)\]"s, text)
        m === nothing && continue
        (isempty(strip(m[1])) || occursin(r"(?:^|[\s,])test\w*/[01]\b", m[1])) &&
            push!(out, relpath(joinpath(dir, f), root))
    end
    return sort!(out)
end

"The scripts `test_*.sh` and `test_*.py` of `root`/tools and `root`/evidence, relative to `root`."
function lk_script_tests(root::AbstractString)::Vector{String}
    out = String[]
    tops = filter(isdir, [joinpath(root, "tools"), joinpath(root, "evidence")])
    for top in tops, (dir, _, files) in walkdir(top)
        for f in files
            occursin(r"^test_.*\.(?:sh|py)$", f) &&
                push!(out, relpath(joinpath(dir, f), root))
        end
    end
    return sort!(out)
end

"Whether the code of a workflow or a script (comment lines out) runs the script `file`: by its path, or by its name in a `for` list."
function lk_runs_script(code::AbstractString, file::AbstractString)::Bool
    base = basename(file)
    stem = first(splitext(base))
    for l in eachline(IOBuffer(code))
        occursin(r"^\s*(?:- )?name:", l) && continue
        occursin(Regex("(?:^|[\\s/\"'])\\Q$base\\E(?=[\\s\"']|\$)"), l) &&
            !occursin(r"^\s*(?:echo|ok|has|printf)\b", l) && return true
        occursin(Regex("^\\s*for \\w+ in (?:[\\w ]* )?\\Q$stem\\E(?: [\\w ]*)?; do"), l) &&
            return true
    end
    return false
end

"The scripts of `files` a job of `ymls` runs, itself or through a script it runs."
function lk_reached_scripts(
    root::AbstractString, files::Vector{String}, ymls::Vector{String}
)::Set{String}
    codes = [job for yml in ymls for (_, job) in lk_workflow_jobs(yml)]
    reached = Set{String}()
    while !isempty(codes)
        code = pop!(codes)
        for f in files
            (f in reached || !lk_runs_script(code, f)) && continue
            push!(reached, f)
            push!(codes, lk_uncommented(read(joinpath(root, f), String)))
        end
    end
    return reached
end

"Whether the code of a Julia test file runs the upstream file `path` (`packages/…`) and has no row that skips it."
function lk_runs_package(code::AbstractString, path::AbstractString)::Bool
    occursin("NOT RUN: $path", code) && return false
    parts = split(path, '/')[2:end]
    named = join(("\"\\Q$p\\E\"" for p in parts), ",\\s*")
    occursin(Regex(named), code) && return true
    # a row of s13plpk_upstream.pl: the directory, the files, the goal `module:test_name`
    pkg, stem = join(parts[1:(end - 1)], '/'), first(splitext(parts[end]))
    return occursin(
        Regex("run_in\\(Base, '?\\Q$pkg\\E'?, \\[\\Q$stem\\E\\], \\w+:\\Q$stem\\E,"), code
    )
end

"""
    lk_ci_reach(root; workflows) -> Vector of (file, reached, reason)

Every test file of the checkout `root` (paths relative to it), whether a job runs it, and the reason it or the test file of its
package gives (`""`: none). `workflows` are the texts of `LK_GATE_WORKFLOWS`.
"""
function lk_ci_reach(
    root::AbstractString;
    workflows::Vector{String}=[
        read(joinpath(root, ".github", "workflows", w), String) for w in LK_GATE_WORKFLOWS
    ]
)
    rows = NamedTuple{(:file, :reached, :reason), Tuple{String, Bool, String}}[]
    testdir = joinpath(root, "test")
    jobs = LKFileJob[]
    for (w, yml) in zip(LK_GATE_WORKFLOWS, workflows)
        append!(jobs, lk_file_jobs(w, yml))
    end
    m = match(
        r"^const LK_TERM_IMPLS = \(([^)]*)\)"m,
        read(joinpath(testdir, "term_under_test.jl"), String)
    )
    m === nothing && error("test/term_under_test.jl: no LK_TERM_IMPLS")
    impls = Tuple(String(x[1]) for x in eachmatch(r"\"(\w+)\"", m[1]))
    files = lk_test_files(testdir)
    names = [relpath(f, testdir) for f in files]
    grouped = filter(!=("test_static_analysis.jl"), names)
    groups = [
        lk_file_groups(grouped, j.of, lk_unit_costs(joinpath(testdir, j.costs))) for
        j in jobs
    ]
    shards = any(
        occursin("LOGICKERNEL_SA_SHARD:", job) for yml in workflows for
        (_, job) in lk_workflow_jobs(yml)
    )
    package_reasons = Dict{String, String}()
    package_code = String[]                       # the code of each reached test file
    for (f, path) in zip(names, files)
        text = lk_with_includes(path)
        code = lk_uncommented(text)
        reasons = lk_ci_reasons(text)
        programs = lk_programs_asked(code)
        threads = lk_threads_asked(code)
        types = lk_term_generic(read(path, String)) ? impls : (first(impls),)
        gives(j, g, t) =
            g[f] in j.groups && j.threads >= threads &&
            (j.swipl || !("swipl" in programs)) &&
            t in (
                if isempty(j.terms)
                    lk_job_impls(f, types, "1/$(j.of)", "")
                else
                    j.terms
                end
            )
        reached = if f == "test_static_analysis.jl"
            shards
        else
            all(t -> any(gives(j, g, t) for (j, g) in zip(jobs, groups)), types) && all(
                p -> p in LK_CI_PROGRAMS || any(r -> occursin(p, r), values(reasons)),
                programs
            )
        end
        push!(
            rows, (file=joinpath("test", f), reached=reached, reason=get(reasons, "", ""))
        )
        for (p, r) in reasons
            isempty(p) || (package_reasons[p] = r)
        end
        if reached
            if occursin("s13plpk_upstream.jl", code)
                pl = joinpath(dirname(path), "s13plpk_upstream.pl")
                code *= "\n" * lk_uncommented(read(pl, String))
            end
            push!(package_code, code)
        end
    end
    scripts = lk_script_tests(root)
    run_scripts = lk_reached_scripts(root, scripts, workflows)
    for f in scripts
        reasons = lk_ci_reasons(read(joinpath(root, f), String))
        push!(rows, (file=f, reached=f in run_scripts, reason=get(reasons, "", "")))
    end
    for f in lk_package_tests(root)
        reached = any(code -> lk_runs_package(code, f), package_code)
        push!(rows, (file=f, reached=reached, reason=get(package_reasons, f, "")))
    end
    return rows
end

if abspath(PROGRAM_FILE) == @__FILE__
    let rows = lk_ci_reach(isempty(ARGS) ? dirname(@__DIR__) : ARGS[1])
        println(
            "# file\treason; $(count(r -> r.reached, rows)) of $(length(rows)) test files are run by a CI job"
        )
        for r in rows
            r.reached || println(r.file, '\t', isempty(r.reason) ? "NO REASON" : r.reason)
        end
        exit(any(r -> !r.reached && isempty(r.reason), rows) ? 1 : 0)
    end
end
