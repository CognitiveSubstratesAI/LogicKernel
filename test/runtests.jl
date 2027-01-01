# ORIGINAL: the suite driver Julia's Pkg.test requires (swipl-devel's counterpart is tests/test.pl, a Prolog driver).
# test/runtests.jl — LogicKernel's suite.
#
# DISCOVERY, NOT A LIST. Every `test_*.jl` anywhere under `test/` runs; nothing has to be registered
# here, so a new subsystem's tests cannot be written and then silently never run. Other `.jl` files
# (helpers, fixtures, the conformance suite's library files) are NOT run on their own.
#
# ONE FRESH MODULE PER FILE. A suite that `include`s every file into one module lets two files'
# helpers collide by name — the later definition silently replaces the earlier, and a file passes
# alone and fails in the suite — a failure that is expensive to diagnose because every theory about
# the code is wrong; the cause is the suite's shape. Each file therefore starts with its own
# `using Test, LogicKernel` and owns its names.
#
# THE INERT GUARD runs last: a leaf testset that passed zero assertions fails the suite, so a test
# that degraded to skips — an absent `swipl` for the compare/3 differential, say — cannot read as green.
#
# TERM-GENERIC FILES RUN ONCE PER TERM IMPLEMENTATION. A file that includes test/term_under_test.jl
# reaches the kernel only through the term interface, so it runs on the reference type AND on the
# deliberately different second implementation, plain and sharing ground compounds
# (`LK_TERM_IMPLS`); those runs' test sets are named `<file> [alt]` and `<file> [alt_interned]`.
# THE GATE SPLIT (user, 2026-10-06; test/term_scope.jl): with LOGICKERNEL_TERM_TYPES=chunk — what
# tools/run_tests.sh sets for a chunk's local gate when no trigger changed — a file declared
# REFERENCE runs on the reference implementation only. Without it (CI, `Pkg.test`), every unit runs.
#
# UNITS, AND THREE WAYS TO RUN THEM. A unit is one file on one term implementation. With no
# environment (CI, `Pkg.test`) every unit runs here, in order. tools/run_tests.sh runs the suite as
# SHARDS (user, 2026-10-03): several fresh processes that CLAIM units from a queue they share — an
# atomic `mkdir` per unit in LOGICKERNEL_SHARD_DIR, a directory made fresh for each run — costliest
# first, so a shard that finishes early takes the next unit and the shards balance themselves. Each
# shard LOGS the exact sequence it ran (`seq_<id>.tsv`), and LOGICKERNEL_REPLAY=<that file> runs the
# same sequence again, in order, in one process: a failure that depends on what ran before it is
# reproducible. The checks that span every unit — each claimed exactly once, the second
# implementation exercised — are the coordinator's (tools/run_tests.sh), from the files written here.
# A CI FILE GROUP GOES ON after a file that ended the process (test/ci_resume.jl): this process then only starts children, each a run
# of this file with LOGICKERNEL_PROGRESS set, and exits with the group's status. It also ends a child whose unit stands still for longer
# than its limit (LOGICKERNEL_UNIT_LIMIT, in seconds). A child that has grown above LOGICKERNEL_RESIDENT_LIMIT (MB) hands over after a unit.
include("ci_resume.jl")
include("ci_slices.jl")               # CI's file groups and static-analysis shards
include("xpce_units.jl")              # the test files of packages/xpce, a process each
const LK_PROGRESS = get(ENV, "LOGICKERNEL_PROGRESS", "")
if !isempty(get(ENV, "LOGICKERNEL_FILE_GROUP", "")) && isempty(LK_PROGRESS)
    const LK_CUT = Dict{String, Float64}()                 # the units ended by their time limit
    const LK_USUAL_LIMIT = lk_usual_limit()
    const LK_COSTS = lk_unit_costs(lk_costs_path(@__DIR__))
    exit(
        first(
            lk_run_resuming(joinpath(mktempdir(), "progress.tsv"); cut=LK_CUT) do progress
                child = `$(Base.julia_cmd()) --project=$(Base.active_project()) $(abspath(@__FILE__))`
                lk_status_watched(
                    addenv(
                        child, "LOGICKERNEL_PROGRESS" => progress,
                        "JULIA_LOAD_PATH" => join(LOAD_PATH, Sys.iswindows() ? ';' : ':')
                    ),
                    progress,
                    (l, isfirst) -> lk_xpce_watch_limit(
                        l, lk_unit_limit(l, isfirst, LK_COSTS; usual=LK_USUAL_LIMIT)
                    ),
                    LK_CUT
                )
            end
        )
    )
