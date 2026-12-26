# ORIGINAL: INDEXGAP2 white-box rows of the two INDEXGAP1 functions that call other ports: `listIndexGenerations` (calls `keyName` and
# `generationName`, pl-util.c, src/pl-proc.jl) and `sizeofClauseIndexes` for a LIVE index (calls `sizeofClauseIndex`, pl-index.c,
# src/pl-index.jl). Hand-written from pl-index.c at the pin 18168e629eab. The first testset says which callee is missing
# (`isdefined`) on a base without them; NOTHING IS SKIPPED.
# # UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/INDEXGAP1.py (the IG-L and IG-Z6, IG-Z7 rows).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))
include(joinpath(@__DIR__, "index_gap1_common.jl"))

@testset "the callees of the INDEXGAP1 debug functions are on this base (a loud failure when one is not)" begin
    @test isdefined(LK, :sizeofClauseIndex)         # pl-index.c, bytes: sizeofClauseIndexes adds it per live slot
    @test isdefined(LK, :keyName)                   # pl-util.c keyName, src/pl-proc.jl
    @test isdefined(LK, :generationName)            # pl-util.c generationName, src/pl-proc.jl
end

# C: pl-index.c:3820-3842 sizeofClauseIndexes — 8 for the terminating NULL, then per slot 8 (`sizeof(ci)`) and, for a live index,
# `sizeofClauseIndex(ci)` (:3835-3838). Expected values are built from the callee's own answer `s`: the rows pin the ARITHMETIC of the sum.
@testset "sizeofClauseIndexes: live indexes add sizeofClauseIndex, each slot 8, the array 8" begin
    db, def, cs = _ig_db()
    pl = _ig_plain(cs)
    li = _ig_listidx(cs)
    sp = LK.sizeofClauseIndex(pl)
    sl = LK.sizeofClauseIndex(li)
    @test sp > 0 && sl > 0                                              # non-vacuity: the callee answers
    _ig_install!(def, pl)
    @test LK.sizeofClauseIndexes(def) == 8 + 8 + sp
    _ig_install!(def, pl, li)
    @test LK.sizeofClauseIndexes(def) == 8 + (8 + sp) + (8 + sl)
    _ig_install!(def, pl, nothing, li)                                  # a dead slot adds its 8 but no index size
    @test LK.sizeofClauseIndexes(def) == 8 + (8 + sp) + 8 + (8 + sl)
end

# C: pl-index.c:2351-2417 listIndexGenerations — per live index: "\nHash %sindex for %s (%d dirty)\n" (`list-` for a list index, `iargsName`),
# per bucket that has a head or is dirty: "\nEntries at i = %d, dirty = %d:\n"; a plain cell prints
# "%p: [%2d] %8s-%10s%s%s%s\n" (clause, `clauseNo(clause, 0)`, created, erased generation names, " erased", " v "/" X ", `keyName`), a list cell
# "List count=%d, erased=%d (%s)\n" followed by "  %p: [%2d] %8s-%10s%s%s\n" for each clause (visibility " v"/" X").
# `%p` is the Julia object's address in hex (DIVERGES): matched by a pattern. The generation is the current one, so a live clause is visible;
# the erased clause has `generation_erased` = that generation, so it is not (visibleClause: `created <= gen && erased > gen`).
@testset "listIndexGenerations: a plain index" begin
    db, def, cs = _ig_db()
    ld = db.ld
    gen = LK.global_generation(db.gd)
    _ig_erase!(cs[2])
    cs[2].generation_erased = gen
    pl = _ig_new(false; buckets=4)
    _ig_link!(pl.entries[1], _ig_cell(_IG_K[1], cs[1]))
    _ig_link!(pl.entries[1], _ig_cell(_IG_K[2], cs[2]))
    pl.entries[2].dirty = 1                                             # no head but dirty: listed (:2383)
    _ig_link!(pl.entries[3], _ig_cell(_IG_K[3], cs[3]))                 # bucket 4 stays empty and clean: not listed
    pl.size = 3
    pl.dirty = 1
    _ig_install!(def, nothing, pl)                                      # a dead slot first: skipped
    n0 = length(ld.messages)
    @test LK.listIndexGenerations(ld, def, gen) === nothing
    t = _ig_texts(ld, n0)
    @test length(t) == 7
    @test t[1] == "\nHash index for [1] (1 dirty)\n"                    # :2375 `%sindex` is empty for a plain index
    @test t[2] == "\nEntries at i = 0, dirty = 0:\n"
    @test occursin(r"^0x[0-9a-f]+: \[ 1\] +\d+-\s*(GEN_MAX|GEN_INFINITE) v 7\n$", t[3])   # c1: first visible clause, key 7
    @test occursin(r"^0x[0-9a-f]+: \[-1\] +\d+- *\d+ erased X 8\n$", t[4])                # c2: erased, not visible, no number at `gen`, key 8
    @test t[5] == "\nEntries at i = 1, dirty = 1:\n"
    @test t[6] == "\nEntries at i = 2, dirty = 0:\n"
    @test occursin(r"^0x[0-9a-f]+: \[ 3\] +\d+-\s*(GEN_MAX|GEN_INFINITE) v 9\n$", t[7])  # c3: third clause of the predicate, key 9
    @test !any(s -> occursin("i = 3", s), t)                            # the empty clean bucket is skipped
    @test length(Set(match(r"^0x[0-9a-f]+", t[k]).match for k in (3, 4, 7))) == 3     # three clauses, three addresses
