# ORIGINAL: upstream's example and demo programs under packages/ (byte-identical copies of the pins', S13EX2): our reader
# reads every term of every file as swipl reads it. ONE program (test_s13ex2_read.pl) on both sides; the lines are
# compared with test_s13ex2_read.out, written from swipl. Nothing of the examples is loaded or run: they need a server,
# a certificate the tree does not hold, a database or Python.
# NOT RUN when written (edit-only): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _EX = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _EX_PL = joinpath(@__DIR__, "test_s13ex2_read.pl")
const _EX_OUT = joinpath(@__DIR__, "test_s13ex2_read.out")
const _EX_ROOT = abspath(joinpath(@__DIR__, "..", "..", "packages")) * "/"
const _EX_FILES = [
    "ssl/client.pl",
    "ssl/server.pl",
    "pengines/examples/client.pl",
    "pengines/examples/server.pl",
    "pengines/test_js.pl",
    "pldoc/server/man_server.pl",
    "cql/cql_demo.pl",
    "swipy/examples/spacy.pl"
]
const _EX_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _EX_DRIVER = raw"""
main :- current_prolog_flag(argv, [P, Root|Files]), consult(P),
    set_stream(user_output, encoding(utf8)),
    forall(( member(F, Files), atom_concat(Root, F, Path), parsed(Path, L) ),
           format("~w ~w~n", [F, L])).
"""

"The kernel's lines `FILE TERM` of the files."
function _ex_kernel(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _EX_PL)
    @test st === :ok && ball === nothing
    lines = String[]
    for f in _EX_FILES
        g = LK.mk_expr(
            T,
            T[lk_sym(T, :parsed), lk_sym(T, Symbol(_EX_ROOT * f)), lk_var(T, UInt64(1))]
        )
        q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
        for a in LK.query_answers(ld, q)
            push!(lines, f * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _ex_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

"The lines of the `.out`, with a non-vacuity check: every file has terms."
function _ex_want()
    want = readlines(_EX_OUT)
    @test all(f -> any(startswith(f * " "), want), _EX_FILES)
    @test all(l -> any(f -> startswith(l, f * " "), _EX_FILES), want)
    return want
end

@testset "S13EX2: the reader on upstream's example programs == swipl's reader (the .out)" begin
    _ex_same(_ex_kernel(_EX), _ex_want())
end

@testset "S13EX2 oracle: swipl prints the .out again" begin
    want = _ex_want()                     # asserts without swipl too
    if _EX_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13ex2_read.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _EX_DRIVER)
        cmd = `$(_EX_SWIPL) -f none -q -g main -t halt $drv -- $(_EX_PL) $(_EX_ROOT) $(_EX_FILES)`
        live = String.(
            split(chomp(read(pipeline(cmd; stdin=devnull), String)), '\n')
        )
        _ex_same(live, want)
    end
end
