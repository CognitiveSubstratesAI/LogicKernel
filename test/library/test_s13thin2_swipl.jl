# ORIGINAL: S13THIN2 - logic that lacked under a marker, against swipl 11.1.0 (af9e2e7e).
#   * ROWS: test_s13thin2_swipl.pl is consulted by the kernel; every answer is compared with swipl's (test_s13thin2_swipl.out).
#   * SHELL: pl-os.c `System` ignores SIGINT while it waits and puts the handler back. test_s13thin2_child.pl sends real signals, so it
#     runs in a child process through `main` (as test_s13sigos_swipl.jl); its lines are compared with test_s13thin2_child.out.
#   * IDG READERS: pl-idgset.c `idg_free_or_defer`: while a reader is active nothing is freed, the last reader frees. Read off the C: no
#     program can say when another thread reads.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _T2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_t2s(x) = lk_sym(_T2, Symbol(x))

# the single answer of `name/1` of `user`, as text
function _t2_row(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(_t2s(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_T2, LK.fresh_var_keys!(1)), pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    out = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        t = only(lk_answers(ld, (a:a)...))
        kind(t) === SYM ? sym_text(t) : "not an atom"
    elseif rc == LK.PL_S_EXCEPTION
        "exception"
    else
        "failed"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

@testset "S13THIN2: the rows == swipl 11.1.0, through a program" begin
    gd = LK.PL_global_data{_T2}()
    ld = LK.PL_local_data{_T2}(gd)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13thin2_swipl.pl"))
    @test st === :ok
    expected = readlines(joinpath(@__DIR__, "test_s13thin2_swipl.out"))
    @test length(expected) >= 7
    for line in expected
        name, answer = split(line, ' '; limit=2)
        @test "$name $(_t2_row(gd, ld, String(name)))" == "$name $answer"
    end
end

const _T2_CHILD = raw"""
using Test, LogicKernel
const LK = LogicKernel
include(ARGS[1])
const T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
gd = LK.PL_global_data{T}()
ld = LK.PL_local_data{T}(gd)
exit(LK.main(gd, ld, vcat(["swipl", "-q", "-f", "none", "-F", "none"], ARGS[2:end])))
"""

@testset "S13THIN2 System: SIGINT is ignored while a shell runs and handled after it" begin
    if Sys.iswindows()
        @test LK._shell_signals!(nothing) === nothing
    else
        term = joinpath(@__DIR__, "..", "term_under_test.jl")
        project = dirname(Base.active_project())
        args = ["-g", "go,halt", joinpath(@__DIR__, "test_s13thin2_child.pl")]
        cmd = addenv(
            `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --project=$project -e $_T2_CHILD $term $args`,
            "LOGICKERNEL_TERM" => "reference"       # SIGINT around a shell is the same for each term type
        )
        out = tempname()
        p = run(
            pipeline(ignorestatus(cmd); stdin=devnull, stdout=out, stderr=stderr);
            wait=false
        )
        # (a child that stands still is a failed test here, not a job cut at its limit; it takes 160 to 280 s, most of it compiling)
        ended = timedwait(() -> process_exited(p), 540.0) === :ok
        ended || kill(p, Base.SIGKILL)
        @test ended
        wait(p)
        @test p.exitcode == 0
        lines = readlines(out)
        want = readlines(joinpath(@__DIR__, "test_s13thin2_child.out"))
        @test length(want) == 8
        @test lines == want
    end
end

# The rows with 200 shells do not meet the short time between the start of a shell and the parent's next line on every machine, and nothing of the
# test's own runs in between. So the ORDER is read off the function: SIGINT is switched off before `setup_stdios`, which starts the shell.
@testset "S13THIN2 System: SIGINT is ignored before the shell starts" begin
    code = map(
        string, only(code_lowered(LK.System, Tuple{LK.PL_local_data{_T2}, String})).code
    )
    off = findfirst(s -> occursin("_shell_signals!", s), code)
    start = findfirst(s -> occursin("setup_stdios", s), code)
    @test (off === nothing) == Sys.iswindows() && (start === nothing) == Sys.iswindows()
    @test Sys.iswindows() || off < start
end

@testset "S13THIN2 System: a shell that cannot be started leaves SIGINT as it was" begin
    action() = (b=zeros(UInt8, 256);
        ccall(:sigaction, Cint, (Cint, Ptr{Cvoid}, Ptr{UInt8}), 2, C_NULL, b);
        b[1:8])
    if !Sys.iswindows() && Threads.threadid() == 1              # (initOSSignals!: the first thread's alone)
        gd = LK.PL_global_data{_T2}()
        ld = LK.PL_local_data{_T2}(gd)
        LK.PL_open_foreign_frame(ld)
        LK.setPrologFlag(gd, "posix_shell", LK.FT_ATOM, "/nonexistent/sh")
        before = action()
        try
            @test LK.initOSSignals!(gd, ld)
            @test LK.System(ld, "true") == 1                    # "Failed to execute /nonexistent/sh"
            @test ld.exception_term != 0
            @test action() == before
            @test isempty(gd.signals_handlers[1].os.saved[2])
        finally
            LK.closeOSSignals!(gd)
        end
        @test action() == before
    end
end

@testset "S13THIN2 IDG readers: what a writer frees waits for the last reader (pl-idgset.c:510-558)" begin
    gd = LK.PL_global_data{_T2}()
    ld = LK.PL_local_data{_T2}(gd)
    pool = LK.new_alloc_pool("test", 1 << 20)
    @test LK.alloc_from_pool(ld, pool, 3 * LK.SIZEOF_IDG_NODE)
    n = LK.idg_node{_T2}(1)
    size() = pool.size

    LK.idg_free_or_defer(LK.idg_free_node, n, pool)             # no reader: at once
    @test size() == 2 * LK.SIZEOF_IDG_NODE

    LK.idg_reader_enter()
    LK.idg_reader_enter()
    LK.idg_free_or_defer(LK.idg_free_node, n, pool)
    LK.idg_free_or_defer(LK.idg_free_node, n, pool)
    @test size() == 2 * LK.SIZEOF_IDG_NODE                      # deferred
    LK.idg_reader_exit()
    @test size() == 2 * LK.SIZEOF_IDG_NODE                      # one reader left
    LK.idg_reader_exit()
    @test size() == 0                                           # the last one frees both
    @test isempty(LK.idg_readers.deferred)

    # the table of a node stays in the database's list until the reader has left
    tr = LK.trie_create(_T2)
    tr.registry = gd.tries
    tr.flags |= LK.TRIE_ISTABLE
    serial = LK.trie_serial!(gd, tr)
    LK.idg_reader_enter()
    LK.trie_destroy(gd, tr, ld)
    @test LK.trie_entry(gd.tries, serial) === tr
    LK.idg_reader_exit()
    @test isempty(LK.idg_readers.deferred)
    @test LK.trie_entry(gd.tries, serial) === nothing
end
