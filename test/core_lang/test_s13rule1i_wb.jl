# ORIGINAL: S13RULE1I — differences that were not forced, repaired as the C has them, and the forced ones pinned; on every term type.
#   * pl-init.c initPaths: `PL_initialise!` runs it; the flags `home` and `executable` say what it found (pl-prologflag.c:2578, 2587)
#   * pl-init.c fatalNoResources: why each place a home was looked for is none
#   * pl-setup.c dispatch_signal: a fatal signal whose handler throws is an error of the running query (`PL_rethrow`, O_THROW)
#   * forced, pinned: `blockSignal(SIGINT)` of start_thread (pl-thread.c:2245), `info->access.ldata` (pl-inline.h:817)
# The executable is the file of the running process, never a program that `argv[0]` finds in PATH (S13RULE1J; in the C the two are one file:
# swipl 11.1.0, started by a link, has the file the link leads to in the flag `executable`). `swipl --home` prints the home and ends with 0. The rest is read from the C.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — src/pl-init.jl, src/pl-setup.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"A new database that ends no process, and its local data."
function _i1_dbs()
    db = _RDB()
    db.gd.halt_exit = false
    empty!(db.gd.halt_exited)
    db.ld.GD = db.gd
    LK.TLD_set_LD(db.ld)
    return (db, db.gd, db.ld)
end

"Whether the goal `text` succeeds in the database `db`."
function _i1_call(db::_RDB, text::String)::Bool
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) ||
        error("read failed: $text")
    rc = LK.callProlog(db.gd, ld, db.user.index, t, LK.PL_Q_CATCH_EXCEPTION)
    LK.PL_close_foreign_frame(ld, fid)
    return rc
end

"The texts `Sdprintf` wrote on `ld` since the first `n0`."
_i1_msgs(ld, n0::Int) = join(sym_text(a) for (_, a) in ld.messages[(n0 + 1):end])

"Run `f()` in a new directory that holds the program `bin/prog`, a link `bin/ln9` to it and no home, with no home in the environment."
function _i1_program(f)
    withenv("SWI_HOME_DIR" => nothing, "SWIPL" => nothing) do
        mktempdir() do dir
            root = realpath(dir)
            mkpath(joinpath(root, "bin"))
            exe = joinpath(root, "bin", "prog")
            write(exe, "x\n")
            chmod(exe, 0o755)
            symlink(exe, joinpath(root, "bin", "ln9"))
            f(root, exe)
        end
    end
end

const _I1_OPTIONS = ["-f", "none", "-F", "none", "-g", "true", "-t", "halt"]

@testset "PL_initialise runs initPaths (pl-init.c:1509)" begin
    _i1_program() do root, exe
        db, gd, ld = _i1_dbs()
        booted = gd.defaults_home
        @test booted == LK._plhome() && gd.paths_executable === nothing     # before: the home of the package, no program
        # a program `swipl` that is not this process, first in PATH
        bin = joinpath(root, "bin")
        fake = joinpath(bin, Sys.iswindows() ? "swipl.exe" : "swipl")
        write(fake, "x\n")
        chmod(fake, 0o755)
        running = Sys.islinux() ? readlink("/proc/self/exe") : LK._running_program()
        @test running != fake && isfile(running)
        path = string(bin, Sys.iswindows() ? ';' : ':', get(ENV, "PATH", ""))
        withenv("PATH" => path) do
            Sys.iswindows() || @test LK.findExecutable("swipl") == fake     # the name finds it
            for argv0 in ("swipl", fake, joinpath(bin, "ln9"))
                db, gd, ld = _i1_dbs()
                redirect_stdio(; stdin=devnull, stdout=devnull) do
                    LK.PL_initialise!(gd, ld, [argv0; _I1_OPTIONS])
                end
                @test gd.paths_executable == running                        # the process, not the program of that name
                @test gd.defaults_home == booted                            # no other home: the one compiled in
                @test _i1_call(db, "current_prolog_flag(executable, '$running')")
                @test _i1_call(db, "current_prolog_flag(home, '$booted')")
            end
            # a host that set the flag before keeps its value
            db, gd, ld = _i1_dbs()
            LK.setPrologFlag(gd, "executable", LK.FT_ATOM | LK.FF_READONLY, exe)
            redirect_stdio(; stdin=devnull, stdout=devnull) do
                LK.PL_initialise!(gd, ld, ["swipl"; _I1_OPTIONS])
            end
            @test gd.paths_executable == exe
            @test _i1_call(db, "current_prolog_flag(executable, '$exe')")
            # no command line: the flag stays the process
            db, gd, ld = _i1_dbs()
            LK.initPaths(gd, ld, String[], LK.abi_version(); plhome=LK._plhome())
            LK.apply_options_to_flags!(gd, ld)
            @test gd.paths_executable === nothing
            @test _i1_call(db, "current_prolog_flag(executable, '$running')")
        end
        # `--home` alone: the home, and exit(0) before anything else runs
        db, gd, ld = _i1_dbs()
        ok = redirect_stdio(; stdin=devnull, stdout=devnull) do
            LK.PL_initialise!(gd, ld, [exe, "--home"])
        end
        @test !ok && gd.halt_exited == [0] && !gd.initialised
    end
