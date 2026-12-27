# ORIGINAL: LEFTROWS9 white-box rows — pl-index.c `deleteClauseList` (:1168 at the pin 18168e62) and `deleteClauseBucket` (:1203), as
# `deleteClauseList!` and `deleteClauseBucket!` in src/pl-index.jl. LK-only: both are static helpers of the index code (swipl cannot be asked
# for them), so the expected values are HAND-WRITTEN from the C. `delClauseFromIndex!` has no row: it needs a realised index and nothing calls it.
# # UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# test/core_lang/test_index_delete_clause.jl — on every term type, buckets built with `addClauseBucket!` (key 0 = a variable clause):
#   * a plain bucket: the clause with the key is unlinked at the middle, the tail and the head, head/tail kept, 1 returned each time;
#   * a list bucket: a key without a list deletes nothing (0); key 0 deletes the clause from EVERY list and a list that empties goes, the emptied
#     key-0 list not counted; a keyed delete that empties the tail list answers 1 and moves the tail; the last list empties the bucket;
#   * deleteClauseList!: middle, last and only clause of a list; first/last pointers and number_of_clauses follow.
# Mutation-tested by tools/mutants/LEFTROWS9.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

function _ix_db()
    db = _RDB()
    LK.setDynamicDefinition!(_rproc(db, _rf("ix", _rg(0))).definition, true)
    return db, [_radd!(db, _rf("ix", _rg(i))) for i in 1:3]
end
function _ix_keys(ch)
    ks = UInt64[]
    c = ch.head
    while c !== nothing
        push!(ks, c.key)
        c = c.next
    end
    return ks
end
function _ix_clauses(ch)
    cs = Any[]
    c = ch.head
    while c !== nothing
        push!(cs, c.clause)
        c = c.next
    end
    return cs
end
function _ix_list(cl)
    cs = Any[]
    c = cl.first_clause
    while c !== nothing
        push!(cs, c.clause)
        c = c.next
    end
    return cs
end
const _IX_K1 = UInt64(0x1001)
const _IX_K2 = UInt64(0x2002)
const _IX_K9 = UInt64(0x9009)

@testset "deleteClauseBucket, a plain bucket" begin
    db, (c1, c2, c3) = _ix_db()
    ch = LK.ClauseBucket{_R}()
    for (c, k) in ((c1, _IX_K1), (c2, _IX_K2), (c3, UInt64(0)))
        LK.addClauseBucket!(db.gd, ch, c, k, UInt64(0), LK.CL_END, false)
    end
    @test _ix_clauses(ch) == [c1, c2, c3]
    @test LK.deleteClauseBucket!(ch, c2, _IX_K2, false) == 1
    @test _ix_clauses(ch) == [c1, c3] && ch.tail.clause === c3
    @test LK.deleteClauseBucket!(ch, c3, UInt64(0), false) == 1
    @test _ix_clauses(ch) == [c1] && ch.tail === ch.head && ch.tail.next === nothing
    @test LK.deleteClauseBucket!(ch, c1, _IX_K1, false) == 1
    @test ch.head === nothing && ch.tail === nothing
end

@testset "deleteClauseBucket, a list bucket" begin
    db, (c1, c2, c3) = _ix_db()
    ch = LK.ClauseBucket{_R}()
    @test LK.addClauseBucket!(db.gd, ch, c1, _IX_K1, UInt64(0), LK.CL_END, true) == 1
    @test LK.addClauseBucket!(db.gd, ch, c2, _IX_K2, UInt64(0), LK.CL_END, true) == 1
    @test LK.addClauseBucket!(db.gd, ch, c3, UInt64(0), UInt64(0), LK.CL_END, true) == 0
    @test _ix_keys(ch) == [UInt64(0), _IX_K2, _IX_K1]          # newest list cell first
    l2 = ch.head.next.clauses
    l1 = ch.head.next.next.clauses
    @test _ix_list(l1) == [c1, c3] && _ix_list(l2) == [c2, c3] &&
        _ix_list(ch.head.clauses) == [c3]
    @test LK.deleteClauseBucket!(ch, c1, _IX_K9, true) == 0      # no list of that key
    @test _ix_keys(ch) == [UInt64(0), _IX_K2, _IX_K1]
    @test LK.deleteClauseBucket!(ch, c3, UInt64(0), true) == 0   # key 0: every list; the key-0 list empties (key 0: not counted)
    @test _ix_keys(ch) == [_IX_K2, _IX_K1] && _ix_list(l1) == [c1] && _ix_list(l2) == [c2]
    @test ch.head.key == _IX_K2 && ch.tail.key == _IX_K1
    @test LK.deleteClauseBucket!(ch, c1, _IX_K1, true) == 1      # the tail list empties
    @test _ix_keys(ch) == [_IX_K2] && ch.tail === ch.head && ch.tail.next === nothing
    @test LK.deleteClauseBucket!(ch, c2, _IX_K2, true) == 1
    @test ch.head === nothing && ch.tail === nothing
