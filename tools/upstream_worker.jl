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
# A file starts as `swipl -f none -q -g GOAL -t halt` starts it on the other side: the kernel's own `PL_initialise!` with the handlers of the
# OS signals, so the flags `$initialise` sets (prompt_alternatives_on) and SIGTERM are the command line's. Only then the exit of the process is
# switched off: a file that calls halt/1 ends its own run (`LK-RESULT halt-called`), not the shard.
#
#   julia --project=. tools/upstream_worker.jl --swipl ARG...
#
# is the kernel's command line alone (`main`): what a test gets for the program named by the flag `executable`, and so for
# process_create(prolog(swipl), ...).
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

# The program the flag `executable` names: a shell script that runs this worker as `swipl`. The flag of a database made in a
# Julia process is `julia`, which reads `-f` and `-g` its own way, so a test that starts the flag (or `prolog(swipl)`, which
# library(process) looks for beside it) again needs the script.
function upstream_swipl_script()::String
    path = joinpath(mktempdir(), "swipl")
    julia = String[
        Base.julia_cmd().exec
        "--project=" * dirname(Base.active_project())
        "--startup-file=no"
        @__FILE__
        "--swipl"
    ]
    write(path, "#!/bin/sh\nexec $(Base.shell_escape_posixly(julia...)) \"\$0\" \"\$@\"\n")
    chmod(path, 0o755)
    return path
end

function upstream_executable!(gd, script::String)
    flags = LogicKernel.FT_ATOM | LogicKernel.FF_READONLY
    LogicKernel.setPrologFlag(gd, "executable", flags, script)
    return nothing
end

function upstream_run_file(file::String, out::String, harness::String)
    open(out, "w") do io
        redirect_stdout(io) do
            cd(dirname(file)) do
                gd = LogicKernel.PL_global_data{T}()
                upstream_executable!(gd, upstream_swipl_script())
                ld = LogicKernel.PL_local_data{T}(gd)
                try
                    ok = LogicKernel.PL_initialise!(
                        gd, ld, ["swipl", "-f", "none", "-q", "-g", "true", "-t", "halt"];
                        os_signals=true
                    )
                    gd.halt_exit = false
                    st = ok ? LogicKernel.load_file!(gd, ld, harness)[1] : :not_initialised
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
                finally
                    gd.halt_exit = false
                    LogicKernel.closeOSSignals!(gd)     # the next file starts with the process's own handlers
                    LogicKernel.cleanup(gd, ld)         # library(time): its scheduler ends with the file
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
    if !isempty(args) && args[1] == "--swipl"
        gd = LogicKernel.PL_global_data{T}()
        upstream_executable!(gd, args[2])       # the script, so that a child may start it again
        status = LogicKernel.main(gd, LogicKernel.PL_local_data{T}(gd), args[2:end])
        exit(status)
    end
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
