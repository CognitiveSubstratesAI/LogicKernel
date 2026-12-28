# ORIGINAL: a differential of library(uid) (packages/clib/uid.c, uid.pl) against swipl at the pin
# test/library/test_s13cuid_swipl.jl — the getters, user_info/2, group_info/2, the set predicates at the present value or
# with a refused argument, initgroups/2 and setgroups/1 errors, through ONE program (test_s13cuid_swipl.pl: rows t(Name,
# Line)), the kernel's lines compared with test_s13cuid_swipl.out, written from swipl 10.1.20.
# NOT RUN when written (edit-only, S13CUID): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _UD = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _UD_PL = joinpath(@__DIR__, "test_s13cuid_swipl.pl")
const _UD_OUT = joinpath(@__DIR__, "test_s13cuid_swipl.out")
const _UD_NROWS = 33
const _UD_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _UD_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 33, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

"Load the program into a fresh database: its engine."
function _ud_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _UD_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_ud_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _ud_kernel(::Type{T}) where {T}
    ld = _ud_load(T)
    lines = String[]
    for i in 1:_UD_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _ud_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _ud_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13CUID: uid.c's predicates == swipl's answers (the .out), through a program" begin
    want = readlines(_UD_OUT)
    # non-vacuity: every row answered, successes, failures and errors among them
    @test length(want) == _UD_NROWS && !any(endswith("NOROW"), want)
    @test count(contains(" yes("), want) == 16 && count(endswith(" no"), want) == 2
    @test count(contains(" ex("), want) == 15
    _ud_same(_ud_kernel(_UD), want)
end

@testset "S13CUID oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    @test length(readlines(_UD_OUT)) == _UD_NROWS
    if _UD_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13cuid_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _UD_DRIVER)
        cmd = `$(_UD_SWIPL) -f none -q -g main -t halt $drv -- $(_UD_PL)`
        live = String.(
            split(chomp(read(pipeline(cmd; stdin=devnull, stderr=devnull), String)), '\n')
        )
        _ud_same(live, readlines(_UD_OUT))
    end
end

# uid.c `retry_info`: no row can show it (a record that does not fit in 1024 bytes)
@testset "SYNCV: a get*_r() call is made again with a larger buffer" begin
    gd = LK.PL_global_data{_UD}()
    ld = LK.PL_local_data{_UD}(gd)
    obj = LK.PL_new_term_ref(ld)
    @test LK.PL_put_integer(ld, obj, 12)
    buf = zeros(UInt8, 1024)
    @test LK.retry_info(ld, 0, buf, "user", obj) == -1 && length(buf) == 1024
    @test LK.retry_info(ld, 4, buf, "user", obj) == 1 && length(buf) == 1024     # EINTR, no signal
    @test LK.retry_info(ld, 34, buf, "user", obj) == 1 && length(buf) == 2048    # ERANGE
    while length(buf) < 1024 * 1024
        LK.retry_info(ld, 34, buf, "user", obj) == 1 || break
    end
    @test length(buf) == 1024 * 1024 && ld.exception_term == 0
    @test LK.retry_info(ld, 34, buf, "user", obj) == 0 && length(buf) == 1024 * 1024
    @test ld.exception_term != 0
end
