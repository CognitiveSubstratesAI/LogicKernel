# ORIGINAL: the start command `swipl` (bin/swipl, a port of swipl-devel scripts/swipl.sh) and upstream's customize/ and demo/ in the home (S13FOLD1).
# test/core_lang/test_s13fold1_swipl.jl — three parts:
#   1. command lines through `main` in this process, on every term type (a process of its own for each would start the kernel anew);
#   2. bin/swipl as a program: arguments, `os_argv`, `executable`, the exit status, standard input a pipe, SIGTERM. A few children on Linux,
#      for the reference term type only: the start command runs `DefaultTerm`, whatever type this file runs on;
#   3. what bin/swipl says where Julia, the packages or the home cannot be found: the shell alone, no Julia.
# Expected values: swipl 11.1.0 (af9e2e7ed0be) on the same command lines, LC_ALL=C, `-f none` where part 1 has it. The home's own path is this
# package's. Needs the home tree (julia tools/build_home.jl).
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _FO = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _FO_ROOT = pkgdir(LogicKernel)
const _FO_BIN = joinpath(_FO_ROOT, "bin", "swipl")

"The kernel's `main` on `swipl <args>` with the standard streams in buffers and the exit seam off: status, stdout, stderr."
function _fo_run(args::Vector{String}; input::String="")
    gd = LK.PL_global_data{_FO}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_FO}(gd)
    bufs = (IOBuffer(input), IOBuffer(), IOBuffer())
    LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, bufs[1])
    uo = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, bufs[2])
    ue = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, bufs[3])
    r = LK.main(gd, ld, String["swipl", args...])
    LK.Sflush(uo)
    LK.Sflush(ue)
    @test !isempty(gd.halt_exited) && gd.halt_exited[1] == r
    return r & 0xff, String(take!(bufs[2])), String(take!(bufs[3]))
end

# the program of the rows with a file: app/ scripts of upstream have this form
const _FO_SCRIPT = ":- initialization(main, main).\nmain(Argv) :- current_prolog_flag(argv, A), print(Argv-A), nl.\n"

@testset "S13FOLD1 command lines, as swipl answers them ($(LK_TERM_IMPL))" begin
    mktempdir() do dir
        script = joinpath(dir, "s.pl")
        write(script, _FO_SCRIPT)
        argv = joinpath(dir, "f.pl")
        write(argv, ":- current_prolog_flag(argv, A), print(A), nl.\n")
        rows = Tuple{Vector{String}, Int, String, String}[
            (["-g", "writeln(hi)", "-t", "halt"], 0, "hi\n", ""),
            (["-g", "halt(3)"], 3, "", ""),
            ([script, "x", "-y", "--z=1"], 0, "[x,'-y','--z=1']-[x,'-y','--z=1']\n", ""),
            # options stop at the script: `-g halt` before it is the kernel's, what follows `--` the program's
            (["-g", "halt", argv, "--", "a", "b"], 0, "[a,b]\n", "")
        ]
        for (args, status, out, err) in rows
            @testset "swipl $(join(replace.(args, dir * "/" => ""), ' '))" begin
                @test _fo_run(["-f", "none", args...]) == (status, out, err)
            end
        end
        @test _fo_run(["--version"]) ==
            (0, "SWI-Prolog version 11.1.0 for $(LK.PLARCH)\n", "")
        @test _fo_run(["--arch"]) == (0, "$(LK.PLARCH)\n", "")
        # `--version` is an option of its own only as the first argument: after another one swipl prints its usage
        st, out, err = _fo_run(["-f", "none", "--version"])
        @test (st, out) == (1, "")
        @test startswith(err, "swipl: Usage:\n    1) swipl [options] prolog-file")
        st, out, err = _fo_run(["-f", "none", "-g", "fail", "-t", "halt"])
        @test (st, out) == (1, "")
        @test occursin("-g fail: false", err)
    end
end

@testset "S13FOLD1 demo/ and customize/ in the home ($(LK_TERM_IMPL))" begin
    st, out, err = _fo_run([
        "-f", "none", "-g", "consult(demo(likes)),forall(likes(sam,X),(print(X),nl))", "-t",
        "halt"
    ])
    @test st == 0
    @test out ==
        "dahl\ntandoori\nkurma\nchow_mein\nchop_suey\nsweet_and_sour\npizza\nspaghetti\nchips\n"
    @test err == ""
    # no program of upstream reads customize/: it is a directory of the home, and init.pl a template that loads as it is
    st, out, err = _fo_run([
        "-f",
        "none",
        "-g",
        "absolute_file_name(swi('customize/init.pl'),F,[access(read)]),write(F),nl,load_files(F,[])",
        "-t",
        "halt"
    ])
    @test st == 0
    @test out == joinpath(_FO_ROOT, "home", "customize", "init.pl") * "\n"
    @test err == ""
end

"`cmd` with `input` on its standard input: exit status (or 128 + the signal, as a shell counts), stdout, stderr."
function _fo_program(cmd::Cmd, input::String="")
    out, err = IOBuffer(), IOBuffer()
    p = run(pipeline(ignorestatus(cmd); stdin=IOBuffer(input), stdout=out, stderr=err))
    st = p.termsignal == 0 ? p.exitcode : 128 + p.termsignal
    return st, String(take!(out)), String(take!(err))
end