end

@testset "listIndexGenerations: the clause number is of now, the visibility of the asked generation" begin
    db, def, cs = _ig_db()
    ld = db.ld
    old = cs[3].generation_created - 1                                  # c3 did not exist yet: not visible, and still the third clause
    pl = _ig_new(false; buckets=4)
    _ig_link!(pl.entries[1], _ig_cell(_IG_K[3], cs[3]))
    pl.size = 1
    _ig_install!(def, pl)
    n0 = length(ld.messages)
    @test LK.listIndexGenerations(ld, def, old) === nothing
    t = _ig_texts(ld, n0)
    @test length(t) == 3
    @test occursin(r"^0x[0-9a-f]+: \[ 3\] +\d+-\s*(GEN_MAX|GEN_INFINITE) X 9\n$", t[3])   # pl-index.c: clauseNo(cref->value.clause, 0)
end

# pl-index.c gcClauseBucket hands `tr_starts` to ddi_is_garbage: a clause a transaction made and erased before the running one began (generation 9 of
# the transactions) is garbage although its generation lies after the start of the collection; one erased after it began is not.
@testset "gcClauseBucket!: the generations of the running transactions decide too (S13DIVPROC DP-M13)" begin
    db, def, cs = _ig_db()
    base = LK.GEN_TRANSACTION_BASE
    for (erased, n) in ((base + 5, 1), (base + 11, 0))
        ddi = LK.ddi_new(def)
        LK.ddi_reset!(ddi)
        c = cs[n + 1]
        _ig_erase!(c)
        c.generation_erased = erased
        pl = _ig_new(false; buckets=4)
        ch = pl.entries[1]
        _ig_link!(ch, _ig_cell(_IG_K[1], c))
        ch.dirty = 1
        @test LK.gcClauseBucket!(
            db.gd, def, ch, UInt32(1), false, ddi, LK.gen_t(100), LK.gen_t[base + 9]
        ) == n
        @test (ch.head === nothing) == (n == 1)
    end
end

@testset "listIndexGenerations: a list index" begin
    db, def, cs = _ig_db()
    ld = db.ld
    gen = LK.global_generation(db.gd)
    _ig_erase!(cs[2])
    cs[2].generation_erased = gen
    li = _ig_listidx(cs)                                                # key 7 = [c1, c2 (erased)], key 8 = [c3]
    li.entries[1].dirty = 1
    li.dirty = 1
    _ig_install!(def, li)
    n0 = length(ld.messages)
    @test LK.listIndexGenerations(ld, def, gen) === nothing
    t = _ig_texts(ld, n0)
    @test length(t) == 8
    @test t[1] == "\nHash list-index for [1] (1 dirty)\n"                # :2375 `list-` for ci->is_list
    @test t[2] == "\nEntries at i = 0, dirty = 1:\n"
    @test t[3] == "List count=1, erased=1 (7)\n"                        # :2392
    @test occursin(r"^  0x[0-9a-f]+: \[ 1\] +\d+-\s*(GEN_MAX|GEN_INFINITE) v\n$", t[4])
    @test occursin(r"^  0x[0-9a-f]+: \[-1\] +\d+- *\d+ erased X\n$", t[5])
    @test t[6] == "\nEntries at i = 1, dirty = 0:\n"
    @test t[7] == "List count=1, erased=0 (8)\n"
    @test occursin(r"^  0x[0-9a-f]+: \[ 3\] +\d+-\s*(GEN_MAX|GEN_INFINITE) v\n$", t[8])
end

@testset "listIndexGenerations: no array and an array of dead slots write nothing" begin
    db, def, cs = _ig_db()
    ld = db.ld
    n0 = length(ld.messages)
    @test LK.listIndexGenerations(ld, def, LK.global_generation(db.gd)) === nothing
    _ig_install!(def, nothing, nothing)
    @test LK.listIndexGenerations(ld, def, LK.global_generation(db.gd)) === nothing
    @test length(ld.messages) == n0
end
