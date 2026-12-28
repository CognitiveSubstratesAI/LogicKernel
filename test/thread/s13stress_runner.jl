# ORIGINAL: LK-ONLY (S13STRESS). Runs the rows of a stress program and compares them with swipl's output. Included by
# test/thread/test_s13stress_swipl.jl and test/library/test_s13stresspkg_swipl.jl after term_under_test.jl.

"`LOGICKERNEL_STRESS`: how many times the usual number of steps a row does."
s13stress_scale()::Int = max(1, parse(Int, get(ENV, "LOGICKERNEL_STRESS", "1")))

"The answers `X` of `user:name(args..., X)`, each an atom's text."
function _s13stress_ask(
    ld, ::Type{T}, name::Symbol, args::Vector{T}
)::Vector{String} where {T}
    goal = LK.mk_expr(T, T[lk_sym(T, name); args; lk_var(T, UInt64(1))])
    q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), goal])
    n = length(args) + 2
    return String[
        LK.sym_text(LK.child(LK.child(a, 3), n)) for a in LK.query_answers(ld, q)
    ]
end

"""
Load `base.pl` in a fresh database and ask `t(Name, Line)` for the name at the start of each line of `base.out`, which has `nrows`
lines. After a row whose threads did not end in time the rest is not asked: those threads still run, and hold a Julia thread each.
"""
function s13stress_file(::Type{T}, base::String, nrows::Int) where {T}
    want = readlines(base * ".out")
    names = String[first(split(l, ' ')) for l in want]
    # non-vacuity: a line for each row of the program, no line that is an error of swipl's
    @test length(want) == nrows
    @test names == [m[1] for m in eachmatch(r"^row\((\w+),"m, read(base * ".pl", String))]
    @test !any(l -> contains(l, r"raised|failed|timeout|error\("), want)
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, base * ".pl")
    @test st === :ok && ball === nothing
    scale = s13stress_scale()
    if scale > 1
        @test _s13stress_ask(ld, T, :s13_set_scale, T[lk_gnd(T, scale)]) == ["ok"]
    end
    stuck = false
    for (name, line) in zip(names, want)
        @testset "$name" begin
            if stuck
                @test "$name was not asked" == line
            else
                t0 = time()
                got = _s13stress_ask(ld, T, :t, T[lk_sym(T, Symbol(name))])
                @info "[s13stress] $name $(round(time() - t0; digits=2)) s"
                @test got == [line]
                stuck = any(contains("timeout"), got)
            end
        end
    end
    return nothing
end
