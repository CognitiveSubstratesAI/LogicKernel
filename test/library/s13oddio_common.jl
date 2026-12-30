# ORIGINAL: the shared part of test_s13oddio_*_swipl.jl — sequences of calls on streams, on the database and on the
# text built-ins, the kernel's line per sequence against swipl 11.1.0's (s13oddio_drive.pl says what a line holds;
# s13oddio_gen.py wrote the sequences with a fixed seed, s13oddio_gen.pl the .out files, one swipl process a file).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _OIO = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"""
Run the sequences of chunk `k` and compare as they come, so that a row that ends or blocks the process leaves the report
of the rows before it: one line per differing row (`DIFF chunk row step`, then swipl's and our answer of the first
step that differs, the step's goal in them) is printed at once, a progress line every 100 rows. A Julia exception of a row is that row's line. Returns the number of differing rows.
"""
function _oio_kernel(::Type{T}, k::Int, want::Vector{String}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    for f in ("s13oddio_drive.pl", "s13oddio_seqs_$(k).pl")
        st, ball = LK.load_file!(gd, ld, joinpath(@__DIR__, f))
        @test st === :ok && ball === nothing
    end
    n = 0
    goal = LK.mk_expr(T, T[lk_sym(T, :prepare), lk_var(T, UInt64(1))])
    for a in LK.query_answers(ld, goal)
        n = Int(lk_value(LK.child(a, 2)))
        break
    end
    @test n == length(want)
    differ = 0
    for i in 1:length(want)
        got = i <= n ? _oio_row(T, ld, i) : "(none)"
        if got != want[i]
            differ += 1
            _oio_say("DIFF ", k, " ", _oio_diff(got, want[i]))
        end
        i % 100 == 0 && _oio_say("S13ODDIO ", k, ": ", i, " rows done, ", differ, " differ")
    end
    return differ
end

_oio_say(parts...) = (println(stderr, parts...); flush(stderr))

"One line for a differing row: its number, the first step that differs, and our and swipl's text of it around the difference."
function _oio_diff(got::AbstractString, want::AbstractString)
    a, b = split(got, " ; "), split(want, " ; ")
    n = min(length(a), length(b))
    s = something(findfirst(j -> a[j] != b[j], 1:n), n + 1)
    x, y = collect(get(a, s, "(end)")), collect(get(b, s, "(end)"))
    m = min(length(x), length(y))
    c = something(findfirst(j -> x[j] != y[j], 1:m), m + 1)
    cut(v) = escape_string(String(v[max(1, c - 100):min(length(v), c + 80)]))
    return string(
        first(split(want, ' ')), " step ", s, " | ours: ", cut(x), " | swipl: ", cut(y)
    )
end

"The kernel's line of sequence number `i` of the chunk."
function _oio_row(::Type{T}, ld, i::Int) where {T}
    g = LK.mk_expr(T, T[lk_sym(T, :line), lk_gnd(T, i), lk_var(T, UInt64(1))])
    try
        for a in LK.query_answers(ld, g)
            return String(lk_value(LK.child(a, 3)))
        end
    catch e
        e isa InterruptException && rethrow()
        return string("JULIA ", typeof(e), " ", first(sprint(showerror, e), 200))
    end
    return "NOANSWER"
end

"Require no differing row; `least` rows the file must hold (non-vacuity)."
function _oio_check(k::Int, least::Int=500)
    want = split(
        chomp(read(joinpath(@__DIR__, "test_s13oddio_$(k)_swipl.out"), String)), '\x1e'
    )
    want = String[chomp(lstrip(w, '\n')) for w in want if !isempty(strip(w))]
    @test length(want) > least    # non-vacuity: the file holds its rows
    differ = cd(() -> _oio_kernel(_OIO, k, want), mktempdir())
    differ == 0 || _oio_say("  ", differ, " of ", length(want), " rows differ")
    @test differ == 0
end
