# ORIGINAL: LK-ONLY — fields another thread changes with an atomic operation and this one loads (S13PKLOCK9: pl-inline.h, pl-proc.c, pl-funct.c,
# pl-tabling.c), swipl-devel af9e2e7e. No swipl-devel test counterpart: the memory order of one load cannot be seen by a test (on x86-64 a
# plain load of a word is the same instruction), so the rows hold what the load answers and what its callers do with it.
# The values are hand-written from the C lines named.
# allow-new-artifact: S13PKLOCK9, the white-box rows asked for by the step's brief
# test/core_lang/test_s13pklock9_wb.jl
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-inline.jl, src/pl-proc.jl, src/pl-funct.jl, src/pl-tabling.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

# C: pl-inline.h:415 LOAD_SEQ_CST, pl-proc.c:1003 releaseDefinition: the definition is freed when no clause but its own count holds it.
@testset "LOAD_SEQ_CST: the count of a definition as the atomic writes left it" begin
    db = _RDB_unbooted()
    def = LK.lookupProcedure(_rs("p9_held"), 1, db.user).definition
    @test LK.LOAD_SEQ_CST(def, Val(:clause_refs)) === 1
    LK.ATOMIC_ADD(def, Val(:clause_refs), 1)
    @test LK.LOAD_SEQ_CST(def, Val(:clause_refs)) === 2
    n = @atomic db.gd.modules.gc_sync.statistics_predicates
    LK.releaseDefinition!(db.gd, def, db.ld)            # a clause still holds it
    @test (@atomic db.gd.modules.gc_sync.statistics_predicates) == n
    @test LK.LOAD_SEQ_CST(def, Val(:clause_refs)) === 1
    LK.releaseDefinitionClause!(db.gd, def, db.ld)      # the last one frees it
    @test (@atomic db.gd.modules.gc_sync.statistics_predicates) == n - 1
    @test_throws ErrorException LK.LOAD_SEQ_CST(def, Val(:impl_clauses))    # no integer
end

# C: pl-funct.c:223 is_live_functor: neither a functor under destruction nor one that is not valid (yet) is the functor looked for.
@testset "is_live_functor: the flags and the references decide" begin
    db = _RDB_unbooted()
    fs = db.gd.functors
    w = LK._atom_word!(db.ld, _rs("p9_functor"))
    fd = LK.valueFunctor(fs, LK.lookupFunctorDef(fs, w, 3))
    @test LK.is_live_functor(fd, w, 3)
    @test !LK.is_live_functor(fd, w, 2)
    flags = fd.flags
    fd.flags = UInt32(0)                                # being reused: create_functor sets VALID_F last
    @test !LK.is_live_functor(fd, w, 3)
    fd.flags = flags
    @atomic fd.references |= LK.FUNCTOR_DESTROY_REF
    @test !LK.is_live_functor(fd, w, 3)
    @atomic fd.references &= ~LK.FUNCTOR_DESTROY_REF
    @test LK.is_live_functor(fd, w, 3)
end

# C: a trie is its own pointer, and GD->tabling.variant_table one word. Here a trie has a number, given once, that names it in `gd.tries`.
@testset "the number of a trie names the trie; no number is no shared variant table" begin
    db = _RDB_unbooted()
    gd = db.gd
    tr = LK.trie_create(_R)
    @test tr.serial == 0
    n = length(gd.tries)
    s = LK.trie_serial!(gd, tr)
    @test s == n + 1 && tr.serial == s && gd.tries[s] === tr
    @test LK.trie_serial!(gd, tr) == s                  # not registered twice
    @test length(gd.tries) == n + 1

    was = gd.tabling_variant_table
    gd.tabling_variant_table = 0
    @test LK._shared_variant_table(gd) === nothing
    gd.tabling_variant_table = s
    @test LK._shared_variant_table(gd) === tr
    gd.tabling_variant_table = was
end
