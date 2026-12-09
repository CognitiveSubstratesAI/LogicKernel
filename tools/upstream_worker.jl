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
using LogicKernel

const T = LogicKernel.Term{Union{Int64, Float64, String, BigInt, Rational{BigInt}}}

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
