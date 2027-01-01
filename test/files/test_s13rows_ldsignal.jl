# ORIGINAL: S13ROWS1230, swipl-ld's SIGINT (swipl-ld.c `catchSignals`, `caught_signal`, `system`): an interrupt removes the
# temporary files and ends the run with status 1, except while a command of `system()` runs, where it is ignored.
# A child Julia is interrupted: the setting `catchSignals` makes is the process's, and a signal to this process would end
# the test run.
# NOT RUN when written (edit-only).
using Test, LogicKernel
include(joinpath(@__DIR__, "..", "child_run.jl"))
# TERM TYPES PER CHUNK: REFERENCE — the driver holds no term

# the child: `ARGS` are the case, the temporary file, a script, the output file. A process that runs a script FILE ends
# on SIGINT unless `Base.exit_on_sigint(false)`, which `catchSignals` calls (Julia sets `exit_on_sigint(true)` for a
# file, not for `-e`: a child started by `-e` would hide a missing call).
const _LDSIG_CHILD = raw"""
using LogicKernel
const LK = LogicKernel
which_case, tmp, script, out = ARGS
ENV["LK_LDSIG_PID"] = string(getpid())
open(out, "w") do io
    st = LK.PlldState(; io=io, plld="swipl-ld")
    write(tmp, "x")
    push!(st.tmpfiles, tmp)
    if which_case == "outside"          # reading `pl --dump-runtime-variables` (popen): the handler runs
        rc = LK.plld_main(st, ["swipl-ld", "-pl", script, "-v", "-v"])
        println(io, "rc=", rc, " left=", isfile(tmp))
    else                                # a command of `system()`: the signal is ignored
        LK.catchSignals(st)
        LK.callprog(st, script, String[])
        println(io, "survived left=", isfile(tmp))
    end
end
"""

"Run the case `which_case` in a child, whose script is `body`: what it wrote."
function _ldsig_run(which_case::String, body::String)::String
    mktempdir() do dir
        script = joinpath(dir, "cmd.sh")
        write(script, "#!/bin/sh\n" * body)
        chmod(script, 0o755)
        tmp, out = joinpath(dir, "pltmp-x"), joinpath(dir, "out.txt")
        project = dirname(Base.active_project())
        child = joinpath(dir, "child.jl")
        write(child, _LDSIG_CHILD)
        cmd = addenv(
            `$(Base.julia_cmd()) --code-coverage=none --startup-file=no --project=$project $child $which_case $tmp $script $out`,
            "LOGICKERNEL_TERM" => "reference"
        )
        p, _ = lk_run_child("swipl-ld SIGINT $which_case", cmd)
        success(p) || println(stderr, "child: ", p.exitcode, " signal ", p.termsignal)
        @test success(p)
        return isfile(out) ? read(out, String) : ""
    end
end

@testset "S13ROWS1230 swipl-ld: SIGINT outside system() removes the temporary files" begin
    got = _ldsig_run("outside", "kill -INT \"\$LK_LDSIG_PID\"\nexec sleep 10\n")
    @test contains(got, "swipl-ld: error: caught signnal\n")
    @test contains(got, "rc=1 left=false\n")
end

@testset "S13ROWS1230 swipl-ld: SIGINT while a command runs is ignored" begin
    got = _ldsig_run("inside", "kill -INT \"\$LK_LDSIG_PID\"\nexec sleep 3\n")
    # `callprog` first prints the command (swipl-ld.c `callprog`: `verbose` is on by default), then the signal is ignored
    @test occursin(r"^\t[^\n]*/cmd\.sh\nsurvived left=true\n$", got)
end
