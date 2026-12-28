# ORIGINAL: which handles are pointer integers (swipl-devel 0bf03c7fb), one row per class of handle that Prolog can hold:
# test_s13ptr2_swipl.pl prints for each the kind of the handle (is_address/1) and what its reader answers for the plain
# integer of the same value; the kernel's lines are compared with test_s13ptr2_swipl.out, written by swipl 11.1.0 (af9e2e7e).
# No live run: the swipl on PATH is 10.1.20, which has no pointer integers. The last testset is white-box: the literal map
# (atom_map.c:211; the 11.1.0 build has no rdf_db) and a trie node past the arena.
# NOT RUN on the kernel when written (edit-only, S13PTR2): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P2T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _P2_PL = joinpath(@__DIR__, "test_s13ptr2_swipl.pl")
const _P2_OUT = joinpath(@__DIR__, "test_s13ptr2_swipl.out")
const _P2_ROWS = (
    :quasi, :trie_node, :trie_node_read, :fast_record, :component, :profile_node,
    :sgml_parser, :dtd
)

"The program loaded into a fresh database: its engine."
function _p2_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _P2_PL)
    @test st === :ok && ball === nothing
    return gd, ld
end

"The kernel's line of the row `name`."
function _p2_row(::Type{T}, ld, name::Symbol)::String where {T}
    g = LK.mk_expr(T, T[lk_sym(T, :row), lk_sym(T, name), lk_var(T, UInt64(1))])
    q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
    for a in LK.query_answers(ld, q)
        return LK.sym_text(LK.child(LK.child(a, 3), 3))
    end
    return "$name NOROW"
end

@testset "S13PTR2: the kind of each handle == swipl 11.1.0's (the .out), through a program" begin
    want = readlines(_P2_OUT)
    @test length(want) == length(_P2_ROWS)
    @test count(contains("ptr"), want) == 6 && count(endswith(" plain"), want) == 1
    _, ld = _p2_load(_P2T)
    for (name, w) in zip(_P2_ROWS, want)
        g = _p2_row(_P2T, ld, name)
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
        @test g == w
    end
end

@testset "S13PTR2: the literal map's handle, a trie node past the arena (kernel only)" begin
    gd = LK.PL_global_data{_P2T}()
    ld = LK.PL_local_data{_P2T}(gd)
    # '$literal_map'(Ptr): the reader takes the pointer integer and refuses the plain integer of its value
    m = LK.PL_new_term_ref(ld)
    @test LK.new_atom_map(ld, m)
    a = LK.PL_new_term_ref(ld)
    @test LK._PL_get_arg(ld, 1, m, a)
    n = LK.PL_get_pointer(ld, a)
    @test n !== nothing && LK.get_atom_map(ld, m) === gd.atom_maps[n]
    plain = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_integer(ld, plain, n)
    bad = LK.PL_new_term_ref(ld)
    f = LK.PL_new_functor(ld, LK.mk_sym(_P2T, Symbol("\$literal_map")), 1)
    @test LK.PL_cons_functor_v(ld, bad, f, plain)
    @test LK.get_atom_map(ld, bad) === nothing && LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    # a pointer integer whose trie lives and whose node does not: existence_error(trie_node, H), not a read past the arena
    tr = LK.trie_create(_P2T)
    LK.trie_serial!(gd, tr)
    ctx = LK.foreign_context{_P2T}(0, UInt(0), nothing)
    t = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_put_pointer(ld, t, LK.trie_node_handle(tr, length(tr.nodes) + 1000))
    @test LK.pl_trie_term2_va(ld, t, 2, ctx) == LK.FFALSE
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
end
