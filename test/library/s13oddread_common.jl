# ORIGINAL: the shared part of test_s13oddread_*_swipl.jl — generated texts read, generated terms written and format/2 rows:
# the kernel's line per row against swipl 11.1.0's (s13oddread.pl is the program, s13oddread_gen.py wrote the rows,
# test_s13oddread_K_swipl.out is swipl's answer, two runs byte for byte the same).
# NOT RUN when written: every expectation on the kernel is UNVERIFIED, the gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
# TERM-GENERIC: the including file has included test/term_under_test.jl.
const _OR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_or_say(parts...) = (println(stderr, parts...); flush(stderr))

"The source line of row `i`, its code list shown as the text it stands for."
function _or_row_text(src::Vector{String}, i::Int)
    at = findfirst(startswith("row($i,"), src)
    at === nothing && return "(no row)"
    s = src[at]
    m = match(r"^row\(\d+,rd\((.*),\[([0-9,]*)\]\)\)\.$", s)
    m === nothing && return s
    text = String([Char(parse(Int, c)) for c in split(m[2], ','; keepempty=false)])
    return string("read ", repr(text), " env ", m[1])
end

"The kernel's line of row `i`."
function _or_row(::Type{T}, ld, i::Int) where {T}
    g = LK.mk_expr(T, T[lk_sym(T, :row_line), lk_gnd(T, i), lk_var(T, UInt64(1))])
    try
        for a in LK.query_answers(ld, g)
            return LK.sym_text(LK.child(a, 3))
        end
    catch e
        e isa InterruptException && rethrow()
        return string(i, " JULIA ", typeof(e))
    end
    return string(i, " NOANSWER")
end

"""
Run the rows of chunk `k` and compare as they come, so that a row that ends or blocks the process leaves the report of the
rows before it: the first 60 differing rows are printed at once (text, swipl's answer, ours), a progress line every 100
rows. Returns the number of differing rows.
"""
function _or_kernel(::Type{T}, k::Int, want::Vector{String}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    for f in ("s13oddread.pl", "s13oddread_rows_$k.pl")
        st, ball = LK.load_file!(gd, ld, joinpath(@__DIR__, f))
        @test st === :ok && ball === nothing
    end
    src = readlines(joinpath(@__DIR__, "s13oddread_rows_$k.pl"))
    differ = 0
    for (i, w) in enumerate(want)
        got = _or_row(T, ld, i)
        if got != w
            differ += 1
            differ <= 60 &&
                _or_say(_or_row_text(src, i), "\n  kernel: ", got, "\n  want:   ", w)
        end
        i % 100 == 0 &&
            _or_say("S13ODDREAD ", k, ": ", i, " rows done, ", differ, " differ")
    end
    return differ
end

"Require no differing row."
function _or_check(k::Int)
    want = readlines(joinpath(@__DIR__, "test_s13oddread_$(k)_swipl.out"))
    @test length(want) == 2000      # non-vacuity: the file holds its rows
    differ = cd(() -> _or_kernel(_OR, k, want), mktempdir())
    differ == 0 || _or_say("  ", differ, " of ", length(want), " rows differ")
    @test differ == 0
end