end
using Test
using LogicKernel

# S13IOTHR (experiment, off by default): LOGICKERNEL_IO_THREAD=1 gives Julia's event loop a thread of its own (src/pl-main.jl)
LogicKernel.start_io_thread() &&
    println("runtests: LOGICKERNEL_IO_THREAD=1, the event loop has a thread of its own")

include("inert_testset_guard.jl")
include("term_under_test.jl")         # LK_TERM_IMPLS — the one list of implementations
include("term_scope.jl")              # the gate split's declarations (ONE extractor)

const LK_TEST_DIR = @__DIR__
const LK_TEST_FILES = lk_test_files(LK_TEST_DIR)
"Each term-generic file's declaration (test/term_scope.jl); a missing or bad one stops the suite."
const LK_TERM_SCOPES = lk_term_scopes(LK_TEST_DIR)
"`all` (every unit: CI, a milestone, a trigger changed) or `chunk` (tools/run_tests.sh)."
const LK_TERM_TYPES = get(ENV, "LOGICKERNEL_TERM_TYPES", "all")

# ── the units ────────────────────────────────────────────────────────────────────────────────────
"Every unit, `(file, implementation, label)`, in the order of discovery."
const LK_UNITS = [
    (
        f,
        impl,
        if impl in ("", "reference")
            relpath(f, LK_TEST_DIR)
        else
            "$(relpath(f, LK_TEST_DIR)) [$impl]"
        end
    )
    for f in LK_TEST_FILES for impl in (
        if haskey(LK_TERM_SCOPES, f)
            lk_job_impls(
                relpath(f, LK_TEST_DIR),
                lk_units_impls(LK_TERM_SCOPES[f][1], LK_TERM_TYPES, LK_TERM_IMPLS),
                get(ENV, "LOGICKERNEL_FILE_GROUP", ""),
                get(ENV, "LOGICKERNEL_TERM_ONLY", "")
            )
        else
            ("",)
        end
    )
]
const LK_SHARD_DIR = get(ENV, "LOGICKERNEL_SHARD_DIR", "")
const LK_SHARD_ID = get(ENV, "LOGICKERNEL_SHARD_ID", "")
const LK_SHARD = !isempty(LK_SHARD_DIR)
const LK_REPLAY = get(ENV, "LOGICKERNEL_REPLAY", "")
# ONE TERM TYPE PER PROCESS (CI's evidence.yml; user, 2026-10-13): LOGICKERNEL_TERM_ONLY=<impl> runs
# that implementation's units alone — the files that are not term-generic go with the reference —
# so three CI jobs run the suite in parallel. Each job writes the units it ran and the full list
# (LOGICKERNEL_UNITS_OUT), and tools/evidence_ci.py checks that the three lists PARTITION the full
# one: a filter that dropped a unit must not read as green.
const LK_TERM_ONLY = get(ENV, "LOGICKERNEL_TERM_ONLY", "")
isempty(LK_TERM_ONLY) || LK_TERM_ONLY in LK_TERM_IMPLS ||
    error(
        "LOGICKERNEL_TERM_ONLY=$(repr(LK_TERM_ONLY)): expected one of $(join(LK_TERM_IMPLS, ", "))"
    )