if Sys.isunix() && LK_TERM_IMPL == "reference"
    # this process's Julia, its flags and its project: LogicKernel's precompiled code is of those (no coverage: see pk_prolog_executable)
    julia = Base.julia_cmd().exec
    flags = [
        julia[2:end];
        "--code-coverage=none";
        "--project=" * dirname(Base.active_project())
    ]
    child(args) = addenv(
        `$_FO_BIN $args`,
        "LOGICKERNEL_JULIA" => julia[1],
        "LOGICKERNEL_JULIA_FLAGS" => join(flags, ' '),
        "LC_ALL" => "C"
    )

    @testset "bin/swipl: a script with arguments, from another directory" begin
        mktempdir() do dir
            write(
                joinpath(dir, "s.pl"),
                """
                :- initialization(main, main).
                main(Argv) :-
                    print(Argv), nl,
                    current_prolog_flag(os_argv, [P|T]), writeq(P), nl, print(T), nl,
                    current_prolog_flag(executable, E), writeq(E), nl,
                    current_prolog_flag(pid, Pid), format(atom(Cmd), 'kill -TERM ~d', [Pid]),
                    ( Argv = [term|_] -> shell(Cmd), forall(repeat, true) ; halt(3) ).
                """
            )
            args = ["s.pl", "x", "a b", "-g", "--", "*"]
            st, out, err = cd(() -> _fo_program(child(args)), dir)
            @test st == 3
            @test split(out, '\n') == [
                "[x,'a b','-g',--,*]",
                "'$_FO_BIN'",
                "['s.pl',x,'a b','-g',--,*]",
                "'$(joinpath(_FO_ROOT, "home", "bin", "swipl"))'",     # the header a stand-alone state copies (_executable_program)
                ""
            ]
            @test err == ""
        end
    end

    @testset "a signal before `initOSSignals!`: the OS ends the program" begin
        # upstream: the default action until `setupProlog` calls `initSignals`. The mask of thread 1, then a process that gets SIGTERM there
        blocked(sig) = (b=LK._os_sigmask(0, sig); b || LK._os_sigmask(1, sig); b)
        @test Threads.threadid() == 1
        @test all(blocked, LK.OS_SIGNALS_LISTENED)          # Julia's own state, which this process keeps
        LK._os_signals_listener!(false)
        open = !any(blocked, LK.OS_SIGNALS_LISTENED)
        LK._os_signals_listener!(true)
        @test open
        @test all(blocked, LK.OS_SIGNALS_LISTENED)
        code =
            "using LogicKernel; LogicKernel._os_signals_listener!(false); " *
            "ccall(:kill, Cint, (Cint, Cint), getpid(), 15); while true; end"
        st, out, err = _fo_program(`$(julia[1]) $flags --startup-file=no -e $code`)
        @test (st, out, err) == (143, "", "")
    end

    @testset "bin/swipl: standard input a pipe with two queries" begin
        # swipl 11.1.0 -q -f none: the second answer is left open at the end of the input
        st, out, err = _fo_program(
            child(["-q", "-f", "none"]), "X = 1.\nmember(Y,[a,b]).\n"
        )
        @test st == 0
        @test out == "X = 1.\n\nY = a "
        @test err == ""
    end
end

# src/precompile_workload.jl only warns when its start fails, so that the package can always be compiled: here the same start has to reach
# its end (it raises if not) and leave the process as it was. It runs `DefaultTerm`, whatever type this file runs on.
if LK_TERM_IMPL == "reference"
    @testset "the start of the precompile workload" begin
        fields(s) = Any[getfield(s, f) for f in fieldnames(typeof(s))]
        before = fields(LK._WorkloadState())
        @test LK._precompile_start() === nothing
        @test fields(LK._WorkloadState()) == before
    end
end

if Sys.isunix()
    @testset "bin/swipl says what cannot be found" begin
        mktempdir() do dir
            root = realpath(dir)
            sh = Sys.which("sh")
            mkpath(joinpath(root, "bin"))
            mkpath(joinpath(root, "src"))
            touch(joinpath(root, "src", "pl-main.jl"))       # bin/swipl knows the project by it
            prog = joinpath(root, "bin", "swipl")
            cp(_FO_BIN, prog)
            said(env...) = _fo_program(setenv(`$sh $prog --version`, env...))
            path = "PATH" => "/usr/bin:/bin"
            st, out, err = said(path, "LOGICKERNEL_JULIA" => "/nonexistent/julia")
            @test (st, out) == (1, "")
            @test err == "ERROR: swipl: Cannot find the Julia program /nonexistent/julia\n"
            st, out, err = said(path, "LOGICKERNEL_JULIA" => "/bin/true")
            @test (st, out) == (1, "")
            @test startswith(
                err, "ERROR: swipl: The packages this one needs are not installed."
            )
            @test occursin("--project=\"$root\" -e 'using Pkg; Pkg.instantiate()'", err)
            touch(joinpath(root, "Manifest.toml"))
            st, out, err = said(path, "LOGICKERNEL_JULIA" => "/bin/true")
            @test (st, out) == (1, "")
            @test startswith(err, "ERROR: swipl: The home directory $root/home ")
            @test occursin("\"$root/tools/build_home.jl\"", err)
            # what is started: the program's own name and the arguments, each as it was given
            mkpath(joinpath(root, "home", "boot"))
            touch(joinpath(root, "home", "boot", "init.pl"))
            echo = joinpath(root, "echo")
            write(echo, "#!/bin/sh\nprintf '%s\\n' \"\$@\"\n")
            chmod(echo, 0o755)
            st, out, err = _fo_program(
                setenv(`$prog -g "a b" -- "*" ""`, path, "LOGICKERNEL_JULIA" => echo)
            )
            @test (st, err) == (0, "")
            @test split(out, '\n') == [
                "--project=$root", "--startup-file=no", "--threads=4,1", "-e",
                "using LogicKernel; exit(LogicKernel.start_swipl(ARGS[2:end], ARGS[1]))",
                "--", prog, prog, "-g", "a b", "--", "*", "", ""
            ]
        end
    end
end
