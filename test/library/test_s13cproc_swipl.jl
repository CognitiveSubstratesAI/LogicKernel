# ORIGINAL: a differential of library(process)'s foreign predicates (packages/clib/process.c) against swipl at the pin
# test/library/test_s13cproc_swipl.jl — process_create/2, process_wait/3, process_kill/2, process_group_kill/2 and
# process_set_method/1, through ONE program (test_s13cproc_swipl.pl: rows t(Name, Line), each row printing its own answer),
# the kernel's lines compared with test_s13cproc_swipl.out, written from swipl 10.1.20. No row prints a pid or the
# environment. NOT ported and without a row: a child that must adopt its terminal (refused by name, it needs a terminal),
# and the reaping of a `detached(true)` child nothing waits for (not observable from Prolog).
# NOT RUN when written (edit-only, S13CPROC): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _PR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _PR_PL = joinpath(@__DIR__, "test_s13cproc_swipl.pl")
const _PR_OUT = joinpath(@__DIR__, "test_s13cproc_swipl.out")
const _PR_NROWS = 45
const _PR_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _PR_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 45, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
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
function _pr_lines(ld, p::Symbol, arg::T) where {T}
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
        got = _pr_lines(ld, :t, lk_sym(T, Symbol(name)))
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
    @test count(contains(" yes("), want) == 20 && count(endswith(" no"), want) == 1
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

# KNOWN DIFFERENCE (DIVERGES (4) of packages/clib/process.jl): the child is started by `posix_spawn`, so a start that fails
# in `exec` raises in the parent. swipl 10.1.20, with `process_set_method(fork)`, forks: the call succeeds, the child
# prints the error and exits, and the row's answer is `yes(exit(1))`. The file passes the access check and names an
# interpreter that does not exist.
@testset "S13CPROC: a start that fails in exec raises" begin
    exe = joinpath(mktempdir(), "bad")
    write(exe, "#!/nonexistent_x\n")
    chmod(exe, 0o755)
    got = _pr_lines(_pr_load(_PR), :u, lk_sym(_PR, Symbol(exe)))
    _pr_same(
        String.(replace.(got, exe => "EXE")),
        ["ex(existence_error(process,'EXE'),context(A,'No such file or directory'))"]
    )
end