isempty(LK_TERM_ONLY) || (!LK_SHARD && isempty(LK_REPLAY) && LK_TERM_TYPES == "all") ||
    error(
        "LOGICKERNEL_TERM_ONLY is for a whole run on every term type: not with shards, a replay or LOGICKERNEL_TERM_TYPES=chunk"
    )
"Whether a unit of implementation `impl` (`\"\"`: not term-generic) runs in this process."
lk_term_only(impl)::Bool =
    isempty(LK_TERM_ONLY) || impl == LK_TERM_ONLY ||
    (isempty(impl) && LK_TERM_ONLY == first(LK_TERM_IMPLS))
# THE CI SLICES (D-0059, 2026-10-20; test/ci_slices.jl): LOGICKERNEL_FILE_GROUP=k/G runs the files of
# group k — every unit of each, or under LOGICKERNEL_TERM_ONLY that type's — and never the static
# analysis, which runs in LOGICKERNEL_SA_SHARD=k/N jobs of its own: such a process runs that ONE unit
# (its k-th slice, test/static_analysis_body.jl). Each job writes the units it ran with their pass
# counts (LOGICKERNEL_UNITS_OUT), and tools/evidence_ci.py checks that the jobs PARTITION the suite.
const LK_SA_FILE = joinpath(LK_TEST_DIR, "test_static_analysis.jl")
const LK_GROUPED = !isempty(get(ENV, "LOGICKERNEL_FILE_GROUP", ""))
const LK_FILE_GROUP = lk_slice("LOGICKERNEL_FILE_GROUP")
const LK_SA_ONLY = !isempty(get(ENV, "LOGICKERNEL_SA_SHARD", ""))
const LK_SLICED = LK_GROUPED || LK_SA_ONLY
LK_SLICED && (LK_SHARD || !isempty(LK_REPLAY) || LK_TERM_TYPES != "all") &&
    error(
        "LOGICKERNEL_FILE_GROUP / LOGICKERNEL_SA_SHARD slice a whole CI run: not with shards, a replay or LOGICKERNEL_TERM_TYPES=chunk"
    )
LK_GROUPED && LK_SA_ONLY &&
    error(
        "LOGICKERNEL_FILE_GROUP and LOGICKERNEL_SA_SHARD together: a job is one or the other"
    )
LK_SA_ONLY && !(LK_TERM_ONLY in ("", first(LK_TERM_IMPLS))) &&
    error(
        "LOGICKERNEL_SA_SHARD with LOGICKERNEL_TERM_ONLY=$LK_TERM_ONLY: the static analysis is the reference type's"
    )
"Each test file's CI group (all but the static analysis), the same in every job."
const LK_GROUP_OF = lk_file_groups(
    [relpath(f, LK_TEST_DIR) for f in LK_TEST_FILES if f != LK_SA_FILE], LK_FILE_GROUP[2],
    lk_unit_costs(lk_costs_path(LK_TEST_DIR))   # CI.yml's Pkg.test jobs name their own table
)
"Whether file `f`'s units are in this process's slice."
lk_in_slice_file(f)::Bool =
    if LK_SA_ONLY
        f == LK_SA_FILE
    elseif LK_GROUPED
        f != LK_SA_FILE && LK_GROUP_OF[relpath(f, LK_TEST_DIR)] == LK_FILE_GROUP[1]
    else
        true
    end
# Costliest first, for the shards' queue: the static-analysis gate (JET, AllocCheck), then the live
# swipl differentials, then the rest — measured costs replace this order once the [unit] timings exist.
_lk_cost_rank(label) =
    occursin("static_analysis", label) ? 0 : (occursin("_swipl", label) ? 1 : 2)
"The units this process runs, in its order."
const LK_RUN = if LK_SHARD
    sort(LK_UNITS; by=u -> _lk_cost_rank(u[3]))
