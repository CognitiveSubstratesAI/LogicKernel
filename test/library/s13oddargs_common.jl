# ORIGINAL: the shared part of test_s13oddargs_*_swipl.jl — every built-in of module system with unusual arguments,
# the kernel's line per row against swipl 11.1.0's (s13oddargs_rows.pl says which rows; s13oddargs_gen.pl wrote the
# .out files, one swipl process a file).
# NOT RUN when written: every expectation on the kernel is UNVERIFIED, the gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _OA = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _OA_PL = joinpath(@__DIR__, "s13oddargs_rows.pl")

_oa_int(::Type{T}, n::Int) where {T} = lk_gnd(T, n)

# A row whose answer depends on the run: it runs, its line is not compared.
# set_thread/2 [two,_]: thread 2 is swipl's `gc` thread, the kernel has none, so it stops at existence_error(thread,2).
# listing/2 with an unbound first argument: which option listing/2 asks first follows the order of the predicates.
# debug/3, debugging/1,2 with an unbound topic that succeed: the order in which the libraries declared their topics.
# listing/1 [s], an unbound argument: the answer follows the order of the predicates (swipl from source and the kernel
# differ there for that reason alone).
# feature/2 [v,v]: the first flag of the enumeration. write_length/3 [v,v,pairs]: counts the printed name of a variable.
# opt_arguments/3 [optspec,v,v]: the positional arguments are those of the process.
_oa_left(w::AbstractString)::Bool =
    occursin(r"^\d+ set_thread/2 \[two,", w) ||
    (
        occursin(r"^\d+ prolog_listing:listing/2 \[v,", w) &&
        occursin("option(source(true)", w)
    ) ||
    occursin(r"^\d+ prolog_listing:listing/1 \[s\] ", w) ||
    occursin(r"^\d+ prolog_debug:(debug/3|debugging/[12]) \[v[^ ]* true\(", w) ||
    occursin(
        r"^\d+ backward_compatibility:(feature/2 \[v,v\]|write_length/3 \[v,v,pairs\]) ", w
    ) ||
    occursin(r"^\d+ optparse:opt_arguments/3 \[optspec,v,v\] ", w)

# The row that knowingly differs from swipl 11.1.0: swipl's line (the .out file's) => the kernel's, pinned exactly: '$term_multitons'/2 whose
# second argument is a shorter list than the variables, the DIVERGES at term_variables_to_termv_first_cells (src/pl-prims.jl).
const _OA_OURS = Dict(
    "963 '\$term_multitons'/2 [v,nil] true('\$term_multitons'(A,[]),det)" => "963 '\$term_multitons'/2 [v,nil] fail"
)
_oa_ours(w::String)::String = get(_OA_OURS, w, w)

# Numbers of the run: the generated blank node of rdf_db and the handle of a literal map.
_oa_mask(l::AbstractString)::String =
    replace(
        l,
        r"_:genid[0-9]+" => "_:genid",
        r"'\$literal_map'\(('[^']*'|[0-9]+)\)" => "'\$literal_map'(M)"
    )

"""
Run the rows of chunk `k` and compare as they come, so that a row that ends or blocks the process leaves the report of the
rows before it: the first 60 differing rows are printed at once, the count of each predicate's differing rows when its
rows are done (`name/arity: n`), a progress line every 100 rows. A Julia exception of a row is that row's line.
`pl` is the program of the rows, `prep` and `run` its predicates that make the rows and answer one. A row may also give
the line `also` holds under its number. The rows in `apart` are not compared here: their test pins them.
Returns the number of differing rows.
"""
function _oa_kernel(
    ::Type{T}, k::Int, want::Vector{String}; pl::String=_OA_PL, prep::Symbol=:prepare,
    run::Symbol=:row_line, also::Dict{Int, String}=Dict{Int, String}(),
    mask::Function=_oa_mask, apart::Vector{Int}=Int[]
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
    for i in 1:max(n, length(want))
        w = get(want, i, "(none)")
        p = i <= length(want) ? String(split(w, ' ')[2]) : "(none)"
        if p != pred
            inpred > 0 && _oa_say(pred, ": ", inpred)
            pred, inpred = p, 0
        end
        got = i <= n ? _oa_row(T, ld, i, run) : "(none)"
        if !(i in apart) && !_oa_left(w) && mask(got) != mask(_oa_ours(w)) &&
            !(haskey(also, i) && mask(got) == mask(also[i]))
            differ += 1
            inpred += 1
            differ <= 60 && _oa_say("  kernel: ", got, "\n  want:   ", w)
        end
        i % 100 == 0 &&
            _oa_say("S13ODDARGS ", k, ": ", i, " rows done, ", differ, " differ")
    end
    inpred > 0 && _oa_say(pred, ": ", inpred)
    return differ
end

_oa_say(parts...) = (println(stderr, parts...); flush(stderr))

"The kernel's line of row `i`, the answer of the predicate `run`."
function _oa_row(::Type{T}, ld, i::Int, run::Symbol) where {T}
    g = LK.mk_expr(T, T[lk_sym(T, run), _oa_int(T, i), lk_var(T, UInt64(1))])
    try
        for a in LK.query_answers(ld, g)
            return LK.sym_text(LK.child(a, 3))
        end
    catch e
        e isa InterruptException && rethrow()
        _oa_say(
            "  trace of row ", i, ": ", first(sprint(showerror, e, catch_backtrace()), 4000)
        )
        return string(i, " JULIA ", typeof(e))
    end
    return string(i, " NOANSWER")
end

# The number in the printed name of a variable (`_123`) is that of the run.
_sg_mask(l::AbstractString)::String = replace(_oa_mask(l), r"\b_[0-9]+\b" => "_N")

"Require no differing row of group `k` of s13good_rows.pl (built-ins with ordinary arguments)."
function _sg_check(k::Int)
    want = readlines(joinpath(@__DIR__, "test_s13good_$(k)_swipl.out"))
    @test length(want) > 15      # non-vacuity: the file holds its rows
    differ = cd(mktempdir()) do
        _oa_kernel(
            _OA, k, want; pl=joinpath(@__DIR__, "s13good_rows.pl"), mask=_sg_mask
        )
    end
    differ == 0 || _oa_say("  ", differ, " of ", length(want), " rows differ")
    @test differ == 0
end

"Require no differing row."
function _oa_check(k::Int)
    want = readlines(joinpath(@__DIR__, "test_s13oddargs_$(k)_swipl.out"))
    @test length(want) > 1000      # non-vacuity: the file holds its rows
    differ = cd(() -> _oa_kernel(_OA, k, want), mktempdir())
    differ == 0 || _oa_say("  ", differ, " of ", length(want), " rows differ")
    @test differ == 0
end
