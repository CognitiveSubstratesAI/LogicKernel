# ORIGINAL: S13AGM7 — white-box test of the references that a holder outside the terms has on an atom, on every term type:
#   * pl-coverage.c: the clause blob of a site record (free_cov_symbol, unshare_coverage_data, free_state);
#   * pl-trie.c: the clause blob of a compiled trie (compile_trie, trie_discard_clause); pl-tabling.c: the tables of the transaction trail.
# No swipl predicate shows a reference count of these atoms: the values are read from the C code at the pin 18168e629eab.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — atom references of holders outside the terms: src/pl-coverage.jl, src/pl-trie.jl, src/pl-tabling.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _A7T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_a7_count(gd, w) = Int(LK.ATOM_REF_COUNT(@atomic LK.atomValue(gd.atoms, w).references))

function _a7_engine()
    gd = LK.PL_global_data{_A7T}()
    return gd, LK.PL_local_data{_A7T}(gd)
end

"The word of the clause blob of `cl`, without a reference of ours."
function _a7_clref(gd, cl)
    w = LK.blob_handle(LK.lookup_clref(gd, cl))
    LK.PL_unregister_atom(gd.atoms, w)
    return w
end

@testset "pl-coverage.c free_cov_symbol: the last user of the data gives the clause blobs back" begin
    gd, ld = _a7_engine()
    cl = gd.clauses_top_clause
    w = _a7_clref(gd, cl)
    n0 = _a7_count(gd, w)
    cov = LK.newCoverageData(_A7T)
    LK.clause_site(gd, cov, cl)
    LK.pc_call_site(gd, cov, cl, 1)
    @test _a7_count(gd, w) == n0 + 2
    LK.share_coverage_data(cov)
    ld.coverage.data = cov
    @test LK.free_coverage_data(ld)                              # '$cov_reset': one user is left
    @test ld.coverage.data === nothing
    @test _a7_count(gd, w) == n0 + 2
    LK.unshare_coverage_data(gd.atoms, cov)
    @test _a7_count(gd, w) == n0
    @test isempty(cov.objs)
end

@testset "pl-coverage.c free_state: an open enumeration is a user of the data" begin
    gd, ld = _a7_engine()
    cl = gd.clauses_top_clause
    w = _a7_clref(gd, cl)
    n0 = _a7_count(gd, w)
    cov = LK.newCoverageData(_A7T)
    ld.coverage.data = cov
    for offset in 1:2
        LK.bump(LK.pc_call_site(gd, cov, cl, offset), LK.CALL_PORT)
    end
    fid = LK.PL_open_foreign_frame(ld)
    t0 = LK.PL_new_term_refs(ld, 3)
    ctx1 = LK.control_t{_A7T}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    rc = LK.pl_cov_data3_va(ld, t0, 3, ctx1)
    @test rc != LK.FFALSE && rc != LK.FTRUE                      # an answer, with a retry
    @test ld.coverage.states.live == 1 && cov.references == 2
    @test LK.free_coverage_data(ld)                              # '$cov_reset' between two answers
    @test cov.references == 1 && _a7_count(gd, w) == n0 + 2
    cut = LK.control_t{_A7T}(LK.FRG_CUTTED, UInt(rc), nothing)
    @test LK.pl_cov_data3_va(ld, t0, 3, cut) == LK.FTRUE
    @test ld.coverage.states.live == 0 && cov.references == 0
    @test _a7_count(gd, w) == n0
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "pl-trie.c compile_trie, trie_discard_clause: the trie holds one reference on its clause blob" begin
    gd, ld = _a7_engine()
    def = gd.procedures_trie_gen_compiled2.definition
    key = LK._atom_word!(ld, lk_sym(_A7T, :zzq_agm7_key))
    tr = LK.trie_create(_A7T)
    n = LK.insert_child(tr, 1, key)
    tr.nodes[n].value = LK.ATOM_trienode                        # a set trie's value: a built-in atom
    tr.nodes[n].flags |= LK.TN_PRIMARY
    tr.value_count = 1
    w = LK.compile_trie(gd, ld, def, tr)
    @test tr.clause == w && LK.indexAtom(w) >= gd.atoms.builtin
    n1 = _a7_count(gd, w)
    @test LK.compile_trie(gd, ld, def, tr) == w                  # made once: no second reference
    @test _a7_count(gd, w) == n1
    LK.trie_discard_clause(gd, tr)
    @test tr.clause == 0 && _a7_count(gd, w) == n1 - 1
    # an empty trie's clause is the atom `fail`: built in, as `error`, so it is not counted
    tr0 = LK.trie_create(_A7T)
    f = LK.compile_trie(gd, ld, def, tr0)
    @test f == LK._atom_word!(ld, lk_sym(_A7T, :fail)) && tr0.clause == f
    @test LK.indexAtom(f) < gd.atoms.builtin
    @test LK.indexAtom(LK._atom_word!(ld, lk_sym(_A7T, :error))) < gd.atoms.builtin
    n2 = _a7_count(gd, f)
    LK.trie_discard_clause(gd, tr0)
    @test tr0.clause == 0 && _a7_count(gd, f) == n2
end

@testset "pl-tabling.c tt_add_table, tt_free_table_symbol: the trail holds the symbol of its table" begin
    gd, ld = _a7_engine()
    tr = LK.trie_create(_A7T)
    w = LK.trie_symbol(gd, tr)
    n0 = _a7_count(gd, w)
    LK.tt_add_table(ld, tr, LK.TT_TBL_INVALIDATE)
    @test ld.transaction.table_trail === nothing && _a7_count(gd, w) == n0
    ld.transaction.generation = LK.gen_t(5)
    LK.tt_add_table(ld, tr, LK.TT_TBL_INVALIDATE)
    @test _a7_count(gd, w) == n0 + 1
    @test LK.transaction_commit_tables(ld)
    @test _a7_count(gd, w) == n0
    ld.transaction.generation = LK.gen_t(0)
end
