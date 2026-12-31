# ORIGINAL: LK-ONLY — a computing Prolog thread gives its Julia thread away, and the end of the process waits for the threads when there was no
# halt/0 (S13HALT2): `thread_turn_due` (src/pl-wam.jl), `_exit_note_threads!`, `_exit_forget_threads!`, `_exit_await_threads` (src/pl-thread.jl).
# test/core_lang/test_s13halt2_wb.jl
# Upstream has neither: its threads are the system's, and `exit(3)` may leave compiled code at work. swipl's are the statuses and the line of
# the program with eight computing threads, asked of swipl where it is there. The rest is about Julia's tasks, which swipl cannot answer.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-wam.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "child_run.jl"))
const _H2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"An unbooted database whose halts are recorded, and its main engine."
function _h2_db()
    gd = LK.setupProlog(_H2)
    gd.halt_exit = false
    ld = LK.PL_local_data{_H2}(gd)
    ld.GD = gd
    LK.TLD_set_LD(ld)
    return gd, ld
end

_h2_allocated(ld) = @allocated LK.thread_turn_due(ld)

"How many entries of the exit's list name `gd`."
_h2_noted(gd) = count(w -> w.value === gd, LK._EXIT_THREADS.databases)

@testset "S13HALT2: when a computing engine gives its Julia thread away" begin
    gd, ld = _h2_db()
    @test !LK.thread_turn_due(ld)                           # the database has no second thread
    @test ld.last_turn == 0                                 # and the clock was not read
    info = LK.alloc_thread(gd)
    @test LK.thread_turn_due(ld)                            # the first turn is due at once
    @test ld.last_turn != 0
    ld.last_turn = LK._uv_hrtime() + LK.THREAD_TURN_NS ÷ 2 - LK.THREAD_TURN_NS
    before = ld.last_turn
    r = LK.thread_turn_due(ld)
    @test r == (ld.last_turn != before)                     # the time is written exactly when a turn is due
    @test any(_ -> (ld.last_turn=LK._uv_hrtime(); !LK.thread_turn_due(ld)), 1:100)     # not again within the 10 ms
    ld.last_turn = LK._uv_hrtime() - LK.THREAD_TURN_NS
    @test LK.thread_turn_due(ld)                            # and after them it is
    _h2_allocated(ld)
    @test _h2_allocated(ld) == 0                            # the run loop makes this test itself
end

@testset "S13HALT2: the databases the exit asks" begin
    gd, _ = _h2_db()
    @test _h2_noted(gd) == 0
    LK._exit_note_threads!(gd)
    LK._exit_note_threads!(gd)
    @test _h2_noted(gd) == 1                                # once, however many threads it makes
    @test LK._EXIT_THREADS.hooked
    @test count(==(LK._exit_await_threads), Base.atexit_hooks) == 1
    other, _ = _h2_db()
    LK._exit_note_threads!(other)
    LK._exit_forget_threads!(gd)
    @test _h2_noted(gd) == 0
    @test _h2_noted(other) == 1
    LK._exit_forget_threads!(other)
end

# With one Julia thread nothing runs while the process ends, and a task at work would keep this file's own task from running.
if Threads.maxthreadid() > 1
    @testset "S13HALT2: one wait for several databases has one limit" begin
        dbs = [_h2_db()[1] for _ in 1:3]
        stops = [Threads.Atomic{Bool}(false) for _ in dbs]
        for (gd, stop) in zip(dbs, stops)
            info = LK.alloc_thread(gd)
            info.status = LK.PL_THREAD_CREATED
            t0 = time()
            info.task = Threads.@spawn while !stop[] && time() - t0 < 60
                GC.safepoint()
                yield()
            end
        end
        t0 = time_ns()
        @test !LK._await_thread_tasks(dbs, 0.5)
        s = (time_ns() - t0) / 1.0e9
        @test 0.5 <= s < 1.5                                # 0.5 seconds for each would be 1.5
        stops[1][] = stops[2][] = true
        wait(dbs[1].thread.infos[2].task)
        wait(dbs[2].thread.infos[2].task)
        @test !LK._await_thread_tasks(dbs, 0.05)            # the third is still at work
        stops[3][] = true
        @test LK._await_thread_tasks(dbs, 60.0)
    end
end

# Processes of their own that end. ONCE, with the reference term type: the children's text is the same on every type (DefaultTerm).
if LK_TERM_IMPL == "reference"
    # `swipl -g "forall(...),..." -t halt`: more computing threads than Julia threads, and the main thread goes on, halts and ends.
    program = "forall(between(1,8,_),thread_create((repeat,fail),_,[])),sleep(0.05),write(made),nl"
    args = ["-f", "none", "-F", "none", "-g", program, "-t", "halt"]
    julia(threads, code) = addenv(
        `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --threads=$threads --project=$(pkgdir(LogicKernel)) -e $code`,
        "LOGICKERNEL_TERM" => "reference"
    )

    if Sys.which("swipl") !== nothing
        @testset "S13HALT2: swipl ends with eight computing threads" begin
            out = IOBuffer()
            p, _ = lk_run_child(
                "S13HALT2 swipl", `swipl $args`; seconds=60.0, stdout=out, stderr=devnull
            )
            @test String(take!(out)) == "made\n"
            @test p.exitcode == 0
        end
    end

    counts = ("4,1", "1")
    @testset "S13HALT2: halt/0, 8 computing threads, $n Julia threads" for n in counts
        # this `main` puts the program's name before the arguments itself
        code = "using LogicKernel; LogicKernel.main($(repr(args)))"
        out = IOBuffer()
        p, _ = lk_run_child(
            "S13HALT2 halt/0 on $n", julia(n, code); seconds=300.0, stdout=out
        )
        @test String(take!(out)) == "made\n"
        @test p.exitcode == 0
    end

    # No halt: the script calls `exit` with the threads at work. The report is a hook of Julia's exit made before the first thread, so it runs after
    # the kernel's: the threads must have ended by then. at_halt/1 goals do not run at this end, swipl's neither (C `exit` without `PL_cleanup`).
    @testset "S13HALT2: a process that ends without halt/0 has ended its threads" begin
        code = raw"""
        using LogicKernel
        const LK = LogicKernel
        const T = LK.DefaultTerm
        const TS = Task[]
        report() = ccall(:printf, Cint, (Cstring, Cint...), "at work %d of %d\n", count(LK._task_at_work, TS), length(TS))
        precompile(report, ()); atexit(report)
        gd = LK.PL_global_data{T}(); ld = LK.PL_local_data{T}(gd)
        path = joinpath(mktempdir(), "threads.pl")
        write(path, ":- at_halt((write(halted),nl)).\n:- forall(between(1,6,_),thread_create((repeat,fail),_,[])).\n")
        LK.load_file!(gd, ld, path)
        for i in 2:gd.thread.highest_id
            info = gd.thread.infos[i]
            info !== nothing && info.goal !== nothing && info.task !== nothing && push!(TS, info.task)
        end
        exit(7)
        """
        out = IOBuffer()
        p, _ = lk_run_child(
            "S13HALT2 exit without halt/0", julia("4,1", code); seconds=300.0, stdout=out
        )
        @test String(take!(out)) == "at work 0 of 6\n"
        @test p.exitcode == 7
    end
end
