# ORIGINAL: S13GVIZ — a differential of library(graphviz) and its foreign half (packages/graphviz/graphviz4pl.jl) against
# upstream's graphviz4pl.c (packages-graphviz 339d59372f1e) under swipl 10.1.20; no swipl-devel counterpart.
# test/library/test_s13gviz_swipl.jl — one program (test_s13gviz_swipl.pl): the rows t(Name, Line) compared with
# test_s13gviz_swipl.out, which that C printed over Graphviz 2.42.2-9ubuntu0.1 (gvPluginList with the fourth argument that version
# declares; the neato plugin could not be opened, so `dot` is the only engine). The rows need the same Graphviz here: where it is
# missing or another version, the first testset checks the refusal and the rows are NOT compared (the file says so).
# NOT RUN when written (edit-only): every expectation on the kernel is UNVERIFIED: gate decides.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same but for t39 and t40, a text with a 0 code, which PL_get_chars() refuses since f22d8c51b (pl-fli.c).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _GVS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _GVS_PL = joinpath(@__DIR__, "test_s13gviz_swipl.pl")
const _GVS_OUT = joinpath(@__DIR__, "test_s13gviz_swipl.out")
const _GVS_NROWS = 53

"The writeq text of the formal of the pending exception of `ld`, which is cleared."
function _gvs_formal(ld)::String
    formal = LK.PL_new_term_ref(ld)
    @test LK.PL_get_arg(ld, 1, LK.PL_exception(ld, 0), formal)
    text = String(copy(LK.PL_get_chars(ld, formal, UInt32(LK.CVT_WRITEQ | LK.REP_UTF8))))
    LK.PL_clear_exception(ld)
    return text
end

"The kernel's lines `NAME ANSWER` of the rows."
function _gvs_kernel(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _GVS_PL)
    @test st === :ok && ball === nothing
    lines = String[]
    for i in 1:_GVS_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
        found = false
        for a in LK.query_answers(ld, q)
            found = true
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        found || push!(lines, name * " NOROW")
    end
    return lines
end

"A line without the list of engines of the message `Layout type: ... not recognized`: it names the plugins of this host."
_gvs_line(s::String)::String = replace(s, r"(Use one of:)[^\\]*" => s"\1")

"Whether the Graphviz the offsets belong to is here, and if not the formal of the refusal."
function _gvs_library()::Tuple{Bool, String}
    ld = LK.PL_local_data{_GVS}(LK.PL_global_data{_GVS}())
    LK.gv_find_library(ld) && return (true, "")
    return (false, _gvs_formal(ld))
end
const _GVS_LIVE, _GVS_WHY = _gvs_library()

@testset "S13GVIZ: the library is there, or refused by name" begin
    if !_GVS_LIVE
        @test startswith(_GVS_WHY, "shared_object(open,'library(graphviz) needs ")
        @test occursin(r"libgvc\.so\.6|libcgraph\.so\.6", _GVS_WHY)
        # library(graphviz)'s use_foreign_library/1 ends in this install function: it raises that error and binds nothing
        gd = LK.PL_global_data{_GVS}()
        ld = LK.PL_local_data{_GVS}(gd)
        @test LK.install_graphviz4pl(gd, ld, LK.MODULE_user(gd)) === nothing
        @test _gvs_formal(ld) == _GVS_WHY
        @info "test_s13gviz_swipl: the rows were NOT compared, Graphviz is refused here" _GVS_WHY
    end
    @test _GVS_LIVE == isempty(_GVS_WHY)
end

@testset "S13GVIZ: library(graphviz) == upstream's C (the .out), through a program" begin
    want = readlines(_GVS_OUT)
    # non-vacuity: every row answered, successes, failures and errors among them
    @test length(want) == _GVS_NROWS
    # (t39 and t40, a text with the character 0, are errors since 11.1.0: representation_error(nul_terminated_string(Text)))
    @test count(contains(" yes("), want) == 30
    @test count(contains(" ex("), want) == 18
    @test count(endswith(" no"), want) == 5
    if _GVS_LIVE
        got = _gvs_line.(_gvs_kernel(_GVS))
        want = _gvs_line.(want)
        for (g, w) in zip(got, want)
            g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
        end
        @test got == want
    end
end

if _GVS_LIVE
    # packages-graphviz 84c2fdf: a cluster no engine has laid out has no layout record and is left out
    @testset "S13GVIZ: a graph that is not laid out has no clusters to report" begin
        ld = LK.PL_local_data{_GVS}(LK.PL_global_data{_GVS}())
        LK.PL_open_foreign_frame(ld)
        text = "digraph { subgraph cluster_0 { a; subgraph cluster_1 { b; } } }"
        g = @ccall LK.libcgraph.agmemread(text::Cstring)::Ptr{Cvoid}
        @test g != C_NULL
        clusters = LK.PL_new_term_ref(ld)
        @test LK.gv_unify_clusters(ld, clusters, g)
        @test LK.PL_is_variable(ld, clusters)
        @ccall LK.libcgraph.agclose(g::Ptr{Cvoid})::Cint
    end

    @testset "S13GVIZ: the plugins are tried once, and lie by libgvc" begin
        LK.gv_load_plugins()
        @test all(p -> p.tried, LK.gv_statics.loadable)
        @test LK.gv_load_plugins() == 0
        @test b"dot" in LK.gv_layout_engines()
        gvc = LK.PL_dlopen(LK.libgvc, LK.RTLD_NOW)
        @test LK.gv_dir_of(LK.PL_dlsym(gvc, "gvContext")) !== nothing
    end
end
