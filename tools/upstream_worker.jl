# ORIGINAL: no swipl-devel counterpart — the kernel side of the upstream test-file measure (.github/workflows/upstream.yml,
# tools/upstream_measure.py): the VM runs' snippet (make_snippet.py, sent through `tools/warm.sh send`), as one process that
# runs a list of files in order, a fresh database each, so the compile of the term type is paid once per shard.
#
#   julia --project=. tools/upstream_worker.jl PROGRESS HARNESS LIST START
#
# LIST has one line per file, `<absolute test file>\t<absolute output file>`; START is the 0-based index to begin at. PROGRESS
# gets `B\t<i>` when file i starts and `E\t<i>\t<seconds>` when it ends: the supervisor (upstream_measure.py) kills this process
# when a file passes its limit and restarts it at the next index, as the VM runs restarted the daemon. The output of a file is
# what the plunit stand-in prints (`TEST ...`, `LK-RESULT ...`), the same text the swipl side prints.
#
# The TERM TYPE comes from the one-word data file tools/upstream_term (`reference`, `alt` or `alt_interned`; a missing file is
# `reference`), unless LOGICKERNEL_TERM is already set, which wins. `alt`/`alt_interned` load test/term_under_test.jl into Main as
# the test files do (it reads LOGICKERNEL_TERM and defines `lk_term_type`); `reference` loads nothing and is the type this worker
# always used. The worker names the type it runs on in its own output (worker_<n>.log) and in the progress file (`# term <name>`,
# a line the supervisor skips), so a shard's log proves which type ran.
using LogicKernel

function upstream_term_name()::String
    name = get(ENV, "LOGICKERNEL_TERM", "")
    if isempty(name)
        file = joinpath(@__DIR__, "upstream_term")
        name = isfile(file) ? strip(read(file, String)) : "reference"
    end
    name in ("reference", "alt", "alt_interned") || error(
        "upstream_worker: term type $(repr(name)): expected reference, alt or alt_interned"
    )
    return String(name)
end

const TERM_NAME = upstream_term_name()
ENV["LOGICKERNEL_TERM"] = TERM_NAME
TERM_NAME == "reference" ||
    Base.include(Main, joinpath(@__DIR__, "..", "test", "term_under_test.jl"))

const T = if TERM_NAME == "reference"
    LogicKernel.Term{Union{Int64,Float64,String,BigInt,Rational{BigInt}}}
else
    Main.lk_term_type(Union{Int64,Float64,String,BigInt,Rational{BigInt}})
end

function upstream_goal(file::String)::T
    call = LogicKernel.mk_expr(
        T, T[LogicKernel.mk_sym(T, :lk_run_test_file), LogicKernel.mk_sym(T, Symbol(file))]
    )
    return LogicKernel.mk_expr(
        T, T[LogicKernel.mk_sym(T, :(:)), LogicKernel.mk_sym(T, :lk_swipl_tests), call]
    )
end

function upstream_run_file(file::String, out::String, harness::String)
    open(out, "w") do io
        redirect_stdout(io) do
            cd(dirname(file)) do
                try
                    gd = LogicKernel.PL_global_data{T}()
                    gd.halt_exit = false
                    ld = LogicKernel.PL_local_data{T}(gd)
                    st = LogicKernel.load_file!(gd, ld, harness)[1]
                    if st !== :ok
                        println("LK-RESULT harness-error ", st)
                    else
                        LogicKernel.query_answers(ld, upstream_goal(file); limit=1)
                    end
                    isempty(gd.halt_exited) ||
                        println("LK-RESULT halt-called ", join(gd.halt_exited, ","))
                catch e
                    println(
                        "LK-RESULT run-error ", replace(sprint(showerror, e), '\n' => ' ')
                    )
                end
                flush(stdout)
            end
        end
    end
    return nothing
end

function upstream_progress(path::String, line::String)
    open(path, "a") do io
        println(io, line)
    end
    return nothing
end

function upstream_main(args::Vector{String})
    length(args) == 4 || error("usage: upstream_worker.jl PROGRESS HARNESS LIST START")
    progress, harness, list, start = args[1], args[2], args[3], parse(Int, args[4])
    lines = filter(!isempty, readlines(list))
    println("upstream_worker: term type ", TERM_NAME, " = ", T)
    flush(stdout)
    upstream_progress(progress, "# term $TERM_NAME")
    for i in (start + 1):length(lines)
        file, out = split(lines[i], '\t')
        upstream_progress(progress, "B\t$(i - 1)")
        t0 = time()
        upstream_run_file(String(file), String(out), harness)
        upstream_progress(progress, "E\t$(i - 1)\t$(round(time() - t0; digits=1))")
    end
    return nothing
end

upstream_main(ARGS)