elseif !isempty(LK_REPLAY)
    let byname = Dict(u[3] => u for u in LK_UNITS)
        [byname[split(l, '\t')[2]] for l in eachline(LK_REPLAY) if !isempty(strip(l))]
    end
else
    filter(u -> lk_term_only(u[2]) && lk_in_slice_file(u[1]), LK_UNITS)
end
"The units of packages/xpce (test/xpce_units.jl): each file on the reference type, in a process of its own; none in most runs."
const LK_XPCE_UNITS = lk_xpce_wanted() ? lk_xpce_files(LK_TEST_DIR) : String[]
"Their weights."
const LK_XPCE_COSTS = lk_unit_costs(joinpath(LK_TEST_DIR, "xpce_costs.tsv"))
"The term type whose file jobs run each of them (test/xpce_units.jl `lk_xpce_terms`)."
const LK_XPCE_TERMS = lk_xpce_terms(LK_XPCE_UNITS, LK_XPCE_COSTS, LK_TERM_IMPLS)
"Those of this process's term type and file group: they run side by side, the other units do not."
const LK_XPCE_RUN = if LK_GROUPED
    lk_xpce_slice(
        LK_XPCE_UNITS, LK_XPCE_TERMS, LK_XPCE_COSTS, LK_TERM_ONLY, LK_FILE_GROUP...
    )
else
    String[]
end
"The units an earlier child of this CI file group finished, or that ended it (test/ci_resume.jl); empty in a first or only process."
const LK_FINISHED = lk_progress(LK_PROGRESS)[1]
const LK_RESIDENT_LIMIT = lk_resident_limit()
"Claim unit `i` of the shards' queue: an atomic `mkdir`, so exactly one shard gets each unit."
lk_claim(i::Int)::Bool =
    try
        mkdir(joinpath(LK_SHARD_DIR, "claims", string(i)))
        true
    catch
        false
    end
let nall = count(v -> v[1] === :all, values(LK_TERM_SCOPES))
    println(
        "  term types: ",
        LK_TERM_TYPES,
        " — ",
        if LK_TERM_TYPES == "all"
            "every term-generic file on every implementation"
        else
            "$nall of $(length(LK_TERM_SCOPES)) term-generic files on every implementation, the rest on the reference"
        end
    )
end
if LK_SHARD
    write(joinpath(LK_SHARD_DIR, "units_total"), string(length(LK_RUN)))
    write(joinpath(LK_SHARD_DIR, "types_" * LK_SHARD_ID), LK_TERM_TYPES * "\n")  # _check_run
    println("  shard ", LK_SHARD_ID, " of a run with ", length(LK_RUN), " units")
elseif !isempty(LK_REPLAY)
    println("  REPLAY of ", LK_REPLAY, ": ", length(LK_RUN), " units, in order")
elseif LK_SLICED
    println(
        "  CI slice: ",
        if LK_SA_ONLY
            "static analysis shard $(ENV["LOGICKERNEL_SA_SHARD"])"
        else
            "file group $(ENV["LOGICKERNEL_FILE_GROUP"])"
        end,
        " — ", length(LK_RUN), " of ", length(LK_UNITS), " units"
    )
end
println(
    "  packages/xpce: ",
    if isempty(LK_XPCE_UNITS)
        "NOT in this run: Evidence runs its test files, packages/xpce/test/on_package.jl one alone"
    else
        "$(length(LK_XPCE_RUN)) of $(length(LK_XPCE_UNITS)) test files, a process each"
    end
)
# which types a file of LK_ONE_TYPE_IN_CI_FILE_JOBS runs where (test/ci_slices.jl): said in every job's log, never a silent cut
for f in LK_ONE_TYPE_IN_CI_FILE_JOBS
    local here = [
        isempty(u[2]) ? first(LK_TERM_IMPLS) : u[2] for
        u in LK_UNITS if relpath(u[1], LK_TEST_DIR) == f
    ]
    println(
        "  one type in a CI file job: ", f, " has units on ", join(here, ", "),
        " in this job",
        if length(here) < length(LK_TERM_IMPLS)
            " (CI file job: Evidence runs it on $(join(LK_TERM_IMPLS, ", ")))"
        else
            ""
        end
    )
