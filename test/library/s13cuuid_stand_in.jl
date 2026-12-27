# ORIGINAL: the child program of test_s13cuuid_swipl.jl: `ossp_uuid/2` over the stand-in of libossp-uuid that test builds and
# names in LD_PRELOAD; not a test file of its own. It prints a line a row, `NAME ANSWER`.
# TERM TYPES PER CHUNK: REFERENCE — the test that starts it sets the scope; this program runs on the reference type
using LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

function _uu_stand_in(::Type{T}, rows::Vector{Pair{String, String}})::Nothing where {T}
    path = joinpath(mktempdir(), "stand_in.pl")
    open(path, "w") do io
        println(io, ":- use_foreign_library(foreign(uuid)).")
        for (name, opts) in rows
            println(
                io,
                "s($name, L) :- catch((ossp_uuid(U, [$opts]) -> R = U ; R = no), error(R, _), true), format(atom(L), \"~q\", [R])."
            )
        end
    end
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    LK.load_file!(gd, ld, path)
    for (name, _) in rows
        g = LK.mk_expr(T, T[lk_sym(T, :s), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))])
        q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
        for a in LK.query_answers(ld, q)
            println(name, " ", LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
    end
    return nothing
end

_uu_stand_in(
    lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}}),
    [first(p) => last(p) for p in (split(a, '='; limit=2) for a in ARGS)] .|>
    (p -> String(p.first) => String(p.second))
)
