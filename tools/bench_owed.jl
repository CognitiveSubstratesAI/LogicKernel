# ORIGINAL: no swipl-devel counterpart — the benches owed before a land: TWO TREES on the same programs.
#
#   julia tools/bench_owed.jl <treeA> <treeB> [case-substring ...]
#
# A tree is a LogicKernel checkout with its project instantiated; A is the base, B the candidate.
# The programs (tools/bench_owed/*.pl, each defines bench/1) are read from THIS checkout, so neither
# tree needs them. swipl (from PATH) gives each program's expected answer and its inference count;
# every timed call in both trees checks the answer. Per case: 30 samples per tree, in batches of 5
# alternating A and B (BA on every second round); median and IQR of wall µs per call, and the
# allocations and bytes per call (on a shared machine the allocations decide). "Minf/s" is swipl's
# inference count over the tree's median time. A case stops taking batches after CASE_SECONDS.
# Run it on a quiet machine, inside the usual capped scope.
const HERE = @__DIR__
const PROGRAMS = joinpath(HERE, "bench_owed")
const WORKER = joinpath(HERE, "bench_owed_worker.jl")
const BATCH = 5
const BATCHES = 6
const SAMPLE_SECONDS = 0.2
const CASE_SECONDS = 50.0
const HANG_SECONDS = 180.0

"Refuse a Julia other than the pinned one (tools/WARM_JULIA_VERSION)."
function check_julia()::Nothing
    want = String(first(split(read(joinpath(HERE, "WARM_JULIA_VERSION"), String))))
    string(VERSION) == want || error("julia $VERSION, the pin is $want")
    return nothing
end

"swipl's answer to bench/1 of `program`, as writeq text, and the inferences of one call."
function swipl_expected(program::String)::Tuple{String, Int}
    goal =
        "consult('$program'), statistics(inferences, I0), bench(R), " *
        "statistics(inferences, I1), I is I1 - I0, writeq(R), nl, write(I), nl"
    out = read(`swipl -q -f none -F none -g $goal -t halt`, String)
    lines = split(chomp(out), '\n')
    length(lines) == 2 || error("swipl gave no answer for $(basename(program))")
    return (String(lines[1]), parse(Int, lines[2]))
end

"Write the check file of one case into `dir`."
function expected_file(dir::String, name::String, answer::String)::String
    f = joinpath(dir, name * "_expected.pl")
    write(f, "lkb_expected($answer).\nlkb_run :- lkb_expected(E), bench(R), R == E.\n")
    return f
end

"Start the worker of `tree`."
function start_worker(tree::String)::Base.Process
    cmd = `$(Base.julia_cmd()) --startup-file=no --project=$tree $WORKER $tree`
    return open(pipeline(cmd; stderr=stderr), "r+")
end

"Send `line` to worker `p` and return its answer; a worker silent for HANG_SECONDS is killed."
function ask(p::Base.Process, line::String)::String
    println(p, line)
    flush(p)
    watchdog = Timer(_ -> kill(p), HANG_SECONDS)
    try
        while !eof(p)
            r = readline(p)
            if startswith(r, "LKB ")
                r = String(r[5:end])
                startswith(r, "error ") && error(r)
                return r
            end
        end
        error("worker ended (or hung for $HANG_SECONDS s) on: $line")
    finally
        close(watchdog)
    end
end

"Linear-interpolation quantile `q` of `xs`."
function quantile_of(xs::Vector{Float64}, q::Float64)::Float64
    s = sort(xs)
    h = (length(s) - 1) * q + 1
    lo = floor(Int, h)
    hi = min(lo + 1, length(s))
    return s[lo] + (h - lo) * (s[hi] - s[lo])
end

"Up to BATCHES×BATCH samples per worker, alternating; each sample is (µs, gc µs, allocs, bytes)."
function interleaved(
    workers::Vector{Base.Process}, calls::Vector{Int}
)::Vector{Vector{Vector{Float64}}}
    samples = [Vector{Float64}[] for _ in workers]
    t0 = time()
    for round in 1:BATCHES
        for i in (isodd(round) ? (1, 2) : (2, 1)), _ in 1:BATCH
            reply = ask(workers[i], "run $(calls[i])")
            push!(samples[i], parse.(Float64, split(reply)))
        end
        time() - t0 > CASE_SECONDS && break
    end
    return samples
end

"One report line for one tree."
function report_side(label::String, s::Vector{Vector{Float64}}, inferences::Int)::Nothing
    col(k::Int) = Float64[x[k] for x in s]
    us = col(1)
    med = quantile_of(us, 0.5)
    iqr = quantile_of(us, 0.75) - quantile_of(us, 0.25)
    println(
        "  ", label, " n=", length(s), " median_us=", round(med; digits=2),
        " iqr_us=", round(iqr; digits=2),
        " gc_us=", round(quantile_of(col(2), 0.5); digits=2),
        " allocs=", round(Int, quantile_of(col(3), 0.5)),
        " bytes=", round(Int, quantile_of(col(4), 0.5)),
        " Minf/s=", round(inferences / med; digits=2)
    )
    return nothing
end

"Bench one program in both trees; false if it gave no numbers."
function run_case(workers::Vector{Base.Process}, program::String, dir::String)::Bool
    name = splitext(basename(program))[1]
    try
        answer, inferences = swipl_expected(program)
        expected = expected_file(dir, name, answer)
        for w in workers
            ask(w, "load $program $expected")
        end
        calls = [parse(Int, ask(w, "calib $SAMPLE_SECONDS")) for w in workers]
        samples = interleaved(workers, calls)
        println(name, "  (swipl inferences per call: ", inferences, ")")
        report_side("A", samples[1], inferences)
        report_side("B", samples[2], inferences)
        med(s) = quantile_of(Float64[x[1] for x in s], 0.5)
        println("  B/A time=", round(med(samples[2]) / med(samples[1]); digits=3))
        return true
    catch e
        println(name, "  NO NUMBERS: ", first(sprint(showerror, e), 300))
        return false
    end
end

"The programs whose name contains one of `filters` (all, when empty)."
function selected(filters::Vector{String})::Vector{String}
    all_programs = filter(endswith(".pl"), readdir(PROGRAMS; join=true))
    isempty(filters) && return all_programs
    return filter(p -> any(f -> occursin(f, basename(p)), filters), all_programs)
end

"Run the driver; exit status 1 if any case gave no numbers."
function main(args::Vector{String})::Int
    length(args) >= 2 || error("usage: bench_owed.jl <treeA> <treeB> [case ...]")
    check_julia()
    trees = [abspath(args[1]), abspath(args[2])]
    programs = selected(args[3:end])
    isempty(programs) && error("no case matches")
    println("A = ", trees[1], "\nB = ", trees[2])
    failed = 0
    mktempdir() do dir
        workers = [start_worker(t) for t in trees]
        for program in programs
            if any(process_exited, workers)
                workers = [start_worker(t) for t in trees]
            end
            run_case(workers, program, dir) || (failed += 1)
        end
        foreach(close, workers)
    end
    println("cases=", length(programs), " without_numbers=", failed)
    return failed == 0 ? 0 : 1
end

exit(main(String.(ARGS)))