end

# Visibility: what each subsystem folder contributes, zeros included.
for d in sort!(filter(isdir, readdir(LK_TEST_DIR; join=true)))
    n = count(f -> startswith(f, d * "/"), LK_TEST_FILES)
    println("  test/", basename(d), ": ", n, " file(s)")
end

# THE ROOT TEST SET IS OPENED BY HAND, not with `@testset`, so its results can be written as JUnit
# XML (Codecov Test Analytics) EVEN WHEN SOMETHING FAILED — a top-level `@testset` throws before
# anyone can read its tree. `Test.finish` below then prints the summary and throws exactly as before.
include("junit_report.jl")
const LK_JUNIT = get(ENV, "LOGICKERNEL_JUNIT", "")
const LK_TS = Test.DefaultTestSet("LogicKernel")
# Julia 1.13's test-set stack is a ScopedValue: `Test.@with_testset` (there is no push_testset).
Test.@with_testset LK_TS begin
    # Positive control on discovery itself: an empty file list would make every check below vacuous.
    @testset "discovery found the package-level files" begin
        rel = [relpath(f, LK_TEST_DIR) for f in LK_TEST_FILES]
        @test "test_package.jl" in rel
        @test "test_lint_globals.jl" in rel
    end
    # …and on the term-generic files: the conformance suite itself must be one of them, or the
    # second implementation is never checked against it.
    @testset "discovery found the term-generic files" begin
        generic = [
            relpath(f, LK_TEST_DIR) for f in LK_TEST_FILES if haskey(LK_TERM_SCOPES, f)
        ]
        @test "core_lang/test_term_interface.jl" in generic
        @test "core_lang/test_unify.jl" in generic
        @test length(generic) >= 20
        @test length(LK_TERM_IMPLS) >= 3
    end
    # How much of each unit is COMPILATION (user, 2026-10-04: "are we using Julia multi
    # threading"): what one process running the units as threads would pay ONCE, and three cold
    # processes pay three times. Julia's own counter, as `@time` reports it.
    Base.cumulative_compile_timing(true)
    ran_rows = Tuple{String, Int, Int, Float64}[]      # (label, passed, broken, seconds): UNITS_OUT
    handed_over = Ref(false)                               # …and another child runs the units left
    for (i, (f, impl, label)) in enumerate(LK_RUN)
        LK_SHARD && !lk_claim(i) && continue                   # another shard took it
        label in LK_FINISHED && continue                       # an earlier child of this group ran it (test/ci_resume.jl)
        if !isempty(ran_rows) && lk_hand_over(LK_PROGRESS, LK_RESIDENT_LIMIT)
            handed_over[] = true
            break
        end
        lk_note(LK_PROGRESS, "start", label)
        # A file before this one may have read the standard input to its end; Julia closes a pipe then, and a `redirect_stdio` of this file
        # could not put it back: the error left the output in that file's place, and nothing after it was seen (GitHub, 31 December).
        isopen(stdin) || redirect_stdin(devnull)
        println("  [unit] ", label, "  starts")                # a job that is cut names its file
        flush(stdout)
        t0 = time_ns()
        c0 = Base.cumulative_compile_time_ns()[1]
        uts = @testset "$label" begin
            # A `module … end` expression, not `Module(name)`: only the former defines the
            # module's own `include`/`eval`, which a test file calling `include(...)` needs.
            name = Symbol("LKTest_", replace(label, r"[^A-Za-z0-9]" => "_"))
            m = Core.eval(Main, Expr(:module, true, name, Expr(:block)))
            if isempty(impl)
                Base.include(m, f)
            else
                withenv(() -> Base.include(m, f), "LOGICKERNEL_TERM" => impl)
            end
            # The leaves' ONE shared empty child vector (src/default_term.jl `_no_children`; user,
            # 2026-10-05) is still empty: every unit is a workload for "nothing pushes to it".
            @test isempty(LogicKernel._no_children(LogicKernel.DefaultTerm))
        end
        lk_note(LK_PROGRESS, "done", label)
        secs = (time_ns() - t0) / 1e9
        csecs = (Base.cumulative_compile_time_ns()[1] - c0) / 1e9
        # …and what the unit ASSERTED, so two runs compare unit by unit, not by a total that two
        # compensating changes could keep equal (user, 2026-10-04: "pass identically before and after")
        tc = Test.get_test_counts(uts)
        npass, nbroken = tc.passes + tc.cumulative_passes, tc.broken + tc.cumulative_broken
        println(
            "  [unit] ", label, "  ", round(secs; digits=1), " s  (compiling ",
            round(csecs; digits=1), " s)  ", npass, " passed, ", nbroken, " broken, ",
            lk_resident() ÷ 2^20, " MB resident"
        )
        push!(ran_rows, (label, npass, nbroken, secs))
        LK_SHARD && open(
            io -> println(
                io,
                i,
                '\t',
                label,
                '\t',
                round(secs; digits=2),
                '\t',
                round(csecs; digits=2),
                '\t',
                npass,
                '\t',
                nbroken
            ),
            joinpath(LK_SHARD_DIR, "seq_$LK_SHARD_ID.tsv"), "a"
        )
    end
    # THE TESTS OF packages/xpce, each in a process of its own (test/xpce_units.jl). The first process compiles the
    # package without coverage for all of them; when that fails no file is started, and the gather misses every unit.
    # A child that handed over leaves them to the last one.
    xpce_todo = handed_over[] ? String[] : filter(!in(LK_FINISHED), LK_XPCE_RUN)
    if !isempty(xpce_todo)
        absent = filter(!lk_xpce_loads, collect(LK_XPCE_LIBS))
        for l in (:libSDL3, :libSDL3_image)
            lk_xpce_loads(l) || println("  [xpce] $l is not on this system: stand-ins only")
        end
        for l in absent
            println("  [xpce] $l IS NOT ON THIS SYSTEM: what needs it is not tested")
        end
        warm_log = tempname()
        t0 = time_ns()
        lk_note(LK_PROGRESS, "start", LK_XPCE_WARM)
        warm = lk_xpce_status(`$(lk_xpce_julia()) -e "using LogicKernel"`, warm_log)
        lk_note(LK_PROGRESS, "done", LK_XPCE_WARM)
        println(
            "  [xpce] the package without coverage: ",
            round((time_ns() - t0) / 1e9; digits=1),
            " s"
        )
        warm == 0 || println(lk_xpce_excerpt(read(warm_log, String)))
        @testset "packages/xpce: the package loads in a process without coverage" begin
            @test warm == 0
        end
        results = lk_xpce_run(
            lk_xpce_child, warm == 0 ? xpce_todo : String[];
            start=f -> lk_note(LK_PROGRESS, "start", f),
            done=f -> lk_note(LK_PROGRESS, "done", f)
        )
        for r in results
            npass, nbroken, inert = something(r.counts, (0, 0, String[]))
            if r.status != 0 || r.counts === nothing
                println("  [xpce] ", r.label, " FAILED (status ", r.status, "); output:")
                println(lk_xpce_excerpt(r.text))
            end
            foreach(p -> println("  [xpce] NOTHING ASSERTED: ", p), inert)
            lacks = filter(!lk_xpce_loads, lk_xpce_libs(r.label))
            npass == 0 && !isempty(lacks) &&
                println("  [xpce] ", r.label, " SKIPPED: no ", join(lacks, ", "))
            println(
                "  [unit] ", r.label, "  ", round(r.secs; digits=1), " s  (own process)  ",
                npass, " passed, ", nbroken, " broken"
            )
            @testset "$(r.label)" begin
                @test r.status == 0
                @test npass > 0 || !isempty(lacks)
            end
            push!(ran_rows, (r.label, npass, nbroken, r.secs))
        end
        flush(stdout)
    end
    # …and the `[alt]` and `[alt_interned]` runs really ran their own types: each counts the
    # compounds it builds, so a selector that fell back to another type — running it twice, green —
    # leaves a count at zero. And the interned type really SHARED: separately built ground twins
    # came back as one object, or the third run proves nothing about sharing. A shard ran only some
    # units, so it writes its counts and the coordinator checks their SUM.
    s = Main.LKAltTerm.alt_stats()
    println("  AltTerm: ", s)            # how much sharing the [alt_interned] runs exercised
    if LK_SHARD
        write(joinpath(LK_SHARD_DIR, "stats_$LK_SHARD_ID"),
            "$(s.compounds_plain) $(s.compounds_interned) $(s.shared)\n")
    elseif isempty(LK_REPLAY) && (!LK_SLICED || !isempty(LK_TERM_ONLY))
        # (under LOGICKERNEL_TERM_ONLY each job checks its own type's count — and that the OTHER
        # types' counts are zero: a job that ran another type's units is caught here. A CI SLICE ran
        # only some files, so it checks only the zeros; tools/evidence_ci.py checks the SUMS of a
        # type's slices, from the `stats` line below)
        @testset "the second implementation was exercised, plain and sharing" begin
            for (n, mine) in (
                (s.compounds_plain, LK_TERM_ONLY in ("", "alt")),
                (s.compounds_interned, LK_TERM_ONLY in ("", "alt_interned")),
                (s.shared, LK_TERM_ONLY in ("", "alt_interned"))
            )
                if !LK_SLICED
                    @test (n > 0) == mine
                elseif !mine
                    @test n == 0
                end
            end
        end
    end
    # THE UNIT LIST (CI, tools/evidence_ci.py): which slice this job is, every unit of the suite with
    # its implementation, those this job ran with what each asserted, and the second type's counts
    let out = get(ENV, "LOGICKERNEL_UNITS_OUT", "")
        rows = String[
            join(("ran", label, np, nb, round(secs; digits=1)), '\t') for
            (label, np, nb, secs) in ran_rows
        ]
        push!(
            rows, join(("stats", s.compounds_plain, s.compounds_interned, s.shared), '\t')
        )
        # a group's list is written by its last child, with the units of those that handed over before it
        if !isempty(LK_PROGRESS)
            lk_keep_rows(LK_PROGRESS, rows)
            rows = lk_joined_rows(LK_PROGRESS)
        end
        # (none when an earlier child ended inside a unit: that unit has no line)
        isempty(out) || handed_over[] || lk_any_ended(LK_PROGRESS) ||
            open(out, "w") do io
                kind = LK_SA_ONLY ? "sa_shard" : (LK_GROUPED ? "file_group" : "none")
                kn = LK_SA_ONLY ? lk_slice("LOGICKERNEL_SA_SHARD") : LK_FILE_GROUP
                println(io, "slice\t", kind, '\t', kn[1], '\t', kn[2], '\t', LK_TERM_ONLY)
                for u in LK_UNITS
                    println(
                        io, "all\t", u[3], '\t', isempty(u[2]) ? first(LK_TERM_IMPLS) : u[2]
                    )
                end
                for f in LK_XPCE_UNITS
                    println(io, "all\t", f, '\t', LK_XPCE_TERMS[f])
                end
                foreach(r -> println(io, r), rows)
            end
    end
end

isempty(LK_JUNIT) || println(
    "  JUnit report: ", write_junit(LK_TS, LK_JUNIT; go_on=(!isempty(LK_FINISHED)))
)
Test.finish(LK_TS)                    # prints the summary; throws if anything failed or errored
assert_no_inert_testsets(LK_TS)
