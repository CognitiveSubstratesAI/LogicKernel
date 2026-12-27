# ORIGINAL: a differential of library(process)'s foreign predicates (packages/clib/process.c) against swipl at the pin
# test/library/test_s13cproc_swipl.jl — process_create/2, process_wait/3, process_kill/2, process_group_kill/2 and
# process_set_method/1, through ONE program (test_s13cproc_swipl.pl: rows t(Name, Line), each row printing its own answer),
# the kernel's lines compared with test_s13cproc_swipl.out, written from swipl 10.1.20. No row prints a pid or the
# environment. Without a row, in testsets of their own below: a child that must adopt its terminal, one that cannot change
# its directory, the children at the halt of the database; without a test:
# the reaping of a `detached(true)` child nothing waits for (not observable from Prolog).
# NOT RUN when written (edit-only, S13CPROC): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _PR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _PR_PL = joinpath(@__DIR__, "test_s13cproc_swipl.pl")
const _PR_OUT = joinpath(@__DIR__, "test_s13cproc_swipl.out")
const _PR_NROWS = 63
const _PR_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _PR_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 63, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

"Load the program into a fresh database: its engine."
function _pr_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _PR_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The answers `user:P(Arg, Line)`: the text of each `Line`."
function _pr_lines(::Type{T}, ld, p::Symbol, arg::T) where {T}
    g = LK.mk_expr(T, T[lk_sym(T, p), arg, lk_var(T, UInt64(1))])
    q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
    return String[
        LK.sym_text(LK.child(LK.child(a, 3), 3)) for a in LK.query_answers(ld, q)
    ]
end

"The kernel's lines `NAME ANSWER` of the rows."
function _pr_kernel(::Type{T}) where {T}
    ld = _pr_load(T)
    lines = String[]
    for i in 1:_PR_NROWS
        name = "t" * lpad(i, 2, '0')
        got = _pr_lines(T, ld, :t, lk_sym(T, Symbol(name)))
        isempty(got) && push!(lines, name * " NOROW")
        append!(lines, name .* " " .* got)
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _pr_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13CPROC: process.c's predicates == swipl's answers (the .out), through a program" begin
    want = readlines(_PR_OUT)
    # non-vacuity: every row answered, successes, a failure and errors among them
    @test length(want) == _PR_NROWS && !any(endswith("NOROW"), want)
    @test count(contains(" yes("), want) == 38 && count(endswith(" no"), want) == 1
    @test count(contains(" ex("), want) == 24
    _pr_same(_pr_kernel(_PR), want)
end

@testset "S13CPROC oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    @test length(readlines(_PR_OUT)) == _PR_NROWS
    if _PR_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13cproc_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _PR_DRIVER)
        cmd = `$(_PR_SWIPL) -f none -q -g main -t halt $drv -- $(_PR_PL)`
        live = String.(
            split(chomp(read(pipeline(cmd; stdin=devnull, stderr=devnull), String)), '\n')
        )
        _pr_same(live, readlines(_PR_OUT))
    end
end

"The options of a child that runs `argv` with no pipes."
function _pr_info(ld, argv::Vector{String})
    info = LK.p_options{_PR}()
    info.exe_name = lk_sym(_PR, Symbol(argv[1]))
    info.exe = [codeunits(argv[1]); 0x00]
    info.argv = Vector{UInt8}[[codeunits(a); 0x00] for a in argv]
    return info
end

# process.c: a child whose `chdir` fails prints the reason and ends with exit(1): swipl 10.1.20 raises
# `process_error('/usr/bin/true', exit(1))` for `cwd('/root')` when it is not root. library(process) checks that the
# directory exists, so the row needs a user without the right; here the options go past that check.
@testset "S13DIVCLIB: a child that cannot change its directory ends with exit(1)" begin
    @test LK._chdir_errno([codeunits("/usr"); 0x00]) == 0
    @test LK._chdir_errno([codeunits("/nonexistent_x"); 0x00]) == 2         # ENOENT
    @test LK._chdir_errno([codeunits("/bin/sh"); 0x00]) == 20               # ENOTDIR
    ld = _pr_load(_PR)
    info = _pr_info(ld, ["/bin/true"])
    info.cwd = [codeunits("/nonexistent_x"); 0x00]
    info.pid = LK.PL_new_term_ref(ld)
    @test LK.do_create_process(ld, info)
    pid = Cint(LK.PL_get_integer(ld, info.pid))
    @test LK._waitpid(pid, Cint(0))[1:2] == (Int(pid), 1 << 8)
    @test LK.unregister_process(pid)
    @test !LK.unregister_process(pid)
