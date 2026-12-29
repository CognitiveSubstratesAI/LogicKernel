# ORIGINAL: what a suspended goal keeps while it waits for answers (swipl-devel 0a87c73c5: a suspension is a fast heap term whose
# atoms stay local) and the trie node '$mono_idg_changed'/2 takes. test_s13pin5_swipl.pl prints a line for each row; the kernel's are
# compared with test_s13pin5_swipl.out, written by swipl 11.1.0 (af9e2e7e). No live run: the swipl on PATH is 10.1.20, which has
# no local atoms.
# NOT RUN on the kernel when written (edit-only, S13PIN5): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P5T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _P5_PL = joinpath(@__DIR__, "test_s13pin5_swipl.pl")
const _P5_OUT = joinpath(@__DIR__, "test_s13pin5_swipl.out")
const _P5_ROWS = (
    :local, :copy, :twice, :node, :clause, :wrong, :unbound, :lazy, :lazy_wrong
)

"The program loaded into a fresh database: its engine."
function _p5_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _P5_PL)
    @test st === :ok && ball === nothing
    return gd, ld
end

"The kernel's line of the row `name`."
function _p5_row(::Type{T}, ld, name::Symbol)::String where {T}
    g = LK.mk_expr(T, T[lk_sym(T, :row), lk_sym(T, name), lk_var(T, UInt64(1))])
    q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
    for a in LK.query_answers(ld, q)
        return LK.sym_text(LK.child(LK.child(a, 3), 3))
    end
    return "$name NOROW"
end

@testset "S13PIN5: suspensions and monotonic nodes == swipl 11.1.0's (the .out), through a program" begin
    want = readlines(_P5_OUT)
    @test length(want) == length(_P5_ROWS)
    @test want[1] == "local [1,local(1)]" && want[4] == "node yes"
    _, ld = _p5_load(_P5T)
    for (name, w) in zip(_P5_ROWS, want)
        g = _p5_row(_P5T, ld, name)
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
        @test g == w
    end
end

@testset "S13PIN5: the queue entry of a node is its id in the trie (kernel only)" begin
    gd = LK.PL_global_data{_P5T}()
    ld = LK.PL_local_data{_P5T}(gd)
    tr = LK.trie_create(_P5T)
    LK.trie_serial!(gd, tr)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_pointer(ld, t, LK.trie_node_handle(tr, 7))
    @test LK.get_mono_answer(ld, t) == 7
    @test LK.PL_put_integer(ld, t, 0)
    @test LK.get_mono_answer(ld, t) == 0 && LK.PL_exception(ld, 0) == 0
end

@testset "S13PIN9: an answer of a wrong type leaves its error pending and the call succeeds; 0 is not queued (kernel only)" begin
    gd = LK.PL_global_data{_P5T}()
    ld = LK.PL_local_data{_P5T}(gd)
    tr = LK.trie_create(_P5T)
    LK.trie_serial!(gd, tr)
    t = LK.PL_new_term_ref(ld)                          # unbound
    @test LK.mono_queue_answer(ld, tr, t)
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    IN = LK.idg_node{_P5T}
    child = LK.idg_new(ld, tr)::IN
    m = LK.idg_mdep{_P5T, IN}(
        LK.IDG_MDEP_MAGIC, false, UInt32(0), nothing, child, Int[], 0, nothing
    )
    @test !LK.mdep_queue_answer(ld, m, 0) && isempty(m.queue)
    @test !LK.mdep_queue_answer(ld, m, 7) && m.queue == [7]
    @test LK.mdep_queue_answer(ld, m, 0) && m.queue == [7]
end

# The answer 0 of `'$mono_idg_changed'/2` after its type error is not queued (src/pl-tabling.jl mdep_queue_answer, a named divergence;
# pl-tabling.c:10480-10496 at af9e2e7e queues it). What a caller sees: the call succeeds and the lazy table is marked as changed, as in
# swipl (the row lazy_wrong); its next re-evaluation gets the real answers alone, and the table is valid after it. By hand, not swipl's.
@testset "S13RULED1: a lazy table re-evaluated after an answer of a wrong type (kernel only)" begin
    _, ld = _p5_load(_P5T)
    @test _p5_row(_P5T, ld, :lazy_again) == "lazy_again [[1],0,[1,3],0]"
end