end

@testset "the flags say what initPaths found" begin
    _i1_program() do root, exe
        db, gd, ld = _i1_dbs()
        other = joinpath(root, "other")
        mkpath(other)
        n0 = length(ld.messages)
        LK.initPaths(gd, ld, [exe, "--home=$other"], LK.abi_version(); plhome=LK._plhome())
        @test _i1_msgs(ld, n0) ==
            "WARNING: Invalid SWI-Prolog home directory $other: no ABI file\n"
        LK.apply_options_to_flags!(gd, ld)
        @test _i1_call(db, "current_prolog_flag(home, '$other')")
        @test _i1_call(db, "current_prolog_flag(executable, '$exe')")
    end
end

@testset "--home= with the home the database was booted from asks for no ABI file" begin
    _i1_program() do root, exe
        db, gd, ld = _i1_dbs()
        booted = gd.defaults_home
        @test booted !== nothing && !isfile(joinpath(booted, "ABI"))
        n0 = length(ld.messages)
        LK.initPaths(gd, ld, [exe, "--home=$booted"], LK.abi_version(); plhome=LK._plhome())
        @test _i1_msgs(ld, n0) == "" && gd.defaults_home == booted
    end
end

@testset "searchHome: the ABI file of the home the database was booted from" begin
    _i1_program() do root, exe
        _, gd, ld = _i1_dbs()
        home = joinpath(root, "h")
        mkpath(home)                                                        # a directory without an ABI file
        search() = LK.searchHome(gd, ld, exe, false, LK.abi_version(); plhome=home)
        @test search() === nothing                                          # any other home needs the file
        gd.defaults_home = home
        @test search() == home
    end
end

@testset "fatalNoResources (pl-init.c:713)" begin
    _i1_program() do root, exe
        _, gd, ld = _i1_dbs()
        gd.defaults_home = nothing
        gd.paths_executable = exe
        n0 = length(ld.messages)
        @test LK.fatalNoResources(gd, ld) === nothing
        compiled = LK._plhome()
        @test isdir(compiled) && !isfile(joinpath(compiled, "ABI"))
        @test _i1_msgs(ld, n0) == string(
            "FATAL: could not find SWI-Prolog home\n",
            "  Tried source: ", LK._home_env_source(), "\n",
            "  Tried source: using \"swipl.home\" from \"$exe\"\n",
            "  Tried source: .. relative relative to \"$exe\"\n",
            "    Found $root: no ABI file\n",
            "  Tried source: compiled in\n",
            "    Found $compiled: no ABI file\n"
        )
        @test gd.halt_exited == [1]
    end
end

