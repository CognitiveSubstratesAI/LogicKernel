#!/usr/bin/env julia
# tools/bench_tl1.jl — THR-TL1's PERFORMANCE CHECK: what moving `reload.generation` from the database to the local data
# (read through `GET_LD`, a task-local slot) and binding `GET_LD` in `PL_next_solution` costs. ORIGINAL (no swipl-devel
# counterpart): a before/after harness, run once on the thread-local step's tree; WRITTEN, NOT RUN when it was committed.
#
#   julia --project=. tools/bench_tl1.jl                  # every case, old and new alternating in batches of 5
#   julia --project=. tools/bench_tl1.jl --runs=N         # samples per variant (default 30)
#   julia --project=. tools/bench_tl1.jl --variant=old    # only the old variant (or `new`): the switch
#   julia --project=. tools/bench_tl1.jl --ungated        # without the one-julia-process check (the header says so)
#   julia --project=. tools/bench_tl1.jl hasClauses       # the cases whose name contains the text
#
# THE SWITCH. One tree holds one implementation, so the OLD variant of each row is written here, beside the new one, from the
# text it had before THR-TL1: `LD->reload.generation` read from a database field (a `Ref` here, `OLD_RG`), and
# `PL_next_solution` without the `GLOBAL_LD`/`TLD_set_LD` save and restore (`_pns_old`: the same loop around
# `PL_next_solution_guarded`). The NEW variant calls the kernel's own functions. Both sides of a row do the same work apart from
# that difference; alternate batches (`BATCH`), one process, as tools/bench.jl does (its method: warm-up samples, N doubled until
# a sample takes `SAMPLE_S`, wall µs, GC µs and allocations per call, median and IQR).
#
# THRESHOLDS (DefaultTerm; the audit's, D-1004): the GROUP median of the new/old wall ratios over the rows marked `gate` must not
# exceed 1.10, and no `gate` row may exceed 1.30. The row to watch is `pns_entry`: `PL_next_solution` now does one IdDict
# get and two sets per call. The rows marked `info` (`tls_roundtrip`) isolate one mechanism and are not in the verdict.
# On this machine timing differences under ~20 % between two trees cannot be resolved (tools/bench.jl): ALLOCATIONS per call
# decide when a ratio is inside the noise; the verdict line prints both.
using Dates
using LogicKernel
const LK = LogicKernel
const BT = LK.DefaultTerm

const SAMPLE_S = 0.1
const WARMUP = 5
const BATCH = 5
const RUNS_DEFAULT = 30
const GROUP_LIMIT = 1.10
const ROW_LIMIT = 1.30

"The other julia processes, `pid command line` each (this one excluded)."
function _other_julias()::Vector{String}
    out = String[]
    for d in readdir("/proc")
        pid = tryparse(Int, d)
        (pid === nothing || pid == getpid()) && continue
        comm, cmd = try
            (
                String(strip(read("/proc/$d/comm", String))),
                strip(replace(read("/proc/$d/cmdline", String), '\0' => ' '))
            )
        catch
            continue                                    # it exited meanwhile
        end
        startswith(comm, "julia") && push!(out, "$pid $(first(cmd, 100))")
    end
    return out
end

# ── fixtures: a static and a dynamic predicate, and the engines ─────────────────────────────────
_a(x::Symbol) = LK.sym_term(BT, x)
const GD = LK.PL_global_data{BT}()
const LD = LK.PL_local_data{BT}(GD)
const USER = LK.MODULE_user(GD)

"A predicate `name/1` holding `n` facts `name(1..n)`, dynamic when `dyn`."
function _make_pred(name::Symbol, n::Int, dyn::Bool)::LK.Procedure{BT}
    proc = LK.lookupProcedure(_a(name), 1, USER)
    dyn && LK.setDynamicDefinition!(proc.definition, true)
    for i in 1:n
        head = LK.mk_expr(BT, BT[_a(name), LK.gnd_term(BT, i)])
        cl = LK.compileClause(GD, LD, head, nothing, proc, USER)
        LK.assertDefinition!(GD, proc.definition, cl, LK.CL_END)
    end
    return proc
end
const P_STATIC = _make_pred(:tl1s, 100, false)
const P_DYNAMIC = _make_pred(:tl1d, 100, true)
const P_QUERY = _make_pred(:tl1q, 1, false)               # `tl1q(1)`: the query's one deterministic answer
const D_STATIC = P_STATIC.definition
const D_DYNAMIC = P_DYNAMIC.definition

# ── OLD variants: the text before THR-TL1 ───────────────────────────────────────────────────────
"The database field `reload_generation` stood in before THR-TL1 (no reload in progress)."
const OLD_RG = Ref{LK.gen_t}(LK.GEN_INVALID)