end

# process.c: the child of swipl asks for SIGTERM at the death of its parent (`prctl`), unless it is detached: after
# `swipl -g "process_create('/bin/sleep',[60],[process(_)]),halt"` no sleep is left. The halt of the database ends it here.
@testset "S13DIVCLIB: the halt of the database ends its children" begin
    gd = LK.PL_global_data{_PR}()
    ld = LK.PL_local_data{_PR}(gd)
    start(detached) = begin
        info = _pr_info(ld, ["/bin/sleep", "60"])
        info.pid = LK.PL_new_term_ref(ld)
        info.detached = detached
        @test LK.do_create_process(ld, info)
        return Cint(LK.PL_get_integer(ld, info.pid))
    end
    child, waited, detached = start(false), start(false), start(true)
    @test ccall(:kill, Cint, (Cint, Cint), waited, 9) == 0
    code = LK.PL_new_term_ref(ld)
    @test LK.wait_for_pid(ld, waited, code, false, 0.0)
    mine = pointer_from_objref(gd)
    @test [pp.pid for pp in LK.processes if pp.gd == mine] == [child]
    @test LK.haltProlog(gd, ld, 0)                              # the exit hooks run after PL_cleanup (pl-fli.c haltProlog)
    @test isempty([pp.pid for pp in LK.processes if pp.gd == mine])
    @test LK._waitpid(child, Cint(0))[1:2] == (Int(child), 15)
    @test LK._waitpid(detached, Cint(1))[1] == 0                # WNOHANG: still running
    @test ccall(:kill, Cint, (Cint, Cint), detached, 9) == 0
    @test LK._waitpid(detached, Cint(0))[1:2] == (Int(detached), 9)
    LK._reap_detached()                                         # forgets the child waited for above
end

# process.c `needs_ctty`: a child whose stdin is a terminal that is not its session's. swipl 10.1.20 forks and calls
# `adopt_ctty` there; the kernel spawns it in a new session that opens the terminal. A new pseudo-terminal is such
# a terminal. The child answers 0 when its controlling terminal is that pseudo-terminal.
@testset "S13CPROC: a child adopts the terminal on its standard input" begin
    rw_noctty = Cint(0x102)                                     # O_RDWR | O_NOCTTY
    master = ccall(:posix_openpt, Cint, (Cint,), rw_noctty)
    @test master >= 0
    @test ccall(:grantpt, Cint, (Cint,), master) == 0
    @test ccall(:unlockpt, Cint, (Cint,), master) == 0
    name = unsafe_string(ccall(:ptsname, Cstring, (Cint,), master))
    slave = ccall(:open, Cint, (Cstring, Cint), name, rw_noctty)
    @test slave >= 0
    try
        ld = _pr_load(_PR)
        info = LK.p_options{_PR}()
        info.exe_name = lk_sym(_PR, Symbol("/bin/sh"))
        info.streams[1].type = LK.std_stream
        info.streams[1].fd0 = slave
        @test LK.needs_ctty(ld, info)
        script = "test \"/dev/\$(ps -o tty= -p \$\$ | tr -d ' ')\" = \"\$1\""
        info.exe = [codeunits("/bin/sh"); 0x00]
        info.argv = Vector{UInt8}[
            [codeunits(a); 0x00] for a in ("sh", "-c", script, "sh", name)
        ]
        info.streams[2].type = LK.std_std
        info.streams[3].type = LK.std_std
        info.streams[1].cloexec = true                          # no close of the unused end
        started = LK.do_create_process(ld, info)
        started || println(stderr, "  not started: ", lk_answer(ld, LK.PL_exception(ld, 0)))
        @test started
        info.detached = true
        @test !LK.needs_ctty(ld, info)
        info.detached = false
        info.streams[1].type = LK.std_null
        @test !LK.needs_ctty(ld, info)
    finally
        ccall(:close, Cint, (Cint,), slave)
        ccall(:close, Cint, (Cint,), master)
    end
end