@testset "dispatch_signal: a fatal signal with an error (pl-setup.c:624-637)" begin
    # swipl 11.1.0: `on_signal(fpe,_,throw), catch(<kill -FPE to itself>, E, true)` gives E = error(signal(fpe,8),_), and the program goes on
    db, gd, ld = _i1_dbs()
    @test _i1_call(db, "on_signal(fpe, _, throw)")
    @test LK.PL_raise(ld, 8)
    fid = LK.PL_open_foreign_frame(ld)
    goal, want = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    LK.PL_chars_to_term(ld, Vector{UInt8}("atom_length(abc, _)"), goal)
    LK.PL_chars_to_term(ld, Vector{UInt8}("error(signal(fpe,8), _)"), want)
    ex = Ref(0)
    @test !LK.callProlog(gd, ld, db.user.index, goal, LK.PL_Q_CATCH_EXCEPTION, ex)
    @test ex[] != 0 && LK.PL_unify(ld, ex[], want)
    LK.PL_close_foreign_frame(ld, fid)
    @test isempty(gd.halt_exited)                                           # the process goes on
    @test ld.signal_current == 0 && _i1_call(db, "atom_length(abc, 3)")     # alive
    # no query runs, so there is nothing to throw to: sigCrashHandler
    @test ld.query == 0
    LK.dispatch_signal(ld, 8, true)
    @test gd.halt_exited == [128 + 8]
    LK.PL_clear_exception(ld)
end

"Whether SIGINT is blocked on this OS thread once `f()` ran there; it was unblocked before."
function _i1_blocked_after(f)::Bool
    old, now = Ref(LK.SigSet()), Ref(LK.SigSet())
    wait(
        schedule(
            Task() do                                                       # stays on the OS thread of its caller
                LK._c_sigprocmask(LK.SIG_BLOCK, nothing, old)
                LK.unblockSignal(2)
                try
                    f()
                finally
                    LK._c_sigprocmask(LK.SIG_SETMASK, old, now)
                end
            end
        )
    )
    return LK._c_sigismember(now, 2) == 1
end

@testset "forced: the collectors' tasks leave the signal mask alone (pl-thread.c thread_gc_loop, GCmain; S13RULE1J)" begin
    # swipl's two threads block every signal; the mask of an OS thread is not a task's
    _, gd, ld = _i1_dbs()
    @test _i1_blocked_after(() -> LK.blockSignal(2))                        # the helper sees a block
    gd.thread.thread_gc_running = true
    @test !_i1_blocked_after(() -> LK.thread_gc_loop(gd))
    @test !gd.thread.thread_gc_running                                      # it ran
    main = gd.thread.infos[1]
    data = main === nothing ? nothing : main.thread_data
    main === nothing || (main.thread_data = nothing)                        # no engine to copy: GCmain attaches none and ends
    gd.thread.gc_starting = true
    @test !_i1_blocked_after(() -> LK.GCmain(gd))
    @test !gd.thread.gc_starting                                            # it ran
    main === nothing || (main.thread_data = data)
end

@testset "forced: a thread does not block SIGINT" begin
    db, gd, ld = _i1_dbs()
    fid = LK.PL_open_foreign_frame(ld)
    goal = LK.PL_new_term_ref(ld)
    LK.PL_chars_to_term(ld, Vector{UInt8}("true"), goal)
    info = LK.alloc_thread(gd)
    info.thread_data.GD = gd
    info.goal = LK.PL_record(ld, goal)
    info.module_ = db.user.index
    info.status = LK.PL_THREAD_CREATED
    LK.PL_close_foreign_frame(ld, fid)
    # a task that stays on the OS thread of its caller; swipl's thread has SIGINT blocked afterwards
    old, now = Ref(LK.SigSet()), Ref(LK.SigSet())
    ran = fetch(
        schedule(
            Task() do
                LK._c_sigprocmask(LK.SIG_BLOCK, nothing, old)
                LK.unblockSignal(2)
                try
                    return LK.start_thread(gd, info)
                finally
                    LK._c_sigprocmask(LK.SIG_SETMASK, old, now)
                end
            end
        )
    )
    @test ran && info.status == LK.PL_THREAD_SUCCEEDED
    @test LK._c_sigismember(now, 2) == 0
end

@testset "forced: info->access.ldata is not published" begin
    _, gd, ld = _i1_dbs()
    info = LK.alloc_thread(gd)
    @atomic info.thread_data.magic = LK.LD_MAGIC
    data = LK._acquire_ldata(ld, info)
    @test data !== nothing && data === info.thread_data
    info.thread_data = nothing                                              # the thread ends while this one reads its data
    @test !LK.ldata_in_use(gd, data)                                        # swipl: in use, until release_ldata
    LK.maybe_free_local_data!(gd, data)
    @test isempty(gd.thread.ld_free_list)                                   # swipl: the data waits on this list
    @test data.GD === gd                                                    # and it is still whole: the collector keeps it
end
