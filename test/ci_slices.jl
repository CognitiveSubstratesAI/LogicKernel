# ORIGINAL: the CI slices (D-0059, 2026-10-20) — no swipl-devel counterpart.
# test/ci_slices.jl — the two ways CI spreads ONE run of the suite over several runners, read in one
# place (test/runtests.jl and test/static_analysis_body.jl include it):
#
#   LOGICKERNEL_FILE_GROUP=k/G   the k-th of G groups of test files (test/runtests.jl); the static
#                                analysis is in no group — it runs in jobs of its own:
#   LOGICKERNEL_SA_SHARD=k/N     the k-th of N slices of the static analysis: every N-th manifest entry
#                                and every N-th of its one-off gates (test/static_analysis_body.jl)
#
# Unset, each is `(1, 1)`: everything, as locally and in main's unsharded `analysis` job. Each job
# writes what it ran, and tools/evidence_ci.py checks that the jobs TOGETHER ran every unit exactly
# once and the shards every manifest entry — a slice that silently ran nothing must not read as green.
# THE GROUPS are balanced by test/unit_costs.tsv (seconds per file, all term types; the Verdict
# table's artifact `unit-costs` is the measured replacement): the costliest file first, each into the
# group with the least cost so far; a file with no cost counts as the median.
# CI.yml's Pkg.test jobs balance by THEIR OWN table, test/pkgtest_costs.tsv (LOGICKERNEL_COSTS_TABLE; measured under
# coverage, tools/pkgtest_costs.py turns the pkgtest gather's `unit-costs` notice into it): Evidence's costs, no
# coverage, left the `Julia 1` groups at 1004 / 483 / 559 s (A-0054). `lk_costs_path` names the table to read.

"`(k, n)` from `\"k/n\"` in `ENV[name]`, `(1, 1)` when it is unset or empty; anything else is an error."
function lk_slice(name::AbstractString)::Tuple{Int, Int}
    s = get(ENV, name, "")
    isempty(s) && return (1, 1)
    m = match(r"^([1-9][0-9]*)/([1-9][0-9]*)$", s)
    k, n = m === nothing ? (0, 0) : (parse(Int, m[1]), parse(Int, m[2]))
    1 <= k <= n || error("$name=$(repr(s)): expected k/n with 1 ≤ k ≤ n")
    return (k, n)
end

"Whether item `i` (1-based) is in slice `kn = (k, n)`: every n-th, from the k-th."
lk_in_slice(i::Integer, kn::Tuple{Int, Int})::Bool = (i - 1) % kn[2] == kn[1] - 1

"""
THE STATIC ANALYSIS' PER-ENTRY SLICES, WEIGHTED (audit D-1148 item 2). One-off gates (`_SA_PARTS`) sit in shard
`(j-1)%N+1` and cost very unequal times: with `SA_SHARDS = 9`, shard 2 holds `jet_package` (~2900 s) and shard 4
`coverage` (~2000 s) while the other parts take seconds to a few minutes, so the plain every-N-th rule left shard 2
at 3926 s of a 75-min job (70.7 min, run 46425793916) and the rest at 1100-1700 s. The per-entry gates (JET's
dispatch check, AllocCheck) therefore follow a weighted cycle for the N that has a table here: entry `i` goes to
the shard whose block of `LK_SA_ENTRY_WEIGHTS[N]` holds `(i-1) % sum(weights)`; the weights are the shards'
shares of the entries, every one >= 1 so no shard analyses nothing. Any other N (1, and the 9/1000000 of
tools/mutate_sa_part.sh) is the plain every-N-th rule, `lk_in_slice`.

N = 9 is the table of CI.yml's and ci-compile.yml's shards. N = 18 is Evidence's (audit D-1323, D-1599), derived from the
measured shard times of Evidence run 50815366652 on main 1665bb13d (its `unit` lines, the shards' `partsecs` lines) and of
run 47988283366. Analysis seconds of shards 1..9 at N = 9 (weights 5 1 5 2 5 5 5 6 6; 1045 / 209 / 1045 / 418 / 1045 / 1045 /
1045 / 1249 / 1248 dispatch entries): 7069 5589 2305 3383 6243 2751 3726 7291 4173 (run 50815366652; job minutes 122.3 96.9
43.5 60.6 107.8 50.2 66.3 126.0 73.8) and 2428 3152 3158 3378 6478 3178 7614 7589 7161 (run 47988283366). The entry count
explains little of it (r = 0.13 in the first run, 0.56 in the second, same-weight shards from 2305 to 7291 s), so the model is
a pooled line over both runs, analysis s less its one-off part ~ 2836 + 433 * (9-table weight), i.e. ~2836 s of fixed JET cost
per process plus ~123 s per weight unit of the 18-table (141 units = every entry once); the residual spread is 1813 s (1 sd),
which no table removes. One-off parts of run 50815366652 (`partsecs`): jet_package 272 s, call_path 165 s, every other one
under 3 s (coverage 2.4 s: the ~2000 s the 9-table was derived from were inferences). So at N = 18 every shard takes weight 8
but shard 2 (jet_package: 272 s = 2.2 units) with 6 and shard 7 (call_path: 165 s = 1.3 units) with 7. Predicted job time
(analysis + ~260 s of setup: the job minutes less the `unit` seconds of run 50815366652 are 225-305 s): ~68 min for every
shard, 1 sd ~30 min, against 43.5-126 min for the 9 shards of run 50815366652.
Shards 2 and 4 have 3 and 11, not 6 and 8 (2026-12-26): entries 5941 and 5942 are the run loop, `PL_next_solution_guarded`, on two term
types, 1566 and 1843 s in run 51813203327, 4197 and 3983 s in run 51826313087, and stood both in shard 3 (67 to 149 min of the
job's 180; the median shard 12). The boundary of shards 3 and 4 runs between them now;
shards 5 to 18 and 1 keep their entries.
"""
const LK_SA_ENTRY_WEIGHTS = Dict{Int, Vector{Int}}(
    9 => [5, 1, 5, 2, 5, 5, 5, 6, 6],
    18 => [8, 3, 8, 11, 8, 8, 7, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8]
)

