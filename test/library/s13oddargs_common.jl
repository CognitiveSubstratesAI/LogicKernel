# ORIGINAL: the shared part of test_s13oddargs_*_swipl.jl — every built-in of module system with unusual arguments,
# the kernel's line per row against swipl 11.1.0's (s13oddargs_rows.pl says which rows; s13oddargs_gen.pl wrote the
# .out files, one swipl process a file).
# NOT RUN when written: every expectation on the kernel is UNVERIFIED, the gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
# TERM-GENERIC: the including file has included test/term_under_test.jl.
const _OA = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _OA_PL = joinpath(@__DIR__, "s13oddargs_rows.pl")

_oa_int(::Type{T}, n::Int) where {T} = lk_gnd(T, n)

# THE TIME OF A FILE. GitHub's runner ends a test file that stands still for 600 s (test/ci_resume.jl), and with it the report of
# the rows not run. So a file has a time of its own, below that limit: no row starts after `_OA_SECONDS`, and a row still
# running `_OA_GRACE` seconds later is named by a task of the interactive thread, which the busy row does not stop. Both
# report the rows not reached, one line each: they count as differing rows, never as passed ones.
const _OA_SECONDS = 480.0
const _OA_GRACE = 60.0

"""
Run the rows of chunk `k` and compare as they come, so that a row that ends or blocks the process leaves the report of the
rows before it: every differing row is printed at once as one `ODDROW` line (`_oa_diff`), the count of each predicate's
differing rows when its rows are done (`name/arity: n`), a progress line every 100 rows. A Julia exception of a row is that
row's line. `file` names the chunk in the lines. Returns the number of differing rows, those not reached included.
"""
function _oa_kernel(
    ::Type{T}, k::Int, want::Vector{String}; file::String, pl::String=_OA_PL,
    prep::Symbol=:prepare,
    run::Symbol=:row_line, seconds::Float64=_OA_SECONDS
) where {T}
    deadline = time() + seconds
    at = Threads.Atomic{Int}(0)             # the row that runs now; 0 while the program loads
    over = Threads.Atomic{Bool}(false)
    _oa_watch(file, want, at, over, deadline + _OA_GRACE)
    try
        return _oa_rows(T, k, want, at, deadline; file, pl, prep, run)
    finally
        over[] = true
    end
end

function _oa_rows(
    ::Type{T}, k::Int, want::Vector{String}, at::Threads.Atomic{Int}, deadline::Float64;
    file::String, pl::String,
    prep::Symbol, run::Symbol
) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, pl)
    @test st === :ok && ball === nothing
    n = 0
    goal = LK.mk_expr(T, T[lk_sym(T, prep), _oa_int(T, k), lk_var(T, UInt64(1))])
    for a in LK.query_answers(ld, goal)
        n = Int(lk_value(LK.child(a, 3)))
        break
    end
    @test n == length(want)
    differ = 0
    pred, inpred = "", 0
    total = max(n, length(want))
    for i in 1:total
        if time() > deadline
            _oa_say("S13ODDARGS ", file, ": out of time before row ", i, " of ", total)
            _oa_not_reached(file, want, i)
            differ += total - i + 1
            break
        end
        w = get(want, i, "(none)")
        p = i <= length(want) ? String(split(w, ' ')[2]) : "(none)"
        if p != pred
            inpred > 0 && _oa_say(pred, ": ", inpred)
            pred, inpred = p, 0
        end
        at[] = i
        got = i <= n ? _oa_row(T, ld, i, run) : "(none)"
        if got != w
            differ += 1
            inpred += 1
            _oa_diff(file, w, got)
        end
        i % 100 == 0 &&
            _oa_say("S13ODDARGS ", file, ": ", i, " rows done, ", differ, " differ")
    end
    inpred > 0 && _oa_say(pred, ": ", inpred)
    return differ
end

_oa_say(parts...) = (println(stderr, parts...); flush(stderr))

"A field of an `ODDROW` line: on one line, without tabs, at most 200 characters."
_oa_field(s::AbstractString)::String =
    String(first(replace(s, '\t' => ' ', '\n' => ' ', '\r' => ' '), 200))

"""
One differing row as one line, `ODDROW<tab>file<tab>row key<tab>swipl's answer<tab>ours`. The key is the number, the
predicate and the argument keys, the first three words of swipl's line `w`; `got` is the kernel's line or a word for it.
"""
function _oa_diff(file::String, w::String, got::String)
    words = split(w, ' '; limit=4)
    key = join(words[1:min(3, end)], ' ')
    theirs = length(words) == 4 ? words[4] : ""
    ours = startswith(got, key * " ") ? chopprefix(got, key * " ") : got
    _oa_say(
        "ODDROW\t",
        file,
        '\t',
        _oa_field(key),
        '\t',
        _oa_field(theirs),
        '\t',
        _oa_field(ours)
    )
    return nothing
end

"Report the rows from `i` on as not reached."
function _oa_not_reached(file::String, want::Vector{String}, i::Int)
    for j in i:length(want)
        _oa_diff(file, want[j], "NOTREACHED")
    end
    return nothing
end

"Watch the file's time: at `limit` the row that still runs is reported, and the rows after it as not reached."
function _oa_watch(
    file::String, want::Vector{String}, at::Threads.Atomic{Int}, over::Threads.Atomic{Bool},
    limit::Float64
)
    return Threads.@spawn :interactive begin
        while !over[] && time() < limit
            sleep(1.0)
        end
        if !over[]
            i = at[]
            _oa_say(
                "S13ODDARGS ", file, ": row ", i, " did not end; the file does not go on"
            )
            1 <= i <= length(want) && _oa_diff(file, want[i], "DIDNOTEND")
            _oa_not_reached(file, want, i + 1)
        end
    end
end

"The kernel's line of row `i`."
function _oa_row(::Type{T}, ld, i::Int, run) where {T}
    g = LK.mk_expr(T, T[lk_sym(T, run), _oa_int(T, i), lk_var(T, UInt64(1))])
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

"Require no differing row."
function _oa_check(k::Int)
    want = readlines(joinpath(@__DIR__, "test_s13oddargs_$(k)_swipl.out"))
    @test length(want) > 500      # non-vacuity: the file holds its rows
    file = "s13oddargs_$(k)"
    differ = cd(() -> _oa_kernel(_OA, k, want; file), mktempdir())
    differ == 0 || _oa_say("  ", differ, " of ", length(want), " rows differ")
    @test differ == 0
end
