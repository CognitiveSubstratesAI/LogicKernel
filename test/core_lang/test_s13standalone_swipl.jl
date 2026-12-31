# ORIGINAL: stand-alone saved states (qsave_program/2 with stand_alone(true)), made and started as processes; swipl 11.1.0's lines.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — processes and their output; no term is built by the test
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _SA_ROOT = normpath(joinpath(@__DIR__, "..", ".."))
const _SA_BIN = joinpath(_SA_ROOT, "bin", "swipl")
const _SA_PROGRAM = joinpath(@__DIR__, "test_s13standalone_swipl.pl")
const _SA_EXPECTED = joinpath(@__DIR__, "test_s13standalone_swipl.out")

if Sys.isunix() && LK_TERM_IMPL == "reference"
    # this process's Julia, its flags and its project: LogicKernel's precompiled code is of those (as test_s13fold1_swipl.jl)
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
        "LC_ALL" => "C.UTF-8"        # in the C locale swipl too warns of the UTF-8 text of a library it reads from source
    )
    "Standard output, standard error and the exit status of `cmd`, with `input` on standard input."
    function ran(cmd::Cmd; input::String="")
        out, err = IOBuffer(), IOBuffer()
        p = run(
            pipeline(
                ignorestatus(child(cmd)); stdin=IOBuffer(input), stdout=out, stderr=err
            )
        )
        return String(take!(out)), String(take!(err)), p.exitcode
    end

    @testset "stand-alone saved states" begin
        mktempdir() do dir
            cp(_SA_PROGRAM, joinpath(dir, "app.pl"))
            goals = """
                consult('app.pl').
                qsave_program(sa,[stand_alone(true),toplevel(main)]).
                qsave_program(dv,[stand_alone(true),class(development),toplevel(main)]).
                qsave_program(sc,[toplevel(main)]).
                current_prolog_flag(executable, E), atom_concat(_, '/home/bin/swipl', E), write(header), nl.
                \\+ current_prolog_flag(executable_format, _), write(no_format), nl.
                use_module(library(process)).
                catch(qsave_program(fs,[foreign(save)]), error(existence_error(architecture_shlib(_), foreign(_)), _), (write(no_object_file), nl)).
                """
            out, err, status = ran(
                Cmd(`$_SA_BIN -q -f none -F none`; dir); input=goals
            )
            @test status == 0
            @test occursin("header\n", out)          # the flag `executable` holds the project folder
            # DIVERGES (docs/divergence_audit.md): the program is a script, not an ELF file; swipl has `elf` and uses objcopy(1)
            @test occursin("no_format\n", out)
            @test isempty(err)
            # DIVERGES (docs/divergence_audit.md): a static extension has no object file; swipl 11.1.0 saves its .so here
            @test occursin("no_object_file\n", out)
            made = [joinpath(dir, f) for f in ("sa", "dv", "sc")]
            @test all(isfile, made)
            if !all(isfile, made)
                @info "test_s13standalone: no state made" out err
            else
                @test startswith(read(made[1], String), "#!/bin/sh")
                sa, dv, sc = made
                moved = mkpath(joinpath(dir, "moved"))
                cp(sa, joinpath(moved, "moved"))
                other = mkpath(joinpath(dir, "other"))
                path = moved * ":" * ENV["PATH"]
                cases = [
                    ("plain", `$sa`),
                    ("args", `$sa a b`),
                    ("dashes", `$sa -- a b`),
                    ("options", `$sa -x foo -g true --help`),
                    ("home", `$sa --home=/nowhere x`),
                    ("moved", `$(joinpath(moved, "moved")) q`),
                    ("path", addenv(`/bin/sh -c 'exec moved z'`, "PATH" => path)),
                    ("development", `$dv -g 'writeln(g)' -- b`),
                    ("script_file", `$dv a -- b`),
                    ("script_state", `$sc 1`)
                ]
                got = IOBuffer()
                for (label, cmd) in cases
                    o, e, s = ran(Cmd(cmd; dir=other))
                    print(got, "== ", label, "\n", o, "status ", s, "\n")
                end
                @test String(take!(got)) == read(_SA_EXPECTED, String)
            end
        end
    end

    @testset "a program whose project folder is gone says so" begin
        mktempdir() do dir
            header = read(joinpath(_SA_ROOT, "home", "bin", "swipl"), String)
            gone = joinpath(dir, "gone")
            program = joinpath(dir, "program")
            write(program, replace(header, r"\nbuilt='[^\n]*'\n" => "\nbuilt='$gone'\n"))
            chmod(program, 0o755)
            out, err, status = ran(`$program`)
            @test status == 1
            @test out == ""
            @test err ==
                "ERROR: swipl: The project $gone that this program was made from is not there\n"
        end
    end
end
