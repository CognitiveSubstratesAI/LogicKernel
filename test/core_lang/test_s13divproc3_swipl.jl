# ORIGINAL: S13DIVPROC3 — pl-modul.c, pl-proc.c, pl-op.c and pl-prof.c (pin 18168e629eab) read function by function against src/pl-modul.jl,
# src/pl-proc.jl, src/pl-op.jl and src/pl-prof.jl: the differences repaired there.
# Every goal of `_D3_PROGRAM` is true in swipl 11.1.0 (af9e2e7e, `swipl` on the same text, 2026-12-25).
# NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the module and predicate predicates: src/pl-modul.jl, src/pl-proc.jl, src/pl-op.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _D3 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# g_size_index: with 40 clauses the index has 64 buckets whatever the keys hash to (perfect_size, pl-index.c, tries up to 32 only). With 20
# it depends on the hash: swipl 10.1.20 takes 64 buckets, the hash of upstream's bb4ccf71, which hashIndex follows, needs 32.
const _D3_PROGRAM = raw"""
s13m_new(M) :- '$set_source_module'(O, M), '$set_source_module'(O).
s13m_size(M, S) :- '$module_property'(M, size(S)).
s13m_preds(M, N) :- forall(between(1, N, I), ( atom_concat(k, I, F), dynamic(M:F/1) )).

g_size_empty_module :- s13m_new(s13m_a), s13m_size(s13m_a, 688).
g_size_procedure :- dynamic(s13m_b:p/1), s13m_size(s13m_b, 864), predicate_property(s13m_b:p(_), size(152)).
g_size_clause :-
    dynamic(s13m_c:p/1), assertz(s13m_c:p(1)), s13m_size(s13m_c, 976), predicate_property(s13m_c:p(_), size(264)),
    assertz(s13m_c:p(2)), s13m_size(s13m_c, 1088), predicate_property(s13m_c:p(_), size(376)).
g_size_procedure_table :-
    s13m_preds(s13m_d, 16), s13m_size(s13m_d, S16), S16 =:= 688+16*176,
    s13m_preds(s13m_d, 17), s13m_size(s13m_d, S17), S17 =:= 688+17*176+48*16.
g_size_export_table :-
    s13m_preds(s13m_e, 9), forall(between(1, 8, I), ( atom_concat(k, I, F), '@'(export(F/1), s13m_e) )),
    s13m_size(s13m_e, S8), S8 =:= 688+9*176,
    '@'(export(k9/1), s13m_e), s13m_size(s13m_e, S9), S9 =:= 688+9*176+24*16.
g_size_operator_table :-
    s13m_new(s13m_f), s13m_size(s13m_f, 688), op(200, xfx, s13m_f:s13m_op), s13m_size(s13m_f, 896),
    op(200, fy, s13m_f:s13m_op), op(300, xfx, s13m_f:s13m_op2), s13m_size(s13m_f, 896).
g_size_import :-
    dynamic(s13m_g:p/1), '@'(export(p/1), s13m_g), assertz(s13m_g:p(1)), s13m_new(s13m_h), '@'(import(s13m_g:p/1), s13m_h),
    s13m_size(s13m_h, S), S =:= 688+24.
g_size_foreign :- predicate_property(system:atom_length(_, _), size(168)).
g_size_index :-
    dynamic(s13m_i:p/1), forall(between(1, 40, I), assertz(s13m_i:p(I))),
    predicate_property(s13m_i:p(_), size(S0)), S0 =:= 152+40*112,
    s13m_i:p(7), predicate_property(s13m_i:p(_), size(S1)), S1 =:= S0+16+64+64*32+40*24.
g_nocreate :- \+ '$c_current_predicate'(_, s13m_none:foo(_)), \+ '$current_module'(s13m_none, _).
g_strip_cyclic :-
    X = s13m_m:X, catch(strip_module(X, _, _), error(E, _), true), nonvar(E), E = type_error(T, _), T == acyclic_term.
g_strip_cyclic_twice :-
    X = s13m_m:X, forall(between(1, 40, _), catch(strip_module(X, _, _), error(type_error(acyclic_term, _), _), true)),
    strip_module(a:b, M, P), M-P == a-b.
"""

function _d3_new()
    gd = LK.PL_global_data{_D3}()
    ld = LK.PL_local_data{_D3}(gd)
    ld.GD = gd
    f = joinpath(mktempdir(), "s13divproc3.pl")
    write(f, _D3_PROGRAM)
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("the consult failed")
    return gd, ld
end

"Whether the goal `name` of the program is true (false also for an exception)."
function _d3_true(gd, ld, name::Symbol)::Bool
    proc = LK.isCurrentProcedure(LK.sym_key(lk_sym(_D3, name)), 0, LK.MODULE_user(gd))
    proc === nothing && error("no predicate $name")
    fid = LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_ref(ld)
    rc = LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
    LK.PL_discard_foreign_frame(ld, fid)
    return rc
end

const _D3_GOALS = [Symbol(m.captures[1]) for m in eachmatch(r"^(g_\w+) :-"m, _D3_PROGRAM)]

@testset "programs: every goal is true, as in swipl" begin
    gd, ld = _d3_new()
    @test length(_D3_GOALS) >= 12
    @testset "$g" for g in _D3_GOALS
        @test _d3_true(gd, ld, g)
    end
end

@testset "_sizeof_tableWP: a full table grows by four (os/pl-table.c:260-300)" begin
    # measured in swipl 10.1.20: 16 places for 16 procedures, 64 for 17 and for 64, 256 for 65
    for (n, len) in ((0, 16), (16, 16), (17, 64), (64, 64), (65, 256))
        @test LK._sizeof_tableWP(n, 16) == 80 + 16 * len
    end
    @test LK._sizeof_tableWP(9, 8) == 80 + 16 * 32
end

@testset "stripModuleName_cells gives the temporary reference of its error back (pl-modul.c:797-801)" begin
    gd, ld = _d3_new()
    top = ld.tmp_top
    @test _d3_true(gd, ld, :g_strip_cyclic_twice)
    @test ld.tmp_top == top
end
