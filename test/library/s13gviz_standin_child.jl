# ORIGINAL: the child program of test_s13gviz_standin.jl: library(graphviz) over the stand-in of the Graphviz libraries that test
# builds and names in LD_LIBRARY_PATH; not a test file of its own. It prints a line a row, `NAME ANSWER`.
# TERM TYPES PER CHUNK: REFERENCE — the test that starts it sets the scope; this program runs on the reference type
using LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

# The package of the test's own tree. Its process may have definitions of graphviz4pl.jl that are not in the compiled package (a
# tree other than the package's own, a fault planted there): the definitions that differ are evaluated here too.
function _gvc_own_tree()::Nothing
    rel = joinpath("packages", "graphviz", "graphviz4pl.jl")
    mine = joinpath(@__DIR__, "..", "..", rel)
    loaded = joinpath(pkgdir(LogicKernel), rel)
    read(mine) == read(loaded) && return nothing
    top(p) = filter(x -> x isa Expr, Meta.parseall(read(p, String); filename=p).args)
    old = Set(string(Base.remove_linenums!(e)) for e in top(loaded))
    for e in top(mine)
        string(Base.remove_linenums!(copy(e))) in old || Core.eval(LogicKernel, e)
    end
    return nothing
end

function _gvc_run(::Type{T}, program::String, names::Vector{String})::Nothing where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, program)
    (st === :ok && ball === nothing) || error("not loaded: $st $ball")
    for name in names
        g = LK.mk_expr(T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))])
        q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
        found = false
        for a in LK.query_answers(ld, q)
            found = true
            println(name, " ", LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        found || println(name, " NOROW")
    end
    return nothing
end

_gvc_own_tree()
Base.invokelatest(
    _gvc_run,
    lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}}),
    String(ARGS[1]),
    String.(ARGS[2:end])
)
