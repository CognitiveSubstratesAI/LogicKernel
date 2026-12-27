# ORIGINAL: no swipl-devel counterpart — one TREE's side of tools/bench_owed.jl.
#
# Run by the driver only: `julia --project=<tree> tools/bench_owed_worker.jl <tree>`. It loads that
# tree's LogicKernel and serves lines on stdin, answering on stdout with lines that start "LKB ":
#   load <program.pl> <expected.pl>   a fresh engine, both files loaded  -> ok | error <why>
#   calib <seconds>                   calls per sample                   -> <n> | error <why>
#   run <n>                           one sample of n calls              -> <µs> <gc µs> <allocs> <bytes> per call
# Every call runs lkb_run/0, which succeeds only if bench/1 gave swipl's answer.
using LogicKernel
const LK = LogicKernel
include(joinpath(ARGS[1], "test", "term_under_test.jl"))
const T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

struct Engine{G, L, P}
    gd::G
    ld::L
    proc::P
end

"A fresh engine with `program` and `expected` consulted."
function load_engine(program::String, expected::String)
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    for f in (program, expected)
        st, ball = LK.load_file!(gd, ld, f)
        st === :ok || error("load $(basename(f)): $st $ball")
    end
    proc = LK.isCurrentProcedure(sym_key(lk_sym(T, :lkb_run)), 0, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && error("no lkb_run/0")
    return Engine(gd, ld, proc)
end

"Call lkb_run/0 once; throws unless it succeeds (a wrong engine gives no number)."
function call_once(e::Engine)::Nothing
    fid = LK.PL_open_foreign_frame(e.ld)
    a = LK.PL_new_term_refs(e.ld, 1)
    qid = LK.PL_open_query(
        e.gd, e.ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, e.proc, a
    )
    rc = LK.PL_next_solution(e.gd, e.ld, qid)
    LK.PL_close_query(e.ld, qid)
    LK.PL_close_foreign_frame(e.ld, fid)
    (rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST) ||
        error("bench/1 did not give swipl's answer (query status $rc)")
    return nothing
end

"Wall µs, GC µs, allocations and bytes, each per call, over `n` calls."
function sample(e::Engine, n::Int)::NTuple{4, Float64}
    g0 = Base.gc_num()
    t0 = time_ns()
    for _ in 1:n
        call_once(e)
    end
    t = time_ns() - t0
    d = Base.GC_Diff(Base.gc_num(), g0)
    return (t / n / 1e3, d.total_time / n / 1e3, Base.gc_alloc_count(d) / n, d.allocd / n)
end

"Calls per sample: doubled until one sample takes `seconds`."
function calibrate(e::Engine, seconds::Float64)::Int
    call_once(e)                                        # warm-up (compiles)
    n = 1
    while sample(e, n)[1] * n < seconds * 1e6
        n *= 2
    end
    return n
end

"Answer the driver's lines until stdin closes."
function serve()::Nothing
    engine = nothing
    for line in eachline(stdin)
        words = split(line, ' ')
        reply = try
            if words[1] == "load"
                engine = Base.invokelatest(load_engine, String(words[2]), String(words[3]))
                "ok"
            elseif words[1] == "calib"
                string(Base.invokelatest(calibrate, engine, parse(Float64, words[2])))
            else
                join(Base.invokelatest(sample, engine, parse(Int, words[2])), ' ')
            end
        catch e
            "error " * replace(first(sprint(showerror, e), 300), '\n' => ' ')
        end
        println("LKB ", reply)
        flush(stdout)
    end
    return nothing
end

serve()
