# ORIGINAL: S13TRIEAGB — white-box test of `LD->atoms.unregistering` at the atom releases of pl-tabling.c, on every term type:
# tt_free_table_symbol (through tbl_trail_free), mono_index_release, the lost compare-and-swap of
# get_answer_table (install_shared_table) and remove_conditional_answer (through trie_delete).
# The field is no answer of swipl, so the expected values are read from the C code at the pin 18168e629eab: `unregister_atom`
# (pl-atom.c) stores the atom when its count reaches 0 and the thread has an LD.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — atom releases of the tables: src/pl-tabling.jl, src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_tb_ap(ld, w) = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))
"The references of the atom of the word `w`, without the flags of the word."
_tb_refs(ld, w) = LK.ATOM_REF_COUNT(@atomic _tb_ap(ld, w).references)

"The word of a new atom named `name`, registered once."
function _tb_atom(ld::LK.PL_local_data{T}, name::String) where {T}
    a = LK.PL_new_atom(ld, Vector{UInt8}(codeunits(name)))
    w = LK._atom_word!(ld, a)
    LK.PL_register_atom(ld.atoms, w)                    # the word of an engine's cache holds no reference
    @test LK.indexAtom(w) >= ld.atoms.builtin
    return w
end

function _tb_new(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    return gd, LK.PL_local_data{T}(gd)
end

"`run(ld_or_nothing)` with `unregistering` cleared first; the field afterwards."
function _tb_run(run, ld, with_ld::Bool)
    @atomic ld.atoms_unregistering = 0
    run(with_ld ? ld : nothing)
    return (@atomic ld.atoms_unregistering)
end

@testset "tt_free_table_symbol releases the table's symbol and records it" begin
    for with_ld in (true, false)
        gd, ld = _tb_new(_TT)
        w = _tb_atom(ld, "tb_free_$(with_ld)")
        @test _tb_refs(ld, w) == 1
        got = _tb_run(l -> LK.tt_free_table_symbol(ld.atoms, w, 0, l), ld, with_ld)
        @test _tb_refs(ld, w) == 0
        @test got == (with_ld ? w : 0)
    end
end

@testset "tbl_trail_free passes ld to the hook" begin
    for with_ld in (true, false)
        gd, ld = _tb_new(_TT)
        w = _tb_atom(ld, "tb_trail_$(with_ld)")
        tt = LK.tbl_trail()
        tt.tables[w] = 0
        got = _tb_run(l -> LK.tbl_trail_free(ld.atoms, tt, l), ld, with_ld)
        @test _tb_refs(ld, w) == 0
        @test got == (with_ld ? w : 0)
        @test isempty(tt.tables)
    end
end

@testset "mono_index_release releases the symbol of the index trie" begin
    for with_ld in (true, false)
        gd, ld = _tb_new(_TT)
        answers = LK.trie_create(_TT)
        LK.trie_serial!(gd, answers)
        src = LK.idg_new(ld, answers)::LK.idg_node{_TT}
        index = LK.trie_create(_TT)
        i = LK.trie_serial!(gd, index)
        symbol = LK.trie_symbol(gd, index)
        @test _tb_refs(ld, symbol) == 1                 # the reference of `mono_index_build`
        src.mono = LK.idg_mono{_TT, LK.idg_node{_TT}}(nothing, i, nothing)
        got = _tb_run(l -> LK.mono_index_release(gd, src, l), ld, with_ld)
        @test src.mono.index == 0
        @test _tb_refs(ld, symbol) == 0
        @test got == (with_ld ? symbol : 0)
    end
end

@testset "install_shared_table releases the symbol of the table that lost" begin
    for with_ld in (true, false)
        gd, ld = _tb_new(_TT)
        variants = LK.trie_create(_TT)
        key = _tb_atom(ld, "tb_variant_$(with_ld)")
        nid = LK.insert_child(variants, 1, key, ld)
        first, other = LK.trie_create(_TT), LK.trie_create(_TT)
        @test LK.install_shared_table(gd, variants, nid, first, ld) === first
        @test _tb_refs(ld, first.symbol) == 1           # the variant node holds it
        got = _tb_run(
            l -> LK.install_shared_table(gd, variants, nid, other, l), ld, with_ld
        )
        @test _tb_refs(ld, first.symbol) == 1
        @test _tb_refs(ld, other.symbol) == 0
        @test got == (with_ld ? other.symbol : 0)
    end
end

@testset "remove_conditional_answer keeps the key of the deleted answer until the trie is emptied" begin
    for with_ld in (true, false)
        gd, ld = _tb_new(_TT)
        answers = LK.trie_create(_TT)
        LK.trie_serial!(gd, answers)
        answers.worklist = LK.new_worklist(ld, answers)
        w = _tb_atom(ld, "tb_answer_$(with_ld)")
        nid = LK.insert_child(answers, 1, w, ld)
        LK.set_trie_value_word(gd, answers, nid, LK.ATOM_trienode, ld)
        LK.PL_unregister_atom(ld.atoms, w)              # the node now holds the only reference
        @test _tb_refs(ld, w) == 1
        di = LK.delay_info()
        di.variant = answers.serial
        LK.set_node_delayinfo(gd, answers, nid, di)
        agenda = LK.init_spf_agenda(_TT)
        got = _tb_run(
            l -> LK.remove_conditional_answer(gd, agenda, answers, nid, l), ld, with_ld
        )
        @test agenda.done == 1
        # e7f9759b3: the node is not pruned (trie_delete with prune false), so it keeps its key
        @test _tb_refs(ld, w) == 1
        @test got == 0
        got = _tb_run(l -> LK.trie_empty(gd, answers, l), ld, with_ld)
        @test _tb_refs(ld, w) == 0                      # released when the table's trie is emptied
        @test got == (with_ld ? w : 0)
    end
end

# release_node of a node of a variant table releases the table that hangs on it (pl-tabling.c release_variant_table_node,
# reset_answer_table, trie_empty), with the engine that clears or deletes the node
@testset "release_node of a variant table node releases the answer's atoms for the thread's LD" begin
    ops = (
        (gd, tr, id, l) -> LK.clear_node(gd, tr, id, LK.CN_ALL, nothing, l),
        (gd, tr, id, l) -> LK.trie_delete(gd, tr, id, false, l)
    )
    for (i, op) in enumerate(ops), with_ld in (true, false)
        gd, ld = _tb_new(_TT)
        variants, answers = LK.trie_create(_TT), LK.trie_create(_TT)
        for tr in (variants, answers)
            LK.trie_serial!(gd, tr)
            tr.registry = gd.tries
        end
        variants.flags |= LK.TRIE_ISVARIANT
        key = _tb_atom(ld, "tb_variant_$(i)_$(with_ld)")        # keeps its own reference: never released to 0
        nid = LK.insert_child(variants, 1, key, ld)
        w = _tb_atom(ld, "tb_variant_answer_$(i)_$(with_ld)")
        LK.insert_child(answers, 1, w, ld)
        LK.PL_unregister_atom(ld.atoms, w)                      # the answer's node now holds the only reference
        @test _tb_refs(ld, w) == 1
        variants.nodes[nid].value = LK.triePtrValue(answers)
        answers.variant = nid
        got = _tb_run(l -> op(gd, variants, nid, l), ld, with_ld)
        @test answers.variant == 0 && _tb_refs(ld, w) == 0
        @test got == (with_ld ? w : 0)
    end
end