"Whether per-entry item `i` (1-based) is in static-analysis slice `kn = (k, n)`: the weighted cycle where `n` has one, else `lk_in_slice`."
function lk_in_sa_slice(i::Integer, kn::Tuple{Int, Int})::Bool
    w = get(LK_SA_ENTRY_WEIGHTS, kn[2], nothing)
    w === nothing && return lk_in_slice(i, kn)
    r = (i - 1) % sum(w)
    lo = sum(@view w[1:(kn[1] - 1)])
    return lo <= r < lo + w[kn[1]]
end

"""
THE FILES THAT RUN ON ONE TERM TYPE IN A CI FILE JOB (audit D-1700 item 4), by their name under `test/`. CI.yml's Pkg.test jobs
(a file group, no LOGICKERNEL_TERM_ONLY) run every term type in one job, and three term types of such a file do not fit the
job's 75 minutes; Evidence runs one job a type (LOGICKERNEL_TERM_ONLY) and so runs each of them on ALL types
(test/test_gate_split.jl holds Evidence's `term` matrix equal to LK_TERM_IMPLS). The measurement of g1c_wiring is in the file's
header. The other seven (audit D-1705 item 2) are the next slowest: 5329 s for three types in CI run 51712622773 (lane_d 1131,
s13sigos 1011, body_code 706, s13cunix 650, alloc_gap 634, arith_curfn 606, analyse_variables 596).
"""
const LK_ONE_TYPE_IN_CI_FILE_JOBS = [
    "core_lang/test_g1c_wiring_swipl.jl", "core_lang/test_lane_d_swipl.jl",
    "library/test_s13sigos_swipl.jl", "compile/test_body_code_swipl.jl",
    "library/test_s13cunix_swipl.jl", "core_lang/test_alloc_gap.jl",
    "core_lang/test_arith_curfn_swipl.jl", "compile/test_analyse_variables_swipl.jl"
]

"""
    lk_job_impls(file, impls, group, term_only) -> the implementations `file` (its name under test/) runs on in this job

`group` is LOGICKERNEL_FILE_GROUP and `term_only` LOGICKERNEL_TERM_ONLY, each "" when unset. A CI file job (a group, no type)
runs a file of `LK_ONE_TYPE_IN_CI_FILE_JOBS` on the first type alone; every other run keeps `impls`.
"""
function lk_job_impls(
    file::AbstractString, impls, group::AbstractString, term_only::AbstractString
)
    one = !isempty(group) && isempty(term_only) && file in LK_ONE_TYPE_IN_CI_FILE_JOBS
    return one ? (first(impls),) : impls
end

"Seconds per test file (relative to `test/`) from a `file<TAB>seconds` table, `#` lines skipped."
function lk_unit_costs(path::AbstractString)::Dict{String, Float64}
    costs = Dict{String, Float64}()
    isfile(path) || return costs
    for l in eachline(path)
        (isempty(strip(l)) || startswith(l, '#')) && continue
        f, s = split(l, '\t')
        costs[f] = parse(Float64, s)
    end
    return costs
end

"""
The cost table of this run: `unit_costs.tsv` in `test_dir`, or the table `ENV["LOGICKERNEL_COSTS_TABLE"]` names
(a bare `name.tsv` file of `test_dir`). A named table that is malformed or missing is an error, never a silent
fall back to the other table: the groups of one run's jobs must all come from the same costs.
"""
function lk_costs_path(test_dir::AbstractString)::String
    name = get(ENV, "LOGICKERNEL_COSTS_TABLE", "")
    isempty(name) && return joinpath(test_dir, "unit_costs.tsv")
    occursin(r"^[A-Za-z0-9_]+\.tsv$", name) ||
        error("LOGICKERNEL_COSTS_TABLE=$(repr(name)): expected a bare file name `name.tsv`")
    path = joinpath(test_dir, name)
    isfile(path) ||
        error("LOGICKERNEL_COSTS_TABLE=$(repr(name)): no such file in $test_dir")
    return path
end

"""
The group, `1:G`, of each file in `files` (relative names): longest-processing-time first over
`costs` (a file with none counts as the median, 1.0 with no costs at all), ties to the lower group;
the order is total — cost, then name — so every job computes the same assignment.
"""
function lk_file_groups(
    files::Vector{String}, G::Int, costs::Dict{String, Float64}
)::Dict{String, Int}
    known = sort!([costs[f] for f in files if haskey(costs, f)])
    median = isempty(known) ? 1.0 : known[(length(known) + 1) ÷ 2]
    cost(f) = get(costs, f, median)
    load = zeros(G)
    group = Dict{String, Int}()
    for f in sort(files; by=f -> (-cost(f), f))
        k = argmin(load)
        group[f] = k
        load[k] += cost(f)
    end
    return group
end
