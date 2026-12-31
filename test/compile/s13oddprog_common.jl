# ORIGINAL: the shared part of test_s13oddprog_*_swipl.jl — generated programs (s13oddprog_gen.py) run and read back by
# s13oddprog_rows.pl, the kernel's line per row against swipl 11.1.0's (the .out files).
# NOT RUN when written: every expectation on the kernel is UNVERIFIED, the gate decides.
# TERM-GENERIC: the including file has included test/term_under_test.jl.

using Test, LogicKernel
const LK = LogicKernel

const _OP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_op_say(parts...) = (println(stderr, parts...); flush(stderr))

"The source lines of program `n` of chunk file `pl`."
function _op_source(pl::String, n::Int)::String
    lines = readlines(pl)
    stop = findfirst(l -> startswith(l, "sodp_prog($n,"), lines)
    stop === nothing && return "(no source)"
    start = findprev(isempty, lines, stop)
    return join(lines[(something(start, 0) + 1):stop], "\n")
end

"The two lines cut to the neighbourhood of their first difference."
function _op_window(a::String, b::String)::Tuple{String, String}
    x, y = collect(a), collect(b)
    i = 1
    while i <= min(length(x), length(y)) && x[i] == y[i]
        i += 1
    end
    from = max(1, i - 150)
    cut(v) = String(v[min(from, length(v) + 1):min(length(v), i + 250)])
    return cut(x), cut(y)
end

"The kernel's line `what` (code or run) of program `n`."
function _op_row(::Type{T}, ld, what::String, n::Int)::String where {T}
    g = LK.mk_expr(
        T,
        T[
            lk_sym(T, :sodp_line),
            lk_sym(T, Symbol(what)),
            lk_gnd(T, n),
            lk_var(T, UInt64(1))
        ]
    )
    try
        for a in LK.query_answers(ld, g)
            v = LK.child(a, 4)
            return String(LK.string_value(v))
        end
    catch e
        e isa InterruptException && rethrow()
        return "$n $what JULIA $(typeof(e))"
    end
    return "$n $what NOANSWER"
end

"Run the rows of chunk `k` as the .out lists them; returns the number of differing rows."
function _op_kernel(::Type{T}, k::Int, want::Vector{String}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    pl = joinpath(@__DIR__, "s13oddprog_$k.pl")
    for file in (joinpath(@__DIR__, "s13oddprog_rows.pl"), pl)
        st, ball = LK.load_file!(gd, ld, file)
        @test st === :ok && ball === nothing
    end
    differ = 0
    for (i, w) in enumerate(want)
        parts = split(w, ' '; limit=4)
        n, what = parse(Int, parts[1]), String(parts[2])
        got = _op_row(T, ld, what, n)
        if got != w
            differ += 1
            if differ <= 40
                g, s = _op_window(got, String(w))
                _op_say("S13ODDPROG ", k, " program ", n, " ", what, "\n",
                    _op_source(pl, n),
                    "\n  kernel: ", g, "\n  swipl:  ", s)
            else
                _op_say("S13ODDPROG ", k, " differs: ", n, " ", what)
            end
        end
        i % 100 == 0 &&
            _op_say("S13ODDPROG ", k, ": ", i, " rows done, ", differ, " differ")
    end
    return differ
end

"Require no differing row."
function _op_check(k::Int)
    want = readlines(joinpath(@__DIR__, "test_s13oddprog_$(k)_swipl.out"))
    @test length(want) > 600      # non-vacuity: the file holds its rows
    differ = cd(() -> _op_kernel(_OP, k, want), mktempdir())
    @test differ == 0
end