end

@testset "deleteClauseBucket, a keyed delete that leaves the list" begin
    db, (c1, c2, c3) = _ix_db()
    ch = LK.ClauseBucket{_R}()
    LK.addClauseBucket!(db.gd, ch, c1, _IX_K1, UInt64(0), LK.CL_END, true)
    LK.addClauseBucket!(db.gd, ch, c2, _IX_K1, UInt64(0), LK.CL_END, true)
    LK.addClauseBucket!(db.gd, ch, c3, _IX_K2, UInt64(0), LK.CL_END, true)
    @test _ix_keys(ch) == [_IX_K2, _IX_K1]
    @test LK.deleteClauseBucket!(ch, c1, _IX_K1, true) == 0     # the list [c1, c2] is left with [c2]: no list goes
    @test _ix_keys(ch) == [_IX_K2, _IX_K1]
    @test _ix_list(ch.head.next.clauses) == [c2] && _ix_list(ch.head.clauses) == [c3]
    @test LK.deleteClauseBucket!(ch, c2, _IX_K1, true) == 1     # now it empties: the tail list goes
    @test _ix_keys(ch) == [_IX_K2] && ch.tail === ch.head
end

@testset "deleteClauseBucket, key 0 deletes an indexable list (the var clause was its only one)" begin
    db, (c1, c2, c3) = _ix_db()
    ch = LK.ClauseBucket{_R}()
    LK.addClauseBucket!(db.gd, ch, c3, UInt64(0), UInt64(0), LK.CL_END, true)    # a var clause: the key-0 list [c3]
    LK.addClauseBucket!(db.gd, ch, c1, _IX_K1, UInt64(0), LK.CL_END, true)       # a new list starts with the var clauses: K1 = [c3, c1]
    LK.addClauseBucket!(db.gd, ch, c2, _IX_K2, UInt64(0), LK.CL_END, true)       # K2 = [c3, c2]
    @test _ix_keys(ch) == [_IX_K2, _IX_K1, UInt64(0)]
    @test LK.deleteClauseBucket!(ch, c1, _IX_K1, true) == 0               # K1 is left with [c3]
    @test _ix_list(ch.head.next.clauses) == [c3]
    # key 0: c3 leaves every list; K1 and the key-0 list empty and go (only K1's key is counted), K2 = [c2] stays at the head and becomes the tail
    @test LK.deleteClauseBucket!(ch, c3, UInt64(0), true) == 1
    @test _ix_keys(ch) == [_IX_K2] && ch.tail === ch.head && ch.tail.next === nothing
    @test _ix_list(ch.head.clauses) == [c2]
end

@testset "deleteClauseList" begin
    db, (c1, c2, c3) = _ix_db()
    ch = LK.ClauseBucket{_R}()
    for c in (c1, c2, c3)
        LK.addClauseBucket!(db.gd, ch, c, _IX_K1, UInt64(0), LK.CL_END, true)    # one key: one list [c1, c2, c3]
    end
    lst = ch.head.clauses
    @test _ix_list(lst) == [c1, c2, c3] && lst.number_of_clauses == 3
    LK.deleteClauseList!(lst, c2)
    @test _ix_list(lst) == [c1, c3] && lst.number_of_clauses == 2
    @test lst.first_clause.clause === c1 && lst.last_clause.clause === c3
    LK.deleteClauseList!(lst, c3)
    @test _ix_list(lst) == [c1] && lst.number_of_clauses == 1
    @test lst.last_clause === lst.first_clause && lst.last_clause.next === nothing
    LK.deleteClauseList!(lst, c1)
    @test lst.first_clause === nothing && lst.last_clause === nothing &&
        lst.number_of_clauses == 0
end