"`hasClausesDefinition` as it read before THR-TL1: `reload_generation` from the database field."
function _old_has_clauses(
    gd::LK.PL_global_data{BT}, def::LK.Definition{BT}
)::Union{Nothing, LK.ClauseRef{BT}}
    if (def.flags & (LK.P_FOREIGN | LK.P_THREAD_LOCAL)) == 0 &&
        def.impl_clauses.first_clause !== nothing
        if (def.flags & LK.P_DIRTYREG) == 0 && (def.flags & LK.P_DYNAMIC) == 0 &&
            OLD_RG[] == LK.GEN_INVALID
            return def.impl_clauses.first_clause
        else
            generation = LK.global_generation(gd)
            c = def.impl_clauses.first_clause
            while c !== nothing
                cl = c.clause::LK.Clause{BT}
                LK.visibleClauseCNT(cl, generation, OLD_RG[]) && break
                c = c.next
            end
            return c
        end
    end
    return nothing
end

"`PL_next_solution` as it was before THR-TL1: the same retry loop, no current-local-data save and restore."
function _pns_old(gd::LK.PL_global_data{BT}, ld::LK.PL_local_data{BT}, qid::Int)::Int
    except = false
    while true
        try
            return LK.PL_next_solution_guarded(gd, ld, qid, except)
        catch e
            if e isa LK.PrologThrow
                except = true
            else
                LK._abandon_query(ld, qid)
                rethrow()
            end
        end
    end
end

# ── the rows: (name, old closure, new closure, gate or info) ────────────────────────────────────
const READS = 1000                                  # reads per call of the two rgen rows (one read is below the timer)

function _old_rgen_reads()::Int
    s = 0
    for _ in 1:READS
        s += OLD_RG[] == LK.GEN_INVALID ? 1 : 0
    end
    return s
end

function _new_rgen_reads()::Int
    s = 0
    for _ in 1:READS
        s += LK._ld_reload_generation(GD) == LK.GEN_INVALID ? 1 : 0
    end
    return s
end

"Run `f` with `LD` the task's current local data, as `PL_next_solution` does (GET_LD bound)."
function _bound(f)::Int
    saved = LK.GLOBAL_LD()
    LK.TLD_set_LD(LD)
    try
        return f()
    finally
        LK.TLD_set_LD(saved)
    end
end

function _old_has_static()::Int
    n = 0
    for _ in 1:READS
        n += _old_has_clauses(GD, D_STATIC) === nothing ? 0 : 1
    end
    return n
end

function _new_has_static()::Int
    n = 0
    for _ in 1:READS
        n += LK.hasClausesDefinition(GD, D_STATIC) === nothing ? 0 : 1
    end
    return n
end

function _old_has_dynamic()::Int
    n = 0
    for _ in 1:READS
        n += _old_has_clauses(GD, D_DYNAMIC) === nothing ? 0 : 1
    end
    return n
end

function _new_has_dynamic()::Int
    n = 0
    for _ in 1:READS
        n += LK.hasClausesDefinition(GD, D_DYNAMIC) === nothing ? 0 : 1
    end
    return n
end

"One query of `tl1q/1` through `next`: open a foreign frame and the query, the one answer, close both."
function _query(next)::Int
    fid = LK.PL_open_foreign_frame(LD)
    args = LK.PL_new_term_refs(LD, 1)
    qid = LK.PL_open_query(GD, LD, nothing, LK.PL_Q_NORMAL, P_QUERY, args)
    n = 0
    while next(GD, LD, qid) == LK.PL_S_TRUE
        n += 1
    end
    LK.PL_close_query(LD, qid)
    LK.PL_close_foreign_frame(LD, fid)
    return n
end

_old_pns()::Int = _query(_pns_old)
_new_pns()::Int = _query(LK.PL_next_solution)

function _old_tls()::Int
    s = 0
    for _ in 1:READS
        s += LD.GD === GD ? 1 : 0
    end
    return s
end

function _new_tls()::Int
    s = 0
    for _ in 1:READS
        saved = LK.GLOBAL_LD()
        LK.TLD_set_LD(LD)
        LK.TLD_set_LD(saved)
        s += saved === nothing ? 1 : 0
    end
    return s
end

const ROWS = [
    ("rgen_read_outside_query", _old_rgen_reads, _new_rgen_reads, :gate),
    ("rgen_read_in_query", _old_rgen_reads, () -> _bound(_new_rgen_reads), :gate),
    ("hasClauses_static", _old_has_static, _new_has_static, :gate),
    ("hasClauses_static_in_query", _old_has_static, () -> _bound(_new_has_static), :gate),
    ("hasClauses_dynamic_walk", _old_has_dynamic, _new_has_dynamic, :gate),
    ("pns_entry", _old_pns, _new_pns, :gate),
    ("tls_roundtrip", _old_tls, _new_tls, :info)
]

# ── sampling: one process, alternating batches of BATCH, as tools/bench.jl ──────────────────────
"One sample of `n` calls of `f`: (wall µs, GC µs, allocations), each per call."
function _sample(f, n::Int)::NTuple{3, Float64}
    g0 = Base.gc_num()
    gt0 = Base.gc_time_ns()
    t0 = time_ns()
    for _ in 1:n
        f()
    end
    t = time_ns() - t0
    gt = Base.gc_time_ns() - gt0
    a = Base.gc_alloc_count(Base.GC_Diff(Base.gc_num(), g0))
    return (t / n / 1e3, gt / n / 1e3, a / n)
