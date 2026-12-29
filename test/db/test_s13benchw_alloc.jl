# ORIGINAL: the compile buffers the local data keeps (`comp_buffers`, S13BENCHW) — no swipl-devel counterpart (upstream: a stack local).
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — assert exports terms and imports none: src/pl-comp.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _BW = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _BW_SRC = """
:- dynamic fact/2, s/1, h/1.
a(_). b(_). c(_).
loop_none(N) :- between(1, N, _), fail.
loop_none(_).
loop_fact(N) :- between(1, N, _), assertz(fact(a, b)), fail.
loop_fact(_).
loop_rule(N) :- between(1, N, _), assertz((h(X) :- a(X), b(X), c(X))), fail.
loop_rule(_).
loop_string(N) :- between(1, N, _), assertz(s("abcdefgh")), fail.
loop_string(_).
drop :- retractall(fact(_, _)), retractall(s(_)), retractall(h(_)).
chk :- drop,
    assertz((h(X) :- a(X), b(Y), c(Y), X = Y)),
    assertz(fact(p, q)),
    assertz((h(Z) :- ( a(Z) ; b(W), c(W) ))),
    assertz((h(V) :- a(V), b(V), c(V))),
    findall(t(A, B), clause(h(A), B), L),
    L = [t(X1, (a(X1), b(Y1), c(Y1), X1 = Y1)), t(Z1, (a(Z1) ; b(W1), c(W1))), t(V1, (a(V1), b(V1), c(V1)))],
    X1 \\== Y1, Z1 \\== W1,
    clause(fact(p, q), true).
"""

function _bw_engine()
    f = joinpath(mktempdir(), "bw.pl")
    write(f, _BW_SRC)
    gd = LK.PL_global_data{_BW}()
    ld = LK.PL_local_data{_BW}(gd)
    st, ball = LK.load_file!(gd, ld, f)
    st === :ok || error("load: $st $ball")
    return gd, ld
end

"Run `name` (with the integer `n`, or none) once; whether it succeeded."
function _bw_call(gd, ld, name::Symbol, n::Int=-1)::Bool
    arity = n < 0 ? 0 : 1
    p = LK.isCurrentProcedure(sym_key(lk_sym(_BW, name)), arity, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    n < 0 || LK.PL_put_int64(ld, a, Int64(n))
    q = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, p, a
    )
    rc = LK.PL_next_solution(gd, ld, q)
    LK.PL_close_query(ld, q)
    LK.PL_close_foreign_frame(ld, fid)
    return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
end

"Allocations of one `name(200)`, the clauses dropped before it."
function _bw_allocs(gd, ld, name::Symbol)::Int
    _bw_call(gd, ld, :drop)
    g0 = Base.gc_num()
    ok = _bw_call(gd, ld, name, 200)
    d = Base.GC_Diff(Base.gc_num(), g0)
    ok || error("$name failed")
    return Base.gc_alloc_count(d)
end

@testset "S13BENCHW compilations on kept buffers give the clauses swipl gives ($(LK_TERM_IMPL))" begin
    gd, ld = _bw_engine()
    @test _bw_call(gd, ld, :chk)        # (`swipl -g chk` on the same text succeeds)
    @test _bw_call(gd, ld, :chk)        # again, on buffers that have been used
end

@testset "S13BENCHW the buffers are kept, emptied, and a nested taker gets its own ($(LK_TERM_IMPL))" begin
    gd, ld = _bw_engine()
    @test _bw_call(gd, ld, :loop_rule, 1)
    b = ld.comp_buffers
    @test b !== nothing
    @test isempty(b.codes) && isempty(b.vardefs) && isempty(b.literals) &&
        isempty(b.procedures)
    @test isempty(b.procs) && isempty(b.held_atoms) && isempty(b.ex.vars) &&
        isempty(b.ex.done)
    @test length(b.an_nodes) == 1 && b.an_nodes[1].parent == -1 && b.an_nodes[1].size == 0
    @test _bw_call(gd, ld, :loop_fact, 1)
    @test ld.comp_buffers === b
    taken = LK._take_comp_buffers!(ld)
    @test taken === b
    nested = LK._take_comp_buffers!(ld)
    @test nested !== b
    LK._give_comp_buffers!(ld, nested)
    LK._give_comp_buffers!(ld, taken)
    @test ld.comp_buffers === b
    # a large compilation's record is dropped, as upstream frees what overflowed its buffers
    big = LK._take_comp_buffers!(ld)
    append!(big.codes, zeros(eltype(big.codes), 5000))
    LK._give_comp_buffers!(ld, big)
    @test ld.comp_buffers === nothing
end

# THE PINS (reference type): allocations per assertz, the loop without the assert taken off. Counted by reading, NOT measured:
# fact: the head's export (child buffer, term) 4, compileInfo 1, Clause 1, codes 2, literals 2, procedures 1, clause reference and list 3 = 14,
# pinned at 30 (before S13BENCHW about 17 containers and 5 of the export more). Rule of three goals: six compounds exported (18), the
# variable 2, procedures 2, the rest as a fact: about 34, pinned at 60. String: as a fact with one argument and the string value: 16, pinned at 35.
@testset "S13BENCHW allocations per assertz ($(LK_TERM_IMPL))" begin
    gd, ld = _bw_engine()
    for k in (:loop_none, :loop_fact, :loop_rule, :loop_string)
        _bw_call(gd, ld, k, 200)
    end
    if LK_TERM_IMPL == "reference"
        base = minimum(_ -> _bw_allocs(gd, ld, :loop_none), 1:5)
        for (name, most) in ((:loop_fact, 30), (:loop_rule, 60), (:loop_string, 35))
            per = (minimum(_ -> _bw_allocs(gd, ld, name), 1:5) - base) / 200
            println("S13BENCHW allocs per assertz $name: $per")
            @test per <= most
        end
    end
end
