# ORIGINAL: LK-ONLY — one white-box row of pl-trie.c compile_trie: a trie is compiled once (pl-trie.c:5112-5116 `if ( (dbref = trie->clause) ) return dbref;`).
# It is in a file of its own because a second compile that does not return the first clause loops in `goto retry` (its compare-and-swap fails for ever)
# when the clause can be added, so the row has to make adding one fail: the predicate is marked single sided unification, then a normal clause is refused.
# The same property through '$trie_compile'/2 is row t51 of test_trie_compiled_swipl.jl (swipl: the two clause references are equal).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TCO = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "compile_trie returns the clause it made before, and adds none" begin
    gd = LK.PL_global_data{_TCO}()
    ld = LK.PL_local_data{_TCO}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    def = gd.procedures_trie_gen_compiled2.definition
    tr = LK.trie_create(_TCO)
    nid = LK.insert_child(tr, 1, LK._atom_word!(ld, lk_sym(_TCO, :zzq_once_key)))
    tr.nodes[nid].value = LK.ATOM_trienode                      # a set trie's value: a built-in atom
    tr.nodes[nid].flags |= LK.TN_PRIMARY
    tr.value_count = 1
    w = LK.compile_trie(gd, ld, def, tr)
    @test w != 0 && tr.clause == w
    n = def.impl_clauses.number_of_clauses
    def.flags |= LK.P_SSU_DET                                   # from here on a normal clause is refused, with a permission error
    @test LK.compile_trie(gd, ld, def, tr) == w
    @test ld.exception_term == 0
    @test tr.clause == w && def.impl_clauses.number_of_clauses == n
end
