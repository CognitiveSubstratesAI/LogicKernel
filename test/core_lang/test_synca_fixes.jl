# ORIGINAL: the rows of S13SYNA and S13SYNA2, changes of swipl-devel between 10.1.20 and 11.1.0 that had not been ported or only in part:
# pl-prims.c 8783a5bd8 (functor collection), pl-srcfile.c 6db40cf64; and retract/1 inside the event hook of retract/1. The expected values
# of sa3 and sa5 are swipl 11.1.0's (af9e2e7e, asked on 2026-12-25; sa3: 1, and 10.1.20, which collects no functor: 500). The other rows read the kernel's own data, from the C. No row: the fence of
# clause GC after the transaction starts (54b16a287) and the one before the new functor table (770758788), which only a race shows.
# test/core_lang/test_synca_fixes.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — functors and source files are kept on every term layer: src/pl-prims.jl, src/pl-srcfile.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SA = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_sa(s::String) = lk_sym(_SA, Symbol(s))

function _sa_new(text::Union{Nothing, String}=nothing)
    gd = LK.PL_global_data{_SA}()
    ld = LK.PL_local_data{_SA}(gd)
    if text !== nothing
        f = joinpath(mktempdir(), "synca.pl")
        write(f, text)
        st, _ = LK.load_file!(gd, ld, f)
        st === :ok || error("load failed")
    end
    return gd, ld
end

"The outcome of `name/0`: `:yes`, `:no` or `:exception`."
function _sa_run(gd, ld, name::Symbol)::Symbol
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_SA, name)), 0, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    flags = LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS
    qid = LK.PL_open_query(gd, ld, nothing, flags, proc, LK.PL_new_term_refs(ld, 1))
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    rc == LK.PL_S_EXCEPTION && return :exception
    return rc == LK.PL_S_FALSE ? :no : :yes
end

"The word of the functor `name/arity`, 0 if there is none."
_sa_functor(ld, name::String, arity::Int) =
    LK.isCurrentFunctor(ld.functors, LK._atom_word!(ld, _sa(name)), arity)
_sa_permanent(ld, f) =
    (@atomic LK.valueFunctor(ld.functors, f).references) & LK.FUNCTOR_PERMANENT_REF != 0

@testset "sa1 PL_unify_functor: the functor of a new term can be collected, a check makes none" begin
    gd, ld = _sa_new()
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    @test _sa_functor(ld, "sa1_f", 2) == 0
    @test LK.PL_unify_functor(ld, t, _sa("sa1_f"), 2)
    f = _sa_functor(ld, "sa1_f", 2)
    @test f != 0 && !_sa_permanent(ld, f)
    @test LK.PL_unify_functor(ld, t, _sa("sa1_f"), 2)
    @test !LK.PL_unify_functor(ld, t, _sa("sa1_g"), 2)
    @test _sa_functor(ld, "sa1_g", 2) == 0
end

@testset "sa2 a term of the interface copied to the stack: its functors can be collected" begin
    gd, ld = _sa_new()
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    a = _sa("sa2_a")
    inner = mk_expr(_SA, _SA[_sa("sa2_g"), a])
    LK.putSlotValue!(ld, t + 1, mk_expr(_SA, _SA[_sa("sa2_f"), inner, a]))
    f, g = _sa_functor(ld, "sa2_f", 2), _sa_functor(ld, "sa2_g", 1)
    @test f != 0 && g != 0 && !_sa_permanent(ld, f) && !_sa_permanent(ld, g)
    ld.slots[t + 1] = LK._compound_word!(ld, mk_expr(_SA, _SA[_sa("sa2_h"), a]))
    h = _sa_functor(ld, "sa2_h", 1)
    @test h != 0 && !_sa_permanent(ld, h)
    @test LK.PL_unify_functor(ld, t, _sa("sa2_h"), 1)
end

@testset "sa3 functors made by functor/3, in a clause and read back by clause/2 are collected" begin
    gd, ld = _sa_new(
        raw"""
:- dynamic sa3_k/1.
sa3_step(I) :-
    atom_concat(sa3_f_, I, N),
    functor(T, N, 2),
    arg(1, T, a),
    assertz((sa3_k(X) :- X = T, true)),
    clause(sa3_k(_), B),
    B = (_ = T2, true),
    functor(T2, N, 2),
    retract((sa3_k(_) :- _)).
sa3 :-
    garbage_collect_atoms,
    statistics(functors, F0),
    forall(between(1, 500, I), sa3_step(I)),
    garbage_collect_clauses, garbage_collect_atoms,
    garbage_collect_clauses, garbage_collect_atoms,
    statistics(functors, F1),
    F1-F0 < 100.
"""
    )
    @test _sa_run(gd, ld, :sa3) === :yes
end

# the one functor `clause/2` builds that no procedure and no clause holds: the `call/N` of an `I_CALLN` (only N is in the code). The
# other functors the decompiler builds are built-in ones or those of procedures, permanent already.
@testset "sa3 clause/2 leaves the functor of the call/30 it decompiles volatile (pl-comp.c build_term)" begin
    gd, ld = _sa_new(
        raw"""
:- dynamic sa3p_k/1.
sa3p :-
    functor(C, call, 30),
    arg(1, C, G),
    assertz((sa3p_k(G) :- C)),
    clause(sa3p_k(_), B),
    functor(B, call, 30).
"""
    )
    @test _sa_run(gd, ld, :sa3p) === :yes
    f = _sa_functor(ld, "call", 30)
    @test f != 0 && !_sa_permanent(ld, f)
end

@testset "sa4 '\$end_aux'/2 drops the last reference of an empty file: the file is destroyed" begin
    gd, ld = _sa_new()
    LK.PL_open_foreign_frame(ld)
    ctx = LK.foreign_context{_SA}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    name = _sa("/no/such/sa4")
    t = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, t, name)
    @test LK.pl_start_aux2_va(ld, t, 2, ctx) == LK.FTRUE            # A2 = [], one reference
    sf = LK.lookupSourceFile(gd, name, false)
    @test sf !== nothing && sf.magic == LK.SF_MAGIC
    @test LK.releaseSourceFile(gd, ld, sf) && (@atomic sf.references) == 1
    @test LK.pl_end_aux2_va(ld, t, 2, ctx) == LK.FTRUE
    @test sf.magic == 0 && LK.lookupSourceFile(gd, name, false) === nothing
end

@testset "sa5 an event hook that calls retract/1 leaves the retract/1 it interrupts alone" begin
    gd, ld = _sa_new(
        raw"""
:- dynamic sa5_p/1, sa5_q/1.
sa5_p(1). sa5_p(2). sa5_p(3).
sa5_q(1). sa5_q(2). sa5_q(3). sa5_q(4).
sa5_hook(retract, _) :- retract(sa5_q(_)), !.
sa5_hook(_, _).
sa5 :-
    prolog_listen(sa5_p/1, sa5_hook),
    findall(X, retract(sa5_p(X)), Xs),
    prolog_unlisten(sa5_p/1, sa5_hook),
    findall(Y, sa5_q(Y), Ys),
    Xs == [1,2,3], \+ sa5_p(_), Ys == [4].
"""
    )
    @test _sa_run(gd, ld, :sa5) === :yes
end
