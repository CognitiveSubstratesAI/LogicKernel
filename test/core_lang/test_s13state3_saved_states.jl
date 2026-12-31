# ORIGINAL: the three units of swipl-devel tests/save/test_saved_states.pl (af9e2e7e), their command lines
# run as processes over the vendored input files; the lines are swipl 11.1.0's. Upstream's file itself only runs where `foreign(process)` is a file: here library(process) is a static
# extension, so the file prints "Skipped saved state tests; requires clib", as in swipl built with static extensions.
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — processes and their output; no term is built by the test
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _S3S_ROOT = normpath(joinpath(@__DIR__, "..", ".."))
const _S3S_BIN = joinpath(_S3S_ROOT, "bin", "swipl")
const _S3S_HOME = joinpath(_S3S_ROOT, "home")
const _S3S_CWD = joinpath(_S3S_ROOT, "vendor", "swipl-devel", "tests", "save")

if Sys.isunix() && LK_TERM_IMPL == "reference"
    julia = Base.julia_cmd().exec
    flags = [
        julia[2:end];
        "--code-coverage=none";
        "--project=" * dirname(Base.active_project())
    ]
    child(cmd) = addenv(
        cmd,
        "LOGICKERNEL_JULIA" => julia[1],
        "LOGICKERNEL_JULIA_FLAGS" => join(flags, ' '),
        "LC_ALL" => "C.UTF-8",       # in the C locale swipl too warns of the UTF-8 text of a library it reads from source
        "SWI_HOME_DIR" => _S3S_HOME                  # upstream's run_state1/3
    )
    "Standard output and standard error of `cmd`."
    function ran(cmd::Cmd)
        out, err = IOBuffer(), IOBuffer()
        run(pipeline(ignorestatus(child(cmd)); stdin=devnull, stdout=out, stderr=err))
        return String(take!(out)), String(take!(err))
    end
    "Upstream's no_error/1."
    quiet(err) = !any(s -> occursin(s, err), ("ERROR:", "error:", "Warning:"))

    @testset "upstream's saved state units" begin
        mktempdir() do dir
            units = (
                ("plain", "input/plain.pl", "echo_true", String[], "true.\n"),
                ("argv", "input/plain.pl", "echo_argv", ["aap", "noot", "mies"],
                    "[aap,noot,mies].\n"),
                ("data", "input/data.pl", "test", String[], "true.\n")
            )
            for (name, file, goal, args, expected) in units
                state = joinpath(dir, "test_state_" * name * ".exe")
                home = "--home=" * _S3S_HOME         # process_create(prolog(swipl), ...)
                _, err = ran(
                    Cmd(
                        `$_S3S_BIN $home -g $goal -o $state -c $file -f none --no-packs`;
                        dir=_S3S_CWD
                    )
                )
                @test quiet(err)
                @test isfile(state)
                if !isfile(state)
                    @info "test_s13state3: no state made" name err
                    continue
                end
                out, err = ran(Cmd(`$state $args`; dir=_S3S_CWD))
                @test out == expected
                @test quiet(err)
            end
        end
    end
end
