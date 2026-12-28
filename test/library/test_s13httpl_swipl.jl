# ORIGINAL: a differential of the socket-free libraries of packages/http (html_write, http_path, http_header, http_parameters) and
# packages/json's http_json against swipl 10.1.20
# test/library/test_s13httpl_swipl.jl — one program (test_s13httpl_swipl.pl: rows t(Name, Line), each row printing its own
# answer), the kernel's lines compared with test_s13httpl_swipl.out. The .out was written by swipl 10.1.20 (the pin, 18168e62,
# built without the http and json packages) reading this tree's .pl files through `-p library=`, its foreign(json) and
# foreign(http_stream) taken from a 10.1.13 install through `-p foreign=`. The program reaches the libraries through the `home`
# flag's tree (tools/build_home.jl). The stream of an HTTP reply header is removed before it is printed.
# NOT RUN on the kernel when written (edit-only, S13HTTPL): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _HTL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _HTL_PL = joinpath(@__DIR__, "test_s13httpl_swipl.pl")
const _HTL_OUT = joinpath(@__DIR__, "test_s13httpl_swipl.out")
const _HTL_PACKAGES = normpath(joinpath(@__DIR__, "..", "..", "packages"))
const _HTL_NROWS = 40
const _HTL_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _HTL_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 40, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

"Load the program into a fresh database: its engine."
function _htl_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _HTL_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_htl_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _htl_kernel(::Type{T}, ld) where {T}
    lines = String[]
    for i in 1:_HTL_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _htl_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"The files `module_property(M, file(F))` answers."
function _htl_library_files(::Type{T}, ld, m::Symbol)::Vector{String} where {T}
    file = LK.mk_expr(T, T[lk_sym(T, :file), lk_var(T, UInt64(1))])
    g = LK.mk_expr(T, T[lk_sym(T, :module_property), lk_sym(T, m), file])
    return String[
        LK.sym_text(LK.child(LK.child(LK.child(a, 3), 3), 2)) for
        a in LK.query_answers(ld, _htl_qualified(T, :user, g))
    ]
end

"Print the lines that differ, whole, then require the two equal. A line of a printed text holds its newlines escaped."
function _htl_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

"The directories swipl searches so that it reads this tree's library files."
function _htl_swipl_paths()::Vector{String}
    dir = mktempdir()
    symlink(joinpath(_HTL_PACKAGES, "http"), joinpath(dir, "http"))
    return String[
        "-p", "library=$dir", "-p", "library=$(joinpath(_HTL_PACKAGES, "json"))"
    ]
end

# load_foreign_library/1: use_foreign_library/1 given with -g runs as an initialization goal, whose error is printed and not raised
"Whether swipl finds the two foreign libraries the rows load, http_stream with 10.1.21's http_read_line/3."
function _htl_swipl_has_foreign()::Bool
    goal =
        "catch((load_foreign_library(foreign(json)), " *
        "load_foreign_library(foreign(http_stream)), " *
        "current_predicate(http_read_line/3)), _, fail) -> true ; halt(3)"
    cmd = `$(_HTL_SWIPL) -f none -q -g $goal -t halt`
    return success(pipeline(cmd; stdin=devnull, stdout=devnull, stderr=devnull))
end

@testset "S13HTTPL: the socket-free http libraries == swipl's answers (the .out), through a program" begin
    want = readlines(_HTL_OUT)
    # non-vacuity: every row answered, successes, a failure and errors among them
    @test length(want) == _HTL_NROWS
    @test count(contains(" yes("), want) == 31 && count(endswith(" no"), want) == 2
    @test count(contains(" ex("), want) == 7
    cd(mktempdir()) do
        ld = _htl_load(_HTL)
        # the library under test is this tree's
        @test map(realpath, _htl_library_files(_HTL, ld, :html_write)) ==
            [realpath(joinpath(_HTL_PACKAGES, "http", "html_write.pl"))]
        _htl_same(_htl_kernel(_HTL, ld), want)
    end
end

@testset "S13HTTPL oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    @test length(readlines(_HTL_OUT)) == _HTL_NROWS
    if _HTL_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13httpl_swipl.out)"
    elseif !_htl_swipl_has_foreign()
        @test_skip "swipl without foreign(json) and foreign(http_stream) (the pin: test_s13httpl_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _HTL_DRIVER)
        paths = _htl_swipl_paths()
        cd(mktempdir()) do
            cmd = `$(_HTL_SWIPL) -f none -q $paths -g main -t halt $drv -- $(_HTL_PL)`
            text = read(pipeline(cmd; stdin=devnull, stderr=devnull), String)
            _htl_same(String.(split(chomp(text), '\n')), readlines(_HTL_OUT))
        end
    end
end
