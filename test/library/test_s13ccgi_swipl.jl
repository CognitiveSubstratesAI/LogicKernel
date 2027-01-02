# ORIGINAL: a differential of library(cgi)'s cgi_get_form/1 (packages/clib/cgi.c, form.c) against swipl at the pin
# test/library/test_s13ccgi_swipl.jl — GET and multipart rows through ONE program (test_s13ccgi_swipl.pl: rows t(Name, Line)), the
# kernel's lines compared with test_s13ccgi_swipl.out: rows t01..t33 written from swipl 10.1.20, rows t34..t47 by the cgi.c
# and form.c of 10.1.21 (packages-clib 5ff56f1), loaded in swipl 10.1.20, rows t10, t12, t14 and
# t48..t50 by the cgi.c and form.c of packages-clib 1cdbe1c, compiled and loaded in swipl 11.1.3 (all 50 rows agree).
# The POST rows redirect the standard input of this process (and of swipl) to a file.
# NOT RUN when written (edit-only, S13CCGI): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _CG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _CG_PL = joinpath(@__DIR__, "test_s13ccgi_swipl.pl")
const _CG_OUT = joinpath(@__DIR__, "test_s13ccgi_swipl.out")
const _CG_NROWS = 50
const _CG_NPIN = 33                              # the rows the pinned swipl is asked
const _CG_LATER = r"^t1[024] "                   # of these, the three that 1cdbe1c answers otherwise
const _CG_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _CG_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 33, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

# the variables a row sets must not come from the caller's environment
const _CG_CLEAN = (
    "REQUEST_METHOD" => nothing, "QUERY_STRING" => nothing,
    "CONTENT_TYPE" => nothing, "CONTENT_LENGTH" => nothing
)

"Load the program into a fresh database: its engine."
function _cg_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _CG_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_cg_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _cg_kernel(::Type{T}) where {T}
    ld = _cg_load(T)
    lines = String[]
    for i in 1:_CG_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _cg_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _cg_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13CCGI: cgi_get_form/1 == swipl's answers (the .out), through a program" begin
    want = readlines(_CG_OUT)
    # non-vacuity: every row answered, successes, failures and errors among them
    @test length(want) == _CG_NROWS && !any(endswith("NOROW"), want)
    @test count(contains(" yes("), want) == 37 && count(endswith(" no"), want) == 1
    @test count(contains(" ex("), want) == 12
    withenv(_CG_CLEAN...) do
        _cg_same(_cg_kernel(_CG), want)
    end
end

@testset "S13CCGI oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    pinned = filter(l -> !occursin(_CG_LATER, l), readlines(_CG_OUT)[1:_CG_NPIN])
    @test length(pinned) == _CG_NPIN - 3
    if _CG_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13ccgi_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _CG_DRIVER)
        cmd = `$(_CG_SWIPL) -f none -q -g main -t halt $drv -- $(_CG_PL)`
        live = withenv(_CG_CLEAN...) do
            String.(
                split(
                    chomp(read(pipeline(cmd; stdin=devnull, stderr=devnull), String)), '\n'
                )
            )
        end
        _cg_same(filter(l -> !occursin(_CG_LATER, l), live), pinned)
    end
end

# Not `redirect_stdin`: it puts Julia's `stdin` object back, which has no descriptor any more in a test process whose standard
# input was closed or read to its end ("dup: Bad file descriptor"). form.jl reads descriptor 0, so descriptor 0 is what is changed.
"`f()` with the file of `io` as descriptor 0 of the process; the old one (or none) afterwards."
function _cg_stdin(f, io::IOStream)
    keep = ccall(:dup, Cint, (Cint,), 0)                    # -1: the process has no standard input
    @test ccall(:dup2, Cint, (Cint, Cint), fd(io), 0) == 0
    try
        return f()
    finally
        if keep < 0
            ccall(:close, Cint, (Cint,), 0)
        else
            ccall(:dup2, Cint, (Cint, Cint), keep, 0)
            ccall(:close, Cint, (Cint,), keep)
        end
    end
end

"The answer lines of `Pred(Args..., Line)` in the kernel."
function _cg_line(::Type{T}, ld, pred::Symbol, args::T...) where {T}
    g = LK.mk_expr(T, T[lk_sym(T, pred), args..., lk_var(T, UInt64(1))])
    at = length(args) + 2
    return String[
        LK.sym_text(LK.child(LK.child(a, 3), at)) for
        a in LK.query_answers(ld, _cg_qualified(T, :user, g))
    ]
end

# (body, CONTENT_LENGTH, CONTENT_TYPE, swipl's answer)
const _CG_MP = "--XX\r\nContent-Disposition: form-data; name=\"a\"\r\n\r\nv w\r\n--XX--\r\n"
const _CG_POST = (
    ("a=1&b=two+%41", "13", nothing, "yes([a(1),b('two A')])"),
    ("a=1&b=2", "3", nothing, "yes([a(1)])"),
    ("", "0", nothing, "yes([])"),
    (_CG_MP, string(ncodeunits(_CG_MP)), "multipart/form-data; boundary=XX",
        "yes([a('v w')])")
)

_cg_post_env(len, ct) = (
    _CG_CLEAN..., "REQUEST_METHOD" => "POST", "CONTENT_LENGTH" => len,
    "CONTENT_TYPE" => ct
)

@testset "S13CCGI: POST reads CONTENT_LENGTH bytes of the standard input" begin
    ld = _cg_load(_CG)
    for (body, len, ct, want) in _CG_POST
        f = joinpath(mktempdir(), "body")
        write(f, body)
        got = withenv(_cg_post_env(len, ct)...) do
            open(f) do io
                _cg_stdin(() -> _cg_line(_CG, ld, :post), io)
            end
        end
        _cg_same(got, [want])
        if _CG_SWIPL !== nothing
            goal = "consult('$(_CG_PL)'), post(L), writeln(L)"
            live = withenv(_cg_post_env(len, ct)...) do
                cmd = `$(_CG_SWIPL) -f none -q -g $goal -t halt`
                chomp(read(pipeline(cmd; stdin=f, stderr=devnull), String))
            end
            @test live == want
        end
    end
end

# the answer of form.c of 10.1.21
@testset "S13CCGI: a POST input shorter than CONTENT_LENGTH raises" begin
    ld = _cg_load(_CG)
    f = joinpath(mktempdir(), "body")
    write(f, "a=1")
    got = withenv(_cg_post_env("50", nothing)...) do
        open(f) do io
            _cg_stdin(() -> _cg_line(_CG, ld, :post), io)
        end
    end
    _cg_same(got, ["ex(system_error,context(A,'Input/output error'))"])
end

@testset "S13CCGI: a bad %XX is a syntax error" begin
    ld = _cg_load(_CG)
    withenv(_CG_CLEAN...) do
        for q in ("a=%zz", "a=%4", "a=%")
            _cg_same(
                _cg_line(_CG, ld, :bad, lk_sym(_CG, Symbol(q))),
                ["ex(syntax_error(cgi_value))"]
            )
        end
    end
end