end

function _median_iqr(xs::Vector{Float64})::Tuple{Float64, Float64}
    v = sort(xs)
    q(t) = (h=(length(v) - 1) * t + 1; lo=floor(Int, h); hi=min(lo + 1, length(v));
        v[lo] + (h - lo) * (v[hi] - v[lo]))
    return q(0.5), q(0.75) - q(0.25)
end

"Per row: `runs` samples of the old and of the new side in alternating batches; `(old, new)` sample vectors."
function _row_samples(
    fo, fn, runs::Int, variants::Set{Symbol}
)::Tuple{Vector{NTuple{3, Float64}}, Vector{NTuple{3, Float64}}}
    fo() == fo() || error("bench_tl1: the old side of a row is not deterministic")
    fn()
    n = 1
    while first(_sample(fn, n)) * n < SAMPLE_S * 1e6
        n *= 2
    end
    for _ in 1:WARMUP
        :old in variants && _sample(fo, n)
        :new in variants && _sample(fn, n)
    end
    so, sn = NTuple{3, Float64}[], NTuple{3, Float64}[]
    need_old, need_new = :old in variants, :new in variants
    while (need_old && length(so) < runs) || (need_new && length(sn) < runs)
        k = min(BATCH, runs - (need_old ? length(so) : length(sn)))
        if need_old
            GC.gc()
            append!(so, [_sample(fo, n) for _ in 1:k])
        end
        if need_new
            GC.gc()
            append!(sn, [_sample(fn, n) for _ in 1:k])
        end
    end
    return so, sn
end

function main(args)
    ungated = "--ungated" in args
    others = _other_julias()
    if !ungated && !isempty(others)
        println("bench_tl1: refusing, other julia processes live (use --ungated): ", join(others, "; "))
        return 1
    end
    k = findfirst(a -> startswith(a, "--runs="), args)
    runs = k === nothing ? RUNS_DEFAULT : parse(Int, split(args[k], '=')[2])
    v = findfirst(a -> startswith(a, "--variant="), args)
    variants = if v === nothing
        Set([:old, :new])
    else
        Set([Symbol(split(args[v], '=')[2])])
    end
    filt = filter(a -> !startswith(a, "--"), args)
    rows = [r for r in ROWS if isempty(filt) || any(f -> occursin(f, r[1]), filt)]
    isempty(rows) && error("tools/bench_tl1.jl: no row matches $(filt)")
    sha = try
        readchomp(`git -C $(dirname(@__DIR__)) rev-parse --short HEAD`)
    catch
        "nogit"
    end
    stamp = Dates.format(Dates.now(Dates.UTC), "yyyymmddTHHMMSS")
    out = joinpath(@__DIR__, "bench_results", "$(stamp)Z_tl1_$(sha).tsv")
    io = open(out, "w")
    println(io, "# bench_tl1 $(sha) runs=$(runs) variants=$(join(sort!(collect(variants)), ',')) ",
        ungated ? "UNGATED" : "gated (no other julia process)", " julia=", VERSION)
    println(io, "row\tvariant\twall_us\tgc_us\tallocs")
    println("row                          old µs (IQR)       new µs (IQR)     ratio   allocs old/new")
    gate_ratios = Float64[]
    worst = ("", 0.0)
    for (name, fo, fn, kind) in rows
        so, sn = _row_samples(fo, fn, runs, variants)
        for s in so
            println(io, name, "\told\t", s[1], "\t", s[2], "\t", s[3])
        end
        for s in sn
            println(io, name, "\tnew\t", s[1], "\t", s[2], "\t", s[3])
        end
        (isempty(so) || isempty(sn)) && continue
        mo, io_ = _median_iqr([s[1] for s in so])
        mn, in_ = _median_iqr([s[1] for s in sn])
        ao, _ = _median_iqr([s[3] for s in so])
        an, _ = _median_iqr([s[3] for s in sn])
        ratio = mn / mo
        if kind == :gate
            push!(gate_ratios, ratio)
            ratio > worst[2] && (worst = (name, ratio))
        end
        println(
            rpad(name, 28), lpad(string(round(mo; digits=3), " (", round(io_; digits=3), ")"), 18),
            lpad(string(round(mn; digits=3), " (", round(in_; digits=3), ")"), 18),
            lpad(string(round(ratio; digits=3)), 8), "   ", round(ao; digits=2), "/", round(an; digits=2),
            kind == :info ? "   (info)" : ratio > ROW_LIMIT ? "   OVER ROW LIMIT" : ""
        )
    end
    close(io)
    if !isempty(gate_ratios)
        gm, _ = _median_iqr(gate_ratios)
        ok = gm <= GROUP_LIMIT && worst[2] <= ROW_LIMIT
        println(
            "VERDICT ", ok ? "WITHIN" : "OVER", ": group median ", round(gm; digits=3), " (limit ", GROUP_LIMIT,
            "), worst row ", worst[1], " ", round(worst[2]; digits=3), " (limit ", ROW_LIMIT, ")"
        )
    end
    println("raw samples: ", out)
    return 0
end

exit(main(ARGS))
