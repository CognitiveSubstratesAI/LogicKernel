# ORIGINAL: the shared half of the test_s13plpk_*_upstream.jl runners (S13PLPK): the rows of s13plpk_upstream.pl.
# The including file binds `LK`, includes term_under_test.jl and passes its term type.

const _PK_PL = joinpath(@__DIR__, "s13plpk_upstream.pl")
const _PK_PACKAGES = normpath(joinpath(@__DIR__, "..", "..", "packages"))

"The kernel's answers of the rows `names`, each as `NAME ANSWER`, in one fresh database."
function _pk_kernel(::Type{T}, names::Vector{Symbol}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _PK_PL)
    @test st === :ok && ball === nothing
    lines = String[]
    for name in names
        g = LK.mk_expr(
            T,
            T[
                lk_sym(T, :t),
                lk_sym(T, name),
                lk_sym(T, Symbol(_PK_PACKAGES)),
                lk_var(T, UInt64(1))
            ]
        )
        q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
        n = 0
        for a in LK.query_answers(ld, q)
            n += 1
            push!(lines, "$name " * LK.sym_text(LK.child(LK.child(a, 3), 4)))
        end
        n == 0 && push!(lines, "$name NOROW")
    end
    return lines
end
